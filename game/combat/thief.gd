class_name Thief
extends RefCounted
## docs/design/combat.md "시프": the sixth class as a trial, alone and with --test-thief only. He is no member of Config.CLASSES, so no save, message,
## menu or bot knows him; what is his own stands here and in Config's THIEF_ rows, and the lookups a class goes through (Combat.class_weapon, attack_of,
## Skills.kit_skill, resource_cap, NamesKo.class_name_of) ask here first.
##
## His blades: the swords of the game in his hand (no item of his own yet) cut twice as often (Config.THIEF_PACE) and less each. Blades are counted by
## the swing, whether it meets anybody or not, and the count goes on from one foe to the next: only every second one staggers and pushes what it cuts
## (a priest's shield and an elite's body alike) and wears the blade, or whoever he cuts could hardly move. A leader feels neither, as ever.
## The run (연계) is his meter (SkillState.resource): every blade that meets somebody adds to it and each point of it makes the next blades cut deeper;
## it fades once he has met nobody for a while and is gone with any blow that takes HP. It stands where the others' third blow does, so his blades
## have none. With another weapon in hand he fights as anybody does.

const ID: String = "thief"
## PROVISIONAL (by eye): the second blade of a pair as the sword's own frames show it, the other way round: from low, where the first one ended, through
## the arc on the same tick, up to where the next one starts.
const UP_FRAMES: PackedInt32Array = [5, 4, 2, 1, 0, 0, 0, 0]

static var _attack: Combat.Attack = null


## Whether `item` in the hand of `p` is one of his blades.
static func blades(p: Player, item: StringName) -> bool:
	return p != null and p.class_id() == ID and Gear.base(item) == Config.THIEF_WEAPON


static func attack() -> Combat.Attack:
	if _attack == null:
		_attack = Combat.Attack.new()
		_attack.item = Config.THIEF_WEAPON
		_attack.damage = Config.THIEF_DAMAGE
		_attack.reach = Config.THIEF_REACH_PX
		_attack.arc_deg = Config.THIEF_ARC_DEG
		_attack.hit_frame = Combat.attack_for(Config.THIEF_WEAPON).hit_frame
	return _attack


## What one blade of `stack` cuts at `run` points of the run: rounded once, or a point more or less on so small a number would eat the better blade.
static func damage(stack: ItemStack, run: int) -> int:
	return roundi(Gear.attack_damage(stack, Config.THIEF_DAMAGE * 100) * (100.0 + run * Config.THIEF_RUN_PCT) / 10000.0)


## Whether the blade `s` swings now is the second of its pair.
static func second(s: SkillState) -> bool:
	return s.blade == 1


## A blade was swung; `met`: it cut somebody.
static func swung(s: SkillState, met: bool) -> void:
	s.blade = 1 - s.blade
	if met:
		s.since_hurt = 0
		s.decay_tick = 0
		s.gain(ID, Config.THIEF_RUN_PER_BLADE)


## One tick of the run (SkillState.tick): it fades once nobody was met for a while; who is down has none.
static func tick(s: SkillState, alive: bool) -> void:
	if not alive:
		s.resource = 0
	if s.since_hurt < Config.THIEF_RUN_KEPT_TICKS:
		s.since_hurt += 1
		return
	s.decay_tick += 1
	if s.decay_tick >= Config.THIEF_RUN_FADE_TICKS:
		s.decay_tick = 0
		s.resource = maxi(s.resource - 1, 0)


## A blow took HP: the run is over. Returns what it was.
static func broken(s: SkillState) -> int:
	var had: int = s.resource
	s.resource = 0
	return had


## Whose clothes and signature class `class_id` is drawn in: his are not drawn yet.
static func look(class_id: String) -> String:
	return Config.THIEF_LOOK if class_id == ID else class_id
