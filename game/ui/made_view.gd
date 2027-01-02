class_name MadeView
extends Control
## View only (docs/design/gear.md 발굴 "만드는 것이 보인다"): what is made hops off its row in the crafting window and lands in the slot of the bag it went
## to, and the row answers as its station does: sparks at the anvil, chips at the workbench, steam over food. Over every window: he looks at the row he
## pressed and at his bag. Till it lands its slot shows what it held before (waiting). Told by the bag, as the sound is (Hud._sounds), so it is the same in
## a session, once the host has made it.

## Its slot shows what it holds from now on.
signal landed
## The first blow is over (show_first): now the one for the thing itself.
signal struck

## PROVISIONAL (by eye), all of it. The flight: how long (ms), how high its hop (px), how long the slot stays lit after it, a piece of gear's the longer.
const FLY_MS: int = 380
const HOP_PX: float = 22.0
const LAND_MS: int = 260
const LAND_GEAR_MS: int = 520
const STEP_MS: float = 50.0
## What was made first for it (Crafting.Chain) is lit in the row so long (ms) before it sets out itself: two blows, one after the other. Longer than the least
## time between two sounds of the anvil (SfxTable, 260).
const FIRST_MS: float = 320.0
## Its shadow, so that it is not lost over the ground.
const SHADE: Color = Color(0.0, 0.0, 0.0, 0.45)
const SHADE_AT: Vector2 = Vector2(1.0, 2.0)
## What flies off the row at once: how many, how long (ms).
const SPECKS: int = 9
const SPECK_MS: int = 460
## The answers: how fast they fly (px/s), what pulls them down (px/s2, below 0: they rise), how wide about straight up (radians), their colour and, with
## a second, that of every other one. `of`: what the larger half of them are, if not a stroke (Speck.cells).
const RING: Array[Vector2] = [Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]
const CROSS: Array[Vector2] = [Vector2(0, 0), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]
const SPARKS: Dictionary = {"speed": 95.0, "pull": 260.0, "wide": 1.3, "colours": [Color(1.0, 0.62, 0.22), Color(1.0, 0.86, 0.5)]}
const CHIPS: Dictionary = {"speed": 70.0, "pull": 280.0, "wide": 1.2, "colours": [Color(0.72, 0.52, 0.32), Color(0.5, 0.35, 0.22)]}
const GRIT: Dictionary = {"speed": 65.0, "pull": 300.0, "wide": 1.2, "colours": [Color(0.66, 0.63, 0.6), Color(0.45, 0.42, 0.42)]}
const STEAM: Dictionary = {"speed": 26.0, "pull": -30.0, "wide": 0.5, "colours": [Color(0.93, 0.91, 0.86, 0.6)]}
const BUBBLES: Dictionary = {"speed": 38.0, "pull": -20.0, "wide": 0.7, "of": RING}
const LIGHTS: Dictionary = {"speed": 44.0, "pull": -10.0, "wide": 1.5, "of": CROSS}
## How long a stroke is as it sets out (px), the larger and the others, and how much of its colour the end of it has.
const LONG: int = 6
const SHORT: int = 3
const TAIL: float = 0.5
const GOLD: Color = Color(1.0, 0.82, 0.42)
## What the workbench and the hand make of stone.
const OF_STONE: Array[StringName] = [&"stone_wall", &"stone_floor", &"magic_circle", &"axe"]


class Flight:
	extends RefCounted
	var what: StringName
	var from: Vector2
	var to: Vector2
	var gear: bool = false
	var slot: int = -1
	var had: int = -1
	var age: float = 0.0  # ms

	func lands() -> float:
		return age - FLY_MS

	func over() -> bool:
		return lands() >= (LAND_GEAR_MS if gear else LAND_MS)


class Speck:
	extends RefCounted
	var at: Vector2
	var way: Vector2
	var pull: float
	var colour: Color
	var big: bool
	var of: Array[Vector2] = []
	var age: float = 0.0  # ms

	## The px it is on now, its head first. Nothing of it is wider than one: beside what the anvil itself throws up (Feel.Ember) squares were another game's.
	func cells() -> PackedVector2Array:
		var left: float = 1.0 - age / SPECK_MS
		if of.is_empty():
			return MadeView.stroke(at, way, MadeView.long_now(big, left))
		var out: PackedVector2Array = []
		for c: Vector2 in of if big and left > 0.35 else [Vector2.ZERO] as Array[Vector2]:
			out.append(at.round() + c)
		return out


