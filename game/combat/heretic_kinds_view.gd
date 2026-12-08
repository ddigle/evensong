class_name HereticKindsView
extends RefCounted
## 2-3 (● gameplay-design §9 R70; the arena's kinds_on, offline): what the heretic kinds put in the world, drawn for CombatView. All
## PLACEHOLDER, drawn in code until the kinds' fx sheets come (art/fable-heretics: fx_*_f01.png): the crossbow's bolt (the arrow's picture
## in the bolt colours, along its flight), the firebomb's flask on its arc (a small demon-orange bottle) and the ring where it will land
## (from the wind-up on), the burning ground (flickering demon-orange dots on the ground), the crossbow's aim line and the flagellant's
## charge arrow while they telegraph. The bolts and the flasks are y-sorted with the figures (entities); the rest lies on the ground
## layer under them. Everything is unshaded (it reads at night like the boss's fire). The sounds are view-only (Sfx, the Kenney CC0
## ones): a bolt let go, a flask thrown, a charge, a priest's cast.

## The bolt (ItemIcons palette, the arrow's shape: point east, rotated along the flight).
const BOLT_MAP: Array = ["d.kkkkkkmh", "ddkkkkkkhm", "d.kkkkkkmh"]
## The firebomb's flask (7x8, its top-left FLASK_OFFSET from the arc point).
const FLASK_MAP: Array = ["..kk...", "..ss...", ".kFFk..", "kFfFFk.", "kFFfFk.", "kfFFFk.", ".kffk..", "......."]
const FLASK_OFFSET: Vector2i = Vector2i(-3, -4)
## IMPL: the aim line's length and dot spacing (px), the charge arrow's dots, the ring's dot spacing, the fire's flicker.
const AIM_LINE_PX: float = 56.0
const AIM_DOT_PX: float = 4.0
const CHARGE_DOTS: int = 4
const CHARGE_DOT_PX: float = 6.0
const RING_DOT_PX: float = 4.0
const FIRE_FRAME_TICKS: int = 6
const FIRE_DOTS: int = 14
const AIM: Color = Color8(0xc8, 0x32, 0x1f, 0xd0)        # scarlet (the heretics' warnings: the boss's cleave)
const CHARGE: Color = Color8(0xc8, 0x32, 0x1f, 0xe0)
const RING: Color = Color8(0xff, 0x7a, 0x1a, 0xd0)       # demon orange
const FIRE: Array[Color] = [Color8(0xff, 0x7a, 0x1a), Color8(0xc8, 0x32, 0x1f), Color8(0xf4, 0xc9, 0x5d)]
const FIRE_GLOW: Color = Color8(0xc8, 0x32, 0x1f, 0x50)

var arena: Arena
var entities: Node2D
var ground: Node2D
var bolts: Dictionary[int, Node2D] = {}
var bombs: Dictionary[int, Node2D] = {}
var _drawn_any: bool = false
## Sounds: what was seen last sync (a bolt / flask / charge / cast new since then plays once).
var _heard: Dictionary[String, bool] = {}
var _clock: int = 0

## The two pictures (made once per view: a static cache on a RefCounted script outlives the scene tree at exit).
var _bolt_tex: ImageTexture = null
var _flask_tex: ImageTexture = null


func setup(p_arena: Arena, p_entities: Node2D, p_ground: Node2D) -> void:
	arena = p_arena
	entities = p_entities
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
	bolts.clear()
	bombs.clear()
	if ground != null and is_instance_valid(ground):
		_free(ground)
	ground = null


func bolt_texture() -> ImageTexture:
	if _bolt_tex == null:
		_bolt_tex = ImageTexture.create_from_image(CombatView._image(BOLT_MAP))
	return _bolt_tex


func flask_texture() -> ImageTexture:
	if _flask_tex == null:
		_flask_tex = ImageTexture.create_from_image(CombatView._image(FLASK_MAP))
	return _flask_tex


