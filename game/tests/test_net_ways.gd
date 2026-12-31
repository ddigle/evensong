extends "res://tests/test_net_potions.gd"
## Which of the eight ways another is shown looking (WayShown; test_turned has one's own): a blow's way comes with his state, a step to the side of the rules'
## four; where he walks is seen; and a machine's own player looks as alone. What is drawn of it needs a picture with the ground turned.


func run() -> Array[String]:
	var was: MapCam = MapCam.now
	MapCam.now = MapCam.new(30.0, 28.0, 1.0, 1.0, 0.6, MapCam.SHARE).turned_by(1)
	await _check_ways()
	MapCam.now = was
	return failures


static func _act(to: Vector2i, at: Vector2, strikes: bool) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.mouse = at + Vector2(to).normalized() * 60.0 + Combat.lifted(14.0)
	if strikes:
		a.aiming = true  # else the rig puts the mouse on his feet (_tick)
		a.use_pressed = true
	else:
		a.dir = to
	return a


## The watching machine `w` draws member `slot` as it does every frame, a little behind.
static func _draw(w: Client, slot: int, t: float) -> Player:
	var m: NetMember = w.s.members[slot]
	var smp: Interpolation.Snap = m.interp.sample(t)
	m.player.look_told(smp)
	m.player.show_state(smp.pos, smp.facing, smp.walking, false, smp.action, smp.action_tick, smp.vitals, smp.channel)
	return m.player


func _check_ways() -> void:
	const PICTURES: Dictionary[Vector2i, int] = {Vector2i.RIGHT: RigData.Dir.EAST, Vector2i.LEFT: RigData.Dir.WEST, Vector2i.UP: RigData.Dir.NORTH,
		Vector2i.DOWN: RigData.Dir.SOUTH}
	var r: Rig = _rig(HERB, false, {"paladin": 100})
	await await_frames(1)
	var c: Client = _join(r, 101, "paladin", Arena.spawn_feet(south_of_altar(r, 5)), false)
	var w: Client = _join(r, 102, "archer", Arena.spawn_feet(south_of_altar(r, 8)), false)
	var m: NetMember = hm(r, c)
	m.player.inventory.clear()
	m.player.inventory.slots[0] = ItemStack.new(&"sword", 1, ItemDB.Grade.NONE)
	m.player.inventory.select(0)
	m.inventory_dirty = true
	_tick(r, 40)
	var mine: Player = c.s.local.player
	var swing: int = PlayerSim.action_ticks(RigData.Anim.SWORD)
	for before: int in 2:  # whichever way he came
		for i: int in 8:
			var seen: Vector2i = Aim.SECTOR_OFFSETS[i * 3 % 8 if before == 0 else 7 - i]
			var way: Vector2i = MapCam.now.key(seen)
			var sector: int = Aim.sector(Vector2(way))
			var what: String = "%s of the picture" % seen
			press(r, null, c, _act(way, mine.sim_position, true))
			check_eq(mine.shown.sector, sector, what + ": he strikes there on his own machine")
			var right: int = 0
			var drawn: int = 0
			for t: int in swing + 20:
				_tick(r)
				var p: Player = _draw(w, m.slot, float(r.s.tick - 8))
				if p.action_anim == RigData.Anim.SWORD:
					drawn += 1
					right += int(p.shown.sector == sector and (not PICTURES.has(seen) or p.character.direction == PICTURES[seen]))
			check(drawn > swing - 8 and right == drawn, "%s: another sees it go there, from its first frame to its last (%d of %d)" % [what, right, drawn])
			check(m.player.shown.sector == sector and m.player.looks() == way, what + ": and the host")
			var from: Vector2 = mine.sim_position
			for t: int in 24:
				press(r, null, c, _act(way, mine.sim_position, false))
				_draw(w, m.slot, float(r.s.tick - 8))
			check(from.distance_to(mine.sim_position) > 6.0, "setup: there is room")
			check(mine.shown.sector == sector and w.s.members[m.slot].player.shown.sector == sector, "%s: he is seen to walk there (%d and %d for %d)" % [what, mine.shown.sector,
				w.s.members[m.slot].player.shown.sector, sector])
			_tick(r, 20)
