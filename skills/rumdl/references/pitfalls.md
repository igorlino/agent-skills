# rumdl: pitfalls

Auto-fixes that change meaning or the rendered page, and results that surprise.
Each one was reproduced on rumdl 0.3.5, and again on 0.4.3 and 0.4.4.
Re-check on a newer version before you rely on it: a fixed bug is good news, and the advice to read the diff still holds.

## Contents

- [A repository that is not yours](#a-repository-that-is-not-yours)
- [MD063 heading case](#md063-heading-case)
- [MD038 spaces in code spans](#md038-spaces-in-code-spans)
- [MD084 misses a character inside a word](#md084-misses-a-character-inside-a-word)
- [Fixes that change the rendered page](#fixes-that-change-the-rendered-page)
- [Changes that are usually fine](#changes-that-are-usually-fine)
- [Findings without an auto-fix](#findings-without-an-auto-fix)
- [`--enable all` uses default options](#--enable-all-uses-default-options)
- [`rumdl fmt` exits 0](#rumdl-fmt-exits-0)
- [Your run is not CI's run](#your-run-is-not-cis-run)

## A repository that is not yours

Before 0.4.4, the repository that rumdl checks could choose where rumdl keeps its cache, and rumdl deleted and overwrote files there ([GHSA-295v-wm9h-qg3w](https://github.com/rvben/rumdl/security/advisories/GHSA-295v-wm9h-qg3w)).
Reproduced on 0.4.3: with `cache-dir = "../other"` in the project's config, one `rumdl check .` removed a directory named `2025-tax` from `../other`.
The advisory names a second way, symlinks stored in the repository, which needs no config; that one was not reproduced here.

| Installed | Do |
| --- | --- |
| 0.4.4 or newer | Nothing more. A `cache-dir` of the project that lies outside it gives a config warning and is not used |
| Older, and it can be upgraded | Upgrade before you run rumdl on a clone, a fork or a contribution of somebody else |
| Older, and it cannot | Pass `--no-cache` to every `check` and `fmt` there, in hooks and CI too, and do not run `rumdl clean`. `--isolated` is not enough, the advisory says, because the symlinks need no config |

A project that keeps its cache outside itself on purpose now gets that warning, and `rumdl check --deny-config-warnings` then exits 2.
Name the place with `--cache-dir` or `RUMDL_CACHE_DIR`, which rumdl still accepts.

## MD063 heading case

MD063 is opt-in.
Its fix changes words in headings, so review each one.

With `style = "sentence-case"`:

| Before | After |
| --- | --- |
| `## 1. Install the tool` | `## 1. install the tool` |
| `## GitHub Actions setup` | `## GitHub actions setup` |

The first word after a number is lowercased, and the second word of a multi-word name is lowercased.
With the default `style = "title-case"`, a lowercase product name at the start of a heading gets a capital: `# justz` becomes `# Justz`.

`ignore-words` keeps listed words as written, and `preserve-cased-words = true` (the default) keeps words with an inner capital such as `macOS`.
Neither fixes the numbered headings.
If the docs number their headings, leave MD063 off, or fix the headings by hand and use the rule only to report.

## MD038 spaces in code spans

MD038 removes spaces at the edge of a code span.
That is right for a typo, and wrong when the space is the point:

```markdown
`tool.clean ` is not `tool.clean`.
```

becomes `` `tool.clean` is not `tool.clean`. ``, which is false.
Before the formatting pass, reword such sentences so they do not depend on the space: "`tool.clean` with a trailing space".

## MD084 misses a character inside a word

MD084 is opt-in.
By default it reports an invisible character only where it looks suspicious: next to whitespace, at the start or end of a line, or several in a row.
A zero-width space between two letters passes, and so does any other invisible character with a visible one on each side.

| Config | `zero<U+200B>width` | `override <U+202E> here` |
| --- | --- | --- |
| `extend-enable = ["MD084"]` | Not reported | Reported |
| The same, with `[MD084] strict = true` | Reported | Reported |

For files that an agent reads as instructions, set `strict = true`.
Strict mode also reports the variation selector of an emoji, and its fix would change the glyph: when the files use emoji, add `allow = ["U+FE0F"]`.

## Fixes that change the rendered page

These change no words, so the word diff does not show them, but a reader sees the difference.

| Rule | Fix | Check |
| --- | --- | --- |
| MD090 (opt-in) | Deletes a horizontal rule before a heading | List the deleted rules and ask whether they were wanted |
| MD076 | Makes a list's spacing consistent: the spacing most items have wins, so one tight item among loose ones gets a blank line, and a tight list with one stray blank line loses it | Read the rendered list in the diff |

## Changes that are usually fine

These change a token, so they show up in the word diff, but they rarely change meaning.
Read them anyway.

| Rule | Change |
| --- | --- |
| MD040 | An unlabeled code fence gets the language `text` |
| MD014 | A `$` prompt is removed from commands shown without output |
| MD034 | A bare URL is wrapped in `<>` |

MD014 leaves a block alone when the prompt is followed by output, so a transcript keeps its `$`.

## Findings without an auto-fix

`rumdl check` marks fixable findings with `[*]`.
The rest need a decision:

| Rule | Finding | Usual fix |
| --- | --- | --- |
| MD036 | A bold or italic line used as a heading | Make it a real heading, or end it with punctuation (`**Fix:**`) so it reads as a label |
| MD041 | The file does not start with a top-level heading | Add one, or `per-file-ignores` for templates and include-only files |
| MD024 | Duplicate heading text | Rename, or accept in a changelog |

Some appear only after `rumdl fmt` has run: once blank lines are added around a bold line, MD036 sees it.
Read the leftovers after a fix on a scratch copy.

## `--enable all` uses default options

`--enable all` turns on every opt-in rule with its default options, which are rarely the ones you would choose.
Examples on 0.4.4: MD013 at 80 columns including headings, and MD063 in title case.
Expect hundreds of findings that disappear once the policy is chosen.
Use it to see what could fire, never as the config.

## `rumdl fmt` exits 0

`rumdl fmt` applies the fixes and exits 0, even when findings without a fix remain.
`rumdl check` and `rumdl check --fix` exit 1 when any finding remains.
A gate must run `rumdl check`.

## Your run is not CI's run

rumdl finds its config by searching up from each file, and applies a user-level config (`~/.config/rumdl/` and the other locations in rumdl's `docs/configuration/index.md`) when the project has none.
It also reads a markdownlint config when there is no rumdl config.
So a run on your machine can use rules that CI does not see.

| Symptom | Check |
| --- | --- |
| Local and CI disagree | `rumdl config file` in both: the loaded file must be the project's `.rumdl.toml`. Compare `rumdl --version` too |
| A newer rumdl reports a rule the older one does not know | A release can add a rule that runs by default: MD101 (the indentation of a closing code fence) arrived in 0.4.3. Compare the output of `rumdl rule` on both versions |
| Lists under `docs/` are re-indented, or findings appear there, after an upgrade or after `mkdocs.yml` was added | From 0.4.0 a `mkdocs.yml` selects the `mkdocs` flavor when the config sets none, and `rumdl config` does not show it. Set `flavor` in `[global]` |
| A wrapper script gives other results than `rumdl check .` | The wrapper may pass `--no-config`, `--enable` or `--config`, which replace the project config |
| A file you passed by name is skipped | It matches an `exclude` pattern, which applies to named files too; `--no-exclude` turns that off |
| A finding mentions a rule you did not enable | `rumdl config` shows the effective rule set, and where each value came from |
| A typo in `.rumdl.toml` is silently ignored | Run with `--deny-config-warnings`, which makes config warnings exit 2 |
