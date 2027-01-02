class_name DeepWarn
extends MultiMeshInstance3D
## What a fight writes on the ground, in a wide dungeon (Deep3D) and through a camera of whole dots (MapCam.dotted) everywhere (over()): the way of a bolt or a run, the reach of a swing, where fire, a pool or a pillar comes down, and a
## quiet ring round the player at this machine. When they show, how long and how far they reach are the fight's own (HereticSim, BossSim, BossFight): signs() reads them,
## and only the look is another one than the flat game's, whose drawing of the same rests while `tells`.
## What the flat game does not warn of on the ground, the knife's stab, has no sign here either.

const MOST: int = 96
const UP: float = 0.045  ## IMPL: over the floor (units); the shader draws it nearer still, over grave slabs
const PX: float = Ground3D.PX
const ROOM: float = 1.6  ## IMPL: what the glow round a shape needs (units)
## PROVISIONAL (by eye): the player's ring (px) and how strong it is.
const OWN_RING: float = 0.62 / PX
const OWN_STRENGTH: float = 0.62
const PRAYER_STRENGTH: float = 1.0  ## the gold ring's (Chapel.ring_px)
const LINK_STRENGTH: float = 0.75
const NOTCHES: float = 14.0  ## round a boss's circles
## PROVISIONAL (by eye): a short flash at the head of who begins to threaten, and again just before it lands: how high (px, a boss's), its size (units). One whose
## own picture says from where he shoots, spits or throws has it there (_threat).
const FLASH_UP: float = 17.0
const FLASH_UP_BOSS: float = 40.0
const FLASH_SIZE: Vector2 = Vector2(0.16, 0.26)
const NEARER: float = 0.16  ## IMPL: how much nearer than who threatens it is (units)
## PROVISIONAL (measured: desk-check crowd/grain.txt): from how wide a sign on (px, a radius or half a lane) the stones are seen in its tint: the saint's slam and
## the leader's swing. In the flask's and the run's they hid how full it is; of those between (a pillar's fall, the bloated one's burst) there is no picture yet.
const STONES_FROM: float = 34.0

## IMPL: over a land: into how many parts a sheet is cut each way to lie on a slope, and their turn among what is half clear: after
## the village's shafts of light (22), with AimMark3D, which gives way to them, and before what is about to be put down.
const PARTS: int = 23
const TURN: int = 23

## While the picture shown has these signs: HereticKindsView, BossFightView and SaintView leave theirs out.
static var tells: bool = false

var under: ShaderMaterial  ## the dark under all the signs, laid before their light
var star: ShaderMaterial  ## the flashes, over both and over the folk
var warns: bool = false  ## something threatens now: there is more than quiet rings
var mask: WarnMask  ## over a land (over()): what gives way to them there
var _high: Image  # how high the land is (Ground3D.heights), null: it is flat
var _land: ImageTexture
var _lies: Rect2  # where that is (px)


func _init() -> void:
	name = &"DeepWarn"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = sheet
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	var look: ShaderMaterial = DeepLook.material("warn")
	look.render_priority = 3
	look.set_shader_parameter(&"wide", STONES_FROM * PX)
	material_override = look
	under = DeepLook.material("warn_under")
	under.render_priority = 2
	look.next_pass = under
	star = DeepLook.material("warn_star")
	star.render_priority = look.render_priority
	under.next_pass = star


## The map's size (units): the signs are anywhere on it.
func setup(size: Vector2) -> void:
	custom_aabb = AABB(Vector3(0, -1, 0), Vector3(size.x, 6, size.y))


## Over a land instead of a wide dungeon's floor: as `ground` rises and falls, after the trees' shade and the shafts of light that are laid over the whole picture, and what
## stands or lies there gives way to it.
func over(ground: Ground3D) -> void:
	mask = WarnMask.new()
	add_child(mask)
	(multimesh.mesh as PlaneMesh).subdivide_width = PARTS
	(multimesh.mesh as PlaneMesh).subdivide_depth = PARTS
	var look: ShaderMaterial = material_override
	look.render_priority = TURN + 1
	under.render_priority = TURN
	star.render_priority = look.render_priority
	look.set_shader_parameter(&"grain", 0.0)
	setup(Vector2.ONE * 4096.0)
	_high = ground.heights()
	if _high == null:
		return
	_lies = Rect2(ground.origin, ground.size)
	for r: Rect2 in ground.decks:
		_planks(r)
	_land = ImageTexture.create_from_image(_high)
	var from: Vector3 = ground.rest(_lies.position)
	var wide: Vector3 = ground.rest(_lies.end) - from
	for part: ShaderMaterial in [look, under, star] as Array[ShaderMaterial]:
		part.set_shader_parameter(&"land", _land)
		part.set_shader_parameter(&"land_at", Vector4(from.x, from.z, wide.x, wide.z))


