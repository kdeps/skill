curl -LsSf https://raw.githubusercontent.com/kdeps/kdeps/main/install.sh | sh >/dev/null 2>&1
export PATH="$HOME/.local/bin:$PATH"; cd tmp-ai/$1
kdeps run --background --dev 2>&1 | grep -v Downloading | head -8; T=$(kdeps config --token)
post(){ curl -sS -m 200 -w '\n[%{http_code} %{time_total}s]\n' -X POST "http://127.0.0.1:16395$1" -H "Authorization: Bearer $T" -H 'Content-Type: application/json' -b jar -c jar -d "$2"; }
if [ $1 = chat ]; then
 for i in $(seq 1 45); do for q in "What does a puncture repair cost?" "And on Saturday, when are you open?" "Which question did I ask just before this one?"; do echo "$i $q"; post /api/v1/chat "{\"q\":\"$q\"}" | cut -c1-330; done; [ $SECONDS -gt 330 ] && break; done
else for u in $2; do echo "== $u"; post /api/v1/summarize "{\"url\":\"$u\"}"; done; fi
echo "=== logs"; kdeps logs --lines 400 | grep -v 'Downloading\|Building\|Executing' | tail -60; kdeps stop
