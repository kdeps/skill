# Answers that kdeps checks (`harness.output`)

Read this when a chat step must sort, translate, collect details, read a document, answer from documents or tables, write a text to rules, find themes in comments, score a list, match two lists, correct a text, summarize a document, or get the tasks out of a meeting. `score`, `match`, `correct`, `summary` and `tasks` need kdeps 3.49.0.

A model cannot count, forgets details and makes up values. With one of these keys under
`chat.harness.output`, the model does a small job, and kdeps checks it, asks again, counts
and adds up. Use them in place of a JSON schema with a long prompt.

| The task | Key | Output |
|---|---|---|
| Give a message a label | `choices` | `{choice}`; `many: true`: `{choices}` |
| Translate a text or a file | `translate` | `{translation, language, translated, reused, check}` |
| Get the details of a booking or a request from a person | `collect` | `{status, complete, values, question, field, told, other, missing, problems}` |
| Take data out of an invoice, a letter, a CV | `extract` | `{complete, values, words, missing, check}` |
| Answer from your own documents, with the source | `cite` | `{found, answer, sources, check}` |
| Write a text with a length and words of your choice | `write` | `{text, ok, check, characters, words, tries}` |
| Answer a question about CSV, Excel or a database | `query` | `{answer, found, query, columns, rows, count, more, tries, check}` |
| Find what a list of comments is about, with counts | `themes` | `{themes, items, total, other, empty, check}` |
| Give a list of texts points and put them in order | `score` | `{items: [{rank, score, levels, quotes, out, check}], total, check}` |
| Find the same thing in two lists that use other words | `match` | `{items: [{match, alike, closest, check}], left, matched, total, check}` |
| Correct spelling and grammar, and nothing else | `correct` | `{text, changes, check}` |
| The main points of a report or a contract, each with its sentences | `summary` | `{points: [{text, said, place, source}], text, check}` |
| Get the tasks and decisions out of a meeting or an email thread | `tasks` | `{tasks: [{what, who, due, when, said}], decisions, people, check}` |

Rules for all of them:

- One step has one of these keys. They do not go with each other, or with `schema`, `keys`,
  `parser`, `rag.chunk` or `loop:` (only `choices` goes with a loop).
- The `prompt` is only the text or the question. Write no instruction such as "answer in
  JSON": kdeps tells the model what to do. What it must know more goes in `note`.
- The output is the record itself: `output('sort').choice`, not `.message.content`.
- `check` lists what a person must look at. The step does not fail for it: test it in the
  next step (`len(output('translate').check) == 0`), or show it.
- They need a language model: PyBot cannot do it. `ministral3` is a good start. `llama3.2` is
  3 times as fast and makes more mistakes. For long lists or files set `model.timeout: 5m`.

`tests/fixtures/workflows/answer-forms/` has all of them, with evals that need no model.

## Labels (`choices`)

```yaml
# resources/sort.yaml
actionId: sort
chat:
  model: {name: llama3.2}
  context:
    prompt: "{{ get('message', 'param') }}"
  harness:
    output:
      votes: 3                  # optional: ask 3 times; adds confidence (0 to 1) and votes
      choices:                  # label: what belongs there; or a list, or an expression
        billing: "money: a payment, an invoice, a refund"
        bug: something in the app does not work
        other: none of the labels above
```

- Add a label such as `other`, or a message that fits nowhere still gets a label.
- `many: true` gives every label that fits, and can give none. Not with `votes`.
- A list of messages: `flow.items: ["{{ fromCSV(file('tickets.csv')) }}"]` with
  `prompt: "{{ item.text }}"`. Each result has the fields of its row and `choice`.
- Examples from a file: `context.fewShot: {from: "{{ fromCSV(file('examples.csv')) }}", selectK: 5}`,
  with the columns `prompt` and `answer`.
- Measure it: `accuracy(output('sort'), 'label', 'choice')` compares the right label of each
  row with the answer. It gives `right`, `total`, `share`, `labels`, `mistakes` and `wrong`.

## A translation (`translate`)

