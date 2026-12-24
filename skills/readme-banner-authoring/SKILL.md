---
name: readme-banner-authoring
description: >
  Use when adding, redesigning or reviewing the banner at the top of a repository's README, above
  all an SVG banner with a terminal or code demo, animated or static: what it should show, how it
  renders on GitHub and package registries, motion that respects readers, alt text, and how to keep
  its demo output from going stale. Do not use for redesigning the rest of the README, for logos,
  social preview images or badges alone, or for AI-generated raster artwork.
compatibility: >
  The scripts need Python with uv (fontTools; Playwright with Pillow for verify.py) and a TrueType
  monospace font. Tested on GitHub.com, Chromium 159, Firefox 159 and WebKit 26.5.
metadata:
  author: igorlino
  domain: documentation
  version: "0.1.3"
  tested-with: "fontTools 4.69.1, Playwright 1.65.3 (Chromium 159.0.8154.6, Firefox 159.0), WebKit 26.5 (Playwright 1.62.1 image), DejaVu Sans Mono 2.37, @vscode/vsce 4.1.1, readme_renderer 46.0, GitHub.com and crates.io on 2026-12-04, image links on 2026-12-05"
  tags: "readme, banner, svg, animation, accessibility, github"
---

# README banner authoring

A banner is the first thing a visitor sees, and an animated terminal banner can show the project working before they read a word.
Drawing one is the easy part; the scripts do it.
The judgment is what to show, what each place the README appears can render, and motion that does not get in a reader's way.

## Requirements

- Permission to add files to the repository and to change the README's first lines: ask first if the task did not say so.
  When nobody can answer, write the banner's files and leave the README as it is.
- `uv` (or Python with fontTools) for `scripts/banner.py`, and Playwright with Chromium and Firefox for `scripts/verify.py`.
  Run both with `uv run --no-project`, so uv does not install or lock the project you are working in.
- A monospace TrueType font: DejaVu Sans Mono by default, found in `FONT_DIR` or `/usr/share/fonts/truetype/dejavu`; on macOS, install it or name another font in the spec.
- A way to run the project's command for real, to capture the demo output.

## Workflow

1. **Decide whether the banner should move.**
   Motion earns its place when it shows a sequence: a command typed, then its output.
   A name, a logo and a tagline are a static banner; set `"motion": false`.

2. **Choose the proof.**
   Pick the one command whose output makes the pitch: the README's first sentence, shown working.
   Read the README's opening and the project's docs to find it; ask when two commands compete.
   When nobody can answer, take the one the README shows first, and say so.

3. **Capture real output** on a fixture project in the repository, not on the maintainer's machine, with color off and a fixed width (`NO_COLOR=1 COLUMNS=80`).
   Prefer a command that needs no network and gives the same output every run: an offline or dry-run flag, a local fixture.
   Run it several times: a tool that works in parallel may print in a different order each run, and the drift check would then fail at random.
   Keep fixture files from looking like the project's own (a nested `Cargo.toml` or `package.json`): packaging and build tools may pick them up.
   Some tools print differently when stdout or stdin is not a terminal; compare with what a user sees, and use the tool's own formatting flags rather than fake a terminal.
   Abridge it, never invent it: drop lines, but keep every shown line exactly as printed.
   Commit the abridged transcript next to the banner.

4. **List where the README is shown**: GitHub, release archives, package registries, marketplaces.
   Each has its own rules for SVG and for relative paths: read [references/rendering.md](references/rendering.md).

5. **Copy the generator into the repository**, next to the spec and the transcript (for example `docs/assets/banner/`), so a maintainer can regenerate the banner without this skill.
   The repository's formatter may restyle it; that is fine.
   Write the spec (start from [assets/spec.example.json](assets/spec.example.json)) and run:

   ```bash
   uv run --no-project --with fonttools python docs/assets/banner/banner.py docs/assets/banner/banner.json docs/assets/banner.svg
   ```

   The script fails on a missing glyph, a line that does not fit, or a transcript too long to finish in time; fix the input, not the script's limits.
   Its header has the time budget: one command of any length that fits types in at most 1.5 s, so a second command must be short.

6. **Verify** in real browsers, through an `<img>`, as the README shows it:

   ```bash
   uv run --no-project --with playwright --with pillow python <skill>/scripts/verify.py docs/assets/banner.svg
   ```

   Then look at the screenshots it writes, and at the README on a phone-width viewport: [references/verification.md](references/verification.md).
   The verifier is a tool for you, not for the repository: do not copy it there.

7. **Embed it** with alt text that says what the demo shows, and keep the proof readable as text in the README too: [references/accessibility.md](references/accessibility.md).
   Decide where a click on the banner goes.
   A plain image is not "no link" on GitHub: a click opens the image file.
   When the project has a website or a documentation site, ask whether the banner should link to it, and use an absolute URL: [references/rendering.md](references/rendering.md#where-a-click-goes).
   When nobody can answer, add no link and name the question in what you report.
   A linked banner needs alt text that also names the target.

8. **Guard against drift**: add a check to the project's CI that
   - runs each command of the transcript on the fixture, with the same environment as the capture, and fails when a shown line is no longer in its output, in order;
   - fails when the SVG's `transcript sha256` comment does not match the transcript, so a changed transcript cannot ship with an old SVG.

   Write it in the project's own test framework or task runner.
   Where the fixture is not packaged (a source distribution), the check skips rather than fails.

9. **Report** the banner, the spec and transcript files, the targets that cannot show the SVG and what they show instead, the verify results, and the drift check.

## Rules

- **The finished frame is the default.**
  Motion runs only under `prefers-reduced-motion: no-preference`, and all of it stops within 5 seconds (WCAG 2.2.2): no infinite loops, not even a cursor.
  A renderer that does not animate, a screenshot, and a reader who asked for less motion all see the complete banner.
- **No script, no external reference, no web font.**
  Outline the text to paths so it looks the same for every reader.
  `<foreignObject>` and system font stacks render differently per machine; avoid them.
- **Real output only.**
  The transcript is abridged output of the current version, checked in CI.
- **Readable or not essential.**
  At phone width the terminal text is small; anything a reader must read is also in the README as text.
- **Record the font and its license** in the generator's header when you change the font; check coverage for every script the text uses (the generator fails on a missing glyph instead of drawing a gap).
- **Never hand-edit the SVG.**
  Change the spec or the transcript and regenerate, so the next maintainer can too.

## References

| Topic | File | Read when |
| --- | --- | --- |
| How GitHub and registries deliver and render the SVG | [references/rendering.md](references/rendering.md) | Choosing SVG or PNG, the embed path, the link target, the theme, the size |
| Checking it in browsers | [references/verification.md](references/verification.md) | After generating, and before you report |
| Alt text, legibility and motion for readers | [references/accessibility.md](references/accessibility.md) | Writing the embed line and the README text around it |
| The generator and the verifier | [scripts/banner.py](scripts/banner.py), [scripts/verify.py](scripts/verify.py) | Their headers document the spec and the checks |
