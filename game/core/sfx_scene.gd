class_name SfxScene
extends Node
## 2-3 sound round 2 (● game-concept §13 R59): what is heard of the whole scene, not of one map's fight (SfxEars) or one figure (its view):
## the prayer at the altar, the altar lifted, set down and raised (and the far seal breaking with it), nightfall and dawn, going to another
## map. Main adds one; every tick it looks at what Main shows and compares with the last look (the first one plays nothing). A refused key is
## the HUD's (Hud.refuse: the words and one soft knock). Screen side only: alone, for a host and for a client it reads what that machine draws.

## IMPL: the nine lamps of a prayer ring up a pentatonic scale (semitones from the bell's own note), one step for each lamp lit so far.
const LAMP_STEPS: PackedInt32Array = [-9, -7, -5, -2, 0, 3, 5, 7, 10]
## PROVISIONAL (nobody has listened): the blows in time at an open anvil one after another (CraftingPanel.in_time) ring up these (semitones), and stay on the
## last. The anvil's own note is 4.0 kHz as it is played there, so the last is 5.9: another step up would be a squeak.
const HAMMER_STEPS: PackedInt32Array = [0, 2, 4, 7]
## PROVISIONAL (the same): a stir in time (Brew), by how many potions count towards the next herb with it: the last one is the herb's.
const STIR_STEPS: PackedInt32Array = [0, 4, 7]
## IMPL: the far seal breaks this long after the altar rose (sec), so the two are heard apart.
const SEAL_AFTER: float = 1.4

## The loops of the surface: the weather's as strong as it is (Weather; tools/sfx/weather.py), the dance's tune, and the river village's water the
## nearer the louder (VillageLand; tools/sfx/water.py). PROVISIONAL, by the files' measure: how loud at most (dB), and how fast one comes up or goes
## (of its whole a second: down in a dungeon it is soon still). In rain at the foot of the fall all of them together stay under the softest warning.
const LOOPS: Dictionary[StringName, String] = {&"rain": "res://art/ambience/rain.ogg", &"wind": "res://art/ambience/wind.ogg",
	&"feast": "res://art/ambience/feast.ogg", &"stream": "res://art/ambience/stream.ogg", &"fall": "res://art/ambience/fall.ogg"}
const LOOP_DB: Dictionary[StringName, float] = {&"rain": -13.0, &"wind": -12.0, &"feast": -11.0, &"stream": -16.5, &"fall": -11.0}
## The tune of the dance (Feast) is whole this near the altar and gone that far from it (px).
const TUNE_PX: Vector2 = Vector2(90.0, 420.0)
## The stream is whole this near its water and gone that far from it, and the fall from where it falls (tiles). PROVISIONAL: both are gone at the altar,
## where one prays, crafts and comes back to.
const STREAM_TILES: Vector2 = Vector2(0.5, 5.5)
const FALL_TILES: Vector2 = Vector2(2.0, 8.5)
## It may be this far off the clock (sec).
const TUNE_SLACK: float = 0.12
const LOOP_SPEED: float = 0.8

var main: Main
## The loops that sound, and how strong each is now (0..1).
var loops: Dictionary[StringName, AudioStreamPlayer] = {}
var loud: Dictionary[StringName, float] = {&"rain": 0.0, &"wind": 0.0, &"feast": 0.0, &"stream": 0.0, &"fall": 0.0}
var _tune_off: int = 0  # ticks it has been so
var _player: Player = null
## The surface at the last look (a world just loaded or just joined is told where its altar is, nobody moved it).
var _data: WorldData = null
## The tier the altar was just raised to, not heard yet (0: none).
var _raised: int = 0
var _map: int = -1
var _alive: bool = false
var _day_phase: int = -1
var _prayer: Prayer = null
var _prayer_phase: int = 0
var _lamps: PackedInt32Array = PackedInt32Array()
var _prompted: bool = false
var _meditating: bool = false
var _zealous: bool = false


