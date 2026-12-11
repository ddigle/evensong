class_name BossFightView
extends Node
## M12a: draws the boss fight (combat/boss_fight.gd) of one map: the boss (combat/boss_view.gd), the cracked pillars (world/pillar_art.gd: a
## node per pillar in the y-sorted entities, its state's picture on the world light, the hit flash, the refused mark over it), and in
## code (PLACEHOLDERS, unshaded so they read in the dark dungeon, colours of brief §4: the demon row for the boss's fire, the base row's
## dust) on a ground layer under every figure: the cleave's wedge (its edge, the two sides and a fill coming out over the telegraph), the
## volley's aim lines (dots marching out along each bolt's way), the burning ground's warning circles (a ring and an inner ring growing to
## it) and their eruption (a ring of flame), a breaking pillar's dust ring over its fall circle (an inner ring closing in), the dust a
## landed debris raises, the rubble left round a broken pillar; above every figure: the fire bolts (a ball with a tail, drawn
## Config.SHOT_DRAW_LIFT_PX up like a shot) and the pebbles coming down on a breaking pillar's circle. CombatView owns it (sync after every
## step). 2-3 (● R77): the corrupted saint's fight goes through it too: its figure and its attacks are SaintView's, its pillar's picture SaintArt's
## when there is one (its broken look has its own rubble), its circles the burning ground's warning.
## With the new set (ArtStyle.fable) the leader's fire, the falling stones and his pillars are LeaderArt's strips, and his warnings fill up until they
## hit, as the saint's do; a bolt that is gone bursts where it was (bursts: the view's own, a session's mirror shows the same), one that nothing
## stopped (Bolt.stopped_by) only goes out.

## IMPL colours (brief §4).
const ORANGE: Color = Color8(0xff, 0x7a, 0x1a)
const SCARLET: Color = Color8(0xc8, 0x32, 0x1f)
const BLOOD: Color = Color8(0x8f, 0x1a, 0x1a)
const CLOTTED: Color = Color8(0x5c, 0x10, 0x10)
const DUST: Color = Color8(0xa6, 0x97, 0x82)
const DUST_DARK: Color = Color8(0x6b, 0x5e, 0x4f)
const ASH: Color = Color8(0x1a, 0x17, 0x14)
## IMPL: a fire bolt's tail, nearest first.
const TAIL: Array[Color] = [SCARLET, BLOOD, CLOTTED]
## IMPL: dots along a ring or a line one per this many px; a burning circle's flames (dots per ring); how high the pebbles start over a
## breaking pillar's circle (px) and where they fall (offsets from its middle, fixed); the rubble round a broken pillar ([offset from the
## tile's bottom middle, size, colour index: 0 light stone, 1 stone, 2 dark]); the pillar's refused mark's height over its feet.
const DOT_PX: float = 4.0
## M12b (IMPL): the dots of a breaking pillar's fall ring, one per this many px.
const DUST_RING_STEP_PX: float = 2.0
## Playtest dungeon2-5: in the new set the whole fall circle is filled from the warning's first tick (the filling share on top grows toward
## the fall), so the miner sees where the stones come down as he sees the bosses' filled telegraphs. PROVISIONAL: a veil of the light dust
## (unshaded like the ring, so it shows on the dark floor too; a dark veil showed only where a torch lights the floor).
const FALL_VEIL: Color = Color(DUST, 0.3)
const PEBBLE_HEIGHT_PX: float = 44.0
const PEBBLES: Array[Vector2i] = [Vector2i(-14, -6), Vector2i(9, -12), Vector2i(-4, 10), Vector2i(17, 4), Vector2i(-19, 8), Vector2i(2, -20),
	Vector2i(12, 15), Vector2i(-10, -16)]
