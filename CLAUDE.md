# AI Macro Tracker

Personal macro tracker. Claude (via the user's claude.ai subscription) is the
intelligence; this repo holds the data store and the UI. The app never calls a
model API.

## Architecture

- `server/`: Cloudflare Worker + D1. Exposes the same operations two ways:
  - MCP (Streamable HTTP) at `/mcp` with `Authorization: Bearer <token>`, added to
    claude.ai as a custom connector with that request header. Claude estimates macros
    and calls `log_food` etc. `/mcp/<token>` is legacy, still works, to be removed.
  - JSON REST at `/api/*` with `Authorization: Bearer <token>`, used by the iOS app.
- `ios/`: SwiftUI app, iOS 26+ (Liquid Glass; visual system in `Components/Theme.swift`, direction in `.impeccable/briefs/today.md`). Reads/writes the server; shows today's totals
  against targets, lets the user edit entries and re-log saved foods.
- `.github/workflows/`: Dan's MacBook (self-hosted runner, `docs/self-hosted-runner.md`)
  builds the iOS app and runs tests;
  `testflight.yml` uploads app changes on `main` to TestFlight from the same Mac;
  `deploy-server.yml` deploys `server/` changes on `main` to Cloudflare;
  `board.yml` keeps the task board (GitHub Issues + Project) in sync.
  Never put `[skip ci]` in a commit message: a squash merge copies it into
  `main`'s commit and GitHub then skips every workflow on that push.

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

## Reusable components

Shared UI lives in `ios/MacroTracker/Components/`: the theme (`Theme.swift`) and
primitives such as `GlassForm`, `FormSection`, `InputBox`, `TextInput`, `NumberTile`,
`MacroInputs` and `QuantityStepper`. Build screens from them instead of one-off
UI. When a piece of UI could be used twice, make it a component there first and
use it everywhere, so changing one primitive changes every screen. Give each
component a one-line doc comment saying what it is for.

## Task board

Work is tracked as GitHub issues; `docs/board.md` describes the columns and
the workflow that maintains them. In every session that changes code:

- Find the issue for the task, or open one with the `agent` label and a
  `Branch: \`<your branch>\`` line in the body, before you start.
- Label it `status: in progress` when you begin. If you are waiting on the
  user, label it `status: blocked` and leave a comment saying what you need.
- Put `Refs #<n>` in commit messages and `Closes #<n>` in the pull request
  body, as its first line: the workflow links the first issue number it
  finds. The workflow handles review and done from there.

## Notion board and wiki

Dan follows the work on the Notion
[Macro Tracker Board](https://app.notion.com/p/4374b7480bf5812187ebc46b33901e1d).
Keep it current alongside the GitHub issue, using the Notion tools.

- **Tickets** (data source `collection://4374b748-0bf5-8125-a5ac-000bd984892e`):
  one card per GitHub issue or PR. Find the card by its GitHub issue link, or
  make one. Fill Ticket, Description, GitHub issue, Pull request, Agent
  (`Branch <branch name>`), Type (Feature, Bug, Infra, Docs) and Last update.
- **Status:** Backlog, In progress, In review, Needs Dan, Blocked, Done. An open
  issue with no status label is Backlog; `status: in progress`,
  `status: in review` and `status: blocked` map to In progress, In review and
  Blocked; a closed issue or merged PR is Done. Use Needs Dan when the next
  step is Dan's. Move the card on every status change and rewrite Last update
  as one line.
- **Wiki** (data source `collection://4374b748-0bf5-8136-ab0b-000b80252de9`):
  search it before starting work. When you learn something the next agent
  needs (a decision, setup step, gotcha, how a part works), add or update one
  short page with Category, Summary, Tags and the related ticket link.
- If the session has no Notion tools, say so in the pull request or report
  rather than skipping this silently.
