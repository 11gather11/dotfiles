#!/usr/bin/env bash
# Keeps `gh pr create` behind a review of the tree the PR is opened from, by
# the other vendor's model than the one that wrote it.
#
# `run --by codex|gemini|claude` runs that model's review, one round of the
# review-loop skill, and, when it finishes with a verdict, records the commit it
# covered and who reviewed it. `pr -- <gh arguments>` is called by the `gh`
# wrapper (programs/gh.nix) before every gh command, and refuses `gh pr create`
# from a commit with no review by someone other than its author. `run` is
# called as codex-review-run, gemini-review-run and claude-review-run (see
# nix/packages/review-gate).
#
# The gate sits in front of gh rather than in each agent's hooks, so it holds
# for any agent that opens a PR on this machine, in a work checkout whose CI
# and branch protection are not ours to change as much as in our own, and a
# new agent needs no hook of its own. Matching argv also leaves nothing to
# parse: however the command is spelt — quoted, continued, behind `bash -c` —
# it reaches gh as words.
#
# The author is the nearest agent among gh's ancestors, by process name. A
# review counts when its reviewer is any vendor but the author's: the agents
# take turns writing, so no one reviewer can be fixed. With no agent among them a
# person typed the command, and the gate stays out of the way. The nearest one
# rather than an environment variable, which nested agents inherit from the
# outer one. A record from before reviewers were recorded is empty: it was
# Codex's.
#
# What is recorded is a commit, not the bare fact that some review ran
# somewhere. One marker shared by every project was opened by a review in any
# of them, so a review in one repository let an unreviewed PR out of another.
# Keying on the commit also shuts the gate again once commits are added after
# the review: those commits are exactly the ones nobody has looked at.
#
# The record is written when the review ends, not when it is asked for. The
# earlier version marked on the codex-review skill being invoked, and the Skill
# tool returns at load time, so the gate opened before any review had run.
#
# What this does not stop, so that the gate is not mistaken for more than it is.
# Each of these takes knowing the gate is there and going around it, which is a
# different thing from forgetting to review:
#
#   - opening the PR through the API instead, `gh api .../pulls -f title=x`.
#   - calling the real gh by its store path.
#   - writing a marker file by hand.
#   - reading the review's output and ignoring it. The marker says a review ran
#     to a verdict over this commit, not that the verdict was APPROVE.

set -uo pipefail

mode=${1:-}
marker_dir="${XDG_STATE_HOME:-$HOME/.local/state}/claude-codex-review"

# Prints the commit a ref names inside a directory, or nothing. Callers treat
# nothing as "no review".
commit_of() {
	git -C "$1" rev-parse --verify -q "$2^{commit}" 2>/dev/null
}

# Whether the commit was reviewed by someone other than the author. A record
# holds its reviewer's name; an empty one predates that and was Codex's.
reviewed_by_other() {
	local file="$marker_dir/$1" by
	[ -f "$file" ] || return 1
	by=$(head -n 1 "$file")
	[ "${by:-codex}" != "$author" ]
}

# The nearest agent among this process's ancestors: claude, gemini, codex,
# other (an agent of another vendor), or nothing when a person ran gh.
caller_agent() {
	local pid=$PPID name
	while [ "${pid:-0}" -gt 1 ]; do
		name=$(ps -o comm= -p "$pid" 2>/dev/null) || return
		case "${name##*/}" in
		claude) echo claude && return ;;
		agy | antigravity | gemini) echo gemini && return ;;
		codex) echo codex && return ;;
		grok | cursor-agent | opencode | kiro-cli | pi) echo other && return ;;
		esac
		pid=$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ')
	done
}

