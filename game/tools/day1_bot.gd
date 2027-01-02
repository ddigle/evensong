extends SceneTree
## The first day of someone who does what the next step's line says and nothing else, in the real game (scenes/main.tscn) from a new world: how many minutes
## each step takes, how far he walks for it, and where he stops. He is given nothing, healed by nobody, and reads the very line the HUD shows.
##   godot --headless --fixed-fps 60 --path game --script res://tools/day1_bot.gd -- --world=Day1 --no-save --bot=wait:1 --class=<class> --seed=<n>
##         [--map=new] [--day1-eyes=new|knows] [--day1-way=said|near|known] [--day1-hand=novice] [--day1-minutes=45] [--day1-to=dungeon|weapon|leader|night|end]
## --day1-eyes: "new" goes only to what he has had on his screen, and looks about for the rest (where the most new ground comes into view for the way); "knows" has the whole
##   map in his head. --day1-way: how he looks for the leader (and a miner for iron) down there: "said" sooner on the side the line names, "near" for the
##   nearest floor he has not seen (the tables up to main 6191c5ee), "known", as with --day1-eyes=knows, straight to the leader's room. --day1-hand: how he fights (player_bot.gd's HANDS, as in the other tables). Fallen, he goes back for his bag, as he is told where
##   it lies. --day1-to: he is done when he has first stood in the first dungeon / has the weapon the line asks for and goes down / is before the leader /
##   is before the leader or the first night has come, wherever he is / goes on to the last of his minutes (he knows no fight with the leader: he goes back to his room, up to him, and falls there, again and again: what "end" counts of falls and blows is mostly that).
## One world a run (the game reads the same command line). Lines: "EVENSONG_DAY1 step" at each new line of the HUD, "stuck" for every STUCK_TICKS on one,
## "note" for what happened to him, and "done" with the whole. What it cannot say: he reads, thinks and opens panels in no time, knows
## what sells and for how much, makes out whatever is on his screen (behind a house, by night), and does no more than he is told: a person takes longer. He
## walks four ways only (NetBot): an eighth more tiles than one who cuts corners.

const Soak = preload("res://tools/soak.gd")
const PlayerBot = preload("res://tools/player_bot.gd")
const ViewLog = preload("res://tools/view_log.gd")
const TPS: int = 60
const STUCK_TICKS: int = 5 * 60 * TPS
const LOOK_TICKS: int = 10
## Foes this near (px), and those that have seen him from farther off, are fought before anything else.
const FOE_PX: float = 110.0
const HUNTED_PX: float = 180.0
## Looking about, he picks among places this many tiles apart; so many tiles of way weigh as much as the first new ground.
const LOOK_STEP: int = 5
const LOOK_WAY: int = 8
const GLANCE_TICKS: int = 90  # then he looks again whether what he wants has come into view
## So often he sets out for one bag.
const BAG_TRIES: int = 3
const DRINK_BELOW: int = 50
const TRAIL_TICKS: int = 10 * TPS
const FLAGS: Dictionary[String, Array] = {"--day1-eyes": ["new", "knows"], "--day1-way": ["said", "near", "known"], "--day1-to": ["dungeon", "weapon", "leader", "night", "end"]}

var _probe: Probe


func _initialize() -> void:
	_probe = Probe.new()
	_probe.tree = self
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		var known: Array = PlayerBot.HANDS.keys() if arg.get_slice("=", 0) == "--day1-hand" else FLAGS.get(arg.get_slice("=", 0), [value])
		if not known.has(value) or arg.begins_with("--day1-minutes") and not value.is_valid_int():
			push_error("day1_bot: %s is not one of %s" % [arg, ", ".join(known)])
			quit(2)
			return
		match arg.get_slice("=", 0):
			"--day1-eyes":
				_probe.knows = value == "knows"
			"--day1-way":
				_probe.way = value
			"--day1-hand":
				_probe.hand = value
			"--day1-minutes":
				_probe.minutes = maxi(value.to_int(), 1)
			"--day1-to":
				_probe.to = value
			"--seed":
				_probe.seed_said = value.to_int()
	change_scene_to_file("res://scenes/main.tscn")
	root.add_child.call_deferred(_probe)


class Probe:
	extends Node
	var tree: SceneTree
	var knows: bool = false
	var way: String = "said"
	var hand: String = "novice"
	var minutes: int = 45
	var to: String = "dungeon"
	var seed_said: int = 0
	var day: Day = null

	func _ready() -> void:
		process_physics_priority = -1000

	func _physics_process(_delta: float) -> void:
		if day == null:
			var m: Main = tree.current_scene as Main
			if m == null or m.player == null or m.bot == null or m.hud == null:
				return
			day = Day.new(m, "surface", seed_said)
			day.knows = knows
			day.way_down = way
			day.to = to
			day.hand = hand
			var d: WorldData = m.current_world().data
			print("EVENSONG_DAY1 start class=%s seed=%d world=%s village=%s look=%s way=%s size=%s money=%d bag=%s" % [m.player.class_id(), d.world_seed, d.content_hash().left(10),
				Village.Kind.keys()[Village.kind_of(d)] if Village.present(d) else "none", "ma" if MapCam.of(d).turns != 0 else "old", "known" if knows else way, d.size, Shop.money_in(m.player.inventory), day.bag()])
			if d.world_seed != seed_said:
				push_error("day1: the world is of seed %d" % d.world_seed)
			return
		if day.over:
			return
		day.follow()
		if not day.over and day.ticks >= minutes * 60 * TPS:
			day.finish("late")
		if day.over:
			tree.quit(0)


