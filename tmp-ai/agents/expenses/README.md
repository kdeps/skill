# expenses

Upload the CSV file from your bank and see what you spent in each category, biggest first.
No AI model is used: a Python script (`scripts/report.py`) adds up the amounts.

The first line of the file names the columns `date,description,category,amount`.

## Start

Needs kdeps and uv. In this folder:

    kdeps run --dev

Open the link that it prints. Ctrl+C stops it.

## Check

    kdeps validate .
    kdeps test

## How amounts are read

- The sign that most rows have counts as spending. A row with the other sign (a refund) is subtracted.
- `1,234.56` and `1.234,56` are both read.
- A row that cannot be read is not counted, and the page names it.
