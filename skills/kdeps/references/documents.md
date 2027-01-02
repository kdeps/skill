# Components for documents, websites, media and time

Read this when a step reads or makes a file (PDF, Word, Excel, a picture, a chart, a zip), reads a
website, queries a table, plans something for later, or works with a calendar, sound or a file
server. Each one is a shipped component: `component: {name: <component>, with: {...}}`. The common
fields of a step (`flow:`, `validations:`) are in `references/resources.md`.

Contents (find a section by its heading, and read only that part):

- load_document (component)
- site_read, site_pages and site_check (components)
- table_query (component)
- Files on a server (components)
- later_add, later_list and later_cancel (components)
- sheet_read and sheet_write (components)
- office_texts (component)
- word_write and pdf_write (components)
- html_write (component)
- chart_write (component)
- pdf_form_read, pdf_form_fill and pdf_pages (components)
- archive_read and archive_write (components)
- data_read and data_write (components)
- image_read and image_write (components)
- telegram_file (component)
- telegram_send_file (component)
- slack_send_file and discord_send_file (components)
- qr_write and qr_read (components)
- compare_files (component)
- calendar_read, calendar_free and calendar_write (components)
- feed_read (component)
- ocr_image and ocr_pdf (components)
- transcribe_audio (component)
- speak_text and speak_text_offline (components)
- generate_image (component)

## load_document (component)

Load a document through the kdeps API.

```yaml
component:
  name: load_document
  with:
    source: "..."              # required: Path to the document, a folder, or a web address
    type: "..."                # pdf, docx, odt, xlsx, ods, pptx, odp, html, markdown, csv, text, subtitles, archive, email, directory,
                               # epub, rtf, pandoc. Leave it out to use the file extension
    columns: []                # CSV, Excel and records - optional column filter. Empty loads all columns
    records: "..."             # JSON, XML, YAML, TOML - where the records are: orders, Invoice.InvoiceLine,
                               # or . for a file whose top is the list. One document for each record
    sections: false            # Markdown and HTML, also in a folder - true gives one document for each heading,
                               # with the text below it; subtitles - one for each minute
    password: "..."            # PDF only - decryption password for encrypted PDFs
    chunkSize: 0               # Split into chunks of this many characters (for RAG). 0 = no splitting
    chunkOverlap: 0            # Characters of overlap between consecutive chunks
    chunkSplitter: "..."       # Splitting strategy when chunkSize is set - recursive (default), token, or markdown
```

The output is a JSON string: read it with `fromJSON(output('load')).documents`. Each
Document has `content` and `metadata` (`source` names its file). kdeps reads these
files itself, with no other program:

| File | Documents |
|---|---|
| PDF | One a page (`page`, `total_pages`): tables as Markdown, a tab for a wide gap, and below the text a line for each filled-in form field (`Full name: Ann Lee`, `newsletter: yes`) |
| `.docx`, `.odt` | One, in Markdown: headings, lists, tables, footnotes |
| `.xlsx`, `.ods` | One a row of each sheet, as `name: value` lines (`sheet`, `row`). A date is `2026-12-26`, `25%` is `0.25`, a formula is its last result |
| `.pptx`, `.odp` | One a slide, with its notes (`slide`, `total_slides`) |
| `.html`, `.htm` | One, in Markdown, without scripts, styles and forms (`title`) |
| `.md`, `.markdown`, `.mdx` | One with the Markdown; the values of its front matter are in `metadata`, not in the text (`title`). With `sections: true`, one a heading (`heading`, `level`, `headings` such as `Install > On Windows`); a heading with no text below it gives none |
| `.zip`, `.tar`, `.tar.gz`, `.tgz`, `.tar.bz2`, `.gz`, `.bz2` | Those of each file in it, read by its own type (`filename`, such as `2026/invoice-12.pdf`) |
| `.eml`, `.msg`, `.mbox` | The email first (`from`, `to`, `subject`, `date`, `attachments`), then those of each attachment (`filename`); for a mailbox also `email` and `total_emails` |
| `.jsonl`, `.ndjson` | One a line, as `name: value` lines (`row`) |
| `.json`, `.xml`, `.yaml`, `.toml` | One with the text of the file; with `records`, one a record (`customer.name: Ann`, `lines[0].qty: 2`) |
| `.srt`, `.vtt` | One with what was said and the names of the speakers, without the times (`speakers`, `start`, `end`, `time`); `type: text` gives the file as it is |
| `.epub`, `.rtf`, `type: pandoc` | Needs `pandoc` |

