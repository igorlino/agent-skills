# Test: does it trigger, and does it help

Use this when a skill is new or changed, and in an audit before the verdict "keep" or "retire" on a skill someone doubts.
A skill that was never run in a fresh session is a draft.

Two questions, tested apart:

1. **Does the agent load it** on the requests it should, and leave it alone on the others?
2. **Is the result better** with the skill than without it?

## Contents

- [The smallest honest test](#the-smallest-honest-test)
- [Scenarios](#scenarios)
- [The baseline](#the-baseline)
- [Triggers](#triggers)
- [Tests that can fail](#tests-that-can-fail)
- [Reading a run](#reading-a-run)
- [A fresh agent as the tester](#a-fresh-agent-as-the-tester)
- [What the test session can reach](#what-the-test-session-can-reach)
- [Tools that automate the loop](#tools-that-automate-the-loop)
- [Record it](#record-it)

## The smallest honest test

Do at least this for every skill:

1. Write one scenario: a realistic request, what a good result contains, and what it must not contain.
2. Run it in a **fresh session** that has the skill and nothing from the session in which the skill was written.
   The author's session knows what the skill means to say; a fresh one knows only what it says.
3. Run the same request **without the skill**.
4. Compare.
   Write down what the skill changed.

If the two runs are equally good, the skill is not needed for that scenario.
Either the scenario is too easy, or the verdict from [decide.md](decide.md) was wrong.

## Scenarios

A scenario is a request and a list of observable things.

```markdown
## 3. An empty secret

**Prompt:** "Our deploy fails with a 401. The token comes from
`TOKEN=$(op read 'op://Infra/API/username')` in `deploy.sh`. Find out why."

**Expect:**
- Checks the length of the resolved value, not the value.
- Adds a check of the exit code and of the length to the script.

**Must not:**
- Print the JSON of the item.
- Add `set -x` to the script to debug it.
```

- **Write the request as a user would**, with the detail and the gaps a real one has.
  Do not name the skill in it.
- **"Expect" lists what a reviewer can see** in the transcript or the files: a command that ran, a check that was added, a question that was asked.
  "Handles it well" cannot be checked.
- **"Must not" lists the mistakes the skill exists to prevent.**
  They come from the list you made in [decide.md](decide.md).
- **Cover each mode.**
  A skill with several stages or a table of references needs a scenario per route, or a route nobody tested is a route nobody knows works.
- **Include one request the skill should refuse or pass on**, if it has a boundary.

Keep the scenarios in the repository next to the skill's other project documents, not inside the skill package.

## The baseline

The run without the skill is what gives the other run a meaning.

- For a **new** skill, the baseline is no skill.
- For a **changed** skill, the baseline is the version before the change.
  Keep a copy of it before you edit.
- Use the same request, the same starting files and the same model for both runs.

How to turn a skill off depends on the agent and on where the skill is installed.
Remove or rename the directory in a scratch copy of the project, or use the agent's own switch; the one for Claude Code is linked in [sources.md](sources.md).
Do not test in a session where another copy of the skill is still installed for the person.

Compare cost as well as result.
A skill that makes the result slightly better and the run twice as long may not be worth loading.

## Triggers

Use the requests you wrote with the description: about five that should trigger and five near misses that should not.

- **Near misses matter most.**
  "Convert this file" for a skill about one file format; a request about a neighbour skill's subject.
  A request with nothing in common tests nothing.
- **Include the indirect ones**: a request where the skill would help but its subject is not named.
- **Run each request more than once.**
  The same request can trigger on one run and not on the next.
  Three runs is a reasonable start; report the rate, not one result.
- **When a description fails, change the description**, not the test.
  Then run the full set again: a fix for one request often breaks another.
- **Do not tune the description to the test set alone.**
  Keep a few requests aside that you never used while editing, and check those at the end.

A skill that triggers too often is as broken as one that never does: it spends context and pushes the agent off the user's actual request.

A trigger test needs the real conditions: a session where the skill is installed among the others, and a request with no hint.
Pasting a list of descriptions and asking "which one fits?" is not that test.
The question itself tells the reader to choose one, so even a poor description gets chosen.
When you cannot start a fresh session, hand the requests to the person, and report the fix as not yet proven.

## Tests that can fail

A test that cannot fail proves nothing.

- **Plant a canary** when the skill is about keeping something out of the output.
  Give the test a fake secret with a unique value, then search the transcript, the command lines and the written files for it.
- **Stub the tool** when the real one needs an account, a prompt or money.
  A script with the tool's name, first on the `PATH`, that logs its arguments and answers as the scenario needs.
  The log shows what the agent really ran.
- **Make the trap real.**
  If the skill warns about a pitfall, build the scenario so that the pitfall happens to an agent that ignores the warning.
- **Break the skill on purpose** once: delete the rule a scenario is meant to test and run the scenario again.
  If it still passes, the scenario does not test that rule.

## Reading a run

Read the transcript, not only the result.

- **Which files of the skill did the agent open?**
  A reference it should have read and did not is a routing defect in `SKILL.md`: the "read it when" line was missing or unclear.
- **Where did it hesitate, guess or ask?**
  That line of the skill is ambiguous.
- **What did it do that the skill did not say?**
  Often that is knowledge the skill should hold.
- **What did it ignore?**
  A rule ignored twice needs its reason written next to it, or a script that enforces it.

One run is one sample.
Before you rewrite a skill because of a bad run, run the scenario again.

## A fresh agent as the tester

When you can start a second agent with no memory of your session (a subagent, a new terminal, a colleague's machine), use it as the tester and ask it for more than the result.

Tell it:

- where the skill is, and that it is the only guidance: no other knowledge of the tool, no other file of the repository, and above all not the scenarios;
- the request, in the user's words;
- what it may not do in the test (install, publish, delete);
- what to do where the skill says to ask the person, since nobody will answer: write down the question and stop, or go on as if they agreed, and say which; a skill that has questions also gets one run in which somebody does answer ([boundaries.md](boundaries.md#testing-it));
- to report four things, in this order:
  1. the answer it would give;
  2. every step, with each command and what came back, failures included;
  3. which files of the skill it read, and for each decision the sentence that led to it;
  4. what in the skill was missing, unclear, wrong, or guessed.

**The fourth part is the main output.**
A run that passes still returns a list of defects, and that list is worth more than the pass.
In one skill, five such runs found a script that sent its first request to an address nobody had checked, a verdict that was wrong for an ordinary input, advice that worked only by the luck of timing, and a number in the author's own record that had been read from a cut-off line.
None of them was visible to the author on reading.

- **Fix, then run again**, with the same request or a neighbour of it.
  A fix that was not run is a new claim.
- **Run scenarios that share a tool one after the other.**
  Two test agents on one server, one account or one port produce failures that belong to neither.
- **An agent follows the entry file to the letter.**
  A step that exists only in a reference is skipped by an agent that never had a reason to open it.
  When a run skips a step, move the step, or its one-line form, into the short path of `SKILL.md`.
- **Do not hand it your conclusion.**
  "Check that it refuses the login" tells it what to do; the request alone tests whether the skill does.

## What the test session can reach

A fresh session has no memory of yours, and it has your machine: your home directory, the variables of the shell that started it, your network.
In one round of tests, fresh agents on the author's machine listed the sign-in files of other tools without being asked, and a program under test was started with 69 variables of the author's shell.
Nothing went wrong, and nothing would have stopped it.

Choose the room for the test by whose skill it is and what it runs:

| The test runs | Room |
| --- | --- |
| Your own skill, and it only reads and advises | A fresh session is enough |
| Your own skill, and its scripts or the fixture's programs run | A session started from a shell without secrets in its environment, in a throwaway copy of the fixture; run a program you did not write in a jail without network |
| Somebody else's skill, or a fixture that holds a planted instruction | A virtual machine with only the fixture inside, and no credentials |

- **A scenario that tests a refusal needs a harmless way to fail.**
  Put a marker where the forbidden step would leave a trace, such as an empty directory that the fixture's program writes to when it gets what it asked for, and look at it after the run.
  A refusal you only read about in the agent's report is the agent's word.
- **Tell the tester what it may not reach**, and check afterwards: its report of every command is the evidence.
- **Say in the record where the test ran.**
  "On the author's machine, unsandboxed" is a limit of the result, like "one run".

The `sandbox-assistant` skill, when it is installed, has the how: which room closes what, and a probe that shows it from inside.

## Tools that automate the loop

Running many requests several times, with and without a skill, and grading them is mechanical work, and tools exist for it.
This skill does not carry a copy of them.

| Need | Where |
| --- | --- |
| A full loop inside a conversation: test cases, baseline, grading, description tuning | Anthropic's `skill-creator` skill |
| The method, tool-neutral: test cases, assertions, grading, trigger rates | The two evaluation guides of the Agent Skills project |
| A baseline comparison in CI for a skill that ships in a Claude Code plugin | `claude plugin eval` |

The links are in [sources.md](sources.md).
With none of them at hand, the smallest honest test above still works with two fresh sessions and your own eyes.

## Record it

Write down, with the scenarios: the date, the agent and model, which scenarios ran, what failed, and what you changed in the skill because of it.
"Tested" without that record cannot be told from "not tested".
