extends "res://tests/base_test.gd"
## tools/player_bot.gd, what the balance is measured with (docs/design/balance.md): what he sees coming is what the arena does. For every kind of foe that
## strikes, from eight sides and with him stepped aside by so much: once he has had time to see it, a blow that lands is known on every tick
## till it does, and when. What it does not hold: what he does about it.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const PlayerBot := preload("res://tools/player_bot.gd")
const Day1 := preload("res://tools/day1_bot.gd")
const ViewLog := preload("res://tools/view_log.gd")
const FAR: Dictionary[StringName, float] = {&"knife": 20.0, &"crossbow": 90.0, &"firebomb": 80.0, &"flagellant": 80.0, &"hound": 40.0, &"bloated": 20.0, &"root": 90.0,
	&"horned": 20.0, &"shadow": 60.0, &"scorcher": 80.0}
const ASIDE: Array[float] = [0.0, 6.0, 12.0, 18.0, 26.0]
## The elites whose attack is one from its beginning (another's second blow, a pool: a new thing to see).
const ELITES: Array[StringName] = [&"knife", &"crossbow", &"root", &"scorcher"]
const SHOOT: Array[StringName] = [&"crossbow", &"root"]
const OFF: int = 3  # what PlayerBot._lands leaves


## Of the attacks of one kind: how many landed, how many of those he did not know of on some tick or not when, and how many he feared that did not land.
class Count:
	extends RefCounted
	var landed: int = 0
	var unseen: int = 0
	var off: int = 0
	var feared: int = 0


## The horned one's attack is the heavy one.
var _heavy: bool = false


func run() -> Array[String]:
	for kind: StringName in FAR:
		_check_kind(kind, false, 0)
	for kind: StringName in ELITES:
		_check_kind(kind, true, 0)
	_check_kind(HereticSim.HOUND, false, 40)  # slowed (percent)
	_check_kind(HereticSim.BLOATED, false, 0, true)
	_heavy = true
	_check_kind(HereticSim.HORNED, false, 0)
	_heavy = false
	_check_shield()
	_check_gone()
	for kind: StringName in SHOOT:
		_check_kind(kind, false, 0, false, Talents.SPITS)
	Combat._up = Vector2.UP.rotated(-PI / 4.0)  # the ground turned under the camera: a bolt is drawn over its line another way, and so is he
	for kind: StringName in SHOOT:
		_check_kind(kind, false, 0)
	for turned: int in 4:
		Combat._up = Vector2.UP.rotated(-turned * PI / 4.0)
		_check_line()
	Combat.look_from(null)
	_check_corners()
	_check_tilt()
	_check_lava()
	_check_brew()
	_check_back()
	_check_fire()
	_check_torn()
	_check_hand()
	_check_over()
	_check_broken_enchant()
	_check_all()
	for cam: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.CAVE, MapCam.MA] as Array[MapCam]:
		_check_screen(cam)
	return failures


## The ground a bot takes for what is on his screen (day1_bot, view_log) is what the camera shows, turned or not; and how he pushes a stick comes out as the
## way he meant.
func _check_screen(cam: MapCam) -> void:
	var look: String = "tilt %.0f, %d turns" % [cam.tilt, cam.turns]
	var view: Vector2 = cam.view_of(Vector2(480, 270))
	var ground: PackedVector2Array = ViewLog.ground(cam, view)
	for i: int in 144:
		var on: Vector2 = Vector2(i % 12, floorf(i / 12.0)) / 5.0 - Vector2.ONE * 1.1  # of the picture: -1.1 to 1.1, right and up, never on its edge
		var w: Vector3 = cam.over(view, on, 0.0)
		var at: Vector2 = Vector2(w.x, w.z * cam.depth) / Ground3D.PX / Config.TILE
		var shown: bool = maxf(absf(on.x), absf(on.y)) < 1.0
		var row: Vector2 = ViewLog.row(ground, at.y)
		if not check(Geometry2D.is_point_in_polygon(at, ground) == shown and (row.x <= at.x and at.x <= row.y) == shown, "%s: %s of the picture is ground %s" % [look, on, at]):
			break
	var was: MapCam = MapCam.now
	MapCam.now = cam
	for i: int in 16:
		var way: Vector2 = Vector2.from_angle(i * TAU / 16.0 + 0.1)
		check(cam.on_map(Ground3D.over_ground(PadHands.pushed(way))).normalized().distance_to(way) < 0.001, "%s: the stick points %s" % [look, way])
	for way: Vector2i in Aim.SECTOR_OFFSETS:
		check_eq(cam.key(Pad.dir8(PadHands.walked(way, false))), way, "%s: the stick walks %s" % [look, way])
	for way: Vector2i in Prayer.DIR_VECTORS:
		check_eq(Pad.dir4(PadHands.walked(way, true)), way, "%s: a prayer's answer is the arrow %s" % [look, way])
	for way: int in NamesKo.COMPASS.size():
		check(Day1.Day.side_said("%s 깊은 곳에서" % NamesKo.side(way)).distance_to(Vector2.from_angle(way * PI / 4.0)) < 0.001, "%s: the line says %s" % [look, NamesKo.side(way)])
	check_eq(Day1.Day.side_said("던전 깊은 곳에서"), Vector2.ZERO, "%s: the line names no side" % look)
	MapCam.now = was


