extends SceneTree
## Films the farmer's three seeds (FirstField) in a session, on the host's screen and on a guest's at the same time. For list.txt, two lines that start together
## (film2.gd is this one). The guest hands the farmer's request over and has the seeds; he sows two and the host the third; it is ripe and both are told; the
## host cuts two and the guest the last. Pictures: OUT/<host | guest>_<n>_<what>.png.
const NOON: int = 9000

var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless" or _out.is_empty()  # then only the course is run
var _main: Main
var _who: String = "host"
var _n: int = 0
var _plots: Array[Vector2i] = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	_who = "host" if _main.net.is_host() else "guest"
	while _main.net.slots().size() < 2 or _main.world_progress() == null or _main.net.bots.bot == null:
		await physics_frame
	await _wait(120)
	var d: WorldData = _main.world.data
	_plots = VillageFavour._garden(d).filter(func(c: Vector2i) -> bool: return Farming.field_at(d, c) == null)
	if _who == "host":
		_main.world_progress().day = FirstField.FROM_DAY
		_main.world_progress().revision += 1
		_main.day_clock.set_ticks(NOON)
		_main.net.host._phase_sent = -1
		_main.net.host.farm_of(Config.MAP_SURFACE).stage_ticks_base = 300
		var want: VillagerTalk.Request = VillagerTalk.request(FirstField.WHO, d.world_seed, FirstField.FROM_DAY, _main.world_progress().day_tier)
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			m.player.inventory.add(want.item if m != _main.net.local else Farming.SICKLE, want.count if m != _main.net.local else 1)
			m.inventory_dirty = true
		await _wait(60)
		_place(_farmer() + Vector2(0.0, 24.0))
	else:
		await _until(func() -> bool: return _main.player.position.distance_to(_farmer()) < 40.0)
		await _wait(40)
		_main.talk_to(FirstField.WHO)
		await _wait(90)
		_main.talk_to(FirstField.WHO)
	await _until(func() -> bool: return _at() == FirstField.At.GIVEN)
	await _wait(40)
	await _shot("given")
	await _wait(120)
	if _who == "host":
		_place(Villagers.feet(_plots[1] + Vector2i.DOWN))
		await _until(func() -> bool: return _crops() >= 2)
		_main.net.local.player.inventory.add(FirstField.SEED, 1)
		await _use(FirstField.SEED, _plots[2])
	else:
		await _until(func() -> bool: return _main.player.position.distance_to(Villagers.feet(_plots[1])) < 30.0)
		await _wait(40)
		await _shot("to_sow")
		await _use(FirstField.SEED, _plots[0])
		await _use(FirstField.SEED, _plots[1])
	await _until(func() -> bool: return _crops() >= 3)
	await _wait(50)
	await _shot("sown")
	await _until(func() -> bool: return _at() == FirstField.At.RIPE)
	await _wait(60)
	await _shot("ripe")
	await _wait(60)
	if _who == "host":
		await _use(Farming.SICKLE, _plots[2])
		await _use(Farming.SICKLE, _plots[1])
	else:
		await _until(func() -> bool: return FirstField.plots(d).z == 1)
		await _use(Farming.SICKLE, _plots[0])
	await _until(func() -> bool: return _at() == FirstField.At.OVER)
	await _until(func() -> bool: return Array(_main.hud._note_texts).any(func(t: String) -> bool: return t.begins_with("첫 수확")))  # after the note before it
	await _wait(20)
	await _shot("cut")
	if _who == "host":
		_place(_farmer() + Vector2(0.0, 24.0))
	await _until(func() -> bool: return _main.folk.views.any(func(v: VillagerView) -> bool: return v.bubble.talking() and v.bubble.words == NamesKo.FIELD_PRAISE))
	await _wait(20)
	await _shot("praised")
	print("FILM %s done bad=%d" % [_who, _main.net.bad_messages])
	await _wait(180)
	quit()


func _at() -> FirstField.At:
	return FirstField.at(_main.world_progress())


## Crops in the garden, ripe or not.
func _crops() -> int:
	return FirstField.plots(_main.world.data).y + FirstField.plots(_main.world.data).z


func _farmer() -> Vector2:
	for v: VillagerView in _main.folk.views:
		if v.id == FirstField.WHO:
			return v.position
	return Vector2.INF


## Both beside each other round `at`, on the host.
func _place(at: Vector2) -> void:
	for slot: int in _main.net.slots():
		var m: NetMember = _main.net.members[slot]
		m.player.teleport(at + Vector2(-10.0 if m == _main.net.local else 10.0, 0.0))


## To the tile below `c`, `item` in hand, and a click on it, as the player here does it.
func _use(item: StringName, c: Vector2i) -> void:
	var inv: Inventory = _main.player.inventory
	for i: int in inv.hotbar_size:
		if inv.stack_at(i) != null and inv.stack_at(i).id == item:
			_main.net.bots.bot.parse("walkto:%d,%d;select:%d;aimat:%d,%d;wait:10;use:2;wait:99999" % [c.x, c.y + 1, i + 1, c.x, c.y])
			break
	await _wait(130)
	print("FILM %s used %s on %s: crops=%d refused=%s" % [_who, item, c, _crops(), _main.net.local.ops_refused])


func _shot(what: String) -> void:
	_n += 1
	print("FILM %s_%d_%s: at=%s garden=%s row=%s notes=%s says=%s" % [_who, _n, what, FirstField.At.keys()[_at()], FirstField.plots(_main.world.data), _main._field_row, _main.hud._note_texts,
		_main.folk.views.filter(func(v: VillagerView) -> bool: return v.bubble.talking()).map(func(v: VillagerView) -> String: return v.bubble.words)])
	if _blind:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [_out, _who, _n, what])


func _wait(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame


func _until(there: Callable) -> void:
	for i: int in 1500:
		if there.call():
			return
		await physics_frame
	print("FILM %s waited in vain after %d" % [_who, _n])
