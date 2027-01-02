class_name BossFight
extends RefCounted
## M12a: the heretic leader's fight in the first dungeon (● game-concept §6, §11, §12; every number and rule PROVISIONAL, Config "M12a"):
## its room (world/boss_room.gd), the boss (combat/boss_sim.gd), its three attacks with their telegraphs (cleave, fire volley, burning
## ground), phase 2 and its two heretics, the reset, its death and the relics, and the cracked support pillars (● §12 R49: the miner
## breaks them, their debris falls). The arena of its map owns it (Arena.boss: offline Main makes one for the dungeon; a session has none
## until M12c) and calls it from every path that can hit a heretic, so every attack of every class and skill reaches the boss (zeal, the
## tier-1 weapon's damage and the collection's arrow benefit are in the damage those paths already pass), and steps it after its heretics.
## Pure data and rules like the arena; the views are combat/boss_view.gd and combat/boss_fight_view.gd.
##
## Determinism: its own RandomNumberGenerator (the world seed, the dungeon's map id and Config.BOSS_SALT: tests/test_boss_keeps.gd proves the
## heretic spawns, prayer directions and creature spawns are main's) and the game clock (ticks).
##
## The pillars stand on WorldData.blockers (walking, dashing, the heretics and the boss, shots and sight stop there like at a station). A
## blow on one is the miner's alone (● gameplay-design §3.0 R11 class-only column "보스전 지형 상호작용"): the miner's pickaxe (basic or
## tier-1, Arena.player_attack) and a miner's damaging skill (the slam, the heavy strike or any weapon skill a miner swings, the rockfall)
## that reaches it count a hit; anyone else's swing, weapon skill or shot that meets it shows the refused mark (the M11b creature rule's
## EffectMarks.Kind.REFUSED) and does nothing. Config.BOSS_PILLARS "hits_per_state" hits a state; the third state change breaks it: dust
## over its fall circle for the telegraph, then the debris lands (Config "M12a" BOSS_PILLARS, BOSS debris_*). Without a miner the boss is
## still beaten by fighting (lower ceiling, no block).
##
## M12c (sessions): the host's dungeon arena owns one too (SessionHost._setup_combat) and with the arena's `logging` on every change a client
## draws goes out as a wire event on the arena's shot events (NetProtocol.ShotEvent kinds BOSS_ATTACK .. PILLAR: an attack's start with its
## telegraph's numbers, an attack or the fire stopped early, a bolt let go and stopped, a burning circle, a pillar's state after a blow, a
## refusal, its breaking, its debris landing, its restoring); its body goes in the map's enemy batch (NetProtocol.boss_of). The dungeon's
## snapshot carries its site (site_bytes: the room, the home, the pillars and their hits). A client draws a mirror (BossFight.mirror: never
## stepped; net/net_boss.gd fills it from those messages) through the same views.
##
## 2-3 (● gameplay-design §9 R77, Config "boss 2"): the corrupted saint is this class too (`id` BossSim.SAINT: setup_saint, offline Main's second
## dungeon): its numbers (BossSim.own), its attacks (the scatter's circles that leave corruption pools, the cross's beams, the slam), its room
## (BossRoom.for_saint), its random stream (SAINT_SALT), its relic (SAINT_RELIC), its flag (WorldProgress.boss2_defeated) and its phase-2 call.
## And so is the third dungeon's demon (BossSim.DEMON, docs/design/foes.md 8): saintly() is what it has of the saint, saint() what it has not: no pool is its
## ward, it does not wait for a scatter to call, and where its circles land fire is left (_leave_fire).
## Every other rule above is shared. Its pools are the arena's (Arena.pools, marked `saint`: the cap, the clean-up), so whatever clears a pool
## clears them; standing on any pool it takes Config.BOSS2 pool_damage_pct of a blow (hit(), the one place every blow comes through). 2-4c: a
## session host runs it like the leader (setup_for): its events go on the wire (the scatter's circles, the call's RISE), its body in the
## second dungeon's batch, and that map's snapshot carries its site (WorldSnapshot.raw_bytes `wire`; a world file keeps it in BOS2 alone).

## M12c: the boss site a dungeon snapshot carries (net/world_snapshot.gd): the room (its rect as DungeonGen made it, the face row
## included), the boss's home tile, the pillars' tiles in order and each one's hits and whether it lies as rubble.
class Site:
	extends RefCounted
	var room: Rect2i = Rect2i()
	var home: Vector2i = Vector2i.ZERO
	var pillars: Array[Vector2i] = []
	var hits: PackedInt32Array = PackedInt32Array()
	var fallen: Array[bool] = []

	## The room as a layout (its walkable rows, home and pillars; its doorways are its map's to say: mirror).
	func layout() -> BossRoom.Layout:
		var out: BossRoom.Layout = BossRoom.Layout.new()
		out.room = room
		out.walk = BossRoom.walk_of(room)
		out.home_tile = home
		out.pillars = pillars.duplicate()
		return out

	func describe() -> String:
		var parts: PackedStringArray = []
		for i: int in pillars.size():
			parts.append("%d,%d:%d%s" % [pillars[i].x, pillars[i].y, hits[i], "R" if fallen[i] else ""])
		return "room=%d,%d %dx%d home=%d,%d pillars=%s" % [room.position.x, room.position.y, room.size.x, room.size.y, home.x, home.y,
			" ".join(parts)]


## One cracked support pillar on its tile.
class Pillar:
	extends RefCounted
	var tile: Vector2i = Vector2i.ZERO
	## Landed miner blows.
	var hits: int = 0
	## Ticks left of the dust before the debris lands (-1 = not falling).
	var falling: int = -1
	## The debris landed: rubble now (walkable, Config.PILLAR_RUBBLE_BLOCKS).
	var fallen: bool = false
	## Who broke it (node instance id: the debris's threat on the boss is his).
	var broken_by: int = 0
	## Display: the refused mark's ticks left, a hit's flash.
	var refused_ticks: int = 0
	var flash_ticks: int = 0
	## Whose the last landed blow was (node instance id) and how he struck, as HereticSim's hurt_by and hurt_how (Feel.pillar_hit). A guest's machine works it out.
	var struck_by: int = 0
	var struck_how: HereticSim.Struck = HereticSim.Struck.AFAR
	## R83: its fall circle's radius (BossFight.fall_radius_for: the leader's Config.BOSS_PILLARS, the others' SAINT_FALL_RADIUS_PX).
	var fall_radius: float = 32.0

	## 0 intact, 1 cracked, 2 badly cracked, 3 broken (a stub and rubble; falling or fallen).
	func look() -> int:
		if fallen or falling >= 0:
			return 3
		return mini(hits / hits_per_state(), 2)

	## It still blocks (the stub stands while its debris is coming down).
	func blocks() -> bool:
		return not fallen or Config.PILLAR_RUBBLE_BLOCKS

	## A blow may land (neither breaking nor broken).
	func whole() -> bool:
		return not fallen and falling < 0

	func centre() -> Vector2:
		return (Vector2(tile) + Vector2(0.5, 0.5)) * Config.TILE

	static func hits_per_state() -> int:
		return maxi(roundi(Config.BOSS_PILLARS["hits_per_state"]), 1)


## A fire bolt of the volley (code-drawn: combat/boss_fight_view.gd).
class Bolt:
	extends RefCounted
	var id: int = 0
	## Ground point (the body-point height; drawn Config.SHOT_DRAW_LIFT_PX higher like a shot) and unit direction.
	var pos: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2.RIGHT
	var speed: float = 0.0
	var left: int = 0
	var damage: int = 0
	var done: bool = false
	## "", "wall", "player", "spent", "quiet" (the fight ended or reset).
	var stopped_by: String = ""
	## Which way it goes that a swing knocked out of the air (Swat; "struck").
	var knocked: Vector2 = Vector2.ZERO
	var knocked_by: int = 0  # his slot, in a session
	## Talents.SPITS: it goes slowly now (shown: HereticKindsView), and the part of a tick of its way it still has for that.
	var dragged: bool = false
	var owed: float = 0.0
	## The host tick at which that changed last (-1: never), and where it was before that tick's step (NetProtocol.foe_bolt_of).
	var turned: int = -1
	var turned_at: Vector2 = Vector2.ZERO
	## Players it passed while they dodged (node instance ids: a dash through it).
	var dodged: Dictionary[int, bool] = {}
	## A root's spit: whom it was meant for (his node instance id; 0: nobody any more). The host's alone.
	var meant_for: int = 0
	## M12c: the tick it was let go, where from and its direction's angle (a late client gets it as a let-go event).
	var born: int = 0
	var origin: Vector2 = Vector2.ZERO
	var angle: float = 0.0
	## 2-3: the heretic that let it go (a crossbow's bolt, a root's spit: Arena._bolt_of; 0: the boss's own).
	var shooter: int = 0


## A circle of the burning ground: it waits `telegraph` ticks (the warning), erupts, then burns `show` ticks (display only).
class Circle:
	extends RefCounted
	var id: int = 0
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var age: int = 0
	var telegraph: int = 0
	var damage: int = 0
	var show: int = 0
	var erupted: bool = false
	## Players it hurt when it erupted.
	var hits: int = 0
	## M12c: the tick it was put down (age 0).
	var born: int = 0
	## 2-3: the saint's scatter: it leaves a corruption pool where it lands.
	var pool: bool = false
	## R79: of the scatter its call waits for: when it lands, the saint calls (_step_circles).
	var call: bool = false

	func left() -> int:
		return maxi(telegraph - age, 0)


## 2-3: a beam of the saint's cross or the demon's fan: a line on the ground while the telegraph runs, then (struck) the light for `show` ticks.
class Beam:
	extends RefCounted
	var id: int = 0
	## Its start (the saint's body point), unit direction and how far it goes (px: cut where a wall or a standing pillar stops it).
	var from: Vector2 = Vector2.ZERO
	var dir: Vector2 = Vector2.RIGHT
	var length: float = 0.0
	## How far it goes where nothing stops it.
	var reach: float = 0.0
	var half_width: float = 0.0
	var age: int = 0
	var telegraph: int = 0
	var struck: bool = false
	## Struck: the ticks it is drawn and how many of them are over.
	var show: int = 0
	var shown: int = 0

	## `point` (a player's body point) lies on it.
	func covers(point: Vector2) -> bool:
		var v: Vector2 = point - from
		var along: float = v.dot(dir)
		return along >= 0.0 and along <= length and absf(v.cross(dir)) <= half_width


## 2-3: something the saint did that only shows (combat/saint_view.gd plays its strip): &"land" a scatter circle hit, &"slam", &"rise" a root
## came out of a pool.
class Flash:
	extends RefCounted
	var id: int = 0
	var what: StringName = &""
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var age: int = 0
	## 2-4c: the scatter circle whose landing this is (_leave_pool). The map entry sends it again while this shows (snapshot_events), so
	## an entering client derives this flash as from a circle it saw land.
	var circle: Circle = null


## Where a pillar's debris landed (display only: the dust settling, combat/boss_fight_view.gd).
class Debris:
	extends RefCounted
	var id: int = 0
	var pos: Vector2 = Vector2.ZERO
	var radius: float = 0.0
	var age: int = 0
	var boss_hit: bool = false
	var players_hit: int = 0

## IMPL: how long a landed debris and an erupted circle stay drawn (ticks), the boss's pierce key in a piercing arrow's list (heretic ids
## count from 1 up, creature ids negated: 0 is free) and the add spots tried around the boss (px) in order.
const DEBRIS_SHOW_TICKS: int = 30
const PIERCE_KEY: int = 0
const ADD_SPOTS: Array[Vector2] = [Vector2(28, 0), Vector2(-28, 0), Vector2(0, 24), Vector2(0, -24), Vector2(24, 20), Vector2(-24, 20),
	Vector2(24, -20), Vector2(-24, -20), Vector2(44, 0), Vector2(-44, 0)]
## 2-3 (IMPL): the cross's two sets of beams (+ and x), the draws a scatter makes for its free circles (the last third anywhere in the room), how
## long a Flash lives and how far apart two roots come up (px).
const CROSS_PLUS: Array[Vector2] = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
const CROSS_X: Array[Vector2] = [Vector2(0.70710678, 0.70710678), Vector2(-0.70710678, 0.70710678), Vector2(-0.70710678, -0.70710678),
	Vector2(0.70710678, -0.70710678)]
const SCATTER_TRIES: int = 90
const FLASH_TICKS: int = 48
const ROOT_GAP_PX: float = 24.0
## PROVISIONAL (R83, the report's "발 1칸 안"): a pool this near a player's feet raises no root; ROOT_RING_TILES: how far round it the root may
## rise instead.
const ROOT_FEET_PX: float = 16.0
const ROOT_RING_TILES: int = 2

