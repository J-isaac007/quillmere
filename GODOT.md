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
& $Godot --path godot --resolution 1440x900 --quit-after 220 --script res://tests/editor_test.gd
& $Godot --path godot --resolution 1280x800 --quit-after 240 --script res://tests/selection_test.gd
& $Godot --path godot --resolution 1440x900 --quit-after 240 --script res://tests/layers_test.gd
node tests/compatibility.cjs
```

Look for a PASS line from **each** command and no script errors. The frame limit guards against a hung test. A zero exit code alone is insufficient. The graphical tests use dedicated test drafts and write screenshots, sample projects and PNGs under `.build/`. Repeat at 950x670 to check smaller windows. The last command reads the projects with the legacy JavaScript reader and checks that extended object and layer fields survive parsing. The maximum allowed difference for non-integer values is 0.00000001 map units.

## Persistent object and generation data

Every record in `items` and `terrain` carries a 32-character hexadecimal `object_id`. The numeric `id` on a symbol still selects its artwork. New IDs use random bytes independent of terrain randomness. Missing IDs in a legacy file derive from its content digest and record ordinal on initial import. Once assigned, IDs travel with objects through reordering and edits.

Optional `generation_groups` maps group IDs to generator version, kind, name, seed, input stroke, settings, category membership and edited member IDs. Range variations record the scope and seed of each reroll in order. Forest strokes store the actual brush centers and use one local random stream. Membership uses object IDs. Manual `edit_group` and `paint_layer` values remain independent. The reader rejects duplicate identities, missing members, conflicting memberships and invalid settings.

The generation test also runs headless. It verifies legacy backup and upgrade behavior, edits, undo, redo, independent copies, layer locks, recovery of both kinds of group and deterministic replay on the original input map. The interactive editor doesn't yet regenerate applied groups.

## Source guide

| File | Responsibility |
| --- | --- |
| `godot/editor.tscn`, `editor.gd` | Native shell, tool settings, inspector, atlas, keyboard commands, file dialogs and autosave |
| `godot/workspace.gd` | Zoom and pan, pointer gestures, brush previews and off-screen PNG export |
| `godot/selection.gd` | Region queries, selection filters, in-app clipboard, persistent groups and batch transforms |
| `godot/layers.gd`, `godot/layer_panel.gd` | Layer stack validation, inherited settings, ordering, management controls and drawing destinations |
| `godot/new_map.gd`, `godot/landmasses.gd` | Seeded starter coastlines with a live preview |
| `godot/mountain_range.gd`, `godot/drainage.gd` | Sampled ridge geometry, low crossings, outward drainage, foothill and tree placement |
| `godot/document.gd` | v1 validation, save and load, undo groups, bridge intersections and forest placement |
| `godot/generation.gd` | Stable IDs, generation records, membership, edit tracking and validation |
| `godot/land.gd`, `paper.gdshader` | Seeded shoreline reconstruction, editable land mask, paper and water shading |
| `godot/illustration.gd` | Map lettering, stamps, compass, paths, picking and label bounds |
| `godot/art/`, `godot/elden.quill` | Imported assets, their licenses and the editable example document |

The Godot draft is `user://draft.quill` under `%APPDATA%\QuillmereGodot`. The editor stages file writes before replacing the destination. It preserves an unreadable startup draft by switching autosave to `recovered.quill`. Back up important maps with **Save**. The current format accepts files up to 12 MB and fewer than 50,000 items. A valid file at those limits may still be slow.

`tests/prepare-godot.cjs` was used once to bring the existing artwork and sample data into Godot. Running it again replaces the imported sources and example with the Electron originals. Ordinary builds use the checked-in Godot sources directly.
