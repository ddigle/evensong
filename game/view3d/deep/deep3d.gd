class_name Deep3D
extends Cave3D
## R112 (view only): a wide dungeon (DungeonSet.WIDE, --map=new) as it is meant to be seen: its rock in 3D with hewn walls where the generator made floor and
## broken rock where somebody dug, paving, small things, lamps, haze. All of it is laid by rule from what the world has now and from its seed (DeepPlan), so any
## map of the generator, any tunnel and any torch has its picture; the rules know nothing of it. Without the art's files a wide dungeon is drawn like the
## old ones (is_drawn()): Cave3D.
##
##   DeepPlan    what is where            DeepShape   the rock's form
##   DeepWork    builds, on other threads, in squares (DeepLot)
##   DeepAhead   has it built before somebody goes down
##   DeepLamps   the real lights          DeepAir     flames, haze, painted light
##   DeepWarn    the fights' warnings     DeepLook    colours, materials, files
## The flat game's own drawing of the rock, its floor and what lies on it is not shown (View3D._sort_layers); what it draws on the ground besides, blood, ash, a floor
## piece, a target, is laid over the floor (_lay).

## IMPL: over the floor (units): the flat game's drawings, and how much nearer they are drawn, over the footing's stones; the sheet under it all.
const OVER: float = 0.02
const NEARER: float = 0.26
## IMPL: the sides of the pieces the sheet over the floor is made of (tiles). What brings it nearer (laid.gdshader) is reckoned at the corners: in a triangle
## that goes on behind the camera it came out the wrong way round, and the pools and fires on the floor were gone (one ending just before the camera: far too near).
const PIECE: int = 4
const UNDER: float = -0.4
const PAST_SHEET: float = 40.0
## Of the lit ore: how large its sparkle is (dots), from how far a lamp makes it (units).
const GLINT: float = 5.0 * DeepCut.DOT
const GLINT_LIT: float = 4.6
const GLINTS: Dictionary[int, Color] = {Walls.ORE_COPPER: Color("#ffc890"), Walls.ORE_IRON: Color("#c8d0de"), Walls.ORE_SILVER: Color("#ecf6ff"),
	Walls.ORE_THIRD: Color("#ecf6ff")}
## So many people behind a rock or a thing have a round window in it (rock.gdshader, things.gdshader).
const WINDOWS: int = 12
const HALF: float = 0.62 / 2.0
## So many tiles of floor the arch over the stairs can hide.
const BEHIND: int = 3
const MATERIALS: Array[StringName] = [&"rock", &"cut", &"dim", &"sheet", &"small", &"things", &"flames", &"halos", &"paint", &"dust", &"teeth"]
const STANDING: Array[StringName] = [&"stands", &"stands_cut"]  ## the third dungeon's pillars' (DeepHall)
## Step of the ray that looks for the rock under the mouse (units).
const RAY: float = 0.05
## So many tiles of rock dug or built while nobody was there (take): each brings the land of SHAPE (221 tiles) with it, and all of a dungeon's is 4,800.
const MANY_DUG: int = 20

var plan: DeepPlan
var look: DeepLook
var work: DeepWork
var lamps: DeepLamps
var warn: DeepWarn
var stars: DeepStars
var _mats: Dictionary[StringName, ShaderMaterial] = {}
var _squares: Dictionary[Vector2i, Dictionary] = {}  # by DeepLot's square: what it is made of -> its node
var _wide: Dictionary[StringName, MeshInstance3D] = {}  # DeepAir's meshes, the teeth
var _ask: ImageTexture
var _more: ImageTexture
var _land: ImageTexture
var _glint: MultiMeshInstance3D
var _cracks: Dictionary[Vector2i, MeshInstance3D] = {}
var _crack_was: Dictionary[Vector2i, int] = {}
var _laid: ShaderMaterial
var _bodies: Dictionary[StringName, ArrayMesh] = {}
## Its files from the disk, if they were read before it was wanted (DeepAhead).
var files: Array[Resource] = []
var _waiting: Array[Vector2i] = []
var _building: Array[Vector2i] = []  # what `work` is at: the old rock still shows there
var _behind: Rect2 = Rect2()
var _to_do: Array[Callable] = []  # what is left of furnish()


