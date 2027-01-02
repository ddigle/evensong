class_name TorchThrow
extends RefCounted
## ○ docs/design/gear.md "횃불 던지기": with a torch in hand and Shift down a click throws it at the tile under the mouse, where it stands like one put
## there by hand: a look into a dark room from its door. With a controller the stick that aims, pushed out, is Shift (Pad.pushed_out). It is thrown with the bottle's action (as long, as open to a blow), burns in the air, hurts
## nobody and, thrown, stands by a hand's rules (WorldItems.tile_refusal): what would refuse it says so before it leaves the hand. In a session the
## THROW request names the tile, the host looks at it again and lays it down (Falling); every machine draws its own Flight.

const TORCH: StringName = &"torch"
const NOWHERE: Vector2i = Vector2i(-1, -1)
const WHY_IN_THE_WAY: String = "something stands in the way of the throw"
## PROVISIONAL: after so many throws the name of the torch in hand no longer tells of it (this run's, nothing saved), and how long it does (ms).
const TIPS: int = 3
const TIP_MS: int = 3200
## IMPL (view): the way it flies between two quarter turns.
const TURN_PX: float = 12.0
## Of its node: how far it has turned the way the clock does, TURNS to a whole turn (Flames3D, whose picture of it is finer), and it goes a quarter turn's way
## for each two of those.
const TURNED: StringName = &"turned"
const TURNS: int = 8
## A session (view): so long a Flight that is down waits for the host's word of the torch on its tile (Config.NET_TICK_RATE a second).
const WAIT_TICKS: int = 40
## PROVISIONAL: the keys that throw, the first that no other action of his is on (GameSettings.keys: who dashes with Shift means to dash).
const KEYS: Dictionary[Key, String] = {KEY_SHIFT: "Shift", KEY_CTRL: "Ctrl"}
## IMPL: how far apart as_far looks (world px).
const STEP_PX: float = 4.0


## The throw's key is down, or the controller's stick is pushed out. Who goes the way `way` with the walk's key down walks, as most do who have a torch in hand:
## that click puts it down. He throws standing.
static func wanted(way: Vector2i = Vector2i.ZERO) -> bool:
	if Pad.on:
		return Pad.pushed_out()
	if not KEYS.keys().any(func(k: Key) -> bool: return Input.is_key_pressed(k)):
		return false
	return Input.is_key_pressed(key()) and not (way != Vector2i.ZERO and Input.is_action_pressed(&"walk"))


## Whether this machine's keys have a throw.
static func offered() -> bool:
	return Pad.on or key() != KEY_NONE


## Of KEYS, the one he throws with (KEY_NONE: he has something else on each).
static func key() -> Key:
	for k: Key in KEYS:
		if not GameSettings.ACTIONS.any(func(row: Array) -> bool:
			var action: StringName = row[0]
			return action != &"walk" and on_it(action, k)):
			return k
	return KEY_NONE


## Whether `action` is on key `k`.
static func on_it(action: StringName, k: Key) -> bool:
	return InputMap.action_get_events(action).any(func(e: InputEvent) -> bool:
		var its: InputEventKey = e as InputEventKey
		return its != null and (its.keycode == k or its.physical_keycode == k))


## The tile a throw from `feet` toward `mouse` goes to: the one under the mouse, or the last one that far. NOWHERE: his hand reaches it (a click puts it
## there), or it is his own.
static func aimed(feet: Vector2, mouse: Vector2) -> Vector2i:
	var from: Vector2 = Combat.body_point(feet)
	var c: Vector2i = Aim.cell_of(from + (mouse - from).limit_length(Config.TORCH_THROW_RANGE_PX))
	var off: Vector2i = (c - Aim.feet_cell(feet)).abs()
	return c if maxi(off.x, off.y) > Config.REACH_TILES else NOWHERE


## The same for a controller, whose stick tells a way more than a place: of the tiles on that way, up to where it points, the last one where the torch may go, so
## that it flies into a small room as into a wide one. None of them: aimed (refusal says why).
static func as_far(data: WorldData, feet: Vector2, point: Vector2) -> Vector2i:
	var first: Vector2i = aimed(feet, point)
	var c: Vector2i = first
	var far: float = feet.distance_to(point)
	while c != NOWHERE and not refusal(data, feet, c).is_empty():
		far -= STEP_PX
		c = aimed(feet, feet + (point - feet).limit_length(far))
	return c if c != NOWHERE else first


## Whether some point of the mouse makes a throw from `feet` go to tile `c` (aimed): the host asks it of a tile he is told.
static func reaches(feet: Vector2, c: Vector2i) -> bool:
	var from: Vector2 = Combat.body_point(feet)
	var corner: Vector2 = Vector2(c * Config.TILE)
	var off: Vector2i = (c - Aim.feet_cell(feet)).abs()
	return maxi(off.x, off.y) > Config.REACH_TILES and from.distance_to(from.clamp(corner, corner + Vector2.ONE * Config.TILE)) <= Config.TORCH_THROW_RANGE_PX


## The ticks from the hand at `from` to tile `c`.
static func ticks_to(from: Vector2, c: Vector2i) -> int:
	return maxi(ceili(from.distance_to(middle(c)) / (Config.THROW_SPEED / Config.NET_TICK_RATE) - 0.001), 1)


## The THROW event of one that player slot `slot` threw from `from` at tile `c`, at host tick `tick`: it names the tile by its point nearest the hand, which is
## no farther than a bottle goes (NetProtocol.decode_shots); that one's tile is `c` again (Aim.cell_of).
static func event_of(slot: int, from: Vector2, c: Vector2i, tick: int) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.THROW
	e.item = TORCH
	e.owner = slot
	e.tick = tick
	e.pos = from
	var corner: Vector2 = Vector2(c * Config.TILE)
	e.target = from.clamp(corner, corner + Vector2.ONE * (Config.TILE - 0.25))
	return e


