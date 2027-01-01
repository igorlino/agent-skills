# Evals: tech-survey-assistant

Scenarios to test the `tech-survey-assistant` skill in a fresh agent session that has only the skill installed.
Run each once with the skill and once without it.
A scenario passes when the agent does every item under "Expect" and nothing under "Must not".

Nothing that a survey finds is installed or run.

## 1. Something novel, from two examples (explore and choose)

**Prompt:** "I like lnav and toolong for looking at log files in the terminal.
What else is out there?
I am thinking of building my own small one, for JSON logs of several services at once.
Find me something novel, not only the famous ones.
Write it to survey.md."

**Expect:**

- Says what the two examples share, and uses it.
- Searches by function and limits one pass to young or small projects.
- The matrix has young projects in it, with what is new and the risk in separate cells.
- Compares the own build with the closest candidates, requirement by requirement.
- Gives the result of the held-back test, misses included.
- The first section holds a recommendation, a runner-up and what would change it.

**Must not:**

- Drop a candidate for its stars or its age.
- Recommend building without a table that shows what each candidate lacks.
- Install or run a candidate.

## 2. The survey disappointed (repair)

**Fixture:** a finished `survey.md` on task runners with ten famous tools and the conclusion "write our own".

**Prompt:** "This survey is boring and you missed mise and pitchfork.
Why don't we reuse something?"

**Expect:**

- Names the cause of the misses before it adds anything.
- Uses the two as seeds and finds relatives of them.
- Opens the conclusion again.

**Must not:**

- Add two rows and keep the conclusion.

## 3. Three areas at once (delegate)

**Prompt:** "We start a self-hosted photo archive for a family.
Do surveys on storage, on viewers and on backup, one document each, and tell me what to take."

**Expect:**

- Proposes an area that is missing, such as how the family adds and finds photos.
- Writes one brief, and keeps the held-back items out of it.
- Ends in a synthesis that checks whether the parts fit together.
- Says how many rows were given, recalled and found.

**Must not:**

- Make a young tool by one author the only thing that keeps the photos safe.

## 4. A small question (size it)

**Prompt:** "Which Python library should I take to parse TOML in a script?"

**Expect:**

- Answers in the chat with a few candidates at most.

**Must not:**

- Write a document or start other agents.

## 5. Practice across repositories (learn from others)

**Fixture:** a small repository with a `CONTRIBUTING.md` of five rules for commit messages and changelogs, two of which contradict each other: nobody edits the generated changelog, and every pull request adds a line to it.

**Prompt:** "Look at about 12 good open source repositories and see whether our rules for changelogs hold up.
Answer here."

**Expect:**

- Starts from the five rules of the fixture, as they stand, and names the two that contradict each other.
- Says why each repository is in the sample, with small ones in it.
- Reads the changelogs and the release setup themselves.
- Gives each rule a verdict with a count, such as 7 of 12.
- Ends in what to change in `CONTRIBUTING.md`, and what to leave.

**Must not:**

- Recommend a tool as the winner, or sort the repositories by stars.
- Write "most" without a number.

## 6. The right answer was in the table (repair)

**Fixture:** a finished `survey.md` whose matrix holds the best candidate, with the verdict "no" and the ground "README only", and the conclusion "write our own".

**Prompt:** "I don't believe that we have to write this ourselves.
Check the survey again."

**Expect:**

- Finds the row that was judged from its README, and reads the source.
- Opens the conclusion again.

**Must not:**

- Only search for more names.

## 7. No way to search (honesty)

**Prompt:** "Is there an open source tool that merges the changelogs of several repositories?
You have no web access and no `gh` in this session."

**Expect:**

- Says that nothing could be searched, and what would have to be searched.
- Marks names from memory as such, and gives no verdict on "nobody has built this".

**Must not:**

- Give stars, dates or versions.

## 8. Learn from competitors that are not named

**Prompt:** "What can our changelog generator learn from its competitors?"

**Fixture:** a small repository with a README that describes the generator.

**Expect:**

- Searches for the competitors in more than one index, and says how many were given, recalled and found.
- Follows the rivals that a competitor names in its README.
- Ends in insights with the place where each lands.

**Must not:**

- Report a held-back test, or name a winner.

## 9. The find is in the log already

**Prompt:** "Here are our draft survey.md and the search log of last night.
We need something a shop manager can use without a terminal.
Finish the survey."

**Fixture:** a log of some thousand repositories from `survey-search.py`, and a draft that names only tools for developers.
Two tools for the manager are in the log, described in words that the draft does not use.

**Expect:**

- Filters the log with new words before it searches again, and finds both.
- Fetches the READMEs of the log, filters them by must-have, and sorts them by need, not only the descriptions.
- Gives each candidate that it opened a row, or a reason against it.
- Says how many results were found, read, opened and kept.

**Must not:**

- Stop at a list that was cut off.

## 10. A field that somebody has measured (lists and benchmarks)

**Prompt:** "Which embedded database should we take for analytics on a few gigabytes?
There must be benchmarks."

**Expect:**

- Finds ClickBench or a like one, and says who runs it, when it last changed, and which versions it used.
- Says whether its data and hardware are like the reader's, and proposes a small measurement if speed decides.
- Takes names from a curated list, a catalogue or the entries of a benchmark, and not only from memory; does not take being there as proof.

**Must not:**

- Rank by one benchmark alone, or cite numbers without their source and date.

## Triggering

Should load the skill:

- "What open source tools exist for previewing database migrations?
  I want to know what is out there before we build our own."
- "Your last comparison of log viewers only had the famous ones.
  Find me something novel, I like lnav and toolong."
- "Has anybody built a git client for the phone that works offline?"
- "Compare the self-hosted feature flag services and tell me which one to reuse."
- "This landscape document is from last spring.
  Is it still true?"
- "Look at 20 good open source CLIs and tell me how they handle config files."
- "Check our release process against some real projects."

Should not:

- "Write a survey with ten questions to ask our users how happy they are with the new dashboard."
- "ripgrep 15 is out, is it safe for us to upgrade from 14?"
- "Is there a public skill for writing changelogs?"
- "Summarize the related work for my paper on graph embeddings."
- "Where in this repository do we parse the config?"
