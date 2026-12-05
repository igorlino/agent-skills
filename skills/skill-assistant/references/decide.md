# Decide: skill, script, or a part of an existing skill

Use this before a skill is written, and in an audit when you doubt that a skill should exist.
The answer is one of the first three verdicts in `SKILL.md`, or "write it".

## Contents

- [Three questions, in order](#three-questions-in-order)
- [What a script can and cannot hold](#what-a-script-can-and-cannot-hold)
- [The command-wrapper](#the-command-wrapper)
- [Judgment with mechanical parts](#judgment-with-mechanical-parts)
- [How large one skill should be](#how-large-one-skill-should-be)
- [Other places an instruction can live](#other-places-an-instruction-can-live)
- [Skills that act on the outside world](#skills-that-act-on-the-outside-world)

## Three questions, in order

Stop at the first one that gives an answer.

1. **Can a script do it with the same result every time?**
   A fixed list of commands, a file generated from a template, a version number changed in three files, a lint run.
   Then write a script, a task-runner recipe or a CI check.
   **Verdict: do not write.**
   When someone asks for such a skill, ask once whether a step hides judgment you cannot see (a test known to fail at random, files the lint must skip): that part could be a skill, with the script still doing the commands.
2. **Does an existing skill own this capability?**
   Look at the skills the project has, and run the quick survey in [survey.md](survey.md) for public ones.
   If the new work is a phase or a facet of a capability that has a skill, add a reference to that skill.
   **Verdict: add to an existing skill.**
   If a public skill covers it well, install that one.
   **Verdict: install instead.**
3. **Does the work need judgment the agent does not already have?**
   A choice between options that depend on context, a failure that needs interpretation, a pitfall that was reproduced, a convention that is not written anywhere else.
   Then write a skill.
   If the honest answer is "the agent already does this well without help", the skill adds cost and no result.
   **Verdict: do not write.**

Question 3 is the one people skip.
Test it the cheap way: give the task to an agent in a fresh session with no skill, and read what it does wrong.
The skill is what would have prevented those mistakes, and nothing else.
No mistakes means no skill.

With the verdict "do not write", propose what does the job instead, and show it before you create it: the script, the line for the instruction file, the hook.
The person asked for a skill, not for changes to their build files.

## What a script can and cannot hold

| The work | Where it belongs | Why |
| --- | --- | --- |
| Fixed commands, generated files, pattern replacement, lint and test runs | A script, a recipe, a CI job | Same result every time, no context cost, nothing to misread |
| A choice that depends on the code in front of you, reading a failure, a design trade-off, a review | A skill | A script cannot handle the case nobody listed |
| A fixed procedure with decisions between the steps | A skill whose scripts do the fixed parts | See below |

A check that a script can make is worth more as a script even inside a skill.
"The name must match the directory" is a rule an agent can get wrong and a script cannot.

## The command-wrapper

This is a skill that a script should replace:

```markdown
# Test and lint

1. Run `make test`
2. Run `make lint`
```

It has no decision, no interpretation and no recovery.
An agent with a shell can already run a command it is told to run, and the project's instruction file can name the two commands in two lines.

Signs of a command-wrapper, in an audit:

- The body is three commands or fewer with no "if".
- Every step is a command, and no step says what to do with its output.
- The description is the name of a tool, with no situation.

Before the verdict "demote", read the body for the one line of judgment that would be lost, for example "the lint step fails on generated files; exclude them".
Move that line into the script as a comment or a check, or into the project's instruction file.

## Judgment with mechanical parts

Most real skills are a mix.
Split them along that line:

- **Scripts** hold what is certain: scaffolding, validation, data collection, counting.
  They live in the skill's `scripts/` directory, or in the project's task runner when the project already has one.
- **`SKILL.md`** holds what is not: when to run a script, how to read its output, what to do when it fails, which of two options fits.

A long shell command written as prose in `SKILL.md` is the usual smell.
The agent retypes it each time and can retype it wrong.
Make it a script, and let the skill say when to run it.

This skill is built that way: `skill-check.py` decides the facts, and the audit reference says what they mean.

## How large one skill should be

| Size | Example | Signs | What to do |
| --- | --- | --- | --- |
| Too small | `scaffold-component`, `test-component`, `document-component` | Several skills touch the same files; a task needs three of them in a row; their descriptions differ by one word | Merge into one capability with a reference per phase |
| Too large | `web-development` | The description lists unrelated subjects; most of the body is irrelevant to any one task; `SKILL.md` passes 500 lines | Split along subjects that never load together |
| Right | `component-development` | One request, one skill; the entry file routes, the references hold the phases | Keep |

Three or more pieces of work belong in one skill when they:

1. change the same directories or files,
2. change together in the same commits, or
3. are steps towards one goal (create, style, test, document).

A piece of work with its own clear trigger and no order relative to the others stays on its own, even when it touches the same directory.
"Register a new icon" is not a phase of "build a component".

How many skills is too many has no fixed number.
It depends on how much room the agent gives the list of descriptions; [audit.md](audit.md#the-cost-of-a-set) says how to measure it.

## Other places an instruction can live

A skill is one of several places, and often not the cheapest.

| Place | Loaded | Use it for |
| --- | --- | --- |
| The project's instruction file (`AGENTS.md`, `CLAUDE.md`) | In every session, in full | A fact that every task in the project needs: the build command, the commit convention |
| A skill | Its description in every session, its body on demand | A capability some tasks need |
| A script or recipe | Never, until someone runs it | Anything certain |
| A hook or a CI check | Never; it runs by itself | Anything that must happen every time |
| A comment in the code | When the file is read | A rule about that code |

A skill cannot make something happen "always".
An agent loads a skill when its description matches the request, and may not load it; an instruction file is read every time and can still be ignored.
Only a hook or a CI check enforces.
"The agent must always run the tests before a commit" is a hook, not a skill.

Two lines that every session needs do not justify a skill; put them in the instruction file.
A page that one task in twenty needs does not belong in the instruction file; make it a skill.

When a skill replaces an older prompt or command file that did the same job, remove the old file in the same change.
Two surfaces for one capability drift apart, and the agent cannot tell which one is current.
First carry over any step that only the old file had.

## Skills that act on the outside world

A skill that commits, pushes, deploys, sends a message or spends money should run only when a person asks for it by name.
A description that matches a conversation is not consent.

- Keep it to one such action per skill.
- Use the agent's own switch for this where it has one; in Claude Code it is the `disable-model-invocation` field.
  The field list is in the documents named in [sources.md](sources.md).
- Where the agent has no switch, say in the first lines of the body that the skill runs only on an explicit request.

**A skill that makes an agent install something** acts on the person's machine, and for a published skill on machines of strangers.

- The agent names the command and what it downloads, and waits for a yes.
  It does not install because the skill's steps say "install".
- Name a version, or a digest for an image.
  "Latest" runs whatever was published last, with the person's rights.
- Prefer the way that keeps the new code away from the person's files: a container over a package in the home directory, when the tool offers both.
- A machine or a project may have its own reviewed installer.
  Tell the agent to look for it first.
