class_name FightRecord
extends RefCounted
## docs/design/combat.md "싸움의 기록": what each player did in one fight with a leader, from its waking to its fall (BossFight.record), for the few
## lines the HUD says then (NamesKo.fight_record); and in the one at the second dungeon's tomb (Tomb.record), for the vow on it alone. A session's host tells each of those there their own (`event`). Nothing of it is saved; the best
## times are remembered till the game is closed.

enum Did { DAMAGE, HITS, HEALED, PILLARS, DEBRIS, STUNS, POISON, POOLS, NEAR, BLOWS, WARDED }
const DID_COUNT: int = Did.WARDED + 1
## Where an event names the boss (`event`): the tomb, far from the numbers of the bosses still to come.
const TOMB: int = 255
## The tomb has no boss whose HP says how much a part of it is (Vow.share): what each there had to give at the least stands in his row in the place of the
## pillars, of which the tomb has none (part_out).
const PART: Did = Did.PILLARS

## The best time (ticks) a leader fell to a class, by "saint/called/people/class": one called back (BossFight.call_back) has its own, and so has a
## fight of as many people.
static var _best: Dictionary[String, int] = {}

var ticks: int = 0
## Whether it had been called back (told by `finish`: BossFight forgets it with the kill).
var called: bool = false
## The most players who were on its map at once.
var people: int = 1
## At the tomb: which of Config.TOMB_TURNS it is with, as far as this machine knows (Main._tomb_told; -1: it does not). It is told to nobody: a guest has heard it before.
var pack: int = 0
## Player node instance id -> their numbers, by Did.
var by: Dictionary[int, PackedInt32Array] = {}
## The same, those on its map at the last tick -> what Player had counted by then: (blows, ward). A blow taken on another map is none of this fight's.
var _seen: Dictionary[int, Vector2i] = {}
## Class -> the node it fights as: a guest who dropped out and came back is another one, and goes on with his numbers.
var _as: Dictionary[String, int] = {}


func add(id: int, what: Did, n: int = 1) -> void:
	if id == 0 or n <= 0:
		return
	var row: PackedInt32Array = by.get(id, PackedInt32Array())
	if row.is_empty():
		row.resize(Did.size())
	row[what] += n
	by[id] = row


func of(id: int, what: Did) -> int:
	return by[id][what] if by.has(id) else 0


## All that `id` gave to it: what he took off the boss (by the pillars' debris too; poison is in DAMAGE already), what he healed, what his oath kept
## from everyone.
func given(id: int) -> int:
	return of(id, Did.DAMAGE) + of(id, Did.DEBRIS) + of(id, Did.HEALED) + of(id, Did.WARDED)


## The fight at the tomb is won, `players` there: each is told the least he had to give, Config.VOW_SHARE_PCT of all that was given by as many as were in
## its room at once, or are there with those who helped from outside it. Nothing is asked of one alone.
func part_out(players: Array[Player]) -> void:
	var all: int = 0
	var who: Dictionary[int, bool] = {}
	for p: Player in players:
		who[p.get_instance_id()] = true
	for id: int in by:
		all += given(id)
		if given(id) > 0:
			who[id] = true
	people = maxi(people, who.size())
	if people > 1:
		for p: Player in players:
			add(p.get_instance_id(), PART, all * Config.VOW_SHARE_PCT / (100 * people))


## Whether the player with node instance id `id` was there at the last tick.
func has_here(id: int) -> bool:
	return _seen.has(id)


## A tick of the fight with `players` on its map. So BLOWS and WARDED are right while it goes on too, but for what this very tick brings.
func step(players: Array[Player]) -> void:
	ticks += 1
	people = maxi(people, players.size())
	var here: Dictionary[int, Vector2i] = {}
	for p: Player in players:
		here[p.get_instance_id()] = _count(p)
	_seen = here


## It fell, with `players` there.
func finish(players: Array[Player], again: bool) -> void:
	called = again
	for p: Player in players:
		_count(p)


## Adds what `p` counted since the last tick, if he was here then, and returns what he had counted by now.
func _count(p: Player) -> Vector2i:
	var id: int = p.get_instance_id()
	var was: int = _as.get(p.class_id(), id)
	if was == id or not is_instance_id_valid(was):  # one of each class in a room (● R54)
		_as[p.class_id()] = id
		if was != id and by.has(was):
			for what: int in DID_COUNT:
				add(id, what, of(was, what))
			by.erase(was)
	var now: Vector2i = Vector2i(p.blows_taken, p.ward_saved)
	var since: Vector2i = now - _seen.get(id, now)
	add(id, Did.BLOWS, since.x)
	var keeper: int = _as.get("paladin", id)
	add(keeper, Did.WARDED, since.y)  # the oath is the paladin's, whoever it stood before
	return now


## Remembers this fight's time for `class_id` if it is the best, and returns the best before it (0: none).
func remember(who: StringName, class_id: String) -> int:
	var key: String = "%s/%s/%d/%s" % [who, called, people, class_id]
	var was: int = _best.get(key, 0)
	_best[key] = ticks if was == 0 else mini(ticks, was)
	return was


## What the player with node instance id `id`, in slot `slot`, did in the fight with boss `boss` (WorldProgress.BOSS_*, or TOMB), for a session's client;
## `on`: so far, the fight goes on.
func event(id: int, slot: int, boss: int, on: bool = false) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.FIGHT
	e.sub = boss
	e.owner = slot
	e.flags = (NetProtocol.FIGHT_CALLED if called else 0) | (NetProtocol.FIGHT_ON if on else 0)
	e.count = clampi(people, 1, Config.MAX_PLAYERS)
	e.ticks = ticks
	for what: int in DID_COUNT:
		e.row.append(of(id, what))
	return e


## The same back: the record with the one row, that of the player with node instance id `id` on this machine.
static func told(e: NetProtocol.ShotEvent, id: int) -> FightRecord:
	var r: FightRecord = FightRecord.new()
	r.ticks = e.ticks
	r.called = e.flags & NetProtocol.FIGHT_CALLED != 0
	r.people = e.count
	r.by[id] = e.row.duplicate()
	return r
