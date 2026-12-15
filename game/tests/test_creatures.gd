extends "res://tests/base_test.gd"
## M11a, the creatures (combat/creature_sim.gd, combat/creatures.gd, actors/creature_view.gd; every number PROVISIONAL, README "임시값"
## M11a): the table (five kinds: two prey, three rare, the speeds, alert radii and drops the rules need), the sheets (M11 creature art),
## spawning over many seeds (only on the surface, never in the light, on corruption or its margin, in walls, fixtures, doorways, soil
## or at the map's edge, never near a player on a respawn; the rare kinds wait for M11b), caps and respawns on the game clock,
## wander / bolt / rest (the burst beats a walking player, then walking catches it; every obstacle kind, corruption and the
## altar's light, a light that moves onto one), stuns, slows, a push, poison, determinism (same seed = same spawns and paths; the
## heretic streams and prayer directions pinned from main before M11 and unchanged with a herd running beside them; no world edit),
## heretics and creatures ignoring each other, and the picture.

const TICK: float = 1.0 / 60.0
## The heretic digests (Arena id / spawned count / rng state) and the prayer directions measured on main 86f0b9a BEFORE any M11 code
## (the scratch run is README "측정" M11a): what every determinism check of M1-M10 stands on must stay byte-identical.
const GOLDEN_SURFACE: Dictionary[int, String] = {
	1: "9ee2138cb9ec/5/4/-8311685836597912239",
	2: "5a7e15ebfd26/5/4/7553809108497716449",
	7: "4fe45b7e10df/5/4/8180974956267112888",
}
const GOLDEN_DUNGEON: Dictionary[int, String] = {
	1: "d1349cf7a2de/7/6/-4578117944051683751",
	2: "516a710ae5a1/7/6/-5529083627336360334",
	7: "a3ded08c3246/7/6/-5624742452435546544",
}
const GOLDEN_PRAYERS: String = "d,w,w,s,d,d,a,d,w,s,w,w,d,a,s,s,d,a,w,w,s,s,a,w,a,s,w,d,w,w,a,w,s,w,w,s,s,a,s,a,s,w,a,w,w,w,w,s,s,d,d,w,s,w,a,s,w,s,a,w,s,d,s,d,a,d,d,a,a,d,a,w,a,d,w,s,a,d,a,a,w"

var _nodes: Array[Node] = []


## M11b: the world's rare creatures, one of each kind, in its zone.
const RARE_KINDS: int = 3


func run() -> Array[String]:
	_check_table()
	_check_sheets()
	_check_fable_sheets()
	_check_spawn_rules()
	_check_spawn_refusals()
	_check_caps_and_respawn()
	_check_wander()
	_check_bolt_and_rest()
	_check_new_alarm()
	_check_chase()
	_check_obstacles()
	_check_light_and_corruption()
	_check_walk_clear()
	_check_long_chase()
	_check_status()
	_check_ids()
	_check_determinism()
	_check_streams_unchanged()
	_check_ignored_by_heretics()
	_check_view()
	_check_fable_view()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


# --- helpers ---------------------------------------------------------------------------------------

## An open surface-kind map with no altar (so no light).
static func open_world(size: Vector2i = Vector2i(80, 60)) -> WorldData:
	var d: WorldData = WorldData.new(size)
	d.map_id = Config.MAP_SURFACE
	return d


static func herd_on(d: WorldData, world_seed: int = 1, spawning: bool = false) -> Creatures:
	var h: Creatures = Creatures.new()
	h.setup(d, world_seed, spawning)
	return h


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	_nodes.append(p)
	return p


static func no_players() -> Array[Player]:
	return []


static func steps(h: Creatures, players: Array[Player], n: int) -> void:
	for i: int in n:
		for e: EditLog.WorldEdit in h.step(players):
			EditLog.apply_to_data(h.data, e)


## Walls (a built stone wall) on every tile of `rect`.
static func wall(d: WorldData, rect: Rect2i, kind: int = Walls.KIND_STONE) -> void:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			d.set_value(WorldData.Layer.WALL, Vector2i(x, y), Walls.pack(kind, 0))


static func feet_at(c: Vector2i) -> Vector2:
	return Arena.spawn_feet(c)


## The rule, written out here: every tile under the feet box is clean of corruption.
static func on_corruption(d: WorldData, feet: Vector2) -> bool:
	for c: Vector2i in Arena.cells_under(Movement.feet_box(feet)):
		if d.get_value(WorldData.Layer.CORRUPTION, c) != 0:
			return true
	return false


## The rule, written out here: the five points of the feet box against the altar's light.
static func in_light(d: WorldData, feet: Vector2) -> bool:
	if not d.altar_rect.has_area():
		return false
	var r: float = Config.safe_radius_px()
	var box: Rect2 = Movement.feet_box(feet)
	for q: Vector2 in [feet, box.position, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y), box.end]:
		if q.distance_to(d.altar_center_px()) <= r:
			return true
	return false


# --- the table -------------------------------------------------------------------------------------

func _check_table() -> void:
	var kinds: Array = Config.CREATURES.keys()
	check_eq(kinds, [&"hare", &"deer", &"lamp_fox", &"silver_stag", &"ash_owl"], "five kinds: the two prey, then the three rare")
	var prey: Array[StringName] = [&"hare", &"deer"]
	var rare: Array[StringName] = [&"lamp_fox", &"silver_stag", &"ash_owl"]
	var top_prey: int = 0
	var alert_prey: float = 0.0
	var bow: float = Combat.attack_for(&"bow").reach
	var sword: float = Combat.attack_for(&"sword").reach
	for k: StringName in Config.CREATURES:
		var c: CreatureSim = CreatureSim.new()
		c.kind = k
		check_eq(c.rare(), rare.has(k), "%s: rare or prey" % k)
		for key: String in ["hp", "cap", "respawn_ticks", "flee_ticks", "rest_ticks"]:
			check(c.num_i(key) > 0, "%s: %s above 0" % [k, key])
		check(c.num_f("walk_speed") < Config.WALK_SPEED, "%s: wanders slower than a player walks" % k)
		check(c.num_f("flee_speed") > Config.WALK_SPEED, "%s: its burst beats walking" % k)
		check(c.num_f("flee_speed") < Config.DASH_SPEED, "%s: a dash still beats it" % k)
		check(c.num_f("alert_px") > sword, "%s: it bolts before a sword reaches it (%.0f > %.0f)" % [k, c.num_f("alert_px"), sword])
		check(c.num_f("alert_px") < bow, "%s: a bow reaches it from outside its alert radius (%.0f < %.0f)" % [k, c.num_f("alert_px"), bow])
		check(c.num_f("wander_px") > 0.0, "%s: wanders" % k)
		check(Creatures.drops_for(k, Config.HUNTER_CLASS).size() <= 2 and Creatures.drops_for(k, "miner").size() <= 2,
			"%s: at most two rows (Config.CREATURE_DROP_SPREAD_PX keeps them on one tile)" % k)
		for item_row: Array in Creatures.drops_for(k, Config.HUNTER_CLASS):
			var item_id: StringName = item_row[0]
			check(ItemDB.has(item_id), "%s: its drop %s is an item" % [k, item_id])
		if prey.has(k):
			top_prey = maxi(top_prey, c.hp_max())
			alert_prey = maxf(alert_prey, c.num_f("alert_px"))
			check(not Creatures.is_rare(k), "%s is prey" % k)
		else:
			check(Creatures.is_rare(k), "%s lives in the rare zone (M11b: tests/test_rare_zone.gd)" % k)
	for k2: StringName in rare:
		var c2: CreatureSim = CreatureSim.new()
		c2.kind = k2
		check(c2.hp_max() > top_prey, "%s: more HP than any prey" % k2)
		check(c2.num_f("alert_px") > alert_prey, "%s: quicker to bolt than any prey" % k2)
	var hare: CreatureSim = CreatureSim.new()
	hare.kind = &"hare"
	var deer: CreatureSim = CreatureSim.new()
	deer.kind = &"deer"
	check(hare.hp_max() < deer.hp_max(), "the hare has the lower HP")
	check(hare.num_f("flee_speed") > deer.num_f("flee_speed"), "the hare is the quicker")
	check(hare.num_f("alert_px") > deer.num_f("alert_px"), "the hare flees earlier")
	check_eq(Creatures.describe_drops(Creatures.drops_for(&"deer", "archer")), "hide_fine:2+meat:2", "the deer's drops, the archer (● whole hide)")
	check_eq(Creatures.describe_drops(Creatures.drops_for(&"deer", "paladin")), "hide_worn:1+meat:1", "the deer's drops, anyone else")
	check_eq(Creatures.describe_drops(Creatures.drops_for(&"hare", "archer")), "hide_fine:1+meat:1", "the hare's drops, the archer")
	check_eq(Creatures.describe_drops(Creatures.drops_for(&"hare", "miner")), "hide_worn:1", "the hare's drops, anyone else")
	check_eq(Config.HUNTER_CLASS, "archer", "● the archer leaves the hide whole")


# --- the sheets (M11 creature art) ---------------------------------------------------------------------

## M11 creature art: every kind's cell as the art step packed its two sheets (03-pixel prompts.md "PixelLab 16차"), written out here, and how
## tall a player stands at the least (the base body's idle: south 27, east and north 29 px; README "M11 생물 그림").
const SHEET_CELLS: Dictionary[StringName, Vector2i] = {&"hare": Vector2i(24, 24), &"deer": Vector2i(40, 36), &"lamp_fox": Vector2i(36, 24),
	&"silver_stag": Vector2i(44, 44), &"ash_owl": Vector2i(16, 24)}
const PLAYER_SHORTEST: int = 27


static func _first_row(img: Image) -> int:
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a8 >= 128:
				return y
	return img.get_height()


static func _last_row(img: Image) -> int:
	for y: int in range(img.get_height() - 1, -1, -1):
		for x: int in img.get_width():
			if img.get_pixel(x, y).a8 >= 128:
				return y
	return -1


## The pixels where `a` and `b` differ, either drawn (the import's alpha-border fix gives the clear pixels around a picture colours of their
## own, so clear against clear counts as the same).
static func _drawn_diff(a: Image, b: Image) -> int:
	var n: int = 0
	for y: int in a.get_height():
		for x: int in a.get_width():
			var pa: Color = a.get_pixel(x, y)
			var pb: Color = b.get_pixel(x, y)
			if (pa.a8 > 0 or pb.a8 > 0) and pa.to_rgba32() != pb.to_rgba32():
				n += 1
	return n


static func _opaque(img: Image) -> int:
	var n: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a8 >= 128:
				n += 1
	return n


## Every cell of kind `k`, read here from the PNGs (not through CreatureView): per row (south, east, north) its standing cell, then its six
## walk frames (index row * 7 + 0 standing, row * 7 + 1 + f walk frame f).
static func _cells_of(k: StringName) -> Array[Image]:
	var cell: Vector2i = SHEET_CELLS[k]
	var rot: Image = LightGen.to_rgba8((load("res://art/creatures/%s_v02_rotations.png" % k) as Texture2D).get_image())
	var walk: Image = LightGen.to_rgba8((load("res://art/creatures/%s_v02_walk.png" % k) as Texture2D).get_image())
	var out: Array[Image] = []
	for r: int in 3:
		out.append(rot.get_region(Rect2i(Vector2i(r * cell.x, 0), cell)))
		for f: int in 6:
			out.append(walk.get_region(Rect2i(Vector2i(f * cell.x, r * cell.y), cell)))
	return out