const RUBBLE: Array[Array] = [
	[Vector2i(-13, -2), Vector2i(4, 3), 1], [Vector2i(10, -1), Vector2i(5, 3), 0], [Vector2i(-6, 3), Vector2i(3, 2), 2],
	[Vector2i(15, 4), Vector2i(3, 2), 1], [Vector2i(-18, 5), Vector2i(2, 2), 0], [Vector2i(4, 6), Vector2i(4, 2), 1],
	[Vector2i(-2, -6), Vector2i(3, 2), 0], [Vector2i(19, -4), Vector2i(2, 2), 2], [Vector2i(-11, 8), Vector2i(2, 1), 0],
]
const RUBBLE_COLOURS: Array[Color] = [Color8(0xb6, 0xaa, 0x9d), Color8(0x94, 0x82, 0x6f), Color8(0x6a, 0x5d, 0x4e)]
const PILLAR_MARK_Y: int = -22
## IMPL (audit 2): how far above its tile's bottom edge a pillar's node sorts (its picture stays put): a bag, a torch, a drop or a station's bottom
## row lying on that tile sorts on the edge and draws in front of it in any tree order (a reset stands a pillar again over what lay on its
## rubble; a load builds the fixtures first). Nobody stands on its tile, so the order with the figures is as before. creature_view's
## CORPSE_SORT_PX is the same kind of tie.
const PILLAR_SORT_PX: int = 1
## PROVISIONAL (quality 12-11, by eye): how far round the boss's box a player's middle still counts as behind it (someone_behind; its arms and
## robe reach a little past the hit box).
const BEHIND_GROW_PX: float = 4.0


## The new set: where a bolt that is gone was, the syncs since, and whether it only goes out (nothing stopped it: its range was over, or he died).
class Burst:
	extends RefCounted
	var pos: Vector2 = Vector2.ZERO
	var age: int = 0
	var out: bool = false


var fight: BossFight
var entities: Node2D
var boss: BossView
var pillar_nodes: Array[Node2D] = []
## 2-3: the roots bursting out of the saint's pools (SaintView.rise_sprite), by Flash id.
var rises: Dictionary[int, Node2D] = {}
var ground: Node2D
var above: Node2D
## What is drawn (tests read it): the pillars' looks.
var looks: PackedInt32Array = PackedInt32Array()
## The new set: the syncs so far (the loops' clock), where each bolt was first seen, the bolts of the last sync, and the bursts of those that are gone.
var ticks: int = 0
var bolts_from: Dictionary[int, Vector2] = {}
var bolts_at: Dictionary[int, BossFight.Bolt] = {}
var bursts: Array[Burst] = []
## perf [4]: the layers are redrawn only while something on them moves, once after, and when a pillar's look changes (the rubble); what the
## last sync asked for (tests read the counts).
var _ground_moving: bool = false
var _above_moving: bool = false
var ground_redraws: int = 0
var above_redraws: int = 0
## perf [4]: the volley's lanes: the bolts' start and ways they were walked for, and per way the cells it crosses (Combat.cells_on_line).
var _lane_from: Vector2 = Vector2.INF
var _lane_dirs: Array[Vector2] = []
var _lane_cells: Array[Array] = []