## Whether the dungeon of `d` has this picture.
static func is_drawn(d: WorldData) -> bool:
	return d != null and d.map_id != Config.MAP_SURFACE and DungeonSet.of(d.size).wide and DeepLook.is_there()


func _init() -> void:
	name = &"Deep3D"


func setup(p_cave: CaveView, _drawn: Material) -> void:
	cave = p_cave
	begin(made(p_cave.data, lair_of(p_cave.data), DeepPlan.Buried.of(p_cave.data), relief_of(p_cave.data), DeepWork.THREADS, true))
	while furnish():
		pass
	DeepWarn.tells = true


## What there is to see in the dungeon of `d`, its boss in `lair` (null: nowhere), its room nobody sees, by `threads` threads (`soon`: before their other
## work): most of what it takes to build it. On any thread, while nobody edits `d`; it reads nothing from the disk then (DeepAhead: that would wait for the
## main thread) but DeepPieces, if they are not there yet.
static func made(d: WorldData, lair: BossRoom.Layout, buried: DeepPlan.Buried, relief: Image, threads: int, soon: bool) -> DeepWork:
	var w: DeepWork = DeepWork.new(DeepPlan.new(d, lair, buried), relief)
	w.first(threads, soon)
	return w


static func relief_of(d: WorldData) -> Image:
	return DeepLook.new(DeepLook.which_of(d.map_id)).own("relief").get_image()


## Where the boss of `d` is. A session's guest who is not down there has no fight but still knows the place.
static func lair_of(d: WorldData) -> BossRoom.Layout:
	if d.boss_fight != null:
		return d.boss_fight.room
	return d.boss_site.layout() if d.boss_site != null else null


## Takes what is `made`; furnish() lays it out.
func begin(p_work: DeepWork) -> void:
	work = p_work
	plan = work.plan
	data = plan.data
	look = DeepLook.new(plan.look())
	_to_do = [_people, _pictures]
	for k: StringName in MATERIALS:
		_to_do.append(func() -> void: _mats[k] = _material(k))
	if plan.third:
		for k: StringName in STANDING:
			_to_do.append(func() -> void: _mats[k] = _material(k))
	for l: DeepLot in work.fresh:
		_to_do.append(_show_lot.bind(l))
	_to_do.append_array([_show_rest, _under_all, _stairs] as Array[Callable])


## Does one step more of what begin() began, a few ms at most; false: it is whole.
func furnish() -> bool:
	if not _to_do.is_empty():
		var next: Callable = _to_do.pop_front()
		next.call()
	return not _to_do.is_empty()


func _people() -> void:
	lamps = DeepLamps.new(plan.second)
	add_child(lamps)
	warn = DeepWarn.new()
	add_child(warn)
	warn.setup(Vector2(data.size))
	stars = DeepStars.new()
	add_child(stars)
	stars.setup(Vector2(data.size))


## Whether it is whole, and may be kept for the next time somebody goes down (View3D).
func at_rest() -> bool:
	return work.step == DeepWork.Step.IDLE and _waiting.is_empty() and _to_do.is_empty()


## Whether it is the picture of the dungeon of `d`, whatever has been dug there.
func is_of(d: WorldData) -> bool:
	return d.map_id == data.map_id and d.world_seed == data.world_seed and d.size == data.size


## Goes over to `p_cave` if that is the same dungeon, and says whether it did: a guest gets it as new data each time he goes down. What has been dug
## there in the meantime is built before it shows; after so much of it that a new one is there sooner it does not.
func take(p_cave: CaveView) -> bool:
	var now: WorldData = p_cave.data
	if not is_of(now):
		return false
	cave = p_cave
	data = now
	plan.data = now
	if not work.begin(plan.changed(), MANY_DUG):
		return false
	if work.step != DeepWork.Step.IDLE:
		work.finish()
		_show_new()
		_building.clear()
	for c: Vector2i in _crack_was.keys():
		_crack_gone(c)
	DeepWarn.tells = true
	return true


