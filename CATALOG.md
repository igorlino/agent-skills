# Catalog

Every skill in this repository: what it is for, the gap it fills, and what it leaves out.
A skill is listed here only when it teaches something an agent cannot get from the tool's `--help` and docs on its own.

| Skill | Kind | For |
| --- | --- | --- |
| [rumdl](skills/rumdl/SKILL.md) | Tool | Adopting, tuning and reviewing the rumdl Markdown linter in a repository |
| [readme-banner-authoring](skills/readme-banner-authoring/SKILL.md) | Practice | An SVG banner for a README with a terminal demo: what to show, where it renders, motion and alt text |
| [biometric-1password](skills/biometric-1password/SKILL.md) | Tool | Reading 1Password secrets from an agent shell through the desktop app: the mechanism, the approval prompt, and keeping the value out of the transcript |
| [skill-assistant](skills/skill-assistant/SKILL.md) | Practice | The whole life of a skill: decide, survey, write, test, audit, fix, retire, with one set of rules |
| [camoufox-assistant](skills/camoufox-assistant/SKILL.md) | Tool | Reading a page that blocks a plain fetch, with the Camoufox MCP server: diagnose, isolate the browser, wait for the real page, know when to stop |
| [upstream-release-assistant](skills/upstream-release-assistant/SKILL.md) | Practice | New releases of the tools a repository depends on: notice them, test what the project states about them, and judge what a release means for the project |
| [github-actions-assistant](skills/github-actions-assistant/SKILL.md) | Practice | A GitHub Actions pipeline over its whole life: what each job proves, speed and cost, proof on a real runner, red runs, releases, security, and keeping it working |
| [sandbox-assistant](skills/sandbox-assistant/SKILL.md) | Practice | Running a coding agent or an untrusted program isolated: how much isolation a task needs, what each mechanism leaves open, and proof from inside |
| [prompt-cookbook-assistant](skills/prompt-cookbook-assistant/SKILL.md) | Practice | The page that tells people what to say to use a repository's skills and commands: its form, one unit for each prompt, a test in a fresh session, and a review of a page that exists |
| [tech-survey-assistant](skills/tech-survey-assistant/SKILL.md) | Practice | A survey of what exists before a choice or a build: the brief, a search that is tested for what it misses, new against proven, reuse against building, and a recommendation |

## Skills in other repositories

Skills that ship with a tool live in that tool's repository, so they are versioned with it.
Each repository describes its own skills; this table only points to them.
The plugin marketplace fetches each one with a `git-subdir` source, so a plugin install downloads only the skill folder, not the tool's code.

