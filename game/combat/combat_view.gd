class_name CombatView
extends Node
## Draws one map's arena (combat/arena.gd, M4a): a Heretic node per heretic, a sprite per shot in flight
## (ShotArt), the shrine's HP bar (HpBar) and hit flash once it is hurt, and over each downed player its bleed-out and
## revive bars. Nodes go under the map's y-sorted
## Entities (shots sort by their ground point and are drawn Config.SHOT_DRAW_LIFT_PX higher); bars are
## unshaded so they read in the dark. sync() after every arena step. M6a: thrown potions and their splashes
## (_sync_flasks). M9a: the skills' bursts (_sync_bursts). M9b: the strikes (_sync_strikes: a warning on the ground that fills in as the
## strike comes, then its arrows or rocks seen falling for its last Config.SKILL_FALL_TICKS) and the healing zones (_sync_zones: the
## blessing's turning ring around the cleric, the mist's puffs). The flat ground pictures (a strike's warning, a zone) go on a ground layer
## just before the entities (like the AllyMark: under every figure); the falling shapes and the bursts sort with the entities.
## 2-3 R73: the bursts, the strikes' warnings and the zones are SkillVfx strips; a burst with no strip (a snare's catch) is a ring drawn in
## code (burst_image). The shots, the thrown potions, their splashes and what falls are ShotArt's. All unshaded, so they are seen at night.
## M11a: the surface's creatures (sync_creatures: a CreatureView per creature of Arena.herd, under the entities like a heretic).
## M12a: the arena's boss fight (Arena.boss) through a BossFightView child (combat/boss_fight_view.gd), made in setup, synced with the rest.

## PROVISIONAL (by eye): in how many px of its way a shot comes from the bow of a tall figure onto its line (_aside).
const SHOT_EASE_PX: float = 40.0
const CUTS: StringName = &"cuts"  # and whether he who strikes it shows it himself (_cuts)
const CALLER: StringName = &"caller"  # of a burst's node: the TallFigure (its instance id) that does it itself (_calls)
## PROVISIONAL (measured on the five classes' pictures of 2027-01-01, which differ by a few dots): where a tall figure's hand is as it lets a bottle or a torch
## go, by the way he looks (Aim.Sector): dots to the picture's right and down from his feet. A sheet that tells it itself (TallSheet, muzzle) comes first.
const HANDS: PackedVector2Array = [Vector2(45, -62), Vector2(39, -30), Vector2(24, -26), Vector2(-38, -32), Vector2(-46, -54), Vector2(-32, -72), Vector2(14, -85),
	Vector2(33, -71)]
## IMPL: bars over a downed player (bleed-out, revive): width, place above the feet.
const DOWN_BAR_WIDTH: int = 16
const DOWN_BAR_Y: int = -22
const SHRINE_BAR_Y: int = -40
## IMPL (named in M4-fix): the shrine's HP bar width (px).
const SHRINE_BAR_WIDTH: int = 30
## 2-3: a small shrine's bar (IMPL: just over its 32 px picture).
const ASH_BAR_Y: int = -32
const ASH_BAR_WIDTH: int = 16
## PROVISIONAL (by eye on the desktop's pictures): how high over its ground (px) the bar of each is where the picture is of whole dots: right over the idol's skull,
## between the horns (over them the name, which keeps to the screen, would lie on it), and under a small one's name.
const SHRINE_BAR_HIGH: Dictionary[int, float] = {WorldData.PLACEABLE_SHRINE: 45.0, WorldData.PLACEABLE_ASH_SHRINE: 19.0}

## Playtest together-1: a hurt friend's HP over its head (another player standing below full; this machine's own player has the HUD's).
## PROVISIONAL (by eye): a heretic's box; the inside's top row just over the tallest hat (the paladin's
## crest: 24 px over the feet, 25 in a step), its outline right under the effect marks' row.
const FRIEND_BAR_SIZE: Vector2i = Vector2i(14, 2)
const FRIEND_BAR_Y: int = -28
## PROVISIONAL (by eye, docs/design/combat.md): from LowHp.AT down the box's edge beats, as that friend's own screen does, in the bleed-out bar's colour.
static var friend_low: Color = HpBar.BLEED[0]
const FRIEND_BEATS: int = 6

var arena: Arena
var entities: Node2D
var heretics: Dictionary[int, Heretic] = {}
var shots: Dictionary[int, Node2D] = {}
var shrine_bar: Node2D
## M6a: thrown potions (ShotArt.flask; anything else keeps its item's icon) and splashes (ShotArt.splash), unshaded.
var flasks: Dictionary[int, Node2D] = {}
var splashes: Dictionary[int, Node2D] = {}
## M9a: a node per skill burst (Arena.bursts).
var bursts: Dictionary[int, Node2D] = {}
## 2-3: the ground part of a burst that splits the ground (SkillVfx.GROUND, on the ground layer).
var burst_grounds: Dictionary[int, Node2D] = {}
## M9b: per strike its warning (ground layer) and its falling shapes (entities); per zone its picture (ground layer); the ground layer
## (a Node2D just before the entities in their parent, or under them when they have none).
var strike_rings: Dictionary[int, Node2D] = {}
var strike_falls: Dictionary[int, Node2D] = {}
var zones: Dictionary[int, Node2D] = {}
var ground: Node2D
## M11a: a node per creature (Arena.herd).
var creatures: Dictionary[int, CreatureView] = {}
## M12a: the boss fight's view (null without one).
var boss_view: BossFightView = null
## 2-3: the heretic kinds' bolts, flasks, burning ground and telegraphs (an arena with kinds on: offline).
var kinds_view: HereticKindsView = null
## 2-3: what is heard of this arena (core/sfx_ears.gd).
var ears: SfxEars = SfxEars.new()
## What the farmer's scarecrow answers the local player's weapon.
var straw: Straw = Straw.new()
## What a wall or a tree answers his blade, and the others'.
var blade: BladeWall = BladeWall.new()
var _bars: Dictionary[int, Node2D] = {}
## Playtest together-1: a hurt friend's HP bar by its player's instance id (a child of that player, so it moves with its drawn place).
var friend_bars: Dictionary[int, Node2D] = {}
## perf [2]: the herd's views are synced by the herd's owner after its step (Main.step_creatures, SessionHost._step_creatures), so sync()
## leaves them alone and the creatures are shown once a tick. A session client leaves it off: its sync() is its mirror's only call.
var creatures_by_owner: bool = false
## perf [2]: a sync (or the creatures' sync) skipped while this map is hidden; the next one on the screen forgets what the figures' sounds
## and hit pauses saw (nothing heard twice or replayed) and draws everything as it is then.
var _stale: bool = false
## R83: a sync has run on this map (not a catch-up): from then on a heretic that comes fades in (the surface's: _fade_in).
var _fade_new: bool = false
var _creatures_stale: bool = false
var _shrine_ratio: float = 1.0
## M4-fix: the shrine's fixture node found once for its footprint (not a walk over every entity per sync).
var _shrine_node_ref: Node2D = null
var _shrine_node_rect: Rect2i = Rect2i()
## What is left of each shrine by its first tile, as last shown (_feel_shrine), and where the heretics' altar stands or stood.
var _shrines_left: Dictionary[Vector2i, int] = {}
var _altar: Rect2i = Rect2i()
## 2-3: the small heretic shrines' HP bars by tile (a hurt standing one only; Arena.spread).
var ash_bars: Dictionary[Vector2i, Node2D] = {}