## The pad's bot tilts the stick so that the game's own reading of it (Pad.aim_point) is where the mouse would be, for every skill as far as that goes.
func _check_tilt() -> void:
	var p: Player = Player.new()
	p.setup(C.open_world(Vector2i(40, 40)), "paladin", Vector2(320, 320))
	p.inventory.add(&"sword", 1)
	PlayerBot.dress(p, "basic", {})
	var was: Array = [Pad._aim, Pad._tilt]
	Pad._aim = PadHands.pushed(Vector2.RIGHT)
	for id: StringName in [&"", &"arrow_rain", &"rockfall", &"judgement", Skills.POTION_THROW] as Array[StringName]:
		for px: float in [Pad.AIM_ARMED_PX, 60.0, 90.0] as Array[float]:
			Pad._tilt = PadHands.tilt(px, Pad.AIM_ARMED_PX, id)
			check(absf(Pad.aim_point(p, id).distance_to(Pad._aim_from(p)) - px) < 0.01, "'%s': the stick points %d px off" % [id, px])
		check_eq(PadHands.tilt(Pad.far(id) + 50.0, Pad.AIM_ARMED_PX, id), 1.0, "'%s': farther than it goes is the whole tilt" % id)
	Pad._aim = was[0]
	Pad._tilt = was[1]
	p.free()


## A herbalist has his own brew with him, another what the merchant sells.
func _check_brew() -> void:
	for c: String in ["herbalist", "paladin"] as Array[String]:
		var p: Player = Player.new()
		p.setup(C.open_world(Vector2i(40, 40)), c, Vector2(320, 320))
		p.inventory.add(Combat.class_weapon(c), 1)
		check_eq(PlayerBot.dress(p, "basic", {&"potion_healing": 3}), "", "%s: three potions fit" % c)
		var at: int = PlayerBot.slot_of(p.inventory, &"potion_healing")
		check(at >= 0 and p.inventory.stack_at(at).grade == (ItemDB.Grade.FINE if c == "herbalist" else ItemDB.Grade.COMMON), "%s: the potions' grade" % c)
		p.free()


## Sight is a line and the body is not: from every place round a block he gets to one on the other side of its corner.
func _check_corners() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	for c: Vector2i in [Vector2i(19, 19), Vector2i(20, 19), Vector2i(21, 19), Vector2i(19, 20), Vector2i(20, 20), Vector2i(21, 20)] as Array[Vector2i]:
		C.wall(d, c)
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(Vector2.ZERO, HereticSim.ROOT)
	var hung: PackedStringArray = []
	var tried: int = 0
	for i: int in 24:
		var from: Vector2 = Vector2(328, 320) + Vector2(56, 0).rotated(i * TAU / 24.0)
		for turn: float in [70.0, 100.0, 130.0]:
			h.pos = Vector2(328, 320) + Vector2(56, 0).rotated(i * TAU / 24.0 + deg_to_rad(turn))
			if not Movement.can_stand(d, from) or not Movement.can_stand(d, h.pos):
				continue
			tried += 1
			var p: Player = Player.new()
			p.setup(d, "miner", from)
			p.inventory.add(&"pickaxe", 1)
			PlayerBot.dress(p, "basic", {})
			var bot: PlayerBot = PlayerBot.new(null, a, p, "novice", "basic", 1)
			if not bot.walks_up(10 * Config.NET_TICK_RATE):
				hung.append("%s to %s" % [from.round(), h.pos.round()])
			p.free()
	check(tried > 40, "%d ways round the block" % tried)
	check(hung.is_empty(), "he hangs on the corner: %s" % ", ".join(hung.slice(0, 6)))


