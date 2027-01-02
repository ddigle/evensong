extends SceneTree
## A newcomer's first days, and all he is told in them: see Watch (docs/design/life-first.md, "첫 엿새에 막히는 곳").
##   <godot> --headless --fixed-fps 60 --log-file /dev/null --path . --script res://tools/days_bot.gd -- --days-who=cares --days=6 --world=<own>
##       --no-save --bot=wait:1 --class=paladin --seed=1
## --days-who: "line" does only what the next step's line says, then the dungeon for ever; "row" what the row under it says too; "cares" asks each
## villager each morning, does what they ask for, lights the pilgrim's lamps, is home for the dusk and by night lights again what somebody put out (Snuffer;
## he goes to the lamps, never after him). --days=<n>: six take 15 to 40 minutes. --days-nights=home: he stays by the altar all night, where the others go down
## once: alone the surface stands still meanwhile, and what happens there by night is not seen. =behind: that, and he lights only what is too far from him
## who puts them out for him to turn round (Snuffer.NOTICES_PX, and a tile).
## --days-raise=<d>: he cannot win the leader's fight, so on the evening of day d the leader is dead and the altar goes up by the game's own craft
## (Probe.raise); the days after it are the second week's. --days-raise2=<d>: and the corrupted saint on the evening of day d.
## --days-mends: he minds his things as a person does (Newcomer._things): mends at the anvil before he goes down what is half worn, comes up with a
## broken weapon, wears the iron coat and hat, and picks up the silver an elite drops. Without it he never mends: his first iron weapon breaks on the first or
## second day and the wear and the silver in his log mean nothing. --days-hand=<0..1>: how often he sees a blow coming and how much he cares (PlayerBot.minds,
## cares; 0.5 unless said, who gets out of half of what he could; 1 is the ordinary hand of fight_bot.gd, and the novice of docs/design/balance.md is 0).
## --days-leader: he does fight the leader, with the hands that do so in boss2_bot.gd (BossPlayer): once he has seen the room, holds an iron weapon and is whole
## he goes in, as often as he is down there and that is so. With him dead the altar goes up by the game's own craft as soon as he is home (Probe.raise): what the bench for
## it costs him is not in it. Take --days-mends with it, or his first iron weapon breaks on the way.
## --days-second: once the altar stands at the first tier his trips go to the second dungeon, as the line says, and not to the first; where its way down is he knows. He looks
## round, fights what comes, digs the silver he has seen (the iron pickaxe is the merchant's, but for a miner) and is up again with enough of it for his weapon, then the coat,
## then the hat. His first crystal goes into a magic circle, two of one kind into his weapon. In all three he fights the saint as he did the leader (with --days-leader),
## and the altar is raised. The hare he sees down there he strokes and leads up (LostHare), and he lights the day's lantern and takes its load (DayFind).
## --days-brew: once the game has told him of the alchemy table (the row under the line, or the word after the first harvest) he makes one, brews his potions there while he has
## herbs for them and keeps those herbs; what is short he buys as before. Without it he only ever buys.
## --days-talents: once the row tells him of a talent he can cut into his silver (Main.talent_to_cut) he does, the first that is open. Without it that word stands in the row for
## days, and what comes after it there (the count of the bell tower's shares) is hardly seen. Take --days-mends with it.
## --days-no-silver: none of that, he looks round and fights what comes (the table of 2027-01-01).
## What he cannot do: the leader (but for --days-leader), the second dungeon (but for --days-second), silver and enchanting, bringing the hare home, picking the mushroom ring. So the time he spends
## down there says nothing of how full a day is, and what of those is not in his log may still be in the game.
## At each dawn: what the day cost him in gear and how long he fought (purse_log.gd), and what the time went on and how the night of him who puts out the
## lamps ended (night_log.gd), and what there was to see and whether it was in the picture (sight_log.gd). --days-snuffer=off: that one never comes; the rest of the world is the same, to set such a night beside.
const Day1 = preload("res://tools/day1_bot.gd")
const Soak = preload("res://tools/soak.gd")
const PlayerBot = preload("res://tools/player_bot.gd")
const BossBot = preload("res://tools/boss2_bot.gd")
const PurseLog = preload("res://tools/purse_log.gd")
const NightLog = preload("res://tools/night_log.gd")
const SightLog = preload("res://tools/sight_log.gd")

var who: String = "line"
var days: int = 6
var seed_said: int = 0
var leads: bool = false
var second: bool = false
var silver: bool = true
var brews: bool = false
var cuts: bool = false
var raise_on: int = 0
var raise2_on: int = 0
var mends: bool = false
var hand_is: float = 0.5
var snuffer_off: bool = false
var nights: String = ""  # "home", "behind": see above


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		match arg.get_slice("=", 0):
			"--days-who":
				who = arg.get_slice("=", 1)
			"--days":
				days = arg.get_slice("=", 1).to_int()
			"--days-raise":
				raise_on = arg.get_slice("=", 1).to_int()
			"--days-raise2":
				raise2_on = arg.get_slice("=", 1).to_int()
			"--days-mends":
				mends = true
			"--days-leader":
				leads = true
			"--days-second":
				second = true
			"--days-no-silver":
				silver = false
			"--days-brew":
				brews = true
			"--days-talents":
				cuts = true
			"--days-nights":
				nights = arg.get_slice("=", 1)
			"--days-snuffer":
				snuffer_off = arg.get_slice("=", 1) == "off"
			"--days-hand":
				hand_is = clampf(arg.get_slice("=", 1).to_float(), 0.0, 1.0)
			"--seed":
				seed_said = arg.get_slice("=", 1).to_int()
	change_scene_to_file("res://scenes/main.tscn")
	var w: Watch = Watch.new()
	var p: Probe = Probe.new()
	p.tree = self
	p.watch = w
	w.probe = p
	root.add_child.call_deferred(p)
	root.add_child.call_deferred(w)


class Probe:
	extends Node
	var tree: SceneTree
	var watch: Watch
	var day: Newcomer = null
	const RAISE_FROM: int = 31000  # the end of the afternoon: the dawn after it is the first with new neighbours

	## The leader dead and the altar a step higher, as the relic bench does it (Crafting.craft, Main._altar_raised), the relic out of no bag of his.
	func raise(m: Main) -> void:
		var second: bool = m.world_progress().altar_tier > 0
		var under: int = Config.MAP_DUNGEON2 if second else Config.MAP_DUNGEON
		if second:
			m.world_progress().defeat_boss2()
		else:
			m.world_progress().defeat_boss()
		if m.ensure_combat(under) and m.arenas[under].boss != null:
			m.arenas[under].boss.sim.hp = 0
			m.arenas[under].boss.sim.state = BossSim.State.DEAD
		var bag: Inventory = Inventory.new()
		bag.add(Config.SAINT_RELIC if second else Config.BOSS_RELIC, 1)
		var up: Crafting.Recipe = Crafting.recipe(Config.ALTAR_UPGRADE2 if second else Config.ALTAR_UPGRADE)
		var o: Crafting.Outcome = Crafting.craft(up, m.player.class_id(), bag, m.world_progress(), m.world.data)
		if o.ok():
			m._altar_raised(up, o)
		watch.say("raised", "ok=%s %s tier=%d" % [o.ok(), o.why, m.world_progress().altar_tier])

	func _ready() -> void:
		process_physics_priority = -1000

	func _physics_process(_delta: float) -> void:
		var t: Object = tree
		if day == null:
			var m: Main = tree.current_scene as Main
			if m == null or m.player == null or m.bot == null or m.hud == null:
				return
			var s: int = t.get("seed_said")
			day = Newcomer.new(m, "surface", s)
			day.to = "end"
			day.goes_back = false
			day.hand = "ordinary"
			var w: String = t.get("who")
			day.cares = w == "cares"
			day.follows = w == "row"
			day.mends = t.get("mends")
			day.leads = t.get("leads")
			day.second = t.get("second")
			day.silver = t.get("silver")
			day.brews = t.get("brews")
			day.cuts = t.get("cuts")
			day.watch = watch
			day.hand_is = t.get("hand_is")
			day.nights = t.get("nights")
			watch.main = m
			return
		if day.over:
			return
		var ground: Arena = watch.main.arenas.get(Config.MAP_SURFACE, null)
		if t.get("snuffer_off") and ground != null and ground.snuffer != null and ground.snuffer._day != 0 and ground.snuffer.him == null:
			ground.snuffer._over()  # called at dusk, he sets out half a minute into the night
		var p: WorldProgress = watch.main.world_progress()
		var on: int = t.get("raise_on" if p.altar_tier == 0 else "raise2_on")
		if on > 0 and p.altar_tier < Config.ALTAR_TIER_MAX and (p.day > on or p.day == on and watch.main.day_clock.ticks >= RAISE_FROM \
				and watch.main.current_map == Config.MAP_SURFACE and day.fighter == null):
			raise(watch.main)
		if day.leads and (p.boss_defeated and p.altar_tier == 0 or p.boss2_defeated and p.altar_tier == 1) and watch.main.current_map == Config.MAP_SURFACE and day.fighter == null:
			raise(watch.main)
		day.follow()
		var n: int = t.get("days")
		if watch.ticks >= n * DayClock.cycle():
			day.finish("end")
			watch.say("end", "")
			watch.purse.close(watch.main)
			tree.quit(0)


