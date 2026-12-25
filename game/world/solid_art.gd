class_name SolidArt
extends RefCounted
## R93, R96: the solid models of the oak village and the surface: their keys and measures (layout.json "solids", made by
## assets/concept/04-env/oak-village/src/build.py). Their meshes are view3d/solids3d.gd's; nothing is drawn from here.

const TREES: int = 10
## R106: the solids only the near village has, or has turned another way, are near/... (build.py --near); the rest of its are the oak village's.
const NEAR: String = "near/"
## How much of a height shows on the screen's y (the camera's pitch), and the widest a top leaned to a side in the views a spec's box holds.
const B_MID: float = 0.92
const K_MAX: float = 0.2375
## PROVISIONAL (by eye): half a trunk's width (px; Spec.covers).
const TRUNK_PX: float = 7.0


class Spec:
	var key: StringName = &""
	## The key without its village (`NEAR`): what thing it is.
	var what: StringName = &""
	var size: Vector2i = Vector2i.ONE
	var foot: Vector2i = Vector2i.ZERO
	## The highest point (px of height, not of the screen).
	var top: float = 0.0

	## Whether a tree's crown or trunk covers point `p` (px from its foot, on the screen) of whoever stands behind it, near enough.
	func covers(p: Vector2) -> bool:
		var tall: float = minf(B_MID * top, foot.y)
		if absf(p.x) <= TRUNK_PX and p.y <= 0.0 and p.y >= -tall * 0.4:
			return true
		var r: Vector2 = Vector2(maxf(size.x / 2.0 - K_MAX * top * 0.6, 4.0), tall * 0.36)
		return ((p - Vector2(size.x / 2.0 - foot.x, -tall * 0.64)) / r).length_squared() <= 1.0


static var _specs: Dictionary[StringName, Spec] = {}


## Solid `key` (null: there is none).
static func spec(key: StringName) -> Spec:
	if _specs.is_empty():
		for kind: int in [Village.Kind.OAK, Village.Kind.NEAR]:
			var list: Dictionary = Village.layout(kind).solids
			for k: String in list:
				var d: Dictionary = list[k]
				var s: Spec = Spec.new()
				s.key = StringName(k)
				s.what = StringName(k.trim_prefix(NEAR))
				s.size = Vector2i(Village.num(d["w"]), Village.num(d["h"]))
				s.foot = Vector2i(Village.num(d["ox"]), Village.num(d["oy"]))
				s.top = Village.real(d.get("top", 0))
				_specs[s.key] = s
	return _specs.get(key, null)


static func has(key: StringName) -> bool:
	return spec(key) != null


## Which tree the one on tile `c` of a `map`-sized surface is, by tile, so it never changes and every machine draws the same. In a village's
## place as its ground.png was painted (build.py: the leaves lying under each are its own; the oak and the near village have the same place).
static func tree_key(c: Vector2i, map: Vector2i) -> StringName:
	var v: Vector2i = c - Village.origin_for(map, Village.Kind.OAK)
	if Rect2i(Vector2i.ZERO, Village.layout(Village.Kind.OAK).size).has_point(v):
		return _tree_keys[(v.x * 7 + v.y * 13) % TREES]
	return _tree_keys[mini(int(WangTable.hash01(c.x * 5 + 3, c.y * 7 + 1) * TREES), TREES - 1)]


static var _tree_keys: Array[StringName] = [&"tree_0", &"tree_1", &"tree_2", &"tree_3", &"tree_4", &"tree_5", &"tree_6", &"tree_7", &"tree_8", &"tree_9"]