```yaml
# resources/translate.yaml
actionId: translate
chat:
  model: {name: ministral3}
  context:
    prompt: "{{ file('locales/en.json') }}"
  harness:
    output:
      translate:                # translate: nl is the short form
        to: nl
        have: "{{ file('locales/nl.json') }}"     # only the texts that it lacks go to the model
        glossary: {cart: winkelwagen}             # or the rows of a file: term, translation
        keep: [Acme]
        note: The buttons of a web shop. Informal.
```

- It sees the format itself: text, Markdown, HTML, JSON, YAML, `.po`, `.properties`, `.strings`,
  Android `strings.xml`, `.srt`, `.vtt`. Keys, code, links, times and `{name}` stay.
- `have` keeps a text that changed in the source. Give the source of the last time in
  `haveFrom` too. Markdown, HTML and text always need `haveFrom`.
- A text that did not work stays in the source language, and is in `check`.
- Without a model, `checkTranslation(file('en.json'), file('nl.json'))` gives `ok`, `missing`,
  `broken`, `same` and `extra`.
- Word, PowerPoint and Excel: three steps with `office_texts` (`references/documents.md`).

## Details from a person (`collect`)

```yaml
# resources/collect.yaml
actionId: collect
chat:
  model: {name: ministral3}
  context:
    prompt: "{{ get('message', 'param') }}"       # only the message
  harness:
    output:
      collect:
        confirm: true                             # ask "Is this right?" before complete
        fields:                                   # the questions come in this order
          name: the name of the person who books
          people: {type: integer, min: 1, max: 12, message: We have tables for 12.}
          date: {type: date, min: today, ask: "For which day?"}
          phone: {type: phone, country: NL, optional: true}
```

- Answer with `output('collect').question`. It is empty when `complete` is true, and after the
  message `cancel` or `stop`. `status` is `asking`, `complete` or `cancelled`: give an answer of
  your own for the last two.
- `complete` is true one time. Save then: a step with
  `validations: {skip: ["!output('collect').complete"]}`. After that the values are forgotten.
- kdeps keeps the values in the HTTP session: the client sends its cookie or `X-Session-Id`, and
  `session:` in `workflow.yaml` sets where. In a bot, name the conversation:
  `session: "{{ input('message').chat.id }}"`.
- `type` is `text`, `integer`, `number`, `boolean`, `date`, `time`, `email`, `phone`, `url` or
  `iban`. More keys: `enum`, `pattern`, `check` (an expression with `value` and `values`).
- The questions of kdeps are in English. For another language, write `ask`, `message`,
  `confirm` and `change`.
- `check` of a field runs only when the message gives that field. When a rule is about two fields,
  such as a time that must not be past, write it on both: the other one is in `values`.
- After `confirm`, "no, with 5" changes the value and asks again. A bare "no" gives the text of
  `change`.
- `other: true`: the message is about something else. A second chat step can answer it.
- `have` is a record with what you know already. With `flow.items`, each message stands alone.

## Data out of a document (`extract`)

```yaml
# resources/read.yaml
actionId: read
chat:
  model: {name: ministral3}
  context:
    files: [invoices/jansen.pdf]                  # PDF, Office, email, text or a picture
  harness:
    output:
      extract:
        fields:
          number: the number of the invoice       # say what it is: this helps the most
          date: {type: date, description: the date of the invoice}
          subtotal: {type: number, description: the amount without tax}
          vat: {type: number, description: the amount of the tax}
          total: {type: number, description: the amount to pay}
          lines:
            description: what was sold
            fields: {item: what it is, amount: {type: number}}
        totals: {total: subtotal + vat, subtotal: lines.amount}
        rules: ["values.total < 5000"]
```

- Read `output('read').values.total`. `complete` is true when nothing is missing and all
  checks are good. Let only such a document go on, and give a person the others.
- A value that is not in the document is left out. `ownWords: true` is for a summary,
  `many: true` for a list of values, `optional: true` for what may be missing.
- `dates: mdy` or `dmy` for documents that write `03/04/2027`.
- All files of a folder: `flow.items: ["{{ filePaths('invoices/*.pdf') }}"]` with
  `files: ["{{ item }}"]`.

