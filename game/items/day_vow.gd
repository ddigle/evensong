class_name DayVow
extends RefCounted
## docs/design/gear-late.md "오늘의 차림": one fight of the second dungeon every other day (Config.DAY_EVERY) to be won in other gear than the best he has, for a crystal (Config.DAY_VOWS;
## a row of the relic bench, Crafting.Recipe.day). It is a Vow like the bosses' and held in the same place (Vow.taken): one at a time, broken by the same
## things, but nothing is lost with it: it costs nothing, may be taken again at once, and gives way to a boss's. Of the pairs in the table only those are
## offered he can keep with what he has, and nobody is told of one he did not take. In a session each has his own, which no host knows of: so it
## gives no crystal there, the days and their names alone. This is what can be asked of a world, a bag and the fights (DayFights); Main._watch_day_vow follows one.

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


## All the gear he can put on where he stands: in his bag, on him, in the chests about and of the set he put away (`suit`, in `chest`: null = not known; `alone`:
## all of that chest is his, more sets than that one, Suit.in_turn).
static func owned(inv: Inventory, chests: Array[WorldData.Chest], suit: Suit = null, chest: WorldData.Chest = null, alone: bool = false) -> Array[ItemStack]:
	var out: Array[ItemStack] = Gear.all_of(inv)
	for c: WorldData.Chest in chests:
		out.append_array(c.slots)
	if suit != null and chest != null and not chests.has(chest):
		out.append_array(chest.slots if alone else suit.pieces(chest).values())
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


## The same of the second dungeon under a world of `world_seed`, `size` tiles, of which nothing else is known (a guest who was not down there yet): by its rooms.
static func has_rooms(id: StringName, world_seed: int, size: Vector2i) -> bool:
	return QuietRooms.roams(world_seed, size, Config.MAP_DUNGEON2).size() >= 2 if Vow.boss_of(id) == Config.DAY_PACK \
		else not QuietRooms.ambushes(world_seed, size, Config.MAP_DUNGEON2).is_empty()


## Whether vow `id`, taken, can never be kept in `d` any more (`f`: its fights as they are known, null: nobody was there yet): a pack's, with none about and
## none to come. Not an ambush's: its rooms rest for a while only.
static func hopeless(id: StringName, d: WorldData, f: DayFights) -> bool:
	return Vow.boss_of(id) == Config.DAY_PACK and over(id, f) and (f == null or not f.about) and not Roamers.may_come(d)


## Whether the player at `at` is near enough to that fight to be told what he took: a few steps from a room that can be sprung, or a pack is heard (one that
## counts: `from`, first; in a session one that was no fight yet too).
static func near(id: StringName, f: DayFights, at: Vector2, from: int) -> bool:
	if Vow.boss_of(id) == Config.DAY_PACK:
		return f.heard_at != Vector2.INF and (number(id, f) >= from or not f.pack) and f.heard_at.distance_to(at) * Config.ROAM_CARRY < Sfx.REACH_PX
	return f.rooms.any(func(r: Rect2i) -> bool: return r.grow(Config.VOW_TELL_TILES).has_point(Aim.feet_cell(at)))


## How many of its fights there were, the last one with them: that one's number.
static func number(id: StringName, f: DayFights) -> int:
	return f.sprung if Vow.boss_of(id) == Config.DAY_AMBUSH else f.packs


## The first of them that counts for who takes the vow now: an ambush sprung before that never does, nor a pack that somebody has hurt already.
static func first(id: StringName, f: DayFights) -> int:
	return number(id, f) + int(Vow.boss_of(id) == Config.DAY_AMBUSH or not f.whole) if f != null else 0


## Whether it is fought now: the ambush from the first steps heard on, the pack from the first of them that is after somebody or hurt.
static func fought(id: StringName, f: DayFights) -> bool:
	return f.on if Vow.boss_of(id) == Config.DAY_AMBUSH else f.pack and (f.chasing or not f.whole)


## Nothing of it is left to fight: the ambush over, the pack's leader gone. They may lose him meanwhile, and find him again: it is still the same fight.
static func over(id: StringName, f: DayFights) -> bool:
	return f == null or not (f.on if Vow.boss_of(id) == Config.DAY_AMBUSH else f.pack)


## How many of its fights ended here with nobody left (Ambush.beaten) or with the leader dead (Roamers.beaten).
static func ends(id: StringName, f: DayFights) -> int:
	return f.beaten if Vow.boss_of(id) == Config.DAY_AMBUSH else f.fell


## Whether one has just been won, there having been `since` (ends) before it: not an ambush whose last ones gave up because every way in was shut.
static func won(id: StringName, f: DayFights, since: int) -> bool:
	return ends(id, f) > since and (Vow.boss_of(id) != Config.DAY_AMBUSH or not f.shut)
