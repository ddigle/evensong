extends "film.gd"
## How much of a fight does what the skills and the blows throw over the foes hide them, and which part of it? Not the worst moment: five players fight the first
## dungeon's ambush by themselves (its own wave, which strikes by its own rules; a skill whenever it is ready and paid for), and every EVERY ticks the fight
## stands still, whatever is in the picture then, and is drawn again: without anything thrown over it (clean), and with one part of that alone (PARTS).
## For each foe near the player the pixels that are his in the clean picture are compared (_alike, _over).
## Words: OUT/often_<--tag>.txt, a line for each foe of each moment ("!": he is about to strike): how alike his pixels are, 1 (the same but for the light on him) to 0 and less (nothing of him
## left), and how much of him is another colour, in the whole picture and with each part alone. Pictures: OUT/often_<tag>_<n>_<whole|clean>.png of every KEEPs moment.
## Read against the pictures: not to be made out below 0.5 alike or above 0.5 another colour (a teal cap over a grey foe is all over him at 0.51), half of him at
## 0.25; under 0.2 he is all there. 2026-12-30: 3% of the near foes without a choice skill, 8% with, and of those about to strike 2 of 62;
## in the wide dungeon's own picture (a build that has its art, game/art/deep) 4%, 10% and 2 of 63.
## The allies stand where film.gd puts them, for they have nobody to walk them: a fight of people is looser. The lines are in often.txt.

const EVERY: int = 53
const KEEP: int = 5
## Closed after 90 s by run.ps1; it ends by itself before that.
const SECONDS: int = 72
const PARTS: PackedStringArray = ["casts", "lamps", "sparks", "numbers", "bursts", "dust"]
## A foe's figure on the picture, in its px round his feet, and how far from the player one counts.
const BOX: Rect2i = Rect2i(-13, -34, 26, 36)
const NEAR_PX: float = 90.0
## Of 765: from here on a pixel is a person's (he is taken away: it changes), or another colour.
const HIS: int = 40
const OTHER: int = 150
const FEWEST: int = 120

var _tag: String = "a"
var _pick: int = 0
var _coming: Array[StringName] = []


func _go() -> void:
	var started: int = Time.get_ticks_msec()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.get_slice("=", 1)
		elif arg.begins_with("--pick="):
			_pick = arg.get_slice("=", 1).to_int()
	var blind: bool = DisplayServer.get_name() == "headless"  # then only the course is run
	while not current_scene is Main or (current_scene as Main).allies.is_empty() or View3D.live == null and not blind:
		await process_frame
	_main = current_scene
	_all = [_main.player]
	_all.append_array(_main.allies)
	var out: String = OS.get_environment("OUT")
	if not out.is_empty():
		_log = FileAccess.open("%s/often_%s.txt" % [out, _tag], FileAccess.WRITE)
	SkillAim.on = false
	var middle: Vector2 = _main.player.sim_position
	for p: Player in _all:
		_ready_one(p, _near(p, middle + STANDS[p.class_id()]))
		if CliOptions.current().test_choice:
			p.skills.choice = Skills.choices(p.class_id())[_pick]
	_main.camera.follow()
	for i: int in 200:
		await process_frame
	var a: Arena = _main.arenas[_main.current_map]
	a.heretics.clear()
	var from: int = Engine.get_physics_frames()
	var n: int = 0
	var age: int = 0
	while Time.get_ticks_msec() - started < SECONDS * 1000 and n < (40 if not blind else 60):
		while Engine.get_physics_frames() < from + age:
			await physics_frame
		_send(a, middle, age)
		for p: Player in _all:
			p.vitals.hp = maxi(p.vitals.hp, 60)
			_fight_on(p, a)
		age += 1
		if age % EVERY == 0:
			_let_go()
			await _look(n, a, blind)
			n += 1
			from = Engine.get_physics_frames() - age
	_say("OFTEN %s end moments=%d ticks=%d seconds=%.0f" % [_tag, n, age, (Time.get_ticks_msec() - started) / 1000.0])
	quit()


## The ambush's wave for so many people, one every half second from round about, and again when it is nearly beaten.
func _send(a: Arena, middle: Vector2, age: int) -> void:
	if _coming.is_empty() and a.heretics.filter(func(h: HereticSim) -> bool: return h.alive()).size() < 2:
		_coming = Ambush.wave(a.map_id, a.people_pct())
	if age % 30 == 0 and not _coming.is_empty():
		var kind: StringName = _coming.pop_front()
		a.spawn_heretic(_near(_all[0], middle + Vector2(84.0, 0.0).rotated(age * 0.7)), kind)


## What `p` does in a tick: at the nearest foe the first skill that is ready and paid for, else the weapon.
func _fight_on(p: Player, a: Arena) -> void:
	var mine: bool = p == _all[0]
	if mine:
		if Engine.get_physics_frames() <= _pressed_at + 1:
			return
		_let_go()
	if not p.vitals.alive() or p.mid_action():
		return
	var foe: HereticSim = null
	for h: HereticSim in a.heretics:
		if h.alive() and (foe == null or h.pos.distance_to(p.sim_position) < foe.pos.distance_to(p.sim_position)):
			foe = h
	if foe == null or foe.pos.distance_to(p.sim_position) > 110.0:
		return
	var to: Vector2 = foe.pos - p.sim_position - Vector2(0, 8)
	var slot: int = -1
	for s: int in [Skills.Slot.SIGNATURE, Skills.Slot.CHOICE, Skills.Slot.IDENTITY]:
		if slot < 0 and p.skills.cooldown(s) == 0 and Skills.refusal(p, s).is_empty():
			slot = s
	if mine:
		p.test_aim = to
		_held = &"use_item" if slot < 0 else [&"skill_1", &"skill_2", &"skill_3", &"skill_signature"][slot]
		_pressed_at = Engine.get_physics_frames()
		Input.action_press(_held)
	else:
		p.tick_controls(Vector2i.ZERO, p.sim_position + to, true, slot < 0, false, 1.0 / 60.0, false, false, slot >= 0, slot)


