class_name SfxEars
extends RefCounted
## 2-3 sound round 2 (● game-concept §13 R59): what is heard of one map's fight. CombatView has one and calls hear() at the end of every
## sync, so it works the same alone, for a host and for a client (whose arena is the mirror it draws). It keeps what it saw at the last
## look and plays an event (Sfx) when something new shows: a telegraph starts, a blow lands, a skill's burst, strike or zone appears, a
## fire, a splash, the boss's state, a pillar. Screen side only: it reads the arena, never changes it, and nothing of it is on the wire.
## The first look, and every look while the map is hidden, only remember.
## Elsewhere: HP going down, deaths, the kinds' shots and charges and the saint's blows are played by the figures' own views; what a
## player's own body does by Player; world edits (doors, building, trees, ore, farming) by edit_event() below, purifying by its flashes (PurifyView).

## A heretic kind's warning (its telegraph starts).
const WARN: Dictionary[StringName, StringName] = {
	HereticSim.KNIFE: &"knife_ready", HereticSim.CROSSBOW: &"crossbow_wind", HereticSim.FIREBOMB: &"bomb_light",
	HereticSim.FLAGELLANT: &"whip_ready", HereticSim.PRIEST: &"priest_chant", HereticSim.HOUND: &"hound_growl",
	HereticSim.BLOATED: &"swell", HereticSim.ROOT: &"root_ready",
	HereticSim.HORNED: &"knife_ready", HereticSim.SHADOW: &"hound_growl", HereticSim.SCORCHER: &"bomb_light",  # PROVISIONAL: borrowed
}
## Arena.BurstKind -> its event.
const BURSTS: Dictionary[int, StringName] = {
	Arena.BurstKind.TAUNT: &"taunt", Arena.BurstKind.SLAM: &"slam", Arena.BurstKind.HEAL: &"heal", Arena.BurstKind.OATH: &"oath",
	Arena.BurstKind.HOLY: &"holy_burst", Arena.BurstKind.RAIN: &"rain_land", Arena.BurstKind.ROCKS: &"rocks_land",
	Arena.BurstKind.CRUSH: &"crush", Arena.BurstKind.HEAVY: &"heavy", Arena.BurstKind.SWEEP: &"sweep",
	Arena.BurstKind.CAPTURE: &"snare", Arena.BurstKind.SHIELD_BREAK: &"shield_break", Arena.BurstKind.FIRE_OUT: &"fire_out",
	Arena.BurstKind.DAZE: &"daze", Arena.BurstKind.POOL_CLEAN: &"pool_clean", Arena.BurstKind.BODY_BURST: &"body_burst",
	Arena.BurstKind.ROOT_DUG: &"root_dug", Arena.BurstKind.GULP: &"body_burst",  # PROVISIONAL: a sack of the same stuff bursts, if a smaller one
	Arena.BurstKind.BREATH: &"saint_slam", Arena.BurstKind.GUARDED: &"shield_hit",
}
## A choice skill (ChoiceCasts) -> what is heard when it comes down. PROVISIONAL: all but the bell, the last rock and
## the herbalist's two borrow a sound another skill has, till they have their own: never one that heals for one that strikes.
const CASTS: Dictionary[StringName, StringName] = {Skills.JUDGEMENT: &"holy_burst", Skills.UPHEAVAL: &"rocks_land",
	Skills.SPIRIT_HERD: &"arrow_fan", Skills.NIGHT_FOREST: &"forest",
	Skills.BULWARK: &"holy_burst", Skills.STAR_RAIN: &"rain_land", Skills.EVENING_BELL: &"toll", Skills.ROSE_WINDOW: &"holy_burst",
	Skills.BRIGHT_VEIN: &"slam", Skills.MOON_CAPS: &"moon_caps", Thief.CHAIN: &"sword"}
