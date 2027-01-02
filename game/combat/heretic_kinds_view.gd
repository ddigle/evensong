class_name HereticKindsView
extends RefCounted
## 2-3 (● gameplay-design §9 R70; the arena's kinds_on, offline): what the heretic kinds put in the world, drawn for CombatView:
## the crossbow's bolt (fx_bolt along its flight, unshaded: it has no glow mask and flies in the dark), the firebomb's
## flask on its arc (fx_flask) and the burning ground (fx_burn frames on the fire's disc), shaded like the figures and the ground with
## their _emissive glow once more unshaded on top (HereticArt, heretics_f01.json; the boss's fire's way). Drawn in code (PLACEHOLDER, no
## art): the ring where a flask will land (from the wind-up on), the crossbow's aim line and the flagellant's charge arrow while they
## telegraph, unshaded. The bolts and the flasks are y-sorted with the figures (entities); the rest lies on the ground layer under them.
## The sounds are view-only (Sfx): a bolt let go, a flask thrown, a charge, a priest's cast, a spit (the warnings and what lands: SfxEars).
## R75 (● §9, the second dungeon's corrupted): a corruption pool is one whole picture as wide as it hurts (fx "pool", an elite's
## "pool_big"), its rim and bubbles glowing; the roots' spits fx "spit", a splash (fx "spit_hit") where one ends. In code:
## the hound's lunge arrow (the flagellant's), the bloated one's burst
## ring while it swells, alive or dead, and the root's aim lines (an elite's one per spit).
## 2-4a: a session's client draws its mirror arena with it (NetCombat fills it, synced every frame, not every tick): the same pictures and
## sounds. Its clock is the arena's (Arena.now); what was already there when a newcomer first sees it makes no sound (LATE_TICKS).

## Playtest night-9 (● §9: the counters need a line to read). PROVISIONAL (by eye): the aim line and the charge arrow run as far as the bolt or
## the charge would (its kind's bolt_range_px / charge_px, stopped by the first tile that stops it, the bolt by the light too): 2 px dots
## with a dark 1 px edge, turning AIM_HOT in the telegraph's last AIM_HOT_TICKS. The charge's dots, every CHARGE_DOT_PX, start CHARGE_START_PX out.
## The aim line's, every AIM_STEP_PX from AIM_START_PX on, each draw a tail of AIM_TAIL_PX after them and run AIM_RUN_PX a tick to where the bolt will go: of
## dots that stood still nobody could tell from which end of the line it comes (six AIs who saw it the first time: 4 of 6 ways right, by guessing; with the tail 6 of 6).
const AIM_START_PX: float = 12.0
const AIM_STEP_PX: float = 14.0
const AIM_TAIL_PX: int = 7
const AIM_RUN_PX: float = 0.8
const CHARGE_DOT_PX: float = 6.0
const CHARGE_START_PX: float = 10.0
const AIM_HOT_TICKS: int = 12
const REACH_STEP_PX: float = 2.0
const AIM: Color = Color8(0xc8, 0x32, 0x1f, 0xe8)        # scarlet (the heretics' warnings: the boss's cleave)
const CHARGE: Color = Color8(0xc8, 0x32, 0x1f, 0xf0)
const AIM_HOT: Color = Color8(0xff, 0x7a, 0x1a)         # demon orange: it lets go now
const AIM_EDGE: Color = Color8(0x19, 0x10, 0x0f, 0xb0)   # the figures' outline
## PROVISIONAL (by eye): the ring round a priest at prayer (Chapel.ring_px, Procession.ring_px), gold, unbroken and thin: no blow (warn.gdshader's `prayer`).
const PRAYER: Color = Color8(0xff, 0xbd, 0x47)
## IMPL (R77: a scatter's five pools end on one tick): a pool's picture fades to this alpha over its last ticks (it hurts until it is gone).
const POOL_FADE_TICKS: int = 45
const POOL_FADE_ALPHA: float = 0.4
## Playtest dungeon2-9. PROVISIONAL (by eye): a pool a corrupted body stands in (a bloated one; a root, brown on the dark pool, also the one rising out
## of it at the saint's call, before it is up) darkens to OCCUPIED_POOL, its glow to OCCUPIED_GLOW_ALPHA, OCCUPIED_STEP a sync
## (no flicker as one walks through), so the body reads on it.
const OCCUPIED_POOL: Color = Color(0.5, 0.45, 0.5)
const OCCUPIED_GLOW_ALPHA: float = 0.35
const OCCUPIED_STEP: float = 0.125
const OCCUPIED_SHARE: float = 0.8
## IMPL: the burning ground is fx_burn frames at its middle and on a ring BURN_RING_SHARE of its radius out (flattened
## like the rings), each a frame apart.
const BURN_RING: int = 6
const BURN_RING_SHARE: float = 0.6
## R84 (night-5, 사람이 정함: the fire's rule stays, step out of it): a fire the local player's feet stand in gets its reach drawn as a bright
## ring (the saint's slam warning's orange on scarlet), so the stagger reads as "move". Main sets watch_feet every tick (INF: nobody to watch).
static var watch_feet: Vector2 = Vector2.INF
## The local player (Main._watch_talents): a pool that his talent dries has a rim (Talents.WIDE).
static var watched: Player = null
## IMPL (2-4a): a thing first seen this many ticks after it was made is an old one (a map entry's snapshot), silent: more than a late event's delay.
const LATE_TICKS: int = 30
## PROVISIONAL (by eye): the light behind a bolt a talent slows (_add_drag), in the talents' colour: each dot's way behind it and its side (px).
const DRAG_DOTS: Array[Vector2] = [Vector2(9, 2), Vector2(13, 2), Vector2(17, 1), Vector2(21, 1)]
const DRAG: NodePath = ^"Halo"
## IMPL (_leaves): how far in the picture from its line a thing began, kept on its node; and how far from where it began he may stand whose it is (px): a guest
## sees him a little later than what he shot.
const FROM: StringName = &"from"
const ITS_PX: float = Config.TILE

