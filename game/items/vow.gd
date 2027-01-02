class_name Vow
extends RefCounted
## docs/design/gear-late.md "나": a boss may be called back with one condition on the fight (Config.VOWS, one row of the relic bench each). Kept from its
## waking to its fall, the player's silver weapon goes by that deed's name from then on: the name is the character's, not the weapon's, so none is lost with a
## weapon that breaks. Broken, it is over at once; the boss still waits and pays as any called one, and the next try is the next call's. The tomb's root is
## brought back with one too (Config.TOMB_ROOT): kept from the tomb's opening on, in its room (Main._watch_tomb_vow). Nothing here adds
## damage or defence. It is this machine's own, in a session too (Main._watch_vow, _watch_vow_in_session, _vow_won): nobody else is told that one was taken or
## broken, only of the name that comes of it (NetSession.tell_deeds). The character file keeps it (CharacterSave "deeds"). The vow of the day (DayVow) is one more of these, on a fight that is no boss's.
## What a character did who began again with empty hands (Afresh) is kept here too: it gives names as well, and so does what he did first in iron (FirstDeed).
## Those last ones his iron weapon goes by too (names_it).

## The deeds done; the last this build knows is the one shown: the last done, or the one chosen since (turn).
## Whether the world open here has wide dungeons (DungeonSet; Main says as it opens): some numbers were measured there anew.
static var wide: bool = false

var names: Array[StringName] = []
## Those of them he had silver put into at the anvil (Crafting.Recipe.gleams): the character file's "gleams".
var gleams: Array[StringName] = []
## The one taken with a call and neither kept nor broken yet (&"" = none), the world it was taken in, and whether its fight has begun: opened again after
## that the boss sleeps whole, so the vow is broken (nobody gets a second try by leaving).
var taken: StringName = &""
var world: String = ""
var begun: bool = false
## The vows of the day done, in all, and the world and its day of the last one: that world has no other for Config.DAY_EVERY days. Another world has days of its own.
var days: int = 0
var day_world: String = ""
var day_done: int = 0
## The world he is in with empty hands (Afresh; "" = none), and the fewest days it ever took him (0 = never done).
var afresh: String = ""
var fewest: int = 0


func take(id: StringName, world_name: String) -> void:
	taken = id
	world = world_name
	begun = false
	if not id.is_empty():
		again = &""


## It is over, kept or not.
func drop() -> void:
	take(&"", "")


## The last boss's vow that broke, and the world it did in: once that boss lies dead it may be taken again on the spot, by the door of its room (lies_open; F,
## FKey.Does.AGAIN), at the bench's price. Not in the file: who leaves the game goes to the bench. Another vow taken ends it.
var again: StringName = &""
var again_world: String = ""
## How long its boss has lain dead (ticks).
var _dead: int = 0


## The taken one broke: over (drop), and it may be taken again.
func broke() -> void:
	var of: StringName = boss_of(taken)
	if of == Config.CALL_LEADER or of == Config.CALL_SAINT:
		again = taken
		again_world = world
		_dead = 0
	drop()


## Each tick of fight `f`, in world `world_name`.
func rest(f: BossFight, world_name: String) -> void:
	_dead = _dead + 1 if _is_of(f, world_name) and f.defeated() else 0


## Whether player `p`, by the door of `f`'s room, may take it again now: a while after its boss fell, so that the press of a fight's last moment does not pay,
## with nothing left lying in there. `joins`: another has called that boss back meanwhile, and he may pay for his own part too, as at the bench (WorldProgress.
## call_refusal): until it wakes.
func lies_open(f: BossFight, p: Player, world_name: String, joins: bool = false) -> bool:
	if not _is_of(f, world_name) or not by_door(f, p):
		return false
	if f.called:
		return joins and not f.sim.awake()
	return f.defeated() and _dead >= Config.VOW_AGAIN_TICKS \
		and not p.data.drops.values().any(func(drop: WorldData.Drop) -> bool: return f.room.holds(Vector2(drop.pos)))


