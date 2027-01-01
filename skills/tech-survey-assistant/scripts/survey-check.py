#!/usr/bin/env python3
"""Check survey documents for what a script can know for certain.

  survey-check.py rows    FILE...                      rows without a link, empty cells, one item judged twice
  survey-check.py shallow FILE...                      rows whose ground is a README, a document, a list or a name
  survey-check.py recall  FILE... --expect ITEM ...    which known items have a row in a matrix; with --log DIR,
                                                       also which ones survey-search.py brought before that,
                                                       and then FILE may be left out
  survey-check.py facts   FILE...                      archived, license, stars and dates of every GitHub repository in a matrix

`rows` and `shallow` read the files and nothing else, and so does `recall` without --log.
With --log it asks GitHub whether an item that the log lacks has a new name.
`facts` asks GitHub through `gh api graphql`; it only reads, and sends nothing but the repository names.
A matrix is a Markdown table with a column whose heading contains "confidence".
For a table of another kind, name one of its columns: --column "Landed in"; it may name one source in several rows.
`shallow` is for candidates. It guesses from the words of the cell, so look at what it lists, and at a few it does not.

Exit: 0 = nothing to look at, 1 = something to look at, 2 = wrong use or no answer from GitHub.
"""
import argparse
import json
import os
import re
import subprocess
import sys

REPO = re.compile(r"https?://(?:www\.)?github\.com/([A-Za-z0-9-]+)/([A-Za-z0-9._-]+)")
NOT_OWNERS = {"topics", "orgs", "search", "features", "marketplace", "sponsors", "about", "advisories", "collections"}
LINK = re.compile(r"https?://[^\s)>\]|]+")
EMPTY = {"", "-", "–", "—", "?", "n/a", "tbd", "todo"}
# A named file, such as src/main.rs, was opened; a page of text was too, and is no code.
TEXT = re.compile(r"\S*\.(md|mdx|rst|txt|adoc|html?)\b|\bsource (code )?(of the readme|is an? )[^,;]*", re.I)
DEEP = re.compile(r"\b(ran|used it|code|source|inspected|tried|tested|measured|installed)\b|\b[\w-]+(/[\w.-]+)*\.[a-z]{1,4}\b", re.I)
NEGATED = re.compile(r"\b(not|never|without|no)\b", re.I)
BATCH = 40


def cells(line):
    line = line.strip()
    line = line[1:] if line.startswith("|") else line
    line = line[:-1] if line.endswith("|") and not line.endswith("\\|") else line
    return [c.strip() for c in re.split(r"(?<!\\)\|", line)]


def matrices(path, column="confidence"):
    """Yield (header cells, [(line number, cells)]) for every table with that column."""
    with open(path, encoding="utf-8") as handle:
        lines = handle.read().splitlines()
    i, fence = 0, None
    while i < len(lines):
        mark = re.match(r"\s*(`{3,}|~{3,})", lines[i])
        if mark:
            if fence is None:
                fence = mark.group(1)
            elif mark.group(1).startswith(fence):
                fence = None
            i += 1
            continue
        nxt = lines[i + 1].strip() if i + 1 < len(lines) else ""
        if fence is None and "|" in lines[i] and "-" in nxt and re.fullmatch(r"[|:\-\s]+", nxt) and "|" in nxt:
            head, rows, j = cells(lines[i]), [], i + 2
            while j < len(lines) and "|" in lines[j] and lines[j].strip():
                rows.append((j + 1, cells(lines[j])))
                j += 1
            if any(column in h.lower() for h in head):
                yield head, rows
            i = j
            continue
        i += 1


def repos(text):
    found = []
    for owner, name in REPO.findall(text):
        name = name.rstrip(".")
        name = name[:-4] if name.endswith(".git") else name
        if owner.lower() not in NOT_OWNERS and name:
            found.append(owner + "/" + name)
    return found


def name_of(row):
    return re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", row[0]) if row else ""


