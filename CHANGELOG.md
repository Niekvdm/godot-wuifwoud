# Changelog

## Unreleased

- A forest type may be `contained`: a plant's random offset (up to 0.45 of the pitch each way) never takes it off the
  type's own texels, so a bush in a bed stays out of the paving beside it, and a bed beside a road keeps
  `item_road_margin` from it (a single tree's), not `road_margin`. Off by default: every stand is as before.

- A single tree or a row may carry its own height (`y`, metres, in `trees.json`; a GeoJSON feature's `y` property on an
  import): plants in a planter or on a roof, where the ground is not what they stand on. Neither the sea line nor the
  slope cut applies to it. A feature's `wf_species` pins its species over its rule's. Items without either are as before.

- The vehicles' push points are four global shader uniforms, `wuifwoud_push0..3` (x, z, radius m, strength m; radius
  0 an empty slot), registered with the wind globals when the project does not declare them. They were a parameter of
  every live tree and card material, set at the feeder's 10 Hz: one material update per material on the render thread
  each time, 15-21 tree and 6-8 card updates a frame in a dense forest, the cards' for a uniform their shader does not
  declare. A slot is written only when it changes, and a new forest writes all four on its first push: the globals
  outlive a world, so an empty slot would otherwise keep the previous world's car. `set_push_points` is unchanged;
  `test_forest_wind` pins the rule.

- Foliage reflects nothing. `specular_disabled` drops only the lights' highlights; Godot's environment reflection
  stayed on, and it mirrors the open sky, where a real leaf in a crown reflects other leaves (foliage is in no GI and
  no reflection probe). At the foliage's roughness and dark albedo the sky's reflection outweighed the leaf's own
  green, so every leaf out of the sun read grey-blue, most of all looking toward the sun. tree_wind writes no SPECULAR
  on foliage (bark keeps its reflection, faded on a normal facing away from the eye) and tree_billboard none at all.
  Measured toward the sun at noon: saturation of a live crown 0.44 -> 0.51, grey share 11% -> 7%.

- No reflection off a foliage normal that faces away from the eye. A leaf card keeps its authored normal on both faces,
  and a pack's per-cluster outward normals point away from the camera on many cards seen face-on; Godot clamps N.V to
  ~0 there (full grazing Fresnel), and the environment reflection, which `specular_disabled` does not drop, mirrored the
  sky in them: grey, glassy leaves beside green ones. tree_wind and tree_billboard fade SPECULAR out over N.V from -0.05
  to 0.2. Measured on a close crown of a pack with authored normals: 53% of it grey, 0.4% with the fade; packs whose
  normals the forest spherifies lose the same grey sheen on their cards seen from inside a crown.
  `test_forest_foliage_specular` pins the rule.

