class_name TorchThrow
extends RefCounted
## ○ docs/design/gear.md "횃불 던지기": with a torch in hand and Shift down a click throws it at the tile under the mouse, where it stands like one put
## there by hand: a look into a dark room from its door. It is thrown with the bottle's action (as long, as open to a blow), burns in the air, hurts
## nobody and, thrown, stands by a hand's rules (WorldItems.tile_refusal): what would refuse it says so before it leaves the hand. Offline only: in a
## session a click puts it down as ever. No controller's button yet.

const TORCH: StringName = &"torch"
const NOWHERE: Vector2i = Vector2i(-1, -1)
const WHY_IN_THE_WAY: String = "something stands in the way of the throw"
## PROVISIONAL: after so many throws the name of the torch in hand no longer tells of it (this run's, nothing saved), and how long it does (ms).
const TIPS: int = 3
const TIP_MS: int = 3200
## IMPL (view): the way it flies between two quarter turns.
const TURN_PX: float = 12.0


## Shift is down, and nothing else is on it (GameSettings.keys: who dashes with Shift means to dash).
static func wanted() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) and offered()


## Whether this machine's keys have a throw.
static func offered() -> bool:
	if Pad.on:
		return false
	for row: Array in GameSettings.ACTIONS:
		var action: StringName = row[0]
		for e: InputEvent in InputMap.action_get_events(action):
			var key: InputEventKey = e as InputEventKey
			if key != null and (key.keycode == KEY_SHIFT or key.physical_keycode == KEY_SHIFT):
				return false
	return true


## The tile a throw from `feet` toward `mouse` goes to: the one under the mouse, or the last one that far. NOWHERE: his hand reaches it (a click puts it
## there), or it is his own.
static func aimed(feet: Vector2, mouse: Vector2) -> Vector2i:
	var from: Vector2 = Combat.body_point(feet)
	var c: Vector2i = Aim.cell_of(from + (mouse - from).limit_length(Config.TORCH_THROW_RANGE_PX))
	var off: Vector2i = (c - Aim.feet_cell(feet)).abs()
	return c if maxi(off.x, off.y) > Config.REACH_TILES else NOWHERE


## Why a torch thrown from `feet` may not go to tile `c` ("" = it may).
static func refusal(data: WorldData, feet: Vector2, c: Vector2i) -> String:
	var why: String = WorldItems.tile_refusal(data, c, false)
	if not why.is_empty():
		return why
	return "" if Combat.line_clear(data, Combat.body_point(feet), middle(c)) else WHY_IN_THE_WAY


static func middle(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE


## Where it came down it stands, thrown by who has `inv` with feet at `feet`. Something is there since it left the hand: he has it back.
static func land(data: WorldData, c: Vector2i, feet: Vector2, inv: Inventory) -> WorldItems.Outcome:
	var o: WorldItems.Outcome = WorldItems.Outcome.new()
	o.item = TORCH
	o.count = 1
	if WorldItems.tile_refusal(data, c, false).is_empty():
		o.edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TORCH))
	else:
		WorldItems.hand_back(data, feet, inv, TORCH, o)
	return o


## One in the air over `world`, its light with it.
class Flight:
	extends RefCounted
	var world: GameWorld
	var cell: Vector2i
	var origin: Vector2
	var pos: Vector2
	var node: Node2D
	var light: PointLight2D

	func _init(p_world: GameWorld, from: Vector2, c: Vector2i) -> void:
		world = p_world
		cell = c
		origin = from
		pos = from
		node = Node2D.new()
		node.name = &"ThrownTorch"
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
		_show()

	## One tick; true: it is there.
	func step() -> bool:
		pos = pos.move_toward(TorchThrow.middle(cell), Config.THROW_SPEED / Config.NET_TICK_RATE)
		if not is_instance_valid(world):
			return true
		_show()
		return pos.is_equal_approx(TorchThrow.middle(cell))

	## 0..1 of its way.
	func progress() -> float:
		return clampf(origin.distance_to(pos) / maxf(origin.distance_to(TorchThrow.middle(cell)), 1.0), 0.0, 1.0)

	## It comes down to the foot of its tile, never under it: the 3D view's floor would hide that much of it.
	func _show() -> void:
		var picture: Sprite2D = node.get_node(^"Sprite") as Sprite2D
		var t: float = progress()
		node.position = (pos + Vector2(0.0, (Config.TILE / 2.0 - 1.0) * t)).round()
		picture.position = Vector2(0.0, -roundf(lerpf(Config.SHOT_DRAW_LIFT_PX, picture.texture.get_height() / 2.0, t) + Config.THROW_ARC_PX * sin(t * PI)))
		var turns: int = int(origin.distance_to(pos) / TURN_PX)
		picture.rotation = (turns if TorchThrow.middle(cell).x >= origin.x else -turns) % 4 * PI / 2.0
		light.position = pos + FixtureView.torch_light_off()

	func gone() -> void:
		for n: Node in [node, light] as Array[Node]:
			if is_instance_valid(n):
				n.get_parent().remove_child(n)
				n.free()