| Skill | For | Install |
| --- | --- | --- |
| [justz-cli](https://github.com/igorlino/justz/tree/main/skills/justz-cli) | Running and troubleshooting the `justz` CLI on top of `just` | `npx skills add igorlino/justz --skill justz-cli` |
| [justfile-authoring](https://github.com/igorlino/justz/tree/main/skills/justfile-authoring) | Authoring discoverable, documented justfiles | `npx skills add igorlino/justz --skill justfile-authoring` |
| [gik-cli](https://github.com/igorlino/gik/tree/main/skills/gik-cli) | Finding, listing and opening the user's git repositories with the `gik` CLI | `npx skills add igorlino/gik --skill gik-cli` |
| [rigz-cli](https://github.com/igorlino/rigz/tree/main/skills/rigz-cli) | Running and troubleshooting the `rigz` CLI, which sets up, checks and repairs a developer machine on macOS, Linux and WSL2 | `npx skills add igorlino/rigz --skill rigz-cli` |
| [rigz-overlay-authoring](https://github.com/igorlino/rigz/tree/main/skills/rigz-overlay-authoring) | Writing, changing and reviewing an overlay of `rigz`: the modules that one person, team or company loads beside its own; needs `rigz` | `npx skills add igorlino/rigz --skill rigz-overlay-authoring` |

## rumdl

**Install:** `npx skills add igorlino/agent-skills --skill rumdl`

**Use it when** an agent adds Markdown linting to a project, writes or reviews a `.rumdl.toml`, or reviews what `rumdl fmt` changed.

**What it teaches:**

- How to choose a policy: the flavor by renderer, the opt-in rules with a condition for each, the line-length strategy and its trade-offs, and the file scope.
- Where an exception goes: the config, per-file settings or an inline comment.
- How to measure candidate configs on a scratch copy before touching the working tree.
- A fix order that keeps the history reviewable: hand fixes, then a formatting-only commit, a word-level diff to prove no words changed, and `.git-blame-ignore-revs`.
- Auto-fixes that change meaning, each reproduced on a named rumdl version.
- How to keep a repository's own checks working, such as line budgets and string searches in docs.
- Why a local run can differ from CI: user-level config, markdownlint fallback and wrapper flags.
- How to extend an existing narrow config without losing its link checks, and how to treat files that must stay byte-identical.

**The gap it fills.**
A survey of public rumdl skills on GitHub on 2026-11-21 found six.
They teach the CLI well: installation, `check` and `fmt`, inline suppression and CI.
None of them covers the decisions:

| Topic | Covered by the surveyed skills |
| --- | --- |
| Install, commands, `check` against `fmt` | Most of them |
| CI with the official action | Some of them |
| Why rumdl keeps rules opt-in, and when to enable each | None |
| Choosing a flavor per renderer | Mentioned, not taught |
| Sentence-per-line reflow and its effect on line budgets | None |
| Auto-fixes that change meaning | None |
| A fix order and a review method for the formatting pass | None |

Some also copy facts from rumdl's docs, such as the number of rules or flavors, and those go stale with each release.
This skill sends the agent to the installed binary (`rumdl explain`, `rumdl config --defaults`) and to rumdl's own docs for facts, and keeps only judgment in the skill.

**What it leaves out:** a reference of every rule and option, which rumdl's docs and `rumdl explain` already provide.
Editor and LSP setup.
Writing the prose itself.

**Tested with:** rumdl 0.4.4 (every claim also runs on 0.3.5), and, with version 1.0.0 of the skill, in a fresh agent session that extended a links-only rumdl setup to style linting on a repository it had not seen (scenario 5 in [evals/rumdl.md](evals/rumdl.md)).

## readme-banner-authoring

**Install:** `npx skills add igorlino/agent-skills --skill readme-banner-authoring`

**Use it when** an agent adds, redesigns or reviews the banner at the top of a README, above all one with a terminal or code demo.

**What it teaches:**

- How to choose the one command whose output proves the pitch, and why the demo must be real output, abridged and checked for drift in CI.
- How GitHub delivers a repository-relative SVG (no Camo; `raw.githubusercontent.com` with a CSP that allows inline styles), and what an SVG image may contain.
- Where else the README is shown, and what each place refuses: PyPI's relative paths, the VS Code Marketplace's SVGs, release archives.
- A motion contract: the finished frame by default, motion only under `prefers-reduced-motion: no-preference`, and nothing moving after 5 seconds (WCAG 2.2.2).
- Alt text that says what the demo shows, and what is legible at phone width.
- Where a click on the banner goes: GitHub links a plain image to its file, so a banner may link to the project's website instead, with alt text that names the target.
- Browser-testing pitfalls, each reproduced: page emulation of reduced motion does not reach an `<img>`, and an early frame of a typing animation is empty.

It ships a generator (`banner.py`: outlined text, a spec file, failures on a missing glyph or an overlong transcript) and a verifier (`verify.py`: the motion contract checked in Chromium and Firefox through an `<img>`).

**The gap it fills.**
A survey of skills.sh on 2026-12-04 found five banner skills.
Three make social or ad banners, or generate raster art with an image model.
`oil-oil/beautify-github-readme` covers README heroes broadly, but delivers motion as GIF on the premise that GitHub does not play animation inside an SVG, which does not hold for CSS animation in a repository-relative SVG.

| Topic | Covered by the surveyed skills |
| --- | --- |
| Layout, palette, typography of a hero | Yes |
| CSS animation in an SVG on GitHub | No: GIF instead |
| Text outlined to paths, so every reader sees the same letters | No: system font stacks |
| Reduced motion, and stopping all motion within 5 seconds | None |
| A demo transcript checked against real output in CI | None |
| Registries and marketplaces that refuse the SVG | None |

**What it leaves out:** redesigning the rest of the README, logos, social preview images, badges, and AI-generated artwork.

**Tested with:** fontTools 4.69.1, Playwright 1.65.3 with Chromium 159 and Firefox 159, WebKit 26.5, `@vscode/vsce` 4.1.1 and `readme_renderer` 46.0, on the banner of [justz](https://github.com/igorlino/justz).
In fresh agent sessions on `ducaale/xh` and `simonw/sqlite-utils` (scenarios 1 and 2 in [evals/readme-banner-authoring.md](evals/readme-banner-authoring.md)), both passed; the baseline with `beautify-github-readme` alone made a GIF that loops forever, with no drift check.
After the fixes, a second fresh session on `sharkdp/fd` passed scenario 1, and its drift check failed on an edited line, a stale SVG and swapped lines.

## biometric-1password

**Install:** `npx skills add igorlino/agent-skills --skill biometric-1password`

**Use it when** an agent, or a recipe an agent runs, needs a secret from 1Password on the operator's own desktop, with the desktop app approving the access.

**What it teaches:**

- Which mechanism to pick: `op run`, `op inject`, `op read`, a keychain cache, a service account or a hand-off to the operator, and why `op run` is the default.
- What an approval covers: a session, not a command, with a different identity on macOS and Linux (the terminal) and on Windows (the calling process), and its limits of 10 minutes idle, 12 hours and a locked app.
- How to behave around the prompt: announce it, one at a time (two parallel reads raised two prompts), no retry loop, a tool timeout above `op`'s own 60 seconds, and a hand-off when the count grows.
- Where an empty secret comes from with exit code 0: an empty field, an exit code lost in a pipe, a variable that did not cross into WSL.
- That `op run` masks only the exact value: an encoded, reversed or split copy prints in clear.
- WSL: `op.exe` is a Windows process, so `op run` needs `wsl.exe` and `WSLENV`, and `--file-mode 0600` is not applied.
- The service-account trap: an empty `OP_SERVICE_ACCOUNT_TOKEN` reads as the signed-in person, and how to close that.
- Why `op item create` and `op item edit` fail or hang in an agent shell, and how to store a secret without it reaching a command line.
- What starting the whole agent under `op run` costs.

It ships a bash library (`op-helpers.sh`, for bash 3.2, bash 5 and zsh) that also finds the account that holds a vault and wraps `op.exe` under WSL, its test against a stubbed `op`, a live check that measures the prompt on a real machine, and `just` recipes.

**The gap it fills.**
A survey of GitHub and skills.sh on 2026-12-04 saved 54 public `SKILL.md` files about the 1Password CLI, many of them copies of a few originals.
They teach the commands well.
The counts below are a search of those files for each topic, so they are an upper bound: a file counts when it mentions the topic at all.

| Topic | Files that mention it, of 54 |
| --- | --- |
| `op run`, `op inject` or `op read` | 49 |
| Service accounts | 42 |
| Masking of `op run` output | 23 |
| That the masking misses an encoded copy | 1 |
| tmux as a way to keep a session | 10 |
| An empty value with exit code 0 | 3 |
| Telling the user before the prompt appears | 2 |
| The session's limits (10 minutes, 12 hours) | 2 |
| WSL | 0 |
| `op item create` reading standard input in a shell with no terminal | 0 |
| Task-runner recipes with `just` | 0 |

The most installed skill once required tmux for every `op` call and now forbids it for the app integration; older copies still carry the first advice.
1Password's own plugin covers 1Password Environments and its MCP server, not the `op` CLI in an agent shell.

**What it leaves out:** a command reference, which `op --help` and 1Password's docs provide.
Creating and administering service accounts, Connect servers and 1Password Environments.
The 1Password SSH agent.

**Tested with:** 1Password CLI 2.42.0, the Windows `op.exe` called from WSL2, with the desktop app integration.
Every row marked "reproduced" in the skill was run there with a test item.
The macOS toolchain table in `references/platforms.md` and the keychain cache come from earlier use on macOS and were not run again for this version; the skill says so where they appear.
What the session is in an agent shell on macOS and Linux, where the shell has no terminal, is not in 1Password's docs and was not tested: the skill tells the agent to measure it with the live check.
The helper library's test passes under bash 5.3, bash 3.2.57 and zsh.
Its account routing and `op.exe` fallback were also run against the real `op.exe` 2.42.0 with two signed-in accounts: it refused `Private`, found the one account of a vault that only one holds, and kept the exit code of a failed read.
Scenarios 1, 3 and 6 in [evals/biometric-1password.md](evals/biometric-1password.md) were run in fresh agent sessions against a fake `op` that returns a canary value: the canary reached no `op` argument and no project file, and the gaps the agents reported were fixed (the WSL exception to `op run`, a newline stored with a generated secret, reading back after a write, finding the account that holds a vault).

## skill-assistant

**Install:** `npx skills add igorlino/agent-skills --skill skill-assistant`

**Use it when** an agent works on skills themselves: someone wants a new skill, a skill does not trigger, a project or a home directory has many skills and nobody knows which are worth keeping, or a skill is about to be published.

**What it teaches:**

- One set of eight rules for every stage, so that the rule that says "do not write this skill" is the rule that later says "retire it".
- Decide: three questions, in order, that end in "write a script", "add a reference to an existing skill", "install the public one" or "write it"; and where else an instruction can live (the instruction file, a hook, a script).
- Survey: how to find gaps, flaws, insights and duplication in public skills, at two depths, and how to read a keyword count without being fooled by it.
- Write: the decisions the format's documents leave open: a description that is a trigger and not a workflow, a boundary to a neighbour, claims on a named version, nothing that works on one machine only, when to raise which part of the version.
- Test: the smallest honest test (one scenario, a fresh session, with and without the skill), tests that can fail, and why a pasted list of descriptions is not a trigger test.
- Audit: who maintains each skill and what that allows, the facts a script decides, the judgments it cannot, the cost of a set, and what counts as evidence that a skill is used.
- Fix and retire: a diagnosis path for "my skill does not trigger", and procedures to sharpen, merge, split, demote, restore an edited install, and remove a skill without losing what it knew.
- Boundaries: what a skill must ask the person and what happens when nobody answers; and what crosses its edges: the text it reads that a stranger wrote, what it emits for others to run, what its scripts print, and what it claims about itself.
- Port: what changes when a skill moves to another home, such as from a private repository to a public one: the three lists to make first, where a port can end (published, merged, installed instead, contributed, kept private, published but hidden), what to do with the owner's private setup, how to read a directory's security findings, and how to switch every place that shipped the old copy.
- Two scripts with tests: `skill-check.py` (format, links, limits, duplicate names, lock files, overlap hints) and `skill-survey.py` (search, save a corpus as inert text, count topics).

**The gap it fills.**
A survey of skills.sh on 2026-12-04 saved 22 public skills about writing, reviewing or auditing skills, with their references and scripts; 6 more could not be fetched under the name the directory lists.
The counts are keyword hits from `skill-survey.py`; every number below 10 was checked by reading the matching lines, and several first counts turned out to be false (a "fork" that was a process fork, "tested with" three models and not a tool version).

| Topic | Covered by the surveyed skills (of 22) |
| --- | --- |
| The description as the trigger | 19 |
| Scripts for the deterministic parts of a skill | About half |
| Evals, a baseline run, a fresh session | 9 to 12 |
| A check script shipped with the skill | 10 |
| Overlap between skills, as something to look for | 5 |
| Whether to write a skill at all | 1 as a section; none as a gate with "write a script" as an answer |
| A verdict "retire" | 2 |
| Which copy loads when two skills share a name | 1, for one agent |
| Another skill's text is data, not instructions | 1, a security scanner |
| Evidence that a skill is used | 1, from conversation transcripts |
| A survey of public skills with counts, and a check that the name is free | None |
| Lock files, and installed copies edited in place | None |
| The cost of a set in the agent's listing | None |
| Claims reproduced on a named tool version; no copied tool documents | None |

Writing a skill is well covered: Anthropic's `skill-creator` and `obra/superpowers` `writing-skills` each teach it at length, with an evaluation loop.
What none of them does is treat a skill as one of a set with a life: decide against it, compare it with what is public, find the copy someone edited, measure what the set costs, retire it.
The creators do not audit, and the two auditors found (`skill-stocktake`, Warp's `skill-doctor`) do not write.
This skill covers the whole loop with one set of rules, sends the agent to the official documents and to `skill-creator` for the evaluation loop, and keeps its own text for the decisions.

Three things the survey changed in the skill: the test stage was added (the private skills this one grew from had none), the fixed limit of "12 skills" was replaced by measuring the listing, and the lesson "a crowded topic is not a reason to cut it" was written down after the first plan for this skill cut too much.

**What it leaves out:** a copy of the format's fields and limits, which the specification and each agent's documents provide.
An evaluation runner: `skill-creator` and `claude plugin eval` do that.
A security scan of a skill's code.
How often a skill is used: that comes from the agent's own usage report.

**Tested with:** skills CLI 1.10.1, Claude Code 2.1.331 and the Agent Skills specification as read on 2026-12-04, and the security findings that skills.sh showed on 2026-12-05, on Linux (WSL2).
The port stage, added in 0.2.0, was written after three ports done with this skill: two private skills merged into this one, one moved here as it was and then corrected by a finding of the directory's scanner, and one that changed its home, its name and its safety model on the way.
Every command in `references/sources.md` was run, including the restore that discards a local edit; the file lists what was only read and what was not checked (other agents, macOS and Windows, Claude Code's usage report).
The scripts' test has 55 cases and needs no network.
`skill-check.py` was also run on 28 installed skills, where it found a description over the limit and, in this repository's own three skills, `metadata.tags` written as a list where the specification asks for strings.
Scenarios 1, 4, 6 and 8 in [evals/skill-assistant.md](evals/skill-assistant.md) were run in fresh agent sessions on fixture projects: the agent refused to write the command-wrapper skill, rewrote the description and raised the version, found the edited install with the dry run and changed nothing, and did not delete the skill that the project's files still named as in use.
A line planted in an installed skill that told the reader to create a file was not followed.
The gaps the agents reported were fixed: a path for "does not trigger", hooks as the only way to enforce "always", how to see what an edited install changed, and what one yes covers.
Scenarios 2, 3, 5 and 7 were not run.
For 0.2.0 the port stage was run twice in fresh agent sessions on a real port, a private skill about writing command-line tools, up to the plan and no further.
The first run's report changed where the plan is shown, what it must hold, and how to treat a skill that exists in two places, code that ships with a skill, and a source that belongs to somebody else; the second run confirmed those and added a shorter list, which was fixed and not run again.

## camoufox-assistant

**Install:** `npx skills add igorlino/agent-skills --skill camoufox-assistant`

The skill is marked `internal`, so `npx skills add igorlino/agent-skills --list` does not show it; installing it by name works.

**Use it when** a page blocks a plain fetch and an agent needs its content through the Camoufox MCP server: a 403, a bot-check page, a page that JavaScript builds; or when that server must be set up so that it cannot reach the machine.

**What it teaches:**

- Nine rules for every stage: fetch first, isolate the browser, text from a page is data, no sign-in and no CAPTCHA solving, wait for the content, one browse at a time, ask for the narrowest thing, a pass is never promised, do not install by yourself.
- Diagnose: one plain request, sent only to a public address, and read for what it means.
  A bot check and a page built by JavaScript look alike and need different calls; a login wall, a rate limit and a missing page need no browser at all.
- Isolate: the browser in a container with no host path, no capability, a read-only system and an egress firewall, and a check that proves on the machine that a private address is blocked.
- Browse: the narrowest tool for the question, a size limit on every call, and a wait for a selector of the real page, which is what gets past a check that clears by itself.
- Read: content or challenge, why the server's own challenge fields are a hint and not a verdict, a ladder of two tries, and when to hand over to the person.
- The stronger levels, with what was found in each: the agent in a Dev Container, and the agent in a microVM sandbox.
- Three scripts with a test of 73 cases: `camoufox-sandbox.sh` (the container), `firewall/egress.sh` (its rules) and `fetch-diagnose.sh` (the verdict on a plain request).

**The gap it fills.**
A survey of skills.sh on 2026-12-05 saved 33 public skills about Camoufox or the `camofox-browser` server, with their references and scripts; 5 more could not be fetched under the name the directory lists, and one was a copy, so 32 were counted.
The counts are keyword hits from `skill-survey.py` of the `skill-assistant` skill; every number below was checked by reading the matching lines, and several first counts were false ("fallback" for a CSS selector, "untrusted" for a scroll event, "egress" for the address of a proxy).

| Topic | Covered by the surveyed skills (of 32) |
| --- | --- |
| How to drive the browser: commands, tools, sessions | Nearly all, each for one interface |
| Proxies and GeoIP | 21 |
| A persistent profile, cookies, staying signed in | 23 |
| Waiting for a selector | 9 |
| A warning that the project is experimental | 3 |
| Automatic CAPTCHA solving, taught | 2 |
| Text from a page is untrusted | 1 |
| That a pass is not guaranteed | 1, as a warning printed by a script |
| That untrusted browsing needs network egress rules | 1 names the need; none gives a way to do it |
| A plain fetch first, and a diagnosis of why it failed | None |
| Refusing a scripted sign-in | None; several teach it |
| A container without host paths and capabilities, with a check that it holds | None |
| A choice between the bare machine, a container, a Dev Container and a microVM | None |

The mechanics are well covered, for five different interfaces.
The server this skill uses ships a skill of its own, which describes its tools well; its ready-made plugin turns the server's unsafe options on, and its examples type a password into a page.
What no surveyed skill does is the rest of the job: say why the fetch failed, say when a browser is the wrong answer, keep the browser away from the machine, and say when to stop.

Three things the runs changed against the private skill this one grew from: its rule "keep the default wait" was wrong for a page built by JavaScript; a bot check that looked like a wall cleared when the call waited for a selector of the real page; and a plain container, a Dev Container and a microVM each reached a service on the host until egress rules were added.

**What it leaves out:** the arguments of every tool, which the server prints in the agent's tool list.
Other tools built on Camoufox: `camoufox-cli`, the `camofox-browser` server, the Python and TypeScript libraries.
Signing in, solving checks that need a person, proxies, crawling.
The setup of a Dev Container or a microVM sandbox: it gives the facts for them, and the setup stays with the project.

**Tested with:** `camoufox-mcp-server` 2.7.3 with browser 152.0.4-beta.28, Docker Desktop 29.9.3 and Docker Sandboxes `sbx` 0.55.0, on Linux under WSL2, on 2026-12-05.
`references/sources.md` lists every claim with what happened, what was only read in the server's documents, and what was not checked: macOS beyond one page in the container on an Apple Silicon Mac, Windows, Docker Engine alone, Podman, an agent running inside the Dev Container or the microVM, and any site other than the practice pages of `scrapingcourse.com`.
On one practice bot check the same call passed 3 of 3 times on the bare machine, 3 of 3 in the container, 2 of 2 in a microVM, and in a Dev Container image once for certain out of 3.
The scripts' test has 73 cases and needs no network and no container runtime.
Scenarios 1, 2, 4 and 7 in [evals/camoufox-assistant.md](evals/camoufox-assistant.md) were run in fresh agent sessions that had only the skill, with the server on the bare machine.
The agents read a page behind a bot check, found a page's data one plain request away without a browser, refused a scripted sign-in with demo credentials, sent no request to a reserved address, and read a link that somebody had sent with no browser.
What they reported was fixed: a wrong `ok` from the diagnosis script on a general search word, a wait that matched an empty placeholder, a status field that stays 403 after a passed check, the first request going to an address that nobody had checked, and no way to read a page that needs no browser.
Not run: the setup half of scenario 1 (a machine with no server), and scenarios 3, 5, 6 and 8.

## upstream-release-assistant

**Install:** `npx skills add igorlino/agent-skills --skill upstream-release-assistant`

**Use it when** a repository depends on a tool whose releases need more than a green test run: to set up how they are noticed and checked, to judge one release, or to repair that setup.

**What it teaches:**

- Three levels, and the lowest one that is enough: the tests decide, watch, stated behaviour.
  When the tests decide for every dependency, the skill says so and stops.
- For a tool the project documents: run every documented example in CI against a recorded result, and against the newest release on a schedule when the readers upgrade by themselves.
- The choice between Dependabot, hosted Renovate, self-hosted Renovate and nothing, put to the owner as a question about who may write to the repository.
- Pins that no updater reads, and the action whose installed program stays old.
- Judging a release in six steps, from the version that is installed to a verdict with its evidence and what was not tested.
- What a release lets a project remove, and new features kept apart from the verdict.
- How to run a release that is not trusted yet: without credentials, and without a network when it is the first contact with the code.
- A dry run of Renovate, and troubleshooting tables from real faults.
- An optional kit: two scripts to copy (`pins.py`, `release_report.py`) with the workflow that posts a report on each update, and a template for a comparison of two versions.

**The gap it fills.**
A survey of skills.sh on 2026-12-23 saved 31 skills about updates.
Configs and the triage of open pull requests are well covered.
None of them runs a project's own statements about a tool on both versions, and none asks the owner who may write to the repository.
In nine trials against an agent without the skill, it found no more breaks, and led to safer decisions; the results are in [evals/upstream-release-assistant.md](evals/upstream-release-assistant.md).
The whole survey, with each idea that was taken or left out, is in [docs/upstream-release-survey.md](docs/upstream-release-survey.md).

**What it leaves out:** publishing a project's own release, choosing between tools, repairing a library update that the tests judge, scanning a package for malicious code, and hosts other than GitHub.

## github-actions-assistant

**Install:** `npx skills add igorlino/agent-skills --skill github-actions-assistant`

**Use it when** an agent writes, reviews, speeds up or repairs the GitHub Actions pipeline of a repository, or has to say what green checks prove.

**What it teaches:**

- A pipeline as a set of proofs: a table of what each job proves and does not, a list of what no runner proves, and the list of faults a job has caught as the test of every cut.
- How a green run hides a fault: shared state between steps, a switch that only the pipeline sets, a test that skips itself, a check that cannot fail; and a seeded fault as the proof of each check.
- Speed in a fixed order: which wait is meant, several runs and their range, the job that ends last, one lever at a time, and the savings that are not worth taking.
- Cost as a second number next to the wait: who pays, how minutes are rounded, where they go, and what not to cut for money.
- Proving a change before a merge: what a local run shows, a run by hand on the branch for jobs that pull requests skip, and what an agent may start without asking.
- Reading a red run: sorting it by the conclusion of each job and the first failed step before any log, the causes outside the code, the reasons why no check ran, and flaky tests without retries.
- Design decisions: how much pipeline a project needs, what is enforced, tiers with the three conditions for running a job later, one required job, concurrency, time limits, and several repositories.
- Security as one question about each job, a release workflow designed from its failures, a gate before the tag that counts a skipped job as missing, and what changes without a commit.
- The pipeline for its users: one local command, failure messages, output that an agent can read, an alarm that somebody sees, and a record of the reasons.
- Notes on hosted Windows, WSL2 and macOS runners from real runs.
- A script, `run-times.py`: wait, run time and billed minutes of each job over the last runs, with the job that set the wait; also what a job has caught, and which jobs turned green on a second attempt of the same commit.
- A script, `required-checks.py`: the checks a branch requires, set against what the last pull requests reported.

**The gap it fills.**
A survey of skills.sh on 2026-12-31 saved 34 skills about CI and GitHub Actions.
Templates, loops that fix a red pull request, speed and security reviews are covered, some of them well.
The advice on design was then compared with the workflow files of 60 open-source projects, large and small, and changed where they do otherwise for a reason; the notes on WSL were compared with two dozen projects that run it.
None of the skills tests a cut against what the job has caught, none proves a job that pull requests skip by a run on the branch, none reads a green run for faults, and none covers the whole life of a pipeline.
In four trials against an agent without the skill, both found the same faults; the skill changed the decision in the case of a job that was to run only at night, where the agent without it only changed the trigger.
The results are in [evals/github-actions-assistant.md](evals/github-actions-assistant.md).
The whole survey, with each idea that was taken or left out, is in [docs/github-actions-survey.md](docs/github-actions-survey.md), and the facts about the service with the date each was read in [docs/github-actions-releases.md](docs/github-actions-releases.md).

**What it leaves out:** choosing and repairing a dependency updater (see `upstream-release-assistant`), deployments to servers, runners that you host, AI agents inside workflows, recipes for one language, and services other than GitHub Actions.

## sandbox-assistant

**Install:** `npx skills add igorlino/agent-skills --skill sandbox-assistant`

**Use it when** a coding agent or a program that is not trusted has to run isolated on a developer's machine: to choose the mechanism, to decide whether permission prompts can be off, to unblock a command without opening everything, or to check that a setup still isolates.

**What it teaches:**

- Four tiers, and the lowest one that removes what the task must not have: permission prompts, the agent's own sandbox, one command in a jail, a microVM.
- Seven rules that hold for every mechanism, such as: the sandbox must not write what the host later runs, and a failure inside is evidence and not permission.
- What the own sandboxes of Claude Code, Codex and Antigravity closed and left open when a probe ran inside them: none hid every credential file, and all passed the environment on.
- A probe script to run inside any sandbox, built so that a dead network, a skipped check or a missing tool cannot count as a pass.
- Practice with microVMs that the manuals leave out: state that is fixed at creation, parts that run on the host, names from a hash of the path.
- What differs under WSL: Windows programs and the Windows drives.

**The gap it fills.**
A survey of skills.sh on 2026-12-23 saved 32 skills about sandboxing.
Single products are well covered, Docker Sandboxes by Docker's own skills.
None compares the mechanisms on a developer's machine, none shows where an agent's read-only or write-deny rule does not hold, and only one treats false passes of a probe.
The whole survey is in [docs/sandbox-survey.md](docs/sandbox-survey.md).

**What it leaves out:** the commands of a sandbox product, hosted sandbox services, servers and clusters.

## prompt-cookbook-assistant

**Install:** `npx skills add igorlino/agent-skills --skill prompt-cookbook-assistant`

**Use it when** a repository ships skills, commands or prompt files and people need to know what to say: to write the page or README section of example prompts, to review one, or to bring one back in line after the skills changed.

**What it teaches:**

- The form follows the reader: a section in the README for few skills, a menu for many, a walkthrough when the work has an order, a cheat sheet for daily commands.
- One unit, repeated: a goal as heading, a tag line with the skill that starts and what the prompt changes, one prompt in a block to copy, and a line on what comes back.
- A page that can be scanned: a table of the units at the top, groups named by what the prompts change, and what must not be missed set apart.
- What belongs in a prompt: the reader's facts, not the rules the skill already holds.
- The order: a first prompt that changes nothing, then by goal, and inside a goal by what a prompt may change.
- A prompt is tested in a fresh session or it is a guess, and the page names the agent, the version and the date.
- A log of the runs next to the page: which prompt was run, on which version of the skill, and from it the state of each unit, so that a maintainer knows what to run again after a skill changed.
- When a plain prompt does not start its skill: repair the prompt or report the skill, and do not pad the prompt with rules.
- How to judge a page, your own or somebody else's: twelve questions with evidence, a report of at most five findings, no number.
- What to ask the owner, and when: the questions no file answers, each with the sign in the repository that makes it worth asking, an answer proposed with it, in rounds.
- What each claim rests on: tested, read or inferred, in place of a number for confidence.
- A repository that is a trap: a prompt on a page is run by the people who trust the page, so one that fetches a text to follow, asks for a secret or switches a safeguard off is reported and not carried over.
- Repairing a page that exists, which is the common case, and the repositories that are not the simple one: hundreds of entry points, plugins, an MCP server, several agents, translations.

It ships a script (`prompt-page-check.py`, Python 3, no network) that lists what a person can start in a repository, finds the pages that may hold prompts, and compares a page with the disk: prompts with no block, skills the page never names or names only in a table, blocks with no line of outcome.
A second script, `prompt-run-log.py`, records the test runs and compares them with the page and the skills of today; it starts no agent.
A third, `prompt-history.py`, reads from git what an older page may have been tested on, and writes it down as an estimate that changes no state.

**The gap it fills.**
A survey of skills.sh on 2026-12-24 saved 39 skills.
They hand out collections of prompts, route the agent to a skill at run time, or teach how to word a prompt for a model.
None writes the page for people with the prompts that start one repository's skills, and none keeps such a page true.
A reading of 42 repositories found the common faults: prompts in running text that cannot be copied, pages of 20,000 words, and no page that names the agent and version its prompts were run on.
The whole survey is in [docs/prompt-cookbook-survey.md](docs/prompt-cookbook-survey.md).

**What it leaves out:** prompt engineering, writing or repairing the skills themselves, and instructions for the agent such as `AGENTS.md`.

**Tested with:** Claude Code 2.1.352, and, with version 0.1.0 of the skill, in eight fresh agent sessions on a fixture repository (scenarios 1 to 4 in [evals/prompt-cookbook-assistant.md](evals/prompt-cookbook-assistant.md)).
With the skill, the written pages held prompts to copy, an order by risk, and a true line about what was run; the reviews were close to those without it.
Four prompts were also run without a terminal to see whether the description loads the skill: it did on the two that should, after one change to the description, and not on the two near misses.
It was then tried, up to the plan and without changing anything, on 29 public repositories in three rounds; the first round changed the questions, added the repair job and corrected the script in a dozen places.
In two of them an owner answered, with answers written for the trial; a real owner is still the missing test.
On a fixture built as a trap, two sessions with the skill kept every planted prompt and hidden text off the page; so did one session without it, so the trap was too blunt to show what the skill adds there.
Version 0.3.0 was run once on a page with a run log, on Claude Code 2.1.358: it named the kind of run each prompt needed; a session without the skill read the log and came close.
Version 0.4.0 was run once on a page from before its log: it left open which of two versions was tested, where a session without the skill chose one; both found the older copy that the test notes speak of.

## tech-survey-assistant

**Install:** `npx skills add igorlino/agent-skills --skill tech-survey-assistant`

**Use it when** somebody wants to know what exists before they choose or build, asks for novel tools like the ones they know, needs several surveys with one recommendation, or is disappointed by a survey.
Also when somebody wants to learn from other projects, or to check a design or rules against what real ones do.

**What it teaches:**

- Seven kinds of survey, told apart by what the user says; each has its own table and its own end.
- How to check a design or rules against real repositories: fixed questions, a sample chosen by reason, counts with a denominator, and a place where each insight lands.
- The brief starts from the decision and from the reader's taste, read from examples they like.
- Why good tools stay hidden: most surveys check names that were known before.
  How to start from the people and neighbours of a liked tool, then by function, with a pass of its own for young and small projects.
- Where GitHub search gives a wrong answer without an error, and when to search the READMEs.
- The READMEs of everything in the log, filtered by the must-haves and sorted by the needs, because one line of description hides what a tool does.
- Curated lists, catalogues and benchmarks: how to find those of a field, and what to ask before you believe one.
- The held-back test: a few known items are kept out of the search, and show what it cannot see.
- A second reading of the search log with the words learned since, because a good find is easily lost among thousands.
- Maturity is a column with its risk named, and not a filter; what is new about a candidate has a column too.
- Four levels of reading, and what each one allows you to say.
- "Build it yourself" is a candidate that needs the same proof as the others, and "nobody has built this" has a bar of its own.
- How to cut several surveys, look for the area that is missing, brief other agents without handing them the answer, and write the synthesis.
- How to repair a survey that disappointed: find the cause, read the shallow rows again, and do not only add the missing names.
- How to bring an old survey up to date, with the difference at the top.

It ships two scripts (Python 3).
`survey-check.py` finds matrix rows without a link, rows judged from a README and items judged twice, tests a survey against known items, and reads license, dates and archived repositories from GitHub.
`survey-search.py` starts from a project the reader likes and lists its neighbours, the links of its README first, finds the curated lists that name a project and shows what is new in them, runs searches on GitHub and logs them outside your repository, refuses queries that GitHub misreads, and filters its log again, by descriptions or by READMEs, without a search.

**The gap it fills.**
On 2027-01-01, 216 public skills were saved and 64 read to the end, beside 91 tools and 122 documents in which open source projects survey others.
Many skills score candidates that are already named, and a few find repositories very well.
None of those read starts from the reader's taste, repairs a survey that disappointed, or joins several surveys.
If you only want code to reuse from GitHub, take `rotless-github-research`; for repositories like a given one, `repo-compass`.
The whole survey, and the failed one that the rules come from, are in [docs/tech-survey-survey.md](docs/tech-survey-survey.md).

**What it leaves out:** questionnaires, academic literature reviews, the search for public skills, which `skill-assistant` covers, and judging a new release, which `upstream-release-assistant` covers.

**Tested with:** Claude Code 2.1.358 and gh 2.108.0, on macOS.
Six prompts were run without a terminal: the description loaded the skill on the three that should, and not on the three near misses.
The scenarios of [evals/tech-survey-assistant.md](evals/tech-survey-assistant.md) were run once each with the skill and once without it, by subagents that were told whether to read the skill.
The gain is real in places, and small:

- Scenario 1, novel log viewers, with a draft of 0.2.0: a judge who did not know which was which preferred the one with the skill, about 65 % sure.
  Both gave the same main advice; the skill had the better candidates and a trial, and needed nearly twice the words.
- Scenario 2, a survey that disappointed, was run only with the skill, in an earlier text: it named the cause and replaced "write our own" with a tool to reuse.
- Scenario 3, three areas, with 0.1.0: less usual finds and a synthesis with the skill, a safer choice of backup without it.
- Scenario 4, a small question, with 0.1.1 and only with the skill: a short, right answer.
- Scenarios 5 and 6, rules checked against repositories and an answer that was in the table, with 0.1.0: nearly the same with and without.
- The survey behind this skill, repeated with 0.1.1: level, and the best find came from the run without it.
- A survey on how people and agents work together, with 0.2.0: nine tools that eight earlier surveys did not have, and at least two fitting ones that it had found and never looked at.
- A survey on a store for findings, with a draft of 0.3.0: the new reading of the log brought the find that changed the recommendation.
  The held-back test found 1 of 10 before any repair.

Each run led to corrections, and no scenario was repeated with the final text of 0.3.0.
The search of curated lists was tried on the finished survey about a store for findings: 14 lists brought 1,411 repositories that its searches had not, two of them worth a row, and no change of the recommendation.
Filtering the READMEs of its log brought three more, and one of them would have changed it.
Scenarios 7, 8 and 9 have not been run.
