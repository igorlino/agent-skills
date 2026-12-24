#!/usr/bin/env bash
# Tests for camoufox-sandbox.sh, firewall/egress.sh and fetch-diagnose.sh.
# No network and no container runtime: docker, iptables, curl and sleep are
# replaced by small stand-ins on the PATH.
# Usage: bash scripts/tests/camoufox-scripts-test.sh
# Exit codes: 0 every case passes, 1 a case fails.
set -uo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
sandbox="$here/camoufox-sandbox.sh"
egress="$here/firewall/egress.sh"
diagnose="$here/fetch-diagnose.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
bin="$tmp/bin"
mkdir -p "$bin"
log="$tmp/docker.log"

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "  ✔ $1"; }
bad() { fail=$((fail + 1)); echo "  ✖ $1"; [ -n "${2:-}" ] && echo "    $2"; }
# check DESCRIPTION RESULT [DETAIL]: RESULT 0 passes.
# A case sets r=1 when its condition fails; check reports it and resets r.
r=0
check() { if [ "$2" -eq 0 ]; then ok "$1"; else bad "$1" "${3:-}"; fi; r=0; }
has() { case "$1" in *"$2"*) return 0 ;; *) return 1 ;; esac; }

# --- stand-ins -------------------------------------------------------------

cat >"$bin/sleep" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF

cat >"$bin/docker" <<'EOF'
#!/usr/bin/env bash
# A stand-in for docker. It records every call and answers from FAKE_* variables.
printf '%s\n' "$*" >>"$FAKE_LOG"
case "$1" in
    info) [ "${FAKE_DOCKER_DOWN:-0}" = 1 ] && exit 1; exit 0 ;;
    image) [ "${FAKE_NO_IMAGES:-0}" = 1 ] && exit 1; exit 0 ;;
    pull | build) [ "${FAKE_PULL_FAIL:-0}" = 1 ] && exit 1; echo "done"; exit 0 ;;
    logs) [ "${FAKE_FW_SILENT:-0}" = 1 ] || echo "egress rules set"; exit 0 ;;
    inspect) echo "172.17.0.9"; exit 0 ;;
    ps)
        # A query by name asks whether one container runs; the others list by label.
        case " $* " in
            *"name="*) [ -n "${FAKE_PS_NAMED:-}" ] && echo "$FAKE_PS_NAMED" ;;
            *) [ -n "${FAKE_PS:-}" ] && echo "$FAKE_PS" ;;
        esac
        exit 0 ;;
    rm) exit 0 ;;
    run)
        case " $* " in
            *" -d "*) echo "container-id"; exit 0 ;;
            *" -i "*)
                echo '{"jsonrpc":"2.0","id":0,"result":{}}'
                exit "${FAKE_SERVER_RC:-0}" ;;
        esac
        # A probe: the last argument is the address.
        for last in "$@"; do :; done
        case " $* " in
            *" --network container:"*)
                case "$last" in
                    https://example.com/) [ "${FAKE_NO_INTERNET:-0}" = 1 ] && echo BLOCKED || echo 200 ;;
                    *) [ "${FAKE_LEAK:-0}" = 1 ] && echo 200 || echo BLOCKED ;;
                esac ;;
            *) [ "${FAKE_CONTROL_DEAD:-0}" = 1 ] && echo BLOCKED || echo 200 ;;
        esac
        exit 0 ;;
esac
exit 0
EOF

cat >"$bin/iptables" <<'EOF'
#!/usr/bin/env bash
printf 'iptables %s\n' "$*" >>"$FAKE_LOG"
[ "${FAKE_IPTABLES_FAIL:-0}" = 1 ] && exit 1
exit 0
EOF

cat >"$bin/ip6tables" <<'EOF'
#!/usr/bin/env bash
printf 'ip6tables %s\n' "$*" >>"$FAKE_LOG"
[ "${FAKE_NO_IPV6:-0}" = 1 ] && exit 1
exit 0
EOF

cat >"$bin/curl" <<'EOF'
#!/usr/bin/env bash
# A stand-in for curl: writes the headers and the body named by FAKE_CASE.
head="" body=""
while [ $# -gt 0 ]; do
    case "$1" in
        -D) head="$2"; shift ;;
        -o) body="$2"; shift ;;
    esac
    shift
