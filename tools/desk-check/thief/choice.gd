extends "film.gd"
## Films the thief's two for key 3 (docs/design/combat.md "시프"; ThiefScenes): is it seen whom his shadow cuts first and whom last, and that with two there it
## ends with two? Is a blow the husk took seen as one that struck the husk, not one that did nothing? Is it seen when its two seconds are over?
## For list.txt:
##   script|choice.gd|--test-thief --test-choice --test-no-spawns --test-no-creatures --weather=clear
## and with --map=new too: the new village is seen from nearer.
## Pictures: OUT/thief_<day|night>_<what>.png: five_<ticks since the key was pressed>, two_<ticks>, husk_<ticks>, struck_<ticks since the blow>, out_<ticks to
## the end of it, less than none: after>, panel. The FILM lines: who lost what on which tick, and how long he stood.

const CHAIN: PackedInt32Array = [4, 9, 13, 21, 29, 37, 44, 52, 66]
const PAIR: PackedInt32Array = [9, 13, 21, 30, 42]
const ON: PackedInt32Array = [6, 14, 30]
const STRUCK: PackedInt32Array = [2, 6, 12, 20, 34]
const OUT: PackedInt32Array = [40, 16, -3, -10, -20, -34]
## Where the five stand from him: round him, so that the way from one to the next turns.
const FIVE: Array[Vector2] = [Vector2(34, -22), Vector2(56, 8), Vector2(26, 30), Vector2(-14, 38), Vector2(-42, 14)]


func _turn(name: String) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	p.inventory.select(Main.weapon_slot(p.inventory, p.class_id()))
	await _chain(name, "five", FIVE, CHAIN)
	await _chain(name, "two", FIVE.slice(0, 2), PAIR)
	_main.keep_choice(p, Thief.HUSK)
	p.skills.cooldowns[Skills.Slot.CHOICE] = 0
	var spots: Array[Vector2] = [p.sim_position + Vector2(18, 4), p.sim_position + Vector2(-24, 14)]
	var foes: Array[HereticSim] = _stand(a, spots)
	p.skills.resource = 60
	await _wait(foes, spots, 60)
	var from: int = await _press(foes, spots)
	await _series(name, "husk", ON, from, foes, spots)
	p.take_hit(10, true, false, Element.Hit.BLOW)
	from = Engine.get_physics_frames()
	await _series(name, "struck", STRUCK.slice(0, 1), from, foes, spots)
	print("FILM thief %s struck: hp=%d run=%d husks=%d the foes stop for %s more" % [name, p.vitals.hp, p.skills.resource, p.skills.sheds, foes.map(func(h: HereticSim) -> int: return h.stun_ticks)])
	await _series(name, "struck", STRUCK.slice(1), from, foes, spots)
	await _wait(foes, spots, 40)
	p.skills.cooldowns[Skills.Slot.CHOICE] = 0
	await _press(foes, spots)
	while p.skills.husk == 0:
		await physics_frame
	var ends: int = Engine.get_physics_frames() + p.skills.husk
	for left: int in OUT:
		while Engine.get_physics_frames() < ends - left:
			_all(foes, spots)
			await process_frame
		await _shot("%s_out_%02d" % [name, left])
	print("FILM thief %s out: husk=%d husks=%d" % [name, p.skills.husk, p.skills.sheds])
	_main.keep_choice(p, Thief.CHAIN)
	a.heretics.clear()
	_main.hud.choice.open_for(p)
	await _wait([], [], 4)
	await _shot("%s_panel" % name)
	_main.hud.choice.visible = false


func _chain(name: String, what: String, from_him: Array[Vector2], ages: PackedInt32Array) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	_main.keep_choice(p, Thief.CHAIN)
	p.skills.cooldowns[Skills.Slot.CHOICE] = 0
	p.skills.resource = 0
	var spots: Array[Vector2] = []
	for off: Vector2 in from_him:
		spots.append(p.sim_position + off)
	var foes: Array[HereticSim] = _stand(a, spots)
	p.test_aim = from_him[0] - Vector2(0.0, 6.0)
	await _wait(foes, spots, 60)
	var had: Array[int] = []
	for h: HereticSim in foes:
		had.append(h.hp)
	var from: int = await _press(foes, spots)
	var free: Array[int] = []
	var told: Callable = func() -> void:
		if free.is_empty() and p.action_skill == Thief.CHAIN and not p.mid_action():
			free.append(Engine.get_physics_frames() - from)
		for i: int in foes.size():
			if foes[i].hp != had[i]:
				print("FILM thief %s %s: tick %d foe %d loses %d, run=%d" % [name, what, Engine.get_physics_frames() - from, i + 1, had[i] - foes[i].hp, p.skills.resource])
				had[i] = foes[i].hp
	physics_frame.connect(told)
	await _series(name, what, ages, from, foes, spots)
	print("FILM thief %s %s: free on tick %s" % [name, what, free])
	physics_frame.disconnect(told)
	a.heretics.clear()
	await _wait([], [], 60)


func _stand(a: Arena, spots: Array[Vector2]) -> Array[HereticSim]:
	var out: Array[HereticSim] = []
	for at: Vector2 in spots:
		out.append(a.spawn_heretic(at))
		out[-1].hp = 100000
	return out


## Key 3, down for a few frames. Returns the tick it was pressed on.
func _press(foes: Array[HereticSim], spots: Array[Vector2]) -> int:
	Input.action_press(&"skill_3")
	var from: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() < from + 3:
		_all(foes, spots)
		await process_frame
	Input.action_release(&"skill_3")
	return from


func _series(name: String, what: String, ages: PackedInt32Array, from: int, foes: Array[HereticSim], spots: Array[Vector2]) -> void:
	for age: int in ages:
		while Engine.get_physics_frames() < from + age:
			_all(foes, spots)
			await process_frame
		await _shot("%s_%s_%02d" % [name, what, age])


func _wait(foes: Array, spots: Array, frames: int) -> void:
	for i: int in frames:
		for k: int in foes.size():
			var h: HereticSim = foes[k]
			var at: Vector2 = spots[k]
			_hold(h, at)
		await process_frame


func _all(foes: Array[HereticSim], spots: Array[Vector2]) -> void:
	for i: int in foes.size():
		_hold(foes[i], spots[i])
