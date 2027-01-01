# Built-in tools of the agent loop

Read this when a `chat` step has `loop:` or `tools:`: the list of the tools a model can call, the env var each needs, and the settings that limit them. `SKILL.md` is the entry point.

Opt-in component tools inside a `chat:` resource:

```yaml
chat:
  model: {name: ministral3}     # llama3.2 and PyBot call no tools
  context:
    prompt: "Research {{ get('q') }}"
  tools:
    components: [web_scraper, web_search]
```

Built-in tools of the agent loop (always available unless an env var is listed):

| Tool | Requires env var | What it does |
|---|---|---|
| `web_search` (DuckDuckGo) | - | Web search via DuckDuckGo; `limit`, and `format: json` for a list |
| `ask_question` | - | Ask the person a question. In a served workflow the question is the answer of the request, and the next request goes on with the same `loop.session`. When nobody can reply, say so in the system prompt: `Never call the tool ask_question.` |
| `wikipedia` | - | Wikipedia article lookup |
| `web_scraper` | - | Fetch and clean readable text from a URL |
| `http_request` | - | Call any HTTP API (GET/POST/PUT/DELETE/PATCH) |
| `calculator` | - | Evaluate a math expression; runs no other code. Use it in place of `eval()` in a script |
| `bash_exec` | - | Run a shell command; `background: true` makes it a job (a server, a long build), `timeout` stops it after that many seconds |
| `bash_job_list` / `bash_job_wait` / `bash_job_stop` | - | List the jobs, wait for one (its output so far after `timeout`, default 300), stop one |
| `read_file` / `write_file` / `edit_file` / `list_files` | - | Local filesystem: read, write (it makes missing folders), targeted string edit, list |
| `search_local` | - | ripgrep search across local files (path + query, optional glob) |
| `code_find_symbol` / `code_callers` / `code_callees` / `code_tests_for` / `code_impact_and_risk` / `code_query` and other `code_` tools | - | Graph of the code in the working directory: definitions, calls, tests |
| `sql_read` | `databases:` in `workflow.yaml` or a `sql_connections` entry | Answer from any named database; runs only statements that read (`sql_ops` also writes) |
| `sql_query` / `sql_list_tables` / `sql_describe_table` | - | Query and introspect a SQLite DB (`KDEPS_SQL_DB_PATH`) |
| `load_document` | - | The text of a PDF (tables as Markdown, form values), Word, Excel, PowerPoint, OpenDocument, HTML, Markdown or CSV file, of the files in a zip or tar archive, of a saved email (`.eml`, `.msg`, `.mbox`) with its attachments, or of a whole folder, or of a web address (the page as Markdown without menu and footer, a PDF, a CSV); a document for each record of a data file (`records`) or each heading of a Markdown or HTML file (`sections`); a web page comes back as Markdown; optional chunking for RAG. No other program needed (EPUB and RTF need pandoc) |
| `site_read` / `site_pages` / `site_check` | - | The text of every page of a website / only the addresses (`titles: true` for the titles) / its broken links and pictures. In a chat, give `site_pages` with `load_document`: a whole site is too long |
| `table_query` | - | One `SELECT` over CSV, TSV, Excel, `.ods`, JSON, JSON lines, YAML, TOML or XML files, joins included. The rows do not go through the model, so a total is exact |
| `file_server_list` / `_get` / `_put` / `_move` / `_delete` | `FILE_SERVER_URL` | Files on an SFTP, FTP or WebDAV server or in an S3 bucket |
| `later_add` / `later_list` / `later_cancel` | - ; a `later:` listener | A reminder or a follow-up: the workflow runs again at that time |
| `sheet_read` / `sheet_write` | - | The rows of a CSV file, or of a sheet of an Excel or `.ods` file / make an `.xlsx` file, or change one: rows, `append`, `key`, single `cells` |
| `office_texts` | - | The texts of a Word, PowerPoint or Excel file, or a copy with other texts and the same look |
| `word_write` | - | Make a `.docx` file from Markdown, with its PNG, JPEG and GIF pictures, or fill in the `{{name}}` places of a Word template |
| `pdf_write` | - | Make a PDF from Markdown, with a logo, a header and page numbers |
| `html_write` | - | Make a web page from Markdown: one `.html` file with a title, a style and its picture files inside |
| `chart_write` | - | Draw a bar, line, area, pie or scatter chart from numbers, as a `.png` or `.svg` file. The model does not see the chart |
| `pdf_form_read` / `pdf_form_fill` | - | The fields of a PDF form / a copy of the form with values in it (`flatten` makes them a part of the page) |
| `pdf_pages` | - | A new PDF from pages of other PDF files and pictures: join, take pages, turn, split, `stamp`, `footer`, `new_password` |
| `archive_read` / `archive_write` | - | List or unpack a zip or tar archive, or save the attachments of a saved email / make a `.zip`, `.tar.gz` or `.tar` |
| `data_read` / `data_write` | - | The value at a path of a JSON, JSON lines, XML, YAML or TOML file, a list 20 items at a time, an outline of a large file / write a value as such a file |
| `image_read` / `image_write` | - | The format, size, date, camera and place of a picture / a smaller, cut, turned or converted copy (JPEG, PNG, GIF, BMP, TIFF; WebP is read only). They do not show the picture to the model |
| `telegram_file` | `TELEGRAM_BOT_TOKEN` | Save a photo, a file or a voice message that a user sent to a Telegram bot, by its `file_id` |
| `telegram_send_file` | `TELEGRAM_BOT_TOKEN` | Send a picture or another file to a Telegram chat |
| `calendar_read` / `calendar_free` | `CALENDAR_URL` (an iCal address), or `calendar:` with an `.ics` file | The events of a period, repeats included / free times for an appointment |
| `calendar_write` | - for an `.ics` file; `CALDAV_URL`, `CALDAV_USERNAME`, `CALDAV_PASSWORD` for a server | Add, change or cancel an event, refuse a busy time (`if_free`), make the invitation |
| `feed_read` | - | The items of an RSS, Atom or JSON feed (`id`, `title`, `url`, `date`, `author`, `summary`) |
| `ocr_image` / `ocr_pdf` | - | Read text from a picture or a scanned PDF with a local tesseract |
| `embedding_vectorize` / `embedding_search` | - | Index text into the local embedding DB and search it by keyword (any word of the question, rare words count most) |
| `memory_save` / `memory_search` / `memory_delete` / `memory_query` | - | Facts that last across sessions; with `loop.memory: true` they are in the prompt of each turn |
| `knowledge_recall` | - | Notes of the knowledge vault for a query. It searches the whole vault: not for a public chat |
| `task_*` / `team_*` | - | Multi-turn task and team orchestration (create, assign, complete, ...) |
| `cron_*` | - | Schedule recurring tasks (create, list, pause, resume, delete) |
| `approval_*` | - | Request/grant/list/revoke one-time permission exceptions |
| `retrieve_context` | `KDEPS_RAG_BASE_URL` | Retrieve chunks from a remote RAG endpoint (only registered when the URL is set) |
| `serpapi_search` | `SERPAPI_API_KEY` | Google Search via SerpAPI |
| `perplexity_search` | `PERPLEXITY_API_KEY` | Cited, up-to-date web answers via Perplexity |
| `exa_search` | `EXA_API_KEY` | Neural web search via Exa (`METAPHOR_API_KEY` also accepted) |
| `wolfram_alpha` | `WOLFRAM_APP_ID` | Wolfram Alpha computation and facts |
| `transcribe_audio` | `OPENAI_API_KEY` / `GROQ_API_KEY` | Sound or video to text, sentences with times, or subtitles (or `local` backend, no key) |
| `speak_text` / `speak_text_offline` | `ELEVENLABS_API_KEY` / `GROQ_API_KEY`; offline: - | Text to a sound file; the offline tool runs `espeak-ng` |
| `generate_image` | `OPENAI_API_KEY` | Make a picture from a text (or `local` backend, no key) |
| `cohere_rerank` | `COHERE_API_KEY` | Semantic reranking (Cohere) |
| `voyageai_rerank` | `VOYAGEAI_API_KEY` | Semantic reranking (VoyageAI) |
| `jina_rerank` | `JINA_API_KEY` | Semantic reranking (Jina) |
| `google_cache_create` / `google_cache_delete` / `google_cache_list` | `GOOGLE_API_KEY` | Manage Google AI server-side context caches |
| `email_read` / `email_send` | `EMAIL_ADDRESS`, `EMAIL_PASSWORD` | Read a mailbox, send an email; a person approves each `email_send` of a model |
| connectors (`github_get`, `slack_post`, ...) | the token of the service | See `references/connectors.md` |

kdeps stops a `bash_exec` command that has no `timeout` and prints nothing for 10
minutes. A loop that starts a server needs the job tools next to it:
`tools: [bash_exec, bash_job_list, bash_job_wait, bash_job_stop]`. When [rtk](https://github.com/rtk-ai/rtk) is on `PATH`, bash commands are
auto-rewritten through it to cut output tokens (e.g. `git status` runs as
`rtk git status`); set `KDEPS_RTK=off` to disable. `KDEPS_ALLOW_BASH=false`
removes all four `bash_*` tools; `KDEPS_BASH_MODE=read-only` blocks mutating
commands.

`KDEPS_PERMISSION_MODE` (`read-only`, `workspace-write`, `ask`; default full access)
limits the steps of a workflow and the tools of a model; for one step or tool, use a
policy file. See "Limits on what an agent may do" in `references/workflow-settings.md`.
To limit the hosts, set `deploy.allowedHosts`; to stop at a number of tokens, `deploy.limits.tokens`.
