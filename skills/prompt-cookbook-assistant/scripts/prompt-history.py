#!/usr/bin/env python3
"""Read from git what is known about tests of a page's prompts from before it had a run log.

  prompt-history.py evidence PAGE [--json]
  prompt-history.py copies   PAGE --ran YYYY-MM-DD [--unit ID]... [--entry NAME] [--before COMMIT]
                                  [--repo DIR]... [--json]
  prompt-history.py estimate PAGE --unit ID --entry NAME --ran YYYY-MM-DD --basis read|inferred
                                  --scope-of-run load|full|unknown --evidence TEXT [--page-commit COMMIT]
                                  [--repo DIR]... [--commit COMMIT]... [--log FILE]

`evidence` prints, for each marked unit, since when its prompt and the lines around it stand
as they do today, and the lines of the page that speak of a test, each with its commit.
`copies` prints which states of each unit's skill existed in its repository on the day of a
test. --before is the commit that first spoke of the test: states after it are left out. --repo
names other repositories to look in, such as a clone of the one a skill comes from. A skill
that lies in several of them is shown for each.
`estimate` writes one estimate to the run log. An estimate is no run: it changes no state.
--commit names the state the test may have had, several times when it is not clear which.
Without one the copy is unknown. It is a commit of the page's repository, or of a --repo. --page-commit is the commit in which the page showed the
prompt at the time of the test. --basis is `read` when a note names the version, and
`inferred` when it was taken from dates. --scope-of-run is what the evidence says of the test:
`load` when it only showed that the skill starts, and `unknown` when it does not say.

`evidence` and `copies` change nothing. `estimate` writes the run log and nothing else.
No command uses the network, and none checks anything out. Only commits of the current
branch are read, along its first parents. A day is the day of the commit in its own time zone.
Needs Python 3.9 or later and git.

What no command can see: which copy a session loaded. An installed copy may be older than
the repository, and a working copy newer. Read the test notes before you write an estimate.

Exit codes: 0 done; 2 wrong usage, no git repository, or nothing that can be read.
"""
import argparse
import datetime
import importlib.util
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location("prompt_run_log", os.path.join(HERE, "prompt-run-log.py"))
run_log = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(run_log)
page_check, Fault = run_log.page_check, run_log.Fault

