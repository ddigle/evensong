class_name SkillState
extends RefCounted
## M9a: one player's skill kit state (offline in M9a; M9c brings it to sessions): the cooldown of each slot (game ticks, the
## game clock: they run down every tick the player is stepped, down or dead too), the class resource (● gameplay-design §2.2
## R42 "시그니처 — 클래스 자원 소모"; the resources themselves are ○ there: 신념 / 집중 / 신앙 / 지구력 / 재료) with what makes it
## grow and fade, and the HUD's refusal mark (the slot that was refused and for how long it shows: the HUD has no font, so a
## refusal is a mark, not text). Pure data and rules; combat/skills.gd decides when a skill may start and what it does, the
## player (actors/player.gd) steps this every tick (tick()) and feeds it what happened (on_hurt, on_heal_done, on_mined). All
## numbers are PROVISIONAL (core/config.gd "M9a", README "임시값" M9a 자원).
##
## Resources (Config "M9a 자원"): the paladin's conviction grows with the damage he takes (no block exists in the slice: the
## right-click secondary action, gameplay-design §1 ○ "방패 들기", is not built) and fades slowly once he has taken none for a
## while; the archer's focus grows while he stands still and drains while he moves (○ §2.5); the cleric's faith grows with the
## HP his skills heal (M10a: the prayer spends it, adds none); the miner's endurance grows with every block he breaks; the herbalist has no meter: his
## material is the healing herbs in his inventory (Skills.resource_of reads them). Every meter stops at its cap and is lost on
## death (Config.SKILL_RESOURCE_LOST_ON_DEATH).
##
## M9b: the ward a paladin's guardian oath gives (ward_pct off every hit for ward_ticks: Player.take_hit applies it, Skills.after_ward).
## M10a: the zeal a group prayer or a meditation gives (zeal_pct more on every hit the player lands for zeal_ticks: Prayer.zeal_damage).
## Not in the M9c skills message (same_clock / take_clock): M10b sends each player's zeal as prayer events (SessionHost._zeal_changes).

## The four slots (● R42: identity, weapon, choice, signature; keys 1 2 3 R, ○ §1).
const SLOT_COUNT: int = 4

var cooldowns: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## The skill in slot 3 (Config.CHOICE_SKILLS; &"": none, the slot is locked). It comes with the class's page of the world's collection (`door`).
## What was chosen is kept in the collection (Collection.chosen_at) and is put here from there (Main.keep_choice, _fill_choice; in a session
## Skills.fill_choice, on the host and on its player's machine).
var choice: StringName = &""
## How many of the class's choice skills its page has opened in this world (Skills.choices_open; Main._look_door, Skills.fill_choice). -1: no door in this game,
## they are all there or none is (--test-choice, the thief).
var door: int = -1
## The class meter (0..Skills.resource_cap(class)); unused by the herbalist (his material is items).
var resource: int = 0
## Paladin: ticks since he last took damage (counts up to the decay delay) and the decay rhythm. A thief: since a blade of his last met somebody.
var since_hurt: int = 0
var decay_tick: int = 0
## Paladin: the ticks his signature under way has kept the conviction so far (hold; -1: none is), and the two above as they were when it began.
var _held: int = -1
var _held_from: Vector2i = Vector2i.ZERO
## Thief: which blade of the pair his next swing is (0, 1: Thief.second).
var blade: int = 0
## Thief: this run was full already (Thief.grow).
var filled: bool = false
## Thief: the ticks left in which his next blade adds more to the run, after a dash (Thief.dashed).
var dashed: int = 0
## Thief: how often a blow broke his run, and what the last one took of it (Thief.broken), for the picture: spent, it is not broken.
var breaks: int = 0
var broke: int = 0
## Thief: the ticks his husk stays on him (Thief.HUSK), how many of them took a blow, for the picture (one that is over with no more of them went by
## itself), and whether the last of those has still to startle the foes about him (Thief.step).
var husk: int = 0
var sheds: int = 0
var shed_due: bool = false
## Archer: the rhythm of the focus (ticks since the last point gained or lost) and whether he moved on the last tick (the
## rhythm starts over when that changes).
var focus_tick: int = 0
var was_moving: bool = false
## The HUD's refusal mark: the slot last refused (-1 = none), ticks it still shows, and why (logs, tests).
var refused_slot: int = -1
var refused_ticks: int = 0
var refused_why: String = ""
## M9b: a ward (the paladin's guardian oath, given to every player up around him): percent off each hit, ticks left
## (Skills.after_ward, Player.take_hit; Config.SKILL_WARD_MIN_DAMAGE).
var ward_pct: int = 0
var ward_ticks: int = 0
## M10a: zeal (the group prayer's effect, or a meditation's: items/prayer.gd): percent more damage on every hit the player lands
## (Prayer.zeal_damage), ticks left on the game clock (down too); a death ends it (● R45 "죽으면 사라진다").
var zeal_pct: int = 0
var zeal_ticks: int = 0
## M10-fix: the zeal came from a group prayer (true) or only a meditation (false). Only a prayer's blocks a new prayer
## (Prayer.zeal_blocks, Config.MEDITATION_ZEAL_BLOCKS_PRAYER); any zeal blocks a meditation.
var zeal_from_prayer: bool = false


