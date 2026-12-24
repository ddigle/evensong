class_name HereticKindsView
extends RefCounted
## 2-3 (● gameplay-design §9 R70; the arena's kinds_on, offline): what the heretic kinds put in the world, drawn for CombatView, with
## either picture set: the crossbow's bolt (fx_bolt along its flight, unshaded: it has no glow mask and flies in the dark), the firebomb's
## flask on its arc (fx_flask) and the burning ground (fx_burn frames on the fire's disc), shaded like the figures and the ground with
## their _emissive glow once more unshaded on top (HereticArt, heretics_f01.json; the boss's fire's way). Drawn in code (PLACEHOLDER, no
## art): the ring where a flask will land (from the wind-up on), the crossbow's aim line and the flagellant's charge arrow while they
## telegraph, unshaded. The bolts and the flasks are y-sorted with the figures (entities); the rest lies on the ground layer under them.
## The sounds are view-only (Sfx): a bolt let go, a flask thrown, a charge, a priest's cast, a spit (the warnings and what lands: SfxEars).
## R75 (● §9, the second dungeon's corrupted). The new set: a corruption pool is one whole picture as wide as it hurts (fx "pool", an elite's
## "pool_big"), its rim and bubbles glowing; the roots' spits fx "spit", a splash (fx "spit_hit") where one ends. The old set's are code-drawn
## PLACEHOLDERS (a stain with a dotted rim: POOL_*, a blob). Both, in code: the hound's lunge arrow (the flagellant's), the bloated one's burst
## ring while it swells, alive or dead, and the root's aim lines (an elite's one per spit).
## 2-4a: a session's client draws its mirror arena with it (NetCombat fills it, synced every frame, not every tick): the same pictures and
## sounds. Its clock is the arena's (Arena.now); what was already there when a newcomer first sees it makes no sound (LATE_TICKS).

## IMPL: the ring's dot spacing (px).
const RING_DOT_PX: float = 4.0
## Playtest night-9 (● §9: the counters need a line to read). PROVISIONAL (by eye): the aim line and the charge arrow run as far as the bolt or
## the charge would (its kind's bolt_range_px / charge_px, stopped by the first tile that stops it, the bolt by the light too): 2 px dots
## every *_DOT_PX with a dark 1 px edge, turning AIM_HOT in the telegraph's last AIM_HOT_TICKS. The charge's dots start CHARGE_START_PX out.
const AIM_DOT_PX: float = 6.0
const CHARGE_DOT_PX: float = 6.0
const CHARGE_START_PX: float = 10.0
const AIM_HOT_TICKS: int = 12
const REACH_STEP_PX: float = 2.0
const AIM: Color = Color8(0xc8, 0x32, 0x1f, 0xe8)        # scarlet (the heretics' warnings: the boss's cleave)
const CHARGE: Color = Color8(0xc8, 0x32, 0x1f, 0xf0)
const AIM_HOT: Color = Color8(0xff, 0x7a, 0x1a)         # demon orange: it lets go now
const AIM_EDGE: Color = Color8(0x19, 0x10, 0x0f, 0xb0)   # the figures' outline
const RING: Color = Color8(0xff, 0x7a, 0x1a, 0xd0)       # demon orange
## IMPL: the burning ground is fx_burn frames at its middle and on a ring BURN_RING_SHARE of its radius out (flattened
## like the rings), each a frame apart.
## R75 PLACEHOLDER: a pool's stain (rows of 2 px blocks, ragged), its bubbles and its rim; the spit's blob.
const POOL: Color = Color8(0x3a, 0x12, 0x12, 0xd8)
const POOL_BUBBLE: Color = Color8(0xa3, 0x2c, 0x1e, 0xf0)
const POOL_RIM: Color = Color8(0xc8, 0x32, 0x1f, 0xb0)
const POOL_BUBBLES: int = 7
const POOL_BUBBLE_TICKS: int = 24
## IMPL (R77: a scatter's five pools end on one tick): a pool's picture fades to this alpha over its last ticks (it hurts until it is gone).
const POOL_FADE_TICKS: int = 45
const POOL_FADE_ALPHA: float = 0.4
const SPIT_RADIUS_PX: int = 2
## Playtest dungeon2-9. PROVISIONAL (by eye): the bloated one's burst warning filled as it swells (the saint's slam's fill, SaintView.FILL),
## its full reach in 2 px scarlet-on-orange dots. A pool a corrupted body stands in (a bloated one, olive on the green pool; a root, also the
## one rising out of it at the saint's call, before it is up) darkens to OCCUPIED_POOL, its glow to OCCUPIED_GLOW_ALPHA, OCCUPIED_STEP a sync
## (no flicker as one walks through), so the body reads on it.
const BURST_FILL: Color = Color(BossFightView.BLOOD, 0.35)
const OCCUPIED_POOL: Color = Color(0.5, 0.45, 0.5)
const OCCUPIED_GLOW_ALPHA: float = 0.35
const OCCUPIED_STEP: float = 0.125
const OCCUPIED_SHARE: float = 0.8
const BURN_RING: int = 6
const BURN_RING_SHARE: float = 0.6
## R84 (night-5, 사람이 정함: the fire's rule stays, step out of it): a fire the local player's feet stand in gets its reach drawn as a bright
## ring (the saint's slam warning's orange on scarlet), so the stagger reads as "move". Main sets watch_feet every tick (INF: nobody to watch).
static var watch_feet: Vector2 = Vector2.INF
## IMPL (2-4a): a thing first seen this many ticks after it was made is an old one (a map entry's snapshot), silent: more than a late event's delay.
const LATE_TICKS: int = 30

