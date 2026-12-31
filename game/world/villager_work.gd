class_name VillagerWork
extends RefCounted
## docs/design/art.md "주민과 상인을 새 도트로 바꿀 때" (○): at which of its day's stops each villager is at its work, and which way it looks there: the farmer
## rakes, the innkeeper sweeps before the inn, the smith hones a blade before his forge, the miller ties up a sack in his arms (what they do needs only what they hold:
## a thing on the ground would come and go with them). Village.layout puts it into the layout's
## entries as it reads them (fit), so whoever plans a day from them has the same one; the layouts' own files stay as they are made.
##
## It is seen only of who has a picture of it (seen): who has none stands and looks about there, and turns to who stands by him, as anywhere else. Who is at it
## goes on with it whoever stands by, till he is spoken to or says hello (VillagerFolk).

## PROVISIONAL (○, by the villages' maps): by the village's kind and the villager: the village cell, a stop of its day (x, y), and the way it looks (map). East or
## south alone: those are to the lower right and the lower left with the ground turned, where the one picture there is of it, and that mirrored, show its face.
## Another village has none: such figures stand in a new map's look alone (MapCam).
const AT: Dictionary[int, Dictionary] = {
	Village.Kind.RIVER: {
		&"farmer": Vector3i(9, 26, RigData.Dir.EAST),
		&"innkeeper": Vector3i(40, 24, RigData.Dir.EAST),
		&"smith": Vector3i(52, 21, RigData.Dir.EAST),
		&"miller": Vector3i(17, 14, RigData.Dir.EAST),
	},
}


## What a villager, or the pilgrim, is seen to do where it stands (Villagers.Spot.does): the movement of its sheet (TallSheet).
const WORK: StringName = &"work"
const PRAY: StringName = &"pray"


## Whether villager `v` has a picture of its work to show, in the look there is now.
static func seen(v: VillagerView) -> bool:
	var sheet: TallSheet = TallView.sheet_of(v) if MapCam.now.dotted else null
	return sheet != null and sheet.moves.has(WORK)


## Puts the work of village `kind` into its layout's `entries`: "work", its cell and its facing.
static func fit(kind: int, entries: Array) -> void:
	var all: Dictionary = AT.get(kind, {})
	for e: Variant in entries:
		var entry: Dictionary = e
		var id: StringName = StringName(str(entry.get("id", "")))
		if not all.has(id):
			continue
		var work: Vector3i = all[id]
		var at: Vector2i = Vector2i(work.x, work.y)
		var ways: Array = entry["day"]
		if ways.any(func(way: Array) -> bool: return Villagers._cell(way[-1]) == at):
			entry["work"] = work
		else:
			push_error("VillagerWork: %s has no stop at %s" % [id, at])
