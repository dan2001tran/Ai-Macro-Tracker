-- Which meal an entry belongs to. SQLite needs a DEFAULT to add a NOT NULL column;
-- the server always sends a value, so 'snack' only ever lands on pre-existing rows before the UPDATE below.
ALTER TABLE entries ADD COLUMN meal TEXT NOT NULL DEFAULT 'snack'
  CHECK (meal IN ('breakfast', 'lunch', 'dinner', 'snack'));

-- Backfill from when each row was logged, with the same cut-offs as mealAt() in src/store.ts.
-- created_at is UTC; TIMEZONE is America/Los_Angeles and the server went live in December 2026
-- (PST, outside DST), so a fixed -8 hours. A migration can't read the worker's var.
UPDATE entries SET meal = CASE
  WHEN time(created_at, '-8 hours') < '11:00' THEN 'breakfast'
  WHEN time(created_at, '-8 hours') < '16:00' THEN 'lunch'
  WHEN time(created_at, '-8 hours') < '21:00' THEN 'dinner'
  ELSE 'snack'
END;
