class_name Arena
extends RefCounted
## One map's combat (M4a): its heretics, the shots in flight, the heretic shrine's hit points and the
## heretic spawner. step() runs one tick after the players on that map have stepped; player_attack()
## resolves a weapon's hit frame (Player.action_impact). Pure data and rules (no nodes of its own): the
## offline game (core/main.gd) keeps one per map and steps the one the local player is on; tests drive
## it directly. Heretics never leave their map. A map nobody is on does not tick (its heretics wait).
##
## Order inside step(): revives (a downed player, someone up holding F next to it), the heretics (target,
## move, attack: their knife lands on its hit tick), the shots (move, stop at a blocking tile, an enemy
## or the shrine), corpses gone, then the spawner. World changes (the shrine breaking) come back as edits
## (net/edit_log.gd) for the caller to apply, like the other world rules, so M4b can send them.
## Values PROVISIONAL (Config "M4a"); the rules: combat/combat.gd.
##
## M4b (sessions): the host keeps one arena per map (net/session_host.gd) and steps the ones with players
## on them; `now` is the host tick (set by the host each tick) and, with `logging` on, every shot let go or
## stopped and every hit on a heretic is recorded (shot_events, hits) for the host to send and log. 2-4a: the
## heretics' bolts, bottles, fires, pools and the small shrines' HP too. Recording never draws a random number
## or takes an id: an arena that logs plays as one that does not. A client
## draws a mirror arena (Arena.mirror: data only, never stepped) filled from the host's enemy batches and
## shot events (net/net_combat.gd).
##
## M4-fix: the caller calls idle_tick() on a tick it does not step an arena (nobody on its map). The first
## such tick after the arena was stepped empties it (on_emptied, PROVISIONAL README "M4-fix 빈 지도"): an
## attack under way stops without its knife (as if it had ended: the attack cooldown follows), a stagger
## ends, every heretic forgets its target, the shots in the air are gone and the spawn timer starts over.
## So nothing that waits on a map nobody is on lands on the next player to arrive (at the stairs, where a
## fleeing player left), no shot flies on unseen, and the first spawn comes one interval after arriving.
##
## M9a (offline: the game turns `threat_on` on for its arenas; a session's host leaves it off until M9c): threat (○
## gameplay-design §2.3, Config "M9a 위협"): damage dealt to a heretic adds threat for its dealer (hit_heretic, a poison tick:
## the thrower's), a heal adds a little to every heretic engaged with someone near the healed ally (heal_threat), the paladin's
## taunt forces the heretics around him onto him for a while and puts his threat on top (taunt); pick_target takes the valid
## target with the highest threat (the M4 rules decide what is valid: up, in sight, outside the light), the nearest when no
## valid target has any (M4). The identity skills that work on heretics live here too: the taunt, the piercing arrow
## (skill_shot with `pierce`: it passes through heretics, each hit once), the ground slam (slam: a hit, a stagger by the M4 rule
## and a push). A skill's burst (display only: CombatView) is kept in `bursts` for Config.SKILL_BURST_TICKS. M9a also lets a
## thrown healing or buff potion follow the ally it was thrown at (Flask.follow_id, ● gameplay-design §2.1 R42).
##
## M9b (offline like M9a): the weapon skills and signatures that work here. melee_skill (the crushing blow, the heavy strike, the
## sweep: an arc of hits, a stun or a slow on what it hit, the shrine like a swing), fan_shot (ordinary arrows in a spread),
## area_hit (the holy burst: at once around a point). Strikes (`strikes`: the arrow rain, the rockfall) wait a delay with a warning
## and then hit every heretic in their circle (a stun for the rocks). Zones (`zones`: the cleric's blessing following him, the
## herbalist's healing mist on a point) heal every player up inside them on a rhythm; their heals are threat for their caster
## (heal_threat). A stun (stun_heretic, Config.SKILL_STUN_CANCELS_ATTACK) holds a heretic still and cancels its attack; a slow
## (slow_heretic) cuts its walking speed. Damage from any of them is threat for the caster (hit_heretic). No skill hurts a player.
##
## M9c (sessions: the host's arenas turn `threat_on` on, `logging` records what clients draw): a skill's shot goes out like a
## weapon's (its let-go event names the skill, NetProtocol kind 4, with the caster's slot); the bursts, strikes and zones go out at
## the end of the host's tick as events (skill_events: each once, with the tick it showed age 0, so a client draws the same frame
## the host does on the same tick); a zone that ends early (the blessing's cleric down, dead or gone) and a ward (note_ward) are
## events when they happen. `slots` (player node id -> session slot, the host fills it each tick) names players on the wire.
##
## M11a (M11c: a session host's surface arena too; a client's mirror holds a herd filled from the batches): `herd` = the surface's creatures (combat/creatures.gd).
## Every attack that can hit a heretic can hit them (basic attacks, shots, the damaging skills, a thrown poison; zeal and wear are
## in the damage and the swing already, so they count the same) by hit_creature; a stun or a slow lands on them where it lands on a
## heretic, the slam pushes them. The taunt, threat and a heretic's own rules never read them. Their clock is the herd's, not this
## step's (the map's players may be elsewhere: Main.step_creatures).
##
## M11b: ● "희귀 생물 포획·사냥은 아처만": a blow on a rare creature by anyone but the archer does nothing (creature_open, every path; it stops a shot
## like any body), its refused mark shows. The archer's arrows take the collection's class benefit (Collection.arrow_damage, after the
## tier-1 rule, before the zeal).
##
## M12a (offline: Main.ensure_combat gives the dungeon's arena a BossFight; a session's arenas have none until M12c): `boss` = the heretic
## leader's fight (combat/boss_fight.gd), stepped right after the heretics. Every path that hits a heretic hits the boss too (the swing's
## arc with its bigger body, a shot inside its box, the slam, the weapon skills with their stun and slow, the holy burst, the strikes, a
## thrown poison; the taunt and heal threat; zeal, tier-1 damage and the archer's benefit are in the damage passed), and a swing, a skill
## or a shot that meets one of its cracked pillars is a blow on it (the miner's) or refused (anyone else's). Its relics' drops come back
## with the step's (or the swing's) edits. The map emptying resets an awake fight (BossFight.on_emptied).

## A shot in flight (an arrow or a holy-light bolt).
class Shot:
	extends RefCounted
	var id: int = 0
	var kind: int = Combat.Kind.ARROW
	## Ground position (the body-point height; drawn Config.SHOT_DRAW_LIFT_PX higher) and unit direction.
	var pos: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2.RIGHT
	var speed: float = 0.0
	var left: int = 0
	var damage: int = 0
	## A bow's own shot: its damage without the zeal, what a rare creature takes (0 = `damage`: a skill's).
	var plain: int = 0
	## The shooter (node instance id; friendly fire off: it never hits a player).
	var owner_id: int = 0
	var done: bool = false
	## What stopped it: "", "wall", "heretic", "shrine", "player", "spent". M11a: "creature".
	var stopped_by: String = ""
	## M4b: the aim code it flies along, its weapon and the shooter's session slot (255 = none / offline),
	## the tick it was let go and where (a late client gets it as a let-go event).
	var born: int = 0
	var origin: Vector2 = Vector2.ZERO
	var aim: int = 0
	var item: StringName = &""
	var owner_slot: int = 255
	## M9a: a piercing shot (the archer's identity skill) flies on through heretics, each hit once (`pierced`: their ids; M11a: a
	## creature's id negated, the two count from 1 apart).
	var pierce: bool = false
	var pierced: Dictionary[int, bool] = {}
	## ThirdHit: which of its shooter's three it is (Strokes.of_three, as it left; a skill's: 0), and the foe it flew on through (its instance id; 0: none).
	var of_three: int = 0
	var through: int = 0
	## R89: the element of the weapon that let it go (&"" = none, a skill's; Element.blow).
	var element: StringName = &""
	## What is cut into it (Talents.with_blow).
	var rune: int = Talents.NONE
	var quells: bool = false  # Gear.quells of it


## M6a: a thrown potion in flight (the herbalist's skill, items/potions.gd): lobbed over bodies along the
## ground from `origin` to `target`, stopped sooner by what stops a shot (Combat.blocks_line).
class Flask:
	extends RefCounted
	var id: int = 0
	var item: StringName = &""
	var grade: int = 0
	## Ground point now, where it left the hand and where it lands at most.
	var pos: Vector2 = Vector2.ZERO
	var origin: Vector2 = Vector2.ZERO
	var target: Vector2 = Vector2.ZERO
	var owner_id: int = 0
	var done: bool = false
	## What ended it: "", "landed", "wall", "emptied".
	var stopped_by: String = ""
	## M6b: the thrower's session slot (255 = none / offline) and the tick it left the hand (a late client gets
	## it as a thrown event).
	var owner_slot: int = 255
	var born: int = 0
	## M9a: the ally a healing or buff potion was thrown at (node instance id, 0 = none): while that ally is up on this map the
	## bottle's landing point follows its body point (clamped to Config.THROW_RANGE_PX of the hand), so it lands on it.
	var follow_id: int = 0
	## M10a: the thrower's zeal when it left the hand (percent; 0 unless Config.ZEAL_COUNTS_POISON): a poison it splashes
	## ticks that much harder.
	var zeal_pct: int = 0

	## 0..1 of the way (for the arc it is drawn on).
	func progress() -> float:
		var total: float = origin.distance_to(target)
		return clampf(origin.distance_to(pos) / total, 0.0, 1.0) if total > 0.0 else 1.0


## M6a: where a thrown potion broke (shown Config.SPLASH_SHOW_TICKS; its effect is applied when it lands).
class Splash:
	extends RefCounted
	var id: int = 0
	var item: StringName = &""
	var pos: Vector2 = Vector2.ZERO
	var age: int = 0
	## Who it reached (counts for logs and tests).
	var players: int = 0
	var heretics: int = 0
	## M6b: why its potion broke ("landed", "wall"; NetProtocol.FLASK_STOPS) and the host tick it did.
	var why: String = "landed"
	var born: int = 0


## M4b: a hit on a heretic (logging on): which, how much, its HP after, who (the attacker's node instance
## id, 0 = unknown) and whether it died. M6-fix: `poison` = a poison tick (the thrower's), not a weapon hit (the
## host counts it apart, "poison_hits", and tags its log line).
class Hit:
	extends RefCounted
	## M11c: a creature's kind (then `heretic_id` = its id; &"" = a heretic).
	var creature: StringName = &""
	var heretic_id: int = 0
	var amount: int = 0
	var hp_after: int = 0
	var by_id: int = 0
	var killed: bool = false
	var poison: bool = false


## M9a: what a skill shows for a moment where it worked (display only, CombatView): the taunt's ring around the paladin, the
## ground slam's ring around the miner, the heal's sparks over the healed ally. M9b: the oath's ring, the holy burst's ring, the
## arrow rain's and the rockfall's rings where they landed, and the melee weapon skills' arcs (CRUSH, HEAVY, SWEEP: `aim`,
## `arc_deg`). M11b: a snare's catch (CAPTURE), appended (the wire sends the kind's index). 2-3 (● R73, only with
## kinds_on): a priest's shield broken by any blow (SHIELD_BREAK, on the heretic), burning ground put out by the
## holy burst (FIRE_OUT, `radius` the fire's), a flagellant's long stun from the rockfall (DAZE, on the heretic). R75:
## a corruption pool cleared (POOL_CLEAN, `radius` the pool's), a bloated one bursting (BODY_BURST, `radius` its burst's), a root dug out by
## the miner's pickaxe (ROOT_DUG, on the root). GULP: a root swallows its spit (Gulp; at its mouth).
## BREATH: the saint's breath lands in its one great circle (Breath.great_on, `radius` its reach).
## WORKED is no fight's: what one of a session does at a station, told to the others (BenchWork).
enum BurstKind { TAUNT, SLAM, HEAL, OATH, HOLY, RAIN, ROCKS, CRUSH, HEAVY, SWEEP, CAPTURE, SHIELD_BREAK, FIRE_OUT, DAZE, POOL_CLEAN,
	BODY_BURST, ROOT_DUG, GULP, BREATH, GUARDED, WORKED }


class Burst:
	extends RefCounted
	var id: int = 0
	var kind: int = BurstKind.TAUNT
	## Where it shows (feet), how far its ring reaches (px), ticks since it started.
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var age: int = 0
	## The player it follows (node instance id; 0 = it stays where it started).
	var follow_id: int = 0
	## M9b: an arc's middle (aim code) and width (degrees; 360 = a whole ring).
	var aim: int = 0
	var arc_deg: float = 360.0
	## View only, in no rule: a basic blow's (ThirdHit), not a skill's: its light is smaller (Glints3D.burst); what a skill threw against a wall
	## (_show_walled). Neither is a skill cast there (NetCombat.casts).
	var blow: bool = false
	var walled: bool = false
	## M9c: who made it (node instance id, 0 = unknown: a client draws its own at once) and whether its event went out.
	var owner_id: int = 0
	var announced: bool = false


## 2-3 (● gameplay-design §9 R70 the firebomb heretic): burning ground where its flask broke (feet level): every Config.HERETIC_KINDS
## firebomb `fire_interval` ticks (the first at once) a pulse of `damage` on every player up whose feet are within `radius` of `pos`, outside
## the light (the light rule), with nothing blocking a shot between; never a heretic; it never spreads and is gone after `ticks`.
## R75 (● §9): a bloated one's corruption pool is one too (`pools`, its numbers the bloated row's, its first pulse an interval after the burst).
class Fire:
	extends RefCounted
	var id: int = 0
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var age: int = 0
	var ticks: int = 0
	var interval: int = 1
	var damage: int = 0
	var hits: int = 0
	## 2-4a: the host tick it was made on (a late client gets it as made: NetProtocol.ground_of).
	var born: int = 0
	## 2-3 (● R77): a pool of boss 2's fight (its scatter's, its called bloated ones'): counted for its cap, gone with the fight.
	var saint: bool = false
	## A fire of the demon's embers (BossFight._leave_fire): the same, among the fires.
	var demon: bool = false
	## The third dungeon's lava run over (LavaSpill): the circle that rises, and the fire it becomes. It burns foes too, and as the demon's shields nobody.
	var lava: bool = false
	## The saint's breath (Breath): so many of its first ticks it only comes up and hurts nobody.
	var rise: int = 0
	## Talents.WIDE: how many ticks it has lost to that, and whether the clients heard of it (_tell_dry).
	var dried: int = 0
	var told_dry: bool = false
	## A third dungeon's weapon took its part of it (_quell): none does again, and what is left burns low.
	var quelled: bool = false

	func rising() -> bool:
		return rise > 0 and age <= rise

	## The great circle of that breath (Breath.great_on): as it is full it strikes once (Arena._breath_lands), and no pool lies there. Told by its width, which
	## a client is sent.
	func great() -> bool:
		return rise > 0 and radius >= Config.BREATH_GREAT_PX

	## How far it has come up (0..1).
	func risen() -> float:
		return clampf(float(age) / rise, 0.0, 1.0) if rise > 0 else 1.0


## M9b: a delayed strike on a circle (the archer's arrow rain, the miner's rockfall): it waits `delay` ticks (a warning ring shows,
## CombatView) and then hits every live heretic whose feet are within `radius` of `pos` with nothing blocking between `pos` and
## its body point: `damage` (threat for `owner_id`) and, left alive, a stun of `stun_ticks`.
enum StrikeKind { ARROWS, ROCKS }


class Strike:
	extends RefCounted
	var id: int = 0
	var kind: int = StrikeKind.ARROWS
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var delay: int = 0
	var age: int = 0
	var damage: int = 0
	var stun_ticks: int = 0
	var owner_id: int = 0
	## Set when it landed (it leaves `strikes` then): how many heretics it hit.
	var landed: bool = false
	var hits: int = 0
	## M9c: its event went out.
	var announced: bool = false

	## Ticks before it lands.
	func left() -> int:
		return maxi(delay - age, 0)


## M9b: a healing zone (the cleric's blessing following him, the herbalist's healing mist on a point): every `interval` ticks (the
## first an interval after it starts) every player up whose feet are within `radius` of `pos` gets `heal` HP (never past the
## maximum); it lasts `duration` ticks. `follow_id`: the player it follows (the blessing ends when that one is down, dead or gone).
enum ZoneKind { BLESSING, MIST }


class Zone:
	extends RefCounted
	var id: int = 0
	var kind: int = ZoneKind.BLESSING
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var duration: int = 0
	var interval: int = 1
	var heal: int = 0
	var age: int = 0
	var owner_id: int = 0
	var follow_id: int = 0
	var done: bool = false
	## HP it healed so far and how many pulses it gave (logs, tests).
	var healed: int = 0
	var pulses: int = 0
	## M9c: its event went out.
	var announced: bool = false

var data: WorldData
## The light rule's zone (SafeZone.for_world). M5b: worked out again when the altar moves (sync_world).
var safe: SafeZone
var map_id: int = Config.MAP_SURFACE
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var heretics: Array[HereticSim] = []
var shots: Array[Shot] = []
## M6a: thrown potions in flight and splashes being shown.
var flasks: Array[Flask] = []
var splashes: Array[Splash] = []
var next_id: int = 1
var spawn_timer: int = 0
## Spawn tries still left out for the pack that came last (_night_pack).
var _pack_tries: int = 0
## The players on this map at the last step (at least 1), up or not: cap and spawn_interval count them.
var people: int = 1
## Ticks until an elite may spawn here again (Config.HERETIC_ELITE_REST_TICKS). Stands still while the map is empty. format-29: saved
## (the world file's ARNn; a file before version 7 has none and its map starts with the whole rest: WorldSave.apply_arena).
var elite_rest: int = 0
var third: ThirdHit = ThirdHit.new(self)
## A session's host (SessionHost._setup_combat): it is kept where everybody was (FoeTrail).
var trails: bool = false
var swat: Swat = Swat.new()
## Words for those on this map (NetProtocol.Note; its tile, Walls.NO_CELL: none; a number of its own): Main says them, a session's host tells its
## members (SessionHost.tell).
signal told(note: int, cell: Vector2i, n: int)
## The dungeon's ambush rooms (WorldRules.setup_arena; null: none).
var ambush: Ambush = null
## The second dungeon's roaming pack (as ambush; null: none).
var roamers: Roamers = null
## The first dungeon's chapel (WorldRules.setup_arena; a guest's: only its priest at prayer, NetCombat; null: none).
var chapel: Chapel = null
## The first dungeon's elite of the day (WorldRules.setup_arena; null: none).
var mark: DayMark = null
## The second dungeon's sealed tomb (as ambush; null: none).
var tomb: Tomb = null
## The second dungeon's breath (as ambush; null: none).
var breath: Breath = null
## The third dungeon's lava (the same).
var spill: LavaSpill = null
## The surface's procession (as chapel; null: none).
var procession: Procession = null
## The surface's (as procession): who puts out the lamps of the pilgrims' road.
var snuffer: Snuffer = null
## The ways back of those drawn off their march, by the tile they go to (WayMap).
## The last one of a fight, who runs for help (the first dungeon; null: none do).
var runner: Runner = null
## The first dungeon's (WorldRules.setup_arena): who carries a load there once a day; he comes only where a day is given him (Hauler.give).
var hauler: Hauler = null
## The second dungeon's (as ambush): the quiet thing of the day.
var find: DayFind = null
## What is new in the first dungeon comes one after the other on a world's first visit there (FirstVisit; null: elsewhere).
var first_visit: FirstVisit = null
## The surface's (as procession): who keep its small shrines.
var watch: ShrineWatch = null
## The first dungeon's loose roof (null: none; a guest's mirror has it too, told by the host).
var roof: LooseRoof = null
var _way_maps: Dictionary[Vector2i, WayMap] = {}
## Named elites (Config.HERETIC_TRICKS): half the elites have the other trick, and all show its name near (Main).
var tricks_on: bool = false
## Whether the lamps of the pilgrims' road keep enemies from coming up (kept_quiet): Main's alone, as a session shows nothing of that road yet.
var road_on: bool = false
## ● R124 (MixedDay): whether the second dungeon has its days with a heretics' kind among the corrupted (Main, SessionHost), and the kind a bot or a test has there
## whatever the day (&"": the day's).
var mixed_on: bool = false
var mixed_as: StringName = &""
## DayPair: whether two of the first dungeon's five are the most of them each day (Main, SessionHost), the pair a test or a bot has there whatever the day, whose
## day it was when somebody was last down there, and who came up by himself since (DayPair.turn).
var pairs_on: bool = false
var pair_as: StringName = &""
var pair_day: int = 0
var rolled: Dictionary[int, bool] = {}
## PROVISIONAL (by eye): the ring under one about to be raised, and where a root comes up (px).
const TRICK_MARK_PX: float = 12.0
## The shrine (dungeon): its footprint while it stands, hit points, display flash.
var shrine_hp: int = 0
var shrine_flash: int = 0
## View only: whose its last blow was (node instance id) and how he struck, as HereticSim's hurt_by and hurt_how. A guest's machine works it out.
var shrine_by: int = 0
var shrine_how: HereticSim.Struck = HereticSim.Struck.AFAR
## Tiles the spawner may put a heretic on (Config "M4a" spawning rows). In a dungeon whose terrain changed (_sync_dungeon_terrain) they are worked
## out when they are read next: a walk of the whole map, and digging changed it with every rock that broke. Always sorted: a tile is looked up by
## halves (spawn_pack, add_spawn_cells_near, drop_spawn_cells_near).
var spawn_cells: Array[Vector2i] = []:
	get:
		if _spawn_cells_due:
			_spawn_cells_due = false
			spawn_cells = dungeon_spawn_cells(data)
		return spawn_cells
	set(v):
		_spawn_cells_due = false
		spawn_cells = v
var _spawn_cells_due: bool = false
## The grounds walked for the spawn tries (_ground_of), and what blocked the ways then.
var _grounds: Array[Dictionary] = []
var _grounds_ways: int = 0
var _ground_due: bool = false  ## somebody came in the last tick
var grounds_walked: int = 0  ## how often, for the tests
## How many ticks before a spawn try they are read for it: its own walk (_leads_away) has the try's tick.
const SPAWN_CELLS_AHEAD_TICKS: int = 5
## Counters for logs and tests.
var stats: Dictionary[String, int] = {}
## Quality 12-11, for the views only (no rule reads them): true while burning ground's or a corruption pool's own pulse hurts the players in
## it (_step_kind_fx; Player.take_hit calls Feel.player_hp before it returns, which shows a pulse at the feet and a blow over the body), and
## the physics frame an arena last stepped burning ground or a pool (a session client's arenas are mirrors that never do: Feel goes by the feet
## there). Static: the views have no arena at hand.
static var pulsing: bool = false
static var ground_frame: int = -1000000
## R79: ticks stepped, and player id -> the one from which a pool may pulse on it again (_burn: pools over each other go as one).
var _pool_clock: int = 0
var _pool_next: Dictionary[int, int] = {}
## Spawning on / off (tests; the offline game keeps it on).
var spawning: bool = true
## R81 (_altar_regen): per player (node instance id) its HP at the last step and the ticks left before the light heals it.
var _regen_hp: Dictionary[int, int] = {}
## R81: the light heals at all (--test-no-regen: off, for tests that count HP in the light).
var regen_on: bool = true
var _regen_wait: Dictionary[int, int] = {}
## Per player: whether it was in a shelter when last looked, and the ticks until the next look (_rests).
var _rest_in: Dictionary[int, bool] = {}
var _rest_left: Dictionary[int, int] = {}
## M4b: the host tick (the session sets it), recording on, the records since the session last took them,
## and how many heretics started an attack in the last step (the host sends that map's batch at once; 2-4a: or ended a charge).
var now: int = 0
var logging: bool = false
var shot_events: Array[NetProtocol.ShotEvent] = []
var hits: Array[Hit] = []
var attacks_started: int = 0
## M4-fix: stepped on the last tick (someone on the map); idle_tick() empties it once when that ends.
var occupied: bool = false
## M4-fix: the standing shrine's footprint, found once (WorldData.footprints scans the whole map) and kept
## while its tiles are still the shrine (checked per call, six tiles); `_shrine_data` = the data it is for.
var _shrine: Rect2i = Rect2i()
var _shrine_data: WorldData = null
## M5b: the altar rect and the corrupted tile count the light rule and the spawn tiles were last worked out for
## (sync_world).
var _synced_altar: Rect2i = Rect2i()
var _synced_corruption: int = 0
## M12a: the altar tier they were last worked out for (WorldProgress).
var _synced_tier: int = 0
## M13 review: the dungeon's walls and placeables the dungeon's spawn tiles were last worked out for (dungeon_terrain_key: mining opens new
## floor and new ways from the arrival). Audit 1211 #36/#60: as terrain_key (the walls as rock or not: a crack's hits change no tile).
var _synced_terrain: int = 0
## Audit 1211 #36/#60: terrain_now()'s memo: the raw key (dungeon_terrain_key, hits and built pieces in it: a few us, read every tick) and the
## terrain key worked out for it (terrain_key: a pass over the map, only when the raw one changed).
var _raw_terrain: int = 0
var _terrain: int = 0
## Audit 1211 #59 (the surface): the corruption layer the spawn tiles are in step with, the terrain (terrain_key) they were built on, and
## whether they are still the full rebuild's (false once spread_added grew them on another terrain: the next change builds them again).
## `resync_in_place` off: every change builds them again, as before (tests compare the two).
var resync_in_place: bool = true
var _synced_layer: PackedByteArray = PackedByteArray()
var _surface_terrain: int = 0
var _surface_exact: bool = false
## Audit 1211: terrain_key's tables, by byte value (built once).
static var _wall_terrain: PackedByteArray = PackedByteArray()
static var _place_terrain: PackedByteArray = PackedByteArray()
## M9a: threat on (the offline game's arenas; off: the M4 nearest rule, a session's host until M9c), and the skills' bursts
## being shown.
var threat_on: bool = false
## A paladin is up on this map (as of its last step): he holds the foes, so the miner's blows draw no more than another's (damage_threat).
var paladin_stands: bool = false
## View only (HereticSim.hurt_how): how the blows of now are struck; whoever strikes with what he holds, or a choice skill, says so and puts it back.
var striking: HereticSim.Struck = HereticSim.Struck.AFAR
var striking_from: Vector2 = Vector2.INF  # HereticSim.hurt_from
var striking_way: Vector2 = Vector2.ZERO  # of a shot: the way it flies (Gulp)
var cast_at: Vector2 = Vector2.INF  # of a choice skill's blow (HereticSim.Struck.CAST): the middle of its circle
## What is cut into the weapon whose basic attack is landing (Talents; NONE: anything else).
var striking_rune: int = Talents.NONE
## The heretics and leaders the last arc or circle met (no creature): what a class's meter fills by.
var foes_met: int = 0
var bursts: Array[Burst] = []
var worked: Dictionary[int, int] = {}  # a station, or who works by hand (BenchWork.place) -> the tick it was last told of
## M9b: the strikes waiting to land and the healing zones.
var strikes: Array[Strike] = []
## The choice skills (slot 3) at work.
var casts: ChoiceCasts = ChoiceCasts.new(self)
var zones: Array[Zone] = []
## M9c (the host fills it each tick): each player's session slot by node instance id (events name players by slot).
var slots: Dictionary[int, int] = {}
## M11a: the surface's creatures (null: none on this map, or none yet in a session).
var herd: Creatures = null
var _no_creatures: Array[CreatureSim] = []
## M12a: the boss fight on this map (null: none; offline the first dungeon's).
var boss: BossFight = null
## 2-3 (on in every arena that is played, offline or 2-4a a host's: WorldRules.setup_arena): the heretic kinds and elites in the spawns
## (Config.HERETIC_MIX), the surface's night by `day` (the surface's clock: twice the heretics, spawns away from the ash zones too, elites)
## and the elites' drops. `kind_seed`: the world seed's part of a spawn's kind and elite roll (setup; no random stream: by day the spawn
## stream stays as it was).
var kinds_on: bool = false
var day: DayClock = null
var kind_seed: int = 0
## 2-3 (with kinds on): the crossbows' bolts in flight (the boss's bolt, BossFight.Bolt: walls and the light stop it, the first player up
## it reaches takes it, a dodging one lets it pass), the firebombs' flasks in the air (Flask, item &"firebomb", owner_id the heretic's
## id: lobbed like a potion, Arena.flask_points) and the burning ground they left. Gone when the map empties. Their ids count apart from
## the heretics' (`_fx_id`: a heretic's id rolls its kind).
var bolts: Array[BossFight.Bolt] = []
var bombs: Array[Flask] = []
var fires: Array[Fire] = []
## R75 (● §9, the second dungeon): the roots' spits in flight (stepped like the bolts) and the corruption pools the bloated left (WorldData.pools
## says where they are to the purification, _sync_pools).
var spits: Array[BossFight.Bolt] = []
var pools: Array[Fire] = []
var _fx_id: int = 1
## 2-3: an elite's kill's drops (Config.HERETIC_ELITE_DROPS) waiting for the next step's edits (a kill comes from a player's blow too,
## outside step()) or for the caller that leaves the map idle (take_drops_due).
var drops_due: Array[EditLog.WorldEdit] = []
## The rock a foe has struck (Config.FOES_BREAK_ROCK): from where (px), and the ticks until it comes down.
var _cracked: Dictionary[Vector2i, Vector3i] = {}
## 2-3: the dungeon's spawn tiles far enough in for an elite (DungeonSet.elite_from) and the terrain they were worked out on.
var _deep_cells: Dictionary[Vector2i, bool] = {}
var _deep_terrain: int = 0
var _deep_done: bool = false
## 2-3 (the surface's arena, offline and 2-4a a host's: WorldRules.setup_arena; null: none, its shrines stand inert): the corruption spread
## (world/corruption_spread.gd). Its small heretic shrines take blows like the dungeon's shrine (a swing's arc, a melee
## weapon skill's arc, a shot stops on one) and break into WorldData.PLACEABLE_ASH_SHRINE_BROKEN (damage_ash_shrine's edits).
var spread: CorruptionSpread = null


## M4b: a client's arena for drawing (CombatView): the map's data and the shrine, never stepped; the
## session fills its heretics, shots and shrine HP from what the host sends.
static func mirror(p_data: WorldData) -> Arena:
	var a: Arena = Arena.new()
	a.data = p_data
	a.map_id = p_data.map_id
	a.safe = SafeZone.for_world(p_data)
	a.spawning = false
	a.casts.mirror = true
	a.shrine_hp = Config.SHRINE_HP if a.shrine_rect().has_area() else 0
	return a


## For `p_data` (its map id says which spawn rule). `world_seed` makes the spawns repeatable.
func setup(p_data: WorldData, world_seed: int) -> void:
	data = p_data
	map_id = data.map_id
	safe = SafeZone.for_world(data)
	rng.seed = hash([world_seed, map_id, 0xC0BA7])
	kind_seed = hash([world_seed, map_id, Config.HERETIC_KIND_SALT])
	heretics.clear()
	shots.clear()
	flasks.clear()
	splashes.clear()
	bursts.clear()
	strikes.clear()
	casts.clear()
	zones.clear()
	bolts.clear()  # 2-3
	bombs.clear()
	fires.clear()
	spits.clear()  # R75
	pools.clear()
	_sync_pools()
	next_id = 1
	spawn_timer = 0
	_pack_tries = 0
	elite_rest = 0
	grounds_walked = 0
	occupied = false
	stats.clear()
	_shrine_data = null
	shrine_hp = Config.SHRINE_HP if shrine_rect().has_area() else 0
	shrine_flash = 0
	spawn_cells = surface_spawn_cells(data, safe) if map_id == Config.MAP_SURFACE else dungeon_spawn_cells(data)
	_synced_altar = data.altar_rect
	_synced_corruption = Purify.corrupted_count(data)
	_synced_tier = WorldProgress.tier_of(data)
	_raw_terrain = dungeon_terrain_key(data)
	_terrain = terrain_key(data)
	_synced_terrain = _terrain if map_id != Config.MAP_SURFACE else 0
	_deep_done = false
	_synced_layer = data.layers[WorldData.Layer.CORRUPTION].duplicate()
	_surface_terrain = _terrain
	_surface_exact = map_id == Config.MAP_SURFACE


