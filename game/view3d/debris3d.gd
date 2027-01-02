class_name Debris3D
extends Node3D
## View only: what flies when a wall changes (GameWorld.apply_edit): bits of stone where a rock takes a hit or breaks and where a built wall comes down
## (an ore's in its own colour) or a shrine breaks, dust along the foot of what goes up or down. Told by the edits alone, so every player sees it.

## PROVISIONAL (by eye): how many bits a hit and a break throw, how many tiles from the player it is seen, how many bursts begin in one frame.
const HIT_BITS: int = 4
const BREAK_BITS: int = 16
const DUST: int = 16
const NEAR_TILES: float = 18.0
const AT_ONCE: int = 6
## PROVISIONAL (by eye): the least HP at once that shows motes, how many, their light's colour, size and time (s).
const MEND_LEAST: int = 5  # the altar's slow mending, a point at a time, shows its number only
const MEND_BITS: int = 18
const MEND_LIGHT: Color = Color(0.85, 1.0, 0.5)
const MEND_GLOW: float = 0.22
const MEND_SEC: float = 0.7
## In whole dots they are small crosses and grains of light that rise slower on either side of him, so far (units) from his middle: none goes up before his face.
## PROVISIONAL (by eye).
const MEND_SEC_FINE: float = 1.1
const MEND_ASIDE: float = 0.55
const ROCK: Color = Color(0.5, 0.4, 0.3)
const ROCK_2: Color = Color(0.42, 0.4, 0.42)  # the second dungeon's
const BUILT: Color = Color(0.6, 0.55, 0.53)
## PROVISIONAL (by eye): how many bits a field throws, from how far up (units), and their colours.
const FIELD_BITS: int = 9
const FIELD_UP: float = 0.15
const EARTH: Color = Color(0.5, 0.33, 0.2)
const WATER: Color = Color(0.5, 0.72, 0.86)
const LEAF: Color = Color(0.4, 0.58, 0.22)
## What flies off a thing picked where it grew or lay (WorldItems.GATHERABLES): a herb's leaves, a mushroom's and a stone's own colour (its picture's mean).
const PICKED: Dictionary[StringName, Color] = {&"wild_healing": LEAF, &"wild_buff": Color(0.55, 0.44, 0.1), &"wild_poison": Color(0.46, 0.44, 0.08),
	&"herb_clump": LEAF, &"mushroom_a": Color(0.75, 0.65, 0.49), &"mushroom_b": Color(0.53, 0.32, 0.18), &"mushroom_c": Color(0.75, 0.35, 0.1),
	&"mushroom_d": Color(0.62, 0.49, 0.35), &"mushroom_ash": Color(0.45, 0.44, 0.45), &"stone_a": Color(0.47, 0.41, 0.35),
	&"stone_b": Color(0.36, 0.35, 0.35), &"stone_c": Color(0.45, 0.4, 0.34), &"stone_mossy": Color(0.32, 0.37, 0.16),
	&"stone_veined": Color(0.41, 0.35, 0.45), &"stone_mould": Color(0.58, 0.61, 0.52)}
## PROVISIONAL (by eye): what is picked or cut throws so many, so much lighter than the thing itself (0..1 of the way to white: on bare ground its own
## colour is lost), from so far up (units), for so long (s). They are up as the thing itself has left for the hand (Takes3D).
const TAKEN_BITS: int = 12
const TAKEN_LIGHT: float = 0.2
const TAKEN_UP: float = 0.3
const TAKEN_SEC: float = 0.6
## PROVISIONAL (by eye): how much dust a dash leaves at a time (half of it in the armour that makes it lighter), and how far apart (px).
const DASH_DUST: int = 6
const DASH_GAP: float = 9.0
## PROVISIONAL (by eye): one struck down throws so many bits (a creature half), from how far up (units), in such colours; of more in one frame (a
## judgement on a pack), and of more that fly at a time (SHED_SEC s), only so many do: the rest only slide (Fall).
static var shed_bits: int = 9
const SHED_UP: float = 0.75
const SHED_SEC: float = 0.6
const SHED_AT_ONCE: int = 4
static var shed_most: int = 8
const CLOTH: Color = Color(0.56, 0.42, 0.38)
const FUR: Color = Color(0.72, 0.6, 0.45)
## PROVISIONAL (by eye): what keys 1, 2 and R strike out of the ground: bits, dust, the bits' colour. Fewer than a choice skill's (Casts3D: 60 and more),
## low, so that they hide no foe, for so long (s); of more at a time only so many do. An arc's fly on along its aim, a circle's hop up all over it.
const LANDS: Dictionary[int, Array] = {Arena.BurstKind.CRUSH: [10, 8, EARTH], Arena.BurstKind.HEAVY: [12, 10, ROCK], Arena.BurstKind.SWEEP: [10, 6, LEAF],
	Arena.BurstKind.SLAM: [16, 14, EARTH], Arena.BurstKind.RAIN: [10, 10, EARTH], Arena.BurstKind.ROCKS: [18, 16, ROCK]}
