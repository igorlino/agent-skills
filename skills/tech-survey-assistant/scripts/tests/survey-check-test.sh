#!/usr/bin/env bash
# Tests for ../survey-check.py.
# They build their fixtures in a temporary directory, put a stand-in for gh on the PATH, and need no network.
#
# Usage: bash scripts/tests/survey-check-test.sh
# Exit:  0 = all pass, 1 = one or more failures.

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
check="${here}/../survey-check.py"

work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
pass=0; fail=0

ok()  { pass=$((pass+1)); printf '  PASS  %s\n' "$1"; }
bad() { fail=$((fail+1)); printf '  FAIL  %s\n' "$1" >&2; }
has() { if grep -qF -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (missing: $3)"; fi; }
hasnt() { if grep -qF -- "$3" <<<"$2"; then bad "$1 (found: $3)"; else ok "$1"; fi; }
is()  { if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1 (got [$2], want [$3])"; fi; }

cat > "${work}/good.md" <<'MD'
# Survey

| Name | What | Confidence |
| --- | --- | --- |
| [alpha](https://github.com/acme/alpha) | pipes \| filters | High |
| [beta](https://github.com/acme/beta.git) | a queue | Low |

| Query | Hits |
| --- | --- |
| no link here | 3 |
MD

cat > "${work}/bad.md" <<'MD'
| Name | What | Confidence |
|---|---|---|
| gamma | a tool nobody can look up | High |
| [alpha](https://github.com/acme/alpha) | | Low |
| [short](https://example.com/x) | two cells |

```text
| Name | Confidence |
| --- | --- |
| fenced | High |
```
MD
echo "no table" > "${work}/none.md"

echo "rows"
out="$(python3 "${check}" rows "${work}/good.md" 2>&1)"; rc=$?
is "a good matrix passes" "${rc}" 0
has "only the matrix counts, and an escaped pipe is no cell" "${out}" "2 row(s), 0 thing(s)"
out="$(python3 "${check}" rows "${work}/good.md" "${work}/bad.md" 2>&1)"; rc=$?
is "a bad matrix is reported" "${rc}" 1
has "a row without a link" "${out}" "bad.md:3: gamma: no link"
has "an empty cell" "${out}" 'alpha: "What" is empty'
has "a short row" "${out}" "short: 2 cells under 3 headings"
has "one item judged twice" "${out}" "acme/alpha is judged 2 times"
hasnt "a table in a code block is left out" "${out}" "fenced"
out="$(python3 "${check}" rows "${work}/none.md" 2>&1)"; rc=$?
is "no matrix is reported" "${rc}" 1
has "no matrix is named" "${out}" "no table with a confidence column"

cat > "${work}/depth.md" <<'MD'
| Name | Confidence |
| --- | --- |
| [alpha](https://github.com/acme/alpha) | High: ran it on a fixture |
| [beta](https://github.com/acme/beta) | Medium: README only |
| [gamma](https://github.com/acme/gamma) | High: read the source of the parser |
| [delta](https://github.com/acme/delta) | High |
| [eps](https://github.com/acme/eps) | Medium: documents read, code not opened |
| [zeta](https://github.com/acme/zeta) | High: read the filter in `src/main.rs` |
| [eta](https://github.com/acme/eta) | Low: `README.md` |

| Insight | Landed in |
| --- | --- |
| keep a log | nowhere |
MD

echo "shallow"
out="$(python3 "${check}" shallow "${work}/depth.md" 2>&1)"; rc=$?
is "a row without depth is reported" "${rc}" 1
has "a row from a README" "${out}" "beta: Medium: README only"
has "a row without a ground" "${out}" "delta: no ground given: High"
has "code that was not opened is no depth" "${out}" "eps: Medium"
has "the count" "${out}" "4 of 7 row(s)"
hasnt "a row that was run passes" "${out}" "alpha"
hasnt "a row read in the source passes" "${out}" "gamma"
hasnt "a named source file is depth" "${out}" "zeta"
has "a named README is not" "${out}" "eta: Low"
python3 "${check}" shallow "${work}/none.md" >/dev/null 2>&1; rc=$?
is "no matrix is not a pass" "${rc}" 1

echo "another table"
out="$(python3 "${check}" rows "${work}/depth.md" --column "Landed in" 2>&1)"; rc=$?
has "the named column marks the table" "${out}" "keep a log: no link"
has "and only that table" "${out}" "1 row(s)"

echo "recall"
out="$(python3 "${check}" recall "${work}/good.md" --expect acme/alpha ACME/Beta 2>&1)"; rc=$?
is "all found, in any case" "${rc}" 0
out="$(python3 "${check}" recall "${work}/good.md" --expect acme/alpha acme/alph other/tool 2>&1)"; rc=$?
is "a miss is an error" "${rc}" 1
has "part of a name is no hit" "${out}" $'MISSED\tacme/alph'
has "the count" "${out}" "1 of 3 found"
printf '\nMissed at first: other/tool.\n' >> "${work}/good.md"
out="$(python3 "${check}" recall "${work}/good.md" --expect other/tool 2>&1)"; rc=$?
is "an item that is only reported as missed is a miss" "${rc}" 1
has "and the output says where it is" "${out}" $'MISSED\tother/tool\tnamed outside the matrix only'

echo "facts"
mkdir "${work}/bin"
cat > "${work}/bin/gh" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${GH_LOG}"
[[ -n "${GH_DOWN:-}" ]] && { echo "gh: not signed in" >&2; exit 4; }
cat <<'JSON'
{"data":{"r0":{"nameWithOwner":"acme/alpha2","isArchived":true,"stargazerCount":7,"createdAt":"2026-01-02T00:00:00Z","pushedAt":"2026-03-04T00:00:00Z","licenseInfo":null},"r1":null}}
JSON
exit 1
SH
chmod +x "${work}/bin/gh"
export GH_LOG="${work}/gh.log"
out="$(PATH="${work}/bin:${PATH}" python3 "${check}" facts "${work}/good.md" 2>&1)"; rc=$?
is "something to look at" "${rc}" 1
has "moved, archived, no license" "${out}" "moved to acme/alpha2, archived, no license found"
has "a missing repository" "${out}" $'acme/beta\t\t\t\t\tNOT FOUND'
is "one request for all" "$(wc -l < "${GH_LOG}" | tr -d ' ')" 1
hasnt "it only reads" "$(cat "${GH_LOG}")" "mutation"
GH_DOWN=1 PATH="${work}/bin:${PATH}" python3 "${check}" facts "${work}/good.md" >/dev/null 2>&1; rc=$?
is "no answer is not a pass" "${rc}" 2

echo "use"
python3 "${check}" >/dev/null 2>&1; rc=$?
is "no command" "${rc}" 2
python3 "${check}" rows "${work}/absent.md" >/dev/null 2>&1; rc=$?
is "a missing file" "${rc}" 2

printf '\n%d passed, %d failed\n' "${pass}" "${fail}"
[[ "${fail}" -eq 0 ]]
