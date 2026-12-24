// Starts `wrangler dev` against a local D1, then exercises the REST API and the MCP endpoint.
import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { spawn, execSync } from "node:child_process";
import { mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const PORT = 8787 + Math.floor(Math.random() * 1000);
const BASE = `http://127.0.0.1:${PORT}`;
const TOKEN = "testtoken";
const persist = mkdtempSync(join(tmpdir(), "macro-d1-"));
const env = { ...process.env, WRANGLER_SEND_METRICS: "false", CI: "true" };
let wrangler;

before(async () => {
  execSync(`npx wrangler d1 migrations apply macro-tracker --local --persist-to ${persist}`, { env, stdio: "pipe" });
  wrangler = spawn(
    "npx",
    ["wrangler", "dev", "--port", String(PORT), "--persist-to", persist, "--var", `AUTH_TOKEN:${TOKEN}`, "--show-interactive-dev-session=false"],
    { env, stdio: "ignore", detached: true },
  );
  const deadline = Date.now() + 60_000;
  while (Date.now() < deadline) {
    try {
      if ((await fetch(BASE + "/")).ok) return;
    } catch {}
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error("wrangler dev did not start");
});
// Kill the whole process group: wrangler spawns workerd children that would otherwise outlive it.
after(() => {
  if (wrangler?.pid) process.kill(-wrangler.pid, "SIGTERM");
});

const api = async (method, path, body) => {
  const r = await fetch(BASE + "/api" + path, {
    method,
    headers: { authorization: `Bearer ${TOKEN}`, "content-type": "application/json" },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  return { status: r.status, body: await r.json() };
};

test("rejects a bad token", async () => {
  const r = await fetch(BASE + "/api/day", { headers: { authorization: "Bearer nope" } });
  assert.equal(r.status, 401);
  assert.equal((await fetch(BASE + "/mcp/nope", { method: "POST" })).status, 401);
});

test("REST: targets, log, totals, update, search, delete", async () => {
  // Calories come from the macros (180*4 + 220*4 + 70*9 = 2230); a kcal sent along is ignored.
  const targets = await api("PUT", "/targets", { kcal: 2200, protein_g: 180, carbs_g: 220, fat_g: 70 });
  assert.equal(targets.status, 200);
  assert.equal(targets.body.kcal, 2230);
  assert.equal((await api("GET", "/targets")).body.kcal, 2230);

  const banhMi = { date: "2026-01-05", name: "Banh mi, grilled pork", serving: "1 sandwich (~250g)", kcal: 560, protein_g: 24, carbs_g: 62, fat_g: 22 };
  const created = await api("POST", "/entries", banhMi);
  assert.equal(created.status, 201);
  assert.equal(created.body.quantity, 1);

  const thighs = await api("POST", "/entries", { date: "2026-01-05", name: "Grilled chicken thighs", serving: "100g cooked", quantity: 1.5, kcal: 209, protein_g: 26, carbs_g: 0, fat_g: 11 });
  assert.equal(thighs.status, 201);

  let day = await api("GET", "/day?date=2026-01-05");
  assert.equal(day.body.entries.length, 2);
  assert.deepEqual(day.body.totals, { kcal: 873.5, protein_g: 63, carbs_g: 62, fat_g: 38.5 });
  assert.equal(day.body.remaining.kcal, 1356.5);

  const upd = await api("PATCH", `/entries/${created.body.id}`, { quantity: 2 });
  assert.equal(upd.body.quantity, 2);
  day = await api("GET", "/day?date=2026-01-05");
  assert.equal(day.body.totals.kcal, 1433.5);

  const foods = await api("GET", "/foods?q=banh");
  assert.equal(foods.body.length, 1);
  assert.equal(foods.body[0].kcal, 560);
  assert.equal(foods.body[0].times, 1);

  assert.equal((await api("POST", "/entries", { name: "x", kcal: -1, protein_g: 0, carbs_g: 0, fat_g: 0 })).status, 400);
  assert.equal((await api("DELETE", `/entries/${thighs.body.id}`)).status, 200);
  assert.equal((await api("DELETE", `/entries/${thighs.body.id}`)).status, 404);
  assert.equal((await api("GET", "/day?date=2026-01-05")).body.entries.length, 1);
});

test("REST: meal is stored, defaulted from the local hour, updatable and validated", async () => {
  const food = { date: "2026-01-07", name: "Oatmeal", kcal: 300, protein_g: 10, carbs_g: 54, fat_g: 6 };
  const explicit = await api("POST", "/entries", { ...food, meal: "dinner" });
  assert.equal(explicit.status, 201);
  assert.equal(explicit.body.meal, "dinner");

  // Same cut-offs as mealAt(), in the TIMEZONE wrangler.jsonc configures for the dev server.
  const timeZone = readFileSync(new URL("../wrangler.jsonc", import.meta.url), "utf8").match(/"TIMEZONE":\s*"([^"]+)"/)[1];
  const hour = Number(new Intl.DateTimeFormat("en-US", { timeZone, hour: "numeric", hourCycle: "h23" }).format(new Date()));
  const expected = hour < 11 ? "breakfast" : hour < 16 ? "lunch" : hour < 21 ? "dinner" : "snack";
  const defaulted = await api("POST", "/entries", food);
  assert.equal(defaulted.body.meal, expected);

  const upd = await api("PATCH", `/entries/${explicit.body.id}`, { meal: "breakfast" });
  assert.equal(upd.body.meal, "breakfast");
  assert.equal((await api("GET", "/day?date=2026-01-07")).body.entries[0].meal, "breakfast");

  assert.equal((await api("POST", "/entries", { ...food, meal: "brunch" })).status, 400);
  assert.equal((await api("PATCH", `/entries/${explicit.body.id}`, { meal: "brunch" })).status, 400);
});

test("REST: days lists logged days in range, newest first", async () => {
  const food = { name: "Rice", serving: "1 cup", kcal: 200, protein_g: 4, carbs_g: 45, fat_g: 0.5 };
  await api("POST", "/entries", { ...food, date: "2026-02-01" });
  await api("POST", "/entries", { ...food, date: "2026-02-03", quantity: 1.5 });
  await api("POST", "/entries", { ...food, date: "2026-02-03" });
  await api("POST", "/entries", { ...food, date: "2026-02-09" });

  const r = await api("GET", "/days?from=2026-02-01&to=2026-02-05");
  assert.equal(r.status, 200);
  assert.equal(r.body.targets.kcal, 2230);
  assert.deepEqual(r.body.days.map((d) => d.date), ["2026-02-03", "2026-02-01"]);
  assert.ok(r.body.first <= "2026-02-01");
  assert.equal(r.body.days[0].count, 2);
  assert.deepEqual(r.body.days[0].totals, { kcal: 500, protein_g: 10, carbs_g: 112.5, fat_g: 1.3 });
  assert.equal((await api("GET", "/days")).status, 400);
});

test("MCP: initialize, list tools, log_food, get_day", async () => {
  let id = 0;
  const rpc = async (method, params) => {
    const r = await fetch(`${BASE}/mcp/${TOKEN}`, {
      method: "POST",
      headers: { "content-type": "application/json", accept: "application/json, text/event-stream" },
      body: JSON.stringify({ jsonrpc: "2.0", id: ++id, method, params }),
    });
    const text = await r.text();
    assert.equal(r.status, 200, text);
    return JSON.parse(text).result;
  };
  const init = await rpc("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "test", version: "0" } });
  assert.equal(init.serverInfo.name, "macro-tracker");

  const tools = await rpc("tools/list", {});
  assert.deepEqual(
    tools.tools.map((t) => t.name).sort(),
    ["delete_entry", "get_day", "log_food", "search_foods", "set_targets", "update_entry"],
  );

  const logged = await rpc("tools/call", {
    name: "log_food",
    arguments: { date: "2026-01-06", name: "Pho ga", serving: "1 large bowl", meal: "lunch", kcal: 450, protein_g: 30, carbs_g: 55, fat_g: 10 },
  });
  const payload = JSON.parse(logged.content[0].text);
  assert.equal(payload.entry.name, "Pho ga");
  assert.equal(payload.entry.meal, "lunch");
  assert.equal(payload.remaining.kcal, 1780);

  const set = await rpc("tools/call", { name: "set_targets", arguments: { protein_g: 150, carbs_g: 200, fat_g: 60 } });
  assert.equal(JSON.parse(set.content[0].text).kcal, 1940);

  const day = JSON.parse((await rpc("tools/call", { name: "get_day", arguments: { date: "2026-01-06" } })).content[0].text);
  assert.equal(day.targets.kcal, 1940);
  assert.equal(day.entries.length, 1);

  const missing = await rpc("tools/call", { name: "delete_entry", arguments: { id: 99999 } });
  assert.equal(missing.isError, true);
});

const mcpPost = (path, headers = {}, method = "initialize") =>
  fetch(BASE + path, {
    method: "POST",
    headers: { "content-type": "application/json", accept: "application/json, text/event-stream", ...headers },
    body: JSON.stringify({
      jsonrpc: "2.0",
      id: 1,
      method,
      params: method === "initialize" ? { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "test", version: "0" } } : {},
    }),
  });

test("MCP: /mcp accepts the token in the Authorization header", async () => {
  const authorization = `Bearer ${TOKEN}`;
  const init = await mcpPost("/mcp", { authorization });
  assert.equal(init.status, 200);
  assert.equal((await init.json()).result.serverInfo.name, "macro-tracker");

  const tools = await mcpPost("/mcp", { authorization }, "tools/list");
  assert.equal(tools.status, 200);
  assert.equal((await tools.json()).result.tools.length, 6);
});

test("MCP: /mcp rejects anything but the exact bearer header", async () => {
  const cases = {
    "missing header": ["/mcp"],
    "wrong token": ["/mcp", "Bearer nope"],
    "same-length wrong token": ["/mcp", `Bearer ${"x".repeat(TOKEN.length)}`],
    "prefix of the token": ["/mcp", `Bearer ${TOKEN.slice(0, -1)}`],
    "longer than the token": ["/mcp", `Bearer ${TOKEN}x`],
    "Basic scheme": ["/mcp", `Basic ${TOKEN}`],
    "no scheme": ["/mcp", TOKEN],
    "empty bearer value": ["/mcp", "Bearer "],
    "token only in the query": [`/mcp?token=${TOKEN}`],
    "token in the query, wrong header": [`/mcp?token=${TOKEN}`, "Bearer nope"],
  };
  for (const [name, [path, authorization]] of Object.entries(cases)) {
    const r = await mcpPost(path, authorization === undefined ? {} : { authorization });
    assert.equal(r.status, 401, name);
    assert.equal(r.headers.get("www-authenticate"), "Bearer", name);
    assert.deepEqual(await r.json(), { error: "unauthorized" }, name);
  }
});

test("MCP: legacy /mcp/<token> still works and rejects a wrong path token", async () => {
  const init = await mcpPost(`/mcp/${TOKEN}`);
  assert.equal(init.status, 200);
  assert.equal((await init.json()).result.serverInfo.name, "macro-tracker");
  assert.equal((await mcpPost("/mcp/nope")).status, 401);
  // The two routes don't mix: a good header doesn't rescue a wrong path token.
  assert.equal((await mcpPost("/mcp/nope", { authorization: `Bearer ${TOKEN}` })).status, 401);
});

test("REST: /api/targets takes the bearer header and rejects a wrong one", async () => {
  assert.equal((await api("GET", "/targets")).status, 200);
  assert.equal((await fetch(BASE + "/api/targets", { headers: { authorization: "Bearer nope" } })).status, 401);
});
