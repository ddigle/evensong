extends "res://tests/base_test.gd"
## M5b, purification (offline first): the rules (holy water's 3x3 and its refusals, the channel's disc, who may start it
## and where, what purified ground becomes), the channel in the shared simulation (start, length, what breaks it), the
## heretics' spawn tiles following the corruption (Arena.sync_world), withered crops reviving when the corruption near
## them is purified (the M5a rule), a deterministic run, the world's edits / snapshot / hash, the view (ground drawn =
## data, the ash smears and the flash, the channel's motes), main.tscn offline (F starts the paladin's channel, holy water
## poured with a click) and a session (refused until M5c).

const SessionHostScript := preload("res://net/session_host.gd")
const TICK: float = 1.0 / 60.0
const CLASSES: PackedStringArray = ["paladin", "miner", "archer", "cleric", "herbalist"]


func run() -> Array[String]:
	_check_areas()
	_check_holy_water_rules()
	_check_channel_rules()
	_check_stopped_sources()
	_check_channel_sim()
	_check_spawn_tiles()
	_check_spawn_tiles_in_place()
	_check_crop_revival()
	_check_determinism()
	await _check_view()
	await _check_main()
	await _check_session()
	return failures


# --- helpers ---------------------------------------------------------------------------------------------

static func world() -> WorldData:
	return SurfaceGen.generate(Config.DEFAULT_SEED)


static func apply(data: WorldData, edits: Array[EditLog.WorldEdit]) -> void:
	for e: EditLog.WorldEdit in edits:
		EditLog.apply_to_data(data, e)


## An ash tile on a zone's southern edge (grass below it, nothing lying on either), row by row: the paladin stands on
## the grass below it (next to corruption).
static func edge_ash(data: WorldData, skip: int = 0) -> Vector2i:
	var n: int = 0
	for y: int in range(2, data.size.y - 3):
		for x: int in range(2, data.size.x - 2):
			var c: Vector2i = Vector2i(x, y)
			if data.get_value(WorldData.Layer.CORRUPTION, c) == 0 or data.terrain_at(c + Vector2i(0, 1)) != Terrain.GRASS:
				continue
			if data.get_value(WorldData.Layer.VEGETATION, c) != 0 or data.get_value(WorldData.Layer.VEGETATION, c + Vector2i(0, 1)) != 0 \
					or data.get_value(WorldData.Layer.VEGETATION, c + Vector2i(0, 2)) != 0:
				continue
			if n == skip:
				return c
			n += 1
	return Vector2i(-1, -1)


## Feet low in tile `c` (Arena.spawn_feet: the feet tile is `c`).
static func feet_in(c: Vector2i) -> Vector2:
	return Arena.spawn_feet(c)