func setup(p_fight: BossFight, p_entities: Node2D) -> void:
	clear()
	fight = p_fight
	entities = p_entities
	if fight == null or fight.sim == null:
		return
	if fight.saint():
		SaintArt.warm()  # 2-3
	if LeaderArt.on():
		LeaderArt.warm()
	BossView.warm()  # the glow textures and flame points now, not on the boss's first frame (README "M12 보스 그림")
	for k: int in 4:
		PillarArt.texture(k)
		PillarArt.glint_texture(k)
	ground = Node2D.new()
	ground.name = &"BossGround"
	ground.material = FixtureView.unshaded_material()
	ground.draw.connect(_draw_ground)
	var parent: Node = entities.get_parent()
	if parent != null:
		parent.add_child(ground)
		parent.move_child(ground, entities.get_index())
	else:
		entities.add_child(ground)
	above = Node2D.new()
	above.name = &"BossAbove"
	above.material = FixtureView.unshaded_material()
	above.z_index = 1
	above.draw.connect(_draw_above)
	if parent != null:
		parent.add_child(above)
	else:
		entities.add_child(above)
	boss = SaintView.new() if fight.saint() else BossView.new()
	entities.add_child(boss)
	for i: int in fight.pillars.size():
		var p: BossFight.Pillar = fight.pillars[i]
		var n: Node2D = Node2D.new()
		n.name = StringName("Pillar_%d" % i)
		n.position = Vector2(p.tile.x * Config.TILE + Config.TILE / 2, (p.tile.y + 1) * Config.TILE - PILLAR_SORT_PX)
		var s: Sprite2D = Sprite2D.new()
		s.name = &"Sprite"
		s.centered = false
		s.light_mask = Config.LIGHT_LAYER_WORLD
		s.position = Vector2(PillarArt.origin(p.tile)) - n.position
		n.add_child(s)
		var g: Sprite2D = Sprite2D.new()  # M12c-fix: the crack glints, unshaded (PillarArt.GLINT_ALPHA), so its state reads in the dark
		g.name = &"Glints"
		g.centered = false
		g.material = FixtureView.unshaded_material()
		g.position = s.position
		n.add_child(g)
		var m: EffectMarks = EffectMarks.new()
		m.name = &"Marks"
		m.position = Vector2(0, PILLAR_MARK_Y + PILLAR_SORT_PX)
		n.add_child(m)
		entities.add_child(n)
		pillar_nodes.append(n)
		looks.append(-1)
	sync()


func clear() -> void:
	for n: Node2D in pillar_nodes:
		_free(n)
	pillar_nodes.clear()
	looks.clear()
	for r: Node2D in rises.values():
		_free(r)
	rises.clear()
	bolts_from.clear()
	bolts_at.clear()
	bursts.clear()
	_free(boss)
	boss = null
	_free(ground)
	ground = null
	_free(above)
	above = null


## Shows the fight as it is now.
func sync() -> void:
	if fight == null or fight.sim == null or boss == null:
		return
	if boss is SaintView:
		var s2: SaintView = boss
		s2.warded = fight.warded()  # 2-3
		s2.hear(fight)
		_sync_rises()
		var at: int = entities.get_index()
		if ground.get_parent() == entities.get_parent() and ground.get_index() < at - 1:
			ground.get_parent().move_child(ground, at - 1)  # over the pools (CombatView's ground layer, made later): its warnings cross them
	boss.show_sim(fight.sim)
	VillageView.fade(boss.rig, someone_behind())  # quality 12-11
	if LeaderArt.on():
		_sync_bursts()
		if entities != null and entities.is_inside_tree() and not entities.is_visible_in_tree():
			bursts.clear()  # review (12-12): CombatView's catch-up of a map coming back: what burst out of sight is not played late
	var looked: bool = false
	for i: int in pillar_nodes.size():
		var p: BossFight.Pillar = fight.pillars[i]
		var n: Node2D = pillar_nodes[i]
		var s: Sprite2D = n.get_node(^"Sprite") as Sprite2D
		var look: int = p.look()
		if looks[i] != look:
			looks[i] = look
			looked = true
			var own: Texture2D = own_pillar(look)
			s.texture = own if own != null else PillarArt.texture(look)
			var g: Sprite2D = n.get_node(^"Glints") as Sprite2D
			var own_glint: Texture2D = SaintArt.pillar_glint(look) if fight.saint() else LeaderArt.pillar_glint(look)
			g.texture = null if look == 0 else (own_glint if own != null else PillarArt.glint_texture(look))
			g.self_modulate.a = PillarArt.GLINT_ALPHA if own != null else 1.0  # PillarArt's are cut at that alpha already
		s.modulate = Player.HIT_FLASH if p.flash_ticks > 0 else Color.WHITE
		var m: EffectMarks = n.get_node(^"Marks") as EffectMarks
		var kinds: Array[int] = []
		if p.refused_ticks > 0:
			kinds.append(EffectMarks.Kind.REFUSED)
		m.show_kinds(kinds)
	var moving: bool = ground_moving()
	if moving or _ground_moving or looked:
		ground.queue_redraw()
		ground_redraws += 1
	_ground_moving = moving
	var moving_above: bool = above_moving()
	if moving_above or _above_moving or looked:
		above.queue_redraw()
		above_redraws += 1
	_above_moving = moving_above


