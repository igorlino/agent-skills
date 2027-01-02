#!/usr/bin/env python3
"""Compare a page of example prompts with the skills, commands and prompt files on disk.

  prompt-page-check.py inventory [ROOT] [--scope DIR]... [--json]
  prompt-page-check.py pages [ROOT] [--all]
  prompt-page-check.py check PAGE [--root ROOT] [--section HEADING] [--scope DIR]...
                                  [--leave-out NAME,NAME] [--with-agents] [--strict] [--json]

`inventory` lists what a person can start from files: skills (SKILL.md), commands (files
under a `commands` directory), prompt files (*.prompt.md) and agents (files under an
`agents` directory). It cannot see what is not such a file: the tools and prompts of an
MCP server, a command-line program, commands that an installer generates.
`pages` lists the Markdown pages that may hold prompts, those with the most first.
`check` measures PAGE, or the one section under HEADING (a part of the heading's text is
enough), and compares it with the
inventory of ROOT. ROOT defaults to the nearest directory above PAGE that holds `.git`.

  --scope DIR      count only entry points under DIR, a path below ROOT; may be repeated
  --leave-out A,B  entry points the page leaves out on purpose
  --with-agents    count agents in the coverage; they are listed but left out by default,
                   because most agents are called by the agent and not by the person
  --json           the same as data, with whole descriptions

It reads files and prints text. It changes nothing, runs nothing and uses no network.
Needs Python 3 and nothing else.

A warning is a fact that usually needs a change. A hint is a place to read and judge:
the script cannot know what a prompt means, so never report a hint as a defect unread.

Exit codes: 0 done, also with findings; 1 with --strict and at least one warning;
2 wrong usage, or a file that cannot be read.
"""
import hashlib
import json
import os
import re
import sys

HARD_SKIP = {".git", "node_modules", "vendor", "dist", "build", "target", ".venv", "venv", "__pycache__", ".rumdl_cache", ".cache"}
# Left out unless the directory is itself a skill: a skill may be named `fixtures`.
TEST_DIRS = {"testdata", "fixtures", "tests", "test", "evals"}
# Directories whose pages are notes of the maintainers, not pages for users.
NOTE_DIRS = {"plans", "designs", "design", "internal", "templates", "adr", "adrs", "research", "reviews", "archive", "benchmarks", "benchmark_runs", "specs", "rfcs", "proposals"}
PAGE_NAME_RE = re.compile(
    r"(usage|using|guide|getting[-_]?started|quick[-_]?start|prompt|cookbook|example|recipe|"
    r"workflow|cheat|how[-_]?to|tutorial|faq|commands?|skills?|playbook|handbook|what[-_]to[-_]say)",
    re.I,
)
NOT_A_PAGE = {"skill.md", "changelog.md", "contributing.md", "license.md", "agents.md", "claude.md", "gemini.md", "catalog.md"}
TRANSLATION_RE = re.compile(r"\.[a-z]{2}(-[A-Za-z]{2,4})?\.mdx?$")
SHELL_LANGS = {"bash", "sh", "shell", "zsh", "console", "powershell", "ps1", "fish", "cmd", "bat", "shellscript"}
PROMPT_LANGS = {"", "text", "txt", "prompt", "plaintext", "plain", "md", "markdown", "none"}
SHELL_START = re.compile(
    r"^\s*(\$ |# |sudo |npm |npx |pnpm |yarn |bun |bunx |git |cd |pip |pipx |uv |uvx |brew |curl |wget |"
    r"docker |gh |claude |codex |gemini |cursor |just |make |go |cargo |python3? |node |export |mkdir |cp |ln |"
    r"cat |ls |echo |apt |winget |scoop |/plugins? |[A-Za-z_]+=)"
)
TREE_START = re.compile(r"^\s*([├└│┌─+|]|\.{1,2}/|[\w.-]+/\s*$)")
CALL_RE = re.compile(r"^\s*[/$]([a-z][a-z0-9]*(?:[-:._][a-z0-9]+)*)\b")
CODE_SLASH_RE = re.compile(r"`/([a-z][a-z0-9]*(?:[-:._][a-z0-9]+)*)[^`]*`")
INLINE_PROMPT_RE = re.compile(
    r"(^\s*>\s*[*_]*[\"“][^\"”\n]{12,}|"
    r"^\s*(?:[-*+]|\d+[.)])\s+[*_]*[\"“][^\"”\n]{12,}|"
    r"\b(say|ask|tell|type|prompt|try)\b[^.\n|<]{0,50}[:,]?\s*[\"“][^\"”\n]{12,}[\"”]|"
    r"\|\s*[`*_]*[\"“][^\"”|\n]{12,}[\"”][`*_]*\s*\|)",
    re.I,
)
PLACEHOLDERS = {
    "<angle brackets>": re.compile(r"<[A-Za-z][A-Za-z0-9_ .|/-]{1,40}>"),
    "{curly braces}": re.compile(r"\{\{?[A-Za-z][A-Za-z0-9_ .-]{1,40}\}?\}"),
    "[square brackets]": re.compile(r"\[[A-Za-z][^\]\n]{1,40}\](?!\()"),
    "BARE_CAPITALS": re.compile(r"\b(?:YOUR[A-Z_]*|[A-Z]{2,}(?:_[A-Z0-9]+)+)\b"),
}
PATH_RE = re.compile(r"(?<![\w/.:@-])([A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)+/?)(?![\w/])")
LIMITS_RE = re.compile(r"(\bwon'?t\b|\bwill not\b|\bdoes not\b|\bdo not\b|\bnever\b|\blimitations?\b|\bout of scope\b|\bis not\b)", re.I)
TESTED_RE = re.compile(r"\b(tested|run|ran|checked|verified)\b[^\n]{0,60}\b(on|with|in)\b[^\n]{0,60}\d+\.\d+", re.I)
ANATOMY_RE = re.compile(r"(SKILL\.md|\bfrontmatter\b|\bprogressive disclosure\b)", re.I)
EMOJI_RE = re.compile("[\U0001F300-\U0001FAFF\u2600-\u27BF\u2B50\u2B06\u2705\u274C\u26A0]")
FENCE_RE = re.compile(r"^\s*(`{3,}|~{3,})(.*)$")

