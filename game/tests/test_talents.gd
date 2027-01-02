extends "res://tests/base_test.gd"
## The elites' talents (Talents, docs/design/gear-late.md "가"): what opens them, cutting one in at the anvil, the four rules, the file, the words, and the
## game alone; a session has none of it.

const C := preload("res://tests/test_combat.gd")
const K := preload("res://tests/test_kinds.gd")
const TallTest := preload("res://tests/test_tall.gd")
const SessionHostScript := preload("res://net/session_host.gd")
const PORT: int = 24694
const SaveWorldTest := preload("res://tests/test_save_world.gd")

var _nodes: Array[Node] = []


func run() -> Array[String]:
	_check_rows()
	_check_cut()
	_check_kept()
	_check_count()
	_check_leader()
	_check_fangs()
	_check_dashes()
	_check_bite_passes()
	_check_wide()
	_check_scattered()
	_check_spits()
	_check_hidden()
	_check_light()
	_check_light_place()
	_check_file()
	_check_words()
	_check_which()
	_check_row()
	_check_picks()
	_check_host()
	await _check_game()
	await _check_room()
	await _check_kept_in_a_file()
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func _player(d: WorldData, at: Vector2, class_id: String = "paladin") -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.gear_on = true
	p.talents = Talents.new()
	_nodes.append(p)
	return p


static func piece(id: StringName, rune: int, left: int = -1) -> ItemStack:
	var s: ItemStack = ItemStack.new(id, 1, 0, left)
	s.rune = rune
	return s


## A bag with silver gear and what one talent takes.
static func _bag(gear: Array[ItemStack], ingots: int = 1, crystals: int = 2) -> Inventory:
	var inv: Inventory = Inventory.new()
	for i: int in gear.size():
		inv.slots[i] = gear[i]
		inv.note_seen(gear[i].id)
	for id: StringName in Element.CRYSTALS + ([&"ingot_silver", &"sword_t2", &"armor_t2"] as Array[StringName]):
		inv.note_seen(id)
	inv.add(&"ingot_silver", ingots)
	inv.add(&"crystal_ice", crystals)
	return inv


static func _row(rune: int, item: StringName) -> Crafting.Recipe:
	return Crafting.recipe(StringName("talent_%d_%s" % [rune, item]))


func _check_rows() -> void:
	var rows: Array[Crafting.Recipe] = Crafting.recipes().filter(func(r: Crafting.Recipe) -> bool: return r.rune > 0)
	check_eq(rows.size(), 28, "two for each class's silver weapon, two for the silver armour, two for the hat, and as many for the third dungeon's")
	check_eq(Crafting.index_of(rows[0].id), Crafting.index_of(&"ingot_third") - 14 - Config.CLASSES.size() - Config.SILVER_TOOL_RECIPES.size() - 8,
		"after everything but the names' gleam (test_gleam), the silver axe and the eight of a rune stone: a CRAFT index keeps its meaning")
	for r: Crafting.Recipe in rows:
		check(r.station == Crafting.ANVIL and r.enchants() and Talents.fits(r.output, r.rune) and not Hammer.heats(r) and not Crafting.makes_many(r)
			and not Crafting.pinnable(r, "paladin"), "%s: at the anvil, one at a time, no metal to beat" % r.id)
		check(Gear.is_armor(r.output) == r.classes.is_empty(), "%s: a weapon's is its own class's" % r.id)
	check_eq([Talents.FANGS, Talents.LEADER, Talents.WIDE, Talents.SCATTERED, Talents.SPITS, Talents.HIDDEN], [1, 2, 3, 4, 5, 6], "the files carry these numbers")
	check_eq([Talents.kind_of(1), Talents.kind_of(2), Talents.kind_of(3), Talents.kind_of(4), Talents.kind_of(5), Talents.kind_of(6), Talents.kind_of(0), Talents.kind_of(7)],
		[&"hound", &"hound", &"bloated", &"bloated", &"root", &"root", &"", &""], "two to a kind")
	for row: Array in [[&"sword_t2", 1, true], [&"sword_t2_fire", 2, true], [&"sword_t1", 1, false], [&"sword_t2", 3, false], [&"armor_t2", 3, true], [&"armor_t2", 1, false],
			[&"armor_rare", 3, false], [&"hat_t2", 3, false], [&"hat_t2", 5, true], [&"hat_t2_ice", 6, true], [&"hat_t1", 5, false], [&"sword_t2", 0, false], [&"sword_t2", 15, false]]:
		var item: StringName = row[0]
		var rune: int = row[1]
		check_eq(Talents.fits(item, rune), row[2], "%s with %d" % [item, rune])
	check_eq(Talents.working(piece(&"sword_t2", 2, 0)), Talents.NONE, "a broken one's does nothing")


func _check_cut() -> void:
	var r: Crafting.Recipe = _row(Talents.LEADER, &"sword_t2")
	var sword: ItemStack = piece(&"sword_t2_fire", 0, 30)
	var inv: Inventory = _bag([sword] as Array[ItemStack], 2, 4)
	var o: Crafting.Outcome = Crafting.craft(r, "paladin", inv)
	check(o.ok() and o.item == &"sword_t2_fire", "cut in (%s)" % o.why)
	check_eq([sword.id, sword.rune, sword.durability, inv.stack_at(0) == sword], [&"sword_t2_fire", Talents.LEADER, 30, true], "the piece itself, its element and wear as they were")
	check_eq([inv.count_of(&"ingot_silver"), inv.count_of(&"crystal_ice")], [1, 2], "for an ingot and two crystals of any kind")
	check_eq(Crafting.craft(r, "paladin", inv).why, Crafting.WHY_HAS_TALENT, "the same again: nothing to change")
	check(Crafting.craft(_row(Talents.FANGS, &"sword_t2"), "paladin", inv).ok() and sword.rune == Talents.FANGS, "the other takes its place")
	check_eq(Crafting.craft(r, "paladin", inv).why, Crafting.WHY_MISSING, "and nothing is left to pay with")
	var two: Inventory = _bag([piece(&"sword_t2", Talents.LEADER), piece(&"sword_t2", 0)] as Array[ItemStack])
	two.select(0)
	check(Crafting.craft(r, "paladin", two).ok() and two.stack_at(1).rune == Talents.LEADER, "of two swords the one that has it not")
	check_eq(Crafting.craft(r, "paladin", _bag([piece(&"sword_t2", 0, 0)] as Array[ItemStack])).why, Crafting.WHY_BROKEN_PIECE, "a broken one first to the anvil")
	check_eq(Crafting.craft(r, "miner", _bag([piece(&"sword_t2", 0)] as Array[ItemStack])).why, r.class_refusal(), "another class's weapon")
	var worn: Inventory = _bag([] as Array[ItemStack])
	worn.wear(ItemStack.new(&"armor_t2", 1, 0))
	check(Crafting.craft(_row(Talents.WIDE, &"armor_t2"), "miner", worn).ok() and worn.piece(Gear.PART_TOP).rune == Talents.WIDE, "the armour he wears, any class")
	var ore: Inventory = _bag([piece(&"sword_t2", 0)] as Array[ItemStack], 0)
	ore.add(&"ore_silver", 1)
	o = Crafting.craft(r, "paladin", ore)
	check(o.ok() and o.steps.size() == 1 and ore.count_of(&"ore_silver") == 0, "the ore is melted for it first (%s)" % o.why)
	check(not Crafting.shown_recipes(Crafting.ANVIL, inv).any(func(v: Crafting.Recipe) -> bool: return v.rune > 0), "no row of it by itself")
	check(not NamesKo.used_at(&"sword_t2").contains(NamesKo.station(Crafting.ANVIL)), "no card tells of it before")


## What is cut in goes with the piece, or the piece does not go.
func _check_kept() -> void:
	var d: WorldData = C.open_world(Vector2i(20, 20))
	var inv: Inventory = _bag([piece(&"sword_t2", Talents.LEADER)] as Array[ItemStack])
	check_eq(WorldItems.drop_refusal(d, C.feet(Vector2i(8, 8)), inv, 0, Vector2i(9, 8)), WorldItems.WHY_CUT_IN, "never on the ground, which has no cell for it")
	inv.stack_at(0).rune = 0
	check_eq(WorldItems.drop_refusal(d, C.feet(Vector2i(8, 8)), inv, 0, Vector2i(9, 8)), "", "one without goes down")
	var s: ItemStack = piece(&"sword_t2_fire", Talents.FANGS, 1)
	inv.slots[0] = s
	Gear.wear_weapon(inv, 0, s.id)
	check(inv.stack_at(0).broken() and inv.stack_at(0).rune == Talents.FANGS and Talents.working(inv.stack_at(0)) == Talents.NONE, "broken: still there, at rest")
	inv.note_seen(&"sword_t2")
	var mend: Crafting.Outcome = Crafting.craft(Crafting.recipe(&"repair_sword_t2"), "paladin", inv)
	check(mend.ok() and Talents.working(inv.stack_at(0)) == Talents.FANGS, "mended it works again (%s)" % mend.why)
	var chest: WorldData.Chest = WorldData.Chest.new(Config.CHEST_SLOTS)
	Storage.put_in(chest.slots, inv.stack_at(0), 1)
	check(chest.slots.any(func(c: ItemStack) -> bool: return c != null and c.rune == Talents.FANGS), "in a chest too")


