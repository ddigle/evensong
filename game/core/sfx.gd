class_name Sfx
extends Node2D
## 2-1a (game-concept §14, ● §13 R59 audio: CC0 packs for now): sound effects. Main adds one; views and the HUD call the static play() /
## ui(), which do nothing when none is in the tree (tests, tools). View only: the sounds key off what the views already show (HP going
## down, an action's frame, a step, a telegraph), so the simulation, the wire and the host never see them. A sound in the world plays where
## it happens (2D: quieter away from the camera); a UI sound plays flat. Each play takes one of the event's files at random and a small
## pitch wobble.
## 2-3 (sound round 2): which file goes with which event and how loud: core/sfx_table.gd. The files come from many packs at very different
## loudness, so the table gives the loudness to be heard and each file's own is measured (tools/sfx/measure.py writes core/sfx_levels.gd);
## the gain is the difference. Who listens: SfxEars (a map's fight, the world's edits), SfxScene (the prayer, the altar, nightfall,
## refusals), the figures' own views, the HUD. `--sfx-tour` plays every event by name (core/sfx_tour.gd).

const DIR: String = "res://art/sfx/"
## Body actions (RigData.Anim) -> the event of their landing frame.
const ACTION_EVENTS: Dictionary[int, StringName] = {
	RigData.Anim.PICKAXE: &"pickaxe", RigData.Anim.HOE: &"hoe", RigData.Anim.SICKLE: &"sickle", RigData.Anim.SWORD: &"sword",
	RigData.Anim.BOW: &"bow", RigData.Anim.MAGIC: &"magic", RigData.Anim.THROW: &"throw", RigData.Anim.AXE: &"axe",
	RigData.Anim.WATERING: &"water",
}
## A sword's other blows (Config.WEAPON_STROKES): three of them in turn are heard as three.
const STROKE_EVENTS: Dictionary[StringName, StringName] = {&"side": &"sword_side", &"thrust": &"sword_thrust"}
## The skills whose own effect is heard where it lands (SfxEars): their action's frame is silent.
const HEARD_WHERE_THEY_LAND: Array[StringName] = [
	&"taunt", &"heal", &"ground_slam", &"crushing_blow", &"holy_burst", &"heavy_strike", &"sweep", &"guardian_oath", &"arrow_rain",
	&"blessing", &"rockfall", &"shed_skin",
]
## Where the bag changes (bag_event): at the merchant, at a chest, or a crafting station's kind.
const AT_SHOP: StringName = &"shop"
const AT_CHEST: StringName = &"chest"
const CRAFT_EVENTS: Dictionary[StringName, StringName] = {
	Crafting.ALCHEMY: &"craft_alchemy", Crafting.WORKBENCH: &"craft_wood", Crafting.ANVIL: &"craft_anvil", Crafting.RELIC: &"craft_relic", Crafting.CIRCLE: &"craft_relic",
	Crafting.HAND: &"craft_hand",
}
## PROVISIONAL: players in the world and flat ones, the pitch wobble, how far a sound carries (px; the view is 480 x 270, ● R31).
const VOICES: int = 20
const UI_VOICES: int = 6
const PITCH_WOBBLE: float = 0.06
const REACH_PX: float = 360.0
## IMPL: the same event asked for again within this (msec) is the same moment: one sound, moved to the nearer place.
const SAME_MOMENT_MS: int = 45
## IMPL: the most a file's peak reaches (dBFS) before distance and the settings' volume, and the bus's ceiling when many sound at once.
const PEAK_MAX_DB: float = -1.0
const BUS_CEILING_DB: float = -0.5
## IMPL: a 2D player splits its sound between the ears (measured: 6.0 dB less in the middle of the view than the same sound played flat).
## A place in the world gets that back, so an event is as loud as its table row in the middle and quieter only with distance.
const MIDDLE_DB: float = 6.0
## IMPL (soak-1211): when the game leaves (quit, back to the start menu) with sounds still playing, they are stopped and the audio thread gets
## this long to let their playbacks go; without it the engine prints "N resources still in use at exit" and leaks them on the console (after
## it closed --log-file, so no test log sees it; tests/fixtures/sfx_exit.gd: about one quit in two, test_sfx reads the child's console).
## Measured: 30 ms was enough in every try on this desktop; twice that for a slower machine.
const EXIT_SETTLE_MS: int = 60

