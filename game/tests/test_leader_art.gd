extends "res://tests/base_test.gd"
## The heretic leader's pictures (combat/leader_art.gd). Pictures only: the fight is test_boss's, which of them BossView shows
## test_boss_art's. What it checks:
##   files    res://art/fable/leader is a byte copy of assets/concept/03-pixel/fable-leader
##   sheets   whole cells of BossView's layout, on the feet; the start and end columns = the walk's first frame; at most BossView.TALLEST_PX tall; standing,
##            hurt and every column before a blow inside the hit box (a spark's 1 px aside), the blow out of it
##   body     the mitre is the same pixels in every frame but the fallen one's (moved by whole px: bodies that change shape between frames were the
##            human's complaint); the eye shows in every east frame (nothing hides the face); a hit's three frames stay within FLINCH_PX of
##            standing (6 to 7 px made him sink into the floor on every blow), the stun's is another one
##   blows    the cleave's fire stays high and back until the blow's column and is low and out on it; the cleave and the cast read apart
##   fire     the light sits on the brazier, not on the eyes or the mitre's embers; the glow is where the mask burns; falling, the staff stays on its side
##   strips   whole frames, opaque pixels, as far on the ground as the rule hurts and no farther; the sweep turned to all 32 directions, both ways
##   view     a fight drawn: every attack, a bolt's burst, the volley's lanes as long as the bolts fly, a fallen pillar, the stun, the death
##            and its embers
##   ends     a bolt that hits bursts, one that nothing stopped only goes out: on the host and on a session's mirror (NetBoss)

const B := preload("res://tests/test_boss.gd")
const SRC: String = "assets/concept/03-pixel/fable-leader"
## The hit box either side of the feet (Config.BOSS hit_radius_px) and what a flame's tip may be over it.
const SPARK_PX: int = 1
## The mitre in the walk's first frame: its columns in the body cell (rows south, east, north) and its rows.
const MITRE_X: Array[Vector2i] = [Vector2i(22, 38), Vector2i(21, 33), Vector2i(18, 34)]
const MITRE_Y: Vector2i = Vector2i(3, 18)
## The most a hit lowers him (px; the saint's 3).
const FLINCH_PX: int = 2
## The eyes' brightest colour (parts.py "H"), weak in the mask.
const EYE: Color = Color8(0xff, 0xe0, 0x8a)

var _img: Array[Image] = []
var _mask: Array[Image] = []


func run() -> Array[String]:
	_check_files()
	for a: int in LeaderArt.SHEETS:
		_img.append(LightGen.to_rgba8(BossView.sheet(a).get_image()))
		_mask.append(LightGen.to_rgba8(BossView.emissive(a).get_image()))
	_check_sheets()
	_check_body()
	_check_blows()
	_check_fire()
	_check_strips()
	_check_sweep()
	await _check_view()
	_check_ends()
	_check_ember()
	return failures


func _check_files() -> void:
	var from: String = ProjectSettings.globalize_path("res://").path_join("..").path_join(SRC)
	var n: int = 0
	for sub: String in ["", "vfx/"]:
		for f: String in DirAccess.get_files_at(LeaderArt.DIR + sub):
			if f.ends_with(".png"):
				n += 1
				check_eq(FileAccess.get_md5(LeaderArt.DIR + sub + f), FileAccess.get_md5(from.path_join(sub + f)), "%s%s is a byte copy" % [sub, f])
	check_eq(n, LeaderArt.SHEETS * 2 + 2 + LeaderArt.FX.size(), "six sheets with their masks, the pillar and its glints, the strips")


## The cell of column `c` (the sheet's, not the played frame) of sheet `a`, row `row`.
static func cell_rect(a: int, row: int, c: int) -> Rect2i:
	return Rect2i(Vector2i(c, row) * BossView.cell(a), BossView.cell(a))


## What is drawn in that cell, from the feet.
func box(a: int, row: int, c: int) -> Rect2i:
	var used: Rect2i = _img[a].get_region(cell_rect(a, row, c)).get_used_rect()
	return Rect2i(used.position - BossView.feet_in_cell(a), used.size)


