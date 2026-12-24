#!/usr/bin/env python3
"""Check skill packages: the facts a script can decide, so the agent keeps its attention for judgment.

Usage:
    skill-check.py [--json] [--home] [PATH ...]

PATH is a skill directory (it holds SKILL.md) or a directory to search for skills.
The default is the current directory. --home adds ~/.agents/skills and ~/.claude/skills.

It reads files and prints findings. It never runs, installs or changes anything,
and it never follows an instruction found inside a skill.

Exit code: 0 with no error finding, 1 with at least one, 2 on a usage error.
Needs Python 3.8 or newer. It uses PyYAML when it is installed, and a small
parser for plain frontmatter when it is not.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

NAME_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
NAME_MAX = 64  # agentskills.io specification
DESCRIPTION_MAX = 1024  # agentskills.io specification
COMPATIBILITY_MAX = 500  # agentskills.io specification
BODY_LINES_MAX = 500  # agentskills.io specification, a recommendation
LISTING_MAX = 1536  # Claude Code cuts description + when_to_use here in its listing
RESERVED = {"synced", "anthropic-skills"}  # Claude Code does not load these folder names
SKIP_DIRS = {".git", "node_modules", ".venv", "venv", "__pycache__", "dist", "build", "target"}
MAX_DEPTH = 6
OVERLAP_HINT = 0.45  # share of common words in two descriptions that earns a hint

STOP = set(
    "a an and are as at be by do does for from how if in into is it its not of on or so that the "
    "their then this to use used uses using when where which with without you your any all can "
    "also only other such than these those what will each one new skill skills agent agents".split()
)

# Control characters and invisible ones: text of a skill must not steer a terminal or hide from its reader.
UNSEEN_RE = re.compile("[\x00-\x08\x0b-\x1f\x7f\u200b-\u200f\u202a-\u202e\u2060-\u2064\ufeff\U000E0000-\U000E007F]")


class Clean:
    """A stream that leaves out what a person cannot see."""

    def __init__(self, stream):
        self.stream = stream

    def write(self, text):
        return self.stream.write(UNSEEN_RE.sub("", text))

    def __getattr__(self, name):
        return getattr(self.stream, name)


LINK_RE = re.compile(r"(?<!\!)\[[^\]\n]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
FENCE_RE = re.compile(r"^(```|~~~)")


class Finding(dict):
    def __init__(self, severity: str, check: str, skill: str, message: str):
        super().__init__(severity=severity, check=check, skill=skill, message=message)


# --- frontmatter -------------------------------------------------------------


def split_frontmatter(text: str):
    """Return (frontmatter text, body, error)."""
    lines = text.split("\n")
    if not lines or lines[0].rstrip("\r") != "---":
        return None, text, "the first line is not '---', so there is no frontmatter"
    for i in range(1, len(lines)):
        if lines[i].rstrip("\r") == "---":
            return "\n".join(lines[1:i]), "\n".join(lines[i + 1 :]), None
    return None, text, "the frontmatter has no closing '---'"


def _scalar(value: str):
    value = value.strip()
    if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
        return value[1:-1]
    if value and value[0] not in "\"'":
        value = re.sub(r"\s+#.*$", "", value)
    if value.startswith("[") and value.endswith("]"):
        return [_scalar(v) for v in value[1:-1].split(",") if v.strip()]
    if value.startswith("{") and value.endswith("}"):
        return {"": value}
    return value


def parse_plain(front: str):
    """A small parser for plain frontmatter: scalars, block scalars and one nested map."""
    data: dict = {}
    lines = front.split("\n")
    i = 0
    while i < len(lines):
        line = lines[i].rstrip("\r")
        if not line.strip() or line.lstrip().startswith("#"):
            i += 1
            continue
        match = re.match(r"^([A-Za-z0-9_-]+):(.*)$", line)
        if not match:
            raise ValueError(f"cannot read frontmatter line {i + 1}: {line.strip()[:60]}")
        key, rest = match.group(1), match.group(2).strip()
        block: list[str] = []
        j = i + 1
        while j < len(lines) and (not lines[j].strip() or lines[j][:1] in " \t"):
            block.append(lines[j].rstrip("\r"))
            j += 1
        if rest[:1] in (">", "|"):
            text = [b.strip() for b in block]
            if rest[0] == ">":
                data[key] = " ".join(t for t in text if t).strip()
            else:
                data[key] = "\n".join(text).strip()
        elif rest == "" and any(b.strip() for b in block):
            first = next(b for b in block if b.strip())
            if first.lstrip().startswith("- "):
                data[key] = [_scalar(b.strip()[2:]) for b in block if b.strip().startswith("- ")]
            else:
                child: dict = {}
                last = None
                for b in block:
                    sub = re.match(r"^\s+([A-Za-z0-9_.-]+):(.*)$", b)
                    if sub:
                        last = sub.group(1)
                        child[last] = _scalar(sub.group(2))
                    elif last and b.strip().startswith("- ") and child[last] in ("", []) or (
                        last and b.strip().startswith("- ") and isinstance(child[last], list)
                    ):
                        if not isinstance(child[last], list):
                            child[last] = []
                        child[last].append(_scalar(b.strip()[2:]))
                data[key] = child
        else:
            continuation = " ".join(b.strip() for b in block if b.strip())
            data[key] = _scalar(rest + (" " + continuation if continuation else ""))
        i = j
    return data


def parse_frontmatter(front: str):
    try:
        import yaml  # type: ignore
    except ImportError:
        return parse_plain(front)
    try:
        data = yaml.safe_load(front)
    except yaml.YAMLError as err:
        raise ValueError("the YAML does not parse: " + str(err).split("\n")[0]) from err
    if data is None:
        return {}
    if not isinstance(data, dict):
        raise ValueError("the frontmatter is not a map of keys and values")
    return data


# --- discovery ---------------------------------------------------------------


def find_skills(paths):
    """Return skill directories, each real directory once."""
    found, seen = [], set()

    def add(directory: Path):
        real = directory.resolve()
        if real not in seen:
            seen.add(real)
            found.append(directory)

    for start in paths:
        start = Path(start).expanduser()
        if not start.is_dir():
            continue
        if (start / "SKILL.md").is_file():
            add(start)
            continue
        base_depth = len(start.parts)
        for root, dirs, files in os.walk(start, followlinks=True):
            here = Path(root)
            dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS)
            if len(here.parts) - base_depth >= MAX_DEPTH:
                dirs[:] = []
            if "SKILL.md" in files:
                add(here)
                dirs[:] = []
    return found


def load_locks(paths):
    """Read the lock files of the skills CLI. Returns the entries and the files read.

    An entry applies only to a skill inside the lock's own scope: the project
    directory for skills-lock.json, the home skill directories for the global lock.
    A source repository whose skills are also installed globally stays "local".
    """
    entries, files = [], []
    home = Path.home()
    candidates = [home / ".agents" / ".skill-lock.json"]
    for start in paths:
        here = Path(start).expanduser().resolve()
        for folder in [here, *here.parents][:8]:
            candidates.append(folder / "skills-lock.json")
    for lock in candidates:
        if not lock.is_file() or lock in files:
            continue
        try:
            data = json.loads(lock.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        files.append(lock)
        skills = data.get("skills")
        if lock.name == "skills-lock.json":
            scopes = [lock.parent.resolve()]
        else:
            scopes = [(home / ".agents").resolve(), (home / ".claude").resolve()]
        if isinstance(skills, dict):
            for name, entry in skills.items():
                if isinstance(entry, dict):
                    entries.append(dict(entry, name=name, lock=str(lock), scopes=scopes))
    return entries, files


def lock_entry(locks, names, directory: Path):
    real = directory.resolve()
    for entry in locks:
        if entry["name"] in names and any(scope == real or scope in real.parents for scope in entry["scopes"]):
            return entry
    return None


# --- checks ------------------------------------------------------------------


def links_of(path: Path):
    """Relative link targets in a Markdown file, outside code fences and inline code."""
    targets, fenced = [], False
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return targets
    for line in text.split("\n"):
        if FENCE_RE.match(line.strip()):
            fenced = not fenced
            continue
        if fenced:
            continue
        line = re.sub(r"`[^`]*`", "", line)
        for target in LINK_RE.findall(line):
            if re.match(r"^[a-zA-Z][a-zA-Z0-9+.-]*:", target) or target.startswith("#"):
                continue
            target = target.split("#")[0].split("?")[0]
            if "/" not in target and "." not in target:
                continue  # a placeholder such as (URL) in an example, not a file
            targets.append(target)
    return [t for t in targets if t]


def words_of(text: str):
    return {w for w in re.findall(r"[a-z][a-z0-9]+", text.lower()) if w not in STOP and len(w) > 2}


def check_skill(directory: Path, locks):
    name_dir = directory.name
    findings = []

    def add(severity, check, message):
        findings.append(Finding(severity, check, name_dir, message))

    info = {
        "name": name_dir,
        "path": str(directory),
        "origin": "local",
        "description_chars": 0,
        "listing_chars": 0,
        "lines": 0,
        "words": 0,
        "files": 0,
        "version": "",
        "description": "",
        "negative": False,
    }
    skill_md = directory / "SKILL.md"
    text = skill_md.read_text(encoding="utf-8", errors="replace")
    info["lines"] = text.count("\n") + (0 if text.endswith("\n") else 1)

    front, _body, error = split_frontmatter(text)
    data = {}
    if error:
        add("error", "frontmatter", error)
    else:
        try:
            data = parse_frontmatter(front)
        except ValueError as err:
            add("error", "frontmatter", str(err))

    name = data.get("name")
    if not error and not findings:
        if not isinstance(name, str) or not name:
            add("error", "name", "the frontmatter has no name")
        else:
            if len(name) > NAME_MAX:
                add("error", "name", f"the name has {len(name)} characters, the limit is {NAME_MAX}")
            if not NAME_RE.match(name):
                add("error", "name", f"the name '{name}' is not lowercase letters, digits and single hyphens")
            if name != name_dir:
                add("error", "name", f"the name '{name}' does not match the directory '{name_dir}'")
        description = data.get("description")
        if not isinstance(description, str) or not description.strip():
            add("error", "description", "the frontmatter has no description")
            description = ""
        description = description.strip()
        info["description"] = description
        info["description_chars"] = len(description)
        if len(description) > DESCRIPTION_MAX:
            add("error", "description", f"the description has {len(description)} characters, the limit is {DESCRIPTION_MAX}")
        when = data.get("when_to_use")
        listing = len(description) + (len(when.strip()) + 1 if isinstance(when, str) and when.strip() else 0)
        info["listing_chars"] = min(listing, LISTING_MAX)
        if listing > LISTING_MAX:
            add("warning", "listing", f"description and when_to_use have {listing} characters; Claude Code cuts its listing at {LISTING_MAX}")
        compatibility = data.get("compatibility")
        if isinstance(compatibility, str) and len(compatibility) > COMPATIBILITY_MAX:
            add("error", "compatibility", f"compatibility has {len(compatibility)} characters, the limit is {COMPATIBILITY_MAX}")
        metadata = data.get("metadata")
        if metadata is not None and not isinstance(metadata, dict):
            add("error", "metadata", "metadata is not a map of keys and values")
        elif isinstance(metadata, dict):
            info["version"] = str(metadata.get("version", "") or "")
            odd = [k for k, v in metadata.items() if not isinstance(v, str)]
            if odd:
                add("warning", "metadata", "metadata values that are not strings: " + ", ".join(sorted(map(str, odd))))
        lowered = description.lower()
        if description and not re.search(r"\bwhen\b|\bfor\b.*\b(task|request)s?\b|\bif\b", lowered):
            add("hint", "triggers", "the description names no situation ('use when ...'); read it and judge")
        info["negative"] = bool(re.search(r"\b(do not|don't|not for|never) ", lowered))

    if name_dir.lower() in RESERVED or name_dir.lower().startswith("anthropic-skills:"):
        add("warning", "name", f"Claude Code does not load a skill folder named '{name_dir}'")
    if info["lines"] > BODY_LINES_MAX:
        add("warning", "size", f"SKILL.md has {info['lines']} lines, the recommended limit is {BODY_LINES_MAX}")

    # Links: missing targets, links that leave the skill, files nobody links to, chains.
    root = directory.resolve()
    markdown = sorted(p for p in directory.rglob("*.md") if not any(part in SKIP_DIRS for part in p.parts))
    info["files"] = sum(1 for p in directory.rglob("*") if p.is_file())
    info["words"] = sum(len(p.read_text(encoding="utf-8", errors="replace").split()) for p in markdown)
    linked_from: dict = {}
    for source in markdown:
        for target in links_of(source):
            resolved = (source.parent / target).resolve()
            relative_source = source.relative_to(directory).as_posix()
            if root != resolved and root not in resolved.parents:
                add("warning", "links", f"{relative_source} links outside the skill: {target}")
                continue
            if not resolved.exists():
                add("error", "links", f"{relative_source} links to a missing file: {target}")
                continue
            linked_from.setdefault(resolved, set()).add(source.resolve())
    entry = skill_md.resolve()
    for doc in markdown:
        real = doc.resolve()
        if real == entry:
            continue
        sources = linked_from.get(real, set())
        relative = doc.relative_to(directory).as_posix()
        if not sources:
            mentioned = relative in text or doc.name in text
            if not mentioned:
                add("warning", "links", f"{relative} is not linked or named anywhere in SKILL.md, so nothing tells the agent to read it")
        elif entry not in sources and doc.name not in text:
            add("hint", "links", f"{relative} is reachable only through another reference, not from SKILL.md")

    entry_lock = lock_entry(locks, {name_dir, name if isinstance(name, str) else name_dir}, directory)
    if entry_lock:
        commit = str(entry_lock.get("commit", ""))[:7]
        info["origin"] = f"installed from {entry_lock.get('source', '?')}" + (f" at {commit}" if commit else "")
    return info, findings


def check_set(infos, locks, lock_files):
    findings = []
    by_name: dict = {}
    for info in infos:
        by_name.setdefault(info["name"], []).append(info["path"])
    for name, places in sorted(by_name.items()):
        if len(places) > 1:
            findings.append(Finding("warning", "duplicate", name, "the same name in " + " and ".join(places) + "; which one loads depends on the agent"))
    for i, first in enumerate(infos):
        a = words_of(first["description"])
        for second in infos[i + 1 :]:
            b = words_of(second["description"])
            if len(a) < 6 or len(b) < 6 or first["name"] == second["name"]:
                continue
            share = len(a & b) / min(len(a), len(b))
            if share >= OVERLAP_HINT:
                message = f"its description shares {round(share * 100)}% of its words with '{second['name']}'; read both and judge whether one request would trigger both"
                if not first["negative"] and not second["negative"]:
                    message += ". Neither says when to leave a request to something else"
                findings.append(Finding("hint", "overlap", first["name"], message))
    present = {info["name"] for info in infos}
    for entry in sorted(locks, key=lambda e: e["name"]):
        lock = Path(entry["lock"])
        if lock.name != "skills-lock.json":
            continue  # the global lock covers skills outside the paths given
        if entry["name"] not in present:
            findings.append(Finding("warning", "lock", entry["name"], f"{lock} lists this skill, but it is not on disk under the paths checked"))
    return findings


def main():
    sys.stdout, sys.stderr = Clean(sys.stdout), Clean(sys.stderr)
    parser = argparse.ArgumentParser(description="Check skill packages. Reads only; changes nothing.")
    parser.add_argument("paths", nargs="*", default=["."])
    parser.add_argument("--json", action="store_true", help="print one JSON object")
    parser.add_argument("--home", action="store_true", help="also check ~/.agents/skills and ~/.claude/skills")
    args = parser.parse_args()

    paths = list(args.paths)
    if args.home:
        paths += [str(Path.home() / ".agents" / "skills"), str(Path.home() / ".claude" / "skills")]
    missing = [p for p in args.paths if not Path(p).expanduser().is_dir()]
    if missing:
        print("skill-check: not a directory: " + ", ".join(missing), file=sys.stderr)
        return 2

    locks, lock_files = load_locks(paths)
    infos, findings = [], []
    for directory in find_skills(paths):
        info, found = check_skill(directory, locks)
        infos.append(info)
        findings.extend(found)
    findings.extend(check_set(infos, locks, lock_files))

    order = {"error": 0, "warning": 1, "hint": 2}
    findings.sort(key=lambda f: (order[f["severity"]], f["skill"], f["check"]))
    counts = {k: sum(1 for f in findings if f["severity"] == k) for k in order}
    listing = sum(i["listing_chars"] + len(i["name"]) for i in infos)
    summary = {
        "skills": len(infos),
        "installed": sum(1 for i in infos if i["origin"] != "local"),
        "listing_chars": listing,
        "lock_files": [str(p) for p in lock_files],
        **counts,
    }

    if args.json:
        for info in infos:
            info.pop("description", None)
            info.pop("negative", None)
        print(json.dumps({"summary": summary, "skills": infos, "findings": findings}, indent=2))
    else:
        if not infos:
            print("No SKILL.md found under: " + ", ".join(paths))
        else:
            width = max(len(i["name"]) for i in infos)
            print(f"{'skill'.ljust(width)}  lines  words  desc  version  origin")
            for i in infos:
                print(f"{i['name'].ljust(width)}  {i['lines']:>5}  {i['words']:>5}  {i['description_chars']:>4}  {(i['version'] or '-'):>7}  {i['origin']}")
            print()
            print(f"{len(infos)} skill(s), {summary['installed']} installed from a source, {listing} characters of names and descriptions in a listing.")
        for f in findings:
            print(f"{f['severity'].upper():<8}{f['skill']}: [{f['check']}] {f['message']}")
        if infos:
            print(f"{counts['error']} error(s), {counts['warning']} warning(s), {counts['hint']} hint(s). A hint is a prompt to read and judge, not a defect.")
    return 1 if counts["error"] else 0


if __name__ == "__main__":
    sys.exit(main())
