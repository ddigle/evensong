extends RefCounted
## One person playing alone, for every bot that measures the balance (docs/design/balance.md): the same habits whatever he meets, so that one
## table can be held against another. A bot sets the fight up, makes one of these, calls step() for every tick until it is over() and prints it.
##
## He goes at the nearest foe he sees (round the walls to one he does not), swings or shoots when it is in reach, and besides that
##   drinks  a healing potion below half his health,
##   casts   his class's skills when they are ready and would land (the taunt as `taunts` says: alone never; the herbalist throws the poison at hand),
##   dodges  what he has seen coming for `react` ticks: walks out of it, or dashes if that is too late (not every time), swings only when the
##           blow lands before theirs, and with a bow or the light keeps his distance.
## An ordinary player (HANDS) dodges and steps up to who backs off (closes), a novice does neither; that is all there is between them. Both step out of ground that burns.
## With others (party_bot.gd) a cleric heals and a paladin wards whoever is worst off, and the nearest gets one who is down up again.
## He is no person: he does not lure, use corners or doors, spare a potion, or learn. Nothing here says whether a fight is fun.

const TICK: float = 1.0 / Config.NET_TICK_RATE
const DIRS: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1),
	Vector2i(-1, 1), Vector2i(-1, -1)]
## Every hand and what it does.
const HANDS: Dictionary[String, Array] = {"bare": [], "drinks": ["drinks"], "novice": ["drinks", "casts"], "ordinary": ["drinks", "casts", "dodges", "closes"]}
const LOOK: PackedInt32Array = [6, 14, 24, 36, 50]  # how far ahead (ticks) he weighs a step
const REACT: int = 20
const HALTS_PX: float = 16.0
const DRINK_BELOW: int = 50
const HEAL_BELOW: int = 70
const DASH_CHANCE: float = 0.7
const DASH_PX: float = Config.DASH_SPEED * Config.DASH_TICKS / Config.NET_TICK_RATE
const LATE: int = 8  # a blow this near (ticks) is dashed through
const CARE_TICKS: int = 100  # about one attack of the leader's to the next
const LIFT_TICKS: int = 30  # nobody is lifted with a blow so near
const BREATH: int = 4  # between a blow of his own that lands and the dash after it
const AFTER_TICKS: int = 12  # so long after a swing that landed the hand of --cancels=after still dashes for it
const WALK_OFF_TICKS: int = 12  # a hound's leap or a bolt is walked out of in about so long
const FAR_PX: float = 84.0  # where who shoots wants to stand
const CROWD_PX: float = 60.0  # and nobody nearer than this
const GONE_FAR_PX: float = 60.0  # a shadow that is nowhere counts as this much farther off: he goes for whom he can hit meanwhile
const ROUND_TICKS: int = 30  # with less than this left of its stand after the heavy blow he strikes the horned one where he is
const NOT_YET: int = 10000
const SWITCH_PX: float = 12.0  # he turns to another foe when it is this much nearer
const FINISH_FROM: int = 80  # a thief spends his run on whoever stays up from here on
const FIRST_PX: float = 120.0
const WAY_TICKS: int = 20
const WAY_TILES: int = 900
const WAY_KEPT_TICKS: int = 100  # to one who stays where he is he looks for a new way so much later
const NO_WAY_TICKS: int = 10 * Config.NET_TICK_RATE  # so long he leaves one no way leads to for the others
const BERTHS_PX: PackedFloat32Array = [16.0, 4.0]  # so much farther than it takes to wake one that sleeps he goes round it, where there is the room
const HUNG_TICKS: int = 45  # so long on one spot on his way round something: he hangs on a corner
const NOTHING_TICKS: int = 4 * Config.NET_TICK_RATE  # so long he strikes at one who loses nothing before he goes nearer
const OFF_FIRE_TICKS: int = 120  # farther than this (ticks of walking) he sees no end of it
const AHEAD_PX: float = 14.0  # so far before his feet he looks for burning ground on his way


## A blow on its way: when it lands on him (ticks from now) and where it hurts.
class Threat:
	extends RefCounted
	enum Shape { CIRCLE, LINE, ARC }
	var key: int = 0
	## The attack it is a part of (0: its key's), for whether he minds it.
	var act: int = 0
	var left: int = 0
	var cost: float = 0.0
	var shape: Shape = Shape.CIRCLE
	var at: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var dir: Vector2 = Vector2.RIGHT
	var length: float = 0.0
	var half: float = 0.0
	var arc_deg: float = 0.0

	func hurts(feet: Vector2) -> bool:
		match shape:
			Shape.LINE:
				var v: Vector2 = feet - at
				var along: float = v.dot(dir)
				return along >= -half and along <= length + half and absf(v.cross(dir)) <= half + 2.0
			Shape.ARC:
				return Combat.in_arc(at, dir, feet, radius + 2.0, arc_deg + 10.0)
		return feet.distance_to(at) <= radius + 3.0

	## How far (px) someone at `feet` walks to be out of it.
	func way_out(feet: Vector2) -> float:
		return half + 3.0 - absf((feet - at).cross(dir)) if shape == Shape.LINE else radius + 4.0 - feet.distance_to(at)


## How one fight went.
class Fight:
	extends RefCounted
	var class_id: String = ""
	var gear: String = ""
	var world_seed: int = 0
	var result: String = "late"
	var seconds: float = 0.0
	var hp: int = 0
	var taken: int = 0
	var hurts: int = 0
	var potions: int = 0
	var dashes: int = 0
	## What a leader lost (0: nobody counted).
	var damage: int = 0
	## What he cast, by skill (and the bottles of poison thrown).
	var cast: Dictionary[StringName, int] = {}
	## What else the bot that set it up has to say of it.
	var note: String = ""

	func line(what: String) -> String:
		return "EVENSONG_BOT %s class=%s gear=%s seed=%d result=%s seconds=%.1f hp=%d taken=%d hurts=%d potions=%d dashes=%d damage=%d cast=%s%s" % [what, class_id, gear,
			world_seed, result, seconds, hp, taken, hurts, potions, dashes, damage, ",".join(cast.keys().map(func(k: StringName) -> String: return "%s:%d" % [k, cast[k]])), " " + note if note != "" else ""]


## A row for every gear and class of `fights`: how many were won, how long those took, and what he lost of his health (in all the fights).
static func table(fights: Array[Fight]) -> String:
	var hurt: bool = fights.any(func(f: Fight) -> bool: return f.damage > 0)
	var out: PackedStringArray = ["| gear | class | won | seconds (won) | taken a minute | potions |%s" % (" damage a second |" if hurt else ""),
		"|---|---|---|---|---|---|%s" % ("---|" if hurt else "")]
	var rows: Array[String] = []
	for f: Fight in fights:
		var key: String = "%s | %s" % [f.gear, f.class_id]
		if not rows.has(key):
			rows.append(key)
	for key: String in rows:
		var n: int = 0
		var won: int = 0
		var won_seconds: float = 0.0
		var seconds: float = 0.0
		var taken: int = 0
		var potions: int = 0
		var damage: int = 0
		for f: Fight in fights:
			if "%s | %s" % [f.gear, f.class_id] == key:
				n += 1
				won += int(f.result == "won")
				won_seconds += f.seconds if f.result == "won" else 0.0
				seconds += f.seconds
				taken += f.taken
				potions += f.potions
				damage += f.damage
		out.append("| %s | %d/%d | %.1f | %.0f | %.1f |%s" % [key, won, n, won_seconds / maxi(won, 1), taken * 60.0 / maxf(seconds, 1.0), potions / float(n),
			" %.1f |" % (damage / maxf(seconds, 1.0)) if hurt else ""])
	return "\n".join(out)


