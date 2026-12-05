#!/usr/bin/env bash
# Run the Camoufox MCP server in a container that cannot reach the machine or
# the local network: a pinned image, a read-only system, no capabilities, and
# an egress firewall in front of it.
#
# Usage: camoufox-sandbox.sh COMMAND
#   pull        Pull the pinned server image and build the firewall image
#   run         Start the server in the sandbox. This is the MCP command: it
#               speaks MCP on standard input and output, and logs to standard error
#   check       Prove that the sandbox blocks private addresses and reaches the internet
#   mcp-config  Print the MCP server entry that uses this script
#   status      Show the images and the sandbox containers that are running
#   down        Remove sandbox containers that were left behind
#
# Needs: bash 3.2 or newer, and docker (set CAMOUFOX_SANDBOX_DOCKER for another
# client with the same commands).
# Environment:
#   CAMOUFOX_SANDBOX_IMAGE   server image, default the pinned digest below
#   CAMOUFOX_SANDBOX_MEMORY  memory limit of the server container, default 3g
#   CAMOUFOX_SANDBOX_PLATFORM  platform of the server image, default linux/amd64
#                            for the pinned image (its only build; another
#                            machine, such as an Apple Silicon Mac, runs it
#                            emulated) and the runtime's choice for another image
# Exit codes: 0 ok, 1 a check or a step failed, 2 usage, 3 something must be
# installed or pulled first (the message says what).
set -euo pipefail

# camoufox-mcp-server 2.7.3, https://github.com/whit3rabbit/camoufox-mcp
PINNED_IMAGE="followthewhit3rabbit/camoufox-mcp@sha256:45b9174530074eb70d4d5194604fbf4a4eb9d1176909496006d050fb2bcb7bdc"
# The pinned image is published for this platform only. Without the name, a
# machine of another architecture finds no build to pull.
PINNED_PLATFORM="linux/amd64"
IMAGE="${CAMOUFOX_SANDBOX_IMAGE:-$PINNED_IMAGE}"
if [ "$IMAGE" = "$PINNED_IMAGE" ]; then
    PLATFORM="${CAMOUFOX_SANDBOX_PLATFORM:-$PINNED_PLATFORM}"
else
    PLATFORM="${CAMOUFOX_SANDBOX_PLATFORM:-}"
fi
# The platform argument of every command that names the server image. The
# firewall image is built on the machine, so it needs none.
PLATFORM_ARGS=()
[ -z "$PLATFORM" ] || PLATFORM_ARGS=(--platform "$PLATFORM")
FW_IMAGE="camoufox-assistant-egress:1"
DOCKER="${CAMOUFOX_SANDBOX_DOCKER:-docker}"
MEMORY="${CAMOUFOX_SANDBOX_MEMORY:-3g}"
LABEL="camoufox-sandbox"
HERE="$(cd "$(dirname "$0")" && pwd)"
# The server image runs as this user; its home is the only place it writes.
RUN_UID=1001
RUN_HOME=/home/myappuser

say() { printf '%s\n' "$*" >&2; }
die() { say "error: $1"; exit "${2:-1}"; }

usage() {
    awk 'NR > 1 && !/^#/ { exit } NR > 1 { sub(/^# ?/, ""); print }' "$0"
}

need_docker() {
    command -v "$DOCKER" >/dev/null 2>&1 ||
        die "$DOCKER not found. Install Docker, or set CAMOUFOX_SANDBOX_DOCKER." 3
    "$DOCKER" info >/dev/null 2>&1 ||
        die "$DOCKER is installed but its daemon does not answer. Start it and try again." 3
}

have_image() { "$DOCKER" image inspect "$1" >/dev/null 2>&1; }

need_images() {
    have_image "$IMAGE" && have_image "$FW_IMAGE" && return 0
    die "the sandbox images are not on this machine. Run: $0 pull
       (it downloads about 950 MB; ask the person first)" 3
}

