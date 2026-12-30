extends "res://tools/fight_bot.gd"
## What an hour of fighting costs one player alone, in the first dungeon, the second or above ground at night: he goes from one foe to the nearest next, whoever
## the game sends (its own cap, pace and elites). Fallen, he starts again whole and with his potions where he came in, as one does who walks back from the
## village (that walk takes no time here); with --stays where he fell, amid those who felled him, who then do it again: the tables up to 2026-12-30. Nobody digs, picks up or rests in between, so an
## hour here holds more fights than a person's: what each foe costs is the number to take along.
##   godot --headless --path game --script res://tools/hour_bot.gd -- [--where=dungeon|dungeon2|night] [--minutes=20] [--taunts] [--no-pack] [--no-roof] [--stays] (and fight_bot.gd's flags)
## Its lines end with the wear of his weapon (a point a swing or a skill of it, hit or miss) and of each piece he wears (a point a hit), without what a fall costs, how many fell,
## how many of those were elites and how many of them left iron, how often he fell and what he drank (no more than his potions a life: what he lost, `taken`, is the cost of a foe), and
## what the deeds of his class's page of the collection came to (deeds=row:count of it, @ the second it was full, where the count ends). --taunts: a paladin
## taunts whenever he can and somebody is near (left to himself he never does, alone). --no-pack: the second dungeon without its roaming pack (packs= how many
## came/saw him/felled him, each once): others take its places, so the difference is that between the pack and them. Not an hour's: a full deed's count (its second is the number), and the
## herbalist's throws and poisoned, which end with the bottles brought (--poison; a fall fills the healing ones only): count those by the bottle.
## --no-roof: the first dungeon without its loose roof (roof= how often it fell, on how many foes, on him). He keeps from under it and never lures anybody there.

const PLACES: Dictionary[String, int] = {"dungeon": Config.MAP_DUNGEON, "dungeon2": Config.MAP_DUNGEON2, "night": Config.MAP_SURFACE}
const WAY_FAR: int = 20000  # the largest map is 12,288 tiles: short of them he finds no way from end to end, and stands there

var where: String = "dungeon"
var minutes: int = 20
var taunts: bool = false
var no_pack: bool = false
var no_roof: bool = false
var stays: bool = false
var _player: Player
var _worn: Dictionary[ItemStack, int] = {}
var _wear: Dictionary[ItemStack, int] = {}
var _dead: Dictionary[int, bool] = {}
var _killed: int = 0
var _elites: int = 0
var _fell: int = 0
var _kinds: Dictionary[String, int] = {}
var _drunk: int = 0
var _start: Vector2 = Vector2.ZERO
## The number of the pack that saw him last and of the one that felled him last, and how many did.
var _met_pack: int = 0
var _lost_pack: int = 0
var _met: int = 0
var _lost: int = 0
var _bottles: int = 0
var _ticks: int = 0
var _full: Dictionary[int, int] = {}  # a row of his page: the second it was full


func own_flag(flag: String, value: String) -> bool:
	match flag:
		"--where":
			where = value
			return PLACES.has(value)
		"--minutes":
			minutes = value.to_int()
			max_seconds = minutes * 60
			return minutes > 0
		"--no-pack":
			no_pack = true
			return true
		"--no-roof":
			no_roof = true
		"--stays":
			stays = true
			return true
		"--taunts":
			taunts = true
			return true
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
	_ticks = 0
	_full.clear()
	a.spawning = true
	a.boss = null  # his room is on the way to some
	a.chapel = null  # and these have bots of their own
	a.ambush = null
	if no_pack:
		a.roamers = null
	if no_roof:
		a.roof = null
	a.data.drop_serial = 1 + world_seed * 1000  # which elites leave iron goes by the drops' serials, and only elites drop here: every seed would see the same few
	if where == "night":
		if a.spawn_cells.is_empty():
			return "no ash"
		p.teleport(Arena.spawn_feet(a.spawn_cells[a.spawn_cells.size() / 2]))  # out by the ash, as elite_income.gd
	_start = p.sim_position
	_met_pack = 0
	_lost_pack = 0
	_met = 0
	_lost = 0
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
	bot.taunts = "ready" if taunts else "never"
	_ticks += 1
	for i: int in _page():
		var need: int = Collection.row_at(i)["count"]
		if not _full.has(i) and _player.data.collection.count_at(i) >= need:
			_full[i] = _ticks / Config.NET_TICK_RATE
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
	var seen: bool = _pack_has_him(a)
	if seen and a.roamers.packs != _met_pack:
		_met_pack = a.roamers.packs
		_met += 1
	var bottles: int = _player.inventory.count_of(&"potion_healing")
	_drunk += maxi(_bottles - bottles, 0)
	_bottles = bottles
	if not _player.vitals.alive():
		_fell += 1
		if seen and a.roamers.packs != _lost_pack:
			_lost_pack = a.roamers.packs
			_lost += 1
		_player.revive_now()
		if not stays:
			bot.set_down(_start)
		_player.vitals.hp = Config.PLAYER_HP_MAX
		_player.inventory.add(&"potion_healing", potions - bottles)
		_bottles = potions
	bot.fight.note = "worn=%s killed=%d elites=%d iron=%d fell=%d drunk=%d packs=%d/%d/%d roof=%d/%d/%d kinds=%s deeds=%s" % ["/".join(_wear.values().map(func(n: int) -> String: return str(n))), _killed,
		_elites, a.stat("elite_iron"), _fell, _drunk, a.stat("roaming_packs"), _met, _lost, a.stat("roof_falls"), a.stat("roof_foes"), a.stat("roof_players"), ",".join(_kinds.keys().map(func(k: String) -> String: return "%s:%d" % [k, _kinds[k]])),
		",".join(_page().map(func(i: int) -> String: return "%s:%d%s" % [Collection.id_at(i), _player.data.collection.count_at(i), "@%d" % _full[i] if _full.has(i) else ""]))]


## Whether one of the roaming pack is after him.
func _pack_has_him(a: Arena) -> bool:
	return a.roamers != null and a.roamers.lead != null and ([a.roamers.lead] + a.roamers.others + a.roamers.called).any(func(h: HereticSim) -> bool: return h.alive() and h.has_target)


## The rows of his class's page that count what he does.
func _page() -> Array:
	return Array(Collection.page_rows(_player.class_id())).filter(func(i: int) -> bool: return Collection.row_at(i)["how"] == "deed")


func won(_a: Arena) -> bool:
	return false


func lost(_p: Player) -> bool:
	return false
