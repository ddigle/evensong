class_name WorldSnapshot
extends RefCounted
## A whole WorldData as bytes, for late join (game-concept §13 ○ "늦은 참가 스냅샷 스트리밍", spike
## RESULTS §5). The host sends the world itself instead of a seed for the joiner to regenerate: the
## generator uses FastNoiseLite (float math), so another architecture (the human's ARM64 Surface)
## might generate a different world from the same seed. The seed and the generator's hash travel in
## the welcome only as a diagnostic.
##
## Raw      header + the layers in WorldData.Layer order (six; M7-rf, protocol v9: seven, the floor pieces' FLOOR_PIECE
##          last), w x h bytes each (row-major) + the
##          drops (M2b: WorldData.drops_bytes(), u16 count + 11 B each, by id; gatherables are the
##          VEGETATION layer) + (M7c) the storage chests that hold something: u16 count, then per chest
##          WorldData.chests_bytes()'s form (u16 x, u16 y of its footprint's top-left tile, Config.CHEST_SLOTS
##          slots of EditLog.STACK_BYTES; format-29, protocol v29 and world format 7: 7 B a slot, its inscription and tempered uses at the
##          end, which a world file of format 1 to 6 does not have: WorldSave.lift_raw), row by row + (M8b, protocol v10) the shop: u8 offer count (0 = the world has
##          no shop, WorldData.shop null; else Shop.offers().size()), then one u8 per offer, its count left (Shop.stock_bytes)
##          + (M11c, protocol v13) the rare zone: u8 1 + u16 x, u16 y (its middle tile), u8 radius, or u8 0 (none: another map, or no
##          site) + the world's collection: u8 1 + u16 entries (bit per Config.COLLECTION_ENTRIES row), u32 kills, or u8 0 (only the
##          surface's snapshot carries it: the object is one per world, a map entry's snapshot of another map has none). format-29 (protocol
##          v29 and world format 7): after its u8 1 the block is NetProtocol.COLLECTION_SIZE (292 B) whatever the table holds: 16 B the rows
##          registered, 128 x u16 a row's count, u32 kills, 16 x u8 a class's chosen skill (NetProtocol.encode_collection); a world file of
##          format 1 to 6 holds the six bytes above (COLLECTION_BYTES_V6: WorldSave.lift_raw)
##          + (M12c, protocol v14) the world's progress: u8 1 + u8 the altar's tier + u8 the boss defeated (0 / 1), or u8 0 (a world with none:
##          generated data; one object on every map's data, so every map's snapshot carries it) + the boss site: u8 1 + u16 x, u16 y, u8 w,
##          u8 h (the room as DungeonGen made it, its face row included) + u16 x, u16 y (the boss's home tile) + u8 n + n x (u16 x, u16 y of a
##          pillar's tile, u8 its miner hits, u8 1 = rubble), or u8 0 (no boss fight on that map: only the dungeon's may have one). Neither is in
##          the dungeon's content hash (the boss site is the fight's, not the tiles': the generated dungeon hashes golden with the fight on it);
##          the surface's covers the tier once above 0 (WorldData.content_hash). 2-4c (protocol v20): the second dungeon's snapshot carries the
##          saint's site in the same form (36 B with its 4 pillars; its home the tile the saint's home feet stand on) when it is for the wire
##          (raw_bytes / decode_raw `wire`: encode / unpack); a world file is made of the same bytes and never holds it (written as 0, refused)
##   header u16 w, u16 h, i64 seed, u16 altar x, u16 altar y, u16 altar w, u16 altar h, u8 layers (WorldData.LAYER_COUNT: 7),
##          u8 map id (M3b: which map this is; not in the content hash)
## M3b: the same path sends a map to a player who enters it (net/session_host.gd: a stream per entry,
## the map entry message in place of the welcome), so the dungeon (walls with their hits = cracks,
## ore, torches, drops) arrives exactly as the host has it.
## Packed   raw compressed with zstd. Godot's zstd decoder returns nothing for bad input (deflate
##          logs an engine error), so a broken snapshot is counted, not logged.
## Chunks   packed split into chunk_bytes pieces (u32 index + bytes; Config.NET_SNAPSHOT_CHUNK_BYTES,
##          the most a joiner accepts); the host sends at most Config.NET_SNAPSHOT_CHUNKS_PER_TICK per
##          tick, reliable and in order, so a bigger map takes more ticks, never bigger messages.
## The welcome that follows the last chunk carries raw size, packed size, chunk count, the packed
## bytes' md5 and the world's content hash (WorldData.content_hash); the joiner checks every one of
## them before it uses the world (Receiver.finish).

