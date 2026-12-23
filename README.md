# Quillmere

Quillmere is an offline fantasy map editor for Windows, built in Godot 4.8 with GDScript. A named symbol or label doubles as an atlas entry. Moving it carries its notes with it. Searching the atlas finds words in both names and notes.

[Feature roadmap](ROADMAP.md) · [Range preview](examples/Range-variation.png) · [Product plan](PLAN.md) · [Wonderdraft comparison](reports/Wonderdraft%20features%20and%20Quillmere%20roadmap.md) · [Godot project](godot/project.godot) · [Build and test instructions](GODOT.md)

## Open the editor

Launch [Quillmere 0.4 for Windows](dist/Godot/Quillmere-0.4-dev.exe) after building locally, or run [godot/project.godot](godot/project.godot) in Godot. This unsigned development build uses the same local draft as 0.3. Save a project copy before switching builds. The previous executable stays at `dist/Godot/Quillmere.exe` if installed.

**Moving from the original app** — Open the [Electron version](dist/Quillmere/Quillmere.exe) and click **Save** to write a `.quill` file. In Godot, click the map title and choose **Open project**. Save a separate copy until you have reviewed the result. The editors use separate local drafts. Project data transfers between them, though paper texture, coast shading and text metrics can differ.

The first launch opens **The Elden Isles**. Click **Atlas**, search for “salt” and choose Westhaven. Edit the town's history, drag the village to another part of the coast, then press **F** to see the whole map.

## Revisit generated terrain

Try [The Stormspine with terrain links](examples/Stormspine-linked.quill). Open it from the map title menu, press **V** and choose **Mountain range 1**. Use **Select part of range** to select the forest. Nudge it with the arrow keys, save a copy and reopen it to see the edited count.

Apply a mountain range or draw a forest stroke. Press **V** and click empty space to see **Terrain groups** in the Select inspector. Choose a group, or click one of its objects on the map. [View the terrain group inspector](examples/Terrain-groups.png).

- Click the pencil to rename the group. **Select group** selects its visible, unlocked objects. For a range, **Select part of range** selects just the peaks, foothills, forests, rivers or passes.
- The inspector shows the original seed and size, the number of selected members and how many have been edited. Moving or changing a member preserves its link. A manual **Ctrl G** group is separate and can span several terrain groups.
- **Detach** keeps the artwork and removes the selected objects from the terrain group. Deleting or detaching its last member removes the group. **Ctrl Z** restores the links. Duplicates and pasted copies start as independent objects with fresh IDs.
- The saved group records the original stroke, generator version, seed, settings and pre-placement variations. The map stores the latest accepted artwork, including pins and hand edits.

### Regenerate a placed range or forest

1. Select a feature in a linked group and click **Pin** to keep it in place during regeneration. For a single river, **Pin source** and **Pin outlet** work independently. You can also select several group members and pin them together.
2. Click **Regenerate…** in Select. Choose the whole group, one category such as **Forests only**, or **Selection only** for a rectangle or lasso within the group. A subset of several members defaults to the selection. [View the regeneration preview](examples/Regeneration.png).
3. Click **New variation** to try again. Turn on **Highlight changes** to locate the affected marks. Hold **C** to compare their old positions. You can still pan and zoom. Saving and exporting use the last applied map.
4. Click **Apply changes** or press **Enter**. **Ctrl Z** undoes the entire variation. **Esc** discards the preview.

Pinning leaves hand editing available. Moving, renaming, annotating or reshaping a generated object protects it automatically, even after you unpin it. Regeneration skips hidden and locked artwork and leaves a feature in place if it cannot find a clear alternative. The group keeps its object IDs and count. Deleted or detached members stay out of later variations.

### Reshape a ridge or regenerate a painted area

Open **Regenerate…** for a linked range or forest. Try the [Stormspine project](examples/Stormspine-linked.quill) with **Whole range** selected.

