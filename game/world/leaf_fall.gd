class_name LeafFall
extends Node2D
## R93 (view only): leaves on the wind over the new set's surface, three px each, stepped by the wall clock: the same field of them repeats every FIELD
## px of the world, so they stay where they are while the camera moves. Only those on the screen are drawn, and none over ash.

## PROVISIONAL (not in docs; the approved picture's: 90 on 896 x 640 px): a field, how many in it, how long one falls, its way and sway, how often it is redrawn.
const FIELD: Vector2 = Vector2(896.0, 640.0)
const LEAVES: int = 90
const LIFE_MS: int = 5280
const STEP_MS: int = 55
const WAY: Vector2 = Vector2(70.0, 80.0)
const SWAY_PX: float = 6.0
const COLORS: Array[Color] = [Color8(0xe9, 0x9e, 0x4d), Color8(0xcc, 0x86, 0x30), Color8(0xbf, 0x5e, 0x3d)]
const FLAT: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]
const EDGE: Array[Vector2] = [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]

var data: WorldData
var _step: int = -1


func _init() -> void:
	name = &"Leaves"
	process_priority = 2
	light_mask = Config.LIGHT_LAYER_WORLD


func setup(p_data: WorldData) -> void:
	data = p_data
	visible = ArtStyle.fable and data.map_id == Config.MAP_SURFACE


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY:
		set_process(is_visible_in_tree())


func _process(_delta: float) -> void:
	var s: int = Time.get_ticks_msec() / STEP_MS
	if s != _step:
		_step = s
		queue_redraw()


func _draw() -> void:
	if data == null:
		return
	var view: Rect2 = get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	for i: int in LEAVES:
		var life: int = _step * STEP_MS + int(WangTable.hash01(i, 71) * LIFE_MS)
		var u: float = float(posmod(life, LIFE_MS)) / LIFE_MS
		var round_no: int = life / LIFE_MS
		var at: Vector2 = Vector2(WangTable.hash01(i, round_no * 2 + 1), WangTable.hash01(i, round_no * 2 + 2)) * FIELD + Vector2(sin(u * 18.85) * SWAY_PX, 0.0) + WAY * u
		at = (view.position + Vector2(fposmod(at.x - view.position.x, FIELD.x), fposmod(at.y - view.position.y, FIELD.y))).floor()
		if not view.has_point(at) or data.terrain_at(Vector2i(at) / Config.TILE) == Terrain.ASH:
			continue
		for q: Vector2 in FLAT if (int(u * 16.0) + i) % 4 < 2 else EDGE:
			draw_rect(Rect2(at + q, Vector2.ONE), COLORS[i % COLORS.size()])
