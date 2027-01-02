extends "res://tools/fight_bot.gd"
## What an hour of fighting costs one player alone, in the first dungeon, the second, the third or above ground at night: he goes from one foe to the nearest next, whoever
## the game sends (its own cap, pace and elites). Fallen, he starts again whole and with his potions where he came in, as one does who walks back from the
## village (that walk takes no time here; at night the middle of the ash); with --stays where he fell, amid those who felled him, who then do it again: the tables up to 2026-12-30. Nobody digs, picks up or rests in between, so an
## hour here holds more fights than a person's: what each foe costs is the number to take along.
##   godot --headless --path game --script res://tools/hour_bot.gd -- [--where=dungeon|dungeon2|dungeon3|night] [--minutes=20] [--no-pack] [--no-roof] [--stays] [--hears=leaves|drinks] [--mixed=none|knife] (and fight_bot.gd's flags)
## Its lines end with the wear of his weapon (a point a swing or a skill of it, hit or miss) and of each piece he wears (a point a hit), without what a fall costs, how many fell,
## how many of those were elites and how many of them left iron, how often he fell and what he drank (no more than his potions a life: what he lost, `taken`, is the cost of a foe), and
## what the deeds of his class's page of the collection came to (deeds=row:count of it, @ the second it was full, where the count ends).
## --no-pack: the second dungeon without its roaming pack (packs= how many
## came/saw him/he fell to amid it, each once; met=each that saw him: seconds from then to its end@the health he had then~heard:its end, which is what felled him, beaten: its leader fell
## and the rest never felled him, or open: neither): others take its places, so the difference is that between the pack and them. Not an hour's: a full deed's count (its second is the number), and the
## herbalist's throws and poisoned, which end with the bottles brought (--poison; a fall fills the healing ones only): count those by the bottle.
## --hears: what he does while a pack growls within hearing and is not after him yet (its leader as it walks, every 4 s: SfxEars; the screen says so only the
## first time): leaves = he goes round it to a place it does not see, AWAY_PX farther from it than he is, stays there till it is quiet or
## comes near, and fights only who comes at him; drinks = a potion at HEARD_DRINKS rather than at 50 (a herbalist, whose own gives 50: at 55). Without
## it he goes on as if he heard nothing. ~ in met= is how long before a pack saw him he
## first and last heard it (seconds; ~-: he did not), hear= how many packs he heard, the seconds he kept away from one and the bottles he drank at more than 50.
## Whoever is after him he fights first.
## --mixed: a day on which that kind of the first dungeon's stands among the second's (MixedDay), none = a day without. Without the flag it is as the world has it,
## and a third of the worlds begin on such a day; mixed= the kind that was there:how many of them he felled.
## by= what he lost to each thing that hurts as the arena names it (a kind's blow, fire_hits, burst_hits, roof..; what put him down has all he lost in that tick),
## downs= how often each put him down.
## --no-roof: the first dungeon without its loose roof (roof= how often it fell, on how many foes, on him). He keeps from under it and never lures anybody there.

const PLACES: Dictionary[String, int] = {"dungeon": Config.MAP_DUNGEON, "dungeon2": Config.MAP_DUNGEON2, "dungeon3": Config.MAP_DUNGEON3, "night": Config.MAP_SURFACE}
const WAY_FAR: int = 20000  # the largest map is 12,288 tiles: short of them he finds no way from end to end, and stands there

var where: String = "dungeon"
var minutes: int = 20
var no_pack: bool = false
var no_roof: bool = false
var stays: bool = false
var hears: String = ""
var mixed: StringName = &""
var _player: Player
var _worn: Dictionary[ItemStack, int] = {}
var _wear: Dictionary[ItemStack, int] = {}
var _dead: Dictionary[int, bool] = {}
var _killed: int = 0
var _elites: int = 0
var _fell: int = 0
var _kinds: Dictionary[String, int] = {}
var _drunk: int = 0
var _mixed_is: StringName = &""
var _of_mixed: int = 0
var _by: Dictionary[StringName, int] = {}
var _downs: Dictionary[StringName, int] = {}
var _taken: int = 0
var _start: Vector2 = Vector2.ZERO
var _of_pack: Dictionary[int, int] = {}  # those of the roaming packs, by their pack's number
var _met: Dictionary[int, Pack] = {}
var _beaten: int = 0

## A pack's growl counts this long (they stand a while in each room and are silent), and so often he looks for a better place.
const HEARD_TICKS: int = 8 * 60
const LOOKS_AGAIN: int = 2 * 60
const HEARD_DRINKS: int = 75
const AWAY_PX: float = 10.0 * Config.TILE
const NEAR_PX: float = 12.0 * Config.TILE
var _heard: Dictionary[int, Vector2i] = {}  # by the pack's number: the ticks of its first growl he heard and of the last
var _early: int = 0
var _hp_was: int = 0
var _heard_last: int = -HEARD_TICKS
const LOST_SIGHT: int = 10 * 60  # so long none of a pack after him: the next time is another meeting


