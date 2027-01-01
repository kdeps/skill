#!/usr/bin/env bash
# Validate all kdeps-skill test fixtures using global kdeps on PATH.
# Usage: ./tests/validate.sh [--run]
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FIXTURES="$ROOT/tests/fixtures"
RUN_TESTS=false
PASS=0
FAIL=0
SKIP=0

for arg in "$@"; do
  case "$arg" in
    --run) RUN_TESTS=true ;;
  esac
done

if ! command -v kdeps >/dev/null 2>&1; then
  echo "error: kdeps not found in PATH" >&2
  exit 1
fi

# The skill pins one kdeps release (SKILL.md metadata.kdeps). Test with it.
PIN=$(sed -n 's/^  kdeps: "\([^"]*\)".*/\1/p' "$ROOT/skills/kdeps/SKILL.md")
HAVE=$(kdeps --version 2>&1 | sed -n 's/^kdeps version \([^ ]*\).*/\1/p')
if [ -z "$PIN" ] || [ "$HAVE" != "$PIN" ]; then
  echo "error: the skill pins kdeps ${PIN:-<missing>}, but kdeps on PATH is ${HAVE:-unknown}" >&2
  echo "install it: V=v$PIN; curl -LsSf \"https://raw.githubusercontent.com/kdeps/kdeps/\$V/install.sh\" | sh -s -- \"\$V\"" >&2
  exit 1
fi

# kdeps validate fails while a named sql connection is not set; the sql
# fixtures name "main".
export KDEPS_SQL_CONNECTIONS_MAIN_CONNECTION="${KDEPS_SQL_CONNECTIONS_MAIN_CONNECTION:-sqlite://:memory:}"
# kdeps validate fails while a tool a workflow calls has no key; listen-bot
# posts with telegram_post. (Older kdeps passed the first validate on a
# fresh machine without it.)
export TELEGRAM_BOT_TOKEN="${TELEGRAM_BOT_TOKEN:-skill-test-token}"

# api-web reads it in the headers of its app route.
export SKILL_TEST_UPSTREAM_TOKEN="${SKILL_TEST_UPSTREAM_TOKEN:-skill-test-token}"

# personal-data prints it in its answer.
export SIGNATURE="${SIGNATURE:-skill-test}"

# own-connector: the token that its tool.yaml names.
export CRM_TOKEN="${CRM_TOKEN:-skill-test-token}"

# tables sends its letters to a folder in place of a server; website reads these pages.
export FILE_SERVER_URL="${FILE_SERVER_URL:-./test-server}"
export SKILL_TEST_SITE="http://127.0.0.1:17649/"

validate_path() {
  local label="$1"
  local path="$2"
  printf '%-40s ' "$label"
  local out
  if out=$(kdeps validate "$path" 2>&1); then
    echo "OK (validate)"
    PASS=$((PASS + 1))
    return 0
  fi
  # Show this output: a second run can pass, for example after a failed download.
  echo "FAIL (validate)"
  echo "$out" | grep -v "assets  downloaded" | tail -5
  FAIL=$((FAIL + 1))
  return 1
}

verify_registry_path() {
  local label="$1"
  local path="$2"
  printf '%-40s ' "$label"
  if kdeps verify "$path" >/dev/null 2>&1; then
    echo "OK (verify)"
    PASS=$((PASS + 1))
    return 0
  fi
  echo "FAIL (verify)"
  kdeps verify "$path" 2>&1 | grep -E '\[ERROR\]|error:' | head -3
  FAIL=$((FAIL + 1))
  return 1
}

