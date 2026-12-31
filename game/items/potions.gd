class_name Potions
extends RefCounted
## M6a: the three potions (● game-concept §12 R28: one per crop, healing / buff / status; the status is poison,
## the first of the herbalist's four in gameplay-design §2.4 ○) and how they work. Pure functions on
## PlayerSim / Vitals / Inventory; the offline game (core/main.gd) calls them on a drink's effect frame and a
## throw's release frame, the arena (combat/arena.gd) on a splash. M6b: in a session the host does (release()
## on its member's frame, the same rule), a client predicts only the drink / throw action.
##
## Drinking: "use" (left click, one drink per click) with a potion selected plays Config.DRINK_ANIM and the
## potion works on Config.DRINK_EFFECT_FRAME: healing restores Config.POTION_HEAL_HP (not past the maximum;
## refused at full HP while Config.DRINK_AT_FULL_HP is false), the buff potion raises walking speed
## (Config.BUFF_SPEED_PCT for Config.BUFF_TICKS), the poison potion poisons the drinker
## (Config.DRINK_POISON_HARMS; else refused). Nothing works while down or dead (no action starts then).
## Throwing: the herbalist's skill (Config.THROW_HERBALIST_ONLY; ○ gameplay-design §2.2 identity skill "약제
## 투척") throws the selected potion toward the mouse (base_body_v03_throw); it leaves the hand on
## Config.THROW_RELEASE_FRAME and splashes where it lands (Arena.throw_potion): healing heals and the buff
## buffs the players in the splash, poison poisons the heretics (players only with Config.FRIENDLY_FIRE).
## Values by grade (COMMON / FINE: the herbs' grade, ● gameplay-design §3.4) are PROVISIONAL rows of Config.
## M11a: eating goes through the same path (is_drink: the meat, ItemDB.Kind.FOOD): a click, Config.DRINK_ANIM, the effect frame, one
## taken from the stack (release), the same refusals (full HP, not up); it heals Config.MEAT_HEAL_HP. It is no potion: is_potion and
## effect_of stay potions' (the throw, the splash, the recipes). The three dishes go the same way to their effect frame and then work on by Meal's rules.

enum Effect { HEAL, BUFF, POISON }

## Why a drink or a throw was refused (logs and tests count these).
const WHY_NOT_POTION: String = "not a potion"
const WHY_STRONGER: String = "a stronger one still works"
const WHY_FULL_HP: String = "full hp"
const WHY_NOT_DRINKABLE: String = "not for drinking"
const WHY_NOT_UP: String = "not up"
const WHY_HERBALIST: String = "herbalist only"
const WHY_GONE: String = "the potion is gone"
const WHY_NO_HEAL: String = "no healing potion"
## The class that throws (Config.THROW_HERBALIST_ONLY) and brews FINE and status potions (● §3.0).
const HERB_CLASS: String = "herbalist"
## M9 review: Config.THROW_HERBALIST_ONLY as throw_refusal reads it (tests turn it off to check the host still refuses another
## class's THROW once the skill kit is on, and put it back).
static var herbalist_only: bool = Config.THROW_HERBALIST_ONLY


static func is_potion(id: StringName) -> bool:
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	return def != null and def.is_potion()


## M11a: what a click drinks or eats: a potion or food (the path this file's "drink" rules run on).
static func is_drink(id: StringName) -> bool:
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	return def != null and (def.is_potion() or def.is_food())


## M11a: food (Config.MEAT_HEAL_HP, not a potion's grade table).
static func is_food(id: StringName) -> bool:
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	return def != null and def.is_food()


## The potion's effect (Effect), -1 for anything else.
static func effect_of(id: StringName) -> int:
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	return def.effect if def != null and def.is_potion() else -1


static func _g(grade: int) -> int:
	return clampi(grade, ItemDB.Grade.NONE, ItemDB.Grade.FINE)


static func heal_hp(grade: int) -> int:
	return Config.POTION_HEAL_HP[_g(grade)]


static func buff_pct(grade: int) -> int:
	return Config.BUFF_SPEED_PCT[_g(grade)]


static func buff_ticks(grade: int) -> int:
	return Config.BUFF_TICKS[_g(grade)]


