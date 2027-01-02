# Create an agent (workflow) in full

Read this for anything about one workflow that `SKILL.md` does not answer: every `kdeps run` and `kdeps validate` form, `kdeps add`, the inputs of each shipped component, chat tools, history, streaming, a web page, and input sources.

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
        # public: true      # opt out of bearer auth (browser frontends cannot hold a token);
        #                   # then name the page in cors.allowOrigins (workflow-settings.md)
  # Optional runtime environment (affects local run and Docker builds):
  # agentSettings:
  #   pythonVersion: "3.12"
  #   pythonPackages: [pandas]
  #   osPackages: [ffmpeg]
  #   installOllama: false  # keep Ollama out of the image (it is there when a chat step uses it)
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
export KDEPS_API_AUTH_TOKEN="$(openssl rand -hex 32)"   # or kdeps run --dev, which makes one
kdeps validate workflow.yaml     # also fails on an unset sql connection, API key or env() value,
                                 # and on an expression that cannot run
kdeps validate --skip-env        # only the files: a key or variable that is not set is a warning (CI)
kdeps validate --format json     # every mistake with file, line, column and step: read this one, not the text
kdeps schema resource            # every key of a step, with its description (also workflow, component, agency, evals)
kdeps run workflow.yaml          # prints a "Try it" curl command and the web page address; --dev reloads once per save
                                 # and a failed request answers with its cause
