# Making a pipeline faster

Read this when a pipeline is too slow.
The order is fixed: say what is slow for whom, measure, find the part that sets the wait, change one thing, measure again.
Most wrong savings come from skipping the second step.

## Contents

- [What is slow, and for whom](#what-is-slow-and-for-whom)
- [Measure](#measure)
- [Find the part that sets the wait](#find-the-part-that-sets-the-wait)
- [The levers, cheapest first](#the-levers-cheapest-first)
- [Savings that are not worth taking](#savings-that-are-not-worth-taking)
- [Change one thing and measure again](#change-one-thing-and-measure-again)
- [Have it reviewed from two sides](#have-it-reviewed-from-two-sides)

## What is slow, and for whom

"CI is slow" is three different complaints:

| The complaint | The number | Where to look |
| --- | --- | --- |
| A pull request waits long for its checks | From the push to the last required check | The jobs that run on a pull request |
| The main branch is known to be good only late | From the merge to the end of the run | The jobs that run on the main branch |
| The bill is too high | Billed minutes in a month | [cost.md](cost.md) |

A change can help one and hurt another.
Two jobs in place of one cut the wait and add minutes.
Ask which one the person means before you change anything.

When the wait before a merge is mostly a review that takes a day, a faster pipeline changes nothing for the people; say so.

## Measure

**One run is a sample.**
The same job on the same commit took 13 minutes on one runner and 21 on another; the same lint took 48 seconds and 88.
A saving of 20 % that was measured on two runs is noise.

Use the script of this skill, from the repository:

```bash
python3 scripts/run-times.py --workflow <file> --branch main --event push --limit 20
```

It prints, for each job over the last runs: the wait for a runner, the run time with its range, the billed minutes, how often the job ended last, and how its runs ended.
It reads with `gh api` and changes nothing.

Rules for the numbers:

- **One event and one branch at a time.**
  A run on a pull request and a run on the main branch are often different sets of jobs.
- **One shape of the workflow at a time.**
  Runs from before and after a change of the jobs do not belong in one median.
  Use `--limit` to stay on one side, and say which.
- **No re-runs.**
  A second attempt runs a part of the jobs; the script leaves them out and says how many.
- **Green runs for the durations, all runs for the picture.**
  A cancelled job was cut short and a failed one stopped early.
  Read the share of failed and cancelled runs beside the times: a job that got "faster" because it fails earlier is not faster.
- **Wait is not run time.**
  A job that "has been running for ten minutes" may have waited nine of them for a runner.
  Compare when the job was created, when it started and when it ended before you look for a slow step.
- **State the range**, and how many runs it rests on.

A step holds many commands, and the step's time says nothing about which one is slow.
Take the times inside a step from the timestamps of the log (`gh run view <id> --log`), or make the script that the step runs print its own: the seconds of each test, each install, each phase.
A guess about the slow part ("the package manager", "nested virtualisation") is usually wrong; a loop that prints seconds for each unit costs a few lines and ends the guessing.
In one job the 44 tests took 4 minutes, and three of them took 238 of the 260 seconds.

Print the facts you would otherwise guess: [observe.md](observe.md#inside-one-run).

## Find the part that sets the wait

The wait is the longest chain of jobs that depend on each other, not the sum of all jobs.
The column "Ended last" of the script names the job that set the wait in each green run.

- A saving in a job that never ends last saves minutes, and no waiting.
  Record it as a cost saving, or leave it.
- After each change the longest chain is another one.
  Measure again before the next change; do not work down a list that was made before the first.

Inside the job that sets the wait, sort its time into:

| Part | Typical lever |
| --- | --- |
| Waiting for a runner | Another runner type, fewer jobs at once on a scarce system |
| Setup: checkout, tools, dependencies | Pin and cache what does not change, or take it out of the job |
| The work itself | Parallel, split, or less of it |
| After the work: uploads, saving a cache | Smaller artifacts, save the cache from another job |

## The levers, cheapest first

Each lever is checked against [proof.md](proof.md#before-a-cut-the-list-of-faults) first.

1. **Run the same check once.**
   A check that does not read the platform (a linter with a pinned version, a formatter) proves the same on every system.
   Run it on the cheapest one.
   Verify that it is the same check first: the same list of files, the same version.
2. **Use the processors.**
   Look for a tool that runs in one process on a runner with several: a linter over a thousand files, a test runner without workers.
   One linter went from 32 seconds to 5 this way.
   Then read [the verdict of a tool depends on how it is called](proof.md#the-verdict-of-a-tool-depends-on-how-it-is-called).
3. **Split a job whose parts do not need each other.**
   The wait becomes the longer part.
   Each part pays the setup again, so this costs minutes; a job that is shorter than its setup should be merged, not split.
   Decide which part owns each assertion.
4. **Stop work that nobody waits for.**
   Cancel the run of a pull request when a newer push arrives; never cancel a run of the main branch or of a release that has started ([design.md](design.md#concurrency)).
5. **Order by price.**
   Cheap checks in a job of their own, so that a failure of 20 seconds is not behind a build of 10 minutes.
   Do not make the tests wait for the lint with `needs`: one push then finds one fault, and the next push the next.
6. **Cache what is expensive to get and does not change.**
   Measure it: a cache that restores more slowly than a fresh install is a loss, and "restored" in the log is no proof of a gain.
   The key carries the hash of the lock file.
   One project measured its test cache in the pipeline and found the job more than twice as fast without it.
   Let only the main branch save a cache, and let pull requests read it: they cannot fill the store with entries that nothing else can use.
   [security.md](security.md#caches) says where a cache must not be used.
7. **Keep a matrix from multiplying.**
   A small base matrix, and each special case as one added entry: the sanitizer on one compiler, the newest standard on the newest compiler only.
   A full product of systems, versions and options is seldom what the project claims to support.
   One job of the matrix writes the cache, and the others read it.
8. **Give a step that hangs a time limit of its own.**
   A step that hangs once in ten runs costs the whole time limit of the job each time.
9. **Run less of it on a pull request, and all of it before a release.**
   This is a change of the design, with conditions: [design.md](design.md#tiers).
10. **A larger runner**, only after the parts are timed and the slow part is shown to use the processors.
   It is billed everywhere: [cost.md](cost.md).

## Savings that are not worth taking

- A cache of the thing under test: the image of the system in a job that proves the bootstrap, the package manager's cache in a job that proves a first install.
- An artifact that passes a build of 3 seconds to another job: the second job then waits for the first.
- Installing several packages in parallel with a package manager that takes a lock.
- A filter on paths that was chosen by the names of folders.
  Take the filter from where the faults of the past were: a fault that the Windows job caught was in a JSON helper, far from any folder named after Windows.
  A filter that is honest is often just "the product changed, and not only the documentation".
- A switch that makes the job test less than a person runs ([proof.md](proof.md#a-switch-that-only-the-pipeline-sets)).

## Change one thing and measure again

- One lever in one change, or you cannot say which one worked.
- The proof that a lever worked is in the log, not only in the total: the two jobs overlap in time, the cache was hit, the tool printed that it used four processes.
- State the wait and the billed minutes, before and after, each with its range.
- Say when you would undo it: "if the split job fails more often than the single one did over the next 20 runs".
- Write the change, the numbers and the options you did not take into the record of the pipeline ([observe.md](observe.md#the-record)).

## Have it reviewed from two sides

For a larger cut, ask for two reviews that do not see your conclusion, only the workflow, the logs and the proposal:

- one that defends what the pipeline proves, and goes through the list of faults,
- one that checks the numbers and the mechanics: are the times measured, does the lever do what is claimed.

In one case the two reviews withdrew one of four proposals as unsafe, set conditions for another, and corrected two of the times the proposals rested on.