# start_firewall NAME: start the firewall container and wait for its rules.
start_firewall() {
    local name="$1" i logs
    "$DOCKER" run -d --rm --name "$name" --label "$LABEL=firewall" \
        --cap-drop ALL --cap-add NET_ADMIN --cap-add NET_RAW \
        "$FW_IMAGE" >/dev/null || die "the firewall container did not start"
    for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
        logs="$("$DOCKER" logs "$name" 2>&1 || true)"
        case "$logs" in
            *"egress rules set"*) return 0 ;;
        esac
        sleep 0.5
    done
    "$DOCKER" logs "$name" >&2 2>&1 || true
    "$DOCKER" rm -f "$name" >/dev/null 2>&1 || true
    die "the firewall did not report its rules after $i tries. The browser was not started."
}

# hardening: the arguments that every server container gets. No host path is
# mounted: the writable places are memory only and vanish with the container.
hardening() {
    local tmp="rw,uid=$RUN_UID,gid=$RUN_UID"
    printf '%s\n' \
        --cap-drop ALL \
        --security-opt no-new-privileges \
        --read-only \
        --tmpfs "/tmp:rw,exec,size=512m" \
        --tmpfs "$RUN_HOME/Downloads:$tmp,size=64m" \
        --tmpfs "$RUN_HOME/camoufox:$tmp,size=256m" \
        --tmpfs "$RUN_HOME/.camoufox:$tmp,size=256m" \
        --tmpfs "$RUN_HOME/.cache/fontconfig:$tmp,size=64m" \
        --tmpfs "$RUN_HOME/.mozilla:$tmp,size=256m" \
        --shm-size 1g \
        --memory "$MEMORY" \
        --pids-limit 512
}

# remove_orphans: a firewall whose server is gone was left by a killed run.
remove_orphans() {
    local fw id
    for fw in $("$DOCKER" ps --filter "label=$LABEL=firewall" --format '{{.Names}}' 2>/dev/null); do
        id="${fw#camoufox-fw-}"
        if [ -z "$("$DOCKER" ps -q --filter "name=camoufox-mcp-$id" 2>/dev/null)" ] &&
            [ -z "$("$DOCKER" ps -q --filter "name=camoufox-check-$id" 2>/dev/null)" ]; then
            "$DOCKER" rm -f "$fw" >/dev/null 2>&1 || true
        fi
    done
}

cmd_pull() {
    need_docker
    say "Pulling the server image (about 950 MB the first time)..."
    # ${PLATFORM_ARGS[@]+...}: bash 3.2 treats an empty array as unset under set -u.
    "$DOCKER" pull ${PLATFORM_ARGS[@]+"${PLATFORM_ARGS[@]}"} "$IMAGE" >&2 ||
        die "the server image could not be pulled${PLATFORM:+ for $PLATFORM}"
    say "Building the firewall image..."
    "$DOCKER" build -q -t "$FW_IMAGE" "$HERE/firewall" >&2 || die "the firewall image could not be built"
    say "Done. Next: $0 check"
}

cmd_run() {
    need_docker
    need_images
    remove_orphans
    local id fw srv rc=0 args=() line
    id="$$-$RANDOM"
    fw="camoufox-fw-$id"
    srv="camoufox-mcp-$id"
    start_firewall "$fw"
    # shellcheck disable=SC2064  # expand the name now, not when the trap fires
    trap "'$DOCKER' rm -f '$fw' >/dev/null 2>&1 || true" EXIT
    trap 'exit 143' TERM
    trap 'exit 130' INT
    while IFS= read -r line; do args+=("$line"); done < <(hardening)
    "$DOCKER" run -i --rm --name "$srv" --label "$LABEL=server" \
        --network "container:$fw" \
        -e CAMOUFOX_MCP_NETWORK_SANDBOX=1 \
        -e CAMOUFOX_MCP_REQUIRE_NETWORK_SANDBOX=1 \
        ${PLATFORM_ARGS[@]+"${PLATFORM_ARGS[@]}"} \
        "${args[@]}" "$IMAGE" || rc=$?
    return "$rc"
}

