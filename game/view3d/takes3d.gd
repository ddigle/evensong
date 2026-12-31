class_name Takes3D
extends Node3D
## View only: what the player takes from the world (picks up, picks, mines, fells, takes down) hops off its place and flies into their hands.
## Seen from two things that come in either order, offline and in a session: the edit that took it away, and the bag that holds more.
## What he hands to someone flies the other way (handed), and what he is given for it comes back from there.

## PROVISIONAL (by eye): how long after each other the two may come (ms), how far away the place may be (px), how long the flight is (s), how
## high the hop (px), what flies at once at most, and how much later each next one starts (s).
const APART_MSEC: int = 450
const REACH: float = 72.0
const SEC: float = 0.42
const HOP: float = 15.0
const MOST: int = 6
const EACH: int = 3
const NEXT: float = 0.07
const HAND_UP: float = 11.0
## PROVISIONAL (by eye): how long after a thing was handed over what is given for it sets out (s): it has just arrived.
const BACK: float = 0.45
const MOST_PLACES: int = 9
const DRINK_SIZE: float = 0.5
## PROVISIONAL (by eye): in whole dots (MapCam.dotted) a thing flies twice as many dots large as its icon and, from here on its way (0..1), as many: that is what
## a hand holds.
const IN_HAND: float = 0.6

## What a PLACEABLE tile is after something was taken from it.
const GONE: Array[int] = [WorldData.PLACEABLE_NONE, WorldData.PLACEABLE_STUMP, WorldData.PLACEABLE_VILLAGE]

static var _dots: Dictionary[Array, ShaderMaterial] = {}
var flying: Array[Flight] = []
var _drinks: Dictionary[int, Sprite3D] = {}  # by the player's instance id
var _ground: Ground3D
var _hour: Callable
var _bag: Inventory
var _had: Dictionary[StringName, int] = {}
var _places: PackedVector2Array = []  # where something was taken last: a miner's one strike breaks nine walls
var _place_at: int = -APART_MSEC
var _more: Dictionary[StringName, int] = {}  # what came into the bag and has no place yet
var _more_at: int = 0
var _late: float = 0.0  # so much later (s) what comes next sets out


class Flight:
	extends RefCounted
	var pic: Sprite3D
	var from: Vector2
	var to: Vector2 = Vector2.INF  # INF: into the player's hands, wherever he goes
	var t: float = 0.0  # below 0: it waits


func setup(ground: Ground3D, hour: Callable) -> void:
	_ground = ground
	_hour = hour


## World `w` is about to take edit `e` (GameWorld.apply_edit): before it, for a drop's place is gone after.
static func edited(w: GameWorld, e: EditLog.WorldEdit) -> void:
	var v: View3D = View3D.live
	if v == null or v.takes == null or v.world != w or v.main.player == null:
		return
	var at: Vector2 = place_of(w.data, e)
	if at.is_finite() and at.distance_to(v.main.player.position) <= REACH:
		v.takes._took(at)


## Whether VEGETATION value `v` is a plant, not bare soil.
static func grows(v: int) -> bool:
	var f: Farming.Field = Farming.Field.of(v)
	return v != 0 and (f == null or f.kind != Farming.KIND_NONE)


## The player at `feet` hands `n` of `id` to someone at `to` (world px), before his bag has what he gets for it (`pays`: he is this machine's).
static func handed(id: StringName, n: int, feet: Vector2, to: Vector2, pays: bool = true) -> void:
	var v: View3D = View3D.live
	if v == null or v.takes == null:
		return
	for i: int in mini(n, EACH):
		v.takes._throw(id, feet, to)
	if not pays:
		return  # another's: the silver is his
	v.takes._places.clear()
	v.takes._took(to)
	v.takes._late = BACK


func _took(at: Vector2) -> void:
	var ms: int = Time.get_ticks_msec()
	if ms - _place_at > APART_MSEC:
		_places.clear()
	_place_at = ms
	if _places.size() < MOST_PLACES:
		_places.append(at)


