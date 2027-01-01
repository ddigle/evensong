extends "res://tests/base_test.gd"
## The red edges of little HP (ui/low_hp.gd): when they are there, how they beat and rest, and that the middle of the screen stays clear.

const C := preload("res://tests/test_combat.gd")


func run() -> Array[String]:
	check_eq([LowHp.strength(LowHp.AT + 1, 0), LowHp.strength(0, 0), LowHp.strength(Config.PLAYER_HP_MAX, 99999)], [0.0, 0.0, 0.0], "none with more left, nor with nothing")
	check(LowHp.AT >= Config.REVIVE_HP and LowHp.AT > BossSim.attack_int(BossSim.Attack.CLEAVE, "damage"), "raised by a friend, or one blow of the leader's from the end: there")
	for hp: int in [1, 10, LowHp.AT]:
		var most: float = LowHp.strength(hp, 0)
		var rest: float = LowHp.strength(hp, LowHp.FRESH_MS)
		check(is_equal_approx(most, LowHp.strength(hp, LowHp.BEAT_MS)) and rest > 0.0 and rest < most / 2.0 and is_equal_approx(rest, LowHp.strength(hp, LowHp.FRESH_MS * 9)),
			"%d HP: it beats (%.2f), then rests (%.2f)" % [hp, most, rest])
		check(absf(LowHp.strength(hp, LowHp.FRESH_MS - 1) - rest) < 0.01, "%d HP: with no jump between" % hp)
	check(LowHp.strength(1, 0) > LowHp.strength(LowHp.AT, 0), "the less, the stronger")
	for view: Vector2i in [Vector2i(480, 270), Vector2i(640, 270)]:
		for even: bool in [false, true]:
			var img: Image = LowHp.picture(view, LowHp.depth, even)
			var clear: Rect2i = Rect2i(Vector2i.ZERO, view).grow(-2 * LowHp.depth)
			check(img.get_size() == view and img.get_region(clear).is_invisible(), "%s: the middle is clear" % view)
			for at: Vector2i in [Vector2i(view.x / 2, 0), Vector2i(view.x / 2, view.y - 1), Vector2i(0, view.y / 2), Vector2i(view.x - 1, view.y / 2), Vector2i.ZERO, view - Vector2i.ONE]:
				check(img.get_pixelv(at).a > 0.9, "%s: red at %s" % [view, at])
	var fades: Image = LowHp.picture(Vector2i(640, 360), LowHp.depth, true)
	for x: int in LowHp.depth * 2 + 2:
		for y: int in [180, 181]:
			check(fades.get_pixel(x, y).a >= fades.get_pixel(x + 1, y).a and fades.get_pixel(x, y).a == fades.get_pixel(639 - x, y).a, "no net where the picture is of whole dots: less and less from the edge in")
	var hud: Hud = Hud.new()
	add_node(hud)
	var p: Player = Player.new()
	add_node(p)
	p.setup(C.open_world(Vector2i(40, 30)), "paladin", Vector2(160, 160))
	hud.bind(p.inventory)
	hud.bind_player(p)
	var seen: Array[bool] = []
	for hp: int in [100, LowHp.AT, 5, LowHp.AT + 1, 5]:
		p.vitals.hp = hp
		hud.low_hp._process(0.0)
		seen.append(hud.low_hp.visible)
	p.take_hit(Config.PLAYER_HP_MAX)
	hud.low_hp._process(0.0)
	seen.append(hud.low_hp.visible)
	check_eq(seen, [false, true, true, false, true, false] as Array[bool], "there from %d HP down, gone when healed or down" % LowHp.AT)
	hud.bind_player(null)
	hud.low_hp._process(0.0)
	check(not hud.low_hp.visible and hud.get_child(0) == hud.low_hp, "nobody: none; it lies under all the HUD draws")
	return failures