const LANDS_SEC: float = 0.6
static var lands_most: int = 4
const LANDS_AT: float = 0.65  # how far along an arc's reach its blow meets the ground
const DARK: Color = Color(0.3, 0.24, 0.27)  # a shrine's
const WOOD: Color = Color(0.45, 0.31, 0.18)
## What stops: an arrow knocks CHIPS bits off a wall or a trunk; a bolt of light goes to so many shards on a wall, and to so many where its way is over,
## gone in SHARDS_SEC. Fewer, smaller and darker than what a hit shows (○: it must not look like one). PROVISIONAL (by eye).
const CHIPS: int = 3
const CHIPS_FAR: int = 2  # of them out into the room, seen before its floor and not before the wall
const FRESH: float = 1.45  # how much lighter than what it comes off: it is newly broken
const CHIPS_SEC: float = 0.4
const SHARDS: int = 5
const SHARDS_SPENT: int = 3
const SHARDS_SEC: float = 0.28
const SHARDS_EDGE: int = 2  # a crossbow's that the altar's light stopped: so many to each side, along the light's edge
const SHARD: Color = Color(0.86, 0.6, 0.22)
const SHARD_GLOW: Color = Color(0.86, 0.66, 0.34)  # what it throws on the wall
const SHARD_LIGHT: float = 0.16
const SHRINES: Dictionary[int, int] = {WorldData.PLACEABLE_SHRINE: WorldData.PLACEABLE_SHRINE_BROKEN, WorldData.PLACEABLE_ASH_SHRINE: WorldData.PLACEABLE_ASH_SHRINE_BROKEN}
## What a player puts down and takes up again.
const THINGS: Array[int] = [WorldData.PLACEABLE_TORCH, WorldData.PLACEABLE_ALCHEMY, WorldData.PLACEABLE_WORKBENCH, WorldData.PLACEABLE_ANVIL,
	WorldData.PLACEABLE_CHEST, WorldData.PLACEABLE_LANTERN, WorldData.PLACEABLE_LANTERN_OUT, WorldData.PLACEABLE_CIRCLE, WorldData.PLACEABLE_RELIC]
const ORES: Array[Color] = [ROCK, Color(0.85, 0.42, 0.2), Color(0.62, 0.66, 0.74), Color(0.86, 0.88, 0.95), Color(0.86, 0.88, 0.95)]  # by Walls.ORE_*

## In a picture of whole dots a wall that breaks comes down in lumps (Burst3D.WALL), as light as newly broken stone is: a row of them for each stone. So many ticks
## (PROVISIONAL, by eye), and no sooner than the wall itself is gone from the picture: a wide dungeon is built anew on other threads (DeepWork: 7 or 8 ticks),
## and the bits flew inside a wall that stood. After so many it comes down all the same.
const STONES: Array[Color] = [ROCK, ROCK_2, BUILT]
const FALL_TICKS: int = 40
const HELD_TICKS: int = 60
const PICKED_TICKS: int = 26
const PICK_TILES: float = 5.0  ## a miner's swing takes three tiles by three, away from him
const FOOTING: float = 1.3  ## PROVISIONAL (by eye): tiles down; the rock of a wide dungeon has stones at its foot, and its lumps come down on those

enum Kind { NONE, HIT, BREAK, PUT }