## 2-3: which boss this is (BossSim.LEADER, SAINT, DEMON).
var id: StringName = BossSim.LEADER
## The arena that owns it (weak: the arena holds the fight, Arena.boss; a strong reference both ways would never be freed).
var _arena: WeakRef = null
var data: WorldData
var room: BossRoom.Layout
## R112: its room is a wide dungeon's, longer than its sight: it sees whoever is in there from end to end (can_target).
var whole_room: bool = false
## Null when the dungeon has no boss room.
var sim: BossSim = null
var pillars: Array[Pillar] = []
## The fight that is on, or the last one won (null: none, or it went home). Offline and on the host.
var record: FightRecord = null
var bolts: Array[Bolt] = []
var circles: Array[Circle] = []
var debris: Array[Debris] = []
## 2-3, the saint's: the cross's beams and what only shows.
var beams: Array[Beam] = []
var flashes: Array[Flash] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var next_id: int = 1
## Counters for logs and tests.
var stats: Dictionary[String, int] = {}
## Config.BOSS_ASIDE: when (fight ticks) it last went for whom (node instance ids), whom the blow under way is aimed at, and at which of the blow's ticks a
## circle comes up under another (-1: at none).
var _minded: Dictionary[int, int] = {}
var _aimed_at: int = 0
var _aside_at: int = -1
## What happened since Main last took them (it prints them as EVENSONG_BOSS lines).
var events: PackedStringArray = []
## World edits waiting for the arena to return (a relic that did not fit, lying at its player's feet).
var pending_edits: Array[EditLog.WorldEdit] = []
## The relics given at the kill: per player node instance id, into the inventory and onto the ground.
var relics_given: Dictionary[int, int] = {}
var relics_dropped: Dictionary[int, int] = {}
## The players of the map at the last step (offline and tests: a blow that wakes or kills it between two steps counts them, _players_here).
var _players: Array[Player] = []
## M12c-fix (review): who is on its map right now, in the map's fixed order (a session host: SessionHost.players_on for the dungeon). A blow
## from a member's frame lands before this tick's step, after a member may have left (its Player freed) or taken the stairs either way since
## the last step: the wake's player count and the kill's relics read this, never the last step's list (_players_here). Unset: _players.
var players_now: Callable = Callable()
## A session's host: whether this player is on his way out (SessionHost.is_leaving): his bag is with him already.
var away: Callable = Callable()
## Test hooks (--test-boss-hp, --test-boss-attack; tests): its HP when it wakes (0 = its max) and the only attack it uses (NONE = drawn).
var test_hp: int = 0
## How near its feet one wakes it, in its room (Config.BOSS wake_px). INF: anywhere in there (the saint, and one that is put up to be fought: --test-boss).
var wakes_within: float = INF
## Dead before, called back at the relic bench (call_back) and not killed since.
var called: bool = false
## The last kill's: whether it was a called one's; what it put into whose bag (instance ids; a called one's reward, a first kill's relic), and the classes
## whose share lies where it stood (indices in Config.CLASSES): they paid and were not there, or were on their way out (`away`) as it fell for the first time.
var call_won: bool = false
var rewarded: Dictionary[int, Array] = {}
var shares_left: Array[int] = []
var test_attack: int = BossSim.Attack.NONE
## Test hook (tests that only count blows): awake, it neither walks, picks a target nor attacks (its timers, hits and effects run on).
var frozen: bool = false
## M12c: the arena tick its last step ran on (a pillar breaking before this tick's step lands a tick sooner: pillar_event's dust count).
var _step_tick: int = -1


## For the dungeon of world seed `world_seed` on `p_arena` (its data): the room from the seed (BossRoom.for_seed).
func setup(p_arena: Arena, world_seed: int) -> void:
	setup_with(p_arena, BossRoom.for_seed(world_seed, p_arena.data.size), world_seed)


## 2-4c: the fight of map `map` (BossSim.who_on: the leader in the first dungeon, the saint in the second) for world seed `world_seed` on
## `p_arena`: offline Main.ensure_combat and a session host's SessionHost._setup_boss make theirs here.
func setup_for(p_arena: Arena, map: int, world_seed: int) -> void:
	match BossSim.who_on(map):
		BossSim.SAINT:
			setup_saint(p_arena, world_seed)
		BossSim.DEMON:
			setup_demon_with(p_arena, BossRoom.for_demon(world_seed, p_arena.data.size), world_seed)
		_:
			setup(p_arena, world_seed)


## 2-3 (● R77): the corrupted saint for the second dungeon of world seed `world_seed` on `p_arena`. 2-4c: a session host's arena too.
func setup_saint(p_arena: Arena, world_seed: int) -> void:
	setup_saint_with(p_arena, BossRoom.for_saint(world_seed, p_arena.data.size), world_seed)


func setup_saint_with(p_arena: Arena, p_room: BossRoom.Layout, world_seed: int) -> void:
	id = BossSim.SAINT
	setup_with(p_arena, p_room, world_seed)


func setup_demon_with(p_arena: Arena, p_room: BossRoom.Layout, world_seed: int) -> void:
	id = BossSim.DEMON
	setup_with(p_arena, p_room, world_seed)


func saint() -> bool:
	return id == BossSim.SAINT


## It fights as the saint does (BossSim.like): thrown circles that leave something on the floor, beams, a circle round itself.
func saintly() -> bool:
	return id != BossSim.LEADER


## Which of WorldProgress.BOSSES it is, and its call.
func number() -> int:
	return WorldProgress.boss_on(BossSim.map_of(id))


func call_id() -> StringName:
	return WorldProgress.call_of(id)


## For a given room (tests put one on a bare map).
func setup_with(p_arena: Arena, p_room: BossRoom.Layout, world_seed: int) -> void:
	_unblock_all()  # M12c-fix (review): a fight set up again frees its old pillars' tiles first (they were cleared before this ran)
	_arena = weakref(p_arena)
	data = p_arena.data
	data.boss_fight = self  # M12c: the dungeon's snapshot carries its site (2-4c: the saint's on the wire only, WorldSnapshot.raw_bytes)
	rng.seed = hash([world_seed, BossSim.map_of(id), Config.DEMON_SALT if id == BossSim.DEMON else Config.SAINT_SALT if saint() else Config.BOSS_SALT])
	room = p_room
	whole_room = DungeonSet.of(data.size).wide
	stats.clear()
	events.clear()
	pending_edits.clear()
	bolts.clear()
	circles.clear()
	debris.clear()
	beams.clear()
	flashes.clear()
	pillars.clear()
	sim = null
	if not room.has_room():
		return
	for t: Vector2i in room.pillars:
		var p: Pillar = Pillar.new()
		p.tile = t
		p.fall_radius = fall_radius_for(id)
		pillars.append(p)
	sim = BossSim.new()
	sim.id = id
	sim.home = room.home_feet()
	sim.pos = sim.home
	wakes_within = sim.own("wake_px")
	sim.hp_max = sim.own_hp_for(1)
	sim.hp = sim.hp_max
	if WorldProgress.won(data, id) and not Config.BOSS_RESPAWNS:
		sim.state = BossSim.State.DEAD  # killed before (the flag): it lies there, its pillars as rubble
		sim.state_ticks = sim.own_i("reset_ticks")
		sim.hp = 0
		for p: Pillar in pillars:
			p.fallen = true
			p.hits = Pillar.hits_per_state() * 3  # M12c-fix (review): rubble as after a live kill (the wire's broken count; hits 0 decoded as bad)
	_block_standing()
	if saintly():
		sim.home = _free_home()
		sim.pos = sim.home


## 2-3: the saint's home feet, or the nearest tile's of its room it can stand on (an older save may have a piece built on the home tile: the room
## stood empty).
func _free_home() -> Vector2:
	var home: Vector2 = room.home_feet()
	var best: Vector2 = home
	var best_d: float = INF
	if Movement.can_stand(data, home):
		return home
	for y: int in range(room.walk.position.y, room.walk.end.y):
		for x: int in range(room.walk.position.x, room.walk.end.x):
			var at: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if at.distance_squared_to(home) < best_d and Movement.can_stand(data, at):
				best = at
				best_d = at.distance_squared_to(home)
	return best


## M12c: a client's mirror of the host's fight on `p_arena` (Arena.mirror) from a snapshot's `site`: the room, the boss asleep at home (dead and
## lying there when `defeated`), the pillars with their hits and rubble, blocking where they stand (this client's prediction walks round
## them like the host's players). Never stepped: net/net_boss.gd sets what the views draw from the host's messages. 2-4c: `who` the boss of its
## map (BossSim.who_on: the saint on the second dungeon), its own HP and death; its home is the site's (the host's, wherever _free_home put it).
## R83: the fall circle's radius of boss `who`'s pillars (px).
static func fall_radius_for(who: StringName) -> float:
	return Config.SAINT_FALL_RADIUS_PX if who != BossSim.LEADER else Config.BOSS_PILLARS["fall_radius_px"]


static func mirror(p_arena: Arena, site: Site, defeated: bool, who: StringName = BossSim.LEADER) -> BossFight:
	var f: BossFight = BossFight.new()
	f.id = who
	f._arena = weakref(p_arena)
	f.data = p_arena.data
	f.data.boss_fight = f
	f.room = site.layout()
	f.room.doors = BossRoom.doorways(f.data, f.room.walk)
	for i: int in site.pillars.size():
		var p: Pillar = Pillar.new()
		p.tile = site.pillars[i]
		p.hits = site.hits[i]
		p.fallen = site.fallen[i]
		p.fall_radius = fall_radius_for(who)
		f.pillars.append(p)
	f.sim = BossSim.new()
	f.sim.id = who
	f.sim.home = f.room.home_feet()
	f.sim.pos = f.sim.home
	f.sim.hp_max = f.sim.own_hp_for(1)
	f.sim.hp = f.sim.hp_max
	if defeated:
		f.sim.state = BossSim.State.DEAD
		f.sim.state_ticks = f.sim.own_i("reset_ticks")
		f.sim.hp = 0
	f._block_standing()
	return f


## M12c: this fight's site as its map's snapshot carries it (Site; the hits cut to the broken state's).
func site() -> Site:
	var out: Site = Site.new()
	if room == null or not room.has_room():
		return out
	out.room = room.room
	out.home = room.home_tile
	if saintly() and sim != null:
		out.home = Aim.cell_of(sim.home)  # 2-4c: _free_home may have moved it off a piece built on the room's home tile
	for p: Pillar in pillars:
		out.pillars.append(p.tile)
		out.hits.append(mini(p.hits, Pillar.hits_per_state() * 3))
		out.fallen.append(p.fallen)
	return out


## M12c: pillar `i` as the host says it is (a client's mirror: its hits, its dust ticks left (-1 = none), rubble); blocks where it stands.
func set_pillar_state(i: int, hits: int, falling: int, fallen: bool) -> void:
	if i < 0 or i >= pillars.size():
		return
	var p: Pillar = pillars[i]
	p.hits = hits
	p.falling = falling
	p.fallen = fallen
	_block_standing()


## M13 review (WorldSave.apply_boss), audit 2: a dead fight's pillars as `hits` / `fallen` have them (standing, cracked or rubble; a broken one
## lies as rubble: the quiet arena lays a falling one down at once). setup lays every pillar of a dead boss down, right for one dead by the flag,
## not for one killed in play with pillars still standing: a loaded world and a client that lost its host (its mirror's site) keep them. Nothing
## while it lives (its reset stands them whole).
func keep_dead_pillars(hits: PackedInt32Array, fallen: Array[bool]) -> void:
	if sim == null or sim.state != BossSim.State.DEAD:
		return
	var broken: int = Pillar.hits_per_state() * 3
	for i: int in mini(mini(hits.size(), fallen.size()), pillars.size()):
		var down: bool = fallen[i] or hits[i] >= broken
		set_pillar_state(i, broken if down else hits[i], -1, down)


## Audit 2: the site of the fight on map `data` while it lies dead (a session client's mirror, before the session drops it), else null.
static func dead_site_on(data: WorldData) -> Site:
	var f: BossFight = data.boss_fight if data != null else null
	return f.site() if f != null and f.defeated() else null


## The arena that owns it.
func arena() -> Arena:
	if _arena == null:
		return null
	var a: Arena = _arena.get_ref()
	return a


func stat(key: String) -> int:
	var v: int = stats.get(key, 0)
	return v


func count(key: String, n: int = 1) -> void:
	var v: int = stats.get(key, 0)
	stats[key] = v + n


func note(text: String) -> void:
	events.append(text)


## M12c: an event a client draws goes out with the arena's shot events (a session host's arena: `logging` on; offline and a mirror: none;
## 2-4c: the saint's too).
func _wire(e: NetProtocol.ShotEvent) -> void:
	var a: Arena = arena()
	if a != null and a.logging:
		a.shot_events.append(e)


func _now() -> int:
	var a: Arena = arena()
	return a.now if a != null else 0


## M12c: the attack under way as its start event (a late client's too: its start tick is now less the ticks it ran).
func attack_event() -> NetProtocol.ShotEvent:
	var b: BossSim = sim
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.BOSS_ATTACK
	e.tick = _now() - b.state_ticks
	e.sub = b.attack
	e.face = b.facing
	e.pos = b.pos
	e.angle = b.attack_dir.angle()
	e.base = b.volley_base
	e.count = b.volley_dirs.size()
	if b.attack == BossSim.Attack.CROSS:
		e.count = NetProtocol.BOSS_CROSS_PLUS if posmod(b.crosses - 1, 2) == 0 else NetProtocol.BOSS_CROSS_X  # 2-4c: _aim_cross counted it
	return e


