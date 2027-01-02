curl -LsSf https://raw.githubusercontent.com/kdeps/kdeps/main/install.sh | sh >/dev/null 2>&1
export PATH="$HOME/.local/bin:$PATH"; cd tmp-ai/$1
kdeps run --background --dev 2>&1 | grep -v Downloading | head -8; T=$(kdeps config --token)
post(){ curl -sS -m 320 -w '\n[%{http_code} %{time_total}s]\n' -X POST "http://127.0.0.1:16395$1" -H "Authorization: Bearer $T" -H 'Content-Type: application/json' -b jar -c jar -d "$2"; }
if [ $1 = chat ]; then
 for q in "I have eggs, rice and spinach, and 30 minutes." "How do I cook the first one?" "I cannot eat dairy. Something with pasta?"; do echo "== $q"; post /api/v1/chat "{\"q\":\"$q\"}"; done
else for u in $2; do echo "== $u"; post /api/v1/summarize "{\"url\":\"$u\"}"; done; fi
echo "=== logs"; kdeps logs --lines 400 | grep -v 'Downloading\|Building\|Executing' | tail -60; kdeps stop