func sync() -> void:
	if arena == null:
		return
	_clock += 1
	var seen: Dictionary[int, bool] = {}
	for b: BossFight.Bolt in arena.bolts:
		seen[b.id] = true
		var n: Node2D = bolts.get(b.id, null)
		if n == null:
			n = _sprite("HereticBolt_%d" % b.id, bolt_texture(), true)
			var sp: Sprite2D = n.get_node(^"Sprite") as Sprite2D
			sp.rotation = b.dir.angle()
			sp.position = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
			bolts[b.id] = n
			_sound(&"bow", "bolt%d" % b.id, b.origin)
		n.position = b.pos.round()
	_drop_missing(bolts, seen)
	var flying: Dictionary[int, bool] = {}
	for f: Arena.Flask in arena.bombs:
		flying[f.id] = true
		var m: Node2D = bombs.get(f.id, null)
		if m == null:
			m = _sprite("HereticFlask_%d" % f.id, flask_texture(), false)
			bombs[f.id] = m
			_sound(&"throw", "bomb%d" % f.id, f.origin)
		m.position = f.pos.round()
		var bottle: Sprite2D = m.get_node(^"Sprite") as Sprite2D
		bottle.position = Vector2(CombatView.flask_offset(f.progress()) + Vector2i(8, 8) + FLASK_OFFSET)
	_drop_missing(bombs, flying)
	for h: HereticSim in arena.heretics:
		if h.state != HereticSim.State.ATTACK or not h.alive():
			continue
		var key: String = "atk%d" % h.id
		if h.charging():
			_sound(&"dash", key + "c%d" % h.extra_left, h.pos)
		elif h.kind == HereticSim.PRIEST and h.state_ticks >= h.telegraph():
			_sound(&"magic", key, h.pos)
	var any: bool = not arena.fires.is_empty() or not arena.bombs.is_empty()
	for h: HereticSim in arena.heretics:
		any = any or h.telegraphing() and h.kind != HereticSim.KNIFE
	if any or _drawn_any:
		ground.queue_redraw()
	_drawn_any = any
	var stale: Array[String] = []
	for k: String in _heard:
		if not _heard[k]:
			stale.append(k)
	for k: String in stale:
		_heard.erase(k)
	for k: String in _heard:
		_heard[k] = false


## Plays `event` the first sync thing `key` is seen (and remembers it while it is seen).
func _sound(event: StringName, key: String, at: Vector2) -> void:
	if not _heard.has(key) and entities != null and entities.is_visible_in_tree():
		Sfx.play(event, at)
	_heard[key] = true


func _draw_ground() -> void:
	for fire: Arena.Fire in arena.fires:
		_draw_fire(fire)
	for f: Arena.Flask in arena.bombs:
		_dot_ring(f.target + Vector2(0.0, Config.FEET_HEIGHT / 2.0), HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px"), RING)
	for h: HereticSim in arena.heretics:
		if not h.telegraphing():
			continue
		match h.kind:
			HereticSim.CROSSBOW:
				var from: Vector2 = Combat.body_point(h.pos) - Vector2(0.0, Config.SHOT_DRAW_LIFT_PX)
				var d: float = AIM_DOT_PX * 2.0
				while d <= AIM_LINE_PX:
					ground.draw_rect(Rect2((from + h.attack_dir * d).round(), Vector2.ONE), AIM)
					d += AIM_DOT_PX
			HereticSim.FIREBOMB:
				_dot_ring(h.attack_at, h.num("fire_radius_px"), RING)
			HereticSim.FLAGELLANT:
				for i: int in CHARGE_DOTS:
					var at: Vector2 = h.pos + h.attack_dir * (10.0 + CHARGE_DOT_PX * i)
					ground.draw_rect(Rect2(at.round() - Vector2.ONE, Vector2(2, 2)), CHARGE)


func _draw_fire(fire: Arena.Fire) -> void:
	ground.draw_circle(fire.pos, fire.radius, FIRE_GLOW)
	var frame: int = fire.age / FIRE_FRAME_TICKS
	for i: int in FIRE_DOTS:
		var a: float = i * CombatView.GOLDEN_ANGLE + frame * 0.7
		var r: float = fire.radius * sqrt(float((i * 7 + frame * 3) % FIRE_DOTS) / FIRE_DOTS)
		var at: Vector2 = (fire.pos + Vector2(r, 0.0).rotated(a) * Vector2(1.0, 0.6)).round()
		var c: Color = FIRE[(i + frame) % FIRE.size()]
		ground.draw_rect(Rect2(at - Vector2(0, 1), Vector2(1, 2)), c)


func _dot_ring(at: Vector2, radius: float, c: Color) -> void:
	var n: int = maxi(ceili(TAU * radius / RING_DOT_PX), 8)
	for i: int in n:
		var p: Vector2 = at + Vector2(radius, 0.0).rotated(TAU * i / n) * Vector2(1.0, 0.6)
		ground.draw_rect(Rect2(p.round(), Vector2.ONE), c)


func _sprite(node_name: String, tex: Texture2D, centered: bool) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = StringName(node_name)
	var sp: Sprite2D = Sprite2D.new()
	sp.name = &"Sprite"
	sp.texture = tex
	sp.centered = centered
	sp.material = FixtureView.unshaded_material()
	sp.light_mask = Config.LIGHT_LAYER_ACTORS
	n.add_child(sp)
	entities.add_child(n)
	return n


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
