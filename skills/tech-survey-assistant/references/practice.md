# Learn from other projects

- [Two questions](#two-questions)
- [Propose it](#propose-it)
- [Find the competitors](#find-the-competitors)
- [The sample](#the-sample)
- [Read](#read)
- [Count](#count)
- [Report](#report)
- [Where it lands](#where-it-lands)

## Two questions

- **Practice**: how do good projects do X, or do they do what we say?
- **Learn**: what do competitors or neighbours know that we lack?

Nobody is chosen here, so there is no winner and no runner-up, and the held-back test does not apply.
What changes is something the user owns: a design, a set of rules, a tool, a document.
If that thing does not exist yet, say so; the insights then have nothing to push against, and a survey of candidates may be the better start.

Texts about a practice are not the practice.
In [one survey](https://github.com/igorlino/agent-skills/blob/main/docs/github-actions-survey.md) 34 skills and the documents of the vendor looked complete; the workflows of 40 real projects then changed nine of the sixteen rules drawn from them.

## Propose it

A few lines, before the reading starts.
If the user has already set the size, such as "about 12 repositories", do not wait for an answer.

1. What the answer changes.
2. Five to ten questions that every repository gets.
3. For a check: the user's own statements, as they stand now, each with a number.
   Hold them against each other first: two that cannot both be followed are a finding before any repository is read.
4. The sample, and the reason for it.
5. What would count as yes, what as no, and what would end the idea.
6. How many agents.

The user sees in a minute whether it is the right survey, and can decide as soon as the result is there.

Answer the questions for the user's own project first.
It becomes the first row, and it removes the gaps that are none.

## Find the competitors

If the user has not named them, this is a search like any other.
[search.md](search.md) holds: examples, words, routes, the log, the origin of each row, and the stop rule.
Only the held-back test falls away.

Each competitor whose README names others is a route too, and often the last one that still brings something.
Read how they test themselves: a published test with its failures teaches more than a list of features.
Then look for the cause they give, and not only at the score.

## The sample

Choose by reason, and write the reason beside each repository.

- If the field is small, take all of it.
- If not, take groups: close relatives, good projects of another kind, small and recent ones, and one that does without the thing on purpose.
- Popular projects are good at being large.
  Ask whether they have the user's needs.
- Leave out your own repositories, except as the first row.

**A second sample is chosen against the first**, not added to it.
"Twenty more" of the same kind brings little.
Ask what the first ones had in common, and take the opposite: after forty large projects, twelve small tools showed which rule was a target and not a minimum.

## Read

1. Read three to five, then repair the questions, then read the rest without changing them.
2. Read the thing itself: the workflow file, the source, the configuration.
   A page about it is a second choice.
3. Save the files first, at a commit, and count on the saved files.
   `gh api repos/OWNER/REPO/tarball/COMMIT > repo.tar.gz` gets all of them; unpack into an empty directory, and run nothing in it.
4. Write path and line for each answer.
5. Keep "absent", "not found, searched for this" and "could not read" apart.

Stop when a group only repeats the one before, and say at which repository that was.
Then change the group, or end.

## Count

- Write 7 of 40, never "most".
- Put the rule or the command beside the number.
- A count from a search is a count of words: open some of the hits and some of the misses before you use it.
  A loose pattern for `type: text` once counted 58 of 60 commit titles as Conventional Commits; with the real types it was 5 of 100.
- A majority is a good default for small things, and no argument for a large one.
- Rare can mean bad, new, or not needed by others.
  Say which, and why you think so.
- No percentage of "all open source": the sample was chosen.

## Report

Never by repository.
Practice is reported by question, and Learn by insight:

1. **The answer**: what to change, in order of value.
2. **The table**, from [document.md](document.md#a-table-for-each-kind): questions, or your statements with a verdict.
3. **Where they split**, and what decides it.
   Spend the words here.
4. **What nobody does.**
5. **One oddity worth stealing.**
6. **What we do already**, in one line each, so that nobody changes it.
7. The list of repositories, with commits, last or in a file.

For a check, each statement ends as one of five: confirmed, too strong, contradicted, not seen, or right only after a choice that you name.

For competitors, ask of each one:

- What does it do better than we do?
  Name the mechanism, and not the slogan.
- What did it get wrong, or where does it stop?
- What would not work here, and why?
- Is somebody better served by it than by us?
  Then say so.

Count copies and forks once.
Two authors who share an idea may share its source.
Before you take text or code, look at the license; an idea is free, its wording is not.

## Where it lands

An insight is finished when it has a place.

| Insight | From | Decision | Landed in |
| --- | --- | --- | --- |
| A run that was repeated does not enter the median | Link, at a commit | Taken | `scripts/times.py` |
| A limit of 200 lines for each file | Link | Left: our files are generated | Nowhere |

Then try each insight that was taken on a past case of the user's own: would it have caught what went wrong?
That shows the second place where it belongs.

Have the counts and the paths checked by somebody who did not write them.
In a short answer in the chat, link the claims that decide, and say that nobody else checked.