## Written out here (not Purify): corrupted tiles whose centre lies within `r` tiles of tile `centre`'s centre.
static func disc_corrupted(data: WorldData, centre: Vector2i, r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(centre.y - r, centre.y + r + 1):
		for x: int in range(centre.x - r, centre.x + r + 1):
			var d: Vector2i = Vector2i(x, y) - centre
			if d.length_squared() <= r * r and data.get_value(WorldData.Layer.CORRUPTION, Vector2i(x, y)) != 0:
				out.append(Vector2i(x, y))
	return out


## A grass tile far from the ash and the altar with nothing on it.
static func clean_grass(data: WorldData) -> Vector2i:
	for y: int in range(6, data.size.y - 6):
		for x: int in range(6, data.size.x - 6):
			var c: Vector2i = Vector2i(x, y)
			if data.terrain_at(c) == Terrain.GRASS and not Farming.near_corruption(data, c) \
					and Purify.corrupted_in(data, Purify.holy_water_area(c)).is_empty() \
					and data.get_value(WorldData.Layer.VEGETATION, c) == 0 and data.get_value(WorldData.Layer.PLACEABLE, c) == 0 \
					and Vector2(c * 16).distance_to(data.altar_center_px()) > 200.0:
				var far: bool = true
				for oy: int in range(-3, 4):
					for ox: int in range(-3, 4):
						if data.get_value(WorldData.Layer.CORRUPTION, c + Vector2i(ox, oy)) != 0:
							far = false
				if far:
					return c
	return Vector2i(-1, -1)


# --- the areas ---------------------------------------------------------------------------------------------

func _check_areas() -> void:
	var c: Vector2i = Vector2i(20, 30)
	var hw: Array[Vector2i] = Purify.holy_water_area(c)
	var want: Array[Vector2i] = []
	for y: int in range(29, 32):
		for x: int in range(19, 22):
			want.append(Vector2i(x, y))
	check_eq(hw, want, "holy water reaches the 3x3 around its tile (Config.HOLY_WATER_RADIUS_TILES 1)")
	var disc: Array[Vector2i] = Purify.channel_area(c)
	var r: int = Config.PURIFY_RADIUS_TILES
	var n: int = 0
	var wrong: int = 0
	for y2: int in range(c.y - r - 2, c.y + r + 3):
		for x2: int in range(c.x - r - 2, c.x + r + 3):
			var d: Vector2i = Vector2i(x2 - c.x, y2 - c.y)
			var inside: bool = d.x * d.x + d.y * d.y <= r * r
			n += int(inside)
			if inside != disc.has(Vector2i(x2, y2)):
				wrong += 1
	check_eq(wrong, 0, "the channel's disc: tile centres within the radius")
	check_eq(disc.size(), n, "and nothing else (%d tiles)" % n)
	check_eq(disc.size(), 29, "radius 3: 29 tiles")
	check(disc.has(c) and disc.has(c + Vector2i(3, 0)) and not disc.has(c + Vector2i(3, 1)) and not disc.has(c + Vector2i(2, 3)),
		"its edge")


# --- holy water ----------------------------------------------------------------------------------------------

func _check_holy_water_rules() -> void:
	var data: WorldData = world()
	var a: Vector2i = edge_ash(data)
	if not check(a.x >= 0, "an ash tile on a zone edge"):
		return
	var feet: Vector2 = feet_in(a + Vector2i(0, 1))
	check(Purify.is_corrupted(data, a) and data.terrain_at(a) == Terrain.ASH, "the zone: ash floor and a zone id")
	check_eq(Purify.holy_water_refusal(data, feet, a), "", "holy water on the zone edge from next to it")
	check_eq(Purify.holy_water_refusal(data, feet, a + Vector2i(0, -1)), WorldItems.WHY_REACH, "two tiles away: out of reach")
	check_eq(Purify.holy_water_refusal(data, feet, Vector2i(-1, 5)), WorldItems.WHY_OUTSIDE, "outside the map")
	var g: Vector2i = clean_grass(data)
	check_eq(Purify.holy_water_refusal(data, feet_in(g + Vector2i(0, 1)), g), Purify.WHY_NOTHING, "clean grass: nothing to purify")
	# Pour: one used, the corrupted tiles of the 3x3 (written out) purified to grass; nothing else changes.
	var inv: Inventory = Inventory.new()
	inv.add(Purify.HOLY_WATER, 3)
	inv.add(&"stone_a", 5)
	var want: Array[Vector2i] = []
	for y: int in range(a.y - 1, a.y + 2):
		for x: int in range(a.x - 1, a.x + 2):
			if data.get_value(WorldData.Layer.CORRUPTION, Vector2i(x, y)) != 0:
				want.append(Vector2i(x, y))
	var gath: Dictionary[Vector2i, int] = {}
	for c: Vector2i in want:
		if data.get_value(WorldData.Layer.VEGETATION, c) != 0:
			gath[c] = data.get_value(WorldData.Layer.VEGETATION, c)
	var before: int = Purify.corrupted_count(data)
	var hash0: String = data.content_hash()
	var r: Purify.Result = Purify.pour(data, feet, inv, 0, a)
	check(r.ok(), "poured (%s)" % r.why)
	check_eq(data.content_hash(), hash0, "pour() writes nothing itself (edits only)")
	check_eq(r.cells, want, "it purifies the 3x3's corrupted tiles")
	check_eq(r.edits.size(), 2 * want.size(), "two edits a tile: the corruption, the ash floor")
	apply(data, r.edits)
	check_eq(inv.count_of(Purify.HOLY_WATER), 2, "one holy water used")
	check_eq(Purify.corrupted_count(data), before - want.size(), "the corruption count")
	var clean: bool = true
	for c2: Vector2i in want:
		clean = clean and data.terrain_at(c2) == Terrain.GRASS and data.get_value(WorldData.Layer.CORRUPTION, c2) == 0
	check(clean, "purified tiles are grass with no corruption (grass at once)")
	var kept: bool = true
	for c3: Vector2i in gath:
		kept = kept and data.get_value(WorldData.Layer.VEGETATION, c3) == gath[c3]
	check(kept, "what lay on them stays (%d gatherables)" % gath.size())
	check_eq(data.soil_ash_contacts(), 0, "no soil next to ash")
	# Refused: nothing used.
	var r2: Purify.Result = Purify.pour(data, feet_in(g + Vector2i(0, 1)), inv, 0, g)
	check(not r2.ok() and r2.why == Purify.WHY_NOTHING and inv.count_of(Purify.HOLY_WATER) == 2, "refused: nothing used")
	# None left (dropped or moved meanwhile): the effect frame finds it gone.
	var empty: Inventory = Inventory.new()
	var a2: Vector2i = edge_ash(data)
	var r3: Purify.Result = Purify.pour(data, feet_in(a2 + Vector2i(0, 1)), empty, 0, a2)
	check(not r3.ok() and r3.why == Purify.WHY_GONE and r3.edits.is_empty(), "no holy water left: %s" % r3.why)
	# From the first stack of it when the slot holds something else.
	var inv2: Inventory = Inventory.new()
	inv2.add(&"stone_a", 5)
	inv2.add(Purify.HOLY_WATER, 1)
	var r4: Purify.Result = Purify.pour(data, feet_in(a2 + Vector2i(0, 1)), inv2, 0, a2)
	check(r4.ok() and inv2.count_of(Purify.HOLY_WATER) == 0 and inv2.count_of(&"stone_a") == 5, "taken from its own stack")
	check_eq(Purify.impact_tick(), Config.HOLY_WATER_EFFECT_FRAME * Config.ACTION_FRAME_TICKS, "it works on its effect frame")


# --- the channel's rules -------------------------------------------------------------------------------------

func _check_channel_rules() -> void:
	var data: WorldData = world()
	var a: Vector2i = edge_ash(data)
	var on: Vector2 = feet_in(a)
	var next: Vector2 = feet_in(a + Vector2i(0, 1))
	var two: Vector2 = feet_in(a + Vector2i(0, 2))
	# Two tiles below the edge tile there may be other ash on the sides: find the nearest tile by the written-out rule.
	var two_near: bool = false
	for oy: int in range(-1, 2):
		for ox: int in range(-1, 2):
			two_near = two_near or data.get_value(WorldData.Layer.CORRUPTION, a + Vector2i(ox, 2 + oy)) != 0
	for k: String in CLASSES:
		var want_on: String = "" if k == "paladin" else Purify.WHY_PALADIN
		check_eq(Purify.channel_refusal(data, k, on), want_on, "%s standing on corruption" % k)
		check_eq(Purify.channel_refusal(data, k, next), want_on, "%s next to it" % k)
		var want_two: String = Purify.WHY_PALADIN if k != "paladin" else ("" if two_near else Purify.WHY_NOTHING)
		check_eq(Purify.channel_refusal(data, k, two), want_two, "%s two tiles away" % k)
	check_eq(Purify.channel_refusal(data, "paladin", feet_in(clean_grass(data))), Purify.WHY_NOTHING, "the paladin on clean grass")
	check_eq(Purify.channel_centre(next), a + Vector2i(0, 1), "the channel's tile is the feet tile")
	# Done: the disc's corrupted tiles (written out); again at once: nothing left.
	var centre: Vector2i = a + Vector2i(0, 1)
	var want: Array[Vector2i] = disc_corrupted(data, centre, Config.PURIFY_RADIUS_TILES)
	var r: Purify.Result = Purify.channel_done(data, centre)
	check(r.ok() and r.cells == want and want.size() > 2, "a channel purifies its disc's corrupted tiles (%d)" % want.size())
	apply(data, r.edits)
	check(disc_corrupted(data, centre, Config.PURIFY_RADIUS_TILES).is_empty(), "none left in the disc")
	var again: Purify.Result = Purify.channel_done(data, centre)
	# playtest2 dungeon2-q2: a channel that ends with nothing left there says it went meanwhile (it started with something to purify).
	check(not again.ok() and NamesKo.refusal(again.why) == "그새 오염이 사라졌습니다", "a second channel there: it went meanwhile (%s)" % again.why)
	check_eq(data.soil_ash_contacts(), 0, "the ground keeps its art rules")
	# The dungeon has no corruption: nothing to purify there.
	var dun: WorldData = DungeonGen.generate(Config.DEFAULT_SEED)
	check_eq(Purify.corrupted_count(dun), 0, "the dungeon: no corrupted tile")
	check_eq(Purify.channel_refusal(dun, "paladin", DungeonGen.arrival_point(dun)), Purify.WHY_NOTHING, "no channel in the dungeon")


# --- the channel in the simulation ---------------------------------------------------------------------------

static func sim_at(feet: Vector2) -> PlayerSim:
	var s: PlayerSim = PlayerSim.new()
	s.pos = feet
	return s


static func step(s: PlayerSim, data: WorldData, dir: Vector2i = Vector2i.ZERO, anim: int = -1, dash: bool = false,
		channel: bool = false) -> int:
	return s.step(data, dir, -1, anim, Aim.feet_cell(s.pos) + Vector2i(0, -1), TICK, dash, false, -1, channel)


## Beside a source that was stopped (a broken small shrine, the second entrance once the saint is dead) the channel reaches 7 tiles, else 3.
func _check_stopped_sources() -> void:
	var data: WorldData = SurfaceGen.generate(5, Config.MAP_SIZE, Village.Kind.OAK)
	for e: EditLog.WorldEdit in SurfaceGen.ash_shrine_edits(SurfaceGen.ash_shrine_spots(data, data.ash_centres)):
		EditLog.apply_to_data(data, e)
	var shrines: Array[Rect2i] = data.footprints(WorldData.PLACEABLE_ASH_SHRINE)
	if not check(shrines.size() == Config.ASH_ZONE_COUNT, "the shrines stand"):
		return
	var at: Vector2i = shrines[0].position
	check_eq(Purify.channel_reach(data, at + Vector2i(0, 1)), 3, "beside a shrine that stands: as anywhere")
	check(Purify.comes_back(data, at + Vector2i(0, 1)) and not Purify.comes_back(data, Vector2i.ZERO), "and what is cleansed there comes back")
	check(_taken_again(data, at + Vector2i(0, 4)) > 0, "as it does")
	data.set_value(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	for d: Vector2i in [Vector2i(0, 1), Vector2i(3, 3), Vector2i(-3, 0), Vector2i(0, -3)]:
		check_eq(Purify.channel_reach(data, at + d), 7, "broken, %s from it" % d)
	for d: Vector2i in [Vector2i(4, 0), Vector2i(0, 4), Vector2i(-4, -4)]:
		check_eq(Purify.channel_reach(data, at + d), 3, "broken, %s from it: too far" % d)
	check_eq(Purify.channel_reach(data, shrines[1].position), 3, "another zone's shrine still stands")
	check(not Purify.comes_back(data, at + Vector2i(0, 1)) and Purify.comes_back(data, shrines[1].position), "what is cleansed comes back there alone")
	check_eq(_taken_again(data, at + Vector2i(0, 4)), 0, "as it does")
	var mouth: Vector2i = SurfaceGen.entrance_rect(data).position + Vector2i(-2, 0)
	var was: int = data.get_value(WorldData.Layer.CORRUPTION, mouth)
	data.set_value(WorldData.Layer.CORRUPTION, mouth, CorruptionSpread.ENTRANCE_ZONE)
	check(not Purify.comes_back(data, mouth), "the entrance's ash is no small shrine's")
	data.set_value(WorldData.Layer.CORRUPTION, mouth, was)
	check_eq(Purify.channel_reach(data, Vector2i.ZERO), 3, "at the map's corner")
	var feet: Vector2i = at + Vector2i(0, 1)
	var want: Array[Vector2i] = disc_corrupted(data, feet, 7)
	var r: Purify.Result = Purify.channel_done(data, feet)
	check(r.ok() and r.cells == want and want.size() > 80, "it cleanses the whole disc at once (%d of %d)" % [r.cells.size(), want.size()])
	check_eq(r.area.size(), 149, "radius 7: 149 tiles")
	# The second entrance: only once it is open and its saint dead.
	for e: EditLog.WorldEdit in SurfaceGen.entrance2_edits(SurfaceGen.entrance2_spot(data)):
		EditLog.apply_to_data(data, e)
	var way: Rect2i = SurfaceGen.entrance2_rect(data)
	if not check(way.has_area(), "a second entrance"):
		return
	var by: Vector2i = way.end + Vector2i(2, 0)
	data.progress = WorldProgress.new()
	data.progress.altar_tier = 1
	check_eq(Purify.channel_reach(data, by), 3, "the saint lives: its entrance still spreads")
	data.progress.boss2_defeated = true
	check_eq(Purify.channel_reach(data, by), 7, "the saint dead: 3 tiles off its edge")
	check_eq(Purify.channel_reach(data, by + Vector2i(1, 0)), 3, "and 4 off")
	check_eq(Purify.channel_reach(data, SurfaceGen.entrance_rect(data).position), 3, "never the first entrance")


func _check_channel_sim() -> void:
	var data: WorldData = world()
	var a: Vector2i = edge_ash(data)
	var feet: Vector2 = feet_in(a + Vector2i(0, 1))
	var s: PlayerSim = sim_at(feet)
	var ev: int = step(s, data, Vector2i.ZERO, -1, false, true)
	check(ev & PlayerSim.CHANNEL_STARTED != 0 and s.channel_tick == 1 and s.channel_cell == a + Vector2i(0, 1),
		"a channel frame starts it (tick 1, the feet tile)")
	var done_at: int = -1
	for t: int in range(2, Config.PURIFY_CHANNEL_TICKS + 5):
		ev = step(s, data)
		if ev & PlayerSim.CHANNEL_DONE:
			done_at = t
			break
		if s.pos != feet or s.walking:
			fail("the channel moved the player at tick %d" % t)
			break
	check_eq(done_at, Config.PURIFY_CHANNEL_TICKS, "it runs Config.PURIFY_CHANNEL_TICKS frames, the start one included")
	check_eq(s.channel_tick, 0, "and is over then")
	# What breaks it: a move (and the player moves that frame), a dash (it dashes), a use (its action starts).
	for what: String in ["move", "dash", "use"]:
		var b: PlayerSim = sim_at(feet)
		step(b, data, Vector2i.ZERO, -1, false, true)
		for i: int in 30:
			step(b, data)
		var e2: int = 0
		if what == "move":
			e2 = step(b, data, Vector2i(1, 0))
			check(e2 & PlayerSim.CHANNEL_BROKEN != 0 and b.channel_tick == 0 and b.pos.x > feet.x, "a move breaks it and moves")
		elif what == "dash":
			e2 = step(b, data, Vector2i.ZERO, -1, true)
			check(e2 & PlayerSim.CHANNEL_BROKEN != 0 and e2 & PlayerSim.DASHED != 0, "a dash breaks it and dashes")
		else:
			e2 = step(b, data, Vector2i.ZERO, RigData.Anim.SWORD)
			check(e2 & PlayerSim.CHANNEL_BROKEN != 0 and e2 & PlayerSim.STARTED != 0 and b.action == RigData.Anim.SWORD,
				"a use breaks it and its action starts")
	# loop 12-24: Space without the stamina for it, or in a dash's cooldown: no dash, and the channel goes on.
	for lack: String in ["stamina", "cooldown"]:
		var n: PlayerSim = sim_at(feet)
		step(n, data, Vector2i.ZERO, -1, false, true)
		step(n, data)
		if lack == "stamina":
			n.vit.stamina = 0
		else:
			n.vit.dash_cooldown = 20
		var e3: int = step(n, data, Vector2i.ZERO, -1, true)
		check(e3 & (PlayerSim.CHANNEL_BROKEN | PlayerSim.DASHED) == 0 and n.channel_tick == 3, "no dash for want of %s: the channel goes on" % lack)
	# A hit breaks it; going down (a poison tick too) breaks it.
	var h: PlayerSim = sim_at(feet)
	step(h, data, Vector2i.ZERO, -1, false, true)
	step(h, data)
	check(h.hurt(10) & PlayerSim.HURT != 0 and h.channel_tick == 0, "a hit breaks it")
	var p2: PlayerSim = sim_at(feet)
	p2.vit.hp = 1
	p2.add_poison(5, 300)
	step(p2, data, Vector2i.ZERO, -1, false, true)
	var downed: bool = false
	for i2: int in Config.POISON_INTERVAL_TICKS + 2:
		downed = downed or step(p2, data) & PlayerSim.DOWNED != 0
	check(downed and p2.channel_tick == 0 and p2.vit.life == Vitals.Life.DOWN, "a poison tick that takes it down breaks it")
	# It does not start: moving that frame, an action playing, staggered, down.
	var m: PlayerSim = sim_at(feet)
	check(step(m, data, Vector2i(0, 1), -1, false, true) & PlayerSim.CHANNEL_STARTED == 0 and m.channel_tick == 0,
		"not while moving")
	var act: PlayerSim = sim_at(feet)
	step(act, data, Vector2i.ZERO, RigData.Anim.SWORD)
	check(step(act, data, Vector2i.ZERO, -1, false, true) & PlayerSim.CHANNEL_STARTED == 0, "not while an action plays")
	var st: PlayerSim = sim_at(feet)
	st.hurt(5)
	check(step(st, data, Vector2i.ZERO, -1, false, true) & PlayerSim.CHANNEL_STARTED == 0, "not while staggered")
	var dn: PlayerSim = sim_at(feet)
	dn.hurt(Config.PLAYER_HP_MAX)
	check(step(dn, data, Vector2i.ZERO, -1, false, true) & PlayerSim.CHANNEL_STARTED == 0, "not while down")
	# The copy and the full comparison carry it.
	var c: PlayerSim = sim_at(feet)
	step(c, data, Vector2i.ZERO, -1, false, true)
	var cp: PlayerSim = c.copy()
	check(cp.channel_tick == 1 and cp.channel_cell == c.channel_cell and cp.same_all(c), "copy() keeps the channel")
	step(cp, data)
	check(not cp.same_all(c) and not cp.same_as(c), "same_all and (M5c) same_as, the wire's, see the channel")
	# playtest2 dungeon2-1: F (Main: request_channel) while flinching is refused with words, not lost without a sound (the channel never
	# started and nothing said so); once the flinch is over the same F starts it.
	var p: Player = Player.new()
	p.purify_on = true
	p.setup(data, "paladin", feet)
	add_node(p)
	var said: Array[String] = []
	p.purify_refused.connect(func(_what: String, why: String) -> void: said.append(why))
	p.take_hit(5)
	p.request_channel()
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, feet + Vector2(16, 0), false, false, false, TICK)
	check(p.channel_tick == 0 and said.size() == 1 and NamesKo.refusal(said[0]).contains("움찔"),
		"F while flinching: refused with words (%s)" % [said])
	# The same words for the request of a session (the press is the host's to start there: Op.CHANNEL).
	var asks: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	asks.op = NetProtocol.Op.CHANNEL
	asks.channel = true
	check_eq(RequestHint.refused(p, asks, RequestHint.Around.new())[0], Purify.WHY_FLINCH, "in a session too")
	for i: int in Config.HURT_TICKS + 1:
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, feet + Vector2(16, 0), false, false, false, TICK)
	check_eq(RequestHint.refused(p, asks, RequestHint.Around.new())[0], "", "in a session, after the flinch: nothing to say")
	# In a swing: say that too.
	p.action_anim = RigData.Anim.SWORD
	p.action_tick = 5
	p.request_channel()
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, feet + Vector2(16, 0), false, false, false, TICK)
	check_eq(said.pop_back(), Skills.WHY_BUSY, "F in a swing: once it is over")
	check_eq(RequestHint.refused(p, asks, RequestHint.Around.new())[0], Skills.WHY_BUSY, "in a session too, in a swing")
	p.action_anim = -1
	p.request_channel()
	p.begin_tick()
	p.tick_controls(Vector2i(0, 1), feet + Vector2(16, 0), false, false, false, TICK)
	check(p.channel_tick == 0 and said.size() == 2 and said[-1] == Prayer.WHY_MOVING, "F while walking: stand still first (%s)" % [said])
	asks.dir = Vector2i(0, 1)
	check_eq(RequestHint.refused(p, asks, RequestHint.Around.new())[0], Prayer.WHY_MOVING, "in a session too")
	p.request_channel()
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, feet + Vector2(16, 0), false, false, false, TICK)
	check(p.channel_tick > 0 and said.size() == 2, "after the flinch: the channel starts")
	check_eq(said[0] if not said.is_empty() else "", Purify.WHY_FLINCH, "a blow off the pools: wait a moment")
	# In a pool (its pulses keep the flinch coming): get out of it.
	data.pools.append(Vector3(feet.x, feet.y - 4, Config.TILE))
	var q: Player = Player.new()
	q.purify_on = true
	q.setup(data, "paladin", feet)
	add_node(q)
	var said_q: Array[String] = []
	q.purify_refused.connect(func(_what: String, why: String) -> void: said_q.append(why))
	q.take_hit(5)
	q.request_channel()
	q.begin_tick()
	q.tick_controls(Vector2i.ZERO, feet + Vector2(16, 0), false, false, false, TICK)
	check_eq(said_q, [Purify.WHY_FLINCH_POOL] as Array[String], "flinching in a pool: get out of it")
	data.pools.clear()