## IMPL (M6a): the splash picture's half size (px, a little more than Config.THROW_SPLASH_RADIUS_PX).
const SPLASH_HALF: int = 27
## On a burst's node: what it shows now is a blade on its way round (SkillVfx.BLADES, Cards3D.laid).
const BLADE: StringName = &"blade"
## IMPL (M9a): the code ring of a burst with no strip (burst_image): its frames over Config.SKILL_BURST_TICKS; its colours by Arena.BurstKind
## [dot, its dark corner] (the taunt faith gold, the slam copper dust, the heal gold with an ivory core); its dots: one per this many px of its
## circumference, at least BURST_MIN_DOTS. Only the snare's catch has no strip now.
const BURST_FRAMES: int = 3
## M9b rows (by Arena.BurstKind): the oath ivory with a gold corner, the holy burst gold with an ivory corner, the arrow rain's
## landing buff amber on dark wood, the rocks iron on ash black, the crushing blow's arc gold on wood, the heavy strike's copper
## light on copper dark, the sweep's iron light on iron. M11b: a snare's catch ivory with a gold corner on a ring of its own size.
## 2-3 R73: a shield breaking ivory with a cold corner, burning ground put out ash with an ivory corner (steam), a flagellant's long stun
## gold on wood.
const BURST_COLOURS: Array[Array] = [
	[Color8(0xf4, 0xc9, 0x5d), Color8(0x9c, 0x6a, 0x1f)],
	[Color8(0xc0, 0x6a, 0x2e), Color8(0x8c, 0x4a, 0x22)],
	[Color8(0xf4, 0xc9, 0x5d), Color8(0xef, 0xe3, 0xc6)],
	[Color8(0xef, 0xe3, 0xc6), Color8(0xf4, 0xc9, 0x5d)],
	[Color8(0xf4, 0xc9, 0x5d), Color8(0xef, 0xe3, 0xc6)],
	[Color8(0xe0, 0x86, 0x1a), Color8(0x6f, 0x55, 0x22)],
	[Color8(0xa3, 0x9d, 0x92), Color8(0x1a, 0x17, 0x14)],
	[Color8(0xf4, 0xc9, 0x5d), Color8(0x9c, 0x6a, 0x1f)],
	[Color8(0xdf, 0x90, 0x3f), Color8(0x8c, 0x4a, 0x22)],
	[Color8(0xd2, 0xcb, 0xb8), Color8(0xa3, 0x9d, 0x92)],
	[Color8(0xdc, 0xc4, 0x9a), Color8(0xf4, 0xc9, 0x5d)],
	[Color8(0xef, 0xe3, 0xc6), Color8(0x8a, 0x9b, 0xb0)],
	[Color8(0xa3, 0x9d, 0x92), Color8(0xef, 0xe3, 0xc6)],
	[Color8(0xf4, 0xc9, 0x5d), Color8(0x9c, 0x6a, 0x1f)],
	# R75: a pool cleared ivory with a gold corner, a body bursting blood on near-black, a root dug out copper
	# dust on dark wood.
	[Color8(0xef, 0xe3, 0xc6), Color8(0xf4, 0xc9, 0x5d)],
	[Color8(0x9a, 0x2a, 0x20), Color8(0x2a, 0x12, 0x12)],
	[Color8(0xc0, 0x6a, 0x2e), Color8(0x6f, 0x55, 0x22)],
	[Color8(0x9a, 0x2a, 0x20), Color8(0x2a, 0x12, 0x12)],  # a root's gulp, drawn as the splash of its spit (HereticKindsView), never as a ring
	[Color8(0x9a, 0x2a, 0x20), Color8(0x2a, 0x12, 0x12)],  # the saint's breath, a great circle of it: as a body that bursts, but wider
	[Color8(0xa3, 0x9d, 0x92), Color8(0xef, 0xe3, 0xc6)],  # a blow on a shield, drawn as sparks on it (HereticKindsView), never as a ring
	[Color8(0xf4, 0xc9, 0x5d), Color8(0xdf, 0x90, 0x3f)],  # another's work at a station: embers (HereticKindsView), never a ring
]
const BURST_DOT_SPACING_PX: float = 6.0
const BURST_MIN_DOTS: int = 8
## IMPL (M9b): a strike's falling shapes: STRIKE_SHAPES of them, at golden-angle spots within STRIKE_SHAPE_SPREAD of the radius (fall_spots).
const STRIKE_SHAPES: int = 7
const STRIKE_SHAPE_SPREAD: float = 0.8
const GOLDEN_ANGLE: float = 2.399963

static var _burst: Dictionary[String, ImageTexture] = {}


func setup(p_arena: Arena, p_entities: Node2D) -> void:
	clear()
	ears = SfxEars.new()
	straw = Straw.new()
	blade = BladeWall.new()
	arena = p_arena
	entities = p_entities
	if arena != null and arena.herd != null:
		CreatureView.warm()  # M11 creature art review: the sheets now, not on the first creature's frame
	if arena != null and arena.map_id != Config.MAP_SURFACE:  # those who live there, before twelve of them come at once (Ambush)
		HereticArt.warm((Config.HERETIC_MIX[arena.mix_key()] as Dictionary).keys())
	if arena != null and MapCam.asked:
		var mix: Dictionary = Config.HERETIC_MIX.get(arena.mix_key(), {})
		TallFoe.warm(mix.keys())
	if arena != null and arena.boss != null:
		boss_view = BossFightView.new()  # M12a
		boss_view.name = &"BossFight"
		add_child(boss_view)
		boss_view.setup(arena.boss, entities)


func clear() -> void:
	for h: Heretic in heretics.values():
		_free(h)
	for s: Node2D in shots.values():
		_free(s)
	for b: Node2D in _bars.values():
		_free(b)
	_drop_friend_bars()  # playtest together-1
	for f: Node2D in flasks.values():
		_free(f)
	for sp: Node2D in splashes.values():
		_free(sp)
	for b: Node2D in bursts.values():
		_free(b)
	_free_all(burst_grounds)  # 2-3
	_free_all(strike_rings)  # M9b
	_free_all(strike_falls)
	_free_all(zones)
	for v: CreatureView in creatures.values():  # M11a
		_free(v)
	creatures.clear()
	if boss_view != null:
		boss_view.clear()  # M12a
		_free(boss_view)
		boss_view = null
	if kinds_view != null:
		kinds_view.clear()  # 2-3
		kinds_view = null
	flasks.clear()
	splashes.clear()
	bursts.clear()
	heretics.clear()
	shots.clear()
	_bars.clear()
	if shrine_bar != null:
		_free(shrine_bar)
		shrine_bar = null
	for c: Vector2i in ash_bars:
		_free(ash_bars[c])
	ash_bars.clear()
	_shrines_left.clear()
	_altar = Rect2i()
	if ground != null:
		_free(ground)
		ground = null


