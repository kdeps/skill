# Show it to people, run it, take a change back

Read this when the user wants a web page for an agent, a link for a phone or a colleague, an agent
that goes on when the terminal closes, an earlier version of the project, the opinion of the people
who use it, or a message when it fails. All of it is new in kdeps 3.50.0. A complete project:
`tests/fixtures/workflows/upload-form/`.

Contents:

- A web page with a form
- Show it on a phone or to a colleague
- Run in the background
- Take a change back
- Hear when an answer is wrong
- Hear when an agent fails

## A web page with a form

```bash
kdeps add page                   # public/index.html with a form for each route, and deploy.webServer
kdeps add page /claim /report    # only these routes
kdeps add page --feedback        # also asks below each answer if it was good
```

Write `validations:` first: the fields come from there, and `kdeps add page` is better than HTML of
your own. `type:` gives the kind of input, `enum:` a list, `description:` the help, `message:` the
text for a wrong value, and the `description:` of the route the title. A field that a step reads and
no rule names is in the form as optional.

- Run it again after a change of the fields: it writes only the block `kdeps-forms` and keeps the
  other text, the style and the `title`, `button` and `label` that somebody changed. `kdeps validate`
  says when the page is older than the routes.
- It does not write over a page that it did not make, except with `--replace` (ask the user first) or
  next to it with `--output public/form.html`. The page that `kdeps new` made is replaced when
  nobody changed it.
- The page calls the API at its own address: leave `portNum` of `deploy.webServer` out. It asks for
  the API token one time; give each person one with `kdeps config --add-client ann`.
- It does not show the words of a model while it writes them, and a route with `*` gets no form.

## Show it on a phone or to a colleague

```bash
kdeps run --share                # a link and a QR code for the same Wi-Fi, until kdeps stops
kdeps run --dev --share          # also loads each change
kdeps run --share=https://words.trycloudflare.com   # the address of a tunnel that runs already
```

- Each person who opens the link gets a token of their own (`guest-1`), which ends with the run. A
  step reads the name with `info('client')`.
- `--share` opens the server to the network, also with `hostIp: "127.0.0.1"`, and there is no HTTPS. With the address of a tunnel, `hostIp` stays as it is. The two commands of a tunnel: `references/hand-over.md`. Start
  it only when the user asks for it. Routes with `public: true` and apps of `webServer` need no link.
- A page that you wrote gets an address and a token to enter. To open it with no question, send the
  `code` of `location.hash` as `{"code": "..."}` to `POST /_kdeps/sign-in`: the answer has `token`.
- For an address that stays: `references/online.md`.

## Run in the background

`kdeps run` keeps the terminal. In a coding agent, use these in place of `nohup` or `&`:

```bash
kdeps run --background --dev     # ends when the agent is ready; an error when the start fails
kdeps running --format json      # every kdeps run of this account: name, address, folder, pid, log
kdeps logs my-agent --lines 100  # the output, also after it ended; --follow shows each new line
kdeps restart my-agent           # the same flags again, after a change (without --dev)
kdeps stop my-agent              # by its name, folder or port; finishes the requests in progress
```

- In the project folder, leave the name out. `--now` ends the requests too. Never run
  `kdeps stop --all`: it also stops agents of the user that are not yours.
- Without `--dev`, the first start on a computer needs `KDEPS_API_AUTH_TOKEN`. (`--share` makes one too.)
- It does not go with `--interactive`, `--share`, `--plan`, `--mcp`, `--a2a`, `--tick`, `--event`,
  `--file`, `--prompt` or `--skill`, and a project with no API, page or listener runs one time.
- When the port is in use, the agent takes the next one and says so: read the address. On Windows,
  3.50.0 can stop with `port 16395 is in use` in place of that: give `--port 16400`.
- It does not start with the computer: for that, https://kdeps.com/deploy/keep-running.

## Take a change back

kdeps keeps a version of the project when `kdeps run --dev` loads a change, at `kdeps new` and
`kdeps test`, and before and after `kdeps add`, `rename`, `remove`, `model` and `validate --fix`.

```bash
kdeps history                    # the versions, and which one answered or passed its tests
kdeps history 4                  # each line that is different now
kdeps undo --dry-run             # which files the last change touched
kdeps undo                       # take it back; again: the change before it; --redo: forward again
kdeps undo --working             # the last version that answered a request or passed kdeps test
kdeps undo --file resources/llm.yaml      # one file
kdeps history --save "good answers"       # before a large change; then: kdeps undo "good answers"
```

- Your own edits are in a version only after `kdeps run --dev`, `kdeps test` or `kdeps history`. Run
  `kdeps history --save NAME` before you change a project that works.
- `kdeps undo` also takes back what the user changed since that version. Look at `--dry-run` first.
- A `.md` or `.txt` file that an expression reads, such as `file('notes.txt')`, is in a version: `kdeps undo`
  takes back the user's last changes of it too. Copy it first.
- Not in a version: `.env`, databases, data files such as `.csv` and `.json` outside the folders of
  the agent, and files of more than 1 MB. It does not touch git.
- The versions are in `~/.kdeps/projects` (the last 100). `KDEPS_KEEP_VERSIONS=false` keeps none.

## Hear when an answer is wrong

```yaml
# workflow.yaml (part); kdeps add page --feedback writes the key and the page
deploy:
  apiServer:
    feedback: true
```

Each answer then has an address in `meta.feedback` (a file has it in the header `Kdeps-Feedback`).
A page or a program of your own sends `{"good": false, "comment": "..."}` there with `POST` and no
token, within 24 hours and before the server stops.

```bash
kdeps feedback                   # how many were good, for each version of the workflow, and the bad ones
kdeps feedback cf36c1            # one in full
kdeps feedback cf36c1 --save "return time" --expect "30 days"   # a test in evals/; it runs the real model
kdeps feedback --since 7d --format csv
```

- Only rated answers are kept: 90 days, 1000 for a project. They have the words of people: read the
  file in `evals/` before you commit it, and leave it out of a package that you share.
- Raise `metadata.version` when you change a prompt or a model, so that the numbers show if it helped.
- No rating for an error, a chat bot, MCP or A2A.

## Hear when an agent fails

```bash
# .env: a webhook of Slack, Teams, Discord, Google Chat, Telegram or ntfy, a URL of your own, or an email
KDEPS_ALERT_TO=https://hooks.slack.com/services/...
KDEPS_ALERT_PING=https://hc-ping.com/...      # optional: kdeps calls it every 5 minutes
```

A dead program cannot send a message: for "tell me when it stopped", the user needs such an outside
monitor. On a computer that is off at night, leave `KDEPS_ALERT_PING` out, and let the last step call
the monitor with `http_request` after the work.

```bash
kdeps alerts --test              # sends a test message and says if it arrived; ask the user first
kdeps alerts                     # what fails now, since when, and the whole error; --all: every agent
```

```yaml
# workflow.yaml (part): only when one failure is normal for this agent
deploy:
  alerts:
    after: 3       # failed runs in a row before the message (default 1)
    remind: 2d     # one more message while it still fails (default 24h)
```

- One message when a failure starts and one when it is over, for schedules, listeners, routes that
  answer 500 or higher, and a `kdeps run` that does not start. None under `--dev` and `kdeps test`.
- No failure: a refused request (400), an `onError` that goes on, a rejected approval.
- The message names the step, not the text of the error. A webhook URL is a secret: `.env` only.
- For email, also set `KDEPS_SMTP_HOST`, `KDEPS_SMTP_USERNAME` and `KDEPS_SMTP_PASSWORD`. With
  `allowedHosts`, add the host of the address.