## Nor does an eye or a shot stop at lava, and a walk does: he goes round a long pool to one he sees over it, and does not turn back at the sight of it.
func _check_lava() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	d.put_placeable(Rect2i(18, 10, 3, 20), WorldData.PLACEABLE_LAVA)
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(Vector2.ZERO, HereticSim.ROOT)
	for y: int in [14, 20, 25] as Array[int]:
		var p: Player = Player.new()
		p.setup(d, "paladin", Arena.spawn_feet(Vector2i(16, y)))
		h.pos = Arena.spawn_feet(Vector2i(23, y))
		p.inventory.add(&"sword", 1)
		PlayerBot.dress(p, "basic", {})
		var bot: PlayerBot = PlayerBot.new(null, a, p, "novice", "basic", 1)
		bot.way_tiles = 1600  # all of it, as who walks a dungeon (hour_bot.gd)
		check(Combat.line_clear(d, Combat.body_point(p.sim_position), Combat.body_point(h.pos)), "he sees over the lava")
		check(bot.walks_up(15 * Config.NET_TICK_RATE), "from row %d he gets round the lava to whom he sees over it" % y)
		p.free()


## The line whose feet he takes a bolt to hurt lies in the middle of those it does hurt (Combat.shot_hits_body), and is as wide.
func _check_line() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	var p: Player = Player.new()
	p.setup(d, "paladin", Vector2(320, 320))
	p.inventory.add(&"sword", 1)
	PlayerBot.dress(p, "basic", {})
	var bot: PlayerBot = PlayerBot.new(null, K.kind_arena(d), p, "ordinary", "basic", 1)
	for turn: int in 8:
		var dir: Vector2 = Vector2.RIGHT.rotated(turn * TAU / 8.0)
		var hit: Vector2 = Vector2(INF, -INF)  # the feet farthest to either side
		for aside: int in range(-60, 61):
			var feet: Vector2 = p.sim_position + dir.orthogonal() * aside * 0.5
			if range(-40, 41).any(func(px: int) -> bool: return Combat.shot_hits_body(p.sim_position + dir * px, feet)):
				hit = Vector2(minf(hit.x, aside * 0.5), maxf(hit.y, aside * 0.5))
		var t: PlayerBot.Threat = bot._shot(1, 0, 1.0, p.sim_position, dir, 90.0, 200.0)
		check(absf((t.at - p.sim_position).dot(dir.orthogonal()) - (hit.x + hit.y) / 2.0) < 0.6 and absf(t.half - (hit.y - hit.x) / 2.0) < 0.6,
			"up %s, a bolt %s: it hurts from %.1f to %.1f aside, he takes %s, %.1f to either side" % [Combat.lifted(1.0), dir, hit.x, hit.y, t.at - p.sim_position, t.half])
	p.free()


## Drawn off behind a wall he goes round it to where he waits (seen: a party before a tomb's room, for good).
func _check_back() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	for x: int in range(14, 27):
		C.wall(d, Vector2i(x, 20))
	var p: Player = Player.new()
	p.setup(d, "miner", Vector2(20.5, 24.5) * Config.TILE)
	p.inventory.add(&"pickaxe", 1)
	PlayerBot.dress(p, "basic", {})
	var bot: PlayerBot = PlayerBot.new(null, K.kind_arena(d), p, "ordinary", "basic", 1)
	bot.stay = Vector2(20.5, 16.5) * Config.TILE
	check(bot.walks_back(10 * Config.NET_TICK_RATE), "he does not find back round the wall: at %s" % p.sim_position)
	p.free()


