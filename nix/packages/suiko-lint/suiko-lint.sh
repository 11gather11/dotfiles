# PostToolUse hook: read the files a write just produced and, when they hold
# Japanese prose, hand suiko's findings back to the agent that wrote them.
#
# Most of the Japanese written here is written by an agent — ADRs, design notes,
# the instruction files in this repository — and its tells are consistent:
# bold-label bullets, a predicate followed by a colon, sentences of one length,
# `修正を行う` where `修正する` would do. suiko names them at a line and column.
# The point of catching it here rather than in a pre-commit hook is that the
# agent is still holding the context it wrote them in.
#
# The first argument names the agent, since each says what it wrote and takes
# a remark back in its own way. The write has already happened, so this is a
# remark rather than a veto — nothing is reverted, and a finding that reads as
# noise can be left alone.
#
#   claude  `tool_input.file_path`; exit 2 with the remark on stderr.
#   codex   an apply_patch whose text is `tool_input.command`, naming each file
#           on an `*** Add File:`, `*** Update File:` or `*** Move to:` line,
#           relative to `cwd`; exit 2 with stderr, as for Claude Code.
#   agy     `toolCall.args.Path`; agy ignores a non-zero exit, so the remark is
#           appended to the tool's result through `overwriteResult` on stdout.

agent=${1:?usage: agent-suiko-lint claude|codex|agy}
input=$(cat)

case $agent in
claude) mapfile -t files < <(jq -r '.tool_input.file_path // empty' <<<"$input") ;;
codex)
	cwd=$(jq -r '.cwd // empty' <<<"$input")
	mapfile -t files < <(
		jq -r '.tool_input.command // empty' <<<"$input" |
			sed -n -E 's/^\*\*\* (Add File|Update File|Move to): (.*)$/\2/p' |
			while IFS= read -r path; do
				case $path in /*) echo "$path" ;; *) echo "$cwd/$path" ;; esac
			done
	)
	;;
agy) mapfile -t files < <(jq -r '.toolCall.args.Path // empty' <<<"$input") ;;
*)
	echo "agent-suiko-lint: unknown agent '$agent'" >&2
	exit 64
	;;
esac

remarks=""
for file in "${files[@]}"; do
	[[ -f $file ]] || continue
	case $file in
	*.md | *.markdown | *.txt) ;;
	*) continue ;;
	esac

	# Hiragana or katakana in the first part of the file. suiko is for Japanese
	# prose; an English document scores badly on rules that do not apply to it.
	head -c 20000 -- "$file" | grep -qP '[\x{3040}-\x{30ff}]' || continue

	# `tech` holds the thresholds calibrated for technical writing, which is what
	# this configuration and the repositories beside it contain. --fail-on warn
	# keeps the informational findings out of the agent's way: the bold-label
	# bullet is a house style in several ADRs here, while a forbidden phrase —
	# `深掘りする` and its relatives — is the kind that reads as machine-written.
	findings=$(suiko lint --genre tech --fail-on warn -- "$file" 2>&1) ||
		remarks+=$(printf 'suiko が %s の日本語に指摘を出した。直すか、意図した文体として残すかを判断する。\n\n%s\n\n' "$file" "$findings")
done

if [[ $agent == agy ]]; then
	if [[ -n $remarks ]]; then
		jq -n --argjson input "$input" --arg remarks "$remarks" \
			'{overwriteResult: (($input.result // "" | if type == "string" then . else tojson end) + "\n\n" + $remarks)}'
	else
		echo '{}'
	fi
	exit 0
fi

if [[ -n $remarks ]]; then
	printf '%s' "$remarks" >&2
	exit 2
fi
exit 0