## The foot (world px) of what edit `e` may take from `d`; INF: it takes nothing.
static func place_of(d: WorldData, e: EditLog.WorldEdit) -> Vector2:
	match e.kind:
		EditLog.Kind.DROP_REMOVE, EditLog.Kind.DROP_PUT:  # some of it, too, when the bag is full
			var lies: WorldData.Drop = d.drops.get(e.drop.id if e.kind == EditLog.Kind.DROP_PUT and e.drop != null else e.drop_id)
			if lies != null and (e.kind == EditLog.Kind.DROP_REMOVE or e.drop.count < lies.count):
				return Vector2(lies.pos) + Vector2(0.0, 0.5 * Config.TILE)
		EditLog.Kind.CELL:
			var gone: bool = false  # not a hit that breaks nothing, a crop that grows, a door, what is put there
			match e.layer:
				WorldData.Layer.WALL, WorldData.Layer.ORE, WorldData.Layer.FLOOR_PIECE:
					gone = e.value == 0
				WorldData.Layer.VEGETATION:
					gone = grows(d.get_value(e.layer, e.cell)) and not grows(e.value)  # a field stays wet after the harvest
				WorldData.Layer.PLACEABLE:
					gone = GONE.has(e.value)
			if gone and d.get_value(e.layer, e.cell) != e.value:
				return (Vector2(e.cell) + Vector2(0.5, 1.0)) * Config.TILE
	return Vector2.INF


## `p`: the player here (null: none).
func follow(p: Player, delta: float) -> void:
	_look(p)
	for f: Flight in flying.duplicate() as Array[Flight]:
		f.t += delta / SEC
		if p == null or f.t >= 1.0:
			f.pic.queue_free()
			flying.erase(f)
			continue
		f.pic.visible = f.t >= 0.0
		if f.t >= 0.0:
			var way: float = f.t * f.t * (3.0 - 2.0 * f.t)
			var out: bool = f.to.is_finite()
			f.pic.position = _ground.at(f.from.lerp(f.to if out else p.position, way), lerpf(HAND_UP if out else 5.0, HAND_UP, way) + HOP * sin(f.t * PI)) + MapCam.now.turned(Vector3(0.0, 0.0, 0.3))
			if MapCam.now.dotted:
				f.pic.material_override = in_dots(f.pic.texture, 2 if f.t < IN_HAND else 1)
			else:
				f.pic.scale = Vector3.ONE * lerpf(1.0, 0.45, smoothstep(0.6, 1.0, f.t))


func _look(p: Player) -> void:
	var bag: Inventory = p.inventory if p != null else null
	if bag == null:
		_bag = null
		return
	var now: Dictionary[StringName, int] = {}
	for i: int in bag.size():
		var s: ItemStack = bag.stack_at(i)
		if s != null:
			now[s.id] = now.get(s.id, 0) + s.count
	var ms: int = Time.get_ticks_msec()
	if bag == _bag and now != _had:
		for id: StringName in now:
			if now[id] > _had.get(id, 0):
				_more[id] = _more.get(id, 0) + now[id] - _had.get(id, 0)
				_more_at = ms
	_bag = bag
	_had = now
	if ms - _place_at > APART_MSEC:
		_late = 0.0  # he got nothing for it
	if _more.is_empty():
		return
	if ms - _more_at > APART_MSEC:
		_more.clear()
	elif not _places.is_empty() and ms - _place_at <= APART_MSEC:
		var n: int = 0
		for id: StringName in _more:
			for i: int in mini(_more[id], EACH):
				_throw(id, _places[n % _places.size()])
				n += 1
		_more.clear()
		_places.clear()  # what comes next has a place of its own
		_late = 0.0


