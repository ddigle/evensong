class_name VillagerTalk
extends RefCounted
## R92 (● gameplay-design §3.1 말과 부탁: "F로 말을 걸면 때에 맞는 한마디를 하고, 하루에 하나씩 물건을 구해 달라고 부탁한다. 보상은 화폐"): what the oak
## village's people say and ask. Rules without scene code, like items/shop.gd; the words are NamesKo's.
##
## A remark (Visit.remark): a line of NamesKo.VILLAGER_LINES whose conditions hold now (the hour, the weather, the altar's tier and place, a house that stands, the
## bosses), those that fit only now first: one it has not made yet, and once it has made them all, the one it made longest ago. From the second week on they also
## stand in for what he has heard too often: a call he heard before (Main._step_hello) and the same shrine or ore told again (Visit.tells_again).
## A notice (Visit._notice): a line of NamesKo.VILLAGER_NOTICES on something the players did (VillageDeeds), before the remarks: what is new since the last
## talk with anybody (a creature from the day after it came), and else one every OLD_DAYS, each in its turn. No line twice a day, none while they gather to
## dance or the altar is carried.
## A word on what the player carries himself (Visit.tells_of_arms, Renown): the name his weapon got, before all else, once.
## A request (request): one a day for each villager, worked out from the world's seed, the day (WorldProgress.day) and the villager, so nothing of
## it is stored but the day and who was served: a row of Config.VILLAGER_REQUESTS the day's first altar tier allows, each in its turn (never the
## same two days running), and a number between the row's two. Any stone answers a request for stone, any grade one for herbs or potions.
## Handing over (hand_over) is all or nothing.
## In a session the requests are the world's, one a day for each villager for all who play (docs/design/life.md 5, ○): whoever brings it first has the
## silver. The host takes it (SessionHost._hand); the machine he plays on asks for that (Reply.asked) and says the villager's words once it is so (given).

const IDS: Array[StringName] = [&"farmer", &"innkeeper", &"smith", &"miller"]
## PROVISIONAL: a villager speaks of what has long been there once in so many days, not all on the same.
const OLD_DAYS: int = 3
## PROVISIONAL (○ the lead; by count on recorded games): one of the day's requests comes at this tick of the day (`late`), a minute after the flock of midday
## (NoonFlock), when so many ask for something; and what it may be for: things near at hand.
const LATE_AT: int = 330 * 60
const LATE_LEAST: int = 3
const LATE_ITEMS: Array[StringName] = [&"log", &"planks", &"stone_a", &"torch", &"wild_buff", &"potion_healing", &"potion_buff"]
## The farmer speaks of the altar's nine lamps (NamesKo.ORDER_LAMP) from dusk on, by the altar; by himself on one of a world's first evenings.
## PROVISIONAL: how many.
const ORDER_WHEN: Dictionary = {"at": [DayClock.Phase.DUSK, DayClock.Phase.NIGHT, DayClock.Phase.DAWN], "home": true}
const ORDER_DAYS: int = 4
const WHY_SERVED: String = "served today"
## Why a session's host refuses a HAND asked on another day than it is there.
const WHY_OTHER_DAY: String = "asked on another day"
## IMPL: how far (tiles) from the village's edge its people may be met.
const NEAR_TILES: int = 3
const WHY_SHORT: String = "not enough to hand over"
## The purse does not fit the bag even with the things out (the shop's reason and words).
const WHY_FULL: String = Shop.WHY_FULL
## It does, but not what else he has for this one (VillageTales.gifts).
const WHY_FULL_GIFT: String = "no room for the gift"


## What a villager asks for on one day.
class Request:
	extends RefCounted
	var item: StringName = &""
	var count: int = 0
	## Silver for all of it.
	var reward: int = 0


## What F on a villager did: the words it says; `gave` = the request was filled (item, count, money), else `why` a hand-over was refused.
class Reply:
	extends RefCounted
	var text: String = ""
	var gave: Request = null
	var why: String = ""
	## In a session: it would be filled, and the host is to be asked for that (nothing is said yet).
	var asked: Request = null
	## Its tale ended with this (VillageTales): `text` is that, whatever else it did in return, and these came into the bag.
	var ends: bool = false
	var gifts: Array = []
	## His share of the bell tower was handed over (Belfry); in a session: the host is to be asked for that.
	var share: Request = null
	var asked_share: Request = null


## A hand-over the host was asked for (Main._ask_hand): whose, what, the silver in the bag then, the dry plots of the garden then, and until when an
## answer is waited for (Main._ticks_run); `late`: ticks since someone was served there and no silver came.
class Asked:
	extends RefCounted
	var id: StringName = &""
	var r: Request = null
	var day: int = 0
	var money: int = 0
	var dry: int = 0
	## How many of the farmer's seeds and of his sickle the bag had (FirstField).
	var seeds: int = 0
	var sickles: int = 0
	var until: int = 0
	var late: int = 0
	## A share of the bell tower (Belfry): of which stage, and how much of it the bag had then (stage 0: a request of the day).
	var stage: int = 0
	var had: int = 0


## This run's talks with the villagers (not saved): who told its request today and how far its remarks went. One for the open world.
## Who all want the same thing today, how much of it they want together and how much the bag has.
class Errand:
	extends RefCounted
	var who: Array[StringName] = []
	var item: StringName = &""
	var need: int = 0
	var have: int = 0