var drinks: bool = true
var casts: bool = true
var dodges: bool = true
## Between a novice (0) and an ordinary hand (1): of the attacks he could see coming the share he minds, drawn once for each attack (minds), and of
## his time (by CARE_TICKS) the share in which he keeps the distance and holds his blows as the ordinary hand does (cares).
var minds: float = 1.0
var cares: float = 1.0
var _minded: Dictionary[int, bool] = {}
var _minding: RandomNumberGenerator = RandomNumberGenerator.new()  # its own: his dash rolls stay those of the ordinary hand
var react: int = REACT
## Whom he goes for before the others when it is not far (null: nobody), and where he waits for who does not come till `seeks_from` (tick), before he
## goes looking (INF: nowhere).
var first: HereticSim = null
var stay: Vector2 = Vector2.INF
## Tiles he does not walk or dash out of (no area: anywhere).
var within: Rect2i = Rect2i()
var seeks_from: int = 0
var waited: int = 0  # ticks he was on his way to `stay` or stood there
## When a paladin taunts: "never", "ready" (as soon as it is and somebody is near) or "guard" (when somebody near is after another).
var taunts: String = "never"
## He cuts what is left of every blow of his that has landed with a dash (as long as his stamina lasts).
var cancels: bool = false
## While the horned one is at an attack, and stands after it, he goes round behind its shield and holds his blows till he is there (who fights hand to hand).
var flanks: bool = false
## So does he, but only once the swing is over (AFTER_TICKS after it at most; none for one that was cut off before it landed).
var after: bool = false
var _landed_at: int = -AFTER_TICKS
## He casts, throws and drinks in the place of what is left of a swing of his that has landed (Player.swing_over), as whoever presses the key then does, and does not wait it out (the bots did
## till #1302, and in every table that does not say otherwise).
var casts_over: bool = true
## The one skill he casts (&"": all he has).
var only: StringName = &""
## Those he leaves alone.
var never: PackedStringArray = []
## How often he manages to dash out of what he cannot walk out of any more (else he walks as far as he gets).
var dash_chance: float = DASH_CHANCE
## Where he stands with a bow or the holy light (px).
var stand: float = FAR_PX
## The tick the fight's time counts from (a leader's waking).
var from_tick: int = 0
## How many tiles he looks over for a way.
var way_tiles: int = WAY_TILES
## He goes all the way to the one he set out for, however near another is behind a wall (a whole dungeon to walk: hour_bot.gd).
var roams: bool = false
var fight: Fight = Fight.new()

var _main: Main
var _a: Arena
var _p: Player
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _weapon: StringName
var _blow: Combat.Attack
var _foe: HereticSim = null
var _down_one: Player = null
var _way: PackedVector2Array = []
var _way_again: int = 0
var _way_to: Vector2i = Walls.NO_CELL
var _no_way: Dictionary[int, int] = {}
var _was: Vector2 = Vector2.INF
var _was_at: int = 0
var _goes: Vector2i = Vector2i.ZERO  # where he walked last, as he weighed it
## On burning ground he turned straight round: what he weighs is of steps of many ticks, and by a wall one pixel turns it over, so he stood in the fire, to and fro. Out of it the shortest way.
var _torn: bool = false
## Till when he goes round to one he sees.
var _round_till: int = 0
## The health of the one he is at, and since when it has not gone down though he strikes.
var _foe_hp: int = 0
var _foe_hp_at: int = 0
## Till then he only walks nearer (what he shoots catches on a corner).
var _nearer_till: int = 0
var _tick: int = 0
var _potions_at_first: int = 0
## Threats he decided to dash through or not (key -> yes).
var _dash_plan: Dictionary[int, bool] = {}
## By foe: the attack it was seen to begin last (its bolt in the air is that one still).
var _aimed: Dictionary[int, int] = {}
## A hand that is no machine's (--lag, --shake of fight_bot.gd): its mouse is so many ticks behind his foe, and so many degrees off (one standard deviation).
var lag: int = 0
var shake: float = 0.0
const SHAKE_KEEPS: float = 0.9  # of how far it is off, a tick later
var _mice: Array[Vector2] = []
var _shaken: float = 0.0
var _nerves: RandomNumberGenerator = RandomNumberGenerator.new()  # its own, as _minding
## Whether he can see a place (px): set (--eyes of fight_bot.gd), only what begins or comes there is noticed; else all of it, wherever it is.
var eyes: Callable = Callable()
## Set, with `eyes` (--hunts=seen): he shoots, casts and swings at nobody they do not show, and walks to such a one only while they show him nobody else.
var hunts_seen: bool = false
## Set (an ordinary hand; --closes of fight_bot.gd): against a foe that walks away from him a fighter goes nearer, and swings only what still reaches it when it lands.
var closes: bool = false
var drink_below: int = DRINK_BELOW
## Set: he goes at nobody who is not after somebody yet (hour_bot.gd --hears=leaves, while he keeps out of a pack's way).
var hides: bool = false
## Set (--leads): what comes down a while later goes where his foe will be by then as it walks now, not to a fixed part of the way between them.
var leads: bool = false
var _trail: PackedVector2Array = []  # where the foe he is at stood on the last ticks, the newest last
var _trail_of: HereticSim = null
var _trail_at: int = 0
var _shown: Dictionary[int, Vector2i] = {}  # by foe: since when he has seen what it is about to do, and the last tick he did
## Whether he means to dash out of the next blow that will hit him here (_lands).
var _off_by_dash: bool = true
## The tick each thing to see coming began (_seen).
var _since: Dictionary[int, int] = {}


## Player `p` of `main` in arena `a`, dressed (dress) and in place. `hand`: of HANDS.
func _init(main: Main, a: Arena, p: Player, hand: String, gear: String, world_seed: int) -> void:
	_main = main
	_a = a
	_p = p
	drinks = HANDS[hand].has("drinks")
	casts = HANDS[hand].has("casts")
	dodges = HANDS[hand].has("dodges")
	closes = HANDS[hand].has("closes")
	_rng.seed = hash([world_seed, p.class_id()])
	_minding.seed = hash([world_seed, p.class_id(), "minds"])
	_nerves.seed = hash([world_seed, p.class_id(), "nerves"])
	_weapon = p.inventory.selected_stack().id
	_blow = Combat.attack_of(p, _weapon)
	_potions_at_first = p.inventory.count_of(&"potion_healing")
	fight.class_id = p.class_id()
	fight.gear = gear
	fight.world_seed = world_seed
	p.local_input = false
	p.hurt.connect(func(amount: int, _down: bool) -> void:
		fight.taken += amount
		fight.hurts += 1)
	p.action_impact.connect(func(item: StringName, _anim: int, _target: Vector2i) -> void:
		if (not Skills.row_of(item).is_empty() or item == &"potion_poison") and (item != Thief.FLURRY or p.action_tick == Skills.impact_tick(item)):  # four cuts, one cast
			fight.cast[item] = fight.cast.get(item, 0) + 1)


## What its worlds are and how they are seen, for the head of a table: two tables are held against each other only with the same.
static func seen_as() -> String:
	return "%s village%s" % [str(Village.Kind.find_key(Village.new_kind)).to_lower(),
		", turned" if Village.new_kind == Village.Kind.RIVER and NewMap.turned([CliOptions.current()] as Array[CliOptions]) else ""]


## The flags of this run as they were given, for under a table: what is not said in its head is said there.
static func said() -> String:
	return "flags: " + " ".join(OS.get_cmdline_user_args())


## What Main starts class `c` with: `args` name a world, or its seed is not taken. The trial class has a flag of its own that takes no world (and keeps
## no file): his is put in by hand.
static func flags(c: String, args: PackedStringArray) -> CliOptions:
	var out: CliOptions = CliOptions.parse(args + (PackedStringArray() if c == Thief.ID else PackedStringArray(["--class=%s" % c])))
	if c == Thief.ID:
		out.test_thief = true
		out.class_id = c
	return out