func _check_sheets() -> void:
	check_eq(CreatureView.CELLS.keys(), Config.CREATURES.keys(), "a sheet pair for every kind, in the table's order")
	check_eq(CreatureView.ROTATIONS.keys(), Config.CREATURES.keys(), "a rotations sheet for every kind")
	check_eq(CreatureView.WALKS.keys(), Config.CREATURES.keys(), "a walk sheet for every kind")
	check_eq(CreatureSim.WALK_FRAMES, 6, "six walk frames a direction (the walk-6-frames templates)")
	check_eq(CreatureView.ROTATION_CELLS, 4, "four standing cells: south, east, north, west")
	for k: StringName in SHEET_CELLS:
		var cell: Vector2i = SHEET_CELLS[k]
		check_eq(CreatureView.cell_size(k), cell, "%s: its cell" % k)
		check_eq(cell.x % 4 + cell.y % 4, 0, "%s: a cell of whole 4 px" % k)
		var rot_tex: Texture2D = load("res://art/creatures/%s_v02_rotations.png" % k) as Texture2D
		var walk_tex: Texture2D = load("res://art/creatures/%s_v02_walk.png" % k) as Texture2D
		check(rot_tex != null and rot_tex == CreatureView.ROTATIONS[k], "%s: the rotations sheet loads (the view's)" % k)
		check(walk_tex != null and walk_tex == CreatureView.WALKS[k], "%s: the walk sheet loads (the view's)" % k)
		if rot_tex == null or walk_tex == null:
			continue
		check_eq(Vector2i(rot_tex.get_size()), Vector2i(cell.x * 4, cell.y), "%s: one row of four standing cells" % k)
		check_eq(Vector2i(walk_tex.get_size()), Vector2i(cell.x * 6, cell.y * 3), "%s: three rows (south, east, north) of six frames" % k)
		var cells: Array[Image] = _cells_of(k)
		var top: int = cell.y
		for r: int in 3:
			var stand: Image = cells[r * 7]
			check_eq(CreatureView.image(k, r, CreatureSim.STAND).get_data(), stand.get_data(), "%s %d: image() standing = the rotation's cell" % [k, r])
			check_eq(CreatureView.region(k, r, CreatureSim.STAND), Rect2i(Vector2i(r * cell.x, 0), cell), "%s %d: the standing cell" % [k, r])
			check(_opaque(stand) > 60, "%s %d: the standing picture draws something" % [k, r])
			check_eq(_last_row(stand), cell.y - 1, "%s %d: standing, the feet on the cell's bottom row" % [k, r])
			top = mini(top, _first_row(stand))
			var lowest: int = -1
			for f: int in 6:
				var img: Image = cells[r * 7 + 1 + f]
				check_eq(CreatureView.image(k, r, f).get_data(), img.get_data(), "%s %d: image() walk frame %d = its cell" % [k, r, f])
				check_eq(CreatureView.region(k, r, f), Rect2i(Vector2i(f * cell.x, r * cell.y), cell), "%s %d: walk frame %d's cell" % [k, r, f])
				check(_opaque(img) > 60, "%s %d: walk frame %d draws something" % [k, r, f])
				check_between(_last_row(img), cell.y - 3, cell.y - 1, "%s %d: walk frame %d's feet within 2 px of the floor" % [k, r, f])
				lowest = maxi(lowest, _last_row(img))
				top = mini(top, _first_row(img))
				var next: Image = cells[r * 7 + 1 + (f + 1) % 6]
				check(img.get_data() != next.get_data(), "%s %d: walk frame %d differs from the next (the cycle moves and loops)" % [k, r, f])
			check_eq(lowest, cell.y - 1, "%s %d: walking, the feet on the cell's bottom row" % [k, r])
		# West = east mirrored (● R19): the sheet's own west cell is exactly that mirror (it is never drawn).
		var rot: Image = LightGen.to_rgba8(rot_tex.get_image())
		var east: Image = rot.get_region(Rect2i(Vector2i(cell.x, 0), cell))
		east.flip_x()
		check_eq(_drawn_diff(rot.get_region(Rect2i(Vector2i(3 * cell.x, 0), cell)), east), 0, "%s: the sheet's west = east mirrored" % k)
		check_eq(CreatureView.height_of(k), cell.y - top, "%s: its height = the tallest of its 21 cells" % k)
		# The corpse: the south standing cell turned a quarter clockwise (on its side, the head east), cropped; it lies on the feet row.
		var turned: Image = cells[0].duplicate() as Image
		turned.rotate_90(CLOCKWISE)
		turned = turned.get_region(turned.get_used_rect())
		var corpse: Image = CreatureView.corpse_image(k)
		check_eq(_drawn_diff(corpse, turned) if corpse.get_size() == turned.get_size() else -1, 0, "%s: the corpse = the south standing picture on its side" % k)
		check_eq(corpse.get_size(), Vector2i(cells[0].get_used_rect().size.y, cells[0].get_used_rect().size.x), "%s: as long as it stood tall" % k)
		check_eq(CreatureView.corpse_offset(k), Vector2i(-corpse.get_width() / 2, -corpse.get_height()), "%s: the corpse's bottom middle on the feet" % k)
		check(CreatureView.corpse_texture(k) == CreatureView.corpse_texture(k), "%s: the corpse texture is kept" % k)
		var icon: Image = CreatureView.icon(k)
		check_eq(icon.get_size(), cells[7].get_used_rect().size, "%s: the panel's picture = the east standing one, cropped" % k)
		# The PROVISIONAL hit boxes (Config.CREATURES) follow M11a's rule (README "M11 생물 그림"), R85 (사람이 정함) on the new set's pictures
		# (the start menu's default; the old set draws bigger than its box): the box's height is the tallest picture's (+-2), its width no
		# more than the widest standing picture's + 2, and the snare's click (Capture.target_at: the box's middle, max(radius, height / 2) +
		# CAPTURE_GRAB_PX) reaches the top of the drawn figure, antlers and ears included.
		var c: CreatureSim = CreatureSim.new()
		c.kind = k
		var tall: int = CreatureView.height_of(k, true)
		var east_w: int = CreatureView.image(k, RigData.sheet_row(RigData.Dir.EAST), CreatureSim.STAND, true).get_used_rect().size.x
		var south_w: int = CreatureView.image(k, RigData.sheet_row(RigData.Dir.SOUTH), CreatureSim.STAND, true).get_used_rect().size.x
		var box_h: float = c.num_f("hit_height_px")
		var box_r: float = c.num_f("hit_radius_px")
		check_between(box_h, tall - 2.0, tall + 2.0, "%s: the hit box's height is the picture's (%d)" % [k, tall])
		check(box_r * 2.0 <= maxi(east_w, south_w) + 2.0, "%s: the hit box is no wider than the widest standing picture (%d)" % [k, maxi(east_w, south_w)])
		check(float(tall) - box_h / 2.0 <= maxf(box_r, box_h / 2.0) + Config.CAPTURE_GRAB_PX, "%s: the snare's click reaches the picture's top" % k)
		note("%s: picture %d px tall, standing east %d / south %d px wide; hit box %d tall, %d wide" % [k, tall, east_w, south_w,
			int(box_h), int(box_r * 2.0)])
	# Beside a player: the hare small, the deer large, the stag the tallest.
	check(CreatureView.height_of(&"hare") < CreatureView.height_of(&"deer"), "the hare is smaller than the deer")
	check(CreatureView.height_of(&"hare") < PLAYER_SHORTEST, "the hare is shorter than a player")
	check(CreatureView.height_of(&"deer") > 20, "the deer is large")
	for k2: StringName in SHEET_CELLS:
		check(CreatureView.height_of(&"silver_stag") >= CreatureView.height_of(k2), "the silver stag is the tallest (%s)" % k2)


## 2-3 (● R70 새 화풍): the new set's cells (f02: fable-creatures prompts.md, src/build_f02.py), written out here, and how tall the new body
## stands at the least (body_f01_idle: 17 px south, 18 east and north).
const FABLE_SHEET_CELLS: Dictionary[StringName, Vector2i] = {&"hare": Vector2i(24, 16), &"deer": Vector2i(32, 28),
	&"lamp_fox": Vector2i(40, 24), &"silver_stag": Vector2i(32, 36), &"ash_owl": Vector2i(24, 20)}
const FABLE_PLAYER_SHORTEST: int = 17


## Every cell of kind `k` in the new set, read here from the PNGs (the same indices as _cells_of).
static func _fable_cells_of(k: StringName) -> Array[Image]:
	var cell: Vector2i = FABLE_SHEET_CELLS[k]
	var rot: Image = LightGen.to_rgba8((load("res://art/fable/%s_f02_rotations.png" % k) as Texture2D).get_image())
	var walk: Image = LightGen.to_rgba8((load("res://art/fable/%s_f02_walk.png" % k) as Texture2D).get_image())
	var out: Array[Image] = []
	for r: int in 3:
		out.append(rot.get_region(Rect2i(Vector2i(r * cell.x, 0), cell)))
		for f: int in 6:
			out.append(walk.get_region(Rect2i(Vector2i(f * cell.x, r * cell.y), cell)))
	return out


## 2-3: the new set keeps the old layout contract (one row of four standing cells, three walk rows of six, feet on the bottom row, west =
## east mirrored, every walk frame unlike the next), CreatureView reads it by the set it is asked for (the old set's cells, heights and
## corpses stay as they were: _check_sheets), and its kinds stand at the new body's scale: the hare and the owl shorter than the new body,
## the deer and the stag taller, the stag the tallest. The hit boxes are the rules' (Config.CREATURES) and stay the old pictures' size:
## their box against these pictures is noted, not checked.
func _check_fable_sheets() -> void:
	check_eq(CreatureView.FABLE_CELLS.keys(), Config.CREATURES.keys(), "fable: a cell for every kind, in the table's order")
	check_eq(CreatureView.FABLE_ROTATIONS.keys(), Config.CREATURES.keys(), "fable: a rotations sheet for every kind")
	check_eq(CreatureView.FABLE_WALKS.keys(), Config.CREATURES.keys(), "fable: a walk sheet for every kind")
	for k: StringName in FABLE_SHEET_CELLS:
		var cell: Vector2i = FABLE_SHEET_CELLS[k]
		check_eq(CreatureView.cell_size(k, true), cell, "fable %s: its cell" % k)
		check_eq(CreatureView.cell_size(k, false), SHEET_CELLS[k], "old %s: its cell unchanged" % k)
		check_eq(cell.x % 4 + cell.y % 4, 0, "fable %s: a cell of whole 4 px" % k)
		var rot_tex: Texture2D = load("res://art/fable/%s_f02_rotations.png" % k) as Texture2D
		var walk_tex: Texture2D = load("res://art/fable/%s_f02_walk.png" % k) as Texture2D
		check(rot_tex != null and rot_tex == CreatureView.FABLE_ROTATIONS[k] and rot_tex == CreatureView.sheet(k, CreatureSim.STAND, true),
			"fable %s: the rotations sheet loads (the view's)" % k)
		check(walk_tex != null and walk_tex == CreatureView.FABLE_WALKS[k] and walk_tex == CreatureView.sheet(k, 0, true),
			"fable %s: the walk sheet loads (the view's)" % k)
		if rot_tex == null or walk_tex == null:
			continue
		check_eq(Vector2i(rot_tex.get_size()), Vector2i(cell.x * 4, cell.y), "fable %s: one row of four standing cells" % k)
		check_eq(Vector2i(walk_tex.get_size()), Vector2i(cell.x * 6, cell.y * 3), "fable %s: three rows of six frames" % k)
		var cells: Array[Image] = _fable_cells_of(k)
		var top: int = cell.y
		for r: int in 3:
			var stand: Image = cells[r * 7]
			check_eq(CreatureView.image(k, r, CreatureSim.STAND, true).get_data(), stand.get_data(), "fable %s %d: image() standing" % [k, r])
			check(_opaque(stand) > 40, "fable %s %d: the standing picture draws something" % [k, r])
			check_eq(_last_row(stand), cell.y - 1, "fable %s %d: standing, the feet on the bottom row" % [k, r])
			top = mini(top, _first_row(stand))
			var lowest: int = -1
			for f: int in 6:
				var img: Image = cells[r * 7 + 1 + f]
				check_eq(CreatureView.image(k, r, f, true).get_data(), img.get_data(), "fable %s %d: image() walk frame %d" % [k, r, f])
				check(_opaque(img) > 40, "fable %s %d: walk frame %d draws something" % [k, r, f])
				check_between(_last_row(img), cell.y - 3, cell.y - 1, "fable %s %d: walk frame %d's feet within 2 px of the floor" % [k, r, f])
				lowest = maxi(lowest, _last_row(img))
				top = mini(top, _first_row(img))
				var next: Image = cells[r * 7 + 1 + (f + 1) % 6]
				check(img.get_data() != next.get_data(), "fable %s %d: walk frame %d differs from the next" % [k, r, f])
			check_eq(lowest, cell.y - 1, "fable %s %d: walking, the feet on the bottom row" % [k, r])
		var rot: Image = LightGen.to_rgba8(rot_tex.get_image())
		var east: Image = rot.get_region(Rect2i(Vector2i(cell.x, 0), cell))
		east.flip_x()
		check_eq(_drawn_diff(rot.get_region(Rect2i(Vector2i(3 * cell.x, 0), cell)), east), 0, "fable %s: the sheet's west = east mirrored" % k)
		check_eq(CreatureView.height_of(k, true), cell.y - top, "fable %s: its height = the tallest of its 21 cells" % k)
		check_eq(CreatureView.picture_offset(k, true), Vector2i(-cell.x / 2, -cell.y), "fable %s: bottom middle on the feet" % k)
		# The body stands on the middle column: the feet (the two lowest rows) from the front and behind, within 3 px from the side (the fox stood
		# 4 px beside its ring and bar and jumped 7 px turning round).
		for r3: int in 3:
			var feet: Rect2i = cells[r3 * 7].get_region(Rect2i(0, cell.y - 2, cell.x, 2)).get_used_rect()
			var off: int = absi(feet.position.x * 2 + feet.size.x - cell.x)
			check(off <= (6 if r3 == 1 else 0), "fable %s %d: the feet's middle on the cell's (%.1f px off)" % [k, r3, off / 2.0])
		# The corpse: the south picture mirrored, then turned a quarter clockwise; only what glowed has another colour, darker (it is out).
		var turned: Image = cells[0].duplicate() as Image
		turned.flip_x()
		turned.rotate_90(CLOCKWISE)
		var corpse: Image = CreatureView.corpse_image(k, true)
		var lit_px: Image = null
		if Creatures.is_rare(k):
			lit_px = LightGen.to_rgba8(CreatureView.FABLE_GLOWS[CreatureView.FABLE_ROTATIONS[k]].get_image()).get_region(Rect2i(Vector2i.ZERO, cell))
			lit_px.flip_x()
			lit_px.rotate_90(CLOCKWISE)
		var box: Rect2i = turned.get_used_rect()
		check_eq(corpse.get_size(), box.size, "fable %s: the corpse is as big as the south picture on its side" % k)
		var wrong: int = 0
		var out_px: int = 0
		for y: int in mini(box.size.y, corpse.get_height()):
			for x: int in mini(box.size.x, corpse.get_width()):
				var at: Vector2i = box.position + Vector2i(x, y)
				var was_px: Color = turned.get_pixelv(at)
				var now_px: Color = corpse.get_pixel(x, y)
				if lit_px != null and lit_px.get_pixelv(at).a8 == 255:
					out_px += 1
					wrong += int(now_px.a8 != 255 or now_px.get_luminance() > was_px.get_luminance() * 0.75)
				elif was_px.a8 != now_px.a8 or (was_px.a8 > 0 and was_px != now_px):
					wrong += 1
		check_eq(wrong, 0, "fable %s: the corpse = the south picture on its side, what glowed gone dull (%d px)" % [k, out_px])
		check_eq(out_px > 0, Creatures.is_rare(k), "fable %s: only the rare kinds had a glow to go out" % k)
		check(CreatureView.corpse_texture(k, true) != CreatureView.corpse_texture(k, false), "fable %s: its own corpse texture" % k)
		check_eq(CreatureView.icon(k, true).get_size(), cells[7].get_used_rect().size, "fable %s: the panel's picture = the east one, cropped" % k)
		var c: CreatureSim = CreatureSim.new()
		c.kind = k
		note("fable %s: picture %d px tall, east %d / south %d px wide; the rules' hit box %d tall, %d wide" % [k, CreatureView.height_of(k, true),
			cells[7].get_used_rect().size.x, cells[0].get_used_rect().size.x, int(c.num_f("hit_height_px")), int(c.num_f("hit_radius_px") * 2.0)])
	# Beside the new body (17-18 px): prey and the owl smaller, the deer and the stag taller, the stag the tallest.
	check(CreatureView.height_of(&"hare", true) < FABLE_PLAYER_SHORTEST, "fable: the hare is shorter than the new body")
	check(CreatureView.height_of(&"ash_owl", true) < FABLE_PLAYER_SHORTEST, "fable: the owl is shorter than the new body")
	check(CreatureView.height_of(&"deer", true) > FABLE_PLAYER_SHORTEST, "fable: the deer is taller than the new body")
	check(CreatureView.height_of(&"hare", true) < CreatureView.height_of(&"deer", true), "fable: the hare is smaller than the deer")
	for k2: StringName in FABLE_SHEET_CELLS:
		check(CreatureView.height_of(&"silver_stag", true) >= CreatureView.height_of(k2, true), "fable: the silver stag is the tallest (%s)" % k2)
		check(CreatureView.height_of(k2, true) < CreatureView.height_of(k2, false), "fable %s: smaller than its old picture" % k2)
	_check_fable_moves()
	# The default set is ArtStyle.fable's.
	var was: bool = ArtStyle.fable
	ArtStyle.fable = true
	check_eq(CreatureView.cell_size(&"deer"), FABLE_SHEET_CELLS[&"deer"], "the default set follows ArtStyle.fable (on)")
	ArtStyle.fable = false
	check_eq(CreatureView.cell_size(&"deer"), SHEET_CELLS[&"deer"], "the default set follows ArtStyle.fable (off)")
	ArtStyle.fable = was


