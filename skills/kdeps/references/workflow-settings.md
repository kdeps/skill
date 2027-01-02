# Workflow Settings Reference

`workflow.yaml` configures how a workflow is served under `deploy:` (servers,
TLS, input sources, `runtime:`), its session store under `session:`, and its
stdin REPL under `repl:`. SQLite databases of the project go under `databases:`.
All of them are optional.

Contents (find a section by its heading, and read only that part):

- apiServer (HTTP API)
- webServer (static files / proxy)
- runtime (under deploy)
- Relative paths
- scale (scale to zero, Kubernetes)
- OpenTelemetry traces
- Databases
- SQL connections
- session (persistent session state)
- Limits on a run, and stops
- Tokens and cost
- Allowed hosts
- Company network (proxy and certificate)
- Personal data
- Limits on what an agent may do
- Update a running server
- input and repl
- Per-agent config overrides

## apiServer (HTTP API)

```yaml
deploy:
  apiServer:
    hostIp: "127.0.0.1"      # bind address; 0.0.0.0 for all interfaces
    portNum: 16395
    routes:
      - path: /api/v1/chat
        methods: [POST]       # GET, POST, PUT, PATCH, DELETE, OPTIONS, HEAD
        public: true          # optional: skip bearer auth for this route (browser
                              # frontends cannot hold a token); wrong tokens still 401
        background: true      # optional: answer 202 at once and work after that
    cors:
      allowOrigins: [http://localhost:16395]   # the pages that can call the API; other keys:
                              # allowMethods, allowHeaders, exposeHeaders,
                              # allowCredentials (needs origins by name),
                              # maxAge (a duration such as 1h)
    rateLimit:
      requestsPerMinute: 60
      burst: 10               # the most at once (no burst: the value of requestsPerMinute);
                              # per client (its token name, else its IP), for the whole
                              # server, never per route; wrong tokens count
    feedback: true            # people can rate an answer: references/running.md
    maxBodyBytes: 1048576     # 1 MB; 413 when exceeded; the default is 10 MB
    trustedProxies:           # honor X-Forwarded-For only from these CIDRs; list EVERY proxy:
                              # the client is the last entry not listed here
      - "10.0.0.0/8"
```

With `public: true`, always name the page in `cors.allowOrigins`. Without a `cors:` block,
each website that the user opens can send requests to the agent and read the answers, also
on `127.0.0.1`. With it, kdeps refuses a `POST`, `PUT`, `PATCH` or `DELETE` of another website
with `403`.

A route can have path parameters: `path: /api/users/:id` with `get('id')`, not
`{id}`. Write the same path in `validations.routes`; `rules` and `required` see `id`
as a query parameter. The more exact route answers: `/users/new` before `/users/:id`
before `/users/*`, and that route decides if `public: true` applies.

### Runs of minutes (`background: true`)

A browser or a proxy closes a silent request after 30 to 60 seconds. A background route
answers `202` with `{"run": "<id>", "status": "/_kdeps/runs/<id>"}` and the workflow goes on.
The steps do not change.

```bash
curl -H "Authorization: Bearer $TOKEN" "localhost:16395/_kdeps/runs/<id>?wait=30s"
# {"id":"...","state":"done","result":{...}}: ask again until done, failed or cancelled
```

- `/result` gives the answer as the route would (a PDF, a picture), `POST .../cancel` stops
  the run, and `Accept: text/event-stream` gives a `step` event for each step, then `state`.
  Each stream has a `ping` event every 15 seconds: skip it.
- For a step with `items:`, the state has `progress: {"step": "classify", "done": 120, "total": 400}`.
- The run and its result stay 24 hours, also after a restart. A named client sees only its
  own runs; a run of a `public: true` route needs only its id.
- 100 can run at the same time, or `maxConcurrent`; the next one gets 503. A `validations:`
  error is in the state of the run, not in the 202.
- `kdeps test`, MCP and A2A clients get the answer itself. To show the words of a model as it
  writes them, stream the route and leave `background:` out.

