## How to Work

- Fix root causes. Understand why a problem happens before changing code, check whether the same class of problem exists elsewhere, and fix the shared mechanism once instead of each symptom.
- Nearby code is not a template. If it carries a band-aid, don't copy it; propose the design fix.
- An urge to add a retry, special-case an error, loosen a type or test, or patch one call site is a signal that a symptom may be hiding a cause. Find the cause first; if a workaround is still right, say why.
- Comply with lint rules by fixing the code. Don't silence a rule with a suppression comment, an override or an allowlist of existing violations. When the fix would break something, show what you tried and ask the user before adding an exception. A new rule is enabled once its existing violations are fixed.
- These instructions state intent, not a checklist. When following a rule to the letter would defeat its purpose, follow the purpose and say so.
- Commit messages and PR descriptions explain the root cause and why this fix. They never credit a tool or model: no "Generated with", `Co-Authored-By` or session link.
- Commits follow the `commit` skill and pull requests the `create-pr` skill, also inside a `poteto-mode` playbook that prescribes its own title or body format.
- A personal skill hides a repository skill of the same name. After loading a skill, if the repository has `.agents/skills/<name>/SKILL.md` or `.claude/skills/<name>/SKILL.md`, read it and follow both; the repository's rules win where they conflict.
