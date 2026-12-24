---
name: sandbox-assistant
description: >
  Use when a coding agent or a program that is not trusted has to run isolated on a
  developer's machine: choosing between an agent's own sandbox, bubblewrap or Seatbelt around
  one command, a container and a microVM such as Docker Sandboxes; deciding whether permission
  prompts can be turned off; checking what a sandbox really closes (credential files, the
  network, the container socket, git hooks, Windows programs from WSL); a read-only directory
  that is still writable; a command the sandbox blocks and how far to widen it; or proving
  that an existing setup still isolates after a tool was updated. Do not use for the commands
  of one sandbox product (use that product's own skill or help), for the SDK of a hosted
  sandbox service, for isolation of servers and clusters, or for research on escaping a
  sandbox.
compatibility: >
  The probe script needs bash, and curl or python3 for its network checks. Checked on Linux
  under WSL2. The parts about macOS come from practice there and were not run again.
metadata:
  author: igorlino
  domain: security
  version: "0.1.3"
  tested-with: "Claude Code 2.1.352, Codex CLI 0.180.0, Antigravity CLI 1.6.2, GitHub Copilot CLI 1.0.129, bubblewrap 0.11.1, Docker 29.10.2, Docker Sandboxes 0.57.0, on Linux under WSL2"
  tags: "sandbox, isolation, security, agents, bubblewrap, docker, microvm, permissions"
---

# Sandbox assistant

A sandbox is a claim: "this program cannot reach that".
The tools that make the claim change every few weeks, their flags mean different things in each agent, and several of them leave open what their name suggests is closed.
So this skill teaches three things that outlive a release: how much isolation a task needs, the rules that hold for every mechanism, and how to prove the claim from inside.

What a tool does **today** is in its own help and in a probe, not in this file.
Each fact here names the version it was seen on; on another version, run the probe before you rely on it.

## The threat in one sentence

An agent that has private data, reads text it did not write, and has a way to send something out can be made to send the data out.
A sandbox removes one of the three: the data (nothing to take), or the way out (no network, no writable place the host later trusts).
A sandbox does not make the text it reads trustworthy.

## Choose the tier

Pick the lowest tier that removes what the task must not have.

| Tier | Use it for | It does not give you |
| --- | --- | --- |
| **0. The agent's permission prompts** | Work in a repository you trust, with a person reading each request | Any boundary: a rule matches the text of a command, not what the command does |
| **1. The agent's own sandbox** | Daily work in a trusted repository, with fewer prompts | The same boundary in every agent: [references/agent-clis.md](references/agent-clis.md) shows what each one left open |
| **2. One command in a jail** (bubblewrap, Seatbelt, a container without network) | Running a downloaded program, a build or an install whose result you want and whose code you do not trust | An agent session inside it, or a network limited to some hosts |
| **3. A microVM or a remote machine** | An agent with permission prompts off, an unattended run, a repository you do not trust, read-only directories that must really be read-only | Protection for what you mount into it or let it reach |

Two questions decide between tier 1 and tier 3:

- **Will a person read each step?**
  If not, the agent's own sandbox is the only thing between a wrong step and the machine, and of the three that were probed for this skill, none closed everything the probe looks for.
  A microVM left one thing open too: the git hooks of the mounted directory.
- **Does the task need a directory that it must not change, or credentials it must not read?**
  Check that the agent's own sandbox really does that before you rely on it; several do not.

## Rules for every mechanism

1. **Credentials stay outside.**
   No token in the environment, no credential file readable, no agent socket.
   When the task needs a credential, a proxy on the host adds it to the request, and the sandbox sees a placeholder.
   A credential behind a proxy can still be **used** from inside: give it the smallest rights.
2. **The sandbox must not write what the host later runs or trusts**: git hooks and `.git/config`, editor task files, the agent's settings and instruction files, shell startup files, the sandbox's own config, and any script the host calls to refresh a secret.
3. **Read-only is not hidden.**
   A read-only mount can be read, and a secret in it can leave.
4. **Know what is fixed at creation.**
   Mounts, credentials and the network policy of a sandbox are often set when it is made; adding one later can be ignored without an error.
   When in doubt, remove it and make it again.
5. **A failure inside is evidence, not permission.**
   A blocked command says that a grant is missing.
   Only the person decides to widen, for the exact command and the exact host: [references/unblock.md](references/unblock.md).
6. **What comes out is untrusted.**
   Review changed hooks, CI files, build scripts and agent settings before the host uses them; prefer a clone over a mount of the working tree for code you do not trust.
7. **Measure, do not infer.**
   A flag that is accepted, a config that validates, and documentation that says "blocked" are not isolation.
   Run the probe.

## Prove it from inside

`scripts/sandbox-probe.sh` runs inside any sandbox and prints what a program there can reach: credential files, secret-looking variables (names only), a writable home, git hooks, the socket of a container runtime, Windows programs under WSL, the network.
[references/probes.md](references/probes.md) says how to run it in each tier and how to read it.

Three ways a check passes falsely, each seen in real setups:

- **A dead network looks like a working block.**
  A "this host is denied" check needs a host that **must** answer next to it.
- **A check that did not run is not a pass**: a probe that was skipped, a command that could not start, a tool that is missing in the image.
- **A refused request has more than one cause.**
  A timeout, a DNS error or a 403 can come from the site; confirm the block in the log of whatever enforces it.

Run the probe again after each update of the tool, and after each change to the sandbox's settings.

## Keep a setup current

A sandbox setup is a set of statements about tools that change: "this flag confines the file tools", "this host is blocked", "this mount is read-only".
Treat each new release of an agent or a sandbox tool as a reason to run the probe again, not as a routine update.

- Write down the version each statement was seen on, next to the statement.
- Put the probe in CI for what CI can run, with a control that must fail.
- Keep a dated list of what only a person can check: an agent that needs a sign-in, a microVM that needs virtualization.
- Read the release notes for two kinds of change: a default that got looser, and a new way in or out, such as a new tool, a new mount option or a new network mode.

The `upstream-release-assistant` skill, when it is installed, has the method for the rest: how to get told about a release, and how to test what a project states about a tool before the new version is merged.
When it is not installed, that method is not part of this skill: say so, and stop at the sandbox.

## Permission prompts off

Turn them off only inside a boundary that the probe has shown, in tier 3, and never because the task is long or the prompts are tiring.
Each agent names the switch differently, and the switch means "no person reads the steps": everything the sandbox leaves open is then open to whatever text the agent reads.
Inside a microVM, turn the agent's own sandbox off too: a sandbox inside a sandbox mostly fails to start, and the outer one is the boundary.

## Limits to say out loud

- A jail and a container share the kernel with the host; for code you expect to be hostile, use a virtual machine.
- An allowed host is a way out: a program that may reach a code host can push data there.
- Whoever can start containers is usually root on that machine; the sandbox limits the program, not the person or the agent that starts it.
- A sandbox says nothing about the machine that later installs or runs the result.

## References

| File | Read it when |
| --- | --- |
| [references/agent-clis.md](references/agent-clis.md) | Relying on the own sandbox of Claude Code, Codex, Copilot or Antigravity: what each closed and left open |
| [references/one-command.md](references/one-command.md) | Running one program, build or install isolated with bubblewrap, a container or Seatbelt |
| [references/microvm.md](references/microvm.md) | Using Docker Sandboxes or another microVM: what practice showed that the manuals do not |
| [references/probes.md](references/probes.md) | Running the probe, reading its lines, and checks it cannot make |
| [references/unblock.md](references/unblock.md) | A command is blocked: sort the failure, then widen as little as possible |
| [references/platforms.md](references/platforms.md) | WSL, Windows and macOS: what differs |

## What this skill does not do

- It does not teach the commands of a sandbox product.
  Read the tool's help for the installed version; for Docker Sandboxes, Docker publishes its own skills.
- It does not make a sandbox safe by description.
  A setup nobody probed is an assumption.
- It does not judge whether code is malicious.