## perf [2]: this map's figures are not on the screen (a world hidden while the local player is on another map). False when the
## entities are out of the tree (tests drive views that are not in a tree).
func hidden() -> bool:
	return entities != null and entities.is_inside_tree() and not entities.is_visible_in_tree()


## perf [2]: whether a sync was skipped while hidden (Main._show_map catches up when the map comes back on the screen).
func stale() -> bool:
	return _stale or _creatures_stale


## perf [2]: the map is about to be shown (Main._show_map, while it is still hidden): what was skipped is drawn now. Every figure's sound
## and hit pause only remembers while its map is hidden, so nothing that happened out of sight is heard or replayed.
func catch_up(players: Array[Player] = []) -> void:
	if _stale:
		_unheard(sync.bind(players, true))
	elif _creatures_stale:
		_unheard(sync_creatures.bind(true))


## perf [2]: calls `f` with this map's figures hidden (their sounds and hit pauses only remember), the entities shown again after.
func _unheard(f: Callable) -> void:
	var shown: bool = entities != null and entities.visible and not hidden()
	if shown:
		entities.visible = false
	f.call()
	if shown:
		entities.visible = true


## The game ticks since the last sync: 1 where every tick syncs once (alone, a host). A guest draws every frame of its screen, so it says here how
## many ticks went by (none, or several): what the views count in ticks (the hit shake, the bursts, the flickers, the boss's fade) would run
## with the frame rate.
static var steps: int = 1


## Shows the arena as it is now; `players` = the players on this map (their down bars). perf [2]: nothing while the map is hidden (a host's
## map that only a guest is on, the map just left) unless `force` (catch_up): it is drawn as it is when it is shown again, unheard.
func sync(players: Array[Player] = [], force: bool = false) -> void:
	if arena == null:
		return
	if not force and hidden():
		_stale = true
		_creatures_stale = true
		return
	if not force and _stale:
		catch_up(players)  # shown again without Main._show_map's catch-up (tests)
		return
	_stale = false
	_tell_third()
	var seen: Dictionary[int, bool] = {}
	var praying: HereticSim = HereticKindsView.at_prayer(arena)
	for h: HereticSim in arena.heretics:
		seen[h.id] = true
		var node: Heretic = heretics.get(h.id, null)
		if node == null:
			node = Heretic.new()
			node.data = arena.data
			node.name = StringName("Heretic_%d" % h.id)
			entities.add_child(node)
			heretics[h.id] = node
			if _fade_new and not force and arena.map_id == Config.MAP_SURFACE:
				_fade_in(node)  # R83 (night-4): one spawned on screen no longer pops up
		node.show_prayer(HereticKindsView.prayer(arena) if h == praying else -1.0)
		node.risen = SaintView.risen(arena.boss, h.pos) if h.kind == HereticSim.ROOT else 1.0
		node.show_sim(h)
		node.visible = not h.gone() and (h.kind != &"root" or not SaintView.below(arena.boss, h.pos))  # 2-3: one the saint called comes up inside its roots
	for id: int in heretics.keys():
		if not seen.has(id):
			_free(heretics[id])
			heretics.erase(id)
	_fade_new = true
	var flying: Dictionary[int, bool] = {}
	for s: Arena.Shot in arena.shots:
		flying[s.id] = true
		var n: Node2D = shots.get(s.id, null)
		if n == null:
			n = _shot_node(s)
			shots[s.id] = n
			n.set_meta(&"from", _aside(s, players))
		n.position = s.pos.round()
		var sp: Sprite2D = n.get_node(^"Sprite") as Sprite2D
		sp.texture = ShotArt.shot(s)
		sp.visible = not Stuck3D.draws()
		var from: Vector2 = n.get_meta(&"from")
		if from != Vector2.ZERO:
			for part: Node2D in n.get_children():
				part.position = aside_of(s).round() - Vector2(0, Config.SHOT_DRAW_LIFT_PX)
			if from == Vector2.ZERO:
				n.set_meta(&"from", from)
	for id: int in shots.keys():
		if not flying.has(id):
			_free(shots[id])
			shots.erase(id)
	_sync_flasks(players)
	_sync_bursts()
	_sync_strikes()  # M9b
	_sync_zones()
	_sync_shrine()
	_sync_ash_shrines()  # 2-3
	_sync_down_bars(players)
	_sync_friend_bars(players)  # playtest together-1
	if not creatures_by_owner or _creatures_stale:
		sync_creatures(force)  # M11a (perf [2]: the owner's call after the herd's step, or the catch-up)
	if boss_view != null:
		boss_view.sync()  # M12a
	if arena.kinds_on:
		if kinds_view == null:
			kinds_view = HereticKindsView.new()  # 2-3
			kinds_view.setup(arena, entities, _ground_layer())
			kinds_view.foes = heretics
		kinds_view.sync()
	ears.hear(arena, entities.is_visible_in_tree())  # 2-3
	straw.look(arena, Feel.local_player())
	blade.look(arena, Feel.local_player(), players)


## Before the foes show what they lost: whether the local player's third blow is on the screen (Feel.third_shown), and whether the last that met one
## was the second and the next, with the same weapon, does something.
func _tell_third() -> void:
	var me: Player = Feel.local_player()
	Feel.third_shown = me != null and arena.bursts.any(func(b: Arena.Burst) -> bool: return b.blow and b.owner_id == me.get_instance_id())
	Feel.second_shown = me != null and ThirdHit.does(me.action_item) and arena.third.second(me.get_instance_id())


## R83 (the human picked the 12-11 report's night-4): a new heretic's node goes from clear to whole over Config.HERETIC_FADE_IN_SEC (only the
## picture: where and when it spawns is as before).
static func _fade_in(node: Node2D) -> void:
	if not node.is_inside_tree():
		return
	node.modulate.a = 0.0
	# in the physics frames: before Cards3D looks, which draws the fade another way
	node.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(node, ^"modulate:a", 1.0, Config.HERETIC_FADE_IN_SEC)


## M11a: the herd as it is now (Main after its step: the creatures' clock runs with nobody on the map too). perf [2]: nothing while the map
## is hidden unless `force` (catch_up).
func sync_creatures(force: bool = false) -> void:
	if arena == null or arena.herd == null:
		return
	if not force and hidden():
		_creatures_stale = true
		return
	if not force and _creatures_stale:
		_unheard(sync_creatures.bind(true))
		return
	_creatures_stale = false
	_tell_third()
	var seen: Dictionary[int, bool] = {}
	for c: CreatureSim in arena.herd.list:
		seen[c.id] = true
		var node: CreatureView = creatures.get(c.id, null)
		if node == null:
			node = CreatureView.new()
			node.data = arena.data
			node.name = StringName("Creature_%d" % c.id)
			entities.add_child(node)
			creatures[c.id] = node
		node.show_sim(c, creatures_by_owner)
	for id: int in creatures.keys():
		if not seen.has(id):
			_free(creatures[id])
			creatures.erase(id)


