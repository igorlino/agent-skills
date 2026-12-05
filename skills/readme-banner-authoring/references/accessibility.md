# Accessibility: alt text, legibility, motion

## Contents

- [Alt text](#alt-text)
- [Legibility](#legibility)
- [Motion](#motion)

## Alt text

The banner is an image of text, so a screen reader hears only its alt text.
Say what the demo shows, not that it is a banner:

| Weak | Better |
| --- | --- |
| `![justz](docs/assets/banner.svg)` | `![justz banner. A terminal runs justz help deploy, which shows the deploy command's description, its tags, an example and its option. Then justz check reports no problems.](docs/assets/banner.svg)` |

When the banner is a link, the alt text is also the name of that link: a screen reader says "link", then the alt text.
A description of the demo alone does not say where the link goes, so end it with the target:

```markdown
[![justz banner. A terminal runs justz help deploy ... Then justz check reports no problems. Links to the justz website.](docs/assets/banner.svg)](https://example.com/justz/)
```

Keep a text link to the same target in the README's first lines as well; a reader should not need the image to find it.
The last sentence is for the README only; leave it out of the spec's `label`.

Put the same sentence in the spec's `label`, which becomes the SVG's `aria-label` for a reader who opens the file directly.
A repository that budgets README words may count alt text; exclude an image-only line from the count rather than shorten the alt text to fit, and let that rule match a linked image too.

## Legibility

The terminal text is 13.5 units in a 1280-unit-wide image: about 9.5 px when GitHub shows it 900 px wide, and under 4 px on a 360 px phone.
`banner.py` prints both numbers.
On a phone the terminal is a picture of a terminal, not something to read, so:

- keep the command and its result in the README as text too: the quickstart usually already has it;
- prefer fewer, shorter lines over a dense transcript;
- keep contrast high: dim text on the panel is the first thing to disappear.

## Motion

WCAG 2.2.2 (Pause, Stop, Hide) asks that motion which starts on its own, lasts more than 5 seconds and sits next to other content can be paused; an image in a README offers no pause control, so the motion stops within 5 seconds.
`prefers-reduced-motion: reduce` gets no motion at all.
Count every moving part, not only the typing: a blinking cursor, a glow or a sheen that loops forever breaks the rule as surely as the typing does.