## F in the middle of a blow is kept till that is over; a dash, a blow he takes and another click drop it, and with the attack held down it is refused at once.
func _check_kept_press(main: Main, p: Player, mouse: Vector2) -> void:
	var was: ItemStack = p.inventory.slots[0]
	p.inventory.slots[0] = ItemStack.new(&"sword", 1, 0)
	p.inventory.select(0)
	for row: Array in [["", 5, true], ["", 40, true], ["dash", 5, false], ["hit", 5, false], ["click", 40, false], ["held", 5, false]] as Array[Array]:
		var what: String = row[0]
		var at: int = row[1]
		p.vitals.stamina = Config.STAMINA_MAX
		p.vitals.dash_cooldown = 0
		_tick(main, p, mouse, 40, false)
		main.hud.clear_refusal()
		if what == "held":
			Input.action_press(&"use_item")
		var channel: int = -1
		for t: int in 100:
			if t == at:
				main.pick_up()
			if what == "hit" and t == at + 5:
				p.take_hit(1)
			p.begin_tick()
			p.tick_controls(Vector2i.ZERO, mouse, true, t == 0 or what == "click" and t == at + 4, t == 0 or what == "held", TICK, what == "dash" and t == at + 5)
			main._track_f_tap()
			if t == at:
				check_eq(main.hud.refused_now(), NamesKo.refusal(Skills.WHY_BUSY) if what == "held" else "", "%s: what is said at once" % [row])
			if p.channel_tick > 0:
				channel = t
				break
		Input.action_release(&"use_item")
		check_eq(channel >= 0, row[2], "%s: whether he purifies (tick %d)" % [row, channel])
		if channel >= 0:
			check(channel in range(47, 50), "%s: as soon as the blow is over (%d)" % [row, channel])
	_tick(main, p, mouse, 1, false, Vector2i(1, 0))
	_tick(main, p, mouse, 60, false, Vector2i.ZERO)
	# In a session it is the request that waits, and goes once.
	var role: int = main.net.role
	main.net.role = NetSession.Role.CLIENT
	main.net.local_ops.clear()
	var asked: PackedInt32Array = []
	for t: int in 60:
		if t == 5:
			main.pick_up()
		p.begin_tick()
		p.tick_controls(Vector2i.ZERO, mouse, true, t == 0, t == 0, TICK)
		main._track_f_tap()
		for f: NetProtocol.InputFrame in main.net.local_ops:
			check_eq(f.op, NetProtocol.Op.PICKUP, "in a session: F's request")
			asked.append(t)
		main.net.local_ops.clear()
	check(asked.size() == 1 and asked[0] in range(46, 49), "in a session: asked once, as soon as the blow is over (%s)" % [asked])
	main.net.role = role
	p.inventory.slots[0] = was


