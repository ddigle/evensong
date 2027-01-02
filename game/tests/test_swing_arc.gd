extends "res://tests/base_test.gd"
## The band a tall figure's blow leaves in the air (SwingArc): when it is seen and when not, that it goes as his picture's blow does, down, round him or out,
## comes to where the tool's end belongs, is never a thread, and lies wholly on his card.

const C := preload("res://tests/test_combat.gd")
const TALL := preload("res://tests/test_tall.gd")
const HERE: Vector2i = Vector2i(10, 10)
const ANIMS: Dictionary[StringName, int] = {&"sword": RigData.Anim.SWORD, &"sickle": RigData.Anim.SICKLE, &"pickaxe": RigData.Anim.PICKAXE}
const ENDS: Dictionary[StringName, float] = {&"sword": 80.0, &"sickle": 64.0, &"pickaxe": 64.0, Skills.CRUSHING_BLOW: 88.0, Skills.HEAVY_STRIKE: 72.0}  # dots: docs/design/combat-motion.md §8
## Dots: how near the band passes by where his picture has the tool's end as it lands (SwingArc.TIPS), a cut's or a level blow's, which end there, and another's;
## and how wide it is at the least, seen from above as it is.
const ENDS_BY: float = 6.0
const NEAR: float = 20.0
const WIDE: float = 5.0
const AWAY: Array[int] = [Aim.Sector.NORTH_WEST, Aim.Sector.NORTH, Aim.Sector.NORTH_EAST]
const WHOSE: Dictionary[StringName, String] = {&"sword": "paladin", &"sickle": "herbalist", &"pickaxe": "miner"}


func run() -> Array[String]:
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = {}
	for class_id: String in Config.CLASSES:
		TallSheet._known[Thief.look(class_id)] = TALL.whole()
	_check_shape()
	_check_when()
	_check_friend()
	_check_turns()
	TallSheet._known = kept
	return failures


## All of it, each blow in every way: on the card, no farther than its end belongs, by where his picture has it, and ahead of him.
func _check_shape() -> void:
	var foot: Vector2 = Vector2(Cards3D.SMALL_FOOT) * MapCam.DOTS_PX
	var card: Rect2 = Rect2(-foot, Vector2(Cards3D.TALL))
	for with: StringName in ENDS:
		for does: StringName in SwingArc.TIPS[with] if SwingArc.TIPS.has(with) else {SwingArc.FALL if with == Skills.HEAVY_STRIKE else SwingArc.CUT: 0}:
			for way: int in 8:
				var what: String = "%s, %s, way %d: " % [with, does, way]
				var middle: Array[Vector2] = []
				var far: float = 0.0
				var tip: Vector2 = SwingArc.tip_of(with, does, way) * Vector2(1.0, -1.0)
				var off: float = 1000.0
				for n: int in SwingArc.STEPS.size():
					var new: PackedVector2Array = SwingArc.band(with, does, way, n, 0)
					var all: PackedVector2Array = new + SwingArc.band(with, does, way, n, 1)
					check(new.is_empty() == (n + 1 == SwingArc.STEPS.size()) and not all.is_empty(), what + "the last of it is all in the paler tone")
					var sum: Vector2 = Vector2.ZERO
					var wide: float = 0.0
					for i: int in range(0, all.size(), 2):
						var next: Vector2 = all[i + 2] if i + 2 < all.size() else all[i - 2]
						wide = maxf(wide, absf((all[i + 1] - all[i]).dot((next - all[i]).normalized().orthogonal())))
					check(wide >= (WIDE if n == 0 else 1.0) * (0.8 if does == SwingArc.THRUST else 1.0), what + "step %d: seen from its flat side (%.1f dots)" % [n, wide])
					for at: Vector2 in all:
						if not (at.is_finite() and card.has_point(at)):
							check(false, what + "step %d: off his card (%s)" % [n, at])
							break
						sum += at / all.size()
						far = maxf(far, (at + Vector2(0.0, SwingArc.CHEST)).length())
					middle.append(sum)
					for at: Vector2 in new:
						off = minf(off, at.distance_to(tip))
				check(off < (ENDS_BY if does in [SwingArc.CUT, SwingArc.SIDE] else NEAR), what + "by where his picture has its end as it lands (%.0f dots off)" % off)
				_check_goes(with, does, way, middle, far, what)
	var pale: Array[Color] = SwingArc.TONES + SwingArc.SILVER
	check(pale.all(func(c: Color) -> bool: return c.a == 1.0 and c.s < 0.15), "whole dots, and no colour of anything else's (TalentLight)")
	for with: StringName in ANIMS:
		for tier: int in 4:
			var plain: Array[Color] = SwingArc.SILVER if tier >= SwingArc.SILVER_TIER else SwingArc.TONES
			check_eq(SwingArc.tones_of(with, tier, &""), SwingArc.THIRD if tier == SwingArc.THIRD_TIER else plain, "%s: with no element none of this" % with)
			for element: StringName in Element.ALL:
				var tones: Array[Color] = SwingArc.tones_of(with, tier, element)
				var what: String = "%s, tier %d, %s: " % [with, tier, element]
				check(tones.size() == 2 and tones[0] == plain[0], what + "its newer half as ever")
				check(tones[1].a == 1.0 and tones[1].s > 0.25, what + "its going half in colour (%.2f)" % tones[1].s)
				for sign: Color in [BossFightView.SCARLET, SwingArc.GOLD[1], plain[1]] as Array[Color]:
					check(_apart(tones[1], sign) > 0.2, what + "and not that of a foe's warning, of the crushing blow or of none (%.2f)" % _apart(tones[1], sign))
				check(_apart(tones[1], SwingArc.THIRD[1]) > 0.2, what + "nor the third metal's (%.2f)" % _apart(tones[1], SwingArc.THIRD[1]))
	for sign: Color in [BossFightView.SCARLET, BossFightView.ORANGE, SwingArc.GOLD[1], SwingArc.TONES[1], SwingArc.SILVER[1]] as Array[Color]:
		check(_apart(SwingArc.THIRD[1], sign) > 0.3, "the third metal's is none of these (%.2f)" % _apart(SwingArc.THIRD[1], sign))
	for skill: StringName in SwingArc.LENT:
		check_eq(SwingArc.tones_of(skill, 1, Element.FIRE), SwingArc.tones_of(skill, 3, &""), "%s: its own, whatever the weapon" % skill)
	check(SwingArc.SILVER[0].v > SwingArc.TONES[0].v and SwingArc.SILVER[1].v > SwingArc.TONES[1].v, "silver is brighter")


