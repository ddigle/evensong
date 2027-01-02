class_name OurRings3D
extends Node3D
## View only, through a camera whose picture is of whole dots (MapCam.dotted): the rings our own side has on the ground for longer than a blow, the blessing's
## and the healing mist's as long as they heal, the arrow rain's and the rockfall's till they land. The flat game's pictures of them were four to six dots thick
## there and brighter than a foe's warning, which has three. Each is a line of a dot or two as far out as it reaches (Arena.Zone.radius, Strike.radius), with what
## tells it from the others on it, and nothing inside. And the circle of a prayer under way (PrayerView), of dashes that creep round while one may still join,
## and how far the light of the altar that is carried would reach from where it would stand (AltarGhost), of short ones. And one ring that is the heretics': round
## a shrine for each who keeps it (ShrineWard.rings), whole and violet; it warns of nothing. It follows the ground; what stands before it hides it, below ground all but a faint line on the camera's side; a warning is over it.
## And what a blow of ours leaves on the ground while it is seen (BLOWS, our_blow.gdshader), in place of the flat game's strip of it (SkillVfx.GROUND); and the ring
## under an animal a snare can take. And what the foes' greatest blows leave there: the corrupted saint's slam, where what he threw landed, the beams of his cross
## (SaintView draws none of them then), and the front of what runs out of a bloated one; the fire the leader's staff leaves over its fan, and what burns under the
## flames of his circles (Burst3D.BLAZE).

enum Kind {BLESSING, MIST, RAIN, ROCKS, PRAYER, LIGHT, KEPT, SLAM, HEAVY, HOLY, RAIN_LANDS, ROCKS_LAND, OATH, TAUNT, TAKEN, SNARE,
	SAINT_SLAM, SAINT_LANDS, SACK, BEAM, SWEEP, BLAZE}

## Arena.BurstKind -> what of it is drawn here.
const BLOWS: Dictionary[int, Kind] = {Arena.BurstKind.SLAM: Kind.SLAM, Arena.BurstKind.HEAVY: Kind.HEAVY, Arena.BurstKind.HOLY: Kind.HOLY,
	Arena.BurstKind.RAIN: Kind.RAIN_LANDS, Arena.BurstKind.ROCKS: Kind.ROCKS_LAND, Arena.BurstKind.OATH: Kind.OATH, Arena.BurstKind.TAUNT: Kind.TAUNT,
	Arena.BurstKind.CAPTURE: Kind.TAKEN, Arena.BurstKind.BODY_BURST: Kind.SACK, Arena.BurstKind.BREATH: Kind.SAINT_SLAM}
## BossFight.Flash.what -> the same, for so many ticks as its strip had (SaintArt: eight frames, twenty in a second).
const FLASHES: Dictionary[StringName, Kind] = {&"slam": Kind.SAINT_SLAM, &"land": Kind.SAINT_LANDS}
const FLASH_TICKS: int = 24
const DISC_PX: float = 8.0  ## a blow's is on all of the ground within its circle: rows so far apart (a wide one's an eighth of its reach), to OVER_PX past that; so long are its pieces
const OVER_PX: float = 3.0

const UP: float = 0.035  ## over the ground (units)
## How far in and out of the rules' circle there is anything of it, in three rows, and how long a piece of it is (px): so finely it follows the ground.
const ROWS: Array[float] = [-10.0, -3.5, 3.0]
const PIECE_PX: float = 6.0
const FIRST: float = -100.0  ## drawn before all else that is laid on the ground (units farther than it is): what burns is over it (BurningGround3D)
const OVER_POOLS: float = -40.0  ## what the foes' leave: a pool (Pools3D.FIRST) lies there from the same tick on, as wide
const COMES: float = 8.0  ## ticks till it is all there
const GOES: float = 60.0  ## PROVISIONAL (by eye): and from so many before its end it fades, not to nothing: it heals on its last tick
const LAST: float = 0.5
const PRAYER: int = 1 << 40  ## the prayer's key: no zone has it and no strike
const LIGHT: int = 1 << 41
const KEPT: int = 1 << 42  ## and with where it lies and how wide it is, those of a kept shrine
const CREEPS: float = 0.25  ## of what its dashes have still to go (steps of PrayerView) so much in a frame: they go evenly, not by steps
const BLOW: int = 1 << 43  ## and with its id, a blow's
const SNARE: int = 1 << 44  ## and with the animal's id, one a snare can take
const FLASH: int = 1 << 45  ## and with its id, one of a boss's (FLASHES)
const BEAM: int = 1 << 46
const SWEEP: int = 1 << 47
const BLAZE: int = 1 << 48  ## and with its id, a circle's of the leader's
const SWEEP_TICKS: int = 18  ## as long as its strip (LeaderArt: six frames, three ticks each)
const LEVEL: int = 24  ## at so many places round it the ground is asked for its height: where all of it is level the ring is only moved

