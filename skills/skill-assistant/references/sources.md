# Sources: format facts, limits and commands

Use this when you need a fact about the skill format, an agent or the skills CLI.
The documents below are the authority.
This file says where each fact is, what this skill relies on, and on which version it was checked.
When a document and this file disagree, the document is right and this file is stale.

## Contents

- [Documents](#documents)
- [Facts this skill relies on](#facts-this-skill-relies-on)
- [Commands of the skills CLI](#commands-of-the-skills-cli)
- [Lock files](#lock-files)
- [Not checked](#not-checked)

## Documents

| Subject | Document |
| --- | --- |
| The format: fields, limits, directories | <https://agentskills.io/specification> |
| Writing instructions well | <https://agentskills.io/skill-creation/best-practices> and <https://platform.claude.com/docs/en/agents-and-tools/agent-skills/best-practices> |
| Tuning a description, trigger tests | <https://agentskills.io/skill-creation/optimizing-descriptions> |
| Evaluating a skill's output | <https://agentskills.io/skill-creation/evaluating-skills> |
| Scripts inside a skill | <https://agentskills.io/skill-creation/using-scripts> |
| Claude Code: where skills load, name clashes, fields, the listing, usage report, turning a skill off, evaluation | <https://code.claude.com/docs/en/skills> |
| Claude Code: baseline evaluation of a plugin's skills | <https://code.claude.com/docs/en/plugin-evals> |
| An evaluation loop inside a conversation | Anthropic's `skill-creator`: <https://github.com/anthropics/skills/tree/main/skills/skill-creator> |
| The skills CLI and its directory of public skills | `npx skills --help`, <https://skills.sh> |
| A reference validator for the format | <https://github.com/agentskills/agentskills/tree/main/skills-ref> |

For another agent, read its own page on skills.
Where it loads skills from, which fields it reads and how it lists descriptions are not the same everywhere.

## Facts this skill relies on

Read on 2026-12-04. `scripts/skill-check.py` holds the same numbers as constants at its top.

| Fact | Source | Checked how |
| --- | --- | --- |
| `name`: 1 to 64 characters, lowercase letters, digits and single hyphens, no hyphen at either end, equal to the directory name | Specification | Read |
| `description`: 1 to 1024 characters | Specification | Read |
| `compatibility`: at most 500 characters | Specification | Read |
| `metadata`: a map from string keys to string values | Specification | Read |
| `SKILL.md` under 500 lines; file references one level deep | Specification (recommendations) | Read |
| A table of contents for a reference longer than 100 lines | Claude platform best practices | Read |
| Claude Code cuts `description` plus `when_to_use` at 1,536 characters in its listing | Claude Code skills page | Read |
| Claude Code gives the listing 1% of the model's context window by default and drops descriptions of the least-invoked skills beyond it | Claude Code skills page, "Skill descriptions are cut short" | Read |
| Claude Code does not load a skill folder named `synced` or `anthropic-skills` | Claude Code skills page | Read |
| In Claude Code, a personal or project skill named like a built-in command replaces it | Claude Code skills page, "Resolve skills that share a name" | Reproduced on Claude Code 2.1.331: with a personal skill named `skill-doctor` installed, `/skill-doctor` ran that skill, not the built-in usage report |
| Claude Code's usage report (`/skill-doctor`) needs v2.1.252 or newer | Claude Code skills page, "Find unused skills" | Read; not reproduced, see above |
| A skill can be turned off for a baseline run with `skillOverrides` | Claude Code skills page, "Evaluate and iterate on a skill" | Read |

## Commands of the skills CLI

Reproduced with skills CLI 1.10.1 (`npx skills --version`) on Linux.

| Command | What it did |
| --- | --- |
| `npx skills find <query>` | Printed matches as `owner/repo@skill N installs`, with no prompt when a query is given. The match is loose |
| `npx skills add <owner/repo> --list` | Listed the repository's skills with their descriptions; installed nothing |
| `npx skills use <owner/repo>@<skill>` | Printed the `SKILL.md`, wrapped in a sentence that tells an agent to follow it, and any security finding of the directory; installed nothing |
| `npx skills add <owner/repo> --skill <name> -y -a universal` | Installed into `.agents/skills/<name>` of the project and wrote `skills-lock.json` |
| `npx skills list` | Listed the project's installed skills with their source |
| `npx skills install --dry-run` | For an installed skill with a local edit: "does not match skills-lock.json; would restore the locked version". Changed nothing |
| `npx skills install -y` | Restored the locked version. The local edit was gone, with no warning beyond "Restored" |
| `npx skills update -p -y` | With no newer version at the source: reported "up to date" and left a local edit in place |
| `npx skills remove <name> -y` | Removed the skill and its entry in `skills-lock.json` |
| `git fetch --depth 1 https://github.com/<source> <commit>` into an empty repository, then `diff -r` against the installed directory | Showed the lines added to an edited install; changed nothing in the project |

Every command above was run with its input closed (`</dev/null`).
An agent's shell usually has no terminal; a command of this CLI that opens a menu will wait there.
Pass the names and `-y`.

## Lock files

Written by skills CLI 1.10.1.
Read them; do not write them.

| File | Scope | Per skill |
| --- | --- | --- |
| `skills-lock.json` in the project (`"version": 2`) | Skills installed into the project | `source`, `sourceType`, `skillPath`, `commit`, `computedHash` |
| `.skill-lock.json` in `.agents` under the home directory (`"version": 3`) | Skills installed with `--global` | `source`, `sourceUrl`, `sourceType`, `skillPath`, `commit`, `skillFolderHash`, `installedAt`, `updatedAt` |

The installed copy of a skill carries no mark of its own: its `SKILL.md` is the source's file unchanged.
The lock file is the only record of where it came from.

`skill-check.py` reads both files for the source and the commit.
It does not recompute the hashes; use `npx skills install --dry-run` to find an edited copy.

## Not checked

- Any agent other than Claude Code: where it loads skills from, how it lists descriptions, what it does with two skills of one name.
- `npx skills update` when the source has a newer version and the installed copy has a local edit.
- How the hashes in the lock files are computed.
- The skills CLI on macOS and Windows.
- Claude Code's usage report itself, and `claude plugin eval`: cited from the documents, not run.
