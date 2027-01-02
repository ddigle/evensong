extends "res://tests/base_test.gd"
## 2-3 (view only): the small signs and projectiles. The marks over heads (EffectMarks, PrayerMark, AltarMark)
## and the shots, thrown potions, splashes and falling arrows and rocks (ShotArt, drawn by CombatView) are pictures, byte copies of
## assets/concept/05-ui/fable-marks and 03-pixel/fable-shots.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

## Sheet -> [its folder in assets/concept, its size].
const FILES: Dictionary[String, Array] = {
	"marks/trade_fine": ["05-ui/fable-marks", Vector2i(34, 32)],
	"marks/marks": ["05-ui/fable-marks", Vector2i(72, 9)], "marks/prayer": ["05-ui/fable-marks", Vector2i(44, 11)],
	"marks/prompt": ["05-ui/fable-marks", Vector2i(216, 27)], "marks/spark": ["05-ui/fable-marks", Vector2i(18, 9)],
	"marks/altar_mark": ["05-ui/fable-marks", Vector2i(13, 12)], "marks/altar_mark_fine": ["05-ui/fable-marks", Vector2i(92, 45)],
	"shots/coal": ["03-pixel/fable-shots", Vector2i(24 * 8, 44 * 2)],
	"shots/arrow": ["03-pixel/fable-shots", Vector2i(17 * 32, 17)], "shots/pierce": ["03-pixel/fable-shots", Vector2i(47 * 32, 47 * 3)],
	"shots/bolt": ["03-pixel/fable-shots", Vector2i(39 * 32, 39 * 4)], "shots/flask": ["03-pixel/fable-shots", Vector2i(16 * 8, 16 * 3)],
	"shots/splash": ["03-pixel/fable-shots", Vector2i(55 * 6, 55 * 3)], "shots/fall_arrow": ["03-pixel/fable-shots", Vector2i(5, 15)],
	"shots/fine": ["03-pixel/fable-shots", Vector2i(96 * 32, 96 * 7)], "shots/flare": ["03-pixel/fable-shots", Vector2i(144 * 8, 144 * 2)], "shots/blaze": ["03-pixel/fable-shots", Vector2i(160 * 8, 160 * 3)],
	"shots/gather": ["03-pixel/fable-shots", Vector2i(160 * 8, 160)], "shots/fall_rock": ["03-pixel/fable-shots", Vector2i(27, 9)],
	"shots/fire": ["03-pixel/fable-shots", Vector2i(64 * 16, 64 * 6)], "shots/star": ["03-pixel/fable-shots", Vector2i(41 * 5, 41)],
	"shots/call": ["03-pixel/fable-shots", Vector2i(192 * 8, 192)], "shots/bits": ["03-pixel/fable-shots", Vector2i(15 * 8, 15 * 17)],
	"shots/lamp": ["03-pixel/fable-shots", Vector2i(12, 22)], "shots/smash": ["03-pixel/fable-shots", Vector2i(224 * 8, 224 * 3)], "shots/sack": ["03-pixel/fable-shots", Vector2i(288 * 8, 288)], "shots/splat": ["03-pixel/fable-shots", Vector2i(192 * 8, 192)],
	"shots/dug": ["03-pixel/fable-shots", Vector2i(192 * 8, 192)], "shots/clear_small": ["03-pixel/fable-shots", Vector2i(176 * 8, 176)], "shots/clear": ["03-pixel/fable-shots", Vector2i(224 * 8, 224)],
	"shots/clear_big": ["03-pixel/fable-shots", Vector2i(320 * 8, 320)], "shots/doused": ["03-pixel/fable-shots", Vector2i(224 * 8, 224)],
	"shots/heave": ["03-pixel/fable-shots", Vector2i(64 * 8, 64 * 4)], "shots/glint": ["03-pixel/fable-shots", Vector2i(48 * 8, 48 * 4)], "shots/kick": ["03-pixel/fable-shots", Vector2i(96 * 8, 96)],
	"shots/shatter": ["03-pixel/fable-shots", Vector2i(96 * 8, 96)], "shots/cross": ["03-pixel/fable-shots", Vector2i(128 * 8, 128)], "shots/holy": ["03-pixel/fable-shots", Vector2i(240 * 8, 240)],
	"shots/roof": ["03-pixel/fable-shots", Vector2i(320 * 8, 320)], "shots/rubble": ["03-pixel/fable-shots", Vector2i(96 * 8, 96)], "shots/roof_big": ["03-pixel/fable-shots", Vector2i(384 * 8, 384)],
}


