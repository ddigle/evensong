extends "res://tests/test_net_potions.gd"
## A torch thrown in a session (items/torch_throw.gd), in one process on test_net_combat's rig: the THROW request and the thrown event on the wire, what the
## host refuses, and what each machine sees of a guest's and of the host's own.

const TORCH: StringName = TorchThrow.TORCH

var seen: Dictionary[String, Array] = {}


func run() -> Array[String]:
	_check_wire()
	_check_reach()
	_check_flight()
	await _check_requests()
	await _check_guest_throws()
	await _check_host_throws()
	await _check_landing()
	return failures


# --- on the wire --------------------------------------------------------------------------------------

func _check_wire() -> void:
	var from: Vector2 = Combat.body_point(_feet(Vector2i(20, 20)))
	var lost: PackedStringArray = []
	for y: int in range(12, 29):
		for x: int in range(12, 29):
			var c: Vector2i = Vector2i(x, y)
			if not TorchThrow.reaches(_feet(Vector2i(20, 20)), c):
				continue
			var e: NetProtocol.ShotEvent = TorchThrow.event_of(3, from, c, 9000)
			var back: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_DUNGEON, [e] as Array[NetProtocol.ShotEvent]))
			if not back.ok or back.events.size() != 1 or not back.events[0].same_as(e) or back.events[0].item != TORCH or back.events[0].owner != 3 \
					or Aim.cell_of(back.events[0].target) != c:
				lost.append(str(c))
	check(lost.is_empty(), "every tile in reach comes over as itself (%s)" % ", ".join(lost))
	var t: NetProtocol.ShotEvent = TorchThrow.event_of(3, from, Vector2i(24, 20), 9000)
	var bytes: PackedByteArray = NetProtocol.encode_shots(Config.MAP_SURFACE, [t, t] as Array[NetProtocol.ShotEvent])
	check_eq(bytes.size(), 2 + 2 * NetProtocol.FLASK_THROW_SIZE, "as long as a bottle's")
	for item: StringName in [&"sword", &"plank", &"lantern"] as Array[StringName]:
		var c: PackedByteArray = bytes.duplicate()
		c[2 + 5] = ItemDB.index_of(item)
		var rest: NetProtocol.ShotEvents = NetProtocol.decode_shots(c)
		check(rest.ok and rest.strange == 1 and rest.events.size() == 1, "a thrown %s is left out, the torch after it counts" % item)
	var f: NetProtocol.InputFrame = _throw(Config.MAP_DUNGEON, Vector2i(24, 20), 2, TorchThrow.middle(Vector2i(24, 20)))
	f.seq = 7
	var sent: NetProtocol.InputPacket = NetProtocol.decode_inputs(NetProtocol.encode_inputs([f] as Array[NetProtocol.InputFrame]))
	check(sent.ok and sent.frames.size() == 1 and sent.frames[0].op == NetProtocol.Op.THROW and sent.frames[0].cell == f.cell and sent.frames[0].slot == 2, "the request names the tile")


## What the host takes for in reach is what a mouse can aim at.
func _check_reach() -> void:
	var feet: Vector2 = _feet(Vector2i(20, 20))
	var aimed: Dictionary[Vector2i, bool] = {}
	for i: int in 720:
		for far: float in [20.0, 40.0, 60.0, 75.0, 90.0, Config.TORCH_THROW_RANGE_PX, 400.0]:
			aimed[TorchThrow.aimed(feet, Combat.body_point(feet) + Vector2.from_angle(i * TAU / 720.0) * far)] = true
	aimed.erase(TorchThrow.NOWHERE)
	var off: PackedStringArray = []
	for c: Vector2i in aimed:
		if not TorchThrow.reaches(feet, c):
			off.append(str(c))
	check(aimed.size() > 60 and off.is_empty(), "every tile a throw is aimed at is in reach (%d; not: %s)" % [aimed.size(), ", ".join(off)])
	for c: Vector2i in [Vector2i(20, 20), Vector2i(21, 21), Vector2i(28, 20), Vector2i(20, 11), Vector2i(-1, -1)] as Array[Vector2i]:
		check(not TorchThrow.reaches(feet, c), "%s is not" % c)


