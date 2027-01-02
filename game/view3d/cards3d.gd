class_name Cards3D
extends Node3D
## R96 (view only): whoever and whatever stands on the ground, as upright pictures in the 3D view.
##
## A plain Sprite2D (a plant, a stone, a drop) is a card with its own texture. Everything else (a player with its layers, bars and marks, a
## creature, a stall) keeps drawing itself as it does in the flat game: its canvas item is hung into a cell of `sheet`, a picture of all of them,
## and the card shows that cell. So no view of the game is written twice, and what is new in one shows here as it is.

const SHEET: Vector2i = Vector2i(2048, 1024)
const SMALL: Vector2i = Vector2i(96, 112)
const SMALL_FOOT: Vector2i = Vector2i(48, 88)
const SMALL_COLS: int = 16
const SMALL_ROWS: int = 9
const BIG: Vector2i = Vector2i(256, 204)
const BIG_FOOT: Vector2i = Vector2i(128, 168)
const BIG_COLS: int = 2
const BIG_ROWS: int = 5
## The cell of a figure of a class's own (TallFigure), or of a boss's (TallBoss): a small one's, but a px in as many dots as the turned look has (MapCam.DOTS_PX). Rows of
## them lie under the others once there is such a figure: as many as may play together (Config.MAX_PLAYERS), and the boss.
const FINE: int = int(MapCam.DOTS_PX)
## PROVISIONAL: what lies farther than this from the player (px) presses no grass down: it is out of the picture.
const LIES_WITHIN: float = 224.0
const TALL: Vector2i = SMALL * FINE
const TALL_COLS: int = 5
const TALL_ROWS: int = 2
## The cell of a foe's, a villager's or the merchant's own (TallView), as fine: there may be sixteen foes and six of the village at once, and with what has a
## large one they would not go into the picture. A row of them more lies under the others whenever the last one is full, MIDDLE_ROWS at most; who then still has
## none keeps his small body.
const MIDDLE: Vector2i = Vector2i(256, 256)
const MIDDLE_FOOT: Vector2i = Vector2i(32, 52)
const MIDDLE_COLS: int = 8
const MIDDLE_ROWS: int = 4
## What is nearer the camera's middle than this (px) has its card (the far side of the screen lies deeper). PROVISIONAL (the old maps' camera; a
## new one's: View3D).
const NEAR: Rect2 = Rect2(-460.0, -330.0, 920.0, 560.0)
## PROVISIONAL (by eye, on the desktop's screen 12-25): how much of the moon a heretic's or a beast's edge catches at night and in a dungeon; without it
## the dark ones were as dark as the ground.
const RIM: float = 0.26
## PROVISIONAL (by eye): the bar of a foe before the player, over his raised arm and at most BAR_ASIDE px to the side, lies on the player's chest or face when it
## is higher than WAIST px over the player's feet; it goes under his own feet, so many px. Once there it stays till he is BAR_KEEP px farther.
const BAR_ASIDE: float = 14.0
const WAIST: float = 6.0
## PROVISIONAL (judges, 12-30): the number of a foe so near before him that it would go up over the player's face, which is higher than this (px over his feet), starts
## under that foe's feet and sinks, where his bar is over his head too: of two foes side by side one's went down, the other's up onto the face, "the player's own".
const CHIN: float = 9.0
const BAR_KEEP: float = 3.0
## PROVISIONAL (by eye): how wide a player's figure is for a name to lie on it (px of the upper picture; his hair and shoulders, not his weapon).
const HERO_WIDE: float = 18.0
const LOW_BAR_Y: int = 1
const BAR_UNDER: float = LOW_BAR_Y + Heretic.BAR_SIZE.y + 1.0    # where it ends, with its edge
## Bars that would lie on each other stand in rows this far apart (px), and go to the next row so fast (px/s; to one farther off the faster,
## for the way lies over another's body); a bar's place is looked for so many times over.
## PROVISIONAL (by eye): the bar and a px between.
const BAR_ROW: float = 5.0
const BAR_GLIDE: float = 60.0
const BAR_TURNS: int = 4
## A low bar nearer than this (px, aside) to the middle of a foe before its own would be taken for that one's. PROVISIONAL (judges): farther aside it is better
## left at its own foe's feet than a row away from him.
const BAR_ON: float = 5.0
## PROVISIONAL (judges, 01-02): a low bar over another's name keeps so far off it (px): right on it the two were nearly one label.
const OFF_NAME: float = 4.0
## PROVISIONAL (reckoned, to be picked from pictures): how much of its own colours a heretic gives off at night and in a dungeon. The dark elites' middle
## tone is a night's ground's, so that they melted into it. 0: none, as it was (--test-night-glow).
const OWN_LIGHT: float = 1.0
## PROVISIONAL (reckoned, to be picked from pictures): and a beast in a dungeon (the hare, LostHare: one is to see it from the door), so many times a
## heretic's; beside a torch it was a stain on the floor. Above ground none, as it was.
const BEAST_BELOW: float = 1.2
const PLANT_SWAY: float = 0.05
## How a solid stands: on the ground, on the ground against a wall's face (a way out), or up on the face (a wall torch).
enum {ON_GROUND, ON_FOOT_OF_WALL, ON_WALL}
## Found things turn by their tile, so that no two stones lie alike: at most this much each way (radians).
const TURN_STONE: float = PI / 2.0
const TURN_MUSHROOM: float = 0.35
## Solids lower than this (px) have no hole where the player stands behind them: he looks over them. PROVISIONAL (by eye).
const LOW_PX: float = 33.0
## PROVISIONAL (by eye): a foe so near the player (px) is seen through what stands by itself before both (_open_wide).
const FOE_BESIDE: float = 48.0
## How far toward the viewer (px) a solid's own fire burns, from its origin (FLAMES in the models' src): the picture with the flame lies that deep.
const FIRE_AT: Dictionary[StringName, float] = {&"relic_bench": -12.7, &"floor_torch": -2.6, &"wall_torch": 3.2, &"shrine": -3.8, &"sack": 0.0,
	&"evening_pot": -2.7}
## The models are made so tall, of what the flat game's picture would have them (BMID in their src): what is said of their heights in its px is so much lower on them.
const MADE_TALL: float = 0.92
## The fires of solids that are Flames3D's in whole dots and on no card: the child that is one in the flat game, where on the solid it burns (px from its origin: right,
## up as the flat game draws it, toward who looks from the front), which of Flames3D's it is, and so much before that place (px), on whichever side it is seen from.
const FIRES: Dictionary[StringName, Array] = {
	&"floor_torch": [[&"Flame", Vector3(0.0, 14.4, -2.6), Flames3D.TORCH, 0.0]],
	&"wall_torch": [[&"Flame", Vector3(0.0, 19.7, 3.2), Flames3D.TORCH, 0.0]],
	&"relic_bench": [[&"Flame", Vector3(14.0, 20.8, -12.7), Flames3D.CANDLE, 0.0]],
	&"evening_pot": [[&"Flame", Vector3(0.2, 1.0, -6.5), Flames3D.HEARTH, 3.8]],
	&"shrine": [[&"FlameLeft", Vector3(-15.0, 17.2, -3.4), Flames3D.HERESY, 0.0], [&"FlameRight", Vector3(16.0, 17.2, -3.4), Flames3D.HERESY, 0.0],
		[&"FlameTop", Vector3(0.7, 30.6, -4.4), Flames3D.HERESY_SMALL, 0.0]],
	&"ash_shrine": [[&"Glow", Vector3(7.6, 11.6, -12.6), Flames3D.HERESY, 0.0]],
	&"ash_shrine_cracked": [[&"Glow", Vector3(7.4, 11.8, -11.8), Flames3D.HERESY_SMALL, 0.0]],
}
## Those of them that have their fire in the model too: it is left out where it is Flames3D's (Solids3D.cold).
const BURNS_ITSELF: Array[StringName] = [&"ash_shrine", &"ash_shrine_cracked"]
## The colour of a candle's light on the cloth under it (linear; solid.gdshader's `glass`): the model's picture in fine dots has three rounds of that cloth which shine
## after dark (hd2d-props/src/stations.py). PROVISIONAL (by eye).
const CANDLELIGHT: Vector3 = Vector3(1.0, 0.56, 0.22)
## The pot the villagers hang before the altar (docs/design/life.md): its foot is at 24, 45 of the picture. Its fire is a picture of its own over it,
## evening_pot_fire_f01.png: 5 frames of 13x8, the 5th the embers, the frame's top left at 18, 34 of the pot's.
const EVENING_POT: String = "res://art/env/evening_pot_f01.png"
## Lamps: in a dungeon, where lamps throw shadows, they have none of their own.
const LAMPS: Array[StringName] = [&"floor_torch", &"wall_torch", &"lantern_post"]
## PROVISIONAL (by eye): how fast a guest's picture of whoever his machine is told of (the enemies, the animals, the boss) goes after him (1/s), and from how far (px)
## it jumps: he came by other means than walking. Here they are on their way between two ticks (TickWay).
const GLIDE: float = 36.0
const GLIDE_MAX_PX: float = 24.0
## Children by these names are written over the picture, as names and speech are.
const WORDS: Array[StringName] = [&"HpBar", &"KindSign", &"FriendBar", &"PrayerMark"]
## And these where the picture is of whole dots (`signs`): on the card their px were twice a bar's, three marks in a row half as wide again as he is high.
const SIGNS: Array[StringName] = [&"EffectMarks", &"StunStars"]
## How far over the feet they are (px; a heretic's and a beast's from its own bar): PROVISIONAL, over a figure's head (HeadName.BARE_BOTTOM, a friend's bar).
const HEAD: float = 32.0
## Entities by these names are pictures over the ground, not things that stand on it (a skill's burst, a splash) or bars: over the picture whole.
## Each with how far over the feet it is (px).
const OVERLAYS: Dictionary[String, float] = {"Burst_": 0.0, "Splash_": 0.0, "Flare_": 0.0, "DownBar_": -CombatView.DOWN_BAR_Y,
	"ShrineBar": -CombatView.SHRINE_BAR_Y, "AshShrineBar_": -CombatView.ASH_BAR_Y}


class Card:
	var node: Node2D
	var mesh: MeshInstance3D
	var cell: int = -1    # in the sheet; -1: none (a plain one, or far away)
	var frame: RID = RID()  # its cell on the sheet, which cuts off what does not fit
	var item: RID = RID()   # in it, the canvas item the node's own hangs on
	var box: Rect2 = Rect2()  # what of the flat game that cell shows (px from the node's foot), and where on the sheet it is, there so many times as fine
	var on_sheet: Rect2 = Rect2()
	var fine: int = 1
	var big: bool = false
	var fine_find: bool = false  # FineFinds',
	var fine_plant: bool = false  # FinePlants', or
	var fine_drop: bool = false  # FineDrops', and in which look that was asked
	var of_tile: bool = false  # it belongs to a tile (foot_on)
	var fallen: Texture2D  # what it shows of a thing somebody dropped there (FineDrops.dropped), and its glint
	var glint: MeshInstance3D
	var dots_of: MapCam
	var shown: Rect2  # its cell on FineFinds' or FinePlants' sheet; empty: none, or not to be seen
	var grows: bool = false  # one who may have a figure of his own (TallView)
	var tall: bool = false  # and he is seen by it (_grow): in a cell of TALL, or
	var middle: bool = false  # of MIDDLE
	var figure: TallView  # that one
	var coarse: bool = false  # its picture is in the flat game's px where the dots are finer: finer.gdshaderinc
	var plain: bool = false
	var push: Vector3 = Vector3.ZERO  # so far off its foot it is drawn (units): nearer the camera, on the same spot of the picture (what hangs on a wall)
	var lies: bool = false  # what it draws under its foot is on the ground there (a tool's head, an arrow that comes down)
	var rests: bool = false  # on the ground itself, under what is walked on over it
	var under: float = 0.0  # the part of its picture that is under its foot, as the shader has it
	var as_far: float = 0.0  # the shader's too (foot.gdshaderinc): a tall one's, whose every row is as far as his foot
	var tex: Texture2D
	var src: Rect2 = Rect2()
	var lights: Array = []  # of PointLight2D; plain, as one of them may be freed first (so are the next two)
	## What of it is written over the picture, out of the dark and never behind a roof (its name, its words, its
	## bar): hung on `loft`, in the flat game's canvas, where only Flat3D's upper picture looks.
	var loft: RID = RID()
	var lofted: Array = []
	var loft_at: Vector2 = Vector2.INF
	var high: float = 0.0  # how far over the feet those are (px)
	var says: SpeechBubble  # the one of them that hangs on `speech`
	## What stands there is a solid (Cards3D.bodies): its mesh, the sprite it stands for. The card has only the rest: flames, marks.
	var body: MeshInstance3D
	var of: Sprite2D
	var hides: Array = []  # names of the children the solid has in it
	var on_wall: bool = false  # it hangs on a rock's face, or stands at its foot
	var wheel: MeshInstance3D  # what turns on it (WHEELS), a child of `body`
	var flames: Array[Sprite2D] = []  # those of its solid (FIRES) that are not on the card but Flames3D's, where in the world each burns, and as what
	var wicks: Array[Vector3] = []
	var burns: Array[int] = []
	var thrown: bool = false  # a torch in the air (TorchThrow.Flight), drawn by that too
	var turned: float = 0.0
	var opens: float = 0.0  # a solid's: solid.gdshaderinc's `veils` (_open_wide)
	var alone: bool = false  # the solid is all there is to see: no picture needed
	var alone_of: int = -1  # `alone` was looked at with this many children
	var glows: Array = []  # what the flat game draws unshaded: marked for card.gdshader
	var kids: int = -1
	var glides: bool = false  # who walks by the ticks: its way between two of them (GLIDE: a guest's)
	var way: TickWay = null
	var there: float = 1.0  # card.gdshader's
	var fore: float = 0.0  # too
	var roofed: bool = false  # what a roof hides of him shows through it (Roofs), or the trunk right before him
	var whole: float = 0.0  # too
	var veils: bool = false  # a foe's: he hides this machine's player (_veil), and how much of him inside his outline is drawn for it
	var veil: float = 1.0
	var hid_for: float = 0.0  # ticks
	var struck: bool = false  # too: he flashes from a blow, and is whole while he does (half clear over grass the red of it was brown)
	var gone: float = 0.0  # too
	var brand: Vector3 = Vector3.ZERO  # too
	var low: bool = false  # a heretic's: his bar is under his feet (_put_bar)
	var row: float = 0.0  # too: how far his bar is from its place, for another's is there (_part_bars; px, down: more), and on its way to there
	var row_now: float = 0.0
	var bar_was: int = 0  # his Heretic.bar_y when that was reckoned
	var calm: float = 1.0  # too: a heretic's (View3D._calm_foes)
	var at: Vector2 = Vector2.INF  # where it is drawn (world px)
	## A player's: how much of each lamp with a shadow falls on it (View3D.light_on, by its _lamps; x, on its way to y), and where it was then.
	var shares: Dictionary[int, Vector2] = {}
	var shared_at: Vector2 = Vector2.INF
	## Who stands on feet (FootShade3D): the picture of the body, what of it was measured last, its feet then (FootShade3D.under), what of them is drawn
	## (x, y: where their middle is, z: how wide, in px, w: how much of the shade), and the ground's slope where it was looked at.
	var walks: Sprite2D
	var step: Array = []
	var feet: Vector3 = Vector3.ZERO
	var shade: Vector4 = Vector4(INF, 0.0, 0.0, 0.0)
	var slope: Basis = Basis.IDENTITY
	var slope_at: Vector2 = Vector2.INF
	var turns: Vector2 = Vector2.ZERO  # card.gdshader's
	var laid: float = 0.0  # too


