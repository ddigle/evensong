class_name FightRecord
extends RefCounted
## docs/design/combat.md "싸움의 기록": what each player did in one fight with a leader, from its waking to its fall (BossFight.record), for the few
## lines the HUD says then (NamesKo.fight_record). Nothing of it is saved or sent; the times are remembered till the game is closed.

enum Did { DAMAGE, HITS, HEALED, PILLARS, DEBRIS, STUNS, POISON, POOLS, NEAR, BLOWS, WARDED }

## The last time (ticks) a leader fell to a class, by "saint/class".
static var _last: Dictionary[String, int] = {}

var ticks: int = 0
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
	for p: Player in players:
		if not _from.has(p.get_instance_id()):
			_from[p.get_instance_id()] = Vector2i(p.blows_taken, p.ward_saved)


## It fell: what the players counted themselves.
func finish(players: Array[Player]) -> void:
	for p: Player in players:
		var id: int = p.get_instance_id()
		var from: Vector2i = _from.get(id, Vector2i(p.blows_taken, p.ward_saved))
		add(id, Did.BLOWS, p.blows_taken - from.x)
		add(id, Did.WARDED, p.ward_saved - from.y)


## Remembers this fight's time for `class_id` and returns the one before it (0: none).
func remember(saint: bool, class_id: String) -> int:
	var key: String = "%s/%s" % [saint, class_id]
	var was: int = _last.get(key, 0)
	_last[key] = ticks
	return was
