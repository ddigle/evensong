extends "res://tests/base_test.gd"
## The damage numbers (Feel.Number): what comes very fast on the same one adds up in one number, what comes slower gets its own, and no two
## numbers come to rest on each other.

const AT: Vector2 = Vector2(400, 400)

var _feel: Feel
var _foe: Node2D
var _other: Node2D


func run() -> Array[String]:
	_feel = add_node(Feel.new()) as Feel
	_foe = add_node(Node2D.new()) as Node2D
	_other = add_node(Node2D.new()) as Node2D
	_check_joined()
	_check_apart()
	_check_crowd()
	for n: Node in [_feel, _foe, _other]:
		n.get_parent().remove_child(n)
		n.free()
	return failures


## The live numbers, the oldest first.
func _numbers() -> Array[Feel.Number]:
	var out: Array[Feel.Number] = []
	for c: Node in _feel.get_children():
		if c is Feel.Number:
			out.append(c as Feel.Number)
	return out


func _said() -> Array:
	return _numbers().map(func(n: Feel.Number) -> String: return n.text)


func _clear() -> void:
	for n: Node in _feel.get_children():
		_feel.remove_child(n)
		n.free()


func _blow(who: Node2D, amount: int, at: Vector2 = AT, poison: bool = false) -> void:
	_feel._frame = -1  # as on a new frame (a few effects a frame)
	Feel.foe_hit(who, at, amount, false, poison)


## As if every number up now were `ms` older.
func _later(ms: int) -> void:
	for n: Feel.Number in _numbers():
		n._born -= ms
		n._last -= ms


func _check_joined() -> void:
	for cut: int in [4, 5, 7, 6]:
		_blow(_foe, cut)
		_later(190)
	check_eq(_said(), ["22"], "four cuts of a flurry: one number")
	_blow(_other, 3)
	check_eq(_said(), ["22", "3"], "another foe in the same place: its own")
	_clear()
	_blow(_foe, 9)
	_later(400)
	_blow(_foe, 9)
	check_eq(_said(), ["9", "9"], "the fastest ordinary blows: each its own")
	_clear()
	_blow(_foe, 9)
	_blow(_foe, 2, AT, true)
	_blow(_foe, 9, AT + Vector2(40, 0))
	check_eq(_said(), ["9", "2", "9"], "the poison's is another number, and so is a blow on it far from there")
	_clear()
	for i: int in 12:
		_blow(_foe, 1)
		_later(95)
	check_eq(_said(), ["11", "1"], "blows without end: a new number every %d ms" % Config.NUMBER_JOIN_MOST_MS)
	_clear()


func _check_apart() -> void:
	_blow(_foe, 9)
	_later(400)
	_blow(_foe, 8)
	var both: Array[Feel.Number] = _numbers()
	check(both[0].rests().y <= both[1].rests().y - Config.NUMBER_LINE_PX + 0.1 and both[1].pushed == 0.0, "the one before goes up a line, the new one starts over the head")
	_clear()
	_blow(_other, 7, AT + Vector2(0, 4))
	_blow(_foe, 9, AT)
	both = _numbers()
	check(both[1].rests().y < both[0].rests().y and both[0].pushed == 0.0, "of two foes hit at once the one behind has the upper number")
	_clear()


func _check_crowd() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 40:
		var who: Node2D = add_node(Node2D.new()) as Node2D
		_blow(who, rng.randi_range(1, 130), AT + Vector2(rng.randi_range(-40, 40), rng.randi_range(-30, 30)))
		_later(20)
		who.get_parent().remove_child(who)
		who.free()
	var all: Array[Feel.Number] = _numbers()
	var on: int = 0
	for i: int in all.size():
		for j: int in i:
			var off: Vector2 = (all[i].rests() - all[j].rests()).abs()
			on += int(off.x < (all[i].wide() + all[j].wide()) / 2.0 and off.y < Config.NUMBER_LINE_PX - 0.1)
	check(all.size() == 40 and on == 0, "forty numbers in one crowd: %d pairs lie on each other" % on)
	_clear()
