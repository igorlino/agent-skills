# Platforms: WSL, Windows, Linux, a stock Mac, other agent CLIs

Open this when the shell is in WSL, on Windows or on Linux, when a script must run on machines you do not control, or when the skill runs under another agent CLI.

## Contents

- [Where the integration works](#where-the-integration-works)
- [WSL: call the Windows `op.exe`](#wsl-call-the-windows-opexe)
- [A stock Mac](#a-stock-mac)
- [Other agent CLIs](#other-agent-clis)

## Where the integration works

| Platform | Approval | Session | Needs |
| --- | --- | --- | --- |
| macOS | Touch ID, Apple Watch or the account password | The terminal plus its start time | The app's CLI integration |
| Windows | Windows Hello or the account password | The calling process plus its start time | The app's CLI integration |
| Linux | System authentication | The terminal plus its start time | The app's CLI integration, PolKit, a running PolKit authentication agent, and "Unlock using system authentication" |
| WSL | As Windows | As Windows | The Windows `op.exe`: an `op` installed inside WSL cannot reach the Windows app |

The source is <https://www.1password.dev/cli/app-integration/>; read it for the current list.

## WSL: call the Windows `op.exe`

Install the CLI on Windows and call `op.exe` from the WSL shell.
Everything below was reproduced with `op.exe` 2.42.0 from WSL2.

**`op.exe` is a Windows process.**
It does not see WSL's environment, and its children are Windows processes.

| What you do | What happens | Do this |
| --- | --- | --- |
| Set `OP_ACCOUNT`, `OP_SERVICE_ACCOUNT_TOKEN` or another `OP_*` variable in WSL | `op.exe` does not see it | List each name in `WSLENV`: `WSLENV="${WSLENV:+$WSLENV:}OP_ACCOUNT"` |
| `op.exe run --env-file=.op.env -- bash -c '…'` | Windows starts `bash` in the *default* WSL distribution, which may not be yours: `execvpe(/bin/bash) failed` | Start the child with `wsl.exe -d "$WSL_DISTRO_NAME" --cd "$PWD" …` |
| `op.exe run … -- wsl.exe … cmd`, with the secret's variable not in `WSLENV` | The Linux child gets an **empty** variable, and the exit code is 0 | Add every variable name of the env file to `WSLENV` for that call |
| `op.exe inject -o out` or `op.exe read --out-file f --file-mode 0600` on the WSL filesystem | The file is written with mode `0644` | `chmod 600` it at once, or write it inside a directory that is already `0700` |
| Read `op.exe`'s output in a pipe | Lines end with a carriage return | `tr -d '\r'`, and keep the exit code with `set -o pipefail` |
| Call `op.exe` inside `while read …; do …; done` | `op.exe` reads its standard input and swallows the rest of the list, so the loop ends after one pass, with no error | Give the call `</dev/null` |
| Run a Windows child from a WSL directory | `cmd.exe` warns that UNC paths are not supported | Harmless for `op.exe` itself; relative and absolute WSL paths to `--env-file` worked |

A working `op run` for a Linux command:

```bash
WSLENV="${WSLENV:+$WSLENV:}OP_ACCOUNT:GITHUB_TOKEN:DB_PASSWORD" \
  op.exe run --env-file=.op.env -- \
  wsl.exe -d "$WSL_DISTRO_NAME" --cd "$PWD" ./deploy.sh
```

The names after `OP_ACCOUNT` are the variable names in `.op.env`.
Check the result by length inside the child, because a name missing from `WSLENV` gives an empty variable and no error.

For a single value, `op.exe read` into a variable is simpler under WSL than `op run`:

```bash
TOKEN="$(set -o pipefail; op.exe read --no-newline 'op://Vault/Item/field' | tr -d '\r')" || exit 1
[ -n "$TOKEN" ] || exit 1
```

A wrapper named `op` on the `PATH` that calls `op.exe`, forwards the `OP_*` variables and strips the carriage returns lets scripts written for macOS and Linux run unchanged, except for `op run`.
`scripts/op-helpers.sh` defines one as a shell function when it is sourced and finds `op.exe` but no `op`: it keeps the bytes and the exit code, forwards the `OP_*` variables that are set through `WSLENV`, and passes standard input through, so a JSON template piped into `op item create` arrives.
A function does not reach a child process: a script started from the shell that sourced the library does not see it.
Find out whether one is installed before you add another: `file "$(command -v op)"` says "script" for a wrapper and "ELF" for a Linux binary, which cannot reach the Windows app.
With a wrapper that already strips the carriage returns, do not strip them again.

Other behaviour reproduced under WSL:

- One approval covered `op` calls from later, separate agent tool calls, until the session expired after 10 idle minutes.
- `op read` inside a detached tmux session worked with no extra prompt.
- A warm read took about 3 seconds, most of it the start of the Windows process: batch reads, and prefer one `op run` or `op inject` to many `op read` calls.

## A stock Mac

These come from use on macOS and were not run again for this version of the skill; check them on the machine with the command in the last column.

| Tool | On a stock Mac | Consequence | Check |
| --- | --- | --- | --- |
| `bash` | `/bin/bash` is 3.2 | No associative arrays, `mapfile`, `${var,,}` or `local -n` in a shared script | `/bin/bash --version` |
| Default shell | zsh | A library that may be sourced from zsh must not rely on bash word splitting | `echo "$SHELL"` |
| `timeout` | Absent: it is GNU coreutils | Resolve it: `timeout`, then `gtimeout`, then `perl -e 'alarm shift; exec @ARGV'`, then no cap | `command -v timeout gtimeout perl` |
| `jq` | Not on every macOS version | Make it optional: `op item get --fields "label=X" --reveal` needs no `jq` | `command -v jq` |
| `op` | Homebrew puts it in `/opt/homebrew/bin` (Apple silicon) or `/usr/local/bin` (Intel) | A process started by an agent or a GUI may have a short `PATH` that has neither: look in both before you say `op` is missing | `ls /opt/homebrew/bin/op /usr/local/bin/op` |
| Touch ID | Absent on a Mac mini, a Mac Studio and an iMac without a Touch ID keyboard | The prompt asks for an Apple Watch or the password; the mechanism is the same | Ask the operator |

`scripts/op-helpers.sh` runs under bash 3.2, bash 5 and zsh, and `scripts/tests/op-helpers-test.sh` checks that it sources with no error output, which is what catches a construct that only newer bash has.

Substitutions that work on both macOS and Linux:

| Instead of | Use |
| --- | --- |
| `timeout N cmd` | The resolver chain above |
| `flock` | A lock made with `mkdir`, which is atomic |
| `shred -u f` | `shred -u f 2>/dev/null \|\| rm -P f` |
| `readlink -f` | `cd "$(dirname "$f")" && pwd` |
| GNU `sed -i` | Write to a temporary file and move it |

## Other agent CLIs

The rules are at the level of the shell and the CLI, so they hold for any agent that runs commands.
What differs:

- **Loading.**
  A tool that knows skills reads the frontmatter of `SKILL.md`.
  In one that does not, name the file in whatever it does read, such as `AGENTS.md`.
- **Command approval.**
  Most agent CLIs ask before they run a command, so the operator sees two prompts: the agent's, then 1Password's.
  Say so when you ask.
- **Timeouts.**
  Limits per call differ.
  When you do not know yours, assume 60 seconds, and set it to 90 or more for a call that may prompt.
- **Running a command as the operator.**
  Some CLIs let the operator run a command inside the session, so its output joins the conversation (Claude Code: start the line with `!`).
  Use that for a hand-off; where it does not exist, print the command and wait.
- **The transcript.**
  Every one of these tools records tool output.
  The rule against printing a secret has no exception.
