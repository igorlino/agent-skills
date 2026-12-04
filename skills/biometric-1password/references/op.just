# Reference justfile recipes for 1Password credential resolution.
#
# Drop-in: copy into a project as `just/op.just` and `import` it, or paste the
# recipes you need into an existing justfile. Nothing here is project-specific
# beyond the two variables below.
#
# Design rules these recipes encode (see ../SKILL.md):
#   * Credential resolution is its OWN recipe, never buried mid-way through
#     a longer one — so it can be skipped, tested, and run first.
#   * Work recipes NEVER call `op`; they require the secret already in the
#     environment. That is what makes them agent-runnable after one approval.
#   * Byte lengths, never values, for anything that prints.
#   * The account is always named.
#
# Under WSL, `op` is the Windows op.exe and `op-run` cannot start a Linux
# command as it stands: see platforms.md before you use it there.
#
# Keep these properties when you edit the file: an `*ARGS` recipe that uses
# "$@" carries [positional-arguments], and no recipe body or comment holds a
# literal pair of opening braces, which just reads as an interpolation.

# Full 1Password account sign-in address. With more than one account signed in
# and none named, op fails with "multiple accounts found". Override it per
# project or through the environment.
OP_ACCOUNT := env_var_or_default("OP_ACCOUNT", "team.example.1password.com")

# Env file mapping NAME=op://... references for `op run`. Holds references,
# not secrets, so it is safe to commit.
OP_ENV_FILE := ".op.env"


# ---------------------------------------------------------------------------
# Preflight
# ---------------------------------------------------------------------------

# Check 1Password prerequisites. Touches no secrets, triggers no prompt.
op-doctor:
    #!/usr/bin/env bash
    set -euo pipefail
    command -v op >/dev/null 2>&1 || { echo "FAIL: 'op' not on PATH (on a Mac check /opt/homebrew/bin and /usr/local/bin)"; exit 1; }
    echo "ok    op $(op --version)"
    if pgrep -x "1Password" >/dev/null 2>&1 || pgrep -x "1password" >/dev/null 2>&1 || { command -v tasklist.exe >/dev/null 2>&1 && tasklist.exe /FI "IMAGENAME eq 1Password.exe" 2>/dev/null | grep -i "1Password.exe" >/dev/null; }; then echo "ok    desktop app running"; else echo "WARN  could not see a running desktop app: the app integration needs it"; fi
    echo "ok    account = {{ OP_ACCOUNT }}"
    op account list 2>/dev/null || true

# Verify one reference resolves, printing its BYTE LENGTH only — never the
# value. Use this to validate an op:// path before wiring automation to it.
op-check REF:
    #!/usr/bin/env bash
    set -euo pipefail
    case "{{ REF }}" in op://*) ;; *) echo "refusing: '{{ REF }}' is not an op:// reference"; exit 2 ;; esac
    len=$(OP_BIOMETRIC_UNLOCK_ENABLED=true op read --no-newline '{{ REF }}' --account '{{ OP_ACCOUNT }}' 2>/dev/null | wc -c | tr -d ' ')
    if [ "${len:-0}" -gt 0 ]; then echo "ok    {{ REF }} -> ${len} bytes"; else echo "FAIL  {{ REF }} resolved EMPTY: the read failed or the field holds nothing (see references/diagnostics.md)"; exit 1; fi

# Verify EVERY op:// reference in a file resolves. Batches under one warm
# session, so it costs ONE approval rather than one per reference.
op-check-all FILE:
    #!/usr/bin/env bash
    set -euo pipefail
    [ -f '{{ FILE }}' ] || { echo "no such file: {{ FILE }}"; exit 2; }
    OP_BIOMETRIC_UNLOCK_ENABLED=true op whoami --account '{{ OP_ACCOUNT }}' >/dev/null 2>&1 || true
    rc=0
    for ref in $(grep -oE 'op://[^"'"'"' ]+' '{{ FILE }}' | sort -u); do \
        len=$(OP_BIOMETRIC_UNLOCK_ENABLED=true op read --no-newline "$ref" --account '{{ OP_ACCOUNT }}' 2>/dev/null | wc -c | tr -d ' '); \
        if [ "${len:-0}" -gt 0 ]; then echo "ok    $ref -> ${len} bytes"; else echo "FAIL  $ref -> EMPTY"; rc=1; fi; \
    done
    exit "$rc"


# ---------------------------------------------------------------------------
# Resolution
# ---------------------------------------------------------------------------

# Resolve ONE secret to stdout, for command substitution:
#     MY_TOKEN="$(just op-read 'op://Vault/Item/field')" just deploy prod
#
# HAZARD: this prints a secret. Never run it bare in an agent session — the
# value lands in the transcript permanently. Prefer `just op-run` (below),
# which never exposes the value at all. Use `just op-check` to verify.
op-read REF:
    #!/usr/bin/env bash
    set -euo pipefail
    case "{{ REF }}" in op://*) ;; *) echo "refusing: '{{ REF }}' is not an op:// reference" >&2; exit 2 ;; esac
    val=$(OP_BIOMETRIC_UNLOCK_ENABLED=true op read --no-newline '{{ REF }}' --account '{{ OP_ACCOUNT }}' 2>/dev/null)
    [ -n "$val" ] || { echo "op read resolved EMPTY for {{ REF }}" >&2; exit 1; }
    printf '%s' "$val"

# PREFERRED shape. Run any command with secrets injected as environment
# variables for that subprocess only — never disk, argv, history, or the
# transcript. One approval covers every reference in the env file.
#     just op-run ./deploy.sh prod
[positional-arguments]
op-run *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    [ "$#" -gt 0 ] || { echo "usage: just op-run <command> [args...]" >&2; exit 2; }
    [ -f '{{ OP_ENV_FILE }}' ] || { echo "missing {{ OP_ENV_FILE }} (NAME=op://... lines; safe to commit)" >&2; exit 2; }
    OP_BIOMETRIC_UNLOCK_ENABLED=true op run --env-file='{{ OP_ENV_FILE }}' --account '{{ OP_ACCOUNT }}' -- "$@"

# Render an op://-templated config file, then remind you to delete it.
op-inject TEMPLATE OUT:
    #!/usr/bin/env bash
    set -euo pipefail
    OP_BIOMETRIC_UNLOCK_ENABLED=true op inject -i '{{ TEMPLATE }}' -o '{{ OUT }}' --account '{{ OP_ACCOUNT }}'
    chmod 600 '{{ OUT }}'
    echo "wrote {{ OUT }} (0600). It contains REAL secrets: gitignore it and delete when done:"
    echo "  shred -u {{ OUT }} 2>/dev/null || rm -P {{ OUT }}"


# ---------------------------------------------------------------------------
# Worked example — the escape-hatch pattern
# ---------------------------------------------------------------------------

# Work recipe. Never calls `op`; requires the secret already in the env, so
# it is agent-runnable end to end after one approval. Two ways to run it:
#     just op-run just example-deploy prod          # preferred, no exposure
#     MY_TOKEN="$(just op-read 'op://Vault/Item/field')" just example-deploy prod
example-deploy TARGET:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -z "${MY_TOKEN:-}" ]; then echo "MY_TOKEN unset. Run: just op-run just example-deploy {{ TARGET }}" >&2; exit 2; fi
    case "{{ TARGET }}" in [a-zA-Z0-9_-]*) ;; *) echo "invalid target" >&2; exit 2 ;; esac
    echo "deploying to {{ TARGET }} with a ${#MY_TOKEN}-byte token (value never printed)"
    # ... real work using $MY_TOKEN ...


# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------

# One-time per machine: prove the authorization prompt reaches THIS shell,
# check for an empty first read, measure a cold approval, and see whether a new
# process prompts again.
op-live-check REF:
    #!/usr/bin/env bash
    set -euo pipefail
    bash "{{ justfile_directory() }}/scripts/live-check.sh" '{{ REF }}' '{{ OP_ACCOUNT }}'

# Run the library's stubbed self-test (no session, no network, CI-safe).
op-self-test:
    #!/usr/bin/env bash
    set -euo pipefail
    bash "{{ justfile_directory() }}/scripts/tests/op-helpers-test.sh"
