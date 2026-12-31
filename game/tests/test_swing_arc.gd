extends "res://tests/base_test.gd"
## The band a tall figure's blow leaves in the air (SwingArc): when it is seen and when not, that it goes the way he strikes from the hand he strikes with to the
## other side, comes to where the tool's end belongs, is never a thread, and lies wholly on his card.

const C := preload("res://tests/test_combat.gd")
const TALL := preload("res://tests/test_tall.gd")
const HERE: Vector2i = Vector2i(10, 10)
const ANIMS: Dictionary[StringName, int] = {&"sword": RigData.Anim.SWORD, &"sickle": RigData.Anim.SICKLE, &"pickaxe": RigData.Anim.PICKAXE}
const ENDS: Dictionary[StringName, float] = {&"sword": 80.0, &"sickle": 64.0}  # dots: docs/design/combat-motion.md §8
## Where his pictures have the tool's end as the blow lands (dots from his feet, up), by the way he looks: measured, like ENDS a thing the band is made to fit.
const ENDS_AT: Dictionary[StringName, Array] = {
	&"sword": [Vector2(73, 56), Vector2(55, 2), Vector2(50, 2), Vector2(-55, -4), Vector2(-78, 29), Vector2(-59, 60), Vector2(14, 100), Vector2(57, 91)],
	&"sickle": [Vector2(59, 53), Vector2(51, 18), Vector2(-24, 19), Vector2(-37, 9), Vector2(-52, 35), Vector2(-58, 65), Vector2(-15, 97), Vector2(44, 68)],
	&"pickaxe": [Vector2(53, 4), Vector2(50, 3), Vector2(-1, -20), Vector2(-39, -1), Vector2(-54, 11), Vector2(-44, 15), Vector2(-1, 72), Vector2(48, 13)],
}
## Dots: how near the band passes by it (farthest: the sword down to his left, 16), and how wide it is at the least.
const NEAR: float = 20.0
const WIDE: float = 5.0
const WHOSE: Dictionary[StringName, String] = {&"sword": "paladin", &"sickle": "herbalist", &"pickaxe": "miner"}


func run() -> Array[String]:
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = {}
	for class_id: String in Config.CLASSES:
		TallSheet._known[Thief.look(class_id)] = TALL.whole()
	_check_shape()
	_check_when()
	_check_friend()
	for turns: int in [0, 1]:
		_check_skill(turns)
	TallSheet._known = kept
	return failures


## All of it in every way: on the card, no farther than its end belongs and about there, and ahead of him.
func _check_shape() -> void:
	var foot: Vector2 = Vector2(Cards3D.SMALL_FOOT) * MapCam.DOTS_PX
	var card: Rect2 = Rect2(-foot, Vector2(Cards3D.TALL))
	for with: StringName in ANIMS:
		for way: int in 8:
			var left: bool = way in SwingArc.LEFT[with]
			var ahead: Vector2 = Vector2.from_angle(way * PI / 4.0)
			var middle: Array[Vector2] = []
			var far: float = 0.0
			for n: int in SwingArc.STEPS.size():
				var all: PackedVector2Array = SwingArc.band(with, way, left, n, 0) + SwingArc.band(with, way, left, n, 1)
				var sum: Vector2 = Vector2.ZERO
				if n == 0:
					var wide: float = 0.0
					for i: int in range(0, all.size(), 2):
						var next: Vector2 = all[i + 2] if i + 2 < all.size() else all[i - 2]
						wide = maxf(wide, absf((all[i + 1] - all[i]).dot((next - all[i]).normalized().orthogonal())))
					check(wide >= WIDE, "%s, way %d: seen from its flat side (%.1f dots)" % [with, way, wide])
				for at: Vector2 in all:
					if not (at.is_finite() and card.has_point(at)):
						check(false, "%s, way %d, step %d: off his card (%s)" % [with, way, n, at])
						break
					sum += at / all.size()
					if with != &"pickaxe":
						far = maxf(far, _on_ground(at, with, way, left).length())
				middle.append(sum)
			var lands: Vector2 = ENDS_AT[with][way]
			var off: float = 1000.0
			for n: int in 2:
				for at: Vector2 in SwingArc.band(with, way, left, n, 0):
					off = minf(off, at.distance_to(Vector2(lands.x, -lands.y)))
			check(off < NEAR, "%s, way %d: by where his picture has its end as it lands (%.0f dots off)" % [with, way, off])
			if with == &"pickaxe":
				check(middle[2].y > middle[0].y + 8.0, "%s, way %d: it comes down (%s)" % [with, way, middle])
				if absf(ahead.x) > 0.1:
					check(middle[2].x * ahead.x > middle[0].x * ahead.x and middle[2].x * ahead.x > 30.0, "%s, way %d: before him (%s)" % [with, way, middle])
				continue
			check(absf(far - ENDS[with]) < 0.5, "%s, way %d: to where its end belongs (%.1f dots)" % [with, way, far])
			var ground: Array[Vector2] = []
			for m: Vector2 in middle:
				ground.append(_on_ground(m, with, way, left))
			check(ground.all(func(g: Vector2) -> bool: return g.dot(ahead) > 0.0), "%s, way %d: before him (%s)" % [with, way, ground])
			# from above, y down: clockwise goes from his left to his right
			check((ahead.angle_to(ground[2]) > ahead.angle_to(ground[0])) == left, "%s, way %d: from the %s hand's side to the other" % [with, way, "left" if left else "right"])
	check(SwingArc.band(&"sword", 0, false, 2, 0).is_empty() and not SwingArc.band(&"sword", 0, false, 2, 1).is_empty(), "the last of it is all in the paler tone")
	var pale: Array[Color] = SwingArc.TONES + SwingArc.SILVER
	check(pale.all(func(c: Color) -> bool: return c.a == 1.0 and c.s < 0.15), "whole dots, and no colour of anything else's (TalentLight)")
	check(SwingArc.SILVER[0].v > SwingArc.TONES[0].v and SwingArc.SILVER[1].v > SwingArc.TONES[1].v, "silver is brighter")