func _check_count() -> void:
	var d: WorldData = C.open_world(Vector2i(30, 20))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, C.feet(Vector2i(8, 10)))
	var friend: Player = _player(d, C.feet(Vector2i(8, 12)))
	var other: Player = _player(d, C.feet(Vector2i(8, 14)))
	other.talents = null
	for row: Array in [[HereticSim.HOUND, true], [HereticSim.HOUND, false], [HereticSim.BLOATED, true], [HereticSim.ROOT, true], [HereticSim.KNIFE, true]]:
		var kind: StringName = row[0]
		var elite: bool = row[1]
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(14, 10)), kind, elite)
		a.hit_heretic(h, 1, friend.get_instance_id())
		a.hit_heretic(h, 1, other.get_instance_id())
		a.hit_heretic(h, 1000, p.get_instance_id())
		check(not h.alive(), "setup: %s down" % kind)
	var want: Dictionary[StringName, int] = {&"hound": 1, &"bloated": 1, &"root": 1}
	check_eq(p.talents.felled, want, "elites of the second dungeon's kinds, each once")
	check_eq(friend.talents.felled, want, "for whoever fought them, not the last blow's alone")
	_check_burst_counts()
	var t: Talents = Talents.new()
	for n: int in range(1, Config.TALENT_ELITES + 1):
		t.count(HereticSim.HOUND)
		check_eq([t.open(Talents.FANGS), t.open(Talents.LEADER), t.open(Talents.WIDE)], [n == 3, n == 3, false], "%d hounds" % n)


## A bloated elite that bursts by itself is no kill and leaves nothing, but who struck it has it counted, once; who only stood by has not, nor is an ordinary one.
func _check_burst_counts() -> void:
	for elite: bool in [true, false]:
		var d: WorldData = C.open_world(Vector2i(30, 20))
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(14, 10)), HereticSim.BLOATED, elite)
		var p: Player = _player(d, h.pos + Vector2(20, 0), "miner")
		var by: Player = _player(d, h.pos + Vector2(60, 0))
		a.hit_heretic(h, 1, p.get_instance_id())
		var ps: Array[Player] = [p, by]
		for i: int in 200:
			K.ticks(a, ps, 1)
			if not h.alive():
				break
		K.ticks(a, ps, 60)
		check(not h.alive() and h.killer == 0 and a.stat("killed") == 0 and a.stat("bodies_burst") == 1, "setup: it burst by itself (elite %s)" % elite)
		var want: Dictionary[StringName, int] = {}
		if elite:
			want[HereticSim.BLOATED] = 1
		check_eq(p.talents.felled, want, "burst by itself, elite %s: for who struck it" % elite)
		check(by.talents.felled.is_empty(), "and not for who stood by")
		check(d.drops.is_empty(), "nothing falls of it")


## A sword blow of `p` with `rune` cut in, to the right.
static func _swing(a: Arena, p: Player, rune: int, damage: int = 1000) -> void:
	a.player_attack(p, &"sword_t2", Combat.aim_code(Vector2.RIGHT), [p] as Array[Player], 255, damage, &"", rune)


func _check_leader() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 30))
	for y: int in range(14, 17):
		C.wall(d, Vector2i(11, y))
	var a: Arena = K.kind_arena(d)
	var at: Vector2 = C.feet(Vector2i(10, 12))
	var p: Player = _player(d, at - Vector2(14, 0))
	var near: HereticSim = a.spawn_heretic(at + Vector2(0, -40), HereticSim.HOUND)
	var far: HereticSim = a.spawn_heretic(at + Vector2(0, -52), HereticSim.HOUND)
	var elite: HereticSim = a.spawn_heretic(at + Vector2(30, -30), HereticSim.HOUND, true)
	var hidden: HereticSim = a.spawn_heretic(C.feet(Vector2i(13, 14)), HereticSim.HOUND)
	hidden.pos = at + Vector2(38, 26)
	var talents: Talents = p.talents
	for row: Array in [["no talent", Talents.NONE, false], ["the other", Talents.FANGS, false], ["his talents rest", Talents.LEADER, false], ["it", Talents.LEADER, true]]:
		var name_of: String = row[0]
		var rune: int = row[1]
		p.talents = talents if name_of != "his talents rest" else null
		var h: HereticSim = a.spawn_heretic(at, HereticSim.HOUND)
		_swing(a, p, rune)
		check(not h.alive(), "%s: setup: a kill" % name_of)
		check_eq([near.stun_ticks > 0, far.stun_ticks, elite.stun_ticks], [row[2], 0, 0], "%s: only the ordinary one within reach cowers" % name_of)
	check_eq(near.stun_ticks, Config.TALENT_COWER_TICKS, "for so long")
	check(near.by_talent, "and by a talent: its stars say so (_check_light)")
	near.stun_ticks = 0
	a.spawn_heretic(at, HereticSim.HOUND)
	_swing(a, p, Talents.LEADER)
	check_eq(near.stun_ticks, 0, "never twice")
	near.cowed = false
	var skilled: HereticSim = a.spawn_heretic(at, HereticSim.HOUND)
	a.hit_heretic(skilled, 1000, p.get_instance_id())
	check(not skilled.alive() and near.stun_ticks == 0, "a kill by anything but his basic attack: nothing")
	# a wall between
	var b: Arena = K.kind_arena(d)
	var east: HereticSim = b.spawn_heretic(C.feet(Vector2i(12, 15)), HereticSim.HOUND)
	b.spawn_heretic(C.feet(Vector2i(10, 15)), HereticSim.HOUND)
	p.sim_position = C.feet(Vector2i(10, 15)) - Vector2(14, 0)
	_swing(b, p, Talents.LEADER)
	check(b.stat("killed") == 1 and east.stun_ticks == 0, "who sees it not does not cower")
	# an arrow carries it
	var far_off: Player = _player(d, C.feet(Vector2i(10, 22)), "archer")
	var c: Arena = K.kind_arena(d)
	var shot: HereticSim = c.spawn_heretic(C.feet(Vector2i(14, 22)), HereticSim.HOUND)
	var by: HereticSim = c.spawn_heretic(C.feet(Vector2i(16, 22)), HereticSim.HOUND)
	c.stun_heretic(shot, 600)
	c.stun_heretic(by, 1)
	c.player_attack(far_off, &"bow_t2", Combat.aim_code(Vector2.RIGHT), [far_off] as Array[Player], 255, 1000, &"", Talents.LEADER)
	for i: int in 40:
		if shot.alive():
			c.step([far_off] as Array[Player])
	check(not shot.alive() and by.cowed and c.striking_rune == Talents.NONE, "an arrow's kill as well")


## `h`, whole and winding up at `at`, takes a light blow of `p`: whether it stands still.
static func _stopped(a: Arena, p: Player, h: HereticSim, at: Vector2, rune: int) -> bool:
	h.hp = h.max_hp()
	h.stun_ticks = 0
	h.pos = at
	h.state = HereticSim.State.ATTACK
	h.state_ticks = 0
	_swing(a, p, rune, 5)
	return h.stun_ticks > 0


func _check_fangs() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var at: Vector2 = C.feet(Vector2i(12, 10))
	var p: Player = _player(d, at - Vector2(14, 0))
	var h: HereticSim = a.spawn_heretic(at, HereticSim.BLOATED)
	check(not _stopped(a, p, h, at, Talents.FANGS), "nothing dodged: a blow like any other")
	# only a dash through a foe's blow is one
	p.take_hit(5, true)
	check_eq(p.talents.slipped, 0, "hit: no")
	p.take_hit(5, true)
	check_eq(p.talents.slipped, 0, "still blinking from the last: no")
	p.vitals.dash_ticks = 5
	p.take_hit(5, true, true)
	check_eq(p.talents.slipped, 0, "a pool: no")
	p.take_hit(5)
	check_eq(p.talents.slipped, 0, "nobody's blow: no")
	p.take_hit(5, true)
	check_eq(p.talents.slipped, Config.TALENT_SLIP_TICKS, "a foe's: yes")
	p.vitals.dash_ticks = 0
	check(not _stopped(a, p, h, at, Talents.LEADER), "with the other talent: nothing")
	check(p.talents.slipped > 0, "and it waits")
	p.sim_position -= Vector2(200, 0)
	_swing(a, p, Talents.FANGS, 5)
	check(p.talents.slipped > 0, "a blow in the air leaves it")
	p.sim_position += Vector2(200, 0)
	check(_stopped(a, p, h, at, Talents.FANGS) and h.stun_ticks == Config.TALENT_FANGS_TICKS and h.state != HereticSim.State.ATTACK, "the next blow stops it in its attack")
	check(not _stopped(a, p, h, at, Talents.FANGS), "one blow, not two")
	p.talents.slip()
	h.elite = true
	check(not _stopped(a, p, h, at, Talents.FANGS), "an elite only feels it as ever")
	h.elite = false
	p.talents.slip()
	for i: int in Config.TALENT_SLIP_TICKS:
		p.talents.step()
	check(not _stopped(a, p, h, at, Talents.FANGS), "too late")
	p.talents.slip()
	a.step([p] as Array[Player])
	check_eq(p.talents.slipped, Config.TALENT_SLIP_TICKS - 1, "the arena counts it down")