## How far (px in the picture) shot `s` is drawn from its place now.
func aside_of(s: Arena.Shot) -> Vector2:
	var n: Node2D = shots.get(s.id, null)
	if n == null:
		return Vector2.ZERO
	var from: Vector2 = n.get_meta(&"from")
	return eased(from, s.origin, s.pos)


## The same of bottle `f`, which leaves the hand of a tall figure (thrown_aside).
func aside_of_flask(f: Arena.Flask) -> Vector2:
	var n: Node2D = flasks.get(f.id, null)
	if n == null:
		return Vector2.ZERO
	var from: Vector2 = n.get_meta(&"from")
	return eased(from, f.origin, f.pos, f.target)


## The same of a foe's bolt or spit, and of his bottle.
func aside_of_bolt(b: BossFight.Bolt) -> Vector2:
	return kinds_view.aside_of_bolt(b) if kinds_view != null else Vector2.ZERO


func aside_of_bomb(f: Arena.Flask) -> Vector2:
	return kinds_view.aside_of_bomb(f) if kinds_view != null else Vector2.ZERO


## How far in the picture from where shot `s` is drawn the bow or the staff of a tall figure (● R124) lets it go; only the picture: its line stays the rules'.
static func _aside(s: Arena.Shot, players: Array[Player]) -> Vector2:
	var p: Player = _whose(s.owner_id, players)
	return off(p.sim_position, s.origin, p.character.tall.muzzle()) if p != null and p.character.tall != null else Vector2.ZERO


## The same of what `p` throws from `origin`: from the hand he throws with.
static func thrown_aside(p: Player, origin: Vector2) -> Vector2:
	return off(p.sim_position, origin, throwing_hand(p)) if p != null and p.character.tall != null else Vector2.ZERO


## Where the hand is from which `p`, who has a tall figure, throws (px from his feet, in the picture).
static func throwing_hand(p: Player) -> Vector2:
	var from: Vector2 = p.character.tall.muzzle() if p.character.tall.seen_move() == TallActs.THROW else Vector2.INF  # of another movement it is his weapon's end
	if from != Vector2.INF:
		return from
	return HANDS[p.character.side if p.character.side >= 0 else WayShown.OF_FACING[p.character.direction]] * TallSheet.DOT


## What is left of `from` (thrown_aside) at `pos` of the way: it comes onto its line in SHOT_EASE_PX, or by where it lands.
static func eased(from: Vector2, origin: Vector2, pos: Vector2, target: Vector2 = Vector2.INF) -> Vector2:
	return from * maxf(1.0 - pos.distance_to(origin) / clampf(origin.distance_to(target), 1.0, SHOT_EASE_PX), 0.0)


static func _whose(owner_id: int, players: Array[Player]) -> Player:
	for p: Player in players:
		if is_instance_valid(p) and p.get_instance_id() == owner_id:
			return p
	return null


## How far in the picture from its place, over which a shot is drawn, that which began at `origin` leaves one who stands at `feet`: `from` (px from his feet, in
## the picture; INF: nobody says).
static func off(feet: Vector2, origin: Vector2, from: Vector2) -> Vector2:
	if from == Vector2.INF:
		return Vector2.ZERO
	return Vector2(0, Config.SHOT_DRAW_LIFT_PX) + upright(from - MapCam.now.in_picture(origin - feet) / Vector2(1.0, Ground3D.per_px()))


## What is `at` in the picture from a place on the ground (px: to its right, down it), with a height over the ground there for how far up it is: a tall figure's picture is
## seen dot for dot, and of a height the camera sees less.
static func upright(at: Vector2) -> Vector2:
	var cam: MapCam = MapCam.now
	return at * Vector2(1.0, cam.rise / cos(cam.angle) if cam.dotted else 1.0)


func _shot_node(s: Arena.Shot) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = StringName("Shot_%d" % s.id)
	var sp: Sprite2D = Sprite2D.new()
	sp.name = &"Sprite"
	sp.position = Vector2(0, -Config.SHOT_DRAW_LIFT_PX)
	sp.light_mask = Config.LIGHT_LAYER_ACTORS
	sp.material = FixtureView.unshaded_material()
	n.add_child(sp)
	if s.kind == Combat.Kind.BOLT:
		n.add_child(TorchLight.small(Config.HOLY_BOLT_LIGHT_RADIUS_PX, Config.HOLY_BOLT_LIGHT_ENERGY, sp.position))  # R83: the holy light shines
	entities.add_child(n)
	return n


## M9a: a node per skill burst (its picture for its age; it follows its player, Arena._age_bursts).
func _sync_bursts() -> void:
	var seen: Dictionary[int, bool] = {}
	for b: Arena.Burst in arena.bursts:
		if b.kind in HereticKindsView.NO_RINGS:
			continue  # HereticKindsView._sync_gulps
		seen[b.id] = true
		var n: Node2D = bursts.get(b.id, null)
		if n == null:
			n = Node2D.new()
			n.name = StringName("Burst_%d" % b.id)
			var sp: Sprite2D = Sprite2D.new()
			sp.name = &"Sprite"
			sp.centered = false
			sp.light_mask = Config.LIGHT_LAYER_ACTORS
			n.add_child(sp)
			entities.add_child(n)
			bursts[b.id] = n
			n.set_meta(CUTS, _cuts(b))
			Glints3D.burst(entities, b.pos, b.kind, b.radius, b.blow)
			if View3D.live != null and View3D.live.debris != null and Feel.shown(entities):
				View3D.live.debris.land(b)
		n.position = b.pos.round()
		var sprite: Sprite2D = n.get_node(^"Sprite") as Sprite2D
		var sheet: StringName = SkillVfx.burst_sheet(b.kind, b.radius)
		if sheet != &"":  # 2-3 R73: its strip (an arc turned to its aim)
			SkillVfx.show(sprite, sheet, SkillVfx.once_frame(sheet, b.age, Config.SKILL_BURST_TICKS), SkillVfx.burst_lift(b.kind),
				MapCam.now.in_picture(Combat.aim_vector(b.aim)).angle() if is_arc(b.kind) else 0.0, SkillVfx.scale_for(sheet, b.radius), b.arc_deg)
			sprite.material = SkillVfx.look(sprite.texture, SkillVfx.is_fine(sheet))
			sprite.visible = not _calls(b, n) and not Burst3D.has(b.kind) and not (n.get_meta(CUTS) and SkillVfx.is_blade(sheet, sprite.frame))
			n.set_meta(BLADE, SkillVfx.is_blade(sheet, sprite.frame))
			if SkillVfx.GROUND.has(sheet):
				_show_burst_ground(b, n, sprite, sheet)
			continue
		var ring: Node2D = _burst_ground(b, n.position)  # no strip: the ring alone, centred on the feet
		_set_texture(ring, burst_texture(b.kind, burst_frame(b.age), b.radius), -Vector2.ONE * burst_half(b.radius))
	for id: int in bursts.keys():
		if not seen.has(id):
			var who: int = (bursts[id] as Node2D).get_meta(CALLER, 0)
			var by: TallFigure = instance_from_id(who) as TallFigure if who != 0 else null
			if by != null:
				by.calls(-1.0)
			_free(bursts[id])
			bursts.erase(id)
			if burst_grounds.has(id):
				_free(burst_grounds[id])
				burst_grounds.erase(id)