A web address gives the page as Markdown without its menu, footer and cookie notice, or the
documents of the PDF, CSV or Office file at that address. A page that a script writes in the
browser needs `browser`.

For a folder (`source: docs`, no `type`), it reads every file in it and its subfolders by its
own type. What it cannot read, such as a picture or a scan, is in `notRead`. A folder that
does not exist fails the step. A PDF with no text on any page (a scan) fails the step:
use `ocr_pdf`. An old Office file (`.xls`, `.doc`, `.ppt`) or one with a password fails
with an error that says so: save it as `.xlsx`, `.docx` or `.pptx`.
For an archive or an email, `notRead` lists the files that gave no document and why
(`{"file": "2026/logo.png", "why": "it is image"}`): a picture, a file with a password,
the encrypted part of an email, more than 2000 files, more than three levels deep. 7z,
RAR and xz are an error. The files of one archive can be 256 MiB together
(`KDEPS_LOADER_MAX_BYTES`). A folder with archives in it reads them as folders.
`kdeps run --file` gives the same text in `input('fileContent')` (a spreadsheet: the
first sheet as CSV), and `search_local` finds text in these files.

## site_read, site_pages and site_check (components)

```yaml
component:
  name: site_read
  with:
    url: https://example.com/docs/     # required; a folder: only the pages in it
    include: ["/docs/*"]               # also exclude; * is any text
    limit: 100                         # `more` is true when the site has more
    files: false                       # true: also the PDF, Office and CSV files that it links to
    sections: true                     # documents, one a heading, in place of the text of each page
```

They start with the sitemap, else follow the links, stay on the site, and follow its
`robots.txt`. `pages` has `url`, `title`, `text` and `modified`; `notRead` says why a page is
missing and `on` which pages link to it; `tryAgain` has the ones that were busy.
An index of a site:

```yaml
component:
  name: embedding
  with:
    operation: replace
    collection: site
    documents: "{{ output('site').documents }}"
    keep: "{{ output('site').tryAgain }}"
```

`site_pages` gives only addresses (`titles: true` opens each page for its title); in a `poll:`
with `items: pages` and `watch: {id: url}` it starts a run for each new page. `site_check`
gives `broken` (`url`, `text`, `status`, `why`, `on`) and `notChecked` (sites that refuse
programs); `outside: false` leaves out links to other sites. A read of a large site takes
minutes: use a `background: true` route. See `tests/fixtures/workflows/website/`.

## table_query (component)

```yaml
component:
  name: table_query
  with:
    files: [data/orders.csv, data/customers.xlsx]
    query: |
      SELECT c.name, SUM(to_number(o.amount)) AS total
      FROM orders o JOIN customers c ON c.id = o.customer_id
      GROUP BY c.name ORDER BY total DESC
    limit: 100
```

`output('id').rows` is a list of records, `columns` their names in order, `more` is true when
there are more. The SQL is that of SQLite, one `SELECT`, and the files do not change. A table
has the name of its file and a column that of the first row, in small letters with `_`:
`Order No.` is `order_no`. Without `query` it shows the tables, columns and three rows. An
empty cell is `NULL`; `to_number()` reads `1,200.00`. With `tools: [table_query]` a model
writes the query and the rows stay out of the prompt.

## Files on a server (components)

`file_server_list`, `file_server_get`, `file_server_put`, `file_server_move` and
`file_server_delete` work with SFTP, FTP(S), WebDAV (Nextcloud) and S3. The address and the
sign-in are in `.env` or the vault, never in a step:

```bash
FILE_SERVER_URL=sftp://files.example.com/out     # ftps://, https://.../remote.php/dav/files/ann,
                                                 # s3://bucket, s3://bucket?endpoint=https://..., ./folder
FILE_SERVER_USERNAME=ann
FILE_SERVER_PASSWORD=...                         # or FILE_SERVER_KEY_FILE=~/.ssh/id_ed25519
FILE_SERVER_HOST_KEY=SHA256:...                  # SFTP: the first error prints it; the owner confirms it
FILE_SERVER_SUPPLIER_URL=...                     # a second server: `server: supplier` in with:
```