# --- the heretics' spawn tiles -------------------------------------------------------------------------------

## Audit 1211 #59: a purification (a channel, holy water) no longer builds the surface's spawn tiles again from every corrupted tile (17 ms at
## 2,000 of them, on every channel): Arena.sync_world follows it in place near the purified tiles. Over many random changes of every kind (the
## spread, channels, holy water, a tree felled or grown, a station put down, the altar lifted and put back, its tier raised), after each sync,
## the list is the one the full rebuild gives (an arena that always builds it again, as before).
func _check_spawn_tiles_in_place() -> void:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED, Config.MAP_SIZE, Village.Kind.FRONT)
	apply(data, SurfaceGen.ash_shrine_edits(SurfaceGen.ash_shrine_spots(data, data.ash_centres)))
	data.progress = WorldProgress.new()
	var sp: CorruptionSpread = CorruptionSpread.new()
	sp.setup(data, DungeonGen.generate(Config.DEFAULT_SEED), Config.DEFAULT_SEED, data.ash_centres)
	var a: Arena = Arena.new()
	a.setup(data, Config.DEFAULT_SEED)
	var full: Arena = Arena.new()
	full.setup(data, Config.DEFAULT_SEED)
	full.set("resync_in_place", false)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 59
	var kinds: Dictionary[String, int] = {}
	var differ: int = 0
	var altar: Rect2i = data.altar_rect
	for i: int in 220:
		var what: String = ["spread", "spread", "spread", "spread", "channel", "channel", "channel", "holy", "holy", "tree", "station", "altar",
			"tier", "nothing"][rng.randi_range(0, 13)]
		var edits: Array[EditLog.WorldEdit] = []
		var at: Vector2i = Vector2i(rng.randi_range(2, data.size.x - 3), rng.randi_range(2, data.size.y - 3))
		match what:
			"spread":
				edits = sp.spread_now()
			"channel":
				for t: int in 400:
					if not Purify.corrupted_in(data, Purify.channel_area(at)).is_empty():
						break
					at = Vector2i(rng.randi_range(2, data.size.x - 3), rng.randi_range(2, data.size.y - 3))
				var r: Purify.Result = Purify.channel_done(data, at)
				edits = r.edits if r.ok() else edits
			"holy":
				var some: Array[Vector2i] = []
				for t2: int in 4000:
					var c: Vector2i = Vector2i(rng.randi_range(0, data.size.x - 1), rng.randi_range(0, data.size.y - 1))
					if Purify.is_corrupted(data, c):
						some.append(c)
						if some.size() >= rng.randi_range(1, 6):
							break
				edits = Purify.edits_for(data, some)
			"tree":
				var p: int = data.get_value(WorldData.Layer.PLACEABLE, at)
				if p == WorldData.PLACEABLE_TREE:
					edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_STUMP if rng.randi() % 2 == 0
						else WorldData.PLACEABLE_NONE))
				elif p == WorldData.PLACEABLE_NONE or p == WorldData.PLACEABLE_STUMP:
					edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_TREE))
			"station":
				if data.get_value(WorldData.Layer.PLACEABLE, at) == WorldData.PLACEABLE_NONE:
					edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_WORKBENCH))
			"altar":
				data.altar_rect = Rect2i() if data.altar_rect.has_area() else altar
			"tier":
				if data.progress.can_raise():
					data.progress.altar_tier += 1
		apply(data, edits)
		if what == "spread":
			a.spread_added(sp.newest)
			full.spread_added(sp.newest)
		if not edits.is_empty() or what == "altar" or what == "tier":
			var had: int = kinds.get(what, 0)
			kinds[what] = had + 1
		a.sync_world()
		full.sync_world()
		differ += 0 if a.spawn_cells == full.spawn_cells else 1
	note("in place: %s, %d followed in place, %d built again (full: %d)" % [kinds, a.stat("spawn_cells_resynced"), a.stat("spawn_cells_built"),
		full.stat("world_synced")])
	var channels: int = kinds.get("channel", 0)
	check(differ == 0 and channels > 20 and a.stat("spawn_cells_resynced") > 20,
		"over %s: the spawn tiles = the full rebuild's after every sync (%d differ), %d purifications followed in place" % [kinds, differ,
		a.stat("spawn_cells_resynced")])
	data.altar_rect = altar
	a.sync_world()
	check_eq(a.spawn_cells, Arena.surface_spawn_cells(data, SafeZone.for_world(data)), "and at the end, the rule worked out from scratch")
	_check_spread_on_other_terrain()