## M5b: the world the arena reads changed where it caches: the altar moved (picked up: no light; put down: a new light)
## or corruption was purified. Then the light rule (`safe`) and, on the surface, the spawn tiles around the zones are
## worked out again from the data (the dungeon's spawn tiles do not depend on either). Called first thing every step()
## (cheap when nothing changed: the altar rect and a count of the corruption layer) and by whoever applied such edits.
## Heretics keep their homes; none can be inside a new light (AltarMove.place_refusal). Returns whether it changed.
## M12b: a raise of the altar's tier is the one way a light can come to lie on a heretic: those it reached walk out of it (lit_out,
## Config.HERETIC_WALKS_OUT_OF_RAISED_LIGHT).
## M7-fix: building does not come in here. The spawn tiles are worked out on the map's own terrain (terrain_blocked: what
## players build or place is left out) and spawn_ok() checks the live world when a heretic is put down, so a wall, a door
## or a station never switches a map's spawning off (M7b walked the dungeon from its arrival through closed doors: a door
## ring around the arrival room left no spawn tile) and the tiles are never stale (M7b noticed building by counts).
func sync_world() -> bool:
	if data == null:
		return false
	_sync_dungeon_terrain()
	var corrupted: int = Purify.corrupted_count(data)
	var tier: int = WorldProgress.tier_of(data)
	if data.altar_rect == _synced_altar and corrupted == _synced_corruption and tier == _synced_tier:
		return false
	# Audit 1211 #59: only the corruption changed (a purification, holy water, a spread tick spread_added missed) on the terrain the surface's
	# spawn tiles were built on: they follow it in place (_resync_corruption) instead of the full rebuild over every corrupted tile.
	var in_place: bool = resync_in_place and map_id == Config.MAP_SURFACE and data.altar_rect == _synced_altar and tier == _synced_tier \
		and _surface_exact and _synced_layer.size() == data.layers[WorldData.Layer.CORRUPTION].size() and terrain_now() == _surface_terrain
	_synced_altar = data.altar_rect
	_synced_corruption = corrupted
	if in_place:
		_resync_corruption()
		count("spawn_cells_resynced")
		count("world_synced")
		return true
	var raised: bool = tier > _synced_tier
	_synced_tier = tier  # M12a: the altar went up a tier: a wider light, fewer spawn tiles
	safe = SafeZone.for_world(data)
	if map_id == Config.MAP_SURFACE:
		spawn_cells = surface_spawn_cells(data, safe)
		_synced_layer = data.layers[WorldData.Layer.CORRUPTION].duplicate()  # audit #59
		_surface_terrain = terrain_now()
		_surface_exact = true
		count("spawn_cells_built")
	if raised and Config.HERETIC_WALKS_OUT_OF_RAISED_LIGHT and not Config.HERETIC_ENTERS_LIGHT:
		# M12b: the wider light may reach heretics where they stand (no rule kept them that far out): they walk out of it.
		for h: HereticSim in heretics:
			if h.alive() and not Combat.box_outside_light(data, safe, h.pos):
				h.lit_out = true
				count("lit_out")
	count("world_synced")
	return true


## 2-3: the spread just took `cells` (Main.step_spread, SessionHost._step_spread; its edits applied). When the arena was in step with the
## world before them (the same altar and tier, and the corruption then = now less these tiles: nothing purified meanwhile), the spawn tiles
## near them go into spawn_cells in order, the list surface_spawn_cells would build again (corruption only grew), without that full rebuild (it
## reads every corrupted tile: about 17 ms at 2,000 of them, every spread tick). Otherwise nothing: sync_world rebuilds at the next step.
func spread_added(cells: Array[Vector2i]) -> void:
	if map_id != Config.MAP_SURFACE or data == null or cells.is_empty():
		return
	var corrupted: int = Purify.corrupted_count(data)
	if data.altar_rect != _synced_altar or WorldProgress.tier_of(data) != _synced_tier or corrupted != _synced_corruption + cells.size():
		return
	_synced_corruption = corrupted
	add_spawn_cells_near(data, safe, cells, spawn_cells)
	count("spawn_cells_added")
	# Audit 1211 #59: the corruption these tiles are in step with; grown on another terrain than they were built on, they are no longer the
	# full rebuild's (as before, the next change builds them again).
	var layer: PackedByteArray = data.layers[WorldData.Layer.CORRUPTION]
	if _synced_layer.size() != layer.size():
		_surface_exact = false
		return
	for c: Vector2i in cells:
		var i: int = data.index_of(c)
		_synced_layer[i] = layer[i]
	if terrain_now() != _surface_terrain:
		_surface_exact = false


## Audit 1211 #59: the surface's spawn tiles follow the corruption as it is now from the layer they were in step with: the tiles near those
## purified that no corrupted tile is near any more go (drop_spawn_cells_near), those near new ones come (add_spawn_cells_near). The terrain
## and the light are as they were built on (the caller checked), so the list is the one surface_spawn_cells would build.
func _resync_corruption() -> void:
	var now: PackedByteArray = data.layers[WorldData.Layer.CORRUPTION]
	var gone: Array[Vector2i] = []
	var came: Array[Vector2i] = []
	for i: int in changed_indexes(_synced_layer, now):
		var c: Vector2i = Vector2i(i % data.size.x, i / data.size.x)
		if now[i] == 0:
			gone.append(c)
		elif _synced_layer[i] == 0:
			came.append(c)
	_synced_layer = now.duplicate()
	drop_spawn_cells_near(data, gone, spawn_cells)
	add_spawn_cells_near(data, safe, came, spawn_cells)


## Audit 1211 #59: the indexes where `a` and `b` (the same size) differ: blocks compared whole (natively), bytes only in a block that differs.
static func changed_indexes(a: PackedByteArray, b: PackedByteArray) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var n: int = b.size()
	var i: int = 0
	while i < n:
		var j: int = mini(i + 256, n)
		if a.slice(i, j) != b.slice(i, j):
			var k: int = i
			while k < j:
				var m: int = mini(k + 16, j)
				if a.slice(k, m) != b.slice(k, m):
					for x: int in range(k, m):
						if a[x] != b[x]:
							out.append(x)
				k = m
		i = j
	return out


## Audit 1211 #59: the mirror of add_spawn_cells_near: corrupted tiles `cells` were purified, so the tiles of the sorted list `from` within
## Config.HERETIC_SPAWN_ASH_REACH_TILES of them that no corrupted tile is near any more (surface_spawn_cells would not take them) go.
static func drop_spawn_cells_near(p_data: WorldData, cells: Array[Vector2i], from: Array[Vector2i]) -> void:
	var reach: int = Config.HERETIC_SPAWN_ASH_REACH_TILES
	var seen: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in cells:
		for y: int in range(c.y - reach, c.y + reach + 1):
			for x: int in range(c.x - reach, c.x + reach + 1):
				var t: Vector2i = Vector2i(x, y)
				if seen.has(t):
					continue
				seen[t] = true
				var at: int = from.bsearch(t)
				if at < from.size() and from[at] == t and not corrupted_within(p_data, t, reach):
					from.remove_at(at)


## Audit 1211 #59: whether a corrupted tile lies within `reach` tiles of tile `t` (the square surface_spawn_cells marks around each).
static func corrupted_within(p_data: WorldData, t: Vector2i, reach: int) -> bool:
	for y: int in range(t.y - reach, t.y + reach + 1):
		for x: int in range(t.x - reach, t.x + reach + 1):
			if p_data.get_value(WorldData.Layer.CORRUPTION, Vector2i(x, y)) != 0:
				return true
	return false


## The tiles surface_spawn_cells takes because of corrupted tiles `cells` (within Config.HERETIC_SPAWN_ASH_REACH_TILES), put into the
## sorted list `into` where they are not yet.
static func add_spawn_cells_near(p_data: WorldData, p_safe: SafeZone, cells: Array[Vector2i], into: Array[Vector2i]) -> void:
	var reach: int = Config.HERETIC_SPAWN_ASH_REACH_TILES
	for c: Vector2i in cells:
		for y: int in range(c.y - reach, c.y + reach + 1):
			for x: int in range(c.x - reach, c.x + reach + 1):
				var t: Vector2i = Vector2i(x, y)
				if not p_data.in_bounds(t):
					continue
				var at: int = into.bsearch(t)
				if at < into.size() and into[at] == t:
					continue
				var feet: Vector2 = spawn_feet(t)
				if terrain_can_stand(p_data, feet) and Combat.box_outside_light(p_data, p_safe, feet):
					into.insert(at, t)


## M13 review: the dungeon's spawn tiles follow its terrain as mining leaves it (dungeon_spawn_cells reads the generator's walls and the walk
## from the arrival): worked out again whenever its terrain changed (terrain_now). Before, they stayed as at setup: a mined dungeon spawned from
## stale tiles (new floor never, and tiles a new tunnel brought near the arrival still), and a world opened from its file (which works them out
## on the mined map) spawned elsewhere than the one that never stopped. Audit 1211 #36/#60: no longer on every change of the WALL byte (every
## landed pickaxe swing writes its hits there, a built wall or a door is there too: a walk of the whole dungeon each time, 5-8 ms).
func _sync_dungeon_terrain() -> void:
	if map_id == Config.MAP_SURFACE:
		return
	var key: int = terrain_now()
	if key == _synced_terrain:
		return
	_synced_terrain = key
	_spawn_cells_due = true
	count("terrain_synced")


## M13 review: the walls and the placeables as they are, as one number (raw: a crack's hits, a built wall and a door change it too).
static func dungeon_terrain_key(d: WorldData) -> int:
	return hash([d.layers[WorldData.Layer.WALL], d.layers[WorldData.Layer.PLACEABLE]])


## Audit 1211 #36/#60/#59: what the spawn tiles and the deep tiles read of the map (terrain_blocked, DungeonGen.exit_rect), as one number:
## each wall as rock or bedrock or not (Walls.is_natural; the hits taken, built walls and doors left out) and each placeable where it is
## terrain (it blocks and no player put it down: a station or a chest left out; a torch too unless Config.TORCH_LIGHT_IS_SAFE).
static func terrain_key(d: WorldData) -> int:
	if _wall_terrain.is_empty():
		for v: int in 256:
			var k: int = v & Walls.KIND_MASK
			_wall_terrain.append(1 if k == Walls.KIND_ROCK or k == Walls.KIND_BEDROCK else 0)
			var terrain: bool = WorldData.placeable_blocks(v) and not PLAYER_PLACED.has(v)
			_place_terrain.append(v if terrain or (v == WorldData.PLACEABLE_TORCH and Config.TORCH_LIGHT_IS_SAFE) else 0)  # in_safe_light
	var wall_of: PackedByteArray = _wall_terrain
	var place_of: PackedByteArray = _place_terrain
	var walls: PackedByteArray = d.layers[WorldData.Layer.WALL].duplicate()
	var places: PackedByteArray = d.layers[WorldData.Layer.PLACEABLE].duplicate()
	for i: int in walls.size():
		walls[i] = wall_of[walls[i]]
		places[i] = place_of[places[i]]
	return hash([walls, places])


## Audit 1211 #36/#60: terrain_key of the map as it is now, worked out only when the raw key (read every tick) changed.
func terrain_now() -> int:
	var raw: int = dungeon_terrain_key(data)
	if raw != _raw_terrain:
		_raw_terrain = raw
		_terrain = terrain_key(data)
	return _terrain


## Counter `key` (0 when it never counted).
func stat(key: String) -> int:
	var v: int = stats.get(key, 0)
	return v


func count(key: String, n: int = 1) -> void:
	var v: int = stats.get(key, 0)
	stats[key] = v + n


## The standing shrine's footprint (empty when there is none or it is broken). M4-fix: cached (it was a
## whole-map scan on every call, twice per shot step); the cache holds while its tiles are still the
## shrine, and once the shrine is gone it stays gone (no rule puts one back on the same data).
func shrine_rect() -> Rect2i:
	if _shrine_data != data:
		_shrine_data = data
		_shrine = DungeonGen.shrine_rect(data) if data != null else Rect2i()
	elif _shrine.has_area() and not _shrine_intact():
		_shrine = DungeonGen.shrine_rect(data)  # a partly broken one (edits arrive one tile at a time) or none
	return _shrine


func _shrine_intact() -> bool:
	for y: int in range(_shrine.position.y, _shrine.end.y):
		for x: int in range(_shrine.position.x, _shrine.end.x):
			if data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) != WorldData.PLACEABLE_SHRINE:
				return false
	return true


## Edge wait in ticks (Config.HERETIC_LIGHT_EDGE_WAIT_SEC).
static func edge_wait_ticks() -> int:
	return roundi(Config.HERETIC_LIGHT_EDGE_WAIT_SEC * Config.NET_TICK_RATE)


## R83 (the human picked the 12-11 report's "새벽에 이단 물러남": the night's extra heretics and elites stayed all day): by day on the surface,
## while more than the day's cap are up, those with no target that nobody's picture may show (_pictures) leave (are removed), the elites first,
## then the farthest, down to the cap; the night's hounds (R116) all of them. The hounds, and as many of the others as are too many still, walk
## out of the pictures by themselves (_walk_off). Arena.step runs it once a spawn interval.
## Returns how many left.
func leave_by_day(players: Array[Player]) -> int:
	if map_id != Config.MAP_SURFACE or day == null or night_now() or players.is_empty():
		return 0
	var over: int = alive_heretics() - cap()
	var ids: Array[int] = []
	var away: Array[Array] = []  # [rank, id]: the elites first, then the farthest
	var seen: Array[Array] = []  # the same of those in a picture, who is on his way already before all
	var hounds: int = 0  # on their way, still in one
	var shown: Array[Rect2] = _pictures(players)
	for h: HereticSim in heretics:
		if not h.alive() or h.has_target or h.keeper or h.state not in [HereticSim.State.IDLE, HereticSim.State.RETURN]:
			continue
		var in_sight: bool = _in_picture(h.pos, shown)
		if h.kind == HereticSim.HOUND:
			if in_sight:
				hounds += 1
			else:
				ids.append(h.id)
			continue
		var near: float = INF
		for p: Player in players:
			near = minf(near, p.sim_position.distance_to(h.pos))
		var rank: float = near + (100000.0 if h.elite else 0.0)
		if in_sight:
			seen.append([rank + (1000000.0 if h.sent_off else 0.0), h.id])
		else:
			away.append([rank, h.id])
	away.sort_custom(_ranked_first)
	seen.sort_custom(_ranked_first)
	for row: Array in away.slice(0, maxi(over - ids.size(), 0)):
		var id: int = row[1]
		ids.append(id)
	var gone: int = remove_heretics(ids)
	if gone > 0:
		count("left_by_day", gone)
	var sent: Array = seen.slice(0, maxi(over - gone - hounds, 0)).map(func(row: Array) -> int: return row[1])
	for h: HereticSim in heretics:
		_send_off(h, sent.has(h.id))
	return gone


## `h` is one of too many by day, or no more (another left): then it turns back.
static func _send_off(h: HereticSim, on: bool) -> void:
	if h.sent_off and not on and h.going_off:
		_no_way_off(h)
	h.sent_off = on


static func _no_way_off(h: HereticSim) -> void:
	h.going_off = false
	h.way_off = null
	h.march.clear()


## Whether the day sends `h` off: a hound the night left (● R116 "밤의 지상"), or one of too many (leave_by_day's other conditions).
func _day_sends_off(h: HereticSim) -> bool:
	return (h.kind == HereticSim.HOUND or h.sent_off) and map_id == Config.MAP_SURFACE and day != null and not night_now()


## Whether `h`, one of too many that is after nobody, leaves `p` be: it goes for nobody anew but who strikes, poisons or taunts it. (A hound of the
## night goes for whom it sees.)
func _goes_in_peace(h: HereticSim, p: Player) -> bool:
	return h.sent_off and not h.has_target and _day_sends_off(h) and not (h.alert_ticks > 0 and h.alert_by == p.get_instance_id()) and not h.taunted()


## One tick of one the day sends off that is after nobody: on the shortest way to where nobody's picture may show it, never through the light (nor, as
## the lands are, through the village from without); the search for it takes some ticks, and one looks at a time (many people may see the whole map: each
## would look over all of it). A hound goes for whoever comes in its sight, any for who strikes it (_goes_in_peace), and after that it goes again.
func _walk_off(h: HereticSim, players: Array[Player]) -> void:
	_set_state(h, HereticSim.State.IDLE)
	if not h.going_off:
		h.march.clear()  # wherever the night sent it
	h.going_off = true
	if h.march.is_empty() and h.way_off == null and (h.clock + h.id) % (HOUND_OFF_SHUT_TICKS if h.shut_in else HOUND_OFF_LOOK_TICKS) == 0 \
			and not heretics.any(func(o: HereticSim) -> bool: return o.way_off != null):
		var shown: Array[Rect2] = _pictures(players, Config.TILE)  # as they are now: the search goes on over some ticks
		var clear_of_all: Callable = func(feet: Vector2) -> bool: return not _in_picture(feet, shown)
		if clear_of_all.call(h.pos):
			return
		var light: SafeZone = safe  # what it asks holds neither the arena nor a player: they may be gone before it is done
		var land: WorldData = data
		h.way_off = Movement.Search.new(h.pos, clear_of_all, HOUND_OFF_SEEK_TILES, func(feet: Vector2) -> bool:
			# a little nearer the light than the tile's middle: between two middles outside it the way cuts its rim
			return light == null or Combat.box_outside_light(land, light, feet.move_toward(light.center, 2.0)), true)
	if h.way_off != null and h.way_off.grow(data, HOUND_OFF_STEP_TILES):
		h.march = h.way_off.way
		h.way_off = null
		h.shut_in = h.march.is_empty()
	if not h.march.is_empty():
		_march(h)


## What the picture of each of `players` may show of this map (PlayerCamera.widest) and `more` px round it.
func _pictures(players: Array[Player], more: float = 0.0) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var deep: float = MapCam.of(data).told()
	for p: Player in players:
		out.append(PlayerCamera.widest(p.sim_position, Rect2(Vector2.ZERO, data.size * Config.TILE), deep).grow(more))
	return out


static func _in_picture(at: Vector2, shown: Array[Rect2]) -> bool:
	return shown.any(func(box: Rect2) -> bool: return box.has_point(at))


static func _ranked_first(a: Array, b: Array) -> bool:
	var x: float = a[0]
	var y: float = b[0]
	return x > y


func alive_heretics() -> int:
	var n: int = 0
	for h: HereticSim in heretics:
		if h.alive() and not (h.praying and chapel != null) and not (mark != null and h == mark.foe) and not h.laden and not h.keeper:
			n += 1  # those at prayer in their room, the elite of the day, who carries the load and who keep a shrine leave the rest of the dungeon as it was
	return n


## The enemies' light rule at a point (combat/combat.gd).
func in_light(pos: Vector2) -> bool:
	return Combat.in_safe_light(data, safe, pos)


# --- one tick ------------------------------------------------------------------------------------

## One tick after `players` (the players on this map, in a fixed order) have stepped. Returns the world
## edits it made (the caller applies them before anything else reads the world).
func step(players: Array[Player]) -> Array[EditLog.WorldEdit]:
	var edits: Array[EditLog.WorldEdit] = drops_due  # 2-3: the elites killed since the last step (audit #19: fitted to the cap at the end)
	drops_due = []
	var due: int = edits.size()
	sync_world()  # M5b: the altar moved or corruption was purified since the last step
	attacks_started = 0
	if spawning and map_id != Config.MAP_SURFACE and not players.is_empty():
		# the two walks over the map its first spawn try needs (some 5 ms each in a wide dungeon): as somebody comes in, one a tick, not seconds
		# later in the middle of it
		if not occupied:
			_ground_due = true
			if kinds_on:
				deep_cells()
		elif _ground_due:
			_ground_due = false
			_leads_away(Walls.NO_CELL, players, [] as Array[Dictionary])
	occupied = not players.is_empty()
	people = maxi(players.size(), 1)
	paladin_stands = players.any(func(p: Player) -> bool: return p.class_id() == "paladin" and p.vitals.alive())
	if shrine_flash > 0:
		shrine_flash -= 1
	_revive(players)
	for h: HereticSim in heretics:
		_step_heretic(h, players)
	if boss != null:
		edits.append_array(boss.step(players))  # M12a: after the heretics, on its own stream
	for s: Shot in shots:
		striking = HereticSim.Struck.AFAR_SKILL if Skills.ALL.has(s.item) else HereticSim.Struck.AFAR
		striking_rune = s.rune
		striking_way = s.dir
		edits.append_array(_step_shot(s, players))
		striking_way = Vector2.ZERO
		striking_rune = Talents.NONE
		striking = HereticSim.Struck.AFAR
	var flying: Array[Shot] = []
	for s: Shot in shots:
		if not s.done:
			flying.append(s)
	shots = flying
	# M6a: splashes age (display), thrown potions fly and splash.
	var showing: Array[Splash] = []
	for sp: Splash in splashes:
		sp.age += 1
		if sp.age < Config.SPLASH_SHOW_TICKS:
			showing.append(sp)
	splashes = showing
	for f: Flask in flasks:
		_step_flask(f, players)
	var in_air: Array[Flask] = []
	for f: Flask in flasks:
		if not f.done:
			in_air.append(f)
	flasks = in_air
	_age_bursts(players)  # M9a
	_step_strikes()  # M9b
	if roof != null:
		roof.step(self, players)
	casts.step(players)
	for p: Player in players:
		if p.talents != null:
			p.talents.step()
			p.talents.dashes(self, p)
	_step_zones(players)
	if breath != null and spawning and not players.is_empty():
		breath.step(self, players)  # before the ground's tick, as whatever else leaves a pool
	if spill != null and spawning and not players.is_empty():
		spill.step(self, players)
	_step_kind_fx(players)  # 2-3: the bolts, the firebombs' flasks, the burning ground
	swat.step()  # after the bolts, and with none in the air as well: a swing is over in its time
	if boss != null:
		# killed after its own step (a shot, a strike): the relics on the ground lie down this tick, so the world written at the kill
		# (Main._tick_progress_saves) holds them with the flag
		edits.append_array(boss.take_edits())
	var staying: Array[HereticSim] = []
	for h: HereticSim in heretics:
		if not h.finished():
			staying.append(h)
	heretics = staying
	if not _way_maps.is_empty():
		_grow_way_maps()
	if spawning and not players.is_empty():
		elite_rest = maxi(elite_rest - 1, 0)
		if first_visit != null:
			first_visit.step(self, players)
		if ambush != null:
			ambush.step(self, players)
		if roamers != null:
			roamers.step(self, players)
		if mark != null:
			mark.step(self, players)
		if watch != null:
			watch.step(self, players)
		if procession != null:
			edits.append_array(procession.step(self, players))
			if procession.priest != null:
				procession.priest.prayer = maxi(procession.prayed, 1) if procession.priest.praying else 0
		if snuffer != null:
			edits.append_array(snuffer.step(self, players))
			if snuffer.him != null:
				snuffer.him.prayer = snuffer.stood
		if runner != null:
			runner.step(self)
		if hauler != null:
			hauler.step(self, players)
		if find != null:
			edits.append_array(find.step(self, players))
	if chapel != null and not players.is_empty() and (spawning or chapel.gathered()):
		chapel.step(self, players)
		if chapel.priest != null:
			chapel.priest.prayer = chapel.prayed if chapel.fill() > 0.0 else 0
	if tomb != null and not players.is_empty():
		edits.append_array(tomb.step(self, players))
	DayPair.turn(self, players)
	if spawning and not players.is_empty() and not (ambush != null and ambush.under_way()) and not (tomb != null and tomb.fought(self, players)):
		spawn_timer += 1
		if _spawn_cells_due and spawn_timer >= spawn_interval() - SPAWN_CELLS_AHEAD_TICKS and alive_heretics() < cap():
			spawns_now()
		elif spawn_timer >= spawn_interval() - SPAWN_CELLS_AHEAD_TICKS + 2 and kinds_on and alive_heretics() < cap():
			deep_cells()  # the elites' roll reads them (nothing to do while the terrain is as it was)
		if spawn_timer >= spawn_interval():
			spawn_timer = 0
			leave_by_day(players)  # R83: the night's extra ones go first
			MixedDay.leave(self, players)
			try_spawn(players)
	if trails:
		_note_trails()
	edits.append_array(_fell_rock())
	_fit_drops_due(edits, due)
	_altar_regen(players)
	_sweep_drops(edits)
	return edits


func _note_trails() -> void:
	for h: HereticSim in heretics:
		if h.trail == null:
			h.trail = FoeTrail.new()
		h.trail.note(h.pos, h.facing)
	for c: CreatureSim in hunted():
		if c.trail == null:
			c.trail = FoeTrail.new()
		c.trail.note(c.pos)


## The places a blow by hand of `p` meets one at `pos` in: there, and for a session's guest where his screen has it still (its `trail`).
func _places(p: Player, pos: Vector2, trail: FoeTrail) -> PackedVector2Array:
	var places: PackedVector2Array = [pos]
	var late: Vector2 = trail.was(pos) if p.sees_late and trail != null else Vector2.INF
	if late != Vector2.INF:
		places.append(late)
	return places


## Whether a blow by hand of `p` along `dir` meets one at `pos` (Combat.melee_hits in one of its _places, the walls looked at for each).
func _blow_meets(p: Player, dir: Vector2, pos: Vector2, trail: FoeTrail, reach: float, arc_deg: float) -> bool:
	for at: Vector2 in _places(p, pos, trail):
		if Combat.melee_hits(data, p.sim_position, dir, at, reach, arc_deg):
			return true
	return false


## R81 (사람이 정함 "제단 빛 안에서 천천히, 싸우는 중에는 멈춤"): every player up with its feet in the altar's light (safe) gets
## Config.ALTAR_REGEN_HP every Config.ALTAR_REGEN_TICKS (Player.heal_hp: never past the maximum), once Config.ALTAR_REGEN_DELAY_TICKS
## passed since it last lost HP (any loss: a hit, poison, a fall). A player down, dead or outside the light starts the wait over.
## Outside the light a closed shelter (_rests) does it too, a point every Config.SHELTER_REGEN_TICKS. What each has eaten works beside it (Meal).
func _altar_regen(players: Array[Player]) -> void:
	if not regen_on:
		return
	Meal.shared(players)
	for p: Player in players:
		var pid: int = p.get_instance_id()
		var hp: int = p.vitals.hp
		var wait: int = _regen_wait.get(pid, Config.ALTAR_REGEN_DELAY_TICKS)
		var lit: bool = safe != null and safe.is_in_safe_zone(p.sim_position)
		var rests: bool = not lit and p.vitals.alive() and _rests(pid, p)
		p.meal.look(p, self)
		var fed: int = p.meal.step(p, rests)
		if fed > 0:
			count("meal_regen", fed)
		if not p.vitals.alive() or hp < _regen_hp.get(pid, hp) or not lit and not rests:
			wait = Config.ALTAR_REGEN_DELAY_TICKS
		elif wait > 0:
			wait -= 1
		elif hp < Config.PLAYER_HP_MAX:
			wait = (Config.ALTAR_REGEN_TICKS if lit else Config.SHELTER_REGEN_TICKS) - 1
			count("altar_regen" if lit else "shelter_regen", p.heal_hp(Config.ALTAR_REGEN_HP))
		_regen_wait[pid] = wait
		_regen_hp[pid] = p.vitals.hp


## Whether player `p` (node instance id `pid`), hurt, is in a closed shelter (Shelter): looked up every Config.SHELTER_LOOK_TICKS.
func _rests(pid: int, p: Player) -> bool:
	if p.vitals.hp >= Config.PLAYER_HP_MAX:
		return false
	var left: int = _rest_left.get(pid, 0)
	if left <= 0:
		left = Config.SHELTER_LOOK_TICKS
		_rest_in[pid] = Shelter.holds(data, Aim.feet_cell(p.sim_position))
	_rest_left[pid] = left - 1
	return _rest_in[pid]


## R81 (사람이 정함 "오래된 것부터 지움"): once `edits` are applied, the map holds no more than Config.DROPS_SWEEP_AT drops: the oldest
## plain ones (WorldItems.oldest_plain_drops: no relic, none in a death bag, none `edits` already remove) go, a drop-remove edit each. The
## last Config.DROPS_LOOSE_KEPT in that order (the newest, and the crystals by a lamp) stay (up to Config.MAX_DROPS in all).
func _sweep_drops(edits: Array[EditLog.WorldEdit]) -> void:
	if data == null:
		return
	var n: int = data.drops.size()
	var taken: Dictionary[int, bool] = {}
	for e: EditLog.WorldEdit in edits:
		if e.kind == EditLog.Kind.DROP_PUT and not data.drops.has(e.drop.id):
			n += 1
		elif e.kind == EditLog.Kind.DROP_REMOVE and data.drops.has(e.drop_id) and not taken.has(e.drop_id):
			n -= 1
			taken[e.drop_id] = true
	if n <= Config.DROPS_SWEEP_AT:
		return
	var plain: Array[int] = WorldItems.oldest_plain_drops(data, n, taken)
	var most: int = maxi(plain.size() - Config.DROPS_LOOSE_KEPT, n - Config.MAX_DROPS)
	for gone: int in plain.slice(0, clampi(n - Config.DROPS_SWEEP_AT, 0, maxi(most, 0))):
		edits.append(EditLog.WorldEdit.drop_remove(gone))
		count("drops_swept")


## 2-4a: the drops of the elites killed since the last step (drops_due), handed over once for the caller to apply: step() starts with them; a
## caller about to leave the arena idle (nobody on its map) takes them itself, or a kill on the tick its last player left would drop nothing.
## Audit 1211 #19: fitted to the cap as they are handed over (_fit_drops_due).
func take_drops_due() -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = drops_due
	drops_due = []
	_fit_drops_due(out, out.size())
	return out


## Audit 1211 #19: the first `due` of `edits` are the elites' drops handed over (drops_due, counted against the map at the kill); other writers
## put theirs down at once meanwhile (a pickaxe's rocks in the same blow, a tree's logs, a creature's), so the map once `edits` are applied must
## still hold no more than Config.MAX_DROPS (the snapshot's cap: a world past it is refused by every save and by a joiner). The other edits go
## first (a boss's relic and the drop it displaced: the boss never comes back); the elites' drops that no longer fit are lost, counted.
func _fit_drops_due(edits: Array[EditLog.WorldEdit], due: int) -> void:
	if due == 0 or data == null:
		return
	var n: int = data.drops.size()
	for i: int in range(due, edits.size()):
		if edits[i].kind == EditLog.Kind.DROP_PUT:
			n += 1
		elif edits[i].kind == EditLog.Kind.DROP_REMOVE:
			n -= 1
	var room: int = clampi(Config.MAX_DROPS - n, 0, due)
	if room == due:
		return
	count("drops_lost", due - room)
	for i: int in due - room:
		edits.remove_at(room)


## M4-fix: a tick this arena is not stepped (nobody on its map). The first one after it was stepped
## empties it (on_emptied); later ones do nothing (the map waits as before).
func idle_tick() -> void:
	if occupied:
		occupied = false
		on_emptied()


## M4-fix (PROVISIONAL README "M4-fix 빈 지도"): the map's last player left. Attacks under way stop
## without their knife (the attack cooldown follows, as after a swing), staggers end, every heretic forgets
## its target and its watch at the light's edge, flashes end, the shots in the air are gone (no stop event:
## nobody is there to see one), the spawn timer starts over (the first try one interval after someone
## arrives, Config.HERETIC_SPAWN_INTERVAL_TICKS) and nothing counts as a fresh attack. Dead heretics lie on
## (their corpse time runs when the map is stepped again).
func on_emptied() -> void:
	_way_maps.clear()
	_cracked.clear()
	if ambush != null:
		ambush.emptied()
	if roamers != null:
		roamers.emptied()
	if hauler != null:
		hauler.emptied(self)
	if first_visit != null:
		first_visit.emptied()
	if watch != null:
		watch.emptied()
	if tomb != null:
		tomb.emptied()
	if roof != null:
		roof.emptied()
	for h: HereticSim in heretics:
		h.flash_ticks = 0
		h.walking = false
		h.burst_in = 0  # R75: nobody is there for a swelling body to reach
		h.lunged = false
		if not h.alive():
			continue
		if h.state == HereticSim.State.ATTACK:
			h.cooldown = h.cooldown_ticks()
			count("attacks_cancelled")
		h.has_target = false
		h.target_id = 0
		h.watch_ticks = 0
		_forget_threat(h)  # M9a
		h.end_skill_effects()  # M9b: a stun or slow ends like a stagger
		if h.state != HereticSim.State.RETURN:
			h.state = HereticSim.State.IDLE
			h.state_ticks = 0
	for s: Shot in shots:
		s.done = true
		s.stopped_by = "emptied"
	shots.clear()
	shot_events.clear()
	for f: Flask in flasks:
		f.done = true
		f.stopped_by = "emptied"
	flasks.clear()
	splashes.clear()
	bursts.clear()
	strikes.clear()  # M9b: nobody is there to see them land
	casts.clear()
	zones.clear()
	bolts.clear()  # 2-3: nobody is there for them to reach
	bombs.clear()
	fires.clear()
	spits.clear()  # R75
	pools.clear()
	_sync_pools()
	spawn_timer = 0
	attacks_started = 0
	shrine_flash = 0
	if boss != null:
		boss.on_emptied()  # M12a: an awake fight resets (nobody is left in its room)
	count("emptied")


# --- revive --------------------------------------------------------------------------------------

## A downed player's revive (● gameplay-design §2.6 flow; Config REVIVE_*): while anyone up within
## Config.REVIVE_REACH_PX holds F (not acting, dashing or staggered) the progress adds a tick; it is done
## after the fastest such reviver's time: a cleric at once, anyone else Config.REVIVE_TICKS (M4-fix: the
## fastest, not the first in the players' order, so a cleric holding F is instant whoever else holds F
## too). Nobody holding: the progress resets.
func _revive(players: Array[Player]) -> void:
	for p: Player in players:
		p.reviving = false
	for p: Player in players:
		if p.vitals.life != Vitals.Life.DOWN:
			continue
		var reviver: Player = reviver_for(p, players)
		if reviver == null:
			p.vitals.revive_ticks = 0
			continue
		reviver.reviving = true  # Player.hands_busy
		p.vitals.revive_ticks += 1
		if p.vitals.revive_ticks >= revive_needed(reviver):
			p.revive_now()
			count("revived")


static func revive_needed(reviver: Player) -> int:
	return Config.REVIVE_TICKS_CLERIC if reviver.class_id() == "cleric" else Config.REVIVE_TICKS


## The fastest reviver of downed player `p` (least revive_needed; the first in `players` among equals), or
## null when nobody revives it now. CombatView's revive bar uses the same choice.
static func reviver_for(p: Player, players: Array[Player]) -> Player:
	var best: Player = null
	for r: Player in players:
		if r == p or not r.vitals.alive() or not r.interact_held or r.action_anim >= 0 or r.vitals.dashing() \
				or r.vitals.staggered():
			continue
		if r.sim_position.distance_to(p.sim_position) <= Config.REVIVE_REACH_PX \
				and (best == null or revive_needed(r) < revive_needed(best)):
			best = r
	return best