## One that stands a while before that -> what is heard as it goes up.
const CAST_STARTS: Dictionary[StringName, StringName] = {Skills.BULWARK: &"oath", Skills.ROSE_WINDOW: &"blessing"}
## The last blow of one that comes down on many spots -> what is heard over it.
const CAST_ENDS: Dictionary[StringName, StringName] = {Skills.UPHEAVAL: &"last_rock", Thief.CHAIN: &"crush"}
const STRIKES: Dictionary[int, StringName] = {Arena.StrikeKind.ARROWS: &"rain_call", Arena.StrikeKind.ROCKS: &"rocks_call"}
const ZONES: Dictionary[int, StringName] = {Arena.ZoneKind.BLESSING: &"blessing", Arena.ZoneKind.MIST: &"mist"}
## The archer's skill arrows -> what is heard over the bow's own shot when they leave it (a fan's arrows are one moment).
const SKILL_SHOTS: Dictionary[StringName, StringName] = {Skills.PIERCING_ARROW: &"arrow_pierce", Skills.FAN_SHOT: &"arrow_fan"}
## BossSim.Attack -> its warning.
const BOSS_WARN: Dictionary[int, StringName] = {
	BossSim.Attack.CLEAVE: &"boss_warn_cleave", BossSim.Attack.VOLLEY: &"boss_warn_fire", BossSim.Attack.BURN: &"boss_warn_fire",
	BossSim.Attack.SCATTER: &"saint_warn_scatter", BossSim.Attack.CROSS: &"saint_warn_cross", BossSim.Attack.SLAM: &"saint_warn_slam",
	BossSim.Attack.EMBERS: &"boss_warn_fire", BossSim.Attack.FAN: &"saint_warn_cross", BossSim.Attack.CRUSH: &"saint_warn_slam",
}
## The placeables a player puts down (taking one away is heard as demolishing) -> the event of putting it down.
const PUT: Dictionary[int, StringName] = {
	WorldData.PLACEABLE_TORCH: &"torch", WorldData.PLACEABLE_WALL_TORCH: &"torch", WorldData.PLACEABLE_LANTERN: &"torch",
	WorldData.PLACEABLE_ALCHEMY: &"build_wood", WorldData.PLACEABLE_WORKBENCH: &"build_wood", WorldData.PLACEABLE_ANVIL: &"build_stone",
	WorldData.PLACEABLE_RELIC: &"build_stone", WorldData.PLACEABLE_CIRCLE: &"build_stone", WorldData.PLACEABLE_CHEST: &"build_wood",
}

## IMPL: an attack without a strike tick of its own (its circles wait) is warned of while it is no older than this.
const LATE_TICKS: int = 20
## IMPL: a priest's shield that goes with no more than this left to it (ticks) ran out; with more it was broken.
const SHIELD_RAN_OUT_TICKS: int = 2
## IMPL: how far past a zone's edge (px) a heal's sparks still count as the zone's (a client draws the two at different times).
const PULSE_SLACK_PX: float = 8.0

## A heretic as it was at the last look.
class Foe:
	extends RefCounted
	var state: int = 0
	var ticks: int = 0
	var burst_in: int = 0
	var shield: int = 0
	var shield_ticks: int = 0
	var flash: int = 0
	var hp: int = 0
	var clock: int = 0
	var charge: Vector2 = Vector2.ZERO  # which way it charges


## perf [9]: what _new keeps, by kind and id packed into one int (_key): one to one, no text made per thing per tick.
enum Thing { BURST = 1, STRIKE, ZONE, SPLASH, FIRE, BOLT, CIRCLE, DEBRIS, CAST, CAST_END, CAST_START, CAST_BROKEN, BREATH }

