# AI Macro Tracker

A native iOS app for logging daily macros without fighting a food database.

## The problem

Apps like MacroFactor and MyFitnessPal depend on a food database. Real meals
(a banh mi, grilled chicken thighs from a street stall) often aren't in it, so
the workflow becomes: ask Claude for the macros, then type them in by hand.

## The idea

Cut out the middle step. The app keeps a local log of everything eaten today
and its macro totals against your targets. To add food you describe it in plain
language and Claude estimates the macros, which you can adjust before saving.
Anything you log once is saved so you can re-log it in one tap.

## Status

Repository set up; product decisions in progress. See the planning discussion
in the project's Claude Code sessions.

## Development

Claude Code plugins pinned for this repo (see `.claude/settings.json`):

- **ponytail**: smallest complete change, no speculative abstractions.
- **impeccable**: design-quality bar for the UI (native iOS mode).