## What is seen of it: a friend's starts with his arm (late) and is down at the same tick; it waits for the torch the host puts there, not for ever.
func _check_flight() -> void:
	var w: GameWorld = _world(Config.MAP_SURFACE, true)
	var from: Vector2 = Combat.body_point(w.data.altar_center_px() + Vector2(0, 80))
	var to: Vector2i = Aim.cell_of(from) + Vector2i(5, 0)
	var n: int = TorchThrow.ticks_to(from, to)
	for late: int in [0, 6, 500] as Array[int]:
		var f: TorchThrow.Flight = TorchThrow.Flight.new(w, from, to, late)
		var hidden: int = 0
		var ticks: int = 0
		while f.down == 0 and ticks < 200:
			check(not f.over(), "nothing stands there yet")
			ticks += 1
			hidden += int(not f.node.visible and not f.light.visible)
		check_eq(ticks, n, "%d late: down with the host's" % late)
		check(absi(hidden - mini(late, n / 2)) <= 1, "%d late: seen after %d ticks" % [late, hidden])
		var waited: int = 0
		if late == 0:
			w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, to, WorldData.PLACEABLE_TORCH))
			check(f.over(), "it stands there: over")
			w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, to, WorldData.PLACEABLE_NONE))
		else:
			while not f.over() and waited < 200:
				waited += 1
			check_between(float(waited), 20.0, 60.0, "none comes: it goes out (%d ticks)" % waited)
		f.gone()


# --- the host against what it is asked ----------------------------------------------------------------

func _check_requests() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var c: Client = await _join_quiet(r, 101, HERB, _feet(south_of_altar(r, 14)))
	var m: NetMember = hm(r, c)
	var p: Player = m.player
	give(m, TORCH, 3)
	var slot: int = slot_of(p.inventory, TORCH)
	var had: int = p.inventory.count_of(TORCH)
	var here: Vector2i = Aim.feet_cell(p.sim_position)
	var free: Vector2i = _free(p, here)
	check(free != TorchThrow.NOWHERE, "setup: a tile to throw to")
	var walled: Vector2i = here + (free - here).sign()
	for row: Array in [[here + Vector2i(1, 0), WorldItems.WHY_REACH, "a tile his hand reaches"], [here, WorldItems.WHY_REACH, "his own"],
			[here + Vector2i(0, 12), WorldItems.WHY_REACH, "too far"], [Vector2i(-9, 4), WorldItems.WHY_REACH, "off the map"]]:
		var to: Vector2i = row[0]
		_refused(r, m, _throw(Config.MAP_SURFACE, to, slot, TorchThrow.middle(to)), str(row[1]), str(row[2]))
	r.surface.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, walled, Walls.pack(Walls.KIND_ROCK, 0)))
	_refused(r, m, _throw(Config.MAP_SURFACE, free, slot, TorchThrow.middle(free)), TorchThrow.WHY_IN_THE_WAY, "a rock between")
	r.surface.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, walled, 0))
	r.surface.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, free, WorldData.PLACEABLE_TORCH))
	_refused(r, m, _throw(Config.MAP_SURFACE, free, slot, TorchThrow.middle(free)), WorldItems.tile_refusal(r.surface.data, free, false), "one stands there")
	r.surface.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, free, WorldData.PLACEABLE_NONE))
	check_eq([p.inventory.count_of(TORCH), r.host.torches.size(), p.action_anim], [had, 0, -1], "refused: none used, none in the air, no throw")
	p.start_action(RigData.Anim.SWORD, &"sword")
	_refused(r, m, _throw(Config.MAP_SURFACE, free, slot, TorchThrow.middle(free)), SessionHost.WHY_BUSY, "his hands are full")
	p.action_anim = -1
	check_eq(p.inventory.count_of(TORCH), had, "none used")
	# forty requests in forty frames: one throw
	for i: int in 40:
		_host_tick(r, m, _throw(Config.MAP_SURFACE, free, slot, TorchThrow.middle(free)))
	for i: int in 60:
		_host_tick(r, m, NetProtocol.InputFrame.new())
	check_eq([p.inventory.count_of(TORCH), r.surface.data.get_value(WorldData.Layer.PLACEABLE, free)], [had - 1, WorldData.PLACEABLE_TORCH], "forty requests: one torch, and it stands")
	_free_rig(r)


func _refused(r: Rig, m: NetMember, f: NetProtocol.InputFrame, why: String, label: String) -> void:
	var before: int = m.refused(why)
	_host_tick(r, m, f)
	check_eq(m.refused(why), before + 1, "%s: refused (%s)" % [label, why])


func _host_tick(r: Rig, m: NetMember, f: NetProtocol.InputFrame) -> void:
	host_frame(r, m, f)
	r.host._step_torches()


