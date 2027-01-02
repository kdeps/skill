# support-triage

A kdeps agent with one API. Send it a customer message and it returns:

- `category`: `billing`, `technical` or `other`
- `urgency`: `low`, `medium` or `high`
- `draft_reply`: a short draft reply to the customer

The language model is `ministral3`, a local model that runs on this computer.

## Start

```bash
cd support-triage
kdeps model ministral3          # once: downloads the local model (3.2 GB)
kdeps run --dev                 # starts the API on 127.0.0.1:16395
```

## Ask

```bash
curl -s -X POST http://127.0.0.1:16395/api/v1/triage \
  -H 'Content-Type: application/json' \
  -d '{"message": "I was charged twice for my invoice this month."}'
```

## Check

```bash
kdeps validate .
kdeps test
```