## Where the floor shows the lava (ground.gdshader's `ask`), for what lies on it.
func shores() -> Texture2D:
	return _ask


func _pictures() -> void:
	_ask = ImageTexture.create_from_image(work.ask)
	_more = ImageTexture.create_from_image(work.more)
	_land = ImageTexture.create_from_image(work.land.picture)
	warn.lies_on(look.under_signs(_ask, Vector2(data.size)))


func _material(k: StringName) -> ShaderMaterial:
	match k:
		&"rock":
			return _gated(_over_land(look.rock()))
		&"cut":
			return _gated(_over_land(look.cut()))
		&"stands":
			return _over_land(look.standing())
		&"stands_cut":
			return _over_land(look.standing(look.cut()))
		&"dim":
			return DeepLook.material("shade", {&"tone": look.color(DeepLook.FOOT_SHADE)})
		&"sheet":
			var floor_: ShaderMaterial = look.floor_of(_ask, _more, Vector2(data.size))
			if plan.third and plan.boss_room >= 0:
				var room: Rect2i = plan.rooms[plan.boss_room]
				var middle: Vector2 = Vector2(room.position) + Vector2(room.size) * 0.5
				floor_.set_shader_parameter(&"hall", Vector3(middle.x, middle.y, minf(room.size.x, room.size.y) * 0.5 - 1.2))
			return floor_
		&"small":
			return look.small(_more, Vector2(data.size))
		&"things":
			return DeepLook.material("things", {&"atlas": look.things(), &"carved": look.things("_n")})
		&"teeth":
			return DeepLook.material("far", {&"sheet": look.own("far")})
	return DeepLook.material(k.trim_suffix("s"))  # flame, halo, paint, dust


## What is drawn in the rock round the stairs, and opens about people behind it (gate.gdshaderinc).
func _gated(m: ShaderMaterial) -> ShaderMaterial:
	if plan.stairs.has_area():
		var s: Rect2i = plan.stairs
		m.set_shader_parameter(&"gate", Vector4(s.position.x - 1.0, s.position.y - 2.0, s.end.x + 1.0, s.position.y - 0.02))
	return m


## What the lamps' light over the rock lies on.
func _over_land(m: ShaderMaterial) -> ShaderMaterial:
	m.set_shader_parameter(&"land", _land)
	m.set_shader_parameter(&"frame", work.land.frame())
	return m


## A dark sheet under everything: where dug walls meet the tops there are slivers.
func _under_all() -> void:
	var under: PlaneMesh = PlaneMesh.new()
	under.size = Vector2(data.size) + Vector2.ONE * 2.0 * PAST_SHEET
	var dark: StandardMaterial3D = StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = look.color(DeepLook.UNDER)
	var n: MeshInstance3D = _node(under, dark, false)
	n.position = Vector3(data.size.x / 2.0, UNDER, data.size.y / 2.0)


func _stairs() -> void:
	if plan.stairs.has_area():
		for k: StringName in [&"day", &"shaft"] as Array[StringName]:
			_mats[k] = _gated(DeepLook.material(k))
		_node(DeepStairs.day(plan.stairs), _mats[&"day"], false)
		_node(DeepStairs.shaft(plan.stairs), _mats[&"shaft"], false)


func _node(m: Mesh, with: Material, throws: bool) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = m
	n.material_override = with
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if throws else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


# --- what DeepWork made ------------------------------------------------------------------------------------------------------------------

func _show_new() -> void:
	for l: DeepLot in work.fresh:
		_show_lot(l)
	_show_rest()