When `apiServer` is set, authentication is **required**. Never put the token in
`workflow.yaml`:

```bash
export KDEPS_API_AUTH_TOKEN=your-secret-token
# or set api_auth_token in ~/.kdeps/config.yaml
```

Clients send `Authorization: Bearer <token>` or `X-Api-Key: <token>`.

Give each user or program its own token when several call the agent:

```bash
kdeps config --add-client billing-app   # makes a token, saves it under api_clients, prints it
export KDEPS_API_CLIENTS="billing-app=TOKEN,alice=TOKEN"   # the same in a container
```

Rate limits and idempotency keys then count per client, the run log shows
`client:`, and `info('client')` is the name (empty for the main token):
`check: ["info('client') in ['billing-app']"]`. Restart `kdeps run` after a
change; remove the line of a client to take its token away.

`kdeps export openapi [path] --server URL --output FILE` writes an OpenAPI file for
the routes, with the `description:` of each route: read it before you share the file. It has the fields that `validations:` names (`required`, `rules`,
`params`), not one that a step only reads with `get()`.

A 429 has the seconds to wait in `Retry-After`; so has the 503 at `maxConcurrent`.
`/health` needs no token and has no limit. `/_kdeps/*` management routes use `KDEPS_MANAGEMENT_TOKEN`.

CORS preflight `OPTIONS` requests are answered before auth (browsers never
attach credentials to preflights), and auth failures carry CORS headers, so
browser clients can call the API cross-origin with a bearer token.
An `allowHeaders` list of your own replaces the default
(`Content-Type`, `Authorization`, `X-Api-Key`, `Accept`, `X-Requested-With`,
`X-Session-Id`, `Idempotency-Key`): keep the auth header in it.
(Requires a kdeps build from 2026-06-12 or later; older releases 401 the
preflight, which blocks all cross-origin browser requests.)

TLS (optional — omit for plain HTTP):

```yaml
deploy:
  certFile: /path/to/cert.pem
  keyFile: /path/to/key.pem
  apiServer:
    portNum: 443
```

Set `certFile` and `keyFile` together, or `letsEncrypt:` with a `domain:` that is a
host name only. `kdeps validate` refuses one without the other and a pair that does
not match. The session cookie is then `Secure`.

## webServer (static files / proxy)

Serves static assets or proxies upstream apps. Shares `rateLimit`,
`maxBodyBytes`, and `trustedProxies` with `apiServer`. Workflows that only
serve static files may set `metadata.targetActionId: none`.

```yaml
deploy:
  webServer:
    portNum: 8080
    routes:
      - path: /
        serverType: static          # or app (reverse proxy)
        publicPath: ./public
        spa: true                  # React, Vue: an unknown page answers index.html
      - path: /upstream
        serverType: app
        appPort: 9000               # proxy target on localhost
        command: "npm start"        # optional: kdeps starts the app and stops it at the end
        headers:                    # optional: set/override headers on proxied requests
          Authorization: "Bearer {{ env('UPSTREAM_TOKEN') }}"
```

- A page cannot use the microphone, the camera or the location, until you name it:
  `webServer: {permissions: [microphone]}` (`camera`, `microphone`, `geolocation`).
- A static route does not serve hidden files (`.env`) and does not list folders.
- An app route takes `path` off: `/app/users` reaches the app as `/users`. The app
  gets its public address in `X-Forwarded-Prefix`, `-Host`, `-Proto` and `-For`: use
  `ProxyFix` in Flask, `root_path="/demo"` in Gradio. Streamlit needs only
  `--server.headless true`.
- Let the app listen on `127.0.0.1`, on a port of its own. A request waits up to 60
  seconds for the app to start.
- When kdeps goes idle, the app stops too. Set `deploy.scale.min: 1` for an app that
  keeps data in memory.

Web routes are always **public** (no API auth) — a browser navigation cannot
send an `Authorization` header. API routes keep bearer-token auth even when a
wildcard web route like `/` also matches them.

