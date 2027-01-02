extends "res://tests/base_test.gd"
## The first dungeon's loose roof (docs/design/foes.md "금 간 천장"; LooseRoof, Config.ROOF_*): where it hangs, what shakes it down, whom it hits and how hard,
## that it hangs anew after a while and nothing keeps it, what a guest of a session knows of it, and what of it is drawn and heard.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")
const PlayerBot := preload("res://tools/player_bot.gd")

const SITE: Vector2i = Vector2i(20, 12)
const DOWN: int = Config.ROOF_WARN_TICKS

var _a: Arena
var _ps: Array[Player] = []


func run() -> Array[String]:
	_check_places()
	_check_shakers()
	_check_casts()
	_check_what_does_not()
	_check_firebomb()
	_check_fall()
	_check_felled()
	_check_dodged()
	_check_hangs_anew()
	_check_emptied()
	_check_guest()
	_check_seen()
	_check_dust()
	_check_bot()
	_check_friend_word()
	_check_test_room()
	return failures


## An open floor whose roof hangs loose over SITE, and one player of `class_id` whose feet are `off` px from its middle.
func _under(class_id: String, off: Vector2 = Vector2(200, 0)) -> Player:
	_a = K.kind_arena(C.open_world(Vector2i(50, 30)))
	_a.roof = LooseRoof.new()
	_a.roof.places = [SITE]
	var p: Player = Player.new()
	p.setup(_a.data, class_id, LooseRoof.middle(SITE) + off)
	p.skills_on = true
	add_node(p)
	_ps = [p]
	return p


func _go(n: int) -> void:
	K.ticks(_a, _ps, n)


## In the worlds there are: up to three of them, on bare floor, no two in one view, always the same; and only in the first dungeon.
func _check_places() -> void:
	for by: DungeonSet in [DungeonSet.WIDE, DungeonSet.of(Config.DUNGEON_SIZE)] as Array[DungeonSet]:
		var size: Vector2i = by.sizes[Config.MAP_DUNGEON]
		var a: Arena = Arena.new()
		var d: WorldData = DungeonGen.build(3, size, Config.MAP_DUNGEON)[0]
		a.setup(d, 3)
		WorldRules.setup_arena(a, K.pinned("day"), null, CliOptions.parse(PackedStringArray()))
		if not check(a.roof != null, "%s: seed 3 has some" % size):
			continue
		var at: Array[Vector2i] = a.roof.places
		check(at.size() in range(1, Config.ROOF_PLACES + 1) and at == LooseRoof.sites(3, size), "%s: %s" % [size, at])
		check(at.all(func(c: Vector2i) -> bool: return LooseRoof.bare(d, c)), "%s: on bare floor" % size)
		for i: int in at.size():
			for j: int in i:
				check(LooseRoof._apart(at[i], at[j]) >= Config.ROOF_APART, "%s: no two in one view" % size)
	for map: int in [Config.MAP_SURFACE, Config.MAP_DUNGEON2]:
		var other: WorldData = WorldData.new(Vector2i(40, 30))
		other.map_id = map
		check(LooseRoof.over(other) == null, "none on map %d" % map)