## The share of the opaque px of `part` (a Rect2i of `stand`) that `img` has in the same colour at the best shift up or down (-5..2 px).
static func _same_body(stand: Image, part: Rect2i, img: Image) -> float:
	var best: int = 0
	var total: int = 0
	for dy: int in range(-5, 3):
		var same: int = 0
		total = 0
		for y: int in range(part.position.y, part.end.y):
			for x: int in range(part.position.x, part.end.x):
				var c: Color = stand.get_pixel(x, y)
				if c.a8 < 128:
					continue
				total += 1
				if y + dy >= 0 and y + dy < img.get_height() and img.get_pixel(x, y + dy) == c:
					same += 1
		best = maxi(best, same)
	return float(best) / maxi(total, 1)


## f02 (f01's body changed shape from frame to frame): every walk and run frame of the new set keeps the standing picture's head side (from
## the front and behind the top half, from the side the front 45 %) px for px, moved by whole px: at least 75 % in the same colour. The
## fox's south row is the lowest (77 %: its tail lamp is in that half and moves a px on its own); f01's worst frames had 17-44 % of the head
## in 9 of 15 rows (fable-creatures measure_f01.txt, a near measure). The run and idle sheets have the walk's layout and stay under the HP
## bar; idle frame 0 is the standing picture. The rare kinds' glow sheets match their sheets' size, glow in every walk and run frame and are
## opaque only on px drawn in that very colour; the prey has none.
func _check_fable_moves() -> void:
	check_eq(CreatureView.FABLE_RUNS.keys(), Config.CREATURES.keys(), "fable: a run sheet for every kind")
	check_eq(CreatureView.FABLE_IDLES.keys(), Config.CREATURES.keys(), "fable: an idle sheet for every kind")
	check_eq(CreatureView.IDLE_PLAY.keys(), Config.CREATURES.keys(), "fable: an idle order for every kind")
	for k: StringName in FABLE_SHEET_CELLS:
		var cell: Vector2i = FABLE_SHEET_CELLS[k]
		var stands: Image = LightGen.to_rgba8(CreatureView.FABLE_ROTATIONS[k].get_image())
		var worst: float = 1.0
		for tex: Texture2D in [CreatureView.FABLE_WALKS[k], CreatureView.FABLE_RUNS[k], CreatureView.FABLE_IDLES[k]]:
			var what: String = "fable " + tex.resource_path.get_file()
			check_eq(Vector2i(tex.get_size()), Vector2i(cell.x * 6, cell.y * 3), "%s: three rows of six frames" % what)
			var sheet: Image = LightGen.to_rgba8(tex.get_image())
			for r: int in 3:
				var rise: int = cell.y - sheet.get_region(Rect2i(0, r * cell.y, cell.x * 6, cell.y)).get_used_rect().position.y
				check(rise <= CreatureView.height_of(k, true) + CreatureView.BAR_GAP, "%s %d: no frame runs into the HP bar (%d px tall)" % [what, r, rise])
				var stand: Image = stands.get_region(Rect2i(Vector2i(r * cell.x, 0), cell))
				var used: Rect2i = stand.get_used_rect()
				var part: Rect2i = Rect2i(used.position, Vector2i(used.size.x, used.size.y / 2))
				if r == 1:
					part = Rect2i(used.end.x - used.size.x * 45 / 100, used.position.y, used.size.x * 45 / 100, used.size.y * 2 / 3)
				if tex == CreatureView.FABLE_IDLES[k]:
					check_eq(_drawn_diff(sheet.get_region(Rect2i(Vector2i(0, r * cell.y), cell)), stand), 0, "%s %d: frame 0 stands" % [what, r])
					continue
				var lowest: int = -1
				for f: int in 6:
					var img: Image = sheet.get_region(Rect2i(Vector2i(f * cell.x, r * cell.y), cell))
					var share: float = _same_body(stand, part, img)
					worst = minf(worst, share)
					check(share >= 0.75, "%s %d: frame %d keeps the head (%d%%)" % [what, r, f, int(share * 100.0)])
					lowest = maxi(lowest, _last_row(img))
				check(lowest == cell.y - 1 or k == &"ash_owl", "%s %d: the feet touch the ground (the owl flies)" % [what, r])
		note("fable %s: every walk and run frame keeps at least %d%% of the standing head" % [k, int(worst * 100.0)])
		for tex2: Texture2D in [CreatureView.FABLE_ROTATIONS[k], CreatureView.FABLE_WALKS[k], CreatureView.FABLE_RUNS[k], CreatureView.FABLE_IDLES[k]]:
			var name2: String = tex2.resource_path.get_file()
			var shine: Texture2D = CreatureView.FABLE_GLOWS.get(tex2)
			check_eq(shine != null, Creatures.is_rare(k), "fable %s: only the rare kinds glow" % name2)
			if shine == null:
				continue
			check_eq(shine.resource_path.get_file(), name2.get_basename() + "_glow.png", "fable %s: its own glow sheet" % name2)
			check_eq(shine.get_size(), tex2.get_size(), "fable %s: the glow's cells are its cells" % name2)
			var lit: Image = LightGen.to_rgba8(tex2.get_image())
			var em: Image = LightGen.to_rgba8(shine.get_image())
			var wrong: int = 0
			var dark_cells: int = 0
			for cy: int in lit.get_height() / cell.y:
				for cx: int in lit.get_width() / cell.x:
					var n: int = 0
					for y: int in range(cy * cell.y, (cy + 1) * cell.y):
						for x: int in range(cx * cell.x, (cx + 1) * cell.x):
							var g: Color = em.get_pixel(x, y)
							if g.a8 == 255:
								n += 1
								if lit.get_pixel(x, y) != g:
									wrong += 1
					if n == 0:
						dark_cells += 1
			check_eq(wrong, 0, "fable %s: the glowing px are the sheet's own px" % name2)
			check(dark_cells == 0 or tex2 == CreatureView.FABLE_IDLES[k], "fable %s: something glows in every cell (%d dark; the owl blinks)" % [name2, dark_cells])


## 2-3: a creature drawn with the new set: its fable cells standing and walking, bottom middle on the feet, the bar BAR_GAP px over its
## tallest fable picture, the fable corpse; the ring is the rules' (glow_pixels: the hit box, the same with either set); the collection
## panel's picture is the set's (each set cached apart).
func _check_fable_view() -> void:
	var was: bool = ArtStyle.fable
	ArtStyle.fable = true
	var c: CreatureSim = CreatureSim.new()
	c.kind = &"deer"
	c.id = 4
	c.hp = c.hp_max()
	c.pos = Vector2(100.0, 200.0)
	var v: CreatureView = CreatureView.new()
	_nodes.append(v)
	var cell: Vector2i = FABLE_SHEET_CELLS[&"deer"]
	c.facing = RigData.Dir.EAST
	v.show_sim(c)
	check(v.body.texture == CreatureView.FABLE_ROTATIONS[&"deer"], "fable deer: standing, its rotations sheet")
	check_eq(v.body.region_rect, Rect2(cell.x, 0, cell.x, cell.y), "fable deer: the east standing cell")
	check_eq(v.body.position, Vector2(-cell.x / 2, -cell.y), "fable deer: bottom middle on the feet")
	c.walking = true
	c.state = CreatureSim.State.WANDER
	c.clock = CreatureSim.WALK_FRAME_TICKS * 3
	c.facing = RigData.Dir.NORTH
	v.show_sim(c)
	check(v.body.texture == CreatureView.FABLE_WALKS[&"deer"] and v.body.region_rect == Rect2(3 * cell.x, 2 * cell.y, cell.x, cell.y),
		"fable deer: walking north, frame 3")
	check(not v.running and not v.glow.visible, "fable deer: wandering is no run, the prey does not glow")
	c.state = CreatureSim.State.FLEE
	c.clock = Config.CREATURE_FLEE_FRAME_TICKS * 2
	v.show_sim(c)
	check(v.running and v.body.texture == CreatureView.FABLE_RUNS[&"deer"] and v.body.region_rect == Rect2(2 * cell.x, 2 * cell.y, cell.x, cell.y),
		"fable deer: fleeing north, the run's frame 2")
	# Standing: the idle order by its clock and id, out of breath it pants, held or stunned it stands still.
	c.walking = false
	c.facing = RigData.Dir.SOUTH
	var seen: Dictionary[int, bool] = {}
	for state: int in [CreatureSim.State.IDLE, CreatureSim.State.REST]:
		c.state = state
		for step: int in CreatureView.IDLE_PLAY[&"deer"].size():
			c.clock = step * CreatureView.IDLE_STEP_TICKS
			v.show_sim(c)
			if state == CreatureSim.State.IDLE:
				seen[v.idle_frame] = true
			else:
				check(v.idle_frame == 0 or v.idle_frame == 1, "fable deer: out of breath it only breathes")
			check_eq(v.frame, CreatureSim.STAND, "fable deer: it stands (the sim's frame)")
			check(v.body.region_rect == Rect2(v.idle_frame * cell.x, 0, cell.x, cell.y) and
				v.body.texture == (CreatureView.FABLE_IDLES[&"deer"] if v.idle_frame > 0 else CreatureView.FABLE_ROTATIONS[&"deer"]),
				"fable deer: idle frame %d's cell" % v.idle_frame)
	check_eq(seen.size(), 6, "fable deer: standing, it shows all six idle frames in turn")
	# Stopping where the order has the head down, it lowers it first (frame 2), then goes on with the order.
	c.state = CreatureSim.State.IDLE
	var down: int = posmod(CreatureView.IDLE_PLAY[&"deer"].find(3) - c.id * CreatureView.IDLE_ID_STEPS, CreatureView.IDLE_PLAY[&"deer"].size())
	c.clock = down * CreatureView.IDLE_STEP_TICKS
	check_eq(CreatureView.idle_of(c), 3, "fable deer: the order's head is down here")
	c.walking = true
	v.show_sim(c)
	c.walking = false
	for tick: int in CreatureView.IDLE_LEAD_TICKS + 1:
		c.clock = down * CreatureView.IDLE_STEP_TICKS + tick
		for look: int in 2:  # the view is shown more than once a tick
			v.show_sim(c)
			check_eq(v.idle_frame, 2 if tick < CreatureView.IDLE_LEAD_TICKS else 3, "fable deer: stopped %d ticks ago" % tick)
	c.stun_ticks = 5
	v.show_sim(c)
	check_eq(v.idle_frame, CreatureSim.STAND, "fable deer: stunned, it stands still")
	c.stun_ticks = 0
	# The rare kinds' glow: the body's cell of the glow sheet, unshaded, over it; breathing, flashing with it; out on a corpse and in the old set.
	var fox: CreatureSim = CreatureSim.new()
	fox.kind = &"lamp_fox"
	fox.hp = fox.hp_max()
	fox.walking = true
	fox.state = CreatureSim.State.WANDER
	fox.facing = RigData.Dir.WEST
	v.show_sim(fox)
	check(v.glow.visible and v.glow.texture == CreatureView.FABLE_GLOWS[CreatureView.FABLE_WALKS[&"lamp_fox"]], "fable fox: its lamp glows")
	check(v.glow.region_rect == v.body.region_rect and v.glow.position == v.body.position and v.glow.get_parent() == v.rig,
		"fable fox: the glow lies on the body (mirrored with it)")
	check((v.glow.material as CanvasItemMaterial).light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED, "fable fox: the glow is unshaded")
	check_eq(v.glow.modulate.a, CreatureView.GLOW_BREATH[0], "fable fox: the glow's breath at clock 0")
	for b: float in CreatureView.GLOW_BREATH:
		check_between(b, 0.7, 1.0, "the glow never goes out while it lives")
	ArtStyle.fable = false
	v.show_sim(fox)
	check(not v.glow.visible and not v.running and v.idle_frame == CreatureSim.STAND, "the old set's fox has no glow")
	ArtStyle.fable = true
	fox.hp = 0
	fox.walking = false
	fox.state = CreatureSim.State.DEAD
	v.show_sim(fox)
	check(not v.glow.visible, "fable fox: its lamp goes out with it")
	for k: StringName in FABLE_SHEET_CELLS:
		var s: Vector2i = FABLE_SHEET_CELLS[k]
		var hurt: CreatureSim = CreatureSim.new()
		hurt.kind = k
		hurt.hp = 1
		v.show_sim(hurt)
		var highest: int = 0
		for img: Image in _fable_cells_of(k):
			highest = mini(highest, -s.y + _first_row(img))
		check_eq(v._bar_top + CreatureView.BAR_HEIGHT + 1, highest - 1 - CreatureView.BAR_GAP, "fable %s: the bar %d px over its tallest picture" % [k,
			CreatureView.BAR_GAP])
		var fable_ring: Array[Vector2i] = CreatureView.glow_pixels(k, 0)
		ArtStyle.fable = false
		check_eq(fable_ring, CreatureView.glow_pixels(k, 0), "fable %s: the ring is the rules' (the same with either set)" % k)
		ArtStyle.fable = true
	c.state = CreatureSim.State.DEAD
	c.hp = 0
	c.walking = false
	v.show_sim(c)
	check(v.body.texture == CreatureView.corpse_texture(&"deer", true) and not v.body.region_enabled, "fable deer: its corpse")
	var row: Dictionary = {"id": &"c_deer_test", "what": &"deer", "how": "creature"}
	var fable_pic: Image = CollectionPanel.picture_texture(row).get_image()
	ArtStyle.fable = false
	var old_pic: Image = CollectionPanel.picture_texture(row).get_image()
	check_eq(fable_pic.get_size(), CreatureView.icon(&"deer", true).get_size(), "the panel: the new set's deer")
	check_eq(old_pic.get_size(), CreatureView.icon(&"deer", false).get_size(), "the panel: the old set's deer (cached apart)")
	ArtStyle.fable = was