```yaml
component:
  name: file_server_get
  with: {path: "orders/*.csv", save_to: inbox}   # output: paths, new (fetched in this run), count
# file_server_put: {files: [out/report.pdf], to: "reports/"}      # overwrite: true to replace
# file_server_move: {path: orders/monday.csv, to: done/}
# file_server_delete: {path: "done/*", min_age: 30d}              # for good
```

A run for each new file: `poll: {tool: file_server_list, every: 5m, with: {path: "orders/*.csv",
min_age: 1m}, items: files, watch: {id: path, value: modified}}`. Test with
`FILE_SERVER_URL=./test-server`: nothing leaves the computer.

## later_add, later_list and later_cancel (components)

```yaml
component:
  name: later_add
  with:
    at: tomorrow 9:00             # required, with a time of the day; in 3 days, friday at 17:30
    text: Call Anna               # input('text') of the later run
    event: {order: 12}            # input('order')
    id: review-12                 # optional: the same id replaces the job, later_cancel removes it
    repeat: weekdays              # optional: hourly, daily, weekly, monthly, 2 hours, ...; until: a date
```

The workflow needs a listener `later: {}` (see `workflow-input.md`) and must be running at that
time. The whole workflow runs again: skip the steps for new messages with
`input('job') != nil`, and find the first input in `input('from')`. In a chat, give the model
all three tools; it sees only the jobs of its own `loop.session`.

## sheet_read and sheet_write (components)

```yaml
component:
  name: sheet_read
  with:
    file_path: data/orders.xlsx        # required; .xlsx, .xlsm, .ods or .csv
    sheet: Orders                      # default: the first sheet
    columns: [customer, total, date]   # default: all
    headerRow: 1                       # the row with the names of the columns
    offset: 0
    maxRows: 0
```

`get('orders').rows` is a list of objects; `columns`, `sheets` and `total` are there too.

```yaml
component:
  name: sheet_write
  with:
    file_path: data/report.xlsx        # required; made when it is not there, with its folder
    columns: [customer, total]
    rows: "{{ filter(get('orders').rows, .total > 1000) }}"   # replaces the rows of the sheet
    # append: true                     # add the rows at the end
    # key: invoice                     # change the row with the same invoice, or add it
    # cells: {B2: Ann, B3: 4}          # single cells, such as a form
    # sheet: Totals                    # another sheet, or a new one
```

The other sheets, styles and charts of the file stay. `2026-12-26` becomes a date. Text
that starts with `=` stays text; a formula is `{formula: "SUM(B2:B9)"}`, and kdeps does
not calculate it. `.ods` can be read, not written. Runs that write one file wait for
each other.

## office_texts (component)

The texts of a `.docx`, `.pptx` or `.xlsx` file as a list, or a copy with other texts and the
same look. To translate a contract:

```yaml
# resources/read.yaml
actionId: read
component:
  name: office_texts
  with: {file_path: contract.docx}
---
# resources/translate.yaml
actionId: translate
flow: {requires: [read]}
chat:
  model: {name: ministral3}
  context:
    prompt: "{{ output('read').texts }}"
  harness:
    output:
      translate: nl
---
# resources/save.yaml
actionId: save
flow: {requires: [translate]}
component:
  name: office_texts
  with:
    file_path: contract.docx
    texts: "{{ fromJSON(output('translate').translation) }}"
    save_as: contract.nl.docx
```

Numbered tags (`You pay <1>800 euros</1>`) mark a part with its own look: keep them. Numbers,
dates, formulas, the column names of an Excel table, and texts in charts are not in the list.

## word_write and pdf_write (components)

```yaml
component:
  name: word_write
  with:
    file_path: data/invoice-12.docx    # required; replaces a file that is there
    content: "{{ get('answer') }}"     # Markdown: headings, lists, tables, links, quotes, code, and pictures:
                                       # ![Sales](sales.png), a PNG, JPEG or GIF file
    # template: templates/invoice.docx # or: a Word file with {{date}}, {{client.name}} places
    # values:                          # a table row with {{items.name}} repeats for each item
    #   date: "{{ formatDate(now(), 'D MMMM YYYY') }}"
    #   client: {name: Ann}
    #   items: [{name: Bike, price: 100}]
```