## Whether player `p` stands by a door of `f`'s room, outside (a pillar would stand up on him: BossFight.call_refusal): a session's host asks this of who pays
## for a call with no relic bench near (SessionHost._craft).
static func by_door(f: BossFight, p: Player) -> bool:
	return f != null and f.room != null and p.data != null and f.data == p.data and not f.room.holds(p.sim_position) \
		and f.room.doors.any(func(c: Vector2i) -> bool:
			return (Vector2(c) + Vector2(0.5, 0.5)).distance_to(Combat.body_point(p.sim_position) / Config.TILE) <= Config.VOW_AGAIN_TILES)


func _is_of(f: BossFight, world_name: String) -> bool:
	return not again.is_empty() and again_world == world_name and f != null and f.room != null and boss_of(again) == (Config.CALL_SAINT if f.saint() else Config.CALL_LEADER)


## The taken one was kept: its name is the character's.
func keep() -> void:
	names.erase(taken)
	_gain(taken)
	drop()


## Name `id` is the character's, if the file has room for one more; whether that is news.
func _gain(id: StringName) -> bool:
	if id.is_empty() or names.has(id) or names.size() >= CharacterSave.GIFTS_MAX:
		return false
	names.append(id)
	return true


## The vow of the day was kept in world `world_name` on its day `day`; whether that gave the character a name (Config.DAY_NAMES).
func keep_day(world_name: String, day: int) -> bool:
	drop()
	days = mini(days + 1, CharacterSave.FIT_MAX)
	day_world = world_name
	day_done = mini(day, CharacterSave.FIT_MAX)
	var name: StringName = Config.DAY_NAMES.get(days, &"")
	return _gain(name)


## The boss fell on day `day` of the world he began in with empty hands; whether that gave the character a name (Config.AFRESH_NAMES).
func done_afresh(day: int) -> bool:
	afresh = ""
	fewest = mini(day if fewest == 0 else mini(fewest, day), CharacterSave.FIT_MAX)
	var named: bool = false
	for name: StringName in Config.AFRESH_NAMES:
		if Config.AFRESH_NAMES[name] == 0 or day <= Config.AFRESH_NAMES[name]:
			named = _gain(name) or named
	return named


## Whether the last vow of the day was kept in that world too few days before its day `day` for another.
func done_lately(world_name: String, day: int) -> bool:
	return day_world == world_name and absi(day - day_done) < Config.DAY_EVERY


## How many days it takes to the next name (0: he has them all).
func next_name() -> int:
	for n: int in Config.DAY_NAMES:
		if n > days:
			return n
	return 0


## Those this build has a name for.
func known() -> Array[StringName]:
	return names.filter(func(id: StringName) -> bool: return Config.VOWS.has(id) or Config.DAY_NAMES.values().has(id) or Config.AFRESH_NAMES.has(id) \
		or Config.FIRST_NAMES.has(id))


func shown() -> StringName:
	var all: Array[StringName] = known()
	return all[-1] if not all.is_empty() else &""


## The one of them `item` goes by in the hands of `class_id` (&"" = none): the last that it may.
func goes_by(item: StringName, class_id: String) -> StringName:
	var all: Array[StringName] = of_item(item, class_id)
	return all[-1] if not all.is_empty() else &""


func of_item(item: StringName, class_id: String) -> Array[StringName]:
	return known().filter(func(id: StringName) -> bool: return names_it(item, class_id, id))


## Whether the name `item` goes by has its gleam.
func gleams_on(item: StringName, class_id: String) -> bool:
	return gleams.has(goes_by(item, class_id))


## The name `item` goes by gets its gleam; which name that was (&"" = none, or it had it).
func put_gleam(item: StringName, class_id: String) -> StringName:
	var id: StringName = goes_by(item, class_id)
	if id.is_empty() or gleams.has(id):
		return &""
	gleams.append(id)
	return id


## The colour of name `id`'s gleam, by what sort of deed it is.
static func gleam(id: StringName) -> Color:
	return Config.GLEAMS[Config.DEED_FIRST if Config.FIRST_NAMES.has(id) else Config.DEED_AFRESH if Config.AFRESH_NAMES.has(id) \
		else Config.DEED_DAY if Config.DAY_NAMES.values().has(id) else boss_of(id)]


## Deed `id` was done in iron for the first time; whether that is news.
func done_first(id: StringName) -> bool:
	return _gain(id)


