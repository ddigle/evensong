class_name Burst3D
extends Splash3D
## View only, as Splash3D: the bursts (Arena.Burst) that are drawn anew for a picture of whole dots, each kind by one of these, in place of its strip, which
## CombatView leaves out there. The ring on the ground (SkillVfx.GROUND) stays.

## Burst kind -> its pictures: of each its sheet of ShotArt, its cell and its foot (px, as CELL and FOOT) and, where a kind has two, for a burst of which radius (px)
## it is drawn (the nearest is taken; NAN: for any, beside its others), and where such ones are (Where).
##   sack   a bloated one bursts: the light in him comes out through the rents, what filled him runs out over the rules' circle and no farther, and his sack comes
##          down in flaps. It soon is bare in the middle: the pool lies there, and whoever stands behind is seen.
##   splat  a root's spit that ended (HereticKindsView.splashes: no burst of the arena's): where it flew, and its drops on the ground under that
##   dug    the ground breaks open: earth, and torn roots; for a root the saint calls too (BossFight.flashes, "rise")
##   clear  a corruption pool cleansed: it burns away in light from its rim in, and thin steam goes up
##   doused burning ground put out: its flames sink to embers, a few threads of smoke; round the pool where the lava had run over (SHORE), not upon it
##   heave  the ground slammed: heaps of earth all round, that run out to the circle as its ring does (SkillVfx "slam_ground"); round the saint's too, out sooner (slam_out)
##   kick, shatter   what the arrows of the rain and the rocks do to the ground, each where it came down; a kick too for the third blow of a sword or a bow,
##          which has the slam's or the rain's ring, but a third as wide (Config.THIRD_HITS)
##   cross, glint    the oath: at his feet, and along the rim
##   holy   the light breaks: rays along the ground to the circle, motes that rise
##   roof, roof_big   a loose roof or a boss's pillar came down (no burst either: LooseRoofView.landed, BossFight.debris): its dust rolls out to the circle, and soon is bare in
##          the middle; each of its stones breaks as the rocks do
##   rubble what lies where the roof hangs loose, and what lies there when it came down (LooseRoofView.pieces): each piece is before whoever stands well behind it, and under every warning
##   flare, spent   where a fire bolt of the leader's ended (BossFightView.bursts, no burst of the arena's), as high as it flew: on what it struck, or at the end of its range
##   blaze  a circle of his goes up (BossFight.circles): flames that stand all over it, each on its own place, so that whoever is in it is before some and behind others.
##          Those before the hero go no higher than his waist: he has to see where he can get out
##   gather the sparks that come in to his fire while he makes ready
##   crumble   a tile of wall comes down (no burst either: Debris3D.falls): its lumps break on the floor, and its dust lies low
enum Where { MIDDLE, SPOTS, RIM, FRONT, SHORE }
const SPLAT: int = -1
## Of a boss's (BossFight.Flash.what) what is drawn as a burst of that kind too.
const FLASHES: Dictionary[int, StringName] = {Arena.BurstKind.ROOT_DUG: &"rise", Arena.BurstKind.SLAM: &"slam"}
## Kinds that have another's pictures: the great circle of the saint's breath lands as its slam does.
const LIKE: Dictionary[int, int] = {Arena.BurstKind.BREATH: Arena.BurstKind.SLAM}
const FALL: int = -2
const LIES: int = -3
const FLARE: int = -4
const BLAZE: int = -5
const GATHER: int = -6
const WALL: int = -7
const OF: Dictionary[int, Array] = {Arena.BurstKind.BODY_BURST: [["sack", 288.0 / MapCam.DOTS_PX, 44.0 / MapCam.DOTS_PX, 32.0]],
	FALL: [["roof", 320.0 / MapCam.DOTS_PX, 48.0 / MapCam.DOTS_PX, 32.0], ["roof_big", 384.0 / MapCam.DOTS_PX, 56.0 / MapCam.DOTS_PX, 40.0],
		 ["shatter", 96.0 / MapCam.DOTS_PX, 18.0 / MapCam.DOTS_PX, NAN, Where.SPOTS]],
	FLARE: [["flare", 144.0 / MapCam.DOTS_PX, 0.0, NAN]], BLAZE: [["blaze", 160.0 / MapCam.DOTS_PX, 64.0 / MapCam.DOTS_PX, NAN, Where.SPOTS]],
	GATHER: [["gather", 160.0 / MapCam.DOTS_PX, 0.0, NAN]], WALL: [["crumble", 192.0 / MapCam.DOTS_PX, 44.0 / MapCam.DOTS_PX, NAN]],
	LIES: [["rubble", 96.0 / MapCam.DOTS_PX, 18.0 / MapCam.DOTS_PX, NAN, Where.SPOTS]],
	SPLAT: [["splat", 192.0 / MapCam.DOTS_PX, 38.0 / MapCam.DOTS_PX, 0.0]], Arena.BurstKind.ROOT_DUG: [["dug", 192.0 / MapCam.DOTS_PX, 38.0 / MapCam.DOTS_PX, 16.0]],
	Arena.BurstKind.POOL_CLEAN: [["clear_small", 176.0 / MapCam.DOTS_PX, 30.0 / MapCam.DOTS_PX, 16.0], ["clear", 224.0 / MapCam.DOTS_PX, 38.0 / MapCam.DOTS_PX, 22.0], ["clear_big", 320.0 / MapCam.DOTS_PX, 48.0 / MapCam.DOTS_PX, 34.0]],
	Arena.BurstKind.FIRE_OUT: [["doused", 224.0 / MapCam.DOTS_PX, 38.0 / MapCam.DOTS_PX, 20.0],
		["doused", 224.0 / MapCam.DOTS_PX, 38.0 / MapCam.DOTS_PX, 56.0, Where.SHORE]],
	Arena.BurstKind.SLAM: [["heave", 64.0 / MapCam.DOTS_PX, 12.0 / MapCam.DOTS_PX, NAN, Where.FRONT]],
	Arena.BurstKind.RAIN: [["kick", 96.0 / MapCam.DOTS_PX, 18.0 / MapCam.DOTS_PX, NAN, Where.SPOTS]],
	Arena.BurstKind.ROCKS: [["shatter", 96.0 / MapCam.DOTS_PX, 18.0 / MapCam.DOTS_PX, NAN, Where.SPOTS]],
	Arena.BurstKind.OATH: [["cross", 128.0 / MapCam.DOTS_PX, 24.0 / MapCam.DOTS_PX, NAN, Where.MIDDLE], ["glint", 48.0 / MapCam.DOTS_PX, 14.0 / MapCam.DOTS_PX, NAN, Where.RIM]],
	Arena.BurstKind.HOLY: [["holy", 240.0 / MapCam.DOTS_PX, 34.0 / MapCam.DOTS_PX, 24.0]]}
