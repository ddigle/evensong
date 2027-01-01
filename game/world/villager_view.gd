class_name VillagerView
extends Node2D
## R92: how one villager of the oak village looks: its own sheets (art/fable/folk/<id>_f01_idle.png, _walk.png: assets/concept/03-pixel/oak-folk
## src/build.py --copy, drawn on the fable body's puppet), 32 px cells, rows south / east / north, west = the east row mirrored (● R19). The
## node stands at the feet, so the y-sort sorts it like a character; the actors' light layer, like the players. Over it its name while this
## machine's player is near (HeadName, as the other players') and a speech bubble (say; world/speech_bubble.gd). Only a picture: where it is,
## which way it looks and whether it walks come from Villagers (show_spot), and nothing in the world knows it.

const DIR: String = "res://art/fable/folk/%s_f01_%s.png"
const IDLE_FRAMES: int = 4
const WALK_FRAMES: int = 6
## IMPL: the row over the tallest head (the farmer's hat, a step up), from the feet: the bubble's point stands there, the name ends there.
const TOP_Y: int = -27
## IMPL: the name's top row under the feet, where it goes while the player stands where it would be over the head; and the px more it takes to
## go back up, so that it does not jump about at the edge.
const UNDER_Y: int = 3
const UNDER_KEEP: float = 4.0

var id: StringName = &""
## Runs the pictures in _process (tests set it off and set `frame`).
var animate: bool = true
var walking: bool = false
var facing: int = RigData.Dir.SOUTH  # as drawn: with the ground turned, by WayShown
var _looks: WayShown = WayShown.new()
var frame: int = 0
var rig: Node2D
var body: Sprite2D
## His figure for the turned look, in the small body's place (be_tall); null: he has none.
var tall: TallFolk = null
## Which of the two figures of his that is (Villagers.face_of).
var face: StringName = &""
## What that one shows him do where he stands, while he says nothing (TallFolk.WORK, PRAY; Villagers.Spot.does); &"": he stands.
var does: StringName = &""
var stands: Vector2 = Vector2.ZERO  # where he is, not on whole px
var tag: HeadName
var bubble: SpeechBubble
var _time: float = 0.0
var pace: float = 1.0  # Villagers.Spot.pace: who runs moves its legs as much faster
var _idle: Texture2D
var _walk: Texture2D


func _init(p_id: StringName = &"farmer") -> void:
	id = p_id
	name = StringName("Villager_%s" % id)
	light_mask = Config.LIGHT_LAYER_ACTORS
	_idle = load(DIR % [id, "idle"])
	_walk = load(DIR % [id, "walk"])
	rig = Node2D.new()
	rig.name = &"Rig"
	add_child(rig)
	body = Sprite2D.new()
	body.name = &"Body"
	body.centered = false
	body.vframes = RigData.ROWS
	body.position = Vector2(-RigData.FRAME_ORIGIN)
	body.light_mask = Config.LIGHT_LAYER_ACTORS
	rig.add_child(body)
	tag = HeadName.new()
	tag.position.y = _name_y(false)
	add_child(tag)
	bubble = SpeechBubble.new()
	bubble.position.y = TOP_Y
	add_child(bubble)
	visible = false
	_draw_frame()


func _process(delta: float) -> void:
	if not animate or not visible:
		return
	_time += delta
	var each: float = Config.VILLAGER_WALK_FRAME_TIME / pace if walking else Config.IDLE_FRAME_TIME
	while _time >= each:
		_time -= each
		frame += 1
	_draw_frame()
	_show_tall(delta)


## Shows his own figure (`on`: there is one, TallView.sheet_of), or the small body again.
func be_tall(on: bool) -> void:
	if on == (tall != null):
		return
	if on:
		tall = TallFolk.new(TallView.sheet_of(self))
		add_child(tall)
		_show_tall(0.0)
	else:
		remove_child(tall)
		tall.queue_free()
		tall = null
	rig.visible = not on


func _show_tall(sec: float) -> void:
	if tall != null:
		tall.show_him(stands, sec, MapCam.now.side(_looks.sector), -rig.position.y, TallFolk.TALK if bubble.talking() else does)


## Shows `s` with the village's cell (0, 0) at `origin` (world px).
func show_spot(s: Villagers.Spot, origin: Vector2) -> void:
	visible = s.outdoors and s.shown > 0.0
	modulate.a = s.shown
	stands = origin + s.pos
	position = stands.round()
	if s.walking != walking:
		walking = s.walking
		frame = 0
		_time = 0.0
	pace = s.pace
	does = s.does
	if does == TallFolk.WORK:
		_looks.told(s.facing, 0)  # its picture is of that way, not of the one he came by
	facing = _looks.of(s.pos, s.facing, Vector2.ZERO, not s.walking)
	rig.position.y = -roundf(s.hop)
	if not visible:
		bubble.hush()
	_draw_frame()


## Its name, while it says nothing: over its head, or under its feet while the player (its feet at `player_feet`, world px) would be behind it.
func show_name(on: bool, player_feet: Vector2 = Vector2.INF) -> void:
	tag.show_name(NamesKo.villager(id), on and visible and not bubble.talking())
	if not tag.visible:
		return
	var more: float = UNDER_KEEP if tag.position.y == _name_y(true) else 0.0
	var body_px: Rect2 = Rect2(player_feet - position + Vector2(-7.0, float(TOP_Y)), Vector2(14.0, float(-TOP_Y))).grow(more)
	var w: float = UiText.width(tag.text)
	tag.position.y = _name_y(player_feet.is_finite() and body_px.intersects(Rect2(-w / 2.0, TOP_Y - UiText.LINE, w, UiText.LINE)))


## Whether its name shows, under its feet.
func named_low() -> bool:
	return tag.visible and tag.position.y == _name_y(true)


static func _name_y(under: bool) -> float:
	return float((UNDER_Y if under else TOP_Y - UiText.LINE) - HeadName.TOP_Y)


## It says `text` over its head (another line replaces the one still up).
func say(text: String) -> void:
	bubble.say(text)
	tag.visible = false


func _draw_frame() -> void:
	var n: int = WALK_FRAMES if walking else IDLE_FRAMES
	body.texture = _walk if walking else _idle
	if body.hframes != n:
		body.frame = 0
		body.hframes = n
	frame = posmod(frame, n)
	body.frame = RigData.sheet_row(facing) * n + frame
	rig.scale.x = -1.0 if RigData.is_mirrored(facing) else 1.0
