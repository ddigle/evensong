class_name HeldArt
extends RefCounted
## The pictures that are not in the public repository (● R124; docs/design/README.md): the river village, its bell tower, the wide dungeons, the title's picture
## and the new bodies. A game is whole without them (the old village, the small bodies), so nothing would say that a build was made without one: the first line of
## the log does (`line`), and --smoke reads each that is there.

const PLACES: Dictionary[String, String] = {"town": Config.RIVER_TOWN, "belfry": Tower3D.SCENE, "deep": DeepPieces.FOLDER + "pieces.json", "title": TitleBack.RIVER}


static func line() -> String:
	var words: PackedStringArray = []
	for what: String in PLACES:
		words.append("%s=%d" % [what, int(ResourceLoader.exists(PLACES[what]))])
	return "EVENSONG_ART %s tall=%d" % [" ".join(words), sheets().size()]


## The names of the sheets in art/tall/.
static func sheets() -> PackedStringArray:
	var names: PackedStringArray = []
	if DirAccess.dir_exists_absolute(TallSheet.DIR):
		for file: String in DirAccess.get_files_at(TallSheet.DIR):
			if file.ends_with(".json"):
				names.append(file.get_basename())
	return names


## Those of them that cannot be shown: no picture beside it, or not in the form TallSheet reads, or of a boss and without one of his attacks.
static func broken() -> PackedStringArray:
	var bad: PackedStringArray = []
	for who: String in sheets():
		var s: TallSheet = TallSheet.named(who)
		var boss: Variant = TallBoss.SHEETS.find_key(who)
		if s == null or boss != null and not TallBoss.tells(s, StringName(str(boss))):
			bad.append(who)
	return bad
