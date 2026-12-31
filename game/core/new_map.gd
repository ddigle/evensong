class_name NewMap
extends RefCounted
## docs/design/life-first.md "기본을 바꾸는 날" (○): what a game gets where nobody says. One word decides all of it, Config.NEW_MAPS_USUAL: the map of a new world and its look, the
## title's picture and the figure in the character maker, and the seed of a game started without one. Whether it is turned is the user's to say; till then
## it is false, and a game is as it ever was.
##
## A saved world keeps its own village (Village.kind_of), and with it its dungeons and its camera: the look of the new map is a new map's alone (MapCam.of).
## What was measured in dungeons of one size goes by the dungeons, not by this (Vow.wide).
##
## --map=<old|new> and --look=<old|ma> say it for one start, on either side of that day.

## IMPL: what stands for that word in this process: the test runner turns it (--usual=new), and a test that is about one of the two.
static var usual: bool = Config.NEW_MAPS_USUAL

## The seed of a game started without one, on new maps. Its wide first dungeon has a chapel (QuietRooms: seeds 1, 10 and 23 have none), and the way to the
## heretics' altar does not lead through the leader's room (balance.md: 16, 17, 29, 46, 51, 56, 75, 83).
const SEED: int = 2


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


static func start_seed() -> int:
	return SEED if usual else Config.DEFAULT_SEED