var ground: Ground3D
var _frame: int = -1
var _now: int = 0
## The walls that come down, or have been broken and still stand in the picture.
var falls: Array[Crumble] = []
var _sheds: Array[Vector2i] = []  # the frame and the time (ms) of those that still fly
var _lands: PackedInt32Array = []  # when each skill's that still fly began (ms)
var _dashed: Dictionary[int, Vector2] = {}  # where each that dashes left dust last, by its instance id
static var _bits: ParticleProcessMaterial  # kept, so that no shader is made anew in a fight
static var _hops: ParticleProcessMaterial  # the same, lower: a field's
static var _flung: ParticleProcessMaterial  # the same, one way: off one struck down
static var _round: Dictionary[int, Array] = {}  # by how far a circle reaches (px): its bits' and its dust's
static var _picks: ParticleProcessMaterial  # higher and wider: what is taken off the ground
static var _box: BoxMesh
static var _dust: ParticleProcessMaterial
static var _puff: QuadMesh
static var _ash: ParticleProcessMaterial
static var _flake: QuadMesh
static var _chip: ParticleProcessMaterial  # _flung out of one point
static var _chip_far: ParticleProcessMaterial
static var _shard: ParticleProcessMaterial
static var _along: ParticleProcessMaterial  # _shard to one side
static var _gleam: QuadMesh
static var _mend: ParticleProcessMaterial
static var _mote: QuadMesh
static var _mend_beside: ParticleProcessMaterial
static var _quads: Dictionary[int, QuadMesh] = {}  # _fine


## What the edit of a WALL value `was` into `now` shows (a door opened or closed: nothing).
static func kind_of(was: int, now: int) -> Kind:
	var a: int = was & Walls.KIND_MASK
	var b: int = now & Walls.KIND_MASK
	if a == b:
		return Kind.HIT if Walls.is_wall_kind(a) and not Walls.is_built_kind(a) and (now >> Walls.HITS_SHIFT) > (was >> Walls.HITS_SHIFT) else Kind.NONE
	if Walls.is_wall_kind(a) and not Walls.is_wall_kind(b):
		return Kind.BREAK
	return Kind.PUT if Walls.is_built_kind(b) and not Walls.is_built_kind(a) else Kind.NONE


## Where (world px) something flies up from what grows on tile `c`: a little before its foot, where that is at the lower edge; else from the foot (Cards3D.foot_on).
static func on_tile(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5 if MapCam.now.dotted else 0.7)) * Config.TILE


## World `w` took edit `e`; the cell was `was` before.
static func edited(w: GameWorld, e: EditLog.WorldEdit, was: int) -> void:
	var v: View3D = View3D.live
	if v == null or v.debris == null or v.world != w or e.kind != EditLog.Kind.CELL:
		return
	var at: Vector2 = (Vector2(e.cell) + Vector2(0.5, 1.6)) * Config.TILE  # where it stood
	var before: Vector2 = at + Vector2(0.0, 0.5 * Config.TILE)  # its face, two tiles down
	if v.main.player == null or Ground3D.on_screen(MapCam.now.in_picture(v.main.player.position - at)).length() > NEAR_TILES * Config.TILE:
		return
	if v.grows != null:
		v.grows.edited(v, e, was)
	if e.layer == WorldData.Layer.ORE and was > Walls.ORE_NONE and e.value == Walls.ORE_NONE:
		if MapCam.now.dotted:
			v.debris.fall_of(e.cell).ore = ORES[mini(was, ORES.size() - 1)]
		else:
			v.debris.burst(at, HIT_BITS * 2, ORES[mini(was, ORES.size() - 1)], false)
	elif e.layer == WorldData.Layer.PLACEABLE:
		if SHRINES.get(was, -1) == e.value:
			v.debris.burst(at, BREAK_BITS, DARK, true)
		elif THINGS.has(was) != THINGS.has(e.value):
			v.debris.burst((Vector2(e.cell) + Vector2(0.5, 1.0)) * Config.TILE, 0, DARK, true)
	elif takes(e, was):
		v.debris.taken(on_tile(e.cell), field_colour(e, was))
	elif field_colour(e, was).a > 0.0:
		v.debris.burst(on_tile(e.cell), FIELD_BITS, field_colour(e, was), false, FIELD_UP, true)
	elif e.layer == WorldData.Layer.WALL:
		var built: bool = Walls.is_built_kind(was & Walls.KIND_MASK)
		var stone: Color = BUILT if built else ROCK_2 if Config.look_of(w.data.map_id) == Config.MAP_DUNGEON2 else ROCK
		var depth: float = depth_of(w.data, not built and not Walls.is_built_kind(e.value & Walls.KIND_MASK))
		before.y -= (2.0 - depth) * Config.TILE
		match kind_of(was, e.value):
			Kind.HIT:
				v.debris.burst(before, HIT_BITS, stone, false)
			Kind.BREAK:
				if MapCam.now.dotted and (was & Walls.KIND_MASK) not in [Walls.KIND_DOOR, Walls.KIND_DOOR_OPEN]:
					var f: Crumble = v.debris.fall_of(e.cell)
					f.stone = STONES.find(stone)
					f.at.y = (e.cell.y + maxf(depth, FOOTING)) * Config.TILE
					f.small = not built and picked(v.main.players_on(w.data.map_id), e.cell)
					v.debris.burst(before, HIT_BITS, stone, false)
				else:
					v.debris.burst(at, BREAK_BITS, WOOD if MapCam.now.dotted else stone, true)  # (in whole dots: a door)
			Kind.PUT:
				v.debris.burst(before, 0, stone, true)


