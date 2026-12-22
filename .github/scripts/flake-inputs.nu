# Moves one flake input to a newer revision and opens the pull request for it.
# .github/workflows/_update-flake-reusable.yaml runs it once per input.
#
# With a minimum release age, the revision is the newest commit on the
# requested ref's first-parent line that is older than the cutoff.
#
# GitHub's date-filtered commit list (`commits?until=`) also walks merged side
# branches, so its first entry can be a side-branch commit whose tree predates
# the current lock; updating to it rolls the input back. Git's `~N` follows
# first parents only, so the walk asks GraphQL for `<rev>~0..~127` per page.
# Adapted from ryoppippi/dotfiles 7931ffbc.

# Inputs taken for the packages they carry, whose versions name the update
# better than a revision does.
const PACKAGES = {
    llm-agents: [codex grok agent-browser]
    nix-bun: [bun]
}

const PAGE_SIZE = 128

# Git's ~ operator follows first parents; date-filtered commit lists also
# include merged side branches whose trees can predate the current lock.
export def first-parent-expressions [revision: string]: nothing -> list<string> {
    0..($PAGE_SIZE - 1) | each {|offset| $"($revision)~($offset)" }
}

export def select-aged-commit [commits: list<any>, cutoff: datetime]: nothing -> record {
    let candidate = (
        $commits
        | where {|commit| $commit != null and ($commit.committedDate | into datetime) <= $cutoff }
        | get -o 0
    )
    if $candidate != null {
        return {
            status: 'found'
            sha: $candidate.oid
            date: ($candidate.committedDate | into datetime)
        }
    }
    if ($commits | any {|commit| $commit == null }) {
        return {status: 'none'}
    }
    {
        status: 'more'
        sha: ($commits | last | get oid)
    }
}

export def aged-commit [
    owner: string
    repo: string
    git_ref: string
    cutoff: datetime
]: nothing -> record {
    try {
        let ref = if ($git_ref | is-empty) { 'HEAD' } else { $git_ref }
        let tip = (
            gh api graphql
                -f 'query=query($owner:String!,$repo:String!,$ref:String!){repository(owner:$owner,name:$repo){object(expression:$ref){... on Commit{oid}}}}'
                -f $"owner=($owner)" -f $"repo=($repo)" -f $"ref=($ref)"
            | from json
            | get data.repository.object.oid
        )

        generate {|revision|
            let fields = (
                first-parent-expressions $revision
                | enumerate
                | each {|entry|
                    let expression = $entry.item | to json --raw
                    $"c($entry.index):object\(expression:($expression)){... on Commit{oid committedDate}}"
                }
                | str join ' '
            )
            let query = 'query($owner:String!,$repo:String!){repository(owner:$owner,name:$repo){' + $fields + '}}'
            let page = (
                gh api graphql -f $"query=($query)" -f $"owner=($owner)" -f $"repo=($repo)"
                | from json
                | get data.repository
            )
            let commits = 0..($PAGE_SIZE - 1) | each --keep-empty {|index| $page | get $"c($index)" }
            let result = select-aged-commit $commits $cutoff
            match $result.status {
                'more' => {next: $"($result.sha)~1"}
                _ => {out: $result}
            }
        } $tip | first
    } catch {
        {status: 'unavailable'}
    }
}

# What the root flake locks for an input. The node's key is not always the
# input's name: another flake's copy of the same repository can hold that key,
# and the root then points at a suffixed one such as `nixpkgs_2`.
export def root-input [lock: record, name: string]: nothing -> record {
    let node = $lock.nodes | get ($lock.nodes.root.inputs | get $name)
    {
        owner: $node.original.owner
        repo: $node.original.repo
        ref: ($node.original.ref? | default '')
        rev: $node.locked.rev
        modified: ($node.locked.lastModified * 1_000_000_000 | into datetime)
    }
}

