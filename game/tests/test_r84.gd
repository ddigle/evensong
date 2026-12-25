extends "res://tests/base_test.gd"
## R84 (사람이 정함 12-15): the decisions' rules that no other test file holds. A pool's hit leaves no invulnerability, a hit heretic turns
## on the shooter, the first hour's next step, silver gear mended with one silver ingot, the fire under the feet, elites at the others'
## size, the cleansed second entrance, names over the heads when near, an exported build quiet by default. (The sickle's damage:
## test_gear, test_prayer; the skill keys: test_text; the dungeon's anvil step: test_guide; the tier-2 ring: test_altar_tier.)


func run() -> Array[String]:
	_check_pool_no_invuln()
	_check_alert()
	_check_next_step()
	_check_silver_repair()
	_check_fire_under_feet()
	_check_elite_size()
	_check_cleansed_entrance()
	_check_head_name()
	_check_quiet_default()
	return failures


func _player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = add_node(Player.new()) as Player
	p.setup(d, class_id, at)
	return p


static func _open(size: Vector2i = Vector2i(60, 40)) -> WorldData:
	var d: WorldData = WorldData.new(size)
	d.map_id = Config.MAP_SURFACE
	return d


func _check_pool_no_invuln() -> void:
	var d: WorldData = _open()
	var p: Player = _player(d, "paladin", Vector2(100, 100))
	var hp: int = p.vitals.hp
	p.take_hit(3, false, true)
	check(p.vitals.hp < hp and p.vitals.invuln_ticks == 0, "a pool's hit: hurt, no invulnerability after it")
	p.take_hit(3)
	check(p.vitals.invuln_ticks == Config.HURT_INVULN_TICKS, "any other hit still gives it")


func _check_alert() -> void:
	var d: WorldData = _open(Vector2i(80, 40))
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	var clock: DayClock = DayClock.new()
	clock.pin("night")
	a.day = clock
	var p: Player = _player(d, "archer", Vector2(100, 300))
	var h: HereticSim = a.spawn_heretic(Vector2(100 + 200, 300))
	check(200.0 > h.sight() and 200.0 <= Config.HERETIC_ALERT_SIGHT_PX, "the test's shooter stands out of sight, inside the alert's reach")
	var players: Array[Player] = [p]
	a.step(players)
	check(not h.has_target, "out of its sight it does not see the archer")
	a.hit_heretic(h, 1, p.get_instance_id())
	for t: int in 60:  # its flinch first
		a.step(players)
		if h.has_target:
			break
	check(h.has_target and h.target_id == p.get_instance_id(), "hit from there, it turns on the shooter")
	var start: float = h.pos.distance_to(p.sim_position)
	for t: int in 30:
		a.step(players)
	check(h.pos.distance_to(p.sim_position) < start - 8.0, "and comes for it (%.0f -> %.0f px)" % [start, h.pos.distance_to(p.sim_position)])


func _check_next_step() -> void:
	var bare: Inventory = Inventory.new()
	check(not Main.next_step(bare).is_empty(), "a new character: its next step shows")
	var tier1: WorldProgress = WorldProgress.new()
	tier1.raise_altar()
	check(Main.next_step(bare, true, tier1).is_empty(), "a raised altar: the first hour's steps are over")
	var silver: Inventory = Inventory.new()
	silver.add(&"sword_t2", 1)
	var met: Array[StringName] = []
	check(Main._bench_passed(silver, met), "tier gear in the bag: past the workbench (no 'pick up stones')")
	check(not Main._bench_passed(bare, met), "an empty bag: not")
	var bought: Inventory = Inventory.new()
	bought.add(&"bow_t1", 1)
	check(not Main._bench_passed(bought, met), "a tier-1 bow, the merchant's: not (R91; past it under R84)")


func _check_silver_repair() -> void:
	var found: int = 0
	for r: Crafting.Recipe in Crafting.recipes():
		if r.repair != &"" and Config.GEAR_REPAIR_SILVER.has(r.repair):
			found += 1
			check(r.inputs.size() == 1 and r.inputs[0].item == &"ingot_silver" and r.inputs[0].count == Config.GEAR_REPAIR_SILVER_COST,
				"%s: mended with one silver ingot" % r.repair)
	check_eq(found, Config.GEAR_REPAIR_SILVER.size(), "every silver piece has its repair")
	check_eq(Config.GEAR_REPAIR_SILVER_COST, 1, "one ingot")


