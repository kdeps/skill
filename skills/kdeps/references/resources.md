# kdeps Resource Action Reference

Full schemas for resources. A workflow resource has exactly one primary
action: `chat`, `agent`, or `component`. Everything else is a shipped
component called with `component: {name: <component>, with: {...}}`; its
inputs are listed below (from each component's `interface.inputs`).
`apiResponse:` may sit on the same resource to format its output into the
HTTP response. One resource per file (only the first YAML document in a file
is loaded). Common cross-cutting fields (`actionId`, `flow:` with
`requires`/`items`/`loop`/`onError`, `validations`, `before`, `after`) are at
the end of this file.

## chat (LLM)

Sends a prompt to a language model. The output is the response map (text at
`.message.content`), or the JSON itself with `harness.output.json: true` or a
`harness.output.schema`. Model goes in the resource; backend and API keys go in
`~/.kdeps/config.yaml` (`llm.backend`, `llm.openai_api_key`, ...).

```yaml
chat:
  model:
    name: llama3.2:1b        # llamafile alias (default file backend: auto-downloaded,
                              # self-served locally), a URL/path to a .llamafile,
                              # or "router" to delegate to config routing.
                              # kdeps model --list shows all aliases (-q4/-q6/-q8 quants)
    temperature: 0.7          # 0.0 deterministic .. 2.0 very random
    maxTokens: 1000           # hard cap on generated tokens; 0 = model default
    topP: 0.9                 # nucleus sampling threshold
    frequencyPenalty: 0.0     # -2.0 .. 2.0
    presencePenalty: 0.0      # -2.0 .. 2.0

    timeout: 60s              # limit of each call. A local model file then fails at once with MODEL_TIMEOUT
                              # (give it more time, or set retries:); other models are tried again
    cache: 1h                 # the same request gets the same answer for 1h, no model call
    subagent: gpt-6-luna      # the model of this chat's subagents (default: this chat's)
    streaming: true           # send the reply to a caller that accepts text/event-stream
                              # while the model writes it (every backend)

    # Sampling controls (may not be supported by all backends)
    candidateCount: 1         # number of candidate completions to generate
    n: 1                      # alias for candidateCount (OpenAI style)
    minLength: 10             # minimum response length in tokens (local and own servers)
    maxLength: 512            # maximum response length (alias for maxTokens)

    # Anthropic-specific
    promptCaching: true       # enable server-side prompt caching (beta header)
    anthropicExtendedOutput: true  # enable 128K output tokens
    anthropicBetaHeaders:     # custom Anthropic beta feature headers
      - "interleaved-thinking-2025-05-14"

    # Google AI / Vertex AI
    googleCachedContent: cachedContents/abc123  # name of a Google AI CachedContent resource
    googleHarmThreshold: 2    # safety filter: 0=unspecified 1=block-none 2=block-few 3=block-some 4=block-most
    googleCloudProject: my-gcp-project   # Vertex AI project ID
    googleCloudLocation: us-central1     # Vertex AI region

    # OpenAI compatibility
    openAILegacyMaxTokens: true  # use max_tokens instead of max_completion_tokens (older servers)

    # Ollama native options (activates native path instead of OpenAI-compat path)
    ollamaThink: true         # enable extended thinking (Ollama 0.9.0+, e.g. deepseek-r1)
    ollamaKeepAlive: 5m       # keep model loaded: "5m", "-1" (indefinite), "0" (unload)
    ollamaPullModel: true     # auto-pull model if not present
    ollamaPullTimeout: 10m    # timeout for model pull
  context:
    role: user                # user, assistant, system
    prompt: "{{ get('q') }}"

    contextLength: 32768      # tokens for prompt, history and answer; default 8192 for a
                              # local model. More needs more memory; a loop needs over 4000
    scenario:                 # sent before the prompt; instructions go in role: system
      - role: system
        prompt: You are a helpful assistant.
      - role: user            # an earlier turn, as an example
        prompt: "Is 7 a prime number?"
      - role: assistant
        prompt: "Yes."

    messages: "{{ get('history') }}"  # RUNTIME conversation history, evaluated per
                              # request: an array of {role, content} items
                              # ({role, prompt} also accepted) or a JSON-encoded
                              # array string. Roles: system, user, assistant.
                              # Inserted right before the final prompt message.
                              # Requires kdeps from 2026-06-12 or later.

    files:                    # images (the model needs vision) and text files
      - "{{ get('file', 'filepath') }}"   # "{{ info('files') }}" attaches all uploads

    fewShot:
      # examples: [{role: user, prompt: ...}, {role: assistant, prompt: ...}, ...]
      # from: "{{ fromCSV(file('examples.csv')) }}"   # records with prompt and answer
      selectK: 3              # how many examples to pick; without it, all go to the model
      embeddingModel: text-embedding-3-small  # embedding model for semantic few-shot selection
      embeddingBackend: openai                # backend for fewShotEmbeddingModel

    # Per-message cache control (Anthropic only)
    scenario:
      - role: system
        prompt: "You are a helpful assistant."
        cacheControl: ephemeral  # mark this message for server-side caching

  harness:
    output:
      json: true        # the output is the JSON; an answer with no JSON fails the step
      # schema: {type: object, properties: {...}, required: [...]}   # checked; implies json; see below
      # choices, translate, collect, extract, cite, write, query, themes: references/answer-forms.md
      keys:         # keys to extract from the JSON response
        - answer
        - confidence

    # Chain-of-thought and few-shot
    chainOfThought: true      # inject a CoT reasoning prefix into the system prompt
  tools:
    list:                    # let the LLM call other resources as functions
      - name: calculate
        description: Perform math
        script: calcResource  # actionId of the resource to invoke
        parameters:
          expression:
            type: string      # string, integer, number, boolean
            description: Math expression
            required: true

    components:           # opt-in allowlist: components as tools;
      - web_scraper           # explicit tools: entries take precedence
      - web_search

```

Output access: the output is the raw response map -- reply text is at
`get('id').message.content`. It also has `usage` (`promptTokens`,
`completionTokens`, `totalTokens`), `truncated: true` when the answer was cut at
`maxTokens`, `cached: true` when it comes from `model.cache`, `candidates` when the chat asks for more than
one, and `judges` when it has judges. With `harness.output.json: true` or a
`schema` the output is the parsed JSON (`get('id').answer`). Raw response also
via `llm.response('id')`.

kdeps takes the JSON out of a code fence or the text around it. The step fails
when there is none, when it is cut off (raise `maxTokens`), or when it does not
match the `schema`; `flow.onError` applies.

To sort, translate, collect details, read an invoice, answer from documents or tables,
write to a length, or find themes, do not write a schema and a long prompt: use the key of
`harness.output` for it (`references/answer-forms.md`).

Message order sent to the model:
`[scenario system items, system prompt, other scenario items, messages history, prompt]`.
A prompt with no value (`{{ get('q') }}` of a request without `q`) is a 400.
Prefer `messages:` over splicing a transcript string into `prompt:` — it
preserves role structure and avoids prompt injection via fake `Assistant:`
lines.

Caution: `get('history')` resolves memory and session storage **before** the
request body, so a session key named `history` silently shadows the
request value. Use a distinct name or `input('history')` (strictly request
data) if you also store conversation state server-side.

`context.files` takes images, text files (`.txt`, `.md`, `.csv`, code), and PDF, Word,
Excel, PowerPoint and OpenDocument files: the model gets their text below the prompt
(a sheet as CSV, the tables of a PDF as Markdown). A zip or tar archive gives the text of
each file under a heading with its name, and a saved email (`.eml`, `.msg`, `.mbox`) its
text and that of each attachment; a last line names what was not read. The whole file is
sent: for a long one, use `load_document` and send the parts that you need. A sound file
or a scanned PDF fails the step: read a scan with `ocr_pdf`. A picture that the model
services take (JPEG, PNG, GIF, WebP, upright, at most 3.7 MB and 8000 pixels a side) goes
as it is; kdeps turns a sideways photo upright, sends BMP and TIFF as PNG or JPEG, and
makes a larger picture smaller. HEIC and AVIF are an error (a 400 for an upload). A request without the upload is a 400; to make it optional, write
`"{{ default(get('file', 'filepath'), '') }}"`.

### An answer with fields (`harness.output.schema`)

```yaml
# resources/quiz.yaml
actionId: quiz
chat:
  model: {name: ministral3}
  context:
    prompt: "Three quiz questions about {{ get('topic', 'param') }}"
  harness:
    output:
      schema:
        type: object
        properties:
          questions:
            type: array
            items:
              type: object
              properties:
                question: {type: string}
                level: {type: string, enum: [easy, hard]}
              required: [question, level]
        required: [questions]
```

- A later step reads `output('quiz').questions[0].question`: the output is the parsed JSON, with
  no `.message.content`.
- Keep `type: object` and `properties:` at the top. With the fields straight below `schema:`,
  nothing is checked, and a small model gives the schema back as its answer. `kdeps validate`
  warns about it.
- Ask for the right option as text, not as its number: small models count badly.

### Long documents and long chats

Put the document in `rag.chunk.text` and only the task in the prompt. kdeps asks about
each part, some at the same time:

```yaml
chat:
  context:
    prompt: List the risks in this contract.
  rag:
    chunk:
      text: "{{ input('fileContent') }}"
      combine: true         # one answer from the answers to all parts; or your own instruction
      # size: 4000          # characters per part; the default fits the context of the model
```

Without `combine`, the answer is all replies in order. When `messages:`, tool results or a
`loop.session` get longer than the context, kdeps puts a summary in the place of the older
part. A prompt that is too long by itself fails with `MODEL_CONTEXT_TOO_LONG`: raise
`contextLength` or use `rag.chunk`.

### Keep answers (`model.cache`)

The request is the same when prompt, messages, model, tools and settings are the same. The
answers are in memory, shared by all callers, and gone at a restart. If an answer must differ
for each caller, put what makes it differ in the prompt. Not used with `loop:`.

### Notes from the knowledge vault (`rag`)

Every chat gets the notes of `~/.kdeps/notes` that match its prompt: names and
summaries, or with `noteText: true` their text too.

```yaml
chat:
  context:
    prompt: "{{ get('q') }}"
  rag:
    noteText: true       # default false
    # knowledge: false   # no notes for this chat
```

```bash
kdeps knowledge add "Refunds" "The refund window is 45 days."   # makes the vault the first time
kdeps knowledge recall "what is the refund window"              # what matches
```

All workflows of a computer share one vault. For a public chat, set `knowledge: false`, or
give the agent its own: `agents.<name>.knowledge.vault` in `config.yaml`, or
`KDEPS_KNOWLEDGE_VAULT`. An image holds no vault: mount it.

### Judges

```yaml
chat:
  context:
    prompt: "Write release notes for {{ get('v') }}"
  guardrails:
    judges:
      - name: accuracy
        criteria: Every claim is supported by the prompt.   # a model reads the answer
      - name: no-todo
        graders:                                            # a check without a model
          - {kind: not_contains, pattern: TODO}   # exact, contains, regex, json, expr
```

A rejected answer is revised (2 reviews by default). Read the decision in a later
step, or an answer that never passed goes out like any other:
`check: [get('notes').judges.approved]`. `judges` in the output also has `reviews`,
`feedback` and `noVerdict`. With JSON output it is not there; look in the log.

### Hide personal data (`guardrails.mask`)

```yaml
chat:
  model: {name: gpt-6-luna, backend: openai}
  context:
    prompt: "Answer this customer: {{ get('q') }}"
  guardrails:
    mask:                                  # or `true` for every kind, or a list such as [email, phone]
      kinds: [email, phone]                # also iban, card, ssn, ip; left out = all
      words: ["{{ get('name') }}"]         # kdeps does not know which words are names
      patterns: {CUSTOMER: 'C-\d{6}'}      # C-123456 becomes [CUSTOMER_1]
```

The model gets `[EMAIL_1]`, and the answer and the arguments of tool calls have the real
value again. It covers the history, tool results, judges and `loop:`. It can miss a value,
and pictures go out as they are. PyBot runs on this computer, so it gets the values. For a
text that goes to a log or a database, use `mask(text)`. In an eval, `assert.steps.ID.prompt`
is what the model got.

### Models and providers

```yaml
# ~/.kdeps/config.yaml: a server of your own
llm:
  backend: openai                          # the protocol
  base_url: http://192.168.1.50:8000/v1    # no key, unless the server asks for one
```

- `kdeps model-server client-config --save --url http://192.168.1.50:8000/v1` writes these lines
  and keeps the rest of the file. A second `llm:` block, or any YAML error, stops every run.
- `kdeps model NAME` sets the model of each chat step. NAME can be a file or a URL. When
  `config.yaml` points to Ollama or your own server, the name goes there; `--backend file`
  picks the local copy.
- Local names: `kdeps model --list TEXT`. `qwen3` is a chat model; the safety classifier is
  `qwen3guard`.
- `kdeps model-server run --engine ollama --model llama3.2` starts such a server in Docker.
  `--model` of the llama.cpp and llamafile engines is a catalog name, a URL or a
  file (`--model ./my-model.gguf`), also in `kdeps model-server build`. Start it with
  `LLM_API_KEY=...` and each client needs that key (401 without it); set it as
  `openai_api_key` on the clients.
- `strategy: fallback` with `models:` tries the routes in `priority` order. A chat
  uses it with `model: {name: router}`. `strategy: round_robin` gives each subagent of a
  `loop.subagents` chat the next route of `llm.models`, so three model servers share the
  subagents; a route without a `base_url` of a running server is left out.
- `kdeps validate` stops on an unknown `backend:`, a bad `timeout:`, an unknown output
  parser, and `name: router` with no `llm.models`. A wrong key in `config.yaml` is a
  warning.
- Current defaults: `gpt-6-luna`, `claude-sonnet-5-5`, `gemini-3.8-flash`,
  `openai/gpt-oss-120b` (Groq), `grok-4.7`, `sonar`. GPT-5 and GPT-6, and Claude Opus 4.7
  or later, take no `temperature`: kdeps leaves it out with a warning.

### Tools the model can call (`tools.list`)

Each entry has a `name` (letters, digits, `_`, `-`; unique) and at most one of
`script:` (an actionId), `mcp:` and `a2a:`. With none of them, it is the kdeps
tool of that name (`web_search`, `calculator`).

- The tool step reads an argument with `get('name')`. Arguments last for one call.
- `parameters.<name>` takes `type` (string, number, integer, boolean, object,
  array), `description`, `required`, `default` and `enum`. kdeps checks them
  first: a missing or wrong argument is an error for the model, which can retry.
- `flow.requires`, `validations.check`/`skip`, `approval:` and `flow.onError` of
  the tool step count on each call, so a risky tool can ask a person first.
  `validations.required`/`rules`/`routes`/`methods` do not apply to a tool call.
- The tool step needs no `requires:` edge. It must not require the chat that calls it.
- `kdeps run` logs each call with its name and duration, without the arguments.
- `tools.components` runs a component as a `component:` step does, with the
  model's arguments as `with:`; kdeps does not evaluate `{{ }}` in them.

### Skills and GitHub repositories (`tools.skills`, `repo`)

```yaml
chat:
  context:
    prompt: "{{ get('q') }}"
  tools:
    skills: [skills, acme/skills/deploy@v1.2.0]   # a local folder, or a GitHub ref; a local path wins
  repo:                      # beside the groups, not under tools:
    - acme/skills            # has SKILL.md files: they join tools.skills
    - acme/handbook@main     # has none: its README.md joins the system prompt
```

A local skill is a folder with a `SKILL.md`, or one `.md` file with `name:` or
`description:` at its top. Public repositories only. The text goes to the model as instructions: name only
repositories you trust, and pin a full commit id when it must not change. Start
each `SKILL.md` with `name:` and `description:` in its front matter: the model reads
the description to choose the skill. A path with no skill is an error. Ref
forms and the cache are in `workflow-input.md`.

### Agent loop (`chat` with `loop:`)

A `chat` makes one model call unless `loop:` turns on the kdeps agent loop:
the model calls built-in tools over many rounds, then answers, and the next
resource runs. This `loop:` sits directly under `chat:`. It is not the
resource-level `flow.loop` (`while:`), which repeats a whole resource.

`loop:` takes three forms:

| Form | Meaning |
|---|---|
| left out, or `loop: false` | one model call (the default) |
| `loop: true` | the agent loop with its defaults (same as `loop: {}`): every built-in tool |
| a mapping (`tools:`, `maxRounds:`, `session:`, `keep:`, `memory:`) | the agent loop with those rules |
| `tools: none` in the mapping | no tools: the loop only keeps the conversation of `session:` |

```yaml
chat:
  model:
    name: ministral3            # llama3.2 calls no tools
  context:
    prompt: "{{ get('q') }}"
  loop:
    tools: [read_file, edit_file, bash_exec]  # built-in tools by name; omit to offer ALL of them
    maxRounds: 25                             # model calls per request, the answer included; 0 = the agent default
    session: "{{ get('session') }}"           # same id = same stored conversation; omit for a fresh one
    keep: 30d                                 # delete a conversation 30 days after its last message
    memory: true                              # facts that last across sessions, in ~/.kdeps/notes; default off
```

- `session:` keeps one conversation, in `~/.kdeps/sessions`; without it nothing is saved.
  `forgetChat(id)` deletes one. `compact: "{{ get('compact') }}"` lets a request make it
  shorter: when it is true, no turn runs and the reply is the summary. `memory: true` keeps facts for the project (the
  folder where kdeps starts), shared by all callers: never for a public chat.
  `kdeps run --memory` turns it on for each loop that does not set `memory:`.
- To let a loop ask for one denied call (`KDEPS_PERMISSION_MODE=read-only`), add
  `approval_request` to `tools`. It gives an id; `kdeps approve apt-1` allows that one call.
- The output has the plain chat shape: the reply is at `get('id').message.content`.
- File tools stay inside the workspace (the working directory of `kdeps run`,
  or `KDEPS_WORKSPACE_ROOT`). For another path, and for the keys and limits in
  `~/.kdeps`, the run waits for a person: `kdeps approve` lists the path.
- A model cannot use `http_request` to call the kdeps API of its own process.
- The loop uses the rest of the chat too: `context.scenario`, `context.messages`,
  `context.files`, the settings under `model`, and `harness.output`. For history,
  set `session:` or `context.messages`, not both.
- The model of a loop can also call your own steps, components, MCP servers and A2A agents:
  write them under `tools.list` and `tools.components`, as in a chat without a loop. A name
  from `components/` can also go in `loop.tools`. With `loop.tools: none`, only those are left.
- The loop ignores `tools.list: auto`, `tools.choice`, `tools.maxRounds` and `rag.chunk`;
  `kdeps validate` warns about them. Use `loop.tools` and `loop.maxRounds`.
- A repeated read, search or command runs again after a call that can change something, so
  an agent sees that its fix works. A call that acts (`email_send`) runs once.
- `subagent` hands a task to a fresh chat with only the read-only tools. Two or more in one
  reply run at the same time; `model.subagent` gives them a smaller model.
  `loop.subagents` changes what they can do: see below.
- A tool that `loop.tools` names installs the first time `kdeps validate` or
  `kdeps run` reads the workflow. An unknown name fails validation and shows
  the nearest tool name.
- To answer questions from a database, use `tools: [sql_read]`. It reads `databases:` of
  `workflow.yaml` and `sql_connections` of `~/.kdeps/config.yaml`, and cannot change data.
- Always list `tools:` when the prompt carries text you do not control (a
  webhook body, an email, a web page): with no list, the model can call
  `bash_exec` and `edit_file`.
- Use the agent loop for open-ended tasks. For a fixed sequence of steps, keep
  separate resources joined by `flow.requires`: they are deterministic.

### Subagents that change files (`loop.subagents`)

```yaml
chat:
  loop:
    tools: [read_file, edit_file, write_file, bash_exec]
    subagents:
      tools: all         # read-only (default) | all: every tool of this loop
      parallel: 8        # how many run at the same time (default 4)
      maxRounds: 50      # tool rounds of each one (default 20 for read-only, 200 for all)
      workspace: copy    # copy (default): each one in its own git worktree | shared: one folder
      workers: []        # addresses of `kdeps worker` on other computers
```

- With `copy`, kdeps merges the changes of a subagent into your folder when it is done and
  does not commit them. When a file has other changes on the same lines, or the subagent
  fails, all its work goes to a branch `kdeps/subagent-...` and the chat gets the name.
- The copy starts with the files as they are, changes that are not committed too. Files
  that git ignores (`node_modules`, `.env`) are not in it. It needs git 2.38 or later.
- In a folder that is no git repository, the subagents work in that folder, one after the
  other; `workspace: shared` runs them at the same time.
- A copy is not a sandbox: a command reaches the whole computer. The permission mode and
  the policy file count for each call. Each subagent makes its own model calls.
- `KDEPS_WORKER_KEY=... kdeps worker --host 0.0.0.0` (port 8200, `--parallel 4`) runs
  subagents for a chat on another computer that names it in `workers:`; it needs
  `tools: all`, `workspace: copy` and the same key on both. Only built-in tools work there,
  the keys of model providers are not sent, a chat with `mask` cannot use workers, and the
  key and the files travel as plain text: use a private network.

### Stream the reply (`model.streaming`)

With `streaming: true`, a caller that sends `Accept: text/event-stream` gets
the reply while the model writes it. Any other caller gets the usual JSON.

| Event | Data |
|---|---|
| `text` | `{"actionId": "chat", "text": "..."}`: the next piece of the reply |
| `restart` | drop the text of this `actionId`: the model answers again |
| `done` | the full answer, the same JSON a caller without a stream gets; last event |
| `error` | the full error answer, when the request fails after the first `text`; last event |

- A request that fails before the first event gets the usual error status and JSON.
- Every chat with `streaming: true` sends its text, not only the last step. Set
  it only on the chat whose text the caller may see.
- No `text` events come from a chat with judges, JSON output, an output parser
  or `streamThinking`; the caller gets only `done`.
- In a browser, read the body of `fetch`: `EventSource` cannot send a `POST`.

## http_request (component)

Make an HTTP request through the kdeps API.

```yaml
component:
  name: http_request
  with:
    url: "..."                   # required: URL to request
    query: {}                    # Query parameters; values are encoded, a list repeats the name, a missing value is left out
    method: "..."                # HTTP method (default GET)
    timeout: "..."               # Request timeout, for example 30s
    headers: {}                  # HTTP headers as key-value pairs
    data: {}                     # Request body: JSON, or the format of the Content-Type header (form, or text as written)
    files: {}                    # Multipart form file fields; each value is a file path, data entries become text fields
    failOnError: false           # Treat a non-2xx response as an error instead of returning it
    saveTo: "..."                # Absolute path to stream a 2xx response body into; returns savedTo and bytes
    retry: {}                    # Retry block with maxAttempts (3), backoff, maxBackoff and retryOn status codes. No block: one attempt
    cache: {}                    # Cache block with ttl and key; presence enables response caching
    connectionName: "..."        # Named connection in ~/.kdeps/config.yaml supplying auth and proxy
    accountName: "..."           # Named account under the agent identity; resolved as Basic Auth
    followRedirects: false       # Follow redirects; leave unset to follow, false to stop at the first 3xx
    # pages: true                # Every page of a list, as one list in data (not with saveTo). Also a number (the most pages) or a block
    tls: {}                      # TLS block with insecureSkipVerify, certFile, keyFile and caFile
```

A later step reads the result with `get('fetch')` (the `actionId` of the step):

```yaml
get('fetch').statusCode      # 200
get('fetch').data            # the JSON body, parsed: get('fetch').data.price
get('fetch').body            # the body as text
get('fetch').headers
```

Put request data in `query:`, not in `url:`:

```yaml
url: https://api.example.com/search
query:
  q: "{{ get('q') }}"          # "red shoes & hats" goes out as red+shoes+%26+hats
  tag: [new, sale]             # tag=new&tag=sale
```

To retry and then answer with a fallback in place of a 500, put the retries in
the request and the fallback in `onError`:

```yaml
actionId: fetch
component:
  name: http_request
  with:
    url: "{{ env('RATE_URL') }}"
    timeout: 5s
    failOnError: true            # a 4xx or 5xx fails the step, so onError runs
    retry:
      maxAttempts: 3             # in total, the first request included
      backoff: 1s
      retryOn: [429, 503]        # a refused or timed-out request is retried too
flow:
  onError:
    action: continue             # after the last attempt: go on, no 500
    fallback: {failed: true}     # what get('fetch') gives then
```

Do not also set `onError: retry` on this step: the two multiply.

Without `retry:`, a request is sent once, unless `resource_defaults.http.retry_max_attempts`
in `~/.kdeps/config.yaml` sets a default (not for POST and PATCH). `retry:` waits `backoff`, then twice that each time, and obeys `Retry-After`;
without `retryOn` it retries 429 and 5xx. A misspelled key in `retry:`, `cache:` or
`tls:`, a `timeout:` that is not a duration, and a `connectionName` that is not set
fail the step.

`cache.ttl` is a duration (`30s`, `5m`, `7d`); any other text fails the step, and
no `ttl` keeps the response until the process stops. Without `cache.key`, calls
share a response when method, URL, headers and body are the same: a header that
changes in each call stops the reuse, so set a `key`. All calls with one `key`
share a response, so never use a fixed key for one user's data. A status of 400 or
higher is not cached.

### Every page of a list (`pages`)

```yaml
actionId: issues
component:
  name: http_request
  with:
    url: https://api.github.com/repos/kdeps/kdeps/issues
    query: {per_page: 100}
    pages: true                  # or pages: 10 for at most 10 pages (default: at most 100)
```

`get('issues')` then has `data` (one list with the items of all pages), `count`, `pages`,
`complete` and, when `complete` is false, `stopped` (why). It has no `body`. kdeps finds the
list and the next page by itself: a `Link` header with `rel="next"`, an address of the next
page in the body (`next`, `links.next`, `@odata.nextLink`), a cursor (`next_cursor`,
`nextPageToken`, `paging.cursors.after`), `total_pages`, or a `page` or `offset` parameter of
`query:` that it counts until a page is empty. When it finds none, the error names the key
to set. For an API with its own way, write a block:

```yaml
    pages:
      items: data                # the path of the list in each response
      next: data[-1].id          # the value that leads to the next page ...
      param: starting_after      # ... and the query parameter that takes it
      more: has_more             # stop when this is false
      # by: offset   max: 100   maxItems: 500   wait: 500ms
```

- Test `get('issues').complete` before you use the list as the whole list. A page that
  fails keeps the items so far: `complete: false`, `stopped: "page 3 answered 502 Bad
  Gateway"`. With `failOnError: true` the step fails.
- A page with 429 or 5xx is tried 3 times, also without `retry:` (GET only).
- The next page must be on the same host. `pages:` with `saveTo:` is an error, and with
  `loop:` on the step a warning. A cursor that goes in a POST body is not followed.

## sql (component)

Run SQL against PostgreSQL, MySQL/MariaDB, SQLite, SQL Server or Oracle - one query, or several in a transaction.

```yaml
component:
  name: sql
  with:
    connectionName: "..."       # required: Name under databases: in workflow.yaml, or under sql_connections in ~/.kdeps/config.yaml (postgres://, mysql://, sqlite://, sqlserver://, oracle://)
    query: "..."                # The statement; placeholders $1, ?, @p1 or :1 all work with every database
    params: []                  # Values in order; a list fills IN ($1); a map fills :name placeholders
    transaction: false          # Run the one query in a transaction
    queries: []                 # Statements of one transaction (always all or nothing): [{query, params}] or [{query, paramsBatch: [[...], [...]]}]
    format: "..."               # SELECT result shape: '' or table (rows), row (the first row, or null), json (a JSON string), csv
    timeout: "..."              # Statement timeout as a duration (default KDEPS_SQL_TIMEOUT, else 30s)
    maxRows: 0                  # SELECT rows to return at most (default KDEPS_SQL_MAX_ROWS, else 1000)
```

A `SELECT` with the default format returns the same envelope for 0, 1 or
many rows. Read one row as `get('id').data[0]`, or set `format: row`: the output is then
the row (`get('id').name`), or `null` when there is none.

```yaml
# get('findUser') after: SELECT id, name FROM users WHERE id = $1
rowsAffected: 1                 # the number of rows in data
columns: [id, name]
data:
  - {id: 7, name: ann}          # get('findUser').data[0].name is "ann"
```

```yaml
# a duplicate answers 409; the step after it reads get('addUser').duplicate
flow:
  onError:
    action: continue
    when: ["error.type == 'CONFLICT'"]     # VALIDATION_ERROR: the database refuses a value
    fallback: {duplicate: true}
```

`kdeps validate` and `kdeps run` fail while a named connection is not set. The
error names the variable to export:
`export KDEPS_SQL_CONNECTIONS_MAIN_CONNECTION=<secret>`, then
`Error: missing runtime configuration: sql connection "main"`.

Put every value in `params:` and keep `query:` a fixed string. Never build the
statement with `{{ }}`: a request value spliced into SQL text is an injection.

```yaml
query: "SELECT * FROM orders WHERE customer = $1 AND status = $2"
params: ["{{ get('customer') }}", "{{ get('status') }}"]
```

```yaml
query: "SELECT * FROM orders WHERE total >= :min AND id IN (:ids)"
params: {min: 30, ids: "{{ get('ids') }}"}     # names; a list fills IN
```

- More rows than `maxRows` (default 1000): the result has `truncated: true`.
- The output of one `sql` step can be the `paramsBatch` of another, with
  placeholders named after its columns: `VALUES (:id, :name)`.
- In SQLite, a transaction that writes waits for its turn, up to `timeout`.
- To change only the fields that are in the request: `SET item = COALESCE($1, item)`.
- A failed connection or statement fails the step; use `flow.onError` for it.
- A PostgreSQL server on another host with no TLS needs `?sslmode=disable`.

## python (component)

Run a Python script through the kdeps API.

```yaml
component:
  name: python
  with:
    script: "..."              # Inline Python source. Use scriptFile instead to run a file
    scriptFile: "..."          # Path to a .py file: in the working directory, else in the project folder
    args: []                   # Arguments passed to the script after the script path or -c
    env: {}                    # Extra environment variables as key-value pairs; the process environment is inherited
    stdin: "..."               # Text that the script reads from sys.stdin; a list or an object goes in as JSON
    timeout: "..."             # Hard stop for the script and the programs it starts, for example 30s
    venvName: "..."            # Name of a dedicated virtual environment; omit to share the default one
    pythonVersion: "..."       # Python version for the venv; defaults to deploy.runtime, KDEPS_PYTHON_VERSION, then 3.12
    packages: []               # Python packages installed into the venv; defaults to those of deploy.runtime
```

The output is what the script prints: a JSON object or list as data, anything else
as text.

A `python` step needs `uv` on the `PATH`: kdeps makes the virtual environment with
it. Without it, the step fails with `exec: "uv": executable file not found`.

Pass request data and other steps' output in `env:` and read it with
`os.environ`. Do not paste `{{ get(...) }}` into `script:`: a quote in the data
breaks the script and a caller can send code that runs. `kdeps validate` warns
about it. The same goes for `exec` (`command:`).

```yaml
component:
  name: python
  with:
    script: |
      import json, os
      q = os.environ.get("Q", "")
      print(json.dumps({"length": len(q)}))
    env:
      Q: "{{ get('q') }}"     # a map or list is passed as JSON text: json.loads it
```

One argument or one environment variable holds about 128 KB on Linux; more stops the step
with `argument list too long`. Give large data, such as the rows of a `sql` step, in
`stdin: "{{ get('readRows').data }}"` and read it with `json.load(sys.stdin)`.

## exec (component)

Run a shell command through the kdeps API.

```yaml
component:
  name: exec
  with:
    command: "..."          # required: Command to run; sh -c on Unix, cmd /C on Windows, unless args are given
    args: []                # Arguments for command. When set, command runs directly instead of through a shell
    env: {}                 # Extra environment variables as key-value pairs; the process environment is inherited
    workingDir: "..."       # Directory the command runs in. Default: the kdeps process working directory
    timeout: "..."          # Hard stop for the command, for example 30s
    failOnError: true       # false: a command that fails or times out returns its result
```

The output has `stdout`, `stderr`, `exitCode`, `success` and `timedOut`. By default a
non-zero exit fails the step with the end of stderr in the message. To read the
exit code as an answer (`grep`, `diff`, a test run), set `failOnError: false` and
test `get('id').success`.

## file (component)

Structured filesystem operations (read, write, patch, list, delete, exists, mkdir, copy, move, append).

```yaml
component:
  name: file
  with:
    operation: "..."           # required: read, write, patch, list, delete, exists, mkdir, copy, move or append
    path: "..."                # Target file or directory (the destination for copy and move); a relative path to read: the working directory, else the project folder
    source: "..."              # Source path for copy and move
    content: "..."             # Text to write or append
    patch: "..."               # Unified diff applied by patch
    encoding: "text"           # text (UTF-8), base64 (read), or a name: shift_jis, windows-1251, utf-8-sig (CSV for Excel)
    pattern: "..."             # Glob on entry names for list (e.g. *.go)
    recursive: false           # list walks subdirectories
    backup: false              # write and patch copy the existing file to <path>.bak first
    dryRun: false              # Report what a changing operation would do without doing it
    mode: "..."                # Octal permissions for write (default 0644) and mkdir (default 0755)
    appendNewline: false       # write and append end the content with a newline
```
## git (component)

Structured git operations (status, diff, log, show, branch, remote, add, commit, checkout, init, clone, push, pull).

```yaml
component:
  name: git
  with:
    operation: "..."        # required: status, diff, log, show, branch, remote, add, commit, checkout, init, clone, push or pull
    workingDir: "..."       # Repository directory (clone - the target directory); default the current directory
    paths: "..."            # Space-separated paths for add, checkout, diff, log (add defaults to .)
    message: "..."          # Commit message (commit)
    branch: "..."           # Branch for checkout, push, pull; push and pull default to the current one
    create: false           # Make the branch, then switch to it (checkout)
    staged: false           # Show the staged changes (diff)
    url: "..."              # Repository URL (clone)
    remote: "origin"        # Remote for push and pull
    args: "..."             # Extra space-separated git arguments (show)
    maxCount: 10            # Commits to list (log)
    dryRun: false           # Report what a write operation would do without doing it
```

`commit` returns `hash` and `branch`, and fails when there is nothing to commit. The first
`push` of a branch sets its upstream.

## web_scraper (component)

Fetch a page through the kdeps API.

```yaml
component:
  name: web_scraper
  with:
    url: "..."        # required: Page URL
```

The output is the text of the page: lists as `- text`, table rows as `a | b`, code
with its line breaks, and links as full URLs. Menus and scripts are left out.

## browser (component)

Drive a real browser with Playwright. The first call downloads the engine's browser.

```yaml
component:
  name: browser
  with:
    url: "https://example.com/reports"
    sessionId: reports            # keep cookies and the page between calls
    actions:
      - {action: fill, selector: "#q", value: "march"}
      - {action: press, key: Enter}
      - {action: download, selector: "a.csv"}   # result has file, name, size
    extract: main                 # text of this selector goes in output text
    engine: chromium              # or firefox, webkit; chrome, msedge: the installed one
    acceptDialogs: false          # true presses OK in dialogs; the default is Cancel
```

Steps: `navigate`, `click`, `check`, `uncheck`, `hover`, `clear`, `fill`, `type`, `select`, `upload`, `download`, `press`, `scroll`, `evaluate`, `screenshot`, `wait`, `tab`.
A click can open a new tab: go there with `{action: tab, value: last}`. A selector must
match one element; add `>> nth=0` to take the first.
Without `outputFile`, `download` saves to `~/.kdeps/browser-sessions/downloads/<sessionId>/`.
The output is `{success, url, status, title, text, hash, changed, sessionId, actionResults}`,
plus `tabs` and `dialogs` when there are any. A 404 page does not fail the step: check
`get('page').status < 400`. The value of a password field is `********`.

## browser_session (component)

Open, list or close a long-lived Chromium with a CDP URL and a live view.
A `browser` call with the same `sessionId` drives that window.

```yaml
component:
  name: browser_session
  with:
    action: open                  # open, list, close or replays
    sessionId: reports
    viewport: {width: 1280, height: 800}
    record: true                  # at close, an MP4 goes to ~/.kdeps/browser-sessions/replays/<sessionId>/
    idleTimeout: 5m               # stop with no client for 5m; 0 keeps it open
```

`open` returns `cdpUrl`, `webSocketDebuggerUrl` and `liveViewUrl`. `replays` lists the MP4 files of a `sessionId`.

## computer_use (component)

Do a task on this computer's screen with Agent S. It needs a vision model; the default is OpenRouter (`OPENROUTER_API_KEY`).

```yaml
component:
  name: computer_use
  with:
    task: "Open the Downloads folder and sort it by date"
    maxSteps: 15                  # stop after 15 steps
    outputDir: ./steps            # one screenshot per step
```

The output is `{success, finished, failed, steps, screen}`.

## web_search (component)

Search the web through the kdeps API.

```yaml
component:
  name: web_search
  with:
    query: "..."       # required: Search query
    limit: 5           # Maximum number of results
    format: json       # a list: get('find')[0].url; default text, for a prompt
```

No results is not an error (an empty list). When DuckDuckGo blocks the caller, as it often
does in a data center, the step fails: use `exa_search` (`EXA_API_KEY`), which has the same
inputs and gives `highlights`, the passages that match.

## search_local (component)

Search local files through the kdeps API.

```yaml
component:
  name: search_local
  with:
    query: "..."             # Search term. A query or a glob is required
    path: "..."              # Directory to search. Empty searches the working directory
    glob: "..."              # File glob filter, for example *.go
    limit: 3                 # Maximum number of results
    index: false             # Ranked search with an index; each search first reads new and changed files
    fuzzy: false             # Fuzzy (Levenshtein) matching when index is true
    maxDistance: 2           # Maximum edit distance for fuzzy matching
    indexDBPath: "..."       # Index database path; defaults to the folder's kdeps data dir
    graphBoost: false        # Re-rank indexed results using the folder's reference/topic graph; requires index
```
## embedding (component)

Run one embedding operation through the kdeps API.

```yaml
component:
  name: embedding
  with:
    operation: "..."             # required: index, search, upsert, replace, delete, vectorize, embed_query or rerank
    text: "..."                  # Text to index, search for, upsert or delete
    documents: []                # More texts in one call: the documents of load_document or site_read
    keep: []                     # replace: sources whose texts stay as they are
    source: "..."                # File or URL the text came from (index, upsert); search returns it
    collection: "..."            # Collection (namespace) inside the local embedding database
    dbPath: "..."                # Path to the SQLite embedding database; defaults come from the embedding defaults
    limit: 0                     # Maximum number of search results
    inputs: []                   # Texts to embed for vectorize and embed_query
    model: "..."                 # Embedding model, for example text-embedding-3-small
    backend: "..."               # Embedding backend: openai, ollama, google
    baseURL: "..."               # Custom base URL for an OpenAI-compatible backend
    rerankQuery: "..."           # Query the candidate documents are ranked against (operation rerank)
    rerankDocuments: []          # Candidate documents to rerank (operation rerank)
    rerankTopN: 0                # Number of top reranked results; 0 returns all
```

`search` matches keywords, not meaning: a text matches when it holds any word
of the query, and rare words count most. `results`, `scores` (0 to 1) and
`sources` have the same order, best first, and so has `places` (the headings, page or row
of each text). `replace` makes the collection hold only the
`documents` of the call, and gives `count`, `added` and `removed`: use it to fill an index
again, so the old text of a changed page does not stay.
## agent (inter-agent delegation)

Runs another agent's full workflow and returns its `apiResponse.response`.
Used inside agencies.

```yaml
agent:
  name: summariser-agent      # metadata.name in the target's workflow.yaml
  params:                     # readable inside the target via get('key')
    text: "{{ get('body') }}"
```

Output access: `output('callerActionId')` or `get('callerActionId')`.

- When the target fails, or answers `success: false`, the step fails with its message
  and status code. With `flow.onError`, read `error.message`, `error.statusCode` and
  `error.details.response`.
- `name:` can be an expression: `name: "{{ get('classify') }}"`.
- kdeps stops a chain of more than 16 calls. Give one step of a circle a
  `validations.skip`.

## component

Invokes a component (custom from `components/` or installed from the
registry). `with:` is validated against the component's `interface.inputs`:
missing required input = error; unknown key = warning, ignored; omitted
optional input = default applied.

```yaml
component:
  name: web_scraper
  with:
    url: "https://example.com/article"
```

Output access: `output('callerActionId')` -- scoped to the caller, so the same
component can be called from multiple resources independently. It is
`interface.output`, else the output of `metadata.targetActionId`, else that of the last
resource that ran. The values of an `apiResponse` are under `.data`. An answer with
`success: false` fails the calling step; use `flow.onError` to go on. Calls between
components stop at 32 deep.

Inside component resources, read caller-supplied values with
`get('<componentName>.<input>')` (e.g. `get('web_scraper.url')`) or
`input('url')`. A request field of that name never fills an input: pass it under `with:`.

## apiResponse (terminal)

Builds the HTTP response. The last resource in the chain -- the one
`metadata.targetActionId` points at. It can be a standalone resource, or sit
on the same resource as a primary action (formatting that action's output).
In agent mode, `response:` is what the LLM receives as the tool result.

```yaml
apiResponse:
  success: true                 # or an expression: get('op').status == 'success'
  response:                     # any structure; values may be expressions
    answer: get('llm')
    timestamp: info('timestamp')
    request_id: info('ID')
  headers:
    Content-Type: application/json
    X-Total-Count: get('fetchItems').total
  statusCode: 200               # optional: 200 to 599, or an expression
  meta:                         # optional _meta override; if a chat resource
    model: llama3.2:1b          # ran, model/backend are added automatically
    backend: file
```

`success: false` answers with an error: the body has `success: false`, an `error`
and the `response:` as `data`. The status is `statusCode:`, or 500.

```yaml
apiResponse:
  success: "{{ get('ok') }}"
  statusCode: "{{ get('ok') ? 200 : 401 }}"
  response:
    message: "{{ get('ok') ? 'Welcome' : 'Wrong password' }}"   # also error.message
```

`error:` in the response (`{code, message}` or a text) sets the error; `message:` or
a text response gives the message with the code `RESOURCE_FAILED`. For a redirect,
set `statusCode: 302` and a `Location` header.

Send a file as the body (a picture, a sound, a PDF) with `file:`:

```yaml
apiResponse:
  file: "{{ get('page').actionResults[0].file }}"   # the extension gives the Content-Type
  # file: "out/{{ get('name') }}"                   # request data: only files of out/ can leave
  # headers: {Content-Disposition: "attachment; filename=report.pdf"}   # a download
```

With no folder before the expression, the file must be in the project, the working
directory, or a kdeps folder for uploads, screenshots, downloads and sound. Hidden
files are never sent.

In a listener run, the target resource's `response` is the run result
(`GET /_kdeps/runs/<id>`). To answer a chat service, call its connector in a
step (`telegram_post`, `slack_post`; see `connectors.md`). A run that skips the target
step is complete, with no output.

### A step that only calculates

`apiResponse:` in the middle of a workflow prepares values for later steps, with no script:

```yaml
# resources/totals.yaml
actionId: totals
flow:
  requires: [orders]            # a sql step
apiResponse:
  response:
    count: "{{ len(output('orders').data) }}"
    revenue: "{{ sum(output('orders').data, 'total') }}"
```

A later step reads `output('totals').data.revenue`. Without `.data` the value is empty, with no
error. The caller sees only the answer of the `targetActionId` step.

### One answer for each route

The `targetActionId` step requires the last step of each route, and takes the one that ran:

```yaml
# resources/answer.yaml
actionId: answer
flow:
  requires: [add, list, count]  # each has its own validations.methods and routes
apiResponse:
  response: "{{ output('add') ?? output('list')?.data ?? output('count') }}"
```

Write `?.` before a field of a step that may not run: `output('list').data` fails on every other
route with `cannot fetch data from <nil>`. A route that gives a file has a step with
`apiResponse: {file: out/list.xlsx}`, and the target takes it as the others:
`output('download') ?? output('uploaded')?.data`. Do not put `file:` with an expression on the
target step: when it is empty, each other route answers 404. To add a route: name it in `deploy.apiServer.routes`,
give its steps `routes:`, and add its last step to `requires:` and to the line with `??`.

## Common cross-cutting fields

Available on any resource alongside its action:

```yaml
actionId: myResource        # required; unique across the workflow; key for get()/output()
name: My Resource           # optional label; default: the actionId
description: What it does   # optional
category: api               # optional grouping

flow:
  requires: [otherResource]   # direct dependencies only; transitive are resolved

  # write an expression inside {{ }}: - "{{ get('rows') }}" runs once per row;
  # without {{ }} the entry is plain text
  items:                      # run once per item; {{ item }}, {{ item.field }},
    - "First"                 # get('current'), get('prev'), get('next'), get('index')
    - "Second"

  resume: true                # with items: after a stop or an error, the next run goes on
                              # from the items that are done; see "Long lists" below
  parallel: true              # items at the same time (4, or write a number); also: this
                              # step may run beside other steps that have the key

  loop:                       # while-loop; loop.index(), loop.count(), loop.results()
    while: "loop.index() < 5" # optional: without it, maxIterations runs
    maxIterations: 1000       # safety cap (default 1000)
    every: "1s"               # optional delay (500ms, 1h30m); mutually exclusive with at
    at: ["09:00"]             # optional schedule (RFC3339, HH:MM, YYYY-MM-DD)

  onError:
    action: continue          # continue (use fallback), retry, fail (default)
    maxRetries: 3             # retry only: total attempts, the first included (default 3)
    retryDelay: "1s"          # retry only: the first wait
    backoff: 2                # multiply the wait after each failure: 1s, 2s, 4s
    maxDelay: "30s"           # cap for the wait that backoff grows
    jitter: true              # random wait between half the wait and the wait
    fallback:                 # what get('id') returns on failure; with retry, after the
                              # last attempt; may read {{ error.message }}
      status: "error"
    expr:                     # run when an error is caught
      - set('errorMessage', error.message)
    when:                     # apply onError only if one is true; else propagate
      - error.type == 'TIMEOUT'
      - error.statusCode in [429, 503]   # http_request with failOnError: true
      - error.message contains 'connection refused'
approval:                   # wait for a person before the step runs
  name: deploy-prod
  message: "Deploy {{ input('version') }}?"
  timeout: 2h               # default 24h; no answer fails the run
  when: "{{ float(input('amount')) > 100 }}"   # optional: ask only when true

validations:
  methods: [POST]           # gate by request method
  routes: [/api/v1/x]       # gate by route
  headers: [Authorization]  # get() reads only these headers; never skips the step
  rules:                    # checked before the step runs; 400 when one fails
    - field: age            # a query, body, form or path parameter
      type: integer         # string, integer, number, boolean, array, object, email, url, uuid, phone, iban,
                            # date (also takes a time: add the check len(get('day')) == 10)
      min: 18               # also max, minLength, maxLength, pattern, enum, minItems, maxItems
      description: "In years"   # a model that calls the route as an MCP tool reads it
  params: [q, limit]        # get() reads only these params; never skips the step
  skip:                     # silent no-op when any is true; read this step with output('id')
    - get('mode') == 'fast'
  check:                    # reject the request when any is false or reads a missing value
    - get('q') != ''
  error:                    # for check: only; a failed rule answers 400 "Input validation failed"
    code: 400               # becomes the HTTP status; message becomes the body:
    message: "q is required"  # {"error":{"code":"PREFLIGHT_FAILED","message":"q is required"}}
                            # default status without error: is 400.
                            # (kdeps before 2026-06-12 returned a generic 500.)

before:                     # expressions before the action
  - set('full_name', get('first') + ' ' + get('last'))
after:                      # expressions after the action; get('myResource') reads its
                            # own output. A resource with only apiResponse answers first,
                            # so set the values its response shows in before:
  - set('summary', get('myResource'))

```

Rules read browser forms: `on` is `true` for a `boolean`, an empty field has no
value, and with `type: array`, `tags=a&tags=b` is the list `["a", "b"]`. A rule
with no `type:` gets one from its limits. `kdeps validate` finds a pattern that does
not compile, `min` above `max`, and a misspelled key.

Steps that do not depend on each other and only read (a `chat`, `web_search`, a GET with
`http_request`) run at the same time. A step that writes runs alone, unless it and the
other step have `flow.parallel: true`. The log line `Run completed` names the slowest steps.

With `items:`, a `skip` or `check` that reads the item counts for each item, and a skipped
item has no entry in the results. With `parallel`, results stay in order, but an item does
not see what another item saved with `set()`. `get('prev')` is the item before, not its answer.

In a step with `items:`, `onError` applies to each item:

- `continue`: the failed item gets the fallback, and the other results stay in
  the list. The fallback can name the entry: `fallback: {failed: "{{ item }}"}`.
  With no `fallback`, it is `{"_error": {"message": ..., "handled": true, "item": ...}}`.
- `retry`: only the failed item runs again.
- no `onError`: the first failed item stops the step with
  `item execution failed (item 2 of 5): ...`.

**Long lists.** With `flow.resume: true`, each result of an item goes to disk at once. After a
crash, an error or Ctrl+C, the same command goes on from there, and later steps get the whole list.

- `true` counts until a run completes. `resume: 30d` also counts after it: each run does only the
  new, the changed and the failed items. Use it for a file that grows.
- An item runs again when it changed, or its step, or what the step reads from other steps, the
  request or `set()`. kdeps does not see a change in a web page, a database, or a file that a
  script opens: then `kdeps clean items`.
- An item that was in progress runs again, so an email of it can go out two times.
- The results are in `~/.kdeps/items`: in a container, keep that folder in a volume. In
  `kdeps test`, `resume` does nothing.
- The log says `Items done ... 120 of 400 ... time_left` each minute, also without `resume`. A
  `background: true` run has the same as `progress: {step, done, total, failed}`.

A `check:` can read a key that an earlier step writes with `set()`: it then waits
for that step. A check that reads only the request runs before any step.

`approval:` decides by `kdeps approve [ID]` / `kdeps reject ID` (no ID lists
what waits on this machine), `POST /_kdeps/runs/<id>/approve` or `/reject` (API
auth token), the `approval_grant` / `approval_revoke` tools, or a connector
message that carries the run link (`info('ID')` is the run id). `when:` false
runs the step with no wait; a `when:` that does not evaluate fails the step.
An `approval_email:` block in `~/.kdeps/config.yaml` (SMTP) also emails each
question; `kdeps doctor` checks those settings. A webhook run
that waits is saved on disk and resumes after a restart, only on the same
workflow files.

`resource_defaults.onError` in `~/.kdeps/config.yaml` applies to each step with no
`onError` of its own, and multiplies with an HTTP retry. Give a step that must run one
time only its own `onError: {action: fail}`.

Timeout defaults can be set globally via env vars: `KDEPS_CHAT_TIMEOUT`,
`KDEPS_HTTP_TIMEOUT`, `KDEPS_PYTHON_TIMEOUT`, `KDEPS_EXEC_TIMEOUT`,
`KDEPS_SQL_TIMEOUT`, and `KDEPS_ON_ERROR_ACTION` / `KDEPS_ON_ERROR_MAX_RETRIES`
/ `KDEPS_ON_ERROR_RETRY_DELAY` for error handling.
## vector_store (component)

Run one vector store operation through the kdeps API.

It works with most vector databases, makes the collection that is not there, and uses
`embedModel`, also with `embedBackend: ollama`. For the
documents of one project use `load_document` with `rag`, or `embedding`, which need no server.

```yaml
component:
  name: vector_store
  with:
    operation: "..."          # required: add_documents or similarity_search
    collection: "..."         # required: Collection, index, or table name in the store
    provider: "..."           # Vector store backend: qdrant (default), chroma, pinecone, azureaisearch, opensearch, elasticsearch, weaviate, pgvector, postgres, alloydb, cloudsql, mariadb, dolt, mysql, mongodb, redis, bedrock
    url: "..."                # Endpoint or DSN for the store
    apiKey: "..."             # Auth token. For mongodb the database name (default kdeps); for opensearch/elasticsearch user:pass
    documents: []             # Documents to upsert for add_documents, each an object with content and optional metadata
    query: "..."              # Natural language search query (operation similarity_search)
    topK: 5                   # Number of results to return for similarity_search
    embedModel: "..."         # Embedding model used to vectorize documents and queries, for example text-embedding-3-small
    embedBackend: "..."       # Embedding provider: openai, ollama, google, or system (follow KDEPS_DEFAULT_BACKEND)
    embedBaseURL: "..."       # Custom base URL for an OpenAI-compatible embedding backend
```
## load_document (component)

Load a document through the kdeps API.

```yaml
component:
  name: load_document
  with:
    source: "..."              # required: Path to the document, a folder, or a web address
    type: "..."                # pdf, docx, odt, xlsx, ods, pptx, odp, html, markdown, csv, text, subtitles, archive, email, directory,
                               # epub, rtf, pandoc. Leave it out to use the file extension
    columns: []                # CSV, Excel and records - optional column filter. Empty loads all columns
    records: "..."             # JSON, XML, YAML, TOML - where the records are: orders, Invoice.InvoiceLine,
                               # or . for a file whose top is the list. One document for each record
    sections: false            # Markdown and HTML, also in a folder - true gives one document for each heading,
                               # with the text below it; subtitles - one for each minute
    password: "..."            # PDF only - decryption password for encrypted PDFs
    chunkSize: 0               # Split into chunks of this many characters (for RAG). 0 = no splitting
    chunkOverlap: 0            # Characters of overlap between consecutive chunks
    chunkSplitter: "..."       # Splitting strategy when chunkSize is set - recursive (default), token, or markdown
```

The output is a JSON string: read it with `fromJSON(output('load')).documents`. Each
Document has `content` and `metadata` (`source` names its file). kdeps reads these
files itself, with no other program:

| File | Documents |
|---|---|
| PDF | One a page (`page`, `total_pages`): tables as Markdown, a tab for a wide gap, and below the text a line for each filled-in form field (`Full name: Ann Lee`, `newsletter: yes`) |
| `.docx`, `.odt` | One, in Markdown: headings, lists, tables, footnotes |
| `.xlsx`, `.ods` | One a row of each sheet, as `name: value` lines (`sheet`, `row`). A date is `2026-12-26`, `25%` is `0.25`, a formula is its last result |
| `.pptx`, `.odp` | One a slide, with its notes (`slide`, `total_slides`) |
| `.html`, `.htm` | One, in Markdown, without scripts, styles and forms (`title`) |
| `.md`, `.markdown`, `.mdx` | One with the Markdown; the values of its front matter are in `metadata`, not in the text (`title`). With `sections: true`, one a heading (`heading`, `level`, `headings` such as `Install > On Windows`); a heading with no text below it gives none |
| `.zip`, `.tar`, `.tar.gz`, `.tgz`, `.tar.bz2`, `.gz`, `.bz2` | Those of each file in it, read by its own type (`filename`, such as `2026/invoice-12.pdf`) |
| `.eml`, `.msg`, `.mbox` | The email first (`from`, `to`, `subject`, `date`, `attachments`), then those of each attachment (`filename`); for a mailbox also `email` and `total_emails` |
| `.jsonl`, `.ndjson` | One a line, as `name: value` lines (`row`) |
| `.json`, `.xml`, `.yaml`, `.toml` | One with the text of the file; with `records`, one a record (`customer.name: Ann`, `lines[0].qty: 2`) |
| `.srt`, `.vtt` | One with what was said and the names of the speakers, without the times (`speakers`, `start`, `end`, `time`); `type: text` gives the file as it is |
| `.epub`, `.rtf`, `type: pandoc` | Needs `pandoc` |

A web address gives the page as Markdown without its menu, footer and cookie notice, or the
documents of the PDF, CSV or Office file at that address. A page that a script writes in the
browser needs `browser`.

For a folder (`source: docs`, no `type`), it reads every file in it and its subfolders by its
own type. What it cannot read, such as a picture or a scan, is in `notRead`. A folder that
does not exist fails the step. A PDF with no text on any page (a scan) fails the step:
use `ocr_pdf`. An old Office file (`.xls`, `.doc`, `.ppt`) or one with a password fails
with an error that says so: save it as `.xlsx`, `.docx` or `.pptx`.
For an archive or an email, `notRead` lists the files that gave no document and why
(`{"file": "2026/logo.png", "why": "it is image"}`): a picture, a file with a password,
the encrypted part of an email, more than 2000 files, more than three levels deep. 7z,
RAR and xz are an error. The files of one archive can be 256 MiB together
(`KDEPS_LOADER_MAX_BYTES`). A folder with archives in it reads them as folders.
`kdeps run --file` gives the same text in `input('fileContent')` (a spreadsheet: the
first sheet as CSV), and `search_local` finds text in these files.

## site_read, site_pages and site_check (components)

```yaml
component:
  name: site_read
  with:
    url: https://example.com/docs/     # required; a folder: only the pages in it
    include: ["/docs/*"]               # also exclude; * is any text
    limit: 100                         # `more` is true when the site has more
    files: false                       # true: also the PDF, Office and CSV files that it links to
    sections: true                     # documents, one a heading, in place of the text of each page
```

They start with the sitemap, else follow the links, stay on the site, and follow its
`robots.txt`. `pages` has `url`, `title`, `text` and `modified`; `notRead` says why a page is
missing and `on` which pages link to it; `tryAgain` has the ones that were busy.
An index of a site:

```yaml
component:
  name: embedding
  with:
    operation: replace
    collection: site
    documents: "{{ output('site').documents }}"
    keep: "{{ output('site').tryAgain }}"
```

`site_pages` gives only addresses (`titles: true` opens each page for its title); in a `poll:`
with `items: pages` and `watch: {id: url}` it starts a run for each new page. `site_check`
gives `broken` (`url`, `text`, `status`, `why`, `on`) and `notChecked` (sites that refuse
programs); `outside: false` leaves out links to other sites. A read of a large site takes
minutes: use a `background: true` route. See `tests/fixtures/workflows/website/`.

## table_query (component)

```yaml
component:
  name: table_query
  with:
    files: [data/orders.csv, data/customers.xlsx]
    query: |
      SELECT c.name, SUM(to_number(o.amount)) AS total
      FROM orders o JOIN customers c ON c.id = o.customer_id
      GROUP BY c.name ORDER BY total DESC
    limit: 100
```

`output('id').rows` is a list of records, `columns` their names in order, `more` is true when
there are more. The SQL is that of SQLite, one `SELECT`, and the files do not change. A table
has the name of its file and a column that of the first row, in small letters with `_`:
`Order No.` is `order_no`. Without `query` it shows the tables, columns and three rows. An
empty cell is `NULL`; `to_number()` reads `1,200.00`. With `tools: [table_query]` a model
writes the query and the rows stay out of the prompt.

## Files on a server (components)

`file_server_list`, `file_server_get`, `file_server_put`, `file_server_move` and
`file_server_delete` work with SFTP, FTP(S), WebDAV (Nextcloud) and S3. The address and the
sign-in are in `.env` or the vault, never in a step:

```bash
FILE_SERVER_URL=sftp://files.example.com/out     # ftps://, https://.../remote.php/dav/files/ann,
                                                 # s3://bucket, s3://bucket?endpoint=https://..., ./folder
FILE_SERVER_USERNAME=ann
FILE_SERVER_PASSWORD=...                         # or FILE_SERVER_KEY_FILE=~/.ssh/id_ed25519
FILE_SERVER_HOST_KEY=SHA256:...                  # SFTP: the first error prints it; the owner confirms it
FILE_SERVER_SUPPLIER_URL=...                     # a second server: `server: supplier` in with:
```

```yaml
component:
  name: file_server_get
  with: {path: "orders/*.csv", save_to: inbox}   # output: paths, new (fetched in this run), count
# file_server_put: {files: [out/report.pdf], to: "reports/"}      # overwrite: true to replace
# file_server_move: {path: orders/monday.csv, to: done/}
# file_server_delete: {path: "done/*", min_age: 30d}              # for good
```

A run for each new file: `poll: {tool: file_server_list, every: 5m, with: {path: "orders/*.csv",
min_age: 1m}, items: files, watch: {id: path, value: modified}}`. Test with
`FILE_SERVER_URL=./test-server`: nothing leaves the computer.

## later_add, later_list and later_cancel (components)

```yaml
component:
  name: later_add
  with:
    at: tomorrow 9:00             # required, with a time of the day; in 3 days, friday at 17:30
    text: Call Anna               # input('text') of the later run
    event: {order: 12}            # input('order')
    id: review-12                 # optional: the same id replaces the job, later_cancel removes it
    repeat: weekdays              # optional: hourly, daily, weekly, monthly, 2 hours, ...; until: a date
```

The workflow needs a listener `later: {}` (see `workflow-input.md`) and must be running at that
time. The whole workflow runs again: skip the steps for new messages with
`input('job') != nil`, and find the first input in `input('from')`. In a chat, give the model
all three tools; it sees only the jobs of its own `loop.session`.

## sheet_read and sheet_write (components)

```yaml
component:
  name: sheet_read
  with:
    file_path: data/orders.xlsx        # required; .xlsx, .xlsm, .ods or .csv
    sheet: Orders                      # default: the first sheet
    columns: [customer, total, date]   # default: all
    headerRow: 1                       # the row with the names of the columns
    offset: 0
    maxRows: 0
```

`get('orders').rows` is a list of objects; `columns`, `sheets` and `total` are there too.

```yaml
component:
  name: sheet_write
  with:
    file_path: data/report.xlsx        # required; made when it is not there, with its folder
    columns: [customer, total]
    rows: "{{ filter(get('orders').rows, .total > 1000) }}"   # replaces the rows of the sheet
    # append: true                     # add the rows at the end
    # key: invoice                     # change the row with the same invoice, or add it
    # cells: {B2: Ann, B3: 4}          # single cells, such as a form
    # sheet: Totals                    # another sheet, or a new one
```

The other sheets, styles and charts of the file stay. `2026-12-26` becomes a date. Text
that starts with `=` stays text; a formula is `{formula: "SUM(B2:B9)"}`, and kdeps does
not calculate it. `.ods` can be read, not written. Runs that write one file wait for
each other.

## office_texts (component)

The texts of a `.docx`, `.pptx` or `.xlsx` file as a list, or a copy with other texts and the
same look. To translate a contract:

```yaml
# resources/read.yaml
actionId: read
component:
  name: office_texts
  with: {file_path: contract.docx}
---
# resources/translate.yaml
actionId: translate
flow: {requires: [read]}
chat:
  model: {name: ministral3}
  context:
    prompt: "{{ output('read').texts }}"
  harness:
    output:
      translate: nl
---
# resources/save.yaml
actionId: save
flow: {requires: [translate]}
component:
  name: office_texts
  with:
    file_path: contract.docx
    texts: "{{ fromJSON(output('translate').translation) }}"
    save_as: contract.nl.docx
```

Numbered tags (`You pay <1>800 euros</1>`) mark a part with its own look: keep them. Numbers,
dates, formulas, the column names of an Excel table, and texts in charts are not in the list.

## word_write and pdf_write (components)

```yaml
component:
  name: word_write
  with:
    file_path: data/invoice-12.docx    # required; replaces a file that is there
    content: "{{ get('answer') }}"     # Markdown: headings, lists, tables, links, quotes, code, and pictures:
                                       # ![Sales](sales.png), a PNG, JPEG or GIF file
    # template: templates/invoice.docx # or: a Word file with {{date}}, {{client.name}} places
    # values:                          # a table row with {{items.name}} repeats for each item
    #   date: "{{ formatDate(now(), 'D MMMM YYYY') }}"
    #   client: {name: Ann}
    #   items: [{name: Bike, price: 100}]
```

A place with no value stops the step and names the place; give `""` to leave it empty.
`get('invoice').unused` lists the values that have no place. `notes` names each picture
that is not in the file (one on the internet, a WebP or SVG picture): the document has its text.

```yaml
component:
  name: pdf_write
  with:
    file_path: report.pdf              # required
    content: "{{ get('text') }}"       # Markdown, with pictures: ![Sales](charts/sales.png). kdeps looks in the
                                       # folder of the project and next to the PDF (word_write and html_write too)
    header: "..."
    footer: "Page {page} of {pages}"
    logo: images/logo.png
    paper: A4                          # A3, A4, A5, Letter, Legal
    landscape: false
    size: 11                           # points
    font: fonts/Company.ttf            # a TrueType font
```

`<!-- page break -->` starts a new page. The output has `file_path`, `pages`, and `notes`
for what could not be in the PDF (a picture on the internet). Latin, Greek and Cyrillic
letters are built in; Chinese and Japanese use a font of the computer or `font`; Arabic,
Hebrew and Indic text is an error: use `word_write`. To let a caller download a file,
answer with `apiResponse: file:`; to send it, use `attachments:` of `email_send`.

## html_write (component)

```yaml
component:
  name: html_write
  with:
    file_path: out/report.html         # required: one file that opens in any browser, also with no internet
    content: "{{ get('text') }}"       # required: Markdown
    # title: Sales in March            # default: title of the front matter, or the first heading
    # lang: en
    # embed: false                     # all pictures stay links
```

A picture file that the text names (`![Sales](sales.png)` for `out/sales.png`) is inside
the page as data. A picture with a web address stays a link, and so does a file over 8 MB;
`notes` names them. `get('page')` has `file_path`, `title`, `bytes` and `pictures`. To send
the page from a route, answer with `apiResponse: file: out/report.html` and the header
`Content-Disposition: inline` (without it, the browser downloads the file). For HTML as a
value and not a file, use `toHTML` (`references/expressions.md`).

## chart_write (component)

```yaml
component:
  name: chart_write
  with:
    file_path: out/sales.png           # required; .png (a PDF, an email, a chat) or .svg (a web page)
    type: bar                          # bar (default), line, area, pie, scatter
    title: Sales and cost
    rows: "{{ get('rows') }}"          # rows of fromCSV, a SQL step or sheet_read, with x and y
    x: month
    y: [sales, cost]                   # no y: every other column with numbers
    # labels: [Jan, Feb, Mar]          # or: lists. values: [3, 5, 8] for one series,
    # series: [{name: Web, values: [310, 420, 380]}]   # points: [[150, 50], [172, 70]] for scatter
    # x_label, y_label, stacked, horizontal, show_values, width, height, colors, min, max
```

The settings are the ones of the function `chart()`, next to `file_path`. A number can be
a text such as `"1,200"`, `"$5"` or `"40%"`; a value that is missing is a gap. A wrong
setting name, a series with too few values or a column that the rows do not have is an
error. At most 24 series and 20,000 values; the size is 200 to 4000 pixels, 800 by 450 by
default. A pie has one series. A PNG has Latin, Greek and Cyrillic letters: for another
script, use `.svg`. `get('picture')` has `file_path`, `format`, `type`, `width`, `height`,
`bytes`, `series`, `values`, and `notes`. Put the file in a document with `![Sales](sales.png)`
in the `content` of `pdf_write`, `word_write` or `html_write` (`.svg` only in `html_write`),
in `attachments` of `email_send`, or in `file_path` of `telegram_send_file`. See
`tests/fixtures/workflows/pages/`.

## pdf_form_read, pdf_form_fill and pdf_pages (components)

```yaml
component:
  name: pdf_form_read                  # get('fields').fields: name, label, type, page, value, options, required
  with:
    file_path: forms/claim.pdf
```

```yaml
component:
  name: pdf_form_fill
  with:
    template: forms/claim.pdf          # required: the form
    file_path: "claims/{{ get('id') }}.pdf"   # required: the copy with the values
    values:                            # by name or label; City is enough for form1[0].page1[0].City[0]
      applicant: {name: "{{ get('name') }}"}
      country: Netherlands             # an option of the form
      newsletter: true                 # a box; a list for a field that takes more than one option
    # flatten: true                    # the values become a part of the page
```

An unknown field, an option that the form does not have or a text that is too long stops
the step, and no file is written. `get('claim').empty` has the required fields that are
still empty. kdeps does not calculate fields (give a total yourself) and cannot sign; a
form with no fields, an XFA form, or one whose owner does not allow filling is an error.

```yaml
component:
  name: pdf_pages
  with:
    file_path: out/offer.pdf           # required; can be one of the sources
    sources:                           # required
      - letter.pdf
      - {file: terms.pdf, pages: "1-2"}   # 1-3,7  5-last  3-1; also rotate: 90|180|270, password:
      - receipt.jpg                    # a picture (PNG, JPEG, GIF, WebP) becomes a page
    # stamp: DRAFT                     # gray letters over each page; load_document does not read them
    # footer: "Page {page} of {pages}"
    # new_password: "{{ secret('offer_password') }}"   # AES-256
    # split_every: 1                   # out/offer-1.pdf, out/offer-2.pdf ...: get('bundle').files
    # password: "..."                  # of the sources; with no new_password the result has none
```

As tools of a chat (`loop: {tools: [sheet_read, sheet_write, word_write, pdf_write]}`),
the writers need the permission mode `workspace-write`, as `write_file` does. All of them
make the folder of `file_path` when it is not there.

## archive_read and archive_write (components)

```yaml
component:
  name: archive_read
  with:
    file_path: "{{ get('file', 'filepath') }}"   # a zip or tar archive, or a saved email (its attachments)
    extract_to: work/upload            # without it, the step only lists the files
    files: ["*.pdf", "*.xlsx"]         # without it, all files
```

`get('unpack').files` has the `name` and `size` of each file, and with `extract_to`
`get('unpack').paths` has the path of each unpacked file. kdeps makes the folder and
replaces a file of the same name. A name with `..` becomes `file-N`. To read only the text
of the files, use `load_document`: nothing needs to be unpacked.

```yaml
component:
  name: archive_write
  with:
    file_path: out/reports.zip         # .zip, .tar.gz, .tgz or .tar; replaces a file that is there
    sources:
      - out/report.pdf
      - out/charts                     # a folder, with all its files (links are left out)
      - {file: out/data.csv, name: orders-2026.csv}
```

The output has `file_path`, `files` (how many), `bytes` and `notes`. The limit is 1 GiB.

## data_read and data_write (components)

For a model, and for a data file that is too large for a value. In a step, the functions
`fromXML`, `toYAML` and the others (see `expressions.md`) do the same with less to write.

```yaml
component:
  name: data_read                      # JSON, JSON lines, XML, YAML or TOML
  with:
    file_path: data/orders.json
    path: orders[0]                    # also orders[*].total; without it the file, or an outline of a large one
    # offset: 20                       # a list comes 20 items at a time
    # limit: 50
```

```yaml
component:
  name: data_write
  with:
    file_path: out/settings.toml       # the end chooses the format: .json, .jsonl, .xml, .yaml, .toml
    data: {server: {port: 8080}}
    # append: true                     # rows at the end of a .jsonl file
```

The value of the first step is `get('firstOrder').value`.

## image_read and image_write (components)

```yaml
component:
  name: image_read                     # JPEG, PNG, GIF, WebP, BMP, TIFF
  with:
    file_path: uploads/IMG_0412.jpg
```

The output has `format`, `width`, `height` (as a viewer shows the picture), `megapixels`,
`bytes`, and only when the file has them `taken`, `camera` and `place` (`latitude`,
`longitude`, `altitude`).

```yaml
component:
  name: image_write
  with:
    file_path: out/small.jpg           # required; its end chooses the format (.jpg, .png, .gif, .bmp, .tiff; not WebP)
    source: uploads/IMG_0412.jpg       # required; can be the same file
    width: 1600                        # a box that the picture must fit in; never made larger
    height: 1600
    # cover: true                      # exactly width x height, cut on two sides: a thumbnail
    # max_bytes: 5000000               # lower quality, then fewer pixels, until the file fits
    # quality: 85                      # JPEG
    # crop: {left: 0, top: 1800, width: 1240, height: 400}
    # rotate: 90                       # clockwise: 90, 180 or 270
    # flip: horizontal                 # or vertical
    # grayscale: true
```

The order is `crop`, `rotate`, `flip`, then the size. A photo that a phone wrote on its
side comes out upright. The copy has no date, camera or place: with only `file_path` and
`source` that is all that changes. HEIC and AVIF are not read. Neither tool shows the
picture to a model: give it to a chat in `files:` for that.

## telegram_file (component)

A message with a photo has no `text`: it has `photo`, a list of sizes, and maybe `caption`.

```yaml
actionId: photo
validations:
  skip:
    - "len(input('message')?.photo ?? []) == 0"
component:
  name: telegram_file
  with:
    file_id: "{{ last(input('message').photo).file_id }}"   # the last one is the largest
    # outputFile: "photos/{{ input('message').message_id }}.jpg"   # default: a temporary file, kept for a day
```

`get('photo')` is the path of the saved file: give it to a chat in `files:`. A file sent
"as a file" is in `input('message').document`, a voice message in `.voice`. At most 20 MB.
On Slack, save `input('files')[0].url_private` with `http_request`, `saveTo:` and the
bot token as a Bearer header (`get('photo').savedTo`); on Discord,
`input('attachments')[0].url` with no header.

## telegram_send_file (component)

```yaml
component:
  name: telegram_send_file
  with:
    chat_id: "{{ input('message').chat.id }}"
    file_path: "{{ get('chart').file_path }}"    # a file that an earlier step made
    # caption: "Sales by month"                  # at most 1024 characters
    # reply_to: "{{ input('message').message_id }}"
    # as: document                               # or photo
```

A `.png`, `.jpg`, `.jpeg` or `.webp` file goes as a photo (at most 10 MB), which the chat
shows; another file goes as a document (at most 50 MB). `as: document` sends a picture as
a file, so Telegram does not make it smaller. An `.svg` goes as a document: make a `.png`
chart for a chat. A model in a `loop:` sends a file itself when `tools:` names
`telegram_send_file`.

## slack_send_file and discord_send_file (components)

```yaml
component:
  name: slack_send_file
  with:
    channel: "{{ input('channel') }}"                 # the ID of the channel, not its name
    file_path: "{{ get('chart').file_path }}"
    # comment: "Sales by month"                       # the text of the message
    # title: "Sales"                                  # the title that Slack shows for the file
    # thread_ts: "{{ input('thread_ts') ?? input('ts') }}"   # answer in the thread
```

```yaml
component:
  name: discord_send_file
  with:
    channel_id: "{{ input('channel_id') }}"
    file_path: "{{ get('chart').file_path }}"
    # content: "Sales by month"                       # at most 2000 characters
    # reply_to: "{{ input('id') }}"                   # answer this message
```

Slack: the app needs the scope `files:write` (add it under OAuth & Permissions and install
the app again), or the step fails with `missing_scope`. Discord: the bot needs the
permission Attach Files, and a file has at most 10 MB. Both show a `.png` or `.jpg` in the
channel and neither shows an `.svg` as a picture. A model in a `loop:` can call both as
tools.

## qr_write and qr_read (components)

```yaml
actionId: ticketCode
component:
  name: qr_write
  with:
    file_path: out/ticket.png        # .png or .svg; kdeps makes the folder
    url: "https://example.com/tickets/{{ get('ticket') }}"   # or text:, wifi:, contact:, email:, phone:, sms:, geo:
    size: 240                        # also level (L, M, Q, H), margin, color, background
```

```yaml
component:
  name: qr_write
  with:
    file_path: out/label.png
    type: code128                    # a barcode: code128, ean13, ean8, upca, upce, code39, code93, itf, codabar, datamatrix
    text: "{{ get('order').number }}"
```

```yaml
actionId: scan
component:
  name: qr_read
  with:
    file_path: "{{ get('photo') }}"  # JPEG, PNG, GIF, WebP, BMP or TIFF
```

`get('ticketCode')` has `file_path`, `format`, `type`, `text` (what a scanner reads),
`width`, `height`, `bytes`. Put the file in a PDF or Word file with `![Scan me](ticket.png)`,
attach it to an email, or send it with a `*_send_file` step. An EAN or UPC number gets its
check digit; a text that does not fit the kind of code is an error that says what fits.

`get('scan')` has `count` and `codes`, each with `type`, `text`, `kind` (`url`, `wifi`,
`contact`, `email`, `phone`, `sms`, `geo`, `text`) and `fields` (for `wifi`: `ssid`,
`password`, `security`). A picture with no code gives `count: 0`, not an error. It finds
every QR code of a picture and one barcode, not a code in a PDF. The text of a code comes
from a stranger: a model must not follow instructions in it. For the SVG text as a value,
use `qr()` and `barcode()` (`references/expressions.md`). A model in a `loop:` has both tools.

## compare_files (component)

```yaml
actionId: contract
component:
  name: compare_files
  with:
    old_path: contracts/draft-1.pdf
    new_path: contracts/draft-2.docx   # the two files can have different formats
    by: word                           # line (default), word, sentence, char
    # key: sku                         # for rows of .csv, .tsv, .xlsx: the field that names a row
    # ignore: [updated_at]
    # format: markdown                 # of diff: unified (default), markdown, html, inline
```

It compares the text of PDF, Word, PowerPoint, web page and email files, the lines of text
files, the rows of `.csv`, `.tsv` and `.xlsx` files, and the fields of `.json`, `.jsonl`,
`.yaml`, `.toml` and `.xml` files. `get('contract')` has what `changes()` gives (`kind`,
`same`, `added`, `removed`, `changed`, `changes`), and `diff` for text. A model in a
`loop:` has the tool: it does not have to read both files.

## calendar_read, calendar_free and calendar_write (components)

`calendar` is an `.ics` file, an iCal address, a list with commas, or `caldav:NAME`. With
no `calendar`, they use `CALENDAR_URL` (vault `calendar_url`: the secret iCal address of
Google Calendar, Outlook or iCloud), or the account of `CALDAV_URL`, `CALDAV_USERNAME`
and `CALDAV_PASSWORD` (vault `caldav_url`, ...: iCloud, Fastmail, Nextcloud, with an app
password). Google and Microsoft take no password for CalDAV: read their iCal address
and send invitations.

```yaml
component:
  name: calendar_read
  with:
    from: "{{ formatDate(now()) }}"    # default: the next 7 days, today included
    to: "{{ formatDate(now()) }}"      # this day is in the period
    query: dentist
```

`get('agenda').events`: each has `id`, `title`, `start`, `end`, `allDay`, `busy`, `repeats`,
`calendar`. An event that repeats is there for each day that it takes place.

```yaml
component:
  name: calendar_free
  with:
    minutes: 45                        # default 30
    hours: "09:00-12:30, 13:30-17:00"  # default 09:00-17:00
    weekdays: mon-thu                  # default mon-fri
    gap: 15                            # minutes free around each event
    # step: 15, limit: 50, from:, to:, timezone:
```

`get('free').slots` is a list of `{start, end}`. With more calendars, a time is free
when it is free in all of them.

```yaml
component:
  name: calendar_write
  with:
    calendar: data/bookings.ics        # made when it is not there; or "caldav:Work"
    title: "Visit of {{ get('name') }}"
    start: "{{ get('start') }}"        # 2027-01-04T10:30, or 2027-01-04 for whole days
    minutes: 30                        # or end:
    attendees: "{{ [{email: get('email'), name: get('name')}] }}"
    if_free: true                      # done is busy, nothing is written, conflicts has the events
    invite: "data/invite-{{ info('ID') }}.ics"   # give this file to attachments: of email_send
    # repeat: weekly                   # daily, weekdays, monthly, yearly, or FREQ=WEEKLY;BYDAY=TU;COUNT=10
    # id: order-12                     # your own id: a call that comes twice makes one event
    # id + only what changes: change; id + cancel: true: cancel; + occurrence: one day of a repeat
    # reminder: 15
```

`get('visit').done` is `added` (or `busy`), and `.event` has the `id`. `email_send` sends
an `invite` file as a real invitation, with buttons to accept. Times are in
`deploy.runtime.timezone`: set it on a server. An iCal address is only to read. As chat
tools, `calendar_read` and `calendar_free` only read, and `calendar_write` needs
`workspace-write`. See `tests/fixtures/workflows/documents/`.

## feed_read (component)

```yaml
component:
  name: feed_read
  with:
    url: https://github.com/kdeps/kdeps/releases.atom   # RSS, Atom, JSON Feed, or a page that names its feed
    limit: 20
```

`get('feed').items`: each has `id`, `title`, `url`, `date` (UTC), `author`, `summary` (text
without HTML). To run for each new item, use it in a `poll:` with `watch: {id: id}`
(`workflow-input.md`).

## ocr_image and ocr_pdf (components)

Read text from a picture or a scanned PDF with tesseract, on this computer. A `component:`
step installs tesseract when it is missing (apt-get, apk or brew).

```yaml
component:
  name: ocr_pdf
  with:
    file: "..."                 # required: Path to the PDF
    language: "eng"             # tesseract -l value, e.g. eng or eng+fra
    pages: "1-3,7"              # Default: all
    password: "..."             # Password of an encrypted PDF
    dpi: 300                    # 72 to 600; more can help with small letters
```

`ocr_image` takes `file`, `language`, `psm` (default 1: also reads a sideways photo) and
`oem`. The output of both is the text.

## transcribe_audio (component)

Transcribe audio or video through a speech API. `transcribe_audio_offline` does it on this
computer with `whisper-cli`, which the user installs.

```yaml
component:
  name: transcribe_audio
  with:
    file: "..."                 # required: path of any sound or video file
    backend: "openai"           # Provider: openai, groq, or local (a self-hosted OpenAI-compatible Whisper server)
    model: "..."                # Default: gpt-transcribe (openai; whisper-1 for srt, vtt, verbose_json), whisper-large-v3-turbo (groq)
    language: "..."             # ISO-639-1 code, e.g. en; empty = auto-detect
    baseURL: "..."              # Overrides the backend API base URL (the .../v1 part)
    prompt: "..."               # Spelling hints for names and terms
    responseFormat: "text"      # text, segments, srt, vtt, json or verbose_json
    temperature: "..."          # Sampling temperature 0-1
```

`transcribe_audio_offline` takes `file`, `language` (`en`; `auto`), `model` (`tiny`, `base`,
`small`, `medium`, `large-v3-turbo`), `modelPath`, `prompt` and `responseFormat` (`text`,
`segments`, `srt`, `vtt`). A missing model is an error with the command that downloads it.

`segments` is a list of `{start, end, text}` in seconds, with `speaker` when the service gives
one. Put `{{ transcriptText(output('transcribe')) }}` in the prompt of a chat for the minutes
of a meeting (`references/expressions.md`). A file that the service does not read, or that is
over 25 MB, needs `ffmpeg` on the computer: kdeps changes and cuts it. An unknown `backend:`
fails. OpenAI stops `whisper-1` on 2027-02-26: after that, get times and subtitles from
`groq`, `local` or the offline component.

## speak_text and speak_text_offline (components)

Text to a sound file. The output is the path of the file; `apiResponse: file:` sends it.

```yaml
component:
  name: speak_text
  with:
    text: "..."                 # required: Text to say. Groq takes up to 200 characters in a call
    backend: "elevenlabs"       # elevenlabs (ELEVENLABS_API_KEY), groq (GROQ_API_KEY), or local
    voice: "..."                # Voice id (elevenlabs) or name
    model: "..."                # Speech model
    format: "mp3"               # mp3, wav or opus. Groq makes only wav
    outputFile: "..."           # Default: a new file in the temporary folder, kept for a day
    baseURL: "..."              # Default for local: http://localhost:8880/v1
```

`speak_text_offline` needs no key: `text`, `voice` (a language such as `en`, `de`),
`speed` (words a minute) and `outputFile`. It runs `espeak-ng` and makes a WAV file.

## generate_image (component)

Make a picture from a text. The output is the path of the picture. Each call costs money.

```yaml
component:
  name: generate_image
  with:
    prompt: "..."               # required: What the picture shows
    backend: "openai"           # openai (OPENAI_API_KEY) or local
    model: "..."                # Default for openai: gpt-image-2.6-flare
    size: "1024x1024"           # also 1536x1024, 1024x1536. Default: auto
    quality: "low"              # low, medium, high or auto
    background: "auto"          # transparent (png or webp), opaque or auto
    format: "png"               # png, jpeg or webp
    outputFile: "..."           # Default: a new file in the temporary folder, kept for a day
    baseURL: "..."              # Default for local: http://localhost:8080/v1
```
