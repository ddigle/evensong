class_name Flat3D
extends Node
## R96 (view only): what the game draws lying on the ground, as a picture for the 3D floor. A second look at the same 2D canvas, a window of it
## round the camera at 1 px a px, seen without what stands (that is Cards3D's and Solids3D's) and without the 2D light. `above` is the same window
## with only what the game draws above everything that stands (damage numbers, sparks).
## `signs` is it again with only what the game draws unshaded on the ground (a boss's warnings, the target, a piece to be put down where Ghost3D does not lay
## it): the floor shows that as it is drawn, however dark it is.
## Who shows where goes by CanvasItem.visibility_layer (WORLD ..), which nothing else in the game uses.

const WORLD: int = 1 << 10
const UNDER: int = 1 << 11
const ABOVE: int = 1 << 12
const NOWHERE: int = 1 << 13
const SIGNS: int = 1 << 14
## The window (px; larger where the game's view is, fit()) and how much more of it lies up the screen, where the camera sees farther. PROVISIONAL (measured on the old maps'
## camera; for a new map's they are worked out, MapCam.reach).
const SIZE: Vector2i = Vector2i(1024, 640)
const UP_PX: int = 70
const VIEW: Vector2 = Vector2(512.0, 288.0)  # what those are for
const ASH_DOTS: String = "res://art/fable/ash_dots_f01.png"
const MEADOW_DOTS: String = "res://art/fable/meadow_dots_f01.png"
const SOIL_DOTS: String = "res://art/fable/soil_dots_f01.png"

var under: SubViewport
var above: SubViewport
var signs: SubViewport
## Whether anything was drawn on `signs` in the frame before: else what gives way to a warning need not ask for one, dot by dot. A warning so is a frame old
## when they do.
var any: bool = true
var corner: Vector2 = Vector2.ZERO
var size: Vector2i = SIZE
## `above`'s: another one where its px are not the ground's (Cards3D.written). A new map's `above` is as large as the drawn picture (write).
var above_corner: Vector2 = Vector2.ZERO
var scale: float = 1.0
var _reach: Rect2 = Rect2()  # a new map's: what the window is for, round the player's place


func _init() -> void:
	name = &"Flat3D"
	under = _window(UNDER)
	above = _window(ABOVE)
	above.transparent_bg = true
	signs = _window(SIGNS)
	signs.transparent_bg = true


func _window(layer: int) -> SubViewport:
	var v: SubViewport = SubViewport.new()
	v.size = SIZE
	v.disable_3d = true
	v.transparent_bg = layer == UNDER
	v.canvas_cull_mask = 1 | WORLD | layer
	v.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	v.snap_2d_transforms_to_pixel = true
	v.snap_2d_vertices_to_pixel = true
	v.gui_disable_input = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	return v


## For a view of `view` px; true: the window changed.
func fit(view: Vector2) -> bool:
	if MapCam.now.share > 0.0:
		var seen: Rect2 = MapCam.now.reach(view)
		if seen == _reach:
			return false
		_reach = seen
		return _size(Vector2i((seen.grow(MapCam.SPARE_PX).size / 2.0).ceil()) * 2)
	var k: float = maxf(maxf(view.x / VIEW.x, view.y / VIEW.y), 1.0)
	if is_equal_approx(k, scale):
		return false
	scale = k
	return _size(Vector2i((Vector2(SIZE) * k / 2.0).ceil()) * 2)


func _size(px: Vector2i) -> bool:
	size = px
	under.size = size
	if not _reach.has_area():
		above.size = size
	signs.size = size
	return true


func look_at_canvas(w: World2D) -> void:
	under.world_2d = w
	above.world_2d = w
	signs.world_2d = w


## The window round world px `center`, `above`'s round `above_center`. On a deeper map (Ground3D.per_px) the camera sees more px, most of them up the
## screen: the window has room enough for that at A = 1, it only lies farther up.
func follow(center: Vector2, above_center: Vector2) -> void:
	corner = (center - Vector2(size) / 2.0 - Vector2(0.0, UP_PX * scale * Ground3D.per_px())).round()
	above_corner = (above_center - Vector2(size) / 2.0 - Vector2(0.0, UP_PX * scale)).round()
	if _reach.has_area():
		corner = (center + _reach.position - Vector2.ONE * MapCam.SPARE_PX).round()
	under.canvas_transform = Transform2D(0.0, -corner)
	signs.canvas_transform = Transform2D(0.0, -corner)
	if not _reach.has_area():
		above.canvas_transform = Transform2D(0.0, -above_corner)
	any = RenderingServer.get_rendering_device() == null or RenderingServer.viewport_get_render_info(signs.get_viewport_rid(),
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME) > 0  # what else draws may not count


## To what shows the signs themselves (signed.gdshaderinc): their picture, and whether its px are larger than the dots of what is seen.
func lend_signs(m: ShaderMaterial) -> void:
	m.set_shader_parameter(&"signs", signs.get_texture())
	m.set_shader_parameter(&"signs_fine", MapCam.now.dotted)


## To a floor above ground: the corrupted land's own dots, and those of the floor pieces of `builds`, where the flat picture has one colour for them (GroundView.run_wild,
## BuildView.run_paved).
func lend_ash(m: ShaderMaterial, builds: BuildView, fields: FieldView) -> void:
	m.set_shader_parameter(&"slabs", Walls3D.sheet() if MapCam.now.dotted else null)
	m.set_shader_parameter(&"paved", builds.paved)
	m.set_shader_parameter(&"tilled", fields.tilled)
	m.set_shader_parameter(&"soil_dots", load(SOIL_DOTS) as Texture2D if MapCam.now.dotted else null)
	m.set_shader_parameter(&"ash_fine", MapCam.now.dotted)
	m.set_shader_parameter(&"ash_dots", load(ASH_DOTS) as Texture2D if MapCam.now.dotted else null)


## What the shaders with warned.gdshaderinc in them go by, for this frame.
func tell_signs(to: Array[ShaderMaterial]) -> void:
	for m: ShaderMaterial in to:
		m.set_shader_parameter(&"signs", signs.get_texture())
		m.set_shader_parameter(&"flat_at", corner)
		m.set_shader_parameter(&"flat_size", Vector2(size))
		m.set_shader_parameter(&"signs_any", any)


## A new map's upper picture: a px of the drawn picture for each of its own, `big` of them to a px of the game's, from world px `sheet`'s corner on. What is
## written there may stand between two px of the game's (Cards3D.up_of), so nothing is moved to whole ones.
func write(sheet: Rect2, big: float) -> void:
	var px: Vector2i = Vector2i(sheet.size)
	if above.size != px:
		above.size = px
	above.snap_2d_transforms_to_pixel = false
	above_corner = sheet.position
	above.canvas_transform = Transform2D(Vector2(big, 0.0), Vector2(0.0, big), -(above_corner * big).round())