## With nobody to fight he does not stay where it burns (seen: five seconds of it, his foe gone and two potions left).
func _check_fire() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	C.wall(d, Vector2i(22, 20))  # not the way he would take
	var p: Player = Player.new()
	p.setup(d, "paladin", Vector2(20.5, 20.5) * Config.TILE)
	p.inventory.add(&"sword", 1)
	PlayerBot.dress(p, "basic", {})
	var a: Arena = K.kind_arena(d)
	var bot: PlayerBot = PlayerBot.new(null, a, p, "novice", "basic", 1)
	var at: Vector2 = p.sim_position
	var none: Array[PlayerBot.Threat] = []
	check_eq(bot._best_dir(none, false), Vector2i.ZERO, "nobody and no fire: he stands")
	var f: Arena.Fire = Arena.Fire.new()
	f.pos = at - Vector2(10, 0)
	f.radius = 24.0
	f.ticks = 100000
	a.fires.append(f)
	for t: int in 60:
		bot.play()
	check(p.sim_position.distance_to(f.pos) > f.radius and p.sim_position.distance_to(at) < 32.0, "nobody, and it burns under him: off it and no farther (%.0f px from the middle)" % p.sim_position.distance_to(f.pos))
	p.free()


## In a fire: once he has turned straight round in it he takes the shortest way out and keeps to it (a miner went to and fro in one by a wall till he was down).
func _check_torn() -> void:
	var p: Player = Player.new()
	p.setup(C.open_world(Vector2i(40, 40)), "miner", Vector2(320, 320))
	p.inventory.add(&"pickaxe", 1)
	PlayerBot.dress(p, "iron", {})
	var a: Arena = K.kind_arena(p.data)
	var bot: PlayerBot = PlayerBot.new(null, a, p, "novice", "iron", 1)
	bot._foe = a.spawn_heretic(p.sim_position + Vector2(0, -60), &"firebomb")
	var f: Arena.Fire = Arena.Fire.new()
	f.pos = p.sim_position - Vector2(0, 4)
	f.radius = 20.0
	f.ticks = 100000
	a.fires.append(f)
	var none: Array[PlayerBot.Threat] = []
	var to: Vector2i = bot._best_dir(none, true)
	check(to.y < 0 and bot._off_fire() == Vector2i(0, 1), "to his foe through it, the shortest way out is the other (%s, %s)" % [to, bot._off_fire()])
	check_eq(bot._best_dir(none, true), to, "and so on")
	bot._goes = -to
	check_eq(bot._best_dir(none, true), Vector2i(0, 1), "turned round: the shortest way")
	p.sim_position += Vector2(0, 3)
	check_eq(bot._best_dir(none, true), Vector2i(0, 1), "and on till he is out")
	p.sim_position = f.pos + Vector2(0, 30)
	bot._best_dir(none, true)
	check(not bot._torn, "out of it he weighs again")
	p.free()


## One tick of his and the arena's, where nobody hands it his blow (the game's main scene does): it lands on `h` if it reaches.
func _plays(bot: PlayerBot, a: Arena, p: Player, h: HereticSim) -> void:
	bot.play()
	if p.action_anim >= 0 and p.action_tick == Combat.impact_tick(&"sword"):
		a.player_attack(p, &"sword", Combat.aim_code(h.pos - p.sim_position))
	a.step([p] as Array[Player])


