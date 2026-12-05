# Diagnose and decide: why the fetch failed, and whether a browser is the answer

Use this when a plain fetch of a page failed or came back without the content.
A browser is one of several answers, and for some failures it is the wrong one.

## Contents

- [One request, read carefully](#one-request-read-carefully)
- [The failures and their answers](#the-failures-and-their-answers)
- [Two failures that look alike](#two-failures-that-look-alike)
- [Cheaper routes](#cheaper-routes)
- [Decide](#decide)

## One request, read carefully

```bash
bash scripts/fetch-diagnose.sh "<url>" "<words the wanted content holds>"
```

The script sends one request with `curl` and prints the status, the final address after redirects, the size, the title, the signals it saw, a verdict and the next step.
Give it the second argument when you know a piece of the content that nothing else on the page holds: a product name, a value, a sentence of the article.
With it, the script says whether the visible text of the plain answer holds the content, which is the only question that matters.

Choose that text with care.
A general word (the kind of thing, a currency sign, "price") is also in the menus, the headings and the templates of a page that has no content yet, and a match on it proves nothing.
When you are asked for the content because nobody knows it, leave the argument out; the script then judges by the other signals.

The line `data-hints:` lists addresses in the page that may hold its data.
Read [Cheaper routes](#cheaper-routes) before you start a browser for such a page.

The verdict is a reading of one answer.
The line `signals:` shows what it was read from, so that you can disagree with it.
When the verdict does not fit what the person reported, believe neither: look at the signals and at the answer itself.

To read a page that needs no browser, put `--text` in front of the address:

```bash
bash scripts/fetch-diagnose.sh --text "<url>"
```

It prints the same lines and then the visible text of the page, 4,000 characters unless `FETCH_DIAGNOSE_TEXT_CHARS` says otherwise.
That is one guarded request; the by-hand `curl` below has no guard, so do not use it for an address nobody vouches for.

Four things to know about the script:

- **It exits with 0 whenever it printed a verdict**, also for `gone` or `unreachable`.
  Read the verdict, not the exit code.
- **It waits up to 20 seconds** for each request; `FETCH_DIAGNOSE_TIMEOUT` changes that.
- **It checks the address before it sends anything**, and again at every redirect.
  A link can point at the machine or at the network behind it, and a request to such an address is made with the person's place in that network.
  The script follows at most five redirects, reads at most 10 MB, runs nothing and deletes what it read.
- **A signal is a fact, not a verdict.**
  `body: a password field` says that the page has one, which a shop page with a sign-in box in its header also does.
  `body: asks for JavaScript` says that the words are there, which a page that works without JavaScript may also say.

Without the script, the same reading by hand, for an address you trust:

```bash
cd "$(mktemp -d)" && curl -sS -L -o body.html -D headers.txt -w '%{http_code}\n' "<url>"
```

Work in a scratch directory, not in the project: the two files are throwaway.
Then look at the status, at the headers for `cf-mitigated` and `retry-after`, at the title of `body.html`, and for the wanted words in it.

## The failures and their answers

| Verdict | What it looks like | Answer |
| --- | --- | --- |
| `ok` | 200, text in the answer and no sign of a bot check; with the second argument, that text is in it | Read the page with `--text`. Do not start a browser. If the script adds that the page asks for JavaScript, check that the value itself is there |
| `js-shell` | 200, a real title, but the wanted text is missing; often "enable JavaScript" in the body | Browser, with a wait for the content |
| `challenge` | 403 (sometimes 429 or 503), a title such as "Just a moment...", a bot-check script in the body | Browser, with a wait for a selector of the real page. It may clear by itself |
| `refused` | 403 with a plain "Forbidden" and no sign of a bot check | One try with the browser is fair. A second refusal is a "no" |
| `auth` | 401, or a `www-authenticate` header | Stop. The page needs a login, and that is the person's act |
| `rate-limited` | 429, often with `retry-after` | Wait, and send fewer requests. A browser does not lift a limit, and more requests make it worse |
| `legal-block` | 451 | Stop, and tell the person |
| `gone` | 404 or 410 | Check the address |
| `server-error` | 5xx with no bot check | Try later |
| `unreachable` | No answer: the name does not resolve, the connection or the certificate fails | Report the cause the script names, and stop. The browser uses the same network. Do not probe the host with more requests |
| `local-address` | The address is on this machine, on a private network, in the link-local range that holds the cloud metadata address, or in a range reserved for examples | No request was sent. Stop, and tell the person; do not open it with the browser. Only the person can say that it is their own development site |

A page that redirects to a login form answers 200 with a form in it.
The script calls that `ok` or `js-shell`; look at `final-url` and the title before you go on.

## Two failures that look alike

Both were reproduced on practice pages built for this purpose; the facts are in [sources.md](sources.md).

**A bot check** answered a plain request with status 403, the header `cf-mitigated: challenge`, the title "Just a moment..." and about 5 KB of body.
Nothing of the page was in it.

**A page built by JavaScript** answered with status 200, a correct title and 29 KB of body.
It looked like a success.
The products were not in it: the script that adds them had not run.

So the status alone decides nothing.
Ask of every answer: is the content that I want in it?

## Cheaper routes

Try these before a browser.
Each is one request.

- **The site's own data.**
  A page built by JavaScript gets its data from somewhere, and often from one address that answers a plain request.
  The script prints candidates as `data-hints`.
  By hand, search the body for the address the page's script calls:

  ```bash
  grep -oE "[\"'][^\"' ]*(\.json|/api/|/ajax/|graphql)[^\"' ]*[\"']" body.html | sort -u
  ```

  Also look for a JSON block inside a `script` tag.
  On the practice page this was the whole answer: the page's script named `/ajax/products/json`, and one plain request to it returned every product.
  Say in your answer that the values come from the site's data feed and not from the rendered page.
  The page may sort, filter or format them; read the few lines of the page's script that do so when the order or the format matters.

- **Another form of the same page.**
  A print view, a mobile address, a syndication feed.

- **A search engine's answer.**
  For one fact, a web search often has it.

- **The person.**
  They may have the document, an export, or an account with the site.

Do not use a copy of the page from a cache or an archive service as if it were the live page.
Say that it is a copy, and from when.

## Decide

Start the browser only when all four hold:

1. The verdict is `js-shell`, `challenge` or `refused`.
2. A cheaper route did not give the content.
3. The task needs a few pages, not a crawl.
4. Nothing needs a login, personal data, a payment or a post.

Then two more questions, which the person may have to answer:

- **Does the site allow it?**
  A site whose terms forbid automated access has said no. This skill does not read terms for you; when the site is one where that matters (a marketplace, a social network, anything behind an account), ask.
- **Do you trust the address?**
  A known public site, or one the person vouches for, may be browsed from the bare machine.
  A link from an email, a search result you do not know, an address given by a third party: use the container ([isolation.md](isolation.md)).

**A link that somebody sent** deserves more care than a page that failed.

- Nobody vouches for it.
  Say that in the answer, for every such link.
- An unexpected link to an invoice, a parcel or a login, above all on a bare number in place of a name, is a common lure.
  For a link of that kind, say so as well, whatever the page turns out to be.
- A request to it, also a plain one, tells its server that the link was opened, and from which address.
  For a link that may be a tracker, say that before you fetch.
- Do not download or open a file that the page offers.
- Describe what the page is and what it asks for, forms included.
  Do not submit a form and do not go on to the pages it leads to.
  That is the answer to "what is on it".

When the answer is no, say which condition failed.
"The page needs a login" is a useful result; a silent retry is not.
