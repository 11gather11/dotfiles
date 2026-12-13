{ lib }:
{
  # Re-export all helper modules
  activation = import ./activation.nix { inherit lib; };

  # Colour scheme names, one spelling per tool
  theme = import ./theme.nix { inherit lib; };

  # agents/AGENTS.md with its imports inlined, plus per-agent text
  globalInstructions = import ./global-instructions.nix { inherit lib; };

  # User configuration (requires config to be passed)
  mkUser = config: import ./user.nix { inherit config; };

  # The PR review gate (requires pkgs to be passed)
  reviewGate = pkgs: import ./review-gate.nix { inherit pkgs; };

  # The hook that lints the Japanese an agent just wrote (requires pkgs)
  suikoLint = pkgs: import ./suiko-lint.nix { inherit pkgs; };

  # gh behind that gate (requires pkgs to be passed)
  gatedGh =
    pkgs:
    import ./gated-gh.nix {
      inherit pkgs;
      reviewGate = import ./review-gate.nix { inherit pkgs; };
    };

  # writers.writeNu with the script checked at build time (requires pkgs)
  writeNu = pkgs: import ./write-nu.nix { inherit pkgs; };

  # Merges declared keys into a config file an application also writes
  # (requires pkgs to be passed)
  mergeConfig =
    pkgs:
    import ./merge-config.nix {
      inherit pkgs;
      writeNu = import ./write-nu.nix { inherit pkgs; };
    };
}