When a workflow has **both** `apiServer` and `webServer`:

- **Different `portNum`** — two listeners: the web server serves its routes on
  its own port with no auth; the API keeps auth on its port.
- **Same or omitted `webServer.portNum`** — one listener: web routes merge onto
  the API port. Static assets stay public; API routes stay authenticated.

This is the pattern for a browser UI in front of a kdeps API: serve the UI
from `webServer`, call the API from the page with the bearer token.
(Public web routes and the honored web port require a kdeps build from
2026-06-12 or later; older releases merge everything onto the API port behind
auth.)

`headers:` values support `{{ env('VAR') }}` interpolation so secrets stay
out of the YAML; configured headers override same-name headers forwarded from
the client. Other expression functions are not evaluated in header values.

See `tests/fixtures/workflows/webserver/` (static only) and
`tests/fixtures/workflows/api-web/` (API + web UI in one workflow).

## runtime (under deploy)

```yaml
deploy:
  runtime:
    timezone: Europe/Amsterdam   # of now(), formatDate(), commands, loop.at and schedule.cron;
                                 # without it, the time zone of the computer
    pythonVersion: "3.12"
    pythonPackages: [pandas, requests]
    osPackages: [ffmpeg]
    installOllama: false  # true: the Ollama server is in the image; false: never. Left out: when a
                          # chat step uses Ollama
    env:
      MY_FLAG: "value"
```

Affects local `kdeps run` and Docker builds. Python packages install via `uv`.
A `python` step with no `packages:` and no `venvName:` gets `pythonVersion`,
`pythonPackages` and `requirementsFile`; a call with its own `packages:` gets only those.
`env:` applies on local runs too (an already-set process variable wins), and
becomes `ENV` directives in Docker images.

An unknown key under `apiServer`, `webServer`, `runtime` or `session` is a warning
in `kdeps validate`: kdeps ignores the key. So are `packages`, `repositories`, `args`,
`pyprojectFile` and `lockFile` under `runtime`: use `osPackages`, `pythonPackages`,
`requirementsFile` and `env`.

## Relative paths

A relative path means the folder where `kdeps run` runs. When a file that a step
reads is not there, kdeps looks in the project folder (the one with
`workflow.yaml`): `scriptFile`, `workingDir`, `requirementsFile`, `file()`, the files
that `file`, `git`, `load_document` and `http_request` read, and SQLite databases.
A step always writes relative to the folder where kdeps runs.

## scale (scale to zero, Kubernetes)

```yaml
deploy:
  scale:
    min: 0          # 0 = scale to zero: the first request starts a copy; 1+ = always up
    max: 5          # Kubernetes only
    idle: 5m        # stop the last copy 5m after the last request
    engine: knative # Kubernetes only: knative (default) or keda
```

With no `scale`, a workflow that one HTTP port can wake scales to zero. A
webhook or schedule listener wakes a sleeping workflow, but keeps one copy up
unless `min: 0` is set.

## OpenTelemetry traces

Set `OTEL_EXPORTER_OTLP_ENDPOINT` (OTLP over HTTP) and kdeps exports each run:
a `workflow <name>` span with a `step <actionId>` span per step. Optional
`OTEL_SERVICE_NAME` (default `kdeps`). The endpoint starts with `http://` or `https://`;
`kdeps run` prints it after `Traces:`.

### LLM backend default

Chat resources run on the **file backend (llamafile)** unless configured
otherwise: model aliases like `llama3.2:1b` resolve to Mozilla llamafiles,
auto-downloaded to `~/.kdeps/models` and self-served locally. No ollama or
other server is installed in images by default; the referenced llamafiles are
pre-baked instead. To use ollama, write `backend: ollama` on the chat step, or pin the
backend for all steps:

```yaml
deploy:
  runtime:
    env:
      KDEPS_DEFAULT_BACKEND: ollama
```

