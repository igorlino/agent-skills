#!/usr/bin/env bash
# Compare two TOOL releases on what this project relies on.
#
# A template: change the lines marked CHANGE, and write one probe for each claim.
#
# It downloads both releases, checks them against their published SHA256 files, and runs
# each probe with both. Per probe it prints two words:
#
#   same | DIFF      the two releases print and write the same, or not
#   holds | BROKEN   the newer release still does what this project relies on, or not
#
# A probe with no claim prints "-" as its second word: it only shows what a release changed.
#
# Usage: scripts/TOOL-compare.sh <old> <new>
# Needs: bash, curl, tar, diff, and sha256sum or shasum. Linux and macOS.
# It deletes nothing: the binaries and every probe stay in a new directory under
# ${TMPDIR:-/tmp}, whose path it prints last.
# Exit codes: 0 every claim holds on <new>, 1 a claim is broken, 2 usage or setup error.
set -uo pipefail

repo="OWNER/TOOL" # CHANGE: where the releases are
tool="TOOL"       # CHANGE: the name of the binary
tag="v"           # CHANGE: what stands before the version in a tag, "" for none

# CHANGE: the name of the release file for a version, on this machine.
asset() {
    case "$(uname -s)-$(uname -m)" in
        Linux-x86_64) echo "$tool-$1-x86_64-unknown-linux-musl.tar.gz" ;;
        Linux-aarch64 | Linux-arm64) echo "$tool-$1-aarch64-unknown-linux-musl.tar.gz" ;;
        Darwin-x86_64) echo "$tool-$1-x86_64-apple-darwin.tar.gz" ;;
        Darwin-arm64) echo "$tool-$1-aarch64-apple-darwin.tar.gz" ;;
        *) return 1 ;;
    esac
}

die() {
    echo "$tool-compare: $*" >&2
    exit 2
}

[ $# -eq 2 ] || die "usage: scripts/$tool-compare.sh <old> <new>, two versions such as 1.2.0 1.3.0"
version_re='^[0-9]+\.[0-9]+\.[0-9]+$'
[[ $1 =~ $version_re && $2 =~ $version_re ]] || die "give two versions such as 1.2.0 1.3.0, not '$1' '$2'"
for need in curl tar diff; do
    command -v "$need" >/dev/null || die "$need not found"
done
if command -v sha256sum >/dev/null; then
    sha() { sha256sum "$1" | cut -d' ' -f1; }
elif command -v shasum >/dev/null; then
    sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
else
    die "sha256sum or shasum not found"
fi

root=$(mktemp -d "${TMPDIR:-/tmp}/$tool-compare.XXXXXX") || die "cannot make a work directory"
# No config of the person who runs this may leak into a probe.
export XDG_CONFIG_HOME="$root/xdg"
mkdir -p "$XDG_CONFIG_HOME"

# fetch VERSION prints the path of the checked binary.
# CHANGE: how the checksum is published. Here each release file has a <file>.sha256 next to
# it; many projects publish one SHA256SUMS file for all. When there is none, say so in the
# output: do not skip the check in silence.
fetch() {
    local version=$1 dir="$root/bin-$1" name url want got binary
    name=$(asset "$version") || die "no $tool release file for $(uname -s) $(uname -m)"
    url="https://github.com/$repo/releases/download/$tag$version/$name"
    mkdir -p "$dir"
    curl -fsSL -o "$dir/$name" "$url" || die "cannot download $url"
    curl -fsSL -o "$dir/$name.sha256" "$url.sha256" || die "cannot download $url.sha256"
    want=$(cut -d' ' -f1 <"$dir/$name.sha256")
    got=$(sha "$dir/$name")
    [ -n "$want" ] && [ "$want" = "$got" ] || die "checksum of $name does not match: got $got, want $want"
    tar -xzf "$dir/$name" -C "$dir" || die "cannot extract $name"
    binary=$(find "$dir" -type f -name "$tool" | head -1)
    [ -n "$binary" ] || die "$name holds no $tool binary"
    chmod +x "$binary"
    echo "$binary"
}

old_version=$1
new_version=$2
old=$(fetch "$old_version") || exit 2
new=$(fetch "$new_version") || exit 2
echo "old: $("$old" --version)   new: $("$new" --version)"
echo

cases=0
differ=0
broken=0

# run_one BINARY DIR SETUP ARGS... runs SETUP and then the binary in DIR, and prints the
# output, the exit code and every file the run left.
run_one() {
    local binary=$1 dir=$2 setup=$3 out code
    shift 3
    mkdir -p "$dir"
    (
        cd "$dir" || exit 99
        if [ -n "$setup" ]; then eval "$setup"; fi
        out=$("$binary" "$@" 2>&1 </dev/null)
        code=$?
        # CHANGE: hide what differs on every run, such as a time or the path of the probe.
        printf '%s\n' "$out" | sed -E "s#$root/[0-9]+/(old|new)#PROBE#g"
        echo "exit=$code"
        find . -type f | LC_ALL=C sort | while IFS= read -r file; do
            echo "--- $file"
            cat "$file"
        done
    )
}

# probe NAME CLAIM SETUP ARGS...
# CLAIM is an extended regular expression that one line of the newer release's result must
# match, or "" for no claim. SETUP is shell code that writes the input, or "".
probe() {
    local name=$1 claim=$2 setup=$3 a b verdict=same state=-
    shift 3
    cases=$((cases + 1))
    a=$(run_one "$old" "$root/$cases/old" "$setup" "$@")
    b=$(run_one "$new" "$root/$cases/new" "$setup" "$@")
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
}

# CHANGE: one probe for each thing this project relies on. An example of each kind:
#
#   a claim about output:     probe "greets by name" '^hello world$' "" greet world
#   a claim about exit code:  probe "a bad option exits 2" '^exit=2$' "" --no-such-option
#   a claim about a file:     probe "fmt sorts the keys" '^a = 1$' 'printf "b = 2\na = 1\n" >x.toml' fmt x.toml

echo "# What the release changed (no claim)"
probe "--help" "" "" --help

echo
echo "$cases cases: $differ differ between $old_version and $new_version, $broken claims broken on $new_version."
echo "Work directory, left in place: $root"
[ "$broken" -eq 0 ]