func _show_lot(l: DeepLot) -> void:
	if not _squares.has(l.square):
		_squares[l.square] = {}
	var on: Dictionary = _squares[l.square]
	if l.parts & DeepLot.ROCK:
		_lay_bag(on, &"rock", l.cut.solid, true)
		_lay_bag(on, &"cut", l.cut.cards, false)
		_lay_bag(on, &"dim", l.cut.dim, false)
	if l.parts & DeepLot.FLOOR:
		_lay_bag(on, &"sheet", l.sheet, false)
		_lay_bag(on, &"small", l.floor_bag, false)
	if l.parts & DeepLot.THINGS:
		_lay_bag(on, &"things", l.things, true)


func _show_rest() -> void:
	_find_behind()
	work.fresh = []
	_ask.update(work.ask)
	_more.update(work.more)
	_land.update(work.land.picture)
	_lay_bag(_wide, &"flames", work.air.flames, false)
	_lay_bag(_wide, &"halos", work.air.halos, false)
	_lay_bag(_wide, &"paint", work.air.paint, false)
	_lay_bag(_wide, &"dust", work.air.dust, false)
	_lay_bag(_wide, &"teeth", work.teeth, false)
	lamps.lamps.clear()
	for l: DeepLot in work.lots.values():
		lamps.lamps.append_array(l.lamps)
	_sparkle()


func _lay_bag(on: Dictionary, what: StringName, bag: DeepBag, throws: bool) -> void:
	if on.has(what):
		var old: MeshInstance3D = on[what]
		old.queue_free()
		on.erase(what)
	if bag == null or bag.is_empty():
		return
	var n: MeshInstance3D = _node(bag.mesh(), _mats[what], throws)
	if what == &"dust" or what == &"flames" or what == &"halos":  # spread out by the shader
		n.extra_cull_margin = 4.0
	on[what] = n


## The ore's glints, all in one.
func _sparkle() -> void:
	var all: Array[Array] = []
	for l: DeepLot in work.lots.values():
		all.append_array(l.cut.glints)
	if _glint == null:
		_glint = MultiMeshInstance3D.new()
		_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glint.material_override = DeepLook.material("glint")
		_glint.multimesh = MultiMesh.new()
		_glint.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_glint.multimesh.use_colors = true
		_glint.multimesh.use_custom_data = true
		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2.ONE * GLINT
		_glint.multimesh.mesh = q
		add_child(_glint)
	var mm: MultiMesh = _glint.multimesh
	mm.instance_count = all.size()
	var cam: MapCam = MapCam.of(data)  # its own map's: built ahead, it is not the one looked through
	for i: int in all.size():
		var at: Vector3 = all[i][0]
		var ore: int = all[i][1]
		var a: int = all[i][2]
		var b: int = all[i][3]
		var near: float = INF
		for c: Vector2i in plan.lamps:
			near = minf(near, Vector2(at.x - c.x - 0.5, at.z - c.y - 1.5).length())
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, cam.yaw) * Basis(Vector3.RIGHT, -deg_to_rad(cam.tilt)), at))
		mm.set_instance_color(i, DeepThird.GLINT if plan.third and ore == Walls.ORE_THIRD else GLINTS[ore])
		mm.set_instance_custom_data(i, Color(DeepPlan.hash01(a, b), clampf(1.0 - near / GLINT_LIT, 0.0, 1.0), DeepPlan.hash01(a + 1, b)))


## The cracks of what is being mined, as the flat game has them (CaveView.cracks).
func _crack() -> void:
	for c: Vector2i in _crack_was.keys():
		if not cave.cracks.has(c):
			_crack_gone(c)
	for c: Vector2i in cave.cracks:
		var stage: int = Walls.crack_stage(Walls.hits_at(data, c), Walls.max_hits(data, c))
		if _crack_was.get(c, 0) == stage:
			continue
		_crack_gone(c)
		if stage < 1 or not plan.rock(c.x, c.y):
			continue
		var cut: DeepCut = DeepCut.new(plan, work.shape)
		DeepVeins.new(cut).crack(c.x, c.y, stage)
		_cracks[c] = _node(cut.cards.mesh(), _mats[&"cut"], false)
		_crack_was[c] = stage