## An elite hound on its way (Roamers.growls) growls so much lower than one about to leap.
const ROAM_LOWER: float = -5.0
## Its howl once it has seen somebody (Main._on_told, Note.PACK_HOWLS) so much higher.
const HOWL_HIGHER: float = 4.0
## The ground's breath (Breath) is a bloated one's swelling, so much lower.
const BREATH_LOWER: float = -6.0
const TOLLS_KEPT: int = 8  # more than a cast has: its id and a toll make one key
const BROKEN_KEPT: int = 64
## Of a cast's falling stars these are heard: enough to be more than one, apart enough not to be a noise. PROVISIONAL.
const STARS_HEARD: Array[int] = [0, 2, 4]

var _looked: bool = false
var _foes: Dictionary[int, Foe] = {}
## What was there at the last look (_key) and what is there now: two dictionaries used in turn (perf [9]: cleared, not made anew).
var _seen: Dictionary[int, bool] = {}
var _now: Dictionary[int, bool] = {}
var _foes_now: Dictionary[int, Foe] = {}
## The zones at the last look (one's last heal comes on the tick it ends).
var _zones: Array[Arena.Zone] = []
## The mists on their way (Sent): whether each is to be heard as it gets there.
var _sent: Dictionary[int, bool] = {}
## The shots and bolts in flight at the last look (an arrow that ended in a wall is heard).
var _flying: Dictionary[int, Arena.Shot] = {}
var _spits: Dictionary[int, BossFight.Bolt] = {}
var _bolts: Dictionary[int, BossFight.Bolt] = {}
var _shrine_hp: int = 0
var _ash_hp: Dictionary[Vector2i, int] = {}
var _boss_state: int = 0
var _boss_ticks: int = 0
var _boss_phase: int = 1
var _pillars: Dictionary[int, Vector3i] = {}  # pillar index -> (hits, falling or fallen, refused)


## Looks at `a` as it is now. `aloud`: its map is on the screen.
func hear(a: Arena, aloud: bool) -> void:
	var play: bool = aloud and _looked
	_looked = true
	_now.clear()
	_hear_foes(a, play)
	for b: Arena.Burst in a.bursts:
		if b.kind == Arena.BurstKind.WORKED:  # its sound is the station's
			_new(_key(Thing.BURST, b.id), &"", b.pos, false)
			if play and not _seen.has(_key(Thing.BURST, b.id)):
				BenchWork.hear(b)
			continue
		var pulse: bool = b.kind == Arena.BurstKind.HEAL and (_in_beat(a.zones, b) or _in_beat(_zones, b) or _in_window(a.casts, b))
		_new(_key(Thing.BURST, b.id), &"heal_pulse" if pulse else _of(BURSTS, b.kind), b.pos, play)
	_zones.assign(a.zones)
	for s: Arena.Strike in a.strikes:
		_new(_key(Thing.STRIKE, s.id), _of(STRIKES, s.kind), s.pos, _begins(s.id) and play)
	for c: ChoiceCasts.Cast in a.casts.list:
		if CAST_STARTS.has(c.skill):
			_new(_key(Thing.CAST_START, c.id), CAST_STARTS[c.skill], c.spots[0], _begins(c.id) and play)
		var ev: StringName = CASTS.get(c.skill, &"")
		for i: int in c.broken.size():  # what broke on a bulwark
			_new(_key(Thing.CAST_BROKEN, c.id * BROKEN_KEPT + mini(i, BROKEN_KEPT - 1)), &"shot_wall", c.broken[i], play)
		for i: int in c.done:
			if i > 0 and Skills.num_i(c.skill, "tolls") == 0 and c.skill != Thief.CHAIN and not (c.skill == Skills.STAR_RAIN and STARS_HEARD.has(i)):
				continue  # each toll and cut, some of the stars, but one sound for a line of rocks
			_new(_key(Thing.CAST, c.id * TOLLS_KEPT + i), ev, c.spots[i], play and i >= c.missed)
		if c.done == c.spots.size() and CAST_ENDS.has(c.skill):
			_new(_key(Thing.CAST_END, c.id), CAST_ENDS[c.skill], c.spots[c.done - 1], play)
	for z: Arena.Zone in a.zones:
		if Sent.flies(z):
			if not _sent.has(z.id):
				_sent[z.id] = play and _begins(z.id)
			continue  # its bottle has not broken
		var begins: bool = play and (_sent[z.id] if _sent.has(z.id) else _begins(z.id))
		_sent.erase(z.id)
		_new(_key(Thing.ZONE, z.id), _of(ZONES, z.kind), z.pos, begins)
		if z.kind == Arena.ZoneKind.MIST and Stuck3D.draws():
			_new(_key(Thing.SPLASH, z.id), &"flask_break", z.pos, begins)
	for sp: Arena.Splash in a.splashes:
		_new(_key(Thing.SPLASH, sp.id), &"flask_break", sp.pos, play)
	for f: Arena.Fire in a.fires:
		_new(_key(Thing.FIRE, f.id), &"fire_burst", f.pos, play)
	for pool: Arena.Fire in a.pools:
		if pool.rising():
			_new(_key(Thing.BREATH, pool.id), &"swell", pool.pos, play, BREATH_LOWER)
	_own_begun = _own_low
	_hear_shots(a, play)
	_hear_shrines(a, play)
	if a.boss != null and a.boss.sim != null:
		_hear_boss(a.boss, play)
	var was: Dictionary[int, bool] = _seen
	_seen = _now
	_now = was


