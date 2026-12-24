# rumdl releases and the rumdl skill

What each rumdl release was checked for, what it changed for the [rumdl skill](../skills/rumdl/SKILL.md), and what the skill and this repository did about it.
Read it before you raise the rumdl version this repository pins, and add an entry when you do.

## How to check a release

Renovate opens a pull request for a new release, and the `release-report` workflow comments on it with the flags from the release notes and the output of the comparison in step 2.
Act at once on a release flagged `security`, `breaking` or `broken`; take the others together.

1. **Read the release notes** of every version between the tested one and the new one, on the [releases page](https://github.com/rvben/rumdl/releases).
   Note each new rule, each rule that changes its default, each new option of a rule the skill names, and each fix to an auto-fix the skill warns about.

2. **Run the comparison:**

   ```bash
   just rumdl-compare <old> <new>
   ```

   It downloads both releases, checks them against their SHA256 files, and runs every claim of the skill with both.
   `DIFF` marks a case where the two releases differ; `BROKEN` marks a claim the new release no longer supports.

3. **Read every `DIFF` and every `BROKEN` line.**
   A broken pitfall is good news when rumdl fixed the bug: remove it from `pitfalls.md`.
   A `DIFF` in `rumdl rule` or `rumdl config --defaults` names the new rules and options: for each new rule, find out whether it runs by default (`**Enabled by default**` on its page, or run it on a file that breaks it).

4. **Update the skill**: the changed facts, the opt-in table in `policy.md`, the versions in `ci-and-hooks.md`, and `metadata.tested-with`.
   Add a case to `scripts/rumdl-compare.sh` for each claim you add, so the next release is checked for it.

5. **Run the repository's own Markdown check with the new version**, then raise the pin in `.github/workflows/ci.yml`.

6. **Add an entry below.**

The comparison runs on one system.
It does not cover the language server, the editor extensions, or any flavor but `standard`, `gfm` and the MkDocs detection.

## 0.4.4, from 0.4.3

Checked on 2026-12-24, on Linux x86_64, with the release binaries of 0.4.3 and 0.4.4.
A security release: [GHSA-295v-wm9h-qg3w](https://github.com/rvben/rumdl/security/advisories/GHSA-295v-wm9h-qg3w), rated high, for 0.0.164 to 0.4.3.

`just rumdl-compare 0.4.3 0.4.4`: 60 cases, 2 differ, 0 claims broken.

### What still holds

Every pitfall of the skill is the same on both versions.
The release notes list three fixes to MD063; the two cases the skill warns about, numbered headings and product names, are not among them and still fail.
`rumdl rule` and `rumdl config --defaults` print the same on both: no new rule, no new option.

### What changed

| Change | Since | What the skill does |
| --- | --- | --- |
| The repository that rumdl checks could place the cache outside itself, by a `cache-dir` in its config or by symlinks, and rumdl deleted and overwrote files there | Fixed in 0.4.4 | Asks for 0.4.4 or newer in its requirements, and has a new section in `pitfalls.md` on a repository that is not yours: upgrade, or `--no-cache` and no `rumdl clean` |
| A `cache-dir` of the project that lies outside it gives a config warning and is not used; with `--deny-config-warnings`, `rumdl check` exits 2 | 0.4.4 | Says so in that section and in the upgrade table of `ci-and-hooks.md`, with the way out: `--cache-dir` or `RUMDL_CACHE_DIR` |
| `rumdl explain` no longer prints a category line and a closing sentence | 0.4.4 | Nothing: the skill relies on the rule's name and its page, which are still printed |
| Fixes to auto-fixes the skill does not name: MD054, MD060, MD020, and MD013 with CJK text, parentheticals and shortcodes | 0.4.4 | Nothing |

### Reproduced

With `cache-dir = "../victim"` in a project's `.rumdl.toml`, one `rumdl check .` of 0.4.3 removed the directory `2025-tax` from `../victim` and wrote its cache files there; a directory named `notes` stayed.
The same run of 0.4.4 printed the warning and touched nothing.
The second way of the advisory, symlinks stored in the repository, was not reproduced.

### This repository

The pin in `.github/workflows/ci.yml` is 0.4.4, raised with this entry and not after the three days that `renovate.json` waits: the release is a security fix.
`rumdl check .` of 0.4.4 finds nothing in the 71 files.
`scripts/rumdl-compare.sh` has one new case, for the warning.

### Not done

The symlink path of the advisory, `rumdl clean`, and any system but Linux x86_64.

## 0.4.3, from 0.3.5

Checked on 2026-12-23, on Linux x86_64, with the release binaries of 0.3.5 and 0.4.3.
Ten releases lie between them: 0.3.6 to 0.3.11, and 0.4.0 to 0.4.3.

`just rumdl-compare 0.3.5 0.4.3`: 59 cases, 10 differ, 0 claims broken.

### What still holds

Every pitfall of the skill is the same on both versions: the MD063 damage to numbered headings and product names, the MD038 trailing space, the MD090 and MD076 changes to the rendered page, the exit codes of `fmt` and `check`, the config discovery and the markdownlint fallback.
rumdl fixed none of them.

### What changed

| Change | Since | What the skill does |
| --- | --- | --- |
| MD101, the indentation of a closing code fence, is a new rule that runs by default | 0.4.3 | Names it as the example of a default rule that a release adds, in `pitfalls.md` and in the upgrade steps |
| A `mkdocs.yml` or `zensical.toml` selects the `mkdocs` flavor for the files under `docs/` when the config sets no flavor; `rumdl config` still prints `standard` | 0.4.0 | Tells the agent to write the flavor in the config, in `policy.md`, with a symptom row in `pitfalls.md` |
| An `exclude` pattern that ends in a slash matches directories only; before, it also matched a file of that name | 0.4.3 | Says so in the scope section of `policy.md` |
| New opt-in rules: MD097 (plain table headers), MD098 (a disable comment names its rules), MD099 (literal Unicode), MD100 (unnecessary escapes), MD102 (link boundaries) | 0.3.11 to 0.4.3 | Adds a row with a condition for each to the opt-in table |
| New options: `hard-break-style` (MD009), `cjk-punctuation` (MD034), `html-comments` and `ignore-patterns` (MD057), `empty-cell` (MD060) | 0.3.6 to 0.4.3 | Nothing: the skill points to `rumdl config --defaults` for options |
| `rumdl init` starts the config with a `#:schema` line | 0.4.3 | Nothing |

### Found on the way, the same on both versions

- MD084 with its default options does not report an invisible character that has a visible character on each side, such as a zero-width space inside a word.
  The skill recommended MD084 for agent instructions without saying so.
  It now recommends `strict = true` for those files, and this repository's `.rumdl.toml` sets it.
- MD070 is an opt-in rule that the skill's table did not list.
- MD076 follows the spacing most items of a list have; the skill named one direction only.

### This repository

`rumdl check .` passes with 0.4.3, also with `[MD084] strict = true`, and `rumdl fmt` changes no file.
CI now pins 0.4.3.

### Not done

- macOS and Windows.
- The other flavors, the language server and the pre-commit hooks.
- A fresh-session run of the scenarios in `evals/rumdl.md` with the changed skill.
