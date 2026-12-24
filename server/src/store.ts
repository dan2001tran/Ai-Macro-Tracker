import { z } from "zod";

// Shared input schemas: the MCP tools and the REST API validate with the same shapes.
const grams = z.number().min(0).max(10000);
const macroShape = {
  kcal: z.number().min(0).max(50000).describe("Calories in ONE serving"),
  protein_g: grams.describe("Protein grams in ONE serving"),
  carbs_g: grams.describe("Carbohydrate grams in ONE serving"),
  fat_g: grams.describe("Fat grams in ONE serving"),
};
export const dateSchema = z
  .string()
  .regex(/^\d{4}-\d{2}-\d{2}$/, "YYYY-MM-DD")
  .describe("Day to log against, YYYY-MM-DD. Omit for today.");
export const idSchema = z.number().int().positive().describe("Entry id");
export const mealSchema = z
  .enum(["breakfast", "lunch", "dinner", "snack"])
  .describe(
    "Which meal this was. Set it from what the user says ('for breakfast', 'my lunch', 'a snack'); " +
      "otherwise from the time of day they ate it. Omit to use the current local time.",
  );
export type Meal = z.infer<typeof mealSchema>;

export const logFoodShape = {
  name: z.string().trim().min(1).max(120).describe("Short food name, e.g. 'Banh mi, grilled pork'"),
  serving: z.string().trim().max(120).default("").describe("What one serving is, e.g. '1 sandwich (~250g)'"),
  quantity: z.number().positive().max(100).default(1).describe("How many servings were eaten"),
  ...macroShape,
  note: z.string().trim().max(500).optional().describe("Optional context, e.g. where it came from or how it was estimated"),
  meal: mealSchema.optional(),
  date: dateSchema.optional(),
};
export const updateEntryShape = {
  id: idSchema,
  name: logFoodShape.name.optional(),
  serving: z.string().trim().max(120).optional(),
  quantity: z.number().positive().max(100).optional(),
  kcal: macroShape.kcal.optional(),
  protein_g: grams.optional(),
  carbs_g: grams.optional(),
  fat_g: grams.optional(),
  note: z.string().trim().max(500).nullable().optional(),
  meal: mealSchema.optional(),
  date: dateSchema.optional(),
};
// Daily goals. Calories are not set on their own: they are worked out from the macros, so the
// two can't disagree. kcal is still accepted (and ignored) so older app builds keep working.
export const targetsShape = {
  kcal: z.number().optional().describe("Ignored: daily calories are worked out from the macros (protein and carbs 4 kcal/g, fat 9 kcal/g)"),
  protein_g: grams.describe("Daily protein goal in grams"),
  carbs_g: grams.describe("Daily carbohydrate goal in grams"),
  fat_g: grams.describe("Daily fat goal in grams"),
};
export type TargetsInput = { kcal?: number; protein_g: number; carbs_g: number; fat_g: number };

export type Entry = {
  id: number;
  date: string;
  name: string;
  serving: string;
  quantity: number;
  kcal: number;
  protein_g: number;
  carbs_g: number;
  fat_g: number;
  note: string | null;
  meal: Meal;
  created_at: string;
};
export type Macros = { kcal: number; protein_g: number; carbs_g: number; fat_g: number };
export type SavedFood = Macros & { name: string; serving: string; times: number; last_date: string };

export class NotFound extends Error {}

export function todayIn(timeZone: string): string {
  // en-CA formats as YYYY-MM-DD.
  return new Intl.DateTimeFormat("en-CA", { timeZone, year: "numeric", month: "2-digit", day: "2-digit" }).format(new Date());
}

// Default meal from the local hour; same cut-offs as the backfill in migrations/0002_meal.sql.
export function mealAt(timeZone: string, now = new Date()): Meal {
  const hour = Number(new Intl.DateTimeFormat("en-US", { timeZone, hour: "numeric", hourCycle: "h23" }).format(now));
  return hour < 11 ? "breakfast" : hour < 16 ? "lunch" : hour < 21 ? "dinner" : "snack";
}

const round1 = (n: number) => Math.round(n * 10) / 10;

/** Calories in grams of protein, carbs and fat: 4, 4 and 9 kcal a gram. */
export const kcalFromMacros = (m: { protein_g: number; carbs_g: number; fat_g: number }) =>
  round1(m.protein_g * 4 + m.carbs_g * 4 + m.fat_g * 9);

export function totals(entries: Entry[]): Macros {
  const t = { kcal: 0, protein_g: 0, carbs_g: 0, fat_g: 0 };
  for (const e of entries) {
    t.kcal += e.kcal * e.quantity;
    t.protein_g += e.protein_g * e.quantity;
    t.carbs_g += e.carbs_g * e.quantity;
    t.fat_g += e.fat_g * e.quantity;
  }
  return { kcal: round1(t.kcal), protein_g: round1(t.protein_g), carbs_g: round1(t.carbs_g), fat_g: round1(t.fat_g) };
}

export class Store {
  constructor(private db: D1Database) {}