# --- the heretics --------------------------------------------------------------------------------

## Puts a heretic at feet `feet` (its home). Returns it. 2-3: of kind `kind` (Config.HERETIC_KINDS), an elite with `elite` (the knife,
## not an elite: the M4 heretic, as every caller before 2-3 put down).
func spawn_heretic(feet: Vector2, kind: StringName = HereticSim.KNIFE, elite: bool = false) -> HereticSim:
	var h: HereticSim = HereticSim.new()
	h.id = next_id
	next_id += 1
	if kind != HereticSim.KNIFE or elite:
		h.make(kind, elite)
	h.trick = has_trick(h)
	h.pos = feet
	h.home = feet
	h.facing = RigData.Dir.SOUTH
	heretics.append(h)
	count("spawned")
	return h


## Named elites: whether elite `h` has its kind's other trick (tricks_on: half of them, from a hash of the world and its id).
func has_trick(h: HereticSim) -> bool:
	return tricks_on and h.elite and Config.HERETIC_TRICKS.has(h.kind) and trick_of(h.id)


func trick_of(id: int) -> bool:
	return posmod(hash([kind_seed, id, 3]), 2) == 0


## M12a: the heretics with ids `ids` leave the arena (the boss's adds at its reset), alive or lying dead. Returns how many went.
func remove_heretics(ids: Array[int]) -> int:
	if ids.is_empty():
		return 0
	var staying: Array[HereticSim] = []
	var gone: int = 0
	for h: HereticSim in heretics:
		if ids.has(h.id):
			gone += 1
		else:
			staying.append(h)
	heretics = staying
	count("removed", gone)
	return gone


func _step_heretic(h: HereticSim, players: Array[Player]) -> void:
	h.clock += 1
	if h.flash_ticks > 0:
		h.flash_ticks -= 1
	if h.heal_ticks > 0:
		h.heal_ticks -= 1  # 2-3: a priest's heal shows
	if h.alive() and h.poison_ticks > 0:
		_tick_poison(h)  # M6a
	if h.alert_ticks > 0:
		h.alert_ticks -= 1  # R84: the shooter it noticed fades
	h.startled = maxi(h.startled - 1, 0)
	if h.taunt_ticks > 0:
		h.taunt_ticks -= 1  # M9a: the taunt runs out
		if h.taunt_ticks == 0 or not _up_here(h.taunt_by, players):
			# M9 review: so does it once its paladin is no longer up on this map (down, dead, gone): it would force nothing, and
			# its mark would show over a heretic hunting someone else. Out of sight or in the light it holds (M9a's rule).
			h.taunt_ticks = 0
			h.taunt_by = 0
	if h.alive():
		h.slow_tick()  # M9b: the slow runs out
	if h.shield_ticks > 0:
		h.shield_ticks -= 1  # 2-3: a priest's shield runs out
		if h.shield_ticks == 0:
			h.shield = 0
	if h.alive() and h.stun_ticks > 0:
		# M9b: stunned, it does nothing this tick (its attack was cancelled when the stun landed; its attack cooldown waits).
		# A watch at the light's edge counts on (as through a stagger: M4-fix).
		h.stun_ticks -= 1
		h.walking = false
		if h.watch_ticks > 0:
			h.watch_ticks += 1
		return
	if h.praying and h.alive() and h.state != HereticSim.State.HURT:
		h.walking = false
		return
	if h.sink_in > 0 and h.alive():
		_step_sink(h)
		return
	match h.state:
		HereticSim.State.DEAD:
			h.state_ticks += 1
			if h.burst_in > 0:
				h.burst_in -= 1
				if h.burst_in == 0:
					_burst_body(h, players)  # R75: a killed bloated one
			return
		HereticSim.State.HURT:
			h.walking = false
			h.state_ticks += 1
			if h.watch_ticks > 0:
				h.watch_ticks += 1  # M4-fix: a hit while it watches the light's edge does not stop its wait
			if h.state_ticks >= HereticSim.hurt_ticks():
				h.state = HereticSim.State.CHASE if h.has_target else HereticSim.State.IDLE
				h.state_ticks = 0
			return
		HereticSim.State.ATTACK:
			h.walking = false
			h.state_ticks += 1
			if h.kind != HereticSim.KNIFE or h.elite:
				_step_kind_attack(h, players)  # 2-3: the other kinds' attacks, the elite knife's two slashes
				return
			if h.state_ticks == Config.HERETIC_TELEGRAPH_TICKS:
				_knife(h, players)
			if h.state_ticks >= h.attack_len():
				h.state = HereticSim.State.CHASE
				h.state_ticks = 0
				h.cooldown = h.cooldown_ticks()
			return
	var resting: int = h.rest_left()
	if h.cooldown > 0:
		h.cooldown -= 1
	h.walking = false
	if h.lit_out:
		_walk_out_of_light(h)  # M12b: the altar's wider light reached it
		return
	if resting > 0:
		return  # a hound where its leap ended
	if h.devout or h.errand:
		h.has_target = false
		_march(h)
		return
	if h.state == HereticSim.State.RETURN:
		_go_home(h)
		return
	if h.pos.distance_to(h.home) > Config.HERETIC_LEASH_PX:
		h.has_target = false
		h.watch_ticks = 0
		_forget_threat(h)  # M9a
		if not h.march.is_empty():
			h.home = h.pos  # one of a wave (Ambush) does not turn back to where it first saw him: on to the room from here
			_march_on(h)
			return
		_set_state(h, HereticSim.State.RETURN)
		_go_home(h)
		return
	if h.blind_ticks > 0 and players.any(func(p: Player) -> bool: return h.pos.distance_to(p.sim_position) <= Config.AMBUSH_CLOSE_PX and can_target(h, p)):
		h.blind_ticks = 0
		h.look_now = true
	if h.blind_ticks > 0 and not h.look_now and not h.march.is_empty():
		h.blind_ticks -= 1
		_march(h)
		return
	var lost: bool = h.has_target
	var t: Player = _target_now(h, players)
	if t == null:
		var watched: Player = _watched_in_light(h, players)
		if watched != null and edge_wait_ticks() > 0:
			if h.state != HereticSim.State.EDGE:
				_set_state(h, HereticSim.State.EDGE)
				if h.watch_ticks == 0:
					count("edge_waits")
			h.state_ticks += 1
			# M4-fix: the wait counts from when it started watching, through hits (HURT counts on too), so a
			# player shooting it from inside the light cannot keep it at the edge for good.
			h.watch_ticks += 1
			h.facing = RigData.facing_toward(h.pos, watched.sim_position)
			if h.watch_ticks >= edge_wait_ticks():
				_set_state(h, HereticSim.State.RETURN)
				h.has_target = false
				h.watch_ticks = 0
				_forget_threat(h)  # M9a
			return
		h.has_target = false
		h.watch_ticks = 0
		_forget_threat(h)  # M9a: no valid target left
		if _day_sends_off(h):
			_walk_off(h, players)
			return
		if lost and (h.seeking or not h.march.is_empty() or h.post.x >= 0):
			if not h.stirred or h.clock - h.lost_at >= Config.AMBUSH_BLIND_TICKS:  # hit again and again from hiding it is not soon tired of it
				h.lost_at = h.clock
				h.losses += 1
			if h.losses >= 2 * Config.AMBUSH_LOSSES:
				h.march.clear()
				h.seeking = false
				h.home = h.pos
				h.post = Vector2i(-1, -1)
			elif h.losses >= Config.AMBUSH_LOSSES:
				_seek(h)
			else:
				if h.seeking:  # it struck meanwhile
					_to_post(h)
				_march_on(h)
		elif h.seeking and h.march.is_empty():
			_to_post(h)  # nobody there
		if not h.march.is_empty():
			_march(h)
			return
		if night_wanders(h) and h.pos.distance_to(h.home) <= Config.HERETIC_NIGHT_WANDER_PX[1] + Config.HERETIC_HOME_ARRIVE_PX:
			_set_state(h, HereticSim.State.IDLE)
			_wander(h)  # R83: round its home at night
		elif h.state == HereticSim.State.CHASE and h.post.x < 0 and h.pos.distance_to(h.home) <= Config.HERETIC_HOME_NEAR_PX:
			h.home = h.pos
			_set_state(h, HereticSim.State.IDLE)
		elif h.pos.distance_to(h.home) > Config.HERETIC_HOME_IDLE_PX:
			_set_state(h, HereticSim.State.RETURN)
			_go_home(h)
		else:
			_set_state(h, HereticSim.State.IDLE)
		return
	h.has_target = true
	h.watch_ticks = 0
	if h.going_off:
		_no_way_off(h)  # from here it looks for a new one
	if not lost:
		h.stirred = h.blind_ticks > 0 and not h.march.is_empty()
	h.blind_ticks = 0  # hit, it looked: it is after him now, not on its way
	h.target_id = t.get_instance_id()
	h.seen_at = t.sim_position
	_set_state(h, HereticSim.State.CHASE)
	if h.kind != HereticSim.KNIFE:
		_chase_kind(h, t)  # 2-3: keeping a distance, backing off, crouching, casting
		return
	var d: Vector2 = t.sim_position - h.pos
	if d.length() <= Config.HERETIC_ATTACK_RANGE_PX:
		h.facing = RigData.facing_toward(h.pos, t.sim_position)
		if h.cooldown == 0:
			h.state = HereticSim.State.ATTACK
			h.state_ticks = 0
			h.losses = 0
			h.attack_dir = d.normalized() if d != Vector2.ZERO else Vector2(PlayerSim.facing_vector(h.facing))
			count("attacks")
			attacks_started += 1
		return
	_move_toward(h, t.sim_position)


## M9 review: the player with node instance id `id` is among `players` (this map's) and up.
static func _up_here(id: int, players: Array[Player]) -> bool:
	for p: Player in players:
		if p.get_instance_id() == id:
			return p.vitals.alive()
	return false


func _set_state(h: HereticSim, s: int) -> void:
	if h.state != s:
		h.state = s
		h.state_ticks = 0
		h.stuck = 0
		h.home_yet = INF


## The nearest player on this map that is up, in sight (Config.HERETIC_SIGHT_PX, no wall between) and,
## unless Config.HERETIC_ENTERS_LIGHT, outside the light (§2.3 ○ aggro = PROVISIONAL "nearest").
## M9a, with threat_on (○ §2.3, PROVISIONAL "M9a 위협"): among those valid targets, the taunting paladin while a taunt forces
## it, else the one with the highest threat (ties: the nearer, then the first in `players`), else (no valid target has any
## threat) the nearest as before.
## R85 (사람이 정함: 이단 목표 고르기 간격): a heretic looks over the players (pick_target: each one's sight line) every
## Config.HERETIC_RETARGET_TICKS of its own clock, the heretics spread over them by id; between, it keeps the one it chases while that one
## is up, on this map, within its sight's reach and out of the light (only a wall come between waits for its next look), and finds none
## when it had none. New threat (a hit, a poison tick, a heal) or a taunt (look_now) makes it look at its next step.
func _target_now(h: HereticSim, players: Array[Player]) -> Player:
	if h.look_now or (h.clock + h.id) % Config.HERETIC_RETARGET_TICKS == 0:
		h.look_now = false
		return pick_target(h, players)
	if not h.has_target:
		return null
	for p: Player in players:
		if p.get_instance_id() == h.target_id:
			return p if _kept(h, p) else pick_target(h, players)
	return pick_target(h, players)


## R85: can_target without the sight line (_target_now between looks).
func _kept(h: HereticSim, p: Player) -> bool:
	if not p.vitals.alive() or (not Config.HERETIC_ENTERS_LIGHT and in_light(p.sim_position)):
		return false
	var reach: float = Talents.sight(self, h, p)
	if h.alert_ticks > 0 and h.alert_by == p.get_instance_id():
		reach = maxf(reach, Config.HERETIC_ALERT_SIGHT_PX)
	return h.pos.distance_to(p.sim_position) <= reach


func pick_target(h: HereticSim, players: Array[Player]) -> Player:
	if threat_on:
		var by_threat: Player = _threat_target(h, players)
		if by_threat != null:
			return by_threat
	var best: Player = null
	var best_d: float = INF
	for p: Player in players:
		if not can_target(h, p):
			continue
		var d: float = h.pos.distance_to(p.sim_position)
		if d < best_d:
			best = p
			best_d = d
	return best


func can_target(h: HereticSim, p: Player) -> bool:
	if not p.vitals.alive() or not _in_sight(h, p) or _goes_in_peace(h, p):
		return false
	return Config.HERETIC_ENTERS_LIGHT or not in_light(p.sim_position)


## M9a: the target threat picks (pick_target), or null when no valid target has threat (and no taunt forces one).
func _threat_target(h: HereticSim, players: Array[Player]) -> Player:
	if h.taunted():
		for p: Player in players:
			if p.get_instance_id() == h.taunt_by and can_target(h, p):
				return p
	var best: Player = null
	var best_threat: int = 0
	var best_d: float = INF
	for p: Player in players:
		var t: int = h.threat_of(p.get_instance_id())
		if t <= 0 or not can_target(h, p):
			continue
		var d: float = h.pos.distance_to(p.sim_position)
		if t > best_threat or (t == best_threat and d < best_d):
			best = p
			best_threat = t
			best_d = d
	return best


## The threat of `amount` damage by the player with node instance id `by` (Config.THREAT_PER_DAMAGE, its class's THREAT_CLASS_PCT; the miner
## holds them only where no paladin stands).
func damage_threat(by: int, amount: int) -> int:
	var cls: String = Creatures.class_of(by)
	var pct: int = 100 if cls == "miner" and paladin_stands else Config.THREAT_CLASS_PCT.get(cls, 100)
	return amount * Config.THREAT_PER_DAMAGE * pct / 100


## M9a: adds `amount` threat for the player with node instance id `by` on heretic `h` (threat_on, a live heretic, a known
## player only).
func add_threat(h: HereticSim, by: int, amount: int) -> void:
	if not threat_on or by == 0 or amount <= 0 or not h.alive():
		return
	h.threat[by] = h.threat_of(by) + amount
	h.look_now = true  # R85: new threat may change its target


## M9a: heretic `h` lost its target, walks home or its map emptied: it forgets its threat and any taunt
## (Config.THREAT_FORGOTTEN_WITH_TARGET; false = it keeps its threat).
func _forget_threat(h: HereticSim) -> void:
	h.taunt_by = 0
	h.taunt_ticks = 0
	if Config.THREAT_FORGOTTEN_WITH_TARGET:
		h.threat.clear()


## M9a (○ §2.3 "힐은 위협을 넓게 조금씩"): the player with node instance id `healer_id` healed `amount` HP on `healed`: every live
## heretic engaged with (has a target) a player among `players` within Config.THREAT_HEAL_REACH_PX of the healed ally gets
## Config.THREAT_HEAL_PCT percent of it (at least 1) as threat for the healer. Returns how many got some.
func heal_threat(healer_id: int, healed: Player, amount: int, players: Array[Player]) -> int:
	_did(healer_id, FightRecord.Did.HEALED, amount)
	if not threat_on or healer_id == 0 or amount <= 0 or healed == null:
		return 0
	var add: int = maxi(amount * Config.THREAT_HEAL_PCT / 100, 1)
	var n: int = 0
	for h: HereticSim in heretics:
		if not h.alive() or not h.has_target:
			continue
		for p: Player in players:
			if p.get_instance_id() == h.target_id \
					and p.sim_position.distance_to(healed.sim_position) <= Config.THREAT_HEAL_REACH_PX:
				add_threat(h, healer_id, add)
				n += 1
				break
	if boss != null and boss.heal_threat(healer_id, healed, add, players):
		n += 1  # M12a: the boss engaged with someone near the healed ally
	count("heal_threat", n)
	return n


func _in_sight(h: HereticSim, p: Player) -> bool:
	var reach: float = Talents.sight(self, h, p)
	if h.alert_ticks > 0 and h.alert_by == p.get_instance_id():
		reach = maxf(reach, Config.HERETIC_ALERT_SIGHT_PX)  # R84: the one who hit it, noticed
	return h.pos.distance_to(p.sim_position) <= reach \
		and Combat.line_clear(data, Combat.body_point(h.pos), Combat.body_point(p.sim_position))


## Its target, up and in sight but inside the light (the edge wait), or null.
func _watched_in_light(h: HereticSim, players: Array[Player]) -> Player:
	if not h.has_target or Config.HERETIC_ENTERS_LIGHT:
		return null
	for p: Player in players:
		if p.get_instance_id() == h.target_id and p.vitals.alive() and in_light(p.sim_position) and _in_sight(h, p):
			return p
	return null


## For the record of the fight with a leader that is on here (BossFight.record), and of the one at the tomb (Tomb.record).
func _did(by: int, what: FightRecord.Did, n: int = 1) -> void:
	if boss != null and boss.sim != null and boss.sim.awake():
		boss._did(by, what, n)
	if tomb != null:
		tomb.did(by, what, n)


## A blow reached player `p` and did not land: whether they dashed through it, the first in this dash (Config.NEAR_MISS_*). Judged where the
## fight is (offline, the host), by the same ticks that let the blow pass.
func near_miss(p: Player) -> bool:
	if not p.near_miss():
		return false
	count("near_misses")
	_did(p.get_instance_id(), FightRecord.Did.NEAR)
	_tell_near(p, false)
	return true


## Player `p`'s own machine is to know that his next blow bites, though nothing passed through him (Talents.dashes).
func tell_slip(p: Player) -> void:
	_tell_near(p, true)


func _tell_near(p: Player, slipped: bool) -> void:
	var slot: int = slot_of(p.get_instance_id())
	if logging and slot != NetProtocol.NO_SLOT:
		var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
		e.kind = NetProtocol.ShotEvent.Kind.NEAR_MISS
		e.owner = slot
		e.sub = int(slipped)
		e.tick = now
		shot_events.append(e)


## Whether the altar's light is what `h`, that charged along `way`, stands before (_charge ends there): for what shows and sounds it, on a guest's machine
## too (which keeps no attack_dir once the charge is over).
func light_before(h: HereticSim, way: Vector2) -> bool:
	return not Config.HERETIC_ENTERS_LIGHT and h.alive() and not Combat.box_outside_light(data, safe, h.pos + way * 3.0)


## The knife lands (the hit tick): every player up within the hit reach and arc along the attack's
## direction, no wall between, and (unless Config.HERETIC_ENTERS_LIGHT) not in the light.
func _knife(h: HereticSim, players: Array[Player]) -> void:
	count("knife_swings")
	for p: Player in players:
		if not p.vitals.alive():
			continue
		if not Config.HERETIC_ENTERS_LIGHT and in_light(p.sim_position):
			continue
		if Combat.melee_hits(data, h.pos, h.attack_dir, p.sim_position, Config.HERETIC_HIT_REACH_PX, Config.HERETIC_HIT_ARC_DEG):
			var ev: int = p.take_hit(h.num_i("damage"), true, false, Element.Hit.BLOW, h.pos)  # M7a: armour (offline, Player.gear_on) takes its part off. 2-3: the kind's
			if ev & PlayerSim.HURT:
				count("player_hits")
			else:
				count("player_hits_dodged")
				if near_miss(p) and stun_heretic(h, Config.NEAR_MISS_STUN_TICKS):
					add_burst(BurstKind.DAZE, h.pos, Config.SKILL_HEAL_SHOW_RADIUS_PX, 0, p.get_instance_id())
			p.struck_by(h.kind, ev)
			if ev & PlayerSim.DOWNED:
				count("downed")


## R93: a step back to where the last one began that gains less than this (px) is none. PROVISIONAL (a slowed step gains several times that).
const HOLD_GAIN_PX: float = 0.05
## PROVISIONAL (no doc): the steps to one side that bring it no nearer which it may take round what stands in its way, and how far its goal moves
## before they are counted anew.
const ASIDE_STEPS: int = 40
const ASIDE_MOVED_PX: float = 8.0


## One step toward `to` (8 ways, Config.HERETIC_SPEED, walking's collision). Never into the light
## (unless Config.HERETIC_ENTERS_LIGHT): the step is cut to one axis, or not taken. Returns whether it moved.
func _move_toward(h: HereticSim, to: Vector2, pace: float = 1.0) -> bool:
	var d: Vector2 = to - h.pos
	var dz: float = Config.HERETIC_AXIS_DEAD_ZONE_PX
	var dir: Vector2i = Vector2i(0 if absf(d.x) < dz else (1 if d.x > 0.0 else -1), 0 if absf(d.y) < dz else (1 if d.y > 0.0 else -1))
	if dir == Vector2i.ZERO:
		return false
	if not data.fine.is_empty():
		if h.bound_for.distance_to(to) > ASIDE_MOVED_PX or d.length() < h.nearest_yet - 1.0:
			if h.bound_for.distance_to(to) > ASIDE_MOVED_PX:
				h.bound_for = to
			h.nearest_yet = d.length()
			h.aside = 0
	var tries: Array[Vector2i] = [dir]
	if dir.x != 0 and dir.y != 0:
		tries.append(Vector2i(dir.x, 0))
		tries.append(Vector2i(0, dir.y))
	var shut: Vector2i = Vector2i.ZERO  # the side step the light refused: not the other way then
	for i: int in tries.size():
		var t: Vector2i = tries[i]
		if t == -shut and shut != Vector2i.ZERO:
			continue
		var next: Vector2 = Movement.step(data, h.pos, t, Config.NET_TICK, heretic_speed(h) * pace)  # M9b: slowed or not; R83: a wander's pace
		var by: Vector2i = Movement.past_corner(data, h.pos, to, t, next) if i == 0 else Vector2i.ZERO
		if by != Vector2i.ZERO:
			t = by
			next = Movement.step(data, h.pos, t, Config.NET_TICK, heretic_speed(h) * pace)
		if next == h.pos:
			continue
		# One axis alone is for getting along a wall: in a notch of a finely divided one it slid back out of what the first way brings it into, every
		# tick, and a crossbowman never stood still to shoot. Losing ground round a corner is allowed for ASIDE_STEPS, counted anew
		# whenever it has come nearer than ever or is off to another place.
		if i > 0 and not data.fine.is_empty() and next.distance_to(to) >= h.pos.distance_to(to):
			if h.aside >= ASIDE_STEPS:
				continue
			h.aside += 1
		# R93: a slanted wall slid it aside and now it would step back: it stands before it (else it trembles there for good)
		if not data.fine.is_empty() and next.distance_to(h.step_from) < h.pos.distance_to(h.step_from) and next.distance_to(to) > h.pos.distance_to(to) - HOLD_GAIN_PX:
			continue
		if not Config.HERETIC_ENTERS_LIGHT and not Combat.box_outside_light(data, safe, next):
			shut = by
			continue
		h.step_from = h.pos
		h.pos = next
		h.walking = true
		h.facing = Movement.facing_for(t, h.facing)
		return true
	var clear: Vector2 = Movement.off_corner(data, h.pos, to, dz)
	if clear == h.pos or not Config.HERETIC_ENTERS_LIGHT and not Combat.box_outside_light(data, safe, clear):
		return false
	h.pos = clear
	h.walking = true
	return true


## R83 (the human picked the 12-11 report's night-10: a night heretic out of sight stood for good and nobody came): heretic `h` with no
## target wanders round its home on the surface at night.
func night_wanders(h: HereticSim) -> bool:
	return night_now() and not h.rooted()


## R83: one tick of `h`'s night wander: legs of HERETIC_NIGHT_WANDER_LEG_TICKS, the first HERETIC_NIGHT_WANDER_WALK_TICKS of each walked at
## HERETIC_NIGHT_WANDER_SPEED_PCT of its speed toward a spot HERETIC_NIGHT_WANDER_PX from its home (from its id and the leg: no draw from the
## arena's random stream, so spawns stay as they were), the rest stood. It walks round the light, never into it (_move_toward).
func _wander(h: HereticSim) -> void:
	var t: int = h.clock + h.id * 97
	var leg: int = t / Config.HERETIC_NIGHT_WANDER_LEG_TICKS
	if t % Config.HERETIC_NIGHT_WANDER_LEG_TICKS >= Config.HERETIC_NIGHT_WANDER_WALK_TICKS:
		return
	var roll: int = absi(hash([h.id, leg]))
	var r: float = lerpf(Config.HERETIC_NIGHT_WANDER_PX[0], Config.HERETIC_NIGHT_WANDER_PX[1], float(roll % 101) / 100.0)
	var to: Vector2 = h.home + Vector2.RIGHT.rotated(float((roll / 101) % 360) * TAU / 360.0) * r
	if h.pos.distance_to(to) > Config.HERETIC_HOME_ARRIVE_PX:
		_move_toward(h, to, Config.HERETIC_NIGHT_WANDER_SPEED_PCT / 100.0)


## Back toward home; there (or stuck a second) it idles and that spot is home. One of a wave held up by a wall marches back to its place in the room
## instead, round it (_march): only with no way there it stays.
func _go_home(h: HereticSim) -> void:
	if h.pos.distance_to(h.home) > Config.HERETIC_HOME_ARRIVE_PX:
		_move_toward(h, h.home)
	# Nearer than ever, not than a tick ago: along a slanted wall it slid 4 px on and back for good.
	if h.pos.distance_to(h.home) < h.home_yet - 0.01:
		h.home_yet = h.pos.distance_to(h.home)
		h.stuck = 0
	else:
		h.stuck += 1
		if h.post.x >= 0 and h.stuck >= Config.HERETIC_HOME_STUCK_TICKS:
			h.home = h.pos  # should there be no way
			_to_post(h)
			_set_state(h, HereticSim.State.IDLE)
			return
	if h.pos.distance_to(h.home) <= Config.HERETIC_HOME_ARRIVE_PX or h.stuck >= Config.HERETIC_HOME_STUCK_TICKS:
		if h.post.x < 0 or h.pos.distance_to(h.home) > Config.HERETIC_HOME_ARRIVE_PX:
			h.home = h.pos  # its place in a room stays where it is, unless there is no way back
		_set_state(h, HereticSim.State.IDLE)
		h.walking = false


## M12b (PROVISIONAL "M12b 넓어진 빛 안의 이단", Config.HERETIC_WALKS_OUT_OF_RAISED_LIGHT, the creatures' M11a rule for a heretic): the
## altar went up a tier and its wider light
## reached heretic `h` where it stood (sync_world set lit_out). It forgets its target, its watch and its threat and walks straight away from
## the altar's centre (8 ways at its speed, walking's collision; a step may still be in the light while it is no nearer the centre: cut to
## one axis, or the two ways beside a straight one, when the straight one is blocked). Once its box is outside the light that spot is its
## home and it idles. Stuck behind a wall (LIT_SEEK_TICKS) it looks once for a way round (Movement.way_to); stuck
## Config.HERETIC_HOME_STUCK_TICKS (walled in) it gives up there (it attacks nobody in the light anyway).
## PROVISIONAL (no doc): how long it is stuck before it looks for a way round, and how many tiles it looks over (the widest light is about 450).
const LIT_SEEK_TICKS: int = 20
const LIT_SEEK_TILES: int = 1500
## IMPL (_walk_off): how often one looks for its way off by day (one that found none: the others go first), and over how many tiles.
const HOUND_OFF_LOOK_TICKS: int = 30
const HOUND_OFF_SHUT_TICKS: int = 600
const HOUND_OFF_SEEK_TILES: int = 12288  # a whole surface: a picture may be half of it
const HOUND_OFF_STEP_TILES: int = 50  # a tick: half a millisecond


func _walk_out_of_light(h: HereticSim) -> void:
	h.has_target = false
	h.target_id = 0
	h.watch_ticks = 0
	_forget_threat(h)
	if h.state != HereticSim.State.RETURN:
		_set_state(h, HereticSim.State.RETURN)
	if Combat.box_outside_light(data, safe, h.pos) or h.stuck >= Config.HERETIC_HOME_STUCK_TICKS:
		h.lit_out = false
		h.way_out.clear()
		h.way_sought = false
		h.home = h.pos
		_set_state(h, HereticSim.State.IDLE)
		count("walked_out" if Combat.box_outside_light(data, safe, h.pos) else "lit_stuck")
		return
	if h.stuck >= LIT_SEEK_TICKS and not h.way_sought:
		h.way_sought = true
		h.way_out = Movement.way_to(data, h.pos, func(feet: Vector2) -> bool: return Combat.box_outside_light(data, safe, feet), LIT_SEEK_TILES)
	var round_it: Vector2i = Movement.along(h.way_out, h.pos)
	if round_it != Vector2i.ZERO:
		var on: Vector2 = Movement.step(data, h.pos, round_it, Config.NET_TICK, heretic_speed(h))
		if h.pos.distance_to(h.way_out[0]) - on.distance_to(h.way_out[0]) > HOLD_GAIN_PX:
			h.pos = on
			h.walking = true
			h.facing = Movement.facing_for(round_it, h.facing)
			h.stuck = 0
			return
		h.way_out.clear()
	var out: Vector2 = h.pos - safe.center
	var dz: float = Config.HERETIC_AXIS_DEAD_ZONE_PX
	var dir: Vector2i = Vector2i(0 if absf(out.x) < dz else (1 if out.x > 0.0 else -1), 0 if absf(out.y) < dz else (1 if out.y > 0.0 else -1))
	if dir == Vector2i.ZERO:
		dir = Vector2i(0, 1)
	var tries: Array[Vector2i] = [dir]
	if dir.x != 0 and dir.y != 0:
		tries.append(Vector2i(dir.x, 0))
		tries.append(Vector2i(0, dir.y))
	elif dir.x != 0:
		tries.append(Vector2i(dir.x, 1))
		tries.append(Vector2i(dir.x, -1))
	else:
		tries.append(Vector2i(1, dir.y))
		tries.append(Vector2i(-1, dir.y))
	var from_centre: float = h.pos.distance_to(safe.center)
	for t: Vector2i in tries:
		var next: Vector2 = Movement.step(data, h.pos, t, Config.NET_TICK, heretic_speed(h))
		if next == h.pos or next.distance_to(safe.center) < from_centre:
			continue
		h.pos = next
		h.walking = true
		h.facing = Movement.facing_for(t, h.facing)
		h.stuck = 0
		return
	h.stuck += 1


## Damage on heretic `h`: staggered (an attack it started goes on unless
## Config.HERETIC_HURT_INTERRUPTS_ATTACK), or dead at 0. `by` (M4b): the attacker's node instance id. `reels` false: hurt, but not staggered (Thief).
## `pierces`: the horned one's shield takes nothing of it (the piercing arrow, as it goes through a priest's: PIERCE_BREAKS_SHIELD).
func hit_heretic(h: HereticSim, amount: int, by: int = 0, reels: bool = true, pierces: bool = false) -> void:
	if not h.open():
		return
	casts.note(by, h)
	if by != 0:
		_noticed(h, by)
	h.hurt_guarded = amount > 0 and not pierces and _guarded(h, by)
	if h.hurt_guarded:
		amount = maxi(amount * Config.GUARD_PCT / 100, 1)
		add_burst(BurstKind.GUARDED, h.pos, float(Config.TILE), 0, by).aim = Combat.aim_code(Vector2(PlayerSim.facing_vector(h.facing)))
		count("guarded")
	amount = _shielded(h, amount)  # 2-3: a priest's shield takes it first
	h.flash_ticks = Config.HIT_FLASH_TICKS
	h.hurt_by = by
	h.hurt_how = striking
	h.hurt_from = striking_from
	if amount <= 0:
		return  # all of it: no damage, no stagger (shown: Feel.foe_held)
	if Gulp.takes(self, h, by):
		amount += h.num_i("damage")
	add_threat(h, by, damage_threat(by, mini(amount, h.hp)))  # M9a (threat_on): what it loses, not what a shield took
	if tomb != null:
		tomb.hurt(h, by, mini(amount, h.hp))
	h.hp = maxi(h.hp - amount, 0)
	count("heretic_hits")
	if logging:
		var r: Hit = Hit.new()
		r.heretic_id = h.id
		r.amount = amount
		r.hp_after = h.hp
		r.by_id = by
		r.killed = h.hp == 0
		hits.append(r)
	if h.hp == 0:
		h.fall()
		h.walking = false
		_fell_poisoned(h)
		_end_poison(h)  # M6-fix: a heretic killed while poisoned is no longer poisoned
		h.end_skill_effects()  # M9b
		h.killer = by
		count("killed")
		_on_killed(h)  # 2-3
		return
	if Talents.bites(self, h):
		_sink(h)
		return
	if h.stun_ticks > 0:
		_sink(h)
		return  # M9b: a stunned heretic stays stunned (no stagger on top)
	if reels and h.breaks_off():
		h.cooldown = h.cooldown_ticks()
		count("shadows_met")
	elif h.state == HereticSim.State.ATTACK and not Config.HERETIC_HURT_INTERRUPTS_ATTACK:
		_sink(h)
		return
	if reels:
		h.state = HereticSim.State.HURT
		h.state_ticks = 0
	_sink(h)


## Whether the horned one's shield takes the blow that lands on `h` now. A guest's blow by hand, to his side alone, as his screen has it too (FoeTrail): it turned
## round after its attack in the time he had not seen yet, and a fifth of what he struck its back with was halved.
func _guarded(h: HereticSim, by: int) -> bool:
	var from: Vector2 = _comes_from(h, by)
	if not h.guards(from):
		return false
	var p: Player = Creatures.player_of(by) if h.trail != null and striking in [HereticSim.Struck.BY_HAND, HereticSim.Struck.HAND_SKILL] else null
	return p == null or not p.sees_late or h.guards(from, h.trail.looked())