class Visit:
	extends RefCounted
	var world_seed: int = 0
	## Played alone: a request is filled here and now.
	var alone: bool = true
	## The tick of the day (Main.step_folk): before midday one of them wants nothing yet (VillagerTalk.late). Without a clock it is past that.
	var ticks: int = Config.DAY_TICKS
	var late: StringName = &""
	## The surface, for what the lines say stands in the village (null: as at the altar's tier, the altar at home).
	var data: WorldData = null
	## They dance tonight (Feast).
	var feast: bool = false
	## The day of the sky (Main.sky_day); below 0: the progress's own.
	var today: int = -1
	## Tonight many stars fall, and it is not night yet (StarShower): the farmer has a word for it.
	var stars_tonight: bool = false
	var _stars_told: int = -1
	## The village's lamps are lit by hand this evening, and are not yet (LampEvening): he has one for that too.
	var lamps_tonight: bool = false
	## And the villagers go out to them too (LampHelp).
	var lamps_together: bool = false
	## They said nothing yet of their going out from the next such evening on: whoever he meets first does.
	var lamps_promised: bool = false
	## This is a session.
	var among_others: bool = false
	var _lamps_go: int = -1  # a session's guest: whether they do, as he knew last (-1: not yet)
	var _lamps_told: int = -1
	const LAMPS: StringName = &"lamps"
	## How last night ended for the lamps of the pilgrims' road, and the day after it: whoever he meets first has a word for it (LampNight).
	var night_end: LampNight.End = LampNight.End.NONE
	var night_told_on: int = -1
	## Whether he may be asked if he lit them (LampNight.his): in a session another may have.
	var night_his: bool = true
	## Whether he was by as the one who put them out fell (the host says: Main._on_told).
	var night_felled: bool = true
	## What he did himself, as long as this machine runs: where he set lamp posts up, and whose last favour he did (_may_hear).
	var lamps_put: Array[Vector2i] = []
	var ended: Dictionary[StringName, bool] = {}
	## The side deer cross the fields from tomorrow (DeerHerd.side_of; -1: none do): the innkeeper has a word for it, or the farmer until she lives here.
	var deer_tomorrow: int = -1
	var _deer_told: int = -1
	## The day the bell tower came to stand (Main.take_morning; -1: not in this run), and what was told of the tower: the stage each told his share of last,
	## and whether the miller told that they build it, and that it stands (Belfry).
	var tower_on: int = -1
	var _shares: Dictionary[StringName, int] = {}
	## By whose share it is for: what the bag held of it as last looked, and the most of it that was counted (gathered_shares).
	var _share_had: Dictionary[StringName, int] = {}
	var _share_most: Dictionary[StringName, int] = {}
	var _tower_told: int = 0
	## Whether he told of the rare kinds the altar brought (tells_of_new_rare).
	var _rare_told: bool = false
	## The class he plays (Main.step_folk), for the line on the altar's nine lamps; whether he heard it, and has not asked on yet (tells_of_order).
	var own_class: String = ""
	var _order_told: bool = false
	## The farmer stands by the altar he speaks of (Main.step_folk): at dusk he is a while in his garden yet, twenty tiles off.
	var by_altar: bool = true
	var _order_asks: bool = false
	## A pilgrim is due tonight, and none was ever led in to this world's altar: the farmer says who that is.
	var pilgrim_tonight: bool = false
	var _pilgrim_told: int = -1
	## Whether he is an archer, who alone takes the rare kinds, and whether another player is one: how the farmer's word on them ends (Main.step_folk).
	var hunts: bool = true
	var hunter_about: bool = false
	## The elite of the day, while it is to be found (Main._mark_the_day; null: none).
	var mark: DayMark.Spot = null
	## Who told of it first on day `_mark_day`: the next who asks for a crystal does not tell the way over again.
	var _mark_by: StringName = &""
	var _mark_day: int = -1
	## Whom `calls` named last.
	var _called: StringName = &""
	var _told: Dictionary[StringName, int] = {}
	var _turns: Dictionary[StringName, int] = {}
	## The remarks and calls he has heard: the line -> as the how-manieth. Not saved: after a load all are new again.
	var _heard: Dictionary[String, int] = {}
	var _words: int = 0
	## The day on which each told of tonight's dance.
	var _danced: Dictionary[StringName, int] = {}
	## What was to be seen at the last talk (VillageDeeds; _looked: there was one) and ever, what of it each has not spoken of since it was new, and the
	## day each last spoke of an old thing and said each line.
	var _eyes: VillageDeeds = VillageDeeds.new()
	## What they know of the player's own weapon and armour.
	var renown: Renown = Renown.new()
	var _looked: bool = false
	var _seen: Array[StringName] = []
	var _ever: Dictionary[StringName, bool] = {}
	## The creatures that live here, as last minded, and the day each came that was not there from the start.
	var _lives: Array[StringName] = []
	var _came: Dictionary[StringName, int] = {}
	var _news: Dictionary[StringName, Array] = {}
	var _noticed: Dictionary[StringName, int] = {}
	var _lines: Dictionary[String, int] = {}
	## The day each told something in return for its request that it has not said again yet (VillageFavour).
	var _tells: Dictionary[StringName, int] = {}
	var _known: Dictionary[StringName, bool] = {}
	## The part of its tale each told last (VillageTales.chapter). Not saved: after a load it tells the one it is at once more.
	var _chapters: Dictionary[StringName, int] = {}
	## What the bag had of each thing asked for at the last look (gathered), and the day of that.
	var _had: Dictionary[StringName, int] = {}
	var _had_on: Dictionary[StringName, int] = {}

	func _init(p_seed: int = 0, p_alone: bool = true, p_data: WorldData = null) -> void:
		world_seed = p_seed
		alone = p_alone
		data = p_data
		if data != null:
			_lives = VillageBeasts.living(data.collection)
			_eyes.mind(data)


	## Once a tick: goes on with what `mind` found to look at.
	func step() -> void:
		if data != null:
			_eyes.step(data)


	## A creature that came to live here since is minded with the day, and what was built is gone round (step): asked now and then. The first look round is
	## had here, not at the first talk: what is built in between is news.
	func mind(p: WorldProgress) -> void:
		if data != null:
			_mind_creatures(p)
			_eyes.mind(data)
			if not _looked:
				_look(_day(p))


	func _mind_creatures(p: WorldProgress) -> void:
		var now: Array[StringName] = VillageBeasts.living(data.collection)
		for k: StringName in now:
			if not _lives.has(k):
				_came[k] = _day(p)
		_lives = now


	func _day(p: WorldProgress) -> int:
		return today if today >= 0 else p.day if p != null else 1


	## Looks round on day `day`; what is new goes to those who have a word for it.
	func _look(day: int) -> void:
		if not data.altar_rect.has_area():
			return  # carried: all that lives by its light is away
		if not _looked and not _eyes.knows(data):
			return  # what is there at the first look is no news: all of it
		var now: Array[StringName] = _eyes.look(data)
		now = now.filter(func(deed: StringName) -> bool: return _came.get(deed, -1) != day and (alone or deed != VillageDeeds.HARE_GONE))
		for deed: StringName in now:
			if _looked and not _seen.has(deed) and (VillageDeeds.AGAIN.has(deed) or not _ever.has(deed)):
				for who: StringName in IDS:
					var words: Array = NamesKo.VILLAGER_NOTICES.get(who, [])
					var heard: Array = _news.get_or_add(who, [])
					if not heard.has(deed) and words.any(func(row: Array) -> bool: return row[1] == deed):
						heard.append(deed)
			_ever[deed] = true
		_seen = now
		_looked = true

	## What each told the last time it was handed something, as VillageFavour.lasting has it ("": what is another day's each time). Not saved.
	var _told_last: Dictionary[StringName, String] = {}

	## Whether what `id` tells in return, `lasting`, is the same again: then it just gives its thanks.
	func same_again(id: StringName, lasting: String) -> bool:
		var again: bool = not lasting.is_empty() and lasting == _told_last.get(id, "")
		_told_last[id] = lasting
		return again


	## `id` has told its favour today: the next talk with it that day has it once more. `known`: it was the same as the last time and it only gave its thanks;
	## then the next talk is one like any other, and the one after that has it.
	func told_favour(id: StringName, p: WorldProgress, known: bool = false) -> void:
		_tells[id] = p.day
		_known[id] = known


	## Whether this talk with `id` is that one.
	func tells_again(id: StringName, p: WorldProgress) -> bool:
		var day: int = _tells.get(id, -1)
		if p != null and day == p.day and _known.get(id, false):
			_known[id] = false
			return false
		_tells.erase(id)
		return p != null and day == p.day


	## He hears `line` now. Whether he had before.
	func hears(line: String) -> bool:
		var before: bool = _heard.has(line)
		_words += 1
		_heard[line] = _words
		return before


	## The first of `lines` he has not heard, else the one he heard longest ago ("": there is none).
	func _freshest(lines: PackedStringArray) -> String:
		var line: String = "" if lines.is_empty() else lines[0]
		for other: String in lines:
			if _heard.get(other, 0) < _heard.get(line, 0):
				line = other
		return line


	## `id`'s thanks for what it asked for, as it says them now (Main._thanked): in the same order as its remarks.
	func thanks(id: StringName) -> String:
		var all: Array = NamesKo.VILLAGER_THANKS.get(id, [])
		var line: String = _freshest(PackedStringArray(all))
		hears(line)
		return line


	## The farmer's word to who tries a weapon on his scarecrow (StrawWord): the first of a day's another one each time, as his thanks are.
	func of_straw(word: StrawWord.Word) -> String:
		var line: String = NamesKo.STRAW_BETTER if word == StrawWord.Word.BETTER else NamesKo.STRAW_WORSE
		if word == StrawWord.Word.FIRST:
			line = _freshest(PackedStringArray(NamesKo.STRAW_FIRST))
			hears(line)
		return line


	## The remark `id` makes now ("": none): tonight's dance first, once that day; else the first of those true now that he has not heard, else the one he heard
	## longest ago.
	func remark(id: StringName, p: WorldProgress, phase: int, sky: int = Weather.Kind.CLEAR) -> String:
		var fits: PackedStringArray = PackedStringArray(Array(VillagerTalk.lines_for(id, phase, p, data, sky, feast)).filter(_may_hear))
		if fits.is_empty():
			return ""
		var line: String = _freshest(fits)
		if feast and _danced.get(id, -1) != _day(p):
			_danced[id] = _day(p)
			var plain: PackedStringArray = VillagerTalk.lines_for(id, phase, p, data, sky)
			for other: String in fits:
				if not plain.has(other):  # the wind's lines stand among the dance's
					line = other
					break
		hears(line)
		if line == NamesKo.ORDER_LAMP:
			_order_told = true
			_order_asks = true
		return NamesKo.villager_line(line, own_class)


	## Whether `line` is for him: in a session one that speaks of what the hearer did himself is for who did. What this machine does not know of he did not do.
	func _may_hear(line: String) -> bool:
		if line == NamesKo.ORDER_LAMP and not by_altar:
			return false
		if among_others and line == NamesKo.ROAD_BY_HIM:
			return data != null and PilgrimRoad.posts(data).any(func(p: PilgrimRoad.Post) -> bool: return lamps_put.has(p.lamp))
		return not among_others or line != NamesKo.POSTS_BY_HIM or ended.has(&"smith")


	## The clock stands at tick `now` of the day. Whether one of them has just thought of what it wants: once, as LATE_AT goes by (`late`: who).
	func turns_midday(now: int, p: WorldProgress) -> bool:
		var was: int = ticks
		ticks = now
		if was >= LATE_AT or now < LATE_AT or p == null:
			return false
		late = VillagerTalk.late(world_seed, p.day, p.day_tier, data)
		return not late.is_empty() and not p.served.has(late)

	## Whether `id` will ask for something today, and does not yet. What it told it does not take back (a house that rises in the morning changes whose turn it is).
	func waits(id: StringName, p: WorldProgress) -> bool:
		return ticks < LATE_AT and p != null and not p.served.has(id) and not told(id, p) and id == VillagerTalk.late(world_seed, p.day, p.day_tier, data)

	## The request of `id` still open today, null for none (served, not thought of yet, no progress).
	func open_request(id: StringName, p: WorldProgress) -> Request:
		if p == null or p.served.has(id) or waits(id, p):
			return null
		return VillagerTalk.request(id, world_seed, p.day, p.day_tier)

	## Its words for request `r`: with where the elite of the day stands, if there is one to be found.
	func asks(id: StringName, r: Request) -> String:
		return NamesKo.villager_ask(id, r.item, r.count, r.reward, mark, not _mark_by.is_empty() and _mark_by != id)

	## Whether somebody told of a crystal today, served since or not.
	func told_crystal(p: WorldProgress) -> bool:
		return p != null and IDS.any(func(id: StringName) -> bool:
			var r: Request = VillagerTalk.request(id, world_seed, p.day, p.day_tier) if told(id, p) else null
			return r != null and Element.CRYSTALS.has(r.item))

	## Whether `id` told its request today.
	func told(id: StringName, p: WorldProgress) -> bool:
		return p != null and _told.get(id, 0) == p.day

	## The innkeeper's table tells what everybody wants today (VillageTales): as good as told by each himself.
	func read_all(p: WorldProgress) -> void:
		for id: StringName in IDS:
			if p != null and VillagerTalk.lives(data, id) and not waits(id, p):
				_told[id] = p.day

	## Whether bag `inv` has all that `id` asked for today and told of, and still waits for.
	func brings(id: StringName, p: WorldProgress, inv: Inventory) -> bool:
		var r: Request = open_request(id, p) if told(id, p) and inv != null else null
		return r != null and VillagerTalk.held(inv, r.item) >= r.count

	## What the villagers told that they want today and still wait for, one for each thing: two may ask for the same, and one log is not there for both.
	func errands(p: WorldProgress) -> Array[Errand]:
		var out: Array[Errand] = []
		for id: StringName in IDS:
			var r: Request = open_request(id, p) if told(id, p) else null
			if r == null:
				continue
			var its: Errand = null
			for e: Errand in out:
				if e.item == r.item:
					its = e
			if its == null:
				its = Errand.new()
				its.item = r.item
				out.append(its)
			its.who.append(id)
			its.need += r.count
		return out

	## Those of errands that bag `inv` has come to hold more for since the last look (asked now and then), up to all of it: more than that is no news, nor
	## what it had as the first of them was told.
	func gathered(p: WorldProgress, inv: Inventory) -> Array[Errand]:
		var out: Array[Errand] = []
		if inv == null:
			return out
		var open: Array[Errand] = errands(p)
		for item: StringName in _had_on.keys():
			if not open.any(func(e: Errand) -> bool: return e.item == item):
				_had_on.erase(item)  # nobody waits for it now: the next who asks for it starts anew
		for e: Errand in open:
			e.have = VillagerTalk.held(inv, e.item)
			var had: int = _had.get(e.item, 0)
			if _had_on.get(e.item, -1) == p.day and e.have > had and had < e.need:
				out.append(e)
			_had[e.item] = e.have
			_had_on[e.item] = p.day
		return out

	## The same for the shares of the bell tower he was told of, the silver aside (it comes in with everything): one for each that bag `inv` has come to hold
	## more for than ever since. `moved`: things went out of it or came back just now that he only laid down or put away: no news, nor as he takes them up
	## again. Nor is what somebody asked for today besides: that has the day to be brought in, and its own note.
	func gathered_shares(p: WorldProgress, inv: Inventory, moved: bool = false) -> Array[Errand]:
		var out: Array[Errand] = []
		if inv == null:
			return out
		var today: Array[Errand] = errands(p)
		for id: StringName in IDS:
			var r: Request = Belfry.share(p, id) if _heard_share(id, p) else null
			if r == null or r.item == ItemDB.MONEY:
				_share_had.erase(id)
				_share_most.erase(id)
				continue
			var have: int = VillagerTalk.held(inv, r.item)
			var had: int = _share_had.get(id, have)
			var most: int = _share_most.get(id, have)
			if have < had and not moved:
				most -= had - have  # used up: what he gathers in its place is new
			elif have > most:
				if not moved and most < r.count and not _wanted_today(r.item, today):
					out.append(_errand_of(id, r, have))
				most = have
			_share_had[id] = have
			_share_most[id] = most
		return out

	## The share of the tower's stage that bag `inv` is the furthest with and not done, once any of the four told his of it (null: none).
	func nearest_share(p: WorldProgress, inv: Inventory) -> Errand:
		var best: Errand = null
		if inv == null or not IDS.any(_heard_share.bind(p)):
			return best
		var today: Array[Errand] = errands(p)
		for id: StringName in Belfry.left(p):
			var r: Request = Belfry.share(p, id)
			var have: int = VillagerTalk.held(inv, r.item)
			if have < r.count and not _wanted_today(r.item, today) and (best == null or have * best.need > best.have * r.count):
				best = _errand_of(id, r, have)
		return best

	## Whether `id` told his share of the stage that goes on.
	func _heard_share(id: StringName, p: WorldProgress) -> bool:
		return Belfry.stage(p) >= 1 and _shares.get(id, 0) == Belfry.stage(p)

	static func _wanted_today(item: StringName, today: Array[Errand]) -> bool:
		return today.any(func(e: Errand) -> bool: return e.item == item)

	static func _errand_of(id: StringName, r: Request, have: int) -> Errand:
		var e: Errand = Errand.new()
		e.who.append(id)
		e.item = r.item
		e.need = r.count
		e.have = have
		return e

	## What F says it does at `id` with bag `inv`: "말 걸기", once the request is known with how much of it is in the bag, and with enough "건네기 · ...".
	func prompt(id: StringName, p: WorldProgress, inv: Inventory) -> String:
		var r: Request = open_request(id, p) if told(id, p) else null
		var part: Request = open_share(id, p) if _shares.get(id, 0) == Belfry.stage(p) else null
		if part != null and inv != null:
			return NamesKo.tower_share(part, VillagerTalk.held(inv, part.item))
		if r == null or inv == null:
			return NamesKo.TALK
		var have: int = VillagerTalk.held(inv, r.item)
		return (NamesKo.HAND_OVER if have >= r.count else NamesKo.TALK_WANTS).format(
			{"item": NamesKo.wanted(r.item), "have": mini(have, r.count), "need": r.count})

	## The share of the bell tower `id` asks for now (Belfry; null: none): after his request of the day, which goes first.
	func open_share(id: StringName, p: WorldProgress) -> Request:
		return Belfry.share(p, id) if p != null and open_request(id, p) == null and not waits(id, p) else null

	## Whose share of the tower the bag `inv` holds whole, and he can be found (`outside`: id -> bool; &"": nobody's).
	func share_held(p: WorldProgress, inv: Inventory, outside: Callable) -> StringName:
		for id: StringName in IDS:
			var part: Request = open_share(id, p) if inv != null else null
			if part != null and VillagerTalk.held(inv, part.item) >= part.count and outside.call(id):
				return id
		return &""

	## What the miller has to say of the bell tower itself, each once: that they mean to build it, and on the day it stands ("": nothing).
	func tells_of_tower(id: StringName, p: WorldProgress) -> String:
		if id != Belfry.HOST or p == null:
			return ""
		if Belfry.stage(p) == 1 and _tower_told < 1:
			_tower_told = 1
			return NamesKo.TOWER_BEGINS
		if Belfry.stands(p) and tower_on == p.day and _tower_told < 2:
			_tower_told = 2
			return NamesKo.TOWER_STANDS
		return ""

	## F at `id` in phase `phase` (DayClock.Phase) under `sky` (Weather.Kind): hands the request's things over when it is known and they are in the bag; else tells the request
	## (at first, then every other time), else makes a remark.
	func talk(id: StringName, p: WorldProgress, inv: Inventory, phase: int, sky: int = Weather.Kind.CLEAR) -> Reply:
		var out: Reply = Reply.new()
		var r: Request = open_request(id, p)
		if r != null and inv != null and told(id, p) and VillagerTalk.held(inv, r.item) >= r.count:
			out.why = VillagerTalk.hand_over(id, r, inv, p) if alone else VillagerTalk.refusal(r, inv, VillageTales.gifts(id, p.tale(id) + 1))
			if not out.why.is_empty():
				out.text = NamesKo.VILLAGER_BAG_FULL if out.why == WHY_FULL else NamesKo.VILLAGER_BAG_FULL_GIFT
			elif alone:
				return VillagerTalk.given(id, r, p)
			else:
				out.asked = r
			return out
		var part: Request = open_share(id, p)
		if part != null and inv != null and _shares.get(id, 0) == Belfry.stage(p) and VillagerTalk.held(inv, part.item) >= part.count:
			if alone:
				Belfry.give(p, id, inv)
				out.share = part
				out.text = NamesKo.TOWER_THANKS
			else:
				out.asked_share = part
			return out
		out.text = tells_of_arms(id, p, inv)
		if out.text.is_empty():
			out.text = tells_of_ground(id, p)
		if out.text.is_empty():
			out.text = tells_of_tower(id, p)
		if not out.text.is_empty():
			return out
		var turn: int = _turns.get(id, 0)
		_turns[id] = turn + 1
		if part != null and (_shares.get(id, 0) != Belfry.stage(p) or turn % 2 == 0):
			_shares[id] = Belfry.stage(p)
			_turns[id] = 1
			out.text = NamesKo.tower_ask(id, part)
			return out
		if r != null and (not told(id, p) or turn % 2 == 0):
			if not told(id, p):
				_turns[id] = 1
			_told[id] = p.day
			if _mark_day != p.day:
				_mark_day = p.day
				_mark_by = &""
			if _mark_by.is_empty() and mark != null and Element.CRYSTALS.has(r.item):
				_mark_by = id
			out.text = asks(id, r)
			return out
		out.text = tells_of_stars(id, p)
		if out.text.is_empty():
			out.text = tells_of_lamps(id, p)
		if out.text.is_empty():
			out.text = tells_of_promise()
		if out.text.is_empty():
			out.text = tells_of_pilgrim(id, p)
		if out.text.is_empty():
			out.text = tells_of_order(id, p, phase, sky)
		if out.text.is_empty():
			out.text = tells_of_new_rare(id, p)
		if out.text.is_empty():
			out.text = tells_of_deer(id, p)
		if out.text.is_empty():
			out.text = tells_of_night(p)
		if out.text.is_empty():
			out.text = _chapter(id, p)
		if out.text.is_empty():
			out.text = _notice(id, p, inv)
		if not out.text.is_empty():
			_turns[id] = turn  # it takes no remark's turn
			return out
		out.text = remark(id, p, phase, sky)
		return out


	## What `id` says of tonight's stars: the farmer, once that day, as he says hello or after his request ("": nothing).
	func tells_of_stars(id: StringName, p: WorldProgress) -> String:
		if not stars_tonight or id != IDS[0] or _stars_told == _day(p):
			return ""
		_stars_told = _day(p)
		return NamesKo.SHOWER_TONIGHT


	## What `id` says of this evening's lamps: the farmer, once that day, as he says hello or after his request ("": nothing).
	func tells_of_lamps(id: StringName, p: WorldProgress) -> String:
		if not lamps_tonight or id != IDS[0] or _lamps_told == _day(p):
			return ""
		_lamps_told = _day(p)
		if lamps_together:
			lamps_promised = false
		return NamesKo.LAMPS_TOGETHER if lamps_together else NamesKo.LAMPS_TONIGHT


	## What `id` says of who passes by tonight: the farmer, once that day, as he says hello or after his request ("": nothing).
	func tells_of_pilgrim(id: StringName, p: WorldProgress) -> String:
		if not pilgrim_tonight or id != IDS[0] or _pilgrim_told == _day(p):
			return ""
		_pilgrim_told = _day(p)
		return NamesKo.PILGRIM_TONIGHT


	## Whether the farmer has his word on the altar's nine lamps still to say, and it is the hour for it (ORDER_WHEN).
	func order_due(p: WorldProgress, phase: int, sky: int) -> bool:
		return order_waits(p) and VillagerTalk._holds(ORDER_WHEN, phase, p, data, sky)


	func order_waits(p: WorldProgress) -> bool:
		return not _order_told and by_altar and not feast and p != null and _day(p) <= ORDER_DAYS


	## What `id` says of them: the farmer, whose the nine are, once, by himself (Main._step_order) or as he is spoken to; and whoever speaks to him after that,
	## by the altar too, hears who keeps the lamps of those that are not here ("": nothing).
	func tells_of_order(id: StringName, p: WorldProgress, phase: int, sky: int) -> String:
		if id != IDS[0]:
			return ""
		if order_due(p, phase, sky):
			_order_told = true
			_order_asks = true
			hears(NamesKo.ORDER_LAMP)
			return NamesKo.villager_line(NamesKo.ORDER_LAMP, own_class)
		if not _order_asks or not by_altar or feast or not VillagerTalk._holds(ORDER_WHEN, phase, p, data, sky):
			return ""
		_order_asks = false
		return NamesKo.ORDER_KEPT


	## What the village has for him on this day that nobody has told him of yet: LAMPS (at dusk though he knows, until they are lit), else who asks for something
	## and can be found (`outside`: id -> bool); &"" for nothing. For the row under the next step's line (Main._row_under). Who was named stays named while that
	## holds: they come out one after another at dawn, and the row named three of them in ten seconds.
	func calls(p: WorldProgress, outside: Callable, dusk: bool) -> StringName:
		if lamps_tonight and (dusk or _lamps_told != _day(p)):
			return LAMPS
		var asks_now: Callable = func(id: StringName) -> bool: return not told(id, p) and open_request(id, p) != null and outside.call(id)
		if _called.is_empty() or not asks_now.call(_called):
			_called = &""
			for id: StringName in IDS:
				if asks_now.call(id):
					_called = id
					break
		return _called


	## The potion somebody told him today that they want, while bag `inv` is short of it (&"": none).
	func potion_asked(p: WorldProgress, inv: Inventory) -> StringName:
		for id: StringName in IDS:
			var r: Request = open_request(id, p) if told(id, p) else null
			if r != null and Crafting.HERB_OF.has(r.item) and inv.count_of(r.item) < r.count:
				return r.item
		return &""


	## What whoever he meets first says of their going out from the next such evening on, once ("": nothing).
	func tells_of_promise() -> String:
		if not lamps_promised:
			return ""
		lamps_promised = false
		return NamesKo.LAMPS_PROMISE_ALL if among_others else NamesKo.LAMPS_PROMISE


	## They go out from the next such evening on, and he stood there as the last lamp was lit.
	func promise() -> void:
		lamps_promised = true
		_lamps_go = 1


	## In a session, now and then while he is up here: they go out by now, and did not as he last looked (a guest: as the host has told him; the host: he was
	## below as a friend lit the last lamp). Whoever he meets first says so to him too.
	func hears_of_lamps(p: WorldProgress) -> void:
		var go: int = 1 if p.tale(LampHelp.KEY) >= LampHelp.AFTER else 0
		if go == 1 and _lamps_go == 0:
			lamps_promised = true
		_lamps_go = go


	## What `id` says of tomorrow's deer, once that day, as the others are said ("": nothing). Not the farmer's where there is somebody else: that day is
	## mostly the lamps' too (LampEvening), of which he tells.
	func tells_of_deer(id: StringName, p: WorldProgress) -> String:
		if deer_tomorrow < 0 or _deer_told == _day(p) or id != (IDS[1] if VillagerTalk.lives(data, IDS[1]) else IDS[0]):
			return ""
		_deer_told = _day(p)
		return NamesKo.deer_tomorrow(deer_tomorrow)


	## What whoever he meets first says of last night's lamps, on the day after only, once ("": nothing): after what there is to say of this day itself.
	func tells_of_night(p: WorldProgress) -> String:
		if night_end == LampNight.End.NONE or _day(p) != night_told_on:
			return ""
		var line: String = _freshest(PackedStringArray(NamesKo.NIGHT_ENDED[night_end].filter(func(l: String) -> bool: return (night_his or l != NamesKo.NIGHT_BY_HIM) and (night_felled or l != NamesKo.NIGHT_FELLED_BY_HIM))))
		night_end = LampNight.End.NONE
		hears(line)
		return line


	## What `id` says of something new he carries in `inv` (Renown; "": nothing, or they dance). It is that day's old thing for it too: no more words than else.
	func tells_of_arms(id: StringName, p: WorldProgress, inv: Inventory) -> String:
		var line: String = renown.tells(id, inv, _day(p)) if not feast else ""
		if not line.is_empty():
			_noticed[id] = _day(p)
			_lines[line] = _day(p)
		return line


	## What `id` says of the third way down: the innkeeper, from the morning after it opened on, before her share of anything, once in a run of the game while what
	## waits there stands ("": nothing; docs/design/life-third.md 1).
	func tells_of_ground(id: StringName, p: WorldProgress) -> String:
		if id != IDS[1] or feast or p == null or p.day_tier < Config.ENTRANCE3_TIER or _heard.has(NamesKo.GROUND_OPEN) or not WorldRules.third_waits(data):
			return ""
		hears(NamesKo.GROUND_OPEN)
		return NamesKo.GROUND_OPEN


	## What `id` says of the rare kinds that came with the altar's tier (Creatures.tier_of): the farmer, from the morning after it went up on, once, as long
	## as none of them was taken yet ("": nothing). Which morning that is needs no saving: the day's tier (WorldProgress.day_tier) is the dawn's.
	func tells_of_new_rare(id: StringName, p: WorldProgress) -> String:
		if _rare_told or id != IDS[0] or p == null or data == null:
			return ""
		var came: Array[StringName] = []
		for kind: StringName in VillageBeasts.ENTRIES:
			if Creatures.tier_of(kind) > 0 and Creatures.tier_of(kind) <= p.day_tier:
				came.append(kind)
				if data.collection != null and data.collection.has(VillageBeasts.ENTRIES[kind]):
					return ""
		if came.is_empty():
			return ""
		_rare_told = true
		return NamesKo.new_rare(came, hunts, hunter_about)


	## The part of its tale `id` has not told yet ("": none, or they dance).
	func _chapter(id: StringName, p: WorldProgress) -> String:
		var now: int = VillageTales.chapter(p, id) if not feast else 0
		if now == 0 or _chapters.get(id, 0) == now:
			return ""
		_chapters[id] = now
		return NamesKo.villager_tale(id, now)


	## What `id` says today of something the players did ("": nothing now).
	func _notice(id: StringName, p: WorldProgress, inv: Inventory = null) -> String:
		var day: int = _day(p)
		if data == null or feast or not data.altar_rect.has_area():
			return ""
		_mind_creatures(p)
		_look(day)
		var all: Array = NamesKo.VILLAGER_NOTICES.get(id, [])
		var rows: Array = all.filter(func(row: Array) -> bool: return _seen.has(row[1]) and _lines.get(row[0], -1) != day and _may_hear(str(row[0])))
		var named: String = renown.of_old(id, inv)
		if not named.is_empty() and _lines.get(named, -1) != day:
			rows.append([named, &""])
		var news: Array = _news.get(id, [])
		var fresh: Array = rows.filter(func(row: Array) -> bool: return news.has(row[1]))
		var row: Array = []
		if not fresh.is_empty():
			row = fresh[0]
			news.erase(row[1])
		elif not rows.is_empty() and _noticed.get(id, -1) != day and (day + IDS.find(id)) % OLD_DAYS == 0:
			row = rows[0]  # the one it has not said for longest
			for other: Array in rows:
				if _lines.get(other[0], -1) < _lines.get(row[0], -1):
					row = other
			_noticed[id] = day
		if row.is_empty():
			return ""
		_lines[row[0]] = day
		return NamesKo.villager_line(str(row[0]))


