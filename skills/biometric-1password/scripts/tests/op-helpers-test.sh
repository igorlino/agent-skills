#!/usr/bin/env bash
# shellcheck disable=SC2016  # the single-quoted scripts below are expanded by the shells under test
# Self-test for ../op-helpers.sh — runs with a STUBBED `op`, so it needs no
# 1Password session, no desktop app, and no network. Safe in CI.
#
# WHAT IT PINS (each of these is a portability guarantee the library claims
# in its header; without this test they are prose that rots on the next edit):
#   1. Runs under macOS stock bash 3.2 AND bash 5.x AND zsh.
#   2. Sourcing does NOT mutate the caller's shell options (no set -e/-u leak).
#   3. Argument guards RETURN non-zero instead of killing the caller's script.
#   4. Empty-output-at-exit-0 from `op` is treated as FAILURE (wrong-field /
#      settle-race case), not passed through as a valid secret.
#   5. `jq` is OPTIONAL: op_read_field works without it; jq-requiring helpers
#      degrade with rc=3 and an actionable message.
#   6. The portable timeout resolver works with NO `timeout`/`gtimeout` on
#      PATH, and still works with no `perl` either.
#
# Usage: bash scripts/tests/op-helpers-test.sh
# Exit:  0 = all pass, 1 = one or more failures.

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
lib="${here}/../op-helpers.sh"
[[ -f "${lib}" ]] || { echo "FATAL: library not found at ${lib}" >&2; exit 1; }

work="$(mktemp -d)"
trap 'rm -rf "${work}"' EXIT
pass=0; fail=0; skipped=0

ok()   { pass=$((pass+1)); printf '  PASS  %s\n' "$1"; }
bad()  { fail=$((fail+1)); printf '  FAIL  %s\n' "$1" >&2; }
skip() { skipped=$((skipped+1)); printf '  SKIP  %s\n' "$1"; }
check() { if [[ "$2" == "$3" ]]; then ok "$1"; else bad "$1 (got [$2], want [$3])"; fi; }

# --- stub `op` -------------------------------------------------------------
# Mimics the real CLI's contract (op 2.42.0), including the nasty case: EMPTY
# OUTPUT AT EXIT 0 for a field that exists and holds nothing. A field the item
# does not have is an error (exit 1), as is any other reference here.
mkdir -p "${work}/bin"
cat > "${work}/bin/op" <<'STUB'
#!/bin/bash
# absolute shebang on purpose: the minimal-PATH cases below deliberately drop
# /usr/bin, and `#!/usr/bin/env bash` would then fail to locate bash.
case "${1:-}" in
  --version) echo "2.42.0"; exit 0 ;;
  whoami)    exit 0 ;;
  read)
    for a in "$@"; do
      [[ "$a" == "op://V/I/good" ]] && { printf 'S3CRET'; exit 0; }
      [[ "$a" == "op://V/I/emptyfield" ]] && exit 0   # empty at rc 0
    done
    exit 1 ;;
  item)
    for a in "$@"; do
      [[ "$a" == "label=password" ]] && { printf 'pw-no-jq'; exit 0; }
    done
    echo '{"category":"LOGIN","fields":[{"label":"password","value":"pw"}]}'; exit 0 ;;
esac
exit 1
STUB
chmod +x "${work}/bin/op"

# --- assertions run inside each target shell -------------------------------
cat > "${work}/cases.sh" <<'CASES'
# NOTE: deliberately NO `set -e` here — case 2 depends on the caller's
# options being untouched by sourcing the library.
lib="$1"; stub="$2"
export PATH="${stub}:${PATH}"
export OP_ACCOUNT_FULL="team.example.1password.com"
. "${lib}"

# 2. sourcing must not have enabled set -e (a non-zero command must not exit)
(exit 3); echo "opts-preserved:continued-after-nonzero"
# ...nor set -u (referencing an unset var must not be fatal)
echo "opts-preserved:unset-ok:[${THIS_VAR_IS_UNSET:-}]"

# happy path
v="$(op_read_biometric 'op://V/I/good' 2>/dev/null)"; echo "read:[${v}]"
# 4. empty-at-rc-0 must be a FAILURE
op_read_biometric 'op://V/I/emptyfield' >/dev/null 2>&1; echo "empty-rc0:[$?]"
# byte-length only
echo "len:[$(op_preflight_len 'op://V/I/good' 2>/dev/null)]"
# 3. arg guard returns, does not kill the shell
op_read_biometric >/dev/null 2>&1; echo "argguard:[$?]"
echo "still-alive:yes"
# 5. jq-free retrieval
echo "nojq-read:[$(op_read_field 'I' 'V' 'password' 2>/dev/null)]"
# category convention table
echo "cat-login:[$(op_field_for_category LOGIN)]"
CASES

run_cases() { # $1=shell binary  -> prints case output
  "$1" "${work}/cases.sh" "${lib}" "${work}/bin" 2>/dev/null
}

