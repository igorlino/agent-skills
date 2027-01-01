# Judging what you found

- [Depth](#depth)
- [What to read in a finalist](#what-to-read-in-a-finalist)
- [A benchmark](#a-benchmark)
- [Confidence](#confidence)
- [New against proven](#new-against-proven)
- [Reuse or build](#reuse-or-build)
- ["Nobody has built this"](#nobody-has-built-this)
- [Combinations](#combinations)
- [The trial](#the-trial)
- [Second look](#second-look)

## Depth

Go wide with little, then deep on few.

| Level | What you did | What you may say |
| --- | --- | --- |
| Named | Saw it in a list or a result | That it exists |
| Read | README and documents | What it claims |
| Inspected | Code, issues, releases, advisories | What it does, and how it is made |
| Ran | Used it for a real task | How it works for this purpose |

Do not recommend from "read".
A README is an advertisement, also when it is honest.
In [one small study](https://github.com/Nathanjr123/repo-testify) 10 of 75 README claims were judged rightly by reading, and 63 of 75 by running them; on a wider set it was 22 and 125 of 143.

## What to read in a finalist

- **The code path of the one feature you would take it for.**
  Is it there, and does it do what the README says?
- **Open issues with the most comments**: what breaks, and what the author will not do.
  If there are none, look in the discussions: some projects take all reports there.
- **The last ten changes**: one person or several, repairs or features, this week or last year.
- **Advisories and permissions**: what it can read, run and send.
- **The license file**, and not the badge.
- **Cost and terms**: a paid service behind it, or the terms of a provider that it bends.
- **The way out**: what is left in your hands if it stops tomorrow.

Look for the dead ones too.
A project that did the same and stopped tells you more than a living one: read its last issues, and write when and why.

## A benchmark

A number from a benchmark goes into the document with five answers:

- **Who ran it?**
  If a maker of one of the tools did, it is a claim of the vendor, also when the code is open.
  ClickBench is run by the company behind ClickHouse, and ClickHouse is in it.
  The [db-benchmark](https://github.com/duckdblabs/db-benchmark) is run by the makers of DuckDB, and DuckDB is in it.
  Look for a second one with another owner, and read how each tool was started: one that keeps running between queries has a warm cache, and one that starts anew does not.
- **Which versions, and when?**
  A site can be up long after the work stopped: the repository of TechEmpower's benchmark was archived when this was written, and its page still answered.
- **Is that work like the reader's?**
  Size of the data, one user or many, cold or warm, the hardware.
  The fastest at a billion rows says little about ten thousand.
- **How was it counted?**
  Each tool in memory or from disk, with or without the start of the program, and a sum or a geometric mean: a sum follows the few longest queries, and the two can name different winners.
- **What was not measured?**
  Upkeep, lost data and the way out are seldom in the table.

If two benchmarks disagree, show both and look for the setting that explains it.
A small difference decides nothing.
If the choice hangs on speed, measure the top two on the reader's own data.

## Confidence

One word and its ground, in the same cell: "High: ran it on a fixture", "Low: README only".
The word alone says nothing.
It measures how sure you are of the row, not how good the tool is.
If two things are meant, use two columns.

## New against proven

Put both in the matrix, in columns of their own: **what is new about it** and **risk**.

- What is new is an idea, in one sentence: "asks for approval of the acceptance criteria in place of the code".
  If you can only write "modern" or "AI-native", there is nothing new in it.
- Unknown is not new.
  New is another way to look at the problem; a little-known copy of a famous tool is only little known.
- Risk is concrete: one author, two months old, macOS only, no license.
- A small tool with a strong idea can be taken as a base, as a part, or as an idea.
  Say which.
- Young tools are for ideas and parts first.
  Between two bases that both fit, the mature one wins: agents like to pick the young look-alike, as [one project saw in its tests](https://github.com/iDiagoValeta/mouseketool/blob/HEAD/evals/results/2026-11-10/README.md).
- **Ask what happens when it fails.**
  If a failure loses data, money or access, the proven tool gets the job, and the new one runs beside it until it has earned more.
  A beta by one author can show the family photos; it is not the only backup of them.
- A risk that is easy to leave behind is a small risk: plain files, standard git, a permissive license.

## Reuse or build

The agent's habit is to design its own.
It reads ten frameworks, finds a flaw in each, and concludes that a few scripts will do.
The flaws of the own build are not in the table, because nobody has written it yet.

Fill this for the three closest candidates and for the own build:

| Must-have | Candidate A | Candidate B | Own build |
| --- | --- | --- | --- |
| Each one from the brief | Met, with a link | Missing: could be added as a plugin | Has to be written and maintained |

- Order the answers: use it, configure it, extend it, fork it, take a part, build.
  Go one step down only when the step above fails a must-have.
  A tool made for this reader that lacks a small must-have can beat a general one that has them all.
  Then say who adds it, what it takes, and which candidate wins if nobody does.
- "We need only a little of it" is a reason to take a part, not to write one.
- If the answer is "build", name the smallest thing that is missing, and reuse the rest.
- Code that exists already, such as a draft of the user's or of yours, is one candidate among the others.
  What it has cost is no argument.
- Doing nothing is a candidate too.
  Say what it costs.
- "You have it already" is a verdict, beside use, take a part, and build.
- "Unknown" is not "met".
  A decider that rests on a forum post stays open.
- A rejected candidate keeps its reason and **what would reopen it**: "one author; look again when a second one has merged for half a year".

## "Nobody has built this"

You may write it only when all of these hold:

- no route that matters refused or was out of reach;
- three wordings ran, each on two routes, and each of them returned something: a query with no result at all tested the words, and not the field;
- a last round, with the words learned on the way, brought nothing;
- the nearest matches are in the document, with the place where each one stops.

For an idea, as against a tool, papers are a route too: a research field may have had it for ten years.

Otherwise the answer is "unknown".
Also then write "none found with these words on these routes", and never "novel" or "the first".
Recommending an own build needs the same bar.

## Combinations

First find the gap, with the questions a user of such a tool has:

| The question | Answered by |
| --- | --- |
| "What happened in this request?" | Three candidates |
| "Which path do most requests take, and which one is odd?" | Nobody found |

A row with nobody is where something new would be worth building.
Then ask which other trade answers that question every day, and how.

The best answer is often two tools that do not know each other.
Take the strongest idea of each row and ask which two together do something that nobody offers.
Write two or three, with the place where they would touch and what has to be written there.
Mark them as ideas until one has been tried.

## The trial

A trial settles in an hour what reading cannot.
It needs the user's yes, because it installs somebody's code.

Write it so that it can be approved as it stands:

- one real, small task, the same for both finalists and for what is used today;
- the isolation it runs in, and the credentials it gets, which should be none or throwaway;
- what is measured: did it finish, what had to be repaired by hand, time, cost;
- a case with a known answer, and one that must fail: a tool that is set up wrongly can pass everything in silence ([kpipe](https://github.com/eschizoid/kpipe/blob/HEAD/docs/adr/0001-concurrency-testing-tooling.md) caught two that way);
- the result that would overturn the recommendation, written before the run.

Without a trial, the recommendation is called provisional.

Testing an approach is another matter than running a stranger's tool.
When the parts are tools the user already has and trusts, try it in a throwaway directory or container with dummy values, and mark each option as tested or not.

## Second look

Take the two or three claims without which the recommendation falls.
Have each one checked again, by another agent or in a fresh session, from the source and without your conclusion.
Ask it to refute the claim, and not to confirm it.
If you are alone, open the source of each claim once more at the end, look for what would make it false, and write that nobody else checked it.