const HEADER_SIZE: int = 2 + 2 + 8 + 2 + 2 + 2 + 2 + 1 + 1
const CHUNK_HEADER: int = 4
const COMPRESSION: FileAccess.CompressionMode = FileAccess.COMPRESSION_ZSTD
## Cells per axis a snapshot may claim (bounds what a joiner allocates; u16 on the wire). 4x the M1
## map's width: the biggest world the join flow can take. Even incompressible (MAX_PACKED, 1.6 MB; M7c's chests 1.69 MB;
## M7-rf's seventh layer 1.95 MB) it streams in about 3.3 s (M7-rf: 4.0 s) at NET_SNAPSHOT_CHUNKS_PER_TICK, inside
## NET_CONNECT_TIMEOUT_SEC, and
## loads (GameWorld.load_data) in under a second here; 2048 would mean ~25 MB, minutes of streaming
## and ~13 s / 1.4 GB to load. Raise it together with those when maps grow.
const MAX_SIDE: int = 512
## M7c (IMPL): the most chests with contents a snapshot may carry (a chest stands only in the altar's light, about 38 fit
## in one light; the altar moves, so more over a long game). One chest = CHEST_BYTES.
const MAX_CHESTS: int = 1024
const CHEST_BYTES: int = 4 + EditLog.STACK_BYTES * Config.CHEST_SLOTS
## M11c: the rare zone's and the collection's bytes after their flags.
const ZONE_BYTES: int = 5
const COLLECTION_BYTES: int = NetProtocol.COLLECTION_SIZE
const COLLECTION_BYTES_V6: int = NetProtocol.COLLECTION_SIZE_V6
## M12c: the progress block's and the boss site's bytes after their flags (the site: before its pillars, then each pillar's).
const PROGRESS_BYTES: int = 2
const SITE_BYTES: int = 6 + 4 + 1
const SITE_PILLAR_BYTES: int = 6
const MAX_RAW: int = HEADER_SIZE + WorldData.LAYER_COUNT * MAX_SIDE * MAX_SIDE + 2 + WorldData.DROP_BYTES * Config.MAX_DROPS \
	+ 2 + CHEST_BYTES * MAX_CHESTS + 1 + 255 + 1 + ZONE_BYTES + 1 + COLLECTION_BYTES + 1 + PROGRESS_BYTES + 1 + SITE_BYTES \
	+ SITE_PILLAR_BYTES * NetProtocol.PILLARS_MAX
## zstd never grows data by more than a small fraction; a receiver refuses more than this.
const MAX_PACKED: int = MAX_RAW + MAX_RAW / 64 + 1024

## Chunk size the host cuts snapshots into (Packed remembers its own). Test only: a host started with
## --test-snapshot-chunk-bytes=<n> (set by the Cli autoload) uses smaller chunks, so the M1 world
## (one chunk normally) streams over several chunks and ticks in a real session.
static var chunk_bytes: int = Config.NET_SNAPSHOT_CHUNK_BYTES


## A world packed for sending (the host makes one per joiner, when it admits it).
class Packed:
	extends RefCounted
	var bytes: PackedByteArray = PackedByteArray()
	var raw_size: int = 0
	var packed_md5: PackedByteArray = PackedByteArray()
	## WorldData.content_hash() of the packed world, as 16 bytes.
	var world_md5: PackedByteArray = PackedByteArray()
	var encode_usec: int = 0
	var chunk_size: int = Config.NET_SNAPSHOT_CHUNK_BYTES

	func chunk_count() -> int:
		return WorldSnapshot.chunks_for(bytes.size(), chunk_size)

	## Chunk message i: u32 index + up to chunk_size bytes.
	func chunk(i: int) -> PackedByteArray:
		var start: int = i * chunk_size
		var out: PackedByteArray = PackedByteArray()
		out.resize(CHUNK_HEADER)
		out.encode_u32(0, i)
		out.append_array(bytes.slice(start, mini(start + chunk_size, bytes.size())))
		return out