## perf [9]: thing `kind` (Thing) with id `id` as one key (ids stay under 2^48).
static func _key(kind: int, id: int) -> int:
	return kind << 48 | (id & 0xFFFFFFFFFFFF)


static func _of(table: Dictionary[int, StringName], key: int) -> StringName:
	return table.get(key, &"")


func _new(key: int, ev: StringName, at: Vector2, play: bool, semitones: float = 0.0) -> void:
	_now[key] = true
	if play and not ev.is_empty() and not _seen.has(key):
		Sfx.play(ev, at, semitones)


## Whether heal `b` is one of `zones`' (the blessing, the mist: over everyone in it twice a second), not the cleric's one heal: it lies in
## the zone and started on one of its beats. A client's mirrored zone has no beat (interval 1): there every heal inside one counts.
static func _in_beat(zones: Array[Arena.Zone], b: Arena.Burst) -> bool:
	for z: Arena.Zone in zones:
		if z.pos.distance_to(b.pos) <= z.radius + PULSE_SLACK_PX and (z.age - b.age) % maxi(z.interval, 1) == 0:
			return true
	return false


## Whether heal `b` is a rose window's (ChoiceCasts._heal: twice a second too). On a client's mirror every heal inside one counts, as for the zones.
static func _in_window(casts: ChoiceCasts, b: Arena.Burst) -> bool:
	for c: ChoiceCasts.Cast in casts.list:
		var every: int = Skills.num_i(c.skill, "heal_every")
		if every > 0 and c.spots[0].distance_to(b.pos) <= c.radius + PULSE_SLACK_PX and (casts.mirror or (c.age - b.age) % every == 0):
			return true
	return false


