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
  kdeps: "3.50.0"   # the kdeps release this skill matches; CI and tests/validate.sh use it
---

# kdeps Skill

This skill targets kdeps **v3.50.0**. Every key, command and example here is
checked against that release. Look first: `kdeps --version`. When the user has kdeps 3.50.0 or
newer, keep it. An older one: `kdeps upgrade --self`, or the command that it prints for Homebrew.
When there is none, show the user the command for their computer, say what it does, and run it only
after a yes. It needs no administrator rights. The script downloads the newest release from GitHub,
stops when the SHA-256 checksum is wrong, puts `kdeps` in `~/.local/bin` and adds that folder to the
`PATH`. A user who wants to read it first can open the address in a browser.

```bash
brew install kdeps/tap/kdeps                                                    # macOS or Linux with Homebrew
curl -LsSf https://raw.githubusercontent.com/kdeps/kdeps/main/install.sh | sh   # macOS or Linux
```

```powershell
irm https://raw.githubusercontent.com/kdeps/kdeps/main/install.ps1 | iex        # Windows PowerShell
```

A terminal that was open before the install does not find `kdeps`: open a new one, or run the
`export PATH=...` line that the installer prints.

A kdeps that prints `2.0.0-dev (commit: ...)` is a build from source: it is newer than every
release. This skill still applies; where the two differ, go by `kdeps explain KEY` and
`kdeps validate`.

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

## Build a first agent

Do these steps in this order. Each one is checked by kdeps itself, so you do not have to guess.

1. **Make the project.** Do not write `workflow.yaml` from memory.

   ```bash
   kdeps new my-agent        # a chat API with a web page, on PyBot (rule-based, no download)
   cd my-agent               # then read AGENTS.md there: the rules of this project
   ```

   For a project that is not a chat with a page, delete `public/`, the `webServer:` block and `resources/llm.yaml`, take `llm` out of the `requires:` of `resources/response.yaml`, and write the README again. For an API with a model and no page, keep `resources/llm.yaml`, or move its `validations:` to the first step that reads the request: they refuse a request with a missing field. Change the route and the field in `evals:` too.

   For a chat agent with a page, the files are ready but for one thing: in 3.50.0 each question is a new
   conversation, so "How do I cook the first one?" gets a wrong answer. Always add this at the end of
   `resources/llm.yaml`, unless the file has a `loop:` or the user wants single questions:

   ```yaml
   # resources/llm.yaml (part)
   chat:
     loop:                                  # next to model: and context:
       tools: none                          # talk only: the model gets no tools
       session: "{{ info('sessionId') }}"   # one conversation for each browser
       keep: 30d                            # kept in ~/.kdeps/sessions: tell the user
   ```

   Then change only what the user asked for.

   | The user wants | Change |
   |---|---|
   | Who it is, how it answers | The system prompt below `scenario:` in `resources/llm.yaml`. Its `role:` stays `system`. PyBot has fixed answers and ignores it: run `kdeps model llama3.2` too, and tell the user the size of the download |
   | The name and look of the page | `<title>`, `<h1>`, `value="Hello!"` and `--accent:` in `public/index.html` |
   | A form with more fields, or a file to upload | `validations:` of the steps, then `kdeps add page`: it writes the page again with a form for each route (`references/running.md`) |
   | The description | `metadata.description` in `workflow.yaml`: `kdeps verify` warns about the text of `kdeps new` |
   | Data that the model must know | A step with `kdeps add COMPONENT ID --before llm`, read in `prompt:` of `resources/llm.yaml` |

   Ask first if the task needs a model. To compare, count, look up, sort by a date or fill in a form, use functions and components: exact answers, at once, with no download. Keep the model for what only language can do.

2. **Look a thing up before you write it.** None of these needs a project.

   ```bash
   kdeps info components            # the names of the ready-made steps; --verbose: what each does
   kdeps info components/sql        # the inputs of one, and what it gives back
   kdeps explain chat.loop          # what a key does, and the keys below it
   kdeps explain retry attempts     # find a key by words
   kdeps functions working days     # find an expression function
   kdeps eval "upper('a') + 'b'"    # try an expression
   ```

