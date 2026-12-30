extends "res://tests/base_test.gd"
## A crystal beside a placed lamp (CrystalLight, FixtureView): which lamps take a colour and which crystal gives it, through the world's edits (put
## down, picked up, a lamp put beside one that lies there, a lamp taken away, a death bag over it), a world opened with one, and that nothing but the
## colour changes. The 3D view's own lamp: test_view3d.

const LAMP: Vector2i = Vector2i(10, 10)
const FIRE: StringName = &"crystal_fire"
const ICE: StringName = &"crystal_ice"
const EARTH: StringName = &"crystal_earth"

var _world: GameWorld
var _pane: Texture2D  # a lantern's own


func run() -> Array[String]:
	_check_rule()
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	add_node(_world)
	await await_frames(1)
	_check_edits()
	_check_time()
	_check_opened()
	return failures


static func _field() -> WorldData:
	return WorldData.new(Vector2i(24, 24))


static func _drop(id: int, item: StringName, c: Vector2i) -> WorldData.Drop:
	return WorldData.Drop.new(id, item, 1, 0, c * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2))


func _by(d: WorldData) -> int:
	var found: WorldData.Drop = CrystalLight.of_lamp(d, LAMP)
	return 0 if found == null else found.id


func _check_rule() -> void:
	var d: WorldData = _field()
	d.drops[1] = _drop(1, FIRE, LAMP + Vector2i(1, 1))
	check_eq(_by(d), 0, "no lamp: nothing to colour")
	var takes: Dictionary[int, bool] = {WorldData.PLACEABLE_LANTERN: true, WorldData.PLACEABLE_TORCH: true, WorldData.PLACEABLE_WALL_TORCH: false,
		WorldData.PLACEABLE_SHRINE: false, WorldData.PLACEABLE_WORKBENCH: false}
	for what: int in takes:
		d.set_value(WorldData.Layer.PLACEABLE, LAMP, what)
		check_eq(_by(d) == 1, takes[what], "placeable %d takes a colour" % what)
		check_eq(CrystalLight.by_lamp(d, d.drops[1]), takes[what], "and the crystal lies by a lamp there")
	d.set_value(WorldData.Layer.PLACEABLE, LAMP, WorldData.PLACEABLE_LANTERN)
	d.drops[2] = _drop(2, ICE, LAMP + Vector2i(0, -1))
	check_eq(_by(d), 2, "beside before cornerwise")
	d.drops[3] = _drop(3, EARTH, LAMP + Vector2i(-1, 0))
	check_eq(_by(d), 3, "as near: the last one put down")
	d.drops[4] = _drop(4, &"stone_a", LAMP + Vector2i(1, 0))
	d.drops[5] = _drop(5, FIRE, LAMP + Vector2i(2, 0))
	check(_by(d) == 3 and not CrystalLight.by_lamp(d, d.drops[4]) and not CrystalLight.by_lamp(d, d.drops[5]), "no stone, and none two tiles away")
	d.set_value(WorldData.Layer.PLACEABLE, LAMP + Vector2i(-1, 0), WorldData.PLACEABLE_BAG)
	check(_by(d) == 2 and not CrystalLight.by_lamp(d, d.drops[3]), "none that is in a bag")
	for item: StringName in Element.CRYSTALS:
		check(CrystalLight.COLOURS.has(item) and CrystalLight.FIELD.has(item) and CrystalLight.CORES.has(item), "%s has its colours" % item)
		d.map_id = Config.MAP_SURFACE
		check_eq(CrystalLight.light(d, item), CrystalLight.FIELD[item], "above ground its own")
		d.map_id = Config.MAP_DUNGEON
		check_eq(CrystalLight.light(d, item), CrystalLight.COLOURS[item], "and in a dungeon")
	check_eq(CrystalLight.COLOURS.size(), Element.CRYSTALS.size(), "and nothing else has")


func _put(c: Vector2i, what: int) -> void:
	_world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, what))


func _lay(id: int, item: StringName, c: Vector2i) -> void:
	_world.apply_edit(EditLog.WorldEdit.drop_put(_drop(id, item, c)))


## The colour the lamp has once it has changed, "" for the lamps' own.
func _shows() -> StringName:
	_world.fixtures._step_tints(CrystalLight.SEC)
	var l: PointLight2D = _world.fixtures.light_nodes[LAMP]
	var own: bool = l.color.is_equal_approx(Config.TORCH_LIGHT_COLOR)
	check_eq(HearthLight.own_share(l), 0.0 if own else 1.0, "the 3D view keeps the colour if it is a crystal's")
	var flame: Sprite2D = _world.fixtures.nodes[LAMP].get_node_or_null(^"Flame") as Sprite2D
	if flame != null:
		check_eq(flame.texture == FixtureView.FLAME, own, "and the flame burns in it")
	var pane: Sprite2D = _world.fixtures.nodes[LAMP].get_node_or_null(^"Glow") as Sprite2D
	if pane != null:
		check_eq(pane.texture == _pane, own, "and the lantern's pane")
	for item: StringName in CrystalLight.FIELD:
		if l.color.is_equal_approx(CrystalLight.light(_world.data, item)):
			return item
	return &"" if own else &"none of them"


