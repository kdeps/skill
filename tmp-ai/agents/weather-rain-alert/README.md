# weather-rain-alert

Every morning at 07:00 (Europe/Amsterdam), this agent asks the Open-Meteo
forecast for Amsterdam whether it will rain today. It sends you an email only
when at least 0.1 mm of rain is forecast for today. On a dry day it sends nothing.

## Set up (one time)

1. Copy `.env.example` to `.env` in this folder.
2. In `.env`, put your mail address in `EMAIL_ADDRESS` and the password in
   `EMAIL_PASSWORD`. Gmail, iCloud, Yahoo and Fastmail need an app password.
   Outlook and Hotmail accounts do not work.
3. The email is sent to `EMAIL_ADDRESS` itself.

## Start it

- Terminal: `kdeps run` (keeps the terminal open, `Ctrl+C` stops it).
- Background: `kdeps run --background`, then `kdeps logs weather-rain-alert`
  to read the output and `kdeps stop weather-rain-alert` to stop it.
- Double-click: `Start my agent.command` (macOS) or `Start my agent.cmd` (Windows).

The agent runs only while it is running, and the computer must be on and awake at 07:00.

## Check and test

- `kdeps validate`: checks the files (needs `.env` set).
- `kdeps test`: runs the two cases at the end of `workflow.yaml`. They need no
  network, no email and no model.
- `kdeps run --tick morning` runs the job once now, and really sends the email
  if it rains.

## Files

| File | What it does |
|---|---|
| `workflow.yaml` | The 07:00 schedule, the target step and the tests |
| `resources/forecast.yaml` | Reads the forecast for Amsterdam (Open-Meteo, no key) |
| `resources/mail.yaml` | Skips when no rain is forecast, otherwise sends the email |
| `.env` | Your mail account (never commit it) |
