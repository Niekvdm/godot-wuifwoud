# Copyright (c) 2026 Digitzone
# SPDX-License-Identifier: MIT
extends RefCounted
## The height pump's region cache sized by the machine: ForestSpawner.pump_budget_mb is physical RAM / 48 within
## PUMP_BUDGET_MB (the floor: what every machine had before) and PUMP_BUDGET_MAX_MB; _pump_slots caps the slots at what
## the card ring needs and at the budget.
##   1. the budget: unknown RAM and 8 GB get the floor, 16 GB RAM / 48, 64 GB the ceiling;
##   2. the slots on 1024 m regions of 4 MB with a 3100 m ring (81 regions needed): 64 at the old flat 256 MB, all 81
##      with a 16 GB budget, still 81 (not more) with the ceiling;
##   3. small regions (512 px at spacing 2: 1 MB each) are capped by the ring, not the budget.
##
## Run with a unit-suite runner: static run() returns {name, passed, failed, details}.

const Spawner := preload("res://addons/wuifwoud/forest_spawner.gd")
const GB := 1024 * 1024 * 1024


static func _chk(r: Dictionary, name: String, ok: bool) -> void:
	if ok:
		r.passed += 1
		r.details.append("✓ " + name)
	else:
		r.failed += 1
		r.details.append("✗ " + name)


static func run() -> Dictionary:
	var r := {"name": "forest_pump_budget", "passed": 0, "failed": 0, "details": []}
	var floor_mb: float = Spawner.PUMP_BUDGET_MB
	var ceil_mb: float = Spawner.PUMP_BUDGET_MAX_MB
	_chk(r, "1. unknown RAM: the floor (%.0f MB)" % Spawner.pump_budget_mb(0), is_equal_approx(Spawner.pump_budget_mb(0), floor_mb))
	_chk(r, "1. 8 GB: the floor (%.0f MB)" % Spawner.pump_budget_mb(8 * GB), is_equal_approx(Spawner.pump_budget_mb(8 * GB), floor_mb))
	_chk(r, "1. 16 GB: RAM / 48 = 341.3 MB (%.1f)" % Spawner.pump_budget_mb(16 * GB),
			is_equal_approx(Spawner.pump_budget_mb(16 * GB), 16.0 * 1024.0 / 48.0))
	_chk(r, "1. 64 GB: the ceiling (%.0f MB)" % Spawner.pump_budget_mb(64 * GB), is_equal_approx(Spawner.pump_budget_mb(64 * GB), ceil_mb))
	var old_slots: int = Spawner._pump_slots(1024, 1024.0, 3100.0, floor_mb)
	var slots_16: int = Spawner._pump_slots(1024, 1024.0, 3100.0, Spawner.pump_budget_mb(16 * GB))
	var slots_64: int = Spawner._pump_slots(1024, 1024.0, 3100.0, Spawner.pump_budget_mb(64 * GB))
	_chk(r, "2. 1024 m regions, 3100 m ring: the old flat budget had %d slots (64)" % old_slots, old_slots == 64)
	_chk(r, "2. a 16 GB machine holds the ring's 81 regions (%d)" % slots_16, slots_16 == 81)
	_chk(r, "2. the ceiling still stops at the ring's 81 (%d)" % slots_64, slots_64 == 81)
	var small: int = Spawner._pump_slots(512, 1024.0, 3100.0, floor_mb)
	_chk(r, "3. 1 MB regions: capped by the ring (81), not the budget (%d)" % small, small == 81)
	return r