def cmd_rows(args):
    notes, count, seen = [], 0, {}
    for path in args.files:
        tables = list(matrices(path, args.column))
        if not tables:
            notes.append("%s: no table with a %s column" % (path, args.column))
        for head, rows in tables:
            conf = next(i for i, h in enumerate(head) if args.column in h.lower())
            for number, row in rows:
                count += 1
                where = "%s:%d: %s" % (path, number, name_of(row))
                links = LINK.findall(" ".join(row))
                if not links:
                    notes.append(where + ": no link")
                if len(row) != len(head):
                    notes.append("%s: %d cells under %d headings" % (where, len(row), len(head)))
                for title, cell in zip(head, row):
                    if cell.lower() in EMPTY:
                        notes.append('%s: "%s" is empty' % (where, title))
                if links and conf < len(row):
                    key = (repos(row[0]) or repos(" ".join(row)) or [links[0].rstrip("/")])[0].lower()
                    seen.setdefault(key, []).append((path, number, row[conf]))
    for key, places in sorted(seen.items()):
        if len(places) > 1 and args.column == "confidence":
            said = "; ".join("%s:%d says %s" % p for p in places)
            notes.append("%s is judged %d times: %s" % (key, len(places), said))
    print("\n".join(notes + ["%d row(s), %d thing(s) to look at" % (count, len(notes))]))
    return 1 if notes else 0


def cmd_shallow(args):
    """A matrix can hold the right item and still judge it from its advertisement."""
    count = shallow = 0
    for path in args.files:
        for head, rows in matrices(path, args.column):
            at = next(i for i, h in enumerate(head) if args.column in h.lower())
            for number, row in rows:
                count += 1
                ground = row[at] if at < len(row) else ""
                if not any(DEEP.search(TEXT.sub(" ", c)) and not NEGATED.search(c) for c in re.split(r"[.,;:](?=\s|$)", ground)):
                    shallow += 1
                    bare = re.fullmatch(r"\W*(\w+\W*)?", ground)
                    why = "no ground given: " + (ground or "empty") if bare else ground
                    print("%s:%d: %s: %s" % (path, number, name_of(row), why))
    print("%d of %d row(s) judged without code or a run" % (shallow, count))
    if not count:
        print("no table with a %s column" % args.column)
    return 1 if shallow or not count else 0


def renamed(items):
    """The names that GitHub has now for the repositories among the items."""
    names = [item for item in items if re.fullmatch(r"[A-Za-z0-9-]+/[A-Za-z0-9._-]+", item)]
    if not names:
        return {}
    try:
        answers = ask(names)
    except (RuntimeError, OSError, subprocess.TimeoutExpired) as error:
        print("survey-check: not checked for new names: %s" % error, file=sys.stderr)
        return {}
    return {name: repo["nameWithOwner"] for name, repo in zip(names, answers)
            if repo and repo["nameWithOwner"].lower() != name.lower()}


def named(item):
    return re.compile(r"(?<![A-Za-z0-9-])" + re.escape(item) + r"(?![A-Za-z0-9-])", re.I)


def cmd_recall(args):
    if not args.files and not args.log:
        print("survey-check: recall needs a document, or --log DIR", file=sys.stderr)
        return 2
    text = table = ""
    for path in args.files:
        with open(path, encoding="utf-8") as handle:
            text += handle.read() + "\n"
        # Only a row counts: the document also names the items it reports as missed.
        for _, rows in matrices(path, args.column):
            table += "".join(" | ".join(row) + "\n" for _, row in rows)
    if args.log:
        with open(os.path.join(args.log, "hits.tsv"), encoding="utf-8") as handle:
            brought = "\n".join("\t".join(line.split("\t")[:1]) for line in handle)
    missed, searched, now = [], 0, {}
    if args.log:
        now = renamed([item for item in args.expect if not named(item).search(brought)])
    for item in args.expect:
        patterns = [named(name) for name in (item, now.get(item)) if name]
        hit = any(p.search(table) for p in patterns)
        note = "" if hit or not any(p.search(text) for p in patterns) else "\tnamed outside the matrix only"
        if item in now:
            note += "\tnow " + now[item]
        if args.log:
            came = any(p.search(brought) for p in patterns)
            searched += came
            note += "\tin the search log" if came else "\tnot in the search log"
        if not args.files:
            word = "found " if came else "MISSED"
        else:
            word = "found " if hit else "MISSED" if not args.log or not came else "no row"
        print("%s\t%s%s" % (word, item, note))
        if not hit:
            missed.append(item)
    if args.files:
        if not table:
            print("no table with a %s column" % args.column)
        print("%d of %d found" % (len(args.expect) - len(missed), len(args.expect)))
    if args.log:
        print("%d of %d brought by the search" % (searched, len(args.expect)))
        return 1 if searched < len(args.expect) else 0
    return 1 if missed else 0