## Every class has a blow that brings it down, alone; how far off it may land is that skill's own number and a tile.
func _check_shakers() -> void:
	for row: Array in [["paladin", Skills.CRUSHING_BLOW], ["archer", Skills.ARROW_RAIN], ["cleric", Skills.HOLY_BURST], ["miner", Skills.GROUND_SLAM],
			["miner", Skills.ROCKFALL], ["herbalist", Skills.SWEEP], [Thief.ID, Thief.FINISHER]]:
		var class_id: String = row[0]
		var id: StringName = row[1]
		var aimed: bool = id in [Skills.HOLY_BURST, Skills.ARROW_RAIN, Skills.ROCKFALL]
		var reach: float = Skills.num_f(id, "reach_px" if id in [Skills.CRUSHING_BLOW, Skills.SWEEP, Thief.FINISHER] else "radius_px") + Config.ROOF_NEAR_PX
		for off: float in [reach - 2.0, reach + 2.0]:
			var p: Player = _under(class_id, Vector2(off, 0))
			if aimed:
				p.teleport(LooseRoof.middle(SITE) + Vector2(off, 60))
			p.action_target = LooseRoof.middle(SITE) + Vector2(off, 0)
			p.action_aim = Combat.aim_code(Vector2.RIGHT)
			p.skills.resource = 100
			if id == Thief.FINISHER:
				_a.spawn_heretic(p.sim_position + Vector2(16, 0))
			var r: Skills.Landed = Skills.land(p, id, _a, _ps)
			check(r.why.is_empty(), "setup: %s lands (%s)" % [id, r.why])
			_go(Skills.num_i(id, "delay_ticks") + 1)
			check_eq(_a.roof.age(SITE) >= 0, off < reach, "%s, its circle's edge %d px from it" % [id, off - reach + Config.ROOF_NEAR_PX])


## And so do the big ones of slot 3, wherever they come down.
func _check_casts() -> void:
	for id: StringName in Config.CHOICE_ROWS:
		if id == Skills.STAR_RAIN:
			continue  # it falls on the foes he hit before
		var p: Player = _under("paladin", Vector2(-40, 0))
		p.action_target = LooseRoof.middle(SITE)
		p.action_aim = Combat.aim_code(Vector2.RIGHT)
		_a.casts.begin(id, p, 5)
		check(_a.roof.age(SITE) < 0, "%s: not before it lands" % id)
		_go(Skills.num_i(id, "delay_ticks") + 30)
		check_eq(K.stat(_a, "roof_shaken"), 1, "%s shakes it down" % id)


func _check_what_does_not() -> void:
	var p: Player = _under("paladin", Vector2(20, 0))
	Skills.land(p, Skills.TAUNT, _a, _ps)
	_a.add_burst(Arena.BurstKind.CRUSH, p.sim_position, 40.0)
	check(_a.roof.falls.is_empty(), "neither a taunt nor a picture alone")
	for x: int in range(10, 31):
		C.wall(_a.data, Vector2i(x, SITE.y + 1))
	_a.shake(LooseRoof.middle(SITE) + Vector2(0, 40), 30.0, 0)
	check(_a.roof.falls.is_empty(), "nor a blow behind a wall")
	_a.shake(LooseRoof.middle(SITE) - Vector2(0, 40), 30.0, 0)
	check_eq(_a.roof.falls.size(), 1, "on its own side it does")
	_under("paladin")
	_a.data.set_value(WorldData.Layer.PLACEABLE, SITE, WorldData.PLACEABLE_TORCH)
	_a.shake(LooseRoof.middle(SITE), 30.0, 0)
	check(_a.roof.falls.is_empty(), "nor where something is built")
	_a.data.set_value(WorldData.Layer.PLACEABLE, SITE, WorldData.PLACEABLE_BAG)
	_a.shake(LooseRoof.middle(SITE), 30.0, 0)
	check_eq(_a.roof.falls.size(), 1, "a dead man's bag is not built")


## A foe's fire near it does too, and nobody is to blame for what it kills.
func _check_firebomb() -> void:
	_under("paladin")
	var f: Arena.Flask = Arena.Flask.new()
	_a._burst_bomb(f, LooseRoof.middle(SITE) + Vector2(20, -Config.FEET_HEIGHT / 2.0))
	check(_a.roof.age(SITE) >= 0, "a firebomb's fire near it")
	check_eq(_a.roof.falls[SITE].by, 0, "nobody's")
	var h: HereticSim = _a.spawn_heretic(LooseRoof.middle(SITE) + Vector2(-8, 0))
	h.hp = 1
	_go(DOWN)
	check(not h.alive() and h.hurt_by == 0, "the foe under it dies of it")