## Who goes round the horned one's shield strikes it from behind as it stands after its heavy blow, and is not struck; who does not strikes the shield.
func _check_shield() -> void:
	for round_it: bool in [true, false]:
		var guarded: int = 0
		for turn: int in 8:
			var d: WorldData = C.open_world(Vector2i(40, 40))
			var a: Arena = K.kind_arena(d)
			var h: HereticSim = a.spawn_heretic(Vector2(320, 320), HereticSim.HORNED)
			h.hp = 10000
			var p: Player = Player.new()
			p.setup(d, "paladin", h.pos + Vector2(20, 0).rotated(turn * TAU / 8.0))
			p.inventory.add(&"sword", 1)
			p.skills_on = true
			PlayerBot.dress(p, "basic", {})
			var bot: PlayerBot = PlayerBot.new(null, a, p, "ordinary", "basic", 1)
			bot.casts = false
			bot.flanks = round_it
			a._start_attack(h, p.sim_position - h.pos)
			a._raise_slam(h, true)
			h.has_target = true
			h.target_id = p.get_instance_id()
			for t: int in h.attack_len() - 1:
				_plays(bot, a, p, h)
				if t == PlayerBot.REACT + Combat.impact_tick(&"sword"):
					guarded -= K.stat(a, "guarded")  # what he had begun before he saw it
			check(h.hp < 10000, "%s the shield, turn %d: he strikes it" % ["round" if round_it else "before", turn])
			check_eq(bot.fight.hurts, 0, "and it does not strike him")
			guarded += K.stat(a, "guarded")
			p.free()
		check(guarded == 0 if round_it else guarded >= 8, "%s the shield: it took %d" % ["round" if round_it else "before", guarded])


## He begins no blow that would go through a shadow that is not back yet, and strikes it all the same.
func _check_gone() -> void:
	_check_gone_by("ordinary")
	_check_gone_by("novice")


func _check_gone_by(hand: String) -> void:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(Vector2(320, 320), HereticSim.SHADOW)
	h.hp = 10000
	var p: Player = Player.new()
	p.setup(d, "paladin", Vector2(380, 320))
	p.inventory.add(&"sword", 1)
	p.skills_on = true
	PlayerBot.dress(p, "basic", {})
	var bot: PlayerBot = PlayerBot.new(null, a, p, hand, "basic", 1)
	bot.casts = false
	var through: int = 0
	var swings: int = 0
	for t: int in 40 * Config.NET_TICK_RATE:
		var idle: bool = p.action_anim < 0
		var gone_for: int = h.num_i("gone") - h.state_ticks if h.gone() else 0
		_plays(bot, a, p, h)
		if idle and p.action_anim >= 0:
			swings += 1
			through += int(Combat.impact_tick(&"sword") < gone_for)
		p.vitals.hp = 100
	check(swings > 10 and h.hp < 10000, "%s: he strikes at the shadow (%d)" % [hand, swings])
	check_eq(through, 0, "%s: and never at where it is not" % hand)
	if hand == "novice":
		check_eq(K.stat(a, "shadows_met"), 0, "who does not mind its circle is not ready for it as it comes up")
	else:
		check(K.stat(a, "shadows_met") > 0, "who does strikes it before it strikes")
	check(K.stat(a, "shadows_up") > 5, "it came up behind him %d times" % K.stat(a, "shadows_up"))
	p.free()


## No bot is broken by what another was given (those that build on fight_bot.gd are in no other test).
func _check_all() -> void:
	for file: String in DirAccess.get_files_at("res://tools"):
		if file.ends_with("_bot.gd"):
			var bot: GDScript = load("res://tools/" + file)
			check(bot != null and bot.can_instantiate(), "%s can be run" % file)


## The mouse of a hand that is late and shakes: so many ticks behind, and so far off on the whole; one that is neither is where he means it.
func _check_hand() -> void:
	var p: Player = Player.new()
	p.setup(C.open_world(Vector2i(40, 40)), "archer", Vector2(320, 320))
	p.inventory.add(&"bow", 1)
	PlayerBot.dress(p, "basic", {})
	var bot: PlayerBot = PlayerBot.new(null, K.kind_arena(p.data), p, "ordinary", "basic", 1)
	check_eq(bot._by_hand(Vector2(400, 320)), Vector2(400, 320), "where he means it")
	bot.lag = 5
	var behind: Array[float] = []
	for t: int in 12:
		behind.append(bot._by_hand(Vector2(400 + t, 320)).x)
	check_eq(behind.slice(5), [400.0, 401.0, 402.0, 403.0, 404.0, 405.0, 406.0] as Array[float], "five ticks behind")
	bot._mice.clear()
	var me: Vector2 = p.sim_position
	bot._foe = bot._a.spawn_heretic(me + Vector2(100, 0), &"knife")
	for t: int in 6:  # it walks; what he means lies nearer than it, and is as much less behind
		bot._foe.pos = me + Vector2(100, 2 * t)
		bot._by_hand(bot._aim())
	var was: Vector2 = Combat.body_centre(me + Vector2(100, 0))
	check(bot._mice[0].is_equal_approx(was), "five ticks ago it stood there")
	check(bot._by_hand(me).is_equal_approx(me), "on himself it is never late")
	bot._mice.resize(5)
	bot._mice.fill(was)
	var half: Vector2 = bot._by_hand(me.lerp(bot._aim(), 0.5))
	check(half.distance_to(me.lerp(was, 0.5)) < 0.01, "halfway to it: halfway to where it was (%s)" % half)
	bot._foe = null
	bot.lag = 0
	bot.shake = 4.0
	bot._mice.clear()
	var sum: float = 0.0
	for t: int in 6000:
		sum += rad_to_deg((bot._by_hand(Vector2(400, 320)) - p.sim_position).angle()) ** 2
	check(absf(sqrt(sum / 6000.0) - 4.0) < 0.5, "it shakes %.1f degrees" % sqrt(sum / 6000.0))
	p.free()