def ask(names):
    part = "nameWithOwner isArchived stargazerCount createdAt pushedAt licenseInfo{spdxId}"
    query = "query{%s}" % " ".join(
        'r%d:repository(owner:"%s",name:"%s"){%s}' % ((i,) + tuple(n.split("/")) + (part,)) for i, n in enumerate(names))
    # gh exits with 1 when one repository is missing and still prints the others.
    run = subprocess.run(["gh", "api", "graphql", "-f", "query=" + query], capture_output=True, text=True, timeout=60)
    try:
        data = json.loads(run.stdout).get("data")
    except ValueError:
        data = None
    if not data:
        raise RuntimeError(run.stderr.strip() or "no data from GitHub")
    return [data.get("r%d" % i) for i in range(len(names))]


def cmd_facts(args):
    names = {}
    for path in args.files:
        for _, rows in matrices(path, args.column):
            for _, row in rows:
                for name in repos(" ".join(row)):
                    names.setdefault(name.lower(), name)
    names = [names[k] for k in sorted(names)]
    look = 0
    print("repository\tstars\tlicense\tcreated\tpushed\tlook at")
    for start in range(0, len(names), BATCH):
        part = names[start:start + BATCH]
        try:
            answers = ask(part)
        except (RuntimeError, OSError, subprocess.TimeoutExpired) as error:
            print("survey-check: %s" % error, file=sys.stderr)
            return 2
        for name, repo in zip(part, answers):
            if repo is None:
                look += 1
                print("%s\t\t\t\t\tNOT FOUND: gone, private or misspelled" % name)
                continue
            spdx, flags = (repo.get("licenseInfo") or {}).get("spdxId"), []
            if repo["nameWithOwner"].lower() != name.lower():
                flags.append("moved to " + repo["nameWithOwner"])
            if repo["isArchived"]:
                flags.append("archived")
            if not spdx:
                flags.append("no license found")
            elif spdx == "NOASSERTION":
                flags.append("license not recognized: read the file")
            look += bool(flags)
            print("\t".join([name, str(repo["stargazerCount"]), spdx or "none", repo["createdAt"][:10],
                             (repo["pushedAt"] or "never")[:10], ", ".join(flags)]))
    print("%d repositories, %d to look at" % (len(names), look))
    if not names:
        print("no table with a %s column holds a repository of GitHub" % args.column)
    return 1 if look or not names else 0


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command")
    for name, call in (("rows", cmd_rows), ("shallow", cmd_shallow), ("recall", cmd_recall), ("facts", cmd_facts)):
        one = sub.add_parser(name)
        one.add_argument("files", nargs="*" if name == "recall" else "+")
        one.add_argument("--column", default="confidence", type=str.lower, metavar="WORD",
                         help="a word in the heading that marks the table (default: %(default)s)")
        one.set_defaults(call=call)
        if name == "recall":
            one.add_argument("--expect", nargs="+", required=True, metavar="ITEM")
            one.add_argument("--log", metavar="DIR", help="the log of survey-search.py: test the search, and not only the document")
    args = parser.parse_args()
    if not args.command:
        parser.print_usage(sys.stderr)
        return 2
    try:
        return args.call(args)
    except OSError as error:
        print("survey-check: %s" % error, file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