var arena: Arena
var entities: Node2D
var ground: Node2D
## The burning ground's pictures under their glow (shaded, the ground's light).
var ground_lit: Node2D
var bolts: Dictionary[int, Node2D] = {}
var bombs: Dictionary[int, Node2D] = {}
var spits: Dictionary[int, Node2D] = {}
## R83 (dungeon1-1): a small light on each burning patch of ground (by the fire's id: TorchLight.small).
var fire_lights: Dictionary[int, Node2D] = {}
## R75: the splashes showing where spits ended -> the `_clock` they started at.
var splashes: Dictionary[Node2D, int] = {}
var _drawn_any: bool = false
## perf [4]: what the burning ground, the pools and the bombs' rings showed at the last redraw (_ground_key).
var _drawn_key: Array = []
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
	ground = Node2D.new()
	ground.name = &"HereticKindsGround"
	ground.material = FixtureView.unshaded_material()
	ground.light_mask = Config.LIGHT_LAYER_ACTORS
	ground.draw.connect(_draw_ground)
	p_ground.add_child(ground)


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
	if ground_lit != null and is_instance_valid(ground_lit):
		_free(ground_lit)
	ground_lit = null


func sync() -> void:
	if arena == null:
		return
	_clock = arena.now if arena.now > 0 else _clock + 1
	if ground != null and ground.is_visible_in_tree():
		_shown = weakref(self)
	var seen: Dictionary[int, bool] = {}
	for b: BossFight.Bolt in arena.bolts:
		seen[b.id] = true
		var n: Node2D = bolts.get(b.id, null)
		if n == null:
			n = _sprite("HereticBolt_%d" % b.id, "bolt")
			var sp: Sprite2D = n.get_node(^"Sprite") as Sprite2D
			sp.rotation = b.dir.angle()
			sp.position = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
			bolts[b.id] = n
			_sound(&"crossbow", "bolt%d" % b.id, b.origin, b.born)
		n.position = b.pos.round()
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
			_sound(&"bomb_throw", "bomb%d" % f.id, f.origin, f.born)
		m.position = f.pos.round()
		var bottle: Sprite2D = m.get_node(^"Sprite") as Sprite2D
		var arc: Vector2 = Vector2(CombatView.flask_offset(f.progress()) + Vector2i(8, 8))
		bottle.position = arc
		bottle.region_rect = Rect2(HereticArt.fx_rect("flask", now_ticks(f.born)))
		var lit: Sprite2D = m.get_node_or_null(^"Glow") as Sprite2D
		if lit != null:
			lit.position = arc
			lit.region_rect = bottle.region_rect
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
	var any: bool = false
	for h: HereticSim in arena.heretics:
		any = any or h.telegraphing() and h.kind != HereticSim.KNIFE or h.burst_in > 0
	var key: Array = _ground_key()  # perf [4]: the fires, pools and bombs redraw only when what they show changes
	if any or _drawn_any or key != _drawn_key:
		ground.queue_redraw()
		ground_lit.queue_redraw()
	_drawn_any = any
	_drawn_key = key
	var stale: Array[String] = []
	for k: String in _heard:
		if not _heard[k]:
			stale.append(k)
	for k: String in stale:
		_heard.erase(k)
	for k: String in _heard:
		_heard[k] = false


