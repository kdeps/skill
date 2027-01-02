# Workflow Input Reference

`deploy.input` declares how a workflow receives data. Each event starts one run.
`input.sources` takes `api`, `file`, `interactive`, `skill:<name>` and
`github:<ref>`. `input.listen` adds
long-running listeners: webhooks, websockets, polled tools, schedules, files,
named pipes and chat services (Telegram, Slack, Discord, WhatsApp).

Contents (find a section by its heading, and read only that part):

- Sources
- Prompt and skill input
- Listeners (`input.listen`)
- Interactive prompt (`interactive` source)
- Reading input in resources

## Sources

| Source | When to use | Server/listener started? |
|---|---|---|
| `api` | HTTP requests (default when `apiServer` is set) | Yes, when `apiServer:` is configured |
| `file` | Single-shot file processing | No - runs once and exits |
| `interactive` | A prompt: each line is one run | No - reads stdin |
| `skill:<name>`, `github:<ref>` | A default message for a run that has none | No - they only fill `input('message')` |
| `listen:` (not a source) | Webhooks, chat services, schedules, polls, files | Yes - each listener runs until kdeps stops |

Valid `sources` values: `api`, `file`, `interactive`, `skill:<name>`,
`github:<ref>`. There is no `bot`
source and no `botReply` resource (removed in v3.6.0): use a listener plus a
connector such as `telegram_post` (see `connectors.md`). Omit `deploy.input`
entirely when `apiServer` handles HTTP and nothing else is needed.

### API (HTTP)

Default for workflows with `deploy.apiServer`. Request params, headers, JSON
body, and uploads are read via `get('key')` or `input('key')`.

```yaml
deploy:
  apiServer:
    portNum: 16395
    routes:
      - path: /api/v1/chat
        methods: [POST]
  # input.sources defaults to api when apiServer is present
```

Uploads (`multipart/form-data`): kdeps keeps every file, also two files with the
same field name. `request.files()` lists the paths: the fields `file`, `file[]`,
`files`, `files[]` first, then the others by name. Run a step once per file with
`flow: {items: ["{{ request.files() }}"]}`; `{{ item }}` is the path. The output is then a list in the
same order, also for one file, and with `onError: {action: continue, fallback: ...}` a failed file
has the fallback in its place. `info('filenames')` lists the names that the user gave, in the same
order; the path on disk has a random part before the name. Call it with
`curl -F file=@a.pdf -F file=@b.pdf`. In an eval, `files: {a: one.txt, b: two.txt}`: one file for
each field name.
`request.file('file')` is the text of the upload in the form field `file`, or
`nil` with no upload: check `request.file('file') != nil` and read a CSV upload
with `fromCSV(request.file('file'))`.

To refuse a request with no file or with another kind, name the field in `validations:`. The path
is then `get('receipt', 'filepath')`:

```yaml
validations:
  required: [receipt]
  rules:
    - {field: receipt, type: file, accept: [.pdf, image/*], maxItems: 2}   # endings and media types
```

`accept` trusts the media type that the caller sends: it finds mistakes, not attacks.

Helper workflow (no HTTP server; another agent of the same agency calls it with `agent:`):

```yaml
deploy:
  runtime:
    pythonVersion: "3.12"
  input:
    sources: [api]
# no apiServer block: the workflow runs when another agent calls it
```

The caller writes `agent: {name: <metadata.name>, params: {...}}`, and the helper reads each
value with `input('key')`. `component:` cannot call a workflow: it needs a folder with a
`component.yaml`. See `references/agency.md` and `references/component.md`.

### File

Single-shot execution. Content is loaded from, in order:

1. `kdeps run workflow.yaml --file /path/to/doc.txt`
2. Stdin (plain text or JSON `{"path":"...","content":"..."}`)
3. `KDEPS_FILE_PATH` environment variable
4. `deploy.input.file.path` default

```yaml
deploy:
  input:
    sources: [file]
    file:
      path: ""    # optional default when stdin and --file are empty
```

`kdeps run workflow.yaml --file doc.txt` also works for a workflow with no `sources: [file]`.
When the workflow has a server, the notice `run.file_not_used` says that the file was not used.
A zip or tar archive, or a saved email (`.eml`, `.msg`, `.mbox`), gives the text of each
file or attachment under a heading with its name.

Inside resources, file input populates four body keys:

| Key | Description |
|---|---|
| `path` | Resolved file path |
| `filePath` | Alias of `path` |
| `content` | Full file text |
| `fileContent` | Alias of `content` |

