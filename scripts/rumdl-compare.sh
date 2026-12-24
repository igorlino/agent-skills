#!/usr/bin/env bash
# Compare two rumdl releases on the claims of the rumdl skill.
#
# It downloads both releases, checks them against their published SHA256
# files, and runs each claim of skills/rumdl/ on a small input with both. Per
# case it prints two words:
#
#   same | DIFF      the two releases print and write the same, or not
#   holds | BROKEN   the newer release still does what the skill says, or not
#
# A case with no claim prints "-" as its second word: it only shows what a
# release changed (the rule list, the defaults, the help).
#
# Usage: scripts/rumdl-compare.sh <old> <new>     for example 0.3.5 0.4.3
# Needs: bash, curl, tar, diff, and sha256sum or shasum. Linux and macOS.
# It deletes nothing: the binaries and every case stay in a new directory
# under ${TMPDIR:-/tmp}, whose path it prints last.
# Exit codes: 0 every claim holds on <new>, 1 a claim is broken, 2 usage or
# setup error.
set -uo pipefail

die() {
    echo "rumdl-compare: $*" >&2
    exit 2
}

[ $# -eq 2 ] || die "usage: scripts/rumdl-compare.sh <old> <new>, for example 0.3.5 0.4.3"
version_re='^[0-9]+\.[0-9]+\.[0-9]+$'
[[ $1 =~ $version_re && $2 =~ $version_re ]] || die "give two versions such as 0.3.5 0.4.3, not '$1' '$2'"
for tool in curl tar diff; do
    command -v "$tool" >/dev/null || die "$tool not found"
done
if command -v sha256sum >/dev/null; then
    sha() { sha256sum "$1" | cut -d' ' -f1; }
elif command -v shasum >/dev/null; then
    sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
else
    die "sha256sum or shasum not found"
fi

case "$(uname -s)-$(uname -m)" in
    Linux-x86_64) target=x86_64-unknown-linux-musl ;;
    Linux-aarch64 | Linux-arm64) target=aarch64-unknown-linux-musl ;;
    Darwin-x86_64) target=x86_64-apple-darwin ;;
    Darwin-arm64) target=aarch64-apple-darwin ;;
    *) die "no rumdl release asset for $(uname -s) $(uname -m)" ;;
esac

root=$(mktemp -d "${TMPDIR:-/tmp}/rumdl-compare.XXXXXX") || die "cannot make a work directory"
# No user-level config may leak into a case.
export XDG_CONFIG_HOME="$root/xdg"
mkdir -p "$XDG_CONFIG_HOME"

# fetch VERSION prints the path of the checked binary.
fetch() {
    local v=$1 dir="$root/bin-$1" asset="rumdl-v$1-$target.tar.gz"
    local url="https://github.com/rvben/rumdl/releases/download/v$v/$asset"
    mkdir -p "$dir"
    curl -fsSL -o "$dir/$asset" "$url" || die "cannot download $url"
    curl -fsSL -o "$dir/$asset.sha256" "$url.sha256" || die "cannot download $url.sha256"
    local want got
    want=$(cut -d' ' -f1 <"$dir/$asset.sha256")
    got=$(sha "$dir/$asset")
    [ -n "$want" ] && [ "$want" = "$got" ] || die "checksum of $asset does not match: got $got, want $want"
    tar -xzf "$dir/$asset" -C "$dir" || die "cannot extract $asset"
    [ -x "$dir/rumdl" ] || die "$asset holds no rumdl binary"
    echo "$dir/rumdl"
}

old_version=$1
new_version=$2
old=$(fetch "$old_version") || exit 2
new=$(fetch "$new_version") || exit 2
echo "old: $("$old" --version)   new: $("$new" --version)   ($target)"
echo

cases=0
differ=0
broken=0