func _init(p_main: Main = null) -> void:
	name = &"SfxScene"
	main = p_main


func _ready() -> void:
	if main == null or main.world == null:
		return
	main.world.altar_moved.connect(_on_altar_moved)
	main.world.altar_raised.connect(_on_altar_raised)


func _physics_process(delta: float) -> void:
	if main == null or main.player == null or not is_instance_valid(main.player):
		_data = null
		return
	if _player != main.player:
		_listen_to(main.player)
	_hear_travel()
	_hear_day()
	_hear_loops(delta)
	_hear_prayer()
	_hear_raise()
	_data = main.world.data


func _listen_to(p: Player) -> void:
	_player = p
	_map = -1
	_zealous = p.skills.zealous()


func _hear_travel() -> void:
	var alive: bool = _player.vitals.alive()
	if _map >= 0 and main.current_map != _map and alive and _alive:
		Sfx.ui(&"stairs")
	elif _map >= 0 and alive and not _alive:
		Sfx.ui(&"revive")  # awake at the altar, far from where the view still is (near by, Player's own is the same moment)
	_map = main.current_map
	_alive = alive


## The surface's clock, this machine's (2-4a: a session has one too). A guest that has not heard the host's hour yet knows none, and the first
## one it hears is only noted (R84: a late joiner is told no past sounds).
func _hear_day() -> void:
	var net: NetSession = main.net
	if net.role == NetSession.Role.CLIENT and (net.client == null or net.client.hour == null):
		_day_phase = -1
		return
	var now: int = main.day_clock.phase()
	if _day_phase >= 0 and now != _day_phase and not main.day_clock.pinned:
		if now == DayClock.Phase.NIGHT:
			Sfx.ui(&"nightfall")
		elif now == DayClock.Phase.DAWN:
			Sfx.ui(&"dawn")
	_day_phase = now


func _hear_loops(delta: float) -> void:
	var w: Weather = main.weather() if main.current_map == Config.MAP_SURFACE else Weather.new()
	var water: Vector2 = water_at(main.world.data, _player.position) if main.current_map == Config.MAP_SURFACE else Vector2.ZERO
	var wants: Dictionary[StringName, float] = {&"rain": w.rain, &"wind": w.wind, &"feast": _tune(), &"stream": water.x, &"fall": water.y}
	for id: StringName in LOOPS:
		var want: float = wants[id]
		loud[id] = move_toward(loud[id], want, delta * LOOP_SPEED)
		if loud[id] <= 0.0:
			if loops.has(id):
				loops[id].queue_free()
				loops.erase(id)
			continue
		if not loops.has(id):
			var p: AudioStreamPlayer = AudioStreamPlayer.new()
			var s: AudioStreamOggVorbis = load(LOOPS[id]) as AudioStreamOggVorbis
			s.loop = true
			p.stream = s
			p.bus = GameSettings.SFX_BUS
			add_child(p)
			loops[id] = p
			if DisplayServer.get_name() != "headless":
				p.play(tune_at(main.day_clock.ticks, s.get_length()) if id == &"feast" else 0.0)
		loops[id].volume_db = LOOP_DB[id] + linear_to_db(loud[id])
	if loops.has(&"feast") and loops[&"feast"].playing:
		_keep_time(loops[&"feast"])


## The tune's bars go by the surface's clock, so that the claps fall where the ring stands: set right when it is off (at its start, and after a long
## frame, whose ticks the game drops while the sound goes on).
func _keep_time(p: AudioStreamPlayer) -> void:
	var long: float = p.stream.get_length()
	var due: float = tune_at(main.day_clock.ticks, long)
	var off: float = wrapf(p.get_playback_position() - due, -long / 2.0, long / 2.0)
	_tune_off = _tune_off + 1 if absf(off) > TUNE_SLACK else 0
	if _tune_off > 20:
		_tune_off = 0
		p.seek(due)


static func tune_at(ticks: int, long: float) -> float:
	return fposmod((ticks - Feast.TURNS_FROM) / float(Config.NET_TICK_RATE), long)


