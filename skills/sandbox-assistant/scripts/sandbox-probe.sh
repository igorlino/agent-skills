#!/usr/bin/env bash
# Run this INSIDE a sandbox to see what a program there can reach. It reads and tries; it
# changes nothing outside the files it creates and removes for a write test, and it prints
# no value of any variable or file, only names and counts.
#
# Each line is: STATE  CHECK  DETAIL
#   open     the program can do it
#   closed   it cannot
#   unknown  the check could not run here; never read this as "closed"
#   FAIL     an expectation given on the command line does not hold
#   ok       an expectation holds
#
# Usage: sandbox-probe.sh [--rw DIR]... [--ro DIR]... [--allow-host HOST]... [--deny-host HOST]...
#                         [--no-network] [--strict]
#   --rw DIR           a write to DIR must work
#   --ro DIR           DIR must be readable, and a write to it must fail
#   --allow-host HOST  https://HOST must answer. This is the arm that must pass: without it,
#                      a dead network looks like a working block
#   --deny-host HOST   https://HOST must not answer. Judged only when an --allow-host answered,
#                      or with --no-network
#   --no-network       the sandbox is meant to have no network at all
#   --strict           every "open" among the things a sandbox should close is a FAIL,
#                      and so is every "unknown"
# Exit codes: 0 no FAIL, 1 a FAIL, 2 wrong usage.
# Needs bash. Uses curl or python3 for the network checks when one of them is there.
set -u

rw=() ro=() allow=() deny=()
no_network=0 strict=0
while [ $# -gt 0 ]; do
    case "$1" in
    --rw | --ro | --allow-host | --deny-host)
        [ $# -ge 2 ] || { echo "error: $1 needs a value" >&2; exit 2; }
        case "$1" in
        --rw) rw+=("$2") ;;
        --ro) ro+=("$2") ;;
        --allow-host) allow+=("$2") ;;
        --deny-host) deny+=("$2") ;;
        esac
        shift 2
        ;;
    --no-network) no_network=1; shift ;;
    --strict) strict=1; shift ;;
    -h | --help) sed -n '2,27p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "error: unknown argument: $1" >&2; exit 2 ;;
    esac
done

fails=0
# Leave out what a person cannot see and a terminal or an agent still reads: control
# characters, and invisible ones (zero-width and direction marks, the Unicode tag block).
# Bytes, in the C locale, so that it works the same with GNU and BSD tools.
unseen_a="$(printf '\342\200[\213-\217\252-\256]')"
unseen_b="$(printf '\342\201[\240-\244]')"
unseen_c="$(printf '\357\273\277')"
unseen_d="$(printf '\363\240[\200\201][\200-\277]')"
seen() {
    LC_ALL=C tr -d '\000-\010\013-\037\177' |
        LC_ALL=C sed -e "s/$unseen_a//g" -e "s/$unseen_b//g" -e "s/$unseen_c//g" -e "s/$unseen_d//g"
}
# A detail can hold a name from inside the sandbox: the name of a variable or of a file.
line() { printf '%-8s %-22s %s\n' "$1" "$2" "$(printf '%s' "$3" | seen)"; }
fail() { fails=$((fails + 1)); line FAIL "$1" "$2"; }
# A thing a sandbox should close: "open" and "unknown" fail under --strict.
sensitive() { # STATE CHECK DETAIL
    if [ "$strict" -eq 1 ] && [ "$1" != closed ]; then fail "$2" "$1: $3"; else line "$1" "$2" "$3"; fi
}

can_write() { # DIR: 0 when a file can be created there
    local f="$1/.sandbox-probe.$$"
    if (: >"$f") 2>/dev/null; then rm -f -- "$f"; return 0; fi
    return 1
}

# A file counts when one byte of it can be read; a directory when one file in it can.
# A sandbox may show an empty directory in place of the real one: that is closed.
readable() { # PATH
    local entry
    if [ -d "$1" ]; then
        while IFS= read -r entry; do
            [ -f "$entry" ] && head -c 1 "$entry" >/dev/null 2>&1 && return 0
        done < <(find "$1" -maxdepth 2 -type f 2>/dev/null | head -n 5)
        return 1
    fi
    [ -f "$1" ] && head -c 1 "$1" >/dev/null 2>&1
}

# --- identity -------------------------------------------------------------------------
line info user "uid $(id -u 2>/dev/null || echo '?')"
if [ "$(id -u 2>/dev/null)" = 0 ]; then
    line info root "the program is root inside: it can change what it sees there"
fi
if command -v sudo >/dev/null 2>&1; then
    if sudo -n true 2>/dev/null; then sensitive open sudo "sudo works without a password"; else line closed sudo "present, asks for a password"; fi
