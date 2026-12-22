# Runs the real hook script against a throwaway repository and a fake
# ~/ghq-work. Prints a line per case and exits non-zero on a failure.

def main [script: path]: nothing -> nothing {
    let dir = mktemp -d
    let hook = $dir | path join hooks.nu
    [
        "def linters []: nothing -> list<record> { [] }"
        "def applied-paths []: nothing -> list<string> { [] }"
        "def agent-env-vars []: nothing -> list<string> { [] }"
        (open --raw $script)
    ]
    | str join (char newline)
    | save $hook

    let with_work = $dir | path join with-work
    let without_work = $dir | path join without-work
    mkdir ($with_work | path join ghq-work github.com acme-corp secret-shop) $without_work

    let repo = $dir | path join repo
    ^git init --quiet $repo
    cd $repo

    let message = $dir | path join message
    let run_message = {|home: string, text: string|
        $text | save --force $message
        with-env {HOME: $home} { ^nu --no-config-file $hook commit-msg $message | complete }
    }
    let run_staged = {|name: string, text: string|
        $text | save --force $name
        ^git add -- $name
        let result = with-env {HOME: $with_work} { ^nu --no-config-file $hook pre-commit | complete }
        ^git rm --quiet --cached --force -- $name
        $result
    }
    let refused = {|result| $result.exit_code != 0 and ($result.stderr | str contains 'names work') }

    let results = [
        [name, ok];
        ['a message naming the owner is refused', (do $refused (do $run_message $with_work 'fix: for Acme-Corp'))]
        ['a message naming the repository is refused', (do $refused (do $run_message $with_work "fix: x\n\nseen in secret-shop"))]
        ['a generic message passes', ((do $run_message $with_work 'fix: the work checkout').exit_code == 0)]
        ['a comment git strips passes', ((do $run_message $with_work "fix: x\n# acme-corp").exit_code == 0)]
        ['a machine without work passes', ((do $run_message $without_work 'fix: acme-corp').exit_code == 0)]
        ['a staged line naming work is refused', (do $refused (do $run_staged a.txt 'path = secret-shop'))]
        ['a staged path naming work is refused', (do $refused (do $run_staged secret-shop.txt 'x'))]
        ['a generic staged line is not refused', (not (do $refused (do $run_staged b.txt 'the client')))]
    ]
    for r in $results { print $"(if $r.ok { 'ok  ' } else { 'FAIL' }) ($r.name)" }
    cd /
    rm --recursive $dir
    if ($results | any {|r| not $r.ok }) { exit 1 }
}