## How many tiles down from the north edge of its tile the face of a wall stands: it goes over the tile below too, but the `rock` of a wide dungeon (Deep3D) ends with its own
## (the other looks keep to two).
static func depth_of(d: WorldData, rock: bool) -> float:
	return 1.0 if rock and MapCam.now.dotted and Deep3D.is_drawn(d) else 2.0


## Whether one of `who` swings a pickaxe at tile `c` of rock: he brings down tile after tile, so each falls lower and sooner than what a foe breaks.
static func picked(who: Array[Player], c: Vector2i) -> bool:
	return who.any(func(p: Player) -> bool: return p.action_anim == RigData.Anim.PICKAXE and p.sim_position.distance_to((Vector2(c) + Vector2(0.5, 1.0)) * Config.TILE) < PICK_TILES * Config.TILE)


## The fall of the wall at tile `c`, just broken.
func fall_of(c: Vector2i) -> Crumble:
	for f: Crumble in falls:
		if f.cell == c and not f.down:
			return f
	var f: Crumble = Crumble.new()
	f.cell = c
	f.at = (Vector2(c) + Vector2(0.5, 2.0)) * Config.TILE
	falls.append(f)
	return f


## Every frame, after the dungeon's own picture (`deep`; null: another's, which is right at once): what is gone from it comes down. Whether any begins to now.
func follow(deep: Deep3D) -> bool:
	var now: int = Engine.get_physics_frames()
	var any: bool = false
	for i: int in range(falls.size() - 1, -1, -1):
		var f: Crumble = falls[i]
		if f.down:
			if f.age() >= f.ticks():
				falls.remove_at(i)
		elif deep == null or f.stone == STONES.find(BUILT) or not deep.still_stands(f.cell) or now - f.told > HELD_TICKS:
			f.down = true
			f.began = now
			any = true
			if f.ore.a > 0.0:
				burst(f.at, HIT_BITS * 2, f.ore, false)
	return any


## What flies up when a field is worked: earth from the hoe, water from the can, leaves from the sickle, and what is picked off the ground (PICKED);
## clear: nothing (it dries; it is sown or grows: Grows3D).
static func field_colour(e: EditLog.WorldEdit, was: int) -> Color:
	if e.layer == WorldData.Layer.FLOOR and e.value == Terrain.SOIL and was == Terrain.GRASS:
		return EARTH
	if e.layer == WorldData.Layer.VEGETATION:
		var before: Farming.Field = Farming.Field.of(was)
		var after: Farming.Field = Farming.Field.of(e.value)
		if e.value == 0 and before == null:
			return PICKED.get(WorldItems.gatherable_for(was), Color.TRANSPARENT)
		if before != null and before.kind != Farming.KIND_NONE and (after == null or after.kind == Farming.KIND_NONE):
			return LEAF
		if after != null and after.wet and (before == null or not before.wet and before.kind == after.kind and before.stage == after.stage):
			return WATER
	return Color.TRANSPARENT


## Whether edit `e` picks or cuts what grew or lay there.
static func takes(e: EditLog.WorldEdit, was: int) -> bool:
	return e.layer == WorldData.Layer.VEGETATION and Takes3D.grows(was) and not Takes3D.grows(e.value) and field_colour(e, was).a > 0.0


## The colour of the bits of a thing that is `c` itself.
static func lit(c: Color) -> Color:
	var asked: float = CliOptions.current().test_bits_light
	return c.lerp(Color.WHITE, asked if asked >= 0.0 else TAKEN_LIGHT)


## A thing of colour `c` is taken off the ground at world px `at`.
func taken(at: Vector2, c: Color) -> void:
	if not _may():
		return
	if _bits == null:
		_make()
	_tint(_once(TAKEN_BITS, TAKEN_SEC, _picks, _fine(View3D.Bit.CHIP, _box), ground.at(at) + Vector3(0.0, TAKEN_UP, 0.0)), lit(c))