# --- spawning -----------------------------------------------------------------------------------------

## M11c: the hash of `d` as far as tiles and drops go (the herd places the rare zone, which the hash covers since M11c: no tile changes).
static func _hash_without_zone(d: WorldData) -> String:
	var zone: RareZone = d.rare_zone
	d.rare_zone = null
	var out: String = d.content_hash()
	d.rare_zone = zone
	return out


func _check_spawn_rules() -> void:
	var want: int = Creatures.cap_of(&"hare") + Creatures.cap_of(&"deer")
	var bad: int = 0
	for s: int in 24:
		var d: WorldData = SurfaceGen.generate(s + 1)
		var hash_before: String = d.content_hash()
		var h: Creatures = herd_on(d, s + 1, true)
		check_eq(h.alive_count(&"hare") + h.alive_count(&"deer"), want, "seed %d: every prey kind at its cap at the start" % (s + 1))
		check_eq(h.alive_count(&"hare"), Creatures.cap_of(&"hare"), "seed %d: hares" % (s + 1))
		check_eq(h.alive_count(&"deer"), Creatures.cap_of(&"deer"), "seed %d: deer" % (s + 1))
		check_eq(_hash_without_zone(d), hash_before, "seed %d: spawning edits no world" % (s + 1))
		for c: CreatureSim in h.list:
			var cell: Vector2i = Aim.feet_cell(c.pos)
			var far: float = Config.safe_radius_px() + Config.CREATURE_SPAWN_LIGHT_CLEARANCE_TILES * Config.TILE
			var edge: int = Config.CREATURE_SPAWN_EDGE_TILES
			var ok: bool = not in_light(d, c.pos) and not on_corruption(d, c.pos) and Movement.can_stand(d, c.pos) \
				and d.terrain_at(cell) == Terrain.GRASS and c.pos.distance_to(d.altar_center_px()) >= far \
				and cell.x >= edge and cell.y >= edge and cell.x < d.size.x - edge and cell.y < d.size.y - edge \
				and not Arena.in_doorway(d, c.pos)
			var r: int = Config.CREATURE_SPAWN_ASH_CLEARANCE_TILES
			for y: int in range(cell.y - r, cell.y + r + 1):
				for x: int in range(cell.x - r, cell.x + r + 1):
					if d.get_value(WorldData.Layer.CORRUPTION, Vector2i(x, y)) != 0:
						ok = false
			if not ok:
				bad += 1
				fail("seed %d: %s stands where it may not" % [s + 1, c.describe()])
			check(not c.rare() or (d.rare_zone != null and d.rare_zone.holds(c.pos)), "seed %d: a rare kind only in the rare zone" % (s + 1))
	check_eq(bad, 0, "24 seeds: every creature on clean grass away from the light, corruption, walls and the edge")
	# Never in the dungeon.
	var dun: WorldData = DungeonGen.generate(1)
	var hd: Creatures = herd_on(dun, 1, true)
	check_eq(hd.alive_count(), 0, "the dungeon has no creatures")
	check(not hd.spawning, "and spawns none")
	check(not hd.spawn_ok(DungeonGen.arrival_point(dun), no_players()), "no spot in the dungeon is allowed")
	steps(hd, no_players(), 600)
	check_eq(hd.alive_count(), 0, "still none after ten seconds")
	# Natural spawning off: none, but a test creature still comes.
	var off: Creatures = herd_on(SurfaceGen.generate(1), 1, false)
	check_eq(off.alive_count(), 0, "spawning off: none")
	off.spawn(&"hare", feet_at(Vector2i(10, 10)))
	check_eq(off.alive_count(&"hare"), 1, "spawn() still puts one down")


func _check_spawn_refusals() -> void:
	var d: WorldData = SurfaceGen.generate(1)
	var h: Creatures = herd_on(d)
	# A clean spot to change, away from everything (found by the rule itself, then moved around by hand).
	var open: Vector2i = Vector2i(-1, -1)
	for y: int in range(4, d.size.y - 4):
		for x: int in range(4, d.size.x - 4):
			if open.x < 0 and h.spawn_ok(feet_at(Vector2i(x, y)), no_players()) and h.spawn_ok(feet_at(Vector2i(x + 1, y)), no_players()):
				open = Vector2i(x, y)
	if not check(open.x >= 0, "a clean spot exists"):
		return
	var feet: Vector2 = feet_at(open)
	check(h.spawn_ok(feet, no_players()), "the clean spot is allowed")
	var p: Player = player(d, "paladin", feet + Vector2(Config.CREATURE_SPAWN_MIN_PLAYER_PX - 1.0, 0.0))
	check(not h.spawn_ok(feet, [p] as Array[Player]), "not within the distance of a player")
	p.teleport(feet + Vector2(Config.CREATURE_SPAWN_MIN_PLAYER_PX, 0.0))
	check(h.spawn_ok(feet, [p] as Array[Player]), "at the distance it is allowed")
	# One thing at a time on a copy of the spot.
	var was: int = d.get_value(WorldData.Layer.WALL, open)
	d.set_value(WorldData.Layer.WALL, open, Walls.pack(Walls.KIND_STONE, 0))
	check(not h.spawn_ok(feet, no_players()), "not on a built wall")
	d.set_value(WorldData.Layer.WALL, open, Walls.pack(Walls.KIND_DOOR_OPEN, 0))
	check(not h.spawn_ok(feet, no_players()), "not in an open door's doorway")
	d.set_value(WorldData.Layer.WALL, open, was)
	var below: Vector2i = open + Vector2i(0, 1)
	d.set_value(WorldData.Layer.WALL, below, Walls.pack(Walls.KIND_DOOR, 0))
	check(not h.spawn_ok(feet_at(below), no_players()), "not in a closed door")
	d.set_value(WorldData.Layer.WALL, below, was)
	d.set_value(WorldData.Layer.PLACEABLE, open, WorldData.PLACEABLE_WORKBENCH)
	check(not h.spawn_ok(feet, no_players()), "not on a fixture")
	d.set_value(WorldData.Layer.PLACEABLE, open, WorldData.PLACEABLE_TORCH)
	check(Movement.can_stand(d, feet), "a torch blocks nobody")
	check(not h.spawn_ok(feet, no_players()), "not on a torch either (M11 review)")
	d.set_value(WorldData.Layer.PLACEABLE, open, WorldData.PLACEABLE_BAG)
	check(not h.spawn_ok(feet, no_players()), "nor on a death bag")
	d.set_value(WorldData.Layer.PLACEABLE, open, WorldData.PLACEABLE_NONE)
	var clear: int = Config.CREATURE_SPAWN_ASH_CLEARANCE_TILES
	var ash: Vector2i = open + Vector2i(clear, -clear)
	d.set_value(WorldData.Layer.CORRUPTION, ash, 1)
	check(not h.spawn_ok(feet, no_players()), "not within the margin of a corrupted tile")
	d.set_value(WorldData.Layer.CORRUPTION, ash, 0)
	d.set_value(WorldData.Layer.CORRUPTION, ash + Vector2i(1, 0), 1)
	check(h.spawn_ok(feet, no_players()), "a tile past the margin is allowed")
	d.set_value(WorldData.Layer.CORRUPTION, ash + Vector2i(1, 0), 0)
	d.set_terrain(open, Terrain.SOIL)
	check(not h.spawn_ok(feet, no_players()), "not on soil (grass only)")
	d.set_terrain(open, Terrain.GRASS)
	check(h.spawn_ok(feet, no_players()), "the spot is clean again: the world was read live")
	var c0: Vector2 = d.altar_center_px()
	var r: float = Config.safe_radius_px() + Config.CREATURE_SPAWN_LIGHT_CLEARANCE_TILES * Config.TILE
	check(not h.spawn_ok(c0 + Vector2(0.0, Config.safe_radius_px() + 2.0), no_players()), "not in the margin around the light")
	check(not h.spawn_ok(c0 + Vector2(r - 1.0, 0.0), no_players()), "not one px inside the clearance")
	var e: int = Config.CREATURE_SPAWN_EDGE_TILES
	var inner: Vector2 = feet_at(Vector2i(e - 1, open.y))
	check(not h.spawn_ok(inner, no_players()), "not at the map's edge")