func _check_sheets() -> void:
	var half: int = roundi(Config.BOSS["hit_radius_px"])
	var tallest: int = 0
	for a: int in LeaderArt.SHEETS:
		var nm: String = BossSim.ANIM_NAMES[a]
		check_eq(_img[a].get_size(), BossView.cell(a) * Vector2i(BossView.columns(a), RigData.ROWS), "%s: a cell per column and row" % nm)
		check_eq(_mask[a].get_size(), _img[a].get_size(), "%s: its mask's" % nm)
		check_eq(_semi(_img[a]), 0, "%s: no half-transparent pixel" % nm)
		for row: int in RigData.ROWS:
			for c: int in BossView.columns(a):
				var what: String = "%s %s %d" % [nm, RigData.DIR_NAMES[row], c]
				var b: Rect2i = box(a, row, c)
				tallest = maxi(tallest, -b.position.y)
				check(b.has_area() and b.end.y == 0, "%s stands on the feet row: %s" % [what, b])
				var blow: int = BossSim.hit_column(a, row) if BossView.is_action(a) else 99
				if a != BossSim.Anim.DEATH and c < blow:
					check(b.position.x >= -half - SPARK_PX and b.end.x <= half + SPARK_PX, "%s inside the hit box: %s" % [what, b])
				elif c == blow:
					check(b.position.x < -half - 6 or b.end.x > half + 6, "%s: the blow reaches out of it: %s" % [what, b])
		if BossView.is_action(a):
			for row: int in RigData.ROWS:
				var stand: Image = _img[BossSim.Anim.WALK].get_region(cell_rect(BossSim.Anim.WALK, row, 0))
				for c: int in [0, BossView.columns(a) - 1]:
					var at: Rect2i = Rect2i(cell_rect(a, row, c).position + BossView.ACTION_AT, BossView.BODY_CELL)
					check_eq(_unlike(_img[a].get_region(at), stand), 0, "%s %s column %d: the walk's first frame" % [nm, RigData.DIR_NAMES[row], c])
					check_eq(box(a, row, c), box(BossSim.Anim.WALK, row, 0), "%s %s column %d: and nothing beside it" % [nm, RigData.DIR_NAMES[row], c])
	check_eq(tallest, BossView.TALLEST_PX, "the tallest picture: the effect marks and the hit box's height fit it")


## Pixels that look different in two pictures of one size (the import writes colours into see-through pixels: those do not count).
static func _unlike(a: Image, b: Image) -> int:
	var n: int = 0
	for y: int in a.get_height():
		for x: int in a.get_width():
			var p: Color = a.get_pixel(x, y)
			var q: Color = b.get_pixel(x, y)
			if p != q and (p.a8 > 0 or q.a8 > 0):
				n += 1
	return n


static func _semi(img: Image) -> int:
	var n: int = 0
	var bytes: PackedByteArray = img.get_data()
	for i: int in range(3, bytes.size(), 4):
		if bytes[i] != 0 and bytes[i] != 255:
			n += 1
	return n


## The mitre's pixels as they are in the walk's first frame, found again in every other frame.
func _check_body() -> void:
	var worst: float = 1.0
	for row: int in RigData.ROWS:
		var mitre: Dictionary[Vector2i, int] = {}
		var feet: Vector2i = BossView.feet_in_cell(BossSim.Anim.WALK)
		var middle: int = (MITRE_X[row].x + MITRE_X[row].y) / 2
		for y: int in range(MITRE_Y.x, MITRE_Y.y):
			for x: int in range(MITRE_X[row].x, MITRE_X[row].y):
				var p: Color = _img[BossSim.Anim.WALK].get_pixelv(cell_rect(BossSim.Anim.WALK, row, 0).position + Vector2i(x, y))
				if p.a8 > 0 and not (p.h > 0.04 and p.v > 0.95 and absi(x - middle) > 6):  # a flame beside it
					mitre[Vector2i(x, y) - feet] = p.to_rgba32()
		check(mitre.size() > 80, "%s: a mitre to look for (%d px)" % [RigData.DIR_NAMES[row], mitre.size()])
		for a: int in LeaderArt.SHEETS:
			for c: int in BossView.columns(a):
				if a == BossSim.Anim.DEATH and c >= 2:
					continue
				var best: float = _best_match(a, row, c, mitre)
				worst = minf(worst, best)
				check(best >= 0.9, "%s %s %d: the same mitre (%d%%)" % [BossSim.ANIM_NAMES[a], RigData.DIR_NAMES[row], c, roundi(best * 100.0)])
	note("the mitre's pixels found unchanged in every frame: %d%% at least" % roundi(worst * 100.0))
	for row: int in RigData.ROWS:
		var flinch: int = 0
		for f: int in Config.BOSS_FLASH_TICKS / 2:
			flinch = maxi(flinch, BossView.TALLEST_PX + box(BossSim.Anim.HURT, row, f).position.y)
		check(flinch <= FLINCH_PX, "%s: a hit lowers him %d px" % [RigData.DIR_NAMES[row], flinch])
		check(-box(BossSim.Anim.HURT, row, LeaderArt.STUN_FRAME).position.y < BossView.TALLEST_PX - FLINCH_PX - 1, "%s: the stun's bent head reads apart from a hit" %
			RigData.DIR_NAMES[row])
	# the east view: nothing stands in front of the face
	for a: int in LeaderArt.SHEETS:
		for c: int in BossView.columns(a):
			if a == BossSim.Anim.DEATH and c >= 2:
				continue
			var r: Rect2i = cell_rect(a, RigData.Dir.EAST, c)
			var eye: int = 0
			for y: int in range(r.position.y, r.end.y):
				for x: int in range(r.position.x, r.end.x):
					if _mask[a].get_pixel(x, y).a8 > 0 and _mask[a].get_pixel(x, y).r8 < LeaderArt.LIGHT_STRENGTH and _img[a].get_pixel(x, y) == EYE:
						eye += 1
			check(eye >= 2, "%s east %d: the eye shows" % [BossSim.ANIM_NAMES[a], c])


func _best_match(a: int, row: int, c: int, mitre: Dictionary[Vector2i, int]) -> float:
	var r: Rect2i = cell_rect(a, row, c)
	var at: Vector2i = r.position + BossView.feet_in_cell(a)
	var best: int = 0
	for dy: int in range(0, 13):
		for dx: int in range(-5, 6):
			var hit: int = 0
			var missed: int = 0
			for p: Vector2i in mitre:
				var q: Vector2i = at + p + Vector2i(dx, dy)
				if r.has_point(q) and _img[a].get_pixelv(q).to_rgba32() == mitre[p]:
					hit += 1
				else:
					missed += 1
					if missed * 5 > mitre.size():
						break
			best = maxi(best, hit)
			if best == mitre.size():
				return 1.0
	return float(best) / mitre.size()


func _check_blows() -> void:
	for row: int in RigData.ROWS:
		var nm: String = RigData.DIR_NAMES[row]
		var blow: int = BossSim.hit_frame(BossSim.Anim.ATTACK, row)
		for f: int in blow:
			var up: Vector2 = BossView.fire_point(BossSim.Anim.ATTACK, row, f)
			check(up.y <= -24.0 and absf(up.x) <= 13.0, "the cleave %s: the brazier high and in before the blow (frame %d: %s)" % [nm, f, up])
		var out: Vector2 = BossView.fire_point(BossSim.Anim.ATTACK, row, blow)
		check(absf(out.x) >= 14.0, "the cleave %s: swung out on the blow (%s)" % [nm, out])
		if row != RigData.Dir.NORTH:  # away from us it stays up
			check(out.y >= -18.0, "the cleave %s: and low (%s)" % [nm, out])
		for k: int in 2:
			var ca: Image = _img[BossSim.Anim.ATTACK].get_region(cell_rect(BossSim.Anim.ATTACK, row, BossSim.HIT_COLUMN_ATTACK[row] - 1 + k))
			var cc: Image = _img[BossSim.Anim.CAST].get_region(cell_rect(BossSim.Anim.CAST, row, BossSim.HIT_COLUMN_CAST[row] - 1 + k))
			var differ: int = _unlike(ca, cc)
			check(differ > 300, "%s: the cleave's and the cast's %s pictures read apart (%d px)" % [nm, "held" if k == 0 else "blow", differ])