static func _tint(bits: GPUParticles3D, colour: Color) -> void:
	var c: Color = colour.srgb_to_linear()
	bits.set_instance_shader_parameter(&"tint", Vector3(c.r, c.g, c.b))


## Makes what the first of each kind would make in the middle of a fight.
func ready_all() -> void:
	if _bits == null:
		_make()


## `n` bits of `stone` and (`dusty`) dust before the wall whose foot is at world px `at`.
func burst(at: Vector2, n: int, stone: Color, dusty: bool, up: float = 0.8, small: bool = false) -> void:
	if not _may():
		return
	if _bits == null:
		_make()
	var foot: Vector3 = ground.at(at)
	if n > 0:
		_tint(_once(n, 0.45 if small else 0.7, _hops if small else _bits, _fine(View3D.Bit.CHIP, _box), foot + Vector3(0.0, up, 0.0)), stone)
	if dusty:
		_dim(_puff)
		_once(DUST, 0.75, _dust, _fine(View3D.Bit.DUST, _puff), foot + Vector3(0.0, 0.15, 0.1))


## Whether one more may begin in this frame.
func _may() -> bool:
	var f: int = Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_now = 0
	_now += 1
	return _now <= AT_ONCE


## A corpse at world px `at` falls to ash: flakes that the wind takes.
func ash(at: Vector2) -> void:
	if not _may():
		return
	if _bits == null:
		_make()
	_dim(_flake)
	_once(14, 1.3, _ash, _fine(View3D.Bit.ASH, _flake), ground.at(at) + Vector3(0.0, 0.2, 0.0), 0.35)


## Bits (`cloth`: a heretic's, else a creature's) fly from one struck down at world px `at` along `way` (length 1), and dust from under it.
func shed(at: Vector2, way: Vector2, cloth: bool) -> void:
	var f: int = Engine.get_process_frames()
	var now: int = Time.get_ticks_msec()
	while not _sheds.is_empty() and now - _sheds[0].y > roundi(SHED_SEC * 1000.0):
		_sheds.pop_front()
	if _sheds.size() >= shed_most or _sheds.size() >= SHED_AT_ONCE and _sheds[-SHED_AT_ONCE].x == f or _far(at):
		return
	_sheds.append(Vector2i(f, now))
	if _bits == null:
		_make()
	var foot: Vector3 = ground.at(at)
	var turn: float = _turn(way)
	var p: GPUParticles3D = _once(shed_bits if cloth else ceili(shed_bits / 2.0), SHED_SEC, _flung, _fine(View3D.Bit.ASH, _box), foot + Vector3(0.0, SHED_UP if cloth else SHED_UP / 2.0, 0.0))
	p.rotation.y = turn
	_tint(p, CLOTH if cloth else FUR)
	if not View3D.cheap():
		_dim(_puff)
		_once(DASH_DUST, 0.5, _dust, _fine(View3D.Bit.DUST, _puff), foot + Vector3(0.0, 0.1, 0.05)).rotation.y = turn


## Skill burst `b` lands (LANDS): earth and dust fly from where it struck.
func land(b: Arena.Burst) -> void:
	var now: int = Time.get_ticks_msec()
	while not _lands.is_empty() and now - _lands[0] > roundi(LANDS_SEC * 1000.0):
		_lands.remove_at(0)
	if b.blow or not LANDS.has(b.kind) or _lands.size() >= lands_most or _far(b.pos):
		return
	_lands.append(now)
	if _bits == null:
		_make()
	var n: int = LANDS[b.kind][0]
	var dusty: int = LANDS[b.kind][1]
	var colour: Color = LANDS[b.kind][2]
	var how: Array[ParticleProcessMaterial] = [_flung, _dust]
	var at: Vector2 = b.pos
	var turn: float = 0.0
	if CombatView.is_arc(b.kind):
		var way: Vector2 = Combat.aim_vector(b.aim)
		turn = _turn(way)
		if not b.walled:
			at += way * b.radius * LANDS_AT
	else:
		how.assign(_all_over(roundi(b.radius)))
	var foot: Vector3 = ground.at(at)
	if not Burst3D.has(b.kind):  # else its own picture has the lumps
		var p: GPUParticles3D = _once(n, LANDS_SEC, how[0], _fine(View3D.Bit.LEAF if b.kind == Arena.BurstKind.SWEEP else View3D.Bit.CHIP, _box), foot + Vector3(0.0, 0.15, 0.0))
		p.rotation.y = turn
		_tint(p, colour)
	if not View3D.cheap():
		_dim(_puff)
		_once(dusty, LANDS_SEC, how[1], _fine(View3D.Bit.DUST, _puff), foot + Vector3(0.0, 0.1, 0.05)).rotation.y = turn