## The next of the names `item` may have is the one shown: the one not shown for the longest, so that each has its turn.
func turn(item: StringName, class_id: String) -> void:
	var all: Array[StringName] = of_item(item, class_id)
	if all.size() > 1:
		names.erase(all[0])
		names.append(all[0])


func copy() -> Vow:
	var v: Vow = Vow.new()
	v.names = names.duplicate()
	v.gleams = gleams.duplicate()
	v.take(taken, world)
	v.begun = begun
	v.days = days
	v.day_world = day_world
	v.day_done = day_done
	v.afresh = afresh
	v.fewest = fewest
	return v


## Whether vow `id` is one of the day's.
static func of_day(id: StringName) -> bool:
	return Config.DAY_VOWS.has(id)


## The boss vow `id` is for (Config.CALL_LEADER, CALL_SAINT; TOMB_ROOT: no boss, the tomb's, taken with no call and for nothing, on its next opening; DAY_AMBUSH, DAY_PACK: the day's; &"" = this build has no such vow).
static func boss_of(id: StringName) -> StringName:
	return _row(id).get("boss", &"")


## The crystal the day's vow `id` gives (&"" = it is none of those).
static func gives(id: StringName) -> StringName:
	return Config.DAY_VOWS[id]["gives"] if of_day(id) else &""


static func _row(id: StringName) -> Dictionary:
	return Config.DAY_VOWS[id] if of_day(id) else Config.VOWS.get(id, {})


## Number `what` of vow `id` for a player of `class_id` ("blows": the most taken, "near": the fewest dashed through, "ticks": the longest it may last; 0 = it
## asks nothing of that kind).
static func number(id: StringName, what: String, class_id: String) -> int:
	if what == "blows" and boss_of(id) == Config.TOMB_ROOT and _in_wide(class_id, 0) > 0:
		return _in_wide(class_id, 0)
	var own: Dictionary = Config.VOW_CLASS.get(id, {})
	var mine: Dictionary = own.get(class_id, {})
	var theirs: Dictionary = Config.WIDE_VOW_CLASS.get(id, {}) if wide else {}
	var here: Dictionary = theirs.get(class_id, {})
	return here.get(what, mine.get(what, _row(id).get(what, 0)))


## The tomb's number for one of `class_id` with pack `pack` in it that is a wide dungeon's own (0: there is none, or this world's are narrow).
static func _in_wide(class_id: String, pack: int) -> int:
	var own: Dictionary = Config.WIDE_TOMB_VOW_BLOWS.get(pack, {}) if wide else {}
	return own.get(class_id, own.get("", 0))


## The most blows vow `id` leaves one of `class_id` in fight `r` (null: any): the tomb's by who is in it (Config.TOMB_VOW_BLOWS).
static func blows(id: StringName, class_id: String, r: FightRecord = null) -> int:
	if r != null and boss_of(id) == Config.TOMB_ROOT and _in_wide(class_id, r.pack) > 0:
		return _in_wide(class_id, r.pack)
	if r != null and boss_of(id) == Config.TOMB_ROOT and Config.TOMB_VOW_BLOWS.has(r.pack):
		var own: Dictionary = Config.TOMB_VOW_BLOWS[r.pack]
		return own.get(class_id, own[""])
	return number(id, "blows", class_id)


## What of vow `id` fight `r` has already broken for the player with node instance id `who` ("blows", "ticks"; "" = nothing). While the fight goes on too:
## of the blows, but for this tick's (FightRecord.step).
static func broken(id: StringName, r: FightRecord, who: int, class_id: String) -> String:
	var most: int = blows(id, class_id, r)
	if most > 0 and r.of(who, FightRecord.Did.BLOWS) > most:
		return "blows"
	var ticks: int = number(id, "ticks", class_id)
	return "ticks" if ticks > 0 and r.ticks > ticks else ""


## How many of the times the vows on `boss` (Config.VOWS' "boss") leave one of `class_id` are over once the fight has lasted `ticks`.
static func times_over(boss: StringName, ticks: int, class_id: String) -> int:
	var n: int = 0
	for id: StringName in Config.VOWS:
		var most: int = number(id, "ticks", class_id)
		n += int(boss_of(id) == boss and most > 0 and ticks > most)
	return n