static func knows(id: StringName) -> bool:
	return IDS.has(id)


## What `id` gave besides the silver as it has just been given request `r` in the world of `p`, and what it says as its tale ends with that; else it is for
## whoever shows it to choose its thanks (Visit.thanks: they count as heard).
static func given(id: StringName, r: Request, p: WorldProgress) -> Reply:
	var out: Reply = Reply.new()
	out.gave = r
	out.ends = p.tale(id) == VillageTales.ENDS and NamesKo.VILLAGER_TALES.has(id)
	out.gifts = VillageTales.gifts(id, p.tale(id))
	out.text = NamesKo.villager_tale(id, VillageTales.ENDS) if out.ends else ""
	return out


## Whether `id` lives in the village of surface `data` by now: its house stands.
static func lives(data: WorldData, id: StringName) -> bool:
	if data == null or data.map_id != Config.MAP_SURFACE or not Village.present(data):
		return false
	return Village.layout_of(data).villagers.any(func(e: Dictionary) -> bool:
		return StringName(str(e["id"])) == id and Village.raised(data, StringName(str(e.get("group", "")))))


## Whether one who stands at `feet` (px) of surface `data` may be by `id`: it lives there by now, and he is in the village or the altar's light, where it
## goes. A session's host asks no more: where a villager is to the step is each machine's (Villagers.Hold).
static func may_meet(data: WorldData, id: StringName, feet: Vector2) -> bool:
	return lives(data, id) and (Village.near(data, Aim.feet_cell(feet), NEAR_TILES) or SafeZone.for_world(data).is_in_safe_zone(feet))


