---
name: biometric-1password
description: >
  Use when a coding agent, or a task-runner recipe an agent runs, needs a secret from 1Password
  (`op://`) on the operator's own desktop: choosing between `op run`, `op inject` and `op read`,
  an approval prompt (Touch ID, Windows Hello, system password) that appears, repeats or times
  out, "no active session found", "No accounts configured", an empty secret with exit code 0,
  `op` called from WSL, storing a new secret with `op item create`, or keeping a secret out of
  the transcript, the command line and the disk. Do not use for unattended CI or cron, for a remote host or container that cannot
  reach the desktop app (use a service account there), or for 1Password Environments and its MCP
  server, which have their own plugin.
compatibility: >
  Requires the 1Password CLI (`op`) 2.x and the 1Password desktop app with its CLI integration
  turned on, on the same machine as the shell: macOS, Windows or Linux, and WSL through the
  Windows `op.exe`. The helper scripts need bash 3.2 or later, or zsh.
metadata:
  author: igorlino
  domain: secrets
  version: "4.1.2"
  tested-with: "1Password CLI 2.42.0 (Windows op.exe called from WSL2 Ubuntu, desktop app integration); helper scripts under bash 5.3, bash 3.2.57 and zsh"
  tags: "1password, op, secrets, credentials, biometric, wsl"
---

# 1Password from an agent shell

`op` is easy to call; the judgment is in where the secret ends up and how often a human is interrupted.
This skill is that judgment: which mechanism to pick, how to behave around the approval prompt, and the failures that return nothing and still exit 0.
1Password's docs and the installed CLI are the facts layer: read them, do not recall them.

No vault, item or account name is built in: use the target project's own.

## Read the installed version, not your memory

| Question | Ask |
| --- | --- |
| Which `op` runs here | `op --version`, `command -v op op.exe` |
| Whether that `op` is the binary or a wrapper script (common under WSL) | `file "$(command -v op)"` |
| Which accounts are signed in | `op account list` (no prompt, no secret) |
| Which account holds a vault | `op vault list --account <address>`, once for each account (may prompt) |
| What a command accepts | `op <command> --help` |
| How the app integration works and when it expires | <https://www.1password.dev/cli/app-integration/> and <https://www.1password.dev/cli/app-integration-security/> |
| Every `OP_*` variable | <https://www.1password.dev/cli/environment-variables/> |
| Secret reference syntax | <https://www.1password.dev/cli/secret-reference-syntax/> |

When the docs and the installed binary disagree, the binary wins.
`op --version` and `op account list` need no session; expect any command that reads an account's data to prompt.

## Two disqualifiers: check both first

If either holds, the desktop prompt cannot work, whatever the configuration.
Use a service account or the runtime's secret store instead; `references/advanced.md` says how to lock a service account down.

1. **No human at the keyboard**: CI, cron, a deployed service.
   Someone has to approve the prompt.
2. **The shell cannot reach the desktop app**: a remote dev box, a container, a cloud agent.
   The CLI and the app talk over a local channel (XPC on macOS, a Unix socket on Linux, a named pipe on Windows).
   An SSH session into the desktop machine is a different login session: treat it as unsupported unless the live check below passes there.

## Fastest path

```bash
# 1. Rule out the environment. No secret is touched and no prompt appears.
op --version && op account list

# 2. Tell the operator a prompt is coming, then read. Check the exit code AND the length.
TOKEN="$(op read --no-newline --account "${OP_ACCOUNT:?set OP_ACCOUNT}" 'op://Vault/Item/field')" || exit 1
[ -n "$TOKEN" ] || { echo "empty secret" >&2; exit 1; }

# 3. Never echo $TOKEN. Verify by length only.
printf '%s' "$TOKEN" | wc -c
```

Better: skip the variable with `op run`, below.

## References

`SKILL.md` holds what applies every time.
Open a reference when its row matches.

| Open | When |
| --- | --- |
| [references/diagnostics.md](references/diagnostics.md) | A read failed, hung, returned empty or returned an old value: an ordered checklist, the error messages and their causes |
| [references/platforms.md](references/platforms.md) | The shell is in WSL, on Windows or on Linux; a script must run on a stock Mac (bash 3.2, no `timeout`); the skill runs under another agent CLI |
| [references/authoring.md](references/authoring.md) | Wiring a credential read into a script, a justfile, a Makefile or an npm script; deciding whether a recipe is agent-runnable; testing credential code with a stubbed `op` |
| [references/op.just](references/op.just) | Drop-in `just` recipes: `op-doctor`, `op-check`, `op-run`, `op-inject`, `op-live-check` |
| [references/advanced.md](references/advanced.md) | A service account, starting the whole agent under `op run`, storing a new secret, an OS-keychain cache, a rotation, cleaning up rendered files, shipping a secret over SSH |