static func poison_damage(grade: int) -> int:
	return Config.POISON_DAMAGE[_g(grade)]


static func poison_ticks(grade: int) -> int:
	return Config.POISON_TICKS[_g(grade)]


## How long it lasts on a dungeon's leader (Config.POISON_BOSS_TICKS).
static func poison_boss_ticks(grade: int) -> int:
	return Config.POISON_BOSS_TICKS[_g(grade)]


## The tick of body action `anim` a potion works on: the drink's effect frame, the throw's release frame.
static func impact_tick(anim: int) -> int:
	if anim == RigData.Anim.THROW:
		return Config.THROW_RELEASE_FRAME * Config.ACTION_FRAME_TICKS
	return Config.DRINK_EFFECT_FRAME * Config.ACTION_FRAME_TICKS


## Why drinking potion `id` at `grade` with vitals `vit` is refused now ("" = it may be drunk).
## `meal`: what he has eaten, for a dish (null: a dish is not looked at further).
static func drink_refusal(id: StringName, grade: int, vit: Vitals, meal: Meal = null) -> String:
	if not is_drink(id):
		return WHY_NOT_POTION
	var effect: int = ItemDB.get_def(id).effect
	if not vit.alive():
		return WHY_NOT_UP
	if Meal.is_dish(id):
		return meal.refusal(id, vit) if meal != null else ""
	if effect == Effect.HEAL and Config.DRINK_AT_FULL_HP:
		return ""
	if effect == Effect.POISON and not Config.DRINK_POISON_HARMS:
		return WHY_NOT_DRINKABLE
	return useless(id, grade, vit)


## Why potion `id` at `grade` would change nothing on somebody with vitals `vit` ("" = it would): a heal at full HP, a buff under one as strong
## that lasts longer (a common one within the first seconds of a fine one was gone for nothing).
static func useless(id: StringName, grade: int, vit: Vitals) -> String:
	var def: ItemDB.ItemDef = ItemDB.get_def(id)  # food heals too
	var effect: int = def.effect if def != null else -1
	if effect == Effect.HEAL and vit.hp >= Config.PLAYER_HP_MAX:
		return WHY_FULL_HP
	if effect == Effect.BUFF and Config.EFFECT_REFRESH_KEEPS_STRONGER and buff_pct(grade) <= vit.buff_pct and buff_ticks(grade) <= vit.buff_ticks:
		return WHY_STRONGER
	return ""


## Potion `id` at `grade` works on `sim` (drunk, or splashed on it): heal, buff or poison. Returns the
## PlayerSim event bits of what it did (PlayerSim.HEALED / BUFFED / POISONED; 0 = nothing, e.g. not up).
static func apply(sim: PlayerSim, id: StringName, grade: int) -> int:
	if is_food(id):
		return PlayerSim.HEALED if sim.heal(Config.MEAT_HEAL_HP) > 0 else 0
	match effect_of(id):
		Effect.HEAL:
			return PlayerSim.HEALED if sim.heal(heal_hp(grade)) > 0 else 0
		Effect.BUFF:
			return PlayerSim.BUFFED if sim.add_buff(buff_pct(grade), buff_ticks(grade)) else 0
		Effect.POISON:
			return PlayerSim.POISONED if sim.add_poison(poison_damage(grade), poison_ticks(grade)) else 0
	return 0


## The slot of `inv` whose healing potion the drink key takes for one with `hp` left (-1: he has none; ● R124, which one ○): the weakest that fills him up,
## and with none so strong the strongest. The whole bag is looked through, past the hotbar first: what he has put to hand is for his hand. Meat and the
## dishes are no potions.
static func heal_slot(inv: Inventory, hp: int) -> int:
	var lacks: int = Config.PLAYER_HP_MAX - hp
	var best: int = -1
	var best_gives: int = 0
	for n: int in inv.size():
		var i: int = (n + inv.hotbar_size) % inv.size()
		if not heals_in(inv, i):
			continue
		var gives: int = heal_hp(inv.stack_at(i).grade)
		var better: bool = gives < best_gives if gives >= lacks and best_gives >= lacks else gives > best_gives
		if best < 0 or better:
			best = i
			best_gives = gives
	return best