func run() -> Array[String]:
	_check_files()
	_check_marks()
	_check_bars()
	_check_friend_bars()
	_check_prayer()
	_check_shots()
	_check_bottle()
	_check_client_shot()
	return failures


func _check_files() -> void:
	for sheet: String in FILES:
		var path: String = RigData.ART_DIR + sheet + "_f01.png"
		if not check(ResourceLoader.exists(path), "%s exists" % path):
			continue
		var folder: String = FILES[sheet][0]
		var src: String = ProjectSettings.globalize_path("res://").path_join("../assets/concept").path_join(folder).path_join(path.get_file())
		check(FileAccess.file_exists(src) and FileAccess.get_md5(path) == FileAccess.get_md5(src), "%s is a byte copy of %s" % [sheet, folder])
		var tex: Texture2D = load(path)
		check_eq(Vector2i(tex.get_size()), FILES[sheet][1], "%s: its cells" % sheet)
	for name: StringName in ShotArt.SHOTS:
		var size: Vector2i = ShotArt.SHOTS[name]
		check_eq(Vector2i(ShotArt.sheet(name).get_size()), Vector2i(size.x * ShotArt.DIRS, size.x * size.y), "ShotArt.SHOTS: %s" % name)


## The marks: a picture per kind, the row's bottom edge at MARK_Y + SIZE in its node, the node over a head only by itself.
func _check_marks() -> void:
	var seen: Dictionary[Rect2, bool] = {}
	for kind: int in EffectMarks.Kind.values():
		var t: AtlasTexture = EffectMarks.texture(kind) as AtlasTexture
		if check(t != null and Vector2i(t.get_size()) == Vector2i(EffectMarks.FABLE_SIZE, EffectMarks.FABLE_SIZE), "mark %d: its 9x9 picture" % kind):
			seen[t.region] = true
	check_eq(seen.size(), EffectMarks.Kind.size(), "every kind has its own cell")
	for n: int in [1, 2, 4]:
		check_eq(EffectMarks.icon_offset(0, n).y + EffectMarks.FABLE_SIZE, EffectMarks.MARK_Y + EffectMarks.SIZE, "%d marks: the row's bottom edge" % n)
		check_eq(EffectMarks.icon_offset(n - 1, n).x - EffectMarks.icon_offset(0, n).x, (n - 1) * (EffectMarks.FABLE_SIZE + EffectMarks.GAP), "%d in a row" % n)
	var marks: EffectMarks = EffectMarks.new()
	check_eq(int(marks.position.y) + EffectMarks.icon_offset(0, 1).y + EffectMarks.FABLE_SIZE, EffectMarks.FABLE_BOTTOM, "a player's marks just over its head")
	var altar: AltarMark = AltarMark.new()
	var low: float = altar.position.y
	check_eq(int(low) + altar.texture.get_height(), EffectMarks.FABLE_BOTTOM, "the carried altar just over the head")
	altar.raise(true)
	check_eq(low - altar.position.y, float(EffectMarks.FABLE_SIZE + EffectMarks.GAP), "over the marks while the player shows some")
	for tall: bool in [true, false] as Array[bool]:
		altar.raise(false, tall, 5 if tall else 0)
		var on: Rect2 = Rect2(altar.position, altar.get_rect().size * altar.scale)
		check(altar.fire.visible == tall and (altar.material == null) == tall and altar.fire.material == FixtureView.unshaded_material(), "its flames shine, its stone is in his light")
		check_eq(on.end.y, EffectMarks.FABLE_BOTTOM - (5.0 if tall else 0.0), "the same over a tall figure's (%s)" % tall)
		check(absf(on.get_center().x) <= 0.5 and absf(on.size.x - 12.25) < 1.0 and absf(on.size.y - 11.6) < 0.5, "as large, in his own dots: %s" % on)
	for n: Node in [marks, altar]:
		n.free()


