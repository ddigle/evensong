extends Node2D
## 정면 마을 재현 장면 (화풍 시험, art/village-front). 게임 흐름과 무관한 개발용 장면이다.
## assets/concept/04-env/fable-draft/village_front_v01.png 를 타일(Wang 4벌) + 오린 소품 + 마을 사람으로 다시 쌓는다.
## 배치표 layout.json 은 scratchpad 의 compose.py 가 만든다(기록은 fable-draft/prompts.md).
##   godot --path game res://scenes/dev/village_front.tscn -- --screenshot=<png> --frames=10

const ART: String = "res://art/village_front/"
const TILE: int = 16
const SETS: Array[String] = ["dg", "cg", "cd", "wg"]
const DIRS: Array[String] = ["south", "east", "north", "west"]
const WALK_FPS: float = 8.0  # PROVISIONAL: 개발 장면 걷기 속도(프레임/초), 눈으로 맞춤
const WALK_SPEED: float = 16.0  # PROVISIONAL: 개발 장면 걷기 속도(px/초)
const PATROL: float = 24.0  # PROVISIONAL: 걷는 마을 사람이 왕복하는 거리(px)
const SCENE_SIZE: Vector2 = Vector2(458.0, 256.0)  # 기준 그림 크기. 화면(480x270)에서 이 밖은 검게 가린다

var _walkers: Array[Dictionary] = []


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ART + "layout.json"))
	if not parsed is Dictionary:
		push_error("village_front: layout.json missing")
		return
	var layout: Dictionary = parsed
	_build_ground(layout)
	_build_flat(layout)
	var world: Node2D = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	add_child(world)
	_build_props(layout, world)
	_build_villagers(layout, world)
	_mask_outside()


func _build_ground(layout: Dictionary) -> void:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	for i: int in SETS.size():
		var src: TileSetAtlasSource = TileSetAtlasSource.new()
		src.texture = load(ART + "tiles/%s.png" % SETS[i])
		src.texture_region_size = Vector2i(TILE, TILE)
		for y: int in 4:
			for x: int in 4:
				src.create_tile(Vector2i(x, y))
		ts.add_source(src, i)
	var layer: TileMapLayer = TileMapLayer.new()
	layer.name = "Ground"
	layer.tile_set = ts
	layer.position.x = _num(layout["ground_x"])
	var cells: Array = layout["cells"]
	for c: Variant in cells:
		var cell: Array = c
		var alt: int = TileSetAtlasSource.TRANSFORM_FLIP_H if int(_num(cell[5])) == 1 else 0
		layer.set_cell(Vector2i(int(_num(cell[0])), int(_num(cell[1]))), SETS.find(str(cell[2])), Vector2i(int(_num(cell[3])), int(_num(cell[4]))), alt)
	add_child(layer)


## 바닥에 붙는 것: 왼쪽 위 햇빛 데칼, 꽃·자갈 도장(한 장 아틀라스).
func _build_flat(layout: Dictionary) -> void:
	var glow_pos: Array = layout["glow"]
	var glow: Sprite2D = Sprite2D.new()
	glow.name = "Sunlight"
	glow.texture = load(ART + "glow.png")
	glow.centered = false
	glow.position = Vector2(_num(glow_pos[0]), _num(glow_pos[1]))
	add_child(glow)
	var atlas: Texture2D = load(ART + "decor.png")
	var decor: Node2D = Node2D.new()
	decor.name = "Decor"
	add_child(decor)
	var stamps: Array = layout["decor"]
	for s: Variant in stamps:
		var d: Array = s
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = atlas
		sp.centered = false
		sp.region_enabled = true
		sp.region_rect = Rect2(_num(d[2]), _num(d[3]), _num(d[4]), _num(d[5]))
		sp.position = Vector2(_num(d[0]), _num(d[1]))
		decor.add_child(sp)
	# 그늘: 검은 다각형을 반투명으로 (예배당 그림자, 나무 그늘, 돌담 틈)
	var shades: Array = layout.get("shade", [])
	for s: Variant in shades:
		var entry: Array = s
		var flat: Array = entry[0]
		var pts: PackedVector2Array = []
		for k: int in range(0, flat.size(), 2):
			pts.append(Vector2(_num(flat[k]), _num(flat[k + 1])))
		var poly: Polygon2D = Polygon2D.new()
		poly.name = "Shade"
		poly.polygon = pts
		poly.color = Color(0.0, 0.0, 0.0, _num(entry[1]))
		add_child(poly)


func _build_props(layout: Dictionary, world: Node2D) -> void:
	var sprites: Array = layout["sprites"]
	for s: Variant in sprites:
		var p: Dictionary = s
		var sp: Sprite2D = Sprite2D.new()
		sp.name = str(p["name"])
		sp.texture = load(ART + "props/%s.png" % p["name"])
		sp.centered = false
		var foot: float = _num(p["foot"])
		sp.offset = Vector2(0.0, -foot)  # 발밑을 원점에 두어 y 정렬이 발 기준이 되게
		sp.position = Vector2(_num(p["x"]), _num(p["y"]) + foot)
		world.add_child(sp)


func _build_villagers(layout: Dictionary, world: Node2D) -> void:
	var frames: SpriteFrames = SpriteFrames.new()
	for d: String in DIRS:
		frames.add_animation("idle_" + d)
		var still: Texture2D = load(ART + "villager/%s.png" % d)
		frames.add_frame("idle_" + d, still)
		frames.add_animation("walk_" + d)
		frames.set_animation_speed("walk_" + d, WALK_FPS)
		for f: int in 6:
			var step: Texture2D = load(ART + "villager/walk/%s/frame_%03d.png" % [d, f])
			frames.add_frame("walk_" + d, step)
	var list: Array = layout["villagers"]
	for i: int in list.size():
		var v: Dictionary = list[i]
		var a: AnimatedSprite2D = AnimatedSprite2D.new()
		a.name = "Villager%d" % i
		a.sprite_frames = frames
		a.centered = false
		var foot: float = _num(v["foot"])
		var top: float = _num(v["y"])
		a.offset = Vector2(0.0, top - foot)
		a.position = Vector2(_num(v["x"]), foot)
		a.play("idle_" + str(v["dir"]))
		world.add_child(a)
		if i % 2 == 1:  # 둘은 길을 따라 왕복한다
			_walkers.append({"node": a, "x0": a.position.x, "dir": 1.0})


## 기준 그림 밖(오른쪽 22px, 아래 14px)은 조각이 잘려 보이므로 가린다. stretch aspect가 expand라 넉넉히 덮는다.
func _mask_outside() -> void:
	var rects: Array[Rect2] = [Rect2(SCENE_SIZE.x, -2000.0, 4000.0, 6000.0), Rect2(-2000.0, SCENE_SIZE.y, 6000.0, 4000.0)]
	for r: Rect2 in rects:
		var c: ColorRect = ColorRect.new()
		c.color = Color.BLACK
		c.position = r.position
		c.size = r.size
		c.z_index = 100
		add_child(c)


func _process(delta: float) -> void:
	for w: Dictionary in _walkers:
		var a: AnimatedSprite2D = w["node"]
		var dir: float = w["dir"]
		var x0: float = w["x0"]
		a.position.x += dir * WALK_SPEED * delta
		if absf(a.position.x - x0) > PATROL:
			dir = -dir
			w["dir"] = dir
		var anim: String = "walk_east" if dir > 0.0 else "walk_west"
		if a.animation != anim:
			a.play(anim)


## JSON 숫자(Variant)를 float로.
static func _num(v: Variant) -> float:
	if v is float or v is int:
		var f: float = v
		return f
	return 0.0
