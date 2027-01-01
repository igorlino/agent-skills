# Keeping a pipeline working for years

Read this when you set up a pipeline that should last, when a pipeline broke without a commit, and when you review one that nobody has touched for a long time.
A pipeline rests on things that change outside the repository: the images of the runners, the runtime of the actions, the actions themselves, the service.

## Contents

- [What changes without a commit](#what-changes-without-a-commit)
- [Runner images](#runner-images)
- [Pins](#pins)
- [Schedules](#schedules)
- [Changes of the service](#changes-of-the-service)
- [A review once in a while](#a-review-once-in-a-while)
- [Changing the pipeline itself](#changing-the-pipeline-itself)

## What changes without a commit

| What | How it shows | What notices it |
| --- | --- | --- |
| The image behind a label such as `ubuntu-latest` | A tool is gone or newer, a default of the system changed | A scheduled run; the image name in the log |
| The runtime that actions run on | A warning on every run for months, then a failure on a known date | Reading the warnings; the updater |
| An action or a tool that is pinned | Nothing: it stays old, with its known faults | The updater |
| An action or a tool that is not pinned | A new behaviour from one run to the next | Nothing, which is the reason to pin |
| A service that the run downloads from | A red run with no link to the change | The known reds, a scheduled run |
| A setting or a policy of the organisation | A workflow that is blocked or waits | The message on the run |

The warnings of a green run are the early notice for most of these.
Read the annotations of a run now and then, and treat a deprecation warning as a task with a date.

## Runner images

A label with `-latest` moves to the next version of the system on GitHub's schedule, over some weeks, and a run can get the old or the new image during that time.
The [runner images repository](https://github.com/actions/runner-images) announces the moves and lists what each image holds.

Decide for each job:

| The job | Label |
| --- | --- |
| Proves "this works on a current system", and somebody will repair it when the system moves | `-latest`, with a scheduled run that finds the move before a contributor does |
| Builds what is released, or must give the same result next month | A label with the version, raised on purpose |

- Do not rely on a tool because the image has it today.
  Install what the job needs in the version it needs, or check for it at the start and say what is missing.
- A new image also brings new defaults of the system.
  In one project the first run on a new image failed a security check of the product itself: the new system trusted a certificate that the product reports.
  That was a true finding about the users' machines, and only the pipeline on a current image could give it.
- A version label is retired one day, after announced periods in which jobs on it fail on purpose.
  A red run "for no reason" on an old label is that.

## Pins

Every pin needs something that raises it, or it becomes the place where known faults live.

- **An updater for the actions**: Dependabot or Renovate reads the `uses:` lines, raises the commit and the version comment together, and waits some days after a release before it proposes it.
- **Versions that no updater reads**: a `version:` input of an action, a variable in a script, a checksum in a data file.
  Mark them so that an updater can read them, or list them where a person checks them before a release.
- **An updater's pull request is judged, not waved through.**
  The checks say what they cover; the release notes say the rest.
- **A lockfile of the workflow dependencies**, where the repository uses one, is made by its tool and never by hand, and the updater renews it.

Choosing an updater, judging one release and repairing an updater that does nothing is a subject of its own.
The skill `upstream-release-assistant` of the same collection covers it, when it is installed; the updaters' own documentation covers the configuration.

## Schedules

A scheduled run earns its place when the result can change while the repository does not: a new image, a new release of something the project installs, a certificate that ends.

- It runs on the default branch only.
- It can start late, most often at the full hour; choose another minute.
- GitHub switches scheduled workflows off in a public repository after 60 days without activity.
  A project that is finished but still installed by people loses its early notice exactly then.
  Decide who turns it on again, or accept it and say so.
- Its failure is told to the person who last changed the schedule line.
  Give it an alarm that the team sees ([observe.md](observe.md#a-red-that-somebody-sees)).
- A scheduled run that has been red for a month is worse than none: it has taught everybody to look away.
  Repair it, or remove it and write down what is no longer watched.

## Changes of the service

GitHub changes how Actions behaves several times a year: a default that becomes stricter, a trigger that is blocked, a new key of the syntax, a runtime that ends.
In 2026 that included the trigger `pull_request_target`, the rights of caches, the runtime of actions and the image behind `ubuntu-latest`.

- The [GitHub changelog](https://github.blog/changelog/) is the place; filter it for Actions.
- Do not write a fact about the service from memory into a workflow, a document or an answer.
  Open the page of the documentation, and say when you read it.
- A linter, an example in a blog and a skill, this one included, can each be older than the service.
  When they disagree with the documentation, the documentation and a real run decide.

## A review once in a while

Before a release, or twice a year, go through this with the record of the pipeline ([observe.md](observe.md#the-record)):

1. Is every job still in the table, with what it proves?
2. Which warnings do the runs print?
3. Are the updater's pull requests merged, or do they pile up?
4. Is the scheduled run on, and green?
5. Do the times and the minutes still look like the last note ([speed.md](speed.md#measure))?
6. Which known reds came back, and is one of them now a fault to repair?
7. Is the release rehearsal still run ([release.md](release.md#rehearse-it))?
8. Does the security linter still pass, with the newest version of the linter?

## Changing the pipeline itself

A workflow is code that guards the rest, so a wrong change to it lets other wrong changes through.

- One change at a time, each proven on a runner before the merge ([runner.md](runner.md)).
- For each check that you touched: seed a fault and see it fail ([proof.md](proof.md#a-check-that-cannot-fail)).
- Say when you would undo the change, and write it into the record.
- A change to a workflow file runs every job, whatever the change detection says.
- The files under `.github/workflows` have named reviewers where the repository has such rules: a change there can give itself rights.
- Moving from another system, or rewriting the workflows, keeps the old pipeline running beside the new one until the new one has caught a seeded fault in every job.
