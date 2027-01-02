# kdeps Expression Reference

Functions and operators usable in any field that supports `{{ }}`
interpolation and in expression lists (`before:`, `after:`,
`validations.check`, `validations.skip`, `onError.expr`, `onError.when`).

Contents (find a section by its heading, and read only that part):

- Templates (Jinja2)
- Core functions
- Data handling
- Data files: JSON lines, XML, YAML, TOML
- Markdown, HTML and charts
- Dates and numbers
- Deadlines, working days and opening hours
- Reports: CSV and tables
- Arrays and strings
- Lists and statistics
- Combine tables
- Check a model's work, and transcripts
- Text forms
- Patterns: get values out of a text
- Compare two versions
- Ids, hashes, signatures and tokens
- Web addresses
- Money, units and durations
- Contact details
- Places
- QR codes and barcodes
- Operators
- Iteration context
- Resource-specific accessors
- Usage contexts

## Templates (Jinja2)

A template changes a workflow, resource or component file when kdeps reads it, before
there is a request. The names in the `{{ }}` decide what runs:

| In the `{{ }}` | What it is |
|---|---|
| only `env.NAME`, with filters: `{{ env.PORT \| default(16395) }}` | template: once, when kdeps reads the file |
| only names that `{% set %}` or `{% for %}` makes in the file | template |
| all else: `{{ get('q') }}`, `{{ upper(env.NAME) }}`, `{{ env('NAME') }}` | expression: at each request |

Both work in one file and in one line, with no `{% raw %}`:

```yaml
deploy:
  apiServer:
    hostIp: "{{ env.HOST_IP | default('127.0.0.1') }}"   # a text: quotes
    portNum: {{ env.PORT | default(16395) }}             # a number: no quotes
    routes:
{% for lang in env.LANGUAGES | default('en,nl') | split(',') %}
      - path: /{{ lang }}
        methods: [GET]
{% endfor %}
```

- `env` has the shell and `.env`. A variable that is not set is an empty text, and
  `kdeps validate` warns with the file and line. `default('x', true)` also replaces an empty one.
- `{% include '../parts/chat.yaml' %}` is relative to the file that has it. Keep parts out of
  `resources/`: kdeps loads each YAML file there as a step.
- `{% if get('q') %}` and a `{% for %}` over `output('search').results` are errors: there is no
  request yet. Use `validations:`, `map`, `filter`, `join` or a `python` step.
- `workflow.yaml.j2`, `resources/NAME.yaml.j2` and `component.yaml.j2` work like the names
  without `.j2`; when both are there, the one without `.j2` is used, with a warning.
- Any other `NAME.j2` becomes the file `NAME` when kdeps runs (`public/index.html.j2`), again
  after a change. `kdeps build` packs only the template. Keep the made files and
  `.kdeps-rendered` out of git.
- A template runs again in a container. `docker-compose.yml` and `kdeps build --to k8s` list its
  variables: one with no default is required, one with a default is optional.
- Never put a key in a template: use `secret('NAME')` or `env('NAME')`.

## Core functions