func _crack_gone(c: Vector2i) -> void:
	if _cracks.has(c):
		_cracks[c].queue_free()
		_cracks.erase(c)
	_crack_was.erase(c)


# --- every frame -------------------------------------------------------------------------------------------------------------------------

func follow() -> void:
	_waiting.append_array(plan.changed())
	if work.step != DeepWork.Step.IDLE:
		if work.follow():
			_show_new()
			_building.clear()
			for c: Vector2i in _crack_was.keys():  # laid on another shape now
				_crack_gone(c)
	elif not _waiting.is_empty():
		work.begin(_waiting)
		if work.step != DeepWork.Step.IDLE:
			_building.assign(_waiting)
		_waiting.clear()
	if work.step == DeepWork.Step.IDLE or work.step == DeepWork.Step.AIR:  # else the shape is being changed
		_crack()


## Whether what was edited of the rock on tile `c` does not show yet (what somebody built is Walls3D's, and is right at once).
func still_stands(c: Vector2i) -> bool:
	return _building.has(c) or _waiting.has(c)


## The floor (px) behind the arch of the stairs, whose rock has its full height whatever lies north of it (and that rock); nothing: rock lies there.
func behind_arch() -> Rect2:
	return _behind


func _find_behind() -> void:
	var s: Rect2i = plan.stairs
	var area: Rect2i = Rect2i(s.position.x - 1, s.position.y - 2 - BEHIND, s.size.x + 2, BEHIND)
	if plan.turned:  # to the west of it too
		area = area.grow_individual(BEHIND, 0, 0, 2)
	_behind = Rect2()
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			if s.has_area() and not plan.rock(x, y):
				_behind = Rect2(area.position * Config.TILE, area.size * Config.TILE)


## The lights for this frame. `at`: what the camera looks at, `hero`: the player's feet (units), `folk`: everybody's feet (units), `things`: what lies behind
## the arch.
func shine(at: Vector3, hero: Vector3, folk: Array[Vector3], things: Array[Vector3], cheap: bool) -> void:
	lamps.follow(at, hero, _mats[&"paint"], cheap)
	var windows: PackedVector4Array = []
	var seen: Array[Vector3] = folk.duplicate()
	if seen.size() > WINDOWS:  # the nearest
		seen.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(hero) < b.distance_squared_to(hero))
	for p: Vector3 in seen + things:
		if windows.size() < WINDOWS:
			windows.append(Vector4(p.x, p.z, HALF * 2.0, DeepThings.H))
	var many: int = windows.size()
	windows.resize(WINDOWS)  # the rest is not read
	for k: StringName in [&"rock", &"things", &"cut", &"day", &"shaft", &"stands", &"stands_cut"] as Array[StringName]:
		if _mats.has(k):  # no stairs, no day
			_mats[k].set_shader_parameter(&"folk", windows)
			_mats[k].set_shader_parameter(&"many", many)


## IMPL: so many friends' torches in hand are lamps here, the nearest: each takes a real light's place (DeepLamps.REAL), and nine would leave the walls none.
const BEARERS: int = 3


## Of the players `all` those whose torch in hand burns here, seen from `from`.
static func bearers(all: Array[Player], from: Vector2) -> Array[Player]:
	var out: Array[Player] = all.filter(func(p: Player) -> bool: return p.torch_glow > 0.0)
	out.sort_custom(func(a: Player, b: Player) -> bool: return a.position.distance_squared_to(from) < b.position.distance_squared_to(from))
	return out.slice(0, BEARERS)


