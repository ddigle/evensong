class_name PurifyView
extends Node2D
## M5b: what purification looks like (PLACEHOLDERS: no purification art exists; drawn in code and from 04-env decals).
##   Ash    for each purified tile, an ash smear (04-env decal_ashcreep_1..3, the grass-side ash smears) on the tile for
##          Config.PURIFY_ASH_TICKS: the world is grass at once (items/purify.gd), the screen shows the ash going away.
##          On the ground's light layer (the evening darkens it like the ground).
##   Glow   unshaded (it reads in the dark, like the thrown bottle): a gold outline on each purified tile that shrinks a
##          pixel per Config.PURIFY_FLASH_TICKS / 8 ticks and is gone after Config.PURIFY_FLASH_TICKS; and for each
##          channel under way Config.PURIFY_MOTES gold motes (2x2) on a ring at the radius it will purify, one more lit
##          per 1 / PURIFY_MOTES of the channel (its progress).
## 2-3 (the corruption spread, world/corruption_spread.gd; drawn in code, no art): a tile the spread just took shows, unshaded, a few
##          demon-orange embers (brief §5.7 R49, the heretic side's fire) rising off it and cooling to blood red (brief §5.6 R19) over
##          Config.SPREAD_SHIMMER_TICKS (creep), so the ground's creeping catches the eye. The ash itself is the ground's at once.
## R79 (the altar raised to tier 2, world/altar_raise.gd): the tiles the new light cleans wait for the ring of light to reach them (wait_for):
##          a flash's age starts below 0, and until 0 only its ash smear shows.
## GameWorld puts it above the decals, below the entities (characters cover it). Ages advance one per physics tick
## (`auto_tick`; tests advance() by hand). The rules for the pixels are the static functions below.

const ASH_PATHS: PackedStringArray = ["res://art/env/decal_ashcreep_1_v01.png", "res://art/env/decal_ashcreep_2_v01.png",
	"res://art/env/decal_ashcreep_3_v01.png"]
const GOLD: Color = Color8(0xf4, 0xc9, 0x5d)   # brief §4 faith gold
const IVORY: Color = Color8(0xef, 0xe3, 0xc6)  # brief §4 ivory (the motes' lit centre pixel)
const MOTE: int = 2
## 2-3: a crept tile's embers: demon orange (Config.HERETIC_FIRE_LIGHT_COLOR's), then blood red.
const EMBER: Color = Color(1.0, 0.48, 0.10)
const BLOOD: Color = Color8(0x8a, 0x1e, 0x1a)
const CREEP_EMBERS: int = 10
const CREEP_RISE: int = 6

static var _ash: Array[Texture2D] = []

## A purified tile being shown: its tile and age (ticks since it was purified).
class Flash:
	extends RefCounted
	var cell: Vector2i
	var age: int = 0
	var ash: Sprite2D
	var waited: bool = false  # wait_for


## A channel under way: its centre tile, ticks so far (PlayerSim.channel_tick; 0: not begun, only how far it would reach is shown) and how far it
## reaches (tiles, Purify.channel_reach).
class Channel:
	extends RefCounted
	var centre: Vector2i
	var ticks: int = 0
	var reach: int = Config.PURIFY_RADIUS_TILES

	func _init(p_centre: Vector2i = Vector2i.ZERO, p_ticks: int = 0, p_reach: int = Config.PURIFY_RADIUS_TILES) -> void:
		centre = p_centre
		ticks = p_ticks
		reach = p_reach


var auto_tick: bool = true
var flashes: Array[Flash] = []
var channels: Array[Channel] = []
## 2-3: the tiles the spread just took (Flash: no ash smear).
var creeps: Array[Flash] = []
## False: the lines and the smears are not drawn, for Rite3D shows the purification (the spread's embers are, still, and the smears of the tiles
## that wait for a raised altar's ring: the ash lies there until it comes).
var drawn: bool = true:
	set(v):
		drawn = v
		ash_layer.visible = v or flashes.any(func(f: Flash) -> bool: return f.waited)
		for f: Flash in flashes:
			f.ash.visible = v or f.waited
		glow.queue_redraw()
var ash_layer: Node2D
var glow: GlowDraw


