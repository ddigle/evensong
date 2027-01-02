extends "res://tests/test_potions.gd"
## ● R124: one key drinks a healing potion whatever is in hand (Player.make_frame's `drink`, Potions.heal_slot): which potion of the bag it takes, when it
## goes (after the blow that is playing, before the next one with the attack held down, once however often it is pressed while he drinks), what it says when
## it drinks nothing, and the HUD's slot for it.

const HEAL: StringName = &"potion_healing"
const COMMON: int = ItemDB.Grade.COMMON
const FINE: int = ItemDB.Grade.FINE
var _why: PackedStringArray = []


func run() -> Array[String]:
	_check_which()
	_check_in_a_fight()
	_check_twice()
	_check_nothing()
	_check_beside()
	_check_slot_place()
	await _check_main()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


## A paladin with his sword in hand (slot 0) and `hp` left.
func _man(hp: int, class_id: String = "paladin") -> Player:
	var p: Player = player(open_world(), class_id, Vector2(160, 160))
	p.skills_on = true
	p.heal_key_on = true
	p.inventory.add(&"sword", 1)
	p.inventory.select(0)
	p.vitals.hp = hp
	_why.clear()
	p.potion_refused.connect(func(_what: String, why: String) -> void: _why.append(why))
	return p


static func _put(inv: Inventory, slot: int, id: StringName, n: int, grade: int = ItemDB.Grade.NONE) -> void:
	inv.slots[slot] = ItemStack.new(id, n, grade)


## One tick: `drink` the key pressed in it, `held` the attack held down.
static func _tick(p: Player, drink: bool = false, held: bool = false, dash: bool = false, skill_slot: int = -1) -> int:
	p.begin_tick()
	return p.step_frame(p.make_frame(Vector2i(1, 0) if dash else Vector2i.ZERO, p.sim_position + Vector2(40, 0), true, false, held, dash, false, false,
		skill_slot, drink), TICK)


## The ticks till he drinks (-1: he does not).
static func _till_drink(p: Player, held: bool = false, most: int = 120) -> int:
	for i: int in most:
		if p.action_anim == Config.DRINK_ANIM and p.action_item == HEAL:
			return i
		_tick(p, false, held)
	return -1


func _check_which() -> void:
	var common: int = Config.POTION_HEAL_HP[COMMON]
	var fine: int = Config.POTION_HEAL_HP[FINE]
	var most: int = Config.PLAYER_HP_MAX
	check(common < fine, "setup: a fine one gives more")
	var inv: Inventory = Inventory.new()
	check_eq(Potions.heal_slot(inv, 10), -1, "an empty bag: none")
	_put(inv, 1, &"meat", 3)
	_put(inv, 2, &"potion_buff", 1, COMMON)
	_put(inv, 3, &"potion_poison", 1, FINE)
	check_eq(Potions.heal_slot(inv, 10), -1, "meat and the other potions are none")
	check_eq(Potions.heal_count(inv), 0, "nor counted")
	_put(inv, 4, HEAL, 2, FINE)
	_put(inv, 15, HEAL, 5, COMMON)
	for row: Array in [[most - 1, 15], [most - common, 15], [most - common - 1, 4], [most - fine, 4], [most - fine - 1, 4], [1, 4]]:
		var hp: int = row[0]
		var at: int = row[1]
		check_eq(Potions.heal_slot(inv, hp), at, "%d hp: the weakest that fills him, or the strongest" % hp)
	check_eq(Potions.heal_count(inv), 7, "both grades counted")
	inv.slots[4] = null
	check_eq(Potions.heal_slot(inv, 1), 15, "with weak ones only: one of them")
	_put(inv, 0, HEAL, 1, COMMON)
	check_eq(Potions.heal_slot(inv, 1), 15, "of two alike the one past the hotbar")
	inv.slots[15] = null
	check_eq(Potions.heal_slot(inv, 1), 0, "then the one at hand")