## perf [4]: whether the ground layer shows anything that changes from one sync to the next (its warnings, dust, circles, bursts, the saint's
## beams and flashes); the rubble of a fallen pillar alone holds still.
func ground_moving() -> bool:
	if fight.sim.state == BossSim.State.ATTACK or not fight.debris.is_empty() or not fight.circles.is_empty() or not bursts.is_empty():
		return true
	if not fight.beams.is_empty() or not fight.flashes.is_empty():
		return true
	for p: BossFight.Pillar in fight.pillars:
		if p.falling >= 0 and not p.fallen:
			return true
	return false


## perf [4]: the same over the figures (the bolts, their bursts, the gathering sparks, the stones coming down, the saint's falling blobs).
func above_moving() -> bool:
	if not fight.bolts.is_empty() or not bursts.is_empty() or not fight.circles.is_empty() or fight.sim.state == BossSim.State.ATTACK:
		return true
	for p: BossFight.Pillar in fight.pillars:
		if p.falling >= 0:
			return true
	return false


## perf [4]: how far each of the volley's ways (`dirs` from `from`, at most `most`) goes: BossFight.beam_reach's answer, the cells of each way
## walked once per volley and asked again at each draw (a wall or pillar that changes mid-warning stops the lane where it stops the bolt).
func lane_reaches(from: Vector2, dirs: Array[Vector2], most: float) -> PackedFloat64Array:
	if from != _lane_from or dirs != _lane_dirs:
		_lane_from = from
		_lane_dirs = dirs.duplicate()
		_lane_cells.clear()
		for dir: Vector2 in dirs:
			_lane_cells.append(Combat.cells_on_line(from, from + dir * most))
	var out: PackedFloat64Array = []
	for i: int in dirs.size():
		out.append(reach_on(fight.data, _lane_cells[i], from, dirs[i], most))
	return out


## perf [4]: BossFight.beam_reach on the cells of its line (`cells` = Combat.cells_on_line(from, from + dir * reach)), step for step.
static func reach_on(data: WorldData, cells: Array, from: Vector2, dir: Vector2, reach: float) -> float:
	for c: Vector2i in cells:
		if not Combat.blocks_line(data, c):
			continue
		var into: float = 0.0
		for axis: int in 2:
			if not is_zero_approx(dir[axis]):
				var edge: float = float((c[axis] + (0 if dir[axis] > 0.0 else 1)) * Config.TILE)
				into = maxf(into, (edge - from[axis]) / dir[axis])
		return minf(into, reach)
	return reach


## Quality 12-11: a player (this machine's or a friend) stands behind the living boss's figure: north of its feet, his middle in its box
## (VillageView.covers; the box is its hit box, Config.BOSS / BOSS2 hit_radius_px and hit_height_px: the picture's body width and tallest
## frame, grown BEHIND_GROW_PX). Its body and fire then fade as a village building does (sync: VillageView.fade on the rig; its marks and
## shadow stay), so he is not lost behind it fighting from its north side.
func someone_behind() -> bool:
	var b: BossSim = fight.sim
	if not b.alive() or entities == null:
		return false
	var r: float = b.own("hit_radius_px")
	var h: float = b.own("hit_height_px")
	var box: Rect2 = Rect2(b.pos - Vector2(r, h), Vector2(2.0 * r, h))
	for n: Node in entities.get_children():
		var p: Player = n as Player
		if p != null and p.visible and p.character.visible and VillageView.covers(box, b.pos.y, p.sim_position, BEHIND_GROW_PX):
			return true
	return false


## The new set's pillar in state `look`: the saint's (2-3) or the leader's; null with the old set (PillarArt).
func own_pillar(look: int) -> Texture2D:
	return SaintArt.pillar(look) if fight.saint() else LeaderArt.pillar(look)


