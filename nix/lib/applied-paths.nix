# Repository paths that Nix evaluates or builds, so changing one means the
# configuration has to be built and applied again. A trailing `/` is a directory
# prefix; anything else is one exact file.
#
# The post-* git hooks read this list directly (nix/modules/home/git-hooks.nix).
# CI's `changes` job decides whether to build before Nix is installed, so its
# paths-filter keeps its own copy in .github/workflows/nix-build.yaml, and
# nix/flake/checks.nix fails when that copy stops matching this list.
[
  "flake.nix"
  "flake.lock"
  "nix/"
  "agents/"
  "codex/AGENTS.md"
  "antigravity/GEMINI.md"
  "registry/"
  "karabiner/"
]
