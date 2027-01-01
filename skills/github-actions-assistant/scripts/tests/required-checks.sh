#!/usr/bin/env bash
# Tests for scripts/required-checks.py, offline: what the script would read
# from GitHub is made here and read with --from.
set -euo pipefail

script="$(cd "$(dirname "$0")/.." && pwd)/required-checks.py"
work="$(mktemp -d "${TMPDIR:-/tmp}/required-checks.XXXXXX")"
trap 'rm -rf "${work:?}"' EXIT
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

absent() { # NAME OUTPUT PATTERN
    if grep -Eq -- "$3" <<<"$2"; then
        failed=$((failed + 1))
        echo "FAIL $1: found '$3'"
    else
        passed=$((passed + 1))
    fi
}

run() { # ARGS... ; sets out and code
    code=0
    out="$(python3 "$script" "$@" 2>&1)" || code=$?
}

# A ruleset requires four checks. Three pull requests have checks, one has none.
#   ci-ok     reported by all three, skipped once
#   old-name  never reported
#   docs      reported by two of three
#   title     reported by two suites for one commit
#   lint      reported by all and not required
cat >"$work/rules.json" <<'JSON'
{
 "repo": "o/r", "branch": "main", "classic": null, "classic_unread": "",
 "rules": [
  {"type": "deletion"},
  {"type": "merge_queue"},
  {"type": "required_status_checks", "parameters": {"required_status_checks": [
   {"context": "ci-ok"}, {"context": "old-name"}, {"context": "docs"}, {"context": "title"}]}}
 ],
 "pulls": [
  {"number": 1, "sha": "a", "checks": [
   {"name": "ci-ok", "result": "success", "suite": 1},
   {"name": "lint", "result": "success", "suite": 1},
   {"name": "docs", "result": "success", "suite": 1},
   {"name": "title", "result": "success", "suite": 1},
   {"name": "title", "result": "success", "suite": 2}]},
  {"number": 2, "sha": "b", "checks": [
   {"name": "ci-ok", "result": "skipped", "suite": 3},
   {"name": "lint", "result": "failure", "suite": 3},
   {"name": "docs", "result": "success", "suite": 3},
   {"name": "title", "result": "success", "suite": 3}]},
  {"number": 3, "sha": "c", "checks": [
   {"name": "ci-ok", "result": "success", "suite": 4},
   {"name": "lint", "result": "success", "suite": 4},
   {"name": "title", "result": "success", "suite": 4}]},
  {"number": 4, "sha": "d", "checks": []}
 ]
}
JSON

# 1. The table and each of the four findings.
run --from "$work/rules.json"
check "table" 0 "$code" "$out" \
    'o/r, branch main: 4 required check' \
    'Pull requests read: 4, 3 with checks' \
    'No check at all on: #4' \
    '^ci-ok +3 of 3 +1 skipped, 2 success$' \
    '^old-name +0 of 3 +-$' \
    '^docs +2 of 3 +2 success$' \
    'Never reported: old-name' \
    'Not reported by every pull request: docs' \
    'Ended as skipped: ci-ok' \
    'Reported twice for one commit: title' \
    'merge queue' \
    'Reported by every pull request and not required: lint'

# 2. A check that is required is not listed as "not required".
absent "required is not extra" "$out" 'not required: .*ci-ok'

# 3. No rule at all, and the protection was readable.
cat >"$work/none.json" <<'JSON'
{"repo": "o/r", "branch": "main", "classic": null, "classic_unread": "", "rules": [],
 "pulls": [{"number": 1, "sha": "a", "checks": [{"name": "lint", "result": "success", "suite": 1}]}]}
JSON
run --from "$work/none.json"
check "nothing required" 0 "$code" "$out" 'No check is required' 'not required: lint'

# 4. No rule found, and the older protection was not readable: no verdict.
#    What GitHub marks as required on a pull request is taken instead.
cat >"$work/unread.json" <<'JSON'
{"repo": "o/r", "branch": "main", "classic": null, "classic_unread": "gh: Not Found (HTTP 404)", "rules": [],
 "pulls": [{"number": 1, "sha": "a", "required_here": [], "checks": [{"name": "lint", "result": "success", "suite": 1}]}]}
JSON
run --from "$work/unread.json"
check "unreadable" 0 "$code" "$out" 'ask an administrator before you conclude'
absent "no verdict without the right" "$out" 'a red pull request can be merged'
sed 's/"required_here": \[\]/"required_here": ["lint"]/' "$work/unread.json" >"$work/seen.json"
run --from "$work/seen.json"
check "required as seen on a pull request" 0 "$code" "$out" \
    '0 of the checks below come from rulesets, 1 from what GitHub marks' \
    '^lint +1 of 1 +1 success$'

# 5. The older protection adds its checks to those of the rulesets.
cat >"$work/classic.json" <<'JSON'
{"repo": "o/r", "branch": "main", "classic": {"contexts": ["build"]}, "classic_unread": "", "rules": [],
 "pulls": [{"number": 1, "sha": "a", "checks": [{"name": "build", "result": "success", "suite": 1}]}]}
JSON
run --from "$work/classic.json"
check "older protection" 0 "$code" "$out" '1 required check' '^build +1 of 1' 'Every required check was reported'

# 6. JSON holds the same.
run --from "$work/rules.json" --json
check "json" 0 "$code" "$out" '"merge_queue": true' '"pulls_with_checks": 3' '"skipped": 1'

# 7. Wrong arguments end with 2, nothing to read ends with 1.
run --from "$work/rules.json" --save "$work/x.json"
check "save with from" 2 "$code" "$out" 'do not go together'
run --prs 0
check "prs" 2 "$code" "$out" '--prs is 1 to 50'
echo '{"repo": "o/r", "branch": "main", "rules": [], "pulls": []}' >"$work/empty.json"
run --from "$work/empty.json"
check "no pull request" 1 "$code" "$out" 'no pull request into main'

# 8. Help names what the script changes.
run --help
check "help" 0 "$code" "$out" 'changes' 'nothing on GitHub'

echo "required-checks: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