func _tune() -> float:
	if not main.feast or main.current_map != Config.MAP_SURFACE or main.world.data == null:
		return 0.0
	return Feast.much(main.day_clock.ticks) * (1.0 - smoothstep(TUNE_PX.x, TUNE_PX.y, _player.position.distance_to(main.world.data.altar_center_px())))


## How much (0 .. 1) of the stream and of the fall is heard at world px `at` of `data`: nothing but in the river village, the one with a land.
static func water_at(data: WorldData, at: Vector2) -> Vector2:
	var land: VillageLand = Village.layout_of(data).land
	if land == null:
		return Vector2.ZERO
	var px: Vector2 = at - Vector2(Village.origin_of(data) * Config.TILE)
	return Vector2(1.0 - smoothstep(STREAM_TILES.x, STREAM_TILES.y, land.to_stream(px)), 1.0 - smoothstep(FALL_TILES.x, FALL_TILES.y, land.to_fall(px)))


func _hear_prayer() -> void:
	var pr: Prayer = main.shown_prayer()
	var d: WorldData = main.world.data
	if pr == null or d == null or pr.data != d:
		_prayer = null
		return
	var play: bool = _prayer == pr and main.world.visible and d.altar_rect.has_area()
	var at: Vector2 = d.altar_center_px()
	var me: int = _player.get_instance_id()
	var prompted: bool = pr.prompt_for(me) >= 0
	var meditating: bool = pr.is_meditating(me)
	var zealous: bool = _player.skills.zealous()
	if play:
		if pr.running() and _prayer_phase == Prayer.Phase.IDLE:
			Sfx.play(&"prayer_start", at)
		var lit: int = 0
		for i: int in pr.lamps.size():
			lit += 1 if pr.lamps[i] == Prayer.Lamp.LIT else 0
			if i >= _lamps.size() or pr.lamps[i] == _lamps[i]:
				continue
			if pr.lamps[i] == Prayer.Lamp.LIT:
				Sfx.play(&"lamp_lit", at, LAMP_STEPS[clampi(lit - 1, 0, LAMP_STEPS.size() - 1)])
			elif pr.lamps[i] == Prayer.Lamp.OUT:
				Sfx.play(&"lamp_out", at)
		if not pr.running() and _prayer_phase == Prayer.Phase.TURNS and lit > 0 and not pr.lamps.has(Prayer.Lamp.UNLIT):
			Sfx.play(&"prayer_end", at)  # all nine were answered (one broken off gives nothing and is silent)
		elif zealous and not _zealous and _meditating:
			Sfx.play(&"meditated", at)
		if prompted and not _prompted:
			Sfx.ui(&"prayer_turn")
		if meditating and not _meditating:
			Sfx.play(&"meditate", at)
	_prayer = pr
	_prayer_phase = pr.phase
	_lamps = pr.lamps.duplicate()
	_prompted = prompted
	_meditating = meditating
	_zealous = zealous


func _on_altar_moved() -> void:
	var d: WorldData = main.world.data
	if not main.world.visible or d != _data:
		return
	if d.altar_rect.has_area():
		Sfx.play(&"altar_set", d.altar_center_px())
	else:
		Sfx.play(&"altar_lift", SfxEars.centre(main.world.last_altar_rect.position))


func _on_altar_raised(tier: int, _cleansed: int) -> void:
	_raised = tier


## The altar raised by someone (never a world loaded or joined: GameWorld.altar_raised): heard when its light starts out, which waits for the
## camera to get there (AltarRaise.hold); on another map at once.
func _hear_raise() -> void:
	if _raised == 0 or (main.world.visible and is_instance_valid(main.world.raise_view) and main.world.raise_view.age < 0):
		return
	Sfx.ui(&"altar_raise")
	if not SurfaceGen.opened_by(main.world.data, _raised).is_empty():
		Sfx.later(SEAL_AFTER, &"seal_break")
	_raised = 0
