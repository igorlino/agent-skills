#!/usr/bin/env bash
# Check the plugin marketplace the way a user meets it: Claude Code validates
# .claude-plugin/marketplace.json, adds this checkout as a marketplace, installs
# every plugin, and each plugin must load the skills expected of it. The agent-skills
# plugin must load every folder under skills/; a plugin from another repository must
# load the skills listed in scripts/check/marketplace-skills.txt.
# Everything runs with a temporary HOME, so the user's own Claude Code setup is not
# touched, from inside a scratch git repository that must be unchanged afterwards:
# a git-subdir install once ran `git sparse-checkout` in the user's working repository
# (anthropics/claude-code#63680).
# Needs Node.js with npm (to install the pinned Claude Code), git and the network.
# Usage: scripts/check/marketplace.sh
# Exit codes: 0 every plugin installs and loads its skills, 1 a check fails or a tool is missing.
set -euo pipefail

# renovate: datasource=npm depName=@anthropic-ai/claude-code
CLAUDE_CODE_VERSION="2.1.353" # the Claude Code release the check installs with

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"
expected_file="scripts/check/marketplace-skills.txt"
fail=0

err() {
    echo "error: $*" >&2
    fail=1
}

for tool in npm node git python3; do
    command -v "$tool" >/dev/null || { echo "error: $tool not found" >&2; exit 1; }
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Install the pinned Claude Code into the temporary directory, before HOME changes,
# so npm keeps its own cache. npm 12 skips install scripts, and the package's script
# downloads the native binary: run it when the binary is not there.
cc="$tmp/claude-code"
npm install --prefix "$cc" --no-save --no-audit --no-fund --loglevel=error \
    "@anthropic-ai/claude-code@$CLAUDE_CODE_VERSION" >/dev/null ||
    { echo "error: npm could not install Claude Code $CLAUDE_CODE_VERSION" >&2; exit 1; }
if ! "$cc/node_modules/.bin/claude" --version >/dev/null 2>&1; then
    node "$cc/node_modules/@anthropic-ai/claude-code/install.cjs" >/dev/null ||
        { echo "error: the install script of Claude Code failed" >&2; exit 1; }
fi
claude() {
    "$cc/node_modules/.bin/claude" "$@"
}
echo "marketplace: checking with Claude Code $(claude --version)"

export HOME="$tmp/home" CLAUDE_CONFIG_DIR="$tmp/home/.claude"
# Clone over https: a runner has no GitHub SSH key.
export CLAUDE_CODE_PLUGIN_PREFER_HTTPS=1 DISABLE_AUTOUPDATER=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
mkdir -p "$CLAUDE_CONFIG_DIR"

# The plugins of the marketplace, one "<name> <source>" per line: the source is a
# relative path, or "remote" for a git or GitHub source.
plugins="$(python3 - <<'PY'
import json
for entry in json.load(open(".claude-plugin/marketplace.json"))["plugins"]:
    source = entry["source"]
    print(entry["name"], source if isinstance(source, str) else "remote")
PY
)" || { echo "error: .claude-plugin/marketplace.json is not valid JSON" >&2; exit 1; }
marketplace="$(python3 -c 'import json; print(json.load(open(".claude-plugin/marketplace.json"))["name"])')"

# Every plugin in the list of expected skills is in the marketplace.
while read -r plugin _; do
    grep -q "^$plugin " <<<"$plugins" || err "$expected_file lists plugin $plugin, which is not in the marketplace"
done < <(grep -v '^#' "$expected_file" | grep -v '^[[:space:]]*$')

# A scratch repository to work from, and a picture of it to compare afterwards.
work="$tmp/work"
mkdir -p "$work/a/b" "$work/c"
echo a >"$work/a/b/file"
echo c >"$work/c/file"
echo r >"$work/README"
git -C "$work" init -q
git -C "$work" add -A
git -C "$work" -c user.name=check -c user.email=check@example.invalid commit -qm init
snapshot() {
    git -C "$work" ls-files
    git -C "$work" status --porcelain
    git -C "$work" config --local --get-regexp 'sparse|extensions' || true
    find "$work" -path "$work/.git" -prune -o -type f -print | sort
    [[ ! -e "$work/.git/info/sparse-checkout" ]] || echo "sparse-checkout file present"
}
snapshot >"$tmp/before"
cd "$work"

if claude plugin validate "$root" >"$tmp/validate" 2>&1; then
    echo "marketplace: the manifest is valid"
else
    cat "$tmp/validate" >&2
    err "claude plugin validate failed"
fi

if ! claude plugin marketplace add "$root" >"$tmp/add" 2>&1; then
    cat "$tmp/add" >&2
    echo "error: claude plugin marketplace add failed" >&2
    exit 1
fi

while read -r plugin source; do
    [[ -n "$plugin" ]] || continue
    if [[ "$source" == remote ]]; then
        expected="$(awk -v p="$plugin" '$1 == p { print $2 }' "$root/$expected_file" | sort)"
        [[ -n "$expected" ]] || { err "plugin $plugin has a remote source but no line in $expected_file"; continue; }
    else
        expected="$(cd "$root/$source" && for s in skills/*/SKILL.md; do [[ -e "$s" ]] && basename "$(dirname "$s")"; done | sort)"
    fi
    if ! claude plugin install "$plugin@$marketplace" >"$tmp/install" 2>&1; then
        cat "$tmp/install" >&2
        err "plugin $plugin does not install"
        continue
    fi
    if ! claude plugin details "$plugin@$marketplace" >"$tmp/details" 2>&1; then
        cat "$tmp/details" >&2
        err "claude plugin details $plugin failed"
        continue
    fi
    # The line reads "Skills (2)  name-a, name-b".
    loaded="$(sed -n 's/^[[:space:]]*Skills ([0-9]*)[[:space:]]*//p' "$tmp/details" | tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -v '^$' | sort || true)"
    if [[ "$loaded" == "$expected" ]]; then
        echo "marketplace: $plugin loads $(echo "$expected" | wc -l | tr -d ' ') skill(s): $(echo "$expected" | paste -sd ' ' -)"
    else
        err "plugin $plugin loads [$(echo "$loaded" | paste -sd ' ' -)], expected [$(echo "$expected" | paste -sd ' ' -)]"
    fi
done <<<"$plugins"

snapshot >"$tmp/after"
if cmp -s "$tmp/before" "$tmp/after"; then
    echo "marketplace: the working repository is unchanged"
else
    diff "$tmp/before" "$tmp/after" >&2 || true
    err "installing the plugins changed the working repository"
fi

exit "$fail"
