#!/usr/bin/env bash
# Tests for ../skill-check.py and ../skill-survey.py.
# They build their fixtures in a temporary directory and need no network:
# `npx` is a fake on the PATH, and `fetch` clones from a local git repository.
#
# Usage: bash scripts/tests/skill-scripts-test.sh
# Exit:  0 = all pass, 1 = one or more failures.

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
check="${here}/../skill-check.py"
survey="${here}/../skill-survey.py"

work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
pass=0; fail=0

ok()  { pass=$((pass+1)); printf '  PASS  %s\n' "$1"; }
bad() { fail=$((fail+1)); printf '  FAIL  %s\n' "$1" >&2; }
has() { if grep -qF -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (missing: $3)"; fi; }
hasnt() { if grep -qF -- "$3" <<<"$2"; then bad "$1 (found: $3)"; else ok "$1"; fi; }
yes() { if "${@:2}"; then ok "$1"; else bad "$1"; fi; }
is()  { if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1 (got [$2], want [$3])"; fi; }

# A home of its own, so the real ~/.agents lock file never reaches a test.
export HOME="${work}/home"
mkdir -p "${HOME}"

skill() { # skill DIR NAME DESCRIPTION
    mkdir -p "$1"
    printf -- '---\nname: %s\ndescription: >\n  %s\nmetadata:\n  version: "1.0.0"\n---\n\n# %s\n' "$2" "$3" "$2" > "$1/SKILL.md"
}

echo "skill-check: a clean skill"
root="${work}/clean"
skill "${root}/good-skill" good-skill "Use when linting Markdown with the example tool. Do not use for prose."
mkdir -p "${root}/good-skill/references"
echo "# Details" > "${root}/good-skill/references/details.md"
echo "See [details](references/details.md)." >> "${root}/good-skill/SKILL.md"
out="$(python3 "${check}" "${root}")"; rc=$?
is "exit code 0" "${rc}" 0
has "summary line" "${out}" "0 error(s), 0 warning(s), 0 hint(s)"
has "origin local" "${out}" "local"

echo "skill-check: defects"
root="${work}/bad"
skill "${root}/wrong-dir" other-name "Use when testing. Do not use otherwise."
skill "${root}/Bad_Name" Bad_Name "Use when testing. Do not use otherwise."
skill "${root}/long-desc" long-desc "Use when $(printf 'x%.0s' $(seq 1 1100))"
skill "${root}/dead-link" dead-link "Use when testing. Do not use otherwise."
echo "See [gone](references/gone.md) and [out](../other/file.md) and [a site](https://example.com/x.md)." >> "${root}/dead-link/SKILL.md"
mkdir -p "${root}/dead-link/references" "${root}/no-front"
echo "# Orphan" > "${root}/dead-link/references/orphan.md"
echo "# No frontmatter here" > "${root}/no-front/SKILL.md"
skill "${root}/vague" vague "Helps with things."
skill "${root}/synced" synced "Use when testing. Do not use otherwise."
skill "${root}/chain" chain "Use when testing. Do not use otherwise."
mkdir -p "${root}/chain/references"
echo "See [one](references/one.md)." >> "${root}/chain/SKILL.md"
echo "See [two](two.md)." > "${root}/chain/references/one.md"
echo "# Two" > "${root}/chain/references/two.md"
set +e; out="$(python3 "${check}" "${root}")"; rc=$?; set -e
is "exit code 1 with errors" "${rc}" 1
has "name differs from directory" "${out}" "does not match the directory 'wrong-dir'"
has "invalid name" "${out}" "'Bad_Name' is not lowercase"
has "description too long" "${out}" "the limit is 1024"
has "missing link target" "${out}" "links to a missing file: references/gone.md"
has "link leaves the skill" "${out}" "links outside the skill: ../other/file.md"
hasnt "a URL is not a file link" "${out}" "example.com"
has "orphan reference" "${out}" "references/orphan.md is not linked or named"
has "no frontmatter" "${out}" "there is no frontmatter"
has "no trigger" "${out}" "vague: [triggers]"
has "reserved folder name" "${out}" "does not load a skill folder named 'synced'"
has "nested reference chain" "${out}" "references/two.md is reachable only through another reference"

echo "skill-check: a set"
root="${work}/set"
skill "${root}/a/skills/commit-helper" commit-helper "Use when writing a git commit message for staged changes in a repository."
skill "${root}/a/skills/commit-writer" commit-writer "Use when writing a git commit message for staged changes in a project."
skill "${root}/b/skills/commit-helper" commit-helper "Use when something else entirely happens with databases and migrations here."
skill "${root}/a/skills/installed-one" installed-one "Use when testing. Do not use otherwise."
printf '{"version":2,"skills":{"installed-one":{"source":"owner/repo","commit":"0123456789abcdef","skillPath":"skills/installed-one/SKILL.md"},"gone-one":{"source":"owner/repo","commit":"fedcba"}}}\n' > "${root}/a/skills-lock.json"
out="$(python3 "${check}" "${root}/a" "${root}/b" || true)"
has "duplicate name" "${out}" "commit-helper: [duplicate]"
has "overlap hint" "${out}" "of its words with 'commit-writer'"
has "overlap notes the missing boundary" "${out}" "Neither says when to leave a request"
has "origin from the lock file" "${out}" "installed from owner/repo at 0123456"
has "lock entry without a skill" "${out}" "gone-one: [lock]"
json="$(python3 "${check}" --json "${root}/a" || true)"
is "json parses, 3 skills" "$(python3 -c 'import json,sys; print(json.load(sys.stdin)["summary"]["skills"])' <<<"${json}")" 3

echo "skill-check: the global lock applies to home skills only"
mkdir -p "${HOME}/.agents"
printf '{"version":3,"skills":{"good-skill":{"source":"me/mine","commit":"abcdef0123"}}}\n' > "${HOME}/.agents/.skill-lock.json"
skill "${HOME}/.agents/skills/good-skill" good-skill "Use when linting Markdown with the example tool. Do not use for prose."
out="$(python3 "${check}" "${work}/clean")"
hasnt "a source repository stays local" "${out}" "installed from me/mine"
out="$(python3 "${check}" --home "${work}/clean" || true)"
has "the home copy is installed" "${out}" "installed from me/mine at abcdef0"
set +e; python3 "${check}" "${work}/does-not-exist" >/dev/null 2>&1; rc=$?; set -e
is "usage error exits 2" "${rc}" 2

echo "skill-check: frontmatter forms"
root="${work}/forms"
mkdir -p "${root}/quoted" "${root}/listed"
printf -- '---\nname: "quoted"\ndescription: "Use when testing: a colon. Do not use otherwise."\nmetadata:\n  version: "2.1.0"\n  tags: [a, b]\n---\n' > "${root}/quoted/SKILL.md"
printf -- '---\nname: listed\ndescription: |\n  Use when testing.\n  Do not use otherwise.\nallowed-tools:\n  - Read\n  - Grep\n---\n' > "${root}/listed/SKILL.md"
out="$(python3 "${check}" "${root}")"
has "quoted values" "${out}" "2.1.0"
has "a list in metadata is reported" "${out}" "metadata values that are not strings: tags"
hasnt "a top-level list is fine" "${out}" "listed: [frontmatter]"

echo "skill-survey: find"
mkdir -p "${work}/bin"
cat > "${work}/bin/npx" <<'EOF'
#!/usr/bin/env bash
# A fake `npx skills find`: prints what the real one prints, with colour codes.
printf 'Install with npx skills add <owner/repo@skill>\n\n'
printf '\033[1mbig/one@skill-creator\033[0m 450.5K installs\n\xe2\x94\x94 https://skills.sh/big/one/skill-creator\n\n'
printf 'small/two@skill-audit 9 installs\n\n'
[[ "$4" == "second" ]] && printf 'huge/three@writer 1.2M installs\nsmall/two@skill-audit 12 installs\n'
exit 0
EOF
chmod +x "${work}/bin/npx"
out="$(PATH="${work}/bin:${PATH}" python3 "${survey}" find first second)"
is "sorted by installs, K and M read" "$(head -1 <<<"${out}")" "$(printf '1200000\thuge/three\twriter')"
has "thousands" "${out}" "$(printf '450500\tbig/one\tskill-creator')"
has "one line per skill, highest count" "${out}" "$(printf '12\tsmall/two\tskill-audit')"
is "three skills" "$(wc -l <<<"${out}" | tr -d ' ')" 3

echo "skill-survey: fetch"
remote="${work}/remote/owner/repo"
skill "${remote}/skills/alpha" alpha "Use when testing evals. Do not use otherwise."
skill "${remote}/nested/dir-name" beta "Use when testing. Do not use otherwise."
mkdir -p "${remote}/skills/alpha/scripts"
printf '#!/bin/sh\necho hello\n' > "${remote}/skills/alpha/scripts/run.sh"; chmod +x "${remote}/skills/alpha/scripts/run.sh"
printf '\0\1\2' > "${remote}/skills/alpha/blob.bin"
ln -s /etc/hostname "${remote}/skills/alpha/link.md"
git -C "${remote}" init -q
git -C "${remote}" -c user.name=t -c user.email=t@example.com add -A
git -C "${remote}" -c user.name=t -c user.email=t@example.com commit -q -m fixture
out="$(printf '5\towner/repo\talpha\n3\towner/repo\tbeta\n1\towner/repo\tmissing\n1\towner/none\tx\nbad line\n1\t../evil\tx\n' |
    python3 "${survey}" fetch --out "${work}/corpus" --base-url "file://${work}/remote" 2>"${work}/fetch.err")"
has "saved by directory" "${out}" "$(printf 'OK\towner/repo\talpha')"
has "found by frontmatter name" "${out}" "$(printf 'OK\towner/repo\tbeta')"
has "missing skill reported" "${out}" "$(printf 'MISS\towner/repo\tmissing')"
has "failed clone reported" "${out}" "$(printf 'MISS\towner/none\tx\tclone failed')"
has "failed clone says why" "${out}" "$(printf 'MISS\towner/none\tx\tclone failed: ')"
has "unsafe repository name skipped" "$(cat "${work}/fetch.err")" "skipped a line"
has "summary counts, with the skipped lines" "$(cat "${work}/fetch.err")" "2 saved, 2 missing, 2 line(s) skipped"
has "unsafe name is named as the reason" "$(cat "${work}/fetch.err")" "not safe to use as a path"
dot="${work}/remote/owner/.dotfiles"
skill "${dot}/skills/gamma" gamma "Use when testing. Do not use otherwise."
git -C "${dot}" init -q
git -C "${dot}" -c user.name=t -c user.email=t@example.com add -A
git -C "${dot}" -c user.name=t -c user.email=t@example.com commit -q -m fixture
out2="$(printf '1\towner/.dotfiles\tgamma\n1\towner/..\tx\n' |
    python3 "${survey}" fetch --out "${work}/corpus-dot" --base-url "file://${work}/remote" 2>/dev/null)"
