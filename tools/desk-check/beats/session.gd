extends SceneTree
## The same in a session, on both machines at once (no window needed; session.txt, the two lines together): a first blow and each skill of the host's and of the
## guest's, by turns. Each machine tells on which tick, from the one on which the figure it draws shows the picture that lands, each other thing begins there:
## what there is (cast, strike, zone, burst, splash, shot, flask), the band, the pose that holds, the foe's loss, each sound (s:). `own`: whose machine it is, else a friend's.
## Told as APART: what there is begins more than NEAR ticks from the picture.
const TURN: int = 330  # ticks: the slowest (the bulwark) ends 192 after the press
const FROM: int = 6000
const NEAR: int = 2
const WAYS: Array[int] = [0, 3]
const KEYS: Array[StringName] = [&"use_item", &"skill_1", &"skill_2", &"skill_signature", &"skill_3", &"skill_3"]
const SLOTS: Array[int] = [-1, Skills.Slot.IDENTITY, Skills.Slot.WEAPON, Skills.Slot.SIGNATURE, Skills.Slot.CHOICE, Skills.Slot.CHOICE]
const PUTS: Array[String] = ["cast", "strike", "zone", "burst", "splash", "shot", "flask"]
var _main: Main
var _host: bool = false
var _at: Vector2
var _apart: int = 0
var _armed: int = -1  # the slot his weapon is in
var _put_id: Dictionary[String, Dictionary] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	_main = current_scene
	if View3D.live == null and DisplayServer.get_name() == "headless":
		_main.add_child(View3D.new(_main))
	_host = _main.net.is_host()
	while _main.net.slots().size() < 2 or _main.folk == null or View3D.live == null:
		await physics_frame
	await _wait(120)
	_main.camera.lead_on = false
	_main.first_dodge.knows = true
	_at = _main.world.data.altar_center_px() + Vector2(0, 72)
	if _host:
		for page: String in Config.CLASSES:
			_main.world_collection().put_test_page(page, 99)
		_main.day_clock.set_ticks(FROM)
		_main.net.host._phase_sent = -1
	while _main.day_clock.ticks < FROM or _main.day_clock.ticks > FROM + 200:
		await physics_frame
	var turn: int = 0
	for way: int in WAYS:
		for k: int in KEYS.size():
			for hosts: bool in [true, false] as Array[bool]:
				turn += 1
				await _turn(FROM + 300 + turn * TURN, k, way, hosts)
	print("BEAT done: %d apart, bad=%d%s" % [_apart, _main.net.bad_messages, "" if _host else " (%d of a fight's, %d of skills)" % [_main.net.client.bad_combat, _main.net.client.bad_skills]])
	await _wait(60)
	quit()


func _him(hosts: bool) -> Player:
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		if (m == _main.net.local) == (hosts == _host):
			return m.player
	return null


