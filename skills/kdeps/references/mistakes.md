# Common mistakes

Read this when `kdeps validate` passes but the project does something else than you wrote, or before a review of a finished project. `SKILL.md` has the ten most frequent ones.

## Common mistakes to avoid

- Putting two primary actions in one resource (the validator rejects it;
  only `apiResponse:` may accompany a primary action).
- Putting multiple resources in one file with `---` separators (only the
  first document is loaded).
- Putting component `name`/`version`/`targetActionId` at the top level of
  `component.yaml` (they belong under `metadata:`).
- Using `{{ inputs.x }}` inside component resources (use `get('<component>.<input>')`
  or `input('x')`).
- Writing a text template with no quotes: `description: {{ env.ABOUT }}` breaks on a `:` in
  the value. Write `"{{ env.ABOUT }}"`; only numbers go without quotes.
- Reading a file of a component in a command with a relative path: it starts in the folder
  where kdeps runs. Use `componentDir()`.
- Using Jinja2 `{% for %}` over runtime values like `output('id').results` (use
  expression helpers or the `python` component instead).
- Using `input('filePath')` for file input source (use `get('filePath')` /
  `get('fileContent')` — see `references/workflow-input.md`).
- Writing `items: ["{{ get('rows') }}"]` with `onError.action: continue` and
  reading the result as the fallback alone: the step returns the full list, with
  the fallback in the place of each failed item.
- Reading the startup text of a one-time run from stdout: it is on stderr.
- Writing keys of an old kdeps (`settings:`, `requires:` outside `flow:`, `chat.prompt`): run
  `kdeps validate --fix`.
- Putting credentials, DSNs, or API keys in `workflow.yaml` (they belong in
  `~/.kdeps/config.yaml`).
- Pasting `{{ get(...) }}` into a `python` `script:` or an `exec` `command:`
  (a quote breaks it and a caller can inject code; pass it in `env:` and read
  the environment variable).
- Calculating the argument of a tool with Python `eval()`, also with empty `__builtins__`: the
  text of a model then runs as code. Use the `calculator` component.
- A `public: true` route with no `cors.allowOrigins`, or with `"*"`, when the agent runs on
  the computer of a person: each website they open can use it.
- An alert or a webhook with `onError` and no `failOnError: true`: a 404 or 500 counts as sent.
- Writing the fields of an answer straight below `harness.output.schema`: nothing is checked. Put
  them below `type: object` and `properties:` (`references/resources.md`).
- Reading `output('totals').revenue` of a middle step with `apiResponse:`: its values are in
  `.data`. The value is empty, with no error.
- Setting a value in `before:` of a step that an eval mocks or fails: `before:` does not run there,
  so the value is empty in `assert.steps.ID.with` and later. Set it in a step of its own.
- Calling `date(get('day'))` in `check:` on a value of the caller: `2027-02-30` gives a 500. Use a
  rule with `type: date` first.
- Trusting `fromCSV` to find broken rows: a missing cell is `null`, and a cell too many is dropped,
  so `1,250.50` without quotes is `1`. Check the rows of other people with a `python` step.
- A chat with `loop:` and no `onError`: when the model says nothing, the step fails. Use a chat
  without `loop:` when it needs no tools and no memory.
- A chat bot that answers everybody: limit it to your chats in `skip:` of each step:
  `"string(input('message')?.chat?.id) not in map(split(env('ALLOWED_CHATS'), ','), trim(#))"`.
- `date('in 2d')` is midnight of that day. For 48 hours from now, write `date('in 2880m')`.
- Forgetting `targetActionId`, or pointing it at a step that is not the
  `apiResponse` resource in a workflow with an API.
- Giving a component a `deploy:` or `settings:` block (not allowed).
- Listing transitive dependencies in `requires:` (direct only).
- Forgetting `KDEPS_API_AUTH_TOKEN` when `apiServer` is configured -- kdeps
  refuses to start without it, except with `--dev` or `--share`, which make and save one.
- Naming a value of `let` like a function: `{{ let first = ...; first }}` fails at each request with
  `cannot redeclare builtin first`, and `kdeps validate` of 3.50.0 does not see it. The same for `all`,
  `one`, `map`, `filter`, `count`, `sum`, `min`, `max`, `last`, `now`, `date`. Write `let firstRow = ...`.
  Try a long expression with `kdeps eval`.
- Writing `gt`, `notIn`, `is string` or the bare name of a request field (`q != ''`) in an
  expression: the workflow does not start. Write `>`, `not in`, `type(x) == 'string'` and
  `get('q')`. Only a value that a step stored with `set('name', ...)` reads by its name.
