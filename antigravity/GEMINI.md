## Project Instructions

- agy loads `AGENTS.md` and `GEMINI.md` as rules, never `CLAUDE.md`. When the working directory or a parent up to the repository root holds `CLAUDE.md`, `.claude/CLAUDE.md` or `CLAUDE.local.md` with no `AGENTS.md` or `GEMINI.md` beside it, read those files before starting: they are that project's instructions, and `CLAUDE.local.md` is the untracked personal part. Read the files their `@path` lines import too.
