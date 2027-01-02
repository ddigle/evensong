class_name LavaView
extends Node2D
## View only: the third dungeon's pools of lava (DungeonGen.lava_pools) on the flat picture of the ground. Through a camera of whole dots (MapCam.dotted) the
## 3D view lays them (Lava3D). Both in borrowed looks until the third dungeon has pictures of its own.

const RIM: Color = Color8(0xff, 0x9a, 0x3c)
const HOT: Color = Color8(0xd8, 0x4a, 0x14)
const DARK: Color = Color8(0x5a, 0x14, 0x0a)
const RIM_PX: float = 2.0

var pools: Array[Vector3] = []


func setup(data: WorldData) -> void:
	pools = DungeonGen.lava_pools(data)
	material = FixtureView.unshaded_material()
	queue_redraw()


func _process(_delta: float) -> void:
	visible = not MapCam.now.dotted


func _draw() -> void:
	for p: Vector3 in pools:
		draw_circle(Vector2(p.x, p.y), p.z, RIM)
		draw_circle(Vector2(p.x, p.y), p.z - RIM_PX, HOT)
		draw_circle(Vector2(p.x, p.y), p.z * 0.55, DARK)