## The key in the middle of a blow, the attack held down all the while.
func _check_in_a_fight() -> void:
	var swing: int = PlayerSim.action_ticks(RigData.Anim.SWORD)
	var lands: int = Player.impact_tick_of(&"sword", RigData.Anim.SWORD)
	for at: int in [1, 10, lands + 1, swing - 14, swing - 3]:
		var p: Player = _man(40)
		_put(p.inventory, 12, HEAL, 3, COMMON)
		for i: int in at:
			_tick(p, false, true)
		check_eq(p.action_anim, RigData.Anim.SWORD, "setup: he strikes")
		var tick: int = p.action_tick
		_tick(p, true, true)
		if tick < lands:
			check(p.waits_to_drink(), "%d ticks in: the HUD's slot says it is taken" % at)
			check_eq(_till_drink(p, true), lands - tick, "%d ticks in: he drinks as soon as the blow has landed" % at)
		check_eq([p.action_anim, p.action_tick], [Config.DRINK_ANIM, 0], "%d ticks in: he drinks, at once if it has landed" % at)
		var left: int = swing - maxi(tick, lands) - 1
		check_eq(p.owed, left, "%d ticks in: the next blow waits for what was left of this one" % at)
		check_eq([p.inventory.selected, p.action_slot, p.action_grade], [0, 12, COMMON], "out of the bag, the sword still his slot")
		check(not p.waits_to_drink() and _why.is_empty(), "nothing waits, nothing said")
		for i: int in PlayerSim.action_ticks(Config.DRINK_ANIM) + left:
			check(p.action_anim != RigData.Anim.SWORD, "not yet")
			_tick(p, false, true)
		check_eq([p.action_anim, p.action_tick], [RigData.Anim.SWORD, 0], "then he strikes on")
	# Standing: at once. With a click in the same tick: the drink first, then the blow.
	var q: Player = _man(40)
	_put(q.inventory, 3, HEAL, 3, COMMON)
	q.begin_tick()
	q.step_frame(q.make_frame(Vector2i.ZERO, q.sim_position + Vector2(40, 0), true, true, true, false, false, false, -1, true), TICK)
	check(q.action_anim == Config.DRINK_ANIM and q.action_slot == 3, "standing: in that tick, before the click")


## Pressed again while he drinks it takes no second bottle; near the end of it, it does.
func _check_twice() -> void:
	var drinks: int = PlayerSim.action_ticks(Config.DRINK_ANIM)
	for at: int in [1, 5, drinks - Config.INPUT_BUFFER_TICKS - 2, drinks - 4]:
		var p: Player = _man(10)
		_put(p.inventory, 12, HEAL, 3, COMMON)
		_tick(p, true)
		for i: int in at:
			_tick(p)
		_tick(p, true)
		var began: int = 0
		for i: int in drinks * 2:
			if _tick(p) & PlayerSim.STARTED:
				began += 1
		check_eq(began, 1 if at == drinks - 4 else 0, "pressed again %d ticks into the drink" % at)


func _check_nothing() -> void:
	var none: Player = _man(40)
	_put(none.inventory, 1, &"meat", 2)
	_tick(none, true)
	for i: int in 40:
		_tick(none)
	check(none.action_anim < 0 and _why == PackedStringArray([Potions.WHY_NO_HEAL]), "none in the bag: said once, at once (%s)" % [_why])
	check(not NamesKo.refusal(Potions.WHY_NO_HEAL).is_empty() and NamesKo.refusal(Potions.WHY_NO_HEAL) != NamesKo.REFUSED_ANY, "in words of its own")
	var full: Player = _man(Config.PLAYER_HP_MAX)
	_put(full.inventory, 12, HEAL, 1, COMMON)
	for i: int in 5:
		_tick(full, false, true)
	_tick(full, true, true)
	check(_why == PackedStringArray([Potions.WHY_FULL_HP]) and not full.waits_to_drink(), "nothing to heal, in the middle of a blow: said at once (%s)" % [_why])
	full.vitals.hp = 50
	check_eq(_till_drink(full, false, 80), -1, "and it does not wait for a wound")
	var off: Player = _man(40)
	off.heal_key_on = false
	_put(off.inventory, 12, HEAL, 1, COMMON)
	_tick(off, true)
	check(off.action_anim < 0 and _why.is_empty(), "a game without the key: nothing")


