class_name SfxScene
extends Node
## 2-3 sound round 2 (● game-concept §13 R59): what is heard of the whole scene, not of one map's fight (SfxEars) or one figure (its view):
## the prayer at the altar, the altar lifted, set down and raised (and the far seal breaking with it), nightfall and dawn, going to another
## map, and a soft knock when the local player's key is refused. Main adds one; every tick it looks at what Main shows and compares with the
## last look (the first one plays nothing). Screen side only: alone, for a host and for a client it reads what that machine draws.

## IMPL: the nine lamps of a prayer ring up a pentatonic scale (semitones from the bell's own note), one step for each lamp lit so far.
const LAMP_STEPS: PackedInt32Array = [-9, -7, -5, -2, 0, 3, 5, 7, 10]
## IMPL: the far seal breaks this long after the altar rose (sec), so the two are heard apart.
const SEAL_AFTER: float = 1.4

var main: Main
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


func _physics_process(_delta: float) -> void:
	if main == null or main.player == null or not is_instance_valid(main.player):
		_data = null
		return
	if _player != main.player:
		_listen_to(main.player)
	_hear_travel()
	_hear_day()
	_hear_prayer()
	_hear_raise()
	_data = main.world.data
	if main.build_ghost != null and main.build_ghost.visible and not main.build_ghost.allowed and Input.is_action_just_pressed(&"use_item"):
		Sfx.refuse()  # a click with a build piece where its ghost is red (a client's world foresees the host's answer)


## The local player's keys that did nothing (the HUD or a mark says why): one soft knock, Sfx's gap keeps it from drumming.
func _listen_to(p: Player) -> void:
	_player = p
	_map = -1
	_zealous = p.skills.zealous()
	for s: Signal in [p.skill_refused, p.potion_refused, p.purify_refused, p.gear_refused, p.capture_refused, p.prayer_refused]:
		var knock: Callable = _on_refused.unbind(_arguments_of(p, s.get_name()))
		if not s.is_connected(knock):
			s.connect(knock)


static func _arguments_of(o: Object, signal_name: StringName) -> int:
	for row: Dictionary in o.get_signal_list():
		if row["name"] == signal_name:
			var args: Array = row["args"]
			return args.size()
	return 0


func _on_refused() -> void:
	Sfx.refuse()


# --- a session's keys: the host decides and sends no word of a refusal, so this machine's own world says whether one is coming ---------

## F of player `p` on tile `c` will do nothing though something is there: a way he may not take (carrying the altar, sealed, the second
## dungeon: 2-4), a door someone stands in, a plant, a drop or a bag with no room for it. `bodies`, `others`: Building.toggle_door's.
static func f_looks_refused(p: Player, c: Vector2i, bodies: Array[Vector2], others: Array[Vector2]) -> bool:
	var d: WorldData = p.data
	if d == null or not d.in_bounds(c) or not WorldItems.in_reach(p.sim_position, c):
		return false
	if WorldItems.is_portal(d, c):
		var to: int = WorldItems.travel(d, p.sim_position, c)
		return p.carrying_altar or to < 0 or to == Config.MAP_DUNGEON2
	if (d.shop != null and Merchant.at(d, p.sim_position, c)) or Storage.chest_for(d, p.sim_position, c).has_area():
		return false
	if Building.door_cell(d, c) != Walls.NO_CELL:
		return not Building.toggle_door(d, p.sim_position, c, bodies, others).ok()
	var plant: StringName = WorldItems.gatherable_at(d, c)
	if not plant.is_empty():
		return p.inventory.room_for(plant, WorldItems.pick_grade(plant, p.class_id())) < 1
	var here: Array[WorldData.Drop] = d.drops_at(c)
	if d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_BAG:
		here = here.slice(0, 1)  # off a bag F takes the first
	for drop: WorldData.Drop in here:
		if p.inventory.room_for(drop.item, drop.grade) >= 1:
			return false
	return not here.is_empty()


## A right-click on tile `c` takes nothing down though something stands there (a dungeon's wall, a floor with something on it).
static func demolish_looks_refused(d: WorldData, c: Vector2i) -> bool:
	if d == null or not d.in_bounds(c):
		return false
	var piece: StringName = Building.built_at(d, c)[0]
	return piece.is_empty() and (Walls.owner_of(d, c) != Walls.NO_CELL or d.has_floor_piece(c))


## F tapped at the altar by `p`, who neither prays nor meditates, will start nothing (Prayer.tap's order; what only the host knows, being in
## combat or coming late, is not foreseen). `pr`: the prayer this machine shows.
static func tap_looks_refused(p: Player, pr: Prayer, players: Array[Player]) -> bool:
	if p.prayer_role != Prayer.Role.NONE:
		return false
	if not Prayer.tap_refusal(p.data, p, players).is_empty():
		return true
	var joins: bool = pr != null and (pr.running() or (p.class_id() == Prayer.CLERIC and not pr.alone(p, players)))
	return Prayer.zeal_blocks(p) if joins else Prayer.zeal_blocks_meditation(p)


func _hear_travel() -> void:
	var alive: bool = _player.vitals.alive()
	if _map >= 0 and main.current_map != _map and alive and _alive:
		Sfx.ui(&"stairs")
	elif _map >= 0 and alive and not _alive:
		Sfx.ui(&"revive")  # awake at the altar, far from where the view still is (near by, Player's own is the same moment)
	_map = main.current_map
	_alive = alive


## The surface's clock (alone; a session has none yet).
func _hear_day() -> void:
	var now: int = main.day_clock.phase()
	if _day_phase >= 0 and now != _day_phase and not main.day_clock.pinned and main.net.role == NetSession.Role.OFFLINE:
		if now == DayClock.Phase.NIGHT:
			Sfx.ui(&"nightfall")
		elif now == DayClock.Phase.DAWN:
			Sfx.ui(&"dawn")
	_day_phase = now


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
	if _raised == Config.ENTRANCE2_TIER and SurfaceGen.entrance2_rect(main.world.data).has_area():
		Sfx.later(SEAL_AFTER, &"seal_break")
	_raised = 0
