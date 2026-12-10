extends "res://tests/base_test.gd"
## 2-3 (● gameplay-design §7 R79): the altar's tier 2 and the cleanse. First part: what the piece must not move, measured on the build before it.

const SpreadTest := preload("res://tests/test_spread.gd")

## Measured on the build before this piece (main 5fa7043): surfaces_md5 of a tier-0 and a tier-1 world, the first 63 item ids and the first 35
## recipes (their indices are in the files and on the wire).
const GOLDEN_SURFACES: PackedStringArray = ["1aa3a332de4169098acff9118971bf67", "691a6f1cc18a70afcc1fdcaeafcf0b4d"]
const GOLDEN_ITEMS: String = "4e00c4067e2e237163367180e123e7fb"
const ITEMS_BEFORE: int = 63
const GOLDEN_RECIPES: String = "8b97b9b9e4446aaefd2a2d557baea05f"
const RECIPES_BEFORE: int = 35


func run() -> Array[String]:
	_check_golden()
	return failures


func _check_golden() -> void:
	for tier: int in GOLDEN_SURFACES.size():
		check_eq(surfaces_md5(tier), GOLDEN_SURFACES[tier], "tier %d worlds: the shrines, the second entrance, the guard and 400 spreads as before" % tier)
	check_eq(",".join(ItemDB.ids().slice(0, ITEMS_BEFORE)).md5_text(), GOLDEN_ITEMS, "the first %d items keep their indices" % ITEMS_BEFORE)
	var lines: PackedStringArray = []
	for r: Crafting.Recipe in Crafting.recipes().slice(0, RECIPES_BEFORE):
		lines.append(r.describe())
	check_eq("\n".join(lines).md5_text(), GOLDEN_RECIPES, "the first %d recipes keep their indices and what they take" % RECIPES_BEFORE)


## The small shrines' places, the second entrance's, the guard's radius and the corruption and floor after 400 spread ticks, over six surfaces at
## altar tier `tier`.
static func surfaces_md5(tier: int) -> String:
	var h: HashingContext = HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	for seed: int in [1, 5, 9]:
		for village: bool in [false, true]:
			var d: WorldData = SurfaceGen.generate(seed, Config.MAP_SIZE, village)
			d.progress = WorldProgress.new()
			d.progress.altar_tier = tier
			var spots: Array[Vector3i] = SurfaceGen.ash_shrine_spots(d, d.ash_centres)
			h.update(str(spots).to_utf8_buffer())
			SpreadTest.put(d, SurfaceGen.ash_shrine_edits(spots))
			var way2: Rect2i = SurfaceGen.entrance2_spot(d)
			h.update(str(way2).to_utf8_buffer())
			SpreadTest.put(d, SurfaceGen.entrance2_edits(way2))
			h.update(str(CorruptionSpread.guard_zone(d).radius).to_utf8_buffer())
			var sp: CorruptionSpread = CorruptionSpread.new()
			sp.setup(d, DungeonGen.generate(seed), seed, d.ash_centres)
			SpreadTest.spread_ticks(sp, 400)
			h.update(d.layers[WorldData.Layer.CORRUPTION])
			h.update(d.layers[WorldData.Layer.FLOOR])
	return h.finish().hex_encode()
