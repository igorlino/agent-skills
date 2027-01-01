# The search

- [Why good tools stay hidden](#why-good-tools-stay-hidden)
- [Start from people](#start-from-people)
- [Words](#words)
- [Routes](#routes)
- [Where GitHub search misleads](#where-github-search-misleads)
- [The pass for newcomers](#the-pass-for-newcomers)
- [Neighbours](#neighbours)
- [The held-back test](#the-held-back-test)
- [Keep a log](#keep-a-log)

## Why good tools stay hidden

Five surveys on one subject missed five tools that the reader then named.
Their sessions were taken apart on 2027-01-01.

| What was tested | Result |
| --- | --- |
| Where the 124 linked rows came from | 106 were names that the agents had before they searched: 53 from their instructions, 53 from memory. A repository search brought 11 |
| The same queries without the sort by stars, 100 results each, and again for small and young projects | None of the five |
| 60 queries written blind for the subject, each of them twice, half of them from a list of daily jobs | About 5,000 repositories, none of the five |
| The stars of one: 61,596 | Famous, and missed as well |
| A short query for exactly what one of them does, written by somebody who knew it | Found at the first place, for two of five |
| One step from a single one of the five: its owner, its contributors, its name | Another of the five, for four of five seeds, among 170 to 705 repositories |

- **A survey that checks what you know already is not a search.**
  It looks like one: each row has a link, a date and a license.
- **The sort by stars was not the cause.**
  Nobody had asked for what those tools do.
- **More words do not repair it.**
  A busy subject has thousands of projects, and a query finds the one you can describe already.
- **People and neighbours are the better route** when the reader has a taste.
  The five were named by one person, so they were likely to be near each other; taste works like that.

So do not promise to find everything.
Find things as good as the examples, and say how you looked.

Keep the origin of each row in your log: **given**, **recalled** or **found**.
If fewer than a third were found, you have checked what was known, and the search is still to be done.

## Start from people

With one example that the reader likes, do this before any keyword:

```bash
python3 scripts/survey-search.py --log DIR --around owner/repo other/repo
```

It lists what is one step away: the owner's other repositories and newest stars, the same for the main contributors, and whoever mentions the name.
Read the descriptions, and take the best finds as the next seeds, once.
It prints the freshest 60 and keeps all in `hits.tsv`; `--match 'photo|gallery'` prints only the rows with those words.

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
  Two to five words: each further word has to match too, and a whole sentence finds nothing.
- **The thing it touches**: a file name, a protocol, an API, a command.
- **The pain**: what people write in an issue when they lack it.
- **Another trade** that solved it earlier: a control room, a newsroom, a theatre, a hospital ward.
- **The author's words**, from the READMEs of the examples.

After the first round, take the new words the results taught you and search once more.
That second round often brings the best finds.

Then write a second list without looking at the first, or have another agent write it, and join the results.
Two lists for one idea can share almost nothing: in one test on 2027-01-01, 1 of 224 results.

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
| Forums and "show" posts | Newcomers, and what people say after they used it | Quiet projects |
| Curated lists | A quick first map | Whatever came after the last edit |
| Web search | Products, articles, comparisons | Small repositories |
| Talks and changelogs | What practitioners do now | Whatever they do not talk about |

GitHub returns at most 1,000 results for a query.
Cut a large answer into slices by date (`created:2026-09-01..2026-10-31`) or by stars (`stars:0..25`), and read each slice.

GitHub allows 30 searches a minute, and 10 for code; `gh api rate_limit` shows what is left.
Agents that run at the same time share that quota.
A refused search is not an empty one: check the exit code, wait, and ask again.

`survey-search.py` does all of this, and keeps the log; `--help` explains it.
If you only want parts of other people's code to reuse, the skill [rotless-github-research](https://skills.sh/shambhavagrawal/rotless/rotless-github-research) goes further on this one route.

For a forum, search Hacker News by its public interface, with two or three words:

```bash
curl -fsS 'https://hn.algolia.com/api/v1/search?query=log+viewer&tags=show_hn&hitsPerPage=20' \
  | python3 -c 'import json,sys; [print(h["points"], h["title"], h["url"] if h.get("url") else "") for h in json.load(sys.stdin)["hits"]]'
```

## Where GitHub search misleads

None of these gives an error.
Each was seen on 2027-01-01.

| You write | You get |
| --- | --- |
| `created:>=2026-01-01 created:<=2026-01-31` | Both joined, which is everything: 246,701 results. `created:2026-01-01..2026-01-31` gives 4,647 |
| `updated:>2026-09-01` | 0 results, because there is no such qualifier. `pushed:` is the one |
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

## The held-back test

1. Before the search, write down three to five items that must turn up.
   At most one of them is famous: the famous ones always turn up, and the test then says nothing.
   Use examples of the user only if you did not use them as seeds.
   If you know no small ones, take two or three from a curated list or a forum thread, close it, and leave that source out of the search.
2. Search without their names.
3. Compare before you repair anything, because afterwards the script finds what you added by hand: `survey-check.py recall survey.md --expect <item> <item>`.
   Only a row in the matrix counts as found, and only if no query held its name.
   The script cannot see that, so take off the ones you know: some names are also the words of the function, such as `process-compose`.
4. For each miss, find the word or route that leads to it, and run that for the whole area, not for the one item.

The test finds blind spots.
It is no measure: five of five does not mean that the survey is complete, so never print it as a percentage.
Whoever knows the items drifts towards their words.
If other agents search, keep the list from them; if you are alone, write all queries of the round first and the list after it.

Write the result in the document, misses included: "4 of 5 found; the fifth has no English description".
If everything was found at the first try, take smaller ones once.

## Keep a log

While you search, write down each query, its route, the number of results, and what it brought.
The log shows which route still gives something new, and it lets somebody repeat the survey.
Note the sources that did not answer as well: a rate limit looks the same as an empty result.