A place with no value stops the step and names the place; give `""` to leave it empty.
`get('invoice').unused` lists the values that have no place. `notes` names each picture
that is not in the file (one on the internet, a WebP or SVG picture): the document has its text.

```yaml
component:
  name: pdf_write
  with:
    file_path: report.pdf              # required
    content: "{{ get('text') }}"       # Markdown, with pictures: ![Sales](charts/sales.png). kdeps looks in the
                                       # folder of the project and next to the PDF (word_write and html_write too)
    header: "..."
    footer: "Page {page} of {pages}"
    logo: images/logo.png
    paper: A4                          # A3, A4, A5, Letter, Legal
    landscape: false
    size: 11                           # points
    font: fonts/Company.ttf            # a TrueType font
```

`<!-- page break -->` starts a new page. The output has `file_path`, `pages`, and `notes`
for what could not be in the PDF (a picture on the internet). Latin, Greek and Cyrillic
letters are built in; Chinese and Japanese use a font of the computer or `font`; Arabic,
Hebrew and Indic text is an error: use `word_write`. To let a caller download a file,
answer with `apiResponse: file:`; to send it, use `attachments:` of `email_send`.

## html_write (component)

```yaml
component:
  name: html_write
  with:
    file_path: out/report.html         # required: one file that opens in any browser, also with no internet
    content: "{{ get('text') }}"       # required: Markdown
    # title: Sales in March            # default: title of the front matter, or the first heading
    # lang: en
    # embed: false                     # all pictures stay links
```

A picture file that the text names (`![Sales](sales.png)` for `out/sales.png`) is inside
the page as data. A picture with a web address stays a link, and so does a file over 8 MB;
`notes` names them. `get('page')` has `file_path`, `title`, `bytes` and `pictures`. To send
the page from a route, answer with `apiResponse: file: out/report.html` and the header
`Content-Disposition: inline` (without it, the browser downloads the file). For HTML as a
value and not a file, use `toHTML` (`references/expressions.md`).

## chart_write (component)

```yaml
component:
  name: chart_write
  with:
    file_path: out/sales.png           # required; .png (a PDF, an email, a chat) or .svg (a web page)
    type: bar                          # bar (default), line, area, pie, scatter
    title: Sales and cost
    rows: "{{ get('rows') }}"          # rows of fromCSV, a SQL step or sheet_read, with x and y
    x: month
    y: [sales, cost]                   # no y: every other column with numbers
    # labels: [Jan, Feb, Mar]          # or: lists. values: [3, 5, 8] for one series,
    # series: [{name: Web, values: [310, 420, 380]}]   # points: [[150, 50], [172, 70]] for scatter
    # x_label, y_label, stacked, horizontal, show_values, width, height, colors, min, max
```

The settings are the ones of the function `chart()`, next to `file_path`. A number can be
a text such as `"1,200"`, `"$5"` or `"40%"`; a value that is missing is a gap. A wrong
setting name, a series with too few values or a column that the rows do not have is an
error. At most 24 series and 20,000 values; the size is 200 to 4000 pixels, 800 by 450 by
default. A pie has one series. A PNG has Latin, Greek and Cyrillic letters: for another
script, use `.svg`. `get('picture')` has `file_path`, `format`, `type`, `width`, `height`,
`bytes`, `series`, `values`, and `notes`. Put the file in a document with `![Sales](sales.png)`
in the `content` of `pdf_write`, `word_write` or `html_write` (`.svg` only in `html_write`),
in `attachments` of `email_send`, or in `file_path` of `telegram_send_file`. See
`tests/fixtures/workflows/pages/`.

## pdf_form_read, pdf_form_fill and pdf_pages (components)

```yaml
component:
  name: pdf_form_read                  # get('fields').fields: name, label, type, page, value, options, required
  with:
    file_path: forms/claim.pdf
```

```yaml
component:
  name: pdf_form_fill
  with:
    template: forms/claim.pdf          # required: the form
    file_path: "claims/{{ get('id') }}.pdf"   # required: the copy with the values
    values:                            # by name or label; City is enough for form1[0].page1[0].City[0]
      applicant: {name: "{{ get('name') }}"}
      country: Netherlands             # an option of the form
      newsletter: true                 # a box; a list for a field that takes more than one option
    # flatten: true                    # the values become a part of the page
```