func copy() -> SkillState:
	var c: SkillState = SkillState.new()
	c.cooldowns = cooldowns.duplicate()
	c.choice = choice
	c.resource = resource
	c.since_hurt = since_hurt
	c.decay_tick = decay_tick
	c._held = _held
	c._held_from = _held_from
	c.blade = blade
	c.filled = filled
	c.dashed = dashed
	c.breaks = breaks
	c.broke = broke
	c.husk = husk
	c.sheds = sheds
	c.shed_due = shed_due
	c.focus_tick = focus_tick
	c.was_moving = was_moving
	c.refused_slot = refused_slot
	c.refused_ticks = refused_ticks
	c.refused_why = refused_why
	c.ward_pct = ward_pct
	c.ward_ticks = ward_ticks
	c.zeal_pct = zeal_pct
	c.zeal_ticks = zeal_ticks
	c.zeal_from_prayer = zeal_from_prayer
	return c


## The same simulation state (the refusal mark is display only and not compared). M10a: the zeal too.
func same_as(o: SkillState) -> bool:
	return o != null and cooldowns == o.cooldowns and resource == o.resource and since_hurt == o.since_hurt \
		and decay_tick == o.decay_tick and focus_tick == o.focus_tick and was_moving == o.was_moving \
		and ward_pct == o.ward_pct and ward_ticks == o.ward_ticks and zeal_pct == o.zeal_pct and zeal_ticks == o.zeal_ticks \
		and blade == o.blade and zeal_from_prayer == o.zeal_from_prayer


## Ticks left before slot `slot` may be used again (0 = ready).
func cooldown(slot: int) -> int:
	return cooldowns[slot] if slot >= 0 and slot < SLOT_COUNT else 0


func start_cooldown(slot: int, ticks: int) -> void:
	if slot >= 0 and slot < SLOT_COUNT:
		cooldowns[slot] = maxi(ticks, 0)


## M9c: the same skill clock and meter (what a skills message carries: the cooldowns, the meter and its rhythms; not the ward, an
## event, nor the refusal mark, the client's own).
func same_clock(o: SkillState) -> bool:
	return o != null and cooldowns == o.cooldowns and resource == o.resource and since_hurt == o.since_hurt \
		and decay_tick == o.decay_tick and focus_tick == o.focus_tick and was_moving == o.was_moving


## M9c: takes the clock and meter of `o` (a skills message's), keeping this copy's ward and refusal mark.
func take_clock(o: SkillState) -> void:
	cooldowns = o.cooldowns.duplicate()
	resource = o.resource
	since_hurt = o.since_hurt
	decay_tick = o.decay_tick
	focus_tick = o.focus_tick
	was_moving = o.was_moving


## Marks slot `slot` refused (`why`) for Config.SKILL_REFUSED_SHOW_TICKS.
func refuse(slot: int, why: String) -> void:
	refused_slot = slot
	refused_ticks = Config.SKILL_REFUSED_SHOW_TICKS
	refused_why = why


## Slot `slot` shows the refusal mark now.
func shows_refusal(slot: int) -> bool:
	return refused_ticks > 0 and refused_slot == slot


