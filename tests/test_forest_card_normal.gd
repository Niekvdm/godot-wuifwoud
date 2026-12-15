# Copyright (c) 2026 Digitzone
# SPDX-License-Identifier: MIT
extends RefCounted
## The impostor's normal keeps its z. The bake used to store a normal's x and y only and the card rebuilt z on the
## camera's side, so every leaf whose lit normal faces away from the view (a back face keeps the authored normal), and
## every averaged texel (the supersampling and the mips shorten a spread of normals), came out facing the camera: the
## card read brighter and flatter than the mesh it replaces. A bake that says `normal_z` stores x, y and z in the
## normal sheet and the transmission weight in the depth sheet's third channel (BC7, the same size as the BC5 it was);
## ring_at and card_of hand the flag to the shader, and a bake without it reads as before and is due for a rebuild.
##
## Run with a unit-suite runner: static run() returns {name, passed, failed, details}.

const VA := preload("res://addons/wuifwoud/forest_assets.gd")
const BakerRes := preload("res://addons/wuifwoud/species/forest_impostor_baker.gd")
const BuildRes := preload("res://addons/wuifwoud/species/forest_pack_build.gd")
const TreeFix := preload("res://addons/wuifwoud/tests/fixtures/tree_fixture.gd")
const ROOT := "user://wf_card_normal"


static func _chk(r: Dictionary, n: String, ok: bool) -> void:
	if ok:
		r.passed += 1
	else:
		r.failed += 1
		r.details.append("✗ " + n)


