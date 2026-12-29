extends "film.gd"
## Films the elites with a name of their own and the chapel (docs/design/foes.md, 발굴 1 and 4) on both screens. For marks.txt, two lines that start together:
##   script|marks.gd|--host=24664 --net-start=1 --map=new --seed=2 --class=paladin --test-no-creatures --weather=clear --bot=wait:99999
##   script|marks2.gd|--join=127.0.0.1:24664 --class=archer --weather=clear --bot=wait:99999
## Seed 2 has a chapel on the new map and on the old (without --map=new); of the new maps about one in twelve has none, seed 1 for one.
## Pictures, OUT/<host | client>_<firebomb | bloated | priest>.png: its trick under way, its name over it, the same circles on both screens;
## seen_<ticks>: the priest at prayer, his ring closing; done_<ticks>: the prayer's end.

const TRICKS: Array[StringName] = [HereticSim.FIREBOMB, HereticSim.BLOATED, HereticSim.PRIEST]


func _play() -> void:
	var a: Arena = _main.net.host.arenas[Config.MAP_DUNGEON] if _who == "host" else null
	var at: Vector2 = Vector2.ZERO
	if a != null and a.chapel == null:
		print("FILM %s: no chapel in this dungeon (seed %d): another --seed" % [_who, a.data.world_seed])
		return
	if a != null:
		a.spawning = false
		a.heretics.clear()
		at = a.chapel.gather_for_test(a)
		a.heretics.clear()
		a.chapel._over()
		_stand(at)
	await _wait(180)
	for kind: StringName in TRICKS:
		if a != null:
			_put(a, kind)
		await _trick(kind)
		if a != null:
			await _wait(30)  # the guest sees it a little later
			a.heretics.clear()
		await _wait(120)
	if a != null:
		a.chapel.gather_for_test(a)
		_stand(at)
	await _film(NetProtocol.Note.CHAPEL_SEEN, "seen", [10, 300, 600])
	await _film(NetProtocol.Note.CHAPEL_DONE, "done", [10])


func _stand(at: Vector2) -> void:
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		if m.map_id != Config.MAP_DUNGEON:
			_main.net.host.move_to_map(m, Config.MAP_DUNGEON)
		m.player.teleport(at)


## A named elite of `kind` by the players; for a priest one just fallen beside him.
func _put(a: Arena, kind: StringName) -> void:
	var middle: Vector2 = Arena.spawn_feet(a.chapel.floor.get_center())
	var at: Vector2 = middle.move_toward(_main.player.sim_position, 24.0) if kind != HereticSim.FIREBOMB else _main.player.sim_position.move_toward(middle, 32.0)  # it lays its fires round itself with somebody by it
	var h: HereticSim = a.spawn_heretic(at, kind, true)
	h.trick = true
	if kind == HereticSim.PRIEST:
		var fallen: HereticSim = a.spawn_heretic(h.pos + Vector2(24.0, 0.0))
		a.hit_heretic(fallen, 9999)


func _trick(kind: StringName) -> void:
	for i: int in 900:
		for h: HereticSim in _main.arena_here().heretics if _main.arena_here() != null else [] as Array[HereticSim]:
			if h.kind == kind and h.trick_fill() > 0.6:
				print("FILM %s %s: %s, fill %.2f, marks %s" % [_who, kind, h.describe(), h.trick_fill(), _main.arena_here().trick_marks(h)])
				await _shot("%s_%s" % [_who, kind])
				return
		await _turn()
	print("FILM %s: never saw the trick of %s" % [_who, kind])