func _sync_bursts() -> void:
	ticks += 1
	for b: Burst in bursts:
		b.age += 1
	bursts = bursts.filter(func(b: Burst) -> bool: return b.age < LeaderArt.burst_ticks(b.out))
	var now: Dictionary[int, BossFight.Bolt] = {}
	for bolt: BossFight.Bolt in fight.bolts:
		now[bolt.id] = bolt
		if not bolts_from.has(bolt.id):
			bolts_from[bolt.id] = bolt.pos
	for id: int in bolts_at:
		if not now.has(id):
			var b: Burst = Burst.new()
			b.pos = bolts_at[id].pos
			b.out = bolts_at[id].stopped_by in ["quiet", "spent"]
			bursts.append(b)
			bolts_from.erase(id)
	bolts_at = now


func _sync_rises() -> void:
	var on: Dictionary[int, bool] = {}
	for f: BossFight.Flash in fight.flashes:
		if not rises.has(f.id):
			var made: Node2D = SaintView.rise_sprite(f)
			if made == null:
				continue
			entities.add_child(made)
			rises[f.id] = made
		on[f.id] = SaintView.show_rise(rises[f.id], f)
	for id: int in rises.keys():
		if not on.get(id, false):
			_free(rises[id])
			rises.erase(id)


# --- the ground layer ---------------------------------------------------------------------------------------------------

func _draw_ground() -> void:
	if fight == null or fight.sim == null:
		return
	for p: BossFight.Pillar in fight.pillars:
		if p.fallen:
			if own_pillar(3) == null:
				_rubble(p)
		elif p.falling >= 0 and LeaderArt.on():
			ground.draw_circle(p.centre(), Config.BOSS_PILLARS["fall_radius_px"], FALL_VEIL)
			LeaderArt.warn_fall(ground, p)
		elif p.falling >= 0:
			var c: Vector2 = p.centre()
			var r: float = Config.BOSS_PILLARS["fall_radius_px"]
			# M12b: the fall circle's ring twice as dense and the ring closing in pale dust too (M12a's grey dots every 4 px read weaker
			# than the orange telegraphs, and this one hurts friends as well)
			_ring(ground, c, r, DUST, DUST_RING_STEP_PX)
			var left: float = float(p.falling) / maxf(Config.BOSS_PILLARS["telegraph_ticks"], 1.0)
			_ring(ground, c, r * left, DUST, DOT_PX)
	for d: BossFight.Debris in fight.debris:
		if LeaderArt.on():
			LeaderArt.draw_debris(ground, d)
			continue
		var grow: float = d.radius * (0.6 + 0.6 * float(d.age) / BossFight.DEBRIS_SHOW_TICKS)
		_ring(ground, d.pos, grow, DUST if d.age % 4 < 2 else DUST_DARK, DOT_PX * 0.75)
	var b: BossSim = fight.sim
	if b.state == BossSim.State.ATTACK and not b.stunned():
		var t: int = b.state_ticks
		match b.attack:
			BossSim.Attack.CLEAVE:
				if LeaderArt.on() and t < BossSim.strike_tick(b.attack):
					LeaderArt.warn_cleave(ground, b)
				elif LeaderArt.on():
					LeaderArt.draw_sweep(ground, b, t - BossSim.strike_tick(b.attack))
				elif t < BossSim.strike_tick(b.attack):
					_wedge(b, float(t) / BossSim.strike_tick(b.attack))
			BossSim.Attack.VOLLEY:
				if t < BossSim.strike_tick(b.attack):
					if LeaderArt.on():
						LeaderArt.warn_volley(ground, fight, self)
					else:
						_aim_lines(b, t)
	for c: BossFight.Circle in fight.circles:
		if LeaderArt.on() and not c.pool:
			LeaderArt.draw_circle(ground, c)
		else:
			_circle(c)
	_draw_bursts(ground, true)
	if fight.saint():
		SaintView.draw_ground(ground, fight)  # 2-3


