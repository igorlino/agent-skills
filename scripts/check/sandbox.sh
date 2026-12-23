#!/usr/bin/env bash
# Run the probe of the sandbox-assistant skill inside the two jails the skill gives
# commands for, bubblewrap and a container without network, and fail when one of them
# leaves open what the skill says it closes. A control run in each jail has to FAIL:
# a probe that cannot fail proves nothing.
# Usage: scripts/check/sandbox.sh [--require bwrap] [--require docker]
#   Without --require, a jail whose tool is missing or cannot start is skipped, with the
#   reason. With it, that is a failure: CI names both.
# Exit codes: 0 every jail that ran holds, 1 a jail leaks, a control passed, or a required
# jail did not run, 2 wrong arguments.
# Needs bash; bubblewrap for the first jail; Docker and the network (one image pull) for
# the second.
set -uo pipefail

# The image the probe runs in: it has python3, which the probe's network checks need.
# renovate: datasource=docker depName=python
PROBE_IMAGE_VERSION="3.14.11"

# The versions the skill's by-hand facts were last checked on. CI cannot run these tools:
# a pull request that raises one of them is the notice to run the steps in
# docs/sandbox-releases.md, and is merged only together with a new entry there.
# renovate: datasource=npm depName=@openai/codex
CHECKED_CODEX="0.180.0"
# renovate: datasource=npm depName=@github/copilot
CHECKED_COPILOT="1.0.129"
# renovate: datasource=github-releases depName=docker/sbx-releases
CHECKED_SBX="v0.57.0"

require_bwrap=0
require_docker=0
while [ $# -gt 0 ]; do
    case "$1" in
    --require)
        case "${2:-}" in
        bwrap) require_bwrap=1 ;;
        docker) require_docker=1 ;;
        *) echo "usage: scripts/check/sandbox.sh [--require bwrap] [--require docker]" >&2; exit 2 ;;
        esac
        shift 2
        ;;
    *) echo "usage: scripts/check/sandbox.sh [--require bwrap] [--require docker]" >&2; exit 2 ;;
    esac
done

root="$(cd "$(dirname "$0")/../.." && pwd)"
probe="$root/skills/sandbox-assistant/scripts/sandbox-probe.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/sandbox-check.XXXXXX")"
trap 'rm -rf "${work:?}"' EXIT
mkdir "$work/tool" "$work/work"
cp "$probe" "$work/tool/probe.sh"
# Docker runs as this user; the directories must be readable through the mount.
chmod 755 "$work" "$work/tool" "$work/work"
fail=0
ran=0

skip() { # NAME REQUIRED REASON
    if [ "$2" -eq 1 ]; then
        echo "FAIL $1: required, and it did not run: $3"
        fail=1
    else
        echo "skip $1: $3"
    fi
}

# judge NAME: run "$@" twice. The first run must end with 0 and its "no check failed" line.
# The control expects a writable directory to be read-only, and must end with 1.
judge() {
    local name=$1 out code
    shift
    out="$("$@" --strict --no-network --rw /work --ro /tool 2>&1)"
    code=$?
    if [ "$code" -eq 0 ] && grep -q '^no check failed' <<<"$out" && grep -q '^ok  *network' <<<"$out"; then
        echo "ok   $name: the probe found nothing open ($(grep -c '' <<<"$out") lines)"
    else
        echo "FAIL $name: the probe ended with $code"
        printf '%s\n' "$out" | sed 's/^/     /'
        fail=1
    fi
    out="$("$@" --ro /work 2>&1)"
    code=$?
    if [ "$code" -eq 1 ] && grep -q '^FAIL  *ro /work' <<<"$out"; then
        echo "ok   $name: the control failed as it must"
    else
        echo "FAIL $name: the control ended with $code, so a pass of the probe proves nothing here"
        printf '%s\n' "$out" | sed 's/^/     /'
        fail=1
    fi
    ran=$((ran + 1))
}

# --- bubblewrap: the command of skills/sandbox-assistant/references/one-command.md
bwrap_jail() {
    timeout 120 bwrap --unshare-all --die-with-parent --new-session \
        --clearenv --setenv PATH /usr/bin:/bin --setenv HOME /work \
        --ro-bind /usr /usr --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
        --ro-bind-try /etc/alternatives /etc/alternatives \
        --proc /proc --dev /dev --tmpfs /tmp \
        --ro-bind "$work/tool" /tool --bind "$work/work" /work --chdir /work \
        "$@"
}
if ! command -v bwrap >/dev/null 2>&1; then
    skip bubblewrap "$require_bwrap" "bwrap is not installed"
elif ! started="$(bwrap_jail true 2>&1)"; then
    skip bubblewrap "$require_bwrap" "it cannot start here: $(head -1 <<<"$started")"
else
    echo "     bubblewrap: $(bwrap --version)"
    judge bubblewrap bwrap_jail bash /tool/probe.sh
    # The jail's command must find awk, which Debian and Ubuntu link through /etc/alternatives.
    if [ "$(bwrap_jail sh -c 'echo "a,4" | awk -F, "{ print NF }"' 2>&1)" = 2 ]; then
        echo "ok   bubblewrap: awk runs inside"
    else
        echo "FAIL bubblewrap: awk does not run inside"
        fail=1
    fi
fi

# --- a container: the command of the same reference
image="python:${PROBE_IMAGE_VERSION}-slim"
docker_jail() {
    timeout 300 docker run --rm --network none --read-only --cap-drop ALL \
        --security-opt no-new-privileges --pids-limit 256 --memory 1g \
        --user "$(id -u):$(id -g)" --tmpfs /tmp -e HOME=/work \
        -v "$work/tool:/tool:ro" -v "$work/work:/work" -w /work \
        "$image" "$@"
}
if ! command -v docker >/dev/null 2>&1; then
    skip container "$require_docker" "docker is not installed"
elif ! docker info >/dev/null 2>&1; then
    skip container "$require_docker" "the Docker daemon does not answer"
elif ! pulled="$(docker pull -q "$image" 2>&1)"; then
    skip container "$require_docker" "the image could not be pulled: $(head -1 <<<"$pulled")"
else
    echo "     container: Docker $(docker version --format '{{.Server.Version}}'), image $image"
    judge container docker_jail bash /tool/probe.sh
fi

echo "     by hand, last checked on: Codex CLI $CHECKED_CODEX, GitHub Copilot CLI $CHECKED_COPILOT, Docker Sandboxes $CHECKED_SBX (docs/sandbox-releases.md)"
if [ "$fail" -ne 0 ]; then
    echo "sandbox: a check failed"
    exit 1
fi
echo "sandbox: $ran jail(s) hold"
