extends "res://tools/fight_bot.gd"
## The roaming pack of the second dungeon (Roamers, Config.ROAM) and one player alone, or his way down there:
##   godot --headless --path game --script res://tools/roam_bot.gd -- --maps=new (and fight_bot.gd's flags)
## he comes down and goes to the pack once it is there: won, its leader is dead and nobody is after him. Nobody else is about and the saint does not breathe. A world without a pack
## stops the run (the old dungeon has none). A line ends with the blows he took, when somebody first saw him or was hurt (seconds; -1: never) and how many
## are left (its seconds hold the way there: the fight is from met on); and
##   ... -- --walk --maps=new
## from where he comes down to the room of the ambush, with all that lives there (the saint asleep): won, he stands in it, whoever is still
## after him. He fights whom he sees and goes on; one run in three meets nobody (met=-1.0).

const WAY_FAR: int = 20000  # the largest map is 12,288 tiles: short of them he finds no way from end to end, and stands there

var walk: bool = false
var _ticks: int = 0
var _met: float = -1.0
var _lead: HereticSim = null
var _player: Player = null


func own_flag(flag: String, _value: String) -> bool:
	walk = walk or flag == "--walk"
	return flag == "--walk"


func title() -> String:
	return "walk2" if walk else "roam"


func map() -> int:
	return Config.MAP_DUNGEON2


func set_up(a: Arena, p: Player, _world_seed: int) -> String:
	max_seconds = maxi(max_seconds, 300)
	_ticks = 0
	_met = -1.0
	_lead = null
	_player = p
	a.spawning = true
	if walk:
		return "" if a.ambush != null and not a.ambush.places.is_empty() else "no ambush"
	a.boss = null
	a.chapel = null
	a.ambush = null
	a.breath = null
	if a.roamers == null or a.roamers.stops.size() < 2:
		return "no pack"
	return "" if range(a.roamers.stops.size()).any(func(i: int) -> bool: return a.roamers.bears(a, i)) else "no room for it"


func each_tick(a: Arena, bot: PlayerBot) -> void:
	_ticks += 1
	bot.way_tiles = WAY_FAR
	if walk:
		bot.stay = Arena.spawn_feet(a.ambush.places[0].floor.get_center())
		bot.seeks_from = max_seconds * Config.NET_TICK_RATE
	else:
		a.spawn_timer = 1  # nobody but the pack
		if _lead == null:
			_lead = a.roamers.lead
	if _met < 0.0 and a.heretics.any(func(h: HereticSim) -> bool: return h.has_target or h.hp < h.max_hp()):
		_met = _ticks / float(Config.NET_TICK_RATE)
	bot.fight.note = "blows=%d met=%.1f left=%d" % [bot.player().blows_taken, _met, a.heretics.filter(func(h: HereticSim) -> bool: return h.alive()).size()]


func won(a: Arena) -> bool:
	return a.ambush.places[0].floor.has_point(Aim.feet_cell(_player.sim_position)) if walk else _lead != null and not _lead.alive() \
		and not a.heretics.any(func(h: HereticSim) -> bool: return h.alive() and h.has_target)