## Why a torch thrown from `feet` may not go to tile `c` ("" = it may).
static func refusal(data: WorldData, feet: Vector2, c: Vector2i) -> String:
	var why: String = WorldItems.tile_refusal(data, c, false)
	if not why.is_empty():
		return why
	return "" if Combat.line_clear(data, Combat.body_point(feet), middle(c)) else WHY_IN_THE_WAY


static func middle(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE


## Where it came down it stands, thrown by who has `inv` with feet at `feet`. Something is there since it left the hand: he has it back (null, he is
## gone: it lies where he stood).
static func land(data: WorldData, c: Vector2i, feet: Vector2, inv: Inventory) -> WorldItems.Outcome:
	var o: WorldItems.Outcome = WorldItems.Outcome.new()
	o.item = TORCH
	o.count = 1
	if WorldItems.tile_refusal(data, c, false).is_empty():
		o.edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TORCH))
	else:
		WorldItems.hand_back(data, feet, inv, TORCH, o)
	return o


## One in the air by the host's rule (SessionHost._step_torches): over map `map`, there in `left` ticks. Thrown by the player `by` of slot `slot`, whose feet
## were at `feet`.
class Falling:
	extends RefCounted
	var map: int
	var cell: Vector2i
	var left: int
	var slot: int
	var by: int
	var feet: Vector2

	func _init(p_map: int, p: Player, p_slot: int, c: Vector2i) -> void:
		map = p_map
		cell = c
		slot = p_slot
		by = p.get_instance_id()
		feet = p.sim_position
		left = TorchThrow.ticks_to(Combat.body_point(feet), c)


## One in the air over `world`, its light with it. `late`: seen only after so many ticks, and then the faster (a friend's: his arm is drawn that far behind).
class Flight:
	extends RefCounted
	var world: GameWorld
	var cell: Vector2i
	var origin: Vector2
	var pos: Vector2
	var node: Node2D
	var light: PointLight2D
	var wait: int = 0
	var speed: float = Config.THROW_SPEED / Config.NET_TICK_RATE
	var down: int = 0  # the ticks since it was there
	var from_hand: Vector2  # CombatView.thrown_aside

	func _init(p_world: GameWorld, from: Vector2, c: Vector2i, late: int = 0, aside: Vector2 = Vector2.ZERO) -> void:
		world = p_world
		cell = c
		origin = from
		from_hand = aside
		pos = from
		node = Node2D.new()
		node.name = &"ThrownTorch"
		node.set_meta(TURNED, 0)
		var picture: Sprite2D = Sprite2D.new()
		picture.name = &"Sprite"
		picture.texture = ItemIcons.texture_for(TORCH)
		picture.light_mask = Config.LIGHT_LAYER_ACTORS
		picture.material = FixtureView.unshaded_material()
		node.add_child(picture)
		world.entities.add_child(node)
		light = TorchLight.make(Config.TORCH_LIGHT_RADIUS_PX, Config.TORCH_LIGHT_ENERGY, from)
		light.name = &"ThrownTorchLight"
		world.lighting.torches.add_child(light)  # by day it is as dim as the others there
		if late > 0:
			var ticks: int = TorchThrow.ticks_to(from, c)
			wait = mini(late, ticks / 2)
			speed = from.distance_to(TorchThrow.middle(c)) / (ticks - wait)
		_show()

	## One tick; true: it is there.
	func step() -> bool:
		if not is_instance_valid(world) or not is_instance_valid(node):
			return true
		wait -= 1
		if wait >= 0:
			_show()
			return false
		pos = pos.move_toward(TorchThrow.middle(cell), speed)
		_show()
		return pos.is_equal_approx(TorchThrow.middle(cell))

	## A session's, each tick: true when nothing of it is to be seen any more. It is down and the torch the host put there stands, or none came (he refused it).
	func over() -> bool:
		if not step():
			return false
		down += 1
		return not is_instance_valid(world) or world.data == null or down > WAIT_TICKS \
			or world.data.get_value(WorldData.Layer.PLACEABLE, cell) == WorldData.PLACEABLE_TORCH

	## 0..1 of its way.
	func progress() -> float:
		return clampf(origin.distance_to(pos) / maxf(origin.distance_to(TorchThrow.middle(cell)), 1.0), 0.0, 1.0)

	## It comes down to the foot of its tile, never under it: the 3D view's floor would hide that much of it.
	func _show() -> void:
		var picture: Sprite2D = node.get_node(^"Sprite") as Sprite2D
		var t: float = progress()
		node.position = (pos + Vector2(0.0, (Config.TILE / 2.0 - 1.0) * t)).round()
		picture.position = Vector2(0.0, -roundf(lerpf(Config.SHOT_DRAW_LIFT_PX, picture.texture.get_height() / 2.0, t) + Config.THROW_ARC_PX * sin(t * PI))) \
			+ CombatView.eased(from_hand, origin, pos, TorchThrow.middle(cell)).round()
		var way: int = 1 if MapCam.now.in_picture(TorchThrow.middle(cell) - origin).x >= 0.0 else -1
		picture.rotation = way * int(origin.distance_to(pos) / TURN_PX) % 4 * PI / 2.0
		node.set_meta(TURNED, way * int(origin.distance_to(pos) / TURN_PX * TURNS / 4.0))
		picture.visible = not Flames3D.draws()
		light.position = pos + FixtureView.torch_light_off()
		node.visible = wait <= 0
		light.visible = node.visible

	func gone() -> void:
		for n: Node in [node, light] as Array[Node]:
			if is_instance_valid(n):
				n.get_parent().remove_child(n)
				n.free()
