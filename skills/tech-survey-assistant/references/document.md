# The document

- [One survey](#one-survey)
- [The matrix](#the-matrix)
- [A table for each kind](#a-table-for-each-kind)
- [What belongs after the matrix](#what-belongs-after-the-matrix)
- [The synthesis](#the-synthesis)
- [Before you hand it over](#before-you-hand-it-over)
- [A record or a living page](#a-record-or-a-living-page)
- [Bring an old survey up to date](#bring-an-old-survey-up-to-date)

## One survey

If the user gave a form, use it.
If not:

1. **The answer**, in three sentences: what to take, the runner-up, what would change the choice.
2. **The matrix.**
3. **What is new here**: the finds the reader did not know, and why they matter.
4. **The finalists**, half a page each at most: what it does, what was checked, where it fails.
5. **What nobody covers**, and what is not settled: the question, the closest evidence, and what would settle it.
6. **How it was done**: date, routes, queries, how many results were found, read, opened and kept, the held-back test, what was not reached.

Somebody who stops after the first section must know what to do.

The message in the chat is the part that is surely read.
It names three finds that are new to the reader, with a link and what each makes possible, before it says how crowded the field is.
Without such a find, say that there is none.

One area fits in about 1,500 words, without its tables, the trial and the log.
The finalists share that room: two or three finds shown well are worth more than each one at the same length.
Put the brief and the log at the end, and the surprise near the top.
Draw a new idea: ten lines of what the user would see on the screen tell more than a paragraph.

## The matrix

This one is for candidates: the kinds Choose, Prior art and Explore.
The other kinds need [another table](#a-table-for-each-kind).

One row for each candidate, with a link, and no row without one.

| Column | Holds |
| --- | --- |
| Name | Linked |
| What it does | One sentence of yours, not the slogan |
| What is new | The idea, or "nothing" |
| For | What speaks for it, for this decision |
| Against | What speaks against it, including its risk |
| Confidence | One word, and what it rests on |
| Use | Base, part, idea, or no |

Keep a matrix under 15 rows, and short enough to read in its cells.
If it grows, move the clear rejections to one line each below it.
Two tools used together are one candidate with a row of its own.
Candidates that do the same in the same way share one sentence below it: how many, and one or two names.
Sort it by usefulness for the decision, and group it if the candidates do different jobs.
Rejected candidates stay, with the reason, or somebody suggests them again next month.

In a table of must-haves against finalists the link belongs in the cell, or the words "not checked".
Agents find the right names far more often than they fill every cell rightly, and an empty cell is easily filled from memory.

In an "explore" survey show the real thing for five to seven finds: a screen, an output, ten lines of code.
List the others in one line each, and let the reader pick.

No total score.
A weighted sum hides the one requirement that decides, and the weights were guesses.

## A table for each kind

| Kind | Columns |
| --- | --- |
| Choose, in the last round | Must-have against finalist, a link in each cell, then the verdict and what would reopen it |
| Prior art | Near match, what it shares, where it stops, alive or dead |
| Practice | Question, what N of M do, where they split, what we do |
| Checking our claims | Our statement, practice with its count, kept or changed |
| Learn | Insight, from, taken or left and why, landed in |
| Options | Approach, when it fits, cost, risk, tested or not |
| Watch | Old claim, holds or changed or gone, source |

"Taken" is not the end of an insight.
"Landed in" names the file, the rule or the decision, or says "nowhere, because".
"Watch this project" needs an event that brings it back, or it is a polite no.

## What belongs after the matrix

Whatever the reader would retell to a colleague:

- a pattern that several independent projects arrived at;
- a contradiction between two sources, and which one holds;
- a warning that somebody paid for;
- an experience worth copying, told as a short scene and not as a feature list;
- a combination that nobody offers.

Leave out a section that has nothing of that kind.

## The synthesis

Several surveys need a page that none of them can write.
It is not a summary of them.

- **Conflicts.**
  One item judged differently in two surveys is settled, with the reason; `survey-check.py rows *.md` lists the items that appear twice.
- **The combined choice.**
  The best of each area may not fit together.
  Say what was chosen, and check that the parts touch.
- **What one survey changes in another.**
- **Decisions**, each with its ground, and the question that is still open for the user.

Each fact has one home.
The synthesis links to the survey, and does not copy the row.

## Before you hand it over

For every kind:

- [ ] The first section answers the decision in the brief.
- [ ] At least one find would surprise the reader, or the document says that there was none.
- [ ] `survey-check.py rows` and `facts` have run, with `--column` for another table, and each thing they name was looked at.
- [ ] The document says how many items were given, recalled and found.
- [ ] If nobody could object to the conclusion, it says nothing yet: write the sharper one.
- [ ] Each count has its denominator, and the command or the rule that gave it.
- [ ] Each path and link was opened, and none was written from memory.
- [ ] No conclusion is stronger than its evidence: what else would look the same?
- [ ] Gaps in the user's own project were checked again today.
- [ ] Nothing private of the user is in it, if it goes public.
- [ ] Every number has a date.
- [ ] A number keeps what it was measured on: the whole query, the sample, the cause that its author gives.
- [ ] A table copied from somebody else's survey counts as one source; the rows that matter were looked up again.

For Choose, Prior art and Explore:

- [ ] The result of the held-back test is in the document.
- [ ] The log was read again with the words learned since, and each candidate that was opened has a row or a reason.
- [ ] `survey-check.py shallow` has run, and no row it lists carries the recommendation.
- [ ] "Build it yourself", if recommended, has its table.

## A record or a living page

Decide once, and say it at the top.

- **A record** has a date, and its body stays as it was.
  What was decided since stands above it, also when it went against the advice.
- **A living page** is changed in place.
  Keep it small enough to stay true, and say how somebody corrects it.
  A table that a script can make again ages best.

Keep the list of what was looked at as a file beside the document: item, link, commit or version, how deep, date.
Without it, nobody can show what is new next time.

## Bring an old survey up to date

1. Run `survey-check.py facts` on it: what was archived, moved or relicensed?
2. Run the logged queries again, limited to the time since the last date.
3. Run one pass for newcomers with words that did not exist then.
4. Look at the recommendation: does its reason still hold?
5. Put the difference at the top with the new date: each old claim holds, changed or is gone.
   Change the rows of a living page, and leave those of a record.

Do not write it anew.
The difference is what the reader wants.
