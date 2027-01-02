class_name BossFightView
extends Node
## M12a: draws the boss fight (combat/boss_fight.gd) of one map: the boss (combat/boss_view.gd), the cracked pillars (a node per pillar in the
## y-sorted entities, its state's picture on the world light (own_pillar), the hit flash, the refused mark over it), and unshaded (so they read
## in the dark dungeon) LeaderArt's strips and warnings: on a ground layer under every figure the cleave's fan, the volley's lanes and the
## burning ground's circles, each filling up until it hits, their fire, a breaking pillar's fall circle and the dust a landed debris raises;
## above every figure the fire bolts (drawn Config.SHOT_DRAW_LIFT_PX up like a shot) and the stones coming down on a breaking pillar's circle.
## A bolt that is gone bursts where it was (bursts: the view's own, a session's mirror shows the same), one that nothing stopped
## (Bolt.stopped_by) only goes out. CombatView owns it (sync after every step). 2-3 (● R77): the corrupted saint's fight goes through it too:
## its figure and its attacks are SaintView's, its pillar's picture SaintArt's, its pools' circles drawn here (_circle).

## IMPL colours (brief §4).
const ORANGE: Color = Color8(0xff, 0x7a, 0x1a)
const SCARLET: Color = Color8(0xc8, 0x32, 0x1f)
## PROVISIONAL (by eye, on a meadow by day): what fills a warning up, a foe's or a leader's, as its time runs out.
const FILL: Color = Color(BLOOD, 0.6)
const BLOOD: Color = Color8(0x8f, 0x1a, 0x1a)
const DUST: Color = Color8(0xa6, 0x97, 0x82)
const DUST_DARK: Color = Color8(0x6b, 0x5e, 0x4f)
const ASH: Color = Color8(0x1a, 0x17, 0x14)
## IMPL: dots along a ring one per this many px.
const DOT_PX: float = 4.0
## Playtest dungeon2-5: the whole fall circle is filled from the warning's first tick (the filling share on top grows toward
## the fall), so the miner sees where the stones come down as he sees the bosses' filled telegraphs. PROVISIONAL: a veil of the light dust
## (unshaded like the ring, so it shows on the dark floor too; a dark veil showed only where a torch lights the floor).
const FALL_VEIL: Color = Color(DUST, 0.3)
## IMPL: where the stones of a breaking pillar fall (offsets from its circle's middle, for a radius of 22 px).
const PEBBLES: Array[Vector2i] = [Vector2i(-14, -6), Vector2i(9, -12), Vector2i(-4, 10), Vector2i(17, 4), Vector2i(-19, 8), Vector2i(2, -20),
	Vector2i(12, 15), Vector2i(-10, -16)]
## IMPL: a pillar's refused mark's height over its feet.
const PILLAR_MARK_Y: int = -22
## IMPL (audit 2): how far above its tile's bottom edge a pillar's node sorts (its picture stays put): a bag, a torch, a drop or a station's bottom
## row lying on that tile sorts on the edge and draws in front of it in any tree order (a reset stands a pillar again over what lay on its
## rubble; a load builds the fixtures first). Nobody stands on its tile, so the order with the figures is as before. creature_view's
## CORPSE_SORT_PX is the same kind of tie.
const PILLAR_SORT_PX: int = 1
## PROVISIONAL (quality 12-11, by eye): how far round the boss's box a player's middle still counts as behind it (someone_behind; its arms and
## robe reach a little past the hit box).
const BEHIND_GROW_PX: float = 4.0
## IMPL: and this much farther out, sideways and south, once he is behind it: on the edge nothing flickers.
const BEHIND_KEEP_PX: float = 4.0