## M12c: the attack under way (`attack`) and / or the fire in the air and on the ground (`fire`) stopped this tick.
func _stop_event(attack: bool, fire: bool) -> void:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.BOSS_STOP
	e.tick = _now()
	e.flags = (NetProtocol.BOSS_STOP_ATTACK if attack else 0) | (NetProtocol.BOSS_STOP_FIRE if fire else 0)
	if e.flags != 0:
		_wire(e)


## M12c: bolt `bolt`'s let-go event (with its own tick and origin: a late client flies it from there).
static func bolt_event(bolt: Bolt) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.BOLT
	e.id = bolt.id
	e.tick = bolt.born
	e.pos = bolt.origin
	e.angle = bolt.angle
	return e


## M12c: circle `c`'s event (its tick of age 0).
static func circle_event(c: Circle) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.CIRCLE
	e.id = c.id
	e.tick = c.born
	e.pos = c.pos
	e.radius = c.radius
	e.ticks = c.telegraph
	return e


## M12c: pillar `i`'s state now, with what happened to it this tick (`flags`: NetProtocol.PILLAR_* beyond the rubble bit).
func pillar_event(i: int, flags: int = 0) -> NetProtocol.ShotEvent:
	var p: Pillar = pillars[i]
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.PILLAR
	e.id = i
	e.tick = _now()
	e.hits = mini(p.hits, Pillar.hits_per_state() * 3)
	# The dust's ticks left counted from this tick's end: a pillar broken before this tick's step loses one more in it.
	e.falling = maxi(p.falling - (0 if _step_tick == _now() else 1), 0) if p.falling >= 0 else -1
	e.flags = flags | (NetProtocol.PILLAR_FALLEN if p.fallen else 0)
	return e


## M12c: what a player arriving on this map needs to draw the fight as it is (a late joiner, a map entry): the attack under way, the
## bolts in the air, the circles waiting or burning (2-4c: and the scatter's landed ones whose flash still shows), every pillar's state.
func snapshot_events() -> Array[NetProtocol.ShotEvent]:
	var out: Array[NetProtocol.ShotEvent] = []
	if sim == null:
		return out
	if sim.state == BossSim.State.ATTACK and sim.attack != BossSim.Attack.NONE:
		out.append(attack_event())
	for bolt: Bolt in bolts:
		if not bolt.done:
			out.append(bolt_event(bolt))
	for c: Circle in circles:
		out.append(circle_event(c))
	for fl: Flash in flashes:
		if fl.circle != null:
			out.append(circle_event(fl.circle))  # 2-4c: landed, its flash still showing
	for i: int in pillars.size():
		out.append(pillar_event(i))
	return out


## The events since the last call (cleared).
func take_events() -> PackedStringArray:
	var out: PackedStringArray = events
	events = PackedStringArray()
	return out


func defeated() -> bool:
	return sim != null and not sim.alive()


## Audit 2: the feet a blocking piece, a station or a closing door may not cover: where it stands while it lives (asleep too) and its home (a
## reset puts it back there, and a call once it is dead). Inside a piece its attacks, which start at its body point, would land on nobody.
func feet() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if sim != null:
		if sim.alive():
			out.append(sim.pos)
		out.append(sim.home)
	return out


## Why it may not be called back now ("" = it may; Crafting's reasons).
func call_refusal() -> String:
	if sim == null:
		return Crafting.WHY_NO_CALL
	if called or sim.alive():
		return Crafting.WHY_CALLED
	for p: Player in _players_here():
		if room.holds(p.sim_position):
			return Crafting.WHY_ROOM_TAKEN  # a pillar would stand up on him
	var free: bool = Movement.can_stand(data, sim.home)  # an older save may have pieces there (since: feet, pillar_ground)
	for p: Pillar in pillars:
		free = free and data.get_value(WorldData.Layer.PLACEABLE, p.tile) == 0 and (data.blockers.has(p.tile) or not Movement.is_blocked(data, p.tile))  # one it left standing is its own
	return "" if free else Crafting.WHY_ROOM_BUILT


## A dead boss stands asleep in its room again, whole, its pillars too; that it was killed stays (WorldProgress: the spread, the entrance).
func call_back() -> void:
	called = true
	if sim != null and not sim.alive():
		sim.hp_max = sim.own_hp_for(1)  # not what those who killed it had made of it; its next wake counts them again
		reset("called")
		if data.collection != null:
			data.collection.meet_anew(sim)


## Audit 2: feet() of the fight on map `data` (WorldData.boss_fight: a session host's, offline and a client's mirror; 2-4c: the saint's on its
## map too). WorldItems.place, Building.refusal and the doorway's rule read it, so every caller's bodies count it.
static func feet_on(data: WorldData) -> Array[Vector2]:
	var f: BossFight = data.boss_fight if data != null else null
	return f.feet() if f != null else [] as Array[Vector2]


## Whether what covers `px` is refused (WHY_BODY) for a dead boss's empty home: it may be called back to it, but nobody is to be seen there.
static func empty_home(data: WorldData, px: Rect2) -> bool:
	var f: BossFight = data.boss_fight if data != null else null
	return f != null and f.defeated() and px.intersects(Movement.feet_box(f.sim.home))


## Whether a pillar of the boss on map `data` stands on tile `c`, or lies there as rubble: when the fight starts over (a dead one: called back) it stands again, and
## what was built on it meanwhile stood inside it.
static func pillar_ground(data: WorldData, c: Vector2i) -> bool:
	var f: BossFight = data.boss_fight if data != null else null
	if f == null or f.sim == null:
		return false
	for p: Pillar in f.pillars:
		if p.tile == c:
			return true
	return false


## `feet`, or when a standing pillar is on them (it was rubble a moment ago, or when the world was saved) the nearest free tile around: from
## inside it there is no way out and nothing hits.
static func off_pillars(d: WorldData, feet: Vector2) -> Vector2:
	var box: Rect2 = Movement.feet_box(feet)
	var under: bool = false
	for t: Vector2i in d.blockers:
		under = under or Rect2(t * Config.TILE, Vector2i.ONE * Config.TILE).intersects(box)
	if not under:
		return feet
	var best: Vector2 = feet
	var c: Vector2i = Vector2i((feet / Config.TILE).floor())
	for y: int in range(c.y - 2, c.y + 3):
		for x: int in range(c.x - 2, c.x + 3):
			var at: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if Movement.can_stand(d, at) and (best == feet or at.distance_squared_to(feet) < best.distance_squared_to(feet)):
				best = at
	return best


func _block_standing() -> void:
	for p: Pillar in pillars:
		if p.blocks():
			data.blockers[p.tile] = true
		else:
			data.blockers.erase(p.tile)


func _unblock_all() -> void:
	if data == null:
		return
	for p: Pillar in pillars:
		data.blockers.erase(p.tile)


# --- one tick -----------------------------------------------------------------------------------------------------

## One tick after the map's heretics (`players`: the players on this map, in a fixed order). Returns world edits (the relics' drops).
func step(players: Array[Player]) -> Array[EditLog.WorldEdit]:
	_players = players
	_step_tick = _now()
	var edits: Array[EditLog.WorldEdit] = take_edits()
	if sim == null:
		return edits
	sim.clock += 1
	_step_bolts(players)
	_step_circles(players)
	_step_beams()
	_age_debris()
	match sim.state:
		BossSim.State.SLEEP:
			for p: Player in players:
				if p.vitals.alive() and room.holds(p.sim_position) and p.sim_position.distance_to(sim.pos) < wakes_within:
					wake(players)
					break
		BossSim.State.DEAD:
			sim.state_ticks += 1
		_:
			_step_awake(players)
	_step_pillars(players)  # last: a debris landing this tick stuns from the next one, its whole length
	edits.append_array(take_edits())
	return edits


## The edits waiting (cleared).
func take_edits() -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = pending_edits
	pending_edits = []
	return out


## The map's last player left (Arena.on_emptied): an awake fight resets at once (home, full, its adds gone, the pillars back), the fire
## in the air is gone.
func on_emptied() -> void:
	if sim == null:
		return
	if sim.awake():
		reset("emptied")
	elif not bolts.is_empty() or not circles.is_empty():
		_stop_event(false, true)  # M12c
	_quiet()


## Whether tile `c` is floor of the room of one that sleeps on while people go by (wakes_within): nobody else comes up there till it wakes (Arena.kept_quiet).
## Whoever passed met them there, and the fight with them woke it.
func sleeps_at(c: Vector2i) -> bool:
	return sim != null and sim.state == BossSim.State.SLEEP and wakes_within < INF and room.walk.has_point(c)


## It wakes (a living player came near it, wakes_within, or a blow landed): its max HP from the players on its map now.
func wake(players: Array[Player]) -> void:
	if sim == null or sim.state != BossSim.State.SLEEP:
		return
	sim.woke_with = maxi(players.size(), 1)
	sim.fight_ticks = 0
	sim.hp_max = sim.own_hp_for(sim.woke_with)
	sim.hp = sim.hp_max if test_hp <= 0 else mini(test_hp, sim.hp_max)
	sim.phase = 1
	sim.state = BossSim.State.CHASE
	sim.state_ticks = 0
	sim.recover = sim.own_i("recover_ticks") / 2
	sim.empty_ticks = 0
	record = FightRecord.new()
	_minded.clear()
	count("woke")
	note("woke players=%d hp=%d" % [sim.woke_with, sim.hp_max])


## More players on its map than it woke with (or grew for): its HP and max grow by the same share, so waking it alone and calling the others in
## gains nothing. Nobody's leaving makes it smaller. (A test's own HP stays: test_hp.)
func _grow(players: int) -> void:
	if players <= sim.woke_with or test_hp > 0:
		return
	var was: int = sim.hp_max
	sim.woke_with = players
	sim.hp_max = sim.own_hp_for(players)
	sim.hp = mini(ceili(float(sim.hp) * sim.hp_max / was), sim.hp_max)
	count("grew")
	note("grew players=%d hp=%d/%d" % [players, sim.hp, sim.hp_max])


func _step_awake(players: Array[Player]) -> void:
	var b: BossSim = sim
	_grow(players.size())
	if record != null:
		record.step(players)
		for p: Player in players:
			p.fights(record)
	b.state_ticks += 1
	b.fight_ticks += 1
	if b.flash_ticks > 0:
		b.flash_ticks -= 1
	if b.ward_ticks > 0:
		b.ward_ticks -= 1
	if b.stun_immune > 0:
		b.stun_immune -= 1
	if b.alert_ticks > 0:
		b.alert_ticks -= 1
	if b.keep_ticks > 0:
		b.keep_ticks -= 1
	if b.exposed_ticks > 0:
		b.exposed_ticks -= 1
	b.slow_tick()
	if b.taunt_ticks > 0:
		b.taunt_ticks -= 1
		if b.taunt_ticks == 0 or not Arena._up_here(b.taunt_by, players):
			b.taunt_ticks = 0
			b.taunt_by = 0
	if b.poison_ticks > 0:
		_tick_poison()
		if not b.alive():
			return
	if b.state == BossSim.State.RETURN:
		_go_home()
		return
	var anyone: bool = false
	for p: Player in players:
		if p.vitals.alive() and (room.holds(p.sim_position) or p.get_instance_id() == b.target_id):
			anyone = true  # R83 (the 12-11 report's dungeon1-4): its clock stands while it goes after a live target outside the room too
			break
	b.empty_ticks = 0 if anyone else b.empty_ticks + 1
	if b.empty_ticks >= sim.own_i("reset_ticks") or b.pos.distance_to(b.home) > sim.own("leash_px"):
		_start_return("left alone" if b.empty_ticks >= sim.own_i("reset_ticks") else "dragged too far")
		return
	if b.stun_ticks > 0:
		b.stun_ticks -= 1
		b.walking = false
		return
	if frozen:
		b.walking = false
		return
	if b.state == BossSim.State.ATTACK:
		b.walking = false
		if b.state_ticks == _aside_at:
			_aside(players)
		if b.attack != BossSim.Attack.BURN and b.state_ticks == BossSim.strike_tick(b.attack):
			_strike(players)
		if b.state_ticks >= BossSim.attack_length(b.attack):
			_end_attack()
		return
	b.walking = false
	var t: Player = pick_target(players)
	if b.recover > 0:
		b.recover -= 1
	if t == null:
		b.target_id = 0
		return
	b.target_id = t.get_instance_id()
	var d: Vector2 = t.sim_position - b.pos
	if b.recover == 0:
		_start_attack(t, players)
		return
	b.facing = RigData.facing_toward(b.pos, t.sim_position)
	var stop: float = BossSim.attack_num(_near_attack(), "trigger_px") * 0.75
	var own: Combat.Attack = Combat.attack_for(Combat.class_weapon(t.class_id())) if saintly() else null
	if own != null and own.kind == Combat.Kind.MELEE:
		stop = Config.SAINT_STOP_PX  # quality 12-11: into a melee class's reach (its class weapon, not the slot in hand)
	if d.length() > stop:
		_move_toward(t.sim_position, b.speed())


## The blow it has for who is near.
func _near_attack() -> int:
	return BossSim.Attack.CRUSH if id == BossSim.DEMON else BossSim.Attack.SLAM if saint() else BossSim.Attack.CLEAVE


