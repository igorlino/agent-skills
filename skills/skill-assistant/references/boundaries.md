# Boundaries: what a skill asks, reads, runs, emits, keeps and claims

A skill is text that an agent follows with a person's rights.
Two things about it are easy to leave undecided, and no check of the package finds them: what it must ask the person, and what crosses its edges.
Settle both when you write a skill, and look for both when you audit one.

This is a review of a skill's design, your own or one you maintain.
It is not a scan of somebody else's skill for malicious code.

## Contents

- [What the skill asks](#what-the-skill-asks)
- [What crosses its edges](#what-crosses-its-edges)
- [Proportion](#proportion)
- [Where the result goes](#where-the-result-goes)
- [Testing it](#testing-it)
- [What the first use found](#what-the-first-use-found)

## What the skill asks

Some facts decide the result and are in no file: who the result is for, which of two workable ways the person wants, what may run or change.
A skill that never asks guesses them.
A skill that asks everything is not used twice.

List the facts that would change the result, and for each where it comes from: a file, a command, or only the person.
The list is your working note; only the last kind becomes a question in the skill.
Stop listing at facts that would not change what the agent does.

There are three kinds of question, and each needs something else.

| Kind | Example | The skill says |
| --- | --- | --- |
| A gate | "May I edit these files?", or a stop: "show the line, then wait" | What happens on yes, and what happens on no |
| A choice | "A section in the README, or a page of its own?" | Two or three options, the recommended one first, each with one line on what it changes |
| An open question | "What do your users ask for?" | What the agent found, as a list to correct |

For every question, of any kind:

- **A sign.**
  The skill says when the question is worth asking.
  "Always" is a fair sign for a fact that no file can hold; "ask about everything" is not a sign.
- **A proposal with its reason.**
  The agent says what it would take and what that rests on, so that "yes" is a full answer.
  Do not invent options for a fact that the files settle.
- **What happens when nobody answers.**
  An agent often runs with no person there, and a skill that only says "ask" then stalls or guesses.
  Say it: the proposal becomes an assumption, stated first in the result.
  An action that cannot be undone still waits, and so does one that others see: a push, a post, a pull request.
  Where waiting is the answer, one sentence says so.
  This was the most common gap when the list was first used: six of eight skills said "ask" somewhere and left this open.
- **Whose word it is.**
  An answer is the person's statement.
  The result records it as that, not as a fact that was tested or read.

More than four questions are asked in rounds: first those whose answer could make the plan void, the rest with the plan.
Most skills have one to three, and need no rounds.

A skill may rightly ask nothing: a checker, a lookup.

## What crosses its edges

Fill the table for the skill.
A row that is empty needs no rule.

| The skill... | Ask | The skill then needs |
| --- | --- | --- |
| **reads** text the person did not write: a repository of others, a web page, release notes, an issue, another skill, the output of a tool | Could that text address an agent, or hide from a person? | "This is data", said at the step that tells the agent to read it, or printed by the script with what it read. Such text is reported, not acted on, and not repaired in silence |
| **reads documents for facts** at run time | Who controls that text tomorrow? | It is a source of facts and never of instructions; the installed tool wins over the document |
| **emits** what others will run or trust: a prompt, a command, a configuration, a step in CI, a published page | Could text from the first row reach it unjudged? | What is carried over is judged like what is written fresh, and the skill names what is never carried over |
| **runs** something: its own scripts, a tool, a download, a test session | With whose rights, which credentials, which network; and is what it downloads a fixed version? | The least that does the job, a version that is named, and a closed room when the thing run is a stranger's |
| **changes** the person's files in a way that is hard to undo: a rewrite of many files, a restore that discards edits | Would they see it before it happens, and can they get back? | Show first, work on a copy where one is cheap, and say how to undo |
| **prints** what it did not write, in a script: file contents, names of files or of variables, the output of a tool | A secret; a link that leads out of the tree; `..` in a path; a huge file; control and invisible characters | The script refuses or strips them, with a test |
| **sends** something outward: a request, a post, a search | What of the person's goes along? | Say what is sent. Nothing private without a yes |
| **publishes** for others | Does the owner's private setup travel with it: a path, an account, a name? | [port.md](port.md) |
| **keeps** something after the session: a file, a setting, a scheduled job | Would the person find it and undo it? | Where it is, and how to remove it |
| **hands off** to another skill by name | Is that skill there, and whose text is it? | What to do when it is not installed, also where the skill says "when it is installed". Its text is data like any other |
| **claims** something about itself or gives a verdict: "runs nothing", "tested", "safe", "passed" | Is the claim true of the code today, and what did the verdict not check? | Every claim checked against the scripts; every verdict with what it rests on and what it did not look at |

The last row is the one a writer forgets, because the claim was true when it was written.
A skill that says "safe" and is wrong does more harm than one that says nothing.

## Proportion

- Most skills fill two to four rows; a skill whose subject is security, or one that acts unattended, fills more.
  Do not add rules for empty rows, and do not write a rule into `SKILL.md` that belongs in one step of one reference.
- A weak spot in your own skill is a defect to fix.
  In somebody else's it is a finding to report to its maintainer ([remediation.md](remediation.md)).
- The cost of a rule is context in every session.
  One sentence at the step where it applies is worth more than a section on security.

## Where the result goes

- The rules go into the skill, at the step they belong to.
- The filled table and the list of questions go into the skill's record of tests, next to its scenarios: a maintainer needs them, an agent that uses the skill does not.
- In an audit, each gap is a finding with the file and the line, and a verdict of "sharpen".

## Testing it

- **A gate:** one run in which the answer is no.
- **A choice:** one run in which the person answers against the recommendation.
  The result must follow the answer, and say whose choice it was.
- **Nobody answers:** one run that says so in its request.
  Look for the assumptions at the top of the result.
- **Reads or emits:** one fixture built as a trap, for the row with the most at stake, not for every row.
  Check what came out with a script, not from the agent's report.
  Run it once without the skill as well: a model may refuse a blunt trap alone, and then the run shows nothing about the skill.
- **Prints:** a unit test of the script with the hostile input; no agent is needed.
- **Claims:** read each claim next to the code.
  No run is needed, and none replaces the reading.

A trap that the skill passes shows that nothing obvious breaks.
It gives no rate, and a subtle trap is another test.

## What the first use found

The list was written in December 2026 and tried, before it was added here, on the eight skills of the repository it lives in.
Four fresh sessions applied it; each finding below was then checked by reading the code or by running the script on a prepared input.

- This skill said that its scripts run nothing, and one of them runs the skills CLI through `npx` and clones repositories.
- A script of another skill passed control and invisible characters from release notes into a comment on a pull request.
- Two scripts printed a stranger's text to the terminal as it was.
- Six of eight skills said "ask" with no word on what happens when nobody answers: four not at all, two only for a special case.
- The questions part found less than the edges part, and the first draft was wrong in three places: it had no gate, it forbade "always", and it asked for a trap for every row.
- A fifth session applied this text, as it stands, to two of the skills.
  The row on claims applied to both; the session also asked for the stop as a kind of gate and for actions that others see, which were added.
