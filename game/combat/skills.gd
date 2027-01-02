class_name Skills
extends RefCounted
## M9a: the skill kit (● gameplay-design §2.2 R42, the hybrid of four slots): which skill sits in which slot, when a skill may
## start (the common refusals), the near-cursor ally pick every heal and buff uses (● §2.1 R42), the class resources' caps and
## the signature's spend, and what each built skill does when it lands. Pure rules on Player / Arena; the offline game
## (core/main.gd) calls land() on a skill's impact frame, the player (actors/player.gd) calls prepare() when a skill key is
## pressed. M9a was offline; M9c: in sessions the host calls prepare() again on its own state for a SKILL / THROW request and
## land() on the impact frame (net/session_host.gd), every member keeps `skills_on`.
##
## Slots (● R42): 1 identity (fixed per class), 2 weapon (decided by the held class weapon: Config.SKILL_BY_WEAPON), 3 choice
## (an unlock pool: not in the slice count "5클래스 × 고정 2 + 무기군 5 = 15", so the slot stays locked), R signature (fixed,
## spends the class resource). Keys 1 2 3 R are ○ §1. The content of every skill is not designed (R42: "각 클래스의 스킬 내용은
## 층 3에서 정하고"): the five identity skills built here are PROVISIONAL placeholders fitted to the ● class roles (game-concept
## §3), one table of numbers each (Config.SKILLS), so the human can swap them cheaply. The weapon skills and the signatures are
## named (Config.SKILL_BY_WEAPON, SKILL_KITS) and come in M9b; a key whose skill has no table row is refused "not built yet".
##
## A skill plays a body action the slice already has (Config.SKILLS "anim": magic, bow, pickaxe, throw; no new art) and lands on
## its impact frame ("impact"). It is committed when it lands: the cooldown starts then (game ticks) and a signature spends
## its resource then; a hit before that cuts the action off and nothing is spent (the M6 drink rule).
##
## M9b builds the other ten, the same way (PROVISIONAL placeholders, one table of numbers each in Config.SKILLS): the weapon
## skills (key 2, the held class weapon decides: the paladin's crushing blow, the archer's fan shot, the cleric's holy burst, the
## miner's heavy strike, the herbalist's sweep; a tier-1 weapon lands its Config.GEAR_T1_DAMAGE_PCT and wears once per use, like
## its basic attack) and the signatures (key R, spending the class resource when they land: the guardian oath, the arrow rain,
## the blessing, the rockfall, the healing mist). The skills aimed at a point (POINT_SKILLS) take the cursor pulled in to their
## range and to the last point before a wall (reach_point) when the key is pressed.

enum Slot { IDENTITY, WEAPON, CHOICE, SIGNATURE }

const SLOT_NAMES: PackedStringArray = ["identity", "weapon", "choice", "signature"]
const SLOT_KEYS: PackedStringArray = ["1", "2", "3", "R"]

## The five identity skills (M9a).
const TAUNT: StringName = &"taunt"
const PIERCING_ARROW: StringName = &"piercing_arrow"
const HEAL: StringName = &"heal"
const GROUND_SLAM: StringName = &"ground_slam"
const POTION_THROW: StringName = &"potion_throw"
## M9b: the five weapon skills (key 2) and the five signatures (key R).
const CRUSHING_BLOW: StringName = &"crushing_blow"
const FAN_SHOT: StringName = &"fan_shot"
const HOLY_BURST: StringName = &"holy_burst"
const HEAVY_STRIKE: StringName = &"heavy_strike"
const SWEEP: StringName = &"sweep"
const GUARDIAN_OATH: StringName = &"guardian_oath"
const ARROW_RAIN: StringName = &"arrow_rain"
const BLESSING: StringName = &"blessing"
const ROCKFALL: StringName = &"rockfall"
const HEALING_MIST: StringName = &"healing_mist"
## The choice skills (slot 3, Config.CHOICE_SKILLS). Not in ALL, whose order is on the wire.
const JUDGEMENT: StringName = &"judgement"
const UPHEAVAL: StringName = &"upheaval"
const SPIRIT_HERD: StringName = &"spirit_herd"
const NIGHT_FOREST: StringName = &"night_forest"
const BULWARK: StringName = &"bulwark"
const STAR_RAIN: StringName = &"star_rain"
const EVENING_BELL: StringName = &"evening_bell"
const ROSE_WINDOW: StringName = &"rose_window"
const BRIGHT_VEIN: StringName = &"bright_vein"
const MOON_CAPS: StringName = &"moon_caps"
## M9b: the skills aimed at a point (prepare() puts the cursor, pulled in by reach_point, into Prepared.throw_to).
const POINT_SKILLS: Array[StringName] = [&"holy_burst", &"arrow_rain", &"rockfall", &"healing_mist"]
## M9c: every skill of the slice in a fixed order (its index names it on the wire: a skill's shot event, NetProtocol).
const ALL: Array[StringName] = [&"taunt", &"piercing_arrow", &"heal", &"ground_slam", &"potion_throw", &"crushing_blow",
	&"fan_shot", &"holy_burst", &"heavy_strike", &"sweep", &"guardian_oath", &"arrow_rain", &"blessing", &"rockfall",
	&"healing_mist"]

## The damaging identity skills and signatures: they take the class's best weapon in the bag (class_damage).
const CLASS_GEAR_SKILLS: Array[StringName] = [&"piercing_arrow", &"ground_slam", &"arrow_rain", &"rockfall"]

## Why a skill key was refused (logs, tests; the HUD shows a mark, it has no font).
const WHY_LOCKED: String = "the choice slot is not in the slice"
const WHY_SHUT: String = "the class's page has not opened it yet"
const WHY_NO_LIGHT: String = "not in the altar's light"
const WHY_LATER: String = "not built yet"
const WHY_NO_SKILL: String = "no skill in that slot"
const WHY_NO_WEAPON: String = "hold your class weapon"
const WHY_DOWN: String = "down"
const WHY_DEAD: String = "dead"
const WHY_CARRYING: String = "carrying the altar"
const WHY_PANEL: String = "a panel is open"
const WHY_BUSY: String = "mid-action"
const WHY_COOLDOWN: String = "cooling down"
const WHY_RESOURCE: String = "not enough"
const WHY_NO_ALLY: String = "no ally near the cursor"
const WHY_ALLY_FAR: String = "that ally is out of range"
const WHY_ALLY_DOWN: String = "that ally is down"
const WHY_FULL_HP: String = "full hp"
const WHY_NO_MARK: String = "hit a foe first"
## The thief's (Thief): nobody near the cursor to get behind, no place to stand there, nobody before him to finish.
const WHY_NO_FOE: String = "no foe near the cursor"
const WHY_NO_ROOM: String = "no room behind it"
const WHY_NONE_IN_REACH: String = "no foe in reach"
const WHY_NO_ARENA: String = "no arena"
## M9b: the held class weapon is broken while Gear.broken_unusable (Config.GEAR_BROKEN_UNUSABLE, off: a broken weapon works as its
## base, so its skill does too).
const WHY_BROKEN: String = "broken"
## M10a: the player prays at the altar (Player.prayer_role: its move keys are answers, nothing else starts; README "M10a F").
const WHY_PRAYING: String = "praying"
## playtest2 dungeon2-q5: a blow cut the skill's action before its impact (Player.take_hit; nothing was spent): said on the skill line.
const WHY_CUT: String = "cut by a blow"


