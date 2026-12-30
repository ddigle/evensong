class_name Lighting
extends Node2D
## Evening darkness + the altar light, toggled together (F4, action toggle_evening; --no-evening
## starts with them off). M1 has one constant evening, no day/night cycle: the surface light is an
## open question (? gameplay-design §3.1), so the colour is provisional (Config.EVENING_COLOR).
##   Evening    CanvasModulate (multiplies the whole canvas; unshaded items such as flames skip it)
##   AltarLight light/altar_light.gd
##   Torches    M3a: the lights of placed torches and wall torches (world/fixture_view.gd adds them),
##              on and off with the darkness
## M3a: each map has its own GameWorld and so its own Lighting; only the shown map's darkness applies
## (a hidden CanvasModulate is not applied), and F4 goes to the shown one. The dungeon uses
## Config.DUNGEON_DARK_COLOR (set_dark_color) and has no altar light.
## 2-3 (● gameplay-design §3.1 R70 day and night): the game (2-4a: in a session too) drives the surface's Lighting from its clock (show_daylight: the darkness
## colour, the altar light's energy, the torches' share by DayClock). One nobody drives (a client before the host's first word, the map view, the render checks)
## stays the M1 evening exactly. F4 still turns the darkness and the lights off and on.

var evening: CanvasModulate
var altar_light: AltarLight
var torches: Node2D
var evening_on: bool = true
## 2-3: the darkness last shown by show_daylight (-1 = never: the M1 evening) and the torch lights it was shown with.
var daylight_shown: float = -1.0
var _torches_shown: int = -1


func _init() -> void:
	evening = CanvasModulate.new()
	evening.name = &"Evening"
	evening.color = Config.EVENING_COLOR
	add_child(evening)
	altar_light = AltarLight.new()
	altar_light.name = &"AltarLight"
	add_child(altar_light)
	torches = Node2D.new()
	torches.name = &"Torches"
	add_child(torches)


func setup(zone: SafeZone, on: bool = true) -> void:
	altar_light.setup(zone)
	set_evening(on)


## Evening darkness and the altar light on / off together (off = the art's own colours).
func set_evening(on: bool) -> void:
	evening_on = on
	evening.visible = on
	altar_light.set_lit(on)
	torches.visible = on


## The darkness's colour (the surface's evening, or the dungeon's dark).
func set_dark_color(color: Color) -> void:
	evening.color = color


## 2-3: the surface's light at darkness `d` (DayClock: 0 day .. 1 night): the darkness colour, the altar light's energy, each torch's and
## lantern's share of its own energy (kept on the light as meta the first time). Cheap when nothing changed.
## One that burns otherwise than the hour has it keeps that as meta `burns` (VillageView.show_lamps, which then asks for `_torches_shown` anew: again()).
func show_daylight(d: float) -> void:
	if d == daylight_shown and torches.get_child_count() == _torches_shown:
		return
	daylight_shown = d
	_torches_shown = torches.get_child_count()
	evening.color = DayClock.color_at(d)
	altar_light.set_energy(DayClock.altar_energy_at(d))
	var share: float = DayClock.torch_scale_at(d)
	for child: Node in torches.get_children():
		var l: PointLight2D = child as PointLight2D
		if l == null:
			continue
		if not l.has_meta(&"own_energy"):
			l.set_meta(&"own_energy", l.energy)
		var own: float = l.get_meta(&"own_energy")
		var burns: float = l.get_meta(&"burns", 1.0)
		l.energy = own * share * burns
		l.enabled = share > 0.0  # R92: by day none of them is drawn (the oak village alone has some twenty)


## The next show_daylight looks at every light, though the hour is the same.
func again() -> void:
	_torches_shown = -1


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return  # another map is shown (M3a)
	if event.is_action_pressed("toggle_evening"):
		set_evening(not evening_on)
		get_viewport().set_input_as_handled()