func _check_fire_under_feet() -> void:
	var fire: Arena.Fire = Arena.Fire.new()
	fire.pos = Vector2(200, 200)
	fire.radius = 20.0
	HereticKindsView.watch_feet = Vector2(210, 200)
	check(HereticKindsView._under_feet(fire), "feet in a fire: its ring is drawn")
	HereticKindsView.watch_feet = Vector2(260, 200)
	check(not HereticKindsView._under_feet(fire), "feet out of it: no ring")
	HereticKindsView.watch_feet = Vector2.INF
	check(not HereticKindsView._under_feet(fire), "nobody watched (dead, or no player): no ring")


func _check_elite_size() -> void:
	check_eq(Heretic.ELITE_SCALE, 1.0, "an elite is drawn at the others' size (its colours tell it)")


func _check_cleansed_entrance() -> void:
	var tex: Texture2D = FixtureView.cleansed(FixtureView.FABLE_ENTRANCE2_OPEN)
	var img: Image = tex.get_image()
	var raw: Image = FixtureView.FABLE_ENTRANCE2_OPEN.get_image()
	var corrupt: int = 0
	var changed: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.0 and c.s >= FixtureView.CLEANSE_MIN_S and ((c.h * 360.0 >= 250.0 and c.h * 360.0 <= 345.0) or (c.h * 360.0 >= 55.0
					and c.h * 360.0 <= 150.0)):
				corrupt += 1
			changed += 1 if not c.is_equal_approx(raw.get_pixel(x, y)) else 0
	check(corrupt == 0 and changed > 20, "the cleansed entrance: no violet or green left (%d px changed)" % changed)
	var d: WorldData = _open()
	d.progress = WorldProgress.new()
	check(not FixtureView.entrance2_cleansed(d), "a world whose saint lives: not cleansed")
	d.progress.boss2_defeated = true
	check(FixtureView.entrance2_cleansed(d) == d.entrance2_open(), "the saint dead: cleansed once open")


func _check_head_name() -> void:
	var d: WorldData = _open()
	var other: Player = _player(d, "miner", Vector2(100, 100))
	other.show_head_name("안나", false)
	check(other.head_name == null, "far: no name made")
	other.show_head_name("안나", true)
	check(other.head_name != null and other.head_name.visible and other.head_name.text == "안나", "near: the name over its head")
	other.show_head_name("안나", false)
	check(not other.head_name.visible, "walked away: hidden again")
	other.show_head_name("", true)
	check(not other.head_name.visible, "no name: nothing")
	other.show_head_name("순례길을오래걸어온아주아주긴이름의팔라딘입니다", true)  # QA 12-15: cut like the room list
	check(UiText.width(other.head_name.text) <= HeadName.MAX_W and other.head_name.text.ends_with(NamesKo.CUT_MARK), "a long name is cut")
	check_eq(other.head_name.position.y + HeadName.TOP_Y + UiText.LINE, float(HeadName.BARE_BOTTOM), "right over the head")
	other.head_name.rest_on(true, false)
	check(other.head_name.position.y + HeadName.TOP_Y + UiText.LINE <= EffectMarks.FABLE_BOTTOM - EffectMarks.FABLE_SIZE, "over the marks when there are some")
	other.head_name.rest_on(false, true)
	check_eq(other.head_name.position.y, 0.0, "over the carried altar")
	other.prayer_mark.show_mark(PrayerMark.Kind.TURN, 0, 0, false)
	other._sync_view()
	check(other.head_name.position.y + HeadName.TOP_Y + UiText.LINE <= PrayerMark.arrow_at().y, "over a prayer's mark: whose turn it is stays readable")
	other.prayer_mark.show_mark(PrayerMark.Kind.NONE)
	check(HeadName.TOP_Y + UiText.LINE <= EffectMarks.FABLE_BOTTOM - EffectMarks.FABLE_SIZE, "over the effect marks")
	check(Config.HEAD_NAME_RANGE_PX >= 4.0 * Config.TILE and Config.HEAD_NAME_RANGE_PX <= 6.0 * Config.TILE, "about five tiles")


func _check_quiet_default() -> void:
	check_eq(CliOptions.parse(PackedStringArray()).quiet_lines, OS.has_feature("template"), "quiet by default only in an exported build")
	check(not CliOptions.parse(PackedStringArray(["--quiet-lines", "--lines"])).quiet_lines, "--lines turns the lines back on")
	check(CliOptions.parse(PackedStringArray(["--quiet-lines"])).quiet_lines, "--quiet-lines as before")
