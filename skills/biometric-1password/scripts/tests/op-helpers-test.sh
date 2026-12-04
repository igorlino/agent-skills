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
#   7. Account routing: an explicit account wins; one signed-in account needs
#      no lookup; with several, the vault picks the account, a vault in two
#      accounts is an error, the answer is cached (0600) and reused.
#   8. WSL: with only `op.exe` on the PATH, sourcing defines an `op` function
#      that keeps the bytes and the exit code, strips carriage returns,
#      forwards OP_* variables through WSLENV, and passes stdin through.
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

# --- a PATH with only the tools named ------------------------------------------
# Lets a case hide jq, perl or timeout on any host: on most Linux systems /bin
# and /usr/bin are one directory, so dropping /usr/bin from PATH hides nothing.
make_tools() { # $1=dir, then tool names; a tool the host lacks is left out
  local dir="$1" t p; shift; mkdir -p "${dir}"
  for t in "$@"; do p="$(command -v "${t}" 2>/dev/null)" || continue; ln -sf "${p}" "${dir}/${t}"; done
}
base_tools=(awk grep tr head cat mkdir mv chmod dirname env wc sed ls cut rm od)
make_tools "${work}/tools-min" "${base_tools[@]}"
make_tools "${work}/tools-full" "${base_tools[@]}" jq timeout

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
# A PATH with the stub and a few tools, and no jq, perl or timeout. The stub
# `op` uses an absolute shebang, so it needs no shell on the PATH.
minimal="${work}/bin:${work}/tools-min"
nojq_out="$(PATH="${minimal}" /bin/bash -c '
  export OP_ACCOUNT_FULL=x; . "$1"
  command -v jq >/dev/null 2>&1 && { echo "jq-still-present"; exit 0; }
  printf "nojq-read:[%s]\n" "$(op_read_field "I" "V" "password" 2>/dev/null)"
  op_item_category "I" "V" >/dev/null 2>&1; echo "jqguard:[$?]"
' _ "${lib}" 2>/dev/null || true)"
if [[ "${nojq_out}" == *"jq-still-present"* ]]; then
  bad "jq-absent: the minimal PATH still exposes jq"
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
  bad "timeout resolver: the minimal PATH still exposes perl"
else
  check "timeout resolver: degrades to uncapped with no perl" "${noperl_out}" "S3CRET"
fi

# --- account routing ----------------------------------------------------------
mkdir -p "${work}/bin-route"
cat > "${work}/bin-route/op" <<'STUB'
#!/bin/bash
# Two accounts: acme holds Infra, Private and "My Vault"; my holds Private and
# Home. Lines end in CRLF, as op.exe's do. `read` prints the account it got.
printf '%s\n' "$*" >> "${OP_STUB_LOG:-/dev/null}"
acct=""; prev=""; json=0
for a in "$@"; do [[ "${prev}" == --account ]] && acct="${a}"; [[ "${a}" == --format=json ]] && json=1; prev="${a}"; done
case "${1:-}" in
  account)
    printf 'URL                   EMAIL           USER ID\r\n'
    printf 'acme.1password.com    a@example.com   AAAA\r\n'
    [[ "${OP_STUB_ONE:-0}" == 1 ]] || printf 'my.1password.com      b@example.com   BBBB\r\n'
    exit 0 ;;
  vault)
    cat > /dev/null   # read stdin, as op.exe does under WSL: a loop must not lose its list
    case "${acct}" in
      acme.1password.com) names=("Infra" "Private" "My Vault") ;;
      my.1password.com)   names=("Private" "Home") ;;
      *) echo "[ERROR] unknown account" >&2; exit 1 ;;
    esac
    i=0; sep=""
    if [[ "${json}" == 1 ]]; then
      printf '['; for n in "${names[@]}"; do printf '%s{"id":"v%s%s","name":"%s"}' "${sep}" "${acct%%.*}" "${i}" "${n}"; sep=","; i=$((i+1)); done; printf ']\n'
    else
      printf 'ID       NAME\r\n'; for n in "${names[@]}"; do printf 'v%s%s    %s\r\n' "${acct%%.*}" "${i}" "${n}"; i=$((i+1)); done
    fi
    exit 0 ;;
  read)   printf 'acct=%s' "${acct}"; exit 0 ;;
  whoami) exit 0 ;;
  inject)
    out=""; prev=""; for a in "$@"; do [[ "${prev}" == -o ]] && out="${a}"; prev="${a}"; done
    printf 'rendered-by=%s\n' "${acct}" > "${out}"; exit 0 ;;
