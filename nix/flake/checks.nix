# Checks that are not linters. `nix flake check` runs these; nix/flake/git-hooks.nix
# contributes the pre-commit check alongside them.
{
  perSystem =
    { localPkgs, ... }:
    {
      # The review gate is a guard, and a guard that stopped guarding
      # looks exactly like one that works: every command still succeeds. It was
      # let through unnoticed once, so its behaviour is asserted here rather
      # than confirmed by hand.
      #
      # The gate under test is the wrapped derivation the gh wrapper actually runs,
      # not the bare script — see nix/lib/helpers/review-gate.nix.
      checks.review-gate =
        localPkgs.runCommand "review-gate-test"
          {
            nativeBuildInputs = [
              localPkgs.git
              localPkgs.jq
            ];
          }
          ''
            export HOME="$TMPDIR/home"
            mkdir -p "$HOME"

            bash ${../modules/home/programs/claude-code/review-gate-test.sh} \
              ${localPkgs.lib.getExe (import ../lib/helpers/review-gate.nix { pkgs = localPkgs; })}

            touch "$out"
          '';

      # The flake updater's first-parent walk, in Nushell. The test prints a line
      # per case and exits non-zero on a failure.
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

            NU_LIB_DIRS=${../../.github/actions} \
              nu --no-config-file ${../../.github/actions/flake-inputs.test.nu}

            touch "$out"
          '';
    };
}
