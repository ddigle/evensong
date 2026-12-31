class_name TargetMarker
extends Node2D
## The aimed tile (M2a): four corner brackets on the 16 px tile the local player's tool would hit
## (Player.aim_cell, actors/aim.gd). Drawn in code in brief §4 colours: faith gold brackets with an
## ash black inner edge, no cool greys. Unshaded so the evening does not hide it (like the debug
## lines). Main puts it between the ground and the y-sorted entities, so characters cover it.
## Shown while the player aims and the tile is on the map (IMPL); while a body action plays it marks
## the action's tile (Player.action_cell), which the mouse no longer moves.
## A torch to be thrown (TorchThrow): the tile it goes to, with a dot in its middle; where it may not go, all of it red (REFUSED).

const GOLD: Color = Color8(0xf4, 0xc9, 0x5d)   # brief §4 faith
const EDGE: Color = Color8(0x1a, 0x17, 0x14)   # brief §4 base (ash black)
const REFUSED: Color = Color8(0xc8, 0x46, 0x34)  ## lighter than BuildGhost.RED: thin lines of that are lost on a dungeon's dark brick
## Bracket arm length in px (corner pixel included).
const ARM: int = 4
enum Look { AIM, THROW, REFUSED }

var player: Player
var map_cells: Vector2i = Vector2i.ZERO
var look: Look = Look.AIM
var _bare: bool = false  # AimMark3D shows it (MapCam.dotted)


func _init() -> void:
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = mat
	visible = false


func _process(_delta: float) -> void:
	refresh()


## Follows the player's aim now (Main also calls it after setting things up). While a body action
## plays it stays on the action's tile (the target is fixed when the action starts), not on the mouse.
func refresh() -> void:
	var on: bool = player != null and is_instance_valid(player) and player.controls and (player.aim_active or player.throw_cell != TorchThrow.NOWHERE)
	var cell: Vector2i = Vector2i.ZERO
	var now: Look = Look.AIM
	if on:
		cell = player.action_cell if player.action_anim >= 0 else player.aim_cell
		if player.action_anim >= 0:
			now = Look.THROW if player.action_item == TorchThrow.TORCH else Look.AIM
		elif player.throw_cell != TorchThrow.NOWHERE:
			cell = player.throw_cell
			now = Look.THROW if TorchThrow.refusal(player.data, player.sim_position, cell).is_empty() else Look.REFUSED
	if now != look:
		look = now
		queue_redraw()
	if on and map_cells != Vector2i.ZERO:
		on = cell.x >= 0 and cell.y >= 0 and cell.x < map_cells.x and cell.y < map_cells.y
	visible = on
	if _bare != MapCam.now.dotted:
		_bare = not _bare
		queue_redraw()
	if on:
		position = Vector2(cell * Config.TILE)


## Pixels of the marker inside its 16x16 tile, as two lists: gold and edge (tests compare the
## drawing against these).
static func pixels(p_look: Look = Look.AIM) -> Array[Array]:
	var gold: Array[Vector2i] = []
	var edge: Array[Vector2i] = []
	if p_look != Look.AIM:
		for y: int in range(-2, 2):
			for x: int in range(-2, 2):
				var inside: bool = x in [-1, 0] and y in [-1, 0]
				(gold if inside else edge).append(Vector2i(x, y) + Vector2i.ONE * (Config.TILE / 2))
	var t: int = Config.TILE - 1
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var sx: int = 1 if corner.x == 0 else -1
		var sy: int = 1 if corner.y == 0 else -1
		var o: Vector2i = Vector2i(corner.x * t, corner.y * t)
		for i: int in ARM:
			_add_unique(gold, o + Vector2i(sx * i, 0))
			_add_unique(gold, o + Vector2i(0, sy * i))
		for i: int in range(1, ARM + 1):
			_add_unique(edge, o + Vector2i(sx * i, sy))
			_add_unique(edge, o + Vector2i(sx, sy * i))
	return [gold, edge]


static func _add_unique(list: Array[Vector2i], p: Vector2i) -> void:
	if not list.has(p):
		list.append(p)


func _draw() -> void:
	if _bare:
		return
	var px: Array[Array] = pixels(look)
	for p: Vector2i in px[1]:
		draw_rect(Rect2(Vector2(p), Vector2.ONE), EDGE)
	for p: Vector2i in px[0]:
		draw_rect(Rect2(Vector2(p), Vector2.ONE), color_of(look))


static func color_of(p_look: Look) -> Color:
	return REFUSED if p_look == Look.REFUSED else GOLD