## An answer with its source (`cite`)

```yaml
# resources/reply.yaml
actionId: reply
flow: {requires: [find]}
chat:
  model: {name: ministral3}
  context:
    prompt: "{{ get('question', 'param') }}"      # only the question
  harness:
    output:
      cite:
        from: "{{ output('find') }}"              # embedding, vector_store, search_local, load_document
        notFound: I cannot find this in our documents.
```

- `sources` has `source` (the file), `place` (headings, page, row), `quote` (a copy of your
  text) and `passage`. `found: false` gives `notFound` as the `answer`.
- Without `from`, the texts are `context.files`: a question about one upload needs no index.
- For one short file, no index: `from: "{{ file('notes.txt') }}"`. A change of the file counts at the
  next question.
- It answers in the language of the question by itself. Do not name languages in `note:` or in the
  role: with "Answer a German question in German, and an English question in English",
  `ministral3` answered every question in German.
- For follow-up questions, give the last messages in `context.messages`.
- A greeting or a "thank you" is a question with no answer: answer it with a fixed text and a `skip:`.
- Fill the index with `load_document` (`source: docs`, `sections: true`) and `embedding` with
  `operation: replace` on a route of its own.

## A text to your rules (`write`)

```yaml
# resources/text.yaml
actionId: text
chat:
  model: {name: ministral3}
  context:
    prompt: Write a product text for our web shop.
  harness:
    output:
      write:                                      # write: 160 characters is the short form
        from: {name: Alder rain jacket, price: 89}     # the facts
        max: [2 sentences, 160 characters]        # characters, words, sentences, paragraphs; also min
        use: 89 euros                             # must be in the text
        avoid: [best, "cheap*"]                   # must not
        note: Friendly, for people who walk in the mountains.
```

- `ok: false` after the last try (`tries`, 4): `check` names each rule. Test `ok` before you send.
- A number that is not in the prompt, `from` or the files is an error of the text, unless
  `ownNumbers: true`. Markdown and emoji are taken out, unless `markdown: true`, `emoji: true`.
- Also `sentenceWords: 12` (plain language), `language: nl`, `like` (texts in your style),
  `versions: 3`, and `rules` (expressions that know `text`).
- `checkText(text, {max: '20 words', avoid: ['best']})` checks a text with no model.

## A question about tables (`query`)

```yaml
# resources/ask.yaml
actionId: ask
chat:
  model: {name: ministral3, timeout: 5m}
  context:
    prompt: "{{ get('question', 'param') }}"
  harness:
    output:
      query:                                      # query: data/orders.csv is the short form
        files: [data/orders.csv, data/customers.xlsx]
        about: {amount: "in euros, with VAT"}
        note: Revenue is the amount of the paid orders.
        hide: [customers.email]                   # the model does not see this column
```

- The model writes a `SELECT`, and kdeps runs it: the numbers are exact. Show `query` and
  `check` too, because a query can count the wrong thing.
- A database: `connection: shop` with `tables: [orders]` in place of `files` (a name of
  `databases:` or `sql_connections`). Records: `from: {orders: "{{ output('load').rows }}"}`.
  Filter them there when a caller may see only their own rows.
- `examples: [{question: ..., query: ...}]` helps the most when a question goes wrong.
- `onlyRows: true`: the model does not see the rows, and there is no `answer`.
- To write the SQL yourself, use the `table_query` component: no model.

## Themes in comments (`themes`)

```yaml
# resources/find.yaml
actionId: find
chat:
  model: {name: ministral3, timeout: 5m}
  context:
    prompt: What do our customers complain about?
  harness:
    output:
      themes:
        from: "{{ fromCSV(file('comments.csv')) }}"
        field: comment
        known: {Delivery: orders that come late}  # themes of the last time; new ones get new: true
```

- Each of `themes` has `name`, `about`, `count`, `share`, `new` and `quotes`. `items` has each
  record with its `theme`, so `pivot(output('find').items, 'theme', 'month')` works.