## Warned for ROOF_WARN_TICKS, then who is within its circle is hit, once.
func _check_fall() -> void:
	var p: Player = _under("paladin", Vector2(LooseRoof.radius_px() - 1.0, 0))
	var by: Player = Player.new()
	by.setup(_a.data, "miner", LooseRoof.middle(SITE) + Vector2(LooseRoof.radius_px() + 1.0, 0))
	add_node(by)
	_ps.append(by)
	var foes: Array[HereticSim] = []
	for row: Array in [[Vector2(0, 20), false], [Vector2(0, -20), true], [Vector2(-LooseRoof.radius_px() - 2.0, 0), false]]:
		var at: Vector2 = row[0]
		var elite: bool = row[1]
		foes.append(_a.spawn_heretic(LooseRoof.middle(SITE) + at, HereticSim.KNIFE, elite))
	for h: HereticSim in foes:
		_a.stun_heretic(h, DOWN + 5)
	_a.shake(LooseRoof.middle(SITE), 10.0, by.get_instance_id())
	_go(DOWN - 1)
	check(p.vitals.hp == Config.PLAYER_HP_MAX and foes[0].hp == foes[0].max_hp() and _a.roof.left(SITE) == 1, "nothing before it lands")
	_go(1)
	check_eq(p.vitals.hp, Config.PLAYER_HP_MAX - 20, "who stands under it loses 20")
	check_eq(by.vitals.hp, Config.PLAYER_HP_MAX, "who stands out of its circle nothing, though he shook it")
	for i: int in 2:
		check_eq(foes[i].hp, foes[i].max_hp() - foes[i].max_hp() / 2, "a foe half of its whole health (elite: %s)" % foes[i].elite)
		check(foes[i].stun_ticks > DOWN / 2, "and it stands stunned")
		check(foes[i].hurt_by == by.get_instance_id() and foes[i].hurt_how == HereticSim.Struck.SIGNATURE, "it is his who shook it")
	check_eq(foes[2].hp, foes[2].max_hp(), "not the one outside")
	check_eq(_a.striking, HereticSim.Struck.AFAR, "and what strikes next is told apart")
	_go(30)
	check_eq(p.vitals.hp, Config.PLAYER_HP_MAX - 20, "once")
	check_eq([K.stat(_a, "roof_falls"), K.stat(_a, "roof_foes"), K.stat(_a, "roof_players"), K.stat(_a, "player_hits")], [1, 2, 1, 1], "counted")


func _check_felled() -> void:
	var p: Player = _under("paladin", Vector2(10, 0))
	p.vitals.hp = 1
	_a.shake(LooseRoof.middle(SITE), 10.0, 0)
	_go(DOWN)
	check(p.vitals.life == Vitals.Life.DOWN and p.felled_by == &"roof" and NamesKo.FELLED_BY.has(p.felled_by), "put down by it: he is told so (%s)" % p.felled_by)


func _check_dodged() -> void:
	var p: Player = _under("paladin", Vector2(10, 0))
	_a.shake(LooseRoof.middle(SITE), 10.0, 0)
	_go(DOWN - 1)
	p.vitals.stamina = 10
	p.vitals.dash_ticks = 5
	_a.step(_ps)
	check_eq(p.vitals.hp, Config.PLAYER_HP_MAX, "a dash lets it pass")
	check_eq(K.stat(_a, "near_misses"), 1, "just in time")


func _check_hangs_anew() -> void:
	var p: Player = _under("paladin")
	_a.shake(LooseRoof.middle(SITE), 10.0, 0)
	_go(DOWN + 5)
	_a.shake(LooseRoof.middle(SITE), 10.0, 0)
	_go(DOWN + 5)
	check_eq(K.stat(_a, "roof_falls"), 1, "it lies there: nothing more to come down")
	_a.roof.falls[SITE].age = DOWN + Config.ROOF_REST_TICKS - 2
	_go(1)
	check(_a.roof.age(SITE) > 0, "nor a moment before the five minutes are over")
	_go(1)
	check(_a.roof.age(SITE) < 0, "then it hangs anew")
	_a.shake(LooseRoof.middle(SITE), 10.0, p.get_instance_id())
	_go(DOWN)
	check_eq(K.stat(_a, "roof_falls"), 2, "and comes down again")


