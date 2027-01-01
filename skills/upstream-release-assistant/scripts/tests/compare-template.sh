#!/usr/bin/env bash
# Tests for assets/compare.sh, offline: a stub of curl serves two releases made here.
set -euo pipefail

template="$(cd "$(dirname "$0")/../../assets" && pwd)/compare.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/compare-template.XXXXXX")"
trap 'rm -rf "${work:?}"' EXIT
export TMPDIR="$work"
passed=0
failed=0

check() { # NAME WANTED-CODE CODE OUTPUT PATTERN...
    local name=$1 want=$2 code=$3 out=$4 ok=1 pattern
    shift 4
    [ "$code" -eq "$want" ] || ok=0
    for pattern in "$@"; do
        grep -Eq -- "$pattern" <<<"$out" || ok=0
    done
    if [ "$ok" -eq 1 ]; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
        echo "FAIL $name (exit $code)"
        printf '%s\n' "$out" | sed 's/^/    /'
    fi
}

sum() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }

# Two releases of a tool "demo": 1.1.0 changes a greeting and an exit code.
mkdir -p "$work/release" "$work/bin"
# shellcheck disable=SC2016 # the dollars belong to the script that is made
release() { # VERSION GREETING CODE
    local dir="$work/build-$1"
    mkdir -p "$dir/demo-$1"
    printf '#!/bin/sh\ncase "$1" in\n--version) echo "demo %s" ;;\n--help) echo "usage: demo" ;;\ngreet) echo "%s $2" ;;\nwrite) echo done >out.txt ;;\n*) exit %s ;;\nesac\n' \
        "$1" "$2" "$3" >"$dir/demo-$1/demo"
    tar -czf "$work/release/demo-$1.tar.gz" -C "$dir" "demo-$1"
    echo "$(sum "$work/release/demo-$1.tar.gz")  demo-$1.tar.gz" >"$work/release/demo-$1.tar.gz.sha256"
}
release 1.0.0 hello 2
release 1.1.0 hi 2

cat >"$work/bin/curl" <<'STUB'
#!/bin/sh
# curl -fsSL -o FILE URL
cp "$RELEASES/$(basename "$4")" "$3" 2>/dev/null || exit 22
STUB
chmod +x "$work/bin/curl"
export RELEASES="$work/release" PATH="$work/bin:$PATH"

# shellcheck disable=SC2016 # the dollars belong to the script that is made
fill() { # PROBES: the template for "demo", with these probes
    # Through the environment: the awk of macOS refuses a newline in a value of -v.
    PROBES="$1" awk '
        /^repo=/ { print "repo=o/demo"; next }
        /^tool=/ { print "tool=demo"; next }
        /^asset\(\) \{/ { print "asset() { echo \"$tool-$1.tar.gz\"; }"; skip = 1; next }
        skip { if (/^}/) skip = 0; next }
        { print }
        /^probe "--help"/ { print ENVIRON["PROBES"] }' "$template" >"$work/demo-compare.sh"
}

fill 'probe "a bad option exits 2" "^exit=2$" "" --bad
probe "writes a file" "^--- ./out.txt$" "" write
probe "greets" "" "" greet you'
out=$(bash "$work/demo-compare.sh" 1.0.0 1.1.0 2>&1) && code=0 || code=$?
check "claims hold, a difference is shown" 0 "$code" "$out" '^same +holds +a bad option' '^same +holds +writes' \
    '^DIFF +- +greets' '< hello you' '^4 cases: 1 differ between 1.0.0 and 1.1.0, 0 claims broken'

fill 'probe "greets with hello" "^hello you$" "" greet you'
out=$(bash "$work/demo-compare.sh" 1.0.0 1.1.0 2>&1) && code=0 || code=$?
check "a broken claim exits 1" 1 "$code" "$out" '^DIFF +BROKEN +greets with hello' 'not matched on 1.1.0' '1 claims broken'

out=$(bash "$work/demo-compare.sh" 1.0.0 9.9.9 2>&1) && code=0 || code=$?
check "a release that does not exist exits 2" 2 "$code" "$out" 'cannot download'
out=$(bash "$work/demo-compare.sh" 1.0.0 latest 2>&1) && code=0 || code=$?
check "a word for a version exits 2" 2 "$code" "$out" 'give two versions'
echo "0000  demo-1.1.0.tar.gz" >"$work/release/demo-1.1.0.tar.gz.sha256"
out=$(bash "$work/demo-compare.sh" 1.0.0 1.1.0 2>&1) && code=0 || code=$?
check "a wrong checksum exits 2" 2 "$code" "$out" 'does not match'

echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
