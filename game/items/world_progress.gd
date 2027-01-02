class_name WorldProgress
extends RefCounted
## M12a: what the world has achieved (the shared track, ● game-concept §9.2 "공동 트랙: 제단 진행. 보스 = 문"): the altar's tier (● §9.3 R49:
## the only thing that raises it is the boss drop, the relic bench's altar upgrade, Crafting) and whether the boss was defeated (the flag
## M12 sets, Config.BOSS_RESPAWNS off: it does not come back). One per world, like the collection: WorldData.progress, the same object on the
## surface's and the dungeon's data (offline Main puts it there with the arenas), so the surface's light reads the tier and the dungeon's
## fight sets the flag. A world with none (a test's bare map, a session until M12c) is tier 0 and nothing defeated: every rule as before.
##
## The tier is the world's, not the altar's or a player's: carrying the altar and putting it down keeps it (the light it gives is the tier's,
## SafeZone.for_world), a death loses nothing, a new world starts at 0. Not in WorldData.content_hash or a snapshot in M12a (sessions never
## change it until M12c, which brings it to the wire).

## The altar's tier (0 .. Config.ALTAR_TIER_MAX).
var altar_tier: int = 0
## The boss of the first dungeon was killed (it does not come back: Config.BOSS_RESPAWNS).
var boss_defeated: bool = false
## 2-3 (● gameplay-design §9 R77): the corrupted saint of the second dungeon was killed (it does not come back; the second entrance's spread has
## stopped for good). Never in a snapshot: the world file's own section keeps it (WorldSave "BOS2"), a session hears it in the world message
## (NetProtocol.WORLD_DEFEATED_AT).
var boss2_defeated: bool = false
## format-29 (docs/design/format.md): the boss of the third dungeon was killed. No such boss yet: nothing sets it, and it is kept as the world
## file (WorldSave "BOS3") or a host's world message has it.
var boss3_defeated: bool = false
## format-29 (the world file's CALL, the world message): the classes that paid for each boss's call since it was last killed, BOSSES cells of
## sixteen bits (bit i = Config.CLASSES[i]; cell BOSS_LEADER, BOSS_SAINT, BOSS_THIRD; pay_call, BossFight._give_call_reward). Whether a boss is
## called is not here: its fight says so (BossFight.called; the file's "killed, and its record not dead"), to a guest its host (heard_calls).
var paid: PackedInt32Array = [0, 0, 0]
## R92 (the villagers' requests, items/villager_talk.gd): the day it is (the first is 1; DayClock only knows the hour), the altar tier at its start
## (a tier gained during a day changes nobody's request that day) and which villagers were served on it. The world file's own section keeps them
## (WorldSave "FOLK"); never in a snapshot (● R92 "혼자 하는 판 먼저"). format-29: the world message carries them (NetProtocol.encode_world), and a
## client keeps what it is told here too and counts the dawns since by its own clock (SessionClient._run_day). DAY_MAX: the last
## day there is (the file's FOLK and the world message name no later one: pass_time stays on it).
var day: int = 1
var day_tier: int = 0
var served: Array[StringName] = []
## format-29 (FOLK): who else the file says was served today: villagers this build does not know, by the names and in the order the file
## has them. Kept apart from `served` (nothing that asks who was served, counts them or tells a client sees one of them), written back
## after the known ones and gone with the day like them (pass_time). Nothing here adds one: only a file of a build that knows more.
var served_unknown: Array[StringName] = []
## format-29 (docs/design/format.md, the world file's SOLD): the money the merchant bought today, by the name of its lane, in the order the
## lanes came (0..SOLD_MAX each). Emptied at dawn (pass_time). A sale adds to it (buy; Config.SHOP_LANES); a name is kept as the file
## has it, whatever this build knows.
var bought: Dictionary[StringName, int] = {}
## How many play in this world now: the merchant's money for a day goes by it (Shop.day_money). Not saved, not sent: who runs the world says it
## (SessionHost, SessionClient; alone 1).
var people: int = 1
## format-29 (TALE): how many favours each villager has had, by its name, in the order they came: one more each time it is served (serve),
## stopping at TALE_MAX; no dawn takes them away. A villager this build does not know stays as the file has it.
var tales: Dictionary[StringName, int] = {}
## format-29 (LIFE): the day's marks, a byte cleared wholly at dawn (pass_time): MARK_LED, MARK_LAMPS, MARK_HONED, MARK_POT, MARK_ELITE, MARK_LADEN, and two bits that mean nothing yet and
## are kept as they are read (docs/design/format.md, principle 3, rule 2: a cell with no table yet is kept without a word; a day's mark
## is gone by the next dawn). The host's alone:
## never sent, so marking moves no `revision`.
var marks: int = 0
## What `marks` was before the last dawn cleared it. This run's memory only (not saved, not sent; 0 in a world just opened): Main.step_day
## grows the wild after pass_time, and what grows that morning may ask what was done the day before.
var marks_yesterday: int = 0
## format-29 (LIFE): the pilgrim road's two bytes: ROADS roads, four bits each (road 0 the low four), the outermost place repaid on it as
## ROAD_NONE_AFTER - i, i the place counted from the dungeon's entrance from 0; 0 = none yet (road_place, set_road_place): what the
## pilgrim left a crystal for (PilgrimRoad.thank).
var road: int = 0
## The fights a dead boss can be called back to, by its call (CALLS): offline Main's and a host's (keep_fight). Held
## weakly: the arenas own them.
var fights: Dictionary[StringName, WeakRef] = {}
## A guest's, which has no fights: the bosses called back, as the host's last world message says (bit i: BOSS_LEADER, BOSS_SAINT; -1: no host).
var heard_calls: int = -1
## Calls made and called bosses killed since the world was opened (Main saves the world when it moves).
var calls: int = 0
## Moves whenever something here changed (views redraw on it).
var revision: int = 0

