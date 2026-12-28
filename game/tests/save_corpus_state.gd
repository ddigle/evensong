extends RefCounted
## Save corpus (tests/fixtures/saves/<version>/, test_save_corpus.gd, tools/save-corpus): what an open world and character hold that a later
## build must give back, as JSON values. The maker copies this file into the build of each commit that shipped a save format and writes it
## next to the files it saved (<commit>_expect.json); the test reads the same from the current build after loading them. So it names only
## what every build since M13 has, and reaches what came later (2-2 the colours, 2-3 the clock, the spread, the second dungeon, the saint)
## by name through Object.get / get_script_constant_map (null in a build without it).

## The layers a touched cell is described by (WorldData.Layer since M7-rf: floor, wall, ore, vegetation, corruption, placeable, floor
## piece); the placeable by its name (WorldData.PLACEABLE_NAMES), the rest by value.
const LAYERS: int = 7
const PLACEABLE_LAYER: int = 5


## `cells`: [map, x, y] the session touched (built, placed, mined, tilled, planted, purified, chopped).
static func describe(main: Main, cells: Array) -> Dictionary:
	var out: Dictionary = {}
	var p: Player = main.player
	out["class"] = p.class_id()
	var rig: Object = p.get("character")
	out["hair"] = rig.get("hair_color") if rig != null else null  # 2-2 (null before it)
	out["outfit"] = rig.get("outfit_color") if rig != null else null
	out["slots"] = stacks(p.inventory.slots)
	out["armor"] = stack(p.inventory.armor)
	# format-29: every piece with a rune, a second element or tempered uses, where it is (the bag, the worn armour, a chest). Its own key, so the
	# rows above stay what every build since M13 wrote; null in a build whose stacks have no such cells.
	out["marked"] = null
	if has_marks():
		var marked_rows: Array = []
		var worn: Array[ItemStack] = [p.inventory.armor]
		marked_rows.append_array(marked("bag", p.inventory.slots))
		marked_rows.append_array(marked("armor", worn))
		for m: int in main.worlds:
			var d: WorldData = main.worlds[m].data
			for c: Vector2i in d.held_chests():
				marked_rows.append_array(marked("chest %d %d,%d" % [m, c.x, c.y], d.chest_at(c).slots))
		out["marked"] = marked_rows
	out["selected"] = p.inventory.selected
	var seen: Array = []
	for id: StringName in p.inventory.seen:
		seen.append(String(id))
	seen.sort()
	out["seen"] = seen
	var progress: WorldProgress = main.world_progress()
	out["tier"] = progress.altar_tier
	out["boss_defeated"] = progress.boss_defeated
	out["boss2_defeated"] = progress.get("boss2_defeated")  # 2-3 R77 (null before it)
	out["day"] = progress.get("day")  # R92 (null before it)
	var served: Variant = progress.get("served")
	out["served"] = str(served) if served != null else null
	out["deaths"] = main.deaths
	out["prayers"] = main.prayer.prayers if main.prayer != null else 0
	var clock: Object = main.get("day_clock")
	out["clock"] = clock.get("ticks") if clock != null else null  # 2-3 (null before it)
	out["altar"] = rect(main.worlds[Config.MAP_SURFACE].data.altar_rect)
	var maps: Dictionary = {}
	for m: int in main.worlds:
		maps[str(m)] = describe_map(main, m, cells)
	out["maps"] = maps
	var bosses: Dictionary = {}
	var heretics: Dictionary = {}
	for m: int in main.arenas:
		var a: Arena = main.arenas[m]
		var f: BossFight = a.boss
		if f != null and f.sim != null:
			var pillars: Array = []
			for q: BossFight.Pillar in f.pillars:
				pillars.append([q.hits, q.fallen])
			bosses[str(m)] = {"state": Main.boss_state_of(f), "hp": f.sim.hp, "pillars": pillars}
		var list: Array = []
		for h: HereticSim in a.heretics:
			if h.alive():
				list.append([roundi(h.pos.x), roundi(h.pos.y), h.hp, h.get("kind"), h.get("elite")])  # 2-3 the kind and elite
		list.sort()
		heretics[str(m)] = list
	out["bosses"] = bosses
	out["heretics"] = heretics
	var spread: Object = main.get("spread")
	out["spread"] = describe_spread(spread) if spread != null else null  # 2-3 (null before it, or none)
	return out


