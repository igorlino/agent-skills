# Changelog

Each skill is versioned on its own, by `metadata.version` in its `SKILL.md`; there are no repository tags.
A heading names the skill and that version: `## <skill> v<version> - YYYY-MM-DD`.
`just release-check` fails when a skill's current version has no heading here.

Entries are sorted by date, newest first.

## prompt-cookbook-assistant v0.4.0 - 2027-01-02

### Added

- A fifth job, with `references/history.md`: find out from git what the prompts of an older page may have been tested on.
- `prompt-history.py evidence` says since when each prompt stands as it does, and which lines of the page speak of a test; `copies` says which versions of each skill existed on the day of a test, also in the repository a skill comes from.
- `prompt-history.py estimate` writes the result to the run log as an estimate, with its evidence and its basis.
  An estimate is no run: the unit stays `never-run`, and a run replaces it.

### Changed

- `prompt-run-log.py stale` sorts the units that were never run by their estimates, so that the ones whose prompt or description changed come first.

### Fixed

- `stale` kept the state of a unit whose page names another skill than the one that was tested; it is `suspect` now.
- A skill whose `name` is a title, such as "Lint Helper", could not be recorded under the name of its directory.
- The fingerprint of a skill at the root of a repository was another one in a linked worktree.

## prompt-cookbook-assistant v0.3.0 - 2027-01-02

### Added

- `prompt-run-log.py` keeps a log of the test runs next to the page, in `<page>.runs.json`.
  `record` takes the version and the fingerprints of the skill from the copy that the session loaded, `wrote` keeps the version of this skill that wrote the page, and `review` says that a change was read and needs no run.
  Until now a page said on which agent its prompts were run, and not on which version of the skills.
- `prompt-run-log.py stale` gives each unit a state: never run, load-tested, tested, suspect, broken, not found or unknown, with the reason.
  A changed description asks for a load check; other changed files touch only the units that had a full run.
- A unit has an id, in a comment under its heading, which stays when the heading or the prompt changes.

### Changed

- "Keep the page true" in `SKILL.md` starts from the states, and says what each allows the page to claim.
- `references/testing.md` says what goes into the log and where to read which copy a session loaded.
- The description also covers the question which documented prompts are out of date.

## tech-survey-assistant v0.4.0 - 2027-01-01

### Added

- `survey-search.py --saved --rank` sorts the READMEs of the log by needs in plain words, with the full text search of SQLite.
  It needs nothing installed, and brings good tools that the patterns of `--readme` miss.

## tech-survey-assistant v0.3.0 - 2027-01-01

### Added

- Curated lists, catalogues and benchmarks are a step of the search, with the question who runs each one and when it last changed.
- `survey-search.py --lists` finds the curated lists that name a project or are about some words, and `--read-list` shows what they link and the search has not brought.
- `survey-search.py --readmes` fetches the README of every repository in the log, and `--saved --readme` filters them by several must-haves at once: in a test this found a tool without a description that would have changed the advice of a finished survey.
- Five questions for a number from a benchmark: who ran it, which versions, is the work like the reader's, how it was counted, and what was not measured.
- The skill reads its own search log again with the words it learned since, before it recommends: in a test two fitting tools had been found and never looked at.
- `survey-search.py --saved` filters the log without a search, `--except` leaves out what a document names, and a list that is cut off says so.
- `survey-search.py` names queries of more than three words before it runs them.
- The brief begins with the request in the agent's own words, and with what it leaves out.
- `survey-check.py recall --log` works before there is a document, and finds a project that has a new name.
- Plugin directories, GitLab and Codeberg are routes of the search.

### Changed

- The held-back items cover each kind of person the result is for, and not only the one who searches.
- The document says how many results were found, read, opened and kept.
- `--match` can be given several times, and a row has to match each.
- A small question also gets a look at a list or the entries of a benchmark, and a search against the favourite: in a test that search changed the advice.
- A tool made for the reader that lacks a small must-have can beat a general one that has them all, if the document says who adds it.

