# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

One person: the owner, who lifts and tracks macros, checking the app several times a day between
meals on an iPhone, in both light and dark appearance. State of mind: a two-second glance
("how much is left?"), occasionally a thirty-second edit.

## Product Purpose

Track daily calories and macros without a food database. Food is logged by describing it to
Claude (via a claude.ai connector), which estimates macros and writes the entry. The app is the
glanceable view of the day, the editor for fixes, and the library of foods eaten before. Success:
the owner stops opening MacroFactor or MyFitnessPal.

## Positioning

The food database is the owner's own history plus a model that can estimate any dish, so a banh
mi or a street-stall chicken thigh logs as easily as a packaged food. No search-the-database step.

## Operating Context

- Entries arrive from the Claude app (phone or desktop) through an MCP connector; the iOS app
  reads the same store over a JSON API.
- Calories and protein are the two numbers the owner checks first; carbs and fat are secondary.
- Typical day: 3 to 8 entries. Range: 0 to roughly 20.
- Also used: a saved-foods list for one-tap re-logging, a day switcher for yesterday's log.

## Capabilities and Constraints

- SwiftUI, iOS 26+, iPhone only. Native controls and navigation; system Dynamic Type.
- Screens: Today (totals vs targets, entries), Add/Edit entry form, Foods (search, re-log),
  Settings (server, token, targets, connector URL), first-run server setup.
- Adapts to an iPhone Duo in five poses: closed, open on its side, open upright, partly folded like
  a book, and partly folded like a laptop. On its side or as a book, Today, History and Foods use two
  columns and Settings keeps to one on the left; upright or as a laptop, Today stacks the summary over
  the log and the other screens keep the phone layout, as every screen does when closed (`DESIGN.md`).
- Must work in light and dark appearance; the owner switches between them.
- Single user, no accounts. Macros are per serving with a quantity multiplier.
- Open: app icon not designed yet.

## Brand Commitments

Owner's stated direction (binding): sleek and minimal in color, with a few highlights that pop;
Vercel and Linear are the references for the craft level and the restraint.

## Evidence on Hand

Sample day used in CI screenshots (`docs/screenshots/`): overnight oats, banh mi, grilled chicken
thighs, Greek yogurt against 2300 kcal / 180 P / 240 C / 75 F targets. No real logs yet.

## Product Principles

- The glance wins: calories and protein remaining readable before the eye settles.
- Numbers are the content; chrome recedes.
- Editing is rare, so every field has to show that it can be tapped without relying on habits from other apps.
- Nothing the owner logged is ever lost silently.

## Accessibility & Inclusion

Dynamic Type and system contrast; no fixed point sizes.
