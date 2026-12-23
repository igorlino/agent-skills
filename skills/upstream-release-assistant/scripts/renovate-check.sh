#!/usr/bin/env bash
# Dry run of Renovate on the repository in the current directory: validate its config, and
# show for each tool version marked with a `# renovate:` comment what Renovate found and
# what it would propose. It opens no branch and no pull request, and changes no file there.
#
# Renovate reads the list of files from git, so a new file must be staged (`git add`)
# before the run sees it; it reads the content from the working tree.
#
# Renovate asks for a GitHub token even to read public releases. Give it one with no
# repository access and no permissions in RENOVATE_GITHUB_COM_TOKEN: this script reads no
# secret store, and such a token can do nothing but read public data.
#
# Renovate is installed with npm, without install scripts, into a new temporary directory of
# about 350 MB. It is removed at the end; set RENOVATE_CHECK_KEEP=1 to keep it and its logs.
# Needs Node.js with npm, git, python3 and the network.
# Usage: renovate-check.sh [Renovate version]
# Exit codes: 0 every marked version was found and looked up, 1 one was not or the
# config is invalid, 2 a tool or the token is missing, or the install failed.
# A version whose lookup failed, as with a token GitHub refuses, shows "NOT LOOKED UP".
set -euo pipefail

version="${1:-45.49.8}" # the release this script was tested with
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "error: give a Renovate version such as 45.49.8" >&2; exit 2; }

for tool in npm node git python3; do
    command -v "$tool" >/dev/null || { echo "error: $tool not found" >&2; exit 2; }
done
here="$(cd "$(dirname "$0")" && pwd)"
root="$(git rev-parse --show-toplevel)" || { echo "error: run it inside a git repository" >&2; exit 2; }
cd "$root"

config=""
for name in renovate.json .github/renovate.json; do
    if [[ -f "$name" ]]; then config="$name"; break; fi
done
[[ -n "$config" ]] || { echo "error: no renovate.json and no .github/renovate.json here" >&2; exit 1; }
git ls-files --error-unmatch "$config" >/dev/null 2>&1 || {
    echo "error: $config is not tracked by git: stage it first, Renovate lists files with git" >&2
    exit 1
}
[[ -n "${RENOVATE_GITHUB_COM_TOKEN:-}" ]] || {
    echo "error: RENOVATE_GITHUB_COM_TOKEN is not set: Renovate reads no GitHub release without a token" >&2
    echo "       create a fine-grained token with no repository access and no permissions" >&2
    exit 2
}

work="$(mktemp -d "${TMPDIR:-/tmp}/renovate-check.XXXXXX")"
cleanup() {
    if [[ -n "${RENOVATE_CHECK_KEEP:-}" ]]; then
        echo "Kept: $work"
    elif [[ -d "$work" && "$work" == */renovate-check.* ]]; then
        rm -rf -- "$work"
    fi
}
trap cleanup EXIT
echo "Installing Renovate $version into $work"
npm install --silent --no-fund --no-audit --ignore-scripts --prefix "$work" "renovate@$version" >/dev/null ||
    { echo "error: npm could not install Renovate $version (its package.json names the Node.js it needs)" >&2; exit 2; }
bin="$work/node_modules/.bin"

# --no-global: a file given by name is otherwise read as a global config, and settings that
# a repository may not use pass. --strict: a replaced setting is an error too.
# Without install scripts the optional RE2 module is not built, and Renovate says so on every
# run before it falls back to RegExp: keep that out of the output.
"$bin/renovate-config-validator" --strict --no-global "$config" >"$work/validate.log" 2>&1 || {
    cat "$work/validate.log" >&2
    echo "error: $config is not valid, or uses a setting Renovate has replaced" >&2
    exit 1
}
echo "$config is valid"

LOG_LEVEL=warn RENOVATE_CACHE_DIR="$work/cache" RENOVATE_BASE_DIR="$work/base" \
    "$bin/renovate" --platform=local --report-type=file --report-path="$work/report.json" \
    >"$work/renovate.log" 2>&1 ||
    { cat "$work/renovate.log" >&2; echo "error: Renovate failed" >&2; exit 1; }

# -I: nothing in the checked repository can stand in for a Python module.
python3 -I - "$work/report.json" "$here" <<'PY'
import json
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, sys.argv[2])
import pins

report = json.load(open(sys.argv[1], encoding="utf-8"))
found, errors = pins.parse(pins.tree())
markers = sum(1 for pin in found if pin.kind == "version") + sum(1 for e in errors if "'# renovate:' comment" in e)
repo = next(iter(report["repositories"].values()))
rows, others = [], {}
marked = actions = bad = 0
for manager, files in (repo.get("packageFiles") or {}).items():
    for package_file in files:
        for dep in package_file.get("deps", []):
            update = (dep.get("updates") or [{}])[0]
            skip = dep.get("skipReason", "")
            if manager not in ("regex", "github-actions"):
                # Packages of a manifest: counted, not listed.
                count = others.setdefault(manager, [0, 0])
                count[0] += 1
                count[1] += 1 if update and not update.get("pendingChecks") else 0
                continue
            if manager == "regex":
                marked += 1
            elif skip == "disabled" or dep.get("depType") == "github-runner":
                continue  # an action or a runner that the config does not track
            else:
                actions += 1
            failed = [w.get("message", "") for w in dep.get("warnings") or [] if "ailed to look up" in w.get("message", "")]
            if skip or failed:
                bad += 1
            proposed = update.get("newVersion", "")
            if proposed:
                proposed += " (%s days old" % update.get("newVersionAgeInDays", "?")
                proposed += ", breaking)" if update.get("isBreaking") else ")"
            pending = update.get("pendingVersions") or []
            if update.get("pendingChecks"):
                # Every newer release is still inside minimumReleaseAge.
                pending = pending or [update["newVersion"]]
                proposed = "nothing yet"
            rows.append((
                dep.get("depName", "?"),
                dep.get("currentValue") or "?",
                "SKIPPED: " + skip if skip else "NOT LOOKED UP" if failed else (proposed or "up to date"),
                (pending[-1] + (" and %d older" % (len(pending) - 1) if len(pending) > 1 else "")) if pending else "-",
                package_file.get("packageFile", "?"),
            ))
head = ("TOOL", "PINNED", "RENOVATE WOULD PROPOSE", "WAITING", "FILE")
widths = [max(len(r[i]) for r in rows + [head]) for i in range(5)]
for r in [head] + sorted(rows):
    print("  ".join(c.ljust(w) for c, w in zip(r, widths)).rstrip())
for manager, (total, updates) in sorted(others.items()):
    print("%s: %d dependencies, %d with an update" % (manager, total, updates))
print()
for problem in repo.get("problems") or []:
    print("problem: %s" % problem.get("msg") or problem.get("message", problem))
    bad += 1
if marked != markers:
    print("error: %d '# renovate:' comments, but Renovate found %d versions: a comment does not match the "
          "pattern in the config, or the config and the \"files\" setting name different files" % (markers, marked))
    bad += 1
if bad:
    sys.exit(1)
print("%d marked versions and %d actions found and looked up" % (marked, actions))
PY
