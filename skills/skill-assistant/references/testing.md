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