# Agency sub-agents are bundled inside the agency — not separate registry packages.
is_registry_package_root() {
  local path="$1"
  case "$path" in
    */agencies/*/agents/*) return 1 ;;
  esac
  [ -f "$path/workflow.yaml" ] || [ -f "$path/agency.yaml" ] || [ -f "$path/component.yaml" ]
}

check_pkg_manifest() {
  local path="$1"
  local label="$2"
  printf '%-40s ' "$label"
  if [ -f "$path/kdeps.pkg.yaml" ]; then
    echo "OK (kdeps.pkg.yaml)"
    PASS=$((PASS + 1))
    return 0
  fi
  echo "FAIL (missing kdeps.pkg.yaml)"
  FAIL=$((FAIL + 1))
  return 1
}

build_package_path() {
  local label="$1"
  local path="$2"
  printf '%-40s ' "$label"
  if (
    cd "$path" &&
    kdeps build --to package . >/dev/null 2>&1 &&
    rm -f ./*.kdeps ./*.kagency ./*.komponent docker-compose.yml 2>/dev/null
  ); then
    echo "OK (build --to package)"
    PASS=$((PASS + 1))
    return 0
  fi
  echo "FAIL (build --to package)"
  (cd "$path" && kdeps build --to package . 2>&1) | grep -E 'error:|Error' | head -3
  rm -f "$path"/*.kdeps "$path"/*.kagency "$path"/*.komponent "$path"/docker-compose.yml 2>/dev/null
  FAIL=$((FAIL + 1))
  return 1
}

install_roundtrip_path() {
  local label="$1"
  local path="$2"
  local install_root
  install_root=$(mktemp -d)
  printf '%-40s ' "$label"
  if (
    shopt -s nullglob &&
    cd "$path" &&
    kdeps build --to package . >/dev/null 2>&1 &&
    archives=( ./*.kdeps ./*.kagency ./*.komponent ) &&
    [ "${#archives[@]}" -gt 0 ] &&
    archive="${archives[0]}" &&
    KDEPS_AGENTS_DIR="$install_root/agents" \
    KDEPS_COMPONENT_DIR="$install_root/components" \
    kdeps install "$archive" >/dev/null 2>&1 &&
    rm -f ./*.kdeps ./*.kagency ./*.komponent docker-compose.yml 2>/dev/null
  ); then
    rm -rf "$install_root"
    echo "OK (install)"
    PASS=$((PASS + 1))
    return 0
  fi
  rm -rf "$install_root"
  rm -f "$path"/*.kdeps "$path"/*.kagency "$path"/*.komponent "$path"/docker-compose.yml 2>/dev/null
  echo "FAIL (install)"
  FAIL=$((FAIL + 1))
  return 1
}

run_smoke() {
  local label="$1"
  local check_cmd="$2"
  shift 2
  printf '%-40s ' "$label"
  local log
  log=$(mktemp)
  if eval "$check_cmd" >"$log" 2>&1; then
    echo "OK (run)"
    PASS=$((PASS + 1))
  else
    echo "FAIL (run)"
    tail -20 "$log"
    FAIL=$((FAIL + 1))
  fi
  rm -f "$log"
}

run_server_smoke() {
  local label="$1"
  local path="$2"
  local port="$3"
  local curl_cmd="$4"
  local token="skill-test-token"
  export KDEPS_API_AUTH_TOKEN="$token"

  printf '%-40s ' "$label"
  kdeps run "$path" --port "$port" >/tmp/kdeps-skill-run.log 2>&1 &
  local pid=$!
  local ok=false
  for _ in $(seq 1 30); do
    if eval "$curl_cmd"; then
      ok=true
      break
    fi
    sleep 0.5
  done
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true

  if $ok; then
    echo "OK (run)"
    PASS=$((PASS + 1))
  else
    echo "FAIL (run)"
    FAIL=$((FAIL + 1))
  fi
}

# The route answers 202 with the address of the run, and the run reads the site.
website_check() {
  local url="$1" auth="Authorization: Bearer skill-test-token" run
  run=$(curl -sf -X POST -H "$auth" "$url/update" | sed -n 's/.*"status":"\([^"]*\)".*/\1/p') &&
    [ -n "$run" ] &&
    curl -sf -H "$auth" "$url$run?wait=30s" | grep '"state":"done"' | grep "within 45 days" | grep -q 'old.html'
}

