class_name HeldBlow
extends RefCounted
## The attack held down while he walks (docs/design/combat.md, "누른 채 다가가기", ○): his next basic blow by hand waits, and he walks on, for as long as it would
## meet nobody and nothing. A blow holds the feet till it ends (Config.ACTION_LOCKS_MOVEMENT) and a held button began the next one in the same tick, so who held
## it from three tiles off stood where he was and cut the air, and never came to one that keeps its distance. Who clicks as fast as he can did the same: a click
## so soon after the last one (MASH_TICKS) is the button held on.
## And whatever his weapon, in a fire or a pool on the ground he walks out first: that has him reel every half second, each blow begun in between held him there
## for the next, and so he never came out of it ("불에서 먼저 나온다").
##   not      the button held while he stands still; nor a click by itself, but on the way to somebody close before him: that waits for him CLICK_TICKS at the most,
##            then it swings ("한 번씩 누른 클릭": who clicked once a blow met one that backs off with one in ten). The ring round his feet is lit the while (Player.click_waits)
##            And while its button is still down nobody knows yet which of the two it is: with somebody before him within NEAR_PX it waits as the held one does ("첫 칼":
##            the first blow of one who came up with the button down cut the air nine times in ten), and let go before HELD_TICKS it was a click
##   nor      elsewhere what flies (a bow, a staff), but while whom he walks at is round a corner or out of its range (_out_of_shot), nor what is no weapon (an axe, a hoe)
##   nor      the horned one's shield, while it is at an attack and so does not turn: he who walks past it is on his way to its back ("방패를 돌아서"). Each blow
##            on its front held his feet for as long as he would have needed, and with the button down nobody ever came round
## A skill by hand (SKILLS) whose key he presses as he walks waits the same way, but for SKILL_TICKS at the most ("걸으며 누른 스킬"): it holds the feet too, and
## pressed two tiles too early it was gone for as long as it takes to be ready again, and had met nobody. Its slot is framed the while (Player.waiting_skill).
## A guest sees them late and is heard late: what stands just under his blade here has walked off there. So he waits for that much more of their walk (late).
## Asked by the machine whose hand it is as it makes its frame (Player.make_frame): of a frame without a blow nobody else hears, so no rule and no wire knows.

## PROVISIONAL: how long it watches a foe's walk to say where it will be as the blade comes down (ticks): a step of its eight ways, not a flinch.
const WATCH_TICKS: int = 6
## PROVISIONAL: and that it may be so much nearer the end of his reach than it is (px): what it does in the meantime nobody knows.
const SPARE_PX: float = 2.0
## Farther off than this (px) nobody is watched: no weapon by hand reaches half of it.
const NEAR_PX: float = 80.0
## PROVISIONAL: a click less than this after the one before (ticks) is no blow he timed: the quickest of them lasts longer.
const MASH_TICKS: int = 24
## PROVISIONAL: how long a click by itself waits (ticks): in a few less he gains too little on one that backs off, and a few more brought hardly anything.
const CLICK_TICKS: int = 30
## PROVISIONAL: and for whom: no farther past his reach than this (px). A click from farther off is no blow he mistimed.
const CLICK_PX: float = 24.0
## PROVISIONAL: a button down for so long (ticks), and nobody within a click's own way yet, is held and no click any more: let go then, it owes him no blow.
const HELD_TICKS: int = 12
## The swings. Not the ground slam: waiting, it pushed them off at the edge of its circle before they had begun to strike.
const SKILLS: Array[StringName] = [Skills.CRUSHING_BLOW, Skills.HEAVY_STRIKE, Skills.SWEEP]
## PROVISIONAL: how long one waits (ticks), and for whom: as far off as he walks to in that time (px). Then the key is let go, and the skill is still his: a swing of
## its own so long after the press would be nobody's.
const SKILL_TICKS: int = 90
const SKILL_NEAR_PX: float = 112.0
## PROVISIONAL: how wide around the mouse's way somebody is whom he walks at (the eighth the tile beside him is marked in).
const CHASE_ARC_DEG: float = 45.0
## PROVISIONAL: who shoots walks on at somebody no farther off than this (px, half the picture's width), till he is so far inside his shot's range.
const SHOOT_ON_PX: float = 240.0
const SHOOT_IN_PX: float = 8.0
## PROVISIONAL: who has let go of the walk keys for so long (ticks) means it for where he stands: from one way to another they are up for less.
const STOOD_TICKS: int = 6
## PROVISIONAL: the finger that holds W or S is the one that presses 2, and in between no key is down: who let go of them no longer ago than this (ticks) walks still,
## and a skill he presses then waits so long for them to come down again, before it goes where he stands. Not with a controller: there it is another thumb.
## By no hand measured: how long a finger takes from W to 2 and back is a guess. Should it feel slow to who stops and presses, LIFT_TICKS is the first to be less.
const LIFT_TICKS: int = 8
const BACK_TICKS: int = 14
## PROVISIONAL: whose feet got no farther than this (px) in so many ticks of walking one way is up against something: he walks to nobody, and his blows come.
const STUCK_TICKS: int = 12
## PROVISIONAL: he walks past a shield and not at it, so far (degrees) off the way to it: of eight ways the nearest to straight at it is never more than 22.5 off.
const PAST_DEG: float = 30.0
const STUCK_PX: float = 1.0