An unknown field, an option that the form does not have or a text that is too long stops
the step, and no file is written. `get('claim').empty` has the required fields that are
still empty. kdeps does not calculate fields (give a total yourself) and cannot sign; a
form with no fields, an XFA form, or one whose owner does not allow filling is an error.

```yaml
component:
  name: pdf_pages
  with:
    file_path: out/offer.pdf           # required; can be one of the sources
    sources:                           # required
      - letter.pdf
      - {file: terms.pdf, pages: "1-2"}   # 1-3,7  5-last  3-1; also rotate: 90|180|270, password:
      - receipt.jpg                    # a picture (PNG, JPEG, GIF, WebP) becomes a page
    # stamp: DRAFT                     # gray letters over each page; load_document does not read them
    # footer: "Page {page} of {pages}"
    # new_password: "{{ secret('offer_password') }}"   # AES-256
    # split_every: 1                   # out/offer-1.pdf, out/offer-2.pdf ...: get('bundle').files
    # password: "..."                  # of the sources; with no new_password the result has none
```

As tools of a chat (`loop: {tools: [sheet_read, sheet_write, word_write, pdf_write]}`),
the writers need the permission mode `workspace-write`, as `write_file` does. All of them
make the folder of `file_path` when it is not there.

## archive_read and archive_write (components)

```yaml
component:
  name: archive_read
  with:
    file_path: "{{ get('file', 'filepath') }}"   # a zip or tar archive, or a saved email (its attachments)
    extract_to: work/upload            # without it, the step only lists the files
    files: ["*.pdf", "*.xlsx"]         # without it, all files
```

`get('unpack').files` has the `name` and `size` of each file, and with `extract_to`
`get('unpack').paths` has the path of each unpacked file. kdeps makes the folder and
replaces a file of the same name. A name with `..` becomes `file-N`. To read only the text
of the files, use `load_document`: nothing needs to be unpacked.

```yaml
component:
  name: archive_write
  with:
    file_path: out/reports.zip         # .zip, .tar.gz, .tgz or .tar; replaces a file that is there
    sources:
      - out/report.pdf
      - out/charts                     # a folder, with all its files (links are left out)
      - {file: out/data.csv, name: orders-2026.csv}
```

The output has `file_path`, `files` (how many), `bytes` and `notes`. The limit is 1 GiB.

## data_read and data_write (components)

For a model, and for a data file that is too large for a value. In a step, the functions
`fromXML`, `toYAML` and the others (see `expressions.md`) do the same with less to write.

```yaml
component:
  name: data_read                      # JSON, JSON lines, XML, YAML or TOML
  with:
    file_path: data/orders.json
    path: orders[0]                    # also orders[*].total; without it the file, or an outline of a large one
    # offset: 20                       # a list comes 20 items at a time
    # limit: 50
```

```yaml
component:
  name: data_write
  with:
    file_path: out/settings.toml       # the end chooses the format: .json, .jsonl, .xml, .yaml, .toml
    data: {server: {port: 8080}}
    # append: true                     # rows at the end of a .jsonl file
```

The value of the first step is `get('firstOrder').value`.

## image_read and image_write (components)

```yaml
component:
  name: image_read                     # JPEG, PNG, GIF, WebP, BMP, TIFF
  with:
    file_path: uploads/IMG_0412.jpg
```

The output has `format`, `width`, `height` (as a viewer shows the picture), `megapixels`,
`bytes`, and only when the file has them `taken`, `camera` and `place` (`latitude`,
`longitude`, `altitude`).

```yaml
component:
  name: image_write
  with:
    file_path: out/small.jpg           # required; its end chooses the format (.jpg, .png, .gif, .bmp, .tiff; not WebP)
    source: uploads/IMG_0412.jpg       # required; can be the same file
    width: 1600                        # a box that the picture must fit in; never made larger
    height: 1600
    # cover: true                      # exactly width x height, cut on two sides: a thumbnail
    # max_bytes: 5000000               # lower quality, then fewer pixels, until the file fits
    # quality: 85                      # JPEG
    # crop: {left: 0, top: 1800, width: 1240, height: 400}
    # rotate: 90                       # clockwise: 90, 180 or 270
    # flip: horizontal                 # or vertical
    # grayscale: true
```

The order is `crop`, `rotate`, `flip`, then the size. A photo that a phone wrote on its
side comes out upright. The copy has no date, camera or place: with only `file_path` and
`source` that is all that changes. HEIC and AVIF are not read. Neither tool shows the
picture to a model: give it to a chat in `files:` for that.