class Newcomer:
	extends Day1.Day
	var cares: bool = false
	var follows: bool = false  # the line and the row under it, and nothing else
	var mends: bool = false
	var leads: bool = false
	var second: bool = false
	var silver: bool = true
	var brews: bool = false
	var cuts: bool = false
	var watch: Watch
	var hand_is: float = 0.5
	var nights: String = ""
	var _lamps_day: int = -1
	var _read_at: int = -1  # the map he last read the line on
	var _talked: Dictionary[String, int] = {}
	var _lamps_made: int = 0

	func _fights() -> bool:
		var had: PlayerBot = fighter
		var in_his_room: bool = _at_leader()  # before the plain hand's first step, which may be back out of the door
		var on: bool = super()
		if fighter != null and not fighter is BossBot.BossPlayer and (in_his_room or _at_leader()):
			_hand_at_him = BossBot.BossPlayer.new(main, main.arenas[main.current_map], main.player, hand, "", ticks)
			_hand_at_him.name_blows()  # those of the tries before are told
			fighter = _hand_at_him
			fighter.react = REACT
		if leads:
			_tell_of_leader()
		if fighter != null and fighter != had:
			fighter.minds = hand_is
			fighter.cares = hand_is
		return on

	# --- the leader (--days-leader)

	const WHOLE: float = 0.9  # of his health, or he does not go in
	var _tries_at_him: int = 0
	var _hand_at_him: BossBot.BossPlayer = null
	var _kept_from_him: String = ""
	var _in_since: int = -1

	func _foe_near() -> bool:
		return super() or _at_leader()

	## In his room, he alive.
	func _at_leader() -> bool:
		var f: BossFight = main.boss_fight() if leads and (main.current_map == Config.MAP_DUNGEON or _for_the_saint()) else null
		return f != null and f.sim != null and f.sim.alive() and f.room != null and main.player.vitals.alive() and f.room.holds(main.player.sim_position)

	func _tell_of_leader() -> void:
		var f: BossFight = main.boss_fight() if main.current_map == Config.MAP_DUNGEON or _for_the_saint() else null
		if _hand_at_him != null:
			_hand_at_him.name_blows()
		if _in_since < 0 and _at_leader() and f.sim.awake():
			_in_since = ticks
			_tries_at_him += 1
			watch.say("leader", "try %d begins: hp=%d potions=%d weapon=%s coat=%s" % [_tries_at_him, main.player.vitals.hp, main.player.inventory.count_of(&"potion_healing"),
				main.player.inventory.selected_stack().id if main.player.inventory.selected_stack() != null else &"none", main.player.inventory.armor != null])
		elif _in_since >= 0 and (f == null or not f.sim.awake()):
			var by: PackedStringArray = []
			for what: String in _hand_at_him.blows if _hand_at_him != null else {} as Dictionary[String, Vector2i]:
				by.append("%s %d/%d" % [what, _hand_at_him.blows[what].x, _hand_at_him.blows[what].y])
			watch.say("leader", "try %d over: %s after %.0f s, %d%% of him left, blows/hp: %s, the last: %s" % [_tries_at_him, "won" if (main.world_progress().boss2_defeated if main.current_map == Config.MAP_DUNGEON2 else main.world_progress().boss_defeated) else "lost",
				(ticks - _in_since) / 60.0, _left_of_him, ", ".join(by), _hand_at_him.last_blow if _hand_at_him != null else ""])
			_in_since = -1
		if _in_since >= 0:
			@warning_ignore("integer_division")
			_left_of_him = f.sim.hp * 100 / f.sim.hp_max

	var _left_of_him: int = 100

	## Down in the second dungeon, all in silver, the saint alive.
	func _for_the_saint() -> bool:
		return second and silver and main.current_map == Config.MAP_DUNGEON2 and not main.world_progress().boss2_defeated and _next_silver().is_empty()

	## Into his room, when there is nothing against it.
	func _to_leader() -> String:
		var f: BossFight = main.boss_fight() if leads and (_for_the_saint() or main.current_map == Config.MAP_DUNGEON and not main.world_progress().boss_defeated) else null
		if f == null or f.sim == null or f.room == null or not f.sim.alive():
			return ""
		if _slot(StringName("%s_t1" % Combat.class_weapon(main.player.class_id()))) == 0:
			return _not_to_him("no iron weapon")
		if main.player.vitals.hp < Config.PLAYER_HP_MAX * WHOLE:
			return _not_to_him("not whole")
		var near: Dictionary[Vector2i, int] = reachable(Soak.SEARCH_MAX)
		var best: Vector2i = Vector2i(-1, -1)
		for c: Vector2i in near:
			if f.room.holds(Arena.spawn_feet(c)) and _saw(c) and (best.x < 0 or near[c] < near[best]):
				best = c
		if best.x < 0:
			return _not_to_him("has not seen his room")
		_kept_from_him = ""
		act = "to the leader"
		return "walkpath:%d,%d,3000" % [best.x, best.y]

	func _not_to_him(why: String) -> String:
		if why != _kept_from_him:
			_kept_from_him = why
			watch.say("leader", "does not go in: %s (hp=%d)" % [why, main.player.vitals.hp])
		return ""

	func _decide() -> String:
		_aims = Vector2i(-1, -1)
		if not main.player.vitals.alive() or main.player.vitals.hp <= DRINK_BELOW and _slot(&"potion_healing") > 0:
			return super()
		var out: String = _out_of_corner()
		if not out.is_empty():
			return out
		out = _follow() if follows else ""
		if out.is_empty() and (follows or cares):
			out = _field()
		if not out.is_empty():
			return out
		out = _back_for_it()
		if not out.is_empty():
			return out
		if mends:
			out = _on_the_way()
			if not out.is_empty():
				return out
		if cares and main.current_map == Config.MAP_SURFACE and main.player.inventory.free_slots() <= 2 and _clock() < Config.DAY_TICKS and _once("sells", 6):
			out = _sells()
			if not out.is_empty():
				return out
		if brews:
			out = _brew()
			if not out.is_empty():
				return out
		if cares:
			out = _village()
			if not out.is_empty():
				return out
		var late: bool = main.current_map != Config.MAP_SURFACE or _clock() > Config.DAY_TICKS - 1800
		if step_id == "herbs" and not late and ticks - step_from > HERBS_FOR:  # none to be found: the potions still, of which the line speaks only after the herbs
			var short: int = Main.LEADER_POTIONS - main.player.inventory.count_of(&"potion_healing")
			out = _buy(&"potion_healing", short) if short > 0 and main.world_shop() != null and main.world_shop().left_of(&"potion_healing") > 0 else ""
			if not out.is_empty():
				return out
			late = true
		if step_id in ["leader", ""] or step_id in ["herbs", "potions"] and late:
			return _trips() if cares else _go_down()
		out = super()
		if out.is_empty():
			return _go_down() if step_id != "weapon" else ""
		return out

	## A blow or the beast he runs after can take him into the open part of a tile a house fills in part (Movement, BLOCK_FINE), where walkpath
	## makes for the tile's own middle and never gets there: he walks straight out to the nearest tile that is free, whichever way of the eight has one.
	func _out_of_corner() -> String:
		var d: WorldData = data()
		if standable(d, feet_cell()):
			return ""
		act = "out of a corner"
		var best: String = ""
		var least: int = 60
		for i: int in 9:
			@warning_ignore("integer_division")
			var way: Vector2i = Vector2i(i % 3 - 1, i / 3 - 1)
			var at: Vector2 = main.player.sim_position
			for n: int in range(1, least) if way != Vector2i.ZERO else [] as Array:
				at = Movement.step(d, at, way, 1.0 / Config.NET_TICK_RATE)
				if standable(d, Aim.feet_cell(at)):
					least = n
					best = "move:%d,%d,%d" % [way.x, way.y, n + 3]
					break
		return best if not best.is_empty() else "move:%d,%d,20" % [rng.randi_range(-1, 1), rng.randi_range(-1, 1)]

	# --- the alchemy table (--days-brew)

	var _told_of_table: bool = false

	## The line, its row, and what that says by turns with it.
	func _said() -> PackedStringArray:
		return main.hud.next_step + PackedStringArray([main.hud.next_hint, main.hud.next_hint_other])

	func _brew() -> String:
		if not _told_of_table and (Array(_said()).any(_of_brewing) or watch.had.has("note" + NamesKo.field_done(false))):
			_told_of_table = true
			watch.say("told-table", " / ".join(_said()))
		if not _told_of_table or main.current_map != Config.MAP_SURFACE or _clock() >= Config.DAY_TICKS:
			return ""
		var inv: Inventory = main.player.inventory
		var at: PackedByteArray = data().layers[WorldData.Layer.PLACEABLE]
		if not at.has(WorldData.PLACEABLE_ALCHEMY):
			if inv.count_of(&"alchemy_table") > 0:
				return _put(&"alchemy_table", WorldData.PLACEABLE_ALCHEMY)
			if not at.has(WorldData.PLACEABLE_WORKBENCH) or not _once("table", 30):
				return ""
			for ing: Crafting.Ingredient in Crafting.recipe(&"alchemy_table").inputs:
				var short: int = ing.count - Crafting.have_input(inv, ing)
				if short > 0:
					return _errand(ing.item, short)
			return _at_station(WorldData.PLACEABLE_WORKBENCH, [&"alchemy_table"] as Array[StringName])
		for potion: StringName in Crafting.HERB_OF:  # another that is named there: one
			if potion != &"potion_healing" and inv.count_of(potion) == 0 and inv.count_of(Crafting.HERB_OF[potion]) >= Config.POTION_HERBS \
					and _said().has(Main.brew_row(potion, true, false)) and _once("brews %s" % potion, 4):
				return _at_station(WorldData.PLACEABLE_ALCHEMY, _times(_brewed(potion), 1))
		@warning_ignore("integer_division")
		var n: int = mini(Main.LEADER_POTIONS - inv.count_of(&"potion_healing"), inv.count_of(BREWS[&"potion_healing"]) / Config.POTION_HERBS)
		return _at_station(WorldData.PLACEABLE_ALCHEMY, _times(_brewed(&"potion_healing"), n)) if n > 0 and _once("brews", 8) else ""

	## A herbalist's herbs are all fine, and so is what he brews of them (PlayerBot.grade_of).
	func _brewed(potion: StringName) -> StringName:
		return StringName("%s_%s" % [potion, ItemDB.GRADE_NAMES[ItemDB.Grade.FINE if main.player.class_id() == Potions.HERB_CLASS else ItemDB.Grade.COMMON]])

	# --- his things (--days-mends)

	const ORE_OF: Dictionary[StringName, StringName] = {&"ingot_iron": &"ore_iron", &"ingot_copper": &"ore_copper", &"ingot_silver": &"ore_silver"}
	const CLOTHES: Array[StringName] = [&"armor_t1", &"hat_t1"]
	const FELL_WAY: int = 20  # so many steps he goes for what lies there
	const MEND_TRIES: int = 6  # a day, each piece: the ore, the money for it and the anvil are a walk each
	var _fell_tries: Dictionary[int, int] = {}

	func _go_down() -> String:
		var out: String = _things() if mends and main.current_map == Config.MAP_SURFACE else ""
		if out.is_empty() and second and main.current_map == Config.MAP_SURFACE and main._bag_map != Config.MAP_DUNGEON and data().entrance2_open():
			out = _down_to_second()
		return out if not out.is_empty() else super()

	func _down_to_second() -> String:
		var way: Rect2i = SurfaceGen.entrance2_rect(data())
		var cells: Array[Vector2i] = []
		for i: int in way.get_area():
			@warning_ignore("integer_division")
			cells.append(way.position + Vector2i(i % way.size.x, i / way.size.x))
		var plan: Array[Array] = approaches(cells, 1, reachable(Soak.SEARCH_MAX))
		if plan.is_empty():
			return ""
		act = "to the second"
		return "%s;pick;wait:90" % _walk(plan[0], 3000)

	## Wherever he is: what fell from an elite, the clothes in his bag, and up again with a broken weapon while there is iron to mend it with.
	func _on_the_way() -> String:
		var near: Dictionary[Vector2i, int] = reachable()
		var d: WorldData = data()
		var small: String = _hares() if second and silver and d.map_id != Config.MAP_SURFACE else ""
		if not small.is_empty():
			return small
		for id: int in d.drops:
			var fell: WorldData.Drop = d.drops[id]
			if not (fell.item == ItemDB.MONEY or Element.CRYSTALS.has(fell.item) or ORE_OF.values().has(fell.item) or second and silver and d.map_id == Config.MAP_DUNGEON2 and LOAD.has(fell.item)) \
					or not _saw(fell.cell()) \
					or _fell_tries.get(id, 0) >= 3:
				continue
			var to: Array[Array] = approaches([fell.cell()] as Array[Vector2i], 1, near)
			if to.is_empty() or _far(to[0], near) > FELL_WAY:
				continue
			_fell_tries[id] = _fell_tries.get(id, 0) + 1
			act = "takes what fell"
			return "%s;pick;wait:6" % _walk(to[0])
		var inv: Inventory = main.player.inventory
		for id: StringName in CLOTHES:
			if inv.piece(Gear.part_of(id)) == null and inv.count_of(id) > 0 and _once("wears %s" % id, 3):
				act = "puts it on"
				return "%suse:2;wait:10" % _hand(id)
		for id: StringName in SILVER_CLOTHES:
			if inv.count_of(id) > 0 and (inv.piece(Gear.part_of(id)) == null or Gear.tier(inv.piece(Gear.part_of(id)).id) < Gear.tier(id)) and _once("wears %s" % id, 3):
				act = "puts it on"
				return "%suse:2;wait:10" % _hand(id)
		if main.current_map != Config.MAP_SURFACE:
			if second and main.world_progress().boss2_defeated and main.world_progress().altar_tier < Config.ALTAR_TIER_MAX and _once("up, the saint is dead", 3):
				return _up()
			var next: StringName = _next_silver()
			if not next.is_empty() and _silver_short(next) <= 0 and _once("up with silver for %s" % next):
				_back_down = true
				return _up()
			var weapon: ItemStack = _his_iron()
			if weapon != null and weapon.broken() and _talked.get(_mend_key(weapon), 0) < MEND_TRIES and _has_or_gets(_mend_row(weapon)):
				return _up()
		return ""

	## Before he goes down: what is half worn (Gear.REPAIR_WORTH_PCT, what the anvil's prompt counts) is mended, and he earns the iron for it if he must; the coat
	## and the hat only when he has the money over.
	func _things() -> String:
		var inv: Inventory = main.player.inventory
		var his: Array[ItemStack] = Gear.wearing(inv)
		if _his_iron() != null:
			his.push_front(_his_iron())
		for s: ItemStack in his:
			if s.worn() and s.durability * 100 <= s.max_durability() * Gear.REPAIR_WORTH_PCT and _once(_mend_key(s).get_slice(" ", 1), MEND_TRIES):
				var out: String = _anvil(_mend_row(s), true)
				if not out.is_empty():
					return out
		if _his_iron() == null:
			return ""
		var out_of_silver: String = _circle()
		out_of_silver = out_of_silver if not out_of_silver.is_empty() else _makes_silver()
		out_of_silver = out_of_silver if not out_of_silver.is_empty() else _cuts_talent()
		if not out_of_silver.is_empty():
			return out_of_silver
		for id: StringName in CLOTHES:
			if inv.piece(Gear.part_of(id)) != null or inv.count_of(id) > 0 or not _once("gets-%s" % id, MEND_TRIES):
				continue
			var out: String = _anvil(Crafting.recipe(id), false)
			if out.is_empty() and Shop.offer_of(id) != null and _left(id) > 0 and Shop.price_of(id) <= Shop.money_in(inv):
				out = _buy(id, 1)
			if not out.is_empty():
				return out
		return ""

	# --- what is down there besides (--days-second)

	const LOAD: Array[StringName] = [&"potion_healing", &"torch"]  # a pilgrim's who went before (Config.DAY_FIND_LOAD)
	const LEADS: int = 4  # so many tiles he goes ahead of the hare before he looks round
	const BESIDE_PX: float = 2.5 * Config.TILE

	## The hare he has seen (LostHare): strokes it and goes up the stairs with it, at its pace. Else the lantern of the day that is out (DayFind).
	func _hares() -> String:
		var near: Dictionary[Vector2i, int] = reachable(Soak.SEARCH_MAX)
		var its: LostHare = main.hare
		if its.me != null and its.seat.is_finite() and not LostHare.lives(main.world_progress()):
			if its.would_come():
				var at: Vector2i = Aim.feet_cell(its._at)
				var to: Array[Array] = approaches([at] as Array[Vector2i], 1, near) if _saw(at) else [] as Array[Array]
				if not to.is_empty() and _once("strokes the hare", 12):
					act = "strokes the hare"
					return "%s;pick;wait:50" % _walk(to[0], 3000)
			elif _once("leads the hare", 900):
				act = "leads the hare"
				if its._at.distance_to(main.player.sim_position) > BESIDE_PX:
					return "wait:15"
				var stairs: Array[Array] = approaches(_lie(WorldData.PLACEABLE_EXIT), 1, near)
				if stairs.is_empty():
					return ""
				var c: Vector2i = stairs[0][0]
				if near[c] <= 1:
					return _up()
				while near[c] > LEADS:
					for d: Vector2i in DungeonGen.STEPS:
						if near.get(c + d, 1 << 30) < near[c]:
							c += d
							break
				return "walkpath:%d,%d,300" % [c.x, c.y]
		var lamps: Array[Vector2i] = _lie(WorldData.PLACEABLE_LANTERN_OUT).filter(func(c: Vector2i) -> bool: return _saw(c))
		var lamp: Array[Array] = approaches(lamps, 1, near)
		if lamp.is_empty() or not _once("lights the lantern", 3):
			return ""
		act = "lights the lantern"
		return "%s;pick;wait:40" % _walk(lamp[0], 1800)

	## The tiles of this map with `value` on them.
	func _lie(value: int) -> Array[Vector2i]:
		var on: PackedByteArray = data().layers[WorldData.Layer.PLACEABLE]
		var out: Array[Vector2i] = []
		var i: int = on.find(value)
		while i >= 0:
			@warning_ignore("integer_division")
			out.append(Vector2i(i % data().size.x, i / data().size.x))
			i = on.find(value, i + 1)
		return out

	# --- silver (--days-second)

	const KEEPS: Array[StringName] = [&"ore_silver", &"ingot_silver", &"magic_circle", &"pickaxe_t1"]
	const SILVER_CLOTHES: Array[StringName] = [&"armor_t2", &"hat_t2"]
	var _looks_for_silver: bool = false
	var _back_down: bool = false  # he came up to make something of his silver, and goes down again

	## Of the three silver pieces the first he never had ("": he has had them all, or it is not his time).
	func _next_silver() -> StringName:
		if not second or not silver or main.world_progress().altar_tier < Config.ENTRANCE2_TIER:
			return &""
		for id: StringName in [StringName("%s_t2" % Combat.class_weapon(main.player.class_id()))] + SILVER_CLOTHES:
			if not main.player.inventory.seen.has(id):
				return id
		return &""

	func _silver_short(id: StringName) -> int:
		var inv: Inventory = main.player.inventory
		for ing: Crafting.Ingredient in Crafting.recipe(id).inputs:
			if ing.item == &"ingot_silver":
				return ing.count - inv.count_of(&"ingot_silver") - inv.count_of(&"ore_silver")
		return 0

	func _silver_ready() -> bool:
		return not _next_silver().is_empty() and _silver_short(_next_silver()) <= 0

	## Up in the village: the pickaxe he goes down with, and the next piece once he has the ore.
	func _makes_silver() -> String:
		var id: StringName = _next_silver()
		if id.is_empty():
			return ""
		var inv: Inventory = main.player.inventory
		if _silver_short(id) > 0:
			return _buy(&"pickaxe_t1", 1) if not _digs() and Shop.price_of(&"pickaxe_t1") <= Shop.money_in(inv) and _left(&"pickaxe_t1") > 0 and _once("a pickaxe", 3) else ""
		for ing: Crafting.Ingredient in Crafting.recipe(id).inputs:
			if ing.item == &"planks" and inv.count_of(&"planks") < ing.count and _once("planks for %s" % id, 2 * MEND_TRIES):
				return _at_station(WorldData.PLACEABLE_WORKBENCH, _times(&"planks", ing.count)) if inv.count_of(&"log") > 0 else _fell()
		if not _once("makes-%s" % id, MEND_TRIES):
			return ""
		return _anvil(Crafting.recipe(id), false)

	## Up in the village too: the talent the row speaks of (--days-talents).
	func _cuts_talent() -> String:
		var inv: Inventory = main.player.inventory
		var class_id: String = main.player.class_id()
		var kind: StringName = Main.talent_to_cut(inv, main.talents, class_id) if cuts and main.current_map == Config.MAP_SURFACE else &""
		if kind.is_empty() or not _once("cuts a talent", MEND_TRIES):
			return ""
		var smelts: Array[StringName] = _times(&"ingot_silver", maxi(Config.TALENT_INGOTS - inv.count_of(&"ingot_silver"), 0))
		for rune: int in range(1, Talents.LAST + 1):
			for piece: StringName in [Vow.silver(class_id), &"armor_t2", &"hat_t2"] as Array[StringName]:
				if Talents.kind_of(rune) != kind or not Talents.fits(piece, rune):
					continue
				var row: Crafting.Recipe = Crafting.recipe(StringName("talent_%d_%s" % [rune, piece]))
				if row != null and Crafting.refusal(row, class_id, inv) in ["", Crafting.WHY_MISSING] and Crafting.have_input(inv, row.inputs[0]) > 0:
					return _at_station(WorldData.PLACEABLE_ANVIL, smelts + ([row.id] as Array[StringName]))
		return ""

	func _digs() -> bool:
		return _slot(&"pickaxe") + _slot(&"pickaxe_t1") > 0

	## His first crystal into a circle, and two of one kind into his weapon, by day (from the gear session's bot, docs/design/gear.md).
	func _circle() -> String:
		var inv: Inventory = main.player.inventory
		if not second or not silver or _clock() >= Config.DAY_TICKS:
			return ""
		if not main.world.data.layers[WorldData.Layer.PLACEABLE].has(WorldData.PLACEABLE_CIRCLE):
			if inv.count_of(&"magic_circle") > 0:
				return _put(&"magic_circle", WorldData.PLACEABLE_CIRCLE)
			if not Element.CRYSTALS.any(func(id: StringName) -> bool: return inv.count_of(id) > 0) or not _once("circle", 30):
				return ""
			if Config.STONES.reduce(func(n: int, id: StringName) -> int: return n + inv.count_of(id), 0) < 6:
				return _pick_up(func(id: StringName) -> bool: return Config.STONES.has(id), "stones for the circle")
			return _at_station(WorldData.PLACEABLE_WORKBENCH, [&"magic_circle"] as Array[StringName])
		var own: StringName = Combat.class_weapon(main.player.class_id())
		var piece: StringName = StringName("%s_t2" % own) if inv.count_of(StringName("%s_t2" % own)) > 0 else StringName("%s_t1" % own)
		for e: StringName in Element.ALL:
			if inv.count_of(Element.crystal(e)) >= Config.ELEMENT_CRYSTALS and inv.count_of(piece) > 0 and _once("enchants %s" % piece, 4):
				return _at_station(WorldData.PLACEABLE_CIRCLE, [Element.variant(piece, e)] as Array[StringName])
		return ""

	## Down there: the nearest silver he has seen, while he wants for some ("": none).
	func _silver_seen() -> String:
		var id: StringName = _next_silver()
		if _looks_for_silver or id.is_empty() or main.current_map != Config.MAP_DUNGEON2 or not _digs() or _silver_short(id) <= 0:
			return ""
		_looks_for_silver = true
		var out: String = _dig(Walls.ORE_SILVER)  # with none to be seen he looks about (_about), and does not ask again
		_looks_for_silver = false
		return out

	## Asked for the iron weapon of his (or the iron pickaxe), the silver one if he has it, and either with an element in it.
	func _slot(id: StringName) -> int:
		if not String(id).ends_with("_t1") or not Config.WEAPON_ATTACKS.has(Gear.base(id)):
			return super(id)
		for plain: StringName in [StringName(String(id).trim_suffix("_t1") + "_t2"), id] as Array[StringName]:
			for made: StringName in [plain, Element.variant(plain, Element.ALL[0]), Element.variant(plain, Element.ALL[1]), Element.variant(plain, Element.ALL[2])] as Array[StringName]:
				if main.player.inventory.count_of(made) > 0:
					return super(made)
		return 0

	## The iron weapon of his class, whole or broken (null: he has none yet).
	func _his_iron() -> ItemStack:
		var inv: Inventory = main.player.inventory
		for i: int in inv.size():
			var s: ItemStack = inv.stack_at(i)
			if s != null and s.max_durability() > 0 and Gear.base(s.id) == Combat.class_weapon(main.player.class_id()):
				return s
		return null

	func _mend_row(s: ItemStack) -> Crafting.Recipe:
		return Crafting.recipe(StringName("repair_%s" % s.id))

	## As _once keeps it: "<day> mends-<item>".
	func _mend_key(s: ItemStack) -> String:
		return "%d mends-%s" % [main.world_progress().day, s.id]

	func _left(id: StringName) -> int:
		return main.world_shop().left_of(id) if main.world_shop() != null else 0

	## Whether what `row` takes is in his bag or to be bought today.
	func _has_or_gets(row: Crafting.Recipe) -> bool:
		var inv: Inventory = main.player.inventory
		return row != null and row.inputs.all(func(ing: Crafting.Ingredient) -> bool:
			var ore: StringName = ORE_OF.get(ing.item, &"")
			return inv.count_of(ing.item) + (inv.count_of(ore) + _left(ore) if not ore.is_empty() else 0) >= ing.count)

	## `row` at the anvil, what it takes smelted first and the ore he lacks from the merchant. "": not to be had today, or (without `earns`) not for his money.
	func _anvil(row: Crafting.Recipe, earns: bool) -> String:
		if not data().layers[WorldData.Layer.PLACEABLE].has(WorldData.PLACEABLE_ANVIL) or not _has_or_gets(row):
			return ""
		var inv: Inventory = main.player.inventory
		var rows: Array[StringName] = []
		var buys: Dictionary[StringName, int] = {}
		var price: int = 0
		for ing: Crafting.Ingredient in row.inputs:
			var short: int = maxi(ing.count - inv.count_of(ing.item), 0)
			if short > 0:
				var ore: StringName = ORE_OF[ing.item]
				if short > inv.count_of(ore):
					buys[ore] = short - inv.count_of(ore)
					price += buys[ore] * Shop.price_of(ore)
				rows.append_array(_times(ing.item, short))
		for ore: StringName in buys:  # one kind a walk
			return _buy(ore, buys[ore]) if earns or price <= Shop.money_in(inv) else ""
		rows.append(row.id)
		return _at_station(WorldData.PLACEABLE_ANVIL, rows)

	const TRIP: int = 4 * 3600
	var _down_at: int = -1
	var _going: int = -1  # the half of the day he set out in

	## With a full bag he sells what he can do without.
	func _sells() -> String:
		var inv: Inventory = main.player.inventory
		var out: PackedStringArray = []
		for i: int in inv.size():
			for n: int in _spare(inv, i):
				out.append("sell:%d;wait:6" % (i + 1))
		var m: Vector2i = Merchant.tile_of(data())
		if out.is_empty() or m.x < 0:
			return ""
		var to: Array[Array] = approaches([m] as Array[Vector2i], 1, reachable(Soak.SEARCH_MAX))
		if to.is_empty():
			return ""
		act = "sells"
		return "%s;pick;wait:20;%s;tab;wait:5" % [_walk(to[0], 3000), ";".join(out)]

	## One who cares does not live down there: a trip by day and one by night, no longer than TRIP, and once more for his bag. Between them he gathers what sells,
	## buys his potions, and by night sits in the altar's light.
	func _trips() -> String:
		var night: bool = _clock() >= Config.DAY_TICKS
		if main.current_map != Config.MAP_SURFACE:
			if _down_at < 0:
				_down_at = ticks
				_going = -1
			return _up() if ticks - _down_at > TRIP else _go_down()
		_down_at = -1
		var made: String = _makes_silver() if mends and _his_iron() != null and _silver_ready() else ""
		made = made if not made.is_empty() else _cuts_talent()
		if not made.is_empty():
			return made  # at once, not when he next goes down
		var waits: bool = night and (PilgrimRoad.comes(main.world_progress().day) or nights in ["home", "behind"])
		var half: int = main.world_progress().day * 2 + int(night)
		if main._bag_map in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2] and _once("bag trip", 2) or _back_down and not waits or not waits and _once("night trip" if night else "day trip"):
			_going = half
			_back_down = false
		if _going == half and not waits and _once("on his way", 90):
			return _go_down()
		if night:
			act = "sits by the altar"
			var home: Vector2i = data().altar_rect.get_center() + Vector2i(0, 5)
			return "walkpath:%d,%d,2400;wait:600" % [home.x, home.y]
		var short: int = Main.LEADER_POTIONS - main.player.inventory.count_of(&"potion_healing")
		if short > 0 and main.world_shop() != null and main.world_shop().left_of(&"potion_healing") > 0:
			return _buy(&"potion_healing", short)
		return _earn()

	func _clock() -> int:
		return main.day_clock.ticks

	func _once(what: String, times: int = 1) -> bool:
		var key: String = "%d %s" % [main.world_progress().day, what]
		if _talked.get(key, 0) >= times:
			return false
		_talked[key] = _talked.get(key, 0) + 1
		return true

	## Past the first raise the line sends him to the second dungeon, which is not for him, and past the second it is over: his days go on as they were.
	func _step_of(words: String) -> String:
		var tier: int = main.world_progress().altar_tier
		return "leader" if tier > 0 and not words.is_empty() or tier >= Config.ALTAR_TIER_MAX else super(words)

	## Who lives here and is to be seen, the farmer first.
	func _neighbours() -> Array[StringName]:
		return VillagerTalk.IDS.filter(func(id: StringName) -> bool: return VillagerTalk.lives(main.world.data, id))

	func _wants(id: StringName) -> VillagerTalk.Request:
		return main.visit.open_request(id, main.world_progress()) if main.visit != null else null

	func _short(r: VillagerTalk.Request) -> int:
		return maxi(r.count - VillagerTalk.held(main.player.inventory, r.item), 0)

	## What somebody asked for and has not got yet he does not sell.
	func _spare(inv: Inventory, i: int) -> int:
		var n: int = super(inv, i)
		if second and silver and (inv.stack_at(i) != null and (KEEPS.has(inv.stack_at(i).id) or Element.CRYSTALS.has(inv.stack_at(i).id))):
			return 0
		if _told_of_table and inv.stack_at(i) != null and inv.stack_at(i).id == BREWS[&"potion_healing"]:
			n = mini(n, maxi(inv.stack_at(i).count - Config.POTION_HERBS * maxi(Main.LEADER_POTIONS - inv.count_of(&"potion_healing"), 0), 0))
		if n <= 0 or not cares:
			return n
		for id: StringName in _neighbours():
			var r: VillagerTalk.Request = _wants(id)
			if r == null or not main.visit.told(id, main.world_progress()) or not VillagerTalk.answers(r.item).has(inv.stack_at(i).id):
				continue
			var before: int = 0
			for j: int in i:
				if inv.stack_at(j) != null and VillagerTalk.answers(r.item).has(inv.stack_at(j).id):
					before += inv.stack_at(j).count
			n = mini(n, inv.stack_at(i).count - clampi(r.count - before, 0, inv.stack_at(i).count))
		return n

	## What one who cares for the village does first.
	func _village() -> String:
		var p: WorldProgress = main.world_progress()
		var t: int = _clock()
		var dusk: int = LampEvening.FROM
		if main.visit == null:
			return ""
		var open: Array[StringName] = _neighbours().filter(func(id: StringName) -> bool: return _wants(id) != null)
		if main.current_map != Config.MAP_SURFACE:
			var evening: bool = t > dusk - 90 * 60 and t < dusk + 60 * 60
			if not evening and t < dusk - 1800:
				for id: StringName in open:
					if main.visit.told(id, p) and _short(_wants(id)) > 0 and _wants(id).item in BELOW and _once("below %s" % id, 40):
						var dig: String = _errand(_wants(id).item, _short(_wants(id)))
						if not dig.is_empty():
							return dig
			# Twice a morning at most: who has something to ask may not be about yet, and there would be nothing for him up there but the way down again.
			return _up() if evening or t < 12000 and not open.is_empty() and _once("up to ask", 2) else ""
		var dark: Array[Vector2i] = []
		for post: PilgrimRoad.Post in PilgrimRoad.posts(data()):
			if post.out.x >= 0 and (nights != "behind" or _far_from_him(post.out)):
				dark.append(post.out)
		if t >= Config.DAY_TICKS and not dark.is_empty() and _once("relights", 40):
			var by: Array[Array] = approaches(dark, 1, reachable(Soak.SEARCH_MAX))
			if not by.is_empty():
				act = "relights the road"
				return "%s;pick;wait:10" % _walk(by[0], 3000)
		if main.folk == null:
			return ""
		if not main.lamp_evening.waiting.is_empty() and _once("lamp", 30):
			var feet: Array[Vector2i] = []
			for i: int in main.lamp_evening.waiting:
				feet.append(Aim.feet_cell(main.lamp_evening.posts[i].foot))
			var to: Array[Array] = approaches(feet, 1, reachable(Soak.SEARCH_MAX))
			if not to.is_empty():
				act = "lamps"
				return "%s;pick;wait:10" % _walk(to[0])
		if t > dusk - 30 * 60 and t < dusk + 60 * 60 and _once("home", 3):
			act = "home for the dusk"
			var home: Vector2i = data().altar_rect.get_center() + Vector2i(0, 5)
			return "walkpath:%d,%d,2400;wait:300" % [home.x, home.y]
		if t < Config.DAY_TICKS:
			for id: StringName in _neighbours():
				var talk: String = _talks(id, t > dusk)
				if not talk.is_empty():
					return talk
		if main._flock_told == p.day and NoonFlock.is_time(t) and _once("flock", 12):  # he was told of it
			var lie: Array[Vector2i] = NoonFlock.there(data(), p.day)
			var by: Array[Array] = approaches(lie, 1, reachable(Soak.SEARCH_MAX)) if not lie.is_empty() else ([] as Array[Array])
			if not by.is_empty():
				act = "goes to the flock"
				return "%s;pick;wait:10" % _walk(by[0], 3000)
		if is_instance_valid(main.pilgrim.view) and main.pilgrim.view.visible and _once("pilgrim", 3):
			return _talk_to(main.pilgrim.view, "the pilgrim")
		if t < dusk - 1800:
			var goes: String = _goes_for(open)
			if not goes.is_empty():
				return goes
		if PilgrimRoad.comes(p.day) and t < Config.DAY_TICKS - 1200 and step_id in ["leader", "potions", "herbs", "weapon"]:
			var lit: String = _road()
			if not lit.is_empty():
				return lit
		if t > dusk - 90 * 60 and t < dusk + 60 * 60:
			act = "about the village"
			return "wait:120"
		return ""

	## Whether he who puts them out would not see lamp `c` lit again (Snuffer.NOTICES_PX, and a tile).
	func _far_from_him(c: Vector2i) -> bool:
		var z: Snuffer = main.arenas[Config.MAP_SURFACE].snuffer if main.arenas.has(Config.MAP_SURFACE) else null
		return z == null or z.him == null or z.him.pos.distance_to(Arena.spawn_feet(c)) > Snuffer.NOTICES_PX + Config.TILE

	## The easiest first; one he has been at for TURN ticks waits for the others' turns.
	const EASE: Array[StringName] = [&"log", &"planks", &"stone_a", &"wild_healing", &"wild_buff", &"potion_healing", &"potion_buff", &"torch", &"crystal_fire",
		&"meat", &"ore_copper", &"ingot_copper"]
	const TURN: int = 90 * 60
	var _spent: Dictionary[String, int] = {}
	var _on: String = ""
	var _on_from: int = 0

	func _goes_for(open: Array[StringName]) -> String:
		var p: WorldProgress = main.world_progress()
		if not _on.is_empty():
			_spent[_on] = _spent.get(_on, 0) + ticks - _on_from
			_on = ""
		var left: Array[StringName] = open.filter(func(id: StringName) -> bool: return main.visit.told(id, p) and _short(_wants(id)) > 0)
		left.sort_custom(func(a: StringName, b: StringName) -> bool: return _turn(a) < _turn(b))
		for id: StringName in left:
			var what: StringName = _wants(id).item
			var out: String = _errand(what, _short(_wants(id))) if _turn(id) < 2 * 100 or what not in [&"meat"] else ""
			if out.is_empty() and Shop.offer_of(what) != null:  # not to be got, or not in two turns: the merchant's
				out = _shops(what, _short(_wants(id)))
			if not out.is_empty():
				_on = "%d %s" % [p.day, id]
				_on_from = ticks
				return out
		return ""

	func _turn(id: StringName) -> int:
		var had: int = _spent.get("%d %s" % [main.world_progress().day, id], 0)
		@warning_ignore("integer_division")
		return had / TURN * 100 + EASE.find(_wants(id).item)

	## Not in the same breath as he hands it over: the thanks are still on its lips.
	const CHAT_AFTER: int = 60 * 60
	var _gave: Dictionary[StringName, int] = {}

	## A word with villager `id`, if there is something to say: what it wants, what he brings, once more when it is done, and good evening.
	func _talks(id: StringName, late: bool) -> String:
		var v: VillagerView = _view(id)
		if v == null:
			return ""
		var r: VillagerTalk.Request = _wants(id)
		if r != null and not main.visit.told(id, main.world_progress()):
			return _talk_to(v, "asks the %s" % id) if _once("ask %s" % id, 8) else ""
		if r != null and _short(r) == 0 and _once("give %s" % id, 8):
			_gave[id] = ticks
			return _talk_to(v, "hands it over")
		if r == null and not late and ticks - _gave.get(id, ticks) > CHAT_AFTER and _once("chat %s" % id):
			return _talk_to(v, "talks on")
		return _talk_to(v, "good evening") if late and _once("evening %s" % id) else ""

	## What the row under the line sends him to: the farmer, and what he asks for; the lamps, on the day it told of them.
	func _follow() -> String:
		var p: WorldProgress = main.world_progress()
		var t: int = _clock()
		var dusk: int = LampEvening.FROM
		if (main.hud.next_hint + "".join(main.hud.next_step)).contains(NamesKo.HINT_LAMPS):
			_lamps_day = p.day
		var lamps: bool = _lamps_day == p.day and t > dusk - 90 * 60 and t < dusk + 60 * 60
		if main.current_map != Config.MAP_SURFACE:
			_read_at = -1
			return _up() if lamps else ""
		if _read_at < 0:
			_read_at = 0
			act = "reads"
			return "wait:60"
		if main.folk == null or main.visit == null:
			return ""
		if _lamps_day == p.day and not main.lamp_evening.waiting.is_empty() and _once("lamp", 30):
			var feet: Array[Vector2i] = []
			for i: int in main.lamp_evening.waiting:
				feet.append(Aim.feet_cell(main.lamp_evening.posts[i].foot))
			var to: Array[Array] = approaches(feet, 1, reachable(Soak.SEARCH_MAX))
			if not to.is_empty():
				act = "lamps"
				return "%s;pick;wait:10" % _walk(to[0])
		if lamps:
			act = "home for the dusk"
			return "wait:120"
		var r: VillagerTalk.Request = main.visit.open_request(&"farmer", p)
		var v: VillagerView = _view(&"farmer")
		if r == null or v == null:
			return ""
		if not main.visit.told(&"farmer", p):
			return _talk_to(v, "asks the farmer") if (main.hud.next_hint + "".join(main.hud.next_step)).contains(Main.asks_row(&"farmer")) and _once("ask", 4) else ""
		if t >= Config.DAY_TICKS:
			return ""
		if VillagerTalk.held(main.player.inventory, r.item) >= r.count:
			return _talk_to(v, "hands it over") if _once("give", 4) else ""
		return _errand(r.item, _short(r)) if t < dusk - 1800 and _once("errand", 60) else ""

	## What the row says of the farmer's seeds (FirstField): one sown, or one cut.
	func _field() -> String:
		var at: FirstField.At = FirstField.at(main.world_progress())
		if main._field_row.is_empty() or not (main.hud.next_hint + "".join(main.hud.next_step)).contains(main._field_row) or not _once("field", 12):
			return ""
		var sows: bool = at == FirstField.At.GIVEN
		var its: Array[Vector2i] = VillageFavour._garden(data()).filter(func(c: Vector2i) -> bool:
			var f: Farming.Field = Farming.field_at(data(), c)
			if sows:  # not where he has put his anvil down (FirstField.plots)
				return (f == null or f.kind == Farming.KIND_NONE) and data().get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE
			return f != null and f.ripe())
		var to: Array[Array] = approaches(its, 1, reachable(Soak.SEARCH_MAX))
		var hand: String = _hand(FirstField.SEED if sows else Farming.SICKLE)
		if to.is_empty() or hand.is_empty():
			return ""
		act = "sows" if sows else "reaps"
		return "%s;%suse:2;wait:40;pick" % [_walk(to[0]), hand]

	func _view(id: StringName) -> VillagerView:
		for v: VillagerView in main.folk.views:
			if v.id == id and v.visible:
				return v
		return null

	func _talk_to(v: VillagerView, what: String) -> String:
		var near: Dictionary[Vector2i, int] = reachable(Soak.SEARCH_MAX)
		var at: Vector2i = Aim.feet_cell(v.position)
		var to: Array[Array] = approaches([at] as Array[Vector2i], 1, near)
		if to.is_empty():
			return ""
		act = what
		return "%s;pick;wait:150" % _walk(to[0], 1500)

	## What is got down there, by one who digs.
	const BELOW: Array[StringName] = [&"ore_copper", &"ingot_copper"]
	const BREWS: Dictionary[StringName, StringName] = {&"potion_healing": &"wild_healing", &"potion_buff": &"wild_buff"}

	## Goes for `short` more of `item`, as somebody asked: gathers it, makes it, or buys what he cannot get.
	func _errand(item: StringName, short: int) -> String:
		var inv: Inventory = main.player.inventory
		if item == &"log":
			return _fell()
		if item == &"meat":
			return _hunt()
		if item == &"planks":
			var made: int = ceili(short / 2.0)
			return _at_station(WorldData.PLACEABLE_WORKBENCH, _times(&"planks", made)) if inv.count_of(&"log") >= made else _fell()
		if BREWS.has(item):
			if not data().layers[WorldData.Layer.PLACEABLE].has(WorldData.PLACEABLE_ALCHEMY):
				return _shops(item, short)
			if inv.count_of(BREWS[item]) >= short * Config.POTION_HERBS:
				return _at_station(WorldData.PLACEABLE_ALCHEMY, _times(StringName("%s_%s" % [item, ItemDB.GRADE_NAMES[ItemDB.Grade.COMMON]]), short))
			return _pick_up(func(id: StringName) -> bool: return id == BREWS[item], "errand herbs")
		if item == &"ingot_copper" and inv.count_of(&"ore_copper") >= short:
			return _at_station(WorldData.PLACEABLE_ANVIL, _times(item, short))
		if BELOW.has(item) and _slot(&"pickaxe") + _slot(&"pickaxe_t1") > 0:
			return _dig(Walls.ORE_COPPER)
		if BELOW.has(item):
			return _shops(&"ore_copper", short - inv.count_of(&"ore_copper") if item == &"ingot_copper" else short)
		if item == &"torch" or Element.CRYSTALS.has(item):
			return _shops(item, short)
		return _pick_up(func(id: StringName) -> bool: return VillagerTalk.answers(item).has(id), "errand gathers")

	func _shops(id: StringName, count: int) -> String:
		if main.world_shop() == null or main.world_shop().left_of(id) == 0:
			return ""
		return _buy(id, mini(count, main.world_shop().left_of(id)))

	static func _times(id: StringName, n: int) -> Array[StringName]:
		var out: Array[StringName] = []
		for i: int in n:
			out.append(id)
		return out

	func _hunt() -> String:
		act = "hunts"
		var near: Dictionary[Vector2i, int] = reachable(Soak.SEARCH_MAX)
		var d: WorldData = data()
		for id: int in d.drops:
			if d.drops[id].item == &"meat":
				var c: Vector2i = Aim.feet_cell(Vector2(d.drops[id].pos))
				if near.has(c):
					return "walkpath:%d,%d,1200;pick;wait:6;pick;wait:6" % [c.x, c.y]
		var best: Vector2i = Vector2i(-1, -1)
		for c: CreatureSim in main.arenas[Config.MAP_SURFACE].herd.list:
			var at: Vector2i = Aim.feet_cell(c.pos)
			if c.alive() and not Creatures.is_rare(c.kind) and near.has(at) and (best.x < 0 or near[at] < near[best]):
				best = at
		if best.x < 0:
			return ""
		var own: String = _hand(Combat.class_weapon(main.player.class_id()))
		if near[best] > 8:
			return "walkpath:%d,%d,120" % [best.x, best.y]
		return "%saimprey;hunt:300,0,%d;wait:10;pick:3;aim:off" % [own, 110 if main.player.class_id() in ["archer", "cleric"] else 14]

	## Lanterns by the pilgrims' road, made first.
	func _road() -> String:
		var d: WorldData = data()
		var want: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(PilgrimRoad.posts(d))
		if want.is_empty() or not _once("road", 40):
			return ""
		var inv: Inventory = main.player.inventory
		if inv.count_of(&"lantern") > 0:
			var c: Vector2i = PilgrimRoad.spot(d, want[0])
			var to: Array[Array] = approaches([c] as Array[Vector2i], 1, reachable(Soak.SEARCH_MAX)) if c.x >= 0 else [] as Array[Array]
			if to.is_empty():
				return ""
			act = "lights the road"
			return "%s;%suse:2;wait:30" % [_walk(to[0], 3000), _hand(&"lantern")]
		if inv.count_of(&"planks") >= 2 and Config.STONES.any(func(s: StringName) -> bool: return inv.count_of(s) > 0):
			return _at_station(WorldData.PLACEABLE_WORKBENCH, [&"lantern"])
		if inv.count_of(&"planks") < 2:
			return _at_station(WorldData.PLACEABLE_WORKBENCH, [&"planks", &"planks"]) if inv.count_of(&"log") > 1 else _fell()
		return _pick_up(func(id: StringName) -> bool: return Config.STONES.has(id), "stones")

	## He stood still so often as he set out for the same place: it is not to be got to, and each look goes over the whole map.
	const SAME_LOOKS: int = 3
	var _looked: Array = []
	var _same_looks: int = 0

	## Down there: what he has not seen, then round and round; into the leader's room with --days-leader alone (_to_leader).
	func _about() -> String:
		if main.current_map == Config.MAP_SURFACE:
			var out: String = super()
			var now: Array = [out, Aim.feet_cell(main.player.sim_position)]
			_same_looks = _same_looks + 1 if now == _looked else 0
			_looked = now
			if _same_looks >= SAME_LOOKS:
				_say("note", "cannot get on: %s" % out)
			return out if not out.is_empty() and _same_looks < SAME_LOOKS else _roam()
		var at_him: String = _to_leader()
		if not at_him.is_empty():
			return at_him
		var ore: String = _silver_seen()
		if not ore.is_empty():
			return ore
		act = "looks about"
		var f: BossFight = main.boss_fight()
		var near: Dictionary[Vector2i, int] = reachable(Soak.SEARCH_MAX)
		for c: Vector2i in near:
			if not _saw(c) and (f == null or f.room == null or not f.room.room.grow(1).has_point(c)):
				return "walkpath:%d,%d,%d" % [c.x, c.y, Day1.GLANCE_TICKS]
		return _roam()

	## As walkpath goes (NetBot.find_path), which asks more than room to stand: between two trunks he may stand on both tiles and not get across. Without
	## that he set out each tick for a place he had no way to.
	func reachable(steps: int = Soak.SEARCH_STEPS) -> Dictionary[Vector2i, int]:
		var d: WorldData = data()
		var from: Vector2i = feet_cell()
		var out: Dictionary[Vector2i, int] = {from: 0}
		var queue: Array[Vector2i] = [from]
		var i: int = 0
		while i < queue.size() and out.size() < Soak.SEARCH_MAX:
			var c: Vector2i = queue[i]
			i += 1
			if out[c] >= steps:
				continue
			for step: Vector2i in DungeonGen.STEPS:
				var n: Vector2i = c + step
				if out.has(n) or not d.in_bounds(n) or not Movement.passes(d, c, n, c == from):
					continue
				out[n] = out[c] + 1
				queue.append(n)
		return out

	func _roam() -> String:
		act = "roams"
		var f: BossFight = main.boss_fight() if main.current_map != Config.MAP_SURFACE else null
		var far: Array[Vector2i] = []
		var near: Dictionary[Vector2i, int] = reachable(Soak.SEARCH_MAX)
		for c: Vector2i in near:
			if near[c] > 15 and (f == null or f.room == null or not f.room.room.grow(1).has_point(c)):
				far.append(c)
		if far.is_empty():  # among trunks a body gets by though the middles of the tiles do not join: some steps as they come
			var steps: PackedStringArray = []
			for i: int in 6:
				steps.append("move:%d,%d,20" % [rng.randi_range(-1, 1), rng.randi_range(-1, 1)])
			return ";".join(steps)
		var to: Vector2i = far[rng.randi() % far.size()]
		return "walkpath:%d,%d,1200" % [to.x, to.y]


