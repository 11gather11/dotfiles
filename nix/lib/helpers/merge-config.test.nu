use std/assert

# Runs merge-config the way an activation script does: a target the
# application also writes, and a generated file whose name has no extension.
def main [script: path] {
    let root = mktemp -d | path expand
    $env.XDG_STATE_HOME = $root | path join state

    let run = {|target, owned|
        let declared = $root | path join owned
        $owned | save --force $declared
        ^$script $target $declared | complete
    }
    let merge = {|target, owned|
        let result = do $run $target $owned
        assert equal $result.exit_code 0 $result.stderr
        open $target
    }

    # A missing target is created, parent directories included
    let json = $root | path join "Application Support" settings.json
    let first = '{"ui":{"theme":"dark","size":13},"rules":["a","b"],"gone":1}'
    assert equal (do $merge $json $first) ($first | from json)

    # What the application wrote stays, at the top level and inside a declared
    # record; a value it changed under a declared key is set back
    {
        ui: {
            theme: light
            size: 13
            window: [10 20]
        }
        rules: [a b c]
        gone: 1
        trusted: {hook: abc}
    } | to json | save --force $json
    assert equal (do $merge $json $first) {
        ui: {theme: dark, size: 13, window: [10 20]}
        rules: [a b]
        gone: 1
        trusted: {hook: abc}
    }

    # Keys no longer declared are removed at both levels, and only those
    let second = '{"ui":{"theme":"dark"},"rules":[],"cleared":null}'
    let expected = {
        ui: {
            theme: dark
            window: [10 20]
        }
        rules: []
        trusted: {hook: abc}
        cleared: null
    }
    assert equal (do $merge $json $second) $expected

    # A second switch with nothing changed changes nothing
    let bytes = open --raw $json
    assert equal (do $merge $json $second) $expected
    assert equal (open --raw $json) $bytes

    # A target that does not parse fails the switch and is left as it was
    '{"half": ' | save --force $json
    assert not equal (do $run $json $second).exit_code 0
    assert equal (open --raw $json) '{"half": '

    # TOML, and a record of its own for each target
    let toml = $root | path join config.toml
    "theme = 'light'\n[hooks.state]\ntrusted = 'abc'\n" | save $toml
    assert equal (do $merge $toml "theme = 'terminal'\n[features]\nhooks = true\n") {
        theme: terminal
        hooks: {state: {trusted: abc}}
        features: {hooks: true}
    }
    assert equal (do $merge $toml "[features]\nhooks = true\n") {
        hooks: {state: {trusted: abc}}
        features: {hooks: true}
    }

    rm --recursive $root
    print 'merge-config checks passed'
}
