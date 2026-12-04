#!/usr/bin/env bash
# Reusable helpers for resolving 1Password (op://) secrets from a
# non-interactive / coding-agent shell via the desktop biometric-unlock
# popup. SOURCE this file from a recipe or script; do not execute it
# directly (it only defines functions).
#
# See ../SKILL.md for the rationale and gotchas behind each function.
#
# DESIGN CONSTRAINTS (deliberate, don't "clean up" without reading these):
#   * No `set -e/-u/pipefail` here — a sourced file must NOT mutate the
#     caller's shell options.
#   * No `${1:?...}` argument assertions — in a non-interactive shell that
#     EXITS the caller's script instead of returning an error. Every
#     function validates explicitly and returns non-zero.
#   * Timeouts are resolved portably: stock macOS has NO `timeout` binary
#     (it is GNU coreutils), which is exactly the platform this skill
#     targets. See _op_timeout below.
#   * PORTABILITY (verified, keep it this way): runs under macOS stock bash
#     3.2 as well as bash 5.x and zsh — so no bash-4+ features (no
#     associative arrays, no `mapfile`, no `${var,,}`, no `local -n`).
#     `jq` is OPTIONAL — only the JSON-introspection helpers need it, and it
#     ships in /usr/bin only on macOS 15+. Everything else uses `op` alone.
#   * Secrets are written to stdout ONLY. Never log them, never pass them
#     in argv, and beware `set -x` in the caller (it echoes captured
#     values). Prefer op_run_biometric / op_read_to_file so the value
#     never transits a shell variable at all.
#
# Config:
#   OP_ACCOUNT_FULL  full account sign-in address (e.g. team.example.1password.com).
#                    Falls back to OP_ACCOUNT if that is set. With neither,
#                    the helpers pick the account themselves: the only one
#                    signed in, or the one that holds the reference's vault
#                    (op_resolve_account_for_vault, below).
#   OP_HELPERS_CACHE_DIR  where that vault->account mapping is cached
#                    (default: ${XDG_CACHE_HOME:-$HOME/.cache}/op-helpers).
#                    Set OP_HELPERS_NO_CACHE=1 to never read or write it.
#
# WSL: when there is no `op` on the PATH but the Windows `op.exe` is, sourcing
# this file defines a shell function named `op` that calls op.exe, forwards the
# OP_* variables that are set (through WSLENV), strips carriage returns, and
# keeps op.exe's exit code. It does not change `op run`: see platforms.md.
#
# Usage:
#   source op-helpers.sh
#   export OP_ACCOUNT_FULL="team.example.1password.com"
#   op_doctor || exit 1
#   TOKEN="$(op_read_with_retry 'op://Vault/Item/field')"

# ---------------------------------------------------------------------------
# WSL: an `op` function that calls the Windows op.exe, only when there is no
# `op` command. op.exe is a Windows process: it sees a WSL variable only when
# its name is in WSLENV, and it ends its lines with a carriage return.
# Verified with op.exe 2.42.0 from WSL2.
# ---------------------------------------------------------------------------
if ! command -v op >/dev/null 2>&1 && command -v op.exe >/dev/null 2>&1; then
  op() {
    local _op_v _op_val _op_wslenv="${WSLENV:-}" _op_out _op_rc
    for _op_v in OP_ACCOUNT OP_BIOMETRIC_UNLOCK_ENABLED OP_SERVICE_ACCOUNT_TOKEN \
                 OP_CONNECT_HOST OP_CONNECT_TOKEN OP_CACHE OP_DEBUG OP_FORMAT \
                 OP_ISO_TIMESTAMPS OP_LOAD_DESKTOP_APP_SETTINGS; do
      eval "_op_val=\${${_op_v}+set}"
      [[ "${_op_val}" == set ]] || continue
      case ":${_op_wslenv}:" in
        *":${_op_v}:"* | *":${_op_v}/"*) ;;
        *) _op_wslenv="${_op_wslenv:+${_op_wslenv%:}:}${_op_v}" ;;
      esac
    done
    # The trailing x keeps the output's own last newline (command substitution
    # would drop it), so `op read --no-newline` stays byte-exact.
    # _op_timeout cannot run a shell function under `timeout`, so it passes
    # the limit in _OP_HELPERS_TIMEOUT; WSL always has GNU timeout.
    if [[ -n "${_OP_HELPERS_TIMEOUT:-}" ]] && command -v timeout >/dev/null 2>&1; then
      _op_out="$(WSLENV="${_op_wslenv}" timeout "${_OP_HELPERS_TIMEOUT}" op.exe "$@"; _op_rc=$?; printf x; exit "${_op_rc}")"
    else
      _op_out="$(WSLENV="${_op_wslenv}" op.exe "$@"; _op_rc=$?; printf x; exit "${_op_rc}")"
    fi
    _op_rc=$?
    _op_out="${_op_out%x}"
    printf '%s' "${_op_out//$'\r'/}"
    return "${_op_rc}"
  }
  _OP_HELPERS_OPEXE=1