## The unshaded drawing (a child so the ash smears keep the ground's light).
class GlowDraw:
	extends Node2D
	var view: PurifyView

	func _draw() -> void:
		for f: PurifyView.Flash in view.flashes:
			if not view.drawn:
				break
			for p: Vector2i in PurifyView.flash_pixels(f.age):
				draw_rect(Rect2(Vector2(f.cell * Config.TILE + p), Vector2.ONE), PurifyView.GOLD)
		for k: PurifyView.Flash in view.creeps:
			var col: Color = PurifyView.EMBER if k.age * 3 < Config.SPREAD_SHIMMER_TICKS * 2 else PurifyView.BLOOD
			for p2: Vector2i in PurifyView.creep_pixels(k.cell, k.age):
				draw_rect(Rect2(Vector2(k.cell * Config.TILE + p2), Vector2.ONE), col)
		for ch: PurifyView.Channel in view.channels:
			if not view.drawn:
				break
			var pts: Array[Vector2i] = PurifyView.mote_points(ch.centre, ch.reach)
			var lit: int = PurifyView.motes_lit(ch.ticks)
			if ch.ticks == 0:
				for at: Vector2i in pts:
					draw_rect(Rect2(Vector2(at), Vector2.ONE), PurifyView.GOLD)
				continue
			for i: int in lit:
				draw_rect(Rect2(Vector2(pts[i]), Vector2(PurifyView.MOTE, PurifyView.MOTE)), PurifyView.GOLD)
				draw_rect(Rect2(Vector2(pts[i]), Vector2.ONE), PurifyView.IVORY)


func _init() -> void:
	name = &"Purify"
	ash_layer = Node2D.new()
	ash_layer.name = &"Ash"
	add_child(ash_layer)
	glow = GlowDraw.new()
	glow.name = &"Glow"
	glow.view = self
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.material = mat
	add_child(glow)


func _physics_process(_delta: float) -> void:
	if auto_tick:
		advance(1)


## Shows `cells` as just purified.
func flash(cells: Array[Vector2i]) -> void:
	for c: Vector2i in cells:
		var f: Flash = Flash.new()
		f.cell = c
		var tex: Texture2D = ash_texture(ash_index(c))
		var s: Sprite2D = Sprite2D.new()
		s.name = StringName("Ash_%d_%d" % [c.x, c.y])
		s.texture = tex
		s.centered = false
		s.position = Vector2(c * Config.TILE + ash_offset(ash_index(c)))
		s.light_mask = Config.LIGHT_LAYER_WORLD
		s.visible = drawn
		ash_layer.add_child(s)
		f.ash = s
		flashes.append(f)
	glow.queue_redraw()


## R79: the flashes that have only just begun (at most `fresh` ticks old: the cleanse of this moment) wait until `arrives` (tile -> ticks from
## now, the ring of light's pace). Returns how many they are.
func wait_for(arrives: Callable, fresh: int) -> int:
	var n: int = 0
	for f: Flash in flashes:
		if f.age >= 0 and f.age <= fresh:
			var ticks: int = arrives.call(f.cell)
			f.age = -ticks
			f.waited = true
			f.ash.visible = true
			ash_layer.visible = true
			n += 1
	glow.queue_redraw()
	return n


## R79: the flashes still waiting (wait_for) wait `ticks` more.
func wait_more(ticks: int) -> void:
	for f: Flash in flashes:
		if f.age <= 0:
			f.age -= ticks


## The channels under way now (Main sets them every tick from the players).
func show_channels(list: Array[Channel]) -> void:
	channels = list
	glow.queue_redraw()


## 2-3: shows `cells` as just taken by the spread.
func creep(cells: Array[Vector2i]) -> void:
	for c: Vector2i in cells:
		var f: Flash = Flash.new()
		f.cell = c
		creeps.append(f)
	glow.queue_redraw()


## `n` ticks pass: flashes age, the ash goes after Config.PURIFY_ASH_TICKS. 2-3: the spread's embers go after Config.SPREAD_SHIMMER_TICKS.
func advance(n: int) -> void:
	if not creeps.is_empty():
		var left: Array[Flash] = []
		for k: Flash in creeps:
			k.age += n
			if k.age < Config.SPREAD_SHIMMER_TICKS:
				left.append(k)
		creeps = left
		glow.queue_redraw()
	if flashes.is_empty():
		return
	var keep: Array[Flash] = []
	for f: Flash in flashes:
		var begins: bool = f.age <= 0 and f.age + n > 0
		f.age += n
		if f.age >= Config.PURIFY_ASH_TICKS:
			if is_instance_valid(f.ash):
				f.ash.get_parent().remove_child(f.ash)
				f.ash.free()
			continue
		if begins and is_visible_in_tree():
			Sfx.play(&"purify", SfxEars.centre(f.cell))  # as it brightens: a raised altar's as the ring comes by (SfxTable.GAP_MS: not each of many)
		keep.append(f)
	flashes = keep
	glow.queue_redraw()


