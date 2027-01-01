# The search

- [Why good tools stay hidden](#why-good-tools-stay-hidden)
- [Start from people](#start-from-people)
- [Words](#words)
- [Routes](#routes)
- [Lists, catalogues and benchmarks](#lists-catalogues-and-benchmarks)
- [Where GitHub search misleads](#where-github-search-misleads)
- [The pass for newcomers](#the-pass-for-newcomers)
- [Neighbours](#neighbours)
- [Read the log again](#read-the-log-again)
- [The held-back test](#the-held-back-test)
- [Keep a log](#keep-a-log)

## Why good tools stay hidden

Five surveys on one subject missed five tools that the reader then named.
Of their 124 linked rows, 106 were names from the instructions or from the agent's own words; a repository search brought 11.
**A survey that checks what you know already is not a search**, though each row has a link, a date and a license.

Afterwards, 60 broad queries found none of the five.
With exactly the right words two of them came first, but those words come from knowing the tool.
One step from a tool that the reader had named reached another of theirs for four of five; the same step from 19 tools that the surveys already had did so for two.
So neighbours help when they are the neighbours of something the reader likes, and no way finds everything.
The tests and their limits are in [the survey behind this skill](https://github.com/igorlino/agent-skills/blob/main/docs/tech-survey-survey.md).

Keep the origin of each row in your log: **given**, **recalled** or **found**.
A name from memory becomes a row only after a search or a request of this survey has returned it, and it stays "recalled".
If fewer than a third were found, the search is still to be done.
A high share proves only that you searched, and not that the finds are good.

## Start from people

With an example that the reader likes, do this first:

```bash
python3 scripts/survey-search.py --log DIR --around owner/repo other/repo
```

It lists what is one step away: what its README links, the owner's other repositories and newest stars, the same for the main contributors, and whoever mentions the name.
Look at the links of the README first: authors name their rivals and what they build on.
If the rest has nothing to do with the subject, one look is enough; go on to words.
A find with a handful of stars by an unknown author has no neighbours worth listing: follow the links of its README, and nothing more.
Read the descriptions, and take the best finds as the next seeds, once.
It prints the freshest 60 and keeps all in `hits.tsv`; `--match '\bphotos?\b|gallery'` prints only the rows with those words, and `\b` keeps `log` from finding every blog.

- The newest stars of the author of a small tool are a list made by somebody with that taste.
- A name that two seeds lead to is worth opening, whatever its stars.
- Ask the reader who sent them the examples and where they hear of tools: a person, a channel, a newsletter.
  Then read that source.
- Without an example, take the best find of the first keyword round as the seed.

These are public lists.
Use them to find tools, and do not write in the document who starred what.

## Words

First spend a few minutes on the vocabulary, before any real query: the headings of a curated list, and the topics and first lines of two or three obvious projects.

Then write ten to twenty terms, from these sources:

- **The function**, as a verb and an object: "remembers decisions", "lands branches".
  Two or three words: each further word has to match too.
  In two runs on tools for developers none of 68 queries of up to three words came back empty, and 40 of 174 longer ones did.
  In a third, on a lending library, 8 of 85 short ones did, six of them not in English.
- **Words that also mean software** drown the rest: "tool library" had 44,276 results, and its lists were about programming.
  Take the word that only this trade uses, such as "lending", and its word in other languages.
- **The thing it touches**: a file name, a protocol, an API, a command.
- **The pain**: what people write in an issue when they lack it.
- **Another trade** that solved it earlier: a control room, a newsroom, a theatre, a hospital ward.
- **The author's words**, from the READMEs of the examples.
  Write one query as the line with which a rival would describe itself.

After the first round, take the new words the results taught you and search once more.
That second round often brings the best finds.

Then write a second list without looking at the first, or have another agent write it, and join the results.
Two lists for one idea can share almost nothing.

A find from another trade has to carry something over.
Say the mechanism without the name of the product, and what stands for what here.
If you cannot, drop it; most comparisons fail this, and the few that hold are worth the search.

## Routes

Use at least three.
An empty answer says that this route cannot see it, not that it does not exist.

| Route | Good for | Blind for |
| --- | --- | --- |
| People: owners, contributors and their stars | Small tools of one taste | Other tastes, and people who star nothing |
| At home: own repositories, their history, features of products in use | What you have already, and what was tried before | Everything else |
| GitHub repository search | Names, descriptions, topics | Tools that describe themselves in other words |
| GitHub code search | A config file or an import that every such tool must contain | Young repositories it has not indexed |
| Package registries | Tools published as a library or a command | Applications |
| Plugin directories of WordPress, Drupal and the like | Tools for shops, clubs and offices, which often live inside a website | Everything that runs alone |
| GitLab, Codeberg | Projects that left GitHub or never were there | Most projects |
| skills.sh, for agent skills | Skills in repositories with another name | Everything else |
| Forums and "show" posts | Newcomers, and what people say after they used it | Quiet projects |
| Curated lists | A first map, and names that no query of yours contains | What is new or odd, and whatever came after the last edit |
| Catalogues and comparison sites | Which groups exist, what is like X | Whatever nobody entered |
| Benchmarks | Measured differences between known tools | Most fields, and most small tools |
| Web search | Products, articles, comparisons | Small repositories |
| Talks and changelogs | What practitioners do now | Whatever they do not talk about |

GitHub returns at most 1,000 results for a query.
Cut a large answer into slices by date (`created:2026-09-01..2026-10-31`) or by stars (`stars:0..25`), and read each slice.

GitHub allows 30 searches a minute, and 10 for code; `gh api rate_limit` shows what is left.
Agents that run at the same time share that quota.
A refused search is not an empty one: check the exit code, wait, and ask again.

`survey-search.py` runs the repository searches, waits when it is refused, and keeps the log.
It reads the first 100 results of a query; the slices are yours to cut, and it has no code search.
If you only want parts of other people's code to reuse, the skill [rotless-github-research](https://skills.sh/shambhavagrawal/rotless/rotless-github-research) goes further; it also describes a script for some twenty registries and sites.

For agent skills, ask the directory itself:

```bash
curl -fsS 'https://skills.sh/api/search?q=prior+art&limit=50' \
  | python3 -c 'import json,sys; [print(s["installs"], s["source"], s["skillId"]) for s in json.load(sys.stdin)["skills"]]'
```

For a forum, search Hacker News by its public interface, with two or three words:

```bash
curl -fsS 'https://hn.algolia.com/api/v1/search?query=log+viewer&tags=show_hn&hitsPerPage=20' \
  | python3 -c 'import json,sys; [print(h["points"], h["title"], h["url"] if h.get("url") else "") for h in json.load(sys.stdin)["hits"]]'
```

## Lists, catalogues and benchmarks

Somebody may have collected or measured the field already.
Find out early, and write down for each source who runs it, when it last changed, and what it leaves out.
If there is no benchmark, the document says so.

**Lists.**
Ask which lists name the projects that the reader likes, then read the close ones:

```bash
python3 scripts/survey-search.py --log DIR --lists owner/repo other/repo 'log viewer'
python3 scripts/survey-search.py --log DIR --read-list owner/awesome-list --match 'sqlite|offline'
```

`--lists` asks the index [awesome.ecosyste.ms](https://awesome.ecosyste.ms/) about a project, and GitHub about words.
Give it public projects only: the index sees the names.
`--read-list` shows what a list links and your searches have not brought.

- **Ask about the lesser-known candidate too.**
  A famous tool is in every general list, and the list of its own field drowns among them.
  In a test 36 lists named the famous one, and the only one on the subject was made by a machine; a smaller rival led to a good list at once.
- Give the short name that the field has for itself, in two words at most, and not a description of what you need.
- **Take the short list on your subject**, and not the famous one with thousands of entries.
- The entries of a benchmark or a catalogue are a list as well: enough for a small question, and a second source for a large one.
- Skip lists made by a machine: one owner with ten of them, all alike, sorted by stars.
- A list is somebody's choice and often an advertisement.
  Being on it proves nothing, and neither does being absent.
- Read lists after your own first queries.
  Their headings give you words, but their names are where everybody looks.

In a test on a finished survey with 5,733 repositories in its log, 14 lists added 1,411 more.
Two of them deserved a row in its table, and none changed the recommendation.
Both of the best finds of that survey were unknown to the index.
So lists widen a search and do not replace it.

**Catalogues** show which groups exist, which helps with the missing area: the [CNCF Landscape](https://landscape.cncf.io/), the [Database of Databases](https://dbdb.io/), [selfh.st](https://selfh.st/apps/).
For "what is like X": [LibHunt](https://www.libhunt.com/), [OpenAlternative](https://openalternative.co/), [AlternativeTo](https://alternativeto.net/).

**Benchmarks** exist for some fields: [ClickBench](https://benchmark.clickhouse.com/) for analytical databases, [ANN-Benchmarks](https://ann-benchmarks.com/) for vector search, [SWE-bench](https://www.swebench.com/) and [Terminal-Bench](https://www.tbench.ai/) for coding agents, [Artificial Analysis](https://artificialanalysis.ai/) for models.
[Jepsen](https://jepsen.io/analyses) tests what databases promise, and the [Thoughtworks Radar](https://www.thoughtworks.com/radar) is the opinion of one company.
For another field, search its name with "benchmark", "leaderboard" or "comparison", and look in the lists: many have a section for it.
Then judge the numbers as in [judge.md](judge.md#a-benchmark).

## Where GitHub search misleads

None of these gives an error.
Each was seen on 2027-01-01.

| You write | You get |
| --- | --- |
| `coding agents created:>=2026-01-01 created:<=2026-01-31` | Both joined, so the dates do nothing: 246,808 results, the same as without them. `created:2026-01-01..2026-01-31` gives 4,647 |
| `coding agents updated:>2026-09-01` | 0 results: there is no such qualifier, and GitHub looks for it as text. `pushed:` is the one |
| `gh search repos "a b c d"` | The exact phrase: 2 results. Without the quotes, each word counts for itself: 100 and more |

**The README is not searched unless you ask.**
`in:readme` helps or floods, and the rarity of the words decides:

| Query | Plain | With `in:readme` |
| --- | --- | --- |
| `stopping rule screening recall` | 0 | 1,904, with three known tools at places 47 to 83 |
| `capture-recapture stopping` | 2 | 37 |
| `project memory coding agents created:>2026-09-01` | 722, a wanted tool at place 19 | 323,185, half of the first 100 above 2,292 stars, and the tool gone |

So search plain first.
Add `in:readme` when that gives few results or none, and drop it again when the total passes about 2,000.
A limit on stars does not repair the flood.

## The pass for newcomers

Do it in every survey, and always when the reader asks for something novel.

1. Take the five best function terms.
2. Limit each to the last six months, and a second time to fewer than 50 stars.
3. Read the descriptions, not the numbers.
4. Keep what has an idea that no row has yet, even if it is small.

Stars measure how many people saw a thing.
They say nothing about the idea, and little about the work of the last month.

## Neighbours

Good tools know each other.
`--around` takes the first steps.
From each example and each strong find, also follow by hand:

- its cookbook, integrations and "works with" pages;
- its "alternatives", "inspired by" and credits;
- what it wraps or is built on, and what is built on it: the thing one layer down is often the better find;
- the authors of its plugins and of its best issues;
- its topics, when the description says little: one tool of the five calls itself "a genuinely good terminal", and only its topics name agents.

One step from every find is worth more than ten more queries.
Go a second step only from the best.

## Read the log again

A search can bring the right tool and the survey still miss it.
In one run the log held 3,070 repositories and the document named 18 of them.
Two tools made for exactly that reader were in the log, and nobody had looked at them.
In the next run, on another subject, the last reading before the recommendation brought a find that changed it.

1. Collect the words that you did not have when you searched: from the READMEs of the finalists, from the headings of your matrix, and from each must-have.
2. Filter the log with them: `survey-search.py --log DIR --saved --except survey.md --match WORDS --match WORDS`.
   A row has to match each `--match`, so give the subject in one and what the thing does in another.
   Before there is a document, leave out `--except`.
3. Read all that is left, and change the words until that is about 50 to 150 lines: a list cut off in the middle has only moved the problem.
4. Do it once for each kind of person, for each must-have, and for each hard limit, such as "no dependencies".
   One filter for everything brings back the kind you have already.
5. Open what fits, and give each one that you opened a row or one line with the reason against it.

**Then ask the READMEs.**
A description is one line, and some have none: in one log of 7,144 repositories 456 had nothing there, and no filter on descriptions can find those.

```bash
python3 scripts/survey-search.py --log DIR --readmes
python3 scripts/survey-search.py --log DIR --saved --except survey.md --readme 'contradict|disagree' 'verbatim|exact quote' 'no api key|stdlib'
```

The first command fetches the texts once, about 1,200 a minute, and uses little of GitHub's quota; start it in the background while you read.
The second works on the disk and shows the line that each pattern hit.

- Write one pattern for each must-have, with three or four ways to say it, and give four or five at once.
- More than about fifty matches means that the patterns are the words of the whole field.
  Add what only the right tool would say.
- A match is a word on a page, and not a feature: "no API key" may be about the demo.
  Check the finalists in their code.

**And sort them by the needs.**
A pattern finds only what you thought of.
`--rank` takes each need of the brief as a plain sentence, and sorts the same texts with the full text search of SQLite, which Python brings along:

```bash
python3 scripts/survey-search.py --log DIR --saved --except survey.md --rank 'stores a finding with its source and date' 'shows contradictions' 'runs without an account or a key'
```

- Give five to ten needs, one sentence each, in the words of the brief; add a run with the words that you learned later.
- It shows the first 25, each with the need that it fits best.
  Look at all of them: the order is a guess from words.
- It does not replace the patterns.
  In a test on two logs the first 25 of both together held 14 of the 17 good tools that were known, the patterns alone 10, and `--rank` alone 5.
  On a third log it put one of two overlooked tools in place 24, and the other in place 188.

In a test the survey behind that log had advised to build a small tool.
The READMEs showed one that did nearly all of it, without a description and with two stars, and the log had held it from the start.

Both readings cost no search, and they only repair the sifting: what no query brought is not in the log.
The words of the brief are not enough.
In that run they ranked neither of the two tools, and the words learned later put both among the first five; they were chosen by somebody who knew what was missing, so expect less.

Finds from other routes are not in this log; keep your own list of those.

Write the numbers in the document: found, matched and read, opened, kept.

## The held-back test

The test is for the kinds with candidates: Choose, Prior art and Explore.

1. Before you run the search, write down three to five items that must turn up.
   At most one of them is famous: the famous ones always turn up, and the test then says nothing.
   Spread them over the kinds of person and the must-haves of the brief.
   In one survey for a product owner and an engineer all five were tools for engineers, and the test was silent about the largest gap.
   Use examples of the user only if you did not use them as seeds.
   If you know no small ones, take two or three from a curated list or a forum thread, close it, and leave that source out of the search.
2. Search without their names.
3. Compare before you repair anything, because afterwards the script finds what you added by hand: `survey-check.py recall --log DIR --expect <item> <item>`.
   Name a document as well when there is one, and it says which items have a row.
   An item that the search brought counts as found, also when you set it aside afterwards, but only if no query held its name.
   Finds from other routes are not in the log of the script; add those by hand.
   The script cannot see that, so take off the ones you know: some names are also the words of the function, such as `process-compose`.
4. For each miss, find the word or route that leads to it, and run that for the whole area, not for the one item.

The test finds blind spots.
It is no measure: five of five does not mean that the survey is complete, so never print it as a percentage.
Whoever knows the items drifts towards their words.
If other agents search, keep the list from them; if you are alone, write all queries of the round first, then the list, and then run them.

Write the result in the document, misses included: "4 of 5 found; the fifth has no English description".
If everything was found at the first try, take smaller ones once.

## Keep a log

While you search, write down each query, its route, the number of results, and what it brought.
The log shows which route still gives something new, and it lets somebody repeat the survey.
Note the sources that did not answer as well: a rate limit looks the same as an empty result.
