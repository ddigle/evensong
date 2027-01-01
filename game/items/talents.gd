class_name Talents
extends RefCounted
## docs/design/gear-late.md "가" (● R124: the elites' marks): three elites of a kind of the second dungeon felled (fought), and that kind's two tricks are open to the
## character: at the anvil one of the two is cut into a piece of silver gear (Crafting.Recipe.rune; the hound's into the weapon, the bloated one's into the
## armour, the root's into the hat). It is the piece's own from then on (ItemStack.rune, which the bag, the chest and the character file carry): it stays through a break and does
## nothing while broken; another cut in takes its place. No damage and no defence, and nothing on a boss himself.
##
## This object is one character's: how many of each kind he felled (the character file's "talents"). A player whose `Player.talents` is null has none of the
## rules (an ally of the tests). In a session the host has one for everybody, begun with what his character
## brought (NetProtocol's sheet): it counts, tells each guest of his own (SessionHost._send_elites), whose character keeps the number, and asks it whether a talent he
## would cut in is open.

## What ItemStack.rune says. Two to a kind of KINDS, in its order, each named after the trick it is (NamesKo.TRICKS, the kind's first and its other). The files
## carry these numbers: append only.
enum { NONE, FANGS, LEADER, WIDE, SCATTERED, SPITS, HIDDEN }
const KINDS: Array[StringName] = [HereticSim.HOUND, HereticSim.BLOATED, HereticSim.ROOT]
## The part of the gear a kind's are cut into (Gear.PARTS; -1: the weapon).
const PART_OF: Array[int] = [-1, Gear.PART_TOP, Gear.PART_HAT]
## The last number this build has a rule for.
const LAST: int = HIDDEN

## The elites felled, by kind. A kind this build does not know is kept.
var felled: Dictionary[StringName, int] = {}
## The kinds whose talents opened and whose rows he has not been shown since (CraftingPanel._show_new; not saved).
var fresh: Array[StringName] = []
## The kinds felled since Main last looked (Main._watch_talents), in turn.
var news: Array[StringName] = []
## Ticks in which the next blow has FANGS' bite (slip).
var slipped: int = 0
## How many blows had it so far (spend): the light before his hand flies off with each (TalentLight).
var bitten: int = 0


static func kind_of(rune: int) -> StringName:
	return KINDS[(rune - 1) / 2] if rune > NONE and rune <= LAST else &""


## Whether `rune` may be on `item` and has a rule: silver gear of its kind's part.
static func fits(item: StringName, rune: int) -> bool:
	return rune > NONE and rune <= LAST and Gear.is_silver(item) and Gear.part_of(item) == PART_OF[(rune - 1) / 2]


## The one that works on `stack` now (NONE while it is broken).
static func working(stack: ItemStack) -> int:
	return stack.rune if stack != null and not stack.broken() and fits(stack.id, stack.rune) else NONE


## Whether `p` wears `rune` and it works where he is.
static func wears(p: Player, rune: int) -> bool:
	return p.talents != null and p.gear_on and Gear.wearing(p.inventory).any(func(s: ItemStack) -> bool: return working(s) == rune)


## Whether this build has rules for `kind`'s two.
static func known(kind: StringName) -> bool:
	return KINDS.has(kind) and KINDS.find(kind) * 2 < LAST


func count(kind: StringName) -> void:
	var had: int = felled.get(kind, 0)
	felled[kind] = mini(had + 1, CharacterSave.FIT_MAX)
	if felled[kind] == Config.TALENT_ELITES:
		fresh.append(kind)
	news.append(kind)


func open(rune: int) -> bool:
	return felled.get(kind_of(rune), 0) >= Config.TALENT_ELITES


func copy() -> Talents:
	var t: Talents = Talents.new()
	t.felled = felled.duplicate()
	return t


func step() -> void:
	slipped = maxi(slipped - 1, 0)


## A foe's blow passed through its dashing player (Player.take_hit), or he dashed while one was on its way to him (dashes).
func slip() -> void:
	slipped = Config.TALENT_SLIP_TICKS


## Whether its player was dashing as the arena last looked (dashes).
var _dashing: bool = false


## Player `p` as arena `a` steps: a dash begun while a foe winds up a blow at him is a slip too, with FANGS in his hand. Most dashes are out of a blow's way, not
## through it: an ordinary hand had 10 of these in 20 minutes of the second dungeon, and 2 foes stopped (docs/design/gear-late.md "가"). Not for a boss's blow (Talents).
func dashes(a: Arena, p: Player) -> void:
	var was: bool = _dashing
	_dashing = p.vitals.dashing()
	if was or not _dashing or not p.gear_on or working(p.inventory.selected_stack()) != FANGS:
		return
	if a.heretics.any(func(h: HereticSim) -> bool: return h.telegraphing() and h.has_target and h.target_id == p.get_instance_id()):
		slip()
		a.count("talent_slipped")
		a.tell_slip(p)


## What of the weapon's `rune` goes with a basic attack let go now: FANGS only after a slip.
func with_blow(rune: int) -> int:
	return NONE if rune == FANGS and slipped == 0 else rune


## A blow with FANGS met somebody, or an arrow with it was let go: it was the one.
func spend() -> void:
	slipped = 0
	bitten += 1


## For how many ticks yet `p`'s next blow bites, with what he has in hand (0: it does not).
static func bites_for(p: Player) -> int:
	if p.talents == null or p.talents.slipped == 0 or not p.gear_on or not p.vitals.alive():
		return 0
	return p.talents.slipped if working(p.inventory.selected_stack()) == FANGS else 0