## Whoever drinks or eats holds it to the mouth until it works (its own figure's hands are empty; but a tall one's may have the bottle: TallFigure.to_mouth).
## At a tall one's it is as fine as he is, a dot of its picture one of his, and is not tipped, which would break its dots.
func drinks(folk: Array[Player]) -> void:
	var on: Dictionary[int, bool] = {}
	for p: Player in folk:
		var id: StringName = p.heard_item()
		if p.action_anim != Config.DRINK_ANIM or not Potions.is_drink(id) or not p.visible or p.held_from_state and may_cast(p.class_id()):
			continue
		var t: float = float(p.action_tick) / maxf(Potions.impact_tick(Config.DRINK_ANIM), 1.0)
		var tall: TallFigure = p.character.tall
		var lift: float = smoothstep(0.0, 0.6, t)
		var there: Vector2 = tall.to_mouth(lift) if tall != null else Vector2.ZERO
		if t >= 1.0 or tall == null and p.character.direction == RigData.Dir.NORTH or not there.is_finite():  # empty; or behind the head
			continue
		var me: int = p.get_instance_id()
		on[me] = true
		if not _drinks.has(me):
			_drinks[me] = _picture(ItemIcons.texture_for(id), DRINK_SIZE)
			_drinks[me].billboard = BaseMaterial3D.BILLBOARD_DISABLED  # it tips
		var side: float = PlayerSim.facing_vector(p.character.direction).x if tall == null else 0.0
		if tall == null:
			there = Vector2(lerpf(9.0, 6.0, lift) * side, -lerpf(8.0, 13.0 if side != 0.0 else 9.5, lift))
		_drinks[me].pixel_size = Ground3D.PX * (DRINK_SIZE if tall == null else TallSheet.DOT)
		_drinks[me].position = _ground.at(Cards3D.between(p), -there.y / MapCam.now.rise) \
			+ MapCam.now.turned(Vector3(there.x * Ground3D.PX, 0.0, 0.0) \
			+ Vector3(0.0, sin(MapCam.now.angle), cos(MapCam.now.angle)) * 1.1)  # as high as the figure's own card is stretched; straight toward the eye: before the body
		_drinks[me].rotation = Vector3(-MapCam.now.angle, MapCam.now.yaw, lift * 1.1 * side)
	for me: int in _drinks.keys():
		if not on.has(me):
			_drinks[me].queue_free()
			_drinks.erase(me)


## Whether that class has a skill that looks as a drink does: of a friend's only the hotbar is known when it begins, so theirs is not shown.
static func may_cast(cls: String) -> bool:
	for slot: int in SkillState.SLOT_COUNT:
		var id: StringName = Skills.kit_skill(cls, slot)
		if not id.is_empty() and Skills.anim(id) == Config.DRINK_ANIM:
			return true
	return false


func _picture(tex: Texture2D, size: float) -> Sprite3D:
	var pic: Sprite3D = Sprite3D.new()
	pic.texture = tex
	pic.pixel_size = Ground3D.PX * size
	pic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pic.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pic.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	pic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hour: float = _hour.call()
	pic.modulate = Color.WHITE.lerp(Color(0.72, 0.7, 0.8), hour)  # no light falls on it: a little darker at night
	add_child(pic)
	return pic


## What draws `icon` in the picture's own dots, `times` as many of them as it has.
static func in_dots(icon: Texture2D, times: int) -> ShaderMaterial:
	var key: Array = [icon, times]
	if not _dots.has(key):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = View3D.shader("res://view3d/fine_icon.gdshader")
		m.set_shader_parameter(&"icon", FineDrops.larger(icon, times))
		_dots[key] = m
	return _dots[key]


func _throw(id: StringName, from: Vector2, to: Vector2 = Vector2.INF) -> void:
	var tex: Texture2D = ItemIcons.texture_for(id)
	if flying.size() >= MOST or tex == null:
		return
	var f: Flight = Flight.new()
	f.pic = _picture(tex, 0.7)
	f.pic.visible = false
	f.from = from + Vector2(randf_range(-4.0, 4.0), 0.0)
	f.to = to
	f.t = -(flying.size() * NEXT if _late == 0.0 else _late + _coming() * NEXT) / SEC
	flying.append(f)


## How many are on their way to the player.
func _coming() -> int:
	return flying.filter(func(f: Flight) -> bool: return not f.to.is_finite()).size()
