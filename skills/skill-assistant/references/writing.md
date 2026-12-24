# Write: description, body, references, scripts, version

Use this when writing a new skill or revising one.
It covers the decisions; the format itself (fields, limits, directory names) is in the specification, and the craft of instructions is in the two guides named in [sources.md](sources.md).
Read those guides once.
This file does not repeat them.

## Contents

- [Order of work](#order-of-work)
- [The description](#the-description)
- [The body](#the-body)
- [References](#references)
- [Scripts](#scripts)
- [Claims](#claims)
- [Words that travel](#words-that-travel)
- [Versions](#versions)
- [Revising a skill](#revising-a-skill)
- [Before you call it done](#before-you-call-it-done)

## Order of work

1. Pass [decide.md](decide.md).
   Write down the mistakes an agent makes without the skill; they are the skill's content.
2. Run the quick survey in [survey.md](survey.md).
3. Choose the directory name; it is the skill's name.
4. Write the description.
5. Write one eval scenario ([testing.md](testing.md)) before the body.
   It tells you when the body is enough.
6. Write the body, then move what is long into references.
7. Run `scripts/skill-check.py`, then the scenario in a fresh session.

## The description

The agent reads every installed skill's description in every session and chooses from them.
Nothing else in the skill takes part in that choice.

**Say when, and say when not.**

```yaml
# Weak: a label. It matches everything about Markdown, and nothing in particular.
description: Markdown linting helper.

# Strong: situations, then the boundary.
description: >
  Use when adding or extending Markdown linting with rumdl, writing or reviewing a
  `.rumdl.toml`, placing an exception, or migrating from markdownlint. Do not use for
  writing a document's prose, or for a repository that uses another Markdown tool.
```

- Name the situations in the words a user or an error message would use: the tool, the file, the symptom.
- Put the main use first.
  An agent's listing can cut a long description short, and the cut takes the end.
- The "do not use" part is a boundary to a neighbour: another skill, a plain command, or a subject the name suggests but the skill leaves out.
  Write it when such a neighbour exists.
  A boundary to nothing is filler.
- Write sentences, not a list of keywords.

**Do not summarize the workflow.**

```yaml
# Weak: the agent can follow these four steps and never open the body.
description: Use when creating skills. Interview the user, write a draft, run evals, iterate.
```

The obra/superpowers `writing-skills` skill reports this from its own tests: with a workflow in the description, agents followed the summary instead of the body.
A description answers "when", and the body answers "how".
"Use when asked to write or reword a commit message" is a situation.
"Stages the files, writes the message, commits" is a procedure, even with "use when" in front.

**Check it against its neighbours.**
Put the description next to those of the other skills that will be installed with it.
For each pair, name a request that would fit both.
If you can, one of the two needs a sharper boundary.

Write five requests that should trigger the skill and five near misses that should not; keep them for [testing.md](testing.md).

## The body

`SKILL.md` is read in full every time the skill triggers.
Make it the part every use needs: what to do first, the rules, the choices, and a table that says which reference to read when.

- **Write what the agent lacks.**
  Do not explain what a linter is, or how to run a command.
  Explain the choice the agent gets wrong.
- **Give the reason with the rule.**
  "Read the secret in the recipe, because a top-level read runs for every recipe" survives a case the rule did not foresee.
  A bare "never" does not.
- **Keep strong words for the few places where a mistake is costly.**
  A body full of capitals and "must" has no way left to say what matters.
- **Prefer a default to a menu.**
  "Use `op run`; use `op read` only when the value must be in a file" beats three options without a ranking.
- **Say what the skill does not cover**, where a reader could expect it to.
- **End each procedure with a check** the agent can run: a command, an exit code, a length.
- **Make the common path complete in `SKILL.md`.**
  An agent in a hurry follows the entry file's steps and opens a reference only when a step sends it there.
  Every step of the usual case belongs in that path, in one line each, with the reference for the detail.
  A step that lives only in a reference is a step that is skipped.

## References

- Move material to `references/` when only some uses need it, or when the entry file grows past a few screens.
- Link every reference **from `SKILL.md`**, with a line that says when to read it.
  An agent follows a link it has a reason for.
  A reference reachable only through another reference is often never read, or read in part.
- Give a long reference a table of contents at the top, so a partial read still shows what the file holds.
- One subject per file.
  A reference that every use needs belongs in `SKILL.md`.
- Keep only instruction in the skill directory: no changelog, no license text, no build output.
  Everything in it ships to every user.

`skill-check.py` reports a missing link target, a link that leaves the skill, a file nothing points to, and a reference that only another reference links.

## Scripts

Put a script in the skill when a step is certain and an agent would otherwise retype it.

- A script documents its own use in its first lines, prints errors that say what to do, and exits non-zero on failure.
- It states what it needs (interpreter version, other programs) and fails clearly without them.
- It runs without a prompt.
  An agent's shell usually has no terminal to answer one.
- Ship a test with it.
  A script in a skill runs on machines you never see; a test is the only review it gets there.
- The body says when to run it and how to read its output.
  The script does not replace that.
- **A script that judges prints what it judged from.**
  A verdict with the signals behind it can be doubted; a bare verdict is obeyed.
  Say in its output what the exit code means when a verdict is not a failure of the script.
- **Test it with the lazy input**, not only the careful one: a general word where you expected a specific one, no argument at all, a tiny file.
  That is what an agent gives it.
- **A script that sends a request, installs or writes outside its directory is an actor.**
  It needs the same care as the skill's own rules: check where a request goes before it is sent, never fetch a version called "latest", and never install without the person's yes.
- **A script that prints what it read from a stranger strips what a person cannot see**: control characters, and invisible ones.
  The other hazards of such a script are in [boundaries.md](boundaries.md#what-crosses-its-edges).

## Claims

A skill is believed.
A wrong claim in it is repeated by every agent that loads it.

- **Reproduce before you write.**
  A pitfall you did not see happen is a rumour.
  Run the command, on a version you can name, and write down what happened.
- **Name the version** the skill was checked on, in the frontmatter or the first lines, and re-check when the tool has a new release.
- **Link, do not copy.**
  For a list of options, a default or a limit, point to the tool's document or to the command that prints it (`<tool> --help`, `<tool> config --defaults`).
  Copy a fact only when the skill's advice depends on it, and say where it came from.
- **Say what you could not check**, for example "not tested on macOS".
  An honest gap is useful; a guess written as a fact is a trap.
- **Do not cite a number without a source.**
  "Most skills" and "a study found" are not sources.
- **Keep what a run printed**, for every claim that rests on it.
  A result that was read from a shortened line, or remembered, is the kind that turns out wrong.
- **Name what the text came from.**
  If a part derives from another skill or from a tool's documents, check its licence and credit it in the skill's sources ([port.md](port.md#7-credit-what-it-came-from)).

## Words that travel

A skill is installed on machines and agents its author never used.

- **Describe the action, not one agent's tool name**, in the main text: "search the repository for the failing test", not the name of one product's search tool.
  Tool names differ between agents.
  Where a name is needed, put it in a short note that says which agent it is for.
- **Keep one person's setup out**: a private command-line tool, a home path, a skill that exists only on one machine.
  Point to the tool's public install and commands.
- **Fields that only some agents read** (permission and invocation switches, for example) are ignored elsewhere.
  Do not make the skill's safety depend on one.
  The field lists are linked in [sources.md](sources.md).
- **State requirements** the skill cannot work without, in the `compatibility` field.

## Versions

Give a skill a version in its metadata, and raise it when any file in the skill directory changes.

| Raise | When |
| --- | --- |
| Patch | Wording, a typo, a clearer example; nothing the skill does or triggers on changes |
| Minor | A new reference, a new case covered, a sharper boundary that drops no existing use |
| Major | The description triggers on different requests, a workflow is replaced, something users relied on is removed |

A changed description is at least a minor change, and a major one when requests that used to trigger no longer do.
Record each version in a changelog outside the skill directory.
In a project that has none, propose the entry with the change; do not start a changelog file unasked.

Do not write fields that an installer adds, and do not edit a lock file by hand.

## Revising a skill

1. **Find where it comes from.**
   If a lock file lists it, it is an installed copy ([audit.md](audit.md#origin)).
   Change it in its source repository, or propose the change there.
   An edit in place is lost at the next restore.
2. Read the whole skill before changing a part.
   A fix in one file can contradict another.
3. Change it, and remove what the change makes untrue elsewhere.
4. Raise the version and add the changelog entry.
5. Run `scripts/skill-check.py`, then the eval scenario that covers the changed part.
6. If the skill is also installed for the person, update that copy through the installer, not by editing it.

## Before you call it done

- [ ] It passed [decide.md](decide.md), and the survey found no skill that already does this.
- [ ] The description says when and, where a neighbour exists, when not.
      It holds no workflow.
- [ ] Every reference is linked from `SKILL.md` with a "read it when".
- [ ] Every claim was reproduced on the version the skill names.
- [ ] Nothing in it works on one machine only.
- [ ] The usual case can be done from `SKILL.md` alone.
- [ ] Its questions and its edges are settled: [boundaries.md](boundaries.md).
      Each question says what happens when nobody answers, and each claim the skill makes about itself is true of its scripts.
- [ ] `scripts/skill-check.py` reports no error and no warning; each hint was read.
- [ ] One scenario ran in a fresh session, with and without the skill, and the difference is written down.
- [ ] The version is raised and the change is recorded.