## PROVISIONAL (by eye): how far apart two are along the rim, and along the front when it has come to it (px); the front's way out, as that ring's (measured).
const RIM_STEP: float = 22.0
const FRONT_STEP: float = 8.4
const FRONT_EASES: float = 2.2
const SHORE_STEP: float = 34.0
const SHORE_FROM: int = 2  ## the first of its pictures that has no circle of its own drawn in it: so many of those side by side were all rings
## Their feet stay so far within the circle (px): what flies off them does too. SHORE: in the middle of the ground that burnt between the pool and the circle.
const INSIDE: Dictionary[int, float] = {Where.FRONT: 5.0, Where.RIM: 2.0, Where.SHORE: Config.LAVA_SPILL_PX / 2.0}
const SHAPES: int = 4  ## of the heaps and of the motes: a row of their sheet for each
const AT_MOST: int = 72
const LIE_AT_MOST: int = 140  ## PROVISIONAL: six loose roofs' pieces, within LIE_NEAR of each other
const LIE_NEAR: float = 22.0 * Config.TILE  ## px from the hero: what lies farther is out of the picture
## PROVISIONAL (by eye): how many flames there are in one of his circles, how far out they stand (share of it), from where the lower ones do, and how far before
## the hero one is (px, down the picture) that is held down.
const BLAZES: int = 15
const BLAZES_OUT: float = 0.88
const BLAZES_LOWER: float = 0.5
const BLAZES_BEFORE: float = 1.0
const BLAZES_NEAR: float = 6.0  ## px: and so near to the circle too, or one who has just got out of it behind is hid
const WALL_BEFORE: float = 10.0  ## PROVISIONAL (by eye): px that a wall's lumps come down nearer than it stood, in depth alone: the walls beside it would hide half of them
const WALL_WIDE: float = 28.0  ## px: so far to the side of them nobody is covered
const SPLAT_TICKS: int = 18  ## as long as its strip (HereticArt "spit_hit": six frames, three ticks each)

var kind: int
var which: int  ## of its kind's pictures
var where: Where = Where.MIDDLE
var view: CombatView  ## whose spits have ended (SPLAT; null: nobody's)
var hero: Vector2 = Vector2.INF  ## where this machine's own player is seen
var debris: Debris3D  ## whose walls come down (WALL)


func _init(p_kind: int, p_which: int = 0) -> void:
	var row: Array = OF[p_kind][p_which]
	var sheet: String = row[0]
	var cell: float = row[1]
	var foot: float = row[2]
	super(sheet, cell, foot, LIE_AT_MOST if p_kind == LIES else AT_MOST, "lie" if p_kind == LIES else "under" if p_kind == WALL else "splash")
	if row.size() > 4:
		where = row[4]
	name = StringName("Burst3D_%s" % sheet)
	kind = p_kind
	which = p_which