var arena: Arena
var entities: Node2D
var ground: Node2D
## The burning ground's pictures under their glow (shaded, the ground's light).
var ground_lit: Node2D
## Over the figures: what comes down out of the loose roof (LooseRoof).
var above: Node2D
var bolts: Dictionary[int, Node2D] = {}
var bombs: Dictionary[int, Node2D] = {}
var spits: Dictionary[int, Node2D] = {}
## Who is shown there (CombatView.heretics): what a tall one shoots, spits or throws is seen to leave his bow, his mouth or his hand (_leaves).
var foes: Dictionary[int, Heretic] = {}
## R83 (dungeon1-1): a small light on each burning patch of ground (by the fire's id: TorchLight.small).
var fire_lights: Dictionary[int, Node2D] = {}
## R75: the splashes showing where spits ended -> the `_clock` they started at.
var splashes: Dictionary[Node2D, int] = {}
## The bursts that have neither a ring nor a strip (CombatView): the splash of a spit, bits off a shield, embers off an anvil (_sync_gulps).
const NO_RINGS: Array[int] = [Arena.BurstKind.GULP, Arena.BurstKind.GUARDED, Arena.BurstKind.WORKED]
## Those of NO_RINGS whose own picture has begun, by id.
var gulps: Dictionary[int, bool] = {}
## Where a spit was last seen to end in a bloated one's belly (Config.SPIT_BURSTS_BLOATED; INF: nowhere yet): Main says once what that was.
var belly_at: Vector2 = Vector2.INF
var _drawn_any: bool = false
var _fell: bool = false
## perf [4]: what the burning ground, the pools and the warnings' circles showed at the last redraw (_ground_key).
var _drawn_key: Array = []
var _fills: WarnFills
## Playtest dungeon2-9: how far each pool is darkened (by its id; 1 = a corrupted body stands in it).
var pool_dim: Dictionary[int, float] = {}
## Sounds: what was seen last sync (a bolt / flask / charge / cast new since then plays once).
var _heard: Dictionary[String, bool] = {}
## The arena's tick (2-4a: a session's); offline, where the arena has none, the syncs counted.
var _clock: int = 0
## Playtest night-5: the view last synced on the map shown (Feel asks it whether a hurt player stands in fire).
static var _shown: WeakRef = null


func setup(p_arena: Arena, p_entities: Node2D, p_ground: Node2D) -> void:
	arena = p_arena
	entities = p_entities
	ground_lit = Node2D.new()
	ground_lit.name = &"HereticKindsGroundLit"
	ground_lit.light_mask = Config.LIGHT_LAYER_WORLD
	ground_lit.draw.connect(_draw_ground_lit)
	p_ground.add_child(ground_lit)
	LooseRoofView.lay(ground_lit, arena.data)
	ground = Node2D.new()
	ground.name = &"HereticKindsGround"
	ground.material = FixtureView.unshaded_material()
	ground.light_mask = Config.LIGHT_LAYER_ACTORS
	ground.draw.connect(_draw_ground)
	_fills = WarnFills.under(ground)
	p_ground.add_child(ground)
	if arena.roof != null and entities.get_parent() != null:
		above = Node2D.new()
		above.name = &"RoofAbove"
		above.material = FixtureView.unshaded_material()
		above.z_index = 1
		above.draw.connect(func() -> void: LooseRoofView.draw_stones(above, arena.roof))
		entities.get_parent().add_child(above)


func clear() -> void:
	for n: Node2D in bolts.values():
		_free(n)
	for n: Node2D in bombs.values():
		_free(n)
	for n: Node2D in spits.values():
		_free(n)
	for n: Node2D in splashes.keys():
		_free(n)
	for n: Node2D in fire_lights.values():
		_free(n)
	splashes.clear()
	bolts.clear()
	bombs.clear()
	spits.clear()
	fire_lights.clear()
	if ground != null and is_instance_valid(ground):
		_free(ground)
	ground = null
	_fills = null
	if ground_lit != null and is_instance_valid(ground_lit):
		_free(ground_lit)
	ground_lit = null
	if above != null and is_instance_valid(above):
		_free(above)
	above = null