## Every line of `id` that is true now, those of a day with a dance and of the weather first, then the others with a condition (each part begun at another line every day).
static func lines_for(id: StringName, phase: int, p: WorldProgress, data: WorldData = null, sky: int = Weather.Kind.CLEAR,
		feast: bool = false) -> PackedStringArray:
	var rows: Array = NamesKo.VILLAGER_LINES.get(id, [])
	var over: PackedStringArray = []
	var now: PackedStringArray = []
	var ever: PackedStringArray = []
	for row: Array in rows:
		var text: String = row[0]
		var when: Dictionary = row[1]
		var favours: int = when.get("tale", 0)
		if when.has("feast") and not feast or favours > 0 and (p == null or p.tale(id) < favours) \
				or not _holds(when, phase, p, data, sky):
			continue
		if when.is_empty():
			ever.append(text)
		elif when.has("feast") or when.has("sky") and sky != Weather.Kind.CLEAR:
			over.append(text)
		else:
			now.append(text)
	var day: int = p.day if p != null else 1
	return _begun_at(over, day) + _begun_at(now, day) + _begun_at(ever, day)


## Whether a line's conditions hold: `phase` one of `at` (DayClock.Phase), the weather one of `sky` (Weather.Kind), the altar's tier `tier` or more / under `below`, the leader and the saint
## and the third dungeon's boss fallen or not (`leader`, `saint`, `demon`), the third way down open with what waits there alive or not (`ground`); in `data`'s village plot `plot` stands (it may wait past its tier) and the altar is `home` on the plaza.
static func _holds(when: Dictionary, phase: int, p: WorldProgress, data: WorldData, sky: int) -> bool:
	var skies: Array = when.get("sky", [sky])
	if not skies.has(sky):
		return false
	if when.has("home") and sky == Weather.Kind.RAIN:
		return false  # they stand at their doors then
	var plot: StringName = when.get("plot", &"")
	if data != null and (not Village.raised(data, plot) or when.has("home") and data.altar_rect != Village.altar_home(data)):
		return false
	if when.has("ground") and WorldRules.third_waits(data) != (when["ground"] == true):
		return false
	var tier: int = p.altar_tier if p != null else 0
	var at: Array = when.get("at", [phase])
	var least: int = when.get("tier", 0)
	var below: int = when.get("below", 99)
	var leader: bool = p != null and p.boss_defeated
	var saint: bool = p != null and p.boss2_defeated
	var demon: bool = p != null and p.boss3_defeated
	return at.has(phase) and tier >= least and tier < below and when.get("leader", leader) == leader and when.get("saint", saint) == saint \
		and when.get("demon", demon) == demon