func _check_fire() -> void:
	for a: int in LeaderArt.SHEETS:
		var g: Image = LightGen.to_rgba8(BossView.glow_texture(a).get_image())
		var wrong: int = 0
		for y: int in g.get_height():
			for x: int in g.get_width():
				var want: Color = _img[a].get_pixel(x, y) if _mask[a].get_pixel(x, y).a8 > 0 else Color(0, 0, 0, 0)
				if g.get_pixel(x, y) != want and (want.a8 > 0 or g.get_pixel(x, y).a8 > 0):
					wrong += 1
		check_eq(wrong, 0, "%s: the glow is the sheet's pixels where its mask burns" % BossSim.ANIM_NAMES[a])
		for row: int in RigData.ROWS:
			for f: int in BossSim.FRAME_COUNTS[a]:
				check(BossView.fire_point(a, row, f) != BossView.NO_FIRE, "%s %s %d: the brazier burns" % [BossSim.ANIM_NAMES[a], RigData.DIR_NAMES[row], f])
	for row: int in RigData.ROWS:
		for f: int in range(1, BossSim.FRAME_COUNTS[BossSim.Anim.DEATH]):
			var side: float = BossView.fire_point(BossSim.Anim.DEATH, row, 0).x
			check(BossView.fire_point(BossSim.Anim.DEATH, row, f).x * side > 0.0, "death %s %d: the staff falls on its own side" % [RigData.DIR_NAMES[row], f])
	var at: Vector2 = BossView.fire_point(BossSim.Anim.IDLE, RigData.Dir.SOUTH, 0)
	check(at.x <= -8.0 and at.y <= -32.0, "idle south: the light on the brazier beside him, not on his face (%s)" % at)


func _check_strips() -> void:
	var rules: Dictionary[StringName, float] = {LeaderArt.SWEEP: BossSim.attack_num(BossSim.Attack.CLEAVE, "reach_px"),
		LeaderArt.ERUPT: BossSim.attack_num(BossSim.Attack.BURN, "radius_px"), LeaderArt.EMBERS: BossSim.attack_num(BossSim.Attack.BURN, "radius_px"),
		LeaderArt.DEBRIS: Config.BOSS_PILLARS["fall_radius_px"]}
	for fx: StringName in LeaderArt.FX:
		var rows: int = LeaderArt.SWEEP_ROWS if fx == LeaderArt.SWEEP else 1
		var c: Vector2i = LeaderArt.cell(fx)
		var img: Image = LightGen.to_rgba8(LeaderArt.strip(fx).get_image())
		check_eq(img.get_size(), c * Vector2i(LeaderArt.frames(fx), rows), "%s: whole frames" % fx)
		check_eq(_semi(img), 0, "%s: opaque pixels" % fx)
		check(Rect2i(Vector2i.ZERO, c).has_point(LeaderArt.anchor(fx)), "%s: its place in the frame" % fx)
		if not rules.has(fx):
			continue
		check_eq(float(LeaderArt.drawn_radius(fx)), rules[fx], "%s: drawn for the rule's radius" % fx)
		check_eq(LeaderArt.grow_for(fx, rules[fx]), 1.0, "%s: drawn 1:1" % fx)
		var far: float = 0.0
		for y: int in img.get_height():
			var dy: float = y % c.y + 0.5 - LeaderArt.anchor(fx).y
			if dy < 0.0 and fx != LeaderArt.SWEEP:
				continue  # upwards a flame or a hopping stone stands over the ground
			for x: int in img.get_width():
				if img.get_pixel(x, y).a8 > 0:
					far = maxf(far, Vector2(x % c.x + 0.5 - LeaderArt.anchor(fx).x, dy).length())
		check(far <= rules[fx] + 1.0 and far >= rules[fx] - 3.0, "%s: reaches as far as it hurts (%.1f of %d px)" % [fx, far, roundi(rules[fx])])
	for look: int in LeaderArt.PILLAR_LOOKS:
		var img: Image = LightGen.to_rgba8(LeaderArt.pillar(look).get_image())
		check_eq(img.get_size(), PillarArt.SIZE, "the pillar's look %d: PillarArt's size (origin)" % look)
		check_eq(img.get_used_rect().end.y - 1, PillarArt.BOTTOM_ROW, "the pillar's look %d stands on the same row" % look)
		check_eq(LeaderArt.pillar_glint(look).get_image().get_used_rect().has_area(), look > 0, "its glints: from the first crack on")


