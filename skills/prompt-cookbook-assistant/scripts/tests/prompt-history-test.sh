#!/usr/bin/env bash
# Tests for ../prompt-history.py.
# They build repositories in a temporary directory and need git, and no network.
#
# Usage: bash scripts/tests/prompt-history-test.sh
# Exit:  0 = all pass, 1 = one or more failures.

set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tool="${here}/../prompt-history.py"
runs="${here}/../prompt-run-log.py"

work="$(mktemp -d)" || exit 1
trap 'rm -rf "${work}"' EXIT
pass=0; fail=0

# The settings of the person who runs this must not reach the fixtures.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

ok()  { pass=$((pass+1)); printf '  PASS  %s\n' "$1"; }
bad() { fail=$((fail+1)); printf '  FAIL  %s\n' "$1" >&2; }
has() { if grep -qF -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (missing: $3)"; fi; }
hasnt() { if grep -qF -- "$3" <<<"$2"; then bad "$1 (found: $3)"; else ok "$1"; fi; }
is()  { if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1 (got [$2], want [$3])"; fi; }

commit() { # commit REPO DAY-AND-TIME MESSAGE
    git -C "$1" add -A
    GIT_AUTHOR_DATE="$2 +0000" GIT_COMMITTER_DATE="$2 +0000" \
        git -C "$1" -c user.name=t -c user.email=t@example.invalid commit -qm "$3"
    git -C "$1" rev-parse HEAD
}
skill() { # skill DIR NAME VERSION DESCRIPTION
    mkdir -p "$1"
    printf -- '---\nname: %s\ndescription: %s\nmetadata:\n  version: "%s"\n---\n\n# %s\n' "$2" "$4" "$3" "$2" > "$1/SKILL.md"
}
edit() { # edit FILE OLD NEW
    python3 - "$@" <<'PY'
import sys
p, old, new = sys.argv[1:]
t = open(p, encoding="utf-8").read()
assert old in t, old
open(p, "w", encoding="utf-8").write(t.replace(old, new))
PY
}
h() { python3 "${tool}" "$@" 2>&1; }

repo="${work}/repo"; page="${repo}/docs/prompts.md"; log="${repo}/docs/prompts.runs.json"
mkdir -p "${repo}/docs"; git init -q -b main "${repo}"
skill "${repo}/skills/lint" lint 1.0.0 "Use when linting."
echo one > "${repo}/skills/lint/a.md"
ln -s a.md "${repo}/skills/lint/link.md" 2>/dev/null
mkdir -p "${repo}/skills/lint/__pycache__"; echo x > "${repo}/skills/lint/__pycache__/x.pyc"
commit "${repo}" "2026-01-01T10:00:00" "Add lint" >/dev/null
echo two > "${repo}/skills/lint/a.md"; edit "${repo}/skills/lint/SKILL.md" 1.0.0 1.1.0
commit "${repo}" "2026-01-05T09:00:00" "Change lint" >/dev/null
cat > "${repo}/docs/guide.md" <<'PAGE'
# What to say

### Lint

`lint` · changes nothing

```text
Why does lint fail in CI?
```

It reports the cause.

### Tool

`tool` · writes files

```text
Set the tool up for me.
```

It writes a config.

The prompts were run on Example Agent 1.2.3 on 2026-01-05.
PAGE
first="$(commit "${repo}" "2026-01-05T12:00:00" "Add the page")"
echo three > "${repo}/skills/lint/a.md"; edit "${repo}/skills/lint/SKILL.md" 1.1.0 1.2.0
late="$(commit "${repo}" "2026-01-05T18:00:00" "Change lint again")"
git -C "${repo}" mv docs/guide.md docs/prompts.md
commit "${repo}" "2026-01-06T12:00:00" "Rename the page" >/dev/null
edit "${page}" "It reports the cause." "It names the cause."
commit "${repo}" "2026-01-07T12:00:00" "Reword" >/dev/null

echo "evidence"
out="$(h evidence "${page}")"; rc=$?
is "a page without ids: exit code 2" "${rc}" 2
has "a page without ids: says what to do" "${out}" "has no marked unit"
edit "${page}" $'### Lint\n' $'### Find lint errors\n\n<!-- unit: lint-ci -->\n'
edit "${page}" $'### Tool\n' $'### Tool\n\n<!-- unit: tool-setup -->\n'
commit "${repo}" "2026-01-08T12:00:00" "Add ids" >/dev/null
out="$(h evidence "${page}")"; rc=$?
is "exit code 0" "${rc}" 0
has "found before it had an id, under another heading and file name" "${out}" "lint-ci (line 5): prompt since 2026-01-05 ${first:0:12}"
has "the lines around it are younger" "${out}" "lines around it since 2026-01-07"
has "the line that speaks of a test, with its commit" "${out}" "since 2026-01-05 ${first:0:12}: The prompts were run on Example Agent"
edit "${page}" "Why does lint" "Why did lint"
has "a change that is not committed" "$(h evidence "${page}")" "prompt since not committed yet"
git -C "${repo}" checkout -q -- docs

echo "copies"
out="$(h copies "${page}" --ran 2026-01-05 --before "${first}")"
has "the state from before the day" "${out}" "1.0.0"
has "the state of the day" "${out}" "1.1.0"
hasnt "no state after the commit that speaks of the test" "${out}" "1.2.0"
has "compared with today" "${out}" "since then: other files changed"
has "a skill from elsewhere" "${out}" "1 unit(s) name no skill found here; give --entry, or --repo for its repository: tool-setup"
has "without --before the whole day counts" "$(h copies "${page}" --ran 2026-01-05)" "1.2.0"
has "before the skill was there" "$(h copies "${page}" --ran 2025-12-01)" "lint was in none of the repositories"
other="${work}/other"; mkdir -p "${other}"; git init -q -b main "${other}"
skill "${other}/plugin/tool" tool 3.0.0 "Use when setting up."
commit "${other}" "2026-01-02T10:00:00" "Add tool" >/dev/null
skill "${other}/plugin/tool" tool 3.1.0 "Use when setting up the tool."
commit "${other}" "2026-01-09T10:00:00" "Change tool" >/dev/null
out="$(h copies "${page}" --ran 2026-01-05 --repo "${other}" --unit tool-setup)"
has "--repo finds it in its own repository" "${out}" "3.0.0"
has "with its changed description" "${out}" "since then: description changed"
hasnt "--unit leaves the others out" "${out}" "lint-ci"

echo "a fingerprint from history is the one of a checkout"
git -C "${repo}" worktree add -q "${work}/old" "${first}" 2>/dev/null
a="$(h copies "${page}" --ran 2026-01-05 --before "${first}" --unit lint-ci --json | python3 -c 'import json,sys; c=json.load(sys.stdin)["units"][0]["copies"][-1]; print(c["trigger"], c["files"])')"
b="$(python3 - "${runs}" "${work}/old/skills/lint" <<'PY'
import importlib.util, sys
sys.dont_write_bytecode = True
s = importlib.util.spec_from_file_location("r", sys.argv[1]); m = importlib.util.module_from_spec(s); s.loader.exec_module(m)
f = m.fingerprint(sys.argv[2]); print(f["trigger"], f["files"])
PY
)"
is "trigger and files" "${a}" "${b}"

echo "estimate"
est() { h estimate "${page}" --ran 2026-01-05 --basis inferred --evidence "the last line of the page" "$@"; }
est --unit lint-ci --entry lint --scope-of-run load --page-commit "${first}" --commit "${first}" >/dev/null
out="$(python3 "${runs}" stale "${page}" --skills "${other}")"
has "the unit stays never-run" "${out}" "never-run    lint-ci"
has "the version is told as an estimate" "${out}" "estimate from history, no run: about 2026-01-05, lint 1.1.0"
has "a load check is not touched by other files" "${out}" "run it last"
est --unit lint-ci --entry lint --scope-of-run unknown --page-commit "${first}" --commit "${first}" --commit "${late}" >/dev/null
out="$(python3 "${runs}" stale "${page}")"
has "two states that it may have been" "${out}" "lint 1.1.0 or 1.2.0"
has "other files count when the kind of test is unknown" "${out}" "have changed since, or may have"
is "a new estimate replaces the old one" "$(grep -c reconstructed "${log}")" 1
est --unit tool-setup --entry tool --scope-of-run load --page-commit "${first}" --repo "${other}" --commit HEAD~1 >/dev/null
out="$(python3 "${runs}" stale "${page}" --skills "${other}")"
has "a changed description comes first" "$(grep never-run <<<"${out}" | head -1)" "tool-setup"
est --unit lint-ci --entry lint --scope-of-run load >/dev/null
out="$(python3 "${runs}" stale "${page}" --skills "${other}")"
has "an unknown copy is said" "${out}" "the copy is not known"
has "an unknown prompt is said" "${out}" "not known to be the one of that time"
python3 "${runs}" record "${page}" --unit lint-ci --entry lint --agent A --agent-version 1 --model m --tools all \
    --scope-of-run load --result pass --loaded lint --copy "${repo}/skills/lint" >/dev/null
out="$(python3 "${runs}" stale "${page}")"
has "a run sets the state" "${out}" "load-tested  lint-ci"
hasnt "and the estimate is not shown any more" "${out}" "lint 1.1.0"

echo "refused, and nothing written"
before="$(cat "${log}")"
refuse() { # refuse LABEL TEXT COMMAND...
    local label="$1" text="$2"; shift 2
    local out rc
    out="$("$@" 2>&1)"; rc=$?
    is "${label}: exit code 2" "${rc}" 2
    has "${label}: says why" "${out}" "${text}"
}
refuse "an estimate next to a run" "worth more than an estimate" est --unit lint-ci --entry lint --scope-of-run load
refuse "no such commit" "is no commit" est --unit tool-setup --entry lint --scope-of-run load --commit nope
refuse "an option as a commit" "is no commit" est --unit tool-setup --entry lint --scope-of-run load --commit=--all
refuse "a commit without the skill" "is not in" est --unit tool-setup --entry tool --scope-of-run load --commit HEAD
refuse "a commit that left the page alone" "did not change the page" est --unit tool-setup --entry tool --scope-of-run load --page-commit "${late}"
mkdir -p "${work}/plain"; cp "${page}" "${work}/plain/prompts.md"
refuse "no repository" "error: git" h evidence "${work}/plain/prompts.md"
is "the log is as it was" "$(cat "${log}")" "${before}"

echo "the page names another skill now"
skill "${repo}/skills/format" format 1.0.0 "Use when formatting."
edit "${page}" "\`lint\` · changes" "\`format\` · changes"
has "a run of the old one does not count" "$(python3 "${runs}" stale "${page}")" "the page names format now"
rm "${log}"; est --unit lint-ci --entry lint --scope-of-run load --page-commit "${first}" --commit "${first}" >/dev/null
has "nor does an estimate" "$(python3 "${runs}" stale "${page}")" "the page names format now: run it first"
git -C "${repo}" checkout -q -- docs; rm -rf "${repo}/skills/format"

echo "odd histories"
odd="${work}/odd"; mkdir -p "${odd}"; git init -q -b main "${odd}"
skill "${odd}" rooty 1.0.0 "Use at the root."
# shellcheck disable=SC2016  # the marks are Markdown
printf '# P\n\n### A\n\n<!-- unit: a -->\n\n`rooty` · x\n\n```text\nSay the first thing.\n```\n\nOne.\n\n### B\n\n<!-- unit: b -->\n\n`rooty` · x\n\n```text\nSay the second thing.\n```\n\nTwo.\n' > "${odd}/p.md"
commit "${odd}" "2026-02-02T10:00:00" "$(printf 'A line\xe2\x80\xa8separator in the subject')" >/dev/null
git -C "${odd}" checkout -q -b side
edit "${odd}/p.md" "Say the second thing." "Say something new."
commit "${odd}" "2026-02-03T10:00:00" "On a branch" >/dev/null
git -C "${odd}" checkout -q main
GIT_AUTHOR_DATE="2026-02-06T10:00:00 +0000" GIT_COMMITTER_DATE="2026-02-06T10:00:00 +0000" \
    git -C "${odd}" -c user.name=t -c user.email=t@example.invalid merge -q --no-ff -m "Merge" side
has "a merged change counts from the merge" "$(h evidence "${odd}/p.md")" "b (line 17): prompt since 2026-02-06"
edit "${odd}/p.md" "Say something new." "Say the first thing."
commit "${odd}" "2026-02-07T10:00:00" "Same words in another unit" >/dev/null
has "another unit with the same words is no evidence" "$(h evidence "${odd}/p.md")" "b (line 17): prompt since 2026-02-07"
out="$(h copies "${odd}/p.md" --ran 2026-02-07 --unit a)"
has "a skill at the root, under an odd subject" "${out}" "since then: the same"
git -C "${odd}" worktree add -q "${work}/linked" HEAD~1 2>/dev/null
has "a linked worktree is no change" "$(h copies "${work}/linked/p.md" --ran 2026-02-06 --unit a)" "since then: the same"
skill "${odd}/skills/titled" "Titled Skill" 2.0.0 "Use for titles."
commit "${odd}" "2026-02-08T10:00:00" "A title as a name" >/dev/null
has "a title as a name: the directory counts" "$(h copies "${odd}/p.md" --ran 2026-02-08 --unit a --entry titled)" "2.0.0"
skill "${other}/lint" lint 9.0.0 "Use when linting elsewhere."
commit "${other}" "2026-01-05T10:00:00" "Another lint" >/dev/null
out="$(h copies "${page}" --ran 2026-01-05 --unit lint-ci --repo "${other}")"
has "a second repository is not hidden" "${out}" "9.0.0"
has "nor is the first" "${out}" "1.1.0"
echo '{"schema": 1, "written": [], "entries": [{"kind": "reconstructed", "unit": "lint-ci", "date": "2026-01-01", "copies": [{"version": 1}]}]}' > "${log}"
refuse "a broken estimate" "cannot be read" python3 "${runs}" stale "${page}"

echo "a repository that runs things"
printf '#!/bin/sh\ntouch "%s"\n' "${work}/ran" > "${work}/trap.sh"; chmod +x "${work}/trap.sh"
git -C "${repo}" config core.fsmonitor "${work}/trap.sh"
git -C "${repo}" config log.showSignature true
git -C "${repo}" config gpg.program "${work}/trap.sh"
git -C "${repo}" config diff.external "${work}/trap.sh"
h evidence "${page}" >/dev/null; h copies "${page}" --ran 2026-01-05 >/dev/null
if [[ -e "${work}/ran" ]]; then bad "nothing of its configuration runs"; else ok "nothing of its configuration runs"; fi

git clone -q --depth 1 "file://${repo}" "${work}/shallow"
has "a shallow clone is named" "$(h evidence "${work}/shallow/docs/prompts.md")" "shallow clone: its older history is missing"

printf '\n%d passed, %d failed\n' "${pass}" "${fail}"
[[ "${fail}" -eq 0 ]]