web_app_check() {
  local url="$1" jar status
  jar=$(mktemp)
  local call=(curl -s -b "$jar" -c "$jar" -H "Authorization: Bearer skill-test-token")
  curl -sf "$url/settings" | grep -q "web-app fixture" &&
    "${call[@]}" "$url/api/login" -d 'name=ann&age=20' | grep -q Welcome &&
    "${call[@]}" "$url/api/me" | grep -q ann &&
    "${call[@]}" -X POST "$url/api/logout" | grep -q "Logged out" &&
    [ "$("${call[@]}" -o /dev/null -w '%{http_code}' "$url/api/me")" = "401" ]
  status=$?
  rm -f "$jar"
  return $status
}

KDEPS_VERSION=$(kdeps --help 2>&1 | head -1 || true)
echo "kdeps skill fixture validation"
echo "kdeps: ${KDEPS_VERSION:-$(command -v kdeps)}"
echo "fixtures: $FIXTURES"
echo

# --- Resources (one workflow per primary action) ---
for action in exec httpClient python sql scraper searchWeb searchLocal embedding chat file git browser computerUse; do
  validate_path "resource/$action" "$FIXTURES/resources/$action"
done

# --- Component ---
validate_path "component/echo" "$FIXTURES/components/echo"

# --- Workflow patterns ---
validate_path "workflow/inline-resources" "$FIXTURES/workflows/inline-resources"
validate_path "workflow/file-input" "$FIXTURES/workflows/file-input"
validate_path "workflow/listen-bot" "$FIXTURES/workflows/listen-bot"
validate_path "workflow/webhook-approval" "$FIXTURES/workflows/webhook-approval"
validate_path "workflow/a2a-agent" "$FIXTURES/workflows/a2a-agent"
validate_path "workflow/component-input" "$FIXTURES/workflows/component-input"
validate_path "workflow/component-caller" "$FIXTURES/workflows/component-caller"
validate_path "workflow/llm-repl" "$FIXTURES/workflows/llm-repl"
validate_path "workflow/agent-loop" "$FIXTURES/workflows/agent-loop"
validate_path "workflow/webserver" "$FIXTURES/workflows/webserver"
validate_path "workflow/sql-rows" "$FIXTURES/workflows/sql-rows"
validate_path "workflow/api-web" "$FIXTURES/workflows/api-web"
validate_path "workflow/web-app" "$FIXTURES/workflows/web-app"
validate_path "workflow/file-answer" "$FIXTURES/workflows/file-answer"
validate_path "workflow/session" "$FIXTURES/workflows/session"
validate_path "workflow/chat-memory" "$FIXTURES/workflows/chat-memory"
validate_path "workflow/chat-tools" "$FIXTURES/workflows/chat-tools"
validate_path "workflow/error-answers" "$FIXTURES/workflows/error-answers"
validate_path "workflow/control-flow" "$FIXTURES/workflows/control-flow"
validate_path "workflow/own-connector" "$FIXTURES/workflows/own-connector"
validate_path "workflow/store-data" "$FIXTURES/workflows/store-data"
validate_path "workflow/personal-data" "$FIXTURES/workflows/personal-data"
validate_path "workflow/documents" "$FIXTURES/workflows/documents"
validate_path "workflow/files" "$FIXTURES/workflows/files"
validate_path "workflow/pages" "$FIXTURES/workflows/pages"
validate_path "workflow/functions" "$FIXTURES/workflows/functions"
validate_path "workflow/answer-forms" "$FIXTURES/workflows/answer-forms"
validate_path "workflow/tables" "$FIXTURES/workflows/tables"
validate_path "workflow/later" "$FIXTURES/workflows/later"
validate_path "workflow/website" "$FIXTURES/workflows/website"
validate_path "workflow/watch" "$FIXTURES/workflows/watch"
validate_path "workflow/env-templates" "$FIXTURES/workflows/env-templates"
validate_path "component/price (alone)" "$FIXTURES/workflows/env-templates/components/price"

