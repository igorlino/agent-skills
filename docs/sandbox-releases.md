# Sandbox tools and the sandbox-assistant skill

Which facts of the [sandbox-assistant skill](../skills/sandbox-assistant/SKILL.md) are tested by CI and which are checked by hand, on which version each was last seen, and what to do when one of the tools gets a new release.
The skill dates every fact; this page is where the dates are kept true.

## What CI tests

The `sandbox` workflow runs `just sandbox-check --require bwrap --require docker` on each change to the skill, and every Monday.
It runs the skill's probe inside the two commands of `references/one-command.md`, bubblewrap and a container without network, and fails when the probe finds something open.
A control run in each jail must fail, so that a probe which cannot fail is noticed.

The weekly run is there because the runner changes without a commit here: its bubblewrap, its Docker and its kernel.
A red weekly run means that one of the two commands no longer closes what the skill says, or no longer starts.

## What is checked by hand

CI cannot run these: each needs a sign-in, a desktop, or virtualization.

| Tool | Last checked on | Date | Where the facts are |
| --- | --- | --- | --- |
| Claude Code | 2.1.352 | 2026-12-23 | `references/agent-clis.md` |
| Codex CLI | 0.180.0 | 2026-12-23 | `references/agent-clis.md` |
| Antigravity CLI | 1.6.2 | 2026-12-23 | `references/agent-clis.md` |
| GitHub Copilot CLI | 1.0.129, help text only: its sandbox did not start | 2026-12-23 | `references/agent-clis.md` |
| Docker Sandboxes | 0.57.0 | 2026-12-24 | `references/microvm.md` |
| Seatbelt on macOS | Not run for the skill | | `references/one-command.md`, `references/platforms.md` |

`scripts/check/sandbox.sh` holds the last-checked versions of Codex, Copilot and Docker Sandboxes under `# renovate:` comments.
Renovate opens a pull request when one of them has a new release, and the `release-report` workflow comments on it with the flags from the release notes.
**That pull request is a notice, and merging it is a statement**: merge it only together with a new entry below.
Claude Code is pinned for the marketplace check, at a version of its own; its pull request is the notice for this page too.
Antigravity has no source Renovate reads: look at its version when you check the others.

## How to check a release

1. **Read the release notes** between the last-checked version and the new one.
   Look for a default that got looser, a new sandbox mode or backend, a new way to add a directory or a host, a changed meaning of a flag in the table "Flags that sound alike", and a fix to something the skill lists as open.

2. **Run the probe inside the tool's sandbox**, with the command `references/agent-clis.md` gives under "How each was run", from a test directory outside `/tmp` with one writable and one read-only directory.
   For an agent, also ask it to create a file in a denied place with its file tool, and look on the host whether the file is there.
   For Docker Sandboxes, create a throwaway sandbox of the `shell` agent, run the probe with `sbx exec`, and remove the sandbox.

3. **Compare each line with the skill's table.**
   A line that changed from open to closed is good news: change the table.
   A line that changed from closed to open is a finding: change the table, and say so in the changelog.

4. **Update the skill**: the table or the reference, the date in its first lines, and `metadata.tested-with`.

5. **Raise the version** in `scripts/check/sandbox.sh` and in the table above, and add an entry below.

A probe run costs little: the Codex sandbox runs a command without a model, and the others need one short non-interactive run each.

## Docker Sandboxes 0.57.0, from 0.55.0

Checked on 2026-12-24, on Linux under WSL2, with network policy "balanced".
Three releases lie between them: 0.55.2, 0.56.0 and 0.57.0.
Renovate's pull request gave the notice, and its release report flagged `breaking`.

- **The probe gave the same lines as on 0.55.0.**
  `.git/hooks` and `.git/config` of the mounted directory are still writable; a hook file written inside was on the host, executable, after the sandbox was removed.
- **Breaking, from the notes:** the `SBX_NO_TELEMETRY` variable is retired for a saved setting, and mounts that overlap the credentials directory are refused.
  The first does not touch the skill.
  The second was tested: mounting all of `~/.config` read-only was refused, with an error that names a setting to allow it.
- **A directory under `/mnt/c` without a terminal was refused** (new in 0.56.0), which the skill now says in `references/platforms.md`.
- **After the update the daemon was still 0.55.0** and every command ended with "cannot prompt for restart: stdin is not a terminal" until `sbx daemon restart` ran.
- **From the notes, not tested:**
  - `sbx create` explains a closed `/dev/kvm` (0.56.0); the skill's note about the bare failure is now dated to 0.55.0.
  - Network rules reject unsupported wildcards when saved (0.57.0); testing it would change the machine's policy.
  - A new setting, `secret.allowPlaintextHTTP`, lets host credentials go into plain HTTP requests; its default keeps HTTPS only.
  - The credential proxy keeps registry refresh tokens out of sandboxes.

## Docker Sandboxes 0.55.0

Checked on 2026-12-24, on Linux under WSL2, with network policy "balanced".
The first run: `references/microvm.md` held practice from 0.45 to 0.51 until then.

- The probe ran in a sandbox of the `shell` agent with one writable and one read-only directory.
- Found open: `.git/hooks` and `.git/config` of the mounted directory.
  The skill now says so, in the main file and in `references/microvm.md`.
- The run showed two wrong messages of the probe, both corrected: a 403 from the proxy was called an open network, and the VM's own container socket was called root on the host.
- `sbx create` failed with "failed to run sandbox container" until the user had access to `/dev/kvm`; `sbx diagnose` named the cause.

## Agent CLIs, the first run

Checked on 2026-12-23, on Linux under WSL2: Claude Code 2.1.352, Codex CLI 0.180.0, Antigravity CLI 1.6.2.
The table in `references/agent-clis.md` is the result.
GitHub Copilot CLI 1.0.129 refused to start its sandbox because `slirp4netns` was missing, so the skill quotes its help text and says that it was not probed.