## Where the blow that lands on `h` now comes from (INF: from nowhere, as a splash): the player `by` who strikes, the middle of a circle, the way a shot flies.
func _comes_from(h: HereticSim, by: int) -> Vector2:
	return cast_at if striking == HereticSim.Struck.CAST else Gulp.comes_from(self, h, by)


## R84: `h` notices who hit it or poisoned it (`by`, the player's node instance id), from farther than it sees, and looks at once (R85). An elite is among
## those he fought.
func _noticed(h: HereticSim, by: int) -> void:
	h.struck_at = now
	h.alert_by = by
	h.alert_ticks = Config.HERETIC_ALERT_TICKS
	h.look_now = true
	if h.elite:
		h.met[by] = true


## M6a: poison on heretic `h` (a splash of the poison potion): `damage` every Config.POISON_INTERVAL_TICKS for
## `ticks` (the first one an interval later). One already poisoned keeps the longer time and the larger damage
## (Config.EFFECT_REFRESH_KEEPS_STRONGER) and takes the new thrower as the one a death counts for. `by`: the
## thrower's node instance id. False when it is dead.
func poison_heretic(h: HereticSim, damage: int, ticks: int, by: int = 0) -> bool:
	if not h.alive() or damage <= 0 or ticks <= 0:
		return false
	if h.poison_ticks > 0 and Config.EFFECT_REFRESH_KEEPS_STRONGER:
		h.poison_damage = maxi(h.poison_damage, damage)
		h.poison_ticks = maxi(h.poison_ticks, ticks)
	else:
		h.poison_damage = damage
		h.poison_ticks = ticks
		h.poison_timer = Config.POISON_INTERVAL_TICKS
	h.poison_by = by
	if by != 0:
		_noticed(h, by)
	count("poisoned")
	return true


## M6a: one tick of a heretic's poison (step(), alive heretics): a poison tick takes HP without a stagger and
## does not stop an attack (Config "M6a"); at 0 it dies like any other kill (counted "killed", a Hit record
## for the thrower with logging on: the host counts it as that player's kill, M6b). A dead heretic's poison
## ends (M6-fix: whatever killed it, hit_heretic too).
func _tick_poison(h: HereticSim) -> void:
	h.poison_ticks -= 1
	h.poison_timer -= 1
	if h.poison_timer <= 0:
		h.poison_timer = Config.POISON_INTERVAL_TICKS
		_poison_damage(h, h.poison_damage)
	if h.poison_ticks <= 0 or not h.alive():
		_end_poison(h)


## `h` fell with poison in it: its thrower's deed, whoever struck last.
static func _fell_poisoned(h: HereticSim) -> void:
	if h.poison_ticks > 0:
		Collection.deed_by(h.poison_by, &"venom", 1, h)


static func _end_poison(h: HereticSim) -> void:
	h.poison_ticks = 0
	h.poison_damage = 0
	h.poison_timer = 0


func _poison_damage(h: HereticSim, amount: int) -> void:
	amount = _shielded(h, amount)  # 2-3
	if amount <= 0:
		return
	add_threat(h, h.poison_by, damage_threat(h.poison_by, mini(amount, h.hp)))  # M9a (threat_on): the thrower's
	if tomb != null:
		tomb.hurt(h, h.poison_by, mini(amount, h.hp))
	h.hp = maxi(h.hp - amount, 0)
	h.flash_ticks = Config.HIT_FLASH_TICKS
	h.hurt_by = 0
	h.hurt_guarded = false
	count("poison_hits")
	if logging:
		var r: Hit = Hit.new()
		r.heretic_id = h.id
		r.amount = amount
		r.hp_after = h.hp
		r.by_id = h.poison_by
		r.killed = h.hp == 0
		r.poison = true
		hits.append(r)
	if h.hp == 0:
		h.fall()
		h.walking = false
		h.end_skill_effects()  # M9b
		h.killer = h.poison_by
		count("killed")
		count("poison_kills")
		_fell_poisoned(h)
		_on_killed(h)  # 2-3


## IMPL (M6a): a thrown potion this close (px) past a whole tick's flight lands this tick.
const FLASK_ARRIVE_PX: float = 0.001


## M6a: player `p` throws potion `item` at `grade` (its release frame) toward ground point `target` (already
## clamped to Config.THROW_RANGE_PX, Potions.throw_target). The bottle leaves from its body point. Returns it.
## M6b: `owner_slot` = the thrower's session slot; with logging on, a thrown event goes to the map's clients.
## M9a: `follow` = the ally a healing or buff potion goes to (● §2.1 R42, offline): the bottle flies at its body point now and
## follows it (Flask.follow_id, _step_flask).
func throw_potion(p: Player, item: StringName, grade: int, target: Vector2, owner_slot: int = 255,
		follow: Player = null) -> Flask:
	var f: Flask = Flask.new()
	f.id = next_id
	next_id += 1
	f.item = item
	f.grade = grade
	f.origin = Combat.body_point(p.sim_position)
	f.pos = f.origin
	f.target = Potions.throw_target(f.origin, target)
	if follow != null:
		f.follow_id = follow.get_instance_id()
		f.target = Potions.throw_target(f.origin, Combat.body_point(follow.sim_position))
	f.owner_id = p.get_instance_id()
	if Config.ZEAL_COUNTS_POISON and p.skills.zealous():
		f.zeal_pct = p.skills.zeal_pct  # M10a: off (README "M10a 열정이 세는 피해")
	f.owner_slot = owner_slot
	f.born = now
	flasks.append(f)
	count("throws")
	if logging:
		shot_events.append(flask_event(f))
	return f


## M6b: the thrown event of flask `f` (also what a late client gets for one in the air). M9 review: with the slot of the ally a
## healing or buff bottle follows (slot_of; NetProtocol.NO_SLOT = none), so a client's drawn flight bends toward that ally too.
func flask_event(f: Flask) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.THROW
	e.id = f.id
	e.item = f.item
	e.owner = f.owner_slot
	e.tick = f.born
	e.pos = f.origin
	e.target = f.target
	e.follow = slot_of(f.follow_id) if f.follow_id != 0 else NetProtocol.NO_SLOT
	return e


## M6b: the broke event of splash `s` (also what a late client gets for one still shown).
static func splash_event(s: Splash) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.SPLASH
	e.id = s.id
	e.item = s.item
	e.tick = s.born
	e.pos = s.pos
	e.why = maxi(NetProtocol.FLASK_STOPS.find(s.why), 0)
	return e


## One tick of a thrown potion: Config.THROW_SPEED along the ground toward its target in steps of at most
## Config.SHOT_STEP_PX (flask_points); a tile that stops a shot (walls, faces, blocking placeables, the map's
## edge; every tile between two steps counts, like a shot) stops it at the step before; bodies do not (it is
## lobbed). Landed or stopped, it splashes (_splash).
func _step_flask(f: Flask, players: Array[Player]) -> void:
	if f.done:
		return
	if f.follow_id != 0:
		# M9a: a healing or buff potion follows the ally it was thrown at while that ally is up here (its body point, clamped to
		# the throw's range from the hand); gone, down or dead, it lands where it was last going.
		for q: Player in players:
			if q.get_instance_id() == f.follow_id and q.vitals.alive():
				f.target = Potions.throw_target(f.origin, Combat.body_point(q.sim_position))
	var arrive: bool = flask_arrives(f.pos, f.target)  # this tick it lands (float slack: no extra tick)
	for to: Vector2 in flask_points(f.pos, f.target):
		var from: Vector2 = f.pos
		var blocked: bool = false
		for c: Vector2i in Combat.cells_on_line(from, to):
			if Combat.stops(data, c, from, to):
				blocked = true
				break
		if blocked:
			f.stopped_by = "wall"
			_splash(f, from, players)
			return
		f.pos = to
	if arrive:
		f.stopped_by = "landed"
		_splash(f, f.target, players)


## M6b: whether a thrown potion at ground point `pos` lands on `target` this tick (within a tick's flight).
static func flask_arrives(pos: Vector2, target: Vector2) -> bool:
	return pos.distance_to(target) <= Config.THROW_SPEED / Config.NET_TICK_RATE + FLASK_ARRIVE_PX