func _check_caps_and_respawn() -> void:
	var d: WorldData = SurfaceGen.generate(1)
	var h: Creatures = herd_on(d, 1, true)
	var cap: int = Creatures.cap_of(&"hare")
	var respawn: int = Config.CREATURES[&"hare"]["respawn_ticks"]
	var victim: CreatureSim = null
	for c: CreatureSim in h.list:
		if c.kind == &"hare":
			victim = c
			break
	h.hit(victim, victim.hp, 0)
	check_eq(h.alive_count(&"hare"), cap - 1, "a kill: one fewer alive")
	check_eq(h.waiting.size(), 1, "its place waits")
	check_eq(h.clock, 0, "no step, no game time: the herd counts its own steps, never the wall clock")
	steps(h, no_players(), Config.CREATURE_CORPSE_TICKS)
	check_eq(h.list.size(), Creatures.cap_of(&"hare") + Creatures.cap_of(&"deer") + RARE_KINDS - 1, "the corpse is gone after its time")
	steps(h, no_players(), respawn - Config.CREATURE_CORPSE_TICKS - 1)
	check_eq(h.alive_count(&"hare"), cap - 1, "one tick before its time: still none")
	steps(h, no_players(), 1)
	check_eq(h.alive_count(&"hare"), cap, "on its time: it is back")
	check_eq(h.waiting.size(), 0, "nothing waits")
	check_eq(h.try_spawn(&"hare", no_players()), null, "at its cap a spawn try puts nothing down")
	# Never past the cap: a test creature took the place meanwhile.
	h.hit(h.list[0], 1000, 0)
	var kind0: StringName = h.list[0].kind
	h.spawn(kind0, h.list[1].pos)
	var r0: int = Config.CREATURES[kind0]["respawn_ticks"]
	steps(h, no_players(), r0 + 1)
	check_eq(h.alive_count(kind0), Creatures.cap_of(kind0), "the place was taken: nobody past the cap")
	check_eq(h.waiting.size(), 0, "and the wait is over")
	# A respawn near a player waits for a spot away from it; with no spot at all it tries again later.
	var box: WorldData = open_world(Vector2i(24, 24))
	box.layers[WorldData.Layer.FLOOR].fill(Terrain.GRASS)
	var hb: Creatures = herd_on(box, 1, true)
	check_eq(hb.alive_count(&"hare") + hb.alive_count(&"deer"), Creatures.cap_of(&"hare") + Creatures.cap_of(&"deer"), "a small open map fills too")
	var everywhere: Player = player(box, "paladin", Vector2(190, 190))
	var c1: CreatureSim = hb.list[0]
	var k1: StringName = c1.kind
	var r1: int = Config.CREATURES[k1]["respawn_ticks"]
	hb.hit(c1, c1.hp, 0)
	var misses: int = hb.stat("spawn_misses")
	box.layers[WorldData.Layer.WALL].fill(Walls.pack(Walls.KIND_STONE, 0))
	box.layers_changed()  # perf [7]: a direct layer write (the blocked bytes are worked out again)
	var left_before: int = hb.alive_count(k1)
	steps(hb, [everywhere] as Array[Player], r1 + 2)
	check_eq(hb.alive_count(k1), left_before, "no tile to stand on: no respawn")
	check(hb.stat("spawn_misses") > misses, "a try missed")
	check_eq(hb.waiting.size(), 1, "and it waits for another try")
	var due: int = hb.waiting[0].due
	check(due > hb.clock and due <= hb.clock + Config.CREATURE_SPAWN_RETRY_TICKS, "the next try comes within the retry time")
	var old_ids: Array[int] = []
	for c0: CreatureSim in hb.list:
		old_ids.append(c0.id)
	box.layers[WorldData.Layer.WALL].fill(0)
	box.layers_changed()
	steps(hb, [everywhere] as Array[Player], Config.CREATURE_SPAWN_RETRY_TICKS + 1)
	check_eq(hb.alive_count(k1), left_before + 1, "a tile free again: it comes")
	var came: int = 0
	for c2: CreatureSim in hb.list:
		if not old_ids.has(c2.id):
			came += 1
			check(c2.pos.distance_to(everywhere.sim_position) >= Config.CREATURE_SPAWN_MIN_PLAYER_PX - 1.0, "a respawn comes away from players")
		# M11 creature art review: a creature's clock is the herd's, however late it came (the walk frame and the ring's blink are the same
		# on a session host, whose herd counts host ticks, and a client, which draws by the host tick).
		check_eq(c2.clock, hb.clock, "creature %d: its clock is the herd's (%d), the respawn's too" % [c2.id, hb.clock])
	check_eq(came, 1, "one respawn")
	var late: CreatureSim = hb.spawn(&"hare", Vector2(100, 100))
	check(hb.clock > 0 and late.clock == hb.clock, "a test creature put down late: the herd's clock too (%d)" % hb.clock)
	steps(hb, [everywhere] as Array[Player], 3)
	check_eq(late.clock, hb.clock, "and it steps with the herd")


# --- wander, bolt, rest ---------------------------------------------------------------------------------

func _check_wander() -> void:
	var d: WorldData = open_world()
	var h: Creatures = herd_on(d)
	var c: CreatureSim = h.spawn(&"deer", Vector2(400, 300))
	var moved: bool = false
	var far: float = 0.0
	var fastest: float = 0.0
	var wanders: int = 0
	for t: int in 40000:
		var was: Vector2 = c.pos
		var state: int = c.state
		steps(h, no_players(), 1)
		far = maxf(far, c.pos.distance_to(c.home))
		fastest = maxf(fastest, c.pos.distance_to(was))
		moved = moved or c.pos != was
		if c.state == CreatureSim.State.WANDER and state != CreatureSim.State.WANDER:
			wanders += 1
	check(moved, "it wanders")
	check(wanders >= 40, "again and again (%d walks)" % wanders)
	check(far <= c.num_f("wander_px") + 1.5, "never past its wander radius from home (%.1f of %.0f)" % [far, c.num_f("wander_px")])
	check(far > c.num_f("wander_px") * 0.5, "it does use the room (%.1f)" % far)
	check_between(fastest, 0.1, c.num_f("walk_speed") / 60.0 + 0.01, "at its walking speed")
	check_eq(c.state != CreatureSim.State.FLEE and c.state != CreatureSim.State.REST, true, "nothing alarmed it")


func _check_bolt_and_rest() -> void:
	var d: WorldData = open_world()
	var h: Creatures = herd_on(d)
	var c: CreatureSim = h.spawn(&"hare", Vector2(400, 300))
	var alert: float = c.num_f("alert_px")
	var flee: float = c.num_f("flee_speed") / 60.0
	# A player just outside the radius: nothing. On it: it bolts, straight away.
	var p: Player = player(d, "paladin", c.pos + Vector2(alert + 1.0, 0.0))
	var party: Array[Player] = [p]
	c.state = CreatureSim.State.IDLE
	c.idle_ticks = 100000
	steps(h, party, 3)
	check_eq(c.state, CreatureSim.State.IDLE, "outside the alert radius it stays")
	p.teleport(c.pos + Vector2(alert, 0.0))
	steps(h, party, 1)
	check_eq(c.state, CreatureSim.State.FLEE, "on the radius it bolts")
	check_between(c.pos.x, 400.0 - flee - 0.01, 400.0 - flee + 0.01, "at once, away from the player, at its burst speed")
	check_eq(c.pos.y, 300.0, "straight away")
	check_eq(c.facing, RigData.Dir.WEST, "it looks where it runs")
	check(c.walking, "the walk frames run")
	var start: Vector2 = c.pos
	var burst: int = c.num_i("flee_ticks")
	steps(h, party, burst - 1)
	check_eq(c.state, CreatureSim.State.FLEE, "the burst lasts its time")
	steps(h, party, 1)
	check_eq(c.state, CreatureSim.State.REST, "then it stops")
	check_between(start.distance_to(c.pos), flee * (burst - 1) - 0.5, flee * burst + 0.5, "it ran the burst at its speed")
	var rest_at: Vector2 = c.pos
	# Resting: a player walking up does not move it.
	p.teleport(c.pos + Vector2(10.0, 0.0))
	steps(h, party, c.num_i("rest_ticks") - 1)
	check_eq(c.pos, rest_at, "resting it stands, a player beside it or not")
	check_eq(c.state, CreatureSim.State.REST, "for its whole rest")
	steps(h, party, 2)
	check_eq(c.state, CreatureSim.State.FLEE, "rested, a player beside it sets it off again")
	# A hit while resting moves it at once, away from the attacker.
	var c2: CreatureSim = h.spawn(&"deer", Vector2(200, 300))
	var attacker: Player = player(d, "archer", Vector2(100, 300))
	c2.state = CreatureSim.State.REST
	c2.state_ticks = 0
	h.hit(c2, 1, attacker.get_instance_id())
	check_eq(c2.state, CreatureSim.State.FLEE, "a hit moves a resting one")
	check_eq(c2.flee_from, attacker.sim_position, "from its attacker")
	check_eq(c2.flash_ticks, Config.HIT_FLASH_TICKS, "it flashes")
	steps(h, [] as Array[Player], 1)
	check(c2.pos.x > 200.0, "the far side of the attacker")
	# Down and dead players alarm nobody.
	var c3: CreatureSim = h.spawn(&"hare", Vector2(600, 200))
	c3.idle_ticks = 100000
	var down: Player = player(d, "paladin", c3.pos + Vector2(10.0, 0.0))
	down.take_hit(Config.PLAYER_HP_MAX)
	check(not down.vitals.alive(), "the player is down")
	steps(h, [down] as Array[Player], 5)
	check_eq(c3.state, CreatureSim.State.IDLE, "a downed player alarms nothing")
	# The nearest of two players is the one it runs from.
	var c4: CreatureSim = h.spawn(&"deer", Vector2(300, 100))
	c4.idle_ticks = 100000
	var near: Player = player(d, "paladin", c4.pos + Vector2(20.0, 0.0))
	var far: Player = player(d, "paladin", c4.pos + Vector2(-40.0, 0.0))
	steps(h, [far, near] as Array[Player], 1)
	check(c4.pos.x < 300.0, "away from the nearer player")


## ● the common tier (R11): a walking player falls behind the burst, then catches the creature resting: the bow's reach is the natural
## way, melee the slower one.
## M11 review: a running creature runs from the nearest alarm, not from the first one.
func _check_new_alarm() -> void:
	var d: WorldData = open_world()
	var h: Creatures = herd_on(d)
	var c: CreatureSim = h.spawn(&"hare", Vector2(400, 300))
	var first: Player = player(d, "paladin", c.pos + Vector2(-20.0, 0.0))
	var second: Player = player(d, "paladin", Vector2(1200, 300))
	var party: Array[Player] = [first, second]
	steps(h, party, 2)
	check_eq(c.state, CreatureSim.State.FLEE, "the first alarm bolts it")
	check(c.pos.x > 400.0, "away from it, east")
	first.teleport(Vector2(1200, 800))
	second.teleport(c.pos + Vector2(20.0, 0.0))
	var x: float = c.pos.x
	steps(h, party, 5)
	check_eq(c.flee_from, second.sim_position, "it runs from the nearest now")
	check(c.pos.x < x, "west")


func _check_chase() -> void:
	for kind: StringName in [&"hare", &"deer"]:
		var d: WorldData = open_world(Vector2i(120, 80))
		var h: Creatures = herd_on(d)
		var c: CreatureSim = h.spawn(kind, Vector2(900, 640))
		var alert: float = c.num_f("alert_px")
		var p: Player = player(d, "paladin", c.pos + Vector2(alert - 2.0, 0.0))
		var party: Array[Player] = [p]
		var start_gap: float = p.sim_position.distance_to(c.pos)
		var gap_at_stop: float = -1.0
		var catch_tick: int = -1
		var reach: float = Combat.attack_for(&"sword").reach
		for t: int in 600:
			var d2: Vector2 = c.pos - p.sim_position
			var dir: Vector2i = Vector2i(signi(roundi(d2.x)), signi(roundi(d2.y)))
			p.begin_tick()
			p.step_frame(NetProtocol.InputFrame.new(0, dir), TICK)
			steps(h, party, 1)
			if c.state == CreatureSim.State.REST and gap_at_stop < 0.0:
				gap_at_stop = p.sim_position.distance_to(c.pos)
			if c.state == CreatureSim.State.REST and p.sim_position.distance_to(c.pos) <= reach:
				catch_tick = t
				break
		check(gap_at_stop > start_gap, "%s: the burst beats walking (%.0f -> %.0f)" % [kind, start_gap, gap_at_stop])
		check(catch_tick >= 0, "%s: a walking player catches it while it rests" % kind)
		check(catch_tick > c.num_i("flee_ticks"), "%s: not before the burst ends (%d)" % [kind, catch_tick])


func _check_obstacles() -> void:
	# A wall row between it and open ground: it never crosses, whatever it runs from.
	var d: WorldData = open_world()
	wall(d, Rect2i(20, 10, 1, 40))
	var kinds: Array[Array] = [["built wall", Walls.KIND_STONE], ["closed door", Walls.KIND_DOOR]]
	for row: Array in kinds:
		var label: String = row[0]
		var kind: int = row[1]
		wall(d, Rect2i(20, 10, 1, 40), kind)
		var h: Creatures = herd_on(d)
		var c: CreatureSim = h.spawn(&"hare", Vector2(20 * Config.TILE + 30, 30 * Config.TILE))
		var p: Player = player(d, "paladin", c.pos + Vector2(30.0, 0.0))
		var party: Array[Player] = [p]
		for t: int in c.num_i("flee_ticks") + 10:
			steps(h, party, 1)
			check(c.pos.x > (20 + 1) * Config.TILE, "the %s stops it (tick %d, %.1f)" % [label, t, c.pos.x])
			if c.pos.x <= (20 + 1) * Config.TILE:
				break
		check_eq(c.state, CreatureSim.State.REST, "%s: it stopped after a while, by it" % label)
		var slid: bool = absf(c.pos.y - 30.0 * Config.TILE) > 8.0 or c.pos.x < (20 + 1) * Config.TILE + 16.0
		check(slid, "%s: it ran along it or up to it" % label)
	# An open door is open ground: a wall row with an open door, and it runs north through it.
	var d2: WorldData = open_world()
	wall(d2, Rect2i(0, 20, 80, 1))
	d2.set_value(WorldData.Layer.WALL, Vector2i(30, 20), Walls.pack(Walls.KIND_DOOR_OPEN, 0))
	var h2: Creatures = herd_on(d2)
	var c2: CreatureSim = h2.spawn(&"deer", Vector2(30.5 * Config.TILE, 24 * Config.TILE))
	var p2: Player = player(d2, "paladin", c2.pos + Vector2(0.0, 20.0))
	var side: bool = false
	for t: int in 200:
		steps(h2, [p2] as Array[Player], 1)
		side = side or c2.pos.y < 20 * Config.TILE
	check(side, "it runs through an open door")
	# A blocking fixture (the merchant's kind of tile) and the map's edge.
	var d3: WorldData = open_world(Vector2i(20, 20))
	var h3: Creatures = herd_on(d3)
	var c3: CreatureSim = h3.spawn(&"hare", Vector2(40, 200))
	var p3: Player = player(d3, "paladin", c3.pos + Vector2(30.0, 0.0))
	steps(h3, [p3] as Array[Player], c3.num_i("flee_ticks"))
	check(c3.pos.x >= Config.FEET_HALF_WIDTH, "the map's edge holds it (%.1f)" % c3.pos.x)
	check(Movement.can_stand(d3, c3.pos), "it stands where it may")
	# Cornered: it stands (nothing to do), no error, and it still ends its burst.
	var d4: WorldData = open_world()
	wall(d4, Rect2i(8, 8, 5, 1))
	wall(d4, Rect2i(8, 13, 5, 1))
	wall(d4, Rect2i(8, 9, 1, 4))
	wall(d4, Rect2i(12, 9, 1, 4))
	var h4: Creatures = herd_on(d4)
	var c4: CreatureSim = h4.spawn(&"hare", Vector2(10.5 * Config.TILE, 11 * Config.TILE))
	h4.bolt(c4, c4.pos + Vector2(1.0, 0.0))
	steps(h4, no_players(), c4.num_i("flee_ticks") + 1)
	check_eq(c4.state, CreatureSim.State.REST, "boxed in it ends its burst")
	check(Rect2i(9, 10, 3, 3).has_point(Aim.feet_cell(c4.pos)), "and stays in its box (%s)" % Aim.feet_cell(c4.pos))


