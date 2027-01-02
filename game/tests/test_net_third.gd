extends "res://tests/test_net_deep.gd"
## The third dungeon in a session whose host has it, in one process: its entrance is sealed for a guest till the altar's tier 2; down there he gets the host's
## map, and up the stairs he stands before that entrance. A host without one never sends it.


func run() -> Array[String]:
	var h: KindsTest = KindsTest.new()
	h.tree = tree
	h.rig_dungeon2 = true
	h.rig_dungeon3 = true
	h.rig_spread = true
	await _check_third(h)
	h.rig_dungeon3 = false
	var r: NetCombatTest.Rig = h._rig(PALADIN)
	check(not SurfaceGen.entrance3_rect(r.surface.data).has_area() and not r.host.arenas.has(Config.MAP_DUNGEON3), "a host's world without it gets none")
	h._free_rig(r)
	h.cleanup()
	failures.append_array(h.failures)
	return failures


func _check_third(h: KindsTest) -> void:
	var r: NetCombatTest.Rig = h._rig(PALADIN)
	await h.await_frames(1)
	var way: Rect2i = SurfaceGen.entrance3_rect(r.surface.data)
	if not check(way.has_area() and r.host.arenas.has(Config.MAP_DUNGEON3), "the host has the third entrance and dungeon"):
		h._free_rig(r)
		return
	check(r.host.world_progress().raise_altar(), "the altar at tier 1")
	r.surface.altar_tier_changed()
	var before: Vector2 = r.surface.arrival_point(Config.MAP_DUNGEON3)
	var c: NetCombatTest.Client = h._join(r, 201, MINER, before)
	var m: NetMember = h.hm(r, c)
	var gate: Vector2i = portal_near(r.surface.data, before, Config.MAP_DUNGEON3)
	if not check(gate != Walls.NO_CELL and c.s.active, "the guest stands before it (%s)" % gate):
		h._free_rig(r)
		return
	press_f(h, r, c, gate)
	h._tick(r, 8)
	check(m.map_id == Config.MAP_SURFACE and m.refused(WorldItems.WHY_SEALED) == 1, "tier 1: sealed (%s)" % m.ops_refused)
	check(r.host.world_progress().raise_altar() and r.host.world_progress().altar_tier == Config.ENTRANCE3_TIER, "the altar up to tier 2")
	r.surface.altar_tier_changed()
	h._tick(r, 6)
	check(c.surface.data.open_to(Config.MAP_DUNGEON3), "open on the guest's map too")
	check(r.host.collection().third and c.s.client.collection.third, "the third tier's entries on both")
	press_f(h, r, c, gate)
	var t: int = h.tick_until(r, func() -> bool: return c.s.local.map_id == Config.MAP_DUNGEON3, 120)
	h._tick(r, 4)
	var arrival: Vector2 = DungeonGen.arrival_point(r.dungeon3.data)
	check(t < 120 and m.map_id == Config.MAP_DUNGEON3 and c.s.local.player.sim_position == arrival, "down at its arrival point (%s)" % c.s.local.player.sim_position)
	check(c.dungeon3.data != null and c.dungeon3.data.content_hash() == r.dungeon3.data.content_hash() and DungeonGen.lava_pools(c.dungeon3.data).size() > 0, "with the host's third dungeon, lava and all")
	var boss: BossFight = r.host.arenas[Config.MAP_DUNGEON3].boss
	var mirror: BossFight = c.s.client.combat.arena.boss
	check(boss != null and boss.id == BossSim.DEMON and mirror != null and mirror.id == BossSim.DEMON and mirror.site().describe() == boss.site().describe(),
		"its boss asleep in the same room, for the host and for him")
	var stairs: Vector2i = portal_near(r.dungeon3.data, arrival, Config.MAP_SURFACE)
	h._tick(r, Config.NET_OP_INTERVAL_TICKS)
	press_f(h, r, c, stairs)
	t = h.tick_until(r, func() -> bool: return c.s.local.map_id == Config.MAP_SURFACE, 120)
	h._tick(r, 4)
	check(t < 120 and m.player.sim_position == before and c.s.local.player.sim_position == before, "up the stairs: before its own entrance (%s)" % m.player.sim_position)
	h.check_prediction("entrance 3", c)
	h._free_rig(r)
