class_name FightRecord
extends RefCounted
## docs/design/combat.md "싸움의 기록": what each player did in one fight with a leader, from its waking to its fall (BossFight.record), for the few
## lines the HUD says then (NamesKo.fight_record). A session's host tells each of those there their own (`event`). Nothing of it is saved; the best
## times are remembered till the game is closed.

enum Did { DAMAGE, HITS, HEALED, PILLARS, DEBRIS, STUNS, POISON, POOLS, NEAR, BLOWS, WARDED }
const DID_COUNT: int = Did.WARDED + 1

## The best time (ticks) a leader fell to a class, by "saint/called/people/class": one called back (BossFight.call_back) has its own, and so has a
## fight of as many people.
static var _best: Dictionary[String, int] = {}

var ticks: int = 0
## Whether it had been called back (told by `finish`: BossFight forgets it with the kill).
var called: bool = false
## The most players who were on its map at once.
var people: int = 1
## Player node instance id -> their numbers, by Did.
var by: Dictionary[int, PackedInt32Array] = {}
## The same -> what Player had counted when the fight first saw them: (blows, ward).
var _from: Dictionary[int, Vector2i] = {}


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


## A tick of the fight with `players` on its map.
func step(players: Array[Player]) -> void:
	ticks += 1
	people = maxi(people, players.size())
	for p: Player in players:
		if not _from.has(p.get_instance_id()):
			_from[p.get_instance_id()] = Vector2i(p.blows_taken, p.ward_saved)


## It fell: what the players counted themselves.
func finish(players: Array[Player], again: bool) -> void:
	called = again
	for p: Player in players:
		var id: int = p.get_instance_id()
		var from: Vector2i = _from.get(id, Vector2i(p.blows_taken, p.ward_saved))
		add(id, Did.BLOWS, p.blows_taken - from.x)
		add(id, Did.WARDED, p.ward_saved - from.y)


## Remembers this fight's time for `class_id` if it is the best, and returns the best before it (0: none).
func remember(saint: bool, class_id: String) -> int:
	var key: String = "%s/%s/%d/%s" % [saint, called, people, class_id]
	var was: int = _best.get(key, 0)
	_best[key] = ticks if was == 0 else mini(ticks, was)
	return was


## What the player with node instance id `id`, in slot `slot`, did in the fight with boss `boss` (WorldProgress.BOSS_*), for a session's client.
func event(id: int, slot: int, boss: int) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.FIGHT
	e.sub = boss
	e.owner = slot
	e.flags = int(called)
	e.count = clampi(people, 1, Config.MAX_PLAYERS)
	e.ticks = ticks
	for what: int in DID_COUNT:
		e.row.append(of(id, what))
	return e


## The same back: the record with the one row, that of the player with node instance id `id` on this machine.
static func told(e: NetProtocol.ShotEvent, id: int) -> FightRecord:
	var r: FightRecord = FightRecord.new()
	r.ticks = e.ticks
	r.called = e.flags == 1
	r.people = e.count
	r.by[id] = e.row.duplicate()
	return r