func sync() -> void:
	if arena == null:
		return
	_clock = arena.now if arena.now > 0 else _clock + 1
	LooseRoofView.look(ground_lit, arena.data, arena.roof)
	if ground != null and ground.is_visible_in_tree():
		_shown = weakref(self)
	var seen: Dictionary[int, bool] = {}
	for b: BossFight.Bolt in arena.bolts:
		seen[b.id] = true
		var n: Node2D = bolts.get(b.id, null)
		if n == null:
			n = _sprite("HereticBolt_%d" % b.id, "bolt")
			var sp: Sprite2D = n.get_node(^"Sprite") as Sprite2D
			sp.rotation = Ground3D.lies_at(b.dir)
			sp.position = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
			_add_drag(n, b.dir)
			bolts[b.id] = n
			n.set_meta(FROM, _leaves(HereticSim.CROSSBOW, b.origin))
			_sound(&"crossbow", "bolt%d" % b.id, b.origin, b.born)
		n.position = b.pos.round()
		_come_down(n, b)
		(n.get_node(^"Sprite") as Sprite2D).visible = not Stuck3D.draws()
		(n.get_node(DRAG) as Node2D).visible = b.dragged
	_drop_missing(bolts, seen)
	_sync_spits()
	var flying: Dictionary[int, bool] = {}
	for f: Arena.Flask in arena.bombs:
		flying[f.id] = true
		var m: Node2D = bombs.get(f.id, null)
		if m == null:
			m = _sprite("HereticFlask_%d" % f.id, "flask")
			m.add_child(TorchLight.small(Config.FLASK_LIGHT_RADIUS_PX, Config.FLASK_LIGHT_ENERGY))  # R83
			bombs[f.id] = m
			m.set_meta(FROM, _leaves(HereticSim.FIREBOMB, f.origin))
			_sound(&"bomb_throw", "bomb%d" % f.id, f.origin, f.born)
		m.position = f.pos.round()
		var bottle: Sprite2D = m.get_node(^"Sprite") as Sprite2D
		var arc: Vector2 = Vector2(CombatView.flask_offset(f.progress()) + Vector2i(8, 8)) + aside_of_bomb(f).round()
		bottle.position = arc
		bottle.region_rect = Rect2(HereticArt.fx_rect("flask", now_ticks(f.born)))
		bottle.visible = not Stuck3D.draws()
		var lit: Sprite2D = m.get_node_or_null(^"Glow") as Sprite2D
		if lit != null:
			lit.position = arc
			lit.region_rect = bottle.region_rect
			lit.visible = bottle.visible
	_drop_missing(bombs, flying)
	_sync_fire_lights()
	for h: HereticSim in arena.heretics:
		if h.state != HereticSim.State.ATTACK or not h.alive():
			continue
		var key: String = "atk%d" % h.id
		if h.charging():
			_sound(&"hound_lunge" if h.kind == HereticSim.HOUND else &"whip_charge", key + "c%d" % h.extra_left, h.pos)
		elif h.kind == HereticSim.PRIEST and h.state_ticks >= h.telegraph():
			_sound(&"priest_cast", key, h.pos)
	_step_pool_dim()  # playtest dungeon2-9
	var roofs: Array[Vector2i] = LooseRoofView.moving(arena.roof)
	var falls: bool = not roofs.is_empty()
	for site: Vector2i in roofs:
		var down: bool = arena.roof.left(site) == 0
		_sound(&"pillar_land" if down else &"pillar_fall", "roof%d%s" % [arena.roof.id(site), down], LooseRoof.middle(site))
	if above != null and (falls or _fell):
		above.queue_redraw()
	_fell = falls
	var any: bool = prayer_ring() > 0.0 or ShrineWard.any(arena) or falls
	for h: HereticSim in arena.heretics:
		any = any or h.telegraphing() and h.kind != HereticSim.KNIFE or h.burst_in > 0
	var key: Array = _ground_key()  # perf [4]: the fires, pools and bombs redraw only when what they show changes
	if any or _drawn_any or key != _drawn_key:
		ground.queue_redraw()
		ground_lit.queue_redraw()
	_drawn_any = any
	_drawn_key = key
	_fills.fill(full(arena), BossFightView.fills(arena.boss))
	var stale: Array[String] = []
	for k: String in _heard:
		if not _heard[k]:
			stale.append(k)
	for k: String in stale:
		_heard.erase(k)
	for k: String in _heard:
		_heard[k] = false


## Whose prayer is under way (null: nobody's): the chapel's priest or the procession's, or who puts a lamp out (Snuffer), shown alike. His are the ring on the floor and the halo (PrayerHalo).
static func at_prayer(a: Arena) -> HereticSim:
	if a.chapel != null:
		return a.chapel.priest if a.chapel.ring_px() > 0.0 else null
	if a.snuffer != null and a.snuffer.stood > 0:
		return a.snuffer.him
	return a.procession.priest if a.procession != null and a.procession.ring_px() > 0.0 else null


## How far it has come (0..1).
static func prayer(a: Arena) -> float:
	if a.snuffer != null and a.snuffer.stood > 0:
		return a.snuffer.fill()
	return a.chapel.fill() if a.chapel != null else a.procession.fill() if a.procession != null else 0.0


## The ring drawn here round the priest at prayer (px; 0: none, or DeepWarn draws it).
func prayer_ring() -> float:
	return 0.0 if DeepWarn.tells else ring_at_prayer(arena)