## One tick of the game clock for a player of `class_id`: the cooldowns and the refusal mark run down (always, down or dead
## too); while `alive` the class meter grows or fades by its rule (`moving`: the player walked this tick, Player.on_foot).
func tick(class_id: String, moving: bool, alive: bool) -> void:
	for i: int in SLOT_COUNT:
		if cooldowns[i] > 0:
			cooldowns[i] -= 1
	if refused_ticks > 0:
		refused_ticks -= 1
		if refused_ticks == 0:
			refused_slot = -1
	if ward_ticks > 0:
		ward_ticks -= 1  # M9b: the oath's ward runs out (on the game clock, down too)
		if ward_ticks == 0:
			ward_pct = 0
	if zeal_ticks > 0:
		zeal_ticks -= 1  # M10a: the prayer's zeal runs out (on the game clock, down too)
		if zeal_ticks == 0:
			zeal_pct = 0
			zeal_from_prayer = false
	if class_id == Thief.ID:
		Thief.tick(self, alive)
	if not alive:
		return
	match class_id:
		"paladin":
			_held += int(_held >= 0)
			_fade()
		"archer":
			if moving != was_moving:
				was_moving = moving
				focus_tick = 0
			focus_tick += 1
			if moving:
				if focus_tick >= Config.ARCHER_FOCUS_DRAIN_TICKS:
					focus_tick = 0
					resource = maxi(resource - 1, 0)
			elif focus_tick >= Config.ARCHER_FOCUS_GAIN_TICKS:
				focus_tick = 0
				gain(class_id, 1)


## The player of `class_id` begins a signature that lands in `ticks`: the paladin's conviction does not fade till then (one of exactly what it costs was
## gone by the time the oath was said).
func hold(class_id: String, ticks: int) -> void:
	end_hold(false)
	if class_id == "paladin":
		_held = 0
		_held_from = Vector2i(since_hurt, decay_tick)
		since_hurt = mini(since_hurt, maxi(Config.PALADIN_CONVICTION_DECAY_DELAY_TICKS - ticks, 0))
		decay_tick = 0


## That signature `landed`, or was given up (a dash): then the conviction faded all the while, as if it had never begun, or one begun and given up again
## and again would keep it for good.
func end_hold(landed: bool) -> void:
	var ticks: int = _held
	_held = -1
	if ticks < 0 or landed:
		return
	since_hurt = _held_from.x
	decay_tick = _held_from.y
	for i: int in ticks:
		_fade()


## One tick of the paladin's conviction: no blow taken for a while, it fades.
func _fade() -> void:
	if since_hurt < Config.PALADIN_CONVICTION_DECAY_DELAY_TICKS:
		since_hurt += 1
		decay_tick = 0
	elif resource > 0:
		decay_tick += 1
		if decay_tick >= Config.PALADIN_CONVICTION_DECAY_TICKS:
			decay_tick = 0
			resource -= 1


## Adds `n` to the class meter, not past its cap (Skills.resource_cap). Returns what was added.
func gain(class_id: String, n: int) -> int:
	var cap: int = Skills.resource_cap(class_id)
	if n <= 0 or cap <= 0:
		return 0
	var before: int = resource
	resource = mini(resource + n, cap)
	return resource - before


## Spends `n` of the class meter: all or nothing. False when there is not enough (nothing spent).
func spend(n: int) -> bool:
	if n < 0 or resource < n:
		return false
	resource -= n
	return true


## The player of `class_id` took `amount` HP of damage (a hit that landed, a poison tick): the paladin's conviction grows
## (Config.PALADIN_CONVICTION_PER_HP) and its fading waits again.
func on_hurt(class_id: String, amount: int) -> int:
	if class_id != "paladin" or amount <= 0:
		return 0
	_held = -1
	since_hurt = 0
	decay_tick = 0
	return gain(class_id, amount * Config.PALADIN_CONVICTION_PER_HP)


## The player of `class_id` healed `amount` HP with a skill: the cleric's faith grows (Config.CLERIC_FAITH_PER_HP).
func on_heal_done(class_id: String, amount: int) -> int:
	if class_id != "cleric" or amount <= 0:
		return 0
	return gain(class_id, amount * Config.CLERIC_FAITH_PER_HP)


