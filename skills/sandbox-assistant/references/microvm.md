# A microVM

Use this for an agent that runs with permission prompts off or without a person watching, for a repository you do not trust, and when a directory must really be read-only.
The examples are from Docker Sandboxes (`sbx`), which changes with nearly every release: this file holds what practice showed, not its commands.
For the commands, read `sbx version` and the help of the one command you need, and Docker's own skills (`docker/skills`, the `docker-sandboxes-*` ones).

The practice below was gathered on sbx 0.45 to 0.51.
On 0.55.0 and on 0.57.0 the probe ran in a sandbox of the `shell` agent with one writable and one read-only directory; [What the probe showed](#what-the-probe-showed) has the result.

## Contents

- [Before the first sandbox](#before-the-first-sandbox)
- [State that is fixed at creation](#state-that-is-fixed-at-creation)
- [Network](#network)
- [Credentials](#credentials)
- [Mounts](#mounts)
- [What runs on the host](#what-runs-on-the-host)
- [Lifecycle](#lifecycle)
- [Prove it](#prove-it)
- [What the probe showed](#what-the-probe-showed)

## Before the first sandbox

- **Ask the tool for its state.**
  On 0.55.0, `sbx create` ended with "failed to run sandbox container" and nothing else; `sbx diagnose` named the cause: no permission on `/dev/kvm`.
  The notes of 0.56.0 say that `sbx create` now explains it.
  Run the diagnosis first all the same, and read its failed lines.
- **After an update, the daemon is still the old version** until it restarts, and it asks before it does: without a terminal, every command ends with "cannot prompt for restart".
  A restart stops every running sandbox, so it is the person's step.
- **Some steps need a person**: signing in, and anything with `sudo`, such as access to the virtualization device.
  Ask for them at the start, name the exact command and what it grants, and never in the middle of a long run: a prompt that nobody sees ends as a timeout.
  A shell without a terminal cannot ask for a password; say so and stop, instead of trying again.
  Under WSL, nested virtualization must be on, and a permission granted with an access list lasts until WSL restarts.
- **A network policy must exist** before anything works; choose the starting posture on purpose.
- **Record the version you checked on**, and treat another version as a notice to probe again, not as an error.

## State that is fixed at creation

Mounts, the kit or template, and credentials belong to the sandbox from the moment it is made.
Attaching again with one more directory or another credential was ignored without an error.
A wrapper script should compare what was asked with what the sandbox has, warn, and offer to remove and create it again.

## Network

- Start from deny, and allow the hosts the work needs for this sandbox, not for the machine.
- **A wildcard covers what the tool says, not what it looks like.**
  A pattern for subdomains did not cover the host that a credential was bound to; list such a host exactly.
- A blocked host answers with 403 from the proxy.
  Tell the agent that 403 means "not allowed, do not retry", or it will try other routes.
- Test with one host that must answer and one that must not.
  A check that accepts "no connection" as proof of a block passes when the sandbox has no network at all.

## Credentials

- **The default is none.**
  The agent signs in inside the sandbox.
  A setup that asks for keys at every creation pushes people towards long-lived keys.
- **With a proxy**, the real value stays on the host and the sandbox sees a placeholder.
  This works for a value in an HTTP header.
  A signature computed from the secret, and a secret used by another protocol, need the real value inside; say so and limit its rights.
- **One credential for one host**, and scoped to one sandbox where the tool allows it: a secret is otherwise visible to every sandbox of the machine.
- Never give a secret as an argument: it stays in the shell history and in the state of the sandbox.
- Keep the SSH agent and push rights out.
  The result comes back through the mount or a clone, and the person pushes.

## Mounts

- Mount at the same absolute path as on the host, so that paths in messages mean the same on both sides.
- **Read-only is enforced from outside the VM.**
  Check it from the host side as well: inside, the mount table can show it as writable while writes fail.
- A program that is root inside can mount something over a read-only path for itself; the host's data stays protected, what the program sees does not.
- A read-only path that is mistyped can be created empty and protected, while the directory you meant stays as it was.
  Check each path before the run.
- Prefer a clone for a repository you do not trust.
  Fetch its commits before you remove the sandbox, or they are gone.

## What runs on the host

Some parts of a sandbox setup run outside it, with the person's rights:

- the command that fetches or refreshes a secret;
- hooks of an environment or kit file;
- local MCP servers started over standard input and output;
- a browser that the sandbox asks the host to open.

None of them may live in a directory the sandbox can write.
Call a secret store directly there, not a script from the repository.

## Lifecycle

- **Name a sandbox from the agent and a hash of the directory's path.**
  With the folder name alone, two projects called `api` shared one sandbox.
- Each sandbox keeps a disk of several gigabytes until it is removed.
- Make the cleanup command a dry run by default: it reaches every stopped sandbox of the machine.
- Pin the tools inside the image by version and raise them in a reviewed change.
  When a tag gives a new digest for the same version, stop: only a person can tell a rebuild from a replaced image.

## Prove it

Create a throwaway sandbox, run `scripts/sandbox-probe.sh` in it with `--rw`, `--ro`, `--allow-host` and `--deny-host`, and remove it in a trap.
When the command that runs the probe fails, that is a failure of the test: a write that "did not happen" because the sandbox never started proves nothing.

## What the probe showed

Docker Sandboxes 0.55.0 and 0.57.0 on Linux under WSL2, network policy "balanced", in December 2026.
Both versions gave the same lines:

| Check | Result | What it means |
| --- | --- | --- |
| Credential files of the host's home directory | Closed | The home directory inside is the sandbox's own |
| Read-only directory | A write failed | Enforced |
| An allowed host, and one that is not | 200, and 403 from the proxy | The policy works, and the block is an answer, not silence |
| `.git/hooks` and `.git/config` of the mounted directory | **Writable** | A hook written inside runs on the host at the person's next git command there |
| `sudo` inside | Works without a password | The program is root in the VM; the VM is the boundary |
| Socket of a container runtime | Accepts a connection | It is the VM's own runtime, not the host's |
| Variables with secret-looking names | Two were set | Set by the sandbox, not inherited from the host's shell; with a credential proxy they hold placeholders. Check which ones on your setup |
| A hook file written inside to `.git/hooks` | On the host afterwards, executable | Seen directly on 0.57.0, after the sandbox was removed |
| Windows programs and drives | Not there | |

Two refusals that 0.57.0 added, both seen:

- **A mount that overlaps the tool's own configuration and credentials is refused**, read-only too: mounting all of `~/.config` ended with an error that names a setting to allow it.
  Leave that setting off, and mount the one directory the work needs.
- **A directory on a Windows drive under WSL is refused without a terminal**, and asks for a confirmation with one.

The first bold line is the one to act on: a microVM protects the host from the program, and the mounted directory is still the host's.
For a repository you do not trust, use a clone inside, or look at `git status`, the hooks directory and `.git/config` on the host before the next git command.
