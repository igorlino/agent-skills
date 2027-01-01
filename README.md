# agent-skills

![agent-skills banner. A terminal runs npx skills add igorlino/agent-skills --list, which finds 9 skills and lists them: biometric-1password, github-actions-assistant, prompt-cookbook-assistant, readme-banner-authoring, rumdl, sandbox-assistant, skill-assistant, tech-survey-assistant and upstream-release-assistant. Its last line says to use --skill with a name to install one.](docs/assets/banner.svg)

Skills for coding agents such as Claude Code, Codex and Cursor.
Each one gives your agent the judgment that a tool's `--help` does not: what to look at first, which choice fits your repository, what to check afterwards, and when to ask you.

[Skills](#skills) · [Install](#install) · [Use](#use) · [How the skills are made](#how-the-skills-are-made) · [Catalog](CATALOG.md) · [Changelog](CHANGELOG.md)

## What a skill changes

Take `rumdl` as an example.
Without the skill, an agent tends to turn on every rule and apply every automatic fix.
With the skill, the agent:

1. looks at your repository first: its existing checks, its tests, its generated files;
2. compares a few configurations on a copy, and asks you about the ones that rewrite many files;
3. fixes by hand what the automatic fix would get wrong;
4. commits the automatic reformat on its own, so you can review it at a glance.

## Skills

### In this repository

| Area | Skill | What your agent can do with it |
| --- | --- | --- |
| Markdown | [rumdl](skills/rumdl/SKILL.md) | Set up, extend or review Markdown linting with [rumdl](https://github.com/rvben/rumdl) |
| Documentation | [readme-banner-authoring](skills/readme-banner-authoring/SKILL.md) | Make the banner at the top of a README, with a terminal demo of real output |
| Secrets | [biometric-1password](skills/biometric-1password/SKILL.md) | Read a [1Password](https://www.1password.dev/cli/) secret from your desktop app without printing it |
| Skills | [skill-assistant](skills/skill-assistant/SKILL.md) | Decide whether something should be a skill, write and test one, and audit the skills you have |
| Dependencies | [upstream-release-assistant](skills/upstream-release-assistant/SKILL.md) | Know what a new release of a tool you depend on means for your project before you merge it |
| CI | [github-actions-assistant](skills/github-actions-assistant/SKILL.md) | Design, review, speed up and repair a GitHub Actions pipeline without losing what it proves |
| Security | [sandbox-assistant](skills/sandbox-assistant/SKILL.md) | Run a coding agent or an untrusted program isolated, and prove from inside that the setup holds |
| Documentation | [prompt-cookbook-assistant](skills/prompt-cookbook-assistant/SKILL.md) | Write, review and keep true the page that tells people what to say to use a repository's skills |
| Research | [tech-survey-assistant](skills/tech-survey-assistant/SKILL.md) | Survey what exists before you choose or build, novel tools included, and end in a recommendation |
| Web | [camoufox-assistant](skills/camoufox-assistant/SKILL.md) | Get a page that blocks a plain fetch, through [Camoufox](https://camoufox.com) in a container that cannot reach your machine |

`camoufox-assistant` is marked `internal`, so the skills CLI does not list it; install it by its name.
The Claude Code plugin includes it, with the others.

### In the repository of their tool

These skills are versioned with the tool they teach.

| Area | Skill | What your agent can do with it | Install from |
| --- | --- | --- | --- |
| Task runner | [justz-cli](https://github.com/igorlino/justz/tree/main/skills/justz-cli) | Run and troubleshoot the [justz](https://github.com/igorlino/justz) CLI on top of `just` | `igorlino/justz` |
| Task runner | [justfile-authoring](https://github.com/igorlino/justz/tree/main/skills/justfile-authoring) | Write discoverable, documented justfiles | `igorlino/justz` |
| Git | [gik-cli](https://github.com/igorlino/gik/tree/main/skills/gik-cli) | Find one of your git repositories by name with [gik](https://github.com/igorlino/gik), list them, and open one in a git client | `igorlino/gik` |
| Machine setup | [rigz-cli](https://github.com/igorlino/rigz/tree/main/skills/rigz-cli) | Check, set up and repair a developer machine on macOS, Linux and WSL2 with [rigz](https://github.com/igorlino/rigz), and choose the sandbox an agent runs in | `igorlino/rigz` |
| Machine setup | [rigz-overlay-authoring](https://github.com/igorlino/rigz/tree/main/skills/rigz-overlay-authoring) | Write an overlay for `rigz`: the commands, apps, editor extensions and aliases of one person, team or company, without a fork | `igorlino/rigz` |

[CATALOG.md](CATALOG.md) describes each skill in detail: what it teaches, the gap it fills, what it leaves out.
[CHANGELOG.md](CHANGELOG.md) lists what changed in each version.
The skills are also listed on [skills.sh](https://skills.sh/igorlino/agent-skills).

## Install

### With the skills CLI

The [skills CLI](https://github.com/vercel-labs/skills) needs Node.js 22.20 or later, and installs for Claude Code, Codex, Cursor and the other agents it supports.

**See the skills**, and install nothing:

```bash
npx skills add igorlino/agent-skills --list
```

**Install one**, into this project:

```bash
npx skills add igorlino/agent-skills --skill rumdl
```

| To | Run |
| --- | --- |
| Install a skill for every project | `npx skills add igorlino/agent-skills --skill rumdl -g` |
| Install the hidden skill, by name | `npx skills add igorlino/agent-skills --skill camoufox-assistant` |
| Install a skill from another repository | `npx skills add igorlino/justz --skill justfile-authoring` |
| Try a skill once, without installing | `npx skills use igorlino/agent-skills@rumdl --agent claude-code` |
| See whether an installed skill has a newer version | `npx skills check` |
| Update it | `npx skills update rumdl` |
| Remove it | `npx skills remove rumdl` |

### As a Claude Code plugin

```text
/plugin marketplace add igorlino/agent-skills
/plugin install agent-skills@igorlino
/plugin install justz@igorlino            # the justz skills, from the same marketplace
/plugin install gik@igorlino              # the gik skill, from the same marketplace
/plugin install rigz@igorlino             # the rigz skills, from the same marketplace
```

## Use

There is nothing to run.
Ask your agent in your own words, and it loads the skill when the request matches.
Three requests to copy:

**Find out why Markdown lint fails only in CI** · `rumdl` · changes nothing

```text
rumdl passes on my machine but fails in CI. Find out why.
```

The agent compares the two setups and reports the cause.

**Decide whether something should be a skill** · `skill-assistant` · changes nothing

```text
Should this workflow be a skill, and what do public skills already cover? The workflow: <what you do, in a sentence>
```

The answer is a verdict with its reasons.

**Add a banner to the README** · `readme-banner-authoring` · writes files

```text
Add an animated banner to the top of the README.
```

The agent proposes what the banner shows before it writes.

**[docs/prompts.md](docs/prompts.md) has a request for every skill listed above.**

## How the skills are made

- **Judgment, not a copy of the docs.**
  A skill links to the tool's docs and commands for facts, so it does not go stale with the next release.
- **Verified on a named version.**
  A claim or a pitfall is reproduced on the version in `metadata.tested-with` before it is written down.
  What could not be checked, such as a platform that was not at hand, is an open issue with the label [needs-verification](https://github.com/igorlino/agent-skills/issues?q=is%3Aissue+is%3Aopen+label%3Aneeds-verification).
- **Tested by a fresh agent.**
  An agent with only the skill runs a scenario from [evals/](evals/) on a repository it has not seen, and reports where the skill was unclear; those gaps are fixed before release.
- **Self-contained.**
  A skill links only to its own files or to full URLs, because it is installed without this repository.

## For agents

- Each skill is `skills/<name>/SKILL.md`: frontmatter with `name`, `description`, `compatibility` and `metadata.tested-with`, then a workflow, rules and a table of `references/` to load when needed.
- Load a reference only when `SKILL.md` points to it.
- When the installed tool disagrees with a skill, trust the tool, and report the difference as an issue.
- To change this repository, read [AGENTS.md](AGENTS.md).

## Feedback and contributing

| You have | Do this |
| --- | --- |
| A claim in a skill that is wrong for your tool version | Open an [issue](https://github.com/igorlino/agent-skills/issues) with the tool version, the command and what it printed |
| A tool that needs a skill | Open an issue: say what agents get wrong with it today |
| A change to make | Read [AGENTS.md](AGENTS.md); `just` lists the commands, and `just ci` must pass (needs `just`, [justz](https://github.com/igorlino/justz), rumdl, uv and shellcheck) |
| A new skill, or a skill's name changed | Also run `just banner-check --run` (needs Node.js 22.20 or later): the banner lists the skills |

## License

[MIT](LICENSE)
