# Choose the updater

Use this before you add or replace an updater other than Dependabot, which gives nobody new access.
The choice gives somebody write access to the repository, so the person makes it.

## Contents

- [The question to ask](#the-question-to-ask)
- [What each option means](#what-each-option-means)
- [Hosted Renovate: the owner's steps](#hosted-renovate-the-owners-steps)
- [Self-hosted Renovate: the owner's steps](#self-hosted-renovate-the-owners-steps)
- [Two updaters in one repository](#two-updaters-in-one-repository)
- [Merging without a person](#merging-without-a-person)

## The question to ask

Find out first, from the repository:

- Is there an updater already, and does it read every version?
  List the ones it misses.
- Does the repository publish: a release workflow, a package, a container image, a site?
- Which secrets do its workflows name?
- Does a contribution or security document say something about bots or third-party apps?

Then ask once, with your recommendation first and its reason from this repository.
An example:

> Two versions in `ci.yml` are inputs of an action, and Dependabot does not read those.
> I recommend self-hosted Renovate, because this repository publishes its own releases: with the hosted app, a third party could change the workflow that publishes.
>
> 1. **Self-hosted Renovate (recommended).**
>    Runs in this repository's Actions.
>    Only an app you own can write.
>    You create the app, keep its key, and the workflow needs an update now and then.
>    Undo: delete the workflow and the app.
> 2. **Hosted Renovate, for this repository only.**
>    Mend runs it.
>    Its app can write code, workflows and pull requests here.
>    Nothing to maintain.
>    Undo: uninstall the app.
> 3. **Keep Dependabot only.**
>    No new access.
>    These two versions stay by hand.

## What each option means

| | Dependabot | Hosted Renovate | Self-hosted Renovate | None |
| --- | --- | --- | --- | --- |
| Reads | Manifests and `uses:` lines | Those, and any version a pattern can find | The same | - |
| Who can write to the repository | GitHub, which hosts it | The app of Mend, a company | An app or a token of the owner | Nobody new |
| Secret to keep | None | None | The private key of the app | None |
| To maintain | Nothing | The config | The config, the workflow and the app | A person who looks |
| Runs | GitHub's schedule | Mend's schedule | Yours, and by hand | - |

The documentation of Dependabot covers actions in the form `owner/name@ref`, and says nothing about an input such as `version:` or a variable in a script.
That gap is the usual reason for Renovate: the updater raises the action, the program it installs keeps its old version, and the comment next to the commit names a version that does not run.

Renovate needs to write code and workflows, because the versions it raises are there.
On a repository that publishes, whoever can change a workflow can change what is published.
Branch protection limits this for the main branch only: a workflow that runs on another branch runs with the changes of that branch.
So the question is not whether Mend is trustworthy, but whether the project wants one more party on that list.

## Hosted Renovate: the owner's steps

Tell the person what to choose, because the first screens decide how far it reaches:

1. Merge `renovate.json` **before** the app is installed.
   Without a config Renovate opens a pull request of its own to add one; with one on the main branch it starts at once.
2. Install the [Renovate app](https://github.com/apps/renovate) with **"Only select repositories"** and this repository.
3. In the product choice, take Renovate only.
4. For the mode, take the one that scans and opens pull requests.
   The silent mode finds updates and shows them only in Mend's portal.

After the first run, look at every issue and pull request it opened, without a filter on the author: a filter can hide the dashboard issue.

## Self-hosted Renovate: the owner's steps

`assets/renovate-self-hosted.yml` is the workflow.
It was written from the documentation and linted, not run: do the dry run first.

1. Create a GitHub App under the owner's account, not public, without a webhook, with the permissions Renovate's [GitHub page](https://docs.renovatebot.com/modules/platform/github/) lists.
   The workflow asks for that list again, so the token cannot get more.
2. Install the app on this repository only.
3. Create an environment `renovate`, limited to the default branch.
   Put the client id in its variable `RENOVATE_APP_CLIENT_ID` and the private key in its secret `RENOVATE_APP_PRIVATE_KEY`.
   A key in the repository's own secrets could be read by a workflow on any branch.
4. Run the workflow by hand; `dry-run` is on by default there, and writes nothing.
5. Read the log, then let the schedule work.

Use an app, not the workflow's own token.
GitHub [holds the runs](https://docs.github.com/en/actions/concepts/security/github_token) of a pull request that the workflow's token opened until a person approves them, so its checks do not start by themselves.
A personal token works, but it acts as the person, in every repository it covers.
Do not keep the workflow's own token as a fallback for a missing secret: the fault then stays silent.

Name the version of Renovate in the workflow, the same one that validates the config in CI.
The action installs its own default otherwise, and that can be a major version behind.

Two permissions depend on the project: "Members: read" exists only for an organization, and "Merge queues: write" is needed only with a merge queue.
Add the matching `permission-...` line to the workflow when you grant one.

## Two updaters in one repository

Keep the updater that works, and give each dependency to one of them.

- Dependabot stays for manifests and actions; Renovate gets `enabledManagers` with only what Dependabot misses.
  `assets/renovate.json` starts that way.
- An action whose version input Renovate raises must move together with that input.
  Give both to Renovate in one group, and add the action to Dependabot's `ignore` list.
- One version must have one reader; [setup.md](setup.md) has the config for an action that Renovate knows by itself.

## Merging without a person

Never for level 1, where a person judging the update is the point, and for level 2 only when its tests are required checks.
For level 0 it is the owner's choice, and it is only as good as the required checks.

- A check that is not **required** stops nothing.
- A job with `continue-on-error: true` is green when it fails: read its log on each update.
- A job that an `if:` condition skips [counts as passed](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/collaborating-on-repositories-with-code-quality-features/troubleshooting-required-status-checks), so a required job must really run on an update pull request.
- Keep a waiting time (`minimumReleaseAge`): a bad or stolen release is often withdrawn within days.
  [Security updates do not wait](https://docs.renovatebot.com/key-concepts/minimum-release-age/) for it.
