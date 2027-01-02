extends "res://tests/test_tall.gd"
## ● R131: the leader and the saint by a figure of their own in the turned look (TallBoss), before there is one: by sheets of plain colours, as in test_tall.
##   form     what a boss's sheet has to have, and the cell it goes into
##   blows    each picture of each attack is seen as long as docs/design/foes-bosses.md 5 has it, and lands on the rules' tick, whichever way he looks
##   ways     asleep, going, struck, stunned, dead; the light that is out while he sleeps
##   heights  the marks and the numbers over him, his arms up or not
##   lets go  the bolts and the clots leave him at his sheet's place, as the picture shows it; who stands behind him
##   clots    what the saint throws is flown by the 3D view in whole dots, no larger than he can lift
##   guest    a session's mirror shows the same picture on the same tick
##   card     his cell on the figures' board, taken and given back

const B := preload("res://tests/test_boss.gd")
const B2 := preload("res://tests/test_boss2.gd")
## His picture (dots), where it is in the cell, and the middle between his feet there.
const BIG: Vector2i = Vector2i(121, 180)
const BIG_AT: Vector2i = Vector2i(20, 40)
const BIG_FOOT: Vector2 = Vector2(80.5, 220.0)
## docs/design/foes-bosses.md 5: how long (ticks) each of the raised pictures is seen, the one that lands, and the one after it. The burn has the raised ones alone.
const SHOWN: Dictionary[String, Array] = {"cleave": [12, 9, 9], "volley": [14, 6, 6], "burn": [8], "scatter": [8, 6, 6], "cross": [16, 9, 9], "slam": [16, 12, 12]}
const MUZZLES: Array[Vector2] = [Vector2(120.5, 90.0), Vector2(84.5, 70.0), Vector2(60.5, 100.0), Vector2(110.5, 80.0), Vector2(100.5, 64.0), Vector2(40.5, 90.0),
	Vector2(50.5, 84.0), Vector2(58.5, 66.0)]
const WHOS: Array[StringName] = [BossSim.LEADER, BossSim.SAINT]


func run() -> Array[String]:
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	var steps: int = CombatView.steps
	var up_of: Callable = BossFightView.up_of
	TallSheet._known = _nobody()
	CombatView.steps = 1
	_check_form()
	MapCam.asked = true
	MapCam.use(MapCam.MA)
	_check_blows()
	_check_ways_of()
	_check_heights()
	_check_lets_go()
	_check_clots_fly()
	_check_unseen_hands()
	_check_fire()
	_check_gathers()
	_check_behind()
	_check_guest()
	BossFightView.up_of = up_of
	CombatView.steps = steps
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
	var kind_was: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	TallSheet._known = _nobody()
	await _check_card()
	Village.new_kind = kind_was
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
	TallSheet._known = kept
	return failures


static func _nobody() -> Dictionary[String, TallSheet]:
	var out: Dictionary[String, TallSheet] = none()
	for who: String in TallBoss.SHEETS.values():
		out[who] = null
	return out


## All a boss may have, every picture of it in a place of its own, and a small light in each that is out while he sleeps.
static func boss(who: StringName) -> Dictionary:
	var anims: Dictionary[String, Array] = {"idle": [4, 24.0, 0.0], "walk": [8, 0.0, 144.0], "stun": [6, 10.0, 0.0], "death": [8, 0.0, 0.0]}
	for a: int in BossSim.attacks_of(who):
		anims[BossSim.ATTACK_NAMES[a]] = [3 if a == BossSim.Attack.BURN else 5, 0.0, 0.0]
	var out: Dictionary = {"dots_per_tile": 64.0, "foot": [BIG_FOOT.x, BIG_FOOT.y], "top": float(BIG.y), "rows": 8.0, "layers": ["body", "glow:awake"], "anims": {}}
	var y: int = 0
	for m: String in anims:
		var frames: int = anims[m][0]
		var cells: Array = []
		var lit: Array = []
		for i: int in frames * 8:
			cells.append([0.0, float(y), float(BIG.x), float(BIG.y), float(BIG_AT.x), float(BIG_AT.y)])
			lit.append([40.0, float(y + 60), 20.0, 10.0, float(BIG_AT.x + 40), float(BIG_AT.y + 60)])
			y += BIG.y
		out["anims"][m] = {"frames": float(frames), "ticks": anims[m][1], "dots_per_cycle": anims[m][2], "cells": {"body": cells, "glow:awake": lit}}
		if BossSim.ATTACK_NAMES.has(m) and m != "burn":
			out["anims"][m]["lands"] = 3.0
		if m in ["volley", "scatter"]:
			out["anims"][m]["muzzle"] = MUZZLES.map(func(at: Vector2) -> Array: return [at.x, at.y])
	return out


static func made(of: Dictionary) -> TallSheet:
	var high: int = 0
	for m: String in of["anims"]:
		var cells: Array = of["anims"][m]["cells"]["body"]
		high += cells.size() * BIG.y
	var img: Image = Image.create_empty(BIG.x, high, false, Image.FORMAT_RGBA8)
	img.fill(Color.DARK_RED)
	return TallSheet.made(ImageTexture.create_from_image(img), of, "test")


static func _sim(who: StringName, state: int = BossSim.State.CHASE) -> BossSim:
	var b: BossSim = BossSim.new()
	b.id = who
	b.hp_max = 100
	b.hp = 100 if state != BossSim.State.DEAD else 0
	b.pos = Vector2(400, 400)
	b.state = state
	return b


