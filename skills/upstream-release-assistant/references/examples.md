# Make the tests decide for a documented tool

Use this for a tool whose behaviour this project states: a cookbook, a wrapper's documentation, a skill.
The aim is to turn level 2 into level 0: when CI runs every documented example, the update pull request turns red by itself, and no extra report is needed to see what broke.

Two agents built this without a template in the trials of this skill, in about 200 and 370 lines.
It caught the four changes between yq 4.53.6 and 4.54.3 that the release notes did not mark as breaking, and raised no alarm on 4.54.1.

## Contents

- [The check](#the-check)
- [Statements without an example](#statements-without-an-example)
- [Keep it complete](#keep-it-complete)
- [When the readers upgrade by themselves](#when-the-readers-upgrade-by-themselves)
- [What it cannot see](#what-it-cannot-see)

## The check

One script, in the language the project already uses:

1. Read the documentation and take every shell block, with the heading above it.
2. Run each block in a new copy of a fixture directory, with the pinned version of the tool first on `PATH`, an empty `HOME` and no other variable of the caller.
3. Record three things for each block: what it printed, its exit code, and which files it created, changed or removed.
4. Compare with the recorded result in the repository, and with the output block that follows the example in the documentation, if there is one.
5. Exit 1 on a difference, and print it as a diff under the heading of the example.

Details that decided a result in the trials:

- **Run the example as shell text**, not as arguments of the binary: documented examples have pipes and redirections.
- **Put the working directory one level down** in the temporary directory, so an example that writes to `../` stays inside it, and record files there too.
- **Record links as links.**
  A tool that replaced a symbolic link with a file changed nothing a list of regular files shows.
- **Hide what changes on every run**: a time at the start of a log line, a temporary path.
- **Stop when the tool on `PATH` is not the pinned version**, or the check proves nothing about the pin.
- **Give the job a token that can only read.**
  It runs a downloaded program: see `references/isolation.md`.

Add the check to the job that every pull request runs, and ask the owner to make that job required.

## Statements without an example

The prose also states behaviour: "it does not remove the entries", "exits with 1 when the result is false".
Keep those in one file of the tests, as a block for each statement under the heading of the documentation it belongs to, and run them like the examples.
Fail when such a heading no longer exists in the documentation.

A statement that a bug exists belongs there too.
When it turns red on a new version, the warning in the documentation can go.

## Keep it complete

- **Fail on an example without a recorded result**, and on a recorded result without an example.
  A recipe added later is then covered, or the check says so.
- **One command records the results** (`--update`), with the pinned version.
  The diff of the recorded file is what a reviewer reads; say that in the documentation of the check.
- **Break it once.**
  Change a recorded result by hand and see the check fail.

## When the readers upgrade by themselves

A pin protects the project's CI.
It does not protect the people who copy a documented command: they install the newest release when they like.
For such documentation, the question is "what does the newest release break", not "what will the next update break".

Add a scheduled run, weekly, next to the pinned one:

1. A job without secrets, with a token that can only read, downloads the newest release and runs the same check.
2. A second job reads its result and opens one issue for each new version that breaks something, with the diff.
   Only this job can write issues.

GitHub turns off scheduled workflows of a public repository after 60 days without activity (documented): say so, because the watch then stops silently.

An updater and this run answer different questions, and a project can need both.

## What it cannot see

- A change in something no example uses.
  Read the release notes anyway; the check knows only the documentation.
- New wording of an error message turns it red, which is noise and not a break.
  Record the exit code and the files for such an example, not the text.
- Other systems than the one CI runs.
- Security: an example can keep working and be unsafe.
  The advisories of the range say that, not the check.
