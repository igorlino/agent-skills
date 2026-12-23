# Write the comparison of a level 2 tool

Part of the optional kit.
Use this when a person wants two releases run side by side, with every difference shown, also those no statement of the project covers.
To only learn whether the documented examples still hold, the tests of `references/examples.md` are less to write and to keep.
The script answers one question for each statement: is it still true on the new version?

## Contents

- [Find the claims](#find-the-claims)
- [Write the script](#write-the-script)
- [Good probes](#good-probes)
- [What the report reads](#what-the-report-reads)
- [First run](#first-run)

## Find the claims

Go through the project and list each sentence, example or line of code that is only true because of how the tool behaves:

- a statement in the documentation or in a skill: "exits 0 when a finding remains";
- output the code parses: a JSON field, a column, an error message;
- a default the project relies on without setting it;
- a bug the project warns about or works around.

Each one becomes a probe.
A project that only calls the tool in CI has no such list: it is level 1, and needs no script.

## Write the script

Copy `assets/compare.sh` to `scripts/<tool>-compare.sh`, with `<tool>` as the last part of `depName`, and change the lines marked `CHANGE`:

- the repository, the name of the binary, the names of the release files;
- how the checksum is published: one file for each asset, one list, or a table of several hashes as yq has;
- what differs on every run and must be hidden, such as a time.

A tool from npm or PyPI needs another `fetch`: install the exact version into the work directory, without install scripts where the package manager can do that.

Then write the probes, and three or four without a claim that show what is new: `--help`, the list of rules or commands, the default settings.

## Good probes

- **One statement for each probe**, with a name that reads as the statement.
- **Match the smallest text that proves it**, anchored: `'^exit=2$'`, not `'2'`.
  The saved result also holds the input files, so a loose expression can match the input and never fail.
- **The template has limits**, found in a trial:
  - a claim matches one line, so it cannot prove that something was removed;
  - it lists regular files of the work directory, not links and not files outside it;
  - it runs the binary with arguments, not a line of shell with a pipe.
  Change `run_one` for a probe that needs one of these.
- **Break it once.**
  Change the expression to something false and see `BROKEN`.
  A probe that cannot fail proves nothing.
- **Probe the bug too.**
  A claim "this bug exists" that comes out `BROKEN` is good news: the warning can go.
- Set the tool's configuration in the probe.
  The template already points `XDG_CONFIG_HOME` to an empty directory; a tool that reads another place needs more.
- When the project has tests that run the tool, run them with each version too, and print `FAIL <name>` when they fail.

## What the report reads

Any script works that keeps this contract:

| | |
| --- | --- |
| Arguments | `<old> <new>`, without a `v` |
| Exit code | 0 every claim holds, 1 a claim is broken, anything else: it could not run |
| A summary line | Starts with `<number> cases` or `<number> comparisons` |
| Lines it quotes | Those that start with `DIFF` or `FAIL`, and `same  BROKEN` |

The workflow runs it with a token that can only read.
A script that needs a credential does not fit there.

## First run

Run it on the version the project uses now and the one before it, not only on the newest.
Read every line:

- `same holds` everywhere on the first try is suspicious: open two of the saved results in the work directory.
- `DIFF` on nearly every probe is usually something that changes on each run, and not the release.
- `BROKEN` on the version the project uses now means that the project's statement is already wrong.

Write the result as the first entry of the release log.