- The mesh LOD cross-fade (`lod_fade`, 0.12): on the GPU path a tree within that share of a mesh LOD switch is drawn
  at both levels, the near one dithering out as the far one dithers in (wf_cull.glsl stores it in both bands and marks
  each copy in the tint's alpha; tree_wind keeps the complementary halves of its dither). A fade instead of a pop while
  a temporal filter runs; about 1 % of the drawn trees are inside a fade, measured at +0.1 ms of GPU in a dense forest.
  The per-chunk path cannot fade (the engine picks one level per chunk). `test_forest_lod_fade` pins the rules.

- A card is its tree. The far pass emits the same points as cards, carrying their tree's role, but only a mesh point
  went through the glade-edge rule (a tree at a clearing's edge regrows as a young tree or a bush): at every glade edge
  the card picked a mature species where the mesh grew a young one or a bush, and at the hand-over the tree turned into
  another one. Measured in a forest of 28,000 mesh trees: 3,319 had a card of another species on their spot; now none
  does (a bush grows no card, as its mesh tree is one). A native change: the committed library is rebuilt.

- The impostor's normal sheet keeps the normal's z (`normal_z` in a bake's settings): x, y and z in R, G, B, and the
  transmission weight moves to the depth sheet's third channel, which is now BC7 instead of BC5 (the same size). The
  card rebuilt z on the camera's side, so every leaf whose lit normal faces away from the view (a back face keeps its
  authored normal: 27-44 % of what a crown shows, measured) and every averaged texel (the supersampling and the mips
  shorten a spread of normals) faced the camera: at a far card's size the rebuilt z was 0.45-0.76 where the true one is
  0.26-0.35, and the card read brighter and flatter than its mesh. Mesh against card at a far card's size, after: mean
  brightness within -13 to +11 %, crown-scale contrast at or above the mesh's. Known: a tree whose pads have hard lit
  tops and dark undersides (a black pine) still reads flatter as a card, lit from an averaged normal. A bake without
  the flag reads as before and its species reads "needs" (its impostor's normals predate the card's z). The starter
  pack is rebuilt.

- The stream tick's ring work (the shadow ring and the impostor cells' thinning) is spread over frames: the tick
  queues the chunks and card nodes with the position it saw, and each frame takes 64 chunks and 256 cards. Applied
  to the whole ring in one frame it was 4-5 ms and 3-4 ms of the worst frames at speed. A tree node keeps its bush
  flag (`wf_bush`), so the shadow ring no longer looks its species up per node.
- The stream tick's shadow ring walks only the mesh chunks whose casting changed (or that gained nodes): it classified
  every species MultiMesh of the ring on every tick, about 5,700 species lookups and 10 ms a tick at 120 m/s. The
  impostor cells' thinning parses each cell's centre from its key once instead of every tick (about 2 ms a tick).
- The per-chunk path's stream tick writes a mesh chunk's shadow casting, and an impostor cell's thinning, only where
  they change. Godot marks a geometry instance dirty on any such write, same value or not: it rebuilds the instance's
  surface caches and asks for its pipelines again on the render thread. Writing every tree MultiMesh each tick (every
  64 m of travel) was 1000-2000 instances at once and a render-thread stall of up to 25 ms; now 50-130, about 2 ms.
- `ForestMaps.pixel_at` keeps the last four maps it read from their files. Once the ring had released the maps near the
  camera, a caller asking about the ground around it (a game's ambience: nine points a second) read a region's map file
  for every point, about 1.3 ms each on the caller's thread. A save or an import that rewrites a map, and `configure`,
  drop the kept ones.
- `ForestSpecies.foliage_albedo_scale` (Foliage group, linear light, 1 by default): a gain on the foliage's albedo for
  packs that author their leaves darker than leaves are, which renders their shaded side near-black. The material
  builder sets it on the foliage's `albedo` (sRGB-encoded, `ForestAssets.albedo_gain_colour`, so the renderer's
  `source_color` conversion lands it as given), so the mesh, the impostor bake and the picture all take it; a value other
  than 1 enters the build settings and rebuilds the species, 1 keeps the settings of a species built before it.
- The forest is no longer solid to a dynamic GI (SDFGI / HDDAGI). Every Godot instance starts in GI_MODE_STATIC,
  which the GI voxelizes as solid: crowns of leaf cards became blocks that walled the sky off, and the shade under and
  inside them went near-black (shaded foliage at about a third of its brightness with the GI off). Mesh trees are now
  GI_MODE_DYNAMIC, lit by the GI but not occluding it (`trees_in_gi`, Trees group, off by default: on for the old
  behaviour); impostor cards, ground clutter and the far shell are never voxelized. The GPU path's mesh species follow
  `trees_in_gi` (its instances get USE_DYNAMIC_GI, so transparent surfaces keep their GI). Sun shadows are unchanged.
- The far forest is lighter on its ridges and darker in its gullies (`relief`, `relief_gain`). Each cell gets a small
  relief texture, made on the worker from the ground samples it is built from: the ground's height against its ~250 m
  surroundings, the window's one-region margin keeping it continuous across cells (9 ms of worker time a cell).
  `debug_mode` 3 colours each pixel by the path that drew it (a crown the layer's ray met, the layer's floor, the
  clumps, a wall).
- The far forest past its clumps is no longer one flat colour. Stands (`stand_m`, `stand_bright`, `stand_warm`): two
  octaves of world-anchored noise at ~160 m move the canopy's brightness and warmth by patch, faded in past the cards;
  a fill (`fill_k`, `fill_amp`) keeps crown-group texture where the clumps have gone under two pixels, fading on its
  own footprint so it never aliases; the clumps fade on a footprint-aware derivative (`clump_aniso`), so a slope seen
  at an angle keeps them while they span pixels across. A forest edge's wall shows its darker foot and side-on
  lighting only once it spans `wall_px_lo`..`wall_px_hi` pixels: far off it no longer draws a dark line round every
  clearing. Set the strengths to 0 for the look before. The fill is relief as well as colour (`fill_bump`), so its
  light and shade follow the sun, and it works wherever single crowns are unresolved, over the clumps too.
- Fix: thin-leaved mesh crowns no longer vanish with distance. The filled leaf sheets had their coverage kept per mip
  as well, and on the asian_flora pack's needle pines and bamboo the mesh crowns all but disappeared past ~100 m (the
  mesh covered 0-39 % of a 4x4-supersampled reference at 160-230 m; a bamboo was gone by 230 m) while their cards stayed
  full, so trees popped to full crowns at the hand-over. Leaf sheets are plain mips again with the mesh's runtime boost
  (`leaf_mip_alpha`): 100-113 % of the reference on the same trees. Their files carry a new version in their name, so
  every leaf sheet built before reads "needs" and is built again.