## tech-survey-assistant v0.2.0 - 2027-01-01

### Added

- `survey-search.py --around` lists the repositories that the README of a project links, before its other neighbours, and takes a pasted link.
- `survey-search.py` prints the new repositories of a query with `--match` or `--show`.
- `survey-check.py recall --log` tests the search, where a find that was set aside is no miss.
- A search step for learning from competitors that nobody has named, and skills.sh as a route.
- When the best candidate lacks a must-have, the skill searches again for that must-have.

### Changed

- The stop rule asks for two quiet batches from two different indexes, not only with other words.
- The last check says which points hold for every kind of survey and which only for candidates.
- A small question needs three steps of the workflow, and no table if one answer is clear.
- Between two bases that fit, the mature one wins; young tools are for ideas and parts first.
- "Start from people" is advice for a reader with examples, and no longer the better route in general: the comparison behind it was not fair.

### Fixed

- Two numbers about GitHub search had lost the words of their query.
- `survey-search.py` refused `sort:` and `visibility:`, which GitHub knows, and listed hits for a project that does not exist.
- `survey-check.py shallow` took a page of text for code, missed tools that had been used, and called a ground missing that was there.
- `survey-check.py facts` passed a document without a table.
- `survey-check.py rows` reported one source of two insights as an item judged twice.
- The order of the held-back test, and whether to ask before starting agents, were told in two ways.

## tech-survey-assistant v0.1.1 - 2027-01-01

### Fixed

- `SKILL.md` did not say where the log of `survey-search.py` belongs, so a request for an answer without a file could still leave files in the user's repository.
  The log now goes to a temporary directory outside it, unless the user wants to keep it.

## tech-survey-assistant v0.1.0 - 2027-01-01

### Added

- The skill: a survey of tools, projects or techniques from the brief to the recommendation, with a size for each request and a path for a survey that disappointed.
- Seven kinds of survey, each with its own row, table and end: choose, prior art, explore, practice, learn, options and watch.
- Six references: `brief.md`, `search.md`, `practice.md`, `judge.md`, `document.md` and `delegate.md`.
- `scripts/survey-search.py`: lists what is one step from a project the reader likes, runs searches on GitHub, logs both, and refuses queries that GitHub misreads without an error.
- `scripts/survey-check.py`: `rows` finds matrix rows without a link, empty cells and items judged twice; `shallow` lists rows judged without code or a run; `recall` tests a survey against known items; `facts` reads license, dates, moves and archived repositories from GitHub.
  It changes nothing.

## github-actions-assistant v0.1.1 - 2027-01-01

### Fixed

- The gate before a tag in `references/release.md` asked for a green run only, and a run is green when jobs were skipped.
  It now asks for one run on the commit in which every job passed.
  Against the releases of one project, the old form let two through that had skipped the jobs for a first install.

### Added

- What to do when the push of a release commit left jobs out, and how to prove the gate on past releases before the first tag.

## upstream-release-assistant v0.1.3 - 2027-01-01

### Fixed

- The test of the comparison template failed on macOS, whose `awk` refuses a newline in a value of `-v`.
  The template itself is unchanged.

## github-actions-assistant v0.1.0 - 2027-01-01

### Added

- The skill: a GitHub Actions pipeline over its whole life, with a path for each request, rules for every path, a sizing step and an order for the review of an existing pipeline.
- Twelve references: `design.md`, `proof.md`, `speed.md`, `cost.md`, `runner.md`, `failures.md`, `security.md`, `release.md`, `observe.md`, `experience.md`, `upkeep.md` and `platforms.md`.
- `scripts/run-times.py`: wait, run time and billed minutes of each job over the last runs of a workflow, with the job that ended last; `--failures <job>` lists what a job has caught, and `--reruns` the jobs that went from red to green on one commit.
- `scripts/required-checks.py`: the checks that a branch requires, set against what the last pull requests reported.
- Both scripts read with `gh api` and change nothing.