```yaml
apiResponse:
  response:
    path: "{{ get('filePath') }}"
    preview: "{{ get('fileContent') }}"
```

Use `get('filePath')` / `get('fileContent')` for file input body fields.
`input('name')` is for component `with:` parameters and strict request-input
reads in API mode.

```bash
echo "Hello file input" | kdeps run workflow.yaml
kdeps run workflow.yaml --file ./document.txt
KDEPS_FILE_PATH=./doc.txt kdeps run workflow.yaml
kdeps run workflow.yaml --file ./document.txt | jq .summary   # stdout has only the result
```

A run that ends by itself (file, `--prompt`, `--skill`, `--tick`, no server and no
listener) prints only its result on stdout; startup text and logs go to stderr.
The file can have any encoding: `get('fileContent')` is UTF-8.

### MCP server

`apiServer.mcp` serves the workflow as MCP tools: each route that takes `POST`
is one tool (`/v1/triage` becomes `v1_triage`). The input schema comes from
`validations.required` and `validations.rules` of the resources on the route (type, limits,
`enum`, `description`) and from path values (`/orders/:id`). A model picks the tool and its
values from the descriptions, so write one for the route and one for each field.

```yaml
deploy:
  apiServer:
    routes:
      - path: /triage
        methods: [POST]
        description: Give a support ticket a priority   # the tool description
    mcp:
      path: /mcp   # default; Streamable HTTP, behind the API auth token
```

**kdeps 3.48.0 and older ask for no token on `/mcp` and `/a2a` when the workflow also has a
web page on `/` of the same port**, as a project of `kdeps new` has: everyone who can reach the
port can then run each `POST` route. Before such an agent is open to other computers, give
`webServer` a `portNum` of its own, or remove `mcp:` and `a2a:`. Later releases ask for the token.

A client that starts its servers itself (Claude Desktop, an IDE) runs
`kdeps run /path/to/project --mcp`: JSON-RPC on stdin and stdout, no port and no token.
The steps run in the project folder.

```bash
kdeps run --plan --mcp                          # the tools and their fields; starts nothing
kdeps export mcp                                # the mcpServers settings for any app
kdeps export mcp --for claude-desktop --save    # also claude-code, cursor, vscode, codex; then restart the app
```

- The app does not see variables of a terminal: put keys in `.env` of the project or in
  `kdeps config`. After you move the project, run the command again with `--force`.
- The result is the `response:`, or the file of `apiResponse.file`. A wrong field or
  `success: false` gives `isError: true` with the reason. Over HTTP the text names the step
  that failed, and the log has the cause.
- A web page can call `/mcp` only from the server's own address or an origin in
  `cors.allowOrigins`; another gets a `403`.

### A2A agent

`apiServer.a2a` makes the workflow an A2A agent (protocol 0.3.0): each route
that takes `POST` is one skill, and `message/send` runs that route.

```yaml
deploy:
  apiServer:
    routes:
      - path: /triage
        methods: [POST]
        description: Give a support ticket a priority   # the skill description
    a2a:
      path: /a2a   # default; JSON-RPC, behind the API auth token (with a web page: see MCP above)
```

Data parts are the body fields; text parts become `input('message')`. With
more than one skill, the client sets `metadata.skill`. The result is an agent
`message` (a `data` part for an object, a `file` part for `apiResponse.file`). The messages
of one `contextId` share a session. A failed run, or `success: false`, is a `task` with
`status.state: failed`. kdeps keeps no tasks and does not stream.
`kdeps run workflow.yaml --a2a` serves the same skills on stdin and stdout
(no port, no token); `--mcp` and `--a2a` cannot go together.

### Discovery cards (public, no token)

| Path | When |
|---|---|
| `<mcp path>/server-card`, `/.well-known/mcp/server-card.json`, `/.well-known/mcp-server-card.json`, `/.well-known/mcp.json` | `apiServer.mcp` is set (MCP server card, SEP-2127) |
| `/.well-known/agent-card.json`, `/.well-known/agent.json` | `apiServer.a2a` is set (A2A 0.3.0 agent card) |

## Prompt and skill input

A run can start from a prompt template (`~/.kdeps/prompts`, `.kdeps/prompts`)
or a skill (`~/.kdeps/skills`, `~/.agents/skills`, `.kdeps/skills`). The
rendered text is `input('message')`.

```bash
kdeps run workflow.yaml --prompt "review chapter"        # first word: the name; the rest: arguments
kdeps run workflow.yaml --skill "ghost-review chapter"
```

