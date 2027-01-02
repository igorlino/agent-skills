#!/usr/bin/env bash
# Tests for ../prompt-run-log.py.
# They build their fixtures in a temporary directory, start no agent and need no network.
#
# Usage: bash scripts/tests/prompt-run-log-test.sh
# Exit:  0 = all pass, 1 = one or more failures.

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tool="${here}/../prompt-run-log.py"

work="$(mktemp -d)" || exit 1
trap 'rm -rf "${work}"' EXIT
pass=0; fail=0

ok()  { pass=$((pass+1)); printf '  PASS  %s\n' "$1"; }
bad() { fail=$((fail+1)); printf '  FAIL  %s\n' "$1" >&2; }
has() { if grep -qF -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (missing: $3)"; fi; }
hasnt() { if grep -qF -- "$3" <<<"$2"; then bad "$1 (found: $3)"; else ok "$1"; fi; }
is()  { if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1 (got [$2], want [$3])"; fi; }

page="" ; log=""
fresh() { # a repository with two skills and a page of three units
    local r="${work}/repo"
    rm -rf "${r}"
    mkdir -p "${r}/.git" "${r}/docs" "${r}/skills/lint/references" "${r}/skills/ship"
    printf -- '---\nname: lint\ndescription: >\n  Use when linting\n  Markdown.\nmetadata:\n  version: "1.0.0"\n---\n\n# Lint\n' > "${r}/skills/lint/SKILL.md"
    echo "one" > "${r}/skills/lint/references/a.md"
    printf -- '---\nname: ship\ndescription: Use when shipping.\n---\n' > "${r}/skills/ship/SKILL.md"
    cat > "${r}/docs/prompts.md" <<'PAGE'
# What to say

### Lint in CI

<!-- unit: lint-ci -->

`lint` · changes nothing

```text
Why does lint fail in CI?
```

It reports the cause.

### Add lint

<!-- unit: lint-setup -->

`lint` · writes files

```text
Add lint here.
```

It writes a config.

### Ship

`ship` · asks first

```text
Ship the release for me, please.
```

It waits.
PAGE
    page="${r}/docs/prompts.md"; log="${r}/docs/prompts.runs.json"
}
run() { # run UNIT SCOPE RESULT LOADED [MORE OPTIONS]
    local unit="$1" scope="$2" result="$3" loaded="$4"; shift 4
    python3 "${tool}" record "${page}" --unit "${unit}" --entry lint --agent "Example Agent" --agent-version 1.2.3 \
        --model m1 --tools load-only --scope-of-run "${scope}" --result "${result}" --loaded "${loaded}" \
        --copy "${work}/repo/skills/lint" --copy-from project "$@" 2>&1
}
stale() { python3 "${tool}" stale "${page}" "$@" 2>&1; }
edit() { # edit FILE OLD NEW
    python3 - "$@" <<'PY'
import sys
p, old, new = sys.argv[1:]
t = open(p, encoding="utf-8").read()
assert old in t, old
open(p, "w", encoding="utf-8").write(t.replace(old, new))
PY
}
skill="${work}/repo/skills/lint/SKILL.md"

echo "no log yet"
fresh
out="$(stale)"; rc=$?
is "exit code 0" "${rc}" 0
has "a unit without a run" "${out}" "never-run    lint-ci (line 5)"
has "a block without an id" "${out}" "in no marked unit: lines 31"
has "the writer is not guessed" "${out}" "that wrote the page is not recorded"
if [[ -e "${log}" ]]; then bad "stale writes no log"; else ok "stale writes no log"; fi

echo "record"
out="$(run lint-ci load pass lint)"; rc=$?
is "exit code 0" "${rc}" 0
has "the version comes from the copy" "${out}" "lint 1.0.0"
hasnt "no path is stored" "$(cat "${log}")" "${work}"
has "a load check is not a full test" "$(stale)" "load-tested  lint-ci"
has "the other unit of the same skill is untouched" "$(stale)" "never-run    lint-setup"
run lint-ci full pass "tools:lint,other" >/dev/null
out="$(stale)"
has "a full run, with a plugin's name in front" "${out}" "tested       lint-ci"
has "counts the runs" "${out}" "started in 2 of 2 run(s)"
before="$(cat "${log}")"
is "stale leaves the log alone" "$(stale >/dev/null; cat "${log}")" "${before}"

echo "what changed"
edit "${page}" "### Lint in CI" "### Find the cause in CI"
has "a new heading changes nothing" "$(stale)" "tested       lint-ci"
echo "two" > "${work}/repo/skills/lint/references/a.md"
out="$(stale)"
has "a changed file makes a full run suspect" "${out}" "suspect      lint-ci"
has "and says which change" "${out}" "files of lint differ"
hasnt "the trigger is not blamed" "${out}" "run a load check"
python3 "${tool}" review "${page}" --unit lint-ci --copy "${work}/repo/skills/lint" --note "spelling only" >/dev/null
out="$(stale)"
has "a review carries the full run" "${out}" "tested       lint-ci"
has "and is named as a review" "${out}" "full run, then a review on"
echo "three" > "${work}/repo/skills/lint/references/a.md"
has "a review covers only what was read" "$(stale)" "suspect      lint-ci"
edit "${skill}" "linting" "checking"
python3 "${tool}" review "${page}" --unit lint-ci --copy "${work}/repo/skills/lint" --note "looks fine" >/dev/null
has "a review never covers a changed description" "$(stale)" "run a load check"

fresh; run lint-ci load pass lint >/dev/null
echo "two" > "${work}/repo/skills/lint/references/a.md"
has "a changed file does not touch a load check" "$(stale)" "load-tested  lint-ci"
edit "${page}" "It reports the cause." "It repairs the cause."
has "nor does a changed line of outcome" "$(stale)" "load-tested  lint-ci"
edit "${page}" "Why does lint fail" "Why did lint fail"
has "a changed prompt does" "$(stale)" "the prompt changed: run it again"

fresh; run lint-ci full pass lint >/dev/null
edit "${page}" "changes nothing" "writes files"
has "a changed tag makes a full run suspect" "$(stale)" "the lines around the prompt changed"
fresh; run lint-ci full pass lint >/dev/null
edit "${skill}" "linting" "checking"
run lint-ci load pass lint >/dev/null
has "a load check does not renew a full run" "$(stale)" "suspect      lint-ci"

echo "failures"
fresh; run lint-ci load fail none >/dev/null
has "a skill that did not start" "$(stale)" "broken       lint-ci"
run lint-ci load pass lint >/dev/null
has "a later start counts, and the failure stays in the count" "$(stale)" "started in 1 of 2 run(s)"
fresh; run lint-ci full fail lint >/dev/null; run lint-ci load pass lint >/dev/null
has "a load check does not hide a wrong outcome" "$(stale)" "broken       lint-ci"
fresh; run lint-ci full pass lint >/dev/null; run lint-ci full blocked none >/dev/null
has "a blocked run changes no state" "$(stale)" "tested       lint-ci"
python3 "${tool}" record "${page}" --unit lint-ci --entry lint --agent "Example Agent" --agent-version 9.9 --model m2 \
    --tools all --scope-of-run full --result blocked --loaded none >/dev/null
hasnt "nor lends its version to one" "$(stale)" "9.9"

echo "one record covers files and lines"
fresh; run lint-ci full pass lint >/dev/null
echo "two" > "${work}/repo/skills/lint/references/a.md"; edit "${page}" "It reports the cause." "It names the cause."
python3 "${tool}" review "${page}" --unit lint-ci --copy "${work}/repo/skills/lint" --note "read" >/dev/null
has "a review covers both" "$(stale)" "tested       lint-ci"
echo "one" > "${work}/repo/skills/lint/references/a.md"
has "old files with new lines were never seen" "$(stale)" "suspect      lint-ci"
fresh; edit "${page}" "Why does lint fail in CI?" $'First\n\nSecond'; run lint-ci load pass lint >/dev/null
edit "${page}" $'First\n\nSecond' $'First\n```\n\n```text\nSecond'
has "one block split in two is another prompt" "$(stale)" "the prompt changed"

echo "two writers"
fresh
for i in 1 2 3 4 5 6; do run lint-ci load pass lint --note "n${i}" >/dev/null & done; wait
has "no run is lost" "$(stale)" "started in 6 of 6 run(s)"
if [[ -e "${log}.lock" ]]; then bad "no lock is left"; else ok "no lock is left"; fi

echo "what cannot be compared"
fresh; run lint-ci load pass lint >/dev/null
mv "${work}/repo/skills/lint" "${work}/repo/skills/gone"; edit "${work}/repo/skills/gone/SKILL.md" "name: lint" "name: gone"
has "an entry point that is gone" "$(stale)" "not-found    lint-ci"
mkdir -p "${work}/other/skills"; rm -rf "${work}/other/skills/lint"
cp -R "${work}/repo/skills/gone" "${work}/other/skills/lint"; edit "${work}/other/skills/lint/SKILL.md" "name: gone" "name: lint"
has "--skills finds it in another repository" "$(stale --skills "${work}/other")" "load-tested  lint-ci"
fresh; edit "${page}" "changes nothing" "changes nothing, with \`some_tool\`"
python3 "${tool}" record "${page}" --unit lint-ci --entry some_tool --agent A --agent-version 1 --model m --tools all \
    --scope-of-run full --result pass --loaded some_tool >/dev/null
has "a run without a copy" "$(stale)" "unknown      lint-ci"
fresh; run lint-ci load pass lint >/dev/null; edit "${page}" "unit: lint-ci" "unit: lint-again"
has "an id that left the page" "$(stale)" "in the log and not on the page (removed, or the id was changed): lint-ci"

echo "two agents"
fresh; run lint-ci load pass lint >/dev/null
python3 "${tool}" record "${page}" --unit lint-ci --entry lint --agent Other --agent-version 9 --model x --tools all \
    --scope-of-run load --result fail --loaded none --copy "${work}/repo/skills/lint" >/dev/null
out="$(stale)"
has "one agent holds" "${out}" "load-tested  lint-ci (line 5): Example Agent"
has "the other does not" "${out}" "broken       lint-ci (line 5): Other"

echo "estimates"
fresh
echo '{"schema": 1, "written": [], "entries": [{"kind": "reconstructed", "unit": "lint-ci", "date": "2026-01-01"}]}' > "${log}"
out="$(stale)"
has "an estimate is never a run" "${out}" "never-run    lint-ci"
has "and is shown" "${out}" "estimate from history, no run"

echo "the same content, another checkout"
fresh; run lint-ci full pass lint >/dev/null
python3 - "${skill}" <<'PY'
import sys
b = open(sys.argv[1], "rb").read()
open(sys.argv[1], "wb").write(b.replace(b"\n", b"\r\n"))
PY
mkdir -p "${work}/repo/skills/lint/__pycache__"; echo x > "${work}/repo/skills/lint/__pycache__/a.pyc"
has "line ends and caches are no change" "$(stale)" "tested       lint-ci"

echo "wrote"
fresh
python3 "${tool}" wrote "${page}" --unit lint-ci >/dev/null
has "the version of the skill" "$(stale)" "last written with prompt-cookbook-assistant $(sed -n 's/^  version: "\(.*\)"$/\1/p' "${here}/../../SKILL.md") on"
if python3 -c 'import json,sys; json.load(sys.stdin)' <<<"$(stale --json)"; then ok "--json is JSON"; else bad "--json is JSON"; fi

echo "refused, and nothing written"
refuse() { # refuse LABEL TEXT COMMAND...
    local label="$1" text="$2"; shift 2
    local out rc
    out="$("$@" 2>&1)"; rc=$?
    is "${label}: exit code 2" "${rc}" 2
    has "${label}: says why" "${out}" "${text}"
}
fresh
refuse "a pass without a start" "passes only when lint started" run lint-ci load pass none
refuse "a failed load check that loaded" "did not fail" run lint-ci load fail lint
refuse "an unknown unit" "has no unit nope" run nope load pass lint
refuse "a home path in a note" "home directory" run lint-ci load pass lint --note "see /""Users/someone/x"
refuse "a date to come" "in the future" run lint-ci load pass lint --date 2999-01-01
refuse "a copy of another skill" "--copy holds ship" run lint-ci load pass lint --copy "${work}/repo/skills/ship"
refuse "a directory that is no skill" "without a SKILL.md" run lint-ci load pass lint --copy "${work}/repo/docs"
refuse "another plugin's skill" "passes only when" python3 "${tool}" record "${page}" --unit lint-ci --entry a:lint --agent A \
    --agent-version 1 --model m --tools all --scope-of-run load --result pass --loaded b:lint
refuse "a missing option" "required: --unit" python3 "${tool}" review "${page}" --copy x --note y
if [[ -e "${log}" ]]; then bad "no log was made"; else ok "no log was made"; fi
edit "${page}" "unit: lint-setup" "unit: lint-ci"
refuse "an id used twice" "used twice" stale
fresh; echo '{"schema": 2}' > "${log}"
refuse "a log of a later schema" "schema 1" run lint-ci load pass lint
is "and it is left as it was" "$(cat "${log}")" '{"schema": 2}'

fresh; run lint-ci load pass lint >/dev/null; edit "${log}" '"copy":' '"kopy":'
refuse "a run without its copy field" "missing field" stale
fresh
if ln -s "${work}/outside.json" "${log}" 2>/dev/null && [[ -L "${log}" ]]; then
    refuse "a log that is a link" "is a link" run lint-ci load pass lint
    if [[ -e "${work}/outside.json" ]]; then bad "nothing is written through it"; else ok "nothing is written through it"; fi
else
    echo "  SKIP  links: this system cannot make a symbolic link"
fi

echo "help"
for c in "" record stale; do
    # shellcheck disable=SC2086  # the empty word has to vanish
    out="$(python3 "${tool}" ${c} --help 2>&1)"; rc=$?
    is "help ${c:-alone}: exit code 0" "${rc}" 0
done

printf '\n%d passed, %d failed\n' "${pass}" "${fail}"
[[ "${fail}" -eq 0 ]]
