# AI Macro Tracker

A native iOS app for logging daily macros without fighting a food database.

## The problem

Apps like MacroFactor and MyFitnessPal depend on a food database. Real meals
(a banh mi, grilled chicken thighs from a street stall) often aren't in it, so
the workflow becomes: ask Claude for the macros, then type them in by hand.

## The idea

Cut out the middle step, and use the Claude subscription you already pay for.
The tracker's data store is exposed to Claude as a custom connector (a small
MCP server). You tell the Claude app "log a banh mi with grilled pork", Claude
estimates the macros and logs them. The iOS app shows today's totals against
your targets, lets you fix an entry, and re-logs anything you've eaten before
in one tap.

## Screens

Captured by CI from the simulator against sample data (`docs/screenshots/`).

| Today | Add food | Foods | Settings |
|---|---|---|---|
| ![Today](docs/screenshots/light/1-today.png) | ![Add food](docs/screenshots/light/2-add-food.png) | ![Foods](docs/screenshots/light/3-foods.png) | ![Settings](docs/screenshots/light/4-settings.png) |

Dark mode: [Today](docs/screenshots/dark/1-today.png), [Foods](docs/screenshots/dark/3-foods.png).

Walkthrough video: [`docs/walkthrough.mp4`](docs/walkthrough.mp4), recorded by the
`Walkthrough video` workflow (rerun it from the Actions tab).

## Layout

- `server/`: Cloudflare Worker + D1 database. MCP endpoint for Claude and a
  JSON API for the app.
- `ios/`: SwiftUI app.

## Getting it running

1. **Server**: follow [`server/README.md`](server/README.md) to deploy the Worker, create the
   D1 database and set an `AUTH_TOKEN`. Takes about five minutes and runs on the free tier.
2. **Connect Claude**: add `https://<worker>/mcp` as a custom connector in claude.ai, with the
   request header `Authorization: Bearer <AUTH_TOKEN>`. It shows up in the Claude iPhone app too.
   (The legacy `https://<worker>/mcp/<token>` address still works for now.)
3. **App, from TestFlight**: Dan's MacBook uploads every app change on `main` to TestFlight; one-time Apple
   and GitHub setup is in [`docs/testflight.md`](docs/testflight.md). Install from the
   TestFlight app and enter the Worker URL and token in the first screen.
4. **App, from a Mac**: `brew install xcodegen`, then in `ios/` run `xcodegen generate` and
   open `MacroTracker.xcodeproj`. Pick your team under Signing and run on your phone. A free
   Apple ID works; the install expires after 7 days.

## Status

Server and app written; CI builds both and uploads the app to TestFlight. Not yet run on a
real phone.

## Development

Claude Code plugins pinned for this repo (see `.claude/settings.json`):

- **ponytail**: smallest complete change, no speculative abstractions.
- **impeccable**: design-quality bar for the UI (native iOS mode).
