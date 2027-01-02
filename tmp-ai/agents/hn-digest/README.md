# hn-digest

Each weekday at 8:30 (this computer's time), reads https://hnrss.org/frontpage, writes one
line about each of the first five stories with a local model (ministral3), and sends the
text to you on Telegram. The model sees only each title and address, not the article.

## Set up (once)

1. In Telegram, message @BotFather, send `/newbot`, and copy the token.
2. Send any message to your new bot. Open `https://api.telegram.org/bot<TOKEN>/getUpdates`
   in your browser and note the number in `"chat":{"id":...}`.
3. `cp .env.example .env`, then fill in `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHAT_ID`.

The computer needs Python 3. The first start downloads the model (3.2 GB); it needs about
5.3 GB of memory.

## Run

    kdeps run --tick morning   # one run now: sends the message
    kdeps run --background     # keep it running for the schedule
    kdeps running              # is it running?
    kdeps logs                 # its output
    kdeps stop                 # stop it

The computer must be on and awake at 8:30. A missed time is not made up later. After a
restart of the computer, start it again.

## Change

- Time or days: `schedule:` in `workflow.yaml`
- How the lines are written: `resources/summarize.yaml`
- Number of stories: `limit:` in `resources/feed.yaml`

Start it again after a change. Check with `kdeps validate .` and `kdeps test`.