## The ring round whoever is at_prayer (px; 0: nobody).
static func ring_at_prayer(a: Arena) -> float:
	if a.snuffer != null and a.snuffer.stood > 0:
		return a.snuffer.ring_px()
	return a.chapel.ring_px() if a.chapel != null else a.procession.ring_px() if a.procession != null else 0.0


## perf [4]: everything _draw_ground and _draw_ground_lit read of the fires, pools and circles (the heretics' other warnings redraw every sync while
## they last): a fire's place, size and burn frame (its ring's frames are a frame apart, HereticArt.FX_FRAME_TICKS), a pool's place, size, picture
## frame, its fading (POOL_FADE_TICKS) and darkening, and the circles as they are drawn (reaches).
func _ground_key() -> Array:
	var key: Array = []
	for f: Arena.Fire in arena.fires:
		key.append_array([f.id, f.pos, f.radius, f.age / HereticArt.FX_FRAME_TICKS, _under_feet(f)])
	key.append(-1)
	for pool: Arena.Fire in arena.pools:
		key.append_array([pool.id, pool.pos, pool.radius, pool.age / HereticArt.FX_FRAME_TICKS,
			clampi(pool.ticks - pool.age, 0, POOL_FADE_TICKS), pool_dim.get(pool.id, 0.0), pool.rising(), _drying(pool)])
	key.append(-1)
	if not DeepWarn.tells:
		key.append_array(reaches(arena))
	return key


## R75: the pool picture drawn nearest to `radius`.
static func pool_fx(radius: float) -> String:
	var near: float = absf(HereticArt.num(HereticArt.fx_row("pool"), "radius") - radius)
	return "pool" if near <= absf(HereticArt.num(HereticArt.fx_row("pool_big"), "radius") - radius) else "pool_big"


## Where `h` of arena `a` threatens from in the picture shown (TallFoe.threatens: px from his feet); INF: nobody says.
static func threatens(a: Arena, h: HereticSim) -> Vector2:
	var ref: Object = _shown.get_ref() if _shown != null else null
	var view: HereticKindsView = ref as HereticKindsView
	var v: Heretic = view.foes.get(h.id, null) if view != null and view.arena == a else null
	return v.tall.threatens() if v != null and v.tall != null else Vector2.INF


## How far in the picture from its line what a foe of `kind` let go at `origin` begins (CombatView.off): in the bow, the mouth or the hand his own sheet has
## for him. By where he stands, for a guest hears of a shot, not whose it is.
func _leaves(kind: StringName, origin: Vector2) -> Vector2:
	var his: HereticSim = null
	var near: float = ITS_PX
	for h: HereticSim in arena.heretics:
		var far: float = Combat.body_point(h.pos).distance_to(origin)
		if h.kind == kind and far < near:
			his = h
			near = far
	var v: Heretic = foes.get(his.id, null) if his != null else null
	return CombatView.off(his.pos, origin, v.tall.muzzle()) if v != null and v.tall != null else Vector2.ZERO


## How far in the picture from its line bolt or spit `b` is seen now, and the bottle `f`.
func aside_of_bolt(b: BossFight.Bolt) -> Vector2:
	var n: Node2D = bolts.get(b.id, spits.get(b.id, null))
	if n == null:
		return Vector2.ZERO
	var from: Vector2 = n.get_meta(FROM)
	return CombatView.eased(from, b.origin, b.pos)


func aside_of_bomb(f: Arena.Flask) -> Vector2:
	var n: Node2D = bombs.get(f.id, null)
	if n == null:
		return Vector2.ZERO
	var from: Vector2 = n.get_meta(FROM)
	return CombatView.eased(from, f.origin, f.pos, f.target)


## All there is of `b` (its node `n`), as far from its line as it has yet to come.
func _come_down(n: Node2D, b: BossFight.Bolt) -> void:
	if n.get_meta(FROM) == Vector2.ZERO:
		return
	for part: Node2D in n.get_children():
		part.position = aside_of_bolt(b).round() - Vector2(0, Config.SHOT_DRAW_LIFT_PX)


## R75: the roots' spits (fx "spit") and the splash where one ended (not one gone with its emptied map).
## Review (12-12): none while the figures are hidden (CombatView's catch-up of a map coming back: what ended out of sight is not played late).
func _sync_spits() -> void:
	var unseen: bool = entities != null and entities.is_inside_tree() and not entities.is_visible_in_tree()
	var seen: Dictionary[int, bool] = {}
	for b: BossFight.Bolt in arena.spits:
		seen[b.id] = true
		var n: Node2D = spits.get(b.id, null)
		if n == null:
			n = _sprite("RootSpit_%d" % b.id, "spit")
			for part: Node in n.get_children():
				(part as Sprite2D).rotation = Ground3D.lies_at(b.dir)
				(part as Sprite2D).position = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
				(part as Sprite2D).offset = _fx_offset("spit")
			_add_drag(n, b.dir)
			n.set_meta(&"spit", b)
			spits[b.id] = n
			n.set_meta(FROM, _leaves(HereticSim.ROOT, b.origin))
			_sound(&"spit", "spit%d" % b.id, b.origin, b.born)
		n.position = b.pos.round()
		_come_down(n, b)
		(n.get_node(DRAG) as Node2D).visible = b.dragged
		for part: Node in n.find_children("*", "Sprite2D", false, false):
			(part as Sprite2D).region_rect = Rect2(HereticArt.fx_rect("spit", now_ticks(b.born)))
			(part as Sprite2D).visible = not Stuck3D.draws()
	for id: int in spits:
		var ended: BossFight.Bolt = spits[id].get_meta(&"spit")
		if not seen.has(id) and ended.done and not unseen:
			_splash("SpitHit_%d" % id, ended.pos)
			if in_belly(ended):
				belly_at = ended.pos
	_drop_missing(spits, seen)
	_sync_gulps(unseen)
	for s: Node2D in splashes.keys():
		var frame: Rect2i = HereticArt.fx_once_rect("spit_hit", _clock - splashes[s])
		if frame.has_area() and not unseen:
			(s.get_node(^"Sprite") as Sprite2D).region_rect = Rect2(frame)
			(s.get_node(^"Sprite") as Sprite2D).visible = not Burst3D.has(Burst3D.SPLAT)
		else:
			splashes.erase(s)
			_free(s)


