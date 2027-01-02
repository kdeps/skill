# summarizer

Send the address of a web page, get a summary of three sentences.

## Start and stop

    kdeps run --dev

`Ctrl+C` stops it. The first start downloads the model `ministral3` (3.2 GB).

## Ask for a summary

In a second terminal:

    curl -X POST http://127.0.0.1:16395/api/v1/summarize \
      -H "Authorization: Bearer $(kdeps config --token)" \
      -H "Content-Type: application/json" \
      -d '{"url": "https://example.com"}'

The answer:

    {"success": true, "data": {"summary": "...", "ok": true, "check": []}}

`ok` is `false` when the summary breaks a rule (not three sentences, or a number
that the page does not have). `check` then says which.

## Good to know

- Only this computer can reach the agent (`hostIp` in `workflow.yaml`).
- Only the first 20000 characters of a page are summarized.
- A smaller, faster and less accurate model (1.1 GB): `kdeps model llama3.2`.
- Check a change: `kdeps validate` and `kdeps test`.