var ground: Ground3D
var solids: Solids3D
var cave: Cave3D  # null on the surface
var deep: Deep3D  # null but in a wide dungeon with its picture
var sheet: SubViewport
var embers: Embers3D = null  # on the surface only
var shades: FootShade3D
var under_plain: FootShade3D  # under what grows and lies in the open, in the picture's own dots
var _under_old: bool = true  # one of those is another now
var _behind: ShaderMaterial = null  # too: a heretic's, where he is hidden
static var _marks: Shader = null
static var _clear: Shader = null
static var _through: Shader = null
var data: WorldData  # of the map
## IMPL: before_boss: how far from a boss's feet (px) its picture hides anybody's, half a figure's width (px), how far over the boss's own picture (units),
## and the part of the way to it that is left between two of them (or none would be before the other).
const SHEER_REACH: Vector2 = Vector2(48, 80)
const SHEER_HALF: float = 8.0
const SHEER_MORE: float = 0.3
const SHEER_ORDER: float = 0.02
## PROVISIONAL (reckoned from the pictures, to be picked by eye): a foe who hides so much of this machine's player is see-through, till it is less
## than HIDES_STILL (--test-see-through). A knife at the end of his arm (22 px before the player) hides 0.3 to 0.4 of him, a hound come down on him 0.6 to 0.9.
const HIDES: float = 0.6
const HIDES_STILL: float = 0.45
## And for so many ticks on end: a hound that only leaps past before him hides him for 1 to 7, and blinked at each leap (measured).
const HIDES_TICKS: float = 8.0
## PROVISIONAL (by eye, on a film of a hound on him: at 0.55 it was still faint): so much of him is drawn then, and all of his outline; of a boss too, where his outline is left
## (MapCam.dotted). Elsewhere a boss's is VillageView.BEHIND_ALPHA without one, which left of a hound
## no more than dots strewn over the stones.
const VEIL: float = 0.7
## PROVISIONAL (by eye): so near this machine's player (px) the others behind a roof show through it too while he is behind one (Roofs).
const ROOF_NEAR: float = 7.0 * Config.TILE
const FOE_EDGE: Color = Color(0.85, 0.10, 0.06)    # card_behind.gdshader's: a foe's by night
const ROOF_KEEPS: float = 1.15    # so much farther for who does already, or one on the brink blinked
const PILLAR_NEAR: Vector2 = Vector2(40.0, 80.0)    # IMPL: so far behind a pillar (px aside, a boss is broad, and away from the camera) it may hide some of who stands there
const SHOWN: Vector2 = Vector2(10.0, 20.0)    # IMPL: who shows through a roof is drawn so much later (units nearer), the player the last: over the pools and what burns under him
const HIDES_FROM: float = 0.8    # units nearer than he is: what is before him by less, grass and flowers, is no roof
## Whoever is see-through in this frame and was in the last one: a boss, or a foe (_veil).
var _sheer: Array[Card] = []
var _sheer_was: Array[Card] = []
## The river village (null: none is drawn), and how much nearer is drawn what is behind a roof with this machine's player (units; 0: he is behind none).
var town: Town3D
var _past: float = 0.0
var told: bool = false  # the foes are where the host told (Arena.casts.mirror)
var hero: Node2D
## Where the player is drawn (between).
var hero_at: Vector2 = Vector2.ZERO
## The height of the plane the upper picture lies in (units).
var floor_at: float = 0.0
## The row (world px) at which that picture has everything over its own place: the player's (written()).
var row: float = 0.0
## A new map's upper picture stands before the camera instead, so that all in it is as large wherever it is: how many drawn px a px of it takes (0: an old
## map's, it lies) and where: its corner (world px) and its size (drawn px).
var letter: float = 0.0
var paper: Rect2 = Rect2()
## Where the picture has dots (MapCam.dotted): how many it is drawn of, and how many of them a unit takes one unit before the camera (View3D._on_dots).
var dots: Vector2 = Vector2.ZERO
var lens: Vector2 = Vector2.ONE
## What is said is written on this layer of the window instead, over the lens, which smeared it toward the top and the bottom: the window (its own px), how many
## of its px a px of what is said takes, and how many of the screen's one of its own. The layer has the screen's px and stays; `voice` in it goes with the one who
## speaks: a layer's own offset is taken up to whole px of the window (snap_2d_transforms_to_pixel), and what is said would jump along beside him.
var speech: CanvasLayer
var voice: Node2D
var window: Vector2 = Vector2.ONE
var said: float = 1.0
var screen: float = 1.0
## Where the camera stands (units; zero: not known yet).
var eye: Vector3 = Vector3.ZERO
## NEAR, for the window as it is.
var near: Rect2 = NEAR
var _of: Dictionary[Node2D, Card] = {}
var _plain: Array[Card] = []
var _fallen: Array[Card] = []  # of _plain: what somebody dropped, in the picture's own dots
var _alive: Array[Card] = []
var _last: Dictionary[bool, Card] = {}  # _last_flame, by the size of cell, of frame
var _last_on: int = -1
var _over: Array[Card] = []   # OVERLAYS
var _barred: Array[Card] = []  # of _alive, this frame: the foes whose bar shows
var _named: Array[Card] = []  # and those with a name over their head: one, or none
var _lows: Array[Card] = []  # and those whose damage numbers start under their feet
var _loose: Array[Card] = []  # lights that lie there by themselves
var _fresh: Array[Node2D] = []
var _entities: Node2D
var _free_small: Array[int] = []
var _free_big: Array[int] = []
var _free_tall: Array[int] = []
var _free_middle: Array[int] = []
## Where on the sheet the cells of TALL begin, and each row of those of MIDDLE (px down it); -1: there are none yet.
var _tall_at: int = -1
var _middle_at: PackedInt32Array = []
## Of the look that is on: to the picture's right, up it, and away from the eye (_lay).
var _looked: MapCam
var _right: Vector3
var _upward: Vector3
var _ahead: Vector3
var _turn: int = 0
var _sheet_mat: ShaderMaterial
var _sheer_mat: ShaderMaterial  ## the same for who is seen through, where the picture is of whole dots
var _trunk: bool = false    # a tree's trunk stands right before this machine's player (FixtureView.trunk_before)
var _roofed_mats: Array[ShaderMaterial] = []  ## and for who is behind a roof there, and a foe who is
var _mats: Dictionary[String, ShaderMaterial] = {}
## What turns on a solid: its own solid (props) and where its hub is on the other (px of the model, x, up, to the front), and how fast without wind and in
## a full one (radians a second, PROVISIONAL, by eye: the mill's sails turn at 0.5 to 1.8).
const WHEELS: Dictionary[StringName, Array] = {&"pinwheel": [&"pinwheel_sails", Vector3(0.0, 29.3, -2.6)]}
const WHEEL_SPEED: float = 1.2
const WHEEL_GALE: float = 7.0
## Picture -> [the solid that stands for it (Solids3D), the picture's px its origin is, how it stands (ON_*), the solid's file, the names of
## the node's other children that are in the solid too].
static var _bodies: Dictionary[Texture2D, Array] = {}
static var _unit_mesh: ArrayMesh
static var _mark: ShaderMaterial


func _init() -> void:
	name = &"Cards3D"
	sheet = SubViewport.new()
	sheet.name = &"Sheet"
	sheet.size = SHEET
	sheet.disable_3d = true
	sheet.transparent_bg = true
	sheet.world_2d = World2D.new()
	sheet.canvas_cull_mask = 1
	sheet.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sheet.snap_2d_transforms_to_pixel = true
	sheet.snap_2d_vertices_to_pixel = true
	sheet.gui_disable_input = true
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sheet)
	for i: int in range(SMALL_COLS * SMALL_ROWS - 1, -1, -1):
		_free_small.append(i)
	for i: int in range(BIG_COLS * BIG_ROWS - 1, -1, -1):
		_free_big.append(i)


func setup(entities: Node2D, p_ground: Ground3D, p_solids: Solids3D) -> void:
	ground = p_ground
	solids = p_solids
	_entities = entities
	_sheet_mat = material(sheet.get_texture(), 0.0)
	shades = FootShade3D.new(cave != null or deep != null)
	add_child(shades)
	under_plain = FootShade3D.new(cave != null or deep != null, FootShade3D.MOST_LYING)
	(under_plain.material_override as ShaderMaterial).set_shader_parameter(&"in_sun", 0.8)  # PROVISIONAL (by eye): the sun throws none of theirs
	add_child(under_plain)
	if cave == null and deep == null:
		embers = Embers3D.new()
		add_child(embers)
		_sheet_mat.shader = marking()
		_behind = ShaderMaterial.new()
		_behind.shader = View3D.shader("res://view3d/card_behind.gdshader")
		_behind.set_shader_parameter(&"sheet", sheet.get_texture())
		_behind.set_shader_parameter(&"marked", MapCam.now.dotted)
		_behind.render_priority = 1
	elif deep != null and MapCam.now.dotted:
		_sheet_mat.shader = marking()    # for through(): who is behind a pillar
	_sheer_mat = _sheet_mat.duplicate() as ShaderMaterial
	var inside: ShaderMaterial = _sheet_mat.duplicate() as ShaderMaterial
	inside.shader = clear()
	_sheer_mat.next_pass = inside
	for foes_: bool in [false, true] as Array[bool]:
		var over_it: ShaderMaterial = _sheet_mat.duplicate() as ShaderMaterial
		over_it.shader = through()
		over_it.set_shader_parameter(&"by_stone", 1.0 if deep != null else 0.0)
		if foes_:
			over_it.set_shader_parameter(&"edge_tint", FOE_EDGE)
		_roofed_mats.append(_sheet_mat.duplicate() as ShaderMaterial)
		_roofed_mats[-1].next_pass = over_it
	for n: Node in entities.get_children():
		_came(n)
	entities.child_entered_tree.connect(_came)
	entities.child_exiting_tree.connect(_left)


## Gives every canvas item back to where the tree has it.
func leave() -> void:
	if _entities != null and is_instance_valid(_entities):
		_entities.child_entered_tree.disconnect(_came)
		_entities.child_exiting_tree.disconnect(_left)
	for c: Card in _of.values():
		_drop(c, true)
	_of.clear()
	_plain.clear()
	_fallen.clear()
	_alive.clear()
	_over.clear()
	_loose.clear()
	_fresh.clear()


func _came(n: Node) -> void:
	if n is Node2D:
		_fresh.append(n as Node2D)  # looked at in the next frame, when whoever made it has dressed it


func _left(n: Node) -> void:
	var node: Node2D = n as Node2D
	if node == null:
		return
	_fresh.erase(node)
	if _of.has(node):
		var c: Card = _of[node]
		_of.erase(node)
		_plain.erase(c)
		_under_old = _under_old or c.shown.has_area()
		_fallen.erase(c)
		_alive.erase(c)
		_over.erase(c)
		_loose.erase(c)
		_drop(c, false)