## How approval works

An approval is not tied to a command.
It authorizes a **session**, and the session's identity depends on the platform:

| Platform | The session is | Consequence for an agent |
| --- | --- | --- |
| macOS, Linux | The terminal (`tty`) plus its start time; sub-shells of that terminal share it | An agent's tool shell often has no terminal (`tty` prints `not a tty`). The docs do not say what the session is then: measure it with the live check |
| Windows, and WSL through `op.exe` | The process that calls `op`, plus its start time | Reproduced under WSL: one approval covered later `op` calls from separate agent tool calls |

Authorization ends after 10 minutes without an `op` call, after 12 hours at most, and when the app locks.
Then the next call prompts again.
Reproduced: a read after 10 idle minutes prompted, and so did a read after the app was locked; in between, an `op account list` was enough to keep the session alive.

So do not promise the operator "one prompt" or "a prompt per call" from memory.
Run the live check once per machine and harness, and plan the prompts from what it reports.

Without the integration, `op` has no session at all in an agent shell, and fails with `no active session found for account …` or `No accounts configured for use with 1Password CLI`.
An `eval $(op signin)` in the operator's terminal does not reach the agent's shell.
Retrying does not help: the session is not there.

## Pick the mechanism first

| Situation | Mechanism | Why |
| --- | --- | --- |
| The value is already in the environment (a CI secret, an operator export) | Use it as it is | Reading it again costs a prompt for nothing: always check first |
| A subprocess needs the secret | **`op run --env-file=… -- cmd`** | The value lives in that process's environment only: not on disk, not in a command line, not in the transcript. **The default**, except under WSL, where `op read` into a variable for that one command is simpler (`references/platforms.md`) |
| A config file needs the secret | **`op inject -i tpl -o out`** | Renders a template that holds `op://` references; commit the template, never the output |
| A file must hold the raw secret | `op read --out-file f --file-mode 0600` | Check the mode afterwards: under WSL it came out `0644` |
| The agent needs one value in a variable, with a human present | `op read` | The shape most likely to end up printed |
| The same narrow secret on every build | An OS-keychain cache (`references/advanced.md`) | Seeded once from 1Password, then no `op` call |
| The team uses 1Password Environments | 1Password's own plugin and MCP server: <https://github.com/1Password/1password-claude-plugin> | Not covered here |
| Unattended: CI, cron, a deployed service | A service account or the runtime's secret store | Nobody can approve a prompt |
| A long chain that reads many secrets at different times | Hand the step to the operator | Prompts scattered through one agent turn are worse than a hand-off |

### `op run`: secrets as environment variables, for one subprocess

The env file holds references, not secrets, so it is safe to commit:

```bash
# .op.env
GITHUB_TOKEN=op://Vault/CI Token/token
DB_PASSWORD=op://Vault/Database/password
```

```bash
op run --env-file=.op.env --account "$OP_ACCOUNT" -- ./deploy.sh
```

One `op run` resolves every reference in the file in one call, and it reads them again on each run, so a rotation needs no change here.

Two limits:

- **Masking is an exact-string match.**
  `op run` replaces the secret with `<concealed by 1Password>` on the child's stdout and stderr.
  Reproduced: a base64 copy, a reversed copy and a value printed in two halves all came out in clear.
  The child is trusted with the secret: wrap the one command that needs it, not `bash -c` around a whole script, a package manager or a test runner whose output you will read.
- **Under WSL the child is a Windows process.**
  A Linux command needs `wsl.exe` and `WSLENV`; without them the variable is empty and the exit code is 0.
  See `references/platforms.md` before using `op run` there.

### `op inject`: render a config file from a template

```yaml
# config.tpl.yaml: committed
database:
  password: op://Vault/Database/password
```

```bash
op inject -i config.tpl.yaml -o config.yaml --account "$OP_ACCOUNT"
chmod 600 config.yaml
# use it, then delete it: see references/advanced.md
```

## Turning the integration on

**Prerequisites, once per machine.**
The desktop app is installed, running and signed in.
Its CLI integration is on (Settings, Developer, "Integrate with 1Password CLI").
On Linux it also needs PolKit with an authentication agent, and Settings, Security, "Unlock using system authentication".
`op` 2.x is on the `PATH`.

