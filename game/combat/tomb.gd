class_name Tomb
extends RefCounted
## The second dungeon's sealed tomb (docs/design/foes.md, 발굴 5; QuietRooms.tombs; Config.TOMB_*): shut until somebody presses F on it twice. Then its
## candles go out and packs come up round it, inside its room, with the last of them an elite root; that one dead, the tomb is empty and its reward lies
## before it, till crystals bring the root back (renew). The first time they are hounds, then by turns others with them or in their place (turn_of,
## Config.TOMB_TURNS). Whoever is left of them is an ordinary foe. Stepped by its arena while someone is on the map.
## All that is saved of it is what the map says (WorldData.PLACEABLE_TOMB_*): open means its root has not been killed yet. So the fight goes on by one
## rule after a file was read and after its players fell and came back (_left_here): the root and the others in the room are the tomb's (nobody
## else's come up there: Arena.kept_quiet) and one more pack comes, the root with it if it is not up; nobody there, and it all begins anew.

## A second F so soon after the first is the same press.
const SURE_FROM_TICKS: int = 20
## WorldProgress.tales: how many times it was brought back in this world (at most WorldProgress.TALE_MAX); it goes with the world, as who is in it does.
const KEY: StringName = &"tomb"
## How often one that sees nobody looks for its way to him.
const DRIVE_TICKS: int = 20
const VALUES: Array[int] = [WorldData.PLACEABLE_TOMB_SEALED, WorldData.PLACEABLE_TOMB_OPEN, WorldData.PLACEABLE_TOMB_EMPTY]

var rect: Rect2i = Rect2i()
## Its room's floor.
var floor: Rect2i = Rect2i()
## Ticks left in which one more F opens it (0: the next only warns).
var sure: int = 0
var root: HereticSim = null
var pack: Array[HereticSim] = []
## What each did since it was opened, in its room (has_in), till it is opened again; null: not opened since this map was read. For the vow on it (Main._watch_tomb_vow):
## the fight itself goes by nothing in it.
var record: FightRecord = null
## Whether it was looked who of an earlier look at this fight is still there.
var _looked: bool = false
## The packs still to come, and the ticks to the next.
var _packs: int = Config.TOMB_PACKS
var _next_in: int = Config.TOMB_RISE_TICKS
## Of the pack coming up those still under the ground, and the ticks to the next of them.
var _rising: int = 0
var _rise_in: int = 0
## The tiles this pack has come up on so far.
var _holes: Dictionary[Vector2i, bool] = {}


## The tomb on map `d` (no area: none), in whichever state.
static func on(d: WorldData) -> Rect2i:
	var first: int = -1  # of all three: its edits come a tile at a time
	for v: int in VALUES:
		var i: int = d.layers[WorldData.Layer.PLACEABLE].find(v)
		if i >= 0 and (first < 0 or i < first):
			first = i
	return Rect2i(Vector2i(first % d.size.x, first / d.size.x), Config.TOMB_FOOTPRINT) if first >= 0 else Rect2i()


static func sealed_at(d: WorldData, c: Vector2i) -> bool:
	return d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TOMB_SEALED


## Won and empty: crystals bring its root back (renew).
static func spent_at(d: WorldData, c: Vector2i) -> bool:
	return d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TOMB_EMPTY


## Which of Config.TOMB_TURNS is in the tomb of the world with progress `p` (null: the first).
static func turn_of(p: WorldProgress) -> int:
	return p.tale(KEY) % Config.TOMB_TURNS.size() if p != null else 0


## TOMB_WARNED's number: who pressed (15: nobody's slot) and what is in it, and back.
static func warning(slot: int, turn: int) -> int:
	return mini(slot, 15) + 16 * turn


static func warned_by(n: int) -> int:
	return n % 16


static func warned_of(n: int) -> int:
	return n / 16


static func edits(at: Rect2i, value: int) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	for y: int in range(at.position.y, at.end.y):
		for x: int in range(at.position.x, at.end.x):
			out.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(x, y), value))
	return out


## Where it lies in a room with floor `room`: in the middle, the odd row before it.
static func rect_in(room: Rect2i) -> Rect2i:
	return Rect2i(room.position + (room.size - Config.TOMB_FOOTPRINT) / 2, Config.TOMB_FOOTPRINT)