case "$mode" in
run)
	shift
	by=""
	if [ "${1:-}" = "--by" ]; then
		by=${2:-}
		shift 2
	fi
	[ "${1:-}" = "--" ] && shift
	case "$by" in
	codex | gemini | claude) ;;
	*)
		echo "review-run: --by is codex, gemini or claude, not '$by'" >&2
		exit 64
		;;
	esac

	# Decide what this review covers before it runs: commits added while it runs
	# were not part of what it read.
	covered=""
	prev=""
	for arg in "$@"; do
		case "$prev" in
		--commit) covered=$(commit_of . "$arg") ;;
		--base) covered=$(commit_of . HEAD) ;;
		esac
		case "$arg" in
		--commit=*) covered=$(commit_of . "${arg#--commit=}") ;;
		--base=*) covered=$(commit_of . HEAD) ;;
		esac
		prev=$arg
	done

	# A reviewer's shell would otherwise enter the project's dev environment
	# (zsh/zshenv), whose shellHook may install dependencies into the worktree.
	export SKIP_DIRENV=1

	# What the reviewer is told, built from the flags, so both vendors and every
	# round of review-loop get the same brief. It asks for a verdict and graded
	# findings, and later rounds carry the ledger.
	what="the uncommitted changes: git diff HEAD, and git status --short for untracked files"
	intent=""
	ledger=""
	focus=""
	model=()
	while [ $# -gt 0 ]; do
		case "$1" in
		--base) what="the changes on this branch: git diff ${2:-}...HEAD and git log ${2:-}..HEAD" && shift ;;
		--base=*) what="the changes on this branch: git diff ${1#--base=}...HEAD and git log ${1#--base=}..HEAD" ;;
		--commit) what="the commit ${2:-}: git show ${2:-}" && shift ;;
		--commit=*) what="the commit ${1#--commit=}: git show ${1#--commit=}" ;;
		--uncommitted) ;;
		--intent) intent=${2:-} && shift ;;
		--ledger)
			ledger=$(cat "${2:-}") || exit 66
			shift
			;;
		-m | --model) model=(--model "${2:-}") && shift ;;
		-*)
			echo "review-run: unknown flag '$1'" >&2
			exit 64
			;;
		*) focus=$1 ;;
		esac
		shift
	done
	brief="Review only. Do not edit, commit, push, comment on pull requests, or start subagents.