An API body, an MCP tool call, and an A2A data part use the same fields:
`{"prompt": "review", "args": ["chapter"]}` or `{"skill": "ghost-review", "args": ["chapter"]}`.
A `message` that is already text stays as written. `--prompt` and `--skill`
do not go with `--mcp` or `--a2a`.

### Skill and GitHub sources

A workflow can name its own message. A request with its own `message` keeps it,
and then kdeps does not load the sources.

```yaml
deploy:
  input:
    sources:
      - skill:code-review
      - github:acme/handbook/review/checklist.md@v1.2.0
```

`input('message')` is the text of each source in list order, with a blank line
between them. A source that kdeps cannot find stops the run with an error.

| GitHub ref (optional `@branch`, `@tag` or `@commit`) | Text |
|---|---|
| `user/repo` | `SKILL.md` in the top folder, else `README.md` |
| `user/repo/path/to/folder` | the same, in that folder |
| `user/repo/path/to/file.md` | that file |

Public repositories only. `https://github.com/...` URLs work too. A copy in
`~/.kdeps/cache/github` is used for 24 hours; one of a full commit id stays. The
text goes to the model as instructions: name only repositories you trust, and
pin a full commit id when it must not change.

## Listeners (`input.listen`)

Each listener runs until kdeps stops; each event starts one run. The event
fields are the run input: `input('field')`.

```yaml
deploy:
  input:
    listen:
      - id: github                     # names the listener; default listen-<index>
        key: "{{.event.repository.full_name}}"   # same key: in order; other keys: in parallel
        idempotency:
          key: "{{.event.id}}"         # a repeated key gets the first result, no new run
        webhook:
          path: /hooks/github          # default addr :16396, on the address of KDEPS_BIND_HOST
          verify:                      # a POST without a matching HMAC gets 401
            secret: [GITHUB_WEBHOOK_SECRET, "secret:github_webhook_secret"]
            signature: '{{trimPrefix (index .headers "X-Hub-Signature-256") "sha256="}}'
      - id: weekly-scan
        schedule:
          cron: "0 9 * * 1"            # or every: 15m; input('time') is the tick
          timezone: Europe/Amsterdam   # default: deploy.runtime.timezone, else the computer's
          event: {task: scan}
      - id: morning
        schedule: {at: "8:30", days: weekdays}   # no cron; also days: [mon, thu] or at: 2027-01-05 09:00 (once)
      - id: reminders
        later: {}                      # runs the jobs that later_add made; tries: 3
      - id: notifications
        poll:
          tool: github_get             # any kdeps API tool, installed on first use; a text reply is {"text": "..."}
          with: {path: "notifications?since={{.cursor}}"}
          every: 60s
          cursor: "{{.item.updated_at}}"
      - id: inbox
        file: {path: /data/inbox.ndjson, framing: json}   # followed like tail -f
      - id: scans
        folder: {path: ~/Scans, match: "*.pdf"}           # one run for each new or changed file
```

Other transports: `fifo:` (named pipe), `websocket:` (connect, identify,
heartbeat). Templates in listener blocks use Go template syntax over `.event`,
`.cursor`, `.item`, `.body` and `.headers` - not kdeps expressions.

A schedule does not run the times that it missed while the computer was off. For a user whose computer
is not always on: `cron: "*/10 7-18 * * mon-fri"`, in each step that does work
`skip: ["get('lastDay', 'saved', '') == formatDate(now(), 'YYYY-MM-DD')"]`, and in `after:` of the last
one `set('lastDay', formatDate(now(), 'YYYY-MM-DD'), 'saved')`. So it runs one time a day, and a step that
failed is tried again 10 minutes later.

Per-listener queue controls:

| Key | Effect |
|---|---|
| `key` | Events with the same key run in order; different keys in parallel |
| `idempotency.key`, `.ttl` | A key that ran before gets that result; default ttl 24h |
| `ttl` | An event that waits in the queue longer does not run (state `expired`) |
| `delay` | Hold each event this long before it runs |
| `debounce` | Per key, only the last event of a burst runs; the replaced run is `cancelled` |
| `webhook.items` | One POST body list starts one run per item (a batch); max 1000 |
| `webhook.wait: true` | Run first, answer the POST with the result |

What a webhook answers, besides `202`: `400` and no run for JSON it cannot read,
and `400` for a body with no value at `webhook.items` (an empty list is `202`
with `runs: []`). JSON from `curl -d` with no `Content-Type` header is read as JSON.

