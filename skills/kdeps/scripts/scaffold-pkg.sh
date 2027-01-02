#!/usr/bin/env bash
# Create kdeps.pkg.yaml from workflow.yaml, component.yaml, or agency.yaml, or bring the name,
# version, type and description of an existing one up to date. Its license, tags and other
# fields stay as they are.
# Usage: scripts/scaffold-pkg.sh [package-directory]
set -euo pipefail

DIR="${1:-.}"
DIR="$(cd "$DIR" && pwd)"

if ! python3 -c 'import yaml' >/dev/null 2>&1; then
  echo "error: this script needs python3 with PyYAML (pip install pyyaml)." >&2
  echo "Or write $DIR/kdeps.pkg.yaml by hand. Two lines are enough:" >&2
  echo "  license: Apache-2.0" >&2
  echo "  tags: [my-tag]" >&2
  exit 1
fi

python3 - "$DIR" <<'PY'
import sys
from pathlib import Path

import yaml

KINDS = (
    ("workflow", "workflow.yaml"),
    ("agency", "agency.yaml"),
    ("component", "component.yaml"),
)


def fail(message):
    print(f"error: {message}", file=sys.stderr)
    sys.exit(1)


def read_metadata(path):
    """The metadata: block alone. The rest can hold {% %} templates, which are not YAML."""
    block = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if block and line and not line[0].isspace() and not line.startswith("#"):
            break
        if block or line.startswith("metadata:"):
            block.append(line)
    try:
        return (yaml.safe_load("\n".join(block)) or {}).get("metadata") or {}
    except yaml.YAMLError as err:
        fail(f"cannot read metadata: in {path}: {err}")


pkg_dir = Path(sys.argv[1])
found = [(k, pkg_dir / f) for k, f in KINDS if (pkg_dir / f).exists()]
if not found:
    fail(f"no workflow.yaml, agency.yaml, or component.yaml in {pkg_dir}")
kind, project_file = found[0]

meta = read_metadata(project_file)
if not meta.get("name") or not meta.get("version"):
    fail(f"metadata.name and metadata.version are required in {project_file}")

out = pkg_dir / "kdeps.pkg.yaml"
old = {}
if out.exists():
    try:
        old = yaml.safe_load(out.read_text(encoding="utf-8")) or {}
    except yaml.YAMLError as err:
        fail(f"cannot read {out}: {err}")
    if not isinstance(old, dict):
        fail(f"{out} has no keys and values")

manifest = {"name": meta["name"], "version": str(meta["version"]), "type": kind}
description = meta.get("description") or old.get("description")
if description:
    manifest["description"] = description
# What only this file has stays: the license, the tags and any other field.
manifest.update({k: v for k, v in old.items() if k not in manifest})
if not old:
    manifest.update({"license": "Apache-2.0", "tags": [kind]})

if manifest == old:
    print(f"{out} is up to date")
    sys.exit(0)

out.write_text(
    yaml.safe_dump(manifest, sort_keys=False, allow_unicode=True), encoding="utf-8"
)
print(f"Wrote {out}")
if not old:
    print("It says license: Apache-2.0. Change that line when the project has another license.")
PY