## The ticks before its next attack: Config.BOSS recover_ticks (phase 2: x phase2_cadence_pct).
func cadence() -> int:
	var r: int = sim.own_i("recover_ticks")
	if sim.phase >= 2:
		r = roundi(r * sim.own("phase2_cadence_pct") / 100.0)
	return maxi(r, 1)


func _end_attack() -> void:
	sim.state = BossSim.State.CHASE
	sim.state_ticks = 0
	sim.attack = BossSim.Attack.NONE
	sim.volley_dirs.clear()
	sim.recover = cadence()
	if not beams.is_empty() and not beams[0].struck:
		beams.clear()  # 2-3: a cross stopped before its light (a stun)


## The target its next attack goes at (pick_target), the attack drawn from Config.BOSS_ATTACKS' weights (near: within the cleave's
## trigger, else far) with its own stream.
func _start_attack(t: Player, players: Array[Player]) -> void:
	if saintly():
		_start_saint_attack(t, players)
		return
	var b: BossSim = sim
	var d: Vector2 = t.sim_position - b.pos
	var near: bool = d.length() <= BossSim.attack_num(BossSim.Attack.CLEAVE, "trigger_px")
	var key: String = "weight_near" if near else "weight_far"
	var total: int = 0
	for a: int in [BossSim.Attack.CLEAVE, BossSim.Attack.VOLLEY, BossSim.Attack.BURN]:
		total += BossSim.attack_int(a, key)
	if total <= 0:
		return
	var roll: int = rng.randi_range(1, total)
	var pick: int = BossSim.Attack.CLEAVE
	for a: int in [BossSim.Attack.CLEAVE, BossSim.Attack.VOLLEY, BossSim.Attack.BURN]:
		roll -= BossSim.attack_int(a, key)
		if roll <= 0:
			pick = a
			break
	if BossSim.LEADER_ATTACKS.has(test_attack):
		pick = test_attack
	begin_attack(pick, t, players)


## 2-3: the saint's choice: Config.BOSS2_ATTACKS' weights (near: within the slam's trigger, else far; no cross at a target its beams do not
## reach), one draw of its own stream. The demon's the same way.
func _start_saint_attack(t: Player, players: Array[Player]) -> void:
	var d: float = t.sim_position.distance_to(sim.pos)
	var key: String = "weight_near" if d <= BossSim.attack_num(_near_attack(), "trigger_px") else "weight_far"
	var all: Array[int] = BossSim.attacks_of(id)
	var weights: PackedInt32Array = []
	var total: int = 0
	for a: int in all:
		var w: int = BossSim.attack_int(a, key)
		if BossSim.like(a) == BossSim.Attack.CROSS and d > BossSim.attack_num(a, "length_px"):
			w = 0
		weights.append(w)
		total += w
	if total <= 0:
		return
	if call_waits():
		begin_attack(BossSim.Attack.SCATTER, t, players)  # ● R79: whatever the weights (and --test-boss-attack) say
		return
	var roll: int = rng.randi_range(1, total)
	var pick: int = all[0]
	for i: int in weights.size():
		roll -= weights[i]
		if roll <= 0:
			pick = all[i]
			break
	if all.has(test_attack):
		pick = test_attack
	begin_attack(pick, t, players)


## 2-3 (● gameplay-design §9 R79 "절반이 되면 흩뿌리기를 먼저 한 번 하고 나서 부른다"): in phase 2 the saint has not called yet and no scatter of its
## call is on its way: its next attack is that scatter (one that put no circle down is tried again). Nothing is stored: the reset, the way home and
## its death end it with the circles and the phase.
func call_waits() -> bool:
	if not saint() or sim.phase < 2 or sim.adds_called:
		return false
	for c: Circle in circles:
		if c.call and not c.erupted:
			return false
	return true


## Starts attack `a` at player `t` (tests call it directly): it faces `t` and stands for the telegraph. A volley's bolt directions and the
## burn's circles are set now, so their warnings show where they will go.
func begin_attack(a: int, t: Player, players: Array[Player]) -> void:
	var b: BossSim = sim
	var d: Vector2 = t.sim_position - b.pos
	b.facing = RigData.facing_toward(b.pos, t.sim_position)
	b.attack_dir = d.normalized() if d.length_squared() > 0.0001 else Vector2(PlayerSim.facing_vector(b.facing))
	b.attack_at = t.sim_position
	b.attack = a
	b.state = BossSim.State.ATTACK
	b.state_ticks = 0
	b.walking = false
	b.volley_dirs.clear()
	b.volley_base = 0.0
	count("attacks")
	count("attack_" + BossSim.ATTACK_NAMES[a])
	if a == BossSim.Attack.VOLLEY:
		var n: int = sim.own_i("phase2_bolts") if b.phase >= 2 else BossSim.attack_int(a, "bolts")
		var from: Vector2 = Combat.body_point(b.pos)
		var aim: Vector2 = Combat.body_point(t.sim_position) - from
		b.volley_base = aim.angle() if aim.length_squared() > 0.0001 else b.attack_dir.angle()
		b.volley_dirs = BossSim.volley_dirs_for(b.volley_base, n)
	var placed: Array[Circle] = []
	if a == BossSim.Attack.BURN:
		for q: Player in burn_targets(players):
			placed.append(_circle_at(a, q.sim_position))
			_minded[q.get_instance_id()] = b.fight_ticks
	if BossSim.like(a) == BossSim.Attack.SCATTER:
		placed = _place_scatter(a, t, players)  # 2-3; 2-4c: its circles go on the wire like the burn's
	elif a == BossSim.Attack.CROSS:
		_aim_cross()
	elif a == BossSim.Attack.FAN:
		beams = fan_beams(Combat.body_point(b.pos), b.attack_dir)
		for m: Beam in beams:
			m.id = _new_id()
	_minded[t.get_instance_id()] = b.fight_ticks
	_aimed_at = t.get_instance_id()
	_aside_at = _aside_tick(a)
	_wire(attack_event())  # M12c: its telegraph's numbers, then the circles it put down
	for c2: Circle in placed:
		_wire(circle_event(c2))
	note("attack %s at=%d,%d" % [BossSim.ATTACK_NAMES[a], roundi(t.sim_position.x), roundi(t.sim_position.y)])


## The players the burn's circles go under: the valid targets (can_target), the highest threat first, then the nearer, at most
## Config.BOSS_ATTACKS burn "circles".
func burn_targets(players: Array[Player]) -> Array[Player]:
	return targets_by_threat(players, BossSim.attack_int(BossSim.Attack.BURN, "circles"))


## The valid targets in burn_targets' order, at most `most`.
func targets_by_threat(players: Array[Player], most: int) -> Array[Player]:
	var valid: Array[Player] = []
	for p: Player in players:
		if can_target(p):
			valid.append(p)
	var b: BossSim = sim
	valid.sort_custom(func(x: Player, y: Player) -> bool:
		var tx: int = b.threat_of(x.get_instance_id())
		var ty: int = b.threat_of(y.get_instance_id())
		if tx != ty:
			return tx > ty
		return x.sim_position.distance_squared_to(b.pos) < y.sim_position.distance_squared_to(b.pos))
	return valid.slice(0, most)


## 2-3: the circles of scatter `a` (Config.BOSS2_ATTACKS scatter, the demon's embers): one under each target, the others drawn round `t` on open floor of the room apart
## from each other, the last draws anywhere in the room (a target in a corner or outside it). Returns them.
func _place_scatter(a: int, t: Player, players: Array[Player]) -> Array[Circle]:
	var n: int = sim.own_i("phase2_circles") if sim.phase >= 2 else BossSim.attack_int(a, "circles")
	var for_call: bool = call_waits()
	var spots: Array[Vector2] = []
	for q: Player in targets_by_threat(players, n):
		spots.append(q.sim_position)
		_minded[q.get_instance_id()] = sim.fight_ticks
	var gap: float = BossSim.attack_num(a, "gap_px")
	var floor_px: Rect2 = room.floor_px()
	for i: int in SCATTER_TRIES:
		if spots.size() >= n:
			break
		var at: Vector2 = t.sim_position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(BossSim.attack_num(a, "spread_min_px"),
			BossSim.attack_num(a, "spread_max_px"))
		if i >= SCATTER_TRIES * 2 / 3:
			at = floor_px.position + Vector2(rng.randf(), rng.randf()) * floor_px.size
		var apart: bool = true
		for s: Vector2 in spots:
			apart = apart and s.distance_to(at) >= gap
		if apart and room.holds(at) and Movement.can_stand(data, at):
			spots.append(at)
	var out: Array[Circle] = []
	for at: Vector2 in spots:
		var c: Circle = _circle_at(a, at)
		c.call = for_call
		out.append(c)
	count("scatter_circles", spots.size())
	return out


## A circle of attack `a` (the leader's burn, the saint's scatter: that leaves a pool, the demon's embers: a fire) comes up at `at`.
func _circle_at(a: int, at: Vector2) -> Circle:
	var c: Circle = Circle.new()
	c.id = _new_id()
	c.pos = at
	c.radius = BossSim.attack_num(a, "radius_px")
	c.telegraph = BossSim.attack_int(a, "telegraph")
	c.damage = BossSim.attack_int(a, "damage")
	c.pool = BossSim.like(a) == BossSim.Attack.SCATTER
	c.show = 0 if c.pool else BossSim.attack_int(a, "show_ticks")
	c.born = _now()
	circles.append(c)
	return c


# --- the others ----------------------------------------------------------------------------------------------------------------

## Whose circles come up under the others (Config.BOSS_ASIDE).
func _aside_attack() -> int:
	return BossSim.Attack.EMBERS if id == BossSim.DEMON else BossSim.Attack.SCATTER if saint() else BossSim.Attack.BURN


## The tick of attack `a` at which they do, so that they go off Config.BOSS_ASIDE apart_ticks after its blow (-1: an attack of circles, under as many as it can).
func _aside_tick(a: int) -> int:
	if a == _aside_attack():
		return -1
	return maxi(BossSim.strike_tick(a) + Config.BOSS_ASIDE["apart_ticks"] - BossSim.attack_int(_aside_attack(), "telegraph"), 1)


## A blow aimed at one is under way: a circle comes up under another, the one it has not gone for the longest (then the nearer). Not under somebody lifting a
## friend, nor while a paladin's taunt has the whole of its mind, nor before the saint's call has come (● R79: the scatter's first).
func _aside(players: Array[Player]) -> void:
	if sim.phase < Config.BOSS_ASIDE["from_phase"] or sim.taunted() or call_waits():
		return
	var up: int = 0
	var others: Array[Player] = []
	for p: Player in players:
		if can_target(p):
			up += 1
			if p.get_instance_id() != _aimed_at and not p.reviving:
				others.append(p)
	others.sort_custom(func(x: Player, y: Player) -> bool:
		var tx: int = _minded.get(x.get_instance_id(), -1)
		var ty: int = _minded.get(y.get_instance_id(), -1)
		return tx < ty if tx != ty else x.sim_position.distance_squared_to(sim.pos) < y.sim_position.distance_squared_to(sim.pos))
	for q: Player in others.slice(0, 2 if up >= Config.BOSS_ASIDE["two_from"] else 1):
		_minded[q.get_instance_id()] = sim.fight_ticks
		_wire(circle_event(_circle_at(_aside_attack(), q.sim_position)))
		count("asides")


## 2-3: the cross's four beams from its body point, + the first time of a fight and x the next, in turn.
func _aim_cross() -> void:
	beams = cross_beams(Combat.body_point(sim.pos), sim.crosses % 2 == 0)
	for m: Beam in beams:
		m.id = _new_id()
	sim.crosses += 1


## 2-4c: the cross's four beams from `from` (the saint's body point), + when `plus` else x, each cut where this map stops it (beam_reach), not
## yet aged, without ids (the host's fight gives them its own; a client's mirror draws the host's from a BOSS_ATTACK event, net/net_boss.gd).
func cross_beams(from: Vector2, plus: bool) -> Array[Beam]:
	return _beams_of(BossSim.Attack.CROSS, from, CROSS_PLUS if plus else CROSS_X)


## The demon's: Config.BOSS3_ATTACKS fan "lines" of them round `dir` (unit), spread_deg apart (on both sides, as cross_beams).
func fan_beams(from: Vector2, dir: Vector2) -> Array[Beam]:
	var a: int = BossSim.Attack.FAN
	var n: int = BossSim.attack_int(a, "lines")
	var ways: Array[Vector2] = []
	for i: int in n:
		ways.append(dir.rotated(deg_to_rad(BossSim.attack_num(a, "spread_deg")) * (float(i) - (n - 1) / 2.0)))
	return _beams_of(a, from, ways)


func _beams_of(a: int, from: Vector2, ways: Array[Vector2]) -> Array[Beam]:
	var out: Array[Beam] = []
	for dir: Vector2 in ways:
		var m: Beam = Beam.new()
		m.from = from
		m.dir = dir
		m.reach = BossSim.attack_num(a, "length_px")
		m.length = beam_reach(from, dir, m.reach)
		m.half_width = BossSim.attack_num(a, "half_width_px")
		m.telegraph = BossSim.attack_int(a, "telegraph")
		m.show = BossSim.attack_int(a, "show_ticks")
		out.append(m)
	return out


