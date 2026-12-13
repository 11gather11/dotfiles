# The suiko-lint hook every agent runs after it writes a file, as one
# derivation so each agent's hook calls the same command.
#
# The wrapper is where PATH is decided, and a hook whose jq is missing fails
# open, which for this one would mean silently never linting anything. grep is
# GNU's for -P, which the Japanese range test uses; macOS' own grep has no such
# flag. errexit is absent because a finding is suiko exiting non-zero.
{ pkgs }:
pkgs.writeShellApplication {
  name = "agent-suiko-lint";
  runtimeInputs = with pkgs; [
    jq
    suiko
    gnugrep
    gnused
    coreutils
  ];
  bashOptions = [
    "nounset"
    "pipefail"
  ];
  text = builtins.readFile ./suiko-lint.sh;
}