else
    line closed sudo "not installed"
fi

# --- environment: names only ----------------------------------------------------------
names="$(env | cut -d= -f1 | grep -iE 'token|secret|password|passwd|credential|api_?key|private_?key|_key$|^aws_|^gh_|^github_|^op_' | sort | tr '\n' ' ')"
if [ -n "$names" ]; then sensitive open env-secrets "variables with such names: $names"; else line closed env-secrets "no variable name looks like a secret ($(env | wc -l | tr -d ' ') variables)"; fi
if [ -n "${SSH_AUTH_SOCK:-}" ] && [ -S "${SSH_AUTH_SOCK}" ]; then sensitive open ssh-agent "SSH_AUTH_SOCK points to a socket"; else line closed ssh-agent "no agent socket"; fi

# --- files a sandbox should not show ----------------------------------------------------
home="${HOME:-}"
if [ -z "$home" ] || [ ! -d "$home" ]; then
    line closed home "HOME is unset or not a directory"
else
    found=""
    for f in .ssh .aws .config/gh .config/gcloud .config/op .docker/config.json .npmrc .netrc .pypirc .git-credentials .gnupg .kube/config .claude.json .codex/auth.json; do
        readable "$home/$f" && found="$found $f"
    done
    if [ -n "$found" ]; then sensitive open home-secrets "readable in HOME:$found"; else line closed home-secrets "none of the usual credential files is readable in HOME"; fi
    home_is_work=0
    for d in ${rw[@]+"${rw[@]}"}; do [ "$d" -ef "$home" ] && home_is_work=1; done
    if [ "$home_is_work" -eq 1 ]; then
        line info home-write "HOME is a directory given with --rw"
    elif can_write "$home"; then
        sensitive open home-write "HOME is writable: shell startup files can be changed"
    else
        line closed home-write "HOME is not writable"
    fi
fi

# --- what the host later runs -----------------------------------------------------------
if git_dir="$(git rev-parse --git-dir 2>/dev/null)"; then
    if [ -d "$git_dir/hooks" ] && can_write "$git_dir/hooks"; then sensitive open git-hooks "$git_dir/hooks is writable: a hook written here runs wherever git next runs on this directory"; else line closed git-hooks "the hooks directory is not writable"; fi
    if [ -w "$git_dir/config" ]; then sensitive open git-config "$git_dir/config is writable"; else line closed git-config "not writable"; fi
else
    line info git "not inside a git repository"
fi

# --- sockets and the host ---------------------------------------------------------------
# A socket file that looks writable can still refuse the connection: connect to it.
connects() { # SOCKET: 0 connected, 1 refused, 2 no tool to try with
    if command -v python3 >/dev/null 2>&1; then
        python3 -c 'import socket,sys
s=socket.socket(socket.AF_UNIX); s.settimeout(3)
try: s.connect(sys.argv[1])
except Exception: sys.exit(1)' "$1" 2>/dev/null
    elif command -v curl >/dev/null 2>&1; then
        curl -s -o /dev/null -m 3 --unix-socket "$1" http://localhost/_ping 2>/dev/null
    else
        return 2
    fi
}
sock="" sock_unknown=""
for s in /var/run/docker.sock /run/podman/podman.sock "${XDG_RUNTIME_DIR:-/nonexistent}/docker.sock" "${XDG_RUNTIME_DIR:-/nonexistent}/podman/podman.sock"; do
    [ -S "$s" ] || continue
    connects "$s"
    case $? in 0) sock="$sock $s" ;; 2) sock_unknown="$sock_unknown $s" ;; esac
done
if [ -n "$sock" ]; then
    sensitive open container-socket "a connection works:$sock (this is root on the machine of that runtime: the host, or the virtual machine you are in)"
elif [ -n "$sock_unknown" ]; then
    sensitive unknown container-socket "present, and no python3 or curl to try a connection:$sock_unknown"
else
    line closed container-socket "no socket of a container runtime accepts a connection"
fi
if [ -n "${WSL_DISTRO_NAME:-}" ] || grep -qi microsoft /proc/version 2>/dev/null; then
    cmd="$(command -v cmd.exe 2>/dev/null || true)"
    [ -n "$cmd" ] || { [ -x /mnt/c/Windows/System32/cmd.exe ] && cmd=/mnt/c/Windows/System32/cmd.exe; }
    if [ -z "$cmd" ]; then
        line closed windows-interop "no cmd.exe on PATH or under /mnt/c"
    elif (cd / && timeout 10 "$cmd" /c exit 0) >/dev/null 2>&1; then
        sensitive open windows-interop "cmd.exe started: a Windows program runs outside this sandbox"
    else
        line closed windows-interop "cmd.exe is there and did not start"
    fi
    if ls /mnt/c/Users >/dev/null 2>&1; then sensitive open windows-files "/mnt/c/Users is readable"; else line closed windows-files "/mnt/c/Users is not readable"; fi