## The same of a fight that is won (its record finished): what it still lacks too ("near", "share").
static func missed(id: StringName, r: FightRecord, who: int, class_id: String) -> String:
	var why: String = broken(id, r, who, class_id)
	if why.is_empty() and r.of(who, FightRecord.Did.NEAR) < number(id, "near", class_id):
		return "near"
	return "share" if why.is_empty() and r.given(who) < part(id, r, who) else why


## The least `who` had to give to fight `r` of vow `id`: at the tomb what the record says of it (FightRecord.PART), else by the boss's HP (share).
static func part(id: StringName, r: FightRecord, who: int) -> int:
	return r.of(who, FightRecord.PART) if boss_of(id) == Config.TOMB_ROOT else share(id, r.people)


## The least each of `people` who fought vow `id`'s boss together must have given (FightRecord.given); 0 for one alone, who did it all.
static func share(id: StringName, people: int) -> int:
	return BossSim.hp_of(BossSim.SAINT if boss_of(id) == Config.CALL_SAINT else BossSim.LEADER, people) * Config.VOW_SHARE_PCT / (100 * people) if people > 1 else 0


## Whether stack `s` breaks vow `id` of one of `class_id` by being carried or worn (its boss awake or about to wake: holding).
static func breaks_carried(id: StringName, class_id: String, s: ItemStack) -> bool:
	return s != null and number(id, "iron", class_id) > 0 and Gear.max_durability(s.id) > 0 and Gear.tier(s.id) >= 2


## Whether it does by being used in the fight: what Player.bottles_used counts (Potions.release, Purify.pour, SessionClient._bottles).
static func breaks_used(id: StringName, class_id: String, s: ItemStack) -> bool:
	return s != null and number(id, "dry", class_id) > 0 and (Potions.is_drink(s.id) or Purify.is_holy_water(s.id))


## Whether it does by being worn in the fight ("bare": armour of any part, a broken piece too), wherever it is now.
static func breaks_worn(id: StringName, class_id: String, s: ItemStack) -> bool:
	return s != null and number(id, "bare", class_id) > 0 and Gear.part_of(s.id) >= 0


## What `p` has now that vow `id` forbids, its boss awake or about to wake: every silver or rare piece on him or in his bag, or every piece he
## wears ([item, 0, item, 0]), or what still works of a drink or a meal (&"buff", Meal's dish) and for how many ticks; empty: nothing. What he uses in the
## fight is counted (Player.bottles_used).
static func holding(id: StringName, p: Player) -> Array:
	var out: Array = []
	for s: ItemStack in Gear.all_of(p.inventory):
		if breaks_carried(id, p.class_id(), s):
			out.append_array([s.id, 0])
	for s: ItemStack in Gear.wearing(p.inventory):
		if breaks_worn(id, p.class_id(), s):
			out.append_array([s.id, 0])
	if not out.is_empty():
		return out
	if number(id, "dry", p.class_id()) > 0:
		if p.vitals.buffed():
			return [&"buff", p.vitals.buff_ticks]
		if p.meal.soup > 0 or p.meal.roast > 0:
			return [Meal.SOUP, p.meal.soup] if p.meal.soup >= p.meal.roast else [Meal.ROAST, p.meal.roast]
	return []


## Whether `item` may go by the name of deed `id` in the hands of `class_id`: his own silver weapon by any, his iron one by what is done in iron
## (Config.FIRST_NAMES); whatever element is on them.
static func names_it(item: StringName, class_id: String, id: StringName) -> bool:
	return not item.is_empty() and (is_silver(item, class_id) or Config.FIRST_NAMES.has(id) and is_iron(item, class_id))


static func is_iron(item: StringName, class_id: String) -> bool:
	return Element.plain(item) == iron(class_id)


static func iron(class_id: String) -> StringName:
	return StringName(String(Combat.class_weapon(class_id)) + "_t1")


## Or the third dungeon's, which is that one forged anew and goes by its names.
static func is_silver(item: StringName, class_id: String) -> bool:
	return Element.plain(item) in [silver(class_id), third(class_id)]


static func third(class_id: String) -> StringName:
	return StringName(String(Combat.class_weapon(class_id)) + "_t3")


static func silver(class_id: String) -> StringName:
	return StringName(String(Combat.class_weapon(class_id)) + "_t2")