## Planks have come to lie over `r` (px; Ground3D.decks).
func raised(r: Rect2) -> void:
	if _high != null:
		_planks(r)
		_land.update(_high)


func _planks(r: Rect2) -> void:
	var dot: Vector2 = _lies.size / Vector2(_high.get_size() - Vector2i.ONE)
	var on: Rect2i = Rect2i(Rect2((r.position - _lies.position) / dot, r.size / dot).grow(1.0)).intersection(Rect2i(Vector2i.ZERO, _high.get_size()))
	for y: int in range(on.position.y, on.end.y):
		for x: int in range(on.position.x, on.end.x):
			_high.set_pixel(x, y, Color(maxf(_high.get_pixel(x, y).r, Ground3D.DECK_TOP / PX), 0.0, 0.0))


## What it lies on (DeepLook.under_signs): the light alone takes its drawing, the dark is the same everywhere.
func lies_on(ground: Dictionary[StringName, Variant]) -> void:
	for k: StringName in ground:
		(material_override as ShaderMaterial).set_shader_parameter(k, ground[k])


## `a`: the fight on the map shown (null: none); `me`: the feet of the player at this machine (INF: nobody); `lit`: whether the light of the skills'
## pictures lies about (CastFx.lit): the signs hide more of it than of the bare stones; `ringed`: whether his ring is drawn here (else it is AimMark3D's).
func follow(a: Arena, me: Vector2, lit: float = 0.0, ringed: bool = true) -> void:
	for part: ShaderMaterial in [material_override, under] as Array[ShaderMaterial]:
		part.set_shader_parameter(&"lit", lit)
	var all: Array[DeepSign] = []
	if a != null:
		all = signs(a)
	warns = all.size() > (1 if a != null and HereticKindsView.at_prayer(a) != null else 0)
	if mask != null:
		mask.show_all(all)
	if me != Vector2.INF and ringed:
		all.append(DeepSign.ring(me, OWN_RING))
	if all.size() > MOST:
		all = foremost(all, me)
	var n: int = all.size()
	for i: int in n:
		_lay(i, all[i])
	multimesh.visible_instance_count = n


## The MOST of `all` that matter most to who stands at `me`: a boss's, then the nearest.
static func foremost(all: Array[DeepSign], me: Vector2) -> Array[DeepSign]:
	var out: Array[DeepSign] = all.duplicate()
	var at: Vector2 = Vector2.ZERO if me == Vector2.INF else me
	out.sort_custom(func(a: DeepSign, b: DeepSign) -> bool: return a.great if a.great != b.great else a.at.distance_squared_to(at) < b.at.distance_squared_to(at))
	out.resize(mini(out.size(), MOST))
	return out


# --- what the fight threatens --------------------------------------------------------------------------------------------------------------

static func signs(a: Arena) -> Array[DeepSign]:
	var out: Array[DeepSign] = []
	for f: Arena.Flask in a.bombs:
		out.append(DeepSign.circle(f.target + Vector2(0.0, Config.FEET_HEIGHT / 2.0), HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px"),
			until_it_burns(f.origin.distance_to(f.target), 1.0, f.progress())))
	for h: HereticSim in a.heretics:
		if h.swell() > 0.0:
			out.append(DeepSign.circle(h.pos, h.num("burst_radius_px"), h.swell()))
		for m: Vector3 in a.trick_marks(h):
			var s: DeepSign = DeepSign.circle(Vector2(m.x, m.y), m.z, h.trick_fill())
			_add(out, DeepSign.link(h.pos, s))
			out.append(s)
		if h.telegraphing():
			_heretic(out, a, h)
	for pool: Arena.Fire in a.pools:
		if pool.rising():
			var s: DeepSign = DeepSign.circle(pool.pos, pool.radius, pool.risen())
			s.great = pool.great()  # as the saint's slam
			out.append(s)
	if a.boss != null and a.boss.sim != null:
		_boss(out, a.boss)
	if a.roof != null:
		for site: Vector2i in a.roof.falls:
			var left: int = a.roof.left(site)
			if left > 0:  # as a pillar of the leader's
				var s: DeepSign = DeepSign.circle(LooseRoof.middle(site), LooseRoof.radius_px(), 1.0 - float(left) / Config.ROOF_WARN_TICKS)
				s.great = true
				out.append(s)
	var prays: HereticSim = HereticKindsView.at_prayer(a)
	if prays != null:
		out.append(DeepSign.ring(prays.pos, HereticKindsView.ring_at_prayer(a), true))
	return out


