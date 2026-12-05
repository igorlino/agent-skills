# Set up: find the server, choose a mode, install with consent

Use this when the Camoufox tools are missing, when `camoufox_status` shows a problem, or when you must choose between the container and the bare machine.

## Contents

- [What is there already](#what-is-there-already)
- [Two modes](#two-modes)
- [Container mode](#container-mode)
- [Bare-machine mode](#bare-machine-mode)
- [Register the server with the agent](#register-the-server-with-the-agent)
- [Verify](#verify)
- [Updating](#updating)

## What is there already

1. Look at your tool list for the server's tools: `camoufox_status`, `browse`, `browse_find`, `browse_sequence`.
   The agent may show them with a prefix.

2. If they are there, call `camoufox_status`.
   It starts no page and costs nothing.

   | Field | Read it as |
   | --- | --- |
   | `version` | The server version. This skill was checked on 2.7.3 |
   | `browserAvailable` | The browser file was found. It does not prove that a launch works |
   | `headlessMode` | `virtual`: the server starts a virtual display. On some machines that fails; see [troubleshooting.md](troubleshooting.md) |
   | `networkSecurity.sandboxMode` | `strict-declared`: the container of this skill. `docker`: a container with no declared egress rules. `unknown`: the bare machine |
   | `maxConcurrency`, `maxSessions` | 1 and 1 by default: one browse at a time |
   | `unsafeOptionsAllowed`, `evaluateAllowed` | Should both be `false`. If one is `true`, tell the person; this skill does not use them |

3. If the tools are missing, do not install anything yet.
   Tell the person what is missing and offer the two modes below.

A project or a machine may have its own installer for this server: a task-runner recipe, a setup script, a line in the project's instruction file.
Look for it and use it; it is pinned and reviewed by its owner, and this file is the fallback.

## Two modes

| | Container | Bare machine |
| --- | --- | --- |
| The browser can read the person's files | No | Yes |
| The browser can reach services on the machine and the local network | No, and `check` proves it | Blocked by the server's own filter only, which its documents call best effort |
| A bad package or browser build | Stays in the container | Runs as the person |
| Needs | Docker, bash, about 950 MB | Node.js 22 or newer, and a browser download |
| Virtual display | Works | Fails on some machines, for example under WSL |
| Use for | Any address, and always for one you do not trust | A known public site |

Offer the container first.
Say what each mode downloads and where it runs.

## Container mode

Reproduced on Docker Desktop under WSL2, and on an Apple Silicon Mac.
Not checked on a Linux machine with Docker Engine alone, or with Podman.

The pinned server image has one build, for `linux/amd64`, and the script asks for that platform by name.
On a machine of another architecture, such as an Apple Silicon Mac, the runtime runs the image emulated: it works, and it is slower.
For another image, set `CAMOUFOX_SANDBOX_PLATFORM` when the runtime must not choose the platform itself.

1. Ask the person, and say what happens: an image of about 950 MB is downloaded, and a small firewall image is built.

   ```bash
   bash scripts/camoufox-sandbox.sh pull
   ```

2. Prove that the isolation holds on this machine:

   ```bash
   bash scripts/camoufox-sandbox.sh check
   ```

   It must end with "The sandbox holds."
   If a line says `FAIL`, do not use the container for an address you do not trust, and show the person the output.

3. Print the entry for the agent:

   ```bash
   bash scripts/camoufox-sandbox.sh mcp-config
   ```

The script names the server image by its digest, so the same bytes run every time.
What the container is made of, and why, is in [isolation.md](isolation.md).

## Bare-machine mode

Read from the server's own documents, version 2.7.3; the commands were not run for this skill, because the test machine got the server from a pinned installer of its own.

```bash
npx --yes --package camoufox-mcp-server@2.7.3 camoufox-mcp-fetch    # downloads the browser
npx --yes --package camoufox-mcp-server@2.7.3 camoufox-mcp-doctor   # checks the installation
```

The MCP command is then `npx -y camoufox-mcp-server@2.7.3`.

- **Name a version.**
  `@latest` runs whatever was published last, with the person's rights.
  Read the server's release notes before you move to a newer version.
- **Do not set** `CAMOUFOX_MCP_ALLOW_UNSAFE_OPTIONS`, `CAMOUFOX_MCP_ALLOW_EVALUATE` or `CAPTCHA_AUTONOMOUS`.
  A ready-made plugin for this server sets the first one; check the environment of an entry that somebody else wrote.
- These commands run code from a package registry on the person's machine.
  That is the reason to offer the container first.

The server's documents are at <https://github.com/whit3rabbit/camoufox-mcp>.

## Register the server with the agent

Each agent has its own way to add an MCP server: a command, a settings file, a menu.
Use that way; do not edit a settings file you were not asked to edit.
The entry itself is the same everywhere:

```json
{
  "mcpServers": {
    "camoufox": {
      "command": "bash",
      "args": ["<skill directory>/scripts/camoufox-sandbox.sh", "run"]
    }
  }
}
```

`mcp-config` prints it with the real path.
The agent must be restarted, or its servers reloaded, before the tools appear.

Keep one Camoufox server per agent.
Two entries give two sets of tools with the same names, and you cannot tell which one is isolated.

## Verify

After a restart:

1. `camoufox_status`: in container mode `networkSecurity.sandboxMode` is `strict-declared` and `sandboxDeclared` is `true`.

2. One cheap page:

   ```json
   { "url": "https://example.com", "outputMode": "metadata" }
   ```

   Send it to `browse`.
   Expect `"status": 200` and a title.
   The first call after a start takes several seconds longer.

In container mode every start of the server starts a firewall container first, and removes it when the server ends.
`bash scripts/camoufox-sandbox.sh status` shows what runs; `down` removes what a killed agent left behind.

## Updating

The container is pinned to one image.
To move to a newer server:

1. Read its release notes.
2. Set `CAMOUFOX_SANDBOX_IMAGE` to the new image, by digest, in the server entry's environment, or change the pinned line in the script when the skill itself is updated.
3. Run `check` again, and the verification above.

A newer server may change tool names, limits and messages.
This skill's claims hold for the version in its frontmatter.