# run_one BINARY DIR CONFIG INPUT ARGS...
# Runs rumdl in DIR, which holds .rumdl.toml (when CONFIG is not empty) and
# doc.md, and prints the output, the exit code and doc.md as rumdl left it.
run_one() {
    local bin=$1 dir=$2 config=$3 input=$4
    shift 4
    mkdir -p "$dir"
    if [ -n "$config" ]; then printf '%s\n' "$config" >"$dir/.rumdl.toml"; fi
    printf '%s' "$input" >"$dir/doc.md"
    if [ -n "${setup:-}" ]; then (cd "$dir" && eval "$setup"); fi
    (
        cd "$dir" || exit 99
        out=$("$bin" "$@" 2>&1)
        code=$?
        # Timings and the case's own path differ on every run.
        printf '%s\n' "$out" | sed -E "s/ ?\\([0-9.]+m?s\\)//; s#$root/[0-9]+/(old|new)#CASE#g"
        echo "exit=$code"
        echo "--- doc.md"
        cat doc.md
    )
}

# probe NAME CLAIM CONFIG INPUT ARGS...
# CLAIM is an extended regular expression that the result of the newer
# release must match, or "" when the case makes no claim. It is matched
# against the whole result as one string, so "\n" in it never matches: write
# one line of the result.
probe() {
    local name=$1 claim=$2 config=$3 input=$4
    shift 4
    cases=$((cases + 1))
    local a b verdict=same state=-
    a=$(run_one "$old" "$root/$cases/old" "$config" "$input" "$@")
    b=$(run_one "$new" "$root/$cases/new" "$config" "$input" "$@")
    if [ "$a" != "$b" ]; then
        verdict=DIFF
        differ=$((differ + 1))
    fi
    if [ -n "$claim" ]; then
        if grep -Eq -- "$claim" <<<"$b"; then
            state=holds
        else
            state=BROKEN
            broken=$((broken + 1))
        fi
    fi
    printf '%-5s %-7s %s\n' "$verdict" "$state" "$name"
    if [ "$verdict" = DIFF ]; then
        diff <(printf '%s\n' "$a") <(printf '%s\n' "$b") | cut -c1-200 | sed 's/^/        /' | head -30
    fi
    if [ "$state" = BROKEN ]; then
        echo "        not matched on $new_version: $claim" | cut -c1-200
        printf '%s\n' "$b" | cut -c1-200 | sed 's/^/        | /' | head -20
    fi
    setup=""
}

setup=""
nc=--no-cache

echo "# pitfalls.md"
probe "MD063 sentence case lowercases the word after a number" '^## 1\. install the tool$' \
    $'[global]\nextend-enable = ["MD063"]\n[MD063]\nstyle = "sentence-case"' \
    $'# Title\n\n## 1. Install the tool\n\n## GitHub Actions setup\n' fmt $nc doc.md
probe "MD063 sentence case lowercases the second word of a name" '^## GitHub actions setup$' \
    $'[global]\nextend-enable = ["MD063"]\n[MD063]\nstyle = "sentence-case"' \
    $'# Title\n\n## 1. Install the tool\n\n## GitHub Actions setup\n' fmt $nc doc.md
probe "MD063 title case, the default, capitalizes a product name" '^# Justz$' \
    $'[global]\nextend-enable = ["MD063"]' $'# justz\n\nText.\n' fmt $nc doc.md
# shellcheck disable=SC2016 # the backticks are Markdown, not a command
probe "MD038 removes a meaningful trailing space in a code span" '^`tool\.clean` is not `tool\.clean`\.$' \
    "" $'# T\n\n`tool.clean ` is not `tool.clean`.\n' fmt $nc doc.md
probe "MD090 deletes a horizontal rule before a heading" 'MD090.*\[fixed\]' \
    $'[global]\nextend-enable = ["MD090"]' $'# T\n\nText.\n\n---\n\n## Next\n\nMore.\n' fmt $nc doc.md
probe "MD076 turns a mostly loose list into a loose one" 'Missing blank line between list items \[fixed\]' \
    "" $'# T\n\n- one\n\n- two\n\n- three\n- four\n' fmt $nc doc.md