## _hops and _dust from all over a circle that reaches `px`.
static func _all_over(px: int) -> Array:
	if not _round.has(px):
		var out: Array = []
		for one: ParticleProcessMaterial in [_hops, _dust] as Array[ParticleProcessMaterial]:
			var m: ParticleProcessMaterial = one.duplicate() as ParticleProcessMaterial
			var wide: float = px * Ground3D.PX * 0.75
			m.emission_box_extents = Vector3(wide, 0.05, wide)  # a box, as theirs is: a ring is a shader of its own, which would be made in the middle of a fight
			out.append(m)
		_round[px] = out
	return _round[px]


## Whether world px `at` is too far from the player for what flies there to be seen.
func _far(at: Vector2) -> bool:
	var v: View3D = View3D.live
	return v != null and v.main.player != null and Ground3D.on_screen(MapCam.now.in_picture(v.main.player.position - at)).length() > NEAR_TILES * Config.TILE


## The turn about the upright that sends along `way` what is thrown toward +z.
static func _turn(way: Vector2) -> float:
	return atan2(way.x, way.y / Ground3D.per_px())


## Dust along the way of whoever dashes.
func dashes(folk: Array[Player]) -> void:
	var on: Dictionary[int, Vector2] = {}
	for p: Player in folk:
		if not (p.vitals.dashing() or Thief.sliding(p)) or not p.visible:
			continue
		var me: int = p.get_instance_id()
		var last: Vector2 = _dashed.get(me, Vector2.INF)
		on[me] = last
		if (not last.is_finite() or last.distance_to(p.position) >= DASH_GAP) and _may():
			on[me] = p.position
			_dim(_puff)
			_once(DASH_DUST / 2 if p.light_dash() else DASH_DUST, 0.5, _dust, _fine(View3D.Bit.DUST, _puff), ground.at(p.position) + Vector3(0.0, 0.1, 0.05))
	_dashed = on


## `amount` HP came back to the player at world px `at`: green and gold motes rise round the body, and light it.
func mend(at: Vector2, amount: int) -> void:
	if amount < MEND_LEAST or not _may():
		return
	if _bits == null:
		_make()
	if MapCam.now.dotted:
		for side: float in [-1.0, 1.0] as Array[float]:  # beside him: before his face there are none
			_once(MEND_BITS / 2, MEND_SEC_FINE, _mend_beside, _fine(View3D.Bit.CROSS), ground.at(at) + MapCam.now.turned(Vector3(side * MEND_ASIDE, 0.5, 0.3)), 0.6)
	else:
		_once(MEND_BITS, 0.9, _mend, _mote, ground.at(at) + MapCam.now.turned(Vector3(0.0, 0.6, 0.3)), 0.75)
	if View3D.live != null and View3D.live.glints != null:
		View3D.live.glints.flash(at, 10.0, MEND_LIGHT, MEND_GLOW, MEND_SEC)


## An arrow went into cell `c` of `d` at world px `at`, `up` px high, flying along `way`: bits of what it is made of come back.
func chips(d: WorldData, c: Vector2i, at: Vector2, up: float, way: Vector2) -> void:
	if _far(at) or not _may():
		return
	if _bits == null:
		_make()
	var of: Color = made_of(d, c)
	for far: bool in [true, false]:
		var p: GPUParticles3D = _once(CHIPS_FAR if far else CHIPS - CHIPS_FAR, CHIPS_SEC, _chip_far if far else _chip, _fine(View3D.Bit.CHIP, _box), ground.at(at, up / MapCam.now.rise))
		p.rotation.y = _turn(-way)
		_tint(p, Color(of.r * FRESH, of.g * FRESH, of.b * FRESH))


## What cell `c` of `d` is made of: a trunk, what somebody built, the rock of that map (a pillar too).
static func made_of(d: WorldData, c: Vector2i) -> Color:
	if d.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_TREE:
		return WOOD
	var k: int = Walls.kind_at(d, c)
	if not Walls.is_wall_kind(k):
		k = Walls.kind_at(d, c + Vector2i.UP)  # its face
	if Walls.is_built_kind(k):
		return WOOD if k == Walls.KIND_DOOR else BUILT
	return ROCK_2 if Config.look_of(d.map_id) == Config.MAP_DUNGEON2 else ROCK


## A bolt of light that flew along `way` ended at world px `at`, `up` px high: `walled`: on something, else its way was over.
func shards(at: Vector2, up: float, way: Vector2, walled: bool) -> void:
	if _far(at) or not _may():
		return
	if _bits == null:
		_make()
	var p: GPUParticles3D = _once(SHARDS if walled else SHARDS_SPENT, SHARDS_SEC, _shard, _fine(View3D.Bit.SPARK, _gleam), ground.at(at, up / MapCam.now.rise))
	p.rotation.y = _turn(-way if walled else way)
	if walled and View3D.live != null and View3D.live.glints != null:
		View3D.live.glints.glimmer(at, up, SHARD_GLOW, SHARD_LIGHT, SHARDS_SEC)


## The altar's light stopped what a foe shot at world px `at`, `up` px high: it goes to shards along the edge of the light, whose middle is at `middle`.
func stopped_by_light(at: Vector2, up: float, middle: Vector2) -> void:
	if _far(at) or not _may():
		return
	if _bits == null:
		_make()
	var edge: Vector2 = (at - middle).orthogonal()
	for way: Vector2 in [edge, -edge] as Array[Vector2]:
		var p: GPUParticles3D = _once(SHARDS_EDGE, SHARDS_SEC, _along, _fine(View3D.Bit.SPARK, _gleam), ground.at(at, up / MapCam.now.rise))
		p.rotation.y = atan2(way.x, way.y / Ground3D.A)  # as it lies on the ground


## Unshaded specks have no light of their own hour: darker at night, as the chimneys' smoke.
static func _dim(q: QuadMesh) -> void:
	(q.material as StandardMaterial3D).albedo_color = Color.WHITE.lerp(Color(0.34, 0.33, 0.44), View3D.live._hour if View3D.live != null else 0.0)


func _once(n: int, life: float, how: ParticleProcessMaterial, what: Mesh, at: Vector3, burst_of: float = 0.95) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = burst_of
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.process_material = how
	p.draw_pass_1 = what
	p.position = at
	p.rotation.y = MapCam.now.yaw  # toward the camera, but for what flies its own way
	add_child(p)
	p.finished.connect(p.queue_free)
	p.restart()
	return p


## What `bit` is drawn on in whole dots; else `plain`.
static func _fine(bit: View3D.Bit, plain: Mesh = null) -> Mesh:
	if not MapCam.now.dotted:
		return plain
	if not _quads.has(bit):
		var q: QuadMesh = QuadMesh.new()
		q.material = View3D.bit_look(bit)
		_quads[bit] = q
	return _quads[bit]


static func _make() -> void:
	_bits = ParticleProcessMaterial.new()
	_bits.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_bits.emission_box_extents = Vector3(0.4, 0.5, 0.1)
	_bits.direction = Vector3(0.0, 0.8, 1.0)
	_bits.spread = 55.0
	_bits.initial_velocity_min = 1.2
	_bits.initial_velocity_max = 3.6
	_bits.gravity = Vector3(0.0, -11.0, 0.0)
	_bits.scale_min = 0.6
	_bits.scale_max = 1.5
	_hops = _bits.duplicate() as ParticleProcessMaterial
	_hops.emission_box_extents = Vector3(0.35, 0.05, 0.25)
	_hops.direction = Vector3(0.0, 1.0, 0.2)
	_hops.spread = 32.0
	_hops.initial_velocity_min = 1.4
	_hops.initial_velocity_max = 2.9
	_flung = _bits.duplicate() as ParticleProcessMaterial
	_flung.emission_box_extents = Vector3(0.25, 0.35, 0.1)
	_flung.direction = Vector3(0.0, 0.55, 1.0)
	_flung.spread = 28.0
	_flung.initial_velocity_min = 1.6
	_flung.initial_velocity_max = 4.2
	_chip = _flung.duplicate() as ParticleProcessMaterial
	_chip.emission_box_extents = Vector3(0.05, 0.05, 0.02)
	_chip.initial_velocity_min = 1.0
	_chip.initial_velocity_max = 2.4
	_chip.scale_min = 0.6
	_chip.scale_max = 0.9
	_chip_far = _chip.duplicate() as ParticleProcessMaterial
	_chip_far.initial_velocity_min = 3.0
	_chip_far.initial_velocity_max = 4.4
	var big: float = CliOptions.current().test_bits_size
	_picks = _hops.duplicate() as ParticleProcessMaterial
	_picks.spread = 45.0
	_picks.initial_velocity_min = 2.4
	_picks.initial_velocity_max = 4.4
	_picks.scale_min = 0.8 * big
	_picks.scale_max = 1.8 * big
	_box = BoxMesh.new()
	_box.size = Vector3(2.0, 2.0, 2.0) * Ground3D.PX
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = View3D.shader("res://view3d/bits.gdshader")
	_box.material = m
	var puff: GPUParticles3D = View3D._specks(DUST, 0.75, 0.2, Color(0.66, 0.57, 0.45, 0.4))
	_dust = puff.process_material as ParticleProcessMaterial
	_dust.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.5, 0.05, 0.12)
	_dust.direction = Vector3(0.0, 0.6, 1.0)
	_dust.spread = 80.0
	_dust.initial_velocity_min = 0.3
	_dust.initial_velocity_max = 1.1
	_dust.gravity = Vector3(0.0, 0.5, 0.0)
	_puff = puff.draw_pass_1 as QuadMesh
	puff.free()
	var flakes: GPUParticles3D = View3D._specks(14, 1.3, 1.6 * Ground3D.PX, Color(0.1, 0.085, 0.09, 0.9))
	_ash = flakes.process_material as ParticleProcessMaterial
	_ash.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_ash.emission_box_extents = Vector3(0.7, 0.12, 0.1)
	_ash.direction = Vector3(0.5, 1.0, 0.0)
	_ash.spread = 30.0
	_ash.initial_velocity_min = 0.3
	_ash.initial_velocity_max = 0.9
	_ash.gravity = Vector3(0.5, 0.25, 0.0)
	_flake = flakes.draw_pass_1 as QuadMesh
	flakes.free()
	var motes: GPUParticles3D = View3D._specks(MEND_BITS, 0.9, 1.5 * Ground3D.PX, Color(0.75, 1.0, 0.45, 1.0))
	_mend = motes.process_material as ParticleProcessMaterial
	_mend.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_mend.emission_box_extents = Vector3(0.6, 0.55, 0.12)
	_mend.direction = Vector3(0.0, 1.0, 0.0)
	_mend.spread = 8.0
	_mend.initial_velocity_min = 0.8
	_mend.initial_velocity_max = 2.4
	_mend.gravity = Vector3.ZERO
	_mote = motes.draw_pass_1 as QuadMesh
	motes.free()
	_mend_beside = _mend.duplicate() as ParticleProcessMaterial
	_mend_beside.emission_box_extents = Vector3(0.24, 0.5, 0.12)
	_mend_beside.initial_velocity_min = 0.5
	_mend_beside.initial_velocity_max = 1.3
	var gleams: GPUParticles3D = View3D._specks(SHARDS, SHARDS_SEC, 1.4 * Ground3D.PX, SHARD.srgb_to_linear())  # a speck's colour is taken as linear
	_shard = gleams.process_material as ParticleProcessMaterial
	_shard.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_shard.emission_box_extents = Vector3(0.08, 0.08, 0.03)
	_shard.direction = Vector3(0.0, 0.35, 1.0)
	_shard.spread = 50.0
	_shard.initial_velocity_min = 0.8
	_shard.initial_velocity_max = 2.6
	_shard.gravity = Vector3(0.0, -6.0, 0.0)
	_along = _shard.duplicate() as ParticleProcessMaterial
	_along.direction = Vector3.BACK
	_along.spread = 14.0
	_along.initial_velocity_min = 2.0
	_along.initial_velocity_max = 4.2
	_along.gravity = Vector3.ZERO
	_gleam = gleams.draw_pass_1 as QuadMesh
	gleams.free()


## A tile of wall that somebody broke: of which stone (STONES; -1: nothing of it shows), its ore's colour (clear: none), whether it comes down (else it still
## stands in the picture) and since when.
class Crumble:
	extends RefCounted

	var cell: Vector2i
	var at: Vector2  # px: where its lumps come down
	var stone: int = -1
	var ore: Color = Color.TRANSPARENT
	var told: int = Engine.get_physics_frames()
	var small: bool = false  # picked()
	var down: bool = false
	var began: int = 0

	func ticks() -> int:
		return PICKED_TICKS if small else FALL_TICKS

	## Which of the sheet's rows (breaks.py): the small ones, of rock alone, after the large.
	func row() -> int:
		return stone + (STONES.size() if small else 0)

	func age() -> int:
		return Engine.get_physics_frames() - began if down else -1