## The host's side of one joiner's stream: the next chunk messages, at most `budget` per tick.
class Sender:
	extends RefCounted
	var packed: Packed
	var next_chunk: int = 0

	func _init(p_packed: Packed) -> void:
		packed = p_packed

	## The next chunk messages, in order, at most `budget` (one tick's worth).
	func take(budget: int) -> Array[PackedByteArray]:
		var out: Array[PackedByteArray] = []
		while next_chunk < packed.chunk_count() and out.size() < budget:
			out.append(packed.chunk(next_chunk))
			next_chunk += 1
		return out

	## Every chunk handed out (time for the welcome).
	func done() -> bool:
		return next_chunk >= packed.chunk_count()


## A joiner collecting chunks (in order, reliable) until the welcome says how many there were.
class Receiver:
	extends RefCounted
	var bytes: PackedByteArray = PackedByteArray()
	var chunks: int = 0
	## Why the last add() / finish() failed ("" = fine).
	var error: String = ""

	## Takes one chunk message. False (and `error`) for a malformed, out-of-order or oversized one.
	func add(message: PackedByteArray) -> bool:
		if message.size() <= CHUNK_HEADER or message.size() > CHUNK_HEADER + Config.NET_SNAPSHOT_CHUNK_BYTES:
			error = "chunk of %d bytes" % message.size()
			return false
		var index: int = message.decode_u32(0)
		if index != chunks:
			error = "chunk %d, expected %d" % [index, chunks]
			return false
		if bytes.size() + message.size() - CHUNK_HEADER > MAX_PACKED:
			error = "more than %d bytes" % MAX_PACKED
			return false
		bytes.append_array(message.slice(CHUNK_HEADER))
		chunks += 1
		return true

	## The world, once the welcome's (or map entry's) numbers match what arrived; null (and `error`)
	## otherwise. `map` (M3b): the map it must be (-1 = any).
	func finish(chunk_count: int, packed_size: int, packed_md5: PackedByteArray, raw_size: int,
			world_md5: PackedByteArray, map: int = -1) -> WorldData:
		if chunks != chunk_count or bytes.size() != packed_size:
			error = "got %d chunks / %d bytes, the host sent %d / %d" % [chunks, bytes.size(), chunk_count, packed_size]
			return null
		if WorldSnapshot.md5(bytes) != packed_md5:
			error = "packed bytes md5 differs"
			return null
		var data: WorldData = WorldSnapshot.unpack(bytes, raw_size)
		if data == null:
			error = "cannot unpack %d bytes into %d" % [bytes.size(), raw_size]
			return null
		if data.content_hash() != world_md5.hex_encode():
			error = "world hash %s, the host's %s" % [data.content_hash(), world_md5.hex_encode()]
			return null
		if map >= 0 and data.map_id != map:
			error = "map %d, the host said %d" % [data.map_id, map]
			return null
		return data


static func chunks_for(packed_size: int, size: int = chunk_bytes) -> int:
	return ceili(float(packed_size) / size)


static func md5(bytes: PackedByteArray) -> PackedByteArray:
	if bytes.is_empty():
		return PackedByteArray()  # HashingContext.update() refuses empty data with an engine error
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(bytes)
	return ctx.finish()


## Header + layers + drops, uncompressed. 2-4c: `wire` = for a session's snapshot (encode): the second dungeon's boss site goes too; a world
## file (false) writes it as none (the saint is saved in its own section, core/world_save.gd BOS2). The first dungeon's site goes in both.
static func raw_bytes(data: WorldData, wire: bool = false) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(HEADER_SIZE)
	out.encode_u16(0, data.size.x)
	out.encode_u16(2, data.size.y)
	out.encode_s64(4, data.world_seed)
	out.encode_u16(12, data.altar_rect.position.x)
	out.encode_u16(14, data.altar_rect.position.y)
	out.encode_u16(16, data.altar_rect.size.x)
	out.encode_u16(18, data.altar_rect.size.y)
	out.encode_u8(20, WorldData.LAYER_COUNT)
	out.encode_u8(21, data.map_id)
	for grid: PackedByteArray in data.layers:
		out.append_array(grid)
	out.append_array(data.drops_bytes())
	var at: int = out.size()
	out.resize(at + 2)
	out.encode_u16(at, data.held_chests().size())  # M7c: the chests' contents
	out.append_array(data.chests_bytes())
	# M8b: the shop's stock (0 offers = no shop).
	var stock: PackedByteArray = data.shop.stock_bytes() if data.shop != null else PackedByteArray()
	out.append(stock.size())
	out.append_array(stock)
	# M11c: the rare zone and the collection (the surface's).
	var zone: PackedByteArray = PackedByteArray([0])
	if data.rare_zone != null:
		zone.resize(1 + ZONE_BYTES)
		zone.encode_u8(0, 1)
		zone.encode_u16(1, data.rare_zone.center.x)
		zone.encode_u16(3, data.rare_zone.center.y)
		zone.encode_u8(5, data.rare_zone.radius)
	out.append_array(zone)
	if data.collection != null and data.map_id == Config.MAP_SURFACE:
		out.append(1)
		out.append_array(NetProtocol.encode_collection(data.collection))
	else:
		out.append(0)
	# M12c: the world's progress (every map) and the boss site (the dungeon's fight).
	if data.progress != null:
		out.append_array(PackedByteArray([1, data.progress.altar_tier, 1 if data.progress.boss_defeated else 0]))
	else:
		out.append(0)
	var fight: BossFight = data.boss_fight if wire or data.map_id != Config.MAP_DUNGEON2 else null
	out.append_array(site_bytes(fight.site() if fight != null and fight.sim != null else null))
	return out


