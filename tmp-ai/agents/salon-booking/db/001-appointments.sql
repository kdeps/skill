CREATE TABLE appointments (
  id INTEGER PRIMARY KEY,
  day TEXT NOT NULL,
  time TEXT NOT NULL,
  name TEXT NOT NULL,
  phone TEXT NOT NULL,
  booked_at TEXT NOT NULL DEFAULT (datetime('now')),
  UNIQUE (day, time)
);
