# macro-tracker server

Cloudflare Worker + D1. One data store, two doors:

- `POST /mcp` with `Authorization: Bearer <AUTH_TOKEN>`: MCP (Streamable HTTP). Add it to claude.ai as a custom connector.
  `POST /mcp/<AUTH_TOKEN>` is the legacy address; it still works for now and will be removed.
- `/api/*` with `Authorization: Bearer <AUTH_TOKEN>`: JSON API for the iOS app.

## MCP tools

| Tool | What Claude does with it |
|---|---|
| `log_food` | Estimates macros for what you describe, logs it. Checks `search_foods` first for consistency. |
| `get_day` | Today's (or any day's) entries, totals, targets, remaining. |
| `search_foods` | Foods you've logged before, with the macros used last time. |
| `update_entry` / `delete_entry` | Fix or remove an entry by id. |
| `set_targets` | Daily protein, carbs and fat goals; calories are worked out from them (4/4/9 kcal per gram). |

## REST API

| Method | Path | Body / query |
|---|---|---|
| GET | `/api/day?date=YYYY-MM-DD` | date optional, defaults to today in `TIMEZONE` |
| POST | `/api/entries` | `{name, serving?, quantity?, kcal, protein_g, carbs_g, fat_g, note?, date?}` (macros per serving) |
| PATCH | `/api/entries/:id` | any subset of the fields above |
| DELETE | `/api/entries/:id` | |
| GET / PUT | `/api/targets` | `{protein_g, carbs_g, fat_g}`; `kcal` comes back worked out from them, and any `kcal` sent is ignored |
| GET | `/api/foods?q=&limit=` | saved foods matching `q` |

## Local development

```bash
npm install
echo 'AUTH_TOKEN=devtoken' > .dev.vars
npx wrangler d1 migrations apply macro-tracker --local
npm run dev
```

`npm test` starts a throwaway local instance and exercises both the REST API and the MCP endpoint.

## Deploy (once)

Deployed at `https://macro-tracker.dan2001tran.workers.dev` (D1 `macro-tracker`, id in `wrangler.jsonc`).

1. `npx wrangler login`
2. `npx wrangler d1 create macro-tracker` and paste the printed `database_id` into `wrangler.jsonc`.
3. Set `TIMEZONE` in `wrangler.jsonc` to your IANA zone.
4. `npx wrangler d1 migrations apply macro-tracker --remote`
5. `openssl rand -hex 32` to make a token, then `npx wrangler secret put AUTH_TOKEN` and paste it.
6. `npm run deploy`. Note the `https://macro-tracker.<you>.workers.dev` URL.

After that, GitHub deploys for you: `.github/workflows/deploy-server.yml` runs `wrangler deploy`
on every push to `main` that changes `server/`, and from the Actions tab (**Deploy server** →
**Run workflow**). It needs two repository secrets, `CLOUDFLARE_API_TOKEN` (a token from
Cloudflare's "Edit Cloudflare Workers" template) and `CLOUDFLARE_ACCOUNT_ID`, and skips with a
notice until both exist. It never touches `AUTH_TOKEN`. It doesn't apply D1 migrations: run
`npx wrangler d1 migrations apply macro-tracker --remote` yourself before merging one.

## Connect Claude

claude.ai → Settings → Connectors → Add custom connector. Name it "Macro Tracker" and use
`https://macro-tracker.<you>.workers.dev/mcp` as the URL, no OAuth. Under **Request headers**
(open **Advanced** if you don't see it) add `authorization` with the value `Bearer <AUTH_TOKEN>`,
including the word `Bearer` and the space: Claude sends the value exactly as typed. If the dialog
offers **API key** instead, choose it, set **Send as** to **Authorization: Bearer** and enter the
token alone. See [Claude's connector docs](https://claude.com/docs/connectors/custom/remote-mcp).

The connector then appears in the Claude iPhone app, desktop and web. Try: "log a banh mi with
grilled pork for lunch". Claude can't change a connector's authentication after it is added; to
change the token, remove the connector and add it again.

The token is the only thing protecting your data; treat it like a password.

**Legacy address:** `https://macro-tracker.<you>.workers.dev/mcp/<AUTH_TOKEN>`, with no header,
still works for now and will be removed. It puts the token in the URL, so treat that URL like a
password too and prefer the header.