## A roaming pack that has been after him.
class Pack:
	extends RefCounted
	var since: int = 0  # this meeting, and the health he had then
	var hp: int = 0
	var last: int = 0
	var heard: Vector2i = Vector2i(-1, -1)  # ticks from the first growl he heard of it to `since`, and from the last (-1: he heard none)
	var end: String = ""  # how it ended: what felled him amid them, or beaten (its leader is dead)
	var took: int = 0  # ticks from `since` to it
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
			return true
		"--hears":
			hears = value
			return value in ["leaves", "drinks"]
		"--mixed":
			mixed = StringName(value)
			return mixed == &"none" or Config.HERETIC_MIX["dungeon"].has(mixed)
		"--stays":
			stays = true
			return true
	return false


func own_wrong() -> String:
	return "--mixed: with --where=dungeon2, where they come" if mixed != &"" and where != "dungeon2" else ""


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
	_of_mixed = 0
	_by.clear()
	_downs.clear()
	_taken = 0
	a.mixed_on = a.mixed_on and mixed != &"none"
	a.mixed_as = mixed if mixed != &"none" else &""
	_mixed_is = a.mixed_kind()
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
	_of_pack.clear()
	_met.clear()
	_beaten = 0
	_heard.clear()
	_heard_last = -HEARD_TICKS
	_early = 0
	_hp_was = p.vitals.hp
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
			_of_mixed += int(h.kind == _mixed_is)
			_elites += int(h.elite)
			if h.elite:
				var what: String = "%s%s" % [h.kind, "*" if h.trick else ""]
				_kinds[what] = _kinds.get(what, 0) + 1
	var packs: Array[int] = _packs_after_him(a)
	_hear(a, bot, packs)
	for n: int in packs:
		if not _met.has(n):
			_met[n] = Pack.new()
			_met[n].last = -LOST_SIGHT
		if _ticks - _met[n].last >= LOST_SIGHT and _met[n].end.is_empty():
			_met[n].since = _ticks
			_met[n].heard = Vector2i(_ticks, _ticks) - _heard[n] if _heard.has(n) else Vector2i(-1, -1)
			_met[n].hp = _player.vitals.hp
		_met[n].last = _ticks
	if a.roamers != null and a.roamers.beaten > _beaten:
		_beaten = a.roamers.beaten
		_ends(a.roamers.packs, "beaten")
	_who_hurt(bot)
	var bottles: int = _player.inventory.count_of(&"potion_healing")
	_drunk += maxi(_bottles - bottles, 0)
	_early += maxi(_bottles - bottles, 0) if _hp_was > PlayerBot.DRINK_BELOW else 0
	_hp_was = _player.vitals.hp
	_bottles = bottles
	if not _player.vitals.alive():
		_fell += 1
		_downs[_player.felled_by] = _downs.get(_player.felled_by, 0) + 1
		for n: int in packs:
			_ends(n, str(_player.felled_by))
		if stays:
			_player.revive_now()
			_player.vitals.hp = Config.PLAYER_HP_MAX
		else:  # as the game does when its only player falls: they forget him and stay where they are
			a.on_emptied()
			_player.respawn_at(_player.data, _start)
			bot.set_down(_start)
			for n: int in _met:
				_met[n].last = -LOST_SIGHT
		_player.inventory.add(&"potion_healing", potions - bottles, PlayerBot.grade_of(_player, &"potion_healing"))
		_bottles = potions
	bot.fight.note = "worn=%s killed=%d elites=%d iron=%d fell=%d drunk=%d packs=%d/%d/%d met=%s hear=%d/%d/%d roof=%d/%d/%d kinds=%s deeds=%s by=%s downs=%s mixed=%s:%d" % ["/".join(_wear.values().map(func(n: int) -> String: return str(n))), _killed,
		_elites, a.stat("elite_iron"), _fell, _drunk, a.stat("roaming_packs"), _met.size(), _met.values().filter(func(k: Pack) -> bool: return not k.end in ["", "beaten"]).size(),
		",".join(_met.values().map(func(k: Pack) -> String: return "%d@%d~%s:%s" % [(k.took if not k.end.is_empty() else _ticks - k.since) / Config.NET_TICK_RATE, k.hp, "%d/%d" % [k.heard.x / Config.NET_TICK_RATE, k.heard.y / Config.NET_TICK_RATE] if k.heard.x >= 0 else "-", k.end if not k.end.is_empty() else "open"])), _heard.size(), bot.waited / Config.NET_TICK_RATE, _early, a.stat("roof_falls"), a.stat("roof_foes"), a.stat("roof_players"), ",".join(_kinds.keys().map(func(k: String) -> String: return "%s:%d" % [k, _kinds[k]])),
		",".join(_page().map(func(i: int) -> String: return "%s:%d%s" % [Collection.id_at(i), _player.data.collection.count_at(i), "@%d" % _full[i] if _full.has(i) else ""])),
		_counts(_by), _counts(_downs), _mixed_is if _mixed_is != &"" else &"none", _of_mixed]


