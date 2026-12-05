# Port: a skill moves to another home

Use this when a skill changes its home or its readers: from a private repository to a public one, from one project to another, from a copy bundled with a tool to one that is installed, from one person to a team.

A port is not a copy.
The new home has other readers, other machines and other rules, and the skill was written without them in mind.
Expect the port to change the skill's shape, its name and some of its claims, and expect that it may end without a publication.

## Contents

- [The path](#the-path)
- [1. Read the source and list three things](#1-read-the-source-and-list-three-things)
- [2. Decide again, for the new readers](#2-decide-again-for-the-new-readers)
- [3. Choose where it ends](#3-choose-where-it-ends)
- [4. Shape it](#4-shape-it)
- [5. Move the private parts, do not delete them](#5-move-the-private-parts-do-not-delete-them)
- [6. Verify every claim again](#6-verify-every-claim-again)
- [7. Credit what it came from](#7-credit-what-it-came-from)
- [8. Read the directory's audit](#8-read-the-directorys-audit)
- [9. Switch the consumers](#9-switch-the-consumers)
- [10. Record it](#10-record-it)

## The path

A port walks the other stages in a fixed order, with four steps of its own.

| Step | Stage |
| --- | --- |
| 1. Read the source | This file |
| 2. Decide again | [decide.md](decide.md) |
| Survey, in full | [survey.md](survey.md) |
| Read the rules of the new home | Its instruction file and its checks |
| 3. Choose where it ends | This file |
| 4. Shape it, then show the plan | This file |
| 5 to 7. Move, verify, credit | This file, with [writing.md](writing.md#claims) |
| Test in a fresh session | [testing.md](testing.md) |
| Check | `scripts/skill-check.py` |
| 8 to 10. Audit findings, consumers, record | This file |

Show the plan after step 4 and wait for a yes.
The steps after it change files in two or more repositories.

The plan holds:

- where the port ends, as a verdict (publish, merge, install instead, contribute, keep private), and the endings that were rejected, each with its reason;
- the name and the version in the new home;
- what is in, what is out, what is shortened and what is added;
- the acceptance scenario;
- each private part and where it goes;
- the claims to check again, with the ones that already look wrong;
- every file the change touches: the consumers to switch, and in the new home the skill and whatever its rules ask for with it (a catalog, a changelog, scenarios, manifests);
- what you could not find out, and what only the owner can answer, with "may this be published, and by whom" first.

The run without the skill, the fresh-session test and the look at the scanner's view of your own skill come after the yes.
Say in the plan that they are not done.

Until the skill has a directory in the new home, keep the record of decisions with the plan itself.

Read the rules of the repository that will hold the skill before the plan: its instruction file, its checks, what it asks of a new skill, and how its other skills are named and versioned.
They are part of what "published" costs.

## 1. Read the source and list three things

Read the whole skill and its references.
Of scripts and other code, read what the skill's text says about them, and in each file what it imports and what it offers; step 6 builds and runs the rest.

When the skill exists in more than one place (sibling repositories, an installed copy), compare the copies first.
The base is the copy that the owner names as the source.
A copy that differs from it is a question for the plan, not a second source: an installed copy that matches a sibling shows only which one was installed last.

Find out **who owns the source**: the account or the organization of its repository, the authors of its commits, its licence file.
If that is not the owner of the new home, only the source's owner can agree to the publication, and the plan asks first of all for that.

Then write three lists; the rest of the port works through them.

- **What it claims.**
  Every fact, limit, command and pitfall.
  Each one is re-checked in step 6.
  Mark the ones that look wrong while you read ("suspect, not run"): a file that the text names and that is missing, code that does not do what its comment says, a number with no source.
  They belong in the plan.
- **What it assumes.**
  A command of the owner's own tooling, a home path, an account, a machine, another skill that exists only there.
  Each one is moved in step 5.
- **Who uses it.**
  Every place that ships, installs, names or tests it: an installer's list, a count in a help text, a test, a line in an instruction file, a copy installed on a machine, a skill store of a sandbox or a container, a sibling repository that carries the same skill.
  Search each repository and the home directory for the skill's name, then for the number of skills that the places which count them state.
  Then read the installer and the checks: code that loops over the directory of skills holds neither the name nor the number, and still changes when a skill leaves.
  Each one is switched in step 9.

## 2. Decide again, for the new readers

The source skill passed [decide.md](decide.md) for its owner.
Ask the same questions for a stranger, and one more:

**What job does an agent finish with this skill alone?**

Name the job from the first sign of the problem to the result, not the tool.
"Read a page that blocks a plain fetch" is a job; "use the browser's tools" is a part of one.
A skill that covers a part leaves the reader to find the rest, and a public reader has nobody to ask.

Write one acceptance scenario now, before any text: a fresh agent, only this skill, a machine with nothing prepared, and the request in a user's words.
The port is finished when that scenario passes without the help of another skill.

## 3. Choose where it ends

Run the full survey first ([survey.md](survey.md)), and look in the tool's own repository before anything else.

| It ends as | When |
| --- | --- |
| Published, reshaped | The job is not covered in public, and the skill can work on a machine it has never seen |
| Merged into another skill | Its subject is a phase or a facet of a capability that has, or should have, one skill |
| Installed from a public source, with a small local rest | A public skill does the job; what remains is the owner's own rules |
| Contributed to another skill | The author of the tool, or of the leading skill, ships one, and yours adds a few true things to it |
| Kept private, and improved there | Its strongest part depends on the owner's tooling, or a public version would have to tell strangers' agents to install or to act |
| Published, hidden from listings | It should be public in quality and in reach by name, but not offered in a directory |

Four questions settle most cases:

1. **Does the tool's author ship a skill for it?**
   If so, the mechanics are theirs.
   Yours has a reason to exist only for what theirs leaves out, and it must still be complete for its own job.
   A skill about a practice has no tool and no author to ask; the question is then whether one public skill already leads on that practice.
   One leads when it covers the job from start to end and the others point to it or repeat it.
   Often none does.
2. **Does the skill's strongest part depend on the owner's setup?**
   A pinned installer, a reviewed image, a wrapper command.
   The public reader gets the weaker generic form of it.
   If nothing is left that is strong, keep it private.
3. **Would the public version make an agent install something, or act on the outside world?**
   That includes a skill which teaches how to build such a thing, when following it makes the agent install test tooling or write into other repositories.
   Then it needs consent rules, pinned versions and a safer default than the private one had ([decide.md](decide.md#skills-that-act-on-the-outside-world)).
4. **How will a directory's scanner read it?**
   Look now at what it says about two or three public skills on the subject; the command is in step 8.
   A subject that is flagged by nature (credentials, browsing, installs) is a reason to read the findings with care, and a reason some owners prefer the hidden form.

Take the endings from the survey's table only after its hand checks.
A count that says "all twelve cover it" was, read by hand, "none does".

A crowded subject is not a reason to cut the skill down to what nobody else has.
That lesson is in [survey.md](survey.md#what-to-conclude-and-what-not-to), and it was learnt in a port: the cut-down version was useless, and the version that covered the whole job was not.

## 4. Shape it

- **The name is new unless the skill is the same.**
  It is the same when it does the same job for the same requests.
  A merged or widened skill gets a name for what it now does; check it ([survey.md](survey.md#the-name)).
  Read a kept name as a stranger: a name that fitted inside one project can promise too much outside it.
  When the two pull apart, keep the name and narrow the description, and put the choice to the owner: a new name costs every consumer a change.
- **The new home starts its own version line.**
  Begin at the first version there when the skill was reshaped, or when its claims are verified for the first time in this port, which is the usual case.
  The first version is what that home's rules or its other new skills use; without either, `0.1.0`.
  Carry the number over only when the files move unchanged.
  Record the source's version either way.
- **Write down each decision with its reason when it is made**: the home, the name, what is in and what is out.
  In one port these changed four times.
  Without the record, the last decision looks like the first idea, and a reviewer cannot tell why the alternatives were dropped.
- **Say what was rejected.**
  "Not a rules-only skill that points to three others, because the reader would have to install them" saves the next author the same detour.

## 5. Move the private parts, do not delete them

Everything on the "assumes" list is true for the owner and false for a stranger.

| Private part | In the ported skill | Where the private fact goes |
| --- | --- | --- |
| A command of the owner's own tooling | The tool's public command, or "look for the machine's own installer first" | The owner's instruction file, or the skill that documents that tooling |
| A pitfall of one machine or platform | Kept, with the platform named, if a stranger can meet it | The same place, if only the owner can |
| A path, an account, a host name | A placeholder | Nowhere: it was never the skill's to hold |
| A trace of where the text or the code came from: the layout of a real project, a team's word for something | A generic form | Nowhere, unless its owner agrees to be named; it is also a hint for step 7 |
| Another skill that exists only there | A boundary that names what it covered | That skill stays where it is |

A fact that is dropped from the skill and written nowhere is lost.
After the port, an agent on the owner's machine loads the public skill and must still learn that this machine has a better way.

## 6. Verify every claim again

Treat every line of the "claims" list as unverified.
The source skill was believed, not tested, and a port is the first time a second reader checks it.

- Run it on a version you can name, and write down what happened ([writing.md](writing.md#claims)).
- **Expect some to be wrong.**
  In two ports, the checks removed numbers that had no source, replaced a file format that the public tool does not write, and reversed a rule about waiting for a page that had been copied from another skill.
- **Keep the output of every run that a claim rests on.**
  A count that was read from a cut-off line was reported wrongly and had to be corrected.
- What you cannot run, mark as read, with the document, or as not checked.
- **Code that the skill ships is a claim.**
  A template must build, and a test that comes with it must pass, on a version you name.
  "Ready to copy" is false while a file it imports is missing.
- **A judgment is not verified by a run.**
  "Exit with 0 when there was nothing to do" is a choice.
  Keep it as a choice with its reason, or build the small case that shows what goes wrong without it.

## 7. Credit what it came from

Find out where the source skill's text came from.
Private skills are often built from a public one, from a tool's documents, or from another person's notes.

- **Check who may publish it.**
  The source repository can belong to another person, account or employer than the new home.
  Only its owner can say yes, and the plan must ask.
- **Check the licence** of anything the text derives from, before it is published under yours.
- **Name the origin** in the skill's sources: the tool, its authors, the licence, and that they ship a skill of their own if they do.
- **Rewrite from your own runs.**
  A table that was copied is a table that nobody re-checked.
  Tool names and arguments belong to the tool and stay; the judgments around them must be yours.

## 8. Read the directory's audit

A public directory may scan every skill it lists and show the result to everyone who looks at it.
For skills.sh, the command that shows a skill also prints the findings:

```bash
npx skills use <owner/repo>@<skill>
```

Do this for two or three public skills on your subject before you publish, and for your own afterwards.

- **Expect a finding.**
  A skill that runs commands, reads outside text or names a package is flagged for it.
  A clean result is not available for every subject.
- **Read it as a review, not as noise.**
  One finding of this kind was right: a reference printed a secret that the skill's own rule said never to print.
  The scanner read the whole skill; its author had not, lately.
- **What was seen to raise a finding**, each in a real skill: a credential typed into a command or a tool call in an example; a setting that turns a tool's safety switch off; an instruction to install another skill or package; a remote address that the agent is told to load; text from outside that the agent reads; changes to a project's automation.
- **What lowers it honestly**: examples without credentials, a pinned version in place of "latest", the agent asking before it installs, safety switches left on.
  Do not reword a real risk until the scanner misses it.

The summary names each scanner that has a finding; more than one exists, and each has its own page.
When the command finds no skill under the name that the search printed, read the copy that the survey saved.

To publish a skill without offering it in listings, the skills CLI has `metadata.internal`; what it does and does not do is in [sources.md](sources.md).

## 9. Switch the consumers

Work through the "who uses it" list.
The port is not done while the old copy is still shipped somewhere.

1. **Replace the copy by an install** from the new home, in every place that bundled it.
   Keep one source ([remediation.md](remediation.md#duplicate-names)).
2. **Follow every mention**: an installer's list of names, a number of bundled skills in a help text or a test, a path in a registry, a line in an instruction file.
   Search for the old name; a count has no name, so search for the number too.
3. **Carry over what the bundle did.**
   If the old skill was installed only with an optional component, the new one must be optional in the same way.
4. **Remove the old installed copies.**
   An installer that stops shipping a skill does not remove the copy it installed last month.
   That copy keeps triggering, next to the new one.
   Compare it with the source before you delete it, in case somebody edited it.
5. **Check for a clash that the old name caused.**
   A skill named like one of the agent's own commands replaced that command ([sources.md](sources.md)); removing the skill gives it back, and the new name must not take another.
6. **Move the private facts** from step 5 to their new place in the same change.

Then run the consumers' own checks, and install once for real on a machine.

## 10. Record it

In the new home, next to the skill:

- what changed against the source, and why: the numbers that were dropped, the rules that were corrected, what was added;
- the survey;
- which scenarios ran in a fresh session, and what they changed;
- **one list of everything that was not verified**, in a place where it is tracked and can be ticked off: an issue, not a sentence in a pull request.

In the old home: that the skill moved, where to, and at which version.
