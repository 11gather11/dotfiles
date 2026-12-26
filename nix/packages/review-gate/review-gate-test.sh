#!/usr/bin/env bash
# Tests for review-gate.sh. Runs as a flake check; see nix/flake/checks.nix.
#
# The first case is the one that matters most: it is the failure that was
# actually observed first — a review in one repository opening the gate for a PR
# in another.
#
# The author is passed with --author: who calls gh is read from the process
# tree, which a test cannot stand in for.

set -uo pipefail

gate=${1:?usage: review-gate-test.sh <path to review-gate.sh>}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

export XDG_STATE_HOME="$work/state"

# Stand-ins for codex, agy and claude. The gate only needs to know whether the review
# ran to a verdict: its exit status, and a VERDICT line unless FAKE_NO_VERDICT
# is set.
fakebin="$work/bin"
mkdir -p "$fakebin"
# With FAKE_ARGS set, each also writes the arguments it was given there, one
# per line, for the cases that check what the reviewer is told.
for fake in codex:FAKE_CODEX_STATUS agy:FAKE_AGY_STATUS claude:FAKE_CLAUDE_STATUS; do
	printf '#!/bin/sh\n[ -n "${FAKE_ARGS:-}" ] && printf "%%s\\n" "$@" >"$FAKE_ARGS"\n[ -n "${FAKE_NO_VERDICT:-}" ] || echo "${FAKE_VERDICT:-VERDICT: APPROVE}"\nexit "${%s:-0}"\n' "${fake#*:}" >"$fakebin/${fake%%:*}"
	chmod +x "$fakebin/${fake%%:*}"
done

failures=0

# Every commit carries distinct content. Empty commits would not do: under a
# fixed clock — which is what the sandbox this runs in provides — two repos
# committing the same empty tree with the same author and message land on the
# same SHA, and the cross-repository case would then pass for the wrong reason.
mkrepo() {
	git -C "$work" init -q "$1"
	echo "$1" >"$work/$1/marker"
	git -C "$work/$1" add marker
	git -C "$work/$1" -c user.email=t@example -c user.name=t commit -q -m "init $1"
}

commit() {
	echo "$2" >>"$work/$1/marker"
	git -C "$work/$1" add marker
	git -C "$work/$1" -c user.email=t@example -c user.name=t commit -q -m "$2"
}

# Runs a review in a directory, the way gemini-review-run does unless --by
# names another reviewer.
review() {
	local dir=$1
	shift
	[ "${1:-}" = --by ] || set -- --by gemini "$@"
	(cd "$dir" && PATH="$fakebin:$PATH" bash "$gate" run "$@" >/dev/null 2>&1)
}

