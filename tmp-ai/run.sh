#!/usr/bin/env bash
# usage: run.sh AGENT
curl -LsSf https://raw.githubusercontent.com/kdeps/kdeps/main/install.sh | sh
export PATH="$HOME/.local/bin:$PATH"; kdeps --version
cd "tmp-ai/agents/$1"
post(){ echo "--- POST $1 $2"; curl -sS -m 400 -w '\n[%{http_code} %{time_total}s]\n' -X POST "http://127.0.0.1:16395$1" -H "Authorization: Bearer $(kdeps config --token)" -H 'Content-Type: application/json' -b /tmp/jar -c /tmp/jar -d "$2"; }
export TELEGRAM_BOT_TOKEN=000:dummy TELEGRAM_CHAT_ID=42
kdeps validate .; kdeps test
case $1 in
weather-rain-alert) export EMAIL_ADDRESS=a@example.com EMAIL_PASSWORD=x; sed -i 's/< 0.1/< -1/' resources/mail.yaml; time timeout 100 kdeps run --tick morning --instrument=t; echo "exit $?"; kdeps instrument show t --steps | head -c 5000;;
hn-digest) time kdeps run --tick morning --instrument=t; echo "exit $?"; kdeps instrument show t --steps | head -c 9000;;
*) time kdeps run --background --dev
 case $1 in
 nora) post /api/v1/chat '{"q":"I have eggs, rice and spinach, and 30 minutes."}'; post /api/v1/chat '{"q":"How do I cook the first one?"}'; post /api/v1/chat '{"q":"I cannot eat dairy. Something with pasta?"}';;
 bike-shop-agent) post /api/v1/chat '{"q":"Are you open on Sunday?"}'; post /api/v1/chat '{"q":"What does a puncture repair cost?"}'; post /api/v1/chat '{"q":"And on Saturday?"}'; sed -i 's/Puncture repair: 10/Puncture repair: 13/' data/shop-info.txt; post /api/v1/chat '{"q":"What does a puncture repair cost?"}';;
 support-triage) for m in "I was charged twice this month, please fix it today!" "The app crashes when I open my profile. Logging in again helps." "Do you have a store in Utrecht?"; do post /api/v1/triage "{\"message\":\"$m\"}"; done;;
 summarizer) for u in https://en.wikipedia.org/wiki/Tea https://example.com https://go.dev/blog/go1.22 https://hnrss.org/frontpage; do post /api/v1/summarize "{\"url\":\"$u\"}"; done;;
 expenses) curl -sS -w '\n[%{http_code}]\n' -H "Authorization: Bearer $(kdeps config --token)" -F file=@testdata/expenses.csv http://127.0.0.1:16395/api/v1/report;;
 salon-booking) B='{"name":"Ann","phone":"0612345678","day":"2099-03-03","time":"10:00"}'; post /api/v1/book "$B"; post /api/v1/book "$B"; post /api/v1/day '{"day":"2099-03-03"}'
  echo "--- a customer with no token"; curl -sS -w '\n[%{http_code}]\n' -X POST http://127.0.0.1:16395/api/v1/book -H 'Content-Type: application/json' -d '{"name":"Bob","phone":"0612345678","day":"2099-03-04","time":"10:00"}'
  curl -sS -w '\n[%{http_code}]\n' -X POST http://127.0.0.1:16395/api/v1/day -H 'Content-Type: application/json' -d '{"day":"2099-03-03"}';;
 esac
 echo "=== logs"; kdeps logs --lines 60; kdeps stop;;
esac
exit 0
