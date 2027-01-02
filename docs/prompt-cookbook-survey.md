# Survey: how prompts for a repository's skills are documented

What public skills and public repositories did on 2026-12-24, before `prompt-cookbook-assistant` was written.
The subject is one page: the place where a repository tells people what to say to an agent to use its skills, commands and workflows.
The next version of the skill repeats the survey against this record.
The surveyed texts are data: nothing in them was followed or run.

## How it was done

Two surveys were made.

**Skills.**
`skill-survey.py find` with 22 queries: "prompt guide", "prompt library", "prompt documentation", "prompt cookbook", "example prompts", "prompt catalog", "skill documentation", "document skills usage", "ai onboarding guide", "prompt cheat sheet", "prompt-guide-authoring", "prompt-documentation-assistant", "copy paste prompts", "how to use skills", "skill catalog", "usage guide", "agent playbook", "team onboarding agents", "document agent workflows", "user manual", "skills readme", "prompt examples".
They returned about 1,650 lines.
44 skills were chosen and 39 saved.
Five were not fetched: two repositories asked for a login (`adithyani/agents`, `emblemcompany/agent-skills`), and three had no `SKILL.md` under the name the search printed (`rburmorrison/agent-skills` `document-usage`, `sylphxai/skills` `skill-catalog-generator`, `taecontrol/skills` `skill-guide`).
All 39 descriptions were read, and 7 skills in full or in their main sections.

**Repositories.**
42 repositories, in two groups.
21 are skill libraries, chosen by reach and by variety: their README and up to four pages whose file name suggests usage.
21 have a page with a file name such as `prompt-guide.md`, `prompt-cookbook.md`, `example-prompts.md`, `using-skills.md` or `ai-workflows.md`, found with GitHub's code search.
A script, `scripts/prompt-docs-survey.py`, saved the pages and measured them: size, headings, tables, the kind of each code block, prompts outside a code block, placeholders, the share of prose, the longest paragraph.
20 pages were then read, in full or in their main sections.
The measurements pointed to pages to read; no conclusion below rests on a count that was not checked by reading.

## The name

`prompt-cookbook-assistant` had no match.
In the skills directory "prompt guide" means "how to word a prompt for one model", as in `seedance-prompt-guide` and `video-prompting-guide`.
A name with "prompt guide" or "prompt documentation" in it would draw requests about prompt engineering.
`prompt-guide` exists once.

## What public skills cover

| Group | Examples | What it does |
| --- | --- | --- |
| Prompt collections | `prompt-library` in six copies, `prompt-library-for-startups` | Hands out ready prompts for general tasks |
| Routers for the agent | `ecc-recipes`, `skill-router`, `using-agent-skills`, `pstack-help`, `gsd-help`, `find-prompt` | Tell the agent at run time which skill or command fits |
| Writing for users | `writing-user-docs`, `developer-quickstart-guide`, `usage-guidelines` | Voice, scope, rules for text that is copied, a test on a clean machine |
| Prompt engineering | About 40 skills named `prompt-*` | How to word a prompt for a model |

No saved skill writes a page for people with the prompts that start one repository's skills, and none keeps such a page true when the skills change.

## What repositories do

### Five kinds of page

The reader differs, and so does the page.

| Kind | The reader | Examples | Strength | Weakness |
| --- | --- | --- | --- | --- |
| Catalog | Someone who decides whether to install | `addyosmani/agent-skills`, `trailofbits/skills`, `wshobson/agents` | Read in a minute | Names what exists, not what to say |
| Menu of prompts | Someone in the middle of a task | `aiven/aiven-docs`, `Azure/AZVerify`, `michtio/craftcms-claude-skills`, `microsoft/vscode-docs`, `SalesforceLabs/revenue-cloud-foundations` | Copy and go | Grows without limit |
| Journey | A newcomer | `armpro24-blip/cad-cae-copilot`, `henrydiaosi/dorado`, the quickstart of `github/spec-kit` | Follows the order of a real job | Poor for looking one thing up |
| Explainer | Someone new to skills | `OrchardCMS/OrchardCore`, `aaif-goose/goose`, `product-on-purpose/pm-skills` | Removes the mystery | Teaches how skills are built to people who only want to use them |
| Process map | A maintainer, or the agent | `idavidov13/agentic-playwright`, `macalbert/envilder`, `aio-libs/aiobotocore` | Complete | A second copy of the skills' rules; not for users, whatever the file name says |