## A heretic's HP bar never covers its figure: Heretic.FABLE_TOPS is the highest px of the kind's living frames (its raised weapon warns of the
## blow) in the bar's columns, plain and elite, and the bar with its outline is over it. The HUD's effect bars are as wide as their icons.
func _check_bars() -> void:
	var reach: int = Heretic.BAR_SIZE.x / 2 + 1
	var kinds: Dictionary = HereticArt.manifest().get("kinds", {})
	check_eq(Heretic.FABLE_TOPS.size(), kinds.size(), "a top for every kind with sheets")
	for kind: StringName in Heretic.FABLE_TOPS:
		var top: int = 0
		var stands: int = 0
		var anims: Dictionary = kinds[String(kind)]["anims"]
		for anim: String in anims:
			if anim == "death":
				continue
			var row: Dictionary = HereticArt.anim_row(kind, anim)
			for elite: bool in [false, true]:
				var high: int = _top_of(HereticArt.texture(HereticArt.file_of(row, elite)).get_image(), HereticArt.num(row, "cell", 32), reach)
				top = maxi(top, high)
				if anim in ["idle", "walk", "hurt"]:
					stands = maxi(stands, high)
		check_eq(Heretic.FABLE_TOPS[kind], top, "%s: how high its living frames reach under its bar" % kind)
		check_eq(Heretic.STAND_TOPS[kind], stands, "%s: and while it does not attack" % kind)
		for elite: bool in [false, true]:
			var h: Heretic = Heretic.new()
			h.kind = kind
			h.elite = elite
			var sim: HereticSim = HereticSim.new()
			sim.make(kind, elite)
			h.show_sim(sim)
			check_eq(h.bar_y() + Heretic.BAR_SIZE.y + 1, -stands, "%s%s: its bar right over its head" % [kind, " elite" if elite else ""])
			sim.state = HereticSim.State.ATTACK
			for i: int in 6:
				h.show_sim(sim)
			check(h.bar_y() + Heretic.BAR_SIZE.y + 1 <= -top and h.bar.position.y == h.bar_y(), "%s%s: over its raised arm within 6 ticks" % [kind, " elite" if elite else ""])
			h.free()
	check_eq(Hud.effect_fill(Config.BUFF_TICKS[ItemDB.Grade.FINE], Config.BUFF_TICKS), EffectMarks.FABLE_SIZE, "the HUD's time-left bar as wide as the icon")
	# 2-3 text: one effect a row (its words stand to the right): the icon, a clear px and its bar end over the next row's icon.
	check(Hud.effect_icon_at(1).y - Hud.effect_icon_at(0).y > EffectMarks.FABLE_SIZE + 2, "and apart from the next one's row")
	var words: String = NamesKo.effect(EffectMarks.Kind.WARD)
	var its: Rect2i = Rect2i(Hud.effect_icon_at(0), Vector2i(EffectMarks.FABLE_SIZE + Hud.EFFECT_ICON_GAP + UiText.width(words), EffectMarks.FABLE_SIZE + 2))
	check(Hud.effect_plate(0, words).encloses(its), "its dark plate lies behind its icon, its bar and its words: %s, %s" % [Hud.effect_plate(0, words), its])
	check_eq(Hud.effect_plate(0, words).end.y, Hud.effect_plate(1, words).position.y, "and meets the next row's: none lies over another, which would be darker there")


