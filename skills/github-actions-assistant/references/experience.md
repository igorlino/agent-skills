# The pipeline as something people and agents use

Read this when you write or review a pipeline for the people who meet it: the developer whose push is red, the contributor from outside, the maintainer who reads the checks of a pull request, and the coding agent that must find out what failed.

## Contents

- [One command, locally and in the pipeline](#one-command-locally-and-in-the-pipeline)
- [A failure that says what to do](#a-failure-that-says-what-to-do)
- [Names](#names)
- [What blocks and what informs](#what-blocks-and-what-informs)
- [For an agent](#for-an-agent)
- [For a contributor from outside](#for-a-contributor-from-outside)
- [A page that explains it](#a-page-that-explains-it)

## One command, locally and in the pipeline

The pipeline calls the commands that a developer calls: `make ci`, `just ci`, `npm test`.
The workflow file holds what only the service can do: the triggers, the systems, the permissions, the setup of tools, and which command runs in which job.

Why:

- A red check can be repeated on a laptop with the command that the job printed.
- An agent can run the check before it pushes, and does not need a push to find a formatting fault.
- A check that exists only as lines of shell in a workflow is tested by pushing, which takes minutes for each try.

Signs that this is broken:

- A step with ten lines of shell that no script or recipe holds.
- "It passes locally" as a common sentence in the project.
- Versions of tools that the workflow sets and the local setup does not, or the other way round.

When the systems differ, the difference is in the script, where it can be read and tested, and not in a condition of the workflow.

This holds best for a project with one toolchain.
Where the matrix is the product, with dozens of systems, back ends and options, the orchestration stays in the workflow, and good projects carry it with comments that give the reason for each odd line.
Even there, each cell of the matrix calls a command that a developer can run.

The local command does not have to run everything: a part that needs another system prints that it was not run ([observe.md](observe.md#inside-one-run)).

## A failure that says what to do

A person with a red check asks three things: what failed, why, and how do I see it here.
The last lines of the failed step answer them.

```text
names-check: 2 files name a host that is not on the list
  docs/setup.md:14   build.internal.example
  scripts/get.sh:3   build.internal.example
A public host goes into scripts/allowed-hosts.txt. Run it here: just names-check
```

- The fault in the words of the project, with the file and the line.
- The rule that it breaks, in one sentence, when the name of the check does not say it.
- The command to run it locally.
- Nothing else after it: the cause is the last thing printed, not twenty lines above a stack of cleanup output.

The commonest case in practice is the check "a generated file is up to date": it fails with the diff and the one command that writes the file again.

A tool that prints file and line in a known form can become an annotation on the changed line of the pull request; GitHub documents the workflow commands for that.
The summary of a job (`GITHUB_STEP_SUMMARY`) holds what a reader should see without opening the log: the counts, the failed cases, what was not run.
Write the summary also when the job fails; a summary that only a green job writes is missing when it is needed.

Do not hide output to make a log short.
Group it, so that it folds, and keep the failure outside the fold.

## Names

- **A job is named after what it proves**, in words a newcomer reads: `lint`, `test (windows)`, `first run on a new machine`.
  `build2` and `misc` are not names.
- **A step is named when its command does not say what it is for.**
  "Run the bootstrap a second time, which must change nothing" tells the reader what a failure means.
- **The name of a required check is a contract.**
  The rule that requires a check finds it by the name of the job.
  When the job is renamed, the rule waits for the old name, and every pull request is blocked: [design.md](design.md#one-job-that-the-rule-requires) has the way out.

## What blocks and what informs

A pull request with thirty checks, five of them red "as always", teaches people to merge on red.

- Each check either blocks the merge or does not, on purpose, and the record says which ([observe.md](observe.md#the-record)).
- A check that may fail without blocking is one that somebody reads.
  Otherwise remove it from the pull request, and run it where its result is used.
- A check whose result changes with time and not with the change (a scan for new advisories, a link check of other people's pages) does not block a pull request: its red has nothing to do with the diff.
  Run it on a schedule, with a place where its red is seen.
- A flaky check is repaired or taken out, with an owner and a date: [failures.md](failures.md#flaky-tests).

## For an agent

An agent reads the pipeline through `gh` and the logs.
What helps it helps a script, and mostly a person too.

- **State as data.**
  `gh pr checks <n> --json name,state,bucket,link` and `gh run view <id> --json status,conclusion,jobs` give the state without reading text.
- **The cause without the noise.**
  `gh run view <id> --log-failed` prints the steps that failed.
  That only helps when the failed step ends with the cause.
- **No colour codes and no progress bars** in the log of a run: most tools turn them off when no terminal is there, and the rest have a flag.
- **The same output on each run.**
  A list in a fixed order and no timestamps of the tool's own inside messages make two logs comparable.
- **No question.**
  A step that waits for an answer hangs until the time limit.
  Each tool gets its flag for "no questions", and a time limit ([design.md](design.md#time-limits)).
- **An exit code that means something**, and a machine-readable output where the tool has one.
- **A way to know what did not run**: [runner.md](runner.md#a-job-that-pull-requests-skip).

What the instructions of the repository for agents should say about the pipeline, in a few lines: the one local command, the jobs that a pull request does not run and how to start them, what the agent may start by itself, and where the known reds are listed.

## For a contributor from outside

A person who opens a first pull request from a fork meets a pipeline that behaves differently, and nothing tells them:

- the checks may wait until a maintainer approves the run,
- the secrets are not there, so a job that needs one fails or must skip,
- a job that needs a secret should say "skipped: no secret on a pull request from a fork", and not fail with an error from deep inside a tool.

Decide for each job what it does without secrets, and print it.
[security.md](security.md#code-from-outside) says why the answer is never "give the fork the secrets".

## A page that explains it

Contributors need a few lines, in the page where they look first:

- the command to run before a push,
- what the checks of a pull request cover, and what runs later,
- what to do when a check is red for a reason outside the change.

The reasons behind the pipeline go into the record: [observe.md](observe.md#the-record).
