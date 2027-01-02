extends "res://tests/base_test.gd"
## 2-3 R73 (view only): the skill piece's pictures and words. The HUD's skill row draws 16x16 icons (byte
## copies of assets/concept/05-ui/fable-skills) and CombatView draws the skills as SkillVfx strips (byte copies of
## assets/concept/03-pixel/fable-skill-vfx, R75 fable-corrupted/vfx; a burst with no strip is a code ring). Every skill has a
## Korean name, every refusal a Korean reason, and the HUD shows them as a line over the skill row.

const K := preload("res://tests/test_kinds.gd")
const C := preload("res://tests/test_combat.gd")


func run() -> Array[String]:
	_check_icons()
	_check_vfx_files()
	_check_fine()
	_check_view()
	_check_names()
	_check_hud_line()
	return failures


func _assets(sub: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("../assets/concept").path_join(sub)


func _check_icons() -> void:
	var ids: Array[StringName] = Skills.ALL.duplicate()
	for c: String in Config.CLASSES:
		ids.append_array(Skills.choices(c))
	check_eq(ids.size(), Skills.ALL.size() + Config.CHOICE_ROWS.size(), "every choice skill is some class's")
	for id: StringName in Config.THIEF_SKILLS:
		if id not in ids:
			ids.append(id)
	ids.append(SkillIcons.LOCK_ID)
	var seen: Dictionary[String, StringName] = {}
	for id: StringName in ids:
		var path: String = "res://art/fable/skills/%s_f01.png" % id
		if not check(ResourceLoader.exists(path), "the icon of %s exists" % id):
			continue
		var src: String = _assets("05-ui/fable-skills").path_join(path.get_file())
		check(FileAccess.file_exists(src) and FileAccess.get_md5(path) == FileAccess.get_md5(src),
			"the icon of %s is a byte copy of fable-skills/%s" % [id, path.get_file()])
		check(not seen.has(FileAccess.get_md5(path)), "the icon of %s differs from the others" % id)
		seen[FileAccess.get_md5(path)] = id
		var tex: Texture2D = SkillIcons.lock_texture() if id == SkillIcons.LOCK_ID else SkillIcons.texture_for(id)
		check(tex != null and tex.resource_path == path and Vector2i(tex.get_size()) == Vector2i(16, 16), "%s draws its 16x16 icon" % id)


func _check_vfx_files() -> void:
	for sheet: StringName in SkillVfx.SHEETS:
		var path: String = SkillVfx.path(sheet)
		var tex: Texture2D = SkillVfx.texture(sheet)
		if not check(tex != null, "vfx strip %s loads" % sheet):
			continue
		var row: Array = SkillVfx.SHEETS[sheet]
		var n: int = row[0]
		var w: int = row[1]
		var h: int = row[2]
		check_eq(Vector2i(tex.get_size()), Vector2i(n * w, h), "vfx %s: %d frames of %dx%d in a row" % [sheet, n, w, h])
		var folder: String = "fable-corrupted/vfx" if SkillVfx.CORRUPTED.has(sheet) else "fable-skill-vfx"
		var src: String = _assets("03-pixel").path_join(folder).path_join(path.get_file())
		check(FileAccess.file_exists(src) and FileAccess.get_md5(path) == FileAccess.get_md5(src),
			"vfx %s is a byte copy of %s/%s" % [sheet, folder, path.get_file()])
	for kind: int in Arena.BurstKind.values():
		if kind == Arena.BurstKind.GULP or kind == Arena.BurstKind.GUARDED:
			continue  # no ring and no strip: the splash of a spit, bits off a shield (HereticKindsView)
		var has: bool = SkillVfx.burst_sheet(kind, 10.0) != &""
		check(has == (kind != Arena.BurstKind.CAPTURE), "burst kind %d: a strip (the snare's catch has none: its ring)" % kind)
	check(SkillVfx.burst_sheet(Arena.BurstKind.TAUNT, Skills.num_f(Skills.TAUNT, "radius_px")) == &"taunt"
		and SkillVfx.burst_sheet(Arena.BurstKind.TAUNT, Skills.num_f(Skills.TAUNT, "pull_radius_px")) == &"taunt_wide",
		"the taunt's strip matches its reach (with and without the kinds)")
	var pool: float = HereticSim.kind_num(HereticSim.BLOATED, "pool_radius_px")  # R75
	var big: float = HereticSim.kind_num(HereticSim.BLOATED, "elite_pool_radius_px")
	var blast: float = HereticSim.kind_num(HereticSim.BLOATED, "burst_radius_px")
	check(SkillVfx.burst_sheet(Arena.BurstKind.POOL_CLEAN, pool) == &"pool_clear" and SkillVfx.scale_for(&"pool_clear", pool) == 1.0
		and SkillVfx.burst_sheet(Arena.BurstKind.POOL_CLEAN, big) == &"pool_clear_big" and SkillVfx.scale_for(&"pool_clear_big", big) == 1.0
		and SkillVfx.scale_for(&"burst", blast) == 1.0, "a cleared pool's strip by its size, the burst's as wide as it hurts: all at 1x")
	for kind: int in Arena.StrikeKind.values():
		check(SkillVfx.strike_sheet(kind) != &"", "strike kind %d: a warning strip" % kind)
	for kind: int in Arena.ZoneKind.values():
		check(SkillVfx.zone_sheet(kind) != &"", "zone kind %d: a looping strip" % kind)
	check(SkillVfx.scale_for(&"slam", 40.0) == 1.0 and is_equal_approx(SkillVfx.scale_for(&"slam", 60.0), 1.5), "drawn at 1x unless the radius moved")
	check(SkillVfx.once_frame(&"slam", 0, 18) == 0 and SkillVfx.once_frame(&"slam", 17, 18) == 5 and SkillVfx.once_frame(&"slam", 99, 18) == 5,
		"a one-shot runs its frames over its span, the last held")
	check(SkillVfx.loop_frame(&"mist", SkillVfx.LOOP_FRAME_TICKS * 9) == 1, "a loop wraps")
	_check_cut()
	_check_rings()


## Those drawn anew for a picture of whole dots: by the same cells and frames, no farther than the blow reaches, shown as large; the old strips elsewhere.
func _check_fine() -> void:
	var sp: Sprite2D = add_node(Sprite2D.new()) as Sprite2D
	for sheet: StringName in SkillVfx.FINE:
		MapCam.use(MapCam.OLD)
		var was: Texture2D = SkillVfx.texture(sheet)
		SkillVfx.show(sp, sheet, 0)
		var size: Vector2 = sp.get_rect().size * sp.scale
		check(was.resource_path == SkillVfx.path(sheet) and sp.texture == was, "%s: as it was in the old look" % sheet)
		MapCam.use(MapCam.MA)
		var tex: Texture2D = SkillVfx.texture(sheet)
		check_eq(tex.get_size(), was.get_size() * SkillVfx.FINE_DOTS, "%s: by the same cells, so many dots to a px" % sheet)
		SkillVfx.show(sp, sheet, 0)
		check(sp.texture == tex and sp.hframes == SkillVfx.frames(sheet) and sp.get_rect().size * sp.scale == size, "%s: shown in their place, as large" % sheet)
		check(SkillVfx.look(tex, SkillVfx.is_fine(sheet)) == FixtureView.unshaded_material(), "%s: nothing to cut" % sheet)
		var src: String = _assets("03-pixel/fable-skill-vfx").path_join(tex.resource_path.get_file())
		check(FileAccess.file_exists(src) and FileAccess.get_md5(tex.resource_path) == FileAccess.get_md5(src), "%s: a byte copy of fable-skill-vfx/%s" % [sheet, src.get_file()])
		if SkillVfx.BLADES.has(sheet):
			var far: float = _farthest(tex, SkillVfx.frames(sheet), SkillVfx.BLADES[sheet] if sheet == &"heavy" else 4) / SkillVfx.FINE_DOTS
			check(far <= SkillVfx.drawn_radius(sheet) and far > SkillVfx.drawn_radius(sheet) * 0.7, "%s: the blade goes as far as it strikes (%.1f px)" % [sheet, far])
	check(SkillVfx.cut(&"sweep", 120.0).get_size() == SkillVfx.texture(&"sweep").get_size() and SkillVfx.cut(&"sweep", 120.0) != SkillVfx.texture(&"sweep"), "a narrower one is cut of it")
	_check_cut()
	MapCam.use(MapCam.OLD)
	check(SkillVfx.cut(&"sweep", 120.0).get_size() == SkillVfx.texture(&"sweep").get_size(), "and of the old one in the old look")


## How far (px of its own) the picture `tex` of `n` frames comes from the middle in the first `of` of them.
static func _farthest(tex: Texture2D, n: int, of: int) -> float:
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	var wide: int = img.get_width() / n
	var middle: Vector2 = Vector2(wide - 1, img.get_height() - 1) / 2.0
	var far: float = 0.0
	for y: int in img.get_height():
		for x: int in wide * of:
			if img.get_pixel(x, y).a > 0.5:
				far = maxf(far, (Vector2(x % wide, y) - middle).length())
	return far


## How far from the middle (whole px) the px of strip `sheet` lie, in all its frames, at least `share` of whose circle is full.
static func _full(sheet: StringName, share: float) -> PackedInt32Array:
	var img: Image = SkillVfx.texture(sheet).get_image()
	if img.is_compressed():
		img.decompress()
	var wide: int = img.get_width() / SkillVfx.frames(sheet)
	var middle: Vector2 = Vector2(wide - 1, img.get_height() - 1) / 2.0
	var out: PackedInt32Array = []
	for f: int in SkillVfx.frames(sheet):
		var all: Dictionary[int, Vector2i] = {}
		for y: int in img.get_height():
			for x: int in wide:
				var far: int = int((Vector2(x, y) - middle).length())
				var seen: bool = img.get_pixel(f * wide + x, y).get_luminance() * img.get_pixel(f * wide + x, y).a > 0.2
				all[far] = all.get(far, Vector2i.ZERO) + Vector2i(int(seen), 1)
		for far: int in all:
			if far <= middle.x and all[far].x >= share * all[far].y and not out.has(far):
				out.append(far)
	return out


## The rings of the players' skills lie on the ground, none stands, and each runs out to where its skill reaches.
func _check_rings() -> void:
	var reach: Dictionary[StringName, float] = {&"taunt": Skills.num_f(Skills.TAUNT, "radius_px"), &"taunt_wide": Skills.num_f(Skills.TAUNT, "pull_radius_px"),
		&"slam": Skills.num_f(Skills.GROUND_SLAM, "radius_px"), &"oath": Skills.num_f(Skills.GUARDIAN_OATH, "radius_px"),
		&"holy": Skills.num_f(Skills.HOLY_BURST, "radius_px"), &"rain_land": Skills.num_f(Skills.ARROW_RAIN, "radius_px"),
		&"rocks_land": Skills.num_f(Skills.ROCKFALL, "radius_px"), &"burst": HereticSim.kind_num(HereticSim.BLOATED, "burst_radius_px")}
	for sheet: StringName in reach:
		var ground: StringName = SkillVfx.GROUND[sheet][0]
		var lying: PackedInt32Array = _full(ground, 0.5)
		var far: int = 0
		for r: int in lying:
			far = maxi(far, r)
		check(absf(far - reach[sheet]) <= 2.0, "%s: its ring runs out to %d px, the skill reaches %d" % [ground, far, int(reach[sheet])])
		check_eq(SkillVfx.drawn_radius(ground), SkillVfx.drawn_radius(sheet), "%s: scaled with the rest of it" % ground)
		var gore: bool = sheet == &"burst"  # its thick is wider than the holy burst's flash, a ball of light, and the ring it was bought with was no circle
		var body: int = 27 if gore else 12
		for r: int in _full(sheet, 0.2 if gore else 0.5):
			check(r < body, "%s: no ring stands (%d px from the middle)" % [sheet, r])
	var before: Dictionary[StringName, StringName] = {&"rain_warn": Skills.ARROW_RAIN, &"rocks_warn": Skills.ROCKFALL, &"blessing": Skills.BLESSING,
		&"mist": Skills.HEALING_MIST}
	for sheet: StringName in before:
		var widest: int = 0
		var wide: float = Skills.num_f(before[sheet], "radius_px")
		for r: int in _full(sheet, 0.5):
			widest = maxi(widest, r)
		check(absf(widest - wide) <= 2.0, "%s: %d px, the skill reaches %d" % [sheet, widest, int(wide)])
	var mist: Image = SkillVfx.texture(&"mist").get_image()
	var shown: Array[Color] = []
	for y: int in mist.get_height():
		for x: int in mist.get_width():
			var c: Color = mist.get_pixel(x, y)
			if c.a > 0.0 and not shown.has(c):
				shown.append(c)
	check(shown.size() == 2 and shown.all(func(c: Color) -> bool: return c.g > c.r and c.g > c.b), "the mist's ring is green, nothing red in it: %s" % [shown])
	CliOptions.current().test_cast_look = 0
	check(SkillVfx.texture(&"mist").resource_path == SkillVfx.path(&"mist"), "--test-cast-look=0: as it was drawn")
	CliOptions.current().test_cast_look = -1


## The sickle's third blow borrows the sweep's strip, and shows of it what its swing strikes.
func _check_cut() -> void:
	var skill: float = Skills.num_f(Skills.SWEEP, "arc_deg")
	var swing: float = Combat.attack_for(&"sickle").arc_deg
	check(SkillVfx.cut(&"sweep", skill) == SkillVfx.texture(&"sweep") and SkillVfx.cut(&"crush", 90.0) == SkillVfx.texture(&"crush"), "the skills' own strips whole")
	var tex: Texture2D = SkillVfx.cut(&"sweep", swing)
	check(tex != SkillVfx.texture(&"sweep") and SkillVfx.cut(&"sweep", swing) == tex and tex.get_size() == SkillVfx.texture(&"sweep").get_size(), "a cut one, made once")
	var from: Image = SkillVfx.texture(&"sweep").get_image()
	var img: Image = tex.get_image()
	var wide: int = img.get_width() / SkillVfx.frames(&"sweep")
	var out: int = 0
	var lost: int = 0
	var left: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var off: float = rad_to_deg(absf(Vector2(x % wide - (wide - 1) / 2.0, y - (img.get_height() - 1) / 2.0).angle()))
			var shown: bool = img.get_pixel(x, y).a > 0.0
			out += int(shown and off > swing / 2.0)
			lost += int(not shown and off <= swing / 2.0 and from.get_pixel(x, y).a > 0.0)
			left += int(shown)
	check(out == 0 and lost == 0 and left > 200, "nothing outside the swing, nothing gone inside it (%d %d %d)" % [out, lost, left])


## CombatView: each burst, strike warning and zone is its strip (an arc turned to its aim, the heal and the new
## events lifted onto the figure), the snare's catch is its ring, a stunned heretic shows the looping stars.
func _check_view() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 30))
	var a: Arena = K.kind_arena(d)
	var holder: Node2D = Node2D.new()
	add_node(holder)
	var ents: Node2D = Node2D.new()
	holder.add_child(ents)
	var view: CombatView = CombatView.new()
	add_node(view)
	view.setup(a, ents)
	var none: Array[Player] = []
	var made: Dictionary[int, Arena.Burst] = {}
	for kind: int in Arena.BurstKind.values():
		if kind == Arena.BurstKind.GULP or kind == Arena.BurstKind.GUARDED:
			continue  # no ring and no strip: the splash of a spit, bits off a shield (HereticKindsView)
		var r: float = 16.0
		for s: StringName in SkillVfx.BURSTS.get(kind, []):
			r = SkillVfx.drawn_radius(s)
		var b: Arena.Burst = a.add_burst(kind, Vector2(200, 200), r)
		b.aim = Combat.AIM_STEPS / 4  # straight down
		made[kind] = b
	var swing: Arena.Burst = a.add_burst(Arena.BurstKind.SWEEP, Vector2(200, 200), 22.0)
	swing.arc_deg = 120.0
	var s1: Arena.Strike = a.add_strike(Arena.StrikeKind.ARROWS, Vector2(300, 200), 32.0, 45, 10, 0, 0)
	var z1: Arena.Zone = a.add_zone(Arena.ZoneKind.BLESSING, Vector2(150, 300), 64.0, 240, 30, 4, 0)
	var h: HereticSim = a.spawn_heretic(Vector2(400, 300))
	a.stun_heretic(h, 30)
	view.sync(none)
	for kind: int in made:
		var b: Arena.Burst = made[kind]
		var sp: Sprite2D = view.bursts[b.id].get_node(^"Sprite") as Sprite2D
		var sheet: StringName = SkillVfx.burst_sheet(kind, b.radius)
		if kind == Arena.BurstKind.CAPTURE:
			var code: Node2D = view.burst_grounds[b.id]
			var drawn: Sprite2D = code.get_node(^"Sprite") as Sprite2D
			check(sp.texture == null and drawn.texture is ImageTexture and not drawn.centered and code.get_parent() == view.ground and code.position == b.pos,
				"burst %d (the snare's catch): its code ring, on the ground" % kind)
			continue
		check(sp.texture == SkillVfx.texture(sheet) and sp.hframes == SkillVfx.frames(sheet) and sp.frame == 0 and sp.centered,
			"burst %d: its strip %s from frame 0" % [kind, sheet])
		check_eq(view.bursts[b.id].position + sp.position, b.pos + Vector2(0, -SkillVfx.burst_lift(kind)), "burst %d: centred on its point (lifted %d)" % [kind, SkillVfx.burst_lift(kind)])
		check(view.burst_grounds.has(b.id) == SkillVfx.GROUND.has(sheet), "burst %d: a ground part only if it has one" % kind)
		if SkillVfx.GROUND.has(sheet):
			var part: Sprite2D = view.burst_grounds[b.id].get_node(^"Sprite") as Sprite2D
			var lies: StringName = SkillVfx.GROUND[sheet][0]
			var far: float = SkillVfx.GROUND[sheet][1]
			check(view.burst_grounds[b.id].get_parent() == view.ground and part.texture == SkillVfx.texture(lies) and part.scale == sp.scale
				and view.burst_grounds[b.id].position == b.pos + Vector2(0.0, far), "burst %d: under everybody, where the blow lands, as large" % kind)
		check_eq(view.bursts[b.id].get_meta(CombatView.BLADE), CombatView.is_arc(kind), "burst %d: a blade as it begins only if an arc, and it goes round the striker" % kind)
		check(is_equal_approx(sp.rotation, PI / 2.0) == CombatView.is_arc(kind), "burst %d: turned to its aim only if an arc" % kind)
	var band: Sprite2D = view.bursts[swing.id].get_node(^"Sprite") as Sprite2D
	check(band.texture == SkillVfx.cut(&"sweep", 120.0) and band.hframes == SkillVfx.frames(&"sweep"), "a swing's band: the strip cut to it")
	check(SkillVfx.burst_lift(Arena.BurstKind.DAZE) > 0 and SkillVfx.burst_lift(Arena.BurstKind.SHIELD_BREAK) > 0, "the new events sit on the figure")
	var heavy: Arena.Burst = made[Arena.BurstKind.HEAVY]
	var split: Node2D = view.burst_grounds[heavy.id]
	var split_sprite: Sprite2D = split.get_node(^"Sprite") as Sprite2D
	check(split.get_parent() == view.ground and split_sprite.texture == SkillVfx.texture(&"heavy_ground") and split_sprite.rotation == 0.0,
		"the heavy strike splits the ground under everybody, its cracks not turned")
	heavy.age = Config.SKILL_BURST_TICKS / SkillVfx.frames(&"heavy")  # the blade is past: the star where it struck
	var up: int = Combat.AIM_STEPS * 3 / 4  # straight up
	for way: Array in [[Combat.AIM_STEPS / 4, 1.0], [up, -1.0]]:
		heavy.aim = way[0]
		view.sync(none)
		var side: float = way[1]
		var blade: bool = view.bursts[heavy.id].get_meta(CombatView.BLADE)
		check(signf(view.bursts[heavy.id].position.y - heavy.pos.y) == side and split.position == view.bursts[heavy.id].position
			and not blade,
			"struck %s: it sorts where the blow lands, so %s the striker" % [["up", "behind"], ["down", "before"]][int(side > 0.0)])
	var ring: Sprite2D = view.strike_rings[s1.id].get_node(^"Sprite") as Sprite2D
	check(ring.texture == SkillVfx.texture(&"rain_warn") and ring.frame == 0, "the arrow rain's warning strip")
	var zone: Sprite2D = view.zones[z1.id].get_node(^"Sprite") as Sprite2D
	check(zone.texture == SkillVfx.texture(&"blessing") and view.zones[z1.id].get_parent() == view.ground, "the blessing's strip on the ground")
	var hn: Heretic = view.heretics[h.id]
	check(hn.stun_stars.visible and hn.stun_stars.texture == SkillVfx.texture(&"stun_stars") and hn.marks.shown.has(EffectMarks.Kind.STUN),
		"a stunned heretic: the stars round its head and its mark")
	for kind: int in made:
		made[kind].age = Config.SKILL_BURST_TICKS - 1
	s1.age = s1.delay - 1
	z1.age = SkillVfx.LOOP_FRAME_TICKS
	view.sync(none)
	check_eq(split_sprite.frame, SkillVfx.frames(&"heavy_ground") - 1, "the split ground runs with its burst")
	var slam: Sprite2D = view.bursts[made[Arena.BurstKind.SLAM].id].get_node(^"Sprite") as Sprite2D
	check_eq(slam.frame, SkillVfx.frames(&"slam") - 1, "a burst ends on its last frame")
	check_eq(ring.frame, SkillVfx.frames(&"rain_warn") - 1, "the warning is full just before it lands")
	check_eq(zone.frame, 1, "the zone loops on")
	var was: MapCam = MapCam.now
	for look: MapCam in [MapCam.MA, MapCam.OLD] as Array[MapCam]:
		MapCam.now = look
		view.sync(none)
		check(view.strike_rings[s1.id].visible != look.dotted and view.zones[z1.id].visible != look.dotted, "in the turned look OurRings3D has them, in no other")
		for kind: int in OurRings3D.BLOWS:
			var lies: Node2D = view.burst_grounds[made[kind].id]
			check((lies.get_node(^"Sprite") as Sprite2D).visible != look.dotted, "burst %d: and what it leaves on the ground" % kind)
	MapCam.now = was
	view.clear()