## prompt-cookbook-assistant v0.2.0 - 2026-12-24

### Added

- A section in `references/kinds.md` on a page that can be scanned: a table of the units at the top of a menu, groups named by what the prompts change, what must not be missed set apart, limits in a table, and what to leave out (folds, an emoji on every heading).
  The first page written with the skill had the right content and was plain to read: twelve units of the same sentences.
- A twelfth question in `references/evaluate.md`: can a reader find a unit without reading the page, with a skim test as evidence.
  Step 8 of `SKILL.md` asks for the skim test and for a look at the page where it is shown.
- `prompt-page-check.py` has a hint `no-index`, for eight or more prompt blocks with no table above the first, and its last line says that it does not see how the page looks.

### Changed

- A unit carries a tag line above its block, with the entry point and what the prompt changes; the lines under the block say what comes back.
  The older form, with all three in sentences under the block, still counts as complete.
- `prompt-page-check.py` reads the paragraph that touches a prompt block from above, so a name in the tag line counts as next to the prompt.
  A table or a list above a block does not count.

### Fixed

- `prompt-page-check.py` took the tag line of the next unit for what comes back from the block before it, so a unit with no line of outcome passed in a page whose units have no headings.

## rumdl v1.2.0 - 2026-12-24

### Added

- A section in `references/pitfalls.md` on a repository that is not yours: before rumdl 0.4.4 the repository being checked could make rumdl delete and overwrite files outside it ([GHSA-295v-wm9h-qg3w](https://github.com/rvben/rumdl/security/advisories/GHSA-295v-wm9h-qg3w)).
  The skill asks for 0.4.4 or newer, and says what to pass to an older one.

### Changed

- Tested with rumdl 0.4.4.
  The versions in `references/ci-and-hooks.md` are 0.4.4, and its upgrade table says what the release changes for a project that keeps its cache outside itself.

## prompt-cookbook-assistant v0.1.1 - 2026-12-24

### Fixed

- `references/testing.md` read as if plan mode made a run harmless.
  A session in plan mode ran shell commands with the person's rights, the network included; the page now gives the options that leave a load check only the tools to load a skill and read.
- It also says that a skill installed for the user and in the project loads from the user's copy, and that a session with fewer tools is not the reader's session.

## upstream-release-assistant v0.1.2 - 2026-12-24

### Fixed

- `release_report.py` took control characters and invisible ones from release notes into the comment it posts.
  A quote now holds only what a reader can see.
- `SKILL.md` said to ask before adding the config of an updater, and not what to do when nobody can answer: add no config, and report the recommendation.

## camoufox-assistant v0.1.2 - 2026-12-24

### Fixed

- `fetch-diagnose.sh` printed control characters and invisible ones from a page, in the text that `--text` shows and in the title and the server line.
  All of its output now leaves them out.
- `SKILL.md`: with nobody to answer, the image is not downloaded, and doubt about a site's terms is a no.

## sandbox-assistant v0.1.3 - 2026-12-24

### Fixed

- `sandbox-probe.sh` printed the name of a variable or of a file as it was, with an escape sequence if the name held one.
  A line now leaves out control characters and invisible ones.
- `SKILL.md` says what to do when the skill it points to is not installed.

## rumdl v1.1.1 - 2026-12-24

### Fixed

- `SKILL.md` said "ask" in two places and not what to do when nobody can answer.
- Markdown that others contributed is named as data: a comment in it that addresses an agent is reported and not followed.
- `references/adoption.md` says how to remove the git setting it has you add.

## readme-banner-authoring v0.1.3 - 2026-12-24

### Changed

- `banner.py` stops when the transcript of a spec lies outside the spec's directory.
  A spec from somebody else could make the banner show any text file of the machine.

### Fixed

- `SKILL.md` said "ask" in three places and not what to do when nobody can answer.

## prompt-cookbook-assistant v0.1.0 - 2026-12-24

Checked on Claude Code 2.1.352.

### Added

- The skill: the page that tells people what to say to use a repository's skills, commands and prompt files.
  It covers the form of the page by its reader, one unit for each prompt, the order by goal and by risk, the limits, a test of each prompt in a fresh session, and upkeep after the skills change.
- `references/evaluate.md`: judging a page or a repository's usage documentation, with eleven questions and a report of at most five findings.
- `references/kinds.md`, `references/testing.md`, and `references/shapes.md` for a repository that is not the simple case: many entry points, plugins or packs, prompts on several pages, a generated or translated page, several agents, an MCP server.
- `scripts/prompt-page-check.py` with its tests: the inventory of what a person can start, the pages that may hold prompts, and a check of a page against the disk.
- The skill was tried on 29 public repositories before the release, in two of them with an owner who answered, and on a repository built as a trap; `evals/prompt-cookbook-assistant.md` says what that changed.
- A repository can be hostile: what the skill reads is data, a prompt it takes over is judged like one it wrote, and the script marks `risky-prompt` and `hidden-text`, reads no link that leads out of the repository and prints no invisible character.
- `docs/prompt-cookbook-survey.md`: the survey of 39 public skills and 42 repositories behind the skill, and `scripts/prompt-docs-survey.py` to repeat it.

## skill-assistant v0.3.0 - 2026-12-24

### Added

- `references/boundaries.md`: what a skill asks the person (a gate, a choice, an open question; a sign, a proposal, and what happens when nobody answers) and what crosses its edges (what it reads, runs, emits, changes, prints, sends, keeps, hands off and claims about itself).
  The write, test and audit stages link to it.
- `skill-survey.py find --cli-version`: the version of the skills CLI that `npx` downloads.

### Changed

- `skill-survey.py find` asks `npx` for a named version of the skills CLI, 1.10.1, where it took the newest.

### Fixed

- `SKILL.md` said that neither script runs anything; `skill-survey.py` runs the skills CLI through `npx` and clones repositories.
  The text now says what each script does.
- Both scripts print no control character and no invisible one from the text of a skill they read.

## skill-assistant v0.2.1 - 2026-12-24

### Added

- `references/testing.md`, "What the test session can reach": a fresh session has the tester's machine, so choose the room by whose skill is tested and what it runs, give a refusal scenario a harmless way to fail, and record where the test ran.
  It names `sandbox-assistant` for the how.
- `references/survey.md`: try a candidate skill in such a room before deciding to install it.

## sandbox-assistant v0.1.2 - 2026-12-24

Checked on Docker Sandboxes 0.57.0.

### Changed

- `references/microvm.md`: the probe gave the same lines on 0.57.0 as on 0.55.0, and the git hooks of a mounted directory are still writable; a hook written inside was on the host afterwards.
- The note about `sbx create` failing without a reason is now dated to 0.55.0.

### Added

- Two refusals of 0.57.0: a mount that overlaps the tool's own configuration and credentials, and a directory on a Windows drive under WSL without a terminal.
- After an update, the daemon keeps the old version until a restart that needs a terminal.

## sandbox-assistant v0.1.1 - 2026-12-24

### Added

- "Keep a setup current": what to do when an agent or a sandbox tool gets a new release, with a pointer to `upstream-release-assistant`.

## upstream-release-assistant v0.1.1 - 2026-12-24

### Fixed

- The bubblewrap command in `references/isolation.md` now shows `/etc/alternatives`.
  Without it, `awk` was "not found" inside on Debian and Ubuntu.

### Added

- `references/isolation.md` names `sandbox-assistant` for the probe and for what the page leaves out.

## sandbox-assistant v0.1.0 - 2026-12-23

The first version.
It grew from the sandbox setup of two private repositories, from a survey of 32 public skills, and from a probe run inside the sandboxes it describes.

### Added

- Four tiers of isolation with the choice between them, and seven rules that hold for every mechanism.
- `sandbox-probe.sh`, to run inside a sandbox: credential files, secret-looking variables, a writable home, git hooks, the container socket, Windows programs under WSL, and the network, with expectations that cannot pass falsely.
- What the own sandboxes of Claude Code 2.1.352, Codex CLI 0.180.0 and Antigravity CLI 1.6.2 closed and left open on Linux.
- References for one command in a jail (bubblewrap 0.11.1, Docker 29.10.2, Seatbelt from practice), for microVMs, for unblocking a command, and for WSL, Windows and macOS.

## upstream-release-assistant v0.1.0 - 2026-12-23

The first version.
It grew from two real upgrades, just 1.59.0 to 1.60.0 and rumdl 0.3.5 to 0.4.3, and from the setup this repository uses.

### Added

- Two paths: set up how new upstream releases are noticed and checked, and judge one release.
  The setup asks the owner who may write to the repository before it adds an updater.
- For a tool the project documents: tests of every documented example, and a scheduled run against the newest release.
- How to run a release that is not trusted yet, with commands checked on bubblewrap 0.11.1 and Docker 29.10.2.
- Troubleshooting tables for Renovate, the checks of an update and GitHub Actions.
- An optional kit, for a report on each update pull request and a comparison of two releases.
  It holds `pins.py` and `release_report.py`, moved here from this repository's `scripts/`, with the report workflow, a comparison script and a release log as templates.
  The report now also names changed license files, and the lines that point to an issue of the tool.
- `renovate-check.sh`, a dry run of Renovate for any repository.
  It now reads the config as a repository's config; before, a setting that Renovate refuses there passed.
  It shows `NOT LOOKED UP` for a version GitHub did not answer for, and removes its install at the end.
- Templates of a Renovate config and of a workflow for self-hosted Renovate (linted, not run).

Nine trials against an agent without the skill shaped it: the kit became optional, because it found nothing that tests of the documented examples did not.

## rumdl v1.1.0 - 2026-12-23

Every claim of the skill was run on rumdl 0.3.5 and 0.4.3; the comparison is in [docs/rumdl-releases.md](docs/rumdl-releases.md).

### Changed

- The skill is tested with rumdl 0.4.3, and its examples pin that version.
  Every pitfall it names behaves the same as on 0.3.5.
- MD084 is recommended with `strict = true` for files an agent reads as instructions.
  With its default options the rule does not report an invisible character between two visible ones, such as a zero-width space inside a word; the skill did not say so.
- The MD076 pitfall says that the spacing most items of a list have wins; it named one direction only.

### Added

- Write the flavor in the config: from rumdl 0.4.0 a `mkdocs.yml` or `zensical.toml` selects the `mkdocs` flavor for the files under `docs/` when the config sets none, and `rumdl config` does not show it.
- A release can add a rule that runs by default, as 0.4.3 did with MD101; the upgrade steps now start with a comparison of `rumdl rule` and `rumdl config --defaults`, and list what the upgrade from 0.3.5 to 0.4.3 brought.
- Opt-in rules with a condition for each: MD070, which the table missed, and the new MD097, MD098, MD099, MD100 and MD102.
- An `exclude` pattern that ends in a slash matches directories only, from rumdl 0.4.3.

## camoufox-assistant v0.1.1 - 2026-12-05

### Fixed

- `scripts/camoufox-sandbox.sh pull` failed on an Apple Silicon Mac with `no matching manifest for linux/arm64/v8.5 in the manifest list entries`.
  The pinned server image has one build, for `linux/amd64`, and the script let the runtime choose the platform.
  It now names `linux/amd64` on every command that uses the pinned image, so a machine of another architecture runs it emulated.
  Reproduced on an Apple M5 with Docker 29.10.1: `pull` and `check` pass, and `example.com` returns 200.

### Added

- `CAMOUFOX_SANDBOX_PLATFORM` sets the platform of the server image.
  Another image set with `CAMOUFOX_SANDBOX_IMAGE` gets no platform unless this is set.
- Two test cases for the platform, 73 in all.

## readme-banner-authoring v0.1.2 - 2026-12-05

### Added

- Where a click on the banner goes.
  GitHub wraps a plain README image in a link to the file's page; PyPI's renderer and crates.io add no link.
  The embed step now asks whether the banner should link to the project's website, with an absolute URL.
- Alt text for a linked banner: it is the link's name, so it ends with the target.
- A warning that a repository check for an image-only line may match the plain form only.

## biometric-1password v4.1.2 - 2026-12-05

### Fixed

- `metadata.tags` in the frontmatter was a YAML list.
  The Agent Skills specification defines `metadata` as a map from string keys to string values, so the tags are now one string, separated by commas.
  Nothing else in the skill changed.

## readme-banner-authoring v0.1.1 - 2026-12-05

### Fixed

- `metadata.tags` in the frontmatter was a YAML list.
  The Agent Skills specification defines `metadata` as a map from string keys to string values, so the tags are now one string, separated by commas.
  Nothing else in the skill changed.

## rumdl v1.0.1 - 2026-12-05

### Fixed

- `metadata.tags` in the frontmatter was a YAML list.
  The Agent Skills specification defines `metadata` as a map from string keys to string values, so the tags are now one string, separated by commas.
  Nothing else in the skill changed.

## skill-assistant v0.2.0 - 2026-12-05

### New

- A ninth stage, Port, in `references/port.md`: a skill moves to another home, such as from a private repository to a public one.
  It gives the three lists to make first (what the skill claims, what it assumes, who uses it), where a port can end, what to do with the owner's private setup, how to credit what the text came from, how to read a directory's security findings, and how to switch every place that shipped the old copy.
- A verdict "keep private" for a port that ends where it began.
- `references/testing.md`: a fresh agent as the tester, with what to tell it and what to ask of it; its list of what was missing or wrong is the main output of a run.
- `references/sources.md`: how the skills CLI treats `metadata.internal`, and what raised each security finding that skills.sh showed for five skills.
- `skill-survey.py count --show` prints eight lines for each skill and says how many it left out; `--show-max` changes that.
- `skill-survey.py fetch` says why a clone failed, counts the lines it skipped, and accepts a repository whose name starts with a dot.
- Verdicts "publish" and "contribute" for the other endings of a port.

### Changed

- `references/survey.md`: look in the tool's own repository first, separate products with similar names, and ask which job an agent finishes with one of the surveyed skills alone.
- `references/writing.md`: the usual case must be complete in `SKILL.md`; a script that judges prints what it judged from and is tested with careless input; a script that sends a request or installs needs the care of a rule; keep the output that a claim rests on.
- `references/decide.md`: rules for a skill that makes an agent install something.
- `references/audit.md`: read what a directory's scanner says about a published skill.

## camoufox-assistant v0.1.0 - 2026-12-05

### New

- A skill for reading a page that blocks a plain fetch, through the Camoufox MCP server, as one job: diagnose, decide, set up, isolate, browse, read, troubleshoot.
- `scripts/fetch-diagnose.sh`: one plain request, and a verdict on why it failed, with the signals it was read from and the addresses that may hold the page's data.
  It sends nothing to an address on the machine, on a private network or in a reserved range, and checks every redirect the same way.
  With `--text` it prints the page's visible text, so that a page which needs no browser is read with that one guarded request.
- `scripts/camoufox-sandbox.sh`: the server in a container with no host path, no capability, a read-only system and an egress firewall; `check` proves on the machine that a private address is blocked and the internet is reachable.
  The server image is pinned by digest, and `run` never downloads by itself.
- `scripts/firewall/`: the firewall image, Alpine with iptables, which rejects private, link-local, reserved and multicast ranges and all IPv6.
- A test of 71 cases for the three scripts, with stand-ins for docker, iptables and curl.
- It grew from a private skill for one workstation.
  Its machine-specific commands were removed, three of its rules were corrected after they were run, and the isolation and diagnosis stages are new.
- It is marked `internal`: the skills CLI does not list it, and installs it by name.

## biometric-1password v4.1.1 - 2026-12-05

### Fixed

- `references/diagnostics.md`: four commands printed a secret to standard output, which in an agent shell is the transcript.
  They were the two lookups of a field by its label (`jq -r '… | .value'` and `--fields "label=<field>" --reveal`) and the two `op read` examples for a one-time password and an SSH private key.
  Each now captures the value in a variable and prints only its length, as the main path in `SKILL.md` already did.
  The security audit on skills.sh reported this; it was a correct finding.

## skill-assistant v0.1.0 - 2026-12-04

### New

- First release: one skill for the whole life of a skill, with eight rules that hold in every stage.
  Decide (skill, script, or a part of an existing skill), survey public skills, write, test, check, audit a set, fix, retire.
- `scripts/skill-check.py`: format, links, limits, duplicate names, lock files of the skills CLI and overlap hints, as text or JSON.
  It reads only, and needs no package beyond Python 3.8.
- `scripts/skill-survey.py`: search with `npx skills find`, save a corpus as text files that cannot be run, count topics, and print the matching lines to check a count by hand.
- It grew from two private skills, one for authoring and one for auditing; they were merged, their unsourced numbers and machine-specific parts were removed, and a test stage and a survey stage were added.

## biometric-1password v4.1.0 - 2026-12-04

### New

- `op_resolve_account_for_vault` in `scripts/op-helpers.sh`: without `OP_ACCOUNT`, the helpers use the only signed-in account, or the one whose vault list holds the reference's vault.
  A vault found in several accounts is an error, not a guess: built-in vaults such as `Private` exist in every account.
  The answer is cached in `${XDG_CACHE_HOME:-~/.cache}/op-helpers/vault-accounts.tsv` (mode 0600); `OP_HELPERS_NO_CACHE=1` turns that off.
- `op_inject_biometric`: renders a template with the account found from its first reference, and sets mode 0600.
- Under WSL with no `op` on the `PATH`, sourcing the library defines an `op` function that calls `op.exe`, keeps the bytes and the exit code, strips carriage returns, forwards `OP_*` variables through `WSLENV`, and passes standard input through.
  These came from a private copy of the library; routing was rewritten to refuse an ambiguous vault and to use a cache path of its own.

### Fixed

- `references/platforms.md`: `op.exe` reads its standard input under WSL, so inside a `while read` loop it swallows the rest of the list; reproduced with `op.exe` 2.42.0.
- The helper test no longer skips the cases without `jq` or `perl` on hosts where `/bin` and `/usr/bin` are one directory: it builds a PATH with only the tools it names.

## biometric-1password v4.0.0 - 2026-12-04

### New

- First public release; versions 1 to 3 were private.
  Choosing between `op run`, `op inject` and `op read`, conduct around the approval prompt, empty secrets with exit code 0, the limits of `op run` masking, WSL, service-account fallback, and storing a secret from a shell with no terminal.
  Reproduced on 1Password CLI 2.42.0 (Windows `op.exe` from WSL2).
  `scripts/op-helpers.sh` with its test, `scripts/live-check.sh`, and `references/op.just`.

## readme-banner-authoring v0.1.0 - 2026-12-04

### New

- First release: what a README banner shows, what GitHub, PyPI, crates.io and the VS Code Marketplace render, and a motion contract.
  `scripts/banner.py` draws the banner from a spec; `scripts/verify.py` checks the motion contract in Chromium and Firefox.

## rumdl v1.0.0 - 2026-11-21

### New

- First release: choosing a rumdl policy (flavor, opt-in rules, line length, scope), placing exceptions, measuring configs on a scratch copy, a reviewable fix order, and auto-fixes that change meaning, verified on rumdl 0.3.5.
