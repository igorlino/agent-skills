# Shapes: repositories that are not the simple case

Use this when the repository does not look like "a handful of skills and no page yet".
Each part comes from a trial of this skill on a public repository in December 2026: sixteen were tried, and thirteen of them had prompts on some page already.

## Contents

- [Many entry points](#many-entry-points)
- [Plugins, packs and profiles](#plugins-packs-and-profiles)
- [Entry points that are not files](#entry-points-that-are-not-files)
- [Entry points that are not for users](#entry-points-that-are-not-for-users)
- [Several agents](#several-agents)
- [Prompts on several pages](#prompts-on-several-pages)
- [Generated pages, translations and old trees](#generated-pages-translations-and-old-trees)
- [Skills that load by themselves](#skills-that-load-by-themselves)
- [Prompts that need a live system](#prompts-that-need-a-live-system)

## Many entry points

With 50 or 500 entry points, a unit for each is a page nobody reads.

- The unit is a goal.
  List what readers come to do, and give each goal one unit with the entry point that serves it best.
  Fifteen to thirty goals is a menu that can still be searched by its headings.
- Make the first unit the question to the agent: which of these fits what I want to do?
- Do not aim at full coverage, and say so in the plan.
  Name what gets no unit and why, and pass those names to the check with `--leave-out`, or count one directory with `--scope`.
- Which goals come first is the owner's knowledge, not yours.
  It is a question of step 2.
  Until it is answered, take the groups the repository already uses, such as the categories of its catalog, and one or two goals in each.

The repository's own catalog can stay as it is.
A table of every skill says what exists; the menu says what to type.

## Plugins, packs and profiles

What is on disk is not what a user has.

- Find out what a default install gives: one plugin of forty, a core pack, a profile.
  The page starts with that, and marks each unit that needs more with what it needs.
- In an agent with plugins, a command is called with the plugin's name in front, and two plugins can hold a command of the same name.
  The inventory marks those `[same name, other content]`; the unit shows the full call.
- For a page that belongs to one plugin, check it with `--scope <the plugin's directory>`.
  Without a scope the check compares one plugin's page with the whole repository.

## Entry points that are not files

The inventory lists skills, commands, prompt files and agents.
A person may start something else:

| What | Where to find it | On the page |
| --- | --- | --- |
| Tools and prompts of an MCP server | The server's source or its own list of tools | The unit names the tool or the server in the line under the block; the request is in plain words |
| A command-line program | Its help | Keep what is typed in a terminal apart from what is typed to the agent |
| Commands an installer writes into the user's project | The templates they are made from | Show the name the user gets, which can differ from the template's file name, and differ between agents |
| The product itself, with skills only behind it | The install page: are the skills installed at all? | Ask the owner whether the skills are part of what a user has |

The check cannot count these.
Say in the plan which of them the page covers, as read or inferred.

## Entry points that are not for users

Nothing on disk marks most of them, so propose a list and ask.
Read first what the repository ships: the manifest of its plugin or marketplace (a `plugin.json` can list the skills), the list of files in its package, its install script.
A description that says "deprecated" or "never invoke" is marked in the inventory.
Skills under the repository's own `.claude` or `.agents` directory usually serve the people who work on it, and the skills it ships lie elsewhere.

| Kind | Sign | On the page |
| --- | --- | --- |
| A tool of the maintainers | Its description speaks of releases, reviews of this repository, building skills | No unit |
| A router, or a skill that loads in every session | Its description says "always", or it names the other skills | No unit when the agent calls it; when the documents tell people to call it, it is the front door and the first unit |
| An agent that other skills call | It lies under `agents`, and no document tells a person to call it | No unit, unless the owner says that users call it; then one group of its own |
| A fixture, a template, an example | It lies under a directory for tests or templates, or its name is a placeholder | No unit; leave it out of the count |
| A generated copy | The same skill under a second directory for another agent | One unit; the inventory merges identical copies |

## Several agents

A repository can support twenty agents, and a call can be `/name`, `$name` or `/plugin:name`.

- The plain request is the same everywhere.
  It is the first form of every unit for that reason.
- Show calls for the agents the owner named in step 2, in one table of forms near the top or the end, not three variants under every unit.
- Test in one or two agents, and write on the page which.
  A page that claims twenty agents and was run in none is a guess twenty times.
  Propose the agent that the install page puts first.
- When an agent needs another install path or another directory, that belongs to the install page; link to it.

## Prompts on several pages

A README section, a guide, a quickstart and a set of how-to pages can each show prompts.

- Give each page one reader, as in step 3, and let one page own each prompt.
  The others link to it, or keep at most the first three units.
- One page for each skill and none across them is a reference.
  Keep it, and put a menu in front that links into it.
- When the pages exist and serve different readers, keep them.
  Repair each as what it is, and check that the same prompt is worded the same way wherever it stands.
- Which page is the source is a question for the owner when the files do not say.
- When two pages disagree, for example on how a command is called, or on whether to name a skill, that is a finding and a question.
  Do not choose one in silence: a reader copies whichever they find first.

## Generated pages, translations and old trees

- A page with a line such as "generated, do not edit" is changed at its source.
  Find the source before the plan names a file.
- Two documentation trees: find which one the site is built from, in the site's configuration or its README.
  The check ranks pages by their prompts, not by whether anybody still reads them.
- Translations: change the language that the owner calls the source, and name the other pages as out of date in the plan.
  Do not translate prompts unasked; a translated prompt is a new prompt and needs its own test.
  `pages` leaves out files with a language in their name, and directories named like a language next to a directory `en`.
- A page that mixes two languages serves two readers.
  Ask whether both are meant; if so, one prompt in each language under the same heading, each in its own block.
- Old and new names on the same pages: ask which are current, and whether the old ones still work.
  A page that documents a call that is gone costs a reader more than a missing page.

## Skills that load by themselves

Some repositories are built so that the user types nothing special.
The page is still worth having, and it is short:

- one sentence that the skills start when the request fits;
- a handful of requests with the skill each one starts, as proof and as a model;
- how to name a skill when it does not start, and what to say when the wrong one did.

Ask the owner before adding prompts for skills they want to stay invisible.

## Prompts that need a live system

A prompt may need a cloud subscription, a tenant, a running program or credentials.

- Ask where a test may run: a scratch project, a test tenant, a sandbox account.
  Without such a place the unit is not tested, and the page says so.
- Order by risk counts double here: prompts that only read come first, and a prompt that changes the live system carries its stop.
- A first unit that needs no login proves the setup with nothing at stake.
