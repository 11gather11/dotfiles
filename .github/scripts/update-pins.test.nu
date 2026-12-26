use std/assert
use update-pins.nu [describe-update parse-sha256]

def check-parse-sha256 [] {
    let hex = '7ffda554d317924bce61c37c2712f0281762403fa2216a706dbc1b2047b0514e'
    assert equal (parse-sha256 $"($hex)  suiko-v0.5.0-aarch64-apple-darwin.tar.gz\n") $hex
    assert equal (parse-sha256 $"($hex | str uppercase)\n") $hex

    let failed = (
        try {
            parse-sha256 'not-a-hash'
            false
        } catch {
            true
        }
    )
    assert $failed
}

def check-describe-update [] {
    let before = {
        suiko: {version: '0.4.3'}
        simple-lsp-client: {version: '0.1.22'}
    }

    let unchanged = (describe-update $before $before)
    assert ($unchanged.moved | is-empty)
    assert equal $unchanged.title ''

    let one = describe-update $before ($before | update suiko.version '0.5.0')
    assert equal $one.title 'chore(nix): update suiko 0.4.3 -> 0.5.0'
    assert ($one.body has '| `suiko` | `0.4.3` | `0.5.0` |')

    let both = (
        describe-update $before {
            suiko: {version: '0.5.0'}
            simple-lsp-client: {version: '0.1.23'}
        }
    )
    assert equal $both.title 'chore(nix): update 2 pinned packages'
    assert ($both.body has '| `suiko` | `0.4.3` | `0.5.0` |')
    assert ($both.body has '| `simple-lsp-client` | `0.1.22` | `0.1.23` |')
}

def main [] {
    check-parse-sha256
    check-describe-update
    print 'Pinned package updater checks passed'
}