# --- kdeps add: the new step validates ---
printf '%-40s ' "add/python-and-chat"
ADD_DIR=$(mktemp -d)
cp -R "$FIXTURES/workflows/pybot-api/." "$ADD_DIR/"
# kdeps add writes required inputs empty: validate must fail until script is set.
if (cd "$ADD_DIR" && kdeps add python transform >/dev/null 2>&1 && kdeps add chat >/dev/null 2>&1 &&
  grep -q transform resources/response.yaml && ! kdeps validate . >/dev/null 2>&1 &&
  sed -i.bak 's/^    script: "".*/    script: "print(1)"/' resources/transform.yaml && rm -f resources/transform.yaml.bak &&
  kdeps validate . >/dev/null 2>&1); then
  echo "OK (add)"
  PASS=$((PASS + 1))
else
  echo "FAIL (add)"
  FAIL=$((FAIL + 1))
fi
rm -rf "$ADD_DIR"

# --- Agency (also exercises agent: resource) ---
validate_path "agency/simple" "$FIXTURES/agencies/simple"

echo
echo "Registry manifests (every package root needs kdeps.pkg.yaml):"
while IFS= read -r pkg_root; do
  rel="${pkg_root#$FIXTURES/}"
  check_pkg_manifest "$pkg_root" "manifest/$rel"
done < <(find "$FIXTURES" \( -name workflow.yaml -o -name agency.yaml -o -name component.yaml \) -print \
  | while IFS= read -r f; do dirname "$f"; done | sort -u | while IFS= read -r d; do
    if is_registry_package_root "$d"; then echo "$d"; fi
  done)

echo
printf '%-40s ' "manifest/alignment"
if python3 "$ROOT/tests/check_manifests.py" >/dev/null 2>&1; then
  echo "OK (name, version, type)"
  PASS=$((PASS + 1))
else
  echo "FAIL (alignment)"
  python3 "$ROOT/tests/check_manifests.py" 2>&1 | head -5
  FAIL=$((FAIL + 1))
fi

echo
echo "Registry verify (all kdeps.pkg.yaml fixtures):"
while IFS= read -r manifest; do
  pkg_dir=$(dirname "$manifest")
  rel="${pkg_dir#$FIXTURES/}"
  verify_registry_path "registry/$rel" "$pkg_dir"
done < <(find "$FIXTURES" -name kdeps.pkg.yaml | sort)

echo
printf '%-40s ' "scaffold-pkg/exec"
SCAFFOLD_TMP=$(mktemp -d)
if cp -R "$FIXTURES/resources/exec/." "$SCAFFOLD_TMP/" &&
  rm -f "$SCAFFOLD_TMP/kdeps.pkg.yaml" &&
  "$ROOT/skills/kdeps/scripts/scaffold-pkg.sh" "$SCAFFOLD_TMP" >/dev/null 2>&1 &&
  kdeps validate "$SCAFFOLD_TMP" >/dev/null 2>&1 &&
  kdeps verify "$SCAFFOLD_TMP" >/dev/null 2>&1; then
  echo "OK (scaffold-pkg)"
  PASS=$((PASS + 1))
else
  echo "FAIL (scaffold-pkg)"
  FAIL=$((FAIL + 1))
fi
rm -rf "$SCAFFOLD_TMP"

echo
echo "Build --to package (workflow, component, agency):"
build_package_path "package/workflow-exec" "$FIXTURES/resources/exec"
build_package_path "package/component-echo" "$FIXTURES/components/echo/components/echo"
build_package_path "package/agency-simple" "$FIXTURES/agencies/simple"

echo
echo "Install (build --to package -> kdeps install):"
install_roundtrip_path "install/workflow-exec" "$FIXTURES/resources/exec"
install_roundtrip_path "install/component-echo" "$FIXTURES/components/echo/components/echo"
install_roundtrip_path "install/agency-simple" "$FIXTURES/agencies/simple"