## The bursts behind his figure (the ground layer, under him) or the others (over the figures).
func _draw_bursts(ci: CanvasItem, behind: bool) -> void:
	for b: Burst in bursts:
		if LeaderArt.behind(b.pos, fight.sim.pos) == behind:
			LeaderArt.draw_burst(ci, b.pos, b.age, b.out)


## The cleave's wedge in front of the boss: dots on its edge and its two sides, and its fill out to `progress` of its reach.
func _wedge(b: BossSim, progress: float) -> void:
	var reach: float = BossSim.attack_num(BossSim.Attack.CLEAVE, "reach_px")
	var arc: float = deg_to_rad(BossSim.attack_num(BossSim.Attack.CLEAVE, "arc_deg"))
	var base: float = b.attack_dir.angle()
	var from: Vector2 = b.pos
	var steps: int = maxi(ceili(reach * arc / DOT_PX), 6)
	for i: int in steps + 1:
		var a: float = base - arc / 2.0 + arc * i / steps
		var edge: Vector2 = from + Vector2.from_angle(a) * reach
		_dot(ground, edge, ORANGE)
		_dot(ground, edge - Vector2.from_angle(a), SCARLET)  # a second, inner row: the edge reads at 1x in the dark
		if progress > 0.05:
			_dot(ground, from + Vector2.from_angle(a) * reach * progress, SCARLET)
	for side: float in [-arc / 2.0, arc / 2.0]:
		var d: float = 6.0
		while d < reach:
			_dot(ground, from + Vector2.from_angle(base + side) * d, ORANGE)
			d += DOT_PX
	var fill: float = reach * progress
	var r: float = 8.0
	while r < fill:
		var n: int = maxi(ceili(r * arc / DOT_PX), 3)
		for i: int in n + 1:
			var a2: float = base - arc / 2.0 + arc * i / n
			_dot(ground, from + Vector2.from_angle(a2) * r, BLOOD)
		r += DOT_PX


## The volley's aim lines: from the boss's body point along each bolt's way, the dots marching out with the telegraph.
func _aim_lines(b: BossSim, t: int) -> void:
	var from: Vector2 = Combat.body_point(b.pos)
	var shift: float = fmod(float(t) * 0.5, DOT_PX * 2.0)
	for dir: Vector2 in b.volley_dirs:
		var d: float = 8.0 + shift
		while d < 72.0:
			_dot(ground, from + dir * d, ORANGE if int(d / DOT_PX) % 2 == 0 else SCARLET)
			d += DOT_PX * 2.0


## A burning circle: before it erupts its ring and an inner ring growing to it, a cross on its middle; erupting, a ring of flame tongues.
func _circle(c: BossFight.Circle) -> void:
	if not c.erupted:
		_ring(ground, c.pos, c.radius, ORANGE, DOT_PX * 0.75)
		var grow: float = c.radius * clampf(float(c.age) / maxi(c.telegraph, 1), 0.0, 1.0)
		if grow > 2.0:
			_ring(ground, c.pos, grow, SCARLET, DOT_PX)
		for off: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			_dot(ground, c.pos + Vector2(off), ORANGE)
		return
	var after: int = c.age - c.telegraph
	var flick: int = after % 4
	_ring(ground, c.pos, c.radius * 0.5, SCARLET, DOT_PX * 0.6)
	var n: int = maxi(ceili(TAU * c.radius / DOT_PX), 8)
	for i: int in n:
		var a: float = TAU * i / n + flick * 0.2
		var at: Vector2 = c.pos + Vector2.from_angle(a) * c.radius * (0.7 + 0.3 * ((i + flick) % 3) / 2.0)
		_dot(ground, at, ORANGE)
		_dot(ground, at + Vector2(0, -1), SCARLET if (i + flick) % 2 == 0 else BLOOD)