static func _free(p: Player, here: Vector2i) -> Vector2i:
	for off: Vector2i in [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(4, 4), Vector2i(-4, 4), Vector2i(0, -4)] as Array[Vector2i]:
		if TorchThrow.reaches(p.sim_position, here + off) and TorchThrow.refusal(p.data, p.sim_position, here + off).is_empty():
			return here + off
	return TorchThrow.NOWHERE


# --- what each machine sees ---------------------------------------------------------------------------

func _hear(who: String, s: NetSession) -> void:
	seen[who] = []
	s.torch_let_go.connect(func(map: int, from: Vector2, cell: Vector2i, mine: bool, late: int) -> void: seen[who].append([map, from.round(), cell, mine, late > 0]))


static func _far_click(at: Vector2) -> NetBot.Action:
	var a: NetBot.Action = click_at(at)
	a.far = true
	return a


func _check_guest_throws() -> void:
	var r: Rig = _rig("miner")
	r.delay = 3
	await await_frames(1)
	var c: Client = _join(r, 101, "paladin", _feet(south_of_altar(r, 14)), false)
	var c2: Client = _join(r, 102, "archer", _feet(south_of_altar(r, 12)), false)
	var m: NetMember = hm(r, c)
	give(m, TORCH, 2)
	_tick(r, 12)
	var mine: Player = c.s.local.player
	var slot: int = slot_of(mine.inventory, TORCH)
	m.player.inventory.select(slot)
	mine.inventory.select(slot)
	var had: int = mine.inventory.count_of(TORCH)
	var to: Vector2i = _free(mine, Aim.feet_cell(mine.sim_position))
	_hear("host", r.s)
	_hear("thrower", c.s)
	_hear("friend", c2.s)
	press(r, null, c, _far_click(TorchThrow.middle(to)))
	check_eq(c.s.client.prediction.sim.action, RigData.Anim.THROW, "it begins on his own screen at once")
	var left: int = tick_until(r, func() -> bool: return not seen["thrower"].is_empty(), 60)
	check(seen["host"].is_empty() and seen["friend"].is_empty(), "and leaves his hand there first")
	check_eq(left, Player.impact_tick_of(TORCH, RigData.Anim.THROW), "on the throw's own frame")
	tick_until(r, func() -> bool: return not seen["friend"].is_empty(), 60)
	var from: Vector2 = Combat.body_point(mine.sim_position).round()
	check_eq(seen["thrower"], [[Config.MAP_SURFACE, from, to, true, false]], "the thrower sees it go")
	check_eq(seen["host"], [[Config.MAP_SURFACE, from, to, false, false]], "the host too")
	check_eq(seen["friend"], [[Config.MAP_SURFACE, from, to, false, true]], "and the friend, with the arm he sees")
	check_eq(r.surface.data.get_value(WorldData.Layer.PLACEABLE, to), WorldData.PLACEABLE_NONE, "in the air it stands nowhere")
	tick_until(r, func() -> bool: return c2.surface.data.get_value(WorldData.Layer.PLACEABLE, to) == WorldData.PLACEABLE_TORCH, 60)
	_tick(r, 40)
	check_eq([r.surface, c.surface, c2.surface].map(func(w: GameWorld) -> int: return w.data.get_value(WorldData.Layer.PLACEABLE, to)),
		[WorldData.PLACEABLE_TORCH, WorldData.PLACEABLE_TORCH, WorldData.PLACEABLE_TORCH], "it stands on every machine")
	check_eq([m.player.inventory.count_of(TORCH), mine.inventory.count_of(TORCH)], [had - 1, had - 1], "one of his used, in both bags")
	check_eq([seen["thrower"].size(), seen["host"].size(), seen["friend"].size()], [1, 1, 1], "each once")
	# a friend holds one as this machine sees him
	draw_at_rig_time(r, c2)
	var shown: Player = null
	for s: int in c2.s.members:
		if c2.s.members[s].player != c2.s.local.player and s == m.slot:
			shown = c2.s.members[s].player
	for i: int in 20:
		shown._step_torch_glow()
	check(shown.held_from_state and shown.torch_glow == 1.0, "the friend's screen has the light of the next one in his hand")
	# a throw nothing comes of: something is put there while his arm is up
	var to2: Vector2i = _free(mine, Aim.feet_cell(mine.sim_position))
	press(r, null, c, _far_click(TorchThrow.middle(to2)))
	_tick(r, 8)
	r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, to2, Walls.pack(Walls.KIND_ROCK, 0)), Config.MAP_SURFACE)
	_tick(r, 80)
	check_eq([m.player.inventory.count_of(TORCH), mine.inventory.count_of(TORCH), seen["friend"].size()], [had - 1, had - 1, 1], "refused as it leaves the hand: he keeps it, nobody else sees one")
	check_prediction("a thrown torch", c)
	check_eq([c.s.client.bad_combat, c2.s.client.bad_combat, c2.s.client.combat.strange], [0, 0, 0], "no message was refused")
	_free_rig(r)