## perf [4]: everything _draw_ground and _draw_ground_lit read of the fires, pools and bombs (the heretics' warnings and swelling redraw every
## sync while they last): a fire's place, size and burn frame (its ring's frames are a frame apart, HereticArt.FX_FRAME_TICKS), a pool's place,
## size, picture frame, the PLACEHOLDER's bubbles, its fading (POOL_FADE_TICKS) and darkening, a bomb's landing ring.
func _ground_key() -> Array:
	var key: Array = [ArtStyle.fable]
	for f: Arena.Fire in arena.fires:
		key.append_array([f.id, f.pos, f.radius, f.age / HereticArt.FX_FRAME_TICKS, _under_feet(f)])
	key.append(-1)
	for pool: Arena.Fire in arena.pools:
		key.append_array([pool.id, pool.pos, pool.radius, pool.age / HereticArt.FX_FRAME_TICKS, pool.age / POOL_BUBBLE_TICKS,
			clampi(pool.ticks - pool.age, 0, POOL_FADE_TICKS), pool_dim.get(pool.id, 0.0)])
	key.append(-1)
	for b: Arena.Flask in arena.bombs:
		key.append_array([b.id, b.target])
	return key


## R75: the manifest's row of the corrupted's effect `fx` with the new set ({}: draw the PLACEHOLDER).
static func corrupted_fx(fx: String) -> Dictionary:
	return HereticArt.fx_row(fx) if ArtStyle.fable else {}


## R75: the pool picture drawn nearest to `radius`.
static func pool_fx(radius: float) -> String:
	var near: float = absf(HereticArt.num(HereticArt.fx_row("pool"), "radius") - radius)
	return "pool" if near <= absf(HereticArt.num(HereticArt.fx_row("pool_big"), "radius") - radius) else "pool_big"


## R75: the roots' spits (fx "spit", or the old set's PLACEHOLDER blob), and the splash where one ended (not one gone with its emptied map).
## Review (12-12): none while the figures are hidden (CombatView's catch-up of a map coming back: what ended out of sight is not played late).
func _sync_spits() -> void:
	var unseen: bool = entities != null and entities.is_inside_tree() and not entities.is_visible_in_tree()
	var seen: Dictionary[int, bool] = {}
	for b: BossFight.Bolt in arena.spits:
		seen[b.id] = true
		var n: Node2D = spits.get(b.id, null)
		if n == null:
			if corrupted_fx("spit").is_empty():
				n = Node2D.new()
				n.name = StringName("RootSpit_%d" % b.id)
				n.material = FixtureView.unshaded_material()
				var blob: Node2D = n
				n.draw.connect(func() -> void:
					var at: Vector2 = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
					blob.draw_circle(at, SPIT_RADIUS_PX + 1, POOL)
					blob.draw_rect(Rect2(at - Vector2.ONE, Vector2(2, 2)), POOL_BUBBLE))
				entities.add_child(n)
			else:
				n = _sprite("RootSpit_%d" % b.id, "spit")
				for part: Node in n.get_children():
					(part as Sprite2D).rotation = b.dir.angle()
					(part as Sprite2D).position = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
					(part as Sprite2D).offset = _fx_offset("spit")
			n.set_meta(&"spit", b)
			spits[b.id] = n
			_sound(&"spit", "spit%d" % b.id, b.origin, b.born)
		n.position = b.pos.round()
		for part: Node in n.get_children():
			(part as Sprite2D).region_rect = Rect2(HereticArt.fx_rect("spit", now_ticks(b.born)))
	for id: int in spits:
		var ended: BossFight.Bolt = spits[id].get_meta(&"spit")
		if not seen.has(id) and ended.done and not unseen and not corrupted_fx("spit_hit").is_empty():
			var s: Node2D = _sprite("SpitHit_%d" % id, "spit_hit")
			s.position = ended.pos.round()
			(s.get_node(^"Sprite") as Sprite2D).position = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
			(s.get_node(^"Sprite") as Sprite2D).offset = _fx_offset("spit_hit")
			splashes[s] = _clock
	_drop_missing(spits, seen)
	for s: Node2D in splashes.keys():
		var frame: Rect2i = HereticArt.fx_once_rect("spit_hit", _clock - splashes[s])
		if frame.has_area() and not unseen:
			(s.get_node(^"Sprite") as Sprite2D).region_rect = Rect2(frame)
		else:
			splashes.erase(s)
			_free(s)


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