## Most dashes are out of a blow's way, not through it: one begun while a foe winds up at him counts as well, and no other.
func _check_dashes() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var at: Vector2 = C.feet(Vector2i(12, 10))
	for row: Array in [["nobody by", false, 0, Talents.FANGS, true, 0], ["a foe that only walks up", true, -1, Talents.FANGS, true, 0], ["one winding up at him", true, 0, Talents.FANGS, true, 1],
			["its last tick of it", true, -2, Talents.FANGS, true, 1], ["its blow come down", true, -3, Talents.FANGS, true, 0], ["the other talent in his hand", true, 0, Talents.LEADER, true, 0],
			["at another", true, 0, Talents.FANGS, false, 0], ["no talent", true, 0, Talents.NONE, true, 0]] as Array[Array]:
		var a: Arena = K.kind_arena(d)
		var p: Player = _player(d, at - Vector2(60, 0))
		var rune: int = row[3]
		var counts: bool = row[5] == 1
		p.inventory.slots[p.inventory.selected] = piece(&"sword_t2", rune)
		if row[1]:
			var h: HereticSim = a.spawn_heretic(at, HereticSim.BLOATED)
			h.has_target = true
			h.target_id = p.get_instance_id() if row[4] else 1
			h.state = HereticSim.State.CHASE if row[2] == -1 else HereticSim.State.ATTACK
			h.state_ticks = h.telegraph() - 1 if row[2] == -2 else h.telegraph() if row[2] == -3 else 0
		p.talents.dashes(a, p)
		check_eq(p.talents.slipped, 0, "%s, and he stands: nothing" % row[0])
		p.vitals.dash_ticks = 5
		p.talents.dashes(a, p)
		check_eq(p.talents.slipped, Config.TALENT_SLIP_TICKS if counts else 0, "a dash, %s" % row[0])
	# one under way when it starts to wind up is not away from it; the next one is
	var b: Arena = K.kind_arena(d)
	var q: Player = _player(d, at - Vector2(60, 0))
	q.inventory.slots[q.inventory.selected] = piece(&"sword_t2", Talents.FANGS)
	q.vitals.dash_ticks = 5
	q.talents.dashes(b, q)
	var late: HereticSim = b.spawn_heretic(at, HereticSim.BLOATED)
	late.has_target = true
	late.target_id = q.get_instance_id()
	late.state = HereticSim.State.ATTACK
	q.talents.dashes(b, q)
	check_eq(q.talents.slipped, 0, "already dashing as it begins: no")
	q.vitals.dash_ticks = 0
	q.talents.dashes(b, q)
	q.vitals.dash_ticks = 5
	q.talents.dashes(b, q)
	check_eq(q.talents.slipped, Config.TALENT_SLIP_TICKS, "the next one: yes")


## The foe the bite was for falls by it: the nearest ordinary one in its place, and only that one.
func _check_bite_passes() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	C.wall(d, Vector2i(12, 8))
	var a: Arena = K.kind_arena(d)
	var at: Vector2 = C.feet(Vector2i(12, 10))
	var p: Player = _player(d, at - Vector2(14, 0))
	var near: HereticSim = a.spawn_heretic(at + Vector2(0, 40), HereticSim.BLOATED)
	var next: HereticSim = a.spawn_heretic(at + Vector2(0, 46), HereticSim.BLOATED)
	var elite: HereticSim = a.spawn_heretic(at + Vector2(-20, 30), HereticSim.BLOATED, true)
	var far: HereticSim = a.spawn_heretic(at + Vector2(10, Config.TALENT_COWER_PX + 20), HereticSim.BLOATED)
	var behind: HereticSim = a.spawn_heretic(at - Vector2(0, 2.9 * Config.TILE), HereticSim.BLOATED)
	for slipped: bool in [false, true]:
		var h: HereticSim = a.spawn_heretic(at, HereticSim.BLOATED)
		if slipped:
			p.talents.slip()
		_swing(a, p, Talents.FANGS)
		check(not h.alive(), "setup: it fell")
		check_eq([near.stun_ticks > 0 and near.by_talent, next.stun_ticks, elite.stun_ticks, far.stun_ticks, behind.stun_ticks], [slipped, 0, 0, 0, 0],
			"after a slip %s: the nearest ordinary one it can see" % slipped)
	p.talents.slip()
	a.spawn_heretic(at, HereticSim.BLOATED)
	_swing(a, p, Talents.FANGS)
	check(next.stun_ticks > 0, "one that stands still already is passed over")


func _check_wide() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var lay: Dictionary[String, int] = {}
	for how: String in ["bare", "wide", "beside", "off", "the saint's", "broken", "at rest"] as Array[String]:
		var a: Arena = K.kind_arena(d)
		var at: Vector2 = C.feet(Vector2i(12, 10))
		a.add_pool(at, 22.0, 200, 30, 1, how == "the saint's")
		var p: Player = _player(d, at + Vector2(22.0 + Config.TALENT_POOL_PX + (-1.0 if how == "beside" else 2.0) if how in ["beside", "off"] else 0.0, 0))
		if how != "bare":
			p.inventory.wear(piece(&"armor_t2", Talents.WIDE, 0 if how == "broken" else -1))
		if how == "at rest":
			p.talents = null
		while a.pools.size() > 0 and lay.get(how, 0) < 1000:
			p.vitals.hp = 100
			a.step([p] as Array[Player])
			lay[how] = lay.get(how, 0) + 1
	for how: String in ["wide", "beside"] as Array[String]:
		check(absi(lay[how] * 2 - lay["bare"]) <= 2, "%s: it dries twice as fast (%d ticks, %d)" % [how, lay[how], lay["bare"]])
	for how: String in ["off", "the saint's", "broken", "at rest"] as Array[String]:
		check_eq(lay[how], lay["bare"], "%s: as ever" % how)


func _check_scattered() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 20))
	var a: Arena = K.kind_arena(d)
	var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), HereticSim.HOUND)
	var sees: Callable = func(p: Player) -> Array: return [a.can_target(h, p), a._kept(h, p)]
	for share: float in [0.4, 0.8]:
		var p: Player = _player(d, h.pos + Vector2(h.sight() * share, 0))
		p.inventory.wear(piece(&"armor_t2", Talents.SCATTERED))
		a.pools.clear()
		check_eq(sees.call(p), [true, true], "%.1f of its sight, on dry ground: seen" % share)
		a.add_pool(p.sim_position, 22.0, 200, 30, 1)
		check_eq(sees.call(p), [share < 0.5, share < 0.5], "in a pool: only from half as far" )
		a.pools.clear()
		a.add_pool(p.sim_position + Vector2(0, 22.0 + Config.TALENT_POOL_PX - 1.0), 22.0, 200, 30, 1)
		check_eq(sees.call(p), [share < 0.5, share < 0.5], "and so near one")
		a.pools.clear()
		a.add_pool(p.sim_position, 22.0, 200, 30, 1, true)
		check_eq(sees.call(p), [true, true], "the saint's own hides nobody")
		a.pools.clear()
		a.add_pool(p.sim_position, 22.0, 200, 30, 1)
		p.talents = null
		check_eq(sees.call(p), [true, true], "his talents at rest: seen")
	var struck: Player = _player(d, h.pos + Vector2(h.sight() * 0.8, 0))
	struck.inventory.wear(piece(&"armor_t2", Talents.SCATTERED))
	a.add_pool(struck.sim_position, 22.0, 200, 30, 1)
	a.hit_heretic(h, 1, struck.get_instance_id())
	check_eq(sees.call(struck), [true, true], "who strikes it is noticed as ever")