echo
if $RUN_TESTS; then
  pkill -f "kdeps run.*kdeps-skill" 2>/dev/null || true
  sleep 0.5
  export KDEPS_API_AUTH_TOKEN="skill-test-token"

  run_server_smoke "exec (HTTP smoke)" \
    "$FIXTURES/resources/exec" 17601 \
    'curl -sf -o /dev/null -H "Authorization: Bearer skill-test-token" http://127.0.0.1:17601/api/v1/exec'

  run_smoke "exec (kdeps test evals)" \
    "KDEPS_API_AUTH_TOKEN=skill-test-token kdeps test \"$FIXTURES/resources/exec\""

  run_smoke "chat-tools (kdeps test evals)" \
    "kdeps test \"$FIXTURES/workflows/chat-tools\""

  run_smoke "error-answers (kdeps test evals)" \
    "kdeps test \"$FIXTURES/workflows/error-answers\""

  for name in later listen-bot file-answer web-app own-connector env-templates store-data personal-data functions component-caller/components/uppercase; do
    run_smoke "$name (kdeps test evals)" \
      "kdeps test \"$FIXTURES/workflows/$name\""
  done

  # filePaths() of 3.48.0 looks in the folder where kdeps runs.
  run_smoke "answer-forms (kdeps test evals)" \
    "(cd \"$FIXTURES/workflows/answer-forms\" && kdeps test)"

  # The steps write Excel, Word, PDF and calendar files to out/ of the folder where kdeps
  # runs, and make that folder. Then kdeps reads its own files.
  DOC_DIR=$(mktemp -d)
  run_smoke "documents (kdeps test evals)" \
    "(cd \"$DOC_DIR\" && kdeps test \"$FIXTURES/workflows/documents\")"
  run_smoke "documents (read the Excel file)" \
    "(cd \"$DOC_DIR\" && kdeps run \"$FIXTURES/workflows/file-input\" --file out/orders.xlsx 2>/dev/null) | grep -q 'Ann,1250.5,2026-12-01'"
  run_smoke "documents (read the PDF table)" \
    "(cd \"$DOC_DIR\" && kdeps run \"$FIXTURES/workflows/file-input\" --file out/report.pdf 2>/dev/null) | grep -q '| Ann | 1250.5 |'"
  # Data files, a picture, PDF pages and a zip; then kdeps reads its own zip.
  cp "$FIXTURES/workflows/files/logo.png" "$DOC_DIR/"
  run_smoke "files (kdeps test evals)" \
    "(cd \"$DOC_DIR\" && kdeps test \"$FIXTURES/workflows/files\")"
  run_smoke "files (read the zip)" \
    "(cd \"$DOC_DIR\" && kdeps run \"$FIXTURES/workflows/file-input\" --file out/order.zip 2>/dev/null) | grep -q 'items.yaml'"
  # A note in Markdown becomes a chart, a web page with the chart inside, and a Word file with it.
  run_smoke "pages (kdeps test evals)" \
    "(cd \"$DOC_DIR\" && kdeps test \"$FIXTURES/workflows/pages\")"
  run_smoke "pages (the chart is inside the web page)" \
    "grep -q 'data:image/png' \"$DOC_DIR/out/report.html\""
  run_smoke "pages (the chart is inside the Word file)" \
    "unzip -l \"$DOC_DIR/out/report.docx\" | grep -q 'word/media/'"
  rm -rf "$DOC_DIR"

  # Two tables, a letter for each row, and an upload to a folder that stands for the server.
  # The steps write to the folder where kdeps runs, so use a copy.
  TABLES_DIR=$(mktemp -d)
  cp -R "$FIXTURES/workflows/tables/." "$TABLES_DIR/"
  run_smoke "tables (kdeps test evals)" \
    "(cd \"$TABLES_DIR\" && kdeps test)"
  run_smoke "tables (the letter is on the server)" \
    "grep -q 'Dear Ann' \"$TABLES_DIR/test-server/letters/1-ann.md\""
  rm -rf "$TABLES_DIR"

  # A small site with one broken link.
  SITE_DIR=$(mktemp -d)
  cp -R "$FIXTURES/workflows/website/." "$SITE_DIR/"
  python3 -m http.server 17649 --bind 127.0.0.1 --directory "$SITE_DIR/pages" >/dev/null 2>&1 &
  site_pid=$!
  cd "$SITE_DIR" || exit 1
  run_server_smoke "website (background run, search index)" \
    "$SITE_DIR" 17648 \
    'website_check http://127.0.0.1:17648'
  cd "$ROOT" || exit 1
  kill "$site_pid" 2>/dev/null || true
  wait "$site_pid" 2>/dev/null || true
  rm -rf "$SITE_DIR"

  # A folder listener: --tick runs the oldest file now.
  WATCH_DIR=$(mktemp -d)
  mkdir "$WATCH_DIR/inbox"
  echo hi > "$WATCH_DIR/inbox/a.txt"
  run_smoke "watch (kdeps test evals)" \
    "kdeps test \"$FIXTURES/workflows/watch\""
  run_smoke "watch (--tick of a folder)" \
    "(cd \"$WATCH_DIR\" && kdeps run \"$FIXTURES/workflows/watch\" --tick inbox 2>/dev/null) | grep -q 'file: a.txt'"
  rm -rf "$WATCH_DIR"

  # A login gives a new session ID, and a logout empties the session.
  run_server_smoke "web-app (login, logout, spa)" \
    "$FIXTURES/workflows/web-app" 17622 \
    'web_app_check http://127.0.0.1:17622'

  run_smoke "export openapi" \
    "(cd / && kdeps export openapi \"$FIXTURES/workflows/error-answers\" 2>/dev/null) | python3 -c 'import json,sys; assert \"/api/v1/orders\" in json.load(sys.stdin)[\"paths\"]'"

  run_smoke "export mcp" \
    "(cd / && kdeps export mcp \"$FIXTURES/workflows/personal-data\" 2>/dev/null) | python3 -c 'import json,sys; assert \"--mcp\" in json.load(sys.stdin)[\"mcpServers\"][\"skill-test-personal-data\"][\"args\"]'"

  printf '%-40s ' "validate --fix (old format)"
  FIX_DIR=$(mktemp -d)
  cp -R "$FIXTURES/workflows/pybot-api/." "$FIX_DIR/"
  # requires: at the top of a step is the format of an older kdeps.
  printf 'actionId: old\nrequires: []\napiResponse:\n  response: {ok: 1}\n' > "$FIX_DIR/resources/old.yaml"
  if ! kdeps validate "$FIX_DIR" >/dev/null 2>&1 && kdeps validate --fix "$FIX_DIR" >/dev/null 2>&1 &&
    grep -q '^flow:' "$FIX_DIR/resources/old.yaml"; then
    echo "OK (fix)"
    PASS=$((PASS + 1))
  else
    echo "FAIL (fix)"
    FAIL=$((FAIL + 1))
  fi
  rm -rf "$FIX_DIR"

  # Needs no Docker: it only prints the Dockerfile. The image trusts the certificate.
  # kdeps gets the Dockerfile templates itself (v3.43.0 and v3.43.1 did not).
  printf '%-40s ' "build --show-dockerfile (CA)"
  CA_DIR=$(mktemp -d)
  if openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj "/CN=Skill Test CA" \
      -keyout "$CA_DIR/key.pem" -out "$CA_DIR/ca.pem" >/dev/null 2>&1 &&
    DF=$(KDEPS_CA_FILE="$CA_DIR/ca.pem" kdeps build "$FIXTURES/workflows/pybot-api" --show-dockerfile 2>"$CA_DIR/err.log") &&
    grep -q 'company-ca.crt' <<<"$DF"; then
    echo "OK (dockerfile)"
    PASS=$((PASS + 1))
  else
    echo "FAIL (dockerfile)"
    # Show why: the messages of kdeps, and the end of what it printed.
    tail -n 20 "$CA_DIR/err.log" 2>/dev/null || true
    tail -n 5 <<<"${DF:-}" || true
    FAIL=$((FAIL + 1))
  fi
  rm -rf "$CA_DIR"

  # LANGUAGES makes the routes; PORT has a default.
  run_smoke "env-templates (routes from LANGUAGES)" \
    "LANGUAGES=de,fr kdeps export openapi \"$FIXTURES/workflows/env-templates\" 2>/dev/null | python3 -c 'import json,sys; p=json.load(sys.stdin)[\"paths\"]; assert \"/de\" in p and \"/en\" not in p'"

  run_smoke "file-input (stdin)" \
    "printf '%s\n' 'skill file content' | kdeps run \"$FIXTURES/workflows/file-input\" 2>/dev/null | python3 -m json.tool >/dev/null"

  run_server_smoke "agency (inter-agent)" \
    "$FIXTURES/agencies/simple" 17615 \
    'curl -sf -H "Authorization: Bearer skill-test-token" "http://127.0.0.1:17615/api/v1/greet?name=Skill" | grep -q "Hello, Skill"'

  run_server_smoke "component-caller (HTTP)" \
    "$FIXTURES/workflows/component-caller" 17616 \
    'curl -sf -X POST -H "Authorization: Bearer skill-test-token" -H "Content-Type: application/json" -d "{\"text\":\"hello\"}" http://127.0.0.1:17616/api/v1/transform | grep -qi "HELLO"'

  run_server_smoke "component/echo (HTTP)" \
    "$FIXTURES/components/echo" 17613 \
    'curl -sf -X POST -H "Authorization: Bearer skill-test-token" -H "Content-Type: application/json" -d "{\"message\":\"hi\"}" http://127.0.0.1:17613/api/v1/echo | grep -qi "hi"'

  run_server_smoke "webserver (static)" \
    "$FIXTURES/workflows/webserver" 17617 \
    'curl -sf http://127.0.0.1:17617/ | grep -q "webserver fixture"'

  run_server_smoke "control-flow (items)" \
    "$FIXTURES/workflows/control-flow" 17619 \
    'curl -sf -H "Authorization: Bearer skill-test-token" http://127.0.0.1:17619/api/v1/flow | grep -q "\[\"alpha\",\"failed beta\",\"gamma\"\]"'

  # Two calls with one X-Session-Id share a session; no cookie is kept.
  run_server_smoke "session (X-Session-Id)" \
    "$FIXTURES/workflows/session" 17618 \
    'S="s-$RANDOM$RANDOM"; for _n in 1 2; do V=$(curl -sf -H "Authorization: Bearer skill-test-token" -H "X-Session-Id: $S" http://127.0.0.1:17618/api/v1/session); done; echo "$V" | grep -q "\"visits\":2"'

  # api-web: public static UI + authed API on one port, and validations.check
  # surfacing its configured 400. Requires kdeps from 2026-06-12 or later;
  # older releases put web routes behind auth, so a 401 on "/" means SKIP.
  printf '%-40s ' "api-web (public UI + authed API)"
  kdeps run "$FIXTURES/workflows/api-web" --port 17620 >/tmp/kdeps-skill-run.log 2>&1 &
  apiweb_pid=$!
  ui_status=000
  for _ in $(seq 1 30); do
    ui_status=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:17620/ 2>/dev/null)
    [ "$ui_status" != "000" ] && break
    sleep 0.5
  done
  if [ "$ui_status" = "401" ]; then
    echo "SKIP (kdeps too old for public web routes)"
    SKIP=$((SKIP + 1))
  elif [ "$ui_status" = "200" ] && curl -s http://127.0.0.1:17620/ | grep -q "api-web fixture" &&
    [ "$(curl -s -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{"text":"hi"}' http://127.0.0.1:17620/api/v1/echo)" = "401" ] &&
    curl -sf -X POST -H "Authorization: Bearer skill-test-token" -H "Content-Type: application/json" -d '{"text":"hi"}' http://127.0.0.1:17620/api/v1/echo | grep -q "echo:hi" &&
    [ "$(curl -s -o /dev/null -w '%{http_code}' -X POST -H 'Authorization: Bearer skill-test-token' -H 'Content-Type: application/json' -d '{"text":""}' http://127.0.0.1:17620/api/v1/echo)" = "400" ]; then
    echo "OK (run)"
    PASS=$((PASS + 1))
  else
    echo "FAIL (run)"
    FAIL=$((FAIL + 1))
  fi
  kill "$apiweb_pid" 2>/dev/null || true
  wait "$apiweb_pid" 2>/dev/null || true
fi

echo
echo "Results: $PASS passed, $FAIL failed, $SKIP skipped"
if [ "$FAIL" -gt 0 ]; then
  exit 1
fi