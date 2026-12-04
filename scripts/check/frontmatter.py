# /// script
# requires-python = ">=3.10"
# dependencies = ["pyyaml>=6"]
# ///
"""Parse the frontmatter of every skills/*/SKILL.md with a real YAML parser.

skills.sh reads single fields with awk, so it accepts frontmatter that an agent's
loader rejects: a bad indent, an unquoted colon, a tab. This script loads the
whole block and checks the types the loaders expect.

    uv run --script scripts/check/frontmatter.py [skills-dir]   (default: skills)

Exit codes: 0 every frontmatter parses, 1 one does not.
"""

import re
import sys
from pathlib import Path

import yaml

SEMVER = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(-[0-9A-Za-z.-]+)?$")


def check(skill_md: Path) -> list[str]:
    """Return the problems of one SKILL.md, empty when it is valid."""
    text = skill_md.read_text(encoding="utf-8")
    lines = text.split("\n")
    if lines[0] != "---":
        return ["SKILL.md does not open with a --- line"]
    try:
        end = lines.index("---", 1)
    except ValueError:
        return ["frontmatter has no closing --- line"]
    try:
        data = yaml.safe_load("\n".join(lines[1:end]))
    except yaml.YAMLError as e:
        return [f"frontmatter is not valid YAML: {e}"]
    if not isinstance(data, dict):
        return ["frontmatter is not a YAML mapping"]

    problems = []
    for key in ("name", "description"):
        if not isinstance(data.get(key), str) or not data[key].strip():
            problems.append(f"{key} is not a non-empty string")
    if "compatibility" in data and not isinstance(data["compatibility"], str):
        problems.append("compatibility is not a string")
    meta = data.get("metadata")
    if not isinstance(meta, dict):
        problems.append("metadata is not a mapping")
        return problems
    version = meta.get("version")
    if not isinstance(version, str):
        problems.append('metadata.version is not a quoted string, e.g. version: "1.0.0"')
    elif not SEMVER.match(version):
        problems.append(f"metadata.version '{version}' is not SemVer")
    tested = meta.get("tested-with")
    if not isinstance(tested, str) or not tested.strip():
        problems.append('metadata.tested-with is missing: name the tool versions the claims were verified on')
    return problems


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    skills_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else root / "skills"
    fail = False
    for skill_md in sorted(skills_dir.glob("*/SKILL.md")):
        for problem in check(skill_md):
            print(f"error {skill_md.parent.name}: {problem}", file=sys.stderr)
            fail = True
    if not fail:
        print("frontmatter: every skill parses")
    return 1 if fail else 0


if __name__ == "__main__":
    sys.exit(main())
