# Survey: github-actions-assistant

What public skills already did about GitHub Actions pipelines, before the [github-actions-assistant](../skills/github-actions-assistant/SKILL.md) skill was written, and what it took from them.
Repeat it before a larger change to the skill; the difference is the news.

## What was searched

- **Date:** 2026-12-31, on skills.sh, with `skill-survey.py` of the `skill-assistant` skill.
- **Searches:** 22, for these words: github actions, ci pipeline, ci optimization, github workflow, fix ci, ci debugging, flaky tests, actions security, workflow security, ci cd, pipeline speed, github actions cache, actionlint, zizmor, release workflow, continuous integration, ci failure, devops pipeline, and four for the name.
- **Corpus:** 34 skills saved.
  Every `SKILL.md` was read; the references of the ten closest were read in part, and the scripts of none were read or run.
- **Not fetched:** `agent-ci` of redwoodjs.
- **Off the subject:** `secure-workflow-guide` of trailofbits is about smart contracts.
- The names `github-actions-assistant` and `github-pipeline-assistant` were free.
  Four skills are named `github-actions`; `pipeline-assistant` exists, for data pipelines.

## What is covered, and what is not

| Subject | Public skills |
| --- | --- |
| Templates for a workflow, by language or stack | Many |
| A loop that fixes a red pull request until it is green | Several; `gh-fix-ci` (openai) asks before it changes, two others have no limit |
| Making a pipeline faster, with measurement | `ci-speedup` (mblode) is the most complete; `ci-speedup` (starslingdev) and `ci-optimize` (paulnsorensen) measure with care |
| Sorting a red check into its causes | `ci-triage` (jwh3times) |
| A security review of a workflow | `github-actions-hardening` (github/awesome-copilot), `ci-cd-security` (superagent-ai) |
| What a job has caught, as the test of a cut | None found |
| A job that hides a fault through shared state, and a switch that only the pipeline sets | None found |
| A run by hand on a branch as the proof for jobs that pull requests skip | None found; `github-actions-efficiency` (github/awesome-copilot) validates on a live branch |
| Reading the first green run for faults | None found; `ci-pipeline-and-gates` (zakariaf) and mblode list checks that pass while checking nothing |
| One local command that the pipeline calls | None found |
| Failure messages, summaries and output for agents | Examples only |
| Keeping a pipeline working for years: images, runtimes, the service | Tables that were out of date |
| Windows, WSL2 and macOS runners | None found |
| The whole life of a pipeline in one skill | None found |

## What was taken, and what was not

