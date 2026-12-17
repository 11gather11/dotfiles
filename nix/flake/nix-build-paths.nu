# Fails when the `nix` paths-filter in a workflow differs from the expected
# globs, which checks.nix derives from nix/lib/applied-paths.nix. Entries under
# .github/ are CI's own and have no counterpart there.
def main [workflow: path, expected: string]: nothing -> nothing {
    let expected = $expected | from json
    let actual = open $workflow
    | get jobs.changes.steps
    | where id? == 'filter'
    | first
    | get with.filters
    | from yaml
    | get nix
    | where {|glob| not ($glob | str starts-with '.github/') }
    let missing = $expected | where {|glob| $glob not-in $actual }
    let unexpected = $actual | where {|glob| $glob not-in $expected }
    if ($missing | is-not-empty) or ($unexpected | is-not-empty) {
        error make {
            msg: ([
                $"($workflow | path basename): filters.nix does not match nix/lib/applied-paths.nix"
                $"missing: ($missing | to nuon)"
                $"unexpected: ($unexpected | to nuon)"
            ] | str join "\n")
        }
    }
}