func _drop(c: Card, back: bool) -> void:
	_far(c, back)
	if back and c.tall and is_instance_valid(c.node):
		TallView.give(c.node, false)
	if is_instance_valid(c.body):
		c.body.queue_free()
		if is_instance_valid(c.node):
			_body_parts(c, 1)
	if c.mesh == null and c.loft.is_valid():
		if back and is_instance_valid(c.node) and is_instance_valid(_entities):
			RenderingServer.canvas_item_set_parent(c.node.get_canvas_item(), _entities.get_canvas_item())
		RenderingServer.free_rid(c.loft)
		c.loft = RID()
	for l: Variant in c.lights:
		if is_instance_valid(l):
			var light: PointLight2D = l
			light.visible = true
	if is_instance_valid(c.mesh):
		c.mesh.queue_free()


## Off the sheet: its cell is free, and (`back`) its canvas item the entities' again.
func _far(c: Card, back: bool) -> void:
	if c.cell < 0:
		return
	_free_of(c).append(c.cell)
	c.cell = -1
	if back and is_instance_valid(c.node) and is_instance_valid(_entities):
		RenderingServer.canvas_item_set_parent(c.node.get_canvas_item(), _entities.get_canvas_item())
	RenderingServer.free_rid(c.item)
	RenderingServer.free_rid(c.frame)
	c.item = RID()
	c.frame = RID()
	for v: Variant in c.glows:  # `back` or not: nothing else gives the material back
		if is_instance_valid(v):
			var g: CanvasItem = v
			RenderingServer.canvas_item_set_material(g.get_canvas_item(), g.material.get_rid() if g.material != null else RID())
	c.glows.clear()
	if c.loft.is_valid():
		if back:
			for v: Variant in c.lofted:
				if is_instance_valid(v):
					var l: Node2D = v
					if l.get_parent() == c.node:
						RenderingServer.canvas_item_set_parent(l.get_canvas_item(), c.node.get_canvas_item())
		RenderingServer.free_rid(c.loft)
		c.loft = RID()
	c.lofted.clear()
	c.says = null
	c.kids = -1


func _dress(n: Node2D) -> void:
	if not is_instance_valid(n) or n.get_parent() != _entities or _of.has(n) or solids.draws(n) or n is VillageSmoke:
		return
	if n is Altar and (n as Altar).seen != null or deep != null and Deep3D.has_it(n):
		return
	var c: Card = Card.new()
	c.node = n
	if n is PointLight2D:
		c.lights.append(n)
		n.visible = false
		_of[n] = c
		_loose.append(c)
		return
	for k: String in OVERLAYS:
		if n.name.begins_with(k):
			c.loft = _new_loft()
			c.high = n.get_meta(&"high", OVERLAYS[k])
			RenderingServer.canvas_item_set_parent(n.get_canvas_item(), c.loft)
			_of[n] = c
			_over.append(c)
			return
	c.mesh = MeshInstance3D.new()
	c.mesh.mesh = unit()
	if n is Altar:
		c.mesh.layers = 2  # as Solids3D's: an old village's, a picture, threw its own light's shadow over the plaza
	c.plain = n is Sprite2D and n.get_child_count() == 0
	c.lies = not c.plain
	add_child(c.mesh)
	_of[n] = c
	if c.plain:
		c.of_tile = n.name.begins_with("Crop_") or n.name.begins_with("Gather_") or n.name.begins_with("Waystone_")
		_plain.append(c)
		_show_plain(c)
		return
	c.mesh.material_override = _sheet_mat
	c.mesh.visible = false
	_take_lights(c)
	c.big = _is_big(n)
	c.grows = n is Player or n is Heretic or n is VillagerView or n is MerchantView or n is BossView
	if c.grows and MapCam.now.dotted:
		TallView.sheet_of(n)  # read now, not when he comes near
	c.middle = not n is Player and not n is BossView
	c.walks = FootShade3D.body_of(n)
	c.glides = n is Heretic or n is CreatureView or n is VillagerView or n is BossView
	if n is Heretic or n is CreatureView:
		c.mesh.set_instance_shader_parameter(&"rim", RIM)
	if n is Heretic:
		c.mesh.set_instance_shader_parameter(&"own", own_light(deep != null))
	elif n is CreatureView and (deep != null or cave != null):
		c.mesh.set_instance_shader_parameter(&"own", own_light(true) * BEAST_BELOW)
	_give_body(c)
	c.thrown = n.has_meta(TorchThrow.TURNED)
	_alive.append(c)


static func bodies() -> Dictionary[Texture2D, Array]:
	if _bodies.is_empty():
		for k: int in 4:
			_bodies[LeaderArt.pillar(k)] = [StringName("pillar_leader_%d" % k), Vector2(16, 62), ON_GROUND, "dungeon", [&"Glints"]]
			_bodies[SaintArt.pillar(k)] = [StringName("pillar_saint_%d" % k), Vector2(16, 62), ON_GROUND, "dungeon", [&"Glints"]]
		_bodies[FixtureView.FABLE_SHRINE] = [&"shrine", Vector2(24, 47), ON_GROUND, "dungeon", []]
		_bodies[FixtureView.FABLE_SHRINE_BROKEN] = [&"shrine_broken", Vector2(24, 47), ON_GROUND, "dungeon", []]
		_bodies[FixtureView.FABLE_EXITS[Config.MAP_DUNGEON]] = [&"exit_1", Vector2(24, 38), ON_FOOT_OF_WALL, "dungeon", []]
		_bodies[FixtureView.FABLE_EXITS[Config.MAP_DUNGEON2]] = [&"exit_2", Vector2(24, 38), ON_FOOT_OF_WALL, "dungeon", []]
		var f: Dictionary[int, Texture2D] = FixtureView.FABLE_FURNITURE
		_prop(f[WorldData.PLACEABLE_ALCHEMY], &"alchemy_table")
		_prop(f[WorldData.PLACEABLE_WORKBENCH], &"workbench")
		_prop(f[WorldData.PLACEABLE_ANVIL], &"anvil")
		_prop(f[WorldData.PLACEABLE_RELIC], &"relic_bench")
		_prop(f[WorldData.PLACEABLE_CHEST], &"storage_chest")
		_prop(FixtureView.FABLE_CHEST_OPEN, &"storage_chest_open")
		_prop(f[WorldData.PLACEABLE_CIRCLE], &"magic_circle")
		_prop(FixtureView.FABLE_SACK, &"sack")
		_prop(FixtureView.FABLE_POST, &"lantern_post", [&"Glow"])
		_prop(FixtureView.FABLE_FLOOR_TORCH, &"floor_torch")
		_prop(FixtureView.FABLE_WALL_TORCH, &"wall_torch", [], ON_WALL)
		_prop(FixtureView.FABLE_ENTRANCE, &"entrance")
		_prop(FixtureView.FABLE_ENTRANCE2_SEALED, &"entrance2_sealed", [&"Seal"])
		_prop(FixtureView.FABLE_ENTRANCE2_OPEN, &"entrance2_open")
		_prop(FixtureView.cleansed(FixtureView.FABLE_ENTRANCE2_OPEN), &"entrance2_clean")
		if FixtureView.has_way3():
			for k: int in FixtureView.WAY3_STATES.size():
				_prop(FixtureView.way_texture(Config.MAP_DUNGEON3, k > 0, k == 2), StringName("entrance3_" + FixtureView.WAY3_STATES[k]), [&"Seal"], ON_GROUND, "way3")
		_prop(FixtureView.ASH_SHRINE, &"ash_shrine", [&"Glow"])
		_prop(FixtureView.ASH_SHRINE_CRACKED, &"ash_shrine_cracked", [&"Glow"])
		_prop(FixtureView.ASH_SHRINE_BROKEN, &"ash_shrine_broken")
		_prop(FixtureView.TOMB_SEALED, &"tomb_sealed")
		_prop(FixtureView.TOMB_OPEN, &"tomb_open")
		_prop(FixtureView.LOAD, &"pilgrim_load")
		_prop(VillageView.TALES[&"farmer"], &"scarecrow")
		_prop(VillageView.TALES[&"smith"], &"grindstone")
		_prop(VillageView.TALES[&"miller"], &"pinwheel")
		_prop(load(EVENING_POT) as Texture2D, &"evening_pot")
		_prop(VillageView.TALES[&"innkeeper"], &"long_table")
		for id: String in ItemView.FABLE_WORLD:
			if not id.begins_with("wild_"):
				_prop(ItemView.world_picture(StringName(id)), StringName(id))
	return _bodies


static func _prop(tex: Texture2D, key: StringName, hides: Array[StringName] = [], stands: int = ON_GROUND, file: String = "props") -> void:
	var px: Array = Solids3D.info(file)["origin"][String(key)]
	_bodies[tex] = [key, Vector2(Village.real(px[0]), Village.real(px[1])), stands, file, hides]


func _give_body(c: Card) -> void:
	for n: Node in c.node.get_children():
		var s: Sprite2D = n as Sprite2D
		if s != null and s.texture != null and bodies().has(s.texture):
			c.of = s
			c.body = MeshInstance3D.new()
			c.body.visible = false
			var is_a: Array = bodies()[s.texture]
			c.hides = is_a[4]
			if deep != null and Deep3D.shrine_has(c.node):
				c.hides = c.node.get_children().filter(func(f: Node) -> bool: return f != s and f is Sprite2D).map(func(f: Node) -> StringName: return f.name)  # its flames
			elif Flames3D.draws() and FIRES.has(is_a[0]):
				c.hides = c.hides.duplicate()  # (the table's is everybody's)
				for one: Array in FIRES[is_a[0]]:
					var child: StringName = one[0]
					c.flames.append(c.node.get_node_or_null(NodePath(child)) as Sprite2D)
					c.burns.append(one[2])
					c.hides.append_array([child, StringName(child + "Glow")])
			c.on_wall = is_a[2] != ON_GROUND
			c.body.scale = MapCam.now.model()
			if is_a[0] == &"relic_bench":
				c.body.set_instance_shader_parameter(&"glass", CANDLELIGHT)
				c.body.set_instance_shader_parameter(&"core", CANDLELIGHT)
			if is_a[3] == "dungeon":
				c.body.layers = 2  # its own fire throws no shadow of it
			elif cave != null and LAMPS.has(is_a[0]):
				c.body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(c.body)
			c.push = _toward() * (FIRE_AT[is_a[0]] * Ground3D.PX / cos(MapCam.now.angle) if FIRE_AT.has(is_a[0]) else 1.0)
			c.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_body_parts(c, Flat3D.NOWHERE)
			return


## Who shows what the body stands for: the picture, and what else of the node is in the solid (a pillar's lines, a lamp's glass).
func _body_parts(c: Card, layer: int) -> void:
	if is_instance_valid(c.of):
		c.of.visibility_layer = layer
	for n: StringName in c.hides:
		var part: CanvasItem = c.node.get_node_or_null(NodePath(n)) as CanvasItem
		if part != null:
			part.visibility_layer = layer
	var g: Sprite2D = c.node.get_node_or_null(^"Glint") as Sprite2D
	if layer == 1 and g != null and g.has_meta(&"flat"):
		g.position = g.get_meta(&"flat")


## The glint of a dead one's sack (FixtureView) is where the solid's mouth is seen, not on the picture's knot: that mouth is over the middle of its tile, and the card
## stands at its foot.
func _on_top(c: Card) -> void:
	var g: Sprite2D = c.node.get_node_or_null(^"Glint") as Sprite2D
	if g == null:
		return
	if not g.has_meta(&"flat"):
		g.set_meta(&"flat", g.position)
	var look: MapCam = MapCam.now
	var box: AABB = c.body.mesh.get_aabb()
	var off: Vector3 = c.body.transform * (box.position + box.size * Vector3(0.5, 1.0, 0.5)) - _foot(c, c.node.position)
	var up: float = off.y - off.dot(look.turned(Vector3.BACK)) * tan(look.angle)
	g.position = (Vector2(off.dot(look.turned(Vector3.RIGHT)), -up * look.rise) / Ground3D.PX - g.texture.get_size() / 2.0).round()


## The camera's way from what it sees.
static func _toward() -> Vector3:
	var look: MapCam = MapCam.now
	return look.turned(Vector3(0.0, sin(look.angle), cos(look.angle)))


## Where the fires of the solid of `c` burn, which is a `key`.
func _light_wicks(c: Card, key: StringName) -> void:
	c.wicks.clear()
	for one: Array in FIRES[key] if FIRES.has(key) and not c.flames.is_empty() else []:
		var kind: int = one[2]
		c.burns[c.wicks.size()] = kind  # a shrine that is cracked burns lower
		var at: Vector3 = one[1]
		var before: float = one[3]
		c.wicks.append(c.body.transform * (Vector3(at.x, at.y * MADE_TALL / MapCam.OLD.rise, at.z) * Ground3D.PX) + MapCam.now.turned(Vector3.BACK) * before * Ground3D.PX)


## Whether the node has nothing for the picture beside its solid.
func _alone(c: Card) -> bool:
	if c.alone_of != c.node.get_child_count():
		c.alone_of = c.node.get_child_count()
		c.alone = true
		for n: Node in c.node.get_children():
			if n != c.of and n is CanvasItem and not c.hides.has(n.name):
				c.alone = false
	return c.alone