- Expecting `??` to replace an empty text: it replaces only a missing value. Use
  `default(get('q'), 'x')` for both.
- Reading in `check:` a value that `before:` of the same step sets: checks run
  first. Test the request value, or set it in an earlier step.
- Putting instructions in a `role: assistant` message of `scenario:`: the model reads it
  as its own earlier answer. Use `role: system`.
- Sending a scanned PDF, a sound file, or a HEIC or AVIF photo in `context.files`: the step
  fails. A chat takes images (JPEG, PNG, GIF, WebP, BMP, TIFF), text files, PDF and Office
  files with text, zip and tar archives, and saved emails. Read a scan with `ocr_pdf`.
- Shrinking or turning a photo for a chat with Python: a chat turns a sideways photo
  upright and makes a picture over 3.7 MB or 8000 pixels smaller itself. Use `image_write`
  to pay for fewer pixels, or to take the date and place of a photo away.
- Writing Python to change Markdown into HTML, to read a table of an answer, or to draw a
  chart: use `toHTML`, `toMarkdown`, `fromMarkdown` and `chart()` (`references/expressions.md`).
- Sending the Markdown of a model as the text of an email, or putting it in a page as it
  is: an email program shows the stars. Send `html: "{{ toHTML(get('llm').message.content) }}"`.
- Putting the HTML of `toHTML` in a page when the text came from a model that read a web
  page or a file: it has no scripts, but a browser loads its pictures. The page of a new
  project shows the Markdown of an answer safely by itself.
- Calculating with a cell of `fromMarkdown(...).tables`: every value is a text (`float(.Sales)`).
- Reading a page with `web_scraper` for an index or a summary: `load_document` with the
  address gives its text under its headings, with no menu. For more pages: `site_read`.
- Filling a search index again with `index` or `upsert`: the old text of a changed page stays.
  Use `operation: replace` with `documents:`, and `keep:` for the pages that did not answer.
- Expecting the text of `htmlText` or of a loaded `.html` file to be as in v3.44.0:
  `htmlText` has a line for each heading, paragraph and row now, `load_document` gives
  Markdown for an `.html` file, and the front matter of a `.md` file is in `metadata`.
- Showing a chart in a page with `<img src="/api/v1/chart">` on a route with a token: a
  browser sends none for a picture. Make that route `public: true`, only for a chart that
  everyone may see.
- A PNG chart with Chinese, Japanese or Arabic text: the letters are missing. Use `.svg`.
- Sending a file to a chat with `telegram_post`, `slack_post` or `discord_post`: they send
  text. Use `telegram_send_file`, `slack_send_file` (scope `files:write`) or `discord_send_file`.
- Writing Python for a QR code, a diff, a pattern, a hash, a token, a web address, a price, a
  phone number, a distance, a statistic, working days, opening hours, or to join, total or
  pivot two tables: `references/expressions.md` has a function for each.
- Letting a model count days or add up rows: use `addWorkingDays` and `workingDays`, or give
  it the tool `table_query`.
- Holding a request open for a run of minutes: the browser or a proxy closes it. Put
  `background: true` on the route (`references/workflow-settings.md`).
- Building a reminder with a saved list and a schedule each minute: use `later_add`.
- `get('limit') || 10` when 0 or false is a good answer: `||` and `or` give the other side for
  0, false and an empty text. `??` and `default()` keep 0 and false.
- Trying `email_send` on real people: `EMAIL_SAVE_TO=out/emails kdeps run` writes `.eml` files
  and sends nothing.
- Writing a workflow as for v3.45.0 where newer releases differ: `where(rows, 'city', 'Oslo')` gives
  only the rows of Oslo (it gave all rows), `type: email` refuses `ann@example` and
  `Ann <ann@example.com>`, `3 / 0` stops the step with an error, `0.1 + 0.2` is `0.3`, and
  `max('3', '20')` is 20.
- A loop of `http_request` steps for the pages of an API list: write `pages: true`, and test
  `get('id').complete` before you use the list as the whole list.
- A line of `before:` with `{key: value}` and no quotes around the line (`- set('t', jwt({sub:
  'x'}, k))`): YAML reads the `: `. Put the whole line in quotes, or under `- |`.
- A pattern with `\d` in YAML double quotes: write it in single quotes (`'\d+'`), in a `|`
  block, or as `\\d` inside double quotes.
- Giving a `python` step the rows of a `sql` step in `args:` or `env:`: over about 128 KB the
  step stops with `argument list too long`. Use `stdin:` and read `sys.stdin`.
- Giving `subagents.tools: all` to a chat that reads text you do not control: each subagent
  can then change files and run commands. A copy of the repository is not a sandbox.
