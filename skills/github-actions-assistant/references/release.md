# The release workflow

Read this when a repository publishes something that others install: a binary, a package, an image, a formula.
A release is the one part of a pipeline that cannot be taken back, so it is designed from its failures.

## Contents

- [Released by the workflow, from a tag](#released-by-the-workflow-from-a-tag)
- [A gate before the tag](#a-gate-before-the-tag)
- [Green is not a review](#green-is-not-a-review)
- [Rehearse it](#rehearse-it)
- [A release that failed half-way](#a-release-that-failed-half-way)
- [What was built from what](#what-was-built-from-what)
- [Publishing without a stored key](#publishing-without-a-stored-key)
- [The release job itself](#the-release-job-itself)

## Released by the workflow, from a tag

- A release is made by a workflow that a tag starts, never from somebody's machine.
  What a machine builds depends on what is installed there, and nobody can say afterwards what went in.
- The tag is protected: a rule says who may create one that matches the pattern, and nobody may move or delete it.
- **A tag that the workflow's own token pushes starts no workflow.**
  When one workflow makes the tag and another should release from it, the second never runs.
  Make the tag by hand or with an app's token, or do both in one workflow.
- A tag run starts with an empty cache: it cannot read the caches of other tags.
  That is right for a release ([security.md](security.md#caches)); plan the time.

## A gate before the tag

"We only tag a green commit" is a habit until something checks it.
It matters most when some jobs run later than the pull request ([design.md](design.md#tiers)): the commit that gets the tag may never have run them.

Three ways:

- **The release workflow runs the full set itself**, on the tagged commit, before it publishes, or the job that releases `needs` every test job of the same run.
  Simple, and slow.
  This is what most projects with a gate do.
  The tidy form: the tag workflow calls the workflow of the checks as a reusable workflow and needs it, so the commit of the tag is tested by the same definition as every pull request.

- **A person approves**, on an environment that the publishing job uses, after looking at the checks.
  It is a gate only as good as that look.

- **The release workflow asks whether the full set passed on this commit**, and stops when it did not:

  ```bash
  runs="repos/$GITHUB_REPOSITORY/actions/workflows/<ci-file>/runs?head_sha=$GITHUB_SHA&status=success&per_page=100"
  full=""
  for id in $(gh api "$runs" --jq '.workflow_runs[] | select(.event != "pull_request") | .id'); do
    left_out="$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$id/jobs?per_page=100" \
      --jq '.jobs[] | select(.conclusion != "success") | .name')" || exit 1
    if [ -z "$left_out" ]; then full="$id"; else echo "run $id left out:" $left_out; fi
  done
  [ -n "$full" ] || { echo "no run passed every job on $GITHUB_SHA"; exit 1; }
  ```

  The job needs `actions: read`, and every job that publishes needs this job, in each workflow that the tag starts.

**A green run is not the full set.**
A run is green when jobs were skipped, and the commit that gets the tag is often the one that skips most: it changes a changelog and a version number.
Of six releases of one project, two were tagged on a green run that had skipped the jobs that install the product on a new machine.
So look at the jobs, not at the conclusion of the run.
When a job is skipped on purpose in every run on that branch, name it as an exception in the gate.

When the push left jobs out, start the full run by hand on the commit before the tag.
After a stop, start it on the tag (`gh workflow run <ci-file> --ref <tag>`), and then start the failed jobs of the release again; the tag does not move.

Prove the gate before the first tag: run it against the commits of past releases, which changes nothing, and say which it would have stopped.
Then tag a commit that has no full run, in a rehearsal, and see the release stop.

## Green is not a review

A green pipeline says that the checks passed.
It does not say that the checks are the right ones, and after the publish there is no second try: a package registry serves a version within seconds, and a version number cannot be used again.

Before the first release of something, and before a release that changes what users rely on:

- have somebody, or a second agent that does not see your reasoning, review what is released and the tests that guard it,
- look for tests that cannot fail ([proof.md](proof.md#a-check-that-cannot-fail)),
- and go through [what no runner proves](proof.md#what-no-runner-proves).

In one case a library was tagged on a green run; a review an hour later found tests that skipped themselves on every runner.
The repair was a new version and a withdrawal of the first.

## Rehearse it

A release workflow that runs only at a release is tested four times a year, by the release.

- The cheapest rehearsal: every pull request builds all that is released, for each target, and uploads it as an artifact of the run.
  Only the job that publishes has a condition, a right to write and no cache.
- Give the release workflow a second way to start (`workflow_dispatch`) with an input that says "do everything except publish".
  It builds, signs, writes the notes and the formula, and uploads them as artifacts of the run.
- Run the rehearsal on a schedule or before each release, and after every change to the workflow.
  Some projects run it on every pull request, or make it a required check of the pull request that prepares a release; the release workflow is then tested as often as the code.
- Keep the two ways as close as the tooling allows.
  A step that only the real release runs is a step that is first tested in public; make that part small and read it twice.
- The rehearsal has no right to publish: its token cannot write, and the secret of the registry is on an environment that it does not use.

A workflow can be started by hand only once its file is on the default branch.

## A release that failed half-way

Decide before the first release what happens when step 4 of 6 fails.

- **Publish last.**
  Build everything, check everything, then publish in the shortest possible step.
- **Draft first.**
  Create the GitHub release as a draft, attach every file, then publish it.
  With [immutable releases](https://docs.github.com/en/code-security/concepts/supply-chain-security/immutable-releases) the files and the tag are locked once it is published, so a file that is missing then cannot be added.
- **A second run finishes the first.**
  Each step looks whether its result is there already: the draft exists, the package version is on the registry.
  Starting the failed jobs again must not fail on "already exists" at step 2.
- **A person publishes the draft, and the channels follow.**
  The workflow on the tag builds a draft with every file.
  When a person has looked and published it, the workflows for the package channels start on that event.
  A release that is built half is then never public.
  A matrix whose jobs each upload to a release that is already public gives users a release with files missing, for minutes or for ever.
- **Several places, one order.**
  When a release goes to a registry, a release page and a formula, write down the order, and what a user sees when only the first two are done.
- **A broken release is followed by a new version.**
  Withdraw or mark the broken one in the way its registry offers; never move the tag.

## What was built from what

A user, or you in a year, should be able to go from a downloaded file back to the commit and the run that built it.

- The release names its commit, and the run that built it.
- A checksum file is published with the files, and the documentation says how to check it.
  None of twelve small tools that were read had one, and it costs one line.
- GitHub's [artifact attestations](https://docs.github.com/en/actions/how-tos/secure-your-work/use-artifact-attestations/use-artifact-attestations) sign the link from a file to the workflow and the commit, and `gh attestation verify` checks it.
  The page says which plans have it for private repositories.
- Each place gets its own check.
  An attack that replaces the files on a release page does not have to touch the package in a registry, and the other way round.

Say in the documentation what a user can verify, and only that.

## Publishing without a stored key

The large registries accept the identity of the workflow in place of a stored token: the registry is told which repository, which workflow file and, when you choose, which environment may publish.

- There is no secret to leak or to renew.
- **The name of the workflow file is part of the agreement.**
  Renaming or moving the release workflow breaks the publish, at the next release, with an error about permission.
  The same holds for the name of the environment.
- The job needs the permission `id-token: write`, and nothing else gets it.

The registry's own page has the steps: [PyPI](https://docs.pypi.org/trusted-publishers/), [npm](https://docs.npmjs.com/trusted-publishers).

## The release job itself

- It does one thing, and is the only job with a right to write or a secret.
- Its first step checks that the tag and the version inside the package agree, and that the tag has the form of a release.
  A pattern such as `v*` also matches `vtest`, and a pre-release must not become the version that users get by default.
- No cache, and no artifact from a job that ran outside code.
- Its actions are pinned, and reviewed with more care than the rest ([security.md](security.md#actions-from-others)).
- It runs on an environment with a required reviewer when a wrong release would hurt users.
- It is never cancelled by a newer run ([design.md](design.md#concurrency)).
- It builds with the lock file of the repository, so that what is released has the dependencies that were tested.
- Its last step, or a workflow that starts after it, checks what a user would do: download the published file, check its checksum and its signature, run the public install script, and run the version command.