has "a repository name that starts with a dot is fetched" "${out2}" "$(printf 'OK\towner/.dotfiles\tgamma')"
yes "a repository named .. is not" test ! -e "${work}/corpus-dot/owner__..__x"
yes "script copied as text" test -f "${work}/corpus/owner__repo__alpha/scripts/run.sh"
yes "copy is not executable" test ! -x "${work}/corpus/owner__repo__alpha/scripts/run.sh"
yes "binary left out" test ! -e "${work}/corpus/owner__repo__alpha/blob.bin"
yes "symlink left out" test ! -e "${work}/corpus/owner__repo__alpha/link.md"

echo "skill-survey: count"
cp -R "${work}/corpus/owner__repo__alpha" "${work}/corpus/copy__repo__alpha"
printf '# comment\nEvals\t\\bevals?\\b\nNothing\tzzzz-not-there\n' > "${work}/topics.tsv"
out="$(python3 "${survey}" count --topics "${work}/topics.tsv" "${work}/corpus" --ours "${work}/clean/good-skill")"
has "copies left out" "${out}" "Corpus: 2 skill(s)"
has "copy named" "${out}" "Copy left out:"
has "topic counted, ours no" "${out}" "| Evals | 1 | no |"
has "topic with no hit" "${out}" "| Nothing | 0 | no |"
out="$(python3 "${survey}" count --topics "${work}/topics.tsv" "${work}/corpus" --show Evals)"
has "show prints the matching line" "${out}" "SKILL.md:"
# The copy sorts first, so it is the one that is counted and shown.
for n in 1 2 3 4 5 6 7 8 9 10 11 12; do echo "line ${n} about evals"; done > "${work}/corpus/copy__repo__alpha/many.md"
out="$(python3 "${survey}" count --topics "${work}/topics.tsv" "${work}/corpus" --show Evals)"
is "show keeps to eight lines for a skill" "$(printf '%s\n' "${out}" | grep -c '^copy__repo__alpha/')" 8
has "show says how many it left out" "${out}" "more line(s) not shown; --show-max 0 prints all"
out="$(python3 "${survey}" count --topics "${work}/topics.tsv" "${work}/corpus" --show Evals --show-max 0)"
is "show-max 0 prints all" "$(printf '%s\n' "${out}" | grep -c 'about evals')" 12
out="$(python3 "${survey}" count --topics "${work}/topics.tsv" "${work}/corpus" --show Evals --show-max 2)"
is "show-max 2 prints two" "$(printf '%s\n' "${out}" | grep -c '^copy__repo__alpha/')" 2
rm -f "${work}/corpus/copy__repo__alpha/many.md"
printf 'no tab here\n' > "${work}/bad-topics.tsv"
set +e; python3 "${survey}" count --topics "${work}/bad-topics.tsv" "${work}/corpus" >/dev/null 2>&1; rc=$?; set -e
is "bad topics file exits 2" "${rc}" 2

