#!/usr/bin/env python3
"""Check what the skill says against itself and against the kdeps on PATH.

  structure  the limits of the agent skill format, the pinned version, pointers to files,
             sections and fixtures, the contents lists, the table of fixtures
  yaml       each yaml block that is a kdeps file or a part of one, against `kdeps schema`
  commands   each `kdeps ...` command and its flags, against `kdeps COMMAND --help`
  functions  each function in the expressions, against `kdeps functions`

Usage: python3 tests/check_docs.py [--no-kdeps]     (--no-kdeps: only structure)
Needs: pip install -r tests/requirements.txt
"""
from __future__ import annotations

import functools
import json
import re
import subprocess
import sys
import textwrap
from pathlib import Path

import jsonschema
import yaml

ROOT = Path(__file__).resolve().parent.parent
SKILL = ROOT / "skills" / "kdeps"
README = ROOT / "README.md"
DOCS = [SKILL / "SKILL.md", *sorted((SKILL / "references").glob("*.md"))]

# The agent skills format (agentskills.io/specification), and the size of a file that a
# coding agent reads in one go.
MAX_DESCRIPTION = 1024
MAX_SKILL_LINES = 500
MAX_REFERENCE_BYTES = 64_000
CONTENTS_FROM_LINES = 400  # a longer reference file lists its sections at the top

# The schema is wrong or the block is not a kdeps file. Each one has a reason.
YAML_EXCEPTIONS = {
    # kdeps validate and the component take pages: true; `kdeps schema` lists a text or a block.
    ("resource", "component/with/pages", "True is not of type 'object', 'string'"),
}

# The docs name these to say what took their place.
OLD_FLAGS = {((), "--upgrade")}

errors: list[str] = []


def error(path: Path, line: int, message: str) -> None:
    errors.append(f"{path.relative_to(ROOT)}:{line}: {message}")


def fences(text: str):
    """(language, first line number, body) of each fenced block."""
    for m in re.finditer(r"^( *)```(\w*)[^\n]*\n(.*?)^\1```", text, re.S | re.M):
        yield m[2], text.count("\n", 0, m.start(3)) + 1, textwrap.dedent(m[3])


def prose(text: str) -> str:
    """The text with the fenced blocks made empty; the line numbers stay."""
    return re.sub(
        r"^( *)```.*?^\1```", lambda m: "\n" * m[0].count("\n"), text, flags=re.S | re.M
    )


def headings(path: Path, level: str = r"#+") -> list[str]:
    return re.findall(rf"^{level} (.+)$", prose(path.read_text()), re.M)


# --- structure ---------------------------------------------------------------------------


def check_skill_file() -> None:
    path = SKILL / "SKILL.md"
    text = path.read_text()
    meta = yaml.safe_load(text.split("---\n")[1])
    if meta["name"] != SKILL.name:
        error(path, 2, f"name {meta['name']!r} is not the folder name {SKILL.name!r}")
    if len(meta["description"]) > MAX_DESCRIPTION:
        error(path, 3, f"description has {len(meta['description'])} characters, at most {MAX_DESCRIPTION}")
    lines = text.count("\n")
    if lines > MAX_SKILL_LINES:
        error(path, lines, f"{lines} lines, at most {MAX_SKILL_LINES}: move details to references/")
    pin = meta["metadata"]["kdeps"]
    for doc in (path, README):
        said = re.findall(r"targets kdeps \*\*v([\d.]+)\*\*", doc.read_text())
        if said != [pin]:
            error(doc, 1, f"says 'targets kdeps' {said}, but metadata.kdeps is {pin}")


def check_pointers() -> None:
    names = {p.name: p for p in DOCS}
    for path in [*DOCS, README]:
        text = path.read_text()
        for n, line in enumerate(text.splitlines(), 1):
            for ref in re.findall(r"references/([\w-]+\.md)", line):
                if ref not in names:
                    error(path, n, f"references/{ref} does not exist")
            for fixture in re.findall(r"tests/fixtures/[\w./-]*\w", line):
                if not (ROOT / fixture).exists():
                    error(path, n, f"{fixture} does not exist")
        # `references/x.md`, "Section"   and   see "Section" in `references/x.md`
        for m in re.finditer(
            r'`references/([\w-]+\.md)`, "([^"]+)"|"([^"\n]+)"\s+in\s+`references/([\w-]+\.md)`', text
        ):
            ref, section = m[1] or m[4], m[2] or m[3]
            if ref in names and not any(h.startswith(section) for h in headings(names[ref])):
                error(path, text.count("\n", 0, m.start()) + 1, f'no section "{section}" in references/{ref}')
    entry = (SKILL / "SKILL.md").read_text()
    for path in DOCS[1:]:
        if f"references/{path.name}" not in entry:
            error(path, 1, "SKILL.md does not name this file, so no agent reads it")
        if path.name not in README.read_text():
            error(path, 1, "the layout in README.md does not name this file")


def check_sizes() -> None:
    for path in DOCS[1:]:
        text = path.read_text()
        if (size := len(text.encode())) > MAX_REFERENCE_BYTES:
            error(path, 1, f"{size} bytes, at most {MAX_REFERENCE_BYTES}: split it")
        sections = headings(path, "##")
        if text.count("\n") < CONTENTS_FROM_LINES or len(sections) < 3:
            continue
        listed = re.search(r"^Contents .*:\n\n((?:- .*\n)+)", text, re.M)
        have = re.findall(r"^- (.+)$", listed[1], re.M) if listed else []
        if have != sections:
            wrong = [s for s in sections if s not in have] + [s for s in have if s not in sections]
            error(path, 1, f"the list under 'Contents' is not the list of ## headings: {wrong or 'the order'}")


def check_fixtures() -> None:
    table = README.read_text()
    for path in sorted((ROOT / "tests/fixtures/workflows").iterdir()):
        if path.is_dir() and f"| `workflows/{path.name}` |" not in table:
            error(README, 1, f"the table of fixtures has no row for workflows/{path.name}")


# --- against kdeps -----------------------------------------------------------------------


@functools.cache
def kdeps(*args: str) -> str:
    """The standard output. On a new computer, kdeps also reports its first downloads, on stderr."""
    return subprocess.run(["kdeps", *args], capture_output=True, text=True, timeout=120).stdout


def loosen(schema):
    """A block in the docs is a part of a file: nothing is required, and more than one form can fit."""
    if isinstance(schema, list):
        return [loosen(s) for s in schema]
    if not isinstance(schema, dict):
        return schema
    return {
        ("anyOf" if k == "oneOf" else k): loosen(v)
        for k, v in schema.items()
        if not (k == "required" and isinstance(v, list))
    }


def check_yaml() -> int:
    kinds = {k: loosen(json.loads(kdeps("schema", k))) for k in ("resource", "workflow", "component", "agency")}
    checked = 0
    for path in DOCS:
        for lang, line, body in fences(path.read_text()):
            if lang != "yaml":
                continue
            try:
                blocks = list(yaml.safe_load_all(body))  # --- stands between two files
            except yaml.YAMLError as err:
                # Lists of expressions and templates use yaml only for their colors.
                if re.match(r"(#.*\n)*(actionId|apiVersion|metadata|deploy|chat|component|flow):", body) and "{%" not in body:
                    error(path, line, f"not YAML: {err}".replace("\n", " "))
                continue
            if re.match(r"agents:\n  [\w-]+:", body):
                continue  # a part of ~/.kdeps/config.yaml, not an agency
            checked += sum(check_block(path, line, block, kinds) for block in blocks)
    return checked


def check_block(path: Path, line: int, block, kinds: dict) -> bool:
    """False for a part below the first keys, or a file that is not a manifest."""
    if not isinstance(block, dict):
        return False
    tries = []
    for kind, schema in kinds.items():
        if block.get("kind", kind).lower() == kind and set(block) <= set(schema["properties"]):
            found = jsonschema.Draft7Validator(schema).iter_errors(block)
            tries.append([(kind, "/".join(map(str, e.path)), e.message) for e in found])
    if not tries:
        return False
    for kind, where, message in min(tries, key=len):
        if (kind, where, message) not in YAML_EXCEPTIONS:
            error(path, line, f"{kind} schema: {where}: {message[:200]}")
    return True


def is_command(command: tuple[str, ...], word: str) -> bool:
    """kdeps answers an argument, or a name that it does not know, with the help of its parent."""
    if not re.fullmatch(r"[a-z][a-z-]+", word):
        return False
    return kdeps(*command, word, "--help") != kdeps(*command, "--help")


def is_group(command: tuple[str, ...]) -> bool:
    """`kdeps store` takes only a command; `kdeps add` also takes an argument."""
    usage = re.search(r"^Usage:\n((?:  .*\n)+)", kdeps(*command, "--help"), re.M)
    forms = {u.split(" ".join(command), 1)[1].strip() for u in usage[1].splitlines()} if usage else set()
    return "[command]" in forms and forms <= {"[command]", "[flags]"}


def commands_in(text: str):
    """(line number, what follows `kdeps`) in shell blocks and in inline code."""
    for lang, first, body in fences(text):
        if lang in ("bash", "sh", "powershell"):
            for n, line in enumerate(body.splitlines()):
                for m in re.finditer(r"(?:^|[|;&(]\s*|\bagent -H |[A-Z_]+=\S+ )kdeps ([^|;&)#>]*)", line):
                    yield first + n, m[1]
    for n, line in enumerate(prose(text).splitlines(), 1):
        for m in re.finditer(r"`kdeps ([^`|;&>]*)`", line):
            yield n, m[1]


def check_commands() -> int:
    checked = 0
    for path in [*DOCS, README]:
        for line, rest in commands_in(path.read_text()):
            words = re.sub(r"'[^']*'|\"[^\"]*\"", "TEXT", rest).split()
            command: tuple[str, ...] = ()
            for word in words:
                if not is_command(command, word):
                    break
                command += (word,)
            # `kdeps PATH`, `kdeps [path]` and `kdeps --version` name no command.
            if not command and words and re.fullmatch(r"[a-z][a-z-]+", words[0]):
                error(path, line, f"kdeps has no command {words[0]!r}")
                continue
            # A command that only groups others takes no argument: the next word is a name.
            left = words[len(command):]
            if command and left and re.fullmatch(r"[a-z][a-z-]+", left[0]) and is_group(command):
                error(path, line, f"kdeps {' '.join(command)} has no command {left[0]!r}")
                continue
            checked += 1
            known = kdeps(*command, "--help") + ("" if command else "--version")
            if command == ("add", "curl"):
                continue  # takes every option of curl
            for flag in re.findall(r"(?<!\S)--?[a-zA-Z][\w-]*", " ".join(words)):
                if (command, flag) not in OLD_FLAGS and not re.search(rf"(?<![\w-]){flag}(?![\w-])", known):
                    error(path, line, f"kdeps {' '.join(command)} has no {flag}")
    return checked


def check_functions() -> int:
    known = {f["name"] for f in json.loads(kdeps("functions", "--json"))}
    checked = 0
    for path in DOCS:
        for n, line in enumerate(path.read_text().splitlines(), 1):
            for expression in re.findall(r"\{\{(.*?)\}\}", line):
                bare = re.sub(r"'[^']*'|\"[^\"]*\"", "''", expression)
                for name in re.findall(r"(?<![\w.$])([a-z]\w*)\(", bare):
                    checked += 1
                    if name not in known:
                        error(path, n, f"kdeps has no function {name}()")
    return checked


def main() -> int:
    for check in (check_skill_file, check_pointers, check_sizes, check_fixtures):
        check()
    counts = "structure"
    if "--no-kdeps" not in sys.argv[1:]:
        counts = f"{check_yaml()} yaml blocks, {check_commands()} commands, {check_functions()} function calls"
    for e in errors:
        print(e, file=sys.stderr)
    if errors:
        print(f"FAIL: {len(errors)} mistakes in the docs", file=sys.stderr)
        return 1
    print(f"OK: {counts}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
