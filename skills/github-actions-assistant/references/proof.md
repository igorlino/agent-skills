# What a job proves

Read this before you add, cut, move or split a job, and before you call a pipeline good.
A pipeline is a set of proofs.
Its speed, its cost and its look come second: a fast pipeline that proves nothing is the most expensive kind.

## Contents

- [Write down what each job proves](#write-down-what-each-job-proves)
- [Before a cut: the list of faults](#before-a-cut-the-list-of-faults)
- [A switch that only the pipeline sets](#a-switch-that-only-the-pipeline-sets)
- [Shared state hides faults](#shared-state-hides-faults)
- [The green run that holds a fault](#the-green-run-that-holds-a-fault)
- [A check that cannot fail](#a-check-that-cannot-fail)
- [The verdict of a tool depends on how it is called](#the-verdict-of-a-tool-depends-on-how-it-is-called)
- [What no runner proves](#what-no-runner-proves)

## Write down what each job proves

For each job, one line: what it proves, and what its name suggests but it does not prove.

| Job | Proves | Does not prove |
| --- | --- | --- |
| `first-run` | Setup on a new machine ends without a fault, twice | The released download: it tests the checkout |
| `desktop` | The hooks run under a virtual display | That an app opens |

Two reasons to do this before anything else:

- A name overstates.
  A job called `e2e` that runs three requests against a stub is taken for a proof it is not.
- Nobody can cut or move a job whose purpose is unknown, so the pipeline only grows.

Each job maps to a statement that can be false.
"The linter is satisfied" is one; "quality" is not.
A job that maps to none is a candidate to remove; a statement of the project that no job maps to is a gap to name.

Keep the table next to the workflows, in the page that documents the pipeline ([observe.md](observe.md#the-record)).

## Before a cut: the list of faults

A proposal to shorten, skip, move or run a job less often is judged against what the job has caught.

1. List the faults the job has caught: its red runs on the main branch and on pull requests, the fixes that followed, and the guards that were added after an incident.
   `python3 scripts/run-times.py --workflow <file> --failures "<job>" --limit 100` lists each run in which the job failed, with the commit, the step and whether a later attempt of the same commit passed.
   A failure that turned green with no change was not a fault of the code; for each of the others, the commits after it say what the fault was.
   The list reaches as far back as the runs that GitHub still keeps, and no further: ask the people for what is older.
2. For each proposal, go down the list: would this fault still be caught, by this job or by another one that runs at least as early?
3. A proposal that loses a row is not a saving.
   Say what it loses, and let the owner decide.

Example.
A job installed every app of a product for real and took 12 minutes.
The proposal was to install only the light ones.
The list had a row "the check did not see two apps that the installer had just installed", found by exactly the two heavy ones.
The proposal was withdrawn.

A job with an empty list is not proven useless.
Ask first whether it could have failed at all ([A check that cannot fail](#a-check-that-cannot-fail)), and how long it has existed.

Ask the opposite question as well: **why did the expensive job catch it?**
A fault that only the Windows job found may have nothing to do with Windows: that machine happened to lack a tool that every other one has.
Such a fault can be caught by a cheap job that takes the tool off `PATH`, and then it is caught on every pull request.

## A switch that only the pipeline sets

Do not make a job cheaper with a setting that only the pipeline uses: a flag that skips the slow part, a stub in place of the real installer, a shorter list.
The job then tests a product that no person runs.

When a run needs a setting that a person would not need, as when a guard asks for a terminal and a runner has none:

- put it in the script of the pipeline, never in the product's defaults,
- give it the smallest reach,
- write the reason next to it,
- and tell the owner that a guard is loosened there.

## Shared state hides faults

Steps of one job share a machine.
An earlier step can repair what a later step was meant to find.

Example.
A job ran the shell tests, then a "first run on a new system" in the same Linux installation.
The tests had installed a package that renewed the system's certificates.
When the job was split in two, the first run got an untouched system and failed: the new image trusted a certificate that the product reports as a fault.
The fault had been there for weeks, and the job was green.

So:

- A proof "from nothing" needs a machine that nothing else has touched.
- When you split or merge jobs, decide for each assertion which job owns it, and check what the steps before it leave behind.
- A cache, an artifact from an earlier job and a tool that the runner image ships are shared state too.
  A cache that restores the thing under test removes the test.

## The green run that holds a fault

Green means that no step ended with a failure.
It does not mean that nothing went wrong.

**Read the log of the first green run of a new or changed job**, from top to bottom, for:

- a warning, a traceback, "could not", "skipped", "not found",
- a count that does not fit ("10 of 12 installed"),
- a step that ended in a second where it should take a minute,
- a test that says it did not run.

The first green run of a new job on a new system held three faults of the product: a traceback, ten things that "could not be installed", and a check that did not see what the step before had installed.

Then make each finding a failure: the product ends with a failure code, or the job asserts the count.
A fault that was found by reading is found again only when a step fails on it.

Ways a job is green and proves nothing:

- A test that returns early where it cannot run.
  A runner has no terminal, so a test that needs one skips itself, on every run.
- `continue-on-error`, `|| true`, or an exit code that a pipe swallowed.
- A condition that is never true: a misspelled output name in an `if:` skips the job, and a skipped job counts as passed for a required check.
- A filter that matches no test.
- A check of text that the program no longer prints.

A skipped test is reported as "not run", in the log and in what you tell the person.
Tests that the developer's system skips ("needs Linux") are unproven until some machine has run them.

## A check that cannot fail

A new assertion is unproven until it has failed once on purpose.

1. Break the thing it guards: seed the fault, remove the line, give the wrong input.
2. See the check fail, with a message that names the fault.
3. Undo it.

Do the same after you change how a check runs: parallel, sharded, on another runner, with another version of the tool.
"It still passes" says nothing; "it still fails on the seeded fault" does.

For a gate that decides whether a job runs, read two runs before you trust it: one where the job ran, one where it was skipped.

Require the sign of success, not the absence of a sign of failure.
A program that is killed before it prints its summary prints no "FAILED" either.

Take the verdict from an exit code or from structured output.
A check that searches the text of a program for a word fails in both directions: the word appears in a harmless line, or the program words its error anew.

On a machine job, assert the state that results (the file exists, the service answers, the second run changes nothing) and not the text that scrolled by.

## The verdict of a tool depends on how it is called

Some tools judge a file by the other files of the same call.
A linter that follows an included file only when that file is in the same call reports a variable as unused when it is checked alone.

After you split a tool's input across processes or jobs:

- compare the findings with the run in one call, on the whole repository,
- seed a fault and see it found,
- and when a file must be seen together with another, group the input so that they stay together.

The same holds for a test suite split into shards: tests that pass only in a certain order show up as new failures, and they were faults before.

## What no runner proves

Keep a list of what the pipeline cannot show, and put it next to the table of jobs.
For example: a restart of the machine, the first start of an app with a person at it, a sign-in, a real desktop session, the released download as a user gets it.

The list has two uses.
It says what a person still checks before a release.
And it stops a claim: "CI is green" then means the table, and nothing on this list.

Before you put something on it, check that it belongs there: [runner.md](runner.md#the-runner-is-the-machine-you-do-not-have).
