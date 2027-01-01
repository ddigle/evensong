class_name AltarRaise
extends Node2D
## 2-3 (● gameplay-design §7 R79, view only): the moment the altar goes up a tier. Drawn unshaded (it reads in the evening):
##   Ring    a ring of light running over the ground from the altar's middle to the new light's edge over Config.ALTAR_RAISE_RING_TICKS,
##           fast first, slowing at the edge, with a thin trail of motes behind it (pixels in code, the prayer's and the purification's gold
##           and ivory). PurifyView's cleansed tiles flash as it passes them (arrives), and the altar's light grows with it from the old
##           light's edge (`light`, `from_radius`; the safe zone itself is the new one at once).
##   Flare   the one-shot strip over the raised altar (FLARE, PixelLab vfx_workbench: assets/concept/04-env/fable-structures): cells of
##           FLARE_CELL side by side, a cell's middle on the footprint's middle, over Config.ALTAR_RAISE_FLARE_TICKS. Only at tier 2 (it is cut to
##           that picture).
## Through a camera of whole dots (MapCam.dotted) the 3D view draws both (Raise3D) and this only keeps their time.
## GameWorld.show_altar_raise puts one under the characters (the flare goes over them) and it frees itself when both are over. Ages advance
## one per physics tick (`auto_tick`; tests advance() by hand). Nothing the simulation, the wire or a save sees.

const FLARE: Texture2D = preload("res://art/fable/altar_raise_f01.png")
const FLARE_CELL: Vector2i = Vector2i(144, 176)
## IMPL: flashes at most this old belong to this raise (a client's edits come a few ticks before the world message that tells the tier).
const FRESH_TICKS: int = 12
## IMPL: the ring starts this far out (px, the altar's own rim), its trail is this many fainter rings this far apart, one mote every this many px.
const START_PX: float = 20.0
const TRAIL: int = 3
const TRAIL_STEP: float = 7.0
const MOTE_STEP: float = 9.0

var auto_tick: bool = true
var radius: float = 0.0
## Below 0: it waits (hold()).
var age: int = 0
## The altar's light and how far it reached before (px); null: it stays as it is.
var light: AltarLight = null
var from_radius: float = 0.0
## Called once when a held raise starts (the altar's new picture).
var on_start: Callable = Callable()
## Null: no flare (not the picture it is cut to).
var flare: Sprite2D = null
var whole: bool = false  # the last tier's
## R93: where the halo of the altar shown is from that picture's (Altar.halo_shift; invalid: right there).
var halo_shift: Callable = Callable()


func _init(at: Vector2, p_radius: float, with_flare: bool) -> void:
	name = &"AltarRaise"
	position = at
	radius = p_radius
	whole = with_flare
	material = Altar.unshaded_material()
	if with_flare:
		flare = Sprite2D.new()
		flare.name = &"Flare_altar"  # Cards3D.OVERLAYS
		flare.texture = FLARE
		flare.hframes = FLARE.get_width() / FLARE_CELL.x
		flare.material = Altar.unshaded_material()
		flare.z_index = 1  # over the altar and whoever stands at it
		add_child(flare)


func _physics_process(_delta: float) -> void:
	if auto_tick:
		advance(1)


## Hangs the flare among the figures (`on`): it stands over the altar, and the ring alone lies on the ground (View3D paints the ground flat).
func stand(on: Node2D) -> void:
	if flare == null:
		return
	remove_child(flare)
	flare.position = position
	on.add_child(flare, true)


func _exit_tree() -> void:
	if is_instance_valid(flare) and flare.get_parent() != self:
		flare.queue_free()
		flare = null
	_start()
	if light != null and is_instance_valid(light):
		light.show_reach(radius)


## The moment waits `ticks` (the camera is on its way to the altar, GameWorld.hold_altar_raise), then `start` is called and it plays.
func hold(ticks: int, start: Callable) -> void:
	age = -ticks
	on_start = start
	advance(0)


func _start() -> void:
	if on_start.is_valid():
		on_start.call()
	on_start = Callable()


func advance(n: int) -> void:
	age += n
	if age >= 0:
		_start()
	if light != null and is_instance_valid(light):
		light.show_reach(maxf(reach(age), from_radius))
	if flare != null:
		flare.visible = age >= 0 and age < Config.ALTAR_RAISE_FLARE_TICKS and not MapCam.now.dotted
		if halo_shift.is_valid():
			var at: Vector2 = halo_shift.call()
			flare.offset = at
		flare.frame = clampi(age * flare.hframes / Config.ALTAR_RAISE_FLARE_TICKS, 0, flare.hframes - 1)
	queue_redraw()
	if over() and auto_tick:
		queue_free()


func over() -> bool:
	return age >= Config.ALTAR_RAISE_RING_TICKS and (flare == null or age >= Config.ALTAR_RAISE_FLARE_TICKS)


## How far out the ring is `ticks` after the raise (px; it slows as it nears the light's edge).
func reach(ticks: int) -> float:
	var t: float = clampf(float(ticks) / Config.ALTAR_RAISE_RING_TICKS, 0.0, 1.0)
	return START_PX + (radius - START_PX) * (1.0 - (1.0 - t) * (1.0 - t))


## Ticks until the ring reaches tile `c` (past the light's edge: its last tick).
func arrives(c: Vector2i) -> int:
	var far: float = ((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE).distance_to(position)
	var k: float = clampf((far - START_PX) / maxf(radius - START_PX, 1.0), 0.0, 1.0)
	return roundi((1.0 - sqrt(1.0 - k)) * Config.ALTAR_RAISE_RING_TICKS)


func _draw() -> void:
	if age < 0 or age >= Config.ALTAR_RAISE_RING_TICKS or MapCam.now.dotted:
		return
	var r: float = reach(age)
	var left: float = 1.0 - float(age) / Config.ALTAR_RAISE_RING_TICKS
	var strength: float = minf(left * 3.0, 1.0)  # whole, then gone over the last third
	_ring(r, 1.0, 2, Color(PurifyView.GOLD, strength))
	_ring(r - 2.0, 1.0, 1, Color(PurifyView.IVORY, strength * 0.8))
	for i: int in TRAIL:
		_ring(r - TRAIL_STEP * (i + 1), MOTE_STEP * (i + 1), 1, Color(PurifyView.GOLD, strength * (0.6 - 0.15 * i)))


## Squares of `size` px every `step` px round the ring of radius `r` (whole pixels).
func _ring(r: float, step: float, size: int, color: Color) -> void:
	if r < START_PX:
		return
	var n: int = maxi(ceili(TAU * r / step), 8)
	for i: int in n:
		var a: float = TAU * i / n
		draw_rect(Rect2((Vector2(cos(a), sin(a)) * r).round(), Vector2(size, size)), color)