probe "MD040 labels a bare fence as text" '^```text$' "" $'# T\n\n```\nplain\n```\n' fmt $nc doc.md
probe "MD014 removes the prompt from commands without output" '^pwd$' \
    "" $'# T\n\n```bash\n$ ls\n$ pwd\n```\n\n```bash\n$ ls\nfile\n```\n' fmt $nc doc.md
probe "MD014 keeps the prompt of a transcript" '^\$ ls$' \
    "" $'# T\n\n```bash\n$ ls\n$ pwd\n```\n\n```bash\n$ ls\nfile\n```\n' fmt $nc doc.md
probe "MD034 wraps a bare URL" '<https://example\.com/page>' \
    "" $'# T\n\nSee https://example.com/page for more.\n' fmt $nc doc.md
probe "MD036 has no fix" "MD036\\] Emphasis used instead of a heading: 'Bold heading'\$" \
    "" $'# T\n\n**Bold heading**\n\nText.\n' check $nc doc.md
probe "MD041 has no fix" 'MD041\][^[]*$' "" $'Intro line.\n\nText.\n' check $nc doc.md
probe "MD024 has no fix" 'MD024\][^[]*$' "" $'# T\n\n## Same\n\nA.\n\n## Same\n\nB.\n' check $nc doc.md
probe "A fixable finding is marked [*]" 'MD040\].*\[\*\]$' "" $'# T\n\n```\nx\n```\n' check $nc doc.md
probe "MD036 appears only after the fix added blank lines" "MD036\\] Emphasis used instead of a heading: 'Fix'" \
    "" $'# T\n\n## Steps\n**Fix**\n- item one\n- item two\n' fmt $nc doc.md
probe "--enable all: MD013 at 80 columns, headings included" 'MD013\] Line length 89 exceeds 80' "" \
    $'# a heading that is long enough to pass eighty columns when all rules are enabled here ok\n\nShort.\n' \
    check $nc --enable all doc.md
probe "--enable all: MD063 in title case" 'MD063\] Heading should use title case' "" \
    $'# a heading that is long enough to pass eighty columns when all rules are enabled here ok\n\nShort.\n' \
    check $nc --enable all doc.md
probe "rumdl fmt exits 0 when a finding remains" '^exit=0$' \
    "" $'# T\n\n## Same\n\nA.\n\n## Same\n\nB.\n' fmt $nc doc.md
probe "rumdl check exits 1" '^exit=1$' "" $'# T\n\n## Same\n\nA.\n\n## Same\n\nB.\n' check $nc doc.md
probe "rumdl check --fix exits 1 when a finding remains" '^exit=1$' \
    "" $'# T\n\n## Same\n\nA.\n\n## Same\n\nB.\n' check $nc --fix doc.md
probe "exclude applies to a file passed by name" 'by exclude patterns; pass --no-exclude' \
    $'[global]\nexclude = ["doc.md"]' $'# T\n\n## Same\n\n## Same\n' check $nc doc.md
probe "--no-exclude lints an excluded file" 'MD024' \
    $'[global]\nexclude = ["doc.md"]' $'# T\n\n## Same\n\n## Same\n' check $nc --no-exclude doc.md
probe "A config typo is a warning only" '^exit=0$' \
    $'[global]\nflavour = "gfm"' $'# T\n\nText.\n' check $nc doc.md
probe "--deny-config-warnings exits 2 on a config typo" '^exit=2$' \
    $'[global]\nflavour = "gfm"' $'# T\n\nText.\n' check $nc --deny-config-warnings doc.md
probe "rumdl config file names the loaded file" '^CASE/\.rumdl\.toml$' \
    $'[global]\nflavor = "gfm"' $'# T\n' config file
setup='printf "{ \"MD024\": false }\n" >.markdownlint.json'
probe "A markdownlint config is read when there is no rumdl config" '^CASE/\.markdownlint\.json$' \
    "" $'# T\n\n## Same\n\n## Same\n' config file