## Playtest together-1: a hurt friend shows its HP over its head (the cleric sees whom to heal); this machine's own player (its HUD has it), a
## friend at full HP and a downed one (its bleed-out bar) show none. Under the effect marks' row.
func _check_friend_bars() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 30))
	var a: Arena = K.kind_arena(d)
	var view: CombatView = _view_of(a)
	var me: Player = _friend(d, Vector2(100, 100), 30)
	me.controls = true
	var hurt: Player = _friend(d, Vector2(140, 100), 30)
	var full: Player = _friend(d, Vector2(180, 100), Config.PLAYER_HP_MAX)
	var down: Player = _friend(d, Vector2(220, 100), 0)
	down.vitals.life = Vitals.Life.DOWN
	var players: Array[Player] = [me, hurt, full, down]
	view.sync(players)
	check(me.get_node_or_null(^"FriendBar") == null, "no bar over this machine's own player")
	check(full.get_node_or_null(^"FriendBar") == null, "none over a friend at full HP")
	check(down.get_node_or_null(^"FriendBar") == null, "none over a downed friend (its bleed-out bar)")
	var bar: Node2D = hurt.get_node_or_null(^"FriendBar")
	if check(bar != null, "a bar over a hurt friend"):
		check_eq(CombatView.friend_fill(30), ceili(0.3 * CombatView.FRIEND_BAR_SIZE.x), "filled as far as its HP")
		check(bar.material != null, "unshaded, read at night")
		check(CombatView.friend_bar_y() - 1 >= EffectMarks.FABLE_BOTTOM, "under the effect marks' row")
		check_eq([CombatView.friend_beat(30, 0), CombatView.friend_beat(30, LowHp.BEAT_MS - 1), CombatView.friend_beat(1, LowHp.BEAT_MS), CombatView.friend_beat(31, 0)],
			[CombatView.FRIEND_BEATS, 1, CombatView.FRIEND_BEATS, 0], "its edge beats from LowHp.AT down, never quite out; not above")
		var beats: int = bar.get_meta(&"beat", 0)
		check(beats > 0, "so does this one's")
		hurt.vitals.hp = 60
		view.sync(players)
		beats = bar.get_meta(&"beat", 0)
		check_eq(beats, 0, "no more with 60")
	hurt.vitals.hp = Config.PLAYER_HP_MAX
	view.sync(players)
	check(hurt.get_node_or_null(^"FriendBar") == null, "gone once healed to full")
	check_eq(CombatView.friend_fill(1), 1, "1 px while alive")
	# A friend who leaves while hurt takes its bar along (freed with it); the next sync and clear() pass over it.
	var gone: Player = Player.new()  # not add_node: freed here
	gone.local_input = false
	tree.root.add_child(gone)
	gone.setup(d, "archer", Vector2(260, 100))
	gone.vitals.hp = 50
	var with_gone: Array[Player] = [me, hurt, full, down, gone]
	view.sync(with_gone)
	check(gone.get_node_or_null(^"FriendBar") != null, "a bar once hurt")
	gone.free()
	view.sync(players)
	check(view.friend_bars.is_empty(), "its bar forgotten when it leaves")
	view.clear()


func _friend(d: WorldData, at: Vector2, hp: int) -> Player:
	var p: Player = Player.new()
	p.local_input = false
	add_node(p)
	p.setup(d, "paladin", at)
	p.vitals.hp = hp
	return p


## The highest opaque px over the feet in any `cell` px cell of sheet `img`, within `reach` px of the cell's middle.
static func _top_of(img: Image, cell: int, reach: int) -> int:
	var top: int = 0
	var feet: int = -HereticArt.cell_offset(cell).y
	for cy: int in img.get_height() / cell:
		for cx: int in img.get_width() / cell:
			for y: int in maxi(feet - top, 0):
				var hit: bool = false
				for x: int in range(cell / 2 - reach, cell / 2 + reach):
					if img.get_pixel(cx * cell + x, cy * cell + y).a > 0.5:
						hit = true
						break
				if hit:
					top = feet - y
					break
	return top


func _check_prayer() -> void:
	var keys: Dictionary[Rect2, bool] = {}
	for d: int in 4:
		keys[(PrayerMark.arrow_texture(d) as AtlasTexture).region] = true
		check((PrayerMark.prompt_texture(d, true) as AtlasTexture).region != (PrayerMark.prompt_texture(d, false) as AtlasTexture).region, "prompt %d: a sent key looks sent" % d)
	check_eq(keys.size(), 4, "a key per direction")
	check_eq(Vector2i(PrayerMark.prompt_texture(0, false).get_size()), Vector2i(27, 27), "the HUD's prompt: 27 px")
	check(PrayerMark.spark_texture(true) != PrayerMark.spark_texture(false), "joined and left differ")
	for up: bool in [false, true]:
		check(PrayerMark.arrow_at(up).y + PrayerMark.KEY == PrayerMark.bottom(up) and PrayerMark.bar_at(up).y < PrayerMark.spark_at(up).y,
			"the key and the spark over the head%s, the bar over the spark" % (" and its marks" if up else ""))