| Insight | From | Decision |
| --- | --- | --- |
| The wait is the longest chain of jobs, and a saving off that chain saves minutes only | `ci-speedup` (mblode) | Taken; the script prints which job ended last |
| One run is a sample; one event at a time; cancelled is no duration | `ci-speedup` (mblode), `ci-optimize` (paulnsorensen) | Taken, with the ranges seen here: 13 to 21 minutes for the same work |
| Re-runs never enter the measurement | `ci-optimize` (paulnsorensen) | Taken, in the script |
| A lower time that comes from more failures is a change in reliability | `ci-speedup` (mblode) | Taken |
| A job smaller than its setup is merged, a far larger one is split | `ci-speedup` (mblode) | Taken |
| Credit a cache from measured time, not from "restored" | `ci-speedup` (mblode) | Taken |
| One required job at the end; gate jobs, not workflows | `ci-speedup` (mblode) | Taken, after a check in GitHub's documentation |
| On the main branch, compare with the last green commit | `ci-speedup` (mblode) | Taken |
| Cancel older runs on pull requests only | `ci-speedup` (mblode) | Taken |
| Read two runs before trusting a gate: one where it ran, one where it skipped | `ci-speedup` (mblode) | Taken |
| Where a check goes: can it be undone, does it depend only on the change, cost against catches | `ci-speedup` (mblode) | Taken, with the list of faults as the measure of "catches" |
| A flaky test passed and failed on the same commit; quarantine needs an owner and a date | `ci-speedup` (mblode) | Taken |
| Exit code 137 is memory, not a flaky test | `ci-speedup` (mblode) | Taken |
| A guard keeps its incident next to it; a record with a date to measure again | `ci-speedup` (mblode) | Taken |
| The first failed step sorts a failure before any log is read | `ci-triage` (jwh3times) | Taken |
| The first error, not the last; annotations first | `ci-triage` (jwh3times) | Taken |
| Compare the same commit on another attempt and the same job on the main branch | `ci-triage` (jwh3times) | Taken |
| A list of known reds in the repository | `ci-triage` (jwh3times) | Taken |
| Every gate maps to one statement; say what the pipeline cannot prove | `ci-pipeline-and-gates` (zakariaf) | Taken |
| Privileged against untrusted, and two workflows with an artifact between | `ci-cd-security` (superagent-ai), `github-actions-hardening` (github/awesome-copilot) | Taken, as the one question |
| A pull request from a fork without secrets is safe by design | `github-actions-hardening` (github/awesome-copilot) | Taken |
| Valid YAML is not a workflow that loads | `authoring-github-workflows` (dotnet) | Taken |
| Separate budgets for re-runs and for fixes, and a stop when nothing changes | `monitor-ci` (nrwl) | Adapted: stop after two pushes that did not change the result |
| A median and a 90th percentile over about 20 runs | `ci-speedup` (mblode) | Adapted: median and range; a small repository seldom has 20 runs of one shape |
| A test that asserts the table of jobs against the workflow files | `ci-speedup` (mblode) | Left out: more machinery than most projects need. Worth a look for a large team |
| Fixing in a loop until green | `fix-ci`, `loop-on-ci` (cursor) | Taken the other way round: a limit, and no weaker check |
| Retries for failing tests, `|| true` on scans | Several | Taken the other way round |
| An action named by its major tag is acceptable | Several | Taken the other way round, after the incidents of 2025 and 2026 |
| Tables of runner labels, runtimes and action versions | Several | Left out: three of them were out of date. The skill links to the pages |
| Running the workflow locally in containers as the proof | `local-action-verification` (google-labs-code) | Left out as a proof; named as a check of the logic, with its limits |
| Recipes for one language or one build tool | Many | Left out |
| An audit of AI agents inside workflows | `agentic-actions-auditor` (trailofbits) | Left out: a subject of its own, named as such |
| A paid runner offered inside the list of fixes | `ci-speedup` (starslingdev) | Left out |

## What 40 open-source pipelines do

The second part of the survey: the workflow files of 40 well-known projects, read on 2026-12-31, to test the advice of the skill against practice.

- **Projects:** uv, ruff, tokio, ripgrep, just, the GitHub CLI, terraform, goreleaser, golangci-lint, fzf, curl, git, neovim, cpython, pip, pytest, django, numpy, node, TypeScript, vite, svelte, react, deno, prettier, eslint, zizmor, actionlint, cosign, Homebrew, rustls, tailscale, pnpm, astro, mise, starship, chezmoi, nushell, shellcheck and cargo.
- **Corpus:** 640 workflow files with 1687 jobs, and the updater configs, saved with `gh api` and parsed as data; nothing from them was run.
- **Method:** a count of patterns over the parsed files, then two readers who checked sixteen statements of the skill against the files.
  No repository was read line by line, and the settings of the repositories were not read at that time.
  Later, `required-checks.py` read the rulesets of 14 of them: 8 name their required checks there, and 5 of those require one gathering job (uv, cargo, zizmor, TypeScript, vite), while neovim, Homebrew and golangci-lint require 15 to 38 jobs by name.
- The scripts of the count were not kept; the patterns are the rows of the table below.

| Pattern | Projects, of 40 |
| --- | --- |
| A scheduled workflow | 34 |
| A way to start a workflow by hand | 35 |
| Concurrency groups | 33 |
| A matrix that does not stop at the first failure | 33 |
| Most actions pinned by commit | 28; nearly all of them in 18; none in 6 |
| A config for an updater | 25 |
| A filter on paths at the level of a workflow | 27 |
| Some workflow that starts from no permissions | 27 |
| A call of a task runner | 27 |
| The security linter zizmor in a workflow | 17; actionlint in 5 |
| Attestations | 15 |
| A dry run of something in a workflow | 13 |
| One job that gathers the results of the others | 12, after reading |
| A time limit on most jobs | 4; on no job in 21 |
| An issue opened or updated by a workflow | 5 |
| A lockfile for actions | 0 |
| A job in WSL | 0 |

Of all references to actions, 78 % name a commit.