## The sweep's picture turned to each direction points there; the fire runs clockwise, mirrored the other way.
func _check_sweep() -> void:
	for mirrored: bool in [false, true]:
		for i: int in 64:
			var dir: Vector2 = Vector2.from_angle(TAU * i / 64.0)
			var pose: Array = LeaderArt.sweep_pose(dir, mirrored)
			var row: int = pose[0]
			var turn: Transform2D = pose[1]
			var drawn: Vector2 = turn * Vector2.from_angle((row - LeaderArt.SWEEP_ROWS / 2) * TAU / LeaderArt.SWEEP_STEPS)
			check(row >= 0 and row < LeaderArt.SWEEP_ROWS and absf(drawn.angle_to(dir)) <= TAU / LeaderArt.SWEEP_STEPS / 2.0 + 0.001,
				"the sweep at %d of 64%s: row %d" % [i, " mirrored" if mirrored else "", row])
			check_eq(turn.determinant() < 0.0, mirrored, "its way round")


func _check_view() -> void:
	var d: WorldData = B.open_dungeon()
	var a: Arena = B.fight_on(d, B.test_room([Vector2i(17, 12), Vector2i(25, 12)]))
	var host: Node2D = Node2D.new()
	var entities: Node2D = Node2D.new()
	host.add_child(entities)
	add_node(host)
	var v: BossFightView = BossFightView.new()
	host.add_child(v)
	v.setup(a.boss, entities)
	var p: Player = Player.new()
	p.setup(d, "paladin", B.near_home(a, Vector2(30, 0)))
	add_node(p)
	var party: Array[Player] = [p]
	a.boss.wake(party)
	var burst: bool = false
	var flown: Dictionary[int, BossFight.Bolt] = {}
	var lanes: Dictionary[int, float] = {}
	var lane_checks: int = 0
	for what: int in [BossSim.Attack.CLEAVE, BossSim.Attack.VOLLEY, BossSim.Attack.BURN]:
		p.vitals.hp = Config.PLAYER_HP_MAX
		a.boss.sim.recover = 9999
		a.boss.begin_attack(what, p, party)
		for t: int in 100:
			B.run_world(a, party, 1)
			a.boss.sim.recover = 9999
			v.sync()
			var bs: BossSim = a.boss.sim
			if bs.state == BossSim.State.ATTACK and bs.attack == BossSim.Attack.VOLLEY and not bs.volley_dirs.is_empty():
				var from: Vector2 = Combat.body_point(bs.pos)
				var most: float = BossSim.attack_num(BossSim.Attack.VOLLEY, "range_px")
				var kept: PackedFloat64Array = v.lane_reaches(from, bs.volley_dirs, most)
				for i: int in bs.volley_dirs.size():
					lane_checks += 1
					if kept[i] != a.boss.beam_reach(from, bs.volley_dirs[i], most):
						fail("perf [4] the kept lane %d is beam_reach's" % [i])
			burst = burst or not v.bursts.is_empty()
			for bolt: BossFight.Bolt in a.boss.bolts:
				if not flown.has(bolt.id):
					check((bolt.origin - Vector2(0.0, Config.SHOT_DRAW_LIFT_PX) - LeaderArt.lane_start(bs)).cross(bolt.dir) == 0.0,
						"a bolt is drawn along its lane")
					flown[bolt.id] = bolt
					lanes[bolt.id] = a.boss.beam_reach(bolt.origin, bolt.dir, BossSim.attack_num(BossSim.Attack.VOLLEY, "range_px"))
			if what == BossSim.Attack.CLEAVE:
				check(v.boss.light.position.y >= -LeaderArt.LIGHT_UP_PX, "the cleave, tick %d: the light stays low, on whoever stands before him" % t)
			if v.boss.body.texture != BossView.sheet(v.boss.anim) or not Rect2(Vector2.ZERO, v.boss.body.texture.get_size()).encloses(v.boss.body.region_rect):
				fail("%s tick %d: the wrong picture" % [BossSim.ATTACK_NAMES[what], t])
				break
		await await_frames(2)  # the layers draw (a script error in a draw fails the run)
	check(burst, "a bolt that is gone bursts")
	check(lane_checks > 0, "perf [4] the volley's kept lanes were asked")
	var past: int = 0
	for id: int in flown:
		var far: float = flown[id].origin.distance_to(flown[id].pos)
		if flown[id].stopped_by == "player":
			continue
		past += 1
		check(absf(far - lanes[id]) <= 4.0, "a lane is as long as its bolt flies (%.0f of %.0f px, %s)" % [lanes[id], far, flown[id].stopped_by])
	check(past > 0, "bolts that flew their whole way")
	check(v.bolts_at.is_empty() and v.bolts_from.is_empty() and v.bursts.is_empty(), "nothing of the bolts is kept")
	check((v.pillar_nodes[0].get_node(^"Sprite") as Sprite2D).texture == LeaderArt.pillar(0), "his pillar")
	a.boss.pillars[0].hits = 9
	a.boss.pillars[0].falling = roundi(Config.BOSS_PILLARS["telegraph_ticks"])
	for t: int in roundi(Config.BOSS_PILLARS["telegraph_ticks"]) + BossFight.DEBRIS_SHOW_TICKS + 2:
		B.run_world(a, party, 1)
		v.sync()
		if t % 20 == 0:
			await await_frames(1)
	check(a.boss.pillars[0].fallen and v.looks[0] == 3, "the fallen pillar's look")
	a.boss.sim.stun_ticks = 30
	v.sync()
	check_eq([v.boss.anim, v.boss.frame], [BossSim.Anim.HURT, LeaderArt.STUN_FRAME], "stunned")
	a.boss.hit(999999, p.get_instance_id())
	B.run_world(a, party, 60)
	v.sync()
	await await_frames(1)
	check_eq(v.boss.frame, BossSim.FRAME_COUNTS[BossSim.Anim.DEATH] - 1, "he lies")
	v.sync()
	var drawn: Vector2i = Vector2i(v.ground_redraws, v.above_redraws)
	for t: int in 10:
		B.run_world(a, party, 1)
		v.sync()
	check_eq(Vector2i(v.ground_redraws, v.above_redraws), drawn, "perf [4] nothing moves: the layers are not drawn again")
	check(v.boss.light.enabled, "the fallen brazier's embers give a little light")
	check(v.boss.light.energy < Config.BOSS_FIRE_LIGHT_ENERGY * 0.6 and v.boss.light.position.y > -12.0, "faint, on the ground")
	v.clear()