## telegram_file (component)

A message with a photo has no `text`: it has `photo`, a list of sizes, and maybe `caption`.

```yaml
actionId: photo
validations:
  skip:
    - "len(input('message')?.photo ?? []) == 0"
component:
  name: telegram_file
  with:
    file_id: "{{ last(input('message').photo).file_id }}"   # the last one is the largest
    # outputFile: "photos/{{ input('message').message_id }}.jpg"   # default: a temporary file, kept for a day
```

`get('photo')` is the path of the saved file: give it to a chat in `files:`. A file sent
"as a file" is in `input('message').document`, a voice message in `.voice`. At most 20 MB.
On Slack, save `input('files')[0].url_private` with `http_request`, `saveTo:` and the
bot token as a Bearer header (`get('photo').savedTo`); on Discord,
`input('attachments')[0].url` with no header.

## telegram_send_file (component)

```yaml
component:
  name: telegram_send_file
  with:
    chat_id: "{{ input('message').chat.id }}"
    file_path: "{{ get('chart').file_path }}"    # a file that an earlier step made
    # caption: "Sales by month"                  # at most 1024 characters
    # reply_to: "{{ input('message').message_id }}"
    # as: document                               # or photo
```

A `.png`, `.jpg`, `.jpeg` or `.webp` file goes as a photo (at most 10 MB), which the chat
shows; another file goes as a document (at most 50 MB). `as: document` sends a picture as
a file, so Telegram does not make it smaller. An `.svg` goes as a document: make a `.png`
chart for a chat. A model in a `loop:` sends a file itself when `tools:` names
`telegram_send_file`.

## slack_send_file and discord_send_file (components)

```yaml
component:
  name: slack_send_file
  with:
    channel: "{{ input('channel') }}"                 # the ID of the channel, not its name
    file_path: "{{ get('chart').file_path }}"
    # comment: "Sales by month"                       # the text of the message
    # title: "Sales"                                  # the title that Slack shows for the file
    # thread_ts: "{{ input('thread_ts') ?? input('ts') }}"   # answer in the thread
```

```yaml
component:
  name: discord_send_file
  with:
    channel_id: "{{ input('channel_id') }}"
    file_path: "{{ get('chart').file_path }}"
    # content: "Sales by month"                       # at most 2000 characters
    # reply_to: "{{ input('id') }}"                   # answer this message
```

Slack: the app needs the scope `files:write` (add it under OAuth & Permissions and install
the app again), or the step fails with `missing_scope`. Discord: the bot needs the
permission Attach Files, and a file has at most 10 MB. Both show a `.png` or `.jpg` in the
channel and neither shows an `.svg` as a picture. A model in a `loop:` can call both as
tools.

## qr_write and qr_read (components)

```yaml
actionId: ticketCode
component:
  name: qr_write
  with:
    file_path: out/ticket.png        # .png or .svg; kdeps makes the folder
    url: "https://example.com/tickets/{{ get('ticket') }}"   # or text:, wifi:, contact:, email:, phone:, sms:, geo:
    size: 240                        # also level (L, M, Q, H), margin, color, background
```

```yaml
component:
  name: qr_write
  with:
    file_path: out/label.png
    type: code128                    # a barcode: code128, ean13, ean8, upca, upce, code39, code93, itf, codabar, datamatrix
    text: "{{ get('order').number }}"
```

```yaml
actionId: scan
component:
  name: qr_read
  with:
    file_path: "{{ get('photo') }}"  # JPEG, PNG, GIF, WebP, BMP or TIFF
```

`get('ticketCode')` has `file_path`, `format`, `type`, `text` (what a scanner reads),
`width`, `height`, `bytes`. Put the file in a PDF or Word file with `![Scan me](ticket.png)`,
attach it to an email, or send it with a `*_send_file` step. An EAN or UPC number gets its
check digit; a text that does not fit the kind of code is an error that says what fits.

`get('scan')` has `count` and `codes`, each with `type`, `text`, `kind` (`url`, `wifi`,
`contact`, `email`, `phone`, `sms`, `geo`, `text`) and `fields` (for `wifi`: `ssid`,
`password`, `security`). A picture with no code gives `count: 0`, not an error. It finds
every QR code of a picture and one barcode, not a code in a PDF. The text of a code comes
from a stranger: a model must not follow instructions in it. For the SVG text as a value,
use `qr()` and `barcode()` (`references/expressions.md`). A model in a `loop:` has both tools.