var flights: Array[Flight] = []
var specks: Array[Speck] = []
var first_ms: float = 0.0  # what is left of FIRST_MS


func _init() -> void:
	name = &"Made"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## What was made at a station of `kind` as the bag went from `before` to `after` (item -> count; &"": nothing of that station's, be it picked up, given or
## paid while its window was open). At the circle it is the piece that has the element now.
static func made_at(kind: StringName, before: Dictionary[StringName, int], after: Dictionary[StringName, int]) -> StringName:
	for id: StringName in after:
		if after[id] <= before.get(id, 0):
			continue
		if Crafting.recipes().any(func(r: Crafting.Recipe) -> bool: return r.station == kind and Crafting.gives(r, id)):
			return id
	return &""


## How the row of `made` answers at a station of `kind`: one of the consts above, with its "colours".
static func answer(kind: StringName, made: StringName) -> Dictionary:
	if Potions.is_food(made):
		return STEAM
	match kind:
		Crafting.ANVIL:
			return SPARKS
		Crafting.ALCHEMY:
			return _in(BUBBLES, Glints3D.SPLASHES[Potions.effect_of(made)] if Potions.effect_of(made) >= 0 else GOLD)
		Crafting.CIRCLE:
			var element: StringName = element_of(made)
			return _in(LIGHTS, Feel.SPARK_ELEMENT[Element.ALL.find(element)] if Element.ALL.has(element) else GOLD)
		Crafting.RELIC:
			return _in(LIGHTS, GOLD)
	return GRIT if OF_STONE.has(made) else CHIPS


static func _in(how: Dictionary, colour: Color) -> Dictionary:
	var out: Dictionary = how.duplicate()
	out["colours"] = [colour, colour.lerp(Color.WHITE, 0.4)]
	return out


## The element of what was made at the circle: on a piece of gear, or a dust of it. None: &"".
static func element_of(made: StringName) -> StringName:
	return Element.of(made) if not Element.of(made).is_empty() else _dust_of(made)


static func _dust_of(made: StringName) -> StringName:
	for element: StringName in Element.ALL:
		if String(made).ends_with(String(element)):
			return element
	return &""


## `made` flies from the middle of the slot at `from` to that of the one at `to` (their corners, view px), and its row answers as at `kind`. `slot` is the
## bag's (-1: none of it) and held `had` of the same before (-1: it shows what it holds at once, an element put on what lay there). One press makes
## one flight, however many it makes: while one of a kind is on its way no other sets out (a batch asked of a session's host comes bit by bit).
func show_made(kind: StringName, made: StringName, from: Vector2i, to: Vector2i, slot: int = -1, had: int = -1) -> void:
	if flights.any(func(f: Flight) -> bool: return f.what == made and f.lands() < 0.0):
		return
	var half: Vector2 = Vector2(Hud.SLOT, Hud.SLOT) / 2.0
	var f: Flight = Flight.new()
	f.what = made
	f.from = Vector2(from) + half
	f.to = Vector2(to) + half
	f.gear = Gear.max_durability(made) > 0
	f.slot = slot
	f.had = had
	f.age = -first_ms
	flights.append(f)
	_answers(kind, made, f.from)


## `made` was made for what the row at a station of `kind` makes: its slot in that row, at `at`, lights up and sends off its specks.
func show_first(kind: StringName, made: StringName, at: Vector2i) -> void:
	first_ms = 0.0
	var f: Flight = Flight.new()
	f.what = made
	f.from = Vector2(at) + Vector2(Hud.SLOT, Hud.SLOT) / 2.0
	f.to = f.from
	f.age = FLY_MS  # there already
	flights.append(f)
	_answers(kind, made, f.from)
	first_ms = FIRST_MS


## The specks that fly off `from`, once the first blow is over.
func _answers(kind: StringName, made: StringName, from: Vector2) -> void:
	var how: Dictionary = answer(kind, made)
	var colours: Array = how["colours"]
	var speed: float = how["speed"]
	var wide: float = how["wide"]
	var of: Array = how.get("of", [])
	for i: int in SPECKS:
		var s: Speck = Speck.new()
		s.at = from
		s.age = -first_ms
		# spread evenly, and not all as fast: no two the same, and the same each time
		s.way = Vector2.UP.rotated(wide * (2.0 * (i + 0.5) / SPECKS - 1.0)) * speed * (0.6 + 0.2 * ((i * 5) % 3))
		s.pull = how["pull"]
		s.colour = colours[i % colours.size()]
		s.big = i % 2 == 0
		s.of.assign(of)
		specks.append(s)
	set_process(true)
	queue_redraw()