## Asleep its fire, the saint's halo too, burns low: up at once as it wakes, down slowly as it lies down again; the body stays as it is.
func _check_ember() -> void:
	for saint: bool in [false, true]:
		var b: BossSim = BossSim.new()
		if saint:
			b.id = BossSim.SAINT
		b.hp_max = 100
		b.hp = 100
		var v: BossView = SaintView.new() if saint else BossView.new()
		var full: float = Config.SAINT_LIGHT_ENERGY if saint else Config.BOSS_FIRE_LIGHT_ENERGY
		var low: float = Config.BOSS_FIRE_ASLEEP
		check(low <= 0.5, "less than half of it")
		CombatView.steps = 1
		b.state = BossSim.State.SLEEP
		v.show_sim(b)
		check(is_equal_approx(v.light.energy, full * low) and is_equal_approx(v.glow.modulate.r, low) and v.glow.modulate.a == 1.0 and v.body.modulate == Color.WHITE,
			"asleep at the first look: embers (%.2f)" % v.light.energy)
		b.state = BossSim.State.CHASE
		for t: int in Config.BOSS_FIRE_RISE_TICKS:
			v.show_sim(b)
		check(is_equal_approx(v.light.energy, full) and v.glow.modulate.is_equal_approx(Color.WHITE), "awake it is up within %d ticks" % Config.BOSS_FIRE_RISE_TICKS)
		b.state = BossSim.State.SLEEP
		for t: int in Config.BOSS_FIRE_SINK_TICKS / 2:
			v.show_sim(b)
		check(absf(v.light.energy - full * (1.0 + low) / 2.0) < 0.02, "half a second after it lay down it is halfway")
		for t: int in Config.BOSS_FIRE_SINK_TICKS / 2 + 1:
			v.show_sim(b)
		check(is_equal_approx(v.light.energy, full * low), "then embers again")
		v.free()