## Everybody left while it came down: it hits nobody who comes later, and its rest goes on when they do.
func _check_emptied() -> void:
	var p: Player = _under("paladin", Vector2(5, 0))
	_a.shake(LooseRoof.middle(SITE), 10.0, 0)
	_go(10)
	_a.on_emptied()
	check_eq(_a.roof.age(SITE), DOWN, "it lies there")
	_go(DOWN)
	check_eq(p.vitals.hp, Config.PLAYER_HP_MAX, "nobody is hit")
	check_eq(_a.roof.age(SITE), DOWN * 2, "the rest is counted on")


# --- a session -----------------------------------------------------------------------------------------------------

func _told(events: Array[NetProtocol.ShotEvent]) -> NetProtocol.ShotEvents:
	return NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_DUNGEON, events))


func _guest() -> NetCombat:
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_DUNGEON, C.open_world(Vector2i(50, 30)))
	nc.arena.roof = LooseRoof.new()
	nc.arena.roof.places = [SITE]
	nc.local_slot = 1
	return nc


## A guest sees it as it is at the host: who was there, and who comes while it lies there.
func _check_guest() -> void:
	check_eq(NetProtocol.STRIKE_ROOF, Arena.StrikeKind.size(), "its kind is no player's strike")
	_under("paladin")
	_a.logging = true
	_a.now = 5000
	_a.shake(LooseRoof.middle(SITE), 10.0, _ps[0].get_instance_id())
	check_eq(_a.shot_events.size(), 1, "the host tells of it once, as it begins")
	var got: NetProtocol.ShotEvent = _told(_a.shot_events).events[0]
	check_eq([got.sub, got.owner, got.tick, got.pos, int(got.radius), got.ticks], [NetProtocol.STRIKE_ROOF, NetProtocol.NO_SLOT, 5000, LooseRoof.middle(SITE), 32, DOWN], "whole")
	var there: NetCombat = _guest()
	there.on_shots(_told(_a.shot_events))
	there.sample(5010.0, 0.0)
	check_eq(there.arena.roof.age(SITE), 10, "coming down")
	check(there.arena.strikes.is_empty() and there.strikes.is_empty(), "no strike of anybody's")
	there.sample(5000.0 + DOWN, 0.0)
	check_eq(there.arena.roof.left(SITE), 0, "down")
	for i: int in 400:
		_a.now += 1
		_a.step(_ps)
	var late: NetCombat = _guest()
	late.sample(5399.0, 0.0)
	check(late.arena.roof.age(SITE) < 0, "setup: he knows nothing yet")
	late.on_shots(_told(_a.skill_snapshot_events()))
	late.sample(5400.0, 0.0)
	there.sample(5400.0, 0.0)
	check_eq(late.arena.roof.age(SITE), _a.roof.age(SITE), "who comes later finds the rubble, as old as the host's")
	check(absi(there.arena.roof.age(SITE) - _a.roof.age(SITE)) <= 1, "as the one who was there does")
	var anew: float = 5000.0 + DOWN + Config.ROOF_REST_TICKS + 1
	late.sample(anew, 0.0)
	check(late.arena.roof.age(SITE) < 0, "and it hangs anew for him too")
	late.arena.roof.places = [Vector2i(3, 3)]
	late.on_shots(_told(_a.skill_snapshot_events()))
	check(late.arena.roof.falls.is_empty(), "nothing where his world has none")
	var e: NetProtocol.ShotEvent = _a.roof.event(SITE, _a.now)
	e.sub = NetProtocol.STRIKE_ROOF + 1
	check(_told([e] as Array[NetProtocol.ShotEvent]).events.is_empty(), "a kind there is not is refused")