## The moment as it is, clean, with nobody in it, and with each part alone.
func _look(n: int, a: Arena, blind: bool) -> void:
	var on: String = ""
	for c: ChoiceCasts.Cast in a.casts.list:
		on += "%s " % c.skill
	for b: Arena.Burst in a.bursts:
		on += "%s@%d " % [Arena.BurstKind.keys()[b.kind], b.age]
	_say("MOMENT %s %d foes=%d on=[%s]" % [_tag, n, a.heretics.filter(func(h: HereticSim) -> bool: return h.alive()).size(), on.strip_edges()])
	if blind:
		return
	paused = true
	var v: View3D = View3D.live
	var parts: Dictionary[String, Array] = _parts(v)  # those that are to be seen now
	var taken: Dictionary[String, Image] = {"whole": await _draw()}
	for part: String in PARTS:
		_show(parts[part], false)
	taken["clean"] = await _draw()
	v.cards.visible = false
	taken["nobody"] = await _draw()
	v.cards.visible = true
	for part: String in PARTS:
		if parts[part].is_empty():
			continue
		_show(parts[part], true)
		taken[part] = await _draw()
		_show(parts[part], false)
	for part: String in PARTS:
		_show(parts[part], true)
	var bytes: Dictionary[String, PackedByteArray] = {}
	for what: String in taken:
		taken[what].convert(Image.FORMAT_RGB8)
		bytes[what] = taken[what].get_data()
	var size: Vector2i = taken["whole"].get_size()
	var k: int = roundi(size.x / v.get_viewport().get_visible_rect().size.x)
	for h: HereticSim in a.heretics:
		if not h.alive() or h.pos.distance_to(_all[0].sim_position) > NEAR_PX:
			continue
		var feet: Vector2i = Vector2i(v.on_screen(h.pos).round())
		var his: PackedInt32Array = []
		for y: int in range(feet.y + BOX.position.y, feet.y + BOX.end.y):
			for x: int in range(feet.x + BOX.position.x, feet.x + BOX.end.x):
				var at: int = ((y * k + k / 2) * size.x + x * k + k / 2) * 3
				if x >= 0 and y >= 0 and (x + 1) * k <= size.x and (y + 1) * k <= size.y and _far(bytes["clean"], bytes["nobody"], at) > HIS:
					his.append(at)
		if his.size() < FEWEST:
			continue
		var line: String = "FOE %s %d %s%s at=%d,%d away=%d px=%d" % [_tag, n, h.kind, "!" if h.telegraphing() else "", feet.x, feet.y, h.pos.distance_to(_all[0].sim_position), his.size()]
		for what: String in ["whole"] + Array(PARTS):
			line += " %s=%s" % [what, "%.2f/%.2f" % [_alike(bytes["clean"], bytes[what], his), _over(bytes["clean"], bytes[what], his)] if bytes.has(what) else "1.00/0.00"]
		_say(line)
	if n % KEEP == 0:
		for what: String in ["whole", "clean"]:
			taken[what].save_png("%s/often_%s_%02d_%s.png" % [OS.get_environment("OUT"), _tag, n, what])
	paused = false


## What is thrown over the picture, by PARTS.
func _parts(v: View3D) -> Dictionary[String, Array]:
	var out: Dictionary[String, Array] = {"casts": [v.casts], "lamps": [v.glints], "sparks": [], "numbers": [], "bursts": [], "dust": [v.debris]}
	for n: Node in Feel._live.get_children():
		if n is Feel.Spark:
			out["sparks"].append(n)
		elif n is Feel.Number:
			out["numbers"].append(n)
	for c: Cards3D.Card in v.cards._of.values():
		if is_instance_valid(c.node) and ["Burst_", "Splash_", "Flare_"].any(func(its: String) -> bool: return c.node.name.begins_with(its)):
			out["bursts"].append(c.loft)  # over the picture whole (Cards3D.OVERLAYS)
	return out


static func _show(them: Array, on: bool) -> void:
	for one: Variant in them:
		if one is RID:
			var flat: RID = one
			RenderingServer.canvas_item_set_visible(flat, on)
		else:
			var thing: Object = one
			thing.set(&"visible", on)


func _draw() -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


static func _far(a: PackedByteArray, b: PackedByteArray, at: int) -> int:
	return absi(a[at] - b[at]) + absi(a[at + 1] - b[at + 1]) + absi(a[at + 2] - b[at + 2])


## How the two go up and down together over the pixels `his` (their correlation): more light or another tint all over him changes nothing, a thing before him does.
static func _alike(a: PackedByteArray, b: PackedByteArray, his: PackedInt32Array) -> float:
	var sum: PackedFloat64Array = [0.0, 0.0, 0.0, 0.0, 0.0]
	for at: int in his:
		for c: int in 3:
			var x: float = a[at + c]
			var y: float = b[at + c]
			sum[0] += x
			sum[1] += y
			sum[2] += x * x
			sum[3] += y * y
			sum[4] += x * y
	var n: float = his.size() * 3.0
	return (sum[4] - sum[0] * sum[1] / n) / sqrt(maxf((sum[2] - sum[0] * sum[0] / n) * (sum[3] - sum[1] * sum[1] / n), 1.0))


static func _over(a: PackedByteArray, b: PackedByteArray, his: PackedInt32Array) -> float:
	var n: int = 0
	for at: int in his:
		n += int(_far(a, b, at) > OTHER)
	return n / float(his.size())