## PROVISIONAL, for a guest: so many ticks of his lateness are made up for over there, where his blow meets a foe where it was FoeTrail.TICKS ago too (two more: on a
## line without delay he is that late, and met as many as the host does); and so near (px) is near enough, however late he is: nearer he cannot get to one that walks on.
const LATE_COVERED: int = FoeTrail.TICKS + 2
const CLOSE_PX: float = 10.0

static var off: bool = false  # the tests and the bots: as it was

## In a room of somebody else: how many ticks lie between the foes as they are shown here and his blow there (SessionClient._behind). They have walked on by then.
var late: int = 0
var _walks: Dictionary[int, PackedVector2Array] = {}  # by a foe's id, an animal's below 0: where it was, the oldest first
var _since: int = MASH_TICKS  # ticks since he clicked
var _mashes: bool = false
var _from: Vector2 = Vector2.ZERO  # where his feet were when they last got on
var _way: Vector2i = Vector2i.ZERO
var _stuck: int = 0  # ticks of walking `_way` since


## A tick of his hand; `clicks`: the button went down in it. Whether the last click was the button held on, and that not long ago. `other`: with another thing
## than the click before.
func mashes(clicks: bool, other: bool = false) -> bool:
	_since = mini(_since + 1, MASH_TICKS)
	if clicks:
		_mashes = _since < MASH_TICKS and not other
		_since = 0
	return _mashes and _since < MASH_TICKS


## A tick of his walk keys at `way`, his feet at `at`. `free`: nothing but what is in his way keeps him there; a blow or a dash is no such tick, nor does it end them.
func walks(at: Vector2, way: Vector2i, free: bool) -> void:
	if way != _way or at.distance_to(_from) >= STUCK_PX:
		_way = way
		_from = at
		_stuck = 0
	elif free and way != Vector2i.ZERO:
		_stuck = mini(_stuck + 1, STUCK_TICKS)


## A tick of his, his feet at `at`; `a`: the fight of his map while he walks or has something pressed, else null.
func watch(a: Arena, at: Vector2) -> void:
	var walks: Dictionary[int, PackedVector2Array] = {}
	if a == null:
		_walks.clear()
		return
	for h: HereticSim in a.heretics:
		if h.open() and h.pos.distance_squared_to(at) < NEAR_PX * NEAR_PX:
			walks[h.id] = _on(h.id, h.pos)
	for c: CreatureSim in a.hunted():
		if c.alive() and c.pos.distance_squared_to(at) < NEAR_PX * NEAR_PX:
			walks[-1 - c.id] = _on(-1 - c.id, c.pos)
	_walks = walks


func _on(id: int, pos: Vector2) -> PackedVector2Array:
	var walk: PackedVector2Array = _walks.get(id, PackedVector2Array())
	walk.append(pos)
	if walk.size() > WATCH_TICKS + 1:
		walk.remove_at(0)
	return walk


## Whether the next blow of `p` with `held` along aim code `aim`, for tile `cell`, waits. `way`: how he walks with the button held on (a click by itself says nothing of it).
func waits(a: Arena, p: Player, held: ItemStack, aim: int, cell: Vector2i, way: Vector2i = Vector2i.ZERO) -> bool:
	var item: StringName = held.id if held != null else &""
	var blow: Combat.Attack = Combat.attack_of(p, item)
	if off or a == null or blow == null:
		return false
	if a.burns(p):
		return true
	if _stuck >= STUCK_TICKS:
		return false
	var dir: Vector2 = Combat.aim_vector(aim)
	if blow.kind != Combat.Kind.MELEE:
		return _out_of_shot(a, p, dir, blow.reach)
	var mines: bool = Combat.is_mining_swing(a.data, item, cell)
	if (mines or Farming.is_harvest_swing(a.data, item, cell)) \
			and not _chases(a, p, dir, mines and Walls.hardness(a.data, Walls.owner_of(a.data, cell)) > Mining.hardness_cap(p.class_id())):
		return false
	var ticks: int = Combat.impact_tick(item) / (Config.THIEF_PACE if Thief.blades(p, item) else 1)
	var digs: bool = BossFight.miner_blow(p, item)  # Arena.dig_roots: a blade on the tile beside a root meets nothing
	for h: HereticSim in a.heretics:
		if h.open() and not _past_shield(p, h, way) and (digs and h.rooted() and BladeWall.next_to(Aim.feet_cell(h.pos), cell) and Combat.line_clear(a.data, Combat.body_point(p.sim_position), Combat.body_point(h.pos)) \
				or _meets(a, p, dir, h.id, h.pos, blow, ticks)):
			return false
	for c: CreatureSim in a.hunted():
		if c.alive() and _meets(a, p, dir, -1 - c.id, c.pos, blow, ticks):
			return false
	return not BladeWall.stands_in(a, p.sim_position, dir, blow.reach, blow.arc_deg, cell, not _chases(a, p, dir, false))


