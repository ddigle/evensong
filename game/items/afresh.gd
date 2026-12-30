class_name Afresh
extends RefCounted
## docs/design/gear-late.md "빈손으로 다시": who has beaten the saint somewhere (Config.AFRESH_BOSS) and comes into a world he has just made with nothing on him
## begins by that alone, and the days till that boss falls there are counted; the fewest are kept, and names come with it (Config.AFRESH_NAMES). Alone, and in that
## world till then: another world or a session ends it, a death does not, and nothing is lost by it. Nothing is asked and nothing taken away (● R54, R56).
## Only the rules are here; the run and the record are the character's (Vow.afresh, fewest), Main._begin_afresh and _watch_afresh follow it.

## The relic of the boss whose fall ends it.
static func relic() -> StringName:
	return Config.SAINT_RELIC if Config.AFRESH_BOSS == Config.CALL_SAINT else Config.BOSS_RELIC


## Whether character `c` has beaten him somewhere: it had his relic in its hands once.
static func knows(c: CharacterSave.Sheet) -> bool:
	return c.seen.has(relic()) or c.stacks.any(func(s: ItemStack) -> bool: return s != null and s.id == relic())


## Whether `c` has nothing on it but what a new character starts with (Main.give_start_weapon, give_start_torches).
static func empty(c: CharacterSave.Sheet) -> bool:
	if c.armor != null or c.worn.any(func(s: ItemStack) -> bool: return s != null):
		return false
	var torches: int = 0
	for s: ItemStack in c.stacks:
		if s == null:
			continue
		if s.id == &"torch":
			torches += s.count
		elif s.id != Combat.class_weapon(c.class_id):
			return false
	return torches <= Config.START_TORCHES


## Whether that boss has fallen in the world of `p`.
static func fell(p: WorldProgress) -> bool:
	return p.boss2_defeated if Config.AFRESH_BOSS == Config.CALL_SAINT else p.boss_defeated