## Where a bolt that is gone was (and how far in the picture from there it was seen), the syncs since, and whether it only goes out (nothing stopped it: its
## range was over, or he died).
class Burst:
	extends RefCounted
	var pos: Vector2 = Vector2.ZERO
	var aside: Vector2 = Vector2.ZERO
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
## How long each still had to flash at the last look (-1: none yet): longer now, it was struck since (Feel.pillar_hit). A guest's has the blow before he sees it.
var _flashes: PackedInt32Array = PackedInt32Array()
## The syncs so far (the loops' clock), where each bolt was first seen, the bolts of the last sync, and the bursts of those that are gone.
var ticks: int = 0
var bolts_from: Dictionary[int, Vector2] = {}
## How far in the picture from its line each of them left a figure of his own (TallBoss.muzzle); none: on it.
var bolts_aside: Dictionary[int, Vector2] = {}
## Where each clot he threw left that figure's hand: the ground under it, and how high over that (px). Of one he was not seen to throw there is none.
var thrown: Dictionary[int, Vector3] = {}
var _hides: bool = false  # someone_behind(), at the last sync
var bolts_at: Dictionary[int, BossFight.Bolt] = {}
var bursts: Array[Burst] = []
## perf [4]: the layers are redrawn only while something on them moves, once after, and when a pillar's look changes; what the
## last sync asked for (tests read the counts).
var _ground_moving: bool = false
var _fills: WarnFills
## The dust of breaking pillars' falls, under the fills: a warning is seen through it.
var _dust: Node2D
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
	if fight.saintly():
		SaintArt.warm()  # 2-3
	LeaderArt.warm()
	if MapCam.asked:
		TallSheet.want([TallBoss.SHEETS[fight.sim.id]])
	BossView.warm()  # the glow textures and flame points now, not on the boss's first frame (README "M12 보스 그림")
	ground = Node2D.new()
	ground.name = &"BossGround"
	ground.material = FixtureView.unshaded_material()
	ground.draw.connect(_draw_ground)
	_dust = Node2D.new()
	_dust.name = &"Dust"
	_dust.show_behind_parent = true
	_dust.use_parent_material = true
	_dust.draw.connect(_draw_dust)
	ground.add_child(_dust)
	_fills = WarnFills.under(ground)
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
	boss = DemonView.new() if fight.id == BossSim.DEMON else SaintView.new() if fight.saint() else BossView.new()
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
		_flashes.append(-1)
	sync()
	boss.unseen()


func clear() -> void:
	for n: Node2D in pillar_nodes:
		_free(n)
	pillar_nodes.clear()
	looks.clear()
	_flashes.clear()
	for r: Node2D in rises.values():
		_free(r)
	rises.clear()
	bolts_from.clear()
	bolts_aside.clear()
	thrown.clear()
	bolts_at.clear()
	bursts.clear()
	_free(boss)
	boss = null
	_free(ground)
	ground = null
	_dust = null
	_fills = null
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
	_hides = someone_behind()
	VillageView.fade(boss.rig, _hides, CombatView.steps)  # quality 12-11
	_sync_bursts()
	_sync_thrown()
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
			s.texture = own_pillar(look)
			var g: Sprite2D = n.get_node(^"Glints") as Sprite2D
			g.texture = null if look == 0 else own_glint(look)
			g.self_modulate.a = PillarArt.GLINT_ALPHA
		if _flashes[i] >= 0 and p.flash_ticks > _flashes[i]:
			Feel.pillar_hit(n, p.centre(), not p.whole(), p.struck_by, p.struck_how)
		_flashes[i] = p.flash_ticks
		s.modulate = Player.HIT_FLASH if p.flash_ticks > 0 else Color.WHITE
		var m: EffectMarks = n.get_node(^"Marks") as EffectMarks
		var kinds: Array[int] = []
		if p.refused_ticks > 0:
			kinds.append(EffectMarks.Kind.REFUSED)
		m.show_kinds(kinds)
	var moving: bool = ground_moving()
	if moving or _ground_moving or looked:
		ground.queue_redraw()
		_dust.queue_redraw()
		ground_redraws += 1
	_ground_moving = moving
	_fills.fill(fills(fight))
	var moving_above: bool = above_moving()
	if moving_above or _above_moving or looked:
		above.queue_redraw()
		above_redraws += 1
	_above_moving = moving_above


## perf [4]: whether the ground layer shows anything that changes from one sync to the next (its warnings, dust, circles, bursts, the saint's
## beams and flashes).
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
## shadow stay), so he is not lost behind it fighting from its north side. Where both have figures of their own it is what those hide (TallView.hides);
## the 3D view draws whoever is there before it meanwhile (Cards3D.before_boss).
func someone_behind() -> bool:
	var b: BossSim = fight.sim
	if not b.alive() or entities == null:
		return false
	var r: float = b.own("hit_radius_px")
	var h: float = b.own("hit_height_px")
	var box: Rect2 = Rect2(b.pos - Vector2(r, h), Vector2(2.0 * r, h))
	var more: float = BEHIND_KEEP_PX if _hides else 0.0
	for n: Node in entities.get_children():
		var p: Player = n as Player
		if p == null or not p.visible or not p.character.visible:
			continue
		var off: Vector2 = MapCam.now.in_picture(p.sim_position - b.pos)
		if MapCam.now.turns != 0:
			off.y *= MapCam.now.sine  # so far up in the picture he stands who is that far behind: half as far
		if boss.tall == null or p.character.tall == null:
			if VillageView.covers(box, b.pos.y + more, b.pos + MapCam.now.on_map(off), BEHIND_GROW_PX + more):
				return true
		elif off.y < 0.0 and -off.y < boss.tall.high and absf(off.x) < Cards3D.SHEER_REACH.x \
				and boss.tall.hides(p.character.tall, -off) >= (Cards3D.HIDES_STILL if _hides else Cards3D.HIDES):
			return true
	return false


