import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { WebStandardStreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js";
import { z } from "zod";
import { Store, NotFound, dateSchema, idSchema, logFoodShape, updateEntryShape, targetsShape, todayIn, mealAt } from "./store.js";

const json = (v: unknown) => ({ content: [{ type: "text" as const, text: JSON.stringify(v) }] });
const fail = (msg: string) => ({ content: [{ type: "text" as const, text: msg }], isError: true });

function buildServer(store: Store, timeZone: string) {
  const server = new McpServer({ name: "macro-tracker", version: "0.1.0" });
  const today = () => todayIn(timeZone);

  server.registerTool(
    "log_food",
    {
      title: "Log food",
      description:
        "Log something the user ate. YOU estimate the macros: use your nutrition knowledge (and web search if available) " +
        "for the specific food, portion and preparation described, then pass per-SERVING values with the number of servings " +
        "in quantity. Before logging, call search_foods for the same food: if the user has logged it before, reuse those " +
        "macros unless they describe it differently, so the log stays consistent. Make serving concrete (weight or count). " +
        "Returns the saved entry and the day's totals and remaining macros.",
      inputSchema: logFoodShape,
    },
    async (args) => {
      const entry = await store.logFood({ ...args, date: args.date ?? today(), meal: args.meal ?? mealAt(timeZone) });
      const day = await store.getDay(entry.date);
      return json({ entry, totals: day.totals, remaining: day.remaining });
    },
  );

  server.registerTool(
    "get_day",
    {
      title: "Get a day's log",
      description: "Everything logged on a day with totals, targets and remaining macros. Defaults to today.",
      inputSchema: { date: dateSchema.optional() },
      annotations: { readOnlyHint: true },
    },
    async ({ date }) => json(await store.getDay(date ?? today())),
  );

  server.registerTool(
    "search_foods",
    {
      title: "Search saved foods",
      description:
        "Foods the user has logged before, with the macros used last time, most-logged first. " +
        "Use before log_food to keep repeat foods consistent, or when the user says 'the usual' or 'same as yesterday'.",
      inputSchema: {
        query: z.string().trim().max(120).default("").describe("Substring of the food name. Empty lists everything."),
        limit: z.number().int().min(1).max(100).default(20),
      },
      annotations: { readOnlyHint: true },
    },
    async ({ query, limit }) => json(await store.searchFoods(query, limit)),
  );

  server.registerTool(
    "update_entry",
    {
      title: "Update an entry",
      description: "Change fields on an existing entry (get ids from get_day). Only the fields passed are changed.",
      inputSchema: updateEntryShape,
    },
    async (args) => {
      try {
        return json(await store.updateEntry(args));
      } catch (e) {
        if (e instanceof NotFound) return fail(e.message);
        throw e;
      }
    },
  );

  server.registerTool(
    "delete_entry",
    {
      title: "Delete an entry",
      description: "Remove an entry by id (get ids from get_day).",
      inputSchema: { id: idSchema },
      annotations: { destructiveHint: true },
    },
    async ({ id }) => {
      try {
        return json({ deleted: await store.deleteEntry(id) });
      } catch (e) {
        if (e instanceof NotFound) return fail(e.message);
        throw e;
      }
    },
  );

  server.registerTool(
    "set_targets",
    {
      title: "Set daily targets",
      description: "Set the user's daily protein, carbs and fat goals. Daily calories are worked out from them (protein and carbs 4 kcal/g, fat 9 kcal/g), so to change the calorie goal, change the macros.",
      inputSchema: targetsShape,
    },
    async (t) => json(await store.setTargets(t)),
  );

  return server;
}

// Stateless: a fresh server + transport per request, as the SDK recommends for serverless.
export async function handleMcp(request: Request, store: Store, timeZone: string): Promise<Response> {
  const transport = new WebStandardStreamableHTTPServerTransport({ sessionIdGenerator: undefined, enableJsonResponse: true });
  await buildServer(store, timeZone).connect(transport);
  return transport.handleRequest(request);
}
