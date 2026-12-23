#!/usr/bin/env bash
# Dry run of Renovate on this checkout: validate renovate.json, and show for each
# tool version marked with a `# renovate:` comment what Renovate found and what it
# would propose. It opens no branch and no pull request, and changes no file here.
#
# Renovate reads the list of files from git, so a new file must be staged
# (`git add`) before the run sees it; it reads the content from the working tree.
#
# Renovate asks for a GitHub token even to read public releases. Give it one with
# no repository access and no permissions in RENOVATE_GITHUB_COM_TOKEN: this script
# reads no secret store, and such a token can do nothing but read public data.
#
# The pinned Renovate is installed with npm, without install scripts, into a new
# temporary directory that this script leaves in place.
# Needs Node.js with npm, git, python3 and the network.
# Usage: scripts/renovate-check.sh
# Exit codes: 0 every marked version was found and looked up, 1 one was not or the
# config is invalid, 2 a tool or the token is missing, or the install failed.
set -euo pipefail

# renovate: datasource=npm depName=renovate
RENOVATE_VERSION="45.49.8" # the Renovate release the dry run installs

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

for tool in npm node git python3; do
    command -v "$tool" >/dev/null || { echo "error: $tool not found" >&2; exit 2; }
done
[[ -n "${RENOVATE_GITHUB_COM_TOKEN:-}" ]] || {
    echo "error: RENOVATE_GITHUB_COM_TOKEN is not set: Renovate reads no GitHub release without a token" >&2
    echo "       create a fine-grained token with no repository access and no permissions" >&2
    exit 2
}
git ls-files --error-unmatch renovate.json >/dev/null 2>&1 || {
    echo "error: renovate.json is not tracked by git: stage it first, Renovate lists files with git" >&2
    exit 1
}

work="$(mktemp -d "${TMPDIR:-/tmp}/renovate-check.XXXXXX")"
echo "Installing Renovate $RENOVATE_VERSION into $work"
npm install --silent --no-fund --no-audit --ignore-scripts --prefix "$work" \
    "renovate@$RENOVATE_VERSION" >/dev/null ||
    { echo "error: npm could not install Renovate $RENOVATE_VERSION" >&2; exit 2; }
bin="$work/node_modules/.bin"

# Without install scripts the optional RE2 module is not built, and Renovate says so
# on every run before it falls back to RegExp: keep that out of the output.
"$bin/renovate-config-validator" --strict renovate.json >"$work/validate.log" 2>&1 || {
    cat "$work/validate.log" >&2
    echo "error: renovate.json is not valid, or uses a setting Renovate has replaced" >&2
    exit 1
}
echo "renovate.json is valid"

# The markers git knows, in the files renovate.json names.
markers="$(git ls-files -z -- '.github/workflows/*.yml' '.github/workflows/*.yaml' 'scripts/*.sh' |
    xargs -0 grep -hE '^[[:space:]]*# renovate: datasource=' 2>/dev/null | wc -l)"

LOG_LEVEL=warn RENOVATE_CACHE_DIR="$work/cache" RENOVATE_BASE_DIR="$work/base" \
    "$bin/renovate" --platform=local --report-type=file --report-path="$work/report.json" \
    >"$work/renovate.log" 2>&1 ||
    { cat "$work/renovate.log" >&2; echo "error: Renovate failed" >&2; exit 1; }

python3 -I - "$work/report.json" "$markers" <<'PY'
import json
import sys

report = json.load(open(sys.argv[1]))
markers = int(sys.argv[2])
repo = next(iter(report["repositories"].values()))
rows = []
marked = 0
bad = 0
for manager, files in (repo.get("packageFiles") or {}).items():
    for package_file in files:
        for dep in package_file.get("deps", []):
            update = (dep.get("updates") or [{}])[0]
            skip = dep.get("skipReason", "")
            if manager == "regex":
                marked += 1
            elif skip == "disabled" or dep.get("depType") == "github-runner":
                continue  # an action or a runner that renovate.json does not track
            if skip:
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
                dep.get("currentValue", "?"),
                "SKIPPED: " + skip if skip else (proposed or "up to date"),
                ", ".join(pending) or "-",
                package_file.get("packageFile", "?"),
            ))
head = ("TOOL", "PINNED", "RENOVATE WOULD PROPOSE", "WAITING", "FILE")
widths = [max(len(r[i]) for r in rows + [head]) for i in range(5)]
for r in [head] + sorted(rows):
    print("  ".join(c.ljust(w) for c, w in zip(r, widths)).rstrip())
print()
for problem in repo.get("problems") or []:
    print("problem: %s" % problem.get("message", problem))
    bad += 1
if marked != markers:
    print("error: %d '# renovate:' comments, but Renovate found %d versions: "
          "a comment does not match the pattern in renovate.json" % (markers, marked))
    bad += 1
if bad:
    sys.exit(1)
print("%d marked versions and %d actions found and looked up" % (marked, len(rows) - marked))
PY