## 2-3: how far a beam from `from` along unit `dir` goes: `reach` (Config.BOSS2_ATTACKS cross length_px; its own, Beam.reach), less where its line meets a tile that
## stops a shot (walls, faces, blocking placeables, a standing pillar).
func beam_reach(from: Vector2, dir: Vector2, reach: float = BossSim.attack_num(BossSim.Attack.CROSS, "length_px")) -> float:
	for c: Vector2i in Combat.cells_on_line(from, from + dir * reach):
		if not Combat.blocks_line(data, c):
			continue
		var into: float = 0.0
		for axis: int in 2:
			if not is_zero_approx(dir[axis]):
				var edge: float = float((c[axis] + (0 if dir[axis] > 0.0 else 1)) * Config.TILE)
				into = maxf(into, (edge - from[axis]) / dir[axis])
		return minf(into, reach)
	return reach


## 2-3: the beams' tick: a waiting one is measured again (a pillar may have come down), a struck one goes out after its show ticks.
func _step_beams() -> void:
	if not flashes.is_empty():
		var showing: Array[Flash] = []
		for f: Flash in flashes:
			f.age += 1
			if f.age < FLASH_TICKS:
				showing.append(f)
		flashes = showing
	if beams.is_empty():
		return
	var lasting: Array[Beam] = []
	for m: Beam in beams:
		m.age += 1
		if m.struck:
			m.shown += 1
		else:
			m.length = beam_reach(m.from, m.dir, m.reach)
		if m.shown < m.show or not m.struck:
			lasting.append(m)
	beams = lasting


func _flash(what: StringName, at: Vector2, radius: float) -> void:
	var f: Flash = Flash.new()
	f.id = _new_id()
	f.what = what
	f.pos = at
	f.radius = radius
	flashes.append(f)


## The blow of the attack under way lands (its telegraph is over): the cleave hits, the volley's bolts fly.
func _strike(players: Array[Player]) -> void:
	var b: BossSim = sim
	match BossSim.like(b.attack):
		BossSim.Attack.CLEAVE:
			count("cleaves")
			var reach: float = BossSim.attack_num(BossSim.Attack.CLEAVE, "reach_px")
			var arc: float = BossSim.attack_num(BossSim.Attack.CLEAVE, "arc_deg")
			for p: Player in players:
				if not p.vitals.alive() or Combat.in_safe_light(data, arena().safe, p.sim_position):
					continue
				if Combat.melee_hits(data, b.pos, b.attack_dir, p.sim_position, reach, arc):
					_hurt_player(p, BossSim.attack_int(BossSim.Attack.CLEAVE, "damage"), "cleave", b.pos)
		BossSim.Attack.VOLLEY:
			count("volleys")
			var speed: float = BossSim.attack_num(BossSim.Attack.VOLLEY, "speed")
			var life: int = ceili(BossSim.attack_num(BossSim.Attack.VOLLEY, "range_px") / speed * Config.NET_TICK_RATE)
			for dir: Vector2 in b.volley_dirs:
				var bolt: Bolt = Bolt.new()
				bolt.id = _new_id()
				bolt.pos = Combat.body_point(b.pos)
				bolt.dir = dir
				bolt.speed = speed
				bolt.left = life
				bolt.damage = BossSim.attack_int(BossSim.Attack.VOLLEY, "damage")
				bolt.born = _now()
				bolt.origin = bolt.pos
				bolt.angle = dir.angle()
				bolts.append(bolt)
				count("bolts")
				_wire(bolt_event(bolt))  # M12c
		BossSim.Attack.CROSS:
			count("crosses")
			for m: Beam in beams:
				m.length = beam_reach(m.from, m.dir, m.reach)
				m.struck = true
			for p: Player in players:
				if not p.vitals.alive() or Combat.in_safe_light(data, arena().safe, p.sim_position):
					continue
				var body: Vector2 = Combat.body_point(p.sim_position)
				for m: Beam in beams:
					if m.covers(body) and Combat.line_clear(data, m.from, body):
						_hurt_player(p, BossSim.attack_int(b.attack, "damage"), BossSim.ATTACK_NAMES[b.attack], b.pos)
						break
		BossSim.Attack.SLAM:
			count("slams")
			var radius: float = BossSim.attack_num(b.attack, "radius_px")
			_flash(&"slam", b.pos, radius)
			for p: Player in players:
				if not p.vitals.alive() or Combat.in_safe_light(data, arena().safe, p.sim_position):
					continue
				if p.sim_position.distance_to(b.pos) <= radius \
						and Combat.line_clear(data, Combat.body_point(b.pos), Combat.body_point(p.sim_position)):
					_hurt_player(p, BossSim.attack_int(b.attack, "damage"), BossSim.ATTACK_NAMES[b.attack], b.pos)


## R89: how each of its attacks comes to a player (the armour's element, Element.guard; one not named: neither, the ground's fire and the debris).
const HITS: Dictionary[String, Element.Hit] = {"cleave": Element.Hit.BLOW, "slam": Element.Hit.BLOW, "cross": Element.Hit.SHOT, "bolt": Element.Hit.SHOT,
	"fan": Element.Hit.SHOT, "crush": Element.Hit.BLOW}


## A boss blow on player `p` (Player.take_hit: armour counts, a dash or the hit's invulnerability avoids it). Returns whether it hurt, or met a thief's husk
## (nobody is hurt, but a bolt goes no farther).
func _hurt_player(p: Player, amount: int, what: String, from: Vector2 = Vector2.INF) -> bool:
	var how: Element.Hit = HITS.get(what, Element.Hit.NONE)
	var ev: int = p.take_hit(amount, true, false, how, from)
	p.struck_by(StringName(what), ev)
	if ev & PlayerSim.HURT:
		count("player_hits")
		count("player_hits_" + what)
		if ev & PlayerSim.DOWNED:
			count("downed")
		return true
	if ev & PlayerSim.SHED:
		return true
	count("player_dodged")
	arena().near_miss(p)
	count("player_dodged_" + what)
	return false


func _new_id() -> int:
	next_id += 1
	return next_id - 1


# --- targets, threat --------------------------------------------------------------------------------------------------

## A player it may go after (its target, the burn's circles): up, within Config.BOSS sight_px, in its room or else seen (Combat.line_clear
## from its body point to the player's: a wall or a standing pillar between hides a player outside the room; inside the room nothing hides,
## not even a pillar, so the fight never loses a player behind one), outside the altar's light (the dungeon has none: the M4 rule as written).
## M12c-fix (review): the sight rule; before it a player behind the room's wall within sight_px got burning circles.
## Whoever strikes it is known to it for BOSS_ALERT_TICKS though it does not see him, while it sees nobody else (alert_on, pick_target): its picture is wide and its sight one line, so from beside the doorway an
## archer shot it dead while it stood at home without a target.
func can_target(p: Player) -> bool:
	if sim == null or not p.vitals.alive():
		return false
	if p.sim_position.distance_to(sim.pos) > sim.own("sight_px") and not (whole_room and room.holds(p.sim_position)):
		return false
	var seen: bool = _in_view(p) or sim.keep_ticks > 0 and p.get_instance_id() == sim.keep_id \
		or sim.alert_on and sim.alert_ticks > 0 and p.get_instance_id() == sim.alert_by
	if not seen and not Config.BOSS_SEES_THROUGH_WALLS:
		return false
	return Config.HERETIC_ENTERS_LIGHT or not Combat.in_safe_light(data, arena().safe, p.sim_position)


func _in_view(p: Player) -> bool:
	return room.holds(p.sim_position) or Combat.line_clear(data, Combat.body_point(sim.pos), Combat.body_point(p.sim_position))


## pick_target's choice `p`, known for Config.BOSS_KEEP_TICKS from when it last saw him (or was struck by him unseen and turned on him).
func _gone_for(p: Player) -> Player:
	if sim.alert_on or _in_view(p):
		sim.keep_id = p.get_instance_id()
		sim.keep_ticks = Config.BOSS_KEEP_TICKS
	return p


## Its target (○ gameplay-design §2.3, the M9 rules): the taunting paladin while a taunt forces it, else (the arena's threat on) the valid
## target with the highest threat (ties: the nearer, then the first), else the nearest valid one.
func pick_target(players: Array[Player]) -> Player:
	var b: BossSim = sim
	b.alert_on = false
	b.alert_on = not players.any(can_target)
	if b.taunted():
		for p: Player in players:
			if p.get_instance_id() == b.taunt_by and can_target(p):
				return _gone_for(p)
	if arena().threat_on:
		var best: Player = null
		var best_t: int = 0
		var best_d: float = INF
		for p: Player in players:
			var t: int = b.threat_of(p.get_instance_id())
			if t <= 0 or not can_target(p):
				continue
			var d: float = p.sim_position.distance_to(b.pos)
			if t > best_t or (t == best_t and d < best_d):
				best = p
				best_t = t
				best_d = d
		if best != null:
			return _gone_for(best)
	var near: Player = null
	var near_d: float = INF
	for p: Player in players:
		if not can_target(p):
			continue
		var d2: float = p.sim_position.distance_to(b.pos)
		if d2 < near_d:
			near = p
			near_d = d2
	return _gone_for(near) if near != null else null


func add_threat(by: int, amount: int) -> void:
	if not arena().threat_on or by == 0 or amount <= 0 or sim == null or not sim.alive():
		return
	sim.threat[by] = sim.threat_of(by) + amount


## M9a's heal threat on the boss (Arena.heal_threat): awake with a target near the healed ally. Returns whether it got some.
func heal_threat(healer_id: int, healed: Player, add: int, players: Array[Player]) -> bool:
	if sim == null or not sim.awake() or sim.target_id == 0:
		return false
	for p: Player in players:
		if p.get_instance_id() == sim.target_id and p.sim_position.distance_to(healed.sim_position) <= Config.THREAT_HEAL_REACH_PX:
			add_threat(healer_id, add)
			return true
	return false


## The paladin's taunt (M9a, the heretics' rule): awake, within `radius` of `p` with nothing between, it goes after `p` for `ticks` and
## `p`'s threat goes on top. Returns 1 when it took.
func taunt(p: Player, radius: float, ticks: int) -> int:
	if sim == null or not sim.awake() or sim.state == BossSim.State.RETURN or sim.pos.distance_to(p.sim_position) > radius:
		return 0
	if not Combat.line_clear(data, Combat.body_point(sim.pos), Combat.body_point(p.sim_position)):
		return 0
	pull(p.get_instance_id(), ticks)
	return 1


## It goes for the player with node instance id `pid` for `ticks`, whose threat on it goes on top.
func pull(pid: int, ticks: int) -> void:
	sim.taunt_by = pid
	sim.taunt_ticks = ticks
	Collection.deed_by(pid, &"taunt", 1, sim)
	if arena().threat_on:
		sim.threat[pid] = sim.top_threat() + Config.TAUNT_THREAT_MARGIN
	count("taunted")


# --- blows on the boss -----------------------------------------------------------------------------------------------

## `amount` of damage on the boss by the player with node instance id `by` (every path of the arena): asleep it wakes first; exposed it
## takes Config.BOSS exposed_damage_pct; threat for `by`; phase 2 at its threshold; dead at 0. Walking home to reset, nothing lands.
## Returns the damage dealt. 2-3 (● R77): the saint with its feet on a corruption pool takes Config.BOSS2 pool_damage_pct of it (at least 1),
## whatever the blow (a swing, a shot, a skill, poison). ● R79: but a pillar's debris lands whole (`whole`: no pool takes anything off).
func hit(amount: int, by: int = 0, whole: bool = false) -> int:
	if sim == null or not sim.open_to_hits() or amount <= 0:
		return 0
	if sim.state == BossSim.State.SLEEP:
		wake(_players_here())
	arena().casts.note(by, sim)
	if by != 0:
		sim.alert_by = by
		sim.alert_ticks = Config.BOSS_ALERT_TICKS
	sim.empty_ticks = 0  # R83 (dungeon1-4): nor does it count while it is being hit (the leash still sends it home)
	var dealt: int = amount
	if sim.exposed():
		dealt = ceili(amount * sim.own("exposed_damage_pct") / 100.0)
	if not whole and warded():
		var kept: int = maxi(ceili(dealt * sim.own("pool_damage_pct") / 100.0), 1)
		count("warded_hits")
		count("warded_damage", dealt - kept)
		dealt = kept
		sim.ward_ticks = Config.SAINT_WARD_SHOW_TICKS
	elif saint():
		sim.ward_ticks = 0  # the last blow came through whole
	if not whole:
		add_threat(by, arena().damage_threat(by, dealt))
	var taken: int = mini(dealt, sim.hp)  # the record tells the HP it lost, not what was more than it had left
	sim.hp -= taken
	sim.flash_ticks = Config.BOSS_FLASH_TICKS
	sim.hurt_by = by
	sim.hurt_how = arena().striking
	count("boss_hits")
	count("boss_damage", dealt)
	_did(by, FightRecord.Did.HITS)
	_did(by, FightRecord.Did.DEBRIS if whole else FightRecord.Did.DAMAGE, taken)
	if sim.hp == 0:
		_die(by)
		return dealt
	if sim.phase == 1 and sim.hp * 100 <= sim.hp_max * sim.own_i("phase2_hp_pct"):
		_enter_phase2()
	return dealt


