use std/assert
use flake-inputs.nu [describe-update first-parent-expressions root-input select-aged-commit]

def commit [repository: path, date: string, message: string]: nothing -> string {
    with-env {GIT_AUTHOR_DATE: $date, GIT_COMMITTER_DATE: $date} {
        ^git -C $repository -c commit.gpgsign=false commit --quiet --allow-empty -m $message
    }
    ^git -C $repository rev-parse HEAD | str trim
}

def parent-page [repository: path, revision: string]: nothing -> list<any> {
    first-parent-expressions $revision
    | each --keep-empty {|expression|
        let result = (^git -C $repository show --no-patch --no-show-signature '--format=%H%x09%cI' $expression | complete)
        if $result.exit_code != 0 { return null }
        let fields = $result.stdout | str trim | split row "\t"
        {oid: ($fields | first), committedDate: ($fields | last)}
    }
}

def check-root-input [] {
    let node = {|owner, rev| {
        original: {owner: $owner, repo: nixpkgs, type: github}
        locked: {rev: $rev, lastModified: 1767268800}
    } }
    let lock = {
        nodes: {
            root: {
                inputs: {nixpkgs: nixpkgs_2}
            }
            nixpkgs: (do $node someone-else aaaa)
            nixpkgs_2: (do $node nixos bbbb)
        }
    }
    let input = root-input $lock nixpkgs
    assert equal [$input.owner $input.rev $input.ref] [nixos bbbb '']
    assert equal $input.modified 2026-01-01T12:00:00Z
}

def check-describe-update [] {
    let plain = (
        describe-update nixpkgs
        {rev: aaaaaaaa11, versions: {}}
        {rev: bbbbbbbb22, versions: {}}
        3
    )
    assert equal $plain.title 'chore(nix): update flake input nixpkgs to bbbbbbbb'
    assert ($plain.body has '`aaaaaaaa` → `bbbbbbbb`')
    assert ($plain.body has '3-day minimum')
    assert not ($plain.body has '| Package |')

    # Only a version that moved is named; one that is new to the input is not
    let packaged = (
        describe-update llm-agents
        {rev: aaaaaaaa11, versions: {codex: '1.0', grok: '2.0'}}
        {rev: bbbbbbbb22, versions: {codex: '1.1', grok: '2.0', agent-browser: '0.1'}}
        0
    )
    assert equal $packaged.title 'chore(nix): update llm-agents (codex 1.0 → 1.1)'
    assert ($packaged.body has '| agent-browser | `N/A` | `0.1` |')
    assert ($packaged.body has 'skips the release age check')
}

def main [] {
    check-root-input
    check-describe-update
    let repository = mktemp -d
    try {
        ^git init --quiet --initial-branch=main $repository
        ^git -C $repository config user.name 'Flake input test'
        ^git -C $repository config user.email 'flake-inputs@example.invalid'
        ^git -C $repository config core.hooksPath /dev/null
        let root = commit $repository '2026-01-01T12:00:00Z' root
        let base = commit $repository '2026-01-02T12:00:00Z' base
        ^git -C $repository checkout --quiet -b side $root
        let side = commit $repository '2026-01-04T12:00:00Z' side
        ^git -C $repository checkout --quiet main
        with-env {GIT_AUTHOR_DATE: '2026-01-06T12:00:00Z', GIT_COMMITTER_DATE: '2026-01-06T12:00:00Z'} {
            ^git -C $repository -c commit.gpgsign=false merge --quiet --no-ff side -m merge
        }
        let cutoff = 2026-01-05T12:00:00Z
        let page = parent-page $repository main
        assert equal (select-aged-commit $page $cutoff | get sha) $base
        assert equal (select-aged-commit (parent-page $repository HEAD) $cutoff | get sha) $base
        assert equal (select-aged-commit (parent-page $repository side) $cutoff | get sha) $side
        assert equal (select-aged-commit $page 2025-12-01T00:00:00Z | get status) none
        assert equal (select-aged-commit $page 2026-01-02T12:00:00Z | get sha) $base

        for index in 1..140 {
            (commit
                $repository
                '2026-01-07T12:00:00Z'
                $"new-($index)"
            ) | ignore
        }
        let first_page = select-aged-commit (parent-page $repository main) $cutoff
        assert equal $first_page.status more
        let second_page = parent-page $repository $"($first_page.sha)~1"
        assert equal (select-aged-commit $second_page $cutoff | get sha) $base
    } catch {|err|
        rm -rf $repository
        error make $err
    }
    rm -rf $repository
    print 'Flake input regression checks passed'
}