fi

# ---------------------------------------------------------------------------
# op_extract_vault <op://ref | file | vault>
#
# Prints the vault segment of an op://<Vault>/<Item>/<field> reference, or of
# the first reference inside a file (an .op.env or an op inject template), or
# the argument itself when it is neither. Touches no secret and no account.
# ---------------------------------------------------------------------------
op_extract_vault() {
  local input="${1:-}" ref=""
  [[ -n "${input}" ]] || return 1
  if [[ "${input}" == op://* ]]; then
    ref="${input#op://}"
    printf '%s' "${ref%%/*}"
    return 0
  fi
  if [[ -f "${input}" ]]; then
    ref="$(grep -Eo 'op://[^/"'\'']+/' "${input}" 2>/dev/null | head -n 1)"
    [[ -n "${ref}" ]] || return 1
    ref="${ref#op://}"
    printf '%s' "${ref%/}"
    return 0
  fi
  printf '%s' "${input}"
}

# ---------------------------------------------------------------------------
# op_list_account_urls
#
# Prints the sign-in address of each account signed in to the CLI, one per
# line. `op account list` needs no session, so this never raises a prompt.
# ---------------------------------------------------------------------------
op_list_account_urls() {
  op account list 2>/dev/null | tr -d '\r' | awk 'NR > 1 && NF > 0 { print $1 }'
}

# internal: does <account> hold a vault whose name or ID is <vault>?
# May raise an approval prompt for that account. stdin is /dev/null: the
# caller loops over a list on stdin, and under WSL op.exe reads its stdin,
# which would swallow the rest of the list (reproduced with op.exe 2.42.0).
_op_account_has_vault() {
  local account="$1" vault="$2" out
  if command -v jq >/dev/null 2>&1; then
    out="$(_op_timeout 120 op vault list --account "${account}" --format=json 2>/dev/null </dev/null)" || return 1
    printf '%s' "${out}" | jq -e --arg v "${vault}" 'any(.[]; .name == $v or .id == $v)' >/dev/null 2>&1
  else
    out="$(_op_timeout 120 op vault list --account "${account}" 2>/dev/null </dev/null | tr -d '\r')" || return 1
    printf '%s\n' "${out}" | awk -v v="${vault}" '
      NR > 1 && NF > 0 { id = $1; $1 = ""; sub(/^ +/, ""); if (id == v || $0 == v) found = 1 }
      END { exit !found }'
  fi
}

# internal: the cache file of vault -> account, or nothing when disabled.
_op_vault_cache() {
  [[ "${OP_HELPERS_NO_CACHE:-0}" == 1 ]] && return 1
  printf '%s/vault-accounts.tsv' "${OP_HELPERS_CACHE_DIR:-${XDG_CACHE_HOME:-${HOME}/.cache}/op-helpers}"
}

# ---------------------------------------------------------------------------
# op_resolve_account_for_vault [op://ref | file | vault]
#
# Prints the account to pass to --account:
#   1. OP_ACCOUNT_FULL or OP_ACCOUNT, when set;
#   2. the only account, when one is signed in;
#   3. with several, the one account whose vault list holds the vault named by
#      the argument. A vault found in more than one account is an error, not a
#      guess: built-in vaults such as "Private" or "Personal" exist in every
#      account. The answer is cached (mode 0600; vault and account names only,
#      no secret) and used again while that account is still signed in.
#
# Step 3 runs `op vault list` for each account, and each can raise an approval
# prompt: it says so on stderr first. Returns 2 when it cannot decide.
# ---------------------------------------------------------------------------
op_resolve_account_for_vault() {
  local hint="${1:-}" explicit="${OP_ACCOUNT_FULL:-${OP_ACCOUNT:-}}"
  local accounts count=0 only="" line vault cache cached matches="" nmatch=0
  if [[ -n "${explicit}" ]]; then
    printf '%s' "${explicit}"
    return 0
  fi

  accounts="$(op_list_account_urls)"
  while IFS= read -r line; do
    [[ -n "${line}" ]] || continue
    count=$((count + 1))
    [[ -n "${only}" ]] || only="${line}"
  done <<EOF_ACCOUNTS
${accounts}
EOF_ACCOUNTS

  if [[ "${count}" -eq 0 ]]; then
    echo "op-helpers: no account is signed in to the 1Password CLI (is the desktop app's CLI integration on?)" >&2
    return 2
  fi
  if [[ "${count}" -eq 1 ]]; then
    printf '%s' "${only}"
    return 0
  fi

  vault="$(op_extract_vault "${hint}" 2>/dev/null)" || vault=""
  if [[ -z "${vault}" ]]; then
    echo "op-helpers: ${count} accounts are signed in; set OP_ACCOUNT, or pass an op:// reference so the account can be found by its vault" >&2
    return 2
  fi

  if cache="$(_op_vault_cache)" && [[ -f "${cache}" ]]; then
    cached="$(awk -F'\t' -v v="${vault}" '$1 == v { print $2; exit }' "${cache}" 2>/dev/null)"
    if [[ -n "${cached}" ]] && printf '%s\n' "${accounts}" | grep -Fxq -- "${cached}"; then
      printf '%s' "${cached}"
      return 0
    fi
  fi

  echo "op-helpers: looking for vault '${vault}' in ${count} accounts; each may raise a 1Password approval prompt" >&2
  while IFS= read -r line; do
    [[ -n "${line}" ]] || continue
    if _op_account_has_vault "${line}" "${vault}"; then
      nmatch=$((nmatch + 1))
      matches="${matches:+${matches}, }${line}"
      only="${line}"
    fi
  done <<EOF_ACCOUNTS
${accounts}
EOF_ACCOUNTS

  if [[ "${nmatch}" -eq 0 ]]; then
    echo "op-helpers: no signed-in account has a vault named '${vault}' (or a prompt was not approved); set OP_ACCOUNT" >&2
    return 2
  fi
  if [[ "${nmatch}" -gt 1 ]]; then
    echo "op-helpers: vault '${vault}' exists in ${nmatch} accounts (${matches}); set OP_ACCOUNT to choose" >&2
    return 2
  fi

  if cache="$(_op_vault_cache)"; then
    ( umask 077
      mkdir -p "$(dirname "${cache}")" 2>/dev/null &&
      { awk -F'\t' -v v="${vault}" '$1 != v' "${cache}" 2>/dev/null; printf '%s\t%s\n' "${vault}" "${only}"; } > "${cache}.$$" &&
      mv -f "${cache}.$$" "${cache}" ) 2>/dev/null || true
  fi
  printf '%s' "${only}"
}

# ---------------------------------------------------------------------------
# internal: the account for a call, from the environment or the hint
# (a reference, a file of references, or a vault name).
# ---------------------------------------------------------------------------
_op_account() {
  op_resolve_account_for_vault "${1:-}"
}

# ---------------------------------------------------------------------------
# internal: portable timeout wrapper.
#   _op_timeout <seconds> <cmd> [args...]
# Resolution order: GNU timeout -> gtimeout (brew coreutils) -> perl alarm
# (perl ships with macOS) -> no timeout at all (warn once; `op` still has
# its own biometric authorization timeout, so this degrades but doesn't hang
# forever).
# ---------------------------------------------------------------------------
_OP_TIMEOUT_WARNED=0
_op_timeout() {
  local secs="$1"; shift
  if [[ "${1:-}" == op && "${_OP_HELPERS_OPEXE:-0}" == 1 ]]; then
    shift
    _OP_HELPERS_TIMEOUT="${secs}" op "$@"
    return
  fi
  if command -v timeout >/dev/null 2>&1; then
    timeout "${secs}" "$@"
  elif command -v gtimeout >/dev/null 2>&1; then
    gtimeout "${secs}" "$@"
  elif command -v perl >/dev/null 2>&1; then
    perl -e 'alarm shift; exec @ARGV' "${secs}" "$@"
  else
    if [[ "${_OP_TIMEOUT_WARNED}" -eq 0 ]]; then
      echo "op-helpers: no timeout/gtimeout/perl found — running without a wall-clock cap" >&2
      _OP_TIMEOUT_WARNED=1
    fi
    "$@"
  fi
}

# ---------------------------------------------------------------------------
# op_doctor
#
# Prerequisite check that touches NO secrets. Run this before blaming a
# failing read on a wrong reference — most failures are environmental.
# Returns non-zero if a hard prerequisite is missing.
# ---------------------------------------------------------------------------
op_doctor() {
  local account rc=0
  if ! command -v op >/dev/null 2>&1; then
    echo "op_doctor: FAIL  'op' CLI not installed or not on PATH" >&2
    echo "op_doctor:       PATH gap is common when an agent/GUI process inherits a minimal PATH." >&2
    echo "op_doctor:       Homebrew installs it at /opt/homebrew/bin/op (Apple Silicon) or" >&2
    echo "op_doctor:       /usr/local/bin/op (Intel). Check with: ls -l /opt/homebrew/bin/op /usr/local/bin/op" >&2
    return 1
  fi
  echo "op_doctor: ok    op $(op --version 2>/dev/null) (desktop-app integration needs 2.x)"

  # jq is OPTIONAL: only the JSON-introspection helpers need it. It ships in
  # /usr/bin only on macOS 15+ — older macOS needs `brew install jq`.
  if command -v jq >/dev/null 2>&1; then
    echo "op_doctor: ok    jq present (JSON helpers available)"
  else
    echo "op_doctor: note  jq absent — op_item_category / op_read_by_title_json unavailable;"
    echo "op_doctor:       use op_read_field (jq-free) or 'brew install jq'."
  fi

  if ! account="$(_op_account 2>/dev/null)"; then
    if [[ "$(op_list_account_urls | grep -c .)" -gt 1 ]]; then
      echo "op_doctor: note  several accounts are signed in and OP_ACCOUNT is not set:"
      echo "op_doctor:       the helpers pick the account by the reference's vault (each lookup may prompt)."
    else
      echo "op_doctor: FAIL  no account is signed in to the CLI (desktop app CLI integration off?)" >&2
      rc=1
    fi
  else
    echo "op_doctor: ok    account = ${account}"
    if ! OP_BIOMETRIC_UNLOCK_ENABLED=true _op_timeout 30 \
        op whoami --account "${account}" >/dev/null 2>&1; then
      echo "op_doctor: WARN  'op whoami' did not succeed — the desktop app may be closed," >&2
      echo "op_doctor:       its CLI/biometric integration off, or the popup was not approved." >&2
      rc=1
    else
      echo "op_doctor: ok    authenticated session reachable"
    fi
  fi
  return "${rc}"
}

# ---------------------------------------------------------------------------
# op_read_biometric <op://ref> [timeout_seconds]
#
# Resolve one secret via the desktop biometric popup, printing it to stdout.
# Returns non-zero on empty/failed resolution. NOTE an empty result at exit
# code 0 from `op` is a real case (a field that exists and holds nothing) —
# that is why emptiness is treated as failure here rather than passed through.
# A field the item does not have is an error from `op` itself (op 2.42.0).
# ---------------------------------------------------------------------------
op_read_biometric() {
  local ref="${1:-}" timeout_s="${2:-120}" account value
  if [[ -z "${ref}" ]]; then
    echo "usage: op_read_biometric <op://ref> [timeout_seconds]" >&2
    return 2
  fi
  account="$(_op_account "${ref}")" || return 2

  value="$(
    OP_BIOMETRIC_UNLOCK_ENABLED=true _op_timeout "${timeout_s}" \
      op read --no-newline "${ref}" --account "${account}" 2>/dev/null
  )"
  if [[ -z "${value}" ]]; then
    echo "op_read_biometric: empty/failed resolution for ${ref}" >&2
    echo "op_read_biometric: check, in order: op_doctor; the item's category->field" >&2
    echo "op_read_biometric: convention (LOGIN=password, API_CREDENTIAL=credential);" >&2
    echo "op_read_biometric: the vault/item spelling. See references/diagnostics.md." >&2
    return 1
  fi
  printf '%s' "${value}"
}

