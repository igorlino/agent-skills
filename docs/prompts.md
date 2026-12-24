# What to say

One request for each skill, to copy into your agent.
The skills load by themselves when a request matches, so your own words work too; these are requests that were seen to work.
Text in angle brackets, such as `<tool>`, stands for a fact of yours: replace it, brackets included.

The [README](../README.md#install) says how to install the skills.

## Requests that change nothing

### Find out why Markdown lint fails only in CI

```text
rumdl passes on my machine but fails in CI. Find out why.
```

Starts `rumdl`.
The agent compares the two setups and reports the cause.
In one run of four the agent answered without the skill; add "Use the rumdl skill." if that happens.

### Decide whether something should be a skill

```text
Should this workflow be a skill, and what do public skills already cover? The workflow: <what you do, in a sentence>
```

Starts `skill-assistant`.
The answer is a verdict with its reasons: a skill, a script, or a part of a skill that exists.

### Know whether a tool upgrade is safe to merge

```text
Renovate wants to raise <tool> to <version>. Is it safe to merge?
```

Starts `upstream-release-assistant`.
The agent reads the release notes of the versions in between and checks what your repository relies on.

### Find one of your repositories by name

```text
Where is my <name> repository?
```

Starts `gik-cli`, from [igorlino/gik](https://github.com/igorlino/gik).
The agent asks `gik` for the path.

### See what commands a project has

```text
Show me this project's commands with justz.
```

Starts `justz-cli`, from [igorlino/justz](https://github.com/igorlino/justz).
The agent lists the commands and runs none of them.

## Requests where the agent plans or asks first

### Get a page that blocks a plain fetch

```text
My fetch of <URL> returns 403. Get me the page.
```

Starts `camoufox-assistant`.
The agent first finds out why the fetch failed, and uses the browser only when that is the cause.

### Run something you do not trust

```text
I want to run a script I downloaded without it reaching my files or my network. How?
```

Starts `sandbox-assistant`.
The answer names one way to isolate the script on your machine, with the command, and says what it leaves open.

### Tell people what to say to use your skills

```text
Write the section of the README that shows what to say to use these skills.
```

Starts `prompt-cookbook-assistant`.
The agent lists the skills it finds, asks you a few questions, and shows a plan before it writes.

## Requests that write files

### Add Markdown linting

```text
Add Markdown linting with rumdl to this repository.
```

Starts `rumdl`.
The agent tries configurations on a copy and asks before a choice that rewrites many files.

### Add a banner to the README

```text
Add an animated banner to the top of the README.
```

Starts `readme-banner-authoring`.
The agent proposes what the banner shows, from a command of your project and its real output.

### Make a justfile people can discover

```text
Set up a justfile for this repository.
```

Starts `justfile-authoring`, from [igorlino/justz](https://github.com/igorlino/justz).
The agent assesses the repository and asks one batch of questions before it writes.

### Use a 1Password secret in a recipe

```text
This recipe needs a token from 1Password.
```

Starts `biometric-1password`, and `justfile-authoring` as well when it is installed.
The agent tells you before an approval prompt appears, and never prints the secret.

## Limits

- No skill here pushes, deploys or merges for you.
- `biometric-1password` works only on a desktop where the 1Password app runs; it is not for CI.
- `camoufox-assistant` does not sign in to a site or send your data to one.
- When a result looks wrong, say what you expected and ask which skill the agent used.
  A claim in a skill that is wrong for your version of a tool is worth an [issue](https://github.com/igorlino/agent-skills/issues).

Each request was run once on Claude Code 2.1.352 on 2026-12-24, as a load check: the run was cut after the skill started, so the lines on what the agent does come from the skill's own text.