func _show_body(c: Card) -> void:
	if c.tex != c.of.texture and bodies().has(c.of.texture):
		c.tex = c.of.texture
		var is_a: Array = bodies()[c.tex]
		var key: StringName = is_a[0]
		var px: Vector2 = is_a[1]
		var file: String = is_a[3]
		c.body.mesh = Solids3D.cold(key, file) if Flames3D.draws() and BURNS_ITSELF.has(key) else Solids3D.mesh(key, file)
		c.opens = _veils(c.body.mesh)
		c.body.set_instance_shader_parameter(&"veils", c.opens)
		c.body.set_instance_shader_parameter(&"veins", 1.0 if String(key).begins_with("pillar_saint") else 0.0)
		_give_wheel(c, key)
		var how: int = is_a[2]
		c.body.position = _stand(c.node.position + c.of.position + c.of.offset + px, how)
		var own: ArrayMesh = deep.body(key) if deep != null else null
		if own != null:
			c.body.mesh = own
			c.body.scale = Vector3.ONE
			c.body.position = deep.body_at(key, Vector2i((c.node.position / Config.TILE).floor()))
			var whole: bool = String(key).begins_with("pillar")
			c.opens = 0.0 if whole else c.opens
			c.body.set_instance_shader_parameter(&"veils", 0.0 if whole else 1.0)  # the rest of its things have a hole however low they are (things.gdshader)
		if key == &"sack":
			_on_top(c)
		_light_wicks(c, key)
	var m: Color = c.of.modulate * c.node.modulate  # a hit's flash is on the one (pillars) or the other (shrines)
	c.body.set_instance_shader_parameter(&"tint", Vector3(m.r, m.g, m.b))
	if c.node.has_meta(CrystalLight.GLASS):
		var item: StringName = c.node.get_meta(CrystalLight.GLASS)
		var g: Color = CrystalLight.hue(item).srgb_to_linear()
		var hot: Color = CrystalLight.core(item).srgb_to_linear()
		c.body.set_instance_shader_parameter(&"glass", Vector3(g.r, g.g, g.b))
		c.body.set_instance_shader_parameter(&"core", Vector3(hot.r, hot.g, hot.b))


## What turns on body `key` of `c` (WHEELS; none on most).
func _give_wheel(c: Card, key: StringName) -> void:
	if not WHEELS.has(key) or c.wheel != null:
		return
	c.wheel = MeshInstance3D.new()
	var its: StringName = WHEELS[key][0]
	var hub: Vector3 = WHEELS[key][1]
	c.wheel.mesh = Solids3D.mesh(its, "props")
	c.wheel.position = hub * Ground3D.PX
	c.body.add_child(c.wheel)


## Turns it by `delta` seconds of the wind there is. It keeps its round shape: the body is stretched upright, this is not.
func _turn_wheel(c: Card, delta: float) -> void:
	c.turned = fposmod(c.turned + delta * lerpf(WHEEL_SPEED, WHEEL_GALE, solids.wind if solids != null else 0.0), TAU)
	c.wheel.basis = Basis.from_scale(Vector3.ONE / c.body.scale) * Basis(Vector3.BACK, -c.turned)


## The hole in solid `c`, which stands by itself at `at`: as wide as a wall's while a foe is behind it beside this machine's player, or that foe came out of the stone.
func _open_wide(c: Card, at: Vector2, delta: float) -> void:
	var to: float = 2.0
	if at.distance_to(hero_at) < FOE_BESIDE * 2.0:
		for foe: Vector2 in foes_at():
			if foe.distance_to(hero_at) < FOE_BESIDE and MapCam.now.in_picture(foe - at).y < 0.0:
				to = 1.0
	if to != c.opens:
		c.opens = move_toward(c.opens, to, VillageView.BEHIND_STEP * Config.NET_TICK_RATE * delta)
		c.body.set_instance_shader_parameter(&"veils", c.opens)


## solid.gdshaderinc's `veils` of solid `m`, which stands by itself: 0 if it is too low to hide who stands behind it, else 2, a hole as large as he is and no larger.
func _veils(m: Mesh) -> float:
	return 0.0 if m == null or m.get_aabb().size.y < LOW_PX * Ground3D.PX / MapCam.OLD.rise else 2.0


func _stand(at: Vector2, how: int) -> Vector3:
	if how == ON_FOOT_OF_WALL and cave != null:
		return cave.surface(at - Vector2(0, 8))[0] * Vector3(1, 0, 1)
	if how == ON_WALL and cave != null:
		return cave.surface(at)[0]
	return ground.at(at)


func _take_lights(c: Card) -> void:
	for l: Node in c.node.find_children("*", "PointLight2D", true, false):
		var light: PointLight2D = l as PointLight2D
		if not c.lights.has(light):
			c.lights.append(light)
			light.visible = false  # the flat light would shine on the floor's picture; View3D has a lamp for it


static func _is_big(n: Node2D) -> bool:
	if n is Player or n is Heretic or n is CreatureView:
		return false
	for s: Node in n.find_children("*", "Sprite2D", true, false):
		var r: Rect2 = (s as Sprite2D).get_rect()
		if r.size.x > SMALL.x - 8 or r.size.y > SMALL_FOOT.y - 8:
			return true
	return false


## A card's mesh: 1 x 1, its foot at the middle of the lower edge.
static func unit() -> ArrayMesh:
	if _unit_mesh == null:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		var at: PackedVector3Array = []
		var uv: PackedVector2Array = []
		var up: PackedVector3Array = []
		for y: float in [1.0, 0.5, 0.0]:  # the middle row goes to the foot's height (foot.gdshaderinc), the middle column over the feet (card.gdshader)
			for x: float in [-0.5, 0.0, 0.5]:
				at.append(Vector3(x, y, 0))
				uv.append(Vector2(x + 0.5, 1.0 - y))
				up.append(Vector3.BACK)
		arr[Mesh.ARRAY_VERTEX] = at
		arr[Mesh.ARRAY_NORMAL] = up
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 4, 0, 4, 3, 1, 2, 4, 2, 5, 4, 3, 4, 7, 3, 7, 6, 4, 5, 8, 4, 8, 7])  # each half's edge goes from the feet to its upper corner
		_unit_mesh = ArrayMesh.new()
		_unit_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _unit_mesh


## The card material of picture `tex`; `sway`: how far the wind bends it.
func material(tex: Texture2D, sway: float) -> ShaderMaterial:
	var key: String = "%d/%.2f" % [tex.get_instance_id(), sway]
	if not _mats.has(key):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = View3D.shader("res://view3d/card.gdshader")
		m.set_shader_parameter(&"sheet", tex)
		m.set_shader_parameter(&"sway", sway)
		if sway == 0.0:
			var soft: ShaderMaterial = ShaderMaterial.new()
			soft.shader = View3D.shader("res://view3d/card_soft.gdshader")
			soft.set_shader_parameter(&"sheet", tex)
			m.next_pass = soft
		_mats[key] = m
	return _mats[key]


## Where px `at` of card `c`'s node is. What hangs on a rock's face is drawn over the ground behind it: a camera that looks along the drawing's own
## slant shows it on the face from there too, another needs its place on the face.
func _foot(c: Card, at: Vector2) -> Vector3:
	if c.on_wall and cave != null and not is_equal_approx(MapCam.now.rise, MapCam.now.along):
		return cave.surface(at)[0]
	return ground.rest(at) if c.rests else ground.at(at)


## Lays card `c` so that the px box `box` (from the node's foot, y down) shows px `src` of its sheet.
func _lay(c: Card, at: Vector2, box: Rect2, src: Rect2, flip: bool = false) -> void:
	var look: MapCam = MapCam.now
	var px: Vector2 = Vector2(1.0, 1.0 / look.rise) * Ground3D.PX
	var foot: Vector3 = _foot(c, at)
	var far: float = 0.0
	if c.fine_find or c.fine_plant or c.fine_drop:  # as high as it is drawn, as the figures are; its shader brings it to the picture's dots, for it is not laid anew every frame
		px = Vector2(1.0, 1.0 / cos(look.angle)) * Ground3D.PX
		far = -1.0
	if (c.tall or c.coarse) and dots.y > 0.0:  # its dots are the picture's own, wherever it stands
		if look != _looked:
			_looked = look
			_right = look.turned(Vector3.RIGHT)
			_upward = look.turned(Vector3(0.0, cos(look.angle), -sin(look.angle)))
			_ahead = look.turned(Vector3(0.0, -sin(look.angle), -cos(look.angle)))
		far = maxf((foot - eye).dot(_ahead), 0.1)
		foot = _on_dot(foot, Vector2(far, far) / lens)
		px = Vector2(1.0, 1.0 / (look.rise if c.coarse else cos(look.angle))) * MapCam.DOTS_PX * far / lens  # the flat game's: as high as ever, for all that is hung over them, and the mouse, goes by that
	if far != c.as_far:
		c.as_far = far
		c.mesh.set_instance_shader_parameter(&"as_far", far)
	c.mesh.position = foot + look.turned(Vector3((box.position.x + box.size.x / 2.0) * px.x, -box.end.y * px.y, 0.0)) + c.push
	c.mesh.rotation.y = look.yaw
	c.mesh.scale = Vector3(box.size.x * px.x * (-1.0 if flip else 1.0), box.size.y * px.y, 1.0)
	var under: float = clampf(box.end.y / box.size.y, 0.0, 1.0) if c.lies else 0.0
	if under != c.under:
		c.under = under
		c.mesh.set_instance_shader_parameter(&"under", under)
	if src != c.src:
		c.src = src
		c.mesh.set_instance_shader_parameter(&"cell", Vector4(src.position.x, src.position.y, src.size.x, src.size.y))


## Where px `px` (from the node's foot) of card `c`'s picture is in the world.
func spot(c: Card, px: Vector2) -> Vector3:
	var look: MapCam = MapCam.now
	return _foot(c, c.at) + look.turned(Vector3(px.x, -px.y / look.rise, 0.0) * Ground3D.PX) + c.push


## Who has a fire of Flames3D's and is in the picture or near it, torches in the air first.
func fires() -> Array[Card]:
	var out: Array[Card] = []
	for c: Card in _alive:
		if c.thrown and c.node.visible and c.at != Vector2.INF:
			out.push_front(c)
		elif not c.wicks.is_empty() and c.body.visible:
			out.append(c)
	return out


## The place nearest to `foot`, as far before the camera, that lies on a corner of the picture's dots, each `one` large there (units).
func _on_dot(foot: Vector3, one: Vector2) -> Vector3:
	var to: Vector3 = foot - eye
	var p: Vector2 = dots / 2.0 + Vector2(to.dot(_right), -to.dot(_upward)) / one
	var off: Vector2 = (p.round() - p) * one
	return foot + _right * off.x - _upward * off.y


## The foot (world px) of what belongs to tile `c` and is no solid: a crop, what is to be gathered. The flat game draws it from the tile's lower edge; in whole dots that edge is
## the lower left one of the picture, and a plant stood half on the next tile.
static func foot_on(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5 if MapCam.now.dotted else 1.0)) * Config.TILE


func _show_plain(c: Card) -> void:
	var s: Sprite2D = c.node as Sprite2D
	var on: bool = s.visible and s.texture != null and s.modulate.a > 0.02
	c.mesh.visible = on
	if not on:
		_shows(c, Rect2())
		return
	var finds: bool = MapCam.now.dotted and FineFinds.cell_of(s).has_area()
	if not finds and bodies().has(s.texture):
		_show_found(c, s)
		return
	if c.tex != s.texture or c.dots_of != MapCam.now:
		c.tex = s.texture
		c.dots_of = MapCam.now
		_under_old = true
		c.fine_find = finds
		c.fine_plant = MapCam.now.dotted and not finds and FinePlants.cell_of(s).has_area()
		c.fine_drop = MapCam.now.dotted and not finds and not c.fine_plant and not s.region_enabled and s.texture.get_width() == Config.TILE \
			and (s.name.begins_with("Drop_") or s.name.begins_with("Gather_"))
		var item: StringName = s.get_meta(&"item", &"")
		c.fallen = FineDrops.dropped(item) if c.fine_drop and s.name.begins_with("Drop_") else null
		if (c.fallen != null) != (c.glint != null):
			if c.glint != null:
				c.glint.free()
			c.glint = FineDrops.glint(c.mesh) if c.fallen != null else null
			if c.fallen != null:
				_fallen.append(c)
			else:
				_fallen.erase(c)
		if c.fallen != null:  # over a large thing in the very same place
			c.mesh.set_instance_shader_parameter(&"fore", 0.0 if FineDrops.big(item) else FineDrops.PALM_NEARER)
		var plant: bool = s.name.begins_with("VillagePlant")
		c.rests = plant  # the bank's reeds under the jetty, not on it
		var grows: bool = plant or s.name.begins_with("Gather_") and not finds or s.name.begins_with("Crop_")
		c.mesh.material_override = material(FineFinds.sheet() if finds else FinePlants.sheet() if c.fine_plant else c.fallen if c.fallen != null else FineDrops.of(s.texture) if c.fine_drop else s.texture, PLANT_SWAY if grows else 0.0)
		c.mesh.set_instance_shader_parameter(&"turns", Vector2(0.0, -1.0 if finds or c.fine_plant or c.fallen != null else 0.0))
		c.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if plant else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if s.modulate.a != c.there:  # a building or tree picture before someone behind it (VillageView.show_behind)
		c.there = s.modulate.a
		c.mesh.set_instance_shader_parameter(&"there", c.there)
	_shows(c, FineFinds.cell_of(s) if finds else FinePlants.cell_of(s) if c.fine_plant else Rect2(Vector2.ZERO, c.fallen.get_size()) if c.fallen != null else Rect2())
	if finds:
		if c.brand != FineFinds.flame(c.shown):
			c.brand = FineFinds.flame(c.shown)
			c.mesh.set_instance_shader_parameter(&"brand", c.brand)
		_lay(c, _stands(c), FineFinds.BOX, c.shown)
		return
	if c.fine_plant:
		_lay(c, _stands(c), FinePlants.BOX, c.shown, FinePlants.turned(s))
		return
	if c.fallen != null:
		_lay(c, _stands(c), FineDrops.box(c.fallen), c.shown)
		return
	if c.fine_drop:
		_lay(c, _stands(c), FineDrops.BOX, Rect2(Vector2.ZERO, FineDrops.of(s.texture).get_size()))
		return
	var src: Rect2 = s.region_rect
	if not s.region_enabled:
		var one: Vector2 = s.texture.get_size() / Vector2(s.hframes, s.vframes)
		src = Rect2(Vector2(s.frame_coords) * one, one)
	_lay(c, _stands(c), s.get_rect(), src, s.flip_h)