# ---------------------------------------------------------------------------
# op_warm_session [timeout_seconds] [op://ref | file | vault]
#
# Take the approval prompt before a batch of reads, so the operator's reaction
# time is spent here and the reads that follow can use a short timeout. Also
# re-arms a session that expired mid-run (10 minutes without an op call).
# Best-effort; always returns 0.
# ---------------------------------------------------------------------------
op_warm_session() {
  local timeout_s="${1:-60}" hint="${2:-}" account
  account="$(_op_account "${hint}")" || return 0
  OP_BIOMETRIC_UNLOCK_ENABLED=true _op_timeout "${timeout_s}" \
    op whoami --account "${account}" >/dev/null 2>&1 || true
  return 0
}

# ---------------------------------------------------------------------------
# op_read_with_retry <op://ref> [timeout_seconds] [retries]
#
# Warm-up + retry-on-empty, for the FIRST secret of a batch. Keep `retries`
# small (default 1): every retry can mean another popup for the operator,
# and blind retry loops turn one prompt into prompt spam.
# ---------------------------------------------------------------------------
op_read_with_retry() {
  local ref="${1:-}" timeout_s="${2:-120}" retries="${3:-1}" value attempt=0
  if [[ -z "${ref}" ]]; then
    echo "usage: op_read_with_retry <op://ref> [timeout_seconds] [retries]" >&2
    return 2
  fi
  op_warm_session 60 "${ref}"
  while (( attempt <= retries )); do
    if value="$(op_read_biometric "${ref}" "${timeout_s}")"; then
      printf '%s' "${value}"
      return 0
    fi
    attempt=$(( attempt + 1 ))
  done
  return 1
}

