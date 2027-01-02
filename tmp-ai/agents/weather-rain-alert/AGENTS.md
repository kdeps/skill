# weather-rain-alert

This is a kdeps workflow. kdeps runs it from the YAML files in this directory.

## For coding agents

Use the kdeps skill to create or change this project when it is installed. It knows the
kdeps YAML format, so what it writes validates. To install it:

```bash
npx skills add https://github.com/kdeps/skill --skill kdeps
```

Without the skill, follow the rules below and check every change with `kdeps validate .`
(`--format json` gives file, line and column). `kdeps explain chat.loop` says what a key does and
lists the keys below it, `kdeps explain WORD` finds a key, and `kdeps explain http_request` shows
the inputs of a component. `kdeps schema resource` prints every key of a step as JSON Schema.

## Rules

- `workflow.yaml` names the workflow, how it is served (`deploy:`) and
  `metadata.targetActionId`, the resource whose output is the answer.
- Each file in `resources/` is one resource with an `actionId`.
  `flow.requires` lists the resources that run before it.
- `get('name')` reads a field of the request. `get('STEP')` reads the output
  of the step with that `actionId`: `get('llm').message.content` is the
  reply of the chat step `llm`.
- `kdeps add COMPONENT ID --before STEP` adds a step that STEP reads,
  `kdeps rename OLD NEW` renames a step in every file, and
  `kdeps remove STEP` removes one.
- To call an HTTP API: `kdeps add curl URL -H ... -d ...` makes a step of the curl
  command in its docs, and `kdeps add openapi FILE` lists the calls of its OpenAPI file.
- A `chat` makes one model call. `loop: true` runs it as the agent loop,
  and a `loop:` mapping sets its rules (`tools`, `maxRounds`, `session`,
  `memory`).
- To store data, add `databases: {main: {setup: db/}}` to `workflow.yaml` and SQL files
  that make the tables to `db/`. A step uses it with `component: {name: sql, with:
  {connectionName: main, query: ..., params: [...]}}`.
- Run it: `kdeps run --dev`. When a request fails, `kdeps replay --show` has what each
  step returned, and `kdeps replay` tries it again from that step after your change.
- `kdeps run --background --dev` gives the terminal back. Then use `kdeps logs`, `kdeps stop`.
- When a change made it worse, `kdeps undo` takes it back: `kdeps history` lists the versions.
- `kdeps add page` makes `public/index.html` again with a form for each route. Run it after
  you change the fields of a route (`validations:`); a field for a file has `type: file`.
- `kdeps add page --feedback` lets people say if an answer was good. `kdeps feedback` shows
  what they said, and `kdeps feedback ID --save NAME --expect TEXT` makes a test of it.
- `kdeps map` shows the steps, which step reads which, and where each one is.
  `kdeps map --output README.md` draws them in the README: run it again after you add
  or remove a step.
- After a change of a prompt: `kdeps compare` runs the evals with your files and with the
  last commit. `kdeps compare MODEL` does it with another model. Both need evals without `mock:`.

Docs: https://kdeps.com/workflow/