  async getDay(date: string) {
    const [entries, targets] = await Promise.all([
      this.db.prepare("SELECT * FROM entries WHERE date = ? ORDER BY created_at, id").bind(date).all<Entry>(),
      this.getTargets(),
    ]);
    const t = totals(entries.results);
    const remaining = targets
      ? {
          kcal: round1(targets.kcal - t.kcal),
          protein_g: round1(targets.protein_g - t.protein_g),
          carbs_g: round1(targets.carbs_g - t.carbs_g),
          fat_g: round1(targets.fat_g - t.fat_g),
        }
      : null;
    return { date, targets, totals: t, remaining, entries: entries.results };
  }

  // Days in [from, to] that have entries, newest first, with their totals. Targets are
  // current, not historical: there is one targets row.
  async getDays(from: string, to: string) {
    const [rows, targets, earliest] = await Promise.all([
      this.db
        .prepare(
          `SELECT date, SUM(kcal * quantity) AS kcal, SUM(protein_g * quantity) AS protein_g,
             SUM(carbs_g * quantity) AS carbs_g, SUM(fat_g * quantity) AS fat_g, COUNT(*) AS count
           FROM entries WHERE date BETWEEN ? AND ? GROUP BY date ORDER BY date DESC`,
        )
        .bind(from, to)
        .all<Macros & { date: string; count: number }>(),
      this.getTargets(),
      this.db.prepare("SELECT MIN(date) AS date FROM entries").first<{ date: string | null }>(),
    ]);
    const days = rows.results.map((r) => ({
      date: r.date,
      count: r.count,
      totals: { kcal: round1(r.kcal), protein_g: round1(r.protein_g), carbs_g: round1(r.carbs_g), fat_g: round1(r.fat_g) },
    }));
    // first: the earliest day anything was logged, so a client knows whether older days exist.
    return { targets, days, first: earliest?.date ?? null };
  }

  async getEntry(id: number): Promise<Entry> {
    const e = await this.db.prepare("SELECT * FROM entries WHERE id = ?").bind(id).first<Entry>();
    if (!e) throw new NotFound(`No entry with id ${id}`);
    return e;
  }

  async logFood(input: z.output<z.ZodObject<typeof logFoodShape>> & { date: string; meal: Meal }): Promise<Entry> {
    const e = await this.db
      .prepare(
        `INSERT INTO entries (date, name, serving, quantity, kcal, protein_g, carbs_g, fat_g, note, meal)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?) RETURNING *`,
      )
      .bind(input.date, input.name, input.serving, input.quantity, input.kcal, input.protein_g, input.carbs_g, input.fat_g, input.note ?? null, input.meal)
      .first<Entry>();
    return e!;
  }

  async updateEntry(input: z.output<z.ZodObject<typeof updateEntryShape>>): Promise<Entry> {
    const { id, ...patch } = input;
    const cols = Object.entries(patch).filter(([, v]) => v !== undefined);
    if (cols.length === 0) return this.getEntry(id);
    const e = await this.db
      .prepare(`UPDATE entries SET ${cols.map(([k]) => `${k} = ?`).join(", ")} WHERE id = ? RETURNING *`)
      .bind(...cols.map(([, v]) => v), id)
      .first<Entry>();
    if (!e) throw new NotFound(`No entry with id ${id}`);
    return e;
  }

  async deleteEntry(id: number): Promise<Entry> {
    const e = await this.db.prepare("DELETE FROM entries WHERE id = ? RETURNING *").bind(id).first<Entry>();
    if (!e) throw new NotFound(`No entry with id ${id}`);
    return e;
  }

  async getTargets(): Promise<Macros | null> {
    const t = await this.db.prepare("SELECT kcal, protein_g, carbs_g, fat_g FROM targets WHERE id = 1").first<Macros>();
    // A row saved before calories were derived may disagree with its macros; the macros win.
    return t ? { ...t, kcal: kcalFromMacros(t) } : null;
  }

  async setTargets(input: TargetsInput): Promise<Macros> {
    const t: Macros = { protein_g: input.protein_g, carbs_g: input.carbs_g, fat_g: input.fat_g, kcal: kcalFromMacros(input) };
    await this.db
      .prepare(
        `INSERT INTO targets (id, kcal, protein_g, carbs_g, fat_g) VALUES (1, ?, ?, ?, ?)
         ON CONFLICT (id) DO UPDATE SET kcal = excluded.kcal, protein_g = excluded.protein_g,
           carbs_g = excluded.carbs_g, fat_g = excluded.fat_g`,
      )
      .bind(t.kcal, t.protein_g, t.carbs_g, t.fat_g)
      .run();
    return t;
  }

  // Distinct foods the user has logged before, most-logged first. SQLite's bare-column
  // rule means the macro columns come from the row holding MAX(date): the latest version.
  async searchFoods(query: string, limit: number): Promise<SavedFood[]> {
    const like = `%${query.replace(/[%_\\]/g, (c) => `\\${c}`)}%`;
    const r = await this.db
      .prepare(
        `SELECT name, serving, kcal, protein_g, carbs_g, fat_g, COUNT(*) AS times, MAX(date) AS last_date
         FROM entries WHERE name LIKE ? ESCAPE '\\'
         GROUP BY lower(name), lower(serving)
         ORDER BY times DESC, last_date DESC LIMIT ?`,
      )
      .bind(like, limit)
      .all<SavedFood>();
    return r.results;
  }
}
