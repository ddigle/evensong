extends "res://tests/base_test.gd"
## 2-3 (view only): the new set's small signs and projectiles. With ArtStyle.fable the marks over heads (EffectMarks, PrayerMark, AltarMark)
## and the shots, thrown potions, splashes and falling arrows and rocks (ShotArt, drawn by CombatView) are pictures, byte copies of
## assets/concept/05-ui/fable-marks and 03-pixel/fable-shots; with it off every old map is back where it was.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")

## Sheet -> [its folder in assets/concept, its size].
const FILES: Dictionary[String, Array] = {
	"marks/marks": ["05-ui/fable-marks", Vector2i(72, 9)], "marks/prayer": ["05-ui/fable-marks", Vector2i(44, 11)],
	"marks/prompt": ["05-ui/fable-marks", Vector2i(216, 27)], "marks/spark": ["05-ui/fable-marks", Vector2i(18, 9)],
	"marks/altar_mark": ["05-ui/fable-marks", Vector2i(13, 12)],
	"shots/arrow": ["03-pixel/fable-shots", Vector2i(17 * 32, 17)], "shots/pierce": ["03-pixel/fable-shots", Vector2i(47 * 32, 47 * 3)],
	"shots/bolt": ["03-pixel/fable-shots", Vector2i(39 * 32, 39 * 4)], "shots/flask": ["03-pixel/fable-shots", Vector2i(16 * 8, 16 * 3)],
	"shots/splash": ["03-pixel/fable-shots", Vector2i(55 * 6, 55 * 3)], "shots/fall_arrow": ["03-pixel/fable-shots", Vector2i(5, 15)],
	"shots/fall_rock": ["03-pixel/fable-shots", Vector2i(27, 9)],
}


func run() -> Array[String]:
	var was: bool = ArtStyle.fable
	_check_files()
	_check_marks()
	_check_bars()
	_check_friend_bars()
	_check_prayer()
	_check_shots()
	_check_bottle()
	_check_client_shot()
	ArtStyle.fable = was
	return failures


func _check_files() -> void:
	for sheet: String in FILES:
		var path: String = ArtStyle.DIR + sheet + "_f01.png"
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


## The marks: a picture per kind, the row's bottom edge where the old row's was in its node, the node over a head only by itself.
func _check_marks() -> void:
	ArtStyle.fable = false
	var old: Texture2D = EffectMarks.texture(EffectMarks.Kind.STUN)
	var old_at: Vector2i = EffectMarks.icon_offset(0, 2)
	var plain: EffectMarks = EffectMarks.new()
	var altar_old: AltarMark = AltarMark.new()
	check(plain.position == Vector2.ZERO and Vector2i(old.get_size()) == Vector2i(7, 7), "old set: 7x7 marks at MARK_Y")
	check(altar_old.texture == AltarMark.picture() and altar_old.position.y == AltarMark.MARK_Y, "old set: the altar mark at its place")
	altar_old.raise(true)
	check_eq(altar_old.position.y, float(AltarMark.MARK_Y), "old set: the altar mark never moves")
	ArtStyle.fable = true
	var seen: Dictionary[Rect2, bool] = {}
	for kind: int in EffectMarks.Kind.values():
		var t: AtlasTexture = EffectMarks.texture(kind) as AtlasTexture
		if check(t != null and Vector2i(t.get_size()) == Vector2i(EffectMarks.FABLE_SIZE, EffectMarks.FABLE_SIZE), "mark %d: its 9x9 picture" % kind):
			seen[t.region] = true
	check_eq(seen.size(), EffectMarks.Kind.size(), "every kind has its own cell")
	for n: int in [1, 2, 4]:
		check_eq(EffectMarks.icon_offset(0, n).y + EffectMarks.size(), EffectMarks.MARK_Y + EffectMarks.SIZE, "%d marks: the old bottom edge" % n)
		check_eq(EffectMarks.icon_offset(n - 1, n).x - EffectMarks.icon_offset(0, n).x, (n - 1) * (EffectMarks.FABLE_SIZE + EffectMarks.GAP), "%d in a row" % n)
	var marks: EffectMarks = EffectMarks.new()
	check_eq(int(marks.position.y) + EffectMarks.icon_offset(0, 1).y + EffectMarks.size(), EffectMarks.FABLE_BOTTOM, "a player's marks just over its head")
	var altar: AltarMark = AltarMark.new()
	var low: float = altar.position.y
	check_eq(int(low) + altar.texture.get_height(), EffectMarks.FABLE_BOTTOM, "the carried altar just over the head")
	altar.raise(true)
	check_eq(low - altar.position.y, float(EffectMarks.FABLE_SIZE + EffectMarks.GAP), "over the marks while the player shows some")
	ArtStyle.fable = false
	check(EffectMarks.texture(EffectMarks.Kind.STUN) == old and EffectMarks.icon_offset(0, 2) == old_at, "old set: its marks are back")
	for n: Node in [plain, altar_old, marks, altar]:
		n.free()