esac
exit 1
STUB
chmod +x "${work}/bin-route/op"

cat > "${work}/route-cases.sh" <<'CASES'
lib="$1"; export PATH="$2"; export OP_STUB_LOG="$3"; d="$4"
export OP_HELPERS_CACHE_DIR="${d}/cache"
unset OP_ACCOUNT OP_ACCOUNT_FULL OP_HELPERS_NO_CACHE
. "${lib}"
vcalls() { awk '/^vault/ { n++ } END { print n + 0 }' "${OP_STUB_LOG}"; }

OP_ACCOUNT=explicit.example.com; export OP_ACCOUNT
: > "${OP_STUB_LOG}"
echo "explicit:[$(op_resolve_account_for_vault 'op://Infra/i/f')] account-calls:[$(awk '/^account/ { n++ } END { print n + 0 }' "${OP_STUB_LOG}")]"
unset OP_ACCOUNT

: > "${OP_STUB_LOG}"
a="$(op_resolve_account_for_vault 'op://Infra/i/f' 2>"${d}/err")"
echo "infra:[${a}] vault-calls:[$(vcalls)] notice:[$(grep -c 'may raise a 1Password approval prompt' "${d}/err")]"
: > "${OP_STUB_LOG}"
echo "cached:[$(op_resolve_account_for_vault 'op://Infra/i/f' 2>/dev/null)] vault-calls:[$(vcalls)]"
echo "cache-mode:[$(ls -l "${OP_HELPERS_CACHE_DIR}/vault-accounts.tsv" | cut -c1-10)]"

op_resolve_account_for_vault 'op://Private/i/f' >/dev/null 2>"${d}/err"
echo "ambiguous:[$?] said:[$(grep -c 'exists in 2 accounts' "${d}/err")]"
op_resolve_account_for_vault 'op://Nope/i/f' >/dev/null 2>&1; echo "missing:[$?]"
op_resolve_account_for_vault '' >/dev/null 2>&1; echo "nohint:[$?]"

echo "read-routed:[$(op_read_biometric 'op://Home/i/f' 2>/dev/null)]"
printf 'A=op://My Vault/i/f\n' > "${d}/env"
echo "file-with-space:[$(op_resolve_account_for_vault "${d}/env" 2>/dev/null)]"

OP_STUB_ONE=1; export OP_STUB_ONE; : > "${OP_STUB_LOG}"
echo "single:[$(op_resolve_account_for_vault 'op://Whatever/i/f' 2>/dev/null)] vault-calls:[$(vcalls)]"
unset OP_STUB_ONE

OP_HELPERS_NO_CACHE=1; export OP_HELPERS_NO_CACHE
rm -f "${OP_HELPERS_CACHE_DIR}/vault-accounts.tsv"
x="$(op_resolve_account_for_vault 'op://Home/i/f' 2>/dev/null)"
if [ -f "${OP_HELPERS_CACHE_DIR}/vault-accounts.tsv" ]; then f=yes; else f=no; fi
echo "nocache:[${x}] file:[${f}]"
unset OP_HELPERS_NO_CACHE

printf 'p: op://Infra/i/f\n' > "${d}/tpl"
op_inject_biometric "${d}/tpl" "${d}/out" 2>/dev/null; rc=$?
echo "inject:[${rc}] mode:[$(ls -l "${d}/out" | cut -c1-10)] body:[$(cat "${d}/out")]"
CASES

assert_route() { # $1=label $2=output
  local p="$1" out="$2" want
  for want in \
    "explicit:[explicit.example.com] account-calls:[0]" \
    "infra:[acme.1password.com] vault-calls:[2] notice:[1]" \
    "cached:[acme.1password.com] vault-calls:[0]" \
    "cache-mode:[-rw-------]" \
    "ambiguous:[2] said:[1]" \
    "missing:[2]" \
    "nohint:[2]" \
    "read-routed:[acct=my.1password.com]" \
    "file-with-space:[acme.1password.com]" \
    "single:[acme.1password.com] vault-calls:[0]" \
    "nocache:[my.1password.com] file:[no]" \
    "inject:[0] mode:[-rw-------] body:[rendered-by=acme.1password.com]"; do
    case "${out}" in *"${want}"*) ok "${p}: ${want%%:*}";; *) bad "${p}: want [${want}] in: $(printf '%s' "${out}" | tr '\n' ' ')";; esac
  done
}