## Whether a burst of `kind` is drawn by one of these.
static func has(p_kind: int) -> bool:
	return draws() and (OF.has(p_kind) or LIKE.has(p_kind))


## So far before a wall its lumps come down, for the hero at `off` (px) from there: never before him who stands before it.
static func before_wall(off: Vector2) -> float:
	var seen: Vector2 = MapCam.now.in_picture(off)
	return clampf(seen.y - 1.0, 0.0, WALL_BEFORE) if seen.y > 0.0 and absf(seen.x) < WALL_WIDE else WALL_BEFORE


func _look_for(arena: Arena, ground: Ground3D) -> void:
	if kind == SPLAT:
		if view == null or view.kinds_view == null:
			return
		var over: HereticKindsView = view.kinds_view
		for s: Node2D in over.splashes:
			_breaks(s.position, clampi(over.now_ticks(over.splashes[s]) * COLUMNS / SPLAT_TICKS, 0, COLUMNS - 1), ground, int(s.position.x) % 2 == 1)
		return
	if kind == LIES:
		_lie(arena, ground)
		return
	if kind == WALL:
		for f: Debris3D.Crumble in debris.falls if debris != null else [] as Array[Debris3D.Crumble]:
			if f.stone >= 0 and f.age() >= 0:
				var near: float = before_wall(hero - f.at)
				_breaks(f.at + MapCam.now.on_map(Vector2(0.0, near)), f.row() * COLUMNS + clampi(f.age() * COLUMNS / f.ticks(), 0, COLUMNS - 1), ground,
					(f.cell.x + f.cell.y) % 2 != 0, near * tan(MapCam.now.angle))
		return
	if kind in [FLARE, BLAZE, GATHER]:
		if arena.boss != null and not arena.boss.saintly():
			_fire(arena.boss, view.boss_view if view != null else null, ground)
		return
	if kind == FALL:
		for d: BossFight.Debris in fallen(arena):
			if not _for(d.radius):
				continue
			var age: int = clampi(d.age * COLUMNS / BossFight.DEBRIS_SHOW_TICKS, 0, COLUMNS - 1)
			if where == Where.MIDDLE:
				_breaks(d.pos, age, ground)
				continue
			for i: int in BossFightView.PEBBLES.size():
				_breaks(d.pos + LeaderArt.rock_off(d.radius, i), age, ground, i % 2 == 1)
		return
	for f: BossFight.Flash in arena.boss.flashes if FLASHES.has(kind) and arena.boss != null else [] as Array[BossFight.Flash]:
		if f.what != FLASHES[kind] or f.age >= Config.SKILL_BURST_TICKS:
			continue
		var now: int = f.age * COLUMNS / maxi(Config.SKILL_BURST_TICKS, 1)
		if kind == Arena.BurstKind.SLAM:
			_round(arena, f.pos, f.radius, f.id, now, slam_out(f.age), ground)
		else:
			_breaks(f.pos, now, ground, posmod(f.id, 2) == 1)
	for b: Arena.Burst in arena.bursts:
		if (Arena.BurstKind.RAIN if b.blow and b.kind == Arena.BurstKind.SLAM else LIKE.get(b.kind, b.kind)) != kind or not _for(b.radius):
			continue
		var from: int = SHORE_FROM if where == Where.SHORE else 0
		var frame: int = clampi(from + b.age * (COLUMNS - from) / maxi(Config.SKILL_BURST_TICKS, 1), 0, COLUMNS - 1)
		match Where.MIDDLE if b.blow else where:
			Where.MIDDLE:
				_breaks(b.pos, frame, ground, posmod(b.id, 2) == 1)  # two at once are not twins
			Where.SPOTS:
				for at: Vector2i in CombatView.fall_spots(b.radius):
					_breaks(b.pos + Vector2(at), frame, ground, (at.x + at.y) % 2 != 0)
			_:
				var gone: float = slam_out(b.age) if b.kind == Arena.BurstKind.BREATH else out_at(b.age)
				_round(arena, b.pos, b.radius, b.id, frame, gone if where == Where.FRONT else 1.0, ground)


## Those of the blow `id` at `pos`, all along its circle, or `gone` (0 .. 1) of the way out to it; none where nobody can stand: in a wall, on the water.
func _round(arena: Arena, pos: Vector2, radius: float, id: int, frame: int, gone: float, ground: Ground3D) -> void:
	var out: float = (radius - INSIDE[where]) * gone
	var n: int = maxi(roundi(TAU * out / SHORE_STEP if where == Where.SHORE else TAU * radius / (FRONT_STEP if where == Where.FRONT else RIM_STEP)), 6)
	for i: int in n:
		var at: Vector2 = pos + Vector2.from_angle((i + 0.5) * TAU / n) * out
		var c: Vector2i = Aim.cell_of(at)
		if arena.data == null or arena.data.in_bounds(c) and not Movement.is_blocked(arena.data, c):
			_breaks(at, (0 if where == Where.SHORE else posmod(i * 5 / 3 + id, SHAPES) * COLUMNS) + frame, ground, i % 2 == 1)


