extends "res://tools/fight_bot.gd"
## What an hour of fighting costs one player alone, in the first dungeon, the second or above ground at night: he goes from one foe to the nearest next, whoever
## the game sends (its own cap, pace and elites), and starts again whole and with his potions where he fell. Nobody digs, picks up or rests in between, so an
## hour here holds more fights than a person's: what each foe costs is the number to take along.
##   godot --headless --path game --script res://tools/hour_bot.gd -- [--where=dungeon|dungeon2|night] [--minutes=20] (and fight_bot.gd's flags)
## Its lines end with the wear of his weapon (a point a swing or a skill of it, hit or miss) and of each piece he wears (a point a hit), without what a fall costs, how many fell,
## how many of those were elites and how many of them left iron, how often he fell and what he drank (no more than his potions a life: what he lost, `taken`, is the cost of a foe).

const PLACES: Dictionary[String, int] = {"dungeon": Config.MAP_DUNGEON, "dungeon2": Config.MAP_DUNGEON2, "night": Config.MAP_SURFACE}
const WAY_FAR: int = 8000

var where: String = "dungeon"
var minutes: int = 20
var _player: Player
var _worn: Dictionary[ItemStack, int] = {}
var _wear: Dictionary[ItemStack, int] = {}
var _dead: Dictionary[int, bool] = {}
var _killed: int = 0
var _elites: int = 0
var _fell: int = 0
var _kinds: Dictionary[String, int] = {}
var _drunk: int = 0
var _bottles: int = 0


func own_flag(flag: String, value: String) -> bool:
	match flag:
		"--where":
			where = value
			return PLACES.has(value)
		"--minutes":
			minutes = value.to_int()
			max_seconds = minutes * 60
			return minutes > 0
	return false


func title() -> String:
	return "%dmin@%s" % [minutes, where]


func map() -> int:
	return PLACES[where]


func set_up(a: Arena, p: Player, world_seed: int) -> String:
	max_seconds = minutes * 60
	_player = p
	_worn.clear()
	_wear.clear()
	_dead.clear()
	_killed = 0
	_elites = 0
	_kinds.clear()
	_fell = 0
	_drunk = 0
	_bottles = potions
	a.spawning = true
	a.boss = null  # his room is on the way to some
	a.chapel = null  # and these have bots of their own
	a.ambush = null
	a.data.drop_serial = 1 + world_seed * 1000  # which elites leave iron goes by the drops' serials, and only elites drop here: every seed would see the same few
	if where == "night":
		if a.spawn_cells.is_empty():
			return "no ash"
		p.teleport(Arena.spawn_feet(a.spawn_cells[a.spawn_cells.size() / 2]))  # out by the ash, as elite_income.gd
	for s: ItemStack in _gear():
		_worn[s] = s.durability
		_wear[s] = 0
	return ""


func _gear() -> Array[ItemStack]:
	var out: Array[ItemStack] = [_player.inventory.stack_at(PlayerBot.slot_of(_player.inventory, Combat.class_weapon(_player.class_id())))]
	for i: int in _player.inventory.hotbar_size:
		var s: ItemStack = _player.inventory.stack_at(i)
		if s != null and s.id != Combat.class_weapon(_player.class_id()) and Gear.base(s.id) == Combat.class_weapon(_player.class_id()):
			out[0] = s
	out.append(_player.inventory.armor)
	out.append_array(_player.inventory.worn)
	return out.filter(func(s: ItemStack) -> bool: return s != null and s.max_durability() > 0)


func each_tick(a: Arena, bot: PlayerBot) -> void:
	bot.way_tiles = WAY_FAR
	bot.roams = true
	for s: ItemStack in _wear:
		_wear[s] += _worn[s] - s.durability
		if s.durability * 4 < s.max_durability():  # as if mended
			s.durability = s.max_durability()
		_worn[s] = s.durability
	for h: HereticSim in a.heretics:
		if h.alive():
			_dead.erase(h.id)  # a priest had it up again
		elif not _dead.has(h.id):
			_dead[h.id] = true
			if h.killer != _player.get_instance_id():
				continue  # it burst by itself, or fell to one that did
			_killed += 1
			_elites += int(h.elite)
			if h.elite:
				var what: String = "%s%s" % [h.kind, "*" if h.trick else ""]
				_kinds[what] = _kinds.get(what, 0) + 1
	var bottles: int = _player.inventory.count_of(&"potion_healing")
	_drunk += maxi(_bottles - bottles, 0)
	_bottles = bottles
	if not _player.vitals.alive():
		_fell += 1
		_player.revive_now()
		_player.vitals.hp = Config.PLAYER_HP_MAX
		_player.inventory.add(&"potion_healing", potions - bottles)
		_bottles = potions
	bot.fight.note = "worn=%s killed=%d elites=%d iron=%d fell=%d drunk=%d kinds=%s" % ["/".join(_wear.values().map(func(n: int) -> String: return str(n))), _killed,
		_elites, a.stat("elite_iron"), _fell, _drunk, ",".join(_kinds.keys().map(func(k: String) -> String: return "%s:%d" % [k, _kinds[k]]))]


func won(_a: Arena) -> bool:
	return false


func lost(_p: Player) -> bool:
	return false