func _check_light_and_corruption() -> void:
	# The light: on a generated map, a creature set off toward the altar stops at its edge.
	var d: WorldData = SurfaceGen.generate(1)
	var h: Creatures = herd_on(d)
	var centre: Vector2 = d.altar_center_px()
	var r: float = Config.safe_radius_px()
	var at: Vector2 = centre + Vector2(-(r + 12.0), 0.0)
	var c: CreatureSim = h.spawn(&"deer", at)
	h.bolt(c, at + Vector2(-20.0, 0.0))
	var inside: int = 0
	for t: int in c.num_i("flee_ticks"):
		steps(h, no_players(), 1)
		if in_light(d, c.pos):
			inside += 1
	check_eq(inside, 0, "running at the altar it never enters the light")
	check(c.pos.distance_to(at) > 8.0, "it moved (along the edge or up to it)")
	# A wander never picks a spot in the light: home just outside it.
	var c2: CreatureSim = h.spawn(&"deer", centre + Vector2(0.0, r + 10.0))
	for t: int in 6000:
		steps(h, no_players(), 1)
		if in_light(d, c2.pos):
			inside += 1
	check_eq(inside, 0, "wandering beside the light it stays out")
	# The altar's new light lands on one: it walks out and stays out.
	var moved: WorldData = SurfaceGen.generate(1)
	var hm: Creatures = herd_on(moved)
	var near: Vector2 = moved.altar_center_px() + Vector2(0.0, Config.safe_radius_px() + 30.0)
	var c3: CreatureSim = hm.spawn(&"hare", near)
	var rect: Rect2i = moved.altar_rect
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			moved.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_NONE)
	var to: Rect2i = Rect2i(rect.position + Vector2i(0, 4), rect.size)
	for y2: int in range(to.position.y, to.end.y):
		for x2: int in range(to.position.x, to.end.x):
			moved.set_value(WorldData.Layer.PLACEABLE, Vector2i(x2, y2), WorldData.PLACEABLE_ALTAR)
	moved.refresh_altar_rect()
	check(in_light(moved, c3.pos), "the new light lies on it")
	steps(hm, no_players(), 120)
	check(not in_light(moved, c3.pos), "it walked out of the new light")
	check(not in_light(moved, c3.home), "and home is out of it")
	# The altar carried: no light, it may walk there (the light's rule follows the world).
	# Corruption: never steps on it, on a map with a zone beside it.
	var d2: WorldData = open_world()
	for y3: int in 60:
		for x3: int in range(0, 20):
			d2.set_value(WorldData.Layer.CORRUPTION, Vector2i(x3, y3), 1)
	var h2: Creatures = herd_on(d2)
	var c4: CreatureSim = h2.spawn(&"hare", Vector2(20 * Config.TILE + 20, 300))
	var p4: Player = player(d2, "paladin", c4.pos + Vector2(30.0, 0.0))
	var on_ash: int = 0
	for t: int in 300:
		steps(h2, [p4] as Array[Player], 1)
		if on_corruption(d2, c4.pos):
			on_ash += 1
	check_eq(on_ash, 0, "running at a corruption zone it never steps on it")
	var c5: CreatureSim = h2.spawn(&"deer", Vector2(20 * Config.TILE + 8, 500))
	for t: int in 6000:
		steps(h2, no_players(), 1)
		if on_corruption(d2, c5.pos):
			on_ash += 1
	check_eq(on_ash, 0, "wandering beside it neither")


## An open map with its altar on `rect`.
static func lit_world(rect: Rect2i, size: Vector2i = Vector2i(100, 60)) -> WorldData:
	var d: WorldData = open_world(size)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			d.set_value(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_ALTAR)
	d.refresh_altar_rect()
	return d


## M11 review: the altar's light may cover corruption (Config.ALTAR_LIGHT_MAY_COVER_CORRUPTION), so the way out of a new light can run over
## corrupted ground. A creature never stays where can_walk says no, and it can always run afterwards.
func _check_walk_clear() -> void:
	# A corrupted ring around the rim: the only way out crosses it.
	var d: WorldData = lit_world(Rect2i(46, 29, 3, 3))
	var centre: Vector2 = d.altar_center_px()
	var r: float = Config.safe_radius_px()
	for y: int in d.size.y:
		for x: int in d.size.x:
			var from: float = (Vector2(x + 0.5, y + 0.5) * Config.TILE).distance_to(centre)
			if from >= r - 8.0 and from <= r + 80.0:
				d.set_value(WorldData.Layer.CORRUPTION, Vector2i(x, y), 1)
	var h: Creatures = herd_on(d)
	var c: CreatureSim = h.spawn(&"hare", centre + Vector2(48.0, 4.0))
	check(in_light(d, c.pos), "the new light lies on it")
	steps(h, no_players(), 400)
	check(not in_light(d, c.pos), "it left the light (%s)" % c.describe())
	check(not on_corruption(d, c.pos), "and did not stop on the ring (%s)" % c.describe())
	check(h.can_walk(c.pos), "it stands where it may")
	check(h.can_walk(c.home), "and so does its home")
	var at: Vector2 = c.pos
	h.hit(c, 1, 0)
	steps(h, no_players(), 30)
	check(c.pos.distance_to(at) > 30.0, "a hit bolts it (%.1f px)" % c.pos.distance_to(at))
	var stepped_on: int = 0
	for t: int in 1200:
		steps(h, no_players(), 1)
		if on_corruption(d, c.pos) or in_light(d, c.pos):
			stepped_on += 1
	check_eq(stepped_on, 0, "and from then on the rules hold")
	# Corruption past the rim on one side, as far as the eye sees: it goes out by the clean side and never touches it.
	var d2: WorldData = lit_world(Rect2i(46, 29, 3, 3))
	var rim: int = ceili((centre.x + r) / Config.TILE)
	for y2: int in d2.size.y:
		for x2: int in range(rim, d2.size.x):
			d2.set_value(WorldData.Layer.CORRUPTION, Vector2i(x2, y2), 1)
	var h2: Creatures = herd_on(d2)
	var c2: CreatureSim = h2.spawn(&"hare", centre + Vector2(r - 8.0, 0.0))
	var on_ash: int = 0
	for t2: int in 300:
		steps(h2, no_players(), 1)
		if on_corruption(d2, c2.pos):
			on_ash += 1
	check_eq(on_ash, 0, "corruption on one side: out by the clean side, not a step on it")
	check(h2.can_walk(c2.pos), "and out of the light (%s)" % c2.describe())
	# On corruption with no light at all (the altar carried): it walks off too.
	var d3: WorldData = open_world()
	for y3: int in range(20, 30):
		for x3: int in range(30, 40):
			d3.set_value(WorldData.Layer.CORRUPTION, Vector2i(x3, y3), 1)
	var h3: Creatures = herd_on(d3)
	var c3: CreatureSim = h3.spawn(&"deer", Vector2(35 * Config.TILE, 25 * Config.TILE))
	check(not h3.can_walk(c3.pos), "it starts on corrupted ground")
	steps(h3, no_players(), 200)
	check(h3.can_walk(c3.pos), "with no light it walks off it too (%s)" % c3.describe())
	# Standing outside the light, it does not take the way through it, even when that is the only clean ground in reach.
	var d4: WorldData = lit_world(Rect2i(46, 29, 3, 3))
	for y4: int in d4.size.y:
		for x4: int in d4.size.x:
			var west_of_it: bool = float(x4 + 1) * Config.TILE < centre.x - r - 16.0
			if not west_of_it and (Vector2(x4 + 0.5, y4 + 0.5) * Config.TILE).distance_to(centre) > r - 8.0:
				d4.set_value(WorldData.Layer.CORRUPTION, Vector2i(x4, y4), 1)
	var h4: Creatures = herd_on(d4)
	var c4: CreatureSim = h4.spawn(&"hare", centre + Vector2(103.0, 64.0))
	check(not in_light(d4, c4.pos) and on_corruption(d4, c4.pos), "it starts on the corruption just outside the rim")
	var lit: int = 0
	for t4: int in 300:
		steps(h4, no_players(), 1)
		if in_light(d4, c4.pos):
			lit += 1
	check_eq(lit, 0, "its way never runs through the light, though clean ground lies straight across it")
	# Clean ground nearest behind a wall is no way out: it goes the longer way round the other side.
	var d5: WorldData = open_world()
	for y5: int in d5.size.y:
		for x5: int in range(30, 37):
			d5.set_value(WorldData.Layer.CORRUPTION, Vector2i(x5, y5), 1)
	wall(d5, Rect2i(37, 0, 1, d5.size.y))
	var h5: Creatures = herd_on(d5)
	var c5: CreatureSim = h5.spawn(&"hare", feet_at(Vector2i(35, 25)))
	steps(h5, no_players(), 120)
	check(h5.can_walk(c5.pos) and c5.pos.x < 30.0 * Config.TILE, "the wall's side is no way (%s)" % c5.describe())


## A long run on generated worlds: a player keeps appearing beside creatures, so they bolt in every direction, through a world of
## trees, the altar, the entrance and the corruption zones.
func _check_long_chase() -> void:
	for s: int in [1, 5]:
		var d: WorldData = SurfaceGen.generate(s)
		var h: Creatures = herd_on(d, s, true)
		var p: Player = player(d, "paladin", d.altar_center_px())
		var party: Array[Player] = [p]
		var bad: int = 0
		var bolts: int = 0
		for t: int in 3000:
			if t % 45 == 0 and not h.list.is_empty():
				var c: CreatureSim = h.list[(t / 45) % h.list.size()]
				var a: float = float(t) * 0.7
				p.teleport(c.pos + Vector2.from_angle(a) * 24.0)
			steps(h, party, 1)
			for c2: CreatureSim in h.list:
				if in_light(d, c2.pos) or on_corruption(d, c2.pos) or not Movement.can_stand(d, c2.pos):
					bad += 1
			bolts = h.stat("bolts")
		check_eq(bad, 0, "seed %d: 50 s of bolting: never in the light, on corruption or in anything" % s)
		check(bolts >= 20, "seed %d: they did bolt (%d)" % [s, bolts])


# --- status ---------------------------------------------------------------------------------------------

func _check_status() -> void:
	var d: WorldData = open_world()
	var h: Creatures = herd_on(d)
	# A stun holds it still for its time (and a second keeps the longer), then it goes on.
	var c: CreatureSim = h.spawn(&"deer", Vector2(400, 300))
	var from: Vector2 = c.pos + Vector2(10.0, 0.0)
	h.bolt(c, from)
	h.stun(c, 30)
	h.stun(c, 10)
	check_eq(c.stun_ticks, 30, "the longer stun is kept")
	var at: Vector2 = c.pos
	steps(h, no_players(), 30)
	check_eq(c.pos, at, "stunned it stands")
	check(c.stunned() == false, "for exactly its time")
	steps(h, no_players(), 1)
	check(c.pos != at, "then it runs")
	check_eq(c.state, CreatureSim.State.FLEE, "the burst waited for the stun")
	# A slow cuts its speed and ends; the stronger is kept.
	var c2: CreatureSim = h.spawn(&"hare", Vector2(200, 100))
	h.slow(c2, 40, 60)
	h.slow(c2, 20, 100)
	check_eq(c2.slow_pct, 40, "the stronger slow")
	check_eq(c2.slow_ticks, 100, "the longer time")
	h.bolt(c2, c2.pos + Vector2(10.0, 0.0))
	var x0: float = c2.pos.x
	steps(h, no_players(), 1)
	check_between(x0 - c2.pos.x, c2.num_f("flee_speed") * 0.6 / 60.0 - 0.01, c2.num_f("flee_speed") * 0.6 / 60.0 + 0.01, "slowed by its percent")
	check(c2.slowed(), "slowed")
	steps(h, no_players(), 100)
	check(not c2.slowed() and c2.slow_pct == 0, "the slow runs out")
	# A push moves it and stops at a wall.
	var d2: WorldData = open_world()
	wall(d2, Rect2i(30, 20, 1, 3))
	var h2: Creatures = herd_on(d2)
	var c3: CreatureSim = h2.spawn(&"hare", Vector2(30 * Config.TILE - 20, 21 * Config.TILE + 8))
	h2.push(c3, Vector2.RIGHT, 8.0)
	check_eq(c3.pos.x, 30.0 * Config.TILE - 12.0, "pushed its px")
	h2.push(c3, Vector2.RIGHT, 40.0)
	check_eq(c3.pos.x, 30.0 * Config.TILE - Config.FEET_HALF_WIDTH, "a wall stops the push flush")
	# Poison ticks like a heretic's, the longer and larger kept, and it ends.
	var c4: CreatureSim = h.spawn(&"deer", Vector2(600, 300))
	check(h.poison(c4, 2, 90, 0), "poisoned")
	check(h.poison(c4, 1, 30, 0), "a weaker one keeps the stronger")
	check_eq(c4.poison_damage, 2, "the larger damage")
	check_eq(c4.poison_ticks, 90, "the longer time")
	check(c4.poisoned(), "shows poisoned")
	steps(h, no_players(), Config.POISON_INTERVAL_TICKS - 1)
	check_eq(c4.hp, c4.hp_max(), "the first tick an interval later")
	steps(h, no_players(), 1)
	check_eq(c4.hp, c4.hp_max() - 2, "two")
	steps(h, no_players(), 60)
	check_eq(c4.hp, c4.hp_max() - 6, "every interval for its time")
	check(not c4.poisoned(), "and it ended")
	check(not h.poison(CreatureSim.new(), 0, 0, 0), "nothing to poison with")
	# Killed by poison beside a player: a corpse does not run (M11 review).
	var c5: CreatureSim = h.spawn(&"deer", Vector2(700, 300))
	var near: Player = player(d, "paladin", c5.pos + Vector2(20.0, 0.0))
	c5.hp = 1
	h.poison(c5, 2, 90, 0)
	c5.poison_timer = 1
	var spot: Vector2 = c5.pos
	steps(h, [near] as Array[Player], 1)
	check(not c5.alive(), "the poison killed it")
	check_eq(c5.pos, spot, "it lies where it died")


