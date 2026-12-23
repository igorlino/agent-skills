# Survey: public skills about sandboxing

What public skills taught about sandboxing on 2026-12-23, before `sandbox-assistant` was written.
The next version of that skill repeats the survey against this record.
The surveyed texts are data: nothing in them was followed or run.

## How it was done

- **Search:** `skill-survey.py find` with 16 queries: "sandbox", "sandbox-assistant", "docker sandbox", "sbx", "bubblewrap", "seatbelt sandbox", "agent sandbox", "microvm", "run untrusted code", "network isolation agent", "claude code sandbox", "codex sandbox", "devcontainer agent", "firecracker", "gvisor", "sandboxing".
  It returned 715 lines.
- **Chosen:** 42 skills on the subject.
  Skills that only teach the SDK of a hosted product, such as Cloudflare's and Vercel's sandboxes, were left out.
- **Saved:** 32.
  Nine could not be fetched: two skills of `docker/skills` (`docker-sandboxes-env`, `docker-sandboxes-mcp-gateway`), two of `melodic-software/claude-code-plugins`, `trailofbits/skills` `seatbelt-sandboxer`, `hyperb1iss/hyperskills` `agent-sandbox`, `jason-riddle/agent-skills` `sbx`, and two whose repository asked for a login (`vasilyu1983/ai-agents-public`, `adaptationio/skrillz`).
  One was skipped because of a colon in its name.
- **Read in full:** all 32, in three groups.
  Keyword counts were made and are not recorded here: they were too loose to carry a conclusion.

## The name

`sandbox-assistant` had no match.
`agent-sandbox` exists three times, and `sbx` twice.

## The strongest skills

| Skill | What it does well |
| --- | --- |
| `docker-sandboxes-lifecycle`, `docker-sandboxes-network-credentials` (`docker/skills`) | Docker's own. Accurate, tied to sbx 0.56.0 and a source commit, with runbooks. They say what each destructive step loses |
| `sbx` (`shelajev/sbx-skill`) | Discipline for a tool that changes: run `sbx version` and the help of the one command, never take a flag from newer documentation |
| `sota-sandboxing` (`martinholovsky/sota-skills`) | The deepest: a threat model, false passes of probes, limits, measured and dated claims. An audit rulebook of 135 KB for servers, not an operator's procedure |
| `bubblewrap-isolation` (`richardslater/skills`) | One command in a jail where only the project is writable; every widening needs the operator's yes |
| `sandbox-unblock` (`florianbruniaux/claude-code-ultimate-guide`) | Diagnosing a blocked command in Claude Code by measuring: first prove that the command ran sandboxed |
| `devcontainer-security` (`daaain/skills`) | A threat model, accepted risks, and tests that inject fake values |
| `agent-host-isolation` (`53able`) | "Verified" holds for the tested host, runtime and version only; seven classes of adversarial tests. macOS only |
| `sandbox-ops` (`0xdarkmatter/claude-mods`) | A script that checks its own facts against the providers' documentation |

## Insights

| Insight | Source | For `sandbox-assistant` |
| --- | --- | --- |
| A failed request does not prove isolation: a timeout, a DNS error or a 403 can have another cause. Confirm in the log of what enforces the rule | `sbx` (shelajev), `create-kit-v3` | Take |
| A probe needs an arm that must pass, and a denial check passes falsely with a host that does not exist or an address that is dead | `sota-sandboxing` | Take |
| A credential behind a proxy is still usable from inside: limit what it may do | `docker-sandboxes-network-credentials` | Take |
| Some parts run on the host: environment files and their hooks, commands that fetch a secret, local MCP servers, a browser that opens. Keep them out of writable mounts | `sbx` (shelajev), `sbxenv` | Take |
| The sandboxed side must not write what the host later runs or trusts: git hooks, `.git/config`, editor tasks, agent settings, the sandbox's own config | `bubblewrap-isolation`, `sota-sandboxing`, `devcontainer-setup` | Take, as a rule of its own |
| What a sandbox writes is untrusted until reviewed: prefer a clone, fetch before removing | `docker-sandboxes-lifecycle`, `sbx` (shelajev) | Take |
| Read-only does not mean hidden; some settings apply only at creation | `docker-sandboxes-lifecycle` | Take |
| A failure inside the sandbox is evidence of a missing grant, not a permission to widen | `bubblewrap-isolation` | Take |
| An exclusion matches the text of the command and gives that command full access | `sandbox-unblock` | Take |
| Sort the kind of failure before you escalate, and widen the exact command only | `codex-sandbox-git` | Take |
| A build or an install is execution, and has the network by default | `sota-sandboxing` | Take |
| Environment variables and sockets are ways out; test them by injecting fake values | `devcontainer-security` | Take |
| An agent with private data, untrusted input and a way out can be exploited | `sota-sandboxing` | Take, as the threat model in one sentence |
| Check moving facts against the documentation on a schedule | `sandbox-ops` | Adapted: probes in CI and a scheduled run, as `upstream-release-assistant` teaches |

## Flaws seen

Each is a reason for one clear line in the new skill, with the version it was tested on, not for naming a skill there.

- A command that does not exist: `codex --full-auto --sandbox true --network disabled`.
- The repository's `.git` mounted writable into a container that is meant to confine: a hook written there runs on the host.
- A host git config and a token in a lasting volume, in a template for a "secure" container.
- A block list of substrings presented as command validation, and a DNS setting presented as an allow list of hosts.
- Secrets copied into a remote machine with open network, and called isolated.
- A wildcard that covers one label used for a host it does not cover.
- A secret given as an argument on the command line.
- Docker's own skills disagree with each other on several details of sbx, between versions 0.50 and 0.56.
- Four of the saved skills mainly advertise a paid service.

## What no saved skill covers

- **Choosing between mechanisms on a developer's machine:** the agent's own sandbox, bubblewrap or Seatbelt, a container, a microVM.
  Only a server-side rulebook compares them.
- **The agent CLIs' own sandboxes side by side:** what each confines, and where read-only is not enforced.
- **Whether an agent's file-editing tools are confined** by a rule that confines its shell.
- **When permission prompts may be turned off.**
- **Data leaving through an allowed host.**
- **Probing from inside:** the host's loopback, the local network, the metadata address, IPv6, the container runtime's socket, `sudo`.
- **WSL and Windows.**
- **Nested sandboxes.**
- **Running an untrusted downloaded program**, from the download to the result.
- **Auditing a finished run.**

## Conclusions

- **Do not teach sbx commands.**
  Docker's two skills do it well and name their version; point to them, and to `sbx version` and the help.
- **Write the part across the tools:** the choice of a mechanism, the rules that hold for all of them, probes that cannot pass falsely, the limits, and when to turn prompts off.
- **Add what practice showed and nobody wrote down:** read-only that an agent does not enforce, state that is fixed at creation, names from a hash of the path, a refresh command outside writable mounts.
