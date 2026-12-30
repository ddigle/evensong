class_name SaveStore
extends RefCounted
## M13a (● game-concept §12 R54 "저장"): the files of the saved worlds and characters on this device, under one root folder:
##   <root>/worlds/<name>.evw         a world (core/world_save.gd), the host's (offline = hosting alone)
##   <root>/characters/<name>.json    a character (core/character_save.gd), each player's own, several per device
## next to each: <file>.bak (the save before the last one) and, only while a save is being written or after a crash in the middle
## of one, <file>.tmp; and then also <root>/<files>.saving (the note, below; a long file's name is its md5 there, _note_part).
##
## The root has no default here (a test cannot fall through to the human's folder): Main gives `--save-dir=<dir>` or
## Config.SAVE_DIR_DEFAULT ("user://saves": with the project's custom user dir, %APPDATA%\Evensong\saves on Windows, README "M13a").
##
## Names (IMPL): what the human types after --world= / --character=, lowercased; 1..Config.SAVE_NAME_MAX of a-z 0-9 _ - and (R83, the human
## picked the 12-11 report's start-10) the Hangul syllables 가..힣, starting with a letter, a syllable or a digit, never a Windows device name
## (con, nul, com1 ...). A name holds no folder, no dot and no character a file system treats differently; its file is named by file_stem: the
## name itself when it is plain ASCII, else "~" and its UTF-8 bytes in hex (a Mac's file system would store Hangul decomposed, and an
## ASCII name never starts with "~"). Case-insensitive because Windows' file names are.
##
## Writing one file: the whole file goes to <file>.tmp first (stage: written, closed, read back and compared byte for byte); then the
## file there becomes <file>.bak (the old backup removed first) and <file>.tmp becomes <file> (place). Every moment between leaves a file
## that loads: before the rename the old file is whole; between the two renames <file> is missing and <file>.tmp is whole (candidates(): the
## order the loaders try them in). A file that did not load (Main loaded the backup) is not rotated into the
## backup (`rotate` false): the good backup stays and the broken one is kept as <file>.broken. A whole file that only this build cannot read
## (a newer build wrote it), or one that cannot be opened now, is not broken: the loaders stop at it (load_from's `stands`).
##
## Writing a world and its player's character (write_together): things move between the two (a chest, the pockets), so they are ONE save, or
## what was put into a chest since would be in neither file, or in both. Both are staged, then the note <root>/<files>.saving says so (each
## file's md5; written as .tmp and renamed: that one rename is the moment the save counts), then both are placed and the note goes. Cut off
## before the note, the old pair stands (a .tmp beside its file is not read). Cut off after it, or a file held by another program: finish()
## places the rest, before the next save and before anything the note names is opened or deleted, also when only one of the two is (the
## character goes to another world, or to a friend's). It places only what the note's md5s name: if another build wrote either file since,
## the note is void and nothing moves.

const WORLDS_DIR: String = "worlds"
const CHARACTERS_DIR: String = "characters"
const WORLD_EXT: String = ".evw"
const CHARACTER_EXT: String = ".json"
const TMP_EXT: String = ".tmp"
const BAK_EXT: String = ".bak"
## A file that did not load, set aside (set_aside): <file>.broken, and M13 review: a cut-off first write, <file>.tmp.broken.
const BROKEN_EXT: String = ".broken"
## Windows device names (with or without an extension they name a device, not a file).
const RESERVED: PackedStringArray = ["con", "prn", "aux", "nul", "com1", "com2", "com3", "com4", "com5", "com6", "com7", "com8",
	"com9", "lpt1", "lpt2", "lpt3", "lpt4", "lpt5", "lpt6", "lpt7", "lpt8", "lpt9"]
const NAME_CHARS: String = "abcdefghijklmnopqrstuvwxyz0123456789_-"
## R83: the Hangul syllables a name may hold too (U+AC00..U+D7A3), and what starts the file stem of a name that holds one.
const HANGUL_FIRST: int = 0xAC00
const HANGUL_LAST: int = 0xD7A3
const UNICODE_STEM: String = "~"
## The note of a save whose files are not all in place (the class comment): its name's end, what joins the names in it, its first line, and
## the most bytes it may have.
const NOTE_EXT: String = ".saving"
const NOTE_JOIN: String = "+"
const NOTE_HEAD: String = "evensong saving 1"
const NOTE_MAX_BYTES: int = 1024
## The longest file name the note's own name spells out (_note_part): a Hangul name is 6 characters a syllable in its file's name, and two long
## ones joined are over the 255 a file name may have (that pair could never be saved).
const NOTE_PART_MAX: int = 100
## Why write_together writes nothing: the game was started twice on one save, and the other one has saved since (`seen`).
const WRITTEN_SINCE: String = "another game wrote it since this one opened it"
## _md5_of: the file is there and cannot be opened now.
const HELD: String = "held"