## Whether he who walks `way` goes round `h`'s shield: it is between them, and it does not turn now.
static func _past_shield(p: Player, h: HereticSim, way: Vector2i) -> bool:
	return way != Vector2i.ZERO and h.state == HereticSim.State.ATTACK and h.guards(p.sim_position) \
		and absf(Vector2(way).angle_to(h.pos - p.sim_position)) > deg_to_rad(PAST_DEG)


## Whether he walks at somebody along `dir` and not at the wall, the ripe crop or the shrine beside him, which the blow would take. Who held the button down after one that
## keeps its distance stood at the first corner of rock between, and dug. `hard`: nothing he swings breaks that wall, so he is on his way round it, whoever is behind.
## An animal is nobody here: a deer on the far side of a field is no reason to leave the crop.
func _chases(a: Arena, p: Player, dir: Vector2, hard: bool) -> bool:
	for h: HereticSim in a.heretics:
		if h.open() and Combat.in_arc(p.sim_position, dir, h.pos, SKILL_NEAR_PX, CHASE_ARC_DEG) and (hard or _sees(a, p, h.pos)):
			return true
	return a.boss != null and a.boss.in_arc(p.sim_position, dir, SKILL_NEAR_PX, CHASE_ARC_DEG)


## Whether whoever he walks at along `dir` is round a corner or farther than he shoots, and nothing else there is to be shot at. Who held the button down on the way
## to such a one stood and shot at the rock, or short of him, the walk keys down, for as long as he held it. With nobody there at all he shoots, as ever.
func _out_of_shot(a: Arena, p: Player, dir: Vector2, reach: float) -> bool:
	var some: bool = false
	for h: HereticSim in a.heretics:
		if h.open() and Combat.in_arc(p.sim_position, dir, h.pos, SHOOT_ON_PX, CHASE_ARC_DEG):
			var far: float = h.pos.distance_to(p.sim_position)
			var from: Vector2 = Combat.body_point(p.sim_position)
			# An aim is one of 256 ways: past the very edge of a rock somebody is seen whom the shot along it does not come to.
			if far <= reach - SHOOT_IN_PX and Combat.line_clear(a.data, from, Combat.body_point(h.pos)) and Combat.line_clear(a.data, from, from + dir * far):
				return false
			some = true
	if not some or BladeWall.stands_in(a, p.sim_position, dir, reach, CHASE_ARC_DEG, Walls.NO_CELL):
		return false
	for c: CreatureSim in a.hunted():
		if c.alive() and Combat.melee_hits(a.data, p.sim_position, dir, c.pos, reach, CHASE_ARC_DEG):
			return false
	return true


## Whether a click by itself on the walk `dir` waits: somebody he walks to is before him, no farther off than he gets in `left` ticks, and the blow would not
## meet him yet, or no more by the time it comes down. `down`: its button still is, and so it waits for who is within NEAR_PX, however long.
## But not for a hound: it comes by itself, and is struck after its leap. Who walked on into three of them lost more than who had stood in that first swing (the
## paladin 24 and 28 of 100 in 120 fights, and as much more when he dashed), from wherever he had pressed.
func click_waits(a: Arena, p: Player, held: ItemStack, aim: int, cell: Vector2i, dir: Vector2i, left: int, down: bool = false) -> bool:
	var blow: Combat.Attack = Combat.attack_of(p, held.id if held != null else &"")
	if left <= 0 and not down or dir == Vector2i.ZERO or a == null or blow == null or blow.kind != Combat.Kind.MELEE or a.burns(p) or not waits(a, p, held, aim, cell):
		return false
	var to: Vector2 = Combat.aim_vector(aim)
	var reach: float = NEAR_PX if down else blow.reach + minf(CLICK_PX, (Config.STROLL_SPEED if p.strolls else Config.WALK_SPEED) * left / Config.NET_TICK_RATE)
	var at: PackedVector2Array = []
	for h: HereticSim in a.heretics:
		if h.open() and not (down and h.kind == HereticSim.HOUND):
			at.append(h.pos)
	for c: CreatureSim in a.hunted():
		if c.alive():
			at.append(c.pos)
	if a.boss != null and a.boss.sim != null and a.boss.sim.open_to_hits():
		at.append(a.boss.sim.pos)
	for pos: Vector2 in at:
		if Vector2(dir).dot(pos - p.sim_position) > 0.0 and Combat.melee_hits(a.data, p.sim_position, to, pos, reach, blow.arc_deg):
			return true
	return false