## The burning ground's pictures, shaded.
func _draw_ground_lit() -> void:
	for fire: Arena.Fire in arena.fires:
		_draw_burn(ground_lit, fire, HereticArt.texture(HereticArt.text(HereticArt.fx_row("burn"), "file")))
	for pool: Arena.Fire in arena.pools:
		if corrupted_fx("pool").is_empty():
			_draw_pool(ground_lit, pool)
		else:
			_draw_pool_art(ground_lit, pool, false)


## R75: a pool's picture on `node` (`glowing`: its glowing pixels only), scaled only when its radius is off the drawn one (SkillVfx's slack).
func _draw_pool_art(node: Node2D, pool: Arena.Fire, glowing: bool) -> void:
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


## R84: whether the watched feet (watch_feet) stand in `fire`.
static func _under_feet(fire: Arena.Fire) -> bool:
	return watch_feet != Vector2.INF and watch_feet.distance_to(fire.pos) <= fire.radius


## Playtest night-5: whether feet at `feet` stand in a fire or a pool on the map shown (the arena's own reach: within the radius).
static func burning_at(feet: Vector2) -> bool:
	var ref: Object = _shown.get_ref() if _shown != null else null
	var v: HereticKindsView = ref as HereticKindsView
	if v == null or v.arena == null or v.ground == null or not is_instance_valid(v.ground) or not v.ground.is_visible_in_tree():
		return false
	for f: Arena.Fire in v.arena.fires + v.arena.pools:
		if feet.distance_to(f.pos) <= f.radius:
			return true
	return false


## Playtest dungeon2-9: a living bloated one or root has its feet in `pool` (a root rising at the saint's call is there before it is up).
static func occupied(a: Arena, pool: Arena.Fire) -> bool:
	for h: HereticSim in a.heretics:
		if (h.kind == HereticSim.ROOT or h.kind == HereticSim.BLOATED) and h.alive() \
				and h.pos.distance_to(pool.pos) <= pool.radius * OCCUPIED_SHARE:
			return true
	return false


## One sync of the pools' darkening (pool_dim, 0..1 by pool id).
func _step_pool_dim() -> void:
	var now: Dictionary[int, float] = {}
	for pool: Arena.Fire in arena.pools:
		var was: float = pool_dim.get(pool.id, 0.0)
		now[pool.id] = move_toward(was, 1.0 if occupied(arena, pool) else 0.0, OCCUPIED_STEP)
	pool_dim = now


## R75 PLACEHOLDER: a pool's stain: an ellipse (the rings' 0.6) of 2 px blocks with a ragged edge.
func _draw_pool(node: Node2D, pool: Arena.Fire) -> void:
	var r: int = roundi(pool.radius)
	for y: int in range(-r, r, 2):
		for x: int in range(-r, r, 2):
			var edge: float = Vector2(x + 1, y + 1).length() / pool.radius
			if edge < 0.82 + 0.18 * WangTable.hash01(x + pool.id * 7, y):
				node.draw_rect(Rect2((pool.pos + Vector2(x, y * 0.6)).round(), Vector2(2, 2)), POOL)


## The burn frames of `fire` on `node` from texture `tex` (BURN_RING + 1 of them, a frame apart).
func _draw_burn(node: Node2D, fire: Arena.Fire, tex: Texture2D) -> void:
	if tex == null:
		return
	for i: int in BURN_RING + 1:
		var at: Vector2 = fire.pos
		if i > 0:
			at += Vector2(fire.radius * BURN_RING_SHARE, 0.0).rotated(TAU * i / BURN_RING) * Vector2(1.0, 0.6)
		var src: Rect2 = Rect2(HereticArt.fx_rect("burn", fire.age + i * HereticArt.FX_FRAME_TICKS))
		node.draw_texture_rect_region(tex, Rect2((at - src.size / 2.0).round(), src.size), src)