## The root folder (a user:// or absolute path).
var root: String = ""
## The md5 of each file this game plays on, as it opened it (remember; "": there was none) or last wrote it. A file that is another one now is
## left as it is (WRITTEN_SINCE).
## The one before it counts as this game's too: a save that counted may not have been put in place (its .tmp taken in between).
var seen: Dictionary[String, PackedStringArray] = {}
## Why the last write_together could not put every file in place yet ("" = it did). The save counts all the same (finish()).
var unplaced: String = ""


## One file of a save (write_together, which sets `rotate` when it made a lone backup the file again): `rotate` as in place().
class Part:
	extends RefCounted
	var path: String = ""
	var bytes: PackedByteArray = []
	var md5: String = ""
	var rotate: bool = true

	func _init(p_path: String, p_md5: String, p_rotate: bool) -> void:
		path = p_path
		md5 = p_md5
		rotate = p_rotate


static func part(path: String, bytes: PackedByteArray, rotate: bool = true) -> Part:
	var p: Part = Part.new(path, WorldSnapshot.md5(bytes).hex_encode(), rotate)
	p.bytes = bytes
	return p


func _init(p_root: String) -> void:
	root = p_root


## Why `raw` cannot be a save name ("" = it can, as normalize_name gives it).
static func name_refusal(raw: String) -> String:
	var n: String = raw.to_lower()
	if n.is_empty():
		return "empty name"
	if n.length() > Config.SAVE_NAME_MAX:
		return "longer than %d characters" % Config.SAVE_NAME_MAX
	for ch: String in n:
		if not NAME_CHARS.contains(ch) and not is_hangul(ch.unicode_at(0)):
			return "only a-z, 0-9, _, - and Hangul syllables (got '%s')" % ch
	if n.begins_with("_") or n.begins_with("-"):
		return "must start with a letter or a digit"
	if RESERVED.has(n):
		return "'%s' is a Windows device name" % n
	return ""


## `raw` as the store names it (lowercase), or "" when it cannot be a name (name_refusal).
static func normalize_name(raw: String) -> String:
	return raw.to_lower() if name_refusal(raw).is_empty() else ""


static func is_hangul(code: int) -> bool:
	return code >= HANGUL_FIRST and code <= HANGUL_LAST


## Whether `code` is a letter of Hangul that stands alone, in no syllable (ㅋ, ㅏ; as a keyboard gives it, or as a text taken apart has it).
static func is_lone_letter(code: int) -> bool:
	return code >= 0x3131 and code <= 0x318E or code >= 0x1100 and code <= 0x11FF or code >= 0xA960 and code <= 0xA97F or code >= 0xD7B0 and code <= 0xD7FF


## R83: the file name (without its extension) of save name `name` (a normalized one): itself when plain ASCII, else UNICODE_STEM and its UTF-8
## bytes in hex.
static func file_stem(name: String) -> String:
	for i: int in name.length():
		if name.unicode_at(i) > 0x7F:
			return UNICODE_STEM + name.to_utf8_buffer().hex_encode()
	return name


## R83: the save name a file stem names ("" = none: not a name, or not the stem file_stem gives it).
static func name_of_stem(stem: String) -> String:
	var name: String = stem
	if stem.begins_with(UNICODE_STEM):
		var hex: String = stem.substr(UNICODE_STEM.length())
		if hex.is_empty() or hex.length() % 2 != 0:
			return ""
		for ch: String in hex:
			if not "0123456789abcdef".contains(ch):
				return ""
		name = name_from_utf8(hex.hex_decode())
	return name if not name.is_empty() and normalize_name(name) == name and file_stem(name) == stem else ""