## The key among the others: a window, the altar, a prayer, down, a blow, a dash, a skill.
func _check_beside() -> void:
	var p: Player = _man(40)
	_put(p.inventory, 12, HEAL, 9, COMMON)
	p.ui_locked = true
	p.tick_controls(Vector2i.ZERO, p.sim_position + Vector2(40, 0), true, false, false, TICK, false, false, false, -1, true)
	p.ui_locked = false
	check_eq(_till_drink(p, false, 40), -1, "a window open: nothing, then or later")
	p.carrying_altar = true
	_tick(p, true)
	p.carrying_altar = false
	check(_till_drink(p, false, 40) < 0 and _why == PackedStringArray([AltarMove.WHY_CARRYING]), "the altar in his arms: said (%s)" % [_why])
	_why.clear()
	var prayed: PackedStringArray = []
	p.prayer_refused.connect(func(what: String) -> void: prayed.append(what))
	p.prayer_role = Prayer.Role.PRAYING
	_tick(p, true)
	p.prayer_role = Prayer.Role.NONE
	check(_till_drink(p, false, 40) < 0 and prayed == PackedStringArray(["use"]), "praying: said as a click is (%s)" % [prayed])
	p.vitals.life = Vitals.Life.DOWN
	_tick(p, true)
	p.vitals.life = Vitals.Life.ALIVE
	check(_till_drink(p, false, 40) < 0 and _why.is_empty(), "down: nothing")
	# Struck: what was pressed before is gone, what is pressed reeling waits till he stands.
	p.vitals.hp = 60
	for i: int in 3:
		_tick(p, false, true)
	_tick(p, true)
	p.vitals.invuln_ticks = 0
	p.take_hit(5)
	check(p.vitals.staggered(), "setup: struck")
	check_eq(_till_drink(p, false, 80), -1, "pressed before the blow: gone")
	p.vitals.invuln_ticks = 0
	p.take_hit(5)
	_tick(p)
	_tick(p, true)
	check(p.waits_to_drink(), "pressed reeling: it waits")
	check(_till_drink(p, false, 80) > 0, "and goes as he stands")
	for i: int in 200:
		_tick(p)
	# Space with it: he dashes, then drinks. Space while it waits out a blow: he gets away instead.
	p.vitals.hp = 40
	_tick(p, true, false, true)
	check(p.vitals.dashing() and p.action_anim < 0, "Space with it: the dash first")
	check(_till_drink(p, false, 80) > 0, "and the drink after it")
	for i: int in 200:
		_tick(p)
	p.vitals.hp = 40
	_tick(p, false, true)
	_tick(p, true)
	for i: int in Config.INPUT_BUFFER_TICKS - 2:
		_tick(p)
	check(p.waits_to_drink(), "setup: it waits for the blow to land")
	_tick(p, false, false, true)
	check(p.vitals.dashing() and _till_drink(p, false, 80) < 0, "Space while it waits: he gets away, and it is dropped")
	# A dash out of the drink: no bottle of it is gone (it has not worked yet).
	for i: int in 200:
		_tick(p)
	p.vitals.hp = 40
	_tick(p, true)
	_tick(p)
	_tick(p, false, false, true)
	check(p.vitals.dashing() and p.inventory.count_of(HEAL) == 9, "dashed out of it: nothing used")
	# A skill's key in the same tick goes first, the drink after it.
	for i: int in 200:
		_tick(p)
	p.skills.cooldowns.fill(0)
	p.vitals.hp = 40
	_tick(p, true, false, false, Skills.Slot.WEAPON)
	check_eq(p.action_skill, Skills.CRUSHING_BLOW, "a skill's key with it: the skill")
	check(p.waits_to_drink() and _till_drink(p) > 0, "then the drink")


## The slot right of the skills: in the view, clear of them and in what the bars are said to cover; its key's cap, or its plate, clear of the signature's.
func _check_slot_place() -> void:
	var view: Vector2i = Config.VIEW_SIZE
	var slot: Rect2i = Rect2i(Hud.heal_slot_origin(Config.HOTBAR_SLOTS, view), Vector2i(Hud.SLOT, Hud.SLOT))
	var last: Rect2i = Rect2i(Hud.skill_slot_origin(3, Config.HOTBAR_SLOTS, view), Vector2i(Hud.SLOT, Hud.SLOT))
	check(Rect2i(Vector2i.ZERO, view).encloses(slot) and slot.position.y == last.position.y and slot.position.x == last.end.x + Hud.SKILL_GAP, "right of the row (%s)" % slot)
	check(Hud.bar_covers(Config.HOTBAR_SLOTS, view).encloses(Rect2(slot)), "the bars cover it")
	check_eq([Hud.key_name(Hud.HEAL_ACTION), Hud.skill_key_small("4")], ["4", "4"], "its key on the small cap")
	check(not Hud.heal_key_plate(Config.HOTBAR_SLOTS, view).has_area(), "and no plate")
	Pad.on = true
	check_eq(Hud.skill_key_small(Hud.key_name(Hud.HEAL_ACTION)), "▼", "a controller's: the cross's arrow, on the small cap too")
	check_eq(NamesKo.hint("heal"), "십자밑: 무기를 든 채 마시기", "in words: its name")
	Pad.on = false
	var s: GameSettings = GameSettings.new()
	var wide: InputEventKey = InputEventKey.new()
	wide.physical_keycode = KEY_SPACE
	var shift: InputEventKey = InputEventKey.new()
	shift.physical_keycode = KEY_SHIFT
	s.bind(&"drink_heal", wide)
	s.bind(&"skill_signature", shift)
	s.apply()
	var plate: Rect2i = Hud.heal_key_plate(Config.HOTBAR_SLOTS, view)
	var beside: Rect2i = Hud.skill_key_plates(Config.HOTBAR_SLOTS, view)[3]
	check(plate.has_area() and beside.has_area() and not plate.grow(1).intersects(beside) and Rect2i(Vector2i.ZERO, view).encloses(plate), "two wide keys: %s and %s" % [beside, plate])
	GameSettings.new().apply()


