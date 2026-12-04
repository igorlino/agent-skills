# Verification

## Contents

- [The verifier](#the-verifier)
- [Pitfalls of browser testing](#pitfalls-of-browser-testing)
- [Look at it](#look-at-it)

## The verifier

`scripts/verify.py` loads the SVG through an `<img>`, as a README does, in Chromium and Firefox, and checks the motion contract:

| Check | Passes when |
| --- | --- |
| css | No animation is `infinite`, and every animation is declared inside `@media (prefers-reduced-motion: no-preference)` |
| loads | The browser decodes the SVG as an image |
| static | With the browser's own reduced-motion setting, frames at 0.3 s and 2 s are the finished frame |
| stops | With motion allowed, five frames from 4.95 s to 1.6 s later are identical |
| animates | With motion allowed, an early frame differs (a warning only: a static banner passes) |

Frames must match to within 10 pixels: a blinking cursor alone is about 100.
It was checked against a banner with an infinite cursor blink and a sheen resting on the title, which failed every check but `loads` and `animates`; against a missing and a malformed file, which failed `loads`; and against a static banner, which passed with the warning.

Install the browsers with the same Playwright the verifier runs: `uv run --no-project --with playwright python -m playwright install chromium firefox`.

WebKit needs system libraries; on Linux without them, the Playwright Docker image (`mcr.microsoft.com/playwright`) runs it.
With WebKit 26.5 there, a finished banner stopped by 5 seconds and a looping one did not.
WebKit has no browser-level reduced-motion switch in Playwright, so its handling of the `reduce` rule is untested: check Safari on a Mac with the system setting when the audience uses it.

## Pitfalls of browser testing

Each was reproduced with Playwright 1.65.3, Chromium 159 and Firefox 159.

- **Page emulation does not reach an image.**
  `new_page(reduced_motion="reduce")` sets the media query for the page, but an SVG inside an `<img>` still animates, in Chromium, Firefox and WebKit.
  Loaded directly, the same SVG obeys it.
  Playwright also emulates `no-preference` on the page by default, so a browser-level setting shows only inside the image.
  Use the browser-level setting instead: Chromium's `--force-prefers-reduced-motion` flag, Firefox's `ui.prefersReducedMotion` pref.
  That is what `verify.py` does.
- **A hidden-until-its-turn line is empty in an early frame.**
  With `animation-fill-mode: backwards`, each line is transparent until its delay; a renderer that animates and captures at once shows an empty terminal.
  That is why the motion runs only under `no-preference`, and why `verify.py` compares a late frame, not the first.
- **A broken image passes a comparison.**
  A missing or malformed SVG gives identical blank frames; `verify.py` checks that the image decoded before it compares.
- **A resting decoration shows in the static frame.**
  A sheen or highlight that only looks right mid-animation sits on the title when motion is off.
  Give each animated element a resting style outside the media query (the generator parks the sheen off the title).

## Look at it

The checks do not judge taste or legibility.
Open the screenshots in the folder `verify.py` prints, and look at:

- the finished frame at full width: alignment, nothing clipped, the transcript readable;
- the README itself at 360 px and at 900 px wide: open the repository page in Playwright with `viewport={"width": 360, "height": 800}` and take a screenshot;
- GitHub's light and dark themes, when the banner is not an opaque card.

After the push, open the README on GitHub once and watch the banner play.