mkdocs_project='printf "site_name: x\n" >mkdocs.yml && mkdir -p docs && cp doc.md docs/a.md'
setup=$mkdocs_project
probe "mkdocs.yml selects the mkdocs flavor for docs/ when the config sets none (0.4.0)" \
    'MD007\] Expected 4 spaces' "" $'# T\n\n- one\n  - two\n' check $nc docs/a.md
setup=$mkdocs_project
probe "mkdocs.yml leaves a file outside docs/ on the standard flavor" 'No issues found' \
    "" $'# T\n\n- one\n  - two\n' check $nc doc.md
setup=$mkdocs_project
probe "rumdl config still prints the standard flavor next to mkdocs.yml" 'flavor = "standard"' \
    "" $'# T\n' config
setup=$mkdocs_project
probe "An explicit flavor wins over mkdocs.yml" 'No issues found' \
    $'[global]\nflavor = "gfm"' $'# T\n\n- one\n  - two\n' check $nc docs/a.md
probe "MD101 runs by default (0.4.3)" 'MD101\]' "" $'# T\n\n  ```text\n  x\n```\n' check $nc doc.md

echo
echo "# policy.md"
probe "enable replaces the default set" 'No issues found' \
    $'[global]\nenable = ["MD051"]' $'# T\n\n## Same\n\n## Same\n' check $nc doc.md
probe "extend-enable keeps the default set" 'MD024' \
    $'[global]\nextend-enable = ["MD060"]' $'# T\n\n## Same\n\n## Same\n' check $nc doc.md
probe "MD013 sentence per line" '^A second one follows, e\.g\. with an abbreviation\.$' \
    $'[MD013]\nline-length = 0\nreflow = true\nreflow-mode = "sentence-per-line"' \
    $'# T\n\nOne sentence here. A second one follows, e.g. with an abbreviation. Done\nand wrapped.\n' fmt $nc doc.md
probe "MD013 does not check tables by default" 'No issues found' $'[MD013]\nline-length = 40' \
    $'# T\n\n| Column | Other |\n| --- | --- |\n| a very long cell that passes forty columns easily | b |\n' check $nc doc.md
probe "MD013 code-blocks = false leaves code blocks alone" 'No issues found' \
    $'[MD013]\nline-length = 40\ncode-blocks = false' \
    $'# T\n\n```text\na very long line of program output that passes forty columns\n```\n' check $nc doc.md
probe "MD060 compact pads each cell with one space" '^\| a \| b \|$' \
    $'[global]\nextend-enable = ["MD060"]\n[MD060]\nstyle = "compact"' \
    $'# T\n\n| Column   | Other |\n|---|---|\n| a |    b |\n' fmt $nc doc.md
probe "MD082 reports a parent heading by default" "MD082\\] Heading 'Parent'" \
    $'[global]\nextend-enable = ["MD082"]' \
    $'# T\n\nIntro.\n\n## Parent\n\n### Child\n\nText.\n\n## Empty\n\n## Next\n\nText.\n' check $nc doc.md
probe "MD082 allow-parent-headings reports only the stub" 'Found 1 issue' \
    $'[global]\nextend-enable = ["MD082"]\n[MD082]\nallow-parent-headings = true' \
    $'# T\n\nIntro.\n\n## Parent\n\n### Child\n\nText.\n\n## Empty\n\n## Next\n\nText.\n' check $nc doc.md
probe "MD080 reports the repeated headings of a changelog" 'MD080\]' $'[global]\nextend-enable = ["MD080"]' \
    $'# T\n\n## 1.0\n\n### Added\n\nA.\n\n## 0.9\n\n### Added\n\nB.\n' check $nc doc.md
probe "MD084 reports an invisible character next to a space" 'MD084\] Invisible character U\+202E' \
    $'[global]\nextend-enable = ["MD084"]' $'# T\n\nText with an override \xe2\x80\xae here.\n' check $nc doc.md