Try a schedule, a poll or a folder listener now, without waiting:

```bash
kdeps run workflow.yaml --plan               # each listener: the next tick, the tool and interval, the folder
kdeps run workflow.yaml --tick weekly-scan   # one run now: it sends messages and writes files
kdeps run . --event '{"week": "2026-12-14"}'  # one run with your own value: input('week'), null in a tick
kdeps run workflow.yaml --tick scans         # a folder: the oldest file; a poll: the first item it finds
```

### Reminders and follow-ups (`later`)

A job that `later_add` made (see `references/documents.md`) starts the whole workflow at its time, with
`input('text')`, the values of its `event`, `input('job')` and `input('from')` (the input of
the run that made it). A job that was missed runs when kdeps starts again; `ttl: 1h` on the
listener drops one that is too late. A failed job runs again after 1 and 5 minutes.

```bash
kdeps later                      # the jobs of the project in this folder
kdeps later cancel review-12     # or: later run review-12, now
kdeps run --tick reminders       # try the next job; it stays in the list
```

In `kdeps test`, jobs stay in memory. An eval of the later run is `event: {job: {id: r1}, text:
Call Anna, from: {...}}`; with more than one listener, add `listener: reminders`.

### Watch for changes (`poll.watch`)

With `watch:`, a poll starts a run only for what is new or changed. kdeps keeps the last
look, so a restart does not repeat an alert or miss a change.

```yaml
# workflow.yaml (part)
- id: price
  poll:
    tool: http_request                 # or feed_read, a connector, browser
    every: 10m
    with: {url: "https://shop.example/item/42", failOnError: true}
    # items: data.tickets              # for a list: where it is in the reply
    watch:
      value: body                      # the path to what is compared (data.price); here the HTML
      selector: ".price"               # CSS: compare only the text of these elements
      # id: number                     # for a list: each item with a new id starts one run
      # first: run                     # default skip: the first look starts no run
      failures: 3                      # 3 failed looks: one run (failed); works again: one more (works)
```

The run reads the item with `input('field')`, and `input('watch')`: `.change` (`new`,
`changed`, `failed`, `works`), `.before`, `.now`, and for an outage `.error` and `.since`.
`input()` is the whole event. A run that fails starts again at the next look, three times
at most (not with `key`, `delay` or `debounce`). A news feed:
`tool: feed_read`, `with: {url: ...}`, `items: items`, `watch: {id: id}`.

### Folder listener

```yaml
# workflow.yaml (part)
- id: scans
  folder:
    path: /data/inbox
    match: ["*.pdf", "*.docx"]         # optional
    subfolders: true                   # default false
    every: 5s                          # default 2s
    first: skip                        # default run: the files that are there at the first start run too
```

The run reads `input('path')` (the whole path), `name`, `size`, `modified` and `watch`
(`change` is `new` or `changed`). kdeps waits until a file stops growing, leaves out
hidden files and unfinished downloads (`.part`, `.crdownload`, `.tmp`), and remembers
the files after a restart. For the lines of one file that grows, use `file:`.

To remember more than `watch:` compares (the lowest price until now), use
`set('lowest', v, 'saved')` and `get('lowest', 'saved')`: see `expressions.md`.
See `tests/fixtures/workflows/watch/`.

Try an event without the service, once and for real (its steps send their messages):

```bash
kdeps run . --event '{"message": {"chat": {"id": 42}, "text": "Hello"}}'
kdeps run . --event @event.json --listener orders   # --listener: when there is more than one
```

To send nothing, write an eval with `event:` and `mock:` (see `references/verify.md`).

A `file` listener saves the line of a failed run in a `.failed` file and prints
its path. kdeps does not run it again by itself: correct the cause, move the
file away, and append its lines to the followed file.

### Ready-made listeners and replies

`listener:` names a listener asset. Reply with the service's connector.
`kdeps new my-bot --template telegram-bot` writes this bot, with evals:

```yaml
# workflow.yaml
deploy:
  input:
    listen:
      - listener: telegram_updates     # or slack_events, discord_gateway, whatsapp_webhook, browser_cdp
        key: '{{get .event "message" "chat" "id"}}'   # one chat in order, others in parallel
```

```yaml
# resources/answer.yaml
actionId: answer
validations:
  skip:                              # a photo or an edited message has no text
    - "(input('message')?.text ?? '') == ''"
chat:
  model: {name: llama3.2:1b}
  context:
    prompt: "{{ input('message').text }}"
  loop:
    tools: none                      # no tools: only keep the conversation
    session: "telegram-{{ input('message').chat.id }}"
```