func _hear_foes(a: Arena, play: bool) -> void:
	var now: Dictionary[int, Foe] = _foes_now
	now.clear()
	for h: HereticSim in a.heretics:
		var was: Foe = _foes.get(h.id, null)
		if play and was != null:
			var attacking: bool = h.alive() and h.state == HereticSim.State.ATTACK
			var again: bool = was.state == HereticSim.State.ATTACK and h.state_ticks >= was.ticks
			if attacking and not again and h.state_ticks < h.telegraph():
				var warning: StringName = WARN.get(h.kind, &"knife_ready")
				Sfx.play(&"swell" if h.slams() else warning, h.pos)  # PROVISIONAL: the heavy blow's is a low one
			if attacking and (h.kind == HereticSim.KNIFE or h.kind == HereticSim.SHADOW or h.kind == HereticSim.HORNED and not h.slams()):
				var from: int = was.ticks if again else -1
				if _passed(from, h.state_ticks, h.telegraph()) \
						or (h.again() and _passed(from, h.state_ticks, h.telegraph() + h.num_i("elite_gap"))):
					Sfx.play(&"knife_swing", h.pos)
			if was.charge != Vector2.ZERO and not h.charging() and a.light_before(h, was.charge) and View3D.pictured(h.pos):
				Sfx.play(&"light_stops", h.pos)
			if h.burst_in > 0 and was.burst_in == 0:
				Sfx.play(&"swell", h.pos)  # R75: a killed bloated one's body swells before it bursts
			if h.shield < was.shield:
				_hear_shield(h, was)
			elif h.shield > 0 and h.shield == was.shield and h.hp == was.hp and h.flash_ticks > was.flash:
				Sfx.play(&"shield_hit", h.pos)  # a client's copy knows only that a shield is up: the blow it held shows in the flash
			if Roamers.growls(h) and (h.clock + h.id) / Config.ROAM_GROWL_TICKS != (was.clock + h.id) / Config.ROAM_GROWL_TICKS:
				Sfx.carried(&"hound_growl", h.pos, ROAM_LOWER, Config.ROAM_CARRY)
		var f: Foe = was if was != null else Foe.new()  # perf [9]: the last look's, filled again (read above first)
		f.state = h.state
		f.ticks = h.state_ticks
		f.burst_in = h.burst_in
		f.shield = h.shield
		f.shield_ticks = h.shield_ticks
		f.flash = h.flash_ticks
		f.hp = h.hp
		f.clock = h.clock
		f.charge = h.attack_dir if h.charging() else Vector2.ZERO
		now[h.id] = f
	_foes_now = _foes
	_foes = now


## A priest's shield on `h` took something since the last look: it broke (by whatever; with the break's own burst it is one sound),
## or it held a blow, which the body's flash shows (no HP went down, so the figure's own hit is silent; a poison's tick on it shows nothing).
## One that ran out is silent.
static func _hear_shield(h: HereticSim, was: Foe) -> void:
	if h.shield > 0:
		if h.flash_ticks > 0 and h.flash_ticks >= was.flash:
			Sfx.play(&"shield_hit", h.pos)
	elif was.shield_ticks > SHIELD_RAN_OUT_TICKS:
		Sfx.play(&"shield_break", h.pos)


## Whether tick `at` lies after `from` and not after `to`.
static func _passed(from: int, to: int, at: int) -> bool:
	return from < at and at <= to


var _own_begun: int = 0
var _own_low: int = 0


## Not for a guest's own that was heard to begin and is back in sight, as _own_heard. What there is of one look is all new or none of it is (`hear` ends with it).
func _begins(id: int) -> bool:
	_own_low = mini(_own_low, id)
	return id >= 0 or id < _own_begun


var _own_heard: int = 0  # the last of a guest's own (NetCombat._own_id goes down): one may be out of sight till the host's word of it comes, and has been heard


## An archer's skill arrow let go, an arrow, a crossbow's or a bolt of light that a wall stopped, a root's spit that ended.
func _hear_shots(a: Arena, play: bool) -> void:
	var flying: Dictionary[int, Arena.Shot] = {}
	for s: Arena.Shot in a.shots:
		flying[s.id] = s
		if play and SKILL_SHOTS.has(s.item) and not _flying.has(s.id) and (s.id >= 0 or s.id < _own_heard):
			Sfx.play(SKILL_SHOTS[s.item], s.pos)
	for id: int in flying:
		_own_heard = mini(_own_heard, id)
	if play:
		for id: int in _flying:
			if not flying.has(id) and _flying[id].stopped_by == "wall":
				Sfx.play(&"shot_wall" if _flying[id].kind == Combat.Kind.ARROW else &"light_wall", _flying[id].pos)
	_flying = flying
	var spits: Dictionary[int, BossFight.Bolt] = {}
	for b: BossFight.Bolt in a.spits:
		spits[b.id] = b
	if play:
		for id: int in _spits:
			if not spits.has(id) and _spits[id].done and _spits[id].stopped_by != "bulwark":
				Sfx.play(&"spit_hit", _spits[id].pos)
	_spits = spits
	var bolts: Dictionary[int, BossFight.Bolt] = {}
	for b: BossFight.Bolt in a.bolts:
		bolts[b.id] = b
	if play:
		for id: int in _bolts:
			if bolts.has(id):
				continue
			if _bolts[id].stopped_by == "wall":  # it stands in it as the player's own do
				Sfx.play(&"shot_wall", _bolts[id].pos)
			elif _bolts[id].stopped_by == "light" and View3D.pictured(_bolts[id].pos):
				Sfx.play(&"light_stops", _bolts[id].pos)
	_bolts = bolts


