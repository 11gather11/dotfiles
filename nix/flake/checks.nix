# Checks that are not linters. `nix flake check` runs these; nix/flake/git-hooks.nix
# contributes the pre-commit check alongside them.
{
  perSystem =
    { localPkgs, ... }:
    {
      # The codex-review gate is a guard, and a guard that stopped guarding
      # looks exactly like one that works: every command still succeeds. It was
      # let through unnoticed once, so its behaviour is asserted here rather
      # than confirmed by hand.
      #
      # The gate under test is the wrapped derivation the gh wrapper actually runs,
      # not the bare script — see nix/lib/helpers/codex-review-gate.nix.
      checks.codex-review-gate =
        localPkgs.runCommand "codex-review-gate-test"
          {
            nativeBuildInputs = [
              localPkgs.git
              localPkgs.jq
            ];
          }
          ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME"

            bash ${../modules/home/programs/claude-code/codex-review-gate-test.sh} \
              ${localPkgs.lib.getExe (import ../lib/helpers/codex-review-gate.nix { pkgs = localPkgs; })}

            touch "$out"
          '';

      # The Nushell tests nothing ran: issue-harness's queue and spec rules, and
      # the flake updater's first-parent walk. Each test prints a line per case
      # and exits non-zero on a failure. The harness tests `use` their rules
      # module by a relative path, so they run from their own directory.
      checks.nushell-tests =
        localPkgs.runCommand "nushell-tests"
          {
            nativeBuildInputs = [
              localPkgs.nushell
              localPkgs.git
            ];
          }
          ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME"

            cd ${../../agents/skills/issue-harness/scripts}
            nu --no-config-file queue-test.nu
            nu --no-config-file spec-test.nu

            NU_LIB_DIRS=${../../.github/actions} \
              nu --no-config-file ${../../.github/actions/flake-inputs.test.nu}

            touch "$out"
          '';
    };
}