## Audit 1211 review: spawn tiles a spread grew on another terrain than they were built on (Arena.spread_added) are no longer the full
## rebuild's. A tree grown on tile `t`, a spread landing beside it (the tree keeps `t` out), the tree gone again before the next sync (a
## purification): the list is built again (`t` in it, as the full rebuild has it), not followed in place from the one that missed `t`.
func _check_spread_on_other_terrain() -> void:
	var data: WorldData = world()
	var a: Arena = Arena.new()
	a.setup(data, Config.DEFAULT_SEED)
	var full: Arena = Arena.new()
	full.setup(data, Config.DEFAULT_SEED)
	full.set("resync_in_place", false)
	var reach: int = Config.HERETIC_SPAWN_ASH_REACH_TILES
	var t: Vector2i = Walls.NO_CELL
	for y: int in range(4, data.size.y - 4):
		for x: int in range(4, data.size.x - 4):
			var c: Vector2i = Vector2i(x, y)
			var feet: Vector2 = Arena.spawn_feet(c)
			if t == Walls.NO_CELL and data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE \
					and not Arena.corrupted_within(data, c, reach + 1) and Arena.terrain_can_stand(data, feet) \
					and Combat.box_outside_light(data, a.safe, feet):
				t = c
	var far: Array[Vector2i] = []
	var layer: PackedByteArray = data.layers[WorldData.Layer.CORRUPTION]
	for i: int in layer.size():
		var c2: Vector2i = Vector2i(i % data.size.x, i / data.size.x)
		if layer[i] != 0 and far.size() < 2 and Vector2(c2 - t).length() > 4 * reach + 4:
			far.append(c2)
	var spread: Vector2i = t + Vector2i(1, 0)
	apply(data, [EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, t, WorldData.PLACEABLE_TREE)] as Array[EditLog.WorldEdit])
	apply(data, [EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, spread, 1)] as Array[EditLog.WorldEdit])
	a.spread_added([spread] as Array[Vector2i])
	full.spread_added([spread] as Array[Vector2i])
	var kept_out: bool = not a.spawn_cells.has(t) and not full.spawn_cells.has(t) and a.spawn_cells.has(spread)
	apply(data, [EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, t, WorldData.PLACEABLE_NONE)] as Array[EditLog.WorldEdit])
	apply(data, Purify.edits_for(data, far))
	a.sync_world()
	full.sync_world()
	check(t != Walls.NO_CELL and far.size() == 2 and kept_out and full.spawn_cells.has(t) and a.spawn_cells == full.spawn_cells,
		"a spread beside a tree on %s, the tree gone before the next sync: %s in the spawn tiles again (%s), as the full rebuild's (%s)" % [t, t,
		a.spawn_cells.has(t), a.spawn_cells == full.spawn_cells])


func _check_spawn_tiles() -> void:
	var data: WorldData = world()
	var arena: Arena = Arena.new()
	arena.setup(data, Config.DEFAULT_SEED)
	var start: int = arena.spawn_cells.size()
	check_eq(start, 678, "the generated world's spawn tiles (the smoke's spawn_tiles)")
	check(not arena.sync_world(), "nothing changed: no sync")
	# Purify zone 1 whole.
	var zone1: Array[Vector2i] = []
	var grid: PackedByteArray = data.layers[WorldData.Layer.CORRUPTION]
	for i: int in grid.size():
		if grid[i] == 1:
			zone1.append(Vector2i(i % data.size.x, i / data.size.x))
	apply(data, Purify.edits_for(data, zone1))
	check(arena.sync_world(), "purified: the arena syncs")
	var fresh: Array[Vector2i] = Arena.surface_spawn_cells(data, SafeZone.for_world(data))
	check_eq(arena.spawn_cells, fresh, "its spawn tiles = the rule worked out again on the purified world")
	check(arena.spawn_cells.size() < start, "fewer of them (%d -> %d)" % [start, arena.spawn_cells.size()])
	# Written out: every spawn tile lies within Config.HERETIC_SPAWN_ASH_REACH_TILES of a corrupted tile.
	var r: int = Config.HERETIC_SPAWN_ASH_REACH_TILES
	var stray: int = 0
	for c: Vector2i in arena.spawn_cells:
		var near: bool = false
		for oy: int in range(-r, r + 1):
			for ox: int in range(-r, r + 1):
				near = near or data.get_value(WorldData.Layer.CORRUPTION, c + Vector2i(ox, oy)) != 0
		if not near:
			stray += 1
	check_eq(stray, 0, "no spawn tile around the purified zone any more")
	check_eq(arena.stat("world_synced"), 1, "synced once")
	check_eq(arena.stat("spawn_cells_resynced"), 1,
		"audit #59: followed in place near the purified tiles, not built again from every corrupted tile on the map")
	# step() syncs by itself.
	var zone2: Array[Vector2i] = []
	for i2: int in grid.size():
		if data.layers[WorldData.Layer.CORRUPTION][i2] == 2:
			zone2.append(Vector2i(i2 % data.size.x, i2 / data.size.x))
	apply(data, Purify.edits_for(data, zone2))
	var none: Array[Player] = []
	arena.step(none)
	check_eq(arena.spawn_cells, Arena.surface_spawn_cells(data, SafeZone.for_world(data)), "step() syncs first")
	# All corruption gone: no spawn tile, no spawn.
	var rest: Array[Vector2i] = []
	for i3: int in grid.size():
		if data.layers[WorldData.Layer.CORRUPTION][i3] != 0:
			rest.append(Vector2i(i3 % data.size.x, i3 / data.size.x))
	var h: HereticSim = arena.spawn_heretic(Arena.spawn_feet(rest[0]))
	apply(data, Purify.edits_for(data, rest))
	arena.sync_world()
	check(arena.spawn_cells.is_empty() and not arena.spawns_now(), "no corruption left: nowhere to spawn")
	var p: Player = Player.new()
	p.setup(data, "paladin", data.altar_center_px() + Vector2(0, 200))
	var ps: Array[Player] = [p]
	arena.spawn_timer = Config.HERETIC_SPAWN_INTERVAL_TICKS - 1
	var spawned: int = arena.stat("spawned")
	arena.step(ps)
	check_eq(arena.stat("spawned"), spawned, "and no spawn")
	check(h.alive() and arena.heretics.has(h), "a heretic already there stays")
	p.free()
	check_eq(Purify.corrupted_count(data), 0, "every tile purified")
	check_eq(data.count_value(WorldData.Layer.FLOOR, Terrain.ASH), 0, "no ash floor left")


# --- withered crops revive -------------------------------------------------------------------------------------

func _check_crop_revival() -> void:
	var data: WorldData = world()
	var farm: Farm = Farm.new(data)
	# A lit soil tile; ash two tiles from it (the nearest the art allows), then a crop there withers.
	var soil: Vector2i = Vector2i(-1, -1)
	var ash: Vector2i = Vector2i(-1, -1)
	for i: int in data.layers[WorldData.Layer.FLOOR].size():
		var c: Vector2i = Vector2i(i % data.size.x, i / data.size.x)
		if data.terrain_at(c) != Terrain.SOIL or not Farming.in_light(data, c):
			continue
		for d: Vector2i in [Vector2i(0, -2), Vector2i(0, 2), Vector2i(-2, 0), Vector2i(2, 0)]:
			var t: Vector2i = c + d
			if data.terrain_at(t) == Terrain.GRASS and data.get_value(WorldData.Layer.PLACEABLE, t) == 0 \
					and data.can_set_terrain(t, Terrain.ASH):
				soil = c
				ash = t
				break
		if soil.x >= 0:
			break
	if not check(soil.x >= 0, "a lit soil tile with room for ash two tiles away"):
		return
	data.set_terrain(ash, Terrain.ASH)
	data.set_value(WorldData.Layer.CORRUPTION, ash, 9)
	data.set_value(WorldData.Layer.VEGETATION, soil, Farming.Field.new(Farming.KIND_HEALING, 2, true).value())
	farm.sync_cell(soil)
	apply(data, farm.step())
	var f: Farming.Field = Farming.field_at(data, soil)
	check(f.withered and f.stage == 2, "corruption two tiles away: the crop withers (M5a rule)")
	var progress: int = farm.plots[data.index_of(soil)].progress
	for i2: int in 30:
		apply(data, farm.step())
	check_eq(farm.plots[data.index_of(soil)].progress, progress, "and does not grow")
	# Holy water on the ash: the next farm tick revives it, its stage and growth kept.
	var inv: Inventory = Inventory.new()
	inv.add(Purify.HOLY_WATER, 1)
	var r: Purify.Result = Purify.pour(data, feet_in(ash + Vector2i(0, 1)) if ash.y < soil.y else feet_in(ash + Vector2i(0, -1)),
		inv, 0, ash)
	check(r.ok() and r.cells.has(ash), "the ash purified (%s)" % r.why)
	apply(data, r.edits)
	apply(data, farm.step())
	var g: Farming.Field = Farming.field_at(data, soil)
	check(not g.withered and g.stage == 2, "the next tick it revives, at its stage")
	check(farm.plots[data.index_of(soil)].progress > progress, "and grows on")
	check_eq(farm.stats.get("revived", 0), 1, "one revival counted")


# --- determinism and the world's records ------------------------------------------------------------------------

