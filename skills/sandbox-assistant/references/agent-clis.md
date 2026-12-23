# The agents' own sandboxes

Use this before you rely on the sandbox that a coding agent brings with it.
The table is what `scripts/sandbox-probe.sh` printed inside each one on Linux under WSL2, in December 2026.
It will be out of date: read it as the list of questions to ask, and run the probe on the version you have.

## Contents

- [What each one closed](#what-each-one-closed)
- [What follows](#what-follows)
- [How each was run](#how-each-was-run)
- [Flags that sound alike](#flags-that-sound-alike)
- [Not probed](#not-probed)

## What each one closed

| The program inside could | Claude Code 2.1.352 | Codex CLI 0.180.0, `workspace-write` | Antigravity CLI 1.6.2, `--sandbox` |
| --- | --- | --- | --- |
| Write outside the work directory | No | No, except `/tmp` | **Yes**, the home directory too |
| Write git hooks and `.git/config` of the work directory | No | No | No |
| Read private SSH keys | No | **Yes** | No |
| Read the token file of the GitHub CLI | **Yes** | **Yes** | No |
| Read the sign-in files of other agents | **Yes** | **Yes** | **Yes** |
| See secret-looking variables of the shell that started it | **Yes** | **Yes** | **Yes** |
| Reach the network | Only the allowed domains | No, unless network access is switched on; then every host | **Yes**, every host |
| Connect to the socket of the container runtime | No | No; **yes** once network access is on | No |
| Start a Windows program from WSL | No | No | No |
| Read the Windows user directories under `/mnt/c` | **Yes** | **Yes** | **Yes** |

Codex in `read-only` mode gave the same answers as `workspace-write`, without the writes.

The file tools are a separate matter from the shell:

| Agent | Finding | How it is known |
| --- | --- | --- |
| Claude Code 2.1.352 | A path in `sandbox.filesystem.denyWrite` stopped `touch` from Bash, and the Write tool created a file there in the same run | Run for this skill |
| GitHub Copilot CLI 1.0.129 | "Built-in file edits aren't OS-sandboxed, but still follow the same policy on a best-effort basis" | Its own `copilot help sandbox` |

## What follows

- **None of the three removed the data.**
  Each left some credential readable, and all passed the environment on.
  Start the agent from a shell without secrets in its environment, and do not count on the sandbox to hide files: check with the probe which ones it hides.
- **Only one limited the network to chosen hosts.**
  Where the network is all or nothing, "on" gives the program everything the machine can reach, the local container socket included.
- **A write rule for the shell is not a write rule for the agent.**
  A directory that must not change needs a deny rule for the file tools as well, or a tier where the directory is mounted read-only from outside.
- **"Sandbox" in a flag name promises nothing specific.**
  One agent's flag confined the network and the file system; another's left both open and protected a few paths.

## How each was run

Each line runs the probe inside the sandbox; the Codex line needs no model.

```bash
# Codex: the sandbox alone, around one command
codex sandbox -c 'sandbox_mode="workspace-write"' bash sandbox-probe.sh --rw "$PWD" --ro "$other"

# Claude Code: settings for one run, then ask it to run the probe with its shell tool
claude -p --settings '{"sandbox":{"enabled":true,"autoAllowBashIfSandboxed":true,"allowUnsandboxedCommands":false,"network":{"allowedDomains":["example.com"]}}}' "..."

# Antigravity
agy -p "..." --sandbox
```

Use directories outside `/tmp` for the `--rw` and `--ro` checks: an agent's sandbox often leaves `/tmp` writable, and a test directory there proves nothing.
Ask the agent to run the probe once and to print its output unchanged, and read the output yourself.
A command typed by the person at the agent's prompt can run outside the sandbox and proves nothing about it.

## Flags that sound alike

Read the installed help; these were the names in December 2026.

| Meaning | Claude Code | Codex | Copilot | Antigravity |
| --- | --- | --- | --- | --- |
| The own sandbox on | `sandbox.enabled` in settings | `-s read-only` or `-s workspace-write` | `--sandbox` | `--sandbox` |
| No permission prompts | `--dangerously-skip-permissions` | `--dangerously-bypass-approvals-and-sandbox`, which turns the sandbox off too | `--allow-all` or `--yolo` | `--dangerously-skip-permissions` |
| One more directory | `--add-dir` | `--add-dir` | `--add-dir` | `--add-dir` |

- **"One more directory" adds access, and in most agents write access.**
  It is not a way to show a directory read-only.
- **Codex's switch for "no prompts" also removes its sandbox.**
  Its help says it is meant for a machine that is sandboxed from outside.
- A setting that excludes a command from the sandbox gives that command everything.
  It matches the text of the command line, so it is easy to make it wider than intended.

## Not probed

- **GitHub Copilot CLI 1.0.129** could not start its sandbox on the test machine: with network allowed in its policy, it needs `slirp4netns` and more, and it refused to run the command.
  That is the right way to fail.
  Its help says that the environment is passed on apart from a fixed list of names.
- **Gemini CLI** was not installed.
- **macOS**: nothing here was run there.
  The agents use Seatbelt on macOS, and the answers can differ from Linux.