## Bolts of a crossbow at him from a distance: when they get to him, and how fast they go by.
func _check_spits() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 20))
	var took: Dictionary[String, int] = {}
	for how: String in ["bare", "hat", "broken", "at rest"] as Array[String]:
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), HereticSim.CROSSBOW)
		var p: Player = _player(d, h.pos + Vector2(140, 0))
		if how != "bare":
			p.inventory.wear(piece(&"hat_t2", Talents.SPITS, 0 if how == "broken" else -1))
		if how == "at rest":
			p.talents = null
		a.bolts.append(a._bolt_of(h, Vector2.RIGHT))
		a.heretics.clear()
		var b: BossFight.Bolt = a.bolts[0]
		var fastest: float = 0.0
		var slowest: float = 99.0
		for i: int in 200:
			if b.done:
				break
			var was: Vector2 = b.pos
			a.step([p] as Array[Player])
			took[how] = took.get(how, 0) + 1
			if not b.done:
				fastest = maxf(fastest, b.pos.distance_to(was))
				slowest = minf(slowest, b.pos.distance_to(was))
		check_eq(b.stopped_by, "player", "%s: it still gets to him" % how)
		check_eq(slowest < fastest * 0.9, how == "hat", "%s: slower at the end (%.2f of %.2f px)" % [how, slowest, fastest])
	check(took["hat"] > took["bare"] and took["broken"] == took["bare"] and took["at rest"] == took["bare"], "later with the hat alone: %s" % took)
	# One that goes by beside him: as far as the line on the ground said, later; its trail of light only while it is slow.
	var ends: Dictionary[String, Vector2] = {}
	var ticks: Dictionary[String, int] = {}
	for how: String in ["bare", "hat"] as Array[String]:
		var a: Arena = K.kind_arena(d)
		var h: HereticSim = a.spawn_heretic(C.feet(Vector2i(10, 10)), HereticSim.CROSSBOW)
		var p: Player = _player(d, h.pos + Vector2(90, 34))
		if how == "hat":
			p.inventory.wear(piece(&"hat_t2", Talents.SPITS))
		var b: BossFight.Bolt = a._bolt_of(h, Vector2.RIGHT)
		a.bolts.append(b)
		a.heretics.clear()
		var folk: Node2D = Node2D.new()
		var ground: Node2D = Node2D.new()
		add_node(folk)
		add_node(ground)
		var view: HereticKindsView = HereticKindsView.new()
		view.setup(a, folk, ground)
		var slow: Array[bool] = []
		while not b.done and ticks.get(how, 0) < 400:
			a.step([p] as Array[Player])
			ticks[how] = ticks.get(how, 0) + 1
			if not b.done:
				var n: Node2D = _trail(folk, view, a, b)
				check(n != null and b.dragged == n.visible, "%s: the light behind it at %s" % [how, b.pos])
				if ticks[how] == 1 and n != null:
					var cards: Cards3D = Cards3D.new()
					var card: Cards3D.Card = Cards3D.Card.new()
					cards._glow(n, card)
					check_eq(card.glows, [n], "a light in a dark dungeon too, from its first tick")
					cards.free()
				if slow.is_empty() or slow[-1] != b.dragged:
					slow.append(b.dragged)
		check_eq([b.stopped_by, slow], ["spent", [false, true, false] if how == "hat" else [false]], "%s: past him, slow only near him" % how)
		ends[how] = b.pos
	check(ends["hat"].distance_to(ends["bare"]) <= 3.0 and ticks["hat"] > ticks["bare"], "to the same place (%s, %s), later (%s)" % [ends["bare"], ends["hat"], ticks])


## What is behind bolt `b` in the picture now.
static func _trail(folk: Node2D, view: HereticKindsView, a: Arena, b: BossFight.Bolt) -> Node2D:
	view.sync()
	var n: Node = folk.get_node_or_null("HereticBolt_%d" % b.id)
	return n.get_node_or_null(HereticKindsView.DRAG) as Node2D if n != null and a.bolts.has(b) else null


func _check_hidden() -> void:
	var d: WorldData = C.open_world(Vector2i(60, 30))
	for y: int in range(6, 15):
		C.wall(d, Vector2i(14, y))
	var a: Arena = K.kind_arena(d)
	var p: Player = _player(d, C.feet(Vector2i(10, 10)))
	a.spawn_heretic(C.feet(Vector2i(18, 10)), HereticSim.HOUND, true)
	a.spawn_heretic(C.feet(Vector2i(17, 12)), HereticSim.HOUND)
	a.spawn_heretic(C.feet(Vector2i(10 + Config.TALENT_MARKS_TILES + 1, 10)), HereticSim.ROOT, true)
	var near: HereticSim = a.heretics[0]
	var root: HereticSim = a.spawn_heretic(C.feet(Vector2i(8, 12)), HereticSim.ROOT, true)
	var none: Array[HereticSim] = []
	check_eq(Talents.marks(a, p), none, "no hat: nothing")
	p.inventory.wear(piece(&"hat_t2", Talents.SPITS))
	check_eq(Talents.marks(a, p), none, "the other talent: nothing")
	p.inventory.wear(piece(&"hat_t2", Talents.HIDDEN))
	check_eq(Talents.marks(a, p), [root, near] as Array[HereticSim], "the elites, behind the wall too, the nearest first; not the ordinary one, nor one too far")
	check_eq(Talents.sunk(Talents.marks(a, p)), [] as Array[Vector2i], "who stands there needs no star")
	root.sink_in = 30
	check_eq(Talents.sunk(Talents.marks(a, p)), [Vector2i(8, 12)] as Array[Vector2i], "who is under the ground has one")
	p.talents = null
	check_eq(Talents.marks(a, p), none, "his talents at rest: nothing")
	check_eq(Talents.marks(null, p), none, "nor where nobody fights")
	# in the picture (its middle is the player, 480 x 270): those out of it alone, the nearest three; one that aims at him has its ember
	var shown: ShotMarks = ShotMarks.new()
	add_node(shown)
	var view: Vector2 = Vector2(480.0, 270.0)
	var origin: Vector2 = view / 2.0 - p.sim_position
	shown.eye = func(at: Vector2) -> Vector2: return at + origin
	var far: Array[HereticSim] = []
	for i: int in 5:
		far.append(a.spawn_heretic(p.sim_position + Vector2(260.0 + 10.0 * i, 0.0), HereticSim.HOUND, true))
	shown.elites = [near, far[0], far[1], far[2], far[3]] as Array[HereticSim]
	shown.foes = [far[1], far[4]] as Array[HereticSim]
	check_eq(shown.told(view), [far[1], far[4], far[0], far[2], far[3]] as Array[HereticSim], "the two that aim, and the elites out of the picture, one mark each")
	shown.foes.clear()
	check_eq(shown.told(view), [far[0], far[1], far[2]] as Array[HereticSim], "the nearest three")
	var star: Image = ShotMarks.picture(Vector2.DOWN, -1.0).get_image()
	var mid: int = star.get_width() / 2
	check(star.get_pixel(mid, mid) == DustView.STAR_LIGHT and star.get_pixel(mid + 3, mid) == DustView.MARK and star.get_pixel(mid, mid + ShotMarks.RADIUS + 3) == DustView.MARK
		and star.get_pixel(mid + 3, mid + 3).r < 0.2 and star.get_pixel(mid, 0).a == 0.0, "a star, and a point on its side")
	check(ShotMarks.picture(Vector2.DOWN, 1.0).get_image().get_pixel(mid, mid) != DustView.STAR_LIGHT, "an ember is none")
	var dust: DustView = DustView.new()
	add_node(dust)
	dust.data = d
	dust.mark([Vector2i(18, 10)] as Array[Vector2i])
	var stars: DeepStars = DeepStars.new()
	add_node(stars)
	stars.follow(dust, d)
	check(stars.visible and stars.cells == ({Vector2i(18, 10): DustView.MARK} as Dictionary[Vector2i, Color]), "through a wide dungeon's rock as well")
	dust.mark([] as Array[Vector2i])
	stars.follow(dust, d)
	check(not stars.visible, "and gone")


