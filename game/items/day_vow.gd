class_name DayVow
extends RefCounted
## docs/design/gear-late.md "오늘의 차림": one fight of the second dungeon every other day (Config.DAY_EVERY) to be won in other gear than the best he has, for a crystal (Config.DAY_VOWS;
## a row of the relic bench, Crafting.Recipe.day). It is a Vow like the bosses' and held in the same place (Vow.taken): one at a time, broken by the same
## things, but nothing is lost with it: it costs nothing, may be taken again at once, and gives way to a boss's. Of the pairs in the table only those are
## offered he can keep with what he has, and nobody is told of one he did not take. Alone only so far: a session shows no row and counts nothing.
## This is what can be asked of a world and a bag; Main._watch_day_vow follows the fight.

## Those of the table that still have their days (not "off").
static func offered(table: Dictionary[StringName, Dictionary] = Config.DAY_VOWS) -> Array[StringName]:
	return table.keys().filter(func(id: StringName) -> bool: return not table[id].has("off"))


## Of `ids`, from the day's place in them on, the first that `may` (id -> bool) allows (&"" = none). So the day's stays the same as long as he can keep
## it, and where he can keep them all one kept is followed by another. They move on every Config.DAY_EVERY days.
static func pick(world_seed: int, day: int, may: Callable, ids: Array[StringName] = offered()) -> StringName:
	if ids.is_empty():
		return &""
	var from: int = posmod(hash([world_seed, 11]) + day / Config.DAY_EVERY, ids.size())
	for i: int in ids.size():
		var id: StringName = ids[(from + i) % ids.size()]
		if may.call(id):
			return id
	return &""


## All the gear he can put on where he stands: in his bag, on him, in the chests about and of the set he put away (`suit`, in `chest`: null = not known).
static func owned(inv: Inventory, chests: Array[WorldData.Chest], suit: Suit = null, chest: WorldData.Chest = null) -> Array[ItemStack]:
	var out: Array[ItemStack] = Gear.all_of(inv)
	for c: WorldData.Chest in chests:
		out.append_array(c.slots)
	if suit != null and chest != null and not chests.has(chest):
		out.append_array(suit.pieces(chest).values())
	return out.filter(func(s: ItemStack) -> bool: return s != null and Gear.max_durability(s.id) > 0)


## Whether vow `id` is one for a player of `class_id` who has `gear` (owned): from his silver weapon on, for without one the iron is his best; in iron
## only with a weapon and a coat of it that are whole; and bare only with armour that is whole to take off: who has none goes so every day.
static func suits(id: StringName, class_id: String, gear: Array[ItemStack]) -> bool:
	var weapon: Callable = func(s: ItemStack) -> bool: return Gear.base(s.id) == Combat.class_weapon(class_id)
	if not gear.any(func(s: ItemStack) -> bool: return weapon.call(s) and Gear.tier(s.id) >= 2):
		return false
	if Vow.number(id, "bare", class_id) > 0:
		return gear.any(func(s: ItemStack) -> bool: return Gear.part_of(s.id) >= 0 and not s.broken())
	if Vow.number(id, "iron", class_id) == 0:
		return true
	var iron: Array[ItemStack] = gear.filter(func(s: ItemStack) -> bool: return Gear.tier(s.id) == 1 and not s.broken())
	return iron.any(weapon) and iron.any(func(s: ItemStack) -> bool: return Gear.part_of(s.id) == Gear.PART_TOP)


## Whether the fight of vow `id` is to be had in second dungeon `d` (`a`: its arena, null: nobody was there yet): its ambush rooms may all be at rest,
## and where every den of the packs is cleansed none comes any more (Roamers.may_come; a few worlds have no rooms for one).
static func is_there(id: StringName, d: WorldData, a: Arena) -> bool:
	if Vow.boss_of(id) == Config.DAY_PACK:
		return Roamers.may_come(d)
	if a != null and a.ambush != null:
		return a.ambush.places.any(func(p: Ambush.Place) -> bool: return p.rest <= 0)
	return not QuietRooms.ambushes(d.world_seed, d.size, d.map_id).is_empty()


## Whether vow `id`, taken, can never be kept in `d` any more: a pack's, with none about and none to come. Not an ambush's: its rooms rest for a while only.
static func hopeless(id: StringName, d: WorldData, a: Arena) -> bool:
	return Vow.boss_of(id) == Config.DAY_PACK and over(id, a) and not Roamers.may_come(d)


## Whether the player at `at` is near enough to that fight to be told what he took: a few steps from a room that can be sprung, or a pack is heard (one that
## counts: `from`, first).
static func near(id: StringName, a: Arena, at: Vector2, from: int) -> bool:
	if Vow.boss_of(id) == Config.DAY_PACK:
		return a.roamers != null and a.roamers.lead != null and number(id, a) >= from and a.roamers.lead.pos.distance_to(at) * Config.ROAM_CARRY < Sfx.REACH_PX
	return a.ambush != null and a.ambush.places.any(func(p: Ambush.Place) -> bool:
		return p.rest <= 0 and p.floor.grow(Config.VOW_TELL_TILES).has_point(Aim.feet_cell(at)))


## How many of its fights there were in `a`, the last one with them: that one's number.
static func number(id: StringName, a: Arena) -> int:
	if Vow.boss_of(id) == Config.DAY_AMBUSH:
		return a.ambush.sprung if a.ambush != null else 0
	return a.roamers.packs if a.roamers != null else 0


## The first of them that counts for who takes the vow now: an ambush sprung before that never does, nor a pack that somebody has hurt already.
static func first(id: StringName, a: Arena) -> int:
	if a == null:
		return 0
	return number(id, a) + int(Vow.boss_of(id) == Config.DAY_AMBUSH or not _whole(a.roamers))


## Whether the pack is there with all of them alive and unhurt.
static func _whole(r: Roamers) -> bool:
	return r != null and r.lead != null and r.others.size() == Config.ROAM_PACK \
		and ([r.lead] + r.others).all(func(h: HereticSim) -> bool: return h.alive() and h.hp >= h.max_hp())


## Whether it is fought now: the ambush from the first steps heard on, the pack from the first of them that is after somebody or hurt.
static func fought(id: StringName, a: Arena) -> bool:
	if Vow.boss_of(id) == Config.DAY_AMBUSH:
		return a.ambush != null and a.ambush.on
	return a.roamers != null and a.roamers.lead != null and (not _whole(a.roamers)
		or ([a.roamers.lead] + a.roamers.others).any(func(h: HereticSim) -> bool: return h.has_target))


## Nothing of it is left to fight: the ambush over, the pack's leader gone. They may lose him meanwhile, and find him again: it is still the same fight.
static func over(id: StringName, a: Arena) -> bool:
	if a == null:
		return true
	if Vow.boss_of(id) == Config.DAY_AMBUSH:
		return a.ambush == null or not a.ambush.on
	return a.roamers == null or a.roamers.lead == null


## How many of its fights ended here with nobody left (Ambush.beaten) or with the leader dead (Roamers.beaten).
static func ends(id: StringName, a: Arena) -> int:
	if Vow.boss_of(id) == Config.DAY_AMBUSH:
		return a.ambush.beaten if a.ambush != null else 0
	return a.roamers.beaten if a.roamers != null else 0


## Whether one has just been won, there having been `since` (ends) before it: not an ambush whose last ones gave up because every way in was shut.
static func won(id: StringName, a: Arena, since: int) -> bool:
	return ends(id, a) > since and (Vow.boss_of(id) != Config.DAY_AMBUSH or a.ambush.shut_out < Config.AMBUSH_SHUT_OUT)