## Where a point of the band is over the ground, laid level again: on the way it leans, from what is seen of it.
static func _on_ground(at: Vector2, with: StringName, way: int, left: bool) -> Vector2:
	var leans: float = SwingArc.LEAN[with][way]
	var high: float = SwingArc.HIGH[with][way]
	var side: Vector2 = Vector2(0.0, -1.0 if left else 1.0).rotated(way * PI / 4.0)
	var ahead: Vector2 = Vector2.from_angle(way * PI / 4.0)
	var up: Vector2 = Vector2(0.0, -sin(deg_to_rad(leans)))
	var seen: Transform2D = Transform2D(Vector2(ahead.x, ahead.y * MapCam.MA.sine), Vector2(side.x, side.y * MapCam.MA.sine) * cos(deg_to_rad(leans)) + up,
		Vector2(0.0, -high))
	var on: Vector2 = seen.affine_inverse() * at
	return ahead * on.x + side * on.y


func _hand(with: StringName, tall: bool = true, class_id: String = "") -> Player:
	var p: Player = Player.new()
	p.local_input = false
	p.setup(C.open_world(Vector2i(30, 20)), WHOSE[with] if class_id.is_empty() else class_id, C.feet(HERE))
	add_node(p)
	p.character.be_tall(tall)
	_begin(p, with)
	return p


func _begin(p: Player, with: StringName, skill: StringName = &"") -> void:
	p.action_item = with
	p.action_skill = skill
	p.action_anim = ANIMS[Gear.base(Element.plain(with))] if ANIMS.has(Gear.base(Element.plain(with))) else RigData.Anim.SWORD
	p.action_tick = 0
	p.action_aim = Combat.aim_code(Vector2.RIGHT)
	p.facing = RigData.Dir.EAST


func _end(p: Player) -> void:
	p.get_parent().remove_child(p)
	p.free()


## The ticks of his blow at which it is seen (all of its action, one look a tick).
func _seen(p: Player) -> Array[int]:
	var out: Array[int] = []
	for t: int in Player.action_ticks(p.action_anim):
		p.action_tick = t
		p._sync_view()
		if p.swing_arc.visible:
			out.append(t)
	p.action_anim = -1
	p._sync_view()
	check(not p.swing_arc.visible, "the blow is over: gone")
	return out


func _check_when() -> void:
	var lasts: int = SwingArc.STEP_TICKS * SwingArc.STEPS.size()
	for with: StringName in ANIMS:
		var p: Player = _hand(with)
		if not check(p.character.tall != null, "setup: a tall one"):
			_end(p)
			return
		var land: int = Player.impact_tick_of(with, p.action_anim)
		check_eq(_seen(p), range(land, land + lasts), "%s: from the tick it lands on" % with)
		_begin(p, with)
		p.action_tick = land
		p.vitals.hurt_ticks = 5
		p._sync_view()
		check(not p.swing_arc.visible, "%s: struck down with it: gone" % with)
		p.vitals.hurt_ticks = 0
		p.character.side = Aim.Sector.EAST
		p._sync_view()
		check(p.swing_arc.visible and p.swing_arc.step == 0 and not p.swing_arc.show_behind_parent, "%s: again, and before him" % with)
		for way: int in 8:
			p.character.side = way
			p.swing_arc.follow(p)
			check_eq([p.swing_arc.side, p.swing_arc.show_behind_parent], [way, way in [Aim.Sector.NORTH_WEST, Aim.Sector.NORTH, Aim.Sector.NORTH_EAST]],
				"%s, way %d: behind him where he strikes away from the eye" % [with, way])
		var tier: StringName = StringName(String(with) + "_t2")
		for id: StringName in [with, tier] as Array[StringName]:
			_begin(p, id)
			p.action_tick = land
			p._sync_view()
			check(p.swing_arc.visible and p.swing_arc._bright == (id == tier), "%s: silver's own tones" % id)
		p.character.be_tall(false)
		_begin(p, with)
		check_eq(_seen(p), [] as Array[int], "%s: the small body has its own" % with)
		_end(p)
	var q: Player = _hand(&"sword")
	for row: Array in [[&"sword", &"crushing_blow", "a skill that shows its own blade"], [&"torch", &"", "no weapon"], [&"", &"", "nothing in his hand"]]:
		var item: StringName = row[0]
		var skill: StringName = row[1]
		_begin(q, item, skill)
		check_eq(_seen(q), [] as Array[int], "%s: none" % row[2])
	_end(q)
	_check_whoever()


