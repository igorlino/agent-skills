# GitHub Actions and the github-actions-assistant skill

Which facts of the [github-actions-assistant skill](../skills/github-actions-assistant/SKILL.md) depend on how GitHub Actions behaves, where each was read or seen, on which date, and how to check them again.
GitHub changes this service several times a year; the skill links to the pages and states few facts itself, and this page is where those few are kept true.

## How to check again

1. Read the [GitHub changelog](https://github.blog/changelog/) for Actions since the last date below.
2. For each row of the tables: open the page, and compare the sentence.
   Run the command of a row that has one, on a repository with runs.
3. Change the skill where a fact moved, bump its version, and write the new date here.
4. Run the survey of `docs/github-actions-survey.md` again before a larger change.

Do this before each release of the skill, and when a user reports that a statement is wrong.

## Read on GitHub's pages

Last read on 2026-12-31.
The paths are below `https://docs.github.com/en`.

| Fact in the skill | In | Page |
| --- | --- | --- |
| A job without `timeout-minutes` may run for 360 minutes; a step can have its own | `design.md` | `/actions/reference/workflows-and-actions/workflow-syntax` |
| A matrix stops its other jobs at the first failure by default | `design.md` | the same |
| When any permission is named, the others are set to none | `security.md` | the same |
| A waiting run of a concurrency group is cancelled by a newer one, also without `cancel-in-progress` | `design.md` | the same |
| `continue-on-error` on a job lets the run pass | `design.md` | the same |
| `cache-mode` exists, and low-trust events read only | `security.md` | the same, and `/actions/reference/workflows-and-actions/dependency-caching` |
| A condition without a status function has `success()` added; `always()` also runs on a cancel; `!cancelled()` is recommended | `design.md` | `/actions/reference/workflows-and-actions/expressions` |
| A workflow that a filter skipped leaves a required check pending; a job skipped by a condition reports success | `design.md`, `failures.md` | `/pull-requests/collaborating-with-pull-requests/collaborating-on-repositories-with-code-quality-features/troubleshooting-required-status-checks` |
| A merge queue needs the trigger `merge_group` | `design.md` | the same |
| A check can be required only after a success within seven days; job names must be unique | `design.md` | the same, and `/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches` |
| Schedules: default branch only, late under load, off after 60 days without activity in a public repository, failure told to the last editor of the schedule | `observe.md`, `upkeep.md` | `/actions/reference/workflows-and-actions/events-that-trigger-workflows` |
| An event made with the workflow's token starts no workflow; a pull request opened with it gets runs that wait for approval | `failures.md`, `release.md` | `/actions/concepts/security/github_token` |
| `workflow_dispatch` needs the file on the default branch | `runner.md`, `release.md` | `/actions/reference/workflows-and-actions/events-that-trigger-workflows` |
| `pull_request` workflows do not run on a merge conflict | `failures.md` | the same |
| A pull request from a fork has no secrets and a read-only token; first-time contributors need approval | `security.md`, `failures.md` | the same, and `/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository` |
| A run that Dependabot started has only Dependabot's secrets | `failures.md` | `/code-security/reference/supply-chain-security/troubleshoot-dependabot/dependabot-on-actions` |
| `${{ }}` is replaced before the shell runs; the repair is a variable | `security.md` | `/actions/concepts/security/script-injections`, `/actions/reference/security/secure-use` |
| `pull_request_target` is blocked by default in public repositories | `security.md` | `/actions/reference/security/securely-using-pull_request_target` |
| The lockfile covers actions that an action calls, and not a reusable workflow | `security.md` | `/actions/concepts/security/workflow-dependency-lockfiles` |
| A tag run cannot read the caches of other tags | `release.md` | `/actions/reference/workflows-and-actions/dependency-caching` |
| A published immutable release locks its files and its tag; draft first | `release.md` | `/code-security/concepts/supply-chain-security/immutable-releases` |
| Artifact attestations and `gh attestation verify` | `release.md` | `/actions/how-tos/secure-your-work/use-artifact-attestations/use-artifact-attestations` |
| Standard runners are free for public repositories; larger runners are always billed; each job is rounded up to a minute; a macOS minute costs about ten times a Linux minute | `cost.md` | `/billing/concepts/product-billing/github-actions`, `/billing/reference/actions-runner-pricing` |
| Hosted macOS runners with Apple processors run no containers; few macOS jobs run at once | `platforms.md` | `/actions/reference/runners/github-hosted-runners`, `/actions/reference/limits` |
| A `-latest` label moves over some weeks | `upkeep.md` | `https://github.com/actions/runner-images` |

Read on other pages, on the same date:

| Fact in the skill | In | Page |
| --- | --- | --- |
| Trusted publishing names the repository, the workflow file and, by choice, an environment | `release.md` | `https://docs.pypi.org/trusted-publishers/`, `https://docs.npmjs.com/trusted-publishers` |
| zizmor reads workflows and has audits for the faults that `security.md` names | `security.md` | `https://docs.zizmor.sh/audits/` |
| actionlint runs ShellCheck on the scripts of a workflow when it is installed | `design.md` | `https://github.com/rhysd/actionlint/blob/main/docs/checks.md` |

## Seen on real runs

| Fact in the skill | In | Seen with |
| --- | --- | --- |
| The rules of a branch, with the required checks of its rulesets, are readable without the admin right; the older branch protection is not | `scripts/required-checks.py` | `gh api repos/{owner}/{repo}/rules/branches/<branch>` on five public repositories, gh 2.108.0, 2027-01-01 |
| GraphQL marks each reported check of a pull request as required or not (`isRequired`) | `scripts/required-checks.py` | A pull request of a public repository whose protection is not readable, 2027-01-01 |
| The jobs of a run with `filter=all` hold every attempt, each with `run_attempt` | `scripts/run-times.py` | A run of five attempts, 2027-01-01 |
| The same job took 13 to 21 minutes on different runners | `speed.md` | Six runs of one job on a hosted Windows runner, December 2026 |
| A job object has `created_at`, `started_at` and `completed_at`, and its steps have times | `scripts/run-times.py` | `gh api repos/{owner}/{repo}/actions/runs/<id>/jobs`, gh 2.108.0, 2026-12-31 |
| The commands with `--json` and `--jq` that the references quote print what they say | `failures.md`, `runner.md`, `design.md`, `release.md`, `cost.md` | Run on a public repository, gh 2.108.0, 2026-12-31 |
| `gh workflow run --ref` uses the workflow file of the branch | `runner.md` | Four runs on a branch, December 2026 |
| No log of a job while the run is in progress | `runner.md`, `failures.md` | `gh run view --log`, gh 2.108.0 |
| A macOS job cancelled after about 15 minutes with "The job was not acquired by Runner of type hosted" | `platforms.md`, `failures.md` | Two runs on one day, December 2026 |
| The notes on WSL2: programs of Windows on `PATH`, the Windows drive, the slow calls, the hang of an install | `platforms.md` | A hosted Windows runner with a new Ubuntu distribution, December 2026 |
| `zizmor --offline` reads a workflow and reports findings with a confidence | `security.md` | zizmor 1.33.1 |
| A run with skipped jobs is green, and the gate looks at the jobs | `release.md` | `gh api` on the six releases of igorlino/rigz before 0.3.1, and the release of 0.3.1, which a gate with the same rule let through; 2027-01-01 |
| A gathering job with `if: !cancelled()` ends as cancelled or as skipped in a cancelled run | `design.md` | `gh api` on cancelled runs of public repositories, 2027-01-01: 31 jobs cancelled, 6 skipped; the skipped ones are all of one project, whose job calls a reusable workflow |
| actionlint reports a field in a concurrency group that does not exist | `design.md` | actionlint 1.7.12, on a test file |
| The patterns of 60 open-source projects that `design.md` and others cite | several | Their workflow files as of 2026-12-31; `docs/github-actions-survey.md` |
| The notes on WSL that come from other projects | `platforms.md` | The workflow files of 24 projects that run WSL, as of 2026-12-31; none of these notes was run for the skill |

## Not checked

- What a rule does with a required check after its job was renamed.
  GitHub's pages do not say it; `design.md` tells the reader to test it.
- The example of one required job at the end: written from the documentation, not run on a repository with a required check.
- The gate before a tag when it refuses: seen on the commits of past releases, not inside a release.
- Whether actionlint accepts the keys that were new in 2026.
- Billed minutes on a private repository: the repositories of the cases are public.
