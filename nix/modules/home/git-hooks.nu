# Every git hook for this repository, behind one entry point.
#
# git-hooks.nix installs a one-line trampoline as .git/hooks/<name> that execs
# this script, built into the store with the shared lists prepended as
# `linters`, `applied-paths` and `agent-env-vars`, with <name> as its first
# argument. The four post-* hooks all come down to "re-apply the configuration
# if what changed implies it", differing only in the diff range, so they share
# one implementation.

def is-applied [path: string]: nothing -> bool {
    applied-paths | any {|entry|
        if ($entry | str ends-with '/') { $path | str starts-with $entry } else { $path == $entry }
    }
}

# Paths from a NUL-separated git listing, so a path with a space or a newline
# stays one path.
def paths []: string -> list<string> {
    split row (char nul) | where {|path| $path | is-not-empty }
}

def staged [filter: string = 'ACMR']: nothing -> list<string> {
    ^git diff --cached --name-only -z $"--diff-filter=($filter)" | paths
}

# Owners and repositories checked out under ~/ghq-work. This repository is
# public, and the names must not be written in it even to be checked for, so
# they are read from the machine.
def work-names []: nothing -> list<string> {
    let root = $env.HOME | path join ghq-work github.com
    if not ($root | path exists) { return [] }
    let owners = ls $root | where type == dir | get name
    let repos = $owners | each {|owner| ls $owner | where type == dir | get name } | flatten
    $owners ++ $repos | path basename | uniq
}

def refuse-work-names [where: string]: string -> nothing {
    let text = $in
    let found = work-names | where {|name| $text | str contains --ignore-case $name }
    if ($found | is-not-empty) {
        print --stderr $"($where) names work: ($found | str join ', '). This repository is public; write it generically, such as \"the work checkout\"."
        exit 1
    }
}

def commit-msg [file: path]: nothing -> nothing {
    open --raw $file
    | lines
    | where {|line| not ($line | str starts-with '#') }
    | str join (char newline)
    | refuse-work-names 'The commit message'
}

# Added lines and the paths themselves; a removed line is a name on its way out.
def staged-additions []: nothing -> string {
    ^git diff --cached --unified=0 --no-color --no-ext-diff
    | lines
    | where {|line| $line starts-with '+' }
    | append (staged)
    | str join (char newline)
}

# Formats and lints exactly what is staged. Nothing else in the working tree
# is touched, so there is no stash to pop: popping one used to collide with
# the formatter's own edits to a staged file and leave conflict markers.
#
# A file staged in part also has unstaged edits. Its working copy is set
# aside, the staged version formatted and staged, and the working copy put
# back as it was; formatting it as well waits for the commit that stages it.
def pre-commit []: nothing -> nothing {
    let files = staged | where {|path| $path | path exists }
    if ($files | is-empty) { return }
    staged-additions | refuse-work-names 'The staged change'

    let partial = if ($files | is-empty) { [] } else {
        ^git diff --name-only -z -- ...$files | paths
    }
    let aside = mktemp -d
    for path in $partial {
        let copy = $aside | path join ($path | str replace --all '/' '%')
        cp --preserve [mode] $path $copy
        ^git checkout --quiet -- $path
    }

    print 'Running treefmt on staged files...'
    let formatted = do { ^nix run .#fmt -- ...$files } | complete

    # Lint only the staged Nix files where a linter takes a file list; one that
    # takes a single target reads the tree, filtered by .gitignore.
    let nix_files = $files | where {|path| $path ends-with '.nix' }
    let lint_failed = if ($nix_files | is-empty) { [] } else {
        print 'Linting staged Nix files...'
        linters | each {|l|
            let targets = if $l.scope == 'files' { $nix_files } else { ['.'] }
            let result = do { ^$l.exe ...$l.args ...$targets } | complete
            print $result.stdout
            print --stderr $result.stderr
            if $result.exit_code != 0 { $l.name }
        }
    }

    ^git add -- ...$files
    for path in $partial {
        cp --preserve [mode] ($aside | path join ($path | str replace --all '/' '%')) $path
    }
    rm --recursive $aside

    print $formatted.stdout
    if $formatted.exit_code != 0 {
        print --stderr $formatted.stderr
        print --stderr 'treefmt failed'
        exit 1
    }
    if ($lint_failed | is-not-empty) {
        print --stderr $"($lint_failed | str join '/') found problems"
        exit 1
    }
}

# True while a rebase, merge, or cherry-pick is in flight; those replay commits
# one at a time and only the final state is worth applying.
def mid-operation []: nothing -> bool {
    let git_dir = ^git rev-parse --git-dir | str trim
    ['rebase-merge' 'rebase-apply' 'MERGE_HEAD' 'CHERRY_PICK_HEAD']
    | any {|entry| $git_dir | path join $entry | path exists }
}

def run-by-agent []: nothing -> bool {
    agent-env-vars | any {|name| $env | get --optional $name | is-not-empty }
}

# Hooks live in the common git dir, so every linked worktree runs them too.
# Applying anywhere but main would switch the machine to configuration that has
# not been merged yet, as a parallel worker's commit once did. A detached
# HEAD has no branch and is skipped the same way.
#
# The switch needs sudo, which waits for Touch ID, so under an agent it would
# block the commit until someone is at the machine. The user applies it instead.
def apply-implied [range: string, occasion: string = '']: nothing -> nothing {
    if (^git branch --show-current | str trim) != 'main' { return }
    let result = ^git diff $range --name-only | complete
    if $result.exit_code != 0 { return }
    if ($result.stdout | lines | any {|path| is-applied $path }) {
        if (run-by-agent) {
            print $"Nix configuration changed($occasion) but is not applied. Ask the user to run `nix run .#switch`."
            return
        }
        print $"Nix configuration changed($occasion). Applying changes..."
        ^nix run .#switch
    }
}

def main [hook: string, ...args: string]: nothing -> nothing {
    match $hook {
        'pre-commit' => (pre-commit)
        'commit-msg' => (commit-msg $args.0)
        'post-commit' => {
            if not (mid-operation) { apply-implied 'HEAD^..HEAD' }
        }
        # git passes the previous HEAD, the new one, and 1 for a branch
        # checkout or 0 when only files were restored.
        'post-checkout' => {
            if ($args | get --optional 2) == '1' and not (mid-operation) {
                apply-implied 'HEAD@{1}..HEAD'
            }
        }
        'post-merge' => (apply-implied 'HEAD@{1}..HEAD')
        # `amend` is post-commit's job; this one handles `git pull --rebase`.
        'post-rewrite' => {
            if ($args | get --optional 0) == 'rebase' {
                apply-implied 'ORIG_HEAD..HEAD' ' after rebase'
            }
        }
        _ => {
            print --stderr $"unknown hook: ($hook)"
            exit 1
        }
    }
}
