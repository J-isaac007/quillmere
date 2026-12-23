# Quillmere feature roadmap

**Product goal** — A first-time mapmaker can turn a sketch into a shareable fantasy map in ten minutes. An experienced cartographer can revise any detail without sacrificing the rest of the illustration.

**Status** — 0.4 is in development. The Windows build includes layer management, multi-object editing, selective terrain previews and regeneration of saved groups in the existing dark editor. The 0.3 build remains available separately. Later milestones are proposals.

## Release sequence

| Version | What the mapmaker gains | Status |
| --- | --- | --- |
| 0.3 | Sketch a range and get a coordinated terrain preview | Available |
| 0.4 | Keep selected features and regenerate the rest | In progress |
| 0.5 | Start from a custom sheet, a generated world or an imported coastline | Planned |
| 0.6 | Shape elevation, drainage, climate and vegetation | Planned |
| 0.7 | Create an illustration style and bring in original art | Planned |
| 0.8 | Connect places, roads, borders, names and lore | Planned |
| 0.9 | Measure journeys, lay out a map and share different editions | Planned |
| 1.0 | Rely on the editor for large projects and recover work safely | Release target |
| Later | Link world and regional views, track history and campaign changes | Exploratory |

The design rule for assisted drawing is to make the result visible before committing, let the artist choose which suggestions to use, group the change into one undo step and preserve manual edits. Core drawing, saving and exporting should work offline without an account.

## 0.3 · Baseline Windows prototype

| Area | Available today |
| --- | --- |
| Starting a map | Editable Elden Isles example, seeded island and archipelago previews, variation control, blank ocean, project naming and renaming |
| Land and sea | Adjustable Raise and Lower brushes, irregular coasts, island and lake carving, automatic ink outlines, paper grain, shallows and procedural land colors |
| Mountains | Drag a ridge, adjust peak size, preview counts, reroll the layout, toggle foothills, rivers, forests and passes independently, apply or discard |
| Forests | Mixed woodland, evergreen and broadleaf brushes with diameter, density, variable sizes and approximate clearance around water, routes, names and objects |
| Water and travel | Freehand rivers, dashed roads, dotted trails, solid lines, width control, movable lines, editable bends and optional bridges at river crossings |
| Illustration | 16 built-in stamps, category filters, search, single and repeated placement, selection, movement, resizing, erasing and a compass toggle |
| Names and atlas | Place, region, italic and sea lettering, rotation, size, attached names, searchable notes and navigation to named locations |
| Editing | Zoom, pan, fit, tool shortcuts, collapsible inspector, five visibility categories, grouped undo and redo |
| Files and sharing | Editable v1 `.quill` projects, one automatic local draft, staged writes and visible-layer PNG export at 1400 × 1050 or 2800 × 2100. Notes, guides and pending previews stay out of images. |

**Limits today** — One sheet shape and visual theme. Rivers use distance to water and map edges. A pass is a dotted trail through a reserved gap. Once applied, the generated marks are independent. Moving a mountain, town or road does not rearrange its neighbors. There is no native Wonderdraft project importer.

Try [The Stormspine](examples/Stormspine.quill) or inspect the [range preview](examples/Range-preview.png).

## 0.4 · Make corrections easier

**Stable identities and persistent terrain** — Every item and land stroke has a saved ID. New ranges and forest strokes keep the original input, generator version, seeds, settings, variation history and object membership. The [terrain group inspector](examples/Terrain-groups.png) supports renaming, selecting members by category, tracking edits and detaching objects. Legacy maps acquire IDs in memory. Saving over a legacy map creates a verified backup, and the staged file must reopen before replacement.

**Layer management** — The [layer manager](examples/Layer-manager.png) adds custom drawing layers, nested folders, visibility, locking, opacity, order, solo view, drawing destinations and selection transfers. Older v1 maps use their original five layers. The terrain mask stays on Land, and the compass remains an independent overlay.

**Selection and batch editing** — The [Select inspector](examples/Multiple-selection.png) now supports rectangle and lasso selection, adding and subtracting, type filters and selecting all visible matches. Move, nudge, duplicate, copy, paste, delete, align, scale, rotate, mirror, group, ungroup or change stacking order within a layer. Selection stays out of exports. Saved groups and symbol transforms use optional v1 fields.