`kdeps build` then puts Ollama in the image, and the container downloads the models at its start.
Keep them with `-v ollama-models:/app/.ollama/models`, or build with `KDEPS_OFFLINE_MODE=true` to
have them in the image. When Ollama runs outside the image,
set `installOllama: false` and give the container `OLLAMA_HOST=http://HOST:11434`. Mount what
the agent saves (sessions, memory, saved values): `-v NAME-state:/home/kdeps/.kdeps`. The
`docker-compose.yml` of `kdeps build --to package` has that volume.

## Databases

A database of the project needs no server and no connection string. kdeps makes the SQLite
file and runs the setup files:

```yaml
databases:
  main:                    # connectionName: main, for sql steps and sql_read
    file: data/shop.db     # optional; default data/main.db
    setup: db/             # the .sql files of a folder in the order of their names, a file, or a list
```

- Each setup file runs once for a database. To change a table, add a file
  (`db/002-paid.sql`); a change in a file that ran before has no effect.
- `kdeps validate` tries the setup files and warns about a query with a table or column that
  is not there. `kdeps test` uses new, empty databases.
- The data stays out of packages and images; put data to ship in a setup file as `INSERT`.
  `docker-compose.yml` has a volume for it. On Kubernetes the file goes away with the pod: use
  a server there. `kdeps uninstall NAME` stops when the agent has data (`--delete-data`).
- `KDEPS_SQL_CONNECTIONS_MAIN_CONNECTION="postgres://..."` puts a server in the place of
  `databases.main`; kdeps does not run the setup files there.

See `tests/fixtures/workflows/store-data/`.

## SQL connections

Any other database is a connection (DSN, credentials). It lives only in
`~/.kdeps/config.yaml` under `sql_connections:`; a workflow names it with the `sql`
component's `connectionName`.

## session (persistent session state)

Keeps `set('key', val, 'session')`, `get('key', 'session')` and `session()`
from one request to the next. Each caller has their own values, held by the
`kdeps_session_id` cookie; `info('sessionId')` reads the id. A client that keeps
no cookies sends its own id in the `X-Session-Id` header (a random one, such as a
UUID: who has the id has the session). With no block,
kdeps uses `type: memory` and a `ttl` of 30 minutes.

```yaml
session:
  type: sqlite              # sqlite survives a restart; memory does not
  # path: /data/sessions.db # default ~/.kdeps/http-sessions/NAME.db (metadata.name)
  ttl: 7d                   # 30m (default), 24h, 7d, 1d12h; each read or write restarts it
  cleanupInterval: 5m       # expired session cleanup interval
```

`kdeps run` stops an idle workflow after 5 minutes, which clears `type: memory`
sessions. Use `sqlite`, or `deploy.scale.min: 1`. Only one process at a time
can open a session file: give each workflow its own `path`.

Log in and out: `renewSession()` gives the session a new ID and keeps its values,
`clearSession()` deletes them.

```yaml
before:                              # the login step, after its check:
  - renewSession()                   # an ID planted before the login is worth nothing
  - set('user', get('name'), 'session')
```

A client that sends `X-Session-Id` keeps its ID. Do not call `renewSession()` in a run
that already streamed chat text.

See `tests/fixtures/workflows/session/` and `tests/fixtures/workflows/web-app/`.

## Limits on a run, and stops

```yaml
deploy:
  limits:
    timeout: 60s       # stop a run after 60s
    concurrency: 4     # runs at once in one process; the others wait
    drain: 2m          # on a stop, the runs in progress get 2m to finish (default 60s)
```

- A stop (Ctrl+C, SIGTERM) takes no new requests. After `drain`, or at a second signal,
  kdeps ends the runs and their commands, and the callers get a `503`.
- `docker-compose.yml` and `kdeps build --to k8s` have a stop time that fits `drain`. Plain
  `docker stop` waits 10 seconds only: use `docker stop -t 85 NAME`.
- To hear about a failure, set `KDEPS_ALERT_TO`: `references/running.md`.
- When the workflow process crashes, open requests get a `502` and the next request starts
  it again. With `scale.min: 1`, `kdeps run` exits: use a restart policy.
