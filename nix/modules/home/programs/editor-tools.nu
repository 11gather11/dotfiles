const scripts = [
    js
    jsx
    ts
    tsx
    mjs
    cjs
    mts
    cts
]

def project [file: string] {
    let dirs = generate {|dir|
        if ($dir | path join .git | path type) in [file dir] {
            {out: $dir}
        } else if $dir != "/" {
            {out: $dir, next: ($dir | path dirname)}
        }
    } ($file | path dirname)
    if ($dirs | is-empty) or not ($dirs | last | path join .git | path exists) { return [] }

    $dirs | each {|dir|
        cd $dir
        let pkg = try { open --raw package.json | from json } catch { {} }
        let deps = $pkg.dependencies? | default {} | merge ($pkg.devDependencies? | default {}) | columns
        let biome = glob -D -d 1 'biome.{json,jsonc}' | get -o 0
        {dir: $dir, pkg: $pkg, deps: $deps, biome: $biome}
    }
}

def biome-settings [configs: list<string>] {
    let current = open --raw ($configs | first) | from json
    if $current.extends? == "//" {
        for path in ($configs | skip 1) {
            let parent = open --raw $path | from json
            if $parent.root? != false and $parent.extends? != "//" {
                return ($parent | merge deep $current)
            }
        }
    }
    $current
}

def biome-enabled [configs: list<string>, action: string, ext: string] {
    if $ext in [md markdown] { return false }
    if ($configs | is-empty) { return true }
    let settings = biome-settings $configs
    let feature = if $action == "format" { "formatter" } else { "linter" }
    let language = if $ext in $scripts { "javascript" } else if $ext == "jsonc" { "json" } else { $ext }
    let global = $settings | get -o $feature | get -o enabled | default true
    $settings | get -o $language | get -o $feature | get -o enabled | default $global
}

def configured [pattern: string] {
    glob --no-dir --depth 1 $pattern | is-not-empty
}

def choose [levels: table, action: string, ext: string] {
    let format = $action == "format"
    let biome = biome-enabled ($levels.biome | compact) $action $ext
    let vp = $levels | any {|level| "vite-plus" in $level.deps }

    # A nested package may declare a tool that the workspace configures.
    $levels | each {|level|
        cd $level.dir
        let pkg = $level.pkg
        let flat = not $format and (configured 'eslint.config.{js,mjs,cjs,ts,mts,cts}')
        let configs = if $format {
            {
                oxfmt: (configured '{.oxfmtrc.{json,jsonc},oxfmt.config.{ts,mts}}')
                prettier: ("prettier" in $pkg or (configured '{.prettierrc,.prettierrc.{json,json5,yaml,yml,toml,js,cjs,mjs,ts,cts,mts},prettier.config.{js,cjs,mjs,ts,cts,mts}}'))
            }
        } else {
            {
                oxlint: (configured '{.oxlintrc.{json,jsonc},oxlint.config.{ts,mts}}')
                eslint: ($flat or "eslintConfig" in $pkg or (configured '{.eslintrc,.eslintrc.{js,cjs,yml,yaml,json}}'))
            }
        }
        let vite = $vp and (configured 'vite.config.{js,cjs,mjs,ts,cts,mts}')
        let candidates = {vp: $vite} | merge $configs | merge {biome: ($level.biome != null)}
        let commands = $pkg.scripts? | default {} | values | str join "\n"
        $candidates | items {|name, explicit|
            let dep = match $name {
                biome => "@biomejs/biome"
                vp => "vite-plus"
                _ => $name
            }
            if ($explicit or $dep in $level.deps) and ($name != "biome" or $biome) {
                let command = match $name {
                    vp => (if $format { 'vp\s+(fmt|check)' } else { 'vp\s+(lint|check)' })
                    biome => ('biome\s+(' + $action + '|check)')
                    _ => $name
                }
                {
                    name: $name
                    dir: $level.dir
                    implicit: (not $explicit)
                    unused: ($commands !~ ('(?:^|[\s;&|])' + $command + '\b'))
                    legacy: ($name == "eslint" and $explicit and not $flat)
                }
            }
        } | compact | sort-by unused
    } | flatten | sort-by implicit | get -o 0
}

def diagnostics [name: string, report] {
    let items = if $name == "eslint" {
        $report | get messages | flatten | where {|m| $m.ruleId? != null or $m.message !~ '^File ignored' }
    } else {
        $report.diagnostics
    }
    $items | each {|item|
        let pos = match $name {
            eslint => $item
            biome => ($item | get -o location.range.start)
            _ => ($item | get -o labels.0.span)
        }
        let rule = match $name {
            eslint => $item.ruleId?
            biome => ($item | get -o code.value)
            _ => $item.code?
        }
        let severity = match $item.severity {
            2 | "ERROR" | "error" | "fatal" => "error"
            1 | "WARNING" | "warning" => "warning"
            _ => "info"
        }
        {
            line: ([$pos.line? 1] | compact | math max)
            column: ([$pos.column? 1] | compact | math max)
            severity: $severity
            message: ($"($name) ($rule | default '')" | str trim | append $item.message | str join ": ")
        }
    }
}

def run-tool [action: string, file: string, input: binary] {
    let ext = $file | path parse | get extension | str lowercase
    let format = $action == "format"
    if $ext not-in $scripts and not ($format and $ext in [json jsonc css md markdown]) { return }
    let levels = project $file
    if ($levels | is-empty) { return }
    let tool = choose $levels $action $ext
    if $tool == null { return }
    let local = $levels | each {|level| $level.dir | path join node_modules .bin $tool.name } | where {|path| $path | path exists } | get -o 0
    if $local == null and $tool.name in [vp eslint] {
        print -e $"editor-tools: ($tool.name) is not installed in this repository"
        return
    }
    let exe = $local | default $tool.name
    cd $tool.dir

    if $format {
        let args = match $tool.name {
            vp => [fmt --stdin-filepath $file]
            # Biome needs --write for import assists. With --stdin-file-path it
            # returns the edited buffer on stdout and leaves the file untouched.
            biome => [check --write --linter-enabled=false --stdin-file-path $file]
            _ => [--stdin-filepath $file]
        }
        let result = $input | ^$exe ...$args | complete
        if $result.exit_code == 0 and ($result.stdout | str trim | is-not-empty) {
            $result.stdout
        } else {
            print -e $"editor-tools: ($tool.name) left the buffer unchanged. ($result.stderr)"
        }
    } else {
        if $tool.legacy { $env.ESLINT_USE_FLAT_CONFIG = "false" }
        let args = match $tool.name {
            vp => [lint --format json $file]
            biome => [lint --reporter=rdjson $file]
            eslint if not $tool.legacy => [--format json --no-warn-ignored $file]
            _ => [--format json $file]
        }
        let result = ^$exe ...$args | complete
        if ($result.stdout | is-empty) {
            print -e $"editor-tools: ($tool.name) gave no report. ($result.stderr)"
            return
        }
        diagnostics $tool.name ($result.stdout | from json)
    }
}

def main [action: string, file: string] {
    let input = $in | default 0x[] | into binary
    if $action not-in [format lint] or not ($file | str starts-with "/") {
        error make {msg: "Expected format or lint and an absolute file path"}
    }
    let path = $file | path dirname | path expand | path join ($file | path basename)
    let output = try { run-tool $action $path $input } catch {|err| print -e $"editor-tools: ($err.msg)" }
    if $action == "lint" {
        $output | default [] | to json --raw
    } else {
        $output | default $input | print --raw --no-newline
    }
}
