# The brief

- [What it holds](#what-it-holds)
- [Questions worth asking](#questions-worth-asking)
- [Read the examples](#read-the-examples)
- [The goal and the method](#the-goal-and-the-method)

## What it holds

Half a page, written before the first search and shown to the user.
Begin it with the request in one sentence of your own, and with what you leave out.
In one survey "store the knowledge" was read as "store the list of repositories", and the first round of searches answered a smaller question than the user had asked.

| Part | A good entry |
| --- | --- |
| Decision | "Which base do we fork or extend, or do we start from nothing?" and not "agent frameworks" |
| Reader | Who decides, and what they know already |
| Taste | Examples they like, and what those have in common |
| Must-haves | Three to six, each one testable: "runs without a hosted service" |
| Deciders | The two or three of them that will settle it, and the smallest fact that would turn the answer |
| Out | What the survey leaves alone, so that the gap is a choice |
| Known | What they use, tried or rejected, so that no row is wasted on it |
| Result | The form, the place, and whether it is public |

A must-have that no candidate could fail is not a must-have.
One that only describes what you have today is not one either: write the goal in a sentence without the current design, and strike each must-have that the sentence does not need.
[One survey](https://github.com/WisewareOrg/meta-wisekiosk/issues/223) scored ten test runners on what the old pipeline did; the same day the owner called the old framework a false premise and cut the goal to two commands.
A nice-to-have never removes a candidate.

## Questions worth asking

Ask when the sign is there, at most four, in one round.
If nobody answers, go on with the proposal and write it in the document as an assumption.

| Sign | Question | Proposal when there is no answer |
| --- | --- | --- |
| A topic and no decision | What will you do with the answer? | Choose what to reuse for the work that the request names |
| No example | Name two or three tools you like, in any area. What do you like about them? | Take the tools their repository already uses |
| Examples, without where they come from | Who showed you these, and where do you hear of tools? | Start from the authors of the examples |
| "Modern", "novel", "interesting" | May a find be young and unproven, if the risk is stated? | Yes |
| Nothing about running things | May I install and try the two best, in isolation? | No: write the trial, and do not run it |
| The result goes into a repository | Is it public? | Write it so that it could be |

## Read the examples

An example is the strongest input there is.
Before you search, open each one and write down:

- what it does, in the words of its author, because these are the words its relatives use;
- what it refuses to do;
- its age, its size and who makes it: one person's tool of two months says that maturity is not what the reader looks for;
- what it builds on, and what it names as an alternative.

When there is no example and nobody answers, make a guess you can correct: search for a short while, show six to eight finds of different kinds in the chat, and ask which two are the reader's kind.
Do it before the long reading.
It costs a minute, and a survey in the wrong taste costs the whole survey.

Then write one sentence about what the examples share.
That sentence is the taste, and the brief is wrong without it.

Split each example into facets, and give each facet a search of its own:

| Facet | The question |
| --- | --- |
| Problem | What does it solve, and for whom? |
| Route | How does it solve it: which technique, which stack? |
| Form | Is it a library, a command, a service, a plugin? |
| Home | Which community or platform does it live in? |
| Signature | Which one unusual choice would you mention first to a friend? |

The signature is the easiest to forget and often finds the closest relatives.
For each find, say which facets it shares and what it does differently.
The facets come from [repo-compass](https://github.com/exordor/repo-compass), a skill for finding repositories like a given one.

## The goal and the method

The user often names a method: "a vector database for our notes".
The goal is behind it: "find the note again".
Write both down, and search for two things:

- has something already replaced that method?
- what reaches the goal today without using any of its words?

An attractive find must not change the goal either.

An "explore" survey written like a "choose" survey is a common disappointment: safe, complete, and without one surprise.
A request for a new project usually holds both; keep them apart in the document.
