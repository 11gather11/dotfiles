# Checks that are not linters. `nix flake check` runs these; nix/flake/git-hooks.nix
# contributes the pre-commit check alongside them.
{ helpers, ... }:
{
  perSystem =
    { localPkgs, ... }:
    {
      checks = {
        editor-tools =
          localPkgs.runCommand "editor-tools-test"
            {
              nativeBuildInputs = with localPkgs; [
                nushell
                oxfmt
                oxlint
                biome
                prettier
              ];
            }
            ''
              export HOME="$TMPDIR/home"
              mkdir -p "$HOME"
              nu --no-config-file ${../modules/home/programs/editor-tools.test.nu} \
                ${../modules/home/programs/editor-tools.nu}
              touch "$out"
            '';

        # merge-config rewrites files the applications keep their own state in,
        # so a mistake there loses settings nobody declared.
        merge-config =
          localPkgs.runCommand "merge-config-test" { nativeBuildInputs = [ localPkgs.nushell ]; }
            ''
              export HOME="$TMPDIR/home"
              mkdir -p "$HOME"
              nu --no-config-file ${../lib/helpers/merge-config.test.nu} \
                ${helpers.mergeConfig localPkgs}
              touch "$out"
            '';

        # The review gate is a guard, and a guard that stopped guarding
        # looks exactly like one that works: every command still succeeds. It was
        # let through unnoticed once, so its behaviour is asserted here rather
        # than confirmed by hand.
        #
        # The gate under test is the wrapped derivation the gh wrapper actually runs,
        # not the bare script — see nix/lib/helpers/review-gate.nix.
        review-gate =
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
        nushell-tests =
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

        # CI's paths-filter cannot read nix/lib/applied-paths.nix, so its copy is
        # compared here: a path missing from it builds nothing on a pull request
        # that breaks the configuration.
        nix-build-paths =
          localPkgs.runCommand "nix-build-paths"
            {
              nativeBuildInputs = [ localPkgs.nushell ];
              expected = builtins.toJSON (
                map (path: if localPkgs.lib.hasSuffix "/" path then "${path}**" else path) (
                  import ../lib/applied-paths.nix
                )
              );
            }
            ''
              nu --no-config-file ${./nix-build-paths.nu} \
                ${../../.github/workflows/nix-build.yaml} "$expected"

              touch "$out"
            '';
      };
    };
}
