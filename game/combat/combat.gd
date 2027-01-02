class_name Combat
extends RefCounted
## Combat rules (M4a, pure functions): the basic attacks of the weapon items, aim codes, hit tests
## (melee arc, line of sight, what stops a shot), the light rule for enemies and the miner's pickaxe
## rule. combat/arena.gd applies them each tick; the offline game (core/main.gd) calls it. Values are
## PROVISIONAL (Config "M4a", README "임시값").
##
## ● gameplay-design §2.1: real-time, aimed at the mouse (skill shots). A basic attack is a weapon
## item's use (left click, M2's rule: the held hotbar item plays its body action; Config.CLASS_WEAPONS
## names each class's). It lands on the weapon's hit frame (Config.WEAPON_ATTACKS) toward the aim the
## action started with (PlayerSim.action_aim, an angle code 0..255; M4-fix: from aim_origin, where a shot
## is drawn leaving the attacker, to the mouse, so the drawn shot flies through the cursor):
## - melee (sword, pickaxe, sickle): every enemy whose feet are within the reach of the attacker's feet,
##   inside the arc around the aim, with no wall or blocking placeable between (body points, line_clear);
## - arrow (bow) and bolt (holy light): a shot from the attacker's body point along the aim at the
##   weapon's speed; it stops at the first blocking tile (walls, wall faces, the altar, the entrance, the
##   stairs, the shrine: what blocks walking, Movement.is_blocked) or enemy (shot_hits_body: the drawn
##   shot inside the drawn figure's box), or after its reach.
## Friendly fire is off (Config.FRIENDLY_FIRE): attacks never hurt players.
## The miner's pickaxe is also the mining tool: a swing whose target tile is a wall or a wall's face
## mines it (items/mining.gd) and hits nobody; any other swing is a melee attack and mines nothing. Pointed at
## someone its blow reaches it attacks too, although the marked tile is the wall behind them (Arena.pick_points_at).

enum Kind { MELEE, ARROW, BOLT }

const KIND_NAMES: PackedStringArray = ["melee", "arrow", "bolt"]
## Aim codes per full turn (one byte on a future wire, M4b).
const AIM_STEPS: int = 256
## in_arc: two feet this near are on one spot (over the 0.71 px of Config.HERETIC_AXIS_DEAD_ZONE_PX on both axes).
const ON_ORIGIN_PX: float = 1.0


## One weapon's basic attack (Config.WEAPON_ATTACKS).
class Attack:
	extends RefCounted
	var item: StringName
	var kind: int = Kind.MELEE
	var damage: int = 0
	var reach: float = 0.0
	var arc_deg: float = 0.0
	var hit_frame: int = 0
	var speed: float = 0.0

	## Ticks a shot flies before it is gone (reach / speed).
	func life_ticks() -> int:
		return ceili(reach / speed * Config.NET_TICK_RATE) if speed > 0.0 else 0


static var _attacks: Dictionary[StringName, Attack] = {}


## The basic attack of weapon item `item`, or null (not a weapon). M7a: a tier-1 weapon attacks like its base weapon
## (Gear.base; its damage is Gear.attack_damage of it, offline Main passes it to Arena.player_attack).
static func attack_for(item: StringName) -> Attack:
	if _attacks.is_empty():
		for id: StringName in Config.WEAPON_ATTACKS:
			var row: Array = Config.WEAPON_ATTACKS[id]
			var a: Attack = Attack.new()
			a.item = id
			a.kind = row[0]
			a.damage = row[1]
			a.reach = row[2]
			a.arc_deg = row[3]
			a.hit_frame = row[4]
			a.speed = row[5]
			_attacks[id] = a
	var kind: StringName = Gear.base(item)
	return Thief.attack() if kind == Config.THIEF_WEAPON else _attacks.get(kind, null)


## The basic attack of `item` in the hand of player `p`: the weapon's, but a thief's blades are his own.
static func attack_of(p: Player, item: StringName) -> Attack:
	return Thief.attack() if Thief.blades(p, item) else attack_for(item)


## The class's weapon item (Config.CLASS_WEAPONS).
static func class_weapon(class_id: String) -> StringName:
	return Config.THIEF_WEAPON if class_id == Thief.ID else Config.CLASS_WEAPONS.get(class_id, &"")


## The tick of a body action played with `item` on which it lands: a weapon's hit frame, else (and for
## the pickaxe, whose swing both mines and attacks: one impact) the mining frame (Mining.impact_tick,
## the M3a impact for every tool).
static func impact_tick(item: StringName) -> int:
	var a: Attack = attack_for(item)
	if a == null or Gear.base(item) == Mining.PICKAXE:
		return Mining.impact_tick()
	return a.hit_frame * Config.ACTION_FRAME_TICKS


