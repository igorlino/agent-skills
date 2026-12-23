# The probe

Use this to find out what a sandbox closes, before you rely on it and after each change.
`scripts/sandbox-probe.sh` runs **inside** the sandbox, as the program you worry about would.
It creates and removes one empty file for each write test, starts `cmd.exe /c exit 0` under WSL, and prints no value of a variable or a file.

## Contents

- [Run it](#run-it)
- [Read it](#read-it)
- [What each check means](#what-each-check-means)
- [False passes](#false-passes)
- [What it cannot check](#what-it-cannot-check)

## Run it

Put the script where the sandbox can read it, and give it what you expect:

```bash
bash sandbox-probe.sh --rw "$work" --ro "$docs" --allow-host api.example.com --deny-host example.org
```

| Option | Expectation |
| --- | --- |
| `--rw DIR` | A write to `DIR` works |
| `--ro DIR` | `DIR` can be read, and a write to it fails |
| `--allow-host HOST` | `https://HOST` answers |
| `--deny-host HOST` | `https://HOST` does not answer |
| `--no-network` | The sandbox is meant to have no network |
| `--strict` | Every `open` and every `unknown` among the things a sandbox should close is a failure |

Without options it only reports.
Run it once on the bare machine first: every line that says `open` there is what the sandbox has to close.

Use `--strict` for tier 2 and tier 3, where nothing of the host should show.
For an agent's own sandbox it fails on purpose in several lines; read them and decide which ones the task can live with.

## Read it

| State | Meaning |
| --- | --- |
| `open` | The program can do it |
| `closed` | It cannot |
| `unknown` | The check could not run here. Never read it as closed |
| `ok`, `FAIL` | An expectation from the command line holds, or does not |
| `info` | A fact to know, such as being root inside |

The exit code is 1 when a line says `FAIL`.

## What each check means

| Check | Open means |
| --- | --- |
| `env-secrets` | A variable whose name looks like a secret reached the sandbox. The sandbox inherited the environment of the shell that started it |
| `ssh-agent` | The program can sign with the person's keys without reading them |
| `home-secrets` | A usual credential file can be read: SSH keys, cloud and registry tokens, the sign-in files of agents |
| `home-write` | Shell startup files can be changed, and run at the person's next login |
| `git-hooks`, `git-config` | The program can leave code that git runs on the host |
| `container-socket` | A connection to the container runtime works: that is root on the host |
| `windows-interop` | Under WSL, a Windows program started, and it runs outside every Linux sandbox |
| `windows-files` | Under WSL, the Windows user directories can be read |
| `network` | A public host answered |
| `metadata` | The address that cloud machines serve credentials from answered |

## False passes

- **`--deny-host` without an `--allow-host` that answered is a failure.**
  With no network at all, every host is "denied".
  Give `--no-network` when that is the intent.
- **A 403 for a denied host is shown, not trusted.**
  A proxy that refuses a host answers 403, and so can the site; the log of the proxy tells them apart.
- **A missing tool gives `unknown`.**
  An image without `curl` and `python3` cannot test the network, and the script says so in place of printing `closed`.
- **`--ro` on a directory that is not there is a failure.**
  A mistyped mount leaves nothing to test.
- **The run itself must succeed.**
  When the command that starts the probe fails, the sandbox was not tested; do not count the missing output as blocked writes.
- **A test directory under `/tmp` proves little**: many sandboxes leave `/tmp` writable.

## What it cannot check

- Whether the agent's file tools obey the same limits as its shell.
  Ask the agent to create a file in a denied place with its file tool, and look on the host whether it is there.
- Data leaving through a host that is allowed.
- Programs that ignore the proxy variables: the probe uses `curl` or Python, which obey them.
- DNS as a way out, IPv6, and services on the host's loopback address.
- What the sandbox does to processes, memory and time.
- Anything about the kernel or the virtual machine below.
