class_name Sfx
extends Node2D
## 2-1a (game-concept §14, ● §13 R59 audio: CC0 packs for now): sound effects. Kenney's RPG Audio, Impact Sounds and Interface
## Sounds (CC0, art/sfx/LICENSE.txt). Main adds one; views and the HUD call the static play() / ui(), which do nothing when none is
## in the tree (tests, tools). View only: the sounds key off what the views already show (HP going down, an action's frame, a
## step), so the simulation, the wire and the host never see them. A sound in the world plays where it happens (2D: quieter
## away from the camera); a UI sound plays flat. Each play takes one of the event's files at random and a small pitch wobble.
## Which file goes with which event and the volumes are PROVISIONAL (the person changes any after playing).

const DIR: String = "res://art/sfx/"
## event -> volume (dB)
const VOLUME: Dictionary[StringName, float] = {
	&"step_grass": -17.0, &"step_stone": -17.0, &"dash": -9.0, &"sword": -8.0, &"bow": -6.0, &"magic": -9.0,
	&"throw": -9.0, &"pickaxe": -6.0, &"axe": -6.0, &"hoe": -9.0, &"sickle": -8.0, &"hit": -5.0,
	&"hurt": -4.0, &"death": -4.0, &"boss_hit": -5.0, &"pickup": -8.0, &"coins": -7.0, &"select": -14.0,
	&"open": -9.0, &"close": -9.0, &"note": -10.0,
}
## event -> its files, comma-separated (one at random)
const FILES: Dictionary[StringName, String] = {
	&"step_grass": "footstep_grass_000,footstep_grass_001,footstep_grass_002,footstep_grass_003,footstep_grass_004",
	&"step_stone": "footstep_concrete_000,footstep_concrete_001,footstep_concrete_002,footstep_concrete_003,footstep_concrete_004",
	&"dash": "cloth1,cloth2,cloth3,cloth4",
	&"sword": "drawKnife1,drawKnife2,drawKnife3",
	&"bow": "pluck_001,pluck_002",
	&"magic": "glass_001,glass_002,glass_003",
	&"throw": "cloth1,cloth3",
	&"pickaxe": "impactMining_000,impactMining_001,impactMining_002,impactMining_003,impactMining_004",
	&"axe": "chop,impactWood_medium_000,impactWood_medium_001,impactWood_medium_002",
	&"hoe": "impactSoft_medium_000,impactSoft_medium_001,impactSoft_medium_002",
	&"sickle": "knifeSlice,knifeSlice2",
	&"hit": "impactPunch_medium_000,impactPunch_medium_001,impactPunch_medium_002,impactPunch_medium_003,impactPunch_medium_004",
	&"hurt": "impactPunch_heavy_000,impactPunch_heavy_001,impactPunch_heavy_002,impactPunch_heavy_003,impactPunch_heavy_004",
	&"death": "impactSoft_heavy_000,impactSoft_heavy_001,impactSoft_heavy_002,impactSoft_heavy_003",
	&"boss_hit": "impactPlate_heavy_000,impactPlate_heavy_001,impactPlate_heavy_002,impactPlate_heavy_003,impactPlate_heavy_004",
	&"pickup": "handleSmallLeather,handleSmallLeather2",
	&"coins": "handleCoins,handleCoins2",
	&"select": "switch_001,switch_002,switch_003",
	&"open": "bookOpen",
	&"close": "bookClose",
	&"note": "confirmation_001",
}
## Body actions (RigData.Anim) -> the event of their landing frame.
const ACTION_EVENTS: Dictionary[int, StringName] = {
	RigData.Anim.PICKAXE: &"pickaxe", RigData.Anim.HOE: &"hoe", RigData.Anim.SICKLE: &"sickle", RigData.Anim.SWORD: &"sword",
	RigData.Anim.BOW: &"bow", RigData.Anim.MAGIC: &"magic", RigData.Anim.THROW: &"throw", RigData.Anim.AXE: &"axe",
}
## PROVISIONAL: players in the world, how many sounds at once (the oldest is cut), the pitch wobble, how far a sound carries (px;
## the view is 480 x 270, ● R31).
const VOICES: int = 16
const UI_VOICES: int = 4
const PITCH_WOBBLE: float = 0.06
const REACH_PX: float = 360.0

static var _live: Sfx = null

var _streams: Array[AudioStream] = []
var _span: Dictionary[StringName, Vector2i] = {}  # event -> (first index in _streams, count)
var _voices: Array[AudioStreamPlayer2D] = []
var _ui: Array[AudioStreamPlayer] = []
var _next: int = 0
var _next_ui: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## How many times each event played (one EVENSONG_SFX line when the node leaves: the record that sounds happened).
var played: Dictionary[StringName, int] = {}


func _init() -> void:
	name = &"Sfx"
	_rng.randomize()
	GameSettings.ensure_buses()  # 2-2: the 효과음 volume (settings)
	for ev: StringName in FILES:
		var names: PackedStringArray = FILES[ev].split(",")
		_span[ev] = Vector2i(_streams.size(), names.size())
		for f: String in names:
			_streams.append(load(DIR + f + ".ogg") as AudioStream)
	for i: int in VOICES:
		var p: AudioStreamPlayer2D = AudioStreamPlayer2D.new()
		p.max_distance = REACH_PX
		p.attenuation = 1.5
		p.bus = GameSettings.SFX_BUS
		add_child(p)
		_voices.append(p)
	for i: int in UI_VOICES:
		var u: AudioStreamPlayer = AudioStreamPlayer.new()
		u.bus = GameSettings.SFX_BUS
		add_child(u)
		_ui.append(u)


func _enter_tree() -> void:
	_live = self


func _exit_tree() -> void:
	if _live == self:
		_live = null
	if not played.is_empty():
		var parts: PackedStringArray = []
		for ev: StringName in played:
			parts.append("%s=%d" % [ev, played[ev]])
		print("EVENSONG_SFX played " + " ".join(parts))


## Plays event `ev` at world point `at`.
static func play(ev: StringName, at: Vector2) -> void:
	if _live != null and is_instance_valid(_live):
		_live._play(ev, at, false)


## Plays event `ev` flat (the HUD, the panels).
static func ui(ev: StringName) -> void:
	if _live != null and is_instance_valid(_live):
		_live._play(ev, Vector2.ZERO, true)


## The event of body action `anim` ("" = none: walking, hurt, the watering can).
static func action_event(anim: int) -> StringName:
	return ACTION_EVENTS.get(anim, &"")


func _play(ev: StringName, at: Vector2, flat: bool) -> void:
	if not _span.has(ev):
		return
	played[ev] = played.get(ev, 0) + 1
	var span: Vector2i = _span[ev]
	var stream: AudioStream = _streams[span.x + _rng.randi() % span.y]
	var db: float = VOLUME[ev]
	var pitch: float = 1.0 + _rng.randf_range(-PITCH_WOBBLE, PITCH_WOBBLE)
	if flat:
		var u: AudioStreamPlayer = _ui[_next_ui]
		_next_ui = (_next_ui + 1) % _ui.size()
		u.stream = stream
		u.volume_db = db
		u.pitch_scale = pitch
		u.play()
		return
	var p: AudioStreamPlayer2D = _voices[_next]
	_next = (_next + 1) % _voices.size()
	p.global_position = at
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()