# --- what is drawn and heard ---------------------------------------------------------------------------------------

func _check_seen() -> void:
	_under("paladin")
	_a.roof.places = [SITE, SITE + Vector2i(15, 0)]
	var other: Vector2i = _a.roof.places[1]
	var all: Node2D = Node2D.new()
	var entities: Node2D = Node2D.new()
	var floor_part: Node2D = Node2D.new()
	all.add_child(floor_part)
	all.add_child(entities)
	add_node(all)
	var v: HereticKindsView = HereticKindsView.new()
	v.setup(_a, entities, floor_part)
	var heard: Callable = func() -> Array[String]:
		var out: Array[String] = []
		for k: String in v._heard:
			if k.begins_with("roof"):
				out.append(k)
		return out
	v.sync()
	check(LooseRoofView.moving(_a.roof).is_empty() and v.above != null and not v._fell, "nothing moves while it hangs")
	_a.shake(LooseRoof.middle(SITE), 10.0, 0)
	_go(5)
	v.sync()
	var first: int = _a.roof.id(SITE)
	check_eq(heard.call(), ["roof%dfalse" % first], "it is heard coming loose")
	var signs: Array[DeepSign] = DeepWarn.signs(_a)
	check(signs.size() == 1 and signs[0].great and signs[0].wide == LooseRoof.radius_px() and signs[0].at == LooseRoof.middle(SITE), "the wide dungeon's sign is a leader's circle")
	var was: float = signs[0].fill
	_go(10)
	check(DeepWarn.signs(_a)[0].fill > was, "filling up")
	_go(DOWN - 15)
	v.sync()
	check_eq(heard.call(), ["roof%dtrue" % first], "it is heard landing")
	check(DeepWarn.signs(_a).is_empty(), "and no sign is left")
	_go(BossFight.DEBRIS_SHOW_TICKS)
	v.sync()
	v.sync()
	check(LooseRoofView.moving(_a.roof).is_empty() and not v._fell, "then only the rubble is left")
	_a.shake(LooseRoof.middle(other), 10.0, 0)
	_go(5)
	v.sync()
	check_eq(heard.call(), ["roof%dfalse" % _a.roof.id(other)], "another one is heard, the one that lies there is not again")
	v.clear()
	check(v.above == null, "gone with the view")
	var on: Node2D = Node2D.new()
	var s: Sprite2D = Sprite2D.new()
	s.region_enabled = true
	s.set_meta(&"site", SITE)
	on.add_child(s)
	add_node(on)
	LooseRoofView.look(on, _a.data, null)
	var hanging: float = s.region_rect.position.x
	LooseRoofView.look(on, _a.data, _a.roof)
	check(s.region_rect.position.x > hanging, "its other picture, the rubble")
	check(LooseRoofView.picture(SITE, false).get_data() != LooseRoofView.picture(SITE, false, true).get_data(), "which is another one")
	_check_rubble(on, s)


## Where the picture is of whole dots the stones are not painted: they lie there, those of the rubble once it came down, and none where something was built.
func _check_rubble(on: Node2D, s: Sprite2D) -> void:
	var was: MapCam = MapCam.now
	var painted: PackedByteArray = s.texture.get_image().get_data() if s.texture != null else PackedByteArray()
	for look: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.now = look
		LooseRoofView.look(on, _a.data, _a.roof)
		var stones: bool = s.get_meta(&"stones")
		check(stones != look.dotted and (not look.dotted or s.texture.get_image().get_data() != painted), "painted for its own look")
		painted = s.texture.get_image().get_data()
		var one: Burst3D = add_node(Burst3D.new(Burst3D.LIES)) as Burst3D
		one.follow(_a, Ground3D.new())
		var all: int = 0
		for site: Vector2i in _a.roof.places:
			all += LooseRoofView.pieces(site, LooseRoofView.lies(_a.roof, site)).size()
		check_eq(one.cells.size(), all if look.dotted else 0, "the pieces of both places")
		one.queue_free()
	for fallen: bool in [false, true] as Array[bool]:
		var large: int = 0
		var inside: int = 0    # what would be in the way of whoever walks over it: no blow nor wall is there
		for p: Vector3 in LooseRoofView.pieces(SITE, fallen):
			inside += int(p.z < LooseRoofView.LARGE + LooseRoofView.MIDDLING and Vector2(p.x, p.y).length() < 20.0)
			check(Vector2(p.x, p.y).length() < LooseRoofView.HALF and p.z < Burst3D.COLUMNS, "within its dark, by a cell there is")
			large += int(p.z < LooseRoofView.LARGE)
		check((large > 0) == fallen, "the large stones only once they fell (%d)" % large)
		check_eq(inside, 0, "its middle is free of all but crumbs: one walks there")
	MapCam.now = was


