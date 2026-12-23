# Troubleshooting

Each row happened while this setup was built or tested, unless it says "documented".

## Contents

- [Renovate](#renovate)
- [The report](#the-report)
- [The comparison](#the-comparison)
- [GitHub Actions](#github-actions)

## Renovate

| Symptom | Cause | Do |
| --- | --- | --- |
| It opened nothing after the installation | Everything is up to date, or the newer releases are still inside `minimumReleaseAge` | Run the dry run: it names what is waiting |
| It opened nothing, and there is no dashboard issue either | The app has no access to this repository, or runs in silent mode | The owner checks the app's settings on GitHub and in Mend's portal |
| The dashboard issue seems to be missing | The search filtered on an author name that does not match | List all open issues |
| A newer release exists and nothing shows it | The dashboard does not list a release that waits | The dry run, column `WAITING` |
| A release stays waiting for ever | Its source gives no date, and [Renovate then holds it](https://docs.renovatebot.com/key-concepts/minimum-release-age/) (documented) | `minimumReleaseAgeBehaviour: "timestamp-optional"` in a rule for that source only |
| A marked version is not found | The version is not directly below the comment, the comment has another form, or the file is not in `managerFilePatterns` | `pins.py check`, then the dry run |
| A pin that nobody wrote appears | A fixture or an example holds the comment | Split the string in the fixture, or narrow the patterns |
| The dry run finds no file | The file or the config is not in git yet | `git add` first |
| The dry run finds no release on GitHub | No token: Renovate skips GitHub releases without one | A token without permissions in `RENOVATE_GITHUB_COM_TOKEN` |
| The validator accepts a config that the app refuses | Given a file name, it reads the file as a global config | `--no-global`, as `renovate-check.sh` does |
| A replaced setting passes the validator | Only `--strict` reports it | `--strict`, as above |
| The validator and the run disagree in another way | They are two versions of Renovate: a self-hosted action installs its own default | Name one version in the workflow and in the CI step |
| The dry run shows `NOT LOOKED UP` | GitHub refused the token | A real token without permissions; until then the lookup is untested |
| Installing Renovate fails | Its package needs a recent Node.js | Its `package.json` names the versions |
| The action moved and the installed version did not | They are two dependencies | One `groupName` for both |
| A closed update does not come back | That is how a version is skipped | Tick it in the dashboard issue, or wait for the next version. To start the checks of an open update, tick its rebase box: do not close and reopen it |

## The report

| Symptom | Cause | Do |
| --- | --- | --- |
| No comment on the pull request that adds the workflow | The base branch has no scripts yet | Nothing: the next pull request has one |
| No comment on an update | The changed file is not in the `paths` of the workflow, or no **marked** version changed | Compare `files`, `paths` and `managerFilePatterns` |
| No comment on a pull request from a fork | Its token cannot write | Read the log of `compare`, or run the report on your machine |
| "The release notes are missing" | A tool from npm or PyPI without an entry in `notes`; or the project writes tags without releases | Add the entry, or read the changelog |
| No flags, and the release breaks something | The notes say it in prose | The report searches for words. Read the notes |
| A security flag: not on the commit of its tag | The tag moved, the comment is wrong, or the commit is not the released one | Do not merge. Compare the two commits |
| `pins.py` exits 2 and names a setting | An unknown name or a wrong type in the settings file | Fix the name; it refuses rather than ignore a typing error |

## The comparison

| Symptom | Cause | Do |
| --- | --- | --- |
| Every probe differs | A time, a path or a version in the output | Hide it in `run_one` |
| Everything is the same, against the notes | Both runs failed in the same way | Open the saved results |
| It passes here and fails in CI | A configuration of the person who runs it, or another system | Print the version and the config the tool loaded |
| A checksum does not match | A broken download, or a release that was replaced | Download once more; then stop and tell the person |

## GitHub Actions

| Symptom | Cause | Do |
| --- | --- | --- |
| A job is cancelled after a long wait, with no step run | No machine was free | Run it again later; it says nothing about the update |
| The checks of an update do not start | The pull request was opened with the workflow's own token, and [waits for approval](https://docs.github.com/en/actions/concepts/security/github_token) (documented) | An app of the owner for the updater. Not a person's token, and not the workflow's token as a fallback |
| A required check stays "pending" | Its workflow was [skipped by a path filter](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/collaborating-on-repositories-with-code-quality-features/troubleshooting-required-status-checks) (documented) | Do not require a workflow that has `paths`, such as the report. Or remove the filter and let the job end early by itself: a step that finds nothing to do passes |