func _shows(c: Card, cell: Rect2) -> void:
	if cell != c.shown:
		c.shown = cell
		_under_old = true


## The dark under what grows and lies in the open, in the place of the sun's shadow: that of a thing so low began a hand's breadth away from it, and it hung in the
## air.
func _shade_plain() -> void:
	_under_old = false
	under_plain.begin()
	for c: Card in _plain:
		if not c.shown.has_area():
			continue
		if _feet(c).y < 0.0:  # its picture is still asked for (FineDrops)
			_under_old = true
			continue
		var spot: Transform3D = _under(c)
		under_plain.put(spot.origin, spot.basis.orthonormalized(), spot.basis.x.length(), 1.0)
	under_plain.end()


## What of the ground is under such a card: where the middle of its feet is, the ground's two directions there, and the first as long as they are wide (units).
func _under(c: Card) -> Transform3D:
	var at: Vector2 = _stands(c)
	var feet: Vector3 = _feet(c)
	var turn: Basis = Basis(Vector3.UP, MapCam.now.yaw)
	var lies: Basis = ground.lies(at, FootShade3D.SLOPE_PX) * turn
	lies.x *= feet.y * Ground3D.PX
	return Transform3D(lies, _foot(c, at) + turn.x * feet.x * (-1.0 if c.mesh.scale.x < 0.0 else 1.0) * Ground3D.PX)


## Where on the map the foot of such a card is, and the feet in its picture (FootShade3D.feet_in, from its middle).
func _stands(c: Card) -> Vector2:
	if c.of_tile:
		return foot_on(Vector2i(((c.node.position - Vector2(0.0, 1.0)) / Config.TILE).floor()))
	return c.node.position if c.fallen == null else FineDrops.foot(c.fallen, c.node.position - Vector2(0.0, 0.5 * Config.TILE))


func _feet(c: Card) -> Vector3:
	return FineDrops.feet(c.fallen) if c.fallen != null else FineFinds.feet(c.shown) if c.fine_find else FinePlants.feet(c.shown)


## Plain picture `n` stands `much` as high as it is for this frame, and the wider the lower (Grows3D). Null, or one without a card: nothing.
func stretch(n: Sprite2D, much: float) -> void:
	var c: Card = _of.get(n) if n != null else null
	if c == null or not c.plain or c.mesh == null:
		return
	_show_plain(c)
	if not c.mesh.visible:
		return  # not laid out anew: it would add up
	c.mesh.scale *= Vector3(1.0 + (1.0 - much) * 0.35, much, 1.0)


## A stone or a mushroom to be picked up: a solid by itself, no picture (but for FineFinds').
func _show_found(c: Card, s: Sprite2D) -> void:
	if c.tex != s.texture:
		c.tex = s.texture
		var is_a: Array = bodies()[c.tex]
		var key: StringName = is_a[0]
		var px: Vector2 = is_a[1]
		var file: String = is_a[3]
		var tile: Vector2i = Vector2i((s.position / Config.TILE).floor())
		c.mesh.mesh = Solids3D.mesh(key, file)
		c.mesh.scale = MapCam.now.model()
		c.mesh.set_instance_shader_parameter(&"veils", _veils(c.mesh.mesh))
		c.mesh.rotation.y = (WangTable.hash01(tile.x + 401, tile.y + 811) * 2.0 - 1.0) * (TURN_STONE if String(key).begins_with("stone") else TURN_MUSHROOM)
		var middle: Vector3 = c.mesh.mesh.get_aabb().get_center() * Vector3(1, 0, 1)  # it turns where it lies
		c.mesh.position = _stand(_stands(c) + s.offset + px, ON_GROUND) + middle - c.mesh.basis * middle
	c.mesh.set_instance_shader_parameter(&"tint", Vector3(s.modulate.r, s.modulate.g, s.modulate.b))


## Every frame, once everyone has moved: `center` is the middle of the view (world px).
func follow(center: Vector2, delta: float = 1.0) -> void:
	for n: Node2D in _fresh:
		_dress(n)
	_fresh.clear()
	for k: int in mini(_plain.size(), 40):
		_turn = (_turn + 1) % _plain.size()
		_show_plain(_plain[_turn])
	var seen: float = SkillVfx.arc_seen()
	for c: Card in _over:
		RenderingServer.canvas_item_set_transform(c.loft, over(c.node, c.high, seen))
	if embers != null:
		embers.begin()
	shades.begin()
	_barred.clear()
	_named.clear()
	_lows.clear()
	_sheer_was = _sheer
	_sheer = []
	_look_past()
	var him: TallView = TallView.of(hero) if hero != null and is_instance_valid(hero) and hero.is_visible_in_tree() else null
	for c: Card in _alive:
		var n: Node2D = c.node
		var at: Vector2 = _where(c, delta)
		if not n.visible or not near.has_point(at - center):
			c.mesh.visible = false
			if c.body != null:
				c.body.visible = false
			_far(c, true)
			continue
		if c.body != null:
			c.body.visible = true
			_show_body(c)
			if c.opens > 0.0 and MapCam.now.dotted:
				_open_wide(c, at, delta)
			if c.wheel != null:
				_turn_wheel(c, delta)
			if _alone(c):
				c.mesh.visible = false
				_far(c, true)
				continue
		if c.grows:
			_grow(c)
		if c.cell < 0 and not _near(c):
			continue
		RenderingServer.canvas_item_set_transform(c.item, Transform2D(0.0, Vector2.ONE * c.fine, 0.0, (-c.box.position - n.position) * c.fine))
		if c.kids != n.get_child_count():
			_raise_words(c)
		if c.loft.is_valid():
			c.loft_at = _whole(at - up_of(at, c.high if letter == 0.0 or not _named_low(n) else 0.0))
			RenderingServer.canvas_item_set_transform(c.loft, Transform2D(0.0, c.loft_at))
			if is_instance_valid(c.says) and c.says.visible:  # one speaks at a time (SpeechBubble.say)
				voice.position = ((shown(at, c.high) + Vector2(0.0, c.high)) * said * screen).round()
		var there: float = _thin(n)
		var comes: float = 0.0
		if n is BossView:  # the boss before a player it hides (BossFightView.someone_behind)
			var rig_there: float = _thin((n as BossView).rig)
			if there < 1.0 or rig_there < 1.0:
				_sheer.append(c)
			if not MapCam.now.dotted:
				there = minf(there, rig_there)
			else:    # as much as a foe is, whose outline is left too: with BEHIND_ALPHA it was an empty one
				rig_there = 1.0 - (1.0 - rig_there) * (1.0 - VEIL) / (1.0 - VillageView.BEHIND_ALPHA)
				if rig_there != c.veil:
					c.veil = rig_there
					_see_through(c, 0.0)
		elif n is Heretic:
			_veil(c, him, delta)
			if MapCam.now.dotted:  # who comes (CombatView._fade_in) gathers from his feet up, as he goes to ash from his head down: thinned out he was a net
				comes = 0.0 if (n as Heretic).warned else 1.0 - there
				there = 1.0
		var fore: float = _fore(c) if not _sheer_was.is_empty() and (n is Player or n is Heretic or n is CreatureView) else 0.0
		var roofed: bool = n == hero and _trunk or deep != null and c.veil == 1.0 and _by_pillar(n, at) or _past > 0.0 and (n is Player or n is Heretic or n is CreatureView) and at.distance_to(hero_at) < ROOF_NEAR * (ROOF_KEEPS if c.roofed else 1.0) and _behind_roof(at)
		if roofed != c.roofed:
			c.roofed = roofed
			c.mesh.sorting_offset = 0.0 if not roofed else SHOWN.y if n == hero else SHOWN.x
			_see_through(c, c.whole)
		if fore != c.fore:
			c.fore = fore
			c.mesh.set_instance_shader_parameter(&"fore", fore)
		if there != c.there:
			c.there = there
			c.mesh.set_instance_shader_parameter(&"there", there)
		c.mesh.visible = there - comes > 0.02
		if n is Heretic:
			_put_bar(c, n as Heretic)
		_lay(c, at, c.box, c.on_sheet)
		if embers != null and n is Heretic:
			_brand(c, n as Heretic, at, there - comes)
		var ash: float = (n as Heretic).ash if n is Heretic else (n as CreatureView).ash if n is CreatureView else 0.0
		if ash == 0.0:
			ash = -comes
		if ash != c.gone:
			if c.gone <= 0.0 and ash > 0.0 and View3D.live != null and View3D.live.debris != null:
				View3D.live.debris.ash(at)
			c.gone = ash
			c.mesh.set_instance_shader_parameter(&"gone", ash)
		if c.walks != null and c.mesh.visible and c.walks.is_visible_in_tree():  # a dead player's body is gone, his card is not
			_shade(c, at, there * (1.0 - absf(ash)), delta)
	_part_bars(delta)
	_thin_names(delta)
	if embers != null:
		embers.end()
	shades.end()
	if _under_old:
		_shade_plain()


## Whoever has a figure of his own for this look is shown by it, if there is a cell for it. He may take another class while he stands there.
func _grow(c: Card) -> void:
	var own: TallSheet = TallView.sheet_of(c.node) if MapCam.now.dotted else null
	var has: TallView = TallView.of(c.node)
	c.figure = has
	if own != null and (c.cell < 0 or not c.tall) and not _widen(c):
		own = null
	if (own != null) == c.tall and (has.sheet if has != null else null) == own:
		if own != null and c.walks != has.body():  # of another tall class, or he took his weapon (TallSheet.ARMED): another picture
			c.walks = has.body()
			for s: Sprite2D in has.parts.values() if c.cell >= 0 else [] as Array[Sprite2D]:
				_glow(s, c)
		return
	_far(c, true)
	c.tall = own != null
	if has != null:
		TallView.give(c.node, false)
	TallView.give(c.node, c.tall)
	c.figure = TallView.of(c.node)
	c.walks = FootShade3D.body_of(c.node)
	c.step = []
	c.shade.x = INF


## Makes sure that there is a cell for a figure of `c`'s own; false: there is none.
func _widen(c: Card) -> bool:
	if not (_free_middle if c.middle else _free_tall).is_empty():
		return true
	if c.middle and _middle_at.size() < MIDDLE_ROWS:
		for i: int in range(MIDDLE_COLS - 1, -1, -1):
			_free_middle.append(_middle_at.size() * MIDDLE_COLS + i)
		_middle_at.append(sheet.size.y)
		sheet.size.y += MIDDLE.y
	elif not c.middle and _tall_at < 0:
		for i: int in range(TALL_COLS * TALL_ROWS - 1, -1, -1):
			_free_tall.append(i)
		_tall_at = sheet.size.y
		sheet.size.y += TALL.y * TALL_ROWS
	else:
		return false
	return true


## The dark under the feet of `c`, who stands at `at`: `much` of it.
func _shade(c: Card, at: Vector2, much: float, delta: float) -> void:
	var b: Sprite2D = c.walks
	if c.node is BossView:  # its picture's own was a black disc here; the tint that says it is exposed stays
		(c.node as BossView).shadow.visible = (c.node as BossView).exposed
	var now: Array = [b.texture, b.region_rect, b.frame, b.global_transform.x.x, b.global_position - c.node.global_position] if not c.tall else c.step
	var laid_: float = c.figure.lies() if c.tall else 0.0
	if laid_ != c.laid:
		c.laid = laid_
		c.mesh.set_instance_shader_parameter(&"laid", laid_)
	if c.tall:
		c.feet = c.figure.feet()
		if c.feet == FootShade3D.UNKNOWN:
			return
	elif now != c.step:
		var feet: Vector3 = FootShade3D.under(c.node, b)
		if feet != FootShade3D.UNKNOWN:
			c.step = now
			c.feet = feet
		elif c.step.is_empty():
			return
	var to: Vector4 = Vector4(c.feet.x, -c.feet.z, c.feet.y, 1.0 if c.feet.y > 0.0 else 0.0)
	if c.feet.z > FootShade3D.AIR_PX and c.laid == 0.0 and not FootShade3D.fallen(c.node):
		to = Vector4(c.feet.x, 0.0, c.feet.y * FootShade3D.AIR_WIDER, FootShade3D.AIR)
	c.shade = to if c.shade.x == INF else c.shade.lerp(to, 1.0 - exp(-delta * FootShade3D.FOLLOW))
	var turns: Vector2 = Vector2(c.shade.x / c.box.size.x, 1.0)  # the node's foot is in the middle of its cell
	if not turns.is_equal_approx(c.turns):
		c.turns = turns
		c.mesh.set_instance_shader_parameter(&"turns", turns)
	var on: Vector2 = at + MapCam.now.on_map(Vector2(c.shade.x, c.shade.y))
	if on.distance_squared_to(c.slope_at) > FootShade3D.SLOPE_PX * FootShade3D.SLOPE_PX:
		c.slope_at = on
		c.slope = ground.lies(on, FootShade3D.SLOPE_PX) * Basis(Vector3.UP, MapCam.now.yaw)  # wide along the picture, not along the map
	shades.put(_foot(c, on), c.slope, c.shade.z * Ground3D.PX, c.shade.w * much, c.figure.deep() * Ground3D.PX if c.laid > 0.0 else 0.0)


