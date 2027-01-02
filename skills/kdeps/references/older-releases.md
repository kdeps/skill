# When the user stays on kdeps 3.49.0

Read this when `kdeps --version` prints 3.49.0 and the user cannot update. The rest of this skill
is about 3.50.0. `kdeps validate` of 3.49.0 refuses `type: file` in a rule and
`deploy.alerts`, and warns about `feedback:`. For 3.48.0 and older, also read the last section.

## What works differently

| Subject | 3.49.0 | 3.50.0 |
|---|---|---|
| Everything in `references/running.md` | Not there | `kdeps add page`, `run --share`, `run --background`, `running`, `stop`, `restart`, `logs`, `undo`, `history`, `feedback`, `alerts` |
| A field with an uploaded file in `required:` | The request fails with "field is required". Use `check: ["info('filecount') > 0"]` | Accepted |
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

## kdeps 3.48.0 and older

`kdeps validate` of 3.48.0 refuses `harness.output` with `score`, `match`, `correct`, `summary` or
`tasks`, and `flow.resume`: use `themes`, `extract` or a `schema`. There is no `kdeps replay`,
`compare`, `map`, `lsp`, `add curl` or `add openapi`. `/mcp` and `/a2a` ask for no token when the
agent has a web page on the same port: update an agent that is online.

The full list: https://kdeps.com/reference/upgrade-notes