```yaml
# resources/reply.yaml
actionId: reply
flow: {requires: [answer]}
validations:
  skip: ["(input('message')?.text ?? '') == ''"]
component:
  name: telegram_post
  with:
    path: sendMessage
    body:
      chat_id: "{{ input('message').chat.id }}"
      text: "{{ get('answer').message.content }}"
```

| Listener | Token | Reply with |
|---|---|---|
| `telegram_updates` | `TELEGRAM_BOT_TOKEN` or vault `telegram_bot_token` | `telegram_post` |
| `slack_events` | `SLACK_APP_TOKEN` (`xapp-`) or vault `slack_app_token` | `slack_post` |
| `discord_gateway` | `DISCORD_BOT_TOKEN` or vault `discord_bot_token` | `discord_post` |
| `whatsapp_webhook` | `WHATSAPP_VERIFY_TOKEN`, `WHATSAPP_APP_SECRET` | `whatsapp_post` |
| `browser_cdp` | none (Chrome with `--remote-debugging-port=9222`) | the `browser` component |

For Slack, read `input('text')`, `input('channel')` and `input('thread_ts') ?? input('ts')`;
for Discord, `input('content')` and `input('channel_id')`. Edits, deletes, joins and
messages of bots start no run. A wrong token is named in the log.

### Run control (webhook runs)

A webhook that answers `202` names the run: `{"run": "<id>"}`. A route with
`background: true` does the same (see `workflow-settings.md`).

| Request | Effect |
|---|---|
| `GET /_kdeps/runs/<id>` | State: `queued`, `running`, `waiting`, `done`, `failed`, `cancelled`, `expired` |
| same with `?wait=30s` | Answers when the run ends, at the latest after that time (55 s at most) |
| `GET /_kdeps/runs/<id>/result` | The answer itself: status, headers and body, such as a file |
| same, `Accept: text/event-stream` | One `step` event per step, then the final `state` |
| `POST /_kdeps/runs/<id>/approve` or `/reject` | Decide a step with `approval:` (see `references/resources.md`) |
| `POST /_kdeps/runs/<id>/cancel` | Stop a run that is not finished |
| `POST /_kdeps/runs/<id>/replay` | New run with the same event (`replayOf` in the answer) |
| `GET /_kdeps/batches/<id>` | The runs of a `webhook.items` batch |

The POSTs need `Authorization: Bearer $KDEPS_API_AUTH_TOKEN`. kdeps keeps runs
24h on disk; a waiting run survives a restart and a scale to zero.

## Interactive prompt (`interactive` source)

`interactive` under `deploy.input.sources` makes `kdeps run` a prompt: each
line runs the target resource with that line as `input('message')`. `repl:`
sets the prompt text and the session id:

```yaml
deploy:
  input:
    sources: [interactive]   # add api or file to keep those running too
repl:
  prompt: "You: "            # default "> "
  sessionId: llm-chat-session
```

`kdeps run --interactive` opens the same prompt for any workflow. With `apiServer:`, each
line is a request to the first route that the target answers, with the same `validations:`:
when the steps need one field, the line fills it; for more fields, type JSON
(`{"from": "en", "text": "hello"}`).

- The reply prints while the model writes it, with one line for each tool call. Ctrl+C stops
  one answer; on an empty prompt it exits.
- `/new` starts a new conversation, `/list`, `/run <actionId> key=value`, `/help`, `/quit`.
  The lines and the conversation stay between runs. Pasted text is one message.
- With `--dev`, the next line uses the files as you saved them.
- From a pipe, each line is one message, stdout has only the answers, and a failed line gives
  exit code 1: `echo "What is 12 * 7?" | kdeps run > answer.txt`.

## Reading input in resources

| Function | Use for |
|---|---|
| `get('q')` | Auto-detect: param, body field, prior resource output |
| `input('q')` | Strictly request inputs (params, headers, body, component `with:`) |
| `file('notes/*.md')` | Text of the files of the project by glob, as a list; not of uploads |
| `get('receipt', 'filepath')` | Path of the upload in the form field `receipt` |
| `request.files()` | Paths of all uploaded files |
| `request.file('name')` | Text of the upload in the form field `name`, or `nil` |
| `info('path')` | Request metadata: method, path, sessionId, filecount |

Component resources must use `input('name')`, not `inputs.name`.