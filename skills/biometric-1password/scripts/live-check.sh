#!/bin/bash
# LIVE validation against the real 1Password desktop app — the one thing the
# stubbed self-test (tests/op-helpers-test.sh) cannot cover.
#
# Answers four questions no hermetic test can:
#   1. Does the desktop-app authorization prompt actually reach this shell?
#   2. Does the FIRST read after approval return EMPTY at exit 0? -> decides
#      whether the retry-on-empty guard matters on this machine.
#   3. How long does a COLD approval really take? -> calibrates the timeout.
#   4. Does the approval carry over to a NEW process? -> tells an agent whether
#      each tool call will prompt again.
#
# Run it ON THE MACHINE RUNNING THE DESKTOP APP, in the operator's own
# terminal or an agent shell on that same machine. It NEVER prints a secret —
# byte lengths only.
#
# Usage:
#   bash scripts/live-check.sh 'op://<Vault>/<Item>/<field>' [account-address]
#
# Exit: 0 = the pattern works here; 1 = it does not (message explains).

lib="$(cd "$(dirname "$0")" && pwd)/op-helpers.sh"
ref="${1:-}"
acct="${2:-${OP_ACCOUNT_FULL:-${OP_ACCOUNT:-}}}"

if [[ -z "${ref}" ]]; then
  echo "usage: bash scripts/live-check.sh 'op://<Vault>/<Item>/<field>' [account-address]" >&2
  echo "  use an item made for this test, not a real credential; nothing is written." >&2
  exit 1
fi
if [[ -z "${acct}" ]]; then
  echo "No account given. Pass it as arg 2, or export OP_ACCOUNT." >&2
  echo "Available accounts:" >&2; op account list 2>/dev/null >&2
  exit 1
fi
[[ -f "${lib}" ]] || { echo "library not found at ${lib}" >&2; exit 1; }

echo "== preconditions =="
command -v op >/dev/null 2>&1 || { echo "  FAIL  'op' not on PATH"; exit 1; }
echo "  ok    op $(op --version)"

# The desktop app must be RUNNING for app integration to work at all.
# The process name differs by platform: "1Password" on macOS, "1password" on
# Linux, "1Password.exe" on Windows (seen from WSL through tasklist.exe).
if pgrep -x "1Password" >/dev/null 2>&1 || pgrep -x "1password" >/dev/null 2>&1 ||
   { command -v tasklist.exe >/dev/null 2>&1 &&
     tasklist.exe /FI "IMAGENAME eq 1Password.exe" 2>/dev/null | grep -i '1Password.exe' >/dev/null; }; then
  echo "  ok    1Password desktop app is running"
else
  echo "  WARN  could not see a running 1Password desktop app."
  echo "        App integration needs it; start it before continuing."
fi
if tty >/dev/null 2>&1; then
  echo "  note  this shell has a terminal: $(tty)"
else
  echo "  note  this shell has NO terminal (typical for an agent tool call)"
fi
echo "  note  account = ${acct}"
echo

# ---------------------------------------------------------------------------
# PHASE 1 — the empty-first-read probe.
# Deliberately NO warm-up: the read below must be the FIRST authenticated
# call, otherwise a warm-up absorbs the race and the probe proves nothing.
# ---------------------------------------------------------------------------
echo "== phase 1: cold read (empty-first-read probe) =="
echo "  >>> A 1Password authorization prompt is about to appear."
echo "  >>> Approve it: fingerprint, Apple Watch, Windows Hello or password, whatever this machine asks for."
echo "  >>> (No prompt means a session was already authorized; wait 10 minutes for a cold run.)"
echo

start=${SECONDS}
cold="$(OP_BIOMETRIC_UNLOCK_ENABLED=true op read --no-newline "${ref}" \
          --account "${acct}" 2>/dev/null)"
cold_rc=$?
elapsed=$(( SECONDS - start ))