## M11 review: ids wrap at the wire's u16 and never meet a creature that still has one (a batch naming an id twice is refused whole).
func _check_ids() -> void:
	var h: Creatures = herd_on(open_world())
	var first: CreatureSim = h.spawn(&"hare", Vector2(200, 200))
	var second: CreatureSim = h.spawn(&"hare", Vector2(240, 200))
	check_eq([first.id, second.id], [1, 2], "from 1")
	h.next_id = NetProtocol.CREATURE_ID_MAX
	var last: CreatureSim = h.spawn(&"hare", Vector2(280, 200))
	check_eq(last.id, NetProtocol.CREATURE_ID_MAX, "up to the wire's largest")
	var wrapped: CreatureSim = h.spawn(&"hare", Vector2(320, 200))
	check_eq(wrapped.id, 3, "then round, past the two still alive")
	check_eq(h.next_id, 4, "and on from there")
	h.hit(first, first.hp, 0)
	h.next_id = 1
	check_eq(h.spawn(&"hare", Vector2(360, 200)).id, 4, "a corpse still has its id")
	steps(h, no_players(), Config.CREATURE_CORPSE_TICKS)
	check_eq(h.by_id(1), null, "gone")
	h.next_id = 1
	check_eq(h.spawn(&"hare", Vector2(400, 200)).id, 1, "then the id is free again")


# --- determinism ----------------------------------------------------------------------------------------

## The herd's digest after `ticks` with a fixed walker: positions, HP, ids and the stream's state.
func herd_digest(world_seed: int, ticks: int) -> String:
	var d: WorldData = SurfaceGen.generate(world_seed)
	var h: Creatures = herd_on(d, world_seed, true)
	var node: Player = player(d, "paladin", d.altar_center_px() + Vector2(0.0, 48.0))
	var party: Array[Player] = [node]
	var text: String = ""
	for t: int in ticks:
		if t % 200 == 0 and not h.list.is_empty():
			node.teleport(h.list[(t / 200) % h.list.size()].pos + Vector2(20.0, 0.0))
		steps(h, party, 1)
		if t % 240 == 0:
			for c: CreatureSim in h.list:
				text += "%d:%s:%d,%d:%d;" % [c.id, c.kind, roundi(c.pos.x * 16.0), roundi(c.pos.y * 16.0), c.state]
	return "%s/%d/%s" % [text.md5_text().left(12), h.next_id, str(h.rng.state)]


func _check_determinism() -> void:
	var a: String = herd_digest(1, 4000)
	var b: String = herd_digest(1, 4000)
	check_eq(a, b, "the same seed, the same creatures, the same paths")
	check_ne(herd_digest(2, 4000), a, "another seed, others")
	var s1: Creatures = herd_on(SurfaceGen.generate(1), 1, true)
	var s2: Creatures = herd_on(SurfaceGen.generate(1), 1, true)
	check_eq(s1.list.size(), s2.list.size(), "as many")
	for i: int in s1.list.size():
		check_eq([s1.list[i].kind, s1.list[i].pos], [s2.list[i].kind, s2.list[i].pos], "creature %d in the same place" % i)
	# Its stream is its own: another stream's use does not move it, and it moves no other.
	var world: WorldData = SurfaceGen.generate(1)
	var h3: Creatures = herd_on(world, 1, true)
	var hw: int = h3.rng.state
	var arena: Arena = Arena.new()
	arena.setup(world, 1)
	arena.rng.randi()
	check_eq(h3.rng.state, hw, "the arena's random numbers leave the herd's stream alone")
	var state: int = arena.rng.state
	h3.rng.randi()
	check_eq(arena.rng.state, state, "and the other way")
	check_ne(h3.rng.seed, arena.rng.seed, "its seed is not the arena's")
	check_eq(h3.rng.seed, herd_on(SurfaceGen.generate(1), 1).rng.seed, "and it comes from the world seed alone")
	check_ne(h3.rng.seed, herd_on(SurfaceGen.generate(2), 2).rng.seed, "another world, another stream")


## The heretic digest (scratch baseline, written the same way on main before M11).
func heretic_digest(world_seed: int, map_id: int, ticks: int, with_herd: bool) -> String:
	var data: WorldData = SurfaceGen.generate(world_seed)
	if map_id == Config.MAP_DUNGEON:
		data = DungeonGen.generate(world_seed)
	var a: Arena = Arena.new()
	a.setup(data, world_seed)
	if with_herd and map_id == Config.MAP_SURFACE:
		a.herd = herd_on(data, world_seed, true)
	var ps: Array[Player] = []
	var p: Player = player(data, "paladin", data.altar_center_px() + Vector2(0.0, 48.0) if map_id == Config.MAP_SURFACE else DungeonGen.arrival_point(data))
	ps.append(p)
	var text: String = ""
	for t: int in ticks:
		a.step(ps)
		if a.herd != null:
			# The herd runs beside it and takes hits, so a kill and a respawn are in the run too.
			for e: EditLog.WorldEdit in a.herd.step(ps):
				EditLog.apply_to_data(data, e)
			if t % 300 == 0 and a.herd.alive_count() > 0:
				for c: CreatureSim in a.herd.list:
					if c.alive():
						a.hit_creature(c, 1000, p.get_instance_id())
						break
		if t % 240 == 0:
			for h: HereticSim in a.heretics:
				text += "%d:%d,%d;" % [h.id, roundi(h.pos.x * 16.0), roundi(h.pos.y * 16.0)]
	return "%s/%d/%d/%s" % [text.md5_text().left(12), a.next_id, a.stat("spawned"), str(a.rng.state)]


func _check_streams_unchanged() -> void:
	for s: int in GOLDEN_SURFACE:
		check_eq(heretic_digest(s, Config.MAP_SURFACE, 12000, false), GOLDEN_SURFACE[s], "seed %d: the surface's heretics as on main before M11" % s)
		check_eq(heretic_digest(s, Config.MAP_SURFACE, 12000, true), GOLDEN_SURFACE[s], "seed %d: and with a herd hunted beside them" % s)
		check_eq(heretic_digest(s, Config.MAP_DUNGEON, 12000, false), GOLDEN_DUNGEON[s], "seed %d: the dungeon's heretics as on main before M11" % s)
	var p: Array[String] = []
	for s2: int in [1, 2, 7]:
		for n: int in [1, 2, 3]:
			p.append(Prayer.keys_of(Prayer.directions_for(Prayer.seed_for(s2, n))))
	check_eq(",".join(p), GOLDEN_PRAYERS, "the prayers' directions as on main before M11")
	# No world edit: creatures live and bolt for a minute and the world hashes as generated.
	var d: WorldData = SurfaceGen.generate(1)
	var h: Creatures = herd_on(d, 1, true)
	var q: Player = player(d, "paladin", d.altar_center_px())
	for t: int in 3600:
		if t % 120 == 0:
			q.teleport(h.list[(t / 120) % h.list.size()].pos + Vector2(20.0, 0.0))
		steps(h, [q] as Array[Player], 1)
	check_eq(_hash_without_zone(d), SurfaceGen.GOLDEN_HASH, "the world's hash is the generated one after a minute of creatures")


# --- heretics and creatures ignore each other ---------------------------------------------------------------

func _check_ignored_by_heretics() -> void:
	var d: WorldData = open_world()
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	a.threat_on = true
	a.herd = herd_on(d)
	var c: CreatureSim = a.herd.spawn(&"deer", Vector2(400, 300))
	c.idle_ticks = 1000000
	var h: HereticSim = a.spawn_heretic(Vector2(410, 300))
	var nobody: Array[Player] = []
	for t: int in 300:
		a.step(nobody)
		a.herd.step(nobody)
	check_eq(h.state, HereticSim.State.IDLE, "a heretic beside a creature stands: it is no target")
	check_eq(h.target_id, 0, "no target")
	check_eq(a.stat("attacks"), 0, "and no attack")
	check_eq(c.state, CreatureSim.State.IDLE, "the creature beside a heretic stands too")
	check_eq(c.pos, Vector2(400, 300), "unmoved")
	check_eq(c.hp, c.hp_max(), "unhurt")
	# A knife swung at a player through it hurts it not.
	var p: Player = player(d, "paladin", Vector2(440, 300))
	var party: Array[Player] = [p]
	h.pos = Vector2(425, 300)
	h.home = h.pos
	c.pos = Vector2(435, 300)
	for t: int in 120:
		a.step(party)
		if a.stat("knife_swings") > 0:
			break
	check(a.stat("knife_swings") > 0, "the knife swung")
	check_eq(c.hp, c.hp_max(), "it never touches the creature")
	# Threat: hits on a creature and a taunt among creatures touch no table.
	var h2: HereticSim = a.spawn_heretic(Vector2(300, 400))
	a.add_threat(h2, p.get_instance_id(), 7)
	a.hit_creature(c, 1, p.get_instance_id())
	check_eq(h2.threat_of(p.get_instance_id()), 7, "a hit on a creature adds no threat anywhere")
	var tame: CreatureSim = a.herd.spawn(&"hare", p.sim_position + Vector2(10.0, 0.0))
	tame.idle_ticks = 1000000
	var hp_was: int = tame.hp
	a.taunt(p, 64.0, 60)
	check_eq(tame.hp, hp_was, "and does nothing to a creature")
	check_eq(tame.state, CreatureSim.State.IDLE, "not even a start")


# --- the picture ----------------------------------------------------------------------------------------