## What burns here besides the dungeon's own lamps: `torches`' and the entities' flat lights (Lighting, Cards3D.lights).
func burn(torches: Node, cards: Cards3D, ground: Ground3D, delta: float) -> void:
	lamps.begin()
	for n: Node in torches.get_children():
		var l: PointLight2D = n as PointLight2D
		if l == null or not l.visible or not View3D.is_on(l) or l.name.begins_with("WallTorchLight_") or l.name.begins_with("ArrivalLight"):
			continue
		lamps.also(l, ground.at(l.position + Vector2(0.0, View3D.LAMP_UP_PX), View3D.LAMP_UP_PX) + MapCam.now.turned(Vector3(0.0, 0.0, 0.5)))
	var his: PointLight2D = (cards.hero as Player).body_light
	lamps.own_on = View3D.is_on(his)
	lamps.own_wide = TorchLight.wider(his)
	var carried: Dictionary[PointLight2D, Cards3D.Card] = cards.lights()
	var friends: Array[Player] = []
	for l: PointLight2D in carried:
		var who: Player = carried[l].node as Player
		if who != null and who != cards.hero and l == who.body_light:
			friends.append(who)
	friends = bearers(friends, cards.hero.position)
	for l: PointLight2D in carried:
		var c: Cards3D.Card = carried[l]
		var p: Player = c.node as Player
		if p != null and l == p.body_light:  # no lamp here: DeepLamps.own, View3D.bears
			c.mesh.layers = View3D.CARRIER if p == cards.hero else 1
			if not friends.has(p):  # but a torch in a friend's hand is one
				continue
		if not View3D.is_on(l) or shrine_has(c.node):
			continue
		var at: Vector3 = ground.at(c.at if c.at != Vector2.INF else c.node.position)
		if c.node is BossView:
			lamps.of_boss(l, at, maxf((c.node as BossView).fire, 0.0))  # below 0: not drawn yet
		else:
			lamps.also(l, at + Vector3(0.0, maxf((c.node.global_position.y - l.global_position.y) * Ground3D.PX, View3D.LAMP_UP_PX * Ground3D.PX), 0.5), not c.node is Player)
	lamps.done(delta)


## The shrine's own fire is one of the dungeon's lamps.
static func shrine_has(n: Node2D) -> bool:
	return n.has_meta(&"shrine_rect")


# --- the flat game ------------------------------------------------------------------------------------------------------------------------

## Lays what the flat game draws on the ground besides the dungeon itself over the floor: `flat`'s pictures.
func lay(flat: Flat3D) -> void:
	var again: bool = _laid != null
	if not again:
		_laid = ShaderMaterial.new()
		_laid.shader = View3D.shader("res://view3d/town/laid.gdshader")
		_laid.render_priority = -1  # as the village's (Town3D)
		_laid.set_shader_parameter(&"nearer", NEARER)
	_laid.set_shader_parameter(&"flat_view", flat.under.get_texture())
	flat.lend_signs(_laid)
	if again:
		return
	_node(sheet_over(data.size), _laid, false)


## The sheet over a floor of `size` tiles, in pieces (PIECE). Its uv are world px.
static func sheet_over(size: Vector2i) -> ArrayMesh:
	var bag: DeepBag = DeepBag.new()
	for y: int in range(0, size.y, PIECE):
		for x: int in range(0, size.x, PIECE):
			var to: Vector2i = Vector2i(x + PIECE, y + PIECE).min(size)
			var p: PackedVector3Array = [Vector3(x, OVER, y), Vector3(to.x, OVER, y), Vector3(to.x, OVER, to.y), Vector3(x, OVER, to.y)]
			for i: int in [0, 1, 2, 0, 2, 3] as Array[int]:
				bag.corner(p[i], Vector3.UP, Vector2(p[i].x, p[i].z) * Config.TILE, Vector2.ZERO, Color.WHITE)
	return bag.mesh()


func follow_flat(flat: Flat3D) -> void:
	_laid.set_shader_parameter(&"flat_at", flat.corner)
	_laid.set_shader_parameter(&"flat_size", Vector2(flat.size))


func leave() -> void:
	work.leave()
	DeepWarn.tells = false


## Whether the picture has what node `n` of the entities shows: the wall lamps, the way out.
static func has_it(n: Node2D) -> bool:
	for s: Node in n.get_children():
		var one: Sprite2D = s as Sprite2D
		if one != null and one.texture != null and (one.texture == FixtureView.FABLE_WALL_TORCH or FixtureView.FABLE_EXITS.values().has(one.texture)):
			return true
	return false


