# Copyright (c) 2026 Digitzone
# SPDX-License-Identifier: MIT
extends RefCounted
## No reflection off a foliage normal that faces away from the eye. A leaf card keeps its authored normal on both faces
## (tree_wind undoes Godot's back-face flip; the impostor bake keeps the mesh's normals), and a pack's per-cluster
## outward normals point away from the camera on many cards seen face-on. Godot clamps N.V to ~0 there, which is full
## grazing Fresnel, and the environment reflection (`specular_disabled` drops only the lights' highlights) mirrored the
## sky in those cards: grey, glassy leaves beside green ones (measured on a close crown: 53% of it grey; 0.4% with the
## fade). Both foliage shaders fade SPECULAR out over N.V from -0.05 to 0.2, from Godot's default 0.5.
##
## Run with a unit-suite runner: static run() returns {name, passed, failed, details}.

const SHADERS := ["res://addons/wuifwoud/shaders/tree_wind.gdshader",
		"res://addons/wuifwoud/shaders/tree_billboard.gdshader"]
const RULE := "SPECULAR = 0.5 * smoothstep(-0.05, 0.2, dot(NORMAL, VIEW));"


static func _chk(r: Dictionary, n: String, ok: bool) -> void:
	if ok:
		r.passed += 1
	else:
		r.failed += 1
		r.details.append("✗ " + n)


## The shaders' rule in GDScript: the specular a foliage texel reflects with, from its N.V.
static func specular_for(n_dot_v: float) -> float:
	return 0.5 * smoothstep(-0.05, 0.2, n_dot_v)


static func run() -> Dictionary:
	var r := {"name": "test_forest_foliage_specular", "passed": 0, "failed": 0, "details": []}
	_chk(r, "a normal facing away from the eye reflects nothing (N.V -0.3: %.3f)" % specular_for(-0.3),
			specular_for(-0.3) == 0.0)
	_chk(r, "nor does one edge-on (N.V -0.05: %.3f)" % specular_for(-0.05), specular_for(-0.05) == 0.0)
	_chk(r, "a normal facing the eye keeps Godot's default 0.5 (N.V 0.2: %.3f)" % specular_for(0.2),
			is_equal_approx(specular_for(0.2), 0.5))
	_chk(r, "and so does one head-on (N.V 1: %.3f)" % specular_for(1.0), is_equal_approx(specular_for(1.0), 0.5))
	var prev := -1.0
	var rising := true
	for i in 101:
		var s := specular_for(lerpf(-0.2, 0.4, i / 100.0))
		rising = rising and s >= prev
		prev = s
	_chk(r, "it rises without a step from facing away to facing the eye", rising)
	for path in SHADERS:
		var src := FileAccess.get_file_as_string(path)
		var frag := src.substr(src.find("\nvoid fragment()"))
		var at := frag.find(RULE)
		_chk(r, "%s fades its specular with N.V" % path.get_file(), at >= 0)
		# After the last NORMAL write: the rule must read the normal the texel is lit with.
		_chk(r, "%s writes NORMAL nowhere after the rule" % path.get_file(),
				at >= 0 and not frag.substr(at + RULE.length()).contains("NORMAL ="))
	return r