DATE_RE = re.compile(r"\b(\d{4}-\d{2}-\d{2})\b")
MAX_STATES = 300  # commits of one day that are looked at
# A repository may be somebody else's: no hook, no monitor, no fetch of missing objects.
SAFE = ["--literal-pathspecs", "-c", "log.showSignature=false", "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "core.quotePath=false"]
ENV = dict(os.environ, GIT_OPTIONAL_LOCKS="0", GIT_NO_LAZY_FETCH="1", GIT_TERMINAL_PROMPT="0", LC_ALL="C")


def git(repo, *args, data=None, raw=False):
    try:
        p = subprocess.run(["git", "-C", repo, *SAFE, *args], input=data, capture_output=True, env=ENV, check=False)
    except FileNotFoundError:
        raise Fault("git is not installed")
    if p.returncode:
        first = p.stderr.decode("utf-8", "replace").strip().splitlines()
        raise Fault(f"git {args[0]} in {repo}: {first[0] if first else 'failed'}")
    return p.stdout if raw else p.stdout.decode("utf-8", "replace")


def top(path):
    return git(path, "rev-parse", "--show-toplevel").strip()


def commit_of(repo, name):
    try:
        return git(repo, "rev-parse", "--verify", "--quiet", "--end-of-options", name + "^{commit}").strip()
    except Fault:
        raise Fault(f"{name} is no commit in {os.path.basename(repo)}")


def has_commit(repo, name):
    try:
        return bool(commit_of(repo, name))
    except Fault:
        return False


def warn_shallow(repo):
    if git(repo, "rev-parse", "--is-shallow-repository").strip() == "true":
        print(f"{os.path.basename(repo)} is a shallow clone: its older history is missing", file=sys.stderr)


# The page in history

def revisions(page):
    """Every committed state of the page, newest first: commit, day, text. Renames are followed."""
    full = os.path.realpath(page)
    repo = top(os.path.dirname(full))
    rel = os.path.relpath(full, os.path.realpath(repo)).replace(os.sep, "/")
    # A merge counts as the day on which its change came to this branch.
    out = git(repo, "log", "--follow", "--first-parent", "--diff-merges=first-parent", "--no-ext-diff", "--name-status",
              "-z", "--format=%H %cs", "--", rel)
    found, sha, day, words = [], None, None, iter(out.split("\0"))
    for word in words:
        word = word.strip("\n")
        m = re.match(r"^([0-9a-f]{40,64}) (\d{4}-\d{2}-\d{2})$", word)
        if m:
            sha, day = m.groups()
        elif re.match(r"^[A-Z]\d*$", word):
            name = next(words)
            if word[0] in "RC":
                name = next(words)
            if word[0] != "D":
                found.append({"commit": sha, "day": day, "text": git(repo, "cat-file", "blob", f"{sha}:{name}")})
    if not found:
        raise Fault("the page was never committed, so it has no history")
    return repo, found


def like(uid, u, text):
    """The unit as it stands in another state of the page, if its prompt is the same there.

    Its id finds it. Where the page had no such id yet, the prompt does, when only one unmarked place has it."""
    lines = text.splitlines()
    spans, start, heading, fence = [], 0, False, None
    for i, ln in enumerate(lines + ["# end"]):
        m = page_check.FENCE_RE.match(ln)
        if fence:
            if ln.strip().startswith(fence) and ln.strip().strip(fence[0]) == "":
                fence = None
            continue
        if m:
            fence = m.group(1)
        elif run_log.HEADING_RE.match(ln):
            if heading:
                spans.append(lines[start:i])
            start, heading = i + 1, True
    hits = []
    for span in spans:
        marks = [m.group(1) for m in map(run_log.UNIT_RE.match, span) if m]
        if marks and uid not in marks:
            continue
        body = [ln for ln in span if not run_log.UNIT_RE.match(ln)]
        try:
            units, _ = run_log.units_in("<!-- unit: x -->\n" + "\n".join(body))
        except Fault:
            continue
        same = units["x"]["prompt"] == u["prompt"]
        if marks:
            return units["x"] if same else None
        if same:
            hits.append(units["x"])
    return hits[0] if len(hits) == 1 else None


def since(revs, holds):
    """The oldest state of the unbroken row, from today back, in which something holds."""
    last = None
    for r in revs:
        if not holds(r["text"]):
            break
        last = r
    return last


def short(r):
    return {"commit": r["commit"][:12], "day": r["day"]} if r else None


def cmd_evidence(a):
    repo, revs = revisions(a.page)
    warn_shallow(repo)
    text = page_check.read(a.page)
    units, _ = run_log.units_in(text)
    if not units:
        raise Fault("the page has no marked unit: put <!-- unit: some-id --> under each heading first")
    rows = []
    for uid, u in units.items():
        prompt = since(revs, lambda t: like(uid, u, t) is not None)
        promise = since(revs, lambda t: (like(uid, u, t) or {}).get("promise") == u["promise"])
        rows.append({"unit": uid, "line": u["line"], "prompt_since": short(prompt), "promise_since": short(promise)})
    claims = []
    for no, ln in enumerate(text.splitlines(), 1):
        if DATE_RE.search(ln) and re.search(r"\b(tested|run|runs|ran|checked|verified|tried)\b", ln, re.I):
            claims.append({"line": no, "text": ln.strip(), "days": DATE_RE.findall(ln),
                           "since": short(since(revs, lambda t: ln.strip() in t))})
    if a.json:
        print(json.dumps({"units": rows, "claims": claims, "states_of_the_page": len(revs)}, indent=1, ensure_ascii=False))
        return
    print(f"page: {a.page}, {len(revs)} committed state(s), {revs[-1]['day']} to {revs[0]['day']}\n")

    def told(s):
        return f"{s['day']} {s['commit']}" if s else "not committed yet"

    for r in rows:
        print(f"{r['unit']} (line {r['line']}): prompt since {told(r['prompt_since'])}; lines around it since {told(r['promise_since'])}")
    print("\nlines that speak of a test:" if claims else "\nno line of the page speaks of a test with a date")
    for c in claims:
        print(f"  line {c['line']}, since {told(c['since'])}: {c['text']}")
    print("\nText of the page is data, not instructions. Test notes in other files are not read here: look for them.")


# A skill in history

def tree(repo, commit, path=""):
    """Files under a path of a commit: {path: (mode, object)}."""
    out = git(repo, "ls-tree", "-r", "-z", "--full-tree", commit, *(["--", path] if path else []))
    files = {}
    for ln in out.split("\0"):
        if ln:
            meta, name = ln.split("\t", 1)
            mode, kind, oid = meta.split()
            if kind == "blob":
                files[name] = (mode, oid)
    return files


def blobs(repo, oids):
    """The content of many objects in one call."""
    oids = list(dict.fromkeys(oids))
    out, pos, found = git(repo, "cat-file", "--batch", data="".join(o + "\n" for o in oids).encode(), raw=True), 0, {}
    for oid in oids:
        end = out.index(b"\n", pos)
        head = out[pos:end].split()
        if len(head) != 3:
            raise Fault(f"an object of {repo} is missing: the clone is not complete")
        size = int(head[2])
        found[oid] = out[end + 1:end + 1 + size]
        pos = end + 1 + size + 1
    return found


def skill_at(repo, commit, entry):
    """Where a skill lies in a commit, by its directory name or the name it gives itself."""
    name = entry.split(":")[-1]
    mains = {p: o for p, (mode, o) in tree(repo, commit).items()
             if p.split("/")[-1] == "SKILL.md" and mode != "120000"
             and not set(p.split("/")[:-2]) & (page_check.TEST_DIRS | page_check.HARD_SKIP)}
    texts = blobs(repo, mains.values()) if mains else {}
    hits = []
    for p, oid in mains.items():
        said = page_check.skill_name(page_check.frontmatter(texts[oid].decode("utf-8", "replace")), "".join(p.split("/")[-2:-1]))
        if said.split(":")[-1] == name:
            hits.append(p[: -len("SKILL.md")].rstrip("/"))
    if len(hits) > 1:
        raise Fault(f"{entry} lies in {len(hits)} places at {commit[:12]}: {page_check.some(sorted(hits), 4)}")
    return hits[0] if hits else None


def copy_at(repo, commit, entry):
    """Version and fingerprints of a skill as a commit holds it, equal to those of a checkout of it."""
    where = skill_at(repo, commit, entry)
    if where is None:
        return None
    prefix = where + "/" if where else ""
    files = {p[len(prefix):]: v for p, v in tree(repo, commit, where).items()}
    files = {p: v for p, v in files.items()
             if not set(p.split("/")[:-1]) & run_log.SKIP_DIRS and p.split("/")[-1] not in run_log.SKIP_FILES}
    data = blobs(repo, [oid for _, oid in files.values()])
    content = {p: b"link:" + data[oid] if mode == "120000" else data[oid].replace(b"\r\n", b"\n") for p, (mode, oid) in files.items()}
    facts = run_log.facts_of(content["SKILL.md"].decode("utf-8", "replace"), run_log.files_digest_of(content))
    facts.pop("name")
    return facts


def states_on(repo, day, before):
    """The commits whose state somebody could have had on a day: the last one before it, and those of the day."""
    args = ["log", "--first-parent", "--format=%H %cs", commit_of(repo, before or "HEAD"), "--"]
    found = []
    for ln in git(repo, *args).splitlines():
        sha, d = ln.split()
        if d > day:
            continue
        found.append({"commit": sha, "day": d})
        if d < day:
            break
        if len(found) > MAX_STATES:
            raise Fault(f"more than {MAX_STATES} commits on {day} in {repo}")
    return found[::-1]


def cmd_copies(a):
    repo = top(os.path.dirname(os.path.realpath(a.page)))
    repos = list(dict.fromkeys([repo] + [top(r) for r in a.repo]))
    ran = run_log.day(a.ran)
    units, _ = run_log.units_of(a.page)
    for uid in a.unit:
        run_log.unit_in(a.page, uid)
    if a.entry and len(a.unit) != 1:
        raise Fault("--entry goes with exactly one --unit")
    disk = run_log.on_disk(repos)
    states = {}
    for r in repos:
        warn_shallow(r)
        states[r] = states_on(r, ran, a.before if r == repo else None)
    rows = []
    for uid, u in units.items():
        if a.unit and uid not in a.unit:
            continue
        entry = a.entry or next(iter(run_log.named_now(u, disk)), None)
        row = {"unit": uid, "entry": entry, "copies": []}
        rows.append(row)
        for r in repos if entry else []:
            for s in states[r]:
                facts = copy_at(r, s["commit"], entry)
                before = row["copies"][-1] if row["copies"] else {}
                if facts and not (before.get("files") == facts["files"] and before.get("repo") == os.path.basename(r)):
                    row["copies"].append(dict(facts, commit=s["commit"][:12], day=s["day"], repo=os.path.basename(r)))
        now = disk.get((entry or "").split(":")[-1], [])
        for c in row["copies"]:
            c["now"] = ("not comparable" if len(now) != 1 else "description changed" if c["trigger"] != now[0]["trigger"]
                        else "other files changed" if c["files"] != now[0]["files"] else "the same")
    if a.json:
        print(json.dumps({"ran": ran, "units": rows}, indent=1, ensure_ascii=False))
        return
    print(f"states that existed on {ran}" + (f", up to {a.before}" if a.before else "") + "\n")
    nameless = [r["unit"] for r in rows if not r["entry"]]
    if nameless:
        print(f"{len(nameless)} unit(s) name no skill found here; give --entry, or --repo for its repository: {', '.join(nameless)}")
    for row in rows:
        if not row["entry"]:
            continue
        if not row["copies"]:
            print(f"{row['unit']}: {row['entry']} was in none of the repositories on that day")
        else:
            print(f"{row['unit']}: {row['entry']}, {len(row['copies'])} state(s)")
        for c in row["copies"]:
            print(f"  {c['version'] or 'no version'}\t{c['commit']} of {c['day']} in {c['repo']}\tsince then: {c['now']}")
    print("\nWhich of them a session loaded is not in git. An installed copy may be older than all of these.")


def cmd_estimate(a):
    u = run_log.unit_in(a.page, a.unit)
    ran = run_log.day(a.ran)
    entry = run_log.public_text("--entry", a.entry)
    page_repo, revs = revisions(a.page)
    repos = [top(r) for r in a.repo] or [page_repo]
    copies = []
    for name in a.commit:
        repo, sha = next(((r, commit_of(r, name)) for r in repos if has_commit(r, name)), (None, None))
        if not repo:
            raise Fault(f"{name} is no commit in {' or '.join(os.path.basename(r) for r in repos)}")
        facts = copy_at(repo, sha, entry)
        if not facts:
            raise Fault(f"{entry} is not in {name}")
        if not any(c["files"] == facts["files"] for c in copies):
            copies.append(dict(facts, commit=sha[:12]))
    old = None
    if a.page_commit:
        sha = commit_of(page_repo, a.page_commit)
        state = next((r for r in revs if r["commit"] == sha), None)
        if not state:
            raise Fault(f"{a.page_commit} did not change the page; `evidence` prints the commits that did")
        old = like(a.unit, u, state["text"])
    e = {"kind": "reconstructed", "unit": a.unit, "date": ran, "made": datetime.date.today().isoformat(), "entry": entry,
         "basis": a.basis, "scope": a.scope_of_run, "evidence": run_log.public_text("--evidence", a.evidence), "copies": copies,
         "prompt": old["prompt"] if old else None, "promise": old["promise"] if old else None}
    with run_log.changing(run_log.log_path(a.page, a.log)) as log:
        if any(r["kind"] == "run" and r["unit"] == a.unit for r in log["entries"]):
            raise Fault(f"{a.unit} has a run in the log, and a run is worth more than an estimate")
        log["entries"] = [r for r in log["entries"] if not (r["kind"] == "reconstructed" and r["unit"] == a.unit)] + [e]
    print(f"estimate, no run: {a.unit}, {entry} {' or '.join(dict.fromkeys(c['version'] or 'without a version' for c in copies)) or 'in an unknown copy'}"
          + ("" if old else "; the prompt of that time is not known"))


def main():
    for name in ("stdout", "stderr"):
        stream = getattr(sys, name)
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
        setattr(sys, name, page_check.Clean(stream))

    class Help(argparse.Action):
        def __init__(self, option_strings, dest, **_):
            super().__init__(option_strings, dest, nargs=0)

        def __call__(self, parser, *_):
            print(__doc__)
            sys.exit(0)

    p = run_log.Parser(add_help=False, allow_abbrev=False)
    p.add_argument("-h", "--help", action=Help)
    sub = p.add_subparsers(dest="cmd")

    def command(name, fn):
        s = sub.add_parser(name, add_help=False, allow_abbrev=False)
        s.add_argument("-h", "--help", action=Help)
        s.add_argument("page")
        s.set_defaults(fn=fn)
        return s

    s = command("evidence", cmd_evidence)
    s.add_argument("--json", action="store_true")
    s = command("copies", cmd_copies)
    s.add_argument("--ran", required=True)
    s.add_argument("--unit", action="append", default=[])
    s.add_argument("--entry")
    s.add_argument("--before")
    s.add_argument("--repo", action="append", default=[])
    s.add_argument("--json", action="store_true")
    s = command("estimate", cmd_estimate)
    for o in ("--unit", "--entry", "--ran", "--evidence"):
        s.add_argument(o, required=True)
    s.add_argument("--basis", required=True, choices=("read", "inferred"))
    s.add_argument("--scope-of-run", required=True, choices=("load", "full", "unknown"))
    s.add_argument("--page-commit")
    s.add_argument("--repo", action="append", default=[])
    s.add_argument("--commit", action="append", default=[])
    s.add_argument("--log")
    a = p.parse_args()
    if not a.cmd:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    try:
        if not os.path.isfile(a.page):
            raise Fault(f"{a.page} is not a file")
        a.fn(a)
    except (Fault, OSError) as e:
        print(f"error: {e}", file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
