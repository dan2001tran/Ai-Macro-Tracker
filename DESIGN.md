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
- Two columns appear only where the space is regular width and wider than tall (`tracksTwoColumns()`): an iPhone Duo open on its side, flat or folded like a book. There, History shows its list or calendar beside the chosen day (`NavigationSplitView`, the day always one column), Foods shows its list beside the day a plus logs to (`DayPanes`), and Settings and Daily Targets keep to one column of at most 430 pt on the left (`sideColumn()`). Everywhere else they are the phone layout.
- The chosen one of several cards carries `accentEdge()`, the edge a focused `InputBox` has. Only mark a day in the list while it is showing beside it.
- `GlowBackground` widens with the display above 475 pt and is one size on every phone.
- Folding or unfolding keeps the chosen day, the month showing, half-typed entries and targets, and the meal rows in view on Today (`LogScroll`). Keep sheets, alerts and data outside `DayPanes`, which rebuilds its contents when the Duo closes.
- The entry form keeps Cancel and Save in a bar of their own at the top, so on a closed iPhone Duo they don't scroll away with the form.

## iPhone Duo poses

The rules above, by pose. The fold runs top to bottom when the Duo is on its side and left to right when it is upright.

| Pose | Today | History, Foods, Settings, Daily Targets |
|---|---|---|
| Closed | One scrolling column | Phone layout |
| Open on its side | Summary beside log | History and Foods in two columns; Settings and Daily Targets in one on the left |
| Partly folded like a book | The same, divided at the fold | The same, clear of the fold |
| Open upright | Summary above log, each scrolling on its own; one column at the three largest text sizes | Phone layout |
| Partly folded like a laptop | Summary above the fold, log below it | Phone layout |