**`OP_BIOMETRIC_UNLOCK_ENABLED` is a switch, not the mechanism.**
`true` turns the app integration on for that call and `false` turns it off.
Reproduced on Windows: with the app setting on, reads worked without the variable; with `false`, `op` answered `No accounts configured for use with 1Password CLI`.
Setting it to `true` is harmless and makes a script independent of how the CLI was configured.
Setting it to `false` is how a service-account script refuses to fall back to a person's account.

**"Biometric" names one unlock method of several.**
The prompt asks for whatever the machine has: Touch ID, an Apple Watch, Windows Hello, or the account or system password.
Do not tell the operator to "approve the Touch ID prompt" unless you know the machine has the sensor, and do not conclude the pattern is unavailable because it has none.

**Always name the account.**
With two accounts signed in and neither `--account` nor `OP_ACCOUNT`, `op` fails with `multiple accounts found. Use the --account flag or set the OP_ACCOUNT environment variable to select an account`.
Use the full sign-in address (`team.example.1password.com`), and set `OP_ACCOUNT` once in the project's environment so every call inherits it.
When you do not know which account holds a vault, `op_resolve_account_for_vault` in `scripts/op-helpers.sh` finds it and caches the answer.
It refuses a vault that exists in more than one account: built-in vaults such as `Private` exist in every account.

**Give a call that may prompt more than a minute.**
A cold call waits for a person to notice the prompt, read it and approve it: measured approvals took 14 to 16 seconds, and a warm read under WSL took 3 seconds.
`op` itself waits about 60 seconds, then fails with `authorization timeout` and exit code 1; a dismissed prompt fails at once with `authorization prompt dismissed, please try again`.
Set your own timeout above that, at 90 to 120 seconds, so you get `op`'s message and not a killed process; 10 seconds is enough for a call that will not prompt.
A stock Mac has no `timeout` binary: see `references/platforms.md`.

**tmux is not required.**
Several public skills run every `op` call inside tmux, to keep one terminal across tool calls; that advice is for a manual `op signin`, not for the app integration.
Reproduced under WSL: `op read` in a detached tmux session worked with no extra prompt.
On macOS and Linux a tmux pane is a different terminal, so it is a different session: expect it to prompt on its own, and do not add tmux to fix a prompt problem you have not measured.

## Agent conduct around the prompt

The prompt interrupts a person.
An agent that fires it carelessly spends the operator's attention and can hang on an approval that never comes.

- **Announce before you trigger it.**
  Say which secret and why, then run the command.
  A prompt that appears unannounced reads as a security event.
- **One prompt at a time, in the foreground.**
  Never run `op` calls in parallel or in the background.
  Reproduced: two reads started together on a cold session raised two prompts, and the operator cannot tell which is which.
  A script that could run twice needs a lock (`references/authoring.md`).
- **Never retry in a loop.**
  Each retry can be another prompt.
  Retry once on an empty first read; after that, stop and report.
  `op_read_with_retry` in `scripts/op-helpers.sh` does exactly that.
- **Batch the reads.**
  For several references, read them one after another in one shell invocation, or use one `op run`, so they share one session whatever the platform.
- **Set your tool call's timeout to 90 seconds or more** for a call that may prompt.
  A harness with a 30-second default drops the call before the operator can approve.
- **Tell the operator about both prompts.**
  Most agent CLIs ask for permission to run the command, and then 1Password asks again.
  Say so, or the second prompt looks like a failure of the first.
- **If it times out or is dismissed, ask.**
  "The approval prompt timed out; are you at the keyboard?" is better than a silent retry or a switch to a broader credential.
  A dismissed prompt is a "no": do not raise it again without asking.
- **Hand off when the count grows.**
  For more than two or three secrets at different times, give the operator the exact command to run in their own terminal.

## Never let a resolved secret reach a durable surface

An agent's tool output is a transcript.
A secret printed there is stored where neither you nor the operator can remove it.

- **Never print a resolved value**, not even to confirm success.
  Verify by length: `printf '%s' "$TOKEN" | wc -c`.

- **Never run a program that prints a secret on its own**, such as a token generator.
  Pipe its output into the consumer, and read its source only if you must: a script can hold a literal.

- **Never put a secret in a command line.**
  Other local users can read command lines, and they reach process logs.
  Use stdin, an environment variable, or `op run`.

- **Never print the JSON of an item.**
  `op item get --format json` includes the secret values.
  Pipe it straight into a filter that selects only labels or the category.