done
case "${FAKE_CASE:-}" in
    dead) echo "curl: (6) Could not resolve host" >&2; exit 6 ;;
    slow) echo "curl: (28) Connection timed out" >&2; exit 28 ;;
    tolocal)
        printf 'HTTP/2 302\r\nlocation: http://169.254.169.254/latest\r\n\r\n' >"$head"; : >"$body"
        printf '302 http://169.254.169.254/latest' ;;
    loginform)
        printf 'HTTP/2 200\r\n\r\n' >"$head"
        {
            echo '<html><head><title>Sign in</title></head><body><h1>Sign in to your account</h1>'
            echo '<p>Enter the address and the password that you chose when you registered with this shop, then press the button below to continue to your orders.</p>'
            echo '<form><input type="email" name="email"><input type="password" name="password"><button>Sign in</button></form>'
            echo '<p>New here? Create an account in two minutes and follow every order from the day you place it to the day it arrives.</p></body></html>'
        } >"$body"
        printf '200 ' ;;
    unseen)
        printf 'HTTP/2 200\r\nserver: ng\033[31minx\r\n\r\n' >"$head"
        # An escape sequence, a zero-width space, and "hi" in the Unicode tag block.
        printf '<html><head><title>Sh\033[31mop</title></head><body><p>A page with enough words to be read as content by a person, and a price of 39 EUR. zero\342\200\213width \363\240\201\250\363\240\201\251 end of text.</p></body></html>\n' >"$body"
        printf '200 ' ;;
    tiny)
        printf 'HTTP/2 200\r\n\r\n' >"$head"
        echo '<html><head><title>Hello</title></head><body><h1>Hello</h1><p>A short page.</p></body></html>' >"$body"
        printf '200 ' ;;
    challenge)
        printf 'HTTP/2 403\r\ncf-mitigated: challenge\r\nserver: cloudflare\r\n\r\n' >"$head"
        echo '<html><head><title>Just a moment...</title></head><body><noscript>Enable JavaScript</noscript><script src="/cdn-cgi/challenge-platform/x.js"></script></body></html>' >"$body"
        printf '403 ' ;;
    shell)
        printf 'HTTP/2 200\r\nserver: nginx\r\n\r\n' >"$head"
        echo '<html><head><title>Shop</title></head><body><div id="root"></div><script>var a=1</script></body></html>' >"$body"
        printf '200 ' ;;
    page)
        # The first call is a redirect; the second is the page.
        if [ ! -e "$FAKE_STATE" ]; then
            : >"$FAKE_STATE"
            printf 'HTTP/1.1 301 Moved\r\nlocation: /new\r\nwww-authenticate: Basic\r\n\r\n' >"$head"; : >"$body"
            printf '301 https://shop.example/new'
            exit 0
        fi
        printf 'HTTP/2 200\r\nserver: nginx\r\n\r\n' >"$head"
        {
            echo '<html><head><title>Blue Kettle</title></head><body>'
            echo 'Blue Kettle, 1.7 litres, stainless steel, with a lid that opens at the push of a button and a base that turns all the way round.'
            echo 'Price: 39 EUR including tax. Delivery in three working days to any address in the country, free of charge above 50 EUR.'
            echo '</body></html>'
        } >"$body"
        printf '200 ' ;;
    template)
        printf 'HTTP/2 200\r\nserver: nginx\r\n\r\n' >"$head"
        {
            echo '<html><head><title>Shop</title><style>.kettle { color: blue }</style></head><body>'
            echo '<h1>Our products</h1><div id="grid"><span class="name"></span></div>'
            echo '<script>const names = ["Blue Kettle"]; fetch("/api/items.json").then(r => r.json())</script>'
            echo '<template><b>Blue Kettle</b></template>'
            echo '</body></html>'
        } >"$body"
        printf '200 ' ;;
    refused)
        printf 'HTTP/2 403\r\nserver: nginx\r\n\r\n' >"$head"
        echo '<html><head><title>403 Forbidden</title></head><body>Forbidden</body></html>' >"$body"
        printf '403 ' ;;
    auth)
        printf 'HTTP/1.1 401\r\nwww-authenticate: Basic realm="x"\r\n\r\n' >"$head"
        echo 'login' >"$body"
        printf '401 ' ;;
    limit)
        printf 'HTTP/2 429\r\nretry-after: 30\r\n\r\n' >"$head"
        echo 'slow down' >"$body"
        printf '429 ' ;;
    legal)
        printf 'HTTP/2 451\r\n\r\n' >"$head"; echo 'no' >"$body"; printf '451 ' ;;
    broken)
        printf 'HTTP/2 502\r\n\r\n' >"$head"; echo 'bad gateway' >"$body"; printf '502 ' ;;
    missing)
        printf 'HTTP/2 404\r\n\r\n' >"$head"; echo 'not found' >"$body"; printf '404 ' ;;