func _draw_ground() -> void:
	var burn: Dictionary = HereticArt.fx_row("burn")
	var burn_glow: Texture2D = HereticArt.glow(HereticArt.text(burn, "file"), HereticArt.text(burn, "emissive"))
	for fire: Arena.Fire in arena.fires:
		_draw_burn(ground, fire, burn_glow)
		if _under_feet(fire):
			BossFightView._ring(ground, fire.pos, fire.radius, BossFightView.ORANGE, 2.0)  # R84: step out
			BossFightView._ring(ground, fire.pos, fire.radius - 1.0, BossFightView.SCARLET, 2.0)
	for pool: Arena.Fire in arena.pools:  # R75
		if not corrupted_fx("pool").is_empty():
			_draw_pool_art(ground, pool, true)
			continue
		_dot_ring(pool.pos, pool.radius, POOL_RIM)  # how far it hurts
		for i: int in POOL_BUBBLES:
			var t: int = pool.age / POOL_BUBBLE_TICKS + i * 5
			var at: Vector2 = Vector2(pool.radius * 0.8 * WangTable.hash01(t, i + pool.id), 0.0).rotated(TAU * WangTable.hash01(i, t))
			ground.draw_rect(Rect2((pool.pos + at * Vector2(1.0, 0.6)).round(), Vector2(2, 2) if i % 2 == 0 else Vector2.ONE), POOL_BUBBLE)
	for f: Arena.Flask in arena.bombs:
		_dot_ring(f.target + Vector2(0.0, Config.FEET_HEIGHT / 2.0), HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px"), RING)
	for h: HereticSim in arena.heretics:
		if h.swell() > 0.0:  # R75: how far it will reach, filling up as it swells (playtest dungeon2-9: filled, the saint's slam's way)
			var r: float = h.num("burst_radius_px")
			ground.draw_circle(h.pos, r * h.swell(), BURST_FILL)
			BossFightView._ring(ground, h.pos, r, BossFightView.ORANGE, 2.0)
			BossFightView._ring(ground, h.pos, r - 1.0, BossFightView.SCARLET, 2.0)
		if not h.telegraphing():
			continue
		match h.kind:
			HereticSim.CROSSBOW:
				_aim_line(h, h.attack_dir)
			HereticSim.ROOT:
				var n: int = maxi(h.num_i("elite_shots"), 1) if h.elite else 1
				for i: int in n:
					_aim_line(h, h.attack_dir.rotated(deg_to_rad(h.num("elite_spread_deg")) * (i - (n - 1) / 2.0)))
			HereticSim.FIREBOMB:
				_dot_ring(h.attack_at, h.num("fire_radius_px"), RING)
			HereticSim.FLAGELLANT, HereticSim.HOUND:
				var c: Color = AIM_HOT if _hot(h) else CHARGE
				var length: float = reach(arena, h.pos, h.attack_dir, h.num("charge_px"), true)
				var d: float = CHARGE_START_PX
				while d <= length:
					_dot(h.pos + h.attack_dir * d, c)
					d += CHARGE_DOT_PX


## Playtest night-9: the bolt's line, drawn where the bolt flies (its ground point from the body point, lifted like a shot) as far as it goes.
func _aim_line(h: HereticSim, dir: Vector2) -> void:
	var start: Vector2 = Combat.body_point(h.pos)
	var lift: Vector2 = Vector2(0.0, Config.SHOT_DRAW_LIFT_PX)
	var length: float = reach(arena, start, dir, h.num("bolt_range_px"), false)
	var c: Color = AIM_HOT if _hot(h) else AIM
	var d: float = AIM_DOT_PX * 2.0
	while d <= length:
		_dot(start + dir * d - lift, c)
		d += AIM_DOT_PX


## A 2 px dot centred on `at` with its dark edge.
func _dot(at: Vector2, c: Color) -> void:
	var p: Vector2 = at.round() - Vector2.ONE
	ground.draw_rect(Rect2(p - Vector2.ONE, Vector2(4, 4)), AIM_EDGE)
	ground.draw_rect(Rect2(p, Vector2(2, 2)), c)


## Whether `h`'s telegraph is in its last AIM_HOT_TICKS (it lets go now).
static func _hot(h: HereticSim) -> bool:
	return h.telegraph() - h.state_ticks <= AIM_HOT_TICKS


## How far (px, at most `length`) from `from` along `dir` a bolt (`walk` false: the first thing that stops a shot, Combat.stops, or the
## light when heretics stay out of it) or a charging body (`walk`: the first place it cannot stand) gets, in REACH_STEP_PX steps. View only.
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
		if not walk and not Config.HERETIC_ENTERS_LIGHT and a.in_light(at):
			break
		d = next
	return d


func _dot_ring(at: Vector2, radius: float, c: Color) -> void:
	for p: Vector2 in ring_dots(at, radius):
		ground.draw_rect(Rect2(p.round(), Vector2.ONE), c)


## A true circle: it tells how far feet are hurt (Arena's fires and pools measure so).
static func ring_dots(at: Vector2, radius: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var n: int = maxi(ceili(TAU * radius / RING_DOT_PX), 8)
	for i: int in n:
		out.append(at + Vector2(radius, 0.0).rotated(TAU * i / n))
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