- Reading a JSON lines file with `fromJSON`: it gives nothing. Use `fromJSONL`.
- Calculating with a value of `fromXML`: every value is a text. Write `float(.Amount)`.
- Expecting a list from `fromXML` for an element that is there once: name it in
  `{lists: ['InvoiceLine']}`.
- Trusting the text of a saved email or of a file in a zip: it comes from other people.
  Say in the prompt that it is data, and limit the tools of the agent.
- Searching the text of a PDF with a pattern from before v3.43.2: a table is Markdown now,
  and a wide gap in a line is a tab.
- Writing a route as `/users/{id}`: write `/users/:id` and read it with `get('id')`.
- Logging a person in with `set('user', ..., 'session')` alone: call `renewSession()` first,
  or a session ID that somebody planted before the login stays valid.
- Building the path of `apiResponse: file:` from request data with no folder before it: write
  `file: "out/{{ get('name') }}"`, and only files of `out/` can leave.
- Building a URL with request data (`url: "...?q={{ get('q') }}"`): put the values
  in `query:`, which encodes them.
- Leaving a `kdeps validate` warning such as `resource.restrictToRoutes moved
  to resource.validations.routes`: kdeps ignores the old key, so move it (`--fix` does).
- Setting `llm.base_url` and calling another `backend:` in a chat: that chat goes to the
  provider's own address. Give the model an entry with a `base_url` in `llm.models`.
- Using dot-notation prose instead of actual YAML when explaining config to
  the user.
- Putting `kdeps.pkg.yaml` in a parent workflow when publishing a standalone
  component (belongs next to `component.yaml`).
- Using `type: agent` in `kdeps.pkg.yaml` (use `type: workflow`).
- Version mismatch between `kdeps.pkg.yaml` and `metadata.version`.
- Splicing a chat transcript string into `prompt:` instead of using
  `messages:` (loses role structure; invites prompt injection via fake
  `Assistant:` lines).
- Counting or remembering across requests with `set('n', ...)`: it lasts for one
  request. Write and read it with `'session'`.
- Remembering with `'session'` in a schedule, a poll or a folder listener: each of their
  runs is a new visitor. Write and read it with `'saved'` (`get('last', 'saved', 0)`).
- Misspelling a storage name (`set('a', 1, 'sesion')`): the run stops; `kdeps validate` finds it.
- Building a "did it change?" check by hand around a `poll:`: use `poll.watch`.
- Using `pdf_form_fill` on a form for a pen (no fields) or an XFA form: it gives an error.
  Make a new PDF with `pdf_write`. kdeps does not calculate or sign a form.
- Expecting a time after a YAML date without quotes: `from: 2027-01-04` is the text
  `2027-01-04` now, not `2027-01-04T00:00:00Z`.
- Giving a chat with visitors `calendar_read`: it shows the titles and descriptions of the
  events. Give it only `calendar_free`.
- Sending an invitation with `email_send` for a calendar on iCloud: such a server sends
  the invitations to `attendees` itself.
- Expecting `sheet_write` to calculate a formula: Excel does when it opens the file. A
  formula is `{formula: "SUM(B2:B9)"}`; text that starts with `=` stays text.
- Using `pdf_write` for Arabic, Hebrew or Indic text: it gives an error. Use `word_write`.
- Reading a tool's arguments in a step after the chat: they last for one tool
  call. Read the tool's result, `get('toolActionId')`.
- Leaving a served method or route out of the target step's `validations`: the
  caller gets a 405 or 404 (`kdeps validate` warns). Put the filter on a branch:
  the target step requires every branch and takes the one that ran, for example
  `output('added') ?? output('listed')` (a branch that did not run gives `null`).
- Reading a component input with `get('x')`: it finds nothing. Use `input('x')`.
- Turning on `loop.memory` in a public chat: all callers share one memory. Use
  `loop.session` there.
- Leaving a payment step without its own `onError: {action: fail}` on a computer whose
  `config.yaml` sets `resource_defaults.onError: {action: retry}`: it can run twice.
- Reading a request param with `get()` when an earlier `set()` or a session
  key has the same name — memory/session win over the body. Use a distinct
  key or `input('name')` for strictly-request data.
- On kdeps 3.47.0 and older, reading a step that can be skipped (`skip:`, or
  `methods:`/`routes:` that leave out some requests) with `get('step')`: when the step did
  not run, `get` gives the request field named `step`, so a caller sets the result. The
  same holds there for `get('step', {})`, for the name alone (`step?.field`) and for
  `get('find')` in `after:` of the step `find` itself. Write `output('step')` (`null` when
  the step did not run; `output('step')?.field ?? default` for a field): it is safe on
  every release. From 3.48.0 on, `get()` does not read the request for the name of a step,
  and `kdeps validate` no longer warns about it.