```yaml
get('q')                        # read data, auto-detect source (param, resource output, ...)
get('Authorization', 'header')  # type hints: param, header, session, saved, memory,
get('user_id', 'session')       #   item, file, filepath, filetype
get('priority', 'param')        # the query and the JSON body only: what required: and rules:
                                # check. A plain get('priority') also reads a header of that name
get('last', 'saved', 0)         # what an earlier run saved, or 0; get('last') alone does not find it
env('API_KEY')                  # an environment variable; get('API_KEY', 'env') gives the text "env"
env('LIMIT', '100')             # with a default: kdeps validate does not ask for the variable
get('limit', 10)                # second positional arg can also be a default, of any type
get('limit', 'param', 10)       # the source, then the default

set('count', 1)                 # store in memory: this request only
set('user', data, 'session')    # store in session (persists across requests of
                                # the same caller; see session: in workflow-settings.md)
set('last', 20, 'saved')        # for every next run of the workflow, whoever starts it, also after
                                # a restart (~/.kdeps/saved/NAME.json); set('last', nil, 'saved') removes it.
                                # Use it in a schedule, poll or folder listener: 'session' is new in each run.
                                # A value that cannot be stored (0/0, a function) stops the run too.
                                # Another storage name stops the run. For counters and many records: a database.

output('llmResource')           # output of a step, by actionId, and nothing else: nil when the
                                # step did not run. Use it for a step with skip:, methods: or
                                # routes:. In kdeps 3.47.0 and older, get('llmResource'),
                                # get('llmResource', {}) and the name llmResource alone then
                                # read a request field with that name, so a caller can set the
                                # result. From 3.48.0 on, they give nil for the name of a step
                                # (a name under validations still reads the request).
get('code', 'memory')           # only what set() stored in this run: nil when no step stored it.
                                # Use it when a step with skip:, methods: or routes: stores the
                                # value. get('code') then reads ?code=... from the request.
input()                         # the whole body, or the whole event of a listener
input('q')                      # strictly request inputs: param, header, body (a header too:
                                # for query and body only, get('q', 'param'));
                                # input.q is the same, input.user.name goes deeper;
                                # inside component resources, reads interface inputs

file('faq.txt')                 # the text of a file of the project, by its path from the folder
                                # of workflow.yaml (in an agency: the folder of that agent)
file('notes/*.md')              # a list with the text of each file; no uploads: request.file('FIELD')
file('notes/*.md', 'first')     # selectors: first, last, count, all, mime:<type>
filePaths('invoices/*.{pdf,docx}')  # the paths of the files in a folder, for flow.items; ** is any depth
componentDir()                  # full path of the component's folder; an error outside a component

info('ID')                      # request metadata: ID, IP, timestamp (RFC3339),
info('timestamp')               #   path, method, sessionId, client, filecount, files,
                                #   filetypes
get('_output')                  # result of the inline step just before, in the same resource

session()                       # the entire session data object
renewSession()                  # a new session ID, same values: call it at login
fill(file('templates/letter.md'), person)   # {{Name}} in the text gets person.Name; a name with no
                                # value stops the run and lists the names that there are
clearSession()                  # delete every session value: log out
forgetChat(info('sessionId'))   # delete the conversation with this loop.session id; true when there was one
memory_save('color', 'red')     # a fact that lasts across runs, shared by all callers
memory_search('color')[0].value # best match first; map(memory_list(), .key) lists the keys
memory_delete('color')
usage()                         # tokens of this run so far; usage('summarize'): of one step. Fields: calls,
                                # promptTokens, cachedTokens, completionTokens, totalTokens, cost (or null)
env('VAR')                      # environment variable (component-scoped prefix
                                # checked first inside components)
```

## Data handling

```yaml
json(get('userData'))                 # stringify to JSON
safe(user, "profile.address.city")    # nil-safe nested access; nil if path invalid
debug(get('httpResponse'))            # pretty-printed JSON for debugging
default(get('limit'), 10)             # fallback when nil or an empty text
type(get('value'))                    # "string", "int", "float", "bool", "array", "map", "nil"
int("123")  float("3.14")  string(42) # casting; string() writes a list or object as JSON
```

## Data files: JSON lines, XML, YAML, TOML

```yaml
fromJSONL(text)   toJSONL(rows)       # a JSON value on each line (fromJSON does not read it)
fromYAML(text)    toYAML(value)       # more than one document (---) gives a list
fromTOML(text)    toTOML(value)       # a field without a value is left out
fromXML(text)     toXML(value)
json(value, 2)                        # JSON with line breaks
fromXML(input('fileContent'), {lists: ['InvoiceLine'], attributes: false}).Invoice
toXML({reply: {'@id': 12, status: 'received'}}, {declaration: true, order: ['status']})
safe(get('data'), 'orders[0].customer.name')   # also [-1], [*] (a list), '["full.name"]'
```

`fromXML` gives an object with the root element as its one field. An element with only
text is the text, one that is there more than once is a list (`lists` names those that are
always a list), an attribute is a field that starts with `@`, and the text of an element
with attributes is `#text` (`attributes: false` leaves them out). Prefixes (`cbc:ID`) are
left out. Every value is a text: `float(.Amount)`. `toXML` writes the elements of an object
in alphabetical order unless `order` names the first ones. A text that a function cannot
read stops the step and names the line; only `fromJSON` gives nothing. A date in YAML or
TOML is a text. To answer with XML, set `apiResponse.headers.Content-Type: application/xml`;
the body of a request that is not JSON is in `request.rawBody`.

## Markdown, HTML and charts