## Aim code (0..255, 0 = east, clockwise on screen) of direction `v`; south for a zero vector.
static func aim_code(v: Vector2) -> int:
	if v == Vector2.ZERO:
		return AIM_STEPS / 4
	return posmod(roundi(atan2(v.y, v.x) / TAU * AIM_STEPS), AIM_STEPS)


## Unit vector of aim code `code`.
static func aim_vector(code: int) -> Vector2:
	return Vector2.from_angle(float(posmod(code, AIM_STEPS)) * TAU / AIM_STEPS)


## Which way over the ground is up in the picture (length 1): north, unless the world's camera has the ground turned (MapCam.turns).
static var _up: Vector2 = Vector2.UP


## A world opens whose surface is `surface`: what is seen over the ground is up as that map's camera has it, on all its maps (a host judges on several at
## once), and a guest by his. null: north is up.
static func look_from(surface: WorldData) -> void:
	_up = Vector2.UP if surface == null else MapCam.of(surface).on_map(Vector2.UP)


## Which way over the ground, and how far, what is `high` px over somebody's feet is seen: up (look_from), a px for each. The rules' word for a figure's
## height: where he is hit, where a shot is drawn, what the mouse on him means. All of it goes by this, and `lifted(1.0)` is a px long. The host judges by
## it and every guest aims by it: one for a whole session (Ground3D.over_ground is each one's own picture).
static func lifted(high: float) -> Vector2:
	return _up * high


## The point hit tests measure from: the middle of the feet box (Aim.feet_cell's point), which lies on the ground (Movement.feet_box): no height.
static func body_point(feet: Vector2) -> Vector2:
	return feet - Vector2(0.0, Config.FEET_HEIGHT / 2.0)


## M4-fix: where a shot of a player standing at `feet` is drawn when it is let go (its ground point, the
## body point, lifted Config.SHOT_DRAW_LIFT_PX): the aim (aim code) is measured from here to the mouse.
static func aim_origin(feet: Vector2) -> Vector2:
	return body_point(feet) + lifted(Config.SHOT_DRAW_LIFT_PX)


## M4-fix: the middle of the figure standing at `feet` (half Config.BODY_HIT_HEIGHT_PX up): where to put
## the mouse to aim at it (bots, tests). From one figure's aim_origin to another's centre is the line
## between their feet when the two heights match (14 px each with the PROVISIONAL values).
static func body_centre(feet: Vector2) -> Vector2:
	return feet + lifted(Config.BODY_HIT_HEIGHT_PX / 2.0)


## M4-fix: a shot whose ground point is `ground` (drawn Config.SHOT_DRAW_LIFT_PX higher) hits the figure
## standing at `feet`: the drawn shot is inside its drawn box, Config.BODY_HIT_RADIUS_PX either side of the
## feet and from the feet up Config.BODY_HIT_HEIGHT_PX (PROVISIONAL "M4-fix 화살 조준").
static func shot_hits_body(ground: Vector2, feet: Vector2) -> bool:
	return shot_hits_box(ground, feet, Config.BODY_HIT_RADIUS_PX, Config.BODY_HIT_HEIGHT_PX)


## M11a: the same rule for a figure of its own size (a creature: Config.CREATURES `hit_radius_px`, `hit_height_px`).
static func shot_hits_box(ground: Vector2, feet: Vector2, radius: float, height: float) -> bool:
	var drawn: Vector2 = ground + lifted(Config.SHOT_DRAW_LIFT_PX)
	var up: Vector2 = lifted(1.0)
	var x: float = drawn.x - feet.x  # not as a Vector2, which rounds: what just touches the box's edge would change
	var y: float = drawn.y - feet.y
	var high: float = x * up.x + y * up.y
	return absf(x * up.y - y * up.x) <= radius and high >= 0.0 and high <= height


## A swing from feet `from` along `dir` points at the figure standing at `feet` (`radius` either side, `height` up): the line the mouse
## aimed along (from aim_origin, a shot's) runs through its drawn box, not only along its edge (Config.PICK_POINT_INSET_PX). `length` = how far to look.
static func points_at(from: Vector2, dir: Vector2, length: float, feet: Vector2, radius: float, height: float) -> bool:
	for px: int in ceili(length) + 1:
		if shot_hits_box(body_point(from) + dir * px, feet, radius - Config.PICK_POINT_INSET_PX, height):
			return true
	return false