## For the fight's record: player `by` did `n` of `what`.
func _did(by: int, what: FightRecord.Did, n: int = 1) -> void:
	if record != null:
		record.add(by, what, n)


## 2-3 (● R77 "성자의 발이 오염 웅덩이 위면 받는 피해가 절반"): the saint's feet are on a corruption pool (anyone's).
func warded() -> bool:
	if not saint() or sim == null or not sim.alive():
		return false
	for pool: Arena.Fire in arena().pools:
		if pool.pos.distance_to(sim.pos) <= pool.radius:
			return true
	return false


## A shot whose ground point is `point` meets the boss's drawn box (Config.BOSS hit_radius_px / hit_height_px, Combat.shot_hits_box).
func shot_hits(point: Vector2) -> bool:
	return sim != null and sim.open_to_hits() and Combat.shot_hits_box(point, sim.pos, sim.own("hit_radius_px"),
		sim.own("hit_height_px"))


## A melee arc from feet `from` along `dir` reaches it (its bigger body: Config.BOSS melee_bonus_px more reach).
func in_arc(from: Vector2, dir: Vector2, reach: float, arc_deg: float) -> bool:
	return sim != null and sim.open_to_hits() and Combat.melee_hits(data, from, dir, sim.pos, reach + sim.own("melee_bonus_px"),
		arc_deg)


## Its feet in the circle of `radius` around ground point `at` with nothing between (the holy burst, the strikes, the slam, a splash).
## Audit 1211: the line between the body points (Combat.ground_clear), so a slam from feet flush on a pillar or a wall to the south reaches.
func in_circle(at: Vector2, radius: float) -> bool:
	return sim != null and sim.open_to_hits() and sim.pos.distance_to(at) <= radius \
		and Combat.ground_clear(data, at, sim.pos)


## The aim point of its figure (bots, tests): the middle of its box.
func aim_point() -> Vector2:
	return sim.pos + Combat.lifted(sim.own("hit_height_px") / 2.0) if sim != null else Vector2.ZERO


## A skill's stun (Config.BOSS stun_pct of it, at least 1 tick), then Config.BOSS stun_immune_ticks with no stun: refused while that runs
## (the paladin cannot lock it). It cancels the attack under way before its blow (like a heretic's, Config.SKILL_STUN_CANCELS_ATTACK).
## Returns whether it took.
func stun(ticks: int, by: int = 0) -> bool:
	if sim == null or not sim.awake() or sim.state == BossSim.State.RETURN or ticks <= 0:
		return false
	if sim.stun_immune > 0:
		count("stuns_resisted")
		return false
	_stun_for(maxi(roundi(ticks * sim.own("stun_pct") / 100.0), 1))
	_did(by, FightRecord.Did.STUNS)
	return true


## The debris's stun: its full length, the immunity ignored (then the immunity follows like any stun's).
func force_stun(ticks: int) -> void:
	if sim == null or not sim.awake() or sim.state == BossSim.State.RETURN or ticks <= 0:
		return
	_stun_for(ticks)


func _stun_for(t: int) -> void:
	var b: BossSim = sim
	if b.state == BossSim.State.ATTACK and Config.SKILL_STUN_CANCELS_ATTACK and b.state_ticks < BossSim.strike_tick(b.attack):
		count("attacks_stunned")
		_end_attack()
		_stop_event(true, false)  # M12c: its telegraph ends there
	b.stun_ticks = maxi(b.stun_ticks, t)
	b.stun_immune = b.stun_ticks + sim.own_i("stun_immune_ticks")
	b.walking = false
	count("stunned")
	note("stunned ticks=%d" % b.stun_ticks)


## A slow on it: Config.BOSS slow_pct of its strength and of its time (with one that runs: Slow.add). Returns whether it took.
func slow(pct: int, ticks: int) -> bool:
	if sim == null or not sim.awake() or sim.state == BossSim.State.RETURN or pct <= 0 or ticks <= 0:
		return false
	var share: float = sim.own("slow_pct") / 100.0
	var p: int = maxi(roundi(pct * share), 1)
	var t: int = maxi(roundi(ticks * share), 1)
	sim.slow_more(p, t)
	count("slowed")
	return true


## A thrown poison on it (M6a's rule: the longer time, the larger damage, the new thrower).
func poison(damage: int, ticks: int, by: int) -> bool:
	if sim == null or not sim.open_to_hits() or damage <= 0 or ticks <= 0:
		return false
	if sim.state == BossSim.State.SLEEP:
		wake(_players_here())
	if sim.poison_ticks > 0:
		sim.poison_damage = maxi(sim.poison_damage, damage)
		sim.poison_ticks = maxi(sim.poison_ticks, ticks)
	else:
		sim.poison_damage = damage
		sim.poison_ticks = ticks
		sim.poison_timer = Config.POISON_INTERVAL_TICKS
	sim.poison_by = by
	count("poisoned")
	return true


func _tick_poison() -> void:
	sim.poison_ticks -= 1
	sim.poison_timer -= 1
	if sim.poison_timer <= 0:
		sim.poison_timer = Config.POISON_INTERVAL_TICKS
		var had: int = sim.hp
		hit(sim.poison_damage, sim.poison_by)
		sim.hurt_by = 0
		_did(sim.poison_by, FightRecord.Did.POISON, had - sim.hp)
	if sim.poison_ticks <= 0:
		sim.poison_ticks = 0
		sim.poison_damage = 0


## Phase 2 (Config.BOSS phase2_hp_pct): the faster cadence and the bigger volley from now, and phase2_adds heretics called once this fight
## at the first spots around it they can stand on in its room, else around its home (_call_spots). ● R79: the saint makes one scatter first
## (call_waits) and calls when it lands.
func _enter_phase2() -> void:
	sim.phase = 2
	count("phase2")
	if saint():
		note("phase 2")
		return
	var called: int = 0
	if not sim.adds_called:
		sim.adds_called = true
		var kinds: Array[StringName] = Config.BOSS3_CALLS
		for at: Vector2 in _call_spots(kinds.size() if id == BossSim.DEMON else sim.own_i("phase2_adds")):
			var h: HereticSim = arena().spawn_heretic(at, kinds[called] if id == BossSim.DEMON else HereticSim.KNIFE)
			sim.adds.append(h.id)
			called += 1
		count("adds", called)
	note("phase 2 adds=%d" % called)


## Up to `n` spots for those it calls: ADD_SPOTS around it first, then the same around its home (audit 2: out of its room, past a doorway,
## none around it would be in its room and the call, once a fight, would bring nobody), each in its room, standable, out of the light.
func _call_spots(n: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for from: Vector2 in [sim.pos, sim.home]:
		for off: Vector2 in ADD_SPOTS:
			var at: Vector2 = from + off
			if out.size() < n and not out.has(at) and room.holds(at) and Movement.can_stand(data, at) \
					and Combat.box_outside_light(data, arena().safe, at):
				out.append(at)
	return out


## 2-3 (● R77, R79: the tick the scatter before it lands): the saint's call, once a fight: phase2_roots roots, each out of its own pool still on
## its room's floor (the first laid first; not
## two in one spot), and phase2_adds bloated ones round it like the leader's heretics.
## R83 (the human picked the 12-11 report's p2-dungeon2-q3): a pool with a player up within ROOT_FEET_PX of its middle is passed over (the
## scatter aims at people, so a root rose under someone's feet); when those are all that is left, the root rises on standable floor round such
## a pool instead (_root_spot_near), still clear of everyone's feet.
func _call_corrupted() -> void:
	if sim.adds_called:
		return
	sim.adds_called = true
	var a: Arena = arena()
	var feet: Array[Vector2] = []
	for q: Player in _players_here():
		if q.vitals.alive():
			feet.append(q.sim_position)
	var rooted: Array[Vector2] = []
	var underfoot: Array[Vector2] = []
	for pool: Arena.Fire in a.pools:
		if rooted.size() >= sim.own_i("phase2_roots"):
			break
		if not (room.holds(pool.pos) and Movement.can_stand(data, pool.pos)):
			continue
		if _near_any(pool.pos, feet, ROOT_FEET_PX):
			underfoot.append(pool.pos)
		elif _apart_from(pool.pos, rooted):
			_raise_root(pool.pos)
			rooted.append(pool.pos)
	for at: Vector2 in underfoot:
		if rooted.size() >= sim.own_i("phase2_roots"):
			break
		var spot: Vector2 = _root_spot_near(at, feet, rooted)
		if spot.x >= 0.0:
			_raise_root(spot)
			rooted.append(spot)
	var called: int = 0
	for at: Vector2 in _call_spots(sim.own_i("phase2_adds")):
		sim.adds.append(a.spawn_heretic(at, &"bloated").id)
		called += 1
	count("adds", called)
	count("adds_rooted", rooted.size())
	note("called bloated=%d roots=%d pools=%d underfoot=%d" % [called, rooted.size(), a.pools.size(), underfoot.size()])


func _raise_root(at: Vector2) -> void:
	var root: HereticSim = arena().spawn_heretic(at, &"root")
	root.cooldown = Config.SAINT_ROOT_RISE_TICKS
	sim.adds.append(root.id)
	_flash(&"rise", at, float(Config.TILE))
	_wire(NetProtocol.rise_event(_now(), at))  # 2-4c: a client flashes it too (the root comes in the batch)


static func _near_any(at: Vector2, spots: Array[Vector2], px: float) -> bool:
	for s: Vector2 in spots:
		if s.distance_to(at) <= px:
			return true
	return false


static func _apart_from(at: Vector2, rooted: Array[Vector2]) -> bool:
	return not _near_any(at, rooted, ROOT_GAP_PX - 0.001)


## R83: a standable tile middle in the ring of tiles round `pool` (nearest first, ROOT_RING_TILES out) inside the room, past ROOT_FEET_PX from
## every foot and ROOT_GAP_PX from the roots already up; (-1, -1) when none.
func _root_spot_near(pool: Vector2, feet: Array[Vector2], rooted: Array[Vector2]) -> Vector2:
	var t: Vector2i = Vector2i((pool / float(Config.TILE)).floor())
	for ring: int in range(1, ROOT_RING_TILES + 1):
		for dy: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dy)) != ring:
					continue
				var at: Vector2 = (Vector2(t + Vector2i(dx, dy)) + Vector2(0.5, 0.5)) * float(Config.TILE)
				if room.holds(at) and Movement.can_stand(data, at) and not _near_any(at, feet, ROOT_FEET_PX) and _apart_from(at, rooted):
					return at
	return Vector2(-1.0, -1.0)


## 2-3: the saint's ground goes (it died, went home, reset): its circles, beams and pools, the bloated ones and roots it called, up, lying dead or
## swelling (none bursts, nobody gets anything for them), and their spits in the air. Returns how many of those it called went.
func _clear_called() -> int:
	_quiet()
	arena().clear_saint_pools()
	arena().drop_spits(sim.adds)
	var gone: int = arena().remove_heretics(sim.adds)
	sim.adds.clear()
	return gone


func _die(by: int) -> void:
	var b: BossSim = sim
	_stop_event(b.state == BossSim.State.ATTACK, not bolts.is_empty() or not circles.is_empty())  # M12c
	b.state = BossSim.State.DEAD
	b.state_ticks = 0
	b.walking = false
	b.attack = BossSim.Attack.NONE
	b.stun_ticks = 0
	b.slow_ticks = 0
	b.poison_ticks = 0
	b.taunt_ticks = 0
	b.ward_ticks = 0
	_quiet()
	var calmed: int = 0
	if saint():
		calmed = _clear_called()  # 2-3
		count("adds_left", calmed)
	elif Config.BOSS_ADDS_LEAVE_AT_DEATH:  # M12c-fix (review): the arena goes quiet: the heretics it called still up leave with it
		var up: Array[int] = []
		for h: HereticSim in arena().heretics:
			if b.adds.has(h.id) and h.alive():
				up.append(h.id)
		calmed = arena().remove_heretics(up)
		count("adds_left", calmed)
	for i: int in pillars.size():
		var p: Pillar = pillars[i]
		if p.falling >= 0:
			p.falling = -1
			p.fallen = true  # the arena goes quiet: a pillar coming down lies as rubble at once, harming nobody
			_wire(pillar_event(i))  # M12c
	_block_standing()
	count("killed")
	var progress: WorldProgress = WorldProgress.of(data)
	if progress != null:
		progress.defeat(id)  # 2-3: the second entrance's spread stops (CorruptionSpread.active)
	var here: Array[Player] = _players_here()  # M12c-fix: the map's players at the kill, not the last step's (a leaver is freed)
	note("killed by=%s players=%d adds_left=%d seconds=%d%s" % [Creatures.class_of(by) if by != 0 else "?", here.size(), calmed,
		sim.fight_ticks / Config.NET_TICK_RATE, " called" if called else ""])
	if record != null:
		record.finish(here, called)
		for p: Player in here:
			var slot: int = arena().slot_of(p.get_instance_id())
			if slot != NetProtocol.NO_SLOT:
				_wire(record.event(p.get_instance_id(), slot, number()))
	call_won = called
	rewarded.clear()
	shares_left.clear()
	relics_given.clear()
	relics_dropped.clear()
	if called:
		if Collection.of(data) != null:
			Collection.of(data).did("", &"called")
		called = false
		_give_call_reward(here)
		if progress != null:
			progress.note_call()
	else:
		_give_relics(here)