## Elite `h` is no more: it counts for everybody who fought it, whoever struck last. A bloated one that burst by itself too (Arena): once it is beside him
## nothing stops that, and a pickaxe or a sickle has two blows till then, so a miner and a herbalist felled none of 21 (docs/design/gear-late.md "가").
static func fought(h: HereticSim) -> void:
	if not h.elite or not KINDS.has(h.kind):
		return
	for by: int in h.met:
		var p: Player = instance_from_id(by) as Player
		if p != null and p.talents != null:
			p.talents.count(h.kind)


## Heretic `h` was killed in `a` (Arena._on_killed): `fought`, and killed by a blow with LEADER (Arena.striking_rune) the ordinary foes that see it fall
## cower, each once in its life. By one with FANGS the nearest of them stands still in its place: a silver weapon fells most of them with one blow.
static func fell(a: Arena, h: HereticSim) -> void:
	fought(h)
	if a.striking_rune == FANGS:
		var near: HereticSim = null
		for o: HereticSim in a.heretics:
			if o != h and o.alive() and not o.elite and not o.stunned() and _sees(a, o, h) and (near == null or o.pos.distance_to(h.pos) < near.pos.distance_to(h.pos)):
				near = o
		if near != null:
			bites(a, near)
	if a.striking_rune != LEADER:
		return
	for o: HereticSim in a.heretics:
		if o != h and o.alive() and not o.elite and not o.cowed and _sees(a, o, h) and a.stun_heretic(o, Config.TALENT_COWER_TICKS):
			o.cowed = true
			o.by_talent = true
			a.count("talent_cowed")


## Whether foe `o` is near enough to `h` as that falls, and nothing stands between.
static func _sees(a: Arena, o: HereticSim, h: HereticSim) -> bool:
	return o.pos.distance_to(h.pos) <= Config.TALENT_COWER_PX and Combat.line_clear(a.data, Combat.body_point(h.pos), Combat.body_point(o.pos))


## A blow of FANGS on heretic `h`, still alive: an ordinary one stands still, whatever it was at. Whether it does.
static func bites(a: Arena, h: HereticSim) -> bool:
	if a.striking_rune != FANGS or h.elite or not a.stun_heretic(h, Config.TALENT_FANGS_TICKS):
		return false
	h.by_talent = true
	a.count("talent_bitten")
	return true


## How far heretic `h` sees `p`: less far by a corruption pool with SCATTERED on.
static func sight(a: Arena, h: HereticSim, p: Player) -> float:
	return h.sight() * (Config.TALENT_HIDDEN_PCT / 100.0 if not a.pools.is_empty() and p.talents != null and wears(p, SCATTERED) and a.pools.any(func(pool: Arena.Fire) -> bool: return _by(pool, p))
		else 1.0)


## How many ticks more corruption pool `pool` loses in this one: with WIDE on somebody by it.
static func dries(pool: Arena.Fire, players: Array[Player]) -> int:
	return Config.TALENT_DRIES if players.any(func(p: Player) -> bool: return drying(pool, p)) else 0


static func drying(pool: Arena.Fire, p: Player) -> bool:
	return p.talents != null and _by(pool, p) and wears(p, WIDE)


## Whether foe's bolt `b` goes slowly this tick, TALENT_DRAG_PCT of its way: near somebody up with SPITS on (Arena's own bolts and spits: a boss's are
## BossFight's). With nobody given as it went before: a session's client flies it by what the host said (NetCombat.FoeShotTrack).
static func drags(b: BossFight.Bolt, players: Array[Player]) -> bool:
	return b.dragged if players.is_empty() else players.any(func(p: Player) -> bool:
		return p.talents != null and p.vitals.alive() and p.sim_position.distance_to(b.pos) <= Config.TALENT_DRAG_PX and wears(p, SPITS))


## The elites up near `p` in `a`, whatever stands between, with HIDDEN on, the nearest first (view only: ShotMarks points to those out of the picture). One that has
## yet to come (the last of an ambush, a shut tomb's) is not there.
static func marks(a: Arena, p: Player) -> Array[HereticSim]:
	var out: Array[HereticSim] = []
	if a == null or not p.vitals.alive() or not wears(p, HIDDEN):
		return out
	for h: HereticSim in a.heretics:
		if h.elite and h.alive() and h.pos.distance_to(p.sim_position) <= Config.TALENT_MARKS_TILES * Config.TILE:
			out.append(h)
	out.sort_custom(func(l: HereticSim, r: HereticSim) -> bool: return l.pos.distance_squared_to(p.sim_position) < r.pos.distance_squared_to(p.sim_position))
	return out


## The tiles of those of `them` that are under the ground: nothing else shows where (DustView.mark).
static func sunk(them: Array[HereticSim]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for h: HereticSim in them:
		if h.sink_in > 0:
			out.append(Aim.feet_cell(h.pos))
	return out


## Whether `p` is by corruption pool `pool`: in it, or so near its edge (nobody stays in one: an ordinary hand was in them for 2 seconds of 20 minutes). None
## of the saint's: what clears those is not a talent's to say (● R77), and nothing of these works on a boss.
static func _by(pool: Arena.Fire, p: Player) -> bool:
	return not pool.saint and not pool.rising() and p.vitals.alive() and p.sim_position.distance_to(pool.pos) <= pool.radius + Config.TALENT_POOL_PX
