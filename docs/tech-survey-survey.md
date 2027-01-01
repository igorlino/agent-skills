# Survey: tech-survey-assistant

What others do when they survey what exists, and what the [tech-survey-assistant](../skills/tech-survey-assistant/SKILL.md) skill took from them.
This is a record of 2027-01-01.
Everything that was looked at is in [tech-survey-corpus.tsv](tech-survey-corpus.tsv); repeat the survey before a larger change to the skill, and compare.

## Checked again, the same day

Version 0.1.1 of the skill was given the survey that had led to it, and another agent tried to refute its numbers.
The text below stays as it was written; where it differs from this section, this section holds.

**What was wrong or too strong:**

- "106 of 124 were names that the agents had before they searched" says too much.
  They first appear in the instructions (53) or in the agent's own words (53), and 9 of these after its first search.
  124 counts every linked table row; in the matrices alone it is 92 of 109.
- "One step from a liked tool" was compared with queries that had been given no tool, which is not fair.
  Two of the four successes exist only because one person wrote both tools.
  The same step from 19 tools that the surveys already had reached one of the five for 2 of them.
  With equal knowledge the step still does better: 15 queries made from the descriptions of the five led from none to another.
  The name search and the README links brought none of the five.
- The sort by stars is cleared only for the eight phrases that were repeated, and two of the five were outside the limits of the pass for small and young projects.
- Of the 17 points of seizurecheck#484 about three are corrections by running; the others are new results and a second reading.
- The page of lcabrera-stack names wrong counts, paths and conclusions as what its reviews caught.
  It does not compare them with requests for more candidates, and it does not say that a gate was withdrawn.
- In `search.md` two numbers had lost the words of their query.

**The same survey, with the skill and without it**, once each, with the same request, two liked examples and the same limits:

| | With 0.1.1 | Without |
| --- | --- | --- |
| Items | 49 | 45 |
| Not in our list of 454 | 33, of which 12 are documents of real projects | 23, of which 4 are papers from memory |
| Claims that hold, of 6 drawn at random | 6, one without the cause that its source gives | 6 |
| Tokens | 267,000 | 261,000 |