## An enchanted weapon that breaks is the plain one again (Gear.wear): with something else in his hand he takes that one up.
func _check_broken_enchant() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	var p: Player = Player.new()
	p.setup(d, "paladin", Vector2(20.5, 20.5) * Config.TILE)
	PlayerBot.dress(p, "iron", {&"potion_healing": 1})
	var w: ItemStack = p.inventory.selected_stack()
	var plain: StringName = w.id
	w.id = Element.variant(plain, Element.EARTH)
	var a: Arena = K.kind_arena(d)
	var bot: PlayerBot = PlayerBot.new(null, a, p, "novice", "iron", 1)
	var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(20, 0), &"knife")
	foe.hp = 10000
	w.id = plain
	p.inventory.select(PlayerBot.slot_of(p.inventory, &"potion_healing"))
	for t: int in 30:
		foe.pos = p.sim_position + Vector2(20, 0)
		foe.state = HereticSim.State.IDLE
		bot.play()
	check(p.inventory.selected_stack() == w, "the enchant gone with the break, he takes his weapon up again")
	p.free()


## A skill that is ready as he swings: after the swing, or (as he does by himself) in the place of the rest of it, and never before that has landed. What he cut off he owes his
## next swing: till then he does not click, for a click that waits cannot be taken back. And a drink he needs goes before the skill.
func _check_over() -> void:
	var at: Array[int] = []
	for over: bool in [false, true]:
		var d: WorldData = C.open_world(Vector2i(40, 40))
		var p: Player = Player.new()
		p.setup(d, "paladin", Vector2(20.5, 20.5) * Config.TILE)
		p.inventory.add(&"sword", 1)
		PlayerBot.dress(p, "basic", {})
		p.skills_on = true
		var a: Arena = K.kind_arena(d)
		var bot: PlayerBot = PlayerBot.new(null, a, p, "novice", "basic", 1)
		check(bot.casts_over, "he does not wait a swing out by himself")
		bot.casts_over = over
		var foe: HereticSim = a.spawn_heretic(p.sim_position + Vector2(20, 0), &"knife")
		foe.hp = 10000
		for slot: int in Skills.Slot.values():
			p.skills.cooldowns[slot] = 100000
		var swings: int = -1
		for t: int in 200:
			foe.pos = p.sim_position + Vector2(20, 0)
			foe.state = HereticSim.State.IDLE
			bot.play()
			if swings < 0 and p.action_anim >= 0:
				swings = t
				p.skills.cooldowns[Skills.Slot.WEAPON] = 0
			if not p.action_skill.is_empty():
				at.append(t - swings)
				break
		p.skills.cooldowns[Skills.Slot.WEAPON] = 100000
		var owing: int = 0
		for t: int in 200:
			foe.pos = p.sim_position + Vector2(20, 0)
			foe.state = HereticSim.State.IDLE
			bot.play()
			owing += int(p.owed > 0)
			if p.owed > 0 and p._buffer_use > 0:
				owing = -1000
			if p.owed == 0 and p.action_skill.is_empty() and p.action_anim >= 0:
				break
		check(owing > 0 if over else owing == 0, "what he owes, he waits for before he clicks (%d)" % owing)
		if over:
			p.potions_on = true
			p.inventory.add(&"potion_healing", 1)
			for t: int in 60:
				foe.pos = p.sim_position + Vector2(20, 0)
				foe.state = HereticSim.State.IDLE
				p.vitals.hp = 30
				p.skills.cooldowns[Skills.Slot.WEAPON] = 0
				bot.play()
				if not p.action_skill.is_empty() or p.action_anim == Config.DRINK_ANIM:
					break
			check(p.action_skill.is_empty() and p.action_anim == Config.DRINK_ANIM, "badly hurt he drinks over it first")
		p.free()
	check_eq(at.size(), 2, "he cast both times")
	if at.size() == 2:
		check(at[1] >= Combat.impact_tick(&"sword") and at[1] < at[0], "over the rest of the swing %d, else after it %d" % [at[1], at[0]])