## Its place on map `d`: in the first of `rooms` where nothing lies or was built on its tiles or round them (so it shuts nobody's way) and none of
## `bodies` (feet) stands there. No area: none.
static func spot(d: WorldData, rooms: Array[Rect2i], bodies: Array[Vector2]) -> Rect2i:
	var keep: Dictionary[Vector2i, bool] = SurfaceGen.shrine_keep_clear(d, bodies)
	for id: int in d.drops:
		keep[d.drops[id].pos / Config.TILE] = true
	for room: Rect2i in rooms:
		var at: Rect2i = rect_in(room)
		var free: bool = true
		for y: int in range(at.position.y - 1, at.end.y + 1):
			for x: int in range(at.position.x - 1, at.end.x + 1):
				var c: Vector2i = Vector2i(x, y)
				if Movement.is_blocked(d, c) or d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_NONE or d.has_floor_piece(c) or (at.has_point(c) and keep.has(c)):
					free = false
		if free:
			return at
	return Rect2i()


func setup(at: Rect2i, rooms: Array[Rect2i]) -> void:
	rect = at
	floor = at.grow(2)
	for r: Rect2i in rooms:
		if r.encloses(at):
			floor = r


func is_open(a: Arena) -> bool:
	return a.data.get_value(WorldData.Layer.PLACEABLE, rect.position) == WorldData.PLACEABLE_TOMB_OPEN


## Whether `p` is in its room, the doorway too.
func has_in(p: Player) -> bool:
	return floor.grow(1).has_point(Aim.feet_cell(p.sim_position))


## For the record: `by` took `n` HP off `h`, if that is one of its own.
func hurt(h: HereticSim, by: int, n: int) -> void:
	if record != null and floor.has_point(Aim.feet_cell(h.home)):
		record.add(by, FightRecord.Did.DAMAGE, n)


## The same of what else `by` did, while he is in its room.
func did(by: int, what: FightRecord.Did, n: int) -> void:
	if record != null and record.has_here(by):
		record.add(by, what, n)


## Whether nobody else's enemy comes up on tile `c`: in its room, until it is empty.
func keeps(d: WorldData, c: Vector2i) -> bool:
	return floor.has_point(c) and d.get_value(WorldData.Layer.PLACEABLE, rect.position) != WorldData.PLACEABLE_TOMB_EMPTY


## Open, and somebody up in its room: no other enemy comes meanwhile.
func fought(a: Arena, players: Array[Player]) -> bool:
	return is_open(a) and not _here(players).is_empty()


## F on it by `who`, shut: the first warns (everybody on the map: his friends too), one more within Config.TOMB_SURE_TICKS, anyone's, opens it (the
## edits to apply).
func press(a: Arena, who: Player) -> Array[EditLog.WorldEdit]:
	if sure == 0:
		sure = Config.TOMB_SURE_TICKS
		a.told.emit(NetProtocol.Note.TOMB_WARNED, rect.position, warning(a.slot_of(who.get_instance_id()), turn_of(WorldProgress.of(a.data))))
		return []
	if sure > Config.TOMB_SURE_TICKS - SURE_FROM_TICKS:
		return []
	emptied()
	_looked = true
	record = FightRecord.new()
	record.pack = turn_of(WorldProgress.of(a.data))
	a.told.emit(NetProtocol.Note.TOMB_OPENED, rect.position, 0)
	return edits(rect, WorldData.PLACEABLE_TOMB_OPEN)


## The empty one, by `who`, whose own screen asked him first (Main._offer_tomb): Config.TOMB_CRYSTALS of his crystals, and it is shut as it was found, to
## be opened again (the edits; none: he has not so many, or it is not empty). Its reward is the same each time, who comes up is not (KEY).
func renew(a: Arena, who: Player) -> Array[EditLog.WorldEdit]:
	if not spent_at(a.data, rect.position) or not Element.spend(who.inventory, Config.TOMB_CRYSTALS):
		return []
	a.count("tombs_renewed")
	var p: WorldProgress = WorldProgress.of(a.data)
	if p != null:
		p.tales[KEY] = mini(p.tale(KEY) + 1, WorldProgress.TALE_MAX)
	return edits(rect, WorldData.PLACEABLE_TOMB_SEALED)


func step(a: Arena, players: Array[Player]) -> Array[EditLog.WorldEdit]:
	sure = maxi(sure - 1, 0)
	if not is_open(a):
		return []
	if record != null:
		record.step(players.filter(has_in))
	if not _looked:
		_left_here(a)
	if root != null and not root.alive():
		return _won(a, players.filter(has_in))
	var here: Array[Player] = _here(players)
	if here.is_empty():
		return []
	_drive(a, here)
	if _rising > 0:
		_rise_in -= 1
		if _rise_in <= 0:
			_rise(a, here)
	if _packs == 0:
		return []
	if _rising == 0 and pack.all(func(h: HereticSim) -> bool: return not h.alive()):
		_next_in = mini(_next_in, Config.TOMB_RISE_TICKS)
	_next_in -= 1
	if _next_in <= 0 and _crowd(a) <= Config.TOMB_CROWD:
		_send(a, here)
	return []