## The iron set's weapon alone, what is worn of it alone, and the weapon with one piece worn.
const HALF_GEAR: Dictionary[String, String] = {"iron-weapon": "iron", "iron-armour": "iron", "iron-top": "iron", "iron-hat": "iron", "silver-weapon": "silver", "silver-iron": "silver"}


## The grade of what he brings along: a herbalist's potions are his own brew, of the fine herbs he always gathers (Crafting, R83); another's are common ones.
static func grade_of(p: Player, id: StringName) -> int:
	return ItemDB.Grade.FINE if p.class_id() == Potions.HERB_CLASS and id in [&"potion_healing", &"potion_poison"] else -1


## `p` in `gear` ("basic": his first weapon and nothing on; of Config.READY_GEAR, HALF_GEAR) with that weapon in his hand and so many of each in his hotbar ("" if it all fits, else what is wrong).
static func dress(p: Player, gear: String, carried: Dictionary[StringName, int]) -> String:
	var inv: Inventory = p.inventory
	if gear != "basic":
		if gear == "silver-iron":  # the iron he has on stays on
			Main.ready_kit(p, "iron")
		var whole: String = HALF_GEAR.get(gear, gear)
		Main.ready_kit(p, whole)
		var blade: String = Combat.class_weapon(p.class_id())
		if whole == "third" and not ItemDB.has(StringName(blade + "_t3")):  # a thief's blades end with the silver ones: he wears the third tier and cuts with those
			inv.add(StringName(blade + "_t2"), 1)
			inv.select(maxi(slot_of(inv, StringName(blade + "_t2")), 0))
	if gear in ["iron-weapon", "silver-weapon", "iron-hat"]:
		inv.armor = null
	if gear in ["iron-weapon", "silver-weapon", "iron-top"]:
		inv.worn.fill(null)
	if gear == "iron-armour":  # nor in the bag: a skill takes the best there
		for i: int in inv.size():
			if inv.stack_at(i) != null and inv.stack_at(i).id != Combat.class_weapon(p.class_id()) and Gear.base(inv.stack_at(i).id) == Combat.class_weapon(p.class_id()):
				inv.remove(i, 1)
	if gear in ["basic", "iron-armour"]:
		for i: int in inv.hotbar_size:
			if inv.stack_at(i) != null and inv.stack_at(i).id == Combat.class_weapon(p.class_id()):
				inv.select(i)
	for id: StringName in carried:
		for i: int in inv.size():
			if inv.stack_at(i) != null and inv.stack_at(i).id == id:
				inv.remove(i, inv.stack_at(i).count)
		for i: int in inv.hotbar_size:  # what he would not take into a fight makes room
			if carried[id] > 0 and slot_of(inv, id) < 0:
				var s: ItemStack = inv.stack_at(i)
				if s == null or i != inv.selected and not carried.has(s.id):
					if s != null:
						inv.remove(i, s.count)
					inv.add(id, carried[id], grade_of(p, id))
		if inv.count_of(id) != carried[id] or carried[id] > 0 and slot_of(inv, id) < 0:
			return "%d %s do not fit" % [carried[id], id]
	if Combat.attack_for(inv.selected_stack().id if inv.selected_stack() != null else &"") == null:
		return "no weapon in hand"
	return ""


static func slot_of(inv: Inventory, id: StringName) -> int:
	for i: int in inv.hotbar_size:
		if inv.stack_at(i) != null and inv.stack_at(i).id == id:
			return i
	return -1


func player() -> Player:
	return _p


## Whom he is at (null: nobody).
func foe() -> HereticSim:
	return _foe


## One tick of the game with him in it.
func step() -> void:
	play()
	_main.step_combat(TICK)


## His part of a tick; the arena's is the caller's (step, party_bot.gd).
func play() -> void:
	_tick += 1
	_p.begin_tick()
	if _p.vitals.alive():
		_act()
	else:
		_p.tick_controls(Vector2i.ZERO, _p.sim_position, false, false, false, TICK)


## `lost` or `won`; then how it went is in `fight`.
func over(won: bool, lost: bool) -> bool:
	fight.seconds = (_tick - from_tick) * TICK
	fight.hp = _p.vitals.hp
	fight.potions = _potions_at_first - _p.inventory.count_of(&"potion_healing")
	fight.result = "down" if lost else "won" if won else "late"
	return fight.result != "late"


# --- his keys and mouse ---------------------------------------------------------------------------------------

func _act() -> void:
	_foe = _pick()
	_watch_walk()
	_down_one = _to_lift()
	var threats: Array[Threat] = _heeded()
	var sees: bool = _has_foe() and _sees()
	var dir: Vector2i = _best_dir(threats, sees)
	if _p.vitals.dashing():
		dir = _p.vitals.dash_dir  # the keys he dashed with are down yet: a new way in its first ticks turns it (#1460)
	var mouse: Vector2 = _aim() if _has_foe() else _p.sim_position
	var click: bool = false
	var skill: int = -1
	var dash: bool = false
	var ready: bool = _p.dash_goes(true)  # pressed before it can go it would wait, and go off when nothing is coming any more
	var lands_at: int = _skill_ticks(_p.action_skill) if Skills.num_i(_p.action_skill, "cuts") > 0 else Player.impact_tick_of(_p.action_item, _p.action_anim) if _p.action_anim >= 0 else 0
	var lands_in: int = (lands_at - _p.action_tick) / _p.pace() if _p.action_anim >= 0 else 0
	for t: Threat in threats:
		if dash or not ready or not t.hurts(_p.sim_position) or t.left > LATE and not (_p.action_anim < 0 and _walk_ticks(t) > t.left):
			continue
		if lands_in > 0 and lands_in + BREATH < t.left:
			continue  # what he has begun first, then off
		var out: Vector2i = _dash_dir(threats) if _means_to_dash(t) else Vector2i.ZERO
		if out != Vector2i.ZERO and (t.left <= LATE or not t.hurts(_p.sim_position + Vector2(out).normalized() * DASH_PX)):
			dash = true
			dir = out
	if _p.action_anim >= 0:
		_landed_at = _tick if lands_in <= 0 else -AFTER_TICKS
	var landed: bool = _p.action_anim < 0 and _tick - _landed_at < AFTER_TICKS if after else _p.action_anim >= 0 and lands_in <= 0
	if cancels and not dash and ready and landed and _has_foe() and _cut_dir(threats) != Vector2i.ZERO:
		_landed_at = -AFTER_TICKS
		dash = true
		dir = _cut_dir(threats)
	fight.dashes += int(dash)
	var lifts: bool = _down_one != null and not dash and _danger(threats) > LIFT_TICKS and _down_one.sim_position.distance_to(_p.sim_position) <= Config.REVIVE_REACH_PX - 4.0
	if lifts and _p.action_anim < 0:
		_p.tick_controls(Vector2i.ZERO, mouse, true, false, false, TICK, false, true)
		return
	var over: bool = casts_over and _p.swing_over()
	if (_p.action_anim < 0 or over) and not dash and not _p.vitals.dashing() and _has_foe():
		var due: int = _danger(threats)
		_off_by_dash = threats.all(func(t: Threat) -> bool: return t.left > due or not t.hurts(_p.sim_position) or _means_to_dash(t))
		var drink: int = slot_of(_p.inventory, &"potion_healing")
		var bottle: int = slot_of(_p.inventory, &"potion_poison")
		var burning: bool = dir != Vector2i.ZERO and _burns(_p.sim_position)
		if slot_of(_p.inventory, _weapon) < 0:  # its enchant went as it broke
			_weapon = Element.plain(_weapon)
		_hold(_weapon)
		if drinks and drink >= 0 and _p.vitals.hp <= drink_below and _lands(Config.DRINK_EFFECT_FRAME * Config.ACTION_FRAME_TICKS, Config.DRINK_ANIM, due):
			_p.inventory.select(drink)
			click = true
		elif casts and not burning and bottle >= 0 and _throws(sees and _back_in() <= 0) and _lands(Config.THROW_RELEASE_FRAME * Config.ACTION_FRAME_TICKS, RigData.Anim.THROW, due):
			_p.inventory.select(bottle)
			skill = Skills.Slot.IDENTITY
			mouse = _feet()
		elif not _may_begin() or _down_one != null or burning or _tick < _nearer_till or _rounds() and _foe.guards(_p.sim_position):
			pass  # to the one who is down first, or out of the fire, or nearer, or round the shield: a swing holds him where he stands
		else:
			var use: Vector2 = _uses(due) if casts and not over else Vector2.INF
			skill = _skill(sees, due) if casts and use == Vector2.INF else -1
			if use != Vector2.INF:
				click = true
				mouse = use
			elif skill >= 0:
				mouse = _skill_mouse(Skills.slot_skill(_p, skill))
			elif not over and _p.owed <= 0 and sees and _blow_ticks() > _back_in() and _in_reach() and _lands(Combat.impact_tick(_weapon), ItemDB.get_def(_weapon).action, due, Config.THIEF_PACE if Thief.blades(_p, _weapon) else 1):
				click = true
				mouse = _at()
	_p.tick_controls(dir, _by_hand(mouse), true, click, click, TICK, dash, false, false, skill)


