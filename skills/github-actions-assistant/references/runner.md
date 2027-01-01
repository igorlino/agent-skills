# Proving a change on a real runner

Read this when you change a workflow or a script that a workflow runs, when a job does not run on pull requests, and when someone says that a thing "can only be tested by hand".

## Contents

- [The runner is the machine you do not have](#the-runner-is-the-machine-you-do-not-have)
- [Before the first push: what a local run shows](#before-the-first-push-what-a-local-run-shows)
- [A job that pull requests skip](#a-job-that-pull-requests-skip)
- [Start a run by hand on the branch](#start-a-run-by-hand-on-the-branch)
- [Two changes that need each other](#two-changes-that-need-each-other)
- [Watch the run you started](#watch-the-run-you-started)
- [What you may start without asking](#what-you-may-start-without-asking)

## The runner is the machine you do not have

Before you write "this needs a person and a real machine", check two things:

1. **What the hosted runners have.**
   A Windows runner has Windows, its package manager and its shell; a Linux runner takes a virtual display.
   The list of what each image holds is linked from GitHub's page on hosted runners, and the log of the step "Set up job" names the image of a run.
2. **What the code really asks for.**
   "Needs a desktop" may be a test for the variable `DISPLAY`, which a virtual display sets.

In one project the first plan for a Windows feature was "a virtual machine and a person".
The owner asked whether the Windows runner that was already in the workflow could do it.
It could: the whole first run of the product on Windows became a job.

What stays out belongs on the list of [what no runner proves](proof.md#what-no-runner-proves).

A runner is also only one machine.
It has no terminal and no person, it starts with a user that may run commands as root without a password, and its image is not the system of a user.
A fault that needs one of these does not show there.

## Before the first push: what a local run shows

A local run is the cheap place for faults of logic, and a runner is the only place for faults of the environment.

| Local run | Finds | Does not find |
| --- | --- | --- |
| The command that the job runs, on your system | Faults in the code and the scripts | What differs on the other systems; tests that your system skips |
| The same in a container with the pinned tools | Faults that need Linux, a new system, another user | The runner's image, its disk, its network, Windows and macOS |
| A tool that runs the workflow file locally in containers | Faults in the expressions, the order of steps, the conditions | The same, and all that the service adds: its caches, its artifacts, its tokens, its permissions |

Rules:

- The container has the same pinned versions as the pipeline, and runs as the same kind of user.
  A local run as root failed 12 of 44 test files of a tool that refuses to run as root; none of that was a fault.
- A failure in a local run that you did not open has no known cause.
  Do not put it down to the cause of the one before.
- A local tool that runs workflows uses other images than the hosted runners.
  A pass there is a pass of the logic, and says nothing about time or the image.

Simulating another system with a variable (`PLATFORM=windows`) finds faults in the branches of the code.
It finds none of what only the system does: a program of the host that comes first on `PATH`, a drive that refuses a change of file times, an installer that changes `PATH` for new sessions only.

## A job that pull requests skip

A job that runs only on the main branch, on a schedule or by hand is not part of the checks of a pull request.
A change to what it tests is merged unproven, unless somebody runs it first.

- When you report the checks of a pull request, **name the jobs that did not run**.
  "All checks are green" is false as a summary when the job that tests the change was skipped.
- Before the merge, start the workflow by hand on the branch, and put the link to that run into the pull request as the proof.
- Tell the person which jobs the first run on the main branch will run for the first time.

To make this possible, a workflow whose jobs depend on the event has a trigger `workflow_dispatch`, and a run that was started by hand runs every job.

## Start a run by hand on the branch

```bash
gh workflow run <file> --ref <branch>
```

- The run uses the workflow file of that branch, so a change to the workflow itself is tested.

- GitHub must already know the workflow: a new workflow file can be started by hand only once it is on the default branch.
  For a new file, a temporary `push` trigger on the branch does the same; take it out before the merge.

- The command prints no run id.
  Find the run by branch and event, and check its commit:

  ```bash
  gh run list --workflow <file> --branch <branch> --event workflow_dispatch --limit 1 \
    --json databaseId,headSha,status
  ```

- A run by hand tests the commit that is the head of the branch then.
  After another push, the proof is out of date; run it again, or say which commit it covers.

A change to a workflow needs one more look: [design.md](design.md#lint-before-the-push).

## Two changes that need each other

Change A is green only with fix B, and neither is merged.

1. Put the branch of A on top of the branch of B.
2. Start the run by hand on that branch.
3. One run proves both; link it in both pull requests, and say in A that it holds B.
4. Merge B first, then put A onto the new main branch, and let its checks run again.

## Watch the run you started

- A run that was just started may not be listed for some seconds, and a run that waits for a runner has no jobs with a result.
  Wait until its `status` is `completed`, then read the `conclusion`:

  ```bash
  gh run watch <id> --exit-status
  gh run view <id> --json status,conclusion,jobs
  ```

- The log of a job is complete only when the run has ended.
  While it runs, the status of each job and step is what you have: `gh run view <id> --json jobs`.

- On a long run, tell the person at each change of phase what is running and what is still to come.

- When it is done, read the conclusion of each job, not only of the run: [failures.md](failures.md#first-sort-the-red).

## What you may start without asking

| Action | What it costs or changes |
| --- | --- |
| Read runs, jobs, logs, settings | Nothing |
| Start a run by hand, start a failed job again | Minutes; on a private repository, money |
| Cancel a run | The work of that run, and the proof it would have given |
| Push to a branch that has an open pull request | Starts its checks again, and makes the last proof out of date |
| Merge, bypass a rule, change a setting of the repository, make a tag | The owner's decision, each time ([design.md](design.md#what-is-enforced)) |

Name the action and what it costs before you take one from the second to the fourth row.
A yes for one run or one pull request is not a yes for the next.
