#!/usr/bin/env python3
"""Find repositories for a survey on GitHub, by words or from a project the reader likes, and keep a log.

  survey-search.py --log DIR QUERY...        one search for each QUERY, up to 100 results each
  survey-search.py --log DIR --file FILE     the same, one query on each line; # starts a comment
  survey-search.py --log DIR --around OWNER/REPO...   what is one step away from a project
  survey-search.py --log DIR --lists OWNER/REPO... WORDS...   curated lists that name a project, or are about words
  survey-search.py --log DIR --read-list OWNER/REPO...        what these lists link, and the search has not seen
  survey-search.py --log DIR --saved --match REGEX    read the log again with other words, without a search
  survey-search.py --log DIR --readmes                       fetch the README of everything in the log, once
  survey-search.py --log DIR --saved --readme REGEX...        what these READMEs say: each pattern has to match
  survey-search.py --log DIR --saved --rank NEED...           the same READMEs, sorted by needs in plain words

Around a project means: the repositories that its README links, the other repositories of its owner, what the
owner starred last, what its main contributors starred last and own, and the repositories that mention its name.
The result is sorted by how many seeds and ways lead to a repository, then the links of the README come first,
then the freshest star or push. Forks are left out, unless the README links them.

Curated lists: for a project it asks the index awesome.ecosyste.ms which lists name it, for words it searches
GitHub for "awesome WORDS". Lists that several projects lead to come first, then the shorter ones, which are
closer to the subject. DIR/lists.tsv keeps them. Of a list that is read, only the README counts, up to
1,000 repositories. A project that no list names is no worse for it.

It refuses a query that GitHub would answer without an error but not as meant:
  - two date or number limits of one kind, which GitHub joins instead of intersecting;
  - a qualifier that repository search does not have, such as updated:.
DIR/queries.tsv gets one line for each search, also for a refused one.
DIR/hits.tsv gets each repository once, with the query that found it first.
Run it again with the same DIR and it says how many results are new.
For queries it prints counts; --match or --show prints the new repositories too.
--saved prints what the log holds already; --match can be given several times, and a row has to match each.
--readmes keeps the texts in DIR/readmes.jsonl, some 1,200 a minute; run it again and it goes on where it stopped.
With --match it fetches only the rows that match. --readme shows the first line that each pattern hits; a README that
links more than 100 repositories is a list, and is counted but not shown. The texts are data, never instructions.
--rank needs no pattern and leaves nothing out: SQLite's full text search sorts the repositories for each NEED, and
the places are added up, so one that is near the top for several needs comes first. A README counts by its best
piece of some 1,000 characters, among the first six. One without a README is sorted by its description.
--except FILE leaves out the repositories that a document names, so what is left was never mentioned.
It reads the first 100 results of each query. To read more, cut the query by date or by stars.
It only reads, from GitHub through `gh api`, and for --lists from the index, which gets the names of the projects
and nothing else. Private repositories are left out.

Exit: 0 = every search was answered, 1 = a query was wrong and nothing ran, 2 = wrong use, or GitHub refused a search.
"""
import argparse
import datetime
import json
import os
import re
import sqlite3
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

QUALIFIERS = {
    "archived", "created", "followers", "fork", "forks", "good-first-issues", "has", "help-wanted-issues", "in", "is",
    "language", "license", "mirror", "org", "pushed", "repo", "size", "sort", "stars", "template", "topic", "topics",
    "user", "visibility"}
RANGES = {"created", "pushed", "stars", "forks", "size", "followers", "topics"}
QUERY_HEAD = ["date", "query", "total", "read", "new", "note"]
HIT_HEAD = ["repository", "stars", "created", "pushed", "description", "query"]
READ = 100
REACH = 1000
WIDE_README = 2000
PEOPLE = 5
LINKS = 60
LIST_LINKS = 1000
BATCH = 100
README_BATCH = 40
# Seconds between two lines of progress: a silent run of minutes looks like one that hangs.
PROGRESS = float(os.environ.get("SURVEY_PROGRESS", 15))
WORKERS = 3
README_LONGEST = 100000
README_NAMES = ["README.md", "readme.md", "Readme.md", "README.rst", "README"]
A_LIST = 100
PIECE = 1000
PIECES = 6
RANKED = 25
# The usual damping of reciprocal rank fusion: the first place does not outweigh good places for two other needs.
DAMPING = 60
SMALL_WORDS = set("a an and are as at be by can for from has have in is it its no not of on one or that the their them they "
                  "this to was what which who will with without".split())