## Whether spit `b` ended in a bloated one. A guest is told that it came to its end (NetProtocol.foe_bolt_end_of), which it never does in one otherwise.
func in_belly(b: BossFight.Bolt) -> bool:
	return b.stopped_by == "foe" or b.stopped_by == "spent" and arena.heretics.any(func(h: HereticSim) -> bool:
		return h.kind == HereticSim.BLOATED and Combat.shot_hits_box(b.pos, h.pos, 2.0 * Config.BODY_HIT_RADIUS_PX, Config.BODY_HIT_HEIGHT_PX))  # wider: he walked on meanwhile


func _splash(node_name: String, at: Vector2) -> void:
	var s: Node2D = _sprite(node_name, "spit_hit")
	s.position = at.round()
	(s.get_node(^"Sprite") as Sprite2D).position = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
	(s.get_node(^"Sprite") as Sprite2D).offset = _fx_offset("spit_hit")
	splashes[s] = _clock


## The spit that bursts in a root's own mouth (Gulp): the splash of one that ended, at its mouth.
func _sync_gulps(unseen: bool) -> void:
	var now: Dictionary[int, bool] = {}
	for b: Arena.Burst in arena.bursts:
		if b.kind == Arena.BurstKind.GULP:
			now[b.id] = true
			if not gulps.has(b.id) and not unseen:
				_splash("Gulp_%d" % b.id, b.pos)
		elif b.kind == Arena.BurstKind.WORKED:
			now[b.id] = true
			if not gulps.has(b.id) and not unseen:
				BenchWork.show(entities, b)
		elif b.kind == Arena.BurstKind.GUARDED:  # bits fly off the horned one's shield, as off a priest's that holds
			now[b.id] = true
			if not gulps.has(b.id) and not unseen:
				Feel.guarded(entities, b.pos, Combat.aim_vector(b.aim))
	gulps = now


## The light behind a bolt that flies along `way`, whose picture is `n`: a few dots along the way it came, shown while a talent slows it (Talents.SPITS). There
## from the start: a card in the 3D view asks only once what of it shines (Cards3D._glow, by this name), and leaves out what is half clear.
static func _add_drag(n: Node2D, way: Vector2) -> void:
	var tail: Node2D = Node2D.new()
	tail.name = StringName(DRAG)
	tail.position = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
	tail.material = FixtureView.unshaded_material()
	tail.visible = false
	tail.draw.connect(_draw_drag.bind(tail, Vector2.from_angle(Ground3D.lies_at(way))))
	n.add_child(tail)


static func _draw_drag(tail: Node2D, way: Vector2) -> void:
	for i: int in DRAG_DOTS.size():
		var dot: Vector2 = DRAG_DOTS[i]
		tail.draw_rect(Rect2((-way * dot.x).round() - Vector2.ONE * floorf(dot.y / 2.0), Vector2.ONE * dot.y), TalentLight.light.darkened(0.15 * i))


## R75: what puts effect `fx`'s anchor on a centred sprite's place (it turns with the sprite).
static func _fx_offset(fx: String) -> Vector2:
	return Vector2(HereticArt.fx_rect(fx, 0).size) / 2.0 - Vector2(HereticArt.fx_anchor(fx))


## Plays `event` the first sync thing `key` is seen (and remembers it while it is seen). 2-4a: not for one made (`born`, the arena's tick; -1: just
## now) more than LATE_TICKS ago.
func _sound(event: StringName, key: String, at: Vector2, born: int = -1) -> void:
	var late: bool = born >= 0 and arena.now - born > LATE_TICKS
	if not _heard.has(key) and not late and entities != null and entities.is_visible_in_tree():
		Sfx.play(event, at)
	_heard[key] = true


## The ticks since `born` on the arena's clock (offline its own count: `_clock`).
func now_ticks(born: int) -> int:
	return maxi(_clock - born, 0)


