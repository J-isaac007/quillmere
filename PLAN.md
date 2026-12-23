# Quillmere product plan

The [feature roadmap](ROADMAP.md) gives the current proposed release order. The priority numbers below track individual design problems and their acceptance checks.

## The first ten minutes

A writer has a sketch of a coastal valley and a session tonight. They paint the peninsula, drag a river from a mountain to the sea, place two towns and connect them. A bridge appears at the crossing. One sweep plants a forest, leaving the road readable. They name the towns, add a secret in the atlas and export a clean handout.

Our bet is that an artist should decide **where things belong**. Quillmere should handle repetitive marks, spacing, crossings and legibility. Every helper must be optional, previewable where practical, reversible in one undo, and leave ordinary editable map objects. All core tools should work offline.

**The 0.3 baseline** includes the first three priorities below, a seeded starter map generator, mountain range previews, river and path bend editing and a first implementation of guided drainage. The [Wonderdraft comparison and prioritized roadmap](reports/Wonderdraft%20features%20and%20Quillmere%20roadmap.md) covers 21 workflows. Forest clearance is approximate. Bridges are placed when drawing a road across an existing river. Regenerating a group is an explicit action. Road and bridge links remain planned.

## First 0.4 milestone · Selective terrain previews

Keep the existing dark editor. The development build supports forest-only and foothill-only variations, fixed peaks and passes, two-way preview swapping and original-map comparison. These changes stay outside project history until Apply. Rectangle and lasso selection, type filters and batch editing let artists isolate a grove and move it as a group.

## Layer management

Artists can move the grove onto a custom layer, place it in a landscape folder and lock the folder while working on towns. Layer order controls both painting and picking. The PNG renderer uses the same visibility and opacity settings as the editor. Project files retain the original item types and store layer metadata separately.

## Mountain range milestone

The user draws one ridge. The editor places peaks, suggests foothills and trees, routes water toward a bank, a river or a sheet edge, and reserves low gaps for passes. The pending result stays outside the document. Turning individual categories off and on preserves the other objects. Applying creates editable marks in one undo action. The v1 file stores both the artwork and a terrain group keyed by stable IDs. A forest brush stroke gets its own group. Reopening displays saved artwork directly.

The next usability test should ask the artist to keep the peaks, change one river outlet, move a pass and remove a patch of trees. Measure time, accidental selections and how often the user redraws a whole range. The Select inspector supports pinning the preferred outlet and regenerating the rest of the group while preserving hand edits. Test whether artists can discover the selection scope and compare proposals before applying. A real elevation model is still an open design choice.

## Priorities and acceptance checks

| Order | User problem | Proposed behavior | How we know it helps |
| --- | --- | --- | --- |
| 1 · Godot foundation | Changing editors could lose work | Read and write v1 projects. Preserve seeds, coordinates, layers, notes and unknown fields. Keep the old build available during migration. | Open the old sample, edit, save and reopen in both apps. Compare feature locations, then check an image export. |
| 2 · Forest brush | Stamping hundreds of trees takes too long | Sweep an area with mixed trees. Vary size and density, keep trees on land, leave space around roads, rivers, labels and landmarks. | One stroke over a shoreline and road creates a natural gap. Undo removes the whole stroke. A single tree can still be moved. |
| 3 · Bridge placement | Small crossings are easy to overlook | On finishing a road, place one bridge at each river crossing. Suppress duplicates near existing bridges. Allow fords by turning the helper off. | Draw a winding road across two rivers, undo once, then repeat with bridges disabled. |
| 4 · Label placement | Moving a town makes its name collide with nearby art | Preview three ranked placements based on overlapping names, landmarks and shorelines. Drag to pin a preferred placement. | Move a town between two forests. Its name stays readable and a manual pin stays put. |
| 5 · Guided rivers | A smooth, plausible river is hard to draw freehand | The range tool now proposes drainage and lets users edit bends after applying. Next let the artist pin a source or outlet during preview. | Reach the chosen outlet without crossing open sea. The user can still deliberately draw an impossible river. |
| 6 · Living roads | Moving towns leaves roads and bridges behind | Opt in to endpoint links, preview rerouting around water and steep terrain, preserve manually pinned bends and bridges. | Move a linked town. The road follows, and a single undo restores the route, town and crossings. |
| 7 · Shareable worlds | Rebuilding player and author maps causes mistakes | Save named visibility presets and mark places as undiscovered. Show a player preview before export. | A private landmark, its name and its notes are absent from a player PNG, while the project retains them. |

## What to ship and when

- **First usable Windows build** covers priorities 1–3. Keep the canvas at 1400 × 1050 map units, 16 existing stamps and a 2× PNG. Do not add an account requirement, cloud storage or text generation.
- **Usability pass** starts with five new users. Give each the valley task above without a tutorial. Target four completing a handout in ten minutes. Record time to first island, unintended marks, manual corrections per automatic action and whether people can find undo. Compare a second map with assistance disabled, alternating which version people use first. These are proposed targets, not measured results.
- **Next build** prioritizes the most frequent correction. Check whether the new per-group margins reduce manual cleanup on dense maps. Start label placement with a deterministic overlap score.
- **Connected editing** can now use persistent object IDs, group membership and recorded manual edits. Saved pins and selective regeneration work after placement. Ridge handles, painted regeneration masks and obstacle spacing are stored per group. Endpoint references between objects remain planned. Keep the original v1 file until the converted file reopens successfully.
- **Release gate** requires migration fixtures from real maps, keyboard and high-DPI checks, autosave recovery after forced exit, a 10,000-symbol stress map, verified font and icon notices, an installer and signing. Target smooth panning and a brush response below 50 ms on the recorded test machine. Measure before choosing an optimization.

## Engineering decisions

Godot Controls own the desktop interface. Map coordinates stay independent of zoom. One drawing implementation serves both the viewport and PNG output. A CPU land mask is shared by rendering and placement so a coast has one definition. The shader handles paper, water and ink. A gesture groups all generated edits into one history entry. The atlas reads names and notes directly from items so there is no second location database to synchronize.

Use plain GDScript first. If profiling shows slow brush queries, index roads and landmarks in spatial cells. If history dominates memory, replace full snapshots with reversible per-stroke changes. Keep both changes behind the existing document tests. The legacy editor is a compatibility reference until the first release gate passes.