probe "MD084 misses a zero-width space inside a word by default" 'No issues found' \
    $'[global]\nextend-enable = ["MD084"]' $'# T\n\nText with a zero\xe2\x80\x8bwidth space.\n' check $nc doc.md
probe "MD084 strict reports a zero-width space inside a word" 'MD084\] Invisible character U\+200B' \
    $'[global]\nextend-enable = ["MD084"]\n[MD084]\nstrict = true' \
    $'# T\n\nText with a zero\xe2\x80\x8bwidth space.\n' check $nc doc.md
probe "MD087 reports an unused disable comment" 'MD087\]' $'[global]\nextend-enable = ["MD087"]' \
    $'# T\n\n<!-- rumdl-disable-next-line MD013 -->\nShort.\n' check $nc doc.md
probe "MD070 is opt-in" 'MD070\]' $'[global]\nextend-enable = ["MD070"]' \
    $'# T\n\n```markdown\nExample:\n\n```bash\nls\n```\n\nmore\n```\n' check $nc doc.md
probe "MD098 reports a disable comment that names no rule (0.4.0)" 'MD098\]' \
    $'[global]\nextend-enable = ["MD098"]' $'# T\n\n<!-- rumdl-disable -->\nText.\n<!-- rumdl-enable -->\n' check $nc doc.md
probe "MD097 reports formatting in a table header (0.3.11)" 'MD097\]' \
    $'[global]\nextend-enable = ["MD097"]' $'# T\n\n| **A** | B |\n| --- | --- |\n| 1 | 2 |\n' check $nc doc.md
probe "An exclude pattern that ends in a slash matches no file (0.4.3)" 'MD024' \
    $'[global]\nexclude = ["doc.md/"]' $'# T\n\n## Same\n\n## Same\n' check $nc .
setup='mkdir -p gen && printf "# T\n\n## Same\n\n## Same\n" >gen/a.md'
probe "An exclude pattern that ends in a slash matches a directory" '1 by exclude patterns' \
    $'[global]\nexclude = ["gen/"]' $'# T\n' check $nc gen/a.md
probe "A cache-dir of the project that lies outside it is not used (0.4.4)" 'cache-dir. is outside the project' \
    $'[global]\ncache-dir = "../outside"' $'# T\n' check doc.md
probe "rumdl check --statistics counts per rule" '^MD024 +1 ' \
    "" $'# T\n\n## Same\n\n## Same\n' check $nc --statistics doc.md
probe "rumdl import --dry-run prints a config" '^line-length = 100$' "" '{ "MD013": { "line_length": 100 } }' \
    import --dry-run doc.md

echo
echo "# SKILL.md"
probe "Inline disable-file and disable-next-line" 'No issues found' "" \
    $'<!-- rumdl-disable-file MD024 -->\n# T\n\n## Same\n\n## Same\n\n<!-- rumdl-disable-next-line MD040 -->\n```\nx\n```\n' \
    check $nc doc.md
probe "per-file-ignores for MD041" 'No issues found' $'[per-file-ignores]\n"doc.md" = ["MD041"]' \
    $'<!-- a template -->\n\nText.\n' check $nc doc.md
probe "rumdl explain names the rule and its page" 'MD013' "" $'# T\n' explain MD013

echo
echo "# What the release changed (no claim)"
probe "rumdl rule" "" "" $'# T\n' rule
probe "rumdl config --defaults" "" "" $'# T\n' config --defaults
probe "rumdl --help" "" "" $'# T\n' --help
probe "rumdl check --help" "" "" $'# T\n' check --help
probe "rumdl fmt --help" "" "" $'# T\n' fmt --help

echo
echo "$cases cases: $differ differ between $old_version and $new_version, $broken claims broken on $new_version."
echo "Work directory, left in place: $root"
[ "$broken" -eq 0 ]