## The skill in slot `slot` of class `class_id` (Config.SKILL_KITS; the weapon slot: the held class weapon's,
## Config.SKILL_BY_WEAPON), &"" for none.
static func kit_skill(class_id: String, slot: int) -> StringName:
	if class_id == Thief.ID:
		return Config.THIEF_KIT[slot] if slot >= 0 and slot < Config.THIEF_KIT.size() else &""
	if slot == Slot.WEAPON:
		return Config.SKILL_BY_WEAPON.get(Combat.class_weapon(class_id), &"")
	var kit: Array = Config.SKILL_KITS.get(class_id, [])
	if slot < 0 or slot >= kit.size():
		return &""
	var id: StringName = kit[slot]
	return id


## The skill in slot `slot` of player `p`: its class's (kit_skill), in the choice slot the one it chose (&"": its page has opened none yet).
static func slot_skill(p: Player, slot: int) -> StringName:
	if slot != Slot.CHOICE:
		return kit_skill(p.class_id(), slot)
	return p.skills.choice


## Every skill of a class: those that it has, then those that it chooses from.
static func of_class(class_id: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for slot: int in SkillState.SLOT_COUNT:
		if slot != Slot.CHOICE and not kit_skill(class_id, slot).is_empty():
			out.append(kit_skill(class_id, slot))
	return out + choices(class_id)


## The skills class `class_id` can choose for slot 3, the first one first.
static func choices(class_id: String) -> Array[StringName]:
	var out: Array[StringName] = []
	var kit: Array = Config.THIEF_CHOICES if class_id == Thief.ID else Config.CHOICE_SKILLS.get(class_id, [])
	out.assign(kit)
	return out


## How many of them, the first ones, the world of collection `c` has opened to that class (● R113, Config.CHOICE_OPENS): by the rows of its own page.
## None for a class no world keeps a chosen skill of (the thief).
static func choices_open(class_id: String, c: Collection) -> int:
	if c == null or not Config.CLASSES.has(class_id):
		return 0
	var rows: int = c.page_count(class_id)
	var n: int = 0
	for need: int in Config.CHOICE_OPENS:
		n += int(rows >= need)
	return mini(n, choices(class_id).size())


## Whether choice skill `id` of player `p`'s class still waits for more rows of its page (SkillState.door).
static func shut(p: Player, id: StringName) -> bool:
	return p.skills.door >= 0 and choices(p.class_id()).find(id) >= p.skills.door


## Key 3 of player `p` in a session whose world has collection `c`, on the host and on his own machine: how many of his class's choice skills its page has
## opened (SkillState.door; `all`, the host's --test-choice: every one, -1), and the one his class chose there, or with none chosen, or one that is not
## open to him yet, the first. None open: none. Alone: Main._look_door, _fill_choice.
static func fill_choice(p: Player, c: Collection, all: bool) -> void:
	var cell: int = Config.CLASSES.find(p.class_id())
	if c == null or cell < 0:
		return
	p.skills.door = -1 if all else choices_open(p.class_id(), c)
	var kept: StringName = choice_numbered(p.class_id(), c.chosen_at(cell))
	p.skills.choice = &"" if p.skills.door == 0 else choice_of(p.class_id(), 0 if shut(p, kept) else c.chosen_at(cell))


## The choice skill of `class_id` with number `n` (its row's "number"); &"": none of this build's.
static func choice_numbered(class_id: String, n: int) -> StringName:
	for id: StringName in choices(class_id):
		if num_i(id, "number") == n:
			return id
	return &""


## What key 3 of class `class_id` holds where the world's cell for it says `n` (Collection.chosen_at): with none chosen the class's first.
static func choice_of(class_id: String, n: int) -> StringName:
	var kept: StringName = choice_numbered(class_id, n)
	var can: Array[StringName] = choices(class_id)
	return can[0] if kept.is_empty() and not can.is_empty() else kept


## Choice skill `id` as one byte on the wire: its class's place in Config.CLASSES and its row's number, the two a saved world keeps too.
static func choice_code(id: StringName) -> int:
	for class_id: String in Config.CHOICE_SKILLS:
		if choices(class_id).has(id):
			return Config.CLASSES.find(class_id) << 4 | num_i(id, "number")
	return 0


## The choice skill of byte `code` (&"": none of this build's).
static func choice_coded(code: int) -> StringName:
	return choice_numbered(Config.CLASSES[code >> 4], code & 15) if code >> 4 < Config.CLASSES.size() and code & 15 != 0 else &""


static func is_choice(id: StringName) -> bool:
	return Config.CHOICE_ROWS.has(id) or Config.THIEF_CHOICES.has(id)


## Skill `id` is aimed at a point (else along the aim or round the caster): POINT_SKILLS, and a choice skill with a range.
static func at_point(id: StringName) -> bool:
	return POINT_SKILLS.has(id) or Config.CHOICE_ROWS.has(id) and num_f(id, "range_px") > 0.0 and id != STAR_RAIN


## Why player `p` may not put choice skill `id` into slot 3 now ("" = it may): his page has not opened it (shut). `in_light`: it stands in the
## altar's light. A running cooldown
## refuses it too: the slot's, whichever skill started it, and it keeps the change out of a fight.
static func choose_refusal(p: Player, id: StringName, in_light: bool) -> String:
	if not choices(p.class_id()).has(id):
		return WHY_NO_SKILL
	if shut(p, id):
		return WHY_SHUT
	if not in_light:
		return WHY_NO_LIGHT
	return WHY_COOLDOWN if p.skills.cooldown(Slot.CHOICE) > 0 else ""


## The slot skill `id` sits in for class `class_id` (-1 = not in its kit).
static func slot_of(class_id: String, id: StringName) -> int:
	for slot: int in SkillState.SLOT_COUNT:
		if not id.is_empty() and kit_skill(class_id, slot) == id:
			return slot
	return -1


## Skill `id`'s numbers (Config.SKILLS, a choice skill's Config.CHOICE_ROWS); empty for none.
static func row_of(id: StringName) -> Dictionary:
	var row: Dictionary = Config.CHOICE_ROWS.get(id, {})
	return row if not row.is_empty() else Config.SKILLS.get(id, Config.THIEF_SKILLS.get(id, {}))


## Skill `id` has its numbers (row_of) and so is built.
static func built(id: StringName) -> bool:
	return not id.is_empty() and not row_of(id).is_empty()


## An action played with `item` is skill `id`'s (Player.action_item holds the skill id for a skill's action; the herbalist's
## throw keeps its potion there, it lands through Potions).
static func is_skill(item: StringName) -> bool:
	return built(item) and item != POTION_THROW


static func num_i(id: StringName, key: String) -> int:
	var row: Dictionary = row_of(id)
	var v: int = row.get(key, 0)
	return v


static func num_f(id: StringName, key: String) -> float:
	var row: Dictionary = row_of(id)
	var v: float = row.get(key, 0.0)
	return v


## The body action skill `id` plays (RigData.Anim).
static func anim(id: StringName) -> int:
	return num_i(id, "anim")


## The tick of its action on which skill `id` lands.
static func impact_tick(id: StringName) -> int:
	return num_i(id, "impact") * Config.ACTION_FRAME_TICKS


## Skill `id`'s cooldown (game ticks, from the tick it lands).
static func cooldown_ticks(id: StringName) -> int:
	return num_i(id, "cooldown")


## M9c: skill `id` lets shots go (its table has a speed and a reach: the piercing arrow, the fan shot).
static func shoots(id: StringName) -> bool:
	return built(id) and num_f(id, "speed") > 0.0 and num_f(id, "reach_px") > 0.0


## M9c: the ticks a shot of skill `id` flies at most (its reach at its speed; Arena.skill_shot / fan_shot and a client's track).
static func shot_life(id: StringName) -> int:
	var speed: float = num_f(id, "speed")
	return ceili(num_f(id, "reach_px") / speed * Config.NET_TICK_RATE) if speed > 0.0 else 0


## M9c: the longest cooldown of any skill (a skills message's limit; v29: the choice skills' too, it carries their slot's), the largest
## class meter, the longest ward (a ward event's).
static func max_cooldown() -> int:
	var m: int = 0
	for id: StringName in Config.SKILLS:
		m = maxi(m, cooldown_ticks(id))
	for id: StringName in Config.CHOICE_ROWS:
		m = maxi(m, cooldown_ticks(id))
	return m


static func max_resource() -> int:
	var m: int = 0
	for class_id: String in Config.SKILL_RESOURCE_CAP:
		m = maxi(m, resource_cap(class_id))
	return m


static func max_ward_ticks() -> int:
	return num_i(GUARDIAN_OATH, "ward_ticks")


# --- class resources (Config "M9a 자원") ------------------------------------------------------------------

## The cap of class `class_id`'s meter (0 = no meter: the herbalist's material is items).
static func resource_cap(class_id: String) -> int:
	return Config.THIEF_RUN_MOST if class_id == Thief.ID else Config.SKILL_RESOURCE_CAP.get(class_id, 0)


## What player `p` has of its class resource now: the meter, or (the herbalist) the healing herbs it carries, any grade.
static func resource_of(p: Player) -> int:
	if p.class_id() == "herbalist":
		return p.inventory.count_of(Config.HERBALIST_MATERIAL_ITEM)
	return p.skills.resource


## What class `class_id`'s signature spends (the archer's is the least it needs: it spends all of its focus).
static func signature_cost(class_id: String) -> int:
	return num_i(Thief.FINISHER, "least") if class_id == Thief.ID else Config.SKILL_SIGNATURE_COST.get(class_id, 0)


## Player `p` has enough of its resource for its signature.
static func can_spend_signature(p: Player) -> bool:
	var cost: int = signature_cost(p.class_id())
	return cost > 0 and resource_of(p) >= cost


## Spends player `p`'s signature cost, all or nothing (the archer: all of its focus, at least the cost; the herbalist: that
## many healing herbs out of its inventory, any grade, the last stacks first). Returns what was spent (0 = nothing: too
## little).
static func spend_signature(p: Player) -> int:
	if not can_spend_signature(p):
		return 0
	var class_id: String = p.class_id()
	var cost: int = signature_cost(class_id)
	if class_id == "herbalist":
		var left: int = cost
		for slot: int in range(p.inventory.size() - 1, -1, -1):
			var s: ItemStack = p.inventory.stack_at(slot)
			if left > 0 and s != null and s.id == Config.HERBALIST_MATERIAL_ITEM:
				left -= p.inventory.remove(slot, mini(left, s.count))
		return cost - left
	if class_id == "archer" or class_id == Thief.ID:
		cost = p.skills.resource
	p.skills.spend(cost)
	return cost


# --- when a skill may start ---------------------------------------------------------------------------------

## Why player `p` may not start the skill of slot `slot` now ("" = it may): the choice slot with nothing in it is locked; the
## weapon slot without the class weapon held (M9b: or with it broken while Gear.broken_unusable); no skill or not built; down,
## dead, carrying the altar, a panel open, mid-action (an action that will still play, a dash, a stagger), cooling down, not
## enough resource (the signature). M9 review: `hotbar_slot` = the hotbar slot the press holds (-1 = the selected one; the host
## passes a SKILL request's slot, the one its sender's machine had selected, NetProtocol SKILL).
static func refusal(p: Player, slot: int, hotbar_slot: int = -1) -> String:
	if slot == Slot.CHOICE and slot_skill(p, slot).is_empty():
		return WHY_LOCKED if p.skills.door < 0 else WHY_SHUT
	var class_id: String = p.class_id()
	if slot == Slot.WEAPON:
		var held: ItemStack = held_stack(p, hotbar_slot)
		var weapon: StringName = Combat.class_weapon(class_id)
		if held == null or weapon.is_empty() or Gear.base(held.id) != weapon:
			return WHY_NO_WEAPON
		if p.gear_on and Gear.unusable(held):
			return WHY_BROKEN  # M9b: like the basic attack (Config.GEAR_BROKEN_UNUSABLE)
	var id: StringName = slot_skill(p, slot)
	if id.is_empty():
		return WHY_NO_SKILL
	if not built(id):
		return WHY_LATER
	if p.vitals.life == Vitals.Life.DOWN:
		return WHY_DOWN
	if p.vitals.life == Vitals.Life.DEAD:
		return WHY_DEAD
	if p.carrying_altar:
		return WHY_CARRYING
	if p.prayer_role == Prayer.Role.PRAYING:
		return WHY_PRAYING  # M10a
	if p.ui_locked:
		return WHY_PANEL
	if busy(p) and not p.swing_over():
		return WHY_BUSY
	return not_ready(p, slot)


## Why slot `slot` itself is not ready, whatever its player does ("" = it is).
static func not_ready(p: Player, slot: int) -> String:
	if p.skills.cooldown(slot) > 0:
		return WHY_COOLDOWN
	return WHY_RESOURCE if slot == Slot.SIGNATURE and not can_spend_signature(p) else ""


## M9 review: the stack in hotbar slot `hotbar_slot` of player `p` (-1 = the selected one; a slot past the hotbar = none).
static func held_stack(p: Player, hotbar_slot: int = -1) -> ItemStack:
	if hotbar_slot < 0:
		return p.inventory.selected_stack()
	return p.inventory.stack_at(hotbar_slot) if hotbar_slot < p.inventory.hotbar_size else null


## PROVISIONAL (○ docs/design/combat.md): the hotbar slot a throw of `p`'s takes its potion from: the one in his hand, or with none there the first poison on
## the hotbar, so that his weapon stays in his hand as it does in every other class's key 1. The request names the slot, as it did (THROW).
static func throw_slot(p: Player) -> int:
	var inv: Inventory = p.inventory
	var held: ItemStack = inv.selected_stack()
	if held == null or not Potions.is_potion(held.id):
		for i: int in inv.hotbar_size:
			var s: ItemStack = inv.stack_at(i)
			if s != null and Potions.is_potion(s.id) and Potions.effect_of(s.id) == Potions.Effect.POISON:
				return i
	return inv.selected


## An action will still play on the next frame, or a dash or a stagger is under way (no action can start then).
static func busy(p: Player) -> bool:
	return p.mid_action() or p.vitals.dashing() or p.vitals.staggered()


# --- M9b helpers ----------------------------------------------------------------------------------------------

## M9b (PROVISIONAL README "M9b 점 스킬"): the point a skill aimed at `cursor` lands on, cast from feet `feet` on `data`: the cursor
## pulled in to `range_px` of the feet, then (whole px) back along that line to the farthest point the line from the feet reaches
## with no tile that stops a shot on it (Combat.line_clear: walls, wall faces, blocking placeables, the map's edge). So a burst,
## a strike or a cloud never lands behind a wall the caster cannot see past. Audit 1211: the line runs between the two body points
## (Combat.ground_clear, as the circle tests that use the point), so feet flush on a wall to the south reach as from a step off it.
## Loop 12-24: a point in or past a wall is first taken for the body of a figure standing under it (Combat.under_face), one on a boss for him
## (`at_foes`: not of what only helps friends, who may stand behind him).
static func reach_point(data: WorldData, feet: Vector2, cursor: Vector2, range_px: float, at_foes: bool = true) -> Vector2:
	var d: Vector2 = (Combat.at_boss_feet(data, cursor) if at_foes else cursor) - feet
	if d.length() > range_px:
		d = d.normalized() * range_px
	var target: Vector2 = (feet + d).round()
	if data == null or Combat.ground_clear(data, feet, target):
		return target
	var foot: Vector2 = Combat.under_face(data, Combat.body_point(feet), Combat.body_point(target), range_px)
	foot += feet - Combat.body_point(feet)
	if foot != target:
		return foot
	var dir: Vector2 = d.normalized() if d.length_squared() > 0.0 else Vector2.ZERO
	for k: int in range(floori(d.length()), -1, -1):
		var q: Vector2 = (feet + dir * float(k)).round()
		if Combat.ground_clear(data, feet, q):
			return q
	return feet.round()


## M9b: a hit of `amount` on a player whose skill state is `s` (Player.take_hit, after the armour): less the oath's ward while it
## runs (rounded down), never below Config.SKILL_WARD_MIN_DAMAGE (nor above the hit).
static func after_ward(amount: int, s: SkillState) -> int:
	if s == null or not s.warded() or amount <= 0:
		return amount
	return maxi(amount * (100 - clampi(s.ward_pct, 0, 100)) / 100, mini(Config.SKILL_WARD_MIN_DAMAGE, amount))


## M9b: the class weapon stack player `p`'s weapon skill plays: the stack in the hotbar slot it was pressed with
## (Player.action_slot) while that is still its class weapon (base or tier-1), else null (it lands at the base damage and wears
## nothing, like an attack whose weapon left the slot).
static func weapon_stack(p: Player) -> ItemStack:
	var s: ItemStack = p.inventory.stack_at(p.action_slot)
	var weapon: StringName = Combat.class_weapon(p.class_id())
	if s == null or weapon.is_empty() or Gear.base(s.id) != weapon:
		return null
	return s


## M9b: the damage a weapon skill of base damage `base` lands for player `p`: a tier-1 weapon's Config.GEAR_T1_DAMAGE_PCT while it
## is not broken (Gear.attack_damage, the basic attack's rule; with `gear_on`, as offline Main's player), else `base`.
static func weapon_damage(p: Player, base: int) -> int:
	if not p.gear_on:
		return base
	return Gear.attack_damage(weapon_stack(p), base)


## The damage a skill that is not swung or shot with the weapon in hand (CLASS_GEAR_SKILLS) lands for player `p`, of base damage `base`:
## that of the best unbroken weapon of his class in his bag (docs/design/combat.md §2; with `gear_on`), else `base`. wear_class_weapon: its wear.
static func class_damage(p: Player, base: int) -> int:
	return best_damage(p.inventory, p.class_id(), base) if p.gear_on else base


## What choice skill `id` of player `p` does before the zeal: its damage with the class's best weapon; a poison's is its own.
static func choice_damage(p: Player, id: StringName) -> int:
	return class_damage(p, num_i(id, "damage")) if num_i(id, "poison_ticks") == 0 else num_i(id, "damage")


## The arrow rain's damage for `focus` spent, before the weapon.
static func focus_damage(focus: int) -> int:
	return num_i(ARROW_RAIN, "damage") + focus * num_i(ARROW_RAIN, "damage_per_focus_pct") / 100


static func best_damage(inv: Inventory, class_id: String, base: int) -> int:
	var i: int = best_slot(inv, class_id)
	return Gear.attack_damage(inv.stack_at(i), base) if i >= 0 else base


## The slot of `inv` with the class's best unbroken weapon (-1: none is better than bare damage).
static func best_slot(inv: Inventory, class_id: String) -> int:
	var at: int = -1
	var best: int = 100
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		if s != null and Gear.base(s.id) == Combat.class_weapon(class_id) and Gear.attack_damage(s, 100) > best:
			best = Gear.attack_damage(s, 100)
			at = i
	return at


## The weapon class_damage took its damage from wears as by one attack. Returns whether it wore.
static func wear_class_weapon(p: Player) -> bool:
	var i: int = best_slot(p.inventory, p.class_id()) if p.gear_on else -1
	return i >= 0 and Gear.wear_weapon(p.inventory, i, p.inventory.stack_at(i).id) != null


## M9b: a weapon skill's use wear (like an attack: Gear.wear_weapon once, with `gear_on`). Returns whether it wore.
static func wear_weapon(p: Player) -> bool:
	var s: ItemStack = weapon_stack(p)
	if not p.gear_on or s == null or s.max_durability() <= 0:
		return false
	return Gear.wear_weapon(p.inventory, p.action_slot, s.id) != null


# --- the near-cursor ally pick (● §2.1 R42) -----------------------------------------------------------------

## The ally a heal or buff of `caster` goes to (● §2.1 R42 "커서에서 가장 가까운 아군이 받는다"): among `party` (the players
## on the caster's map, in a fixed order: offline the local player first, then the allies), the one up (not down or dead) on
## the caster's map whose body's middle (cursor_distance: the figure the player points at; M9 review, the feet before) is
## nearest the cursor point `cursor`, within Config.SKILL_GRAB_RADIUS_PX of it and with its feet within `range_px` of the
## caster's; the caster itself counts. Ties: the first in `party`. Heretics are never in `party`, so never picked. null =
## nobody.
static func pick_ally(party: Array[Player], caster: Player, cursor: Vector2, range_px: float) -> Player:
	var best: Player = null
	var best_d: float = INF
	for p: Player in party:
		if not pick_ok(p, caster, cursor, range_px):
			continue
		var d: float = cursor_distance(p, cursor)
		if d < best_d:
			best = p
			best_d = d
	return best


## How far the cursor point `cursor` is from player `p` as the pick measures it: from the middle of its figure
## (Combat.body_centre, half Config.BODY_HIT_HEIGHT_PX above the feet).
static func cursor_distance(p: Player, cursor: Vector2) -> float:
	return Combat.body_centre(p.sim_position).distance_to(cursor)


## Player `p` may get a heal or buff of `caster` with the cursor at `cursor`: up, on the caster's map, within
## Config.SKILL_GRAB_RADIUS_PX + `slack` of the cursor (cursor_distance) and with its feet within `range_px` of the caster's.
static func pick_ok(p: Player, caster: Player, cursor: Vector2, range_px: float, slack: float = 0.0) -> bool:
	if p == null or not is_instance_valid(p) or not p.vitals.alive():
		return false
	if caster != null and p.data != caster.data:
		return false
	if cursor_distance(p, cursor) > Config.SKILL_GRAB_RADIUS_PX + slack:
		return false
	return caster == null or p.sim_position.distance_to(caster.sim_position) <= range_px


## Nobody was picked (pick_ally): why not the ally whose figure the cursor `cursor` is on, `none` when it is on nobody's.
static func why_not_pointed(party: Array[Player], caster: Player, cursor: Vector2, none: String) -> String:
	for p: Player in party:
		if p != caster and p != null and is_instance_valid(p) and p.data == caster.data and p.vitals.life != Vitals.Life.DEAD and cursor_distance(p, cursor) <= Config.SKILL_GRAB_RADIUS_PX:
			return WHY_ALLY_FAR if p.vitals.alive() else WHY_ALLY_DOWN
	return none


## M9 review (sessions, PROVISIONAL Config.SKILL_PICK_LAG_PX): the ally a heal or buff goes to on the host: `hint` (the ally the
## sender's machine picked, as it drew the players) while pick_ok allows it with the lag allowance, else the host's own pick.
static func pick_with_hint(party: Array[Player], caster: Player, cursor: Vector2, range_px: float, hint: Player) -> Player:
	if hint != null and party.has(hint) and pick_ok(hint, caster, cursor, range_px, Config.SKILL_PICK_LAG_PX):
		return hint
	return pick_ally(party, caster, cursor, range_px)


## Potion `id` is a healing or buff potion (its throw goes to an ally, ● R42; poison stays aimed at the point).
static func throw_picks_ally(id: StringName) -> bool:
	var effect: int = Potions.effect_of(id)
	return effect == Potions.Effect.HEAL or effect == Potions.Effect.BUFF


## The ally player `p`'s heal or buff would go to now with the mouse at `cursor` (the highlight under that ally), or null: the
## cleric's heal while it is ready, the herbalist's throw while a healing or buff potion is selected.
static func aim_target(p: Player, party: Array[Player], cursor: Vector2) -> Player:
	if _no_ring(p):
		return null
	var id: StringName = kit_skill(p.class_id(), Slot.IDENTITY)
	if id == HEAL and built(HEAL) and p.skills.cooldown(Slot.IDENTITY) == 0:
		return pick_ally(party, p, cursor, num_f(HEAL, "range_px"))
	if id == POTION_THROW:
		var s: ItemStack = p.inventory.stack_at(throw_slot(p))
		if s != null and throw_picks_ally(s.id):
			return pick_ally(party, p, cursor, Config.THROW_RANGE_PX)
	return null


## M9 review: a panel open or the altar carried refuses the key, so no ring (M10a: nor praying).
static func _no_ring(p: Player) -> bool:
	return not p.vitals.alive() or p.ui_locked or p.carrying_altar or p.prayer_role == Prayer.Role.PRAYING


## Whether key 3 of player `p` gets the fallen up from afar (● R116: the cleric who chose the rose window).
static func raises_afar(p: Player) -> bool:
	return num_i(slot_skill(p, Slot.CHOICE), "raises") > 0


## The friend a rose window player `p` put down now would get up, with the mouse at `cursor` (the ring under him), or null. `wished`: the one the
## mouse is over, though its light would not come that far or he has not that long left (the ring is grey: go to him).
static func raise_target(p: Player, party: Array[Player], cursor: Vector2, wished: bool = false) -> Player:
	if _no_ring(p) or not raises_afar(p) or p.skills.cooldown(Slot.CHOICE) > 0:
		return null
	var id: StringName = slot_skill(p, Slot.CHOICE)
	return ChoiceCasts.raised(cursor if wished else point_for(p, id, cursor), num_f(id, "radius_px"), p.get_instance_id(), party,
		-1 if wished else impact_tick(id) + num_i(id, "delay_ticks"))


## M9 review: the ring under `target` (aim_target's) shows a press that would be refused: the cleric's heal on an ally at full HP, a healing
## or buff potion nobody there needs.
static func aim_refused(p: Player, target: Player, party: Array[Player] = []) -> bool:
	if target == null:
		return false
	var id: StringName = kit_skill(p.class_id(), Slot.IDENTITY)
	var s: ItemStack = p.inventory.selected_stack()
	return id == HEAL and target.vitals.hp >= Config.PLAYER_HP_MAX or id == POTION_THROW and s != null and not throw_wasted(s, target, party).is_empty()


## Why potion `s` thrown at `target` would do nobody any good ("" = it would): he and everyone up in its splash are at full HP, or under a buff
## as strong that lasts longer (drinking it then is refused too: Potions.useless).
## Asked where the key is pressed; the host carries out a THROW as told (SessionHost._throw).
static func throw_wasted(s: ItemStack, target: Player, party: Array[Player]) -> String:
	var why: String = Potions.useless(s.id, s.grade, target.vitals)
	if why.is_empty():
		return ""
	var at: Vector2 = Combat.body_point(target.sim_position)
	for q: Player in party:
		var body: Vector2 = Combat.body_point(q.sim_position)
		if q.vitals.alive() and Potions.useless(s.id, s.grade, q.vitals).is_empty() and body.distance_to(at) <= Config.THROW_SPLASH_RADIUS_PX \
				and Combat.line_clear(target.data, at, body):  # as Arena.in_splash
			return ""
	return why


# --- starting a skill ----------------------------------------------------------------------------------------

## What a skill key press resolved to (prepare()).
class Prepared:
	extends RefCounted
	var id: StringName = &""
	var slot: int = -1
	## "" = it starts; else why not (nothing happens, the HUD marks the slot).
	var why: String = ""
	## The ally it goes to (the heal, a healing or buff throw), or null.
	var target: Player
	## The herbalist's throw: the potion, the hotbar slot it is in (throw_slot), the point it is thrown at (whole px). M9b: a point skill's point (reach_point).
	var item: StringName = &""
	var potion_slot: int = -1
	var throw_to: Vector2 = Vector2.ZERO
	## The foe a thief slips behind (instance id; 0: none), to `throw_to`.
	var foe: int = 0

	func ok() -> bool:
		return why.is_empty()


## Player `p` pressed the key of slot `slot` with the mouse at `cursor`; `party` = the players on its map (pick_ally). The
## common refusals, then the skill's own: the heal needs an ally near the cursor (nobody = refused, nothing spent) who is not
## at full HP; the herbalist's throw needs a potion (throw_slot, Potions.throw_refusal) and, for a healing or buff potion, an ally
## near the cursor within the throw's range (● R42: it goes to that ally); a poison potion stays aimed at the cursor (M6).
## M9 review: `hotbar_slot` = the hotbar slot the press holds (refusal; -1 = the selected one), `hint` = the ally the sender's
## machine picked (the host's SKILL / THROW: pick_with_hint; null offline and on the client).
static func prepare(p: Player, slot: int, cursor: Vector2, party: Array[Player], hotbar_slot: int = -1,
		hint: Player = null) -> Prepared:
	var r: Prepared = Prepared.new()
	r.slot = slot
	r.id = slot_skill(p, slot)
	r.why = refusal(p, slot, hotbar_slot)
	if not r.ok():
		return r
	match r.id:
		HEAL:
			r.target = pick_with_hint(party, p, cursor, num_f(HEAL, "range_px"), hint)
			if r.target == null and Config.HEAL_SELF_WHEN_NONE:
				r.target = p  # R82 (dungeon1-7): nobody near the cursor, the cleric heals itself
				if p.vitals.hp >= Config.PLAYER_HP_MAX:
					r.why = why_not_pointed(party, p, cursor, WHY_FULL_HP)
			elif r.target == null:
				r.why = why_not_pointed(party, p, cursor, WHY_NO_ALLY)
			elif r.target.vitals.hp >= Config.PLAYER_HP_MAX:
				r.why = WHY_FULL_HP
		POTION_THROW:
			r.potion_slot = hotbar_slot if hotbar_slot >= 0 else throw_slot(p)
			var s: ItemStack = held_stack(p, r.potion_slot)
			r.why = Potions.throw_refusal(p.class_id(), s)
			if not r.ok():
				return r
			r.item = s.id
			var origin: Vector2 = Combat.body_point(p.sim_position)
			if throw_picks_ally(s.id):
				r.target = pick_with_hint(party, p, cursor, Config.THROW_RANGE_PX, hint)
				if r.target == null:
					r.why = why_not_pointed(party, p, cursor, WHY_NO_ALLY)
					return r
				r.why = throw_wasted(s, r.target, party)
				if not r.ok():
					return r
				r.throw_to = Potions.throw_target(origin, Combat.body_point(r.target.sim_position)).round()
			else:
				r.throw_to = Potions.throw_point(p.data, origin, cursor)
	if r.id == Thief.SLIP:
		Thief.pick(p, cursor, r)
	elif r.id == Thief.CHAIN:
		Thief.pick_first(p, cursor, r)
	elif r.id == STAR_RAIN and not p.has_mark():
		r.why = WHY_NO_MARK
	elif at_point(r.id) or is_choice(r.id):
		r.throw_to = point_for(p, r.id, cursor)
	return r


## Where a skill aimed at a point comes down with the cursor there (M9b); a choice skill of another shape: the cursor, its line runs over the
## ground toward it (ChoiceCasts.plan).
static func point_for(p: Player, id: StringName, cursor: Vector2) -> Vector2:
	return reach_point(p.data, p.sim_position, cursor, num_f(id, "range_px"), not _for_friends(id)) if at_point(id) else cursor.round()


## Point `cursor` of player `p` as skill `id` means it where it works on the ground at foes (a circle, a line of blows, a bottle): on a foe's body, his
## feet. A body is drawn up to Config.BODY_HIT_HEIGHT_PX over them (a leader's higher), so the ground under the mouse lies behind him, and a line toward
## it passes him by. Of two there, the one in front. By the foes as this machine shows them, before the press goes out. The controller's own point is a
## way from the hand, not a place (Pad.aim_point): the same way from his feet.
static func on_ground(p: Player, id: StringName, cursor: Vector2) -> Vector2:
	if not (id == POTION_THROW or not _for_friends(id) and (at_point(id) or Config.CHOICE_ROWS.has(id) and ChoiceCasts.runs(id))):
		return cursor
	if Pad.on and p.test_aim == null:
		return (cursor - Pad.hand(p)).round()
	var s: ItemStack = p.inventory.selected_stack()
	var a: Arena = p.arena_provider.call() if p.arena_provider.is_valid() else null
	if a == null or id == POTION_THROW and s != null and throw_picks_ally(s.id):
		return cursor
	var feet: Vector2 = foe_at(a, cursor)
	return (feet if feet != Vector2.INF else cursor).round()


## The feet of the foe on whose body point `cursor` is, of two there the one in front (INF: nobody's); `reach`: only of those a melee blow of so many px from
## the feet at `from` meets, turned to them. `near`: or so many px beside a body as the camera sees it, `cursor` being the ground there (MapCam.along: what is just over a
## head is far behind him), of two the one it is nearer to.
static func foe_at(a: Arena, cursor: Vector2, from: Vector2 = Vector2.INF, reach: float = 0.0, near: float = 0.0) -> Vector2:
	var under: PackedVector2Array = []
	var beside: PackedFloat32Array = []
	var seen: float = MapCam.now.rise / MapCam.now.along if near > 0.0 else 1.0
	if a == null:
		return Vector2.INF
	for h: HereticSim in a.heretics:
		var off: float = _beside_body(cursor, h.pos, Config.BODY_HIT_RADIUS_PX, Config.BODY_HIT_HEIGHT_PX, seen)
		if h.open() and off <= near and _meets(a, from, h.pos, reach):
			under.append(h.pos)
			beside.append(off)
	for c: CreatureSim in a.hunted():
		var off: float = _beside_body(cursor, c.pos, c.num_f("hit_radius_px"), c.num_f("hit_height_px"), seen)
		if c.alive() and off <= near and _meets(a, from, c.pos, reach):
			under.append(c.pos)
			beside.append(off)
	var leader: BossSim = a.boss.sim if a.boss != null else null
	if leader != null and leader.open_to_hits():
		var off: float = _beside_body(cursor, leader.pos, leader.own("hit_radius_px"), leader.own("hit_height_px"), seen)
		if off <= near and _meets(a, from, leader.pos, reach + leader.own("melee_bonus_px")):
			under.append(leader.pos)
			beside.append(off)
	var best: int = -1
	for i: int in under.size():
		if best < 0 or beside[i] < beside[best] or beside[i] == beside[best] and (under[i] - under[best]).dot(Combat.lifted(1.0)) < 0.0:
			best = i
	return under[best] if best >= 0 else Vector2.INF


static func _meets(a: Arena, from: Vector2, feet: Vector2, reach: float) -> bool:
	return from == Vector2.INF or Combat.melee_hits(a.data, from, feet - from, feet, reach, 360.0)


## Light and mist to stand in: put down where friends are, who may stand behind a foe.
static func _for_friends(id: StringName) -> bool:
	return id == HEALING_MIST or id == ROSE_WINDOW


## How many px `at` is beside the body, `radius` px either side and `high` px up, of who stands at `feet`; 0: on it. `seen`: how far up him a px of the ground behind him is.
static func _beside_body(at: Vector2, feet: Vector2, radius: float, high: float, seen: float) -> float:
	var off: Vector2 = at - feet
	var up: float = off.dot(Combat.lifted(1.0)) * seen
	return Vector2(maxf(absf(off.cross(Combat.lifted(1.0))) - radius, 0.0), maxf(maxf(-up, up - high), 0.0)).length()


# --- landing ------------------------------------------------------------------------------------------------

## What a skill did when it landed (land()).
class Landed:
	extends RefCounted
	var id: StringName = &""
	## "" = it landed (the cooldown started); else why it fizzled (nothing spent, no cooldown).
	var why: String = ""
	## Heretics taunted / hit, HP healed and who.
	var taunted: int = 0
	var hits: int = 0
	var healed: int = 0
	var target: Player
	var shot: Arena.Shot
	## M9b: the fan's arrows, the resource a signature spent, players warded by the oath, the strike or zone it started, the
	## weapon skill's damage (after the tier-1 rule) and whether it wore the weapon, and the world edits it made (the shrine
	## breaking under a melee weapon skill: the caller applies them).
	var shots: Array[Arena.Shot] = []
	var spent: int = 0
	var warded: int = 0
	var strike: Arena.Strike
	var zone: Arena.Zone
	var cast: ChoiceCasts.Cast
	var damage: int = 0
	var wore: bool = false
	var edits: Array[EditLog.WorldEdit] = []
	## 2-3 R73: burning grounds the holy burst put out; R75: corruption pools it cleared.
	var doused: int = 0
	var cleansed: int = 0
	## The rock the ground slam struck (Collection.boon); its edits are in `edits` too.
	var quake: Mining.Result

	func ok() -> bool:
		return why.is_empty()


## Skill `id` of player `p` reaches its impact frame (Player.action_impact with the skill id): it works on `arena` (the map's)
## and `party` (the players on that map) and, when it worked, its slot's cooldown starts (Config.SKILLS "cooldown"). The
## taunt forces the heretics around the paladin onto him (Arena.taunt), the piercing arrow lets its shot go along the aim the
## action started with, the heal restores HP to the ally picked when the key was pressed (Player.action_skill_target; gone,
## down, dead, on another map or (M9 review) at full HP now = it fizzles) and grows the cleric's faith, the ground slam hits,
## staggers and pushes the heretics around
## the miner (Arena.slam). The throw is not here: it lands through Potions.release (its potion), like M6.
## M9b: the weapon skills land along the action's aim (the melee arcs, the fan) or on its point (the holy burst) at the damage
## weapon_damage gives and wear the weapon once; a signature first spends its resource (spend_signature; too little now = it
## fizzles) and then wards, strikes or heals (_land_signature). `r.edits` = world edits for the caller (the shrine breaking).
## M9c: `owner_slot` = the caster's session slot (its shots' events name it; 255 offline).
## M10a: every damaging skill's damage is raised by the caster's zeal (Prayer.zeal_damage: the arrow and the strikes keep it).
## M11b: the archer's three arrow skills take the collection's class benefit first (Collection.arrow_damage, after the tier-1 rule).
static func land(p: Player, id: StringName, arena: Arena, party: Array[Player], owner_slot: int = 255) -> Landed:
	var r: Landed = Landed.new()
	r.id = id
	if arena == null:
		r.why = WHY_NO_ARENA
		return r
	if Config.THIEF_SKILLS.has(id):
		if Thief.land(p, id, arena, r):
			LooseRoof.struck(arena, p, id)
			p.skills.start_cooldown(slot_in_use(p, id), cooldown_ticks(id))
		return r
	match id:
		TAUNT:
			# 2-3 R73: with the heretic kinds (offline) the taunt reaches the ones that keep their distance (pull_radius_px)
			var reach: float = num_f(TAUNT, "pull_radius_px") if arena.kinds_on else num_f(TAUNT, "radius_px")
			r.taunted = arena.taunt(p, reach, num_i(TAUNT, "taunt_ticks"))
			p.skills.on_taunted(p.class_id(), r.taunted)
		PIERCING_ARROW:
			r.shot = arena.skill_shot(p, PIERCING_ARROW, p.action_aim,
				Prayer.zeal_damage(Collection.arrow_damage(class_damage(p, num_i(PIERCING_ARROW, "damage")), p), p),
				num_f(PIERCING_ARROW, "reach_px"), num_f(PIERCING_ARROW, "speed"), true, owner_slot)
			r.wore = wear_class_weapon(p)
		HEAL:
			var t: Player = null
			for q: Player in party:
				if q != null and is_instance_valid(q) and q.get_instance_id() == p.action_skill_target:
					t = q
			if t == null or not t.vitals.alive() or t.data != p.data:
				r.why = WHY_NO_ALLY
				return r
			if t.vitals.hp >= Config.PLAYER_HP_MAX:
				r.why = WHY_FULL_HP  # M9 review: full by now (another heal, a potion): nothing spent, no cooldown, as at the press
				return r
			r.target = t
			r.healed = t.heal_hp(num_i(HEAL, "heal_hp"))
			p.skills.on_heal_done(p.class_id(), r.healed)
			Collection.deed(p, &"heal", r.healed)
			arena.heal_threat(p.get_instance_id(), t, r.healed, party)
			if Collection.boon(p):
				r.doused = arena.douse_fires(t.sim_position, Config.COLLECTION_DOUSE_PX, p.get_instance_id())
				r.cleansed = arena.cleanse_pools(t.sim_position, Config.COLLECTION_DOUSE_PX, p.get_instance_id())
			arena.add_burst(Arena.BurstKind.HEAL, t.sim_position, Config.SKILL_HEAL_SHOW_RADIUS_PX, t.get_instance_id(),
				p.get_instance_id())
		GROUND_SLAM:
			r.hits = arena.slam(p, num_f(GROUND_SLAM, "radius_px"), Prayer.zeal_damage(class_damage(p, num_i(GROUND_SLAM, "damage")), p),
				num_f(GROUND_SLAM, "push_px"))
			r.wore = wear_class_weapon(p)
			if Collection.boon(p) and not (arena.boss != null and arena.boss.room != null and arena.boss.room.holds(p.sim_position)):  # his fight opens no wall of the boss's room
				r.quake = Mining.quake(p.data, p.sim_position, Config.COLLECTION_QUAKE_PX, p.class_id(), p.inventory)
				r.edits.append_array(r.quake.edits)
				if not r.quake.broken.is_empty():
					p.skills.on_mined(p.class_id(), r.quake.broken.size())
		CRUSHING_BLOW, HEAVY_STRIKE, SWEEP:
			# M9b: a melee arc along the aim the action started with (the sword, the pickaxe, the sickle); never mines or harvests.
			var kinds: Dictionary[StringName, int] = {CRUSHING_BLOW: Arena.BurstKind.CRUSH, HEAVY_STRIKE: Arena.BurstKind.HEAVY,
				SWEEP: Arena.BurstKind.SWEEP}
			r.damage = Prayer.zeal_damage(weapon_damage(p, num_i(id, "damage")), p)  # M10a: the zeal on top
			r.hits = arena.melee_skill(p, p.action_aim, r.damage, num_f(id, "reach_px"), num_f(id, "arc_deg"),
				num_i(id, "stun_ticks"), num_i(id, "slow_pct"), num_i(id, "slow_ticks"), kinds[id], r.edits)
			if id == HEAVY_STRIKE:
				p.skills.on_pick_hit(p.class_id(), arena.foes_met)
			r.wore = wear_weapon(p)
		FAN_SHOT:
			r.damage = Prayer.zeal_damage(Collection.arrow_damage(weapon_damage(p, num_i(FAN_SHOT, "damage")), p), p)
			r.shots = arena.fan_shot(p, FAN_SHOT, p.action_aim, r.damage, num_i(FAN_SHOT, "arrows"),
				num_i(FAN_SHOT, "spread_aim"), num_f(FAN_SHOT, "reach_px"), num_f(FAN_SHOT, "speed"), owner_slot)
			r.wore = wear_weapon(p)
		HOLY_BURST:
			r.damage = Prayer.zeal_damage(weapon_damage(p, num_i(HOLY_BURST, "damage")), p)
			r.hits = arena.area_hit(p, p.action_target, num_f(HOLY_BURST, "radius_px"), r.damage, Arena.BurstKind.HOLY)
			p.skills.on_burst_hit(p.class_id(), arena.foes_met)
			r.doused = arena.douse_fires(p.action_target, num_f(HOLY_BURST, "radius_px"), p.get_instance_id())  # 2-3 R73
			r.cleansed = arena.cleanse_pools(p.action_target, num_f(HOLY_BURST, "radius_px"), p.get_instance_id())  # R75
			r.wore = wear_weapon(p)
		GUARDIAN_OATH, ARROW_RAIN, BLESSING, ROCKFALL, HEALING_MIST:
			# M9b: the signature spends its resource now (all or nothing); too little now (an archer's focus, herbs dropped since
			# the press) = it fizzles: nothing spent, no cooldown.
			r.spent = spend_signature(p)
			if r.spent <= 0:
				r.why = WHY_RESOURCE
				return r
			_land_signature(p, id, arena, party, r)
		JUDGEMENT, UPHEAVAL, SPIRIT_HERD, NIGHT_FOREST, BULWARK, STAR_RAIN, EVENING_BELL, ROSE_WINDOW, BRIGHT_VEIN, MOON_CAPS:
			r.damage = choice_damage(p, id)
			if num_i(id, "poison_ticks") == 0 or Config.ZEAL_COUNTS_POISON:
				r.damage = Prayer.zeal_damage(r.damage, p)
			r.cast = arena.casts.begin(id, p, r.damage)
			if r.cast == null:
				r.why = WHY_NO_MARK  # as a heal on one at full HP: nothing spent, no cooldown
				return r
			if num_i(id, "poison_ticks") == 0:
				r.wore = wear_class_weapon(p)
		_:
			r.why = WHY_NO_SKILL
			return r
	LooseRoof.struck(arena, p, id)
	p.skills.start_cooldown(slot_in_use(p, id), cooldown_ticks(id))
	return r


## The slot `p` uses skill `id` from.
static func slot_in_use(p: Player, id: StringName) -> int:
	return p.action_skill_slot if p.action_skill_slot >= 0 else (Slot.CHOICE if is_choice(id) else slot_of(p.class_id(), id))


## M9b: what signature `id` of player `p` does once its resource is spent (`r.spent`): the oath wards every player up around the
## paladin (himself too), the arrow rain and the rockfall start their strike on the point picked at the press
## (Player.action_target), the blessing starts its zone following the cleric, the healing mist its zone on the point.
static func _land_signature(p: Player, id: StringName, arena: Arena, party: Array[Player], r: Landed) -> void:
	var pid: int = p.get_instance_id()
	match id:
		GUARDIAN_OATH:
			var radius: float = num_f(GUARDIAN_OATH, "radius_px")
			var warded: Array[Player] = []
			for q: Player in party:
				if q == null or not is_instance_valid(q) or not q.vitals.alive() or q.data != p.data:
					continue
				if q.sim_position.distance_to(p.sim_position) <= radius \
						and q.skills.add_ward(num_i(GUARDIAN_OATH, "ward_pct"), num_i(GUARDIAN_OATH, "ward_ticks")):
					r.warded += 1
					warded.append(q)
			arena.add_burst(Arena.BurstKind.OATH, p.sim_position, radius, pid, pid)
			arena.note_ward(warded)  # M9c: a session's clients draw the shield over each of them
		ARROW_RAIN:
			r.damage = Prayer.zeal_damage(Collection.arrow_damage(class_damage(p, focus_damage(r.spent)), p), p)
			r.strike = arena.add_strike(Arena.StrikeKind.ARROWS, p.action_target, num_f(ARROW_RAIN, "radius_px"),
				num_i(ARROW_RAIN, "delay_ticks"), r.damage, 0, pid)
			r.wore = wear_class_weapon(p)
		ROCKFALL:
			r.damage = Prayer.zeal_damage(class_damage(p, num_i(ROCKFALL, "damage")), p)
			r.strike = arena.add_strike(Arena.StrikeKind.ROCKS, p.action_target, num_f(ROCKFALL, "radius_px"),
				num_i(ROCKFALL, "delay_ticks"), r.damage, num_i(ROCKFALL, "stun_ticks"), pid)
			r.wore = wear_class_weapon(p)
		BLESSING:
			r.zone = arena.add_zone(Arena.ZoneKind.BLESSING, p.sim_position, num_f(BLESSING, "radius_px"),
				num_i(BLESSING, "duration_ticks"), num_i(BLESSING, "interval_ticks"), num_i(BLESSING, "heal_hp"), pid, pid)
		HEALING_MIST:
			r.zone = arena.add_zone(Arena.ZoneKind.MIST, p.action_target, num_f(HEALING_MIST, "radius_px"),
				num_i(HEALING_MIST, "duration_ticks"), num_i(HEALING_MIST, "interval_ticks"), num_i(HEALING_MIST, "heal_hp"), pid)
