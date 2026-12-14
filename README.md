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

## Layout

- `server/`: Cloudflare Worker + D1 database. MCP endpoint for Claude and a
  JSON API for the app.
- `ios/`: SwiftUI app.

## Status

Architecture decided; building the server first, then the app.

## Development

Claude Code plugins pinned for this repo (see `.claude/settings.json`):

- **ponytail**: smallest complete change, no speculative abstractions.
- **impeccable**: design-quality bar for the UI (native iOS mode).