- Impostor card cost: back to a 4-vertex quad (the band strip had doubled the card pass), no trim by default, the depth
  step skipped on cards under 48 px (`depth_min_px`; at that size its shift is a pixel or less), and a frame of no
  weight not read. A single-frame mode for small cards is there (`blend_min_px`) but off: it measured no gain. On a
  field of 120k cards (210 m-2 km, 1600x900): 0.52 ms of GPU, against 0.59-0.63 with the box trim and 0.35-0.38 for
  the card before the reprojection and depth work; the rest is the per-frame reprojection and gradient taps.
- Coverage-preserving alpha mips (`ForestAlphaMips`; I. Castaño, "Computing Alpha Mipmaps") on the impostor albedo
  sheet: each mip's share of texels at or over the card's cut is the base level's, per view, and the card's fixed mip
  boost (Golus' `alpha * (1 + lod * 0.25)`) is 0 for sheets made so. Measured
  against the mesh rendered 4x closer and scaled down (a 4x4-supersampled reference), 160-230 m: cards cover 0.94-1.11x
  the reference (the dead tree's card was 1.2-1.3x its mesh at 160 m, 2.4-2.7x at 300 m). The cards come out 3-5 %
  darker at distance than before (the texels the coverage keeps). A bake or leaf sheet made before reads "needs".
- Fix: a leaf sheet that is not square (a pack's 4096x2048 sakura atlas) is filled and its mips kept like any other;
  the coverage step walked width-by-width tiles and read past the end ("Out of bounds get index"), so the species
  drew its source sheet.
- An authored LOD level no simpler than LOD0 on a surface (more or as many indices) is left out of that surface, its
  vertices too: the engine took only shorter index LODs and dropped it with "index_count >= index_array_len" (32 such
  errors on a 183-species pack: bamboo, banana, sakura), its vertices left in the buffer unused.
- Known: a card is 4-10 % darker than its mesh up close on some species (CommonTree_4: 12-18 % at 160 m against the
  4x reference); filtered baked normals tilting toward the camera explain 3-4 points of that at 160 m (a normal sheet
  that kept z would fix it), the rest is unexplained. Writing the card's depth (pixel depth offset) was looked at and
  not built: camera-facing cards do not cut each other, and on a 30 deg slope no clipped crowns or seams showed.

- Mesh trees keep their colour with distance, so a tree no longer brightens when it hands over to its card. A leaf
  texture's clear texels hold whatever colour was left there (the starter's broadleaf sheet: half the leaves'
  brightness over three quarters of it) and mips average colour without weighting it by alpha, so a crown sank toward
  that colour as it sampled coarser mips: CommonTree_3's green fell from 0.106 at 20 m to 0.046 at 160 m while its card
  held 0.104. The pack build now writes each foliage sheet once, filled (`ForestLeafSheet`: every clear texel takes the
  colour of the leaves around it; alpha and covered texels untouched), as `built/leaf_<hash>.res`, shared by the
  species that use it; the mesh trees and the bake sample it. Measured on the starter pack, card against mesh from 80 m
  to 160 m: CommonTree_3 1.40-2.16x as bright before, 0.91-0.95x after; CommonTree_5 1.44-2.14x before, 0.91-0.99x;
  pines 0.90-1.03x. A species built before reads "needs" (its leaves have no filled sheet yet) and draws its source
  sheet until it is built again.
- Fix: impostor cards are lit from the sun's side whatever their tree's yaw. The card turned its baked normal to the
  world with `MODEL_MATRIX` in `fragment()`, which there is the MultiMesh node's transform (the per-instance one only
  reaches the vertex stage): every card was lit as if unrotated, so a tree turned 180 deg had its sunlit side facing
  away (measured: yaw 135-225 brighter on the shadow side, in every build back to before the trimmed cards). The tree's
  basis now comes from `vertex()`.
- The pack build notices two more changes that need a species built again (and its impostor baked again):
  - a file moved to another role (the same texture as the foliage's instead of the bark's, say): built.json now records
    which file plays which part (`roles`); an entry built before keeps its build until its next one records them;
  - a changed import script: a file's import settings now take in the source of the import script they name and of
    the scripts that one extends by path, so a post-import that reshapes a mesh no longer leaves an old build (and an
    old impostor) in place. A file without an import script hashes as before.
- Distance stability (a new inspector group): the forest reads its viewport's anti-aliasing every frame (`use_taa`,
  `scaling_3d_mode`, `msaa_3d`) and adapts, with nothing to feed.
  - Under a temporal filter (TAA, FSR2, MetalFX temporal) the crossfade dithers move every frame (`temporal_dither`;
    the global `wuifwoud_dither_frame`, registered at runtime with the wind globals): the filter averages them into a
    fade where a still pattern stayed a softened screen door on a still camera. Without one they hold still.
  - Without a temporal filter a tree hands over to its card at its own distance (`handover_frac_native`, 0.02 of the
    band) instead of dithering over a 27 m sub-band that nothing averages. `handover_frac` (0.3) applies under one.
  - Each tree's mesh LOD switch distances move by up to ±12 % by its own position (`lod_jitter`, in the cull): no LOD
    rings travelling with the camera. Only the inner switches move; a tree still ends at its hand-over.
  - Leaf coverage is kept through the mips (`leaf_mip_alpha`, Golus' scale, as the cards already did), and a thinned
    crown's kept leaves give back what the thinning dropped (`thin_coverage`), so the crown meets a card about as
    covered as it is.
  - Under MSAA, leaf and card edges become per-sample coverage (`msaa_alpha_to_coverage`): both tree shaders carry an
    `#ifdef WF_A2C` variant (alpha to coverage, the alpha pass), made from the same source and swapped in while MSAA is
    on; `a2c_depth_write` (WF_A2C_DEPTH) also writes depth per covered sample. Bark stays opaque. Off by default: at
    MSAA 2x on a forest road it took 2 % off the forest's crawl for up to 1.9 ms of GPU (4.5 ms with the depth write).
  - While no temporal filter runs (with a narrow `handover_frac_native`) the far forest's dithered choices are made
    coherent: it comes in under the last cards crown cell by crown cell instead of in a 600 m band of still dither, its
    crown layer marches with one step offset for every pixel (a ridge's treetops no longer dot the sky through the
    canopy), and the layer gives way to the clumps at a size instead of pixel by pixel.
- The far forest costs less for the same picture: its triangles nearer than its hand-over (every pixel dropped there
  anyway) are put on the eye and not rasterised (`far_near_collapse`), and the crown layer's search tests only the
  neighbour crowns that can reach a pixel (`far_layer_prune`). `forest_far.gd`'s `SHADER` constant is replaced by
  `shader()`, loaded once the forest's globals exist.
- Fix: the impostor cards no longer take the mesh trees' thinning numbers. `push_lod_params` pushed `thin_start_m`
  and `thin_max` onto every live material, cards included (they share the list and the names), so after a mesh
  species arrived every card grew as if thinned from 80 m (about 8 % larger at 600 m).

- The height pump's disk fallback no longer keeps every region file it reads. It loaded each with
  `ResourceLoader.load()` inside a WorkerThreadPool task, and in Godot 4.8 such a load is never freed: measured
  headless, ~11-13 MB a 1024² region for the rest of the run (with `CACHE_MODE_REPLACE` one copy a region, up to the
  whole map: ~1.8 GB for an island of 140 regions; with `IGNORE` one a load). The pump now requests the threaded loader
  on the main thread (`collect()` polls it, 8 loads in flight and the rest queued, all reading `pending`), takes a
  region once it reads loaded, never earlier (a blocking get before the pool has started a load keeps it too), and hands
  its height bytes to a worker for the conversion as before; the worker drops the region. `CACHE_MODE_REUSE` instead of
  `REPLACE`: a region the cache holds is not read again, and is never overwritten from its file. A pump let go with
  loads in flight still takes them. The main thread pays ~5 µs a load in flight a frame and ~20 µs to land one
  (measured: 64 regions, 100 µs a frame on average while they load).
- The impostor bake measures each view's silhouette and depth reach (`built/<id>_trim.res`,
  `ForestImpostorBaker.trim_of`, conservative on the stored sheet at every mip). The card can pull its quad's corners in
  to that box (`trim_card`), off by default: an eight-band strip trimmed per band was tried first and measured at twice
  the quad's GPU time on a field of 30k cards, and even the box costs more in the vertex stage than it saves at the
  sizes cards are drawn (120k cards: 0.59-0.63 ms trimmed, 0.56-0.59 untrimmed). The sheet's depth reach clamps the
  card's depth step.