## format-29: the bosses a world's cells have a place for (the world file's BOSS, BOS2 and BOS3, CALL's cells, the world message's): the
## leader of the first dungeon, the saint of the second, the demon of the third.
const BOSSES: int = 3
const BOSS_LEADER: int = 0
const BOSS_SAINT: int = 1
const BOSS_THIRD: int = 2
## format-29: the most a lane's money bought in a day and a villager's favours come to in their cells (a u16, a u8).
const SOLD_MAX: int = 0xFFFF
const TALE_MAX: int = 255
## format-29: the day's marks with a meaning: today's leader's prayer or meditation was counted; the lamp-lighting evening was done;
## the smith's grindstone was used (VillageTales.hone); the evening's pot was hung and its crystal laid (EveningPot).
const MARK_LED: int = 0x01
const MARK_LAMPS: int = 0x02
const MARK_HONED: int = 0x04
const MARK_POT: int = 0x08
## The elite of the day stood up (DayMark): there is no other on that day, whether it fell since or not.
const MARK_ELITE: int = 0x10
## Who carried the load of the day through the first dungeon was caught, or got away (Hauler).
const MARK_LADEN: int = 0x20
## format-29: the pilgrim's roads, and the last place of one its four bits can name (a place past it counts as it: ROAD_NONE_AFTER less a
## place is 1..15, and 0 is "none yet"). Four roads of four bits: the cell is a u16 in the file's LIFE and in the world message.
const ROADS: int = 4
const ROAD_PLACE_MAX: int = 14
const ROAD_NONE_AFTER: int = 15
## format-29: the last day a world has (`day`: a u32 in FOLK and in the world message, whose readers take no later one).
const DAY_MAX: int = 0x7FFFFFFF


## The progress of the world `d` belongs to (null: none).
static func of(d: WorldData) -> WorldProgress:
	return d.progress if d != null else null


## The altar tier of the world `d` belongs to (0 without progress).
static func tier_of(d: WorldData) -> int:
	var p: WorldProgress = of(d)
	return p.altar_tier if p != null else 0


## Whether the boss of the world `d` belongs to was defeated.
static func boss_dead(d: WorldData) -> bool:
	var p: WorldProgress = of(d)
	return p != null and p.boss_defeated


## 2-3: whether boss 2 of the world `d` belongs to was defeated.
static func boss2_dead(d: WorldData) -> bool:
	var p: WorldProgress = of(d)
	return p != null and p.boss2_defeated