func _check_edits() -> void:
	_world.load_data(_field())
	_put(LAMP, WorldData.PLACEABLE_TORCH)
	check_eq(_shows(), &"", "a torch by itself")
	var l: PointLight2D = _world.fixtures.light_nodes[LAMP]
	var was: Array = [l.energy, l.texture, l.texture_scale, _world.lighting.torches.get_child_count()]
	_lay(1, FIRE, LAMP + Vector2i(1, 1))
	check(l.color.is_equal_approx(Config.TORCH_LIGHT_COLOR), "it does not jump to the colour")
	check_eq(_shows(), FIRE, "a crystal beside it")
	check_eq([l.energy, l.texture, l.texture_scale, _world.lighting.torches.get_child_count()], was, "as strong and as wide, and no light more")
	_lay(2, ICE, LAMP + Vector2i(0, 1))
	check_eq(_shows(), ICE, "a nearer one")
	_world.apply_edit(EditLog.WorldEdit.drop_remove(2))
	check_eq(_shows(), FIRE, "picked up: the other one's")
	_put(LAMP + Vector2i(1, 1), WorldData.PLACEABLE_BAG)
	check_eq(_shows(), &"", "a bag over it")
	_put(LAMP + Vector2i(1, 1), WorldData.PLACEABLE_NONE)
	check_eq(_shows(), FIRE, "the bag gone")
	_put(LAMP, WorldData.PLACEABLE_NONE)
	check(_world.fixtures.tinted.is_empty() and _world.fixtures._tinting.is_empty(), "the torch taken away: nothing is kept of it")
	_put(LAMP, WorldData.PLACEABLE_TORCH)
	check_eq(_shows(), FIRE, "a torch put down beside a crystal")
	_world.apply_edit(EditLog.WorldEdit.drop_remove(1))
	check_eq(_shows(), &"", "the last one picked up")
	check(_world.fixtures.tinted.is_empty(), "and none is remembered")
	_put(LAMP, WorldData.PLACEABLE_LANTERN)
	_pane = (_world.fixtures.nodes[LAMP].get_node(^"Glow") as Sprite2D).texture
	_lay(3, EARTH, LAMP + Vector2i(1, 0))
	check_eq(_shows(), EARTH, "a lantern too")


## By itself, frame by frame; at once where nobody sees it; and a lamp put in the place of one that still turns begins as its own.
func _check_time() -> void:
	_world.load_data(_field())
	_put(LAMP, WorldData.PLACEABLE_TORCH)
	var half: float = CrystalLight.SEC / 2.0
	_lay(1, ICE, LAMP + Vector2i(1, 0))
	_world.fixtures._process(half)
	var l: PointLight2D = _world.fixtures.light_nodes[LAMP]
	var want: Color = CrystalLight.light(_world.data, ICE)
	check(not l.color.is_equal_approx(want) and not l.color.is_equal_approx(Config.TORCH_LIGHT_COLOR), "half way after half the time")
	_world.fixtures._process(half)
	check(l.color.is_equal_approx(want), "and there after all of it")
	_world.apply_edit(EditLog.WorldEdit.drop_remove(1))
	_world.hide()
	_world.fixtures._process(0.01)
	check(l.color.is_equal_approx(Config.TORCH_LIGHT_COLOR), "at once on a map that is not shown")
	_world.show()
	_lay(1, ICE, LAMP + Vector2i(1, 0))
	_world.fixtures._process(CrystalLight.SEC)
	_world.apply_edit(EditLog.WorldEdit.drop_remove(1))
	_put(LAMP, WorldData.PLACEABLE_LANTERN)
	_world.fixtures._process(0.01)
	check(_world.fixtures.light_nodes[LAMP].color.is_equal_approx(Config.TORCH_LIGHT_COLOR), "another lamp in its place has nothing of it")


func _check_opened() -> void:
	var d: WorldData = _field()
	d.set_value(WorldData.Layer.PLACEABLE, LAMP, WorldData.PLACEABLE_TORCH)
	d.drops[7] = _drop(7, EARTH, LAMP + Vector2i(-1, 1))
	_world.load_data(d)
	check(_world.fixtures.light_nodes[LAMP].color.is_equal_approx(CrystalLight.light(d, EARTH)), "a world opens with its lamps coloured")
	_world.load_data(_field())
	check(_world.fixtures.tinted.is_empty(), "and the next one without")