## R83: the name UTF-8 bytes `raw` spell when every character is one a name may hold (name_refusal's: ASCII or a Hangul syllable), else "".
## Checked byte by byte, so a malformed sequence (a peer's) never reaches the engine's decoder.
static func name_from_utf8(raw: PackedByteArray) -> String:
	var out: String = ""
	var i: int = 0
	while i < raw.size():
		var b: int = raw[i]
		if b < 0x80:
			out += char(b)
			i += 1
		elif b & 0xF0 == 0xE0 and i + 2 < raw.size() and raw[i + 1] & 0xC0 == 0x80 and raw[i + 2] & 0xC0 == 0x80:
			var code: int = (b & 0x0F) << 12 | (raw[i + 1] & 0x3F) << 6 | raw[i + 2] & 0x3F
			if not is_hangul(code):
				return ""
			out += char(code)
			i += 3
		else:
			return ""
	return out if name_refusal(out).is_empty() else ""


func worlds_dir() -> String:
	return root.path_join(WORLDS_DIR)


func characters_dir() -> String:
	return root.path_join(CHARACTERS_DIR)


func world_path(name: String) -> String:
	return worlds_dir().path_join(file_stem(normalize_name(name)) + WORLD_EXT)


func character_path(name: String) -> String:
	return characters_dir().path_join(file_stem(normalize_name(name)) + CHARACTER_EXT)