func _check_names() -> void:
	for id: StringName in Skills.ALL:
		check(NamesKo.SKILLS.has(id) and not NamesKo.skill(id).is_empty(), "skill %s has a Korean name" % id)
	var seen: Dictionary[String, bool] = {}
	for path: String in ["res://combat/skills.gd", "res://items/potions.gd"]:
		var consts: Dictionary = (load(path) as Script).get_script_constant_map()
		for key: String in consts:
			if key.begins_with("WHY_") and consts[key] is String:
				seen[consts[key]] = true
	for why: String in seen:
		var ko: String = NamesKo.skill_refusal(why, "paladin")
		check(why == Skills.WHY_NO_ARENA or ko != NamesKo.SKILL_REFUSED_ANY, "refusal '%s' has its own Korean reason (%s)" % [why, ko])
	check_eq(NamesKo.skill_refusal(Skills.WHY_RESOURCE, "miner"), "지구력 부족", "a short resource names the class's meter")
	check_eq(NamesKo.skill_refusal("something new", "miner"), NamesKo.SKILL_REFUSED_ANY, "an unknown reason still says something")


func _check_hud_line() -> void:
	var d: WorldData = C.open_world()
	var p: Player = Player.new()
	p.setup(d, "cleric", Arena.spawn_feet(Vector2i(10, 10)))
	add_node(p)
	var hud: Hud = Hud.new()
	add_node(hud)
	hud.bind(p.inventory)
	hud.bind_player(p)
	p.skill_started.emit(Skills.Slot.IDENTITY, &"heal")
	check(hud._skill_text == "치유" and not hud._skill_text_refused and hud._skill_text_until > Time.get_ticks_msec(), "a skill's name over the row")
	p.skill_refused.emit(Skills.Slot.SIGNATURE, &"blessing", Skills.WHY_RESOURCE)
	check(hud._skill_text == "신앙 부족" and hud._skill_text_refused, "a refused key says why")
	# The throw: with no potion in the bag it says where one comes from, with one that is not in his hand it says to hold it.
	p.inventory.slots.fill(null)
	p.skill_refused.emit(Skills.Slot.IDENTITY, Skills.POTION_THROW, Potions.WHY_NOT_POTION)
	check(hud._skill_text == NamesKo.SKILL_NO_POTION and hud._skill_text_refused, "no potion at all: %s" % hud._skill_text)
	p.inventory.slots[p.inventory.size() - 1] = ItemStack.new(&"potion_healing", 1, ItemDB.Grade.COMMON)
	p.skill_refused.emit(Skills.Slot.IDENTITY, Skills.POTION_THROW, Potions.WHY_NOT_POTION)
	check_eq(hud._skill_text, NamesKo.skill_refusal(Potions.WHY_NOT_POTION, "herbalist"), "one in the bag: to hold it")
	var top: Vector2i = Hud.skill_text_at(Config.HOTBAR_SLOTS, Vector2i(480, 270))
	check(top.y + UiText.LINE < Hud.skill_bar_rect(Config.HOTBAR_SLOTS, Vector2i(480, 270)).position.y, "the line sits over the resource bar")
	var p2: Player = Player.new()
	p2.setup(d, "miner", Arena.spawn_feet(Vector2i(12, 10)))
	add_node(p2)
	hud.bind_player(p2)
	p.skill_started.emit(Skills.Slot.IDENTITY, &"heal")
	check(hud._skill_text.is_empty() and not p.skill_started.is_connected(hud._on_skill_started), "a new player: the old one's skills are not shown")
