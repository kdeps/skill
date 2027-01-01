# What a kdeps after 3.48.0 adds or changes

Read this when `kdeps --version` prints a nightly or a source build, or a release newer than
3.48.0, and the task needs something that 3.48.0 does not have. Do not use these in a project for
3.48.0: `kdeps validate` refuses the keys, and the changed behavior is silent.

## New keys of `harness.output`

They follow the rules at the top of `references/answer-forms.md`.

| The task | Key | Output |
|---|---|---|
| Give a list of texts points and put them in order | `score` | `{items: [{rank, score, levels, quotes, out, check}], total, check}` |
| Find the same thing in two lists that use other words | `match` | `{items: [{match, alike, closest, check}], left, matched, total, check}` |
| Correct spelling and grammar, and nothing else | `correct` | `{text, changes, check}` |
| The main points of a report or a contract, each with its sentences | `summary` | `{points: [{text, said, place, source}], text, check}` |
| Get the tasks and decisions out of a meeting or an email thread | `tasks` | `{tasks: [{what, who, due, when, said}], decisions, people, check}` |

```yaml
harness:
  output:                       # one of these
    score:
      from: "{{ fromCSV(file('offers.csv')) }}"
      field: offer              # the field that the model reads
      criteria:
        installed: The supplier installs the machine for free
        price: {number: price, best: low, weight: 2}    # kdeps compares it, not the model
    match:
      from: "{{ fromCSV(file('payments.csv')) }}"
      field: text
      to: "{{ fromCSV(file('invoices.csv')) }}"
      toField: customer
      same: {amount: total}     # these fields must be equal
      once: true                # an entry goes to one text at most
    summary: 5 points           # the prompt is the text; or {from: "{{ get('load') }}", points: 8}
    correct: {language: en-GB, keep: [Acme]}            # or true
    tasks: {date: 2027-01-04, people: [Dana Cruz]}      # or true
```

`flow.resume: true` next to `flow.items`: a long list that stopped goes on from the item where it
stopped. 3.48.0 refuses the key, and starts the list again.

On 3.48.0, use `themes`, `extract` or a `schema` in place of them.

## What works differently

| Subject | 3.48.0 | After 3.48.0 |
|---|---|---|
| `/mcp` and `/a2a` of an agent with a web page on the same port | No token asked | The API token |
| `KDEPS_BIND_HOST=127.0.0.1` and a `webhook:` with no host in `addr` | The port of the webhook stays open to other computers | Closed too; `addr: "0.0.0.0:16396"` opens it |
| `http_request` and a redirect to another host | Sends your own headers, such as `X-Api-Key`, to the new host | Does not send them |
| A `secret()` value in a `url:` | Is in the log and in the error of the step | `[redacted]` |
| Try again after a change | Send the request again | `kdeps replay` runs the last request of `kdeps run --dev` from the step that failed or changed; `--only STEP` one step, `--save NAME` writes an eval |
| `path: ~/Sorted/a.pdf` in a step or a tool | A folder with the name `~` | The home folder |
| `harness.output.schema` with no `type: object` and `properties:` | No warning | `kdeps validate` warns |
| `kdeps explain COMPONENT` | Knows only the components that were used before on this computer: use `kdeps info components/NAME` | Knows all |
| `role: You are a cook` in a chat message | No warning; the model never gets it as its role | `kdeps validate` warns and shows the `scenario:` to write |
| `cors.allowOrigins` with names, and a `POST` of a web page with another address | The steps run; the browser hides the answer | `403`, and nothing runs |
| `hostIp: "127.0.0.1"` and a container of `kdeps build` | The printed `docker run` opens the port to every computer | To that computer only; set `hostIp: "0.0.0.0"` when others must reach the container directly |
| An example token such as `dev-token` | No warning | `kdeps run` warns |
| PyBot with no Python on the computer | Does not start | kdeps downloads a Python for it |
| `vector_store` | Only Qdrant (with a collection that exists), Weaviate and Redis; always the default model of the backend; no `embedBackend: ollama` | Most databases, makes the collection, and uses `embedModel`, also with Ollama |
| `filePaths('docs')` with `kdeps run ../my-agent` | Looks in the folder where kdeps runs | Also finds the files of the project |
| `OUTPUT INSERTED.id` on SQL Server | `rowsAffected` only | The rows in `data`, as with `RETURNING` |
| `ftps://` with port 990 | Fails on many servers | Works |
| `.env` that Windows PowerShell 5.1 wrote | Not read, or the first variable is lost | Read |
| `before:` of a step that an eval mocks or fails, `after:` of one that it mocks | Does not run | Its expressions run |
| Two "yes" messages at once with `collect` | Both can be complete | One is complete |
| A bare "no" after `confirm` of `collect` | Can ask the same question again | Asks the text of `change` |
| A model that says nothing in a chat with `loop:` | The output is a notice | The step fails, `onError` applies |
| `apiResponse` with an empty `file:` and a `response:` | 404 | The response |
| Publish | `kdeps publish OWNER/REPO@v1.0.0` | `kdeps publish` in the project folder is enough |
| An approval token of the agent loop | 5 minutes from the request | 15 minutes from the approval |
| Free the files of a local model | Wait 10 seconds after the last agent stops | `kdeps model --stop` |
| Mistakes in an editor | `kdeps validate` | `kdeps lsp` |

The full list: https://kdeps.com/reference/upgrade-notes
