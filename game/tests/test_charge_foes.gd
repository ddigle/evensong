extends "res://tests/base_test.gd"
## Config.CHARGE_HURTS_FOES (docs/design/foes.md "적끼리 맞는다"): a flagellant's run hurts those of its own it runs through, once each, and goes on.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")


func run() -> Array[String]:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	for kind: StringName in [HereticSim.FLAGELLANT, HereticSim.HOUND]:
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), kind)
		var p: Player = Player.new()
		add_node(p)
		p.setup(d, "paladin", h.pos + Vector2(40, 0))
		var ps: Array[Player] = [p]
		K.ticks(a, ps, 1)
		check(h.telegraphing(), "it crouches (%s)" % kind)
		var hit: HereticSim = a.spawn_heretic(h.pos + Vector2(24, 6), HereticSim.ROOT)
		var weak: HereticSim = a.spawn_heretic(h.pos + Vector2(50, 0), HereticSim.ROOT)
		var beside: HereticSim = a.spawn_heretic(h.pos + Vector2(24, -20), HereticSim.ROOT)
		var behind: HereticSim = a.spawn_heretic(h.pos + Vector2(-9, 0), HereticSim.ROOT)
		weak.hp = 1
		weak.elite = true
		var id_was: int = d.new_drop_id()
		p.sim_position = h.pos + Vector2(70, 60)  # he steps out of its way
		var from: Vector2 = h.pos
		K.ticks(a, ps, h.telegraph() + 60)
		var runs: bool = kind == HereticSim.FLAGELLANT
		check_eq(hit.max_hp() - hit.hp, h.num_i("damage") if runs else 0, "in its way: once (%s)" % kind)
		check_eq(weak.alive(), not runs, "a weak one falls (%s)" % kind)
		check_eq(a.stat("elite_kills"), 1 if runs else 0, "an elite that falls to it is one elite killed (%s)" % kind)
		check_eq(d.new_drop_id() - id_was - 1, Config.CORRUPTED_ELITE_DROPS.size() if runs else 0, "with its own reward, once (%s)" % kind)
		check_eq(behind.hp, behind.max_hp(), "behind it as it sets off: nothing (%s)" % kind)
		check_eq(beside.hp, beside.max_hp(), "beside its way: nothing (%s)" % kind)
		check(not runs or h.pos.x - from.x > 80.0, "and it ran on (%.0f px)" % (h.pos.x - from.x))
		check_eq(hit.threat_of(p.get_instance_id()) > 0, runs, "it counts for him it ran at (%s)" % kind)
	return failures
