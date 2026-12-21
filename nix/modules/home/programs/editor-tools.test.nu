use std/assert

def main [script: path] {
    let chooser = $script | path expand
    let root = mktemp -d | path expand
    let sub = $root | path join "nested [app]"
    let file = $sub | path join example.js
    let disk = "debugger;\n"
    let buffer = 'const x="ok"'
    let format = {|path, text|
        let result = $text | ^$nu.current-exe -n --stdin $chooser format $path | complete
        assert equal $result.exit_code 0 $result.stderr
        $result.stdout
    }
    let lint = {||
        ^$nu.current-exe -n $chooser lint $file | from json
    }

    mkdir $sub
    $disk | save $file
    '{"singleQuote":true}' | save ($root | path join .oxfmtrc.json)
    '{"rules":{"no-debugger":"error"}}' | save ($root | path join .oxlintrc.json)
    assert equal (do $format $file $buffer) $buffer
    assert equal (do $lint) []

    mkdir ($root | path join .git)
    assert equal (do $format $file $buffer) "const x = 'ok';\n"
    let issue = (do $lint).0
    assert equal [$issue.line $issue.column $issue.severity] [1 1 error]
    assert ($issue.message =~ 'oxlint.*no-debugger')

    let biome = $sub | path join biome.jsonc
    '{"formatter":{"enabled":false},/* inherit Oxfmt */}' | save $biome
    assert equal (do $format $file $buffer) "const x = 'ok';\n"
    assert ((do $lint).0.message =~ 'biome.*noDebugger')
    '{"assist":{"actions":{"source":{"organizeImports":"on"}}}}' | save -f $biome
    let imports = "import {z} from 'z';\nimport {a} from 'a';\nconsole.log(z,a);\n"
    assert ((do $format $file $imports) | str starts-with 'import { a } from "a";')
    assert equal (open --raw $file) $disk

    '{"formatter":{"enabled":false},"linter":{"enabled":false}}' | save ($root | path join biome.json)
    '{"extends":"//"}' | save -f $biome
    assert equal (do $format $file $buffer) "const x = 'ok';\n"
    assert ((do $lint).0.message =~ 'oxlint.*no-debugger')
    '{"root":false}' | save -f $biome
    assert equal (do $format $file $buffer) "const x = \"ok\";\n"
    assert ((do $lint).0.message =~ 'biome.*noDebugger')

    "gitdir: elsewhere" | save ($sub | path join .git)
    '{}' | save ($sub | path join .prettierrc)
    assert equal (do $format ($sub | path join note.md) "#   Title") "# Title\n"
    '{"javascript":{"formatter":{"enabled":false}}}' | save -f $biome
    '{"dependencies":{"vite":"*","@biomejs/biome":"*"}}' | save ($sub | path join package.json)
    'export default {}' | save ($sub | path join vite.config.ts)
    rm ($sub | path join .prettierrc)
    for text in ["" "\r\n\r\n" $buffer] {
        assert equal (do $format $file $text) $text
    }

    '{"devDependencies":{"prettier":"*"}}' | save -f ($sub | path join package.json)
    assert equal (do $format $file $buffer) "const x = \"ok\";\n"

    let bin = $root | path join node_modules .bin
    mkdir $bin
    ^ln -s (which "true" | get 0.path) ($bin | path join oxfmt)
    assert equal (do $format ($root | path join new.ts) $buffer) $buffer
    rm -r $root
}
