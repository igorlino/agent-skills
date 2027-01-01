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
  *graphql*licenseInfo*) python3 - "$*" <<'PY' ;;
import json, os, re, sys
names = re.findall(r'(r[0-9]+):repository\(owner:"([^"]+)",name:"([^"]+)"', sys.argv[1])
if len(names) > 1 and os.environ.get("HALF"):
    sys.exit("gh: HTTP 502")
if os.environ.get("DOWN"):
    sys.exit("gh: HTTP 502")
texts = {"alpha": "# Alpha\nKeeps the exact quote.\nNo API key.\x1b[31m\n", "quoted": "exact quote only", "secret": "exact quote, no API key",
         "index": "exact quote, no API key\n" + "\n".join("https://github.com/o/r%d" % i for i in range(101))}
print(json.dumps({"data": {k: None if n == "gone" else {"isPrivate": n == "secret", "isArchived": n == "alpha",
    "licenseInfo": {"spdxId": "MIT"}, "f0": None, "f1": {"text": texts[n]} if n in texts else None} for k, o, n in names}}))
PY
  *graphql*) echo '{"data":{"r0":{"nameWithOwner":"near/one","isPrivate":false,"stargazerCount":4,"createdAt":"2026-01-02T00:00:00Z","pushedAt":null,"description":"n"},"r1":null}}'; exit 1 ;;
  *repos/lists/small/readme*) printf -- '- [a](https://github.com/near/one) x\n- [b](https://github.com/acme/alpha)\n- [c](https://github.com/gone/away)\n' ;;
  *repos/lists/big/readme*) python3 -c 'print("\n".join("https://github.com/o/r%d" % i for i in range(1003)))' ;;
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
has "long queries are named before they run" "$(run 'one two three four' 'one two stars:>5 topic:x')" "1 of 2 queries have more than 3 words"
hasnt "a phrase is one word" "$(run '"one two three four" five')" "more than 3 words"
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

echo "the log, read again"
mkdir "${work}/old"
{ printf 'repository\tstars\tcreated\tpushed\tdescription\tquery\n'
  printf 'acme/log\t3\t2026-11-02\t\tPick a page for your agent\tq\n'
  printf 'acme/log-viewer\t4\t2026-11-02\t\tA page for an agent\tq\n'
  printf 'acme/other\t5\t2026-11-02\t\tA page for cooks\tq\n'
  printf 'acme/bare\t5\t2026-11-02\t\t\tq\n'; } > "${work}/old/hits.tsv"
printf 'We took [it](https://github.com/acme/log-viewer/blob/HEAD/README.md). See github.com/Acme/Bare.\n' > "${work}/survey.md"
saved() { python3 "${search}" --log "${work}/old" --saved "$@" 2>&1; }
: > "${GH_LOG}"
out="$(saved --match page --match 'agents?' --except "${work}/survey.md")"; rc=$?
is "reading the log" "${rc}" 0
has "a result that the document never names" "${out}" $'acme/log\t3\t2026-11-02\tPick a page'
hasnt "but none that it names" "${out}" $'acme/log-viewer\t'
hasnt "a row has to match each pattern" "${out}" "acme/other"
has "and the counts" "${out}" "4 in the log, 2 named in the document, 1 others match, 1 shown"
has "without a document nothing is left out" "$(saved)" "4 in the log, 0 named in the document, 4 others match, 4 shown"
has "a list that is cut says so" "$(saved --show 1)" "3 matches were NOT shown"
hasnt "and a whole one does not" "${out}" "NOT shown"
is "no request was sent" "$(wc -l < "${GH_LOG}" | tr -d ' ')" 0
saved 'a query' >/dev/null; rc=$?
is "a query with --saved is a mistake" "${rc}" 2
python3 "${search}" --log "${work}/absent" --saved >/dev/null 2>&1; rc=$?
is "a log that is not there is no pass" "${rc}" 2
run --except "${work}/survey.md" 'words' >/dev/null; rc=$?
is "--except without --saved is a mistake" "${rc}" 2