- Reading a value that only a skippable step stores (`set('code', 404)` in a step with
  `skip:` or of another route) with `get('code')`: when no step stored it, `?code=...`
  from the request is read. Write `get('code', 'memory')`.
- Writing `output('llm')` with no `{{ }}` in a response: the caller gets that text itself.
  Write `"{{ output('llm') }}"`; `kdeps validate` warns. Only a bare `get(...)` is read as an
  expression there, so `answer: get('llm').message.content` works for a step that always runs.
- Reading a request field that `rules:` checked with a plain `get('priority')` in `skip:` or a
  later step: the rules check the query and the body, but `get()` also gives a header named
  `priority`, which no rule saw. Write `get('priority', 'param')` (query and body only).
- A line of `before:` or `skip:` with `? ... : ...` and no quotes around the line: YAML reads
  the `: `. Put the whole line in double quotes.
- Reading `maxRetries: 3` as 3 retries: it is 3 attempts in total, so 2 retries. "Try again 3
  times" is `maxRetries: 4`. The `retry.maxAttempts` of `http_request` counts the same way.
- Using `error.message` of a failed `agent:` step as the text for the caller: it starts with
  `agent NAME: [CODE]`. Read `error.details.response.message` (the `response:` of the agent).
- Reading a file that is not in the project with `file('faq.txt')`: the step stops with
  `file not found` when it runs, while an eval that mocks the step still passes. A path
  starts at the folder of `workflow.yaml` (in an agency, at the folder of that agent).
  Create the file in the same change as the step. kdeps 3.48.0 and newer warn in
  `kdeps validate` (`file('faq.txt') reads a file that is not in the project`); there is
  no warning for a pattern (`file('*.pdf')`), a path from an expression, or a path that
  another step names.
- Publishing a package whose only model is `pybot`: who installs it gets the fixed
  answers of PyBot until they run `kdeps model NAME`. Run `kdeps model NAME` before
  `kdeps publish`, or say in the README that the package ships with PyBot. kdeps 3.48.0 and
  newer warn in `kdeps verify`; the warning does not stop a publish.
- Upgrading kdeps without `kdeps upgrade` after it: a component stops with
  `Additional property outputFields is not allowed`. Run `kdeps upgrade`, which gets the new parts.
- Reading `output('fetch').title` of an `http_request`: the body of the answer is under `data`
  (`output('fetch').data.title`). `kdeps validate` names the fields.
- Asking a model in a prompt to count, add up, keep to a length, or quote: it gets that wrong
  with no warning. Use `query`, `themes`, `write`, `extract` or `cite` (`references/answer-forms.md`).
- Counting on the order of two GET requests: steps that only read overlap. Name the
  first in `flow.requires` of the second when the order matters.
- Using `flow.parallel` for a list that adds up a total with `set()`: an item does not
  see what another item saved.
- Setting `model.cache` when the answer differs for each caller but the prompt does not:
  all callers share the answers.
- Turning off a certificate check (`insecureSkipVerify`, `curl -k`) because a company proxy
  opens HTTPS connections: set `network.ca_file`.
- Reading `docker/image has no ...Dockerfile.tmpl` as a fault of the project: it is kdeps
  v3.43.0 or v3.43.1. Upgrade (`kdeps upgrade --self`), or run `kdeps install docker/image` first.
- Taking `allowedHosts` for a sandbox: `python`, `exec` and `bash_exec` make their own
  connections. Use a firewall for them.
- Expecting `guardrails.mask` to find names: it knows forms (email, phone, IBAN). Give names in `words:`.
- Setting `deploy.limits.cost` with no `llm.prices` for a cloud model: each call fails.
- Setting `format: row` and then reading `.data[0]`: the output is the row itself.
- Changing a setup file of `databases:` that ran before: it has no effect. Add a file.
- Reading an upload with `file('*.pdf')`: it reads files of the project only and gives an empty
  list. Use `request.file('FIELD')` for the text and `get('FIELD', 'filepath')` for the path.
- Mounting a volume on `/app/.kdeps` of an Ubuntu image: since 3.50.0 the home folder of every
  image is `/home/kdeps`, so the volume is `/home/kdeps/.kdeps`.
- Targeting an old kdeps for browser-facing features: public web routes,
  honored `webServer.portNum`, CORS preflights, `messages:`, proxy `headers:`,
  and 400 validation responses all require a kdeps build from 2026-06-12 or
  later. Before that, a reverse proxy that injects the bearer token is the
  only way to put a browser UI in front of a kdeps API.
