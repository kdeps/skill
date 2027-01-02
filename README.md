# kdeps skill

[![Test fixtures](https://github.com/kdeps/skill/actions/workflows/test.yml/badge.svg)](https://github.com/kdeps/skill/actions/workflows/test.yml)

With this skill, your AI coding agent (Claude Code, Cursor, Grok and others) knows how to write [kdeps](https://github.com/kdeps/kdeps) projects. You say what you want in plain words, and the agent writes correct YAML: the keys, the commands and the packaging for the [kdeps.io](https://kdeps.io) registry.

kdeps runs AI agents from YAML files on your own computer. An [agent skill](https://agentskills.io) is a folder of instructions that a coding agent loads when a task needs it.

## Quick start

**1. Install kdeps.** The skill targets kdeps **v3.50.0**: every key, command and example in it is checked against that release.

```bash
brew install kdeps/tap/kdeps                                                    # macOS or Linux with Homebrew
curl -LsSf https://raw.githubusercontent.com/kdeps/kdeps/main/install.sh | sh   # macOS or Linux
```

```powershell
irm https://raw.githubusercontent.com/kdeps/kdeps/main/install.ps1 | iex        # Windows PowerShell
```

Then open a new terminal.

**2. Add the skill to your coding agent.**

```bash
npx skills add https://github.com/kdeps/skill --skill kdeps
```

Use `-y` to skip the questions and `-g` to install it for all your projects.

**3. Ask for something.** The skill loads by itself when you ask the agent to build with kdeps. For example:

```text
Make a kdeps agent that answers questions over an HTTP API with a local model.
Validate it and run its tests.
```

If your agent was open during the install, close it and open it again. More requests to copy, and what to do with the result: [Build an agent with an AI assistant](https://kdeps.com/workflow/ai-assistant).

The agent makes the project files, then checks them with `kdeps validate` and `kdeps test`.

### Install without npx

Clone the repository and copy the skill folder:

```bash
git clone https://github.com/kdeps/skill /tmp/kdeps-skill
cp -r /tmp/kdeps-skill/skills/kdeps ~/.claude/skills/kdeps   # Claude Code
cp -r /tmp/kdeps-skill/skills/kdeps ~/.cursor/skills/kdeps   # Cursor
cp -r /tmp/kdeps-skill/skills/kdeps ~/.grok/skills/kdeps     # Grok
```

## What the skill teaches the agent

- Choosing between a component, an agent (a workflow), or an agency
- Scaffolding `workflow.yaml`, `component.yaml`, and `agency.yaml`
- Writing resources: each primary action (`chat`, `agent`, component calls and more) plus `apiResponse`
- Workflow input (`api`, `file`, listeners for webhooks, schedules and chat services), run control (approve, cancel, replay), `webServer`, and session
- Connectors with vault secrets, MCP client and server (`kdeps [path]`)
- Components, agencies, expressions, validation, and error handling
- Running, validating, packaging, and publishing (`kdeps run`, `kdeps validate`, `kdeps build`, `kdeps verify`, `kdeps publish`)

More about the skill: [Skill for coding agents](https://kdeps.com/reference/ai-assisted-authoring) on kdeps.com.

The rest of this page is for people who change the skill.

## Layout

```
skills/kdeps/               # the agent skill (agentskills.io layout)
  SKILL.md                  # entry point (keep it short): the steps to a first agent, the rules
                            # that break most projects, and which file to read for each task
  references/
    agent.md                # one workflow in full: run, validate, add, component inputs, chat, input
    component.md            # component.yaml and how a workflow calls it
    agency.md               # agency.yaml and the agent: step
    tools.md                # built-in tools of the agent loop
    rules.md                # the rules of every manifest: models, credentials, packages
    verify.md               # validate, verify, every form of an eval, work in a team
    mistakes.md             # every known mistake, with the correction
    answer-forms.md         # sort, translate, collect, extract, cite, write, query, themes, score, match, correct, summary, tasks
    resources.md            # chat, agent, component inputs, apiResponse
    documents.md            # components for documents, websites, tables, pictures, sound, calendars
    expressions.md          # expression functions and operators
    workflow-input.md       # deploy.input sources, listeners, run control, MCP and A2A serving
    connectors.md           # connectors, secrets vault, MCP and A2A clients, OAuth2
    workflow-settings.md    # deploy (apiServer, auth, TLS, runtime), memory, agent
    running.md              # a page, --share, background, undo, feedback, alerts
    hand-over.md            # what to tell the user, start files, copies for other people
    online.md               # a server with HTTPS, tokens for people
    registry.md             # kdeps.pkg.yaml and publishing to kdeps.io
    older-releases.md       # what kdeps 3.49.0 and 3.48.0 do not have, or does differently
  scripts/
    scaffold-pkg.sh         # generate kdeps.pkg.yaml from metadata
tests/                      # CI only — not installed with the skill
  validate.sh               # validate every fixture + component + agency
  check_docs.py             # the docs against themselves and against kdeps
  check_scaffold.sh         # what scaffold-pkg.sh writes and leaves alone
  npx-skills-install.sh     # verify npx skills add installs skill files only
  check_manifests.py        # kdeps.pkg.yaml vs metadata alignment
  fixtures/                 # minimal workflows used by the test script
```

## Test the skill

The tests check that each example in the skill is valid for the pinned kdeps version. They need `kdeps` on your PATH:

```bash
./tests/validate.sh          # pinned version, validate, manifests, registry, build --to package, install
./tests/validate.sh --run    # adds runtime smokes and evals
./tests/npx-skills-install.sh

pip install -r tests/requirements.txt
python3 tests/check_docs.py  # the docs: pointers, sizes, and each YAML block, command and function against kdeps
./tests/check_scaffold.sh    # scripts/scaffold-pkg.sh
```

CI runs all of them on every pull request, on every push to `main`, and once a week.

| Fixture | What it tests |
|---|---|
| `resources/*` (12) | One per primary action or shipped component call + `kdeps.pkg.yaml` |
| `components/echo` | Local component + HTTP caller |
| `workflows/inline-resources` | Resources inline in `workflow.yaml` |
| `workflows/file-input` | `input.sources: [file]` |
| `workflows/component-input` | Helper agent of an agency (no server) |
| `workflows/component-caller` | Parent workflow + `component:` call |
| `workflows/llm-repl` | `repl:` stdin input (`kdeps run --interactive`) |
| `workflows/webserver` | Static `webServer` |
| `workflows/listen-bot` | Telegram bot with memory, and evals with `event:` (no token) |
| `workflows/web-app` | Path parameters, form `rules:`, `renewSession()` / `clearSession()`, `spa: true` |
| `workflows/file-answer` | `apiResponse: file:` from one folder |
| `workflows/session` | `session:` SQLite config |
| `workflows/documents` | `sheet_write`, `sheet_read`, `word_write`, `pdf_write`, and `calendar_write` with `if_free` |
| `workflows/pages` | `fromMarkdown`, `toHTML`, `toMarkdown`, `chart()`, `chart_write`, `html_write`, a picture in `word_write` |
| `workflows/files` | `fromXML`, `toYAML`, `data_write`, `data_read`, `image_write`, `image_read`, `pdf_pages`, `archive_write`, `archive_read` |
| `workflows/answer-forms` | `harness.output`: `choices`, `translate`, `collect`, `extract`, `cite`, `write`, `query`, `themes`, `score`, `match`, `correct`, `summary`, `tasks`; `accuracy`, `closest`, `checkText`, `checkTranslation`, `filePaths`, `transcript` |
| `workflows/tables` | `table_query`, `joinTables`, `fill()` for a letter each row, `file_server_put` to a folder, `addWorkingDays` |
| `workflows/later` | `later_add`, a `later:` listener, `schedule.at` without cron, evals of both |
| `workflows/website` | `site_read` into a search index (`operation: replace`), `site_check`, a `background: true` route |
| `workflows/upload-form` | `type: file` with `accept`, a page of `kdeps add page --feedback`, `feedback: true`, `deploy.alerts`, a background run that is rated and stopped |
| `workflows/watch` | `poll.watch`, a `folder:` listener, `'saved'` values, evals with `saved:` and `listener:` |
| `workflows/error-answers` | `statusCode`, `success: false`, `failOnError`, retry with `fallback:`, SQL named params |
| `workflows/control-flow` | `items:` iteration + `before:` expressions |
| `workflows/a2a-agent` | One workflow served as MCP tools and as an A2A agent |
| `workflows/agent-loop` | `loop:` with read-only tools |
| `workflows/api-web` | `apiServer` and `webServer` on one port |
| `workflows/chat-memory` | A chat that remembers and streams |
| `workflows/chat-tools` | A model that calls a step as a tool, with evals |
| `workflows/env-templates` | Templates: a route for each language in `LANGUAGES`, a port with a default |
| `workflows/functions` | Contact details, totals, a signed token and a QR code in expressions |
| `workflows/own-connector` | A connector of the project (`tool.yaml`), and cases in `evals/` |
| `workflows/personal-data` | `guardrails.mask`, allowed hosts, token limits, `kdeps forget` |
| `workflows/pybot-api` | The project that `kdeps new` writes, on PyBot |
| `workflows/sql-rows` | The rows of a `SELECT` |
| `workflows/store-data` | `databases:`, a 404, a 409 and a CSV report |
| `workflows/webhook-approval` | A webhook run that waits for a person (`approval:`) |
| `agencies/simple` | Two-agent agency + `agent:` resource |
| `components/echo/.../echo` | Standalone component package |
| `workflows/component-caller/.../uppercase` | Standalone component package |

## Security and license

To report a vulnerability, see [SECURITY.md](SECURITY.md). The skill has the [Apache License 2.0](LICENSE).
