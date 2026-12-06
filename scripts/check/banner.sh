#!/usr/bin/env bash
# Check the README banner against its transcript (docs/assets/banner/transcript.txt).
# Always: the SVG was generated from the transcript as it is now (its sha256 comment),
# and the spec's label is the SVG's aria-label and the README's alt text.
# With --run: generating the banner again gives the committed SVG, and the transcript
# is still what the command prints. The transcript shows
# `npx skills add igorlino/agent-skills --list`; the check runs the same skills CLI
# version as the capture on this checkout, so it tests the skills of the working tree.
# Every shown output line must be a line of the output, in the same order.
# Usage: scripts/check/banner.sh [--run]
# Exit codes: 0 the banner matches, 1 it does not, or a needed tool is missing.
set -euo pipefail

SKILLS_CLI_VERSION="1.10.1" # the version the transcript was captured with

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
svg="docs/assets/banner.svg"
transcript="docs/assets/banner/transcript.txt"
spec="docs/assets/banner/banner.json"
run=0
case "${1:-}" in
    "") ;;
    --run) run=1 ;;
    *) echo "usage: scripts/check/banner.sh [--run]" >&2; exit 1 ;;
esac

for f in "$svg" "$transcript" "$spec"; do
    [[ -f "$f" ]] || { echo "error: $f is missing" >&2; exit 1; }
done

if command -v sha256sum >/dev/null; then
    actual="$(sha256sum "$transcript")"
elif command -v shasum >/dev/null; then
    actual="$(shasum -a 256 "$transcript")"
else
    echo "error: neither sha256sum nor shasum found" >&2
    exit 1
fi
actual="${actual%% *}"
recorded="$(sed -n 's/^<!-- transcript sha256:\([0-9a-f]*\) -->$/\1/p' "$svg")"
if [[ -z "$recorded" ]]; then
    echo "error: $svg has no transcript sha256 comment: generate it with just banner" >&2
    exit 1
fi
if [[ "$recorded" != "$actual" ]]; then
    echo "error: $svg was generated from another transcript: run just banner" >&2
    exit 1
fi
echo "banner: the SVG matches the transcript"

# One sentence in three places: the spec's label, the SVG's aria-label and the README's alt text.
command -v python3 >/dev/null || { echo "error: python3 not found" >&2; exit 1; }
label="$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["label"])' "$spec")"
[[ -n "$label" ]] || { echo "error: $spec has no label" >&2; exit 1; }
# The generator escapes these four characters in the attribute.
case "$label" in *[\&\<\>\"]*)
    echo "error: the label in $spec has one of & < > \": this check compares it as plain text" >&2
    exit 1 ;;
esac
grep -qF -- "aria-label=\"$label\"" "$svg" ||
    { echo "error: the label in $spec is not the aria-label of $svg: run just banner" >&2; exit 1; }
grep -qF -- "![$label]($svg)" README.md ||
    { echo "error: README.md has no image line with the label of $spec as alt text for $svg" >&2; exit 1; }
echo "banner: the label is the same in the spec, the SVG and the README"

(( run )) || exit 0

# The spec and the generator can change without the transcript: generate again and compare.
command -v uv >/dev/null || {
    echo "error: uv not found: --run needs it, see https://docs.astral.sh/uv/getting-started/installation/" >&2
    exit 1
}
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
uv run --quiet --no-project --with fonttools==4.69.1 python skills/readme-banner-authoring/scripts/banner.py "$spec" "$tmp/banner.svg" >/dev/null ||
    { echo "error: the generator failed" >&2; exit 1; }
cmp -s "$tmp/banner.svg" "$svg" ||
    { echo "error: $svg is not what the spec and the generator give now: run just banner" >&2; exit 1; }
echo "banner: generating it again gives the committed SVG"

command -v npx >/dev/null || {
    echo "error: npx not found: --run needs Node.js, see https://nodejs.org" >&2
    exit 1
}
# The CLI must fail the check when it fails, so its exit code is read before the compare.
if ! output="$(NO_COLOR=1 COLUMNS=80 DISABLE_TELEMETRY=1 npx --yes "skills@$SKILLS_CLI_VERSION" add "$root" --list 2>&1)"; then
    printf '%s\n' "$output" >&2
    echo "error: the skills CLI failed" >&2
    exit 1
fi
# The CLI moves the cursor with escape sequences even without color; a reader does not see them.
esc="$(printf '\033')"
output="$(printf '%s\n' "$output" | sed -e "s/$esc\[[0-9;?]*[A-Za-z]//g" -e 's/[[:space:]]*$//')"

shown=0
rest="$output"
while IFS= read -r line; do
    case "$line" in "" | "$ "*) continue ;; esac
    shown=$((shown + 1))
    found=0
    while [[ -n "$rest" ]]; do
        first="${rest%%$'\n'*}"
        if [[ "$rest" == *$'\n'* ]]; then rest="${rest#*$'\n'}"; else rest=""; fi
        if [[ "$first" == "$line" ]]; then found=1; break; fi
    done
    if (( ! found )); then
        echo "error: the command no longer prints this line of the transcript, in this order:" >&2
        echo "    $line" >&2
        echo "capture the output again, abridge it into $transcript, and run just banner" >&2
        exit 1
    fi
done < "$transcript"
if (( shown == 0 )); then
    echo "error: $transcript shows no output line" >&2
    exit 1
fi
echo "banner: the command still prints the $shown shown lines (skills CLI $SKILLS_CLI_VERSION)"
