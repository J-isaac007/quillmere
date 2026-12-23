# Native editor development

Open [godot/project.godot](godot/project.godot) with the standard [Godot 4.8 stable build](https://godotengine.org/download/archive/4.8-stable/) and press F5. The project uses GDScript, native Controls and a canvas shader. There is no Node, browser or .NET requirement to run it.

## Rebuild on Windows

Run these PowerShell commands from the repository root. Set `$Godot` to the console executable if you use a different install location.

```powershell
$Godot = "$env:USERPROFILE\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
New-Item -ItemType Directory -Force .build,dist/Godot
& $Godot --headless --path godot --import
if (!(Test-Path .build/windows_release_x86_64.exe)) {
    python tests/windows-template.py
}
& $Godot --headless --path godot --export-release "Windows Desktop"
```

The export preset expects the 4.8 stable x86-64 release template under `.build/`. The optional Python helper downloads only the required member from the official multi-platform archive using HTTP range requests. You can instead copy the matching template from an installed Godot template pack. The self-contained development executable is `dist/Godot/Quillmere-0.4-dev.exe`. The 0.3 executable and the Electron build under `dist/Quillmere/` are separate.

## Verify

```powershell
& $Godot --headless --path godot --quit-after 10 --script res://tests/model_test.gd
& $Godot --headless --path godot --quit-after 10 --script res://tests/range_test.gd
& $Godot --path godot --resolution 1440x900 --quit-after 240 --script res://tests/generation_test.gd
& $Godot --path godot --resolution 1440x900 --quit-after 240 --script res://tests/regeneration_test.gd
& $Godot --path godot --resolution 1440x900 --quit-after 240 --script res://tests/terrain_controls_test.gd
& $Godot --path godot --resolution 1440x900 --quit-after 220 --script res://tests/editor_test.gd
& $Godot --path godot --resolution 1280x800 --quit-after 240 --script res://tests/selection_test.gd
& $Godot --path godot --resolution 1440x900 --quit-after 240 --script res://tests/correction_test.gd
& $Godot --path godot --resolution 1440x900 --quit-after 240 --script res://tests/depth_test.gd
& $Godot --path godot --resolution 1440x900 --quit-after 240 --script res://tests/layers_test.gd
node tests/compatibility.cjs
```

Look for a PASS line from **each** command and no script errors. The frame limit guards against a hung test. A zero exit code alone is insufficient. The graphical tests use dedicated test drafts and write screenshots, sample projects and PNGs under `.build/`. Repeat at 950x670 to check smaller windows. The last command reads the projects with the legacy JavaScript reader and checks that extended object and layer fields survive parsing. The maximum allowed difference for non-integer values is 0.00000001 map units.

## Persistent object and generation data

Every record in `items` and `terrain` carries a 32-character hexadecimal `object_id`. The numeric `id` on a symbol still selects its artwork. New IDs use random bytes independent of terrain randomness. Missing IDs in a legacy file derive from its content digest and record ordinal on initial import. Once assigned, IDs travel with objects through reordering and edits.

Optional `generation_groups` maps group IDs to generator version, kind, name, seed, input stroke, settings, category membership and edited member IDs. Range variations record the scope and seed of each pre-placement reroll in order. Forest strokes store the actual brush centers and use one local random stream. Membership uses object IDs. Manual `edit_group` and `paint_layer` values remain independent. The reader rejects duplicate identities, missing members, conflicting memberships and invalid settings.

The generation test also runs headless. It verifies legacy backup and upgrade behavior, edits, undo, redo, independent copies, layer locks, recovery of both kinds of group and deterministic replay on the original input map. The regeneration test checks the saved Stormspine group, scoped variations, protected edits and endpoints, layer locks, hidden features, save and reopen, undo, redo and a dense forest brush on narrow land. With a display it also compares PNGs before and during a highlighted preview.

Each group's optional `pins` dictionary maps object IDs to flags. A true `feature` protects the entire object. Rivers also support independent `source` and `outlet` flags. Deleting or detaching a member clears its flags. The regeneration preview works on a separate copy with the same land mask. It reserves existing object positions while sampling alternatives, keeps pass connections and avoids moving streams that feed existing crossings or receive tributaries. Applying commits the stored geometry directly and preserves the original recipe. Reopening never needs to simulate past edits.

Groups can also store three optional controls. A range's `spine` holds the edited polyline alongside its original `stroke`. A `mask` stores ordered brush paths with a diameter and an erase flag. The editor replays these into a 700 × 525 preview raster, with two map units per pixel. A `clearance` dictionary adds 0–40 map units for each of `symbols`, `routes`, `labels` and `shore`. Existing projects default to an unrestricted mask, the original stroke and zero additional clearance.

The terrain controls test exercises actual pointer events, coordinate projection, pin and edit protection, brush interpolation, erased regions, independent margins, deterministic preview changes, one-step undo, save and reopen, malformed records and forest-only groups.

The correction test covers last-stroke recall, hidden and locked layers, overlap order, dragging an underlying object, grouped marks, filtered erasing and history. The document tracks the last stroke as stable object IDs alongside each undo snapshot. Project files omit this session state.

Symbol coordinates remain the artwork center. Optional `stamp_anchor` selects a center or base pivot. The Symbols layer and custom paint layers support `auto_depth`, with ties resolved by document order. Optional `stamp_depth` overrides a symbol to the front or back. Sorting changes the render and hit-test indices while retaining the document's item order. The depth test checks placement, transforms, layer isolation, history, project round trips and exported pixels.

## Source guide

| File | Responsibility |
| --- | --- |
| `godot/editor.tscn`, `editor.gd` | Native shell, tool settings, inspector, atlas, keyboard commands, file dialogs and autosave |
| `godot/workspace.gd` | Zoom and pan, pointer gestures, brush previews and off-screen PNG export |
| `godot/stamp.gd` | Symbol dimensions, placement anchors and per-layer depth sorting |
| `godot/selection.gd` | Region queries, selection filters, in-app clipboard, persistent groups and batch transforms |
| `godot/layers.gd`, `godot/layer_panel.gd` | Layer stack validation, inherited settings, ordering, management controls and drawing destinations |
| `godot/new_map.gd`, `godot/landmasses.gd` | Seeded starter coastlines with a live preview |
| `godot/mountain_range.gd`, `godot/drainage.gd` | Sampled ridge geometry, low crossings, outward drainage, foothill and tree placement |
| `godot/document.gd` | v1 validation, save and load, undo groups, bridge intersections and forest placement |
| `godot/generation.gd` | Stable IDs, generation records, membership, edit tracking and validation |
| `godot/regeneration.gd`, `godot/regeneration_panel.gd` | Constrained terrain variations, preview, comparison and apply controls |
| `godot/terrain_controls.gd`, `godot/ridge_spine.gd`, `godot/terrain_mask.gd` | Preview gestures, ridge projection, mask drawing and containment tests |
| `godot/land.gd`, `paper.gdshader` | Seeded shoreline reconstruction, editable land mask, paper and water shading |
| `godot/illustration.gd` | Map lettering, stamps, compass, paths, picking and label bounds |
| `godot/art/`, `godot/elden.quill` | Imported assets, their licenses and the editable example document |

The Godot draft is `user://draft.quill` under `%APPDATA%\QuillmereGodot`. The editor stages file writes before replacing the destination. It preserves an unreadable startup draft by switching autosave to `recovered.quill`. Back up important maps with **Save**. The current format accepts files up to 12 MB and fewer than 50,000 items. A valid file at those limits may still be slow.

`tests/prepare-godot.cjs` was used once to bring the existing artwork and sample data into Godot. Running it again replaces the imported sources and example with the Electron originals. Ordinary builds use the checked-in Godot sources directly.