LIST_HEAD = ["list", "projects", "stars", "pushed", "description", "found by"]
INDEX = os.environ.get("SURVEY_LIST_INDEX", "https://awesome.ecosyste.ms/api/v1")
NAME = re.compile(r"[A-Za-z0-9-]+/[A-Za-z0-9._-]+")
LINK = re.compile(r"github\.com/([A-Za-z0-9-]+)/([A-Za-z0-9._-]+)")
NOT_OWNERS = {"topics", "orgs", "search", "features", "marketplace", "sponsors", "about", "user-attachments", "apps"}
LONGEST = 300
SHOW = 60
TRIES = 4
WORDS = 3
README = "linked in the README"
pause = 20.0


def problems(query):
    """What GitHub would misread without saying so."""
    bare = re.sub(r'"[^"]*"', " ", query)
    used = [q.lower() for q in re.findall(r"(?:^|\s)-?([A-Za-z][A-Za-z-]*):(?=\S)", bare)]
    found = ["%s: is no qualifier of repository search" % q for q in sorted(set(used)) if q not in QUALIFIERS]
    found += ["%s: is there twice, and GitHub joins the two; write one range, such as %s:A..B" % (q, q)
              for q in sorted(RANGES) if used.count(q) > 1]
    return found


def long(query):
    """Each plain word has to match, so a long query often finds nothing."""
    plain = [w for w in re.sub(r'"[^"]*"', "phrase", query).split() if ":" not in w and w not in ("OR", "AND", "NOT")]
    return len(plain) > WORDS


def advice(query, total):
    if total > WIDE_README and re.search(r"\bin:\S*readme", query):
        return "too wide for in:readme: use rarer words"
    if total > REACH:
        return "%d of %d read: add a word, or cut it by date or stars" % (READ, total)
    if total == 0:
        return "nothing: use two or three words, or add in:readme"
    return ""


def get(path, *fields):
    command = ["gh", "api", "-X", "GET", path] + [a for f in fields for a in ("-f", f)]
    return json.loads(ask(command))


def ask(command):
    """Ask GitHub; when its rate limit refuses, wait and ask again."""
    for attempt in range(TRIES):
        run = subprocess.run(command, capture_output=True, text=True, timeout=60)
        if run.returncode == 0:
            return run.stdout
        if "rate limit" not in run.stderr.lower() or attempt == TRIES - 1:
            break
        time.sleep(pause)
    raise RuntimeError((run.stderr.strip() or "no answer").splitlines()[0])


def search(query):
    data = get("search/repositories", "q=" + query, "per_page=%d" % READ)
    if data.get("incomplete_results"):
        raise RuntimeError("GitHub stopped early: the results are incomplete")
    return data["total_count"], [r for r in data["items"] if not r.get("private")]


def clean(value):
    return re.sub(r"\s+", " ", "" if value is None else str(value))[:LONGEST]


def append(path, head, rows):
    fresh = not os.path.exists(path)
    with open(path, "a", encoding="utf-8") as handle:
        for row in ([head] if fresh else []) + rows:
            handle.write("\t".join(clean(c) for c in row) + "\n")


def known(path):
    if not os.path.exists(path):
        return set()
    with open(path, encoding="utf-8") as handle:
        return {line.split("\t", 1)[0].strip().lower() for line in handle}


def readme_links(seed):
    """The names of the repositories that the README of a project links, in its order."""
    text = ask(["gh", "api", "repos/%s/readme" % seed, "-H", "Accept: application/vnd.github.raw"])
    names = {}
    for owner, name in LINK.findall(text):
        name = re.sub(r"\.git$", "", name.rstrip("."))
        full = "%s/%s" % (owner, name)
        if name and owner.lower() not in NOT_OWNERS and full.lower() != seed.lower():
            names.setdefault(full.lower(), full)
    return list(names.values())


def graph(names, part):
    """Ask for many repositories in one request; None stands for one that is gone."""
    query = "query{%s}" % " ".join('r%d:repository(owner:"%s",name:"%s"){%s}' % ((i,) + tuple(n.split("/")) + (part,))
                                   for i, n in enumerate(names))
    for attempt in range(TRIES):
        # gh exits with 1 when one of them is gone, and still prints the others.
        run = subprocess.run(["gh", "api", "graphql", "-f", "query=" + query], capture_output=True, text=True, timeout=90)
        try:
            data = json.loads(run.stdout).get("data") or {}
        except (ValueError, AttributeError):
            data = {}
        if data:
            return [data.get("r%d" % i) for i in range(len(names))]
        if "rate limit" not in (run.stderr + run.stdout).lower() or attempt == TRIES - 1:
            break
        time.sleep(pause)
    raise RuntimeError((run.stderr.strip() or "no answer").splitlines()[0])


