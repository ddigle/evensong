extends "res://tests/test_net_skills.gd"
## M9 review: the fixes the independent reviewers' findings asked for, offline and in sessions (the rig of tests/test_net_combat.gd):
##   - offline: a skill key pressed in the dash's tick is refused (the HUD's mark) instead of vanishing; the heal fizzles when its
##     ally is at full HP by the impact frame (nothing spent, no cooldown) or changed maps; a splash heal and a drunk heal add
##     heal threat (Main's drink and throw through main.tscn, the bottle following the ally); a heretic whose target is stale
##     (has_target off) gets no heal threat; the oath's ward counts down while its player is down; a taunt ends once its paladin
##     is down or gone (its mark with it); the ally ring is off while a panel is open and ash grey on a full-HP ally; with
##     Config.THROW_HERBALIST_ONLY off nobody else throws (key 1 is each class's identity skill)
##   - sessions: the host heals the ally the cleric's ring showed although that ally walked on (the request's picked ally within
##     Config.SKILL_PICK_LAG_PX); key 2 plays the hotbar slot the request names (a SELECT queued in the same tick cannot swap the
##     weapon: tier-1 damage and wear on the right stack, the client's inventory shows the wear); the healing mist's herbs leave
##     the client's inventory; a client's drawn healing bottle bends toward the walking ally it follows; a drunk heal adds heal
##     threat on the host; a SKILL counts once as "skill" when it starts, a SKILL with the dash in its frame is refused before the
##     budget; a blessing whose cleric goes down sends its early end; a dead player's shield and a leaver's are erased on the
##     other machines; another class's THROW is refused with the switch off (its identity cooldown untouched)

const HEALING: StringName = &"potion_healing"


func run() -> Array[String]:
	_check_dash_refuses()
	_check_input_buffer()
	_check_heal_fizzles()
	_check_heal_threat_paths()
	_check_ward_while_down()
	_check_taunt_ends()
	_check_ring_rules()
	_check_herbalist_switch_offline()
	await _check_main_paths()
	await _check_travel_drops_space()
	await _check_pick_follows_the_ring()
	await _check_queued_select()
	await _check_mist_herbs()
	await _check_flask_bends()
	await _check_host_drink_threat()
	await _check_counts_and_dash()
	await _check_zone_end_and_wards()
	await _check_throw_switch_host()
	for n: Node in _made:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


# --- helpers -------------------------------------------------------------------------------------------------

var _made: Array[Node] = []


## An open dungeon-kind map (no altar, so no light).
static func _open_world(size: Vector2i = Vector2i(40, 30)) -> WorldData:
	var d: WorldData = WorldData.new(size)
	d.map_id = Config.MAP_DUNGEON
	return d


