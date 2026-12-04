# Changelog

Each skill is versioned on its own, by `metadata.version` in its `SKILL.md`; there are no repository tags.
A heading names the skill and that version: `## <skill> v<version> - YYYY-MM-DD`.
`just release-check` fails when a skill's current version has no heading here.

Entries are sorted by date, newest first.

## biometric-1password v4.0.0 - 2026-12-04

### New

- First public release; versions 1 to 3 were private.
  Choosing between `op run`, `op inject` and `op read`, conduct around the approval prompt, empty secrets with exit code 0, the limits of `op run` masking, WSL, service-account fallback, and storing a secret from a shell with no terminal.
  Reproduced on 1Password CLI 2.42.0 (Windows `op.exe` from WSL2).
  `scripts/op-helpers.sh` with its test, `scripts/live-check.sh`, and `references/op.just`.

## readme-banner-authoring v0.1.0 - 2026-12-04

### New

- First release: what a README banner shows, what GitHub, PyPI, crates.io and the VS Code Marketplace render, and a motion contract.
  `scripts/banner.py` draws the banner from a spec; `scripts/verify.py` checks the motion contract in Chromium and Firefox.

## rumdl v1.0.0 - 2026-11-21

### New

- First release: choosing a rumdl policy (flavor, opt-in rules, line length, scope), placing exceptions, measuring configs on a scratch copy, a reviewable fix order, and auto-fixes that change meaning, verified on rumdl 0.3.5.