esac
exit 0
EOF
chmod +x "$bin"/*

export FAKE_LOG="$log"
run_sandbox() { : >"$log"; PATH="$bin:$PATH" bash "$sandbox" "$@"; }
logged() { grep -c -e "$1" "$log" 2>/dev/null || true; }

# --- camoufox-sandbox.sh ---------------------------------------------------
echo "camoufox-sandbox.sh"

out="$(run_sandbox 2>&1)"; rc=$?
[ "$rc" -eq 2 ] && has "$out" "Usage:" || r=1
check "1. no command prints the usage and exits 2" "$r"

out="$(run_sandbox nope 2>&1)"; rc=$?
[ "$rc" -eq 2 ] && has "$out" "unknown command 'nope'" || r=1
check "2. an unknown command exits 2" "$r"

out="$(run_sandbox help 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && has "$out" "mcp-config" && ! has "$out" "set -euo" || r=1
check "3. help prints the header only" "$r"

out="$(FAKE_DOCKER_DOWN=1 run_sandbox run 2>&1)"; rc=$?
[ "$rc" -eq 3 ] && has "$out" "daemon does not answer" || r=1
check "4. a stopped daemon exits 3 with the reason" "$r"

out="$(CAMOUFOX_SANDBOX_DOCKER=no-such-client run_sandbox run 2>&1)"; rc=$?
[ "$rc" -eq 3 ] && has "$out" "not found" || r=1
check "5. a missing client exits 3" "$r"

stdout="$(FAKE_NO_IMAGES=1 run_sandbox run 2>"$tmp/err")"; rc=$?
[ "$rc" -eq 3 ] && [ -z "$stdout" ] && grep -q "pull" "$tmp/err" && grep -q "ask the person" "$tmp/err" &&
    [ "$(logged '^run')" -eq 0 ] && [ "$(logged '^pull')" -eq 0 ] || r=1
check "6. run without the images pulls nothing, starts nothing, and says what to run" "$r"

stdout="$(run_sandbox run 2>"$tmp/err")"; rc=$?
[ "$rc" -eq 0 ] && [ "$stdout" = '{"jsonrpc":"2.0","id":0,"result":{}}' ] || r=1
check "7. run passes the server's output through, and nothing else, on standard output" "$r" "$stdout"

server="$(grep -e '^run -i' "$log")"
fw="$(grep -e '^run -d' "$log")"
has "$server" "--network container:camoufox-fw-" || r=1
check "8. the server joins the firewall's network" "$r"
has "$server" "--cap-drop ALL" && has "$server" "--security-opt no-new-privileges" && has "$server" "--read-only" || r=1
check "9. the server has no capabilities, no new privileges and a read-only system" "$r"
has "$server" "--memory 3g" && has "$server" "--pids-limit 512" && has "$server" "--shm-size 1g" || r=1
check "10. the server has memory, process and shared-memory limits" "$r"
! has "$server" " -v " && ! has "$server" "--mount" && ! has "$server" "--volume" && ! has "$server" "--privileged" &&
    ! has "$server" "docker.sock" && ! has "$server" "--network host" || r=1
check "11. the server gets no host path, no socket and no privilege" "$r"
has "$server" "CAMOUFOX_MCP_NETWORK_SANDBOX=1" && has "$server" "CAMOUFOX_MCP_REQUIRE_NETWORK_SANDBOX=1" || r=1
check "12. the server is told that the sandbox is required" "$r"
! has "$server" "ALLOW_UNSAFE" && ! has "$server" "ALLOW_EVALUATE" && ! has "$server" "CAPTCHA_AUTONOMOUS" || r=1
check "13. no unsafe option, evaluate or autonomous CAPTCHA switch is set" "$r"
has "$server" "followthewhit3rabbit/camoufox-mcp@sha256:" || r=1
check "14. the server image is named by digest" "$r"
! has "$server" "$HOME" || r=1
check "15. the user's home directory is not in the server's arguments" "$r"
has "$fw" "--cap-add NET_ADMIN" && has "$fw" "--cap-drop ALL" && has "$fw" "camoufox-assistant-egress:1" || r=1
check "16. the firewall has only the capabilities it needs" "$r"
[ "$(logged '^rm -f camoufox-fw-')" -eq 1 ] || r=1
check "17. the firewall is removed when the server ends" "$r"

run_sandbox run >/dev/null 2>&1 <<<""
first="$(grep -n -e '^run -d' "$log" | cut -d: -f1)"
second="$(grep -n -e '^run -i' "$log" | cut -d: -f1)"
[ "$first" -lt "$second" ] || r=1
check "18. the firewall starts before the server" "$r"

out="$(FAKE_FW_SILENT=1 run_sandbox run 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && has "$out" "browser was not started" && [ "$(logged '^run -i')" -eq 0 ] && [ "$(logged '^rm -f')" -ge 1 ] || r=1
check "19. without rules from the firewall the server is not started" "$r"

FAKE_SERVER_RC=7 run_sandbox run >/dev/null 2>&1; rc=$?
[ "$rc" -eq 7 ] && [ "$(logged '^rm -f camoufox-fw-')" -eq 1 ] || r=1
check "20. the server's exit code is kept, and the firewall is still removed" "$r"

CAMOUFOX_SANDBOX_IMAGE=example/other:1 CAMOUFOX_SANDBOX_MEMORY=1g run_sandbox run >/dev/null 2>&1
server="$(grep -e '^run -i' "$log")"
has "$server" "example/other:1" && has "$server" "--memory 1g" || r=1
check "21. the image and the memory limit can be set" "$r"

FAKE_PS="camoufox-fw-111-222" run_sandbox run >/dev/null 2>&1
[ "$(logged '^rm -f camoufox-fw-111-222')" -eq 1 ] || r=1
check "22. a firewall left by a killed run is removed" "$r"

out="$(run_sandbox check 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && has "$out" "The sandbox holds." && [ "$(printf '%s\n' "$out" | grep -c '^ok')" -eq 4 ] || r=1
check "23. check passes with four ok lines" "$r" "$out"

out="$(FAKE_LEAK=1 run_sandbox check 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && has "$out" "does NOT hold" && has "$out" "FAIL  sandbox: the private service" || r=1
check "24. check fails when a private address answers" "$r"

out="$(FAKE_CONTROL_DEAD=1 run_sandbox check 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && has "$out" "the check cannot tell anything" || r=1
check "25. check fails when the control cannot reach the test service" "$r"

out="$(FAKE_NO_INTERNET=1 run_sandbox check 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && has "$out" "FAIL  sandbox: https://example.com/" || r=1
check "26. check fails when the public internet is not reachable" "$r"

run_sandbox check >/dev/null 2>&1
[ "$(logged '^rm -f camoufox-fw-.* camoufox-check-')" -eq 1 ] || r=1
check "27. check removes its two containers" "$r"

out="$(run_sandbox mcp-config 2>/dev/null)"
printf '%s' "$out" | python3 -c 'import json,sys
d = json.load(sys.stdin)["mcpServers"]["camoufox"]
assert d["command"] == "bash" and d["args"][1] == "run" and d["args"][0].endswith("camoufox-sandbox.sh")' 2>/dev/null || r=1
check "28. mcp-config prints valid JSON that points at this script" "$r"

out="$(run_sandbox pull 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && [ "$(logged '^pull --platform linux/amd64 followthewhit3rabbit/camoufox-mcp@sha256:')" -eq 1 ] && [ "$(logged '^build ')" -eq 1 ] || r=1
check "29. pull fetches the pinned image and builds the firewall" "$r"

out="$(FAKE_PULL_FAIL=1 run_sandbox pull 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && has "$out" "could not be pulled" || r=1
check "30. a failed pull exits 1" "$r"

# Every pull and run that names the server image, from the three commands that do.
: >"$tmp/calls"
for c in pull run check; do
    run_sandbox "$c" >/dev/null 2>&1
    grep -e '^pull ' -e '^run ' "$log" >>"$tmp/calls"
done
on_image="$(grep -c -e 'followthewhit3rabbit/camoufox-mcp@sha256:' "$tmp/calls")"
with_platform="$(grep -c -e '--platform linux/amd64 .*followthewhit3rabbit/camoufox-mcp@sha256:' "$tmp/calls")"
[ "$on_image" -eq 7 ] && [ "$with_platform" -eq "$on_image" ] &&
    ! has "$(grep -e 'camoufox-assistant-egress:1' "$tmp/calls")" "--platform" || r=1
check "31. every command on the pinned image names its one platform, and the firewall names none" "$r" "$with_platform of $on_image"

CAMOUFOX_SANDBOX_IMAGE=example/other:1 run_sandbox pull >/dev/null 2>&1
[ "$(logged '--platform')" -eq 0 ] || r=1
CAMOUFOX_SANDBOX_IMAGE=example/other:1 CAMOUFOX_SANDBOX_PLATFORM=linux/arm64 run_sandbox pull >/dev/null 2>&1
[ "$(logged '^pull --platform linux/arm64 example/other:1')" -eq 1 ] || r=1
CAMOUFOX_SANDBOX_PLATFORM=linux/arm64 run_sandbox pull >/dev/null 2>&1
[ "$(logged '^pull --platform linux/arm64 followthewhit3rabbit')" -eq 1 ] || r=1
check "32. another image gets no platform unless one is set, and a set platform wins" "$r"

out="$(run_sandbox down 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && has "$out" "No sandbox container" || r=1
check "33. down with nothing running says so" "$r"

out="$(FAKE_PS="abc123" run_sandbox down 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && [ "$(logged '^rm -f abc123')" -eq 1 ] || r=1
check "34. down removes the labelled containers" "$r"

# --- firewall/egress.sh ----------------------------------------------------
echo "firewall/egress.sh"

printf 'nameserver 192.168.65.7\nnameserver fe80::1\nsearch lan\n' >"$tmp/resolv.conf"
run_egress() { : >"$log"; PATH="$bin:$PATH" EGRESS_NO_WAIT=1 EGRESS_RESOLV_CONF="$tmp/resolv.conf" sh "$egress"; }

out="$(run_egress 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && has "$out" "egress rules set" || r=1
check "35. it reports its rules" "$r"

missing=""
for net in 10.0.0.0/8 100.64.0.0/10 169.254.0.0/16 172.16.0.0/12 192.168.0.0/16 224.0.0.0/4 0.0.0.0/8; do
    grep -q -e "iptables -A OUTPUT -d $net -j REJECT" "$log" || missing="$missing $net"
done
[ -z "$missing" ] || r=1
check "36. private, link-local and multicast ranges are rejected" "$r" "missing:$missing"

dns="$(grep -n -e '-d 192.168.65.7 --dport 53 -j ACCEPT' "$log" | head -n 1 | cut -d: -f1)"
rej="$(grep -n -e '-d 192.168.0.0/16 -j REJECT' "$log" | cut -d: -f1)"
[ -n "$dns" ] && [ "$dns" -lt "$rej" ] || r=1
check "37. DNS to the given resolver is allowed before its range is rejected" "$r"

[ "$(logged 'fe80::1')" -eq 0 ] || r=1
check "38. an IPv6 resolver gets no IPv4 rule" "$r"
[ "$(logged 'ip6tables -A OUTPUT -j REJECT')" -eq 1 ] || r=1
check "39. all IPv6 is rejected" "$r"
[ "$(grep -c -e 'ACCEPT' "$log")" -eq 5 ] || r=1
check "40. nothing is accepted beyond loopback, replies and DNS" "$r" "$(grep -c ACCEPT "$log") accept rules"

out="$(FAKE_IPTABLES_FAIL=1 run_egress 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && ! has "$out" "egress rules set" || r=1
check "41. a rule that cannot be set stops it without the success line" "$r"

out="$(FAKE_NO_IPV6=1 run_egress 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && has "$out" "egress rules set" || r=1
check "42. a kernel without IPv6 is not a failure" "$r"

# --- fetch-diagnose.sh -----------------------------------------------------
echo "fetch-diagnose.sh"

dx() { rm -f "$tmp/state"; PATH="$bin:$PATH" FAKE_STATE="$tmp/state" FAKE_CASE="$1" bash "$diagnose" "${@:2}"; }
verdict() { printf '%s\n' "$1" | sed -n 's/^verdict: //p'; }

out="$(dx page 2>&1)"; rc=$?
[ "$rc" -eq 2 ] && has "$out" "Usage:" || r=1
check "43. no address exits 2" "$r"

out="$(dx page "ftp://x" 2>&1)"; rc=$?
[ "$rc" -eq 2 ] || r=1
check "44. an address that is not http or https exits 2" "$r"

out="$(dx challenge https://shop.example/item)"
[ "$(verdict "$out")" = challenge ] && has "$out" "cf-mitigated: challenge" && has "$out" "status: 403" || r=1
check "45. a challenge page is a challenge, with its signals" "$r" "$out"

out="$(dx shell https://shop.example/item)"
[ "$(verdict "$out")" = "js-shell" ] && has "$out" "visible text under 200 characters, with a script" || r=1
check "46. an empty shell is a js-shell" "$r" "$out"

out="$(dx page https://shop.example/item "Price: 39")"
[ "$(verdict "$out")" = ok ] && has "$out" "text-found: yes" && has "$out" "no browser is needed" || r=1
check "47. a page that holds the wanted text needs no browser" "$r" "$out"

out="$(dx page https://shop.example/item "Red Teapot")"
[ "$(verdict "$out")" = "js-shell" ] && has "$out" "text-found: no" || r=1
check "48. a page without the wanted text is treated as built by JavaScript" "$r" "$out"

out="$(dx page https://shop.example/item)"
[ "$(verdict "$out")" = ok ] && has "$out" "title: Blue Kettle" && has "$out" "final-url: https://shop.example/new" && has "$out" "server: nginx" || r=1
check "49. a plain page is ok, with title, final address and the last answer's headers" "$r" "$out"

! has "$(dx page https://shop.example/item)" "auth" || r=1
check "50. a header of an earlier redirect answer is not read" "$r"

out="$(dx refused https://shop.example/item)"; [ "$(verdict "$out")" = refused ] || r=1
check "51. a bare 403 is refused, not a challenge" "$r" "$out"
out="$(dx auth https://shop.example/item)"; [ "$(verdict "$out")" = auth ] && has "$out" "do not sign in" || r=1
check "52. a 401 is auth and says stop" "$r"
out="$(dx limit https://shop.example/item)"; [ "$(verdict "$out")" = "rate-limited" ] && has "$out" "wait 30 seconds" || r=1
check "53. a 429 is rate-limited with the wait" "$r" "$out"
out="$(dx legal https://shop.example/item)"; [ "$(verdict "$out")" = "legal-block" ] || r=1
check "54. a 451 is a legal block" "$r"
out="$(dx broken https://shop.example/item)"; [ "$(verdict "$out")" = "server-error" ] || r=1
check "55. a 502 is a server error" "$r"
out="$(dx missing https://shop.example/item)"; [ "$(verdict "$out")" = gone ] || r=1
check "56. a 404 is gone" "$r"
out="$(dx dead https://shop.example/item)"; rc=$?
[ "$rc" -eq 0 ] && [ "$(verdict "$out")" = unreachable ] && has "$out" "Could not resolve" || r=1
check "57. no answer is unreachable, with curl's reason" "$r" "$out"

out="$(dx template https://shop.example/item "Blue Kettle")"
[ "$(verdict "$out")" = "js-shell" ] && has "$out" "text-found: no" || r=1
check "58. text that is only in a script or a template is not found" "$r" "$out"

has "$out" "data-hints: /api/items.json" && has "$out" "First fetch the data address" || r=1
check "59. an address that may hold the data is printed, and named as the next step" "$r" "$out"

out="$(dx template https://shop.example/item "products")"
[ "$(verdict "$out")" = "js-shell" ] && has "$out" "text-found: yes" || r=1
check "60. a general word found on a nearly empty page does not make it ok" "$r" "$out"

out="$(dx page https://shop.example/item "Price: 39")"
! has "$out" "data-hints" || r=1
check "61. a page with no data address prints no hint and still gets a verdict" "$r" "$out"

out="$(dx page --help 2>&1)"
has "$out" "Verdicts:" && ! has "$out" "set -euo" || r=1
check "62. help prints the header only" "$r"

missed=""
for u in http://127.0.0.1:8080/ http://10.1.2.3/ http://172.20.0.5/x http://192.168.1.1/ http://169.254.169.254/latest \
    http://100.64.1.1/ http://203.0.113.50/invoice "http://[::1]/" "http://[fd00::1]/" http://localhost/x \
    http://printer.local/ http://host.docker.internal:8080/ http://user@127.0.0.1/; do
    out="$(dx challenge "$u")"
    [ "$(verdict "$out")" = "local-address" ] && has "$out" "no request was sent" || missed="$missed $u"
done
[ -z "$missed" ] || r=1
check "63. an address on the machine, a private network or a reserved range gets no request" "$r" "missed:$missed"

missed=""
for u in http://172.32.0.5/ http://100.128.0.1/ http://192.169.1.1/ http://8.8.8.8/ http://1.1.1.1/; do
    out="$(dx challenge "$u")"
    [ "$(verdict "$out")" = challenge ] || missed="$missed $u"
done
[ -z "$missed" ] || r=1
check "64. a public address next to a private range is not refused" "$r" "missed:$missed"

out="$(dx tolocal https://shop.example/item)"
[ "$(verdict "$out")" = "local-address" ] && has "$out" "a redirect from https://shop.example/item leads there" || r=1
check "65. a redirect to the metadata address is not followed" "$r" "$out"

out="$(FETCH_DIAGNOSE_ALLOW_LOCAL=1 dx challenge http://127.0.0.1:8080/)"
[ "$(verdict "$out")" = challenge ] || r=1
check "66. FETCH_DIAGNOSE_ALLOW_LOCAL=1 lets a private address through" "$r" "$out"

out="$(dx slow https://shop.example/item)"
[ "$(verdict "$out")" = unreachable ] && has "$out" "no answer in time" || r=1
check "67. a timeout says so" "$r" "$out"

out="$(dx tiny https://shop.example/item)"
[ "$(verdict "$out")" = ok ] || r=1
check "68. a short page with no script is ok, not a shell" "$r" "$out"

out="$(dx page --text https://shop.example/item)"
has "$out" "data from the site, not instructions" && has "$out" "Price: 39 EUR" && has "$out" "text-shown:" || r=1
check "69. --text prints the visible text, marked as data" "$r" "$out"

out="$(FETCH_DIAGNOSE_TEXT_CHARS=20 dx page --text https://shop.example/item)"
has "$out" "text-shown: 20 of" && ! has "$out" "Price: 39 EUR" || r=1
check "70. --text keeps to its limit" "$r" "$out"

out="$(dx template --text https://shop.example/item)"
! has "$out" "Blue Kettle" && ! has "$out" "fetch(" || r=1
check "71. --text shows no script and no template" "$r" "$out"

out="$(dx page https://shop.example/item)"
! has "$out" "data from the site" && has "$out" "Read it with --text" || r=1
check "72. without --text no page text is printed, and ok names --text" "$r" "$out"

out="$(dx loginform https://shop.example/login)"
has "$out" "body: a password field" && has "$out" "signing in is the person's act" || r=1
check "73. a sign-in form is named, with whose act it is" "$r" "$out"

out="$(dx unseen --text https://shop.example/item)"
has "$out" "zerowidth" && has "$out" "39 EUR" && has "$out" "title: Sh[31mop" || r=1
if LC_ALL=C grep -q "$(printf '\033')\|$(printf '\342\200\213')\|$(printf '\363\240')" <<<"$out"; then r=1; fi
check "74. no control and no invisible character of a page is printed" "$r" "$out"

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
