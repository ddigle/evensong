class_name SolidStage
extends RefCounted
## R93, R96: what of a map is a solid model (SolidArt), and what hangs on it (a chimney's smoke, a lamp's light, an altar's flames). One per map.
## The flat scene has a sprite without a picture for each: it says where the solid stands and whether it shows. view3d/solids3d.gd draws from this list.


class Seen:
	## Null: only a point that things hang on.
	var spec: SolidArt.Spec
	var sprite: Sprite2D
	var foot: Vector2 = Vector2.ZERO
	var hung: Array[Hung] = []
	## How far it is pushed to a side now (px; a chopped tree's shake).
	var push: float = 0.0

	## `node` keeps to the point `at` (x, y on the ground from the foot, z up; px).
	func hang(node: Node2D, at: Vector3) -> void:
		var h: Hung = Hung.new()
		h.node = node
		h.at = at
		hung.append(h)


class Hung:
	var node: Node2D
	var at: Vector3


## Goes up whenever something came or went.
var revision: int = 0
## What is being pushed (push), until the 3D view has put it back.
var pushed: Array[Seen] = []
## The bells that were just struck (strike), until the 3D view swings them.
var struck: Array[Seen] = []
var _seen: Array[Seen] = []


## Solid `key` with its foot on world px `foot`, `sort` px later in the y-sort. The caller puts its sprite into the tree; `parent_at`: where its
## parent lies.
func make(key: StringName, foot: Vector2, sort: float = 0.0, parent_at: Vector2 = Vector2.ZERO) -> Seen:
	return dress(Sprite2D.new(), key, foot, sort, parent_at)


## The same with sprite `sp`, which may have shown a picture.
func dress(sp: Sprite2D, key: StringName, foot: Vector2, sort: float = 0.0, parent_at: Vector2 = Vector2.ZERO) -> Seen:
	sp.texture = null
	sp.position = foot + Vector2(0.0, sort) - parent_at
	var e: Seen = make_point(foot)
	e.spec = SolidArt.spec(key)
	e.sprite = sp
	return e


## A point on the ground that lights or smoke hang on (nothing is drawn).
func make_point(foot: Vector2) -> Seen:
	var e: Seen = Seen.new()
	e.foot = foot
	revision += 1
	_seen.append(e)
	return e


## Everything of the list (not to be changed).
func all() -> Array[Seen]:
	return _seen


func drop(e: Seen) -> void:
	revision += 1
	_seen.erase(e)
	pushed.erase(e)
	struck.erase(e)


## Bell `e` is struck once: it swings, and comes to rest by itself.
func strike(e: Seen) -> void:
	if not struck.has(e):
		struck.append(e)


## Pushes `e` `px` to a side (0: back in its place).
func push(e: Seen, px: float) -> void:
	e.push = px
	if not pushed.has(e):
		pushed.append(e)