## Where the light is: before a small body, and on the weapon in a tall one's hand (TallFigure.weapon); what flies off flies from there.
func _check_light_place() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var at: Vector2 = C.feet(Vector2i(12, 10))
	var p: Player = _player(d, at)
	var l: TalentLight = p.talent_light
	p.aim_point = at + Vector2(40, 0)
	p.inventory.slots[p.inventory.selected] = piece(&"sword_t2", Talents.FANGS)
	p.talents.slip()
	l.step(p)
	var before: Vector2 = Vector2(TalentLight.REACH, -TalentLight.UP)
	check(l._at == before and l._grain == 1.0, "a small body's: before him, where he aims, on whole px (%s, %s)" % [l._at, l._grain])
	p.action_anim = RigData.Anim.THROW
	l.step(p)
	check(l.visible, "and as he throws too: that hand is as it was")
	p.action_anim = -1
	var kept: Dictionary[String, TallSheet] = TallSheet._known
	TallSheet._known = {"paladin": TallTest.bladed()}
	p.character.side = Aim.Sector.EAST
	p.character.wields = &"silver"
	p.character.be_tall(true)
	p.character.tall.set_process(false)
	p.character.tall.show_now()
	l.step(p)
	var end: Vector2 = p.character.tall.weapon(true)
	check(end != Vector2.INF and l._at.distance_to(end) < 0.3 and l._at.distance_to(before) > 3.0 and l._grain == TallSheet.DOT, "a tall one's: on the end of the blade (%s, %s)" % [l._at, end])
	for row: Array in [[RigData.Anim.THROW, &"potion_poison", false], [Config.DRINK_ANIM, &"potion_healing", false], [Config.DRINK_ANIM, &"meat", false],
			[RigData.Anim.SWORD, &"sword_t2", true], [RigData.Anim.MAGIC, &"", true], [-1, &"", true]]:
		p.action_anim = row[0]
		p.action_item = row[1]
		l.step(p)
		check_eq([l.hand > 0, l.visible], [true, row[2]], "action %d with %s: seen while the weapon is in his hand" % [p.action_anim, p.action_item])
	p.action_item = &""
	p.character.show_action(RigData.Anim.MAGIC, 0)
	for with: TallSheet in [TallTest.sheet({"idle": [2, 24.0, 0.0], "throw": [3, 0.0, 0.0]}), TallTest.bladed()] as Array[TallSheet]:
		p.character.tall.take(with)
		l.step(p)
		check_eq(l.visible, not with.moves.has(TallActs.THROW), "a cast its sheet has no picture of: seen but where that is shown as a throw")
	p.character.end_action()
	p.character.tall.show_now()
	p.character.tall._clock = 72.0
	p.talents.bitten += 1
	l.step(p)
	check(l.flying == 0, "the bite")
	var from: Vector2 = l._at
	p.character.tall.show_now()
	l.step(p)
	check(l.flying == 1 and l._at == from and p.character.tall.weapon(true).distance_to(from) > 1.0, "what flies off does not go with the blade")
	p.inventory.slots[p.inventory.selected] = piece(&"sword_t2", Talents.LEADER)
	l.flying = -1
	l.step(p)
	check_eq(l._at, Vector2(TalentLight.REACH, -TalentLight.UP - p.character.tall.over() / 2), "with a weapon that has no light it is not looked for")
	TallSheet._known = kept


## What they show him: the light before his hand, the stars over whom one of them stopped, the rim of the pool he dries.
func _check_light() -> void:
	var d: WorldData = C.open_world(Vector2i(40, 20))
	var a: Arena = K.kind_arena(d)
	var at: Vector2 = C.feet(Vector2i(12, 10))
	var p: Player = _player(d, at - Vector2(14, 0))
	var l: TalentLight = p.talent_light
	p.aim_point = at
	for row: Array in [["a plain one", Talents.NONE, -1, 0], ["the other talent's", Talents.LEADER, -1, 0], ["a broken one", Talents.FANGS, 0, 0],
			["it", Talents.FANGS, -1, Config.TALENT_SLIP_TICKS]]:
		var rune: int = row[1]
		var left: int = row[2]
		var hand: int = row[3]
		p.inventory.slots[p.inventory.selected] = piece(&"sword_t2", rune, left)
		p.talents.slip()
		l.step(p)
		check(l.hand == hand and l.visible == (hand > 0), "%s in his hand after a slip: a light for %d ticks (%d)" % [row[0], hand, l.hand])
	for i: int in Config.TALENT_SLIP_TICKS:
		p.talents.step()
		l.step(p)
		check(l.flying == -1, "it does not fly off by itself")
	check(l.hand == 0 and not l.visible, "the time is up: it goes out")
	var h: HereticSim = a.spawn_heretic(at, HereticSim.BLOATED)
	h.hp = h.max_hp()
	p.talents.slip()
	p.sim_position -= Vector2(200, 0)
	_swing(a, p, Talents.FANGS, 5)
	l.step(p)
	check(l.hand > 0 and l.flying == -1, "a blow in the air: it waits")
	p.sim_position += Vector2(200, 0)
	_swing(a, p, Talents.FANGS, 5)
	l.step(p)
	check(l.hand == 0 and l.flying == 0 and l.visible and h.by_talent, "the bite: it flies off with it")
	for i: int in TalentLight.FLY_TICKS:
		l.step(p)
	check(l.flying == -1 and not l.visible, "and is gone")
	var view: Heretic = Heretic.new()
	_nodes.append(view)
	view.show_sim(h)
	check(view.stun_stars.visible and view.stun_stars.modulate == TalentLight.light, "the stars over whom it bit are in its colour")
	a.stun_heretic(h, 10)
	view.show_sim(h)
	check(view.stun_stars.visible and view.stun_stars.modulate == Color.WHITE, "stunned by something else since: as ever")
	var archer: Player = _player(d, at, "archer")
	archer.talents.slip()
	archer.talent_light.step(archer)
	a.player_attack(archer, &"bow_t2", Combat.aim_code(Vector2.RIGHT), [archer] as Array[Player], 255, 5, &"", Talents.FANGS)
	archer.talent_light.step(archer)
	check_eq(archer.talent_light.flying, 0, "an arrow takes it along as it is let go")
	var other: Talents = Talents.new()
	other.bitten = 7
	p.talents = other
	l.step(p)
	check_eq(l.flying, -1, "another character's: no blow of his")
	a.add_pool(p.sim_position, 22.0, 200, 30, 1)
	HereticKindsView.watched = p
	check(not HereticKindsView._drying(a.pools[0]), "a pool under him: as ever")
	p.inventory.wear(piece(&"armor_t2", Talents.WIDE))
	check(HereticKindsView._drying(a.pools[0]), "one that he dries has its rim")
	p.sim_position += Vector2(24.0 + Config.TALENT_POOL_PX, 0)
	check(not HereticKindsView._drying(a.pools[0]), "and not once he is away from it")
	HereticKindsView.watched = null


func _check_file() -> void:
	var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
	c.name = "Talent"
	c.class_id = "paladin"
	check(not CharacterSave.encode(c).get_string_from_ascii().contains("talents"), "none: no word of it in the file")
	c.talents.felled = {&"hound": 3, &"of_later": 2}
	c.stacks.resize(Config.INVENTORY_SLOTS)
	c.stacks[0] = piece(&"sword_t2", Talents.LEADER)
	var back: CharacterSave.Result = CharacterSave.read(CharacterSave.encode(c))
	if not check(back.ok() and back.fitted.is_empty(), "it opens: %s %s" % [back.error, back.fitted]):
		return
	check_eq(back.character.talents.felled, c.talents.felled, "as it was written, a later build's kind too")
	check(back.character.stacks[0].rune == Talents.LEADER and not back.character.kept.has("talents"), "and what is cut into the sword")
	var root: Dictionary = JSON.parse_string(CharacterSave.encode(c).get_string_from_ascii())
	for bad: Array in [[3, {}], [{"hound": 0}, {}], [{"hound": 1.5, "root": 2}, {&"root": 2}], [{"hound": "3"}, {}], [{"No Kind": 1}, {}]]:
		root["talents"] = bad[0]
		var got: CharacterSave.Result = CharacterSave.read(JSON.stringify(root).to_ascii_buffer())
		if check(got.ok(), "talents %s: opened (%s)" % [bad[0], got.error]):
			var want: Dictionary = bad[1]
			check(got.character.talents.felled == want and not got.fitted.is_empty(), "talents %s: what reads of it, and a note" % [bad[0]])


## Of two pieces it may be cut into the card says which one it is, or how to choose; over a talent, what goes stays and the material's name says it.
func _check_which() -> void:
	for r: Crafting.Recipe in Crafting.recipes().filter(func(v: Crafting.Recipe) -> bool: return v.rune > 0):
		var owner: String = r.classes[0] if not r.classes.is_empty() else "archer"
		var twin: int = 1 + (r.rune - 1) / 2 * 2 + r.rune % 2
		for had: Array in [[0, 0], [twin, 0], [0, twin], [twin, twin], [r.rune, 0], [0, r.rune], [r.rune, twin], [twin, r.rune]]:
			for hand: int in [3, 4, 6]:
				var inv: Inventory = Inventory.new()
				inv.add(&"ingot_silver", 99)
				inv.add(&"crystal_fire", 99)
				for i: int in 2:
					var cut: int = had[i]
					inv.slots[3 + i] = piece(Element.variant(r.output, &"earth"), cut, 40)
				inv.note_seen(r.output)
				inv.select(hand)
				var on: ItemStack = Gear.to_enchant(inv, r.inputs[0].items(), r.rune)
				var card: InfoCard.Content = InfoCard.of_recipe(r, owner, inv, null)
				var label: String = "%s, %s, slot %d in hand" % [r.id, had, hand]
				var two: bool = not had.has(r.rune)
				var over: bool = on.rune > 0
				var held: bool = on == inv.stack_at(hand)
				check_eq(card.says(NamesKo.CUTS_HELD), two and not over and held, label + ": the one in hand")
				check_eq(card.says(NamesKo.CUTS_HOLD), two and not over and not held, label + ": how to choose")
				check_eq(card.says(NamesKo.talent_goes(twin)), over, label + ": what goes")
				check_eq(card.says(NamesKo.CUTS_INTO[&"held" if held else &"bag"] % NamesKo.item(r.output)), two and over, label + ": and from which")
				check(card.says(NamesKo.talent_does(r.rune)) and card.says(NamesKo.hint("talent")), label + ": what it does, and the key")
				check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, label + ": as tall as the others")
		if Gear.is_armor(r.output):
			var bag: Inventory = _bag([piece(r.output, twin, 40)] as Array[ItemStack])
			bag.put_on(Gear.part_of(r.output), piece(r.output, twin, 40))
			bag.note_seen(r.output)
			bag.select(6)
			check(InfoCard.of_recipe(r, owner, bag, null).says(NamesKo.CUTS_INTO[&"worn"] % NamesKo.item(r.output)), "%s: the one he wears" % r.id)