kdeps run workflow.yaml --plan   # shows the steps in the order they run, the port, listeners, models, disk, RAM and the hosts
                                 # it connects to; starts nothing. Also lists the steps of a project with a mistake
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
kdeps add http_request fetch --with url=https://example.com   # an input with its value, in quotes when needed
kdeps add http_request rates --before summarize   # summarize reads it, not the last step
kdeps add python transform
kdeps add chat summarize         # its text is get('summarize').message.content
kdeps add ../mycomp ask          # a component you wrote: copied into components/mycomp/
kdeps add connector crm          # a web service of your own: components/crm/tool.yaml
kdeps rename rates prices        # the step, its file, every requires:, get(), output(), mock: and assert.steps
kdeps remove prices              # lists the lines that still read it: change them by hand
kdeps validate
```

`kdeps add http_request` writes `failOnError: true`: an answer such as 404 stops the run there.
Without that line, the next step reads the error page as its data.

`kdeps validate` fails until each required input that `kdeps add` wrote empty
is set. In an agency folder (it has `agency.yaml`), `kdeps add agent NAME`
writes `agents/NAME/workflow.yaml`, lists it in `agency.yaml` and prints the
`agent:` resource that calls it; add steps to it with `--dir agents/NAME`.

`kdeps info components` lists the names of all components (`--verbose`: each with one line on
what it does), and `kdeps info components/NAME` shows the inputs of one, and what it gives back.

Look a thing up before you write it; none of these needs a project:

```bash
kdeps explain chat.loop.maxRounds        # what a key does, its values, the keys below it; --json for all
kdeps explain retry attempts             # find a key or a component by words
kdeps explain sheet_read                 # a component: its inputs, and the fields of its result
kdeps explain fetch                      # in a project: a step by its name, and how to read it
kdeps functions working days             # find a function by what it does; functions NAME for one
kdeps eval "addWorkingDays('2026-12-30', 3, 'NL')"        # try an expression
kdeps eval --set rows=@orders.json "pluck(rows, 'total')" # with a value: NAME=VALUE, NAME=@FILE
```

`kdeps add` puts a new step in front of the last step. When another new step `total` reads
`get('fetch')`, add `fetch` with `--before total`, or write `flow: {requires: [fetch]}` in `resources/total.yaml`, or the run
stops with `get("fetch") is empty`.

`kdeps validate` knows the fields of most results: `output('fetch').boddy` is an error that
names the fields, and so are `output('mail').subject` on a list (`output('mail')[0].subject`),
a field on a result that is text, and a local model name that kdeps does not have.

After `kdeps upgrade --self`, run `kdeps upgrade` too: it gets the new components. Without it,
a project can stop with `Additional property outputFields is not allowed`.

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
that is not committed to git gets a copy, `NAME.bak`. `kdeps undo` takes the whole change back.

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
| `office_texts` | `file_path`, and `texts` with `save_as`; the output has `texts`, or the new file |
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
| `transcribe_audio` / `transcribe_audio_offline` | `file` (any sound or video), `backend` / `model`, `language`, `prompt`, `responseFormat` (`text`, `segments`, `srt`, `vtt`) |
| `speak_text` / `speak_text_offline` | `text`, `voice`, `outputFile`; the output is the path of the sound file |
| `generate_image` | `prompt`, `size`, `quality`, `format`, `outputFile`; the output is the path of the picture |

For the full schema (chat groups, component inputs, onError), read
`references/resources.md`; for the components that read or make files, `references/documents.md`.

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

Which local model for which job (measured on 4 CPU cores with no graphics card):

| The model must | Use | Why |
|---|---|---|
| Answer in a chat, or summarize a short text | `llama3.2` (1.1 GB) | Answers in seconds |
| Sort a text into classes, fill fixed fields, or write a digest of several items: use the keys of `references/answer-forms.md` | `ministral3` (3.2 GB) | `llama3.2` got about half of the classes wrong and invented items |
| Write to a customer, such as the reply to a review | `ministral3` | `llama3.2` said sorry for things that nobody wrote, and began with "Here is a potential reply" |
| Call tools in an agent loop (`loop:`) | `qwen3.5:4b` (3.9 GB) | Smaller models describe a tool call in text or answer from their own knowledge. The first answer takes minutes |

How much text: on that computer, `ministral3` summarized the first 3000 characters of a Wikipedia
page in 50 seconds. 6000 characters took two and a half to three minutes, and 20 000 ran into `timeout: 5m`.
Cut a web page or a document before the prompt, `{{ truncate(output('fetch'), 3000) }}`, set
`timeout: 5m`, and tell the user that the model reads only the start (`web_scraper` gives the title and the
headings of the page first). `llama3.2` read 6000 characters in 40 seconds, and got a fact wrong. For a
whole long text, use a cloud model, or `summary` of `references/answer-forms.md` in a job that
nobody waits for.

A draft for a customer: a model that does not know the facts makes them up (`ministral3` wrote "we
do not have a store in Utrecht"). Give it the facts in the prompt, or write in the role: `When the
answer needs a fact that is not here, write that we will look it up.` Show it to a person before it
goes out.

Answers in the language of the question: most models do this by themselves. Name no language in the role:
"Answer an English question in English, and a German question in German" made `ministral3` answer English
questions in German. When it is needed: `The language of your answer is always the language of the
question, not of these notes.` Test a question in each language with the real model.

To answer questions from the documents of the user, start with RAG (an `embedding` step
that indexes, then a chat step that gets the parts that match): one model call, seconds for
an answer, and `llama3.2` is sufficient. Use agent loop tools (`read_file`, `search_local`)
only for a small folder, or when the model must also change files.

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

For a form for each route, run `kdeps add page`: it writes the page and the `webServer` block
(`references/running.md`). For a page of your own:

Add `webServer` next to `apiServer` in the same workflow. Web routes are
public (no bearer token — browser navigations cannot send one); API routes
stay authenticated. With a distinct `webServer.portNum` the UI gets its own
listener; with the same/omitted port both share the API port. CORS preflights
are answered before auth, so cross-origin `fetch` with `Authorization` also
works. Requires kdeps from 2026-06-12 or later; details and the proxy
`headers:` option in `references/workflow-settings.md`. See
`tests/fixtures/workflows/api-web/`.

### A script or a flow that the user has

- **A Python or shell script** runs as one step, with no change: `exec` with `command:`, or `python`
  with `scriptFile:` and `packages: [langchain-core]` (needs `uv`). Give it the request in `env:`,
  never inside `command:`, and let it print JSON. Set a `timeout:`. Do this first. Then replace a
  part only if the user wants it: a model call by a `chat` step, a cron job by `schedule:`, a Flask
  route by `apiServer.routes`.
- **An n8n, Dify or Langflow flow** cannot be imported: write it again, one step for each node. An
  "if" is `validations.skip`, a loop is `flow.items`. The keys are not in an export: the user types
  them again with `kdeps secret set NAME`.
- kdeps does not go on with a run after a crash. Say so when the program has checkpoints.

Each part of LangChain and n8n with its kdeps form, for the user: https://kdeps.com/workflow/move-to-kdeps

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
# Helper agent of an agency (no HTTP server)
deploy:
  input:
    sources: [api]
  runtime:
    pythonVersion: "3.12"
# Another agent calls it with agent: {name: ..., params: {...}}
```

See `tests/fixtures/workflows/file-input/`,
`tests/fixtures/workflows/component-input/` (helper agent, no server),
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