## One player and what it plays.
class Voice:
	extends RefCounted
	var world: AudioStreamPlayer2D = null
	var flat: AudioStreamPlayer = null
	var ev: StringName = &""
	var weight: int = 0
	var from_ms: int = 0
	var until_ms: int = -1
	var distance: float = 0.0

	func busy(now: int) -> bool:
		return now < until_ms


static var _live: Sfx = null

var _streams: Dictionary[String, AudioStream] = {}
var _voices: Array[Voice] = []
var _ui: Array[Voice] = []
var _last: Dictionary[StringName, int] = {}  # event -> msec of its last sound
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Off until the first drawn frame: the world being set up is silent.
var open: bool = false
## The time now where it is not the real one (msec; -1 = it is): a test, a movie being recorded.
var clock_ms: int = -1
## How many times each event sounded (one EVENSONG_SFX line when the node leaves: the record that sounds happened), and how many were
## left out (too far, too many at once).
var played: Dictionary[StringName, int] = {}
var left_out: int = 0


## `all`: every file is read now (the game, so no first sound waits for the disk); else each when it first sounds (the start menu, and a
## process without a window: a session test starts dozens, about 150 ms each).
func _init(all: bool = true) -> void:
	name = &"Sfx"
	process_mode = Node.PROCESS_MODE_ALWAYS  # the pause menu's clicks; a sound under way rings out
	_rng.randomize()
	GameSettings.ensure_buses()  # 2-2: the 효과음 volume (settings)
	_limit_bus()
	if all and DisplayServer.get_name() != "headless":
		for ev: StringName in SfxTable.EVENTS:
			for f: String in SfxTable.files(ev):
				_stream(f)
	for i: int in VOICES:
		var v: Voice = Voice.new()
		v.world = AudioStreamPlayer2D.new()
		v.world.max_distance = REACH_PX
		v.world.attenuation = 1.5
		v.world.bus = GameSettings.SFX_BUS
		add_child(v.world)
		_voices.append(v)
	for i: int in UI_VOICES:
		var u: Voice = Voice.new()
		u.flat = AudioStreamPlayer.new()
		u.flat.bus = GameSettings.SFX_BUS
		add_child(u.flat)
		_ui.append(u)


func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		_streams[file] = load(DIR + file + ".ogg") as AudioStream
	return _streams[file]


## Many sounds at once never clip: one limiter on the effects' bus.
static func _limit_bus() -> void:
	var bus: int = AudioServer.get_bus_index(GameSettings.SFX_BUS)
	if bus < 0 or AudioServer.get_bus_effect_count(bus) > 0:
		return
	var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
	limiter.ceiling_db = BUS_CEILING_DB
	AudioServer.add_bus_effect(bus, limiter)


func _enter_tree() -> void:
	_live = self


func _exit_tree() -> void:
	if _live == self:
		_live = null
	_settle_voices()
	if not played.is_empty():
		var parts: PackedStringArray = []
		for ev: StringName in played:
			parts.append("%s=%d" % [ev, played[ev]])
		print("EVENSONG_SFX played %s (left out %d)" % [" ".join(parts), left_out])


## Stops every voice (not only the ones `playing` says: stopping those alone still left a playback at about one exit in four) and, when one
## was sounding, waits EXIT_SETTLE_MS (the audio thread lets the stopped playbacks go). Whether it waited. A voice is busy by the clock its
## sound was timed with (`clock_ms` when it runs, as `play` times it).
func _settle_voices() -> bool:
	var now: int = clock_ms if clock_ms >= 0 else Time.get_ticks_msec()
	var sounding: bool = false
	for v: Voice in _voices + _ui:
		if v.world != null:
			sounding = sounding or v.world.playing or v.busy(now)
			v.world.stop()
		if v.flat != null:
			sounding = sounding or v.flat.playing or v.busy(now)
			v.flat.stop()
	if sounding:
		OS.delay_msec(EXIT_SETTLE_MS)
	return sounding


func _process(delta: float) -> void:
	open = true
	if OS.has_feature("movie"):
		clock_ms = maxi(clock_ms, 0) + roundi(delta * 1000.0)  # --write-movie: recorded at another speed than it is heard
	else:
		set_process(false)


static func _is_live() -> bool:
	return _live != null and is_instance_valid(_live)


## Plays event `ev` at world point `at` (`semitones` off its own pitch: the prayer's lamps; `db` louder).
static func play(ev: StringName, at: Vector2, semitones: float = 0.0, db: float = 0.0) -> void:
	if _is_live():
		_live._play(ev, at, false, semitones, db)