static func _begun_at(list: PackedStringArray, n: int) -> PackedStringArray:
	if list.is_empty():
		return list
	var i: int = posmod(n, list.size())
	return list.slice(i) + list.slice(0, i)


## The rows of Config.VILLAGER_REQUESTS `id` asks from at altar tier `tier`; before the tier it comes at, its first ones.
static func rows_at(id: StringName, tier: int) -> Array[Array]:
	var out: Array[Array] = []
	var rows: Array = Config.VILLAGER_REQUESTS.get(id, [])
	var first: int = _asks_from(id)
	for row: Array in rows:
		var from: int = row[1]
		if from <= maxi(tier, first):
			out.append(row)
	return out


## What `id` asks for on day `day` of world `world_seed`, the altar at tier `tier` as the day began (null for one that asks nothing).
static func request(id: StringName, world_seed: int, day: int, tier: int) -> Request:
	var rows: Array[Array] = rows_at(id, tier)
	if rows.is_empty():
		return null
	var turn: int = _first_turn(id, world_seed) + day
	var row: Array = _by_turns(id, _row_on(id, rows, turn, day, tier), turn, tier)
	var least: int = row[2]
	var most: int = row[3]
	var each: int = row[4]
	var r: Request = Request.new()
	r.item = row[0]
	r.count = least + _mix("%d %s %d" % [world_seed, id, day]) % (most - least + 1)
	r.reward = r.count * each
	return r