- **[Spine](examples/Ridge-edit.png)** is available for ranges. Drag a handle, double-click the line to add a bend or right-click a handle to remove it. Release to preview the change. **Reset spine** restores the shape from when you opened the preview. The map keeps the original freehand stroke.
- **[Mask](examples/Painted-mask.png)** restricts the current scope. Choose a brush size, then paint the area in teal. Right-drag or choose **Erase** to cut holes. **Clear** removes the restriction. A symbol can move only if its old and new centers are inside. Both the original and proposed routes must fit inside the mask for a pass or river to change.
- **[Obstacle spacing](examples/Obstacle-spacing.png)** adds up to 40 map pixels of clearance independently around symbols, roads and rivers, labels, and the shoreline. Try increasing the road gap with **Forests only** selected. Existing objects stay put when there is no clear alternative. **Reset spacing** restores the generator defaults.

Hold **Space** and drag to pan while editing, or switch to **Pan** to hide the guides. The mask still applies when hidden. Adjustments keep the same random seed until you click **New variation**. **Apply changes** saves the artwork and controls together. If only settings changed, use **Save settings**. Each group remembers its own settings after reopening. **Esc** discards all preview edits.

### Opening older projects

Existing v1 maps receive stable object IDs in memory. Opening a file leaves it untouched. The first time you overwrite a file containing objects without IDs, Quillmere keeps the original alongside it as `filename.quill.pre-ids.bak`. Later backups receive a numbered suffix. To restore one, copy the backup to a new file ending in `.quill`. Saving under a new name leaves the old project untouched.

Old maps lack the original generation records, so previously placed mountains and trees remain ordinary objects. Earlier editors can read the artwork but do not maintain the new generation links. Keep an unmodified copy when working across versions.

## Organize the map with layers

Open **Layers → Manage** in the right sidebar. [See the layer manager](examples/Layer-manager.png). The list runs from front to back. The topmost unlocked mark under the pointer wins when two objects overlap.

1. Choose **Layer** to create a named layer. Use **Draw on** to send new stamps, forests, paths, rivers, labels and range proposals there. **By tool type** resumes the built-in destinations. The land brush always paints the shared Land mask.
2. To reorganize existing objects, select them with **V**, open **Manage**, select a custom layer and click **Move here**. Select a built-in object layer and choose **Reset by type** to return each selected object to its original category.
3. Create a **Folder**, then select a layer and set its **Folder** menu. Folders can nest. The up and down arrows reorder siblings, including entire folders. The pencil renames the selected row. Removing a folder keeps its children. Only empty custom layers can be removed.
4. Use the eye to hide a layer or folder and the padlock to protect its artwork. Locked objects remain visible and export normally. Hidden, fully transparent and locked objects are skipped by selection and erasing. A folder lock protects every descendant.
5. Drag **Opacity** to fade a layer. Folder percentages multiply into each child, so a 50% folder containing an 80% layer displays that layer at 40%. **Solo** isolates a layer or folder. **End solo** restores the visibility settings. PNG export uses the current view, including solo isolation.

Layer names, order, folders, locks, opacity, solo state and object assignments are stored in the project. The drawing destination is a workspace setting. Use the current Godot build to preserve the intended appearance. Earlier editors understand the underlying v1 objects but ignore the extended layer controls.

## Place buildings and sort overlapping symbols

Press **S** for [Symbols](examples/Symbol-anchors.png). The small gold ring marks where your stamp will land. **Anchor → Auto** puts the bottom center of castles, villages, towers, ruins, lighthouses and windmills on the cursor. Other stamps use their center. Choose **Center** or **Base** to override the default, including when stamping repeatedly.

Press **V** and [select a building](examples/Building-depth.png) to change its anchor without moving it. Resizing a tower anchored at its base keeps its foot in place. With several buildings selected, choose **Base** and **Align row** to put their foundations on the same line.

**Auto depth sorting** draws lower anchors in front of higher ones on the same layer. Ties keep the project’s stacking order. New maps enable it on Symbols. Existing maps and new custom layers keep manual order until you enable it. Toggle sorting in **Symbols** for the current drawing destination or in **Layers → Manage** for a specific layer.

