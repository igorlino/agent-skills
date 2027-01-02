#!/usr/bin/env python3
"""Keep the log of test runs of a page of example prompts, and say what to look at again.

  prompt-run-log.py record PAGE --unit ID --entry NAME --agent NAME --agent-version V --model M
                           --tools all|load-only|TEXT --scope-of-run load|full
                           --loaded NAME[,NAME]|none --result pass|fail|blocked
                           [--copy PATH] [--copy-from project|user|plugin|other]
                           [--date YYYY-MM-DD] [--note TEXT] [--log FILE]
  prompt-run-log.py review PAGE --unit ID --copy PATH --note REASON [--date D] [--log FILE]
  prompt-run-log.py wrote  PAGE [--unit ID]... [--note TEXT] [--date D] [--log FILE]
  prompt-run-log.py stale  PAGE [--root ROOT] [--skills DIR]... [--json] [--log FILE]

`record` adds one run that took place. --copy is the skill directory, or the command or
prompt file, that the session really had: the script takes its version and fingerprints
from there. Leave it out when the entry point is not a file, or the copy is not known.
`review` says that somebody read a change and needs no new run, with the reason. It covers
changed files and changed lines of outcome, never a changed prompt or trigger.
`wrote` records that the page was written or revised with this version of this skill.
`stale` compares the log with the page and with the entry points under ROOT, and with
those under each --skills DIR, for entry points that live in another repository.

A unit is marked in the page by a comment of its own line, under the unit's heading:

  <!-- unit: lint-in-ci -->

It reaches to the next heading or the next mark. The id stays when the heading or the
prompt changes. Its code blocks are the prompt; the text around them is the promise.

The log is JSON: PAGE without its ending plus `.runs.json`, or the file of --log.
`record`, `review` and `wrote` write that file and nothing else; `stale` writes nothing.
Estimates from the history of a repository come from prompt-history.py. `stale` shows one only
where no run is recorded, and uses it only to say which unit to run first.
No command starts an agent, uses the network, or stores a path.
Needs Python 3.9 or later and nothing else.

`stale` never says that a prompt works. It compares fingerprints; only a run shows behavior.

Exit codes: 0 done, whatever the states are; 2 wrong usage, or a file that cannot be used.
"""
import argparse
import contextlib
import datetime
import hashlib
import importlib.util
import json
import os
import re
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
_spec = importlib.util.spec_from_file_location("prompt_page_check", os.path.join(HERE, "prompt-page-check.py"))
page_check = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(page_check)

SCHEMA = 1
UNIT_RE = re.compile(r"^\s*<!--\s*unit:\s*(.*?)\s*-->\s*$")
ID_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
HEADING_RE = re.compile(r"^#{1,6}\s")
SKIP_DIRS = {".git", "__pycache__", "node_modules"}
SKIP_FILES = {".DS_Store", ".git"}  # in a linked worktree `.git` is a file
# What decides whether an agent loads a skill by itself.
TRIGGER_KEYS = ("name", "description", "when_to_use", "disable-model-invocation", "user-invocable")
HOME_PATH_RE = re.compile(r"(/Users/|/home/|/root/|[A-Za-z]:\\+Users\\)", re.I)
# `reconstructed` is an estimate from history: read, shown, and never taken for a run.
KINDS = ("run", "review", "reconstructed")


class Help(argparse.Action):
    def __init__(self, option_strings, dest, **_):
        super().__init__(option_strings, dest, nargs=0)

    def __call__(self, parser, *_):
        print(__doc__)
        sys.exit(0)


class Parser(argparse.ArgumentParser):
    def error(self, message):
        print(f"error: {message}; --help shows the usage", file=sys.stderr)
        sys.exit(2)


class Fault(Exception):
    """Something the person has to repair; the text says what."""