var _ground: Ground3D
var _look: ShaderMaterial
var _blow_look: ShaderMaterial
var _rings: Dictionary[int, MeshInstance3D] = {}  # by what it belongs to (key)
var _at: Dictionary[int, Vector3] = {}  # where each was laid and how wide (world px): the blessing goes with whom it is on, the altar's light grows with its tier
var _level: Dictionary[int, bool] = {}  # and whether on level ground
var _shift: int = 0  # the prayer's (PrayerView.shift) as last seen; how far its dashes have to go since, and have gone (steps)
var _creep: float = 0.0
var _crept: float = 0.0


func setup(data: WorldData, ground: Ground3D) -> void:
	_ground = ground
	_look = ShaderMaterial.new()
	_look.shader = View3D.shader("res://view3d/our_ring.gdshader")
	_look.set_shader_parameter(&"open_air", data.map_id == Config.MAP_SURFACE)
	if data.map_id != Config.MAP_SURFACE:
		var hidden: ShaderMaterial = ShaderMaterial.new()
		hidden.shader = View3D.shader("res://view3d/our_ring_behind.gdshader")
		_look.next_pass = hidden
	_blow_look = ShaderMaterial.new()
	_blow_look.shader = View3D.shader("res://view3d/our_blow.gdshader")


## Whether what a burst of `kind` leaves on the ground is drawn here.
static func has_blow(kind: int) -> bool:
	return MapCam.now.dotted and BLOWS.has(kind)