## A scripted run on the seed-1 world: holy water and channels at fixed ticks (pure rules + the farm), the world hash
## every 50 ticks.
static func scripted(n: int) -> PackedStringArray:
	var data: WorldData = world()
	var farm: Farm = Farm.new(data)
	var out: PackedStringArray = []
	var inv: Inventory = Inventory.new()
	inv.add(Purify.HOLY_WATER, 10)
	var sim: PlayerSim = PlayerSim.new()
	var a: Vector2i = edge_ash(data, 0)
	sim.pos = feet_in(a + Vector2i(0, 1))
	for t: int in n:
		var channel: bool = t % 400 == 10
		if t % 400 == 300:
			var target: Vector2i = edge_ash(data, 0)
			if target.x >= 0:
				sim.pos = feet_in(target + Vector2i(0, 1))
				apply(data, Purify.pour(data, sim.pos, inv, 0, target).edits)
		if channel:
			var at: Vector2i = edge_ash(data, 1)
			if at.x >= 0:
				sim.pos = feet_in(at + Vector2i(0, 1))
		var ev: int = sim.step(data, Vector2i.ZERO, -1, -1, Vector2i.ZERO, TICK, false, false, -1,
			channel and Purify.channel_refusal(data, "paladin", sim.pos).is_empty())
		if ev & PlayerSim.CHANNEL_DONE:
			apply(data, Purify.channel_done(data, sim.channel_cell).edits)
		apply(data, farm.step())
		if t % 50 == 49:
			out.append("%s/%d" % [data.content_hash(), Purify.corrupted_count(data)])
	return out


func _check_determinism() -> void:
	var a: PackedStringArray = scripted(2000)
	var b: PackedStringArray = scripted(2000)
	check_eq(a, b, "the same script twice: the same world every 50 ticks")
	check(a[0] != a[a.size() - 1], "and it purified something (%s -> %s)" % [a[0].get_slice("/", 1), a[a.size() - 1].get_slice("/", 1)])
	# The edits travel as ordinary cell edits (corruption and floor layers) and the snapshot carries the result.
	var data: WorldData = world()
	var copy: WorldData = world()
	var r: Purify.Result = Purify.channel_done(data, edge_ash(data))
	var bytes_ok: bool = true
	for i: int in r.edits.size():
		var msg: PackedByteArray = EditLog.encode_one(r.edits[i], i)
		var back: Array = EditLog.decode_one(msg)
		var idx: int = back[0]
		var e: EditLog.WorldEdit = back[1]
		bytes_ok = bytes_ok and idx == i and e != null and e.layer == r.edits[i].layer and e.cell == r.edits[i].cell \
			and e.value == r.edits[i].value
		if e != null:
			EditLog.apply_to_data(copy, e)
	apply(data, r.edits)
	check(bytes_ok, "the purify edits round-trip the wire format")
	check_eq(copy.content_hash(), data.content_hash(), "applied from the wire: the same world")
	var recv: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(data))
	check(recv != null and recv.content_hash() == data.content_hash(), "the snapshot of a purified world")


# --- the view ---------------------------------------------------------------------------------------------------

func _check_view() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.free_camera = false
	add_node(w)
	w.generate(Config.DEFAULT_SEED)
	await await_frames(1)
	var pv: PurifyView = w.purify_view
	check(pv != null and pv.get_index() < w.entities.get_index() and pv.get_index() > w.decals.get_index(),
		"the purify view draws above the decals, below the entities")
	pv.auto_tick = false
	var a: Vector2i = edge_ash(w.data)
	var r: Purify.Result = Purify.channel_done(w.data, a + Vector2i(0, 1))
	for e: EditLog.WorldEdit in r.edits:
		w.apply_edit(e)
	pv.flash(r.cells)
	var v: Dictionary[String, int] = w.ground.verify()
	check(v["mismatches"] == 0 and v["fallbacks"] == 0, "the purified ground drawn = data (%s)" % v)
	check_eq(pv.ash_layer.get_child_count(), r.cells.size(), "an ash smear on each purified tile")
	var placed: int = 0
	for f: PurifyView.Flash in pv.flashes:
		var tex: Texture2D = f.ash.texture
		var size: Vector2i = Vector2i(tex.get_size())
		# Written out: the smear centred in its tile, whole pixels.
		if f.ash.position == Vector2(f.cell * 16 + (Vector2i(16, 16) - size) / 2) and f.ash.light_mask == Config.LIGHT_LAYER_WORLD:
			placed += 1
	check_eq(placed, r.cells.size(), "each centred on its tile, on the ground's light layer")
	var mat: CanvasItemMaterial = pv.glow.material as CanvasItemMaterial
	check(mat != null and mat.light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED, "the glow is unshaded")
	# The flash: a 1 px square outline, 60 pixels at first, shrinking a pixel per PURIFY_FLASH_TICKS / 8 (written out).
	check_eq(PurifyView.flash_pixels(0).size(), 60, "the first flash: the tile's 60 border pixels")
	var k7: int = 7 * Config.PURIFY_FLASH_TICKS / 8 + 1
	var last: Array[Vector2i] = PurifyView.flash_pixels(k7)
	last.sort()
	check_eq(last, [Vector2i(7, 7), Vector2i(7, 8), Vector2i(8, 7), Vector2i(8, 8)] as Array[Vector2i], "the last: the 2x2 middle")
	check(PurifyView.flash_pixels(Config.PURIFY_FLASH_TICKS).is_empty(), "then none")
	pv.advance(Config.PURIFY_ASH_TICKS - 1)
	check_eq(pv.ash_layer.get_child_count(), r.cells.size(), "the ash stays Config.PURIFY_ASH_TICKS")
	pv.advance(1)
	check(pv.ash_layer.get_child_count() == 0 and pv.flashes.is_empty(), "then the ash is gone")
	# The channel's motes: on the ring at (radius + 0.5) tiles, one lit at the start, all at the end.
	var pts: Array[Vector2i] = PurifyView.mote_points(a)
	var centre: Vector2 = (Vector2(a) + Vector2(0.5, 0.5)) * 16.0
	var off: int = 0
	for p: Vector2i in pts:
		if absf((Vector2(p) + Vector2.ONE).distance_to(centre) - (Config.PURIFY_RADIUS_TILES + 0.5) * 16.0) > 1.0:
			off += 1
	check(pts.size() == Config.PURIFY_MOTES and off == 0, "motes on the ring (%d off)" % off)
	check(pts[0].x + 1 == roundi(centre.x) and pts[0].y < centre.y, "the first at the top")
	check_eq(PurifyView.motes_lit(1), 1, "one mote at the channel's start")
	check_eq(PurifyView.motes_lit(Config.PURIFY_CHANNEL_TICKS), Config.PURIFY_MOTES, "all of them on its last tick")
	check(PurifyView.motes_lit(Config.PURIFY_CHANNEL_TICKS / 2) > 1 and PurifyView.motes_lit(Config.PURIFY_CHANNEL_TICKS / 2) < Config.PURIFY_MOTES,
		"some half way")
	# A reload of the world clears the view.
	pv.flash(r.cells)
	w.load_data(w.data)
	check(pv.flashes.is_empty() and pv.ash_layer.get_child_count() == 0, "load_data clears it")


# --- main.tscn offline -------------------------------------------------------------------------------------------

func _tick(main: Main, p: Player, mouse: Vector2, n: int, press: bool, dir: Vector2i = Vector2i.ZERO) -> void:
	for i: int in n:
		p.begin_tick()
		p.tick_controls(dir, mouse, true, press and i == 0, false, TICK)
		main.step_altar_hold(p)
		main.step_farms()
		main._show_prompt()
		main._show_purify()


static func centre_of(c: Vector2i) -> Vector2:
	return Vector2(c * 16) + Vector2(8, 8)