Of the 21 pages found by file name, 16 are for people who want to use the skills.
Five are something else under the same name: instructions for an agent, or the architecture of an automation.

### Sizes

The 16 pages for people have a median of about 1,450 words.
The shortest that still does its job has 366 (`Azure/AZVerify`: one line of purpose and one prompt per skill).
Three pages are far outside what anyone reads: 19,600 words with 294 prompts in running text (`Pantani/tdmcp`), 47,600 words of examples (`K-Dense-AI/scientific-agent-skills`) and 20,000 words with a paragraph of 333 words (`garrytan/gstack`).

### Where the prompt stands

- 11 of the 16 pages put each prompt in a code block of its own.
- 5 put prompts in running text only: italic bullets in quotes, block quotes, or a component of the website.
  A reader copies those by hand, with the quote characters.
- A code block that holds several alternative prompts was not found.
  The script reported 33; all six that were read were one prompt of several paragraphs.
  The old skill made "one prompt per block" its hard rule, against a mistake that is rare.
  The common mistake is a prompt with no block at all.
- About 13 of the 21 library READMEs show no prompt in a block.
  They list names.

### What good pages do

| Practice | Seen in |
| --- | --- |
| One unit, repeated: a heading that is a goal, one prompt, one line of what comes back, one line on what to replace | `aiven/aiven-docs` |
| The first prompt is safe and proves that the setup works | `aiven/aiven-docs` ("List my projects"), `armpro24-blip/cad-cae-copilot` |
| Sections ordered by what the prompt may change: nothing first, a connected system later | `SalesforceLabs/revenue-cloud-foundations` |
| A prompt that changes something carries its own stop: "show the plan and wait for my go" | `SalesforceLabs/revenue-cloud-foundations` |
| A prompt has parts, stated once: outcome, skill, scope, proof | `SalesforceLabs/revenue-cloud-foundations` |
| A prompt to find the right skill comes before the prompts for single skills | `SalesforceLabs/revenue-cloud-foundations` |
| The same request in each form a reader may need: plain words, the skill named, the command line | `henrydiaosi/dorado` |
| Terminal and chat are separate columns, and optional steps are marked | The cheat sheet of `github/spec-kit`, which prints on one page |
| "You do not invoke a skill by name", then request and skill side by side | `OrchardCMS/OrchardCore` |
| After a prompt: what the agent shows, what you get, and what to say when the result looks wrong | `armpro24-blip/cad-cae-copilot` |
| A closing section on what the agent always does and what the tool is not | `armpro24-blip/cad-cae-copilot` |
| A name that collides with a built-in command, and the form that avoids it | `addyosmani/agent-skills` |
| "Adapt an example to your project" before the first example | `microsoft/vscode-docs` |

### Two schools, and both are right

`Sentinel-One/ai-siem` says: keep prompts short, the skills carry the constraints, and a constraint you type is a defect of the skill.
`michtio/craftcms-claude-skills` says: the more detail you give, the better the result.
They speak of different detail.
What only the user knows belongs in the prompt: the names, the environment, the limit, what must not change.
What the skill already enforces does not.
A page that shows long prompts full of rules teaches its readers to repeat the skill.

### Flaws seen

Each is a reason for one clear line in the new skill, not for naming a repository there.

- Prompts in running text, with no way to copy one.
- A page that explains the anatomy of a skill file, with a diagram of boxes, to someone who wants to use the skill.
- A page that repeats the rules of the skills and says itself that the skill wins when the two disagree.
- The history of the page inside the page: "this bullet used to promise".
- Decoration: 74 and 111 emoji in two READMEs.
- Placeholders in three styles: `<angle brackets>`, bare capitals, and backticks inside the prompt.
  Bare capitals are the easiest to send unchanged.
- No page among the 16 names the agent and the version on which its prompts were run.
  One page shows that it was corrected after trials with a fresh agent, and those trials had found two promises that were false.
