# Seeing what the pipeline does

Read this when a question about a run can only be answered by running it again, when a red run went unseen, and when nobody knows why a job is there.
Speed, cost, failures and upkeep all start from here.

## Contents

- [Inside one run](#inside-one-run)
- [Across runs](#across-runs)
- [A red that somebody sees](#a-red-that-somebody-sees)
- [The record](#the-record)
- [Known reds](#known-reds)
- [Where to stop](#where-to-stop)

## Inside one run

The aim: the log of one run answers the next question, without a second run.

**Print the facts you would otherwise guess**, once, at the start of the work:

- the system and its version, and the image of the runner,
- the number of processors, the free space of the disks the job writes to,
- the version of each tool the job depends on, and where it was found,
- what is unusual about the machine: on one runner a single line showed that `PATH` had 84 folders, 75 of them on a slow drive of the host.

An image changes without a commit in the repository.
With these lines, a red run can be tied to "the image is new" in a minute; without them it is tied to the diff, wrongly.

**Time each unit.**
The seconds of each test file, each install, each phase, printed by the script that runs them.
See [speed.md](speed.md#measure).

**Say what did not run.**
A test that skips itself prints that it did, and the end of the run counts them: "41 passed, 3 not run (need Linux)".
Silence reads as a pass.

**Make the verdict readable.**
The end of a failed job says what failed, in the words of the project, and the command that repeats it: [experience.md](experience.md#a-failure-that-says-what-to-do).

**Keep what a person needs after the run.**
When a failure can only be understood from a file (a report, a screenshot, the log of an installer), upload it as an artifact on failure, with a short retention.

## Across runs

One run is a sample; a trend needs several.

| Question | Where the answer is |
| --- | --- |
| How long does each job wait and run, and which one sets the wait? | `scripts/run-times.py` of this skill |
| What has this job caught, and how often is a job started again until it is green? | `scripts/run-times.py --failures <job>` and `--reruns` |
| Which checks block a merge, and does every pull request report them? | `scripts/required-checks.py` of this skill |
| How often is the main branch red, and how often for a reason outside the code? | The conclusions of the last runs: `gh run list --workflow <file> --branch <main> --limit 50 --json conclusion,event,createdAt` |
| Is a test flaky? | It passed and failed on the same commit: compare the attempts of one run, and the same job on the main branch |
| Does a cache earn its place? | The time of the step with a hit against the time without, over several runs |
| What do the minutes cost? | [cost.md](cost.md) |

To compare before and after a change, save both sides (`run-times.py --save <dir>`) and name the commit that divides them.

Read the share of failed and cancelled runs next to every duration.
A lower time that comes from more failures is a change in reliability, not a gain in speed.

## A red that somebody sees

A check that nobody looks at is not a check.

- **A run on a schedule tells few people.**
  GitHub notifies the person who last changed the schedule in the workflow file, and nobody else.
  A red nightly run needs a place where the team sees it: an issue that the workflow opens or updates, or a message to a channel.
  Keep one issue open and add to it; a new issue each night is closed unread.
  Let the next green run close it, so that an open issue always means "red now".
- **The alarm must not depend on the run that failed.**
  A step at the end of a job does not run when the job is cancelled or the runner is lost.
  Use a job of its own that runs when the others did not succeed, or a second workflow that starts when the first one ends.
- **A schedule can stop.**
  GitHub turns a scheduled workflow off in a repository without activity ([upkeep.md](upkeep.md#schedules)).
  Something must notice that the last run is old: a look at the date in the release checklist is enough for a small project.
- **A red main branch has an owner.**
  Say who looks, and what happens to merges meanwhile.
  A main branch that is red for a day teaches everybody to ignore red.

## The record

One page in the repository, next to the workflows or in the documentation for contributors, holds what the files cannot say:

- **The table of jobs**: what each proves and does not prove ([proof.md](proof.md#write-down-what-each-job-proves)), on which events it runs, and whether it blocks a merge.
- **What no runner proves**, and who checks it before a release.
- **The reason for each guard.**
  A step that looks odd ("why is there a time limit of 10 minutes on this one") has a line with the incident: the date, the run, what happened.
  A guard without its reason is removed by the next person who tidies up.
  The best place is a comment on the line itself, as the careful projects do: "a skipped job is considered a success, so we have to overwrite `if:`", "new releases of this tool have broken the build, so we pin it", "renaming this workflow stops the bot from commenting, and nothing fails".
- **Decisions**: what was cut or moved, the numbers before and after, the options that were not taken, and when to measure again.
- **How to run it locally**, and how to start the jobs that a pull request skips.

Link a claim to its evidence: a run for "proven", a commit for "fixed", a log line for "the cause".
Mark a cause that you read from a log and did not confirm as read, not confirmed.

Keep it short.
A page that repeats the workflow file is out of date after the next change; the page holds the reasons, the file holds the facts.

## Known reds

A small list of failures that come back and are not faults of the change at hand: the signature in the log, the cause, what to do.

```text
"The job was not acquired by Runner of type hosted"   no runner was free   start the job again
"No space left on device" in the app install step      the runner's disk    see issue 12; start again
```

The next person, or agent, who reads a red run matches it against the list before digging.
An entry that shows up often is a fault to repair, not a line to keep: give it an issue and a date.

## Where to stop

Start with what GitHub gives: the conclusions and times of runs and jobs through the API, the summary of a job, annotations, artifacts, the usage report.
For most repositories that is enough.

Tracing each step to an outside service, or a dashboard, is for a named question that these cannot answer, in a team that will look at it.
Say what it would answer, what it costs to keep, and what it sends out of the repository; then the owner decides.