func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.spawn("paladin")
	var p: Player = main.player
	if not check(p != null and p.purify_on and main.purify_on, "offline: purification on"):
		return
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	var data: WorldData = main.world.data
	var a: Vector2i = edge_ash(data)
	p.teleport(feet_in(a + Vector2i(0, 1)))
	var mouse: Vector2 = centre_of(a)
	_tick(main, p, mouse, 1, false)
	# F with nothing on the target tile: the channel starts on the next frame.
	var before: int = Purify.corrupted_count(data)
	var spawn_before: int = main.arenas[Config.MAP_SURFACE].spawn_cells.size()
	main.pick_up()
	check_eq(p.channel_tick, 0, "F asks for the channel (the next frame starts it)")
	_tick(main, p, mouse, 1, false)
	check(p.channel_tick == 1 and p.channel_cell == a + Vector2i(0, 1), "the channel started at the feet tile")
	check_eq(p.character.action, Config.PURIFY_ANIM, "showing the channel pose (the magic action)")
	check_eq(main.world.purify_view.channels.size(), 1, "and its motes")
	var want: Array[Vector2i] = disc_corrupted(data, a + Vector2i(0, 1), Config.PURIFY_RADIUS_TILES)
	_tick(main, p, mouse, Config.PURIFY_CHANNEL_TICKS - 2, false)
	check_eq(Purify.corrupted_count(data), before, "nothing purified before its last tick")
	_tick(main, p, mouse, 1, false)
	check_eq(Purify.corrupted_count(data), before - want.size(), "its last tick purified the disc (%d tiles)" % want.size())
	check(main.world.purify_view.flashes.size() == want.size() and main.world.purify_view.channels.is_empty(),
		"the purified tiles flash, the motes are gone")
	check(main.arenas[Config.MAP_SURFACE].spawn_cells.size() < spawn_before, "the arena's spawn tiles followed")
	check_eq(main.world.ground.verify()["mismatches"], 0, "drawn = data")
	check_eq(main.purified, want.size(), "Main counted them")
	# A move breaks the next one.
	var a2: Vector2i = edge_ash(data)
	p.teleport(feet_in(a2 + Vector2i(0, 1)))
	_tick(main, p, centre_of(a2), 1, false)
	var b2: int = Purify.corrupted_count(data)
	main.pick_up()
	_tick(main, p, centre_of(a2), 10, false)
	check_eq(p.channel_tick, 10, "a second channel runs")
	_tick(main, p, centre_of(a2), 1, false, Vector2i(1, 0))
	check_eq(p.channel_tick, 0, "a step breaks it")
	_check_kept_press(main, p, centre_of(a2))
	# F while walking says to stand still, alone and as a session's request; not beside a downed friend, whom that F raises.
	var ask: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	ask.op = NetProtocol.Op.CHANNEL
	ask.dir = Vector2i(1, 0)
	var ally: Player = main.add_ally("archer", true)
	for near: bool in [true, false]:
		ally.teleport(p.sim_position + Vector2(14 if near else 200, 0))
		for how: Callable in [main._on_purify_refused.bind("channel", Prayer.WHY_MOVING), main._on_request_made.bind(ask)] as Array[Callable]:
			main.hud.clear_refusal()
			how.call()
			check_eq(main.hud.refused_now(), "" if near else NamesKo.refusal(Prayer.WHY_MOVING), "a friend down beside: %s" % near)
	main.allies.erase(ally)
	# In a session the host cleanses; a full channel that found nothing left says so on the paladin's machine, as alone.
	var role: int = main.net.role
	main.net.role = NetSession.Role.CLIENT
	var left: int = Purify.corrupted_count(data)
	for clean: bool in [true, false]:
		main.hud.clear_refusal()
		main._on_channel_done(Vector2i(3, 3) if clean else a2)
		check_eq(main.hud.refused_now(), NamesKo.refusal(Purify.WHY_CLEARED) if clean else "", "a session's channel done, nothing left there: %s" % clean)
	check_eq(Purify.corrupted_count(data), left, "and nothing is cleansed here before the host does")
	main.net.role = role
	ally.queue_free()
	_tick(main, p, centre_of(a2), Config.PURIFY_CHANNEL_TICKS, false)
	check_eq(Purify.corrupted_count(data), b2, "nothing purified")
	# F on a gatherable picks it up (no channel).
	var gat: Vector2i = Vector2i(-1, -1)
	for c: Vector2i in WorldItems.gatherable_cells(data):
		if data.terrain_at(c) == Terrain.ASH and data.get_value(WorldData.Layer.VEGETATION, c + Vector2i(0, 1)) == 0 \
				and data.get_value(WorldData.Layer.PLACEABLE, c + Vector2i(0, 1)) == 0:
			gat = c
			break
	if check(gat.x >= 0, "a gatherable on the ash"):
		p.teleport(feet_in(gat + Vector2i(0, 1)))
		_tick(main, p, centre_of(gat), 1, false)
		var item: StringName = WorldItems.gatherable_at(data, gat)
		main.pick_up()
		_tick(main, p, centre_of(gat), 1, false)
		check(p.inventory.count_of(item) == 1 and p.channel_tick == 0, "F on a gatherable on the ash picks it up, no channel")
	# Holy water: a click plays the pour; its effect frame purifies the 3x3; one used.
	var a3: Vector2i = edge_ash(data)
	p.teleport(feet_in(a3 + Vector2i(0, 1)))
	p.inventory.add(Purify.HOLY_WATER, 2)
	for i: int in p.inventory.hotbar_size:
		var s: ItemStack = p.inventory.stack_at(i)
		if s != null and s.id == Purify.HOLY_WATER:
			p.inventory.select(i)
	var hw: Array[Vector2i] = []
	for y: int in range(a3.y - 1, a3.y + 2):
		for x: int in range(a3.x - 1, a3.x + 2):
			if data.get_value(WorldData.Layer.CORRUPTION, Vector2i(x, y)) != 0:
				hw.append(Vector2i(x, y))
	var b3: int = Purify.corrupted_count(data)
	_tick(main, p, centre_of(a3), 1, true)
	check_eq(p.action_anim, Config.HOLY_WATER_ANIM, "a click with holy water plays the pour")
	_tick(main, p, centre_of(a3), Purify.impact_tick() - 1, false)
	check_eq(Purify.corrupted_count(data), b3, "not before its effect frame")
	_tick(main, p, centre_of(a3), 1, false)
	check_eq(Purify.corrupted_count(data), b3 - hw.size(), "its effect frame purified the 3x3 (%d)" % hw.size())
	check_eq(p.inventory.count_of(Purify.HOLY_WATER), 1, "one holy water used")
	_tick(main, p, centre_of(a3), 40, false)
	# On clean grass: refused, nothing plays.
	var g: Vector2i = clean_grass(data)
	p.teleport(feet_in(g + Vector2i(0, 1)))
	_tick(main, p, centre_of(g), 1, true)
	check(p.action_anim < 0 and p.inventory.count_of(Purify.HOLY_WATER) == 1, "nothing to purify: no pour, nothing used")
	_check_in_vain(main, p)
	_check_wide(main, p)
	# Another class: F next to the ash does not channel.
	main.spawn("cleric")
	var q: Player = main.player
	q.local_input = false
	var a4: Vector2i = edge_ash(data)
	q.teleport(feet_in(a4 + Vector2i(0, 1)))
	_tick(main, q, centre_of(a4), 1, false)
	main.pick_up()
	_tick(main, q, centre_of(a4), 2, false)
	check_eq(q.channel_tick, 0, "a cleric's F next to the ash starts no channel (paladin only)")
	main.hud._note_texts.clear()
	main.hud._note_until.clear()
	main._note_broken(WorldData.PLACEABLE_ASH_SHRINE_BROKEN, Vector2i.ZERO)
	check(main.hud._note_texts.size() == 1 and not main.hud.noting(NamesKo.SEAL_HERE), "nor is a cleric told of the paladin's as a shrine falls")


## Beside a broken shrine the paladin sees how far it reaches before F, and it does.
## How many of the tiles a channel round tile `c` cleanses the spread has again after ten minutes (on a copy of `data`).
func _taken_again(data: WorldData, c: Vector2i) -> int:
	var d: WorldData = SurfaceGen.generate(data.world_seed, data.size, Village.Kind.OAK)
	for layer: int in data.layers.size():
		d.layers[layer] = data.layers[layer].duplicate()
	var cells: Array[Vector2i] = Purify.channel_done(d, c).cells
	apply(d, Purify.edits_for(d, cells))
	var s: CorruptionSpread = CorruptionSpread.new()
	s.setup(d, null, d.world_seed, SurfaceGen.ash_zones_of(d))
	for i: int in 60:
		apply(d, s.spread_now())
	var n: int = cells.filter(func(t: Vector2i) -> bool: return Purify.is_corrupted(d, t)).size()
	print("  cleansed %d round %s, after %d s %d of them corrupted again" % [cells.size(), c, 60 * Config.SPREAD_INTERVAL_TICKS / 60, n])
	return n


