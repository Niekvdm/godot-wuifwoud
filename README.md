# Wuifwoud

A streamed forest for [Terrain3D](https://github.com/TokisanGames/Terrain3D) in Godot 4.

<!-- A hero picture goes here: the forest in the editor. -->

- Forests grown from **forest maps**: one small image per terrain region holding the forest type, density and age.
- **Forest types** in a flora profile: natural stands, planted grids, bushes and mixes, with species by elevation band.
- **Mesh trees** with their LOD chains near the camera, **impostor cards** past them, a **canopy far field** to the
  horizon.
- **Single trees and tree rows**, placed by hand or imported.
- An **import** from GeoJSON, an **Import dialog** and **paint tools** in the editor (with Terrain3D Extended).
- **Species packs** built offline, and a CC0 **starter pack** of nine species that grows out of the box.
- Trunk colliders around moving bodies, wind, gusts and vehicle push.
- The same forest on every peer of a multiplayer game, with nothing synced: which tree grows where, of which species,
  is decided from integer hashes, the same on any machine; a tree's turn and lean go through the platform's sine and
  cosine, which may round differently from one platform to another.

## Requirements

- Godot 4.8 (tested on 4.8.dev6).
- Terrain3D 1.1 (tested on 1.1.0-dev, upstream main at 188873b).
- The Forward+ renderer. Without a RenderingDevice (headless) the forest draws one MultiMesh per chunk and species.
- The native library `wuifwoud_core`, included for Linux x86_64 (glibc 2.31 or newer). For Windows and macOS, build it
  (see "Building the native library").
- Optional: [Terrain3D Extended](https://github.com/Niekvdm/godot-terrain3d-extended) 1.2 or newer, for painting,
  placing trees and the Import dialog.

## Install

1. Put this repository at `addons/wuifwoud`, as a copy or a submodule:
   `git submodule add https://github.com/Niekvdm/godot-wuifwoud.git addons/wuifwoud`.
2. Install Terrain3D first.
3. Enable **Wuifwoud** in Project Settings → Plugins, then restart the editor once to load the native library.

## Quick start

1. Add a `ForestSpawner` node to a scene that has a Terrain3D node.
2. Set its `profile_path` to a flora profile. `res://addons/wuifwoud/packs/starter/starter_flora.json` works out of the
   box (types 1 Mixed forest, 2 Conifer forest, 3 Bushland).
3. Give the terrain forest maps: run the import (below), or paint them in the Forest workspace.

The forest reads its maps from `<the terrain's data_directory>/forest/`, or from the node's `maps_directory`.

## Configuration

A `ForestConfig` resource at `res://wuifwoud_config.tres` (or at the path in the project setting
`wuifwoud/config_path`) holds the project-wide settings. Without one, the forest uses the starter pack and its flora.

| Field | Meaning |
|---|---|
| `runtime_inputs` | Feeder scripts (`ForestFeeder`) added under every forest node in the game |
| `editor_inputs` | Feeders run in the editor in place of `runtime_inputs` (`@tool` scripts) |
| `packs` | The species packs this project lists |
| `disabled_packs` | Packs not to grow, by `res://` path: a listed pack, a pack addon, one of its packs, or the starter |
| `default_profile_path` | The fallback flora: its `species` and `dead` pools fill what a profile lacks (empty: the starter's flora) |
| `imports_dir` | Where the Import dialog keeps each scene's mapping |
| `collision_group` | Trunk colliders follow the members of this group (default `vehicles`) |
| `trunk_layer`, `trunk_mask` | The trunk colliders' physics layer and mask |
| `trunk_meta` | Metadata set on the trunk colliders' body |

The `ForestSpawner` node's settings are grouped in the inspector (Forest, Trees, Distance stability, Bushes, Impostor
cards, Far forest, Roads, Wind and vehicles, Ground clutter, Streaming, Performance); each tooltip gives the unit and
what 0 means.

**Dynamic GI.** With SDFGI / HDDAGI on, the forest is lit by the GI but does not occlude it: mesh trees are
`GI_MODE_DYNAMIC`, impostor cards, clutter and the far shell are never voxelized. A crown of leaf cards voxelized as solid
walls the sky off and blackens the shade under and inside it. `trees_in_gi` (Trees) makes mesh trees solid again.

## Forest maps

One RGBA8 image per Terrain3D region, named like the region's file (`terrain3d_00-01.res`):

| Channel | Meaning | Neutral |
|---|---|---|
| R | forest type: 0 nothing grows, 1-255 a type of the profile | 0 |
| G | density: 255 the type's full density, 128 about half | 255 |
| B | age: 0 young regrowth, 128 as authored, 255 old growth | 128 |
| A | 255 painted by hand, 0 imported; ignored when growing | 0 |

A map is `region_size / t` texels square, with `t` (vertices per texel) 1, 2, 4 or 8. A region without a map grows
nothing.

## Forest types

A flora profile's `types` list defines each map type:

```json
"types": [
  {"id": 1, "name": "Forest", "style": "natural", "density_per_m2": 0.038, "clump": 0.6, "understory": 0.4,
   "edge_wall_m": 34.0, "edge_wall_mult": 3.0},
  {"id": 2, "name": "Scrub", "style": "bushes", "density_per_m2": 0.016},
  {"id": 3, "name": "Garden", "style": "mix", "density_per_m2": 0.0067},
  {"id": 4, "name": "Orchard", "style": "grid", "pitch_m": 7.0}
]
```

| Style | Grows |
|---|---|
| `natural` | Species by elevation band (the profile's `bands`), dead trees, clearings, groves, a mature wall along roads, understory bushes, the treeline |
| `bushes` | The bush pool |
| `grid` | A planted grid |
| `mix` | `tree_share` (0.6) trees from `tree_pool`, the rest bushes |

| Field | Styles | Default |
|---|---|---|
| `id` (1-255, unique), `name`, `style` | all | required |
| `density_per_m2` | natural, bushes, mix | required |
| `pitch_m` | grid | 7.0 |
| `contained`: no plant strays off the type's own texels (a planted bed beside paving), and it keeps `item_road_margin` from roads, not `road_margin` | natural, bushes, mix | false |
| `clump` (0-1), `understory` (0-2), `edge_wall_m`, `edge_wall_mult` (≥1), `dead_frac` | natural | 0, 0.35, 0, 1, 0.03 |
| `pools` (`{coast, mid, high}` → pool names), `dead` (band → dead pool names) | natural | the band names |
| `bush_pool` | all | `"bush"` |
| `pool` | grid | `"orchard"` |
| `tree_pool`, `tree_share` | mix | `"mid"`, 0.6 |
| `mixes` (`coast`, `mid`, `high`, `bush`; a grid's `grid`; a mix's `trees`; `dead`: band → list) | all | none: each lane inherits |
| `icon` (`conifer`, `broadleaf`, `palm`, `bush`, `mixed`, `orchard`, `garden`, `dead_wood`, `bamboo`, `wetland`), `colour` (`"#rrggbb"`) | all | by style; a colour by id |
| `far_color` (`"#rrggbb"`) | all | from the species' bakes |

A type's lane grows its own mix when `mixes` has one; else the pool its old key names, else the profile's pool named
for the lane (`coast`, `mid`, `high`, `bush`; a grid's `orchard`; a mix's trees `mid`; the dead pools by band), then
the fallback flora's of that name. The Types dialog's first write turns the old pool keys into own mixes; the forest
stays the same.

## The import

A mapping file turns world-space GeoJSON into forest maps. Polygons paint types; points and lines become single trees
and rows.

```json
{"schema": "wuifwoud_import/1",
 "source": "res://my_map/landuse.geojson",
 "data_directory": "res://my_map/terrain",
 "texel_vertices": 1,
 "exclusions": ["res://my_map/bare_ground.json"],
 "rules": [
   {"match": {"landuse": ["forest", "wood"]}, "type": 1},
   {"match": {"natural": "scrub"}, "type": 2, "density": 0.7, "age": -0.5},
   {"match": {"natural": "bare_rock"}, "type": 0}]}
```

```
godot --headless --script res://addons/wuifwoud/tools/import_forest.gd -- --mapping <file> [--discard-painted]
```

- A rule matches when every key of its `match` matches (one value or a list); the first matching rule wins.
- `density` (0-1) and `age` (−1…1) set G and B; type 0 means nothing grows.
- Exclusion zones (schema `vegetation_exclusions/1`) clear everything under them.
- A point or line feature may carry its own height (`"y"`, metres: a planter, a roof bed) and species
  (`"wf_species"`, over its rule's).
- An import rewrites every map but keeps texels painted by hand; `--discard-painted` overwrites them. The maps change
  all at once at the end; Cancel or an error leaves them as they were.
- The report lists the area per type and every unmatched property value.

## In the editor

With the plugin enabled, the forest grows around the editor camera.

- **The Forest menu** (3D view toolbar): *Show forest*, *Re-grow*, *Species…*, *Types…*.
- **The Forest workspace** (Terrain3D Extended's rail):

  | Tool | Does |
  |---|---|
  | Paint | Paints the selected type. Ctrl: no forest. |
  | Replace | Turns the From type into the selected one. |
  | Density | Raises density. Ctrl: lowers it. |
  | Age | Older forest. Ctrl: younger. |
  | Smooth | Evens out density and age. |
  | Revert | Back to what the import mapping says. |
  | Pick | Selects the type under the cursor and shows its density and age. |
  | Tree | Click places a single tree, drag moves it, Ctrl deletes it. |
  | Row | Drag draws a row; drag a vertex to move it, the line to add one; Shift moves the row; Ctrl deletes. |

- **The library** shows each type as its icon on its colour (both set in *Types…*); hover a type for its card: its
  style and numbers, and the heaviest species of each lane as pictures. *Pick*'s readout carries the picked type's icon.
- **The Tree and Row panel:** its type chips carry the icons, and the species is one picker, its picture and name:
  click it for a grid of pictures with a search and *By type* first (the type picks). It offers every species the packs
  grow.
- **Saving:** painted maps and `trees.json` are saved with the scene (Ctrl+S); each stroke or gesture is one undo step.
- **Import…** (the workspace's ⋯ menu) opens the Import dialog for the open scene. Its mapping lives at
  `<ForestConfig.imports_dir>/<scene name>.json`:
  - **Rules:** drag property values onto rules (each row wears its type's icon); order the rules; set each rule's type,
    density, age, and for points and lines its spacing, clearance and species (the Tree and Row panel's picker).
  - **Source:** the GeoJSON files, the terrain folder, the texel size and the exclusion files.
  - **Run** imports on a worker thread, with progress and Cancel; the forest regrows when it finishes.
- **Types…** (the Forest menu, the workspace's ⋯, the library's footer) edits the open scene's flora profile: the types
  in the library's order (drag ≡ to reorder; ids never change), + New type, Duplicate, Delete; a type's name, icon,
  colour, style and numbers; its lanes, each its own mix or the map's default (dimmed), filled by dragging species
  from the strip; the Bands tab. Every change is undoable in the dialog and written at once (key order and `_comment`
  keys kept); the scene's forest follows. A profile inside Wuifwoud (the starter flora) is read-only: *Save a copy for
  this map…*. A forest without one: *Create a profile…*.
- **Species…** (the Forest menu, the workspace's ⋯, the inspector of a species or a pack) manages and builds the
  species packs: see *Building packs*.

Painted maps are files beside the terrain's region files: keep them under version control or back them up.

## Single trees and rows

`trees.json`, beside the forest maps, holds single trees and tree rows, one item per line:

| Field | Meaning |
|---|---|
| `id` | the item's id, never reused |
| `kind` | `tree` (`at`: `[x, z]`) or `row` (`points`: two or more `[x, z]`) |
| `type`, `age` | a forest type and an age, as the maps' R and B |
| `species` | a fixed species (empty: the type picks) |
| `spacing_m` | a row's distance between trees (default 8 m) |
| `clear_m` | map trees within this distance are not grown (default 3 m a tree, 2.5 m a row) |
| `source`, `edited` | an imported item's key, and whether it was changed by hand |

`removed` lists the imported items deleted by hand. A re-import keeps hand edits, deletions and hand-made items.
Items keep `item_road_margin` (default 0 m) from the road corridor, so street trees stand at the verge.

## The far forest

Past the impostor cards (`billboard_far_m`) the forest continues as a canopy shell built from the forest maps, one mesh
per far cell, coloured from the species' impostor bakes.

| Setting | Default | Meaning |
|---|---|---|
| `far_forest` | true | the far forest on or off |
| `far_fade_m` | 600 | the hand-over band under the last cards (a quality tier may set it: `far_fade` in `apply_quality_params`). Wider starts the shaded canopy under the distant cards, which at a few pixels each and thinned otherwise show the ground between them |
| `far_cell_regions` | 4 | regions per far cell, each way |
| `far_grid_m` | 16 | the shell's quad size (divides the region) |
| `far_texel_m` | 8 | the summary's texel size (divides `far_grid_m`) |
| `far_near_collapse` | true | the shell's triangles nearer than its hand-over are not rasterised (they draw nothing) |
| `far_layer_prune` | true | the crown layer tests only the neighbour crowns that can reach a pixel (the same picture) |

## Distance stability

A distant forest shimmers where a pixel changes its mind between frames: a crossfade's dither, a leaf's cut edge, a LOD
level switching. The forest reads its viewport's anti-aliasing every frame (`use_taa`, `scaling_3d_mode`, `msaa_3d`)
and adapts; nothing outside has to tell it.

| Setting | Default | Meaning |
|---|---|---|
| `temporal_dither` | true | while TAA or a temporal upscaler (FSR2, MetalFX temporal) runs, the crossfade dithers move every frame, so the filter averages them into a fade; without one they hold still |
| `handover_frac_native` | 0.02 | without a temporal filter, the share of the hand-over band one tree's crossfade takes: by default a tree switches to its card at its own distance instead of dithering (`handover_frac` is the share with one) |
| `lod_jitter` | 0.12 | each tree's mesh LOD switch distances move by up to this share either way, so a stand changes level tree by tree, not on rings around the camera |
| `lod_fade` | 0.12 | on the GPU path (`indirect_mmi`), a tree within this share of a mesh LOD switch distance is drawn at both levels, the near one dithering out as the far one dithers in: a fade instead of a pop, while a temporal filter runs (without one, each tree switches at its own distance as before). The trees inside a fade (about 1 % of those drawn) are drawn twice. The per-chunk path cannot fade: there the engine picks one level per chunk |
| `leaf_mip_alpha` | 0.25 | leaf alpha raised with the mip level sampled, so a crown keeps its covered share as it shrinks (as the impostor cards do) |
| `thin_coverage` | 1.0 | how much of the coverage the distance thinning (`foliage_thin_max`) drops the kept leaves give back, so a thinned crown covers about what its card does at the hand-over |
| `msaa_alpha_to_coverage` | false | while MSAA is on, leaf and card edges become per-sample coverage (alpha to coverage), which MSAA smooths; the materials then draw in the alpha pass, which costs GPU (measured at MSAA 2x on a forest road: up to 1.9 ms, for 2 % less crawl) |
| `a2c_depth_write` | false | alpha to coverage also writes depth per covered sample (overlapping leaf edges keep their order; costs the alpha pass its early depth test) |

Without a temporal filter and with a narrow `handover_frac_native`, the far forest's dithered choices are made
coherent too: it comes in under the last cards crown cell by crown cell, its crown layer marches with one step offset
for every pixel, and the layer gives way to the clumps at a size rather than pixel by pixel.

The crossfade dithers read the global shader uniform `wuifwoud_dither_frame` (0..63 under a temporal filter, else 0),
registered at runtime with the wind globals when the project does not declare it. The vehicles' push points
(`set_push_points`) are the globals `wuifwoud_push0..3`, registered the same way.

## Species packs

Trees and bushes come from species packs, edited in the inspector:

- **`ForestSpecies`:** one species: `id`, `kind` (`tree` or `bush`), `crown` (`broadleaf`, `conifer` or `palm`),
  `trunk_radius` (0: no collider), `mature` / `young`, `alpha_cut`, and its files by path: `mesh` (a scene whose
  `<name>_LOD0..3` nodes are its LOD chain), `foliage_materials`, and the bark and foliage `albedo` / `normal` / `mtao`
  textures. `foliage_albedo_scale` (linear, 1 = as authored) lifts a pack whose leaves are authored darker than leaves
  are (green leaves reflect ~0.10-0.12, needles ~0.06-0.08 as luminance albedo); the mesh, the impostor and the picture
  all take it, and a change rebuilds the species.
- **`ForestSpeciesPack`:** a `name`, `credits` and its `species`.
- **`ForestPackSet`:** the packs a pack addon ships.

Packs are found in this order: the ones `ForestConfig.packs` lists; every `res://addons/<name>/wuifwoud_packs.tres` (a
`ForestPackSet`); the starter pack. `ForestConfig.disabled_packs` removes any of them. Species ids are unique: the first
pack wins.

### Building packs

A pack's build writes each species' meshes and impostor sheets into `built/` beside the pack, with `built.json`. The
forest loads built species; an unbuilt one is prepared when the forest starts, without an impostor.

- **Forest → Species…** (also the workspace's ⋯, and *Open in the Species dialog* in the inspector of a species or a
  pack) lists every species pack the project grows, the starter and pack addons included, each species as its picture.
  Search and filter, switch a pack or a species off (the config's `disabled_packs` and `disabled_species`; a species
  switched off leaves every mix), edit a species' settings, add one from a mesh (*+ Add species…*), take one out of
  its pack (its file stays), and build: a species, a pack, what's needed or everything. The selected species turns in a
  live 3D view; *⤢ Inspect* widens it to compare the model with its impostor card out to the hand-over distance and to
  show the bake's sheets. Every change is undoable in the dialog and written at once. The starter pack is read-only.
- The pack build renders each species' picture (`built/<id>_picture.res`) beside its impostor sheets.
- **Command line** (windowed, not headless: the bake needs a renderer):

  ```
  godot --path . --display-driver x11 --rendering-driver vulkan --resolution 256x256 --position -6000,-6000 \
      --script res://addons/wuifwoud/tools/build_packs.gd -- [--pack <res://…/pack.tres>] [--species <id>,…] [--all]
  ```

  The exit code is the number of species that failed.

If your meshes may not be redistributed, keep the pack's `built/` out of version control and build it after cloning.

### The starter pack

`packs/starter/` holds nine CC0 species from Quaternius' [Stylized Nature MegaKit](https://quaternius.com), already
built: two broadleaf trees, a young tree, two pines, a dead tree, a bush, a fern and a plant (ids `WW_*`). Its flora,
`packs/starter/starter_flora.json`, defines three forest types and is the fallback flora when the config names none.
Disable it with `ForestConfig.disabled_packs` once you have your own species.

## Feeding the forest

Feeders are nodes extending `ForestFeeder`, added under the forest from `ForestConfig.runtime_inputs`. Override
`_ready` for one-off inputs and `_feed(dt)` for per-frame ones, and call the forest:

| Call | Does |
|---|---|
| `set_foliage_tints(tints: Dictionary)` | Sets linear RGB multipliers by species ID for the shared live forest, including impostors and distant canopy. Pass `{"Oak": Vector3(1.4, 0.9, 0.6)}` to warm the oak leaves. Omitted species revert to their baked colour. |
| `set_wind(dir: Vector2, speed: float)` | Sets the wind (m/s) |
| `apply_quality_params(p)`, `rebuild_for_quality()` | Applies a quality tier: `visibility`, `lod_bias`, `shadow_ring`, `billboard_far`, `density_scale` |
| `set_road_segments(segs: PackedFloat64Array)` | The road corridor: 5 floats per segment, `(ax, az, bx, bz, half width)` |
| `set_push_points(slots: PackedVector4Array)` | Up to 4 vehicles `(x, z, radius, strength)` that push the undergrowth aside |
| `set_washes(washes: PackedVector4Array)` | Up to 2 rotor downwashes `(x, z, radius, intensity)` |
| `set_trunk_share(share: Callable)` | Each `collision_group` member's share of the trunk colliders, `ForestTrunkPool.Share`: `PRIMARY` (the default) gets trunks within 45 m and first claim on the 128 colliders; `SECONDARY` (AI traffic, say) trunks within 20 m and only the colliders no primary trunk wants; `NONE` nothing |
| `ForestLog.sink` | Receives the forest's log lines: `Callable(level, message)` |

Other code finds the forest in the group `wuifwoud_forest`; `crowns_near(p, r)` and `trunks_near(p, r)` return the tree
crowns and trunks around a point, and `frame_timings()` the last frame's main-thread time per phase.

## Tools and tests

- `tools/import_forest.gd`: the command-line import.
- `tools/build_packs.gd`: the command-line pack build.
- `tools/wf_mesh_stats.gd`: a per-species cost sheet (`VEG_PROFILE` picks the flora profile).
- `VEG_OCCLUSION=1` turns on Hi-Z occlusion culling; `VEG_CULL_TIMING=1` times the cull pass.
- Members documented "For tools and tests" are for tools and tests only.

Run the unit suites in a project with the addon and Terrain3D installed:

```
godot --headless --path <project> --script res://addons/wuifwoud/tests/run_all.gd
```

The exit code is the number of failing suites.

## Building the native library

Requirements: `scons`, a C++17 compiler, and godot-cpp for your engine version at `native/godot-cpp`.

1. `godot --headless --dump-extension-api` writes `extension_api.json`.
2. In `native/`: `scons target=template_debug custom_api_file=<extension_api.json>`, then `target=template_release`.
3. Copy `native/bin/libwuifwoud_core.*` into `bin/` and restart the editor.

`wuifwoud_core.gdextension` already names the Linux, Windows and macOS libraries. On Linux,
`native/build_linux_portable.sh <extension_api.json>` builds in an Ubuntu 20.04 container (podman or docker), so the
library runs on glibc 2.31 and newer.

## License

MIT, see [LICENSE](LICENSE). The starter pack (`packs/starter/`) is CC0 1.0, see
[packs/starter/LICENSE](packs/starter/LICENSE).