## A depth render as a normal_z bake writes it: (depth / range + 0.5, 1, transmission) where covered, clear elsewhere.
static func _depth_render(g: int, tile: int, views: Dictionary, trans: float) -> Image:
	var img := Image.create_empty(g * tile, g * tile, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for v in views:
		var z: float = views[v]
		img.fill_rect(Rect2i((v % g) * tile + 40, (v / g) * tile + 20, 48, 80),
			Color(z / BakerRes.DEPTH_RANGE + 0.5, 1.0, trans, 1.0))
	return img


static func run() -> Dictionary:
	var r := {"name": "forest_card_normal", "passed": 0, "failed": 0, "details": []}
	var g := BakerRes.GRID
	var tile := BakerRes.OUT_TILE

	_chk(r, "the bake's settings say its normal sheet keeps z", bool(BakerRes.settings().get("normal_z", false)))

	# ── the store worker: the depth sheet keeps its third channel ──
	var render := _depth_render(g, tile, {0: 0.3, 3: -0.45}, 0.6)
	var alb := Image.create_empty(g * tile, g * tile, false, Image.FORMAT_RGBA8)
	alb.fill(Color(0, 0, 0, 0))
	for v in [0, 3]:
		alb.fill_rect(Rect2i((v % g) * tile + 40, (v / g) * tile + 20, 48, 80), Color(0.2, 0.5, 0.1, 1.0))
	TreeFix.rm_tree(ROOT)
	var built := ROOT.path_join("built")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(built.path_join(BuildRes.STAGING)))
	var j := BuildRes.new([], {"bake": false})
	j._out = {"built": [], "skipped": [], "failed": {}, "warnings": {}, "removed": [], "cancelled": false}
	j._baked = true
	var out := {}
	j._store({"albedo": alb, "normal": alb, "depth": render, "span": 12.5, "w": 6.0, "h": 12.0, "opaque": 10}, out)
	var dep: Image = out.get("depth")
	var b_ok := false
	if dep != null:
		var d := dep.duplicate() as Image
		if d.is_compressed():
			d.decompress()
		d.convert(Image.FORMAT_RGBA8)
		var px := d.get_pixel(40 + 24, 20 + 40)   # inside view 0's rectangle, base level, premultiplied by coverage 1
		b_ok = absf(px.b - 0.6) < 0.03 and absf(px.g - 1.0) < 0.03 and absf(px.r - (0.3 / BakerRes.DEPTH_RANGE + 0.5)) < 0.03
	_chk(r, "the depth sheet is stored as BC7 and keeps the transmission (%s)" % (str(dep.get_format()) if dep != null else "null"),
		dep != null and dep.get_format() == Image.FORMAT_BPTC_RGBA and dep.has_mipmaps() and b_ok)
	_chk(r, "its reach and the trim still read the depth", out.get("trim") is Image
		and (out["trim"] as Image).get_pixel(0, 0).b > 0.0
		and absf(BakerRes.depth_reach_of(dep)[0] - 0.3) < 0.02)

	# ── ring_at and card_of carry the flag; a bake without it reads as before ──
	var land := {"id": "W_N", "dir": built, "warnings": [], "inputs": {}, "pack": "", "sources": {}}
	j._land(land, out)
	var man: Dictionary = BuildRes.read_manifest(built)
	var ring := VA.ring_at(built, "W_N", man)
	_chk(r, "ring_at reads the flag from a normal_z bake", bool(ring.get("normal_z", false)))
	var old := man.duplicate(true)
	(old["bake"] as Dictionary).erase("normal_z")
	var ring_old := VA.ring_at(built, "W_N", old)
	_chk(r, "a bake that predates it reads without", not bool(ring_old.get("normal_z", false)) and not ring_old.is_empty())
	var p := {"aabb": AABB(Vector3(-3, 0, -3), Vector3(6, 12, 6))}
	var mat := VA.card_of("W_N", null, p, ring, 0).get("mat") as ShaderMaterial
	var mat_old := VA.card_of("W_N", null, p, ring_old, 0).get("mat") as ShaderMaterial
	_chk(r, "card_of hands the shader the flag (on for the new bake, off for the old)",
		mat.get_shader_parameter("impostor_normal_z") == true
		and mat_old.get_shader_parameter("impostor_normal_z") in [null, false])
	_chk(r, "the card shader declares it, off by default",
		(mat.shader as Shader).get_shader_uniform_list().any(func(u): return String(u.name) == "impostor_normal_z")
		and RenderingServer.shader_get_parameter_default((mat.shader as Shader).get_rid(), "impostor_normal_z") in [null, false])

	_chk(r, "the bake shader writes the normal's z and the depth channel's transmission", _bake_writes_xyz())
	TreeFix.rm_tree(ROOT)

	# ── an old bake is due for a rebuild ──
	TreeFix.scene(ROOT + "/m/tree.tscn", [TreeFix.tree_mesh(4, "Bark", "Leaves")], ["Tree"])
	var pk := ForestSpeciesPack.new()
	var sl: Array[ForestSpecies] = [TreeFix.species("W_A", ROOT + "/m/tree.tscn")]
	pk.species = sl
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT + "/pack"))
	ResourceSaver.save(pk, ROOT + "/pack/pack.tres")
	var pack := ResourceLoader.load(ROOT + "/pack/pack.tres", "", ResourceLoader.CACHE_MODE_REPLACE) as ForestSpeciesPack
	BuildRes.new([pack]).run_now()
	var pdir := pack.built_dir()
	var baked := BuildRes.read_manifest(pdir).duplicate(true)
	baked["bake"] = BakerRes.settings()
	baked["species"]["W_A"]["span"] = 12.0
	baked["species"]["W_A"]["picture"] = true
	var pic := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	for f in ["W_A_picture.res", "W_A_trim.res", "W_A_depth.res"]:
		ResourceSaver.save(pic, pdir.path_join(f))
	var st := BuildRes.state_of(pack.species[0], pdir, baked)
	_chk(r, "a species baked with z is built (%s)" % str(st), String(st["state"]) == "built")
	(baked["bake"] as Dictionary).erase("normal_z")
	st = BuildRes.state_of(pack.species[0], pdir, baked)
	_chk(r, "one baked before it needs building (%s)" % str(st),
		String(st["state"]) == "needs" and String(st["why"]) == "its impostor's normals predate the card's z")
	TreeFix.rm_tree(ROOT)
	return r


## The bake shader's channel 1 writes the whole normal (n * 0.5 + 0.5), not x/y and the transmission, and channel 2
## writes (depth, 1, transmission).
static func _bake_writes_xyz() -> bool:
	var code := (load(BakerRes.BAKE_SHADER) as Shader).code
	return code.contains("srgb_to_linear(n * 0.5 + 0.5)") and code.contains("srgb_to_linear(vec3(e, 1.0, trans))") \
		and not code.contains("vec3(n.xy * 0.5 + 0.5, trans)")