# ---------------------------------------------------------------------------
# op_preflight_len <op://ref> [timeout_seconds]
#
# Reachability check that NEVER prints the resolved value — only its byte
# length (0 = unreachable/empty). This is the ONLY safe way to verify a
# reference from an agent shell, because anything printed to stdout lands
# in the conversation transcript permanently.
# ---------------------------------------------------------------------------
op_preflight_len() {
  local ref="${1:-}" timeout_s="${2:-120}" value
  if [[ -z "${ref}" ]]; then
    echo "usage: op_preflight_len <op://ref> [timeout_seconds]" >&2
    return 2
  fi
  if ! value="$(op_read_biometric "${ref}" "${timeout_s}")"; then
    echo 0
    return 1
  fi
  printf '%s' "${value}" | wc -c | tr -d ' '
}

# ---------------------------------------------------------------------------
# op_read_to_file <op://ref> <out_path> [timeout_seconds]
#
# Land a secret directly in a file via `op read --out-file --file-mode 0600`,
# then chmod it: under WSL, op.exe wrote the file 0644 despite --file-mode.
# The value never transits a shell variable, an argv entry, or the transcript.
# ---------------------------------------------------------------------------
op_read_to_file() {
  local ref="${1:-}" out="${2:-}" timeout_s="${3:-120}" account
  if [[ -z "${ref}" || -z "${out}" ]]; then
    echo "usage: op_read_to_file <op://ref> <out_path> [timeout_seconds]" >&2
    return 2
  fi
  account="$(_op_account "${ref}")" || return 2

  OP_BIOMETRIC_UNLOCK_ENABLED=true _op_timeout "${timeout_s}" \
    op read --no-newline --out-file "${out}" --file-mode 0600 --force \
      "${ref}" --account "${account}" >/dev/null 2>&1 \
    || { echo "op_read_to_file: failed to write ${out} from ${ref}" >&2; return 1; }

  chmod 600 "${out}" 2>/dev/null || true
  if [[ ! -s "${out}" ]]; then
    echo "op_read_to_file: wrote an EMPTY file for ${ref} — check the field name" >&2
    return 1
  fi
}