## The same for what carries: heard as if only `carry` of the way off (0..1), from where it is.
static func carried(ev: StringName, at: Vector2, semitones: float, carry: float) -> void:
	if _is_live():
		var cam: Camera2D = _live.get_viewport().get_camera_2d() if _live.is_inside_tree() else null
		_live._play(ev, cam.get_screen_center_position().lerp(at, carry) if cam != null else at, false, semitones)


## Whether something in the world that must be heard (weight 2: a warning, a blow on a player, a turn of the fight) is sounding now.
static func warning() -> bool:
	if not _is_live():
		return false
	var now: int = _live.clock_ms if _live.clock_ms >= 0 else Time.get_ticks_msec()
	return _live._voices.any(func(v: Voice) -> bool: return v.weight == 2 and v.busy(now))


## Plays event `ev` flat (the HUD, the panels, what is heard everywhere).
static func ui(ev: StringName, semitones: float = 0.0) -> void:
	if _is_live():
		_live._play(ev, Vector2.ZERO, true, semitones)


## Plays event `ev` flat in `sec` seconds.
static func later(sec: float, ev: StringName) -> void:
	if _is_live() and _live.open and _live.is_inside_tree():
		_live.get_tree().create_timer(sec).timeout.connect(Sfx.ui.bind(ev))


## The local player's key or click that did nothing: one soft knock (SfxTable.GAP_MS: never a drumming).
static func refuse() -> void:
	ui(&"refuse")


## The world edit `e` was just applied to the map `w` shows (`was`: what was there before, SfxEars.edit_event).
static func edited(w: GameWorld, e: EditLog.WorldEdit, was: int) -> void:
	if not _is_live() or not _live.open or not w.is_visible_in_tree():
		return
	var ev: StringName = SfxEars.edit_event(w.data, e, was)
	if not ev.is_empty():
		play(ev, Vector2(e.drop.pos) if e.drop != null else SfxEars.centre(e.cell))


## The event of body action `anim` done with `item` (&"" = none: walking, hurt, a skill heard where it lands; of another
## machine's player only what the hand holds is known: a drink, no skill). `bites`: the pickaxe or the axe meets a wall or a tree.
## `stroke`: which of a sword's blows he is seen to make (Strokes), where his pictures have more than the one.
static func action_event(anim: int, item: StringName = &"", bites: bool = true, stroke: StringName = &"") -> StringName:
	if item in HEARD_WHERE_THEY_LAND:
		return &""
	var own: Combat.Attack = Combat.attack_for(item) if anim == RigData.Anim.MAGIC else null
	if own != null and own.kind != Combat.Kind.BOLT:
		return &""  # another machine's paladin: a skill cast, sword in hand
	if anim == RigData.Anim.MAGIC and not item.is_empty():
		if Potions.is_food(item):
			return &"eat"
		if Potions.is_drink(item):
			return &"drink"
		if Purify.is_holy_water(item) or Dust.is_dust(item):
			return &"pour"
	if (anim == RigData.Anim.PICKAXE or anim == RigData.Anim.AXE) and not bites:
		return &"swing" if anim == RigData.Anim.AXE else &"pickaxe_swing"
	if anim == RigData.Anim.SWORD and STROKE_EVENTS.has(stroke):
		return STROKE_EVENTS[stroke]
	return ACTION_EVENTS.get(anim, &"")


## What the bag's change from `before` to `after` (item -> count) sounds like, changed at `place` (AT_SHOP, AT_CHEST, a station's kind, or
## &"": out in the world). Only less of something: at the anvil a repair and at the circle an enchant (their recipes that give no item), else nothing (it was used, put down
## or given to the altar, and that is heard).
static func bag_event(before: Dictionary[StringName, int], after: Dictionary[StringName, int], place: StringName) -> StringName:
	if place == AT_SHOP:
		return &"coins"
	var more: bool = gained(_plain_counts(before), _plain_counts(after))
	if place == AT_CHEST:
		return &"chest_move"
	if not more:
		return CRAFT_EVENTS[place] if place == Crafting.ANVIL or place == Crafting.CIRCLE else &""
	if place == Crafting.WORKBENCH and after.keys().any(func(id: StringName) -> bool: return after[id] > before.get(id, 0) and Potions.is_food(id)):
		return &"craft_food"  # cooked there, not sawn
	return CRAFT_EVENTS.get(place, &"pickup")


## Whether some item is more in `after` than in `before`.
static func gained(before: Dictionary[StringName, int], after: Dictionary[StringName, int]) -> bool:
	for id: StringName in after:
		if after[id] > before.get(id, 0):
			return true
	return false