**Selection and correction** — Recall the last drawing stroke with Ctrl Shift A. Click again or use N and Shift N to cycle through overlapping objects in layer order. The eraser has an independent type filter. Hidden and locked artwork stays protected.

**Building anchors and depth** — [Place buildings](examples/Symbol-anchors.png) by their base or center. Change anchors individually or in a batch, align foundations and resize around the anchor. [Automatic depth sorting](examples/Building-depth.png) draws lower anchors in front on the same layer. Front and back overrides, picking and PNG exports use the same order. Existing maps keep manual stacking by default.

**First development build** — Keep the original dark workspace. In the [Range inspector](examples/Range-variation.png), reroll forests or foothills independently, or keep peaks and passes while regenerating the surrounding terrain. Swap the last two previews or compare either with the underlying map. The inspector retains excluded counts and has a restore button when hidden.

**After placement** — The [regeneration preview](examples/Regeneration.png) varies linked mountain ranges and forest strokes. Select a group, category or subset. Pin features, river sources or outlets. The preview highlights changes and counts skipped objects. Hand edits, pins, detached objects and hidden or locked layers stay intact. Apply creates one undo step.

**Terrain controls** — Drag, add or remove [ridge handles](examples/Ridge-edit.png). [Paint a mask](examples/Painted-mask.png) to restrict changes and erase pockets to protect them. Add independent spacing around symbols, routes, labels and shores. These settings persist with each group and share the regeneration undo step. Current variations keep the existing member count. The [design studies](design/README.md) are archived references.

### Usability goals within the existing editor

| Work | What changes for the artist |
| --- | --- |
| Workspace | Keep the left tool strip and right inspector. Keep the map stable when switching between tool settings, layers and atlas. Restore a hidden inspector with an on-screen control or Tab. |
| Visual hierarchy | Keep the illustration on the map. Use a compact wordmark, one readable interface typeface, aligned values, consistent icon weights and one prominent action per state. |
| Drawing feedback | Distinguish sketching, previewing and committed changes. Show what is included, preserve counts for hidden suggestions, explain unavailable results, and make the original map easy to compare. |
| Symbol picker | Label the artwork, keep search and category filters visible, show selection without relying on color, and separate stamp placement from brush settings. |
| Shared controls | Set up a reusable Godot theme and components for tool buttons, numeric inputs, sliders, menus, dialogs, focus indicators, disabled states and errors. Apply them to New Map, selection, Atlas, Layers and Export. |
| Small windows and accessibility | Check the existing minimum window and laptop sizes, high-DPI scaling, keyboard operation and contrast in this release. Keep active actions reachable as the inspector scrolls. |

**Design check** — Starting from a new map, find Range, preview a ridge, exclude forests, compare with the original, apply, undo and locate Layers without a walkthrough. With the inspector collapsed, restore it without knowing a shortcut. Repeat at laptop size with keyboard navigation.

### Second pass · Editing tools

| Order | Feature | Expected behavior |
| --- | --- | --- |
| 1 | Selection and correction | Rectangle and lasso selection, Shift to add, subtract from selection, select by type or last stroke, type-filtered eraser, click through overlapping objects |
| 2 | Batch editing | Move, duplicate, copy, paste, delete, nudge, align, group, ungroup, scale, rotate, mirror and reorder selected objects. Support building anchors and depth sorting. |
| 3 | Layer management | Named layers and folders, visibility, locking, opacity, stacking order, solo view, move selection between layers and restore previous visibility |
| 4 | Safer project upgrades | Stable object IDs, generation group IDs, saved seeds and settings, v1 reader, backup before conversion and reopen verification |
| 5 | Selective regeneration | Edit the ridge spine, lock individual peaks, sources, outlets and passes, regenerate one category or a painted area, preserve handmade edits and detach objects from the generator |
| 6 | Better feedback | Show the affected area and counts, explain skipped suggestions, flag hidden-layer changes, adjustable spacing and obstacle margins, compare variations, cancel without touching the project |

**Release check** — Pin one pass and outlet, move three trees, reroll only the remaining forest, then save and reopen. Verify the pinned coordinates and hand edits. Undo and redo the regeneration as one action. Repeat on a crowded map and a narrow peninsula.

