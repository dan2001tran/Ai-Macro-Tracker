# Surface brief: Today (iOS)

Scope: the Today tab, and the Foods tab and sheets that share its materials. Mode: operate.
Audience: one lifter glancing between meals. Job: see calories and protein left, then what was logged.
Constraints: SwiftUI, iOS 26, native controls; both appearances equal; Claude logs food via MCP, the app edits.

## Direction contract

- **THESIS:** A dark-first status panel in the Linear register: two numbers that matter, each with a verdict pill, over Liquid Glass. It refuses the grey-with-one-ring fitness card.
- **OWN-WORLD:** Near-black or cool-grey ground with one indigo radial glow at the top; Liquid Glass containers with hairline dividers; SF for words, SF Mono for every figure; indigo on the progress hairline, the selected tab, buttons and links; green/orange/red reserved for standing pills. Translation from the sketch: Inter and Geist Mono become SF and SF Mono (native, Dynamic Type); the sketch's CSS glass becomes the system glass effect.
- **STORY:** "876 kcal left, protein is behind" in one glance, then scroll the day's log; tap a row to fix it, plus to add.
- **FIRST VIEWPORT:** Large title "Today" with a date subtitle; a glass panel with Calories | Protein side by side (pill, big mono figure, eaten / target, indigo hairline), Carbs | Fat as a hairline row beneath; the Logged glass list begins below. Add is the trailing toolbar button; day arrows lead.
- **FORM:** Linear glass, position 2 of the grounded list, seed:ef84ccd28fd60173 (re-roll 1, degraded, no challengers). Liquid Glass pinned by the user in words: "add some liquid glass designs".
- **FINISH:** "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance".
