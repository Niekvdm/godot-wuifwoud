# Copyright (c) 2026 Digitzone
# SPDX-License-Identifier: MIT
extends RefCounted
## ForestSpecies.foliage_albedo_scale: a linear gain on the foliage's albedo for packs that author their leaves darker
## than leaves are. At 1 the build settings MD5 is the one a species built before the field had (no needless rebuild);
## any other value changes it (the impostor and the picture are rebuilt with the gain). The gain reaches the
## `source_color` uniform sRGB-encoded, so after the renderer's sRGB-to-linear step it is the linear value asked for.
##
## Run with a unit-suite runner: static run() returns {name, passed, failed, details}.

const Assets := preload("res://addons/wuifwoud/forest_assets.gd")
const Species := preload("res://addons/wuifwoud/species/forest_species.gd")


static func run() -> Dictionary:
	var r := {"name": "forest_foliage_albedo_scale", "passed": 0, "failed": 0, "details": []}
	var sp: Resource = Species.new()
	sp.foliage_materials = PackedStringArray(["leaf"])
	sp.alpha_cut = 0.4
	var before := JSON.stringify({"foliage_materials": Array(sp.foliage_materials), "alpha_cut": sp.alpha_cut}, "",
			true).md5_text()
	_chk(r, "default 1", is_equal_approx(sp.foliage_albedo_scale, 1.0))
	_chk(r, "at 1 the settings MD5 is the one before the field", String(sp.build_inputs()["settings"]) == before)
	sp.foliage_albedo_scale = 1.5
	_chk(r, "another value changes the settings MD5", String(sp.build_inputs()["settings"]) != before)
	for k in [0.5, 1.0, 1.5, 2.38]:
		var c: Color = Assets.albedo_gain_colour(k)
		var back := c.srgb_to_linear()
		_chk(r, "x%.2f arrives as x%.2f linear (%.4f)" % [k, k, back.r], absf(back.r - k) < 0.002 * k)
	return r


static func _chk(r: Dictionary, what: String, ok: bool) -> void:
	if ok:
		r.passed += 1
	else:
		r.failed += 1
		r.details.append("FAIL: " + what)
