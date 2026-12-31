extends SceneTree
## What it costs to lay the pieces of nine over each other as they are drawn (TallParts), beside what they are now, a sheet for each class, and beside the same
## suits put into one picture each when they are put on. Nine run in rings; each has eight pieces: the seven there are pictures of, and for a cloak, of which
## there are none, the long coat once more. OUT/cost.txt, and the same on the console:
##   draws, objects   of the figures' board, a frame; cpu, gpu: what the renderer needs for it (ms); frame: the whole frame (ms). Only in a window
##   put              what the game's own code needs to lay nine anew (ms): a movement's next frame of each
##   read, bytes      a sheet's or a piece's picture and json, by itself; its size as the card holds it (4 bytes a dot)
##   put on           what it takes till one is seen in other pieces that have been read: laid over each other, or all their frames put into one picture first
## Those two are measured in turn, twice.
const FACES: Array[String] = ["paladin", "archer", "miner", "herbalist", "cleric"]
const ARMS: Array[StringName] = [&"straight", &"broad", &"curved", &"mace"]
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
const FRAMES: int = 300
var _out: String = OS.get_environment("OUT")
var _blind: bool = DisplayServer.get_name() == "headless"
var _main: Main
var _all: Array[Player] = []
var _said: PackedStringArray = []
var _ticks: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null or View3D.live == null and not _blind:
		await process_frame
	_main = current_scene
	if _blind:
		_main.add_child(View3D.new(_main))
	_reads()
	_cape()
	_main.camera.lead_on = false
	_main.player.teleport(Arena.spawn_feet(Vector2i(60, 74)))
	_all.append(_main.player)
	for i: int in Config.MAX_PLAYERS - 1:
		_all.append(_main.add_ally(Config.CLASSES[(i + 1) % Config.CLASSES.size()], false))
	for p: Player in _all:
		p.local_input = false
		p.inventory.slots[p.inventory.selected] = ItemStack.new(Combat.class_weapon(p.class_id()), 1, ItemDB.Grade.NONE)
	await _run(120)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await _measure("a sheet for each class")
	for i: int in _all.size():
		_all[i].character.first = [&"skin", StringName("face_" + FACES[i % 5]), StringName("hair_" + FACES[(i + i / 5) % 5]), &"trousers", &"mail", &"cape", &"helm", ARMS[i % 4]] as Array[StringName]
	await _run(60)
	var keys: Array[String] = []
	var laid: Array[TallSheet] = []
	var baked: Array[TallSheet] = []
	for p: Player in _all:
		keys.append(TallParts._suits.find_key(p.character.tall.sheet))
		TallParts._suits.erase(keys[-1])
		p.character.tall.take(TallSheet.of(p.class_id()))
	var from: int = Time.get_ticks_usec()
	for p: Player in _all:
		p.character.tall.wear()
		laid.append(p.character.tall.sheet)
	_say("put on, laid over each other: %.2f ms each" % ((Time.get_ticks_usec() - from) / 1000.0 / _all.size()))
	var bytes: int = 0
	var cells: int = 0
	var blend: float = 0.0
	var whole: float = 0.0
	for p: Player in _all:
		var t: int = Time.get_ticks_usec()
		var made: Array = _bake(p.character.tall.sheet)
		whole += (Time.get_ticks_usec() - t) / 1000.0
		blend += made[1]
		bytes += made[2]
		cells = made[3]
		baked.append(made[0])
	_say("put on, in one picture: %.1f ms each, %.1f of it the blending of %d frames (three movements); %d KB each" % [whole / _all.size(), blend / _all.size(), cells, bytes / _all.size() / 1024])
	for turn: int in 2:
		_wear(keys, laid)
		await _run(30)
		await _measure("eight pieces each, laid over each other")
		_wear(keys, baked)
		await _run(30)
		await _measure("the same suits, each in one picture")
	if not _blind and not _out.is_empty():
		FileAccess.open(_out + "/cost.txt", FileAccess.WRITE).store_string("\n".join(_said))
	quit()


func _wear(keys: Array[String], sheets: Array[TallSheet]) -> void:
	for i: int in _all.size():
		TallParts._suits[keys[i]] = sheets[i]
		_all[i].character.tall.wear()


## What each picture takes to be read, and how large it is.
func _reads() -> void:
	for kind: String in ["part_", ""]:
		var n: int = 0
		var bytes: int = 0
		var ms: float = 0.0
		var most: float = 0.0
		for f: String in DirAccess.get_files_at(TallSheet.DIR) if kind == "part_" else PackedStringArray(Array(Config.CLASSES).map(func(c: String) -> String: return c + ".json")):
			if not f.ends_with(".json") or kind == "part_" and not f.begins_with(kind):
				continue
			var file: String = TallSheet.DIR + f.get_basename()
			var t: int = Time.get_ticks_usec()
			var tex: Texture2D = ResourceLoader.load(file + ".png", "", ResourceLoader.CACHE_MODE_IGNORE)
			JSON.parse_string(FileAccess.get_file_as_string(file + ".json"))
			var took: float = (Time.get_ticks_usec() - t) / 1000.0
			ms += took
			most = maxf(most, took)
			bytes += int(tex.get_size().x * tex.get_size().y) * 4
			n += 1
		_say("read: %d %s, %.1f ms (the longest %.1f), %d KB" % [n, "pieces" if kind == "part_" else "classes' sheets", ms, most, bytes / 1024])


## A cloak there is no picture of: as much as a coat.
func _cape() -> void:
	var said: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TallSheet.DIR + "part_coat.json"))
	said["kind"] = "cloak"
	said["layers"] = ["cloak"]
	var anims: Dictionary = said["anims"]
	for m: String in anims:
		anims[m]["cells"] = {"cloak": anims[m]["cells"]["top"]}
	TallParts._pieces[&"cape"] = TallParts.made(load(TallSheet.DIR + "part_coat.png") as Texture2D, said, &"cape", TallParts._by())