# Runs the gate as the gh wrapper does, from a directory, for the gh
# arguments given (`pr create --fill` by default) as `author` (claude by
# default). Echoes the exit status so a blocked call does not abort the run.
check() {
	local dir=$1 author=${2:-claude}
	shift 2 2>/dev/null || shift
	[ $# -gt 0 ] || set -- pr create --fill
	(cd "$dir" 2>/dev/null && bash "$gate" pr --author "$author" -- "$@" >/dev/null 2>&1)
	echo $?
}

expect() {
	local label=$1 want=$2 got=$3
	if [ "$want" = "$got" ]; then
		echo "ok    $label"
	else
		echo "FAIL  $label (want exit $want, got $got)"
		failures=$((failures + 1))
	fi
}

mkrepo repo_a
mkrepo repo_b
mkdir -p "$work/plain"

# The first reported hole.
review "$work/repo_a" --base main
expect "review in one repo does not open the gate in another" 2 "$(check "$work/repo_b")"

# The gate still opens where the review actually happened.
expect "review opens the gate in the repo it ran in" 0 "$(check "$work/repo_a")"

# And it is not spent by opening: same tree, still reviewed.
expect "marker is not consumed by a passing check" 0 "$(check "$work/repo_a")"

# Commits added after the review are the unreviewed ones.
commit repo_a later
expect "a commit added after the review shuts the gate" 2 "$(check "$work/repo_a")"

# Fail closed rather than falling back to a marker every project shares.
expect "a cwd that is not a repository is refused" 2 "$(check "$work/plain")"

# The record is written when a review ends. Asking for one is not a review: the
# earlier gate opened on the skill loading, before anything had been read.
mkrepo repo_c
FAKE_AGY_STATUS=1 review "$work/repo_c" --base main
expect "a review that failed does not open the gate" 2 "$(check "$work/repo_c")"

# agy ends with status 0 and no reply when a tool it reached for was denied.
FAKE_NO_VERDICT=1 review "$work/repo_c" --base main
expect "a review that ended without a verdict does not open the gate" 2 "$(check "$work/repo_c")"
FAKE_VERDICT="VERDICT: APPROVE or CHANGES" review "$work/repo_c" --base main
expect "the brief's verdict template echoed back is not a verdict" 2 "$(check "$work/repo_c")"

review "$work/repo_c" --uncommitted
expect "a review of uncommitted changes does not open the gate" 2 "$(check "$work/repo_c")"

review "$work/repo_c" "look for bugs"
expect "a free-form review does not open the gate" 2 "$(check "$work/repo_c")"

old_c=$(git -C "$work/repo_c" rev-parse HEAD)
commit repo_c second
review "$work/repo_c" --commit "$old_c"
expect "a review of an older commit does not open the gate for HEAD" 2 "$(check "$work/repo_c")"

review "$work/repo_c" --commit HEAD
expect "a review of the HEAD commit opens the gate" 0 "$(check "$work/repo_c")"

# A review counts only when someone other than the author made it: Gemini's
# for what Claude wrote, Claude's for what Gemini wrote. Without the author, a
# worker reviewing its own code with its own model opened the gate.
mkrepo repo_d
review "$work/repo_d" --by claude --base main
expect "a Claude review does not open the gate for Claude's own PR" 2 "$(check "$work/repo_d")"
expect "a Claude review opens the gate for a PR Gemini wrote" 0 "$(check "$work/repo_d" gemini)"
commit repo_d by-gemini
review "$work/repo_d" --by gemini --base main
expect "a Gemini review does not open the gate for Gemini's own PR" 2 "$(check "$work/repo_d" gemini)"
expect "a Gemini review opens the gate for a PR Claude wrote" 0 "$(check "$work/repo_d")"
expect "a Gemini review opens the gate for a PR Codex wrote" 0 "$(check "$work/repo_d" codex)"
FAKE_CLAUDE_STATUS=1 review "$work/repo_d" --by claude --base main
expect "a Claude review that failed leaves the earlier record as it was" 2 "$(check "$work/repo_d" gemini)"
commit repo_d by-codex
review "$work/repo_d" --by codex --base main
expect "a Codex review does not open the gate for Codex's own PR" 2 "$(check "$work/repo_d" codex)"
expect "a Codex review opens the gate for a PR Claude wrote" 0 "$(check "$work/repo_d")"
expect "a Codex review opens the gate for a PR Gemini wrote" 0 "$(check "$work/repo_d" gemini)"
FAKE_CODEX_STATUS=1 review "$work/repo_d" --by codex --base main
expect "a Codex review that failed leaves the earlier record as it was" 0 "$(check "$work/repo_d")"

# Records from before reviewers were named are empty files, all of them Codex
# reviews: they keep opening the gate for Claude, and only for Claude.
commit repo_d legacy
: >"$XDG_STATE_HOME/claude-codex-review/$(git -C "$work/repo_d" rev-parse HEAD)"
expect "an unnamed record still opens the gate for Claude" 0 "$(check "$work/repo_d")"
expect "an unnamed record does not open the gate for Codex" 2 "$(check "$work/repo_d" codex)"

(cd "$work/repo_d" && bash "$gate" run --by grok --base main >/dev/null 2>&1)
expect "an unknown reviewer is refused" 64 "$?"

# Each round of review-loop is one run: the reviewer has no history, so the
# intent and the ledger of earlier rounds have to reach it in the brief.
printf 'S1 fixed: guard added\n' >"$work/ledger"
for by in codex gemini claude; do
	FAKE_ARGS="$work/args" review "$work/repo_d" --by "$by" --base main --intent "fix the parser" --ledger "$work/ledger"
	grep -q 'git diff main...HEAD' "$work/args" &&
		grep -q '^Intent: fix the parser$' "$work/args" &&
		grep -q '^S1 fixed: guard added$' "$work/args" &&
		grep -q '^VERDICT: APPROVE or CHANGES$' "$work/args"
	expect "the $by brief carries the scope, intent, ledger and reply form" 0 "$?"
	grep -qx -- '--model' "$work/args"
	expect "$by inherits its configured model by default" 1 "$?"
	FAKE_ARGS="$work/args" review "$work/repo_d" --by "$by" --base main --model chosen-model
	grep -A1 -x -- '--model' "$work/args" | grep -qx chosen-model
	expect "$by accepts an explicit model" 0 "$?"
done

(cd "$work/repo_d" && PATH="$fakebin:$PATH" bash "$gate" run --by gemini --base main --ledger "$work/missing" >/dev/null 2>&1)
expect "a ledger that cannot be read stops the run" 66 "$?"
(cd "$work/repo_d" && PATH="$fakebin:$PATH" bash "$gate" run --by gemini --bsae main >/dev/null 2>&1)
expect "an unknown flag is refused rather than reviewing something else" 64 "$?"

# The PR is opened from the checkout gh runs in, or from the branch --head
# names.
git -C "$work/repo_b" worktree add -q -b feature "$work/repo_b_wt"
echo feature >>"$work/repo_b_wt/marker"
git -C "$work/repo_b_wt" add marker
git -C "$work/repo_b_wt" -c user.email=t@example -c user.name=t commit -q -m feature
review "$work/repo_b" --base main
expect "a review of the main checkout does not open a PR from the worktree" 2 "$(check "$work/repo_b_wt")"
review "$work/repo_b_wt" --base main
expect "a review of the worktree opens a PR from the worktree" 0 "$(check "$work/repo_b_wt")"
expect "--head names the branch whose commit is checked" 0 \
	"$(check "$work/repo_b" claude pr create --head feature --fill)"
expect "--head= names it too" 0 "$(check "$work/repo_b" claude pr create --head=feature --fill)"
expect "--head with a fork's owner names the branch after it" 0 \
	"$(check "$work/repo_b" claude pr create --head someone:feature --fill)"
expect "--head= with a fork's owner names it too" 0 \
	"$(check "$work/repo_b" claude pr create --head=someone:feature --fill)"
git -C "$work/repo_b" branch -q unreviewed feature
git -C "$work/repo_b" switch -q unreviewed
commit repo_b unreviewed
expect "--head with a fork's owner still needs that branch reviewed" 2 \
	"$(check "$work/repo_b_wt" claude pr create --head someone:unreviewed --fill)"
expect "-R before the command does not hide it" 2 "$(check "$work/plain" claude -R x/y pr create --fill)"
expect "gh pr new is gh pr create" 2 "$(check "$work/plain" claude pr new --fill)"

# Any other agent may have either vendor's review; a person needs none.
mkrepo repo_e
expect "another agent is refused without a review" 2 "$(check "$work/repo_e" other)"
review "$work/repo_e" --by claude --base main
expect "another agent passes with Claude's review" 0 "$(check "$work/repo_e" other)"
commit repo_e more
review "$work/repo_e" --by gemini --base main
expect "another agent passes with Gemini's review" 0 "$(check "$work/repo_e" other)"
expect "a person is not gated" 0 "$(check "$work/plain" none)"

# Every other gh command goes straight through.
expect "an unrelated gh command is untouched" 0 "$(check "$work/plain" claude pr view 1)"
expect "gh pr list is untouched" 0 "$(check "$work/plain" claude pr list)"
expect "gh with no arguments is untouched" 0 "$(check "$work/plain" claude --version)"

# Nothing above proves the suite is watching the gate rather than agreeing with
# itself: every refusal would also pass against a gate that refuses everything.
# Remove the one thing that makes a refusal a refusal, and the refusals have to
# stop — otherwise these cases are not reading the gate.
broken="$work/broken-gate"
sed 's/exit 2/exit 0/' "$gate" >"$broken"
(cd "$work/plain" && bash "$broken" pr --author claude -- pr create >/dev/null 2>&1)
expect "a gate with its refusal removed stops refusing" 0 "$?"

# And the other direction: a gate that opens everything would pass every "0"
# above. Make the marker check always succeed, and a refusal that depended on
# a missing review has to disappear.
lenient="$work/lenient-gate"
sed 's/reviewed_by_other "\$sha" \&\& exit 0/exit 0/' "$gate" >"$lenient"
if cmp -s "$gate" "$lenient"; then
	expect "the lenient mutation was applied" changed unchanged
fi
(cd "$work/repo_c" && bash "$lenient" pr --author codex -- pr create >/dev/null 2>&1)
expect "a gate that ignores missing reviews stops refusing unreviewed commits" 0 "$?"

echo
if [ "$failures" -eq 0 ]; then
	echo "all passed"
else
	echo "$failures failed"
	exit 1
fi