# ---------------------------------------------------------------------------
# op_run_biometric <env-file> <cmd> [args...]
#
# Preferred shape when a subprocess needs the secret: `op run` injects
# op:// references from an env file as real environment variables for the
# duration of the subprocess only. The secret never touches disk, argv,
# shell history, or the agent transcript.
#
# The env file holds REFERENCES, not secrets, and is safe to commit:
#   GITHUB_TOKEN=op://Vault/Item/token
#   DB_PASSWORD=op://Vault/Database/password
# ---------------------------------------------------------------------------
op_run_biometric() {
  local env_file="${1:-}"; shift 2>/dev/null || true
  local account
  if [[ -z "${env_file}" || $# -eq 0 ]]; then
    echo "usage: op_run_biometric <env-file> <cmd> [args...]" >&2
    return 2
  fi
  if [[ ! -f "${env_file}" ]]; then
    echo "op_run_biometric: env file not found: ${env_file}" >&2
    return 2
  fi
  account="$(_op_account "${env_file}")" || return 2

  OP_BIOMETRIC_UNLOCK_ENABLED=true \
    op run --env-file="${env_file}" --account "${account}" -- "$@"
}

# ---------------------------------------------------------------------------
# op_inject_biometric <template> <out_file> [timeout_seconds]
#
# Renders an op:// template into <out_file>, mode 0600, with the account found
# from the template's first reference. The output holds REAL secrets: add it
# to .gitignore and delete it when done (references/advanced.md).
# ---------------------------------------------------------------------------
op_inject_biometric() {
  local tpl="${1:-}" out="${2:-}" timeout_s="${3:-120}" account
  if [[ -z "${tpl}" || -z "${out}" ]]; then
    echo "usage: op_inject_biometric <template> <out_file> [timeout_seconds]" >&2
    return 2
  fi
  if [[ ! -f "${tpl}" ]]; then
    echo "op_inject_biometric: template not found: ${tpl}" >&2
    return 2
  fi
  account="$(_op_account "${tpl}")" || return 2

  ( umask 077
    OP_BIOMETRIC_UNLOCK_ENABLED=true _op_timeout "${timeout_s}" \
      op inject --force -i "${tpl}" -o "${out}" --account "${account}" >/dev/null 2>&1 ) \
    || { echo "op_inject_biometric: failed to render ${tpl} into ${out}" >&2; return 1; }
  # Under WSL, op.exe wrote 0644 whatever the umask: set the mode explicitly.
  chmod 600 "${out}" 2>/dev/null || true
  if [[ ! -s "${out}" ]]; then
    echo "op_inject_biometric: wrote an EMPTY file from ${tpl}" >&2
    return 1
  fi
}

# ---------------------------------------------------------------------------
# internal: require jq, with an actionable message naming the jq-free path.
# ---------------------------------------------------------------------------
_op_need_jq() {
  command -v jq >/dev/null 2>&1 && return 0
  echo "op-helpers: this helper needs 'jq', which ships in /usr/bin only on macOS 15+." >&2
  echo "op-helpers: install it (brew install jq) or use op_read_field, which is jq-free." >&2
  return 3
}

# ---------------------------------------------------------------------------
# op_read_field <title> <vault> <field_label> [timeout_seconds]
#
# jq-FREE value retrieval via `op item get --fields`. Prefer this on machines
# where jq may be absent.
#
# `--reveal` is REQUIRED: without it `op` conceals sensitive field values.
# CAVEAT: this output path CSV-quote-wraps values containing commas (a display
# artifact — the stored value is clean). If the secret may contain a comma,
# use op_read_biometric with an op:// reference instead.
# ---------------------------------------------------------------------------
op_read_field() {
  local title="${1:-}" vault="${2:-}" label="${3:-}" timeout_s="${4:-120}" account value
  if [[ -z "${title}" || -z "${vault}" || -z "${label}" ]]; then
    echo "usage: op_read_field <title> <vault> <field_label> [timeout_seconds]" >&2
    return 2
  fi
  account="$(_op_account "${vault}")" || return 2

  value="$(
    OP_BIOMETRIC_UNLOCK_ENABLED=true _op_timeout "${timeout_s}" \
      op item get "${title}" --vault "${vault}" --account "${account}" \
      --fields "label=${label}" --reveal 2>/dev/null
  )"
  if [[ -z "${value}" ]]; then
    echo "op_read_field: empty/failed resolution for '${title}' field '${label}'" >&2
    return 1
  fi
  printf '%s' "${value}"
}

# ---------------------------------------------------------------------------
# op_item_category <title> <vault> [timeout_seconds]
#
# Print an item's category. Run this BEFORE writing an op:// reference — the
# field name that holds the secret depends on it. Requires jq.
# ---------------------------------------------------------------------------
op_item_category() {
  local title="${1:-}" vault="${2:-}" timeout_s="${3:-120}" account
  if [[ -z "${title}" || -z "${vault}" ]]; then
    echo "usage: op_item_category <title> <vault> [timeout_seconds]" >&2
    return 2
  fi
  _op_need_jq || return 3
  account="$(_op_account "${vault}")" || return 2

  OP_BIOMETRIC_UNLOCK_ENABLED=true _op_timeout "${timeout_s}" \
    op item get "${title}" --vault "${vault}" --account "${account}" \
    --format=json 2>/dev/null | jq -r '.category'
}

# ---------------------------------------------------------------------------
# op_field_for_category <category>
#
# Conventional field holding the secret value, by item category. A wrong
# field name fails `op read` with "does not have a field"; a script that
# drops the exit code then sees only a blank secret.
# ---------------------------------------------------------------------------
op_field_for_category() {
  case "${1:-}" in
    LOGIN) echo "password" ;;
    API_CREDENTIAL) echo "credential" ;;
    SECURE_NOTE) echo "<no default — list labels: op item get <title> --format=json | jq -r '.fields[].label'>" ;;
    *) echo "<unknown category — check: op item get <title> --format=json | jq -r .category>" ;;
  esac
}

