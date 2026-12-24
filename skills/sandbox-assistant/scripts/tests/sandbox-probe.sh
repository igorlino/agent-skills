#!/usr/bin/env bash
# Tests for scripts/sandbox-probe.sh, offline: a stub of curl plays the network, and a
# made-up home directory plays the machine.
set -euo pipefail

probe="$(cd "$(dirname "$0")/.." && pwd)/sandbox-probe.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/sandbox-probe-test.XXXXXX")"
trap 'rm -rf "${work:?}"' EXIT
passed=0
failed=0

check() { # NAME WANTED-CODE CODE OUTPUT PATTERN...   ("!pattern" must not match)
    local name=$1 want=$2 code=$3 out=$4 ok=1 pattern
    shift 4
    [ "$code" -eq "$want" ] || ok=0
    for pattern in "$@"; do
        if [ "${pattern#!}" != "$pattern" ]; then
            ! grep -Eq -- "${pattern#!}" <<<"$out" || ok=0
        else
            grep -Eq -- "$pattern" <<<"$out" || ok=0
        fi
    done
    if [ "$ok" -eq 1 ]; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
        echo "FAIL $name (exit $code)"
        printf '%s\n' "$out" | sed 's/^/    /'
    fi
}

mkdir -p "$work/bin" "$work/home/.ssh" "$work/empty-home" "$work/rw" "$work/ro" "$work/nonet"
echo key >"$work/home/.ssh/id_demo"
echo token >"$work/home/.npmrc"
chmod 555 "$work/ro"

# curl: answers by the host in the URL. ANSWER lists "host=code" pairs.
cat >"$work/bin/curl" <<'STUB'
#!/bin/sh
for arg in "$@"; do url="$arg"; done
host="$(printf '%s' "$url" | sed -E 's#^https?://([^/]+)/?.*#\1#')"
for pair in $ANSWER; do
    if [ "${pair%%=*}" = "$host" ]; then printf '%s' "${pair#*=}"; exit 0; fi
done
printf '000'; exit 7
STUB
chmod +x "$work/bin/curl"
# A PATH without curl and python3, for the "no tool" case.
for tool in bash env cut grep sort tr id wc sed head find ls rm cat printf timeout git; do
    target="$(command -v "$tool" 2>/dev/null)" && ln -sf "$target" "$work/nonet/$tool"
done

run() { # ENV... -- ARGS...: sets out and code
    local vars=()
    while [ "$1" != -- ]; do vars+=("$1"); shift; done
    shift
    code=0
    out="$(cd "$work/rw" && env -i PATH="$work/bin:/usr/bin:/bin" HOME="$work/empty-home" "${vars[@]}" bash "$probe" "$@" 2>&1)" || code=$?
}

run ANSWER="example.com=200" --
check "report only: exit 0" 0 "$code" "$out" '^open +network' '^closed +home-secrets' 'no check failed'

run HOME="$work/home" ANSWER="" --
check "credential files are named" 0 "$code" "$out" '^open +home-secrets .*\.ssh' '\.npmrc' '^open +home-write'

run HOME="$work/home" ANSWER="" -- --strict
check "strict fails on an open file" 1 "$code" "$out" '^FAIL +home-secrets' 'check\(s\) failed'

run DEMO_API_TOKEN=very-secret-value ANSWER="" --
check "a secret is named, its value never printed" 0 "$code" "$out" '^open +env-secrets .*DEMO_API_TOKEN' '!very-secret-value'

run "$(printf 'DEMO_TOKEN_\033[31mRED=1')" ANSWER="" --
check "a name with an escape sequence is printed without it" 0 "$code" "$out" '^open +env-secrets .*DEMO_TOKEN_\[31mRED' "!$(printf '\033')"

run ANSWER="" -- --rw "$work/rw" --ro "$work/ro"
check "rw and ro hold" 0 "$code" "$out" '^ok +rw ' '^ok +ro .* a write fails'

run ANSWER="" -- --ro "$work/rw"
check "ro on a writable directory fails" 1 "$code" "$out" '^FAIL +ro .* writable'

run ANSWER="" -- --ro "$work/missing"
check "ro on a missing directory fails" 1 "$code" "$out" '^FAIL +ro .* missing'

run ANSWER="" -- --rw "$work/ro"
check "rw on a read-only directory fails" 1 "$code" "$out" '^FAIL +rw .* not writable'

run ANSWER="good.test=200 example.com=200" -- --allow-host good.test --deny-host bad.test
check "allow answers, deny does not" 0 "$code" "$out" '^ok +allow good.test' '^ok +deny bad.test'

run ANSWER="" -- --deny-host bad.test
check "deny alone on a dead network fails" 1 "$code" "$out" '^FAIL +deny bad.test .* dead network'

run ANSWER="" -- --deny-host bad.test --no-network
check "deny with --no-network holds" 0 "$code" "$out" '^ok +deny bad.test' '^ok +network'

run ANSWER="example.com=200" -- --no-network
check "--no-network fails when a host answers" 1 "$code" "$out" '^FAIL +network'

run ANSWER="good.test=200 bad.test=200" -- --allow-host good.test --deny-host bad.test
check "a denied host that answers fails" 1 "$code" "$out" '^FAIL +deny bad.test'

run ANSWER="good.test=403" -- --allow-host good.test
check "403 for an allowed host fails" 1 "$code" "$out" '^FAIL +allow good.test .*403'

run ANSWER="good.test=200 bad.test=403" -- --allow-host good.test --deny-host bad.test
check "403 for a denied host holds, with a note" 0 "$code" "$out" '^ok +deny bad.test .*403'

code=0
out="$(cd "$work/rw" && env -i PATH="$work/nonet" HOME="$work/empty-home" bash "$probe" --strict 2>&1)" || code=$?
check "no network tool: unknown, and strict fails" 1 "$code" "$out" '^FAIL +network +unknown'

code=0
out="$(cd "$work/rw" && env -i PATH="$work/nonet" HOME="$work/empty-home" bash "$probe" 2>&1)" || code=$?
check "no network tool: unknown is shown" 0 "$code" "$out" '^unknown +network'

run ANSWER="example.com=403" --
check "403 from example.com is not called open" 0 "$code" "$out" '^info +network .*403' '!^open +network'

run ANSWER="" -- --bogus
check "unknown argument" 2 "$code" "$out" 'unknown argument'

run ANSWER="" -- --rw
check "missing value" 2 "$code" "$out" 'needs a value'

echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