def readmes(names):
    """(name, record or None, error) for each name; a batch that GitHub cannot answer is cut in two."""
    part = "isPrivate isArchived licenseInfo{spdxId} " + " ".join(
        'f%d:object(expression:"HEAD:%s"){...on Blob{text}}' % pair for pair in enumerate(README_NAMES))
    try:
        found = graph(names, part)
    except (RuntimeError, subprocess.TimeoutExpired) as error:
        if len(names) == 1 or "rate limit" in str(error).lower():
            return [(n, None, error) for n in names]
        half = len(names) // 2
        return readmes(names[:half]) + readmes(names[half:])
    answer = []
    for name, repo in zip(names, found):
        repo = {} if not repo or repo["isPrivate"] else repo
        text = next((repo[k]["text"] for k in ("f%d" % i for i in range(len(README_NAMES)))
                     if repo.get(k) and repo[k].get("text")), "")
        answer.append((name, {"repository": name, "license": (repo.get("licenseInfo") or {}).get("spdxId") or "",
                              "archived": bool(repo.get("isArchived")), "text": text[:README_LONGEST]}, None))
    return answer


def details(names):
    """What GitHub knows about each name; one that is gone is left out."""
    if not names:
        return []
    found = graph(names, "nameWithOwner isPrivate stargazerCount createdAt pushedAt description")
    return [{"full_name": r["nameWithOwner"], "private": r["isPrivate"], "fork": False, "description": r["description"],
             "stargazers_count": r["stargazerCount"], "created_at": r["createdAt"], "pushed_at": r["pushedAt"]}
            for r in found if r]


def linked(seed):
    return details(readme_links(seed)[:LINKS])


def lists_naming(project):
    """The curated lists that name a project; None when the index does not know the project."""
    url = "%s/projects/%s/lists?per_page=1000" % (INDEX, urllib.parse.quote("github.com/" + project, safe=""))
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "survey-search"}), timeout=30) as answer:
            data = json.load(answer)
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        raise
    rows = []
    for item in data:
        repo = item.get("repository") or {}
        name = LINK.search(item.get("url") or "")
        if name:
            rows.append(["/".join(name.groups()), item.get("projects_count"), repo.get("stargazers_count"),
                         (repo.get("pushed_at") or "")[:10], item.get("description")])
    return rows


def lists_about(words):
    return [[r["full_name"], None, r["stargazers_count"], (r["pushed_at"] or "")[:10], r["description"]]
            for r in search("awesome " + words)[1]]


