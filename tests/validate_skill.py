#!/usr/bin/env python3
import pathlib
import re


ROOT = pathlib.Path(__file__).resolve().parents[1]
SKILL_DIR = ROOT / "whole-task-control"


def fail(message: str) -> None:
    raise SystemExit(f"FAIL: {message}")


def main() -> None:
    skill_path = SKILL_DIR / "SKILL.md"
    text = skill_path.read_text(encoding="utf-8")
    lines = text.splitlines()
    if len(lines) >= 500:
        fail("SKILL.md must remain under 500 lines")
    if not lines or lines[0] != "---":
        fail("missing YAML frontmatter")
    try:
        end = lines.index("---", 1)
    except ValueError:
        fail("unterminated YAML frontmatter")
    fields = {}
    for line in lines[1:end]:
        match = re.fullmatch(r"([a-z_]+):\s*(.+)", line)
        if not match:
            fail(f"invalid frontmatter line: {line}")
        fields[match.group(1)] = match.group(2).strip()
    if set(fields) != {"name", "description"}:
        fail(f"frontmatter fields must be name and description, got {sorted(fields)}")
    if fields["name"] != SKILL_DIR.name:
        fail("skill name must match its directory")
    description = fields["description"]
    for phrase in ("Use for", "Do not use", "root Codex"):
        if phrase not in description:
            fail(f"description is missing trigger boundary: {phrase}")

    for phrase in (
        "Recover only from evidence that still exists",
        "Progress precedence",
        "mark it unknown",
        "Persisting task state is also a mutation",
    ):
        if phrase not in text:
            fail(f"SKILL.md is missing required recovery contract: {phrase}")

    metadata = (SKILL_DIR / "agents" / "openai.yaml").read_text(encoding="utf-8")
    prompt = re.search(r'^\s*default_prompt:\s*"([^"]+)"\s*$', metadata, re.MULTILINE)
    short = re.search(r'^\s*short_description:\s*"([^"]+)"\s*$', metadata, re.MULTILINE)
    if not prompt or "$whole-task-control" not in prompt.group(1):
        fail("default_prompt must explicitly mention $whole-task-control")
    if not short or not 25 <= len(short.group(1)) <= 64:
        fail("short_description must be 25-64 characters")
    if "allow_implicit_invocation: true" not in metadata:
        fail("implicit invocation must stay enabled")
    if (ROOT / "global-rule.txt").exists():
        fail("global-rule.txt recreates a second trigger source")
    print("SKILL_STRUCTURE_VALID")


if __name__ == "__main__":
    main()
