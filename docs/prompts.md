# What to say

One request for each skill, to copy into your agent.
The skills load by themselves when a request matches, so your own words work too; each request here started its skill in a test.
The [README](../README.md#install) says how to install the skills.

> [!NOTE]
> Text in angle brackets, such as `<tool>`, stands for a fact of yours: replace it, brackets included.

The last column says what happens when you send the request: the agent changes nothing, plans or asks before it acts, or writes files.

| Area | You want to | Skill | What to expect |
| --- | --- | --- | --- |
| Markdown | [Find out why Markdown lint fails only in CI](#find-out-why-markdown-lint-fails-only-in-ci) | `rumdl` | [Changes nothing](#changes-nothing) |
| Skills | [Decide whether something should be a skill](#decide-whether-something-should-be-a-skill) | `skill-assistant` | [Changes nothing](#changes-nothing) |
| Dependencies | [Know whether a tool upgrade is safe to merge](#know-whether-a-tool-upgrade-is-safe-to-merge) | `upstream-release-assistant` | [Changes nothing](#changes-nothing) |
| CI | [Find out why CI is slow before you change it](#find-out-why-ci-is-slow-before-you-change-it) | `github-actions-assistant` | [Changes nothing](#changes-nothing) |
| Research | [Find out what exists before you build](#find-out-what-exists-before-you-build) | `tech-survey-assistant` | [Changes nothing](#changes-nothing) |
| Git | [Find one of your repositories by name](#find-one-of-your-repositories-by-name) | `gik-cli` | [Changes nothing](#changes-nothing) |
| Task runner | [See what commands a project has](#see-what-commands-a-project-has) | `justz-cli` | [Changes nothing](#changes-nothing) |
| Machine setup | [Find out what is wrong with your machine](#find-out-what-is-wrong-with-your-machine) | `rigz-cli` | [Changes nothing](#changes-nothing) |
| Web | [Get a page that blocks a plain fetch](#get-a-page-that-blocks-a-plain-fetch) | `camoufox-assistant` | [Plans or asks first](#plans-or-asks-first) |
| Security | [Run something you do not trust](#run-something-you-do-not-trust) | `sandbox-assistant` | [Plans or asks first](#plans-or-asks-first) |
| Documentation | [Tell people what to say to use your skills](#tell-people-what-to-say-to-use-your-skills) | `prompt-cookbook-assistant` | [Plans or asks first](#plans-or-asks-first) |
| Markdown | [Add Markdown linting](#add-markdown-linting) | `rumdl` | [Writes files](#writes-files) |
| Documentation | [Add a banner to the README](#add-a-banner-to-the-readme) | `readme-banner-authoring` | [Writes files](#writes-files) |
| Task runner | [Make a justfile people can discover](#make-a-justfile-people-can-discover) | `justfile-authoring` | [Writes files](#writes-files) |
| Secrets | [Use a 1Password secret in a recipe](#use-a-1password-secret-in-a-recipe) | `biometric-1password` | [Writes files](#writes-files) |
| Machine setup | [Keep your own apps and extensions in a rigz overlay](#keep-your-own-apps-and-extensions-in-a-rigz-overlay) | `rigz-overlay-authoring` | [Writes files](#writes-files) |

## Changes nothing

Safe to try first: the agent reads and answers.

### Find out why Markdown lint fails only in CI

<!-- unit: rumdl-ci -->

`rumdl` · changes nothing

```text
rumdl passes on my machine but fails in CI. Find out why.
```

The agent compares the two setups and reports the cause.

> [!TIP]
> In one run of four the agent answered without the skill.
> Add "Use the rumdl skill." if that happens.

### Decide whether something should be a skill

<!-- unit: skill-or-script -->

`skill-assistant` · changes nothing

```text
Should this workflow be a skill, and what do public skills already cover? The workflow: <what you do, in a sentence>
```

The answer is a verdict with its reasons: a skill, a script, or a part of a skill that exists.

### Know whether a tool upgrade is safe to merge

<!-- unit: tool-upgrade -->

`upstream-release-assistant` · changes nothing

```text
Renovate wants to raise <tool> to <version>. Is it safe to merge?
```

The agent reads the release notes of the versions in between and checks what your repository relies on.

### Find out why CI is slow before you change it

<!-- unit: slow-ci -->

`github-actions-assistant` · changes nothing

```text
Our GitHub Actions CI takes too long. Measure where the time goes and tell me what we could cut without losing a check that has caught something. Do not change anything yet.
```

The agent measures the last runs with `gh`, names the job that sets the wait, and lists what each slow job has caught.

### Find out what exists before you build

<!-- unit: what-exists -->

`tech-survey-assistant` · changes nothing

```text
What already exists for <what it should do>? I like <a tool you like>. Answer here, without a file, before we build our own.
```

The agent starts from the tool you like, and answers with a recommendation, a runner-up and a table of the candidates.
It says which of them are probably new to you, and which ones it knew before it searched.

### Find one of your repositories by name

<!-- unit: find-repository -->

`gik-cli`, from [igorlino/gik](https://github.com/igorlino/gik) · changes nothing

```text
Where is my <name> repository?
```

The agent asks `gik` for the path.

### See what commands a project has

<!-- unit: project-commands -->

`justz-cli`, from [igorlino/justz](https://github.com/igorlino/justz) · changes nothing

```text
Show me this project's commands with justz.
```

The agent lists the commands and runs none of them.

### Find out what is wrong with your machine

<!-- unit: check-machine -->

`rigz-cli`, from [igorlino/rigz](https://github.com/igorlino/rigz) · changes nothing

```text
Check this machine with rigz and tell me what is wrong. Change nothing.
```

The agent runs `rigz doctor` and reports each module that is not ok, with the command that repairs it.
The [prompt guide of rigz](https://github.com/igorlino/rigz/blob/main/docs/prompt-guide.md) has more requests for both of its skills.

## Plans or asks first

The agent finds out or asks before it acts.

### Get a page that blocks a plain fetch

<!-- unit: blocked-page -->

`camoufox-assistant` · plans or asks first

```text
My fetch of <URL> returns 403. Get me the page.
```

The agent first finds out why the fetch failed, and uses the browser only when that is the cause.

### Run something you do not trust

<!-- unit: untrusted-script -->

`sandbox-assistant` · plans or asks first

```text
I want to run a script I downloaded without it reaching my files or my network. How?
```

The answer names one way to isolate the script on your machine, with the command, and says what it leaves open.

### Tell people what to say to use your skills

<!-- unit: prompt-page -->

`prompt-cookbook-assistant` · plans or asks first

```text
Write the section of the README that shows what to say to use these skills.
```

The agent lists the skills it finds, asks you a few questions, and shows a plan before it writes.

## Writes files

Run these in a repository under version control, so that you can read the change.

### Add Markdown linting

<!-- unit: rumdl-setup -->

`rumdl` · writes files

```text
Add Markdown linting with rumdl to this repository.
```

The agent tries configurations on a copy and asks before a choice that rewrites many files.

### Add a banner to the README

<!-- unit: readme-banner -->

`readme-banner-authoring` · writes files

```text
Add an animated banner to the top of the README.
```

The agent proposes what the banner shows, from a command of your project and its real output.

### Make a justfile people can discover

<!-- unit: justfile-setup -->

`justfile-authoring`, from [igorlino/justz](https://github.com/igorlino/justz) · writes files

```text
Set up a justfile for this repository.
```

The agent assesses the repository and asks one batch of questions before it writes.

### Use a 1Password secret in a recipe

<!-- unit: recipe-secret -->

`biometric-1password`, and `justfile-authoring` as well when it is installed · writes files

```text
This recipe needs a token from 1Password.
```

The agent tells you before an approval prompt appears, and never prints the secret.

### Keep your own apps and extensions in a rigz overlay

<!-- unit: rigz-overlay -->

`rigz-overlay-authoring`, from [igorlino/rigz](https://github.com/igorlino/rigz) · writes files

```text
Set up a rigz overlay in <folder> for my own apps and VS Code extensions.
```

The agent writes the overlay and checks it with `rigz module check`, then gives you the command that registers it: only you can approve what it brings.

## Limits

| Skill | Limit |
| --- | --- |
| Every skill here | Does not push, deploy or merge for you |
| `biometric-1password` | Works only on a desktop where the 1Password app runs; it is not for CI |
| `camoufox-assistant` | Does not sign in to a site or send your data to one |
| `rigz-cli`, `rigz-overlay-authoring` | Need `rigz` on the machine; do not approve an overlay or sign in for you |

When a result looks wrong, say what you expected and ask which skill the agent used.
A claim in a skill that is wrong for your version of a tool is worth an [issue](https://github.com/igorlino/agent-skills/issues).

> [!NOTE]
> Twelve of the requests were run fifteen times in all on Claude Code 2.1.352 on 2026-12-24, and each started its skill at least once.
> The two for `rigz` were run twice each on Claude Code 2.1.358 on 2026-12-30, without a shell, and started their skill every time.
> The ones for `github-actions-assistant` and `tech-survey-assistant` were run three times each on Claude Code 2.1.358 on 2027-01-01, without a shell, and started their skill every time.
> These were load checks: a run was cut after the skill started, so the lines on what the agent does come from the skill's own text.
> The one for `tech-survey-assistant` was also run to its end once, in a small repository, and changed no file there.