## A blow on the heretics' altar or on a small shrine in the ash (a kept one as on a priest's shield; breaking is a world edit: edit_event).
func _hear_shrines(a: Arena, play: bool) -> void:
	if play and a.shrine_hp < _shrine_hp and a.shrine_hp > 0 and a.shrine_rect().has_area():
		Sfx.play(&"shield_hit" if ShrineWard.keepers(a, a.shrine_rect().position) > 0 else &"shrine_hit", FixtureView.foot_of(a.shrine_rect()))
	_shrine_hp = a.shrine_hp
	if a.spread == null or a.spread.data != a.data:
		return
	for i: int in a.spread.standing_shrines():
		var s: CorruptionSpread.Source = a.spread.sources[i]
		var c: Vector2i = s.rect.position
		if play and s.hp < _ash_hp.get(c, 0):
			Sfx.play(&"shield_hit" if ShrineWard.keepers(a, c) > 0 else &"shrine_hit", centre(c))
		_ash_hp[c] = s.hp


func _hear_boss(f: BossFight, play: bool) -> void:
	var b: BossSim = f.sim
	var saint: bool = f.saint()
	if play:
		if _boss_state == BossSim.State.SLEEP and b.state != BossSim.State.SLEEP and b.alive():
			Sfx.play(&"saint_wake" if saint else &"boss_wake", b.pos)
		elif b.phase > _boss_phase and b.alive():
			Sfx.play(&"saint_phase" if saint else &"boss_phase", b.pos)
		if b.state == BossSim.State.ATTACK and b.alive():
			var again: bool = _boss_state == BossSim.State.ATTACK and b.state_ticks >= _boss_ticks
			if not again and b.state_ticks < maxi(BossSim.strike_tick(b.attack), LATE_TICKS):  # the circles' attacks strike at tick 0
				Sfx.play(_of(BOSS_WARN, b.attack), b.pos)
			if b.attack == BossSim.Attack.CLEAVE and not b.stunned() \
					and _passed(_boss_ticks if again else -1, b.state_ticks, BossSim.strike_tick(b.attack)):
				Sfx.play(&"boss_cleave", b.pos)
	_boss_state = b.state
	_boss_ticks = b.state_ticks
	_boss_phase = b.phase
	for bolt: BossFight.Bolt in f.bolts:
		_new(_key(Thing.BOLT, bolt.id), &"boss_volley", bolt.origin, play)
	for c: BossFight.Circle in f.circles:
		if c.erupted and not c.pool:
			_new(_key(Thing.CIRCLE, c.id), &"boss_erupt", c.pos, play)
	for d: BossFight.Debris in f.debris:
		_new(_key(Thing.DEBRIS, d.id), &"pillar_land", d.pos, play)
	for i: int in f.pillars.size():
		var p: BossFight.Pillar = f.pillars[i]
		var now: Vector3i = Vector3i(p.hits, 0 if p.whole() else 1, p.refused_ticks)
		var was: Vector3i = _pillars.get(i, now)
		if play:
			if now.y > was.y:
				Sfx.play(&"pillar_fall", p.centre())
			elif now.x > was.x:
				Sfx.play(&"pillar_crack", p.centre())
			elif now.z > was.z:
				Sfx.play(&"clink", p.centre())  # not a miner's blow: the pillar's refused mark shows
		_pillars[i] = now