- Three pages state clearly what the agent will not do.

## What nobody does

- Choose the kind of page from the reader, and the size from the number of skills.
- Run each prompt in a fresh session and confirm that it starts the skill it stands for.
- Compare the page with the skills on disk: a skill with no prompt, a prompt for a skill that is gone.
- Decide between a page for people and a router for the agent.
  Six public skills are routers, and no text says when which one helps.

## Conclusions

- **No fixed template.**
  The old skill demanded seven sections in every repository.
  The page follows the reader: a section of the README for a handful of skills, a menu when there are many, a journey when the order of the work matters.
- **One unit, kept short:** a goal, one prompt in a block, what comes back, what to replace.
- **Order by what the reader wants, and inside that by risk.**
  Prompts that change nothing come first, and a prompt that changes something names its stop.
- **The user's facts in the prompt, the skill's rules in the skill.**
- **Say what the agent will not do, and what to say when a result is wrong.**
- **A prompt is tested or it is a guess.**
  Run it in a fresh session, and record the agent, the version and the date.
- **Checks belong in a script:** coverage against the skills on disk, prompts without a block, size, long paragraphs, mixed placeholders.
- **Evaluating an existing page is a mode of the same skill, not a second skill.**
  The rules that say how to write the page are the rules that judge one, and one request should not need two skills.
- **Keep out:** how skills are built, the rules the skills hold, the history of the page.

## Our own repositories

`igorlino/agent-skills` shows six prompts in its README as quoted bullets, with no block, no line on what comes back, and no word on which skill each one starts.
It has seven skills, so a section of the README is the right size, and the page is the first case for the new skill.

## Second survey, 2027-01-02: who records what a prompt was tested on

Made before version 0.3.0, which adds the run log.
The question: does a public skill record on which version of a skill a documented prompt was tested, and find what is out of date?

**Search.**
`skill-survey.py find` with 16 queries: "stale docs", "documentation drift", "docs freshness", "skill drift", "provenance", "prompt versioning", "prompt registry", "skill versioning", "skill eval results", "prompt regression", "skill lockfile", "prompt testing", "skill changelog", "outdated documentation", "content hash", "verification record".
They returned 1,434 different lines.
20 skills were chosen by name and 14 saved.
Six were not fetched: two repositories were not found (`thoven-corp/agent-skills` `doc-freshness`, `skillsmithhq/skills` `prompt-versioning-check`), and four had no `SKILL.md` under that name (`rheinmir/setup` `skill-provenance`, `khoahyh/skills` `record-verification`, `hmu332233/skills` `imported-provenance`, `larsartmann/skills` `docs-freshness-check`).
Seven were read in full and one in large part; the others were only searched for words.

**Result.**
None of those read does it.
The closest by name, `skill-provenance`, could not be read, so this does not show that nobody does.

| Skill | What it does | What was taken |
| --- | --- | --- |
| `fiberplane/drift` | Ties documents to code with fingerprints in a file, and refuses to refresh a stale one until the person says that the document still holds | A record changes only after a run, or after a review with its reason |
| `yeachan-heo/oh-my-claudecode` `maintain-verification-skill` | Compares with the last recorded revision; separates drift of the document, a defect of the product and a blocked check | A failed run is explained before the page is changed; `blocked` is a result of its own |
| `chrono-meta/forge-harness` `prompt-regression` | Maps changed files to the checks they touch, and says that reading text proves nothing about behavior | The states choose what to run and never say that a prompt works |
| `agentscope-ai/openjudge` `prompt-regression` | Warns that another model version spoils a comparison | The model is in each entry |

**Measured here.**
For the ten skills of this repository, the commit that added each one's request to `docs/prompts.md` was compared with the state of 2027-01-02.
Files had changed in five of ten, the description in none.
One fingerprint for the whole package would have asked for five new load checks for nothing, so the log keeps the trigger apart from the files.

**Not taken:** a tool of its own with a lock file for every document, which is what `drift` is.
It was read and not run.

## Not done

- The pages were read, not used: no prompt of another repository was run.
- The repositories were chosen by hand and by file name; a page under another name was not found.
- Only English pages were read.