func _check_host_throws() -> void:
	var r: Rig = _rig("miner")
	await await_frames(1)
	var c: Client = _join(r, 101, "paladin", _feet(south_of_altar(r, 12)), false)
	var hp: Player = r.s.local.player
	hp.teleport(_feet(south_of_altar(r, 14)))
	give(r.s.local, TORCH, 1)
	hp.inventory.select(slot_of(hp.inventory, TORCH))
	_tick(r, 4)
	var had: int = hp.inventory.count_of(TORCH)
	var to: Vector2i = _free(hp, Aim.feet_cell(hp.sim_position))
	_hear("host", r.s)
	_hear("guest", c.s)
	press(r, _far_click(TorchThrow.middle(to)))
	_tick(r, 90)
	check_eq(seen["host"].map(func(e: Array) -> Array: return e.slice(2, 4)), [[to, true]], "the host's own")
	check_eq(seen["guest"].map(func(e: Array) -> Array: return e.slice(2, 4)), [[to, false]], "his guest sees it")
	check_eq([hp.inventory.count_of(TORCH), r.surface.data.get_value(WorldData.Layer.PLACEABLE, to), c.surface.data.get_value(WorldData.Layer.PLACEABLE, to)],
		[had - 1, WorldData.PLACEABLE_TORCH, WorldData.PLACEABLE_TORCH], "one used, it stands for both")
	# not far: beside him it goes down as ever
	press(r, click_at(hp.sim_position + Vector2(0, 14)))
	_tick(r, 4)
	check_eq(seen["host"].size(), 1, "without Shift nothing is thrown")
	_free_rig(r)


## In the air when the world is written, when its thrower leaves, when something takes its tile: no torch is lost, none is made.
func _check_landing() -> void:
	for how: String in ["saved", "taken", "taken_left", "taken_other"] as Array[String]:
		var r: Rig = _rig("miner")
		await await_frames(1)
		var c: Client = _join(r, 101, "paladin", _feet(south_of_altar(r, 14)), false)
		var m: NetMember = hm(r, c)
		give(m, TORCH, 1)
		_tick(r, 6)
		var p: Player = m.player
		var slot: int = slot_of(p.inventory, TORCH)
		p.inventory.select(slot)
		c.s.local.player.inventory.select(slot)
		var had: int = p.inventory.count_of(TORCH)
		var stood: int = _torches_on(r.surface.data)
		var to: Vector2i = _free(p, Aim.feet_cell(p.sim_position))
		press(r, null, c, _far_click(TorchThrow.middle(to)))
		tick_until(r, func() -> bool: return not r.host.torches.is_empty(), 60)
		check_eq([r.host.torches.size(), p.inventory.count_of(TORCH)], [1, had - 1], "%s: setup: in the air" % how)
		if how != "saved":
			r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, to, Walls.pack(Walls.KIND_ROCK, 0)), Config.MAP_SURFACE)
		if how == "taken_left":
			c.ticking = false
			r.host.on_peer_disconnected(101)
		if how == "taken_other":
			r.host.torches[0].by = r.s.local.player.get_instance_id()  # his slot has another player by now
		r.host.land_torches()
		check(r.host.torches.is_empty(), "%s: none is in the air" % how)
		var lies: int = 0
		for id: int in r.surface.data.drops:
			lies += r.surface.data.drops[id].count if r.surface.data.drops[id].item == TORCH else 0
		check_eq([_torches_on(r.surface.data) - stood, lies, p.inventory.count_of(TORCH) if how != "taken_left" else -1],
			{"saved": [1, 0, had - 1], "taken": [0, 0, had], "taken_left": [0, 1, -1], "taken_other": [0, 1, had - 1]}[how], "%s: it stands, he has it back, or it lies there" % how)
		if how == "taken":
			_tick(r, 20)
			check_eq(c.s.local.player.inventory.count_of(TORCH), had, "and his own screen has it back in the bag")
		_free_rig(r)


static func _torches_on(d: WorldData) -> int:
	return d.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_TORCH)
