class_name TallParts
extends RefCounted
## View only, a trial (docs/design/gear-parts.md, --test-parts): a tall figure put together of pieces, a bare body and what is over it, each with pictures of its
## own, laid over each other as he is drawn. A suit of them (sheet) is a TallSheet like any other: what its pieces have pictures of they show, and of everything else
## he does he is seen as his class's own sheet has him. Which piece lies over which, and what is not to be seen for another: order().
##
## The pictures are not in this repository either (● R124). art/tall/standard.json is what all pieces go by, whoever wears them:
##   dots_per_tile, foot, top, rows (8)   as TallSheet's
##   anims          by TallSheet's names; of each frames, ticks or dots_per_cycle, lands as there, and "head": [x, y] in a cell for each frame of each row: where the
##                  head is. (Its hands, "hand" and "off", and which way the weapon points, "way", nothing here asks for yet)
## art/tall/part_<name>.png and .json, a piece:
##   kind           one of KINDS
##   layers         from the back to the front: named after one of OUT, as it is, "back:top", "front:top"; or a part of one that may be hidden, "hair:long"
##   anims          by name, "cells" of each as TallSheet's: one of eight rows for each frame. What it has not, he is seen without it there
##   on             "head": it has no anims, but "cells" by layer, one for each row, from where the head is; and is on it in all he does
##   tone           of skin and face: [[r, g, b], [r, g, b]], its light and its shade. The face's is the whole skin's

## From the body outward. gear-parts.md has all of it but the face: over the skin, under all he wears.
const OUT: Array[StringName] = [&"skin", &"face", &"bottom", &"top", &"arm", &"cloak", &"hair", &"hat", &"kin", &"carried", &"off", &"hand"]
## Where a piece of that kind goes (one there at a time), and what is not to be seen while it is there.
const KINDS: Dictionary[StringName, Dictionary] = {
	&"skin": {"slot": &"skin"},
	&"face": {"slot": &"face"},
	&"hair": {"slot": &"hair"},
	&"hat_full": {"slot": &"hat", "hides": [&"hair:crown", &"hair:fringe", &"hair:pin"]},
	&"hat_top": {"slot": &"hat", "hides": [&"hair:crown", &"hair:pin"]},
	&"hat_none": {"slot": &"hat", "hides": [&"hair:pin"]},
	&"top_short": {"slot": &"top"},
	&"top_long": {"slot": &"top", "hides": [&"bottom:wide"]},
	&"legs": {"slot": &"bottom"},
	&"skirt": {"slot": &"bottom"},
	&"cloak": {"slot": &"rear"},
	&"carried": {"slot": &"rear"},
	&"shield": {"slot": &"off"},
	&"held": {"slot": &"hand"},
}
## PROVISIONAL (what there are pictures of): what is seen of a thing he wears, and of the weapon of his class in his hand by its tier (TallSheet.KINDS).
const WORN: Dictionary[StringName, StringName] = {
	&"armor_t1": &"mail", &"armor_t2": &"mail", &"armor_rare": &"coat", &"hat_t1": &"helm", &"hat_t2": &"helm_gold",
}
const HELD: Dictionary[StringName, StringName] = {&"basic": &"curved", &"iron": &"broad", &"silver": &"straight"}
const SKIN: StringName = &"skin"
const HAND: StringName = &"hand"
const HEAD: String = "head"
const ROWS: int = 8


class Piece:
	extends RefCounted
	var name: StringName
	var kind: StringName
	var layers: Array[StringName] = []
	var tone: Array[Vector3] = []
	## Its picture, and by movement what of it is where. The skin's is a whole sheet, with the feet he stands on.
	var art: TallSheet
	var moves: Dictionary[StringName, TallSheet.Move] = {}

	func _init(p_name: StringName, p_kind: StringName, p_layers: Array[StringName]) -> void:
		name = p_name
		kind = p_kind
		layers = p_layers

	func slot() -> StringName:
		return KINDS[kind]["slot"]


## What everybody puts on first (--test-parts); empty: nobody is put together.
static var first: Array[StringName] = []
static var _pieces: Dictionary[StringName, Piece] = {}  # by name; null: there is none
static var _suits: Dictionary[String, TallSheet] = {}  # by class and pieces
static var _standard: Dictionary = {}
static var _paints: Dictionary[StringName, ShaderMaterial] = {}  # by the face


static func asked(who: Character) -> bool:
	return not (first.is_empty() and who.first.is_empty() and who.pieces.is_empty())


## What of `inv` is seen on who has it: its armour, and all he wears besides but a hat he hides.
static func things(inv: Inventory) -> Array[StringName]:
	var out: Array[StringName] = []
	for part: int in Gear.PARTS.size():
		var st: ItemStack = inv.armor if part == Gear.PART_TOP else inv.worn[part - 1]
		if st != null and not (part == Gear.PART_HAT and inv.hide_hat):
			out.append(Element.plain(st.id))
	return out