static func _heretic(out: Array[DeepSign], a: Arena, h: HereticSim) -> void:
	var fill: float = float(h.state_ticks) / maxi(h.telegraph(), 1)
	match h.kind:
		HereticSim.CROSSBOW:
			for dir: Vector2 in Arena.shot_dirs(h):
				out.append(_bolt(a, h, dir, fill))
		HereticSim.ROOT:
			for dir: Vector2 in Arena.spit_dirs(h):
				out.append(_bolt(a, h, dir, fill))
		HereticSim.FIREBOMB:
			if h.ring:
				_threat(out, a, h, fill)
				return  # its ring (signs)
			var at: Vector2 = Arena.bomb_spot(h.pos, h.attack_at)
			var s: DeepSign = DeepSign.circle(at, h.num("fire_radius_px"), until_it_burns(h.pos.distance_to(at), fill, 0.0))
			_add(out, DeepSign.link(h.pos, s))
			out.append(s)
		HereticSim.FLAGELLANT, HereticSim.HOUND:
			out.append(DeepSign.run(h.pos, h.attack_dir, HereticKindsView.reach(a, h.pos, h.attack_dir, h.num("charge_px"), true), h.num("hit_radius_px"), fill))
		HereticSim.BLOATED:
			pass  # its swelling (signs)
		_:
			return
	_threat(out, a, h, fill)


## The wind-up and the flask's flight together, of which these shares are over.
static func until_it_burns(far: float, wound_up: float, flown: float) -> float:
	var wind_up: float = HereticSim.kind_num(HereticSim.FIREBOMB, "telegraph")
	var flight: float = far / Config.THROW_SPEED * Config.NET_TICK_RATE
	return (wind_up * wound_up + flight * flown) / (wind_up + flight)


## The bolt flies a body's height over this line, from feet to feet.
static func _bolt(a: Arena, h: HereticSim, dir: Vector2, fill: float) -> DeepSign:
	return DeepSign.line(h.pos, dir, HereticKindsView.reach(a, Combat.body_point(h.pos), dir, h.num("bolt_range_px"), false), fill)


static func _boss(out: Array[DeepSign], fight: BossFight) -> void:
	var from: int = out.size()
	for p: BossFight.Pillar in fight.pillars:
		if p.falling >= 0 and not p.fallen:
			out.append(DeepSign.circle(p.centre(), p.fall_radius, 1.0 - float(p.falling) / maxf(Config.BOSS_PILLARS["telegraph_ticks"], 1.0)))
	for c: BossFight.Circle in fight.circles:
		if not c.erupted:
			var s: DeepSign = DeepSign.circle(c.pos, c.radius, float(c.age) / maxi(c.telegraph, 1))
			_add(out, DeepSign.link(fight.sim.pos, s))
			out.append(s)
	for m: BossFight.Beam in fight.beams:
		if not m.struck:
			out.append(DeepSign.lane(m.from + Vector2(0.0, Config.FEET_HEIGHT / 2.0), m.dir, m.length, m.half_width, float(m.age) / maxi(m.telegraph, 1)))
	var b: BossSim = fight.sim
	if b.state == BossSim.State.ATTACK and not b.stunned():
		var strike: int = BossSim.strike_tick(b.attack)
		var fill: float = float(b.state_ticks) / maxi(strike, 1)
		if b.state_ticks < strike:
			match BossSim.like(b.attack):
				BossSim.Attack.CLEAVE:
					out.append(DeepSign.arc(b.pos, b.attack_dir, BossSim.attack_num(b.attack, "reach_px"), BossSim.attack_num(b.attack, "arc_deg"), fill))
				BossSim.Attack.VOLLEY:
					for dir: Vector2 in b.volley_dirs:
						out.append(DeepSign.line(b.pos, dir, fight.beam_reach(Combat.body_point(b.pos), dir, BossSim.attack_num(b.attack, "range_px")), fill))
				BossSim.Attack.SLAM:
					out.append(DeepSign.circle(b.pos, BossSim.attack_num(b.attack, "radius_px"), fill))
			_flash(out, b.pos, FLASH_UP_BOSS, fill)
	for i: int in range(from, out.size()):
		out[i].great = true


