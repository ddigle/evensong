extends "table.gd"
## The same for his skills (1, 2, R and each choice of 3): on which tick from the one the skill is to land on (Skills.impact_tick) each thing begins: the picture of the
## movement it borrows, what the rules put down (cast, strike, zone, burst, splash, shot), the foe's loss (rule), the heal, the band, the hold, the shake, each sound
## (s:) and behind the + how many ticks into it its files are at their loudest. Told as LATE: a picture, or the first thing the rules put down, that is not on the tick.
## Without a window only (four minutes of play a class).
const PUTS: Array[String] = ["cast", "strike", "zone", "burst", "splash", "shot", "flask"]
const LOOKS: int = 260  # the slowest (the bulwark) ends 180 after
var _loud: Dictionary[StringName, int] = {}
var _weapon: int = 0
var _far: float = 20.0


func _go_on() -> void:
	var p: Player = _main.player
	_weapon = p.inventory.selected
	p.skill_refused.connect(func(_slot: int, id: StringName, why: String) -> void: print("BEAT %s refused: %s" % [id, why]))
	for slot: int in [Skills.Slot.IDENTITY, Skills.Slot.WEAPON, Skills.Slot.SIGNATURE, Skills.Slot.CHOICE]:
		var ids: Array[StringName] = Skills.choices(p.class_id())
		if slot != Skills.Slot.CHOICE:
			ids = [Skills.kit_skill(p.class_id(), slot)]
		for id: StringName in ids:
			if slot == Skills.Slot.CHOICE:
				p.skills.choice = id
			for way: int in 8:
				await _skill(slot, id, way)


func _skill(slot: int, id: StringName, way: int) -> void:
	var p: Player = _main.player
	var a: Arena = _main.arenas[Config.MAP_SURFACE]
	var land: int = Skills.impact_tick(id)
	var h: HereticSim = a.spawn_heretic(_at + _way(way) * 20.0, HereticSim.KNIFE)
	h.hp = 4000
	_far = 80.0 if id == Skills.POTION_THROW else 20.0  # a bottle is to be seen on its way
	h.stun_ticks = 900
	p.teleport(_at)
	p.skills.cooldowns.fill(0)
	p.skills.resource = Skills.resource_cap(p.class_id())
	p.vitals.stamina = Config.STAMINA_MAX
	p.vitals.hp = 40
	if p.class_id() == "herbalist":
		p.inventory.slots[1] = ItemStack.new(&"potion_poison", 9, 0)  # one that heals goes to whoever is near: himself
		p.inventory.slots[2] = ItemStack.new(Config.HERBALIST_MATERIAL_ITEM, 20, 0)
		p.inventory.select(1 if id == Skills.POTION_THROW else _weapon)
	for t: int in 20:
		_press(way, -1)
		await _tick()
	var first: Dictionary[String, int] = {}
	var sounds: Dictionary[StringName, int] = Sfx._live.played.duplicate()
	var had: Dictionary[String, Dictionary] = _put(a)
	var trauma: float = _main.camera.trauma
	var hp: int = p.vitals.hp
	var frames: String = ""
	var move: StringName = &""
	if id == Skills.STAR_RAIN:
		a.casts.note(p.get_instance_id(), h)  # he hit it a moment ago
	for t: int in LOOKS:
		_press(way, slot if t == 0 else -1)
		await _tick()
		var at: int = t - land
		if t == 0:
			if p.action_skill != id:
				print("LATE %s %s way %d: not cast" % [p.class_id(), id, way])
				break
			move = p.character.tall.seen_move()
		if p.action_anim >= 0 and p.action_skill == id:
			var tall: TallFigure = p.character.tall
			frames += str(tall._shown)
			var m: TallSheet.Move = tall.sheet.moves[tall.seen_move()]
			if tall._row < m.lands.size() and tall._shown == m.lands[tall._row]:
				_note(first, "picture", at)
			if p.swing_arc.visible:
				_note(first, "band", at)
			if p._hold_to >= 0:
				_note(first, "holds", at)
		var now: Dictionary[String, Dictionary] = _put(a)
		for k: String in now:
			for one: int in now[k]:
				if not had[k].has(one):
					_note(first, k, at)
		if h.hp < 4000:
			_note(first, "rule", at)
		if p.vitals.hp > hp + 1:
			_note(first, "heal", at)
		if _main.camera.trauma > trauma + 0.001:
			_note(first, "shake", at)
		trauma = _main.camera.trauma
		for ev: StringName in Sfx._live.played:
			if Sfx._live.played[ev] > sounds.get(ev, 0):
				_note(first, "s:" + ev, at)
	var keys: Array = first.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return first[x] < first[y] or first[x] == first[y] and x < y)
	var line: PackedStringArray = []
	var put: int = LOOKS
	for k: String in keys:
		line.append("%s %d%s" % [k, first[k], "+%d" % _loudest(StringName(k.substr(2))) if k.begins_with("s:") else ""])
		if k in PUTS:
			put = mini(put, first[k])
	if first.get("picture", LOOKS) != 0 and move != TallSheet.IDLE:  # a plain figure has no movement of its own
		_tell(id, way, "picture", first)
	if put != 0 and put != LOOKS:
		_late += 1
		print("LATE %s %s way %d: the rules' %d" % [p.class_id(), id, way, put])
	var row: String = "%s as %s: %s | pictures %s" % [id, move, ", ".join(line), frames]
	if not _rows.has(row):
		_rows[row] = []
	_rows[row].append(way)
	a.heretics.clear()
	await _wait(60)


func _tell(id: StringName, way: int, what: String, first: Dictionary[String, int]) -> void:
	_late += 1
	print("LATE %s %s way %d: %s %s" % [_main.player.class_id(), id, way, what, first.get(what, "never")])


## What the rules have put down by now: kind -> the ids.
func _put(a: Arena) -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	for row: Array in [["cast", a.casts.list], ["strike", a.strikes], ["zone", a.zones], ["burst", a.bursts], ["splash", a.splashes], ["shot", a.shots], ["flask", a.flasks]]:
		var ids: Dictionary[int, bool] = {}
		var all: Array = row[1]
		for one: Object in all:
			var id: int = one.get(&"id")
			ids[id] = true
		out[row[0]] = ids
	return out


## The most ticks into it that a file of `ev` is at its loudest.
func _loudest(ev: StringName) -> int:
	if _loud.has(ev):
		return _loud[ev]
	var out: int = 0
	for f: String in SfxTable.files(ev):
		var s: AudioStreamPlayback = (load(Sfx.DIR + f + ".ogg") as AudioStream).instantiate_playback()
		s.start(SfxTable.starts(f))
		var most: float = 0.0
		var when: int = 0
		for t: int in 90:
			var sum: float = 0.0
			for v: Vector2 in s.mix_audio(1.0, int(AudioServer.get_mix_rate() / Config.NET_TICK_RATE)):
				sum += v.length_squared()
			if sum > most:
				most = sum
				when = t
		out = maxi(out, when)
	_loud[ev] = out
	return out


func _press(way: int, slot: int) -> void:
	var p: Player = _main.player
	p.tick_controls(Vector2i.ZERO, p.sim_position + _way(way) * _far, true, false, false, 1.0 / 60.0, false, false, slot >= 0, slot)