static func boss3_dead(d: WorldData) -> bool:
	var p: WorldProgress = of(d)
	return p != null and p.boss3_defeated


## format-29: which of the BOSSES is map `map`'s (-1: that map has none).
static func boss_on(map: int) -> int:
	match map:
		Config.MAP_DUNGEON:
			return BOSS_LEADER
		Config.MAP_DUNGEON2:
			return BOSS_SAINT
		Config.MAP_DUNGEON3:
			return BOSS_THIRD
	return -1


## Whether boss `who` (BossSim.id) of the world `d` belongs to was defeated.
static func won(d: WorldData, who: StringName) -> bool:
	return boss3_dead(d) if who == BossSim.DEMON else boss2_dead(d) if who == BossSim.SAINT else boss_dead(d)


## Whether boss `boss` of the BOSSES was defeated.
func is_down(boss: int) -> bool:
	return [boss_defeated, boss2_defeated, boss3_defeated][boss]


## Each boss's call, in the order of BOSSES.
const CALLS: Array[StringName] = [Config.CALL_LEADER, Config.CALL_SAINT, Config.CALL_DEMON]


static func call_of(who: StringName) -> StringName:
	return CALLS[boss_on(BossSim.map_of(who))]


## The call of the boss of map `map` (the leader's where there is none), and the map of call `id`'s.
static func call_on(map: int) -> StringName:
	return CALLS[maxi(boss_on(map), BOSS_LEADER)]


static func map_of_call(id: StringName) -> int:
	return BossSim.map_of(BossSim.WHO[boss_of_call(id)])


## The relic boss `boss` leaves, which raises the altar from tier RELIC_FROM[boss].
const RELICS: Array[StringName] = [Config.BOSS_RELIC, Config.SAINT_RELIC, Config.DEMON_RELIC]
const RELIC_FROM: Array[int] = [0, 1, 2]
## Where a relic is that is in nobody's bag (relic_places): on the ground of some map, in a storage chest of one.
const RELIC_LIES: int = 1
const RELIC_STORED: int = 2
const RELIC_BITS: int = 2


## Where the relics this world's altar is still to be raised with are on `maps`, RELIC_BITS a boss (relic_at). A session's host looks for all who play:
## a guest has the map he is on alone.
func relic_places(maps: Array[WorldData]) -> int:
	var bits: int = 0
	for boss: int in BOSSES:
		var relic: StringName = RELICS[boss]
		if altar_tier > RELIC_FROM[boss]:
			continue
		for d: WorldData in maps:
			for drop: WorldData.Drop in d.drops.values():
				if drop.item == relic:
					bits |= RELIC_LIES << boss * RELIC_BITS
					break
			if in_a_chest(d, relic):
				bits |= RELIC_STORED << boss * RELIC_BITS
	return bits


static func relic_at(places: int, relic: StringName) -> int:
	var boss: int = RELICS.find(relic)
	return 0 if boss < 0 else places >> boss * RELIC_BITS & (RELIC_LIES | RELIC_STORED)


static func in_a_chest(d: WorldData, relic: StringName) -> bool:
	for chest: WorldData.Chest in d.chests.values():
		for st: ItemStack in chest.slots:
			if st != null and st.id == relic:
				return true
	return false


## format-29: the bits of a `paid` cell that are a class's (bit i = Config.CLASSES[i]).
static func class_bits() -> int:
	return (1 << Config.CLASSES.size()) - 1


## format-29: the classes that paid for boss `boss`'s call (0: nobody, or no such boss).
func paid_by(boss: int) -> int:
	return paid[boss] if boss >= 0 and boss < BOSSES else 0


## format-29: boss `boss`'s call was paid for by classes `classes` (false: no such boss, a bit that is no class's, or as it was).
func set_paid(boss: int, classes: int) -> bool:
	if boss < 0 or boss >= BOSSES or (classes & ~class_bits()) != 0 or paid[boss] == classes:
		return false
	paid[boss] = classes
	revision += 1
	return true


## The safe radius (px) of the world `d` belongs to: its tier's (Config.safe_radius_px_at).
static func radius_px(d: WorldData) -> float:
	return Config.safe_radius_px_at(tier_of(d))


## The highest tier of the altar on surface `surface` (null: as one without the third way down): what raises it last lies under that way (docs/design/life-third.md 6).
static func top_of(surface: WorldData) -> int:
	return Config.ALTAR_TIER_MAX if surface != null and SurfaceGen.entrance3_rect(surface).has_area() else Config.ENTRANCE3_TIER


## Whether the altar can go up a tier, on `surface` (below top_of).
func can_raise(surface: WorldData = null) -> bool:
	return altar_tier < top_of(surface)


## The altar goes up one tier (refused at the maximum of them all, Config.ALTAR_TIER_MAX: false, nothing changes).
func raise_altar() -> bool:
	if altar_tier >= Config.ALTAR_TIER_MAX:
		return false
	altar_tier += 1
	revision += 1
	return true


## The boss fell (once; false when it already had).
func defeat_boss() -> bool:
	if boss_defeated:
		return false
	boss_defeated = true
	revision += 1
	return true


## 2-3: boss 2 fell (once; false when it already had).
func defeat_boss2() -> bool:
	if boss2_defeated:
		return false
	boss2_defeated = true
	revision += 1
	return true


## Boss `who` (BossSim.id) fell (once; false when it already had).
func defeat(who: StringName) -> bool:
	if who == BossSim.SAINT:
		return defeat_boss2()
	if who != BossSim.DEMON:
		return defeat_boss()
	if boss3_defeated:
		return false
	boss3_defeated = true
	revision += 1
	return true


## The surface's clock went from tick `was` to `now` in one tick of play and is past its end: the night is over, a day begins. The one
## edge a day is counted on (pass_time) and the night's procession is let go on (Main.step_day; a session's host:
## SessionHost._step_day). An edge of the clock, never the hour it is: a clock that stands still or was set is no day gone by.
static func day_began(was: int, now: int) -> bool:
	return now < was


## R92: the clock went from tick `was` to `now` in one tick of play: past its end a new day begins (true), nobody served on it yet.
## format-29: and the day's own cells go with the day: its marks are cleared, all of them (what they were stays in `marks_yesterday` until
## the next dawn), and the merchant has bought nothing yet. The villagers' favours (`tales`) and the pilgrim road stay. The day's number
## stops at DAY_MAX (a later one no file and no message could name: this world's own save would be refused); the dawn is a dawn all the same.
func pass_time(was: int, now: int) -> bool:
	if not day_began(was, now):
		return false
	begin_day(mini(day + 1, DAY_MAX))
	return true


## Day `d` begins (pass_time; a session's guest, when its clock is past the night's end: SessionClient._run_day).
func begin_day(d: int) -> void:
	day = d
	day_tier = altar_tier
	served.clear()
	served_unknown.clear()
	marks_yesterday = marks
	marks = 0
	bought.clear()
	revision += 1


## The merchant paid `money` for something of lane `lane` today (Shop.sell). The world's next save has it, with the bag that sold it.
func buy(lane: StringName, money: int) -> void:
	var spent: int = bought.get(lane, 0)
	bought[lane] = mini(spent + money, SOLD_MAX)
	revision += 1


## R92: villager `id` was served today (once; false when it already was). format-29: and that is one favour more it has had (`tales`; no further than
## its tale goes yet, VillageTales.most).
func serve(id: StringName) -> bool:
	if served.has(id):
		return false
	served.append(id)
	tales[id] = mini(tale(id) + 1, VillageTales.most(id))
	revision += 1
	return true


## format-29: how many favours villager `id` has had (0: none, or nobody of that name).
func tale(id: StringName) -> int:
	return tales.get(id, 0)


## format-29: the day's marks `bits` (MARK_LED, MARK_LAMPS, MARK_HONED, MARK_POT, MARK_ELITE, MARK_LADEN) are set until dawn. No client is told (no `revision`).
func mark(bits: int) -> void:
	marks |= bits & 0xFF


## format-29: whether all of the day's marks `bits` are set today.
func marked(bits: int) -> bool:
	return bits != 0 and (marks & bits) == bits


