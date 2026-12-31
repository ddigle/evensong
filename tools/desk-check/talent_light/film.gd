extends SceneTree
## The talents' light (TalentLight, docs/design/gear-late.md "가"), in each of the two colours looked at: before his hand while the next blow bites (ready), as
## the blow goes with an ice weapon, whose own spark is pale blue (bite), the stars over those who cowered at a kill (cower), and the rim of a pool that dries
## under him (pool). Beside them what the foes have of their own: a priest's shield in every one of the first, and in the first dungeon the chapel's prayer
## (prayer) and the leader's warning (leader). For list.txt: a dark dungeon, a field by day, the chapel, the leader's room.
## Pictures: OUT/<dungeon2 | surface | dungeon>_<rose | violet>_<what>.png; and it prints where it is.
const COLOURS: Dictionary[String, Color] = {"rose": TalentLight.ROSE, "violet": TalentLight.VIOLET}

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _as: String = ""


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_main.hud.visible = false
	await _wait(30 if _blind else 260)
	_main.ensure_combat(_main.current_map)
	var p: Player = _main.player
	var a: Arena = _main.arenas[_main.current_map]
	p.gear_on = true
	if _main.current_map != Config.MAP_DUNGEON:
		p.teleport(_field(a, p.sim_position))
		await _wait(120)
	var way: Vector2 = _open(a.data, p.sim_position)
	p.test_aim = way * 60.0
	var where: String = {Config.MAP_SURFACE: "surface", Config.MAP_DUNGEON: "dungeon", Config.MAP_DUNGEON2: "dungeon2"}[_main.current_map]
	var leader: bool = a.boss != null and a.boss.test_attack != BossSim.Attack.NONE
	if where == "dungeon" and not leader:
		if a.chapel == null:
			print("TALENT_LIGHT no chapel here (seed %d)" % a.data.world_seed)
			quit()
			return
		p.teleport(a.chapel.gather_for_test(a))
		p.test_aim = a.chapel.priest.pos - p.sim_position
		await _wait(200)
	for colour: String in COLOURS:
		TalentLight.light = COLOURS[colour]
		_as = "%s_%s" % [where, colour]
		if where == "dungeon":
			await _beside(p, a, leader)
			continue
		await _fangs(p, a, way)
		await _leader(p, a, way)
		await _pool(p, a)
	quit()


## Ready to bite while the leader's warning lies on the ground, or while the chapel prays.
func _beside(p: Player, a: Arena, leader: bool) -> void:
	_hold(p, Talents.FANGS)
	await _wait(90 if leader else 6)
	if leader:
		p.test_aim = a.boss.sim.pos - p.sim_position
		a.boss.begin_attack(a.boss.test_attack, p, [p] as Array[Player])
	await _wait(6)
	_main.talents.slip()
	await _wait(12)
	await _shot("leader" if leader else "prayer", p.talent_light.hand if leader or a.chapel.fill() > 0.0 else -1)
	_main.talents.slipped = 0


## Ready to bite, and the bite.
func _fangs(p: Player, a: Arena, way: Vector2) -> void:
	_hold(p, Talents.FANGS)
	var h: HereticSim = _foe(a, p.sim_position + way * 20.0)
	var kept: HereticSim = _foe(a, p.sim_position + way * 30.0 + way.orthogonal() * 20.0)
	kept.shield = 99
	kept.shield_ticks = 600
	await _wait(6)
	_main.talents.slip()
	await _wait(12)
	await _shot("ready", p.talent_light.hand)
	await _swing()
	for i: int in 60:
		h.hp = maxi(h.hp, 40)
		await physics_frame
		if p.talent_light.flying >= 3:
			break
	await _shot("bite", p.talent_light.flying)
	await _done(a)


## One falls to him and two who see it cower.
func _leader(p: Player, a: Arena, way: Vector2) -> void:
	_hold(p, Talents.LEADER)
	var struck: HereticSim = _foe(a, p.sim_position + way * 18.0)
	struck.hp = 1
	var by: Array[HereticSim] = [_foe(a, p.sim_position + way * 34.0 + way.orthogonal() * 18.0), _foe(a, p.sim_position + way * 34.0 - way.orthogonal() * 18.0)]
	await _wait(4)
	await _swing()
	for i: int in 60:
		await physics_frame
		if by[0].cowed:
			break
	await _wait(14)
	await _shot("cower", by.filter(func(h: HereticSim) -> bool: return h.by_talent and h.stunned()).size())
	await _done(a)


func _pool(p: Player, a: Arena) -> void:
	var coat: ItemStack = ItemStack.new(&"armor_t2", 1, 0)
	coat.rune = Talents.WIDE
	p.inventory.wear(coat)
	a.add_pool(p.sim_position, 22.0, 600, 30, 0)
	await _wait(20)
	await _shot("pool", a.pools.filter(func(l: Arena.Fire) -> bool: return Talents.drying(l, p)).size())
	a.pools.clear()
	await _done(a)


func _hold(p: Player, rune: int) -> void:
	var blade: ItemStack = ItemStack.new(&"sword_t2_ice", 1, 0)
	blade.rune = rune
	p.inventory.slots[p.inventory.selected] = blade


func _swing() -> void:
	Input.action_press(&"use_item")
	await _wait(3)
	Input.action_release(&"use_item")


## Bare ground with room round it, out of the altar's light, where a pool may lie (Arena.add_pool): the nearest there is.
static func _field(a: Arena, from: Vector2) -> Vector2:
	for far: float in range(0, 800, 16):
		for i: int in 48:
			var at: Vector2 = from + Vector2.from_angle(TAU * i / 48.0) * far
			var free: bool = not a.in_light(at)
			for x: int in range(-4, 5):
				for y: int in range(-4, 5):
					free = free and Movement.can_stand(a.data, at + Vector2(x, y) * Config.TILE)
			if free:
				return at
	print("TALENT_LIGHT no field")
	return from


## One that does nothing of itself.
func _foe(a: Arena, at: Vector2) -> HereticSim:
	var h: HereticSim = a.spawn_heretic(at, HereticSim.KNIFE)
	h.cooldown = 100000
	return h


func _done(a: Arena) -> void:
	a.heretics.clear()
	await _wait(40)


func _wait(ticks: int) -> void:
	for i: int in ticks:
		_main.player.vitals.hp = Config.PLAYER_HP_MAX
		await physics_frame


func _shot(what: String, shows: int) -> void:
	print("TALENT_LIGHT %s_%s: %d" % [_as, what, shows])
	if _blind:
		return
	paused = true
	for i: int in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_out, _as, what])
	paused = false


## A way with open ground before him, from the side if there is one.
static func _open(d: WorldData, at: Vector2) -> Vector2:
	for deg: int in [0, 180, 90, 270] as Array[int]:
		var way: Vector2 = Vector2.from_angle(deg_to_rad(deg))
		if Combat.line_clear(d, Combat.body_point(at), Combat.body_point(at + way * 60.0)):
			return way
	print("TALENT_LIGHT no open way at %s" % at)
	return Vector2.RIGHT
