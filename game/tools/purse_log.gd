extends RefCounted
## What a day costs in gear, for a bot that lives whole days (days_bot.gd): step(main) once a tick, close(main) when it is over. A line as each new day dawns:
##   EVENSONG_PURSE day=<the day that ends> ticks=<of it> fight=<ticks with an enemy up and about near him, or the leader up> felled=<n> wear=<item>:<points by use>,...
##       fall=<item>:<points the falls cost>,... mends=<item>:<repairs>,... broke=<item>:<n>,... held=<item>:<n of what the merchant would buy, gear left out>,... money=<silver he has>
## What came in is in the game's own lines: EVENSONG_SHOP sell, EVENSONG_VILLAGE request, EVENSONG_ITEMS pickup (silver picked up may be his own bag's).

var _day: int = -1
var _ticks: int = 0
var _fight: int = 0
var _felled: int = 0
var _alive: bool = true
var _was: Dictionary[ItemStack, int] = {}
var _wear: Dictionary[StringName, int] = {}
var _fall: Dictionary[StringName, int] = {}
var _mends: Dictionary[StringName, int] = {}
var _broke: Dictionary[StringName, int] = {}


func step(main: Main) -> void:
	var p: Player = main.player
	if p == null or main.world_progress() == null:
		return
	if _day >= 0 and main.world_progress().day != _day:
		close(main)
	_day = main.world_progress().day
	_ticks += 1
	var a: Arena = main.arena_here()
	_fight += int(a != null and p.vitals.alive() and (Breath.in_fight(a, p) or a.boss != null and a.boss.fighting()))
	var fell: bool = _alive and not p.vitals.alive()
	_alive = p.vitals.alive()
	_felled += int(fell)
	var now: Dictionary[ItemStack, int] = {}
	for s: ItemStack in _gear(p.inventory):
		now[s] = s.durability
		var d: int = _was.get(s, s.durability) - s.durability
		if d > 0:
			var by_fall: int = mini(d, Gear.death_wear_points(s.id)) if fell else 0  # the blow that felled him wore it too
			_add(_fall, s.id, by_fall)
			_add(_wear, s.id, d - by_fall)
			if s.durability <= 0:
				_add(_broke, s.id, 1)
		elif d < 0:
			_add(_mends, s.id, 1)
	_was = now


func close(main: Main) -> void:
	var held: Dictionary[StringName, int] = {}
	for id: StringName in Config.SHOP_BUYS:
		if not Config.GEAR_DURABILITY.has(id):
			held[id] = main.player.inventory.count_of(id)
	print("EVENSONG_PURSE day=%d ticks=%d fight=%d felled=%d wear=%s fall=%s mends=%s broke=%s held=%s money=%d" % [_day, _ticks, _fight, _felled, _said(_wear), _said(_fall),
		_said(_mends), _said(_broke), _said(held), Shop.money_in(main.player.inventory)])
	_ticks = 0
	_fight = 0
	_felled = 0
	_wear.clear()
	_fall.clear()
	_mends.clear()
	_broke.clear()


static func _gear(inv: Inventory) -> Array[ItemStack]:
	var out: Array[ItemStack] = [inv.armor]
	out.append_array(inv.worn)
	for i: int in inv.size():
		out.append(inv.stack_at(i))
	return out.filter(func(s: ItemStack) -> bool: return s != null and s.max_durability() > 0)


static func _add(to: Dictionary[StringName, int], id: StringName, n: int) -> void:
	to[id] = to.get(id, 0) + n


static func _said(d: Dictionary[StringName, int]) -> String:
	return ",".join(d.keys().filter(func(k: StringName) -> bool: return d[k] > 0).map(func(k: StringName) -> String: return "%s:%d" % [k, d[k]]))