## Whether burst `b` is a call and he who calls a tall figure: he does it himself then, with a light at the end of his blade; the strip's pillar stood before his
## face. What is on the ground, as wide as it is heard, stays. `n`: the burst's node.
func _calls(b: Arena.Burst, n: Node2D) -> bool:
	var by: Player = instance_from_id(b.owner_id) as Player if b.kind == Arena.BurstKind.TAUNT and b.owner_id != 0 else null
	if by == null or by.character.tall == null:
		return false
	by.character.tall.calls(float(b.age) / Config.SKILL_BURST_TICKS)
	n.set_meta(CALLER, by.character.tall.get_instance_id())
	return true


## Whether burst `b` is a skill's whose blade leaves its own band, the way his picture goes who strikes it (SwingArc.LENT): the strip's goes level round him.
func _cuts(b: Arena.Burst) -> bool:
	var by: Player = instance_from_id(b.owner_id) as Player if b.kind in [Arena.BurstKind.CRUSH, Arena.BurstKind.HEAVY] and b.owner_id != 0 else null
	return by != null and SwingArc.LENT.has(SwingArc.swung(by))


## 2-3: what of burst `b`, drawn with strip `sheet`, is on the ground where its blow lands, under everybody; the burst's node `n` moves there too (it
## sorts by it) and its `sprite` back, so the picture stays where it was.
func _show_burst_ground(b: Arena.Burst, n: Node2D, sprite: Sprite2D, sheet: StringName) -> void:
	var row: Array = SkillVfx.GROUND[sheet]
	var strip: StringName = row[0]
	var scale: float = SkillVfx.scale_for(sheet, b.radius)
	var on: Vector2 = SkillVfx.lands(b)
	var lands: Vector2 = on - n.position
	if not n.get_meta(BLADE, false):  # the blade goes round the striker
		n.position = on
		sprite.position -= MapCam.now.in_picture(lands).round()
	SkillVfx.show(_burst_ground(b, on).get_node(^"Sprite") as Sprite2D, strip, SkillVfx.once_frame(strip, b.age, Config.SKILL_BURST_TICKS),
		0.0, 0.0, scale)


## The node of burst `b` on the ground layer, now at `at`.
func _burst_ground(b: Arena.Burst, at: Vector2) -> Node2D:
	var n: Node2D = burst_grounds.get(b.id, null)
	if n == null:
		n = _sprite_node("BurstGround_%d" % b.id, _ground_layer())
		burst_grounds[b.id] = n
	(n.get_node(^"Sprite") as Sprite2D).visible = not OurRings3D.has_blow(b.kind)
	n.position = at
	return n


## M9a: the burst frame for a burst `age` ticks old (BURST_FRAMES over Config.SKILL_BURST_TICKS).
static func burst_frame(age: int) -> int:
	return clampi(age * BURST_FRAMES / maxi(Config.SKILL_BURST_TICKS, 1), 0, BURST_FRAMES - 1)


## M9a: half the burst picture's size for a ring reaching `radius` px (a px more than the ring and its 2x2 dots).
static func burst_half(radius: float) -> int:
	return ceili(radius) + 2


static func burst_texture(kind: int, frame: int, radius: float) -> ImageTexture:
	var key: String = "%d/%d/%d" % [kind, frame, roundi(radius)]
	if not _burst.has(key):
		_burst[key] = ImageTexture.create_from_image(burst_image(kind, frame, radius))
	return _burst[key]


## M9b: a melee weapon skill's arc (drawn only inside its arc around its aim).
static func is_arc(kind: int) -> bool:
	return kind == Arena.BurstKind.CRUSH or kind == Arena.BurstKind.HEAVY or kind == Arena.BurstKind.SWEEP


## M9a: the ring of a burst with no strip: frame `frame` of `kind` (Arena.BurstKind) reaching `radius` px, a (2 * burst_half + 1) square with
## the burst's point in the middle: 2x2 dots (colour, the dark corner) at (frame + 1) / BURST_FRAMES of the radius, one dot per
## BURST_DOT_SPACING_PX of its circumference (at least BURST_MIN_DOTS), turned half a dot each frame.
static func burst_image(kind: int, frame: int, radius: float) -> Image:
	var half: int = burst_half(radius)
	var size: int = half * 2 + 1
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var colours: Array = BURST_COLOURS[clampi(kind, 0, BURST_COLOURS.size() - 1)]
	var c0: Color = colours[0]
	var c1: Color = colours[1]
	var r: float = radius * (frame + 1) / BURST_FRAMES
	var dots: int = maxi(BURST_MIN_DOTS, ceili(TAU * r / BURST_DOT_SPACING_PX))
	for k: int in dots:
		var a: float = TAU * (k + 0.5 * frame) / dots
		var p: Vector2i = Vector2i(roundi(half + r * cos(a)), roundi(half + r * sin(a)))
		for dy: int in 2:
			for dx: int in 2:
				_put(img, p + Vector2i(dx, dy), c1 if dx == 1 and dy == 1 else c0)
	return img


# --- M9b: the strikes and the zones ---------------------------------------------------------------------------

## M9b: the ground layer (made once: a Node2D just before the entities in their parent, else under them).
func _ground_layer() -> Node2D:
	if ground != null and is_instance_valid(ground):
		return ground
	ground = Node2D.new()
	ground.name = &"SkillGround"
	var parent: Node = entities.get_parent()
	if parent != null:
		parent.add_child(ground)
		parent.move_child(ground, entities.get_index())
	else:
		entities.add_child(ground)
	return ground


## M9b: an unshaded sprite node named `node_name` (its picture's top-left set later) under `parent`.
func _sprite_node(node_name: String, parent: Node2D) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = StringName(node_name)
	var sp: Sprite2D = Sprite2D.new()
	sp.name = &"Sprite"
	sp.centered = false
	sp.material = FixtureView.unshaded_material()
	sp.light_mask = Config.LIGHT_LAYER_ACTORS
	n.add_child(sp)
	parent.add_child(n)
	return n


static func _set_texture(n: Node2D, tex: Texture2D, at: Vector2) -> void:
	var sprite: Sprite2D = n.get_node(^"Sprite") as Sprite2D
	if sprite.texture != tex:
		sprite.texture = tex
	sprite.position = at


