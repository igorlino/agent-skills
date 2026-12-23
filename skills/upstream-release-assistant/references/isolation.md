# Run a release you do not trust yet

Use this before you run a downloaded release to compare or reproduce: on a developer's machine, or when you write the CI job that does it.
A new release is code from the internet, and a stolen release is published the same way as a good one.
The run needs none of what the machine holds, so give it none.

The commands were run with bubblewrap 0.11.1 and Docker 29.10.2 on Linux, with a release of yq as the program.

## Contents

- [Always](#always)
- [Fetch with the network, run without it](#fetch-with-the-network-run-without-it)
- [On Linux: bubblewrap](#on-linux-bubblewrap)
- [Anywhere with a container runtime](#anywhere-with-a-container-runtime)
- [In CI](#in-ci)
- [Check that it holds](#check-that-it-holds)
- [What it does not protect](#what-it-does-not-protect)

## Always

These cost nothing and need no tool:

- **A new directory** from `mktemp -d`, with a **copy** of the inputs.
  Never run the release inside the working tree: it can read the git config and write hooks.
- **The exact version, and its published checksum.**
  A checksum proves the download is the published file, not that the file is harmless.
- **An empty environment and an empty home:** `env -i PATH=... HOME=<the new directory>`.
  Tokens live in variables, and in files under the real home: `~/.config/gh`, `~/.ssh`, `~/.aws`, `~/.npmrc`.
- **A time limit:** `timeout 60 ...`.
- **No install scripts** for a package: `npm install --ignore-scripts`; for pip, `--only-binary :all:` so that no build script runs (documented).

This is enough for a tool the project already runs every day at the version before.
Add the next step when the run is the first contact with that code: a new tool, a new major version, a project that changed hands, a release a few hours old, or anything built from source.

## Fetch with the network, run without it

A comparison has two phases with different needs:

| Phase | Network | Runs code from the release |
| --- | --- | --- |
| Download and check both releases | Yes | No |
| Run them on the inputs | No | Yes |

Keep them apart.
A program without a network cannot send away what it reads, which is the main way a stolen release does harm.
A tool that must reach the network to work needs an allow-list of hosts, and that is a job for a sandbox tool with a network policy, not for these commands.

## On Linux: bubblewrap

```bash
work="$(mktemp -d)"          # holds bin/<tool> and a copy of the inputs in work/
timeout 60 bwrap --unshare-all --die-with-parent --new-session \
  --clearenv --setenv PATH /usr/bin:/bin --setenv HOME /work \
  --ro-bind /usr /usr --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
  --ro-bind-try /etc/alternatives /etc/alternatives \
  --proc /proc --dev /dev --tmpfs /tmp \
  --ro-bind "$work/bin" /tool --bind "$work/work" /work --chdir /work \
  /tool/yq '.a' in.yaml
```

- `--unshare-all` takes away the network and the view of other processes.
- Only what a `--bind` names exists inside: no `/home`, no `/run` with its sockets, and of `/etc` only the links that Debian and Ubuntu use for commands such as `awk`.
  Without them, a comparison script that calls `awk` gets "not found" inside, and prints a wrong result when it ignores the error.
- The one writable place is the copy of the inputs, and the results are read from there afterwards.
- `--new-session` stops the program from typing into the terminal that started it.

A program that is not statically linked finds its libraries under `/usr`; one that reads `/etc` needs those files bound read-only, one by one.

## Anywhere with a container runtime

```bash
docker run --rm --network none --read-only --cap-drop ALL \
  --security-opt no-new-privileges --pids-limit 256 --memory 1g \
  --user "$(id -u):$(id -g)" --tmpfs /tmp -e HOME=/work \
  -v "$work/bin:/tool:ro" -v "$work/work:/work" -w /work \
  debian:stable-slim /tool/yq '.a' in.yaml
```

- Mount the two directories and nothing else: never the home directory, the repository, or the socket of the container runtime.
- Check each host path before the run.
  With `-v`, a path that does not exist is created as an empty directory and mounted without an error (documented), so a typing error compares nothing.
- Pull the image before, since the run has no network.

Who can start a container on a usual Docker installation can become root on that machine.
The container limits the program, not the person or the agent that starts it.

## In CI

The runner is thrown away after the job, which is the strongest isolation here, as long as the job holds nothing worth taking:

- **No secret** in the job, and `permissions: contents: read`.
- **`persist-credentials: false`** on the checkout, or the token stays in the git config of the working tree.
- **A second job writes** the comment or the issue, from the text the first job left, and runs only code of the base branch.
- **No cache that other jobs restore** is written by the job that ran the release.

## Check that it holds

Run the checks once with a shell in place of the tool, and read the answers:

```bash
ls /home; env | wc -l; touch /tool/x; getent hosts github.com
```

Expected: no home directory, three or four variables, "Read-only file system", and no address.
A setup that was never checked this way is an assumption.
Make each probe fail for one reason only: a probe that could not start, or that was skipped, is not a pass, and "no answer" from the network must be told apart from "the sandbox did not start".
Check again after each change of the command, because one more mount or variable is how the boundary gets wider.

The `sandbox-assistant` skill, when it is installed, has a probe script for this check that looks at more: credential files, the socket of a container runtime, git hooks, and Windows programs under WSL.
It also covers what this page leaves out: an agent's own sandbox, a microVM, and how to widen a jail as little as possible when a command is blocked.

## What it does not protect

- **The kernel is shared** with bubblewrap and with a container.
  For code you expect to be hostile, use a virtual machine or a throwaway cloud runner, and do not use these commands.
- **What you mount is exposed**: a writable directory can be filled or changed, and a readable one can be read.
- **The result is still text from outside.**
  A program can print an instruction for the agent that reads its output: treat it as data, like the release notes.
- **After the run**, the machine that later installs the release for real is not protected by any of this.
  The sandbox buys the time to look before that.
- macOS and Windows were not checked; bubblewrap does not exist there.