func _check_view() -> void:
	var c: CreatureSim = CreatureSim.new()
	c.kind = &"deer"
	c.id = 3
	c.hp = c.hp_max()
	c.pos = Vector2(100.4, 200.6)
	var v: CreatureView = CreatureView.new()
	_nodes.append(v)
	var cell: Vector2i = SHEET_CELLS[&"deer"]
	var rows: Dictionary[int, int] = {RigData.Dir.SOUTH: 0, RigData.Dir.EAST: 1, RigData.Dir.NORTH: 2, RigData.Dir.WEST: 1}
	for dir: int in rows:
		c.facing = dir
		v.show_sim(c)
		var name_of: String = RigData.DIR_NAMES[dir]
		check_eq(v.row, rows[dir], "%s: its sheet row" % name_of)
		check_eq(v.position, Vector2(100, 201), "%s: on whole pixels at the feet" % name_of)
		check_eq(v.rig.scale.x, -1.0 if dir == RigData.Dir.WEST else 1.0, "%s: west = east mirrored" % name_of)
		check_eq(v.frame, CreatureSim.STAND, "%s: standing" % name_of)
		check(v.body.texture == CreatureView.ROTATIONS[&"deer"], "%s: standing, the rotations sheet" % name_of)
		check(v.body.region_enabled, "%s: a cell of the sheet" % name_of)
		check_eq(v.body.region_rect, Rect2(rows[dir] * cell.x, 0, cell.x, cell.y), "%s: its standing cell (west: the east one)" % name_of)
		check_eq(v.body.position, Vector2(-cell.x / 2, -cell.y), "%s: bottom middle on the feet" % name_of)
		check(not v.body.centered, "%s: the offset is the cell's top-left (not centred)" % name_of)
		check(not v.body.flip_v, "%s: right way up" % name_of)
	c.facing = RigData.Dir.EAST
	check_eq(v.body.light_mask, Config.LIGHT_LAYER_ACTORS, "the actors' hard light, like a heretic")
	check(not v.bar.visible, "full HP: no bar")
	check_eq(v.body.modulate, Color.WHITE, "no flash")
	c.hp = 15
	c.flash_ticks = 2
	v.show_sim(c)
	check(v.bar.visible, "hurt: the bar")
	check_eq(v.hp_ratio, 0.5, "half")
	check_eq(v.body.modulate, Player.HIT_FLASH, "the heretic's flash")
	c.flash_ticks = 0
	# The walk: the six-frame cycle of the walk sheet, a frame every WALK_FRAME_TICKS, looping; no bob (the sheet walks).
	c.walking = true
	c.state = CreatureSim.State.WANDER
	for k: int in 13:
		c.clock = CreatureSim.WALK_FRAME_TICKS * k
		v.show_sim(c)
		check_eq(v.frame, k % 6, "walking, tick %d: frame %d" % [c.clock, k % 6])
		check(v.body.texture == CreatureView.WALKS[&"deer"], "walking: the walk sheet")
		check_eq(v.body.region_rect, Rect2((k % 6) * cell.x, cell.y, cell.x, cell.y), "walking east, frame %d: its cell" % (k % 6))
		check_eq(v.body.position, Vector2(-cell.x / 2, -cell.y), "walking: bottom middle on the feet, no bob")
	c.clock = CreatureSim.WALK_FRAME_TICKS - 1
	v.show_sim(c)
	check_eq(v.frame, 0, "a frame lasts WALK_FRAME_TICKS")
	# Fleeing: the same cycle, a frame every CREATURE_FLEE_FRAME_TICKS.
	check(Config.CREATURE_FLEE_FRAME_TICKS < CreatureSim.WALK_FRAME_TICKS, "it steps faster fleeing")
	c.state = CreatureSim.State.FLEE
	for k2: int in 7:
		c.clock = Config.CREATURE_FLEE_FRAME_TICKS * k2
		v.show_sim(c)
		check_eq(v.frame, k2 % 6, "fleeing, tick %d: frame %d" % [c.clock, k2 % 6])
	c.clock = Config.CREATURE_FLEE_FRAME_TICKS - 1
	v.show_sim(c)
	check_eq(v.frame, 0, "a fleeing frame lasts CREATURE_FLEE_FRAME_TICKS")
	# A hit makes it bolt at once, so the flash is mostly seen on the walk sheet.
	c.flash_ticks = 2
	c.clock = Config.CREATURE_FLEE_FRAME_TICKS * 3
	v.show_sim(c)
	check(v.body.texture == CreatureView.WALKS[&"deer"] and v.body.modulate == Player.HIT_FLASH, "fleeing: the flash on the walk frame too")
	c.flash_ticks = 0
	v.show_sim(c)
	check_eq(v.body.modulate, Color.WHITE, "then no flash")
	# Walking west: the east row mirrored; north: its own row.
	c.state = CreatureSim.State.WANDER
	c.clock = CreatureSim.WALK_FRAME_TICKS * 2
	c.facing = RigData.Dir.WEST
	v.show_sim(c)
	check(v.rig.scale.x == -1.0 and v.body.region_rect == Rect2(2 * cell.x, cell.y, cell.x, cell.y), "walking west: the east frame mirrored")
	c.facing = RigData.Dir.NORTH
	v.show_sim(c)
	check(v.rig.scale.x == 1.0 and v.body.region_rect == Rect2(2 * cell.x, 2 * cell.y, cell.x, cell.y), "walking north: its row")
	# A stop: the standing picture again.
	c.walking = false
	c.facing = RigData.Dir.EAST
	v.show_sim(c)
	check(v.frame == CreatureSim.STAND and v.body.texture == CreatureView.ROTATIONS[&"deer"], "a stop: the standing picture")
	# The marks.
	c.poison_ticks = 10
	c.stun_ticks = 10
	c.slow_ticks = 10
	c.slow_pct = 10
	v.show_sim(c)
	check_eq(v.marks.shown, [EffectMarks.Kind.POISON, EffectMarks.Kind.STUN, EffectMarks.Kind.SLOW] as Array[int], "its marks")
	check(v.marks.position.y + EffectMarks.MARK_Y < -CreatureView.height_of(&"deer"), "above its picture")
	check(v.marks.position.y + EffectMarks.MARK_Y + EffectMarks.SIZE <= v._bar_top, "above its bar")
	check_eq(v.marks.position.y + EffectMarks.MARK_Y + EffectMarks.SIZE, float(v._bar_top - CreatureView.MARK_GAP), "MARK_GAP px over its bar")
	check(v._bar_top - (v.marks.position.y + EffectMarks.MARK_Y + EffectMarks.SIZE) >= 2.0, "clear rows between its marks and its bar (they never touch)")
	c.refused_ticks = 5
	v.show_sim(c)
	check(v.marks.shown.has(EffectMarks.Kind.REFUSED), "a refused blow: its cross too")
	# (The poison, the stun, the slow and the refused cross stay on into its death below: a corpse shows none of them.)
	# The bar sits over every picture of every kind (each cell measured here from the PNG), BAR_GAP px over the tallest.
	for k3: StringName in SHEET_CELLS:
		var s3: Vector2i = SHEET_CELLS[k3]
		var hurt: CreatureSim = CreatureSim.new()
		hurt.kind = k3
		hurt.hp = 1
		v.show_sim(hurt)
		var bar_bottom: int = v._bar_top + CreatureView.BAR_HEIGHT + 1
		var highest: int = 0
		for img: Image in _cells_of(k3):
			highest = mini(highest, -s3.y + _first_row(img))
		check(v.bar.visible, "%s hurt: its bar" % k3)
		check_eq(bar_bottom, highest - 1 - CreatureView.BAR_GAP, "%s: the bar's bottom row %d px over its tallest picture's top" % [k3, CreatureView.BAR_GAP])
	# Dead: the south standing picture on its side (the head east; west mirrored), its lowest row on the feet row; no bar, no marks.
	c.state = CreatureSim.State.DEAD
	c.hp = 0
	c.walking = false
	var lying: Image = CreatureView.corpse_image(&"deer")
	var south_box: Rect2i = _cells_of(&"deer")[0].get_used_rect()
	check_eq(lying.get_size(), Vector2i(south_box.size.y, south_box.size.x), "the deer's corpse: its south picture lying (25 x 14)")
	for dir2: int in rows:
		c.facing = dir2
		v.show_sim(c)
		var dn: String = RigData.DIR_NAMES[dir2]
		check(v.body.texture == CreatureView.corpse_texture(&"deer") and not v.body.region_enabled, "dead %s: the corpse picture" % dn)
		check_eq(v.position + v.body.position, Vector2(100, 201) + Vector2(-lying.get_width() / 2, -lying.get_height()),
			"dead %s: bottom middle on the feet (its last row on the feet row)" % dn)
		# Its node sorts past its kill's drops (ItemView: on the feet tile's bottom edge, 13 * 16 here), so it lies over them.
		check_eq(v.position, Vector2(100, 13 * Config.TILE + CreatureView.CORPSE_SORT_PX), "dead %s: its node 1 px under its tile's bottom edge" % dn)
		check_eq(v.rig.scale.x, -1.0 if dir2 == RigData.Dir.WEST else 1.0, "dead %s: the head west when it faced west" % dn)
		check(not v.body.flip_v, "dead %s: not upside down" % dn)
	check(not v.bar.visible, "no bar")
	check(c.poison_ticks > 0 and c.stun_ticks > 0 and c.slow_ticks > 0 and c.slow_pct > 0 and c.refused_ticks > 0,
		"it died poisoned, stunned, slowed and with a refused blow showing")
	check(v.marks.shown.is_empty(), "no marks (not one of them over a corpse)")
	c.poison_ticks = 0
	c.stun_ticks = 0
	c.slow_ticks = 0
	c.slow_pct = 0
	c.refused_ticks = 0
	c.state = CreatureSim.State.IDLE
	c.hp = c.hp_max()
	c.facing = RigData.Dir.EAST
	v.show_sim(c)
	check(v.body.region_enabled and v.body.texture == CreatureView.ROTATIONS[&"deer"] and v.body.position == Vector2(-cell.x / 2, -cell.y),
		"alive again: the standing cell")
	check_eq(v.position, Vector2(100, 201), "alive again: the node back on the feet")
	# CombatView keeps one node per creature, under the entities, and frees it with the creature.
	var d: WorldData = open_world()
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	a.herd = herd_on(d)
	var ent: Node2D = Node2D.new()
	add_node(ent)
	var view: CombatView = CombatView.new()
	add_node(view)
	view.setup(a, ent)
	var hare: CreatureSim = a.herd.spawn(&"hare", Vector2(200, 200))
	a.herd.spawn(&"deer", Vector2(240, 200))
	view.sync_creatures()
	check_eq(view.creatures.size(), 2, "a node per creature")
	check_eq(ent.get_child_count(), 2, "under the entities")
	view.sync()
	check_eq(view.creatures.size(), 2, "sync keeps them")
	a.herd.hit(hare, 1000, 0)
	var drop_row: int = a.herd.kills[a.herd.kills.size() - 1].at.y
	a.herd.step([] as Array[Player])
	view.sync_creatures()
	check_eq(view.creatures.size(), 2, "the corpse lies on")
	check(view.creatures[hare.id].position.y > (drop_row + 1) * Config.TILE,
		"the corpse sorts past its kill's drops (ItemView: on the drop tile's bottom edge), so it lies over them")
	for t: int in Config.CREATURE_CORPSE_TICKS:
		a.herd.step([] as Array[Player])
	view.sync_creatures()
	check_eq(view.creatures.size(), 1, "then its node goes")
	# perf [2]: a hidden map's herd is not shown; the catch-up before it shows draws it as it is then.
	ent.visible = false
	var hidden_one: CreatureSim = a.herd.spawn(&"hare", Vector2(260, 200))
	view.sync_creatures()
	check(not view.creatures.has(hidden_one.id) and view.stale(), "perf [2]: hidden: nothing drawn, the view knows it is behind")
	view.catch_up()
	ent.visible = true
	check(view.creatures.has(hidden_one.id) and not view.stale(), "perf [2]: caught up before it shows")
	view.clear()
	check(view.creatures.is_empty(), "clear frees them")
	# perf [2]: shown once a tick (the herd's owner), the hit pause shakes as it did when every tick showed it twice.
	var twice: CreatureView = CreatureView.new()
	var once: CreatureView = CreatureView.new()
	add_node(twice)
	add_node(once)
	var deer: CreatureSim = a.herd.spawn(&"deer", Vector2(300, 200))
	twice.show_sim(deer)
	once.show_sim(deer, true)
	twice._hitstop = Config.HITSTOP_TICKS + 1
	once._hitstop = Config.HITSTOP_TICKS + 1
	var shook: Array[Vector2] = []
	var shook_once: Array[Vector2] = []
	for t: int in Config.HITSTOP_TICKS + 3:
		twice.show_sim(deer)
		twice.show_sim(deer)
		once.show_sim(deer, true)
		shook.append(twice.rig.position)
		shook_once.append(once.rig.position)
	check_eq(shook_once, shook, "perf [2]: one show a tick shakes as two did")
	check(shook[0] != Vector2.ZERO, "and it does shake")
	twice.free()
	once.free()
	# perf [5]: a view that skips a show when nothing it draws changed looks, tick for tick of a herd that walks, flees, is hit, poisoned,
	# stunned and dies, like one that sets everything every show (its kept state forgotten first).
	var d5: WorldData = open_world()
	var herd5: Creatures = herd_on(d5)
	var sims: Array[CreatureSim] = []
	for k5: StringName in [&"hare", &"deer", &"lamp_fox", &"silver_stag", &"ash_owl"]:
		sims.append(herd5.spawn(k5, Vector2(200 + sims.size() * 60, 300)))
	var kept5: Dictionary[int, CreatureView] = {}
	var full5: Dictionary[int, CreatureView] = {}
	var skipped5: int = 0
	var shows5: int = 0
	var wrong5: int = 0
	for t: int in 900:
		if t % 50 == 0:
			var c5: CreatureSim = sims[(t / 50) % sims.size()]
			if c5.alive():
				herd5.hit(c5, 1, 0)
				c5.poison_ticks = 40 if t % 100 == 0 else 0
				c5.stun_ticks = 25 if t % 150 == 0 else c5.stun_ticks
		if t == 600:
			herd5.hit(sims[0], 1000, 0)
		herd5.step([] as Array[Player])
		for c6: CreatureSim in herd5.list:
			if not kept5.has(c6.id):
				kept5[c6.id] = CreatureView.new()
				full5[c6.id] = CreatureView.new()
			var kv: CreatureView = kept5[c6.id]
			var fv: CreatureView = full5[c6.id]
			var key_was: int = kv._shown_key
			kv.show_sim(c6, true)
			fv._shown_key = -1
			fv.show_sim(c6, true)
			shows5 += 1
			if kv._shown_key == key_was:
				skipped5 += 1
			if _picture(kv) != _picture(fv) and wrong5 < 3:
				wrong5 += 1
				fail("perf [5] tick %d %s: kept %s, full %s" % [t, c6.kind, _picture(kv), _picture(fv)])
	check(skipped5 > 0 and skipped5 < shows5, "perf [5]: some shows skipped (%d of %d), not all" % [skipped5, shows5])
	for n5: CreatureView in kept5.values() + full5.values():
		n5.free()
	# A mirror and a session's arena have no herd: sync does nothing.
	var bare: Arena = Arena.new()
	bare.setup(d, 1)
	check_eq(bare.herd, null, "an arena has no herd by itself (a session's: M11c)")
	check(bare.hunted().is_empty(), "so no attack path meets a creature")
	var mirror: Arena = Arena.mirror(d)
	check_eq(mirror.herd, null, "nor has a mirror")


## perf [5]: what a creature's view draws.
static func _picture(n: CreatureView) -> Array:
	return [n.position, n.body.texture, n.body.region_enabled, n.body.region_rect, n.body.position, n.body.modulate, n.rig.scale, n.glow.visible,
		n.glow.texture, n.glow.region_rect, n.glow.position, n.glow.modulate, n.bar.visible, n.hp_ratio, n._bar_top, n.marks.shown,
		n.marks.position, n.halo.visible, n.glow_phase, n.rope_to, n.row, n.frame, n.running, n.idle_frame, n.kind]