## 0.5 · World creation and coastlines

- **Canvas setup** — Custom aspect ratios, dimensions, orientation, print and screen presets, anchored resize, crop, extend and proportional scaling. Keep map coordinates independent of export resolution.
- **World generation** — Add continents, island chains, atolls and whole-world layouts. Expose seed, sea level, land coverage, fragmentation, coast roughness, inversion and protected hand-painted regions. Preview before accepting.
- **Import and tracing** — Import heightmaps and black-and-white silhouettes. Preview threshold, inversion, placement and aspect ratio. Add movable, scalable, translucent and lockable reference layers with independent export visibility.
- **Land editing** — Precision and rough brushes, quick raise/lower reversal, brush size shortcuts, fill, polygon selection, smoothing, copy, move, resize and mirror land. Choose whether nearby symbols and paths move with it.
- **Sea treatment** — Independent sea colors, shallow-water width, coast ink, contour waves, hatching, texture strength and vignette.

**Release check** — Trace a paper sketch, generate islands around a protected bay, resize the sheet and export a clean coastline without the reference.

## 0.6 · Elevation, water and biomes

- **Elevation** — Editable height field, mountain and valley profiles, sculpt, flatten and smooth brushes, ridge and basin overlays, contours, heightmap import and export.
- **Rivers and lakes** — Suggest downhill routes using elevation, tributary joins, watersheds, headwater taper, variable widths, lake basins, lake outlets, waterfalls and deltas. Keep manual routes available for fantasy geography.
- **Climate suggestions** — Use altitude, latitude, prevailing winds and distance from water to suggest temperature, moisture, snow lines and rain shadows. Preview the reasons behind a suggestion.
- **Biome painting** — Grassland, deciduous and evergreen forest, jungle, tundra, desert, marsh, rock and snow. Include land-clipped color, texture blending, opacity, sampling, fill and palette brushes.
- **Vegetation** — Mixed species, clustered growth, treelines, clearings, density falloff and adjustable setbacks from roads, rivers, settlements and labels. Regenerate vegetation independently of geography.

**Release check** — Raise a ridge, inspect its drainage and dry side, redirect a tributary, paint an intentionally unusual forest and regenerate adjacent terrain. The manual forest and pinned outlet survive.

## 0.7 · Artwork, brushes and themes

- **Built-in art** — Expand original mountains, hills, vegetation, towns, cities, castles, ruins, caves, bridges, ships, sea creatures, landmarks, heraldry and decorative elements.
- **Custom asset library** — Import user-supplied PNG symbols, grouped variations, brushes, path patterns, textures, borders and fonts. Provide pack previews, search, tags, favorites, recent items, attribution and missing-file relinking.
- **Brush controls** — Single, continuous and spray modes, spacing, scatter, size and rotation ranges, mirroring, weighted variants, pressure controls and saved presets.
- **Symbol styling** — Batch tinting, palette matching, opacity, outlines, shadows, rotation and mirroring with fixed ground anchors where needed.
- **Themes** — Parchment, monochrome ink, watercolor and political presets. Save and share combinations of paper, ink, land, sea, lettering and symbol palettes. Apply only the parts the artist chooses.

**Release check** — Import an original building set, paint a town, restyle the map without moving anything, relocate the asset folder and relink it without losing placements.

## 0.8 · Settlements, routes, territories and atlas

- **Settlements** — Village, town, city, capital, port and fort presets. Suggest sites near crossings, fresh water, harbors and passes. Let the artist choose the site and override the suggestion.
- **Living roads** — Snap endpoints to places, route around steep slopes and water, offer roads, trails, ferries, sea lanes, bridges and fords, support patterns and angle snapping. Preview what moves when a linked town changes location.
- **Territories** — Political, cultural and regional polygons with translucent fills, border patterns, disputed areas, enclaves, shared boundaries and snapping to coasts, rivers and ridges. Support area measurement once scale is calibrated.
- **Typography** — Multiline text, letter spacing, outlines, glow, curved labels, automatic placement alternatives, collision warnings, leader lines, manual pins and styles by feature type.
- **Names** — Editable naming lists, region-specific conventions, local procedural suggestions, duplicate warnings and names that stay fixed once accepted.
- **World atlas** — Linked entries for places, factions, characters and events. Tags, filters, backlinks, map navigation, public descriptions, private notes and references to other entries.