## A heretic's HP bar never covers its figure: Heretic.FABLE_TOPS is the highest px of the kind's living frames (its raised weapon warns of the
## blow) in the bar's columns, plain and elite, and the bar with its outline is over it. The HUD's effect bars are as wide as their icons.
func _check_bars() -> void:
	ArtStyle.fable = true
	var reach: int = Heretic.BAR_SIZE.x / 2 + 1
	var kinds: Dictionary = HereticArt.manifest().get("kinds", {})
	check_eq(Heretic.FABLE_TOPS.size(), kinds.size(), "a top for every kind with sheets")
	for kind: StringName in Heretic.FABLE_TOPS:
		var top: int = 0
		var anims: Dictionary = kinds[String(kind)]["anims"]
		for anim: String in anims:
			if anim == "death":
				continue
			var row: Dictionary = HereticArt.anim_row(kind, anim)
			for elite: bool in [false, true]:
				top = maxi(top, _top_of(HereticArt.texture(HereticArt.file_of(row, elite)).get_image(), HereticArt.num(row, "cell", 32), reach))
		check_eq(Heretic.FABLE_TOPS[kind], top, "%s: how high its living frames reach under its bar" % kind)
		for elite: bool in [false, true]:
			var h: Heretic = Heretic.new()
			h.kind = kind
			h.elite = elite
			check(h.bar_y() + Heretic.BAR_SIZE.y + 1 <= -top * (Heretic.ELITE_SCALE if elite else 1.0), "%s%s: its bar over all of it" % [kind, " elite" if elite else ""])
			h.free()
	check_eq(Hud.effect_fill(Config.BUFF_TICKS[ItemDB.Grade.FINE], Config.BUFF_TICKS), EffectMarks.FABLE_SIZE, "the HUD's time-left bar as wide as the new icon")
	# 2-3 text: one effect a row (its words stand to the right): the icon, a clear px and its bar end over the next row's icon.
	check(Hud.effect_icon_at(1).y - Hud.effect_icon_at(0).y > EffectMarks.FABLE_SIZE + 2, "and apart from the next one's row")
	ArtStyle.fable = false
	var old: Heretic = Heretic.new()
	check_eq(old.bar_y(), Heretic.BAR_Y, "old set: the bar's old place")
	old.free()
	check_eq(Hud.effect_fill(Config.BUFF_TICKS[ItemDB.Grade.FINE], Config.BUFF_TICKS), EffectMarks.SIZE, "old set: the HUD's bar too")


## Playtest together-1: a hurt friend shows its HP over its head (the cleric sees whom to heal); this machine's own player (its HUD has it), a
## friend at full HP and a downed one (its bleed-out bar) show none. In both sets, under the effect marks' row.
func _check_friend_bars() -> void:
	for fable: bool in [true, false]:
		ArtStyle.fable = fable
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
		var set_name: String = "new set" if fable else "old set"
		check(me.get_node_or_null(^"FriendBar") == null, "%s: no bar over this machine's own player" % set_name)
		check(full.get_node_or_null(^"FriendBar") == null, "%s: none over a friend at full HP" % set_name)
		check(down.get_node_or_null(^"FriendBar") == null, "%s: none over a downed friend (its bleed-out bar)" % set_name)
		var bar: Node2D = hurt.get_node_or_null(^"FriendBar")
		if check(bar != null, "%s: a bar over a hurt friend" % set_name):
			check_eq(CombatView.friend_fill(30), ceili(0.3 * CombatView.FRIEND_BAR_SIZE.x), "%s: filled as far as its HP" % set_name)
			check(bar.material != null, "%s: unshaded, read at night" % set_name)
			var marks_bottom: int = EffectMarks.FABLE_BOTTOM if fable else EffectMarks.MARK_Y + EffectMarks.SIZE
			check(CombatView.friend_bar_y() - 1 >= marks_bottom, "%s: under the effect marks' row" % set_name)
		hurt.vitals.hp = Config.PLAYER_HP_MAX
		view.sync(players)
		check(hurt.get_node_or_null(^"FriendBar") == null, "%s: gone once healed to full" % set_name)
		check_eq(CombatView.friend_fill(1), 1, "%s: 1 px while alive" % set_name)
		# A friend who leaves while hurt takes its bar along (freed with it); the next sync and clear() pass over it.
		var gone: Player = Player.new()  # not add_node: freed here
		gone.local_input = false
		tree.root.add_child(gone)
		gone.setup(d, "archer", Vector2(260, 100))
		gone.vitals.hp = 50
		var with_gone: Array[Player] = [me, hurt, full, down, gone]
		view.sync(with_gone)
		check(gone.get_node_or_null(^"FriendBar") != null, "%s: a bar once hurt" % set_name)
		gone.free()
		view.sync(players)
		check(view.friend_bars.is_empty(), "%s: its bar forgotten when it leaves" % set_name)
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
	ArtStyle.fable = false
	var old: Texture2D = PrayerMark.arrow_texture(Prayer.Dir.UP)
	var old_at: Vector2i = PrayerMark.arrow_at()
	ArtStyle.fable = true
	var keys: Dictionary[Rect2, bool] = {}
	for d: int in 4:
		keys[(PrayerMark.arrow_texture(d) as AtlasTexture).region] = true
		check((PrayerMark.prompt_texture(d, true) as AtlasTexture).region != (PrayerMark.prompt_texture(d, false) as AtlasTexture).region, "prompt %d: a sent key looks sent" % d)
	check_eq(keys.size(), 4, "a key per direction")
	check_eq(int(PrayerMark.prompt_texture(0, false).get_size().x), old.get_width() * Hud.PROMPT_SCALE, "the prompt is as large as the old one")
	check(PrayerMark.spark_texture(true) != PrayerMark.spark_texture(false), "joined and left differ")
	for up: bool in [false, true]:
		check(PrayerMark.arrow_at(up).y + PrayerMark.FABLE_KEY == PrayerMark.fable_bottom(up) and PrayerMark.bar_at(up).y < PrayerMark.spark_at(up).y,
			"the key and the spark over the head%s, the bar over the spark" % (" and its marks" if up else ""))
	ArtStyle.fable = false
	check(PrayerMark.arrow_texture(Prayer.Dir.UP) == old and PrayerMark.arrow_at() == old_at, "old set: its arrow is back")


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


