# Quillmere editor design · Archived studies

The map should be the most detailed part of the window. The surrounding tools should answer three questions at a glance. What am I using? What will change? How do I go back?

These static studies predate the decision to keep the original dark workspace. See the [actual 0.4 development screen](../examples/Range-variation.png) and [roadmap](../ROADMAP.md) for the implemented controls. The editable SVGs use named groups for the map, header, drawing tools, inspector and status bar. The artwork is embedded.

## Range review · 1536 × 960

[Editable SVG](range.svg) · [PNG reference](range.png) · [Current 0.3 screen](../examples/Range-preview.png)

![Reviewing 14 peaks with all four suggested feature types selected](range.png)

**What changes** — Only Apply range gets a filled gold button in this state. The tab bar gives Layers and Atlas permanent homes without squeezing the tool panel. The checkboxes say what to include. The separate Keep peaks fixed switch says what to preserve during regeneration.

**Interaction contract**

1. **Sketch.** Show a short instruction until the first stroke. Disable actions that need a proposal. On an empty ocean, offer a shortcut to Land. When space is tight, explain which terrain could not fit.
2. **Review.** Show the exact count for each group. Unchecking a row excludes those objects without changing their seed or positions. Retain the count in a muted style. Keep peaks fixed preserves the existing peak positions and sizes across variations. This is a proposed 0.4 behavior.
3. **Compare.** While the user holds C or presses and holds the eye control, temporarily show the original document at the same pan and zoom. Release restores the proposal. Provide a toggle alternative for users who cannot hold a key or pointer. Ignore shortcuts during text entry.
4. **Commit.** Enter applies the included features together. Esc discards the preview. Ctrl Z reverses the committed action. Keep these actions reachable below a scrolling inspector. Report any layers that would become visible before applying.
5. **Protect work.** Visiting Layers or Atlas must preserve the preview. If a different drawing tool would discard work, offer Apply, Discard and Stay. Save and Export act on committed content. Distinguish a saved local draft from a project written to disk.

## Symbol library · 1280 × 800

[Editable SVG](symbols.svg) · [PNG reference](symbols.png)

![Compact editor showing a selected castle and named stamp choices](symbols.png)

**What changes** — Search and the category selector stay at the top. The stamp grid scrolls independently. Each tile has visible text, and the selected symbol has an outline and checkmark. The inspector keeps the active size and placement mode visible even when the grid scrolls.

- Single places one stamp per click. Brush repeats during a drag. Reveal spacing and variation settings only in Brush mode.
- Preserve search, category, selected stamp and scroll position across tab changes. Show an explicit Clear filters action when a search has no results.
- Arrow keys navigate the stamp grid. Enter selects a stamp and returns focus to the canvas. Esc cancels an active search before leaving the tool.
- Keep a header control for reopening the inspector. Tab cycles focus normally in forms. The existing canvas shortcut can toggle the inspector when the canvas holds focus.

## Shared design rules

| Decision | Proposed specification |
| --- | --- |
| Layout | One project bar, one labeled drawing rail, the canvas, one contextual dock and a status strip. Changing dock tabs never changes canvas bounds. |
| Desktop | At 1536 × 960, use a 60 px header, 76 px rail, 308 px dock and 36 px status strip. The fitted map is 1152 × 864. |
| Laptop | At 1280 × 800, use a 52 px header, 64 px rail, 256 px dock and 28 px status strip. The fitted map is 960 × 720. |
| Minimum window | At 950 × 670, reduce the grid to two columns first. Let the rail and settings scroll separately. Keep Apply and Discard accessible. Shorten hints before hiding controls. Fit the map proportionally. |
| Type | Inter for interface text, Cinzel for the wordmark. Use 20–21 px for the active tool, 13–14 px for settings, and 12 px for secondary text. Retain map lettering inside the artwork. |
| Color | Frame `#142024`, inspector `#1C2A2E`, recessed fields `#111C1F`, text `#F3F2EA`, secondary text `#AEC1C3`, emphasis `#F0C582`. Reserve gold for the brand, current selections and the primary action. |
| Components | Align values to the right. Allow numeric entry beside sliders. Keep icons from one family. Give focus, selected, pressed, hover, error and disabled states distinct treatments. Use at least 32 px hit areas for small controls. |
| Feedback | Use the status strip for one relevant hint. Keep critical errors beside the control that caused them. A failed save must remain visible until addressed. |
| Accessibility | Target 4.5 to 1 contrast for regular text and 3 to 1 for essential non-text controls. Pair color with text, shape or a check. Test UI scaling at 100%, 125%, 150% and 200%. |

## Godot handoff

1. Extract a shared Theme and reusable tool, numeric field, checkbox, segmented choice and preview-action components from [editor.gd](../godot/editor.gd). Keep interaction and drawing logic in [workspace.gd](../godot/workspace.gd).
2. Build the frame and persistent dock with the existing actions first. Add peak preservation only when the generator can guarantee it. Do not ship a decorative switch.
3. Apply the components to New Map, Select, Atlas, Layers and Export. Test long names, empty libraries, hidden layers, a failed save and keyboard-only use.
4. Capture the two reference sizes and the minimum window. Compare the same project, tool and zoom against the mockups. Measure whether users can find a symbol, compare a range and restore a collapsed dock without help.

For Figma, import the SVGs separately. Inter and Cinzel should be available locally for consistent text metrics. Use the PNGs as the visual references if another editor handles embedded fonts or clipped stamp images differently. The SVGs were rendered locally in Edge. Figma import has not been tested.