static func _apart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## Which way it goes: `middle`, of each step in the picture.
func _check_goes(with: StringName, does: StringName, way: int, middle: Array[Vector2], far: float, what: String) -> void:
	var ahead: Vector2 = Vector2.from_angle(way * PI / 4.0)
	match does:
		SwingArc.FALL:
			check(middle[2].y > middle[0].y + 8.0, what + "it comes down (%s)" % [middle])
			if way != Aim.Sector.NORTH:  # from behind most of its way is folded up, and what is seen of it is a leaf
				_check_no_wedge(with, way, what)
			if absf(ahead.x) > 0.1:
				check(middle[2].x * ahead.x > middle[0].x * ahead.x and middle[2].x * ahead.x > 30.0, what + "before him (%s)" % [middle])
		SwingArc.CUT:
			check(_reaches(with, far), what + "to where its end belongs (%.1f dots)" % far)
			check(middle[0].y < middle[1].y and middle[1].y < middle[2].y, what + "it comes down (%s)" % [middle])
			var right: Vector2 = ahead.orthogonal() * -1.0  # ● 2027-01-01: from over the right down to the left, his own
			var from: Vector3 = SwingArc.round_at(does, way, SwingArc.CUTS.x)
			var end: Vector3 = SwingArc.end_of(with, does, way)
			check(Vector2(from.x, from.y).dot(right) > 0.4 and from.z > 0.8, what + "from over his right shoulder (%s)" % from)
			check(end.z < 0.0 and Vector2(end.x, end.y).dot(right) < Vector2(from.x, from.y).dot(right), what + "down, and to his left of there (%s)" % end)
			if way in [Aim.Sector.SOUTH, Aim.Sector.NORTH]:
				check((middle[2].x - middle[0].x) * right.x < -15.0, what + "which is seen from before him and from behind (%s)" % [middle])
			else:
				var before: Array[Vector2] = middle.slice(0, 1) if way % 2 == 1 else middle  # aslant from the eye or to it, it may go on across him to his left
				check(before.all(func(m: Vector2) -> bool: return m.x * ahead.x > 0.0), what + "before him (%s)" % [middle])
		SwingArc.SIDE:
			check(_reaches(with, far), what + "to where its end belongs (%.1f dots)" % far)
			var turned: Array[float] = []
			for m: Vector2 in middle:
				turned.append(rad_to_deg(ahead.angle_to(Vector2(m.x, (m.y + SwingArc.CHEST) / MapCam.MA.sine))))
			check(turned[0] < turned[1] and turned[1] < turned[2], what + "from his left to his right (%s)" % [turned])
			var end: Vector3 = SwingArc.end_of(with, does, way)
			check(Vector2(end.x, end.y).dot(-ahead.orthogonal()) > 0.2 and absf(end.z) < 0.6, what + "on his right, it may be well round behind him, about level (%s)" % end)
		SwingArc.THRUST:
			check(middle.all(func(m: Vector2) -> bool: return (m + Vector2(0.0, SwingArc.CHEST)).dot(Vector2(ahead.x, ahead.y * MapCam.MA.sine)) > 10.0), what + "before him (%s)" % [middle])
			check((middle[2] - middle[0]).dot(Vector2(ahead.x, ahead.y * MapCam.MA.sine)) > 0.0, what + "and goes out from him (%s)" % [middle])


