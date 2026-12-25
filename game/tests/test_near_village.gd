extends "res://tests/test_oak_village.gd"
## R106: the near village (Village.Kind.NEAR): all that test_oak_village.gd asks of the oak village, and that its houses stand round the square.

## PROVISIONAL (by eye): how far from the altar's middle a door may be: about the edge of the screen (cells).
const SEEN: Vector2 = Vector2(16.0, 10.0)


func _init() -> void:
	kind = Village.Kind.NEAR


func run() -> Array[String]:
	var l: Village.Layout = Village.layout(kind)
	var o: Vector2i = Village.origin_for(Config.MAP_SIZE, kind)
	check(l.size == Village.layout(Village.Kind.OAK).size and o == Village.origin_for(Config.MAP_SIZE, Village.Kind.OAK),
		"it has the oak village's place on the map (SolidArt.tree_key, the floor's rim)")
	for id: String in ["inn", "smithy", "mill", "chapel", "house_w", "house_e", "cottage"]:
		var off: Vector2 = (Vector2(l.places[id] - l.altar) - Vector2.ONE).abs()
		check(off.x <= SEEN.x and off.y <= SEEN.y, "%s stands by the square (%s cells off the altar)" % [id, off])
	check(Village.KIND_NAMES["near"] == kind and CliOptions.parse(PackedStringArray(["--village=near"])).village == kind
		and not CliOptions.parse(PackedStringArray(["--village=far"])).errors.is_empty(), "--village=near")
	return await super()
