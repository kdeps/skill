---
name: kdeps
description: >
  Create kdeps components, agents (workflows), and agencies. Use when the user
  wants to build a kdeps project, write workflow.yaml, component.yaml, or
  agency.yaml, configure workflow input (api, file, listeners for webhooks,
  schedules and chat services), call connectors (GitHub, Slack, Telegram and
  others) with vault secrets, serve a workflow as MCP tools or an A2A agent,
  call other A2A agents, start runs from prompts or skills, add resources (chat,
  agent, component calls such as http_request, sql, python, exec, web_scraper,
  web_search, file, git, and apiResponse),
  wire multi-agent pipelines, package/deploy a kdeps app, or publish to kdeps.io.
license: Apache-2.0
metadata:
  author: kdeps
  version: "1.0.0"
  kdeps: "3.47.0"   # the kdeps release this skill matches; CI and tests/validate.sh use it
---

# kdeps Skill

This skill targets kdeps **v3.47.0**. Every key, command and example here is
checked against that release. Install the same version:

```bash
V=v3.47.0
curl -LsSf "https://raw.githubusercontent.com/kdeps/kdeps/$V/install.sh" | sh -s -- "$V"
kdeps --version   # 3.47.0
```

A kdeps that prints `2.0.0-dev (commit: ...)` is a build from source: it is newer than every
release. This skill still applies; where the two differ, go by `kdeps explain KEY` and
`kdeps validate`.

## Install this skill

```bash
npx skills add https://github.com/kdeps/skill --skill kdeps
```

Use `-y` to skip prompts and `-g` to install globally (available across all
projects).

**Alternative** — clone and copy `skills/kdeps/` into your agent's skills directory:

```bash
git clone https://github.com/kdeps/skill /tmp/kdeps-skill
cp -r /tmp/kdeps-skill/skills/kdeps ~/.claude/skills/kdeps   # Claude Code
cp -r /tmp/kdeps-skill/skills/kdeps ~/.cursor/skills/kdeps   # Cursor
cp -r /tmp/kdeps-skill/skills/kdeps ~/.grok/skills/kdeps     # Grok
```

kdeps builds AI apps from YAML. A `workflow.yaml` runs its resources as a
deterministic DAG in `requires:` order; one resource's output feeds the next,
and an `apiResponse` resource returns the HTTP response. `kdeps run
workflow.yaml` (or bare `kdeps [path]`) serves it. The agent loop is one step
of that workflow: a `chat` resource with `loop:` calls tools over many rounds
(see `references/resources.md`). `kdeps run --interactive` opens a prompt in the
terminal for any workflow, also one with an API. There is no separate agent mode.

```bash
kdeps new my-agent        # project on PyBot (rule-based, offline)
cd my-agent
kdeps model llama3.2      # optional: switch the chat step to a local llamafile
kdeps validate workflow.yaml
kdeps run --dev           # the current folder; prints Server ready!, a Try it curl command and, in a
                          # terminal, a link that opens the page signed in (once, 10 minutes, this computer)
```

Opt-in component tools inside a `chat:` resource:

```yaml
chat:
  context:
    prompt: "Research {{ get('q') }}"
  tools:
    components: [web_scraper, web_search]
```

Built-in tools of the agent loop (always available unless an env var is listed):

| Tool | Requires env var | What it does |
|---|---|---|
| `web_search` (DuckDuckGo) | - | Web search via DuckDuckGo; `limit`, and `format: json` for a list |
| `wikipedia` | - | Wikipedia article lookup |
| `web_scraper` | - | Fetch and clean readable text from a URL |
| `http_request` | - | Call any HTTP API (GET/POST/PUT/DELETE/PATCH) |
| `calculator` | - | Evaluate a math expression (Starlark) |
| `bash_exec` | - | Run a shell command; `background: true` makes it a job (a server, a long build), `timeout` stops it after that many seconds |
| `bash_job_list` / `bash_job_wait` / `bash_job_stop` | - | List the jobs, wait for one (its output so far after `timeout`, default 300), stop one |
| `read_file` / `write_file` / `edit_file` / `list_files` | - | Local filesystem: read, write, targeted string edit, list |
| `search_local` | - | ripgrep search across local files (path + query, optional glob) |
| `code_find_symbol` / `code_callers` / `code_callees` / `code_tests_for` / `code_impact_and_risk` / `code_query` and other `code_` tools | - | Graph of the code in the working directory: definitions, calls, tests |
| `sql_read` | `databases:` in `workflow.yaml` or a `sql_connections` entry | Answer from any named database; runs only statements that read (`sql_ops` also writes) |
| `sql_query` / `sql_list_tables` / `sql_describe_table` | - | Query and introspect a SQLite DB (`KDEPS_SQL_DB_PATH`) |
| `load_document` | - | The text of a PDF (tables as Markdown, form values), Word, Excel, PowerPoint, OpenDocument, HTML, Markdown or CSV file, of the files in a zip or tar archive, of a saved email (`.eml`, `.msg`, `.mbox`) with its attachments, or of a whole folder, or of a web address (the page as Markdown without menu and footer, a PDF, a CSV); a document for each record of a data file (`records`) or each heading of a Markdown or HTML file (`sections`); a web page comes back as Markdown; optional chunking for RAG. No other program needed (EPUB and RTF need pandoc) |
| `site_read` / `site_pages` / `site_check` | - | The text of every page of a website / only the addresses (`titles: true` for the titles) / its broken links and pictures. In a chat, give `site_pages` with `load_document`: a whole site is too long |
| `table_query` | - | One `SELECT` over CSV, TSV, Excel, `.ods`, JSON, JSON lines, YAML, TOML or XML files, joins included. The rows do not go through the model, so a total is exact |
| `file_server_list` / `_get` / `_put` / `_move` / `_delete` | `FILE_SERVER_URL` | Files on an SFTP, FTP or WebDAV server or in an S3 bucket |
| `later_add` / `later_list` / `later_cancel` | - ; a `later:` listener | A reminder or a follow-up: the workflow runs again at that time |
| `sheet_read` / `sheet_write` | - | The rows of a CSV file, or of a sheet of an Excel or `.ods` file / make an `.xlsx` file, or change one: rows, `append`, `key`, single `cells` |
| `word_write` | - | Make a `.docx` file from Markdown, with its PNG, JPEG and GIF pictures, or fill in the `{{name}}` places of a Word template |
| `pdf_write` | - | Make a PDF from Markdown, with a logo, a header and page numbers |
| `html_write` | - | Make a web page from Markdown: one `.html` file with a title, a style and its picture files inside |
| `chart_write` | - | Draw a bar, line, area, pie or scatter chart from numbers, as a `.png` or `.svg` file. The model does not see the chart |
| `pdf_form_read` / `pdf_form_fill` | - | The fields of a PDF form / a copy of the form with values in it (`flatten` makes them a part of the page) |
| `pdf_pages` | - | A new PDF from pages of other PDF files and pictures: join, take pages, turn, split, `stamp`, `footer`, `new_password` |
| `archive_read` / `archive_write` | - | List or unpack a zip or tar archive, or save the attachments of a saved email / make a `.zip`, `.tar.gz` or `.tar` |
| `data_read` / `data_write` | - | The value at a path of a JSON, JSON lines, XML, YAML or TOML file, a list 20 items at a time, an outline of a large file / write a value as such a file |
| `image_read` / `image_write` | - | The format, size, date, camera and place of a picture / a smaller, cut, turned or converted copy (JPEG, PNG, GIF, BMP, TIFF; WebP is read only). They do not show the picture to the model |
| `telegram_file` | `TELEGRAM_BOT_TOKEN` | Save a photo, a file or a voice message that a user sent to a Telegram bot, by its `file_id` |
| `telegram_send_file` | `TELEGRAM_BOT_TOKEN` | Send a picture or another file to a Telegram chat |
| `calendar_read` / `calendar_free` | `CALENDAR_URL` (an iCal address), or `calendar:` with an `.ics` file | The events of a period, repeats included / free times for an appointment |
| `calendar_write` | - for an `.ics` file; `CALDAV_URL`, `CALDAV_USERNAME`, `CALDAV_PASSWORD` for a server | Add, change or cancel an event, refuse a busy time (`if_free`), make the invitation |
| `feed_read` | - | The items of an RSS, Atom or JSON feed (`id`, `title`, `url`, `date`, `author`, `summary`) |
| `ocr_image` / `ocr_pdf` | - | Read text from a picture or a scanned PDF with a local tesseract |
| `embedding_vectorize` / `embedding_search` | - | Index text into the local embedding DB and search it by keyword (any word of the question, rare words count most) |
| `memory_save` / `memory_search` / `memory_delete` / `memory_query` | - | Facts that last across sessions; with `loop.memory: true` they are in the prompt of each turn |
| `knowledge_recall` | - | Notes of the knowledge vault for a query. It searches the whole vault: not for a public chat |
| `task_*` / `team_*` | - | Multi-turn task and team orchestration (create, assign, complete, ...) |
| `cron_*` | - | Schedule recurring tasks (create, list, pause, resume, delete) |
| `approval_*` | - | Request/grant/list/revoke one-time permission exceptions |
| `retrieve_context` | `KDEPS_RAG_BASE_URL` | Retrieve chunks from a remote RAG endpoint (only registered when the URL is set) |
| `serpapi_search` | `SERPAPI_API_KEY` | Google Search via SerpAPI |
| `perplexity_search` | `PERPLEXITY_API_KEY` | Cited, up-to-date web answers via Perplexity |
| `exa_search` | `EXA_API_KEY` | Neural web search via Exa (`METAPHOR_API_KEY` also accepted) |
| `wolfram_alpha` | `WOLFRAM_APP_ID` | Wolfram Alpha computation and facts |
| `transcribe_audio` | `OPENAI_API_KEY` / `GROQ_API_KEY` | Sound to text (or `local` backend, no key) |
| `speak_text` / `speak_text_offline` | `ELEVENLABS_API_KEY` / `GROQ_API_KEY`; offline: - | Text to a sound file; the offline tool runs `espeak-ng` |
| `generate_image` | `OPENAI_API_KEY` | Make a picture from a text (or `local` backend, no key) |
| `cohere_rerank` | `COHERE_API_KEY` | Semantic reranking (Cohere) |
| `voyageai_rerank` | `VOYAGEAI_API_KEY` | Semantic reranking (VoyageAI) |
| `jina_rerank` | `JINA_API_KEY` | Semantic reranking (Jina) |
| `google_cache_create` / `google_cache_delete` / `google_cache_list` | `GOOGLE_API_KEY` | Manage Google AI server-side context caches |
| `email_read` / `email_send` | `EMAIL_ADDRESS`, `EMAIL_PASSWORD` | Read a mailbox, send an email; a person approves each `email_send` of a model |
| connectors (`github_get`, `slack_post`, ...) | the token of the service | See `references/connectors.md` |