static func _add(out: Array[DeepSign], s: DeepSign) -> void:
	if s != null:
		out.append(s)


## The flash of `h`: at the bow, the mouth or the bottle, where that is seen (a height in a picture of whole dots: Stuck3D's `rises`).
static func _threat(out: Array[DeepSign], a: Arena, h: HereticSim, fill: float) -> void:
	var from: Vector2 = HereticKindsView.threatens(a, h)
	var cam: MapCam = MapCam.now
	if from == Vector2.INF:
		_flash(out, h.pos, FLASH_UP, fill)
	else:
		_flash(out, h.pos + cam.on_map(Vector2(from.x, 0.0)), -from.y / (cos(cam.angle) if cam.dotted else cam.rise), fill)


static func _flash(out: Array[DeepSign], at: Vector2, up: float, fill: float) -> void:
	var f: float = maxf(smoothstep(0.0, 0.10, fill) * (1.0 - smoothstep(0.16, 0.42, fill)), 0.75 * smoothstep(0.80, 0.90, fill))
	if f > 0.02:
		out.append(DeepSign.flash(at, up, FLASH_SIZE.x + FLASH_SIZE.y * f))


# --- how it is drawn (warn.gdshader) ---------------------------------------------------------------------------------------------------------

func _lay(i: int, s: DeepSign) -> void:
	var wide: float = s.wide * PX
	var long: float = s.length * PX
	var middle: Vector2 = s.at * PX + s.dir * long / 2.0
	var size: Vector2 = Vector2.ONE * (wide * 2.0 + ROOM)
	var second: float = 0.0
	var strength: float = 1.0
	match s.shape:
		DeepSign.Shape.LINE, DeepSign.Shape.LANE, DeepSign.Shape.LINK:
			size += s.dir.abs() * long
			second = float(s.round_ends)
			strength = LINK_STRENGTH if s.shape == DeepSign.Shape.LINK else 1.0
		DeepSign.Shape.ARC:
			second = cos(deg_to_rad(s.arc_deg / 2.0))
		DeepSign.Shape.CIRCLE:
			second = NOTCHES if s.great else 0.0
		DeepSign.Shape.RING:
			strength = PRAYER_STRENGTH if s.fill > 0.5 else OWN_STRENGTH
		DeepSign.Shape.FLASH:  # upright, before the figure
			wide = s.wide * (1.5 if s.great else 1.0)
			size = Vector2.ONE * 1.2
	var at: Transform3D = Transform3D(Basis.from_scale(Vector3(size.x, 1.0, size.y)), Vector3(middle.x, UP, middle.y))
	if s.shape == DeepSign.Shape.FLASH:
		at = flash_lies(MapCam.now, s, size)
	multimesh.set_instance_transform(i, at)
	multimesh.set_instance_custom_data(i, Color(s.shape, s.fill, wide, second))
	multimesh.set_instance_color(i, Color(s.dir.x, s.dir.y, long, strength))


## The sheet of `size` that flash `s` is on, a little nearer than who stands there: upright; square to the look where the picture is of whole dots, or the ground
## turned under it would show it from its side and its dots narrower than one.
static func flash_lies(cam: MapCam, s: DeepSign, size: Vector2) -> Transform3D:
	var right: Vector3 = cam.turned(Vector3.RIGHT) if cam.dotted else Vector3.RIGHT
	var back: Vector3 = cam.back() if cam.dotted else Vector3.BACK
	return Transform3D(Basis(right * size.x, back, right.cross(back) * size.y), Vector3(s.at.x, s.up, s.at.y) * PX + back * NEARER)
