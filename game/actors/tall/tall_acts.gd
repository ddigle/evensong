class_name TallActs
extends RefCounted
## View only (● R124): which of its sheet's movements a tall figure shows for what the rules have it do, and which of its frames when. The rules know nothing of
## it: whatever a sheet's own timing is, its blow is seen on the tick on which theirs lands, and it begins and ends with theirs.

const HURT: StringName = &"hurt"
const DEATH: StringName = &"death"
## On one knee, for as long as it is down: it is not dead. Its own form (TallSheet, `enter`).
const DOWN: StringName = &"down"
const DASH: StringName = &"dash"
const DRINK: StringName = &"drink"
const THROW: StringName = &"throw"
## What shows a body action (RigData.Anim): its own movement, and what stands in for it, the nearest first. PROVISIONAL (by eye): a blow with another tool is
## still seen to be one, and else, as for what is strewn, a throw: an empty hand, but the arm goes over and comes down as it lands. For the bow and the can nothing is.
const SHOWN: Dictionary[int, Array] = {
	RigData.Anim.PICKAXE: [&"pickaxe", &"axe", &"hoe", &"sword", &"throw"],
	RigData.Anim.AXE: [&"axe", &"pickaxe", &"hoe", &"sword", &"throw"],
	RigData.Anim.HOE: [&"hoe", &"pickaxe", &"axe", &"sword", &"throw"],
	RigData.Anim.SICKLE: [&"sickle", &"sword", &"axe", &"throw"],
	RigData.Anim.SWORD: [&"sword", &"sickle", &"axe", &"throw"],
	RigData.Anim.WATERING: [&"watering"],
	RigData.Anim.BOW: [&"bow"],
	RigData.Anim.MAGIC: [&"magic", &"throw"],
	RigData.Anim.THROW: [&"throw"],
	RigData.Anim.HURT: [HURT],
	RigData.Anim.DEATH: [DOWN, DEATH],
}


## The movement of `sheet` that shows action or pose `anim`; IDLE: it has none. `drinks`: what is drunk plays the action of a cast (Config.DRINK_ANIM).
## `stroke`: which of a weapon's blows it is (Strokes.shows), if the sheet has it.
static func of(sheet: TallSheet, anim: int, drinks: bool, stroke: StringName = &"") -> StringName:
	if not stroke.is_empty() and sheet.moves.has(stroke):
		return stroke
	var all: Array = [DRINK] if drinks else SHOWN.get(anim, [])
	for m: StringName in all:
		if sheet.moves.has(m):
			return m
	return TallSheet.IDLE


## What a class's figure has in its hand of `item`, the thing in his: the weapon of its class by its tier, and anything else by its name (&"torch", &"hoe"),
## another class's weapon too, whose tier is in it (&"pickaxe_t1"). Of what its sheet has no picture of, its hand is empty (TallSheet.Move.shows).
static func held(class_id: String, item: StringName) -> StringName:
	var plain: StringName = Element.plain(item)
	if plain.is_empty():
		return TallSheet.NONE
	if Gear.base(plain) != Config.CLASS_WEAPONS.get(Thief.look(class_id), &""):
		return plain
	return TallSheet.KINDS[clampi(Gear.tier(plain), 0, TallSheet.KINDS.size() - 1)]


## By Gear.look_of's numbers: the layers of a sheet that show it.
const HATS: Array[StringName] = [&"", &"hat:iron", &"hat:silver"]
const TOPS: Array[StringName] = [&"", &"top:iron", &"top:hide", &"top:silver"]


## What is drawn over the body of who is seen to wear `look` (Gear.look_of). Of a number there is no picture for, another build's, nothing.
static func worn(look: int) -> Array[StringName]:
	var hat: int = look & 7 if look & Gear.LOOK_HIDES_HAT == 0 else 0
	var top: int = look >> Gear.LOOK_TOP_AT & 7
	var out: Array[StringName] = []
	if top > 0 and top < TOPS.size():
		out.append(TOPS[top])
	if hat > 0 and hat < HATS.size():
		out.append(HATS[hat])
	return out


## What he does with the weapon of his class whatever he has in his hand, which is not seen then: on his knee he leans on it, and he raises it in a rite (and with
## holy water). A sheet has but one body in those, with the basic one drawn in.
const WITH_OWN: Array[StringName] = [DOWN, &"magic"]


## What is in the hand of `who` in movement `named` of his sheet, `m`.
static func with_own(who: Character, named: StringName, m: TallSheet.Move) -> StringName:
	return who.arms if WITH_OWN.has(named) and not m.src.has(TallSheet.BODY) and not TallSheet.KINDS.has(who.wields) else who.wields


## The frame of `m`, its DOWN, `since` so many ticks: onto its knee, and there it breathes.
static func down(m: TallSheet.Move, since: float) -> int:
	if m.enter > 0 and since < m.enter_ticks:
		return clampi(floori(since * m.enter / m.enter_ticks), 0, m.enter - 1)
	return m.enter + posmod(floori((since - (m.enter_ticks if m.enter > 0 else 0)) / m.ticks), m.frames - m.enter)


## And that as it gets up from there, `since` so many: the way it went down, back.
static func up(m: TallSheet.Move, since: float) -> int:
	return clampi(m.enter - 1 - floori(since * m.enter / m.enter_ticks), 0, maxi(m.enter - 1, 0))


## The tick of a movement that `lasts` so many and lands on `land`, that is to be seen `since` so many ticks after one began what goes on far longer: he raises what he
## holds as ever and then keeps it up, where his clothes still go, to and fro, and never comes to his way back. PROVISIONAL (by eye): STAYS of what is left of it, and a
## tick of that for each STAYS_TICKS.
const STAYS: float = 0.75
const STAYS_TICKS: int = 4
static func kept(since: int, lasts: int, land: int) -> int:
	return since if since < land else land + int(pingpong((since - land) / STAYS_TICKS, floorf((lasts - land) * STAYS)))


## The frame of `m`, in its row `row`, at `tick` of what `lasts` so many and lands on `land` (-1: nothing does): all of them within that time, and held on the last; of one
## that says how it comes back (TallSheet.Move.back) on the last before that.
static func frame(m: TallSheet.Move, tick: float, lasts: float, land: int = -1, row: int = 0) -> int:
	if row < m.lands.size() and land > 0 and land < lasts:
		var at: int = m.lands[row]
		if tick < land:
			return clampi(floori(tick * at / land), 0, maxi(at - 1, 0))
		return clampi(at + floori((tick - land) * (m.frames - at) / (lasts - land)), at, m.frames - 1 - m.back)
	return clampi(floori(tick * m.frames / maxf(lasts, 1.0)), 0, m.frames - 1)