## Which one it is cut into: the one in hand, the one he wears, then of those in the bag one without a talent before one whose talent would go; the picture
## in the row is of that one, and the element's choice stays what it was.
func _check_picks() -> void:
	for first: int in [3, 4] as Array[int]:
		var inv: Inventory = Inventory.new()
		inv.add(&"ingot_silver", 1)
		inv.add(&"crystal_fire", 2)
		inv.slots[first] = piece(&"armor_t2_ice", Talents.WIDE, 50)
		inv.slots[7 - first] = piece(&"armor_t2_earth", Talents.NONE, 30)
		inv.note_seen(&"armor_t2")
		var r: Crafting.Recipe = Crafting.recipe(&"talent_%d_armor_t2" % Talents.SCATTERED)
		var ids: Array[StringName] = r.inputs[0].items()
		inv.select(6)
		check(Gear.to_enchant(inv, ids, r.rune) == inv.slots[7 - first], "%d: the one without a talent" % first)
		check(Gear.to_enchant(inv, ids) == inv.slots[3], "%d: an element goes on the first, as before" % first)
		check(InfoCard.of_recipe(r, "paladin", inv, null).says(NamesKo.CUTS_HOLD), "%d: nothing goes, the card says how to choose" % first)
		var panel: CraftingPanel = CraftingPanel.new()
		_nodes.append(panel)
		panel.inventory = inv
		check_eq(panel.parts_of(r, r.inputs[0], 0, &"")[0][0], &"armor_t2_earth", "%d: and it is the one in the row" % first)
		inv.select(first)
		check(Gear.to_enchant(inv, ids, r.rune) == inv.slots[first], "%d: the one in hand, whatever it has" % first)
		inv.select(6)
		inv.slots[7 - first].durability = 0
		check(Gear.to_enchant(inv, ids, r.rune) == inv.slots[first], "%d: no broken one" % first)
		inv.slots[7 - first].durability = 30
		var plain: ItemStack = inv.slots[7 - first]
		var cut: ItemStack = inv.slots[first]
		inv.slots[first] = null
		inv.put_on(Gear.PART_TOP, cut)
		check(Gear.to_enchant(inv, ids, r.rune) == cut, "%d: the one he wears before the bag's" % first)
		inv.put_on(Gear.PART_TOP, null)
		inv.slots[first] = cut
		check(Crafting.craft(r, "paladin", inv).ok() and plain.rune == r.rune and cut.rune == Talents.WIDE, "%d: made: both have one" % first)


## The row under the next step's line that tells of an open talent: of his own silver only, and no more once one piece of it has one.
func _check_row() -> void:
	var t: Talents = Talents.new()
	for kind: StringName in Talents.KINDS:
		t.felled[kind] = Config.TALENT_ELITES
	for class_id: String in Config.CLASSES:
		var inv: Inventory = _bag([piece(Vow.silver(class_id), 0, 40)] as Array[ItemStack])
		check_eq(Main.talent_to_cut(inv, t, class_id), Talents.kind_of(1), "%s: his silver weapon has none" % class_id)
		inv.slots[0].rune = 2
		check_eq(Main.talent_to_cut(inv, t, class_id), &"", "%s: it has one" % class_id)
		for tool: StringName in [&"pickaxe_t2", &"sickle_t2", &"axe_t2", Element.variant(Vow.silver(class_id), &"fire")] as Array[StringName]:
			inv.slots[5] = ItemStack.new(tool, 1, 0)
			check_eq(Main.talent_to_cut(inv, t, class_id), &"", "%s: nor for a %s beside it" % [class_id, tool])
		inv.slots[0].durability = 0
		check_eq(Main.talent_to_cut(inv, t, class_id), &"", "%s: nor while the one with it is broken, his spare whole" % class_id)
		var cut: ItemStack = inv.slots[0]
		inv.slots[0] = null
		check_eq(Main.talent_to_cut(inv, t, class_id), Talents.kind_of(1), "%s: the one with it lost or in a chest: of his spare again" % class_id)
		inv.slots[5].durability = 0
		check_eq(Main.talent_to_cut(inv, t, class_id), &"", "%s: a broken one takes none" % class_id)
		inv.slots[0] = cut
		inv.slots[6] = piece(&"armor_t2", 0, 40)
		check_eq(Main.talent_to_cut(inv, t, class_id), Talents.kind_of(3), "%s: his armour has none" % class_id)


func _check_words() -> void:
	for kind: StringName in Talents.KINDS:
		if not Talents.known(kind):
			continue
		for n: int in [1, 2, 3] as Array[int]:
			check(UiText.width(NamesKo.talent_count(kind, n)) <= 398, "one line: %s" % NamesKo.talent_count(kind, n))
	for r: Crafting.Recipe in Crafting.recipes().filter(func(v: Crafting.Recipe) -> bool: return v.rune > 0):
		var owner: String = r.classes[0] if not r.classes.is_empty() else "archer"
		for had: int in [0, 1 + (r.rune - 1) / 2 * 2 + r.rune % 2] as Array[int]:
			var inv: Inventory = _bag([piece(StringName(String(r.output) + "_fire"), had, 40)] as Array[ItemStack])
			inv.note_seen(r.output)
			var card: InfoCard.Content = InfoCard.of_recipe(r, owner, inv, null)
			check(InfoCard.height_of(card, InfoCard.rows_of(card).size()) <= InfoCard.BESIDE_MAX_H, "%s over %d: its card is no taller than the others" % [r.id, had])
			check(card.says(NamesKo.hint("talent")) and card.says(NamesKo.talent_goes(had)) if had > 0 else card.says(NamesKo.hint("talent")), "%s over %d: the key, and what it costs" % [r.id, had])
			check(card.says(NamesKo.talent_does(r.rune)) and (had > 0 or card.says(NamesKo.TALENT_STAYS)), "%s over %d: what it does, and the first time that it stays" % [r.id, had])
		check(UiText.width(NamesKo.recipe_label(r)) <= NamesKo.TALENT_ROW_W, "%s: its row's name" % NamesKo.recipe_label(r))
		var d: WorldData = C.open_world(Vector2i(20, 20))
		var p: Player = _player(d, C.feet(Vector2i(8, 8)), owner)
		var has: ItemStack = piece(StringName(String(r.output) + "_earth"), r.rune, 20)
		has.tempered = 3
		p.inventory.slots[0] = has
		var of: InfoCard.Content = InfoCard.of_gear(has, p.inventory, p)
		check(of.says(NamesKo.talent_of(has)) and of.says(NamesKo.talent_does(r.rune, true)) and of.says(NamesKo.item_does(has.id, 0)), "%s: the piece's card says it" % r.id)
		check(InfoCard.height_of(of, InfoCard.rows_of(of).size()) <= InfoCard.BAG_MAX_H, "%s: and fits" % r.id)
		var other: ItemStack = ItemStack.new(StringName(String(r.output).replace("t2", "t1") + "_ice"), 1, 0)
		if Gear.is_armor(r.output):
			p.inventory.wear(other)
		else:
			p.inventory.slots[1] = other
			p.inventory.select(1)
		for left: int in [20, 0] as Array[int]:
			has.durability = left
			of = InfoCard.of_gear(has, p.inventory, p)
			check(of.says(NamesKo.talent_of(has)) and of.says(NamesKo.talent_does(r.rune, true)), "%s beside another, %d left: said" % [r.id, left])
			check(InfoCard.height_of(of, InfoCard.rows_of(of).size()) <= InfoCard.BAG_MAX_H, "%s beside another, %d left: and fits" % [r.id, left])