## M12c: boss site `site` as the snapshot carries it (null or roomless: u8 0).
static func site_bytes(site: BossFight.Site) -> PackedByteArray:
	if site == null or not site.room.has_area():
		return PackedByteArray([0])
	var n: int = mini(site.pillars.size(), NetProtocol.PILLARS_MAX)
	var out: PackedByteArray = PackedByteArray()
	out.resize(1 + SITE_BYTES + SITE_PILLAR_BYTES * n)
	out.encode_u8(0, 1)
	out.encode_u16(1, site.room.position.x)
	out.encode_u16(3, site.room.position.y)
	out.encode_u8(5, clampi(site.room.size.x, 0, 255))
	out.encode_u8(6, clampi(site.room.size.y, 0, 255))
	out.encode_u16(7, site.home.x)
	out.encode_u16(9, site.home.y)
	out.encode_u8(11, n)
	for i: int in n:
		var at: int = 1 + SITE_BYTES + SITE_PILLAR_BYTES * i
		out.encode_u16(at, site.pillars[i].x)
		out.encode_u16(at + 2, site.pillars[i].y)
		out.encode_u8(at + 4, site.hits[i])
		out.encode_u8(at + 5, 1 if site.fallen[i] else 0)
	return out


## M12c: the boss site whose bytes (without the flag) start at `at` in `raw` on a map of `size`, or null when it is out of range (the room
## off the map or with no walkable row, the home or a pillar off its walkable rows, a pillar twice or on the home, more than
## NetProtocol.PILLARS_MAX, hits past the broken state's, rubble that is not broken). `end` (out): where it ends.
static func read_site(raw: PackedByteArray, at: int, size: Vector2i, end: Array[int]) -> BossFight.Site:
	if raw.size() < at + SITE_BYTES:
		return null
	var site: BossFight.Site = BossFight.Site.new()
	site.room = Rect2i(raw.decode_u16(at), raw.decode_u16(at + 2), raw.decode_u8(at + 4), raw.decode_u8(at + 5))
	site.home = Vector2i(raw.decode_u16(at + 6), raw.decode_u16(at + 8))
	var n: int = raw.decode_u8(at + 10)
	var walk: Rect2i = BossRoom.walk_of(site.room)
	if n > NetProtocol.PILLARS_MAX or raw.size() < at + SITE_BYTES + SITE_PILLAR_BYTES * n or site.room.size.y < 2 \
			or not site.room.has_area() or not Rect2i(Vector2i.ZERO, size).encloses(site.room) or not walk.has_point(site.home):
		return null
	var broken: int = BossFight.Pillar.hits_per_state() * 3
	for i: int in n:
		var p: int = at + SITE_BYTES + SITE_PILLAR_BYTES * i
		var tile: Vector2i = Vector2i(raw.decode_u16(p), raw.decode_u16(p + 2))
		var hits: int = raw.decode_u8(p + 4)
		var rubble: int = raw.decode_u8(p + 5)
		if not walk.has_point(tile) or tile == site.home or site.pillars.has(tile) or hits > broken or rubble > 1 \
				or (rubble == 1 and hits != broken):
			return null
		site.pillars.append(tile)
		site.hits.append(hits)
		site.fallen.append(rubble == 1)
	end[0] = at + SITE_BYTES + SITE_PILLAR_BYTES * n
	return site