## A bolt's end as the view shows it: [how it ended, whether it only goes out], on the host's fight and on a session's mirror.
func _check_ends() -> void:
	var d: WorldData = B.open_dungeon()
	var a: Arena = B.fight_on(d, B.test_room([]))
	var host: Node2D = Node2D.new()
	var entities: Node2D = Node2D.new()
	host.add_child(entities)
	add_node(host)
	var v: BossFightView = BossFightView.new()
	host.add_child(v)
	v.setup(a.boss, entities)
	var p: Player = Player.new()
	p.setup(d, "paladin", B.near_home(a, Vector2(40, 0)))
	add_node(p)
	var party: Array[Player] = [p]
	a.boss.wake(party)
	a.boss.begin_attack(BossSim.Attack.VOLLEY, p, party)
	while a.boss.bolts.is_empty() and a.boss.sim.state == BossSim.State.ATTACK:
		B.run_world(a, party, 1)
	var first: BossFight.Bolt = a.boss.bolts[0]
	B.run_world(a, party, 3)
	v.sync()
	check(not LeaderArt.behind(first.pos, a.boss.sim.pos - Vector2(0.0, 30.0)) and LeaderArt.behind(Vector2(2, -20), Vector2.ZERO)
		and not LeaderArt.behind(Vector2(14, -20), Vector2.ZERO), "what bursts behind his figure goes under it, the rest over")
	a.boss.hit(999999, p.get_instance_id())
	B.run_world(a, party, 1)
	v.sync()
	check_eq(v.bursts.size(), BossSim.attack_int(BossSim.Attack.VOLLEY, "bolts"), "he dies: his bolts are gone")
	check(v.bursts.all(func(b: BossFightView.Burst) -> bool: return b.out), "and only go out")
	# Review (12-12): his figures hidden (the local player left the map; CombatView's catch-up syncs it so before it shows again): what burst
	# meanwhile does not play on the return.
	entities.visible = false
	v.sync()
	check(v.bursts.is_empty(), "out of sight: the bursts are dropped")
	entities.visible = true
	# the mirror: two bolts, one stopped by a player, one by his death
	var net: NetBoss = NetBoss.new(a.boss)
	v.bursts.clear()
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	for id: int in [901, 902, 903]:
		e = NetProtocol.ShotEvent.new()
		e.kind = NetProtocol.ShotEvent.Kind.BOLT
		e.id = id
		e.tick = 100
		e.pos = B.near_home(a, Vector2(0, id - 900))
		net.on_event(e)
	net.sample(110.0, 104.0)
	v.sync()
	check_eq(v.bolts_at.size(), 3, "the mirror: three bolts drawn")
	e = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.BOLT_END
	e.id = 901
	e.tick = 111
	e.why = NetProtocol.BOLT_STOPS.find("player")
	net.on_event(e)
	net.sample(112.0, 106.0)
	v.sync()
	check(v.bursts.size() == 1 and not v.bursts[0].out, "the mirror: one that hit bursts")
	e = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.BOLT_END
	e.id = 902
	e.tick = 115
	e.why = NetProtocol.BOLT_STOPS.find("spent")
	net.on_event(e)
	e = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.BOSS_STOP
	e.tick = 115
	e.flags = NetProtocol.BOSS_STOP_FIRE
	net.on_event(e)
	net.sample(116.0, 110.0)
	v.sync()
	check(v.bursts.size() == 3 and v.bursts[1].out and v.bursts[2].out, "the mirror: one at the end of its range and one in the air when he died go out")
	v.clear()