# The pull request's title, which is also the commit's, and its body.
export def describe-update [
    name: string
    before: record<rev: string, versions: record>
    after: record<rev: string, versions: record>
    min_age_days: int
]: nothing -> record<title: string, body: string> {
    let packages = $after.versions | transpose package new | each {|row|
        $row | insert old ($before.versions | get --optional $row.package | default 'N/A')
    }
    let moved = $packages | where {|row| $row.old != 'N/A' and $row.old != $row.new }
    let short = {|rev|
        $rev | str substring 0..7
    }
    let title = if ($moved | is-empty) {
        $"chore\(nix\): update flake input ($name) to (do $short $after.rev)"
    } else {
        let changes = $moved | each {|row| $"($row.package) ($row.old) → ($row.new)" } | str join ', '
        $"chore\(nix\): update ($name) \(($changes)\)"
    }
    let table = if ($packages | is-empty) { [] } else {
        [
            ''
            '| Package | Old | New |'
            '|---------|-----|-----|'
            ...(
                $packages
                | each {|row| $"| ($row.package) | `($row.old)` | `($row.new)` |" }
            )
        ]
    }
    let age = if $min_age_days == 0 {
        'This input skips the release age check.'
    } else {
        $"This revision passed the ($min_age_days)-day minimum release age check."
    }
    {
        title: $title
        body: (
            [
                $"Automated update of flake input `($name)`: `(do $short $before.rev)` → `(do $short $after.rev)`."
                ...$table
                ''
                $age
            ] | str join "\n"
        )
    }
}

def package-versions [name: string, input: record]: nothing -> record {
    $PACKAGES | get --optional $name | default [] | reduce --fold {} {|package, found|
        let flake = $"github:($input.owner)/($input.repo)/($input.rev)"
        let result = ^nix eval --raw $"($flake)#packages.x86_64-linux.($package).version" | complete
        if $result.exit_code == 0 { $found | insert $package $result.stdout } else { $found }
    }
}

# The revision to move to: `rev` is null when the newest one is wanted, and
# `skip` says why nothing should move.
def choose-revision [current: record, min_age_days: int]: nothing -> record {
    if $min_age_days == 0 { return {rev: null} }
    let cutoff = (date now) - ($min_age_days * 1day)
    let aged = aged-commit $current.owner $current.repo $current.ref $cutoff
    match $aged.status {
        'found' => {
            if $aged.sha == $current.rev { return {skip: 'already at the newest revision old enough'} }
            # An older or diverged revision would be a downgrade or a branch change.
            # The first page lists every changed file, 1.9 MB for nixpkgs; the second
            # carries the status without them.
            let relation = (
                ^gh api $"repos/($current.owner)/($current.repo)/compare/($current.rev)...($aged.sha)?per_page=1&page=2"
                | from json
                | get status
            )
            if $relation != 'ahead' {
                return {
                    skip: $"the revision old enough is ($relation) relative to the lock"
                }
            }
            {rev: $aged.sha}
        }
        'none' => {skip: $"no commit is ($min_age_days) days old"}
        _ => {
            print '::warning::Could not query the commit history; trying the newest revision'
            {rev: null}
        }
    }
}

def open-pull-request [branch: string, text: record<title: string, body: string>]: nothing -> nothing {
    ^git checkout --quiet -B $branch
    ^git add flake.lock
    ^git commit --quiet -m $text.title
    # Forced because a re-run rebuilds the branch from main. checkout keeps no
    # credentials; gh hands git this step's GH_TOKEN.
    (^git
        -c credential.helper=
        -c 'credential.helper=!gh auth git-credential'
        push --quiet --force origin $branch)

    if (^gh pr list --head $branch --json number | from json | is-empty) {
        (^gh pr create
            --title $text.title --body $text.body
            --base main --head $branch
            --label dependencies --label automated)
    } else {
        ^gh pr edit $branch --title $text.title --body $text.body
    }
    ^gh pr merge $branch --auto --squash
}

def main [name: string, --min-age-days: int = 3]: nothing -> nothing {
    let original = open --raw flake.lock
    let current = root-input ($original | from json) $name
    let choice = choose-revision $current $min_age_days
    if $choice.skip? != null {
        print $"($name): ($choice.skip)"
        return
    }

    let override = if $choice.rev == null { [] } else {
        [
            --override-input
            $name
            $"github:($current.owner)/($current.repo)/($choice.rev)"
        ]
    }
    ^nix flake update $name ...$override
    let updated = open --raw flake.lock
    if $updated == $original {
        print $"($name): already up to date"
        return
    }

    let next = root-input ($updated | from json) $name
    # Only the fallback to the newest revision has not had its age checked.
    if $choice.rev == null and $next.modified > (date now) - ($min_age_days * 1day) {
        $original | save --raw --force flake.lock
        print $"($name): the newest revision is less than ($min_age_days) days old"
        return
    }

    let text = (
        describe-update $name
        {rev: $current.rev, versions: (package-versions $name $current)}
        {rev: $next.rev, versions: (package-versions $name $next)}
        $min_age_days
    )
    print $text.title
    open-pull-request $"update-flake-($name)" $text
}
