# Create a component

Read this when the user wants a reusable step with typed inputs: `component.yaml`, its files, its evals and how a workflow calls it.

## Creating a component

`kdeps new my-tool --template component` scaffolds one (one input, one chat):
under `components/my-tool/` when run inside a workflow, else in `my-tool/`.

**Local use** — auto-discovered from `components/` next to a workflow; no
registration in `workflow.yaml` needed:

```
my-workflow/
|-- workflow.yaml
`-- components/
    `-- greeter/
        |-- component.yaml
        `-- .env              # optional; auto-loaded lowest-priority env vars
```

Put the component's steps in the `resources:` list of `component.yaml`, or one
per file in a `resources/` folder beside it. A call runs the inline steps first,
then the files by name; a step with `requires:` runs after the ones it names.

A component can bring its own files, and its own `components/` folder with the
components that it calls:

```yaml
# components/price/component.yaml (part), next to scripts/price.py and data/rates.csv
setup:
  commands:
    - 'test -f "$COMPONENT_DIR/data/rates.csv"'   # setup and teardown: the variable, no {{ }}
resources:
  - actionId: rates
    component:
      name: python
      with:
        scriptFile: scripts/price.py              # also found in the component's folder
        args: ["{{ componentDir() }}/data/rates.csv", "{{ input('item') }}"]
```

`scriptFile`, `file()` and the files of a chat look in the working directory, the
project, then the component. A command starts in the working directory, so give it a
full path with `componentDir()`. See `tests/fixtures/workflows/env-templates/`.

**Registry distribution** — the component directory is the package root:

```
greeter/
|-- kdeps.pkg.yaml
|-- component.yaml
|-- .env              # optional
`-- README.md         # optional
```

`kdeps.pkg.yaml` for a standalone component (optional):

```yaml
name: greeter
version: "1.0.0"
type: component
description: "A greeting component"
license: Apache-2.0
tags: [greeting]
```

`component.yaml`:

```yaml
apiVersion: kdeps.io/v1
kind: Component
metadata:
  name: greeter               # unique within the workflow
  version: "1.0.0"
  description: "A greeting component"
  targetActionId: greet       # the resource whose output the call returns; default: the last one that ran
setup:                        # runs once, before the first call; again at the next call if it failed
  pythonPackages: [requests]  # installed via uv pip install
  osPackages: []              # apk / apt-get / brew, auto-detected
  commands: []                # shell commands after installs; non-zero exit = error
teardown:
  commands: []                # best-effort, runs after every invocation
interface:
  inputs:                     # the public contract; types: string, integer, number, boolean, array, object
    - name: message
      type: string
      required: true
      description: "Greeting message"
    - name: recipient
      type: string
      required: false
      default: "World"
  # outputFields: [data]      # the fields of the result, the most used first: kdeps validate then finds a
                              # wrong field. outputItemFields for a list, outputListFields for lists in the result
  # requireOneOf:             # optional: a call must set one input of each group
  #   - [message, messageFile]
resources:
  - actionId: greet           # prefix with component name to avoid collisions
    name: Greet
    apiResponse:
      response:
        text: "{{ input('message') }}, {{ input('recipient') }}!"
evals:                        # kdeps test components/greeter
  - name: greets by name
    input: {message: Hello, recipient: Ada}       # the with: values
    assert:
      body: {contains: "Hello, Ada!"}
```

Inside component resources, read caller `with:` values via
`get('<componentName>.<input>')` or `input('<input>')`, not `get('<input>')`. An
input that the caller left out has its default or no value; a request field of the
same name does not fill it (see `references/expressions.md`).

Calling it from a workflow resource:

```yaml
actionId: main
name: Call Greeter
component:
  name: greeter
  with:                       # validated against interface.inputs
    message: "Hello"
    recipient: "KDeps"
```

- Result is read via `output('main')` (the **caller's** actionId). When the component
  ends in an `apiResponse`, the values of `response:` are under `.data`:
  `output('main').data.text`.
- A resource that fails, or an `apiResponse` with `success: false`, fails the calling
  step with its message and `statusCode`; `flow.onError` on that step goes on.
- Values get the declared type: lists and maps stay lists and maps, and JSON text for
  an `array` or `object` input becomes one.
- A call with a `version:` that is not the component's is an error in `kdeps validate`.
- Missing required input = error. Unknown key in `with:` = warning, ignored.
  Omitted optional input = default applied.
- The same component can be called from multiple resources; inputs are scoped
  per caller actionId.
- Env vars resolve as `{COMPONENT_NAME_UPPER}_{VAR}` first, then plain `{VAR}`,
  then the component's `.env` file.

Package and publish:

```bash
kdeps validate components/greeter           # this component alone: input names, types, targetActionId
kdeps build --to package ./components/greeter  # -> greeter-1.0.0.komponent
kdeps verify ./components/greeter          # LLM-agnostic check (no hardcoded secrets)
kdeps install <package>                     # install a registry component
```

To publish: tag a release, run `kdeps publish OWNER/REPO@v1.0.0`, and
open a PR to `github.com/kdeps/registry` with the printed formula. Full steps in `references/registry.md`.