# ---------------------------------------------------------------------------
# op_read_by_title_json <title> <vault> <field_label> [timeout_seconds]
#
# Fallback for item titles containing characters `op read 'op://...'`
# rejects with "invalid character in secret reference" (colons, em-dashes,
# and generally anything outside [A-Za-z0-9 _.-]). Resolves by item lookup +
# field-label match instead of a literal op:// path.
# ---------------------------------------------------------------------------
op_read_by_title_json() {
  local title="${1:-}" vault="${2:-}" label="${3:-}" timeout_s="${4:-120}" account value
  if [[ -z "${title}" || -z "${vault}" || -z "${label}" ]]; then
    echo "usage: op_read_by_title_json <title> <vault> <field_label> [timeout_seconds]" >&2
    return 2
  fi
  _op_need_jq || return 3
  account="$(_op_account "${vault}")" || return 2

  value="$(
    OP_BIOMETRIC_UNLOCK_ENABLED=true _op_timeout "${timeout_s}" \
      op item get "${title}" --vault "${vault}" --account "${account}" \
      --format=json 2>/dev/null \
      | jq -r --arg label "${label}" '.fields[] | select(.label==$label) | .value'
  )"
  if [[ -z "${value}" || "${value}" == "null" ]]; then
    echo "op_read_by_title_json: empty/failed resolution for '${title}' field '${label}'" >&2
    return 1
  fi
  printf '%s' "${value}"
}