## M9b: a ring node per strike waiting (ground layer, its warning frame) and its falling shapes (entities, seen only in its last
## Config.SKILL_FALL_TICKS, coming down from Config.SKILL_FALL_HEIGHT_PX).
func _sync_strikes() -> void:
	var seen: Dictionary[int, bool] = {}
	for s: Arena.Strike in arena.strikes:
		seen[s.id] = true
		var ring: Node2D = strike_rings.get(s.id, null)
		if ring == null:
			ring = _sprite_node("Strike_%d" % s.id, _ground_layer())
			strike_rings[s.id] = ring
		ring.position = s.pos.round()
		ring.visible = not MapCam.now.dotted  # there OurRings3D draws it
		var warn: StringName = SkillVfx.strike_sheet(s.kind)
		SkillVfx.show(ring.get_node(^"Sprite") as Sprite2D, warn, SkillVfx.once_frame(warn, s.age, s.delay), 0.0, 0.0,
			SkillVfx.scale_for(warn, s.radius))
		var fall: Node2D = strike_falls.get(s.id, null)
		if fall == null:
			fall = _sprite_node("Fall_%d" % s.id, entities)
			strike_falls[s.id] = fall
		fall.position = s.pos.round()
		var drop: int = fall_offset(s.left())
		fall.visible = drop >= 0 and not Stuck3D.draws()
		var half: int = burst_half(s.radius)
		_set_texture(fall, ShotArt.fall(s.kind, s.radius), Vector2(-half, -half - ShotArt.FALL_ROOM - maxi(drop, 0)))
	for id: int in strike_rings.keys():
		if not seen.has(id):
			_free(strike_rings[id])
			strike_rings.erase(id)
			if strike_falls.has(id):
				_free(strike_falls[id])
				strike_falls.erase(id)


## M9b: how far above the ground (px) a strike's shapes are with `left` ticks before it lands; -1 = not seen yet.
static func fall_offset(left: int) -> int:
	if left > Config.SKILL_FALL_TICKS:
		return -1
	return Config.SKILL_FALL_HEIGHT_PX * left / maxi(Config.SKILL_FALL_TICKS, 1)