## M12c-fix (review): the players on its map at this moment (players_now when set, else the last step's), those lying downed too: a
## member freed when it left, or one whose Player is on another map's data now, is skipped.
func _players_here() -> Array[Player]:
	var from: Array[Player] = []
	if players_now.is_valid():
		from = players_now.call()
	else:
		from = _players
	var out: Array[Player] = []
	for v: Variant in from:
		if not is_instance_valid(v) or not (v is Player):
			continue
		var p: Player = v
		if p.data == data:
			out.append(p)
	return out


## The relic this boss leaves (2-3: the saint has its own).
func relic() -> StringName:
	return Config.DEMON_RELIC if id == BossSim.DEMON else Config.SAINT_RELIC if saint() else Config.BOSS_RELIC


## ○ gameplay-design §5 "보스 드롭은 인원수만큼 분배": Config.BOSS_RELICS_PER_PLAYER relics to every player on the map at the kill, straight into
## the inventory; what does not fit lies on that player's feet tile as one drop (the ground-item path: a drop edit; audit 2: or the nearest free
## one by the death bag's rule, WorldItems.bag_cell: F on an open door or its doorway works the door, a bag hides it). M12c-fix (review): when
## the map already holds Config.MAX_DROPS (the snapshot's cap: never more), the oldest drop that is no relic goes (a drop-remove edit first,
## PROVISIONAL Config.RELIC_DISPLACES_DROP) so the relic still lies down: a called boss leaves none, so a lost relic could never be had again. One who
## is on his way out (`away`) has his where the boss stood: his bag is with him already.
func _give_relics(players: Array[Player]) -> void:
	for p: Player in players:
		var want: int = Config.BOSS_RELICS_PER_PLAYER
		var gone: bool = away.is_valid() and away.call(p)
		var left: int = want if gone else p.inventory.add(relic(), want)
		var pid: int = p.get_instance_id()
		relics_given[pid] = want - left
		relics_dropped[pid] = 0
		if left > 0 and _room_on_ground("relic"):
			_lay_down(sim.home if gone else p.sim_position, relic(), left)
			relics_dropped[pid] = left
		if gone:
			shares_left.append(Config.CLASSES.find(p.class_id()))
		elif left < want:
			rewarded[pid] = [[relic(), want - left]]
		count("relics", want - left)
		count("relics_dropped", relics_dropped[pid])
		note("relic who=%s given=%d dropped=%d" % [p.class_id(), want - left, relics_dropped[pid]])


## Whether one more drop may lie on the map; at its cap the oldest that is no relic goes for it (`what`, for the log).
func _room_on_ground(what: String) -> bool:
	if _drops_after_pending() >= Config.MAX_DROPS and Config.RELIC_DISPLACES_DROP:
		var gone: int = _oldest_plain_drop()
		if gone >= 0:
			pending_edits.append(EditLog.WorldEdit.drop_remove(gone))
			count("drops_displaced")
			note("%s displaced drop=%d (the map holds %d)" % [what, gone, Config.MAX_DROPS])
	return _drops_after_pending() < Config.MAX_DROPS


## A called boss's kill: one payment, one reward (Config.BOSS_CALL_REWARD), no relic. Every class that paid gets its own: the first of it on the map, down
## or not; none there (back at the altar, gone home, `away`): it waits where the boss stood. A call from before payments were kept: the map's first player.
func _give_call_reward(on_map: Array[Player]) -> void:
	var players: Array[Player] = on_map.filter(func(p: Player) -> bool: return not away.is_valid() or not away.call(p))
	var progress: WorldProgress = WorldProgress.of(data)
	var boss: int = number()
	var paid: int = progress.paid_by(boss) if progress != null else 0
	if paid == 0:
		_give_share(players[0] if not players.is_empty() else null)
		return
	for i: int in Config.CLASSES.size():
		if paid & (1 << i) == 0:
			continue
		var whose: Array[Player] = players.filter(func(p: Player) -> bool: return p.class_id() == Config.CLASSES[i])
		if whose.is_empty():
			shares_left.append(i)
		_give_share(whose[0] if not whose.is_empty() else null)
	progress.set_paid(boss, 0)


## One reward into the bag of `p`, what does not fit at the feet; null: where the boss stood.
func _give_share(p: Player) -> void:
	var got: Array[Array] = []
	for row: Array in Config.BOSS_CALL_REWARD[call_id()]:
		var item: StringName = row[0]
		var count_of: int = row[1]
		if item == Config.ANY_CRYSTAL:
			item = Element.elite_crystal(data.new_drop_id())
		var left: int = p.inventory.add(item, count_of) if p != null else count_of
		var lies: bool = left > 0 and _room_on_ground("call reward")
		if lies:
			_lay_down(p.sim_position if p != null else sim.home, item, left)
		if count_of > left:
			got.append([item, count_of - left])
		note("call reward who=%s item=%s given=%d dropped=%d" % [p.class_id() if p != null else "?", item, count_of - left, left if lies else 0])
	if p != null:
		rewarded[p.get_instance_id()] = got


## What was put into a bag nobody has any more (`got`: rows of `rewarded`), on the ground where the boss stood: the edits.
func lay_share(got: Array) -> Array[EditLog.WorldEdit]:
	for row: Array in got:
		var item: StringName = row[0]
		var n: int = row[1]
		if _room_on_ground("share"):
			_lay_down(sim.home, item, n)
	return take_edits()


## `n` of `item` on the ground at the feet `at`, or the nearest free tile (audit 2: never an open door, its doorway or a bag).
func _lay_down(at: Vector2, item: StringName, n: int) -> void:
	var tile: Vector2i = WorldItems.bag_cell(data, at)
	if tile == Walls.NO_CELL:
		tile = Aim.feet_cell(at)
	var centre: Vector2i = tile * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2)
	pending_edits.append(EditLog.WorldEdit.drop_put(WorldData.Drop.new(data.new_drop_id(), item, n, ItemDB.normalize_grade(item), centre)))


## M12c-fix: the map's drops once the waiting edits are applied (puts add one, removes take one).
func _drops_after_pending() -> int:
	var n: int = data.drops.size()
	for e: EditLog.WorldEdit in pending_edits:
		if e.kind == EditLog.Kind.DROP_PUT:
			n += 1
		elif e.kind == EditLog.Kind.DROP_REMOVE:
			n -= 1
	return n


## M12c-fix: the id of the oldest drop on the map (the least id) that is no relic and no waiting edit removes yet; -1 = none.
func _oldest_plain_drop() -> int:
	var taken: Dictionary[int, bool] = {}
	for e: EditLog.WorldEdit in pending_edits:
		if e.kind == EditLog.Kind.DROP_REMOVE:
			taken[e.drop_id] = true
	var ids: Array[int] = WorldItems.oldest_plain_drops(data, 1, taken)  # R81: no drop in a death bag either
	return ids[0] if not ids.is_empty() else -1


## The fire in the air and on the ground is gone (death, a reset, the map emptied).
func _quiet() -> void:
	for bolt: Bolt in bolts:
		bolt.done = true
		bolt.stopped_by = "quiet"
	bolts.clear()
	circles.clear()
	beams.clear()
	if id == BossSim.DEMON:
		arena().clear_boss_fires()


## It walks home to reset (`why` for the log): no blow lands on it meanwhile.
func _start_return(why: String) -> void:
	_stop_event(sim.state == BossSim.State.ATTACK, not bolts.is_empty() or not circles.is_empty())  # M12c
	sim.state = BossSim.State.RETURN
	sim.state_ticks = 0
	sim.attack = BossSim.Attack.NONE
	sim.volley_dirs.clear()
	sim.stun_ticks = 0
	sim.slow_ticks = 0
	sim.slow_pct = 0
	sim.taunt_ticks = 0
	sim.taunt_by = 0
	sim.target_id = 0
	sim.stuck = 0
	_quiet()
	if saintly():
		count("adds_left", _clear_called())  # 2-3: its ground and those it called do not wait for it to get home
	count("returns")
	note("returns home: %s" % why)


func _go_home() -> void:
	var b: BossSim = sim
	var before: float = b.pos.distance_to(b.home)
	if before <= Config.BOSS_HOME_ARRIVE_PX:
		reset("home")
		return
	_move_toward(b.home, sim.own("speed"))
	if b.pos.distance_to(b.home) >= before - 0.01:
		b.stuck += 1
	else:
		b.stuck = 0
	if b.pos.distance_to(b.home) <= Config.BOSS_HOME_ARRIVE_PX or b.stuck >= sim.own_i("home_stuck_ticks"):
		reset("home")


## The reset (`why` for the log): at home, asleep, full HP (its next wake works its HP out again), phase 1, no threat, no effect, the
## heretics it called gone, every pillar standing whole again.
func reset(why: String) -> void:
	var b: BossSim = sim
	_stop_event(b.state == BossSim.State.ATTACK, not bolts.is_empty() or not circles.is_empty())  # M12c
	b.pos = b.home
	b.facing = RigData.Dir.SOUTH
	b.state = BossSim.State.SLEEP
	b.state_ticks = 0
	b.attack = BossSim.Attack.NONE
	b.volley_dirs.clear()
	b.hp = b.hp_max
	b.phase = 1
	b.recover = 0
	b.walking = false
	b.stuck = 0
	b.target_id = 0
	b.alert_by = 0
	b.alert_ticks = 0
	b.alert_on = false
	b.keep_id = 0
	b.keep_ticks = 0
	b.threat.clear()
	b.taunt_by = 0
	b.taunt_ticks = 0
	b.stun_ticks = 0
	b.stun_immune = 0
	b.slow_pct = 0
	b.slow_ticks = 0
	b.slow_next = Vector2i.ZERO
	b.exposed_ticks = 0
	b.poison_ticks = 0
	b.poison_damage = 0
	b.flash_ticks = 0
	b.empty_ticks = 0
	var gone: int = _clear_called() if saint() else arena().remove_heretics(b.adds)
	b.adds.clear()
	b.adds_called = false
	b.crosses = 0  # 2-3: the next fight starts with a +
	b.ward_ticks = 0
	for i: int in pillars.size():
		var p: Pillar = pillars[i]
		var was: bool = p.hits != 0 or p.falling >= 0 or p.fallen
		p.hits = 0
		p.falling = -1
		p.fallen = false
		p.broken_by = 0
		p.refused_ticks = 0
		if was:
			_wire(pillar_event(i))  # M12c: standing whole again
	_block_standing()
	for h: HereticSim in arena().heretics:
		if h.alive():
			h.pos = off_pillars(data, h.pos)
			h.home = off_pillars(data, h.home)
	for p: Player in _players_here():  # who stood or lies on the rubble
		var beside: Vector2 = off_pillars(data, p.sim_position)
		if beside != p.sim_position:
			p.teleport(beside)
	_quiet()
	debris.clear()
	record = null
	if why != "called":
		count("resets")
	note("reset (%s) hp=%d adds_removed=%d" % [why, b.hp, gone])


## One step toward `to` at `speed` (8 ways, walking's collision; never into the altar's light: the M4 heretic rule). Returns whether it moved.
func _move_toward(to: Vector2, speed: float) -> bool:
	var b: BossSim = sim
	var d: Vector2 = to - b.pos
	var dz: float = Config.HERETIC_AXIS_DEAD_ZONE_PX
	var dir: Vector2i = Vector2i(0 if absf(d.x) < dz else (1 if d.x > 0.0 else -1), 0 if absf(d.y) < dz else (1 if d.y > 0.0 else -1))
	if dir == Vector2i.ZERO:
		return false
	var tries: Array[Vector2i] = [dir]
	if dir.x != 0 and dir.y != 0:
		tries.append(Vector2i(dir.x, 0))
		tries.append(Vector2i(0, dir.y))
	var shut: Vector2i = Vector2i.ZERO  # the side step the light refused: not the other way then
	for i: int in tries.size():
		var t: Vector2i = tries[i]
		if t == -shut and shut != Vector2i.ZERO:
			continue
		var next: Vector2 = Movement.step(data, b.pos, t, Config.NET_TICK, speed)
		var by: Vector2i = Movement.past_corner(data, b.pos, to, t, next) if i == 0 else Vector2i.ZERO
		if by != Vector2i.ZERO:
			t = by
			next = Movement.step(data, b.pos, t, Config.NET_TICK, speed)
		if next == b.pos:
			continue
		if not Config.HERETIC_ENTERS_LIGHT and not Combat.box_outside_light(data, arena().safe, next):
			shut = by
			continue
		b.pos = next
		b.walking = true
		b.facing = Movement.facing_for(t, b.facing)
		return true
	var clear: Vector2 = Movement.off_corner(data, b.pos, to, dz)
	if clear == b.pos or not Config.HERETIC_ENTERS_LIGHT and not Combat.box_outside_light(data, arena().safe, clear):
		return false
	b.pos = clear
	b.walking = true
	return true


# --- the fire --------------------------------------------------------------------------------------------------------------

func _step_bolts(players: Array[Player]) -> void:
	if bolts.is_empty():
		return
	var flying: Array[Bolt] = []
	for bolt: Bolt in bolts:
		_step_bolt(bolt, players)
		if not bolt.done:
			flying.append(bolt)
	bolts = flying


