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
get('Authorization', 'header')  # type hints: param, header, session, memory,
get('user_id', 'session')       #   item, env, file, filepath, filetype
get('API_KEY', 'env')
get('limit', '10')              # second positional arg can also be a default value

set('count', 1)                 # store in memory: this request only
set('user', data, 'session')    # store in session (persists across requests of
                                # the same caller; see session: in workflow-settings.md)

output('llmResource')           # output of a completed resource, by actionId;
                                # prefer over get() when auto-detection is ambiguous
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
memory_save('color', 'red')     # a fact that lasts across runs, shared by all callers
memory_search('color')[0].value # best match first; map(memory_list(), .key) lists the keys
memory_delete('color')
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
int("123")  float("3.14")  string(42) # casting
now()                                 # time.Time value for comparisons
```

## Arrays and strings

```yaml
filter(get('users'), .status == 'active')   # . = current element
map(get('users'), .name)
sum(get('prices'))  min(...)  max(...)
len(get('items'))                           # array or string length
get('items')[0:5]  get('items')[-10:]       # slices; negative counts from the end
first(get('items'))  last(get('items'))

lower(s)  upper(s)  trim(s)
split(get('csv'), ',')  join(get('items'), ', ')
replace(get('text'), 'old', 'new')
truncate(get('text'), 200)                  # first 200 characters, then ... when cut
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
get('score') >= 70 ? 'pass' : 'fail'    # ternary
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
item.values()    # all items as an array
```

Inside `loop:` resources: `loop.index()` (0-based), `loop.count()` (1-based),
`loop.results()` (prior iteration results).

Inside `onError.expr`, `onError.when` and `onError.fallback`: `error.message`,
`error.type` (`TIMEOUT`, or a model code such as `MODEL_RATE_LIMITED`) and
`error.statusCode` (an `http_request` with `failOnError: true`).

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