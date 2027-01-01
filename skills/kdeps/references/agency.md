# Create an agency

Read this when two or more agents call each other: `agency.yaml`, the `agent:` step, and how to run and test an agency.

## Creating an agency

Structure:

```
my-agency/
|-- kdeps.pkg.yaml
|-- agency.yaml
`-- agents/
    |-- greeter/
    |   |-- workflow.yaml     # entry-point agent
    |   `-- resources/
    `-- responder/
        |-- workflow.yaml
        `-- resources/
```

`kdeps.pkg.yaml`:

```yaml
name: my-agency
version: "1.0.0"
type: agency
description: "A multi-agent pipeline"
license: Apache-2.0
tags: [agency, multi-agent]
```

`agency.yaml`:

```yaml
apiVersion: kdeps.io/v1
kind: Agency

metadata:
  name: my-agency
  version: "1.0.0"
  description: "A multi-agent pipeline"
  targetAgentId: greeter-agent   # matches metadata.name in an agent's workflow.yaml;
                                 # omit to use the first discovered agent

# Optional. Omit to auto-discover all agents/**/workflow.yaml and agents/*.kdeps.
# With a list, an agent that is not in it cannot be called.
agents:
  - agents/greeter
  - agents/responder
```

Each agent is a complete, standalone workflow (own `workflow.yaml`, own
resources, own `deploy:` block). Only the entry-point agent needs an `apiServer`;
an internal agent can do with this, or with no `deploy:` at all:

```yaml
deploy:
  runtime:
    timezone: "UTC"
```

Internal agents are called via the `agent:` resource:

```yaml
# inside the entry-point agent's resources/
actionId: delegate
name: Delegate to Responder
agent:
  name: responder-agent          # metadata.name of the target agent
  params:
    text: "{{ get('body') }}"    # readable as get('text') inside the target
```

The caller reads the target's `apiResponse.response` via `output('delegate')`
or `get('delegate')`. When the target answers `success: false`, the step fails
with its message and `statusCode`; use `flow.onError` to go on. `name:` can be an
expression, so a chat can select the agent. Give the chat `harness.output.choices` with the
names of the agents, and read the label: `name: "{{ get('classify').choice }}"`.

`kdeps validate my-agency/` checks each agent and the calls between them: a name
that no agent has, or two agents with one name, is an error. `kdeps run` prepares
every agent before the server is ready, and its flags apply to the entry agent.

The agents share one process:

- `.env`: the file next to `agency.yaml`, then the `.env` of each agent. The first value wins.
- `components/` next to `agency.yaml`: every agent can call them. An agent's own come first.
- `events/`, `harness/`, `actions/`, `presets/`: next to `agency.yaml` or in the entry
  agent. In another agent they have no effect, with a warning.

Run, package, and publish:

```bash
kdeps run my-agency/                       # or my-agency/agency.yaml
kdeps run my-agency/ --plan                # the server, models and packages of every agent; starts nothing
kdeps test my-agency/                      # the evals of every agent
kdeps run my-agency/agents/greeter         # one agent; it can still call the others
kdeps verify my-agency/                      # LLM-agnostic check
kdeps build --to package my-agency/        # -> my-agency-1.0.0.kagency
kdeps build my-agency/ --tag my-agency:latest           # Docker image
kdeps build --to iso my-agency/            # bootable ISO
kdeps build --to k8s my-agency/            # Kubernetes manifests
kdeps build --to binary my-agency-1.0.0.kagency --output dist/   # single binary
kdeps build --to binary my-agency-1.0.0.kagency --include-models  # binary + embedded
                                           # llamafiles: runs fully offline (~1.1 GB/model)
                                           # PyBot is not bundled: run kdeps model llama3.2 first
```

Publish to kdeps.io: `references/registry.md`.