## A shot's picture by its way (never turned in the new set), its frames by how far it came; a potion tumbles; a splash and a strike's shapes.
func _check_shots() -> void:
	check(ShotArt.column_of(Vector2.RIGHT) == 0 and ShotArt.column_of(Vector2.DOWN) == 8 and ShotArt.column_of(Vector2.LEFT) == 16
		and ShotArt.column_of(Vector2.UP) == 24 and ShotArt.column_of(Vector2.from_angle(-0.01)) == 0, "a column per direction, clockwise from east")
	var none: Array[Player] = []
	for fable: bool in [true, false]:
		ArtStyle.fable = fable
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
		check_eq(bottle.position, Vector2(CombatView.flask_offset(f.progress())), "the bottle's place is the same in both sets")
		if not fable:
			check(sprites[0].texture == CombatView.arrow_texture() and sprites[1].texture == CombatView.pierce_texture() and sprites[2].texture == CombatView.bolt_texture(),
				"old set: the code shots")
			check(is_equal_approx(sprites[0].rotation, PI / 2.0) and sprites[0].material == null, "old set: the arrow turned, in the light")
			check(bottle.texture == ItemIcons.texture_for(f.item) and rocks.texture == CombatView.fall_texture(strike.kind, strike.radius), "old set: the icon thrown, the code rocks")
			continue
		for i: int in 3:
			var name: StringName = [&"arrow", &"pierce", &"bolt"][i]
			check(sprites[i].texture == ShotArt.cell(name, ShotArt.SHOTS[name].x, 8, 0) and sprites[i].rotation == 0.0 and sprites[i].material != null,
				"%s flying down: its cell, not turned, seen in the dark" % name)
		check(bottle.texture == ShotArt.cell("flask", ShotArt.FLASK_CELL, ShotArt.FLASK_FRAMES - 1, Potions.Effect.POISON), "a potion thrown left turns left, in its colour")
		check(rocks.texture == ShotArt.fall(strike.kind, strike.radius) and rocks.position.y <= -float(CombatView.burst_half(strike.radius) + ShotArt.FALL_ROOM), "the rocks fall on the ring")
		pierce.pos += Vector2(0, ShotArt.SHOT_STEP_PX + 1.0)
		view.sync(none)
		check(sprites[1].texture == ShotArt.cell("pierce", ShotArt.SHOTS[&"pierce"].x, 8, 1), "the trail steps with the way flown")
	ArtStyle.fable = true
	for effect: int in Potions.Effect.values():
		check(ShotArt.splash(effect, 0) == ShotArt.cell("splash", ShotArt.SPLASH_CELL, 0, effect)
			and ShotArt.splash(effect, Config.SPLASH_SHOW_TICKS - 1) == ShotArt.cell("splash", ShotArt.SPLASH_CELL, ShotArt.SPLASH_FRAMES - 1, effect), "splash %d: its row, first to last frame" % effect)
	check_eq(ShotArt.SPLASH_CELL, CombatView.SPLASH_HALF * 2 + 1, "a splash's cell sits where the old picture did")
	var falls: Image = ShotArt.fall_image(Arena.StrikeKind.ARROWS, 32.0)
	var half: int = CombatView.burst_half(32.0)
	var landed: int = 0
	for spot: Vector2i in CombatView.fall_spots(32.0):
		if falls.get_pixelv(Vector2i(half, half + ShotArt.FALL_ROOM) + spot).a > 0.0:
			landed += 1
	check_eq(landed, CombatView.STRIKE_SHAPES, "an arrow's tip on each of the old spots")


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


## A session client builds its shots anew each frame: they must carry where they were let go, or the new set's frames run by the way to (0, 0).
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