## A y-sorted node in the entities showing effect `fx` (its child "Sprite", centred): shaded with its glow unshaded on top ("Glow")
## when it has a mask, else unshaded whole.
func _sprite(node_name: String, fx: String) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = StringName(node_name)
	var sp: Sprite2D = Sprite2D.new()
	sp.name = &"Sprite"
	sp.material = FixtureView.unshaded_material()
	sp.light_mask = Config.LIGHT_LAYER_ACTORS
	n.add_child(sp)
	entities.add_child(n)
	var r: Dictionary = HereticArt.fx_row(fx)
	var file: String = HereticArt.text(r, "file")
	sp.texture = HereticArt.texture(file)
	sp.centered = true
	sp.region_enabled = true
	sp.region_rect = Rect2(HereticArt.fx_rect(fx, 0))
	var g: Texture2D = HereticArt.glow(file, HereticArt.text(r, "emissive"))
	if g != null:  # without a mask (the bolt) the whole picture stays unshaded: it flies in the dark
		sp.material = null
		var lit: Sprite2D = Sprite2D.new()
		lit.name = &"Glow"
		lit.texture = g
		lit.region_enabled = true
		lit.region_rect = sp.region_rect
		lit.material = FixtureView.unshaded_material()
		n.add_child(lit)
	return n


## The fires it draws lying on the ground: none through a dotted camera, where BurningGround3D has them.
func burnt() -> Array[Arena.Fire]:
	return [] as Array[Arena.Fire] if MapCam.now.dotted else arena.fires


## And the pools: Pools3D has them there.
func lying() -> Array[Arena.Fire]:
	return [] as Array[Arena.Fire] if MapCam.now.dotted else arena.pools


## The burning ground's pictures, shaded.
func _draw_ground_lit() -> void:
	for fire: Arena.Fire in burnt():
		_draw_burn(ground_lit, fire, HereticArt.texture(HereticArt.text(HereticArt.fx_row("burn"), "file")))
	for pool: Arena.Fire in lying():
		_draw_pool_art(ground_lit, pool, false)


## R75: a pool's picture on `node` (`glowing`: its glowing pixels only), scaled only when its radius is off the drawn one (SkillVfx's slack).
func _draw_pool_art(node: Node2D, pool: Arena.Fire, glowing: bool) -> void:
	if pool.rising():
		return  # its circle (_draw_ground, DeepWarn)
	var fx: String = pool_fx(pool.radius)
	var row: Dictionary = HereticArt.fx_row(fx)
	var file: String = HereticArt.text(row, "file")
	var tex: Texture2D = HereticArt.glow(file, HereticArt.text(row, "emissive")) if glowing else HereticArt.texture(file)
	if tex == null:
		return
	var drawn: float = maxf(HereticArt.num(row, "radius"), 1.0)
	var by: float = 1.0 if absf(pool.radius - drawn) <= SkillVfx.SCALE_SLACK_PX else pool.radius / drawn
	var src: Rect2 = Rect2(HereticArt.fx_rect(fx, pool.age))
	var left: float = clampf(float(pool.ticks - pool.age) / POOL_FADE_TICKS, 0.0, 1.0)
	var tint: Color = Color(1.0, 1.0, 1.0, lerpf(POOL_FADE_ALPHA, 1.0, left))
	var dim: float = pool_dim.get(pool.id, 0.0)  # playtest dungeon2-9
	if glowing:
		tint.a *= lerpf(1.0, OCCUPIED_GLOW_ALPHA, dim)
	else:
		tint = Color(Color.WHITE.lerp(OCCUPIED_POOL, dim), tint.a)
	node.draw_texture_rect_region(tex, Rect2((pool.pos - Vector2(HereticArt.fx_anchor(fx)) * by).round(), src.size * by), src, tint)


static func _drying(pool: Arena.Fire) -> bool:
	return is_instance_valid(watched) and Talents.drying(pool, watched)


## R84: whether the watched feet (watch_feet) stand in `fire`.
static func _under_feet(fire: Arena.Fire) -> bool:
	return watch_feet != Vector2.INF and watch_feet.distance_to(fire.pos) <= fire.radius


## Playtest night-5: whether feet at `feet` stand in a fire or a pool on the map shown (the arena's own reach: within the radius).
static func burning_at(feet: Vector2) -> bool:
	var a: Arena = shown_arena()
	return a != null and _reached(a.fires + a.pools, feet)


## Whether they stand in a corruption pool there.
static func pool_at(feet: Vector2) -> bool:
	var a: Arena = shown_arena()
	return a != null and _reached(a.pools, feet)


static func _reached(ground_of: Array[Arena.Fire], feet: Vector2) -> bool:
	for f: Arena.Fire in ground_of:
		if not f.rising() and feet.distance_to(f.pos) <= f.radius:
			return true
	return false


## The fight on the map shown (null: none).
static func shown_arena() -> Arena:
	var ref: Object = _shown.get_ref() if _shown != null else null
	var v: HereticKindsView = ref as HereticKindsView
	var seen: bool = v != null and v.ground != null and is_instance_valid(v.ground) and v.ground.is_visible_in_tree()
	return v.arena if seen else null


## Playtest dungeon2-9: a living bloated one or root has its feet in `pool` (a root rising at the saint's call is there before it is up).
static func occupied(a: Arena, pool: Arena.Fire) -> bool:
	for h: HereticSim in a.heretics:
		if (h.kind == HereticSim.ROOT or h.kind == HereticSim.BLOATED) and h.alive() \
				and h.pos.distance_to(pool.pos) <= pool.radius * OCCUPIED_SHARE:
			return true
	return false