## The rubble round a broken pillar (its own stone colours, dark outlines).
func _rubble(p: BossFight.Pillar) -> void:
	var foot: Vector2i = Vector2i(p.tile.x * Config.TILE + Config.TILE / 2, (p.tile.y + 1) * Config.TILE - 2)
	for spec: Array in RUBBLE:
		var off: Vector2i = spec[0]
		var size: Vector2i = spec[1]
		var k: int = spec[2]
		var at: Vector2i = foot + off
		ground.draw_rect(Rect2(Vector2(at - Vector2i.ONE), Vector2(size + Vector2i(2, 2))), ASH)
		ground.draw_rect(Rect2(Vector2(at), Vector2(size)), RUBBLE_COLOURS[k])


# --- above the figures --------------------------------------------------------------------------------------------------

func _draw_above() -> void:
	if fight == null or fight.sim == null:
		return
	if fight.saint():
		SaintView.draw_above(above, fight)  # 2-3
	if LeaderArt.on():
		_draw_above_new()
		return
	var lift: Vector2 = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
	for bolt: BossFight.Bolt in fight.bolts:
		var at: Vector2 = (bolt.pos + lift).round()
		for k: int in 3:
			_dot(above, at - bolt.dir * (3.0 + 2.0 * k), TAIL[k])
		above.draw_rect(Rect2(at - Vector2(2, 1), Vector2(5, 3)), SCARLET)
		above.draw_rect(Rect2(at - Vector2(1, 2), Vector2(3, 5)), SCARLET)
		above.draw_rect(Rect2(at - Vector2(1, 1), Vector2(3, 3)), ORANGE)
	for p: BossFight.Pillar in fight.pillars:
		if p.falling < 0:
			continue
		var left: float = float(p.falling) / maxf(Config.BOSS_PILLARS["telegraph_ticks"], 1.0)
		var r: float = Config.BOSS_PILLARS["fall_radius_px"]
		for i: int in PEBBLES.size():
			var off: Vector2 = Vector2(PEBBLES[i]) * (r / 22.0)
			var h: float = PEBBLE_HEIGHT_PX * clampf(left - 0.08 * (i % 3), 0.0, 1.0)
			var at2: Vector2 = (p.centre() + off - Vector2(0, h)).round()
			above.draw_rect(Rect2(at2 - Vector2.ONE, Vector2(3, 3)), ASH)
			above.draw_rect(Rect2(at2, Vector2(1 + i % 2, 1)), DUST)


## The new set over the figures: the bolts and their bursts, the sparks gathering on his brazier while a blow of his is coming, the stones.
func _draw_above_new() -> void:
	var b: BossSim = fight.sim
	if not fight.saint() and b.state == BossSim.State.ATTACK and not b.stunned() and b.state_ticks < BossSim.picture_blow_tick(b.attack):
		LeaderArt.draw_fx(above, LeaderArt.GATHER, (ticks / LeaderArt.FRAME_TICKS) % LeaderArt.frames(LeaderArt.GATHER),
			boss.position + boss.fire_at)
	for bolt: BossFight.Bolt in fight.bolts:
		var from: Vector2 = bolts_from.get(bolt.id, bolt.pos)
		LeaderArt.draw_bolt(above, bolt, from.distance_to(bolt.pos), ticks)
	_draw_bursts(above, false)
	for p: BossFight.Pillar in fight.pillars:
		if p.falling >= 0:
			LeaderArt.draw_rocks(above, p, ticks)


# --- helpers ------------------------------------------------------------------------------------------------------------

static func _dot(ci: CanvasItem, at: Vector2, c: Color) -> void:
	ci.draw_rect(Rect2(at.floor(), Vector2.ONE), c)


## A ring of 1 px dots of radius `r` round `centre`, one every `step` px.
static func _ring(ci: CanvasItem, centre: Vector2, r: float, c: Color, step: float) -> void:
	if r < 1.0:
		_dot(ci, centre, c)
		return
	var n: int = maxi(ceili(TAU * r / step), 6)
	for i: int in n:
		_dot(ci, centre + Vector2.from_angle(TAU * i / n) * r, c)


func _free(n: Node) -> void:
	if n != null and is_instance_valid(n):
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()