## format-29: whether all of `bits` were set on the day the last dawn ended (false in a world just opened: `marks_yesterday`).
func marked_yesterday(bits: int) -> bool:
	return bits != 0 and (marks_yesterday & bits) == bits


## format-29: the outermost place repaid on pilgrim road `which` (0 .. ROADS - 1), counted from the dungeon's entrance from 0; -1: none yet
## (or no such road).
func road_place(which: int) -> int:
	if which < 0 or which >= ROADS:
		return -1
	var cell: int = (road >> (4 * which)) & 0x0F
	return ROAD_NONE_AFTER - cell if cell > 0 else -1


## format-29: the outermost place repaid on pilgrim road `which` is `place` (from the dungeon's entrance, 0 first; one past ROAD_PLACE_MAX is
## kept as that; below 0: none yet). False when there is no such road or nothing changed.
func set_road_place(which: int, place: int) -> bool:
	if which < 0 or which >= ROADS:
		return false
	var cell: int = ROAD_NONE_AFTER - mini(place, ROAD_PLACE_MAX) if place >= 0 else 0
	var now: int = (road & ~(0x0F << (4 * which))) | (cell << (4 * which))
	if now == road:
		return false
	road = now
	revision += 1
	return true


static func boss_of_call(id: StringName) -> int:
	return maxi(CALLS.find(id), BOSS_LEADER)


func _killed(id: StringName) -> bool:
	return [boss_defeated, boss2_defeated, boss3_defeated][boss_of_call(id)]


## The vow this machine's player has taken here (Vow; &"" = none), for the word of its row at the relic bench (Main._vows_open). His own, not the world's:
## not saved, not sent.
var vow_held: StringName = &""
## The same of the name his silver weapon goes by: it has its gleam (Vow.gleams), so there is nothing to pay for at the anvil (CraftingPanel.refresh).
var name_gleams: bool = false


func keep_fight(f: BossFight) -> void:
	if not f.call_id().is_empty():
		fights[f.call_id()] = weakref(f)


## Whether call `id` has a row at the relic bench: its boss was killed, and somebody here knows its fight.
func can_call(id: StringName) -> bool:
	return fight_for(id) != null or _killed(id) and heard_calls >= 0


## Why a player of `class_id` may not pay for call `id` now ("" = he may; Crafting's reasons). The first who pays has the boss stand up again; until it
## wakes the other classes pay too, each once, for a reward of their own. A guest does not see the boss's room: "", and the host may refuse it.
func call_refusal(id: StringName, class_id: String) -> String:
	if not can_call(id):
		return Crafting.WHY_NO_CALL
	var fight: BossFight = fight_for(id)
	var boss: int = boss_of_call(id)
	var called: bool = fight.called if fight != null else heard_calls & (1 << boss) != 0
	if not called:
		return fight.call_refusal() if fight != null else ""
	var bit: int = 1 << Config.CLASSES.find(class_id)
	if paid_by(boss) & bit != 0:
		return Crafting.WHY_CALL_PAID
	if paid_by(boss) == 0:  # a call from before payments were kept
		return Crafting.WHY_CALLED
	return Crafting.WHY_CALL_AWAKE if fight != null and fight.sim.awake() else ""


## `class_id` pays for call `id` (call_refusal said ""). Whether it was the first: the boss stands up again.
func pay_call(id: StringName, class_id: String) -> bool:
	var fight: BossFight = fight_for(id)
	var boss: int = boss_of_call(id)
	var first: bool = not fight.called
	if first:
		fight.call_back()
	set_paid(boss, 1 << Config.CLASSES.find(class_id) | (0 if first else paid_by(boss)))
	note_call()
	return first


## The fight call `id` stands up again (null: none here, or that boss was never killed).
func fight_for(id: StringName) -> BossFight:
	if not _killed(id) or not fights.has(id):
		return null
	var f: Variant = fights[id].get_ref()
	if not f is BossFight:
		return null
	var fight: BossFight = f
	return fight


func note_call() -> void:
	calls += 1
	revision += 1


func describe() -> String:
	return "altar_tier=%d boss_defeated=%s%s%s" % [altar_tier, boss_defeated, " boss2_defeated=true" if boss2_defeated else "",
		" boss3_defeated=true" if boss3_defeated else ""]
