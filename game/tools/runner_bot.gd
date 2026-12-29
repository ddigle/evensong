extends "res://tools/fight_bot.gd"
## The last one of a fight who runs for help in the first dungeon (Runner, Config.RUNNER_*): one player alone goes from one heretic to the nearest next for
## so many minutes while the dungeon fills by itself, and after whoever runs. He is well again with full bottles when nobody has been after him for five
## seconds, and comes in anew when he falls; his gear is mended every minute and there is no boss. (A person digs, loots and rests between: fewer fights an hour.)
##   godot --headless --path game --script res://tools/runner_bot.gd -- (fight_bot.gd's flags) [--run=on|off] [--minutes=10] [--maps=old|new]
## A line a play: the fights, how often one ran, was caught, came to the other, turned round, how many he called; how often the player fell, and how often
## within a minute of a run. (The frame's own "won" says nothing here.)

const REST_TICKS: int = 5 * 60
const AFTER_TICKS: int = 60 * 60

var _runs: bool = true
var _minutes: int = 10
var _in: Vector2 = Vector2.ZERO
var _t: int = 0
var _quiet: int = 0
var _fights: int = 0
var _fell: int = 0
var _fell_after: int = 0
var _ran: int = 0
var _ran_at: int = -AFTER_TICKS


func title() -> String:
	return "runner"


func own_flag(flag: String, value: String) -> bool:
	match flag:
		"--run":
			_runs = value == "on"
			return value in ["on", "off"]
		"--minutes":
			_minutes = value.to_int()
			return _minutes > 0
		"--maps":
			Village.new_kind = Village.Kind.RIVER if value == "new" else Village.Kind.OAK  # a new map brings the wide dungeons
			return value in ["old", "new"]
	return false


func map() -> int:
	return Config.MAP_DUNGEON


func set_up(a: Arena, p: Player, world_seed: int) -> String:
	max_seconds = _minutes * 60
	_in = p.sim_position
	_t = 0
	_quiet = 0
	_fights = 0
	_fell = 0
	_fell_after = 0
	_ran = 0
	_ran_at = -AFTER_TICKS
	a.boss = null  # his room is on the way to some
	a.runner = Runner.new() if _runs else null
	a.rng.seed = world_seed
	a.spawning = true
	return ""


func each_tick(a: Arena, bot: PlayerBot) -> void:
	var p: Player = bot.player()
	_t += 1
	bot.way_tiles = 8000
	bot.first = a.runner.him if a.runner != null else null
	if a.stat("runners") > _ran:
		_ran = a.stat("runners")
		_ran_at = _t
	if a.heretics.any(func(h: HereticSim) -> bool: return h.alive() and (h.has_target or h.errand)):
		_fights += int(_quiet >= REST_TICKS)
		_quiet = 0
	else:
		_quiet += 1
	if not p.vitals.alive():
		_fell += 1
		if _t - _ran_at < AFTER_TICKS:
			_fell_after += 1
			_ran_at = -AFTER_TICKS
		p.revive_now()
		p.teleport(_in)
		_quiet = REST_TICKS
	if _quiet >= REST_TICKS:
		p.vitals.hp = Config.PLAYER_HP_MAX
		p.inventory.add(&"potion_healing", maxi(potions - p.inventory.count_of(&"potion_healing"), 0))
	if _t % 3600 == 0:
		for st: ItemStack in [p.inventory.armor, p.inventory.selected_stack()]:
			if st != null:
				st.durability = st.max_durability()
	if _t == max_seconds * Config.NET_TICK_RATE:
		print("EVENSONG_RUNNER %s %d min: fights %d, ran %d, caught %d, came %d (called %d), turned %d; fell %d, %d within a minute of a run; killed %d" % [p.class_id(), _minutes, _fights, _ran,
			a.stat("runners_caught"), a.stat("runners_came"), a.stat("runners_called"), a.stat("runners_turned"), _fell, _fell_after, a.stat("killed")])


func won(_a: Arena) -> bool:
	return false


## He comes in anew.
func lost(_p: Player) -> bool:
	return false