| Statement of the skill | Practice | Decision |
| --- | --- | --- |
| One job at the end is the only required check | 12 projects have such a job. They differ on a skipped job: some fail on it, some pass it, the most careful decide for each job | Changed: the reference asks for a rule for each job, and says that a check of the supply chain must not be skipped into green |
| Gate jobs, not workflows | Confirmed for the main workflows of the projects with such a job. Filters on workflows are normal where nothing is required. One project keeps a second workflow that reports success on the complement of the filter | Changed: the reference says that it is about required workflows, and names the second form |
| Cancel older runs on pull requests only | One of two forms. The more common one is a group that only the pushes of one pull request share, with a plain cancel. Three projects cancel runs of their main branch against each other, and one has a group with a wrong field that never cancels | Changed: both forms, the one rule without exception (never cancel or drop a run that publishes), and the silent failures |
| A time limit on every job | 21 projects set none | Changed: a recommendation, with the cases where it is worth its line |
| No retry of tests | Retries of what fetches are universal. Two projects retry tests for one named fault with its rate; one retries only the tests on a list that it keeps | Changed: retry what fetches; a retry of a test needs a recorded cause |
| No `continue-on-error` | Used on purpose for a lane that is expected to fail, with the reason | Changed: that one use is named |
| Actions pinned by commit, with an updater | The majority. The exceptions are a project's own reusable workflows, and some respected projects that name tags | Kept as the default; the exceptions are named, and the updater is called the part that does the work |
| Never `pull_request_target` for secrets | 19 projects use it, for labels and comments, and none of those read checks out the code of the pull request | Changed: the rule is "never run the code of the pull request under it" |
| A release needs a green run of its commit | No project asks for a recorded run. They test again inside the release, make the release job need the test jobs of the same run, or have a person approve | Changed: these are the first two ways now; the query for a recorded run stays as the third |
| A rehearsal of the release | 13 projects have a dry run; two run the release workflow on pull requests | Kept, and the pull request form added |
| The pipeline calls one local command | True for projects with one toolchain. Projects whose matrix is the product keep the orchestration in the workflow, with comments | Changed: both are described |
| The reason for a guard is written down | Strongly confirmed: the best workflows carry the incident as a comment on the line | Kept; three such comments are quoted in the reference |
| Print the facts of the machine | Rare: a handful of projects | Kept as it is: it comes from the cases of this skill, and costs one line |
| A red scheduled run needs an alarm | 34 projects have a schedule and few have an alarm. Those that do open one issue, and one closes it at the next green run | Kept, and the closing added |
| Measure a cache before you trust it | One project measured its test cache and found the job more than twice as fast without it | Kept; the case is quoted |
| Notes on WSL2 | No project of the 40 has a job in WSL | Kept: it is what this skill adds |

Taken from the projects, and new in the skill: a label on a pull request as the way to ask for an expensive job, fewer systems in the merge queue, a check on the name of the repository so that a fork runs no scheduled or publishing job, a hosted runner as the fallback of a private one, a cache that only the main branch saves, a check after the publish that installs what a user gets, "require the sign of success" for a program that can be killed before its summary, and the version of a runner kept out of the name of a required check.

Seen and left out: workflows generated from a program, comments from bots on pull requests, benchmarks on runners of their own, tests against the projects that depend on this one, and a model that sorts failures of a run.
Each is worth it for a large project, and none is a decision that a small one has to make.

## What 20 smaller and other projects do

The first 40 are large projects with many maintainers, in Rust, Go, Python and JavaScript.
A second sample, read on 2026-12-31, has what they lacked.

- **Small tools with one or two maintainers:** zoxide, hyperfine, delta, eza, difftastic, lazygit, age, direnv, sh, bats-core, mkdocs and serilog.
- **Other ecosystems:** junit, guava and okhttp for Java; Polly and serilog for .NET; fmt, json and Catch2 for C++; SwiftLint for Swift.
- **Corpus:** 126 workflow files with 290 jobs, read in full except for the side workflows of two projects.

| Pattern | The 40 | The 20 |
| --- | --- | --- |
| No action pinned by commit | 6 | 10 |
| A config for an updater | 25 | 12 |
| One job that gathers the results of the others | 12 | 2, both in large projects |
| No time limit on any job | 21 | 12 |
| A scheduled workflow | 34 | 12 |
| Concurrency groups | 33 | 10 |
| The security linter zizmor in a workflow | 17 | 2 |

What the twelve small tools have, against the row of the skill for "a tool of one person":

