#!/usr/bin/env bash
# Tests for scripts/check/banner.sh. They run offline: the check works on a copy of
# the needed files, and `uv` and `npx` are stand-ins on a PATH that holds nothing else
# the check does not need.
# Usage: scripts/check/tests/banner.sh
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
check="$here/../banner.sh"

passed=0
failed=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

LABEL="demo banner. A terminal lists two skills."

# A tree that passes: the check script, a transcript, a spec, an SVG and a README.
make_tree() {
    rm -rf "$tmp/repo"
    mkdir -p "$tmp/repo/scripts/check" "$tmp/repo/docs/assets/banner" "$tmp/repo/skills/readme-banner-authoring/scripts"
    cp "$check" "$tmp/repo/scripts/check/banner.sh"
    printf '$ npx skills add owner/repo --list\n\n◇  Found 2 skills\n│    alpha\n│    beta\n' \
        > "$tmp/repo/docs/assets/banner/transcript.txt"
    printf '{"label": "%s"}\n' "$LABEL" > "$tmp/repo/docs/assets/banner/banner.json"
    write_svg "$tmp/repo/docs/assets/banner.svg"
    printf '# demo\n\n![%s](docs/assets/banner.svg)\n' "$LABEL" > "$tmp/repo/README.md"
    : > "$tmp/repo/skills/readme-banner-authoring/scripts/banner.py"
    # What the stand-in npx prints: the cursor escapes of the real CLI, and more lines than shown.
    printf '\033[?25l│\n\033[1G\033[J◇  Found 2 skills\n◇  Available Skills\n│    alpha\n│      Use when ...\n│    beta   \n└  done\n' \
        > "$tmp/npx-output"
    cp "$tmp/repo/docs/assets/banner.svg" "$tmp/uv-output"
    rm -f "$tmp/npx-fails"
}

write_svg() {
    local sum
    if command -v sha256sum >/dev/null; then sum="$(sha256sum "$tmp/repo/docs/assets/banner/transcript.txt")"
    else sum="$(shasum -a 256 "$tmp/repo/docs/assets/banner/transcript.txt")"; fi
    printf '<!-- transcript sha256:%s -->\n<svg aria-label="%s"></svg>\n' "${sum%% *}" "$LABEL" > "$1"
}

# A PATH with only what the check needs, plus the stand-ins named in $1.
make_path() {
    rm -rf "${tmp:?}/bin"
    mkdir -p "$tmp/bin"
    local tool
    for tool in bash python3 sed grep cmp mktemp rm dirname cat; do
        ln -s "$(command -v "$tool")" "$tmp/bin/$tool"
    done
    if command -v sha256sum >/dev/null; then ln -s "$(command -v sha256sum)" "$tmp/bin/sha256sum"
    else ln -s "$(command -v shasum)" "$tmp/bin/shasum"; fi
    for tool in $1; do
        case "$tool" in
            uv) # writes the prepared file to its last argument, as the generator would
                # shellcheck disable=SC2016  # $a and $out belong to the stand-in script
                printf '#!/bin/sh\nfor a; do out="$a"; done\ncat "%s" > "$out"\n' "$tmp/uv-output" > "$tmp/bin/uv" ;;
            npx)
                printf '#!/bin/sh\n[ -e "%s" ] && { echo "network down"; exit 7; }\ncat "%s"\n' "$tmp/npx-fails" "$tmp/npx-output" > "$tmp/bin/npx" ;;
        esac
        chmod +x "$tmp/bin/$tool"
    done
}

# expect <exit code> <text the output must contain, or ""> <name> [argument of the check]
expect() {
    local want="$1" text="$2" name="$3" rc=0 out
    out="$(PATH="$tmp/bin" bash "$tmp/repo/scripts/check/banner.sh" ${4:+"$4"} 2>&1)" || rc=$?
    if [[ "$rc" == "$want" && "$out" == *"$text"* ]]; then
        passed=$((passed + 1)); printf '  PASS  %s\n' "$name"
    else
        failed=$((failed + 1)); printf '  FAIL  %s\n    exit %s, wanted %s with: %s\n    output: %s\n' "$name" "$rc" "$want" "$text" "$out" >&2
    fi
}

echo "banner check"
make_path "uv npx"

make_tree
expect 0 "the label is the same" "a matching banner passes"
expect 0 "still prints the 3 shown lines" "and passes with --run" --run
expect 1 "usage:" "an unknown argument is an error" --bogus

make_tree; printf '│    gamma\n' >> "$tmp/repo/docs/assets/banner/transcript.txt"
expect 1 "generated from another transcript" "a changed transcript fails"

make_tree; printf '<svg aria-label="%s"></svg>\n' "$LABEL" > "$tmp/repo/docs/assets/banner.svg"
expect 1 "no transcript sha256 comment" "an SVG without the hash comment fails"

make_tree; rm "$tmp/repo/docs/assets/banner/transcript.txt"
expect 1 "transcript.txt is missing" "a missing transcript fails"

make_tree; printf '{"label": "another sentence."}\n' > "$tmp/repo/docs/assets/banner/banner.json"
expect 1 "is not the aria-label" "a label that the SVG does not have fails"

make_tree; printf '# demo\n\n![demo](docs/assets/banner.svg)\n' > "$tmp/repo/README.md"
expect 1 "README.md has no image line" "a README with another alt text fails"

make_tree; printf '{"label": "a & b"}\n' > "$tmp/repo/docs/assets/banner/banner.json"
expect 1 "compares it as plain text" "a label with an escaped character is refused, not passed"

make_tree; printf '{}\n' > "$tmp/repo/docs/assets/banner/banner.json"
expect 1 "" "a spec without a label fails"

make_tree; printf 'stale\n' >> "$tmp/uv-output"
expect 1 "is not what the spec and the generator give now" "--run: a stale SVG fails" --run
expect 0 "the label is the same" "and the offline check does not see it"

make_tree; sed 's/│    beta   /│    gamma/' "$tmp/npx-output" > "$tmp/npx-output.new"; mv "$tmp/npx-output.new" "$tmp/npx-output"
expect 1 "│    beta" "--run: a shown line that is no longer printed fails" --run

make_tree; printf '◇  Found 2 skills\n│    beta\n│    alpha\n' > "$tmp/npx-output"
expect 1 "│    beta" "--run: the shown lines in another order fail" --run

make_tree; : > "$tmp/npx-fails"
expect 1 "the skills CLI failed" "--run: a failing CLI fails the check" --run

make_tree; printf '$ npx skills add owner/repo --list\n\n' > "$tmp/repo/docs/assets/banner/transcript.txt"
write_svg "$tmp/repo/docs/assets/banner.svg"; cp "$tmp/repo/docs/assets/banner.svg" "$tmp/uv-output"
expect 1 "shows no output line" "--run: a transcript with no output line fails" --run

make_tree; make_path "npx"
expect 1 "uv not found" "--run: a missing uv fails" --run
expect 0 "the label is the same" "and the offline check needs neither uv nor npx"
make_path "uv"
expect 1 "npx not found" "--run: a missing npx fails" --run

printf '\n%d passed, %d failed\n' "$passed" "$failed"
[[ "$failed" -eq 0 ]]