## Whether `h` is one of its packs, if it is one of its own at all: no elite root is (the tomb's, or one that had come up there by itself).
static func _of_pack(h: HereticSim) -> bool:
	return h.alive() and not (h.elite and h.rooted())


## Its packs' still up, whichever they came with.
func _crowd(a: Arena) -> int:
	return a.heretics.filter(func(h: HereticSim) -> bool: return _of_pack(h) and floor.has_point(Aim.feet_cell(h.home))).size()


## The tomb hides who stands behind it, and one that sees nobody lies down: the room's walk to the nearest one there instead, till they see him.
func _drive(a: Arena, here: Array[Player]) -> void:
	for h: HereticSim in a.heretics:
		if h.rooted() or not h.alive() or not floor.has_point(Aim.feet_cell(h.home)):
			continue
		if floor.has_point(Aim.feet_cell(h.pos)):
			h.home = h.pos  # nowhere to turn back to
		if h.has_target:
			h.march.clear()
		elif h.march.is_empty() and (h.clock + h.id) % DRIVE_TICKS == 0:  # not a whole pack in one tick: with him walled in each looks through the room
			var to: Player = here[0]
			for p: Player in here:
				if p.sim_position.distance_to(h.pos) < to.sim_position.distance_to(h.pos):
					to = p
			var at: Vector2i = Aim.feet_cell(to.sim_position)
			h.march = Movement.way_to(a.data, h.pos, func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == at, 2 * floor.get_area())


func _here(players: Array[Player]) -> Array[Player]:
	return players.filter(func(p: Player) -> bool: return p.vitals.alive() and floor.has_point(Aim.feet_cell(p.sim_position)))


## The root and those of the packs an earlier look at this fight left in the room (a dead root still lying there: it was killed, and the file written before
## the tomb knew). An elite root that had come up there by itself before it was opened is taken for it: rare, and the reward comes once all the same.
func _left_here(a: Arena) -> void:
	_looked = true
	for h: HereticSim in a.heretics:
		if not floor.has_point(Aim.feet_cell(h.home)):
			continue
		if h.kind == HereticSim.ROOT and h.elite and not h.trick:
			root = h
		elif _of_pack(h):
			pack.append(h)
	if root != null or not pack.is_empty():
		_packs = 1
	if not pack.is_empty():
		_next_in = Config.TOMB_PACK_TICKS


## The next pack, the root before the last of them. Everything built over: looked at again a little later.
func _send(a: Arena, here: Array[Player]) -> void:
	_next_in = Config.TOMB_RISE_TICKS
	if _packs == 1 and root == null:
		var by: Array[Vector2] = _places(a, here, 1, true)
		if by.is_empty():
			return
		while a.tricks_on and a.trick_of(a.next_id):
			a.next_id += 1  # the one that spits: the other goes under and comes up anywhere, and which it is comes from its number after a file was read too
		root = a.spawn_heretic(by[0], HereticSim.ROOT, true)
		root.cooldown = root.cooldown_ticks()
		_came(a, root, here)
		a.elite_rest = Config.HERETIC_ELITE_REST_TICKS
		a.count("tomb_roots")
	if _places(a, here, 1, false).is_empty():
		return
	_next_in = Config.TOMB_PACK_TICKS
	_packs -= 1
	pack.clear()
	_holes.clear()
	_rising = Config.TOMB_PACK * (100 + Config.TOMB_PER_PLAYER_PCT * (mini(a.people, Config.TOMB_PLAYERS_MAX) - 1)) / 100
	_rise(a, here)


## The next few of the pack: all five at once were one heap (and one bite). A root by itself, where somebody can see it: it stays there.
func _rise(a: Arena, here: Array[Player]) -> void:
	_rise_in = Config.TOMB_STAGGER_TICKS
	var kinds: Array = Config.TOMB_TURNS[turn_of(WorldProgress.of(a.data))]
	var due: int = mini(_rising, Config.TOMB_ABREAST)
	while due > 0:
		var kind: StringName = kinds[pack.size() % kinds.size()]
		var alike: int = 1
		while alike < due and kind != HereticSim.ROOT and kinds[(pack.size() + alike) % kinds.size()] == kind:
			alike += 1
		var places: Array[Vector2] = _places(a, here, alike, kind == HereticSim.ROOT)
		if places.is_empty():
			return
		for feet: Vector2 in places:
			var h: HereticSim = a.spawn_heretic(feet, kind)
			h.cooldown = h.cooldown_ticks() * (pack.size() + 1) / (pack.size() + _rising + 1)  # not all at once
			_came(a, h, here)
			_holes[Aim.feet_cell(feet)] = true
			pack.append(h)
			_rising -= 1
		due -= alike


