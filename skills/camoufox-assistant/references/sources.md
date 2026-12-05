# Sources: what was checked, on which version, and what was not

Use this when you need the source of a claim in this skill, the versions it holds for, or the list of what was not checked.
When a tool's own document and this file disagree, the document is right and this file is stale.

## Contents

- [Versions and machine](#versions-and-machine)
- [Documents](#documents)
- [Reproduced: the server on the bare machine](#reproduced-the-server-on-the-bare-machine)
- [Reproduced: plain requests](#reproduced-plain-requests)
- [Reproduced: containers and egress](#reproduced-containers-and-egress)
- [Reproduced: Dev Container and microVM](#reproduced-dev-container-and-microvm)
- [The bot-check tally](#the-bot-check-tally)
- [Read, not reproduced](#read-not-reproduced)
- [Not checked](#not-checked)
- [Credit](#credit)

## Versions and machine

Checked on 2026-12-05.

| Thing | Version |
| --- | --- |
| Camoufox MCP server | `camoufox-mcp-server` 2.7.3 |
| Browser | Camoufox 152.0.4-beta.28, started through `camoufox-js` |
| Server image | `followthewhit3rabbit/camoufox-mcp:2.7.3`, digest `sha256:45b9174530074eb70d4d5194604fbf4a4eb9d1176909496006d050fb2bcb7bdc`, 946 MB |
| Firewall base | `alpine:3.20`, digest `sha256:d9e853e87e55526f6b2917df91a2115c36dd7c696a35be12163d44e6e2a4b6bc` |
| Container runtime | Docker Desktop 29.9.3 |
| MicroVM sandbox | Docker Sandboxes, `sbx` 0.55.0 |
| Machine | Linux under WSL2, x86-64 |
| `curl` | 8.23.0 |

The pages used are practice pages that their owner publishes for this purpose, at `scrapingcourse.com`: a bot-check page, a page built by JavaScript, a shop page and a login page.
No other site was browsed.

## Documents

| Subject | Document |
| --- | --- |
| The server: tools, settings, policy, troubleshooting | <https://github.com/whit3rabbit/camoufox-mcp>, `README.md` and `docs/` |
| The server's network policy and its limits | `docs/server-policy.md` and `docs/privacy-security.md` in that repository |
| Camoufox itself | <https://camoufox.com> and <https://github.com/daijro/camoufox> |
| Docker Sandboxes | <https://www.docker.com/products/docker-sandboxes>, and `sbx <command> --help` |
| Dev Containers | <https://containers.dev> |
| The reference Dev Container for Claude Code | <https://github.com/anthropics/claude-code/tree/main/.devcontainer> |

For the arguments of a tool, read the schema in your own tool list.
It belongs to the server version that runs, which this file may not match.

## Reproduced: the server on the bare machine

| Claim | What happened |
| --- | --- |
| `camoufox_status` starts no page and reports the limits | `maxConcurrency` 1, `maxQueue` 8, `maxSessions` 1, `sessionTtlMs` 600000, `unsafeOptionsAllowed` false, `evaluateAllowed` false, `headlessMode` "virtual", `sandboxMode` "unknown" |
| The virtual display fails under WSL2 | A call without `headless` failed: `Xvfb did not report a display (got "", exit=null)` |
| `"headless": true` works there | `example.com`, status 200 |
| An open session blocks a single call | `Timed out waiting for a browse slot.` |
| A second session is refused | `Too many active sessions. Maximum is 1.` |
| Private addresses are refused | `127.0.0.1`: `Private, local, or reserved IP addresses are not allowed. ...` |
| Unsafe options are refused by default | `firefox_user_prefs`: `Unsafe browser options are disabled by server policy. ...` |
| The default wait reads a JavaScript page too early | `browse_find` for a price: no match. With `"waitStrategy": "load"` and with `"networkidle"`: "$52", "$70" |
| A `waitFor` on a content selector fixes it | `waitFor "#product-grid > div"`: ok after 121 ms, text "Chaz Kangeroo Hoodie $52" |
| A wait for an element that holds text | `[data-testid=product-name]:not(:empty)` and `#product-grid :text-matches("\\$\\d")`: ok after about 0.2 s, with the whole list in the text when the container was selected |
| The page's data is one plain request away | The page's script names `/ajax/products/json`; a plain request to it returned 12 products as JSON. Found by a test agent that had only this skill |
| `selector` returns the first match only | The same selector returned one product of many |
| A selector with no match is not an error | `"selectorFound": false`, empty text, status 200 |
| A single `browse` returns a check page as it is | Status 403, title "Just a moment...", and none of the challenge fields |
| A session reports a need for a person that does not exist | `captchaDetected: true`, `requiresUserAction: true`; two calls of `browse_session_resume` still showed the check, with a new check each time |
| The same check clears when the call waits for the page | `browse_sequence` with `waitFor "main h2"`: `initialStatus` 403, `status` 200, three of three, 12.6 to 14.1 seconds |
| The top `status` of a `browse_sequence` answer after a passed check | 200 in the runs above; 403 in a later run with `selector: "main"`, where `snapshot.status` was 200 and the text was the real page |
| What the check page holds | An `h1` with the site's name and an `h2`, inside a `div` with the role `main`; a footer with two links. `main h1:not(:empty)` did not match it |
| The identity changes between calls | The session's `selectedOS` was `linux`, then `macos`; the check page came back in German, then in Danish |
| `browse_links`, `browse_outline`, `browse_forms` | Each returned its items with a selector; `browse_forms` returned the labels, types and names of a login form and its submit control |

The session finding is one run.
It was not separated whether the pause policy, the resume call or chance kept the check open.

## Reproduced: plain requests

| Claim | What happened |
| --- | --- |
| A bot check answers a plain request | Status 403, header `cf-mitigated: challenge`, title "Just a moment...", about 5 KB, `challenge-platform` in the body |
| A page built by JavaScript answers 200 without its content | Status 200, 29 KB, the real title, "Enable JavaScript" in the body, no product |
| `fetch-diagnose.sh` on those pages | `challenge`; `js-shell` with `text-found: no` and `data-hints: /ajax/products/json`; `js-shell` also for the general word "product"; and `ok` with `text-found: yes` on the shop page that needs no JavaScript |
| `fetch-diagnose.sh` on a missing page and on a name that does not resolve | `gone`; `unreachable`, with "the name does not resolve" |
| `fetch-diagnose.sh` on addresses that are not public | `local-address` with no request for `127.0.0.1`, `192.168.1.1`, `172.20.0.5`, `100.64.1.1`, `169.254.169.254`, `203.0.113.50`, `[::1]`, `localhost` and `host.docker.internal`; `172.32.0.5` went through |
| `fetch-diagnose.sh --text` reads a page with no browser | A product page: status 200, verdict `ok`, 2,273 characters of text with the name, the price and the description. A test agent answered "what is on this link" from a plain fetch, with no browser |
| `fetch-diagnose.sh` follows a redirect by hand | `http://github.com/` ended at `https://github.com/` |

The other verdicts of the script (`auth`, `rate-limited`, `legal-block`, `server-error`, `refused`) were tested with stand-in answers only, in `scripts/tests/`.
Of the bot-check marks it looks for, only the Cloudflare ones were seen on a live page.

## Reproduced: containers and egress

| Claim | What happened |
| --- | --- |
| The server speaks MCP from `docker run -i` | `initialize` answered with version 2.7.3; `sandboxMode` "docker" |
| The virtual display works in the container on a WSL2 machine | A call without `headless`: status 200 |
| A read-only system with only `/tmp` writable | `Browser launch timed out.` |
| The places the browser writes | `/tmp`, and under the image's home: `Downloads`, `camoufox`, `.camoufox`, `.cache/fontconfig` (from `docker diff`) |
| Read-only with memory mounts on those places, no capabilities, no new privileges, limits | Works |
| A plain container reaches a service on the host | `http://host.docker.internal:18080/` returned the host's page |
| Behind the firewall container | That address, `169.254.169.254` and `192.168.1.1`: blocked. `example.com`: 200 |
| The server container cannot change the rules | No `iptables` in it, and `CapEff: 0000000000000000` as user 0 |
| `scripts/camoufox-sandbox.sh check` | Four lines of `ok`, "The sandbox holds." |
| The pinned image has one build | Its index lists `linux/amd64` and an attestation, nothing else (`docker buildx imagetools inspect`) |
| `pull` with no platform on an Apple Silicon Mac (Apple M5, macOS 27.2.1, Docker 29.10.1) | `no matching manifest for linux/arm64/v8.5 in the manifest list entries` |
| The same machine, with `--platform linux/amd64` on every command that names the image | `pull` and `check` passed with four lines of `ok`; `initialize` answered; `browse` of `example.com`: 200. No other page was tried there |
| `scripts/camoufox-sandbox.sh run`, driven over MCP | `sandboxMode` "strict-declared", `sandboxDeclared` true, `strictSandboxRequired` true; `example.com` 200; the practice check passed; no container left behind |

## Reproduced: Dev Container and microVM

In both, the server was driven by a script from inside.
No agent ran inside.

| Claim | What happened |
| --- | --- |
| The server runs in a Dev Container image when copied from the pinned image | Base `mcr.microsoft.com/devcontainers/javascript-node:22-bookworm`; started as the image's user with `xvfb-run`; `example.com` 200 |
| Inside it: no host home, no Docker client or socket, no capabilities | Seen |
| Its default network reaches the host | The host's page was returned |
| Joined to the firewall container | Host blocked, `example.com` 200, two of two |
| The reference Dev Container for Claude Code | Read, not run: an allowlist with a default of dropping packets, and a rule that accepts the host's network |
| A microVM sandbox has a kernel and a Docker daemon of its own | Guest kernel differs from the host's; Docker 29.10.1 inside; the pinned image ran there |
| Its `balanced` policy | `example.com` and the host: 403. Package registries: 200 |
| An allow rule for one sandbox | The allowed sites answered; another site did not. The certificate seen was the site's own |
| A host that is not allowed, from the browser | `Could not resolve URL host.` |
| An allowlist on a real page | `Blocked unsafe browser request to https://stackpath.bootstrapcdn.com/...`; after that host and one more were allowed, a third was named |
| The sandbox's proxy as the `proxy` argument | `Failed to get a public proxy IP address from any API endpoint.` |
| Allow `**` | Another site: 200. The host by name and by address: 200 |
| Allow `**` and deny the private ranges | The other site: 200. The host by name and by address: 403 |

## The bot-check tally

The same practice page, the same call, `waitFor "main h2"`:

| Where | Passed | Time of the wait |
| --- | --- | --- |
| Bare machine, headless | 3 of 3 | 12.6 to 14.1 s |
| Container of this skill | 3 of 3 | 14.9 to 17.4 s |
| Dev Container stand-in | 1 of 3 for certain | 16.0 s. One ended with a timeout. One answer had 403 as its top `status` and its text was not kept, so it is not known whether it passed |
| MicroVM sandbox, container inside | 2 of 2 | 26.8 and 28.3 s |

A fresh agent with only this skill passed it once more on the bare machine (13.6 s).
Twelve tries on one page of one provider.
It says that the result depends on where the browser runs, and nothing about any other site.

## Read, not reproduced

| Claim | Read in |
| --- | --- |
| The bare-machine commands `camoufox-mcp-fetch` and `camoufox-mcp-doctor`, and Node.js 22 or newer | The server's `README.md` and `docs/configuration.md` |
| The server's filter is best effort; worker WebSockets and later redirect hops get past it | `docs/privacy-security.md`, `docs/server-policy.md` |
| The ranges to reject | `docs/privacy-security.md`; the firewall of this skill uses that list, with the IPv6 ranges replaced by rejecting all IPv6 |
| `networkidle` can hang on a page with a live connection | `docs/troubleshooting.md` |
| A ready-made plugin turns the unsafe options on; the `privacy` and `fast` profiles are easier to detect | The skill that ships in the server's repository |
| A value of the browser's identity set by hand makes it stand out | A public skill for the Camoufox library, which cites the Camoufox documents |
| A page can hold a check widget and still show its content | An earlier private version of this skill; not seen again |

## Not checked

- macOS on the bare machine, and in the container beyond the one page above; Windows as the machine; Docker Engine without Docker Desktop; Podman.
- An agent running inside the Dev Container or the microVM.
- A Dev Container joined to the firewall through a compose file.
- `browse_screenshot`, `browse_snapshot`, `browse_console`, `browse_network_summary`, and the actions `click`, `scroll`, `fill`, `type`, `press`, `select`, `hover`.
- A visible browser with a person acting in it.
- Any bot-check provider other than the one on the practice page, and any site that is not a practice page.
- A newer server or browser than the versions above.
- IPv6 from the container: it is rejected as a whole, so a site reachable only by IPv6 fails.

## Credit

The tool names and their arguments are those of `camoufox-mcp-server`, by its authors, under the MIT licence: <https://github.com/whit3rabbit/camoufox-mcp>.
That repository ships a skill of its own for the server's tools.
This skill was written from runs of the server, and from its documents where the tables above say so.
