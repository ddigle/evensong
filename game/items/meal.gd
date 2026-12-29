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
## None of the three can be begun while a foe that is after somebody is near (foes_by), nor within Config.MEAL_WAIT_TICKS of a loss of HP: in a fight one
## drinks a potion or bites into raw meat. Going down ends what is at work.

const ROAST: StringName = &"roast_meat"
const SOUP: StringName = &"mushroom_soup"
const STEW: StringName = &"pot_stew"
## In the order of their numbers in a FOOD event (NetProtocol.PrayerEvent, 1 the first; a stew goes out as the soup it is): only ever added to, at the end.
const DISHES: Array[StringName] = [ROAST, SOUP, STEW]

const WHY_FOES: String = "a foe is after someone here"
const WHY_HURT: String = "hurt a moment ago"
const WHY_EATING: String = "the last one still works"
const WHY_FED: String = "well fed yet"
## In the order of their numbers in a MEAL_REFUSED note (SessionHost._say_meal): only ever added to, at the end.
const WHYS: Array[String] = [WHY_FOES, WHY_HURT, WHY_EATING, WHY_FED]

## Ticks left of the roast and of the soup.
var roast: int = 0
var soup: int = 0
## Ticks since his last loss of HP still to wait.
var wait: int = 0
## A foe is near that is after somebody, as this machine last looked (look).
var foes: bool = false
## He has just eaten a stew: the arena gives those about him theirs (shared).
var pot: bool = false
## The day of the last evening's pot he had a soup from (EveningPot; 0: none).
var potted: int = 0
## On a guest's machine: the host's ticks they end at (told).
var _roast_to: int = 0
var _soup_to: int = 0
var _beat: int = 0
var _looks_in: int = 0
var _hp: int = 0


static func is_dish(id: StringName) -> bool:
	return DISHES.has(id)


## Why dish `id` cannot be eaten now by one with vitals `vit` ("": it can). Those who are not up are Potions.drink_refusal's.
func refusal(id: StringName, vit: Vitals) -> String:
	if foes:
		return WHY_FOES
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


## IMPL: ticks between two looks round for foes.
const LOOK_TICKS: int = 6


## One tick of looking round for player `p`, whose this is, on the map of arena `a`.
func look(p: Player, a: Arena) -> void:
	_looks_in -= 1
	if _looks_in < 0:
		_looks_in = LOOK_TICKS - 1
		foes = foes_by(p, a)


## Whether a foe that is after somebody is near player `p` on the map of arena `a`: a boss awake in the room he is in, or an enemy that chases or strikes.
## One that waits at the light's edge, goes home, runs for help (Runner) or walks past on a way of its own is none. A guest's mirror knows what each one
## does, not whom it is after: there only one that strikes counts, and of the others the host tells (SessionHost._say_meal).
static func foes_by(p: Player, a: Arena) -> bool:
	if a == null or not p.vitals.alive():
		return false
	var reach: float = Config.MEAL_FOE_TILES * Config.TILE
	var b: BossFight = a.boss
	if b != null and b.sim != null and b.sim.awake() and b.sim.state != BossSim.State.RETURN \
			and (b.room != null and b.room.holds(p.sim_position) or b.sim.pos.distance_to(p.sim_position) <= reach):
		return true
	for h: HereticSim in a.heretics:
		if h.alive() and h.pos.distance_to(p.sim_position) <= reach and (h.state == HereticSim.State.ATTACK
				or h.state in [HereticSim.State.CHASE, HereticSim.State.HURT] and h.has_target):
			return true
	return false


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