| Item | Have it, of 12 |
| --- | --- |
| The checks on pull requests and on the main branch | 12 |
| Three systems | 10 |
| A release by workflow | 10 |
| An updater | 7; with a waiting time: 0 |
| `permissions` in the workflows | 6 |
| A release that depends on the tests of its commit | 4 |
| A scheduled check | 4; with an alarm: 0 |
| Older runs of a pull request cancelled | 4 |
| Time limits | 1, and 2 in part |
| Actions pinned by commit | 2; together with an updater: 1 |
| A checksum file with the release | 0 |

What an agent should point out first in such a project, by how often it was found: a secret that publishes in a job with an action of somebody else named by a tag or a branch (7 of 12), a release that does not depend on the tests of its commit (6), no `permissions` in the workflow that publishes (6), a stored token where the registry takes the identity of the workflow (3), and a release whose files are uploaded one by one to a release that is already public (1).

Changed in the skill because of this sample:

- `design.md` says that the first row of its table is a target, lists what to look at first in a small project, and adds the job on the oldest supported version, the build of the release on every pull request and the check of generated files.
- `release.md` has the gate as a reusable workflow that the tag workflow calls, the rehearsal that costs nothing, and the draft that a person publishes before the channels follow.
- `security.md` puts a secret into the step that uses it, and names the tool that must be called by its tag.
- `speed.md` has the matrix that is kept small with single added entries, and one job that writes the cache.

Left out: what is specific to one ecosystem, such as build scans and toolchains for Java, the pin of the SDK for .NET, compiler containers for C++, and the choice of Xcode.
They are in the survey notes only; the skill keeps to decisions that every pipeline has.

## What the projects that run WSL do

None of the first 60 projects has a job in WSL.
A search of public workflow files for the setup action of WSL, its shell and `wsl.exe`, on 2026-12-31, found 308 repositories.
The workflows of 26 of the better known were read in full for their WSL parts: nvm, uutils coreutils, ruby, nebula, Erlang/OTP, mycli, mal, the npm CLI, chef, Rancher Desktop, k0s, eslint-plugin-import, GitPython, SSH.NET, helm-diff, helm-secrets, cargo-llvm-cov, osync, dorothy, IKVM, sshpiper, px, gh-aw, httrack, and two that only mention WSL (kscript, libusb).
Three more install WSL and run no step inside it.

| Note of the skill, from its own runs | In these projects |
| --- | --- |
| Check that it is WSL 2 | Confirmed, and needed: two projects found WSL 1 after the setup |
| Programs of Windows on the `PATH` of Linux | Not seen as a complaint; no project turns it off, and some rely on it |
| The Windows drive is not a Linux file system | Confirmed; projects work in the file system of the distribution |
| The Windows drive fills up | Not seen |
| Crossing the border is slow | Confirmed for files |
| `wsl.exe` prints text with NUL bytes | Confirmed; `WSL_UTF8=1` is the repair |
| Installing a distribution can hang | Confirmed and worse: three projects cite an issue of the runner images in which the start of WSL 2 freezes the runner, so that only a limit of the job helps |
| A new distribution is a new system | Confirmed |
| No terminal; the user matters | Confirmed; the default user is root |

New in `platforms.md` from these projects: name the version and verify it, WSL 1 only on the ARM runner, the limit on the job and not only on the step, a distribution that stops between steps, `WSLENV`, Windows line ends in step scripts, the rewriting of paths by Git Bash, the mount option for permissions, retries for the update and the packages, and where such a job runs.

Not settled: what the setup action installs by default.
The comments of the projects disagree, so the skill says to name the version and check it.

## What the skill adds from its own cases

These come from two long sessions on the pipeline of one public repository with jobs on Ubuntu, macOS and a Windows runner with WSL2.

- A coverage review before a cut withdrew a proposal that would have removed a proof.
- Splitting a job showed a fault that the earlier steps of the single job had repaired on every run.
- The first green run of a new job held three faults of the product.
- An assertion searched for a line that the program never prints.
- A linter gave 24 new findings when its files were spread over several calls.
- Step times were wrong when taken from the step and right when taken from the timestamps; per-test seconds ended a wrong guess.
- A job that pull requests skip was proven by a run by hand on the branch, also for two changes that needed each other.
- A red main branch came from a full disk on the runner, and a cancelled job from a missing macOS runner.
- A scheduled-only tier was accepted only with a gate before a tag and an alarm.

## What was not checked

- The cost lessons rest on GitHub's documentation; the repositories of the cases are public, so no minute was billed.
- The example of one required job and the gate before a tag were not run on a repository with a required check.
- The skill was compared with a session without it on four of the eight scenarios, once each; `evals/github-actions-assistant.md` has the results.