## A guest's own machine shows him the rows that are open to him; the host asks everything again: the anvil, the row, his class, the talent, the piece and the price.
func _check_host() -> void:
	var world: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	world.auto_generate = false
	world.free_camera = false
	add_node(world)
	world.generate(Config.DEFAULT_SEED)
	var s: NetSession = NetSession.new()
	add_node(s)
	s.world = world
	s.options = CliOptions.new()
	s.role = NetSession.Role.HOST
	var host: SessionHost = SessionHostScript.new(s)
	s.host = host
	var m: NetMember = s.add_member(2, 7, "archer", Arena.spawn_feet(Vector2i(60, 52)), RigData.Dir.NORTH)
	m.gate = InputGate.new()
	host._equip(m)
	var inv: Inventory = m.player.inventory
	inv.clear()
	inv.slots[0] = ItemStack.new(&"bow_t2", 1, 0, 40)
	inv.slots[1] = ItemStack.new(&"sword_t2", 1, 0)
	for id: StringName in Element.CRYSTALS + ([&"ingot_silver", &"bow_t2", &"sword_t2"] as Array[StringName]):
		inv.note_seen(id)
	inv.add(&"ingot_silver", 1)
	inv.add(&"crystal_ice", 2)
	var row: int = Crafting.index_of(&"talent_%d_bow_t2" % Talents.LEADER)
	m.player.talents.felled[HereticSim.HOUND] = Config.TALENT_ELITES
	check_eq(_ask_row(host, m, row), Crafting.WHY_NO_STATION, "no anvil")
	world.data.put_placeable(Rect2i(Vector2i(60, 50), Config.ANVIL_FOOTPRINT), WorldData.PLACEABLE_ANVIL)
	check_eq(_ask_row(host, m, Crafting.index_of(&"talent_%d_sword_t2" % Talents.LEADER)), Crafting.recipe(&"talent_%d_sword_t2" % Talents.LEADER).class_refusal(), "another class's weapon")
	check_eq(_ask_row(host, m, Crafting.index_of(&"talent_%d_armor_t2" % Talents.WIDE)), Crafting.WHY_LOCKED, "a talent that is not open to him")
	check_eq(_ask_row(host, m, Crafting.recipe_count() + 3), Crafting.WHY_BAD_RECIPE, "a row there is none of")
	m.player.talents.felled[HereticSim.HOUND] = Config.TALENT_ELITES - 1
	check_eq(_ask_row(host, m, row), Crafting.WHY_LOCKED, "one elite short of it")
	m.player.talents.felled[HereticSim.HOUND] = Config.TALENT_ELITES
	check(inv.slots[0].rune == Talents.NONE and inv.slots[1].rune == Talents.NONE and inv.count_of(&"ingot_silver") == 1 and inv.count_of(&"crystal_ice") == 2, "none of it took anything")
	check_eq(_ask_row(host, m, row), "", "the bow's own")
	check(inv.slots[0].rune == Talents.LEADER and inv.slots[0].durability == 40 and inv.count_of(&"ingot_silver") == 0 and inv.count_of(&"crystal_ice") == 0, "cut in, and paid for (rune %d)" % inv.slots[0].rune)
	check(m.inventory_dirty, "his bag is sent him")
	check_eq(_ask_row(host, m, row), Crafting.WHY_HAS_TALENT, "the same again")
	check_eq(_ask_row(host, m, Crafting.index_of(&"talent_%d_bow_t2" % Talents.FANGS)), Crafting.WHY_MISSING, "the other one, with nothing to pay it")
	inv.slots[0] = null
	inv.add(&"ingot_silver", 1)
	inv.add(&"crystal_ice", 2)
	check_eq(_ask_row(host, m, row), Crafting.WHY_MISSING, "no bow")
	inv.clear()
	inv.slots[0] = piece(&"bow_t2", Talents.FANGS, 40)
	inv.slots[7] = piece(&"bow_t2", Talents.NONE, 30)
	inv.add(&"ingot_silver", 1)
	inv.add(&"crystal_ice", 2)
	inv.select(5)
	check_eq(_ask_row(host, m, row), "", "two bows, neither in hand")
	check_eq([inv.slots[0].rune, inv.slots[7].rune], [Talents.FANGS, Talents.LEADER], "a guest's too: into the one without a talent, and none goes")


var _seq: int = 0


## Why the host refused member `m` row `n` ("": it did not).
func _ask_row(host: SessionHost, m: NetMember, n: int) -> String:
	for t: int in Config.NET_OP_INTERVAL_TICKS:
		m.refill_ops()
	_seq += 1
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(_seq, Vector2i.ZERO)
	f.op = NetProtocol.Op.CRAFT
	f.map = Config.MAP_SURFACE
	f.recipe = n
	m.ops_refused.clear()
	m.player.begin_tick()
	host.run_frame(m, f)
	return "" if m.ops_refused.is_empty() else str(m.ops_refused.keys()[0])


static func _shown(main: Main) -> Array[Crafting.Recipe]:
	return main.hud.crafting.recipes.filter(func(r: Crafting.Recipe) -> bool: return r.rune > 0)


func _check_game() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	await await_frames(4)
	var p: Player = main.player
	check(p.talents == main.talents and p.talents != null, "alone the rules are his")
	var d: WorldData = main.current_world().data
	var at: Vector2i = Aim.feet_cell(p.sim_position)
	var silver: StringName = Vow.silver(p.class_id())
	p.inventory.slots[p.inventory.selected] = ItemStack.new(silver, 1, 0)
	for id: StringName in [silver, &"ingot_silver", &"crystal_fire"] as Array[StringName]:
		p.inventory.note_seen(id)
	p.inventory.add(&"ingot_silver", 1)
	p.inventory.add(&"crystal_fire", 1)
	p.inventory.add(&"crystal_earth", 1)
	var station: Crafting.StationAt = Crafting.StationAt.new()
	station.kind = Crafting.ANVIL
	station.rect = Rect2i(at + Vector2i.RIGHT, Vector2i.ONE)
	station.map = d.map_id
	for n: int in Config.TALENT_ELITES:
		main.open_crafting(station)
		check_eq(_shown(main).size(), 0, "%d felled: no row" % n)
		main.close_crafting()
		main.talents.count(HereticSim.HOUND)
		main._watch_talents()
		check(main.hud.notes_or_will(NamesKo.talent_count(HereticSim.HOUND, n + 1)), "the %d. is said" % (n + 1))
	check_eq(main.talents.fresh, [HereticSim.HOUND] as Array[StringName], "its rows are to be shown him")
	for under: bool in [true, false]:  # the row under a line, and alone as the line
		var row: String = NamesKo.talent_count(HereticSim.ROOT, 1)
		main.hud.show_next_step("line" if under else row, "", row if under else "")
		main.talents.felled[HereticSim.BLOATED] = 0
		main.talents.count(HereticSim.BLOATED)
		main._watch_talents()
		check(main.hud.notes_or_will("정예 부푼 자 1/3") and not main.hud.notes_or_will(NamesKo.talent_count(HereticSim.BLOATED, 1)), "the row says what for (%s): the note is the count alone" % under)
		main.hud._note_texts.clear()
		main.hud._note_until.clear()
	main.hud.show_next_step("")
	main.talents.felled.erase(HereticSim.BLOATED)
	main.open_crafting(station)
	var now: Array[Crafting.Recipe] = _shown(main)
	check_eq(now.map(func(r: Crafting.Recipe) -> int: return r.rune), [Talents.FANGS, Talents.LEADER], "three: both of the hound's, for his weapon")
	check_eq(main.hud.crafting.selected_recipe().rune, 0, "none of them is the row it opens on")
	main.craft_row(main.hud.crafting.recipes.find(now[1]))
	check_eq(p.inventory.selected_stack().rune, Talents.LEADER, "a press cuts it in")
	check(p.inventory.count_of(&"ingot_silver") == 0 and p.inventory.count_of(&"crystal_fire") == 0 and main.hud.crafting.hammer == null, "and takes its price")
	check_eq(_shown(main).size(), 2, "the rows stay: the other is there to be had")
	main.close_crafting()
	# each kind's two stand under the row that makes their piece, wherever that is, and are in view there for the weapon
	for kind: StringName in Talents.KINDS:
		main.talents.felled[kind] = Config.TALENT_ELITES
	for id: StringName in [&"armor_t2", &"hat_t2", &"ingot_silver", &"ingot_iron", &"ingot_copper", &"planks", &"leather", &"hide", &"crystal_fire"] as Array[StringName]:
		p.inventory.note_seen(id)
	p.inventory.wear(ItemStack.new(&"armor_t2", 1, 0))
	p.inventory.wear(ItemStack.new(&"hat_t2", 1, 0))
	main.open_crafting(station)
	for i: int in 3:
		var of: StringName = [silver, &"armor_t2", &"hat_t2"][i]
		var list: Array[Crafting.Recipe] = main.hud.crafting.recipes
		var made_at: int = list.find(Crafting.recipe(of))
		if check(made_at >= 0 and made_at + 2 < list.size(), "setup: the row that makes %s (%d of %d)" % [of, made_at, list.size()]):
			check_eq([list[made_at + 1].id, list[made_at + 2].id], [StringName("talent_%d_%s" % [2 * i + 1, of]), StringName("talent_%d_%s" % [2 * i + 2, of])], "its two under it")
	check(main.hud.crafting.in_view(main.hud.crafting.recipes.find(_row(Talents.LEADER, silver))), "the weapon's are in view as the window opens")
	main.close_crafting()
	_check_new_rows(main, station)
	main.open_crafting(station)
	check_eq(_shown(main).size(), 6, "six, each once")
	main.hud.crafting.refresh()
	check_eq(_shown(main).size(), 6, "and looked at again as well")
	main.close_crafting()
	for part: int in p.inventory.worn.size():
		p.inventory.worn[part] = null
	# what he swings with goes to the blow (Main._attack), in a session too
	main.ensure_combat(Config.MAP_SURFACE)
	var arena: Arena = main.arenas[Config.MAP_SURFACE]
	p.gear_on = true
	p.action_slot = p.inventory.selected
	p.action_aim = Combat.aim_code(Vector2.RIGHT)
	for role: NetSession.Role in [NetSession.Role.HOST, main.net.role] as Array[NetSession.Role]:
		var was: NetSession.Role = main.net.role
		main.net.role = role
		main._watch_talents()
		var struck: HereticSim = arena.spawn_heretic(p.sim_position + Vector2(14, 0), HereticSim.HOUND)
		var by: HereticSim = arena.spawn_heretic(p.sim_position + Vector2(-26, 0), HereticSim.HOUND)  # behind him
		struck.hp = 1
		by.hp = by.max_hp()
		main._attack(p, silver)
		check(not struck.alive() and by.alive(), "setup: one falls, the other stands (%d, %d)" % [struck.hp, by.hp])
		check(by.cowed and p.talents == main.talents, "a swing of his own silver sword (%s)" % ("a session's" if role == NetSession.Role.HOST else "alone"))
		var had: int = p.inventory.selected_stack().rune
		p.inventory.selected_stack().rune = Talents.FANGS
		main.talents.slip()
		main._watch_talents()
		check(p.talent_light.hand > 0 and HereticKindsView.watched == p, "after a slip the light is before his own hand")
		p.inventory.selected_stack().rune = had
		main.talents.slipped = 0
		for h: HereticSim in [struck, by] as Array[HereticSim]:
			arena.heretics.erase(h)
		main.net.role = was
	main._watch_talents()
	# the hat's own: the elite handed to the marks, a star on its tile while it is under the ground
	var far: HereticSim = arena.spawn_heretic(p.sim_position + Vector2(100, 0), HereticSim.ROOT, true)
	p.inventory.wear(piece(&"hat_t2", Talents.HIDDEN))
	main._watch_talents()
	check(main.hud.shot_marks.elites == ([far] as Array[HereticSim]) and main.current_world().dust_view.marked.is_empty(), "the HUD is told of it, no star on it")
	far.sink_in = 30
	main._watch_talents()
	check_eq(main.current_world().dust_view.marked, [Aim.feet_cell(far.pos)] as Array[Vector2i], "under the ground: a star on its tile")
	arena.heretics.erase(far)
	main._watch_talents()
	check(main.current_world().dust_view.marked.is_empty() and main.hud.shot_marks.elites.is_empty(), "none left: neither")
	main.get_parent().remove_child(main)
	main.free()


