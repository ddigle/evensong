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
	_check_sparks()
	_check_heads()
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


## As if `ms` went by: drawn once more, those that are over gone.
func _later(ms: int) -> void:
	for n: Feel.Number in _numbers():
		n._born -= ms
		n._last -= ms
		n.told -= 1
		n._process(ms / 1000.0)
		if n.is_queued_for_deletion():
			_feel.remove_child(n)


## How many pairs of the numbers are drawn on each other, once those that make way have done so (a tenth of a second).
func _covered() -> int:
	var all: Array[Feel.Number] = _numbers()
	var on: int = 0
	for n: Feel.Number in all:
		n._process(1.0)
	for i: int in all.size():
		for j: int in i:
			var off: Vector2 = (all[i].position - all[j].position).abs()
			on += int(off.x < (all[i].wide + all[j].wide) / 2.0 - 1.0 and off.y < Config.NUMBER_LINE_PX - 1.5)
	return on


func _check_joined() -> void:
	for cut: int in [4, 5, 7, 6]:
		_blow(_foe, cut)
		_later(190)
	check_eq(_said(), ["22"], "four cuts of a flurry: one number")
	check(_numbers()[0].modulate.a == 1.0, "760 ms after the first of them it is still whole")
	_blow(_other, 3)
	check_eq(_said(), ["22", "3"], "another foe in the same place: its own")
	_later(Config.NUMBER_STAYS_MS)
	check_eq(_said(), ["3"], "then it goes")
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
	_later(100)
	var both: Array[Feel.Number] = _numbers()
	check(_covered() == 0 and both[0].position.y < both[1].position.y and both[1].pushed == 0.0, "the one before goes up a line, the new one starts over the head")
	_clear()
	_blow(_other, 7, AT + Vector2(0, 4))
	_blow(_foe, 9, AT)
	_later(100)
	both = _numbers()
	check(_covered() == 0 and both[1].position.y < both[0].position.y and both[0].pushed == 0.0, "of two foes hit at once the one behind has the upper number")
	_clear()
	_blow(_foe, 7, AT)
	_later(250)
	_blow(_other, 9, AT - Vector2(0, 10))
	for i: int in 4:
		_later(100)
		check(_covered() == 0 and _numbers()[-1].pushed == 0.0, "the foe behind is hit 250 ms after the one before it: apart after %d ms, the new one over its head" % (100 * (i + 1)))
	_clear()


func _check_crowd() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var most: int = 0
	var on: int = 0
	for i: int in 60:
		var who: Node2D = add_node(Node2D.new()) as Node2D
		_blow(who, rng.randi_range(1, 130), AT + Vector2(rng.randi_range(-40, 40), rng.randi_range(-30, 30)))
		who.get_parent().remove_child(who)
		who.free()
		if i % 3 == 2:
			_later(120)
			most = maxi(most, _numbers().size())
			on += _covered()
	check(most >= 15 and on == 0, "a crowd with %d numbers at once: %d pairs drawn on each other" % [most, on])
	_clear()


## The spark of full size on a foe is the hollow one: from its second frame on nothing is drawn within 3 px of its middle.
func _check_sparks() -> void:
	_blow(_foe, 9)
	var spark: Feel.Spark = _feel.get_child(0) as Feel.Spark
	var src: String = ProjectSettings.globalize_path("res://").path_join("../assets/concept/03-pixel/fable-hit-star/hit_star_f01.png")
	if check(spark != null and spark.texture == Feel.STAR and spark.texture.get_size() == Feel.SPARK.get_size(), "a foe that is struck: the star, on the other's grid"):
		check_eq(FileAccess.get_md5(spark.texture.resource_path), FileAccess.get_md5(src), "a byte copy of fable-hit-star")
		var cell: Vector2i = Vector2i(spark.texture.get_size()) / Feel.SPARK_GRID
		var picture: Image = spark.texture.get_image()
		for frame: int in range(1, Feel.SPARK_FRAMES):
			var at: Vector2i = Vector2i(frame % Feel.SPARK_GRID.x, frame / Feel.SPARK_GRID.x) * cell + Vector2i(Feel.SPARK_ORIGIN)
			check(picture.get_region(Rect2i(at - Vector2i(3, 3), Vector2i(7, 7))).is_invisible(), "frame %d: its middle is empty" % frame)
	_clear()


## A heretic's number starts just over what is over its head: its own bar, however tall its kind stands, or the marks and the name over that.
func _check_heads() -> void:
	for kind: StringName in Heretic.STAND_TOPS:
		for crowned: bool in [false, true] as Array[bool]:
			var h: HereticSim = HereticSim.new()
			h.kind = kind
			h.hp = h.max_hp()
			h.pos = AT
			var view: Heretic = add_node(Heretic.new()) as Heretic
			if crowned:
				h.slow_ticks = 60
				h.slow_pct = 50
			view.show_sim(h)
			var top: float = view.bar.position.y - 2.0
			if crowned:
				view.show_trick("x", true)
				top = view.trick_name.position.y + HeadName.TOP_Y
				check(not view.marks.shown.is_empty() and top < view.bar.position.y - UiText.LINE - EffectMarks.FABLE_SIZE, "setup: %s has a mark and a name over its bar" % kind)
			h.hp -= 5
			_feel._frame = -1
			view.show_sim(h)
			var over: float = view.position.y + top - _numbers()[0].start.y if _numbers().size() == 1 else INF
			check(over == Feel.OVER_HEAD_PX, "%s%s: its number starts %.0f px over it" % [kind, " with a mark and a name" if crowned else "", over])
			view.get_parent().remove_child(view)
			view.free()
			_clear()