## The mesh that stands for one of Cards3D's solids here (null: its own does), its foot in the middle of its tile or, the shrine's, of its rows.
func body(solid: StringName) -> ArrayMesh:
	var key: StringName = DeepThings.key_of(solid)
	if key == &"":
		return null
	if not _bodies.has(key) and plan.third and String(key).begins_with("pillar"):
		var bags: Array[DeepBag] = DeepHall.pillar(String(key).right(1).to_int())
		_bodies[key] = bags[1].mesh(bags[0].mesh())
		_bodies[key].surface_set_material(0, _mats[&"stands"])
		if not bags[1].is_empty():
			_bodies[key].surface_set_material(1, _mats[&"stands_cut"])
	if not _bodies.has(key):
		var lot: DeepLot = DeepLot.new(Vector2i.ZERO)
		lot.turned = plan.turned
		lot.put(key, Vector3.ZERO)
		_bodies[key] = lot.things.mesh()
		_bodies[key].surface_set_material(0, _mats[&"things"])
	return _bodies[key]


## Where that stands whose tile is `c`.
func body_at(solid: StringName, c: Vector2i) -> Vector3:
	return DeepThings.shrine_at(plan) if String(solid).begins_with("shrine") else DeepThings.pillar_at(c)


# --- where a flat px lies ----------------------------------------------------------------------------------------------------------------

## How high the rock stands over a place on the ground (units; 0: floor).
func high_at(p: Vector2) -> float:
	return plan.high_at(p)


func solid(g: Vector2) -> bool:
	var c: Vector2i = Vector2i((g / Config.TILE).floor())
	return plan.rock(c.x, c.y)


## A rock's face hangs over the tile below it in the flat game: there it lies on the wall behind that tile.
func surface(p: Vector2) -> Array[Vector3]:
	var t: Vector2 = p / Config.TILE
	var c: Vector2i = Vector2i(t.floor())
	if plan.rock(c.x, c.y):
		return [Vector3(t.x, high_at(t), t.y), Vector3.UP]
	if plan.kind(c.x, c.y) == DeepPlan.Kind.FOOT:
		return [Vector3(t.x, float(c.y + 1) - t.y, c.y), Vector3.BACK]
	return [Vector3(t.x, 0.0, t.y), Vector3.UP]


## The rock tile or the place on the floor that is seen there; on a wall's face the strip under it, where the flat game draws that face.
func hit(from: Vector3, dir: Vector3) -> Vector2:
	if dir.y >= -0.01:
		return Vector2.INF
	var top: float = DeepPlan.FIRST + (DeepPlan.MOST + DeepPlan.MORE) * DeepPlan.COURSE
	var p: Vector3 = from + dir * ((from.y - top) / -dir.y)
	var step: Vector3 = dir * (RAY / -dir.y)
	var last: Vector2 = Vector2(p.x, p.z)
	var of: Vector2i = Vector2i.MAX  # the tile these are of: it takes some ten steps over each
	var most: float = 0.0  # it is never higher, and this is soon asked
	var its: Vector4 = Vector4.INF
	while p.y > 0.0:
		var g: Vector2 = Vector2(p.x, p.z)
		var c: Vector2i = Vector2i(g.floor())
		if c != of:
			of = c
			var own: Vector2 = plan.high(c.x, c.y)
			most = maxf(own.x, own.y)
			its = Vector4.INF
		if p.y <= most and its == Vector4.INF:
			its = plan.tops(c.x, c.y)
		if p.y <= most and p.y <= DeepPlan.between(its, g - Vector2(c)):
			var was: Vector2i = Vector2i(last.floor())
			if was.y == c.y + 1 and plan.kind(was.x, was.y) == DeepPlan.Kind.FOOT:  # through the face
				return Vector2(g.x, was.y + clampf(1.0 - p.y, 0.05, 0.95)) * Config.TILE
			return g * Config.TILE
		last = g
		p += step
	return Vector2(p.x, p.z) * Config.TILE
