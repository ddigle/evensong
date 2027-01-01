class_name HeldBlow
extends RefCounted
## The attack held down while he walks (docs/design/combat.md, "누른 채 다가가기", ○): his next basic blow by hand waits, and he walks on, for as long as it would
## meet nobody and nothing. A blow holds the feet till it ends (Config.ACTION_LOCKS_MOVEMENT) and a held button began the next one in the same tick, so who held
## it from three tiles off stood where he was and cut the air, and never came to one that keeps its distance. Who clicks as fast as he can did the same: a click
## so soon after the last one (MASH_TICKS) is the button held on.
## And whatever his weapon, in a fire or a pool on the ground he walks out first: that has him reel every half second, each blow begun in between held him there
## for the next, and so he never came out of it ("불에서 먼저 나온다").
##   not      a click by itself (it swings at once, as ever), nor the button held while he stands still
##   nor      elsewhere what flies (a bow, a staff), nor what is no weapon (an axe, a hoe)
## Asked by the machine whose hand it is as it makes its frame (Player.make_frame): of a frame without a blow nobody else hears, so no rule and no wire knows.

## PROVISIONAL: how long it watches a foe's walk to say where it will be as the blade comes down (ticks): a step of its eight ways, not a flinch.
const WATCH_TICKS: int = 6
## PROVISIONAL: and that it may be so much nearer the end of his reach than it is (px): what it does in the meantime nobody knows.
const SPARE_PX: float = 2.0
## Farther off than this (px) nobody is watched: no weapon by hand reaches half of it.
const NEAR_PX: float = 80.0
## PROVISIONAL: a click less than this after the one before (ticks) is no blow he timed: the quickest of them lasts longer.
const MASH_TICKS: int = 24

static var off: bool = false  # the tests and the bots: as it was

var _walks: Dictionary[int, PackedVector2Array] = {}  # by a foe's id, an animal's below 0: where it was, the oldest first
var _since: int = MASH_TICKS  # ticks since he clicked
var _mashes: bool = false


## A tick of his hand; `clicks`: the button went down in it. Whether the last click was the button held on, and that not long ago.
func mashes(clicks: bool) -> bool:
	_since = mini(_since + 1, MASH_TICKS)
	if clicks:
		_mashes = _since < MASH_TICKS
		_since = 0
	return _mashes and _since < MASH_TICKS


## A tick of his, his feet at `at`; `a`: the fight of his map while the button is held or mashed, else null.
func watch(a: Arena, at: Vector2) -> void:
	var walks: Dictionary[int, PackedVector2Array] = {}
	if a == null:
		_walks.clear()
		return
	for h: HereticSim in a.heretics:
		if h.alive() and h.pos.distance_squared_to(at) < NEAR_PX * NEAR_PX:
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


## Whether the next blow of `p` with `held` along aim code `aim`, for tile `cell`, waits.
func waits(a: Arena, p: Player, held: ItemStack, aim: int, cell: Vector2i) -> bool:
	var item: StringName = held.id if held != null else &""
	var blow: Combat.Attack = Combat.attack_of(p, item)
	if off or a == null or blow == null:
		return false
	if a.burns(p):
		return true
	if blow.kind != Combat.Kind.MELEE:
		return false
	if Farming.is_harvest_swing(a.data, item, cell) or Combat.is_mining_swing(a.data, item, cell):
		return false
	var dir: Vector2 = Combat.aim_vector(aim)
	var ticks: int = Combat.impact_tick(item) / (Config.THIEF_PACE if Thief.blades(p, item) else 1)
	for h: HereticSim in a.heretics:
		if h.alive() and (h.rooted() and BladeWall.next_to(Aim.feet_cell(h.pos), cell) or _meets(a, p, dir, h.id, h.pos, blow, ticks)):
			return false
	for c: CreatureSim in a.hunted():
		if c.alive() and _meets(a, p, dir, -1 - c.id, c.pos, blow, ticks):
			return false
	return not BladeWall.stands_in(a, p.sim_position, dir, blow.reach, blow.arc_deg, cell)


## It is under his blade now, and walking on as it does it will be when that comes down. To the side he is not so strict: the mouse is on its way too.
func _meets(a: Arena, p: Player, dir: Vector2, id: int, pos: Vector2, blow: Combat.Attack, ticks: int) -> bool:
	var arc: float = blow.arc_deg + BladeWall.SPARE_DEG
	if not Combat.melee_hits(a.data, p.sim_position, dir, pos, blow.reach, arc):
		return false
	var walk: PackedVector2Array = _walks.get(id, PackedVector2Array())
	var on: Vector2 = (pos - walk[0]) / (walk.size() - 1) * ticks if walk.size() > 1 else Vector2.ZERO
	return (pos + on).distance_to(p.sim_position) <= blow.reach - SPARE_PX or on.dot(pos - p.sim_position) <= 0.0