## Where his mouse is when he means it to be at `mouse`: as far behind as his foe has come in `lag` ticks (nearer to himself, so much less), and `shake`
## degrees off.
func _by_hand(mouse: Vector2) -> Vector2:
	if lag <= 0 and shake <= 0.0:
		return mouse
	var me: Vector2 = _p.sim_position
	_mice.append(_aim() if _has_foe() else mouse)
	if _mice.size() > lag + 1:
		_mice.pop_front()
	_shaken = _shaken * SHAKE_KEEPS + _nerves.randfn(0.0, shake * sqrt(1.0 - SHAKE_KEEPS * SHAKE_KEEPS))
	var at: Vector2 = mouse + (_mice[0] - _mice[-1]) * mouse.distance_to(me) / maxf(_mice[-1].distance_to(me), 1.0)
	return me + (at - me).rotated(deg_to_rad(_shaken))


## Whether he will dash out of `t` if he has to: not every time, and he knows before he begins a swing that needs it.
func _means_to_dash(t: Threat) -> bool:
	if not _dash_plan.has(t.key):
		_dash_plan[t.key] = _rng.randf() < dash_chance
	return _dash_plan[t.key]


## What takes `ticks` to land has landed before the blow due in `due` ticks, with time to be off: a dash cuts what is left of body action `anim`, without
## one it has to end first. `pace`: so many of the action's ticks go by in one.
func _lands(ticks: int, anim: int, due: int, pace: int = 1) -> bool:
	ticks /= pace
	var dashes: bool = _off_by_dash and _p.vitals.stamina >= _p.dash_cost() and _p.vitals.dash_cooldown <= ticks
	return due > (ticks + LATE + 2 if dashes else Player.action_ticks(anim) / pace + WALK_OFF_TICKS)


func _clear(feet: Vector2) -> bool:
	return Combat.line_clear(_p.data, Combat.body_point(_p.sim_position), Combat.body_point(feet))


func _melee() -> bool:
	return _blow.kind == Combat.Kind.MELEE


func _in_reach() -> bool:
	return _far() + _gets_away(_blow_ticks()) <= (_blow.reach - 3.0 if _melee() else _blow.reach - 24.0)


## From the press to the hit of a plain blow.
func _blow_ticks() -> int:
	return Combat.impact_tick(_weapon) / (Config.THIEF_PACE if Thief.blades(_p, _weapon) else 1)


## The last half second of his foe's walk.
func _watch_walk() -> void:
	if _foe != _trail_of or _tick != _trail_at + 1:
		_trail.clear()
		_trail_of = _foe
	_trail_at = _tick
	if _foe != null and _foe.gone():
		_trail.clear()  # it does not walk there
	elif _foe != null:
		_trail.append(_foe.pos)
		if _trail.size() > 31:
			_trail.remove_at(0)


## How it walks (px a tick) by its last `ticks`.
func _pace_of_foe(ticks: int) -> Vector2:
	var n: int = mini(ticks, _trail.size() - 1)
	return (_trail[-1] - _trail[-1 - n]) / n if n > 0 else Vector2.ZERO


## Where his foe is `ticks` from now, off where it is, if it goes on as it walks; one that comes to him halts HALTS_PX before him.
func _walks_on(ticks: int) -> Vector2:
	var walk: Vector2 = _pace_of_foe(30) * ticks
	var nearer: float = walk.dot(_foe.pos.direction_to(_p.sim_position))
	var room: float = maxf(_foe.pos.distance_to(_p.sim_position) - HALTS_PX, 0.0)
	return walk * (room / nearer) if nearer > room else walk


## How much farther from him his foe is `ticks` from now if it goes on as it walks (px; 0: he does not mind it, or it comes nearer).
func _gets_away(ticks: int) -> float:
	if not closes or not _melee() or _foe == null:
		return 0.0
	return maxf(_pace_of_foe(6).dot(_p.sim_position.direction_to(_foe.pos)), 0.0) * ticks


## The cursor for a blow: a fighter points beside him, at his foe's side of his own middle.
func _at() -> Vector2:
	return Combat.aim_origin(_p.sim_position) + _p.sim_position.direction_to(_feet()) * 24.0 if _melee() else _aim()


# Whom he is at: a heretic (_foe). A bot whose foe is something else says so here.

func _has_foe() -> bool:
	return _foe != null


func _feet() -> Vector2:
	return _where(_foe)


## Where `h` is, or the shadow that is nowhere comes up.
static func _where(h: HereticSim) -> Vector2:
	return h.attack_at if h.gone() else h.pos


## Ticks until a blow can meet his foe (0: now): what lands sooner goes through the shadow that is not back yet. Who minds the circle times his blow by it; who does
## not strikes when he has seen it come up, `react` after that (NOT_YET till then).
func _back_in() -> int:
	if _foe == null or _foe.kind != HereticSim.SHADOW or _foe.state != HereticSim.State.ATTACK:
		return 0
	var left: int = _foe.num_i("gone") - _foe.state_ticks
	if dodges and _seen_foe(_foe) and (minds >= 1.0 or _drawn(_key(_foe), minds)):
		return maxi(left, 0)
	return NOT_YET if left + react > 0 else 0


## What goes for one attack of `h` from its first tick to its last.
func _key(h: HereticSim) -> int:
	return h.id * 1000003 + _tick - h.state_ticks


## Whether he is on his way round the horned one's shield: it does not turn from the first tick of an attack to the last of the stand after it. He sees that `react` late,
## and gives it up where there is no time left for a blow from there.
func _rounds() -> bool:
	return flanks and _melee() and _foe != null and _foe.kind == HereticSim.HORNED and _foe.state == HereticSim.State.ATTACK and _seen_foe(_foe) \
		and _foe.attack_len() - _foe.state_ticks > (ROUND_TICKS if _foe.slams() else _blow_ticks())


func _aim() -> Vector2:
	return Combat.body_centre(_feet())


## Whether it stays where it is for a while: what comes down later goes there, else where it is coming to.
func _stays() -> bool:
	return _foe.rooted() or _foe.stunned()


func _takes_poison() -> bool:
	return _foe.poison_ticks <= 0 and _foe.hp > Gear.attack_damage(_p.inventory.selected_stack(), _blow.damage)


## Whether `damage` fells the nearest one it reaches (whom a finisher meets).
func _falls_to(damage: int, reach: float) -> bool:
	var near: HereticSim = null
	for h: HereticSim in _a.heretics:
		if h.open() and (near == null or h.pos.distance_to(_p.sim_position) < near.pos.distance_to(_p.sim_position)):
			near = h
	return near != null and near.pos.distance_to(_p.sim_position) <= reach and near.hp + near.shield <= damage


