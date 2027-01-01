#!/usr/bin/env python3
"""Find repositories for a survey on GitHub, by words or from a project the reader likes, and keep a log.

  survey-search.py --log DIR QUERY...        one search for each QUERY, up to 100 results each
  survey-search.py --log DIR --file FILE     the same, one query on each line; # starts a comment
  survey-search.py --log DIR --around OWNER/REPO...   what is one step away from a project

Around a project means: the repositories that its README links, the other repositories of its owner, what the
owner starred last, what its main contributors starred last and own, and the repositories that mention its name.
The result is sorted by how many seeds and ways lead to a repository, then the links of the README come first,
then the freshest star or push. Forks are left out, unless the README links them.

It refuses a query that GitHub would answer without an error but not as meant:
  - two date or number limits of one kind, which GitHub joins instead of intersecting;
  - a qualifier that repository search does not have, such as updated:.
DIR/queries.tsv gets one line for each search, also for a refused one.
DIR/hits.tsv gets each repository once, with the query that found it first.
Run it again with the same DIR and it says how many results are new.
For queries it prints counts; --match or --show prints the new repositories too.
It reads the first 100 results of each query. To read more, cut the query by date or by stars.
It only reads from GitHub, through `gh api`; private repositories are left out.

Exit: 0 = every search was answered, 1 = a query was wrong and nothing ran, 2 = wrong use, or GitHub refused a search.
"""
import argparse
import datetime
import json
import os
import re
import subprocess
import sys
import time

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
LINK = re.compile(r"github\.com/([A-Za-z0-9-]+)/([A-Za-z0-9._-]+)")
NOT_OWNERS = {"topics", "orgs", "search", "features", "marketplace", "sponsors", "about", "user-attachments", "apps"}
LONGEST = 300
SHOW = 60
TRIES = 4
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


def linked(seed):
    """The repositories that the README of a project links, in its order."""
    text = ask(["gh", "api", "repos/%s/readme" % seed, "-H", "Accept: application/vnd.github.raw"])
    names = {}
    for owner, name in LINK.findall(text):
        name = re.sub(r"\.git$", "", name.rstrip("."))
        full = "%s/%s" % (owner, name)
        if name and owner.lower() not in NOT_OWNERS and full.lower() != seed.lower():
            names.setdefault(full.lower(), full)
    names = list(names.values())[:LINKS]
    if not names:
        return []
    part = "nameWithOwner isPrivate stargazerCount createdAt pushedAt description"
    query = "query{%s}" % " ".join('r%d:repository(owner:"%s",name:"%s"){%s}' % ((i,) + tuple(n.split("/")) + (part,))
                                   for i, n in enumerate(names))
    # gh exits with 1 when one of them is gone, and still prints the others.
    run = subprocess.run(["gh", "api", "graphql", "-f", "query=" + query], capture_output=True, text=True, timeout=60)
    try:
        data = json.loads(run.stdout).get("data") or {}
    except ValueError:
        data = {}
    if not data:
        raise RuntimeError((run.stderr.strip() or "no answer").splitlines()[0])
    found = [data.get("r%d" % i) for i in range(len(names))]
    return [{"full_name": r["nameWithOwner"], "private": r["isPrivate"], "fork": False, "description": r["description"],
             "stargazers_count": r["stargazerCount"], "created_at": r["createdAt"], "pushed_at": r["pushedAt"]}
            for r in found if r]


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


def cmd_around(args):
    args.around = [re.sub(r"^(https?://)?(www\.)?github\.com/|(\.git)?/*$", "", s) for s in args.around]
    for seed in args.around:
        if not re.fullmatch(r"[A-Za-z0-9-]+/[A-Za-z0-9._-]+", seed):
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
    found_all, rows = len(rows), [r for r in rows if re.search(args.match, "%s %s" % (r[0], clean(r[4])), re.I)]
    show = SHOW if args.show is None else args.show
    for row in rows[:show]:
        print("\t".join(clean(c)[:160] for c in row))
    print("%d repositories, %d shown; all of them are in %s" % (found_all, min(len(rows), show), hits))
    if refused:
        print("%d request(s) refused: that is not an empty result" % refused, file=sys.stderr)
    return 2 if refused else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("queries", nargs="*", metavar="QUERY")
    parser.add_argument("--file", help="a file with one query on each line")
    parser.add_argument("--around", nargs="+", metavar="OWNER/REPO", help="start from projects the reader likes")
    parser.add_argument("--show", type=int, help="rows to print (default: %d with --around or --match, else none)" % SHOW)
    parser.add_argument("--match", default="", metavar="REGEX", help="print only rows whose name or description matches")
    parser.add_argument("--log", required=True, metavar="DIR", help="where queries.tsv and hits.tsv are kept")
    parser.add_argument("--wait", type=float, default=2.1, help="seconds between two searches (default: %(default)s)")
    parser.add_argument("--pause", type=float, default=pause,
                        help="seconds to wait when the rate limit refuses, up to three times (default: %(default)s)")
    args = parser.parse_args()
    globals()["pause"] = args.pause
    try:
        re.compile(args.match)
    except re.error as error:
        parser.error("--match: %s" % error)
    queries = list(args.queries)
    try:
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
        rows = [r for r in fresh if re.search(args.match, "%s %s" % (r["full_name"], clean(r["description"])), re.I)]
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
