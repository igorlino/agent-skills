# Kinds of page: the form follows the reader

Use this when choosing the form of a page, its size and its parts.
The kinds come from a reading of 42 public repositories in December 2026; the sizes are what was seen there, not limits.

## Contents

- [Five kinds](#five-kinds)
- [A section in the README](#a-section-in-the-readme)
- [A menu](#a-menu)
- [A page that can be scanned](#a-page-that-can-be-scanned)
- [A walkthrough](#a-walkthrough)
- [A cheat sheet](#a-cheat-sheet)
- [Pages that are not for users](#pages-that-are-not-for-users)
- [Entry points that need a name](#entry-points-that-need-a-name)
- [Size](#size)

## Five kinds

| Kind | The reader | Strength | Weakness |
| --- | --- | --- | --- |
| Catalog | Decides whether to install | Read in a minute | Names what exists, not what to say |
| Menu | Is in the middle of a task | Copy and go | Grows without limit |
| Walkthrough | Is new | Follows the order of a real job | Poor for looking one thing up |
| Explainer | Is new to skills as such | Removes the mystery | Teaches how skills are built to people who want to use them |
| Process map | Maintains the skills, or is the agent | Complete | A second copy of the skills' rules |

The first three are for users.
A catalog becomes useful to them when each row gains one prompt: that is the README section below.
The last two are dealt with under [Pages that are not for users](#pages-that-are-not-for-users).

## A section in the README

For a repository with few entry points, and a reader who decides whether to install.

- One unit for each entry point, or one for each goal when two skills serve the same goal.
- Put it after the install section: a prompt is of no use before the skills are there.
- Keep the table of skills if the README has one.
  The table says what exists, the section says what to type.
- When the section passes a screen or two, it has become a menu: move it to a page and leave the first three units with a link.
- Near eight entry points both forms fit.
  Keep the one the repository has, if it serves its reader.

## A menu

For many entry points, and a reader who is in the middle of a task.

- Group by the reader's goal, with headings a reader would search for: "Review a change", not the name of a plugin.
- When there are more groups than fit one screen, start with a list of the groups.
- When the reader cannot know which skill fits, make the first unit a prompt that asks the agent which one does.
- State once, at the top, how a prompt is meant: copy it, replace what is marked, and add your own facts.
- A menu grows with every skill.
  Give one unit to each goal, and leave variations out: three wordings of one request are two too many.

## A page that can be scanned

A page of ten units that all look alike is read by nobody: heading, block, three sentences, ten times.
The content can be right and the page still plain.
This holds for a menu, and for a README section in a smaller measure.

- **Start a menu with a table of the units**: the goal as a link to its unit, the entry point, and what the prompt changes.
  The reader finds a row and jumps.
  The table holds no prompt: a prompt in a cell cannot be copied, so the table is an index and each unit keeps its block.
  When the units cover several topics, add a column for the topic, in one or two words, so that a reader can find a row by it.
  Give each column a heading that says what its cells hold: "What to expect" over "Changes nothing" can be read alone, "The agent" cannot.
- **Give each unit a tag line** above its block, as step 4 of `SKILL.md` shows it: the entry point, and what the prompt changes.
  A unit that is reached by a link then stands alone, without the heading of its group.
- **Name the groups by what the prompts change**, in two or three words, with one sentence under the heading on what that means for the reader.
  Three headings that start with the same words read as one.
- **Set apart what must not be missed**: the meaning of the mark for a fact to replace, a prompt that needs the skill named, the line on what was tested.
  On GitHub an [alert](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#alerts) does that; where the page is shown elsewhere, find out how that place shows one, and use a short paragraph of its own when it shows the marker as text.
  Two or three on a page: when every unit carries one, none stands out.
- **Put limits that belong to one entry point in a table**, entry point and limit.
- In a README section, with no headings for the units, put the goal in bold on the tag line.

Leave out what costs the reader more than it gives:

- a fold (`<details>`) around the prompts: the page exists to show them;
- an emoji or a badge on every heading: when every heading carries one, it marks nothing;
- a second wording of what the tag already says, in a sentence under the block.

The check has one sign for a plain page: the hint `no-index`, for a page of many prompt blocks with no table above the first.
It does not measure the share of sentences in a page: a section that gained tag lines scored worse on that measure than the plain one it replaced.
It reads the heading above a block, the paragraph that touches the block from above, and the lines under it.
A name that stands only in the index table, or in a list, does not count as next to a prompt.

## A walkthrough

For a newcomer, when the work has an order: commands that follow each other, or a first run that needs setup.

- One path from the install to a first result, with the real order of the prompts.
- After each prompt: what the agent shows, and what the reader does next.
- Say what to type when the result of a step looks wrong.
  That is the sentence a newcomer lacks.
- Mark the steps that can be left out.
- Do not use a walkthrough as the only page of a large repository: a reader who needs one prompt has to read the whole path.
  Link to a menu or a cheat sheet at the end.

## A cheat sheet

For someone who uses the commands every day.

- One table that fits one screen and prints on one page.
- Keep what is typed in a terminal and what is typed to the agent in separate columns.
  A reader who mixes them up gets an error from one or silence from the other.
- A cheat sheet lists names and arguments; it does not need a line of outcome for each row.
  It is the one form where a table replaces the units.

## Pages that are not for users

A file named like a prompt guide can hold something else.
Of 21 such files that were read, five did.

| What the page is | Sign | What to do |
| --- | --- | --- |
| Instructions for the agent | It says "you" to the agent, or lists rules and steps to follow | It belongs with the agent's instruction files. Say so, and do not rewrite it as a page for users |
| A process map | It describes how the skills work together, with no prompt to copy | Leave it to the maintainers. If users need a page, that is a new page |
| An explainer of skills | It shows the parts of a skill file | Cut it to what a user needs: skills load by themselves when the request fits, and how to name one when they do not. Link to the agent's own documents for the rest |
| A reference of every skill | The headings are names of skills, with a long part for each | Leave it as the reference. A reader with a goal needs a menu in front of it |
| A page for the person with a part for the agent in it | A block of rules or a map of files addressed to the agent, before or between the prompts | Judge the part for the person alone, with `--section`, and propose to move the other part to the agent's instruction file |
| Prompts for a chat with the tool's output | The prompts ask a model about a file the tool made, and start no skill or command | Outside the count of entry points: the script says that it names none, and that is right. The rules for a unit still hold |
| A note of the maintainers | It lies under a directory for plans, designs or research, and quotes prompts as material | Not a page at all for this purpose; `pages` leaves the usual directories out and can still list one |

The clearest sentence seen for the explainer's one useful point: you do not call a skill by its name; you ask for what you want, and the page shows request and skill side by side.

## Entry points that need a name

The inventory marks what it can read from a skill's metadata.

| Note | Meaning | On the page |
| --- | --- | --- |
| `[by name only]` | The skill has `disable-model-invocation: true`: in Claude Code it starts only when the person calls it | Show the call, not a plain request |
| `[agent only]` | The skill has `user-invocable: false`: the person cannot call it | No unit. Mention it only where a reader would wonder what did the work |
| `[internal]` | The skill has `metadata.internal: true`: the skills CLI does not list it | No unit, unless the page says how to install it by name |

The first two are fields of Claude Code, as its page on skills described them on 2026-12-24: <https://code.claude.com/docs/en/skills>.
Other agents ignore them, so look up what a field does in the documents of the agent the page is written for.

The same fields on a command are not marked: a command is always called by name.
Tools of the maintainers, routers and agents that only other skills call carry no field at all; `references/shapes.md` lists their signs.

A command or a prompt file is always called by name.
Its unit shows the call with its arguments, and a line that says what each argument is.
When a command has the name of a built-in command of an agent, show the longer form that avoids the clash, and say why.

When the same request can be made in several ways, show them only where the reader needs the choice:

| Form | Show it when |
| --- | --- |
| Plain words | Always, when the test showed that it starts the skill |
| The skill named in the request | The plain form starts it in some runs and not in others, or two skills answer similar requests |
| A command | The entry point is a command, or the reader works from a terminal |

## Size

What was seen in 16 pages for users:

- The median was about 1,450 words.
- The shortest that still did its job had 366: one line of purpose and one prompt for each skill.
- Three pages had 19,600, 20,000 and 47,600 words.
  One of them held 294 prompts in running text.

Nobody counts words while reading, so judge the size by these instead:

- Can the reader find their goal from the headings alone?
- Does every unit fit a screen?
- Is there a paragraph that a reader must finish before reaching a prompt?
  Move it under the prompt, or cut it.
- Does the page hold what another file owns: the install steps, the rules of a skill, the list of changes?
  Link to that file.
