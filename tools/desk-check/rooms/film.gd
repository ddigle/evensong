extends SceneTree
## Films an ambush in a session (docs/design/foes.md, 발굴 2) on the host's screen and on a guest's at the same time. For list.txt, two lines that start
## together:
##   script|film.gd|--host=24659 --net-start=1 --class=paladin --test-no-creatures --weather=clear --bot=wait:99999
##   script|film2.gd|--join=127.0.0.1:24659 --class=archer --weather=clear --bot=wait:99999
## Both go down to the first dungeon's ambush room, the guest steps on its middle, and they stand there (whole again each tick) till the wave has come
## and fallen.
## Pictures, OUT/<host | client>_<sprung | beaten>_<ticks since it was told here>.png: the words on both screens, the same foes at the same places.
const AT: Dictionary[int, Array] = {NetProtocol.Note.AMBUSHED: [6, 150, 330, 480, 640], NetProtocol.Note.AMBUSH_BEATEN: [6]}
const NAMES: Dictionary[int, String] = {NetProtocol.Note.AMBUSHED: "sprung", NetProtocol.Note.AMBUSH_BEATEN: "beaten"}
var _out: String = ""
var _blind: bool = false
var _main: Main
var _who: String = "host"
var _told: Array[int] = []
var _kept: Dictionary[String, Image] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	_out = OS.get_environment("OUT")
	_blind = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "client"
	_main.net.told.connect(func(note: int, _cell: Vector2i, _n: int, _map: int) -> void: _told.append(note))
	while _main.net.slots().size() < 2 or _main.net.bots.bot == null:
		await physics_frame
	await _wait(120)
	if _who == "host":
		_go_down()
	await _film(NetProtocol.Note.AMBUSHED)
	if _who == "host":
		await _wait(60)  # the guest was told a little later
		_fell()
	await _film(NetProtocol.Note.AMBUSH_BEATEN)
	for name: String in _kept:
		_kept[name].save_png("%s/%s.png" % [_out, name])
	print("FILM %s done, told %s" % [_who, _told])
	await _wait(60)
	quit()


## The host beside the middle of the room, the guest on it.
func _go_down() -> void:
	var host: SessionHost = _main.net.host
	var a: Arena = host.arenas[Config.MAP_DUNGEON]
	a.elite_rest = 0
	var middle: Vector2i = a.ambush.places[0].floor.get_center()
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		host.move_to_map(m, Config.MAP_DUNGEON)
		m.player.teleport(Arena.spawn_feet(middle + (Vector2i(-2, 1) if m == _main.net.local else Vector2i.ZERO)))


func _film(note: int) -> void:
	for i: int in 1200:
		if not _told.has(note):
			await _turn()
	if not _told.has(note):
		print("FILM %s: never told %s" % [_who, NAMES[note]])
		return
	var age: int = 0
	for at: int in AT[note]:
		while age < at:
			age += 1
			await _turn()
		await _shot("%s_%s_%d" % [_who, NAMES[note], at])


func _fell() -> void:
	var a: Arena = _main.arena_here()
	for h: HereticSim in a.ambush.came:
		if h.alive():
			a.hit_heretic(h, 9999, _main.player.get_instance_id())


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await _turn()


func _turn() -> void:
	if _who == "host":
		for slot: int in _main.net.slots():
			_main.net.members[slot].player.vitals.hp = Config.PLAYER_HP_MAX
	await physics_frame


func _shot(name: String) -> void:
	var foes: Array[String] = []
	for h: HereticSim in _main.arena_here().heretics:
		foes.append("%d %s%s %s" % [h.id, h.kind, " elite" if h.elite else "", Aim.feet_cell(h.pos)])
	print("FILM %s: says %s, foes %s" % [name, _main.hud._note_texts, foes])
	if not _blind:
		await RenderingServer.frame_post_draw
		_kept[name] = root.get_texture().get_image()