## One with a figure, as the board would give it to him.
func _view(who: StringName) -> BossView:
	var v: BossView = add_node(SaintView.new() if who == BossSim.SAINT else BossView.new()) as BossView
	v.be_tall(true)
	return v


## The movement that is seen of him, and in it the row and the frame.
class Seen:
	extends RefCounted
	var move: StringName = &""
	var row: int = -1
	var frame: int = -1

	func _to_string() -> String:
		return "%s %d/%d" % [move, row, frame]


static func _seen_in(v: BossView) -> Seen:
	var out: Seen = Seen.new()
	for m: StringName in v.tall.sheet.moves:
		var move: TallSheet.Move = v.tall.sheet.moves[m]
		var i: int = move.src[TallSheet.BODY].find(v.tall.body().region_rect)
		if i >= 0:
			out.move = m
			out.row = i / move.frames
			out.frame = i % move.frames
	return out


func _check_form() -> void:
	check(TallSheet.in_large("boss_leader") and TallSheet.in_large("boss_saint") and TallSheet.in_large("cleric") and not TallSheet.in_large("foe_knife")
		and not TallSheet.in_large("merchant"), "the bosses are drawn in the classes' cell, not in the foes'")
	var of: Dictionary = boss(BossSim.LEADER)
	check(made(of) != null and TallSheet.made(made(of).texture, of, "test", true) != null, "setup: this one is no larger than a foe's")
	of["foot"] = [BIG_AT.x + 193.5, BIG_FOOT.y]
	check(made(of) == null, "one that goes farther than 192 dots to a side is none: it would be drawn on his neighbour's")
	for who: StringName in WHOS:
		var v: BossView = add_node(SaintView.new() if who == BossSim.SAINT else BossView.new()) as BossView
		var file: String = TallBoss.SHEETS[who]
		check(TallView.sheet_of(v) == null and TallView.of(v) == null, "%s: no sheet, his small body" % who)
		TallSheet._known[file] = made(boss(who))
		check(TallView.sheet_of(v) == TallSheet._known[file], "%s: one shows him" % who)
		for a: int in BossSim.attacks_of(who):
			var m: String = BossSim.ATTACK_NAMES[a]
			var less: Dictionary = boss(who)
			var anims: Dictionary = less["anims"]
			anims.erase(m)
			TallSheet._known[file] = made(less)
			check(TallView.sheet_of(v) == null, "%s: not one without '%s': nobody would see it coming" % [who, m])
			if m == "burn":
				continue
			for lands: Variant in [[], [3.0, 3.0, 0.0, 3.0, 3.0, 3.0, 3.0, 3.0]]:
				less = boss(who)
				less["anims"][m]["lands"] = lands
				TallSheet._known[file] = made(less)
				check(TallView.sheet_of(v) == null, "%s: nor one in which '%s' lands in %s" % [who, m, lands])
		TallSheet._known[file] = made(boss(who))
		v.queue_free()


func _check_blows() -> void:
	for who: StringName in WHOS:
		var v: BossView = _view(who)
		for a: int in BossSim.attacks_of(who):
			var m: String = BossSim.ATTACK_NAMES[a]
			var due: Array[int] = []
			for i: int in SHOWN[m].size():
				for n: int in 3 if i == 0 else 1:
					var long: int = SHOWN[m][i]
					for t: int in long:
						due.append(n if i == 0 else 2 + i)
			check_eq(due.size(), BossSim.attack_length(a), "%s: its pictures are as long as the attack" % m)
			for side: int in 8:
				var b: BossSim = _sim(who, BossSim.State.ATTACK)
				b.attack = a
				b.attack_dir = MapCam.now.on_map(Vector2.from_angle(side * PI / 4.0))
				b.facing = RigData.facing_toward(Vector2.ZERO, b.attack_dir)
				var seen: Array[int] = []
				var odd: int = 0
				for t: int in due.size():
					b.state_ticks = t
					v.show_sim(b)
					var now: Seen = _seen_in(v)
					seen.append(now.frame)
					odd += int(now.move != StringName(m) or now.row != TallSheet.ROWS_8[side])
				check_eq(seen, due, "%s to %d: each picture as long as it should be" % [m, side])
				check_eq(odd, 0, "%s to %d: its own pictures, of that way" % [m, side])
				check(not v.mirrored(), "and nothing of him is turned round")
				b.stun_ticks = 20
				v.show_sim(b)
				check_eq(_seen_in(v).move, TallFoe.STUN, "%s: a stun that breaks it is seen" % m)
		v.queue_free()


func _check_ways_of() -> void:
	for who: StringName in WHOS:
		var v: BossView = _view(who)
		check(not v.rig.visible and FootShade3D.body_of(v) == v.tall.body() and v.tall.body().is_visible_in_tree(), "%s: in the small one's place" % who)
		var light: Sprite2D = v.tall.parts[&"glow:awake"]
		var b: BossSim = _sim(who, BossSim.State.SLEEP)
		for t: int in 100:
			b.clock = t
			v.show_sim(b)
			if t % 24 == 0:
				check_eq(str(_seen_in(v)), "idle %d/%d" % [TallSheet.ROWS_8[Aim.Sector.NORTH if who == BossSim.LEADER else Aim.Sector.SOUTH], t / 24 % 4],
					"%s asleep: he breathes, %s" % [who, "his back to us" if who == BossSim.LEADER else "his face to us"])
				check(not light.visible, "and the light within him is out")
		b.state = BossSim.State.CHASE
		v.show_sim(b)
		check(light.visible and light.material == FixtureView.unshaded_material(), "%s awake: it is there, on the tick he wakes" % who)
		b.walking = true
		var steps: Array[int] = []
		for t: int in 120:
			b.pos += Vector2(38.0 / 60.0, 0.0)
			b.facing = RigData.Dir.EAST
			v.show_sim(b)
			steps.append(_seen_in(v).frame)
		check_eq([_seen_in(v).move, _seen_in(v).row], [TallSheet.WALK, TallSheet.ROWS_8[MapCam.now.side(Aim.Sector.EAST)]], "%s going east" % who)
		check(steps.count(3) >= 6 and steps.count(3) < 20 and steps.has(7), "by the way he goes, not by the clock (%s)" % [steps])
		b.walking = false
		b.flash_ticks = 4
		v.show_sim(b)
		check(_seen_in(v).move == TallSheet.IDLE and v.tall.modulate == Player.HIT_FLASH, "%s struck: he stands, and flashes" % who)
		b.flash_ticks = 0
		v._hitstop = 3
		v.show_sim(b)
		check(v.rig.position != Vector2.ZERO and v.tall.transform * (v.tall.body().position - Vector2(BIG_AT) + Vector2(80.0, 220.0)) == v.rig.position,
			"and shakes as far as the small one would (%s)" % v.rig.position)
		b.state = BossSim.State.DEAD
		b.hp = 0
		for t: int in [0, 5, 6, 20, 41, 42, 900] as Array[int]:
			b.state_ticks = t
			v.show_sim(b)
			check_eq([_seen_in(v).move, _seen_in(v).frame], [TallActs.DEATH, mini(t * 8 / 42, 7)], "%s dead for %d" % [who, t])
		v.be_tall(false)
		check(v.tall == null and v.rig.visible and v.body.is_visible_in_tree() and FootShade3D.body_of(v) == v.body, "%s: and his small body again" % who)
		v.queue_free()


## Over his head, and over his arms while they are up.
func _check_heights() -> void:
	var of: Dictionary = boss(BossSim.LEADER)
	of["top"] = 160.0
	for cell: Array in of["anims"]["cleave"]["cells"]["body"]:
		cell[5] = BIG_AT.y - 40.0  # 220 dots over his feet: 55 px
	TallSheet._known["boss_leader"] = made(of)
	var v: BossView = add_node(BossView.new()) as BossView
	var b: BossSim = _sim(BossSim.LEADER)
	v.show_sim(b)
	var bottom: Callable = func() -> float: return v.marks.position.y + EffectMarks.MARK_Y + EffectMarks.SIZE
	check_eq([v.head_up(), bottom.call(), v.middle_up()], [BossView.TALLEST_PX, float(-BossView.TALLEST_PX - BossView.MARKS_GAP), BossView.FEEL_BODY_UP], "the small one's marks where they were")
	v.be_tall(true)
	v.show_sim(b)
	check_eq([v.head_up(), bottom.call(), v.middle_up()], [40, -42.0, 20], "over the head of this one")
	b.state = BossSim.State.ATTACK
	b.attack = BossSim.Attack.CLEAVE
	var ups: Array[int] = []
	for t: int in BossSim.attack_length(b.attack):
		b.state_ticks = t
		v.show_sim(b)
		ups.append(v.head_up())
	check_eq([ups[0], ups[3], ups[7], ups[8], ups[-1]], [42, 48, 55, 55, 55], "up with his arms, %d px a tick (%s)" % [Heretic.LIFT_PX, ups])
	check_eq(bottom.call(), -57.0, "and the marks with them")
	b.state = BossSim.State.CHASE
	for t: int in 20:
		v.show_sim(b)
	check_eq(v.head_up(), 40, "and down again")
	v.queue_free()
	TallSheet._known["boss_leader"] = made(boss(BossSim.LEADER))


## Where in the picture (px) what is `high` px over the ground at `at` is seen.
static func _pic(at: Vector2, high: float) -> Vector2:
	return MapCam.now.in_picture(at) * Vector2(1.0, MapCam.now.sine) - Vector2(0.0, high * cos(MapCam.now.angle))


## The layer over the figures as the 3D view shows it: what is drawn there for a place is moved to where that is seen (Cards3D.up_of).
static func _stub_up_of(at: Vector2, high: float) -> Vector2:
	return at - Vector2(0.0, high) - _pic(at, high)


class Stage:
	extends RefCounted
	var arena: Arena
	var view: BossFightView
	var host: Node2D


func _stage(a: Arena) -> Stage:
	var s: Stage = Stage.new()
	s.arena = a
	s.host = add_node(Node2D.new()) as Node2D
	var entities: Node2D = Node2D.new()
	s.host.add_child(entities)
	s.view = BossFightView.new()
	s.host.add_child(s.view)
	s.view.setup(a.boss, entities)
	return s


func _fight(who: StringName) -> Arena:
	return B2.saint_on() if who == BossSim.SAINT else B.fight_on(B.open_dungeon(), B.test_room([]))


func _enemy(a: Arena, off: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(a.data, "cleric", B.near_home(a, off))
	add_node(p)
	return p


func _check_lets_go() -> void:
	BossFightView.up_of = _stub_up_of
	for who: StringName in WHOS:
		var attack: int = BossSim.Attack.SCATTER if who == BossSim.SAINT else BossSim.Attack.VOLLEY
		for tall: bool in [true, false]:
			for off: Vector2 in [Vector2(60, 0), Vector2(-40, 44), Vector2(0, -60)] as Array[Vector2]:
				var a: Arena = _fight(who)
				var s: Stage = _stage(a)
				var p: Player = _enemy(a, off)
				var party: Array[Player] = [p]
				a.boss.wake(party)
				s.view.boss.be_tall(tall)
				a.boss.begin_attack(attack, p, party)
				var f: BossFight = a.boss
				var strike: int = BossSim.picture_blow_tick(attack)
				while f.sim.state_ticks < strike and f.sim.state == BossSim.State.ATTACK:
					check(f.bolts.is_empty() and s.view.thrown.is_empty(), "nothing leaves him before tick %d" % strike)
					B.run_world(a, party, 1)
					s.view.sync()
				var nm: String = "%s, his foe at %s" % [BossSim.ATTACK_NAMES[attack], off]
				var out: Vector2 = s.view.boss.tall.muzzle(attack) if tall else Vector2.INF
				if tall:
					var row: int = TallSheet.ROWS_8[s.view.boss.tall._side]
					check_eq(out, (MUZZLES[row] - BIG_FOOT) * TallSheet.DOT, "%s: out of his own sheet" % nm)
				if who == BossSim.LEADER:
					_see_bolts(s, out, nm)
				else:
					_see_clots(s, out, nm)
					var c: BossFight.Circle = f.circles[0]
					var highest: float = 0.0
					while c.left() > 1:
						B.run_world(a, party, 1)
						s.view.sync()
						var at: Vector3 = SaintView.blob_at(c, _hand(s, c))
						highest = maxf(highest, at.z if at != Vector3.INF else 0.0)
					var last: Vector3 = SaintView.blob_at(c, _hand(s, c))
					check(Vector2(last.x, last.y).distance_to(c.pos) < 5.0 and last.z < 9.0, "%s: and comes down where it lands (%s, %s)" % [nm, last, c.pos])
					check(highest > 48.0 if tall else highest > 80.0, "%s: over their heads (%.0f px)" % [nm, highest])
					B.run_world(a, party, 2)
					s.view.sync()
					check(SaintView.blob_at(c, Vector3.ZERO) == Vector3.INF, "%s: landed, it is no more in the air" % nm)
				s.view.clear()
				_end(s.host)
				_end(p)
	BossFightView.up_of = Callable()


func _see_bolts(s: Stage, out: Vector2, nm: String) -> void:
	var f: BossFight = s.arena.boss
	var lift: float = Config.SHOT_DRAW_LIFT_PX
	check_eq(f.bolts.size(), 3, "%s: they fly" % nm)
	for b: BossFight.Bolt in f.bolts:
		for gone: float in [0.0, 20.0, 40.0, 90.0]:
			var at: Vector2 = b.origin + b.dir * gone
			var seen: Vector2 = at - Vector2(0.0, lift) + BossFightView.moved(at, lift, s.view.aside_of(b, at))
			var due: Vector2 = _pic(at, lift)
			if out != Vector2.INF:
				due += (_pic(f.sim.pos, 0.0) + out - _pic(b.origin, lift)) * maxf(1.0 - gone / CombatView.SHOT_EASE_PX, 0.0)
			check(seen.distance_to(due) < 0.01, "%s: %d px on it is seen at %s, not %s" % [nm, gone, due, seen])
	if out != Vector2.INF:
		check(s.view.bolts_aside.values().all(func(v: Vector2) -> bool: return v.length() > 1.0), "%s: that is not where they left the small one" % nm)


static func _hand(s: Stage, c: BossFight.Circle) -> Vector3:
	return s.view.thrown.get(c.id, Vector3.INF)


func _see_clots(s: Stage, out: Vector2, nm: String) -> void:
	var f: BossFight = s.arena.boss
	check_eq(f.circles.size(), 3, "%s: three of them" % nm)
	check_eq(s.view.thrown.size(), 3 if out != Vector2.INF else 0, "%s: each from his hand, if there is one" % nm)
	for c: BossFight.Circle in f.circles:
		var at: Vector3 = SaintView.blob_at(c, _hand(s, c))
		if out == Vector2.INF:
			check_eq(at, Vector3.INF, "%s: the small one's are seen only as they come down" % nm)
			continue
		var on: Vector2 = Vector2(at.x, at.y)
		var seen: Vector2 = on - Vector2(0.0, at.z) + BossFightView.moved(on, at.z)
		check(seen.distance_to(_pic(f.sim.pos, 0.0) + out) < 0.01, "%s: it leaves him at %s, not %s" % [nm, out, seen - _pic(f.sim.pos, 0.0)])
	var other: BossFight.Circle = BossFight.Circle.new()  # one that he did not throw: put down at another time
	other.id = 7777
	other.pool = true
	other.telegraph = 54
	other.age = f.sim.state_ticks + 3
	f.circles.append(other)
	s.view.sync()
	check(not s.view.thrown.has(7777), "%s: but not one of another attack" % nm)
	f.circles.erase(other)


## Each clot is drawn once, by Stuck3D where the picture is of whole dots: on the rules' way, with its slime behind it, till it lands. Its picture is no larger than
## CLOT_MOST dots and keeps to its cell.
const CLOT_MOST: int = 48

## Where no view of the fight is to be had his clots still fly, and so does everything else in his room: an error there took every arrow out of the air.
func _check_unseen_hands() -> void:
	for how: int in 2:
		var a: Arena = _fight(BossSim.SAINT)
		var p: Player = _enemy(a, Vector2(60, 0))
		var party: Array[Player] = [p]
		a.boss.wake(party)
		var view: CombatView = add_node(CombatView.new()) as CombatView if how == 1 else null
		var air: Stuck3D = add_node(Stuck3D.new()) as Stuck3D
		air.setup(a.data, Ground3D.new())
		a.boss.begin_attack(BossSim.Attack.SCATTER, p, party)
		a.shots.append(Arena.Shot.new())
		B.run_world(a, party, 30)
		a.shots.append(Arena.Shot.new())
		air.follow(a, null, 1.0 / 60.0, view)
		var clots: int = 0
		var arrows: int = 0
		for f: Stuck3D.Arrow in air.flying:
			clots += int(f.trail == Stuck3D.Trail.CLOT)
			arrows += int(f.trail != Stuck3D.Trail.CLOT)
		check(clots > 0 and arrows > 0, "%s: %d clots and %d arrows in the air" % ["a view without one of him" if how == 1 else "no view", clots, arrows])
		for n: Node in [view, air, p] as Array[Node]:
			if n != null:
				_end(n)


func _check_clots_fly() -> void:
	var img: Image = ShotArt.sheet("fine").get_image()
	var side: int = img.get_width() / ShotArt.DIRS
	check(Stuck3D.CLOTS + Stuck3D.CLOT_FRAMES <= ShotArt.DIRS * img.get_height() / side, "the sheet has cells for them")
	for i: int in Stuck3D.CLOT_FRAMES:
		var cell: int = Stuck3D.CLOTS + i
		var on: Rect2i = img.get_region(Rect2i(Vector2i(cell % ShotArt.DIRS, cell / ShotArt.DIRS) * side, Vector2i(side, side))).get_used_rect()
		check(on.size.x > 30 and maxi(on.size.x, on.size.y) <= CLOT_MOST, "clot %d is %s dots" % [i, on.size])
	for tall: bool in [true, false]:
		var a: Arena = _fight(BossSim.SAINT)
		var s: Stage = _stage(a)
		var p: Player = _enemy(a, Vector2(60, 0))
		var party: Array[Player] = [p]
		a.boss.wake(party)
		s.view.boss.be_tall(tall)
		var view: CombatView = add_node(CombatView.new()) as CombatView
		view.boss_view = s.view
		var air: Stuck3D = add_node(Stuck3D.new()) as Stuck3D
		air.setup(a.data, Ground3D.new())
		a.boss.begin_attack(BossSim.Attack.SCATTER, p, party)
		var flown: float = -1.0
		var ups: Array[bool] = []
		var nm: String = "from his hand" if tall else "down out of the dark"
		var all: int = Config.BOSS2_ATTACKS[&"scatter"]["telegraph"]
		for t: int in all + 1:
			B.run_world(a, party, 1)
			s.view.sync()
			air.follow(a, null, 1.0 / 60.0, view)
			var due: Array[Vector3] = []
			for c: BossFight.Circle in a.boss.circles:
				var at: Vector3 = SaintView.blob_at(c, _hand(s, c))
				if at != Vector3.INF:
					due.append(at)
			check_eq(air.flying.size(), due.size(), "%s: as many as are in the air" % nm)
			for i: int in mini(due.size(), air.flying.size()):
				var one: Stuck3D.Arrow = air.flying[i]
				check((one.at - one.late).distance_to(Vector2(due[i].x, due[i].y)) < 0.01, "%s: over the same ground (%s, %s)" % [nm, one.at - one.late, due[i]])
				check(int(one.picture) >= Stuck3D.CLOTS and int(one.picture) < Stuck3D.CLOTS + Stuck3D.CLOT_FRAMES and one.trail == Stuck3D.Trail.CLOT, "%s: as what it is" % nm)
			if not air.flying.is_empty():
				check(air.flying[0].flown > flown, "%s: its slime grows out of it" % nm)
				flown = air.flying[0].flown
				ups.append(sin(air.flying[0].angle) < 0.0)
				a.boss.id = BossSim.DEMON  # his are the leader's fire
				air.follow(a, null, 0.0, view)
				for one: Stuck3D.Arrow in air.flying:
					check(int(one.picture) >= Stuck3D.BALLS and int(one.picture) < Stuck3D.BALLS + Stuck3D.BALL_FRAMES and one.trail == Stuck3D.Trail.FLAME
						and one.charm == Stuck3D.BLAZES, "%s: the demon's burn" % nm)
				a.boss.id = BossSim.SAINT
		check(ups.size() > 20 and ups[0] == tall and not ups[-1], "%s: %s" % [nm, "up, and down again" if tall else "down all the way"])
		check(air.flying.is_empty(), "%s: landed, there is none" % nm)
		view.boss_view = null
		for n: Node in [view, air, s.host, p] as Array[Node]:
			if n == s.host:
				s.view.clear()
			_end(n)


## The leader's fire, each of it drawn once, by the picture of whole dots: the sparks at his fire till he lets go, a ball with its tail for each bolt, over the rules' way,
## and what it ends in, as high as it flew.
func _check_fire() -> void:
	var a: Arena = _fight(BossSim.LEADER)
	var s: Stage = _stage(a)
	var p: Player = _enemy(a, Vector2(60, 0))
	var party: Array[Player] = [p]
	var g: Ground3D = Ground3D.new()
	a.boss.wake(party)
	var view: CombatView = add_node(CombatView.new()) as CombatView
	view.boss_view = s.view
	var air: Stuck3D = add_node(Stuck3D.new()) as Stuck3D
	air.setup(a.data, g)
	var of: Dictionary[int, Burst3D] = {}
	for kind: int in [Burst3D.FLARE, Burst3D.BLAZE, Burst3D.GATHER]:
		of[kind] = add_node(Burst3D.new(kind, 0)) as Burst3D
		of[kind].view = view
	a.boss.begin_attack(BossSim.Attack.VOLLEY, p, party)
	var blow: int = BossSim.picture_blow_tick(BossSim.Attack.VOLLEY)
	var flew: int = 0
	var ended: int = 0
	for t: int in blow + 180:
		B.run_world(a, party, 1)
		p.vitals.hp = Config.PLAYER_HP_MAX
		s.view.sync()
		air.follow(a, null, 1.0 / 60.0, view)
		for kind: int in of:
			of[kind].follow(a, g)
		if a.boss.sim.attack == BossSim.Attack.VOLLEY and a.boss.sim.state == BossSim.State.ATTACK:
			check_eq(of[Burst3D.GATHER].broken.size(), int(a.boss.sim.state_ticks < blow), "the sparks come in till he lets go (%d)" % a.boss.sim.state_ticks)
		else:
			a.boss.sim.recover = 100
		check_eq(air.flying.size(), a.boss.bolts.size(), "a ball for each bolt")
		for i: int in mini(air.flying.size(), a.boss.bolts.size()):
			var one: Stuck3D.Arrow = air.flying[i]
			check(int(one.picture) >= Stuck3D.BALLS and int(one.picture) < Stuck3D.BALLS + Stuck3D.BALL_FRAMES and one.trail == Stuck3D.Trail.FLAME and one.charm == Stuck3D.BLAZES, "as what it is")
			flew += 1
		check_eq(of[Burst3D.FLARE].broken.size(), s.view.bursts.size(), "and one for each that ended")
		for i: int in mini(s.view.bursts.size(), of[Burst3D.FLARE].broken.size()):
			var b: BossFightView.Burst = s.view.bursts[i]
			check_eq(of[Burst3D.FLARE].cells[i] / Burst3D.COLUMNS, int(b.out), "on what it struck, or spent")
			check(absf(of[Burst3D.FLARE].broken[i].origin.y - (Config.SHOT_DRAW_LIFT_PX - b.aside.y) / MapCam.now.rise * Ground3D.PX) < 1e-3, "as high as it flew (%s)" % of[Burst3D.FLARE].broken[i].origin)
			ended += 1
	check(flew > 20 and ended > 10, "setup: they flew and ended (%d, %d)" % [flew, ended])
	_check_flames(a, of[Burst3D.BLAZE], g)
	view.boss_view = null
	for n: Node in [view, air, p, s.host] as Array[Node]:
		if n == s.host:
			s.view.clear()
		_end(n)
	for kind: int in of:
		_end(of[kind])


## A circle of his that went up: its flames stand within it, and before the hero who is in it they are the low ones, behind him they are not.
func _check_flames(a: Arena, one: Burst3D, g: Ground3D) -> void:
	var c: BossFight.Circle = BossFight.Circle.new()
	c.id = 3
	c.pos = a.boss.sim.home + Vector2(40, 40)
	c.radius = 18.0
	c.telegraph = 60
	c.show = 24
	c.age = 50
	a.boss.circles = [c] as Array[BossFight.Circle]
	one.follow(a, g)
	check(one.broken.is_empty(), "none while it is only told of")
	c.age = 70
	c.erupted = true
	for hero: Vector2 in [Vector2.INF, c.pos, c.pos + Vector2(60, 60)] as Array[Vector2]:
		one.hero = hero
		one.follow(a, g)
		check_eq(one.broken.size(), Burst3D.BLAZES, "all its flames")
		var low: int = 0
		for i: int in one.broken.size():
			var at: Vector2 = Vector2(one.broken[i].origin.x, one.broken[i].origin.z * Ground3D.A) / Ground3D.PX
			check(at.distance_to(c.pos) <= c.radius, "within it (%s)" % at)
			var held: bool = one.cells[i] / Burst3D.COLUMNS == 2
			check_eq(held, hero == c.pos and MapCam.now.in_picture(at - hero).y > Burst3D.BLAZES_BEFORE, "low before him who is in it, and nowhere else (%s)" % at)
			low += int(held)
		check(low > 3 and low < Burst3D.BLAZES - 3 if hero == c.pos else low == 0, "%d of them low" % low)
	a.boss.circles.clear()
	one.follow(a, g)
	check(one.broken.is_empty(), "gone with it")


## The sparks he gathers are on his fire, the small one's too: in the picture, whichever way the ground is turned under it.
func _check_gathers() -> void:
	for turned: bool in [true, false]:
		MapCam.use(MapCam.MA if turned else MapCam.OLD)
		BossFightView.up_of = _stub_up_of if turned else Callable()
		var a: Arena = _fight(BossSim.LEADER)
		var s: Stage = _stage(a)
		a.boss.sim.facing = RigData.Dir.EAST
		a.boss.sim.state = BossSim.State.CHASE
		s.view.sync()
		var fire: Vector2 = s.view.boss.fire_at
		check(absf(fire.x) > 3.0 and fire.y < -10.0, "setup: it is beside him (%s)" % fire)
		var due: Vector2 = _pic(s.view.boss.position, -fire.y) + Vector2(fire.x, 0.0) if turned else s.view.boss.position + fire
		check(s.view.gathers_at().distance_to(due) < 0.01, "%s: at %s, not %s" % ["turned" if turned else "the old look", due, s.view.gathers_at()])
		if turned:
			s.view.boss.be_tall(true)
			s.view.sync()
			var tall: TallBoss = s.view.boss.tall
			check(s.view.gathers_at().distance_to(_pic(s.view.boss.position, 0.0) + tall.shining()) < 0.01 and tall.shining() != Vector2.INF, "and on what shines of a figure of his own (%s)" % tall.shining())
		s.view.clear()
		_end(s.host)
	MapCam.use(MapCam.MA)
	BossFightView.up_of = Callable()


## Who stands behind him is looked for in the picture, in which the ground lies half as deep.
func _check_behind() -> void:
	TallSheet._known["cleric"] = whole()
	for turned: bool in [true, false]:
		MapCam.use(MapCam.MA if turned else MapCam.OLD)
		var a: Arena = _fight(BossSim.LEADER)
		var s: Stage = _stage(a)
		var p: Player = Player.new()
		p.setup(a.data, "cleric", a.boss.sim.pos)
		s.view.entities.add_child(p)
		for figures: bool in [true, false] if turned else [false] as Array[bool]:
			s.view.boss.be_tall(figures)
			p.character.be_tall(figures)
			var due: Dictionary[Vector2, bool] = {Vector2(0, -24): true, Vector2(0, -50): turned, Vector2(0, -100): false, Vector2(0, 10): false, Vector2(40, -24): false}
			for off: Vector2 in due:
				s.view._hides = false
				p.sim_position = a.boss.sim.pos + MapCam.now.on_map(off)
				p.position = p.sim_position
				s.view.sync()
				check_eq(s.view.someone_behind(), due[off], "%s, %s: one who stands %s of him in the picture" % ["turned" if turned else "the old look", "figures" if figures else "small", off])
			p.sim_position = a.boss.sim.pos + MapCam.now.on_map(Vector2(0, -24))
			for t: int in 60:
				s.view.sync()
			check(s.view.boss.rig.modulate.a < 0.5, "and he thins out")
		s.view.clear()
		_end(s.host)
	MapCam.use(MapCam.MA)
	TallSheet._known["cleric"] = null


## A guest's fight is the host's as it was told (NetBoss): through the same view, the same picture on the same tick.
func _check_guest() -> void:
	for who: StringName in WHOS:
		for attack: int in BossSim.attacks_of(who):
			var nm: String = "a guest: %s" % BossSim.ATTACK_NAMES[attack]
			var a: Arena = _fight(who)
			a.logging = true
			var d: WorldData = B.open_dungeon()
			d.map_id = a.data.map_id
			var theirs: Arena = Arena.mirror(d)
			theirs.boss = BossFight.mirror(theirs, a.boss.site(), false, who)
			var net: NetBoss = NetBoss.new(theirs.boss)
			var s: Stage = _stage(a)
			var g: Stage = _stage(theirs)
			s.view.boss.be_tall(true)
			g.view.boss.be_tall(true)
			var p: Player = _enemy(a, Vector2(-30, 40))
			var party: Array[Player] = [p]
			a.boss.wake(party)
			a.boss.begin_attack(attack, p, party)
			var apart: int = 0
			var seen: Dictionary[int, bool] = {}
			for t: int in BossSim.attack_length(attack) - 1:
				a.now += 1
				B.run_world(a, party, 1)
				for e: NetProtocol.ShotEvent in a.shot_events:
					net.on_event(e)
				a.shot_events.clear()
				net.on_body(a.now, NetProtocol.boss_of(a.boss, a.now))
				net.sample(a.now, a.now - 6.0)
				s.view.sync()
				g.view.sync()
				var now: Seen = _seen_in(g.view.boss)
				seen[now.frame] = true
				apart += int(str(now) != str(_seen_in(s.view.boss)) or now.move != BossSim.ATTACK_IDS[attack])
			check(apart == 0 and seen.size() == (3 if attack == BossSim.Attack.BURN else 5), "%s: the host's picture on every tick (%d not, %s)" % [nm, apart, seen.keys()])
			if attack == BossSim.Attack.VOLLEY:
				check(g.view.bolts_aside.size() == 3 and g.view.bolts_aside.values() == s.view.bolts_aside.values(), "%s: the bolts leave him there as here (%s)" % [nm, g.view.bolts_aside])
			if attack == BossSim.Attack.SCATTER:
				check(g.view.thrown.size() == 3 and g.view.thrown.values() == s.view.thrown.values(), "%s: and the clots (%s)" % [nm, g.view.thrown])
			for side: Stage in [s, g] as Array[Stage]:
				side.view.clear()
				_end(side.host)
			_end(p)


func _card(view: View3D, n: Node2D) -> Cards3D.Card:
	return view.cards._of[n]


## So many ticks of the rules, and a picture after each.
func _both(n: int) -> void:
	for i: int in n:
		await (Engine.get_main_loop() as SceneTree).physics_frame
		await await_frames(1)


func _check_card() -> void:
	TallSheet._known["cleric"] = whole()
	TallSheet._known["boss_leader"] = made(boss(BossSim.LEADER))
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--class=cleric", "--test-no-spawns", "--test-no-creatures", "--look=ma"]))
	add_node(main)
	await await_frames(2)
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(4)
	main.travel(Config.MAP_DUNGEON)
	await _both(4)
	var p: Player = main.player
	p.local_input = false
	var fight: BossFight = main.arenas[Config.MAP_DUNGEON].boss
	fight.frozen = true
	var v: BossView = main.combat_views[Config.MAP_DUNGEON].boss_view.boss
	var cards: Cards3D = view.cards
	var all: int = Cards3D.TALL_COLS * Cards3D.TALL_ROWS
	check_eq(all, Config.MAX_PLAYERS + 1, "a cell for as many as may play together, and one for him")
	var south: Vector2 = fight.sim.pos + MapCam.now.on_map(Vector2(0, 40))
	var far: Vector2 = p.sim_position
	for y: int in main.arenas[Config.MAP_DUNGEON].data.size.y:
		for x: int in main.arenas[Config.MAP_DUNGEON].data.size.x:
			var at: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.9)) * Config.TILE
			if at.distance_to(south) > far.distance_to(south) and Movement.can_stand(main.arenas[Config.MAP_DUNGEON].data, at):
				far = at
	p.teleport(far)
	await _both(4)
	check(not cards.near.has_point(fight.sim.pos - p.sim_position) and _card(view, v).cell < 0, "setup: he is far off, and has none (%.0f px, %d)" % [far.distance_to(south), _card(view, v).cell])
	var free: int = cards._free_tall.size()
	p.teleport(south)
	await _both(4)
	var c: Cards3D.Card = _card(view, v)
	var his: Cards3D.Card = _card(view, p)
	if check(c.tall and c.cell >= 0 and c.mesh.visible and v.tall != null and not v.rig.visible, "near him he is seen by his figure"):
		check(not c.middle and c.src == Rect2(cards._corner(c), Cards3D.TALL) and Rect2i(Vector2i.ZERO, cards.sheet.size).encloses(Rect2i(c.src)) and his.cell != c.cell,
			"in a cell of his own of the classes' (%s, the player's %s)" % [c.src, his.src])
		check_eq(cards._free_tall.size(), free - 1, "one cell")
		var look: MapCam = MapCam.now
		var dot: Vector2 = Vector2(c.mesh.scale.x / Cards3D.TALL.x, c.mesh.scale.y * cos(look.angle) / Cards3D.TALL.y) * cards.lens / c.as_far
		check(dot.distance_to(Vector2.ONE) < 0.0002, "a dot of his is one of the picture's (%s)" % dot)
		check(c.box.encloses(Rect2(Vector2(-BIG.x / 2.0, -BIG.y - 4.0 * 14.0) * TallSheet.DOT, Vector2(BIG) * TallSheet.DOT)), "with room over his head for the marks")
		check(c.walks == v.tall.body() and c.feet != FootShade3D.UNKNOWN and is_equal_approx(c.feet.y, BIG.x * TallSheet.DOT), "the dark under him is as wide as he stands (%s)" % c.feet)
		check(c.glows.has(v.tall.parts[&"glow:awake"]), "and his light shines by itself")
	p.teleport(fight.sim.pos + MapCam.now.on_map(Vector2(0, -50)))
	await _both(40)
	check(absf(c.veil - Cards3D.VEIL) < 0.001 and c.there == 1.0 and his.fore > 0.3 and c.fore == 0.0, "one 50 px behind him in the picture is seen through him, not his outline (%.2f, %.2f)" % [c.veil, his.fore])
	check(c.mesh.material_override != cards._sheet_mat, "half clear")
	check_eq(c.mesh.get_instance_shader_parameter(&"veil"), Vector2(c.veil, 0.0), "his halo too")
	p.teleport(far)
	await _both(4)
	check(c.cell < 0 and cards._free_tall.size() == free, "left alone he gives his cell back")
	p.teleport(south)
	await _both(40)
	check(c.cell >= 0 and c.tall and cards._free_tall.size() == free - 1 and c.veil == 1.0 and c.mesh.material_override == cards._sheet_mat, "and has one again, whole")
	var party: Array[Player] = [p]  # a whole volley, drawn
	fight.wake(party)
	fight.begin_attack(BossSim.Attack.VOLLEY, p, party)
	fight.frozen = false
	var drawn: int = main.combat_views[Config.MAP_DUNGEON].boss_view.above_redraws
	await _both(BossSim.strike_tick(BossSim.Attack.VOLLEY) + 4)
	check(fight.bolts.size() == 3 and _seen_in(v).move == &"volley" and main.combat_views[Config.MAP_DUNGEON].boss_view.above_redraws > drawn + 30, "he lets a volley go (%d, %s)" % [fight.bolts.size(), _seen_in(v)])
	fight.sim.hp = 0
	fight.sim.state = BossSim.State.DEAD
	fight.sim.state_ticks = 500
	await _both(3)
	check(_seen_in(v).move == TallActs.DEATH and _seen_in(v).frame == 7 and cards._free_tall.size() == free - 1, "dead he lies there, in the same cell")
	p.teleport(far)
	await _both(4)
	check(c.cell < 0 and cards._free_tall.size() == free, "and gives it back when he is left")
	p.teleport(south)
	await _both(4)
	TallSheet._known["boss_leader"] = null
	await _both(3)
	check(v.tall == null and v.rig.visible and c.cell >= 0 and not c.tall and c.coarse and cards._free_tall.size() == free, "without a sheet his small body, and the cell is free")
	main.remove_child(view)
	view.free()
	main.get_parent().remove_child(main)
	main.free()