## How many of what lies in slot `i` of the bag, `s`, it showed before what is on its way there (-1: nothing is, or that is no longer what lies there).
func waiting(i: int, s: ItemStack) -> int:
	for f: Flight in flights:
		if f.slot == i and f.lands() < 0.0 and s != null and s.id == f.what:
			return f.had
	return -1


## Whatever is on its way is gone: the window closed.
func clear() -> void:
	landed.emit()
	if first_ms > 0.0:
		first_ms = 0.0
		struck.emit()
	flights.clear()
	specks.clear()
	set_process(false)
	queue_redraw()


## A frame that took long (what is made may load its picture in it) skips none of it.
func _process(delta: float) -> void:
	step(minf(delta * 1000.0, STEP_MS))


func step(ms: float) -> void:
	if first_ms > 0.0:
		first_ms -= ms
		if first_ms <= 0.0:
			first_ms = 0.0
			struck.emit()
	for f: Flight in flights:
		var flew: bool = f.lands() < 0.0
		f.age += ms
		if flew and f.lands() >= 0.0:
			landed.emit()
	for s: Speck in specks:
		s.age += ms
		if s.age < 0.0:
			continue
		s.at += s.way * ms / 1000.0
		s.way.y += s.pull * ms / 1000.0
	flights = flights.filter(func(f: Flight) -> bool: return not f.over())
	specks = specks.filter(func(s: Speck) -> bool: return s.age < SPECK_MS)
	if flights.is_empty() and specks.is_empty() and first_ms <= 0.0:
		set_process(false)
	queue_redraw()


## How long a stroke is with so much of its time `left` (1 to 0): most of it while it is bright.
static func long_now(big: bool, left: float) -> int:
	return maxi(roundi((LONG if big else SHORT) * (1.0 - (1.0 - left) * (1.0 - left))), 1)


## `long` px in a line one wide, from `at` back along `way`: each is beside the last, straight or corner to corner.
static func stroke(at: Vector2, way: Vector2, long: int) -> PackedVector2Array:
	var step_: Vector2 = way / maxf(maxf(absf(way.x), absf(way.y)), 0.001)
	var head: Vector2 = at.round()
	var out: PackedVector2Array = []
	for i: int in long:
		out.append(head - (step_ * i).round())
	return out


## `cells` drawn on `on`, each a px. `fades`: the last of more than one is fainter.
static func put(on: CanvasItem, cells: PackedVector2Array, colour: Color, fades: bool = true) -> void:
	for i: int in cells.size():
		on.draw_rect(Rect2(cells[i], Vector2.ONE), Color(colour, colour.a * TAIL) if fades and i > 0 and i == cells.size() - 1 else colour)


## Where flight `f` is now (the middle of its picture).
static func place(f: Flight) -> Vector2:
	var t: float = clampf(f.age / FLY_MS, 0.0, 1.0)
	var way: float = t * t * (3.0 - 2.0 * t)
	return f.from.lerp(f.to, way) - Vector2(0.0, HOP_PX * sin(t * PI))


func _draw() -> void:
	for s: Speck in specks:
		if s.age < 0.0:
			continue
		put(self, s.cells(), Color(s.colour, s.colour.a * minf((1.0 - s.age / SPECK_MS) * 2.0, 1.0)), s.of.is_empty())
	for f: Flight in flights:
		if f.age < 0.0:
			continue
		if f.lands() < 0.0:
			var tex: Texture2D = ItemIcons.texture_for(f.what)
			if tex != null:
				var at: Vector2 = (place(f) - tex.get_size() / 2.0).round()
				draw_texture(tex, at + SHADE_AT, SHADE)
				draw_texture(tex, at)
			continue
		var left: float = 1.0 - f.lands() / (LAND_GEAR_MS if f.gear else LAND_MS)
		var slot: Rect2 = Rect2(f.to - Vector2(Hud.SLOT, Hud.SLOT) / 2.0, Vector2(Hud.SLOT, Hud.SLOT))
		draw_rect(slot, Color(Hud.SELECT, 0.45 * left * left))
		draw_rect(slot.grow(roundf((4.0 if f.gear else 2.0) * (1.0 - left)) + 0.5), Color(Hud.SELECT, left), false, 1.0)
