extends "res://tests/base_test.gd"
## tools/player_bot.gd, what the balance is measured with (docs/design/balance.md): what he sees coming is what the arena does. For every kind of foe that
## strikes, from eight sides and with him stepped aside by so much: a blow that lands had been seen, about when it lands, and one seen does land
## but for those along the edge.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const PlayerBot := preload("res://tools/player_bot.gd")
const FAR: Dictionary[StringName, float] = {&"knife": 20.0, &"crossbow": 90.0, &"firebomb": 80.0, &"flagellant": 80.0, &"hound": 40.0, &"bloated": 20.0, &"root": 90.0}
const ASIDE: Array[float] = [0.0, 6.0, 12.0, 18.0, 26.0]
const LATE: int = 4


func run() -> Array[String]:
	for kind: StringName in FAR:
		var landed: int = 0
		var unseen: int = 0
		var alarms: int = 0
		var off: int = 0
		for turn: int in 8:
			for aside: float in ASIDE:
				var way: Vector2 = Vector2.RIGHT.rotated(turn * TAU / 8.0)
				var got: Vector2i = _blow(kind, way, aside)
				landed += int(got.y >= 0)
				unseen += int(got.y >= 0 and got.x < 0)
				alarms += int(got.y < 0 and got.x >= 0)
				off += int(got.y >= 0 and got.x >= 0 and absi(got.y - got.x) > LATE)
		check(landed >= 8, "%s: %d of 40 land" % [kind, landed])
		check_eq(unseen, 0, "%s: every blow that lands was seen" % kind)
		check_eq(off, 0, "%s: and when it lands" % kind)
		check(alarms <= 10, "%s: %d seen that did not land" % [kind, alarms])
	return failures


## One attack of a `kind`, `way` toward him, on him `aside` px to the side of where he stood when it began: in how many ticks he thinks he is hit (-1: he
## does not), looking PlayerBot.REACT ticks after it began, and in how many he is (-1: he is not).
func _blow(kind: StringName, way: Vector2, aside: float) -> Vector2i:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(Vector2(320, 320), kind)
	var p: Player = Player.new()
	p.setup(d, "paladin", h.pos + way * FAR[kind])
	p.inventory.add(&"sword", 1)
	var wrong: String = PlayerBot.dress(p, "basic", {})
	check(wrong.is_empty(), wrong)
	var bot: PlayerBot = PlayerBot.new(null, a, p, "ordinary", "basic", 1)
	a._start_attack(h, p.sim_position - h.pos)
	h.attack_at = p.sim_position
	h.has_target = true
	h.target_id = p.get_instance_id()
	p.teleport(p.sim_position + way.orthogonal() * aside)
	var sees: int = -1
	var hit: int = -1
	var ps: Array[Player] = [p]
	for t: int in 105:
		if t == PlayerBot.REACT:
			var due: int = bot.due_now()
			sees = due if due < 999 else -1
		bot.fight.hurts = 0
		a.step(ps)
		if bot.fight.hurts > 0:
			hit = t - PlayerBot.REACT
			break
	p.free()
	return Vector2i(sees, hit)
