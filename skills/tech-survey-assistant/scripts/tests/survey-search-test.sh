#!/usr/bin/env bash
# Tests for ../survey-search.py.
# They put a stand-in for gh on the PATH, and need no network.
#
# Usage: bash scripts/tests/survey-search-test.sh
# Exit:  0 = all pass, 1 = one or more failures.

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
search="${here}/../survey-search.py"

work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
pass=0; fail=0

ok()  { pass=$((pass+1)); printf '  PASS  %s\n' "$1"; }
bad() { fail=$((fail+1)); printf '  FAIL  %s\n' "$1" >&2; }
has() { if grep -qF -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (missing: $3)"; fi; }
hasnt() { if grep -qF -- "$3" <<<"$2"; then bad "$1 (found: $3)"; else ok "$1"; fi; }
is()  { if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1 (got [$2], want [$3])"; fi; }

mkdir "${work}/bin"
cat > "${work}/bin/gh" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${GH_LOG}"
case "$*" in
  *repos/acme/tool/readme*) [[ -n "${README_DOWN:-}" ]] && { echo "gh: Server Error (HTTP 500)" >&2; exit 1; }
     printf 'See [near](https://github.com/Near/one.git), https://github.com/acme/tool and https://github.com/topics/x. Gone: github.com/gone/away\n' ;;
  *graphql*) echo '{"data":{"r0":{"nameWithOwner":"near/one","isPrivate":false,"stargazerCount":4,"createdAt":"2026-01-02T00:00:00Z","pushedAt":null,"description":"n"},"r1":null}}'; exit 1 ;;
  *repos/acme/absent/*) echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
  *refuse*) echo "gh: API rate limit exceeded (HTTP 403)" >&2; exit 1 ;;
  *busy*) [[ -e "${GH_LOG}.busy" ]] || { touch "${GH_LOG}.busy"; echo "gh: API rate limit exceeded (HTTP 403)" >&2; exit 1; }
     echo '{"total_count":0,"incomplete_results":false,"items":[]}' ;;
  *huge*) python3 -c 'import json; print(json.dumps({"total_count":1,"incomplete_results":False,"items":[{"full_name":"acme/huge","private":False,"stargazers_count":0,"created_at":"2026-11-02T00:00:00Z","pushed_at":None,"description":"x"*150000}]}))' ;;
  *partial*) echo '{"total_count":5,"incomplete_results":true,"items":[]}' ;;
  *users/acme/repos*) echo '[{"full_name":"acme/tool","fork":false,"private":false,"stargazers_count":9,"created_at":"2026-01-02T00:00:00Z","pushed_at":null,"description":"the seed"},{"full_name":"acme/sister","fork":false,"private":false,"stargazers_count":1,"created_at":"2026-01-02T00:00:00Z","pushed_at":null,"description":"s"},{"full_name":"acme/copy","fork":true,"private":false,"stargazers_count":1,"created_at":"2026-01-02T00:00:00Z","pushed_at":null,"description":"f"}]' ;;
  *users/acme/starred*) echo '[{"full_name":"zed/liked","fork":false,"private":false,"stargazers_count":700,"created_at":"2026-01-02T00:00:00Z","pushed_at":null,"description":"l"}]' ;;
  *repos/acme/tool/contributors*) echo '[{"login":"acme","type":"User"},{"login":"bo","type":"User"},{"login":"ci[bot]","type":"Bot"}]' ;;
  *users/bo/starred*) [[ -n "${BO_DOWN:-}" ]] && { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
     echo '[{"full_name":"zed/liked","fork":false,"private":false,"stargazers_count":700,"created_at":"2026-01-02T00:00:00Z","pushed_at":null,"description":"l"}]' ;;
  *users/bo/repos*) echo '[]' ;;
  *nothing*) echo '{"total_count":0,"incomplete_results":false,"items":[]}' ;;
  *) total=2; [[ "$*" == *wide* ]] && total=300000
     printf '{"total_count":%s,"incomplete_results":false,"items":[' "${total}"
     printf '{"full_name":"acme/alpha","private":false,"stargazers_count":3,"created_at":"2026-11-02T00:00:00Z","pushed_at":null,"description":"a\\tb\\nc"},'
     printf '{"full_name":"acme/secret","private":true,"stargazers_count":0,"created_at":"2026-11-02T00:00:00Z","pushed_at":null,"description":"mine"}]}' ;;
esac
SH
chmod +x "${work}/bin/gh"
export GH_LOG="${work}/gh.log" PATH="${work}/bin:${PATH}"
: > "${GH_LOG}"
run() { python3 "${search}" --wait 0 --pause 0 --log "${work}/log" "$@" 2>&1; }

echo "queries that GitHub misreads"
out="$(run 'agents created:>=2026-01-01 created:<=2026-01-31')"; rc=$?
is "two dates are refused" "${rc}" 1
has "and the range is named" "${out}" "created:A..B"
out="$(run 'good words' 'agents updated:>2026-09-01')"; rc=$?
is "an unknown qualifier is refused" "${rc}" 1
has "and named" "${out}" "updated: is no qualifier"
is "nothing ran, not even the good query" "$(wc -l < "${GH_LOG}" | tr -d ' ')" 0
out="$(run 'agents topic:a topic:b "updated: today" language:go')"; rc=$?
is "two topics, and a colon in a phrase, are fine" "${rc}" 0

out="$(run 'agents sort:stars visibility:public')"; rc=$?
is "sort and visibility are qualifiers" "${rc}" 0

echo "log"
rm -rf "${work}/log"
out="$(run 'first words')"; rc=$?
is "an answered search" "${rc}" 0
has "total, read, new" "${out}" $'2\t1\t1\tfirst words'
out="$(run 'second words')"
has "a known repository is not new" "${out}" $'2\t1\t0\tsecond words'
is "one hit is kept once" "$(grep -c 'acme/alpha' "${work}/log/hits.tsv")" 1
has "with the query that found it, on one line" "$(cat "${work}/log/hits.tsv")" $'a b c\tfirst words'
hasnt "a private repository is left out" "$(cat "${work}/log/hits.tsv")" "secret"
out="$(run 'refuse me' 'third words')"; rc=$?
is "a refusal is not a pass" "${rc}" 2
has "the next query still ran" "${out}" $'0\tthird words'
has "the log keeps the refusal" "$(cat "${work}/log/queries.tsv")" $'refuse me\t\t\t\tREFUSED: gh: API rate limit'
out="$(run 'partial')"; rc=$?
is "incomplete results are a refusal" "${rc}" 2

out="$(run 'busy hour')"; rc=$?
is "a search is repeated after the rate limit" "${rc}" 0
run 'huge one' >/dev/null
out="$(run 'huge one')"; rc=$?
is "a very long description does not break the log" "${rc}" 0
has "and the repository is known the next time" "${out}" $'1\t1\t0\thuge one'

echo "around a project"
out="$(python3 "${search}" --wait 0 --log "${work}/near" --around acme/tool 2>&1)"; rc=$?
is "every way was answered" "${rc}" 0
is "what two people lead to comes first" "$(sed -n 2p <<<"${out}" | cut -f1)" "zed/liked"
has "with the ways that led there" "${out}" "acme/tool: owner's stars; acme/tool: stars of a contributor"
has "the owner's other work" "${out}" "acme/sister"
has "what the README links" "${out}" $'near/one\t4'
is "before the other single ways" "$(sed -n 3p <<<"${out}" | cut -f1)" "near/one"
hasnt "a link that is gone is no find" "${out}" "gone/away"
hasnt "a fork is left out" "${out}" "acme/copy"
hasnt "and so is the seed" "$(cut -f1 "${work}/near/hits.tsv")" "acme/tool"
hasnt "no bot is asked" "$(cat "${GH_LOG}")" "ci[bot]"
out="$(BO_DOWN=1 python3 "${search}" --wait 0 --log "${work}/near2" --around acme/tool 2>&1)"; rc=$?
is "a way that refused is not a pass" "${rc}" 2
has "and the rest is there" "${out}" "zed/liked"
python3 "${search}" --wait 0 --log "${work}/near3" --around tool >/dev/null 2>&1; rc=$?
is "a seed without an owner" "${rc}" 1

out="$(README_DOWN=1 python3 "${search}" --wait 0 --log "${work}/near4" --around acme/tool 2>&1)"; rc=$?
is "a README that refused is not a pass" "${rc}" 2
out="$(python3 "${search}" --wait 0 --log "${work}/near5" --around https://github.com/acme/tool/ 2>&1)"; rc=$?
is "a pasted link is a seed" "${rc}" 0
out="$(python3 "${search}" --wait 0 --log "${work}/near6" --around acme/absent 2>&1)"; rc=$?
is "a seed that does not exist" "${rc}" 2
has "brings no hits for its name" "${out}" "0 repositories"
run --around acme/tool --match '[' >/dev/null; rc=$?
is "a broken pattern stops before the first request" "${rc}" 2

out="$(run --around acme/tool --match 'SIST')"
has "a match prints its rows" "${out}" "acme/sister"
hasnt "and no others" "${out}" "zed/liked"
has "and counts all" "${out}" "4 repositories, 1 shown"

echo "advice"
has "an empty answer" "$(run 'nothing here')" "two or three words"
has "a flood from READMEs" "$(run 'wide words in:readme')" "too wide for in:readme"
has "more than was read" "$(run 'wide words')" "100 of 300000 read"
rm -rf "${work}/log"
has "the new repositories of a query" "$(run --show 5 'plain words')" $'acme/alpha\t3\t2026-11-02'
rm -rf "${work}/log"
has "or those that match" "$(run --match 'zzz' 'plain words')" "1 new repositories, 0 match"
printf '# comment\n\nfrom a file\n' > "${work}/q.txt"
out="$(run --file "${work}/q.txt")"
has "queries from a file" "${out}" "from a file"
hasnt "without its comments" "${out}" "comment"
run >/dev/null; rc=$?
is "no query" "${rc}" 2

printf '\n%d passed, %d failed\n' "${pass}" "${fail}"
[[ "${fail}" -eq 0 ]]