cold_len=${#cold}
unset cold   # drop the value immediately; only its length matters from here

echo "  approval + read took ${elapsed}s (exit ${cold_rc}, ${cold_len} bytes)"
race=no
if [[ "${cold_rc}" -ne 0 ]]; then
  echo "  FAIL  the cold read did not succeed."
  echo "        exit 124/142 = timed out (prompt not approved in time)."
  echo "        otherwise see references/diagnostics.md, checks 1-5."
  exit 1
elif [[ "${cold_len}" -eq 0 ]]; then
  race=yes
  echo "  RACE CONFIRMED: first read returned EMPTY at exit 0."
  echo "        -> the warm-up + retry-on-empty mitigation IS required here."
  echo "        -> never treat an empty result as a valid secret."
else
  echo "  ok    first read returned a non-empty value on this machine"
  echo "        (no empty first read observed in THIS run — it is intermittent,"
  echo "         so keep the retry-on-empty guard regardless)"
fi
echo

# ---------------------------------------------------------------------------
# PHASE 2 — warm session: the library's normal path.
# ---------------------------------------------------------------------------
echo "== phase 2: warm read via the library =="
export OP_ACCOUNT_FULL="${acct}"
# shellcheck source=/dev/null
. "${lib}"

start=${SECONDS}
len="$(op_preflight_len "${ref}" 2>/dev/null)"
warm_elapsed=$(( SECONDS - start ))

if [[ "${len:-0}" -gt 0 ]]; then
  echo "  ok    op_preflight_len -> ${len} bytes in ${warm_elapsed}s (value never printed)"
else
  echo "  FAIL  op_preflight_len returned ${len:-0} bytes on a warm session"
  exit 1
fi

# The retry wrapper must also succeed (this is the shape recipes should use).
if rlen="$(op_read_with_retry "${ref}" 2>/dev/null)" && [[ -n "${rlen}" ]]; then
  echo "  ok    op_read_with_retry resolved ${#rlen} bytes"
  unset rlen
else
  echo "  FAIL  op_read_with_retry did not resolve"
  exit 1
fi
echo

# ---------------------------------------------------------------------------
# PHASE 3 — does the approval reach a new process?
# A script cannot see a prompt, only how long the read took. The operator is
# the witness: a prompt here means every agent tool call will prompt.
# ---------------------------------------------------------------------------
echo "== phase 3: read from a new process =="
echo "  >>> If ANOTHER prompt appears now, approvals do not carry over between"
echo "  >>> processes in this harness: batch the reads in one invocation."
start=${SECONDS}
new_len="$(OP_ACCOUNT_FULL="${acct}" bash -c '. "$1"; op_preflight_len "$2" 2>/dev/null' _ "${lib}" "${ref}")"
new_elapsed=$(( SECONDS - start ))
if [[ "${new_len:-0}" -gt 0 ]]; then
  echo "  ok    new process -> ${new_len} bytes in ${new_elapsed}s"
else
  echo "  FAIL  a new process could not read (${new_len:-0} bytes in ${new_elapsed}s)"
  exit 1
fi
echo

# ---------------------------------------------------------------------------
# Verdict + timeout calibration.
# ---------------------------------------------------------------------------
echo "== verdict =="
echo "  The desktop-prompt pattern WORKS from this shell on this machine."
echo "  empty first read this run     : ${race}"
echo "  read from a new process       : ${new_elapsed}s (compare with the warm read; much longer means it prompted)"
echo "  cold approval+read            : ${elapsed}s"
echo "  warm read                     : ${warm_elapsed}s"
suggest=$(( (elapsed + 5) * 3 ))
[[ "${suggest}" -lt 30 ]] && suggest=30
echo
echo "  Timeout guidance: the 120s default is safe. Measured cold time was"
echo "  ${elapsed}s, so ~${suggest}s would also be comfortable if you want a"
echo "  tighter bound that still fits under a short agent tool-call limit."
echo "  Warm reads finish in ~${warm_elapsed}s; 5-10s is fine once warm."