func _shot(a: Arena, kind: int, dir: Vector2, pierce: bool) -> Arena.Shot:
	var s: Arena.Shot = Arena.Shot.new()
	s.id = a.next_id
	a.next_id += 1
	s.kind = kind
	s.dir = dir
	s.pierce = pierce
	s.origin = Vector2(200, 200)
	s.pos = s.origin
	a.shots.append(s)
	return s


func _view_of(a: Arena) -> CombatView:
	var holder: Node2D = Node2D.new()
	add_node(holder)
	var ents: Node2D = Node2D.new()
	holder.add_child(ents)
	var view: CombatView = CombatView.new()
	add_node(view)
	view.setup(a, ents)
	return view


## A shot's picture by its way (never turned), its frames by how far it came; a potion tumbles; a splash and a strike's shapes.
func _check_shots() -> void:
	check(ShotArt.column_of(Vector2.RIGHT) == 0 and ShotArt.column_of(Vector2.DOWN) == 8 and ShotArt.column_of(Vector2.LEFT) == 16
		and ShotArt.column_of(Vector2.UP) == 24 and ShotArt.column_of(Vector2.from_angle(-0.01)) == 0, "a column per direction, clockwise from east")
	# A new map's low camera shows the ground flat: a shot lies as its way is seen, not as it is on the map.
	var cam: MapCam = MapCam.now
	for look: MapCam in [MapCam.OLD, MapCam.LAND, MapCam.CAVE] as Array[MapCam]:
		MapCam.now = look
		var off: float = 0.0
		for i: int in 64:
			var way: Vector2 = Vector2.from_angle(TAU * i / 64.0)
			var seen: float = Vector2(way.x * look.depth, way.y * look.sine).angle()
			off = maxf(off, absf(angle_difference(TAU * ShotArt.column_of(way) / ShotArt.DIRS, seen)))
		check(off <= TAU / ShotArt.DIRS / 2.0 + 0.001, "tilt %.1f: a shot lies along the way it is seen to go (%.1f degrees off)" % [look.tilt, rad_to_deg(off)])
	MapCam.now = cam
	var none: Array[Player] = []
	var a: Arena = K.kind_arena(C.open_world(Vector2i(40, 30)))
	var arrow: Arena.Shot = _shot(a, Combat.Kind.ARROW, Vector2.DOWN, false)
	var pierce: Arena.Shot = _shot(a, Combat.Kind.ARROW, Vector2.DOWN, true)
	var bolt: Arena.Shot = _shot(a, Combat.Kind.BOLT, Vector2.DOWN, false)
	var f: Arena.Flask = Arena.Flask.new()
	f.id = a.next_id
	a.next_id += 1
	f.item = &"potion_poison"
	f.origin = Vector2(200, 200)
	f.target = Vector2(104, 200)
	f.pos = f.origin + Vector2(-ShotArt.FLASK_STEP_PX - 1.0, 0)
	a.flasks.append(f)
	var strike: Arena.Strike = a.add_strike(Arena.StrikeKind.ROCKS, Vector2(300, 200), 28.0, 45, 10, 0, 0)
	strike.age = strike.delay - 1
	var view: CombatView = _view_of(a)
	view.sync(none)
	var sprites: Array[Sprite2D] = []
	for s: Arena.Shot in [arrow, pierce, bolt]:
		sprites.append(view.shots[s.id].get_node(^"Sprite") as Sprite2D)
	var bottle: Sprite2D = view.flasks[f.id].get_node(^"Sprite") as Sprite2D
	var rocks: Sprite2D = view.strike_falls[strike.id].get_node(^"Sprite") as Sprite2D
	check_eq(bottle.position, Vector2(CombatView.flask_offset(f.progress())), "the bottle's place")
	for i: int in 3:
		var name: StringName = [&"arrow", &"pierce", &"bolt"][i]
		check(sprites[i].texture == ShotArt.cell(name, ShotArt.SHOTS[name].x, 8, 0) and sprites[i].rotation == 0.0 and sprites[i].material != null,
			"%s flying down: its cell, not turned, seen in the dark" % name)
	check(bottle.texture == ShotArt.cell("flask", ShotArt.FLASK_CELL, ShotArt.FLASK_FRAMES - 1, Potions.Effect.POISON), "a potion thrown left turns left, in its colour")
	check(rocks.texture == ShotArt.fall(strike.kind, strike.radius) and rocks.position.y <= -float(CombatView.burst_half(strike.radius) + ShotArt.FALL_ROOM), "the rocks fall on the ring")
	pierce.pos += Vector2(0, ShotArt.SHOT_STEP_PX + 1.0)
	view.sync(none)
	check(sprites[1].texture == ShotArt.cell("pierce", ShotArt.SHOTS[&"pierce"].x, 8, 1), "the trail steps with the way flown")
	for effect: int in Potions.Effect.values():
		check(ShotArt.splash(effect, 0) == ShotArt.cell("splash", ShotArt.SPLASH_CELL, 0, effect)
			and ShotArt.splash(effect, Config.SPLASH_SHOW_TICKS - 1) == ShotArt.cell("splash", ShotArt.SPLASH_CELL, ShotArt.SPLASH_FRAMES - 1, effect), "splash %d: its row, first to last frame" % effect)
	check_eq(ShotArt.SPLASH_CELL, CombatView.SPLASH_HALF * 2 + 1, "a splash's cell is centred on where it lands")
	var falls: Image = ShotArt.fall_image(Arena.StrikeKind.ARROWS, 32.0)
	var half: int = CombatView.burst_half(32.0)
	var landed: int = 0
	for spot: Vector2i in CombatView.fall_spots(32.0):
		if falls.get_pixelv(Vector2i(half, half + ShotArt.FALL_ROOM) + spot).a > 0.0:
			landed += 1
	check_eq(landed, CombatView.STRIKE_SHAPES, "an arrow's tip on each of the spots")


