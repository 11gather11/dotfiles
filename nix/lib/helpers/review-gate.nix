# The gate that keeps `gh pr create` behind a completed review by the other
# vendor's model: Gemini for what Claude wrote, Claude for what Gemini wrote.
#
# Defined here rather than beside the gh wrapper that calls it so the flake
# check in nix/flake/checks.nix tests the very derivation that ships. Testing
# the bare .sh instead would leave the wrapper untested, and the wrapper is
# where PATH and the bash options are decided — a gate that fails open because
# ps was missing is a gate that is not there.
#
# errexit is deliberately absent: the script reads a HEAD that may
# legitimately not exist, and under `set -e` that assignment would end the
# script with a status other than the refusal.
{ pkgs }:
pkgs.writeShellApplication {
  name = "agent-review-gate";
  runtimeInputs = with pkgs; [
    git
    ps
    coreutils
    findutils
    gnugrep
  ];
  bashOptions = [
    "nounset"
    "pipefail"
  ];
  text = builtins.readFile ../../modules/home/programs/claude-code/review-gate.sh;
}