```yaml
toHTML(get('text'))                          # the HTML of a Markdown text (GitHub Markdown: tables, tasks, footnotes)
toHTML(get('text'), {page: true})            # a whole page with a title and a style; also title:, lang:
toHTML(text, {raw: true})                    # keeps all HTML, a script too: only for your own text
toMarkdown(get('fetch').body, 'main')        # HTML as Markdown for a model; the CSS selector is optional
fromMarkdown(text)                           # .meta .body .title .text .headings .sections .links .images .tables .tasks .code
fromMarkdown(get('note')).tables[0].rows     # objects with a text for each column: sum(rows, float(.Sales))
filter(fromMarkdown(get('note')).tasks, !.done)
htmlText(html, 'h1.title')  htmlFind(html, 'a.result')   # the text of elements / elements with their attributes
chart({type: 'bar', title: 'Sales', rows: get('rows'), x: 'month', y: ['sales', 'cost']})   # SVG text
chart({type: 'pie', labels: ['North', 'South'], values: [420, 310], show_values: true})
```

`toHTML` leaves out front matter and what can run code or change the page (`<script>`,
`<style>`, `<iframe>`, forms, `onclick`, `javascript:` links); it keeps pictures.
`fromMarkdown(text).text` is the text without marks, for an email with no HTML or a step
that reads aloud; `.meta` has the front matter (YAML between `---`, TOML between `+++`),
`.sections` a `{level, title, text}` for each heading. `toMarkdown` leaves out scripts,
styles, forms and hidden elements, and puts no `\` before a star. `htmlText` gives a line
for each heading, paragraph, list item and row, with a space between the cells.

To answer with a page or a chart, make it the whole response and set the type:

```yaml
apiResponse:
  headers:
    Content-Type: text/html; charset=utf-8     # image/svg+xml for chart({...})
  response: "{{ toHTML(get('text'), {page: true}) }}"
```

`kdeps run workflow.yaml > page.html` prints an answer that is not JSON as it is. The
settings of `chart()` are those of `chart_write` in `references/documents.md`.

## Dates and numbers

```yaml
formatDate(now())                                       # 2026-12-25
formatDate(now(), 'dddd D MMMM YYYY')                   # Friday 25 December 2026
formatDate('2026-12-25T10:30:00Z', 'DD/MM/YYYY HH:mm', 'Asia/Tokyo')   # a time zone
formatDate(now(), 'long', 'fr')                         # 25 décembre 2026: a language; also 'short'
date('25/12/2026', 'DD/MM/YYYY')                        # reads a date; ISO texts and Unix times need no format
date(get('due')) < now()                                # compare
now() + duration('7d')                                  # 90m, 24h, 7d, 1w, 1d12h
round(16.58333, 2)                                      # 16.58; floor(), ceil(), abs()
formatNumber(2500000.5, 2)                              # 2,500,000.50 (a text: calculate first)
formatNumber(2500000.5, 2, 'de')                        # 2.500.000,50
```

In words, in English: `date('tomorrow 9:00')`, `date('next friday')`, `date('friday at 5pm')`,
`date('in half an hour')`, `date('3 days ago')`. A day without a time is at 00:00.

Format parts: `YYYY MM DD HH mm ss`, `MMMM`/`MMM` and `dddd`/`ddd` (names), `hh A`, `Z`;
other words go in `[brackets]`. The time zone is `deploy.runtime.timezone`, else that of
the computer. `now()` also has the methods of a Go time: `now().Year()`, `now().Unix()`.

## Deadlines, working days and opening hours

```yaml
dateAdd(now(), 3)  dateAdd('2026-01-31', 1, 'month')    # days; 2026-02-28: a short month gives its last day
dateAdd(now(), '2 hours')                               # an amount below zero is earlier
startOf(now(), 'month')  endOf(now(), 'quarter')        # hour, day, week (Monday), month, quarter, year
weekday(now())  weekNumber(now())  quarter(now())       # 1 is Monday, 7 is Sunday; the ISO week
addWorkingDays('2026-12-30', 3)                         # 2027-01-04
addWorkingDays('2026-12-30', 3, 'NL')                   # 2027-01-05: not on a holiday of the Netherlands
workingDays(now(), get('due'), ['NL', '2026-12-24'])    # a country and a day of your own
isWorkingDay(now(), 'DE-BY')                            # a region after a dash: US-CA, GB-SCT
publicHolidays('NL', 2027)  holidayName('2027-04-27', 'NL')   # [{date, name}, ...]; King's Day
isOpen('Mon-Fri 09:00-17:30, Sat 10:00-14:00', now(), 'Europe/Amsterdam', 'NL')   # time, zone, holidays
nextOpen(hours)  closesAt(hours)                        # closesAt gives nothing when it is closed
addWorkingHours(get('created'), 4, 'Mon-Fri 09:00-17:00')   # an answer within four working hours
workingHours(get('created'), now(), 'Mon-Fri 09:00-17:00')
```

Holidays are known for 250 countries, 2020 to 2040, from an open source list: tell the user to
check a date that matters. The country also sets the weekend; else give it as the next
argument, `nil` for no holidays: `addWorkingDays(d, 3, nil, ['fri', 'sat'])`.

## Reports: CSV and tables

```yaml
fromCSV(input('fileContent'))                # a list of objects; the first row has the names
                                             # (kdeps run --file orders.xlsx: the first sheet is CSV)