# --- the world's edits (GameWorld.apply_edit: every machine applies the same ones) ------------------------------------------------

static func centre(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE


## What edit `e`, just applied to `d`, sounds like (&"" = nothing); `was` = the cell's value before it (an item put on the ground: 1 when it
## lay there already). What the world does by itself (crops growing and drying, stumps growing back, the corruption creeping, the merchant,
## the generators' pieces) is silent; so is a purified tile's edit: it is heard as it brightens (PurifyView.advance).
static func edit_event(d: WorldData, e: EditLog.WorldEdit, was: int) -> StringName:
	if e.kind == EditLog.Kind.DROP_PUT:
		return &"drop" if was == 0 else &""  # not the rest of a stack a full bag took some of
	if e.kind != EditLog.Kind.CELL or e.value == was:
		return &""
	match e.layer:
		WorldData.Layer.WALL:
			return _wall_event(d, e, was)
		WorldData.Layer.FLOOR_PIECE:
			return &"demolish" if e.value == WorldData.FLOOR_PIECE_NONE else &"build_stone"  # stone is the only floor (R37)
		WorldData.Layer.PLACEABLE:
			return _placeable_event(e.value, was)
		WorldData.Layer.VEGETATION:
			return _field_event(Farming.Field.of(e.value), Farming.Field.of(was))
	return &""


static func _wall_event(d: WorldData, e: EditLog.WorldEdit, was: int) -> StringName:
	var now_kind: int = e.value & Walls.KIND_MASK
	var was_kind: int = was & Walls.KIND_MASK
	if now_kind == was_kind:
		return &""  # a natural wall's hits: the swing's own sound
	if was_kind == Walls.KIND_DOOR and now_kind == Walls.KIND_DOOR_OPEN:
		return &"door_open"
	if was_kind == Walls.KIND_DOOR_OPEN and now_kind == Walls.KIND_DOOR:
		return &"door_close"
	if was_kind == Walls.KIND_NONE:
		return &"build_wood" if now_kind == Walls.KIND_DOOR else &"build_stone"
	if was_kind == Walls.KIND_ROCK and now_kind == Walls.KIND_NONE:
		return &"ore_break" if Walls.ore_at(d, e.cell) != Walls.ORE_NONE else &"rock_break"  # its ore goes with the next edit
	return &"demolish" if now_kind == Walls.KIND_NONE else &""


static func _placeable_event(now: int, was: int) -> StringName:
	if was == WorldData.PLACEABLE_TREE and now == WorldData.PLACEABLE_STUMP:
		return &"tree_fall"
	if now == WorldData.PLACEABLE_SHRINE_BROKEN or now == WorldData.PLACEABLE_ASH_SHRINE_BROKEN:
		return &"shrine_break"
	if now == WorldData.PLACEABLE_LANTERN_OUT:
		return &"lamp_out"
	if was == WorldData.PLACEABLE_LANTERN_OUT and now == WorldData.PLACEABLE_LANTERN:
		return &"lamp_lit"
	if PUT.has(now):
		return PUT[now]
	return &"demolish" if PUT.has(was) or was == WorldData.PLACEABLE_LANTERN_OUT else &""


static func _field_event(now: Farming.Field, was: Farming.Field) -> StringName:
	var now_kind: int = now.kind if now != null else Farming.KIND_NONE
	var was_kind: int = was.kind if was != null else Farming.KIND_NONE
	if was_kind == Farming.KIND_NONE and now_kind != Farming.KIND_NONE:
		return &"plant"
	if was_kind != Farming.KIND_NONE and now_kind == Farming.KIND_NONE and was.ripe():
		return &"harvest"
	return &""
