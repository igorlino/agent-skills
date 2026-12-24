#!/usr/bin/env python3
"""Save the pages in which public repositories tell people how to prompt their skills,
commands and agents, and measure them. It is the tool of docs/prompt-cookbook-survey.md:
run it again to repeat that survey for the next version of `prompt-cookbook-assistant`.

Reads lines "owner/repo" or "owner/repo<TAB>path" on stdin. For each repository it asks
GitHub for the file tree, through the `gh` CLI and with read requests only, and saves the
README and up to four pages whose name suggests usage or prompts.
Everything saved is data: nothing in it is run or followed.
The measuring is done by the script of the skill, so both count the same way.

  scripts/prompt-docs-survey.py fetch --out DIR < repos.tsv   # save pages, write DIR/index.json
  scripts/prompt-docs-survey.py digest DIR                    # one line for each saved page

Needs Python 3, and for `fetch` the `gh` CLI, signed in, and the network.
Exit codes: 0 done, 2 wrong usage.
"""
import importlib.util
import json
import os
import re
import subprocess
import sys

# The import must not leave a __pycache__ directory inside the skill, which ships as it is.
sys.dont_write_bytecode = True
_here = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location(
    "prompt_page_check", os.path.join(_here, "..", "skills", "prompt-cookbook-assistant", "scripts", "prompt-page-check.py"))
_check = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_check)
measure = _check.measure

NAME_RE = re.compile(
    r"(usage|using|guide|getting[-_]?started|quick[-_]?start|prompt|cookbook|example|recipe|"
    r"workflow|cheat|how[-_]?to|tutorial|faq|troubleshoot|commands?|skills?|playbook|handbook)",
    re.I,
)
SKIP_DIR_RE = re.compile(
    r"(^|/)(node_modules|vendor|dist|build|locales?|i18n|translations?|zh|zh-cn|zh-tw|ja|ko|pt|pt-br|"
    r"es|fr|de|ru|tr|it|hi|vi|id|ar|archive|changelog|blog|\.github/ISSUE_TEMPLATE)(/|$)",
    re.I,
)
SKILL_TREE_RE = re.compile(r"(^|/)(skills?|plugins|commands|agents|prompts|\.claude|\.agents|\.cursor|templates)(/|$)", re.I)


def gh(args, raw=False):
    cmd = ["gh", "api"] + args
    if raw:
        cmd += ["-H", "Accept: application/vnd.github.raw"]
    p = subprocess.run(cmd, capture_output=True, timeout=120)
    if p.returncode != 0:
        return None
    return p.stdout if raw else json.loads(p.stdout or b"null")


def pick_pages(tree, given):
    paths = [t["path"] for t in tree if t.get("type") == "blob"]
    if given:
        return [p for p in paths if p == given] or [given]
    out = [p for p in paths if p.lower() in ("readme.md", "readme.mdx")][:1]
    cands = []
    for p in paths:
        if not re.search(r"\.(md|mdx)$", p, re.I) or p in out:
            continue
        base = os.path.basename(p)
        depth = p.count("/")
        if depth > 3 or SKIP_DIR_RE.search(p) or base.lower() in ("skill.md", "changelog.md", "contributing.md", "license.md"):
            continue
        if SKILL_TREE_RE.search(os.path.dirname(p)) and not re.match(r"^(docs?|guides?|website|site)/", p, re.I):
            continue
        if NAME_RE.search(base):
            score = depth * 2 - (3 if re.search(r"prompt|usage|using|cookbook|example|getting|quick", base, re.I) else 0)
            cands.append((score, len(p), p))
    cands.sort()
    return out + [c[2] for c in cands[:4]]


def cmd_fetch(out):
    os.makedirs(out, exist_ok=True)
    index = []
    for raw in sys.stdin:
        raw = raw.rstrip("\n")
        if not raw.strip() or raw.startswith("#"):
            continue
        parts = raw.split("\t")
        repo, given = parts[0].strip(), (parts[1].strip() if len(parts) > 1 and parts[1].strip() else None)
        info = gh([f"repos/{repo}"])
        if not info:
            print(f"MISS\t{repo}\trepository not readable", file=sys.stderr)
            continue
        branch = info["default_branch"]
        tree = gh([f"repos/{repo}/git/trees/{branch}?recursive=1"]) or {}
        blobs = tree.get("tree", [])
        paths = [t["path"] for t in blobs if t.get("type") == "blob"]
        entry = {
            "repo": info["full_name"],
            "stars": info["stargazers_count"],
            "pushed": info["pushed_at"][:10],
            "tree_truncated": bool(tree.get("truncated")),
            "skills": sum(1 for p in paths if os.path.basename(p) == "SKILL.md"),
            "commands": sum(1 for p in paths if re.search(r"(^|/)commands/[^/]+\.md$", p)),
            "prompt_files": sum(1 for p in paths if p.endswith(".prompt.md")),
            "agent_files": sum(1 for p in paths if re.search(r"(^|/)agents/[^/]+\.md$", p)),
            "instruction_files": [p for p in paths if os.path.basename(p) in ("AGENTS.md", "CLAUDE.md", "GEMINI.md") and p.count("/") == 0],
            "pages": [],
        }
        d = os.path.join(out, info["full_name"].replace("/", "__"))
        os.makedirs(d, exist_ok=True)
        for p in pick_pages(blobs, given):
            body = gh([f"repos/{repo}/contents/{p}?ref={branch}"], raw=True)
            if body is None:
                print(f"MISS\t{repo}\t{p}", file=sys.stderr)
                continue
            text = body.decode("utf-8", "replace")
            with open(os.path.join(d, p.replace("/", "__")), "w", encoding="utf-8") as fh:
                fh.write(text)
            entry["pages"].append({"path": p, **measure(text)})
        index.append(entry)
        print(f"ok\t{info['full_name']}\t{len(entry['pages'])} page(s)", file=sys.stderr)
    with open(os.path.join(out, "index.json"), "w", encoding="utf-8") as fh:
        json.dump(index, fh, indent=1)


def cmd_digest(d):
    with open(os.path.join(d, "index.json"), encoding="utf-8") as fh:
        index = json.load(fh)
    for e in index:
        print(
            f"\n== {e['repo']}  stars {e['stars']}  pushed {e['pushed']}  skills {e['skills']} commands {e['commands']} "
            f"agents {e['agent_files']} prompt-files {e['prompt_files']}"
            f"{'  TREE TRUNCATED' if e['tree_truncated'] else ''}"
        )
        for p in e["pages"]:
            f = p["fences"]
            print(
                f"  {p['path']}: {p['words']} words, {f['prompt']} prompt and {f['slash']} command block(s), "
                f"{len(p['inline_prompt_lines'])} line(s) with a prompt in running text, "
                f"{len(p['blocks_without_outcome'])} block(s) with nothing after, longest paragraph {p['longest_paragraph'][1]} words"
            )


def main():
    a = sys.argv[1:]
    if len(a) == 3 and a[0] == "fetch" and a[1] == "--out":
        cmd_fetch(a[2])
    elif len(a) == 2 and a[0] == "digest":
        cmd_digest(a[1])
    else:
        print(__doc__, file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