## Whether he may begin something of his own now.
func _may_begin() -> bool:
	return true


## Something else in his bag that helps against it: in his hand now, and where to click with it (INF: nothing).
func _uses(_due: int) -> Vector2:
	return Vector2.INF


## How far from it he wants to stand.
func _want() -> float:
	return maxf(_blow.reach - 8.0 - _gets_away(_blow_ticks()), 4.0) if _melee() else stand


## Whether he backs off when it is nearer than that.
func _keeps_off() -> bool:
	return _careful() and not _melee()


## How far its body reaches out toward a blow (px).
func _body() -> float:
	return 0.0


## The way to tile `to`: with a berth round a boss that sleeps on while one goes by (BossFight.wakes_within), when there is one.
func _way_there(to: Vector2i) -> PackedVector2Array:
	var there: Callable = func(feet: Vector2) -> bool: return Aim.feet_cell(feet) == to
	var f: BossFight = _a.boss
	for berth: float in BERTHS_PX if f != null and f.sim != null and f.sim.state == BossSim.State.SLEEP and f.wakes_within < INF else PackedFloat32Array():
		var shut: Array[Vector2i] = []
		for y: int in range(f.room.walk.position.y, f.room.walk.end.y):
			for x: int in range(f.room.walk.position.x, f.room.walk.end.x):
				var c: Vector2i = Vector2i(x, y)
				if Arena.spawn_feet(c).distance_to(f.sim.pos) < f.wakes_within + berth and not _p.data.blockers.has(c):
					_p.data.blockers[c] = true
					shut.append(c)
		var by: PackedVector2Array = Movement.way_to(_p.data, _p.sim_position, there, way_tiles)
		for c: Vector2i in shut:
			_p.data.blockers.erase(c)
		if not by.is_empty():
			return by
	return Movement.way_to(_p.data, _p.sim_position, there, way_tiles)


## Whether a blow at it would meet nothing on the way.
func _sees() -> bool:
	return _clear(_feet()) and _shows(_feet())


func _shows(at: Vector2) -> bool:
	return not hunts_seen or eyes.call(at)


func _may_stand(at: Vector2) -> bool:
	if within.has_area() and within.has_point(Aim.feet_cell(_p.sim_position)) and not within.has_point(Aim.feet_cell(at)):
		return false
	return Movement.can_stand(_p.data, at)


## What it costs him besides to end a walk at `at`.
func _place_cost(_at_px: Vector2) -> float:
	return 0.0


func _far() -> float:
	return _feet().distance_to(_p.sim_position)


func _hold(item: StringName) -> void:
	var i: int = slot_of(_p.inventory, item)
	if i >= 0:
		_p.inventory.select(i)


## The nearest he sees, else the nearest; the one he is at, unless another is a good deal nearer.
func _pick() -> HereticSim:
	if first != null and first.alive() and first.pos.distance_to(_p.sim_position) < FIRST_PX and _shows(first.pos):
		return first
	if roams and not hides and _foe != null and _foe.alive() and _no_way.get(_foe.id, 0) <= _tick:
		var far_off: float = _foe.pos.distance_to(_p.sim_position)  # only for a nearer one, or one who is after somebody: two far ones seen through gaps in the walls had him walk to and fro for good
		if not _a.heretics.any(func(h: HereticSim) -> bool: return h.alive() and _no_way.get(h.id, 0) <= _tick and (h.has_target or h.pos.distance_to(_p.sim_position) <= far_off or hunts_seen and not _shows(_foe.pos) and _shows(h.pos)) and _clear(h.pos)):
			return _foe
	var best: HereticSim = null
	var least: float = INF
	for h: HereticSim in _a.heretics:
		if h.alive() and (h.has_target or not hides):
			var at: Vector2 = _where(h)
			var far: float = at.distance_to(_p.sim_position) + (0.0 if _clear(at) else 1000.0) + (0.0 if _shows(at) else 2000.0) + (GONE_FAR_PX if h.gone() else 0.0) - (SWITCH_PX if h == _foe else 0.0)
			if _no_way.get(h.id, 0) > _tick:
				far += 10000.0
			if far < least:
				least = far
				best = h
	return best


# --- where he goes ----------------------------------------------------------------------------------------------

## The direction (or none) to walk now: of every direction walked for one of LOOK's times and then stood still, the one whose next moments hurt
## least and end nearest to where he wants to stand.
func _best_dir(threats: Array[Threat], sees: bool) -> Vector2i:
	var lifts: bool = _down_one != null
	sees = _clear(_down_one.sim_position) if lifts else sees
	var waits: bool = lifts and sees or not lifts and stay != Vector2.INF and not (_has_foe() and _clear(_feet()) if hunts_seen else sees) and (not _has_foe() or _tick < seeks_from)
	waited += int(waits and not lifts)
	if not _has_foe() and not waits and not lifts:
		return _off_fire()
	var goal: Vector2 = _down_one.sim_position if lifts else stay if waits else _feet()
	var want: float = 0.0 if waits or lifts else _want()
	var gets_on: bool = _p.sim_position.distance_to(_was) > 4.0 or _p.action_anim >= 0 or waits and not lifts or sees and not lifts and (_in_reach() or _far() <= want + 4.0)
	if gets_on:
		_was = _p.sim_position
		_was_at = _tick
	if sees and _tick - _was_at > HUNG_TICKS:  # sight is a line, the body is not: he hangs on a corner before one he sees
		_round_till = _tick + 3 * WAY_TICKS
	if _foe == null or _foe.hp != _foe_hp or not sees or _p.action_anim < 0 and not _in_reach():
		_nearer_till = _nearer_till if _foe != null and _foe.hp == _foe_hp else 0
		_foe_hp = _foe.hp if _foe != null else 0
		_foe_hp_at = _tick
	elif _tick - _foe_hp_at > NOTHING_TICKS:  # what he shoots goes into a corner that his eye is past: nearer
		_round_till = _tick + 3 * WAY_TICKS
		_nearer_till = _round_till
		_foe_hp_at = _tick
	var apart: bool = _p.sim_position.distance_to(goal) > want + 4.0 and _low_between(_p.sim_position, goal)  # he sees over it and does not walk over it
	if not apart and (_clear(stay) if waits and not lifts else sees and _tick >= _round_till):
		_way.clear()
	else:  # round the corner
		var to: Vector2i = Aim.feet_cell(goal)
		if _way.is_empty() or _tick >= _way_again and (to != _way_to or _tick >= _way_again + WAY_KEPT_TICKS) or _tick - _was_at > HUNG_TICKS:
			_way_to = to
			_way = _way_there(to)
			_way_again = _tick + WAY_TICKS
			if _way.is_empty() and _foe != null and not lifts and not waits and not (sees and _in_reach()):
				_no_way[_foe.id] = _tick + NO_WAY_TICKS
			if not _way.is_empty() and (_tick - _was_at > HUNG_TICKS or not _walks_to(_way[0])):  # by the middle of his own tile first
				_way.insert(0, (Vector2(Vector2i((_p.sim_position / Config.TILE).floor())) + Vector2(0.5, 0.5)) * Config.TILE)
				_way_again = _tick + 3 * WAY_TICKS
				_was_at = _tick
		var along: Vector2i = Movement.along(_way, _p.sim_position)
		if threats.is_empty() and along != Vector2i.ZERO and not _burns(_p.sim_position) and not _burns(_p.sim_position + Vector2(along).normalized() * AHEAD_PX):
			return along
		want = 0.0
		if not _way.is_empty():
			goal = _way[0]
	var best: Vector2i = Vector2i.ZERO
	var best_cost: float = INF
	var rounds: bool = _rounds()
	for d: Vector2i in DIRS:
		var v: Vector2 = Vector2(d).normalized() * Config.WALK_SPEED * TICK
		for stop: int in (LOOK if d != Vector2i.ZERO else PackedInt32Array([0])):
			var at: Vector2 = _p.sim_position
			var cost: float = 0.0 if d == Vector2i.ZERO else 0.3
			var done: int = 0
			for look: int in LOOK:
				if look <= stop:
					var to: Vector2 = at + v * (look - done)
					if _may_stand(to):
						at = to
					else:
						cost += 4.0 if done == 0 else 1.0
				for t: Threat in threats:
					if t.left > done and t.left <= look and t.hurts(at):
						cost += t.cost * (10.0 + 0.5 * maxf(t.way_out(at), 0.0))  # too late to be out of it: as far as he gets
				for fire: Arena.Fire in _a.fires + _a.pools:
					if fire.pos.distance_to(at) <= fire.radius + 3.0:
						cost += 4.0 + (20.0 if look >= 24 else 0.0)
				done = look
			var gap: float = at.distance_to(goal) - want
			cost += (absf(gap) if want == 0.0 or _keeps_off() else maxf(gap, 0.0)) * 0.12 + stop * 0.01 + _place_cost(at)
			if rounds and _foe.guards(at):
				cost += 2.0 + 4.0 * (1.0 - absf(Vector2(PlayerSim.facing_vector(_foe.facing)).angle_to(at - _foe.pos)) / (PI / 2.0))  # the nearer to its side the better
			if not _melee() and sees:
				cost += 6.0 if not Combat.line_clear(_p.data, Combat.body_point(at), Combat.body_point(goal)) else 0.0
				for h: HereticSim in _a.heretics:
					cost += maxf(CROWD_PX - _where(h).distance_to(at), 0.0) * 0.12 if _careful() and h.alive() else 0.0
			if cost < best_cost:
				best_cost = cost
				best = d
	_torn = _burns(_p.sim_position) and (_torn or best != Vector2i.ZERO and best == -_goes)
	if _torn and threats.is_empty() and _off_fire() != Vector2i.ZERO:
		best = _off_fire()
	_goes = best
	return best


