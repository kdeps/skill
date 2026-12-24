import csv, json, sys
rows = {r["item"]: r["price"] for r in csv.DictReader(open(sys.argv[1]))}
print(json.dumps({"price": rows.get(sys.argv[2])}))