## A game that is in a session: the host's word that an elite fell goes to his character's number, with its note, and the anvil shows him the rows as alone.
func _check_room() -> void:
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--host=%d" % PORT, "--no-save", "--test-no-spawns", "--test-no-creatures"]))
	add_node(main)
	for i: int in 600:
		if main.net.role == NetSession.Role.HOST and main.player != null and main.net.active:
			break
		await await_frames(1)
	await await_frames(4)
	if check(main.net.role == NetSession.Role.HOST and main.player != null, "setup: a room"):
		var p: Player = main.player
		p.inventory.slots[p.inventory.selected] = ItemStack.new(Vow.silver(p.class_id()), 1, 0)
		p.inventory.note_seen(Vow.silver(p.class_id()))
		for n: int in Config.TALENT_ELITES:
			main.net.elite_counted.emit(HereticSim.HOUND)
			main._watch_talents()
			var felled: int = main.talents.felled.get(HereticSim.HOUND, 0)
			check(felled == n + 1 and main.hud.notes_or_will(NamesKo.talent_count(HereticSim.HOUND, n + 1)), "%d told: counted, and said" % (n + 1))
		check(p.talents == main.talents, "what he has open is what the host asks")
		var at: Vector2i = Aim.feet_cell(p.sim_position)
		var station: Crafting.StationAt = Crafting.StationAt.new()
		station.kind = Crafting.ANVIL
		station.rect = Rect2i(at + Vector2i(0, -2), Config.ANVIL_FOOTPRINT)
		main.open_crafting(station)
		check_eq(_shown(main).map(func(r: Crafting.Recipe) -> int: return r.rune), [Talents.FANGS, Talents.LEADER], "at the anvil: the hound's two")
		main.close_crafting()
	main.get_parent().remove_child(main)
	main.free()


## What may be made lies far down the list: it rolls there as ever, but the first time after talents opened their rows are in view, not framed.
func _check_new_rows(main: Main, station: Crafting.StationAt) -> void:
	var panel: CraftingPanel = main.hud.crafting
	var p: Player = main.player
	p.inventory.add(&"ore_silver", 1)
	for id: StringName in [&"sword_t1", &"bow_t1", &"holy_light_t1", &"pickaxe_t1", &"sickle_t1"] as Array[StringName]:  # their repairs stand over it all
		p.inventory.add(id, 1)
		for s: ItemStack in p.inventory.slots:
			if s != null and s.id == id:
				s.durability = 1
	main.open_crafting(station)
	var hat: int = panel.recipes.find(_row(Talents.SPITS, &"hat_t2"))
	check(panel.selected_recipe().id == &"ingot_silver" and panel.recipes.size() > panel.fit() and not panel.in_view(hat + 1), "setup: on the ingot, the hat's two out of view (%s, %d of %d, %d from %d on)" % [
		panel.selected_recipe().id, hat, panel.recipes.size(), panel.fit(), panel.first])
	main.close_crafting()
	main.talents.fresh = [HereticSim.ROOT] as Array[StringName]
	main.open_crafting(station)
	check(panel.in_view(hat - 1) and panel.in_view(hat) and panel.in_view(hat + 1), "newly open: both and the hat's own row in view")
	check(panel.in_view(panel.selected) and panel.selected_recipe().rune == 0, "none of them framed, the framed one in view (%s)" % panel.selected_recipe().id)
	check(main.talents.fresh.is_empty(), "shown")
	main.close_crafting()
	main.open_crafting(station)
	check(panel.selected_recipe().id == &"ingot_silver" and not panel.in_view(hat + 1), "the next time as ever")
	main.close_crafting()
	# the weapon's, far over the framed one: the frame comes along
	main.open_crafting(station)
	var own: int = panel.recipes.find(_row(Talents.FANGS, Vow.silver(p.class_id())))
	panel.selected = panel.recipes.size() - 1
	panel._keep_in_view()
	check(not panel.in_view(own - 1), "setup: rolled past the weapon (%d, %d in view)" % [own, panel.fit()])
	main.talents.fresh = [HereticSim.HOUND] as Array[StringName]
	panel._show_new()
	check(panel.in_view(own - 1) and panel.in_view(own + 1) and panel.in_view(panel.selected) and panel.selected_recipe().rune == 0, "the frame is where they are (%d)" % panel.selected)
	main.close_crafting()
	for i: int in p.inventory.size():
		if p.inventory.slots[i] != null and p.inventory.slots[i].id == &"ore_silver":
			p.inventory.remove(i, 1)


## Saved and opened again: the elites he felled and what is in his sword.
func _check_kept_in_a_file() -> void:
	var dir: String = OS.get_temp_dir().path_join("evensong_test_talents_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(dir)
	for visit: int in 2:
		var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
		main.save_flags = CliOptions.parse(PackedStringArray(["--save-dir=" + dir, "--world=Marks", "--character=Marks", "--class=paladin", "--test-no-spawns"]))
		add_node(main)
		main.set_physics_process(false)
		await await_frames(1)
		var hand: int = main.player.inventory.selected
		if visit == 0:
			main.talents.count(HereticSim.BLOATED)
			main.talents.count(HereticSim.BLOATED)
			main.player.inventory.slots[hand] = piece(&"sword_t2", Talents.LEADER)
			check(main.save_now("test"), "saved")
		else:
			check_eq([main.talents.felled.get(HereticSim.BLOATED, 0), main.player.inventory.slots[hand].rune], [2, Talents.LEADER], "opened again: both as they were")
			check(main.talents.news.is_empty(), "and nothing of it is news")
		main.get_parent().remove_child(main)
		main.free()
	SaveWorldTest._remove_dir(dir)
