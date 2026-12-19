#!/usr/bin/env bash
# Tests for scripts/check/marketplace.sh. They run offline: `npm` is a stand-in that
# "installs" a stand-in `claude`, whose answers come from files in $tmp/state, on a
# PATH that holds nothing else the check does not need.
# Usage: scripts/check/tests/marketplace.sh
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
check="$here/../marketplace.sh"

passed=0
failed=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
state="$tmp/state"

# A tree that passes: one local plugin with two skills, one remote plugin with one.
make_tree() {
    rm -rf "$tmp/repo" "$state"
    mkdir -p "$tmp/repo/scripts/check" "$tmp/repo/.claude-plugin" "$tmp/repo/skills/alpha" "$tmp/repo/skills/beta" "$state"
    cp "$check" "$tmp/repo/scripts/check/marketplace.sh"
    : >"$tmp/repo/skills/alpha/SKILL.md"
    : >"$tmp/repo/skills/beta/SKILL.md"
    cat >"$tmp/repo/.claude-plugin/marketplace.json" <<'EOF'
{"name": "demo", "plugins": [
  {"name": "local", "source": "./"},
  {"name": "tool", "source": {"source": "git-subdir", "url": "https://example.invalid/tool.git", "path": "skills"}, "skills": ["."]}
]}
EOF
    printf '# comment\ntool tool-cli\n' >"$tmp/repo/scripts/check/marketplace-skills.txt"
    printf 'alpha, beta\n' >"$state/skills-local"
    printf 'tool-cli\n' >"$state/skills-tool"
}

# The stand-in claude: what it does is set by files in $state.
write_claude() {
    cat >"$tmp/claude" <<EOF
#!/bin/sh
state="$state"
EOF
    cat >>"$tmp/claude" <<'EOF'
case "$1 $2" in
    "--version ") echo "9.9.9 (Claude Code)"; exit 0 ;;
    "plugin validate") [ -e "$state/validate-fails" ] && { echo "invalid"; exit 1; }; exit 0 ;;
    "plugin marketplace") exit 0 ;;
    "plugin install")
        name="${3%@*}"
        [ -e "$state/install-fails-$name" ] && { echo "cannot install"; exit 1; }
        # The bug of anthropics/claude-code#63680: sparse checkout in the working repository.
        [ -e "$state/touch-work" ] && git config core.sparseCheckout true
        exit 0 ;;
    "plugin details")
        name="${3%@*}"
        printf '%s\n  Description: x\n\nComponent inventory\n  Skills (%s)  %s\n  Agents (0)\n' \
            "$name" "$(tr ',' '\n' <"$state/skills-$name" | grep -c .)" "$(cat "$state/skills-$name")"
        exit 0 ;;
esac
echo "stand-in claude: unexpected $*" >&2
exit 2
EOF
    chmod +x "$tmp/claude"
}

# A PATH with only what the check needs, and stand-ins for npm and node.
make_path() {
    rm -rf "${tmp:?}/bin"
    mkdir -p "$tmp/bin"
    local tool
    for tool in bash python3 git mktemp rm mkdir cp sed awk grep sort tr paste wc cmp diff find cat basename dirname; do
        ln -s "$(command -v "$tool")" "$tmp/bin/$tool"
    done
    # npm install --prefix DIR ...: put the stand-in claude in DIR/node_modules/.bin.
    # shellcheck disable=SC2016  # $1, $2 and $prefix belong to the stand-in script
    printf '#!/bin/sh\nwhile [ $# -gt 0 ]; do [ "$1" = --prefix ] && prefix="$2"; shift; done\nmkdir -p "$prefix/node_modules/.bin"\ncp "%s" "$prefix/node_modules/.bin/claude"\n' \
        "$tmp/claude" >"$tmp/bin/npm"
    printf '#!/bin/sh\nexit 0\n' >"$tmp/bin/node"
    chmod +x "$tmp/bin/npm" "$tmp/bin/node"
}

# expect NAME WANT_EXIT WANT_TEXT: run the check and compare its exit code and output.
expect() {
    local name="$1" want="$2" text="$3" out code=0
    out="$(env -i PATH="$tmp/bin" HOME="$tmp/realhome" bash "$tmp/repo/scripts/check/marketplace.sh" 2>&1)" || code=$?
    if [[ "$code" == "$want" ]] && grep -qF -- "$text" <<<"$out"; then
        passed=$((passed + 1))
    else
        failed=$((failed + 1))
        echo "FAIL $name: exit $code (want $want), output:" >&2
        echo "$out" >&2
    fi
}

mkdir -p "$tmp/realhome"
write_claude
make_path

make_tree
expect "a good marketplace passes" 0 "marketplace: the working repository is unchanged"

make_tree
expect "the local plugin's skills come from skills/" 0 "local loads 2 skill(s): alpha beta"

make_tree
printf 'alpha\n' >"$state/skills-local"
expect "a local skill that does not load fails" 1 "plugin local loads [alpha], expected [alpha beta]"

make_tree
printf 'other-cli\n' >"$state/skills-tool"
expect "a remote plugin that loads another skill fails" 1 "plugin tool loads [other-cli], expected [tool-cli]"

make_tree
printf '\n' >"$state/skills-tool"
expect "a remote plugin that loads no skill fails" 1 "plugin tool loads [], expected [tool-cli]"

make_tree
printf '# comment\n' >"$tmp/repo/scripts/check/marketplace-skills.txt"
expect "a remote plugin with no expected skills fails" 1 "plugin tool has a remote source but no line in"

make_tree
printf 'tool tool-cli\ngone gone-cli\n' >"$tmp/repo/scripts/check/marketplace-skills.txt"
expect "an expected plugin missing from the marketplace fails" 1 "lists plugin gone, which is not in the marketplace"

make_tree
touch "$state/validate-fails"
expect "an invalid manifest fails" 1 "claude plugin validate failed"

make_tree
touch "$state/install-fails-tool"
expect "a plugin that does not install fails" 1 "plugin tool does not install"

make_tree
touch "$state/touch-work"
expect "a change to the working repository fails" 1 "installing the plugins changed the working repository"

make_tree
rm "$tmp/bin/npm"
expect "a missing npm fails" 1 "npm not found"
make_path

echo "marketplace tests: $passed passed, $failed failed"
(( failed == 0 ))