## The files a load tries for `path`, in order, those that exist: the file, the backup, the .tmp. A .tmp beside its file belongs to a save that
## never counted (finish() placed every one that did): its world or character would not go with the other. Without the file the .tmp comes
## first: the save was cut off between its renames.
static func candidates(path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var order: Array[String] = [path, path + BAK_EXT, path + TMP_EXT]
	if not FileAccess.file_exists(path):
		order = [path + TMP_EXT, path + BAK_EXT]
	for p: String in order:
		if FileAccess.file_exists(p):
			out.append(p)
	return out


## 2-2 (the start menu's 지우기): removes every file of `path` (it, its .tmp, its .bak). Returns whether none is left.
static func remove(path: String) -> bool:
	for p: String in [path, path + TMP_EXT, path + BAK_EXT]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	return not exists(path)


## Whether anything of `path` exists (the file, its .tmp or its .bak): the name is taken.
static func exists(path: String) -> bool:
	return not candidates(path).is_empty()


## M13 review: what a crash in the very first write of a name leaves: only <file>.tmp (no file, no backup: nothing was ever saved under it).
static func lone_tmp(path: String) -> bool:
	return FileAccess.file_exists(path + TMP_EXT) and not FileAccess.file_exists(path) and not FileAccess.file_exists(path + BAK_EXT)


## M13 review: moves file `path` aside as <path>.broken (an older one there replaced), out of candidates() and names_in(). Returns where it
## went ("" = it could not be moved).
static func set_aside(path: String) -> String:
	var to: String = path + BROKEN_EXT
	return to if _removed(to) == OK and _moved(path, to) == OK else ""


## The names of the saved files in `dir` with extension `ext` (a file, or only its .tmp / .bak left), sorted.
static func names_in(dir: String, ext: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for file: String in DirAccess.get_files_at(dir):
		var base: String = file
		for suffix: String in [TMP_EXT, BAK_EXT]:
			if base.ends_with(suffix):
				base = base.trim_suffix(suffix)
		if not base.ends_with(ext):
			continue
		var name: String = name_of_stem(base.trim_suffix(ext))  # R83: a Hangul name's stem is its UTF-8 in hex
		if not name.is_empty() and not out.has(name):
			out.append(name)
	out.sort()
	return out


func world_names() -> PackedStringArray:
	return names_in(worlds_dir(), WORLD_EXT)


func character_names() -> PackedStringArray:
	return names_in(characters_dir(), CHARACTER_EXT)


## The bytes of file `path`, or an empty array (missing, unreadable, or larger than `limit` bytes: refused before reading).
static func read_bytes(path: String, limit: int) -> PackedByteArray:
	var f: FileAccess = _opened(path)
	if f == null:
		return PackedByteArray()
	var n: int = f.get_length()
	if n <= 0 or n > limit:
		f.close()
		return PackedByteArray()
	var out: PackedByteArray = f.get_buffer(n)
	f.close()
	return out


## File `path` opened for reading (null: there is none, or it cannot be opened), trying again for a moment like _moved.
static func _opened(path: String) -> FileAccess:
	for i: int in Config.SAVE_TRIES:
		if not FileAccess.file_exists(path):
			break
		if i > 0:
			OS.delay_msec(Config.SAVE_TRY_WAIT_MS)
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f != null:
			return f
	return null


## Whether file `path` is there and cannot be opened (another program has it for itself).
static func held(path: String) -> bool:
	return FileAccess.file_exists(path) and FileAccess.open(path, FileAccess.READ) == null


## Writes `bytes` to `path` alone, the safe way (stage, place; `rotate` as in place()). Returns "" or why it failed. The game writes through
## write_together.
static func write_atomic(path: String, bytes: PackedByteArray, rotate: bool = true) -> String:
	var err: String = stage(path, bytes)
	return err if not err.is_empty() else place(path, rotate)


## `bytes` whole in <path>.tmp (its folder made), read back. Returns "" or why not (the file and its backup are as they were).
static func stage(path: String, bytes: PackedByteArray) -> String:
	if ItemDB.trial():
		return "a trial writes nothing: its items have no number of their own"
	var dir: String = path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		var made: Error = DirAccess.make_dir_recursive_absolute(dir)
		if made != OK:
			return "cannot make folder %s (error %d)" % [dir, made]
	var tmp: String = path + TMP_EXT
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "cannot write %s (error %d)" % [tmp, FileAccess.get_open_error()]
	f.store_buffer(bytes)
	f.flush()
	var write_error: Error = f.get_error()
	f.close()
	if write_error != OK:
		return "writing %s failed (error %d)" % [tmp, write_error]
	var back: PackedByteArray = read_bytes(tmp, bytes.size() + 1)
	if back != bytes:
		return "%s reads back differently (%d of %d bytes)" % [tmp, back.size(), bytes.size()]
	return ""


## <path>.tmp becomes the file. `rotate`: the file there becomes the backup (false: it did not load: set aside, the backup stays). Returns "" or why
## not: then the .tmp is still whole and so is the file or the backup (the older backup may be gone); doing it again goes on from there.
static func place(path: String, rotate: bool) -> String:
	var bak: String = path + BAK_EXT
	if FileAccess.file_exists(path):
		if rotate:
			var gone: Error = _removed(bak)
			if gone != OK:
				return "cannot remove the old backup %s (error %d)" % [bak, gone]
			var moved: Error = _moved(path, bak)
			if moved != OK:
				return "cannot keep %s as the backup (error %d)" % [path, moved]
		elif set_aside(path).is_empty():
			return "cannot set %s aside" % path
	var done: Error = _moved(path + TMP_EXT, path)
	if done != OK:
		return "cannot rename %s to %s (error %d)" % [path + TMP_EXT, path, done]
	return ""


## Writes `parts` (a world and a character, or one of them) as one save (the class comment). Returns "" once it counts (`unplaced`: a file
## another program holds is put in place later), or why it does not: then what loads is the save before it.
func write_together(parts: Array[Part]) -> String:
	unplaced = ""
	var paths: PackedStringArray = []
	var names: PackedStringArray = []
	for p: Part in parts:
		paths.append(p.path)
		names.append(_note_part(p.path.get_file()))
	var err: String = finish(paths)
	if not err.is_empty():
		return "the save before this one is not in place yet: " + err  # never staged over: its .tmp may be the only whole copy
	for path: String in paths:
		var there: String = _md5_of(path)
		if seen.has(path) and there != "" and there != HELD and not seen[path].has(there):
			return WRITTEN_SINCE
	var lines: PackedStringArray = [NOTE_HEAD]
	for p: Part in parts:
		# Only the backup is there (the file was deleted, the backup opened): it is the file again, or the .tmp would be read before it
		# (candidates) when this save is cut off before its note.
		if not FileAccess.file_exists(p.path) and FileAccess.file_exists(p.path + BAK_EXT) and _moved(p.path + BAK_EXT, p.path) == OK:
			p.rotate = true
			if seen.has(p.path):
				remember(p.path)
		lines.append("%s/%s %s %d" % [p.path.get_base_dir().get_file(), p.path.get_file(), p.md5, 1 if p.rotate else 0])
	var note: String = root.path_join(NOTE_JOIN.join(names) + NOTE_EXT)
	for p: Part in parts:
		if err.is_empty():
			err = stage(p.path, p.bytes)
	if err.is_empty():
		err = stage(note, "\n".join(lines).to_ascii_buffer())
	if err.is_empty() and _moved(note + TMP_EXT, note) != OK:
		err = "cannot rename %s" % (note + TMP_EXT)
	if not err.is_empty():
		paths.append(note)
		for path: String in paths:
			_removed(path + TMP_EXT)
		return err
	unplaced = _finish_note(note)
	for p: Part in parts:
		if seen.has(p.path):
			seen[p.path] = PackedStringArray([seen[p.path][-1], p.md5])
	return ""


## This game plays on the save at `path`: what is there now (or nothing) is what its next save may write over.
func remember(path: String) -> void:
	var md5: String = _md5_of(path)
	if md5 != HELD and (md5 != "" or not FileAccess.file_exists(path)):
		seen[path] = PackedStringArray([md5])


## How the note's name names `file`: as it is, or its md5 when it is long.
static func _note_part(file: String) -> String:
	return file if file.length() <= NOTE_PART_MAX else file.md5_text()


## Puts in place what a save of any of `paths` left when it was cut off or a file was held (the class comment). Returns "" (nothing is left
## to do) or why it cannot be done now.
func finish(paths: PackedStringArray) -> String:
	if not DirAccess.dir_exists_absolute(root):
		return ""
	for file: String in DirAccess.get_files_at(root):
		if not file.ends_with(NOTE_EXT):
			continue
		var names: PackedStringArray = file.trim_suffix(NOTE_EXT).split(NOTE_JOIN)
		for path: String in paths:
			if names.has(_note_part(path.get_file())) or names.has(path.get_file()):  # the second: an older build's
				var err: String = _finish_note(root.path_join(file))
				if not err.is_empty():
					return err
				print("EVENSONG_SAVE finished what a save left: %s" % file)
				break
	return ""


func _finish_note(note: String) -> String:
	if _md5_of(note) == HELD:
		return "cannot open %s" % note
	var parts: Array[Part] = _read_note(read_bytes(note, NOTE_MAX_BYTES))
	var whole: bool = not parts.is_empty()  # no note at all (the power went while it was written): void
	var waiting: Array[Part] = []
	for p: Part in parts:
		var staged: String = _md5_of(p.path + TMP_EXT)
		var there: String = _md5_of(p.path) if staged != p.md5 else ""
		if staged == HELD or there == HELD:
			return "cannot open %s" % (p.path + TMP_EXT if staged == HELD else p.path)
		if staged == p.md5:
			waiting.append(p)
		elif there != p.md5:
			whole = false
	if whole:
		for p: Part in waiting:
			var err: String = place(p.path, p.rotate)
			if not err.is_empty():
				return err
	var gone: Error = _removed(note)
	return "" if gone == OK else "cannot remove %s (error %d)" % [note, gone]


## The files a note's `bytes` name (none: it is no note).
func _read_note(bytes: PackedByteArray) -> Array[Part]:
	var none: Array[Part] = []
	var out: Array[Part] = []
	var lines: PackedStringArray = bytes.get_string_from_ascii().split("\n")
	if lines[0] != NOTE_HEAD:
		return none
	for i: int in range(1, lines.size()):
		var words: PackedStringArray = lines[i].split(" ")
		var path: String = root.path_join(words[0])
		var save_name: String = name_of_stem(path.get_file().get_basename())  # R83: a Hangul name's file is named by its stem
		if words.size() != 3 or save_name.is_empty() or (path != world_path(save_name) and path != character_path(save_name)):
			return none
		out.append(Part.new(path, words[1], words[2] == "1"))
	return out


## The md5 of file `path`: "" when there is none, HELD when it cannot be opened now.
static func _md5_of(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f: FileAccess = _opened(path)
	if f == null:
		return HELD
	f.close()
	return FileAccess.get_md5(path)


## Renames `from` to `to`, trying again for a moment when another program (a virus scanner, a backup) holds it (Config.SAVE_TRIES).
static func _moved(from: String, to: String) -> Error:
	var err: Error = DirAccess.rename_absolute(from, to)
	for i: int in Config.SAVE_TRIES - 1:
		if err == OK:
			break
		OS.delay_msec(Config.SAVE_TRY_WAIT_MS)
		err = DirAccess.rename_absolute(from, to)
	return err


## Removes file `path` (OK when there is none), trying again like _moved.
static func _removed(path: String) -> Error:
	var err: Error = OK
	for i: int in Config.SAVE_TRIES:
		if not FileAccess.file_exists(path):
			return OK
		if i > 0:
			OS.delay_msec(Config.SAVE_TRY_WAIT_MS)
		err = DirAccess.remove_absolute(path)
		if err == OK:
			break
	return err


## The folder as the human finds it (user:// made absolute).
func shown_root() -> String:
	return ProjectSettings.globalize_path(root)