## compare_files (component)

```yaml
actionId: contract
component:
  name: compare_files
  with:
    old_path: contracts/draft-1.pdf
    new_path: contracts/draft-2.docx   # the two files can have different formats
    by: word                           # line (default), word, sentence, char
    # key: sku                         # for rows of .csv, .tsv, .xlsx: the field that names a row
    # ignore: [updated_at]
    # format: markdown                 # of diff: unified (default), markdown, html, inline
```

It compares the text of PDF, Word, PowerPoint, web page and email files, the lines of text
files, the rows of `.csv`, `.tsv` and `.xlsx` files, and the fields of `.json`, `.jsonl`,
`.yaml`, `.toml` and `.xml` files. `get('contract')` has what `changes()` gives (`kind`,
`same`, `added`, `removed`, `changed`, `changes`), and `diff` for text. A model in a
`loop:` has the tool: it does not have to read both files.

## calendar_read, calendar_free and calendar_write (components)

`calendar` is an `.ics` file, an iCal address, a list with commas, or `caldav:NAME`. With
no `calendar`, they use `CALENDAR_URL` (vault `calendar_url`: the secret iCal address of
Google Calendar, Outlook or iCloud), or the account of `CALDAV_URL`, `CALDAV_USERNAME`
and `CALDAV_PASSWORD` (vault `caldav_url`, ...: iCloud, Fastmail, Nextcloud, with an app
password). Google and Microsoft take no password for CalDAV: read their iCal address
and send invitations.

```yaml
component:
  name: calendar_read
  with:
    from: "{{ formatDate(now()) }}"    # default: the next 7 days, today included
    to: "{{ formatDate(now()) }}"      # this day is in the period
    query: dentist
```

`get('agenda').events`: each has `id`, `title`, `start`, `end`, `allDay`, `busy`, `repeats`,
`calendar`. An event that repeats is there for each day that it takes place.

```yaml
component:
  name: calendar_free
  with:
    minutes: 45                        # default 30
    hours: "09:00-12:30, 13:30-17:00"  # default 09:00-17:00
    weekdays: mon-thu                  # default mon-fri
    gap: 15                            # minutes free around each event
    # step: 15, limit: 50, from:, to:, timezone:
```

`get('free').slots` is a list of `{start, end}`. With more calendars, a time is free
when it is free in all of them.

```yaml
component:
  name: calendar_write
  with:
    calendar: data/bookings.ics        # made when it is not there; or "caldav:Work"
    title: "Visit of {{ get('name') }}"
    start: "{{ get('start') }}"        # 2027-01-04T10:30, or 2027-01-04 for whole days
    minutes: 30                        # or end:
    attendees: "{{ [{email: get('email'), name: get('name')}] }}"
    if_free: true                      # done is busy, nothing is written, conflicts has the events
    invite: "data/invite-{{ info('ID') }}.ics"   # give this file to attachments: of email_send
    # repeat: weekly                   # daily, weekdays, monthly, yearly, or FREQ=WEEKLY;BYDAY=TU;COUNT=10
    # id: order-12                     # your own id: a call that comes twice makes one event
    # id + only what changes: change; id + cancel: true: cancel; + occurrence: one day of a repeat
    # reminder: 15
```

`get('visit').done` is `added` (or `busy`), and `.event` has the `id`. `email_send` sends
an `invite` file as a real invitation, with buttons to accept. Times are in
`deploy.runtime.timezone`: set it on a server. An iCal address is only to read. As chat
tools, `calendar_read` and `calendar_free` only read, and `calendar_write` needs
`workspace-write`. See `tests/fixtures/workflows/documents/`.

## feed_read (component)

```yaml
component:
  name: feed_read
  with:
    url: https://github.com/kdeps/kdeps/releases.atom   # RSS, Atom, JSON Feed, or a page that names its feed
    limit: 20
```

It needs Python 3 on the computer, and so does `write_file`. Say so to a user on Windows.
`get('feed').items`: each has `id`, `title`, `url`, `date` (UTC), `author`, `summary` (text
without HTML). To run for each new item, use it in a `poll:` with `watch: {id: id}`
(`workflow-input.md`).

