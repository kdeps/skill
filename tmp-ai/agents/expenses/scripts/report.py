"""Add up a bank CSV by category, biggest first. Prints JSON."""
import csv, json, os, re, sys
from decimal import Decimal

NEEDED = ["date", "description", "category", "amount"]


def fail(message):
    print(json.dumps({"ok": False, "message": message}))
    sys.exit(0)


def parse_amount(text):
    """1,234.56  1.234,56  -12.00  (12.00)  $12  12,50 ; None when not a number."""
    s = re.sub(r"[\s\u00a0\u202f']", "", text or "")
    s = s.replace("\u2212", "-")
    negative = s.startswith("(") and s.endswith(")")
    if negative:
        s = s[1:-1]
    s = re.sub(r"[$€£¥₹]|^[A-Za-z]{3}|[A-Za-z]{3}$", "", s)
    if s.startswith("-") or s.endswith("-"):
        negative = True
    s = s.strip("+-")
    if not re.fullmatch(r"\d[\d.,]*|[.,]\d+", s):
        return None
    last = max(s.rfind("."), s.rfind(","))
    if last >= 0:
        mark, decimals = s[last], len(s) - last - 1
        # A mark is a thousands mark when it repeats, or has 3 digits after it.
        if s.count(mark) > 1 or (decimals == 3 and s[:last] not in ("", "0")):
            s = s.replace(".", "").replace(",", "")
        else:
            s = s[:last].replace(".", "").replace(",", "") + "." + s[last + 1:]
    value = Decimal(s)
    return -value if negative else value


def main():
    with open(os.environ["CSV_PATH"], "rb") as handle:
        raw = handle.read()
    if raw.startswith((b"PK", b"%PDF", b"\xd0\xcf")):
        fail("This is not a CSV file. In your bank, choose the CSV export.")
    for encoding in ("utf-8-sig", "utf-16" if raw[:2] in (b"\xff\xfe", b"\xfe\xff") else "cp1252", "latin-1"):
        try:
            text = raw.decode(encoding)
            break
        except UnicodeError:
            pass
    lines = text.splitlines()
    first = next((line for line in lines if line.strip()), "")
    delimiter = max(",;\t", key=first.count)
    try:
        rows = list(csv.reader(text.splitlines(keepends=True), delimiter=delimiter))
    except csv.Error as error:
        fail(f"The file could not be read as CSV: {error}")
    rows = [(n, r) for n, r in enumerate(rows, 1) if any(c.strip() for c in r)]
    if not rows:
        fail("The file is empty.")
    header = [c.strip().lower() for c in rows[0][1]]
    missing = [name for name in NEEDED if name not in header]
    if missing:
        fail("The first line must name the columns date, description, category and amount. "
             f"Missing: {', '.join(missing)}.")
    category_at, amount_at = header.index("category"), header.index("amount")

    items, skipped = [], []
    for number, row in rows[1:]:
        extra = any(c.strip() for c in row[len(header):])
        if extra or len(row) <= max(category_at, amount_at):
            skipped.append(f"Row {number}: wrong number of columns")
            continue
        amount = parse_amount(row[amount_at])
        if amount is None:
            skipped.append(f"Row {number}: '{row[amount_at][:40]}' is not an amount")
            continue
        items.append((row[category_at].strip() or "Uncategorized", amount))
    if not items:
        fail("No expense could be read from the file. " + "; ".join(skipped[:5]))

    # Many banks write spending as a negative number. The sign that most rows have
    # is spending; a row with the other sign (a refund) is taken off.
    negative = sum(a < 0 for _, a in items)
    sign = -1 if negative > sum(a > 0 for _, a in items) else 1
    refunds = sum(a * sign < 0 for _, a in items)

    totals, names, counts = {}, {}, {}
    for category, amount in items:
        key = category.casefold()
        names.setdefault(key, category)
        totals[key] = totals.get(key, Decimal(0)) + amount * sign
        counts[key] = counts.get(key, 0) + 1
    total = sum(totals.values())

    notes = [f"{len(items)} rows counted. Total spent: {total:,.2f}."]
    if refunds:
        notes.append(f"{refunds} row(s) with the opposite sign (refunds or money in) were subtracted.")
    if skipped:
        shown = "; ".join(skipped[:10]) + ("; ..." if len(skipped) > 10 else "")
        notes.append(f"WARNING: {len(skipped)} row(s) were NOT counted. {shown}")

    table = ["| Category | Spent | Rows |", "|---|---:|---:|"]
    categories = []
    for key in sorted(totals, key=lambda k: (-totals[k], k)):
        name = re.sub(r"([\\`*_\[\]|~])", r"\\\1", " ".join(names[key].split()))
        table.append(f"| {name} | {totals[key]:,.2f} | {counts[key]} |")
        categories.append({"category": names[key], "spent": float(round(totals[key], 2)), "rows": counts[key]})

    print(json.dumps({
        "ok": True,
        "message": "\n\n".join(["\n".join(table)] + notes),
        "categories": categories,
        "total": float(round(total, 2)),
        "skipped": len(skipped),
    }))


main()