- **Beware `set -x`** in a script that captures a secret: tracing prints the value.

- **Keep `op`'s stderr out of shared logs.**
  A failed read repeats the whole reference, with the vault and item names.
  The same holds for `OP_DEBUG=true`.

- **Redact before you show anything shaped like an env file.**
  `grep -v PASSWORD` is not a redactor: a token with another name passes.
  Redact every key that matches `TOKEN|SECRET|PASSWORD|KEY|DSN|CREDENTIAL`, whatever the case:

  ```bash
  awk -F= '
    /^[[:space:]]*(#|$)/ { print; next }
    tolower($1) ~ /(token|secret|password|key|dsn|credential)/ {
      printf "%s=<redacted, %d bytes>\n", $1, length($0) - length($1) - 1
      next
    }
    { print }
  ' some.env
  ```

## Empty is not an error

A secret can come back empty with exit code 0, and the empty value then fails much later, far from the cause.
Check the exit code and the length, every time.

Reproduced on `op` 2.42.0:

| Case | Exit code | Output |
| --- | --- | --- |
| The field exists but holds nothing, such as a Login with no `username` | 0 | Empty |
| The item has no field of that name | 1 | `item '…' does not have a field '…'` on stderr |
| The exit code is lost: `op read … \| wc -c`, or `VAR=$(op read … 2>/dev/null)` with no check | 0 | Empty |
| Under WSL, a variable from `op run` that is not listed in `WSLENV` | 0 | Empty in the Linux child |

A wrong field name therefore fails loudly on this version, but only if the script looks at the exit code.
Earlier use on macOS saw an empty first read right after an approval; it did not reproduce here in three cold reads, and a single retry on empty costs little, so the helpers keep it.

The field that holds the secret depends on the item's category:

| Category | Field |
| --- | --- |
| Login | `password` |
| API Credential | `credential` |
| Secure Note | Named by the item: no default, inspect it |

Inspect an item without printing a value:

```bash
op item get "<title>" --vault "<vault>" --account "$OP_ACCOUNT" --format=json \
  | jq '{category, fields: [.fields[] | {id, label, section: .section.label, type}]}'
```

That is one call, and the filter drops every value before anything is printed.

## Helpers and the live check

`scripts/op-helpers.sh` is a bash library with these rules built in: `op_doctor` (prerequisites, no secret), `op_read_biometric`, `op_read_with_retry`, `op_preflight_len` (length only), `op_read_to_file`, `op_run_biometric`, `op_inject_biometric` (mode 0600), `op_read_field` (no `jq`), `op_item_category`, `op_read_by_title_json` (titles with special characters), and `op_resolve_account_for_vault`.
It treats an empty value as a failure, needs no `jq`, and runs under bash 3.2, bash 5 and zsh.
Without `OP_ACCOUNT`, each helper picks the account itself: the only one signed in, or the one that holds the reference's vault.
Under WSL with no `op` on the `PATH`, sourcing it defines an `op` function that calls `op.exe` (`references/platforms.md`).
`scripts/tests/op-helpers-test.sh` checks that against a stubbed `op`, with no session and no network.

**On a new machine or harness, run the live check once, from the agent's shell.**
A stub cannot show whether the prompt reaches this shell, how long an approval takes, or whether a second call prompts again.

```bash
bash scripts/live-check.sh 'op://<Vault>/<Item>/<field>' [account-address]
```

It reads the one reference you name and prints lengths only.
Use an item made for the test, not a real credential: ask the operator to create one.
When there is none, do not run it on a real secret; do the task, and tell the operator that the number of prompts is not measured on this machine.

To use the library from a project script, source it by the path where the skill is installed:

```bash
. "<skill directory>/scripts/op-helpers.sh"
export OP_ACCOUNT_FULL="team.example.1password.com"
TOKEN="$(op_read_with_retry 'op://Vault/Item/field')" || exit 1
```

## One-time setup checklist

- [ ] The desktop app is installed and the target account is signed in.
- [ ] The app's CLI integration is on (Settings, Developer).
- [ ] An unlock method works for the app.
- [ ] `op` 2.x is on the `PATH` (`op --version`).
- [ ] The full account sign-in address is known (`op account list`) and set as `OP_ACCOUNT` for the project.
- [ ] The vault is confirmed (`op vault list`): verify, do not assume.
- [ ] The shell that runs `op` is on the same machine as the app.
- [ ] `bash scripts/live-check.sh '<ref>'` passed once from the agent's shell.
