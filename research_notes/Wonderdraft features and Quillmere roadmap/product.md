# Wonderdraft product and interoperability

## What ships, on which platforms, and under what offer?

### Takeaway
Use the packages sold by Megasploot as the commercial baseline. The public release announcement and store filenames have slightly different suffixes. [Official storefront](https://megasploot2.itch.io/wonderdraft) and [developer announcement](https://www.reddit.com/r/wonderdraft/comments/1d3n1er/wonderdraft_1182_official_released/)

### Cited Findings
- The official May 29, 2024 announcement calls 1.1.8.2 a release. Its additions include area measurement, area readouts during region creation and selection, landmass mirroring, configurable symbol mirroring and move shortcuts, three trace-image stacking positions and symbol outlines with editable color and width. It mentions fixes for preferences, symbol scale persistence and custom path caps. [Megasploot release post](https://www.reddit.com/r/wonderdraft/comments/1d3n1er/wonderdraft_1182_official_released/)
- Reviewed December 2026. Megasploot marks the tool **Released** and lists Windows x64 EXE, macOS DMG and Linux x64 DEB as 1.1.8.2b, Linux ZIP as 1.1.8.2-b and an example custom assets ZIP v2. This is the latest storefront build verified here. Do not infer a beta channel from a filename suffix. [Developer product listing](https://megasploot2.itch.io/wonderdraft) and [purchase file manifest](https://megasploot2.itch.io/wonderdraft/purchase)
- The developer sells it for US$29.99 once, advertises offline use without DRM or subscription and no additional commercial license. Polar and itch.io are purchase routes. Older Humble customers can continue via Humble or optionally obtain free access via Polar. Support channels include Discord and Reddit. [Wonderdraft product and support page](https://wonderdraft.net/)
- Published minimums are Windows 10 64-bit, macOS or Ubuntu, Core i3 at 2.2 GHz, Intel HD Graphics 5000, 2 GB RAM, 300 MB storage, mouse or tablet. Wacom and Surface Pro 4 or newer pen support are advertised with an ARM64 exception for Surface. The main website minimum-OS text omits macOS while the developer’s itch.io page explicitly lists it and a DMG. [Developer listing](https://megasploot2.itch.io/wonderdraft) and [Wonderdraft site](https://wonderdraft.net/)
- The official Pirates pack costs $4.99 and includes 140+ objects, four frames, six compass roses and tropical tree brushes. The $9.99 Fantasy Buildings pack adds 80+ building symbols across five fantasy groups. Both advertise full color, monochrome and recolorable variants. [Official packs](https://wonderdraft.net/)
- Third-party listings illustrate separate terms. Landforms offers a commercial add-on, while Steadfast Trees describes commercial use with credit. These are product-specific examples, not legal conclusions about any other pack. [Landforms listing](https://cartographyassets.com/assets/20364/landforms-pack/) and [Steadfast Trees listing](https://cartographyassets.com/assets/85284/steadfast_trees/)

### Inferences
- For Quillmere keep ordinary drawing offline. Include a pack manifest with creator, source, attribution, permitted uses and missing-file diagnostics before introducing pack sharing. Build original artwork and controls. Do not interpret an offer about end-user commercial maps as permission to redistribute a competing product's art or code.

### Gaps
- No verified complete release-by-release ledger, date or expansion of the “b” suffix, newer public beta, official end-of-development statement or confirmation of native Apple Silicon support in the reviewed primary material. Do not claim abandonment or a confirmed final build. No hands-on benchmark against a purchased copy.

## Which project, import, export, print and extension workflows matter?

### Takeaway
An editable project, a printable raster, a terrain mask and separate layers support different tasks. Third-party utilities demonstrate additional demand beyond the baseline. [Developer quick guide](https://github.com/Megasploot/Wonderdraft/wiki/Quick-Guide), [export discussion](https://www.reddit.com/r/wonderdraft/comments/hyldqt) and [unofficial extension announcement](https://www.reddit.com/r/wonderdraft/comments/1yertbs/wonderdraft_mods_some_free_ones_to_try_and_a_way/)

### Cited Findings
- Megasploot advertises map dimensions from 512 to 8192 pixels. The quick guide describes OpenGL bitmap rendering, Ctrl+N for a new themed sheet, Ctrl+S for the editable map, the Windows default folder under %AppData%/Wonderdraft/maps and Ctrl+E for display or print as JPEG or PNG. [Store](https://wonderdraft.net/) and [quick guide](https://github.com/Megasploot/Wonderdraft/wiki/Quick-Guide)
- Editable files use .wonderdraft_map. An experimental community tool exports roads, paths, labels, symbols and territories for external SVG editing and reimports changes to a separate map. It explicitly cautions users to preserve their originals. This is evidence for an interoperability use case, not native SVG support. [Miracledraft map helper](https://github.com/Glumbosch/miracledraft_map_helper)
- Ctrl+I imports a heightmap. A practitioner demonstrates PNG or JPEG input with white land and black water, preserving aspect ratio and preparing contrast externally. This reconstructs land geometry. An independent tracing workflow supports reference images above everything, beneath symbols or beneath land. [Developer shortcuts](https://github.com/Megasploot/Wonderdraft/wiki/Shortcuts), [import tutorial](https://fantasymapshop.com/wonderdraft-academy/importing-a-map/) and [developer release notes](https://www.reddit.com/r/wonderdraft/comments/1d3n1er/wonderdraft_1182_official_released/)
- Users describe normal composite, 2× upscale, terrain heightmap, separate multiplane images for compositing and optional inclusion of the tracing overlay. A campaign cartographer exported separate PNGs to hide unexplored hexes externally. A recent extension's documentation shows the same baseline modes plus the extension's own entry. [Export options](https://www.reddit.com/r/wonderdraft/comments/hyldqt), [multiplane workflow](https://www.reddit.com/r/wonderdraft/comments/ie2yaz) and [UVTT export documentation](https://knownframe.com/uvtt-export/docs/export/)
- Community descriptions of Create Detail Map select a subregion and magnification to create a separate, higher-detail map. Users recommend saving first and describe difficulty merging detail back. [Regional map workflow](https://www.reddit.com/r/wonderdraft/comments/1n1oudo), [zoomed-in maps](https://www.reddit.com/r/wonderdraft/comments/1pvlieg/zoomed_in_maps/) and [request for hex detail maps](https://github.com/Megasploot/Wonderdraft/issues/15)
- Mythkeeper is a third-party asset manager. Its listing describes ZIP installation, asset, theme and brush organization, pack metadata, filters and specialized profiles. Its historical listing should not be treated as a current compatibility guarantee. [Mythkeeper](https://cartographyassets.com/assets/4896/mythkeeper/)
- Cartouche is an unofficial mod manager. Its author’s December 7, 2026 announcement describes Universal VTT export to .dd2vtt, Advanced Layers including saved visibility presets and an early assistant integration called Worldmap MCP. Classify these separately from core Wonderdraft. [Mod announcement](https://www.reddit.com/r/wonderdraft/comments/1yertbs/wonderdraft_mods_some_free_ones_to_try_and_a_way/), [project readme](https://github.com/thekannen/cartouche) and [compatibility notes](https://knownframe.com/cartouche/docs/getting-started/)

### Inferences
- Useful near-term targets are an aspect-preserving mask importer with threshold and inversion preview, an adjustable tracing overlay, JPEG plus aligned transparent PNG planes, a terrain mask export and named player/GM presets. A print panel can show final pixel dimensions, paper size, DPI and memory estimates. For example, 8192 pixels at 300 ppi yields about 27.3 inches on a side before margins. That conversion says nothing about native print support.
- A linked regional view with explicit shared and local edits could outperform a one-way cropped copy. Prefer documented exchange formats, meaningful error messages and preserving originals over unsupported claims of full file compatibility.

### Gaps
- Direct PDF printing, vector output from the base editor, the exact current names/count of exported planes, actual maximum export dimensions on different hardware, and details of the proprietary file schema were not independently verified.

## Where is there evidence of friction?

### Takeaway
These public reports motivate specific tests. They do not establish how common a problem is, what caused it or whether Quillmere already performs better.

### Cited Findings
- One user with roughly 110,000 placed objects, mostly default symbols, reported repeated crashes while placing more after disabling custom packs. The cause was not isolated. [Largest-map crash report](https://www.reddit.com/r/wonderdraft/comments/1ra89kj/wonderdraft_keeps_crashing/)
- A returning user reported previously visible assets missing from an older map. Separately, comments on the developer’s release mention custom asset loading trouble. [Missing assets report](https://www.reddit.com/r/wonderdraft/comments/1dhh4nk) and [release discussion](https://www.reddit.com/r/wonderdraft/comments/1d3n1er/wonderdraft_1182_official_released/)
- A user reported a load screen that appeared stuck. A respondent suggested waiting on complex maps or recovering a timestamped backup. The cause and exact backup interval remain unverified. [August 2026 support discussion](https://www.reddit.com/r/wonderdraft/comments/1vp3xsu/wonderdraft_file_unable_to_open_and_program/)
- One user described manually replicating a region from a screenshot before learning about Create Detail Map. Another asked what the four export modes mean. Both are examples of discoverability friction. [Regional map discussion](https://www.reddit.com/r/wonderdraft/comments/1pvlieg/zoomed_in_maps/) and [export discussion](https://www.reddit.com/r/wonderdraft/comments/hyldqt)

### Inferences
- Mountain-generated forests can multiply item counts quickly. Show the proposed object count and preserve edits if a limit is reached. Benchmark 1k, 10k and near-limit maps, track drawing latency, memory and undo time, and reserve 100k+ as a future scale goal. Use compact generation metadata or spatial indexing if testing warrants it.
- Test reopening with missing assets, recovering after an interrupted save, canceling a long export, and a first-time user finding the correct export without a tutorial. Provide a visible progress indicator and an explicit restore path.

### Gaps
- No representative survey, reproducible cross-product performance comparison or population-level error rates were found.
