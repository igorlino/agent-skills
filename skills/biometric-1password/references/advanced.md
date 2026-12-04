# Advanced: service accounts, writing, caching, rotation, moving a secret

Open this for a service account, for starting the whole agent under `op run`, for storing a new secret, for a cache outside 1Password, for a rotation, or for sending a resolved secret to another machine.

## Contents

- [A service account that cannot fall back to a person](#a-service-account-that-cannot-fall-back-to-a-person)
- [Starting the whole agent under `op run`](#starting-the-whole-agent-under-op-run)
- [Storing a new secret](#storing-a-new-secret)
- [Cleaning up rendered secrets](#cleaning-up-rendered-secrets)
- [An OS-keychain cache for one narrow secret](#an-os-keychain-cache-for-one-narrow-secret)
- [Rotation: every copy goes stale in silence](#rotation-every-copy-goes-stale-in-silence)
- [Never pipe a secret into a shell that reads its script from stdin](#never-pipe-a-secret-into-a-shell-that-reads-its-script-from-stdin)

## A service account that cannot fall back to a person

A service account is the answer when nobody can approve a prompt.
1Password's docs cover creating one: <https://www.1password.dev/service-accounts/get-started/>.
It cannot read a built-in Personal, Private or Employee vault, or the default Shared vault: give it a vault of its own.

The trap is the fallback.
Reproduced on `op` 2.42.0 on a machine with the app integration on:

| `OP_SERVICE_ACCOUNT_TOKEN` | Result |
| --- | --- |
| A valid token | The service account, limited to its vaults |
| Set but not a token | Fails: `failed to DecodeSACredentials` |
| **Empty, or not set** | **The read succeeds as the signed-in person, with every vault that person can open** |

So a script meant for the service account runs with a person's full access when the variable did not arrive: a typo in the name, a secret that was not injected, a variable that did not cross into WSL.
It works, which is why nobody notices.

Close the fallback in every script that must use the service account:

```bash
: "${OP_SERVICE_ACCOUNT_TOKEN:?the service account token is not set}"
export OP_BIOMETRIC_UNLOCK_ENABLED=false   # the desktop app is not an option here
```

With the integration off and no token, `op` fails with `No accounts configured for use with 1Password CLI`, which is the failure you want.

## Starting the whole agent under `op run`

Some setups start the agent itself under `op run`, so that one approval covers the session:

```bash
op run --env-file=.op.env -- <agent command>
```

It removes the prompts, and it changes what the secret is exposed to.

| | Read where it is needed | The agent under `op run` |
| --- | --- | --- |
| Prompts | One for each cold session | One |
| Who holds the secret | The one subprocess that needs it | The agent, every tool call and every program it starts, for the whole session |
| What can print it | That subprocess | Any command: `env`, a debug dump, a crash report, a test log |
| Masking | Covers that subprocess's output | Covers only what `op run` itself relays, and only the exact value |

Use it for a credential that is low in value and needed all the time, such as a read-only registry token, and say so to the operator.
Do not use it for a deploy key, a production database password or a signing key: resolve those in the one step that uses them.

## Storing a new secret

This skill is about reading.
When a flow must store a secret, two things go wrong in an agent shell.

1. **The assignment form puts the value in the command line**: `op item create … 'password=…'`.
   That breaks the rule in `SKILL.md`, and the value also lands in the transcript, because you typed it.
2. **Standard input is not a terminal, so `op` reads it as an item template.**
   Reproduced on `op` 2.42.0: `op item create` with assignments failed with `invalid JSON in piped input`, and `op item edit` waited for input until the timeout.

So:

- **A secret the operator already has**: hand it off.
  Give the operator the command to run in their own terminal, or ask them to add the item in the app, and continue with the `op://` reference.

- **A secret a program generates** (a new key, a token from an API): pipe a JSON template into `op`, built by a tool that takes the value from a pipe, never from the command line.
  Check first that no item of that title exists, so you do not create a second one.

  ```bash
  set -o pipefail
  generate-token \
    | jq -Rse 'sub("\n$"; "") | select(length > 0)
        | {title: "CI Token", category: "API_CREDENTIAL",
           fields: [{id: "credential", type: "CONCEALED", label: "credential", value: .}]}' \
    | op item create --vault "<vault>" --account "$OP_ACCOUNT" --format json \
    | jq -r '"op://\(.vault.id)/\(.id)/credential", "op://\(.vault.name)/\(.title)/credential"'
  ```

  What each part is for:

  - `sub("\n$"; "")` drops the newline that most programs print after the value; without it the newline is stored as part of the secret.
  - `select(length > 0)` with `-e` makes `jq` fail on an empty value, and `pipefail` then stops the pipeline when the generator or `jq` failed.
    Without them a failed generator stores an empty secret.
  - The last filter matters most: the JSON that `op item create` prints contains the value, so reduce it to the references before anything can print it.
    The first reference uses IDs and survives a rename; the second is readable.
    Give the operator both.

  Then read the secret back once and compare lengths, not values:

  ```bash
  op read --no-newline --account "$OP_ACCOUNT" 'op://<vault id>/<item id>/credential' | wc -c
  ```

  If `op item create` exited 0 and the read fails, stop: do not create the item again, which would leave two items and perhaps two live tokens.
  Ask the operator to look in the app.

- **Let 1Password generate it** when the consumer accepts any strong value: `op item create --generate-password` needs no value from you.
  It still needs the template on standard input, or a terminal.

To change one field, read the item as JSON, change the field with `jq`, and pipe the result into `op item edit <item>`.

## Cleaning up rendered secrets

`op inject` and `op read --out-file` write real secrets to disk.
Put the output path in `.gitignore`, keep it `0600`, and delete it when the work is done: a rendered config left in a working tree is the file a later `git add -A` commits.

```bash
shred -u config.yaml 2>/dev/null || rm -P config.yaml   # shred is GNU; macOS has rm -P
```

Environment variables, as `op run` sets them, can be read by other processes of the same user.
That is far less exposure than a file or a transcript, and it is not zero on a shared machine.

## An OS-keychain cache for one narrow secret

For a secret that every build reads, a 1Password prompt each time is more than the secret needs.
A middle way is to copy it once into the OS keychain and read it from there, so no `op` call runs.

Keep a small registry that maps a short name to a keychain entry and its `op://` reference, with three operations: seed (read from 1Password, write to the keychain), get, and test (present and readable, printing nothing).
The reference in the registry is what makes seeding again after a rotation one command.

Be honest about what it protects.
A prompt on each use blocks unattended access.
It does not bind the secret to hardware: at rest it has about the protection of any other login-keychain item.
Keep it to a narrow credential that does little harm, never a service-account token.
It is also a copy, so it goes stale on rotation.

## Rotation: every copy goes stale in silence

1Password is the source.
Anything copied out of it does not follow a rotation, and nothing reports it: the copy serves the old value until the upstream service rejects it, usually as a `401` far from the cause.

List the copies before you make one:

- an OS-keychain entry (seed it again after every rotation);
- a file from `op inject` or `op read --out-file`;
- an env file, or a variable exported in a long session;
- a secret pushed into another secret store.

Two rules.
Prefer a mechanism with no copy: `op run` reads on every run, so a rotation needs nothing.
When a copy is unavoidable, write down where it is, so the rotation runbook can list it.

If a read still returns the old value after a rotation, rule out the CLI's own cache with `--cache=false` before you suspect the store.
`op --help` says where caching is on by default.

## Never pipe a secret into a shell that reads its script from stdin

`bash -s`, a bare `sh`, and `ssh host bash` read their commands from standard input.
A secret piped into one is run as a command, and the shell prints it in the error.
Reproduced with bash:

```console
$ printf 'SECRETVALUE' | bash -s
bash: line 1: SECRETVALUE: command not found
```

Standard input feeds one consumer.
When a remote script needs a secret, send the data and the script separately:

```bash
# 1. the data, to a file only the user can read
printf '%s' "$SECRET" | ssh host 'umask 077 && cat > /tmp/payload'

# 2. the script, which reads that file and removes it
ssh host 'bash -s' <<'REMOTE'
  SECRET=$(cat /tmp/payload)
  # ... work ...
  rm -f /tmp/payload
REMOTE
```
