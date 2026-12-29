class_name Meal
extends RefCounted
## What a player has eaten of the three dishes (docs/design/life.md "요리와 사육", ○) and how it goes on working; the raw meat heals at once, as a
## potion does (Potions). One for each Player, so it goes with him from map to map; Arena._altar_regen steps it on the map he is on. It is not among his
## Vitals: those are sent with every state while a timer in them runs (Vitals.idle), and a soup works for ten minutes. Not saved. In a session it works on
## the host, which tells his machine when it changes (a FOOD event, SessionHost._food_changes); that one only counts it down (told, follow).
##   - the roast (ROAST) gives Config.ROAST_HEAL_HP over Config.ROAST_TICKS, whatever happens to him meanwhile
##   - the soup (SOUP) gives one HP every Config.SOUP_EVERY_TICKS for Config.SOUP_TICKS, twice as often in a closed shelter (Shelter), and rests for
##     Config.MEAL_WAIT_TICKS after he lost HP; its time runs on
##   - the stew (STEW) is one soup for everybody within Config.STEW_RADIUS_PX of who eats it
## None of the three can be begun within Config.MEAL_WAIT_TICKS of a loss of HP: in a fight one drinks a potion. Going down ends what is at work.

const ROAST: StringName = &"roast_meat"
const SOUP: StringName = &"mushroom_soup"
const STEW: StringName = &"pot_stew"
## In the order of their numbers in a FOOD event (NetProtocol.PrayerEvent, 1 the first; a stew goes out as the soup it is): only ever added to, at the end.
const DISHES: Array[StringName] = [ROAST, SOUP, STEW]

const WHY_HURT: String = "hurt a moment ago"
const WHY_EATING: String = "the last one still works"
const WHY_FED: String = "well fed yet"

## Ticks left of the roast and of the soup.
var roast: int = 0
var soup: int = 0
## Ticks since his last loss of HP still to wait.
var wait: int = 0
## He has just eaten a stew: the arena gives those about him theirs (shared).
var pot: bool = false
## On a guest's machine: the host's ticks they end at (told).
var _roast_to: int = 0
var _soup_to: int = 0
var _beat: int = 0
var _hp: int = 0


static func is_dish(id: StringName) -> bool:
	return DISHES.has(id)


## Why dish `id` cannot be eaten now by one with vitals `vit` ("": it can). Those who are not up are Potions.drink_refusal's.
func refusal(id: StringName, vit: Vitals) -> String:
	if wait > 0:
		return WHY_HURT
	if id == ROAST:
		if vit.hp >= Config.PLAYER_HP_MAX:
			return Potions.WHY_FULL_HP
		return WHY_EATING if roast > 0 else ""
	return WHY_FED if soup > Config.SOUP_AGAIN_TICKS else ""


func eat(id: StringName) -> void:
	if id == ROAST:
		roast = Config.ROAST_TICKS
		return
	fill()
	pot = id == STEW


## A soup's worth, from its start.
func fill() -> void:
	soup = Config.SOUP_TICKS


## A stew just eaten by one of `players` (those on one map) feeds the others about him who are up.
static func shared(players: Array[Player]) -> void:
	for p: Player in players:
		if not p.meal.pot:
			continue
		p.meal.pot = false
		for q: Player in players:
			if q.vitals.alive() and q.sim_position.distance_to(p.sim_position) <= Config.STEW_RADIUS_PX:
				q.meal.fill()


## One tick for player `p`, whose this is; `sheltered`: he rests in a closed shelter. Returns the HP it gave.
func step(p: Player, sheltered: bool) -> int:
	if not p.vitals.alive():
		roast = 0
		soup = 0
		pot = false
	var gives: int = 0
	if p.vitals.hp < _hp:
		wait = Config.MEAL_WAIT_TICKS
	elif wait > 0:
		wait -= 1
	if roast > 0:
		roast -= 1
		gives += _roasted(Config.ROAST_TICKS - roast) - _roasted(Config.ROAST_TICKS - roast - 1)
	if soup > 0:
		soup -= 1
		_beat += 0 if wait > 0 else (2 if sheltered else 1)
		if _beat >= Config.SOUP_EVERY_TICKS:
			_beat = 0
			gives += 1
	var got: int = p.heal_hp(gives) if gives > 0 else 0
	_hp = p.vitals.hp
	return got


## A guest's own, by the host's word: dish number `food` of DISHES (from 1) works until its tick `until`; 0: nothing works any more.
func told(food: int, until: int) -> void:
	if food == 0:
		_roast_to = 0
		_soup_to = 0
	elif food == DISHES.find(ROAST) + 1:
		_roast_to = until
	else:
		_soup_to = until


## One tick of that for player `p`, whose this is, at the host's tick `now`: what is left, and the wait after a loss of HP. The HP come from the host.
func follow(p: Player, now: int) -> void:
	roast = clampi(_roast_to - now, 0, Config.ROAST_TICKS)
	soup = clampi(_soup_to - now, 0, Config.SOUP_TICKS)
	wait = Config.MEAL_WAIT_TICKS if p.vitals.hp < _hp else maxi(wait - 1, 0)
	_hp = p.vitals.hp


## What the roast has given `ticks` after it was eaten.
static func _roasted(ticks: int) -> int:
	return Config.ROAST_HEAL_HP * ticks / Config.ROAST_TICKS