3. **Add each step with `kdeps add`.** It writes `resources/ID.yaml` and puts the step in the `requires:` of the response step.

   ```bash
   kdeps add http_request fetch --with url=https://example.com   # a ready-made step (a component)
   kdeps add python total           # a script; needs uv on the computer (references/resources.md)
   kdeps add chat summarize         # a model step; --before STEP when another step than the last reads it
   kdeps add curl URL -H 'Authorization: Bearer $CRM_TOKEN'   # a step from a curl example; the name of the key, never the key
   kdeps add openapi openapi.json   # the calls of a service; add one by its name (references/connectors.md)
   ```

   To rename or remove a step: `kdeps rename OLD NEW`, `kdeps remove NAME`. `kdeps map` shows each step, its file and who reads it.

   A step is one file with one action: `chat:`, `agent:` or `component:`.

   ```yaml
   # resources/total.yaml
   actionId: total
   flow:
     requires: [fetch]                  # every step that this one reads
   component:
     name: python
     with:
       stdin: "{{ output('fetch').data.items }}"
       script: |
         import json, sys
         print(sum(i.get("price", 0) for i in json.load(sys.stdin)))
   ```

4. **Read a step with `output('ID')`**, inside `{{ }}`. Read a request field with `get('q', 'param')`: the query and the JSON body only. The files of `kdeps new` and the hints of `kdeps add` write `get('ID')` for a step: change it to `output('ID')`.

   ```yaml
   # resources/response.yaml
   actionId: response
   flow:
     requires: [llm]
   apiResponse:
     success: true
     response:
       answer: "{{ output('llm').message.content }}"   # the text of a chat step
   ```

   The caller gets `{"success": true, "data": {"answer": "..."}}`: the `response:` is under `data`.

5. **Validate after each change**, and fix the warnings too.

   ```bash
   kdeps validate --format json     # file, line, column and the correction of each mistake
   ```

6. **Write an eval for each behavior**, and run them. `kdeps test` needs no model, no port and no token. In each case that expects an answer, give each chat step a `mock:`, a `fail:` (the step fails with this error) or `assert.steps.ID.ran: false`, or kdeps starts the real model. A `skip:` alone does not tell it.

   ```yaml
   # workflow.yaml
   evals:
     - name: answers a question
       request: {method: POST, path: /api/v1/chat, body: {q: "Hello!"}}
       mock:
         llm: "Hi there!"               # the step llm gives this; no model starts
       assert:
         status: 200
         body:
           jsonPath:
             - {path: $.data.answer, equals: "Hi there!"}
   ```

   ```bash
   kdeps test
   ```

7. **Run it one time and call it.** `kdeps run --dev` prints a `curl` command to try.

   ```bash
   kdeps run --dev                  # loads a file again when you save it, and makes an API token
                                    # without --dev or --share: export KDEPS_API_AUTH_TOKEN=... first
   kdeps model llama3.2             # optional: a real local model (1.1 GB) in place of PyBot
   ```

   To keep your terminal: `kdeps run --background --dev`, then `kdeps logs` and `kdeps stop`. For a page with a form for each route: `kdeps add page`. To take a change back: `kdeps undo` (`references/running.md`).

   In Windows PowerShell 5.1, `curl` is another command and `-d '{"q":"x"}'` loses its quotes: give the user the `curl.exe` command that `kdeps run --dev` prints (the body goes in on a pipe, with `--data-binary '@-'`).

   When a request fails, correct the step and run `kdeps replay`: it takes the last request of `kdeps run --dev` and starts at the step that failed or changed. `kdeps replay --show` lists what each step returned. To see also the inputs and what the model got, `kdeps run --dev --instrument=NAME`, then `kdeps instrument show NAME --steps`.

## The rules that break most projects

