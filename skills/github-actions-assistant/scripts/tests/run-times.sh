#!/usr/bin/env bash
# Tests for scripts/run-times.py, offline: the runs and jobs are made here and
# read with --from, so gh and the network are not needed.
set -euo pipefail

script="$(cd "$(dirname "$0")/.." && pwd)/run-times.py"
work="$(mktemp -d "${TMPDIR:-/tmp}/run-times.XXXXXX")"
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

# Three green first attempts, one re-run, and one run with a cancelled job.
# "lint" runs 30 s, 40 s and 50 s. "test" waits 5 minutes for a runner once,
# runs 9 to 17 minutes and always ends last.
data="$work/data"
mkdir -p "$data"
cat >"$data/runs.json" <<'JSON'
[
 {"id": 1, "conclusion": "success", "run_attempt": 1, "run_started_at": "2026-01-01T10:00:00Z"},
 {"id": 2, "conclusion": "success", "run_attempt": 1, "run_started_at": "2026-01-02T10:00:00Z"},
 {"id": 3, "conclusion": "success", "run_attempt": 1, "run_started_at": "2026-01-03T10:00:00Z"},
 {"id": 4, "conclusion": "success", "run_attempt": 2, "run_started_at": "2026-01-04T10:00:00Z"},
 {"id": 5, "conclusion": "failure", "run_attempt": 1, "run_started_at": "2026-01-05T10:00:00Z"}
]
JSON
job() { # NAME CONCLUSION CREATED STARTED COMPLETED [STEPS]
    printf '{"name": "%s", "conclusion": "%s", "labels": ["ubuntu-latest"], "created_at": "%s", "started_at": "%s", "completed_at": "%s", "steps": %s}' \
        "$1" "$2" "$3" "$4" "$5" "${6:-[]}"
}
steps='[{"name": "Set up job", "conclusion": "success", "started_at": "2026-01-01T10:00:10Z", "completed_at": "2026-01-01T10:00:12Z"}, {"name": "Run the tests", "conclusion": "success", "started_at": "2026-01-01T10:00:12Z", "completed_at": "2026-01-01T10:09:10Z"}]'
printf '[%s, %s]\n' \
    "$(job lint success 2026-01-01T10:00:00Z 2026-01-01T10:00:05Z 2026-01-01T10:00:35Z)" \
    "$(job test success 2026-01-01T10:00:00Z 2026-01-01T10:00:10Z 2026-01-01T10:09:10Z "$steps")" \
    >"$data/jobs-1.json"
printf '[%s, %s]\n' \
    "$(job lint success 2026-01-02T10:00:00Z 2026-01-02T10:00:05Z 2026-01-02T10:00:45Z)" \
    "$(job test success 2026-01-02T10:00:00Z 2026-01-02T10:05:00Z 2026-01-02T10:18:00Z)" \
    >"$data/jobs-2.json"
printf '[%s, %s]\n' \
    "$(job lint success 2026-01-03T10:00:00Z 2026-01-03T10:00:05Z 2026-01-03T10:00:55Z)" \
    "$(job test success 2026-01-03T10:00:00Z 2026-01-03T10:00:10Z 2026-01-03T10:17:10Z)" \
    >"$data/jobs-3.json"
printf '[%s]\n' \
    "$(job test success 2026-01-04T10:00:00Z 2026-01-04T10:00:10Z 2026-01-04T10:01:10Z)" \
    >"$data/jobs-4.json"
printf '[%s, %s]\n' \
    "$(job lint success 2026-01-05T10:00:00Z 2026-01-05T10:00:05Z 2026-01-05T10:00:45Z)" \
    "$(job test cancelled 2026-01-05T10:00:00Z 2026-01-05T10:00:10Z 2026-01-05T10:00:20Z)" \
    >"$data/jobs-5.json"

# 1. The table: medians with their range, the re-run left out, the note on few runs.
run --from "$data"
check "table" 0 "$code" "$out" \
    'Runs read: 5 \(1 failure, 4 success\)' \
    'Left out: 1 with a second attempt' \
    'Whole run.*17m10s \(9m10s to 18m00s\)' \
    'Fewer than 5 says little' \
    '^lint +5s \(5s to 5s\) +40s \(30s to 50s\) +1 +- +-$' \
    '^test +10s \(10s to 5m00s\) +13m00s \(9m00s to 17m00s\) +13 +3 +1 cancelled$'

# 2. The cancelled job is counted and kept out of the times: its 10 seconds
#    would have been the lowest run time of "test".
absent "cancelled is no duration" "$out" '^test .*\(10s to 17m00s\)'

