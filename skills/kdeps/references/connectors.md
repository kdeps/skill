# Connectors, Secrets and MCP Reference

A connector is a component for one web service. It calls a tool asset whose
`http:` block fixes the host, the headers and the auth. A workflow step and
the agent loop (`chat` with `loop:`) use the same tool.

## Call a connector

```yaml
# resources/issues.yaml
actionId: issues
name: Open issues
component:
  name: github_get
  with:
    path: repos/OWNER/REPO/issues?state=open
```

The result is the parsed JSON body: `output('issues')`.

| Components | Token sources (first set wins) |
|---|---|
| `github_get`, `github_post` | `GITHUB_TOKEN`, `GH_TOKEN`, vault `github_token` |
| `slack_get`, `slack_post` | `SLACK_BOT_TOKEN`, `SLACK_TOKEN`, vault `slack_token` |
| `notion_get`, `notion_post`, `notion_patch` | `NOTION_TOKEN`, `NOTION_API_KEY`, vault `notion_token` |
| `airtable_get`, `airtable_post`, `airtable_patch` | `AIRTABLE_TOKEN`, `AIRTABLE_API_KEY`, vault `airtable_token` |
| `stripe_get`, `stripe_post` | `STRIPE_SECRET_KEY`, `STRIPE_API_KEY`, vault `stripe_secret_key` |
| `jira_get`, `jira_post`, `jira_put` | `JIRA_URL`, `JIRA_EMAIL`, `JIRA_API_TOKEN` (or vault) |
| `telegram_get`, `telegram_post` | `TELEGRAM_BOT_TOKEN`, `TELEGRAM_TOKEN`, vault `telegram_bot_token` |
| `discord_get`, `discord_post` | `DISCORD_BOT_TOKEN`, vault `discord_bot_token` |
| `whatsapp_post` | `WHATSAPP_ACCESS_TOKEN`, vault `whatsapp_access_token` |

When Slack refuses a call (`ok: false`), the step fails with the reason, such as
`not_in_channel`. `telegram_post`, `whatsapp_post` and `discord_post` send a text that is
too long for the service (4096 or 2000 characters) in parts; the output is the last reply.
With no token, the call fails and names every source it tried. In the agent
loop, a connector with no token is not offered to the model.

## Secrets vault

Never put a key in `workflow.yaml`. Store it in the age-encrypted vault:

```bash
kdeps secret set github_token   # project vault (secrets.age next to workflow.yaml)
                                # outside a project: ~/.kdeps/secrets.age
```

| Where | Read it with |
|---|---|
| a resource expression | `secret('github_token')` |
| `~/.kdeps/config.yaml` | `${secret:github_token}` (and `${NAME}` for env vars) |
| a tool asset `env:` list | `"secret:github_token"` |

The vault password comes from `KDEPS_VAULT_PASSWORD`,
`KDEPS_VAULT_PASSWORD_FILE`, or a prompt. `deploy.runtime.env` values are
literal: no `${...}` expansion.

## MCP client

The `mcp` component calls a tool of any MCP server, local (stdio) or remote
(Streamable HTTP). A `chat` lists servers under `mcp:` to offer their tools.
kdeps evaluates `{{ }}` in `server`, `args`, `env`, `url` and `headers` of each
`mcp:` and `a2a:` tool before the call, so a token can come from `secret()` or
`env()`. `kdeps doctor .` connects to each server and agent and checks its tools or skills.
To serve a workflow as MCP tools, see `workflow-input.md` (MCP server).

## A2A client

Call a skill of another A2A agent (protocol 0.3.0), local or remote. The
arguments are one data part of `message/send`, so the remote run sees them as
its body.

```yaml
# resources/triage.yaml: a fixed step, no model
actionId: triage
name: Triage
component:
  name: a2a
  with:
    skill: triage
    arguments: {ticket: "{{ input('ticket') }}"}
    url: https://agent.example/a2a          # or server: kdeps, args: [run, triage/workflow.yaml, --a2a]
    headers: {Authorization: "Bearer {{ secret('a2a_token') }}"}
```

Set exactly one of `server` and `url`. `operation: list` returns the agent's
skills. The result is `{"text": ..., "structured": {...}}`. In a chat, a tool
with an `a2a:` block (`server`/`args`/`env` or `url`/`headers`) offers the skill
to the model; the tool name is the skill name.

## OAuth2 (expiring tokens)

An HTTP connection in `~/.kdeps/config.yaml` can get its token from a token
endpoint. kdeps caches it and gets a new one when it expires:

```yaml
http_connections:
  crm:
    auth:
      type: oauth2
      tokenUrl: https://auth.example.com/oauth/token
      clientId: "${CRM_CLIENT_ID}"
      clientSecret: "${secret:crm_client_secret}"
      refreshToken: "${secret:crm_refresh_token}"   # leave out: client_credentials
      scopes: [read]
```

Use it with `component: {name: http_request, with: {url: ..., connectionName: crm}}`.
Without `tokenUrl`, `type: oauth2` sends `token:` as is. A tool asset uses an
`http.oauth2:` block with the same fields (templates over `.env`); after a
401 it gets a new token and retries once. Tokens live in the process only.

## Add a connector

A connector is two YAML files, no Go code:

1. `assets/tools/<name>.yaml` - the `http:` block (`env:`, `method`, `url`,
   `headers`, optional `oauth2:`).
2. `assets/components/<name>/component.yaml` - calls the tool on the kdeps API.

In the `http:` block, `error:` (a template) makes a 200 answer a failure, `split:`
sends a long text in parts, `require:` stops a call that cannot work, and `save:`
writes the answer to a file.

Give the tool a tier in `assets/policy/permission.yaml`: `T0` reads, `T1` writes.
