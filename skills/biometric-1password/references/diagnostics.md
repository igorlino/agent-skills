# Diagnostics: a read failed, hung, or returned the wrong thing

Open this when an `op` call fails, hangs, or resolves to something unexpected.
The cheapest checks come first; most failures are in the environment, not in the reference.

## Contents

- [Diagnose in this order](#diagnose-in-this-order)
- [Message or symptom, and its cause](#message-or-symptom-and-its-cause)
- [The session expired in the middle of a chain](#the-session-expired-in-the-middle-of-a-chain)
- [Special characters in an item title](#special-characters-in-an-item-title)
- [Fields that need a query parameter](#fields-that-need-a-query-parameter)

## Diagnose in this order

`op_doctor` in `scripts/op-helpers.sh` runs steps 1 to 3 and touches no secret.
Stop at the first step that explains the failure, and skip a step that the next call proves anyway: each call can be a prompt.

1. **Is `op` on the `PATH`, and is it 2.x?**
   `op --version`.
   A missing `op` is often a short `PATH`, not a missing install: see `platforms.md`.
   `type op` shows whether it is the binary or a wrapper.
2. **Which account?**
   `op account list` prints the sign-in addresses and needs no approval.
   With more than one, pass `--account` or set `OP_ACCOUNT`.
3. **Does the integration answer?**
   `op whoami --account <address>`.
   It prompts when there is no session, so announce it first.
   A failure means the app is closed, its CLI integration is off, or `OP_BIOMETRIC_UNLOCK_ENABLED=false` is set somewhere.
4. **Can this shell reach the app at all?**
   On a remote host, in a container or in a cloud agent, no setting helps.
   No prompt ever appears, which looks the same as "the integration is off", so rule this out early.
5. **Do the vault and the item exist under those names?**
   `op vault list`, then `op item list --vault "<vault>"`.
6. **Does the item have that field, and does the field hold a value?**
   A missing field is an error; an empty field is an empty value with exit code 0.
   Inspect the item with the commands in `SKILL.md`.
7. **Does the title have a special character?**
   Use the item's ID or the JSON lookup below.
8. **Is the value old after a rotation?**
   Rule out the CLI's own cache with `--cache=false` (`op --help` describes it), then look for copies made outside 1Password: see `advanced.md`.
9. **Still unexplained?**
   Run it again with `--debug` on the operator's terminal.
   Never paste that output into an agent transcript or a shared log: it carries the account, the vault and the paths around the secret.

## Message or symptom, and its cause

The messages are quoted from `op` 2.42.0.

| Message or symptom | Cause |
| --- | --- |
| `no active session found for account …` | No session in this shell, and the app integration is off or unreachable |
| `No accounts configured for use with 1Password CLI` | The integration is off for this call: the app setting, or `OP_BIOMETRIC_UNLOCK_ENABLED=false` |
| `multiple accounts found. Use the --account flag or set the OP_ACCOUNT environment variable` | Several accounts are signed in and none was named |
| `item '…' does not have a field '…'` | Wrong field for the item's category, or a misspelled label |
| `"…" isn't an item in the "…" vault` | Wrong title or wrong vault; with a correct title, check the account |
| `"…" isn't a vault in this account` | Wrong vault name, or the wrong account |
| `invalid character in secret reference: ':'` | A special character in the title: use the ID or the JSON lookup |
| `invalid JSON in piped input`, or `op item create`/`edit` hangs | Standard input is not a terminal, so `op` reads it as an item template: see "Storing a new secret" in `advanced.md` |
| `failed to DecodeSACredentials` | `OP_SERVICE_ACCOUNT_TOKEN` is set but is not a valid token |
| Empty output, exit code 0 | The field exists and is empty; the exit code was lost in a pipe; under WSL, a variable is missing from `WSLENV` |
| `authorization timeout`, after about 60 seconds | The operator did not approve in time: ask, do not retry in a loop |
| `authorization prompt dismissed, please try again` | The operator refused or closed the prompt: ask before you raise it again |
| The call is killed with no message from `op` | Your own timeout is shorter than `op`'s 60 seconds: raise it |
| `timeout: command not found` | A stock Mac has no GNU `timeout`: see `platforms.md` |
| No prompt ever appears | The integration is off, the app is not running, or the shell cannot reach the app |
| A prompt on every call | The session does not carry over between this harness's tool calls: batch the reads in one invocation, or use one `op run` |
| The value is right, but the consumer rejects it | A copy made before a rotation: see `advanced.md` |
| Under WSL, `execvpe(/bin/bash) failed` from `op run` | The child started in the default WSL distribution: see `platforms.md` |

## The session expired in the middle of a chain

Authorization ends after 10 minutes with no `op` call, after 12 hours at most, and when the app locks.
Any `op` call counts: an `op account list` kept a session alive in testing.
A long chain (build, deploy, smoke test) can cross the 10 minutes between two reads, and the next read then prompts again, or fails when nobody approves.

- Resolve every secret at the start of the chain, not where each is used.
- If a later step must read again, tell the operator at the start that a second prompt will come.
- Recovery is one new approval, then running the failed step again; that is cheap when the steps are idempotent.

## Special characters in an item title

A colon or an em dash in the title makes the reference invalid.
Assume that anything outside letters, digits, space, `_`, `.` and `-` is unsafe in an `op://` path.

Use IDs, which have no such characters and survive a rename:

```bash
op item get "<title>" --vault "<vault>" --format=json | jq -r '"op://\(.vault.id)/\(.id)/<field>"'
```

Or look the field up by its label.
Both forms below return the value itself, so capture it in a variable and check its length.
Run bare, either command prints the secret into the transcript.

```bash
ITEM="$(op item get "<title>" --vault "<vault>" --format=json)" || exit 1
VALUE="$(printf '%s' "$ITEM" | jq -r '.fields[] | select(.label=="<field>") | .value')"
unset ITEM
printf '%s' "$VALUE" | wc -c
```

Without `jq` (`--reveal` is needed, because `op` hides sensitive fields by default):

```bash
VALUE="$(op item get "<title>" --vault "<vault>" --fields "label=<field>" --reveal)" || exit 1
printf '%s' "$VALUE" | wc -c
```

That last form wraps a value that contains a comma in double quotes.
For a secret that may contain a comma, use an `op://` reference.

## Fields that need a query parameter

A one-time password and an SSH key take a query parameter, not a bare field name.
The syntax is in <https://www.1password.dev/cli/secret-reference-syntax/>:

```bash
OTP="$(op read --no-newline 'op://Vault/Item/one-time password?attribute=otp')" || exit 1
KEY="$(op read 'op://Vault/ssh key/private key?ssh-format=openssh')" || exit 1
printf '%s' "$OTP" | wc -c
```

Capture both, as with any other read: a bare `op read` prints the code or the private key into the transcript.
