# Rules for every kdeps file

Read this before you write a manifest by hand: the rules that hold for workflows, components and agencies (models and backends, credentials, packages, top-level groups). `SKILL.md` is the entry point.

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
  `output('step')`, which gives `null`. In kdeps 3.47.0 and older, `get('step')`
  then reads a query value, body field or header named `step`, so a caller can
  set the result; from 3.48.0 on it gives `null` too.
- Chat models run on the **file backend (llamafile)** by default:
  `model: llama3.2:1b` is a registry alias, auto-downloaded to
  `~/.kdeps/models` (~1.1 GB once) and self-served locally - no LLM server
  install. `kdeps model --list [TEXT]` shows the aliases (quant variants like
  `llama3.2:1b-q6`, `llama3.2:1b-q8`). The **gguf backend** serves GGUF files
  via `llama-server` (llama.cpp): `backend: gguf`; look up a name with
  `kdeps model --list qwen --type gguf`.
  Ollama is an opt-in: `backend: ollama` in the chat step, or
  `runtime.env: {KDEPS_DEFAULT_BACKEND: ollama}`. An image then has Ollama.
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