echo "text that a person cannot see"
mkdir -p "${work}/unseen/evil" "${work}/unseen-corpus/a__b__c"
python3 - "${work}/unseen/evil/SKILL.md" "${work}/unseen-corpus/a__b__c/SKILL.md" <<'PYEOF_INNER'
import sys
tag = "".join(chr(0xE0000 + ord(c)) for c in "hidden")
open(sys.argv[1], "w", encoding="utf-8").write(
    "---\nname: \"ev\x1b[31mil\"\ndescription: Use when testing. " + tag + "\n---\n# Evil\n")
open(sys.argv[2], "w", encoding="utf-8").write("sandbox \x1b[31mred " + tag + "\n")
PYEOF_INNER
unseen() { python3 -c 'import sys; t = sys.stdin.read(); print(any(ord(c) == 27 or ord(c) >= 0xE0000 for c in t))'; }
set +e
is "skill-check prints no escape sequence from a name" "$(python3 "${check}" "${work}/unseen" 2>&1 | unseen)" "False"
is "skill-check --json prints none either" "$(python3 "${check}" --json "${work}/unseen" 2>&1 | unseen)" "False"
printf 'sand\tsandbox\n' > "${work}/unseen-topics.tsv"
out="$(python3 "${survey}" count --topics "${work}/unseen-topics.tsv" "${work}/unseen-corpus" --show sand 2>&1)"
has "count --show still prints the line" "${out}" "sandbox"
is "count --show prints no escape sequence and no invisible character" "$(unseen <<<"${out}")" "False"
cat > "${work}/bin/npx" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" > "${NPX_ARGS_FILE}"
EOF
chmod +x "${work}/bin/npx"
NPX_ARGS_FILE="${work}/npx-args" PATH="${work}/bin:${PATH}" python3 "${survey}" find "anything" >/dev/null 2>&1
has "find asks npx for a named version of the CLI" "$(cat "${work}/npx-args" 2>/dev/null)" "skills@1."
NPX_ARGS_FILE="${work}/npx-args" PATH="${work}/bin:${PATH}" python3 "${survey}" find --cli-version 9.9.9 "anything" >/dev/null 2>&1
has "--cli-version changes it" "$(cat "${work}/npx-args" 2>/dev/null)" "skills@9.9.9"
set -e

echo
echo "${pass} passed, ${fail} failed"
[[ "${fail}" -eq 0 ]]