## The world from raw_bytes(), or null when the bytes do not describe a valid one (size, layer
## count, a known map id, altar inside the map, floor values that are terrains, M7-rf: floor piece values that are floor
## pieces, drops: at most
## Config.MAX_DROPS, each a valid item stack inside the map, ids unique; M7c: the chests; M8b: the shop, none or every offer
## with a count within its cap, M11c: the rare zone on the surface with its whole disc on the map, the collection on the surface with
## entries its table has (format-29: no count on a row past it, no chosen skill a class has not); M12c: the progress with a tier up to Config.ALTAR_TIER_MAX and a 0 / 1 flag, a boss site only on the dungeon and
## in range (read_site), nothing after them).
## 2-4c: `wire` = a session's snapshot (unpack): a boss site on the second dungeon too; a world file's (false) refuses one there (raw_bytes).
## (The argument `maps` went: since 2-4b a file and the wire both allow Config.MAP_COUNT map ids.)
static func decode_raw(raw: PackedByteArray, wire: bool = false) -> WorldData:
	if raw.size() < HEADER_SIZE:
		return null
	var size: Vector2i = Vector2i(raw.decode_u16(0), raw.decode_u16(2))
	if size.x < 1 or size.y < 1 or size.x > MAX_SIDE or size.y > MAX_SIDE:
		return null
	if raw.decode_u8(20) != WorldData.LAYER_COUNT or raw.decode_u8(21) >= Config.MAP_COUNT:
		return null
	var cells: int = size.x * size.y
	var drops_at: int = HEADER_SIZE + WorldData.LAYER_COUNT * cells
	if raw.size() < drops_at + 2:
		return null
	var drop_count: int = raw.decode_u16(drops_at)
	var chests_at: int = drops_at + 2 + WorldData.DROP_BYTES * drop_count
	if drop_count > Config.MAX_DROPS or raw.size() < chests_at + 2:
		return null
	var chest_count: int = raw.decode_u16(chests_at)
	var shop_at: int = chests_at + 2 + CHEST_BYTES * chest_count
	if chest_count > MAX_CHESTS or raw.size() < shop_at + 1:
		return null
	# M8b: the shop: none (0) or every offer's count left. M11c: then the zone and the collection, nothing after them.
	var offers: int = raw.decode_u8(shop_at)
	var zone_at: int = shop_at + 1 + offers
	if (offers != 0 and offers != Shop.offers().size()) or raw.size() < zone_at + 2:
		return null
	var has_zone: int = raw.decode_u8(zone_at)
	var collection_at: int = zone_at + 1 + (ZONE_BYTES if has_zone == 1 else 0)
	if has_zone > 1 or raw.size() < collection_at + 1:
		return null
	var has_collection: int = raw.decode_u8(collection_at)
	var progress_at: int = collection_at + 1 + (COLLECTION_BYTES if has_collection == 1 else 0)
	if has_collection > 1 or raw.size() < progress_at + 2:
		return null
	# M12c: the progress, then the boss site, nothing after them.
	var has_progress: int = raw.decode_u8(progress_at)
	var site_at: int = progress_at + 1 + (PROGRESS_BYTES if has_progress == 1 else 0)
	if has_progress > 1 or raw.size() < site_at + 1:
		return null
	var progress: WorldProgress = null
	if has_progress == 1:
		var tier: int = raw.decode_u8(progress_at + 1)
		var dead: int = raw.decode_u8(progress_at + 2)
		if tier > Config.ALTAR_TIER_MAX or dead > 1:
			return null
		progress = WorldProgress.new()
		progress.altar_tier = tier
		progress.boss_defeated = dead == 1
	var has_site: int = raw.decode_u8(site_at)
	var site: BossFight.Site = null
	var site_end: Array[int] = [site_at + 1]
	if has_site == 1:
		site = read_site(raw, site_at + 1, size, site_end)
		var map: int = raw.decode_u8(21)
		if site == null or (map != Config.MAP_DUNGEON and not (wire and map == Config.MAP_DUNGEON2)):
			return null
	if has_site > 1 or raw.size() != site_end[0]:
		return null
	var altar: Rect2i = Rect2i(raw.decode_u16(12), raw.decode_u16(14), raw.decode_u16(16), raw.decode_u16(18))
	if altar.has_area() and not Rect2i(Vector2i.ZERO, size).encloses(altar):
		return null
	var data: WorldData = WorldData.new(size)
	data.world_seed = raw.decode_s64(4)
	data.map_id = raw.decode_u8(21)
	data.altar_rect = altar if altar.has_area() else Rect2i()
	for i: int in WorldData.LAYER_COUNT:
		var start: int = HEADER_SIZE + i * cells
		data.layers[i] = raw.slice(start, start + cells)
	var floor_grid: PackedByteArray = data.layers[WorldData.Layer.FLOOR]
	var terrains: int = 0
	for t: int in Terrain.COUNT:
		terrains += floor_grid.count(t)
	if terrains != cells:
		return null
	# M7-rf: the floor layer's built half holds known floor pieces only (none, stone), like its terrain half above.
	var pieces: PackedByteArray = data.layers[WorldData.Layer.FLOOR_PIECE]
	var known: int = 0
	for v: int in WorldData.FLOOR_PIECE_NAMES.size():
		known += pieces.count(v)
	if known != cells:
		return null
	for i: int in drop_count:
		var d: WorldData.Drop = WorldData.read_drop(raw, drops_at + 2 + WorldData.DROP_BYTES * i, size)
		if d == null or data.drops.has(d.id):
			return null
		data.drops[d.id] = d
	# M7c: each chest a chest's top-left tile (once), its slots valid stacks, something in it.
	for i: int in chest_count:
		var at: int = chests_at + 2 + CHEST_BYTES * i
		var key: Vector2i = Vector2i(raw.decode_u16(at), raw.decode_u16(at + 2))
		if not data.in_bounds(key) or data.get_value(WorldData.Layer.PLACEABLE, key) != WorldData.PLACEABLE_CHEST \
				or data.footprint_at(key).position != key or data.chests.has(key):
			return null
		var chest: WorldData.Chest = WorldData.Chest.new()
		for slot: int in Config.CHEST_SLOTS:
			var got: Array = EditLog.read_stack(raw, at + 4 + EditLog.STACK_BYTES * slot)
			if not got[1]:
				return null
			chest.slots[slot] = got[0]
		if chest.is_empty():
			return null
		data.chests[key] = chest
	if offers > 0:
		data.shop = Shop.from_bytes(raw.slice(shop_at + 1, shop_at + 1 + offers))
		if data.shop == null:
			return null  # a count above its offer's cap
	if has_zone == 1:
		var z: RareZone = RareZone.new(Vector2i(raw.decode_u16(zone_at + 1), raw.decode_u16(zone_at + 3)), raw.decode_u8(zone_at + 5))
		if data.map_id != Config.MAP_SURFACE or z.radius < 1 or z.center.x < z.radius or z.center.y < z.radius \
				or z.center.x >= size.x - z.radius or z.center.y >= size.y - z.radius:
			return null
		data.rare_zone = z
	if has_collection == 1:
		var c: NetProtocol.CollectionState = NetProtocol.decode_collection(raw.slice(collection_at + 1,
			collection_at + 1 + COLLECTION_BYTES))  # M12c: the progress and the site follow it
		if not c.ok or data.map_id != Config.MAP_SURFACE:
			return null
		data.collection = Collection.new()
		data.collection.take_state(c.bits, c.kills, c.counts, c.chosen)
	data.progress = progress  # M12c
	data.boss_site = site
	return data


static func encode(data: WorldData) -> Packed:
	var t0: int = Time.get_ticks_usec()
	var p: Packed = Packed.new()
	var raw: PackedByteArray = raw_bytes(data, true)
	p.raw_size = raw.size()
	p.chunk_size = clampi(chunk_bytes, 1, Config.NET_SNAPSHOT_CHUNK_BYTES)
	p.bytes = raw.compress(COMPRESSION)
	p.packed_md5 = md5(p.bytes)
	p.world_md5 = data.content_hash().hex_decode()
	p.encode_usec = Time.get_ticks_usec() - t0
	return p


## The world from packed bytes and the raw size the welcome gave, or null.
static func unpack(packed: PackedByteArray, raw_size: int) -> WorldData:
	if packed.is_empty() or raw_size < HEADER_SIZE or raw_size > MAX_RAW:
		return null
	var raw: PackedByteArray = packed.decompress(raw_size, COMPRESSION)
	if raw.size() != raw_size:
		return null
	return decode_raw(raw, true)