Repository: $PWD
Review: $what
Intent: ${intent:-not given; take it from the commits}
${focus:+Focus: $focus
}
Read the repository's CLAUDE.md or AGENTS.md for its standards, and the code around the change. Read files with your file tools, and run one read-only command per call (git diff, git log, git show, git status, rg), never joined with &&, ; or |: anything else is refused and ends the review. Find bugs, broken callers, fixes that treat a symptom instead of its cause, and mismatch with the intent. Skip style unless it hides a bug. Hold the change to the smallest that meets the intent: flag code, tests or guards it does not need. Other paths, rare cases, small costs and extra compatibility are nits.
blocker = the intended case is wrong. should = a real bug callers will hit, within the intent. nit = the rest.
${ledger:+
Earlier rounds, and how each finding was answered:
$ledger
Look again only at the ids still open and the code changed since; mark each earlier id resolved or still open, with the reason.
}
Reply in this form, keeping each finding's id from round to round:
VERDICT: APPROVE or CHANGES
S1 [blocker|should|nit] <file>:<line> <claim>. Fix: <suggestion>"

	out=$(mktemp)
	if [ "$by" = codex ]; then
		# Closed stdin, or codex waits for more input nobody will send. Read-only:
		# Codex's default sandbox may write the worktree, and a login shell's
		# direnv hook then reinstalls dependencies without network.
		codex exec --sandbox read-only "${model[@]}" "$brief" </dev/null | tee "$out"
		status=${PIPESTATUS[0]}
	elif [ "$by" = gemini ]; then
		[ ${#model[@]} -gt 0 ] || model=(--model "Gemini 4 Neon (High)")
		# Plan mode is what makes this read-only: print mode otherwise approves
		# every write and command unasked, and in plan mode a headless run denies
		# whatever antigravity.nix's permissions.allow does not name. A denial
		# ends the run with no reply and status 0, hence the verdict check below.
		agy -p "$brief" --mode plan "${model[@]}" </dev/null | tee "$out"
		status=${PIPESTATUS[0]}
	else
		# --allowedTools only spares the listed tools a prompt, and the settings'
		# auto mode would let any other through, so --tools narrows what exists and
		# manual mode refuses whatever the list does not name.
		claude -p "$brief" "${model[@]}" \
			--tools Read Grep Glob Bash --permission-mode manual \
			--allowedTools "Read" "Grep" "Glob" "Bash(git diff:*)" "Bash(git log:*)" "Bash(git show:*)" "Bash(git status:*)" </dev/null | tee "$out"
		status=${PIPESTATUS[0]}
	fi

	# The whole line, so the brief's own `VERDICT: APPROVE or CHANGES`, echoed
	# back by a reviewer that stopped short, does not count as one.
	grep -Eq '^[*#> ]*VERDICT:[* ]*(APPROVE|CHANGES)[* ]*$' "$out"
	verdict=$?
	rm -f "$out"
	if [ "$status" -ne 0 ]; then
		exit "$status"
	fi
	if [ "$verdict" -ne 0 ]; then
		echo "$by-review-run: the reviewer ended without a VERDICT line, so this is not a review." >&2
		exit 65
	fi
	if [ -z "$covered" ]; then
		# --uncommitted and a free-form prompt cover no commit a PR could be opened
		# from, so they are not a review of one.
		echo "$by-review-run: this scope covers no commit, so it does not open the PR gate. Use --base <branch> or --commit <sha>." >&2
		exit 0
	fi
	if mkdir -p "$marker_dir" && printf '%s\n' "$by" >"$marker_dir/$covered"; then
		echo "$by-review-run: recorded a review of $covered" >&2
	fi
	# A marker older than this belongs to a tree nobody is still opening a PR for,
	# and the directory otherwise grows one file per reviewed commit.
	find "$marker_dir" -type f -mtime +30 -delete 2>/dev/null || true
	exit 0
	;;

pr)
	shift
	author=""
	if [ "${1:-}" = "--author" ]; then
		author=${2:-}
		shift 2
	fi
	[ "${1:-}" = "--" ] && shift

	# The first two words that are not flags name the command. -R/--repo is the
	# one global flag that takes a value.
	words=()
	ref=HEAD
	while [ $# -gt 0 ]; do
		case "$1" in
		-R | --repo) shift ;;
		-H | --head) [ ${#words[@]} -ge 2 ] && ref=${2:-HEAD} && shift ;;
		--head=*) ref=${1#--head=} ;;
		-*) ;;
		*) words+=("$1") ;;
		esac
		shift
	done
	[ "${words[0]:-}" = pr ] || exit 0
	case "${words[1]:-}" in create | new) ;; *) exit 0 ;; esac

	# A PR from a fork names its head as <owner>:<branch>.
	ref=${ref#*:}

	[ -n "$author" ] || author=$(caller_agent)
	case "$author" in "" | none) exit 0 ;; esac

	sha=$(commit_of . "$ref")
	[ -n "$sha" ] || sha=$(commit_of . "origin/$ref")
	[ -n "$sha" ] && reviewed_by_other "$sha" && exit 0

	# Nothing is consumed on the way through: while the commit stays put the
	# review still covers the tree, and a second PR off it is as reviewed as the
	# first.
	case "$author" in
	claude) need="codex-review-run or gemini-review-run" ;;
	codex) need="claude-review-run or gemini-review-run" ;;
	gemini) need="codex-review-run or claude-review-run" ;;
	*) need="codex-review-run, gemini-review-run or claude-review-run" ;;
	esac
	echo "BLOCKED: No completed review by another vendor's model covers the commit this PR would be opened from. Run $need with --base <branch> (or --commit <sha>) in this checkout and let it finish, then open the PR from here." >&2
	exit 2
	;;
esac

exit 0
