# Copyright (c) 2026 Digitzone
# SPDX-License-Identifier: MIT
extends RefCounted
## FOLIAGE REFLECTS NOTHING; bark reflects only off a normal facing the eye. The lights' highlights were already off
## (`specular_disabled`), but Godot's environment reflection stayed on, and it mirrors the open SKY: a real leaf in a
## crown reflects other leaves, while foliage sits in no GI and no reflection probe that could say so. At the
## foliage's roughness (~0.92) and its dark albedo the sky's reflection outweighs the leaf's own green, so every leaf
## out of the sun read grey-blue, most of all looking toward the sun (the owner's screenshot, December 16; live and
## Codex trees alike). An earlier fade over N.V removed only the glassy cards whose normal faces away.
##
## Run with a unit-suite runner: static run() returns {name, passed, failed, details}.

const SHADERS := ["res://addons/wuifwoud/shaders/tree_wind.gdshader",
		"res://addons/wuifwoud/shaders/tree_billboard.gdshader"]
const WIND_RULE := "SPECULAR = 0.5 * smoothstep(-0.05, 0.2, dot(NORMAL, VIEW)) * (1.0 - foliage_mask * leaf_w);"
const CARD_RULE := "SPECULAR = 0.0;"


static func _chk(r: Dictionary, n: String, ok: bool) -> void:
	if ok:
		r.passed += 1
	else:
		r.failed += 1
		r.details.append("✗ " + n)


## tree_wind's rule in GDScript: the specular a texel reflects with, from its N.V and how much of it is leaf.
static func specular_for(n_dot_v: float, leaf := 0.0) -> float:
	return 0.5 * smoothstep(-0.05, 0.2, n_dot_v) * (1.0 - leaf)


static func run() -> Dictionary:
	var r := {"name": "test_forest_foliage_specular", "passed": 0, "failed": 0, "details": []}
	_chk(r, "a leaf reflects nothing, facing the eye or not (N.V 1: %.3f, 0.2: %.3f)" % [specular_for(1.0, 1.0),
			specular_for(0.2, 1.0)], specular_for(1.0, 1.0) == 0.0 and specular_for(0.2, 1.0) == 0.0)
	_chk(r, "bark facing away from the eye reflects nothing (N.V -0.3: %.3f)" % specular_for(-0.3),
			specular_for(-0.3) == 0.0)
	_chk(r, "bark facing the eye keeps Godot's default 0.5 (N.V 0.2: %.3f)" % specular_for(0.2),
			is_equal_approx(specular_for(0.2), 0.5))
	var prev := -1.0
	var rising := true
	for i in 101:
		var sp := specular_for(lerpf(-0.2, 0.4, i / 100.0))
		rising = rising and sp >= prev
		prev = sp
	_chk(r, "bark's rises without a step from facing away to facing the eye", rising)
	for pair in [[SHADERS[0], WIND_RULE], [SHADERS[1], CARD_RULE]]:
		var src := FileAccess.get_file_as_string(pair[0])
		var frag := src.substr(src.find("\nvoid fragment()"))
		var at := frag.find(pair[1])
		_chk(r, "%s: %s" % [String(pair[0]).get_file(), pair[1]], at >= 0)
		# After the last NORMAL write: the rule must read the normal the texel is lit with.
		_chk(r, "%s writes NORMAL nowhere after the rule" % String(pair[0]).get_file(),
				at >= 0 and not frag.substr(at + String(pair[1]).length()).contains("NORMAL ="))
	return r