func clear() -> void:
	for f: Flash in flashes:
		f.age = maxi(f.age, 1)  # those that still wait too, and none is heard
	advance(Config.PURIFY_ASH_TICKS)
	creeps.clear()
	channels.clear()
	glow.queue_redraw()


## 2-3: the ember pixels (inside the tile, 0..15) of tile `c` crept `age` ticks ago: CREEP_EMBERS sparks at places hashed from the tile
## (the same tile, the same sparks), each rising CREEP_RISE px over Config.SPREAD_SHIMMER_TICKS and flickering out by turns, fewer as it
## ages; none once it is over.
static func creep_pixels(c: Vector2i, age: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if age < 0 or age >= Config.SPREAD_SHIMMER_TICKS:
		return out
	var left: int = CREEP_EMBERS - age * CREEP_EMBERS / Config.SPREAD_SHIMMER_TICKS
	var rise: int = age * CREEP_RISE / Config.SPREAD_SHIMMER_TICKS
	for k: int in left:
		var h: int = absi(hash([c.x, c.y, k]))
		if (age + k * 5) % 24 >= 18:
			continue  # this spark blinks
		var x: int = 2 + h % (Config.TILE - 4)
		var y: int = 6 + (h / 16) % (Config.TILE - 7) - rise
		if y >= 0:
			out.append(Vector2i(x, y))
	return out


## Which of the three ash smears tile `c` shows (a hash of the tile: the same tile, the same smear).
static func ash_index(c: Vector2i) -> int:
	return posmod(c.x * 7 + c.y * 13, ASH_PATHS.size())


static func ash_texture(i: int) -> Texture2D:
	if _ash.is_empty():
		for p: String in ASH_PATHS:
			_ash.append(load(p) as Texture2D)
	return _ash[i]


## Where smear `i` sits in its tile (centred, whole pixels).
static func ash_offset(i: int) -> Vector2i:
	var size: Vector2i = Vector2i(ash_texture(i).get_size())
	return (Vector2i(Config.TILE, Config.TILE) - size) / 2


## The gold pixels (inside the tile, 0..15) of a purified tile's flash at `age`: a 1 px square outline inset by
## age * 8 / Config.PURIFY_FLASH_TICKS (0..7), none once the flash is over.
static func flash_pixels(age: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if age < 0 or age >= Config.PURIFY_FLASH_TICKS:
		return out
	var k: int = age * 8 / Config.PURIFY_FLASH_TICKS
	var lo: int = k
	var hi: int = Config.TILE - 1 - k
	for x: int in range(lo, hi + 1):
		out.append(Vector2i(x, lo))
		if hi != lo:
			out.append(Vector2i(x, hi))
	for y: int in range(lo + 1, hi):
		out.append(Vector2i(lo, y))
		if hi != lo:
			out.append(Vector2i(hi, y))
	return out


## The top-left world pixels of the channel's motes around tile `centre`: Config.PURIFY_MOTES on a circle of
## (`reach` + 0.5) tiles around the tile's centre, the first at the top, clockwise.
static func mote_points(centre: Vector2i, reach: int = Config.PURIFY_RADIUS_TILES) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var c: Vector2 = (Vector2(centre) + Vector2(0.5, 0.5)) * Config.TILE
	var r: float = (reach + 0.5) * Config.TILE
	for i: int in Config.PURIFY_MOTES:
		var a: float = TAU * i / Config.PURIFY_MOTES - PI / 2.0
		out.append(Vector2i((c + Vector2(cos(a), sin(a)) * r).round()) - Vector2i(MOTE / 2, MOTE / 2))
	return out


## How many motes a channel `ticks` in shows (1 at its start, all of them on its last tick).
static func motes_lit(ticks: int) -> int:
	return clampi(1 + ticks * (Config.PURIFY_MOTES - 1) / maxi(1, Config.PURIFY_CHANNEL_TICKS - 1), 0, Config.PURIFY_MOTES)