**Release check** — Relocate a capital, preview its road and bridge changes, preserve a pinned bend, redraw one shared national border and verify the labels and linked atlas entries.

## 0.9 · Measuring, presenting and sharing

- **Scale and travel** — Set a known distance, choose metric, imperial or fictional units, measure multi-segment routes and areas, calculate travel time from a chosen pace and terrain costs.
- **Grids** — Square and flat- or point-topped hex grids, numbering, offset, color, opacity, snapping and independent export visibility.
- **Presentation** — Movable compass roses, wind lines, frames, titles, banners, scale bars, inset maps, margins and a legend based on visible symbols.
- **Author and player views** — Named visibility presets, secret locations, discovered areas, fog of war and a player preview that checks for visible private names and markers.
- **Export** — PNG and JPEG, transparent layers, aligned image planes, land masks and heightmaps. Add custom dimensions, tiled large images, paper size, DPI, print margins, PDF output and memory estimates.
- **Tabletop handoff** — Grid-aligned images, pixels-per-cell settings and separate map and overlay files. Validate each target application before claiming direct integration.

**Release check** — Calibrate a 50 km segment, measure a two-leg journey, export a numbered hex map and a grid-free player map. Confirm a secret town, its name and all private notes are absent from the player output.

## 1.0 · Reliable desktop release

- **Project safety** — Recent projects, manual checkpoints, rotating autosaves, crash recovery, version migration tests, missing-asset diagnostics and portable project bundles for redistributable assets.
- **Performance** — Profile large forests, long paths, dense labels, deep undo history and large exports. Test 1,000 and 10,000 objects and cases near project limits. Show a warning before exceeding capacity and let users cancel long operations.
- **Usability** — First-map walkthrough, example projects, contextual help and remappable shortcuts. Repeat the 0.4 keyboard, contrast and scaling checks across the full editor. Test tablet input and longer translated labels.
- **Distribution** — Signed Windows installer and portable build, clean upgrade path, release notes, offline documentation, license and attribution review. Evaluate macOS and Linux separately on real hardware.

**Release check** — Verify that older projects reopen, interrupted saves recover and missing art can be restored. On a recorded reference machine, target brush feedback under 50 ms with 10,000 symbols. Run a five-person first-use pilot with a target of four finished handouts in ten minutes and zero accidental private disclosures. These are targets, not measured results.

## After 1.0 · Exploratory features

| Direction | What it could enable | Dependency |
| --- | --- | --- |
| Linked regional maps | Select part of a continent, create a detailed regional map and keep shared town names and positions synchronized while preserving local notes | Stable IDs, coordinate transforms and conflict resolution |
| Historical maps | Compare borders, roads, settlements and place names across eras | Versioned object changes and snapshots |
| Campaign play | Session journals, discovery history, progressive reveals, printable handouts and a separate presentation window | Tested player visibility and export rules |
| Trade and travel | Trade corridors, travel-time overlays, seasonal route closures and journey planning | Calibrated scale and connected routes |
| Extensibility | Documented pack format, optional plugins, vector interchange and tested virtual tabletop adapters | Stable file schema and permissions model |
| Additional platforms | Native macOS and Linux builds, more tablet configurations and translated interfaces | Device testing, packaging and support capacity |

Cloud accounts, multiplayer collaboration, generative image services and direct opening of proprietary Wonderdraft files are outside the proposed 1.0 scope. The benchmark is the user's ability to create, correct and share an original map.

## How we will evaluate the roadmap

Use one repeatable task throughout development. Draw a coastal valley, connect two towns across a river, add a mountain pass and forest, hide a secret location, then export a player handout. Ask for a revision after export. Measure time to the first map, time to the correction, unintended changes, undo success and any disclosure of hidden content. Use those observations to reorder later milestones.

Related material includes the [current user guide](README.md), [implementation and acceptance notes](PLAN.md), [Godot build guide](GODOT.md) and [Wonderdraft comparison](reports/Wonderdraft%20features%20and%20Quillmere%20roadmap.md).