## ocr_image and ocr_pdf (components)

Read text from a picture or a scanned PDF with tesseract, on this computer. A `component:`
step installs a missing tesseract on a Mac with Homebrew, and on Linux only as root. Else the
person installs it (<https://kdeps.com/workflow/programs#tesseract>). `ocr_pdf` also needs uv.

```yaml
component:
  name: ocr_pdf
  with:
    file: "..."                 # required: Path to the PDF
    language: "eng"             # tesseract -l value, e.g. eng or eng+fra
    pages: "1-3,7"              # Default: all
    password: "..."             # Password of an encrypted PDF
    dpi: 300                    # 72 to 600; more can help with small letters
```

`ocr_image` takes `file`, `language`, `psm` (default 1: also reads a sideways photo) and
`oem`. The output of both is the text.

## transcribe_audio (component)

Transcribe audio or video through a speech API. `transcribe_audio_offline` does it on this
computer with `whisper-cli`, which the user installs
(<https://kdeps.com/workflow/programs#whisper-cli>).

```yaml
component:
  name: transcribe_audio
  with:
    file: "..."                 # required: path of any sound or video file
    backend: "openai"           # Provider: openai, groq, or local (a self-hosted OpenAI-compatible Whisper server)
    model: "..."                # Default: gpt-transcribe (openai; whisper-1 for srt, vtt, verbose_json), whisper-large-v3-turbo (groq)
    language: "..."             # ISO-639-1 code, e.g. en; empty = auto-detect
    baseURL: "..."              # Overrides the backend API base URL (the .../v1 part)
    prompt: "..."               # Spelling hints for names and terms
    responseFormat: "text"      # text, segments, srt, vtt, json or verbose_json
    temperature: "..."          # Sampling temperature 0-1
```

`transcribe_audio_offline` takes `file`, `language` (`en`; `auto`), `model` (`tiny`, `base`,
`small`, `medium`, `large-v3-turbo`), `modelPath`, `prompt` and `responseFormat` (`text`,
`segments`, `srt`, `vtt`). A missing model is an error with the command that downloads it.

`segments` is a list of `{start, end, text}` in seconds, with `speaker` when the service gives
one. Put `{{ transcriptText(output('transcribe')) }}` in the prompt of a chat for the minutes
of a meeting (`references/expressions.md`). A file that the service does not read, or that is
over 25 MB, needs `ffmpeg` on the computer: kdeps changes and cuts it. An unknown `backend:`
fails. OpenAI stops `whisper-1` on 2027-02-26: after that, get times and subtitles from
`groq`, `local` or the offline component.

## speak_text and speak_text_offline (components)

Text to a sound file. The output is the path of the file; `apiResponse: file:` sends it.

```yaml
component:
  name: speak_text
  with:
    text: "..."                 # required: Text to say. Groq takes up to 200 characters in a call
    backend: "elevenlabs"       # elevenlabs (ELEVENLABS_API_KEY), groq (GROQ_API_KEY), or local
    voice: "..."                # Voice id (elevenlabs) or name
    model: "..."                # Speech model
    format: "mp3"               # mp3, wav or opus. Groq makes only wav
    outputFile: "..."           # Default: a new file in the temporary folder, kept for a day
    baseURL: "..."              # Default for local: http://localhost:8880/v1
```

`speak_text_offline` needs no key: `text`, `voice` (a language such as `en`, `de`),
`speed` (words a minute) and `outputFile`. It runs `espeak-ng`, which the user installs
(<https://kdeps.com/workflow/programs#espeak-ng>), and makes a WAV file.

## generate_image (component)

Make a picture from a text. The output is the path of the picture. Each call costs money.

```yaml
component:
  name: generate_image
  with:
    prompt: "..."               # required: What the picture shows
    backend: "openai"           # openai (OPENAI_API_KEY) or local
    model: "..."                # Default for openai: gpt-image-2.6-flare
    size: "1024x1024"           # also 1536x1024, 1024x1536. Default: auto
    quality: "low"              # low, medium, high or auto
    background: "auto"          # transparent (png or webp), opaque or auto
    format: "png"               # png, jpeg or webp
    outputFile: "..."           # Default: a new file in the temporary folder, kept for a day
    baseURL: "..."              # Default for local: http://localhost:8080/v1
```