# 3. The re-run is kept out: its 1 minute would have been the lowest too.
absent "re-run is no sample" "$out" '1m00s to 17m00s'

# 4. Steps of one job.
run --from "$data" --steps test
check "steps" 0 "$code" "$out" \
    "Steps of 'test'" \
    'Set up job +2s \(1 run\)' \
    'Run the tests +8m58s \(1 run\)'

# 5. A job name that no run has.
run --from "$data" --steps nothing
check "unknown job" 0 "$code" "$out" "No green run has a job named 'nothing'"

# 6. JSON holds the same numbers.
run --from "$data" --json
check "json" 0 "$code" "$out" '"reruns_left_out": 1' '"ended_last": 3' '"median": 780'

# 7. Wrong arguments end with 2 and name the fault.
run
check "no workflow" 2 "$code" "$out" '--workflow is needed'
run --from "$data" --save "$work/out"
check "save with from" 2 "$code" "$out" 'do not go together'
run --workflow ci.yml --limit 0
check "limit" 2 "$code" "$out" '--limit is 1 to 100'

# 8. Nothing to measure ends with 1.
mkdir -p "$work/empty"
echo '[]' >"$work/empty/runs.json"
run --from "$work/empty"
check "no runs" 1 "$code" "$out" 'no completed run matches'

# 9. Help names what the script changes.
run --help
check "help" 0 "$code" "$out" 'changes' 'nothing on GitHub'

# 10. The history of one job. Run 6 was started again: "test" failed in the
#     first attempt and passed in the second. Run 7 failed once and stayed red.
hist="$work/hist"
mkdir -p "$hist"
cat >"$hist/runs.json" <<'JSON'
[
 {"id": 6, "conclusion": "success", "run_attempt": 2, "run_started_at": "2026-02-01T10:00:00Z", "head_sha": "aaaaaaaa11111111", "event": "pull_request", "head_branch": "fix"},
 {"id": 7, "conclusion": "failure", "run_attempt": 1, "run_started_at": "2026-02-02T10:00:00Z", "head_sha": "bbbbbbbb22222222", "event": "push", "head_branch": "main"},
 {"id": 8, "conclusion": "success", "run_attempt": 2, "run_started_at": "2026-02-03T10:00:00Z", "head_sha": "cccccccc33333333", "event": "push", "head_branch": "main"}
]
JSON
tried() { # NAME CONCLUSION ATTEMPT FAILED-STEP
    printf '{"name": "%s", "conclusion": "%s", "run_attempt": %s, "html_url": "https://example.invalid/job", "steps": [{"name": "Set up job", "conclusion": "success"}, {"name": "%s", "conclusion": "%s"}]}' \
        "$1" "$2" "$3" "$4" "$2"
}
printf '[%s]\n' "$(tried test success 2 "Run the tests")" >"$hist/jobs-6.json"
printf '[%s, %s, %s]\n' \
    "$(tried test failure 1 "Run the tests")" \
    "$(tried lint success 1 "Lint")" \
    "$(tried test success 2 "Run the tests")" >"$hist/attempts-6.json"
printf '[%s]\n' "$(tried test failure 1 "Build")" >"$hist/jobs-7.json"
# Run 8 was started again, and its earlier attempts were not saved.
printf '[%s]\n' "$(tried test success 2 "Run the tests")" >"$hist/jobs-8.json"

run --from "$hist" --failures test
check "failures of a job" 0 "$code" "$out" \
    "'test' failed 2 time" \
    'aaaaaaaa  pull_request on fix  attempt 1, passed in attempt 2' \
    'failed at: Run the tests' \
    'bbbbbbbb  push on main  attempt 1$' \
    'failed at: Build' \
    '1 of 2 passed in a later attempt' \
    'for 1 run\(s\) that were started again, only the last attempt is known'

# 11. A job that never failed is no proof that it catches nothing.
run --from "$hist" --failures lint
check "no failure" 0 "$code" "$out" "'lint' failed 0 time" 'no proof'

# 12. Jobs that went from red to green on one commit.
run --from "$hist" --reruns
check "reruns" 0 "$code" "$out" \
    'Runs read: 3, 2 started again' \
    'test: 1 time' \
    '1 at: Run the tests'
absent "a failure that stayed red is no flip" "$out" 'Build'

# 13. No flip at all, and the two modes do not go together.
run --from "$data" --reruns
check "no reruns" 0 "$code" "$out" 'No job failed and then passed'
run --from "$data" --reruns --failures test
check "both modes" 2 "$code" "$out" 'do not go together'

echo "run-times: $passed passed, $failed failed"
[ "$failed" -eq 0 ]
