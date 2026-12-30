# kdeps Expression Reference

Functions and operators usable in any field that supports `{{ }}`
interpolation and in expression lists (`before:`, `after:`,
`validations.check`, `validations.skip`, `onError.expr`, `onError.when`).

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
  after a change. `kdeps bundle` packs only the template. Keep the made files and
  `.kdeps-rendered` out of git.
- A template runs again in a container. `docker-compose.yml` and `kdeps export k8s` list its
  variables: one with no default is required, one with a default is optional.
- Never put a key in a template: use `secret('NAME')` or `env('NAME')`.

## Core functions

```yaml
get('q')                        # read data, auto-detect source (param, resource output, ...)
get('Authorization', 'header')  # type hints: param, header, session, saved, memory,
get('user_id', 'session')       #   item, file, filepath, filetype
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
                                # Another storage name stops the run. For counters and many records: a database.

output('llmResource')           # output of a completed resource, by actionId;
                                # prefer over get() when auto-detection is ambiguous
input()                         # the whole body, or the whole event of a listener
input('q')                      # strictly request inputs: param, header, body;
                                # input.q is the same, input.user.name goes deeper;
                                # inside component resources, reads interface inputs

file('*.jpg')                   # uploaded/local file content by glob
file('*.pdf', 'first')          # selectors: first, last, count, all, mime:<type>
componentDir()                  # full path of the component's folder; an error outside a component

info('ID')                      # request metadata: ID, IP, timestamp (RFC3339),
info('timestamp')               #   path, method, sessionId, client, filecount, files,
                                #   filetypes
get('_output')                  # result of the inline step just before, in the same resource

session()                       # the entire session data object
renewSession()                  # a new session ID, same values: call it at login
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
settings of `chart()` are those of `chart_write` in `references/resources.md`.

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

Format parts: `YYYY MM DD HH mm ss`, `MMMM`/`MMM` and `dddd`/`ddd` (names), `hh A`, `Z`;
other words go in `[brackets]`. The time zone is `deploy.runtime.timezone`, else that of
the computer. `now()` also has the methods of a Go time: `now().Year()`, `now().Unix()`.

## Reports: CSV and tables

```yaml
fromCSV(input('fileContent'))                # a list of objects; the first row has the names
                                             # (kdeps run --file orders.xlsx: the first sheet is CSV)
toCSV(rows, ['city', 'total'])               # no columns: every field, in alphabetical order
toCSV(rows, {bom: true, delimiter: ';'})     # for Excel
toTable(rows, ['city', 'total'])             # Markdown; a third argument 'html' for an email
sortBy(rows, .total, 'desc')  groupBy(rows, .city)  toPairs(object)
sortText(rows, {by: 'name', language: 'sv'}) # the order of a dictionary
```

```yaml
after:                                       # one row per city; `- |` because of the `: ` in it
  - |
    set('cities', map(toPairs(groupBy(get('orders').data, .city)),
      {city: #[0], orders: len(#[1]), total: sum(#[1], .total)}))
```

## Arrays and strings

```yaml
filter(get('users'), .status == 'active')   # . = current element
map(get('users'), .name)
map(get('users'), {name: .name, row: #index + 1})   # another shape
find(get('users'), .id == 7)  count(...)  any(...)  all(...)  uniq(list)
sum(get('prices'))  min(...)  max(...)
len(get('items'))                           # array or string length (characters)
get('items')[0:5]  get('items')[-10:]       # slices; negative counts from the end
first(get('items'))  last(get('items'))

lower(s)  upper(s)  trim(s)
split(get('csv'), ',')  join(get('items'), ', ')
replace(get('text'), 'old', 'new')
truncate(get('text'), 200)                  # first 200 characters, then ... when cut
mask(get('text'))                           # ann@example.com -> [EMAIL]; mask(s, 'email', 'phone') for some kinds
get('text') | truncate(200)                 # the same: | passes the left value first
```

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
default(get('name'), 'Anonymous')       # when missing or an empty text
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

`kdeps validate` and `kdeps run` refuse an expression that cannot run: one that
does not parse, calls an unknown function, or reads a bare name (`q != ''` in
place of `get('q') != ''`). A line of `before:` or `after:` with no effect is a
warning.

Keep expressions simple -- complex logic belongs in a `python:` resource.