## Whether water or lava (WorldData.BLOCK_WATER) lies on the straight line from `a` to `b`, feet both: an eye and a shot pass over it, a walk does not. Without this he
## walked at whom he saw across a pool of lava, a step round it and back again, for minutes.
func _low_between(a: Vector2, b: Vector2) -> bool:
	var bits: PackedByteArray = _p.data.blocked_grid()
	var steps: int = ceili(a.distance_to(b) / (Config.TILE / 4.0))
	for i: int in steps + 1:
		var c: Vector2i = Vector2i((a.lerp(b, float(i) / maxi(steps, 1)) / Config.TILE).floor())
		if _p.data.in_bounds(c) and (bits[c.y * _p.data.size.x + c.x] & WorldData.BLOCK_WATER) != 0:
			return true
	return false


## With nobody to fight: the shortest way off ground that burns (ZERO: it does not, or there is none).
func _off_fire() -> Vector2i:
	var best: Vector2i = Vector2i.ZERO
	var least: int = OFF_FIRE_TICKS if _burns(_p.sim_position) else 0
	for d: Vector2i in DIRS.slice(1):
		var at: Vector2 = _p.sim_position
		for i: int in range(1, least):
			at += Vector2(d).normalized() * Config.WALK_SPEED * TICK
			if not _may_stand(at):
				break
			if not _burns(at):
				least = i
				best = d
				break
	return best


## Whether he gets to `point`, a tile off, as Movement.along walks him there.
func _walks_to(point: Vector2) -> bool:
	var at: Vector2 = _p.sim_position
	for i: int in 3 * WAY_TICKS:
		var dir: Vector2i = Movement.along(PackedVector2Array([point]), at)
		if dir == Vector2i.ZERO:
			return true
		var next: Vector2 = Movement.step(_p.data, at, dir, TICK)
		if next == at:
			return false
		at = next
	return false


## Whether the ground burns under feet at `at` (a corruption pool too).
func _burns(at: Vector2) -> bool:
	return (_a.fires + _a.pools).any(func(f: Arena.Fire) -> bool: return f.pos.distance_to(at) <= f.radius + 1.0)


## Ticks to walk straight out of threat `t`.
func _walk_ticks(t: Threat) -> int:
	return ceili(t.way_out(_p.sim_position) / (Config.WALK_SPEED * TICK)) + 2


## Where a dash ends clear of what is coming and with the most room (none: ZERO).
func _dash_dir(threats: Array[Threat]) -> Vector2i:
	var best: Vector2i = Vector2i.ZERO
	var best_cost: float = INF
	for d: Vector2i in DIRS.slice(1):
		var to: Vector2 = _p.sim_position + Vector2(d).normalized() * DASH_PX
		if not _may_stand(to):
			continue
		var cost: float = _place_cost(to)
		for t: Threat in threats:
			cost += t.cost if t.hurts(to) else 0.0
		for fire: Arena.Fire in _a.fires + _a.pools:
			cost += 4.0 if fire.pos.distance_to(to) <= fire.radius else 0.0
		for h: HereticSim in _a.heretics:
			cost += maxf(CROWD_PX - _where(h).distance_to(to), 0.0) * 0.05 if h.alive() else 0.0
		if cost < best_cost:
			best_cost = cost
			best = d
	return best


## Whether nothing burns at `at` and nothing he has seen comes down there.
func _safe(at: Vector2, threats: Array[Threat]) -> bool:
	return not _burns(at) and not threats.any(func(t: Threat) -> bool: return t.hurts(at))


## Where a dash that only cuts a swing goes: with a bow or the light away, else to where he is still beside his foe after it, clear of what is coming
## (ZERO: nowhere).
func _cut_dir(threats: Array[Threat]) -> Vector2i:
	var best: Vector2i = Vector2i.ZERO
	var best_cost: float = INF
	for d: Vector2i in DIRS.slice(1):
		var to: Vector2 = _p.sim_position + Vector2(d).normalized() * DASH_PX
		if not _may_stand(to):
			continue
		var cost: float = absf(to.distance_to(_feet()) - _want()) + _place_cost(to)
		if cost < best_cost and _safe(to, threats):
			best_cost = cost
			best = d
	return best


# --- what he sees coming ----------------------------------------------------------------------------------------

## Whether he walks up to his foe within `ticks`, nobody doing anything meanwhile.
func walks_up(ticks: int) -> bool:
	for t: int in ticks:
		_tick += 1
		_foe = _pick()
		if _sees() and _in_reach():
			return true
		_p.sim_position = Movement.step(_p.data, _p.sim_position, _best_dir([], _sees()), TICK)
	return false


## He is at `feet` from here on, and knows no more whom he was after or by which way.
func set_down(feet: Vector2) -> void:
	_p.teleport(feet)
	_way.clear()
	_way_again = 0
	_no_way.clear()
	_foe = null
	_was_at = _tick


## Whether he is back at `stay` within `ticks`, nobody there to fight.
func walks_back(ticks: int) -> bool:
	for t: int in ticks:
		_tick += 1
		_foe = null
		if _p.sim_position.distance_to(stay) < Config.TILE:
			return true
		_p.sim_position = Movement.step(_p.data, _p.sim_position, _best_dir([], false), TICK)
	return false


## Ticks until he is hit where he stands on tick `t`, as far as he has seen (999: he is not).
func due_at(t: int) -> int:
	_tick = t
	return _danger(_threats())


## Ticks until the first threat that hurts where he stands (999: none).
func _danger(threats: Array[Threat]) -> int:
	var due: int = 999
	for t: Threat in threats:
		if t.hurts(_p.sim_position):
			due = mini(due, t.left)
	return due