echo "curated lists"
cat > "${work}/index.py" <<'PY'
import http.server, json, sys
LISTS = {"acme%2Ftool": [["lists/long", 900], ["lists/small", 40]], "acme%2Fsister": [["lists/long", 900]]}
class Index(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        found = [v for k, v in LISTS.items() if k in self.path]
        self.send_response(500 if "broken" in self.path else 200 if found else 404)
        self.end_headers()
        self.wfile.write(json.dumps([{"url": "https://github.com/" + n, "projects_count": c, "description": "d",
            "repository": {"stargazers_count": 1, "pushed_at": "2026-12-01T00:00:00Z"}} for n, c in (found or [[]])[0]]).encode())
    def log_message(self, *args): pass
server = http.server.HTTPServer(("127.0.0.1", 0), Index)
print(server.server_port, flush=True)
server.serve_forever()
PY
python3 "${work}/index.py" > "${work}/port" & index=$!
trap 'kill "${index}" 2>/dev/null; rm -rf "${work}"' EXIT
for _ in $(seq 50); do [[ -s "${work}/port" ]] && break; sleep 0.1; done
port="$(cat "${work}/port")"
export SURVEY_LIST_INDEX="http://127.0.0.1:${port}"
lists() { python3 "${search}" --wait 0 --pause 0 --log "${work}/lists" "$@" 2>&1; }
out="$(lists --lists https://github.com/acme/tool 'log viewer')"; rc=$?
is "lists by a project and by words" "${rc}" 0
has "the shorter list comes first" "$(grep -m1 '^lists/' <<<"${out}")" $'lists/small\t40'
has "words search GitHub for awesome lists" "$(cat "${GH_LOG}")" "q=awesome log viewer"
has "and say what found them" "${out}" "words: log viewer"
out="$(lists --lists acme/tool acme/sister)"
has "a list that two projects share comes before a shorter one" "$(grep -m1 '^lists/' <<<"${out}")" $'lists/long\t900'
out="$(lists --lists acme/unheard)"; rc=$?
is "a project that the index does not know is no failure" "${rc}" 0
has "and is said" "${out}" "the index does not know it"
out="$(lists --lists acme/broken)"; rc=$?
is "an index that fails is no empty answer" "${rc}" 2
has "the log of refused requests" "$(cat "${work}/lists/queries.tsv")" "REFUSED"
lists --lists 'viewer updated:>2026-01-01' >/dev/null; rc=$?
is "a wrong qualifier is refused here too" "${rc}" 1
lists 'first words' >/dev/null
out="$(lists --read-list lists/small)"; rc=$?
is "reading a list" "${rc}" 0
has "what the log held is counted" "${out}" "3 repositories linked, 1 seen before, 2 new"
has "what is new is shown with its list" "${out}" $'near/one\t4\t2026-01-02\t\tn\tlist lists/small'
has "what is gone is counted" "${out}" "1 new, 1 gone"
hasnt "what was seen is not shown" "${out}" $'acme/alpha\t'
has "it is in the log afterwards" "$(lists --read-list lists/small)" "2 seen before, 1 new"
has "a list that is cut says so" "$(lists --read-list lists/big)" "3 links were NOT read"
lists --read-list 'two words' >/dev/null; rc=$?
is "a list needs an owner and a name" "${rc}" 1
lists --lists acme/tool --around acme/tool >/dev/null; rc=$?
is "two modes at a time are a mistake" "${rc}" 2

echo "the READMEs of the log"
mkdir "${work}/texts"
{ printf 'repository\tstars\tcreated\tpushed\tdescription\tquery\n'
  for name in alpha quoted index gone bare secret; do printf 'acme/%s\t3\t2026-11-02\t\tA store\tq\n' "${name}"; done; } > "${work}/texts/hits.tsv"
texts() { python3 "${search}" --pause 0 --log "${work}/texts" "$@" 2>&1; }
has "a log without READMEs says so" "$(texts --saved --readme quote)" "6 repositories have no README on disk, so they were NOT searched"
out="$(DOWN=1 texts --readmes)"; rc=$?
is "a server that fails is no empty README" "${rc}" 2
has "each refused one is named" "${out}" $'REFUSED\tacme/alpha'
out="$(HALF=1 texts --readmes --match alpha)"
has "--match fetches only those rows" "${out}" "1 in the log, 0 on disk, 1 to fetch"
printf '{"repository": "acme/cut' >> "${work}/texts/readmes.jsonl"
out="$(HALF=1 texts --readmes)"; rc=$?
is "a batch that is too big is cut" "${rc}" 0
has "what is on disk is not fetched again" "${out}" "6 in the log, 1 on disk, 5 to fetch"
has "one without a README is counted" "${out}" "5 fetched, 3 of them without a README"
has "a half-written line costs nothing else" "$(texts --readmes)" "6 on disk, 0 to fetch"
mkdir "${work}/slow"
cp "${work}/texts/hits.tsv" "${work}/slow/"
has "a long run shows how far it is" "$(SURVEY_PROGRESS=0 python3 "${search}" --log "${work}/slow" --readmes 2>&1)" "6 of 6"
: > "${GH_LOG}"
out="$(texts --saved --readme 'exact quote' 'no api key')"; rc=$?
is "filtering the READMEs" "${rc}" 0
has "a match with its license and state" "${out}" $'acme/alpha\t3\t2026-11-02\tMIT\tARCHIVED\tA store'
has "and the line that matched" "${out}" "exact quote: Keeps the exact quote."
hasnt "without control characters" "${out}" $'\x1b'
hasnt "each pattern has to match" "${out}" "acme/quoted"
hasnt "a private one is never kept" "$(cat "${work}/texts/readmes.jsonl")" "exact quote, no API key\"}"
has "a list is counted and not shown" "${out}" "6 READMEs searched, 1 match, 1 shown; 1 more are lists"
is "filtering sends no request" "$(wc -l < "${GH_LOG}" | tr -d ' ')" 0
texts --readme quote 'a query' >/dev/null; rc=$?
is "--readme without --saved is a mistake" "${rc}" 2
texts --readmes --saved >/dev/null; rc=$?
is "--readmes with another mode is a mistake" "${rc}" 2

echo "the READMEs, sorted by needs"
mkdir "${work}/rank"
python3 - "${work}/rank" <<'PY'
import json, sys
long_line = "filler " * 80 + "keeps every receipt"
rows = {"acme/both": ("x", "Lends tools to members.\n\nShows overdue loans."), "acme/lends": ("x", "Lends tools to members."),
        "acme/other": ("x", "A music player. \x1b[31m"), "acme/silent": ("Shows overdue loans", None),
        "acme/late": ("x", long_line), "acme/deep": ("x", "filler words\n" * 900 + "zebra"),
        "acme/list": ("x", "overdue loans " + " ".join("https://github.com/o/r%d" % i for i in range(101)))}
with open(sys.argv[1] + "/hits.tsv", "w") as hits, open(sys.argv[1] + "/readmes.jsonl", "w") as texts:
    hits.write("repository\tstars\tcreated\tpushed\tdescription\tquery\n")
    for name, (description, text) in rows.items():
        hits.write("%s\t3\t2026-11-02\t\t%s\tq\n" % (name, description))
        if text is not None:
            texts.write(json.dumps({"repository": name, "license": "MIT", "archived": False, "text": text}) + "\n")
PY
ranked() { python3 "${search}" --log "${work}/rank" --saved "$@" 2>&1; }
: > "${GH_LOG}"
out="$(ranked --rank 'lends tools to a member' 'shows what is overdue')"; rc=$?
is "sorting by needs" "${rc}" 0
has "what fits two needs comes first" "$(head -1 <<<"${out}")" $'acme/both\t3\t2026-11-02\tMIT'
has "one without a README counts by its description" "${out}" $'acme/silent\t3\t2026-11-02\tno README on disk'
has "and is counted" "${out}" "1 repositories have no README on disk, so only their description counted"
has "the place and the line that fits" "${out}" "place 1 for"
hasnt "what fits no need is not shown" "${out}" "acme/other"
hasnt "a list is not sorted" "${out}" $'acme/list\t'
has "but counted" "${out}" "1 more are lists"
is "sorting sends no request" "$(wc -l < "${GH_LOG}" | tr -d ' ')" 0
has "a long line is read to its end" "$(ranked --rank receipt)" "acme/late"
hasnt "only the start of a README is read" "$(ranked --rank zebra)" "acme/deep"
has "marks in a need are no commands" "$(ranked --rank 'overdue" OR (NEAR* -x')" "acme/both"
out="$(ranked --rank 'what is the' 'overdue')"; rc=$?
has "a need without a word is said" "${out}" "no word to search for in: what is the"
has "--show cuts the rows" "$(ranked --show 1 --rank overdue)" "1 shown"
echo 'https://github.com/acme/both' > "${work}/rank/doc.md"
hasnt "--except leaves out what is named" "$(ranked --except "${work}/rank/doc.md" --rank overdue)" $'acme/both\t'
python3 "${search}" --log "${work}/rank" --rank overdue >/dev/null 2>&1; rc=$?
is "--rank without --saved is a mistake" "${rc}" 2
ranked --rank overdue --readme overdue >/dev/null; rc=$?
is "--rank with --readme is a mistake" "${rc}" 2

printf '\n%d passed, %d failed\n' "${pass}" "${fail}"
[[ "${fail}" -eq 0 ]]