func _came(a: Arena, h: HereticSim, here: Array[Player]) -> void:
	h.alert_by = here[0].get_instance_id()
	h.alert_ticks = Config.HERETIC_ALERT_TICKS
	a.add_burst(Arena.BurstKind.ROOT_DUG, h.pos, float(Config.TILE))


## Up to `n` free feet points in the room: those off every player first (Config.TOMB_CLEAR_PX), of them the nearest to the tomb (`seen`: in somebody's
## sight before that, or the root, which stays where it comes up, would meet nobody); then those half as far off, the farthest first; then where one of
## this pack came up already (four round the tomb of a small room leave but one tile far enough off: a big pack came out of that one hole); right
## beside a player last. While there is room none within Config.TOMB_APART of another (a hound's picture is two tiles and a half wide), or of these `n`
## at least.
func _places(a: Arena, here: Array[Player], n: int, seen: bool) -> Array[Vector2]:
	var rows: Array[Array] = []
	var middle: Vector2 = Vector2(rect.position * Config.TILE) + Vector2(rect.size * Config.TILE) / 2.0
	var up: Array[Vector2] = []
	for h: HereticSim in a.heretics:
		if h.alive():
			up.append(h.pos)
	for y: int in range(floor.position.y, floor.end.y):
		for x: int in range(floor.position.x, floor.end.x):
			var c: Vector2i = Vector2i(x, y)
			var feet: Vector2 = Arena.spawn_feet(c)
			if not Movement.can_stand(a.data, feet) or Arena.in_doorway(a.data, feet) or up.any(func(at: Vector2) -> bool: return Aim.feet_cell(at) == c):
				continue
			var off: float = INF
			for p: Player in here:
				off = minf(off, p.sim_position.distance_to(feet))
			if off >= Config.TOMB_CLEAR_PX and not _holes.has(c):
				rows.append([int(seen and not Ambush._seen(a, here, feet)), feet.distance_to(middle), y, x])
			else:
				rows.append([4 if off < Config.TOMB_CLEAR_PX / 2.0 else 3 if _holes.has(c) else 2, -off, y, x])
	rows.sort()
	var out: Array[Vector2] = []
	for look: int in 3:
		for row: Array in rows:
			var x: int = row[3]
			var y: int = row[2]
			var feet: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if out.size() < n and not out.has(feet) and (look == 2 or row[0] == 0 and look == 0 and _apart(up + out, Vector2i(x, y))
					or row[0] < 3 and look == 1 and _apart(out, Vector2i(x, y))):
				out.append(feet)
	return out


static func _apart(from: Array[Vector2], c: Vector2i) -> bool:
	return not from.any(func(feet: Vector2) -> bool:
		var d: Vector2i = (Aim.feet_cell(feet) - c).abs()
		return d.x < Config.TOMB_APART.x and d.y < Config.TOMB_APART.y)


## Its root is dead: empty, and the reward on the floor before it, both in one go (so no file has one without the other). While the ground holds no
## more it waits. `inside`: who is in its room then; each hears what he did (a client by a FIGHT event).
func _won(a: Arena, inside: Array[Player]) -> Array[EditLog.WorldEdit]:
	if a.data.drops.size() + a.drops_due.size() + Config.TOMB_REWARD.size() > Config.MAX_DROPS:
		return []
	var out: Array[EditLog.WorldEdit] = edits(rect, WorldData.PLACEABLE_TOMB_EMPTY)
	for i: int in Config.TOMB_REWARD.size():
		var item: StringName = Config.TOMB_REWARD[i][0]
		var n: int = Config.TOMB_REWARD[i][1]
		var serial: int = a.data.new_drop_id()
		if item == Config.ANY_CRYSTAL:
			item = Element.elite_crystal(serial)
		var tile: Vector2i = Vector2i(rect.position.x + i % rect.size.x, rect.end.y)
		var free: Vector2i = WorldItems.bag_cell(a.data, Arena.spawn_feet(tile))
		var centre: Vector2i = (tile if free == Walls.NO_CELL else free) * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2)
		out.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(serial, item, n, ItemDB.normalize_grade(item), centre)))
	emptied()
	a.told.emit(NetProtocol.Note.TOMB_WON, rect.position, 0)
	if record != null:
		record.finish(inside, false)
		record.part_out(inside)
		for p: Player in inside:
			var slot: int = a.slot_of(p.get_instance_id())
			if a.logging and slot != NetProtocol.NO_SLOT:
				a.shot_events.append(record.event(p.get_instance_id(), slot, FightRecord.TOMB))
	a.count("tombs_won")
	return out


## The map's last player left, or this fight is over: who came is looked for again (_left_here).
func emptied() -> void:
	root = null
	pack.clear()
	_looked = false
	sure = 0
	_packs = Config.TOMB_PACKS
	_next_in = Config.TOMB_RISE_TICKS
	_rising = 0
