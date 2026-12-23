# Judge a release

Use this when a new version of a tool exists and somebody must decide what to do with it.
It works the same for an open update pull request, for a release nobody proposed yet, and for a range that was merged without a look.

## Contents

- [1. Start from what exists](#1-start-from-what-exists)
- [2. Read and sort the notes](#2-read-and-sort-the-notes)
- [3. Who it reaches](#3-who-it-reaches)
- [4. Reproduce it](#4-reproduce-it)
- [5. Act](#5-act)
- [6. The verdict](#6-the-verdict)
- [On an updater's pull request](#on-an-updaters-pull-request)

## 1. Start from what exists

- **The release log** (`docs/<tool>-releases.md`): the last version somebody judged, and the steps this project wants.
- **The pull request**: its report, its checks, its comments.
  Check that the author is the updater you expect, and look for commits of somebody else on the branch.
- **The checks first.**
  A red check decides until it is explained: read the first real error.
  Look at the same check on the main branch; red there too means the update is not the cause.
  A job that never got a machine is not a result.
  When you have only the person's word for the checks, say so under "not tested".
- **The releases**: read them with `gh`, search the project for the old version and for the tool's name, and compare the license files of the two tags.
  A project with the optional report has this on the pull request.
- **The version that is installed now.**
  Three can differ: the range or the comment, the lock file or the input, and what runs.
  Print it, or read it in a CI log.
  Everything between the installed version and the new one is new to the project.

## 2. Read and sort the notes

Read the notes of **every** release in the range.
A note in the middle is easy to miss, because the last release does not repeat it.

| Kind | Look for |
| --- | --- |
| Breaking | A heading "Breaking" or "Breaking changes"; "(breaking)" inside a line; a `!` after a commit type (`feat!:`). Prose such as "no longer" and "now requires" is not marked at all |
| Security | An advisory number (CVE, GHSA), a "Security" heading, and the advisories page of the repository. Report it whatever the rest says |
| New default | A new rule, check or behaviour that runs without being asked for. Often listed under "Added" |
| New option or feature | What the project could use. Keep it for step 5 |
| Fix | A bug this project works around, warns about or pins an old version for |
| Requirements | A new minimum version of a language, a system or another tool |
| License | A changed license file: new terms, or a new holder |
| No effect | A part of the tool the project does not use. Name the part |

The size of the version number is not evidence.
uv 0.14.0 is a minor release in the eyes of an updater, and its notes list 23 breaking changes.

**Security.**
Read each advisory of the range, not only its line in the notes.
Ask whether the project, or a command it documents, is exposed on the version it runs **now**: then the finding is urgent whatever happens to the update, and it comes first in the verdict.
A security fix often changes behaviour without the word "breaking".

**License.**
Compare the license files of the two tags, and read the difference.
The same terms with a new year or a new holder need a sentence in the verdict, and nothing more.
**Changed terms**, such as copyleft, source-available or paid, are "wait" until the person decides; do not judge the law.

When the notes are missing or thin, compare the two tags, and what the two binaries print for `--help` and for their default settings.
Say that you did.

## 3. Who it reaches

For each note that is not "no effect", go through three groups:

| Group | Where to look |
| --- | --- |
| The project | Code, configuration, CI, scripts, generated files. Search beyond imports: names of options, rules and output fields |
| Its users | The commands, examples and versions its documentation tells them to run. They may have the new version already, or stay on the old one for a year |
| Agents | Instruction files, skills and prompts that state how the tool behaves |

Give each note one of three states, with its proof:

- **Reaches**: the file and line, and what goes wrong there.
- **Does not reach**: the search you ran, and that it found nothing.
- **Unknown**: what you could not trace.

A project that supports more than one version of the tool has two questions: does it work with the new one, and does it still work with the old one.

## 4. Reproduce it

Run what matters on both versions: with the comparison script for a level 2 tool, by hand for others.

- Install into a new directory, by exact version, and check the published checksum.
- No credentials in the environment, and not in the working tree: `references/isolation.md` has the steps.
  Cut the network too when this run is the first contact with the code: a new major version, a release a few hours old, a project that changed hands.
- Read the full output once.
  "Same" also comes out when both runs failed, when the input was wrong, when a warm cache answered for the network, or when the feature was never reached.
- Test the **replacement** on both versions too.
  The one the notes recommend can be missing in the old version: uv 0.13.12 rejects `--tls-ca-store`, and `--system-certs` works on both.
- A claim of the notes that you did not see happen is "according to the notes".

## 5. Act

Only as far as the person asked.
A question gets a verdict, not a commit.

- **Raise every pin of the tool** together: the action, its version input, scripts, documentation.
  Search for the old version in every file; a history may keep it.

- **Remove what the release made unnecessary.**
  Search for links to an issue or a pull request of the tool.
  Remove a workaround only after the original problem is gone on the new version, and still gone on the oldest one the project supports.

- **Correct every statement that is no longer true**, first in what agents read, because they repeat it.

- **Add a test for each new claim**, where the project tests its documented examples or has a comparison.

- **When you add a workaround**, put the link next to it, so the next report finds it:

  ```bash
  # TODO(upstream:owner/tool#123): remove when the fix is released.
  ```

- **New features are proposals.**
  List each with the place that would gain from it, and the ones you looked at and would not use, with the reason.

- **Tell the users** what they have to do, if anything: in the changelog, by version, with the command.

## 6. The verdict

| Verdict | When |
| --- | --- |
| **Merge** | Checks are green, every note is traced, nothing reaches the project, or what reaches it is harmless |
| **Merge with these changes** | Something reaches it, and the change is written or listed |
| **Wait** | An unknown that matters, a regression reported upstream, changed license terms, a release a few hours old. Say what ends the wait |
| **Skip** | This version is bad and a later one will come. Renovate does not propose a version again after its pull request was closed |

The form, in this order:

1. The verdict, in one sentence, with the reason.
2. What reaches the project: change, version, place, what to do.
3. What was run, on which versions and system, and what it printed.
4. New options worth having, and what was considered and not applied.
5. **Not tested**: systems, features, cases.

Every statement names its source: a release, a file and line, or a command and its output.
When the person asked for changes, add the entry to the release log.
Propose a log, from `assets/releases.md`, only for a level 2 tool.

## On an updater's pull request

- **Rebase it, do not merge the main branch into it.**
  An updater stops maintaining a branch that holds commits of others.
- Changes that must go together with the new version belong on that branch, after the person agreed.
  Changes that work with both versions are better in a pull request of their own, before it.
- A verdict belongs to one commit.
  When the updater moves to a newer version, the verdict is out of date: judge the difference.
- **An action that is not on the commit of its tag is a stop.**
  Compare the commit in the workflow with the commit of the tag.
  A match proves only that the commit is the released one, not that the release is harmless.
