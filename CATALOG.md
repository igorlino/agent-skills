# Catalog

Every skill in this repository: what it is for, the gap it fills, and what it leaves out.
A skill is listed here only when it teaches something an agent cannot get from the tool's `--help` and docs on its own.

| Skill | Kind | For |
| --- | --- | --- |
| [rumdl](skills/rumdl/SKILL.md) | Tool | Adopting, tuning and reviewing the rumdl Markdown linter in a repository |
| [readme-banner-authoring](skills/readme-banner-authoring/SKILL.md) | Practice | An SVG banner for a README with a terminal demo: what to show, where it renders, motion and alt text |

## Skills in other repositories

Skills that ship with a tool live in that tool's repository, so they are versioned with it.
Each repository describes its own skills; this table only points to them.

| Skill | For | Install |
| --- | --- | --- |
| [justz-cli](https://github.com/igorlino/justz/tree/main/skills/justz-cli) | Running and troubleshooting the `justz` CLI on top of `just` | `npx skills add igorlino/justz --skill justz-cli` |
| [justfile-authoring](https://github.com/igorlino/justz/tree/main/skills/justfile-authoring) | Authoring discoverable, documented justfiles | `npx skills add igorlino/justz --skill justfile-authoring` |

## rumdl

**Install:** `npx skills add igorlino/agent-skills --skill rumdl`

**Use it when** an agent adds Markdown linting to a project, writes or reviews a `.rumdl.toml`, or reviews what `rumdl fmt` changed.

**What it teaches:**

- How to choose a policy: the flavor by renderer, the opt-in rules with a condition for each, the line-length strategy and its trade-offs, and the file scope.
- Where an exception goes: the config, per-file settings or an inline comment.
- How to measure candidate configs on a scratch copy before touching the working tree.
- A fix order that keeps the history reviewable: hand fixes, then a formatting-only commit, a word-level diff to prove no words changed, and `.git-blame-ignore-revs`.
- Auto-fixes that change meaning, each reproduced on a named rumdl version.
- How to keep a repository's own checks working, such as line budgets and string searches in docs.
- Why a local run can differ from CI: user-level config, markdownlint fallback and wrapper flags.
- How to extend an existing narrow config without losing its link checks, and how to treat files that must stay byte-identical.

**The gap it fills.**
A survey of public rumdl skills on GitHub on 2026-11-21 found six.
They teach the CLI well: installation, `check` and `fmt`, inline suppression and CI.
None of them covers the decisions:

| Topic | Covered by the surveyed skills |
| --- | --- |
| Install, commands, `check` against `fmt` | Most of them |
| CI with the official action | Some of them |
| Why rumdl keeps rules opt-in, and when to enable each | None |
| Choosing a flavor per renderer | Mentioned, not taught |
| Sentence-per-line reflow and its effect on line budgets | None |
| Auto-fixes that change meaning | None |
| A fix order and a review method for the formatting pass | None |

Some also copy facts from rumdl's docs, such as the number of rules or flavors, and those go stale with each release.
This skill sends the agent to the installed binary (`rumdl explain`, `rumdl config --defaults`) and to rumdl's own docs for facts, and keeps only judgment in the skill.

**What it leaves out:** a reference of every rule and option, which rumdl's docs and `rumdl explain` already provide.
Editor and LSP setup.
Writing the prose itself.

**Tested with:** rumdl 0.3.5, and in a fresh agent session that extended a links-only rumdl setup to style linting on a repository it had not seen (scenario 5 in [evals/rumdl.md](evals/rumdl.md)).

## readme-banner-authoring

**Install:** `npx skills add igorlino/agent-skills --skill readme-banner-authoring`

**Use it when** an agent adds, redesigns or reviews the banner at the top of a README, above all one with a terminal or code demo.

**What it teaches:**

- How to choose the one command whose output proves the pitch, and why the demo must be real output, abridged and checked for drift in CI.
- How GitHub delivers a repository-relative SVG (no Camo; `raw.githubusercontent.com` with a CSP that allows inline styles), and what an SVG image may contain.
- Where else the README is shown, and what each place refuses: PyPI's relative paths, the VS Code Marketplace's SVGs, release archives.
- A motion contract: the finished frame by default, motion only under `prefers-reduced-motion: no-preference`, and nothing moving after 5 seconds (WCAG 2.2.2).
- Alt text that says what the demo shows, and what is legible at phone width.
- Browser-testing pitfalls, each reproduced: page emulation of reduced motion does not reach an `<img>`, and an early frame of a typing animation is empty.

It ships a generator (`banner.py`: outlined text, a spec file, failures on a missing glyph or an overlong transcript) and a verifier (`verify.py`: the motion contract checked in Chromium and Firefox through an `<img>`).

**The gap it fills.**
A survey of skills.sh on 2026-12-04 found five banner skills.
Three make social or ad banners, or generate raster art with an image model.
`oil-oil/beautify-github-readme` covers README heroes broadly, but delivers motion as GIF on the premise that GitHub does not play animation inside an SVG, which does not hold for CSS animation in a repository-relative SVG.

| Topic | Covered by the surveyed skills |
| --- | --- |
| Layout, palette, typography of a hero | Yes |
| CSS animation in an SVG on GitHub | No: GIF instead |
| Text outlined to paths, so every reader sees the same letters | No: system font stacks |
| Reduced motion, and stopping all motion within 5 seconds | None |
| A demo transcript checked against real output in CI | None |
| Registries and marketplaces that refuse the SVG | None |

**What it leaves out:** redesigning the rest of the README, logos, social preview images, badges, and AI-generated artwork.

**Tested with:** fontTools 4.69.1, Playwright 1.65.3 with Chromium 159 and Firefox 159, WebKit 26.5, `@vscode/vsce` 4.1.1 and `readme_renderer` 46.0, on the banner of [justz](https://github.com/igorlino/justz).
In fresh agent sessions on `ducaale/xh` and `simonw/sqlite-utils` (scenarios 1 and 2 in [evals/readme-banner-authoring.md](evals/readme-banner-authoring.md)), both passed; the baseline with `beautify-github-readme` alone made a GIF that loops forever, with no drift check.
After the fixes, a second fresh session on `sharkdp/fd` passed scenario 1, and its drift check failed on an edited line, a stale SVG and swapped lines.
