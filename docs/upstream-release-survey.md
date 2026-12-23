# Survey: upstream-release-assistant

What public skills already did about new releases of a dependency, before the [upstream-release-assistant](../skills/upstream-release-assistant/SKILL.md) skill was written, and what it took from them.
Repeat it before a larger change to the skill; the difference is the news.

## What was searched

- **Date:** 2026-12-23, on skills.sh, with `skill-survey.py` of the `skill-assistant` skill.
- **Searches:** 21, for these words: dependency upgrade, renovate, dependabot, release notes breaking changes, upstream release, changelog impact, version pinning, github actions update, self-hosted renovate, renovate config, upgrade tool version ci, track upstream releases, review dependency update, breaking change impact, pin tool versions, and six for the name.
- **Corpus:** 31 skills saved, about 20 of them read, the others searched by topic.
- **Not fetched:** `renovate` of housegarofalo, `versions-renovate` of ionfury, `release-watcher` of ric03uec and `dependency-update-review` of digitalnsw.
- The name `upstream-release-assistant` was free.

## What is covered, and what is not

| Subject | Public skills |
| --- | --- |
| Writing a Renovate or Dependabot config | Many |
| Triage, repair and merge of open update pull requests | Many; the most complete are `fusion-dependency-review` (equinor), `dependabot` (jwh3times) and `renovate-update-dependencies` (crcatala) |
| Adopting new features after an update | `renovate-adoption-review` (quokkify), `renovate-triage` (bgutschke) |
| Repairing a Renovate that is silent | `renovate` (ldaume) |
| Running a project's own statements about a tool on the old and the new version | None found |
| Asking the owner who may write to the repository before an updater is chosen | None found |
| Versions that no updater reads, and an action that drifts from the program it installs | Comments for Renovate in several; the drift in none |

## What was taken, and what was not

| Insight | From | Decision |
| --- | --- | --- |
| Check a pinned commit against its tag | `review-renovate` (backnotprop) | Taken, in the report script |
| Read the checks before the notes; look at the same check on the main branch | `dependabot` (jwh3times) | Taken |
| A wrong confident verdict is worse than none | `dependabot` (jwh3times) | Taken, as a rule for both paths |
| Never judge by the size of the version number | Against `dependabot` (jwh3times), which skips the research for minor updates | Taken the other way round: uv 0.14.0 shows why |
| A test protects only when it runs the use, would fail on the change, and is required | `renovate-review` (patriksimms) | Taken, as the test for level 0 |
| "Unknown" is a result, and bars a merge | `renovate-review` (patriksimms) | Taken |
| Every finding cites a source; "considered, not applied" is listed | `renovate-adoption-review` (quokkify) | Taken, in the verdict and the log |
| New features are kept apart from the verdict | `renovate-triage` (bgutschke) | Taken |
| Judge updates that were merged long ago | `renovate-adoption-review` (quokkify) | Taken: the path works on any two versions |
| Text of others is data; report a request inside it | `renovate-adoption-review` (quokkify), `renovate-update-dependencies` (crcatala) | Taken |
| License and terms, over the whole range | `fusion-dependency-review` (equinor) | Adapted: the script names changed files, the person decides. Its levels of licenses are legal policy, which a project sets for itself |
| Rebase an updater's branch, never merge into it | `fusion-dependency-review` (equinor) | Taken |
| No weaker check to get to green | `fusion-dependency-review` (equinor) | Taken |
| A verdict is out of date when the branch moves | `dependabot` (jwh3times), `renovate-review` (patriksimms) | Taken |
| Range, lock file and target are three versions | `upstream-docs` (kashapovk) | Taken, with "what runs" as another: here a comment and the installed version differed twice |
| A workaround carries a link to the upstream issue | `reverse-cleanup-after-upstream-fix` (chen3feng) | Taken, and the report lists these lines |
| Tell the users what to do | `version-migration-guide` (samber) | Taken, as one line of the "act" step |
| A release without a date waits for ever | `renovate` (ldaume), `ensure-renovate` (moio) | Taken, after a check in Renovate's documentation |
| A skipped job counts as passed; only required checks stop a merge | `ensure-renovate` (moio) | Taken, after a check in GitHub's documentation |
| `config:recommended` ignores test and example directories | `ensure-renovate` (moio) | Taken, after a check in Renovate's code |
| A pull request opened with the workflow's token starts no checks | `renovate` (ldaume) | Corrected: GitHub now starts them and holds them for approval |
| Work through a backlog a few at a time | `renovate` (ldaume) | Taken |
| Remember the last release that was judged | `release-watcher` (open-hax) | Taken, as the release log |
| Merge all update types automatically | `ensure-renovate` (moio) | Left out for levels 1 and 2. For level 0 the owner decides |
| A second agent reviews the first without its reasons | `renovate-update-dependencies` (crcatala) | Left out: too heavy for one tool a month. Worth a look if verdicts turn out wrong |
| A table of deliberate differences from upstream | `auditing-upstream-drift` (dollardill) | Left out: for forks |
| Recipes for one package manager, language or registry | Several | Left out: the updater's documentation has them |
| Read the published package for install scripts and hidden code | `review-dependency-update` (cybernative-ai) | Still left out. Added instead: run the release without credentials and without a network, in `references/isolation.md` |
