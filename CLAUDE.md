# AI Macro Tracker

Personal macro tracker. Claude (via the user's claude.ai subscription) is the
intelligence; this repo holds the data store and the UI. The app never calls a
model API.

## Architecture

- `server/`: Cloudflare Worker + D1. Exposes the same operations two ways:
  - MCP (Streamable HTTP) at `/mcp/<token>`, added to claude.ai as a custom
    connector. Claude estimates macros and calls `log_food` etc.
  - JSON REST at `/api/*` with `Authorization: Bearer <token>`, used by the iOS app.
- `ios/`: SwiftUI app, iOS 26+ (Liquid Glass; visual system in `Views/Theme.swift`, direction in `.impeccable/briefs/today.md`). Reads/writes the server; shows today's totals
  against targets, lets the user edit entries and re-log saved foods.
- `.github/workflows/`: macOS runner builds the iOS app and runs tests;
  `board.yml` keeps the task board (GitHub Issues + Project) in sync.

Single user. Auth is a shared secret token (shortcut: fine for one person,
upgrade to OAuth if the connector is ever shared).

## Data model

One `entries` table, denormalized: each row carries its own name, serving and
macros. "Saved foods" is a view over distinct entry names, not a second table.
A single-row `targets` table holds daily goals.

## Conventions

- ponytail: smallest complete change, no speculative abstractions.
- impeccable (native iOS mode) sets the design bar for `ios/`.
- Dates are `YYYY-MM-DD` strings in the user's timezone (`TIMEZONE` var on the
  worker). Clients send the date explicitly; the server only defaults it.
- Macros stored as REAL grams and kcal; quantity is a multiplier on a serving.

## Task board

Work is tracked as GitHub issues; `docs/board.md` describes the columns and
the workflow that maintains them. In every session that changes code:

- Find the issue for the task, or open one with the `agent` label and a
  `Branch: \`<your branch>\`` line in the body, before you start.
- Label it `status: in progress` when you begin. If you are waiting on the
  user, label it `status: blocked` and leave a comment saying what you need.
- Put `Refs #<n>` in commit messages and `Closes #<n>` in the pull request
  body. The workflow handles review and done from there.