## The pillar in state `look`: the saint's (2-3) or the leader's; and its cracks' lit edges.
func own_pillar(look: int) -> Texture2D:
	return SaintArt.pillar(look) if fight.saintly() else LeaderArt.pillar(look)


func own_glint(look: int) -> Texture2D:
	return SaintArt.pillar_glint(look) if fight.saintly() else LeaderArt.pillar_glint(look)


func _sync_bursts() -> void:
	ticks += CombatView.steps
	for b: Burst in bursts:
		b.age += CombatView.steps
	bursts = bursts.filter(func(b: Burst) -> bool: return b.age < LeaderArt.burst_ticks(b.out))
	var now: Dictionary[int, BossFight.Bolt] = {}
	for bolt: BossFight.Bolt in fight.bolts:
		now[bolt.id] = bolt
		if not bolts_from.has(bolt.id):
			bolts_from[bolt.id] = bolt.pos
			bolts_aside[bolt.id] = CombatView.off(fight.sim.pos, bolt.origin, boss.tall.muzzle(BossSim.Attack.VOLLEY)) if boss.tall != null else Vector2.ZERO
	for id: int in bolts_at:
		if not now.has(id):
			var b: Burst = Burst.new()
			b.pos = bolts_at[id].pos
			b.aside = aside_of(bolts_at[id], b.pos)
			b.out = bolts_at[id].stopped_by in ["quiet", "spent"]
			bursts.append(b)
			bolts_from.erase(id)
			bolts_aside.erase(id)
	bolts_at = now


## How far in the picture from its line bolt `b` is seen at `at` of its way.
func aside_of(b: BossFight.Bolt, at: Vector2) -> Vector2:
	var from: Vector2 = bolts_aside.get(b.id, Vector2.ZERO)
	return CombatView.eased(from, b.origin, at)


## Takes down whence a clot goes that leaves his hand now.
func _sync_thrown() -> void:
	var b: BossSim = fight.sim
	var from: Vector2 = Vector2.INF
	if boss.tall != null and b.state == BossSim.State.ATTACK and BossSim.like(b.attack) == BossSim.Attack.SCATTER and not b.stunned():
		from = CombatView.upright(boss.tall.muzzle(b.attack))
	var now: Dictionary[int, Vector3] = {}
	for c: BossFight.Circle in fight.circles:
		if thrown.has(c.id):
			now[c.id] = thrown[c.id]
		elif from != Vector2.INF and c.pool and not c.erupted and c.age == b.state_ticks and c.age >= BossSim.picture_blow_tick(b.attack):
			var under: Vector2 = b.pos + MapCam.now.on_map(Vector2(from.x, 0.0))
			now[c.id] = Vector3(under.x, under.y, -from.y)
	thrown = now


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

func _draw_dust() -> void:
	if fight == null or DeepWarn.tells:
		return
	for p: BossFight.Pillar in fight.pillars:
		if p.falling >= 0 and not p.fallen:
			LeaderArt.fall_dust(_dust, p)


func _draw_ground() -> void:
	if fight == null or fight.sim == null:
		return
	for p: BossFight.Pillar in fight.pillars:
		if p.falling >= 0 and not p.fallen and not DeepWarn.tells:
			LeaderArt.warn_fall(ground, p)
	for d: BossFight.Debris in fight.debris:
		LeaderArt.draw_debris(ground, d)
	var b: BossSim = fight.sim
	if b.state == BossSim.State.ATTACK and not b.stunned():
		var t: int = b.state_ticks
		match b.attack:
			BossSim.Attack.CLEAVE:
				if t < BossSim.strike_tick(b.attack):
					if not DeepWarn.tells:
						LeaderArt.warn_cleave(ground, b)
				elif not OurRings3D.draws():
					LeaderArt.draw_sweep(ground, b, t - BossSim.strike_tick(b.attack), boss.mirrored())
			BossSim.Attack.VOLLEY:
				if t < BossSim.strike_tick(b.attack) and not DeepWarn.tells:
					LeaderArt.warn_volley(ground, fight, self)
	for c: BossFight.Circle in fight.circles:
		if DeepWarn.tells and not c.erupted:
			continue  # R112: a wide dungeon's picture draws the warnings itself
		if c.erupted and not c.pool and Burst3D.draws():
			continue  # it stands there: what is drawn here lies on the floor
		if c.pool:
			_circle(c)
		else:
			LeaderArt.draw_circle(ground, c)
	_draw_bursts(ground, true)
	if fight.saintly():
		SaintView.draw_ground(ground, fight)  # 2-3


