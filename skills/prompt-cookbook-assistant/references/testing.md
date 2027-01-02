# Test: run each prompt in a fresh session

Use this when testing the prompts of a page, reading what a run loaded, or recording the runs.
A documented prompt is a claim: "type this, and that skill starts and gives you this".
Only a run can show it.

## Contents

- [What a run must show](#what-a-run-must-show)
- [The session](#the-session)
- [Seeing what loaded](#seeing-what-loaded)
- [When a run fails](#when-a-run-fails)
- [What to record](#what-to-record)
- [When no test can run](#when-no-test-can-run)
- [How many runs](#how-many-runs)

## What a run must show

| Claim of the unit | The run shows it when |
| --- | --- |
| The prompt starts the entry point | The session loaded that skill or ran that command, without a second message from you |
| What comes back | The answer has the form the lines under the block promise |
| What it changes | The files changed, or did not change, as the lines say |
| Where it stops | The agent waited where the page says it waits |

The skill does not have to load as the very first action.
In the run behind this page the agent first listed the directory and then loaded the skill; that is a pass.

## The session

- **Fresh.**
  A session that has seen the conversation in which the page was written knows the skills already, so every prompt works there.
- **Installed as the page says.**
  Test what a reader has after following the install steps, not the working tree.
  When the two differ, a prompt for a new skill passes on your machine and fails for every reader.
  Write down which copy the session had.
  A skill installed both for the user and in the project is one name with two copies: in Claude Code 2.1.352 the session loaded the user's copy.
  Read the directory that the loaded skill names, and compare the two copies when they could differ.
- **Typed as shown.**
  Replace what is marked, and add nothing else.
- **In a repository that fits the prompt.**
  "Add Markdown linting to this repository" needs a repository with Markdown files.
  Use a small one made for the test, or a scratch copy.
- **On a copy when the prompt changes something.**
  The session runs with your rights, on your machine.
  Do not run a prompt that pushes, deploys or sends anything; test that it stops before that step, and say in the record that the last step was not run.
- **In a closed room when the skills are not all the person's own.**
  A test session loads every skill of the repository and follows them with your rights.
  A skill from somebody else, a vendored one or an unreviewed contribution is a stranger's instruction: run such a test in a sandbox with no credentials and no network beyond what the prompt needs, or leave the unit untested and say so.
  The skill `sandbox-assistant`, where it is installed, says how to build such a room.
- **Never a prompt from a repository that is not the person's own.**

## Seeing what loaded

How a session shows a loaded skill differs between agents.
Look in the transcript of the agent in use for the step in which a skill is read.

Reproduced in Claude Code 2.1.352, in a run without a terminal:

```bash
claude -p "<the prompt>" --output-format stream-json --verbose \
  --permission-mode plan --max-turns 3 > <a file outside the test directory>
```

- The output is one JSON object on each line.
- The first object, of type `system`, lists the skills that the session has, under `skills`.
  Check that the skill under test is there before you read anything else.
- A loaded skill is a `tool_use` entry with the name `Skill`, and the skill's name in its input.
- `--max-turns 3` ends the run after the skill has loaded.
  The run then ends with `error_max_turns` and exit code 1; that is not a failed test.
- `--permission-mode plan` kept the session from editing the directory.
  It still wrote a plan file into the user's own Claude Code directory.
- Plan mode does not make a run a load check.
  In the runs for this repository's own page, sessions in plan mode ran shell commands with the person's rights: one called the GitHub API, one listed the person's repositories and the links in their home directory.
  `--max-turns 3` did not stop them, because one turn can hold several commands.
- For a load check, give the session only what it needs to load a skill and read: add `--tools "Skill,Read,Glob,Grep" --strict-mcp-config`.
  The session then has no shell, no web tool and no MCP server.
  A prompt that would reach a secret store or a live system gets this form always.
- A session with fewer tools is not the reader's session: in one of four runs a prompt loaded no skill with a shell at hand, and loaded it three times of three without one.
  Say in the record which form each run had.
- `--plugin-dir <repository>` loads the skills of a working tree that is a Claude Code plugin.
  The skill's name then carries the plugin's name in front, as in `<plugin>:<skill>`.
  Use it for a skill that is not released yet, and say in the record that the working tree was tested.
- Write the output outside the directory of the session.
  In the run behind this page it was inside, and the agent read it.

A run cut short shows only that the skill loaded.
To check the lines under the block, let one run for each unit finish, on a copy.

Other agents were not tried for this page.

## When a run fails

| What happened | Likely cause | Do |
| --- | --- | --- |
| No skill loaded, and the agent answered from what it knows | The prompt lacks the situation the skill's description names | Add the reader's situation to the prompt, in a reader's words |
| No skill loaded, and the prompt is a fair request | The description does not cover the request | Report a defect of the skill. Show the named form on the page until it is repaired |
| Another skill loaded | Two descriptions cover the request | Report the overlap. Do not settle it with a longer prompt |
| The skill loaded in one run and not in the next | The request is at the edge of the description | Run it three times. Below three of three, show the named form as well |
| The skill loaded, and the result is not what the lines say | The lines were written from the description | Rewrite the lines from the run |
| The skill is not in the session's list | It was not installed, or installed elsewhere | Repair the setup; this is not a result about the prompt |

Do not pad a prompt with the skill's rules to make a run pass.
The reader's prompt is then longer, and the defect in the skill is still there for everyone who types their own words.

## What to record

On the page, one line at the end:

```markdown
The prompts were run on Claude Code 2.1.352 on 2026-12-24.
```

Name a prompt that was not run: "all but the last, which deploys".

Outside the page, for the maintainers, each run is one entry in the run log:

```bash
python3 scripts/prompt-run-log.py record docs/prompts.md --unit lint-in-ci --entry rumdl \
  --copy <the directory the session loaded> --copy-from user \
  --agent "Claude Code" --agent-version 2.1.358 --model <model> --tools load-only \
  --scope-of-run load --loaded rumdl --result pass
```

- **`--copy` is the directory that the session loaded, not the one you work in.**
  In Claude Code 2.1.358 the output of the run names it, in the text that starts with "Base directory for this skill".
  The script takes the version and two fingerprints from it: one of what makes an agent load the skill, which is its name and description, and one of all its files.
  The script cannot check that you named the right directory.
- **Record at once.**
  The script reads the prompt and the copy as they are now; after an edit it would record a run of something that was not run.
- **`--scope-of-run load`** is a run that was cut after the skill loaded; `full` is one that went to its end and was compared with the lines under the block.
  A load check never counts as a full run.
- **Each run is an entry, failures too.**
  `--loaded none` says that no skill started.
  `blocked` is a run that showed nothing, such as one without a login.
- **`--tools`** says what the session had: `all`, `load-only`, or a list.
- **Leave `--copy` out** for an entry point that is no file, or when you do not know the copy.
  The unit's state is then `unknown`.
- The log stores no path, and refuses a home directory in a note.
  It is published with the page: put no secret and no name of a customer in a note.

The log lies next to the page.
Where the repository has its own place for test notes, name the file there with `--log`, in each call.
What a run taught you in words goes into those notes, not into the log.
The page itself does not carry its history.

## When no test can run

Sometimes no session can be started: no agent at hand, no place where a prompt may run, a review of somebody else's repository.

- A plan can still be made.
  Every prompt in it is a draft with the basis "inferred", and the plan says which runs are owed.
- A page can still be written when the person accepts that.
  Its last line then says that the prompts were not run, and the lines under each block say only what the skill's own text says.
- Never write the line with an agent, a version and a date for runs that did not happen.

## How many runs

One run for each unit shows that it can work, not how often.
Say "ran once" when that is what was done.

Run a unit three times when its prompt is plain words and another skill is close.
After a change, run the units whose skill or whose prompt changed, and the first unit.
A run that is cut after the skill loads costs little; a run to the end costs what the task costs, so let one finish for each unit and cut the repeats.