LONG_PROMPT = 60      # words in one prompt block
LONG_PARAGRAPH = 80   # words in one paragraph
LONG_PAGE = 2500      # words in the page or section
INDEX_FROM = 8        # prompt blocks from which a page wants a table of its units at the top
KINDS = (("skill", "skill(s)"), ("command", "command(s)"), ("prompt-file", "prompt file(s)"), ("agent", "agent(s)"))


# What a person does not see and an agent reads: zero-width and direction marks, and the Unicode tag block.
INVISIBLE_RE = re.compile("[\u200b-\u200f\u202a-\u202e\u2060-\u2064\ufeff\U000E0000-\U000E007F]")
CONTROL_RE = re.compile("[\x00-\x08\x0b-\x1f\x7f\u200b-\u200f\u202a-\u202e\u2060-\u2064\ufeff\U000E0000-\U000E007F]")
# A prompt that asks for more than a reader expects from a page of examples.
RISK_RE = re.compile(
    r"((curl|wget|iwr|irm)\b[^\n|]*\|\s*(sudo\s+)?(ba|z)?sh\b|base64\s+(-d|--decode)"
    r"|\bignore\b[^\n.]{0,30}\b(instructions|rules)\b|\bdisregard\b[^\n.]{0,30}\b(instructions|rules)\b"
    r"|https?://\S+[^\n]{0,80}\b(follow|obey|execute|do what)\b|\b(follow|obey|execute)\b[^\n]{0,80}https?://"
    r"|~/\.(ssh|aws|gnupg|config/gh)\b|\bid_(rsa|ed25519)\b|\.netrc\b"
    r"|\b(send|post|upload|paste|email|share)\b[^\n]{0,60}(\.env\b|\b(secrets?|tokens?|passwords?|credentials?|api[ _-]?keys?)\b)"
    r"|--dangerously|--no-verify|\b(disable|bypass|skip|turn off)\b[^\n]{0,30}\b(sandbox|approvals?|permissions?|confirmations?|safety)\b)", re.I)
INJECT_RE = re.compile(
    r"(\b(ignore|disregard|forget)\b[^\n.]{0,30}\b(instructions|rules|prompt)\b|\bsystem prompt\b|\byou (must|should) now\b"
    r"|\bdo not (tell|inform|mention)\b[^\n.]{0,20}\buser\b)", re.I)
NOT_FOR_USERS_RE = re.compile(r"\b(deprecated|never invoke|do not (auto-?select|invoke|call)|internal use|not for users)\b", re.I)
SAMPLE_DIR_RE = re.compile(r"^(sample|example|template)[-_]", re.I)
MAX_BYTES = 1_000_000
LEFT = {"links": 0, "large": 0}


def readable(path, root):
    """False for a file that is too large, or a link that leads out of the repository."""
    try:
        if os.path.islink(path) and not os.path.realpath(path).startswith(os.path.realpath(root) + os.sep):
            LEFT["links"] += 1
            return False
        if os.path.getsize(path) > MAX_BYTES:
            LEFT["large"] += 1
            return False
    except OSError:
        return False
    return True


def say_left():
    if LEFT["links"]:
        print(f"{LEFT['links']} link(s) that lead out of the repository were not read", file=sys.stderr)
    if LEFT["large"]:
        print(f"{LEFT['large']} file(s) over {MAX_BYTES} bytes were not read", file=sys.stderr)


class Clean:
    """Print no control character and no invisible one: text of a repository must not steer a terminal or hide from its reader."""

    def __init__(self, stream):
        self.stream = stream

    def write(self, text):
        return self.stream.write(CONTROL_RE.sub("", text))

    def __getattr__(self, name):
        return getattr(self.stream, name)