func _turn(from: int, k: int, way: int, hosts: bool) -> void:
	var p: Player = _him(hosts)
	var mine: bool = hosts == _host
	var towards: Vector2 = MapCam.now.on_map(Vector2.from_angle(way * PI / 4.0))
	while _main.day_clock.ticks < from - 200:
		await physics_frame
	var id: StringName = &""
	if SLOTS[k] >= 0:
		id = Skills.choices(p.class_id())[k - 4] if SLOTS[k] == Skills.Slot.CHOICE else Skills.kit_skill(p.class_id(), SLOTS[k])
	if mine and SLOTS[k] == Skills.Slot.CHOICE and p.skills.choice != id:
		_main.ask_choice(Skills.num_i(id, "number"))
	if mine:
		if _armed < 0:
			_armed = p.inventory.selected
		_main.net.queue_op(_main.request(NetProtocol.Op.SELECT, 1 if id == Skills.POTION_THROW else _armed))
		p.test_aim = towards * (20.0 if id != Skills.POTION_THROW else 80.0)
	if _host:
		_ready(p, towards)
	while _main.day_clock.ticks < from - 2:
		_rested(p)
		if _host and id == Skills.STAR_RAIN and _main.day_clock.ticks == from - 30:
			_main.arena_here().casts.note(p.get_instance_id(), _main.arena_here().heretics[0])
		await physics_frame
	_rested(p)
	_note_new(p, true)
	var first: Dictionary[String, int] = {}
	var heard: Dictionary[StringName, int] = Sfx._live.played.duplicate()
	var hp: int = _foe_hp(p)
	var move: StringName = &""
	if mine:
		Input.action_press(KEYS[k])
	for t: int in 125:
		await physics_frame
		if t == 3 and mine:
			Input.action_release(KEYS[k])
		var tall: TallFigure = p.character.tall
		if tall != null and not first.has("picture"):
			var m: TallSheet.Move = tall._shows
			if tall._row < m.lands.size() and tall._shown == m.lands[tall._row]:
				move = tall._in
				first["picture"] = t
		if p.swing_arc.visible:
			_note(first, "band", t)
		if p._hold_to >= 0:
			_note(first, "holds", t)
		for what: String in _note_new(p, false):
			_note(first, what, t)
		if _foe_hp(p) < hp:
			_note(first, "loss", t)
		hp = _foe_hp(p)
		if _host and hp < HereticSim.new().hp / 2:
			_main.arena_here().heretics[0].hp = HereticSim.new().hp
		for ev: StringName in Sfx._live.played:
			if Sfx._live.played[ev] > heard.get(ev, 0) and not String(ev).begins_with("step"):
				_note(first, "s:" + ev, t)
	var zero: int = first.get("picture", -1)
	var keys: Array = first.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return first[x] < first[y] or first[x] == first[y] and x < y)
	var line: PackedStringArray = []
	var put: int = 999
	for what: String in keys:
		if what != "picture":
			line.append("%s %d" % [what, first[what] - zero])
		if what in PUTS:
			put = mini(put, first[what] - zero)
	var named: String = "%s %s %s way %d" % ["own" if mine else "friend", p.class_id(), id if not id.is_empty() else &"blow", way]
	if zero < 0 or put != 999 and absi(put) > NEAR:
		_apart += 1
		print("APART %s: %s" % [named, "no picture" if zero < 0 else str(put)])
	print("BEAT %s %s as %s, %d after the press: %s" % ["host" if _host else "guest", named, move, zero, ", ".join(line)])


func _note(first: Dictionary[String, int], what: String, t: int) -> void:
	if not first.has(what):
		first[what] = t


## The host's part before a turn: both in their places, a foe that stands before him whose turn it is.
func _ready(p: Player, towards: Vector2) -> void:
	var a: Arena = _main.arena_here()
	a.heretics.clear()
	a.casts.clear()
	a.zones.clear()
	for slot: int in _main.net.slots():
		var q: Player = _main.net.members[slot].player
		q.teleport(_at if q == p else _at - towards * 40.0)
	if p.class_id() == "herbalist":
		p.inventory.slots[1] = ItemStack.new(&"potion_poison", ItemDB.get_def(&"potion_poison").stack_max, ItemDB.Grade.COMMON)
		p.inventory.slots[2] = ItemStack.new(Config.HERBALIST_MATERIAL_ITEM, ItemDB.get_def(Config.HERBALIST_MATERIAL_ITEM).stack_max, ItemDB.Grade.COMMON)
		p.inventory.changed.emit()
		for slot: int in _main.net.slots():
			_main.net.members[slot].inventory_dirty = true
	var h: HereticSim = a.spawn_heretic(_at + towards * 20.0, HereticSim.KNIFE)
	h.stun_ticks = 900


func _rested(p: Player) -> void:
	p.skills.cooldowns.fill(0)
	p.skills.resource = Skills.resource_cap(p.class_id())
	p.vitals.stamina = Config.STAMINA_MAX
	if _host:
		p.vitals.hp = 40


func _foe_hp(_p: Player) -> int:
	var a: Arena = _main.arena_here()
	return a.heretics[0].hp if a != null and not a.heretics.is_empty() else 0


## What is there that was not at the last look. `all`: only remember.
func _note_new(_p: Player, all: bool) -> Array[String]:
	var out: Array[String] = []
	var a: Arena = _main.arena_here()
	if a == null:
		return out
	for row: Array in [["cast", a.casts.list], ["strike", a.strikes], ["zone", a.zones], ["burst", a.bursts], ["splash", a.splashes], ["shot", a.shots], ["flask", a.flasks]]:
		var kind: String = row[0]
		var had: Dictionary = _put_id.get(kind, {})
		var now: Dictionary[int, bool] = {}
		var things: Array = row[1]
		for one: Object in things:
			var id: int = one.get(&"id")
			now[id] = true
			if not all and not had.has(id) and not kind in out:
				out.append(kind)
		_put_id[kind] = now
	return out


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame
