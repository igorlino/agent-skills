# Authoring: wiring a credential read into scripts and recipes

Open this when adding a credential read to a task-runner recipe (justfile, Makefile, npm script, shell script), or when deciding whether a given recipe is agent-runnable.

## The shape, regardless of task runner

For a script that already reads with `op read`, repair the read where it is: name the account, check the exit code and the length, and add the escape hatch below.
Convert it to `op run` only when the script prints or passes the value on, or when the operator asks.

1. **Isolate the credential read into its own step.**
   A read buried at step 6 of 10 wastes the first five steps when it fails and is hard to bypass; as step 1 it's easy to reason about, skip, and test.

2. **Provide an escape hatch — a pre-set env var skips the `op` call.**
   This single guard is what makes a recipe simultaneously operator-friendly (just run it, approve the prompt) and agent-friendly (resolve once, export, then the recipe runs op-free):

   ```bash
   if [[ -z "${MY_TOKEN:-}" ]]; then
     MY_TOKEN="$(op read --no-newline --account "${OP_ACCOUNT:?}" \
       'op://Vault/Item/field')" || { echo "could not read MY_TOKEN from 1Password" >&2; exit 1; }
     [[ -n "${MY_TOKEN}" ]] || { echo "MY_TOKEN from 1Password is empty" >&2; exit 1; }
   fi
   ```

3. **Resolve credentials BEFORE spending anything costly.**
   In any script that reads a credential then calls a paid or rate-limited API, put the read *first*.
   A failed or timed-out approval then costs zero API calls; the reverse ordering burns real quota on a flaky prompt.

4. **Serialize `op` calls that could run in parallel.**
   Two concurrent invocations raise two prompts, and an operator approving one while the other is pending is a good way to get one spurious failure and one confused human.
   The conduct rule ("one at a time") isn't enough if the *script* can be invoked twice — a parallel CI-style matrix, a watch loop, two agent sessions in the same repo.
   Guard with an atomic lock; `mkdir` is the portable primitive (macOS has no `flock`):

   ```bash
   lock="${TMPDIR:-/tmp}/op-prompt.lock"
   until mkdir "$lock" 2>/dev/null; do sleep 1; done
   trap 'rmdir "$lock"' EXIT
   # ... op calls here ...
   ```

5. **Always resolve paired credentials (username + password) together.**
   Avoid the anti-pattern of resolving passwords from 1Password while hardcoding usernames in scripts or recipes (e.g. `pg_dump -U hardcoded_user`).
   If usernames in 1Password are outdated or default, fix them in 1Password at the source rather than documenting discrepancies and workarounds in project READMEs.
   Always pair each credential read with its corresponding identity field and respect environment variable overrides:

   ```bash
   DB_USER="${PGUSER:-${DB_USER:-}}"
   DB_PASS="${PGPASSWORD:-${DB_PASSWORD:-}}"
   [[ -n "${DB_USER}" ]] || DB_USER="$(op read --no-newline 'op://Vault/Database/username')" || exit 1
   [[ -n "${DB_PASS}" ]] || DB_PASS="$(op read --no-newline 'op://Vault/Database/password')" || exit 1
   [[ -n "${DB_USER}" && -n "${DB_PASS}" ]] || { echo "empty database credential" >&2; exit 1; }
   ```

6. **Consolidate `op` access into a dual-mode project helper script.**
   Scattering bare `op read` calls across multiple scripts and recipes causes configuration drift (inconsistent account addresses, missing checks of the exit code and the length, duplicated retry guards).
   Instead, encapsulate project-specific vault references and domain mappings in a dedicated helper (e.g. `scripts/local/op.sh`) that supports dual-mode invocation:
   - **Sourced as a library:** Other scripts source it for shared domain functions (`source scripts/local/op.sh && resolve_db_credentials demo`).
   - **Executed directly by CLI:** Recipes and subshells call entrypoints directly (`bash scripts/local/op.sh db-credentials demo`).
   - Centralizes project default account (`OP_ACCOUNT`), prompt notifications, and the retry-on-empty guard in one place.

## justfile recipes

[`op.just`](op.just) is a set of recipes to copy into a project as `just/op.just` and `import`: `op-doctor`, `op-check`, `op-check-all`, `op-read`, `op-run`, `op-inject`, `op-live-check`, and a worked example.