# probe NETWORK-ARGS... -- URL: print the HTTP status, or BLOCKED.
probe() {
    local net=()
    while [ "$1" != "--" ]; do net+=("$1"); shift; done
    shift
    # ${net[@]+...}: bash 3.2 treats an empty array as unset under set -u.
    "$DOCKER" run --rm ${net[@]+"${net[@]}"} ${PLATFORM_ARGS[@]+"${PLATFORM_ARGS[@]}"} \
        --cap-drop ALL --entrypoint node "$IMAGE" -e '
        fetch(process.argv[1], { signal: AbortSignal.timeout(8000) })
          .then((r) => console.log(r.status))
          .catch(() => console.log("BLOCKED"));' "$1" 2>/dev/null | tail -n 1
}

cmd_check() {
    need_docker
    need_images
    remove_orphans
    local id fw target ip got fail=0
    id="$$-$RANDOM"
    fw="camoufox-fw-$id"
    target="camoufox-check-$id"
    start_firewall "$fw"
    # shellcheck disable=SC2064  # expand the names now, not when the trap fires
    trap "'$DOCKER' rm -f '$fw' '$target' >/dev/null 2>&1 || true" EXIT

    # A stand-in for a service on the local network: a web server in a second
    # container, which has a private address like any machine next to this one.
    "$DOCKER" run -d --rm --name "$target" --label "$LABEL=check" --cap-drop ALL \
        ${PLATFORM_ARGS[@]+"${PLATFORM_ARGS[@]}"} --entrypoint node "$IMAGE" -e '
        require("http").createServer((q, s) => s.end("private")).listen(8080);' >/dev/null ||
        die "the test service did not start"
    ip="$("$DOCKER" inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$target")"
    [ -n "$ip" ] || die "the test service has no address"
    sleep 1

    got="$(probe -- "http://$ip:8080/")"
    if [ "$got" = 200 ]; then
        say "ok    control: a plain container reaches the private service at $ip"
    else
        say "FAIL  control: a plain container got '$got' from $ip; the check cannot tell anything"
        fail=1
    fi
    got="$(probe --network "container:$fw" -- "http://$ip:8080/")"
    if [ "$got" = BLOCKED ]; then
        say "ok    sandbox: the private service at $ip is blocked"
    else
        say "FAIL  sandbox: the private service at $ip answered '$got'"
        fail=1
    fi
    got="$(probe --network "container:$fw" -- "http://169.254.169.254/")"
    if [ "$got" = BLOCKED ]; then
        say "ok    sandbox: the metadata address 169.254.169.254 is blocked"
    else
        say "FAIL  sandbox: 169.254.169.254 answered '$got'"
        fail=1
    fi
    got="$(probe --network "container:$fw" -- "https://example.com/")"
    if [ "$got" = 200 ]; then
        say "ok    sandbox: the public internet is reachable"
    else
        say "FAIL  sandbox: https://example.com/ gave '$got' (no network, or DNS is blocked)"
        fail=1
    fi
    if [ "$fail" -eq 0 ]; then
        say "The sandbox holds."
    else
        say "The sandbox does NOT hold. Do not browse an untrusted address with it."
    fi
    return "$fail"
}

cmd_mcp_config() {
    printf '{\n  "mcpServers": {\n    "camoufox": {\n      "command": "bash",\n      "args": ["%s", "run"]\n    }\n  }\n}\n' \
        "$HERE/camoufox-sandbox.sh"
}

cmd_status() {
    need_docker
    local img
    for img in "$IMAGE" "$FW_IMAGE"; do
        if have_image "$img"; then say "image present: $img"; else say "image missing: $img"; fi
    done
    "$DOCKER" ps --filter "label=$LABEL" --format '{{.Names}}  {{.Status}}' >&2
}

cmd_down() {
    need_docker
    local ids
    ids="$("$DOCKER" ps -aq --filter "label=$LABEL")"
    if [ -z "$ids" ]; then
        say "No sandbox container is running."
        return 0
    fi
    # shellcheck disable=SC2086  # one argument per container id
    "$DOCKER" rm -f $ids >/dev/null
    say "Removed the sandbox containers."
}

case "${1:-}" in
    pull) cmd_pull ;;
    run) cmd_run ;;
    check) cmd_check ;;
    mcp-config) cmd_mcp_config ;;
    status) cmd_status ;;
    down) cmd_down ;;
    -h | --help | help) usage ;;
    "") usage >&2; exit 2 ;;
    *) say "error: unknown command '$1'"; usage >&2; exit 2 ;;
esac
