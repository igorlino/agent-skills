# Designing a pipeline

Read this when you write the workflows of a repository, add a job, or review how the jobs of an existing pipeline are arranged.
The facts of the syntax are in GitHub's [workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax); this page is about the decisions.

## Contents

- [How much pipeline a project needs](#how-much-pipeline-a-project-needs)
- [What is enforced](#what-is-enforced)
- [Tiers](#tiers)
- [One job that the rule requires](#one-job-that-the-rule-requires)
- [Skipping work: gate jobs, not workflows](#skipping-work-gate-jobs-not-workflows)
- [Concurrency](#concurrency)
- [Time limits](#time-limits)
- [Conditions that do what they say](#conditions-that-do-what-they-say)
- [Lint before the push](#lint-before-the-push)
- [Several repositories](#several-repositories)

## How much pipeline a project needs

Pick the smallest set that fits, and stop there.
Each part is something to keep working for years.

| The project | The least that is enough | Add only for a reason |
| --- | --- | --- |
| A tool or library of one person, public | One workflow: the local check command on a pull request and on the main branch, on the systems it claims to support; action pins that an updater raises | A release workflow, when there are releases |
| The same, with releases that others install | The above; a release by workflow on a tag, which needs a green run of that commit; a rehearsal of the release | A nightly run, when the result depends on what changes outside the repository |
| A team, private repository | The above; a rule that requires one check; a merge that cannot pass a red check; minutes that somebody watches | Tiers, when the pull request waits too long |
| Slow, real-machine or many-system tests | Tiers, with a gate before a release and an alarm for the later tiers | Change detection, when most changes touch a small part |

Do not add a tier, a matrix, a cache or a second workflow because pipelines usually have one.
Say which question of the project it answers.

**What small projects really have.**
Twelve well-liked tools with one or two maintainers were read for this skill.
All run their checks on pull requests and on the main branch, and ten release by workflow.
Most name actions by tag, set no time limit and cancel nothing, without visible harm.
So the first row is a target, and its parts do not weigh the same.
In a small project, look at these first, in this order:

1. **A secret that publishes, or a token that writes, in a job that also runs an action from somebody else named by a tag or a branch.**
   Seven of the twelve had this, most often in the job that sends a release to a package channel.
2. **A release that does not depend on the tests of its commit.**
   Six of twelve.
3. **No `permissions` in the workflow that publishes.**
   Six of twelve.
4. **A stored token for a registry that takes the identity of the workflow.**
5. **Pins and updater that do not go together**: tags that nothing raises, commit pins that nothing raises, an updater whose pull requests nobody merges.
   One of twelve had commit pins with an updater.
6. **A release that is public before it is complete**: each job of a matrix uploads its file to a published release.
7. **Every commit of a pull request checked twice**, by `on: [push, pull_request]`.

Time limits, concurrency and a scheduled run come after these.

What small tools often have and a first workflow forgets:

- **A job on the oldest version that the project claims to support**, read from the same file that states the claim, beside the job on the newest.
- **The build of everything that is released, on every pull request**, for each target; only the upload is left to the release.
  This is the rehearsal of the release at no extra cost ([release.md](release.md#rehearse-it)).
- **A check that a generated file is up to date**, which names the command that writes it.

## What is enforced

Before you design or promise anything, find out what stops a merge today.

```bash
python3 scripts/required-checks.py [--repo <owner>/<name>] [--branch <name>]
```

The script of this skill sets the required checks against what the last pull requests reported.
It names a required check that nothing reports, one that only some pull requests report, one that ended as skipped, one that two runs report for one commit, and the checks that always run and that no rule requires.
The older branch protection is readable by an administrator only; without that right the script takes what GitHub marks as required on each pull request, and says what it cannot see.

For the rules themselves, and for how a merge is made:

```bash
gh api repos/{owner}/{repo}/rulesets --jq '.[] | {id, name, target, enforcement}'
gh api repos/{owner}/{repo}/rulesets/<id> --jq '.rules'
gh api repos/{owner}/{repo} --jq '{allow_merge_commit, allow_squash_merge, allow_rebase_merge}'
```

An older repository may use branch protection in place of a ruleset: `gh api repos/{owner}/{repo}/branches/<main>/protection`.

Three different states, and people confuse them:

| State | What it means |
| --- | --- |
| No check is required | Green is a habit. A red pull request can be merged, and a merge can happen while the run is still going |
| A check is required | That check blocks; every other job only informs |
| A rule restricts who may update the branch | A merge is refused whatever the checks say; waiting changes nothing |

When a merge is refused, read which of these it is before you wait or try again.
Bypassing a rule is the owner's decision for that one pull request: ask each time, and do not use a yes from an earlier one.

Tell the owner what is not enforced.
"The pipeline is good, and nothing requires it" is a finding.

## Tiers

Not every proof has to run at every push.
A tier says when a job runs, and what makes up for it when that is late.

| Tier | Runs | Holds |
| --- | --- | --- |
| Pull request | On every push to a pull request | What is fast and depends only on the change |
| Main branch | After a merge | What is too slow or too expensive for each push |
| Schedule | Every night or week | What can break without a commit: a new runner image, a new release of a tool, an installer that changed |
| Before a release | On the tag, or as a condition of it | Everything, on the commit that is released |

Where a job goes, in this order:

1. Can its failure be undone?
   What publishes or deploys is gated hardest.
2. Does its result depend only on the change?
   A check that turns red by itself over time (a scan for new advisories) does not block a pull request.
3. What does it cost, against how often it catches something?
   Take the answer from the list of faults ([proof.md](proof.md#before-a-cut-the-list-of-faults)).

**Moving a job to a later tier needs three things first.**

1. **A gate.**
   A release is made only from a commit on which the later tier was green.
   A sentence in the documentation is not a gate; the release workflow checks it ([release.md](release.md#a-gate-before-the-tag)).
2. **An alarm.**
   A red run of a later tier reaches a person the same day ([observe.md](observe.md#a-red-that-somebody-sees)).
3. **An answer to "which commit broke it?"**
   A nightly run covers a day of merges; say who finds the one, and how.

Without all three, the job has not been moved; it has been switched off slowly.

A job that the pull request tier skips can still be started by hand before a merge: [runner.md](runner.md#a-job-that-pull-requests-skip).

Ways that projects use to thin the earlier tiers, each with the same three conditions:

- A label on a pull request that asks for the expensive jobs, so that the person who needs the proof can have it before the merge.
- Fewer systems in a pull request and in the merge queue than on the main branch.
- A scheduled run that starts only when the main branch has changed since the last one.
- A check `github.repository == '<owner>/<name>'` on scheduled and publishing jobs, so that a fork does not run them.

Heavy, real installs on every push to the main branch make it red for reasons outside the code: a full disk, a download that failed, no free runner.
Say that cost when you propose such a job; the owner decides.

## One job that the rule requires

A rule finds a required check by its name, and the name is the job's name, with the values of a matrix added.
So every change to the jobs is also a change to the rule: a renamed job, a new system in the matrix, a split.
GitHub's page says that a check can be chosen as required only after it has succeeded in the repository within the last seven days, and that job names must be unique across workflows; what a rule does after a rename it does not say, so test it on a pull request before you rely on it.

The way out is one job at the end, which is the only required check:

```yaml
  ci-ok:
    if: ${{ always() }}
    needs: [lint, test, build]
    runs-on: ubuntu-latest
    steps:
      - name: Every job that blocks a merge has passed, or was skipped on purpose
        env:
          RESULTS: ${{ toJSON(needs) }}
        run: |
          echo "$RESULTS"
          ! grep -Eq '"result": *"(failure|cancelled)"' <<<"$RESULTS"
```

- Without the `if:`, the job is skipped when one of its `needs` fails, and a skipped job counts as passed for a required check.
  The condition makes it run, and the step makes it fail.
- It is `always()` here, and not `!cancelled()`.
  With `!cancelled()` the job does not start in a cancelled run, and what it then reports is not certain: most such jobs end as cancelled, and some, seen on a job that calls a reusable workflow, end as skipped, which counts as passed.
  With `always()` the job runs, reads the cancelled result and fails.
- It needs exactly the jobs that block.
  A job that only informs is not in the list.
- **Decide what "skipped" means, job by job.**
  The step above lets every skip pass, which is right only when a gate skips jobs on purpose.
  Without such gates, a skip is a fault: test for `success`.
  With them, name the jobs that may be skipped and when, and let a skip of any other job fail.
  A check that guards the supply chain or a release must never be skipped into green.
- A matrix job that is skipped as a whole never gets the names of its matrix values, so a rule that requires `test (windows)` waits for ever.
  This is one more reason to require only the one job.

Projects that do this use one of three forms: a few lines of shell over `toJSON(needs)`, as above; a small action made for it, with a list of allowed skips and allowed failures; or, without such a job, a second workflow with jobs of the same names that reports success on exactly the paths that the first one ignores.
The third form must be kept the exact complement of the filter by hand.

Prove it: one pull request where a needed job fails and `ci-ok` is red, one where a job is skipped on purpose and `ci-ok` is green.

Two traps:

- **A merge queue.**
  Every workflow that holds a required check needs the trigger `merge_group`, or the queue waits for a check that never starts.
  In the queue, a gate that looks at "what this pull request changed" has nothing to look at: run everything there, or decide on purpose what the queue may leave out.
- **The same job reporting twice.**
  A workflow that runs on `push` and on `pull_request` for the same branch reports one check name from two runs.
  A cancel or a failure of the one blocks the pull request although the other passed.

## Skipping work: gate jobs, not workflows

A filter on the workflow (`paths:`, `branches:`, a commit message that skips the pipeline) means the workflow does not start.
A required check of a workflow that did not start stays pending, and the pull request cannot be merged.
A job that is skipped by its own `if:` reports success.

This is about workflows that hold a required check.
A filter on a workflow that nothing requires (a build of the documentation, a check of one folder) is common and harmless.

So when a check is required:

- the workflow always starts,
- a first job works out what changed,
- the other jobs have a condition on its outputs.

That first job is code:

- Test it, like any script.
- A change to a workflow file, or to a script that a job runs, counts as "everything changed".
- On a pull request, compare with the merge base, not with the base commit that the event names: that one can be old.
- On the main branch, compare with the last commit that was green, not with the one before; when there is none, run everything.
- When the command that lists the changes fails, the answer is "everything changed".
  A script that hides that failure skips required jobs silently.
- A label on the pull request is a good second input: one that asks for an expensive job, and one that says a job may be left out.
  Keep the labels and what they do in one place.
- A misspelled output in a condition skips the job for ever, silently.
  Read one run where the job ran and one where it did not.

Take the filter from where faults were found, not from the names of folders ([speed.md](speed.md#savings-that-are-not-worth-taking)).

GitHub's page on [troubleshooting required status checks](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/collaborating-on-repositories-with-code-quality-features/troubleshooting-required-status-checks) has the cases.

## Concurrency

Two different wishes, and one setting for both:

- **On a pull request**, a newer push makes the older run useless.
  Cancel it.
- **On the main branch**, each run is the record of one commit.
  Projects differ on whether a newer push may end it; decide it on purpose.
- **A run that publishes is never cancelled, and never dropped.**
  This is the one rule without exceptions.

Two forms give this, and both are in wide use:

```yaml
# Cancel only on pull requests
concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: ${{ github.event_name == 'pull_request' }}
```

```yaml
# Cancel always, in a group that only the pushes of one pull request share
concurrency:
  group: ${{ github.workflow }}-${{ github.event.pull_request.number || github.sha }}
  cancel-in-progress: true
```

- A group without the ref or the pull request puts every branch into one group: a push to a feature branch then cancels a run of the main branch.
- A group on the ref with a plain `cancel-in-progress: true` cancels the runs of the main branch against each other.
  Several well-known projects have exactly this, perhaps without meaning to.
- **A wrong name in the group fails silently.**
  An expression that names a field which does not exist is empty, the fallback is taken on every run, and nothing is ever cancelled.
  Check the group like any gate: push twice and see the first run end.
- Even without `cancel-in-progress`, only one run can wait in a group: a newer one replaces it.
  Two releases that share a group can so lose one of them without a word.
  Give each thing that is published a group of its own.
- With a reusable workflow, set the group in the caller.
- Starting an old run again can cancel the newest run of the same pull request, when both land in one group.
- A cancelled run shows as not successful.
  An alarm that fires on "not green" must not fire on a cancel that the pipeline did itself.

## Time limits

A job without a limit may run for 6 hours, which is the default.
A step that hangs, because it waits for an answer or for a server, then costs 6 hours and blocks the group.

- Give a job a `timeout-minutes` of about twice its usual time ([speed.md](speed.md#measure) gives the usual time).
  About half of the well-run projects that were looked at for this skill set none and live with the default.
  The limit is worth its line where a hang has happened, where the job reaches the network or runs under emulation, and where the runner is paid by the minute.
- A step that is known to hang gets a shorter limit of its own, with the incident next to it.
- A limit that is hit is a finding to look into, not a number to raise.
- A limit does not reach everything: a run that waits for an approval has no job yet, and a command inside a container that the step started may need a limit of its own.

## Conditions that do what they say

- **A condition without a status function has `success()` added.**
  `if: github.event_name == 'push'` on a cleanup step means "on a push, and only if all went well".
- **`always()` runs also when the run is cancelled**, which can keep a cancelled run alive.
  For "also after a failure" use `!cancelled()`.
  The exception is the short job that the rule requires ([above](#one-job-that-the-rule-requires)).
- **`continue-on-error` turns a red into a green.**
  On a job, the run passes although the job failed.
  It is not a way to mark a check as informative: nobody sees the failure.
  Leave the job red and out of the required set.
  The one good use is a lane that is expected to fail, such as a platform that is not supported yet: named as such, with the reason next to it, and listed as an allowed failure of the one required job.
- **A matrix stops its other jobs at the first failure by default** (`fail-fast`).
  That saves minutes, and hides whether the fault is in one system or in all.
  Turn it off where the answer matters.
- **Values from an event do not go into a script as text.**
  See [security.md](security.md#text-from-outside-in-a-script).

## Lint before the push

A workflow file that is valid YAML can still fail to load: the run then has no jobs, and the page shows an error that is easy to miss.
Each try by push costs minutes.

- Run a linter for workflows locally and in the pipeline.
  [actionlint](https://github.com/rhysd/actionlint) checks the syntax, the expressions and, with ShellCheck installed, the scripts; [zizmor](https://docs.zizmor.sh/) checks security.
  They find different things: a project that ran only the second had a group expression that the first would have caught.
- A linter can be older than a new key of the syntax and reject it.
  Then the real run decides: [runner.md](runner.md#start-a-run-by-hand-on-the-branch).
- After the first run of a changed workflow, look at the list of jobs: are all there, and did the ones you expect run.

## Several repositories

When several repositories have nearly the same pipeline, there are three ways, and each has a price.

| Way | Good for | Price |
| --- | --- | --- |
| A copy in each repository | Few repositories, pipelines that will drift apart for good reasons | A fix is made several times, and a copy falls behind unnoticed |
| A reusable workflow in one repository, called from the others | The same jobs everywhere; one place to fix | The shared repository can change every pipeline at once, so it is pinned and reviewed like a dependency; a caller cannot see the steps without opening it |
| A composite action for the common steps | The same setup inside jobs that differ | One more thing to version; its log is one step |

- Start with copies.
  Share when the third repository arrives and the copies have stayed the same.
- A copy that must stay equal to its source says so at its top, and a check compares the two.
  "Change both" in a comment is forgotten.
- What is shared is called by its commit, like any action from outside ([security.md](security.md#actions-from-others)).
- Keep one thing the same everywhere even with copies: the name of the local command, and the name of the required check.
- A workflow that needs a larger or a private runner names a hosted one as the fallback for forks, or a contributor's fork cannot run it at all.
- A label of a runner with a version in it is part of the name of a matrix job, so raising the version renames a required check.
  Keep the version out of the name, or require only the one job.

GitHub compares the two shared forms in [reusing workflow configurations](https://docs.github.com/en/actions/concepts/workflows-and-actions/reusing-workflow-configurations).