## M6b: the points one tick of a thrown potion's flight from `pos` toward `target` passes (the last = where the
## tick leaves it; `target` itself on the tick it lands). The host's flight (_step_flask, which stops it at a
## wall) and a client's drawing (net/net_combat.gd) both step with this, so a client draws the host's points.
static func flask_points(pos: Vector2, target: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var left: float = pos.distance_to(target)
	var arrive: bool = flask_arrives(pos, target)
	var dist: float = left if arrive else Config.THROW_SPEED / Config.NET_TICK_RATE
	var dir: Vector2 = (target - pos).normalized() if left > 0.0 else Vector2.ZERO
	var steps: int = maxi(ceili(dist / Config.SHOT_STEP_PX), 1)
	var at: Vector2 = pos
	for i: int in steps:
		var to: Vector2 = target if arrive and i == steps - 1 else at + dir * (dist / steps)
		out.append(to)
		at = to
	return out


## M6a: the potion breaks at ground point `at`: everyone it reaches (Potions: within
## Config.THROW_SPLASH_RADIUS_PX of `at`, measured to their body point, no wall between) gets it. Healing and
## the buff work on the players up (the thrower too); poison on the heretics alive (and on players only with
## Config.FRIENDLY_FIRE).
func _splash(f: Flask, at: Vector2, players: Array[Player]) -> void:
	f.done = true
	f.pos = at
	var s: Splash = Splash.new()
	s.id = f.id
	s.item = f.item
	s.pos = at
	s.why = f.stopped_by
	s.born = now
	splashes.append(s)
	count("splashes")
	if logging:
		shot_events.append(splash_event(s))
	var effect: int = Potions.effect_of(f.item)
	if effect == Potions.Effect.POISON:
		for h: HereticSim in heretics:
			if h.open() and in_splash(at, h.pos) \
					and poison_heretic(h, Prayer.zeal_hit(Potions.poison_damage(f.grade), f.zeal_pct), Potions.poison_ticks(f.grade),
						f.owner_id):
				s.heretics += 1
				Collection.deed_by(f.owner_id, &"throw", 1, h)
		for c: CreatureSim in hunted():  # M11a: the same poison, by the thrower (a death by it counts as his class's blow)
			if c.alive() and in_splash(at, c.pos) and creature_open(c, f.owner_id) \
					and herd.poison(c, Prayer.zeal_hit(Potions.poison_damage(f.grade), f.zeal_pct), Potions.poison_ticks(f.grade),
						f.owner_id):
				count("splash_creatures")
		if boss != null and boss.sim != null and boss.sim.open_to_hits() and in_splash(at, boss.sim.pos) \
				and boss.poison(Prayer.zeal_hit(Potions.poison_damage(f.grade), f.zeal_pct), Potions.poison_boss_ticks(f.grade), f.owner_id):
			count("splash_boss")  # M12a
			Collection.deed_by(f.owner_id, &"throw", 1, boss.sim)
	if effect != Potions.Effect.POISON or Config.FRIENDLY_FIRE:
		for p: Player in players:
			if not in_splash(at, p.sim_position):
				continue
			if splash_revives(effect) and p.vitals.life == Vitals.Life.DOWN:
				p.revive_now()  # M6b, PROVISIONAL Config.THROW_HEAL_REVIVES (off: F revives, a splash does not)
				count("splash_revives")
			var hp_before: int = p.vitals.hp
			if p.vitals.alive() and p.apply_potion(f.item, f.grade) != 0:
				s.players += 1
				if p.get_instance_id() != f.owner_id:
					Collection.deed_by(f.owner_id, &"throw")
				if effect == Potions.Effect.HEAL:
					heal_threat(f.owner_id, p, p.vitals.hp - hp_before, players)  # M9a (threat_on): the thrower's heal
	count("splash_players", s.players)
	count("splash_heretics", s.heretics)


## M6b: whether a splash of a potion with effect `effect` (Potions.Effect) gets a downed player up
## (Config.THROW_HEAL_REVIVES, PROVISIONAL: off, a thrown healing potion heals only players who are up).
static func splash_revives(effect: int) -> bool:
	return Config.THROW_HEAL_REVIVES and effect == Potions.Effect.HEAL


## M6a: a splash at ground point `at` reaches the body standing at `feet` (its body point within
## Config.THROW_SPLASH_RADIUS_PX, no blocking tile between).
func in_splash(at: Vector2, feet: Vector2) -> bool:
	var body: Vector2 = Combat.body_point(feet)
	return body.distance_to(at) <= Config.THROW_SPLASH_RADIUS_PX and Combat.line_clear(data, at, body)


## The heretic a shot at ground point `point` hits (Combat.shot_hits_body: the drawn shot inside its
## drawn figure; M4-fix, was a radius around the feet box), the first in the list, or null. `flies`: a real shot, not a pointer: it gets at none
## across a thin fence (_gets_at).
func heretic_at(point: Vector2, but: int = 0, flies: bool = false) -> HereticSim:
	for h: HereticSim in heretics:
		if h.open() and Combat.shot_hits_body(point, h.pos) and h.get_instance_id() != but and (not flies or _gets_at(point, h.pos)):
			return h
	return null


## M11a: the creatures attacks can reach here (the herd's list, corpses too: every path checks alive()), none without a herd.
func hunted() -> Array[CreatureSim]:
	return herd.list if herd != null else _no_creatures


## M11a: the creature a shot at ground point `point` hits (Creatures.shot_hits: inside its kind's drawn box), the first in the list,
## or null. `flies`: heretic_at's.
func creature_at(point: Vector2, but: int = 0, flies: bool = false) -> CreatureSim:
	for c: CreatureSim in hunted():
		if c.alive() and Creatures.shot_hits(point, c) and c.get_instance_id() != but and (not flies or _gets_at(point, c.pos)):
			return c
	return null


## The shrines that stand within `px` of ground point `at`: the altar below, the small ones above.
func shrines_by(at: Vector2, px: float) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	if shrine_rect().has_area() and Combat.tiles_px(shrine_rect()).grow(px).has_point(at):
		out.append(shrine_rect())
	if spreading():
		for s: CorruptionSpread.Source in spread.sources:
			if s.kind == CorruptionSpread.Kind.SHRINE and Combat.tiles_px(s.rect).grow(px).has_point(at) and spread.standing(s):
				out.append(s.rect)
	return out


## The one of `shrines` that a shot at ground point `at`, which flies along `dir` with `left` px to go, strikes though it passes beside its tiles (no area: none): as
## it is nearest to it or about to be farther off than Config.SHRINE_SHOT_PX, nothing between. One that would meet somebody farther on was meant for him and flies on. `but`: whom it has
## struck already (heretic_at). A guest's machine asks this of its own shots too (NetCombat.ShotTrack.seen_at).
func shrine_beside(shrines: Array[Rect2i], at: Vector2, dir: Vector2, left: float, but: int = 0) -> Rect2i:
	for rect: Rect2i in shrines:
		var px: Rect2 = Combat.tiles_px(rect)
		var wide: Rect2 = px.grow(Config.SHRINE_SHOT_PX)
		if wide.has_point(at) and (dir.dot(px.get_center() - at) <= 0.0 or not wide.has_point(at + dir * 2.0 * Config.SHOT_STEP_PX)) \
				and Combat.line_clear(data, at, at.clamp(px.position + Vector2.ONE, px.end - Vector2.ONE), rect) and not _meets_on(at, dir, left, but):
			return rect
	return Rect2i()


## Whether a shot at `at` that flies `left` px along `dir` meets somebody before what stops it.
func _meets_on(at: Vector2, dir: Vector2, left: float, but: int) -> bool:
	var was: Vector2 = at
	for n: int in ceili(left / Config.SHOT_STEP_PX) + 1:
		var q: Vector2 = at + dir * n * Config.SHOT_STEP_PX
		if Combat.stops(data, Aim.cell_of(q), was, q):
			return false
		if heretic_at(q, but, true) != null or creature_at(q, but, true) != null or boss != null and boss.shot_hits(q):
			return true
		was = q
	return false


## Whether a shot at ground point `point` gets at whoever stands at `feet`: a drawn figure is taller than a village's thin fence is deep
## (WorldData.fine), so its box reaches over one that stops the shot, and sight and every other blow (whole tiles keep them farther apart).
func _gets_at(point: Vector2, feet: Vector2) -> bool:
	return data.fine.is_empty() or Combat.line_clear(data, point, Combat.body_point(feet))


## M11b: whether a blow by the player with node instance id `by` may touch creature `c` (Creatures.shut_out: a rare one is the archer's
## alone); when not, its refused mark shows.
func creature_open(c: CreatureSim, by: int) -> bool:
	if not Creatures.shut_out(c, by):
		return true
	herd.refuse(c, by)
	count("creature_refused")
	return false


## M11a: `amount` of damage on creature `c` by the player with node instance id `by` (Creatures.hit: the flash, the bolt, a death's
## drops). No threat: a heretic's only (hit_heretic). Returns whether it died. M11b: nothing at all on a rare creature for anyone but the
## archer (creature_open; a path with more to do than the damage asks first).
func hit_creature(c: CreatureSim, amount: int, by: int = 0) -> bool:
	if not creature_open(c, by):
		return false
	count("creature_hits")
	casts.note(by, c)
	var died: bool = herd.hit(c, amount, by)
	c.hurt_how = striking
	c.hurt_from = striking_from
	if logging and amount > 0:  # arrow_on leaves nothing to take of one at its last HP
		var r: Hit = Hit.new()  # M11c: the host's log and counters (SessionHost._flush_hits)
		r.creature = c.kind
		r.heretic_id = c.id
		r.amount = amount
		r.hp_after = c.hp
		r.by_id = by
		r.killed = died
		hits.append(r)
	return died


## R91 (사람이 정함): what an arrow that deals `amount` takes from creature `c`: one weak enough for the snare (CreatureSim.can_be_taken) keeps
## its last HP, so an arrow already in the air or one more click does not kill what is to be caught. Any other: `amount`.
static func arrow_on(c: CreatureSim, amount: int) -> int:
	return mini(amount, c.hp - 1) if c.can_be_taken() else amount


## M11a: in_circle's rule for creature `c`.
func creature_in_circle(at: Vector2, radius: float, c: CreatureSim) -> bool:
	return c.alive() and c.pos.distance_to(at) <= radius and Combat.ground_clear(data, at, c.pos)


# --- players' attacks ------------------------------------------------------------------------------

## Player `p`'s weapon `item` lands (its hit frame) along aim code `aim`: a melee arc hits every heretic
## (and the standing shrine) in it, a bow or holy light lets a shot go. Returns world edits (the shrine
## breaking). `owner_slot` (M4b): the attacker's session slot, for the shot events.
## M10a: a zealous player's damage is raised (Prayer.zeal_damage), its shot keeps the raised damage.
## R89: `element` = the one that works on the weapon (Element.working): each thing it lands on takes Element.blow of the damage. `rune`: what is cut into it
## (Talents.working), of a player with the rules on (Player.talents). `quells`: Gear.quells of it.
func player_attack(p: Player, item: StringName, aim: int, players: Array[Player] = [], owner_slot: int = 255,
		damage: int = -1, element: StringName = &"", rune: int = Talents.NONE, quells: bool = false) -> Array[EditLog.WorldEdit]:
	var edits: Array[EditLog.WorldEdit] = []
	var a: Combat.Attack = Combat.attack_of(p, item)
	if a == null:
		return edits
	var dmg: int = a.damage if damage < 0 else damage  # M7a: offline Main passes a tier-1 weapon's (Gear.attack_damage)
	if a.kind == Combat.Kind.ARROW:
		dmg = Collection.arrow_damage(dmg, p)  # M11b: the archer's collection benefit
	var plain: int = dmg
	dmg = Prayer.zeal_damage(dmg, p)  # M10a: the prayer's zeal on every hit it lands (README "M10a 열정이 세는 피해")
	var dir: Vector2 = Combat.aim_vector(aim)
	count("player_attacks")
	p.strokes.strikes(item, p.own_clock)
	rune = p.talents.with_blow(rune) if p.talents != null else Talents.NONE
	if a.kind == Combat.Kind.MELEE:
		foes_met = 0
		striking_rune = rune
		striking = HereticSim.Struck.BY_HAND
		swat.swung(p, dir, a)
		var thief: bool = Thief.blades(p, item)
		var firm: bool = not thief or Thief.second(p.skills)  # his first blade of two neither staggers nor pushes
		var struck: Array[HereticSim] = []
		var beasts: Array[CreatureSim] = []
		for h: HereticSim in heretics:
			if h.open() and _blow_meets(p, dir, h.pos, h.trail, a.reach, a.arc_deg):
				foes_met += 1
				var had: int = h.hp
				hit_heretic(h, Element.blow(dmg, element, Element.Foe.HERETIC), p.get_instance_id(), firm)
				if firm:
					knock_heretic(h, h.pos - p.sim_position, dir)  # 2-1b
				if h.hp < had:
					struck.append(h)  # a priest's shield that takes it all keeps the third off him too (hit_heretic: no damage, no stagger)
		for c: CreatureSim in hunted():  # M11a
			if c.alive() and _blow_meets(p, dir, c.pos, c.trail, a.reach, a.arc_deg):
				hit_creature(c, Element.blow(dmg, element, Element.foe_of(c)), p.get_instance_id())
				if firm:
					knock_creature(c, c.pos - p.sim_position, dir, p.get_instance_id())  # 2-1b
				if not c.rare():
					beasts.append(c)  # a rare one feels no third (_step_shot: the same)
		if boss != null:
			foes_met += boss.melee(p, dir, a.reach, a.arc_deg, Element.blow(dmg, element, Element.Foe.BOSS), BossFight.miner_blow(p, item))  # M12a: the boss, the pillars (the miner's pick)
			edits.append_array(boss.take_edits())
		var met: bool = foes_met > 0 or not beasts.is_empty()
		if met and quells:
			_quell(p)
		if thief:
			Thief.swung(p, met)
		elif met and third.met(p.get_instance_id(), p.strokes.of_three()):
			third.swing(p, item, dir, struck, beasts)
		striking_rune = Talents.NONE
		if met and rune == Talents.FANGS:
			p.talents.spend()  # the one blow; one that met nobody leaves it
		if Gear.base(item) == Mining.PICKAXE:
			p.skills.on_pick_hit(p.class_id(), foes_met)
		if Config.FRIENDLY_FIRE:
			for o: Player in players:
				if o != p and Combat.melee_hits(data, p.sim_position, dir, o.sim_position, a.reach, a.arc_deg):
					o.take_hit(dmg)
		var rect: Rect2i = shrine_rect()
		if rect.has_area() and Combat.melee_hits_rect(data, p.sim_position, dir, rect, a.reach, a.arc_deg, p.action_cell):
			edits.append_array(damage_shrine(Element.blow(dmg, element, Element.Foe.SHRINE), p.get_instance_id()))
		edits.append_array(_melee_ash_shrines(p.sim_position, dir, a.reach, a.arc_deg, Element.blow(dmg, element, Element.Foe.SHRINE),
			p.action_cell, p.get_instance_id()))  # 2-3
		striking = HereticSim.Struck.AFAR
		return edits
	# loop 12-24: the rare kinds' HP is fitted to the bows' own damage (Config.CAPTURE_HP_PCT): a point of zeal more and no arrow would land
	# in the part the snare takes.
	var s: Shot = _let_go(p, a.kind, item, _off_wall(p, aim, a.reach), dmg, a.speed, a.life_ticks(), owner_slot)
	s.of_three = p.strokes.of_three()
	s.element = element
	s.rune = rune
	s.quells = quells
	if rune == Talents.FANGS:
		p.talents.spend()
	s.plain = plain
	return edits


## PROVISIONAL (not in docs; narrows M4a's "a pickaxe aimed at a wall hits nobody"): pickaxe `item` of player `p`, its marked tile a wall's,
## points along aim code `aim` at a live heretic, a creature or the boss its blow reaches (Combat.points_at), no further to the side than
## Config.PICK_POINT_ARC_DEG: it attacks instead of mining.
## A figure is drawn 28 px over its feet, so beside the miner under a wall the mouse on its body marks the wall's tile.
func pick_points_at(p: Player, item: StringName, aim: int) -> bool:
	var a: Combat.Attack = Combat.attack_for(item)
	if a == null:
		return false
	var from: Vector2 = p.sim_position
	var dir: Vector2 = Combat.aim_vector(aim)
	for h: HereticSim in heretics:
		if h.open() and _pick_meets(p, dir, h.pos, h.trail, a.reach, Config.BODY_HIT_RADIUS_PX, Config.BODY_HIT_HEIGHT_PX):
			return true
	for c: CreatureSim in hunted():
		if c.alive() and _pick_meets(p, dir, c.pos, c.trail, a.reach, c.num_f("hit_radius_px"), c.num_f("hit_height_px")):
			return true
	return boss != null and boss.in_arc(from, dir, a.reach, Config.PICK_POINT_ARC_DEG) and Combat.points_at(from, dir,
		a.reach + boss.sim.own("melee_bonus_px"), boss.sim.pos, boss.sim.own("hit_radius_px"), boss.sim.own("hit_height_px"))


func _pick_meets(p: Player, dir: Vector2, pos: Vector2, trail: FoeTrail, reach: float, radius: float, height: float) -> bool:
	for at: Vector2 in _places(p, pos, trail):
		if Combat.melee_hits(data, p.sim_position, dir, at, reach, Config.PICK_POINT_ARC_DEG) and Combat.points_at(p.sim_position, dir, reach, at, radius, height):
			return true
	return false


## Whether sickle `item` of player `p`, its marked tile `c`, cuts the crop there (or is refused it), on the map of arena `a` (null: none runs): not
## where that crop is not to be cut and it points along aim code `aim` at someone its blow reaches, as pick_points_at has it for a wall. A ripe one is cut.
static func harvests(a: Arena, p: Player, item: StringName, c: Vector2i, aim: int) -> bool:
	return Farming.is_harvest_swing(p.data, item, c) \
		and (a == null or Farming.harvest_refusal(p.data, p.sim_position, c).is_empty() or not a.pick_points_at(p, item, aim))


## Loop 12-24: the aim code a shot of player `p` aimed along `aim` flies along: `aim`, but where the line runs through a live figure's drawn box
## (Combat.points_at's rule) and the ground path under it ends in a wall first, with nothing between the two bodies: straight at that body. A
## shot is drawn 12 px over its ground path, 2 px from the wall for feet flush on it, so a click on the legs (a wall to the south) or the head
## (to the north) of a foe in plain view went into the wall. A shot at a shrine or a pillar stays as it is.
func _off_wall(p: Player, aim: int, reach: float) -> int:
	var from: Vector2 = Combat.body_point(p.sim_position)
	var dir: Vector2 = Combat.aim_vector(aim)
	var wall: int = 0
	while wall <= ceili(reach) and not Combat.stops(data, Aim.cell_of(from + dir * wall), from + dir * wall, from + dir * wall):
		wall += 1
	var c: Vector2i = Aim.cell_of(from + dir * wall)
	if wall > ceili(reach) or shrine_rect().has_point(c) or spreading() and spread.shrine_at(c) >= 0 or boss != null and boss.pillar_at(c) >= 0:
		return aim
	for px: int in ceili(reach) + 1:
		var feet: Vector2 = _figure_at(from + dir * px)
		if feet != Vector2.INF and px < wall:
			return aim  # it hits this one
		if feet != Vector2.INF and Combat.ground_clear(data, p.sim_position, feet):
			return Combat.aim_code(feet - p.sim_position)
	return aim


## The feet of a live heretic, creature or the boss whose drawn box a shot over ground point `at` is inside (INF = none).
func _figure_at(at: Vector2) -> Vector2:
	var h: HereticSim = heretic_at(at)
	if h != null:
		return h.pos
	var c: CreatureSim = creature_at(at)
	if c != null:
		return c.pos
	return boss.sim.pos if boss != null and boss.shot_hits(at) else Vector2.INF


## A shot of player `p` leaves its body point along aim code `aim` (M4a; M9a: also a skill's). Returns it.
func _let_go(p: Player, kind: int, item: StringName, aim: int, dmg: int, speed: float, life: int, owner_slot: int) -> Shot:
	var s: Shot = Shot.new()
	s.id = next_id
	next_id += 1
	s.kind = kind
	s.dir = Combat.aim_vector(aim)
	s.pos = Combat.body_point(p.sim_position)
	s.speed = speed
	s.left = life
	s.damage = dmg
	s.owner_id = p.get_instance_id()
	s.aim = posmod(aim, Combat.AIM_STEPS)
	s.item = item
	s.owner_slot = owner_slot
	s.born = now
	s.origin = s.pos
	shots.append(s)
	count("shots")
	if logging:
		shot_events.append(shot_event(s))
	return s


## M4b: the let-go event of shot `s` (also what a late client gets for one in the air). M9c: a skill's shot names its skill
## (NetProtocol kind 4), a weapon's its item.
static func shot_event(s: Shot) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.SKILL_SHOT if Skills.ALL.has(s.item) else NetProtocol.ShotEvent.Kind.SPAWN
	e.id = s.id
	e.item = s.item
	e.owner = s.owner_slot
	e.aim = s.aim
	e.tick = s.born
	e.pos = s.origin
	return e


# --- M9a: the skills that work on heretics -------------------------------------------------------------------

## The archer's piercing arrow (skill `item`, M9a): an arrow of player `p` along aim code `aim`, `damage` per heretic, flying
## `reach` px at `speed` px/s; `pierce`: it passes through heretics (each hit once) and only a wall, the shrine or its reach
## stops it. Returns the shot.
## M9c: `owner_slot` = the shooter's session slot (its event names it).
func skill_shot(p: Player, item: StringName, aim: int, damage: int, reach: float, speed: float, pierce: bool,
		owner_slot: int = 255) -> Shot:
	var life: int = ceili(reach / speed * Config.NET_TICK_RATE) if speed > 0.0 else 0
	var s: Shot = _let_go(p, Combat.Kind.ARROW, item, _off_wall(p, aim, reach), damage, speed, life, owner_slot)
	s.pierce = pierce
	count("skill_shots")
	return s


## The paladin's taunt (M9a): every live heretic within `radius` px of player `p`'s feet, not walking home, with nothing
## blocking between their body points, is forced onto `p` for `ticks` (pick_target, threat_on) and `p`'s threat on it goes
## Config.TAUNT_THREAT_MARGIN above its top. Shows a taunt burst. Returns how many it taunted.
func taunt(p: Player, radius: float, ticks: int) -> int:
	var n: int = 0
	var pid: int = p.get_instance_id()
	for h: HereticSim in heretics:
		if not h.alive() or h.state == HereticSim.State.RETURN or h.pos.distance_to(p.sim_position) > radius:
			continue
		if not Combat.line_clear(data, Combat.body_point(h.pos), Combat.body_point(p.sim_position)):
			continue
		pull(h, pid, ticks)
		n += 1
	if boss != null:
		n += boss.taunt(p, radius, ticks)  # M12a: the boss too (the taunt works on it at full length)
	add_burst(BurstKind.TAUNT, p.sim_position, radius, pid, pid)
	count("taunts")
	count("taunted", n)
	return n


## Heretic `h` goes for the player with node instance id `pid` for `ticks`, whose threat on it goes on top.
func pull(h: HereticSim, pid: int, ticks: int) -> void:
	h.taunt_by = pid
	h.taunt_ticks = ticks
	h.look_now = true  # R85
	if h.elite:
		h.met[pid] = true
	Collection.deed_by(pid, &"taunt", 1, h)
	if threat_on:
		h.threat[pid] = h.top_threat() + Config.TAUNT_THREAT_MARGIN


## The miner's ground slam (M9a): every live heretic within `radius` px of player `p`'s feet with nothing blocking between their
## body points takes `damage` (hit_heretic: the M4 stagger rule, threat) and, still alive, is pushed `push` px straight away from
## `p` (_push). No world edit. Shows a slam burst. Returns how many it hit.
func slam(p: Player, radius: float, damage: int, push: float) -> int:
	var n: int = 0
	striking = HereticSim.Struck.HAND_SKILL
	for h: HereticSim in heretics:
		if not h.open():
			continue
		var d: Vector2 = h.pos - p.sim_position
		if d.length() > radius or not Combat.line_clear(data, Combat.body_point(p.sim_position), Combat.body_point(h.pos)):
			continue
		hit_heretic(h, damage, p.get_instance_id())
		Collection.deed(p, &"slam", 1, h)
		n += 1
		if h.alive() and push > 0.0:
			var away: Vector2 = d.normalized() if d.length_squared() > 0.0001 else Vector2(PlayerSim.facing_vector(p.facing))
			shove(h, away, push, damage, p.get_instance_id())
	for c: CreatureSim in hunted():  # M11a
		var to: Vector2 = c.pos - p.sim_position
		if not c.alive() or to.length() > radius or not Combat.line_clear(data, Combat.body_point(p.sim_position), Combat.body_point(c.pos)):
			continue
		if not creature_open(c, p.get_instance_id()):
			continue
		hit_creature(c, damage, p.get_instance_id())
		n += 1
		if c.alive() and push > 0.0:
			shove_creature(c, to.normalized() if to.length_squared() > 0.0001 else Vector2(PlayerSim.facing_vector(p.facing)), push, damage, p.get_instance_id())
	if boss != null:
		if boss.in_circle(p.sim_position, radius):
			boss.hit(damage, p.get_instance_id())  # M12a: no push (Config.BOSS_PUSHABLE off)
			Collection.deed(p, &"slam", 1, boss.sim)
			n += 1
			if Config.BOSS_PUSHABLE and boss.sim.alive():
				boss.sim.pos += (boss.sim.pos - p.sim_position).normalized() * push
		for i: int in boss.pillars_in_circle(p.sim_position, radius):
			boss.blow(i, p.get_instance_id(), BossFight.miner_blow(p, &""))
	striking = HereticSim.Struck.AFAR
	add_burst(BurstKind.SLAM, p.sim_position, radius, 0, p.get_instance_id())
	count("slams")
	count("slam_hits", n)
	return n


## 2-1b: a basic weapon hit's knockback (Config.HIT_PUSH_PX, enemies only): heretic `h`, still alive, is pushed `away` (any length;
## `fallback` when it is zero: the swing's or shot's direction) like the slam's push (_push: walls and the light stop it).
func knock_heretic(h: HereticSim, away: Vector2, fallback: Vector2) -> void:
	if Config.HIT_PUSH_PX <= 0.0 or not h.alive():
		return
	if _push(h, away.normalized() if away.length_squared() > 0.0001 else fallback, Config.HIT_PUSH_PX, false) > 0.0:
		count("knocked")


## 2-1b: the same for creature `c` (Creatures.push) hit by the player with node instance id `by`: never a rare creature shut out to
## them (Creatures.shut_out: only the archer's blows touch one).
func knock_creature(c: CreatureSim, away: Vector2, fallback: Vector2, by: int) -> void:
	if Config.HIT_PUSH_PX <= 0.0 or not c.alive() or Creatures.shut_out(c, by):
		return
	herd.push(c, away.normalized() if away.length_squared() > 0.0001 else fallback, Config.HIT_PUSH_PX)
	count("knocked")


## M9a: moves heretic `h` up to `dist` px along unit vector `dir`, a px at a time, stopping where its feet could not stand
## (Movement.can_stand: walls, faces, blocking placeables, the map's edge) or (unless Config.HERETIC_ENTERS_LIGHT) would touch the
## light. Returns how far it went.
func _push(h: HereticSim, dir: Vector2, dist: float, counted: bool = true) -> float:
	var gone: float = 0.0
	if h.rooted() or h.gone() or h.devout and h.praying:
		return gone  # R75: grown into the ground; a procession's priest at his prayer
	var steps: int = ceili(dist)
	for i: int in steps:
		var step: float = minf(1.0, dist - gone)
		var next: Vector2 = h.pos + dir * step
		if not Movement.can_stand(data, next):
			break
		if not Config.HERETIC_ENTERS_LIGHT and not Combat.box_outside_light(data, safe, next):
			break
		h.pos = next
		gone += step
	if gone > 0.0 and counted:
		count("pushed")
	return gone


## A skill's push (_push) of live heretic `h` by its blow of `blow`: thrown against a wall it takes part of it again and reels (Config.WALL_HIT_*).
func shove(h: HereticSim, dir: Vector2, dist: float, blow: int, by: int) -> void:
	if h.rooted():
		return
	var gone: float = _push(h, dir, dist)
	if not _at_wall(h.pos, dir, dist, gone):
		return
	hit_heretic(h, _wall_blow(blow), by)
	stun_heretic(h, Config.WALL_HIT_STUN_TICKS)
	_show_walled(h.pos, dir, by, h.alive())


## shove for a creature.
func shove_creature(c: CreatureSim, dir: Vector2, dist: float, blow: int, by: int) -> void:
	var gone: float = herd.push(c, dir, dist)
	if not _at_wall(c.pos, dir, dist, gone):
		return
	var more: int = arrow_on(c, _wall_blow(blow))  # R91: only the archer throws a rare one, and what his snare could take lives
	if more > 0:
		hit_creature(c, more, by)
	herd.stun(c, Config.WALL_HIT_STUN_TICKS)
	_show_walled(c.pos, dir, by, c.alive())


## Whether what was pushed `dist` px along `dir`, went only `gone` and stands at `at` now was held by something that stops a shot: a tile its feet would
## have stepped into, or the map's edge. Water, the light and a beast's own ground are no wall, whatever stands behind them.
func _at_wall(at: Vector2, dir: Vector2, dist: float, gone: float) -> bool:
	if Config.WALL_HIT_PCT <= 0 or dist <= 0.0 or gone >= dist / 2.0:
		return false
	var box: Rect2 = Movement.feet_box(at + dir * minf(1.0, dist - gone))  # the step it did not take, summed as _push and Creatures.push do
	if not Movement.move_bounds(data).encloses(box):
		return true
	return Movement.blocked_cells(data, box).any(func(c: Vector2i) -> bool: return Combat.blocks_line(data, c) and Movement.stands_in(data, c, box))


static func _wall_blow(blow: int) -> int:
	return maxi(blow * Config.WALL_HIT_PCT / 100, 1)


## What stops it cracks where it struck (the heavy strike's split stone, towards the wall), and stars stand over one that lives.
func _show_walled(at: Vector2, dir: Vector2, by: int, lives: bool) -> void:
	var crack: Burst = add_burst(BurstKind.HEAVY, at, Config.WALL_HIT_SHOW_PX, 0, by)
	crack.aim = Combat.aim_code(dir)
	crack.walled = true
	if lives:
		add_burst(BurstKind.DAZE, at, Config.SKILL_HEAL_SHOW_RADIUS_PX, 0, by)
	count("walled")


## M9a: shows a skill's burst of `kind` at feet `pos` reaching `radius` px (CombatView), following the player with node instance
## id `follow` (0 = it stays). Returns it. M9c: `owner` = who made it (node instance id; its event names that player's slot).
func add_burst(kind: int, pos: Vector2, radius: float, follow: int = 0, owner: int = 0) -> Burst:
	var b: Burst = Burst.new()
	b.id = next_id
	next_id += 1
	b.kind = kind
	b.pos = pos
	b.radius = radius
	b.follow_id = follow
	b.owner_id = owner
	bursts.append(b)
	return b


## M9a: the bursts age a tick (gone after Config.SKILL_BURST_TICKS) and follow their player.
func _age_bursts(players: Array[Player]) -> void:
	var showing: Array[Burst] = []
	for b: Burst in bursts:
		b.age += 1
		if b.follow_id != 0:
			for q: Player in players:
				if q.get_instance_id() == b.follow_id:
					b.pos = q.sim_position
		if b.age < Config.SKILL_BURST_TICKS:
			showing.append(b)
	bursts = showing


# --- M9b: the weapon skills and signatures that work here -----------------------------------------------------

## M9b: heretic `h`'s walking speed now (Config.HERETIC_SPEED, less its slow while slowed). 2-3: its kind's (the knife's = HERETIC_SPEED).
static func heretic_speed(h: HereticSim) -> float:
	if not h.slowed():
		return h.base_speed()
	return h.base_speed() * float(100 - clampi(h.slow_pct, 0, 100)) / 100.0


## M9b (Config.SKILL_STUN_CANCELS_ATTACK): stuns live heretic `h` for `ticks` (a second stun keeps the longer). An attack under way
## is cancelled (no knife; the attack cooldown follows, as after a swing) and a stagger ends, so it stands still exactly the stun's
## time and then chases again (or idles / walks home as it was). Returns whether it is stunned.
func stun_heretic(h: HereticSim, ticks: int) -> bool:
	if not h.open() or ticks <= 0:
		return false
	if h.state == HereticSim.State.ATTACK and Config.SKILL_STUN_CANCELS_ATTACK:
		h.state = HereticSim.State.CHASE if h.has_target else HereticSim.State.IDLE
		h.state_ticks = 0
		h.cooldown = h.cooldown_ticks()
		count("attacks_stunned")
	elif h.state == HereticSim.State.HURT:
		h.state = HereticSim.State.CHASE if h.has_target else HereticSim.State.IDLE
		h.state_ticks = 0
	h.stun_ticks = maxi(h.stun_ticks, maxi(ticks, h.rest_left()))  # a short one does not cut a hound's rest
	h.by_talent = false
	h.walking = false
	h.lunged = false  # R75: no landing left to show after it (the cooldown stands still meanwhile)
	count("stunned")
	return true


## M9b: slows live heretic `h` by `pct` percent of its walking speed for `ticks` (with one that runs: Slow.add). Returns whether it is slowed.
func slow_heretic(h: HereticSim, pct: int, ticks: int) -> bool:
	if not h.open() or pct <= 0 or ticks <= 0:
		return false
	h.slow_more(pct, ticks)
	count("slowed")
	return true


## M9b: a melee weapon skill of player `p` (the crushing blow, the heavy strike, the sweep): every live heretic within `reach` px of
## its feet inside the `arc_deg` arc around aim code `aim` with nothing blocking (Combat.melee_hits) takes `damage` (threat for
## `p`); one left alive is stunned for `stun` ticks and slowed by `slow_pct` for `slow_ticks` (0 = none). The standing shrine in
## the arc takes the damage too (like a swing: its edits go into `edits`). Shows an arc burst of `kind` (-1: none). `reels`: hit_heretic's.
## Returns the hits.
func melee_skill(p: Player, aim: int, damage: int, reach: float, arc_deg: float, stun: int, slow_pct: int, slow_ticks: int,
		kind: int, edits: Array[EditLog.WorldEdit], reels: bool = true) -> int:
	var dir: Vector2 = Combat.aim_vector(aim)
	var n: int = 0
	striking = HereticSim.Struck.HAND_SKILL if kind >= 0 else HereticSim.Struck.BY_HAND  # a flurry's cuts come one upon another
	for h: HereticSim in heretics:
		if not h.open():
			continue
		var leaping: bool = kind == BurstKind.SWEEP and h.kind == HereticSim.HOUND and h.state == HereticSim.State.ATTACK \
			and Combat.melee_hits(data, p.sim_position, dir, h.pos, maxf(reach, Config.SWEEP_TRIPS_HOUND_PX), arc_deg)
		var met: bool = _blow_meets(p, dir, h.pos, h.trail, reach, arc_deg)
		if met:
			hit_heretic(h, damage, p.get_instance_id(), reels)
			n += 1
		if leaping and h.alive() and stun_heretic(h, Config.SWEEP_TRIPS_HOUND_TICKS):
			count("hounds_tripped")
		if met and h.alive():
			stun_heretic(h, stun)
			slow_heretic(h, slow_pct, slow_ticks)
			if kind == BurstKind.SWEEP and not (h.kind == HereticSim.HOUND and h.stunned()):  # one that was tripped lies there
				var off: Vector2 = h.pos - p.sim_position
				_push(h, off.normalized() if off.length_squared() > 0.0001 else dir, Skills.num_f(Skills.SWEEP, "push_px"))
	foes_met = n
	for c: CreatureSim in hunted():  # M11a: its stun and slow too (Creatures.stun, slow; a dead one takes neither)
		if not c.alive() or not _blow_meets(p, dir, c.pos, c.trail, reach, arc_deg):
			continue
		if not creature_open(c, p.get_instance_id()):
			continue
		hit_creature(c, damage, p.get_instance_id())
		n += 1
		herd.stun(c, stun)
		herd.slow(c, slow_pct, slow_ticks)
	if boss != null:
		if boss.melee(p, dir, reach, arc_deg, damage, BossFight.miner_blow(p, &"")) > 0:
			n += 1  # M12a: its stun and slow shortened (BossFight.stun, slow)
			foes_met += 1
			boss.stun(stun, p.get_instance_id())
			boss.slow(slow_pct, slow_ticks)
		edits.append_array(boss.take_edits())
	var rect: Rect2i = shrine_rect()
	if rect.has_area() and Combat.melee_hits_rect(data, p.sim_position, dir, rect, reach, arc_deg, p.action_cell):
		edits.append_array(damage_shrine(damage, p.get_instance_id()))
	edits.append_array(_melee_ash_shrines(p.sim_position, dir, reach, arc_deg, damage, p.action_cell, p.get_instance_id()))  # 2-3
	striking = HereticSim.Struck.AFAR
	if kind >= 0:
		show_arc(kind, p, aim, reach, arc_deg)
	count("skill_melee")
	count("skill_melee_hits", n)
	return n


## The burst of a blow of player `p` along aim code `aim`.
func show_arc(kind: int, p: Player, aim: int, reach: float, arc_deg: float) -> void:
	var b: Burst = add_burst(kind, p.sim_position, reach, 0, p.get_instance_id())
	b.aim = posmod(aim, Combat.AIM_STEPS)
	b.arc_deg = arc_deg


## M9b: the archer's fan shot: `arrows` ordinary arrows of player `p` (Combat.Kind.ARROW: each stops at the first heretic, a wall or
## the shrine) along aim code `aim` and `spread` aim codes apart around it, `damage` each, flying `reach` px at `speed`. Returns
## them (the middle one along `aim`).
## M9c: `owner_slot` = the shooter's session slot (the arrows' events name it).
func fan_shot(p: Player, item: StringName, aim: int, damage: int, arrows: int, spread: int, reach: float,
		speed: float, owner_slot: int = 255) -> Array[Shot]:
	var out: Array[Shot] = []
	var life: int = ceili(reach / speed * Config.NET_TICK_RATE) if speed > 0.0 else 0
	var mid: int = _off_wall(p, aim, reach)  # the fan turns as one
	for offset: int in fan_of(arrows, spread):
		out.append(_let_go(p, Combat.Kind.ARROW, item, mid + offset, damage, speed, life, owner_slot))
	count("fan_shots")
	return out


## How far (aim steps) each arrow of a fan is turned from its middle.
static func fan_of(arrows: int, spread: int) -> Array[int]:
	var out: Array[int] = []
	for i: int in arrows:
		out.append((2 * i - (arrows - 1)) * spread / 2)
	return out


## M9b: whether live heretic `h` is in a circle of `radius` px around ground point `at`: its feet within the radius and nothing
## blocking between `at` and its body point (the holy burst, the strikes). Audit 1211: from `at`'s body point (Combat.ground_clear).
func in_circle(at: Vector2, radius: float, h: HereticSim) -> bool:
	return h.open() and h.pos.distance_to(at) <= radius and Combat.ground_clear(data, at, h.pos)


## M9b: the cleric's holy burst (at once): every live heretic in the circle of `radius` around `at` (in_circle) takes `damage`
## (threat for player `p`). Shows a burst of `kind`. Returns the hits.
func area_hit(p: Player, at: Vector2, radius: float, damage: int, kind: int) -> int:
	var n: int = 0
	striking = HereticSim.Struck.AFAR_SKILL
	striking_from = at
	for h: HereticSim in heretics:
		if in_circle(at, radius, h):
			hit_heretic(h, damage, p.get_instance_id())
			if kind == BurstKind.HOLY:
				Collection.deed(p, &"burst", 1, h)
			n += 1
	foes_met = n
	for c: CreatureSim in hunted():  # M11a
		if creature_in_circle(at, radius, c) and creature_open(c, p.get_instance_id()):
			hit_creature(c, damage, p.get_instance_id())
			n += 1
	if boss != null and boss.in_circle(at, radius):
		boss.hit(damage, p.get_instance_id())  # M12a
		if kind == BurstKind.HOLY:
			Collection.deed(p, &"burst", 1, boss.sim)
		n += 1
		foes_met += 1
	striking = HereticSim.Struck.AFAR
	striking_from = Vector2.INF
	add_burst(kind, at, radius, 0, p.get_instance_id())
	count("area_hits", n)
	return n


## A big blow of player `by` (0: a foe's fire) came down on the circle of `radius` round `at`: the roof feels it.
func shake(at: Vector2, radius: float, by: int) -> void:
	if roof != null:
		roof.shake(self, at, radius, by)


## M9b: a strike of `kind` (StrikeKind) by the player with node instance id `owner` on the circle of `radius` around `at`, landing
## `delay` ticks from now (Strike). Returns it.
func add_strike(kind: int, at: Vector2, radius: float, delay: int, damage: int, stun: int, owner: int) -> Strike:
	var s: Strike = Strike.new()
	s.id = next_id
	next_id += 1
	s.kind = kind
	s.pos = at
	s.radius = radius
	s.delay = maxi(delay, 0)
	s.damage = damage
	s.stun_ticks = stun
	s.owner_id = owner
	strikes.append(s)
	count("strikes")
	if s.delay == 0:
		_land_strike(s)
		strikes.erase(s)
	return s


## M9b: the strikes count down; one whose delay is up lands (_land_strike) and leaves the list.
func _step_strikes() -> void:
	if strikes.is_empty():
		return
	var waiting: Array[Strike] = []
	for s: Strike in strikes:
		s.age += 1
		if s.age >= s.delay:
			_land_strike(s)
		else:
			waiting.append(s)
	strikes = waiting


## M9b: strike `s` lands: every live heretic in its circle (in_circle) takes its damage (threat for its owner) and, left alive, its
## stun. Shows the landing's burst (the rain's or the rocks' ring).
func _land_strike(s: Strike) -> void:
	s.landed = true
	striking = HereticSim.Struck.SIGNATURE
	striking_from = s.pos
	for h: HereticSim in heretics:
		if in_circle(s.pos, s.radius, h):
			var charging: bool = s.kind == StrikeKind.ROCKS and rocks_daze(h)  # 2-3 R73: before the hit cancels the charge
			hit_heretic(h, s.damage, s.owner_id)
			s.hits += 1
			if h.alive():
				if charging:
					stun_heretic(h, maxi(s.stun_ticks, h.num_i("wall_stun")))
					add_burst(BurstKind.DAZE, h.pos, Config.SKILL_HEAL_SHOW_RADIUS_PX, 0, s.owner_id)
					count("rocks_dazed")
				else:
					stun_heretic(h, s.stun_ticks)
	for c: CreatureSim in hunted():  # M11a
		if creature_in_circle(s.pos, s.radius, c) and creature_open(c, s.owner_id):
			hit_creature(c, arrow_on(c, s.damage) if s.kind == StrikeKind.ARROWS else s.damage, s.owner_id)
			s.hits += 1
			herd.stun(c, s.stun_ticks)
	if boss != null:
		if boss.in_circle(s.pos, s.radius):
			boss.hit(s.damage, s.owner_id)  # M12a: and the rocks' stun, shortened
			s.hits += 1
			boss.stun(s.stun_ticks, s.owner_id)
		if s.kind == StrikeKind.ROCKS:
			for i: int in boss.pillars_in_circle(s.pos, s.radius):
				boss.blow(i, s.owner_id, BossFight.miner_blow(Creatures._player_of(s.owner_id), &""))
	striking = HereticSim.Struck.AFAR
	striking_from = Vector2.INF
	add_burst(BurstKind.RAIN if s.kind == StrikeKind.ARROWS else BurstKind.ROCKS, s.pos, s.radius, 0, s.owner_id)
	shake(s.pos, s.radius, s.owner_id)
	count("strikes_landed")
	count("strike_hits", s.hits)


## M9b: a healing zone of `kind` (ZoneKind) by the player with node instance id `owner` (Zone): around `at`, following the player
## with node instance id `follow` (0 = it stays). Returns it.
func add_zone(kind: int, at: Vector2, radius: float, duration: int, interval: int, heal: int, owner: int, follow: int = 0) -> Zone:
	var z: Zone = Zone.new()
	z.id = next_id
	next_id += 1
	z.kind = kind
	z.pos = at
	z.radius = radius
	z.duration = maxi(duration, 0)
	z.interval = maxi(interval, 1)
	z.heal = heal
	z.owner_id = owner
	z.follow_id = follow
	zones.append(z)
	count("zones")
	return z


## M9b: the zones age a tick: one that follows a player moves with it (and ends when that player is down, dead or no longer here),
## every `interval` ticks one heals the players up inside it (_pulse), and one past its duration ends.
func _step_zones(players: Array[Player]) -> void:
	if zones.is_empty():
		return
	var lasting: Array[Zone] = []
	for z: Zone in zones:
		z.age += 1
		if z.follow_id != 0:
			var by: Player = null
			for q: Player in players:
				if q.get_instance_id() == z.follow_id:
					by = q
			if by == null or not by.vitals.alive():
				z.done = true
				count("zones_broken")
				if logging and z.announced:
					shot_events.append(zone_end_event(z))  # M9c: a client ends it there too
				continue
			z.pos = by.sim_position
		if z.age % z.interval == 0:
			_pulse(z, players)
		if z.age >= z.duration:
			z.done = true
		else:
			lasting.append(z)
	zones = lasting


## M9b: one pulse of zone `z`: every player up whose feet are within its radius gets its heal (Player.heal_hp: never past the
## maximum); what it healed is threat for its owner (heal_threat, the M9a rule) and shows the heal's sparks over that player.
func _pulse(z: Zone, players: Array[Player]) -> void:
	z.pulses += 1
	for p: Player in players:
		if not p.vitals.alive() or p.sim_position.distance_to(z.pos) > z.radius:
			continue
		var gained: int = p.heal_hp(z.heal)
		if gained <= 0:
			continue
		z.healed += gained
		count("zone_healed", gained)
		Collection.deed_by(z.owner_id, &"heal", gained)
		heal_threat(z.owner_id, p, gained, players)
		add_burst(BurstKind.HEAL, p.sim_position, Config.SKILL_HEAL_SHOW_RADIUS_PX, p.get_instance_id(), z.owner_id)


# --- M9c: the skill events a session's clients draw ------------------------------------------------------------

## M9c: the session slot of the player with node instance id `id` (NetProtocol.NO_SLOT when the host gave none: offline).
func slot_of(id: int) -> int:
	return slots.get(id, NetProtocol.NO_SLOT)


## M9c: the event of burst `b` at host tick `now`: it showed age 0 at `now - b.age` (a burst made by a frame was aged by this tick's
## step already, one made in the step was not: either way a client's age at a host tick is the host's at that tick).
func burst_event(b: Burst) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.BURST
	e.id = b.id
	e.sub = b.kind
	e.flags = NetProtocol.BURST_BLOW if b.blow else NetProtocol.BURST_WALLED if b.walled else 0
	e.owner = slot_of(b.owner_id)
	e.follow = slot_of(b.follow_id) if b.follow_id != 0 else NetProtocol.NO_SLOT
	e.tick = now - b.age
	e.pos = b.pos
	e.radius = b.radius
	e.aim = b.aim
	e.arc_deg = b.arc_deg
	return e


## M9c: the event of strike `s` (it lands when a client's age of it reaches its delay, like the host's).
func strike_event(s: Strike) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.STRIKE
	e.id = s.id
	e.sub = s.kind
	e.owner = slot_of(s.owner_id)
	e.tick = now - s.age
	e.pos = s.pos
	e.radius = s.radius
	e.ticks = s.delay
	return e


## M9c: the event of zone `z` (its first point: a zone that follows its caster is drawn around that player on the client).
func zone_event(z: Zone) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.ZONE
	e.id = z.id
	e.sub = z.kind
	e.owner = slot_of(z.owner_id)
	e.follow = slot_of(z.follow_id) if z.follow_id != 0 else NetProtocol.NO_SLOT
	e.tick = now - z.age
	e.pos = z.pos
	e.radius = z.radius
	e.ticks = z.duration
	return e


## M9c: the early end of zone `z` (now).
func zone_end_event(z: Zone) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.ZONE_END
	e.id = z.id
	e.tick = now
	return e


## M9c: the bursts, strikes and zones not announced yet go into `shot_events` (the host calls it at the end of its tick, after
## the step, logging on); each goes out once. A burst that is already gone (made and over within the tick) is not sent.
func announce_skill_events() -> void:
	if not logging:
		return
	for b: Burst in bursts:
		if not b.announced:
			b.announced = true
			shot_events.append(burst_event(b))
	for s: Strike in strikes:
		if not s.announced:
			s.announced = true
			shot_events.append(strike_event(s))
	for c: ChoiceCasts.Cast in casts.list:
		if not c.announced:
			c.announced = true
			shot_events.append(ChoiceCasts.event(c, slot_of(c.owner_id), now))
	for z: Zone in zones:
		if not z.announced:
			z.announced = true
			shot_events.append(zone_event(z))


## M9c: what a player arriving on this map needs to draw what still shows (a late joiner, a map entry): every burst, strike and
## zone there now, as events with the ticks they showed age 0.
func skill_snapshot_events() -> Array[NetProtocol.ShotEvent]:
	var out: Array[NetProtocol.ShotEvent] = []
	for b: Burst in bursts:
		out.append(burst_event(b))
	for s: Strike in strikes:
		out.append(strike_event(s))
	for z: Zone in zones:
		out.append(zone_event(z))
	if roof != null:
		for site: Vector2i in roof.falls:
			out.append(roof.event(site, now))
	for c: ChoiceCasts.Cast in casts.list:
		out.append(ChoiceCasts.event(c, slot_of(c.owner_id), now))
	return out


## M9c: the guardian oath warded `players` (each with its ward now: grouped by percent and time, one event per group), with
## logging on: their clients draw the shield over them.
func note_ward(players: Array[Player]) -> void:
	if not logging:
		return
	for e: NetProtocol.ShotEvent in ward_events(players, now):
		shot_events.append(e)


## M9c: the ward events of `players` at host tick `tick` (their wards as they are then; those without one are left out). Players
## with the same percent and ticks left share one event (their slots as bits). The host's late-join snapshot uses it too.
func ward_events(players: Array[Player], tick: int) -> Array[NetProtocol.ShotEvent]:
	var by: Dictionary[Vector2i, int] = {}
	for q: Player in players:
		var slot: int = slot_of(q.get_instance_id())
		if q.skills.warded() and slot != NetProtocol.NO_SLOT:
			var key: Vector2i = Vector2i(q.skills.ward_pct, q.skills.ward_ticks)
			var mask: int = by.get(key, 0)
			by[key] = mask | (1 << slot)
	var out: Array[NetProtocol.ShotEvent] = []
	for key: Vector2i in by:
		var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
		e.kind = NetProtocol.ShotEvent.Kind.WARD
		e.slots = by[key]
		e.tick = tick
		e.pct = key.x
		e.ticks = key.y
		out.append(e)
	return out


## A weapon's shot `s` struck foe `foe` at `at`: whether it flies on (ThirdHit; what it meets behind is no blow of its own).
func _third(s: Shot, foe: int, at: Vector2) -> bool:
	if s.through != 0 or not third.met(s.owner_id, s.of_three) or not third.shot(s, foe, at):
		return false
	s.through = foe
	return true


func _step_shot(s: Shot, players: Array[Player]) -> Array[EditLog.WorldEdit]:
	var edits: Array[EditLog.WorldEdit] = []
	if s.done:
		return edits
	var dist: float = s.speed / Config.NET_TICK_RATE
	var steps: int = maxi(ceili(dist / Config.SHOT_STEP_PX), 1)
	var rect: Rect2i = shrine_rect()
	var beside: Array[Rect2i] = shrines_by(s.pos, Config.SHRINE_SHOT_PX + dist)
	for i: int in steps:
		var from: Vector2 = s.pos
		s.pos += s.dir * (dist / steps)
		var c: Vector2i = Aim.cell_of(s.pos)
		# M4-fix: every tile the step passes through counts (an exact grid walk, like line of sight), not
		# just the tile under the new point: a shot no longer slips between two walls touching at a corner.
		var cells: Array[Vector2i] = [c]
		if c != Aim.cell_of(from):
			cells = Combat.cells_on_line(from, s.pos)
		var why: String = ""
		var pillar: int = -1
		var ash: int = -1
		for cc: Vector2i in cells:
			if rect.has_area() and rect.has_point(cc):
				why = "shrine"
			elif spreading() and spread.shrine_at(cc) >= 0:
				why = "shrine"  # 2-3: a small heretic shrine (before blocks_line: it blocks like a wall)
				ash = spread.shrine_at(cc)
			elif boss != null and boss.pillar_at(cc) >= 0:
				why = "pillar"  # M12a: a shot is never the miner's blow: the refused mark
				pillar = boss.pillar_at(cc)
			elif Combat.stops(data, cc, from, s.pos):
				why = "wall"
			if not why.is_empty():
				if cc != c:
					s.pos = from  # a tile the step crossed between its two points: it stops before it
				break
		if why.is_empty() and not beside.is_empty():
			var by: Rect2i = shrine_beside(beside, s.pos, s.dir, s.left * dist, s.through)
			if by.has_area():
				why = "shrine"
				ash = spread.shrine_at(by.position) if spreading() else -1
		if why == "shrine":
			var on_shrine: int = Element.blow(s.damage, s.element, Element.Foe.SHRINE)
			edits.append_array(damage_ash_shrine(ash, on_shrine, s.owner_id) if ash >= 0 else damage_shrine(on_shrine, s.owner_id))
			_stop(s, "shrine")
			return edits
		if why == "pillar":
			boss.blow(pillar, s.owner_id, false)
			_stop(s, "pillar")
			return edits
		if why == "wall":
			_stop(s, "wall")
			return edits
		if s.pierce:
			# M9a: the piercing arrow hits every heretic its drawn point is inside, each once, and flies on.
			for ph: HereticSim in heretics:
				if ph.open() and not s.pierced.has(ph.id) and Combat.shot_hits_body(s.pos, ph.pos) and _gets_at(s.pos, ph.pos):
					s.pierced[ph.id] = true
					pierce_shield(ph)  # 2-3 R73: the piercing arrow goes through a priest's shield and breaks it
					hit_heretic(ph, s.damage, s.owner_id, true, Config.PIERCE_BREAKS_SHIELD)
					count("pierce_hits")
			for pc: CreatureSim in hunted():  # M11a: a creature too, each once
				if pc.alive() and not s.pierced.has(-pc.id) and Creatures.shot_hits(s.pos, pc) and _gets_at(s.pos, pc.pos):
					s.pierced[-pc.id] = true
					hit_creature(pc, arrow_on(pc, s.damage), s.owner_id)
					count("pierce_hits")
			if boss != null and not s.pierced.has(BossFight.PIERCE_KEY) and boss.shot_hits(s.pos):
				s.pierced[BossFight.PIERCE_KEY] = true  # M12a: the boss too, once
				boss.hit(s.damage, s.owner_id)
				count("pierce_hits")
			continue
		var h: HereticSim = heretic_at(s.pos, s.through, true)
		if h != null:
			hit_heretic(h, Element.blow(s.damage, s.element, Element.Foe.HERETIC), s.owner_id)
			_quell_from(s, players)
			if not Skills.ALL.has(s.item):
				knock_heretic(h, s.dir, s.dir)  # 2-1b: a weapon's arrow or bolt, not a skill's
				if _third(s, h.get_instance_id(), h.pos):
					continue
			_stop(s, "heretic")
			return edits
		var cr: CreatureSim = creature_at(s.pos, s.through, true)  # M11a
		if cr != null:
			var deals: int = Element.blow(s.plain if cr.rare() and s.plain > 0 else s.damage, s.element, Element.foe_of(cr))
			hit_creature(cr, arrow_on(cr, deals) if s.kind == Combat.Kind.ARROW else deals, s.owner_id)
			_quell_from(s, players)
			if not Skills.ALL.has(s.item):
				knock_creature(cr, s.dir, s.dir, s.owner_id)  # 2-1b
				if not cr.rare() and _third(s, cr.get_instance_id(), cr.pos):
					continue
			_stop(s, "creature")
			return edits
		if boss != null and boss.shot_hits(s.pos):
			boss.hit(Element.blow(s.damage, s.element, Element.Foe.BOSS), s.owner_id)  # M12a
			_quell_from(s, players)
			if not Skills.ALL.has(s.item) and s.through == 0:
				third.met(s.owner_id, s.of_three)
			_stop(s, "boss")
			return edits
		if Config.FRIENDLY_FIRE:
			for o: Player in players:
				if o.get_instance_id() != s.owner_id and o.vitals.alive() and Combat.shot_hits_body(s.pos, o.sim_position):
					o.take_hit(s.damage)
					_stop(s, "player")
					return edits
	s.left -= 1
	if s.left <= 0:
		_stop(s, "spent")
	return edits


func _stop(s: Shot, why: String) -> void:
	s.done = true
	s.stopped_by = why
	count("shot_" + why)
	if logging:
		var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
		e.kind = NetProtocol.ShotEvent.Kind.END
		e.id = s.id
		e.tick = now
		e.pos = s.pos
		e.why = maxi(NetProtocol.SHOT_STOPS.find(why), 0)
		shot_events.append(e)


## M4b: the heretics as the host sends them at tick `tick` (lowest id first, NetProtocol.enemy_of).
func enemy_states(tick: int) -> Array[NetProtocol.EnemyState]:
	var out: Array[NetProtocol.EnemyState] = []
	for h: HereticSim in heretics:
		out.append(NetProtocol.enemy_of(h, tick))
	out.sort_custom(func(a: NetProtocol.EnemyState, b: NetProtocol.EnemyState) -> bool: return a.id < b.id)
	return out


## M4b: the standing shrine's hit points as sent (0 when none stands).
func shrine_hp_now() -> int:
	return shrine_hp if shrine_rect().has_area() else 0


## M4b: anything fighting on this map (a heretic not idle at home, a shot in flight): the traffic counts
## it as a fight.
func fighting() -> bool:
	if not shots.is_empty() or not flasks.is_empty() or not splashes.is_empty() or not strikes.is_empty() or not zones.is_empty() \
			or foe_things():
		return true
	for h: HereticSim in heretics:
		if h.state != HereticSim.State.IDLE or h.walking:
			return true
	return boss != null and boss.fighting()


## 2-4a: a heretics' thing in the air or on the ground (a bolt, a spit, a firebomb's bottle, burning ground, a corruption pool).
func foe_things() -> bool:
	return not (bolts.is_empty() and spits.is_empty() and bombs.is_empty() and fires.is_empty() and pools.is_empty())


## 2-4a: what a client that comes to this map now has to be told of the heretics' things, each with its original start: the ground first (a
## full message keeps the first 255 events), then the bolts, spits and bottles in the air, then every small shrine standing hurt.
func foe_snapshot_events(tick: int) -> Array[NetProtocol.ShotEvent]:
	var out: Array[NetProtocol.ShotEvent] = []
	for fire: Fire in fires:
		out.append(NetProtocol.ground_of(fire, NetProtocol.Ground.FIRE))
	for pool: Fire in pools:
		out.append(NetProtocol.pool_of(pool))
	for b: BossFight.Bolt in bolts:
		out.append(NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.BOLT))
	for b: BossFight.Bolt in spits:
		out.append(NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.SPIT))
	for f: Flask in bombs:
		out.append(NetProtocol.foe_bomb_of(f))
	if spreading():
		for i: int in spread.standing_shrines():
			if spread.sources[i].hp < Config.ASH_SHRINE_HP:
				out.append(NetProtocol.ash_shrine_of(spread.sources[i], tick))
	return out


