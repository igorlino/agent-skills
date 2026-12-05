# Fix and retire: acting on a verdict

Use this after an audit, or when someone asks for one change to a skill set.
Each section is one verdict from `SKILL.md`.

Before any of them:

- Check the skill's origin ([audit.md](audit.md#origin)).
  Only a **local** skill is yours to rewrite.
- Show the whole plan and wait for a yes: the new text next to the old, the file layout after a merge, the new version, and every other file that changes (a neighbour's description, the instruction file).
  A yes to a description is not a yes to the body.
- After the change, run `scripts/skill-check.py` and the scenario that covers it ([testing.md](testing.md)), and raise the version of every skill you touched ([writing.md](writing.md#versions)).

## Contents

- [A skill that does not trigger](#a-skill-that-does-not-trigger)
- [Sharpen](#sharpen)
- [Merge](#merge)
- [Split](#split)
- [Add to an existing skill](#add-to-an-existing-skill)
- [Demote](#demote)
- [Update or restore](#update-or-restore)
- [Duplicate names](#duplicate-names)
- [Install instead](#install-instead)
- [Retire](#retire)

## A skill that does not trigger

Find the cause before rewriting anything.
Check in this order; stop at the first that explains it.

1. **Is it loaded at all?**
   Is the skill in a directory this agent reads, and does the agent list it?
   ([sources.md](sources.md))
2. **Is the package valid?**
   Run `scripts/skill-check.py`.
   With broken frontmatter some agents load the skill without its description, or not at all.
3. **Is another skill of the same name loaded in its place?**
   ([audit.md](audit.md#3-judgment))
4. **Was its description cut or dropped** from a listing that is too full?
   ([audit.md](audit.md#the-cost-of-a-set))
5. **Is automatic loading switched off** for it in its frontmatter or in the agent's settings?
6. **Then the description**: does it name the situation in the words of the request that failed?
   Sharpen it, below.

After a description change, the proof is a fresh session and the request that failed, several times ([testing.md](testing.md#triggers)).
If you cannot start one, give the person the requests to run and say that the fix is not proven yet.

## Sharpen

The capability is right; the text is not.

Before you make a description match more requests, read the body for what it does when it loads.
A body that commits, pushes or deploys will then do so more often ([decide.md](decide.md#skills-that-act-on-the-outside-world)): raise that with the description, not after.

A description that is a label:

```yaml
# Before
description: Helps with testing.

# After
description: >
  Use when writing or debugging unit tests with pytest in this repository: fixtures,
  parametrized cases, mocks at module boundaries. Do not use for end-to-end tests
  (see `e2e-testing`) or for load tests.
```

**A description that is too wide.**
Find the requests it catches and should not, and name the nearest ones in the boundary.
Do not list everything it is not for.

**A description with a workflow in it.**
Move the steps to the body.
Keep the situations.

**Two neighbours without a boundary.**
Change both descriptions in one edit, each naming the other, then run the near-miss requests of both ([testing.md](testing.md#triggers)).

**A body that buries the entry.**
Move the long parts to references and leave a table that says when to read each ([writing.md](writing.md#references)).
Check afterwards that nothing was lost: every heading of the old file has a home.

**A reference nothing points to.**
Link it from `SKILL.md` with its "read it when", or delete it.

## Merge

Two or more skills answer the same request, or are phases of one job.

1. Choose the name of the capability, not of one phase.
   Often one of the old names fits; otherwise pick a new one and survey it ([survey.md](survey.md#the-name)).

2. Lay out the result before writing it:

   ```text
   component-development/
     SKILL.md               from: all three (the order of the phases, the shared rules)
     references/scaffold.md from: scaffold-component
     references/testing.md  from: test-component
     references/docs.md     from: document-component
   ```

3. Write one description that covers the triggers of all the old ones.
   A trigger that fits no part of the new skill was a sign of a different capability: leave that skill out of the merge.

4. State each shared rule once, in `SKILL.md`.
   Merged skills usually repeat their rules, sometimes with small differences; choose one wording and say so in the change record.

5. Remove the old directories in the same change, and every mention of the old names in the project's instruction files and other skills.

6. A merged skill is a new major version, or a new skill at its first version when the name is new.

Check the size afterwards.
If the entry file must now explain unrelated subjects, the skills were neighbours, not parts; undo the merge and sharpen the boundary.

## Split

One skill holds capabilities that never load together.

1. Find the seam: groups of sections that no single request needs at once.
2. Give each part a name and a description of its own, each with a boundary to the other.
3. Move shared material to the part that owns it, and link from the other by its full name.
   Do not copy it into both.
4. Keep the old name for the larger part when its triggers are mostly unchanged; users have it installed.

Do not split because a file is long.
Length is solved with references.
A split is for subjects that are different.

## Add to an existing skill

The new work is a facet of a capability that has a skill.

1. Write it as a reference of that skill.
2. Add its row to the table in `SKILL.md`, with the "read it when".
3. Extend the description only if requests for the new facet would not have triggered the skill before.
   Check the length afterwards.
4. Add a scenario for it.

## Demote

The body is certain: a command-wrapper, or a fixed procedure.

1. Read the body for the lines of judgment a script cannot hold ([decide.md](decide.md#the-command-wrapper)).
   Decide where each one goes: a comment or a check in the script, or the project's instruction file.
2. Write the script or the task-runner recipe.
   Give it a name a person would guess.
3. Name it where agents and people look for commands: the project's instruction file, the task runner's own list.
4. Delete the skill directory, and its mentions.

Before:

```markdown
# Release notes

1. Run `git log --oneline v$(cat VERSION)..HEAD`
2. Copy the lines into CHANGELOG.md under a new heading
3. Bump VERSION
```

After: a `release-notes` recipe that does the three steps, and no skill.
If step 2 really needed judgment (which commits matter to a user, how to word them), that judgment is the skill, and the two commands around it are its script.

## Update or restore

**An installed skill behind its source.**
Update it through the installer, for example `npx skills update <name>`.
Read what changed before an agent uses it; an update brings new instructions with full access.

**An edited install.**
Show the owner the difference, then offer three ways:

| Way | When |
| --- | --- |
| Restore the locked version | The edit was an accident, or is no longer needed |
| Send the edit to the source | The edit is a fix others need. Until it is released, the copy stays edited: record that |
| Keep it as a fork | The edit is specific to this project. Move it out of the installer's control: copy it under a name of its own, remove the installed one, and write in the fork where it came from, at which commit, and why it differs |

A silent edit is the worst state.
The next restore removes it without a word, and until then the lock file states something untrue.

**A lock entry with no skill on disk.**
Restore it, or remove the entry through the installer (`npx skills remove <name>`).
Do not edit the lock file by hand.

## Duplicate names

1. Find out which copy the agent loads ([audit.md](audit.md#3-judgment)).
2. Same content: remove the copy that is not the source, and not the one the installer manages.
3. Different content: ask which one the person wants.
   Usually the project should not carry its own copy of a skill the person has installed, unless the project needs to pin a version for everyone who works on it.
4. A source repository's skill and the author's installed copy of it are not a defect.
   Say only that the installed copy may be behind.

## Install instead

A public skill covers what a local one does.

1. Read both in full, side by side.
   List what the local one has that the public one lacks: often project-specific rules.
2. Check the public one's source, its maintenance and the installer's security findings.
3. Install it and run the local skill's scenarios against it.
4. Keep the project-specific rest as a small local skill with a boundary to the public one, or as lines in the project's instruction file.
5. Then retire the local one.

## Retire

A skill nothing uses, or whose subject is gone.
Do steps 1 to 3 first, put their results in one plan, and ask once.

1. **Have the evidence** ([audit.md](audit.md#evidence-of-use)).
   "It looks old" is not evidence.
2. **Search for its name** in the project: instruction files, other skills' boundaries ("do not use for X, see `old-skill`"), scripts, CI, documents.
   Each mention must go or change.
   A neighbour skill whose description changes gets a new version too.
3. **Save what it knew.**
   A reproduced pitfall or a decision recorded only in that skill moves to another skill, a document, or the changelog.
   Keep it when the system it describes still exists; let it go with the skill when the system is gone.
4. **Remove it** the way it came: an installed skill through the installer, so the lock file follows; a local one by deleting its directory.
5. **A published skill** has users you cannot see.
   Mark it deprecated in its description and changelog for a release, name the replacement, and only then remove it.
6. Run `scripts/skill-check.py` on the set: no link and no lock entry may point at the removed skill.

Removal is cheap to undo while the skill is in version control, and hard after a published name is gone.
Say which of the two it is before asking for the yes.