## R89: `counts` with every element left out: a sword whose element went with its break is no new sword.
static func _plain_counts(counts: Dictionary[StringName, int]) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for id: StringName in counts:
		var plain: StringName = Element.plain(id)
		out[plain] = out.get(plain, 0) + counts[id]
	return out


func _play(ev: StringName, at: Vector2, flat: bool, semitones: float, db: float = 0.0) -> void:
	if not open or ev.is_empty() or not SfxTable.EVENTS.has(ev):
		return
	var now: int = clock_ms if clock_ms >= 0 else Time.get_ticks_msec()
	var distance: float = 0.0 if flat else _distance_to(at)
	if distance >= REACH_PX:
		left_out += 1
		return
	if _last.has(ev) and now - _last[ev] < SfxTable.gap_ms(ev):
		_move_nearer(ev, at, distance, flat)
		return
	var v: Voice = _voice_for(ev, distance, now, _ui if flat else _voices)
	if v == null:
		left_out += 1
		return
	var names: PackedStringArray = SfxTable.files(ev)
	var file: String = names[_rng.randi() % names.size()]
	var pitch: float = pow(2.0, (SfxTable.semitones(ev) + semitones) / 12.0)
	if not SfxTable.TUNED.has(ev):
		pitch *= 1.0 + _rng.randf_range(-PITCH_WOBBLE, PITCH_WOBBLE)
	var m: Vector4 = SfxLevels.OF.get(file, Vector4(0.0, 0.0, 0.0, 1.0))
	v.ev = ev
	v.weight = SfxTable.weight(ev)
	v.from_ms = now
	var from: float = SfxTable.starts(file)
	v.until_ms = now + ceili((m.w - from) / pitch * 1000.0)
	v.distance = distance
	_last[ev] = now
	played[ev] = played.get(ev, 0) + 1
	if v.flat != null:
		v.flat.stream = _stream(file)
		v.flat.volume_db = SfxTable.gain_db(ev, file)
		v.flat.pitch_scale = pitch
		v.flat.play(from)
		return
	v.world.global_position = _heard_at(at)
	v.world.stream = _stream(file)
	v.world.volume_db = SfxTable.gain_db(ev, file) + MIDDLE_DB + db
	v.world.pitch_scale = pitch
	v.world.play(from)


## How far world point `at` is from the middle of the view (0 when nothing looks: tests, tools).
func _distance_to(at: Vector2) -> float:
	var cam: Camera2D = get_viewport().get_camera_2d() if is_inside_tree() else null
	return at.distance_to(cam.get_screen_center_position()) if cam != null else 0.0


## Where the engine, which hears by the flat map, is to put what sounds at `at`: as far to the left or the right of the view's middle as the picture shows it.
func _heard_at(at: Vector2) -> Vector2:
	var cam: Camera2D = get_viewport().get_camera_2d() if MapCam.now.turns != 0 and is_inside_tree() else null
	return at if cam == null else cam.get_screen_center_position() + MapCam.now.in_picture(at - cam.get_screen_center_position())


## The same moment heard twice: the one sound goes to the nearer of the two places.
func _move_nearer(ev: StringName, at: Vector2, distance: float, flat: bool) -> void:
	left_out += 1
	if flat:
		return
	for v: Voice in _voices:
		if v.ev == ev and v.from_ms == _last[ev] and distance < v.distance:
			v.world.global_position = _heard_at(at)
			v.distance = distance
			return


## The voice event `ev` may take at `distance`, or null: with the event's own share of voices used up, its farthest one when that is
## farther (a warning with one voice always gets it: each has to be heard, a boss's next one from farther off too); else a free one; else
## the oldest of the least weighty that weighs no more.
func _voice_for(ev: StringName, distance: float, now: int, pool: Array[Voice]) -> Voice:
	var free: Voice = null
	var same: int = 0
	var farthest: Voice = null
	var least: Voice = null
	for v: Voice in pool:
		if not v.busy(now):
			free = v if free == null else free
			continue
		if v.ev == ev:
			same += 1
			if farthest == null or v.distance > farthest.distance:
				farthest = v
		if least == null or v.weight < least.weight or (v.weight == least.weight and v.from_ms < least.from_ms):
			least = v
	if same >= SfxTable.voices(ev):
		var must: bool = SfxTable.voices(ev) == 1 and SfxTable.weight(ev) == 2
		return farthest if must or distance <= farthest.distance else null
	if free != null:
		return free
	return least if least.weight <= SfxTable.weight(ev) else null