## What falls is a crescent: its new band is long for how thick it is, and its outer edge bends out from the line between its ends.
func _check_no_wedge(with: StringName, way: int, what: String) -> void:
	var all: PackedVector2Array = SwingArc.band(with, SwingArc.FALL, way, 0, 1) + SwingArc.band(with, SwingArc.FALL, way, 0, 0)
	var long: float = 0.0
	var wide: float = 0.0
	var bends: float = 0.0
	for i: int in range(0, all.size() - 2, 2):
		long += all[i].distance_to(all[i + 2])
		wide = maxf(wide, all[i].distance_to(all[i + 1]))
		bends = maxf(bends, absf((all[i] - all[0]).cross((all[-2] - all[0]).normalized())))
	check(long > wide * 6.0, what + "a crescent, no wedge (%.0f long, %.0f wide)" % [long, wide])
	check(bends > 8.0, what + "bent (%.0f dots)" % bends)


## Whether a band that comes `far` from his chest in the picture comes as far as its tool's end belongs: seen a little longer than it is where it leans to the eye.
func _reaches(with: StringName, far: float) -> bool:
	return far > ENDS[with] * 0.9 and far <= ENDS[with] * Vector2(1.0, MapCam.MA.sine).length() + 0.5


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
			check_eq([p.swing_arc.side, p.swing_arc.show_behind_parent], [way, way in AWAY],
				"%s, way %d: behind him where he strikes away from the eye" % [with, way])
		for tier: int in 4:
			var id: StringName = with if tier == 0 else StringName("%s_t%d" % [with, tier])
			_begin(p, id)
			p.action_tick = land
			p._sync_view()
			check(p.swing_arc.visible and p.swing_arc._tier == tier, "%s: the tones of its metal" % id)
		_begin(p, StringName(String(with) + "_t1_ice"))
		p.action_tick = land
		p._sync_view()
		check_eq([p.swing_arc.visible, p.swing_arc.weapon, p.swing_arc._element], [true, with, Element.ICE], "%s: with the ice that is on it" % with)
		p.character.be_tall(false)
		_begin(p, with)
		check_eq(_seen(p), [] as Array[int], "%s: the small body has its own" % with)
		_end(p)
	var q: Player = _hand(&"sword")
	for row: Array in [[&"torch", &"", "no weapon"], [&"", &"", "nothing in his hand"]]:
		var item: StringName = row[0]
		var skill: StringName = row[1]
		_begin(q, item, skill)
		check_eq(_seen(q), [] as Array[int], "%s: none" % row[2])
	_end(q)
	_check_lent()
	_check_whoever()


