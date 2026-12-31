class_name NewMap
extends RefCounted
## docs/design/life-first.md "기본을 바꾸는 날" (○): what a game gets where nobody says. One word decides all of it, USUAL: the map of a new world and its look, the
## title's picture and the figure in the character maker, the seed of a game started without one, and the numbers that were measured on one map alone. Whether
## it is turned is the user's to say; till then it is false, and a game is as it ever was.
##
## A saved world keeps its own village (Village.kind_of), and with it its dungeons and its camera: the look of the new map is a new map's alone (MapCam.of).
##
## --map=<old|new> and --look=<old|ma> say it for one start, on either side of that day.

const USUAL: bool = false
## IMPL: what stands for USUAL in this process: the test runner turns it (--usual=new), and a test that is about one of the two.
static var usual: bool = USUAL

## The seed of a game started without one, on new maps. Its wide first dungeon has a chapel (QuietRooms: seeds 1, 10 and 23 have none), and the way to the
## heretics' altar does not lead through the leader's room (balance.md: 16, 17, 29, 46, 51, 56, 75, 83).
const SEED: int = 2

## The most blows the tomb's vow "살아 나온" (&"unburied") leaves on new maps, whose rooms are wide: by the pack in it (Config.TOMB_TURNS' index), then the class.
## What is not here goes as on the old maps (Config.VOW_CLASS, TOMB_VOW_BLOWS: a pack that is not in it has the first's). PROVISIONAL (balance.md; measured
## there).
const TOMB_BLOWS: Dictionary[int, Dictionary] = {}


## The village (Village.Kind) the flags `o` name for a new world (-1: they name none, and Village.new_kind stays: a tool of game/tools sets its own before
## Cli is ready).
static func named(o: CliOptions) -> int:
	if o.no_village:
		return Village.Kind.NONE
	if o.village >= 0:
		return o.village
	return Village.Kind.RIVER if o.map_new else Village.Kind.OAK if o.map_old else -1


## Whether a game started with `said` (the first that says something counts) looks at a new map with its ground turned (MapCam.asked).
static func turned(said: Array[CliOptions]) -> bool:
	for o: CliOptions in said:
		if not o.look.is_empty():
			return o.look == "ma"
	return usual


## Whether one of `class_id` is shown by his tall figure in the character maker of a title started with `o`: so he is seen in the world he would begin (Cards3D).
static func shows_tall(class_id: String, o: CliOptions) -> bool:
	return Village.new_kind == Village.Kind.RIVER and turned([o] as Array[CliOptions]) and TallSheet.of(class_id) != null


## The tomb's number for one of `class_id` with pack `pack` in it (0: it goes by the old maps').
static func tomb_blows(class_id: String, pack: int) -> int:
	var by: Dictionary = TOMB_BLOWS.get(pack, {}) if usual else {}
	return by.get(class_id, 0)


static func start_seed() -> int:
	return SEED if usual else Config.DEFAULT_SEED