## The thrown bottle keeps its shape as it turns: the same belly (the px away from the neck, whole) in all eight cells, only moved.
func _check_bottle() -> void:
	var img: Image = ShotArt.sheet("flask").get_image()
	var c: int = ShotArt.FLASK_CELL
	for row: int in 3:
		var off: int = 0
		var least: int = c * c
		var most: int = 0
		for f: int in ShotArt.FLASK_FRAMES:
			var way: Vector2 = Vector2.UP.rotated(TAU * f / ShotArt.FLASK_FRAMES)
			var belly: Vector2i = Vector2i(c / 2, c / 2) - Vector2i(way.round())
			var n: int = 0
			for y: int in c:
				for x: int in c:
					var at: Vector2 = Vector2(x - belly.x + 0.5, y - belly.y + 0.5)
					var there: bool = img.get_pixel(f * c + x, row * c + y).a > 0.5
					n += 1 if there else 0
					if at.dot(way) <= 0.0 and there != (at.length() < 4.8):
						off += 1
			least = mini(least, n)
			most = maxi(most, n)
		check_eq(off, 0, "potion %d: one belly, whichever way it points" % row)
		check(most - least <= 2, "potion %d: as large in every cell (%d..%d px)" % [row, least, most])


## A session client builds its shots anew each frame: they must carry where they were let go, or their frames run by the way to (0, 0).
func _check_client_shot() -> void:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.SKILL_SHOT
	e.id = 70
	e.item = Skills.PIERCING_ARROW
	e.owner = 2
	e.tick = 900
	e.pos = Vector2(410.5, 320.25)
	e.aim = 160
	var got: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_SURFACE, [e] as Array[NetProtocol.ShotEvent]))
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_SURFACE, C.open_world(Vector2i(40, 30)))
	nc.local_slot = 2
	nc.on_shots(got)
	for t: float in [900.0, 906.0]:
		nc.sample(t, 0.0)
		if check_eq(nc.arena.shots.size(), 1, "a client's piercing arrow in the air"):
			check(nc.arena.shots[0].origin.is_equal_approx(e.pos), "it knows where it was let go (%s)" % nc.arena.shots[0].origin)
