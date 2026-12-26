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
  kdeps: "3.43.1"   # the kdeps release this skill matches; CI and tests/validate.sh use it
---

# kdeps Skill

This skill targets kdeps **v3.43.1**. Every key, command and example here is
checked against that release. Install the same version:

```bash
V=v3.43.1
curl -LsSf "https://raw.githubusercontent.com/kdeps/kdeps/$V/install.sh" | sh -s -- "$V"
kdeps --version   # 3.43.1
```

Tools that landed on main after this pin (`sheet_write`, `word_write`,
`calendar_read` / `calendar_write` / `calendar_free`, `feed_read`, the folder
listener, and `pdf_write` once its PR merges) are listed in the table below
with a note. They need a build from main or the next release.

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
kdeps run --dev           # the current folder; prints Server ready! and a Try it curl command
```

Opt-in component tools inside a `chat:` resource:

```yaml
chat:
  context:
    prompt: "Research {{ get('q') }}"
  tools:
    components: [web_scraper, web_search]
```

Built-in agent tools (always available unless an env var is listed):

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
| `load_document` | - | Load PDF/DOCX/EPUB/HTML/CSV/etc., or a whole folder of them, as text; optional chunking for RAG |
| `sheet_write` | - | Make or change an Excel file (post-3.43.1) |
| `word_write` | - | Make a Word file from Markdown or a template (post-3.43.1) |
| `calendar_read` / `calendar_write` / `calendar_free` | - | Read a calendar, make appointments, find free times (post-3.43.1; CalDAV too) |
| `feed_read` | - | Read an RSS, Atom or JSON feed (post-3.43.1) |
| folder listener | - | Start a run for each new or changed file in a folder (post-3.43.1) |
| `pdf_write` | - | Make a PDF from Markdown (once #2255 merges) |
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

`KDEPS_LEAN_MODE=true` strips external-surface tools (bash, web, search, rerank,
http) for CI/automation, keeping file, code, sql, memory, and
orchestration tools.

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
  response. It is required in `workflow.yaml`. Point it at the `apiResponse`
  resource.
- Chat models run on the **file backend (llamafile)** by default:
  `model: llama3.2:1b` is a registry alias, auto-downloaded to
  `~/.kdeps/models` (~1.1 GB once) and self-served locally - no LLM server
  install. `kdeps llm models [TEXT]` shows the aliases (quant variants like
  `llama3.2:1b-q6`, `llama3.2:1b-q8`). The **gguf backend** serves GGUF files
  via `llama-server` (llama.cpp): `backend: gguf`; look up a name with
  `kdeps llm models qwen --type gguf`.
  Ollama is an explicit opt-in: `installOllama: true` plus
  `runtime.env: {KDEPS_DEFAULT_BACKEND: ollama}`.
  Cloud backends: `openai`, `anthropic`, `google`, `mistral`, `groq`, `together`,
  `perplexity`, `cohere`, `deepseek`, `xai` (Grok), `openrouter` (100+ models).
  All configured in `~/.kdeps/config.yaml` under `llm.backend` and the matching
  `*_api_key` field. A server of your own (vLLM, LocalAI, `kdeps llm run`) is
  `backend: openai` plus `base_url:`, with no key unless the server checks one.
  `base_url` applies only to `llm.backend`; `kdeps llm client-config --save --url URL`
  writes both. See "Models and providers" in
  `references/resources.md`.
- An agent that stores data gets `databases:` in `workflow.yaml`: kdeps makes the SQLite
  file and its tables, with no connection string (see "Databases" in
  `references/workflow-settings.md`).
- Credentials never go in `workflow.yaml`. SQL DSNs, SMTP/IMAP, HTTP auth, and
  search API keys live in `~/.kdeps/config.yaml`. Per-project values such as
  `ANTHROPIC_API_KEY` can go in `.env` next to `workflow.yaml`: `kdeps run`,
  `validate`, `test`, `env` and `model` read it (shell > `.env` >
  `config.yaml`), and `kdeps bundle package` leaves it out. `secret('NAME')`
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
  output by actionId; `output('actionId')` reads structured output;
  `set('k', v)` stores a value for this request only (`set('k', v, 'session')`
  keeps it for the same caller); `input('name')` reads a component input;
  `env('VAR')` reads an environment variable. For all functions, operators,
  and iteration contexts, read `references/expressions.md`. For workflow input
  sources and listeners, read `references/workflow-input.md`. For connectors,
  secrets and MCP, read `references/connectors.md`. For
  `apiServer`, auth, TLS, and `agentSettings`, read `references/workflow-settings.md`.

## Creating an agent (workflow)

Scaffold it with `kdeps new` when kdeps is installed, then edit the files:

```bash
kdeps new my-agent                          # a workflow
kdeps new my-agent --template api-service   # from a template
kdeps new my-agency --template agency       # an agency
kdeps new my-tool --template component      # a component; under components/ inside a workflow
```

Every new project gets an `AGENTS.md` for coding agents: it says to use this
skill, or else follow the rules it lists. Keep it; an `AGENTS.md` the
template already has is not replaced. It also gets a `.gitignore` with `.env`,
`data/*.db` and the files of `kdeps bundle`. The first line of each YAML file names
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
  -d '{"q": "Hello"}'
```

The rest of the skill (references, examples, and the full tool and expression
docs) is unchanged from the v3.43.1 pin. The new tools above are the only
addition for this walk.