## A skill that is done as a cut or with a pickaxe's blow leaves a band of its own, and then the strip's blade is not seen (its star is); a sweep and a small body have
## the strip. A friend's the same.
func _check_lent() -> void:
	var view: CombatView = CombatView.new()
	add_node(view)
	var holder: Node2D = Node2D.new()
	add_node(holder)
	var ents: Node2D = Node2D.new()
	holder.add_child(ents)
	var a: Arena = Arena.new()
	a.setup(C.open_world(Vector2i(30, 20)), 1)
	view.setup(a, ents)
	var none: Array[Player] = []
	var kinds: Dictionary[StringName, int] = {Skills.CRUSHING_BLOW: Arena.BurstKind.CRUSH, Skills.HEAVY_STRIKE: Arena.BurstKind.HEAVY, Skills.SWEEP: Arena.BurstKind.SWEEP}
	for with: StringName in ANIMS:
		var p: Player = _hand(with)
		for slot: int in SkillState.SLOT_COUNT:
			var id: StringName = Skills.kit_skill(p.class_id(), slot)
			if id.is_empty() or Skills.anim(id) != ANIMS[with]:
				continue
			var leaves: StringName = {&"sword": Skills.CRUSHING_BLOW, &"pickaxe": Skills.HEAVY_STRIKE}.get(with, &"")
			for tall: bool in [true, false] as Array[bool]:
				for friend: bool in [false, true] as Array[bool]:
					var what: String = "%s, tall %s, a friend's %s: " % [id, tall, friend]
					p.character.be_tall(tall)
					_begin(p, id, id)
					p.held_from_state = friend
					p.shown_casts = friend
					if friend:
						p._shown_item = with
						p.action_item = &""
						p.action_skill = &""
					var land: int = Skills.impact_tick(id)
					p.action_anim = ANIMS[with]
					p.action_tick = land
					p._sync_view()
					var bands: bool = tall and not leaves.is_empty()
					check_eq([p.swing_arc.visible, p.swing_arc.weapon], [bands, leaves if bands else &""], what + "its band")
					if kinds.has(id):
						var b: Arena.Burst = a.add_burst(kinds[id], p.position, Skills.num_f(id, "reach_px"), 0, p.get_instance_id())
						view.sync(none)
						var strip: Sprite2D = view.bursts[b.id].get_node(^"Sprite") as Sprite2D
						check_eq(strip.visible, not bands, what + "or the strip's blade")
						p.action_anim = -1
						p._sync_view()
						b.age = Config.SKILL_BURST_TICKS / 2
						view.sync(none)
						check_eq(strip.visible, not bands or id == Skills.HEAVY_STRIKE, what + "and what comes after the blade")
		_end(p)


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
	check_eq(p.swing_arc._element, &"", "with nothing on it")
	_begin(p, &"sickle")
	p.action_item = &""
	p._shown_item = &"sickle_t2_fire"
	check(not _seen(p).is_empty() and p.swing_arc._element == Element.FIRE and p.swing_arc._tier == 2, "a friend's with fire on it: what it is is told already")
	_begin(p, &"sickle")
	p.action_item = &""
	p.shown_casts = true
	check_eq(_seen(p), [] as Array[int], "a friend's skill: none")
	_end(p)
	var q: Player = _hand(&"sword")
	q.held_from_state = true
	q._shown_item = &"sword"
	q.action_item = &""
	q.shown_casts = true
	check(not _seen(q).is_empty() and q.swing_arc.visible == false, "a friend's crushing blow: seen")
	_begin(q, &"sword")
	q.action_item = &""
	q.shown_casts = true
	q.action_tick = q._seen_to_land()
	q._sync_view()
	check_eq(q.swing_arc.weapon, Skills.CRUSHING_BLOW, "a friend's crushing blow: its own band, which skill it is not told")
	_end(q)


## Blow after blow it is the one his pictures show (Strokes), and a cut where they have but that.
func _check_turns() -> void:
	var known: Dictionary[String, TallSheet] = TallSheet._known
	var all: Array[StringName] = [SwingArc.SIDE, SwingArc.THRUST]
	for row: Array in [[&"sword", 2, [&"cut", &"side", &"thrust", &"cut"]], [&"sword", 1, [&"cut", &"side", &"cut", &"cut"]], [&"sword", 0, [&"cut", &"cut", &"cut", &"cut"]],
			[&"sickle", 2, [&"side", &"cut", &"side", &"cut"]], [&"sickle", 0, [&"cut", &"cut", &"cut", &"cut"]], [&"pickaxe", 2, [&"fall", &"fall", &"fall", &"fall"]]]:
		var with: StringName = row[0]
		var has: int = row[1]
		var goes: Array = row[2]
		var moves: Dictionary[String, Array] = {"idle": [2, 24.0, 0.0], "run": [8, 0.0, 160.0], String(with): [8, 0.0, 0.0]}
		for more: StringName in all.slice(0, has):
			moves[String(more)] = [8, 0.0, 0.0]
		TallSheet._known = {Thief.look(WHOSE[with]): TALL.sheet(moves)}
		var p: Player = _hand(with)
		var seen: Array[StringName] = []
		for n: int in 4:
			for t: int in Player.action_ticks(ANIMS[with]):
				p.action_anim = ANIMS[with]
				p.action_tick = t
				p._sync_view()
				if t == Player.impact_tick_of(with, p.action_anim):
					check(p.swing_arc.visible, "%s, blow %d: seen" % [with, n])
					seen.append(p.swing_arc.blow)
			p.action_anim = -1
			p._sync_view()
		check_eq(seen, Array(goes, TYPE_STRING_NAME, &"", null), "%s, whose sheet has %d more" % [with, has])
		_end(p)
	TallSheet._known = known
