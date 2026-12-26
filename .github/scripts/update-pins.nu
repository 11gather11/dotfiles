# Refreshes nix/pins.json for packages distributed outside flake inputs
# (upstream release binaries and Open VSX extensions) and opens a pull request
# when any pin moves. .github/workflows/update-pins.yaml runs it on a schedule.

const PINS_FILE = 'nix/pins.json'
const BRANCH = 'bot/update-pins'

export def parse-sha256 [raw: string]: nothing -> string {
    let digest = (
        $raw
        | str trim
        | split row --regex '\s+'
        | first
        | str lowercase
    )
    if $digest !~ '^[0-9a-f]{64}$' {
        error make {msg: $"invalid sha256 digest: ($raw | str trim)"}
    }
    $digest
}

export def describe-update [before: record, after: record]: nothing -> record<title: string, body: string, moved: list<record>> {
    let moved = (
        $after
        | transpose name pin
        | each {|row|
            let old = $before | get -o $row.name | get -o version
            let new = $row.pin.version
            if $old == $new {
                null
            } else {
                {name: $row.name, old: ($old | default 'new'), new: $new}
            }
        }
        | compact
    )

    let title = match ($moved | length) {
        0 => ''
        1 => $"chore\(nix): update ($moved.0.name) ($moved.0.old) -> ($moved.0.new)"
        $n => $"chore\(nix): update ($n) pinned packages"
    }

    let rows = $moved | each {|m| $"| `($m.name)` | `($m.old)` | `($m.new)` |" }
    let body = (
        [
            'Automated refresh of `nix/pins.json`.'
            ''
            '## Changes'
            ''
            '| Package | Old | New |'
            '|---------|-----|-----|'
            ...$rows
            ''
            'Auto-merges once the required checks pass. A conflict with main is resolved by the next run, which rebuilds the branch from main.'
        ]
        | str join "\n"
    )

    {title: $title, body: $body, moved: $moved}
}

def resolve-suiko [current: record, cutoff: datetime]: nothing -> record {
    let release = (^gh api repos/nwiizo/suiko/releases/latest | from json)
    let version = $release.tag_name | str replace --regex '^v' ''
    if $version == $current.version {
        return $current
    }
    if ($release.published_at | into datetime) > $cutoff {
        print $"suiko: v($version) is newer than the release age cutoff; skipping"
        return $current
    }

    let targets = (
        $current.targets
        | transpose system info
        | reduce --fold {} {|row, acc|
            let url = $"https://github.com/nwiizo/suiko/releases/download/v($version)/suiko-v($version)-($row.info.triple).tar.gz.sha256"
            let sha256 = (parse-sha256 (http get --raw $url))
            $acc | insert $row.system {triple: $row.info.triple, sha256: $sha256}
        }
    )

    {version: $version, targets: $targets}
}

def resolve-simple-lsp-client [current: record, cutoff: datetime]: nothing -> record {
    let meta = (http get 'https://open-vsx.org/api/wdomitrz/simple-lsp-client/latest')
    let version = $meta.version
    if $version == $current.version {
        return $current
    }
    if ($meta.timestamp | into datetime) > $cutoff {
        print $"simple-lsp-client: ($version) is newer than the release age cutoff; skipping"
        return $current
    }

    let sha256 = (parse-sha256 (http get --raw $meta.files.sha256))
    {version: $version, url: $meta.files.download, sha256: $sha256}
}

def open-pull-request [text: record<title: string, body: string>]: nothing -> nothing {
    ^git checkout --quiet -B $BRANCH
    ^git add $PINS_FILE
    ^git commit --quiet -m $text.title
    # Forced because a re-run rebuilds the branch from main. checkout keeps no
    # credentials; gh hands git this step's GH_TOKEN.
    (^git
        -c credential.helper=
        -c 'credential.helper=!gh auth git-credential'
        push --quiet --force origin $BRANCH)

    if (^gh pr list --head $BRANCH --json number | from json | is-empty) {
        (^gh pr create
            --title $text.title --body $text.body
            --base main --head $BRANCH
            --label dependencies --label automated)
    } else {
        ^gh pr edit $BRANCH --title $text.title --body $text.body
    }
    ^gh pr merge $BRANCH --auto --squash
}

def main [--min-age-days: int = 3, --dry-run]: nothing -> nothing {
    let before = (open $PINS_FILE)
    let cutoff = (date now) - ($min_age_days * 1day)

    let after = {
        suiko: (resolve-suiko $before.suiko $cutoff)
        simple-lsp-client: (resolve-simple-lsp-client $before.simple-lsp-client $cutoff)
    }

    let summary = (describe-update $before $after)
    if ($summary.moved | is-empty) {
        print 'Every pinned package is already up to date.'
        return
    }

    print $summary.title
    if $dry_run {
        print $summary.body
        return
    }

    $after | to json --indent 2 | save --raw --force $PINS_FILE
    ^nix run .#fmt -- $PINS_FILE
    open-pull-request $summary
}