## How many healing potions he has, of every grade.
static func heal_count(inv: Inventory) -> int:
	var n: int = 0
	for i: int in inv.size():
		if heals_in(inv, i):
			n += inv.stack_at(i).count
	return n


## Whether slot `slot` of `inv` holds healing potions.
static func heals_in(inv: Inventory, slot: int) -> bool:
	var s: ItemStack = inv.stack_at(slot)
	return s != null and effect_of(s.id) == Effect.HEAL


## Why a player of `class_id` may not throw the stack `stack` ("" = it may).
static func throw_refusal(class_id: String, stack: ItemStack) -> String:
	if stack == null or not is_potion(stack.id):
		return WHY_NOT_POTION
	if herbalist_only and class_id != HERB_CLASS:
		return WHY_HERBALIST
	return ""


## Where a bottle thrown from ground point `origin` toward `mouse` lands at most (Config.THROW_RANGE_PX;
## walls may stop it sooner, Arena).
static func throw_target(origin: Vector2, mouse: Vector2) -> Vector2:
	var d: Vector2 = mouse - origin
	if d.length() > Config.THROW_RANGE_PX:
		d = d.normalized() * Config.THROW_RANGE_PX
	return origin + d


## The point a potion that picks no ally is thrown at, the mouse at `mouse`: throw_target in whole px, a figure under a wall's face at its
## feet (Combat.under_face).
static func throw_point(data: WorldData, origin: Vector2, mouse: Vector2) -> Vector2:
	return Combat.under_face(data, origin, throw_target(origin, Combat.at_boss_feet(data, mouse)).round(), Config.THROW_RANGE_PX)


## M6b: what a potion's effect / release frame did (release()).
class Released:
	extends RefCounted
	## "" = it worked; else why not (nothing was used).
	var why: String = ""
	var thrown: bool = false
	var grade: int = 0
	## The throw's bottle; the drink's PlayerSim event bits (HEALED, BUFFED, POISONED; 0 = no effect).
	var flask: Arena.Flask
	var events: int = 0
	## A dish: what it does comes with time (Meal).
	var eaten: bool = false

	func ok() -> bool:
		return why.is_empty()


const WHY_NO_ARENA: String = "no arena"


## M6b: player `p`'s potion `item` reaches its effect frame (a drink) or release frame (a throw, `anim` THROW):
## the one rule for the offline game (core/main.gd) and the host (net/session_host.gd). The drink is checked
## again (Potions.drink_refusal: refused at full HP then, nothing used), takes one potion of the action's slot
## and grade (take_one) and works on `p` (apply); the throw takes one and lets the bottle go into `arena`
## (Arena.throw_potion toward Player.action_target, `owner_slot` = the thrower's session slot). M9a: `follow` = the ally a
## healing or buff throw goes to (offline: Skills.prepare picked it; the bottle follows it, Arena.throw_potion).
static func release(p: Player, item: StringName, anim: int, arena: Arena, owner_slot: int = 255,
		follow: Player = null) -> Released:
	var r: Released = Released.new()
	r.thrown = anim == RigData.Anim.THROW
	r.grade = p.action_grade
	if r.thrown and arena == null:
		r.why = WHY_NO_ARENA
		return r
	if not r.thrown:
		r.why = drink_refusal(item, r.grade, p.vitals, p.meal)
		if not r.ok():
			return r
	if not take_one(p.inventory, p.action_slot, item, r.grade):
		r.why = WHY_GONE
		return r
	if r.thrown:
		r.flask = arena.throw_potion(p, item, r.grade, p.action_target, owner_slot, follow)
	elif Meal.is_dish(item):
		p.meal.eat(item)
		r.eaten = true
	else:
		r.events = p.apply_potion(item, r.grade)
	return r


## Takes one potion `id` at `grade` out of `inv`: from `slot` when it still holds that, else from the first
## stack of it. False when there is none left (it was dropped or moved away meanwhile).
static func take_one(inv: Inventory, slot: int, id: StringName, grade: int) -> bool:
	var s: ItemStack = inv.stack_at(slot)
	if s != null and s.same_kind(id, grade):
		return inv.remove(slot, 1) == 1
	for i: int in inv.size():
		var t: ItemStack = inv.stack_at(i)
		if t != null and t.same_kind(id, grade):
			return inv.remove(i, 1) == 1
	return false
