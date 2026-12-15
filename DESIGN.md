# Design

World: "Linear glass" (seed:ef84ccd28fd60173, re-roll 1). Platform: iOS 26, SwiftUI, native controls only.

## Tokens

| Token | Value |
|---|---|
| Accent | `Color.indigo` (progress hairline, selected tab, buttons, links) |
| Ground | `systemGroupedBackground` with one indigo radial glow (30%) at the top-left |
| Container | Liquid Glass, `.glassEffect(.regular)` in a 22 pt rounded rect; hairline `Divider` between cells |
| Words | SF, system text styles only (Dynamic Type) |
| Figures | SF Mono via `.monospaced()`; large title medium for the two priorities |
| Standing | green On track / Done, orange Behind, red Over; pills at 14% tint |

## Rules

- Calories and protein lead, side by side, each with a standing pill. Carbs and fat are one quiet row.
- Colour only where it means something: the accent line, the tab, a standing. Nothing else is tinted.
- Glass is for containers that float over the glow. On forms, each input is its own glass box (`InputBox`) with its label above, a pencil at the trailing edge and an accent edge while editing, so a first-time user can tell it is editable. Forms say "Tap a box to change it" in one quiet line at the top.
- Numbers never wrap: value and unit sit on one baseline.
