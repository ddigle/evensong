class_name Element
extends RefCounted
## R89 (docs/loop.md B; ● gameplay-design §3.0 the mage's row "누구나 마법진에서 기본 인챈트"): the basic enchant, anyone's, at the magic circle
## (Crafting.CIRCLE). An element put on a better weapon or an armour (Gear.max_durability > 0) changes a little of what it does; another element
## takes its place. No rune slots, no higher enchant (the mage's and the rune master's, who are not here yet).
##
## What holds it: the item itself. A piece with an element is an item of its own at the end of ItemDB (variant(): `sword_t1_fire`), its plain
## item's in everything else (plain(): damage, defence, durability, repair, price), so stacks, the save files and the wire hold it as they are.
##   crystals   an ore tile broken gives one now and then, a rock tile rarely (crystal_in: by the world's seed and the tile, the same on a host
##              and alone), every elite heretic one (elite_crystal). Nothing in the generated worlds changes, so an old world has them too.
##   weapons    a basic attack (never a skill, not while broken) lands harder on one sort of enemy (blow): fire on heretics, ice on beasts, earth
##              on the bosses and the shrines. The damage stays what it was (● §2.4 three kinds), nothing is slowed or held.
##   armours    while worn and not broken: ice takes more off what flies at its wearer, earth more off the blows (guard), fire lights a wider
##              ring round him underground (glows; seen by himself).
## Numbers: Config.ELEMENT_*, PROVISIONAL.

const FIRE: StringName = &"fire"
const ICE: StringName = &"ice"
const EARTH: StringName = &"earth"
const ALL: Array[StringName] = [FIRE, ICE, EARTH]
## The crystals (ItemDB), in ALL's order.
const CRYSTALS: Array[StringName] = [&"crystal_fire", &"crystal_ice", &"crystal_earth"]

## What a weapon's blow lands on (RARE: a rare creature, which no element makes harder to take alive).
enum Foe { HERETIC, BEAST, BOSS, SHRINE, RARE }
## How a hit comes to a player (Player.take_hit's `how`; NONE: a pool, falling stone, a body that bursts; FIRE: burning ground).
enum Hit { NONE, BLOW, SHOT, FIRE }


## The crystal of `element`.
static func crystal(element: StringName) -> StringName:
	return CRYSTALS[ALL.find(element)]


## The item `gear` is with `element` on it (`gear` a plain one or one with another element).
static func variant(gear: StringName, element: StringName) -> StringName:
	return StringName("%s_%s" % [plain(gear), element])


## The item without its element (any other item: itself).
static func plain(item: StringName) -> StringName:
	var def: ItemDB.ItemDef = ItemDB.get_def(item)
	return def.plain if def != null and not def.plain.is_empty() else item


## The element on `item` (&"" = none).
static func of(item: StringName) -> StringName:
	var def: ItemDB.ItemDef = ItemDB.get_def(item)
	return def.element if def != null else &""


## The element that works on `stack` now (none while it is broken: it is its base item then).
static func working(stack: ItemStack) -> StringName:
	return of(stack.id) if stack != null and not stack.broken() else &""


## Every item that may have an element, in ItemDB's order.
static func gear() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ItemDB.ids():
		if ItemDB.get_def(id).durability > 0 and of(id).is_empty():
			out.append(id)
	return out


## Creature `c` as a Foe. loop 12-24: ice on a tier-1 bow killed the fox and the owl before the snare's share of HP (Config.CAPTURE_HP_PCT).
static func foe_of(c: CreatureSim) -> Foe:
	return Foe.RARE if c.rare() else Foe.BEAST


## The damage `amount` of a basic attack with `element` on a `foe`, rounded to nearest.
static func blow(amount: int, element: StringName, foe: Foe) -> int:
	var pct: int = 0
	match foe:
		Foe.HERETIC:
			pct = Config.ELEMENT_FIRE_HERETIC_PCT if element == FIRE else 0
		Foe.BEAST:
			pct = Config.ELEMENT_ICE_BEAST_PCT if element == ICE else 0
		Foe.BOSS, Foe.SHRINE:
			pct = Config.ELEMENT_EARTH_BOSS_PCT if element == EARTH else 0
	return amount if pct == 0 else roundi(amount * (100 + pct) / 100.0)


## `n` crystals out of `inv`, each of the kind it then has the most of (of as many, the first in CRYSTALS): how many of which; {}: it has not so many.
static func spare(inv: Inventory, n: int) -> Dictionary[StringName, int]:
	var left: Dictionary[StringName, int] = {}
	for id: StringName in CRYSTALS:
		left[id] = inv.count_of(id)
	var out: Dictionary[StringName, int] = {}
	for i: int in n:
		var most: StringName = CRYSTALS[0]
		for id: StringName in CRYSTALS:
			if left[id] > left[most]:
				most = id
		if left[most] == 0:
			return {}
		left[most] -= 1
		out[most] = out.get(most, 0) + 1
	return out


## Takes those (spare) out of `inv`; false: it has not so many, and nothing was taken.
static func spend(inv: Inventory, n: int) -> bool:
	var due: Dictionary[StringName, int] = spare(inv, n)
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		if s != null and due.get(s.id, 0) > 0:
			var id: StringName = s.id
			due[id] -= inv.remove(i, due[id])
	return not due.is_empty()


## Whether `element` works on one of the pieces `inv` wears (two of the same count as one).
static func worn_with(inv: Inventory, element: StringName) -> bool:
	return Gear.wearing(inv).any(func(s: ItemStack) -> bool: return working(s) == element)


## The defence the elements on what is worn add against a hit that comes as `how`.
static func guard(inv: Inventory, how: Hit) -> int:
	var by: StringName = guarding(inv, how)
	return 0 if by.is_empty() else Config.ELEMENT_ICE_SHOT_DEFENCE if by == ICE else Config.ELEMENT_EARTH_BLOW_DEFENCE


## The element that does it (&"": none).
static func guarding(inv: Inventory, how: Hit) -> StringName:
	var by: StringName = ICE if how == Hit.SHOT else EARTH if how == Hit.BLOW else &""
	return by if not by.is_empty() and worn_with(inv, by) else &""


## Whether an armour worn lights a wider ring round its wearer.
static func glows(inv: Inventory) -> bool:
	return worn_with(inv, FIRE)


## The crystal in wall tile `c` of `data` when it breaks (&"" = none): the seed's, the map's and the tile's own, no random stream drawn on.
static func crystal_in(data: WorldData, c: Vector2i, ore: bool) -> StringName:
	var roll: int = absi(hash(Vector4i(c.x, c.y, data.map_id, data.world_seed)))
	if roll % 1000 >= (Config.CRYSTAL_ORE_PERMILLE if ore else Config.CRYSTAL_ROCK_PERMILLE):
		return &""
	return CRYSTALS[(roll / 1000) % CRYSTALS.size()]


## The crystal an elite's kill leaves, by the serial of the drop it is (mixed: a kill takes as many serials as its rows, so counting them off
## would give the elites of three rows one element for ever).
static func elite_crystal(serial: int) -> StringName:
	return CRYSTALS[absi(hash(Vector2i(serial, CRYSTALS.size()))) % CRYSTALS.size()]