- `GET /health` does not wake or keep up a sleeping workflow, and `rateLimit` and
  `maxConcurrent` do not apply to it. So a Docker health check does not keep memory sessions.

On a Linux server, use systemd: `KillMode=mixed`, `TimeoutStopSec` of `drain` and 15 seconds
more, `Restart=on-failure`, and `Environment=KDEPS_BIND_PORT=16395`, which makes a port in use
an error (without it, kdeps takes the next free port).

## Tokens and cost

`usage()` (see `expressions.md`), the log line `Run completed` and `kdeps usage` show the
tokens of model calls. kdeps knows no prices: set USD for 1 million tokens, from the price
page of the provider.

```bash
kdeps config --set llm.prices.MODEL.input=0.25 --set llm.prices.MODEL.output=2
```

```yaml
deploy:
  limits:
    tokens: {run: 50000, clientDay: 200000}   # also day, month; clientDay = one api_clients name
    cost: {day: 5, month: 100}                # USD; each cloud model needs a price, or its calls fail
```

At a limit, the next model call does not start and the step fails with `USAGE_LIMIT_REACHED`:
`429` for `day`, `month` and `clientDay`, `422` for `run`. Answer in another way with
`flow.onError` and `when: ["error.type == 'USAGE_LIMIT_REACHED'"]`. Calls at the same time can
end a little above a limit. Speech, pictures, rerankers and embeddings are not counted.

The history is in `~/.kdeps/usage`, with no prompts and no answers; `KDEPS_USAGE_DIR` moves it.
In a container, mount a volume there. `GET /_kdeps/usage` gives the same with the management token.

## Allowed hosts

```yaml
deploy:
  allowedHosts: [api.openai.com, "*.example.com", 10.0.0.0/8, local]   # [] = only this computer
```

With no list, a workflow can connect to any host. An entry is a host with no `https://`, port or
path; `local` is the local network. A list for the whole computer is `defaults.allowed_hosts`
in `config.yaml` or `KDEPS_ALLOWED_HOSTS`; a host must then be in both. It is no sandbox:
`python`, `exec`, `bash_exec`, browser tools and local MCP servers connect by themselves, and
`kdeps validate` names them. `kdeps run --plan` lists the hosts under `Connects to:`.

## Company network (proxy and certificate)

Settings of the computer, in `~/.kdeps/config.yaml`, not in `workflow.yaml`:

```bash
kdeps config --set network.proxy=http://proxy.example.com:8080
kdeps config --set network.no_proxy=.example.com,10.0.0.0/8    # hosts to reach directly
kdeps config --set network.ca_file=example-root-ca.pem         # root certificate, PEM or DER
kdeps doctor     # Network: reached ... through the proxy, or the cause and the fix
```

- They count for kdeps, its downloads and chats, and for the programs it starts: Python, uv, `curl`, `git`,
  Node. A variable of the shell or `.env` wins: `HTTPS_PROXY`, `NO_PROXY`, `KDEPS_CA_FILE`.
  Use `.env` for one project.
- A login: `kdeps secret set --global proxy_password`, then
  `kdeps config --set 'network.proxy=http://USER:${secret:proxy_password}@proxy.example.com:8080'`
  in single quotes. Write a special character in its `%` form (`%40` for `@`).
- `This computer does not trust "..."` in an error: the proxy opens HTTPS connections. Set `network.ca_file`.
- The proxy never gets a request for this computer. Databases and email connect without it.
- `resource_defaults.http.proxy` and the `proxy` of an `http_connections` entry are for `http_request` only.
- Chromium on Linux has its own list of certificates:
  `certutil -d sql:$HOME/.pki/nssdb -A -t C,, -n company -i example-root-ca.pem`.