kdeps stops a `bash_exec` command that has no `timeout` and prints nothing for 10
minutes. A loop that starts a server needs the job tools next to it:
`tools: [bash_exec, bash_job_list, bash_job_wait, bash_job_stop]`. When [rtk](https://github.com/rtk-ai/rtk) is on `PATH`, bash commands are
auto-rewritten through it to cut output tokens (e.g. `git status` runs as
`rtk git status`); set `KDEPS_RTK=off` to disable. `KDEPS_ALLOW_BASH=false`
removes all four `bash_*` tools; `KDEPS_BASH_MODE=read-only` blocks mutating
commands.

`KDEPS_PERMISSION_MODE` (`read-only`, `workspace-write`, `ask`; default full access)
limits the steps of a workflow and the tools of a model; for one step or tool, use a
policy file. See "Limits on what an agent may do" in `references/workflow-settings.md`.
To limit the hosts, set `deploy.allowedHosts`; to stop at a number of tokens, `deploy.limits.tokens`.

For input sources, read `references/workflow-input.md`.
For `apiServer` auth, TLS, rate limits, and session, read
`references/workflow-settings.md`.

## What to create

| User wants | Create | Manifests |
|---|---|---|
| A reusable capability callable from any workflow (like a function library) | **Component** | `component.yaml` |
| A single app: API endpoint, pipeline, chat bot (listener), file processor | **Agent** (workflow) | `workflow.yaml` |
| Multiple cooperating agents that delegate to each other | **Agency** | `agency.yaml` + one `workflow.yaml` per agent |

Rules of thumb:
- One endpoint or one job -> agent.
- "I want to reuse this across projects" or "callable with typed inputs" -> component.
- "Agent A asks agent B" or independent deployable specialists -> agency.

## Universal rules

- Every manifest starts with `apiVersion: kdeps.io/v1` and a `kind:`
  (`Workflow`, `Component`, or `Agency`).
- A workflow resource has exactly **one primary action**: `chat`, `agent`, or
  `component`. Everything else (`exec`, `python`, `http_request`, `sql`,
  `web_scraper`, `web_search`, `search_local`, `embedding`, `file`, `git`,
  `load_document`, `vector_store`, ...) is a shipped component called with
  `component: {name: <component>, with: {...}}`; writing `exec:` or
  `httpClient:` directly fails validation.
  `apiResponse:` is not a primary action -- it may sit on the same resource as
  one, formatting that resource's output into the HTTP response.
- One resource per file under `resources/`, **or** inline in `workflow.yaml`
  under a top-level `resources:` list (common in agencies). The loader reads
  only the first YAML document per file -- do not put multiple resources in one
  file separated by `---`.
- Every resource requires `actionId` (unique across the whole workflow,
  including merged component resources). `name` is an optional label for logs
  and errors; it defaults to the `actionId`.
  Use descriptive camelCase or kebab-case IDs.
- `requires:` lists **direct** dependencies only; kdeps resolves transitive
  ones.
- `metadata.targetActionId` names the resource whose output becomes the
  response. It is required in `workflow.yaml`. For an API, point it at the
  `apiResponse` resource. A job with no caller (a schedule, a listener) can
  point it at its last step, for example the step that sends the email.
- A step that is skipped (`validations.skip`, or a method or route that does
  not match) has no output, and the run goes on. Read such a step with
  `output('step')`, which gives `null`. `get('step')` then reads a query
  value, body field or header named `step`, so a caller can set the result.
- Chat models run on the **file backend (llamafile)** by default:
  `model: llama3.2:1b` is a registry alias, auto-downloaded to
  `~/.kdeps/models` (~1.1 GB once) and self-served locally - no LLM server
  install. `kdeps model --list [TEXT]` shows the aliases (quant variants like
  `llama3.2:1b-q6`, `llama3.2:1b-q8`). The **gguf backend** serves GGUF files
  via `llama-server` (llama.cpp): `backend: gguf`; look up a name with
  `kdeps model --list qwen --type gguf`.
  Ollama is an explicit opt-in: `installOllama: true` plus
  `runtime.env: {KDEPS_DEFAULT_BACKEND: ollama}`.
  Cloud backends: `openai`, `anthropic`, `google`, `mistral`, `groq`, `together`,
  `perplexity`, `cohere`, `deepseek`, `xai` (Grok), `openrouter` (100+ models).
  All configured in `~/.kdeps/config.yaml` under `llm.backend` and the matching
  `*_api_key` field. A server of your own (vLLM, LocalAI, `kdeps model-server run`) is
  `backend: openai` plus `base_url:`, with no key unless the server checks one.
  `base_url` applies only to `llm.backend`; `kdeps model-server client-config --save --url URL`
  writes both. See "Models and providers" in
  `references/resources.md`.
- An agent that stores data gets `databases:` in `workflow.yaml`: kdeps makes the SQLite
  file and its tables, with no connection string (see "Databases" in
  `references/workflow-settings.md`).
- Credentials never go in `workflow.yaml`. SQL DSNs, SMTP/IMAP, HTTP auth, and
  search API keys live in `~/.kdeps/config.yaml`. Per-project values such as
  `ANTHROPIC_API_KEY` can go in `.env` next to `workflow.yaml`: `kdeps run`,
  `validate`, `test`, `env` and `model` read it (shell > `.env` >
  `config.yaml`), and `kdeps build --to package` leaves it out. `secret('NAME')`
  looks in `KDEPS_SECRET_<NAME>` (env), the project vault, the `secrets:` map
  in `~/.kdeps/config.yaml`, then `~/.kdeps/secrets.age`; `kdeps secret list`
  shows the order. Shipped images, pods and prepackaged binaries take
  `KDEPS_SECRET_<NAME>`. A `secret('NAME')` that none of them holds stops
  `kdeps run` before it starts. The API auth token comes from
  `KDEPS_API_AUTH_TOKEN` or `api_auth_token` in `~/.kdeps/config.yaml`.
  `kdeps config --add-client NAME` makes a separate token for one user or program.
  `kdeps config` shows the settings in use and where each comes from;
  `kdeps config --set NAME=VALUE` changes one (not a secret).
- A package takes its name, version, description and type from `metadata:` of the
  project file. `kdeps.pkg.yaml` at the package root is optional: it adds the
  license and tags. When it repeats the version, it must match `metadata.version`.
  For kdeps.io publishing, read `references/registry.md`.
- Components cannot contain `deploy:` (no servers, no ports). They are pure
  resource bundles.
- `workflow.yaml` top-level groups: `deploy:` (apiServer, webServer, TLS,
  input, `runtime:`), `databases:`, `session:` (session store), `repl:` (LLM REPL input),
  `resources:`, `evals:`. A chat groups its keys under `model:`, `context:`,
  `harness:`, `tools:`, `rag:`, `guardrails:`.
- Expression syntax: `{{ get('key') }}` reads request params or a resource's
  output by actionId; `output('actionId')` reads the output of a step and nothing
  else (use it for a step with `skip:`, `methods:` or `routes:`);
  `set('k', v)` stores a value for this request only (`set('k', v, 'session')`
  keeps it for the same caller, `set('k', v, 'saved')` for every next run); `input('name')` reads a component input;
  `env('VAR')` reads an environment variable. For all functions, operators,
  and iteration contexts, read `references/expressions.md`. For workflow input
  sources and listeners, read `references/workflow-input.md`. For connectors,
  secrets and MCP, read `references/connectors.md`. For
  `apiServer`, auth, TLS, and `agentSettings`, read `references/workflow-settings.md`.

## Creating an agent (workflow)

The `tests/fixtures/...` folders that this file names are complete projects in
the skill repository (https://github.com/kdeps/skill), not in the installed skill.

Scaffold it with `kdeps new` when kdeps is installed, then edit the files:

```bash
kdeps new my-agent                          # a workflow
kdeps new my-agent --template api-service   # from a template
kdeps new my-agency --template agency       # an agency
kdeps new my-tool --template component      # a component; under components/ inside a workflow
```

`kdeps new` with no template makes a chat API with a web page: `public/index.html`,
a `webServer:` block, `resources/llm.yaml` and a README that describes
`/api/v1/chat`. For a project with no page, delete `public/` and the
`webServer:` block, and write the README again.

Every new project gets an `AGENTS.md` for coding agents: it says to use this
skill, or else follow the rules it lists. Keep it; an `AGENTS.md` the
template already has is not replaced. It also gets a `.gitignore` with `.env`,
`data/*.db` and the files of `kdeps build`. The first line of each YAML file names
its schema for the editor (`# yaml-language-server: $schema=...`): keep it.

Structure:

```
my-agent/
|-- kdeps.pkg.yaml         # optional: license and tags for kdeps.io
|-- workflow.yaml
`-- resources/
    |-- llm.yaml
    `-- response.yaml
```

`kdeps.pkg.yaml`:

```yaml
name: my-agent              # must match metadata.name (registry install name)
version: "1.0.0"            # must match metadata.version
type: workflow
description: "What this agent does"
license: Apache-2.0
tags: [llm, api]
```

`workflow.yaml`:

```yaml
apiVersion: kdeps.io/v1
kind: Workflow

metadata:
  name: my-agent            # alphanumeric + hyphens
  version: "1.0.0"          # semantic version, required
  description: "What this agent does"
  targetActionId: response  # resource whose output becomes the HTTP response

deploy:
  apiServer:
    hostIp: "127.0.0.1"
    portNum: 16395
    routes:
      - path: /api/v1/chat
        methods: [POST]     # GET, POST, PUT, PATCH, DELETE, OPTIONS, HEAD
        # public: true      # opt out of bearer auth (browser frontends cannot hold a token)
  # Optional runtime environment (affects local run and Docker builds):
  # agentSettings:
  #   pythonVersion: "3.12"
  #   pythonPackages: [pandas]
  #   osPackages: [ffmpeg]
  #   installOllama: true   # opt-in: bake the ollama server into builds (default backend is llamafile)
  #   env:
  #     SOME_FLAG: "value"    # applies to local runs and Docker; process env wins locally
```

A resource per file under `resources/`:

```yaml
# resources/llm.yaml
actionId: llm
name: LLM Chat
validations:
  methods: [POST]
  routes: [/api/v1/chat]
  required: [q]             # kdeps run prints a curl command that sends each required field
  check:
    - get('q') != ''        # reject the request if false
  error:
    code: 400
    message: "'q' is required"
chat:
  model:
    name: llama3.2:1b        # llamafile alias - auto-downloaded, no LLM server needed
    timeout: 60s              # hard stop; returns error, does not retry
  context:
    role: user
    prompt: "{{ get('q') }}"
```

```yaml
# resources/response.yaml
actionId: response
name: API Response
flow:
  requires: [llm]             # will not run until llm finishes
apiResponse:
  success: true
  response:
    # chat output is the raw response map; reply text is at .message.content
    answer: get('llm').message.content
```

Run and test:

```bash
export KDEPS_API_AUTH_TOKEN=dev-token
kdeps validate workflow.yaml     # also fails on an unset sql connection, API key or env() value,
                                 # and on an expression that cannot run
kdeps validate --skip-env        # only the files: a key or variable that is not set is a warning (CI)
kdeps validate --format json     # every mistake with file, line, column and step: read this one, not the text
kdeps schema resource            # every key of a step, with its description (also workflow, component, agency, evals)
kdeps run workflow.yaml          # prints a "Try it" curl command and the web page address; --dev reloads once per save
                                 # and a failed request answers with its cause
kdeps run workflow.yaml --plan   # shows the port, listeners, models, disk, RAM and the hosts it connects to; starts nothing
kdeps run workflow.yaml --tick daily  # run the schedule listener `daily` once, now (a real run)
kdeps run . --event @event.json       # run a listener workflow once with this event (a real run)
kdeps run workflow.yaml --port 8080   # serve on 8080, in place of the workflow.yaml port
PORT=9000 kdeps run .            # with portNum: {{ env.PORT | default(16395) }} in workflow.yaml
kdeps run ../my-agent            # from another folder: steps still find the project's scripts and files
kdeps export openapi . --output openapi.json   # an OpenAPI file, for Postman or a client generator
kdeps export mcp . --for claude-code --save    # add the agent to an app as a tool; without --save, print the settings
kdeps export ci .                # a GitHub workflow that validates and tests (--for gitlab); needs a git repository
curl -X POST http://localhost:16395/api/v1/chat \
  -H "Authorization: Bearer $KDEPS_API_AUTH_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"q": "hello"}'
kdeps verify .                   # before publishing to kdeps.io
kdeps build --to package .       # -> my-agent-1.0.0.kdeps, plus docker-compose.yml for the built image
```

Add a step with `kdeps add` (run it in the project folder). It writes
`resources/<name>.yaml`, which calls a component or is a chat, and adds the
step to the `requires:` of the `targetActionId` step:

```bash
kdeps add http_request fetch     # required inputs are written empty: fill them in
kdeps add python transform
kdeps add chat summarize         # its text is get('summarize').message.content
kdeps add ../mycomp ask          # a component you wrote: copied into components/mycomp/
kdeps add connector crm          # a web service of your own: components/crm/tool.yaml
kdeps validate
```

`kdeps validate` fails until each required input that `kdeps add` wrote empty
is set. In an agency folder (it has `agency.yaml`), `kdeps add agent NAME`
writes `agents/NAME/workflow.yaml`, lists it in `agency.yaml` and prints the
`agent:` resource that calls it; add steps to it with `--dir agents/NAME`.

`kdeps info components` lists every component with one line on what it does
(`not installed` marks one that kdeps downloads on its first use), and
`kdeps info components/NAME` shows the inputs of one, and what it gives back.

Look a thing up before you write it; none of these needs a project:

```bash
kdeps explain chat.loop.maxRounds        # what a key does, its values, the keys below it; --json for all
kdeps explain retry attempts             # find a key or a component by words
kdeps functions working days             # find a function by what it does; functions NAME for one
kdeps eval "addWorkingDays('2026-12-30', 3, 'NL')"        # try an expression
kdeps eval --set rows=@orders.json "pluck(rows, 'total')" # with a value: NAME=VALUE, NAME=@FILE
```

`kdeps add` does not know which new step reads another: when `total` reads
`get('fetch')`, write `flow: {requires: [fetch]}` in `resources/total.yaml`, or the run
stops with `get("fetch") is empty`.

`kdeps validate` lists the mistakes of all files at once, each as
`file:line:column: message`; it also takes one step file, a package, several
projects or a folder above them, and `--format github` marks the lines of a pull request. A warning about
a misspelled key in a step (`httpClient.body`), a call with no `{{ }}`, or a route
that is not there is a mistake too: the step does something else than you wrote. The last
line then is `Validation successful, with N warning(s)`: fix them, the exit code is 0.
`kdeps run --dev` prints the same warnings after a save. A file with an error does not stop
it: it serves the last version that loaded until you save a good one.

A project of an older kdeps: `kdeps validate --fix --dry-run` lists the changes, and
`kdeps validate --fix` makes them in the files (keys move, comments stay). Fix each line
that says `change this by hand` yourself, then run `kdeps validate` and `kdeps test`. A file
that is not committed to git gets a copy, `NAME.bak`.

Old command names do not run since v3.47.0, also in scripts, CI and Dockerfiles; the error
names the new one. `bundle build` is `build`, `bundle package` and `export iso`/`k8s` are
`build --to package`/`iso`/`k8s`, `exec` is `run`, `registry install` is `install`, `create`
is `publish`, `update` is `upgrade`, `kdeps --upgrade` is `upgrade --self`, `llamafile` is
`model`, `llm` is `model-server`, and `buy`, `login`, `license`, `logout`, `seller` are `store buy`, `activate`, `license`,
`deactivate`, `seller`. `kdeps validate --fix` changes workflow files, not your scripts.

A busy or rate-limited model (429, 5xx) is retried before the first byte:
`model.retries` on the chat sets the count (default 3). When the retries run
out, the chat fails and a served API answers 503 with
`"code": "MODEL_UNAVAILABLE"` or `"MODEL_RATE_LIMITED"` and a next step. The
`model-busy-fallback` event in `~/.kdeps/events/` can make PyBot answer
instead (`fallback: pybot`).

The served API answers every error as JSON
(`{"success":false,"error":{"code":...,"message":...}}`): a body that is not
valid JSON is 400, an unknown route is 404 `NOT_FOUND` (the message lists the
routes), and a wrong method is 405 `METHOD_NOT_ALLOWED`. To answer with an
error of your own, set `success: false` and `statusCode:` on the `apiResponse`
(see `references/resources.md`).

### Resource action cheat sheet

| Action | Output | Minimal form |
|---|---|---|
| `chat` | response map; text at `.message.content` | `chat: { model: { name: llama3.2:1b }, context: { prompt: "..." } }` |
| `agent` | target agent's apiResponse | `agent: { name: other-agent, params: { k: v } }` |
| `component` | component output | `component: { name: http_request, with: { url: "https://..." } }` |
| `apiResponse` | HTTP response (or the result of a listener run) | `apiResponse: { success: true, response: { ... } }` |

Shipped components called through `component:`:

| Component | Inputs (`with:`) |
|---|---|
| `http_request` | `url`, `query`, `method`, `headers`, `data`, `timeout`, `retry`, `cache`, `tls`, `pages` (`true`: every page of a list; the output then has `data`, `count`, `pages`, `complete`, `stopped`) |
| `sql` | `connectionName` (from `databases:` in `workflow.yaml`, or `~/.kdeps/config.yaml`), `query`, `params` (a list, or a map for `:name`), `format`; a `SELECT` returns `{rowsAffected, columns, data}`, and with `format: row` the first row or `null` |
| `python` | `script` or `scriptFile`, `args`, `env`, `stdin` (large data, read from `sys.stdin`), `packages`, `timeout` |
| `exec` | `command`, `args`, `env`, `workingDir`, `timeout`, `failOnError` |
| `web_scraper` | `url` |
| `web_search` / `exa_search` | `query`, `limit`, `format` (`json`: a list of `{title, description, url}`) |
| `email_send` / `email_read` | `to`, `subject`, `text`, `html`, `attachments` / `unread`, `from`, `since`, `limit`, `mark_read`, `save_to` |
| `search_local` | `path`, `query`, `glob`, `limit` |
| `load_document` | `source` (a file, a folder or a web address), `type`, `columns`, `records`, `sections`, `password`, `chunkSize`; the output is JSON text: `fromJSON(output('load')).documents` (`notRead` for an archive or an email) |
| `site_read` | `url`, `include`, `exclude`, `limit`, `files`, `sections`; the output has `pages` (`url`, `title`, `text`), `notRead`, `tryAgain`, and `documents` with `sections: true` |
| `site_pages` / `site_check` | `url`, `include`, `exclude`, `limit`; `titles` / `outside`; the output has `pages` / `broken` (`url`, `text`, `status`, `why`, `on`) and `notChecked` |
| `table_query` | `files`, `query` (none: shows the tables and columns), `limit`; the output has `rows`, `columns`, `more`, `notes` |
| `file_server_list` | `path` (a folder or `orders/*.csv`), `recursive`, `min_age`, `limit`, `server`; the output has `files` (`path`, `name`, `size`, `modified`) and `folders` |
| `file_server_get` / `file_server_put` | `path`, `save_to`; the output has `paths`, `new`, `count` / `files`, `to`, `overwrite` |
| `file_server_move` / `file_server_delete` | `path`, `to` / `path`, `min_age` |
| `later_add` | `at` (`tomorrow 9:00`), `text`, `event`, `id`, `repeat`, `until`, `timezone`, `owner`; the output has `id`, `when` |
| `later_list` / `later_cancel` | `owner`; the output has `jobs` / `id`; the output has `cancelled` |
| `sheet_read` | `file_path` (also `.csv`), `sheet`, `columns`, `headerRow`, `offset`, `maxRows`; the output has `rows`, `columns`, `sheets`, `total` |
| `sheet_write` | `file_path`, `rows` or `cells`, `sheet`, `columns`, `append`, `key`, `headerRow` |
| `word_write` | `file_path`, `content` (Markdown, with pictures) or `template` and `values`; `notes` names a picture that is not in the file |
| `html_write` | `file_path`, `content` (Markdown), `title`, `lang`, `embed`; the output has `file_path`, `title`, `bytes`, `pictures`, `notes` |
| `chart_write` | `file_path` (`.png` or `.svg`), `type`, and `labels` with `series` or `values`, or `rows` with `x` and `y`; `title`, `stacked`, `horizontal`, `show_values`, `width`, `height`, `colors`, `min`, `max` |
| `pdf_write` | `file_path`, `content` (Markdown), `header`, `footer`, `logo`, `paper`, `landscape`, `size`, `font`; the output has `pages` and `notes` |
| `pdf_form_read` | `file_path`, `password`; the output has `fields` (`name`, `label`, `type`, `page`, `value`, `options`, `required`) |
| `pdf_form_fill` | `template`, `file_path`, `values` (by name or label), `flatten`; the output has `empty` (required fields with no value) and `notes` |
| `pdf_pages` | `file_path`, `sources` (a path, or `{file, pages, rotate, password}`), `stamp`, `footer`, `new_password`, `split_every`, `password`; the output has `pages`, and `files` with `split_every` |
| `archive_read` | `file_path` (an archive or a saved email), `extract_to`, `files` (patterns); the output has `files` (`name`, `size`), and `paths` with `extract_to` |
| `archive_write` | `file_path`, `sources` (a file, a folder, or `{file, name}`); the output has `files` (how many), `bytes`, `notes` |
| `data_read` | `file_path`, `path` (`orders[0].customer`, `orders[*].total`), `offset`, `limit`; the output has `value`, or `outline` for a large file |
| `data_write` | `file_path` (its end chooses the format), `data`, `append` (for `.jsonl`) |
| `image_read` | `file_path`; the output has `format`, `width`, `height`, `bytes`, and `taken`, `camera`, `place` when the file has them |
| `image_write` | `file_path`, `source`, `width`, `height`, `cover`, `max_bytes`, `quality`, `crop`, `rotate`, `flip`, `grayscale`, `format`; the copy has no date and place |
| `telegram_file` | `file_id`, `outputFile`; the output is the path of the saved file |
| `telegram_send_file` | `chat_id`, `file_path`, `caption`, `reply_to`, `as` (`photo` or `document`) |
| `slack_send_file` | `channel` (the ID), `file_path`, `comment`, `title`, `thread_ts`; the app needs the scope `files:write` |
| `discord_send_file` | `channel_id`, `file_path`, `content`, `reply_to`; at most 10 MB |
| `qr_write` | `file_path` (`.png` or `.svg`), `text` or `url`, `wifi`, `contact`, `email`, `phone`, `sms`, `geo`; `type` for a barcode (`code128`, `ean13`, ...), `size`, `level`; the output has `file_path`, `text`, `width`, `height` |
| `qr_read` | `file_path` (a picture); the output has `count` and `codes` (`type`, `text`, `kind`, `fields`); no code gives `count: 0` |
| `compare_files` | `old_path`, `new_path`, `by`, `key`, `ignore`, `format`; the output has `kind`, `same`, `added`, `removed`, `changed`, `changes`, and `diff` for text |
| `calendar_read` | `calendar`, `from`, `to`, `query`, `limit`, `timezone`; the output has `events` |
| `calendar_free` | `calendar`, `from`, `to`, `minutes`, `hours`, `weekdays`, `gap`, `step`, `limit`; the output has `slots` |
| `calendar_write` | `calendar`, `title`, `start`, `end` or `minutes`, `attendees`, `repeat`, `reminder`, `id`, `occurrence`, `cancel`, `if_free`, `invite`; the output has `done` (`added`, `busy`, ...) and `event` |
| `feed_read` | `url` (a feed, or a page that names one), `limit`, `headers`, `timeout`; the output has `items` |
| `embedding` | `operation` (`index`, `search`, `upsert`, `replace`, `delete`, ...), `text` or `documents`, `keep`, `source`, `collection`, `dbPath`, `limit` |
| `file` | `operation` (read, write, ...), `path`, `content`, `encoding` (`utf-8-sig` for a CSV that Excel opens) |
| `git` | `operation` (status, commit, ...), `workingDir`, `message`, `branch`, `create`, `staged` |
| `browser` | `url`, `actions` (click, fill, tab, download, screenshot, ...), `sessionId`, `engine`, `acceptDialogs`, `extract`; the output has the HTTP `status` |
| `browser_session` | `action` (open, list, close, replays), `sessionId`, `headless`, `viewport`, `record`, `idleTimeout` |
| `computer_use` | `task` (required), `provider`, `model`, `groundModel`, `maxSteps`, `outputDir` |
| `ocr_image` / `ocr_pdf` | `file`, `language`; `ocr_pdf` also `pages`, `password`, `dpi` |
| `transcribe_audio` | `file`, `backend`, `language`, `responseFormat` |
| `speak_text` / `speak_text_offline` | `text`, `voice`, `outputFile`; the output is the path of the sound file |
| `generate_image` | `prompt`, `size`, `quality`, `format`, `outputFile`; the output is the path of the picture |

For the full schema (chat groups, component inputs, onError), read
`references/resources.md`.

Optional per-resource fields: `description`, `category`,
`flow:` with `requires:`, `items:` (run once per list item; read
`{{ item }}`, `{{ item.field }}`, `get('index')`; `onError:` applies to each item), `parallel: true`
(the items run at the same time, and the step runs beside others), `loop:` (`while:` and
`maxIterations`, at least one of them, optional `every:`/`at:`; this repeats the resource, unlike
`chat.loop`, the agent loop in `references/resources.md`) and `onError:`,
`before:`/`after:` (expression lists run around the action), and
`validations:` (`methods`/`routes` gates, `headers`/`params` lists that limit
what `get()` reads, `required:` fields, `skip:` silent no-op conditions, `check:` + `error:` hard validation).
`kdeps new --template` accepts `agency`, `api-service` (the default, on PyBot),
`assistant`, `component`, `sql-agent`, `telegram-bot` and `whatsapp-bot`; another name is an error.
`kdeps model` (run in the project folder) shows the model of each chat step;
`kdeps model llama3.2` (or `ministral3`, `claude-sonnet-5-5`, `pybot`) changes
only the `name:`/`backend:` lines under `chat.model`. A cloud model also writes
`backend:` and prints the API key variable to set. In an agency folder it
changes every agent.
For a local model, it warns when free disk or RAM is too small.
`kdeps model llama3.2 --plan` shows the change and that check, and writes nothing.

### LLM tools in a chat resource

```yaml
chat:
  context:
    prompt: "Research {{ get('q') }} and summarize."
  tools:
    components:       # opt-in: expose components as function-calling tools
      - web_scraper   # kdeps' own install on first use; an unknown name fails validate
      - web_search
```

To let the model call your own steps, MCP servers or A2A agents, use
`tools.list` (see `references/resources.md`).

### Multi-turn chat (conversation history)

Pass runtime history as role-tagged messages via `messages:` (kdeps from
2026-06-12 or later) — do not splice a transcript string into the prompt:

```yaml
chat:
  model:
    name: llama3.2:1b
  context:
    messages: "{{ get('history') }}"  # [{role: user, content: ...}, ...] from the request body
    scenario:
      - role: system
        prompt: You are a helpful, concise assistant.
    prompt: "{{ get('q') }}"
```

The client sends `{"q": "...", "history": [{"role":"user","content":"..."},
{"role":"assistant","content":"..."}]}` and replays the transcript each turn.

To let kdeps keep the conversation instead, use the agent loop with no tools.
Each browser gets its own conversation through the session cookie:

```yaml
chat:
  model:
    name: llama3.2:1b
  context:
    prompt: "{{ get('message') }}"
    scenario:
      - role: system
        prompt: You are a helpful, concise assistant.
  loop:
    tools: none                          # talk only: the model gets no tools
    session: "{{ info('sessionId') }}"   # one stored conversation per browser
```

Set `messages:` or `loop.session`, not both. On a `public: true` route, never
use `loop: true` or a `loop:` with no `tools:`: any visitor could have the
model run `bash_exec`. `kdeps validate` and `kdeps run` warn about it. See
`tests/fixtures/workflows/chat-memory/`.

### Stream the reply to the caller

Set `model.streaming: true` and send the request with
`Accept: text/event-stream`. Events, the browser code and the limits are in
`references/resources.md`.

### Browser UI in front of the API

Add `webServer` next to `apiServer` in the same workflow. Web routes are
public (no bearer token — browser navigations cannot send one); API routes
stay authenticated. With a distinct `webServer.portNum` the UI gets its own
listener; with the same/omitted port both share the API port. CORS preflights
are answered before auth, so cross-origin `fetch` with `Authorization` also
works. Requires kdeps from 2026-06-12 or later; details and the proxy
`headers:` option in `references/workflow-settings.md`. See
`tests/fixtures/workflows/api-web/`.

### Workflow input

Declare how the workflow receives data via `deploy.input`. Valid sources:
`api`, `file`, `interactive`, and the default messages `skill:<name>` and
`github:<user/repo>`. `deploy.input.listen` adds listeners: webhooks,
schedules, polls, folders, files, websockets, and chat services. There is no `bot`
source and no `botReply` (removed in v3.6.0): a chat bot is a listener plus a
connector reply (start with `kdeps new my-bot --template telegram-bot`). For the full schema, run control (approve, cancel, replay)
and MCP serving, read `references/workflow-input.md`.

| Input | Use case |
|---|---|
| `api` | HTTP requests to `apiServer` routes (default when `apiServer` is set) |
| `file` | Single-shot: `--file`, stdin, or `KDEPS_FILE_PATH` |
| `interactive` | A prompt: each line is one run |
| `skill:<name>`, `github:<user/repo/path@ref>` | That skill or GitHub text is `input('message')` of a run that has no message |
| `listen:` | `webhook`, `schedule`, `poll` (with `watch:` a run only for what is new or changed), `folder` (a run for each new or changed file), `file`, `fifo`, `websocket`, or `listener: telegram_updates` (also `slack_events`, `discord_gateway`, `whatsapp_webhook`, `browser_cdp`) |

```yaml
# File input — runs once and exits
deploy:
  input:
    sources: [file]
    file:
      path: ""
# Resources read get('filePath') and get('fileContent')
# stdout has only the result, so it pipes: kdeps run . --file notes.txt | jq .summary
```

```yaml
# Telegram bot - a listener, and a step that replies with the connector
deploy:
  input:
    listen:
      - listener: telegram_updates      # token: TELEGRAM_BOT_TOKEN or vault telegram_bot_token
        key: '{{get .event "message" "chat" "id"}}'   # one chat in order, others in parallel
# resources/reply.yaml: component: {name: telegram_post, with: {path: sendMessage, body: {...}}}
# Memory, messages with no text, and a test with no token: references/workflow-input.md
```

```yaml
# Component-only sub-workflow (no HTTP server)
deploy:
  input:
    sources: [api]
  runtime:
    pythonVersion: "3.12"
# Invoked via component: from a parent workflow; inputs via with:
```

See `tests/fixtures/workflows/file-input/`,
`tests/fixtures/workflows/component-input/` (api-only sub-workflow),
`tests/fixtures/workflows/component-caller/` (parent + local component),
`tests/fixtures/workflows/llm-repl/` (`kdeps run --interactive` / stdin REPL),
`tests/fixtures/workflows/session/` (session storage),
`tests/fixtures/workflows/chat-memory/` (chat that remembers and streams),
`tests/fixtures/workflows/chat-tools/` (a model that calls a step, with evals),
`tests/fixtures/workflows/control-flow/` (`items:` + `before:`),
`tests/fixtures/workflows/error-answers/` (status codes, fallbacks, failed commands),
`tests/fixtures/workflows/listen-bot/` (Telegram bot with memory, and evals with `event:`),
`tests/fixtures/workflows/web-app/` (path parameters, form rules, login and logout, `spa: true`),
`tests/fixtures/workflows/file-answer/` (a file as the answer),
`tests/fixtures/workflows/env-templates/` (`{{ env.X }}`, `{% for %}`, a component with its own files),
`tests/fixtures/workflows/store-data/` (`databases:`, `format: row`, a 404, a 409, a CSV report),
`tests/fixtures/workflows/documents/` (an Excel, a Word and a PDF file, and a booking in a calendar),
`tests/fixtures/workflows/tables/` (`table_query`, a letter for each row, `file_server_put`, working days),
`tests/fixtures/workflows/later/` (`later_add`, a `later:` listener, `schedule.at`),
`tests/fixtures/workflows/website/` (`site_read` into a search index, a `background: true` route),
`tests/fixtures/workflows/watch/` (`poll.watch`, a `folder:` listener, `'saved'`, evals with `saved:`),
`tests/fixtures/workflows/own-connector/` (`tool.yaml`, `evals/`, `then:`, `fail:`), and
`tests/fixtures/workflows/webhook-approval/` (webhook, `approval:`, retry backoff).

## Creating a component

`kdeps new my-tool --template component` scaffolds one (one input, one chat):
under `components/my-tool/` when run inside a workflow, else in `my-tool/`.

**Local use** — auto-discovered from `components/` next to a workflow; no
registration in `workflow.yaml` needed:

```
my-workflow/
|-- workflow.yaml
`-- components/
    `-- greeter/
        |-- component.yaml
        `-- .env              # optional; auto-loaded lowest-priority env vars
```

Put the component's steps in the `resources:` list of `component.yaml`, or one
per file in a `resources/` folder beside it. A call runs the inline steps first,
then the files by name; a step with `requires:` runs after the ones it names.

A component can bring its own files, and its own `components/` folder with the
components that it calls:

```yaml
# components/price/component.yaml (part), next to scripts/price.py and data/rates.csv
setup:
  commands:
    - 'test -f "$COMPONENT_DIR/data/rates.csv"'   # setup and teardown: the variable, no {{ }}
resources:
  - actionId: rates
    component:
      name: python
      with:
        scriptFile: scripts/price.py              # also found in the component's folder
        args: ["{{ componentDir() }}/data/rates.csv", "{{ input('item') }}"]
```

`scriptFile`, `file()` and the files of a chat look in the working directory, the
project, then the component. A command starts in the working directory, so give it a
full path with `componentDir()`. See `tests/fixtures/workflows/env-templates/`.

**Registry distribution** — the component directory is the package root:

```
greeter/
|-- kdeps.pkg.yaml
|-- component.yaml
|-- .env              # optional
`-- README.md         # optional
```

`kdeps.pkg.yaml` for a standalone component (optional):

```yaml
name: greeter
version: "1.0.0"
type: component
description: "A greeting component"
license: Apache-2.0
tags: [greeting]
```

`component.yaml`:

```yaml
apiVersion: kdeps.io/v1
kind: Component
metadata:
  name: greeter               # unique within the workflow
  version: "1.0.0"
  description: "A greeting component"
  targetActionId: greet       # the resource whose output the call returns; default: the last one that ran
setup:                        # runs once, before the first call; again at the next call if it failed
  pythonPackages: [requests]  # installed via uv pip install
  osPackages: []              # apk / apt-get / brew, auto-detected
  commands: []                # shell commands after installs; non-zero exit = error
teardown:
  commands: []                # best-effort, runs after every invocation
interface:
  inputs:                     # the public contract; types: string, integer, number, boolean, array, object
    - name: message
      type: string
      required: true
      description: "Greeting message"
    - name: recipient
      type: string
      required: false
      default: "World"
  # requireOneOf:             # optional: a call must set one input of each group
  #   - [message, messageFile]
resources:
  - actionId: greet           # prefix with component name to avoid collisions
    name: Greet
    apiResponse:
      response:
        text: "{{ input('message') }}, {{ input('recipient') }}!"
evals:                        # kdeps test components/greeter
  - name: greets by name
    input: {message: Hello, recipient: Ada}       # the with: values
    assert:
      body: {contains: "Hello, Ada!"}
```

Inside component resources, read caller `with:` values via
`get('<componentName>.<input>')` or `input('<input>')`, not `get('<input>')`. An
input that the caller left out has its default or no value; a request field of the
same name does not fill it (see `references/expressions.md`).

Calling it from a workflow resource:

```yaml
actionId: main
name: Call Greeter
component:
  name: greeter
  with:                       # validated against interface.inputs
    message: "Hello"
    recipient: "KDeps"
```

- Result is read via `output('main')` (the **caller's** actionId). When the component
  ends in an `apiResponse`, the values of `response:` are under `.data`:
  `output('main').data.text`.
- A resource that fails, or an `apiResponse` with `success: false`, fails the calling
  step with its message and `statusCode`; `flow.onError` on that step goes on.
- Values get the declared type: lists and maps stay lists and maps, and JSON text for
  an `array` or `object` input becomes one.
- A call with a `version:` that is not the component's is an error in `kdeps validate`.
- Missing required input = error. Unknown key in `with:` = warning, ignored.
  Omitted optional input = default applied.
- The same component can be called from multiple resources; inputs are scoped
  per caller actionId.
- Env vars resolve as `{COMPONENT_NAME_UPPER}_{VAR}` first, then plain `{VAR}`,
  then the component's `.env` file.

Package and publish:

```bash
kdeps validate components/greeter           # this component alone: input names, types, targetActionId
kdeps build --to package ./components/greeter  # -> greeter-1.0.0.komponent
kdeps verify ./components/greeter          # LLM-agnostic check (no hardcoded secrets)
kdeps install <package>                     # install a registry component
```

To publish: tag a release, run `kdeps publish OWNER/REPO@v1.0.0`, and
open a PR to `github.com/kdeps/registry` with the printed formula. Full steps in `references/registry.md`.

## Creating an agency

Structure:

```
my-agency/
|-- kdeps.pkg.yaml
|-- agency.yaml
`-- agents/
    |-- greeter/
    |   |-- workflow.yaml     # entry-point agent
    |   `-- resources/
    `-- responder/
        |-- workflow.yaml
        `-- resources/
```

`kdeps.pkg.yaml`:

```yaml
name: my-agency
version: "1.0.0"
type: agency
description: "A multi-agent pipeline"
license: Apache-2.0
tags: [agency, multi-agent]
```

`agency.yaml`:

```yaml
apiVersion: kdeps.io/v1
kind: Agency

metadata:
  name: my-agency
  version: "1.0.0"
  description: "A multi-agent pipeline"
  targetAgentId: greeter-agent   # matches metadata.name in an agent's workflow.yaml;
                                 # omit to use the first discovered agent

# Optional. Omit to auto-discover all agents/**/workflow.yaml and agents/*.kdeps.
# With a list, an agent that is not in it cannot be called.
agents:
  - agents/greeter
  - agents/responder
```

Each agent is a complete, standalone workflow (own `workflow.yaml`, own
resources, own `deploy:` block). Only the entry-point agent needs an `apiServer`;
an internal agent can do with this, or with no `deploy:` at all:

```yaml
deploy:
  runtime:
    timezone: "UTC"
```

Internal agents are called via the `agent:` resource:

```yaml
# inside the entry-point agent's resources/
actionId: delegate
name: Delegate to Responder
agent:
  name: responder-agent          # metadata.name of the target agent
  params:
    text: "{{ get('body') }}"    # readable as get('text') inside the target
```

The caller reads the target's `apiResponse.response` via `output('delegate')`
or `get('delegate')`. When the target answers `success: false`, the step fails
with its message and `statusCode`; use `flow.onError` to go on. `name:` can be an
expression, so a chat can select the agent: `name: "{{ get('classify') }}"`.

`kdeps validate my-agency/` checks each agent and the calls between them: a name
that no agent has, or two agents with one name, is an error. `kdeps run` prepares
every agent before the server is ready, and its flags apply to the entry agent.

The agents share one process:

- `.env`: the file next to `agency.yaml`, then the `.env` of each agent. The first value wins.
- `components/` next to `agency.yaml`: every agent can call them. An agent's own come first.
- `events/`, `harness/`, `actions/`, `presets/`: next to `agency.yaml` or in the entry
  agent. In another agent they have no effect, with a warning.

Run, package, and publish:

```bash
kdeps run my-agency/                       # or my-agency/agency.yaml
kdeps run my-agency/ --plan                # the server, models and packages of every agent; starts nothing
kdeps test my-agency/                      # the evals of every agent
kdeps run my-agency/agents/greeter         # one agent; it can still call the others
kdeps verify my-agency/                      # LLM-agnostic check
kdeps build --to package my-agency/        # -> my-agency-1.0.0.kagency
kdeps build my-agency/ --tag my-agency:latest           # Docker image
kdeps build --to iso my-agency/            # bootable ISO
kdeps build --to k8s my-agency/            # Kubernetes manifests
kdeps build --to binary my-agency-1.0.0.kagency --output dist/   # single binary
kdeps build --to binary my-agency-1.0.0.kagency --include-models  # binary + embedded
                                           # llamafiles: runs fully offline (~1.1 GB/model)
                                           # PyBot is not bundled: run kdeps model llama3.2 first
```

Publish to kdeps.io: `references/registry.md`.

## Verify before finishing

Always validate, verify registry readiness, then run:

```bash
kdeps validate .                 # exit 1 = validation error; run from package root
kdeps verify .                   # exit 1 = a key in any text file, or a .env that git would publish;
                                 # WARN = review model names (also: the only model is pybot)
export KDEPS_API_AUTH_TOKEN=dev-token   # required whenever apiServer is set
kdeps run                        # no path = the workflow in the current folder
```

To publish with a license and tags, add `kdeps.pkg.yaml`
(`scripts/scaffold-pkg.sh .` writes one from the metadata).
For publishing steps, read `references/registry.md`.

Inline evals in `workflow.yaml` (HTTP assertions against the workflow's
router, plus optional `judges:`, `repeat:` and pass-rate `threshold:`):

```yaml
evals:
  - name: greet returns 200
    request:
      method: GET
      path: /api/v1/greet
      query:
        name: test
    assert:
      status: 200
```

```bash
kdeps test                       # in-process, no port bound: exit 0 = all pass, 1 = failure
```

`kdeps test` needs no `KDEPS_API_AUTH_TOKEN`: it makes a token for the run.
A case can give any step a fixed output with `mock:` (actionId -> value): a
chat step calls no model, and any other step (component, HTTP, script) does not
run. A mocked chat reply is still checked against `harness.output.schema`, so
a case can test a reply that breaks the schema. A mock names a step of the
workflow under test: the entry agent of an agency mocks its `agent:` steps, not
the chat steps inside the other agents. A case that meets an `approval:` answers it with `approve: true|false`;
`assert.approvals` lists the approval names asked (`[]`: none):

```yaml
evals:
  - name: answers a question
    request:
      method: POST
      path: /api/v1/chat
      body: {q: "Hello!"}
    mock:
      llm: "Hi there!"             # the chat step's actionId; an object reply is sent as JSON
    assert:
      status: 200
  - name: a person approves the send
    request: {method: POST, path: /api/v1/chat, body: {q: "Email Bob"}}
    mock: {llm: "Sent.", send: {ok: true}}   # send: a component step, not run
    approve: true
    assert:
      status: 200
      approvals: [send-email]
  - name: a caller with a priority gets no model call
    request: {method: POST, path: /api/v1/tickets, body: {subject: "Hi", priority: high}}
    assert:
      status: 200
      steps:
        classify: {ran: false}               # also: with: {...} of a component, prompt: "text"
      body:
        jsonPath:                            # a path with [0] needs quotes in the {...} form
          - {path: $.data.priority, equals: high}      # also contains:, matches: '^[0-9]+$'
          - {path: '$.data.items[0].sku', equals: A1}
```

`kdeps test` starts no model only when each case that expects an answer (not `/health`, not
a status of 400 or higher) gives every chat step a `mock:`, a `fail:` or
`assert.steps.ID.ran: false`. A `skip:` line alone does not tell it: a case with none of the
three starts the model first (PyBot is a download). `steps.ID.prompt` compares the
`prompt:` only, not the `scenario:` messages. An `apiResponse` with `success: false` in an
`input:` case is an answer, not an error: check it with `body`. The `rateLimit` of the
project counts the cases: a `burst` under the number of cases gives `429`.

`fail:` makes a step fail (actionId -> error text), to test its `onError`. `then:`
sends more requests as the same client, with its cookies:

```yaml
  - name: a login opens the profile
    request: {method: POST, path: /login, body: {name: ann}}
    assert: {status: 200}
    fail: {audit: "connection refused"}      # this step has an onError with a fallback
    then:
      - request: {path: /profile}
        assert: {status: 200, body: {contains: ann}}
```

A workflow with no route (`sources: [interactive]`, an agent that other agents call)
and a component take `input:` in place of `request:`; `assert.error` is the text of an
expected failure:

```yaml
  - name: lists the files
    input: {message: "Which files are here?"}
    mock:
      assistant:                             # a chat with loop: runs these tools for real
        toolCalls: [{name: list_files, arguments: {path: "."}}]
        reply: "Here is the list."
    assert:
      steps: {assistant: {prompt: "Which files"}}   # text in the prompt that the chat got
      body: {contains: "Here is the list."}
```

Cases can also be files in an `evals/` folder, each a list of cases. A case that checks
no status, header or body fails on a status of 400 or more.

```bash
kdeps test --run login                   # only the cases with this text in the name
kdeps test --junit results.xml           # a report for CI
kdeps test components/greeter            # the evals of a component
kdeps test agents/                       # every project below this folder
```

`env:` sets variables for one case, over the shell and `.env`: `env: {STOCK_URL: "http://127.0.0.1:9999"}`.

To test a listener workflow with no account and no token, give the case an
`event:` in place of `request:`. `assert.steps` looks at steps, for an event and
for a request: `ran:`, and `with:`, the values that a component got:

```yaml
  - name: answers a message in its chat
    event: {message: {chat: {id: 42}, text: "Hello!"}}   # listener: ID when there are more
    mock: {answer: "Hi there!", reply: {ok: true}}
    assert:
      steps:
        reply: {with: {body: {chat_id: 42, text: "Hi there!"}}}
  - name: skips a photo
    event: {message: {chat: {id: 42}, photo: []}}
    assert:
      steps: {reply: {ran: false}}
```

`request.files:` uploads files as a form: `files: {file: data/invoice.png}`; `body:`
then has the other form fields. `rawBody:` sends a text as it is, such as XML or bad JSON.

To test a chat's tools with no model, let the mock call them. Each call runs the
real tool step; a call that fails fails the step:

```yaml
    mock:
      llm:
        toolCalls:
          - name: calculate                      # in tools.list or tools.components
            arguments: {expression: "sqrt(144)"}
        reply: "It is 12."                       # optional; else the last tool result
```

`result:` next to `arguments:` is what the tool returns, and the tool does not run. A
`subagent` call always needs one, because a test has no model.

The databases of `databases:` are new and empty in each run of `kdeps test`, with the
setup files run on them; the cases share them in order. A `sql_connections` entry is
the real database, also in a test.

Run the skill's fixture suite (requires `kdeps` on PATH; `--run` also `uv`):

```bash
./tests/validate.sh          # validate, kdeps.pkg.yaml presence, verify, package, install
./tests/validate.sh --run    # adds HTTP, file, component, and agency smokes
```

Use `--debug` to troubleshoot. `kdeps doctor` checks this computer: disk,
RAM, the default port, `python3` and PyBot, and the network. Each check that
fails prints one fix command. When `kdeps run` cannot start a model, it tells
you to run `kdeps doctor`. Behind the proxy of a company, set `network.proxy` and
`network.ca_file`: see "Company network" in `references/workflow-settings.md`.
It prints only what needs attention; `--verbose` lists every check. `kdeps doctor .` also connects to each MCP server and A2A agent that a chat tool
names, checks that each tool or skill the workflow calls is there, and names each
variable that is not set. `--instrument=<name>`
(or `--instrument=auto`) records a run in `~/.kdeps/instrument/` for a model
to debug, including what each step got and returned. Step log lines carry the
request id and duration; `KDEPS_LOG_FORMAT=json` makes every line JSON. A
failed step answers 500 `INTERNAL_ERROR` with a message that names the step
and the kind of failure.

## Work in a team, and look after the data

```bash
kdeps env --example > .env.example       # the name of every variable the project reads, no values: commit it
kdeps run --env-file .env.staging        # in place of .env; also test, validate, env, doctor (KDEPS_ENV_FILE)
kdeps later                              # the reminders and jobs that wait; later cancel ID, later run ID
kdeps usage --since today --by step      # tokens and cost; also --by agent, model, client, day; --format json
kdeps clean                              # what kdeps keeps on this computer; removes only what you name
kdeps clean models --dry-run             # chats, sessions, values, listeners, browser, logs and usage do not come back
kdeps backup --encrypt                   # settings, secrets, installed agents, notes, chats; not the projects
kdeps restore FILE --dry-run
kdeps forget ann@example.com --dry-run   # what kdeps keeps with this text; without --dry-run it deletes
kdeps knowledge move shop                # after you move or rename the folder of the project shop
```

- `kdeps: ">=3.47.0"` at the top of `workflow.yaml` makes an older kdeps, from v3.43.0 on, stop
  with a clear message. A kdeps before v3.43.0 ignores the line.
- A backup with no `--encrypt` holds the API keys as plain text.
- Never run `kdeps clean` with a name, `kdeps forget` or `kdeps restore` without `--dry-run`
  for a user who did not ask for it: deleted chats do not come back.
- Personal data, hosts, tokens and cost: `references/workflow-settings.md`.

## Common mistakes to avoid

- Putting two primary actions in one resource (the validator rejects it;
  only `apiResponse:` may accompany a primary action).
- Putting multiple resources in one file with `---` separators (only the
  first document is loaded).
- Putting component `name`/`version`/`targetActionId` at the top level of
  `component.yaml` (they belong under `metadata:`).
- Using `{{ inputs.x }}` inside component resources (use `get('<component>.<input>')`
  or `input('x')`).
- Writing a text template with no quotes: `description: {{ env.ABOUT }}` breaks on a `:` in
  the value. Write `"{{ env.ABOUT }}"`; only numbers go without quotes.
- Reading a file of a component in a command with a relative path: it starts in the folder
  where kdeps runs. Use `componentDir()`.
- Using Jinja2 `{% for %}` over runtime values like `output('id').results` (use
  expression helpers or the `python` component instead).
- Using `input('filePath')` for file input source (use `get('filePath')` /
  `get('fileContent')` — see `references/workflow-input.md`).
- Writing `items: ["{{ get('rows') }}"]` with `onError.action: continue` and
  reading the result as the fallback alone: the step returns the full list, with
  the fallback in the place of each failed item.
- Reading the startup text of a one-time run from stdout: it is on stderr.
- Writing keys of an old kdeps (`settings:`, `requires:` outside `flow:`, `chat.prompt`): run
  `kdeps validate --fix`.
- Putting credentials, DSNs, or API keys in `workflow.yaml` (they belong in
  `~/.kdeps/config.yaml`).
- Pasting `{{ get(...) }}` into a `python` `script:` or an `exec` `command:`
  (a quote breaks it and a caller can inject code; pass it in `env:` and read
  the environment variable).
- Forgetting `targetActionId`, or pointing it at a step that is not the
  `apiResponse` resource in a workflow with an API.
- Giving a component a `deploy:` or `settings:` block (not allowed).
- Listing transitive dependencies in `requires:` (direct only).
- Forgetting `KDEPS_API_AUTH_TOKEN` when `apiServer` is configured -- kdeps
  refuses to start without it.
- Writing `gt`, `notIn`, `is string` or the bare name of a request field (`q != ''`) in an
  expression: the workflow does not start. Write `>`, `not in`, `type(x) == 'string'` and
  `get('q')`. Only a value that a step stored with `set('name', ...)` reads by its name.
- Expecting `??` to replace an empty text: it replaces only a missing value. Use
  `default(get('q'), 'x')` for both.
- Reading in `check:` a value that `before:` of the same step sets: checks run
  first. Test the request value, or set it in an earlier step.
- Putting instructions in a `role: assistant` message of `scenario:`: the model reads it
  as its own earlier answer. Use `role: system`.
- Sending a scanned PDF, a sound file, or a HEIC or AVIF photo in `context.files`: the step
  fails. A chat takes images (JPEG, PNG, GIF, WebP, BMP, TIFF), text files, PDF and Office
  files with text, zip and tar archives, and saved emails. Read a scan with `ocr_pdf`.
- Shrinking or turning a photo for a chat with Python: a chat turns a sideways photo
  upright and makes a picture over 3.7 MB or 8000 pixels smaller itself. Use `image_write`
  to pay for fewer pixels, or to take the date and place of a photo away.
- Writing Python to change Markdown into HTML, to read a table of an answer, or to draw a
  chart: use `toHTML`, `toMarkdown`, `fromMarkdown` and `chart()` (`references/expressions.md`).
- Sending the Markdown of a model as the text of an email, or putting it in a page as it
  is: an email program shows the stars. Send `html: "{{ toHTML(get('llm').message.content) }}"`.
- Putting the HTML of `toHTML` in a page when the text came from a model that read a web
  page or a file: it has no scripts, but a browser loads its pictures. The page of a new
  project shows the Markdown of an answer safely by itself.
- Calculating with a cell of `fromMarkdown(...).tables`: every value is a text (`float(.Sales)`).
- Reading a page with `web_scraper` for an index or a summary: `load_document` with the
  address gives its text under its headings, with no menu. For more pages: `site_read`.
- Filling a search index again with `index` or `upsert`: the old text of a changed page stays.
  Use `operation: replace` with `documents:`, and `keep:` for the pages that did not answer.
- Expecting the text of `htmlText` or of a loaded `.html` file to be as in v3.44.0:
  `htmlText` has a line for each heading, paragraph and row now, `load_document` gives
  Markdown for an `.html` file, and the front matter of a `.md` file is in `metadata`.
- Showing a chart in a page with `<img src="/api/v1/chart">` on a route with a token: a
  browser sends none for a picture. Make that route `public: true`, only for a chart that
  everyone may see.
- A PNG chart with Chinese, Japanese or Arabic text: the letters are missing. Use `.svg`.
- Sending a file to a chat with `telegram_post`, `slack_post` or `discord_post`: they send
  text. Use `telegram_send_file`, `slack_send_file` (scope `files:write`) or `discord_send_file`.
- Writing Python for a QR code, a diff, a pattern, a hash, a token, a web address, a price, a
  phone number, a distance, a statistic, working days, opening hours, or to join, total or
  pivot two tables: `references/expressions.md` has a function for each.
- Letting a model count days or add up rows: use `addWorkingDays` and `workingDays`, or give
  it the tool `table_query`.
- Holding a request open for a run of minutes: the browser or a proxy closes it. Put
  `background: true` on the route (`references/workflow-settings.md`).
- Building a reminder with a saved list and a schedule each minute: use `later_add`.
- `get('limit') || 10` when 0 or false is a good answer: `||` and `or` give the other side for
  0, false and an empty text. `??` and `default()` keep 0 and false.
- Trying `email_send` on real people: `EMAIL_SAVE_TO=out/emails kdeps run` writes `.eml` files
  and sends nothing.
- Writing a workflow as for v3.45.0 where newer releases differ: `where(rows, 'city', 'Oslo')` gives
  only the rows of Oslo (it gave all rows), `type: email` refuses `ann@example` and
  `Ann <ann@example.com>`, `3 / 0` stops the step with an error, `0.1 + 0.2` is `0.3`, and
  `max('3', '20')` is 20.
- A loop of `http_request` steps for the pages of an API list: write `pages: true`, and test
  `get('id').complete` before you use the list as the whole list.
- A line of `before:` with `{key: value}` and no quotes around the line (`- set('t', jwt({sub:
  'x'}, k))`): YAML reads the `: `. Put the whole line in quotes, or under `- |`.
- A pattern with `\d` in YAML double quotes: write it in single quotes (`'\d+'`), in a `|`
  block, or as `\\d` inside double quotes.
- Giving a `python` step the rows of a `sql` step in `args:` or `env:`: over about 128 KB the
  step stops with `argument list too long`. Use `stdin:` and read `sys.stdin`.
- Giving `subagents.tools: all` to a chat that reads text you do not control: each subagent
  can then change files and run commands. A copy of the repository is not a sandbox.
- Reading a JSON lines file with `fromJSON`: it gives nothing. Use `fromJSONL`.
- Calculating with a value of `fromXML`: every value is a text. Write `float(.Amount)`.
- Expecting a list from `fromXML` for an element that is there once: name it in
  `{lists: ['InvoiceLine']}`.
- Trusting the text of a saved email or of a file in a zip: it comes from other people.
  Say in the prompt that it is data, and limit the tools of the agent.
- Searching the text of a PDF with a pattern from before v3.43.2: a table is Markdown now,
  and a wide gap in a line is a tab.
- Writing a route as `/users/{id}`: write `/users/:id` and read it with `get('id')`.
- Logging a person in with `set('user', ..., 'session')` alone: call `renewSession()` first,
  or a session ID that somebody planted before the login stays valid.
- Building the path of `apiResponse: file:` from request data with no folder before it: write
  `file: "out/{{ get('name') }}"`, and only files of `out/` can leave.
- Building a URL with request data (`url: "...?q={{ get('q') }}"`): put the values
  in `query:`, which encodes them.
- Leaving a `kdeps validate` warning such as `resource.restrictToRoutes moved
  to resource.validations.routes`: kdeps ignores the old key, so move it (`--fix` does).
- Setting `llm.base_url` and calling another `backend:` in a chat: that chat goes to the
  provider's own address. Give the model an entry with a `base_url` in `llm.models`.
- Using dot-notation prose instead of actual YAML when explaining config to
  the user.
- Putting `kdeps.pkg.yaml` in a parent workflow when publishing a standalone
  component (belongs next to `component.yaml`).
- Using `type: agent` in `kdeps.pkg.yaml` (use `type: workflow`).
- Version mismatch between `kdeps.pkg.yaml` and `metadata.version`.
- Splicing a chat transcript string into `prompt:` instead of using
  `messages:` (loses role structure; invites prompt injection via fake
  `Assistant:` lines).
- Counting or remembering across requests with `set('n', ...)`: it lasts for one
  request. Write and read it with `'session'`.
- Remembering with `'session'` in a schedule, a poll or a folder listener: each of their
  runs is a new visitor. Write and read it with `'saved'` (`get('last', 'saved', 0)`).
- Misspelling a storage name (`set('a', 1, 'sesion')`): the run stops; `kdeps validate` finds it.
- Building a "did it change?" check by hand around a `poll:`: use `poll.watch`.
- Using `pdf_form_fill` on a form for a pen (no fields) or an XFA form: it gives an error.
  Make a new PDF with `pdf_write`. kdeps does not calculate or sign a form.
- Expecting a time after a YAML date without quotes: `from: 2027-01-04` is the text
  `2027-01-04` now, not `2027-01-04T00:00:00Z`.
- Giving a chat with visitors `calendar_read`: it shows the titles and descriptions of the
  events. Give it only `calendar_free`.
- Sending an invitation with `email_send` for a calendar on iCloud: such a server sends
  the invitations to `attendees` itself.
- Expecting `sheet_write` to calculate a formula: Excel does when it opens the file. A
  formula is `{formula: "SUM(B2:B9)"}`; text that starts with `=` stays text.
- Using `pdf_write` for Arabic, Hebrew or Indic text: it gives an error. Use `word_write`.
- Reading a tool's arguments in a step after the chat: they last for one tool
  call. Read the tool's result, `get('toolActionId')`.
- Leaving a served method or route out of the target step's `validations`: the
  caller gets a 405 or 404 (`kdeps validate` warns). Put the filter on a branch:
  the target step requires every branch and takes the one that ran, for example
  `output('added') ?? output('listed')` (a branch that did not run gives `null`).
- Reading a component input with `get('x')`: it finds nothing. Use `input('x')`.
- Turning on `loop.memory` in a public chat: all callers share one memory. Use
  `loop.session` there.
- Leaving a payment step without its own `onError: {action: fail}` on a computer whose
  `config.yaml` sets `resource_defaults.onError: {action: retry}`: it can run twice.
- Reading a request param with `get()` when an earlier `set()` or a session
  key has the same name — memory/session win over the body. Use a distinct
  key or `input('name')` for strictly-request data.
- Reading a step that can be skipped (`skip:`, or `methods:`/`routes:` that leave out
  some requests) with `get('step')`: when the step did not run, `get` gives the request
  field named `step`, so a caller sets the result. Write `output('step')` (`null` when
  the step did not run; `output('step')?.field ?? default` for a field). `kdeps validate`
  warns.
- The same hole in other words: `get('step', {})` (the default comes only after the
  request), the name alone (`step?.field` reads what `get('step')` reads), and
  `get('find')` in `after:` of the step `find` itself (no output when a `format: row`
  query finds no row). Write `output('step')` in each case.
- Reading a value that only a skippable step stores (`set('code', 404)` in a step with
  `skip:` or of another route) with `get('code')`: when no step stored it, `?code=...`
  from the request is read. Write `get('code', 'memory')`.
- Writing `output('llm')` with no `{{ }}` in a response: the caller gets that text itself.
  Write `"{{ output('llm') }}"`; `kdeps validate` warns. Only a bare `get(...)` is read as an
  expression there, so `answer: get('llm').message.content` works for a step that always runs.
- Reading a request field that `rules:` checked with a plain `get('priority')` in `skip:` or a
  later step: the rules check the query and the body, but `get()` also gives a header named
  `priority`, which no rule saw. Write `get('priority', 'param')` (query and body only).
- A line of `before:` or `skip:` with `? ... : ...` and no quotes around the line: YAML reads
  the `: `. Put the whole line in double quotes.
- Reading `maxRetries: 3` as 3 retries: it is 3 attempts in total, so 2 retries. "Try again 3
  times" is `maxRetries: 4`. The `retry.maxAttempts` of `http_request` counts the same way.
- Using `error.message` of a failed `agent:` step as the text for the caller: it starts with
  `agent NAME: [CODE]`. Read `error.details.response.message` (the `response:` of the agent).
- Reading a file that is not in the project with `file('faq.txt')`: the step stops with
  `file not found` when it runs, while an eval that mocks the step still passes. A path
  starts at the folder of `workflow.yaml` (in an agency, at the folder of that agent).
  Create the file in the same change as the step. Releases after 3.47.0 warn in
  `kdeps validate` (`file('faq.txt') reads a file that is not in the project`); there is
  no warning for a pattern (`file('*.pdf')`), a path from an expression, or a path that
  another step names.
- Publishing a package whose only model is `pybot`: who installs it gets the fixed
  answers of PyBot until they run `kdeps model NAME`. Run `kdeps model NAME` before
  `kdeps publish`, or say in the README that the package ships with PyBot. Releases after
  3.47.0 warn in `kdeps verify`; the warning does not stop a publish.
- Counting on the order of two GET requests: steps that only read overlap. Name the
  first in `flow.requires` of the second when the order matters.
- Using `flow.parallel` for a list that adds up a total with `set()`: an item does not
  see what another item saved.
- Setting `model.cache` when the answer differs for each caller but the prompt does not:
  all callers share the answers.
- Turning off a certificate check (`insecureSkipVerify`, `curl -k`) because a company proxy
  opens HTTPS connections: set `network.ca_file`.
- Reading `docker/image has no ...Dockerfile.tmpl` as a fault of the project: it is kdeps
  v3.43.0 or v3.43.1. Upgrade (`kdeps upgrade --self`), or run `kdeps install docker/image` first.
- Taking `allowedHosts` for a sandbox: `python`, `exec` and `bash_exec` make their own
  connections. Use a firewall for them.
- Expecting `guardrails.mask` to find names: it knows forms (email, phone, IBAN). Give names in `words:`.
- Setting `deploy.limits.cost` with no `llm.prices` for a cloud model: each call fails.
- Setting `format: row` and then reading `.data[0]`: the output is the row itself.
- Changing a setup file of `databases:` that ran before: it has no effect. Add a file.
- Targeting an old kdeps for browser-facing features: public web routes,
  honored `webServer.portNum`, CORS preflights, `messages:`, proxy `headers:`,
  and 400 validation responses all require a kdeps build from 2026-06-12 or
  later. Before that, a reverse proxy that injects the bearer token is the
  only way to put a browser UI in front of a kdeps API.

## Reference files

| File | Contents |
|---|---|
| `references/resources.md` | Full schema per resource action, browser and computer use, websites, files on a server, `table_query`, `later_add`, Excel, Word, PDF and calendar components |
| `references/expressions.md` | Functions, operators, `'session'` and `'saved'` values, dates, numbers, CSV and tables, lists and statistics, deadlines and working days, joins and pivots, `fill()`, text forms, patterns, compare, ids and tokens, web addresses, money and units, contact details, places, QR codes, templates (`{{ env.X }}`, `.j2`) |
| `references/workflow-input.md` | `deploy.input` sources, listeners (`poll.watch`, `folder:`, `schedule.at`, `later:`), run control, MCP and A2A serving, discovery cards, prompt and skill input |
| `references/connectors.md` | Connectors, secrets vault, MCP client, A2A client, OAuth2 |
| `references/workflow-settings.md` | `apiServer`, auth, TLS, background routes, `agentSettings`, `databases:`, limits and permissions, allowed hosts, company network (proxy, certificate), tokens and cost, stops and restarts |
| `references/registry.md` | `kdeps.pkg.yaml`, verify, `build --to package`, publish to kdeps.io, paid packages (`kdeps store buy`, `activate`, `seller`, `kdeps trust`) |