static func _counts(of: Dictionary[StringName, int]) -> String:
	return ",".join(of.keys().map(func(k: StringName) -> String: return "%s:%d" % [k, of[k]]))


## What he lost in the last tick, by who says so (Player.struck_by).
func _who_hurt(bot: PlayerBot) -> void:
	var lost_now: int = bot.fight.taken - _taken
	_taken = bot.fight.taken
	if lost_now <= 0:
		return
	if not _player.vitals.alive():
		_by[_player.felled_by] = _by.get(_player.felled_by, 0) + lost_now
		return
	for b: Player.Blow in _player._blows:
		if b.at == _player._clock:
			_by[b.what] = _by.get(b.what, 0) + b.amount


## What he hears of a pack on its way, and what he does about it (`hears`) till one of it is after him or it is quiet.
func _hear(a: Arena, bot: PlayerBot, packs: Array[int]) -> void:
	var lead: HereticSim = a.roamers.lead if a.roamers != null else null
	if lead != null and Roamers.growls(lead) and (lead.clock + lead.id) % Config.ROAM_GROWL_TICKS == 0 and lead.pos.distance_to(_player.sim_position) * Config.ROAM_CARRY < Sfx.REACH_PX:
		_heard[a.roamers.packs] = Vector2i(_heard[a.roamers.packs].x if _heard.has(a.roamers.packs) else _ticks, _ticks)
		_heard_last = _ticks
	if hears.is_empty():
		return
	var minds_it: bool = lead != null and packs.is_empty() and _ticks - _heard_last < HEARD_TICKS
	var spills_from: int = Config.PLAYER_HP_MAX - Potions.heal_hp(maxi(PlayerBot.grade_of(_player, &"potion_healing"), ItemDB.Grade.COMMON))
	bot.drink_below = mini(HEARD_DRINKS, spills_from + 5) if hears == "drinks" and minds_it else PlayerBot.DRINK_BELOW
	if hears != "leaves":
		return
	if not minds_it:
		bot.stay = Vector2.INF
		bot.seeks_from = 0
		bot.hides = false
		return
	bot.seeks_from = 1 << 30
	bot.hides = true
	var hidden: Callable = func(feet: Vector2) -> bool: return not Combat.line_clear(_player.data, Combat.body_point(lead.pos), Combat.body_point(feet))
	if bot.stay != Vector2.INF and (_ticks % LOOKS_AGAIN != 0 or bot.stay.distance_to(lead.pos) > NEAR_PX and hidden.call(bot.stay)):
		return
	var from: float = lead.pos.distance_to(_player.sim_position)
	var far: float = minf(from + AWAY_PX, Sfx.REACH_PX / Config.ROAM_CARRY)
	var way: PackedVector2Array = Movement.way_to(_player.data, _player.sim_position, func(feet: Vector2) -> bool: return feet.distance_to(lead.pos) >= far and hidden.call(feet), 4000,
		func(feet: Vector2) -> bool: return feet.distance_to(lead.pos) > minf(from - Config.TILE, NEAR_PX))
	bot.stay = way[-1] if not way.is_empty() else _player.sim_position


## Pack `n` is through with him so: the first time he falls amid it counts, be its leader dead or not.
func _ends(n: int, how: String) -> void:
	if _met.has(n) and (_met[n].end.is_empty() or _met[n].end == "beaten" and how != "beaten"):
		_met[n].end = how
		_met[n].took = _ticks - _met[n].since


## The roaming packs one or more of whom are after him, those the howl called and those left when their leader is dead too.
func _packs_after_him(a: Arena) -> Array[int]:
	var out: Array[int] = []
	if a.roamers != null and a.roamers.lead != null:
		_of_pack[a.roamers.lead.id] = a.roamers.packs
		for h: HereticSim in a.roamers.others:
			_of_pack[h.id] = a.roamers.packs
		for h: HereticSim in a.roamers.called:
			_of_pack[h.id] = a.roamers.packs
	for h: HereticSim in a.heretics:
		if _of_pack.has(h.id) and h.alive() and h.has_target and not out.has(_of_pack[h.id]):
			out.append(_of_pack[h.id])
	return out


## The rows of his class's page that count what he does.
func _page() -> Array:
	return Array(Collection.page_rows(_player.class_id())).filter(func(i: int) -> bool: return Collection.row_at(i)["how"] == "deed")


func won(_a: Arena) -> bool:
	return false


func lost(_p: Player) -> bool:
	return false