## `a`: the fight on the map shown (null: none); `cards`: who is drawn, for one that goes with him (null: it is where the rules have it, which is ahead of him);
## `prayer`: the circle round the altar (null: not on this map); `carried`: the altar he carries; `his`: how the boss is seen.
func follow(a: Arena, flat: Flat3D, cards: Cards3D = null, prayer: PrayerView = null, carried: AltarGhost = null,
		his: BossFightView = null) -> void:
	var seen: Dictionary[int, bool] = {}
	if prayer != null and prayer.shown and MapCam.now.dotted:
		var by: int = posmod(prayer.shift - _shift, PrayerView.DASH + PrayerView.GAP)
		_shift = prayer.shift
		if by <= 2:  # else the turns begin, and they stop where they are
			_creep += by
		_crept = lerpf(_crept, _creep, CREEPS)
		_show(PRAYER, Kind.PRAYER, prayer.centre, Config.PRAYER_CIRCLE_RADIUS_PX, _crept / (PrayerView.DASH + PrayerView.GAP), 1.0, seen)
	if carried != null and carried.is_visible_in_tree() and carried.rect.has_area() and MapCam.now.dotted:
		_show(LIGHT, Kind.LIGHT, AltarMove.centre_px(carried.rect), carried.radius, 0.0 if carried.allowed else 1.0, 1.0, seen)
	if a != null and MapCam.now.dotted:
		for z: Arena.Zone in a.zones:
			if Sent.flies(z):
				continue
			var since: int = z.age - (Sent.TICKS if z.kind == Arena.ZoneKind.MIST else 0)
			var fades: float = lerpf(LAST, 1.0, clampf((z.duration - z.age) / GOES, 0.0, 1.0))
			var goes: bool = z.kind == Arena.ZoneKind.BLESSING
			_show(z.id * 2, Kind.BLESSING if goes else Kind.MIST, cards.drawn_by(z.pos) if goes and cards != null else z.pos, z.radius, 0.0,
				minf((since + 1.0) / COMES, fades), seen)
		for s: Arena.Strike in a.strikes:
			var soon: float = clampf((s.age + 1.0) / maxi(s.delay, 1), 0.0, 1.0)
			_show(s.id * 2 + 1, Kind.RAIN if s.kind == Arena.StrikeKind.ARROWS else Kind.ROCKS, s.pos, s.radius, soon, minf((s.age + 1.0) / COMES, 1.0), seen)
		for b: Arena.Burst in a.bursts:
			if BLOWS.has(b.kind):
				_show(BLOW | b.id, BLOWS[b.kind], SkillVfx.lands(b), b.radius, (b.age + 0.5) / maxi(Config.SKILL_BURST_TICKS, 1), 1.0, seen)
		if a.boss != null:
			for f: BossFight.Flash in a.boss.flashes:
				if FLASHES.has(f.what) and f.age < FLASH_TICKS:
					_show(FLASH | f.id, FLASHES[f.what], f.pos, f.radius, (f.age + 0.5) / FLASH_TICKS, 1.0, seen)
			for m: BossFight.Beam in a.boss.beams:
				if m.struck:
					_show_beam(m, seen)
			for c: BossFight.Circle in a.boss.circles:
				if c.erupted and not c.pool:
					_show(BLAZE | c.id, Kind.BLAZE, c.pos, c.radius, (c.age - c.telegraph + 0.5) / maxi(c.show, 1), 1.0, seen)
			_show_sweep(a.boss.sim, his != null and his.boss != null and his.boss.mirrored(), seen)
		for c: CreatureSim in (a.herd.list if a.herd != null else [] as Array[CreatureSim]):
			if c.can_be_taken():
				var wide: float = c.num_f("hit_radius_px") + CreatureView.GLOW_MARGIN_PX
				_show(SNARE | c.id, Kind.SNARE, cards.animal(c) if cards != null else c.pos, wide, floorf(float(c.clock) / CreatureView.GLOW_STEP_TICKS), 1.0, seen)
		for r: Vector3 in ShrineWard.rings(a):
			_show(KEPT | int(r.y) << 21 | int(r.x) << 7 | int(r.z), Kind.KEPT, Vector2(r.x, r.y), r.z, 0.0, 1.0, seen)
	for k: int in _rings.keys():
		if not seen.has(k):
			_rings[k].queue_free()
			_rings.erase(k)
			_at.erase(k)
			_level.erase(k)
	if not seen.is_empty():
		var told: Array[ShaderMaterial] = [_look, _blow_look]
		if _look.next_pass != null:
			told.append(_look.next_pass)
		flat.tell_signs(told)


## Whether what he leaves on the ground is drawn here (SaintView).
static func draws() -> bool:
	return MapCam.now.dotted


func _show(key: int, kind: Kind, pos: Vector2, radius: float, soon: float, there: float, seen: Dictionary[int, bool]) -> void:
	seen[key] = true
	if not _rings.has(key):
		_rings[key] = _new(kind)
	var ring: MeshInstance3D = _rings[key]
	var was: Vector3 = _at.get(key, Vector3.INF)
	var now: Vector3 = Vector3(pos.x, pos.y, radius)
	if was != now:
		_at[key] = now
		var level: bool = _is_level(pos, radius) and (kind < Kind.SLAM or _is_level(pos, radius / 2.0))
		if not level or not _level.get(key, false) or was.z != radius:
			_lay(ring, pos, _disc(radius) if kind >= Kind.SLAM else _band(radius))
		ring.position = _ground.at(pos) + Vector3(0.0, UP, 0.0)
		_level[key] = level
	ring.set_instance_shader_parameter(&"kind", int(kind))
	ring.set_instance_shader_parameter(&"own", Vector4(BurningGround3D.phase(key), radius, soon, there))


func _new(kind: Kind) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = ArrayMesh.new()
	m.material_override = _blow_look if kind >= Kind.SLAM else _look
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.sorting_offset = OVER_POOLS if kind >= Kind.SAINT_SLAM else FIRST
	add_child(m)
	return m


