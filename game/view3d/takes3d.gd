class_name Takes3D
extends Node3D
## View only: what the player takes from the world (picks up, picks, mines, fells, takes down) hops off its place and flies into their hands.
## Seen from two things that come in either order, offline and in a session: the edit that took it away, and the bag that holds more.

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

var flying: Array[Flight] = []
var _ground: Ground3D
var _hour: Callable
var _bag: Inventory
var _had: Dictionary[StringName, int] = {}
var _place: Vector2 = Vector2.INF  # where something was taken last
var _place_at: int = -APART_MSEC
var _more: Dictionary[StringName, int] = {}  # what came into the bag and has no place yet
var _more_at: int = 0


class Flight:
	extends RefCounted
	var pic: Sprite3D
	var from: Vector2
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
		v.takes._place = at
		v.takes._place_at = Time.get_ticks_msec()


## The foot (world px) of what edit `e` may take from `d`; INF: it takes nothing.
static func place_of(d: WorldData, e: EditLog.WorldEdit) -> Vector2:
	match e.kind:
		EditLog.Kind.DROP_REMOVE, EditLog.Kind.DROP_PUT:  # some of it, too, when the bag is full
			var lies: WorldData.Drop = d.drops.get(e.drop.id if e.kind == EditLog.Kind.DROP_PUT and e.drop != null else e.drop_id)
			if lies != null and (e.kind == EditLog.Kind.DROP_REMOVE or e.drop.count < lies.count):
				return Vector2(lies.pos) + Vector2(0.0, 0.5 * Config.TILE)
		EditLog.Kind.CELL:
			if e.layer != WorldData.Layer.FLOOR and e.layer != WorldData.Layer.CORRUPTION:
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
			f.pic.position = _ground.at(f.from.lerp(p.position, way), lerpf(5.0, HAND_UP, way) + HOP * sin(f.t * PI)) + Vector3(0.0, 0.0, 0.3)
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
	if _more.is_empty():
		return
	if ms - _more_at > APART_MSEC:
		_more.clear()
	elif _place.is_finite() and ms - _place_at <= APART_MSEC:
		for id: StringName in _more:
			for i: int in mini(_more[id], EACH):
				_throw(id)
		_more.clear()


func _throw(id: StringName) -> void:
	var tex: Texture2D = ItemIcons.texture_for(id)
	if flying.size() >= MOST or tex == null:
		return
	var f: Flight = Flight.new()
	f.pic = Sprite3D.new()
	f.pic.texture = tex
	f.pic.pixel_size = Ground3D.PX * 0.7
	f.pic.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f.pic.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	f.pic.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	f.pic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hour: float = _hour.call()
	f.pic.modulate = Color.WHITE.lerp(Color(0.72, 0.7, 0.8), hour)  # no light falls on it: a little darker at night
	f.pic.visible = false
	f.from = _place + Vector2(randf_range(-4.0, 4.0), 0.0)
	f.t = -flying.size() * NEXT / SEC
	add_child(f.pic)
	flying.append(f)