## card.gdshader that marks its px in the stencil with a 2, for card_behind.gdshader and what lies on the ground (a sign's dark leaves a 1 there, warn_under.gdshader): the cards of the sheet alone (the folk's, and what else is drawn there). To mark
## the leaves that hide him instead cost a sixth more of a frame in a new village (measured).
static func marking() -> Shader:
	if _marks == null:
		_marks = _card_with("shader_type spatial;\n", "shader_type spatial;\nstencil_mode write, compare_always, 2;\n")
	return _marks


## card.gdshader for the inside of who is seen through (_veil, or the boss): half clear, over what is behind him, in the same light. It marks its px as the
## others do: the village's shade, a coal's air and the dark under a sign (warn_under.gdshader) are then his or not his all over, not only on his outline.
static func clear() -> Shader:
	if _clear == null:
		_clear = _card_with("shader_type spatial;\nrender_mode ", "shader_type spatial;\nstencil_mode write, compare_always, 2;\n#define WITHIN\nrender_mode depth_draw_never, ")
	return _clear


## The same that draws of who is behind a roof (Roofs), or a trunk, what it hides of him, and nothing of who is seen anyway: only where something stands before him by more than HIDES_FROM, for
## the grass at his feet hides them still. (A mark of their own from the buildings, in the stencil, cost up to a tenth more of a frame in the village.)
static func through() -> Shader:
	if _through == null:
		_through = _card_with("shader_type spatial;\nrender_mode ", "shader_type spatial;\nstencil_mode read, compare_not_equal, 2;\n#define THROUGH %.2f\nrender_mode depth_draw_never, depth_test_inverted, " % HIDES_FROM)
	return _through


static func _card_with(was: String, now: String) -> Shader:
	var out: Shader = Shader.new()
	out.code = View3D.shader("res://view3d/card.gdshader").code.replace(was, now).replace("#include \"", "#include \"res://view3d/")
	return out


## The bar of a foe right before the player goes under that foe's feet: over his head it lies on the player's face, for the player is the taller of the two.
func _put_bar(c: Card, h: Heretic) -> void:
	var off: Vector2 = MapCam.now.in_picture(c.at - hero_at)
	var more: float = BAR_KEEP if c.low else 0.0
	var reach: float = (-h.raised_y() - Heretic.BAR_SIZE.y - 1 - WAIST) * MapCam.now.along / MapCam.now.rise    # px of the ground
	var low: bool = hero != null and hero.visible and absf(off.x) < BAR_ASIDE + more and off.y > -1.0 - more and off.y < reach + more
	var barred: bool = h.bar.visible and c.mesh.visible and c.loft.is_valid()
	if barred:
		_barred.append(c)
	if h.trick_name != null and h.trick_name.visible and c.mesh.visible and c.loft.is_valid():
		_named.append(c)
	var goes_up: float = (h.number_over() + Config.NUMBER_RISE_PX + Config.NUMBER_LINE_PX - CHIN) * MapCam.now.along / MapCam.now.rise
	var still: float = BAR_KEEP if h.bar_under > 0.0 else 0.0
	h.bar_under = 0.0
	if low or hero != null and hero.visible and absf(off.x) < BAR_ASIDE + still and off.y > -1.0 - still and off.y < goes_up + still:
		_lows.append(c)
	if low != c.low or not barred:
		c.low = low
		c.row = 0.0
		c.row_now = INF
		h.bar_up = 0.0


## Bars that would lie on each other, or a low one on a hurt foe who stands before its own, go into rows: the foremost foe's is the nearest to his own figure,
## the others' farther under his feet, or with the name farther up, over the marks too, which stay. One over a head that meets a low one goes down onto that
## head. So each is seen, and none is taken for another's. The name of the elite who is near lies on none either: those behind him go over it.
func _part_bars(delta: float) -> void:
	_barred.sort_custom(func(a: Card, b: Card) -> bool:    # who has a row keeps it till he is BAR_KEEP px before the other
		if a.low != b.low:
			return a.low
		var far: float = MapCam.now.in_picture(a.at - b.at).y + (absf(b.row) - absf(a.row)) / BAR_ROW * BAR_KEEP
		return far > 0.0 if far != 0.0 else a.node.get_instance_id() < b.node.get_instance_id())
	var taken: Array[Rect2] = []    # px of the upper picture: the low bars, then those over heads with the marks there
	var lows: int = 0
	var down: Array[Rect2] = []    # the low bars and those that went down under one
	var names: Array[Rect2] = []
	for c: Card in _named:
		if not _barred.has(c):
			names.append(_name_place(c, 0.0))
	for c: Card in _barred:
		var h: Heretic = c.node
		var own: float = (c.at - up_of(c.at)).y + LOW_BAR_Y if c.low else c.loft_at.y + h.bar_y()
		var marks: float = 0.0 if c.low else float(h.marks_over_bar())
		var over: float = 0.0 if signs() else marks
		var with: float = marks - over    # they go with the bar
		var keep: float = BAR_KEEP if c.row != 0.0 else 0.0    # only where the way back is a jump
		var y: float = own
		var rises: bool = false    # a low one that lay on another's name: from there on it goes up
		for turn: int in BAR_TURNS:
			var was: float = y
			for k: int in taken.size():
				var it: Rect2 = taken[k]
				var aside: float = absf(it.get_center().x - c.loft_at.x)
				if aside >= Heretic.BAR_SIZE.x + 2 + keep:
					continue
				if rises:
					if y > it.position.y - 4.0 and y < it.end.y + 2.0:
						y = it.position.y - 4.0
				elif c.low or k < lows:
					if y < it.end.y + 2.0 and (y > it.position.y - 4.0 - keep or c.low and aside < BAR_ON + keep / 2.0):
						y = it.end.y + 2.0
				elif y > it.position.y - 4.0 - (keep if over > 0.0 else 0.0) and y - with < it.end.y + 2.0 + keep:
					y = minf(y, minf(it.position.y, own - over if over > 0.0 else INF) - 4.0)
			for it: Rect2 in names:
				if not c.low and absf(it.get_center().x - c.loft_at.x) < (it.size.x + Heretic.BAR_SIZE.x) / 2.0 + 1.0 + keep \
						and y > it.position.y - 4.0 - (keep if over > 0.0 else 0.0) and y - with < it.end.y + 2.0 + keep:
					y = minf(y, minf(it.position.y, own - over if over > 0.0 else INF) - 4.0)
			for other: Card in _named:
				var it: Rect2 = _name_place(other, 0.0)
				if c.low and other != c and absf(it.get_center().x - c.loft_at.x) < (it.size.x + Heretic.BAR_SIZE.x) / 2.0 + 1.0 + keep \
						and y > it.position.y - 4.0 - OFF_NAME and y < it.end.y + 2.0 + keep:    # up, onto his own shins: farther down it would be over the head of him whose name it is
					y = it.position.y - 4.0 - OFF_NAME
					rises = true
			if y == was:
				break
		taken.append(Rect2(c.loft_at.x - Heretic.BAR_SIZE.x / 2.0 - 1.0, y - 1.0 - with, Heretic.BAR_SIZE.x + 2, Heretic.BAR_SIZE.y + 2 + with))
		lows += int(c.low)
		if c.low or y > own:
			down.append(taken[-1])
		if over > 0.0:
			taken.append(Rect2(c.loft_at.x - Heretic.BAR_SIZE.x / 2.0 - 1.0, own - over, Heretic.BAR_SIZE.x + 2, over - 2.0))
		c.row = y - own
		if _named.has(c):
			names.append(_name_place(c, 0.0 if c.low else minf(c.row, 0.0)))
		if not c.low and c.row_now != 0.0 and c.row_now != INF:    # the bar goes on from where it is seen, though his arm goes up or down
			c.row_now += c.bar_was - h.bar_y()
		c.bar_was = h.bar_y()
		c.row_now = c.row if c.row_now == INF else move_toward(c.row_now, c.row, delta * BAR_GLIDE * maxf(1.0, absf(c.row - c.row_now) / BAR_ROW))
		var by: float = _whole(Vector2(0.0, c.row_now)).y
		var at: float = own + by - c.loft_at.y if c.low or by > 0.0 else float(h.bar_y())
		if h.bar.position.y != at:
			h.bar.position.y = at
		h.bar_up = 0.0 if c.low else maxf(-by, 0.0)
		if h.bar_up > 0.0:
			RenderingServer.canvas_item_set_transform(c.loft, Transform2D(0.0, c.loft_at - Vector2(0.0, h.bar_up)))
	for c: Card in _lows:    # hurt or not yet: his first blow's number too
		var h: Heretic = c.node
		var foot: float = (c.at - up_of(c.at)).y
		h.bar_under = BAR_UNDER + (maxf(c.row, 0.0) if c.low else 0.0)
		var k: int = 0
		while k < down.size():    # and no other's bar is under its line
			var it: Rect2 = down[k]
			k += 1
			if absf(it.get_center().x - c.loft_at.x) < Heretic.BAR_SIZE.x + 2 and it.end.y - foot > h.bar_under + 0.01 \
					and it.position.y - foot < h.bar_under + UiText.LINE:
				h.bar_under = it.end.y - foot
				k = 0
		if c.low and not h.bar.visible and h.bar_under > BAR_UNDER:    # the bar this blow brings
			h.bar_under += BAR_ROW


## An elite's name that lies on this machine's player, on the marks over his head or on what is told of him there lets them be seen (HeadName.make_way).
## Where the picture is of whole dots it steps aside of him and his marks (HeadName.step_aside), and is let through on any number: another foe's white one was lost
## in the name's own letters. (In the older looks his own begins on his name.)
func _thin_names(delta: float) -> void:
	if _named.is_empty():
		return
	var own: Card = _of.get(hero) if hero != null and is_instance_valid(hero) and hero.is_visible_in_tree() else null
	var his: Array[Rect2] = []
	var him: Rect2 = _hero_place(own) if own != null and MapCam.now.dotted else Rect2()
	if MapCam.now.dotted:
		his = Feel.told_of(null)
	elif own != null:
		his = Feel.told_of(hero)
		his.append(_hero_place(own))
	for c: Card in _named:
		var h: Heretic = c.node
		var its: Rect2 = _name_place(c, -h.bar_up)
		h.trick_name.step_aside(its, him, maxf(letter, 1.0), delta)
		its = _name_place(c, -h.bar_up)
		h.trick_name.make_way(his.any(func(r: Rect2) -> bool: return r.intersects(its)), delta)


## What the player of `c` takes of the upper picture (px): his figure from the feet to the top of his head, and the marks over it.
func _hero_place(c: Card) -> Rect2:
	var foot: float = (c.at - up_of(c.at)).y
	var over: Vector2 = c.at - up_of(c.at, head())
	var top: float = over.y - head()
	var marks: EffectMarks = (c.node as Player).effect_marks if c.node is Player else null
	if marks != null and not marks.shown.is_empty():
		top = minf(top, over.y + marks.position.y + EffectMarks.MARK_Y + EffectMarks.SIZE - EffectMarks.FABLE_SIZE)
	return Rect2(over.x - HERO_WIDE / 2.0, top, HERO_WIDE, maxf(foot - top, 0.0))


## Where the name over the foe of `c` is in the upper picture (px), his bar `up` from its place (below 0: over it).
static func _name_place(c: Card, up: float) -> Rect2:
	var its: Rect2 = (c.node as Heretic).trick_name.place()
	its.position += c.loft_at + Vector2(0.0, up)
	return its


## The coal in the hand of heretic `h`, its red on his card, and his shape where he is hidden.
func _brand(c: Card, h: Heretic, at: Vector2, there: float) -> void:
	var much: float = Embers3D.on(h)
	var where: Vector2 = (Embers3D.place(h) - c.box.position) * c.fine
	var brand: Vector3 = Vector3(where.x, where.y, much)
	var shape: ShaderMaterial = null if c.roofed else _behind    # he shows through the roof himself
	if c.mesh.material_overlay != shape:
		c.mesh.material_overlay = shape
	if brand != c.brand:
		c.brand = brand
		c.mesh.set_instance_shader_parameter(&"brand", brand)
	if much > 0.0:
		embers.carry(h, _foot(c, at), there, c.fore)