Use **To front** or **To back** to override automatic sorting for selected symbols. **Clear depth override** returns them to automatic order. Layer order always takes precedence. Anchor guides stay out of PNG exports.

## Select and edit multiple objects in 0.4

Press **V** and choose **Rectangle** or **Lasso**. Drag from empty space, or hold **Ctrl** to start over artwork. The lasso closes when you release. Include each symbol’s anchor or the center of a label. Crossing a road or river selects the entire line. Land strokes and the compass stay outside the selection.

Use the type menu to narrow the set. For example, choose **Trees** and lasso a grove to move it without disturbing nearby buildings. **All** selects every visible match on the sheet. Gold dots mark selected objects, and highlighted lines show selected routes. [View the batch editor](examples/Multiple-selection.png).

| Action | Shortcut |
| --- | --- |
| Add or subtract objects by clicking or dragging | Shift or Alt |
| Select all visible matches | Ctrl A |
| Select the last drawing stroke | Ctrl Shift A |
| Cycle through overlaps in Select | Click again, N or Shift N |
| Move the set | Drag a selected object |
| Nudge 1 or 10 map pixels | Arrows or Shift + arrows |
| Copy and paste within this running editor | Ctrl C and Ctrl V |
| Duplicate with an offset | Ctrl D |
| Group or ungroup | Ctrl G or Ctrl Shift G |
| Delete selected objects | Delete |
| Cancel a drag or clear the selection | Esc |

The inspector also scales, rotates, mirrors, aligns and reorders the set. Front and back apply within each drawing layer. Mirroring keeps text readable. Each edit takes one undo step. Use **All objects** with all layers visible to edit an entire group. Hidden and filtered members stay put. Groups and symbol transforms are saved in the project. Older versions can open the map but ignore the new group and stamp transform fields.

### Correct a stroke or pick through a stack

- **Last stroke** recalls the most recent action that created map objects in this session. Use **Ctrl Shift A** directly after drawing, or choose a type in **Select** and click **Last stroke**. A forest sweep, repeated symbol brush, applied range, road with automatic bridges, river or label counts as one action. Moving or reordering objects keeps them linked to that stroke. Erasing, pasting and duplicating don't replace it. Undo and redo restore the previous stroke. Opening a project starts fresh.
- **[Overlapping objects](examples/Overlap-selection.png)** appear in front-to-back order. Click the same spot again or use **Next** in Select. **N** advances and **Shift N** goes back. Drag from the same point to move the selected object underneath. A manual group counts as one stop.
- Press **E** and set **[Erase only](examples/Filtered-eraser.png)** to all objects, symbols, trees, mountains and hills, labels, paths or rivers. The eraser has its own filter. **Symbols** includes all stamps. **Labels** targets independent text. For example, choose **Trees** to remove a grove under a castle while keeping the castle. **Ctrl Z** restores the whole eraser stroke.

These tools skip hidden, fully transparent and locked artwork. Land and the compass remain outside object selection. Use **Land → Lower land** to carve coastlines.

## Try selective terrain generation in 0.4

Press **M** and draw a ridge across open land. Set **Vary** to **Forests only** and click **New variation**. The trees change while every river, pass, peak and foothill stays in place. **Foothills only** keeps the forests fixed instead. **Keep peaks & passes** replaces the rivers, foothills and trees. **Whole range** rerolls everything along the stroke.

Click **Swap** to switch between the last two proposals. Hold **C** or click **Original** to compare with the underlying map. Return to **Preview** to apply it. Changing peak size rebuilds the entire proposal and clears the swap history. Excluded groups keep their positions reserved so you can restore them without collisions.

Applying a range creates individually editable objects in a persistent terrain group. Switch to **Select** to regenerate it later.

## Draw a mountain range