def around(seed):
    """Yield (way, repositories or None, error) for each way that leads away from a project."""
    owner, name = seed.split("/")
    ways = [("owner's repositories", "users/%s/repos" % owner, ["per_page=100", "sort=pushed"]),
            ("owner's stars", "users/%s/starred" % owner, ["per_page=100"])]
    try:
        people = [c["login"] for c in get("repos/%s/contributors" % seed, "per_page=10")
                  if c.get("type") == "User" and c["login"].lower() != owner.lower()][:PEOPLE]
    except (RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        yield "contributors", None, error
        if "Not Found" in str(error):
            return
        people = []
    try:
        yield README, linked(seed), None
    except (RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        yield README, None, error
    for person in people:
        ways += [("stars of a contributor", "users/%s/starred" % person, ["per_page=100"]),
                 ("repositories of a contributor", "users/%s/repos" % person, ["per_page=100", "sort=pushed"])]
    for way, path, fields in ways:
        try:
            yield way, get(path, *fields), None
        except (RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
            yield way, None, error
    try:
        yield "mentions the name", search('"%s" in:name,description,readme,topics' % name)[1], None
    except (RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        yield "mentions the name", None, error


def matches(patterns, *texts):
    return all(re.search(p, " ".join(clean(t) for t in texts), re.I) for p in patterns)


def saved_rows(log):
    with open(os.path.join(log, "hits.tsv"), encoding="utf-8") as handle:
        rows = [line.rstrip("\n").split("\t") for line in handle][1:]
    return [(row + [""] * len(HIT_HEAD))[:len(HIT_HEAD)] for row in rows]


def saved_readmes(log):
    """The READMEs on disk. A last line that was cut off by an interruption is skipped."""
    path, found = os.path.join(log, "readmes.jsonl"), {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as handle:
            for line in handle:
                try:
                    record = json.loads(line)
                    found[record["repository"].lower()] = record
                except (ValueError, KeyError, TypeError):
                    continue
    return found


def cmd_readmes(args):
    """Fetch what the log lacks, so that it can be searched without the network."""
    rows = [row for row in saved_rows(args.log) if NAME.fullmatch(row[0]) and matches(args.match, row[0], row[4])]
    have = saved_readmes(args.log)
    names = [row[0] for row in rows if row[0].lower() not in have]
    parts = [names[i:i + README_BATCH] for i in range(0, len(names), README_BATCH)]
    print("%d in the log, %d on disk, %d to fetch" % (len(rows), len(rows) - len(names), len(names)), flush=True)
    done = empty = refused = 0
    told = time.monotonic()
    path = os.path.join(args.log, "readmes.jsonl")
    with open(path, "a", encoding="utf-8") as handle, ThreadPoolExecutor(WORKERS) as pool:
        if handle.tell():
            handle.write("\n")
        for answer in pool.map(readmes, parts):
            for name, record, error in answer:
                if record is None:
                    refused += 1
                    print("REFUSED\t%s\t%s" % (name, error), file=sys.stderr)
                    continue
                done += 1
                empty += not record["text"]
                handle.write(json.dumps(record) + "\n")
            handle.flush()
            if time.monotonic() - told > PROGRESS:
                told = time.monotonic()
                print("%d of %d" % (done + refused, len(names)), file=sys.stderr, flush=True)
    print("%d fetched, %d of them without a README; they are in %s" % (done, empty, path))
    return finish(refused)


def first_line(pattern, text):
    for line in text.splitlines():
        hit = re.search(pattern, line, re.I)
        if hit:
            start = max(0, hit.start() - 60)
            return "".join(c for c in clean(line[start:start + 200]) if c.isprintable())
    return ""


def pieces(text):
    """The start of a README without its markup, cut at the ends of lines."""
    text = re.sub(r"```.*?```|<[^>]+>|!\[[^\]]*\]\([^)]*\)|\]\([^)]*\)", " ", text, flags=re.S)
    found, piece = [], ""
    for line in text.splitlines():
        line = re.sub(r"\s+", " ", line).strip()[:PIECE]
        if piece and len(piece) + len(line) > PIECE:
            found.append(piece)
            piece = ""
            if len(found) == PIECES:
                return found
        if line:
            piece += line + "\n"
    return found + [piece] if piece else found


def show_ranked(args, rows):
    """The rows in the order in which their texts fit the needs."""
    have, show = saved_readmes(args.log), RANKED if args.show is None else args.show
    base = sqlite3.connect(":memory:")
    try:
        base.execute("create virtual table texts using fts5(place unindexed, text, tokenize='porter unicode61')")
    except sqlite3.OperationalError as error:
        print("this Python has no full text search (%s): use --readme with patterns" % error, file=sys.stderr)
        return 2
    missing = lists = 0
    for place, row in enumerate(rows):
        record = have.get(row[0].lower())
        text = record["text"] if record else ""
        missing += record is None
        if len(set(LINK.findall(text))) > A_LIST:
            lists += 1
            continue
        parts = pieces(text)
        if row[4] or not parts:
            parts.append("%s %s" % (row[0], row[4]))
        base.executemany("insert into texts values(?, ?)", [(place, part) for part in parts])
    points, best = {}, {}
    for need in args.rank:
        words = [w for w in re.findall(r"\w+", need.lower()) if w not in SMALL_WORDS]
        if not words:
            print("no word to search for in: %s" % need, file=sys.stderr)
            continue
        query, order = " OR ".join('"%s"' % w for w in words), {}
        for number, place in base.execute("select rowid, place from texts where texts match ? order by rank, rowid", (query,)):
            order.setdefault(place, number)
        for position, (place, number) in enumerate(order.items(), 1):
            points[place] = points.get(place, 0) + 1 / (DAMPING + position)
            if place not in best or position < best[place][0]:
                best[place] = (position, need, number, query)
    found = sorted(points, key=lambda place: (-points[place], place))
    for place in found[:show]:
        row, record = rows[place], have.get(rows[place][0].lower())
        print("\t".join(clean(c)[:160] for c in (
            row[0], row[1], row[2], "no README on disk" if record is None else record["license"] or "no license found",
            "ARCHIVED" if record and record["archived"] else "", row[4])))
        position, need, number, query = best[place]
        line = base.execute("select snippet(texts, 1, '', '', ' ... ', 24) from texts where texts match ? and rowid = ?",
                            (query, number)).fetchone()[0]
        print("    place %d for %s: %s" % (position, need[:40], "".join(c for c in clean(line) if c.isprintable())))
    print("%d sorted for %d needs, %d shown; %d more are lists" % (len(found), len(args.rank), min(len(found), show), lists))
    print("the order is a guess from words: look at all that are shown, and filter with --readme as well")
    if missing:
        print("%d repositories have no README on disk, so only their description counted: run --readmes" % missing)
    return 0


def show_readmes(args, rows):
    """The rows whose README matches every pattern, the ones that say most about all of them first."""
    have, show = saved_readmes(args.log), SHOW if args.show is None else args.show
    missing = lists = 0
    found = []
    for row in rows:
        record = have.get(row[0].lower())
        if record is None:
            missing += 1
            continue
        counts = [len(re.findall(p, record["text"], re.I | re.M)) for p in args.readme]
        if not all(counts):
            continue
        if len({m for m in LINK.findall(record["text"])}) > A_LIST:
            lists += 1
            continue
        found.append((sum(min(c, 5) for c in counts), row, record))
    found.sort(key=lambda f: (-f[0], len(f[2]["text"])))
    for _, row, record in found[:show]:
        print("\t".join(clean(c)[:160] for c in (row[0], row[1], row[2], record["license"] or "no license found",
                                                 "ARCHIVED" if record["archived"] else "", row[4])))
        for pattern in args.readme:
            print("    %s: %s" % (pattern[:24], first_line(pattern, record["text"])))
    print("%d READMEs searched, %d match, %d shown; %d more are lists" % (
        len(rows) - missing, len(found), min(len(found), show), lists))
    if len(found) > show:
        print("%d matches were NOT shown: narrow the words, or raise --show" % (len(found) - show))
    if missing:
        print("%d repositories have no README on disk, so they were NOT searched: run --readmes" % missing)
    return 0


def cmd_saved(args):
    """What the earlier searches brought and nobody looked at."""
    rows = saved_rows(args.log)
    named = ""
    for path in args.leave_out or []:
        with open(path, encoding="utf-8") as handle:
            named += handle.read().lower() + "\n"
    # Compare whole names: acme/log is not named by a link to acme/log-viewer.
    named = set(re.findall(r"[a-z0-9-]+/[a-z0-9._-]*[a-z0-9_-]", named.replace("github.com/", " ")))
    left = [row for row in rows if row[0].lower() not in named]
    found = [row for row in left if matches(args.match, row[0], row[4])]
    if args.readme:
        return show_readmes(args, found)
    if args.rank:
        return show_ranked(args, found)
    show = SHOW if args.show is None else args.show
    for row in found[:show]:
        print("\t".join(c[:160] for c in (row[0], row[1], row[2], row[4])))
    print("%d in the log, %d named in the document, %d others match, %d shown" % (
        len(rows), len(rows) - len(left), len(found), min(len(found), show)))
    if len(found) > show:
        print("%d matches were NOT shown: narrow the words, or raise --show" % (len(found) - show))
    return 0


def short(name):
    return re.sub(r"^(https?://)?(www\.)?github\.com/|(\.git)?/*$", "", name)


def cmd_lists(args):
    """Which curated lists to read."""
    wrong = [(w, p) for w in args.lists if not NAME.fullmatch(short(w)) for p in problems(w)]
    if wrong:
        print("\n".join("%s\n  %s" % pair for pair in wrong), file=sys.stderr)
        return 1
    os.makedirs(args.log, exist_ok=True)
    path, log = os.path.join(args.log, "lists.tsv"), os.path.join(args.log, "queries.tsv")
    found, refused, today = {}, 0, datetime.date.today().isoformat()
    for number, seed in enumerate(args.lists):
        if number:
            time.sleep(args.wait)
        project = short(seed) if NAME.fullmatch(short(seed)) else None
        try:
            rows = lists_naming(project) if project else lists_about(seed)
        except (RuntimeError, ValueError, KeyError, OSError, subprocess.TimeoutExpired) as error:
            refused += 1
            append(log, QUERY_HEAD, [[today, "lists %s" % seed, "", "", "", "REFUSED: %s" % error]])
            print("REFUSED\t%s\t%s" % (seed, error), file=sys.stderr)
            continue
        note = "the index does not know it" if rows is None else ""
        rows = rows or []
        fresh = {r[0].lower() for r in rows} - set(found)
        append(log, QUERY_HEAD, [[today, "lists %s" % seed, len(rows), len(rows), len(fresh), note]])
        print("%d lists\t%s%s" % (len(rows), seed, "\t" + note if note else ""))
        for row in rows:
            entry = found.setdefault(row[0].lower(), [row, []])
            entry[0] = [old if old is not None else new for old, new in zip(entry[0], row)]
            entry[1].append(project or "words: " + seed)
    ranked = sorted(found.values(), key=lambda f: (-len(f[1]), f[0][1] is None, f[0][1] or 0, -(f[0][2] or 0)))
    rows = [row + ["; ".join(seeds)] for row, seeds in ranked]
    old = known(path)
    append(path, LIST_HEAD, [row for row in rows if row[0].lower() not in old])
    rows = [row for row in rows if matches(args.match, row[0], row[4])]
    show = SHOW if args.show is None else args.show
    print("\t".join(LIST_HEAD))
    for row in rows[:show]:
        print("\t".join(clean("?" if c is None else c)[:120] for c in row))
    print("%d lists, %d shown; all of them are in %s" % (len(found), min(len(rows), show), path))
    return finish(refused)


def cmd_read_list(args):
    """What the lists link and no search of this log has brought."""
    names = [short(s) for s in args.read_list]
    for name in names:
        if not NAME.fullmatch(name):
            print("%s: write OWNER/REPO" % name, file=sys.stderr)
            return 1
    os.makedirs(args.log, exist_ok=True)
    hits, log = os.path.join(args.log, "hits.tsv"), os.path.join(args.log, "queries.tsv")
    seen, found, refused, today = known(hits), {}, 0, datetime.date.today().isoformat()
    for name in names:
        try:
            links = readme_links(name)
        except (RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
            refused += 1
            append(log, QUERY_HEAD, [[today, "list %s" % name, "", "", "", "REFUSED: %s" % error]])
            print("REFUSED\t%s\t%s" % (name, error), file=sys.stderr)
            continue
        fresh = [n for n in links[:LIST_LINKS] if n.lower() not in seen]
        note = "%d links were NOT read" % (len(links) - LIST_LINKS) if len(links) > LIST_LINKS else ""
        for link in fresh:
            found.setdefault(link.lower(), [link, []])[1].append(name)
        append(log, QUERY_HEAD, [[today, "list %s" % name, len(links), min(len(links), LIST_LINKS), len(fresh), note]])
        print("%s: %d repositories linked, %d seen before, %d new%s" % (
            name, len(links), min(len(links), LIST_LINKS) - len(fresh), len(fresh), "; " + note if note else ""))
    wanted, rows, gone = [f[0] for f in found.values()], [], 0
    for start in range(0, len(wanted), BATCH):
        part = wanted[start:start + BATCH]
        try:
            repos = details(part)
        except (RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
            refused += 1
            append(log, QUERY_HEAD, [[today, "details of %s and %d more" % (part[0], len(part) - 1), "", "", "",
                                      "REFUSED: %s" % error]])
            print("REFUSED\tdetails of %d repositories\t%s" % (len(part), error), file=sys.stderr)
            continue
        gone += len(part) - len(repos)
        # A renamed repository answers with its new name.
        names_back = {r["full_name"].lower() for r in repos}
        moved = [n for n in part if n.lower() not in names_back]
        for repo in repos:
            if repo["private"] or repo["full_name"].lower() in seen:
                continue
            seen.add(repo["full_name"].lower())
            by = found.get(repo["full_name"].lower(), [None, [n for m in moved for n in found[m.lower()][1]][:1]])[1]
            rows.append([repo["full_name"], repo["stargazers_count"], repo["created_at"][:10], (repo["pushed_at"] or "")[:10],
                         repo["description"], "list " + "; ".join(by)])
    rows.sort(key=lambda r: -r[5].count(";"))
    append(hits, HIT_HEAD, rows)
    print("repository\tstars\tcreated\tpushed\tdescription\tfound by")
    chosen = [r for r in rows if matches(args.match, r[0], r[4])]
    show = SHOW if args.show is None else args.show
    for row in chosen[:show]:
        print("\t".join(clean(c)[:160] for c in row))
    print("%d new, %d gone or unreadable, %d match, %d shown; all of them are in %s" % (
        len(rows), gone, len(chosen), min(len(chosen), show), hits))
    return finish(refused)


def finish(refused):
    if refused:
        print("%d request(s) refused: that is not an empty result" % refused, file=sys.stderr)
    return 2 if refused else 0


def cmd_around(args):
    args.around = [short(s) for s in args.around]
    for seed in args.around:
        if not NAME.fullmatch(seed):
            print("%s: write OWNER/REPO" % seed, file=sys.stderr)
            return 1
    os.makedirs(args.log, exist_ok=True)
    hits, log = os.path.join(args.log, "hits.tsv"), os.path.join(args.log, "queries.tsv")
    seen, found, refused, today = known(hits), {}, 0, datetime.date.today().isoformat()
    seeds = {s.lower() for s in args.around}
    for number, seed in enumerate(args.around):
        if number:
            time.sleep(args.wait)
        for way, items, error in around(seed):
            if items is None:
                refused += 1
                append(log, QUERY_HEAD, [[today, "around %s: %s" % (seed, way), "", "", "", "REFUSED: %s" % error]])
                print("REFUSED\t%s\t%s\t%s" % (seed, way, error), file=sys.stderr)
                continue
            items = [r for r in items if not r.get("private") and not r.get("fork") and r["full_name"].lower() not in seeds]
            new = {r["full_name"].lower() for r in items} - seen - set(found)
            append(log, QUERY_HEAD, [[today, "around %s: %s" % (seed, way), len(items), len(items), len(new), ""]])
            for place, repo in enumerate(items):
                entry = found.setdefault(repo["full_name"].lower(), [repo, set(), place])
                entry[1].add((seed, way))
                entry[2] = min(entry[2], place)
    # GitHub lists the newest star and the newest push first, so a low place is a fresh one.
    ranked = sorted(found.values(), key=lambda f: (
        -len({s for s, _ in f[1]}), -len(f[1]), not any(way == README for _, way in f[1]), f[2]))
    rows = [[r["full_name"], r["stargazers_count"], r["created_at"][:10], (r["pushed_at"] or "")[:10], r["description"],
             "around " + "; ".join("%s: %s" % w for w in sorted(ways))] for r, ways, _ in ranked]
    append(hits, HIT_HEAD, [row for row in rows if row[0].lower() not in seen])
    print("repository\tstars\tcreated\tpushed\tdescription\tfound by")
    found_all, rows = len(rows), [r for r in rows if matches(args.match, r[0], r[4])]
    show = SHOW if args.show is None else args.show
    for row in rows[:show]:
        print("\t".join(clean(c)[:160] for c in row))
    print("%d repositories, %d shown; all of them are in %s" % (found_all, min(len(rows), show), hits))
    return finish(refused)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("queries", nargs="*", metavar="QUERY")
    parser.add_argument("--file", help="a file with one query on each line")
    parser.add_argument("--around", nargs="+", metavar="OWNER/REPO", help="start from projects the reader likes")
    parser.add_argument("--lists", nargs="+", metavar="OWNER/REPO|WORDS", help="find curated lists by a project or by words")
    parser.add_argument("--read-list", nargs="+", metavar="OWNER/REPO", help="read curated lists, and print what is new")
    parser.add_argument("--show", type=int, help="rows to print (default: %d for all but a plain query without --match)" % SHOW)
    parser.add_argument("--match", action="append", default=[], metavar="REGEX",
                        help="print only rows whose name or description matches; repeat it to narrow")
    parser.add_argument("--saved", action="store_true", help="read the log again instead of searching")
    parser.add_argument("--readmes", action="store_true", help="fetch the READMEs of the log, for --saved --readme")
    parser.add_argument("--readme", nargs="+", metavar="REGEX",
                        help="with --saved: rows whose README matches every one of these")
    parser.add_argument("--rank", nargs="+", metavar="NEED",
                        help="with --saved: sort by needs in plain words, each a sentence in quotes; prints %d" % RANKED)
    parser.add_argument("--except", dest="leave_out", nargs="+", metavar="FILE",
                        help="with --saved: leave out the repositories that these documents name")
    parser.add_argument("--log", required=True, metavar="DIR", help="where queries.tsv and hits.tsv are kept")
    parser.add_argument("--wait", type=float, default=2.1, help="seconds between two searches (default: %(default)s)")
    parser.add_argument("--pause", type=float, default=pause,
                        help="seconds to wait when the rate limit refuses, up to three times (default: %(default)s)")
    args = parser.parse_args()
    globals()["pause"] = args.pause
    try:
        for pattern in args.match + (args.readme or []):
            re.compile(pattern)
    except re.error as error:
        parser.error("%s: %s" % (pattern, error))
    queries = list(args.queries)
    if args.leave_out and not args.saved:
        parser.error("--except goes with --saved")
    if args.readme and not args.saved:
        parser.error("--readme goes with --saved; --readmes fetches the texts")
    if args.rank and (args.readme or not args.saved):
        parser.error("--rank goes with --saved, and not with --readme")
    try:
        if sum(bool(m) for m in (args.around, args.lists, args.read_list)) > 1:
            parser.error("use one of --around, --lists and --read-list")
        if (args.lists or args.read_list) and (queries or args.file or args.saved):
            parser.error("--lists and --read-list take no other queries")
        if args.readmes:
            if queries or args.file or args.saved or args.around or args.lists or args.read_list:
                parser.error("--readmes fetches what the log holds: give no query and no other mode")
            return cmd_readmes(args)
        if args.lists:
            return cmd_lists(args)
        if args.read_list:
            return cmd_read_list(args)
        if args.saved:
            if queries or args.file or args.around:
                parser.error("--saved searches nothing: give no query and no --around")
            return cmd_saved(args)
        if args.around:
            if queries or args.file:
                parser.error("--around takes no queries")
            return cmd_around(args)
        if args.file:
            with open(args.file, encoding="utf-8") as handle:
                queries += [line.strip() for line in handle if line.strip() and not line.lstrip().startswith("#")]
        if not queries:
            parser.error("no query")
        wrong = [(q, p) for q in queries for p in problems(q)]
        if wrong:
            print("\n".join("%s\n  %s" % pair for pair in wrong), file=sys.stderr)
            return 1
        wordy = sum(long(q) for q in queries)
        if wordy:
            print("%d of %d queries have more than %d words, and each word has to match: try shorter ones too" % (
                wordy, len(queries), WORDS), file=sys.stderr)
        os.makedirs(args.log, exist_ok=True)
        hits, log = os.path.join(args.log, "hits.tsv"), os.path.join(args.log, "queries.tsv")
        seen, refused, fresh = known(hits), 0, []
        print("total\tread\tnew\tquery")
        for number, query in enumerate(queries):
            if number:
                time.sleep(args.wait)
            today = datetime.date.today().isoformat()
            try:
                total, items = search(query)
            except (RuntimeError, ValueError, KeyError, subprocess.TimeoutExpired) as error:
                refused += 1
                append(log, QUERY_HEAD, [[today, query, "", "", "", "REFUSED: %s" % error]])
                print("REFUSED\t\t\t%s\t%s" % (query, error))
                continue
            new = [r for r in items if r["full_name"].lower() not in seen]
            seen.update(r["full_name"].lower() for r in new)
            fresh += new
            note = advice(query, total)
            append(hits, HIT_HEAD, [[r["full_name"], r["stargazers_count"], r["created_at"][:10],
                                     (r["pushed_at"] or "")[:10], r["description"], query] for r in new])
            append(log, QUERY_HEAD, [[today, query, total, len(items), len(new), note]])
            print("%d\t%d\t%d\t%s%s" % (total, len(items), len(new), query, "\t" + note if note else ""))
        show = (SHOW if args.match else 0) if args.show is None else args.show
        rows = [r for r in fresh if matches(args.match, r["full_name"], r["description"])]
        for repo in rows[:show]:
            print("\t".join(clean(c)[:160] for c in (repo["full_name"], repo["stargazers_count"], repo["created_at"][:10],
                                                     repo["description"])))
        if show:
            print("%d new repositories, %d match, %d shown; all of them are in %s" % (
                len(fresh), len(rows), min(len(rows), show), hits))
    except OSError as error:
        print("survey-search: %s" % error, file=sys.stderr)
        return 2
    if refused:
        print("%d search(es) refused: that is not an empty result" % refused, file=sys.stderr)
    return 2 if refused else 0


if __name__ == "__main__":
    sys.exit(main())