## Whether skill `id`, its key down on the walk, waits: somebody he sees is near whom it does not meet yet, and nobody whom it does, nor a loose roof to shake.
## Sooner than a blow: it goes as soon as somebody walks into it by the time it comes down. `on`: it waited already. Then it does not go at nobody when he whom it was
## for is round a corner for a moment, or fell to somebody else: half of those pressed on the way round one struck the rock.
func skill_waits(a: Arena, p: Player, id: StringName, aim: int, on: bool = false) -> bool:
	if off or a == null or not id in SKILLS:
		return false
	var dir: Vector2 = Combat.aim_vector(aim)
	var reach: float = Skills.num_f(id, "reach_px")
	var arc: float = Skills.num_f(id, "arc_deg") + BladeWall.SPARE_DEG
	if BladeWall.stands_in(a, p.sim_position, dir, reach, arc, Walls.NO_CELL, not _chases(a, p, dir, false)):
		return false
	if LooseRoof.SHAKERS.has(id) and a.roof != null and not a.roof.felt(a.data, p.sim_position, Skills.num_f(id, LooseRoof.SHAKERS[id])).is_empty():
		return false
	var near: bool = on or a.boss != null and a.boss.in_circle(p.sim_position, SKILL_NEAR_PX)
	for h: HereticSim in a.heretics:
		if h.open() and _sees(a, p, h.pos):
			near = true
			if _comes_under(a, p, dir, h.id, h.pos, reach, arc, Skills.num_i(id, "impact") * Config.ACTION_FRAME_TICKS):
				return false
	for c: CreatureSim in a.hunted():
		if c.alive() and _sees(a, p, c.pos):
			near = true
			if _comes_under(a, p, dir, -1 - c.id, c.pos, reach, arc, Skills.num_i(id, "impact") * Config.ACTION_FRAME_TICKS):
				return false
	return near


func _sees(a: Arena, p: Player, pos: Vector2) -> bool:
	return pos.distance_to(p.sim_position) < SKILL_NEAR_PX and Combat.line_clear(a.data, Combat.body_point(p.sim_position), Combat.body_point(pos))


## `ticks` from now, walking on as it does.
func _comes_under(a: Arena, p: Player, dir: Vector2, id: int, pos: Vector2, reach: float, arc: float, ticks: int) -> bool:
	var on: Vector2 = _by_then(id, pos, ticks, reach)
	var there: Vector2 = pos + on
	if on.dot(pos - p.sim_position) < 0.0 and pos.distance_to(p.sim_position) <= reach:
		there = pos  # it comes to him, and goes no farther than that
	return Combat.melee_hits(a.data, p.sim_position, dir, there, reach - (SPARE_PX if there != pos else 0.0), arc)


## How far it gets in `ticks`, and for a guest till then over there.
func _by_then(id: int, pos: Vector2, ticks: int, reach: float) -> Vector2:
	var goes: Vector2 = _goes(id, pos)
	var on: Vector2 = goes * ticks
	return on if late <= LATE_COVERED else (goes * (ticks + late - LATE_COVERED)).limit_length(maxf(on.length(), reach - SPARE_PX - CLOSE_PX))


## How it walks (px a tick).
func _goes(id: int, pos: Vector2) -> Vector2:
	var walk: PackedVector2Array = _walks.get(id, PackedVector2Array())
	return (pos - walk[0]) / (walk.size() - 1) if walk.size() > 1 else Vector2.ZERO


## It is under his blade now, and walking on as it does it will be when that comes down. To the side he is not so strict: the mouse is on its way too.
func _meets(a: Arena, p: Player, dir: Vector2, id: int, pos: Vector2, blow: Combat.Attack, ticks: int) -> bool:
	var arc: float = blow.arc_deg + BladeWall.SPARE_DEG
	if not Combat.melee_hits(a.data, p.sim_position, dir, pos, blow.reach, arc):
		return false
	var on: Vector2 = _by_then(id, pos, ticks, blow.reach)
	return (pos + on).distance_to(p.sim_position) <= blow.reach - SPARE_PX or on.dot(pos - p.sim_position) <= 0.0
