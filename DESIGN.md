# Design

World: "Linear glass" (seed:ef84ccd28fd60173, re-roll 1). Platform: iOS 26, SwiftUI, native controls only.

## Tokens

| Token | Value |
|---|---|
| Accent | `Color.indigo` (progress hairline, selected tab, buttons, links) |
| Ground | `systemGroupedBackground` with one indigo radial glow (30%) at the top-left |
| Container | Liquid Glass with depth, `liquidGlass(in:)` (or `glassCard()` for the 22 pt rounded rect): `.glassEffect(.regular)` plus a bright top edge, a faint accent shade along the bottom and a close and a far shadow; hairline `Divider` between cells. Selected or primary accent fills use `Shape.gem()`, a raised accent with a highlight edge |
| Words | SF, system text styles only (Dynamic Type) |
| Figures | SF Mono via `.monospaced()`; large title medium for the two priorities |
| Standing | green On track / Done, orange Behind, red Over; pills at 14% tint |

## Rules

- Calories and protein lead, side by side, each with a standing pill. Carbs and fat are one quiet row.
- Colour only where it means something: the accent line, the tab, a standing, the field being edited. The one exception is depth: glass surfaces carry a faint accent shade along the bottom edge and an accent-tinted shadow. Nothing else is tinted.
- Buttons over the glow use the same glass: `FormButton` for full-width actions (Add Food on an empty day, Delete Entry), `GlassIconButton` for icon-only ones (Foods' plus, the servings stepper). Not the stock `.buttonStyle(.glass)`, which lacks the edge and accent shadow.
- Glass is for containers that float over the glow. On forms, each input is its own glass box (`InputBox`) with its label above, a pencil at the trailing edge and an accent edge while editing, so a first-time user can tell it is editable. Forms say "Tap a box to change it" in one quiet line at the top.
- Numbers never wrap: value and unit sit on one baseline. A standing stays on one line too. When two parts don't fit side by side, they stack (the standing under its title, fat under carbs), and cells in the same row stack together so their figures stay level.
- Side margins come from `screenMargin()`: 20 pt, or none beside a vertical system bar (iPhone Duo), which already leaves that room.
- Every tap area is at least 44x44 pt, even where the drawing is smaller.
- A day is a summary and a log, placed by `DayPanes`: side by side on an open iPhone Duo held sideways, stacked when upright, divided at the fold when partly folded, one scrolling column on every other display, and flat upright at the three largest text sizes. Above the fold at those sizes, each line of the summary carries `wholeLine()`, so it shows only once all of it fits and the fold never cuts through letters. Loading and error messages use `clearOfFold()`, which changes nothing unless the Duo is partly folded.