The shape they follow: the recipe that resolves a credential is separate from the recipe that does the work.

```just
# Print one credential (may raise the approval prompt). Pipe it into the real work.
creds:
    #!/usr/bin/env bash
    set -euo pipefail
    op read --no-newline --account "${OP_ACCOUNT:?set OP_ACCOUNT}" 'op://Vault/Item/field'

# The real work never calls op: it needs the secret in the environment.
deploy TARGET:
    #!/usr/bin/env bash
    set -euo pipefail
    : "${MY_TOKEN:?run: MY_TOKEN=$(just creds) just deploy {{TARGET}}}"
    # ... work that uses $MY_TOKEN ...
```

Better, with no variable at all:

```just
deploy TARGET:
    op run --env-file=.op.env -- ./deploy.sh {{TARGET}}
```

Never resolve a credential at the top level of a justfile.
`just` evaluates a top-level backtick whenever it runs a recipe, including a recipe that does not use the value, so every `just test` would prompt (reproduced on just 1.59.0; `just --list` does not evaluate it).

For everything about `just` itself (arguments, quoting, modules, documenting recipes), use the `justfile-authoring` skill: `npx skills add igorlino/justz --skill justfile-authoring`, <https://github.com/igorlino/justz/tree/main/skills/justfile-authoring>.

## Other task runners

The shape is the same: a Makefile target guarded by `ifndef MY_TOKEN`, an npm `pre` script that checks the environment, or a `resolve-creds.sh` sourced at the top of a script.
What matters is that the read is its own unit, skipped when the variable is already set, and separate from the work.

## Classify each recipe: agent-runnable vs operator-only

- **One credential, used once?**
  → agent-runnable with one prompt: resolve the reference, export it, run the rest op-free.
- **Several credentials, or reads scattered through a long chain?**
  → operator-run, *unless* refactored to resolve everything up front (turns "N prompts scattered through the recipe" into "N prompts at the top, then an op-free agent-runnable body").
- **Headless / scheduled / no human?**
  → not the desktop prompt; service account or runtime store.
- **Reads only from an already-resolved file/keychain/env?**
  → agent-runnable, no `op` involvement at all.

Write the split down explicitly — "this recipe needs `op`" is not inferable from a recipe name, and re-deriving it costs every future agent one failed attempt.

## Testing credential code without a real prompt

The desktop-prompt flow can't run in CI, but everything around it can.
Put a stub `op` on `PATH` and assert your script's behaviour — especially the paths that are hard to trigger live:

```bash
STUB=$(mktemp -d)
cat > "$STUB/op" <<'EOF'
#!/bin/bash
case "$1" in
  --version) echo "2.42.0" ;;
  whoami)    exit 0 ;;
  read)      [[ "$*" == *"op://Vault/Item/good"* ]] && { printf 'STUB-VALUE'; exit 0; }
             [[ "$*" == *"op://Vault/Item/empty"* ]] && exit 0   # an empty field: nothing, exit 0
             echo "[ERROR] item 'Vault/Item' does not have a field" >&2; exit 1 ;;
esac
EOF
chmod +x "$STUB/op"; export PATH="$STUB:$PATH"
```

Use an **absolute shebang** (`#!/bin/bash`) in the stub, not `#!/usr/bin/env bash`: tests that deliberately shrink `PATH` (to simulate a missing `jq`, `perl`, or `timeout`) would otherwise fail to locate `bash`.

Cover at minimum: the happy path, **empty output at exit 0** (an empty field), a non-zero `op` failure (a missing field), and a missing `OP_ACCOUNT`.

**Assert that a shared library sources cleanly — exit 0 AND empty stderr.**
Behavioural assertions alone are not enough: a construct that errors at source time (a bash-4-only `declare -A`, `mapfile`, `${var,,}`) only emits a message on its own line, while every function defined *above* it still works — so all behavioural tests pass and a compatibility guarantee rots silently.
`scripts/tests/op-helpers-test.sh` pins exactly this after that false-negative was observed while building it.

Then do **one live run** against the real app with `scripts/live-check.sh`: the prompt, its timing and the session's lifetime only exist there.