## A beam that struck: the strip of ground it hurts on, and OVER_PX round that.
func _show_beam(b: BossFight.Beam, seen: Dictionary[int, bool]) -> void:
	var key: int = BEAM | b.id
	seen[key] = true
	if not _rings.has(key):
		var ring: MeshInstance3D = _new(Kind.BEAM)
		_rings[key] = ring
		var n: int = maxi(ceili(b.length / DISC_PX), 1)
		var wide: float = b.half_width + OVER_PX
		var off: PackedVector2Array = []
		var index: PackedInt32Array = []
		for i: int in n + 1:
			for side: float in [-wide, 0.0, wide] as Array[float]:
				off.append(Vector2(b.length * i / n, side))
			for k: int in 2 if i < n else 0:
				var o: int = i * 3 + k
				index.append_array([o, o + 1, o + 3, o + 1, o + 4, o + 3])
		_cut(ring, b.from, off, index, b.dir)
		ring.position = _ground.at(b.from) + Vector3(0.0, UP, 0.0)
		ring.set_instance_shader_parameter(&"kind", int(Kind.BEAM))
	_rings[key].set_instance_shader_parameter(&"own", Vector4(BurningGround3D.phase(key), b.length, (b.shown + 0.5) / maxi(b.show, 1), b.half_width))


## The fire over the fan of his staff's blow: it goes round as the staff went, the other way where he is drawn turned round.
func _show_sweep(b: BossSim, mirrored: bool, seen: Dictionary[int, bool]) -> void:
	if b == null or b.state != BossSim.State.ATTACK or b.attack != BossSim.Attack.CLEAVE or b.stunned():
		return
	var age: int = b.state_ticks - BossSim.strike_tick(b.attack)
	if age < 0 or age >= SWEEP_TICKS:
		return
	var reach: float = BossSim.attack_num(b.attack, "reach_px")
	var half: float = deg_to_rad(BossSim.attack_num(b.attack, "arc_deg")) / 2.0
	var share: float = (age + 0.5) / SWEEP_TICKS
	_show(SWEEP, Kind.SWEEP, b.pos, reach, share, 1.0, seen)
	_rings[SWEEP].set_instance_shader_parameter(&"own", Vector4(b.attack_dir.angle(), reach, share, -half if mirrored else half))


func _is_level(pos: Vector2, radius: float) -> bool:
	var high: float = _ground.height(pos)
	for i: int in LEVEL:
		if not is_equal_approx(_ground.height(pos + Vector2.from_angle(TAU * i / LEVEL) * radius), high):
			return false
	return true


static func _band(radius: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	for row: float in ROWS:
		out.append(radius + row)
	return out


static func _disc(radius: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = []
	var n: int = maxi(ceili((radius + OVER_PX) / maxf(DISC_PX, radius / 8.0)), 1)
	for i: int in n + 1:
		out.append((radius + OVER_PX) * i / n)
	return out


## The ground between the circles `rows` (px) round `pos`, which the ring is on; UV: how far (px) from the middle.
func _lay(m: MeshInstance3D, pos: Vector2, rows: PackedFloat32Array) -> void:
	var n: int = ceili(TAU * rows[-1] / (maxf(DISC_PX, rows[1]) if rows[0] == 0.0 else PIECE_PX))
	var uv: PackedVector2Array = []
	var index: PackedInt32Array = []
	for i: int in n + 1:
		var way: Vector2 = Vector2.from_angle(TAU * i / n)
		for k: int in rows.size():
			var off: Vector2 = way * rows[k]
			uv.append(off)
			if i < n and k < rows.size() - 1:
				var o: int = i * rows.size() + k
				index.append_array([o, o + 1, o + rows.size(), o + 1, o + rows.size() + 1, o + rows.size()])
	_cut(m, pos, uv, index)


## The ground in those triangles of the places `uv` (px) from `pos`, along `way` and to its right.
func _cut(m: MeshInstance3D, pos: Vector2, uv: PackedVector2Array, index: PackedInt32Array, way: Vector2 = Vector2.RIGHT) -> void:
	var middle: Vector3 = _ground.at(pos)
	var at: PackedVector3Array = []
	for off: Vector2 in uv:
		at.append(_ground.at(pos + way * off.x + way.orthogonal() * -off.y) - middle)
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = at
	parts[Mesh.ARRAY_TEX_UV] = uv
	parts[Mesh.ARRAY_INDEX] = index
	var mesh: ArrayMesh = m.mesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
