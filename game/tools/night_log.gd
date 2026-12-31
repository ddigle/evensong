extends RefCounted
## For days_bot.gd: what each half of a day went on, and what became of the night of him who puts out the pilgrims' lamps (Snuffer): whether it came to blows, and
## what it took of the player's time. Lines: "spent" at each dusk and dawn (seconds by what he was at; "fights" whatever he was at), "lamps" at the dawn after
## such a night.
const TPS: float = 60.0
const LOOK_TICKS: int = 20  # the lamps are looked for so often: the whole map is gone through for them

var _spent: Dictionary[String, int] = {}
var _night: bool = false
## This night: himself (kept when Snuffer lets go of him: the last lamp out, he is an ordinary elite), and how many ticks he had the player for his target with
## lamps of his still to go and after them.
var _him: HereticSim = null
var _his: bool = false
var _met: PackedInt32Array = [0, 0]
var _hits: int = 0  # what he lost to the player while he had lamps to go
var _hp: int = 0
var _his_hp: int = 0
var _hurt: int = 0
## Lamps dark now, how many went out and were lit again (one lamp twice: two), and the ticks with any of them dark.
var _out: int = 0
var _went: int = 0
var _lit: int = 0
var _dark: int = 0


## A tick after the game's; `at`: what the bot is doing, `fights`: whether he fights now. What there is to say ([kind, words] each).
func step(main: Main, at: String, fights: bool) -> Array[PackedStringArray]:
	var said: Array[PackedStringArray] = []
	var night: bool = main.day_clock.ticks >= Config.DAY_TICKS
	if night != _night:
		said.append(PackedStringArray(["spent", "%s: %s" % ["night" if _night else "day", _seconds()]]))
		if _night and _his:
			said.append(PackedStringArray(["lamps", _of_the_night()]))
		_night = night
		_begin(main)
	var what: String = "fights" if fights else at
	_spent[what] = _spent.get(what, 0) + 1
	if night:
		_look(main)
	return said


func _begin(main: Main) -> void:
	_spent = {}
	_him = null
	_his = false
	_met = [0, 0]
	_hits = 0
	_hurt = 0
	_went = 0
	_lit = 0
	_dark = 0
	_hp = main.player.vitals.hp
	_out = _dark_now(main)


func _look(main: Main) -> void:
	var a: Arena = main.arenas.get(Config.MAP_SURFACE, null)
	if a == null or a.snuffer == null:
		return
	if a.snuffer.him != null and a.snuffer.him != _him:
		_him = a.snuffer.him
		_his = true
		_his_hp = _him.hp
	if main.day_clock.ticks % LOOK_TICKS == 0:
		var out: int = _dark_now(main)
		_went += maxi(out - _out, 0)
		_lit += maxi(_out - out, 0)
		_out = out
		_dark += LOOK_TICKS * int(out > 0)
	var hp: int = main.player.vitals.hp
	if _him != null:
		var after: int = int(a.snuffer.him == null)
		if _him.alive() and _him.has_target and _him.target_id == main.player.get_instance_id():
			_met[after] += 1
			_hurt += maxi(_hp - hp, 0)
		if after == 0:
			_hits += maxi(_his_hp - _him.hp, 0)
		_his_hp = _him.hp
	_hp = hp


static func _dark_now(main: Main) -> int:
	if not main.worlds.has(Config.MAP_SURFACE):
		return 0
	return PilgrimRoad.posts(main.worlds[Config.MAP_SURFACE].data).filter(func(p: PilgrimRoad.Post) -> bool: return p.out.x >= 0).size()


func _of_the_night() -> String:
	return "out=%d lit=%d dark=%.0fs left_dark=%d faced=%.1fs faced_after=%.1fs struck=%d hurt=%d felled=%s road=%.0fs hp=%d" % [_went, _lit, _dark / TPS, _out,
		_met[0] / TPS, _met[1] / TPS, _hits, _hurt, not _him.alive(), _spent.get("relights the road", 0) / TPS, _hp]


func _seconds() -> String:
	var keys: Array[String] = _spent.keys()
	keys.sort_custom(func(p: String, q: String) -> bool: return _spent[p] > _spent[q])
	return ", ".join(keys.map(func(k: String) -> String: return "%s %.0f" % [k if not k.is_empty() else "-", _spent[k] / TPS]))