## How one strikes is his weapon's, not his class's: whoever has it in his hand leaves its band, by his pictures of that blow or with none of any. Where another
## tool's stand in for it (TallActs.SHOWN) the band would not go where that goes: none.
func _check_whoever() -> void:
	var known: Dictionary[String, TallSheet] = TallSheet._known
	for class_id: String in Config.CLASSES:
		for with: StringName in ANIMS:
			for drawn: StringName in [&"", with, &"axe"] as Array[StringName]:
				var moves: Dictionary[String, Array] = {"idle": [2, 24.0, 0.0], "run": [8, 0.0, 160.0]}
				if not drawn.is_empty():
					moves[String(drawn)] = [8, 0.0, 0.0]
				TallSheet._known = {Thief.look(class_id): TALL.sheet(moves)}
				var p: Player = _hand(with, true, class_id)
				var land: int = Player.impact_tick_of(with, p.action_anim)
				check_eq(_seen(p), [] as Array[int] if drawn == &"axe" else range(land, land + SwingArc.STEP_TICKS * SwingArc.STEPS.size()),
					"%s with a %s, drawn striking with '%s'" % [class_id, with, drawn])
				_end(p)
	TallSheet._known = known


## A friend's, of whom a state tells: what he holds and what he does, never where he aims.
func _check_friend() -> void:
	var p: Player = _hand(&"sickle")
	p.held_from_state = true
	p._shown_item = &"sickle_t1"
	p.action_item = &""
	var land: int = Player.impact_tick_of(&"sickle", p.action_anim)
	var seen: Array[int] = _seen(p)
	check(seen.size() == SwingArc.STEP_TICKS * SwingArc.STEPS.size() and seen[0] == land, "a friend's blow: seen too (%s)" % [seen])
	_begin(p, &"sickle")
	p.action_item = &""
	p.shown_casts = true
	check_eq(_seen(p), [] as Array[int], "a friend's skill: none")
	_end(p)


## The blade of a skill (its strip is drawn going from his left to his right) goes from the hand his tall figure strikes with; a small figure's is as drawn.
func _check_skill(turns: int) -> void:
	var was: MapCam = MapCam.now
	MapCam.now = MapCam.new(30.0, 28.0, 1.0, 1.0, 0.6, MapCam.SHARE).turned_by(turns)
	var a: Arena = Arena.new()
	a.setup(C.open_world(Vector2i(40, 40)), 1)
	a.spawning = false
	var all: Node2D = add_node(Node2D.new()) as Node2D
	var world: Node2D = Node2D.new()
	all.add_child(world)
	var v: CombatView = CombatView.new()
	world.add_child(v)
	v.setup(a, world)
	for row: Array in [[&"sword", Arena.BurstKind.CRUSH, true], [&"sickle", Arena.BurstKind.SWEEP, true], [&"sword", Arena.BurstKind.CRUSH, false],
			[&"sickle", Arena.BurstKind.SWEEP, false], [&"pickaxe", Arena.BurstKind.HEAVY, true]]:
		var with: StringName = row[0]
		var kind: int = row[1]
		var tall: bool = row[2]
		var p: Player = _hand(with, tall)
		for way: int in 8:
			var to: Vector2 = Vector2.from_angle(way * PI / 4.0)  # in the picture
			a.bursts.clear()
			a.show_arc(kind, p, Combat.aim_code(MapCam.now.on_map(to)), 26.0, 120.0)
			v.sync()
			var sp: Sprite2D = v.bursts[a.bursts[0].id].get_node(^"Sprite") as Sprite2D
			var right: bool = with == &"sword" and way != Aim.Sector.NORTH_EAST or with == &"sickle" and way in [Aim.Sector.SOUTH_EAST, Aim.Sector.WEST, Aim.Sector.NORTH_WEST]
			check_eq(sp.flip_v, tall and right, "%d turns, %s, tall %s, looking %d: from his right" % [turns, with, tall, way])
		_end(p)
	all.get_parent().remove_child(all)
	all.free()
	MapCam.now = was