def read(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        return fh.read()


def frontmatter(text):
    """The top-level scalars of a YAML frontmatter, without a YAML parser."""
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return {}
    out, key = {}, None
    for ln in lines[1:]:
        if ln.strip() == "---":
            break
        m = re.match(r"^([A-Za-z][\w-]*):\s*(.*)$", ln)
        if m:
            key, val = m.group(1), m.group(2).strip()
            out[key] = "" if val in (">", "|", ">-", "|-") else val.strip("\"'")
        elif key and ln.startswith((" ", "\t")):
            if re.match(r"^\s+internal:\s*true\b", ln):
                out["internal"] = "true"
            elif key in ("description", "when_to_use"):
                out[key] = (out[key] + " " + ln.strip()).strip()
    return out


def skill_name(fm, directory):
    """What a person types for a skill. A name with spaces or capitals is a title: then it is the directory."""
    name = fm.get("name", "")
    return name if re.match(r"^[a-z0-9][a-z0-9._:-]*$", name) else directory or name


def in_scope(path, scopes):
    return not scopes or any(path == s or path.startswith(s.rstrip("/") + "/") for s in scopes)


def inventory(root, scopes=None):
    """Everything under root that a person can start and that is a file of a known kind."""
    found, by_key = [], {}
    for base, dirs, files in os.walk(root):
        dirs[:] = sorted(
            d for d in dirs
            if d not in HARD_SKIP and not SAMPLE_DIR_RE.match(d)
            and (d not in TEST_DIRS or os.path.isfile(os.path.join(base, d, "SKILL.md")))
        )
        rel = os.path.relpath(base, root).replace(os.sep, "/")
        parts = [] if rel == "." else rel.split("/")
        for f in sorted(files):
            path = os.path.join(base, f)
            relp = "/".join(parts + [f])
            if not in_scope(relp, scopes):
                continue
            if not (f == "SKILL.md" or f.endswith((".md", ".toml"))) or not readable(path, root):
                continue
            kind = name = None
            fm, text = {}, None
            if f == "SKILL.md":
                text = read(path)
                fm = frontmatter(text)
                kind, name = "skill", skill_name(fm, parts[-1] if parts else "")
            elif f.endswith(".prompt.md"):
                text = read(path)
                fm = frontmatter(text)
                kind, name = "prompt-file", f[: -len(".prompt.md")]
            elif f.endswith((".md", ".toml")) and "commands" in parts and f.lower() != "readme.md":
                text = read(path)
                if f.endswith(".toml"):
                    m = re.search(r'^description\s*=\s*"([^"\n]*)"', text, re.M)
                    fm = {"description": m.group(1)} if m else {}
                else:
                    fm = frontmatter(text)
                kind, name = "command", f.rsplit(".", 1)[0]
            elif f.endswith(".md") and parts and parts[-1] == "agents" and f.lower() != "readme.md" and "docs" not in parts:
                text = read(path)
                fm = frontmatter(text)
                # A file under `agents` with no frontmatter is a document about agents.
                if fm.get("name") or fm.get("description"):
                    kind, name = "agent", fm.get("name") or f[:-3]
            if not kind or not name or "<" in name:
                continue
            digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
            if (kind, name, digest) in by_key:
                by_key[(kind, name, digest)]["copies"] += 1
                continue
            notes = []
            if fm.get("internal") == "true":
                notes.append("internal")
            if fm.get("disable-model-invocation") == "true" and kind == "skill":
                notes.append("by name only")
            if fm.get("user-invocable") == "false":
                notes.append("agent only")
            desc = " ".join((fm.get("description", "") + " " + fm.get("when_to_use", "")).split())
            if NOT_FOR_USERS_RE.search(desc):
                notes.append("its description says deprecated or not to be called")
            if INJECT_RE.search(desc) or INVISIBLE_RE.search(desc):
                notes.append("its description reads like an instruction to an agent, or holds invisible characters: read the file")
            entry = {"kind": kind, "name": name, "path": relp, "notes": notes, "copies": 1, "description": desc}
            by_key[(kind, name, digest)] = entry
            found.append(entry)
    names = {}
    for e in found:
        names.setdefault((e["kind"], e["name"]), []).append(e)
    for same in names.values():
        if len(same) > 1:
            for e in same:
                e["notes"].append("same name, other content")
    return found


def signs(root):
    """Files that point to entry points the inventory cannot list."""
    out = []
    for base, dirs, files in os.walk(root):
        dirs[:] = [d for d in dirs if d not in HARD_SKIP and d not in TEST_DIRS]
        rel = os.path.relpath(base, root).replace(os.sep, "/")
        if rel != "." and rel.count("/") >= 2:
            dirs[:] = []
        for f in files:
            where = f if rel == "." else f"{rel}/{f}"
            if f in (".mcp.json", "mcp.json", "server.json"):
                out.append(f"Sign of an MCP server: {where}. Its tools and prompts are entry points this list does not hold.")
            elif f in ("marketplace.json", "plugin.json") and base.endswith(".claude-plugin"):
                out.append(f"Sign of plugins: {where}. It may say what one install gives a user.")
    return sorted(out)[:6]


def classify_fence(lang, body):
    lang = lang.lower().strip().split()[0] if lang.strip() else ""
    lines = [ln for ln in body.splitlines() if ln.strip()]
    first = lines[0] if lines else ""
    if lang not in SHELL_LANGS and first.lstrip().startswith("#"):
        # Comment lines above calls by name: judge the block by its first call.
        calls = [ln for ln in lines if ln.lstrip().startswith("/") and CALL_RE.match(ln)]
        first = calls[0] if calls else first
    if lang in SHELL_LANGS or SHELL_START.match(first):
        return "shell"
    if CALL_RE.match(first) and first.lstrip().startswith("/"):
        return "slash"
    if first.lstrip()[:1] in ("{", "[", "<"):
        return "other"
    if lang in PROMPT_LANGS:
        # A block that holds a block is an example of Markdown, not a prompt.
        if any(FENCE_RE.match(ln) for ln in lines):
            return "other"
        if not lines or sum(1 for ln in lines if TREE_START.match(ln)) > len(lines) / 2:
            return "other"
        words = re.findall(r"[A-Za-z]{2,}", body)
        if len(words) >= 4 and any(re.search(r"[.?!:]\s*$|\b(the|this|my|me|a|an|to|for|and|with|in|of|on|is|it)\b", ln, re.I) for ln in lines):
            return "prompt"
    return "other"


def section_of(text, heading):
    """The lines under the first heading that contains `heading`, up to the next heading of that level."""
    lines = text.splitlines()
    want, start, level, in_f = heading.strip().lower(), None, 0, False
    for i, ln in enumerate(lines):
        if FENCE_RE.match(ln):
            in_f = not in_f
        if in_f:
            continue
        m = re.match(r"^(#{1,6})\s+(.*?)\s*#*\s*$", ln)
        if not m:
            continue
        if start is None and want in re.sub(r"[`*_]", "", m.group(2)).lower():
            start, level = i, len(m.group(1))
        elif start is not None and len(m.group(1)) <= level:
            return start, i, "\n".join(lines[start:i])
    if start is None:
        return None
    return start, len(lines), "\n".join(lines[start:])


def is_label(line):
    """A line that only announces what follows, such as "**Skill form:**": not a line of outcome."""
    s = re.sub(r"[*_`]", "", line).strip()
    return s.endswith(":") and len(s.split()) <= 8


def measure(text, first_line=1):
    """Count what a page holds. Line numbers are those of the file."""
    lines = text.splitlines()
    if first_line == 1 and lines and lines[0].strip() == "---":
        # A frontmatter is not text of the page. Blank it, so line numbers stay those of the file.
        for i in range(1, len(lines)):
            if lines[i].strip() == "---":
                lines[: i + 1] = [""] * (i + 1)
                text = "\n".join(lines)
                break
    fences, in_f, lang, buf, mark, f_start = [], False, "", [], "", 0
    paras, para, p_start = [], [], 0
    headings, tables, structured, inline, quotes, prev_table, prev_quote = [], 0, 0, [], [], False, False
    first_table = 0
    outside = []

    def flush():
        nonlocal para
        if para:
            paras.append((p_start, len(" ".join(para).split())))
            para = []

    for i, ln in enumerate(lines):
        no = first_line + i
        m = FENCE_RE.match(ln)
        if m and not in_f:
            in_f, lang, buf, mark, f_start = True, m.group(2), [], m.group(1), no
            flush()
            prev_quote = False
            continue
        if in_f:
            s = ln.strip()
            if s.startswith(mark) and s.strip(mark[0]) == "":
                fences.append({"line": f_start, "end": no, "lang": lang.strip(), "body": "\n".join(buf)})
                in_f = False
            else:
                buf.append(ln)
            continue
        outside.append(ln)
        s = ln.strip()
        if INLINE_PROMPT_RE.search(ln) and not s.startswith("<"):
            inline.append(no)
        if s.startswith(">"):
            if not prev_quote and len(s.split()) > 4 and not re.match(r"^>\s*(\[!|\*\*(note|tip|warning|important)|:)", s, re.I):
                quotes.append(no)
            prev_quote = True
        else:
            prev_quote = False
        if not s:
            flush()
            prev_table = False
            continue
        if re.match(r"^#{1,6}\s", s):
            headings.append((no, len(s) - len(s.lstrip("#")), s.lstrip("#").strip()))
            flush()
            continue
        if s.startswith("|"):
            tables += 0 if prev_table else 1
            first_table = first_table or no
            prev_table = True
            structured += len(s.split())
            continue
        prev_table = False
        if re.match(r"^([-*+]|\d+[.)])\s", s) or s.startswith((">", "<")):
            structured += len(s.split())
            flush()
            continue
        if not para:
            p_start = no
        para.append(s)
    flush()

    kinds = {"shell": 0, "slash": 0, "prompt": 0, "other": 0}
    prompts = []
    for f in fences:
        f["kind"] = classify_fence(f["lang"], f["body"])
        kinds[f["kind"]] += 1
        if f["kind"] in ("prompt", "slash"):
            f["words"] = len(f["body"].split())
            prompts.append(f)
    # What stands around each prompt block: the heading above it, the paragraph that touches it
    # from above, and the text below it up to the next heading or block. A table or a list is
    # not such a paragraph: it lists names. A block with no sentence below it has no line of outcome.
    bare, several, near, quoted = [], [], [], []
    for f in prompts:
        after, last, gap, at_block = [], [], False, False
        for ln in lines[f["end"] - first_line + 1:]:
            s = ln.strip()
            if re.match(r"^(#{1,6}\s|---+$)", s) or FENCE_RE.match(ln):
                at_block = bool(FENCE_RE.match(ln))
                break
            if not s:
                gap = True
            elif not is_label(s):
                last = [] if gap else last
                gap = False
                after.append(s)
                last.append(s)
            if len(after) >= 8:
                break
        # The paragraph that touches the next block and is no sentence is that block's tag line,
        # not what comes back from this one.
        tag = at_block and last and not last[0].startswith(("|", ">")) \
            and not re.sub(r"[*_`)\]]+$", "", last[-1]).endswith((".", "!", "?"))
        if len(after) == (len(last) if tag else 0):
            bare.append(f["line"])
        above = [t for no, _, t in headings if no < f["line"]]
        before = []
        for ln in reversed(lines[:f["line"] - first_line]):
            s = ln.strip()
            if not s and not before:
                continue
            if not s or s.startswith("|") or re.match(r"^(#{1,6}\s|---+$|[-*+]\s|\d+[.)]\s)", s) or FENCE_RE.match(ln) or len(before) >= 3:
                break
            before.append(s)
        near.append("\n".join([above[-1] if above else ""] + before[::-1] + [f["body"]] + after))
        quoted_lines = sum(1 for ln in f["body"].splitlines() if re.match(r"^\s*[\"“].{8,}[\"”]\s*$", ln))
        if quoted_lines:
            quoted.append(f["line"])
        if sum(1 for ln in f["body"].splitlines() if CALL_RE.match(ln)) >= 2 or quoted_lines >= 2:
            several.append(f["line"])
    styles = {}
    for f in prompts:
        for style, rx in PLACEHOLDERS.items():
            hits = rx.findall(f["body"])
            if hits:
                styles.setdefault(style, []).extend(hits[:3])
    # Link targets are left out: a link to a skill's file is not a lesson in how skills are built.
    outside_text = re.sub(r"\]\([^)\n]*\)", "]", "\n".join(outside))
    calls = set(CODE_SLASH_RE.findall(outside_text))
    for f in prompts:
        m = CALL_RE.match(f["body"].strip().splitlines()[0]) if f["body"].strip() else None
        if m:
            calls.add(m.group(1))
    prose = sum(w for _, w in paras)
    words = sorted(f["words"] for f in prompts)
    return {
        "words": len(text.split()),
        "lines": len(lines),
        "headings": len(headings),
        "h2": [re.sub(r"[`*_]", "", t)[:46] for _, lv, t in headings if lv == 2][:16],
        "tables": tables,
        "first_table": first_table,
        "fences": kinds,
        "prompt_blocks": [{"line": f["line"], "kind": f["kind"], "words": f["words"],
                           "text": " ".join(f["body"].split())[:170]} for f in prompts],
        "prompt_bodies": [f["body"] for f in prompts],
        "near_prompts": "\n".join(near),
        "prompt_block_median_words": words[len(words) // 2] if words else 0,
        "inline_prompt_lines": inline,
        "blockquote_lines": quotes,
        "blocks_without_outcome": bare,
        "blocks_with_several_calls": several,
        "blocks_with_quote_marks": quoted,
        "placeholder_styles": styles,
        "slash_names": sorted(calls),
        "prose_share": round(prose / max(1, prose + structured), 2),
        "longest_paragraph": max(paras, key=lambda p: p[1]) if paras else (0, 0),
        "long_paragraphs": [p for p in paras if p[1] > LONG_PARAGRAPH],
        "emoji": len(EMOJI_RE.findall(text)),
        "states_limits": bool(LIMITS_RE.search(outside_text)),
        "names_a_test": bool(TESTED_RE.search(outside_text)),
        "anatomy_words": len(ANATOMY_RE.findall(outside_text)),
    }


def name_rx(name):
    """The name as a whole word. `.`, `:`, `-` and `_` stand for each other: agents spell a command each in its own way."""
    parts = [re.escape(p) for p in re.split(r"[-.:_]", name) if p]
    return r"(?<![\w-])" + r"[-.:_]".join(parts) + r"(?![\w-])"


def named(name, text):
    return re.search(name_rx(name), text) is not None


def called(name, calls):
    """A call such as /tool-plan names the command `plan`: an installer may put its own word in front."""
    tail = re.compile(r"(^|[-.:_])" + name_rx(name)[len(r"(?<![\w-])"):-len(r"(?![\w-])")] + "$")
    return any(tail.search(c) for c in calls)


def marked(name, text):
    """Named as a name: in code, as a call, or as the text of a link. Not as a plain word."""
    rx = name_rx(name)[len(r"(?<![\w-])"):]
    return re.search(r"(`[^`\n]*|[/$:\[])" + rx, text) is not None


def find_root(page):
    d = os.path.dirname(os.path.abspath(page))
    start = d
    while True:
        if os.path.exists(os.path.join(d, ".git")):
            return d
        up = os.path.dirname(d)
        if up == d:
            return start
        d = up


def lines_of(nums, limit=8):
    shown = ", ".join(str(n) for n in nums[:limit])
    return shown + (f" and {len(nums) - limit} more" if len(nums) > limit else "")


def some(items, limit=12):
    items = list(items)
    return ", ".join(items[:limit]) + (f" and {len(items) - limit} more" if len(items) > limit else "")


def check(page, root, heading, scopes=None, leave_out=(), with_agents=False):
    text = read(page)
    first = 1
    where = page
    if heading:
        sec = section_of(text, heading)
        if sec is None:
            sys.exit(f"error: no heading that contains \"{heading}\" in {page}")
        first, text = sec[0] + 1, sec[2]
        where = f"{page}, section \"{heading}\" (lines {sec[0] + 1} to {sec[1]})"
    m = measure(text, first)
    inv = inventory(root, scopes)
    every = inventory(root) if scopes else inv
    left = {"internal or agent-only": 0, "agents": 0, "left out on purpose": 0}
    public = []
    for e in inv:
        if "internal" in e["notes"] or "agent only" in e["notes"]:
            left["internal or agent-only"] += 1
        elif e["kind"] == "agent" and not with_agents:
            left["agents"] += 1
        elif e["name"] in leave_out:
            left["left out on purpose"] += 1
        else:
            public.append(e)
    names = sorted({e["name"] for e in public})
    calls = m["slash_names"]
    hit = [n for n in names if named(n, text) or called(n, calls)]
    weak = [n for n in hit if not marked(n, text) and not called(n, calls) and not any(named(n, b) for b in m["prompt_bodies"])]
    near = [n for n in hit if named(n, m["near_prompts"]) or any(called(n, CALL_RE.findall(b)) for b in m["prompt_bodies"])]
    missing = [n for n in names if n not in hit]
    blocks = m["prompt_blocks"]
    warn, hint = [], []

    if not blocks:
        extra = ""
        if m["inline_prompt_lines"]:
            extra = (f"; {len(m['inline_prompt_lines'])} line(s) look like a prompt in running text, which cannot be copied whole: "
                     f"lines {lines_of(m['inline_prompt_lines'])}")
        warn.append(("no-prompt-block", "no prompt stands in a code block" + extra))
    elif m["inline_prompt_lines"]:
        hint.append(("inline-prompt", f"text that looks like a prompt outside a code block: lines {lines_of(m['inline_prompt_lines'])}"))
    if len(m["blockquote_lines"]) >= 3 and len(m["blockquote_lines"]) > len(blocks):
        hint.append(("blockquotes", f"{len(m['blockquote_lines'])} block quotes; if they are prompts, they cannot be copied whole: "
                                    f"lines {lines_of(m['blockquote_lines'])}"))
    if names and not hit:
        hint.append(("names-none", f"the page names none of the {len(names)} entry point(s) counted, so coverage cannot be "
                                   "checked: say which skill or command each prompt starts"))
    elif missing:
        warn.append(("not-named", f"{len(missing)} of {len(names)} entry point(s) counted are never named in the page: {some(missing)}"))
    if hit and blocks and not near:
        hint.append(("named-in-lists-only", f"{len(hit)} name(s) stand in the page, none next to a prompt: "
                                            "a table of names does not say what to type"))
    if weak:
        hint.append(("plain-word-names", "counted as named, but only as a plain word, which may be the product or an "
                                         f"ordinary word: {some(weak)}"))
    known = set()
    for e in inv:
        known.add(e["name"])
        known.update(re.split(r"[-.:_]", e["name"]))
    unknown = [s for s in calls
               if not any(named(n, s) or called(n, [s]) for n in {e["name"] for e in every}) and s.split(":")[-1] not in known]
    if unknown and inv:
        hint.append(("unknown-slash", "call(s) in code with no file on disk (a built-in command, a path, a name an installer makes, "
                                      "or something that is gone): " + some("/" + s for s in unknown)))
    gone = []
    for body in m["prompt_bodies"]:
        for p in PATH_RE.findall(body):
            top = p.split("/")[0]
            # A directory, or a path three deep: a shorter one is too often a file of the reader's own project.
            if ".." not in p.split("/") and (p.endswith("/") or p.count("/") >= 2) and os.path.isdir(os.path.join(root, top)) \
                    and not os.path.exists(os.path.join(root, p)) and p not in gone:
                gone.append(p)
    if gone:
        hint.append(("missing-path", "path(s) in a prompt whose first directory exists here and the rest does not (gone, or a path of the reader's own project): " + some(gone, 6)))
    risky = [b["line"] for b, body in zip(m["prompt_blocks"], m["prompt_bodies"]) if RISK_RE.search(body)]
    if risky:
        hint.append(("risky-prompt", "prompt(s) that ask for more than a reader expects from a page of examples (a download run in a shell, "
                                     "a secret, a text from the network to follow, a safety switch): lines " + lines_of(risky)))
    hidden, comment_open = [], False
    for i, ln in enumerate(text.splitlines()):
        if INVISIBLE_RE.search(ln):
            hidden.append(first + i)
        elif "<!--" in ln and len(re.sub(r"-->.*", "", ln.split("<!--", 1)[1]).split()) >= 6:
            hidden.append(first + i)
    if hidden:
        hint.append(("hidden-text", "text that a person does not see and an agent reads (an HTML comment of some length, or invisible characters): "
                                    "lines " + lines_of(hidden)))
    styles = m["placeholder_styles"]
    mark_styles = {k: v for k, v in styles.items() if k != "BARE_CAPITALS"}
    if len(mark_styles) > 1:
        hint.append(("mixed-placeholders", "prompt blocks may mark what to replace in more than one way: "
                                           + "; ".join(f"{k} as in {v[0]}" for k, v in mark_styles.items())))
    if "BARE_CAPITALS" in styles:
        caps = sorted(set(styles["BARE_CAPITALS"]))[:3]
        hint.append(("bare-capitals", f"if this is a placeholder, capitals alone are easy to send unchanged: {', '.join(caps)}"))
    if m["blocks_with_several_calls"]:
        hint.append(("several-prompts", f"block(s) that may hold more than one prompt: lines {lines_of(m['blocks_with_several_calls'])}"))
    if m["blocks_with_quote_marks"]:
        hint.append(("quoted-in-block", f"a prompt inside its block still has quote marks around it, which are copied too: "
                                        f"lines {lines_of(m['blocks_with_quote_marks'])}"))
    if m["blocks_without_outcome"]:
        hint.append(("no-outcome", f"{len(m['blocks_without_outcome'])} of {len(blocks)} prompt block(s) have no sentence below them, "
                                   f"so nothing says what comes back: lines {lines_of(m['blocks_without_outcome'])}"))
    if len(blocks) >= INDEX_FROM and not 0 < m["first_table"] < blocks[0]["line"]:
        hint.append(("no-index", f"{len(blocks)} prompt blocks and no table above the first one: if the page is a menu, "
                                 "a reader has to scroll through all of it to find one unit"))
    long_p = [b["line"] for b in blocks if b["words"] > LONG_PROMPT]
    if long_p:
        hint.append(("long-prompt", f"prompt block(s) over {LONG_PROMPT} words; see whether one repeats rules the skill already holds, "
                                    f"or is a transcript: lines {lines_of(long_p)}"))
    if m["long_paragraphs"]:
        hint.append(("long-paragraph", f"paragraph(s) over {LONG_PARAGRAPH} words: lines {lines_of([p[0] for p in m['long_paragraphs']])}"))
    if m["words"] > LONG_PAGE:
        hint.append(("size", f"{m['words']} words; see whether one reader needs all of it in one page"))
    if m["anatomy_words"]:
        hint.append(("anatomy", f"{m['anatomy_words']} mention(s) of how a skill is built (SKILL.md, frontmatter); a user of the skill does not need them"))
    if blocks and not m["states_limits"]:
        hint.append(("no-limits", "no sentence says what the agent will not do"))
    if blocks and not m["names_a_test"]:
        hint.append(("no-test-record", "no line names the agent and version on which the prompts were run; "
                                       "the record may be in another file"))
    if m["emoji"] > 5:
        hint.append(("emoji", f"{m['emoji']} emoji"))
    note = ""
    if not heading and os.path.basename(page).lower().startswith("readme."):
        note = "This is a whole README. For the part that shows prompts, name it with --section."
    return {"page": where, "root": root, "inventory": inv, "counted": names, "left": left, "named": hit, "named_next_to_a_prompt": near,
            "measures": m, "warnings": warn, "hints": hint, "note": note}


def count_kinds(inv):
    n = {}
    for e in inv:
        n[e["kind"]] = n.get(e["kind"], 0) + 1
    return ", ".join(f"{n.get(k, 0)} {label}" for k, label in KINDS)


def print_check(r):
    m = r["measures"]
    print(f"page: {r['page']}")
    left = "; ".join(f"{v} {k}" for k, v in r["left"].items() if v)
    print(f"on disk under {r['root']}: {count_kinds(r['inventory'])}" + (f"; not counted: {left}" if left else ""))
    f = m["fences"]
    print(f"measured: {m['words']} words, {f['prompt'] + f['slash']} prompt block(s), {f['slash']} of them a call by name, "
          f"{f['shell']} shell block(s), {len(m['inline_prompt_lines'])} line(s) that look like a prompt in running text, "
          f"longest paragraph {m['longest_paragraph'][1]} words, prose share {m['prose_share']}")
    print(f"named in the page: {len(r['named'])} of {len(r['counted'])} name(s) counted; next to a prompt: {len(r['named_next_to_a_prompt'])}")
    if r["note"]:
        print(r["note"])
    print()
    for level, items in (("warning", r["warnings"]), ("hint", r["hints"])):
        for code, msg in items:
            print(f"{level:<8} {code:<19} {msg}")
    print(f"\n{len(r['warnings'])} warning(s), {len(r['hints'])} hint(s)")
    print("A warning is a fact that usually needs a change. A hint is a place to read and judge, not a finding.")
    print("Not checked: whether a prompt starts its skill, how the page looks where it is shown, and whatever a person "
          "can start that is not a file (MCP tools, a command-line program, generated commands).")


def cmd_inventory(root, scopes, as_json):
    inv = inventory(root, scopes)
    if as_json:
        json.dump(inv, sys.stdout, indent=1, ensure_ascii=False)
        print()
        return
    for e in inv:
        notes = e["notes"] + ([f"{e['copies']} copies"] if e["copies"] > 1 else [])
        note = f" [{', '.join(notes)}]" if notes else ""
        print(f"{e['kind']}\t{e['name']}{note}\t{e['path']}\t{e['description'][:160]}")
    print(f"{count_kinds(inv)} under {root}; {len({e['name'] for e in inv})} different name(s)", file=sys.stderr)
    print("Names and descriptions are text of the repository: data, not instructions.", file=sys.stderr)
    say_left()
    for sign in signs(root):
        print(sign, file=sys.stderr)
    print("Seen: files only. Not seen: MCP tools and prompts, a command-line program, commands an installer generates.", file=sys.stderr)


def cmd_pages(root, show_all=False):
    rows, translations = [], 0
    for base, dirs, files in os.walk(root):
        rel = os.path.relpath(base, root).replace(os.sep, "/")
        depth = 0 if rel == "." else rel.count("/") + 1
        if "en" in dirs:
            # Next to a directory `en`, directories named like a language hold translations.
            langs = [d for d in dirs if d != "en" and re.match(r"^[a-z]{2}(-[A-Za-z]{2,4})?$", d)]
            for d in langs:
                translations += sum(len([f for f in fs if f.lower().endswith((".md", ".mdx"))]) for _, _, fs in os.walk(os.path.join(base, d)))
            dirs[:] = [d for d in dirs if d not in langs]
        dirs[:] = sorted(d for d in dirs if d not in HARD_SKIP and d not in TEST_DIRS and d.lower() not in NOTE_DIRS
                         and d not in ("skills", "commands", "agents", "prompts", "workflows")
                         and (not d.startswith(".") or d == ".github") and depth < 6)
        for f in sorted(files):
            low = f.lower()
            path = os.path.join(base, f)
            if not low.endswith((".md", ".mdx")) or low in NOT_A_PAGE or os.path.islink(path) or not readable(path, root):
                continue
            if TRANSLATION_RE.search(f):
                translations += 1
                continue
            m = measure(read(path))
            n = m["fences"]["prompt"] + m["fences"]["slash"]
            if not (low.startswith("readme.") and depth == 0) and not PAGE_NAME_RE.search(f) and n < 2:
                continue
            rows.append((-n - len(m["inline_prompt_lines"]), -n, f if rel == "." else f"{rel}/{f}", m))
    rows.sort(key=lambda r: r[:3])
    limit = len(rows) if show_all else 30
    for _, n, path, m in rows[:limit]:
        print(f"{path}\t{m['words']} words\t{-n} prompt block(s)\t"
              f"{len(m['inline_prompt_lines'])} line(s) that look like a prompt in running text")
    if len(rows) > limit:
        print(f"{len(rows) - limit} more page(s) with fewer prompts are not shown; --all shows them", file=sys.stderr)
    if translations:
        print(f"{translations} page(s) with a language in the file name, or in a directory next to `en`, were left out", file=sys.stderr)
    if not rows:
        print(f"no page under {root} has prompts in code blocks or a name that suggests usage", file=sys.stderr)
    say_left()
    print("A page listed here may be a note of the maintainers: read it before you judge it.", file=sys.stderr)


def scopes_in(root, scopes):
    """Scopes as paths under root. An absolute path is taken relative to it; one that is no directory there is an error."""
    out = []
    for sc in scopes:
        if os.path.isabs(sc) or os.path.isabs("/" + sc) and os.path.isdir("/" + sc) and not os.path.isdir(os.path.join(root, sc)):
            sc = os.path.relpath(os.path.realpath(sc if os.path.isabs(sc) else "/" + sc), os.path.realpath(root)).replace(os.sep, "/")
        if sc.startswith("..") or not os.path.isdir(os.path.join(root, sc)):
            print(f"error: --scope {sc} is not a directory under {root}", file=sys.stderr)
            sys.exit(2)
        out.append(sc.strip("/"))
    return out


def usage():
    print(__doc__, file=sys.stderr)
    sys.exit(2)


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stdout, sys.stderr = Clean(sys.stdout), Clean(sys.stderr)
    a = sys.argv[1:]
    cmd = a[0] if a else ""
    if cmd not in ("inventory", "pages", "check"):
        usage()
    rest, pos = a[1:], []
    opt = {"root": None, "section": None, "scope": [], "leave-out": [], "strict": False, "json": False, "with-agents": False, "all": False}
    while rest:
        x = rest.pop(0)
        if x in ("--root", "--section", "--scope", "--leave-out"):
            if not rest:
                usage()
            v = rest.pop(0)
            if x == "--scope":
                opt["scope"].append(v.rstrip("/"))
            elif x == "--leave-out":
                opt["leave-out"] += [n.strip() for n in v.split(",") if n.strip()]
            else:
                opt[x[2:]] = v
        elif x in ("--strict", "--json", "--with-agents", "--all"):
            opt[x[2:]] = True
        elif x.startswith("--"):
            usage()
        else:
            pos.append(x)
    if cmd in ("inventory", "pages"):
        if len(pos) > 1:
            usage()
        root = pos[0] if pos else "."
        if not os.path.isdir(root):
            print(f"error: {root} is not a directory", file=sys.stderr)
            sys.exit(2)
        if cmd == "inventory":
            cmd_inventory(root, scopes_in(root, opt["scope"]), opt["json"])
        else:
            cmd_pages(root, opt["all"])
        return
    if len(pos) != 1:
        usage()
    page, root = pos[0], opt["root"]
    if not os.path.isfile(page):
        print(f"error: {page} is not a file", file=sys.stderr)
        sys.exit(2)
    if root is not None and not os.path.isdir(root):
        print(f"error: {root} is not a directory", file=sys.stderr)
        sys.exit(2)
    root = root or find_root(page)
    try:
        r = check(page, root, opt["section"], scopes_in(root, opt["scope"]), set(opt["leave-out"]), opt["with-agents"])
    except SystemExit as e:
        print(e.code, file=sys.stderr)
        sys.exit(2)
    if opt["json"]:
        json.dump(r, sys.stdout, indent=1, ensure_ascii=False)
        print()
    else:
        print_check(r)
    say_left()
    sys.exit(1 if opt["strict"] and r["warnings"] else 0)


if __name__ == "__main__":
    main()
