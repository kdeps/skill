# Give the agent to the person

Read this before your last message to a user who does not program, and when other people get the
agent: colleagues, a friend with a copy of their own, somebody in another place.

Contents:

- What your last message says
- A file to double-click
- Things that surprise people
- Colleagues, each day, in the same network
- A friend who gets a copy of their own
- Somebody in another place
- "Does my data stay private?"

## What your last message says

Short, in the user's language, with no word of kdeps that they do not need:

1. What works now, and what you did **not** try. When no real model ran, say so, and give three
   questions to try, each with the answer that should come.
2. How to start it, how to stop it, and where it opens.
3. What the first start downloads (the size), and the memory that the model needs.
4. How to change the things that they will want to change: name the file, and say if the agent needs
   a new start.
5. How to go back: `kdeps history --save "before the change"` before you change a project that
   works, then `kdeps undo "before the change"`.

Facts for point 4:

| They change | It counts |
|---|---|
| A text that an expression reads, such as `{{ file('notes.txt') }}` | from the next question |
| A file in `resources/`, `workflow.yaml` | with `kdeps run --dev` at once, else after a new start |
| The page in `public/` | after they load the page again |

`kdeps undo` also takes back `notes.txt` and the other `.md` and `.txt` files that an expression
reads. Tell them to copy such a file first when they changed it since that version.

Move what the user will change out of the YAML files: facts into `notes.txt`, a list into a text
file with one item on each line, read with `file()`.

## A file to double-click

For a user who does not use a terminal. On a Mac, `Start my agent.command` in the project folder:

```bash
#!/bin/zsh -l
# Double-click: starts the agent. To stop it, close this window.
cd "$(dirname "$0")" || exit 1
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin"
kdeps run --dev
```

Then `chmod +x "Start my agent.command"`. Without the `export` line it does not find a kdeps that the
install script put in `~/.local/bin`. macOS can refuse such a file when it came by
email or as a download; one that you write on the user's Mac opens.

On Windows, `Start my agent.cmd`:

```bat
@echo off
rem Double-click: starts the agent. To stop it, close this window.
cd /d "%~dp0"
kdeps run --dev
pause
```

`pause` keeps the window open when the start fails, so that the user can read why.

To start it with the computer, with no window: https://kdeps.com/deploy/keep-running. On a Mac, that
does not work for a project in Documents, Desktop or Downloads.

## Things that surprise people

- The first `kdeps run` in a terminal can ask `Send the reports? [y/N]`, and then about language
  models. Enter answers no to both.
- The link of `Open it signed in` works one time, for 10 minutes. After that, the browser knows the
  token: they bookmark the address without the code.
- Closing the window stops the agent. With `kdeps run --background` it goes on, until the computer stops.
- The agent answers only while the computer is on and awake.
- The computer can ask if kdeps may accept connections from the network: Allow, when a phone or a
  colleague must reach it.
- Excel keeps a file that is open to itself, on Windows: a step that writes to the same `.xlsx` fails.
  Keep the rows in a database (`databases:`), and write the file from there, with `onError: continue`.
- `feed_read`, `write_file` and the steps that make documents need Python 3 on the computer:
  `xcode-select --install`, or `winget install Python.Python.3.12`.

## Colleagues, each day, in the same network

`kdeps run --share` is for a try: its link ends with each stop. For each day, give each person a
token, and the address of the computer:

```bash
kdeps config --add-client ann      # prints the token of Ann; the next start knows it
kdeps run --background             # in 3.50.0, add --dev to the first start on a computer
```

- `hostIp: "0.0.0.0"`, which `kdeps new` writes, lets the network in. The address is
  `http://COMPUTER-NAME.local:16395` on a Mac (`scutil --get LocalHostName`), or the IP address. Set
  `KDEPS_BIND_PORT=16395` in `.env`, so that the port stays the same.
- They install nothing. The page asks for the token one time.
- `info('client')` is the name of the person, and empty for the owner. Use it in `check:` for a route
  that only the owner may use: `info('client') == ''`.
- There is no HTTPS: only in a network that they trust.

## A friend who gets a copy of their own

1. Take what is different for each person out of the files. Save it with a route of the page:
   `set('hotel', get('hotel', 'param'), 'saved')`, and read it with `get('hotel', 'saved', '')`. It is
   in `~/.kdeps/saved/NAME.json`, so a new version does not change it.
2. `kdeps verify .`, then `kdeps build --to package . --output dist/`: it makes
   `dist/NAME-VERSION.kdeps`, with no `.env` in it.
3. They install kdeps, then run `kdeps install ~/Downloads/NAME-VERSION.kdeps` and
   `kdeps run NAME --dev`. Before that, they install the programs that the steps need, such as uv
   for a `python` step: `references/resources.md`, "Programs that a step needs".
4. For a new version, raise `metadata.version` and send the new file. They run
   `kdeps upgrade ~/Downloads/NAME-NEW.kdeps`. Saved values and `.env` stay. A file that they changed
   is replaced, and stays next to the new one as `.bak`: say so.

Write the message for the friend too, with each line to copy, and try the steps in an empty home:
`HOME=$(mktemp -d) kdeps install FILE`.

## Somebody in another place

```bash
cloudflared tunnel --url http://localhost:16395          # prints https://....trycloudflare.com
kdeps run --share=https://WORDS.trycloudflare.com        # in a second terminal: prints the link to send
```

`brew install cloudflared`, or `winget install Cloudflare.cloudflared`; no account. Each start has a
new address. The company of the tunnel can see what people send. An address that stays needs a
server: `references/online.md`.

## "Does my data stay private?"

Answer with what `kdeps run --plan` lists below `Connects to`. With a local model and
`deploy.allowedHosts: []`, the steps reach only this computer. The internet is then used for the
model and the parts of kdeps. Code in `python` and `exec` steps is not limited by it. Also name the
ways that are not kdeps: a project folder in iCloud, OneDrive or Dropbox is copied to that company
(often the Desktop and Documents are), and so is a file that they send by email.