toCSV(rows, ['city', 'total'])               # no columns: every field, in alphabetical order
toCSV(rows, {bom: true, delimiter: ';'})     # for Excel
toTable(rows, ['city', 'total'])             # Markdown; a third argument 'html' for an email
sortBy(rows, 'total', 'desc')  sortBy(rows, ['city', 'total'])  groupBy(rows, 'city')  toPairs(object)   # a field name in quotes, or .total
sortText(rows, {by: 'name', language: 'sv'}) # the order of a dictionary
```

```yaml
after:                                       # one row per city; `- |` because of the `: ` in it
  - |
    set('cities', map(toPairs(groupBy(get('orders').data, 'city')),
      {city: #[0], orders: len(#[1]), total: sum(#[1], 'total')}))
```

## Arrays and strings

```yaml
filter(get('users'), .status == 'active')   # . = current element
map(get('users'), .name)
map(get('users'), {name: .name, row: #index + 1})   # another shape
find(get('users'), .id == 7)  any(...)  all(...)  none(...)  uniq(list)
count(get('users'))  count(get('users'), .paid)   # the number of items, or of those that match
where(get('users'), 'city', 'Oslo')         # the rows with that value; with a number: that number or more
sum(get('prices'))  min(...)  max(...)  mean(...)  median(...)
sum(get('orders'), 'total')                 # a field name in quotes, also 'customer.age'; or .price * .qty
len(get('items'))                           # array or string length (characters)
get('items')[0:5]  get('items')[-10:]       # slices; negative counts from the end
first(get('items'))  last(get('items'))  first(get('items'), 3)   # with a number: a list
indexOf(list, value)                        # the place from 0, or -1
1..5                                        # the list 1, 2, 3, 4, 5; range(1, 5) is the same

lower(s)  upper(s)  trim(s)
split(get('csv'), ',')  join(get('items'), ', ')
replace(get('text'), 'old', 'new')
truncate(get('text'), 200)                  # first 200 characters, then ... when cut
mask(get('text'))                           # ann@example.com -> [EMAIL]; mask(s, 'email', 'phone') for some kinds
get('text') | truncate(200)                 # the same: | passes the left value first
```

## Lists and statistics

The name of a field is a text in quotes and can have dots. A list that is not there
counts as an empty list. A number in a text (a CSV column, a form field) counts as a
number in `sum`, `mean`, `median`, `min`, `max` and the statistics; a text with no number
stops the run and names it.

```yaml
range(5)  range(2, 6)  range(0, 100, 25)    # the end is included: range(1, 5) has the 5
chunk(list, 10)  window(list, 2)  drop(list, 2)  nth(list, -1)
zip(a, b)  transpose(rows)                  # fromPairs(zip(['tea', 'milk'], [3, 2])) is {tea: 3, milk: 2}
pluck(rows, 'total')                        # the field of each record
pick(record, 'a', 'b')  omit(record, 'a')   # also for a list of records
keyBy(rows, 'id')  countBy(rows, 'city')    # countBy: {Bergen: 1, Oslo: 2}
minBy(rows, 'total')  maxBy(rows, 'total')  # the record
unique(list)  uniqBy(rows, 'city')  compact(list)   # compact: no null, '', [] or {}; 0 and false stay
without(list, 1, 2)  difference(a, b)  intersection(a, b)  union(a, b)
includes(list, value)  append(list, value)  prepend(list, value)
product(list)  runningTotal(list)
variance(list)  stddev(list)                # of a sample; stddev(list, 'population')
percentile(list, 90)  mode(list)
stats(list)                                 # {count, sum, min, max, mean, median, stddev}
shuffle(list)  sample(list)  sample(list, 3)
```

There is no `partition`: write `filter` two times. `sum`, `mean`, `min`, `max` and the
statistics leave out a `null` and an empty cell, and `sortBy` puts such a row last.

## Combine tables

A table is a list of records: from `fromCSV(file('data/orders.csv'))`, `sheet_read`, `sql`
or an API. The number `7` and the text `'7'` are the same value in a join.

```yaml
joinTables(orders, customers, 'customer_id')          # every order, with the fields of its customer
joinTables(orders, customers, {customer_id: 'id'})    # other name in the second table; a list for more fields
joinTables(orders, customers, {customer_id: 'id'}, {keep: 'unmatched'})   # keep: left (default), matched,
                                                      # unmatched, all; also fields, prefix, first, ignore_case
keyBy(customers, 'id')[7]?.name                       # look up one; a number finds its key too
duplicates(people, 'email', {ignore_case: true})      # groups of rows with the same value; {similar: 0.85}
uniqBy(people, 'email', {ignore_case: true})          # the first of each; also ['name', 'city']
totals(orders, 'product', 'amount')                   # [{product: 'Tea', count: 2, amount: 10.5}, ...]
totals(orders, ['product', 'month'], {revenue: 'sum amount', best: 'max amount'})   # null: the whole table
pivot(orders, 'product', 'month', 'amount')           # a row a product, a column a month; 5th: 'mean', ...
rename(rows, {'Order No': 'order'})
```

A field name that no row has is an error that lists the fields. `1,200.00` is a text: read it
with `parseNumber(.amount)` first. For files with many rows, or for a model, use the
`table_query` component (SQL over the files).

## Check a model's work, and transcripts

```yaml
accuracy(rows, 'label', 'choice')     # the right label against the answer: right, total, share, labels, mistakes, wrong
checkTranslation(file('en.json'), file('nl.json'))   # ok, texts, missing, broken, same, extra; one .po file alone
checkText(text, {max: '20 words', use: ['7 March'], avoid: ['best']})   # ok, check, characters, words
closest('Jansen bv', customers, 'name', {least: 0.3})   # the entry of a list that is written most alike, or null
closest('blu pen', ['Red pen', 'Blue pen'], {most: 2})  # [{match, alike}, ...]; no model: see match in answer-forms.md
transcript(file('meeting.vtt'))       # a list of {start, end, text, speaker} from .srt or .vtt, as responseFormat: segments
transcriptText(segments)              # [0:01] Ann Lee: Good morning. ...; {times: false} leaves the times out
subtitles(segments, 'srt', {shift: -2.5})   # a subtitle file: 'srt' or 'vtt'; also width, lines
```

## Text forms

```yaml
slug('Crème Brûlée & Co.')                  # creme-brulee-co; slug(text, '_')
fileName('Report: Q3/Q4 results?.pdf')      # Report Q3-Q4 results.pdf: a safe name for a file a caller names
stripAccents(text)
camelCase(s)  pascalCase(s)  snakeCase(s)  kebabCase(s)  constantCase(s)  sentenceCase(s)
titleCase('  ann  DE VRIES ')               # Ann De Vries; capitalize(text); initials('Ann de Vries') is ADV
squish('  a \n  b ')                        # a b
cleanText(get('email'))                     # the same paragraphs, without invisible characters and extra empty lines
isBlank(value)                              # missing, only spaces, an empty list or record; 0 and false are not
words(text)  wordCount(text)  sentences(text)  lines(text)  readingTime(text)
truncateWords(text, 4)                      # the first 4 words, then ...
countOf(text, 'part')
padLeft(42, 6, '0')  padRight('Total', 10, '.')  center('MENU', 12, '=')   # 000042
wrap(text, 72)  indent(text, '> ')  dedent(text)
get('title') | squish | slug                # a function with one argument needs no brackets after |
```

## Patterns: get values out of a text

```yaml
match(get('mail'), '[A-Z]-\d+')                         # the first match, or nil: 'A-10293'
match(get('mail'), 'order (\w+)', {ignore_case: true})  # one ( ): that part; several: a list
match(get('mail'), '(?P<series>[A-Z])-(?P<no>\d+)').no  # parts with a name: a record
matchAll(get('mail'), '[A-Z]-\d+')                      # a list, empty when nothing matches
regexReplace('Lee, Ann', '(\w+), (\w+)', '$2 $1')      # Ann Lee; replace() looks for the text as written
regexSplit('a, b;c', '\s*[,;]\s*')                     # ['a', 'b', 'c']
extract(get('mail'), 'email')                           # a list; kinds: email, link, phone, number, amount,
first(extract(get('mail'), 'link')) ?? 'no link'        #   date, hashtag, mention, ip, iban, card
sum(map(extract(get('invoice'), 'amount'), .value))     # amount: {text, value, currency}
```

A backslash in YAML: inside double quotes YAML reads `"\d"` itself and fails. Write the
expression in single quotes outside and double inside, in a `|` block, or write `\\d`
inside double quotes. A plain line with ` #` in a pattern is cut by YAML: use `- |`. The
patterns are Go's: no look-ahead and no `\1`. `matches` gives only true or false.

## Compare two versions

```yaml
diff(get('old'), get('new'))                            # as diff -u; an empty text when nothing changed
diff(get('old'), get('new'), {format: 'markdown', by: 'word'})   # ~~old~~**new**; also html, inline
diff({qty: 2}, {qty: 3})                                # records and lists: "~ qty: was 2, now 3"
changes(get('old'), get('new')).same                    # also added, removed, changed, changes, similarity
# .added, .removed and .changed are counts. .changes is the list: each entry has change
# ('added', 'removed' or 'changed'), key, field, old, new and path. Try one: kdeps eval "..."
changes(fromCSV(get('a')), fromCSV(get('b')), {key: 'sku', ignore: ['updated_at']})   # rows in any order
similarity('kitten', 'sitting')                         # 0.6154, from 0 to 1
```

Put `diff(...)` in a prompt in place of both texts: fewer tokens, and the model cannot
miss a change. For two files, use `compare_files` (`references/documents.md`).

## Ids, hashes, signatures and tokens

```yaml
uuid()  uuid(7)                             # uuid(7) sorts by time
random()  random(1, 6)                      # 0 up to 1; a whole number, both ends included
randomText(8)  randomText(6, 'digits')      # safe for a login code; also letters, lower, upper, hex, or your own signs
hash(get('email'))                          # sha256 hex; hash(text, 'md5'), hash(text, 'sha256', 'base64')
hmac(secret('SHOP_SECRET'), request.rawBody, 'sha256', 'base64')   # hmacSHA256(key, data) is the hex form
secureEqual(request.headers['X-Hub-Signature-256'], 'sha256=' + hmac(env('APP_SECRET'), request.rawBody))
jwt({sub: get('user')}, secret('JWT_SECRET'), {expires: '1h'})     # HS256; a private key text: RS256 or ES256
jwtVerify(get('token'), secret('JWT_SECRET')).valid                # {valid, reason, claims, header}
jwtVerify(get('token'), get('keys').body, {issuer: 'https://login.example.com/', audience: 'my-api'}).claims.sub
jwtDecode(token)                            # no check: never use it to decide who the caller is
toHex(s)  fromHex(s)  toBase64Url(s)  fromBase64Url(s)  urldecode(s)
```

Compare a signature or a token with `secureEqual`, not `==`. A new value in each run is
tested in an eval with `matches`: `{path: $.data.id, matches: '^[0-9a-f-]{36}$'}`.

## Web addresses

```yaml
urlParse(get('link')).host                  # never fails: {valid, reason, scheme, host, port, domain, subdomain,
                                            #   origin, path, file, extension, query, fragment, url}
isUrl('example.com')                        # false: a whole address has http:// or https://
urlBuild('https://api.example.com/search', {query: {q: 'red shoes', page: 2}})   # ...?page=2&q=red%20shoes
urlBuild('https://api.example.com/v1', {path: ['files', 'my file.pdf']})         # every part is encoded
urlJoin('https://example.com/docs/a.html', '../up')     # https://example.com/up; a list gives a list
urlClean('HTTPS://Example.com:443/a/../b?utm_source=mail&id=7#part')   # https://example.com/b?id=7
queryString({q: 'red shoes'})  parseQuery('a=1&b=two+words').b
urlencode('my file.pdf')                    # my+file.pdf: a query value; urlencode(text, 'path'): my%20file.pdf
htmlFind(html, 'a', get('fetch').url)       # a third value, the address of the page, gives whole links;
toMarkdown(html, 'main', pageAddress)       #   the same for toMarkdown
request.url  request.baseUrl                # the address that the caller used
```

Never build an address with `+` and a value of a caller: a space or `&` breaks it. Use
`urlBuild`, or `query:` of `http_request`.

## Money, units and durations

```yaml
formatMoney(1234.5, 'EUR')                  # €1,234.50; formatMoney(1234.5, 'EUR', 'de'): 1.234,50 €
formatPercent(0.256)                        # 25.6%
formatBytes(1536000)                        # 1.5 MB; parseBytes('1.5 MB'): 1500000
formatDuration(3725, 'clock')               # 1:02:05; 'long' (default), 'short', 'narrow'
formatDuration(now() - date(get('started')), 2)   # 5 days, 4 hours
timeAgo(get('created'))                     # 3 hours ago; timeAgo(date, 'es')
dateDiff(now(), get('deadline'))            # days on the calendar; a unit: 'hours', 'weeks', 'months', 'years'
convert(5, 'mi', 'km')                      # 8.04672: length, weight, temperature, volume, area, speed, time, data
plural(3, 'file')                           # 3 files; plural(2, 'cactus', 'cacti'); ordinal(3) is 3rd
plural(get('n'), {one: '# Datei', other: '# Dateien'}, 'de')
parseNumber('€ 1.234,50')                   # 1234.5, or nil; parseNumber('1.234', 'de'): 1234
formatNumber(1234567, 'compact')            # 1.2M
sqrt(16)  2 ** 10  clamp(n, 0, 100)  sin(x) cos(x) radians(d) degrees(r) pi() log(n) log10(n) exp(n)
duration('2 hours')                         # the words work too
```

A calculation has no float noise: `0.1 + 0.2` is `0.3`, and a fraction keeps 15 digits. An
expression that divides by zero stops with an error: write
`total > 0 ? part / total : 0`. `//` starts a comment: write `int(a / b)`. There are no
exchange rates.

## Contact details

Each `parse...` gives a record with `valid` and `reason` and never fails.

```yaml
parseEmail(' Ann Lee <Ann@Example.COM> ').address   # Ann@example.com; also local, domain, name
parseEmail('ann@gmial.com').suggestion              # ann@gmail.com
isEmail('ann@example')                              # false: an address and nothing more
parsePhone('(415) 555-2671', 'US').number           # +14155552671; also international, national, link, country, kind
parsePhone('06 12345678', 'Netherlands').number     # a country by code or name, for a number with no country code
isPhone('06 12345678')                              # false: no country code and no country
parseIban('nl91abna0417164300').formatted           # NL91 ABNA 0417 1643 00; isIban(text)
parseCard('4242 4242 4242 4242').masked             # **** **** **** 4242; also brand, last4; isCard(text)
```

In `validations.properties` the types `phone` (the number needs a country code) and
`iban` check a field, and `type: email` refuses `ann@example`, `ann@localhost`,
`Ann <ann@example.com>` and spaces around the address; the 400 answer says why. A check
of `validations` runs before `before:` of its step. These functions check the shape, not
that a mailbox or a number is in use.

## Places

A place is a text (`'52.52, 13.405'`, `'52°31′12″N 13°24′18″E'`, a map link), a list
`[52.52, 13.405]`, or a record with `lat` and `lon` (`latitude`, `lng`, `longitude`; also
under `location` or `coordinates`, and GeoJSON). The data is inside kdeps: no service is
called.

```yaml
parseCoordinates('N 52 31.2 E 13 24.3').text        # 52.52, 13.405; never fails
distance('52.52, 13.405', '48.8566, 2.3522')        # 877.465 km as the crow flies; a unit: 'm', 'mi', 'nmi', 'ft'
compass(bearing(get('shop'), get('customer')))      # SW
nearest(get('where'), get('shops'), 3)              # the closest records first, each with a distance
nearest(get('where'), get('shops'), {within: 30, unit: 'mi', count: 5})
bounds(place, 10)                                   # {minLat, maxLat, minLon, maxLon} for a database query
mapLink('52.52, 13.405')                            # OpenStreetMap; mapLink('Brandenburg Gate, Berlin', 'google')
country('Deutschland').code                         # DE; also code3, name, flag, currency, callingCode, timezone
country('DE', 'fr').name                            # Allemagne; countries('nl') lists all
parsePostcode('sw1a1aa', 'GB').postcode             # SW1A 1AA; isPostcode('1234', 'US') is false
checkAddress({city: 'Berlin', country: 'DE'}).reason   # an address in DE needs a street and a postal code
formatAddress({street: 'Damrak 1', city: 'Amsterdam', postcode: '1012lg', country: 'NL'})   # the lines of an envelope
addressFields('NL')                                 # what a form asks: fields, required, labels, states
```

There is no `geocode()`: for the coordinates of an address, call a service with
`http_request` (Nominatim, for one).

## QR codes and barcodes

```yaml
qr('https://example.com')                           # the text of an SVG picture
qr('https://example.com', {size: 200, level: 'H'})
qr({wifi: {ssid: 'Cafe Guests', password: 'espresso'}, size: 240})   # also url, contact, email, phone, sms, geo
barcode('590123412345', {type: 'ean13'})            # the check digit is added; default type code128
```

Answer with it as `chart()`: the whole response, with `Content-Type: image/svg+xml`. For a
file (`.png` for a chat or a PDF) and to read a code in a photo, use `qr_write` and
`qr_read` (`references/documents.md`).

## Operators

Comparison: `==` `!=` `>` `>=` `<` `<=`. There are no word forms (`gt`, `lte`).

A URL and a form hold only text, so `?age=20` gives `"20"`:

| Expression | Result |
|---|---|
| `get('age') >= 18`, `get('age') * 2`, `get('age') == 20` | reads the text as a number |
| `get('active') == true` | true for the text `true` |
| `get('a') < get('b')`, both text | alphabetical: `"10"` is less than `"9"`; use `int()` |
| `get('a') + 1` | an error; write `int(get('a')) + 1` |
| `'Total: ' + sum(get('prices'))` | joins the number to the text that you wrote; a missing value is an error |

String (infix, not functions):

```yaml
get('text') contains 'urgent'
get('url') startsWith 'https://'
get('file') endsWith '.pdf'
get('email') matches '^[^@]+@[^@]+$'
```

Array: `get('role') in ['admin', 'mod']`, `get('role') not in ['banned']`,
`get('tags') contains 'featured'`

`+` joins two lists when one side is written as a list. A missing value counts
as an empty list: `set('cart', get('cart', 'session') + [get('item')], 'session')`

Logical: `&&`/`and`, `||`/`or`, `!`/`not`

Null and conditionals:

```yaml
get('name') ?? 'Anonymous'              # when missing; an empty text stays empty
input('message')?.text ?? ''            # ?. reads a field of an object that may be missing
default(get('name'), 'Anonymous')       # when missing or an empty text; 0 and false stay
get('name') || 'Anonymous'              # also `or`: when missing, empty, 0 or false
get('score') >= 70 ? 'pass' : 'fail'    # ternary; no value, '', 0 and false give the second part
get('optional') != nil                  # nil check; null is the same
```

Precedence (highest to lowest): parentheses; unary `!` `-`; `*` `/` `%`;
`+` `-`; comparison; equality; `&&`; `||`; ternary; `??`.

## Iteration context

Inside `items:` resources:

```yaml
item             # the current entry; "{{ item }}" in a text (an object becomes JSON)
item.name        # a field of the current entry, when it is an object
item.current()   # or get('current')
item.prev()      # nil on first iteration
item.next()      # nil on last iteration
item.index()     # 0-based; also get('index')
item.count()     # total items
get('all')       # all items as an array; item.values('stepId') for the items of another step
```

Inside `loop:` resources: `loop.index()` (0-based), `loop.count()` (1-based),
`loop.results()` (prior iteration results).

Inside `onError.expr`, `onError.when` and `onError.fallback`: `error.message`,
`error.type` (`TIMEOUT`, a model code such as `MODEL_RATE_LIMITED` or
`MODEL_CONTEXT_TOO_LONG`, or from `sql`: `CONFLICT` for a value that must be unique,
`VALIDATION_ERROR` for one that the database refuses) and `error.statusCode` (`sql`: 409
or 400; an `http_request` with `failOnError: true`).

Inside component resources, caller-supplied `with:` values are injected as
`get('<componentName>.<input>')` (e.g. `get('echo.message')`). `input('message')`
and `input.message` read the same value. An input that the caller left out has its
default or no value, never the request field of that name.

## Resource-specific accessors

```yaml
http.responseBody('id')                  # body only
http.responseHeader('id', 'Content-Type')
exec.exitCode('id')    exec.stderr('id')
python.exitCode('id')  python.stderr('id')
```

## Usage contexts

```yaml
validations:
  check:                          # ALL must be true or the request is rejected
    - get('email') contains '@'
    - len(get('password')) >= 8
  skip:                           # ANY true silently skips the resource
    - get('q') == ''

before:                           # runs after the checks
  - set('isAdmin', get('role') in ['admin', 'superadmin'])
after:
  - set('displayName', get('name') ?? 'Guest')

chat:
  context:
    prompt: |                       # {{ }} interpolation in string fields
      User is {{ get('age') >= 18 ? 'adult' : 'minor' }}.
      Role: {{ get('role') ?? 'user' }}.
```

A value that a step stored with `set('land', 'DE')` reads by its name in every
expression: `land == 'DE'`, `{{ user.name }}`, `len(rows)`. A request field does not:
write `get('q')`. The names `request`, `input`, `item`, `loop`, `error` and those of the
functions keep their own meaning.

`kdeps validate` and `kdeps run` refuse an expression that cannot run: one that
does not parse, calls an unknown function (the error names the function to use), or
reads a bare name that no step stores (`q != ''` in place of `get('q') != ''`). A line of `before:` or `after:` with no effect is a
warning.

Keep expressions simple -- complex logic belongs in a `python:` resource.