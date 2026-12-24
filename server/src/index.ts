import { z } from "zod";
import { handleMcp } from "./mcp.js";
import { Store, NotFound, dateSchema, logFoodShape, updateEntryShape, targetsShape, todayIn, mealAt } from "./store.js";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

const LogFood = z.object(logFoodShape);
const UpdateEntry = z.object(updateEntryShape).omit({ id: true });
const Targets = z.object(targetsShape);

export default {
  async fetch(request, env): Promise<Response> {
    const url = new URL(request.url);
    const store = new Store(env.DB);

    if (url.pathname === "/") return new Response("macro-tracker ok", { status: 200 });

    // Claude's custom connector sends the token as a fixed Authorization request header.
    if (url.pathname === "/mcp") {
      if (!(await hasBearerToken(request, env.AUTH_TOKEN))) {
        const denied = json({ error: "unauthorized" }, 401);
        denied.headers.set("www-authenticate", "Bearer");
        return denied;
      }
      return handleMcp(request, store, env.TIMEZONE);
    }

    // Legacy: token in the path, for connectors added before /mcp took a header. Will be removed; delete this block.
    const mcp = url.pathname.match(/^\/mcp\/([^/]+)$/);
    if (mcp) {
      if (!env.AUTH_TOKEN || mcp[1] !== env.AUTH_TOKEN) return json({ error: "unauthorized" }, 401);
      return handleMcp(request, store, env.TIMEZONE);
    }

    if (url.pathname.startsWith("/api/")) {
      if (!env.AUTH_TOKEN || request.headers.get("authorization") !== `Bearer ${env.AUTH_TOKEN}`) {
        return json({ error: "unauthorized" }, 401);
      }
      try {
        return await api(request, url, store, env.TIMEZONE);
      } catch (e) {
        if (e instanceof z.ZodError) return json({ error: "invalid", issues: e.issues }, 400);
        if (e instanceof NotFound) return json({ error: e.message }, 404);
        if (e instanceof SyntaxError) return json({ error: "body is not JSON" }, 400);
        throw e;
      }
    }

    return json({ error: "not found" }, 404);
  },
} satisfies ExportedHandler<Env>;

// Hashing first gives timingSafeEqual the equal lengths it needs, without revealing the token's length.
async function hasBearerToken(request: Request, token: string | undefined): Promise<boolean> {
  const header = request.headers.get("authorization");
  if (!token || !header) return false;
  const sha256 = (s: string) => crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return crypto.subtle.timingSafeEqual(await sha256(header), await sha256(`Bearer ${token}`));
}

async function api(request: Request, url: URL, store: Store, timeZone: string): Promise<Response> {
  const { method } = request;
  const path = url.pathname.slice("/api".length);

  if (path === "/day" && method === "GET") {
    const date = dateSchema.optional().parse(url.searchParams.get("date") ?? undefined) ?? todayIn(timeZone);
    return json(await store.getDay(date));
  }
  if (path === "/days" && method === "GET") {
    const from = dateSchema.parse(url.searchParams.get("from"));
    const to = dateSchema.optional().parse(url.searchParams.get("to") ?? undefined) ?? todayIn(timeZone);
    return json(await store.getDays(from, to));
  }
  if (path === "/entries" && method === "POST") {
    const input = LogFood.parse(await request.json());
    return json(await store.logFood({ ...input, date: input.date ?? todayIn(timeZone), meal: input.meal ?? mealAt(timeZone) }), 201);
  }
  const entry = path.match(/^\/entries\/(\d+)$/);
  if (entry) {
    const id = Number(entry[1]);
    if (method === "PATCH") return json(await store.updateEntry({ id, ...UpdateEntry.parse(await request.json()) }));
    if (method === "DELETE") return json(await store.deleteEntry(id));
  }
  if (path === "/targets") {
    if (method === "GET") return json(await store.getTargets());
    if (method === "PUT") return json(await store.setTargets(Targets.parse(await request.json())));
  }
  if (path === "/foods" && method === "GET") {
    const q = z.string().max(120).parse(url.searchParams.get("q") ?? "");
    const limit = z.coerce.number().int().min(1).max(100).parse(url.searchParams.get("limit") ?? "20");
    return json(await store.searchFoods(q, limit));
  }
  return json({ error: "not found" }, 404);
}