func _physics(n: int) -> void:
	for i: int in n:
		await tree.physics_frame


## The game alone: the key itself, the potion's work, the slot in the HUD, what is said.
func _check_main() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	add_node(main)
	await await_frames(2)
	main.spawn("paladin")
	var p: Player = main.player
	p.local_input = false
	main.arenas[Config.MAP_SURFACE].spawning = false
	check(p.heal_key_on and not main.hud.heal_shown(), "alone the key works; he never had a potion: no slot")
	var where: Vector2 = Vector2(Hud.heal_slot_origin(p.inventory.hotbar_size, main.hud.view_size())) + Vector2(9, 9)
	check(not main.hud.over_heal(where), "nor its card")
	p.inventory.clear()
	p.inventory.add(&"sword", 1)
	_put(p.inventory, 20, HEAL, 2, COMMON)
	p.inventory.note_seen(HEAL)
	p.inventory.select(0)
	p.vitals.hp = 30
	var key: String = main.hud.skills_key()
	check(main.hud.heal_shown() and main.hud.over_heal(where), "with one: the slot")
	check(str(main.hud.heal_card().blocks).contains("4: 무기를 든 채 마시기"), "its card names the key (%s)" % [main.hud.heal_card().blocks])
	main.hud.mark_vow(&"", false)
	var bottles: int = p.bottles_used
	# The key as the player's own loop reads it.
	p.local_input = true
	Input.action_press(&"drink_heal")
	await _physics(2)
	Input.action_release(&"drink_heal")
	check_eq([p.action_anim, p.action_item, p.inventory.selected], [Config.DRINK_ANIM, HEAL, 0], "the key pressed: he drinks, the sword still in his slot")
	await _physics(PlayerSim.action_ticks(Config.DRINK_ANIM) + 4)
	check_eq([p.vitals.hp, p.inventory.count_of(HEAL), p.bottles_used], [30 + Config.POTION_HEAL_HP[COMMON], 1, bottles + 1], "healed, one gone, counted for a vow")
	check(main.hud.skills_key() != key, "the slot is drawn anew")
	p.local_input = false
	p.vitals.hp = 30
	for i: int in 2:
		_tick(p, false, true)
	key = main.hud.skills_key()
	_tick(p, false, true)
	check_eq(main.hud.skills_key(), key, "setup: a blow goes on, nothing in the row changes")
	_tick(p, true, true)
	check(p.waits_to_drink() and main.hud.skills_key() != key, "the key taken in the middle of it: the slot shows it")
	p.clear_input_buffer()
	for i: int in 60:
		_tick(p)
	p.vitals.hp = Config.PLAYER_HP_MAX
	p.tick_controls(Vector2i.ZERO, p.sim_position + Vector2(40, 0), true, false, false, TICK, false, false, false, -1, true)
	check_eq(main.hud.refused_now(), NamesKo.refusal(Potions.WHY_FULL_HP), "full: said")
	p.inventory.slots[20] = null
	check(main.hud.heal_shown() and str(main.hud.heal_card().blocks).contains("회복 물약이 없습니다"), "the last one gone: the slot stays, and says so")
	p.vitals.hp = 30
	p.tick_controls(Vector2i.ZERO, p.sim_position + Vector2(40, 0), true, false, false, TICK, false, false, false, -1, true)
	check_eq(main.hud.refused_now(), "회복 물약이 없습니다", "none: said")
	await _check_windows(main)
	await _check_dry(main)


static func _pressed(action: StringName) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