- Impostor cards sample each blended view where it saw the pixel: the view ray is met with each frame's own plane and
  stepped by a baked depth sheet (the bake's third channel, `built/<id>_depth.res`, BC5, read a few mips blurred so
  thin branches step together). From above and at steep angles the card no longer turns with the camera or sits off
  the tree (the overhead frames' roll was ignored); side on it matches the model as before. The trim widens by each
  frame's possible shift and folds to the square where that would save little. Varyings packed (the card shader had
  reached 33 of 32).
- A species whose impostor was baked before the trim and the depth sheet reads "needs" (its impostor has no trim or
  depth sheet yet) and draws the plain square with no parallax until it is built again. The starter pack is rebuilt.
- The Species dialog's card casts no shadow, as in the forest: it laid a straight-edged shadow across itself.
- Trunk collider shares: `ForestSpawner.set_trunk_share(share)` ranks the collision group's members
  (`ForestTrunkPool.member_share`, a Callable returning `ForestTrunkPool.Share`). A PRIMARY member (every member when
  unset, as before) keeps the trunks within `radius_m`; a SECONDARY member gets the trunks within `secondary_radius_m`
  (20 m) and only the colliders no primary trunk wants, a primary trunk taking one back when none is free; a NONE
  member gets nothing and no longer wakes the move gate. With many AI cars in the group the pool had handed most of
  its colliders to them, nearest first, and a player's own trunks went without.
- `trunks_near` scans only the trunk cells its disc touches (about six of nine for a 45 m query, three for 20 m); a
  radius past 64 m no longer misses trunks.
- The far forest reads as forest, not a shell: where a crown spans a pixel or more across the screen, each pixel's view
  ray is traced into a layer of crowns hanging from the shell (jittered crowns, cones to domes by `crown_point`,
  heights varied, kept by the cover): a ray meeting one is shaded by that crown (its flank, its colour, darker lower
  down), one reaching the layer's floor sees the understorey (or the ground where the cover is open), one skimming the
  tips is cut, so ridges and skylines show treetops. Past that a second, coarser crown lattice (`clump_k`) carries the
  colour and the dome; the elevation bands are picked per clump over `band_blend_m` (no ring); a wall darkens toward
  the ground with a ragged top. The palette's mean is kept (`pom_gain`). Tunables on `forest_far.gdshader`.
- `ForestSpawner.arena_reserve_mult` (3.0) and `mesh_arena_min` (8192): the GPU arenas' headroom after a fill and
  a mesh arena's starting capacity, per forest. The defaults are unchanged; a map with few instances a species lowers
  them for GPU memory (an island: 2.0 and 2048 hold ~90 MB less), a growth then landing in a driving frame.
- A leaf surface's own stem is bark: a mesh that is one surface (a toon palm or tree: trunk and leaves on a material the
  name rule calls foliage) had its trunk spherified outward from a crown centred above it, the normal pointing down,
  and the trunk rendered black, lit from the wrong side. The preparation measures the stem (`crown_floor`:
  `ForestAssets.crown_floor_of`, the run of thin height slices under the crown); `tree_wind` and the impostor bake give
  the vertices below it no spherify, no crown occlusion and no backlight. The crown and the leaves are unchanged. A pack
  built before measures it when a species loads (no rebuild needed; its impostor cards keep the old trunk until one).