## What `id` asks for when the turn `turn` is its row `row`'s: that, and from the other's tier on every second time Config.VILLAGER_REQUESTS_BY_TURNS's.
static func _by_turns(id: StringName, row: Array, turn: int, tier: int) -> Array:
	var others: Dictionary = Config.VILLAGER_REQUESTS_BY_TURNS.get(id, {})
	var other: Array = others.get(row[0], row)
	var from: int = other[1]
	var n: int = Config.VILLAGER_REQUESTS[id].size()
	return other if tier >= from and turn / n % 2 == 1 else row


## Every row `id` ever asks from.
static func every_row(id: StringName) -> Array[Array]:
	var out: Array[Array] = []
	var others: Dictionary = Config.VILLAGER_REQUESTS_BY_TURNS.get(id, {})
	var rows: Array = Config.VILLAGER_REQUESTS.get(id, [])
	out.assign(rows + others.values())
	return out


## `id`'s row on day `day`, whose turn is `turn`: a new world's first day has Config.VILLAGER_FIRST_REQUEST's, and the second another than that, than
## the one the first passed over (a world raised by its first day had it) and than the third's.
static func _row_on(id: StringName, rows: Array[Array], turn: int, day: int, tier: int) -> Array:
	var row: Array = _turn_of(id, rows, turn)
	var first: StringName = Config.VILLAGER_FIRST_REQUEST.get(id, &"")
	if first.is_empty() or day > 2 or day == 1 and tier > 0 or day == 2 and row[0] != first:
		return row
	var others: Array[Array] = [_turn_of(id, rows, turn - 1), _turn_of(id, rows, turn + 1)]
	for r: Array in rows:
		if (r[0] == first) == (day == 1) and (day == 1 or not others.has(r)):
			return r
	return row


