# Verify, test and look after a project

Read this before you say a project is done: `kdeps validate`, `kdeps verify`, every form of an eval (`mock:`, `event:`, `then:`, judges), and work in a team.

## Verify before finishing

Always validate, verify registry readiness, then run:

```bash
kdeps validate .                 # exit 1 = validation error; run from package root
kdeps verify .                   # exit 1 = a key in any text file, or a .env that git would publish;
                                 # WARN = review model names (also: the only model is pybot)
export KDEPS_API_AUTH_TOKEN="$(openssl rand -hex 32)"   # required whenever apiServer is set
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
the chat steps inside the other agents. The mock of a chat with `harness.output.choices`, `extract`,
`query` and so on is the label, the values or the query: see `references/answer-forms.md`. A case that meets an `approval:` answers it with `approve: true|false`;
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

`fail:` makes a step fail (actionId -> error text), to test its `onError`. A step with `items`
fails as a whole, and a mock is the same for each item, so a case cannot mix a good and a bad item. `then:`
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
