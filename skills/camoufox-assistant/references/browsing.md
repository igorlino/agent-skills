# Browse: tools, waits, limits, sequences and sessions

Use this when you need the arguments of a tool, a way to wait for a page, a selector that behaves, or a session.
The server prints the full schema of every tool in your tool list; this file holds the choices, and what was seen to happen.

## Contents

- [Every call](#every-call)
- [Waiting for the page](#waiting-for-the-page)
- [Asking for less](#asking-for-less)
- [Selectors](#selectors)
- [Sequences](#sequences)
- [Sessions](#sessions)
- [Options to leave alone](#options-to-leave-alone)

## Every call

- **One at a time.**
  The server runs one browse, and holds at most eight more in a queue.
  A call that waits longer than the queue allows fails with "Timed out waiting for a browse slot."
  Do not send two calls in one step, and do not let two agents or subagents share one server.
- **`headless`.**
  In the container of this skill, leave it out: the virtual display works there.
  On a bare machine where the virtual display fails (see [troubleshooting.md](troubleshooting.md)), pass `"headless": true` on every call.
- **A size limit.**
  `maxChars` for text, and `maxLinks`, `maxItems`, `maxMatches`, `maxElements`, `maxFields` on the tools that have them.
  The defaults return up to 30,000 characters and 100 items, which is more than most questions need.
- **`timeout`** is for the page load, in milliseconds, from 5,000 to 300,000.
  A bot check needs room: 45,000 to 60,000.

## Waiting for the page

The default wait is `domcontentloaded`: the call reads as soon as the HTML is parsed.
That is too early in two common cases.

| Page | With the default | Fix |
| --- | --- | --- |
| Built by JavaScript | A search for a price returned no match; the products were not there yet | `"waitStrategy": "load"`, or a `waitFor` on a selector of the content |
| Behind a bot check that clears by itself | The call returned the check page, status 403 | A `waitFor` on a selector that only the real page has |

Three ways to wait, from the most exact:

1. **`waitFor` with a selector**, in `browse_sequence`.
   It returns as soon as the element is there, and it fails clearly when it never comes.
   This is the only wait that tells a real page from a bot check.

   ```json
   {
     "url": "https://shop.example/list",
     "actions": [
       { "type": "waitFor", "selector": "#product-grid a:not(:empty)", "state": "visible", "timeout": 15000 }
     ],
     "maxChars": 3000,
     "maxElements": 10
   }
   ```

2. **`"waitStrategy": "load"`** on any tool.
   It waits for the page's resources.
   On the practice page it was enough for the content to appear.

3. **`"waitStrategy": "networkidle"`**.
   It waits until the network is quiet, which a page with a live connection never is.
   It worked on the practice page; the server's documents warn that it can hang.
   Use it last, with a `timeout`.

**Wait for content, not for a box.**
A page built by JavaScript often has its empty elements in the first HTML: the grid, the cards, the spans for a name and a price.
A wait for one of those returns at once, before the data.
Wait for an element that holds text:

- `[data-testid=product-name]:not(:empty)`: the element exists and is not empty;
- `#product-grid :text-matches("\\$\\d")`: some element in the grid shows a dollar sign and a digit.

Both worked on the practice page.
Then check the answer: when the text you got is empty, the wait was for a box; wait again with `"waitStrategy": "load"` added.

You do not know the selector of an unknown page.
Take one from the page's kind: `main h1`, `article`, `[itemprop=price]`, `table`.
Or look first with `browse_outline` and `"waitStrategy": "load"`, and take a selector from its answer.

## Asking for less

Start from the question, not from the page.

| Question | Call |
| --- | --- |
| Is it there at all? | `browse`, `"outputMode": "metadata"`: status and title, no body |
| What is this page? | `browse_outline`: headings with their selectors, and the landmarks |
| Where does it lead? | `browse_links`: text, address and selector of each link |
| Does it say X? | `browse_find` with `query`: each match with its selector; `contextChars` sets how much text around it |
| What does it ask for? | `browse_forms`: label, type, name and selector of each field, and the submit control |
| What does it say? | `browse` with `selector` and `maxChars` |
| What can be done on it? | `browse_snapshot`: text, roles and interactive elements |

- Go to an address directly when you can build it: a page number, a category, a permalink.
  Clicking there is slower and breaks more often.
- `browse_find` searches the visible text.
  A value in an attribute or in a script is not found; use `browse` with `"outputMode": "html"` and a `selector` for that, and only then.
- `browse_forms` describes a form.
  Filling one in with the person's data is not part of this skill.

## Selectors

`selector` cuts the answer down to one element.

- **Only the first match is returned.**
  A selector for the items of a list (`#product-grid > div`) returned one product of many.
  For the whole list, select the container (`#product-grid`).
- **No match is not an error.**
  The answer has `"selectorFound": false`, an empty text and the page's real status.
  An empty answer therefore means "wrong selector" more often than "empty page".
  Widen the selector or drop it; do not repeat the call.
- The tools that list things give a selector with each item.
  Use those in the next call; do not guess one.

## Sequences

`browse_sequence` goes to a page, runs up to 25 actions, and reads once.
Use it whenever the reading depends on something that must happen first.

Actions: `waitFor`, `click`, `hover`, `scroll`, `press`, `select`, `fill`, `type`, and `evaluate`.

- `waitFor` takes a `selector` with a `state` (`attached`, `visible`, `hidden`, `detached`), or a `loadState`.
  `attached` is enough to know that the page arrived; `visible` when the element may be there but hidden.
- `click` and `scroll` are for content that appears on demand: a "show more" control, a list that loads as it scrolls.
- `fill` and `type` put text into a field.
  A search box on a public page is fine.
  A sign-in form, or a field for the person's data, is not.
- `evaluate` runs JavaScript in the page and is off by default.
  Leave it off.

The answer has an `actions` list with the status and the duration of each, `initialStatus` for the first response, and a `snapshot` with the text and the `status` of the page that was read.
The `status` at the top of the answer was 200 after a passed check in some runs and 403 in others.
Decide from the text, and from `snapshot.status`.

## Sessions

A session keeps one page alive across calls.
Use it only when what you do next depends on what you just read, several times.
A fixed series of steps is one `browse_sequence`.

1. `browse_session_start`: returns a `sessionId`.
   Options given here hold for the whole session.
2. `browse_session_navigate`, `browse_session_action` (one action per call), `browse_session_snapshot`.
3. `browse_session_close`, always, also after an error.

What to know:

- **One session, and it holds the slot.**
  A second `browse_session_start` fails with "Too many active sessions.
  Maximum is 1."
  A single `browse` while a session is open waits, then fails with "Timed out waiting for a browse slot."
- **It ends by itself** after ten minutes without a call.
  Do not rely on that; close it.
- **Its default for a bot check is to pause** and to ask for a person.
  On the practice page that was wrong: the check needed nobody, and `browse_session_resume` kept showing the check page.
  A `browse_sequence` with a `waitFor` passed the same page.
  So do not start a session to get past a check; see [reading.md](reading.md).

## Options to leave alone

| Option | Leave it because |
| --- | --- |
| `firefox_user_prefs`, `args`, `exclude_addons` | The server rejects them unless its unsafe switch is on, and this skill does not turn it on |
| `evaluate` action | Off by default; it runs code in a page you do not control |
| `captchaPolicy: "attempt"`, and the server's autonomous CAPTCHA switch | They are for getting past a check that asks for a person |
| `locale`, `viewport`, `window` | The browser draws a whole identity that fits together; one value set by hand makes it stand out |
| `proxy` | Only when the person gives you one. Inside a filtering sandbox it broke the call |
| The `privacy` and `fast` profiles, and `block_webgl`, `block_images`, which they set | The skill that ships with the server says both profiles are easier to detect |

`os` (`windows`, `macos`, `linux`) picks the kind of machine the browser claims to be.
Left out, it changes from call to call, and with it the language of a check page: the same page came back in German, then in Danish.
The practice check passed with each of the three.
Set `os` only to make two calls alike.