## From LATE_LEAST who ask on a day on (the altar's tier `tier` as it began), one of them thinks of it at midday only (docs/design/life-first.md, "막히는 곳" 4,
## ○; Visit.ticks): the others' are done within three minutes of the dawn. In turn, a day each, and never one that would keep him till the dusk: on nineteen
## recorded games what was brought of LATE_ITEMS came within three minutes (three torches never did), meat in 3.6 at the middle and 7 at the most.
## &"": nobody, all ask in the morning.
## `data`: the surface, for who lives there (null: all whom the tier brings): one whose house has no room to rise is not waited for.
static func late(world_seed: int, day: int, tier: int, data: WorldData = null) -> StringName:
	var some: Array[StringName] = IDS.filter(func(id: StringName) -> bool:
		return not rows_at(id, tier).is_empty() and _asks_from(id) <= tier and (data == null or lives(data, id)))
	if some.size() < LATE_LEAST:
		return &""
	for i: int in some.size():
		var id: StringName = some[(day + i) % some.size()]
		if LATE_ITEMS.has(request(id, world_seed, day, tier).item):
			return id
	return &""


## The altar's tier `id` asks for something from: that of its first row.
static func _asks_from(id: StringName) -> int:
	var first: int = 99
	for row: Array in Config.VILLAGER_REQUESTS.get(id, []):
		var from: int = row[1]
		first = mini(first, from)
	return first


