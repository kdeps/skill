# Put an agent online

Read this when other people must open the agent from anywhere. It holds the setup for one Linux
server with HTTPS, the tokens for people, and the checks. Each command with its explanation, for
the user: https://kdeps.com/deploy/online

You cannot do this alone, and it makes the agent public. Ask the user for the address of a server
(Ubuntu 24.04 or Debian 12, 1 GB of memory, or the size of the model and 2 GB) and a domain name
with an `A` record for it. Show the commands and wait for a yes before you run one on the server.

## Before

The pages in `public/` are open to everyone. The API needs a token. These lines open more:

```bash
grep -rnE "public: true|serverType: app|webhook:|mcp:|a2a:|loop:|tools:" workflow.yaml resources/
```

| Line | Who can use it | Do this |
|---|---|---|
| `public: true`, `serverType: app` | Strangers, with no token | Remove it, or put a password on the whole site in Caddy |
| `webhook:` | Everyone who knows the address | Add `verify:` |
| `mcp:`, `a2a:` | Programs with a token. On 3.48.0 and older, strangers too, when the agent has a web page | Update kdeps |
| `loop:`, `tools:` | The model acts for each person who writes to it | Name only the tools that it needs, not `loop: true`. Add `KDEPS_PERMISSION_MODE=read-only` to the env file below if no step writes |

Set two limits below the `deploy:` that is there:

```yaml
deploy:
  limits:
    tokens: {day: 200000}            # the model stops here: a limit for the costs
  apiServer:
    trustedProxies: ["127.0.0.1"]    # Caddy; without it all visitors share one rate limit
```

- `.env` has the keys of the agent: `scp -r` copies it too. Never put it in git.

## On the server

```bash
scp -r my-agent root@SERVER:/opt/                # on the computer of the user; the rest on the server
apt-get update && apt-get install -y caddy curl python3
curl -LsSf https://raw.githubusercontent.com/kdeps/kdeps/main/install.sh | sh -s -- -b /usr/local/bin
curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR=/usr/local/bin sh   # only for a project with a python step
useradd --create-home agent && chown -R agent: /opt/my-agent
(umask 077; cat > /etc/my-agent.env <<EOF
KDEPS_BIND_HOST=127.0.0.1
KDEPS_BIND_PORT=16395
KDEPS_API_AUTH_TOKEN=$(openssl rand -hex 32)
EOF
)
```

`KDEPS_BIND_HOST=127.0.0.1` closes the port of kdeps to the internet: only Caddy reaches it. It
also closes the port of a `webhook:`. On 3.48.0 and older, set the `addr:` of the webhook.

```ini
# /etc/systemd/system/my-agent.service
[Unit]
Description=my-agent (kdeps)
After=network-online.target
Wants=network-online.target

[Service]
User=agent
WorkingDirectory=/opt/my-agent
EnvironmentFile=/etc/my-agent.env
ExecStart=/usr/local/bin/kdeps run workflow.yaml
Restart=on-failure
RestartSec=5
KillMode=mixed
TimeoutStopSec=75

[Install]
WantedBy=multi-user.target
```

```text
# /etc/caddy/Caddyfile: Caddy gets the certificate and renews it
agent.example.com {
	reverse_proxy 127.0.0.1:16395
}
```

```bash
systemctl daemon-reload && systemctl enable --now my-agent && systemctl reload caddy
journalctl -u my-agent -n 30                     # the first start downloads the model
cd /opt/my-agent && sudo -u agent -H kdeps config --add-client alice   # prints a token for one person
systemctl restart my-agent                       # reads the new token
```

Open the ports 80 and 443 in the firewall of the provider, and not 16395.

To hear when it fails, add `KDEPS_ALERT_TO=` with a webhook URL or an email address to the env file,
and run `kdeps alerts --test` with the same variables (`references/running.md`).

## Check it from another computer

```bash
curl https://agent.example.com/health                                   # {"status":"ok",...}
curl -i -X POST https://agent.example.com/api/v1/chat -d '{}'           # 401
curl -m 5 http://SERVER:16395/health                                    # no connection
```

## Other ways

- Docker: `kdeps build --to package .` writes a `docker-compose.yml`: https://kdeps.com/deploy/docker
- Kubernetes: https://kdeps.com/deploy/kubernetes
- A colleague or a phone, now, until you stop kdeps: `kdeps run --share` (`references/running.md`)
- Only the user needs it, on their own computer, all day: https://kdeps.com/deploy/keep-running
- Limits for requests and for the cost of a model: `references/workflow-settings.md`