class Day:
	extends Soak.Director
	const PICKS: int = 4
	const REACT: int = 20
	## So long (ticks) without a foe near and the fight is over.
	const CALM_TICKS: int = 90
	## A foe he came no nearer to hurting in a whole fight (behind water, a wall's corner) is left alone so long, unless it hurts him.
	const ALONE_TICKS: int = 30 * TPS
	## So long in all (ticks; the days' bot: at a time) he looks for a herbalist's three healing herbs, for which the line asks before the leader (Main.leader_step), and goes down without.
	const HERBS_FOR: int = 2 * 60 * TPS
	var knows: bool = false
	var way_down: String = "said"
	var to: String = "dungeon"
	var hand: String = "novice"
	var over: bool = false
	## His own hands, but for the fights: then the game's bot rests (Main ticks only one) and `fighter` plays.
	var walker: NetBot = null
	var fighter: PlayerBot = null
	var fights: int = 0
	var taken: int = 0
	var bag_tries: Dictionary[Vector2i, int] = {}
	var _calm: int = 0
	var _met: Dictionary[int, int] = {}
	var _alone_till: Dictionary[int, int] = {}
	var ticks: int = 0
	var walked: float = 0.0
	var falls: int = 0
	var falls_down: int = 0
	## Where he was, a letter every TRAIL_TICKS: in the altar's light, on the surface outside it, down in a dungeon. One who takes twice as long is at
	## minute 10 where this one is at minute 5.
	var trail: String = ""
	var step_id: String = ""
	var step_words: String = ""
	var step_from: int = 0
	var step_walked: float = 0.0
	var total: Dictionary[String, int] = {}
	var seen: Dictionary[int, PackedByteArray] = {}
	## Tiles that gave him nothing (refused, or too far round): left alone.
	var not_there: Dictionary[Vector2i, bool] = {}
	var _was_at: Vector2 = Vector2.INF
	var _was_alive: bool = true
	var _was_map: int = -1
	var _was_phase: int = 0
	var _had_rows: int = 0
	var _aims: Vector2i = Vector2i(-1, -1)
	var _tries: int = 0

	func follow() -> void:
		ticks += 1
		if walker == null:
			walker = main.bot
			main.player.hurt.connect(func(amount: int, _down: bool) -> void:
				taken += amount
				_alone_till.clear())
		var p: Player = main.player
		if _was_at != Vector2.INF and p.sim_position.distance_to(_was_at) < 32.0:
			walked += p.sim_position.distance_to(_was_at) / Config.TILE
		_was_at = p.sim_position
		if ticks % LOOK_TICKS == 1:
			_look()
		if ticks % TRAIL_TICKS == 1:
			trail += "d" if main.current_map != Config.MAP_SURFACE else "L" if main.arenas.has(main.current_map) and main.arenas[main.current_map].in_light(p.sim_position) else "s"
		_mind()
		if over:
			return
		if _fights():
			return
		var b: NetBot = walker
		act_ticks += 1
		if not b.finished and act in ["fells", "earns (trees)"] and _was_tree and not Forest.is_tree(data(), _aims):  # it is down: no more blows into the air
			b.parse("wait:20;pick:5;wait:5")
			_was_tree = false
		if not b.finished and act_ticks < ACT_LIMIT and act_map == main.current_map:
			return
		if not b.finished and act_ticks >= ACT_LIMIT:
			gave_up[act] = gave_up.get(act, 0) + 1
			not_there[_aims] = true
		var script: String = _decide()
		if script.is_empty():
			act = "waits"
			script = "wait:60"
		if (main.shop_open() or main.crafting_open() or main.chest_open()) and act != "hand":
			script = "tab;wait:5;" + script
		_was_tree = _aims.x >= 0 and Forest.is_tree(data(), _aims)
		var why: String = b.parse(script)
		if not why.is_empty():
			push_error("day1: bad script for %s: %s (%s)" % [act, why, script])
			b.parse("wait:60")
		counts[act] = counts.get(act, 0) + 1
		act_ticks = 0
		act_map = main.current_map

	const ACT_LIMIT: int = 2400
	var _was_tree: bool = false

	## Whether he is in a fight; then this was his tick of it.
	func _fights() -> bool:
		_calm = 0 if _foe_near() or _on_fire() else _calm + 1
		if fighter != null and (_calm > CALM_TICKS or not main.player.vitals.alive() or act_map != main.current_map):
			fighter = null
			for h: HereticSim in main.arenas[act_map].heretics if act_map == main.current_map else [] as Array[HereticSim]:
				if h.alive() and _met.get(h.id, -1) == h.hp:
					_alone_till[h.id] = ticks + ALONE_TICKS
			_met.clear()
			main.bot = walker
			walker.parse("wait:1")
		elif fighter == null and _calm == 0:
			var own: StringName = Combat.class_weapon(main.player.class_id())
			var slot: int = _slot(StringName("%s_t1" % own))
			slot = slot if slot > 0 else _slot(own)
			if slot == 0:
				return false
			main.player.inventory.select(slot - 1)
			fighter = PlayerBot.new(main, main.arenas[main.current_map], main.player, hand, "", ticks)
			fighter.react = REACT
			act_map = main.current_map
			main.bot = null
			fights += 1
		if fighter != null:
			for h: HereticSim in main.arenas[main.current_map].heretics:
				if _near(h) and not _met.has(h.id):
					_met[h.id] = h.hp
			fighter.play()
		return fighter != null

	func _say(what: String, more: String) -> void:
		var c: Vector2i = feet_cell()
		print("EVENSONG_DAY1 %s min=%.1f map=%s at=%d,%d hour=%s walked=%d hp=%d money=%d falls=%d %s" % [what, ticks / float(60 * TPS), Config.MAP_NAMES[main.current_map],
			c.x, c.y, DayClock.PHASE_NAMES[main.day_clock.phase()], walked, main.player.vitals.hp, Shop.money_in(main.player.inventory), falls, more])

	func bag() -> String:
		var out: PackedStringArray = []
		for i: int in main.player.inventory.size():
			var s: ItemStack = main.player.inventory.stack_at(i)
			if s != null:
				out.append("%s:%d" % [s.id, s.count])
		return ",".join(out)

	func finish(how: String) -> void:
		over = true
		_close_step()
		_say("done", "result=%s falls_down=%d trail=%s fights=%d taken=%d steps=%s acts=%s gave_up=%s bag=%s" % [how, falls_down, trail, fights, taken, ",".join(total.keys().map(func(k: String) -> String: return "%s:%.1f" % [k, total[k] / float(60 * TPS)])),
			counts, gave_up, bag()])

	func _close_step() -> void:
		if not step_id.is_empty():
			total[step_id] = total.get(step_id, 0) + ticks - step_from

	# --- what he takes in

	## The line above, his falls, the hour, and whether he is where he was going.
	func _mind() -> void:
		var line: PackedStringArray = main.hud.next_step
		var words: String = line[1] if line.size() == 2 else ""
		var id: String = _step_of(words)
		if id != step_id:
			_close_step()
			if not step_id.is_empty():
				_say("step", "%s took=%.1f walked=%d next=%s \"%s\"" % [step_id, (ticks - step_from) / float(60 * TPS), walked - step_walked, id, words])
			step_id = id
			step_from = ticks
			step_walked = walked
			_tries = 0
		elif ticks > step_from and (ticks - step_from) % STUCK_TICKS == 0:
			_say("stuck", "%s for=%d \"%s\" act=%s acts=%s bag=%s" % [step_id, (ticks - step_from) / (60 * TPS), words, act, counts, bag()])
		step_words = words
		var up: bool = main.player.vitals.alive()
		if _was_alive and not up:
			falls += 1
			falls_down += int(main.current_map == Config.MAP_DUNGEON)
			_say("note", "fell %s near=%s" % [step_id, main.arenas[main.current_map].heretics.filter(func(h: HereticSim) -> bool:
				return h.alive() and h.pos.distance_to(main.player.sim_position) < 2 * FOE_PX).map(func(h: HereticSim) -> String: return "%s%s" % [h.kind, "!" if h.elite else ""])])
		_was_alive = up
		if main.day_clock.phase() != _was_phase:
			_was_phase = main.day_clock.phase()
			_say("note", "it is %s" % DayClock.PHASE_NAMES[_was_phase])
			if to == "night" and _was_phase == DayClock.Phase.NIGHT:
				_say("note", "night finds him at %s, %s, %d tiles from the altar, falls in the dungeon %d" % [step_id, "in the light" if main.current_map == Config.MAP_SURFACE \
					and main.arenas.has(main.current_map) and main.arenas[main.current_map].in_light(main.player.sim_position) else "outside the light",
					Vector2(feet_cell()).distance_to(Vector2(main.worlds[Config.MAP_SURFACE].data.altar_rect.get_center())) if main.current_map == Config.MAP_SURFACE else -1.0, falls_down])
				finish("night")
				return
		var book: Collection = Collection.of(main.worlds[Config.MAP_SURFACE].data)
		if book != null and book.count() != _had_rows:
			_had_rows = book.count()
			_say("note", "collection %d: %s" % [_had_rows, ",".join(Config.COLLECTION_ENTRIES.map(func(row: Dictionary) -> StringName: return row["id"]).filter(book.has))])
		if main.current_map != _was_map:
			if main.current_map == Config.MAP_DUNGEON:
				_say("note", "down in the dungeon, at %s" % step_id)
				if to == "dungeon" or to == "weapon" and step_id in ["leader", "potions", "herbs"]:
					finish("down")
			_was_map = main.current_map
			_saw_new = true
		var f: BossFight = main.boss_fight() if not over and main.current_map == Config.MAP_DUNGEON else null
		if f != null and f.room != null and f.room.holds(main.player.sim_position):
			_was_in = true
			if to in ["leader", "night"]:
				finish("leader")

	## Which of the steps the line's words are of ("" = none; "?" = words this bot does not know).
	func _step_of(words: String) -> String:
		if words.is_empty():
			return ""
		for row: Array in [["stones", NamesKo.NEXT_STONES, NamesKo.NEXT_STONES_OPEN], ["axe", NamesKo.NEXT_AXE], ["logs", NamesKo.NEXT_LOGS, NamesKo.NEXT_LOGS_OPEN],
				["bench", NamesKo.NEXT_BENCH], ["put bench", NamesKo.NEXT_PLACE_BENCH, NamesKo.NEXT_PLACE_BENCH_OPEN, NamesKo.NEXT_PLACE_BENCH_GREEN],
				["iron", NamesKo.NEXT_ANVIL, NamesKo.NEXT_ANVIL_MINER, NamesKo.NEXT_ANVIL_BOUGHT], ["saw", NamesKo.NEXT_INPUT_PLANKS],
				["make anvil", NamesKo.NEXT_MAKE_ANVIL], ["put anvil", NamesKo.NEXT_PLACE, NamesKo.NEXT_PLACE_OPEN, NamesKo.NEXT_PLACE_GREEN],
				["weapon", NamesKo.NEXT_WEAPON, NamesKo.NEXT_WEAPON_BOUGHT], ["leader", NamesKo.NEXT_LEADER], ["herbs", NamesKo.NEXT_HERBS]]:
			var id: String = row[0]
			for template: String in row.slice(1):
				if _fits(words, template):
					return "potions" if id == "leader" and (_potions_first(main.hud.next_hint) or _potions_first(main.hud.next_hint_other)) else id
		if _fits(words, NamesKo.NEXT_INPUT):
			return "anvil logs" if words.contains(NamesKo.item(&"log")) else "anvil stones"
		return "?"

	## Whether the row under the leader's line (and what it says by turns with that) sends him for potions: it says so, or what the village has for him today stands where it would (Main._row_under).
	func _potions_first(row: String) -> bool:
		return _fits(row, NamesKo.HINT_POTIONS) or (_fits(row, NamesKo.HINT_ASKS) or _fits(row, NamesKo.HINT_LAMPS) or _fits(row, NamesKo.HINT_HERBS_TOO) or _fits(row, NamesKo.HINT_WHY_LEADER) or _of_brewing(row)) \
			and main.player.inventory.count_of(&"potion_healing") < Main.LEADER_POTIONS

	## Whether `row` is of making potions himself (Main._brew_says): it stands by turns with the advice to have them.
	static func _of_brewing(row: String) -> bool:
		return [NamesKo.HINT_BREW, NamesKo.HINT_BREW_PLACE, NamesKo.HINT_BREW_TABLE].any(func(words: String) -> bool: return _fits(row, words))

	## Whether `words` are `template` filled in.
	static func _fits(words: String, template: String) -> bool:
		var at: int = 0
		var first: bool = true
		for piece: String in template.replace("}", "{").split("{"):
			if not piece.is_empty() and not piece.is_valid_ascii_identifier():
				var found: int = words.find(piece, at)
				if found < 0 or first and found != 0:
					return false
				at = found + piece.length()
			first = false
		return true

	## What is on his screen now is seen: the ground the camera shows, whichever way it is turned; down in a dungeon only what no wall hides.
	func _look() -> void:
		var d: WorldData = data()
		if not seen.has(d.map_id):
			var none: PackedByteArray = []
			none.resize(d.size.x * d.size.y)
			seen[d.map_id] = none
		var mine: PackedByteArray = seen[d.map_id]
		var at: Vector2i = feet_cell()
		var rows: Array[Vector2i] = _rows()
		for i: int in rows.size():
			var y: int = at.y + _north + i
			if y < 0 or y >= d.size.y:
				continue
			for x: int in range(maxi(at.x + rows[i].x, 0), mini(at.x + rows[i].y + 1, d.size.x)):
				if mine[y * d.size.x + x] == 0 and (d.map_id == Config.MAP_SURFACE or _open_to(d, Vector2i(x, y))):
					mine[y * d.size.x + x] = 1
					_saw_new = true
		seen[d.map_id] = mine

	## Whether no wall is between him and the near side of tile `c`.
	func _open_to(d: WorldData, c: Vector2i) -> bool:
		var from: Vector2 = main.player.sim_position
		return Combat.line_clear(d, from, feet_at(c).move_toward(from, Config.TILE))

	var _north: int = 0
	var _shown: Array[Vector2i] = []
	var _shown_by: MapCam = null

	## Of the ground this map's camera shows round him: from how many tiles east of him to how many in each row of the map, the first _north rows from his.
	func _rows() -> Array[Vector2i]:
		var cam: MapCam = MapCam.of(data())
		if cam != _shown_by:
			_shown_by = cam
			_shown.clear()
			var view: Vector2 = cam.view_of(Vector2(480, 270))
			var ground: PackedVector2Array = ViewLog.ground(cam, view)
			var ends: Vector2 = Vector2(INF, -INF)
			for at: Vector2 in ground:
				ends = Vector2(minf(ends.x, at.y), maxf(ends.y, at.y))
			_north = ceili(ends.x)
			for y: int in range(_north, floori(ends.y) + 1):
				var row: Vector2 = ViewLog.row(ground, y)
				_shown.append(Vector2i(ceili(row.x), floori(row.y)))
			if ticks < LOOK_TICKS:
				var his: Vector2 = ViewLog.row(ground, 0.0)
				_say("note", "his screen shows %.1f tiles north, %.1f south, %.1f west and %.1f east of him%s" % [-ends.x, ends.y, -his.x, his.y,
					"" if cam.turns == 0 else ", its ground turned"])
		return _shown

	func _saw(c: Vector2i) -> bool:
		return knows or seen.has(data().map_id) and seen[data().map_id][c.y * data().size.x + c.x] == 1

	func _foe_near() -> bool:
		return main.player.vitals.alive() and main.arenas.has(main.current_map) and main.arenas[main.current_map].heretics.any(func(h: HereticSim) -> bool:
			return _alone_till.get(h.id, 0) <= ticks and _near(h))

	## Whether fire burns under him: thrown over a wall, by one he does not see, it is a fight too (the fighter goes round to him, or off it). A pool is not: it
	## lies there for good, and may be the way.
	func _on_fire() -> bool:
		return main.player.vitals.alive() and main.arenas.has(main.current_map) and main.arenas[main.current_map].fires.any(func(f: Arena.Fire) -> bool:
			return f.pos.distance_to(main.player.sim_position) <= f.radius)

	func _near(h: HereticSim) -> bool:
		return h.alive() and h.pos.distance_to(main.player.sim_position) < (HUNTED_PX if h.has_target else FOE_PX) and Combat.line_clear(data(), h.pos, main.player.sim_position)

	# --- what he does

	func _decide() -> String:
		_aims = Vector2i(-1, -1)
		if not main.player.vitals.alive():
			act = "down"
			return "wait:60"
		var drink: int = _slot(&"potion_healing")
		if main.player.vitals.hp <= DRINK_BELOW and drink > 0:
			act = "drink"
			return "select:%d;aim:off;use:2;wait:50" % drink
		var bag_script: String = _back_for_it()
		if not bag_script.is_empty():
			return bag_script
		match step_id:
			"stones":
				return _pick_up(func(id: StringName) -> bool: return Config.STONES.has(id), "stones")
			"axe":
				return _by_hand(&"axe")
			"logs", "anvil logs":
				return _fell()
			"bench":
				return _by_hand(&"workbench")
			"put bench":
				return _put(&"workbench", WorldData.PLACEABLE_WORKBENCH)
			"iron":
				return _dig(Walls.ORE_IRON) if main.player.class_id() == Mining.MINER_CLASS else _buy(&"ore_iron", 2 - main.player.inventory.count_of(&"ore_iron"))
			"anvil stones":
				return _pick_up(func(id: StringName) -> bool: return Config.STONES.has(id), "stones")
			"saw":
				return _at_station(WorldData.PLACEABLE_WORKBENCH, [&"planks"])
			"make anvil":
				return _at_station(WorldData.PLACEABLE_WORKBENCH, [&"anvil"])
			"put anvil":
				return _put(&"anvil", WorldData.PLACEABLE_ANVIL)
			"weapon":
				return _get_weapon()
			"potions":  # not back up for them once he is down
				var short: int = Main.LEADER_POTIONS - main.player.inventory.count_of(&"potion_healing")
				return _go_down() if main.current_map == Config.MAP_DUNGEON or main.world_shop() != null and main.world_shop().left_of(&"potion_healing") == 0 \
					else _buy(&"potion_healing", short)
			"herbs":
				if total.get("herbs", 0) + ticks - step_from > HERBS_FOR:
					return _go_down()
				return _pick_up(func(id: StringName) -> bool: return id == Config.HERBALIST_MATERIAL_ITEM, "herbs")
			"leader":
				return _go_down()
		return ""

	## His bag, where he fell.
	func _back_for_it() -> String:
		var near: Dictionary[Vector2i, int] = reachable(Soak.SEARCH_MAX)
		for c: Vector2i in near:
			if data().get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_BAG and bag_tries.get(c, 0) < BAG_TRIES:
				act = "his bag"
				bag_tries[c] = bag_tries.get(c, 0) + 1
				return "walkpath:%d,%d,3000%s" % [c.x, c.y, ";pick;wait:6".repeat(12)]
		return ""

	## Back to the surface first, for what is only there.
	func _up() -> String:
		act = "up"
		return _portal(WorldData.PLACEABLE_EXIT)

	func _go_down() -> String:
		act = "down there"
		return _portal(WorldData.PLACEABLE_ENTRANCE) if main.current_map == Config.MAP_SURFACE else _about()

	func _portal(value: int) -> String:
		var d: WorldData = data()
		var cells: Array[Vector2i] = []
		for i: int in d.layers[WorldData.Layer.PLACEABLE].size():
			var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
			if d.get_value(WorldData.Layer.PLACEABLE, c) == value and (_saw(c) or main.current_map != Config.MAP_SURFACE):
				cells.append(c)
		var plan: Array[Array] = approaches(cells, 1, reachable(Soak.SEARCH_MAX))
		if plan.is_empty():
			return _about()
		return "%s;pick;wait:90" % _walk(plan[0], 3000)

	## To where the most ground he has not had on his screen comes into view for the way there; down in a dungeon as _nearest_new says (what
	## walls hide would count for ever).
	func _about() -> String:
		act = "looks about"
		var d: WorldData = data()
		var near: Dictionary[Vector2i, int] = reachable(Soak.SEARCH_MAX)
		var rows: Array[Vector2i] = _rows()
		var best: Vector2i = Vector2i(-1, -1)
		var most: float = 0.0
		for c: Vector2i in near if d.map_id == Config.MAP_SURFACE else {} as Dictionary[Vector2i, int]:
			if c.x % LOOK_STEP != 0 or c.y % LOOK_STEP != 0 or near[c] < LOOK_STEP:
				continue
			var new: int = 0
			for i: int in range(0, rows.size(), 2):
				var y: int = c.y + _north + i
				if y >= 0 and y < d.size.y:
					for x: int in range(maxi(c.x + rows[i].x, 0), mini(c.x + rows[i].y + 1, d.size.x), 2):
						new += int(not _saw(Vector2i(x, y)))
			var worth: float = new / float(near[c] + LOOK_WAY)
			if worth > most:
				most = worth
				best = c
		if best.x < 0:
			best = _nearest_new(near)
		return "walkpath:%d,%d,%d" % [best.x, best.y, GLANCE_TICKS] if best.x >= 0 else ""

	## He has been in the leader's room, and finds back to it.
	var _was_in: bool = false
	## Sent to the leader, he goes back to a room of his he knows (the days' bot goes there by itself, or not at all: it would only fall).
	var goes_back: bool = true

	## The nearest floor he has not seen; a step towards the side the line names makes up for a step of the way there, or for most of one. Or the leader's room,
	## if he knows where it is: has the map in his head, has been there, or has seen all the floor there is.
	func _nearest_new(near: Dictionary[Vector2i, int]) -> Vector2i:
		var below: bool = main.current_map == Config.MAP_DUNGEON
		var f: BossFight = main.boss_fight() if below and step_id == "leader" else null
		var his: BossRoom.Layout = f.room if f != null else null
		var room: BossRoom.Layout = his if knows or way_down == "known" or goes_back and _was_in else null
		var side: Vector2 = _towards() if below and step_id in ["leader", "iron"] and way_down == "said" else Vector2.ZERO
		var best: Vector2i = Vector2i(-1, -1)
		if room != null and room.holds(main.player.sim_position):  # at the door of it he sleeps on
			return _up_to(f.sim.pos, near) if f.sim != null and f.sim.alive() and not f.sim.awake() and to == "end" and goes_back else best
		var least: float = INF
		for c: Vector2i in near:
			var cost: float = near[c] - side.dot(Vector2(c - feet_cell()))
			if cost < least and (room.holds(feet_at(c)) if room != null else not _saw(c)):
				least = cost
				best = c
		if best.x < 0 and room == null and his != null and goes_back and to == "end":
			_was_in = true  # all of it seen, so his room too
			return _nearest_new(near)
		return best

	## Of `near` the one nearest to `at` (px).
	func _up_to(at: Vector2, near: Dictionary[Vector2i, int]) -> Vector2i:
		var best: Vector2i = Vector2i(-1, -1)
		for c: Vector2i in near:
			if best.x < 0 or feet_at(c).distance_squared_to(at) < feet_at(best).distance_squared_to(at):
				best = c
		return best

	var _side: Vector2 = Vector2.ZERO
	var _side_for: String = ""
	var _saw_new: bool = true

	## The side the line named when he last saw new ground. It changes as he goes by a room, and would send him to and fro between two places far off.
	func _towards() -> Vector2:
		var came: bool = main.current_map != act_map  # just down: the line may still be the one from up there
		if _saw_new or came or _side_for != step_id:
			_side = side_said(step_words)
			_side_for = step_id
			_saw_new = came
		return _side

	## The side the line's words name as the picture shows it (NamesKo.side), of the map (ZERO: none).
	static func side_said(words: String) -> Vector2:
		var said: int = -1
		for way: int in 8:
			if words.contains(NamesKo.side(way)) and (said < 0 or NamesKo.side(way).length() > NamesKo.side(said).length()):  # "남동쪽" has "동쪽" in it
				said = way
		return Vector2.ZERO if said < 0 else Vector2.from_angle(said * PI / 4.0)

	func _walk(plan: Array, limit: int = 1800) -> String:
		var n: Vector2i = plan[0]
		_aims = plan[1]
		return "walkpath:%d,%d,%d;aimat:%d,%d;wait:3" % [n.x, n.y, limit, _aims.x, _aims.y]

	## Picks up the nearest few of what `wanted` takes.
	func _pick_up(wanted: Callable, what: String) -> String:
		if main.current_map != Config.MAP_SURFACE:
			return _up()
		act = what
		var d: WorldData = data()
		var cells: Array[Vector2i] = WorldItems.gatherable_cells(d).filter(func(c: Vector2i) -> bool:
			return _saw(c) and not not_there.has(c) and wanted.call(WorldItems.gatherable_at(d, c)))
		var plan: Array[Array] = approaches(cells, 1, reachable(Soak.SEARCH_MAX))
		if plan.is_empty():
			return _about()
		if _tries_on(plan[0]):
			return "wait:5"
		return "%s;pick;wait:10" % _walk(plan[0])

	## Counts how often he has gone for `c`: after PICKS it is not there for him.
	func _tries_on(plan: Array) -> bool:
		var c: Vector2i = plan[1]
		_tries = _tries + 1 if c == _last else 1
		_last = c
		if _tries > PICKS:
			not_there[c] = true
			_say("note", "gives up on %d,%d for %s" % [c.x, c.y, act])
			_tries = 0
			return true
		return false

	var _last: Vector2i = Vector2i(-1, -1)

	func _fell() -> String:
		if main.current_map != Config.MAP_SURFACE:
			return _up()
		act = "fells"
		var slot: String = _hand(&"axe")
		if slot.is_empty():
			return ""
		var d: WorldData = data()
		var trees: Array[Vector2i] = Forest.tree_cells(d).filter(func(c: Vector2i) -> bool: return _saw(c) and not not_there.has(c))
		var plan: Array[Array] = approaches(trees, 1, reachable(Soak.SEARCH_MAX))
		if plan.is_empty():
			return _about()
		if _tries_on(plan[0]):
			return "wait:5"
		return "%s;%suse:300;wait:20;pick:5" % [_walk(plan[0]), slot]

	func _by_hand(id: StringName) -> String:
		act = "hand"
		if not main.crafting_open():
			main.toggle_hand()
		return "wait:20;craft:%s;wait:40;tab;wait:5" % id

	## Puts station `id` down: on the nearest ground to the altar that takes it.
	func _put(id: StringName, value: int) -> String:
		if main.current_map != Config.MAP_SURFACE:
			return _up()
		act = "puts down"
		var slot: String = _hand(id)
		var d: WorldData = data()
		var home: Vector2i = d.altar_rect.get_center()
		var best: Array = []
		var least: float = INF
		var near: Dictionary[Vector2i, int] = reachable(Soak.SEARCH_MAX)
		for c: Vector2i in near:
			for off: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
				var far: float = c.distance_to(home) + near[c] * 0.2
				if far < least and not not_there.has(c + off) and WorldItems.place_refusal(d, feet_at(c), value, c + off).is_empty():
					least = far
					best = [c, c + off]
		if best.is_empty() or slot.is_empty():
			return ""
		if _tries_on(best):
			return "wait:5"
		return "%s;%suse:2;wait:30" % [_walk(best, 3000), slot]

	func _at_station(value: int, rows: Array[StringName]) -> String:
		if main.current_map != Config.MAP_SURFACE:
			return _up()
		act = "makes"
		var d: WorldData = data()
		var cells: Array[Vector2i] = []
		for i: int in d.layers[WorldData.Layer.PLACEABLE].size():
			if d.layers[WorldData.Layer.PLACEABLE][i] == value:
				cells.append(Vector2i(i % d.size.x, i / d.size.x))
		var plan: Array[Array] = approaches(cells, 1, reachable(Soak.SEARCH_MAX))
		if plan.is_empty():
			return ""
		var out: String = "%s;tab;wait:20" % _walk(plan[0], 3000)
		for id: StringName in rows:
			out += ";craft:%s;wait:20" % id
		return out + ";tab;wait:5"

	## Goes to the merchant for `count` of `id`; short of money he sells what the steps ahead do not need, and gathers what sells.
	func _buy(id: StringName, count: int) -> String:
		if main.current_map != Config.MAP_SURFACE:
			return _up()
		var inv: Inventory = main.player.inventory
		var short: int = Shop.price_of(id) * count - Shop.money_in(inv)
		var goods: int = 0
		var sells: PackedStringArray = []
		for i: int in inv.size():
			var spare: int = _spare(inv, i)
			if spare > 0 and goods < short:
				goods += spare * Shop.pays_for_stack(inv.stack_at(i))
				sells.append(";".join(range(spare).map(func(_n: int) -> String: return "sell:%d;wait:6" % (i + 1))))
		if goods < short:
			return _earn()
		var m: Vector2i = Merchant.tile_of(data())
		if m.x < 0 or not _saw(m):
			return _about()
		if main.world_progress() != null and main.current_world().data != null and Shop.offer_of(id) == null:
			return ""
		if main.world_shop() != null and main.world_shop().left_of(id) == 0:
			if act != "waits for the merchant":
				_say("note", "the merchant has no more %s" % id)
			act = "waits for the merchant"
			return "wait:120"
		act = "buys"
		var plan: Array[Array] = approaches([m] as Array[Vector2i], 1, reachable(Soak.SEARCH_MAX))
		if plan.is_empty():
			return ""
		var row: int = Shop.offers().find_custom(func(o: Shop.Offer) -> bool: return o.item == id) + 1
		var out: String = "%s;pick;wait:20" % _walk(plan[0], 3000)
		if not sells.is_empty():
			out += ";" + ";".join(sells)
		for i: int in count:
			out += ";buy:%d;wait:10" % row
		return out + ";tab;wait:5"

	## How many of the stack in slot `i` he can do without: what the anvil and the weapon take stays.
	func _spare(inv: Inventory, i: int) -> int:
		var s: ItemStack = inv.stack_at(i)
		if s == null or not Shop.sell_refusal(inv, i, false, main.world_progress()).is_empty() or Gear.base(s.id) == Combat.class_weapon(main.player.class_id()):
			return 0
		var before_anvil: bool = not main.player.inventory.seen.has(Crafting.ANVIL)  # the line may send him for the weapon first
		var keep: int = 0
		if Config.STONES.has(s.id):
			keep = 10 if before_anvil else 0
		elif s.id == &"log":
			keep = 1 if before_anvil else 0
		elif s.id in [&"planks", &"ore_iron", &"ore_copper", &"ingot_iron", &"ingot_copper"]:
			keep = 99
		elif s.id == &"potion_healing":
			keep = 99
		elif s.id == Config.HERBALIST_MATERIAL_ITEM and (step_id in ["potions", "herbs"] or total.has("potions") or total.has("herbs")):  # with the potions the line speaks of them too (NamesKo.hint_herbs_too)
			keep = Main.herbs_for(main.player.class_id())
		if Config.STONES.has(s.id):  # any stone will do: those of the slots before this one first
			for j: int in i:
				keep -= inv.stack_at(j).count if inv.stack_at(j) != null and Config.STONES.has(inv.stack_at(j).id) else 0
		return clampi(s.count - maxi(keep, 0), 0, s.count)

	## What sells and is nearest: a tree (two each a log), or whatever lies about.
	func _earn() -> String:
		var had: String = act
		var d: WorldData = data()
		var near: Dictionary[Vector2i, int] = reachable(Soak.SEARCH_MAX)
		var cells: Array[Vector2i] = WorldItems.gatherable_cells(d).filter(func(c: Vector2i) -> bool:
			return _saw(c) and not not_there.has(c) and Shop.pays_for(WorldItems.gatherable_at(d, c)) > 0)
		var lying: Array[Array] = approaches(cells, 1, near)
		var trees: Array[Array] = approaches(Forest.tree_cells(d).filter(func(c: Vector2i) -> bool: return _saw(c) and not not_there.has(c)), 1, near)
		if lying.is_empty() and trees.is_empty():
			return _about()
		act = had
		if lying.is_empty() or not trees.is_empty() and _far(trees[0], near) < _far(lying[0], near) and not _hand(&"axe").is_empty():
			var out: String = _fell()
			act = "earns (trees)"
			return out
		var got: String = _pick_up(func(id: StringName) -> bool: return Shop.pays_for(id) > 0, "earns")
		return got

	static func _far(plan: Array, near: Dictionary[Vector2i, int]) -> int:
		var from: Vector2i = plan[0]
		return near[from]

	## The weapon the line asks for: made if all of it is in the bag, else bought.
	func _get_weapon() -> String:
		var want: StringName = Main.weapon_wanted(main.player.inventory, main.player.class_id())
		if want.is_empty():
			return ""
		var inv: Inventory = main.player.inventory
		var r: Crafting.Recipe = Crafting.recipe(want)
		var makes: Array[StringName] = []
		var all: bool = r != null
		if r != null:
			for ing: Crafting.Ingredient in r.inputs:
				var id: StringName = ing.item
				for n: int in maxi(ing.count - inv.count_of(id), 0):
					var from: StringName = {&"ingot_iron": &"ore_iron", &"ingot_copper": &"ore_copper"}.get(id, &"")
					all = all and not from.is_empty() and inv.count_of(from) > n
					makes.append(id)
		if all:
			makes.append(want)
			return _at_station(WorldData.PLACEABLE_ANVIL, makes)
		if main.player.class_id() == Mining.MINER_CLASS and main.current_map == Config.MAP_DUNGEON:
			return _dig(Walls.ORE_IRON)
		return _buy(want, 1)

	## The miner: down, and the nearest of that ore he has seen.
	func _dig(ore: int) -> String:
		if main.current_map == Config.MAP_SURFACE:
			return _go_down()
		act = "digs"
		var d: WorldData = data()
		var ores: Array[Vector2i] = []
		for i: int in d.size.x * d.size.y:
			var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
			if Walls.ore_at(d, c) == ore and _saw(c) and not not_there.has(c):
				ores.append(c)
		var plan: Array[Array] = hits(ores, 1, reachable(Soak.SEARCH_MAX))
		if plan.is_empty():
			return _about()
		if _tries_on(plan[0]):
			return "wait:5"
		return "%s;%suse:240;wait:10;pick:3" % [_walk(plan[0], 3000), _hand(&"pickaxe")]

	# --- his bag

	## The hotbar slot (1 = the first) `id` is in, moved there out of the bag if need be, as a person drags it (0: he has none).
	func _slot(id: StringName) -> int:
		var inv: Inventory = main.player.inventory
		for i: int in inv.size():
			var s: ItemStack = inv.stack_at(i)
			if s == null or s.id != id:
				continue
			if i < Config.HOTBAR_SLOTS:
				return i + 1
			for h: int in Config.HOTBAR_SLOTS:
				var o: ItemStack = inv.stack_at(h)
				if o == null or not Config.WEAPON_ATTACKS.has(o.id) and o.id != &"axe":
					inv.move(i, h)
					return h + 1
		return 0

	func _hand(id: StringName) -> String:
		var slot: int = _slot(id)
		if slot == 0 and Gear.tier("%s_t1" % id) > 0:
			slot = _slot(StringName("%s_t1" % id))
		return "select:%d;" % slot if slot > 0 else ""