## The dust that trickles is of more and smaller grains where the picture is of whole dots, and of the same ones as ever elsewhere.
func _check_dust() -> void:
	var was: MapCam = MapCam.now
	var many: Array[int] = []
	for look: MapCam in [MapCam.OLD, MapCam.MA] as Array[MapCam]:
		MapCam.now = look
		var c: Crumbs3D = Crumbs3D.new()
		c.setup(_a.data, Ground3D.new())
		check(c.multimesh.mesh == Crumbs3D.shape(look.dotted), "the grains of its own look")
		var at: PackedVector2Array = c.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		many.append(at.size() / 6)
		check(Array(at).all(func(v: Vector2) -> bool: return v.x >= 0.0 and v.x < 1.0 and v.y <= 4.0), "each knows which of its kind it is")
		c.free()
	check(many[0] == 53 and many[1] > many[0] * 3, "%s of them" % [many])
	MapCam.now = was


func _check_bot() -> void:
	var p: Player = _under("paladin", Vector2(5, 0))
	p.inventory.add(&"sword", 1)
	PlayerBot.dress(p, "basic", {})
	var bot: PlayerBot = PlayerBot.new(null, _a, p, "ordinary", "basic", 1)
	check_eq(bot.due_at(0), 999, "setup: nothing threatens him")
	_a.shake(LooseRoof.middle(SITE), 10.0, 0)
	var soon: int = 999
	for t: int in PlayerBot.REACT + 5:
		_a.step(_ps)
		soon = bot.due_at(t + 1)
	check(soon <= DOWN - PlayerBot.REACT, "a bot sees it come (%d)" % soon)


## Under it nobody is told that a friend's skill does him no harm (FriendSkill): what it brings down does.
func _check_friend_word() -> void:
	var p: Player = _under("paladin", Vector2(20, 0))
	_a.add_strike(Arena.StrikeKind.ROCKS, p.sim_position, 28.0, 45, 1, 0, 12345)
	check(FriendSkill.comes_down(_a, p), "setup: a friend's rocks are on their way to him")
	var word: FriendSkill = FriendSkill.new()
	word.step(_a, p, false)
	check(not word.shown, "no word while the roof hangs over him")
	_a.shake(LooseRoof.middle(SITE), 10.0, 12345)
	_a.roof.step(_a, _ps)
	word.step(_a, p, false)
	check(not word.shown, "nor while it comes down")
	_a.roof.emptied()
	word.step(_a, p, false)
	check(word.shown, "once it lies there the word is true")


## --test-room=roof stands him near one with two foes beyond it.
func _check_test_room() -> void:
	_under("paladin")
	var at: Vector2 = _a.roof.stand_for_test(_a)
	check(at.distance_to(LooseRoof.middle(SITE)) == 3.0 * Config.TILE and _a.heretics.size() == 2, "three tiles off it (%s)" % at)
	check(_a.heretics.all(func(h: HereticSim) -> bool: return h.pos.distance_to(at) > 5.0 * Config.TILE), "they come from the other side")
