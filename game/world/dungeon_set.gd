class_name DungeonSet
extends RefCounted
## R112: the numbers a dungeon is laid out by, and from how far away its heretics come. There are two sets: OLD, of every world made before, and
## WIDE, of a world whose surface is a new map (--map=new): rooms and ways for people about 1.3 times as tall. Which one a dungeon was made with is
## read from its size (`of`), so a saved dungeon and one a guest was sent need no flag, and what is worked out again from the seed (the boss's
## room, the spawn tiles) lies where it lay. The numbers are Config's.

var wide: bool = false
## By dungeon (Config.MAP_DUNGEON, MAP_DUNGEON2, MAP_DUNGEON3): its size, its veins, the tiles between its wall torches.
var sizes: Dictionary[int, Vector2i] = {}
var veins: Dictionary[int, Dictionary] = {}
var torch_spacing: Dictionary[int, int] = {}
var room_min: Vector2i
var room_max: Vector2i
var room_gap: int
var corridor: int
var saint_room: Vector2i
## The least room the first dungeon's boss is given while there is one.
var leader_room: Vector2i
## Heretics come from no nearer to the arrival than this (walking tiles).
var spawn_from: int
## And elites from no nearer than this.
var elite_from: int
var patches: int
var patch_min: int
var patch_max: int
var patch_from: int
## The third dungeon's pools of lava tried for.
var lava: int

static var OLD: DungeonSet = _old()
static var WIDE: DungeonSet = _wide()


## The set of a dungeon of `size` (any size but WIDE's: OLD).
static func of(size: Vector2i) -> DungeonSet:
	return WIDE if WIDE.sizes.values().has(size) else OLD


## The set of the dungeons under surface `data`.
static func under(data: WorldData) -> DungeonSet:
	return WIDE if Village.kind_of(data) == Village.Kind.RIVER else OLD


static func _old() -> DungeonSet:
	var s: DungeonSet = DungeonSet.new()
	s.sizes = {Config.MAP_DUNGEON: Config.DUNGEON_SIZE, Config.MAP_DUNGEON2: Config.DUNGEON2_SIZE, Config.MAP_DUNGEON3: Config.DUNGEON2_SIZE}
	s.veins = {Config.MAP_DUNGEON: Config.DUNGEON_VEINS, Config.MAP_DUNGEON2: Config.DUNGEON2_VEINS, Config.MAP_DUNGEON3: Config.DUNGEON3_VEINS}
	s.torch_spacing = {Config.MAP_DUNGEON: Config.DUNGEON_WALL_TORCH_SPACING, Config.MAP_DUNGEON2: Config.DUNGEON2_WALL_TORCH_SPACING,
		Config.MAP_DUNGEON3: Config.DUNGEON2_WALL_TORCH_SPACING}
	s.room_min = Config.DUNGEON_ROOM_MIN
	s.room_max = Config.DUNGEON_ROOM_MAX
	s.room_gap = Config.DUNGEON_ROOM_GAP
	s.corridor = Config.DUNGEON_CORRIDOR_WIDTH
	s.saint_room = Config.DUNGEON2_BOSS_ROOM_SIZE
	s.leader_room = Config.BOSS_ARENA_MIN_SIZE
	s.spawn_from = Config.HERETIC_SPAWN_ARRIVAL_MIN_TILES
	s.elite_from = Config.HERETIC_ELITE_DEEP_TILES
	s.patches = Config.DUNGEON2_PATCHES
	s.patch_min = Config.DUNGEON2_PATCH_MIN
	s.patch_max = Config.DUNGEON2_PATCH_MAX
	s.patch_from = Config.DUNGEON2_PATCH_ARRIVAL_TILES
	s.lava = Config.LAVA_POOLS
	return s


static func _wide() -> DungeonSet:
	var s: DungeonSet = DungeonSet.new()
	s.wide = true
	s.sizes = {Config.MAP_DUNGEON: Config.WIDE_DUNGEON_SIZE, Config.MAP_DUNGEON2: Config.WIDE_DUNGEON2_SIZE, Config.MAP_DUNGEON3: Config.WIDE_DUNGEON2_SIZE}
	s.veins = {Config.MAP_DUNGEON: Config.WIDE_DUNGEON_VEINS, Config.MAP_DUNGEON2: Config.WIDE_DUNGEON2_VEINS, Config.MAP_DUNGEON3: Config.WIDE_DUNGEON3_VEINS}
	s.torch_spacing = {Config.MAP_DUNGEON: Config.WIDE_DUNGEON_WALL_TORCH_SPACING, Config.MAP_DUNGEON2: Config.WIDE_DUNGEON2_WALL_TORCH_SPACING,
		Config.MAP_DUNGEON3: Config.WIDE_DUNGEON2_WALL_TORCH_SPACING}
	s.room_min = Config.WIDE_ROOM_MIN
	s.room_max = Config.WIDE_ROOM_MAX
	s.room_gap = Config.WIDE_ROOM_GAP
	s.corridor = Config.WIDE_CORRIDOR_WIDTH
	s.saint_room = Config.WIDE_DUNGEON2_BOSS_ROOM_SIZE
	s.leader_room = Config.WIDE_BOSS_ARENA_MIN_SIZE
	s.spawn_from = Config.WIDE_SPAWN_ARRIVAL_MIN_TILES
	s.elite_from = Config.WIDE_ELITE_DEEP_TILES
	s.patches = Config.WIDE_PATCHES
	s.patch_min = Config.WIDE_PATCH_MIN
	s.patch_max = Config.WIDE_PATCH_MAX
	s.patch_from = Config.WIDE_PATCH_ARRIVAL_TILES
	s.lava = Config.WIDE_LAVA_POOLS
	return s
