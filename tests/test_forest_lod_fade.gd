# Copyright (c) 2026 Digitzone
# SPDX-License-Identifier: MIT
## The mesh LOD cross-fade's rules (ForestIndirect.fade_mask / lod_fade_at, which wf_cull.glsl mirrors): a tree near a
## switch where the mesh changes is drawn at both levels, the near one dithering out as the far one dithers in.
extends RefCounted

const Ind := preload("res://addons/wuifwoud/forest_indirect.gd")


static func _chk(r: Dictionary, n: String, ok: bool) -> void:
	if ok:
		r["passed"] += 1
	else:
		r["failed"] += 1
		(r["details"] as Array).append("  ✗ " + n)


static func run() -> Dictionary:
	var r := {"name": "forest_lod_fade", "passed": 0, "failed": 0, "details": []}
	# 0.7 x (15, 40, 110), a shadow ring at 50 m and the cut at 260 m: bands [0, 10.5) LOD0, [10.5, 28) LOD1,
	# [28, 50) LOD2, [50, 77) LOD2 (the shadow split: the same mesh), [77, 260) LOD3.
	var bins: Array = Ind.plan_bins(260.0, [10.5, 28.0, 77.0], 50.0, 4)
	_chk(r, "the plan: five bands, the shadow split inside LOD2 (%s)" % str(bins.map(func(b): return [b["d0"], b["lod"]])),
		bins.size() == 5 and int(bins[2]["lod"]) == 2 and int(bins[3]["lod"]) == 2)
	var mask: int = Ind.fade_mask(bins)
	_chk(r, "the fade mask: the edges where the mesh changes (bands 0|1, 1|2, 3|4), never the shadow split (%s)" % String.num_int64(mask, 2),
		mask == 0b1011)
	_chk(r, "one level, no fades", Ind.fade_mask(Ind.plan_bins(260.0, [10.5, 28.0, 77.0], 50.0, 1)) == 0)

	# At the 28 m switch with share 0.1: the fade spans 25.2-30.8 m.
	var mid: Array = Ind.lod_fade_at(28.0, bins, mask, 0.1)
	_chk(r, "on the switch: drawn in both bands, halfway (%s)" % str(mid),
		mid.size() == 3 and int(mid[0]) == 1 and int(mid[1]) == 2 and is_equal_approx(float(mid[2]), 0.5))
	var lo: Array = Ind.lod_fade_at(25.3, bins, mask, 0.1)
	var hi: Array = Ind.lod_fade_at(30.7, bins, mask, 0.1)
	_chk(r, "inside the fade: the progress runs 0 to 1 across it (%s, %s)" % [str(lo), str(hi)],
		lo.size() == 3 and float(lo[2]) < 0.05 and hi.size() == 3 and float(hi[2]) > 0.95)
	_chk(r, "outside every fade: one band", Ind.lod_fade_at(20.0, bins, mask, 0.1).is_empty()
		and Ind.lod_fade_at(31.0, bins, mask, 0.1).is_empty())
	_chk(r, "the shadow split never fades", Ind.lod_fade_at(50.0, bins, mask, 0.1).is_empty())
	var far: Array = Ind.lod_fade_at(80.0, bins, mask, 0.1)
	_chk(r, "a switch past the shadow split pairs its own bands (%s)" % str(far),
		far.size() == 3 and int(far[0]) == 3 and int(far[1]) == 4)
	_chk(r, "share 0: no fades", Ind.lod_fade_at(28.0, bins, mask, 0.0).is_empty())
	# The encoding the shader reads off the instance's custom alpha (1 = no fade, the validity flag the tint keeps).
	_chk(r, "the encoding: near copy 2 + t, far copy 4 + t, either way still a valid tint (a >= 0.5)",
		is_equal_approx(Ind.fade_alpha(false, 0.25), 2.25) and is_equal_approx(Ind.fade_alpha(true, 0.25), 4.25))
	return r
