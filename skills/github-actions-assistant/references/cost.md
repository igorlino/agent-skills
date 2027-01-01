# What a pipeline costs

Read this when the bill is the complaint, when you propose a change that adds jobs or runners, and before you call a saving a saving.
Speed and cost are two numbers, and a change often moves them in opposite directions.

## Contents

- [Who pays for what](#who-pays-for-what)
- [Two numbers for every change](#two-numbers-for-every-change)
- [How minutes are counted](#how-minutes-are-counted)
- [Where the minutes go](#where-the-minutes-go)
- [Waste that proves nothing](#waste-that-proves-nothing)
- [Storage](#storage)
- [What not to cut for money](#what-not-to-cut-for-money)
- [Larger and other runners](#larger-and-other-runners)

## Who pays for what

Find this out first, because it decides which advice is right.

| The repository | Standard hosted runners | So |
| --- | --- | --- |
| Public | Free | The wait is the cost. A split that adds minutes costs nothing |
| Private | Billed by the minute, after the minutes that the plan includes | Every minute counts, and the system of the runner counts most |
| Any, on larger runners | Always billed, also when the repository is public | A larger runner is a purchase |

GitHub's pages are the source, and they change: [billing for Actions](https://docs.github.com/en/billing/concepts/product-billing/github-actions) and the [price of each runner](https://docs.github.com/en/billing/reference/actions-runner-pricing).
Read them; do not quote a price or a multiplier from memory, or from this skill.
The prices were changed at the start of 2026, and the older rule of thumb about multipliers no longer describes them.

When the repository may become private later, or is a template for private ones, say what the pipeline would cost there.

## Two numbers for every change

State both, before and after, each with its range:

- **The wait**: from the start of the run to the end of the job that ends last.
- **The billed minutes**: the sum over all jobs, each rounded up.

| Change | Wait | Minutes |
| --- | --- | --- |
| One job split into two that run at the same time | Down | Up: the setup runs twice |
| A check that ran on three systems runs on one | Same, unless it set the wait | Down |
| A larger runner | Down, when the work uses the processors | Each minute costs more; the sum can go either way |
| Cancel the older run of a pull request | Same | Down |
| A cache | Down when it is hit | Down when it is hit; plus storage |

In one case a split cut the wait by about 6 minutes and added about 2 minutes of runner time.
On a public repository that was an easy yes; on a private one it is a question for the owner.

## How minutes are counted

- **Each job is rounded up to a whole minute.**
  Twenty jobs of 10 seconds bill 20 minutes.
  A matrix of small jobs is the usual place.
- **The system of the runner sets the price of a minute**, and the gap is large: at the time of writing a macOS minute costs about ten Linux minutes.
- **A job that waits for a runner is not billed for the wait.**
- **A job that hangs is billed until its time limit**, which is 6 hours when nobody set one ([design.md](design.md#time-limits)).

`scripts/run-times.py` of this skill prints the billed minutes of each job, rounded this way, over the last runs.
Multiply by the price of that runner and by the runs in a month for the size of a saving, before you build it.

## Where the minutes go

The largest numbers are rarely in the job that people complain about.

1. **How often does it run?**
   A job of 3 minutes on every push of every pull request costs more than a job of 20 minutes each night.
   Count the runs in a month for each event: `gh run list --workflow <file> --limit 200 --json event,createdAt`.
2. **On which system?**
   Sort the jobs by minutes times the price of their runner.
3. **How much of a job is setup?**
   The steps before the work, in each job, each time ([speed.md](speed.md#find-the-part-that-sets-the-wait)).

What the account was billed is in the usage report of the billing pages, which the owner can read.
Ask for it before a larger change; the times of the runs give the minutes, not the invoice.

## Waste that proves nothing

Each of these can go without losing a proof.
Check the first against [proof.md](proof.md#before-a-cut-the-list-of-faults) all the same.

- A check that does not read the platform, run on every system.
- Runs of a pull request that a newer push made useless, and that nobody cancels.
- The full matrix on every push to a pull request, where one system would catch nearly all and the rest could run on the main branch.
  That is a tier, with its conditions ([design.md](design.md#tiers)).
- A workflow that starts on both `push` and `pull_request` for the same commit, and runs everything twice.
- Jobs far smaller than their setup, one for each small check.
  Put them into one job.
- A job that runs although nothing it tests has changed: only documentation, only another part.
  Gate it, as a job ([design.md](design.md#skipping-work-gate-jobs-not-workflows)).
- A scheduled run more often than anybody reads its result.
- A job that hangs now and then, with no time limit.
- Runs started again by habit, in place of repairing a flaky test.

## Storage

Artifacts and caches are stored, and storage has a quota and then a price.

- Give an artifact a `retention-days` that fits its use: days for a log of a failure, longer for what a release needs.

- Upload on failure what is only read on failure.

- A cache that is never hit costs storage and the time to save it.

- The size is visible:

  ```bash
  gh api repos/{owner}/{repo}/actions/cache/usage
  gh api "repos/{owner}/{repo}/actions/artifacts?per_page=100" --jq '[.artifacts[].size_in_bytes] | add'
  ```

## What not to cut for money

- A proof.
  Find the cheaper place for it, or the cheaper system, or run it less often with [the three conditions](design.md#tiers).
- A time limit, raised to stop a failure.
- The nightly run that catches what changes outside the repository, in a project that others install.
- The rehearsal of a release.

When the owner chooses to drop a proof for its price, that is their decision.
Write it into the record with what was dropped ([observe.md](observe.md#the-record)).

## Larger and other runners

- A larger runner helps only when the slow part uses more processors or memory.
  Time the parts first, and look at what the tool prints about its workers.
  A job that waits for a download is as slow on 16 processors.
- Try it for some runs and compare the two numbers; one run says nothing ([speed.md](speed.md#measure)).
- Runners with another processor type can be cheaper for the same work, when everything in the job runs there.
- A very small runner fits a job that only labels, gates or lints; GitHub's page on hosted runners says what it cannot do.
- Hosting runners yourself moves the cost to machines and to the people who keep them, and brings a risk on a public repository ([security.md](security.md#what-this-page-leaves-out)).
  It is the owner's decision, and seldom right for a small project.
