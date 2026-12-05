# Rendering: where the banner is shown, and what each place allows

## Contents

- [GitHub](#github)
- [What an SVG image may contain](#what-an-svg-image-may-contain)
- [Package registries and marketplaces](#package-registries-and-marketplaces)
- [Where a click goes](#where-a-click-goes)
- [Theme](#theme)
- [Size](#size)

## GitHub

How a README image is delivered decides what it may do.
Check it on the repository itself instead of assuming:

```bash
curl -sL https://github.com/<owner>/<repo> | grep -o '<img[^>]*banner[^>]*>'
curl -sIL https://github.com/<owner>/<repo>/raw/<branch>/<path>.svg | grep -iE '^(HTTP|content-type|content-security-policy|location)'
```

Observed on 2026-12-04 for a repository-relative path (`![...](docs/assets/banner.svg)`):

| Step | What happens |
| --- | --- |
| The README page | `<img src="/<owner>/<repo>/raw/main/docs/assets/banner.svg">`: no Camo |
| `github.com/.../raw/...` | `302` to `raw.githubusercontent.com` |
| `raw.githubusercontent.com` | `content-type: image/svg+xml`, `content-security-policy: default-src 'none'; style-src 'unsafe-inline'; sandbox` |

So an inline `<style>` with CSS `@keyframes` runs, and anything that loads another resource is blocked.

An absolute URL to another host goes through Camo, GitHub's image proxy.
Take the proxied URL from the rendered page, then read its headers:

```bash
u=$(curl -sL https://github.com/<owner>/<repo> | grep -o 'https://camo.githubusercontent.com/[^"\\]*' | head -1)
curl -sI "$u" | grep -iE '^(HTTP|content-type|content-security-policy|cache-control)'
```

Observed on 2026-12-04 for an animated SVG from another host: `content-type: image/svg+xml`, `content-security-policy: default-src 'none'; img-src data:; style-src 'unsafe-inline'`, and the origin's `cache-control` passed through.
Inline CSS animation runs on this path too.

A banner that changes keeps its URL, so a reader can see an old copy for a while: `raw.githubusercontent.com` sent `cache-control: max-age=300`, and Camo keeps what the origin asks for.
Check these headers before anything else when GitHub shows an old banner.

## What an SVG image may contain

A browser renders an SVG loaded as an `<img>` in a restricted mode: no script, no external resources.

| Works | Does not, or not everywhere |
| --- | --- |
| Paths, gradients, patterns, clip paths, filters such as `feGaussianBlur` | `<script>`, event handlers |
| An inline `<style>`, CSS `@keyframes`, `@media (prefers-reduced-motion: ...)` | Web fonts, `@import`, external images or stylesheets |
| Text outlined to `<path>` | `<text>` with a font the reader may lack; system font stacks differ per machine |
| | `<foreignObject>` (allowed by SVG 2 but inconsistent across renderers) |

`banner.py` outlines every character with fontTools, so the file needs no font at all.

## Package registries and marketplaces

The README is often shown again where the package is published, with other rules.
Check each target the project publishes to; what was observed on 2026-12-04:

| Target | Relative image path | SVG | How it was checked |
| --- | --- | --- | --- |
| PyPI | Kept as written, so it resolves against `pypi.org/project/<name>/` and breaks: use an absolute HTTPS URL | Shown | `readme_renderer[md]` 46.0, PyPI's renderer; the live page sits behind a bot challenge |
| crates.io | Rewritten to `https://github.com/<owner>/<repo>/raw/HEAD/<path>` from the `repository` field | Shown | The rendered readme of `xh` 0.26.3 and `bat` 0.27.0 from the crates.io API |
| VS Code Marketplace | Rewritten to the repository's `raw/HEAD` URL | Refused at packaging: `SVGs are restricted in README.md; please use other file image formats, such as PNG` | `@vscode/vsce` 4.1.1, absolute and relative paths |
| npm | Not checked | Not checked | See [About package README files](https://docs.npmjs.com/about-package-readme-files/) and check a published page |
| Release archives | Resolves only if the archive contains the banner at that path | Shown by a local viewer | The project's release config |

An absolute URL to the default branch shows the newest banner on every old release's page too; a URL pinned to a tag keeps each release's banner, but needs updating each release.
Where SVG is refused, use an absolute URL to a PNG of the finished frame (a screenshot from `verify.py` at full width), or leave the banner out of that README.
When a registry's page is behind a bot challenge, render the README with that registry's own renderer instead (for PyPI, `readme_renderer[md]`; plain `readme_renderer` does not render Markdown).

## Where a click goes

A banner is the largest thing to click at the top of the page, so decide what the click does.
Observed on 2026-12-05:

| Target | Plain image `![alt](path)` | Linked image `[![alt](path)](url)` | How it was checked |
| --- | --- | --- | --- |
| GitHub | Wrapped in a link to the file's page, `/<owner>/<repo>/blob/<branch>/<path>`, in a new tab | Links to `url` | The README pages of `sharkdp/fd` and `igorlino/justz` |
| PyPI | No link | Links to `url`; a relative `url` is kept as written and breaks | `readme_renderer[md]` 46.0 |
| crates.io | No link | Links to `url` | The rendered readme of `bat` 0.27.0 and `xh` 0.26.3 from the crates.io API |
| VS Code Marketplace, npm | Not checked | Not checked | |

So on GitHub the default click leaves the README for a page that shows only the image.
Check it on the repository:

```bash
curl -sL https://github.com/<owner>/<repo> | grep -o '<a[^>]*><img[^>]*banner[^>]*>'
```

- **A website or a documentation site exists:** ask whether the banner should link to it.
  It is the usual choice, and it is the maintainer's: the link sends visitors away from the repository.
- **None exists:** leave the image plain.
  Do not link it to the repository itself; on GitHub that is a link to the page the reader is on.
- **Write the target as an absolute HTTPS URL**, so that it works wherever the README is shown.
- **Keep the line on its own.**
  A check in the repository that looks for an image-only line (a word budget, a link check, the drift check) may match the plain form only.
  Search the tests for the banner's path after you change the line, and run them.

A linked banner changes what the alt text must say: see [accessibility.md](accessibility.md#alt-text).

## Theme

`banner.py` draws an opaque card with its own background, so it reads the same on light and dark pages.
That is one strategy; the other is two files and a `<picture>`:

```html
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/banner-dark.svg">
  <img alt="..." src="docs/assets/banner-light.svg">
</picture>
```

GitHub lets a user pick a theme that differs from the system one; check the banner with both GitHub themes, not only with the system setting.
Keep the `srcset` URL on one line: a formatter that wraps it can make the source fail.

## Size

Measure the file, and the bytes sent (`curl -sI` shows `content-length`; compression varies).
Most of an outlined banner is glyph paths; fewer characters is the main lever.
The justz banner, 1280×400 with about 400 characters, is 85 KiB.