func _check_kind(kind: StringName, elite: bool, slow: int, dead: bool = false, rune: int = Talents.NONE) -> void:
	var n: Count = Count.new()
	for turn: int in 8:
		for aside: float in ASIDE:
			_blow(n, kind, elite, slow, dead, Vector2.RIGHT.rotated(turn * TAU / 8.0), aside, rune)
	var what: String = "%s%s%s%s%s%s" % [kind, " elite" if elite else "", " dragged" if rune != Talents.NONE else "", " slowed" if slow > 0 else "", " dead" if dead else "", " turned" if Combat.lifted(1.0) != Vector2.UP else ""]
	check(n.landed >= 8, "%s: %d of 40 land" % [what, n.landed])
	check_eq(n.unseen, 0, "%s: he knows of every blow that lands" % what)
	check_eq(n.off, 0, "%s: and when it does" % what)
	check(n.feared <= 8, "%s: %d he feared did not land" % [what, n.feared])


## One attack of a `kind`, `way` toward him, on him `aside` px to the side of where he stood when it began (`dead`: it is killed there instead).
func _blow(n: Count, kind: StringName, elite: bool, slow: int, dead: bool, way: Vector2, aside: float, rune: int) -> void:
	var d: WorldData = C.open_world(Vector2i(40, 40))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(Vector2(320, 320), kind, elite)
	var p: Player = Player.new()
	p.setup(d, "paladin", h.pos + way * FAR[kind])
	p.inventory.add(&"sword", 1)
	var wrong: String = PlayerBot.dress(p, "basic", {})
	check(wrong.is_empty(), wrong)
	if rune != Talents.NONE:  # which slows what flies at him
		p.talents = Talents.new()
		p.gear_on = true
		var hat: ItemStack = ItemStack.new(&"hat_t2", 1, 0)
		hat.rune = rune
		p.inventory.wear(hat)
		check(Talents.wears(p, rune), "he has it on")
	var bot: PlayerBot = PlayerBot.new(null, a, p, "ordinary", "basic", 1)
	if slow > 0:
		a.slow_heretic(h, slow, 600)
	if dead:
		a.hit_heretic(h, h.hp)
	else:
		a._start_attack(h, p.sim_position - h.pos)
	h.attack_at = p.sim_position
	if kind == HereticSim.HORNED:
		a._raise_slam(h, _heavy)
	elif kind == HereticSim.SHADOW:
		a._goes_behind(h, p, a.behind_of(h, p))
	h.has_target = true
	h.target_id = p.get_instance_id()
	p.teleport(p.sim_position + way.orthogonal() * aside)
	var due: PackedInt32Array = []
	var hit: int = -1
	var ps: Array[Player] = [p]
	for t: int in 105:
		due.append(bot.due_at(t))
		a.step(ps)
		if bot.fight.hurts > 0:
			hit = t
			break
	p.free()
	n.landed += int(hit >= 0)
	n.feared += int(hit < 0 and due[PlayerBot.REACT] < 999)
	var seen: PackedInt32Array = due.slice(PlayerBot.REACT, hit + 1) if hit >= 0 else PackedInt32Array()
	n.unseen += int(seen.has(999))
	for i: int in seen.size():
		if seen[i] < 999 and absi(PlayerBot.REACT + i + seen[i] - hit) > OFF:
			n.off += 1
			break