def digest(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def squash(text):
    return " ".join(text.split())


# The page

def units_of(page):
    """The marked units of a page, by id, and the prompt blocks that stand in none."""
    return units_in(page_check.read(page))


def units_in(text):
    lines = text.splitlines()
    units, cur, heading, fence, block = {}, None, "", None, []
    for no, ln in enumerate(lines, 1):
        m = page_check.FENCE_RE.match(ln)
        if fence:
            s = ln.strip()
            if s.startswith(fence) and s.strip(fence[0]) == "":
                fence = None
                if cur:
                    cur["blocks"].append("\n".join(block))
            else:
                block.append(ln.rstrip())
            if cur:
                cur["end"] = no
            continue
        if m:
            fence, block = m.group(1), []
            continue
        if HEADING_RE.match(ln):
            heading, cur = ln.lstrip("#").strip(), None
            continue
        mark = UNIT_RE.match(ln)
        if mark:
            uid = mark.group(1)
            if not ID_RE.match(uid):
                raise Fault(f"line {no}: \"{uid}\" is no unit id: use lower-case letters, digits and single hyphens")
            if uid in units:
                raise Fault(f"line {no}: the unit id {uid} is used twice; the first is on line {units[uid]['line']}")
            cur = units[uid] = {"line": no, "end": no, "heading": heading, "blocks": [], "text": []}
            continue
        if cur:
            cur["text"].append(ln)
            cur["end"] = no
    if fence:
        raise Fault("a code block is never closed, so the units after it cannot be read")
    for uid, u in units.items():
        if not u["blocks"]:
            raise Fault(f"line {u['line']}: the unit {uid} has no code block before the next heading")
        u["prompt"] = digest(json.dumps([b.strip() for b in u["blocks"]]))
        u["promise"] = digest(squash(" ".join(u["text"])))
    spans = [(u["line"], u["end"]) for u in units.values()]
    loose = [b["line"] for b in page_check.measure(text)["prompt_blocks"]
             if not any(a <= b["line"] <= z for a, z in spans)]
    return units, loose


# The copy of an entry point

def version_of(text):
    """`version` of a frontmatter: at the top level, or under `metadata`."""
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return None
    parent = ""
    for ln in lines[1:]:
        if ln.strip() == "---":
            break
        if re.match(r"^[A-Za-z]", ln):
            parent = ln.split(":", 1)[0]
        m = re.match(r"^(\s*)version:\s*(.+?)\s*$", ln)
        if m and (not m.group(1) or parent == "metadata"):
            return re.sub(r"\s+#.*$", "", m.group(2)).strip("\"'") or None
    return None


def content(path):
    with open(path, "rb") as fh:
        # A checkout on Windows may differ only in its line ends.
        return fh.read().replace(b"\r\n", b"\n")


def files_digest_of(files):
    """One digest over the names and the content of files, given as {relative path: bytes}."""
    h = hashlib.sha256()
    for rel in sorted(files):
        h.update(rel.encode("utf-8") + b"\0" + hashlib.sha256(files[rel]).digest())
    return h.hexdigest()


def facts_of(text, files_digest):
    fm = page_check.frontmatter(text)
    trigger = digest("\n".join(f"{k}={squash(fm.get(k, ''))}" for k in TRIGGER_KEYS))
    name = page_check.skill_name(fm, "*")  # a title is no name: the star stands for a directory not known here
    return {"name": None if name == "*" else name, "version": version_of(text), "trigger": trigger, "files": files_digest}


def fingerprint(path):
    """Version, trigger and files of a skill directory, or of one command or prompt file."""
    path = os.path.realpath(path)
    if os.path.isdir(path):
        main = os.path.join(path, "SKILL.md")
        if not os.path.isfile(main):
            raise Fault("--copy names a directory without a SKILL.md")
        found = []

        def stop(err):
            raise err

        for base, dirs, files in os.walk(path, onerror=stop):
            for d in list(dirs):
                if os.path.islink(os.path.join(base, d)):
                    files.append(d)
            dirs[:] = [d for d in dirs if d not in SKIP_DIRS and not os.path.islink(os.path.join(base, d))]
            found += [os.path.join(base, f) for f in files if f not in SKIP_FILES]
        # A link is taken as its target's name: what it points to may be outside the skill.
        files_digest = files_digest_of({
            os.path.relpath(f, path).replace(os.sep, "/"): b"link:" + os.readlink(f).encode() if os.path.islink(f) else content(f)
            for f in found})
    elif os.path.isfile(path):
        main = path
        files_digest = hashlib.sha256(content(path)).hexdigest()
    else:
        raise Fault("--copy names nothing that exists")
    return facts_of(page_check.read(main), files_digest)


# The log

def log_path(page, given):
    return given or os.path.splitext(page)[0] + ".runs.json"


@contextlib.contextmanager
def changing(path):
    """Read the log, let the caller change it, write it back. One at a time: two sessions may record at once."""
    if os.path.islink(path):
        raise Fault(f"the log {path} is a link; name the file itself with --log")
    lock = path + ".lock"
    for _ in range(100):
        try:
            os.close(os.open(lock, os.O_CREAT | os.O_EXCL | os.O_WRONLY))
            break
        except FileExistsError:
            time.sleep(0.1)
    else:
        raise Fault(f"another run of this script holds {lock}; remove that file when none is running")
    try:
        log = load(path)
        yield log
        save(path, log)
    finally:
        os.unlink(lock)


def load(path):
    if not os.path.exists(path):
        return {"schema": SCHEMA, "written": [], "entries": []}
    try:
        with open(path, encoding="utf-8") as fh:
            log = json.load(fh)
    except (ValueError, OSError) as e:
        raise Fault(f"the log {path} cannot be read: {e}")
    if not isinstance(log, dict) or log.get("schema") != SCHEMA:
        raise Fault(f"the log {path} has not the schema {SCHEMA} that this script knows")
    if not isinstance(log.get("written"), list) or not isinstance(log.get("entries"), list):
        raise Fault(f"the log {path} has no lists `written` and `entries`")
    for i, e in enumerate(log["entries"], 1):
        if not isinstance(e, dict) or e.get("kind") not in KINDS or not e.get("unit") or not e.get("date"):
            raise Fault(f"entry {i} of the log {path} has no known kind, no unit or no date")
        if e["kind"] == "run" and not all(k in e for k in ("entry", "agent", "scope", "result", "loaded", "prompt", "promise", "copy")):
            raise Fault(f"entry {i} of the log {path} is a run with a missing field")
        if e["kind"] == "run" and e["copy"] is not None and not (
                isinstance(e["copy"], dict) and e["copy"].get("trigger") and e["copy"].get("files")):
            raise Fault(f"entry {i} of the log {path} has a copy without its fingerprints")
        if e["kind"] == "reconstructed":
            copies = e.get("copies", [])
            if not isinstance(copies, list) or not all(
                    isinstance(c, dict) and isinstance(c.get("version"), (str, type(None)))
                    and all(isinstance(c.get(k), str) for k in ("trigger", "files", "commit")) for c in copies):
                raise Fault(f"entry {i} of the log {path} is an estimate with a copy that cannot be read")
        if e["kind"] == "review" and not all(k in e for k in ("files", "promise")):
            raise Fault(f"entry {i} of the log {path} is a review with a missing field")
    return log


def save(path, log):
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(os.path.abspath(path)), prefix=".runs-", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(log, fh, indent=2, ensure_ascii=False)
            fh.write("\n")
        os.chmod(tmp, os.stat(path).st_mode & 0o777 if os.path.exists(path) else 0o644)
        os.replace(tmp, path)
    except BaseException:
        os.unlink(tmp)
        raise


def public_text(label, value):
    """The log is committed: no home directory, and no character that hides."""
    if value is None:
        return None
    value = squash(page_check.CONTROL_RE.sub("", value))
    if not value:
        raise Fault(f"{label} is empty")
    if HOME_PATH_RE.search(value) or os.path.expanduser("~") in value:
        raise Fault(f"{label} holds a path of a home directory; the log is published with the page")
    return value


def day(value):
    if value is None:
        return datetime.date.today().isoformat()
    try:
        d = datetime.date.fromisoformat(value)
    except ValueError:
        raise Fault(f"--date {value} is not a date as YYYY-MM-DD")
    if d > datetime.date.today():
        raise Fault(f"--date {value} is in the future")
    return d.isoformat()


def same_name(a, b):
    """A plugin puts its own name in front: `tools:lint` is `lint`, and not `other:lint`."""
    if ":" in a and ":" in b:
        return a == b
    return a.split(":")[-1] == b.split(":")[-1]


def unit_in(page, uid):
    units, _ = units_of(page)
    if uid not in units:
        known = ", ".join(units) or "none; mark one with <!-- unit: some-id -->"
        raise Fault(f"the page has no unit {uid}. Its units: {known}")
    return units[uid]


def cmd_record(a):
    u = unit_in(a.page, a.unit)
    entry = public_text("--entry", a.entry)
    loaded = [] if a.loaded.strip() == "none" else [public_text("--loaded", n) for n in a.loaded.split(",") if n.strip()]
    if a.loaded.strip() != "none" and not loaded:
        raise Fault("--loaded is empty: name what loaded, or say none")
    started = any(same_name(entry, n) for n in loaded)
    if a.result == "pass" and not started:
        raise Fault(f"a run passes only when {entry} started, and --loaded does not name it")
    if a.result == "fail" and a.scope_of_run == "load" and started:
        raise Fault(f"{entry} started, so this load check did not fail; use --scope-of-run full when its outcome was wrong")
    copy = None
    if a.copy:
        copy = fingerprint(a.copy)
        name = copy.pop("name")
        if name and not same_name(name, entry):
            raise Fault(f"--copy holds {name}, and --entry says {entry}")
        copy["from"] = a.copy_from
    e = {"kind": "run", "unit": a.unit, "date": day(a.date), "entry": entry,
         "agent": public_text("--agent", a.agent), "agent_version": public_text("--agent-version", a.agent_version),
         "model": public_text("--model", a.model), "tools": public_text("--tools", a.tools),
         "scope": a.scope_of_run, "loaded": loaded, "result": a.result,
         "prompt": u["prompt"], "promise": u["promise"], "copy": copy}
    if a.note is not None:
        e["note"] = public_text("--note", a.note)
    with changing(log_path(a.page, a.log)) as log:
        log["entries"].append(e)
    print(f"recorded: {a.unit}, {a.scope_of_run} run, {a.result}"
          + (f", {entry} {copy['version'] or 'without a version'}" if copy else f", the copy of {entry} is unknown"))


def cmd_review(a):
    u = unit_in(a.page, a.unit)
    copy = fingerprint(a.copy)
    e = {"kind": "review", "unit": a.unit, "date": day(a.date), "promise": u["promise"],
         "files": copy["files"], "version": copy["version"], "note": public_text("--note", a.note)}
    with changing(log_path(a.page, a.log)) as log:
        runs = [r for r in log["entries"] if r["kind"] == "run" and r["unit"] == a.unit]
        if not runs:
            raise Fault(f"{a.unit} has no run, so there is nothing a review could carry on")
        if copy["name"] and not any(same_name(copy["name"], r["entry"]) for r in runs):
            raise Fault(f"--copy holds {copy['name']}, which no run of {a.unit} names")
        log["entries"].append(e)
    print(f"reviewed, not run: {a.unit}")


def own_version():
    return version_of(page_check.read(os.path.join(HERE, "..", "SKILL.md")))


def cmd_wrote(a):
    for uid in a.unit:
        unit_in(a.page, uid)
    w = {"date": day(a.date), "skill": "prompt-cookbook-assistant", "version": own_version(), "units": a.unit or "all"}
    if a.note is not None:
        w["note"] = public_text("--note", a.note)
    with changing(log_path(a.page, a.log)) as log:
        log["written"].append(w)
    print(f"recorded: the page was written with prompt-cookbook-assistant {w['version']}")


# The states

def on_disk(roots):
    """Fingerprints of the entry points under the roots, by name."""
    out = {}
    for root in roots:
        for e in page_check.inventory(root):
            path = os.path.join(root, e["path"])
            fp = fingerprint(os.path.dirname(path) if e["kind"] == "skill" else path)
            known = out.setdefault(e["name"].split(":")[-1], [])
            if not any(k["files"] == fp["files"] for k in known):
                known.append(fp)
    return out


def versions(run, now):
    old, new = (run["copy"] or {}).get("version"), now["version"]
    return f"recorded {old or 'without a version'}, on disk {new or 'without a version'}"


def named_now(u, names):
    """The known entry points that the lines around a prompt name in code, the first one first: the tag comes first."""
    text = "\n".join(u["text"])
    at = [(m.start(), n) for n in names for m in [re.search(r"`(?:[\w.-]+:)?" + re.escape(n) + r"`", text)] if m]
    return [n for _, n in sorted(at)]


def moved(u, entry, disk):
    """The entry point the page names today, when it is no longer the one that was tested."""
    tested = entry.split(":")[-1]
    names = named_now(u, set(disk) | {tested})
    return names[0] if names and tested not in names else None


def judge(u, runs, reviews, disk):
    """The state of one unit in one agent, with the reasons."""
    runs = [r for r in runs if r["result"] != "blocked"]
    if not runs:
        return "never-run", ["only blocked runs are recorded"]
    last = runs[-1]
    other = moved(u, last["entry"], disk)
    if other:
        return "suspect", [f"the page names {other} now, and the runs were for {last['entry']}: run it again"]
    copies = disk.get(last["entry"].split(":")[-1], [])
    if not last["copy"]:
        why = ["the last run does not say which copy it had"]
        if last["prompt"] != u["prompt"]:
            why.append("the prompt changed")
        if last["result"] == "fail":
            why.append("the last run failed")
        return "unknown", why
    if not copies:
        return "not-found", [f"{last['entry']} is not on disk here: removed, renamed, or kept in another repository (--skills)"]
    if len(copies) > 1:
        return "unknown", [f"{len(copies)} different copies of {last['entry']} are on disk; narrow --root"]
    now = copies[0]

    def loads_now(r):
        return bool(r["copy"]) and r["prompt"] == u["prompt"] and r["copy"]["trigger"] == now["trigger"]

    why = []
    if not loads_now(last):
        if last["prompt"] != u["prompt"]:
            why.append("the prompt changed: run it again")
        if last["copy"]["trigger"] != now["trigger"]:
            why.append(f"the name or description that starts {last['entry']} differs ({versions(last, now)}): run a load check")
    elif not any(same_name(last["entry"], n) for n in last["loaded"]):
        return "broken", [f"the last run did not start {last['entry']}"]

    fulls = [r for r in runs if r["scope"] == "full"]
    if fulls:
        full = fulls[-1]
        # A review stands for a run only as far as it was written after it.
        after = [v for v in reviews if v["_no"] > full["_no"]] if full["result"] == "pass" else []
        files_ok = bool(full["copy"]) and full["copy"]["files"] == now["files"]
        promise_ok = full["promise"] == u["promise"]
        # One record has to cover both: files of the run with lines of the review were never seen together.
        reviewed = not (files_ok and promise_ok) and bool(after) and (
            after[-1]["files"] == now["files"] and after[-1]["promise"] == u["promise"])
        if reviewed:
            files_ok = promise_ok = True
        if loads_now(full) and files_ok and promise_ok and full["result"] == "fail":
            return "broken", why + ["the last full run did not do what the page says"]
        if full["result"] == "fail":
            why.append("the last full run failed, and something changed since: run it in full again")
        else:
            if not files_ok and full["copy"]:
                why.append(f"files of {full['entry']} differ from the full run ({versions(full, now)}): "
                           "read the change, then run in full or record a review")
            elif not full["copy"]:
                why.append("the last full run does not say which copy it had")
            if not promise_ok:
                why.append("the lines around the prompt changed since the full run: run in full or record a review")
            if not loads_now(full) and not why:
                why.append("the full run had another prompt or description: run it in full again")
            if not why:
                return "tested", [f"full run, then a review on {after[-1]['date']}"] if reviewed else []
    if why:
        return "suspect", why
    return "load-tested", ["no full run: the lines of outcome rest on the skill's text"]


def guess(u, e, disk):
    """What an estimate says about a unit without a run: how urgent the first run is (0 is first), and why."""
    about = f"estimate from history, no run: about {e['date']}"
    copies = e.get("copies", [])
    if copies:
        seen = list(dict.fromkeys(c["version"] or f"without a version (commit {c['commit']})" for c in copies))
        about += f", {e.get('entry')} {' or '.join(seen)}"
    else:
        about += ", the copy is not known"
    now = disk.get(str(e.get("entry", "")).split(":")[-1], [])
    if e.get("prompt") != u["prompt"]:
        return 0, [about, "the prompt is not known to be the one of that time: run it first"]
    other = moved(u, str(e.get("entry", "")), disk)
    if other:
        return 0, [about, f"the page names {other} now: run it first"]
    if len(now) != 1 or not copies:
        return 1, [about, "nothing to compare with"]
    if any(c.get("trigger") != now[0]["trigger"] for c in copies):
        return 0, [about, "the name or description has changed since, or may have: run it first"]
    if e.get("scope") == "load":
        return 3, [about, "the prompt, and what makes the skill start, have not changed since that load check: run it last"]
    if any(c.get("files") != now[0]["files"] for c in copies) or e.get("promise") != u["promise"]:
        return 2, [about, "other files of the skill, or the lines around the prompt, have changed since, or may have"]
    return 3, [about, "nothing it rests on has changed since: run it last"]


ORDER = ("broken", "suspect", "not-found", "unknown", "never-run", "load-tested", "tested")


def cmd_stale(a):
    path = log_path(a.page, a.log)
    units, loose = units_of(a.page)
    log = load(path)
    root = a.root or page_check.find_root(a.page)
    for d in [root] + a.skills:
        if not os.path.isdir(d):
            raise Fault(f"{d} is not a directory")
    entries = [dict(e, _no=i) for i, e in enumerate(log["entries"])]
    entries.sort(key=lambda e: e["date"])
    for i, e in enumerate(entries):
        e["_no"] = i
    disk = on_disk([root] + a.skills) if any(e["kind"] != "review" for e in entries) else {}
    rows = []
    for uid, u in units.items():
        mine = [e for e in entries if e["unit"] == uid]
        runs = [e for e in mine if e["kind"] == "run"]
        if not runs:
            # A run replaces every estimate; without one, the last estimate says how urgent the first run is.
            guesses = [e for e in mine if e["kind"] == "reconstructed"]
            turn, extra = guess(u, guesses[-1], disk) if guesses else (1, [])
            rows.append({"unit": uid, "line": u["line"], "state": "never-run", "agent": None, "turn": turn,
                         "why": ["no run is recorded"] + extra})
        for agent in sorted({r["agent"] for r in runs}):
            its = [r for r in runs if r["agent"] == agent]
            state, why = judge(u, its, [e for e in mine if e["kind"] == "review"], disk)
            seen = [r for r in its if r["result"] != "blocked" and r["prompt"] == u["prompt"]]
            started = sum(1 for r in seen if any(same_name(r["entry"], n) for n in r["loaded"]))
            # A blocked run showed nothing, so its agent and date must not stand next to a state.
            shown = ([r for r in its if r["result"] != "blocked"] or its)[-1]
            rows.append({"unit": uid, "line": u["line"], "state": state, "why": why,
                         "agent": agent, "agent_version": shown.get("agent_version"), "model": shown.get("model"),
                         "date": shown["date"], "started": started, "runs_of_this_prompt": len(seen)})
    rows.sort(key=lambda r: (ORDER.index(r["state"]), r.get("turn", 0), r["line"]))
    gone = sorted({e["unit"] for e in entries} - set(units))
    last = log["written"][-1] if log["written"] else None
    if a.json:
        json.dump({"log": os.path.basename(path), "units": rows, "blocks_without_id": loose, "ids_not_on_the_page": gone,
                   "written": last, "skill_version_now": own_version()}, sys.stdout, indent=1, ensure_ascii=False)
        print()
        return
    print(f"page: {a.page}; log: {path}" + ("" if os.path.exists(path) else " (not there yet)"))
    if last:
        print(f"last written with prompt-cookbook-assistant {last.get('version')} on {last.get('date')}; this is {own_version()}")
    else:
        print("the version of this skill that wrote the page is not recorded")
    print()
    for r in rows:
        ran = (f"{r['agent']} {r['agent_version']}, {r['model']}, {r['date']}, started in {r['started']} of "
               f"{r['runs_of_this_prompt']} run(s) of this prompt") if r["agent"] else ""
        print(f"{r['state']:<12} {r['unit']} (line {r['line']})" + (f": {ran}" if ran else ""))
        for w in r["why"]:
            print(f"{'':<12} - {w}")
    if loose:
        print(f"\nprompt block(s) in no marked unit: lines {page_check.lines_of(loose)}")
    if gone:
        print(f"\nin the log and not on the page (removed, or the id was changed): {page_check.some(gone)}")
    counts = ", ".join(f"{sum(1 for r in rows if r['state'] == s)} {s}" for s in ORDER if any(r["state"] == s for r in rows))
    print(f"\n{len(units)} unit(s): {counts or 'none is marked'}")
    print("Not seen: whether a prompt works, a new skill that answers the same request, and a newer agent or model.")


def main():
    for name in ("stdout", "stderr"):
        stream = getattr(sys, name)
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
        setattr(sys, name, page_check.Clean(stream))
    p = Parser(add_help=False, allow_abbrev=False)
    p.add_argument("-h", "--help", action=Help)
    sub = p.add_subparsers(dest="cmd")

    def command(name, fn):
        s = sub.add_parser(name, add_help=False, allow_abbrev=False)
        s.add_argument("-h", "--help", action=Help)
        s.add_argument("page")
        s.add_argument("--log")
        s.set_defaults(fn=fn)
        return s

    s = command("record", cmd_record)
    for o in ("--unit", "--entry", "--agent", "--agent-version", "--model", "--tools", "--loaded"):
        s.add_argument(o, required=True)
    s.add_argument("--scope-of-run", required=True, choices=("load", "full"))
    s.add_argument("--result", required=True, choices=("pass", "fail", "blocked"))
    s.add_argument("--copy")
    s.add_argument("--copy-from", default="unknown", choices=("project", "user", "plugin", "other", "unknown"))
    s.add_argument("--date")
    s.add_argument("--note")
    s = command("review", cmd_review)
    for o in ("--unit", "--copy", "--note"):
        s.add_argument(o, required=True)
    s.add_argument("--date")
    s = command("wrote", cmd_wrote)
    s.add_argument("--unit", action="append", default=[])
    s.add_argument("--date")
    s.add_argument("--note")
    s = command("stale", cmd_stale)
    s.add_argument("--root")
    s.add_argument("--skills", action="append", default=[])
    s.add_argument("--json", action="store_true")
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