static func _first_turn(id: StringName, world_seed: int) -> int:
	return _mix("%d %s" % [world_seed, id])


## How many requests for a crystal the villagers of world `world_seed` have had up to day `day`, counted from some day long before the first: one more
## with each.
static func crystals_asked(world_seed: int, day: int) -> int:
	var n: int = 0
	for id: StringName in Config.VILLAGER_REQUESTS:
		var rows: Array = Config.VILLAGER_REQUESTS[id]
		for i: int in rows.size():
			if Element.CRYSTALS.has(rows[i][0]):
				n += (_first_turn(id, world_seed) + day - i) / rows.size()
	return n


## Whose turn it is of `id`'s rows, `rows` being those open now: the turns go over all of them, so that a tier's new row does not shift them (the
## day after the raise asked for yesterday's thing again). In a closed row's turn comes the first open one that is no neighbour of its: today's
## is never yesterday's nor tomorrow's, whatever the tier was then.
static func _turn_of(id: StringName, rows: Array[Array], turn: int) -> Array:
	var all: Array = Config.VILLAGER_REQUESTS[id]
	var n: int = all.size()
	var i: int = posmod(turn, n)
	if rows.has(all[i]):
		return all[i]
	for k: int in n:
		if rows.has(all[k]) and k != posmod(i + 1, n) and k != posmod(i - 1, n):
			return all[k]
	return rows[0]


## A number from a text, the same on every machine and in every build (the text's md5: neighbouring days give unlike numbers).
static func _mix(text: String) -> int:
	return text.md5_text().left(8).hex_to_int()


## The items that answer a request for `item` (any stone for a stone, Config.STONES; any crystal for a crystal).
static func answers(item: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	if Config.STONES.has(item):
		out.assign(Config.STONES)
	elif Element.CRYSTALS.has(item):
		out.assign(Element.CRYSTALS)
	else:
		out.append(item)
	return out


## Whether one of those who live in the village of surface `data` by now still asks for a crystal on `p`'s day (DayMark).
static func wants_crystal(data: WorldData, p: WorldProgress) -> bool:
	return Village.grows(Village.kind_of(data)) and IDS.any(func(id: StringName) -> bool:
		var r: Request = request(id, data.world_seed, p.day, p.day_tier) if not p.served.has(id) else null
		return r != null and Element.CRYSTALS.has(r.item) and lives(data, id))


## How many things in `inv` answer a request for `item`, of any grade.
static func held(inv: Inventory, item: StringName) -> int:
	var n: int = 0
	for id: StringName in answers(item):
		n += inv.count_of(id)
	return n


## Why `inv` may not hand request `r` over ("" = it may): enough of it, and room for the whole reward and `gifts` (VillageTales.gifts) once it is out.
static func refusal(r: Request, inv: Inventory, gifts: Array = []) -> String:
	if held(inv, r.item) < r.count:
		return WHY_SHORT
	var trial: Inventory = Crafting.copy_of(inv)
	take(trial, r)
	if trial.add(ItemDB.MONEY, r.reward) > 0:
		return WHY_FULL
	return "" if _give(trial, gifts) == 0 else WHY_FULL_GIFT


## Puts `gifts` into `inv`; how many found no room.
static func _give(inv: Inventory, gifts: Array) -> int:
	var missed: int = 0
	for row: Array in gifts:
		var item: StringName = row[0]
		var n: int = row[1]
		missed += inv.add(item, n)
	return missed


## Hands request `r` of villager `id` over from `inv`, all or nothing: the things leave, the silver comes in, `id` is served for today. What its tale ends
## with comes in the same: that favour is had once, so without room for it nothing is handed over, and it can be another day.
## Returns why not ("" = done).
static func hand_over(id: StringName, r: Request, inv: Inventory, p: WorldProgress) -> String:
	if p.served.has(id):
		return WHY_SERVED
	var gifts: Array = VillageTales.gifts(id, p.tale(id) + 1)
	var why: String = refusal(r, inv, gifts)
	if not why.is_empty():
		return why
	take(inv, r)
	var missed: int = inv.add(ItemDB.MONEY, r.reward) + _give(inv, gifts)
	assert(missed == 0, "refusal checked the room")
	p.serve(id)
	return ""


## Takes the request's things out of `inv`: the plainest grade first, from the last slot on (the hotbar's stay longest, as Shop.take_money). Of the
## crystals an odd one first: those of a pair are kept for an enchant (Config.ELEMENT_CRYSTALS of one element).
static func take(inv: Inventory, r: Request) -> void:
	var need: int = r.count
	var ids: Array[StringName] = answers(r.item)
	if Element.CRYSTALS.has(r.item):
		var spare: Array[StringName] = ids.filter(func(id: StringName) -> bool: return inv.count_of(id) % Config.ELEMENT_CRYSTALS != 0)
		ids = spare + ids.filter(func(id: StringName) -> bool: return not spare.has(id))
	for id: StringName in ids:
		for grade: int in ItemDB.GRADE_NAMES.size():
			for slot: int in range(inv.size() - 1, -1, -1):
				var s: ItemStack = inv.stack_at(slot)
				if need > 0 and s != null and s.id == id and s.grade == grade:
					need -= inv.remove(slot, mini(need, s.count))
