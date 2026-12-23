import 'just/preamble.just'

_default:
    @justz help

[doc('Full command reference, or the focused docs of one group or command (help [group] [term]); -b browses, -j emits JSON')]
[group('core')]
[no-exit-message]
help *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    # No words: the full reference. Otherwise zoom, with -b, -j and -w.
    if [[ $# -eq 0 ]]; then exec justz help --expanded; fi
    exec justz help "$@"

[doc('Check the documentation against the justfile and the registry order')]
[group('core')]
check:
    @justz check
    @justz fmt --check

[doc('Lint the Markdown files with rumdl and the rules in .rumdl.toml')]
[group('core')]
md-lint:
    @command -v rumdl >/dev/null || { echo "rumdl not found: install it, see https://github.com/rvben/rumdl#installation" >&2; exit 1; }
    rumdl check .

[doc('Apply the rumdl fixes to the Markdown files (rewrites them)')]
[group('core')]
md-fix:
    @command -v rumdl >/dev/null || { echo "rumdl not found: install it, see https://github.com/rvben/rumdl#installation" >&2; exit 1; }
    rumdl fmt .

[doc('Check every skill: frontmatter parsed as YAML, SKILL.md size, links leaving the skill, personal setup, catalog')]
[group('core')]
skills-check:
    bash scripts/check/skills.sh
    @command -v uv >/dev/null || { echo "uv not found: install it, see https://docs.astral.sh/uv/getting-started/installation/" >&2; exit 1; }
    uv run --quiet --script scripts/check/frontmatter.py

[doc('Check that each skill version has a CHANGELOG.md entry, and that a changed skill has a new version')]
[group('core')]
release-check:
    bash scripts/check/release.sh

[doc('ShellCheck and compile the scripts, and run the tests that ship inside skills')]
[group('core')]
scripts-check:
    bash scripts/check/scripts.sh

[doc('Generate the README banner from docs/assets/banner/ (rewrites docs/assets/banner.svg)')]
[group('core')]
banner:
    @command -v uv >/dev/null || { echo "uv not found: install it, see https://docs.astral.sh/uv/getting-started/installation/" >&2; exit 1; }
    uv run --quiet --no-project --with fonttools==4.69.1 python skills/readme-banner-authoring/scripts/banner.py docs/assets/banner/banner.json docs/assets/banner.svg

[doc('Check that the README banner matches its transcript; --run also runs the command it shows')]
[group('core')]
banner-check *ARGS:
    @bash scripts/check/banner.sh "$@"

[doc('Install every plugin of the marketplace with a pinned Claude Code, and check the skills each one loads')]
[group('core')]
marketplace-check:
    bash scripts/check/marketplace.sh

[doc('Compare two rumdl releases on the claims of the rumdl skill: just rumdl-compare 0.3.5 0.4.3')]
[group('core')]
rumdl-compare old new:
    bash scripts/rumdl-compare.sh "$1" "$2"

[doc('Run the probe of the sandbox-assistant skill inside bubblewrap and a container, and fail when one leaks')]
[group('core')]
sandbox-check *ARGS:
    @bash scripts/check/sandbox.sh "$@"

[doc('Dry run of Renovate: validate renovate.json, and show what it finds and would propose for each marked tool version')]
[group('core')]
renovate-check:
    bash scripts/renovate-check.sh

[doc('Check that every pinned tool version can be read, and that two pins of one tool agree')]
[group('core')]
pins-check:
    python3 skills/upstream-release-assistant/scripts/pins.py check

[doc('Print the release report for the pins that differ between two commits: just release-report origin/main HEAD')]
[group('core')]
release-report base head:
    #!/usr/bin/env bash
    set -euo pipefail
    work="$(mktemp -d "${TMPDIR:-/tmp}/release-report.XXXXXX")"
    # A broken claim is a result to report, so go on after it.
    python3 skills/upstream-release-assistant/scripts/release_report.py compare "$1" "$2" "$work" >&2 || true
    python3 skills/upstream-release-assistant/scripts/release_report.py report "$1" "$2" "$work"

[doc('Everything CI runs: justfile docs, Markdown lint, skill, release, pin, script and banner checks')]
[group('core')]
ci: check md-lint skills-check release-check pins-check scripts-check banner-check