static func describe_map(main: Main, m: int, cells: Array) -> Dictionary:
	var d: WorldData = main.worlds[m].data
	var out: Dictionary = {}
	var touched: Array = []
	var plots: Array = []
	var trees: Array = []
	for entry: Array in cells:
		var em: int = entry[0]
		if em != m:
			continue
		var cx: int = entry[1]
		var cy: int = entry[2]
		var c: Vector2i = Vector2i(cx, cy)
		var row: Array = [c.x, c.y]
		for layer: int in LAYERS:
			var v: int = d.get_value(layer, c)
			row.append(WorldData.PLACEABLE_NAMES[v] if layer == PLACEABLE_LAYER and v < WorldData.PLACEABLE_NAMES.size() else v)
		touched.append(row)
		if main.farms.has(m) and main.farms[m].plots.has(d.index_of(c)):
			var plot: Farm.Plot = main.farms[m].plots[d.index_of(c)]
			plots.append([c.x, c.y, plot.progress, plot.water_left])
		if main.forests.has(m) and (main.forests[m].hits.has(c) or main.forests[m].regrow.has(c)):
			trees.append([c.x, c.y, main.forests[m].hits.get(c, 0), main.forests[m].regrow.get(c, 0)])
	out["cells"] = touched
	out["plots"] = plots
	out["trees"] = trees
	var chests: Array = []
	for c: Vector2i in d.held_chests():
		chests.append([c.x, c.y, stacks(d.chest_at(c).slots)])
	chests.sort()
	out["chests"] = chests
	var drops: Array = []
	for id: int in d.drops:
		var dr: WorldData.Drop = d.drops[id]
		drops.append("%s x%d g%d at %d,%d" % [dr.item, dr.count, dr.grade, dr.pos.x, dr.pos.y])
	drops.sort()
	out["drops"] = drops
	var placed: Dictionary = {}
	for v: int in range(1, WorldData.PLACEABLE_NAMES.size()):
		var n: int = d.count_value(WorldData.Layer.PLACEABLE, v)
		if n > 0:
			placed[WorldData.PLACEABLE_NAMES[v]] = n
	out["placeables"] = placed
	out["corrupted"] = Purify.corrupted_count(d)
	return out


## (Each source's random state is not here: a 64-bit number does not come back whole from JSON. test_save_corpus matches it to the file's.)
static func describe_spread(spread: Object) -> Dictionary:
	var sources: Array = []
	var list: Array = spread.get("sources")
	for s: Object in list:
		var r: Rect2i = s.get("rect")
		sources.append([s.get("kind"), s.get("zone"), r.position.x, r.position.y, s.get("hp")])
	return {"clock": spread.get("clock"), "sources": sources}


static func stacks(slots: Array[ItemStack]) -> Array:
	var out: Array = []
	for i: int in slots.size():
		if slots[i] != null:
			out.append([i] + stack(slots[i]))
	return out


static func stack(st: ItemStack) -> Array:
	if st == null:
		return []
	return [String(st.id), st.count, st.grade, st.durability]


## format-29: whether this build's stacks have the cells of a piece (ItemStack.rune; a build before them has not).
static func has_marks() -> bool:
	for prop: Dictionary in (ItemStack as Script).get_script_property_list():
		if str(prop.get("name", "")) == "rune":
			return true
	return false