- One step has **one** action: `chat`, `agent` or `component`. `exec`, `python`, `http_request`, `sql` and the others are components: `component: {name: python, with: {...}}`. `exec:` or `httpClient:` as a key fails. `apiResponse:` can sit on the same step as an action.
- One step per file under `resources/`. kdeps reads only the first YAML document of a file.
- `flow.requires` lists each step that this step reads. Without it the run stops with `get("fetch") is empty`.
- `metadata.targetActionId` names the step whose output is the answer: the `apiResponse` step of an API.
- Read a step with `output('step')`. It is `null` when the step did not run, on every release. In kdeps 3.47.0 and older, `get('step')` then reads a request field with that name, so a caller can set the result; from 3.48.0 on, `get('step')` is `null` too.
- A step that is skipped (`validations.skip`, or a method or route that does not match) has no output: `output('step')` is `null`. Read a field with `output('step')?.field ?? 'default'`.
- A value needs `{{ }}`: `answer: "{{ output('llm').message.content }}"`. With quotes around it.
- Never paste `{{ get(...) }}` into a `python` `script:` or an `exec` `command:`. Pass it in `env:` or `stdin:`.
- No credentials in `workflow.yaml`. Use `.env` next to it, `~/.kdeps/config.yaml`, or `secret('NAME')`.
- Never ask for a key or a password in the chat, never write one in a command, and do not print `.env`. Tell the user the name of the variable: they write the value in `.env`, or run `kdeps secret set NAME` in their own terminal. When they paste one in the chat, do not repeat it, and advise a new key.
- The `targetActionId` step answers every route. When steps have `methods:` or `routes:`, list each served method and route in the `validations` of the target step, and take the branch that ran: `output('added') ?? output('listed')`.
- A chat step with `harness.output.schema` gives the parsed JSON (`output('classify').category`), not `.message.content`. The schema starts with `type: object` and `properties:`; with the fields straight below `schema:`, nothing is checked.
- An `apiResponse:` step in the middle has its values in `data`: `output('totals').data.revenue`.
- To sort, translate, collect details, read an invoice, answer from documents or tables, write to a length, find themes, score or match lists, correct or summarize a text, or get tasks out of a meeting, use the ready-made key of `harness.output`, not a schema and a long prompt: `references/answer-forms.md`.
- `loop: true`, or a `loop:` with no `tools:`, gives the model every built-in tool, the shell (`bash_exec`) too, with the rights of the user. Name only the tools that the task needs: `loop: {tools: [web_search]}`. When other people can reach the agent, or it reads texts of strangers (emails, web pages), also set `KDEPS_PERMISSION_MODE=read-only`, or put `approval:` on the step that changes something (`references/workflow-settings.md`, "Limits on what an agent may do").
- A plain `get('field')` also reads a header. For a field that `rules:` or `check:` checked, write `get('field', 'param')`.

The full lists: `references/rules.md` and `references/mistakes.md`.

## Where to read

Read a file only when the task needs it. Each one starts with what it holds.

| The task | Read |
|---|---|
| Anything more about one workflow: `kdeps run` forms, which local model fits which job, the inputs of each component, chat history, streaming, a web page | `references/agent.md` |
| Move a script, a LangChain program or an n8n flow to kdeps | `references/agent.md`, "A script or a flow that the user has" |
| A model step, the agent loop (`loop:`), structured output, RAG, an HTTP request, SQL, a script, error handling (`onError`), each resource key | `references/resources.md` |
| A step that reads or makes a file (PDF, Word, Excel, a picture, a chart, a zip), reads a website, queries a table, plans something for later, or works with a calendar, sound or a file server | `references/documents.md` |
| Sort messages, translate, collect a booking, read an invoice, answer with the source, ask questions about a table, write to rules, find themes, score and rank, match two lists, correct, summarize, tasks of a meeting | `references/answer-forms.md` |
| The tools that a model can call, and how to limit them | `references/tools.md` |
| An expression: functions, dates, lists, tables, `'session'` and `'saved'` values | `references/expressions.md` |
| How a run starts: file input, a schedule, a watch, a folder, a chat bot, a webhook, MCP and A2A serving | `references/workflow-input.md` |
| Slack, Telegram, GitHub and other services, an API with curl examples or an OpenAPI file, secrets, MCP and A2A clients | `references/connectors.md` |
| The API server: auth, tokens, TLS, rate limits, `databases:`, permissions, limits | `references/workflow-settings.md` |
| A reusable step with typed inputs | `references/component.md` |
| Two or more agents that call each other | `references/agency.md` |
| Every form of an eval: a step that fails (`fail:`), a second request (`then:`), an event, what a step received (`assert.steps`), saved values, judges; a failed request again (`kdeps replay`), two models or prompts (`kdeps compare`), the steps of a project (`kdeps map`); `kdeps verify`; work in a team | `references/verify.md` |
| A web page with a form, a link for a phone or a colleague, run in the background, take a change back, ratings of answers, a message when an agent fails | `references/running.md` |
| The last message to a user who does not program, a file to double-click, colleagues in the office, a copy for a friend | `references/hand-over.md` |
| Put an agent online for other people: a server, HTTPS, a token for each person | `references/online.md` |
| Share or publish: `kdeps build --to package`, `kdeps.pkg.yaml`, kdeps.io | `references/registry.md` |
| Models, backends, credentials and the other rules of every file | `references/rules.md` |
| The user stays on kdeps 3.49.0 or 3.48.0 | `references/older-releases.md` |
| A project that validates but does the wrong thing | `references/mistakes.md` |