1. Choose **New map** from the map title menu. Keep **Island**, choose **Archipelago**, or start with **Blank ocean** and paint land. Reuse an island seed to get the same coastline in this build.
2. Press **M** and drag a ridge across open land. Try a stroke about half the width of the island. Adjust **Peak size** or choose **New variation** to reroll the preview.
3. Toggle **Foothills**, **Rivers**, **Forests** and **Passes**. Each switch filters the same proposal, preserving the positions of the other features. Short or crowded strokes may leave some counts at zero. Passes appear as dotted trails.
4. Press **Enter** to place the range or **Esc** to discard it. Drawing again or changing tools discards the previous preview. Only applied features appear in saved projects and exported images. Show and unlock the layers needed by the proposal before applying. **Ctrl Z** removes the whole range in one step.
5. Press **V** and select a river or pass. Turn on **Edit bends** to drag handles, double-click a segment to insert a point or right-click a handle to remove one. Zoom in to separate nearby handles. Turn off **Edit bends** to move the whole line.

The generator uses map geometry and distance to open water, river lines and sheet edges. It doesn't calculate elevation or simulate rainfall. Passes reserve gaps between peaks, so a gap may remain after turning the dotted trail off. Editing one applied feature leaves its neighbors in place.

Open [The Stormspine](examples/Stormspine.quill) from **Open project** to explore the result or [view the exported map](examples/Stormspine.png).

## Draw a new world

1. Use **Save** to keep a copy of your current project. Open the map title menu and choose **New map**. For manual drawing choose **Blank ocean**.
2. Drag with **Land → Raise** to paint an island. Switch to **Lower** to carve lakes and bays. Release the mouse to let the shoreline render.
3. Draw waterways with **Rivers** and then roads with **Paths**. Leave **Add bridges at rivers** on to stamp bridges at crossings. Switch it off for a ford. Bridges are individual symbols. Moving a road later leaves its bridges in place.
4. Press **B** for **Forest**. Set the mix, density and brush diameter. Sweep across a shoreline or road and see where the brush leaves gaps. It considers existing terrain, paths, waterways, names and symbols, including hidden objects. Press **Ctrl Z** once to remove the entire stroke. Use **Symbols** for exact placement or enable **Repeat while dragging** for an unrestricted brush.
5. Pick **Select** and click a symbol to name it, resize it or add notes. **Labels** adds independent lettering for regions, seas and other features. Click empty space with Select to change compass visibility.
6. Toggle layers to control what appears on the map. **Export** writes a PNG of the entire sheet at 1400 × 1050 or 2800 × 2100. Hidden layers and atlas notes stay out of the image.

**Saved locally** refers to one automatic draft on this device. Use **Save** to write a separate editable `.quill` project. The map title menu includes **Open project** and **Load example**. Projects include all notes in plain text. Share the PNG to keep notes private. Undo history only lasts for the current session.

Hold **Space** and drag to pan. Scroll to zoom. Press **?** for shortcuts. The editor uses one landscape sheet size, one paper style, five built-in layers and 16 built-in stamps. A project supports up to 96 layer and folder entries in total.

## Original Electron version

These commands run the original editor kept for compatibility checks. For native development, open `godot/project.godot` in Godot 4.8 and press F5. The original version uses plain HTML, CSS and JavaScript. You can also open `index.html` directly in a modern desktop Chromium browser. The browser and desktop app store separate drafts.

- Install Node.js and run `npm ci`. The initial install and Electron runtime download require a connection.
- Run `npm start` for the desktop editor.
- Run `npm test` to exercise the editor in headless Edge. Set the CHANNEL environment variable to chrome to use Chrome.
- On Windows, run `npm run portable` to rebuild the app folder, then `node tests/desktop.cjs` to smoke-test the executable with an isolated profile.

The editable map model and sample world live in `world.js`. The terrain renderer in `terrain.js` derives coastlines and shallow water from land strokes. The drawing and hit testing code lives in `art.js`. The controls, atlas, history and project format live in `editor.js`.

The [symbol artwork](assets/symbols.png) was generated for this project. Its [prompt](assets/ART.md) and the licenses for the bundled fonts and Lucide icons are under `assets/`. The same sheet is embedded as a data URL in `assets/symbols.js` so a locally opened editor can export the canvas offline.
