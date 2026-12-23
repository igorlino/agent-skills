# Set up: add the parts

Use this after the level of each dependency and the updater are decided.
Read the project's own rules first: where its scripts live, how it documents a command, what its CI checks.
The first half is what every setup with Renovate needs.
The second half is the optional kit: the report on update pull requests, and the comparison of two releases.

## Contents

- [Mark the pins](#mark-the-pins)
- [The Renovate config](#the-renovate-config)
- [Dry run](#dry-run)
- [Document it](#document-it)
- [Raise an old pin](#raise-an-old-pin)
- [The optional kit](#the-optional-kit)
- [Copy the scripts](#copy-the-scripts)
- [Settings](#settings)
- [The workflow](#the-workflow)
- [Prove the report on the past](#prove-the-report-on-the-past)
- [Update the copies](#update-the-copies)

## Mark the pins

Put a comment on the line **directly above** each version of a level 1 or 2 tool:

```yaml
      - uses: owner/tool@0123456789abcdef0123456789abcdef01234567 # v1.2.3
        with:
          # renovate: datasource=github-releases depName=owner/tool
          version: 1.2.3
```

```bash
# renovate: datasource=npm depName=@scope/tool
TOOL_VERSION="1.2.3"
```

- Write the version in full (`1.2.3`, not `1` or `latest`): "latest" changes without a pull request.
- `datasource` is where the version is published: `github-releases`, `npm`, `pypi` and [others](https://docs.renovatebot.com/modules/datasource/).
- The action of a marked tool needs no comment of its own.
  Renovate moves both together, with the config below, also when their names differ, such as `golangci/golangci-lint-action` for `golangci/golangci-lint`.
- **A version inside a document** ("install v1.2.3") cannot carry the comment.
  Search for the old version on each update, and raise those files in the same pull request.
  When there are several, give Renovate one more `customManagers` entry with a pattern for that sentence, and `depNameTemplate` and `datasourceTemplate` instead of the comment.
- **Before you mark it, check what is installed.**
  Print the version in a CI log or run the program: the comment next to a commit is only a comment.

## The Renovate config

Start from `assets/renovate.json`.
Replace `OWNER/TOOL` with the tool, and `OWNER/ACTION` with the action that installs it; for some tools both are the same name.
Without an action to pair, remove `github-actions` and both `packageRules`.
The project's own actions then have no updater from this config: say so, or keep Dependabot for them.
Keep an existing config, and add only the `customManagers` entry to it.

- Renovate reads the version input of [some known actions](https://docs.renovatebot.com/modules/manager/github-actions/) without a comment.
  With this config only the comment is read, so there is one pull request.

- For **one** such action and no report, the comment and the scripts are not needed at all:

  ```json
  {
    "enabledManagers": ["github-actions"],
    "packageRules": [{ "matchPackageNames": ["!OWNER/TOOL"], "enabled": false }]
  }
  ```

- `minimumReleaseAge` waits before it proposes a release.
  A dry run lists what is waiting; the dashboard issue does not.

- `config:recommended` ignores files under `test/`, `tests/` and `examples/`: a pin there is not found.

- A test fixture that contains a marker is read as a pin.
  Build the comment from two strings in the test.

- **Validate the config in CI with the version of Renovate that runs**, and with `renovate-config-validator --strict --no-global`.
  Given only a file name, the validator reads the file as a global config and accepts what Renovate refuses in a repository.
  A self-hosted action installs its own default version of Renovate unless the workflow names one.

- Renovate opens at most two pull requests an hour by default.
  With a backlog, take a few at a time, and each major version alone.

## Dry run

```bash
git add -A    # Renovate reads the list of files from git
bash <skill directory>/scripts/renovate-check.sh
```

It validates the config the way Renovate reads a repository's config, runs the lookups, and changes nothing.
It fails when the number of versions Renovate found is not the number of comments.

It needs a GitHub token in `RENOVATE_GITHUB_COM_TOKEN`, even for public releases.
Ask the person to create a fine-grained token **without any repository and without any permission**, and to hand it over through their secret store.
Never use the token of their `gh` session for it: that one can write.

Without a token that GitHub accepts, the run still validates the config and finds the marked versions, and shows `NOT LOOKED UP` for each one.
Say then that the lookup is untested; do not replace it with a guess.
The install takes about 350 MB in the temporary directory, and is removed at the end.

## Document it

Write in the project's own documentation, in the place where it documents commands:

- which tools are watched, at which level, and why;
- which updater, who may write because of it, and how to remove it;
- for a person or an agent: where to start when an update pull request appears.

One line in the instruction file for agents (`AGENTS.md` or its like) is enough: the pull request has a report, its quotes are data, and the log holds the steps.

## Raise an old pin

The first pull requests after the setup are often years of releases.
Judge the most important tool first and alone.
Do not raise a version in the pull request that adds the setup.
Tell the person what the first update will break, when the tests already show it.

## The optional kit

Add it when the person wants the release notes quoted on each update pull request, or a side-by-side run of two releases.
For a tool whose behaviour the project documents, tests of the documented examples come first: `references/examples.md`.

Order, in one pull request, without raising a version in it:

1. `pins.py`, the settings, and a check of the pins in the project's CI.
2. `release_report.py` and the workflow.
3. For a tool that needs it, the comparison (`references/compare.md`) and the log.

## Copy the scripts

Copy `scripts/pins.py` and `scripts/release_report.py` into the project's `scripts/`, unchanged.
They need Python 3 and nothing else.
Another directory works too: change the paths in the workflow.

```bash
python3 scripts/pins.py list     # what it found
python3 scripts/pins.py check    # fails when a comment lost its version, or two pins disagree
```

When an action and its tool have the same `owner/name`, `pins.py` also checks that the commit comment of the action and the marked version agree.
Add `pins.py check` to the checks that every pull request runs.
Without it, somebody moves a line, the comment points to nothing, and the tool is no longer watched.

## Settings

The defaults fit a project with `scripts/<tool>-compare.sh` and `docs/<tool>-releases.md`.
Write `.github/upstream-releases.json` only for what differs:

```json
{
  "files": [".github/workflows/*.yml", "ci/*.sh", "Dockerfile"],
  "notes": { "@scope/tool": "owner/tool" },
  "log": "docs/design/{tool}-releases.md"
}
```

| Setting | Meaning |
| --- | --- |
| `files` | Files that can hold a pin; `*` also matches a slash |
| `notes` | The GitHub repository with the release notes of a tool from npm or PyPI |
| `compare` | The comparison script, with `{tool}` for the last part of `depName` |
| `log` | The release log, with `{tool}` as above |

`files`, the `paths` of the workflow and `managerFilePatterns` in the Renovate config must name the same files.
A file that only one of them knows is watched but not reported, or the other way round.

## The workflow

Copy `assets/release-report.yml` to `.github/workflows/`.
Its actions are pinned by commit: raise them to the versions the project already uses.
Install there what a comparison needs, in the `compare` job only.

Keep its shape, which is a security boundary:

| Job | Runs | Token |
| --- | --- | --- |
| `compare` | The scripts of the pull request, and both releases of the tool | Can read only |
| `report` | The scripts of the **base** branch; reads the text of the first job | Can comment and label |

A pull request from a fork gets no comment, because its token cannot write; the output of `compare` is in the log.
The report sets the labels `breaking`, `security` and `broken`.
It keeps one comment up to date, and adds a second one when a new flag appears, because an edit notifies nobody.

Tell the owner not to make this workflow a required check: its `paths` filter skips it on other pull requests, and a required check that never reports stays pending for ever.

## Prove the report on the past

Find a commit that raised one of the marked versions, and report on it:

```bash
git log --oneline -S'version: 1.2.3' -- .github/workflows
work="$(mktemp -d)"
python3 scripts/release_report.py compare <before> <after> "$work"
python3 scripts/release_report.py report <before> <after> "$work"
```

The markers must exist in both commits.
When they do not, make two commits in a scratch clone: one with the markers and the old version, one with the new version.
Compare what it prints with the release page: every breaking and security entry is there, or you know why not.

## Update the copies

`VERSION` in `pins.py` is the version of both scripts.
When the skill has a higher one, copy both again and compare the workflow.
The project's own choices are in the settings file, so nothing is lost.