They share 10 items, so each missed much of what the other found, and so had we.
The find that taught most, [mouseketool](https://github.com/iDiagoValeta/mouseketool), came from the run without the skill.
One run each shows no clear winner.

**A second comparison, on another subject.**
After the repairs, a draft of 0.2.0 and an agent without a skill got scenario 1, log viewers.
A third agent judged the two documents without knowing which was which.

| | With the draft of 0.2.0 | Without |
| --- | --- | --- |
| Advice | Try the same nine-day-old tool first, build no plain viewer | The same |
| Judged better at | Correctness and candidates, both narrowly; advice, with a trial and a condition that overturns it | Use: the same answer in half the length |
| Words | 2,913 | 1,590 |
| Tokens | 269,000 | 200,000 |

The judge preferred the one with the skill, and was about 65 % sure.
Two of the three gaps that the other named as open were filled by a tool that it had missed.
In both comparisons the agent without the skill sent its first searches as exact phrases, and noticed late.
The skill was changed once more after this run: how `recall` counts, the order of two steps, and the length of the document.

**What the second round added:**

| Insight | From | Decision | Landed in |
| --- | --- | --- | --- |
| If the best candidate lacks a must-have, search again for exactly that | [mouseketool, tests of 2026-11-10](https://github.com/iDiagoValeta/mouseketool/blob/HEAD/evals/results/2026-11-10/README.md): three projects were missed without it | Taken | `SKILL.md`, step 7 |
| Agents pick the young look-alike as a base | The same tests | Taken: between two bases that fit, the mature one wins | `judge.md`, New against proven |
| The README of a liked project names its rivals | The failed first step of our own run: 147 repositories, none useful, while the README linked two | Taken | `survey-search.py --around` |
| Quiet searches in one index prove little: eight passes reached 55 % | [missing-mass](https://github.com/raj200501/missing-mass), on a public test collection | Taken: two different indexes | `SKILL.md`, the stop rule |
| A draft that exists is one candidate | [cycliclab](https://github.com/cycliclab/prior-art/blob/HEAD/skills/prior-art/SKILL.md) | Taken | `judge.md`, Reuse or build |
| A test in which no route works | [ghspain](https://github.com/ghspain/github-build-or-reuse/blob/HEAD/evals/github-build-or-reuse/tasks/unavailable-search-disclosure.yaml) | Taken | `evals/`, scenario 7 |
| A log of what was opened, compared with the links of the document | [base-in-reality](https://github.com/dhanesh/agent-skills/tree/HEAD/base-in-reality) | Not yet: each agent opens pages with other tools | Nowhere |
| Topics common among the best finds and rare elsewhere are the next query | [repo-finder](https://www.agensi.io/skills/repo-finder) | Not yet: its numbers are its author's, and no code was found | Nowhere |

**A third round, for 0.3.0.**
Two more surveys were made with the skill, one run each:

| | With 0.2.0: how people and agents work together | With a draft of 0.3.0: a store for the findings of a survey |
| --- | --- | --- |
| Repositories in the log | 3,070 | 5,733 |
| In the document | 18 of them | 19 of them |
| Held-back items before any repair | 2 of 5 | 1 of 5, then 0 of 5 |
| Lost in the log | At least two fitting tools, seen only when the log was filtered afterwards | One, until the new step found it; it changed the recommendation |
| Tokens | 359,000 | 366,000 |

- **The words matter more than the engine.**
  A full text index over the first log did not rank the two lost tools at all with the words of the brief, and among the first five with words learned later.
  Those words were chosen by somebody who knew what was missing.
- **Being found often is no sign of a good tool.**
  The 91 queries of the first run were repeated, with every result kept: 1,756 of 1,822 repositories came from one query only, most of the good ones among them.
- **Short queries.**
  Over both runs none of 68 queries of up to three words was empty, and 40 of 174 longer ones were.
- **Eight more skills were read**, five of them in part.
  [sota-survey](https://github.com/kinhluan/skills) reports how many items were retrieved, screened and included, which the skill now does too.

**A store for the findings: built, tested, and left out.**
The second of these surveys advised a ledger: one line for each finding, with its quote, source and date, and a script that lists disagreements and gaps.
It named [deep-research](https://github.com/numancli/deep-research) and [graph-engineering](https://github.com/mathhyphen/graph-engineering) as models, and [ntkg](https://github.com/NakliTechie/ntkg), a graph with dates in one SQLite file, as an optional tool.
A ledger of our own was compared with plain notes on 40 short pages about twelve tools.
13 items were planted: six contradictions, three facts that had changed, and four relations told once.
Two agents read half of the pages each, so that neither saw both sides, and a third wrote the survey from what they left.

| | Plain notes | Ledger | Ledger and ntkg 0.14.0 |
| --- | --- | --- | --- |
| Finished runs | 3 | 2 | 2 |
| Planted items in the survey, of 13 | 13, 13, 13 | 13, 13 | 13, 13 |
| Tokens for a whole run | 181,000 to 187,000 | 199,000 and 211,000 | 204,000 and 207,000 |

- The rule, written before the runs, asked for three items more than the notes.
  So the ledger is not in the skill, and the third run of the other two was stopped, since it could not change that.
- The matrices were nearly the same.
  One cell differed in every run: whether KumoKG needs a server was "no" in the surveys from notes, and "not found" in the others.
  Its page does not say it outright, so the first is an inference and the second is the stricter answer.
- The test was too easy to show a gain.
  All notes together fitted into the context of one writer, and the readers had the questions as fixed headings and gave a source and a date with each finding.
- So it says nothing about hundreds of pages, or about one agent whose context is compacted halfway.
- The documents were marked by the one who had built the ledger, and not blind.

**Curated lists, for 0.3.0.**
The same survey was the test: its log held 5,733 repositories from about 100 searches.
Of 15 known tools, the index had 11 in at least one list, Graphiti in 70, but neither ntkg nor deep-research, the best small finds of that survey.
14 lists on the subject, one for each owner and none above 1,000 projects, linked 1,922 repositories, of which 1,411 were new and could be read.
The rule, written before the lists were read, asked for two finds that deserve a row in the table.

- [kairos](https://github.com/Jacobcdsmith/kairos): MIT, SQLite, works without a model, keeps the exact place of each source, and has relations for "contradicts" and "supersedes".
  The survey should have had it.
- [inspeximus](https://github.com/DanceNitra/inspeximus): MIT, Python without dependencies, corrects a value by its key.
  It retires the old value, where a survey wants both, and its main file has 1.5 MB.

So the rule was met, narrowly, and the recommendation stays.
The lists also brought context-mode, a held-back item that no search of that survey had found.
One person chose the lists, filtered the descriptions by words and judged the finds, so others may have been overlooked.
New names from lists were better known than those from searches: 31 stars in the middle, against 4.

**READMEs, for 0.3.0.**
GitHub's GraphQL interface was tried for two things.
Several searches in one request failed in six of seven requests with a server error, and it reads the same index, so the searches stay as they were.
Forty READMEs in one request worked: 7,144 in just under six minutes, 233 of the repositories without one.

Five needs of the same survey were written as patterns: contradictions, sources or quotes, a local file, no model or key, and facts or claims.
The patterns and the rule, two finds that deserve a row, were fixed before the filter ran on the whole log.
290 READMEs matched all five, which is too many; the first 25 with a free license that the survey had not named were looked at.

- [hermes-hyperResearch](https://github.com/alienhasan/hermes-hyperResearch): MIT, Python without dependencies, a research skill with a ledger.
  Its code refuses a finding without a quote, writes under a lock, reports questions with too little evidence, and lists contradictions by their words.
  It has no description, two stars, and no change since its first day.
  The survey had advised to build such a ledger from parts of two other projects; this one should have been its first candidate.
- [MemoraOS](https://github.com/ParthivPandya/MemoraOS): Apache-2.0, one SQLite file, no model, and by its README it reports conflicts and does not pick one.
- [titen](https://github.com/RamaAditya49/titen): Apache-2.0, no model or key, and by its README it keeps contradictions with their evidence.

All three were in the log of the survey already, from its own searches.
The other 22 were other memories for agents, or about something else.
The patterns came from somebody who knew the survey, on one subject only, and 265 matches were not looked at.

**A full survey with the finished text, for 0.3.0.**
One run on a new subject: software for a neighbourhood library of tools, with volunteers at the desk and one person for the server.
The marks were written before the run, and nothing was installed.

| | |
| --- | --- |
| Repositories in the log | 5,361 |
| READMEs asked for | 4,789, of which 616 had none |
| Opened, and in the table | About 30, and 12 |
| Held-back items | 1 of 5 in the first round; the other four after the repair |
| Tokens and time | 342,000, and 21 minutes |

- Every step that was marked had been taken: the list of held-back items before the search, a curated list, the log read again, the READMEs, the counts, and code read for the finalists.
- It recommends [Leihbase](https://github.com/leihbase/leihbase), made for such libraries, with Snipe-IT as the runner-up, and advises against an own build.
  The facts behind this were checked again at their source: license, authors, releases, advisories, prices.
- One row, Admidio, needed two of the new steps: a curated list brought it into the log, and only its README mentions lending.
  The READMEs also made the agent notice two more that the log held already.
  The lists brought two rows, both known to the agent before.
  None of these changed the recommendation, which came from a plain search by words.
- It found faults in the skill, which were repaired afterwards: `recall` needed a document that does not exist yet at that step, and missed a project with a new name; `--readmes` was silent for minutes; plugin directories and GitLab were no route.
- It is one run, without a run that had no skill beside it, and nobody who runs such a library has read it.

**A small question with benchmarks, for 0.3.0.**
Scenario 10 asks which embedded database to take for analytics.
It was run once without a skill and three times with it, and the skill was repaired after each of the three.

| | No skill | Skill, first | Skill, second | Skill, third |
| --- | --- | --- | --- | --- |
| Benchmarks with owner and date | Yes | Yes | Yes | Yes |
| Is it like the reader's work, and a trial | Yes | Yes | Yes | Yes |
| Names from a curated list | No | No | Asked, no list used | No, from the entries of ClickBench |
| Serious open bugs of the favourite | No | One | Two | Two |

- All four recommend DuckDB, with chDB as the closest rival.
- **By its first wording the scenario failed three times**, always on the curated list.
  The wording was changed after the third run: for a small question the entries of a benchmark do the same work.
  By the new wording the third run passes.
- The gain of the skill here is the search against the favourite, which the first text left out for small questions and the agent did anyway.
  It brought a database file that cannot be opened after the process was killed, in 1.5.6 and 2.0.0.
  The first run had missed that and advised 1.5.6 for another bug.
- A list of the field exists, [awesome-olap](https://github.com/samber/awesome-olap): asking the index about chDB finds it, and asking about DuckDB does not.
- A sum and a geometric mean gave different winners on one machine of ClickBench, with 4 processors and 8 GB, which is now a question in `judge.md`.
- The skill names both benchmarks as examples, so the scenario says little about whether an agent finds a benchmark.
- The last small changes of the text came after the third run.

**Search by meaning, and `--rank`, for 0.4.0.**
Could an open source tool find the good ones in a log better than patterns do?
[sqlite-vec](https://github.com/asg017/sqlite-vec) 0.1.9 with the model bge-small-en-v1.5 was compared with the full text search of SQLite, on the READMEs of two finished surveys: the store for findings and the lending library.
Both got the needs of the original briefs, and no words learned later.

| First 25 of each log, added up | Known finds, of 19 | Good by blind grades, of 17 | Time |
| --- | --- | --- | --- |
| Full text search | 3 | 6 | Seconds |
| By meaning | 3 | 5 | About 25 minutes to prepare |
| Both joined | 4 | 7 | About 25 minutes to prepare |
| Patterns, chosen with knowledge of the subject | 5 | 10 | Not measured |

- The rule, written before, asked for three known finds more than full text search.
  So search by meaning is not in the skill; a multilingual model on the log with German projects did no better.
- The blind grades were added after that result, because the known finds came mostly from searches by words.
  Two agents graded the first 25 of every method, mixed, from the start of each README only.
- Full text search and patterns found different tools: together 15 of the 17.
  That is why `--rank` was built, with nothing to install.

`--rank` also counts descriptions, and was measured again by a rule written before it was built:

- On the same two logs 5 good tools in the first 25, and 14 of 17 together with the patterns.
  Both are exactly what the rule asked for, so it passed narrowly; five of its results had no grade.
- On a third log, never used for this, one of the two tools that had been overlooked came in place 24, and the other in place 188.
  By the rule that is weak.
- The patterns had an advantage: whoever wrote them knew the subject, and those for the first log were written again from memory.
- Two small models and three logs were tried.
  Tools that keep an agent's memory, such as Graphiti or Cognee, were not.

The list of items now has a date for each, and holds the new ones.
Most still have no commit.

## The answer

The first draft of the skill, written the same day after a smaller survey, knew one kind of survey: find a tool.
Five things changed it most:

1. **Checking a design or rules against real projects is a kind of its own**, and in the requests of one developer it was the one that changed the work every time.
   It has no candidates and no winner.
2. **A survey can hold the right answer and still miss it.**
   The base that a second round chose had been in the first round's table, judged from its README.
3. **Form is not the cure.**
   The five surveys that disappointed had links in every row, a default and an alternative.
4. **Most rows of those five surveys were never searched for.**
   106 of 124 were names that the agents had from their instructions or from memory.
   Better keywords did not help afterwards; one step from a tool that the reader likes did.
5. **GitHub search gives wrong answers without an error**, and "nothing new turns up" does not prove that a search is complete.

The skill is still worth having beside the public ones, for a reader with taste, for several surveys with one synthesis, and for a survey that disappointed.
For two requests another skill is better, and the skill names both.

## What was looked at

| Source | Amount | Read |
| --- | --- | --- |
| Public skills, on skills.sh and GitHub | 216 from 182 repositories, by 128 queries in nine languages | 61 to the end, 40 in part, 115 searched by topic |
| Tools that find, map or compare technology | 91 repositories, by 93 logged searches | 26 in source, prompts or method documents; 18 README; 2 by their paper; 45 named |
| Documents in which projects survey others, with their reviews | 122 from 90 projects, and 18 threads and pages | 53 in full, 6 nearly so, 39 in part, 24 by headings |
| Requests of one developer for a survey, in old agent sessions | 21, followed to their end | All; they are private, so only the kinds are told here |
| The surveys in this repository, and eight private ones | 13 documents | The five here in full, most of the private ones in part |

## The strongest

| Item | What it does best | Where it stops | Confidence | Decision |
| --- | --- | --- | --- | --- |
| [rotless-github-research](https://skills.sh/shambhavagrawal/rotless/rotless-github-research) | Finds repositories by several routes, and asks what each one wraps | No taste, no several surveys; its recall test uses known names | High: skill and lessons read, its scripts not opened | Named in the skill for reuse of parts |
| [repo-compass](https://github.com/exordor/repo-compass) | Splits a liked repository into facets, with a signature | One seed, no decision | High: source read | Facets taken |
| [code-prior-art-survey](https://github.com/bm629/agent-skills/blob/main/skills/code-prior-art-survey/SKILL.md) | Proves a negative: coverage for each term and source | 31,000 words | High: read with references, its code not run | The bar for "nobody" taken, in short |
| [idea-landscape](https://github.com/a47968207-hash/idea-landscape) | Parts the goal from the method that the user named | Long | Medium: read in part | Taken |
| [SnowBallSLR](https://github.com/s-matysik/SnowBallSLR) | Publishes where its own stop rules fail | Papers only, two stars | High: source read | No percentage for recall |
| [kpipe, decision 0001](https://github.com/eschizoid/kpipe/blob/HEAD/docs/adr/0001-concurrency-testing-tooling.md) | Gives each tool a fault it must find, and says when to look again | Two candidates | High: read in full, nothing was run | Both taken |
| [rigor, survey of libraries](https://github.com/rigortype/rigor/blob/HEAD/docs/notes/20260525-ffi-library-survey.md) | The same ten questions for five libraries | Small sample | Medium: read in part | Taken for practice surveys |

## Insights

| Insight | From | Decision | Landed in |
| --- | --- | --- | --- |
| A number with "good repositories" asks for practice, not for a candidate | The 21 requests: 4 of them, and all 4 changed the work | Taken | `practice.md`, and the table of kinds in `SKILL.md` |
| The question decides the table | [forge#2](https://github.com/jmuratov98/forge/issues/2), [yhub](https://github.com/yjs/yhub/blob/HEAD/proposals/permissions-prior-art.md), [hermetic](https://github.com/achalp/hermetic/blob/HEAD/comparisons/landscape-refresh-2026-08-02.md) | Taken | `document.md`, A table for each kind |
| A survey may end without a recommendation if named decisions wait for its facts | [forge#2](https://github.com/jmuratov98/forge/issues/2), [openskyframe#320](https://github.com/openskyframe/openskyframe/issues/320) | Taken, as an exception | `SKILL.md`, rule 8 |
| Look at your own product first; "already have it" is a verdict | [celetis](https://github.com/ddinkov10/celetis/blob/HEAD/docs/adr/0190-the-component-research-reads-the-components-of-the-product-first.md), [tortie](https://github.com/gregce/tortie/blob/HEAD/docs/research/34-phase19-oss-survey.md), and six skills | Taken | `SKILL.md`, step 2; `search.md`, Routes |
| Must-haves copied from the present design lead a careful survey astray | [meta-wisekiosk#223](https://github.com/WisewareOrg/meta-wisekiosk/issues/223) | Taken | `brief.md` |
| Running corrects reading: 17 corrections to one survey | [seizurecheck#484](https://github.com/martinfrancois/seizurecheck/issues/484) | Taken | `judge.md`, The trial |
| A rejection names what would reopen it | kpipe, [WiseBench](https://github.com/WisewareOrg/WiseBenchManager/blob/HEAD/docs/decisions/0001-implement-the-runner-on-pytest.md) | Taken | `judge.md`, Reuse or build |
| Reviewers ask for counts and paths that can be checked, and for weaker conclusions, more than for more candidates | [lcabrera-stack](https://github.com/luciocabrera/lcabrera-stack/blob/HEAD/docs/agents/research/README.md) | Taken | `document.md`, the last check |
| A second sample is chosen to differ | [Our own survey of pipelines](github-actions-survey.md) | Taken | `practice.md`, The sample |
| "Taken" is not enough: in four surveys here, 6 of 87 insights name a file | The surveys in this repository | Taken, and used in this table | `document.md`, `practice.md` |
| Show the real thing for a few finds, and list the rest | [case-radar](https://github.com/yunshu0909/yunshu_skillshub/blob/HEAD/visualization/case-radar/SKILL.md) | Taken for the kind Explore | `document.md`, The matrix |
| Recall estimated by capture and recapture | SnowBallSLR, [litscout](https://github.com/soorimess/litscout) | Left: its intervals held the truth in 0 % to 17 % of the cases | Nowhere, because it misleads |
| Start from the people behind a liked tool, and from what they starred last | The failed survey, taken apart; none of the sources that were read does it, though [map-of-github](https://github.com/anvaka/map-of-github) uses shared stars | Taken | `search.md`, Start from people; `survey-search.py --around` |
| Count given, recalled and found rows apart | The same | Taken | `search.md`, `delegate.md`, `document.md` |
| A weighted score | At least 15 skills | Left: a sum hides what decides | Nowhere |
| A least number of stars | Several skills and tools | Left: it removes what a reader of novelty wants | Nowhere |
| A gate in CI for the counts in a survey | lcabrera-stack, which withdrew its own | Left | Nowhere; it is a habit in the last check |
| A file of the reader's taste, kept between surveys | Nobody found | Not yet: it needs a place that is the user's, and nobody has asked | Nowhere |

The insights of the first, smaller survey stay in the skill: anchors as a test of the search, neighbours, proof for "build", a search with the words of the first one, and a skeptic for the claims that decide.

## Where the sources contradict each other

**Should a search include READMEs?**
One skill wants it always, another forbids it, and two of our own readers came back with opposite answers.
It was measured again, in the first 100 results:

| Query | Plain | With `in:readme` |
| --- | --- | --- |
| `stopping rule screening recall` | 0 results | 1,904, three known tools among them |
| `capture-recapture stopping` | 2 | 37 |
| `project memory coding agents created:>2026-09-01` | 722, one wanted tool | 323,185, and it is gone |
| `version control ai agents created:>2026-09-01` | 155, one wanted tool | 255,684, and it is gone |
| `wrap claude code codex as api` | 38, one wanted tool | 30,137, and it is gone |

Both were right, each for its words: rare ones gain, common ones drown.
A limit of 50 stars did not bring the three back.

**When is a search finished?**
Some stop at a share of new results, some at an estimate of recall, some after two empty rounds.
Only the estimate was tested by its author, and it stopped far too early: true recall 0.45, against 0.91 when the estimate had to stay the same for two rounds.
That was simulated on papers and not on tools.
The skill takes two empty batches with independent words, and calls it a judgment.

## The test of this survey

Ten items were held back from the readers.
Nine are in their rows, and `kubernetes/enhancements` is not, though a neighbour of it is.
This proves little: most of the ten are well known, which is the fault that the skill warns of.
One reader ran a test of its own with six items and found one with a clean search.

## Where the rules come from

The rules began with a real failure.
Five surveys for one new project held 113 rows, with working links and checked licenses, and the reader was disappointed.
They named five tools that the surveys had missed; `survey-check.py recall` confirms 0 of 5.
The sessions of these surveys were then read command by command.
Five causes were found:

- the agents listed what they knew: of 124 linked rows, 53 names first appear in the instructions, 53 in the agent's own first request for them, and 11 in the result of a repository search;
- two of the five surveys made no repository search at all, and the others used some twenty phrases, most of them categories, and read the first 8 to 16 results by stars;
- no survey covered how people and agents work together;
- "build our own" was the default, recommended from documents alone;
- the candidate that a second round chose as the base was there, and had been judged from its README.

The first explanation, "the sort by stars hid the small ones", did not hold.
One of the five has 61,596 stars.
Eight of the phrases were run again without that sort, and once more for small and young projects, with 100 results each: none of the five.

Then two ways to do better were tested.

| Test | Repositories seen | Of the five |
| --- | --- | --- |
| 30 queries by an agent that did not know the five, each also limited to agent tools since June | 3,987 | 0 |
| 30 queries by another one that first wrote down the jobs of a working day | 1,379 | 0 |
| One step from one of the five: owner, contributors, README, name | 170 to 705 for each seed | One or two others, for 4 of the 5 seeds |

The list of jobs had been our idea for the skill; it found nothing, and is not in it.
The step to the neighbours is, as `survey-search.py --around`.
One person had picked all five, which makes them likely to be neighbours; a reader with a taste has the same effect, and a survey without examples does not.

In a later run of the finished skill on another subject, with one liked tool as the seed, 26 of 34 rows were found and 8 were given or recalled, by the agent's own count.

The names were matched as text, so a short name can be counted in the wrong place; the shares are good to a few rows.

## What nobody covers

- A test that shows that one way of searching finds more than another, for technology where no complete list exists.
- A date on each cell of a comparison.
- A look back at whether the recommendation of a survey held.
- What a survey cost, beside what it changed.

## Limits

- One reader for each source, and no second one.
- The requests are those of one developer, most of them from five days.
- The documents came from the first pages of search results, and the newer ones are often written by agents in repositories with few stars.
  No share here describes open source as a whole.
- 115 of the 216 skills were searched and not read, so "none" is provisional.
- No surveyed tool was run.
- Not reached: the skill `prior-art` of thoughtbot/the-process, and three code searches that GitHub refused each time.
- Package registries and forums were not searched for tools.
