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
	_check_prayer()
	_check_shots()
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