- On Windows, kdeps gives the certificate to Node only. For Python `requests`, install `pip-system-certs`.
- `kdeps build` and `kdeps model-server build` use both settings. The image does not keep the proxy, but it
  has and trusts the certificate: build an image for people outside the company without `network.ca_file`.
  A build cannot reach a proxy on `127.0.0.1`; with Docker Desktop, use `http://host.docker.internal:PORT`.
  Give a container its proxy at the start: `docker run -e HTTPS_PROXY=...`.

## Personal data

- Hide it from a hosted model with `guardrails.mask` (see `references/resources.md`).
- kdeps keeps a conversation only for a chat with `loop.session`; `loop.keep: 30d` deletes old ones.
- A route that lets a visitor delete their data. Use an id that the caller cannot choose:

```yaml
# resources/forget-me.yaml
actionId: forgetMe
validations: {methods: [POST], routes: [/forget-me]}
before:
  - set('deleted', forgetChat(info('sessionId')))   # the same id as loop.session
  - clearSession()
apiResponse:
  response: {deleted: "{{ get('deleted') }}"}
```

  The `targetActionId` step answers each route: give it this route and `requires: [..., forgetMe]`,
  or the caller gets a 404. Let it read `get('deleted')`.

- `kdeps forget TEXT...` finds and deletes whole conversations, visitor sessions and recordings
  with a text, and single `'saved'` values. It also looks in what listeners keep and in
  typed prompts. It does not look in project folders, your databases, backups or at a provider.

See `tests/fixtures/workflows/personal-data/`.

## Limits on what an agent may do

`KDEPS_PERMISSION_MODE`, or `defaults.permission_mode` in `~/.kdeps/config.yaml`:

| Mode | Steps of the workflow | Tool calls of a model |
|---|---|---|
| `read-only` | only components that read: `search_local`, `read_file`, `web_search`, `sql_read`, ... | only tools that read |
| `workspace-write` | also `exec`, `python`, `file`, `sql`, `http_request`, ... | also file writes and `bash_exec` |
| `ask` | run without a question | a person approves |
| `danger-full-access` (default) | all | all |

`kdeps validate` names each step and tool that the mode refuses.

To change the tier of one tool or component, write `~/.kdeps/policy/permission.yaml` with only
that. The built-in policy stays for the rest:

```yaml
tools:                 # calls of a model
  bash_exec: T2        # a person approves each call, in every mode
  write_file: T3       # needs a token: kdeps token grant write_file --ttl 7d
resources:             # steps of a workflow, by component name
  exec: T3             # needs a token: kdeps token grant stage:exec
  http_request: T0     # also runs in read-only mode
```

T0 reads, T1 needs `workspace-write`. A file with `default: deny` replaces the built-in
policy: then list every tool. `kdeps validate` and `kdeps doctor` name mistakes in the file.
A shell command or script can still read `~/.kdeps`: refuse `bash_exec` and `python` when
that matters.

## Update a running server

`kdeps build --to package .`, then `PUT /_kdeps/package` with the `.kdeps` file and
`Authorization: Bearer $KDEPS_MANAGEMENT_TOKEN`. `PUT /_kdeps/workflow` takes one
`workflow.yaml` that holds every step inline. A push that fails `kdeps validate`
answers 422 and changes no file.

## input and repl

See `references/workflow-input.md` for `deploy.input` (api, file, interactive, listeners) and
`repl:` (stdin REPL for `kdeps run --interactive`).

## Per-agent config overrides

In `~/.kdeps/config.yaml`, override globals per workflow name:

```yaml
agents:
  my-agent:              # matches metadata.name
    llm:
      backend: openai
      openai_api_key: sk-...
```

A profile can also set `defaults`, `resource_defaults`, connections, `identity` and
`knowledge`. A variable of the shell or `.env` wins over the profile, and the profile over
the rest of the file. An agent that another agent calls gets only the connections,
`identity`, `knowledge` and `defaults.permission_mode` of its own profile.

```bash
kdeps config --agent my-agent                                    # its settings, and where each is from
kdeps config --agent my-agent --set defaults.permission_mode=ask  # change one
kdeps doctor                                                     # lists each mistake in config.yaml
```
