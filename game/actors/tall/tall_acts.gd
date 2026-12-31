class_name TallActs
extends RefCounted
## View only (● R124): which of its sheet's movements a tall figure shows for what the rules have it do, and which of its frames when. The rules know nothing of
## it: whatever a sheet's own timing is, its blow is seen on the tick on which theirs lands, and it begins and ends with theirs.

const HURT: StringName = &"hurt"
const DEATH: StringName = &"death"
const DASH: StringName = &"dash"
const DRINK: StringName = &"drink"
## What shows a body action (RigData.Anim): its own movement, and what stands in for it, the nearest first. PROVISIONAL (by eye): a blow with another tool is
## still seen to be one; for the bow, the can and a cast nothing is.
const SHOWN: Dictionary[int, Array] = {
	RigData.Anim.PICKAXE: [&"pickaxe", &"axe", &"hoe", &"sword"],
	RigData.Anim.AXE: [&"axe", &"pickaxe", &"hoe", &"sword"],
	RigData.Anim.HOE: [&"hoe", &"pickaxe", &"axe", &"sword"],
	RigData.Anim.SICKLE: [&"sickle", &"sword", &"axe"],
	RigData.Anim.SWORD: [&"sword", &"sickle", &"axe"],
	RigData.Anim.WATERING: [&"watering"],
	RigData.Anim.BOW: [&"bow"],
	RigData.Anim.MAGIC: [&"magic"],
	RigData.Anim.THROW: [&"throw"],
	RigData.Anim.HURT: [HURT],
	RigData.Anim.DEATH: [DEATH],
}


## The movement of `sheet` that shows action or pose `anim`; IDLE: it has none. `drinks`: what is drunk plays the action of a cast (Config.DRINK_ANIM).
static func of(sheet: TallSheet, anim: int, drinks: bool) -> StringName:
	var all: Array = [DRINK] if drinks else SHOWN.get(anim, [])
	for m: StringName in all:
		if sheet.moves.has(m):
			return m
	return TallSheet.IDLE


## What a class's figure has in its hand of `item`, the thing in his: the weapon of its class by its tier, and else nothing. PROVISIONAL (● R124, by the
## supervisor's word): of a torch, an axe or a hoe there is no picture yet, and none of a thief's daggers.
static func held(class_id: String, item: StringName) -> StringName:
	var plain: StringName = Element.plain(item)
	if plain.is_empty() or Gear.base(plain) != Config.CLASS_WEAPONS.get(Thief.look(class_id), &""):
		return TallSheet.NONE
	return TallSheet.KINDS[clampi(Gear.tier(plain), 0, TallSheet.KINDS.size() - 1)]


## The frame of `m`, in its row `row`, at `tick` of what `lasts` so many and lands on `land` (-1: nothing does): all of them within that time, and held on the last.
static func frame(m: TallSheet.Move, tick: float, lasts: float, land: int = -1, row: int = 0) -> int:
	if row < m.lands.size() and land > 0 and land < lasts:
		var at: int = m.lands[row]
		if tick < land:
			return clampi(floori(tick * at / land), 0, maxi(at - 1, 0))
		return clampi(at + floori((tick - land) * (m.frames - at) / (lasts - land)), at, m.frames - 1)
	return clampi(floori(tick * m.frames / maxf(lasts, 1.0)), 0, m.frames - 1)
