# A command is blocked

Use this when something fails inside a sandbox and the wish is to "just turn it off".
A failure is evidence of a missing grant.
It is never a permission to widen: the person decides, for the smallest thing that works.

## Contents

- [First: did it run sandboxed?](#first-did-it-run-sandboxed)
- [Sort the failure](#sort-the-failure)
- [Widen as little as possible](#widen-as-little-as-possible)
- [What never to do](#what-never-to-do)
- [Tell the person](#tell-the-person)

## First: did it run sandboxed?

Many "sandbox problems" are ordinary errors, and some "it works" results ran outside the sandbox.

- Run the failing command alone, not in a chain, and read its real exit code and message.
- A command the person types at the agent's own prompt can run outside the sandbox.
- A setup that could not start its sandbox may have refused to run, or may have run without one: read which.
  GitHub Copilot CLI 1.0.129 refused, which is the safe answer.

## Sort the failure

| It looks like | Kind | Usual grant |
| --- | --- | --- |
| "Read-only file system", "Operation not permitted" on a path | A write outside the writable places | That path, when the task needs it; often the tool wants a cache or a lock file that can live in the work directory instead |
| A lock or config file under `.git` cannot be written | The sandbox protects what git later runs | None from inside: let the person run that git command |
| "Could not resolve host", a timeout, a 403 from a proxy | Network | That one host |
| A socket cannot be reached | A local service: container runtime, agent, display | Usually none: this is the way out the sandbox exists to close |
| "command not found" | The tool is not in the sandbox | Install it in the image, not on the host |
| The sandbox itself cannot start | A missing requirement, such as user namespaces or a helper program | The person installs it; do not fall back to running unsandboxed |

## Widen as little as possible

- **One host, written exactly**, not a domain with a wildcard, and not "all".
- **One path**, the deepest directory that works.
- **One command**, with its arguments, not the program for every use, and never an interpreter such as `bash`, `python` or `node`: that is every command.
- For a single run where the tool allows it, not saved for every session.
- An exclusion from the sandbox gives that command everything the person has.
  It matches the text of the command line, so check that a longer line does not match it too.

## What never to do

- Turn the sandbox off because a step is slow or repeats.
- Mount the home directory, the socket of the container runtime, or the agent's own settings to make an error go away.
- Put a credential into the sandbox because the proxy cannot handle its kind of request, without saying that the credential is now inside.
- Change the sandbox's own configuration from inside it.
- Retry a refused host through another route.

## Tell the person

One short message: what failed, with the exact line; which kind it is; the smallest grant that would fix it, what it opens, and how to take it back.
Then wait.