## How much of its way the front has gone `age` ticks after the blow.
static func out_at(age: int) -> float:
	return 1.0 - pow(1.0 - clampf((age + 0.5) / Config.SKILL_BURST_TICKS, 0.0, 1.0), FRONT_EASES)


## What the leader's fire does (FLARE, BLAZE, GATHER).
func _fire(f: BossFight, his: BossFightView, ground: Ground3D) -> void:
	if kind == BLAZE:
		for c: BossFight.Circle in f.circles:
			if c.erupted and not c.pool:
				_goes_up(c, ground)
		return
	if his == null:
		return
	if kind == FLARE:
		for b: BossFightView.Burst in his.bursts:
			var age: int = clampi(b.age * COLUMNS / LeaderArt.burst_ticks(b.out), 0, COLUMNS - 1)
			_breaks(b.pos + MapCam.now.on_map(Vector2(b.aside.x, 0.0)), int(b.out) * COLUMNS + age, ground, int(b.pos.x) % 2 == 1, Config.SHOT_DRAW_LIFT_PX - b.aside.y)
	elif LeaderArt.gathers(f.sim):  # a little before him, or it would be in his fire
		_breaks(his.boss.position + MapCam.now.on_map(Vector2(his.boss.fire_at.x, 1.0)), his.ticks / LeaderArt.FRAME_TICKS % COLUMNS, ground, false, -his.boss.fire_at.y)


## The flames of circle `c`.
func _goes_up(c: BossFight.Circle, ground: Ground3D) -> void:
	var age: int = (c.age - c.telegraph) * COLUMNS / maxi(c.show, 1)
	var within: bool = hero.distance_to(c.pos) < c.radius + BLAZES_NEAR
	for i: int in BLAZES:
		var out: float = sqrt((i + 0.35) / BLAZES) * BLAZES_OUT
		var at: Vector2 = c.pos + Vector2.from_angle(i * 2.399963 + c.id) * out * c.radius
		var row: int = 2 if within and MapCam.now.in_picture(at - hero).y > BLAZES_BEFORE else int(out > BLAZES_LOWER)
		_breaks(at, row * COLUMNS + clampi(age + i % 3 - 1, 0, COLUMNS - 1), ground, i % 2 == 1)


## The same of the saint's slam (our_blow.gdshader, kind 16): it hurt all within at once, so it is out sooner.
static func slam_out(age: int) -> float:
	return 0.42 + 0.58 * (1.0 - pow(1.0 - clampf((age + 0.5) / 9.0, 0.0, 1.0), FRONT_EASES))


## What lies under each loose roof of `arena`.
func _lie(arena: Arena, ground: Ground3D) -> void:
	if arena.roof == null or arena.data == null:
		return
	var hero: Player = View3D.live.main.player if View3D.live != null else null
	for site: Vector2i in arena.roof.places:
		var at: Vector2 = LooseRoof.middle(site)
		if LooseRoof.bare(arena.data, site) and (hero == null or hero.position.distance_to(at) < LIE_NEAR):
			for p: Vector3 in LooseRoofView.pieces(site, LooseRoofView.lies(arena.roof, site)):
				var c: Vector2i = Aim.cell_of(at + Vector2(p.x, p.y))
				if arena.data.in_bounds(c) and not Movement.is_blocked(arena.data, c):  # a wall may have been built beside it
					_breaks(at + Vector2(p.x, p.y), int(p.z), ground)


## What gives way to the warnings of the flat game (Flat3D.tell_signs); what is in the air does not.
func told() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	if kind == LIES and visible:
		out.append(_looks["rubble"])
	return out


## What came down in `arena` and is still seen to.
static func fallen(arena: Arena) -> Array[BossFight.Debris]:
	var out: Array[BossFight.Debris] = LooseRoofView.landed(arena.roof)
	if arena.boss != null:
		out.append_array(arena.boss.debris)
	return out


func _for(radius: float) -> bool:
	var of: float = OF[kind][which][3]
	return is_nan(of) or nearest(kind, radius) == which


## Which of `kind`'s pictures a burst of `radius` has.
static func nearest(p_kind: int, radius: float) -> int:
	var best: int = 0
	var least: float = INF
	for i: int in OF[p_kind].size():
		var of: float = OF[p_kind][i][3]
		if absf(of - radius) < least:  # never NAN
			best = i
			least = absf(of - radius)
	return best