## In an open window the key drinks too, and the window stays; X takes the weapon in hand and back. Under the pause menu neither does anything.
func _check_windows(main: Main) -> void:
	var p: Player = main.player
	_put(p.inventory, 20, HEAL, 4, COMMON)
	_put(p.inventory, 2, &"torch", 3)
	p.inventory.add(&"log", 4)  # else there is nothing to make by hand, and no window
	p.inventory.select(2)
	main._mark_tool()
	p.inventory.select(0)
	p.local_input = true
	var left: int = 4
	for open: Callable in [main.toggle_hand, main.toggle_collection] as Array[Callable]:
		p.vitals.hp = 30
		open.call()
		check(p.ui_locked, "setup: a window is open")
		main._unhandled_input(_pressed(&"drink_heal"))
		await _physics(3)
		check_eq([p.action_anim, p.action_item], [Config.DRINK_ANIM, HEAL], "the key in a window: he drinks")
		main._unhandled_input(_pressed(&"drink_heal"))
		await _physics(PlayerSim.action_ticks(Config.DRINK_ANIM) * 2 + 4)
		left -= 1
		check(p.ui_locked and p.inventory.count_of(HEAL) == left and p.vitals.hp == 30 + Config.POTION_HEAL_HP[COMMON], "one, and the window is still open (%d left, %d HP)" % [p.inventory.count_of(HEAL), p.vitals.hp])
		p.vitals.hp = Config.PLAYER_HP_MAX
		main.hud.clear_refusal()
		main._unhandled_input(_pressed(&"drink_heal"))
		await _physics(2)
		check_eq(main.hud.refused_now(), NamesKo.refusal(Potions.WHY_FULL_HP), "full: said there too")
		open.call()
		check(not p.ui_locked, "setup: closed")
	main.toggle_hand()
	var held: int = p.inventory.selected
	main._unhandled_input(_pressed(&"hotbar_swap"))
	check(p.inventory.selected != held, "X in a window changes what is in hand (slot %d)" % p.inventory.selected)
	main._unhandled_input(_pressed(&"hotbar_swap"))
	check_eq(p.inventory.selected, held, "and back")
	p.vitals.hp = 30
	main.pause_menu.open()
	main._unhandled_input(_pressed(&"drink_heal"))
	main.pause_menu.close()
	await _physics(4)
	check_eq(p.inventory.count_of(HEAL), left, "under the pause menu: nothing")
	if main.crafting_open():
		main.close_crafting()
	p.inventory.slots[20] = null
	p.local_input = false


## `ticks` of the HUD's own with foes after him or not, `out` in the night or not. Whether the slot blinks after them.
static func _run_on(hud: Hud, ticks: int, foes: bool, out: bool) -> bool:
	for i: int in ticks:
		hud.calm(foes)
		hud.watch_dry(out)
	var lit: bool = hud._dry_step() > 0
	hud._dry_until = 0
	return lit


## The last one gone, the slot blinks twice once the fight is over: once, and only out in the night or in a dungeon.
func _check_dry(main: Main) -> void:
	var hud: Hud = main.hud
	var inv: Inventory = main.player.inventory
	_run_on(hud, 600, false, true)
	hud._heals_bag = null
	hud._heals_were = 3
	check(not _run_on(hud, 200, false, true), "another bag with none in it: nothing is gone")
	_put(inv, 20, HEAL, 1, COMMON)
	_run_on(hud, 1, true, true)
	inv.slots[20] = null
	check(not _run_on(hud, 300, true, true), "the last one gone in a fight: not now")
	_run_on(hud, Hud.DRY_CALM_TICKS - 1, false, true)
	check(not _run_on(hud, 2, true, true) and not _run_on(hud, Hud.DRY_CALM_TICKS - 1, false, true), "nor with a foe after him again")
	check(_run_on(hud, 1, false, true), "a second after the last of them")
	check(not _run_on(hud, 600, false, true), "once")
	_put(inv, 20, HEAL, 1, COMMON)
	_run_on(hud, 1, false, true)
	inv.slots[20] = null
	check(not _run_on(hud, 5, false, true), "setup: gone again")
	_put(inv, 20, HEAL, 1, COMMON)
	check(not _run_on(hud, 300, false, true), "one found in time: nothing")
	# As the game itself runs it.
	main.day_clock.set_ticks(100)
	await _physics(2)
	inv.slots[20] = null
	await _physics(Hud.DRY_CALM_TICKS + 10)
	check_eq(hud._dry_step(), 0, "by day in the village: nothing")
	main.day_clock.set_ticks(Config.DAY_TICKS + 100)
	await _physics(3)
	await await_frames(1)
	check(hud._dry_step() > 0, "the night comes, and he has none")
	hud._dry_until += 100000
	await _physics(1)
	await await_frames(1)
	var key: String = hud._shown
	hud._dry_until = 0
	await _physics(1)
	await await_frames(1)
	check(hud._shown != key, "the slot is drawn anew as it blinks")
	hud._dry_until = Time.get_ticks_msec() + Hud.DRY_FLASH_MS
	check_eq([hud._dry_step(), Hud.DRY_FLASH_MS / Hud.WEAR_BLINK_MS], [3, 4], "lit, dark, lit, dark")
