#!/usr/bin/env bash
# scaffold-pkg.sh: what it writes, and what it must leave alone. Needs no kdeps.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCAFFOLD="$ROOT/skills/kdeps/scripts/scaffold-pkg.sh"
WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT
cd "$WORKDIR"

fail() {
  echo "FAIL: $1" >&2
  cat kdeps.pkg.yaml >&2 2>/dev/null || true
  exit 1
}
has() { grep -qF -- "$1" kdeps.pkg.yaml || fail "no '$1' $2"; }

# A project file with a template, which is not YAML.
cat >workflow.yaml <<'YAML'
apiVersion: kdeps.io/v1
kind: Workflow
metadata:
  name: shop
  version: "1.2.0"
  description: Café orders
deploy:
  routes:
{% for lang in ['de', 'nl'] %}
    - path: /{{ lang }}
{% endfor %}
YAML

"$SCAFFOLD" . >/dev/null
has "name: shop" "in a new file"
has "version: 1.2.0" "in a new file"
has "description: Café orders" "in a new file"

# An existing file: a new version, the same license, tags and other fields.
printf 'name: shop\nversion: "1.1.0"\ntype: workflow\nlicense: MIT\ntags: [invoice]\nhomepage: https://example.com\n' >kdeps.pkg.yaml
"$SCAFFOLD" . >/dev/null
has "version: 1.2.0" "after a new version"
has "license: MIT" "after a new version"
has "- invoice" "after a new version"
has "homepage: https://example.com" "after a new version"

# Nothing to change: the file keeps its comments.
printf '# ours\n' >>kdeps.pkg.yaml
"$SCAFFOLD" . >/dev/null
has "# ours" "after a run with nothing to change"

# No project file: an error, and no file.
mkdir empty
if "$SCAFFOLD" empty 2>/dev/null; then fail "an empty folder is no error"; fi
[ ! -e empty/kdeps.pkg.yaml ] || fail "a file in an empty folder"

echo "OK: scaffold-pkg.sh"