## format-29: [where, slot, item, rune, second element, tempered uses] for each stack of `slots` with any of the three (none in a build without
## the cells).
static func marked(where: String, slots: Array[ItemStack]) -> Array:
	var out: Array = []
	if not has_marks():
		return out
	for i: int in slots.size():
		var st: ItemStack = slots[i]
		if st == null:
			continue
		var rune: int = st.get("rune")
		var element2: int = st.get("element2")
		var tempered: int = st.get("tempered")
		if rune != 0 or element2 != 0 or tempered != 0:
			out.append([where, i, String(st.id), rune, element2, tempered])
	return out


static func rect(r: Rect2i) -> Array:
	return [r.position.x, r.position.y, r.size.x, r.size.y]


## The differences between `want` (a fixture's expect.json, as JSON gives it back: numbers are floats) and `got` (describe now) as lines,
## each key of `want` compared: a key `want` does not have, or null there, is something the build that wrote it did not have (a later
## build adds it: not compared). Paths in `skip` are not compared. `grow`: a list's path to how many entries a later build adds to it (what
## the file's build saw stays their start; the test gives it: a world from before the second dungeon gets its entrance, a source).
static func differences(want: Variant, got: Variant, path: String = "", skip: PackedStringArray = [], grow: Dictionary = {}) \
		-> PackedStringArray:
	var out: PackedStringArray = []
	if skip.has(path) or want == null:
		return out
	if want is Dictionary:
		if not (got is Dictionary):
			out.append("%s: want %s, got %s" % [path, JSON.stringify(want), JSON.stringify(got)])
			return out
		var wd: Dictionary = want
		var gd: Dictionary = got
		for k: Variant in wd:
			var key: String = str(k)
			if not gd.has(key):
				if wd[k] != null and not skip.has(path + "/" + key):
					out.append("%s/%s: missing (want %s)" % [path, key, JSON.stringify(wd[k])])
				continue
			out.append_array(differences(wd[k], gd[key], path + "/" + key, skip, grow))
		return out
	if want is Array and got is Array:
		var wa: Array = want
		var ga: Array = got
		var extra: int = grow.get(path, 0)
		if ga.size() == wa.size() + extra:
			for i: int in wa.size():
				out.append_array(differences(wa[i], ga[i], "%s/%d" % [path, i], skip, grow))  # a null in a row: not had then
			return out
		if extra != 0:
			out.append("%s: want %d entries and %d this build adds, got %d" % [path, wa.size(), extra, ga.size()])
			return out
	if JSON.stringify(normal(want)) != JSON.stringify(normal(got)):
		out.append("%s: want %s, got %s" % [path, JSON.stringify(normal(want)), JSON.stringify(normal(got))])
	return out


## `v` with every whole float an int and every bool as is (JSON reads numbers as floats), so two values compare by their text.
static func normal(v: Variant) -> Variant:
	if v is float:
		var f: float = v
		return int(f) if is_equal_approx(f, roundf(f)) else f
	if v is Array:
		var a: Array = v
		var out: Array = []
		for x: Variant in a:
			out.append(normal(x))
		return out
	if v is Dictionary:
		var dd: Dictionary = v
		var out2: Dictionary = {}
		for k: Variant in dd:
			out2[str(k)] = normal(dd[k])
		return out2
	return v


## `d` as JSON text a person can read and diff: one top-level key a line (and one map a line), each value on it compact.
static func to_text(d: Dictionary) -> String:
	var lines: PackedStringArray = []
	for k: Variant in d:
		var v: Variant = d[k]
		if v is Dictionary and str(k) == "maps":
			var maps: Dictionary = v
			var inner: PackedStringArray = []
			for m: Variant in maps:
				inner.append("\t\t%s: %s" % [JSON.stringify(str(m)), JSON.stringify(maps[m])])
			lines.append("\t%s: {\n%s\n\t}" % [JSON.stringify(str(k)), ",\n".join(inner)])
		else:
			lines.append("\t%s: %s" % [JSON.stringify(str(k)), JSON.stringify(v)])
	return "{\n%s\n}\n" % ",\n".join(lines)