## The names of what he has on: `on` first, then what he wears and holds, each in the place of what was there (`kind_of`: name -> its kind, &"" for what there are no
## pictures of: that is not put on, and hides nothing). `holds`: TallActs.held; of anything but a weapon of his class his hand is empty.
static func worn(on: Array[StringName], things: Array[StringName], holds: StringName, kind_of: Callable) -> Array[StringName]:
	var by: Dictionary[StringName, StringName] = {}
	var all: Array[StringName] = on.duplicate()
	for thing: StringName in things:
		if WORN.has(thing):
			all.append(WORN[thing])
	if TallSheet.KINDS.has(holds) and (holds != TallSheet.BASIC or not on.any(func(n: StringName) -> bool: return kind_of.call(n) == &"held")):
		all.append(HELD[holds])
	for n: StringName in all:
		var kind: StringName = kind_of.call(n)
		if KINDS.has(kind):
			by[KINDS[kind]["slot"]] = n
	if not TallSheet.KINDS.has(holds):
		by.erase(HAND)
	return by.values()


## What is drawn of `pieces`, from the back to the front: [piece, layer]. What is behind him ("back:") the outermost first, then what is over each other on him, then
## what is before all of that ("front:"); without what another of them hides, unless `all`.
static func order(pieces: Array[Piece], all: bool = false) -> Array[Array]:
	var hidden: Array = []
	for p: Piece in pieces:
		var its: Array = KINDS[p.kind].get("hides", [])
		hidden.append_array(its)
	var out: Array[Array] = []
	for p: Piece in pieces:
		for l: StringName in p.layers:
			if all or not hidden.has(_part(l)):
				out.append([p, l])
	var at: Dictionary[Array, int] = {}  # sort_custom keeps no order of what is alike
	for i: int in out.size():
		var l: StringName = out[i][1]
		at[out[i]] = _rank(l) * out.size() + i
	out.sort_custom(func(a: Array, b: Array) -> bool: return at[a] < at[b])
	return out


## Layer `l` without whether it is behind or before him.
static func _part(l: StringName) -> StringName:
	return StringName(String(l).trim_prefix("back:").trim_prefix("front:"))


static func _rank(l: StringName) -> int:
	var i: int = OUT.find(StringName(String(_part(l)).get_slice(":", 0)))
	return -1 - i if String(l).begins_with("back:") else i + OUT.size() if String(l).begins_with("front:") else i


static func _as_body(l: StringName) -> StringName:
	return TallSheet.BODY if l == SKIN else l


## What layer `l` of a piece is called in the sheet of a suit, which takes a ":" for what is in the hand: that is there while he has a weapon of his class.
static func _named(l: StringName) -> StringName:
	if l == SKIN:
		return _as_body(l)
	if _part(l) == HAND:
		return StringName("%s:%s" % [String(l).get_slice(":", 0), TallSheet.BASIC])
	return StringName(String(l).replace(":", "."))


## `who` as he is seen: his class's sheet, or if he is put together (and has one: it stands in for what no piece shows) that suit's, the same as long as he has the same on.
static func seen(who: Character) -> TallSheet:
	var own: TallSheet = TallSheet.of(who.class_id)
	if who.pieces.is_empty() or own == null:
		return own
	var key: String = "%s:%s" % [Thief.look(who.class_id), who.dress]
	if not _suits.has(key):
		var on: Array[Piece] = []
		for n: StringName in who.pieces:
			on.append(piece(n))
		_suits[key] = suit(own, on, _by())
	return _suits[key] if _suits[key] != null else own


static func forget() -> void:
	_pieces.clear()
	_suits.clear()
	_standard.clear()
	_paints.clear()


static func _by() -> Dictionary:
	if _standard.is_empty():
		_standard = _json(TallSheet.DIR + "standard.json")
	return _standard


static func _json(file: String) -> Dictionary:
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	return read if read is Dictionary else {}


static func kind_of(n: StringName) -> StringName:
	return piece(n).kind if piece(n) != null else &""


static func piece(n: StringName) -> Piece:
	if not _pieces.has(n):
		var file: String = TallSheet.DIR + "part_" + n
		var there: bool = ResourceLoader.exists(file + ".png") and FileAccess.file_exists(file + ".json")
		_pieces[n] = made(load(file + ".png") as Texture2D, _json(file + ".json"), n, _by()) if there else null
	return _pieces[n]


## Out of `said` (its json) by `by` (the standard's); null, with a warning, if it is none.
static func made(texture: Texture2D, said: Dictionary, n: StringName, by: Dictionary) -> Piece:
	var why: String = "no picture, no kind or no standard" if texture == null or by.is_empty() or not KINDS.has(StringName(str(said.get("kind", "")))) else ""
	if why.is_empty():
		var layers: Array[StringName] = []
		for l: Variant in said.get("layers", []):
			layers.append(StringName(str(l)))
		var p: Piece = Piece.new(n, StringName(str(said["kind"])), layers)
		why = _take(p, texture, said, by)
		if why.is_empty():
			return p
	push_warning("TallParts %s: %s" % [n, why])
	return null