- `onlyKnown`, `many`, `most` (8), `least` (2), `quotes` (3), `sample`, `language`.
- One short question for each comment: 1000 comments take 10 to 50 minutes with a local model.
  Try `sample: 100` first, and use a `background: true` route.

## Score, match, correct, summarize, tasks

Each step has one of these five. `prompt:` is the text itself for `correct`, `summary` and
`tasks`. For `score` and `match` it says what the texts are, such as `answers of our support team`.

```yaml
harness:
  output:                       # one of these
    score:
      from: "{{ fromCSV(file('offers.csv')) }}"
      field: offer              # the field that the model reads
      criteria:
        installed: The supplier installs the machine for free
        price: {number: price, best: low, weight: 2}    # kdeps compares it, not the model
    match:
      from: "{{ fromCSV(file('payments.csv')) }}"
      field: text
      to: "{{ fromCSV(file('invoices.csv')) }}"
      toField: customer
      same: {amount: total}     # these fields must be equal
      once: true                # an entry goes to one text at most
    summary: 5 points           # the prompt is the text; or {from: "{{ get('load') }}", points: 8}
    correct: {language: en-GB, keep: [Acme]}            # or true
    tasks: {date: 2027-01-04, people: [Dana Cruz]}      # or true
```

- `score`: a criterion is a sentence, or `{about, levels: {no date: 0, within 3 months: 2}, weight: 2,
  must: true}`. With no `levels` it has `no`, `partly`, `yes`. `items` has the best first, with `score`
  from 0 to 100, `levels`, `quotes` and `check`. `from` can be one text. With `llama3.2`, set
  `quotes: false`. When the texts are about people, leave the name and the age out with `field`,
  and let a person decide.
- `match`: kdeps shows the model the 10 entries (`shortlist`) that are written most alike. An item
  with no match has `match: null` and up to 3 entries in `closest`; `left` has the entries that
  nothing matches. Use `ministral3`. For names that differ by a typing error, `closest()` needs no
  model (`references/expressions.md`).
- `correct`: a change of a number, a name, or to another word does not go in the text: it is in
  `check` with its reason. A file keeps its form, as with `translate`. Word files: three steps with
  `office_texts`, where the middle one has `correct: true`.
- `summary`: for a PDF, a `load_document` step and `from: "{{ output('load') }}"`, so each point has
  its page. With `from`, the prompt can be what the reader wants to know. kdeps checks the numbers,
  not the meaning: show `said` next to the point.
- `tasks`: `date` is the day of the meeting, and kdeps works out `due` from it ("before Friday").
  `who` is only a speaker or a name of `people`. It reads lines such as `Ann Lee: ...`, an email
  thread, a WhatsApp export, and `transcriptText(output('transcribe'))`.
- With `ministral3` on a computer with no graphics card, `score` takes about 15 seconds a text,
  `summary` and `tasks` 1 to 4 minutes for a page or two. Use a `background: true` route.

## Test them with no model

The mock of the step is what the model would say, not the output of the step. kdeps applies the
types and limits of the fields, but does not look if a mocked value of `extract` or `collect` is
in the text. To try that, run the step with a real model.

| Key | `mock:` |
|---|---|
| `choices` | the label: `sort: bug` |
| `translate`, `write` | the text |
| `collect`, `extract` | the values: `read: {number: A-17, total: 131}` |
| `cite` | the answer as a text, not a record; `""` is a question with no answer. kdeps compares its numbers with the texts |
| `query` | the query: `"SELECT COUNT(*) AS n FROM orders"`; `NONE` has no answer |
| `themes` | the words that put a comment in a theme: `{Delivery: [late, parcel]}` |
| `score` | a level for each text, or the words that give it: `rate: {need: {yes: [clinic, salon]}}` |
| `match` | a part of a text and a part of its entry: `find: {IBM: International Business Machines}` |
| `correct` | the corrected text. kdeps does not compare it, so `changes` and `check` are empty: to test them, give the record `{text, changes, check}` |
| `summary` | the points: `short: {points: [The rent goes up by 4 percent.]}` |
| `tasks` | the lists: `minutes: {tasks: [{what: Book rooms, who: Bo Smith, when: before Friday}]}` |