# --- the shrine ----------------------------------------------------------------------------------

## Damage on the standing shrine (● §3.0: anyone destroys a corruption source by combat). At 0 it
## breaks: its footprint becomes WorldData.PLACEABLE_SHRINE_BROKEN (edits).
func damage_shrine(amount: int, by: int = 0) -> Array[EditLog.WorldEdit]:
	var edits: Array[EditLog.WorldEdit] = []
	var rect: Rect2i = shrine_rect()
	if not rect.has_area() or shrine_hp <= 0:
		return edits
	shrine_hp = maxi(shrine_hp - (watch.through(rect, amount) if watch != null else amount), 0)
	if watch != null:
		watch.struck(self, rect)
	shrine_flash = Config.HIT_FLASH_TICKS
	shrine_by = by
	shrine_how = striking
	count("shrine_hits")
	if shrine_hp > 0:
		return edits
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(x, y), WorldData.PLACEABLE_SHRINE_BROKEN))
	count("shrine_broken")
	return edits


## 2-3: this map has the corruption spread's shrines to hit (`spread` on this map's data).
func spreading() -> bool:
	return spread != null and spread.data == data


## 2-3: damage on the spread's standing shrine `i` (CorruptionSpread.damage: at 0 its tile becomes PLACEABLE_ASH_SHRINE_BROKEN, the edits).
func damage_ash_shrine(i: int, amount: int, by: int = 0) -> Array[EditLog.WorldEdit]:
	if not spreading():
		return [] as Array[EditLog.WorldEdit]
	var before: int = spread.stat("shrine_hits")
	var edits: Array[EditLog.WorldEdit] = spread.damage(i, watch.through(spread.sources[i].rect, amount) if watch != null else amount)
	if spread.stat("shrine_hits") > before:
		spread.sources[i].struck_by = by
		spread.sources[i].struck_how = striking
		if watch != null:
			watch.struck(self, spread.sources[i].rect)
		count("ash_shrine_hits")
		if logging and edits.is_empty():
			shot_events.append(NetProtocol.ash_shrine_of(spread.sources[i], now))  # 2-4a: still standing (its break goes out as the edits)
	if not edits.is_empty():
		count("ash_shrine_broken")
	return edits


## 2-3: a melee arc from feet `from` along `dir` (`reach` px, `arc_deg`) on every standing small shrine it reaches with nothing between
## (Combat.melee_hits_rect, the dungeon shrine's rule): `amount` each. Returns the edits (a shrine breaking).
func _melee_ash_shrines(from: Vector2, dir: Vector2, reach: float, arc_deg: float, amount: int,
		marked: Vector2i = Walls.NO_CELL, by: int = 0) -> Array[EditLog.WorldEdit]:
	var edits: Array[EditLog.WorldEdit] = []
	if not spreading():
		return edits
	for i: int in spread.standing_shrines():
		if Combat.melee_hits_rect(data, from, dir, spread.sources[i].rect, reach, arc_deg, marked):
			edits.append_array(damage_ash_shrine(i, amount, by))
	return edits


# --- spawning ------------------------------------------------------------------------------------

## Whether this map spawns at all now. Breaking the dungeon's shrine stops the entrance's corruption (CorruptionSpread); its heretics
## come less often (spawn_interval).
func spawns_now() -> bool:
	return not spawn_cells.is_empty() or night_now()  # 2-3: the night comes away from the ash zones too


## 2-3 (● gameplay-design §9 R70): the surface's night (its arenas with kinds on and the surface's clock).
func night_now() -> bool:
	return kinds_on and day != null and map_id == Config.MAP_SURFACE and day.night()


func cap() -> int:
	var base: int = Config.HERETIC_CAP_SURFACE
	match map_id:
		Config.MAP_DUNGEON:
			base = Config.HERETIC_CAP_DUNGEON
		Config.MAP_DUNGEON2, Config.MAP_DUNGEON3:
			base = Config.CORRUPTED_CAP  # 2-3
	if night_now():
		base *= Config.HERETIC_NIGHT_FACTOR  # 2-3: twice as many at night
	return base * people_pct() / 100


## 2-3: ticks between two spawn tries (Config.HERETIC_SPAWN_INTERVAL_TICKS; at night HERETIC_NIGHT_FACTOR times as often; oftener with more players:
## people_pct).
func spawn_interval() -> int:
	var base: int = Config.CORRUPTED_SPAWN_INTERVAL_TICKS if map_id in [Config.MAP_DUNGEON2, Config.MAP_DUNGEON3] else Config.HERETIC_SPAWN_INTERVAL_TICKS  # R75
	if night_now():
		base /= Config.HERETIC_NIGHT_FACTOR
	if map_id == Config.MAP_DUNGEON and not shrine_rect().has_area():
		base *= Config.SHRINE_BROKEN_INTERVAL_FACTOR
	return base * 100 / people_pct()


## How many more heretics, and how much oftener, for the players on this map (percent; 100 alone).
func people_pct() -> int:
	return 100 + Config.HERETIC_PER_PLAYER_PCT * (mini(people, Config.HERETIC_PLAYERS_MAX) - 1)


## One spawn try: below the cap, a random spawn tile whose feet point (Arena.spawn_feet) can stand,
## lies wholly outside the light (game-concept §9.3: the safe radius suppresses spawns) and is at least
## Config.HERETIC_SPAWN_MIN_PLAYER_PX from every player. Returns the heretic or null.
## 2-3: at night HERETIC_NIGHT_FREE_PCT percent of the tries (and all of them with no ash zone left) look away from the ash zones
## (_try_spawn_free); with kinds on the heretic's kind and elite are rolled (_spawn_rolled).
func try_spawn(players: Array[Player]) -> HereticSim:
	if _pack_tries > 0:
		_pack_tries -= 1
		if night_now():
			return null
	if alive_heretics() >= cap() or not spawns_now():
		return null
	if night_now() and not players.is_empty() \
			and (spawn_cells.is_empty() or rng.randi_range(0, 99) < Config.HERETIC_NIGHT_FREE_PCT):
		var free: HereticSim = _try_spawn_free(players)
		if free != null or spawn_cells.is_empty():
			return free
	var within: Array[Dictionary] = []
	for attempt: int in Config.HERETIC_SPAWN_TRIES:
		var c: Vector2i = spawn_cells[rng.randi_range(0, spawn_cells.size() - 1)]
		var feet: Vector2 = spawn_feet(c)
		if stands_ok(feet, players) and _leads_away(c, players, within) and not kept_quiet(feet):  # the dear one last: it fills a room
			return _spawn_corrupted(feet, c, players, within) if map_id in [Config.MAP_DUNGEON2, Config.MAP_DUNGEON3] else _spawn_rolled(feet, c, players)
	count("spawn_misses")
	return null


## On the surface: whether a walk leads away from tile `c`, a closed door shut (_try_spawn_free's rule: ash in a walled ring, or a house the
## ash came up to). In a dungeon: whether one leads to the stairs or to someone. In a room or a wing the players walled off
## they stood for good, and once they had filled the cap nothing came anywhere else. With the stairs and everyone behind walls themselves:
## whether one leads away from it at all (_try_spawn_free's rule for the night).
## `within`: the grounds round them (_ground_of), filled by the first call of a spawn try, after an empty one that says they were looked for.
func _leads_away(c: Vector2i, players: Array[Player], within: Array[Dictionary]) -> bool:
	var none: Dictionary[Vector2i, bool] = {}
	if map_id == Config.MAP_SURFACE:
		return Building.reaches(data, c, none, {}, -1, {}, true)
	if within.is_empty():
		within.append({})
		for feet: Vector2 in [DungeonGen.arrival_point(data)] + players.map(func(p: Player) -> Vector2: return p.sim_position):
			var at: Vector2i = Aim.feet_cell(feet)
			if not within.any(func(ground: Dictionary) -> bool: return ground.has(at)) and Building.reaches(data, at, none, {}, -1, {}, true):
				within.append(_ground_of(at))
	if within.size() > 1:
		return within.any(func(ground: Dictionary) -> bool: return ground.has(c))
	return Building.reaches(data, c, none, {}, -1, {}, true)


## All the tiles a walk gets to from tile `at`, a closed door shut. Walked once and kept while nothing opens or shuts a way: it took a spawn try
## up to 9 ms in a wide dungeon. (The hits a rock has taken change nothing here.)
func _ground_of(at: Vector2i) -> Dictionary:
	var ways: int = hash([data.blocked_grid(), data.blockers])
	if ways != _grounds_ways:
		_grounds_ways = ways
		_grounds.clear()
	for ground: Dictionary in _grounds:
		if ground.has(at):
			return ground
	var seen: Dictionary[Vector2i, bool] = {}
	Building.reaches(data, at, {}, seen, data.size.x + data.size.y, {}, true)
	_grounds.append(seen)
	grounds_walked += 1
	return seen


## R75 (● §9): a spawn in the second dungeon at `feet` (tile `c`): the kind and elite rolled for its id as anywhere; a root goes on a corrupted
## tile instead (none free: a bloated one stays at `feet`), a hound brings the rest of its pack (no elites) to the free tiles round it (so a
## pack may go past the cap). `within`: _leads_away's, filled by this try. Returns the first one.
func _spawn_corrupted(feet: Vector2, c: Vector2i, players: Array[Player], within: Array[Dictionary]) -> HereticSim:
	if not kinds_on:
		return null  # nothing but the corrupted lives there
	var kind: StringName = roll_kind(next_id)
	if kind == HereticSim.ROOT:
		var ground: Vector2i = _root_cell(players, within)
		if ground == Walls.NO_CELL:
			kind = HereticSim.BLOATED
		else:
			c = ground
			feet = spawn_feet(c)
	var first: HereticSim = spawn_heretic(feet, kind, take_elite(next_id, c))
	if kind == HereticSim.HOUND:
		spawn_pack(first, players)
	return first


## R75: the other hounds of `first`'s pack (Config.HERETIC_KINDS hound `pack`, none of them an elite) on the nearest free spawn tiles round
## it (so never in boss 2's room: dungeon_spawn_cells); on the surface (R116) any free ground does. Returns how many came.
func spawn_pack(first: HereticSim, players: Array[Player]) -> int:
	var at: Vector2i = Aim.feet_cell(first.pos)
	var left: int = first.num_i("pack") - 1
	var none: Dictionary[Vector2i, bool] = {}
	var n: int = 0
	var cells: Array[Vector2i] = spawn_cells
	for r: int in range(1, 4):
		for y: int in range(-r, r + 1):
			for x: int in range(-r, r + 1):
				var c: Vector2i = at + Vector2i(x, y)
				var feet: Vector2 = spawn_feet(c)
				if n >= left or maxi(absi(x), absi(y)) != r:
					continue
				if not terrain_can_stand(data, feet) if map_id == Config.MAP_SURFACE else cells.bsearch(c) >= cells.size() or cells[cells.bsearch(c)] != c:
					continue
				if not spawn_ok(feet, players) \
						or not Combat.line_clear(data, Combat.body_point(first.pos), Combat.body_point(feet)):
					continue
				if map_id == Config.MAP_SURFACE and not Building.reaches(data, c, none, {}, -1, {}, true):
					continue  # shut in (_try_spawn_free's rule)
				spawn_heretic(feet, HereticSim.HOUND)
				n += 1
	count("packs")
	return n


## R75: a random corrupted spawn tile for a root: free, and no other live root on it or next to it (Walls.NO_CELL: none).
func _root_cell(players: Array[Player], within: Array[Dictionary]) -> Vector2i:
	var ground: Array[Vector2i] = []
	var corrupt: PackedByteArray = data.layers[WorldData.Layer.CORRUPTION]  # Purify.is_corrupted, for thousands of tiles
	var wide: int = data.size.x
	for c: Vector2i in spawn_cells:
		if corrupt[c.y * wide + c.x] != 0:
			ground.append(c)
	for attempt: int in (Config.HERETIC_SPAWN_TRIES if not ground.is_empty() else 0):
		var c: Vector2i = ground[rng.randi_range(0, ground.size() - 1)]
		var free: bool = stands_ok(spawn_feet(c), players) and _leads_away(c, players, within) and not kept_quiet(spawn_feet(c))
		for h: HereticSim in heretics:
			var d: Vector2i = Aim.feet_cell(h.pos) - c
			free = free and not (h.rooted() and h.alive() and maxi(absi(d.x), absi(d.y)) <= 1)
		if free:
			return c
	return Walls.NO_CELL


## 2-3 (night only): a spawn on any tile standable on the map's own terrain, outside the light, between HERETIC_SPAWN_MIN_PLAYER_PX and
## HERETIC_NIGHT_SPAWN_MAX_PLAYER_PX from a random player (and at least the first from every player: spawn_ok), that a walk leads away from
## (Building.reaches, a closed door shut: in a closed strip, or a house, it would stand for good and keep a place of the cap).
func _try_spawn_free(players: Array[Player]) -> HereticSim:
	var none: Dictionary[Vector2i, bool] = {}
	for attempt: int in Config.HERETIC_SPAWN_TRIES:
		var p: Player = players[rng.randi_range(0, players.size() - 1)]
		var off: Vector2 = Vector2.RIGHT.rotated(rng.randf() * TAU) \
			* rng.randf_range(Config.HERETIC_SPAWN_MIN_PLAYER_PX, Config.HERETIC_NIGHT_SPAWN_MAX_PLAYER_PX)
		var c: Vector2i = Aim.feet_cell(p.sim_position + off)
		if not data.in_bounds(c):
			continue
		var feet: Vector2 = spawn_feet(c)
		if terrain_can_stand(data, feet) and stands_ok(feet, players) and Building.reaches(data, c, none, {}, -1, {}, true) \
				and not kept_quiet(feet):
			count("night_free_spawns")
			return _spawn_rolled(feet, c, players)
	count("spawn_misses")
	return null


## 2-3: a spawned heretic at `feet` (tile `c`): kinds off, the knife (as before); on, its kind and elite rolled for its id.
func _spawn_rolled(feet: Vector2, c: Vector2i, players: Array[Player]) -> HereticSim:
	if not kinds_on:
		return spawn_heretic(feet)
	if _night_pack():
		var first: HereticSim = spawn_heretic(feet, HereticSim.HOUND)
		_pack_tries = spawn_pack(first, players)
		return first
	if pairs_on and map_id == Config.MAP_DUNGEON:
		rolled[next_id] = true
	return spawn_heretic(feet, roll_kind(next_id), take_elite(next_id, c))


## ● R116: the corrupted come up on the surface at night too: from when the second entrance opens until its saint is dead.
func hounds_by_night() -> bool:
	return night_now() and data.entrance2_open() and not WorldProgress.boss2_dead(data)


## Whether the next one to spawn is a pack (Config.NIGHT_PACK_ONE_IN, from its id like its kind) and there is room for all of it.
func _night_pack() -> bool:
	return hounds_by_night() and posmod(hash([kind_seed, next_id, 5]), Config.NIGHT_PACK_ONE_IN) == 0 \
		and alive_heretics() + roundi(HereticSim.kind_num(HereticSim.HOUND, "pack")) <= cap()


## 2-3: which Config.HERETIC_MIX row spawns here now.
func mix_key() -> String:
	if map_id == Config.MAP_DUNGEON:
		return "dungeon"
	if map_id == Config.MAP_DUNGEON2:
		return "dungeon2"
	if map_id == Config.MAP_DUNGEON3:
		return "dungeon3"
	return "surface_night" if night_now() else "surface_day"


## The heretics' kind that is here among the corrupted today (&"": none): MixedDay.
func mixed_kind() -> StringName:
	if map_id != Config.MAP_DUNGEON2:
		return &""
	var p: WorldProgress = WorldProgress.of(data) if mixed_on else null
	return mixed_as if mixed_as != &"" or p == null else MixedDay.kind_on(data.world_seed, p.day)


## The two most of those in the first dungeon are today (a key of DayPair.PAIRS; &"": none).
func day_pair() -> StringName:
	if map_id != Config.MAP_DUNGEON:
		return &""
	var p: WorldProgress = WorldProgress.of(data) if pairs_on else null
	return pair_as if pair_as != &"" or p == null else DayPair.on(data.world_seed, p.day)


## 2-3: the kind of the heretic with id `id` (Config.HERETIC_MIX by weight, from a hash of the world, the map and the id).
func roll_kind(id: int) -> StringName:
	var mix: Dictionary = Config.HERETIC_MIX.get(mix_key(), {})
	var more: StringName = mixed_kind()
	if more != &"":
		mix = mix.duplicate()
		mix[more] = MixedDay.WEIGHT
	var pair: StringName = day_pair()
	if pair != &"":
		mix = DayPair.PAIRS[pair]
	var total: int = 0
	for k: StringName in Config.HERETIC_KINDS:
		var w: int = mix.get(k, 0)
		total += maxi(w, 0)
	if total <= 0:
		return HereticSim.KNIFE
	var roll: int = posmod(hash([kind_seed, id, 1]), total)
	for k: StringName in Config.HERETIC_KINDS:
		var w: int = mix.get(k, 0)
		roll -= maxi(w, 0)
		if roll < 0:
			return k
	return HereticSim.KNIFE


## 2-3 (● §9 "정예는 지상에서는 밤에만, 던전에서는 깊은 곳에"): whether the heretic with id `id` spawning on tile `c` is an elite.
func roll_elite(id: int, c: Vector2i) -> bool:
	var pct: int = 0
	if map_id == Config.MAP_SURFACE:
		pct = Config.HERETIC_ELITE_PCT_NIGHT if night_now() else 0
	elif deep_cells().has(c):
		pct = Config.HERETIC_ELITE_PCT_DEEP
	return pct > 0 and posmod(hash([kind_seed, id, 2]), 100) < pct


## roll_elite for a heretic spawning now: an elite starts this map's rest, and one rolled during the rest comes as an ordinary one of its kind.
func take_elite(id: int, c: Vector2i) -> bool:
	if elite_rest > 0 or roamers != null and roamers.claims(self) or not roll_elite(id, c):
		return false
	elite_rest = Config.HERETIC_ELITE_REST_TICKS
	return true


## 2-3: the dungeon's tiles at least DungeonSet.elite_from walking tiles from the arrival (worked out again when its terrain
## changes, like its spawn tiles: terrain_now).
func deep_cells() -> Dictionary[Vector2i, bool]:
	if map_id == Config.MAP_SURFACE or data == null:
		return _deep_cells
	var key: int = terrain_now()
	if _deep_done and key == _deep_terrain:
		return _deep_cells
	_deep_done = true
	_deep_terrain = key
	_deep_cells.clear()
	count("deep_built")  # audit 1211 #36/#60 review: tests count the walks
	var dist: Dictionary[Vector2i, int] = arrival_distances(data)
	var from: int = DungeonSet.of(data.size).elite_from
	for c: Vector2i in dist:
		if dist[c] >= from:
			_deep_cells[c] = true
	return _deep_cells


## M7-fix: the live world decides here (the spawn tiles leave out what players built: terrain_blocked): the feet stand (no
## built wall, station or lantern under them) and are in no doorway (in_doorway: a heretic put down in an open doorway
## would keep that door from closing).
func stands_ok(feet: Vector2, players: Array[Player]) -> bool:
	if not Movement.can_stand(data, feet) or not Combat.box_outside_light(data, safe, feet) or in_doorway(data, feet):
		return false
	for p: Player in players:
		if p.sim_position.distance_to(feet) < Config.HERETIC_SPAWN_MIN_PLAYER_PX:
			return false
	return true


## The same, and nothing keeps the ground quiet.
func spawn_ok(feet: Vector2, players: Array[Player]) -> bool:
	return stands_ok(feet, players) and not kept_quiet(feet)


## ○ docs/design/foes.md "적이 생기지 않는 곳": no enemy comes up in a shelter somebody closed off, nor on the surface round the lamps of the pilgrims'
## road as far as it is lit whole from the altar outward, but for Config.SHELTER_KEEP_SURFACE_TILES round a way down (a shelter's rule): the night begins at the door. (They still walk
## there: only the altar's light keeps them out.) Nor on the chapel's floor, whose flock alone gathers there: one standing in it would keep them away; nor in the tomb's
## room until it is empty, nor in the altar's while that stands, nor in the leader's while he sleeps.
func kept_quiet(feet: Vector2) -> bool:
	return rooms_hold(feet) or lamps_hold(feet)


## The part of kept_quiet that the chapel, the tomb, the heretics' altar, their leader and the day's lantern (DayFind) do.
func rooms_hold(feet: Vector2) -> bool:
	var c: Vector2i = Aim.feet_cell(feet)
	return chapel != null and chapel.floor.has_point(c) or tomb != null and tomb.keeps(data, c) or watch != null and watch.holds(self, c) \
		or boss != null and boss.sleeps_at(c) or find != null and find.holds(c)


## The part of kept_quiet that the players' lamps and shelters do. Slow (a quarter of a millisecond in a dungeon: a room is walked round): not for many places in
## one tick.
func lamps_hold(feet: Vector2) -> bool:
	if road_on and map_id == Config.MAP_SURFACE and PilgrimRoad.guards(data, feet):
		var c: Vector2i = Aim.feet_cell(feet)
		return not _ways_down().any(func(way: Rect2i) -> bool: return way.has_area() and way.grow(Config.SHELTER_KEEP_SURFACE_TILES).has_point(c))
	return Shelter.holds(data, Aim.feet_cell(feet))


func _ways_down() -> Array[Rect2i]:
	return [SurfaceGen.entrance_rect(data), SurfaceGen.entrance2_rect(data), SurfaceGen.entrance3_rect(data)]


## The feet point a heretic spawns at on tile `c` (low in the tile, like an arrival point).
static func spawn_feet(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * Config.TILE, (c.y + 1) * Config.TILE - Config.ARRIVAL_FEET_INSET_PX)


## Surface spawn tiles: in and around the corruption zones (ash and Config.HERETIC_SPAWN_ASH_REACH_TILES
## beyond), standable on the map's own terrain (terrain_can_stand, M7-fix) and wholly outside the light.
static func surface_spawn_cells(p_data: WorldData, p_safe: SafeZone) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var reach: int = Config.HERETIC_SPAWN_ASH_REACH_TILES
	var near: Dictionary[Vector2i, bool] = {}
	var corruption: PackedByteArray = p_data.layers[WorldData.Layer.CORRUPTION]
	for i: int in corruption.size():
		if corruption[i] == 0:
			continue
		var c: Vector2i = Vector2i(i % p_data.size.x, i / p_data.size.x)
		for y: int in range(c.y - reach, c.y + reach + 1):
			for x: int in range(c.x - reach, c.x + reach + 1):
				near[Vector2i(x, y)] = true
	for c: Vector2i in near:
		if not p_data.in_bounds(c):
			continue
		var feet: Vector2 = spawn_feet(c)
		if terrain_can_stand(p_data, feet) and Combat.box_outside_light(p_data, p_safe, feet):
			out.append(c)
	out.sort()
	return out