## An offline player with the skill kit and potions.
func _mk(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	p.potions_on = true
	_made.append(p)
	return p


static func _arena(d: WorldData) -> Arena:
	var a: Arena = Arena.new()
	a.setup(d, 1)
	a.spawning = false
	a.threat_on = true
	return a


static func _stand(p: Player) -> int:
	p.begin_tick()
	return p.step_frame(NetProtocol.InputFrame.new(), 1.0 / 60.0)


## 2-1b: one tick with no key pressed, made by make_frame (a press held in the input buffer may start).
static func _stand_buffered(p: Player) -> int:
	p.begin_tick()
	return p.step_frame(p.make_frame(Vector2i.ZERO, p.sim_position + Vector2(20, 0), true, false, false), 1.0 / 60.0)


## Presses key `slot` with the mouse at `mouse` (optionally with the dash) and steps one tick. Returns the frame.
static func _key(p: Player, slot: int, mouse: Vector2, dash: bool = false) -> NetProtocol.InputFrame:
	p.begin_tick()
	var f: NetProtocol.InputFrame = p.make_frame(Vector2i(1, 0) if dash else Vector2i.ZERO, mouse, true, false, false, dash, false,
		slot == Skills.Slot.IDENTITY, slot if slot != Skills.Slot.IDENTITY else -1)
	p.step_frame(f, 1.0 / 60.0)
	return f


## A heretic on `a` held still (stunned for a long while) that is after player `t` (has a target): heal threat reaches it.
static func _engaged(a: Arena, at: Vector2, t: Player) -> HereticSim:
	var h: HereticSim = a.spawn_heretic(at)
	h.stun_ticks = 6000
	h.has_target = true
	h.target_id = t.get_instance_id()
	h.state = HereticSim.State.CHASE
	return h


# --- offline -------------------------------------------------------------------------------------------------

func _check_dash_refuses() -> void:
	var d: WorldData = _open_world()
	var m: Player = _mk(d, "miner", Vector2(160, 160))
	var why: Array[String] = []
	m.skill_refused.connect(func(_slot: int, _id: StringName, w: String) -> void: why.append(w))
	var f: NetProtocol.InputFrame = _key(m, Skills.Slot.IDENTITY, m.sim_position + Vector2(20, 0), true)
	check(f.anim < 0 and f.op == NetProtocol.Op.NONE and f.skill.is_empty() and why.is_empty(),
		"2-1b: a skill key in the dash's tick: held in the input buffer (%s), nothing in the frame" % [why])
	check(m.vitals.dashing() and m.action_anim < 0 and m.skills.cooldown(Skills.Slot.IDENTITY) == 0, "the dash goes on, nothing spent")
	var started_at: int = -1
	for i: int in Config.INPUT_BUFFER_TICKS:
		_stand_buffered(m)
		if m.action_skill == Skills.GROUND_SLAM:
			started_at = i
			break
	check(started_at >= 0 and why.is_empty(), "2-1b: the held key starts the slam once the dash is over (tick %d, %s)" % [started_at, why])
	m.clear_input_buffer()
	for i: int in Config.DASH_TICKS + Config.DASH_COOLDOWN_TICKS + 2 + 120:
		_stand(m)
	m.skills.cooldowns.fill(0)
	var f2: NetProtocol.InputFrame = _key(m, Skills.Slot.IDENTITY, m.sim_position + Vector2(20, 0))
	check(f2.skill == Skills.GROUND_SLAM and m.action_skill == Skills.GROUND_SLAM, "the same key without the dash: the slam starts")


## 2-1b: a click during a swing (not held) starts the next swing on the tick the first ends; Space during the dash's cooldown dashes
## when it is over (within Config.INPUT_BUFFER_TICKS); a click held past the buffer is dropped.
func _check_input_buffer() -> void:
	var d: WorldData = _open_world()
	var p: Player = _mk(d, "paladin", Vector2(160, 160))
	p.inventory.add(&"sword", 1)
	for i: int in p.inventory.hotbar_size:
		if p.inventory.stack_at(i) != null and p.inventory.stack_at(i).id == &"sword":
			p.inventory.select(i)
	var aim: Vector2 = p.sim_position + Vector2(20, 0)
	p.begin_tick()
	p.step_frame(p.make_frame(Vector2i.ZERO, aim, true, true, false), 1.0 / 60.0)
	var swing: int = PlayerSim.action_ticks(RigData.Anim.SWORD)
	check(p.action_anim == RigData.Anim.SWORD and swing > 4, "setup: swinging (%d ticks)" % swing)
	for i: int in swing - 4:
		_stand_buffered(p)
	p.begin_tick()
	p.step_frame(p.make_frame(Vector2i.ZERO, aim, true, true, false), 1.0 / 60.0)  # a click 3 ticks before the end
	var again: int = -1
	for i: int in 6:
		var ev: int = _stand_buffered(p)
		if ev & PlayerSim.STARTED:
			again = i
			break
	check(again >= 0 and again <= 3 and p.action_anim == RigData.Anim.SWORD and p.action_tick == 0,
		"the click late in the swing starts the next one as it ends (tick %d)" % again)
	# The same with a skill key that is refused (the locked third) pressed right after: the click is not lost with it.
	p.clear_input_buffer()
	for i: int in swing - 5:
		_stand_buffered(p)
	p.begin_tick()
	p.step_frame(p.make_frame(Vector2i.ZERO, aim, true, true, false), 1.0 / 60.0)
	p.begin_tick()
	p.step_frame(p.make_frame(Vector2i.ZERO, aim, true, false, false, false, false, false, Skills.Slot.CHOICE), 1.0 / 60.0)
	var third: bool = false
	for i: int in 8:
		third = third or _stand_buffered(p) & PlayerSim.STARTED != 0
	check(third and p.action_anim == RigData.Anim.SWORD, "a click and then a refused key late in the swing: the next swing still starts")
	p.clear_input_buffer()
	for i: int in swing + 2:
		_stand(p)
	# Space twice: the second, in the cooldown, dashes once it is over if that is within the buffer.
	p.vitals.stamina = Config.STAMINA_MAX
	p.begin_tick()
	p.step_frame(p.make_frame(Vector2i(1, 0), aim, true, false, false, true), 1.0 / 60.0)
	check(p.vitals.dashing(), "setup: dashing")
	var wait: int = p.vitals.dash_cooldown
	for i: int in wait - Config.INPUT_BUFFER_TICKS / 2:
		_stand(p)
	p.begin_tick()
	p.step_frame(p.make_frame(Vector2i(1, 0), aim, true, false, false, true), 1.0 / 60.0)
	var dashed: bool = false
	for i: int in Config.INPUT_BUFFER_TICKS:
		if _stand_buffered(p) & PlayerSim.DASHED:
			dashed = true
			break
	check(dashed, "Space late in the cooldown dashes as it ends")
	_check_buffered_for_then()
	_check_first_blow()
	_check_waits_out()
	_check_reeling()
	_check_cooled_soon()
	_check_out_of_breath()


## Space either dashes within Config.INPUT_BUFFER_TICKS (of the end of a stagger too) or says at once that the stamina is short, never both nor neither.
func _check_out_of_breath() -> void:
	var p: Player = _mk(_open_world(), "paladin", Vector2(160, 160))
	p.gear_on = false
	var hud: Hud = Hud.new()
	add_node(hud)
	hud.bind(p.inventory)
	hud.bind_player(p)
	var said: Array[int] = [0]
	p.dash_refused.connect(func() -> void: said[0] += 1)
	var goes: int = 0
	var words: int = 0
	for reels: bool in [false, true]:
		for wait: int in [0, 3, 11, 12, 30]:
			for lacks: int in [0, 1, 4, 5, 6, 7, 14, 15, 16, 35]:
				p.clear_input_buffer()
				p.vitals.stamina = Config.STAMINA_MAX
				for i: int in 60:
					_stand(p)
				p.vitals.hp = Config.PLAYER_HP_MAX
				p.vitals.invuln_ticks = 0
				if reels:
					p.take_hit(1)
				p.vitals.stamina = Config.DASH_STAMINA - lacks
				p.vitals.stamina_wait = wait
				p.vitals.regen_tick = 0
				said[0] = 0
				var dashed: bool = false
				p.begin_tick()
				dashed = p.step_frame(p.make_frame(Vector2i(1, 0), p.sim_position, true, false, false, true), 1.0 / 60.0) & PlayerSim.DASHED != 0
				var at_once: int = said[0]
				for i: int in Config.HURT_TICKS + Config.INPUT_BUFFER_TICKS + 5:
					dashed = _stand_buffered(p) & PlayerSim.DASHED != 0 or dashed
				goes += int(dashed)
				words += at_once
				check(int(dashed) + at_once == 1 and said[0] == at_once, "%d short, %d ticks before it comes back%s: he dashes or is told (%s, %d)" % [
					lacks, wait, ", reeling" if reels else "", dashed, said[0]])
	check(goes > 20 and words > 20, "both happen (%d, %d)" % [goes, words])
	hud.bind_player(p)
	var before: String = hud.vitals_key()
	p.dash_refused.emit()
	check(hud._skill_text == NamesKo.DASH_REFUSED and hud._skill_text_refused and hud.vitals_key() != before, "the HUD says it and marks the bar")


## A skill's key pressed less than Config.INPUT_BUFFER_TICKS before its cooldown is over (or before it could follow what he is doing) goes on the tick it
## is; with more left it is refused as ever.
func _check_cooled_soon() -> void:
	const S: int = Skills.Slot.WEAPON
	var p: Player = _mk(_open_world(), "paladin", Vector2(160, 160))
	p.inventory.add(&"sword", 1)
	p.gear_on = false
	var swing: int = PlayerSim.action_ticks(RigData.Anim.SWORD)
	var why: PackedStringArray = []
	p.skill_refused.connect(func(_slot: int, _id: StringName, w: String) -> void: why.append(w))
	# Each row: how far into a swing he is (-1: he stands), the ticks of the cooldown left, those till the skill begins (-1: refused).
	const SOON: int = Config.INPUT_BUFFER_TICKS - 1
	var lands: int = Player.impact_tick_of(&"sword", RigData.Anim.SWORD)
	for row: Array in [[-1, 1, 1], [-1, 5, 5], [-1, SOON, SOON], [-1, SOON + 1, -1], [-1, 60, -1], [10, 1, lands - 10], [10, 30, 30],
			[10, swing - 11, swing - 11], [10, swing, swing], [10, swing + 1, -1], [10, 200, -1]]:
		var at: int = row[0]
		var left: int = row[1]
		var goes: int = row[2]
		var label: String = "%s, %d ticks of the cooldown left" % ["standing" if at < 0 else "%d ticks into a swing" % at, left]
		p.clear_input_buffer()
		for i: int in 120:
			_stand(p)
		p.skills.cooldowns.fill(0)
		if at >= 0:
			_click(p)
			for i: int in at:
				_stand(p)
			check_eq(p.action_tick, at, "setup: %s" % label)
		p.skills.start_cooldown(S, left)
		why.clear()
		_key(p, S, p.sim_position + Vector2(20, 0))
		check_eq(p.waiting_skill(), S if goes > 1 else -1, "%s: the HUD's mark" % label)
		var began: int = -1
		for i: int in swing + 40:
			if _stand_buffered(p) & PlayerSim.STARTED:
				began = i + 1
				break
		check_eq(began, goes, label)
		check_eq(why.size(), 0 if goes >= 0 else 1, "%s: what is said (%s)" % [label, why])
	# The attack held down all the while: the next swing makes way for those few ticks.
	for left: int in [swing - 5, swing + 5]:
		p.clear_input_buffer()
		for i: int in 120:
			_stand(p)
		p.skills.cooldowns.fill(0)
		var aim: Vector2 = p.sim_position + Vector2(20, 0)
		p.begin_tick()
		p.step_frame(p.make_frame(Vector2i.ZERO, aim, true, true, true), 1.0 / 60.0)
		p.skills.start_cooldown(S, left)
		p.begin_tick()
		p.step_frame(p.make_frame(Vector2i.ZERO, aim, true, false, true, false, false, false, S), 1.0 / 60.0)
		var ticks: int = 1
		var looks: bool = true
		while p.action_skill.is_empty() and ticks < 3 * swing:
			p.begin_tick()
			var f: NetProtocol.InputFrame = p.make_frame(Vector2i.ZERO, aim, false, false, true)
			looks = looks and f.look >= 0
			p.step_frame(f, 1.0 / 60.0)
			ticks += 1
		check(looks, "and he faces the mouse all the while")
		check_eq(ticks, left + 1, "the attack held, %d ticks of the cooldown left: the skill goes before the next swing, or in the place of the rest of this one" % left)
	p.clear_input_buffer()
	for i: int in 120:
		_stand(p)
	p.skills.start_cooldown(Skills.Slot.SIGNATURE, 5)
	p.skills.resource = 0
	why.clear()
	_key(p, Skills.Slot.SIGNATURE, p.sim_position)
	check(p.waiting_skill() == -1 and why.size() == 1, "R without the meter for it waits for no cooldown (%s)" % [why])


## Space, a skill's key and a drink pressed at any tick of a stagger start on the tick it is over; what was pressed before the blow does not.
func _check_reeling() -> void:
	var p: Player = _mk(_open_world(), "paladin", Vector2(160, 160))
	p.inventory.add(&"sword", 1)
	p.inventory.add(HEALING, 9)
	p.gear_on = false
	var why: PackedStringArray = []
	p.skill_refused.connect(func(_slot: int, _id: StringName, w: String) -> void: why.append(w))
	var press: Callable = func(what: String) -> void:
		if what == "Space":
			p.begin_tick()
			p.step_frame(p.make_frame(Vector2i(1, 0), p.sim_position + Vector2(20, 0), true, false, false, true), 1.0 / 60.0)
		elif what == "a skill's key":
			_key(p, Skills.Slot.WEAPON, p.sim_position + Vector2(20, 0))
		else:
			_click(p)
	var ready: Callable = func(what: String) -> void:
		p.clear_input_buffer()
		for i: int in 120:
			_stand(p)
		p.skills.cooldowns.fill(0)
		p.vitals.stamina = Config.STAMINA_MAX
		p.vitals.hp = 50
		p.vitals.invuln_ticks = 0
		p.inventory.select(1 if what == "a drink" else 0)
		why.clear()
	var goes: Callable = func() -> int:
		for i: int in Config.HURT_TICKS + 20:
			if _stand_buffered(p) & (PlayerSim.STARTED | PlayerSim.DASHED):
				return i
		return -1
	for what: String in ["Space", "a skill's key", "a drink"]:
		for at: int in [0, 1, 5, 9, Config.HURT_TICKS - 1]:
			ready.call(what)
			p.take_hit(5)
			for i: int in at:
				_stand_buffered(p)
			check_eq(p.vitals.hurt_ticks, Config.HURT_TICKS - at, "setup: reeling, %d ticks in" % at)
			press.call(what)
			var kept: bool = what != "Space" or Config.HURT_TICKS - at <= Config.REEL_DASH_TICKS
			check_eq(goes.call(), Config.HURT_TICKS - at - 1 if kept else -1, "%s %d ticks into a stagger: on the tick he stands" % [what, at])
			check(why.is_empty(), "%s: nothing refused (%s)" % [what, why])
		ready.call(what)
		if what == "Space":
			p.vitals.dash_cooldown = 10
		else:
			p.inventory.select(0)
			_click(p)
			for i: int in 5:
				_stand(p)
			p.inventory.select(1 if what == "a drink" else 0)
		press.call(what)
		p.vitals.invuln_ticks = 0
		p.take_hit(5)
		check(p.vitals.staggered(), "setup: struck while %s waits" % what)
		check_eq(goes.call(), -1, "%s pressed before the blow: gone" % what)
	ready.call("Space")
	p.take_hit(5)
	press.call("a skill's key")
	check_eq(p.waiting_skill(), Skills.Slot.WEAPON, "the HUD marks the slot while he reels")
	press.call("Space")
	check_eq(goes.call(), Config.HURT_TICKS - 2, "a key and then Space: up he gets")
	check(p.vitals.dashing() and p.action_skill.is_empty(), "and dashes")
	check_eq(goes.call(), -1, "and the key is gone")
	ready.call("Space")
	p.vitals.stamina = 0
	p.take_hit(5)
	press.call("Space")
	check_eq(goes.call(), -1, "Space without the stamina for it: nothing, then or later")


## A skill's key that only the action playing keeps from starting waits till that is over, whenever it was pressed; what is refused for another reason
## says so after the buffer's ticks, a dash drops it, and a click waits only with a drink in hand.
func _check_waits_out() -> void:
	var p: Player = _mk(_open_world(), "paladin", Vector2(160, 160))
	p.inventory.add(&"sword", 1)
	p.inventory.add(HEALING, 9)
	p.gear_on = false
	var swing: int = PlayerSim.action_ticks(RigData.Anim.SWORD)
	var lands: int = Player.impact_tick_of(&"sword", RigData.Anim.SWORD)
	var why: PackedStringArray = []
	p.skill_refused.connect(func(_slot: int, _id: StringName, w: String) -> void: why.append(w))
	var begin: Callable = func(at: int) -> void:
		p.clear_input_buffer()
		for i: int in 120:
			_stand(p)
		p.skills.cooldowns.fill(0)
		p.vitals.stamina = Config.STAMINA_MAX
		p.vitals.hp = 50
		p.inventory.select(0)
		why.clear()
		_click(p)
		for i: int in at:
			_stand(p)
	var goes: Callable = func() -> int:  # ticks till something starts (-1: nothing)
		for i: int in swing + 40:
			if _stand_buffered(p) & PlayerSim.STARTED:
				return i
		return -1
	for at: int in [0, 1, 10, 20, swing - 14, swing - 3]:
		begin.call(at)
		check(p.action_anim == RigData.Anim.SWORD and p.action_tick == at, "setup: %d ticks into the swing" % at)
		_key(p, Skills.Slot.WEAPON, p.sim_position + Vector2(20, 0))
		if at < lands:
			check_eq(p.waiting_skill(), Skills.Slot.WEAPON, "pressed %d ticks in: the HUD marks the slot" % at)
			check_eq(goes.call(), lands - at - 1, "pressed %d ticks in: it starts on the tick after the swing has landed" % at)
		check_eq(p.action_tick, 0, "pressed %d ticks in: it starts, at once if the swing has landed" % at)
		check(p.action_skill == Skills.CRUSHING_BLOW and why.is_empty() and p.waiting_skill() == -1, "pressed %d ticks in: the blow, nothing refused" % at)
	begin.call(5)
	_key(p, Skills.Slot.WEAPON, p.sim_position + Vector2(20, 0))
	for i: int in swing:
		_stand_buffered(p)
	_key(p, Skills.Slot.WEAPON, p.sim_position + Vector2(20, 0))
	check(p.action_skill == Skills.CRUSHING_BLOW and p.waiting_skill() == -1, "the same key once more while its own skill plays waits for nothing")
	begin.call(5)
	p.skills.start_cooldown(Skills.Slot.WEAPON, 400)
	_key(p, Skills.Slot.WEAPON, p.sim_position + Vector2(20, 0))
	check_eq(p.waiting_skill(), -1, "on its cooldown: no mark")
	for i: int in Config.INPUT_BUFFER_TICKS:
		_stand_buffered(p)
	check(why.size() == 1 and p.action_skill.is_empty(), "and refused after the buffer's ticks, not at the swing's end (%s)" % [why])
	var far: Player = _mk(_open_world(), "archer", Vector2(160, 160))  # (his arrow leaves later than the buffer's ticks)
	far.inventory.add(&"bow", 1)
	far.gear_on = false
	why.clear()
	far.skill_refused.connect(func(_slot: int, _id: StringName, w: String) -> void: why.append(w))
	_click(far)
	_key(far, Skills.Slot.WEAPON, far.sim_position + Vector2(20, 0))
	for i: int in Config.INPUT_BUFFER_TICKS + 2:
		_stand_buffered(far)
	check(far.waiting_skill() == Skills.Slot.WEAPON and far.action_skill.is_empty(), "setup: the key waits for the arrow to leave")
	far.begin_tick()
	far.step_frame(far.make_frame(Vector2i(1, 0), far.sim_position + Vector2(20, 0), true, false, false, true), 1.0 / 60.0)
	check(far.vitals.dashing(), "Space: he dashes")
	for i: int in swing:
		_stand_buffered(far)
	check(far.action_anim < 0 and far.skills.cooldown(Skills.Slot.WEAPON) == 0 and far.waiting_skill() < 0, "and the key that waited is gone")
	check(why.is_empty(), "without a word")
	begin.call(5)
	p.inventory.select(1)
	_click(p)
	check_eq(goes.call(), lands - 5 - 1, "a click with a potion in hand waits for it to land too")
	check(p.action_item == HEALING, "and he drinks")
	begin.call(5)
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.inventory.select(1)
	_click(p)
	check_eq(goes.call(), -1 if not Config.DRINK_AT_FULL_HP else lands - 6, "hale, he does not")
	begin.call(5)
	_click(p)
	check_eq(goes.call(), -1, "nor does a click with the sword wait")


## A held press was for what the player held, where it stood: switching the hotbar or changing maps before it starts drops it (no potion
## drunk, no torch placed, no dash on the other map); a click after the switch is the new item's.
## "바꾼 뒤의 첫 타": a click with the weapon he took up in the middle of a tool's work or of a drink is kept till that is over, once. Not with the same weapon,
## and a dash, a blow or another slot drops it.
func _check_first_blow() -> void:
	var d: WorldData = _open_world()
	var p: Player = _mk(d, "paladin", Vector2(160, 160))
	p.inventory.slots[0] = ItemStack.new(&"sword", 1, 0)
	p.inventory.slots[1] = ItemStack.new(&"axe", 1, 0)
	p.inventory.slots[2] = ItemStack.new(HEALING, 9, 0)
	p.inventory.slots[3] = ItemStack.new(&"bow", 1, 0)
	var a: Arena = _arena(d)
	p.arena_provider = func() -> Arena: return a
	# Each row: the slot of what he does first; what comes in between; how often the sword swings after it; what it says.
	for row: Array in [[1, &"", 1, "an axe"], [2, &"", 1, "a drink"], [0, &"", 0, "the same sword"], [1, &"dash", 0, "an axe, then a dash"],
			[1, &"reel", 0, "an axe, then a blow"], [1, &"slot", 0, "an axe, and the axe again"], [1, &"bag", 0, "an axe, then the bag"],
			[1, &"walk", 1, "an axe, and he walks on with nobody there"], [3, &"", 0, "a bow"]] as Array[Array]:
		var first: int = row[0]
		p.clear_input_buffer()
		for i: int in 120:
			_stand(p)
		p.vitals.hp = 50
		p.vitals.stamina = Config.STAMINA_MAX
		p.inventory.select(first)
		_click(p)
		check(p.action_anim >= 0 and p.action_item == p.inventory.selected_stack().id, "setup: he does it (%s)" % row[3])
		for i: int in 14 if row[1] == &"walk" else 1:  # so close after the axe's own click, and with so little to go, it was taken for the button held on
			_stand_buffered(p)
		p.inventory.select(0)
		_click(p)
		var long: int = PlayerSim.action_ticks(p.action_anim) - p.action_tick
		check(long > Config.INPUT_BUFFER_TICKS + 1, "setup: longer than a press is kept (%s)" % row[3])
		_stand_buffered(p)
		match row[1]:
			&"dash":
				p.begin_tick()
				p.step_frame(p.make_frame(Vector2i(1, 0), p.sim_position + Vector2(20, 0), true, false, false, true), 1.0 / 60.0)
			&"reel":
				p.take_hit(1)
			&"slot":
				p.inventory.select(1)
			&"bag":
				p.ui_locked = true
				_stand_buffered(p)
				p.ui_locked = false
		var swings: int = 0
		for i: int in 120:
			p.begin_tick()
			var way: Vector2i = Vector2i(1 if i / 20 % 2 == 0 else -1, 0) if row[1] == &"walk" else Vector2i.ZERO
			var ev: int = p.step_frame(p.make_frame(way, p.sim_position + Vector2(20, 0), true, false, false), 1.0 / 60.0)
			swings += int(ev & PlayerSim.STARTED != 0 and p.action_item == &"sword")
		check_eq(swings, row[2], "%s: so many swings after it" % row[3])


func _check_buffered_for_then() -> void:
	var d: WorldData = _open_world()
	var p: Player = _mk(d, "herbalist", Vector2(160, 160))
	p.vitals.hp = 50
	p.inventory.add(&"sickle", 1)
	p.inventory.add(&"potion_poison", 2)
	p.inventory.add(HEALING, 2)
	var swing: int = PlayerSim.action_ticks(RigData.Anim.SICKLE)
	var lands: int = Player.impact_tick_of(&"sickle", RigData.Anim.SICKLE)
	# Each row: the slot the press is made with, then switched to; whether key 1 is pressed (else a click); what may start.
	var rows: Array[Array] = [[0, 2, false, &"", "a click with the sickle, then the potion's slot"],
		[1, 2, true, &"", "key 1 with the poison, then the healing potion's slot"],
		[2, 2, false, HEALING, "a click with the potion selected, no switch"],
		[1, 1, true, &"potion_poison", "key 1 with the poison, no switch"]]
	for row: Array in rows:
		var from: int = row[0]
		var to: int = row[1]
		var key: bool = row[2]
		p.clear_input_buffer()
		for i: int in 120:
			_stand(p)
		p.skills.cooldowns.fill(0)
		p.inventory.select(0)
		_click(p)
		check(p.action_anim == RigData.Anim.SICKLE, "setup: the sickle swings (%s)" % row[4])
		for i: int in (lands if key else swing) - 5:  # a skill's key waits till the swing has landed only
			_stand(p)
		p.inventory.select(from)
		if key:
			_key(p, Skills.Slot.IDENTITY, p.sim_position + Vector2(20, 0))
		else:
			_click(p)
		p.inventory.select(to)
		var started: StringName = &"" if p.action_item == &"sickle" else p.action_item
		for i: int in Config.INPUT_BUFFER_TICKS + 1:
			if _stand_buffered(p) & PlayerSim.STARTED:
				started = p.action_item
				break
		check_eq(started, row[3], "%s: what starts as the swing ends" % row[4])
	# The same presses, then another map (Player.set_world) within the buffer.
	for what: String in ["a click", "key 1", "Space"]:
		p.clear_input_buffer()
		for i: int in 120:
			_stand(p)
		p.skills.cooldowns.fill(0)
		p.vitals.stamina = Config.STAMINA_MAX
		p.inventory.select(0)
		_click(p)
		for i: int in (lands if what == "key 1" else swing) - 5:
			_stand(p)
		p.inventory.select(1)
		if what == "Space":
			p.vitals.dash_cooldown = Config.INPUT_BUFFER_TICKS / 2
			p.begin_tick()
			p.step_frame(p.make_frame(Vector2i(1, 0), p.sim_position + Vector2(20, 0), true, false, false, true), 1.0 / 60.0)
		elif what == "key 1":
			_key(p, Skills.Slot.IDENTITY, p.sim_position + Vector2(20, 0))
		else:
			_click(p)
		p.set_world(_open_world(), p.sim_position)
		var events: int = 0
		for i: int in Config.INPUT_BUFFER_TICKS + 1:
			events |= _stand_buffered(p)
		check(not events & (PlayerSim.STARTED | PlayerSim.DASHED), "%s held when the map changes starts nothing there" % what)


## The same on a joined client: Space held in the buffer when F on the entrance goes out dashes nowhere, although the client still stands
## on the old map for a round trip and the cooldown ends in between (a dash frame names no map, so the host would run it on the new one), or
## ends on the tick F goes out (the host moves the player, then steps that frame). Rows: one-way delay, cooldown ticks left at F.
func _check_travel_drops_space() -> void:
	for row: Array in [[0, 7], [3, 7], [9, 7], [0, 1], [3, 1]]:
		var delay: int = row[0]
		var left: int = row[1]
		var r: Rig = _rig("cleric")
		await await_frames(1)
		var rect: Rect2i = SurfaceGen.entrance_rect(r.surface.data)
		var c: Client = _join(r, 101, "paladin", Arena.spawn_feet(Vector2i(rect.position.x, rect.end.y)))
		var m: NetMember = hm(r, c)
		r.delay = delay
		_tick(r, 30)
		var me: Player = c.s.local.player
		var north: NetBot.Action = NetBot.Action.new()
		north.dir = Vector2i(0, -1)
		north.mouse = Vector2(rect.position.x * Config.TILE + 8.0, rect.end.y * Config.TILE - 8.0)
		north.aiming = true
		c.action = north
		north.dash = true  # sent once (_tick)
		_tick(r)
		check(me.vitals.dashing(), "setup: the client dashes at the entrance (%s)" % [row])
		while me.vitals.dash_cooldown > Config.INPUT_BUFFER_TICKS - 2:
			_tick(r)
		north.dash = true
		while me.vitals.dash_cooldown > left:
			_tick(r)
		check(me._buffer_dash > 0, "setup: the second Space is held (%s)" % [row])
		c.s.queue_op(Main.request(NetProtocol.Op.PICKUP))
		_tick(r, 2 * delay + Config.INPUT_BUFFER_TICKS + 4)
		check_eq([m.map_id, c.s.local.map_id, m.combat_count("dashes")], [Config.MAP_DUNGEON, Config.MAP_DUNGEON, 1],
			"Space held when F takes the client down: [host's map, client's map, dashes on the host] (%s)" % [row])
		_free_rig(r)


## One click (not held) with the mouse 20 px east, stepped.
static func _click(p: Player) -> void:
	p.begin_tick()
	p.step_frame(p.make_frame(Vector2i.ZERO, p.sim_position + Vector2(20, 0), true, true, false), 1.0 / 60.0)


func _check_heal_fizzles() -> void:
	var d: WorldData = _open_world()
	var c: Player = _mk(d, "cleric", Vector2(100, 100))
	var a: Player = _mk(d, "paladin", Vector2(150, 100))
	var party: Array[Player] = [c, a]
	c.party_provider = func() -> Array[Player]: return party
	var arena: Arena = _arena(d)
	a.vitals.hp = 50
	_key(c, Skills.Slot.IDENTITY, Combat.body_centre(a.sim_position))
	check(c.action_skill == Skills.HEAL and c.action_skill_target == a.get_instance_id(), "the heal starts on the paladin")
	a.vitals.hp = Config.PLAYER_HP_MAX  # another heal got there first
	var r: Skills.Landed = Skills.land(c, Skills.HEAL, arena, party)
	check(r.why == Skills.WHY_FULL_HP and r.healed == 0 and c.skills.cooldown(Skills.Slot.IDENTITY) == 0
		and c.skills.resource == Config.CLERIC_START_FAITH,
		"the ally is full by the impact frame: it fizzles (full hp), no cooldown, no faith (%s)" % r.why)
	a.vitals.hp = 50
	var away: WorldData = _open_world()
	a.set_world(away, a.sim_position)
	var r2: Skills.Landed = Skills.land(c, Skills.HEAL, arena, party)
	check(r2.why == Skills.WHY_NO_ALLY and a.vitals.hp == 50 and c.skills.cooldown(Skills.Slot.IDENTITY) == 0,
		"the ally changed maps before the impact frame: it fizzles, nothing healed")
	a.set_world(d, a.sim_position)
	var r3: Skills.Landed = Skills.land(c, Skills.HEAL, arena, party)
	check(r3.ok() and a.vitals.hp == 50 + Skills.num_i(Skills.HEAL, "heal_hp"), "back on the map, hurt: it lands")


func _check_heal_threat_paths() -> void:
	var d: WorldData = _open_world()
	var hb: Player = _mk(d, "herbalist", Vector2(100, 160))
	var a: Player = _mk(d, "paladin", Vector2(150, 160))
	var party: Array[Player] = [hb, a]
	var arena: Arena = _arena(d)
	var h: HereticSim = _engaged(arena, Vector2(400, 160), a)
	a.vitals.hp = 40
	arena.throw_potion(hb, HEALING, ItemDB.Grade.FINE, Combat.body_point(a.sim_position), 255, a)
	for i: int in 40:
		arena.step(party)
	check(a.vitals.hp > 40 and h.threat_of(hb.get_instance_id()) > 0,
		"a thrown healing potion that heals the paladin: heal threat for the herbalist on the heretic after him (%d)" % (
		h.threat_of(hb.get_instance_id())))
	# A heretic that lost its target keeps a stale target_id; has_target is off, so a heal near that player is no threat for it.
	var stale: HereticSim = arena.spawn_heretic(Vector2(420, 200))
	stale.stun_ticks = 6000
	stale.has_target = false
	stale.target_id = a.get_instance_id()
	a.vitals.hp = 40
	var engaged: int = arena.heal_threat(hb.get_instance_id(), a, 20, party)
	check(engaged == 1 and stale.threat_of(hb.get_instance_id()) == 0,
		"a heretic with a stale target id (has_target off) gets no heal threat; the engaged one does (%d)" % engaged)


func _check_ward_while_down() -> void:
	var d: WorldData = _open_world()
	var p: Player = _mk(d, "archer", Vector2(100, 100))
	check(p.skills.add_ward(50, 300), "warded for 300 ticks")
	p.take_hit(Config.PLAYER_HP_MAX * 4)
	check(p.vitals.life == Vitals.Life.DOWN, "then downed")
	var left: int = p.skills.ward_ticks
	for i: int in 30:
		_stand(p)
	check_eq(p.skills.ward_ticks, left - 30, "the ward counts down while its player is down (the receiver's game clock)")


func _check_taunt_ends() -> void:
	var d: WorldData = _open_world()
	var pl: Player = _mk(d, "paladin", Vector2(160, 160))
	var other: Player = _mk(d, "archer", Vector2(160, 260))
	var arena: Arena = _arena(d)
	var h: HereticSim = arena.spawn_heretic(Vector2(200, 160))
	check(arena.taunt(pl, 64.0, 240) == 1 and h.taunted() and h.taunt_by == pl.get_instance_id(), "taunted by the paladin")
	var both: Array[Player] = [pl, other]
	arena.step(both)
	check(h.taunted(), "it holds while he is up")
	pl.take_hit(Config.PLAYER_HP_MAX * 4)
	arena.step(both)
	check(not h.taunted() and h.taunt_by == 0 and h.taunt_ticks == 0, "he went down: the taunt ends at once (no mark)")
	check(not NetProtocol.enemy_of(h, 1).taunted, "and the enemy batch carries no taunt mark")
	pl.revive_now()
	var h2: HereticSim = arena.spawn_heretic(Vector2(200, 180))
	arena.taunt(pl, 64.0, 240)
	check(h2.taunted(), "taunted again")
	var others: Array[Player] = [other]
	arena.step(others)
	check(not h2.taunted(), "he left the map (not among its players): the taunt ends")


func _check_ring_rules() -> void:
	var d: WorldData = _open_world()
	var c: Player = _mk(d, "cleric", Vector2(100, 100))
	var a: Player = _mk(d, "paladin", Vector2(140, 100))
	var party: Array[Player] = [c, a]
	c.party_provider = func() -> Array[Player]: return party
	var mouse: Vector2 = Combat.body_centre(a.sim_position)
	c.begin_tick()
	c.tick_controls(Vector2i.ZERO, mouse, true, false, false, 1.0 / 60.0)
	check(c.skill_aim_target == a and c.skill_aim_refused, "a full-HP ally: the ring under him, marked refused")
	a.vitals.hp = 60
	c.begin_tick()
	c.tick_controls(Vector2i.ZERO, mouse, true, false, false, 1.0 / 60.0)
	check(c.skill_aim_target == a and not c.skill_aim_refused, "a hurt ally: the plain ring")
	c.ui_locked = true
	c.begin_tick()
	c.tick_controls(Vector2i.ZERO, mouse, true, false, false, 1.0 / 60.0)
	check(c.skill_aim_target == null, "a panel open: no ring (the key would be refused)")
	c.ui_locked = false
	var mark: AllyMark = AllyMark.new()
	_made.append(mark)
	mark.show_for(a, true)
	var img: Image = mark.sprite.texture.get_image()
	check(mark.visible and mark.dim and img.get_pixel(4, 0) == AllyMark.DIM, "the dim ring is ash grey")
	mark.show_for(a)
	img = mark.sprite.texture.get_image()
	check(mark.visible and not mark.dim and img.get_pixel(4, 0) == AllyMark.GOLD, "the plain ring is gold")
	mark.show_for(null, true)
	check(not mark.visible and not mark.dim, "nobody: hidden")


func _check_herbalist_switch_offline() -> void:
	var d: WorldData = _open_world()
	var pl: Player = _mk(d, "paladin", Vector2(100, 100))
	pl.inventory.add(HEALING, 1)
	pl.inventory.select(test_slot_of(pl.inventory, HEALING))
	Potions.herbalist_only = false
	var f: NetProtocol.InputFrame = _key(pl, Skills.Slot.IDENTITY, pl.sim_position + Vector2(30, 0))
	Potions.herbalist_only = Config.THROW_HERBALIST_ONLY
	check(f.op != NetProtocol.Op.THROW and pl.action_skill == Skills.TAUNT and pl.inventory.count_of(HEALING) == 1,
		"THROW_HERBALIST_ONLY off: a paladin's key 1 is still his taunt (nobody else throws with the skill kit on)")


static func test_slot_of(inv: Inventory, id: StringName) -> int:
	for i: int in inv.size():
		if inv.stack_at(i) != null and inv.stack_at(i).id == id:
			return i
	return -1


## Offline Main (main.tscn): a healing throw follows the ally the ring showed (Main.potion_impact passes it), a drunk heal adds
## heal threat on the heretic after the drinker.
func _check_main_paths() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.spawn("herbalist")
	var p: Player = main.player
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	var ally: Player = main.add_ally("paladin", false)
	ally.vitals.hp = 50
	p.inventory.add(HEALING, 2, ItemDB.Grade.FINE)
	p.inventory.select(test_slot_of(p.inventory, HEALING))
	var mouse: Vector2 = Combat.body_centre(ally.sim_position)
	_main_tick(main, p, mouse, false, true)
	check(p.action_skill == Skills.POTION_THROW and p.action_skill_target == ally.get_instance_id(), "main: key 1 throws at the ally")
	var arena: Arena = main.arenas[Config.MAP_SURFACE]
	var follows: bool = false
	for t: int in Skills.impact_tick(Skills.POTION_THROW) + 2:
		_main_tick(main, p, mouse, false, false)
		for fl: Arena.Flask in arena.flasks:
			if fl.follow_id == ally.get_instance_id():
				follows = true
	check(follows, "main: the bottle follows the ally (Main passes him to the throw)")
	for t2: int in 60:
		_main_tick(main, p, mouse, false, false)
	check(ally.vitals.hp > 50, "main: the ally healed (%d)" % ally.vitals.hp)
	var h: HereticSim = _engaged(arena, p.sim_position + Vector2(300, 0), p)
	p.vitals.hp = 40
	_main_tick(main, p, p.sim_position + Vector2(0, -20), true, false)
	for t3: int in PlayerSim.action_ticks(Config.DRINK_ANIM) + 2:
		_main_tick(main, p, p.sim_position + Vector2(0, -20), false, false)
	check(p.vitals.hp > 40 and h.threat_of(p.get_instance_id()) > 0,
		"main: a drunk healing potion adds heal threat on the heretic after the drinker (%d)" % h.threat_of(p.get_instance_id()))


static func _main_tick(main: Main, p: Player, mouse: Vector2, use: bool, skill: bool) -> void:
	p.begin_tick()
	p.tick_controls(Vector2i.ZERO, mouse, true, use, false, 1.0 / 60.0, false, false, skill)
	main.step_combat(1.0 / 60.0)


# --- sessions ------------------------------------------------------------------------------------------------

## The cleric client heals the archer its ring shows while the archer walks on; the host's own positions would pick the paladin
## standing beside where the cleric draws the archer. The request's picked ally wins (within the lag allowance).
func _check_pick_follows_the_ring() -> void:
	var r: Rig = _rig(PALADIN)
	r.delay = 6
	await await_frames(1)
	var base: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var host_p: Player = r.s.local.player
	host_p.teleport(base + Vector2(40, 0))
	host_p.vitals.hp = 60
	var cl: Client = _join(r, 101, CLERIC, base + Vector2(40, 40))
	var ar: Client = _join(r, 102, ARCHER, base + Vector2(-50, 0))
	var cm: NetMember = hm(r, cl)
	var am: NetMember = hm(r, ar)
	am.player.vitals.hp = 40
	_tick(r, 14)
	var walk: NetBot.Action = NetBot.Action.new()
	walk.dir = Vector2i(1, 0)
	ar.action = walk
	var drawn_ar: Player = cl.s.members[am.slot].player
	var drawn_pal: Player = cl.s.members[r.s.local.slot].player
	var t: int = 0
	while t < 240:
		_tick(r)
		draw_all(r)
		if drawn_ar.sim_position.x >= drawn_pal.sim_position.x - 6.0:
			break
		t += 1
	var cursor: Vector2 = Combat.body_centre(drawn_ar.sim_position)
	press(r, null, cl, key_at(Skills.Slot.IDENTITY, cursor))
	var sent: NetProtocol.InputFrame = null
	for pe: Prediction.Pending in cl.s.client.prediction.pending:
		if pe.frame.op == NetProtocol.Op.SKILL:
			sent = pe.frame
	check(cl.s.local.player.skill_aim_target == drawn_ar and sent != null and sent.pick == am.slot,
		"the cleric's ring is on the archer as drawn, and the SKILL names him (pick %d)" % (sent.pick if sent != null else -1))
	var started: int = tick_until(r, func() -> bool: return cm.player.action_skill == Skills.HEAL, 40)
	var host_own: Player = Skills.pick_ally(r.host.players_on(Config.MAP_SURFACE), cm.player,
		Vector2(NetProtocol.wire_point(cursor)), Skills.num_f(Skills.HEAL, "range_px"))
	check(started < 40 and host_own == host_p,
		"when it reaches the host the archer has walked on: the host's own positions would pick the paladin (%.1f px vs %.1f px)" % [
		Skills.cursor_distance(am.player, cursor), Skills.cursor_distance(host_p, cursor)])
	check(cm.player.action_skill_target == am.player.get_instance_id(), "the host takes the ally the cleric's ring showed")
	_tick(r, Skills.impact_tick(Skills.HEAL) + 2)
	check(am.player.vitals.hp == 40 + Skills.num_i(Skills.HEAL, "heal_hp") and host_p.vitals.hp == 60,
		"the archer healed (%d), the paladin not (%d)" % [am.player.vitals.hp, host_p.vitals.hp])
	ar.action = null
	_free_rig(r)


## An archer client queues a SELECT of its tier-1 bow and presses key 2 in the same tick (the SELECT goes out a frame later):
## the host plays the fan shot with the stack the request names (tier-1 damage, its wear), and the client's inventory shows it.
func _check_queued_select() -> void:
	var r: Rig = _rig(PALADIN)
	r.delay = 2
	await await_frames(1)
	var base: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var ar: Client = _join(r, 101, ARCHER, base)
	var am: NetMember = hm(r, ar)
	give(am, &"bow_t1", 1)
	var t1: int = slot_of(am.player.inventory, &"bow_t1")
	if t1 >= am.player.inventory.hotbar_size:
		am.player.inventory.move(t1, 0)  # into the hotbar (swapping out whatever was in slot 0)
		t1 = slot_of(am.player.inventory, &"bow_t1")
	_tick(r, 2 * r.delay + 4)
	check(t1 >= 0 and t1 < am.player.inventory.hotbar_size and am.player.inventory.selected == WEAPON_SLOT,
		"the base bow selected, the tier-1 bow in hotbar slot %d" % t1)
	var full: int = am.player.inventory.stack_at(t1).durability
	var sel: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	sel.op = NetProtocol.Op.SELECT
	sel.slot = t1
	ar.s.queue_op(sel)
	press(r, null, ar, key_at(Skills.Slot.WEAPON, base + Vector2(60, 0)))
	var started: int = tick_until(r, func() -> bool: return am.player.action_skill == Skills.FAN_SHOT, 30)
	check(started < 30 and am.player.action_slot == t1, "the host plays the fan shot with the tier-1 bow's slot (%d)" % am.player.action_slot)
	_tick(r, Skills.impact_tick(Skills.FAN_SHOT) + 1)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var dmg: int = arena.shots.back().damage if not arena.shots.is_empty() else -1
	check(dmg == Gear.attack_damage(am.player.inventory.stack_at(t1), Skills.num_i(Skills.FAN_SHOT, "damage")) and dmg > Skills.num_i(Skills.FAN_SHOT, "damage"),
		"its arrows land the tier-1 damage (%d)" % dmg)
	check(am.player.inventory.stack_at(t1).durability == full - Config.GEAR_WEAR_PER_ATTACK, "the tier-1 bow wore once on the host")
	_tick(r, 2 * r.delay + 6)
	var mine: ItemStack = ar.s.local.player.inventory.stack_at(t1)
	check(mine != null and mine.durability == full - Config.GEAR_WEAR_PER_ATTACK and ar.s.client.prediction.action_corrections == 0,
		"the client's inventory shows the wear (%d), its predicted action needed no correction" % (mine.durability if mine != null else -1))
	_free_rig(r)


## The herbalist client's healing mist spends three herbs on the host; its inventory shows one left.
func _check_mist_herbs() -> void:
	var r: Rig = _rig(PALADIN)
	r.delay = 2
	await await_frames(1)
	var base: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var hb: Client = _join(r, 101, HERB, base, false)
	var hbm: NetMember = hm(r, hb)
	give(hbm, Config.HERBALIST_MATERIAL_ITEM, 4)
	_tick(r, 2 * r.delay + 4)
	check_eq(hb.s.local.player.inventory.count_of(Config.HERBALIST_MATERIAL_ITEM), 4, "the client has four herbs")
	press(r, null, hb, key_at(Skills.Slot.SIGNATURE, base + Vector2(30, 0)))
	tick_until(r, func() -> bool: return hbm.player.inventory.count_of(Config.HERBALIST_MATERIAL_ITEM) == 1, 60)
	_tick(r, 2 * r.delay + 4)
	check(hbm.player.inventory.count_of(Config.HERBALIST_MATERIAL_ITEM) == 1
		and hb.s.local.player.inventory.count_of(Config.HERBALIST_MATERIAL_ITEM) == 1,
		"the mist spent three: one left on the host and on the client (%d)" % hb.s.local.player.inventory.count_of(Config.HERBALIST_MATERIAL_ITEM))
	_free_rig(r)


## A healing bottle thrown at a walking paladin client: every machine's drawn flight bends toward him (the thrown event names the
## ally it follows), its end near his body point as drawn there.
func _check_flask_bends() -> void:
	var r: Rig = _rig(ARCHER)
	r.delay = 3
	await await_frames(1)
	var base: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var hb: Client = _join(r, 101, HERB, base, false)
	var pl: Client = _join(r, 102, PALADIN, base + Vector2(50, 0))
	var hbm: NetMember = hm(r, hb)
	var plm: NetMember = hm(r, pl)
	give(hbm, HEALING, 1, ItemDB.Grade.FINE)
	plm.player.vitals.hp = 30
	_tick(r, 8)
	press(r, null, hb, _select(slot_of(hb.s.local.player.inventory, HEALING)))
	_tick(r, 8)
	draw_all(r)
	var drawn: Player = hb.s.members[plm.slot].player
	press(r, null, hb, throw_at(Combat.body_centre(drawn.sim_position)))
	var walk: NetBot.Action = NetBot.Action.new()
	walk.dir = Vector2i(1, 0)
	pl.action = walk
	var got: int = tick_until(r, func() -> bool: return not skill_events_of(hb, NetProtocol.ShotEvent.Kind.THROW).is_empty(), 60)
	var ev: NetProtocol.ShotEvent = skill_events_of(hb, NetProtocol.ShotEvent.Kind.THROW)[0] if got < 60 else null
	check(ev != null and ev.follow == plm.slot, "the thrown event names the paladin as the ally it follows (%d)" % (ev.follow if ev != null else -1))
	_tick(r, 4)
	draw_all(r)
	for c: Client in [hb, pl] as Array[Client]:
		var tr: NetCombat.FlaskTrack = track(c, ev.id) if ev != null else null
		var him: Player = c.s.members[plm.slot].player if c != pl else c.s.local.player
		var want: Vector2 = Potions.throw_target(tr.origin, Combat.body_point(him.sim_position)) if tr != null else Vector2.INF
		check(tr != null and tr.follow == plm.slot and tr.target.distance_to(ev.target) > 0.5 and tr.target.distance_to(want) < 0.01,
			"peer %d: the drawn flight bends toward the walking paladin as drawn (%.1f px from the throw's first aim)" % [c.peer,
			tr.target.distance_to(ev.target) if tr != null else -1.0])
	pl.action = null
	_tick(r, 40)
	check(plm.player.vitals.hp > 30, "the bottle healed him on the host (%d)" % plm.player.vitals.hp)
	_free_rig(r)


## A client drinks a healing potion while a heretic is after it: the host adds heal threat (SessionHost._potion).
func _check_host_drink_threat() -> void:
	var r: Rig = _rig(PALADIN)
	await await_frames(1)
	var base: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var ar: Client = _join(r, 101, ARCHER, base, false)
	var am: NetMember = hm(r, ar)
	give(am, HEALING, 1)
	am.player.vitals.hp = 40
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var h: HereticSim = _engaged(arena, base + Vector2(0, 200), am.player)
	_tick(r, 4)
	press(r, null, ar, _select(slot_of(ar.s.local.player.inventory, HEALING)))
	_tick(r, 4)
	press(r, null, ar, click_at(base + Vector2(0, -20)))
	tick_until(r, func() -> bool: return am.player.vitals.hp > 40, 60)
	check(am.player.vitals.hp > 40 and h.threat_of(am.player.get_instance_id()) > 0,
		"a drunk healing potion on the host: heal threat on the heretic after the drinker (%d)" % h.threat_of(am.player.get_instance_id()))
	_free_rig(r)


## A SKILL counts once, as "skill", when its action starts; a SKILL with the dash in its frame is refused before the budget.
func _check_counts_and_dash() -> void:
	var r: Rig = _rig(PALADIN)
	await await_frames(1)
	var base: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var ac: Client = await _join_quiet(r, 101, ARCHER, base)
	var am: NetMember = hm(r, ac)
	am.player.inventory.select(WEAPON_SLOT)
	skill_frame(r, am, _skill(Config.MAP_SURFACE, beside(am), Skills.Slot.IDENTITY, base + Vector2(60, 0)))
	var skills_done: int = am.ops_done.get("skill", 0)
	check(am.player.action_skill == Skills.PIERCING_ARROW and skills_done == 1 and not am.ops_done.has("use"),
		"a piercing arrow: counted once as a skill when it started (%s)" % am.ops_done)
	idle_ticks(r, am, PlayerSim.action_ticks(RigData.Anim.BOW) + 2)
	am.op_budget = NetMember.OP_BUDGET_MAX
	var f: NetProtocol.InputFrame = _skill(Config.MAP_SURFACE, beside(am), Skills.Slot.WEAPON, base + Vector2(60, 0))
	f.dash = true
	skill_frame(r, am, f)
	var skills_after: int = am.ops_done.get("skill", 0)
	check(am.refused(Skills.WHY_BUSY) == 1 and am.player.action_anim < 0 and skills_after == 1,
		"a SKILL with the dash in its frame: refused mid-action, nothing starts, not counted")
	check_eq(am.op_budget, NetMember.OP_BUDGET_MAX, "and it spent no request budget")
	_free_rig(r)


## A host cleric's blessing ends early when he goes down: the clients get its end. A ward over a client that dies, and over one
## that leaves, is erased on the other machines.
func _check_zone_end_and_wards() -> void:
	var r: Rig = _rig(CLERIC)
	await await_frames(1)
	var base: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var host_p: Player = r.s.local.player
	host_p.teleport(base)
	var ar: Client = _join(r, 101, ARCHER, base + Vector2(20, 0))
	var pl: Client = _join(r, 102, PALADIN, base + Vector2(-20, 0))
	var mi: Client = _join(r, 103, MINER, base + Vector2(0, 20))
	var am: NetMember = hm(r, ar)
	var pm: NetMember = hm(r, pl)
	var mm: NetMember = hm(r, mi)
	host_p.skills.resource = 60
	press(r, key_at(Skills.Slot.SIGNATURE, base))
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	tick_until(r, func() -> bool: return not arena.zones.is_empty(), 40)
	_tick(r, 6)
	check(not skill_events_of(ar, NetProtocol.ShotEvent.Kind.ZONE).is_empty(), "the archer's machine got the blessing")
	host_p.take_hit(Config.PLAYER_HP_MAX * 4)
	_tick(r, 4)
	var ends: Array[NetProtocol.ShotEvent] = skill_events_of(ar, NetProtocol.ShotEvent.Kind.ZONE_END)
	check(arena.zones.is_empty() and ends.size() == 1, "the cleric went down: the blessing ends, the clients get its early end")
	# The paladin's oath wards the archer and the miner; the archer dies, the miner leaves.
	pm.player.skills.resource = 60
	_tick(r, 6)  # his machine hears it (the skills message) before he presses R
	press(r, null, pl, key_at(Skills.Slot.SIGNATURE, pm.player.sim_position))
	tick_until(r, func() -> bool: return am.player.skills.ward_ticks > 0 and mm.player.skills.ward_ticks > 0, 60)
	_tick(r, 10)  # past the drawing buffer (the others are drawn 100 ms behind)
	draw_all(r)
	var seen_ar: Player = pl.s.members[am.slot].player
	var seen_mi: Player = pl.s.members[mm.slot].player
	check(seen_ar.skills.ward_ticks > 0 and seen_mi.skills.ward_ticks > 0, "the paladin's machine draws both shields (%d, %d; host %d, %d; events %d)" % [
		seen_ar.skills.ward_ticks, seen_mi.skills.ward_ticks, am.player.skills.ward_ticks, mm.player.skills.ward_ticks,
		skill_events_of(pl, NetProtocol.ShotEvent.Kind.WARD).size()])
	am.player.take_hit(Config.PLAYER_HP_MAX * 4)
	am.player.vitals.life_ticks = Config.DOWN_TICKS - 2
	tick_until(r, func() -> bool: return am.player.vitals.life == Vitals.Life.DEAD, 30)
	_tick(r, 12)
	draw_all(r)
	check(seen_ar.skills.ward_ticks == 0 and not pl.s.client.combat.wards.has(am.slot),
		"the archer died: his shield is erased on the paladin's machine")
	mi.ticking = false
	r.host.on_peer_disconnected(103)
	_tick(r, 4)
	draw_all(r)
	check(not pl.s.members.has(mm.slot) and not pl.s.client.combat.wards.has(mm.slot), "the miner left: his ward went with him")
	_free_rig(r)


## With Config.THROW_HERBALIST_ONLY off a paladin's crafted THROW is still refused on the host (his key 1 is his taunt), and his
## taunt's cooldown is untouched.
func _check_throw_switch_host() -> void:
	var r: Rig = _rig(ARCHER)
	await await_frames(1)
	var base: Vector2 = Arena.spawn_feet(south_of_altar(r, 2))
	var pc: Client = await _join_quiet(r, 101, PALADIN, base)
	var pm: NetMember = hm(r, pc)
	give(pm, HEALING, 1)
	var ps: int = slot_of(pm.player.inventory, HEALING)
	pm.player.skills.start_cooldown(Skills.Slot.IDENTITY, 200)
	Potions.herbalist_only = false
	skill_frame(r, pm, _throw(Config.MAP_SURFACE, beside(pm), ps, base + Vector2(20, 0)))
	Potions.herbalist_only = Config.THROW_HERBALIST_ONLY
	check(pm.refused(Skills.WHY_NO_SKILL) == 1 and pm.player.action_anim < 0 and pm.player.inventory.count_of(HEALING) == 1
		and pm.player.skills.cooldown(Skills.Slot.IDENTITY) >= 198,
		"switch off: a paladin's THROW refused (no skill in that slot), the potion kept, his taunt's cooldown untouched (%d)" % (
		pm.player.skills.cooldown(Skills.Slot.IDENTITY)))
	_free_rig(r)