## Whether tile `c` stops a shot and a melee line: outside the map, or what blocks walking (walls and
## faces, the blocking placeables). 2-2c: not the village's stream (it blocks walking only).
## Perf [7]: one byte (WorldData.blocked_grid: BLOCK_LINE, BLOCK_WATER), the boss's pillars live.
static func blocks_line(data: WorldData, c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= data.size.x or c.y >= data.size.y:
		return true
	var bits: int = data.blocked_grid()[c.y * data.size.x + c.x]
	if (bits & WorldData.BLOCK_LINE) != 0:
		return true
	return (bits & WorldData.BLOCK_WATER) == 0 and not data.blockers.is_empty() and data.blockers.has(c)


## blocks_line for what flies through tile `c` from `from` to `to`. R93: in a cell that a turned wall or a prop only half fills (WorldData.fine) it
## is stopped by what stands there, not by the cell: somebody can stand in its free part, and must be able to shoot out of it and be hit in it.
static func stops(data: WorldData, c: Vector2i, from: Vector2, to: Vector2) -> bool:
	if not blocks_line(data, c):
		return false
	if data.fine.is_empty() or not data.in_bounds(c) or (data.blocked_grid()[c.y * data.size.x + c.x] & WorldData.BLOCK_FINE) == 0 \
			or data.blockers.has(c):
		return true
	return _in_fine(data.fine[c.y * data.size.x + c.x], c, from, to)


## Whether segment `a`-`b` touches a blocking sub-cell (`mask`) of cell `c`.
static func _in_fine(mask: int, c: Vector2i, a: Vector2, b: Vector2) -> bool:
	var px: float = float(Config.TILE) / WorldData.FINE
	for i: int in WorldData.FINE * WorldData.FINE:
		if (mask & (1 << i)) == 0:
			continue
		var lo: Vector2 = Vector2(c * Config.TILE) + Vector2(i % WorldData.FINE, i / WorldData.FINE) * px
		var t0: float = 0.0
		var t1: float = 1.0
		for axis: int in 2:
			var d: float = b[axis] - a[axis]
			if is_zero_approx(d):
				if a[axis] < lo[axis] or a[axis] >= lo[axis] + px:
					t1 = -1.0
			else:
				var u: float = (lo[axis] - a[axis]) / d
				var v: float = (lo[axis] + px - a[axis]) / d
				t0 = maxf(t0, minf(u, v))
				t1 = minf(t1, maxf(u, v))
		if t0 <= t1:
			return true
	return false


## No blocking tile between `a` and `b` (every tile the segment passes through, both ends' included;
## a grid walk, exact), tiles inside `ignore` not counted (a target's own footprint).
## Perf [7]: cells_on_line's walk, step for step (the same Vector2 sums), each tile asked as it is reached (blocks_line's rule on
## WorldData.blocked_grid's byte) instead of a list of them first.
static func line_clear(data: WorldData, a: Vector2, b: Vector2, ignore: Rect2i = Rect2i()) -> bool:
	var grid: PackedByteArray = data.blocked_grid()
	var w: int = data.size.x
	var h: int = data.size.y
	var pillars: bool = not data.blockers.is_empty()
	var skip: bool = ignore.has_area()
	var t: float = float(Config.TILE)
	var c: Vector2i = Aim.cell_of(a)
	var end: Vector2i = Aim.cell_of(b)
	var d: Vector2 = b - a
	var step: Vector2i = Vector2i(signi(roundi(signf(d.x))), signi(roundi(signf(d.y))))
	var t_max: Vector2 = Vector2(INF, INF)
	var t_delta: Vector2 = Vector2(INF, INF)
	if d.x != 0.0:
		var next_x: float = (c.x + (1 if step.x > 0 else 0)) * t
		t_max.x = (next_x - a.x) / d.x
		t_delta.x = t / absf(d.x)
	if d.y != 0.0:
		var next_y: float = (c.y + (1 if step.y > 0 else 0)) * t
		t_max.y = (next_y - a.y) / d.y
		t_delta.y = t / absf(d.y)
	var guard: int = absi(end.x - c.x) + absi(end.y - c.y) + 2
	var last: bool = false
	while true:
		if not (skip and ignore.has_point(c)):
			if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
				return false
			var bits: int = grid[c.y * w + c.x]
			if (bits & (WorldData.BLOCK_FINE | WorldData.BLOCK_WATER)) == WorldData.BLOCK_FINE and not data.blockers.has(c):
				if _in_fine(data.fine[c.y * w + c.x], c, a, b):  # R93
					return false
			elif (bits & WorldData.BLOCK_LINE) != 0 or ((bits & WorldData.BLOCK_WATER) == 0 and pillars and data.blockers.has(c)):
				return false
		if last:
			return true
		if c != end and guard > 0 and minf(t_max.x, t_max.y) < 1.0:
			guard -= 1
			if t_max.x < t_max.y:
				c.x += step.x
				t_max.x += t_delta.x
			else:
				c.y += step.y
				t_max.y += t_delta.y
		elif c != end:
			c = end  # a segment ending exactly on a tile edge: its end tile is the one under the end point (cells_on_line)
			last = true
		else:
			return true
	return true


## Audit 1211: line_clear between two ground points (feet; a circle's middle on the ground: a point skill's landing, a slam, a fire, a pool),
## traced between their body points. A feet point is the feet box's bottom edge, so flush against a blocking tile to the south it lies on that
## tile's line and Aim.cell_of counts it in the blocking tile; its body point is in the row it stands in (Aim.feet_cell). The callers keep
## measuring their distances from the feet.
static func ground_clear(data: WorldData, a: Vector2, b: Vector2) -> bool:
	return line_clear(data, body_point(a), body_point(b))


## Loop 12-24: ground point `at` meant from ground point `from`: `at`, or where its tile or one on the way stops a shot, the first point
## straight under it (whole px, at most a figure's height, within `reach` px of `from`) with a clear line from `from`. A figure is drawn
## Config.BODY_HIT_HEIGHT_PX over its feet, so along a wall to the north the mouse on its body marks the wall's face, and past the wall's end
## what lies behind it (Arena.pick_points_at's reason too).
static func under_face(data: WorldData, from: Vector2, at: Vector2, reach: float) -> Vector2:
	if data == null or line_clear(data, from, at):
		return at
	for k: int in range(1, ceili(Config.BODY_HIT_HEIGHT_PX) + 1):
		var q: Vector2 = at - lifted(k)
		if from.distance_to(q) <= reach and line_clear(data, from, q):
			return q
	return at


## Point `at` as it is meant when it lies on the picture of the boss there (taller than a circle's reach from its feet): beside its feet, where
## the circles measure from (BossFight.in_circle), not on the ground behind it.
static func at_boss_feet(data: WorldData, at: Vector2) -> Vector2:
	var fight: BossFight = data.boss_fight if data != null else null
	if fight == null or fight.sim == null or not fight.sim.alive():
		return at
	var off: Vector2 = at - fight.sim.pos
	var high: float = off.dot(lifted(1.0))
	var on: bool = absf(off.cross(lifted(1.0))) <= fight.sim.own("hit_radius_px") and high > 0.0 and high <= fight.sim.own("hit_height_px")
	return at - lifted(high) if on else at


## The tiles segment `a`-`b` passes through, in order (Amanatides & Woo grid traversal).
static func cells_on_line(a: Vector2, b: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var t: float = float(Config.TILE)
	var c: Vector2i = Aim.cell_of(a)
	var end: Vector2i = Aim.cell_of(b)
	out.append(c)
	var d: Vector2 = b - a
	var step: Vector2i = Vector2i(signi(roundi(signf(d.x))), signi(roundi(signf(d.y))))
	var t_max: Vector2 = Vector2(INF, INF)
	var t_delta: Vector2 = Vector2(INF, INF)
	if d.x != 0.0:
		var next_x: float = (c.x + (1 if step.x > 0 else 0)) * t
		t_max.x = (next_x - a.x) / d.x
		t_delta.x = t / absf(d.x)
	if d.y != 0.0:
		var next_y: float = (c.y + (1 if step.y > 0 else 0)) * t
		t_max.y = (next_y - a.y) / d.y
		t_delta.y = t / absf(d.y)
	var guard: int = absi(end.x - c.x) + absi(end.y - c.y) + 2
	while c != end and guard > 0 and minf(t_max.x, t_max.y) < 1.0:
		guard -= 1
		if t_max.x < t_max.y:
			c.x += step.x
			t_max.x += t_delta.x
		else:
			c.y += step.y
			t_max.y += t_delta.y
		out.append(c)
	if c != end:
		out.append(end)  # a segment ending exactly on a tile edge: its end tile is the one under the end point
	return out


## `point` within `reach` of `origin` and inside the `arc_deg` arc around `dir` (a point on the origin
## is inside: within ON_ORIGIN_PX, what a walker that stops at Config.HERETIC_AXIS_DEAD_ZONE_PX leaves between two feet on one spot).
static func in_arc(origin: Vector2, dir: Vector2, point: Vector2, reach: float, arc_deg: float) -> bool:
	var d: Vector2 = point - origin
	if d.length_squared() > reach * reach:
		return false
	if d.length_squared() < ON_ORIGIN_PX * ON_ORIGIN_PX:
		return true
	return absf(dir.angle_to(d)) <= deg_to_rad(arc_deg) / 2.0 + 0.0001


## A melee hit from feet `from` along `dir` on a target at feet `to`: in the arc and the line between
## the two body points clear.
static func melee_hits(data: WorldData, from: Vector2, dir: Vector2, to: Vector2, reach: float, arc_deg: float) -> bool:
	if not in_arc(from, dir, to, reach, arc_deg):
		return false
	return line_clear(data, body_point(from), body_point(to))


static func tiles_px(rect: Rect2i) -> Rect2:
	return Rect2(Vector2(rect.position * Config.TILE), Vector2(rect.size * Config.TILE))


## A melee hit on footprint `rect` (tiles, the shrine): its nearest point to the attacker's body point
## is in the arc and the line to it is clear (the footprint's own tiles not counted). `marked`: the action's target tile
## (the marker): one of the footprint's counts as in the arc. The aim starts above the feet (aim_origin, level with the
## bottom row of what stands right above them), so a mouse on that row would aim past what the marker is on.
static func melee_hits_rect(data: WorldData, from: Vector2, dir: Vector2, rect: Rect2i, reach: float, arc_deg: float,
		marked: Vector2i = Walls.NO_CELL) -> bool:
	var px: Rect2 = tiles_px(rect)
	var o: Vector2 = body_point(from)
	var near: Vector2 = Vector2(clampf(o.x, px.position.x, px.end.x), clampf(o.y, px.position.y, px.end.y))
	if not in_arc(o, dir, near, reach, 360.0 if rect.has_point(marked) else arc_deg):
		return false
	return line_clear(data, o, near, rect)


## The miner's rule: a pickaxe swing whose target tile is a wall or a wall's face mines (and hits
## nobody, unless it points at someone: Arena.pick_points_at, asked by the callers); every other weapon swing is an attack.
## M7a: the tier-1 pickaxe is a pickaxe here (mining power unchanged).
## M7-fix: only where a wall blocks (Walls.blocks, the collision): an open door and its doorway are open ground that
## players, heretics and shots pass, so a pickaxe aimed there attacks (a heretic in the doorway can be hit). A closed door
## or a built wall still takes the swing as mining ("too hard", like bedrock).
static func is_mining_swing(data: WorldData, item: StringName, target: Vector2i) -> bool:
	return Gear.base(item) == Mining.PICKAXE and Walls.blocks(data, target) and Walls.owner_of(data, target) != Walls.NO_CELL


## The light enemies keep out of (Config.HERETIC_ENTERS_LIGHT false): the altar's safe zone, plus every
## torch's light with Config.TORCH_LIGHT_IS_SAFE (off).
static func in_safe_light(data: WorldData, safe: SafeZone, pos: Vector2) -> bool:
	if safe != null and safe.is_in_safe_zone(pos):
		return true
	if not Config.TORCH_LIGHT_IS_SAFE:
		return false
	var r: float = float(Config.TORCH_LIGHT_RADIUS_PX)
	var c0: Vector2i = Aim.cell_of(pos)
	var reach: int = ceili(r / Config.TILE) + 1
	for y: int in range(c0.y - reach, c0.y + reach + 1):
		for x: int in range(c0.x - reach, c0.x + reach + 1):
			if data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) == WorldData.PLACEABLE_TORCH:
				var centre: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) * Config.TILE
				if centre.distance_squared_to(pos) <= r * r:
					return true
	return false


## The feet box at `feet` lies wholly outside the enemies' light (its four corners and the feet).
## Perf [12]: the five points one after the other in the same order (no list per call); without Config.TORCH_LIGHT_IS_SAFE in_safe_light is
## the safe zone alone, so it is asked straight.
static func box_outside_light(data: WorldData, safe: SafeZone, feet: Vector2) -> bool:
	var box: Rect2 = Movement.feet_box(feet)
	if not Config.TORCH_LIGHT_IS_SAFE:
		if safe == null:
			return true
		return not (safe.is_in_safe_zone(feet) or safe.is_in_safe_zone(box.position) or safe.is_in_safe_zone(Vector2(box.end.x, box.position.y))
			or safe.is_in_safe_zone(Vector2(box.position.x, box.end.y)) or safe.is_in_safe_zone(box.end))
	return not (in_safe_light(data, safe, feet) or in_safe_light(data, safe, box.position)
		or in_safe_light(data, safe, Vector2(box.end.x, box.position.y)) or in_safe_light(data, safe, Vector2(box.position.x, box.end.y))
		or in_safe_light(data, safe, box.end))