assert_common() { # $1=label prefix  $2=output
  local p="$1" out="$2"
  case "${out}" in *"opts-preserved:continued-after-nonzero"*) ok "${p}: no set -e leaked into caller";; *) bad "${p}: set -e leaked into caller";; esac
  case "${out}" in *"opts-preserved:unset-ok:[]"*)             ok "${p}: no set -u leaked into caller";; *) bad "${p}: set -u leaked into caller";; esac
  case "${out}" in *"read:[S3CRET]"*)                          ok "${p}: read happy path";;              *) bad "${p}: read happy path";; esac
  case "${out}" in *"empty-rc0:[1]"*)                          ok "${p}: empty-at-rc0 treated as failure";; *) bad "${p}: empty-at-rc0 NOT caught";; esac
  case "${out}" in *"len:[6]"*)                                ok "${p}: byte-length preflight";;         *) bad "${p}: byte-length preflight";; esac
  case "${out}" in *"argguard:[2]"*)                           ok "${p}: arg guard returns rc=2";;        *) bad "${p}: arg guard rc";; esac
  case "${out}" in *"still-alive:yes"*)                        ok "${p}: arg guard did not kill shell";;  *) bad "${p}: arg guard KILLED shell";; esac
  case "${out}" in *"nojq-read:[pw-no-jq]"*)                   ok "${p}: jq-free op_read_field";;         *) bad "${p}: jq-free op_read_field";; esac
  case "${out}" in *"cat-login:[password]"*)                   ok "${p}: category->field table";;         *) bad "${p}: category->field table";; esac
}

echo "== shell matrix =="
shells=()
[[ -x /bin/bash ]] && shells+=(/bin/bash)                       # macOS stock 3.2
for cand in /opt/homebrew/bin/bash /usr/local/bin/bash; do [[ -x "${cand}" ]] && shells+=("${cand}"); done
command -v zsh >/dev/null 2>&1 && shells+=("$(command -v zsh)")  # macOS default shell
for sh in "${shells[@]}"; do
  ver="$("${sh}" -c 'echo ${BASH_VERSION:-${ZSH_VERSION:-?}}' 2>/dev/null || echo '?')"
  echo "-- ${sh} (${ver})"

  # PIN #1 (load-bearing): the library must SOURCE CLEANLY — exit 0 AND no
  # stderr. Without this, a bash-4-only construct (declare -A, mapfile, ${x,,})
  # only emits a runtime error on the offending line while every function
  # defined ABOVE it still works, so behavioural assertions all pass and the
  # 3.2-compat guarantee silently rots. Caught exactly that false-negative
  # while building this test.
  src_err="$("${sh}" -c '. "$1"' _ "${lib}" 2>&1 >/dev/null || true)"
  src_rc=0; "${sh}" -c '. "$1"' _ "${lib}" >/dev/null 2>&1 || src_rc=$?
  if [[ -z "${src_err}" && "${src_rc}" -eq 0 ]]; then
    ok "${sh##*/}: library sources cleanly (no stderr, rc 0)"
  else
    bad "${sh##*/}: library did NOT source cleanly (rc=${src_rc}, stderr: ${src_err})"
  fi

  assert_common "${sh##*/}" "$(run_cases "${sh}")"
done

echo "== jq absent (macOS 14 and earlier ship no /usr/bin/jq) =="
# Simulate absence by dropping /usr/bin (where jq, perl and GNU-ish tools live)
# from PATH entirely. /bin keeps a shell; the stub `op` uses an absolute shebang.
minimal="${work}/bin:/bin"
nojq_out="$(PATH="${minimal}" /bin/bash -c '
  export OP_ACCOUNT_FULL=x; . "$1"
  command -v jq >/dev/null 2>&1 && { echo "jq-still-present"; exit 0; }
  printf "nojq-read:[%s]\n" "$(op_read_field "I" "V" "password" 2>/dev/null)"
  op_item_category "I" "V" >/dev/null 2>&1; echo "jqguard:[$?]"
' _ "${lib}" 2>/dev/null || true)"
if [[ "${nojq_out}" == *"jq-still-present"* ]]; then
  # Where /bin and /usr/bin are one directory (most Linux systems), dropping
  # /usr/bin from PATH removes nothing.
  skip "jq-absent: this host cannot hide jq by dropping /usr/bin from PATH"
else
  case "${nojq_out}" in *"nojq-read:[pw-no-jq]"*) ok "jq-absent: op_read_field still works";; *) bad "jq-absent: op_read_field (got: ${nojq_out})";; esac
  case "${nojq_out}" in *"jqguard:[3]"*)          ok "jq-absent: jq helper degrades rc=3";;   *) bad "jq-absent: jq helper rc (got: ${nojq_out})";; esac
fi

echo "== portable timeout resolver =="
# Stock macOS has no timeout/gtimeout, so there the default PATH exercises the
# perl branch; on Linux the same case runs through GNU timeout.
to_out="$(PATH="${work}/bin:/usr/bin:/bin" /bin/bash -c '
  export OP_ACCOUNT_FULL=x; . "$1"
  op_read_biometric "op://V/I/good" 2>/dev/null
' _ "${lib}" 2>/dev/null || true)"
check "timeout resolver: resolves a timeout command (perl branch on macOS)" "${to_out}" "S3CRET"

# Neither timeout NOR perl (no /usr/bin): must still run uncapped, not error.
noperl_out="$(PATH="${minimal}" /bin/bash -c '
  export OP_ACCOUNT_FULL=x; . "$1"
  command -v perl >/dev/null 2>&1 && { echo "perl-still-present"; exit 0; }
  op_read_biometric "op://V/I/good" 2>/dev/null
' _ "${lib}" 2>/dev/null || true)"
if [[ "${noperl_out}" == *"perl-still-present"* ]]; then
  skip "timeout resolver: this host cannot hide perl by dropping /usr/bin from PATH"
else
  check "timeout resolver: degrades to uncapped with no perl" "${noperl_out}" "S3CRET"
fi

echo
echo "== ${pass} passed, ${fail} failed, ${skipped} skipped =="
[[ "${fail}" -eq 0 ]]