func _run(ticks: int) -> void:
	for i: int in ticks:
		await physics_frame
		_step()


func _step() -> void:
	_ticks += 1
	for i: int in _all.size():
		var way: Vector2i = WAYS[(_ticks / 20 + i) % WAYS.size()]
		_all[i].vitals.hp = Config.PLAYER_HP_MAX
		_all[i].tick_controls(way, _all[i].sim_position + Vector2(way) * 60.0, true, false, false, 1.0 / 60.0)


func _measure(what: String) -> void:
	await _run(30)
	var seen: Array = _all.map(func(p: Player) -> int: return p.character.tall.parts.values().filter(func(s: Sprite2D) -> bool: return s.visible).size())
	_say("%s: layers to be seen of the nine %s, in %s" % [what, seen, _all.map(func(p: Player) -> StringName: return p.character.tall.seen_move())])
	if not _blind:
		var board: RID = View3D.live.cards.sheet.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(board, true)
		var sum: PackedFloat64Array = [0.0, 0.0, 0.0, 0.0]
		var t: int = Time.get_ticks_usec()
		var last: int = Engine.get_physics_frames()
		for i: int in FRAMES:
			await process_frame
			if Engine.get_physics_frames() != last:
				last = Engine.get_physics_frames()
				_step()
			sum[0] += RenderingServer.viewport_get_render_info(board, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			sum[1] += RenderingServer.viewport_get_render_info(board, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
			sum[2] += RenderingServer.viewport_get_measured_render_time_cpu(board)
			sum[3] += RenderingServer.viewport_get_measured_render_time_gpu(board)
		_say("  draws %.1f, objects %.1f, cpu %.3f ms, gpu %.3f ms, frame %.2f ms; the card holds %d MB of textures" % [sum[0] / FRAMES, sum[1] / FRAMES, sum[2] / FRAMES,
			sum[3] / FRAMES, (Time.get_ticks_usec() - t) / 1000.0 / FRAMES, int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)) >> 20])
	var from: int = Time.get_ticks_usec()
	for n: int in 1000:
		for p: Player in _all:
			var f: TallFigure = p.character.tall
			f.put(f.sheet.moves[TallSheet.RUN], n % 8, n / 8 % 8, p.character.wields, Vector2.ZERO)
	_say("  put %.4f ms for the nine" % ((Time.get_ticks_usec() - from) / 1000.0 / 1000.0))


## `suit`, what of it is put together, as one picture: [the sheet, ms of blending, bytes, frames].
func _bake(suit: TallSheet) -> Array:
	var t: int = Time.get_ticks_usec()
	var pics: Dictionary[TallSheet, Image] = {}
	var anims: Dictionary = {}
	var puts: Array[Array] = []
	var n: int = 0
	var wide: int = 1024
	var at: Vector2i = Vector2i.ZERO
	var high: int = 0
	for m: StringName in [TallSheet.IDLE, TallSheet.RUN, &"sword"] as Array[StringName]:
		var move: TallSheet.Move = suit.moves[m]
		var on: Array[StringName] = suit.layers.filter(func(l: StringName) -> bool: return move.src.has(l))
		var cells: Array = []
		for i: int in move.rows * move.frames:
			var box: Rect2i = Rect2i()
			for l: StringName in on:
				var src: Rect2 = move.src[l][i]
				if src.has_area():
					var to: Rect2i = Rect2i(Vector2i(move.at[l][i]), Vector2i(src.size))
					box = box.merge(to) if box.has_area() else to
			if at.x + box.size.x > wide:
				at = Vector2i(0, at.y + high)
				high = 0
			for l: StringName in on:
				var src: Rect2 = move.src[l][i]
				if src.has_area():
					puts.append([suit.owner(move, l), Rect2i(src), at + Vector2i(move.at[l][i]) - box.position])
			n += 1
			cells.append([float(at.x), float(at.y), float(box.size.x), float(box.size.y), float(box.position.x), float(box.position.y)])
			at.x += box.size.x + 1
			high = maxi(high, box.size.y + 1)
		var said: Dictionary = {"frames": float(move.frames), "cells": {"body": cells}}
		if move.ticks > 0:
			said["ticks"] = float(move.ticks)
		if move.way > 0.0:
			said["dots_per_cycle"] = move.way
		anims[String(m)] = said
	var out: Image = Image.create_empty(wide, at.y + high, false, Image.FORMAT_RGBA8)
	for put: Array in puts:
		var own: TallSheet = put[0]
		if not pics.has(own):
			pics[own] = own.texture.get_image()
			pics[own].convert(Image.FORMAT_RGBA8)
	var b: int = Time.get_ticks_usec()
	for put: Array in puts:
		var own: TallSheet = put[0]
		var src: Rect2i = put[1]
		var to: Vector2i = put[2]
		out.blend_rect(pics[own], src, to)
	var ms: float = (Time.get_ticks_usec() - b) / 1000.0
	if puts.size() > 0 and _said[-1].begins_with("put on, laid"):
		_say("  of one bake %.1f ms went to get the pieces' pictures back from the card" % ((b - t) / 1000.0))
	return [TallSheet.made(ImageTexture.create_from_image(out), {"foot": [suit.foot.x, suit.foot.y], "top": suit.top, "rows": 8.0, "layers": ["body"], "anims": anims}, "baked"),
		ms, out.get_width() * out.get_height() * 4, n]


func _say(what: String) -> void:
	_said.append(what)
	print("COST " + what)