## How far pool `id` on the map shown is darkened (pool_dim).
static func dimmed(id: int) -> float:
	var ref: Object = _shown.get_ref() if _shown != null else null
	var v: HereticKindsView = ref as HereticKindsView
	return v.pool_dim.get(id, 0.0) if v != null else 0.0


## One sync of the pools' darkening (pool_dim, 0..1 by pool id).
func _step_pool_dim() -> void:
	var now: Dictionary[int, float] = {}
	for pool: Arena.Fire in arena.pools:
		var was: float = pool_dim.get(pool.id, 0.0)
		now[pool.id] = move_toward(was, 1.0 if occupied(arena, pool) else 0.0, OCCUPIED_STEP)
	pool_dim = now


## The burn frames of `fire` on `node` from texture `tex` (BURN_RING + 1 of them, a frame apart).
func _draw_burn(node: Node2D, fire: Arena.Fire, tex: Texture2D) -> void:
	var deep: float = Ground3D.per_px()  # it lies on the ground: where the 3D view shows that flatter than it is drawn (R112), it is drawn deeper
	if tex == null:
		return
	for i: int in BURN_RING + 1:
		var at: Vector2 = fire.pos
		if i > 0:
			at += Vector2(fire.radius * BURN_RING_SHARE, 0.0).rotated(TAU * i / BURN_RING) * Vector2(1.0, minf(0.6 * deep, 1.0))
		var src: Rect2 = Rect2(HereticArt.fx_rect("burn", fire.age + i * HereticArt.FX_FRAME_TICKS))
		var size: Vector2 = src.size * Vector2(1.0, deep)
		node.draw_texture_rect_region(tex, Rect2((at - size / 2.0).round(), size), src)


func _draw_ground() -> void:
	var burn: Dictionary = HereticArt.fx_row("burn")
	var burn_glow: Texture2D = HereticArt.glow(HereticArt.text(burn, "file"), HereticArt.text(burn, "emissive"))
	for fire: Arena.Fire in burnt():
		_draw_burn(ground, fire, burn_glow)
		if _under_feet(fire):
			BossFightView._ring(ground, fire.pos, fire.radius, BossFightView.ORANGE, 2.0)  # R84: step out
			BossFightView._ring(ground, fire.pos, fire.radius - 1.0, BossFightView.SCARLET, 2.0)
	var pictures: bool = not lying().is_empty()
	for pool: Arena.Fire in arena.pools:  # R75
		if pictures:
			_draw_pool_art(ground, pool, true)
		if _drying(pool):
			BossFightView._ring(ground, pool.pos, pool.radius + 1.0, TalentLight.LINE, 1.0)
			BossFightView._ring(ground, pool.pos, pool.radius, TalentLight.light, 1.0)
	if not MapCam.now.dotted:
		ShrineWard.draw_rings(ground, arena)
	if arena.roof != null:
		LooseRoofView.draw_falls(ground, arena.roof, not DeepWarn.tells)
	if DeepWarn.tells:
		return  # R112: a wide dungeon's picture draws the warnings below itself, and so does a new map's (DeepWarn)
	var prayer: float = prayer_ring()
	if prayer > 0.0:
		var by: Vector2 = at_prayer(arena).pos
		BossFightView._ring(ground, by, prayer + 1.0, AIM_EDGE, 1.0)
		BossFightView._ring(ground, by, prayer, PRAYER, 1.0)
		BossFightView._ring(ground, by, prayer - 1.0, PRAYER, 1.0)
	for c: Vector4 in reaches(arena):
		var at: Vector2 = Vector2(c.x, c.y)
		if c.z * c.w > 2.0:
			BossFightView._ring(ground, at, c.z * c.w, BossFightView.SCARLET, 2.0)
		BossFightView._ring(ground, at, c.z, BossFightView.ORANGE, 2.0)
		BossFightView._ring(ground, at, c.z - 1.0, BossFightView.SCARLET, 2.0)
	for h: HereticSim in arena.heretics:
		if not h.telegraphing():
			continue
		match h.kind:
			HereticSim.CROSSBOW:
				for dir: Vector2 in Arena.shot_dirs(h):
					_aim_line(h, dir)
			HereticSim.ROOT:
				for dir: Vector2 in Arena.spit_dirs(h):
					_aim_line(h, dir)
			HereticSim.FLAGELLANT, HereticSim.HOUND:
				var c: Color = AIM_HOT if _hot(h) else CHARGE
				var length: float = reach(arena, h.pos, h.attack_dir, h.num("charge_px"), true)
				var d: float = CHARGE_START_PX
				while d <= length:
					_dot(h.pos + h.attack_dir * d, c)
					d += CHARGE_DOT_PX


## Playtest night-9: the bolt's line, as far as it goes: over its ground points, moved by BossFightView.line_off.
func _aim_line(h: HereticSim, dir: Vector2) -> void:
	var start: Vector2 = Combat.body_point(h.pos)
	var off: Vector2 = BossFightView.line_off()
	var length: float = reach(arena, start, dir, h.num("bolt_range_px"), false)
	var c: Color = AIM_HOT if _hot(h) else AIM
	for d: float in aim_dots(length, h.state_ticks):
		var at: Vector2 = start + dir * d + off
		ground.draw_line(at - dir * (AIM_TAIL_PX + 1.0), at, Color(AIM_EDGE, 0.5), 2.0)
		for k: int in range(2, AIM_TAIL_PX + 1):
			ground.draw_rect(Rect2((at - dir * k).round(), Vector2.ONE), Color(c, 1.0 - 0.1 * k))
		_dot(at, c)