echo "== account routing =="
for sh in "${shells[@]}"; do
  for tools in tools-full tools-min; do
    d="${work}/route-${sh//\//_}-${tools}"; mkdir -p "${d}"
    label="${sh##*/} $([[ "${tools}" == tools-min ]] && echo 'no jq' || echo 'jq')"
    out="$("${sh}" "${work}/route-cases.sh" "${lib}" "${work}/bin-route:${work}/${tools}" "${d}/log" "${d}" 2>/dev/null </dev/null || true)"
    assert_route "${label}" "${out}"
  done
done

# --- WSL: the op.exe fallback ---------------------------------------------------
mkdir -p "${work}/bin-exe"
cat > "${work}/bin-exe/op.exe" <<'STUB'
#!/bin/bash
# Stands in for the Windows op.exe: CRLF line ends, and it logs the WSLENV it got.
printf '%s|%s\n' "${WSLENV:-}" "$*" >> "${OP_STUB_LOG:-/dev/null}"
case "${1:-}" in
  account) printf 'URL                   EMAIL\r\nsolo.1password.com    a@example.com\r\n'; exit 0 ;;
  read)
    for a in "$@"; do [[ "${a}" == op://V/I/good ]] && { printf 'S3CRET'; exit 0; }; done
    printf '[ERROR] no such field\r\n' >&2; exit 1 ;;
  item) n="$(cat | wc -c | tr -d ' ')"; printf 'stdin-bytes=%s\r\n' "${n}"; exit 0 ;;
esac
exit 1
STUB
chmod +x "${work}/bin-exe/op.exe"

cat > "${work}/exe-cases.sh" <<'CASES'
lib="$1"; export PATH="$2"; export OP_STUB_LOG="$3"
unset OP_ACCOUNT OP_ACCOUNT_FULL WSLENV
. "${lib}"
echo "op-is-function:[$(type op 2>/dev/null | head -n 1 | grep -c function)]"
v="$(op read --no-newline 'op://V/I/good')"; echo "fb-read:[${v}] rc:[$?]"
echo "fb-bytes:[$(op read --no-newline 'op://V/I/good' | wc -c | tr -d ' ')]"
op read --no-newline 'op://V/I/bad' >/dev/null 2>&1; echo "fb-rc:[$?]"
acc="$(op_list_account_urls)"
case "${acc}" in *"$(printf '\r')"*) cr=yes ;; *) cr=no ;; esac
echo "fb-accounts:[${acc}] cr:[${cr}]"
: > "${OP_STUB_LOG}"
OP_ACCOUNT=solo.1password.com OP_BIOMETRIC_UNLOCK_ENABLED=false op whoami >/dev/null 2>&1
echo "fb-wslenv:[$(head -n 1 "${OP_STUB_LOG}" | cut -d'|' -f1)]"
echo "fb-helper:[$(op_read_biometric 'op://V/I/good' 2>/dev/null)]"
echo "fb-stdin:[$(printf '{"a":1}' | op item create --format json)]"
CASES

echo "== WSL: op.exe fallback =="
for sh in "${shells[@]}"; do
  for tools in tools-full tools-min; do
    d="${work}/exe-${sh//\//_}-${tools}"; mkdir -p "${d}"
    label="${sh##*/} $([[ "${tools}" == tools-min ]] && echo 'no timeout' || echo 'timeout')"
    out="$("${sh}" "${work}/exe-cases.sh" "${lib}" "${work}/bin-exe:${work}/${tools}" "${d}/log" 2>/dev/null || true)"
    for want in "op-is-function:[1]" "fb-read:[S3CRET] rc:[0]" "fb-bytes:[6]" "fb-rc:[1]" \
                "fb-accounts:[solo.1password.com] cr:[no]" \
                "fb-wslenv:[OP_ACCOUNT:OP_BIOMETRIC_UNLOCK_ENABLED]" "fb-helper:[S3CRET]" "fb-stdin:[stdin-bytes=7]"; do
      case "${out}" in *"${want}"*) ok "${label}: ${want%%:*}";; *) bad "${label}: want [${want}] in: $(printf '%s' "${out}" | tr '\n' ' ')";; esac
    done
  done
done

echo
echo "== ${pass} passed, ${fail} failed, ${skipped} skipped =="
[[ "${fail}" -eq 0 ]]
