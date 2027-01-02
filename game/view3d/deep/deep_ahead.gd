class_name DeepAhead
extends RefCounted
## Has a wide dungeon's picture (Deep3D) built while its player still walks to the way down, so that going there takes no longer than coming back to it:
## its triangles on a thread of their own, from a copy of the world's tiles, then a few ms a frame of what only the main thread does. What is dug there
## meanwhile is built when he comes (Deep3D.take). View3D asks for it, and keeps what is made as it keeps a dungeon somebody left.

## PROVISIONAL (a desktop needs 1 to 2 s, a walk this far 6): from how near to a way down it begins (tiles).
const NEAR_TILES: float = 30.0
## IMPL: so few threads, for the game goes on; ms a frame for the rest.
const THREADS: int = 2
const FRAME_MS: float = 2.0

var data: WorldData  # the copy
var _thread: Thread = Thread.new()
var _files: PackedStringArray = []
var _delve: Deep3D


## The dungeon whose way down on surface `on` is the nearest to `feet` (px), and near; null: none that has this picture. A session's `guest` gets a dungeon as he
## goes down: till then it is as it was made, and what is else in it there is built as he comes, too. (Without his host he does not get it any more.)
static func due(on: WorldData, worlds: Dictionary[int, GameWorld], feet: Vector2, guest: bool = false) -> WorldData:
	var out: WorldData = null
	var least: float = NEAR_TILES * Config.TILE
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3] as Array[int]:
		var w: GameWorld = worlds.get(map)
		if w == null or not on.open_to(map):
			continue
		var way: Rect2i = SurfaceGen.way_to(on, map)
		var far: float = ((Vector2(way.position) + way.size / 2.0) * Config.TILE).distance_to(feet)
		if not way.has_area() or far >= least:
			continue
		var d: WorldData = w.data
		if d == null or d.world_seed != on.world_seed:
			if not guest:
				continue
			d = DungeonGen.as_made(on.world_seed, DungeonSet.under(on).sizes[map], map)[0]
		if Deep3D.is_drawn(d):
			least = far
			out = d
	return out


## Begins with the dungeon of `d` as it is now.
func _init(d: WorldData) -> void:
	data = WorldData.new(d.size)
	data.map_id = d.map_id
	data.world_seed = d.world_seed
	for l: int in DeepPlan.WATCHED:
		data.layers[l] = d.layers[l].duplicate()
	for s: DungeonSet in [DungeonSet.OLD, DungeonSet.WIDE] as Array[DungeonSet]:
		DecorView.cave_spots(s.sizes[Config.MAP_DUNGEON])  # both threads read these from now on, and neither writes
	# without a window they are read when they are taken: the renderer there keeps its textures without a lock (RID_PtrOwner in servers/rendering/dummy/storage/
	# texture_storage.h, 4.7.2), and the game makes some of its own meanwhile
	# load() on the thread would wait for the main one, which may be waiting for the thread (finish)
	DeepPieces.load_all()
	_files = DeepLook.new(Config.look_of(data.map_id) == Config.MAP_DUNGEON2).paths()
	if DisplayServer.get_name() != "headless":
		for f: String in _files:
			ResourceLoader.load_threaded_request(f)
	var lair: BossRoom.Layout = Deep3D.lair_of(d)
	if lair == null and d == DungeonGen.as_made(d.world_seed, d.size, d.map_id)[0]:  # due()'s guest: his copy will say where, and it is where the seed has it
		match d.map_id:
			Config.MAP_DUNGEON:
				lair = BossRoom.for_seed(d.world_seed, d.size)
			Config.MAP_DUNGEON2:
				lair = BossRoom.for_saint(d.world_seed, d.size)
			Config.MAP_DUNGEON3:
				lair = BossRoom.for_demon(d.world_seed, d.size)
	_thread.start(Deep3D.made.bind(data, lair, DeepPlan.Buried.of(d), Deep3D.relief_of(data), THREADS, false))


## Once a frame: the picture when it is whole, else null.
func follow() -> Deep3D:
	if _delve == null:
		if not _thread.is_alive():
			_take()
		return null
	var until: int = Time.get_ticks_usec() + int(FRAME_MS * 1000.0)
	while Time.get_ticks_usec() < until:
		if not _delve.furnish():
			return _delve
	return null


## The picture now, and waits for what is missing.
func finish() -> Deep3D:
	if _delve == null:
		_take()
	while _delve.furnish():
		pass
	return _delve


## It is not wanted any more.
func drop() -> void:
	if _delve == null:
		_take()
	_delve.free()


func _take() -> void:
	var made: DeepWork = _thread.wait_to_finish()
	_delve = Deep3D.new()
	for f: String in _files:
		_delve.files.append(ResourceLoader.load_threaded_get(f) if DisplayServer.get_name() != "headless" else load(f))
	_delve.begin(made)