The `tests/fixtures/...` folders that the reference files name are complete projects in
the skill repository (https://github.com/kdeps/skill), not in the installed skill.

## Before you say it is done

```bash
kdeps validate .        # no error and no warning; --skip-env while the user has not written .env yet
kdeps test              # each behavior has a case, and all pass
kdeps run --dev         # one real request works
kdeps verify .          # only before you share or publish it
```

A text for a local model: at most 3000 characters, with `timeout: 5m`, or the answer takes minutes on a computer with no
graphics card (`references/agent.md`). With a model that you could not run here, say that in your last message. For a user who does not
program, `references/hand-over.md` has what that message says, and a file that starts the agent with a
double-click.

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

## Reference files

| File | Contents |
|---|---|
| `references/resources.md` | `chat`, `agent`, `component`, `apiResponse`, the fields of every step, and the components for HTTP, SQL, scripts, files, git, search, embeddings, browser and computer use |
| `references/documents.md` | The components for Excel, Word, PDF and data files, websites, files on a server, `table_query`, `later_add`, pictures, charts, QR codes, sound, calendars and feeds |
| `references/answer-forms.md` | `harness.output`: `choices`, `translate`, `collect`, `extract`, `cite`, `write`, `query`, `themes`, `score`, `match`, `correct`, `summary`, `tasks`, and their mocks |
| `references/expressions.md` | Functions, operators, `'session'` and `'saved'` values, dates, numbers, CSV and tables, lists and statistics, deadlines and working days, joins and pivots, `fill()`, text forms, patterns, compare, ids and tokens, web addresses, money and units, contact details, places, QR codes, templates (`{{ env.X }}`, `.j2`) |
| `references/workflow-input.md` | `deploy.input` sources, listeners (`poll.watch`, `folder:`, `schedule.at`, `later:`), run control, MCP and A2A serving, discovery cards, prompt and skill input |
| `references/connectors.md` | Connectors, `kdeps add curl` and `add openapi`, secrets vault, MCP client, A2A client, OAuth2 |
| `references/workflow-settings.md` | `apiServer`, auth, TLS, background routes, `agentSettings`, `databases:`, limits and permissions, allowed hosts, company network (proxy, certificate), tokens and cost, stops and restarts |
| `references/agent.md` | One workflow in full: `kdeps new`, `kdeps run`, `kdeps validate`, `kdeps add`, the inputs of each shipped component, chat tools, history, streaming, a web page, input sources |
| `references/component.md` | `component.yaml`, its files and evals, how a workflow calls it |
| `references/agency.md` | `agency.yaml`, the `agent:` step, run and test an agency |
| `references/tools.md` | The built-in tools of the agent loop, the env var each needs, `KDEPS_PERMISSION_MODE` |
| `references/rules.md` | The rules of every manifest: models and backends, credentials, packages, top-level groups |
| `references/verify.md` | `kdeps validate`, `kdeps verify`, every form of an eval, `kdeps replay`, `compare` and `map`, work in a team |
| `references/mistakes.md` | Every known mistake, with the correction |
| `references/older-releases.md` | Keys and behavior that 3.49.0 and 3.48.0 do not have |
| `references/running.md` | `kdeps add page`, `run --share`, `run --background` with `running`, `logs`, `restart` and `stop`, `undo` and `history`, `feedback`, `alerts` |
| `references/hand-over.md` | What to tell the user, start files for Mac and Windows, tokens for colleagues, a package for a friend, a tunnel, privacy |
| `references/online.md` | A Linux server with Caddy and systemd, tokens for people, the checks from outside, Docker |
| `references/registry.md` | `kdeps.pkg.yaml`, verify, `build --to package`, publish to kdeps.io, paid packages (`kdeps store buy`, `activate`, `seller`, `kdeps trust`) |
