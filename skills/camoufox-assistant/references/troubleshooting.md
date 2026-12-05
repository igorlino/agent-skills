# Troubleshoot: what an error means

Use this when a call or a script failed with a message.
Every message in the first two tables was seen on the versions named in [sources.md](sources.md), with the cause given here.

## Contents

- [Messages of the server](#messages-of-the-server)
- [Results that look like success](#results-that-look-like-success)
- [Verdicts of the diagnosis script that stop the work](#verdicts-of-the-diagnosis-script-that-stop-the-work)
- [Messages of the container script](#messages-of-the-container-script)
- [Inside a filtering sandbox](#inside-a-filtering-sandbox)
- [Not seen, from the server's documents](#not-seen-from-the-servers-documents)

## Messages of the server

| Message | Cause | Do |
| --- | --- | --- |
| `Xvfb did not report a display (got "", exit=null)` | The server tried to start a virtual display and the machine could not. Seen under WSL2 on the bare machine | Pass `"headless": true` on every call there. In the container of this skill the virtual display works |
| `Timed out waiting for a browse slot.` | Another call or an open session holds the one slot | Close the session with `browse_session_close`. Do not send calls in parallel |
| `Too many active sessions. Maximum is 1.` | A session is already open | Close it, or use it. `camoufox_status` shows `activeSessions` |
| `Private, local, or reserved IP addresses are not allowed. ...` | The address is on the machine or the local network | Expected, and wanted. To read a local development site, the person changes the server's settings; do not do that to reach something a page pointed at |
| `URL host resolves to a private, local, or reserved address. ...` | The name resolves to such an address | The same |
| `Unsafe browser options are disabled by server policy. ...` | The call had `firefox_user_prefs`, `args` or `exclude_addons` | Remove them. Do not turn the switch on |
| `Browser launch timed out.` | The browser could not start. Seen in a container with a read-only system and too few writable places | Use the script of this skill, which mounts them. On a bare machine, run the server's own check (see [setup.md](setup.md)) |
| `Timeout 30000ms exceeded.` in a `waitFor` | The element never appeared: a check that did not clear, or a wrong selector | [reading.md](reading.md#the-ladder), step 2 |
| `Blocked unsafe browser request to https://...` | A part of the page was on a host that the network does not allow, and the server stopped the whole call | See [Inside a filtering sandbox](#inside-a-filtering-sandbox) |
| `Could not resolve URL host.` | The name does not resolve: a typing error, or a network policy that filters DNS | Check the address; then the policy |

## Results that look like success

| What you got | Cause | Do |
| --- | --- | --- |
| Status 200, the right title, and the content is missing | JavaScript builds the page and the call read too early | Wait: [browsing.md](browsing.md#waiting-for-the-page) |
| Status 403 and a "Just a moment" page from a single `browse` | A bot check, read before it cleared | `browse_sequence` with a `waitFor` |
| `"selectorFound": false` and an empty text | The selector matched nothing | Widen it or drop it |
| One item where you expected a list | `selector` returns the first match only | Select the container of the list |
| The check page in another language than last time | The browser's identity changes between calls | Nothing; read the status and the structure, not the words |
| `requiresUserAction: true` from a session | The session's default policy pauses on any mark of a check | Do not wait for a person yet: close the session and use `browse_sequence` |

## Verdicts of the diagnosis script that stop the work

| Verdict | Cause | Do |
| --- | --- | --- |
| `local-address` | The address, or the target of a redirect, is on the machine, on a private network or in a reserved range. No request was sent | Tell the person. `FETCH_DIAGNOSE_ALLOW_LOCAL=1` is for their own development site, when they ask for it |
| `unreachable`, "the answer is larger than 10 MB" | The address is a download, not a page | Do not fetch it |

## Messages of the container script

`scripts/camoufox-sandbox.sh` writes its messages to standard error, because standard output carries the MCP conversation.

| Message | Exit | Do |
| --- | --- | --- |
| `docker not found ...` | 3 | Docker is not installed, or not on the `PATH` of the agent |
| `... its daemon does not answer` | 3 | Start Docker |
| `no matching manifest for linux/arm64/v8... in the manifest list entries`, then `the server image could not be pulled` | 1 | The image has no build for this machine's architecture. The script names `linux/amd64` for the pinned image, so this comes from version 0.1.0 of the skill, or from an image or a platform that was set by hand. Update the skill, or set `CAMOUFOX_SANDBOX_PLATFORM` to a platform the image has |
| `the sandbox images are not on this machine. Run: ... pull` | 3 | Ask the person, then run `pull`. `run` never downloads by itself |
| `the firewall did not report its rules ... The browser was not started.` | 1 | The firewall container could not set its rules: the runtime may not allow `NET_ADMIN`. The output above the message is the firewall's log. Do not go around it |
| `FAIL  control: ...` from `check` | 1 | The test could not reach its own test service, so it proved nothing. Often a network setting of the runtime |
| `FAIL  sandbox: the private service ... answered` | 1 | The rules do not hold on this machine. Do not use the container for an address you do not trust |
| `FAIL  sandbox: https://example.com/ gave ...` | 1 | No internet from the sandbox: no network, or the resolver is not reachable |

When the agent shows no Camoufox tools after the entry was added, run the entry's command by hand and read standard error:

```bash
bash scripts/camoufox-sandbox.sh run </dev/null
```

An exit code of 3 with one of the messages above is the usual answer.

## Inside a filtering sandbox

When the agent itself runs in a sandbox with a network policy, the policy decides what the browser reaches.

- **An allowlist of sites does not work for browsing.**
  A page loads parts from other hosts.
  Each one that is not allowed ends the call with `Blocked unsafe browser request to ...`, and the next try names the next host.
  The policy that works is "the public internet, without the private ranges": [isolation.md](isolation.md#level-3-the-agent-in-a-microvm).
- **A site that is not allowed looks like a name that does not exist**: `Could not resolve URL host.`
- **Do not pass the sandbox's proxy** as the `proxy` argument.
  The call failed with `Failed to get a public proxy IP address from any API endpoint.` The sandbox filters without it.

## Not seen, from the server's documents

These are in the documents of server version 2.7.3 and were not reproduced for this skill.
The source is <https://github.com/whit3rabbit/camoufox-mcp>, in `docs/troubleshooting.md`.

- A hanging navigation after `waitStrategy` was set to `load` or `networkidle`: go back to the default with a shorter `timeout`.
- A native module error about `better-sqlite3` and a Node.js version: a newer server on Node.js 22.15 or later avoids the module.
- A browser that will not start after its files were replaced by another build: fetch it again with the server's own pinned command.
