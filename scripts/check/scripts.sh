#!/usr/bin/env bash
# Check the code that ships inside skills, and the repository's own scripts:
# ShellCheck every shell script, compile every Python script, and run each
# skill's shell tests (skills/<name>/scripts/tests/*.sh) and the tests of the
# checks themselves (scripts/check/tests/*.sh).
# Usage: scripts/check/scripts.sh
# Exit codes: 0 every check passes, 1 a check fails or shellcheck is missing.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
fail=0

command -v shellcheck >/dev/null || {
    echo "shellcheck not found: install it, see https://github.com/koalaman/shellcheck#installing" >&2
    exit 1
}

# No mapfile and no empty-array expansion: macOS ships bash 3.2.
sh_count=0
while IFS= read -r sh; do
    sh_count=$((sh_count + 1))
    shellcheck "$sh" || fail=1
done < <(find scripts skills -type f -name '*.sh' | sort)

py_count=0
while IFS= read -r py; do
    py_count=$((py_count + 1))
    # Compile in memory: py_compile would write __pycache__ into the skill.
    python3 -c 'import sys; compile(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1], "exec")' "$py" ||
        { echo "error: $py does not compile" >&2; fail=1; }
done < <(find scripts skills -type f -name '*.py' | sort)

shopt -s nullglob
for test in scripts/check/tests/*.sh skills/*/scripts/tests/*.sh; do
    echo "run $test"
    bash "$test" || { echo "error: $test failed" >&2; fail=1; }
done

if (( fail == 0 )); then
    echo "scripts: $sh_count shell and $py_count Python files pass"
fi
exit "$fail"