## The player of `class_id` broke `blocks` blocks mining: the miner's endurance grows (Config.MINER_ENDURANCE_PER_BLOCK).
func on_mined(class_id: String, blocks: int) -> int:
	if class_id != "miner" or blocks <= 0:
		return 0
	return gain(class_id, blocks * Config.MINER_ENDURANCE_PER_BLOCK)


## The player of `class_id` taunted `foes` foes: the paladin's conviction grows (Config.PALADIN_CONVICTION_PER_TAUNTED, _TAUNT_MAX).
func on_taunted(class_id: String, foes: int) -> int:
	if class_id != "paladin" or foes <= 0:
		return 0
	return gain(class_id, mini(foes * Config.PALADIN_CONVICTION_PER_TAUNTED, Config.PALADIN_CONVICTION_TAUNT_MAX))


## A holy burst of the player of `class_id` hit `foes` foes: the cleric's faith grows (Config.CLERIC_FAITH_PER_BURST_HIT, _BURST_MAX).
func on_burst_hit(class_id: String, foes: int) -> int:
	if class_id != "cleric" or foes <= 0:
		return 0
	return gain(class_id, mini(foes * Config.CLERIC_FAITH_PER_BURST_HIT, Config.CLERIC_FAITH_BURST_MAX))


## A swing of the pickaxe of the player of `class_id` hit `foes` foes: the miner's endurance grows once (Config.MINER_ENDURANCE_PER_BLOW).
func on_pick_hit(class_id: String, foes: int) -> int:
	if class_id != "miner" or foes <= 0:
		return 0
	return gain(class_id, Config.MINER_ENDURANCE_PER_BLOW)


## Death (Config.SKILL_RESOURCE_LOST_ON_DEATH): the meter is lost; the cooldowns run on (the game clock). M9b: a ward ends.
func on_death() -> void:
	if Config.SKILL_RESOURCE_LOST_ON_DEATH:
		resource = 0
	_held = -1
	since_hurt = 0
	decay_tick = 0
	focus_tick = 0
	was_moving = false
	ward_pct = 0
	ward_ticks = 0
	zeal_pct = 0  # M10a: ● R45 "죽으면 사라진다"
	zeal_ticks = 0
	zeal_from_prayer = false


## M9b: a ward of `pct` percent for `ticks` (the guardian oath). A running one keeps the stronger percent and the longer time
## (Config.EFFECT_REFRESH_KEEPS_STRONGER, else the new one replaces it). False when it gives nothing.
func add_ward(pct: int, ticks: int) -> bool:
	if pct <= 0 or ticks <= 0:
		return false
	if ward_ticks > 0 and Config.EFFECT_REFRESH_KEEPS_STRONGER:
		ward_pct = maxi(ward_pct, pct)
		ward_ticks = maxi(ward_ticks, ticks)
	else:
		ward_pct = clampi(pct, 0, 100)
		ward_ticks = ticks
	return true


## M9b: warded now.
func warded() -> bool:
	return ward_ticks > 0 and ward_pct > 0


## M10a: zeal of `pct` percent for `ticks` (a prayer's end: `from_prayer`, a meditation's). A running one keeps the stronger percent
## and the longer time (Config.EFFECT_REFRESH_KEEPS_STRONGER, else the new one replaces it). M10-fix: a prayer's zeal over a
## meditation's makes it a prayer's (a meditation is refused while any zeal lasts, so never the other way). False when it gives
## nothing.
func add_zeal(pct: int, ticks: int, from_prayer: bool = false) -> bool:
	if pct <= 0 or ticks <= 0:
		return false
	if zeal_ticks > 0 and Config.EFFECT_REFRESH_KEEPS_STRONGER:
		zeal_pct = maxi(zeal_pct, pct)
		zeal_ticks = maxi(zeal_ticks, ticks)
		zeal_from_prayer = zeal_from_prayer or from_prayer
	else:
		zeal_pct = pct
		zeal_ticks = ticks
		zeal_from_prayer = from_prayer
	return true


## M10a: zeal runs now.
func zealous() -> bool:
	return zeal_ticks > 0 and zeal_pct > 0


func describe() -> String:
	var text: String = "cd=%s res=%d ward=%d/%d" % [cooldowns, resource, ward_pct, ward_ticks]
	return text + (" zeal=%d/%d" % [zeal_pct, zeal_ticks] if zealous() else "")
