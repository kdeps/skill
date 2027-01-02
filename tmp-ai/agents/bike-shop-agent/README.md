# Bike shop assistant

A customer assistant for the bike shop. It answers questions about opening
hours and prices, using a local language model (ministral3, runs on this
computer). The answers come only from `data/shop-info.txt`.

## Change the opening hours or prices

Edit `data/shop-info.txt` in any text editor. Plain text, one item per line.
The agent reads the file for every question, so a change applies at once: no
restart is needed.

## Start the agent

One time, download the model (3.2 GB, in the project folder):

```bash
kdeps model ministral3
```

Then start the agent:

```bash
kdeps run --dev
```

Open http://localhost:16395 in a browser. The first time, enter the API token
that `kdeps config --token` prints. `Ctrl+C` stops the agent.

Or call the API:

```bash
curl -X POST http://localhost:16395/api/v1/chat \
  -H "Authorization: Bearer $(kdeps config --token)" \
  -H "Content-Type: application/json" \
  -d '{"q": "What time do you open on Saturday?"}'
```

## Tests

```bash
kdeps validate
kdeps test
```

`kdeps test` needs no model.

## Project structure

```
bike-shop-agent/
├── data/
│   └── shop-info.txt    # opening hours and prices: edit this
├── public/
│   └── index.html       # web page for customers
├── resources/
│   ├── shop.yaml        # reads data/shop-info.txt
│   ├── llm.yaml         # the model: answers from the shop information
│   └── response.yaml    # the API response
├── workflow.yaml        # API server, web page, tests
└── README.md
```

## API

`POST /api/v1/chat` with `{"q": "..."}` returns
`{"success": true, "data": {"answer": "...", "model": "ministral3"}}`.