## M9b: the spots (relative to the circle's middle) of the STRIKE_SHAPES falling shapes of a circle of `radius`: golden-angle spots
## within STRIKE_SHAPE_SPREAD of the radius (the k-th at sqrt((k + 0.5) / n) of it), whole px.
static func fall_spots(radius: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k: int in STRIKE_SHAPES:
		var rr: float = radius * STRIKE_SHAPE_SPREAD * sqrt((k + 0.5) / STRIKE_SHAPES)
		var a: float = k * GOLDEN_ANGLE
		out.append(Vector2i(roundi(rr * cos(a)), roundi(rr * sin(a))))
	return out


## M9b: a picture node per zone (ground layer) at its point, its frame for its age.
func _sync_zones() -> void:
	var seen: Dictionary[int, bool] = {}
	for z: Arena.Zone in arena.zones:
		seen[z.id] = true
		var n: Node2D = zones.get(z.id, null)
		if n == null:
			n = _sprite_node("Zone_%d" % z.id, _ground_layer())
			zones[z.id] = n
		n.position = z.pos.round()
		n.visible = not MapCam.now.dotted  # there OurRings3D draws it
		if Sent.flies(z):
			n.set_meta(&"flies", true)
		elif n.has_meta(&"flies"):  # its bottle breaks
			n.remove_meta(&"flies")
			Glints3D.splash(entities, z.pos, Potions.Effect.HEAL)
		var loop: StringName = SkillVfx.zone_sheet(z.kind)
		SkillVfx.show(n.get_node(^"Sprite") as Sprite2D, loop, SkillVfx.loop_frame(loop, z.age), 0.0, 0.0, SkillVfx.scale_for(loop, z.radius))
	for id: int in zones.keys():
		if not seen.has(id):
			_free(zones[id])
			zones.erase(id)


static func _put(img: Image, p: Vector2i, c: Color) -> void:
	if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
		img.set_pixelv(p, c)


## M6a: a node per thrown potion (on its arc) and per splash (the frame for its age).
func _sync_flasks(players: Array[Player]) -> void:
	var seen: Dictionary[int, bool] = {}
	for f: Arena.Flask in arena.flasks:
		seen[f.id] = true
		var n: Node2D = flasks.get(f.id, null)
		if n == null:
			n = Node2D.new()
			n.name = StringName("Flask_%d" % f.id)
			var sp: Sprite2D = Sprite2D.new()
			sp.name = &"Sprite"
			sp.texture = ItemIcons.texture_for(f.item)
			sp.centered = false
			sp.light_mask = Config.LIGHT_LAYER_ACTORS
			sp.material = FixtureView.unshaded_material()  # M6-fix: it reads in the dark like its splash (it was shaded)
			n.add_child(sp)
			entities.add_child(n)
			flasks[f.id] = n
			n.set_meta(&"from", thrown_aside(_whose(f.owner_id, players), f.origin))
		n.position = f.pos.round()
		var bottle: Sprite2D = n.get_node(^"Sprite") as Sprite2D
		bottle.position = Vector2(flask_offset(f.progress())) + aside_of_flask(f).round()
		var turning: AtlasTexture = ShotArt.flask(f)
		if turning != null:
			bottle.texture = turning
			bottle.visible = not Stuck3D.draws()
	for id: int in flasks.keys():
		if not seen.has(id):
			_free(flasks[id])
			flasks.erase(id)
	var shown: Dictionary[int, bool] = {}
	for s: Arena.Splash in arena.splashes:
		shown[s.id] = true
		var n2: Node2D = splashes.get(s.id, null)
		if n2 == null:
			n2 = Node2D.new()
			n2.name = StringName("Splash_%d" % s.id)
			n2.position = s.pos.round()
			var sp2: Sprite2D = Sprite2D.new()
			sp2.name = &"Sprite"
			sp2.centered = false
			sp2.position = -Vector2(SPLASH_HALF, SPLASH_HALF)
			sp2.material = FixtureView.unshaded_material()
			sp2.light_mask = Config.LIGHT_LAYER_ACTORS
			n2.add_child(sp2)
			entities.add_child(n2)
			splashes[s.id] = n2
			Glints3D.splash(entities, s.pos, Potions.effect_of(s.item))
		var effect: int = Potions.effect_of(s.item)
		var tex: Texture2D = ShotArt.splash(effect, s.age)
		var sprite: Sprite2D = n2.get_node(^"Sprite") as Sprite2D
		sprite.visible = not Splash3D.draws()
		if sprite.texture != tex:
			sprite.texture = tex
	for id: int in splashes.keys():
		if not shown.has(id):
			_free(splashes[id])
			splashes.erase(id)


## M6a: the top-left of a thrown potion's 16x16 icon relative to its ground point, `t` (0..1) of the way: lifted
## Config.SHOT_DRAW_LIFT_PX like a shot plus an arc of Config.THROW_ARC_PX at the middle.
static func flask_offset(t: float) -> Vector2i:
	return Vector2i(-8, -8 - roundi(flask_lift(t)))


## How far over its ground point (px) its middle is then.
static func flask_lift(t: float) -> float:
	return Config.SHOT_DRAW_LIFT_PX + Config.THROW_ARC_PX * sin(clampf(t, 0.0, 1.0) * PI)


## Where the bar of a heretics' shrine on the cells `rect` hangs: there over the middle of the thing, for the middle of its south side is at the picture's lower
## left, and the bar was beside the horns.
static func shrine_bar_at(rect: Rect2i) -> Vector2:
	return (Vector2(rect.position) + Vector2(rect.size) / 2.0) * Config.TILE if MapCam.now.dotted else FixtureView.foot_of(rect)


## Its inside's top row over that (px), `kind`'s (WorldData.PLACEABLE_SHRINE or _ASH_SHRINE).
static func shrine_bar_y(kind: int) -> int:
	if MapCam.now.dotted:
		return -roundi(SHRINE_BAR_HIGH[kind] * MapCam.now.rise)
	return SHRINE_BAR_Y if kind == WorldData.PLACEABLE_SHRINE else ASH_BAR_Y


## A blow took something of the shrine of `kind` (WorldData.PLACEABLE_*) on `rect`, `hp` left of it: it answers the hand as a foe does, at the side of its front that he
## who is here struck. One that is kept lets half through: a grey number. What was gone before it was first seen here, or came without a `flash`, is no blow.
func _feel_shrine(rect: Rect2i, kind: int, hp: int, flash: int, by: int, how: HereticSim.Struck) -> void:
	var c: Vector2i = rect.position
	var was: int = _shrines_left.get(c, hp)
	_shrines_left[c] = hp
	if hp >= was or flash <= 0 and hp > 0:
		return
	var foot: Vector2 = FixtureView.foot_of(rect)
	var me: Player = Feel.local_player()
	if me != null and by == me.get_instance_id():
		foot.x = clampf(me.sim_position.x, (rect.position.x + 0.5) * Config.TILE, (rect.end.x - 0.5) * Config.TILE)
	var high: int = -shrine_bar_y(kind)
	Feel.foe_hit(entities, foot, was - hp, hp <= 0, false, high / 2, high + BossView.FEEL_OVER, false, ShrineWard.keepers(arena, c) > 0, Element.Foe.SHRINE, by, how)


func _sync_shrine() -> void:
	var rect: Rect2i = arena.shrine_rect()
	_altar = _altar if _altar.has_area() else rect
	if _altar.has_area():
		_feel_shrine(_altar, WorldData.PLACEABLE_SHRINE, arena.shrine_hp, arena.shrine_flash, arena.shrine_by, arena.shrine_how)
	var hurt: bool = rect.has_area() and arena.shrine_hp < Config.SHRINE_HP
	if not hurt:
		if shrine_bar != null:
			_free(shrine_bar)
			shrine_bar = null
		return
	if shrine_bar == null:
		shrine_bar = Node2D.new()
		shrine_bar.name = &"ShrineBar"
		shrine_bar.material = FixtureView.unshaded_material()
		shrine_bar.set_meta(&"high", -shrine_bar_y(WorldData.PLACEABLE_SHRINE))
		shrine_bar.draw.connect(_draw_shrine_bar)
		entities.add_child(shrine_bar)
		_shrine_ratio = -1.0
	shrine_bar.position = shrine_bar_at(rect)
	var ratio: float = float(arena.shrine_hp) / Config.SHRINE_HP
	if ratio != _shrine_ratio:
		_shrine_ratio = ratio
		shrine_bar.queue_redraw()
	var node: Node2D = _shrine_node(rect)
	if node != null:
		node.modulate = ShrineWard.tint(ShrineWard.keepers(arena, rect.position) > 0, arena.shrine_flash > 0, Engine.get_physics_frames())


func _shrine_node(rect: Rect2i) -> Node2D:
	if _shrine_node_rect == rect and is_instance_valid(_shrine_node_ref) and _shrine_node_ref.get_parent() == entities:
		return _shrine_node_ref
	_shrine_node_ref = null
	_shrine_node_rect = rect
	for child: Node in entities.get_children():
		if child is Node2D and child.name == &"Shrine":
			var n: Node2D = child as Node2D
			if n.has_meta(&"shrine_rect") and n.get_meta(&"shrine_rect") == rect:
				_shrine_node_ref = n
				return n
	return null


## 2-3: the corruption spread's small shrines (Arena.spread, offline on the surface): a hurt standing one shows a short HP bar over it and
## the hit flash, and its cracked picture at half its HP or less (FixtureView.show_ash_shrine_cracked); a kept one glows (ShrineWard).
func _sync_ash_shrines() -> void:
	var seen: Dictionary[Vector2i, bool] = {}
	var sp: CorruptionSpread = arena.spread if arena.spread != null and arena.spread.data == arena.data else null
	if sp != null:
		for src: CorruptionSpread.Source in sp.sources:
			if src.kind == CorruptionSpread.Kind.SHRINE:
				_feel_shrine(src.rect, WorldData.PLACEABLE_ASH_SHRINE, src.hp, src.flash, src.struck_by, src.struck_how)
		for i: int in sp.standing_shrines():
			var s: CorruptionSpread.Source = sp.sources[i]
			var c: Vector2i = s.rect.position
			var node: Node2D = _ash_shrine_node(c)
			if node != null:
				node.modulate = ShrineWard.tint(ShrineWard.keepers(arena, c) > 0, s.flash > 0, Engine.get_physics_frames())  # Arena.now stands still offline
				FixtureView.show_ash_shrine_cracked(node, s.hp * 2 <= Config.ASH_SHRINE_HP)
			if s.hp >= Config.ASH_SHRINE_HP:
				continue
			seen[c] = true
			var bar: Node2D = ash_bars.get(c, null)
			if bar == null:
				bar = Node2D.new()
				bar.name = StringName("AshShrineBar_%d_%d" % [c.x, c.y])
				bar.material = FixtureView.unshaded_material()
				bar.position = shrine_bar_at(Rect2i(c, Vector2i.ONE))
				bar.set_meta(&"high", -shrine_bar_y(WorldData.PLACEABLE_ASH_SHRINE))
				bar.draw.connect(_draw_ash_bar.bind(bar))
				entities.add_child(bar)
				ash_bars[c] = bar
			var ratio: float = float(s.hp) / Config.ASH_SHRINE_HP
			if bar.get_meta(&"ratio", -1.0) != ratio:
				bar.set_meta(&"ratio", ratio)
				bar.queue_redraw()
	for c2: Vector2i in ash_bars.keys():
		if not seen.has(c2):
			_free(ash_bars[c2])
			ash_bars.erase(c2)


func _ash_shrine_node(c: Vector2i) -> Node2D:
	return entities.get_node_or_null(NodePath("AshShrine_%d_%d" % [c.x, c.y])) as Node2D


func _draw_ash_bar(bar: Node2D) -> void:
	var w: int = ASH_BAR_WIDTH
	var ratio: float = bar.get_meta(&"ratio", 1.0)
	var left: Vector2 = Vector2(-w / 2 - 1, shrine_bar_y(WorldData.PLACEABLE_ASH_SHRINE) - 1)
	HpBar.paint(bar, left, Vector2i(w, 2), ceili(ratio * w), HpBar.FOE)


func _draw_shrine_bar() -> void:
	var w: int = SHRINE_BAR_WIDTH
	var left: Vector2 = Vector2(-w / 2 - 1, shrine_bar_y(WorldData.PLACEABLE_SHRINE) - 1)
	HpBar.paint(shrine_bar, left, Vector2i(w, 2), ceili(_shrine_ratio * w), HpBar.FOE)


func _sync_down_bars(players: Array[Player]) -> void:
	var seen: Dictionary[int, bool] = {}
	for p: Player in players:
		if p.vitals.life != Vitals.Life.DOWN:
			continue
		var key: int = p.get_instance_id()
		seen[key] = true
		var b: Node2D = _bars.get(key, null)
		if b == null:
			b = Node2D.new()
			b.name = StringName("DownBar_%s" % p.name)
			b.material = FixtureView.unshaded_material()
			b.draw.connect(_draw_down_bar.bind(b))
			entities.add_child(b)
			_bars[key] = b
		b.position = p.sim_position.round()
		b.set_meta(&"bleed", 1.0 - float(p.vitals.life_ticks) / Config.DOWN_TICKS)
		var need: int = Config.REVIVE_TICKS
		var reviver: Player = Arena.reviver_for(p, players)
		if reviver != null:
			need = maxi(Arena.revive_needed(reviver), 1)
		b.set_meta(&"revive", clampf(maxf(float(p.vitals.revive_ticks) / need, arena.casts.raising(p, players) if arena != null else 0.0), 0.0, 1.0))
		b.queue_redraw()
	for key: int in _bars.keys():
		if not seen.has(key):
			_free(_bars[key])
			_bars.erase(key)


## Two bars over a downed player: the time left before it dies (rust), the revive so far (gold).
func _draw_down_bar(b: Node2D) -> void:
	var bleed: float = b.get_meta(&"bleed", 0.0)
	var revive: float = b.get_meta(&"revive", 0.0)
	var left: Vector2 = Vector2(-DOWN_BAR_WIDTH / 2 - 1, DOWN_BAR_Y - 1)
	HpBar.paint(b, left, Vector2i(DOWN_BAR_WIDTH, 4), 0, HpBar.BLEED)
	HpBar.fill_rows(b, left + Vector2(1, 1), Vector2i(ceili(bleed * DOWN_BAR_WIDTH), 2), HpBar.BLEED)
	HpBar.fill_rows(b, left + Vector2(1, 3), Vector2i(ceili(revive * DOWN_BAR_WIDTH), 2), HpBar.GOLD)


## Playtest together-1: over every other player on this map that stands below full HP, its HP (HpBar, unshaded so it reads at night): the
## cleric sees whom to heal. From the vitals this machine has of it (a client gets every player's in the state batch). Not over this
## machine's own player (`controls`: its HUD has its bars), a downed one (its bleed-out bar) or a dead or hidden one.
func _sync_friend_bars(players: Array[Player]) -> void:
	var seen: Dictionary[int, bool] = {}
	for p: Player in players:
		if not friend_bar_shown(p):
			continue
		var key: int = p.get_instance_id()
		seen[key] = true
		var raw: Variant = friend_bars.get(key, null)
		var b: Node2D = null
		if is_instance_valid(raw):
			b = raw
		if b == null:
			b = Node2D.new()
			b.name = &"FriendBar"
			b.material = FixtureView.unshaded_material()
			b.draw.connect(_draw_friend_bar.bind(b))
			p.add_child(b)
			friend_bars[key] = b
		var beat: int = friend_beat(p.vitals.hp, Time.get_ticks_msec())
		if b.get_meta(&"hp", -1) != p.vitals.hp or b.get_meta(&"beat", 0) != beat:
			b.set_meta(&"hp", p.vitals.hp)
			b.set_meta(&"beat", beat)
			b.queue_redraw()
	for key: int in friend_bars.keys():
		if not seen.has(key):
			_drop_friend_bar(key)


func _drop_friend_bars() -> void:
	for key: int in friend_bars.keys():
		_drop_friend_bar(key)


## Frees friend bar `key` unless its player took it along when freed (a member who left).
func _drop_friend_bar(key: int) -> void:
	var raw: Variant = friend_bars[key]
	if is_instance_valid(raw):
		var n: Node = raw
		_free(n)
	friend_bars.erase(key)


## Whether player `p` shows its HP over its head (_sync_friend_bars).
static func friend_bar_shown(p: Player) -> bool:
	return is_instance_valid(p) and not p.controls and p.visible and p.vitals.life == Vitals.Life.ALIVE \
		and p.vitals.hp < Config.PLAYER_HP_MAX


## The friend bar's inside top row (px from the feet).
static func friend_bar_y() -> int:
	return FRIEND_BAR_Y


## The friend bar's filled width (px) at `hp` (at least 1 px while alive).
static func friend_fill(hp: int) -> int:
	return clampi(ceili(float(hp) / Config.PLAYER_HP_MAX * FRIEND_BAR_SIZE.x), 1 if hp > 0 else 0, FRIEND_BAR_SIZE.x)


## How strong the edge of a friend's bar beats at `hp`, `ms` into the game: FRIEND_BEATS down to 1, 0 with more HP than LowHp.AT.
static func friend_beat(hp: int, ms: int) -> int:
	return FRIEND_BEATS - posmod(ms, LowHp.BEAT_MS) * FRIEND_BEATS / LowHp.BEAT_MS if hp <= LowHp.AT else 0


func _draw_friend_bar(b: Node2D) -> void:
	var hp: int = b.get_meta(&"hp", 0)
	var fill: int = friend_fill(hp)
	var left: Vector2 = Vector2(-FRIEND_BAR_SIZE.x / 2 - 1, friend_bar_y() - 1)
	HpBar.paint(b, left, FRIEND_BAR_SIZE, fill, HpBar.ALLY)
	var beat: int = b.get_meta(&"beat", 0)
	if beat > 0:
		HpBar.edge(b, left, FRIEND_BAR_SIZE + Vector2i(2, 2), HpBar.OUTLINE.lerp(friend_low, float(beat) / FRIEND_BEATS))


func _free(n: Node) -> void:
	if is_instance_valid(n):
		n.get_parent().remove_child(n)
		n.free()


## M9b: frees every node of `nodes` and empties it.
func _free_all(nodes: Dictionary[int, Node2D]) -> void:
	for n: Node2D in nodes.values():
		_free(n)
	nodes.clear()