## How far from who shoots the dots of its line `length` px long are, `ticks` after it began to aim.
static func aim_dots(length: float, ticks: int) -> PackedFloat64Array:
	var out: PackedFloat64Array = []
	var d: float = AIM_START_PX + fposmod(ticks * AIM_RUN_PX, AIM_STEP_PX)
	while d <= length:
		out.append(d)
		d += AIM_STEP_PX
	return out


## A 2 px dot centred on `at` with its dark edge.
func _dot(at: Vector2, c: Color) -> void:
	var p: Vector2 = at.round() - Vector2.ONE
	ground.draw_rect(Rect2(p - Vector2.ONE, Vector2(4, 4)), AIM_EDGE)
	ground.draw_rect(Rect2(p, Vector2(2, 2)), c)


## Whether `h`'s telegraph is in its last AIM_HOT_TICKS (it lets go now).
static func _hot(h: HereticSim) -> bool:
	return h.telegraph() - h.state_ticks <= AIM_HOT_TICKS


## How far (px, at most `length`) from `from` along `dir` a bolt (`walk` false: the first thing that stops a shot, Combat.stops, or the
## light when heretics stay out of it) or a charging body (`walk`: the first place it cannot stand, or its feet in that light) gets, in REACH_STEP_PX
## steps. View only.
static func reach(a: Arena, from: Vector2, dir: Vector2, length: float, walk: bool) -> float:
	var d: float = 0.0
	while d < length:
		var next: float = minf(d + REACH_STEP_PX, length)
		var at: Vector2 = from + dir * next
		var c: Vector2i = Aim.cell_of(at)
		# the free part of a half-filled cell (R93) stops neither
		if (not a.data.in_bounds(c) or Movement.is_blocked(a.data, c) and not Movement.can_stand(a.data, at)) if walk \
				else Combat.stops(a.data, c, from + dir * d, at):
			break
		if not Config.HERETIC_ENTERS_LIGHT and (not Combat.box_outside_light(a.data, a.safe, at) if walk else a.in_light(at)):
			break
		d = next
	return d


## Where on the ground something will hurt a moment from now, or a foe come up (a priest's raising, a root's way): place, radius and how much of the time
## till then is over (R75, playtest dungeon2-9). A flask's fills through the wind-up and the flight.
static func reaches(a: Arena) -> Array[Vector4]:
	var out: Array[Vector4] = []
	for pool: Arena.Fire in a.pools:
		if pool.rising():
			out.append(Vector4(pool.pos.x, pool.pos.y, pool.radius, pool.risen()))
	for f: Arena.Flask in a.bombs:
		var at: Vector2 = f.target + Vector2(0.0, Config.FEET_HEIGHT / 2.0)
		out.append(Vector4(at.x, at.y, HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px"), DeepWarn.until_it_burns(f.origin.distance_to(f.target), 1.0, f.progress())))
	for h: HereticSim in a.heretics:
		if h.swell() > 0.0:
			out.append(Vector4(h.pos.x, h.pos.y, h.num("burst_radius_px"), h.swell()))
		for m: Vector3 in a.trick_marks(h):
			out.append(Vector4(m.x, m.y, m.z, h.trick_fill()))
		if h.kind == HereticSim.FIREBOMB and h.telegraphing() and not h.ring:
			var at: Vector2 = Arena.bomb_spot(h.pos, h.attack_at)
			out.append(Vector4(at.x, at.y, h.num("fire_radius_px"), DeepWarn.until_it_burns(h.pos.distance_to(at), float(h.state_ticks) / maxi(h.telegraph(), 1), 0.0)))
	return out


## How far they are full (WarnFills): under what burns there already, and under every ring.
static func full(a: Arena) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not DeepWarn.tells:
		for c: Vector4 in reaches(a):
			out.append(Vector3(c.x, c.y, c.z * c.w))
	return out


## R83 (dungeon1-1): one small light on each burning patch while it burns.
func _sync_fire_lights() -> void:
	var burning: Dictionary[int, bool] = {}
	for f: Arena.Fire in arena.fires:
		burning[f.id] = true
		if not fire_lights.has(f.id):
			var l: PointLight2D = TorchLight.small(Config.FIRE_FLOOR_LIGHT_RADIUS_PX, Config.FIRE_FLOOR_LIGHT_ENERGY, f.pos.round())
			l.color = Config.HERETIC_FIRE_LIGHT_COLOR
			entities.add_child(l)
			fire_lights[f.id] = l
	_drop_missing(fire_lights, burning)


func _drop_missing(nodes: Dictionary[int, Node2D], seen: Dictionary[int, bool]) -> void:
	for id: int in nodes.keys():
		if not seen.has(id):
			_free(nodes[id])
			nodes.erase(id)


static func _free(n: Node) -> void:
	if n != null and is_instance_valid(n):
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()