## Foe `c` before this machine's player, whose figure is `him` (null: he has none, or is not seen), is made see-through while he stands there and hides too much of him,
## whatever kind he is: all of him but his outline and the marks over his head; his shadow, his bar, his numbers and what he warns of on the ground are not on his card.
func _veil(c: Card, him: TallView, delta: float) -> void:
	var over: bool = him != null and c.figure != null and _hides(c, him) >= (HIDES_STILL if c.veils else _hides_from())
	c.hid_for = c.hid_for + Config.NET_TICK_RATE * delta if over else 0.0
	c.veils = c.hid_for > HIDES_TICKS
	var was: float = c.veil
	c.veil = move_toward(c.veil, VEIL if c.veils else 1.0, VillageView.BEHIND_STEP * Config.NET_TICK_RATE * delta)
	if c.veil < 1.0:
		_sheer.append(c)
	elif was == 1.0:
		return
	var whole: float = maxf((c.node as Heretic).bar_y() - c.box.position.y, 0.0) * c.fine
	var struck: bool = MapCam.now.dotted and c.figure != null and c.figure.modulate == Player.HIT_FLASH
	if whole != c.whole or was != c.veil or struck != c.struck:
		c.whole = whole
		c.struck = struck
		_see_through(c, whole)


## Draws card `c` as see-through as it is now, below row `from` of its cell. Who shows through a roof is whole where he is seen: there is one thing more drawn of him already.
func _see_through(c: Card, from: float) -> void:
	c.mesh.set_instance_shader_parameter(&"veil", Vector2(1.0 if c.struck or c.roofed else c.veil, from))
	c.mesh.material_override = _roofed_mats[int(c.node is Heretic or c.node is BossView)] if c.roofed else _sheer_mat if c.veil < 1.0 and MapCam.now.dotted else _sheet_mat


## Whether this machine's player is behind a roof: he shows through it then, and with him who is near him and what warns of something (past_roof). And whether a
## trunk stands right before him.
func _look_past() -> void:
	var past: float = Roofs.PAST if town != null and MapCam.now.dotted and hero != null and is_instance_valid(hero) and hero.is_visible_in_tree() and _behind_roof(hero_at) else 0.0
	if past != _past:
		_past = past
		RenderingServer.global_shader_parameter_set(&"past_roof", past)
	_trunk = MapCam.now.dotted and cave == null and deep == null and hero != null and is_instance_valid(hero) and FixtureView.trunk_before(data, hero_at)


