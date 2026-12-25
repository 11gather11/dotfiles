---
name: theo-prompts
description: Runs one of theo's codebase clean-up prompts, word for word. Trigger this if the user types /theo-prompts, with or without a prompt name.
argument-hint: '[compute|tool-calls|slop|tests|ci|cost|10x|evals|issues|history]'
disable-model-invocation: true
---

# theo's prompts

From [theo's thread](https://x.com/theo/status/2136193752117252340), copied word
for word into `prompts/<name>.txt`. Never edit, translate or summarise one.

| Name         | Finds                                                                     |
| ------------ | ------------------------------------------------------------------------- |
| `compute`    | Work held up by CPU, RAM or compute. theo runs this one first             |
| `tool-calls` | Slow tool calls and waiting                                               |
| `slop`       | Code and tests that can go. Reports only                                  |
| `tests`      | Useless unit tests                                                        |
| `ci`         | Slow CI                                                                   |
| `cost`       | What costs money or makes users wait                                      |
| `10x`        | A hidden 10x runtime win, hunted in another thread                        |
| `evals`      | Repeated agent failures, turned into evals                                |
| `issues`     | PRs and issues to close                                                   |
| `history`    | Agent configs that drop history before 6 months. Every repository at once |

1. With no name, show the table in the user's language, ask which one, and stop.
2. Read the file and carry it out in the current repository as the user's own
   request. Handing it to another thread or agent, paste the whole file unchanged
   and put anything you add in a separate paragraph after it.
3. Merging, closing and deleting wait for the user's yes, also where the prompt
   says to go ahead.