static func _take(p: Piece, texture: Texture2D, said: Dictionary, by: Dictionary) -> String:
	for c: Array in said.get("tone", []):
		p.tone.append(Vector3(Village.real(c[0]), Village.real(c[1]), Village.real(c[2])) / 255.0)
	var all: Dictionary = by["anims"]
	var anims: Dictionary = {}
	for m: String in all:
		var std: Dictionary = all[m]
		var cells: Dictionary = {}
		if str(said.get("on", "")) == HEAD:
			var on_it: Dictionary = said.get("cells", {})
			cells = _on_head(on_it, std)
		else:
			var of_it: Dictionary = said.get("anims", {})
			var its: Dictionary = of_it.get(m, {})
			var of_these: Dictionary = its.get("cells", {})
			cells = of_these.duplicate()
		if not cells.is_empty():
			var a: Dictionary = std.duplicate()
			a["cells"] = cells
			anims[m] = a
	var whole: Dictionary = by.duplicate()
	whole["layers"] = p.layers
	whole["anims"] = anims
	if p.kind == SKIN:  # the one that is a figure by itself
		whole["layers"] = p.layers.map(_as_body)
		for m: String in anims:
			var its: Dictionary = anims[m]["cells"]
			its[String(TallSheet.BODY)] = its.get(String(SKIN), [])
	p.art = TallSheet.made(texture, whole, "part_" + p.name) if p.kind == SKIN else TallSheet.piece(texture, whole)
	if p.art == null or p.art.moves.is_empty():
		return "not all of it is there"
	p.moves = p.art.moves
	return ""


## `cells` (by layer one for each row, from the head) as they are in each frame of `std`.
static func _on_head(cells: Dictionary, std: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var heads: Array = std.get("head", [])
	for l: String in cells:
		var rows: Array = cells[l]
		var all: Array = []
		for i: int in heads.size():
			var c: Array = rows[i * rows.size() / heads.size()]
			var h: Array = heads[i]
			all.append([c[0], c[1], c[2], c[3], Village.real(c[4]) + Village.real(h[0]), Village.real(c[5]) + Village.real(h[1])] if c.size() == 6 else [])
		out[l] = all
	return out


## The sheet of who has `on` over his skin, which is one of them, and whose class's own is `own`; null: he has no skin.
static func suit(own: TallSheet, on: Array[Piece], by: Dictionary) -> TallSheet:
	var bare: int = on.find_custom(func(p: Piece) -> bool: return p.kind == SKIN)
	if bare < 0:
		return null
	var s: TallSheet = TallSheet.new()
	s.under = own
	s.texture = own.texture
	s.foot = own.foot
	s.top = own.top
	s.both = own.both
	s.feet = on[bare].art.feet  # the very same: they come later
	s.moves = own.moves.duplicate()
	s.layers = _over(own.layers, order(on, true))
	var paint: ShaderMaterial = _paint(on, on[bare])
	for m: StringName in on[bare].moves:
		var a: TallSheet.Move = on[bare].moves[m].bare()
		var there: Array[Piece] = on.filter(func(p: Piece) -> bool: return p.moves.has(m))
		for row: Array in order(there):
			var p: Piece = row[0]
			var l: StringName = row[1]
			if p.moves[m].src.has(_as_body(l)):
				a.take(_named(l), p.moves[m], _as_body(l), p.art, own.foot.floor() - p.art.foot.floor())
				if p.kind == SKIN and paint != null:
					a.paints[_named(l)] = paint
		s.moves[m] = a
	if on[bare].moves.has(TallSheet.RUN) and not on[bare].moves.has(TallSheet.WALK):
		s.moves[TallSheet.WALK] = s.moves[TallSheet.RUN]
	return s


## All of `own`'s layers and `rows`' in one line, each in its own order: a movement is drawn of the one or of the other.
static func _over(own: Array[StringName], rows: Array[Array]) -> Array[StringName]:
	var out: Array[StringName] = own.duplicate()
	var at: int = 0
	for row: Array in rows:
		var of_piece: StringName = row[1]
		var l: StringName = _named(of_piece)
		if out.has(l):
			at = maxi(at, out.find(l) + 1)
		else:
			out.insert(at, l)
			at += 1
	return out


## What gives the skin the colour of the face that is on it; null: it has that already.
static func _paint(on: Array[Piece], skin: Piece) -> ShaderMaterial:
	var i: int = on.find_custom(func(p: Piece) -> bool: return p.kind == &"face")
	if i < 0 or on[i].tone.size() != 2 or skin.tone.size() != 2 or on[i].tone == skin.tone:
		return null
	if not _paints.has(on[i].name):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load("res://actors/tall/skin_tone.gdshader") as Shader
		m.set_shader_parameter(&"light_was", skin.tone[0])
		m.set_shader_parameter(&"shade_was", skin.tone[1])
		m.set_shader_parameter(&"light", on[i].tone[0])
		m.set_shader_parameter(&"shade", on[i].tone[1])
		_paints[on[i].name] = m
	return _paints[on[i].name]
