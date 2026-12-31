extends SceneTree
## Films the elites' marks (Talents) in a session, on the host's screen and on a client's at the same time, in the second dungeon: a crossbow's bolt and a root's
## spit fly at the host, whose hat slows them near him, and on the client's screen they have to be slow and lit there too; the client's own hat tells him of the
## elites out of his picture. For list.txt, two lines that start together:
##   script|film.gd|--host=24692 --net-start=1 --map=new --class=paladin --test-no-spawns --test-no-creatures --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24692 --class=archer --bot=wait:99999
## Pictures: OUT/<host | client>_talents_<bolt | spit>_<slow | free>.png; and each prints where it saw it.
const FAR: float = 100.0
const NEAR: float = 34.0
## Round after round, till both have had theirs.
const ROUNDS: int = 6
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _who: String = "host"


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	while _main.net.slots().size() < 2:
		await physics_frame
	await _wait(120)
	if _who == "host":
		await _host()
	else:
		await _client()
	quit()


func _host() -> void:
	var h: SessionHost = _main.net.host
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		var hat: ItemStack = ItemStack.new(&"hat_t2", 1, 0)
		hat.rune = Talents.SPITS if m.player == _main.player else Talents.HIDDEN
		m.player.inventory.wear(hat)
		m.inventory_dirty = true
		h.move_to_map(m, Config.MAP_DUNGEON2)
	await _wait(120)
	var a: Arena = h.arenas[Config.MAP_DUNGEON2]
	var me: Player = _main.player
	var there: Vector2i = Aim.feet_cell(me.sim_position)
	for slot: int in _main.net.slots():
		var o: Player = _main.net.members[slot].player
		if o != me:
			o.teleport(me.sim_position + Vector2(0, 28) if Movement.can_stand(a.data, me.sim_position + Vector2(0, 28)) else me.sim_position + Vector2(24, 0))
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT] as Array[Vector2i]:
		var at: Vector2i = _floor(a.data, there, 17, 22, side)
		if at != Vector2i.MAX:
			a.stun_heretic(a.spawn_heretic(Vector2(at * Config.TILE) + Vector2(8, 8), HereticSim.HOUND, true), 100000)
	await _wait(120)
	for round_: int in ROUNDS:
		for kind: StringName in [HereticSim.CROSSBOW, HereticSim.ROOT] as Array[StringName]:
			var way: Vector2 = _open(a.data, me.sim_position)
			var from: HereticSim = HereticSim.new()
			from.kind = kind
			from.pos = me.sim_position - way * FAR
			var b: BossFight.Bolt = a._bolt_of(from, way)
			b.born = a.now + 1
			var bolt: bool = kind == HereticSim.CROSSBOW
			(a.bolts if bolt else a.spits).append(b)
			a.shot_events.append(NetProtocol.foe_bolt_of(b, NetProtocol.FoeShot.BOLT if bolt else NetProtocol.FoeShot.SPIT))
			me.vitals.hp = Config.PLAYER_HP_MAX
			while not b.done:
				await _see(a, me.sim_position)
			await _wait(40)
	await _wait(240)


func _client() -> void:
	while _main.current_map != Config.MAP_DUNGEON2:
		await physics_frame
	var told: int = 0
	for i: int in 3000:
		var a: Arena = _main.arena_here()
		if a == null or not _main.net.active:
			break
		told = maxi(told, _main.hud.shot_marks.elites.size())
		var host: Player = null
		for slot: int in _main.net.slots():
			var o: Player = _main.net.members[slot].player if _main.net.members.has(slot) else null
			host = o if o != null and o != _main.player else host
		if host != null:
			await _see(a, host.sim_position)
		else:
			await physics_frame
		if _had.size() == 4:
			break
	print("TALENTS client: told of %d elites" % told)
	await _wait(60)


var _had: Dictionary[String, bool] = {}


## One frame on; the first bolt or spit that is far off yet, and the first that is slow near him who stands at `at`, get their pictures.
func _see(a: Arena, at: Vector2) -> void:
	await physics_frame
	for b: BossFight.Bolt in a.bolts + a.spits:
		var off: float = b.pos.distance_to(at)
		var name: String = "%s_talents_%s_%s" % [_who, "spit" if b in a.spits else "bolt", "slow" if b.dragged else "free"]
		if _had.has(name) or off > (NEAR if b.dragged else FAR - 30.0):
			continue
		_had[name] = true
		print("TALENTS %s: %.0f px off" % [name, off])
		if not _blind:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
		return


func _wait(n: int) -> void:
	for i: int in n:
		await physics_frame


## A way over open floor to him, from the side if there is one.
static func _open(d: WorldData, at: Vector2) -> Vector2:
	for deg: int in [180, 0, 90, 270, 135, 45, 225, 315] as Array[int]:
		var way: Vector2 = Vector2.from_angle(deg_to_rad(deg))
		if Combat.line_clear(d, Combat.body_point(at), Combat.body_point(at - way * FAR)):
			return way
	print("TALENTS no open way to %s" % at)
	return Vector2.LEFT


## A tile of floor `from` to `to` tiles off `me`, on side `side` of him (Vector2i.MAX: none).
static func _floor(d: WorldData, me: Vector2i, from: int, to: int, side: Vector2i) -> Vector2i:
	for far: int in range(from, to + 1):
		for aside: int in range(far + 1):
			for s: int in [1, -1] as Array[int]:
				var c: Vector2i = me + side * far + Vector2i(side.y, side.x) * aside * s
				if d.in_bounds(c) and Vector2(c - me).length() <= to and Movement.can_stand(d, Vector2(c * Config.TILE) + Vector2(8, 8)):
					return c
	return Vector2i.MAX