## Where the sparks gather while he draws his fire together: on it, wherever the picture has it (boss.fire_at).
func gathers_at() -> Vector2:
	return boss.position + moved(boss.position, 0.0, boss.fire_at)


## The bursts behind his figure (the ground layer, under him) or the others (over the figures).
func _draw_bursts(ci: CanvasItem, behind: bool) -> void:
	if Burst3D.draws():
		return
	for b: Burst in bursts:
		if LeaderArt.behind(b.pos, fight.sim.pos) == behind:
			LeaderArt.draw_burst(ci, b.pos + (Vector2.ZERO if behind else moved(b.pos, Config.SHOT_DRAW_LIFT_PX, b.aside)), b.age, b.out)


## How far his circles on the ground are full (WarnFills): the pools and fires coming, the slam. None where a wide dungeon's picture draws the warnings (DeepWarn).
static func fills(f: BossFight) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if f == null or f.sim == null or DeepWarn.tells:
		return out
	for c: BossFight.Circle in f.circles:
		if not c.erupted:
			out.append(Vector3(c.pos.x, c.pos.y, c.radius * clampf(float(c.age) / maxi(c.telegraph, 1), 0.0, 1.0)))
	var b: BossSim = f.sim
	if SaintView.slams(b):
		out.append(Vector3(b.pos.x, b.pos.y, BossSim.attack_num(b.attack, "radius_px") * float(b.state_ticks) / BossSim.strike_tick(b.attack)))
	return out


## A saint's pool coming (its fill: fills): before it lands its ring and an inner ring growing to it, a cross on its middle; landed, a ring of flame tongues.
func _circle(c: BossFight.Circle) -> void:
	if not c.erupted:
		_ring(ground, c.pos, c.radius, ORANGE, 2.0)
		_ring(ground, c.pos, c.radius - 1.0, SCARLET, 2.0)
		var grow: float = c.radius * clampf(float(c.age) / maxi(c.telegraph, 1), 0.0, 1.0)
		if grow > 2.0:
			_ring(ground, c.pos, grow, SCARLET, 2.0)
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


# --- above the figures --------------------------------------------------------------------------------------------------

func _draw_above() -> void:
	if fight == null or fight.sim == null:
		return
	if fight.saintly():
		SaintView.draw_above(above, fight, thrown)  # 2-3
	var b: BossSim = fight.sim
	if not fight.saintly() and LeaderArt.gathers(b) and not Burst3D.draws():
		LeaderArt.draw_fx(above, LeaderArt.GATHER, (ticks / LeaderArt.FRAME_TICKS) % LeaderArt.frames(LeaderArt.GATHER),
			gathers_at())
	for bolt: BossFight.Bolt in fight.bolts if not Stuck3D.draws() else [] as Array[BossFight.Bolt]:
		var from: Vector2 = bolts_from.get(bolt.id, bolt.pos)
		LeaderArt.draw_bolt(above, bolt, from.distance_to(bolt.pos), ticks, aside_of)
	_draw_bursts(above, false)
	for p: BossFight.Pillar in fight.pillars:
		if p.falling >= 0:
			LeaderArt.draw_rocks(above, p, ticks)


# --- helpers ------------------------------------------------------------------------------------------------------------

## R112: a wide dungeon's 3D picture shows this layer as one flat sheet at the player's height, whose px are the ground's only in his own row: what is drawn
## here for a place elsewhere is moved to lie before it (Cards3D.up_of, as Feel's numbers are). Invalid: any other map, where all stands as it is drawn.
static var up_of: Callable = Callable()


## How far what is drawn `high` px over the ground at `at` is moved in the layer over the figures; `aside` (px, in the picture: to its right, down it) from there.
static func moved(at: Vector2, high: float, aside: Vector2 = Vector2.ZERO) -> Vector2:
	var by: Vector2 = MapCam.now.on_map(Vector2(aside.x, 0.0))
	var up: Vector2 = up_of.call(at + by, high - aside.y) if up_of.is_valid() else Vector2.ZERO
	return by + Vector2(0.0, aside.y) - up


## How far over the ground from under a bolt the line that tells of it is drawn (a crossbow's, the volley's lanes): where the bolt is seen, lifted like a
## shot. With the ground turned under the camera (● R124) the map's north is no way up in the picture: that line lay along one edge of where the bolt hits.
## There it goes from feet to feet (as DeepWarn's), in the middle of it.
static func line_off() -> Vector2:
	return Vector2(0.0, -Config.SHOT_DRAW_LIFT_PX) if MapCam.now.turns == 0 else Vector2.ZERO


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
