# The global instructions as one file, for agents that cannot follow
# agents/AGENTS.md's `@` imports: Claude Code alone resolves them, so the
# import lines are dropped and the fragments they name appended in the same
# order, then any text only that agent needs. Edits therefore reach these
# agents only after nix run .#switch.
{ lib }:
extraTexts:
let
  sharedImportPrefix = "@~/.config/claude/shared/";
  globalLines = lib.splitString "\n" (builtins.readFile ../../../agents/AGENTS.md);
  isSharedImport = lib.hasPrefix sharedImportPrefix;
  sharedFragments = map (
    line: ../../../agents/shared + "/${lib.removePrefix sharedImportPrefix line}"
  ) (lib.filter isSharedImport globalLines);
  # Each import sits in its own paragraph, so removing them leaves runs of
  # blank lines; each run becomes one.
  globalText = lib.concatStringsSep "\n" (
    lib.foldl' (
      acc: line: if line == "" && acc != [ ] && lib.last acc == "" then acc else acc ++ [ line ]
    ) [ ] (lib.filter (line: !isSharedImport line) globalLines)
  );
in
lib.concatStringsSep "\n" ([ globalText ] ++ map builtins.readFile sharedFragments ++ extraTexts)