## One tick of a fire bolt: its speed in steps of at most Config.SHOT_STEP_PX; every tile a step crosses that stops a shot (walls, faces,
## blocking placeables, a standing pillar) stops it before; the first player up whose drawn box it is inside takes it (a dodging one, a
## dash's or a hit's invulnerability, lets it pass: it flies on); it is gone after its range.
func _step_bolt(bolt: Bolt, players: Array[Player]) -> void:
	var dist: float = bolt.speed / Config.NET_TICK_RATE
	var steps: int = maxi(ceili(dist / Config.SHOT_STEP_PX), 1)
	for i: int in steps:
		var from: Vector2 = bolt.pos
		bolt.pos += bolt.dir * (dist / steps)
		var c: Vector2i = Aim.cell_of(bolt.pos)
		var cells: Array[Vector2i] = [c]
		if c != Aim.cell_of(from):
			cells = Combat.cells_on_line(from, bolt.pos)
		for cc: Vector2i in cells:
			if Combat.blocks_line(data, cc):
				if cc != c:
					bolt.pos = from
				_stop_bolt(bolt, "wall")
				return
		if arena().casts.stops(from, bolt.pos):
			_stop_bolt(bolt, "bulwark")
			return
		for p: Player in players:
			var pid: int = p.get_instance_id()
			if not p.vitals.alive() or bolt.dodged.has(pid) or not Combat.shot_hits_body(bolt.pos, p.sim_position):
				continue
			if _hurt_player(p, bolt.damage, "bolt", p.sim_position - bolt.dir * Config.TILE):
				_stop_bolt(bolt, "player")
				return
			bolt.dodged[pid] = true
	bolt.left -= 1
	if bolt.left <= 0:
		_stop_bolt(bolt, "spent")


func _stop_bolt(bolt: Bolt, why: String) -> void:
	bolt.done = true
	bolt.stopped_by = why
	count("bolt_" + why)
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()  # M12c
	e.kind = NetProtocol.ShotEvent.Kind.BOLT_END
	e.id = bolt.id
	e.tick = _now()
	e.pos = bolt.pos
	e.why = maxi(NetProtocol.BOLT_STOPS.find(why), 0)
	_wire(e)


func _step_circles(players: Array[Player]) -> void:
	if circles.is_empty():
		return
	var lasting: Array[Circle] = []
	var calls: bool = false
	for c: Circle in circles:
		c.age += 1
		if not c.erupted and c.age >= c.telegraph:
			c.erupted = true
			calls = calls or c.call
			count("eruptions")
			for p: Player in players:
				if p.vitals.alive() and p.sim_position.distance_to(c.pos) <= c.radius \
						and (Config.HERETIC_ENTERS_LIGHT or not Combat.in_safe_light(data, arena().safe, p.sim_position)):
					if _hurt_player(p, c.damage, BossSim.ATTACK_NAMES[_aside_attack()]):
						c.hits += 1
			if c.pool and id == BossSim.DEMON:
				_leave_fire(c)
			elif c.pool:
				_leave_pool(c)
		if c.age < c.telegraph + c.show:
			lasting.append(c)
	circles = lasting
	if calls and sim.alive():
		_call_corrupted()  # R79: its pools lie now


## 2-3: scatter circle `c` landed: a corruption pool lies there (Arena.add_pool, marked the saint's: none past Config.BOSS2 pools_max).
func _leave_pool(c: Circle) -> void:
	var a: int = BossSim.Attack.SCATTER
	_landed(c)
	if arena().add_pool(c.pos, c.radius, BossSim.attack_int(a, "pool_ticks"), BossSim.attack_int(a, "pool_interval"),
			BossSim.attack_int(a, "pool_damage"), true):
		count("pools")
	else:
		count("pools_capped")


func _landed(c: Circle) -> void:
	_flash(&"land", c.pos, c.radius)
	var landed: Flash = flashes[flashes.size() - 1]
	landed.circle = c  # 2-4c: for a player entering the map while it shows


## The demon's embers landed: the floor burns there (Arena.Fire, a firebomb's with its own size and time), but not beside a fallen pillar's rubble and not past
## Config.BOSS3 fires_max of them.
func _leave_fire(c: Circle) -> void:
	var a: int = BossSim.Attack.EMBERS
	_landed(c)
	if _kept_clear(c.pos):
		count("fires_kept_off")
	elif arena().boss_fires() >= sim.own_i("fires_max"):
		count("fires_capped")
	elif arena().lay_boss_fire(c.pos, c.radius, BossSim.attack_int(a, "fire_damage"), BossSim.attack_int(a, "fire_ticks"), BossSim.attack_int(a, "fire_interval")):
		count("fires")


## Whether rubble lies so near `at`, the middle of a fire of the demon's, that it does not catch there (Config.BOSS3 keeps_px).
func _kept_clear(at: Vector2) -> bool:
	return pillars.any(func(p: Pillar) -> bool: return p.fallen and p.centre().distance_to(at) <= sim.own("keeps_px"))


# --- the pillars --------------------------------------------------------------------------------------------------------------

## Test hook (--test-pillar-hits): pillar `i` has `hits` miner hits (its crack state); at its third state's end it lies as rubble.
func set_pillar_hits(i: int, hits: int) -> void:
	if i < 0 or i >= pillars.size():
		return
	var p: Pillar = pillars[i]
	p.hits = maxi(hits, 0)
	p.falling = -1
	p.fallen = p.hits >= Pillar.hits_per_state() * 3
	_block_standing()
	_wire(pillar_event(i))  # M12c


## The standing pillar on tile `cell` (its index; -1 = none).
func pillar_at(cell: Vector2i) -> int:
	for i: int in pillars.size():
		if pillars[i].tile == cell and pillars[i].blocks():
			return i
	return -1


## The whole pillars a melee arc from feet `from` along `dir` reaches (Combat.melee_hits_rect on its tile; `marked` = the action's
## target tile).
func pillars_in_arc(from: Vector2, dir: Vector2, reach: float, arc_deg: float, marked: Vector2i = Walls.NO_CELL) -> Array[int]:
	var out: Array[int] = []
	for i: int in pillars.size():
		if pillars[i].whole() and Combat.melee_hits_rect(data, from, dir, Rect2i(pillars[i].tile, Vector2i.ONE), reach, arc_deg, marked):
			out.append(i)
	return out


## The whole pillars whose tile's middle is within `radius` + half a tile of ground point `at` with nothing else between (the slam, the
## rocks). Audit 1211: the line starts at `at`'s body point (Combat.ground_clear's rule), so feet flush on a pillar or a wall reach.
func pillars_in_circle(at: Vector2, radius: float) -> Array[int]:
	var out: Array[int] = []
	var from: Vector2 = Combat.body_point(at)
	for i: int in pillars.size():
		var p: Pillar = pillars[i]
		if p.whole() and p.centre().distance_to(at) <= radius + Config.TILE / 2.0 \
				and Combat.line_clear(data, from, p.centre(), Rect2i(p.tile, Vector2i.ONE)):
			out.append(i)
	return out


## A blow on pillar `i` by the player with node instance id `by`: `miner` = the miner's (a hit), else refused (its mark shows, nothing
## else). The last hit of its third state breaks it: its dust starts. Returns whether a hit landed.
func blow(i: int, by: int, miner: bool) -> bool:
	if i < 0 or i >= pillars.size() or not pillars[i].whole():
		return false
	var p: Pillar = pillars[i]
	if not miner:
		p.refused_ticks = Config.PILLAR_REFUSED_SHOW_TICKS
		count("pillar_refused")
		note("pillar %d refused by=%s: miner only" % [i, Creatures.class_of(by) if by != 0 else "?"])
		_wire(pillar_event(i, NetProtocol.PILLAR_REFUSED))  # M12c: the refused mark on every machine
		return false
	if wakes_within < INF:
		wake(_players_here())  # nobody cuts them ready beside it while it sleeps
	var before: int = p.look()
	p.hits += 1
	p.flash_ticks = Config.HIT_FLASH_TICKS
	p.struck_by = by
	p.struck_how = arena().striking
	count("pillar_hits")
	if p.hits >= Pillar.hits_per_state() * 3:
		p.falling = roundi(Config.BOSS_PILLARS["telegraph_ticks"])
		p.broken_by = by
		count("pillars_broken")
		_did(by, FightRecord.Did.PILLARS)
		Collection.deed_by(by, &"pillar")
		note("pillar %d broken at=%d,%d" % [i, p.tile.x, p.tile.y])
	elif p.look() != before:
		note("pillar %d look=%d" % [i, p.look()])
	_wire(pillar_event(i, NetProtocol.PILLAR_HIT))  # M12c
	return true


## The blows of a melee arc (`p` swinging `item` or a skill: `skill`): on the boss and on the pillars it reaches. M12c-fix (review): a blow
## that is no miner's and landed on the boss leaves the pillars it also reached alone (no refused mark each swing beside a pillar: it was
## aimed at the boss); one that missed the boss still shows the mark (miner only).
func melee(p: Player, dir: Vector2, reach: float, arc_deg: float, amount: int, pick_blow: bool) -> int:
	var landed: int = 0
	if in_arc(p.sim_position, dir, reach, arc_deg):
		hit(amount, p.get_instance_id())
		landed += 1
	if landed > 0 and not pick_blow:
		return landed
	for i: int in pillars_in_arc(p.sim_position, dir, reach, arc_deg, p.action_cell):
		blow(i, p.get_instance_id(), pick_blow)
	return landed


## Whether a blow of `p` with `item` (a basic attack) or a skill (`item` empty) counts on a pillar: the miner's, with his pickaxe for a basic
## attack (basic or tier-1), with any damaging skill.
static func miner_blow(p: Player, item: StringName) -> bool:
	if p == null or p.class_id() != "miner":
		return false
	return item.is_empty() or Gear.base(item) == Mining.PICKAXE


func _step_pillars(players: Array[Player]) -> void:
	for i: int in pillars.size():
		var p: Pillar = pillars[i]
		if p.refused_ticks > 0:
			p.refused_ticks -= 1
		if p.flash_ticks > 0:
			p.flash_ticks -= 1
		if p.falling < 0:
			continue
		p.falling -= 1
		if p.falling <= 0:
			p.falling = -1
			_land_debris(i, players)


## Pillar `i`'s debris lands on its fall circle (Pillar.fall_radius around its middle): the boss under it takes Config.BOSS
## debris_damage_pct of its max HP (no threat: Config.THREAT_CLASS_PCT says why), the long stun and the exposure; every player up under it player_damage.
func _land_debris(i: int, players: Array[Player]) -> void:
	var p: Pillar = pillars[i]
	p.fallen = true
	_block_standing()
	var d: Debris = Debris.new()
	d.id = _new_id()
	d.pos = p.centre()
	d.radius = p.fall_radius
	debris.append(d)
	count("debris")
	if id == BossSim.DEMON:
		count("fires_smothered", arena().clear_boss_fires(d.pos, sim.own("keeps_px")))
	if sim != null and sim.open_to_hits() and sim.pos.distance_to(d.pos) <= d.radius:
		var amount: int = maxi(ceili(sim.hp_max * sim.own("debris_damage_pct") / 100.0), 1)
		var was_exposed: int = sim.exposed_ticks
		sim.exposed_ticks = 0  # the debris's own damage is not raised by the exposure it brings
		hit(amount, p.broken_by, true)
		sim.exposed_ticks = was_exposed
		if sim.alive():
			force_stun(sim.own_i("debris_stun_ticks"))
			sim.exposed_ticks = sim.own_i("exposed_ticks")
		d.boss_hit = true
		count("debris_boss")
	# loop 12-24: the fight is won (by this debris, by the blow that broke this pillar too, or before): it harms nobody, like the ones _die lays down.
	var won: bool = sim != null and not sim.alive()
	for q: Player in players:
		if not won and q.vitals.alive() and q.sim_position.distance_to(d.pos) <= d.radius:
			if _hurt_player(q, roundi(Config.BOSS_PILLARS["player_damage"]), "debris"):
				d.players_hit += 1
	note("debris pillar=%d boss=%s players=%d" % [i, d.boss_hit, d.players_hit])
	_wire(pillar_event(i, NetProtocol.PILLAR_LANDED | (NetProtocol.PILLAR_BOSS if d.boss_hit else 0)
		| (mini(d.players_hit, NetProtocol.PILLAR_PLAYERS_MAX) << NetProtocol.PILLAR_PLAYERS_SHIFT)))  # M12c


func _age_debris() -> void:
	if debris.is_empty():
		return
	var showing: Array[Debris] = []
	for d: Debris in debris:
		d.age += 1
		if d.age < DEBRIS_SHOW_TICKS:
			showing.append(d)
	debris = showing


## M12c: a pillar's dust is coming down (a session's quiet waits for it).
func falling_any() -> bool:
	for p: Pillar in pillars:
		if p.falling >= 0:
			return true
	return false


## Anything fighting (traffic and logs: Arena.fighting).
func fighting() -> bool:
	return sim != null and (sim.awake() or not bolts.is_empty() or not circles.is_empty() or not beams.is_empty())


func describe() -> String:
	if sim == null:
		return "no boss room"
	return "%s %s" % [sim.describe(), room.describe()]