## While the zone's shrine stands F's offer brings the note that it is in vain, once, and not in a fight.
func _check_in_vain(main: Main, p: Player) -> void:
	var data: WorldData = main.world.data
	var a: Vector2i = edge_ash(data)
	p.teleport(feet_in(a + Vector2i(0, 1)))
	main.hud._note_texts.clear()
	main.hud._kept_back.clear()
	var at: Vector2i = a + Vector2i(0, -2)
	var was: int = data.get_value(WorldData.Layer.PLACEABLE, at)
	main._ticks_run = 0  # _tick does not count them: it looks on each
	var looks: Callable = func() -> int:
		_tick(main, p, centre_of(a), 2, false)
		return main.hud._note_texts.count(NamesKo.PURIFY_IN_VAIN)
	data.set_value(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	check_eq([looks.call(), main.hud.prompt.size()], [0, 2], "a broken shrine: offered, and nothing said")
	data.set_value(WorldData.Layer.PLACEABLE, at, WorldData.PLACEABLE_ASH_SHRINE)
	main.hud.fighting = true
	main._show_prompt()
	check(not main.hud.prompt_told(NamesKo.PURIFY_IN_VAIN), "not in a fight")
	main.hud.fighting = false
	check_eq(looks.call(), 1, "it stands: said")
	main.hud._note_texts.clear()
	check_eq(looks.call(), 0, "once")
	data.set_value(WorldData.Layer.PLACEABLE, at, was)


func _check_wide(main: Main, p: Player) -> void:
	var data: WorldData = main.world.data
	var a: Vector2i = edge_ash(data)
	var feet: Vector2i = a + Vector2i(0, 1)
	p.teleport(feet_in(feet))
	_tick(main, p, centre_of(a), 1, false)
	check_eq(main.prompt_for(p)[1], NamesKo.PROMPT_PURIFY, "away from any broken shrine: the ground")
	var small: Array[PurifyView.Channel] = main.world.purify_view.channels
	if check(small.size() == 1, "how far it reaches is drawn before F"):
		check(small[0].centre == feet and small[0].ticks == 0 and small[0].reach == Config.PURIFY_RADIUS_TILES, "round his feet, 3 tiles, not begun")
	check_eq(main.hud.prompt[1], NamesKo.PROMPT_IN_RING[NamesKo.PROMPT_PURIFY], "and F's words name the ring")
	main.hud.fighting = true
	main._show_prompt()
	main._show_purify()
	check(main.world.purify_view.channels.is_empty() and main.hud.prompt[1] == NamesKo.PROMPT_PURIFY, "not in a fight, and then they name none")
	main.hud.fighting = false
	var bench: Crafting.StationAt = Crafting.StationAt.new()
	bench.kind = Crafting.WORKBENCH
	bench.rect = Rect2i(feet, Vector2i.ONE)
	main.open_crafting(bench)
	_tick(main, p, centre_of(a), 1, false)
	check(main.hud.prompt.is_empty() and main.world.purify_view.channels.is_empty(), "nor behind a window, where F's words are gone too")
	main.close_crafting()
	p.vitals.hurt_ticks = 10
	main._show_purify()
	check(main.world.purify_view.channels.is_empty(), "nor while he flinches: F would do nothing")
	p.vitals.hurt_ticks = 0
	main.world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, a + Vector2i(2, -1), WorldData.PLACEABLE_ASH_SHRINE))
	check_eq(main.prompt_for(p)[1], NamesKo.PROMPT_PURIFY, "beside one that stands: the ground too")
	var falls: EditLog.WorldEdit = EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, a + Vector2i(2, -1), WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	main.world.apply_edit(falls)
	main._log_edit(falls)
	check(main.hud.noting(NamesKo.SEAL_HERE), "a paladin is told as the shrine falls")
	_tick(main, p, centre_of(a), 1, false)
	check_eq(main.prompt_for(p)[1], NamesKo.PROMPT_PURIFY_WIDE, "beside it: F says so")
	var shown: Array[PurifyView.Channel] = main.world.purify_view.channels
	if check(shown.size() == 1, "and its reach is drawn"):
		check(shown[0].centre == feet and shown[0].ticks == 0 and shown[0].reach == 7, "round his feet, 7 tiles, not begun")
	check_eq(main.hud.prompt[1], NamesKo.PROMPT_IN_RING[NamesKo.PROMPT_PURIFY_WIDE], "F's words name it")
	_tick(main, p, centre_of(a), 1, false, Vector2i(0, 1))
	check(main.world.purify_view.channels.is_empty(), "not while he walks")
	p.teleport(feet_in(feet))
	_tick(main, p, centre_of(a), 1, false)
	var before: int = Purify.corrupted_count(data)
	var near: int = disc_corrupted(data, feet, 3).size()
	var want: int = disc_corrupted(data, feet, 7).size()
	main.pick_up()
	_tick(main, p, centre_of(a), 1, false)
	shown = main.world.purify_view.channels
	check(shown.size() == 1 and shown[0].ticks == 1 and shown[0].reach == 7, "begun: the same ring closes")
	_tick(main, p, centre_of(a), Config.PURIFY_CHANNEL_TICKS - 1, false)
	check(before - Purify.corrupted_count(data) == want and want > near, "all of it at once (%d, not %d)" % [want, near])
	_tick(main, p, centre_of(a), 1, false)
	check(main.world.purify_view.channels.is_empty(), "nothing left beside him: no ring")


# --- a session (M5c: the host purifies; tests/test_net_fields.gd has the whole session) --------------------------

func _check_session() -> void:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.free_camera = false
	add_node(w)
	w.generate(Config.DEFAULT_SEED)
	var s: NetSession = NetSession.new()
	s.name = &"PurifyTestNet"
	add_node(s)
	s.world = w
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHostScript.new(s)
	s.host = host
	var data: WorldData = w.data
	var a: Vector2i = edge_ash(data)
	var m: NetMember = s.add_member(2, 7, "paladin", feet_in(a + Vector2i(0, 1)), RigData.Dir.NORTH)
	m.gate = InputGate.new()
	m.player.inventory.add(Purify.HOLY_WATER, 3)
	var before: int = Purify.corrupted_count(data)
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(1, Vector2i.ZERO)
	f.op = NetProtocol.Op.USE
	f.slot = 0
	f.cell = a
	f.map = Config.MAP_SURFACE
	m.player.begin_tick()
	host.run_frame(m, f)
	check_eq(m.player.action_anim, Config.HOLY_WATER_ANIM, "M5c: a holy water USE plays the pouring action on the host")
	for i: int in Purify.impact_tick():
		m.player.begin_tick()
		host.run_frame(m, NetProtocol.InputFrame.new(2 + i, Vector2i.ZERO))
	var poured: int = before - Purify.corrupted_count(data)
	check(poured > 0 and m.player.inventory.count_of(Purify.HOLY_WATER) == 2,
		"its effect frame purifies the 3x3 (%d tiles) and uses one" % poured)
	# CHANNEL: the paladin's channel runs on the host from its frames and purifies its disc.
	for i: int in PlayerSim.action_ticks(Config.HOLY_WATER_ANIM):
		m.player.begin_tick()
		host.run_frame(m, NetProtocol.InputFrame.new(100 + i, Vector2i.ZERO))
	m.player.teleport(feet_in(edge_ash(data) + Vector2i(0, 1)))  # next to corruption again (the pour took the first edge)
	var mid: int = Purify.corrupted_count(data)
	var ch: NetProtocol.InputFrame = NetProtocol.InputFrame.new(200, Vector2i.ZERO)
	ch.op = NetProtocol.Op.CHANNEL
	ch.map = Config.MAP_SURFACE
	m.player.begin_tick()
	host.run_frame(m, ch)
	check_eq(m.player.channel_tick, 1, "a CHANNEL request starts the channel on the host")
	for i: int in Config.PURIFY_CHANNEL_TICKS - 1:
		m.player.begin_tick()
		host.run_frame(m, NetProtocol.InputFrame.new(201 + i, Vector2i.ZERO))
	check(m.player.channel_tick == 0 and Purify.corrupted_count(data) < mid,
		"after %d frames it purified around its tile (%d -> %d)" % [Config.PURIFY_CHANNEL_TICKS, mid, Purify.corrupted_count(data)])
	check(s.log_for(Config.MAP_SURFACE).size() > 0, "as numbered edits")
	# Beside a broken shrine the host's reaches 7 tiles.
	var b: Vector2i = edge_ash(data)
	data.set_value(WorldData.Layer.PLACEABLE, b + Vector2i(2, -1), WorldData.PLACEABLE_ASH_SHRINE_BROKEN)
	m.player.teleport(feet_in(b + Vector2i(0, 1)))
	var had: int = Purify.corrupted_count(data)
	var want: int = disc_corrupted(data, b + Vector2i(0, 1), 7).size()
	ch = NetProtocol.InputFrame.new(600, Vector2i.ZERO)
	ch.op = NetProtocol.Op.CHANNEL
	ch.map = Config.MAP_SURFACE
	m.player.begin_tick()
	host.run_frame(m, ch)
	for i: int in Config.PURIFY_CHANNEL_TICKS - 1:
		m.player.begin_tick()
		host.run_frame(m, NetProtocol.InputFrame.new(601 + i, Vector2i.ZERO))
	check(had - Purify.corrupted_count(data) == want and want > 29, "beside a broken shrine: %d tiles at once" % want)