## Dungeon spawn tiles: floor standable on the dungeon's own terrain at least DungeonSet.spawn_from
## walking steps (4-neighbour) from the arrival point's tile, so heretics come from rooms away from the arrival room.
## M7-fix: the walk and the standing test read the terrain only (terrain_blocked: the generator's walls as mining left them,
## the stairs, the shrine), never what players built or placed, so walls and a door around the arrival room keep the
## dungeon's spawning as it was (spawn_ok checks the live world when a heretic is put down).
static func dungeon_spawn_cells(p_data: WorldData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var exit: Rect2i = DungeonGen.exit_rect(p_data)
	if not exit.has_area():
		return out
	var dist: Dictionary[Vector2i, int] = arrival_distances(p_data)
	var kept: Rect2i = DungeonGen.kept_room(p_data.world_seed, p_data.size, p_data.map_id)
	var from: int = DungeonSet.of(p_data.size).spawn_from
	for c: Vector2i in dist:
		if dist[c] >= from and not kept.has_point(c) and terrain_can_stand(p_data, spawn_feet(c)):
			out.append(c)
	out.sort()
	return out


## Walking steps from the dungeon's arrival tile to every tile reachable on the dungeon's own terrain (terrain_blocked).
static func arrival_distances(p_data: WorldData) -> Dictionary[Vector2i, int]:
	var start: Vector2i = Aim.feet_cell(DungeonGen.arrival_point(p_data))
	var dist: Dictionary[Vector2i, int] = {start: 0}
	var queue: Array[Vector2i] = [start]
	var i: int = 0
	while i < queue.size():
		var c: Vector2i = queue[i]
		i += 1
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if dist.has(n) or not p_data.in_bounds(n) or terrain_blocked(p_data, n):
				continue
			dist[n] = dist[c] + 1
			queue.append(n)
	return dist


## M7-fix: the placeables players put down (stations, the chest, the lantern post). terrain_blocked leaves them out. M8a: and
## the merchant (no generator puts him down and he moves with the altar; spawn_ok sees him in the live world).
const PLAYER_PLACED: Dictionary[int, bool] = {WorldData.PLACEABLE_ALCHEMY: true, WorldData.PLACEABLE_WORKBENCH: true,
	WorldData.PLACEABLE_ANVIL: true, WorldData.PLACEABLE_RELIC: true, WorldData.PLACEABLE_CHEST: true, WorldData.PLACEABLE_CIRCLE: true,
	WorldData.PLACEABLE_LANTERN: true, WorldData.PLACEABLE_LANTERN_OUT: true, WorldData.PLACEABLE_MERCHANT: true}


## M7-fix: tile `c` blocked on the map's own terrain: a blocking placeable the generators put down (the altar, the entrance,
## the stairs, the shrine, a tree, a stump), a dungeon wall (as mining left it) or its face. What players build or place
## (built walls, doors, floor pieces, lanterns, stations, the chest) is left out: Movement.is_blocked without them.
static func terrain_blocked(p_data: WorldData, c: Vector2i) -> bool:
	var p: int = p_data.get_value(WorldData.Layer.PLACEABLE, c)
	if WorldData.placeable_blocks(p) and not PLAYER_PLACED.has(p):
		return true
	# A dungeon wall, or its face (Building never puts a piece on either, so a built piece is never in the way here).
	return Walls.is_natural(p_data, c) or Walls.is_natural(p_data, c + Vector2i(0, -1))


## M7-fix: Movement.can_stand on the map's own terrain (terrain_blocked; the altar's side bands count, it is terrain).
static func terrain_can_stand(p_data: WorldData, feet: Vector2) -> bool:
	var box: Rect2 = Movement.feet_box(feet)
	if not Movement.move_bounds(p_data).encloses(box):
		return false
	for cell: Vector2i in cells_under(box):
		if terrain_blocked(p_data, cell):
			return false
	for band: Rect2 in Movement.side_bands(p_data):
		if band.intersects(box):
			return false
	return true


## M7-fix: whether the feet box at `feet` overlaps a door's tile or its face tile (Building.door_cell: open or closed).
static func in_doorway(p_data: WorldData, feet: Vector2) -> bool:
	for cell: Vector2i in cells_under(Movement.feet_box(feet)):
		if Building.door_cell(p_data, cell) != Walls.NO_CELL:
			return true
	return false


## The tiles box `box` overlaps (half-open, Movement.blocked_cells' rule).
static func cells_under(box: Rect2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var t: float = float(Config.TILE)
	for cy: int in range(floori(box.position.y / t), ceili(box.end.y / t)):
		for cx: int in range(floori(box.position.x / t), ceili(box.end.x / t)):
			out.append(Vector2i(cx, cy))
	return out


# --- 2-3: the heretic kinds (● gameplay-design §9 R70; Config.HERETIC_KINDS; kinds_on) ------------------------------------

## 2-3: heretic `h` (not a knife) has target `t` (up, in sight, outside the light): the crossbow and the firebomb keep their distance band
## (back off nearer than keep_min_px, close in farther than keep_max_px, attack between: cornered, they attack anyway), the flagellant
## walks up and crouches within charge_range_px, the priest keeps keep_px from its target (backing off; closing in past it by
## Config.HERETIC_PRIEST_SLACK_PX) and casts on its allies.
func _chase_kind(h: HereticSim, t: Player) -> void:
	var d: Vector2 = t.sim_position - h.pos
	var dist: float = d.length()
	# 2-3 R73 (● gameplay-design §8, the paladin's answer to the crossbow): taunted onto its target, a heretic that keeps its distance stops
	# backing off and walks up to Config.TAUNT_PULL_CLOSE_PX before it shoots, throws or casts.
	var pulled: bool = Config.TAUNT_PULLS_KEEPERS and h.taunted() and t.get_instance_id() == h.taunt_by
	var keeper: bool = h.kind == HereticSim.CROSSBOW or h.kind == HereticSim.FIREBOMB or h.kind == HereticSim.PRIEST or h.kind == HereticSim.SCORCHER
	if pulled and keeper and dist > Config.TAUNT_PULL_CLOSE_PX and _move_toward(h, t.sim_position):
		count("taunt_pulled_steps")
		return  # blocked: it acts from where it stands (no backing off)
	match h.kind:
		HereticSim.CROSSBOW, HereticSim.FIREBOMB, HereticSim.SCORCHER:
			h.facing = RigData.facing_toward(h.pos, t.sim_position)
			if h.trick and h.kind == HereticSim.FIREBOMB and h.cooldown == 0 and dist <= h.trick_num("near_px"):
				_start_attack(h, d)  # it stands and burns the ground round it instead of backing off
				h.attack_at = t.sim_position
				h.ring = true
				return
			if dist > h.num("keep_max_px") and not pulled:
				_move_toward(h, t.sim_position)
				return
			if dist < h.num("keep_min_px") and not pulled and _back_off(h, t):
				return
			if h.cooldown == 0:
				_start_attack(h, d)
				var at: Vector2 = t.sim_position
				if at.distance_to(h.pos) > Config.THROW_RANGE_PX:
					at = h.pos + d.normalized() * Config.THROW_RANGE_PX
				h.attack_at = at  # the firebomb's landing spot (its ring)
		HereticSim.FLAGELLANT:
			if dist <= h.num("charge_range_px") and h.cooldown == 0:
				_start_attack(h, d)
				return
			if h.cooldown == 0 or dist > Config.HERETIC_ATTACK_RANGE_PX:
				_move_toward(h, t.sim_position)
			else:
				_rest_beside(h, t)
		HereticSim.PRIEST:
			h.facing = RigData.facing_toward(h.pos, t.sim_position)
			if h.cooldown > 0 and h.trick and not h.spent and _fallen_near(h) != null:
				h.cooldown = 0  # the fallen do not lie there for long
			if dist < h.num("keep_px") and not pulled and _move_away(h, t.sim_position):
				return
			if h.cooldown == 0:
				var on: HereticSim = _cast_choice(h)
				if on != null:
					h.cast_on = on.id
					_start_attack(h, on.pos - h.pos)
					return
			if dist > h.num("keep_px") + Config.HERETIC_PRIEST_SLACK_PX and not pulled:
				_move_toward(h, t.sim_position)
		HereticSim.HOUND:  # R75: each of a pack to its own side of the target, lunging as soon as it is near enough
			if dist <= h.num("charge_range_px") and h.cooldown == 0 and _has_turn(h):
				if _leap_fits(h, t.sim_position):
					_start_attack(h, d)
				elif not _move_toward(h, t.sim_position):  # hung on a corner: out from under it first, then it leaps
					h.facing = RigData.facing_toward(h.pos, t.sim_position)
				return
			var side: Vector2 = t.sim_position + Vector2(h.num("flank_px"), 0.0).rotated(TAU * posmod(h.id, 3) / 3.0)
			# Within a step of its place it is there: a step (1.33 px) is wider than the axis dead zone, it would go past and back every tick.
			var there: bool = h.pos.distance_to(side) <= heretic_speed(h) * Config.NET_TICK
			# In a corridor its side is often in the wall: straight in then, or it would line up beside the opening and stay out.
			var open: bool = Movement.can_stand(data, side) and Combat.line_clear(data, Combat.body_point(t.sim_position), Combat.body_point(side))
			if there or not open or not _move_toward(h, side):
				if dist > h.num("charge_range_px"):
					_move_toward(h, t.sim_position)
				else:
					_rest_beside(h, t)
			if not h.walking:
				h.facing = RigData.facing_toward(h.pos, t.sim_position)
		HereticSim.BLOATED:  # R75
			if dist <= h.num("burst_range_px"):
				if h.cooldown == 0:
					_start_attack(h, d)
				return
			_move_toward(h, t.sim_position)
		HereticSim.ROOT:  # R75: it never walks (a taunt only turns its aim)
			h.facing = RigData.facing_toward(h.pos, t.sim_position)
			if h.cooldown == 0 and dist <= h.num("bolt_range_px") and _has_turn(h):
				_start_attack(h, d)
		HereticSim.HORNED:  # its shield turns with him
			if dist > h.num("attack_range_px"):
				_move_toward(h, t.sim_position)
			elif h.cooldown == 0:
				h.swings += 1
				_start_attack(h, d)
				_raise_slam(h, h.swings % h.num_i("slam_every") == h.num_i("slam_every") - 1 and not _slammed_at(h))
				return
			h.facing = RigData.facing_toward(h.pos, t.sim_position)
		HereticSim.SHADOW:
			var behind: Vector2 = behind_of(h, t) if h.cooldown == 0 and dist <= h.num("vanish_range_px") else Vector2.INF
			if behind != Vector2.INF:
				_start_attack(h, d)
				_goes_behind(h, t, behind)
			elif h.cooldown > 0 and dist <= h.num("vanish_range_px") / 2.0:
				_rest_beside(h, t)
			else:
				_move_toward(h, t.sim_position)


## The attack horned `h` begins is the heavy one (`heavy`): the circle in front of it. Else attack_at says it is not (HereticSim.slams).
func _raise_slam(h: HereticSim, heavy: bool) -> void:
	h.attack_at = h.pos + h.attack_dir * h.num("slam_ahead_px") if heavy else Vector2.ZERO
	h.extra_left = 1 if heavy and h.elite else 0


## Another heavy blow is on its way to the one `h` is after: one at a time.
func _slammed_at(h: HereticSim) -> bool:
	return heretics.any(func(o: HereticSim) -> bool: return o != h and o.slams() and o.telegraphing() and o.target_id == h.target_id)


## Where shadow `h` comes up against `t`: behind him, by a wall on one side of him or the other (INF: nowhere, it waits).
func behind_of(h: HereticSim, t: Player) -> Vector2:
	var back: Vector2 = -Vector2(PlayerSim.facing_vector(t.facing))
	var side: Vector2 = back.orthogonal() * (1.0 if h.id % 2 == 0 else -1.0)
	for way: Vector2 in [back, side, -side] as Array[Vector2]:
		var at: Vector2 = t.sim_position + way * h.num("behind_px")
		if Movement.can_stand(data, at) and Combat.ground_clear(data, t.sim_position, at) and (Config.HERETIC_ENTERS_LIGHT or Combat.box_outside_light(data, safe, at)):
			return at
	return Vector2.INF


## Shadow `h` is on its way to `at`, by `t`, and will come up with its face to where he is now (a guest is told both as it goes).
func _goes_behind(h: HereticSim, t: Player, at: Vector2) -> void:
	h.attack_at = at
	h.facing = RigData.facing_toward(at, t.sim_position)
	h.attack_dir = Vector2(PlayerSim.facing_vector(h.facing))


## Where scorcher `h`'s fires come down: out of the light, nothing between.
func line_of(h: HereticSim) -> Array[Vector2]:
	return h.line_spots().filter(func(at: Vector2) -> bool:
		return (Config.HERETIC_ENTERS_LIGHT or not in_light(at)) and Combat.ground_clear(data, h.pos, at))


## `h`'s blow on every player up within `radius` of one of `spots` (out of the light, nothing between), once however many he stands in. `how`: what
## his armour takes it for.
func _strike_round(h: HereticSim, spots: Array[Vector2], radius: float, damage: int, how: Element.Hit, players: Array[Player]) -> void:
	for p: Player in players:
		var feet: Vector2 = p.sim_position
		if not p.vitals.alive() or not Config.HERETIC_ENTERS_LIGHT and in_light(feet) \
				or not spots.any(func(at: Vector2) -> bool: return feet.distance_to(at) <= radius and Combat.ground_clear(data, at, feet)):
			continue
		var ev: int = p.take_hit(damage, true, false, how, h.pos)
		if ev & PlayerSim.HURT:
			count("player_hits")
		else:
			count("player_hits_dodged")
			if how == Element.Hit.BLOW and near_miss(p) and not h.slams() and stun_heretic(h, Config.NEAR_MISS_STUN_TICKS):  # its own stop is longer
				add_burst(BurstKind.DAZE, h.pos, Config.SKILL_HEAL_SHOW_RADIUS_PX, 0, p.get_instance_id())
		p.struck_by(h.kind, ev)
		if ev & PlayerSim.DOWNED:
			count("downed")


## An elite's second heavy blow, or second coming: at where its target is now. Returns whether it is at it.
func _again(h: HereticSim, players: Array[Player]) -> bool:
	var p: Player = _target_here(h, players) if h.extra_left > 0 and h.state == HereticSim.State.ATTACK else null
	var at: Vector2 = behind_of(h, p) if p != null and h.kind == HereticSim.SHADOW else Vector2.ZERO
	if p == null or at == Vector2.INF:
		return false
	h.state_ticks = 0
	h.extra_left -= 1
	if h.kind == HereticSim.SHADOW:
		_goes_behind(h, p, at)
	else:
		h.attack_dir = (p.sim_position - h.pos).normalized() if p.sim_position != h.pos else h.attack_dir
		h.facing = RigData.facing_toward(h.pos, h.pos + h.attack_dir)
		h.attack_at = h.pos + h.attack_dir * h.num("slam_ahead_px")
	attacks_started += 1
	count("attacks_again")
	return true


## Whether `h` may attack now: of a crowd (HereticSim.crowd) no more than Config.CROWD_AT_ONCE warn the same player at a time, so that their warnings can be
## told from each other; a hound that waits stays by his side.
func _has_turn(h: HereticSim) -> bool:
	if not h.crowd:
		return true
	var warn: int = 0
	for o: HereticSim in heretics:
		warn += int(o.crowd and o.alive() and o.target_id == h.target_id and o.state == HereticSim.State.ATTACK and o.state_ticks <= o.telegraph())
	return warn < Config.CROWD_AT_ONCE


## 2-3: heretic `h` starts an attack along `d` (locked: the crossbow's aim, the flagellant's charge).
func _start_attack(h: HereticSim, d: Vector2) -> void:
	h.state = HereticSim.State.ATTACK
	h.state_ticks = 0
	h.untried = false
	h.losses = 0
	h.spoiled.clear()
	h.gulped = false
	h.attack_dir = d.normalized() if d.length_squared() > 0.0001 else Vector2(PlayerSim.facing_vector(h.facing))
	h.facing = RigData.facing_toward(h.pos, h.pos + h.attack_dir)
	h.extra_left = 1 if h.again() and (h.charges() or h.kind == HereticSim.SHADOW) else 0
	h.oath = h.trick and h.kind == HereticSim.FLAGELLANT and h.hp * 100 <= h.max_hp() * roundi(h.trick_num("hp_pct"))
	h.ring = false
	h.charge_px = 0.0
	h.charge_passed.clear()
	h.lunged = false
	count("attacks")
	attacks_started += 1


## 2-3: one tick of an attack of heretic `h` that is not the plain knife's (state_ticks already counted): its blows on their ticks, then
## back to the chase with its cooldown after attack_len (the flagellant's charge ends by itself: _charge).
func _step_kind_attack(h: HereticSim, players: Array[Player]) -> void:
	var tel: int = h.telegraph()
	var t: int = h.state_ticks
	var gap: int = maxi(h.num_i("elite_gap"), 1)
	match h.kind:
		HereticSim.KNIFE:
			if t == tel or (h.again() and t == tel + gap):
				_knife(h, players)
			elif h.trick and t > tel and t <= tel + roundi(h.trick_num("leap")):
				_leap_back(h)
		HereticSim.CROSSBOW:
			if t >= tel and (t - tel) % gap == 0 and (t - tel) / gap < h.blows():
				for dir: Vector2 in shot_dirs(h):
					_shoot_bolt(h, dir)
		HereticSim.FIREBOMB:
			if t == tel and h.ring:
				for at: Vector2 in fire_spots(h):
					_lay_fire(at, h.num_i("damage"), roundi(h.trick_num("burn")))
				count("fire_rings")
			elif t == tel:
				_throw_bomb(h, h.attack_at)
			elif h.again() and t == tel + gap:
				var p: Player = _target_here(h, players)
				_throw_bomb(h, p.sim_position if p != null else h.attack_at)
		HereticSim.FLAGELLANT, HereticSim.HOUND:
			if t > tel:
				_charge(h, players)
			return
		HereticSim.PRIEST:
			if t == tel:
				_cast(h)
		HereticSim.BLOATED:
			if t >= tel:  # R75: it bursts by itself: no kill, no reward
				h.hp = 0
				h.state = HereticSim.State.DEAD
				h.state_ticks = 0
				_end_poison(h)
				h.end_skill_effects()
				Talents.fought(h)
				_burst_body(h, players)
			return
		HereticSim.ROOT:
			if t == tel:
				_spit(h)
		HereticSim.HORNED:
			if t == tel and h.slams():
				_strike_round(h, [h.attack_at] as Array[Vector2], h.num("slam_radius_px"), h.num_i("slam_damage"), Element.Hit.BLOW, players)
				add_burst(BurstKind.BREATH, h.attack_at, h.num("slam_radius_px"))  # PROVISIONAL: the saint's great circle's picture and sound
				count("slams")
				if _again(h, players):
					return
			elif t == tel:
				_knife(h, players)
		HereticSim.SHADOW:
			if t == h.num_i("gone"):
				if Movement.can_stand(data, h.attack_at):
					h.pos = h.attack_at
				count("shadows_up")
			elif t == tel:
				_strike_round(h, [h.attack_at] as Array[Vector2], h.num("strike_radius_px"), h.num_i("damage"), Element.Hit.BLOW, players)
				if _again(h, players):
					return
		HereticSim.SCORCHER:
			if t == tel:
				var spots: Array[Vector2] = line_of(h)
				_strike_round(h, spots, HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px"), h.num_i("damage"), Element.Hit.SHOT, players)
				for at: Vector2 in spots:
					_lay_fire(at, h.num_i("fire_damage"))
				count("fire_lines")
	if h.state == HereticSim.State.ATTACK and t >= h.attack_len():
		h.state = HereticSim.State.CHASE
		h.state_ticks = 0
		h.cooldown = roundi(h.trick_num("cooldown")) if h.trick and h.kind == HereticSim.KNIFE else h.cooldown_ticks()
		h.cooldown += Gulp.CHOKES if h.gulped else 0


## 2-3: heretic `h`'s target among `players` while it is still one it may go for (can_target), else null.
func _target_here(h: HereticSim, players: Array[Player]) -> Player:
	for p: Player in players:
		if p.get_instance_id() == h.target_id and can_target(h, p):
			return p
	return null


## `h` lost whom it was after on its march: from where that took it, the way to the same end, for a while with no eyes for anybody.
func _march_on(h: HereticSim) -> void:
	h.astray = true
	h.blind_ticks = Config.AMBUSH_BLIND_TICKS


## `h` lost it again and again: to where it last saw it.
func _seek(h: HereticSim) -> void:
	_march_on(h)
	h.seeking = true
	h.march = PackedVector2Array([h.seen_at])
	h.blind_ticks = Config.AMBUSH_SEEK_TICKS


## `h` looked in vain: back to its own place in the room, so that whoever has beaten the others need not go and look for it. One of no room stays.
func _to_post(h: HereticSim) -> void:
	h.seeking = false
	h.blind_ticks = 0
	h.march.clear()
	if h.post.x >= 0:
		h.march.append(WayMap.middle_of(h.post))
		h.astray = true


## The way back for `h` that was drawn off its march, from its wave's map (WayMap). While that has not grown as far as here it waits, some ticks
## at most: false. With no way there at all its march is over. One of no wave (march_by) goes back to the nearest place of its march and on along it.
func _way_back(h: HereticSim) -> bool:
	var end: Vector2i = Aim.feet_cell(h.march[-1])
	var root: Vector2i = h.march_by if not h.seeking else Vector2i(-1, -1)
	var rest: PackedVector2Array = []
	if root.x < 0:
		var near: int = 0
		for i: int in h.march.size():
			if h.march[i].distance_squared_to(h.pos) < h.march[near].distance_squared_to(h.pos):
				near = i
		root = Aim.feet_cell(h.march[near])
		end = root
		rest = h.march.slice(near + 1)
	var terrain: int = dungeon_terrain_key(data)
	var light: SafeZone = null if Config.HERETIC_ENTERS_LIGHT else safe
	var map: WayMap = _way_maps.get(root)
	if map == null or (map.key != terrain or map.safe != light) and map.rest > 0:  # one that is waited for grows to its end, however often somebody hits a wall
		map = WayMap.new(root, terrain, light)
		_way_maps[root] = map
	map.asked = true
	var way: PackedVector2Array = map.way(data, h.pos, end)
	if way.is_empty() and not map.done():
		return false
	h.astray = false
	if not way.is_empty():
		way.append_array(rest)
	h.march = way
	return not way.is_empty()


## Once a tick, however many wait: the maps they wait for grow, MARCH_MAP_STEP tiles all together.
func _grow_way_maps() -> void:
	var left: int = Config.MARCH_MAP_STEP
	for map: WayMap in _way_maps.values():
		map.rest = 0 if map.asked else map.rest + 1
		if map.asked and left > 0:
			map.asked = false
			left -= map.grow(data, left)
		elif map.rest > Config.MARCH_MAP_REST_TICKS:
			_way_maps.erase(map.root)


## One step of `h` along its march (Ambush): its home comes along with it, so that its leash is measured from where it left its way; held up
## for HERETIC_HOME_STUCK_TICKS it gives it up.
func _march(h: HereticSim) -> void:
	if h.astray and not _way_back(h):
		return
	var dir: Vector2i = Movement.along(h.march, h.pos)
	if dir == Vector2i.ZERO:
		return
	var next: Vector2 = Movement.step(data, h.pos, dir, Config.NET_TICK, heretic_speed(h) * h.pace)
	h.facing = Movement.facing_for(dir, h.facing)
	if next == h.pos or not (Config.HERETIC_ENTERS_LIGHT or Combat.box_outside_light(data, safe, next)):
		h.stuck += 1
		if h.stuck >= Config.HERETIC_HOME_STUCK_TICKS:
			h.stuck = 0
			h.march.clear()
		return
	h.stuck = 0
	h.pos = next
	h.home = next
	h.walking = true


## 2-3: one step of heretic `h` straight away from `from` (the walk's rules: walls, never into the light), still facing it. Returns
## whether it moved (cornered: no).
func _move_away(h: HereticSim, from: Vector2) -> bool:
	var away: Vector2 = h.pos - from
	if away.length_squared() < 0.0001:
		away = -Vector2(PlayerSim.facing_vector(h.facing))
	var moved: bool = _move_toward(h, h.pos + away.normalized() * Config.HERETIC_BACK_OFF_AIM_PX)
	h.facing = RigData.facing_toward(h.pos, from)
	return moved


## _move_away for one that shoots: one of a wave (Ambush) does not back off round a corner, where it would lose sight of `t` and come on again
## for good: it stands there as if cornered.
func _back_off(h: HereticSim, t: Player) -> bool:
	var was: Vector2 = h.pos
	var had: Array = [h.step_from, h.bound_for, h.nearest_yet, h.aside]
	if not _move_away(h, t.sim_position):
		return false
	if h.march.is_empty() or _in_sight(h, t):
		return true
	h.pos = was
	h.walking = false
	h.step_from = had[0]
	h.bound_for = had[1]
	h.nearest_yet = had[2]
	h.aside = had[3]
	return false


## One whose blow rests, near its target `t`: not on his very place (Config.HERETIC_REST_NEAR_PX), but where the knife would stand.
func _rest_beside(h: HereticSim, t: Player) -> void:
	h.facing = RigData.facing_toward(h.pos, t.sim_position)
	if h.pos.distance_to(t.sim_position) >= Config.HERETIC_REST_NEAR_PX or _back_off(h, t):
		return
	for side: float in [1.0, -1.0] as Array[float]:  # a wall behind it: along that wall
		var by: Vector2 = t.sim_position + Vector2(PlayerSim.facing_vector(h.facing)).orthogonal() * side * Config.HERETIC_ATTACK_RANGE_PX
		if Movement.can_stand(data, by) and _move_toward(h, by):
			h.facing = RigData.facing_toward(h.pos, t.sim_position)
			return


## Named elites: one tick of the knife's leap back from its slash (it faces on; a wall and the light stop it).
func _leap_back(h: HereticSim) -> void:
	var next: Vector2 = h.pos - h.attack_dir * h.trick_num("leap_px") / maxf(h.trick_num("leap"), 1.0) * heretic_speed(h) / maxf(h.base_speed(), 1.0)
	if Movement.can_stand(data, next) and Combat.ground_clear(data, h.pos, next) and (Config.HERETIC_ENTERS_LIGHT or Combat.box_outside_light(data, safe, next)):
		h.pos = next


## The ways crossbow `h` shoots at one of its blows (the warnings draw them too): its aim; a named elite's `shots`, spread_deg apart.
static func shot_dirs(h: HereticSim) -> Array[Vector2]:
	return _fan(h.attack_dir, roundi(h.trick_num("shots")) if h.trick else 1, h.trick_num("spread_deg"))


static func _fan(aim: Vector2, n: int, apart_deg: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in n:
		out.append(aim.rotated(deg_to_rad(apart_deg) * (i - (n - 1) / 2.0)))
	return out


## Where the fires of `h`'s ring will burn (the warnings draw them too): out of the light, nothing between.
func fire_spots(h: HereticSim) -> Array[Vector2]:
	return h.ring_spots().filter(func(at: Vector2) -> bool:
		return (Config.HERETIC_ENTERS_LIGHT or not in_light(at)) and Combat.ground_clear(data, h.pos, at))


## Where the pools of a bloated `h`'s scattered body will lie: on ground one can stand on, out of the light, nothing between; nowhere: under it.
func pool_spots(h: HereticSim) -> Array[Vector2]:
	var out: Array[Vector2] = fire_spots(h).filter(func(at: Vector2) -> bool: return Movement.can_stand(data, at))
	if out.is_empty():
		out.append(h.pos)
	return out


## Where `h`'s trick is about to come down, as circles (x, y, radius; the warnings draw them): fires, pools, who is raised, where a root comes up.
func trick_marks(h: HereticSim) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if h.trick_fill() <= 0.0:
		return out
	match h.kind:
		HereticSim.FIREBOMB:
			for at: Vector2 in fire_spots(h):
				out.append(Vector3(at.x, at.y, h.num("fire_radius_px")))
		HereticSim.BLOATED:
			for at: Vector2 in pool_spots(h):
				out.append(Vector3(at.x, at.y, h.trick_num("pool_px")))
		HereticSim.PRIEST:
			var fallen: HereticSim = _fallen_near(h, h.cast_on)
			if fallen != null:
				out.append(Vector3(fallen.pos.x, fallen.pos.y, TRICK_MARK_PX))
		HereticSim.ROOT:
			out.append(Vector3(h.attack_at.x, h.attack_at.y, TRICK_MARK_PX))
		HereticSim.HORNED:
			out.append(Vector3(h.attack_at.x, h.attack_at.y, h.num("slam_radius_px")))
		HereticSim.SHADOW:
			out.append(Vector3(h.attack_at.x, h.attack_at.y, h.num("strike_radius_px")))
		HereticSim.SCORCHER:
			for at: Vector2 in line_of(h):
				out.append(Vector3(at.x, at.y, HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px")))
	return out


## Named elites: a root brought down to its next third sinks, if there is corrupted ground to come up on (attack_at, warned of until then).
func _sink(h: HereticSim) -> void:
	if not h.trick or h.kind != HereticSim.ROOT or h.sink_in > 0 or h.sinks >= 2 or h.hp * 3 > h.max_hp() * (2 - h.sinks):
		return
	var from: Vector2i = Aim.feet_cell(h.pos)
	var far: int = roundi(h.trick_num("reach_to"))
	var ground: Array[Vector2i] = []
	for y: int in range(-far, far + 1):
		for x: int in range(-far, far + 1):
			var c: Vector2i = from + Vector2i(x, y)
			if maxi(absi(x), absi(y)) >= roundi(h.trick_num("reach_from")) and _comes_up(h, c) and spawn_cells.has(c):
				ground.append(c)
	if ground.is_empty():
		return
	h.sinks += 1
	h.sink_in = roundi(h.trick_num("sink"))
	h.attack_at = spawn_feet(ground[posmod(hash([kind_seed, h.id, 4, h.sinks]), ground.size())])
	h.state = HereticSim.State.CHASE if h.has_target else HereticSim.State.IDLE
	h.state_ticks = 0
	count("sinks")


## Whether sinking root `h` may come up on tile `c`: corrupted, free, no other root on it or beside it.
func _comes_up(h: HereticSim, c: Vector2i) -> bool:
	if not data.in_bounds(c) or not Purify.is_corrupted(data, c) or not Movement.can_stand(data, spawn_feet(c)) \
			or not Combat.box_outside_light(data, safe, spawn_feet(c)) or kept_quiet(spawn_feet(c)):
		return false
	for o: HereticSim in heretics:
		var d: Vector2i = Aim.feet_cell(o.pos) - c
		if o != h and o.rooted() and o.alive() and maxi(absi(d.x), absi(d.y)) <= 1:
			return false
	return true


## One tick of a root under way: it does nothing, and comes up at the end if the ground there still takes it.
func _step_sink(h: HereticSim) -> void:
	h.walking = false
	h.state = HereticSim.State.CHASE if h.has_target else HereticSim.State.IDLE
	h.state_ticks = 0
	h.sink_in -= 1
	if h.sink_in > 0:
		return
	if not _comes_up(h, Aim.feet_cell(h.attack_at)):
		count("sinks_stopped")
		return
	add_burst(BurstKind.ROOT_DUG, h.pos, float(Config.TILE))
	h.pos = h.attack_at
	h.home = h.pos
	h.cooldown = h.cooldown_ticks()
	add_burst(BurstKind.ROOT_DUG, h.pos, float(Config.TILE))


## 2-3: the crossbow lets a bolt go from its body point along `dir`.
func _shoot_bolt(h: HereticSim, dir: Vector2) -> void:
	var b: BossFight.Bolt = _bolt_of(h, dir)
	bolts.append(b)
	if logging:
		shot_events.append(NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.BOLT))  # 2-4a
	count("bolts")


## R75: a root's spit along its locked aim (an elite's elite_shots, elite_spread_deg apart).
func _spit(h: HereticSim) -> void:
	for dir: Vector2 in spit_dirs(h):
		var b: BossFight.Bolt = _bolt_of(h, dir)
		b.meant_for = h.target_id if h.has_target else 0
		spits.append(b)
		if logging:
			shot_events.append(NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.SPIT))  # 2-4a
		count("spits")


## The ways root `h` spits along its aim (the warnings draw them too).
static func spit_dirs(h: HereticSim) -> Array[Vector2]:
	return _fan(h.attack_dir, maxi(h.num_i("elite_shots"), 1) if h.again() else 1, h.num("elite_spread_deg"))


## 2-3: a bolt of heretic `h` (its kind's bolt_speed, bolt_range_px, damage) from its body point along `dir`.
func _bolt_of(h: HereticSim, dir: Vector2) -> BossFight.Bolt:
	var b: BossFight.Bolt = BossFight.Bolt.new()
	b.id = _fx_id
	_fx_id += 1
	b.pos = Combat.body_point(h.pos)
	b.dir = dir
	b.speed = h.num("bolt_speed")
	b.left = ceili(h.num("bolt_range_px") / maxf(b.speed, 1.0) * Config.NET_TICK_RATE)
	b.damage = h.num_i("damage")
	b.origin = b.pos
	b.angle = b.dir.angle()
	b.born = now
	b.shooter = h.id
	return b


## R75 (● §9): bloated `h`'s body bursts where it lies: its damage on every player up within burst_radius_px (outside the light, nothing
## between; a dodging one is missed), on every heretic there (Config.BURST_HURTS_FOES; its killer's, nobody's when it burst by itself), and a
## corruption pool there (never in the light).
func _burst_body(h: HereticSim, players: Array[Player]) -> void:
	count("bodies_burst")
	h.burst_in = 0
	add_burst(BurstKind.BODY_BURST, h.pos, h.num("burst_radius_px"))
	var blast: Fire = Fire.new()
	blast.pos = h.pos
	blast.radius = h.num("burst_radius_px")
	blast.damage = h.num_i("damage")
	_burn(blast, players, "burst_hits")
	if Config.BURST_HURTS_FOES:
		for o: HereticSim in heretics:
			if o != h and in_circle(h.pos, blast.radius, o):
				hit_heretic(o, blast.damage, h.killer)
				count("burst_foes")
	_crack_rock(Mining.quaked(data, h.pos, blast.radius), h.pos, Config.BURST_ROCK_TICKS)
	var called: bool = boss != null and boss.saint() and boss.sim != null and boss.sim.adds.has(h.id)
	var at: Array[Vector2] = [h.pos]
	if h.trick:
		at = pool_spots(h)
	for spot: Vector2 in at:
		add_pool(spot, h.trick_num("pool_px") if h.trick else h.num("elite_pool_radius_px") if h.elite else h.num("pool_radius_px"), h.num_i("pool_ticks"),
			h.num_i("pool_interval"), h.num_i("pool_damage"), called)


## Config.FOES_BREAK_ROCK: of the rock at the tiles `cells` (or whose face is there) the nearest to `from` comes down, not one somebody hung a torch on.
func _crack_rock(cells: Array[Vector2i], from: Vector2, in_ticks: int) -> void:
	if not Config.FOES_BREAK_ROCK or map_id == Config.MAP_SURFACE:
		return
	var rock: Vector2i = Walls.NO_CELL
	var least: float = INF
	for of: Vector2i in cells:
		var c: Vector2i = Walls.owner_of(data, of)
		if not _falls(c) or boss != null and boss.room != null and boss.room.has_room() and boss.room.room.grow(Config.BOSS_ROCK_TILES).has_point(c) \
				or BuriedRoom.touches(BuriedRoom.site(data), c) and BuriedRoom.sealed(data):  # that one is for who digs
			continue
		var corner: Vector2 = Vector2(c * Config.TILE)
		var off: float = from.distance_squared_to(from.clamp(corner, corner + Vector2(Config.TILE, Config.TILE * (2 if Walls.is_face(data, c + Vector2i(0, 1)) else 1))))
		if off < least:
			least = off
			rock = c
	if rock != Walls.NO_CELL and not _cracked.has(rock):
		_cracked[rock] = Vector3i(roundi(from.x), roundi(from.y), in_ticks)


## Whether a foe can bring tile `c` down: rock or ore a pickaxe of no miner's breaks, nothing of anybody's on it.
func _falls(c: Vector2i) -> bool:
	return c != Walls.NO_CELL and Walls.is_natural(data, c) and Walls.hardness(data, c) <= Config.HARDNESS_CAP_COMMON \
		and data.get_value(WorldData.Layer.PLACEABLE, c) == WorldData.PLACEABLE_NONE


## A tick of what was struck: the edits of what comes down now, if it is still there (one tile a tick: what lies is counted against the map's most).
func _fell_rock() -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	for c: Vector2i in _cracked.keys():
		var by: Vector3i = _cracked[c] - Vector3i(0, 0, 1)
		_cracked[c] = by
		if by.z >= 0 or not out.is_empty():
			continue
		_cracked.erase(c)
		if _falls(c):
			out = Mining.foe_breaks(data, c, Vector2(by.x, by.y)).edits
			count("rock_felled")
	return out


## A corruption pool at `at` (never in the light), its first pulse an interval later (what left it just hit). 2-3 (● R77): `saint` = boss 2's
## (its scatter's, a bloated one's it called): none past Config.BOSS2 pools_max of them. `rise`: it comes up for so long first. Returns whether it lies there.
func add_pool(at: Vector2, radius: float, ticks: int, interval: int, damage: int, saint: bool = false, rise: int = 0) -> bool:
	if not Config.HERETIC_ENTERS_LIGHT and in_light(at) or saint and saint_pools() >= roundi(Config.BOSS2["pools_max"]):
		return false
	var pool: Fire = Fire.new()
	pool.id = _fx_id
	_fx_id += 1
	pool.pos = at
	pool.radius = radius
	pool.interval = interval
	pool.damage = damage
	pool.age = 1
	pool.ticks = rise + ticks + 1
	pool.born = now
	pool.saint = saint
	pool.rise = rise
	pools.append(pool)
	if logging:
		shot_events.append(NetProtocol.pool_of(pool))  # 2-4a
	_sync_pools()
	count("pools")
	return true


## 2-3: the pools of boss 2's fight lying now.
func saint_pools() -> int:
	var n: int = 0
	for pool: Fire in pools:
		n += 1 if pool.saint else 0
	return n


## 2-3: boss 2's fight is over: its pools are gone (no clean light: nobody cleansed them), any other pool lies on.
func clear_saint_pools() -> void:
	_drop_pools(func(pool: Fire) -> bool: return pool.saint)


## The saint is awake: what its breath brought up is gone, the floor is the fight's.
func hush() -> void:
	if pools.any(func(pool: Fire) -> bool: return pool.rise > 0):
		_drop_pools(func(pool: Fire) -> bool: return pool.rise > 0)


## Pool `pool` is gone before its time.
func drop_pool(pool: Fire) -> void:
	_drop_pools(func(one: Fire) -> bool: return one == pool)


func _drop_pools(gone: Callable) -> void:
	if logging:
		for pool: Fire in pools:
			if gone.call(pool):
				shot_events.append(NetProtocol.ground_end_of(pool, now))  # 2-4a
	pools.assign(pools.filter(func(pool: Fire) -> bool: return not gone.call(pool)))
	_sync_pools()


## 2-3: the spits in the air of the roots with ids `ids` are gone (boss 2's, with the roots it called).
func drop_spits(ids: Array[int]) -> void:
	if logging:
		for gone: BossFight.Bolt in spits:
			if ids.has(gone.shooter):
				shot_events.append(NetProtocol.foe_bolt_end_of(gone, now))  # 2-4a
	spits.assign(spits.filter(func(b: BossFight.Bolt) -> bool: return not ids.has(b.shooter)))


## R75: the map's data says where the pools lie (WorldData.pools: the purification's reach, Purify), and the fires (the ice dust's, Dust.douses).
func _sync_pools() -> void:
	data.fires.clear()
	for fire: Fire in fires:
		data.fires.append(Vector3(fire.pos.x, fire.pos.y, fire.radius))
	data.pools.clear()
	for pool: Fire in pools:
		data.pools.append(Vector3(pool.pos.x, pool.pos.y, pool.radius))


## R75 (● §9 "사제의 정화와 성직자의 축성이 지운다"): clears every pool whose circle meets the circle of `radius` round `at` with nothing blocking a
## shot between (the cleric's holy burst; audit 1211: Combat.ground_clear, a middle on a wall's line counts). One that still comes up (Breath) is a warning,
## no pool: it stays. Returns how many.
func cleanse_pools(at: Vector2, radius: float, owner: int = 0) -> int:
	return _clear_pools(func(pool: Fire) -> bool:
		return not pool.rising() and pool.pos.distance_to(at) <= radius + pool.radius and Combat.ground_clear(data, at, pool.pos), owner)


## R75: the same for a purification of tiles `cells` (the paladin's channel, holy water): every pool lying on one of them.
func cleanse_pools_on(cells: Array[Vector2i], owner: int = 0) -> int:
	return _clear_pools(func(pool: Fire) -> bool: return Purify.pool_on(Vector3(pool.pos.x, pool.pos.y, pool.radius), cells), owner)


## 2-4b: what a purification of tiles `area` by the player with node id `owner` does to the arena, offline (Main.apply_purify) and on a host
## (SessionHost._purified) alike: the pools on them are cleansed (cleanse_pools_on), then the arena follows the corruption (sync_world: its
## spawn tiles). Returns (pools cleansed, spawn tiles now).
func after_purify(area: Array[Vector2i], owner: int = 0) -> Vector2i:
	var cleansed: int = cleanse_pools_on(area, owner)
	sync_world()
	return Vector2i(cleansed, spawn_cells.size())


func _clear_pools(gone: Callable, owner: int) -> int:
	var left: Array[Fire] = []
	for pool: Fire in pools:
		if gone.call(pool):
			add_burst(BurstKind.POOL_CLEAN, pool.pos, pool.radius, 0, owner)
			if logging:
				shot_events.append(NetProtocol.ground_end_of(pool, now))  # 2-4a
		else:
			left.append(pool)
	var n: int = pools.size() - left.size()
	if n > 0:
		pools = left
		_sync_pools()
		count("pools_cleansed", n)
		_did(owner, FightRecord.Did.POOLS, n)
		Collection.deed_by(owner, &"douse", n)
	return n


## R75 (● §9 "광부가 땅째 파낸다"): the miner's pickaxe swing on tile `target` (in his reach) takes dig_damage from every root on it or next to it,
## besides what the swing does anyway (an attack's arc, mining). Returns how many roots it dug at.
func dig_roots(p: Player, item: StringName, target: Vector2i) -> int:
	if not kinds_on or item.is_empty() or not BossFight.miner_blow(p, item) or not WorldItems.in_reach(p.sim_position, target):
		return 0
	var n: int = 0
	for h: HereticSim in heretics:
		var d: Vector2i = Aim.feet_cell(h.pos) - target
		if not h.rooted() or not h.alive() or maxi(absi(d.x), absi(d.y)) > 1 \
				or not Combat.line_clear(data, Combat.body_point(p.sim_position), Combat.body_point(h.pos)):
			continue
		add_burst(BurstKind.ROOT_DUG, h.pos, float(Config.TILE), 0, p.get_instance_id())
		Collection.deed(p, &"root", 1, h)
		striking = HereticSim.Struck.BY_HAND
		hit_heretic(h, h.num_i("dig_damage"), p.get_instance_id())
		striking = HereticSim.Struck.AFAR
		n += 1
	count("roots_dug", n)
	return n


## 2-3: what a heretic's death does besides dying: an elite's drops; R75: a bloated one's body swells, then bursts.
func _on_killed(h: HereticSim) -> void:
	for by: int in h.met:
		Collection.deed_by(by, &"elite", 1, h)
	if h.elite and Collection.of(data) != null:
		Collection.of(data).did("", &"elite_down")
	_drop_elite_reward(h)
	Talents.fell(self, h)
	if h.trick and h.kind == HereticSim.HOUND:
		for o: HereticSim in heretics:
			if o != h and o.kind == HereticSim.HOUND and o.alive() and o.pos.distance_to(h.pos) <= h.trick_num("calm_px") \
					and Combat.line_clear(data, Combat.body_point(h.pos), Combat.body_point(o.pos)):  # those that see it fall
				stun_heretic(o, roundi(h.trick_num("calm")))
	if h.kind == HereticSim.BLOATED:
		h.burst_in = maxi(h.num_i("death_swell"), 1)


## Where a flask thrown from feet `from` at feet `at` comes down: THROW_RANGE_PX off at most.
static func bomb_spot(from: Vector2, at: Vector2) -> Vector2:
	return from + (at - from).normalized() * Config.THROW_RANGE_PX if at.distance_to(from) > Config.THROW_RANGE_PX else at


## 2-3: the firebomb lobs a flask from its body point at ground spot `at` (feet level; at most Config.THROW_RANGE_PX away). Its damage
## rides in the flask's grade.
func _throw_bomb(h: HereticSim, at: Vector2) -> void:
	at = bomb_spot(h.pos, at)
	var f: Flask = Flask.new()
	f.id = _fx_id
	_fx_id += 1
	f.item = &"firebomb"
	f.owner_id = h.id
	f.origin = Combat.body_point(h.pos)
	f.pos = f.origin
	f.target = Combat.body_point(at)
	f.born = now
	f.grade = h.num_i("damage")
	bombs.append(f)
	if logging:
		shot_events.append(NetProtocol.foe_bomb_of(f))  # 2-4a
	count("bombs")


## Whether hound `h`'s body gets as far as its bite at `to` in a straight leap (_charge's own steps). It sees past a wall's end from where its
## body does not pass: it leapt into that corner again and again and never came nearer. A flagellant runs into walls on purpose (R75).
func _leap_fits(h: HereticSim, to: Vector2) -> bool:
	var at: Vector2 = h.pos
	var dir: Vector2 = (to - at).normalized()
	for i: int in ceili(h.num("charge_px")):
		at += dir
		if not Movement.can_stand(data, at):
			return false
		if at.distance_to(to) <= h.num("hit_radius_px"):
			return true
	return true


## 2-3: one tick of a flagellant's charge: charge_speed px (slowed with its walk) in 1 px steps along its locked direction. A step it may
## not stand on (a wall) ends the charge and stuns it (wall_stun); a step into the light ends it; the first player up (outside the light,
## not dodging) within hit_radius_px takes the blow and ends it; a dodging one is passed; charge_px ends it. An elite charges once more.
func _charge(h: HereticSim, players: Array[Player]) -> void:
	var dist: float = h.num("charge_speed") / Config.NET_TICK_RATE * heretic_speed(h) / maxf(h.base_speed(), 0.001)
	h.walking = true
	h.facing = RigData.facing_toward(h.pos, h.pos + h.attack_dir)
	var gone: float = 0.0
	while gone < dist:
		var step: float = minf(1.0, dist - gone)
		var next: Vector2 = h.pos + h.attack_dir * step
		if not Movement.can_stand(data, next):
			count("charge_walls")
			if h.num_i("wall_stun") > 0:
				_crack_rock(Movement.blocked_cells(data, Movement.feet_box(next)), h.pos, 0)
			var stun_pct: int = roundi(h.trick_num("stun_pct")) if h.oath else 100
			_end_charge(h, h.num_i("wall_stun") == 0, players)
			if h.num_i("wall_stun") > 0:
				stun_heretic(h, h.num_i("wall_stun") * stun_pct / 100)  # R75: a hound is only stopped
			return
		if not Config.HERETIC_ENTERS_LIGHT and not Combat.box_outside_light(data, safe, next):
			count("charge_lit")
			_end_charge(h, true, players)
			return
		h.pos = next
		gone += step
		h.charge_px += step
		for p: Player in players:
			var pid: int = p.get_instance_id()
			if not p.vitals.alive() or h.charge_passed.has(pid) or p.sim_position.distance_to(h.pos) > h.num("hit_radius_px"):
				continue
			if not Config.HERETIC_ENTERS_LIGHT and in_light(p.sim_position):
				continue
			if not Combat.ground_clear(data, h.pos, p.sim_position):
				continue  # behind a village's thin fence (whole tiles keep them farther apart): it runs on, into the fence
			var ev: int = p.take_hit(h.num_i("damage"), true, false, Element.Hit.BLOW, p.sim_position - h.attack_dir * Config.TILE)
			p.struck_by(h.kind, ev)
			if ev & PlayerSim.DOWNED:
				count("downed")
			if ev & PlayerSim.HURT:
				count("player_hits")
				count("charge_hits")
			if ev & (PlayerSim.HURT | PlayerSim.SHED):  # a thief's husk stops it as he would
				_end_charge(h, true, players)
				return
			count("player_hits_dodged")
			near_miss(p)
			h.charge_passed[pid] = true
		if Config.CHARGE_HURTS_FOES and h.kind == HereticSim.FLAGELLANT:
			_run_down(h)
		if h.charge_px >= h.num("charge_px"):
			_end_charge(h, true, players)
			return


## Config.CHARGE_HURTS_FOES: those `h` runs into where it is now (not one behind its back as it sets off).
func _run_down(h: HereticSim) -> void:
	for o: HereticSim in heretics:
		if o == h or not o.alive() or h.charge_passed.has(-o.id) or o.pos.distance_to(h.pos) > h.num("hit_radius_px") \
				or (o.pos - h.pos).dot(h.attack_dir) < 0.0 or not Combat.ground_clear(data, h.pos, o.pos):
			continue
		h.charge_passed[-o.id] = true
		hit_heretic(o, h.num_i("damage"), h.target_id if h.has_target else 0)
		count("charge_foes")


## 2-3: a flagellant's charge ends: an elite with a charge left (`again`: not into a wall) crouches again, shorter (elite_gap ticks),
## aimed anew at its target among `players` if it still has one; otherwise back to the chase with its cooldown. 2-4a: counted in
## attacks_started, so a host's batch goes out at once (the one place an attack's ticks or aim turn inside it, and where a client that draws
## the run ahead of its data has to stop).
func _end_charge(h: HereticSim, again: bool, players: Array[Player]) -> void:
	attacks_started += 1
	h.walking = false
	h.charge_px = 0.0
	h.charge_passed.clear()
	if again and h.extra_left > 0:
		h.extra_left -= 1
		h.state_ticks = maxi(h.telegraph() - h.num_i("elite_gap"), 0)
		var p: Player = _target_here(h, players)
		if p != null and p.sim_position != h.pos:
			h.attack_dir = (p.sim_position - h.pos).normalized()
			h.facing = RigData.facing_toward(h.pos, p.sim_position)
		count("charges_again")
		return
	h.lunged = true
	h.oath = false
	h.state = HereticSim.State.CHASE
	h.state_ticks = 0
	h.cooldown = h.cooldown_ticks()


## 2-3: whom a priest casts on now (null: nobody): the most wounded other live heretic within cast_range_px with nothing between (the
## lowest HP share; a heal), else the nearest engaged one (it has a target) without a shield (a shield). Sets cast_kind.
func _cast_choice(h: HereticSim) -> HereticSim:
	if h.trick and not h.spent:
		var fallen: HereticSim = _fallen_near(h)
		if fallen != null:
			h.cast_kind = HereticSim.Cast.RAISE
			return fallen
	var wounded: HereticSim = null
	var share: float = 1.0
	var bare: HereticSim = null
	var bare_d: float = INF
	for o: HereticSim in _cast_range(h):
		if _cast_blocked(o):
			continue  # 2-3 R73: the herbalist's poison
		var s: float = float(o.hp) / maxi(o.max_hp(), 1)
		if s < share:
			wounded = o
			share = s
		var dd: float = h.pos.distance_to(o.pos)
		if o.has_target and o.shield <= 0 and dd < bare_d:
			bare = o
			bare_d = dd
	if wounded != null:
		h.cast_kind = HereticSim.Cast.HEAL
		return wounded
	h.cast_kind = HereticSim.Cast.SHIELD
	return bare


## Named elites: the nearest fallen ordinary heretic (no corrupted one) priest `h` can raise; `id`: that one only (null: none).
func _fallen_near(h: HereticSim, id: int = 0) -> HereticSim:
	var best: HereticSim = null
	for o: HereticSim in heretics:
		if o.alive() or o.elite or o.corrupted() or (id != 0 and o.id != id) or h.pos.distance_to(o.pos) > h.num("cast_range_px") \
				or not Combat.line_clear(data, Combat.body_point(h.pos), Combat.body_point(o.pos)):
			continue
		if best == null or h.pos.distance_to(o.pos) < h.pos.distance_to(best.pos):
			best = o
	return best


## 2-3: the other live heretics within a priest's cast_range_px, nothing blocking a shot between (in the arena's order).
func _cast_range(h: HereticSim) -> Array[HereticSim]:
	var out: Array[HereticSim] = []
	for o: HereticSim in heretics:
		if o == h or not o.alive() or h.pos.distance_to(o.pos) > h.num("cast_range_px"):
			continue
		if Combat.line_clear(data, Combat.body_point(h.pos), Combat.body_point(o.pos)):
			out.append(o)
	return out


## 2-3: the priest's cast lands (the telegraph's end) on the heretic it chose when it started, still alive and in range: a heal of heal_hp
## (up to its full HP) or a shield of shield_hp for shield_ticks (an elite shields up to elite_shields engaged ones in range, its chosen
## first). Fizzles otherwise.
func _cast(h: HereticSim) -> void:
	if h.cast_kind == HereticSim.Cast.RAISE:
		var fallen: HereticSim = _fallen_near(h, h.cast_on)
		if fallen == null:
			count("casts_fizzled")
			return
		fallen.state = HereticSim.State.IDLE
		fallen.state_ticks = 0
		fallen.hp = maxi(fallen.max_hp() * roundi(h.trick_num("hp_pct")) / 100, 1)
		fallen.heal_ticks = Config.HERETIC_HEAL_SHOW_TICKS
		fallen.look_now = true
		h.spent = true
		count("raised")
		return
	var on: HereticSim = null
	var near: Array[HereticSim] = _cast_range(h)
	for o: HereticSim in near:
		if o.id == h.cast_on:
			on = o
	if on == null:
		count("casts_fizzled")
		return
	if _cast_blocked(on):
		count("casts_fizzled")
		count("casts_poison_blocked")  # 2-3 R73: poisoned since the priest started
		return
	if h.cast_kind == HereticSim.Cast.HEAL:
		on.hp = mini(on.hp + h.num_i("heal_hp"), on.max_hp())
		on.heal_ticks = Config.HERETIC_HEAL_SHOW_TICKS  # its picture (the heretic's view)
		count("heals")
		return
	var given: Array[HereticSim] = [on]
	if h.again():
		for o: HereticSim in near:
			if given.size() >= h.num_i("elite_shields"):
				break
			if o != on and o.has_target and o.shield <= 0 and not _cast_blocked(o):
				given.append(o)
	for o: HereticSim in given:
		o.shield = h.num_i("shield_hp")
		o.shield_ticks = h.num_i("shield_ticks")
		count("shields")


## 2-3: what of `amount` damage gets past heretic `h`'s shield (the shield takes what it can and breaks at 0).
func _shielded(h: HereticSim, amount: int) -> int:
	if h.shield <= 0 or amount <= 0:
		return amount
	var taken: int = mini(h.shield, amount)
	h.shield -= taken
	count("shield_absorbed", taken)
	if h.shield <= 0:
		h.shield_ticks = 0
		add_burst(BurstKind.SHIELD_BREAK, h.pos, Config.SKILL_HEAL_SHOW_RADIUS_PX)  # a client sees and hears it break by this
		count("shields_broken")
	return amount - taken


## 2-3 R73 (● gameplay-design §8, the herbalist's answer to the priest): a poisoned heretic gets no priest's heal or shield
## (Config.POISON_BLOCKS_PRIEST).
func _cast_blocked(o: HereticSim) -> bool:
	return Config.POISON_BLOCKS_PRIEST and o.poison_ticks > 0


## 2-3 R73 (● gameplay-design §8, the archer's answer to the priest): the piercing arrow breaks heretic `h`'s shield whole before its hit
## (Config.PIERCE_BREAKS_SHIELD), so all of the arrow's damage reaches the HP. Returns whether one broke.
func pierce_shield(h: HereticSim) -> bool:
	if not Config.PIERCE_BREAKS_SHIELD or h.shield <= 0:
		return false
	h.shield = 0
	h.shield_ticks = 0
	add_burst(BurstKind.SHIELD_BREAK, h.pos, Config.SKILL_HEAL_SHOW_RADIUS_PX)
	count("shields_broken")
	count("shields_pierced")
	return true


## 2-3 R73 (● gameplay-design §8, the miner's answer to the flagellant): whether the rockfall's rocks give heretic `h` a wall's stun: a
## flagellant in its attack (Config.ROCKS_DAZE_IN_CROUCH: its crouch too, else only the run).
func rocks_daze(h: HereticSim) -> bool:
	if not Config.ROCKS_DAZE_CHARGE or h.kind != HereticSim.FLAGELLANT or not h.alive() or h.state != HereticSim.State.ATTACK:
		return false
	return Config.ROCKS_DAZE_IN_CROUCH or h.state_ticks >= h.telegraph()


## 2-3 R73 (● gameplay-design §8, the cleric's answer to the firebomb): puts out every burning ground whose circle meets the circle of
## `radius` round `at` with nothing blocking a shot between the two middles (Config.HOLY_DOUSES_FIRE; audit 1211: Combat.ground_clear).
## Returns how many.
func douse_fires(at: Vector2, radius: float, owner: int = 0) -> int:
	if not Config.HOLY_DOUSES_FIRE:
		return 0
	return _put_out(func(fire: Fire) -> bool: return fire.pos.distance_to(at) <= radius + fire.radius and Combat.ground_clear(data, at, fire.pos), owner)


## The same for the ice dust thrown over tiles `cells` (Dust.Result.douses): every fire lying on one of them, whole.
func douse_on(cells: Array[Vector2i], owner: int = 0) -> int:
	return _put_out(func(fire: Fire) -> bool: return Purify.pool_on(Vector3(fire.pos.x, fire.pos.y, fire.radius), cells), owner)


## A plain blow of `p` with a third dungeon's weapon met somebody: one fire by his own feet burns Config.QUELL_TICKS less, and is out if it had no more.
func _quell(p: Player) -> void:
	var best: Fire = null
	var least: float = INF
	for fire: Fire in fires:
		var far: float = fire.pos.distance_to(p.sim_position)
		if not fire.quelled and far < least and far <= Config.QUELL_PX + fire.radius and Combat.ground_clear(data, p.sim_position, fire.pos):
			best = fire
			least = far
	if best == null:
		return
	count("fires_quelled")
	if best.ticks - best.age <= Config.QUELL_TICKS:
		_put_out(func(fire: Fire) -> bool: return fire == best, p.get_instance_id())
		return
	best.quelled = true
	best.ticks -= Config.QUELL_TICKS
	add_burst(BurstKind.FIRE_OUT, best.pos, best.radius, 0, p.get_instance_id())
	if logging:
		shot_events.append(NetProtocol.ground_of(best, NetProtocol.Ground.FIRE))  # a client counts a fire's ticks itself: told again, with those left to it


## The same of what he shot, as it lands: by his feet, wherever he is now, and once for one that flies on.
func _quell_from(s: Shot, players: Array[Player]) -> void:
	if not s.quells:
		return
	s.quells = false
	for p: Player in players:
		if p.get_instance_id() == s.owner_id and p.vitals.alive():
			_quell(p)


func _put_out(goes: Callable, owner: int) -> int:
	var left: Array[Fire] = []
	for fire: Fire in fires:
		if goes.call(fire):
			add_burst(BurstKind.FIRE_OUT, fire.pos, fire.radius, 0, owner)
			if logging:
				shot_events.append(NetProtocol.ground_end_of(fire, now))  # 2-4a
		else:
			left.append(fire)
	var n: int = fires.size() - left.size()
	if n > 0:
		fires = left
		_sync_pools()
		count("fires_doused", n)
		Collection.deed_by(owner, &"douse", n)
	return n


## 2-3: one tick of the bolts, the firebombs' flasks and the burning ground.
func _step_kind_fx(players: Array[Player]) -> void:
	_pool_clock += 1
	if not foe_things():
		return
	bolts = _step_bolts(bolts, players)
	spits = _step_bolts(spits, players)  # R75
	var in_air: Array[Flask] = []
	for f: Flask in bombs:
		_step_bomb(f)
		if not f.done:
			in_air.append(f)
	bombs = in_air
	if not (fires.is_empty() and pools.is_empty()):
		ground_frame = Engine.get_physics_frames()  # quality 12-11 (views)
	var burning: Array[Fire] = []
	for fire: Fire in fires:
		if fire.age % maxi(fire.interval, 1) == 0:
			pulsing = true
			_burn(fire, players)
			if fire.lava:
				_scald(fire)
			pulsing = false
		fire.age += 1
		if fire.age < fire.ticks:
			burning.append(fire)
	if burning.size() != fires.size():
		fires = burning
		_sync_pools()
	var lying: Array[Fire] = []  # R75: the corruption pools, the same way
	for pool: Fire in pools:
		if not pool.rising() and (pool.age - pool.rise) % maxi(pool.interval, 1) == 0:
			pulsing = true
			_burn(pool, players, "pool_hits", true)
			pulsing = false
		pool.age += 1
		var dry: int = Talents.dries(pool, players)
		pool.ticks -= dry
		pool.dried += dry
		if pool.age < pool.ticks:
			lying.append(pool)
		elif pool.lava:
			_lay_fire(pool.pos, Config.LAVA_SPILL_DAMAGE, Config.LAVA_SPILL_BURN_TICKS, pool.radius, Config.LAVA_SPILL_INTERVAL_TICKS)
			fires[-1].lava = true
		elif pool.great():
			_breath_lands(pool, players)
		if logging and pool.dried > 0:
			_tell_dry(pool)
	if lying.size() != pools.size():
		pools = lying
		_sync_pools()


## The great circle of the saint's breath is full (Fire.great): once its damage on every player up in it, outside the light and nothing between, as a pool's harm is
## told. A dash goes through it.
func _breath_lands(pool: Fire, players: Array[Player]) -> void:
	count("breath_landed")
	add_burst(BurstKind.BREATH, pool.pos, pool.radius)
	_burn(pool, players, "pool_hits")


## A client counts a pool's ticks itself: that this one goes sooner it hears as it begins to fade, and that it is gone.
func _tell_dry(pool: Fire) -> void:
	var left: int = pool.ticks - pool.age
	if left <= 0:
		shot_events.append(NetProtocol.ground_end_of(pool, now))
	elif left <= HereticKindsView.POOL_FADE_TICKS and not pool.told_dry:
		pool.told_dry = true
		shot_events.append(NetProtocol.pool_of(pool))


func _step_bolts(list: Array[BossFight.Bolt], players: Array[Player]) -> Array[BossFight.Bolt]:
	var flying: Array[BossFight.Bolt] = []
	for b: BossFight.Bolt in list:
		_step_bolt(b, players)
		if not b.done:
			flying.append(b)
	return flying


## 2-3: a pulse of burning ground `fire` on the players up in it (outside the light, nothing between). R75: a pool's or a bursting body's
## too (`key`: what its hits count as). R79: `pool` = a corruption pool's pulse (Player.take_hit: the silver armour's wearer does not flinch).
## A pool's pulse gives nobody invulnerability (● R84), so a second pool lying over the first waits here (for everyone, silver or not) as long
## as invulnerability would have lasted: pools over each other hurt and hold no faster than one, and any other blow still lands in between.
## So does the floor the demon or the lava sets burning (Fire.demon, Fire.lava; ○ 총괄): who stands in it is open to his blows. A bomb's, a heretic's still shields for a moment.
## Audit 1211: nothing between = Combat.ground_clear (a middle left at feet flush on a wall's line, or a player standing there, still counts).
func _burn(fire: Fire, players: Array[Player], key: String = "fire_hits", pool: bool = false) -> void:
	for p: Player in players:
		if not p.vitals.alive() or not _burns_at(fire, p.sim_position):
			continue
		var pid: int = p.get_instance_id()
		var steady: bool = pool and p.gear_on and Gear.steady(p.inventory)
		var bare: bool = pool or fire.demon or fire.lava
		if bare and _pool_next.get(pid, 0) > _pool_clock:
			continue
		var ev: int = p.take_hit(fire.damage, true, pool, Element.Hit.FIRE if key == "fire_hits" else Element.Hit.NONE, fire.pos if key == "burst_hits" else Vector2.INF)
		if bare and ev & PlayerSim.HURT:
			_pool_next[pid] = _pool_clock + Config.HURT_INVULN_TICKS
			p.vitals.invuln_ticks = 0
			if steady:
				count("steady_hits")
		if ev & PlayerSim.HURT:
			fire.hits += 1
			count("player_hits")
			count(key)
		else:
			count("player_hits_dodged")
		p.struck_by(StringName(key), ev)
		if ev & PlayerSim.DOWNED:
			count("downed")


## A pulse of lava that ran over on the foes in it: nobody's blow, so none of them turns or reels. What an elite leaves it leaves to who fought it just now.
func _scald(fire: Fire) -> void:
	for h: HereticSim in heretics:
		if in_circle(fire.pos, fire.radius, h):
			h.unearned = now - h.struck_at > Config.LAVA_LOOT_TICKS
			hit_heretic(h, Config.LAVA_SPILL_FOES, 0, false)
			h.unearned = h.unearned and not h.alive()
			count("lava_foes")
			if not h.alive():
				count("lava_kills")


func _burns_at(fire: Fire, feet: Vector2) -> bool:
	return feet.distance_to(fire.pos) <= fire.radius and (Config.HERETIC_ENTERS_LIGHT or not in_light(feet)) and Combat.ground_clear(data, fire.pos, feet)


## Whether `p` stands in a fire or a pool that will hurt him and break off his blow (a pool not of who is steady, Gear.steady; a fire not under the hat of
## Gear.stands_fire).
func burns(p: Player) -> bool:
	return not (p.gear_on and Gear.stands_fire(p.inventory, true)) and fires.any(func(f: Fire) -> bool: return _burns_at(f, p.sim_position)) or not (p.gear_on and Gear.steady(p.inventory)) \
			and pools.any(func(f: Fire) -> bool: return not f.rising() and _burns_at(f, p.sim_position))


## 2-3 (BossFight._step_bolt adapted): one tick of a crossbow bolt: its speed in steps of at most Config.SHOT_STEP_PX; a tile that stops a
## shot stops it before; the light stops it (the light rule: a heretic hurts nobody in it); the first player up whose drawn box it is inside
## takes it (a dodging one lets it pass); gone after its range.
func _step_bolt(b: BossFight.Bolt, players: Array[Player]) -> void:
	var slowly: bool = Talents.drags(b, players)
	if slowly != b.dragged:
		b.dragged = slowly
		b.turned = now
		b.turned_at = b.pos
		if logging:
			shot_events.append(NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.SPIT if b in spits else NetProtocol.FoeShot.BOLT))
	var share: float = Config.TALENT_DRAG_PCT / 100.0 if slowly else 1.0
	b.owed += 1.0 - share  # it goes as far as the line on the ground said, only later
	var dist: float = b.speed / Config.NET_TICK_RATE * share
	var steps: int = maxi(ceili(dist / Config.SHOT_STEP_PX), 1)
	for i: int in steps:
		var from: Vector2 = b.pos
		b.pos += b.dir * (dist / steps)
		var c: Vector2i = Aim.cell_of(b.pos)
		var cells: Array[Vector2i] = [c]
		if c != Aim.cell_of(from):
			cells = Combat.cells_on_line(from, b.pos)
		for cc: Vector2i in cells:
			if Combat.stops(data, cc, from, b.pos):
				if cc != c:
					b.pos = from
				_stop_bolt(b, "wall")
				return
		if casts.stops(from, b.pos):
			_stop_bolt(b, "bulwark")
			return
		if not Config.HERETIC_ENTERS_LIGHT and in_light(b.pos):
			_stop_bolt(b, "light")
			return
		var arrow: Shot = null if b in spits else swat.meets(shots, b)
		if arrow != null:
			b.knocked_by = arrow.owner_slot
			_stop_bolt(b, "struck")
			for p: Player in players:
				if p.get_instance_id() == arrow.owner_id:
					p.show_swat(b.pos)
			return
		var by: Player = null if b in spits else swat.takes(data, b)
		if by != null:
			b.knocked_by = slot_of(by.get_instance_id())
			_stop_bolt(b, "struck")
			by.show_swat(b.pos)
			return
		for p: Player in players:
			var pid: int = p.get_instance_id()
			if not p.vitals.alive() or b.dodged.has(pid) or not Combat.shot_hits_body(b.pos, p.sim_position) or not _gets_at(b.pos, p.sim_position):
				continue
			if not Config.HERETIC_ENTERS_LIGHT and in_light(p.sim_position):
				continue  # 2-3 review: a player inside the light is safe from a bolt still outside it (like the knife, the charge, the fire)
			var ev: int = p.take_hit(b.damage, true, false, Element.Hit.SHOT, p.sim_position - b.dir * Config.TILE)
			p.struck_by(HereticSim.ROOT if b in spits else HereticSim.CROSSBOW, ev)
			if ev & PlayerSim.DOWNED:
				count("downed")
			if ev & PlayerSim.HURT:
				count("player_hits")
			if ev & (PlayerSim.HURT | PlayerSim.SHED):
				_stop_bolt(b, "player")
				return
			count("player_hits_dodged")
			near_miss(p)
			b.dodged[pid] = true
		if Config.SPIT_BURSTS_BLOATED and b in spits and _in_belly(b):
			return
	if b.owed >= 1.0:
		b.owed -= 1.0
	else:
		b.left -= 1
	if b.left <= 0:
		_stop_bolt(b, "spent")


## Config.SPIT_BURSTS_BLOATED: whether spit `b` has come to a bloated one, in which it ends. (A guest's machine does not ask: no spit it flies by itself is in
## `spits`, and it is told where each ended.)
func _in_belly(b: BossFight.Bolt) -> bool:
	for h: HereticSim in heretics:
		if h.kind == HereticSim.BLOATED and h.alive() and not h.untried and Combat.shot_hits_body(b.pos, h.pos) and _gets_at(b.pos, h.pos):
			_stop_bolt(b, "foe")
			hit_heretic(h, h.hp, b.meant_for)
			return true
	return false


func _stop_bolt(b: BossFight.Bolt, why: String) -> void:
	b.done = true
	b.stopped_by = why
	if logging:
		shot_events.append(NetProtocol.foe_bolt_end_of(b, now))  # 2-4a
	count("bolt_" + why)


## 2-3 (_step_flask adapted): one tick of a firebomb's flask: flask_points toward its spot; a tile that stops a shot breaks it there; at its
## spot it breaks. Where it breaks the ground burns (outside the light; in it the fire goes out at once).
func _step_bomb(f: Flask) -> void:
	var arrive: bool = flask_arrives(f.pos, f.target)
	for to: Vector2 in flask_points(f.pos, f.target):
		var from: Vector2 = f.pos
		for c: Vector2i in Combat.cells_on_line(from, to):
			if Combat.stops(data, c, from, to):
				f.stopped_by = "wall"
				_burst_bomb(f, from)
				return
		f.pos = to
	if arrive:
		f.stopped_by = "landed"
		_burst_bomb(f, f.target)


func _burst_bomb(f: Flask, at: Vector2) -> void:
	f.done = true
	f.pos = at
	var feet: Vector2 = at + Vector2(0.0, Config.FEET_HEIGHT / 2.0)  # the body point back to the ground
	var lit: bool = not Config.HERETIC_ENTERS_LIGHT and in_light(feet)
	if logging:
		shot_events.append(NetProtocol.foe_bomb_end_of(f, now, lit))  # 2-4a: then the fire it leaves
	if lit:
		count("bombs_fizzled")
		return
	_lay_fire(feet, f.grade)
	shake(feet, HereticSim.kind_num(HereticSim.FIREBOMB, "fire_radius_px"), 0)


## The demon's embers landed at `at` (BossFight._leave_fire): a fire of its own size and time, never in the light. Returns whether it burns there.
func lay_boss_fire(at: Vector2, radius: float, damage: int, ticks: int, interval: int) -> bool:
	if not Config.HERETIC_ENTERS_LIGHT and in_light(at):
		return false
	_lay_fire(at, damage, ticks, radius, interval, true)
	return true


## How many of them burn now.
func boss_fires() -> int:
	return fires.reduce(func(n: int, fire: Fire) -> int: return n + int(fire.demon), 0)


## They go out: all of them (the fight is over), or those with their middle within `px` of `at` (rubble came down there), which are seen going out. Returns how
## many.
func clear_boss_fires(at: Vector2 = Vector2.INF, px: float = 0.0) -> int:
	var left: Array[Fire] = []
	for fire: Fire in fires:
		if not fire.demon or at != Vector2.INF and fire.pos.distance_to(at) > px:
			left.append(fire)
			continue
		if at != Vector2.INF:
			add_burst(BurstKind.FIRE_OUT, fire.pos, fire.radius)
		if logging:
			shot_events.append(NetProtocol.ground_end_of(fire, now))
	var gone: int = fires.size() - left.size()
	fires = left
	if gone > 0:
		_sync_pools()
	return gone


## A firebomb's burning ground at `feet`, or one of a size, an interval and a boss of its own (lay_boss_fire).
func _lay_fire(feet: Vector2, damage: int, ticks: int = 0, radius: float = 0.0, interval: int = 0, demon: bool = false) -> void:
	var k: StringName = HereticSim.FIREBOMB
	var fire: Fire = Fire.new()
	fire.id = _fx_id
	_fx_id += 1
	fire.pos = feet
	fire.radius = radius if radius > 0.0 else HereticSim.kind_num(k, "fire_radius_px")
	fire.ticks = ticks if ticks > 0 else roundi(HereticSim.kind_num(k, "fire_ticks"))
	fire.interval = interval if interval > 0 else roundi(HereticSim.kind_num(k, "fire_interval"))
	fire.damage = damage
	fire.demon = demon
	fire.born = now
	fires.append(fire)
	_sync_pools()
	if logging:
		shot_events.append(NetProtocol.ground_of(fire, NetProtocol.Ground.FIRE))  # 2-4a
	count("fires")


## Whether the elite of the first dungeon whose drops begin at serial `serial` has iron on it (Config.ELITE_IRON_ONE_IN), mixed as Element.elite_crystal is.
static func iron_on(serial: int) -> bool:
	return absi(hash(Vector2i(serial, Config.ELITE_IRON_ONE_IN))) % Config.ELITE_IRON_ONE_IN == 0


## `n` of `item` on tile `c`, or as near to it as one may lie (MAX_DROPS: not at all).
func drop_on(c: Vector2i, item: StringName, n: int) -> void:
	if data.drops.size() + drops_due.size() >= Config.MAX_DROPS:
		count("drops_lost")
		return
	var free: Vector2i = WorldItems.bag_cell(data, spawn_feet(c))
	drops_due.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), item, n, ItemDB.normalize_grade(item),
		(c if free == Walls.NO_CELL else free) * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2))))