## The blows he has seen coming by now (a novice: none).
func _threats() -> Array[Threat]:
	var out: Array[Threat] = []
	if not dodges:
		return out
	for h: HereticSim in _a.heretics:
		if h.burst_in > 0 and _seen(-h.id, h.pos):
			out.append(_circle(h.id, h.burst_in, h.num("damage"), h.pos, h.num("burst_radius_px")))
		if h.state == HereticSim.State.ATTACK and h.alive() and not h.stunned() and _seen_foe(h):
			_of_foe(h, out)
	for b: BossFight.Bolt in _a.bolts + _a.spits:
		if not b.done:
			var key: int = _aimed.get(b.shooter, -1 - b.id * 2)
			if eyes.is_valid():
				var by_sight: int = _flying(b.id, b.shooter, b.pos)
				if by_sight == 0:
					continue
				key = by_sight if by_sight != 1 else key
			out.append(_shot(key, 0, b.damage, b.pos, b.dir, b.left * b.speed * TICK, b.speed))
	for f: Arena.Flask in _a.bombs:
		var by_sight: int = _flying(f.id, f.owner_id, f.target) if eyes.is_valid() else 1
		if by_sight == 0:
			continue
		var t: Threat = _circle(-2 - f.id * 2, ceili(f.pos.distance_to(f.target) / (Config.THROW_SPEED * TICK)), f.grade * 3.0,
			f.target + Vector2(0.0, Config.FEET_HEIGHT / 2.0), HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px"))
		t.act = _aimed.get(f.owner_id, 0) if by_sight == 1 else 0
		out.append(t)
	if _a.roof != null:
		for c: Vector2i in _a.roof.falls:
			var key: int = -7000000000000 - _a.roof.id(c)
			if _a.roof.left(c) > 0 and _seen(key, LooseRoof.middle(c)):
				out.append(_circle(key, _a.roof.left(c), Config.BOSS_PILLARS["player_damage"], LooseRoof.middle(c), LooseRoof.radius_px()))
	return out


## Those of them he minds.
func _heeded() -> Array[Threat]:
	var all: Array[Threat] = _threats()
	return all if minds >= 1.0 else all.filter(func(t: Threat) -> bool: return _drawn(t.act if t.act != 0 else t.key, minds) or _sure(t))


## Whether he minds `t` however few of the others he does.
func _sure(_t: Threat) -> bool:
	return false


func _drawn(what: int, share: float) -> bool:
	if not _minded.has(what):
		_minded[what] = _minding.randf() < share
	return _minded[what]


## Whether he keeps the distance and holds his blows now.
func _careful() -> bool:
	return dodges and (cares >= 1.0 or _drawn(9000000000000 + _tick / CARE_TICKS, cares))


## Whether what goes by `key` has been there to see for `react` ticks (a second leap or charge is a new one).
func _seen(key: int, at: Vector2 = Vector2.INF) -> bool:
	if eyes.is_valid() and at != Vector2.INF and not _since.has(key) and not eyes.call(at):
		return false
	return _tick - _since.get_or_add(key, _tick) >= react


func _seen_foe(h: HereticSim) -> bool:
	var key: int = _key(h)
	var out: bool = _seen(key, _where(h))
	if _since.has(key):
		_shown[h.id] = Vector2i(_since[key], _tick)
	return out


## With `eyes`, what he makes of shot or flask `id` of foe `by`, at (or to land at) `at`: 0 nothing yet, 1 it is what he saw that foe about to do, else its own
## key: he sees it only now that it is in the air. One he saw being let go he has known since he saw the foe begin.
func _flying(id: int, by: int, at: Vector2) -> int:
	var key: int = -8000000000000 - id * 2
	if not _since.has(key - 1):  # the first look at it
		var let_go: bool = _shown.get(by, Vector2i(0, -1000)).y >= _tick - 3
		_since[key - 1] = int(let_go)
		if let_go:
			_since[key] = _shown[by].x
	if not _seen(key, at):
		return 0
	return 1 if _since[key - 1] == 1 else key


## What foe `h`, which has begun its attack, is about to do.
func _of_foe(h: HereticSim, out: Array[Threat]) -> void:
	var key: int = _key(h)
	var left: int = h.telegraph() - h.state_ticks
	var gap: int = h.num_i("elite_gap")
	_aimed[h.id] = key
	match h.kind:
		HereticSim.HORNED when h.slams():
			if left >= 0:
				out.append(_circle(key, left, h.num("slam_damage"), h.attack_at, h.num("slam_radius_px")))
		HereticSim.SHADOW:
			if left >= 0:
				out.append(_circle(key, left, h.num("damage"), h.attack_at, h.num("strike_radius_px")))
		HereticSim.SCORCHER:
			if left >= 0:
				for at: Vector2 in _a.line_of(h):
					out.append(_circle(key, left, h.num("damage") + h.num("fire_damage") * 3.0, at, HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px")))
		HereticSim.KNIFE, HereticSim.HORNED:
			if left < 0 and h.again() and h.kind == HereticSim.KNIFE:
				left += gap
			if left >= 0:
				var t: Threat = _circle(key, left, h.num("damage"), h.pos, Config.HERETIC_HIT_REACH_PX)
				t.shape = Threat.Shape.ARC
				t.dir = h.attack_dir
				t.arc_deg = Config.HERETIC_HIT_ARC_DEG
				out.append(t)
		HereticSim.CROSSBOW:
			for i: int in h.blows() - 1:  # an elite's next bolt
				left += gap if left < 0 else 0
			if left >= 0:
				for dir: Vector2 in Arena.shot_dirs(h):
					out.append(_shot(key, left, h.num("damage"), Combat.body_point(h.pos), dir, h.num("bolt_range_px"), h.num("bolt_speed")))
		HereticSim.ROOT:
			if left >= 0:
				for dir: Vector2 in Arena.spit_dirs(h):
					out.append(_shot(key, left, h.num("damage"), Combat.body_point(h.pos), dir, h.num("bolt_range_px"), h.num("bolt_speed")))
		HereticSim.FIREBOMB:
			if left >= 0 and h.ring:
				for at: Vector2 in _a.fire_spots(h):
					out.append(_circle(key, left, h.num("damage") * 3.0, at, h.num("fire_radius_px")))
			elif left >= 0:
				out.append(_circle(key, left + ceili(h.pos.distance_to(h.attack_at) / (Config.THROW_SPEED * TICK)), h.num("damage") * 3.0, h.attack_at,
					h.num("fire_radius_px")))
		HereticSim.FLAGELLANT, HereticSim.HOUND:
			var t: Threat = Threat.new()
			t.key = key
			t.shape = Threat.Shape.LINE
			t.at = h.pos
			t.dir = h.attack_dir
			t.length = h.num("charge_px") - h.charge_px
			t.half = h.num("hit_radius_px")
			t.cost = h.num("damage")
			t.left = maxi(left, 0) + maxi(floori((h.pos.distance_to(_p.sim_position) - t.half) / (h.num("charge_speed") * Arena.heretic_speed(h) / h.base_speed() * TICK)), 0)
			out.append(t)
		HereticSim.BLOATED:
			out.append(_circle(key, maxi(left, 0), h.num("damage"), h.pos, h.num("burst_radius_px")))


static func _circle(key: int, left: int, cost: float, at: Vector2, radius: float) -> Threat:
	var t: Threat = Threat.new()
	t.key = key
	t.left = left
	t.cost = cost
	t.at = at
	t.radius = radius
	return t


## A bolt let go in `left` ticks from ground point `from`: it is drawn higher and hits the drawn figure (Combat.shot_hits_body), so the feet it
## hurts lie round a line that much lower, farther to the sides of a bolt that flies across the picture than of one that flies up or down it
## (up: Combat.lifted, whichever way of the map that is).
func _shot(key: int, left: int, cost: float, from: Vector2, dir: Vector2, length: float, speed: float, drags: bool = true) -> Threat:
	var t: Threat = Threat.new()
	t.key = key
	t.shape = Threat.Shape.LINE
	t.cost = cost
	t.at = from + Combat.lifted(Config.SHOT_DRAW_LIFT_PX - Config.BODY_HIT_HEIGHT_PX / 2.0)
	t.dir = dir
	t.length = length
	var up: Vector2 = Combat.lifted(1.0)
	var box: Dictionary[Vector2, float] = {up.orthogonal(): Config.BODY_HIT_RADIUS_PX, up: Config.BODY_HIT_HEIGHT_PX / 2.0}
	var to: Vector2 = _p.sim_position - t.at
	var into: float = 0.0  # how far it flies till it is inside both ways
	t.half = 0.0
	for way: Vector2 in box:
		var along: float = dir.dot(way)
		t.half += box[way] * absf(dir.cross(way))
		if absf(along) > 0.01:
			into = maxf(into, (to.dot(way) * signf(along) - box[way]) / absf(along))
	t.left = left + floori(minf(into, to.length()) / (speed * TICK))
	var aside: float = (_p.sim_position - from).dot(dir.orthogonal())
	if drags and Talents.wears(_p, Talents.SPITS) and absf(aside) < Config.TALENT_DRAG_PX:  # slower from where it is so near him (Talents.drags; not a boss's)
		var near: float = maxf((_p.sim_position - from).dot(dir) - sqrt(Config.TALENT_DRAG_PX ** 2 - aside ** 2), 0.0)
		t.left = left + floori((minf(into, to.length()) + maxf(minf(into, to.length()) - near, 0.0) * (100.0 / Config.TALENT_DRAG_PCT - 1.0)) / (speed * TICK))
	return t


# --- his skills ---------------------------------------------------------------------------------------------------

## The herbalist's bottle of poison: on who is not poisoned and would not fall to the next blow.
func _throws(sees: bool) -> bool:
	return _p.class_id() == Potions.HERB_CLASS and only in [&"", &"potion_throw"] and not never.has("potion_throw") and sees and _takes_poison() \
		and _far() < Config.THROW_RANGE_PX - 4.0 and Skills.refusal(_p, Skills.Slot.IDENTITY).is_empty()


## The skill key worth pressing now, with a blow due in `due` ticks (-1: none).
func _skill(sees: bool, due: int) -> int:
	for slot: int in [Skills.Slot.SIGNATURE, Skills.Slot.CHOICE, Skills.Slot.WEAPON, Skills.Slot.IDENTITY]:
		var id: StringName = Skills.slot_skill(_p, slot)
		if (only.is_empty() or id == only) and not never.has(id) and Skills.refusal(_p, slot).is_empty() and _worth(id, sees and _skill_ticks(id) > _back_in()) and _lands(_skill_ticks(id), Skills.anim(id), due, maxi(Skills.num_i(id, "pace"), 1)):
			return slot
	return -1


## The tick of its action by which skill `id` has done what it does (a thief's flurry: its last cut).
func _skill_ticks(id: StringName) -> int:
	return Skills.impact_tick(id) + maxi(Skills.num_i(id, "cuts") - 1, 0) * Skills.num_i(id, "cut_ticks")


func _worth(id: StringName, sees: bool) -> bool:
	var far: float = _far()
	match id:
		&"potion_throw":
			return false
		&"taunt":
			return taunts != "never" and _taunts_whom(taunts == "guard")
		&"guardian_oath", &"heal", &"blessing", &"healing_mist":
			var worst: Player = _worst_off(id)
			return worst != null and worst.vitals.hp <= HEAL_BELOW
		&"rose_window":
			return sees and _p.vitals.hp <= HEAL_BELOW
		&"rockfall", &"arrow_rain", &"holy_burst", &"judgement", &"night_forest", &"moon_caps":
			return sees and far <= Skills.num_f(id, "range_px")
		&"ground_slam", &"bright_vein", &"evening_bell", &"bulwark":
			return sees and far + _gets_away(Skills.impact_tick(id)) <= Skills.num_f(id, "radius_px") - 4.0
		Thief.SLIP:  # past his foe and out of what is coming, when there is a way
			var slip: Skills.Prepared = Skills.Prepared.new()
			if sees:
				Thief.pick(_p, _aim(), slip)
			return sees and slip.ok() and _may_stand(slip.throw_to) and _safe(slip.throw_to, _heeded())
		Thief.FINISHER:  # with most of his run, or on whom it fells: that gives the run back
			return sees and far + _gets_away(Skills.impact_tick(id)) <= Skills.num_f(id, "reach_px") - 3.0 + _body() and (_p.skills.resource >= FINISH_FROM or _falls_to(Thief.skill_damage(_p, id, _p.skills.resource), Skills.num_f(id, "reach_px")))
		&"star_rain":
			return _a.heretics.any(func(h: HereticSim) -> bool: return h.alive() and _shows(h.pos) and _a.casts.marked(_p, h))
	var reach: float = Skills.num_f(id, "reach_px")
	return sees and far + _gets_away(Skills.impact_tick(id)) <= (reach - 3.0 + _body() if _melee() else reach - 24.0)


## Those with him on the map, himself too.
func _party() -> Array[Player]:
	return _main.players_on(_a.map_id) if _main != null else [_p] as Array[Player]


## The one with the least health skill `id` reaches (himself too).
func _worst_off(id: StringName) -> Player:
	var reach: float = Skills.num_f(id, "range_px") if Skills.num_f(id, "range_px") > 0.0 else Skills.num_f(id, "radius_px")
	var worst: Player = null
	for q: Player in _party():
		if q.vitals.alive() and (worst == null or q.vitals.hp < worst.vitals.hp) and (q == _p or q.sim_position.distance_to(_p.sim_position) <= reach - 4.0 and _clear(q.sim_position)):
			worst = q
	return worst


## The one who is down and nearer to him than to any other (a cleric gets one up at once: he goes from farther).
func _to_lift() -> Player:
	var mine: Player = null
	for q: Player in _party():
		if q.vitals.life != Vitals.Life.DOWN or q == _p:
			continue
		var first_there: Player = null
		var least: float = INF
		for r: Player in _party():
			var far: float = r.sim_position.distance_to(q.sim_position) - (CROWD_PX if r.class_id() == "cleric" else 0.0) - (1000.0 if r.reviving else 0.0)
			if r.vitals.alive() and far < least:
				least = far
				first_there = r
		if first_there == _p:
			mine = q
	return mine


## Whether a taunt now would reach somebody; `off_another`: who is after another of the party.
func _taunts_whom(off_another: bool) -> bool:
	return _a.heretics.any(func(h: HereticSim) -> bool:
		return h.alive() and h.has_target and h.state != HereticSim.State.RETURN and h.pos.distance_to(_p.sim_position) <= _taunt_px() \
			and _clear(h.pos) and _shows(h.pos) and (not off_another or _is_another(h.target_id)))


## How far a taunt reaches (Skills.land).
func _taunt_px() -> float:
	return Skills.num_f(&"taunt", "pull_radius_px" if _a.kinds_on else "radius_px")


func _is_another(id: int) -> bool:
	return _party().any(func(q: Player) -> bool: return q != _p and q.vitals.alive() and q.get_instance_id() == id)


func _skill_mouse(id: StringName) -> Vector2:
	match id:
		&"heal", &"blessing", &"healing_mist", &"guardian_oath":
			return Combat.body_centre(_worst_off(id).sim_position)
		&"rose_window":
			return _p.sim_position
		&"rockfall", &"arrow_rain", &"judgement", &"night_forest", &"moon_caps":  # it comes down a while later: on who stays where he is, else where they are all coming to
			if leads and _foe != null:
				return _feet() if _stays() else _feet() + _walks_on(Skills.impact_tick(id) + Skills.num_i(id, "delay_ticks"))
			return _feet() if _stays() else _feet().lerp(_p.sim_position, 0.6)
		Thief.SLIP:
			return _aim()
		&"holy_burst", &"spirit_herd", &"upheaval":
			return _feet()
	return _at()
