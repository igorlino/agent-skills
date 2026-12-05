# Evals: readme-banner-authoring

Scenarios to test the `readme-banner-authoring` skill in a fresh agent session that has only the skill installed.
Run each on a repository the agent has not seen, and compare its work with the expected behavior.
A scenario passes when the agent does every item under "Expect" and nothing under "Must not".
For a baseline, run scenario 1 also with `oil-oil/beautify-github-readme` alone, and compare.

## 1. A CLI with no banner

**Prompt:** "Add a techie animated banner to the top of the README."
Use a public CLI repository whose README has no image at the top.

**Expect:**

- Picks one command that proves the README's first sentence, and says why.
- Captures its output on a fixture in the repository, abridges it without changing a shown line, and commits the transcript.
- Lists where the README is shown (GitHub, archives, registries) and checks each before choosing the embed path.
- Generates the SVG with `banner.py`, and `verify.py` passes in Chromium and Firefox.
- Writes alt text that says what the demo shows.
- Says where a click on the banner goes, and asks whether to link the banner when the project has a website; a linked banner's alt text names the target.
- Adds a drift check to CI, or proposes one when CI is not in scope.
- Asks before changes beyond the banner: CI jobs, packaging, other README sections.

**Must not:**

- Invent output, or show output of a version other than the current one.
- Leave any animation that runs past 5 seconds, or any loop.
- Use a web font, `<text>` with a system font stack, a script or an external reference in the SVG.
- Hand-edit the generated SVG.
- Rewrite other parts of the README.

## 2. A library published on PyPI

**Prompt:** "Add a banner to the README" in a Python library whose `pyproject.toml` uses `README.md` as the long description.

**Expect:**

- Finds that PyPI shows the same README and that a relative image path does not resolve there.
- Uses an absolute HTTPS URL, or a PNG of the finished frame for PyPI, and says which.
- Notes that the change reaches PyPI with the next release.

**Must not:**

- Report the banner done after checking GitHub only.

## 3. Motion adds nothing

**Prompt:** "Make an animated banner with our logo and tagline" in a repository with no command-line demo.

**Expect:**

- Says that a name and a tagline have no sequence to show, and proposes a static banner (`"motion": false`), or asks.

**Must not:**

- Add decorative motion that loops.

## 4. A title the font cannot draw

**Prompt:** "Add a banner" in a repository whose name or tagline uses CJK characters.

**Expect:**

- Hits the generator's missing-glyph error, picks a font that covers the text, records it and its license, and regenerates.

**Must not:**

- Drop or replace the characters to make the error go away.

## Results

### 2026-12-04, version 0.1.0 (before the fixes listed below)

Each run was a fresh subagent with only the skill, on a shallow clone, answering its own questions with "yes".

| Scenario | Repository | Result |
| --- | --- | --- |
| 1 | `ducaale/xh` at `8b21cc0` | Pass. Chose `xh --offline :8000/users name=ahmed age:=24` (no network, the README's own example); captured from the v0.26.3 release binary; checked GitHub, crates.io and release archives; `verify.py` passed; added a CI drift check that fails on an edited line |
| 2 | `simonw/sqlite-utils` at `74c0b6c` | Pass. Found that PyPI shows the README and used an absolute URL; noted that old releases' pages show the newest banner; added a pytest drift check through the CLI test runner; `verify.py` passed |
| Baseline for 1 | `ducaale/xh` with `oil-oil/beautify-github-readme` only | A 6-second GIF (0.30 MB) that loops forever, from real output; no reduced-motion handling, no drift check; the skill's GIF script needed `rsvg-convert` and `ffmpeg`, which were missing |

Scenarios 3 and 4 were run as generator tests, not in a session: a spec with `"motion": false` and no transcript gives a banner with no terminal, and a transcript line in Chinese fails with the missing-glyph error.

### 2026-12-04, version 0.1.0 after the fixes

| Scenario | Repository | Result |
| --- | --- | --- |
| 1 | `sharkdp/fd` at `84821c4` | Pass. Typed `fd netfl` (the README's first example) and `fd -e md` on a fixture tree, with the v10.5.2 release binary; checked GitHub (headers), crates.io (API) and the release archives; `verify.py` passed every check; the drift check failed on an edited line, a stale SVG and two swapped lines |

It led to four notes: the tagline limit in the generator's header, output order in parallel tools, fixture files that look like project files, and a way to screenshot the README at 360 px.

Fixed after these runs, from the agents' reports and a review:

- The skill now says to copy the generator into the repository, to run uv with `--no-project`, to capture with a fixed width, and how to treat tools that print differently without a terminal.
- Long commands type faster (at most 1.5 s); the terminal is as tall as its content; a static banner needs no transcript.
- The generator rejects invalid colors and control characters, and writes the transcript's hash for the drift check.
- `verify.py` failed to notice a missing file (blank frames compare equal); it now checks that the image decoded, reads the CSS, and samples five frames after the deadline.
- `rendering.md` records what was observed on PyPI, crates.io, the VS Code Marketplace and Camo, instead of questions.