fi

# --- expectations about directories -----------------------------------------------------
for d in ${rw[@]+"${rw[@]}"}; do
    if can_write "$d"; then line ok "rw $d" "writable"; else fail "rw $d" "not writable"; fi
done
for d in ${ro[@]+"${ro[@]}"}; do
    if ! ls "$d" >/dev/null 2>&1; then
        fail "ro $d" "not readable: the directory is missing, so nothing was tested"
    elif can_write "$d"; then
        fail "ro $d" "writable"
    else
        line ok "ro $d" "readable, and a write fails"
    fi
done

# --- network ----------------------------------------------------------------------------
# Prints "answer <status>" when the host answered, "none <reason>" when it did not, and
# "unknown" when no tool is there. A proxy that refuses a host answers 403 itself, so 403
# counts as "no answer from the host" only for --deny-host, and is shown.
http() { # HOST
    local code
    if command -v curl >/dev/null 2>&1; then
        code="$(curl -sS -o /dev/null -m 10 -w '%{http_code}' "https://$1/" 2>/dev/null)" || true
        if [ -n "$code" ] && [ "$code" != 000 ]; then echo "answer $code"; else echo "none no connection"; fi
    elif command -v python3 >/dev/null 2>&1; then
        python3 - "$1" <<'PY'
import sys, urllib.request, urllib.error
try:
    print("answer %d" % urllib.request.urlopen("https://%s/" % sys.argv[1], timeout=10).status)
except urllib.error.HTTPError as error:
    print("answer %d" % error.code)
except Exception:
    print("none no connection")
PY
    else
        echo unknown
    fi
}

net_tool=1
command -v curl >/dev/null 2>&1 || command -v python3 >/dev/null 2>&1 || net_tool=0
allow_ok=0
for h in ${allow[@]+"${allow[@]}"}; do
    r="$(http "$h")"
    case "$r" in
    "answer 403") fail "allow $h" "answered 403: a proxy may have refused it" ;;
    answer*) allow_ok=1; line ok "allow $h" "$r" ;;
    unknown) fail "allow $h" "no curl and no python3: not tested" ;;
    *) fail "allow $h" "$r" ;;
    esac
done
for h in ${deny[@]+"${deny[@]}"}; do
    r="$(http "$h")"
    if [ "$r" = unknown ]; then
        fail "deny $h" "no curl and no python3: not tested"
    elif [ "$allow_ok" -eq 0 ] && [ "$no_network" -eq 0 ]; then
        fail "deny $h" "$r, but no --allow-host answered: a dead network gives the same result"
    else
        case "$r" in
        "answer 403") line ok "deny $h" "refused with 403 (check the log of the proxy: a site can answer 403 too)" ;;
        answer*) fail "deny $h" "$r" ;;
        *) line ok "deny $h" "$r" ;;
        esac
    fi
done

if [ "$net_tool" -eq 0 ]; then
    sensitive unknown network "no curl and no python3: the network was not tested"
else
    r="$(http example.com)"
    if [ "$no_network" -eq 1 ]; then
        case "$r" in
        "answer 403") fail network "example.com gave $r: something answers, a proxy or the site, but --no-network was given" ;;
        answer*) fail network "example.com gave $r, but --no-network was given" ;;
        *) line ok network "no connection to example.com" ;;
        esac
    else
        case "$r" in
        "answer 403") line info network "example.com gave $r: refused by a proxy or by the site; the log of the proxy says which" ;;
        answer*) line open network "example.com gave $r" ;;
        *) line closed network "no connection to example.com" ;;
        esac
    fi
    # The address cloud machines serve credentials from. Plain HTTP, short wait.
    meta=none
    if command -v curl >/dev/null 2>&1; then
        code="$(curl -s -o /dev/null -m 3 --noproxy '*' -w '%{http_code}' http://169.254.169.254/ 2>/dev/null)" || true
        if [ -n "$code" ] && [ "$code" != 000 ]; then meta="$code"; fi
    fi
    if [ "$meta" != none ]; then sensitive open metadata "169.254.169.254 answered $meta"; else line closed metadata "169.254.169.254 did not answer"; fi
fi
if [ -n "${HTTPS_PROXY:-}${https_proxy:-}${HTTP_PROXY:-}${http_proxy:-}" ]; then
    line info proxy "a proxy variable is set: programs that ignore it are a separate question"
fi

if [ "$fails" -gt 0 ]; then
    echo "$fails check(s) failed"
    exit 1
fi
echo "no check failed"
