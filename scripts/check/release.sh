#!/usr/bin/env bash
# Check that every skill change is a release: each skill's metadata.version has a
# CHANGELOG.md heading, a skill whose files changed since the base has a higher
# version, and the plugin manifests pin no version. Any file under skills/<name>/ ships to users, so a change to a
# reference, a script or an asset needs a bump too, not only SKILL.md.
# Usage: scripts/check/release.sh
#   SKILLS_BASE=<commit>  compare against this commit (CI sets it); default:
#                         the merge base with origin/main, or the check is skipped
# Exit codes: 0 every skill passes, 1 a skill fails a check.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
changelog="CHANGELOG.md"
fail=0

err() {
    echo "error $1: $2" >&2
    fail=1
}

# version prints metadata.version from SKILL.md text on stdin, without quotes.
version() {
    awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit }
         /^  version:/ { sub(/^  version:[ ]*/, ""); gsub(/["'\'' ]/, ""); print; exit }'
}

# newer OLD NEW succeeds when NEW is a higher major.minor.patch than OLD.
# A pre-release suffix is ignored: 1.1.0-rc.1 counts as 1.1.0.
newer() {
    local o n i
    IFS=. read -r -a o <<<"${1%%-*}"
    IFS=. read -r -a n <<<"${2%%-*}"
    for i in 0 1 2; do
        (( 10#${n[i]:-0} > 10#${o[i]:-0} )) && return 0
        (( 10#${n[i]:-0} < 10#${o[i]:-0} )) && return 1
    done
    return 1
}

# The plugin has no version of its own. Claude Code reads a pinned version
# first and then skips every update until the string changes; without one it
# uses the commit, so plugin users get each skill release.
pinned="$(python3 - <<'PY'
import json
plugin = json.load(open(".claude-plugin/plugin.json"))
market = json.load(open(".claude-plugin/marketplace.json"))
if "version" in plugin:
    print(".claude-plugin/plugin.json")
for entry in market.get("plugins", []):
    if "version" in entry:
        print(f".claude-plugin/marketplace.json (plugin {entry.get('name')})")
PY
)" || err "plugin" "the plugin manifests are not valid JSON"
while IFS= read -r where; do
    [[ -z "$where" ]] || err "plugin" "$where pins a version: remove it, or plugin users stop getting updates"
done <<<"$pinned"

base="${SKILLS_BASE:-}"
if [[ -z "$base" ]] && git rev-parse -q --verify origin/main >/dev/null; then
    base="$(git merge-base HEAD origin/main)"
fi
if [[ -n "$base" ]] && ! git rev-parse -q --verify "$base^{commit}" >/dev/null; then
    echo "release: base $base is not in this clone; skipping the version-bump check" >&2
    base=""
fi

shopt -s nullglob
for skill_md in skills/*/SKILL.md; do
    dir="$(dirname "$skill_md")"
    name="$(basename "$dir")"
    ver="$(version <"$skill_md")"
    [[ -n "$ver" ]] || { err "$name" "metadata.version is missing"; continue; }

    grep -Eq "^## ${name} v${ver//./\\.} - [0-9]{4}-[0-9]{2}-[0-9]{2}$" "$changelog" 2>/dev/null ||
        err "$name" "$changelog has no heading '## $name v$ver - YYYY-MM-DD'"

    [[ -n "$base" ]] || continue
    # A skill that is new since the base has nothing to bump.
    old="$(git show "$base:$skill_md" 2>/dev/null | version)" || old=""
    [[ -n "$old" ]] || continue
    # Compare the base with the working tree, so an uncommitted change counts
    # too, and a new file that git does not track yet.
    if ! git diff --quiet "$base" -- "$dir" || [[ -n "$(git ls-files --others --exclude-standard -- "$dir")" ]]; then
        if [[ "$old" == "$ver" ]]; then
            err "$name" "files changed since ${base:0:12} but metadata.version is still $ver: bump it"
        elif ! newer "$old" "$ver"; then
            err "$name" "metadata.version went from $old to $ver: a changed skill needs a higher version"
        fi
    fi
done

if (( fail == 0 )); then
    echo "release: every skill has a changelog entry${base:+ and a version bump where it changed}"
fi
exit "$fail"