## All that is said and all that is new, a line each: SIX <tick> <day> <tick of the day> <map> <f: in a fight> <kind> <words>
class Watch:
	extends Node
	class Line:
		extends RefCounted
		var text: String = ""
		var from: int = 0
		var until: int = 0

	var main: Main = null
	var probe: Probe
	var ticks: int = 0
	var _at: int = 0
	var _carry: float = 0.0
	var notes: Array[Line] = []
	var talk: Dictionary[String, String] = {}
	var lefts: Dictionary[String, float] = {}
	var goal: String = ""
	var row: String = ""
	var refused: String = ""
	var had: Dictionary[String, bool] = {}
	var act: String = ""
	var room: int = 99
	var purse: PurseLog = PurseLog.new()
	var night: NightLog = NightLog.new()
	var sights: SightLog = SightLog.new()
	var fast: bool = OS.get_cmdline_args().has("--fixed-fps")

	func _ready() -> void:
		process_physics_priority = 1000

	func say(kind: String, words: String) -> void:
		print("SIX %d %d %d %s %s %s | %s" % [ticks, main.world_progress().day if main.world_progress() != null else 0, main.day_clock.ticks, Config.MAP_NAMES[main.current_map],
			"f" if probe.day != null and probe.day.fighter != null else "-", kind, words.replace("\n", " / ")])

	func _new(kind: String, words: String) -> void:
		var key: String = kind + words
		if not had.has(key):
			had[key] = true
			say("new-" + kind, words)

	func _physics_process(_delta: float) -> void:
		if main == null or not is_instance_valid(main) or main.hud == null:
			return
		var now: int = Time.get_ticks_usec()
		if _at > 0:
			_carry += (now - _at) / 1000.0 - 1000.0 / 60.0
			var by: int = int(_carry)
			_carry -= by
			main.hud.later(by)
			for l: Line in notes:
				l.until += by
			if main.hud._record_until > 0:
				main.hud._record_until = maxi(main.hud._record_until + by, 1)  # 0 is for ever: it would stand over the line from then on
		else:
			var land: WorldData = main.world.data
			say("start", "class=%s seed=%d village=%s look=%s clock=%d fast=%s" % [main.player.class_id(), land.world_seed, Village.Kind.keys()[Village.kind_of(land)] if Village.present(land) else "none",
				"ma" if MapCam.of(land).turns != 0 else "old", main.day_clock.ticks, fast])
		_at = now
		ticks += 1
		purse.step(main)
		for words: PackedStringArray in night.step(main, probe.day.act if probe.day != null else "", probe.day != null and probe.day.fighter != null):
			say(words[0], words[1])
		for words: String in sights.step(main, ticks):
			print("EVENSONG_SIGHT " + words)
		_notes()
		_talk()
		var g: String = " / ".join(main.hud.next_step) if main.hud.next_step_shown() else ""
		if g != goal:
			goal = g
			say("goal", "%s || %s" % [g, main.hud.next_hint])
		if main.hud.next_hint != row:
			row = main.hud.next_hint
			say("row", row)
		var r: String = main.hud.refused_now()
		if r != refused:
			refused = r
			if not r.is_empty():
				say("refused", r)
		if probe.day != null and probe.day.act != act:
			act = probe.day.act
			say("act", act)
		if ticks % 20 == 0 and main.arenas.has(Config.MAP_SURFACE) and main.arenas[Config.MAP_SURFACE].snuffer != null:
			var a: Arena = main.arenas[Config.MAP_SURFACE]
			var z: Snuffer = a.snuffer
			var lit: PackedInt32Array = [0, 0]
			var out: int = 0
			for post: PilgrimRoad.Post in PilgrimRoad.posts(main.worlds[Config.MAP_SURFACE].data if main.worlds.has(Config.MAP_SURFACE) else main.world.data):
				if post.lamp.x >= 0:
					lit[post.road] += 1
				out += int(post.out.x >= 0)
			var here: String = "day=%d called=%d him=%s hp=%d devout=%s after=%s left=%d lit=%s out=%d" % [main.world_progress().day, z._day, z.him != null, z.him.hp if z.him != null else -1,
				z.him != null and z.him.devout, z.him != null and z.him.has_target,
				z.lamps.size(), lit, out]
			if z.him != null and not z.him.devout or z.him != null and z.him.startled > 0:
				var me: Vector2 = main.player.sim_position
				say("turned", "him %s me %s off %.1f clear=%s light=%s sight=%s startled=%d alert=%d state=%d hp=%d" % [Aim.feet_cell(z.him.pos), Aim.feet_cell(me),
					z.him.pos.distance_to(me) / Config.TILE, Combat.line_clear(a.data, Combat.body_point(z.him.pos), Combat.body_point(me)), a.in_light(me),
					a._in_sight(z.him, main.player), z.him.startled, z.him.alert_ticks, z.him.state, main.player.vitals.hp])
			if here != _snuff:
				_snuff = here
				say("snuff", "%s dark=%d stood=%d on=%s off=%d clock=%d hp=%d" % [here, z._dark, z.stood, main.current_map,
					roundi(z.him.pos.distance_to(main.player.sim_position) / Config.TILE) if z.him != null else -1, main.day_clock.ticks, main.player.vitals.hp])
		if ticks % 10 != 0:
			return
		_village_day()
		_new("map", Config.MAP_NAMES[main.current_map])
		if main.day_clock.phase() >= 0:
			_new("hour", DayClock.PHASE_NAMES[main.day_clock.phase()])
		if main.current_map == Config.MAP_SURFACE:
			_new("sky", Weather.NAMES[Weather.at(main.world.data.world_seed, main.sky_day(), main.day_clock.ticks).kind()])
		if main.player.inventory.free_slots() < room or main.player.inventory.free_slots() == 0 and room > 0:
			room = main.player.inventory.free_slots()
			say("room", "%d free of %d" % [room, main.player.inventory.size()])
		for id: StringName in main.player.inventory.seen:
			_new("thing", id)
		if main.arenas.has(main.current_map):
			var a: Arena = main.arenas[main.current_map]
			for h: HereticSim in a.heretics:
				if h.alive() and h.pos.distance_to(main.player.sim_position) < 180.0 and Combat.line_clear(main.current_world().data, h.pos, main.player.sim_position):
					_new("foe", "%s%s" % [h.kind, " elite" if h.elite else ""])
			if a.herd != null:
				for c: CreatureSim in a.herd.list:
					if c.alive() and c.pos.distance_to(main.player.sim_position) < 180.0:
						_new("beast", c.kind)

	var _snuff: String = ""
	var _day: int = 0
	var _heard: Dictionary[StringName, bool] = {}
	var _served: Dictionary[StringName, bool] = {}
	var _summed: int = 0

	## A line for each request: told, served, and at dusk how far the rest got; and at dawn what the day has by the game's rules.
	func _village_day() -> void:
		var p: WorldProgress = main.world_progress()
		if p == null or main.visit == null:
			return
		var there: Array[StringName] = VillagerTalk.IDS.filter(func(id: StringName) -> bool: return VillagerTalk.lives(main.world.data, id))
		var seed_is: int = main.world.data.world_seed
		if p.day != _day:
			_day = p.day
			_heard.clear()
			_served.clear()
			var has: PackedStringArray = []
			for row: Array in [["pilgrim", PilgrimRoad.comes(_day)], ["march", Procession.comes(seed_is, _day)], ["dance", Feast.on(seed_is, _day) and Feast.has_room(main.world.data)],
					["lamps", LampEvening.awaits(main.world.data, _day)], ["mark", DayMark.asked(main.world.data, p) != null], ["deer", DeerHerd.comes_on(_day)]]:
				var is_on: bool = row[1]
				if is_on:
					has.append(str(row[0]))
			for id: StringName in Village.waiting_plots(main.world.data, p.altar_tier):
				say("plot waits", "%s: %s" % [id, _in_the_way(id)])
			say("day", "tier=%d of the dawn, leader %s, here %s, has %s" % [p.day_tier, "dead" if p.boss_defeated else "alive", ",".join(there), ",".join(has)])
		for id: StringName in there:
			if main.visit.told(id, p) and not _heard.has(id):
				_heard[id] = true
				say("told", _wish(id))
			if p.served.has(id) and not _served.has(id):
				_served[id] = true
				say("served", id)
		if main.day_clock.ticks >= Config.DAY_TICKS and _summed != _day:
			_summed = _day
			for id: StringName in there:
				if not p.served.has(id):
					say("unserved", "%s, %s, money %d" % [_wish(id), "told" if main.visit.told(id, p) else "never asked", Shop.money_in(main.player.inventory)])

	## What lies or stands on the tiles of plot `id`, which cannot rise.
	func _in_the_way(id: StringName) -> String:
		var d: WorldData = main.world.data
		var out: PackedStringArray = []
		for q: Village.Plot in Village.layout_of(d).plots:
			for off: Vector2i in q.cells if q.id == id else [] as Array[Vector2i]:
				var c: Vector2i = off + Village.origin_for(d.size, Village.kind_of(d))
				for drop: WorldData.Drop in d.drops_at(c):
					out.append("%s lies on %s" % [drop.item, c])
				var on: int = d.get_value(WorldData.Layer.PLACEABLE, c)
				if on != WorldData.PLACEABLE_VILLAGE_FLOOR and on != WorldData.PLACEABLE_VILLAGE:
					out.append("%d stands on %s" % [on, c])
		return ", ".join(out) if not out.is_empty() else "nothing on its tiles"

	func _wish(id: StringName) -> String:
		var r: VillagerTalk.Request = VillagerTalk.request(id, main.world.data.world_seed, main.world_progress().day, main.world_progress().day_tier)
		return "%s: %s %d of %d" % [id, r.item, VillagerTalk.held(main.player.inventory, r.item), r.count] if r != null else "%s: nothing" % id

	func _notes() -> void:
		var texts: PackedStringArray = main.hud._note_texts
		var untils: PackedInt64Array = main.hud._note_until
		var now: int = Time.get_ticks_msec()
		var still: Array[Line] = []
		var taken: Array[int] = []
		for l: Line in notes:
			var at: int = -1
			for i: int in texts.size():
				if not taken.has(i) and texts[i] == l.text and absi(untils[i] - l.until) <= 1:
					at = i
					break
			if at >= 0:
				taken.append(at)
				l.until = untils[at]
				still.append(l)
			else:
				say("gone", "%.1f s, %.1f s early: %s" % [(ticks - l.from) / 60.0, maxf((l.until - now) / 1000.0, 0.0), l.text])
		notes = still
		for i: int in range(texts.size() - 1, -1, -1):
			if taken.has(i):
				continue
			var l: Line = Line.new()
			l.text = texts[i]
			l.until = untils[i]
			l.from = ticks
			notes.append(l)
			had["note" + l.text] = true
			say("warn" if main.hud._note_warns.has(l.text) else "note", "%d up, %.1f s: %s" % [texts.size(), (l.until - now) / 1000.0, l.text])

	func _talk() -> void:
		var all: Dictionary[String, VillagerView] = {}
		if main.folk != null:
			for v: VillagerView in main.folk.views:
				if is_instance_valid(v):
					all[String(v.id)] = v
		if is_instance_valid(main.pilgrim.view):
			all["pilgrim"] = main.pilgrim.view
		for id: String in talk.keys():
			if not all.has(id) or not all[id].bubble.talking():
				talk.erase(id)
		for id: String in all:
			var b: SpeechBubble = all[id].bubble
			if not b.talking():
				continue
			var text: String = " ".join(b.lines)
			if talk.get(id, "") != text or b.left > lefts.get(id, 0.0) + 0.05:
				talk[id] = text
				say("says", "%s, %.1f s, %d px off: %s" % [id, b.left, roundi(all[id].position.distance_to(main.player.sim_position)), text])
			lefts[id] = b.left