## Whether `n`, who has his feet `at`, is somebody behind a pillar of a wide dungeon's last room. It stays whole and what it hides of him shows through it, dark with a pale
## edge as a roof's: with a hole in it he stood on what was left, a statue on its foot, whether he was one step behind it or four.
func _by_pillar(n: Node2D, at: Vector2) -> bool:
	if not MapCam.now.dotted or not (n is Player or n is Heretic or n is BossView or n is CreatureView):
		return false
	for c: Vector2i in deep.plan.pillars:
		var off: Vector2 = MapCam.now.in_picture((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE - at)
		if off.y > 0.0 and off.y < PILLAR_NEAR.y and absf(off.x) < PILLAR_NEAR.x:
			return true
	return false


func _behind_roof(at: Vector2) -> bool:
	return Roofs.behind(ground.at(at) - town.position, town.roofs_now()) > Roofs.HIDES


## How much of `him`, the player's figure, foe `c` hides (0 .. 1); none, if a wall is between them.
func _hides(c: Card, him: TallView) -> float:
	var off: Vector2 = MapCam.now.in_picture(c.at - hero_at)
	if off.y <= 0.0 or off.y > SHEER_REACH.y or absf(off.x) > SHEER_REACH.x:
		return 0.0
	var much: float = c.figure.hides(him, off * Vector2(1.0, MapCam.now.sine))
	return much if much >= HIDES_STILL and before_boss(hero_at, c.at, data) > 0.0 else 0.0


static func _hides_from() -> float:
	var asked: float = CliOptions.current().test_see_through
	return HIDES if asked < 0.0 else INF if asked == 0.0 else asked


## before_boss for `c`, of all who are see-through, and over that one as he is drawn himself. A foe who is so stays behind another: the player is before both.
func _fore(c: Card) -> float:
	var most: float = 0.0
	for s: Card in _sheer_was:
		if s == c or c.veil < 1.0 and s.veil < 1.0:
			continue
		var much: float = before_boss(c.at, s.at, data)
		if much > 0.0:
			most = maxf(most, much + s.fore)
	return most


## How much nearer (units, in depth alone: he stands where he stood, in the same light) who has his feet `at` is drawn while the boss at `boss` is
## see-through for somebody behind it (BossFightView.someone_behind; or a foe: _veil): over it, or the two are one shape. The players and the foes there, all of them, in the
## order they stand in; nobody through a wall or a pillar between.
static func before_boss(at: Vector2, boss: Vector2, on: WorldData) -> float:
	var off: Vector2 = MapCam.now.in_picture(boss - at)
	if off.y <= 0.0 or off.y > SHEER_REACH.y or absf(off.x) > SHEER_REACH.x:
		return 0.0
	if on != null:
		for step: int in ceili(off.y * 2.0 / Config.TILE) + 1:
			for side: float in ([-SHEER_HALF, SHEER_HALF] if MapCam.now.turns == 0 else [-SHEER_HALF, 0.0, SHEER_HALF]) as Array[float]:  # turned, a tile's corner fits between the two
				var there: Vector2 = at + MapCam.now.on_map(Vector2(side, maxf(minf(step * Config.TILE / 2.0, off.y - 1.0), 0.0)))
				if Movement.is_blocked(on, Vector2i((there / Config.TILE).floor())):
					return 0.0
	return off.y * Ground3D.PX / cos(MapCam.now.angle) * (1.0 - SHEER_ORDER) + SHEER_MORE


## How much of `n` is drawn, for one who fades: whole in the picture (its px would be cut off below a half), thinned out by card.gdshader.
static func _thin(n: Node2D) -> float:
	var a: float = n.modulate.a
	if a < 1.0:
		RenderingServer.canvas_item_set_modulate(n.get_canvas_item(), Color(n.modulate, 1.0))
	return a


## Where the players, the foes and the beasts in the picture stand (world px), by instance id: the grass gives way to them (Decor3D).
func walkers() -> Dictionary[int, Vector2]:
	var out: Dictionary[int, Vector2] = {}
	if hero != null and is_instance_valid(hero):  # first: Decor3D.FEET are the most it takes
		out[hero.get_instance_id()] = hero_at
	for c: Card in _alive:
		if c.mesh.visible and is_instance_valid(c.node) and (c.node is Player or c.node is Heretic or c.node is CreatureView):
			out[c.node.get_instance_id()] = c.at
	return out


## What lies about near the player and presses the grass down (Decor3D.press): the nearest first, `most` of them. By instance id: where it is.
func lying(most: int) -> Dictionary[int, Vector2]:
	var near: Array[Card] = _fallen.filter(func(c: Card) -> bool: return is_instance_valid(c.node) and c.node.position.distance_to(hero_at) < LIES_WITHIN)
	if near.size() > most:
		near.sort_custom(func(a: Card, b: Card) -> bool: return a.node.position.distance_squared_to(hero_at) < b.node.position.distance_squared_to(hero_at))
		near.resize(most)
	var out: Dictionary[int, Vector2] = {}
	for c: Card in near:
		out[c.node.get_instance_id()] = c.node.position - Vector2(0.0, 0.5 * Config.TILE)
	return out


## Where the players on this map are (world px).
func players() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c: Card in _alive:
		if is_instance_valid(c.node) and c.node is Player:
			out.append(c.node.position)
	return out


## Where the player who is at `p` by the rules (world px) is drawn between two ticks; `p`: nobody is.
func drawn_by(p: Vector2) -> Vector2:
	var who: Player = player_at(p)
	return between(who) if who != null else p


## The player who is at `p` by the rules (world px); null: nobody.
func player_at(p: Vector2) -> Player:
	for c: Card in _alive:
		if is_instance_valid(c.node) and c.node is Player and (c.node as Player).sim_position.is_equal_approx(p):
			return c.node as Player
	return null


## Where animal `c` is drawn now: between two ticks, as its card (where the rules have it, if it has none).
func animal(c: CreatureSim) -> Vector2:
	for card: Card in _alive:
		if is_instance_valid(card.node) and card.node is CreatureView and (card.node as CreatureView).sim_id == c.id and card.at.distance_to(c.pos) < Config.TILE:
			return card.at
	return c.pos


## What lies or stands in `area` (world px) besides people and the solids a wide dungeon has pictures of.
func things_in(area: Rect2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c: Card in _plain + _alive:
		if is_instance_valid(c.node) and area.has_point(c.node.position) and not (c.node is Player or c.node is Heretic or c.node is CreatureView or c.node is BossView):
			out.append(c.node.position)
	return out


## The players on this map.
func folk() -> Array[Player]:
	var out: Array[Player] = []
	for c: Card in _alive:
		if is_instance_valid(c.node) and c.node is Player:
			out.append(c.node as Player)
	return out


## The cards of the heretics there are to see.
func foes() -> Array[Card]:
	var out: Array[Card] = []
	for c: Card in _alive:
		if c.mesh.visible and is_instance_valid(c.node) and c.node is Heretic:
			out.append(c)
	return out


## Where they stand (world px).
func foes_at() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c: Card in foes():
		out.append(c.at)
	return out


## Where player `p` is between two ticks: as Player.update_draw, but not on whole px, which are several of the window's.
static func between(p: Player) -> Vector2:
	if p.drawn_between():
		return p.tick_from.lerp(p.sim_position, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0))
	return p.position


## Where who walks is, not on whole px: as its node tells, if that is where the node is.
static func stands(n: Node2D) -> Vector2:
	var at: Vector2 = n.position
	if n is Heretic:
		at = (n as Heretic).stands
	elif n is CreatureView:
		at = (n as CreatureView).stands
	elif n is VillagerView:
		at = (n as VillagerView).stands
	elif n is BossView:
		at = (n as BossView).stands
	return at if at.distance_to(n.position) < 1.5 else n.position


func _where(c: Card, delta: float) -> Vector2:
	if c.node == hero:
		c.at = hero_at
	elif c.node is Player:
		c.at = between(c.node as Player)
	elif c.glides and (not told or c.node is VillagerView):
		if c.way == null:
			c.way = TickWay.new()
		c.at = c.way.over(stands(c.node), true, GLIDE_MAX_PX)
	elif c.glides and c.at.distance_to(c.node.position) <= GLIDE_MAX_PX:
		c.at = c.at.lerp(stands(c.node), 1.0 - exp(-delta * GLIDE))
	else:
		c.at = c.node.position
	return c.at


func _raise_words(c: Card) -> void:
	c.kids = c.node.get_child_count()
	_take_lights(c)
	for n: Node in c.node.get_children():
		if (n is HeadName or n is SpeechBubble or n.name in WORDS or _is_sign(n)) and not c.lofted.has(n):
			if not c.loft.is_valid():
				c.loft = _new_loft()
			var item: CanvasItem = n as CanvasItem
			c.says = n as SpeechBubble if n is SpeechBubble else c.says
			RenderingServer.canvas_item_set_parent(item.get_canvas_item(), voice.get_canvas_item() if n == c.says else c.loft)
			c.lofted.append(n as Node2D)
	c.high = -(c.node as Heretic).rest_y() if c.node is Heretic else float(-(c.node as CreatureView).bar_y()) if c.node is CreatureView else head()


## Whether what tells of the effects on someone (a leader's not: his stand over his own great height) is written over him, in a bar's px and next to it.
static func signs() -> bool:
	return MapCam.now.dotted


func _is_sign(n: Node) -> bool:
	return signs() and n.name in SIGNS and not n.get_parent() is BossView


## How far over the feet (px) what is written over someone is held to him: a new map's right at his head, or the name of one far off lay on his hat, and that
## of one near stood high over it (the names are as large there, he is not).
static func head() -> float:
	return MapCam.FIGURE_PX if MapCam.now.share > 0.0 else HEAD


func _new_loft() -> RID:
	var r: RID = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(r, _entities.get_canvas())
	RenderingServer.canvas_item_set_visibility_layer(r, Flat3D.ABOVE)
	RenderingServer.canvas_item_set_default_texture_filter(r, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	return r


## card.gdshader's `own` of a heretic. A dungeon's `shine` (DeepLook.SHINE) is no night's: there it is the same whatever the hour.
static func own_light(below: bool) -> Vector2:
	var asked: float = CliOptions.current().test_night_glow
	var much: float = asked if asked >= 0.0 else OWN_LIGHT
	return Vector2(0.0, much) if below else Vector2(much, 0.0)


## The px of the upper picture over which point `w` of its plane lies; where it stands (letter), any point. Lying, its px are as high as the camera sees them
## on every map, or on a deeper one (Ground3D.A) all that is written would be pressed flat; so only at `row` they are the ground's, and up_of has the way for
## the rest.
func written(w: Vector3) -> Vector2:
	if letter > 0.0:
		return paper.position + _drawn(w) / letter
	return Vector2(w.x / Ground3D.PX, w.z * MapCam.now.page / Ground3D.PX + row * (1.0 - 1.0 / MapCam.now.per_letter()))


## Where a new map's upper picture stands: before the camera, `drawn` px large, and the player's place in it at the player's place.
func stand(drawn: Vector2, big: float) -> void:
	letter = big
	paper = Rect2(Vector2.ZERO, drawn)
	paper.position = _whole(hero_at - _drawn(ground.at(hero_at) * Vector3(1, 0, 1) + Vector3(0, floor_at, 0)) / big)


## Where on the drawn picture (px) the camera sees `w`.
func _drawn(w: Vector3) -> Vector2:
	return _drawn_on(w, paper.size)


## The same on a picture of it `size` px large.
func _drawn_on(w: Vector3, size: Vector2) -> Vector2:
	var to: Vector3 = w - eye
	var up: Vector3 = MapCam.now.turned(Vector3(0, cos(MapCam.now.angle), -sin(MapCam.now.angle)))
	return size / 2.0 + Vector2(to.dot(MapCam.now.turned(Vector3.RIGHT)), -to.dot(up)) * _lens(size.y) / _deep(w)


## How far before the camera `w` is.
func _deep(w: Vector3) -> float:
	return maxf((w - eye).dot(MapCam.now.turned(Vector3(0, -sin(MapCam.now.angle), -cos(MapCam.now.angle)))), 0.1)


## How many px a unit takes one unit before the camera, on a picture `high` of them high.
func _lens(high: float = paper.size.y) -> float:
	return high / 2.0 / tan(deg_to_rad(MapCam.now.fov / 2.0))


## How many px of the upper picture a px of the ground at `at` is wide.
func as_there(at: Vector2) -> float:
	return _lens() * Ground3D.PX / _deep(ground.at(at)) / letter if letter > 0.0 else 1.0


## The transform on the upper picture of what hangs over all, `n`'s (OVERLAYS: `high`), a blade leant back to be met at `seen` degrees.
func over(n: Node2D, high: float, seen: float) -> Transform2D:
	if letter > 0.0 and seen < 90.0 and n.get_meta(CombatView.BLADE, false):
		return laid(n.position, seen)
	var big: float = as_there(n.position) if high == 0.0 else 1.0  # a burst and a splash cover ground, a bar does not
	return Transform2D(Vector2(big, 0.0), Vector2(0.0, big), n.position * (1.0 - big) - up_of(n.position, high))


## What is drawn round the feet at `at`, on a board through his waist that leans up from level till the middle of the picture's look meets it at `seen` degrees
## (SkillVfx.BLADES): the canvas item's transform. As high as the board is seen there: he stands below the middle, and is looked at more steeply.
func laid(at: Vector2, seen: float) -> Transform2D:
	var waist: Vector3 = ground.at(at, SkillVfx.WAIST_PX / MapCam.now.rise)
	var lean: float = maxf(deg_to_rad(seen) - MapCam.now.angle, 0.0)
	var half: float = 16.0  # px of the board, to its near and its far side
	var down: Vector3 = Vector3(0.0, -sin(lean), cos(lean) / Ground3D.A) * half * Ground3D.PX
	var high: float = (written(waist + down) - written(waist - down)).y / (half * 2.0)
	var wide: float = as_there(at)
	return Transform2D(Vector2(wide, 0.0), Vector2(0.0, high), _whole(written(waist)) - at * Vector2(wide, high))


## `p` of the upper picture where a drawn px begins.
func _whole(p: Vector2) -> Vector2:
	return (p * letter).round() / letter if letter > 0.0 else p


## Whether what is over `n` is its name alone, and that stands under its feet.
static func _named_low(n: Node2D) -> bool:
	return n is VillagerView and (n as VillagerView).named_low()


## Where px `p` of the upper picture is in the 3D view.
func lies(p: Vector2) -> Vector3:
	if letter == 0.0:
		return Vector3(p.x * Ground3D.PX, floor_at, written_z(p.y))
	var look: MapCam = MapCam.now
	var far: float = look.away(look.view_of(Vector2.ONE).y)
	var off: Vector2 = ((p - paper.position) * letter - paper.size / 2.0) * far / _lens()
	return eye + look.turned(Vector3(off.x, 0, 0) - Vector3(0, cos(look.angle), -sin(look.angle)) * off.y) - look.back() * far


## Where row `y` (px) of the upper picture lies in the 3D view (z, units), on an old map.
func written_z(y: float) -> float:
	return (y - row * (1.0 - 1.0 / MapCam.now.per_letter())) / MapCam.now.page * Ground3D.PX


## The world px a look from the eye (`from`, `dir`) means where it meets someone standing there before the ground at `at` (INF: none): so far up from
## his feet as it meets him, as in the flat game, whose rules take a mouse on a figure's head for the figure (Combat.points_at). The old maps' camera
## gives that by itself. The nearest to the eye is taken; not `hero`, who aims.
func pointed_at(from: Vector3, dir: Vector3, at: Vector2) -> Vector2:
	var out: Vector2 = Vector2.INF
	var over: Vector2 = Combat.lifted(1.0)
	var nearest: float = -at.dot(over)  # whose feet are farther up the picture than that stands behind what is met there
	var side: Vector3 = MapCam.now.turned(Vector3.RIGHT)
	var face: Vector3 = MapCam.now.turned(Vector3.BACK)  # a card stands upright, across the camera's look
	for c: Card in _alive:
		var box: Vector2 = figure(c.node)
		if box == Vector2.ZERO or c.node == hero or not c.mesh.visible or c.gone > 0.0 or c.at == Vector2.INF:
			continue
		var feet: Vector3 = ground.at(c.at)
		var on: Vector3 = from + dir * ((feet - from).dot(face) / dir.dot(face)) - feet
		var up: float = on.y / Ground3D.PX * MapCam.now.rise
		var aside: float = on.dot(side) / Ground3D.PX
		if absf(aside) <= box.x and up >= 0.0 and up <= box.y and -c.at.dot(over) >= nearest:
			nearest = -c.at.dot(over)
			out = c.at + Vector2(-over.y, over.x) * aside + over * up
	return out


## Half the width and the height (px) of the box the rules give the figure `n` (ZERO: it is none).
static func figure(n: Node2D) -> Vector2:
	var row: Dictionary = {}
	if n is BossView:
		row = BossSim.table_of((n as BossView).who())
	elif n is CreatureView:
		row = Config.CREATURES.get((n as CreatureView).kind, {})
	if not row.is_empty():
		return Vector2(Village.real(row["hit_radius_px"]), Village.real(row["hit_height_px"]))
	return Vector2(Config.BODY_HIT_RADIUS_PX, Config.BODY_HIT_HEIGHT_PX) if n is Player or n is Heretic or n is VillagerView else Vector2.ZERO


## How far in the upper picture (which is flat, at the player's height) what stands `high` px over the feet at `at` is moved back, to lie before
## its place on the upright card as the camera sees it: up for a bank, and away from the middle, where the card's head leans and the flat
## picture does not (100 px aside a bar hung wholly beside the head).
func up_of(at: Vector2, high: float = 0.0) -> Vector2:
	var there: Vector3 = ground.at(at, high / MapCam.now.rise)
	if letter > 0.0:
		return _whole(at - Vector2(0.0, high) - written(there))
	if eye.y <= there.y:
		return Vector2(0.0, roundf((at.y - row) * (1.0 - 1.0 / MapCam.now.per_letter()) + (ground.height(at) - floor_at) / Ground3D.PX * cos(MapCam.now.angle)))
	var seen: Vector2 = written(eye + (there - eye) * (eye.y - floor_at) / (eye.y - there.y))
	return (at - Vector2(0.0, high) - seen).round()


## Where what is `high` px over the feet at `at` is seen, in the px of what is said (`speech`); the camera's shake does not move it, as it does not the HUD.
func shown(at: Vector2, high: float) -> Vector2:
	return _drawn_on(ground.at(at, high / MapCam.now.rise), window) / said


func _corner(c: Card) -> Vector2i:
	if c.tall and c.middle:
		return Vector2i(c.cell % MIDDLE_COLS * MIDDLE.x, _middle_at[c.cell / MIDDLE_COLS])
	if c.tall:
		return Vector2i(0, _tall_at) + Vector2i(c.cell % TALL_COLS, c.cell / TALL_COLS) * TALL
	if c.big:
		return Vector2i(SMALL.x * SMALL_COLS + (c.cell % BIG_COLS) * BIG.x, c.cell / BIG_COLS * BIG.y)
	return Vector2i(c.cell % SMALL_COLS, c.cell / SMALL_COLS) * SMALL


## A cell of the full sheet for whoever has no solid to be seen by: the one of the farthest flame, whose torch still stands there and gives light
## (a dungeon's shrine, which has its light itself, keeps its own)
## (a base of 140 torches left no cell for a heretic, or for the player come back to it).
## For another flame only if that one is farther from the player by more than a tile (what was put down beside him burnt without a flame).
func _make_room(c: Card) -> void:
	var flame: bool = c.body != null and c.lights.is_empty()
	var last: Card = _last_flame(c.big)
	if last == null or flame and last.at.distance_to(hero_at) < c.node.position.distance_to(hero_at) + Config.TILE:
		return
	last.mesh.visible = false
	_far(last, true)
	_last.erase(c.big)


## The flame on the sheet that is farthest from the player; looked for once a frame, and again when it has gone.
func _last_flame(big: bool) -> Card:
	if _last_on != Engine.get_process_frames():
		_last_on = Engine.get_process_frames()
		_last.clear()
	if not _last.has(big):
		var last: Card = null
		for c: Card in _alive:
			if c.cell >= 0 and c.big == big and c.body != null and c.lights.is_empty() \
					and (last == null or c.at.distance_squared_to(hero_at) > last.at.distance_squared_to(hero_at)):
				last = c
		_last[big] = last
	return _last[big] if _last[big] == null or _last[big].cell >= 0 else null


func _free_of(c: Card) -> Array[int]:
	return (_free_middle if c.middle else _free_tall) if c.tall else _free_big if c.big else _free_small


## Onto the sheet; false: it is full.
func _near(c: Card) -> bool:
	var from: Array[int] = _free_of(c)
	if from.is_empty() and not c.tall:
		_make_room(c)
	if from.is_empty():
		c.mesh.visible = false
		return false
	c.cell = from.pop_back()
	c.frame = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(c.frame, sheet.world_2d.canvas)
	var size: Vector2i = (MIDDLE if c.middle else TALL) / FINE if c.tall else BIG if c.big else SMALL
	c.fine = FINE if c.tall else 1
	if c.coarse != (MapCam.now.dotted and not c.tall):
		c.coarse = not c.coarse
		c.mesh.set_instance_shader_parameter(&"coarse", float(c.coarse))
	c.box = Rect2(-(MIDDLE_FOOT if c.tall and c.middle else BIG_FOOT if c.big else SMALL_FOOT), size)
	c.on_sheet = Rect2(_corner(c), size * c.fine)
	RenderingServer.canvas_item_set_transform(c.frame, Transform2D(0.0, c.on_sheet.position))
	RenderingServer.canvas_item_set_custom_rect(c.frame, true, Rect2(Vector2.ZERO, c.on_sheet.size))
	RenderingServer.canvas_item_set_clip(c.frame, true)
	c.item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(c.item, c.frame)
	RenderingServer.canvas_item_set_default_texture_filter(c.item, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	RenderingServer.canvas_item_set_parent(c.node.get_canvas_item(), c.item)
	for n: Node in c.node.find_children("*", "Node2D", true, false):
		_glow(n, c)
	for m: Node in c.node.get_children():
		if m is EffectMarks and not m.child_entered_tree.is_connected(_on_mark):  # its icons are new ones whenever they change
			m.child_entered_tree.connect(_on_mark.bind(c.node))
	return true


## Pictures, and an animal's ring and rope (drawn; the mark leaves nothing half clear, so not the saint's ward).
func _glow(n: Node, c: Card) -> void:
	var g: Node2D = n as Node2D
	if _is_sign(n) or n.get_parent() is EffectMarks and _is_sign(n.get_parent()):  # written, not on his card
		return
	if g != null and (g is Sprite2D or g.name == &"Halo") and g.material == FixtureView.unshaded_material() and not c.glows.has(g):
		RenderingServer.canvas_item_set_material(g.get_canvas_item(), glow_mark().get_rid())
		c.glows.append(g)


func _on_mark(n: Node, holder: Node2D) -> void:
	var c: Card = _of.get(holder)
	if c != null and c.cell >= 0:
		c.glows = c.glows.filter(func(v: Variant) -> bool: return is_instance_valid(v))
		_glow(n, c)


static func glow_mark() -> ShaderMaterial:
	if _mark == null:
		_mark = ShaderMaterial.new()
		_mark.shader = View3D.shader("res://view3d/glow_mark.gdshader")
	return _mark


## The lights that things standing here carry, with how high they are.
func lights() -> Dictionary[PointLight2D, Card]:
	var out: Dictionary[PointLight2D, Card] = {}
	for c: Card in _loose:
		out[c.node as PointLight2D] = c
	for c: Card in _alive:
		if c.cell >= 0:
			for l: Variant in c.lights:
				if is_instance_valid(l):
					var light: PointLight2D = l
					out[light] = c
	return out


func count() -> Vector3i:
	var tall: int = 0
	for c: Card in _alive:
		tall += int(c.tall and c.cell >= 0)
	return Vector3i(_plain.size(), _alive.size(), SMALL_COLS * SMALL_ROWS + BIG_COLS * BIG_ROWS - _free_small.size() - _free_big.size() + tall)