## 2-3 (● §9 R70 "정예는 … 보상이 더 크다"): an elite killed leaves Config.HERETIC_ELITE_DROPS on its tile (the bag's tile rule, a creature's
## spread; at Config.MAX_DROPS on the map the rest is lost), put down with the next step's edits (audit #19: fitted to the cap again then,
## _fit_drops_due). An ordinary heretic drops nothing.
func _drop_elite_reward(h: HereticSim) -> void:
	if not kinds_on or not (h.elite or h.bearer or h.laden) or h.unearned:
		return
	count("elite_kills" if h.elite else "bearer_kills" if h.bearer else "laden_kills")
	var c: Vector2i = WorldItems.bag_cell(data, h.pos)
	if c == Walls.NO_CELL:
		c = Aim.feet_cell(h.pos)
	var centre: Vector2i = c * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2)
	var rows: Array = Config.HAULER_DROPS if h.laden else Config.BEARER_DROPS if not h.elite else (Config.THIRD_ELITE_DROPS if h.deep() else Config.CORRUPTED_ELITE_DROPS if h.corrupted() else Config.HERETIC_ELITE_DROPS)  # R75
	if h.elite and not h.corrupted() and data.map_id == Config.MAP_DUNGEON and iron_on(data.new_drop_id()):
		rows = rows + [[&"ore_iron", 1]]
		count("elite_iron")
	var n: int = rows.size()
	for i: int in n:
		if data.drops.size() + drops_due.size() >= Config.MAX_DROPS:
			count("drops_lost")
			continue
		var row: Array = rows[i]
		var item: StringName = row[0]
		var how_many: int = row[1]
		var serial: int = data.new_drop_id()
		if item == Config.ANY_CRYSTAL:
			item = Element.elite_crystal(serial)  # R89
		# Three rows reach the next tile by a pixel: F at this one would leave the last.
		var at: Vector2i = centre + Vector2i(mini((2 * i - (n - 1)) * Config.CREATURE_DROP_SPREAD_PX / 2, Config.TILE / 2 - 1), 0)
		drops_due.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(serial, item, how_many,
			ItemDB.normalize_grade(item), at)))
