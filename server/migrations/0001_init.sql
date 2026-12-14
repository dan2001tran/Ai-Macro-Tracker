CREATE TABLE entries (
  id         INTEGER PRIMARY KEY AUTOINCREMENT,
  date       TEXT NOT NULL,              -- YYYY-MM-DD in the user's timezone
  name       TEXT NOT NULL,
  serving    TEXT NOT NULL DEFAULT '',   -- what one serving is, e.g. "1 sandwich (~250g)"
  quantity   REAL NOT NULL DEFAULT 1,    -- servings eaten
  kcal       REAL NOT NULL,              -- per serving
  protein_g  REAL NOT NULL,
  carbs_g    REAL NOT NULL,
  fat_g      REAL NOT NULL,
  note       TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
);
CREATE INDEX entries_date ON entries (date);

CREATE TABLE targets (
  id        INTEGER PRIMARY KEY CHECK (id = 1),
  kcal      REAL NOT NULL,
  protein_g REAL NOT NULL,
  carbs_g   REAL NOT NULL,
  fat_g     REAL NOT NULL
);
