class_name EveningPot
extends RefCounted
## The evening's pot (docs/design/life.md "모두의 것", ○): on a day on which everybody who lives in the village got what they asked for, they hang a pot before
## the altar at dusk and lay a crystal of an element by it. Whoever comes up to it while it hangs, till dawn, gets one soup out of it (Meal), be it the one who
## served them all or another; who keeps a vow that forbids a soup (Vow.holding) stays away from it. In a session the host lays the crystal and gives the soups; the pot itself each machine sees by the day's served
## and the clock, so nothing new is sent. Saved is that the crystal was laid (WorldProgress.MARK_POT, one of the day's marks).

## PROVISIONAL: when it is hung (the dusk's start), and with how many living there at the least (the farmer alone hangs none: from the altar's first tier on).
const FROM: int = Config.DAY_TICKS - Config.DUSK_TICKS
const LEAST: int = 2
## How near one comes up to it (px): the tiles round its own.
const REACH: float = 1.5 * Config.TILE
## Its tile and the crystal's, from the altar's middle one: before it, inside the dancers' ring (Feast.RADIUS). The first that are open.
const TILES: Array[Vector2i] = [Vector2i(0, 2), Vector2i(1, 2), Vector2i(-1, 2), Vector2i(2, 1), Vector2i(-2, 1), Vector2i(2, 0), Vector2i(-2, 0)]
const NOWHERE: Vector2i = Vector2i(-1, -1)
## Its picture (Cards3D.EVENING_POT, a solid in the 3D one) and its fire's, FRAMES in a row, the last the embers; the fire's place on the pot's.
const FIRE: String = "res://art/env/evening_pot_fire_f01.png"
const FRAMES: int = 5
const FOOT: Vector2 = Vector2(24, 45)
const FIRE_AT: Vector2 = Vector2(18, 34)

var view: Node2D = null
var _flame: Sprite2D = null


## Whether everybody who lived in the village of surface `data` as the day began was served today: who moves in later, the altar raised, takes no pot
## back that was promised. A day that began with fewer than LEAST: everybody who is there by now.
static func all_served(data: WorldData) -> bool:
	var p: WorldProgress = WorldProgress.of(data)
	if p == null or p.served.size() < LEAST:
		return false
	var there: Array[StringName] = VillagerTalk.IDS.filter(func(id: StringName) -> bool: return VillagerTalk.lives(data, id))
	var early: Array[StringName] = there.filter(func(id: StringName) -> bool: return _comes_at(data, id) <= p.day_tier)
	var asked: Array[StringName] = early if early.size() >= LEAST else there
	return asked.size() >= LEAST and asked.all(func(id: StringName) -> bool: return p.served.has(id))


## The altar's step villager `id`'s house is built at (0: there from the start).
static func _comes_at(data: WorldData, id: StringName) -> int:
	var l: Village.Layout = Village.layout_of(data)
	for e: Dictionary in l.villagers:
		if StringName(str(e["id"])) == id:
			var p: Village.Plot = l.plot(StringName(str(e.get("group", ""))))
			return p.tier if p != null else 0
	return 0


## Whether the pot hangs on surface `data` at the clock's `ticks`. One that was hung stays till dawn, though somebody new moves in.
static func hangs(data: WorldData, ticks: int) -> bool:
	return data != null and data.progress != null and ticks >= FROM and data.altar_rect.has_area() \
		and (data.progress.marked(WorldProgress.MARK_POT) or all_served(data) or LastEvening.on(data))


## The tiles of the pot and of the crystal (NOWHERE: no room).
static func places(data: WorldData) -> Array[Vector2i]:
	var middle: Vector2i = data.altar_rect.position + data.altar_rect.size / 2
	var open: Array[Vector2i] = []
	for off: Vector2i in TILES:
		if not Movement.is_blocked(data, middle + off):
			open.append(middle + off)
	return [open[0] if not open.is_empty() else NOWHERE, open[1] if open.size() > 1 else NOWHERE]


## Alone and on a session's host, every tick: the crystal, once a day as the pot is hung (empty: not now, or the map holds all the drops it may).
static func gift(data: WorldData, ticks: int) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	if ticks < FROM or data.progress == null or data.progress.marked(WorldProgress.MARK_POT) or not all_served(data) or not hangs(data, ticks) or data.drops.size() >= Config.MAX_DROPS:
		return out
	var c: Vector2i = places(data)[1]
	if c == NOWHERE:
		return out
	data.progress.mark(WorldProgress.MARK_POT)
	out.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), crystal(data.world_seed, data.progress.day), 1, ItemDB.Grade.NONE,
		c * Config.TILE + Vector2i(Config.TILE, Config.TILE) / 2)))
	return out


static func crystal(world_seed: int, day: int) -> StringName:
	return Element.CRYSTALS[mini(int(Weather.chance(world_seed, day, 0, "pot") * Element.CRYSTALS.size()), Element.CRYSTALS.size() - 1)]


## Alone and on a session's host, every tick: a soup for each of `players` (those on the surface) by the pot, once an evening. One well fed yet
## (Meal.WHY_FED) gets his when that is used up. Returns those who got one now.
static func feed(data: WorldData, ticks: int, players: Array[Player]) -> Array[Player]:
	var out: Array[Player] = []
	if ticks < FROM or data.progress == null:
		return out
	var due: Array[Player] = players.filter(func(p: Player) -> bool:
		return p.meal.potted != data.progress.day and p.vitals.alive() and p.meal.soup <= Config.SOUP_AGAIN_TICKS)
	if due.is_empty() or not hangs(data, ticks):
		return out
	var c: Vector2i = places(data)[0]
	for p: Player in due:
		if c != NOWHERE and p.sim_position.distance_to(Villagers.feet(c)) <= REACH:
			p.meal.potted = data.progress.day
			p.meal.fill()
			out.append(p)
	return out


## The pot is seen on the surface shown, whose standing things are children of `parent`, or is not (`on`). Called again and again: its fire goes on by a frame.
func show(on: bool, parent: Node2D, data: WorldData) -> void:
	var c: Vector2i = places(data)[0] if on else NOWHERE
	if c == NOWHERE:
		hide()
		return
	if not is_instance_valid(view) or view.get_parent() != parent:
		hide()
		view = Node2D.new()
		view.name = "EveningPot"
		view.add_child(_sprite(&"Sprite", Cards3D.EVENING_POT, -FOOT))
		_flame = _sprite(&"Flame", FIRE, FIRE_AT - FOOT)
		_flame.hframes = FRAMES
		_flame.material = FixtureView.unshaded_material()
		view.add_child(_flame)
		parent.add_child(view)
	view.position = Villagers.feet(c)
	_flame.frame = (_flame.frame + 1) % (FRAMES - 1)


static func _sprite(called: StringName, path: String, at: Vector2) -> Sprite2D:
	var s: Sprite2D = Sprite2D.new()
	s.name = called
	s.texture = load(path) as Texture2D
	s.centered = false
	s.position = at
	s.light_mask = Config.LIGHT_LAYER_ACTORS
	return s


func hide() -> void:
	if is_instance_valid(view):
		view.queue_free()
	view = null