- The Species dialog (Forest → Species…, the workspace's ⋯, the inspector): every pack and species as pictures,
  search and filters, species and packs switched on and off, a species' settings, Add species from a mesh, Remove from
  pack, building per species, per pack or all; a live 3D view and Inspect (the model against its impostor card, the
  bake's sheets). It replaces Build packs….
- Species pictures: the pack build renders one a species (`built/<id>_picture.res`); a pack built before needs
  building once.
- `ForestConfig.disabled_species`: a species switched off leaves every mix (the rest share its weight); a single tree
  pinned to it grows its type's pick.
- The Types dialog (Forest → Types…, the workspace's ⋯ and the library's footer): a map's forest types and their
  species mixes, a lane inheriting the map's default mix, the bands. It replaces Reload types.
- Type icons and colours: ten glyphs on the type's colour; a type's `icon` and `colour` in the flora profile.
- A type's own `mixes` in the flora profile; the Types dialog's first write turns a type's old pool keys (`pools`,
  `bush_pool`, `pool`, `tree_pool`, `dead`) into them, growing the same forest.
- The workspace library lists the types in the profile's order.
- Pictures and type icons on the existing surfaces: the workspace library's tiles and hover cards (the icon, the
  numbers, each lane's heaviest species as pictures), Pick's readout, the Tree and Row panel's type chips, the Import
  dialog's rule rows and type chips.
- One species picker (a picture grid with a search and By type) in place of the species chips of the Tree and Row
  panel and the Import dialog; it offers every species the packs grow.
- The Tree and Row panel and the Import dialog list the types in the profile's order.
- Right-click menus open at the mouse when the editor's windows float.
- The native core's warning tells a library that did not load from one that is not built; `wuifwoud_core.gdextension`
  asks for Godot 4.8.
- A grid type needs no bush pool. A compressed or mipmapped forest map is read whole; a map's format warning is said
  once.
- The species picker: Enter picks the first match; a search hides tiles rather than rebuilding them, as the Types
  dialog's strip search now leaves the dialog as it is.
- A Revert asked while the import's source is being read lands by itself once it is.
- The Import dialog names the profile a missing type is not in; its report's area by type carries the type icons; its
  progress ends at N of N.
- The far forest says why the native core could not build a cell. A forest with single trees but no maps says only they
  grow.
- `ForestConfig.addon_dir()`, `ForestSpawner.forest_types()` and `ForestSpawner.handover_of()` are public for editor code.

## 1.0.0 (2026-10-08)

The first release.

- Forest maps: one image per Terrain3D region (forest type, density, age), written by a headless or in-editor import
  from GeoJSON and painted in the editor with Terrain3D Extended; painted texels survive a re-import.
- Forest types in a flora profile: natural stands, grids, mixes; species pools by band; clearings, groves, a treeline,
  a sea line, slope thinning, road gaps.
- Single trees and tree rows in `trees.json`, placed and edited in the editor.
- Mesh trees with their authored LOD chains near the camera, impostor cards past them, a canopy far field to the horizon.
- The worker-side work native (`wuifwoud_core`); the main thread kept to a small budget a frame while driving.
- Species packs: `ForestSpecies`, `ForestSpeciesPack`, `ForestPackSet`; pack addons found without being listed; built
  offline (Forest → Build packs…, or `tools/build_packs.gd`); a CC0 starter pack of nine species.
- Trunk colliders around whatever moves; wind, gusts and rotor downwash; a log sink; the same forest on every peer.

### Known limitations
- The native library ships for Linux x86_64 only (glibc 2.31 or newer); Windows and macOS follow. Without it no forest
  grows (said once).
- Tested on Godot 4.8.dev6 and Terrain3D 1.1.0-dev (upstream main at 188873b).
- The pack build's bake needs a renderer: it runs in the editor or windowed, never headless.
