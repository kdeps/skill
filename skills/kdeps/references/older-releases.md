# When the user stays on kdeps 3.49.0 or 3.48.0

Read this when `kdeps --version` prints 3.49.0 or 3.48.0 and the user cannot update. The rest of this skill
is about 3.50.0. `kdeps validate` of 3.49.0 refuses `type: file` in a rule and
`deploy.alerts`, and warns about `feedback:`.

## What 3.49.0 does not have

| Subject | 3.49.0 | 3.50.0 |
|---|---|---|
| Everything in `references/running.md` | Not there | `kdeps add page`, `run --share`, `run --background`, `running`, `stop`, `restart`, `logs`, `undo`, `history`, `feedback`, `alerts` |
| A field with an uploaded file in `required:` | The request fails with "field is required". Use `check: ["request.file('receipt') != nil"]` | Accepted |
| `type: file` and `accept:` in a rule | Not there | There |
| The `curl` command and the OpenAPI file of a route that takes a file | JSON | A form (`multipart/form-data`) |
| `backend: ollama` on a chat step, and `kdeps build` | The image has no Ollama without `installOllama: true` | Ollama is in the image, except with `installOllama: false` |
| Models of Ollama in a container | The first question fails with `MODEL_NOT_FOUND` | Downloaded at the start |
| `KDEPS_DEFAULT_BACKEND: ollama` in `runtime.env` | `kdeps validate` refuses the model name | Accepted |
| Python and its packages in a container | Downloaded again at the first call, so a network is necessary | In the image |
| A limit such as `pandas>=2.0` in `pythonPackages` or `osPackages` | Ignored in the image | Used |
| Home folder of an Ubuntu image | `/app` | `/home/kdeps`: mount the volume on `/home/kdeps/.kdeps` |
| `docker-compose.yml` of `kdeps build --to package` | A volume for the databases only | Also one for what the agent saves |
| `requirementsFile` | Relative to the folder where kdeps runs | Relative to `workflow.yaml` |
| `kdeps remove` and `validate --fix` | The way back is the `.bak` file | `kdeps undo` too |
| A missing line in an editor (`kdeps lsp`) | Only the mistake | A quick fix adds it |
| `kdeps commands phone` | Looks in commands | Looks in flags too |
| `kdeps publish` with a price | Prints a formula for a pull request to `kdeps/registry` | The package is on sale at once |

With 3.49.0, `kdeps upgrade` brings the newest Docker templates: the Ollama image, `osPackages` on
Ubuntu and the home folder work after it. Build the image again.

## What 3.48.0 does not have

With 3.48.0, this part counts too. The changed behavior is silent, and `kdeps validate` of 3.48.0
refuses the new keys: `harness.output` with `score`, `match`, `correct`, `summary` or `tasks`, and
`flow.resume`. In place of them, use `themes`, `extract` or a `schema`.

| Subject | 3.48.0 | 3.49.0 and newer |
|---|---|---|
| `/mcp` and `/a2a` of an agent with a web page on the same port | No token asked | The API token |
| `KDEPS_BIND_HOST=127.0.0.1` and a `webhook:` with no host in `addr` | The port of the webhook stays open to other computers | Closed too; `addr: "0.0.0.0:16396"` opens it |
| `http_request` and a redirect to another host | Sends your own headers, such as `X-Api-Key`, to the new host | Does not send them |
| A `secret()` value in a `url:` | Is in the log and in the error of the step | `[redacted]` |
| Try again after a change | Send the request again | `kdeps replay` runs the last request of `kdeps run --dev` from the step that failed or changed; `--only STEP` one step, `--save NAME` writes an eval |
| `kdeps add curl`, `kdeps add openapi` | `kdeps add http_request`, `kdeps add connector` | A step or tools from the docs of an API |
| `kdeps compare`, `kdeps test --model` | `kdeps model NAME`, then `kdeps test` | Two models or versions next to each other |
| `kdeps map` | `kdeps run --plan` | Which step reads which, a diagram |
| `closest()`; `query`, `pick` and `text` in a `tool.yaml` | Not there | There |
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
