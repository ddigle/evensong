extends "res://tests/base_test.gd"
## A tall figure put together of pieces (TallParts, --test-parts; docs/design/gear-parts.md): which lies over which and what is hidden for what, what he has on by
## what he wears and holds, and that such a suit is drawn as any sheet is: each piece out of its own picture, in what no piece has as his class's sheet has him, and
## without the flag as ever. The repository has no pictures (● R124): these are squares of one colour each.

const WHO: String = "paladin"
const FOOT: Vector2 = Vector2(120.5, 180.0)
const MOVES: Array[String] = ["idle", "run", "sword"]
## Where the head is in frame `i` of the made standard.
const HEAD: Vector2 = Vector2(120.0, 110.0)


func run() -> Array[String]:
	var known: Dictionary[String, TallSheet] = TallSheet._known
	TallParts.forget()
	_check_order()
	_check_worn()
	TallSheet._known = {WHO: whole(8), "cleric": whole(5)}
	TallParts._standard = standard()
	for p: TallParts.Piece in [skin(), square("mail", "top_short", ["top", "front:top"], 1), square("coat", "top_long", ["top"], 2, ["idle", "run"]), square("trousers", "legs", ["bottom"], 3), square("skirts", "skirt", ["bottom", "bottom:wide"], 3),
			square("helm", "hat_full", ["hat"], 4), square("curved", "held", ["back:hand", "front:hand"], 5), square("broad", "held", ["back:hand", "front:hand"], 6), hair(), face()] as Array[TallParts.Piece]:
		if check(p != null, "a made piece is taken"):
			TallParts._pieces[p.name] = p
	_check_made()
	_check_suit()
	_check_rows()
	await _check_world()
	TallParts.first.clear()
	TallParts.forget()
	TallSheet._known = known
	var o: CliOptions = CliOptions.parse(PackedStringArray(["--test-parts=skin,mail"]))
	check(o.errors.is_empty() and o.test_parts == PackedStringArray(["skin", "mail"]), "the flag")
	return failures


static func dress(names: Array[String]) -> Array[StringName]:
	var out: Array[StringName] = []
	for n: String in names:
		out.append(StringName(n))
	return out


## Bare rules: pieces without a picture, by what gear-parts.md calls their kinds.
static func bare(all: Dictionary[String, Array]) -> Array[TallParts.Piece]:
	var out: Array[TallParts.Piece] = []
	for n: String in all:
		var layers: Array[StringName] = []
		var named: Array = all[n][1]
		for l: String in named:
			layers.append(StringName(l))
		out.append(TallParts.Piece.new(StringName(n), StringName(str(all[n][0])), layers))
	return out


static func names_of(rows: Array[Array]) -> Array:
	return rows.map(func(r: Array) -> String: return str(r[1]))


func _check_order() -> void:
	var on: Dictionary[String, Array] = {
		"shield": ["shield", ["back:off", "off", "front:off"]], "sword": ["held", ["back:hand", "front:hand"]], "hair": ["hair", ["hair:long", "hair:crown", "hair:pin"]],
		"cape": ["cloak", ["back:cloak", "cloak"]], "top": ["top_short", ["top", "front:top"]], "face": ["face", ["face"]], "skirts": ["skirt", ["bottom", "bottom:wide"]], "skin": ["skin", ["skin", "front:skin"]]}
	var all: Array = ["back:hand", "back:off", "back:cloak", "skin", "face", "bottom", "bottom:wide", "top", "cloak", "hair:long", "hair:crown", "hair:pin", "off", "front:skin", "front:top", "front:off", "front:hand"]
	check_eq(names_of(TallParts.order(bare(on))), all, "behind him the outermost first; on him from the skin out; before him the same: whatever order he put it on in")
	on["helm"] = ["hat_full", ["hat"]]
	on["top"] = ["top_long", ["top"]]
	all.erase("front:top")
	for gone: String in ["bottom:wide", "hair:crown", "hair:pin"]:
		all.erase(gone)
	all.insert(all.find("hair:long") + 1, "hat")
	check_eq(names_of(TallParts.order(bare(on))), all, "a helmet hides the crown and leaves the long hair, a long coat hides the width of the skirt")
	check_eq(TallParts.order(bare(on), true).size(), all.size() + 3, "and all of it is there if asked for")
	on["helm"] = ["hat_none", ["hat"]]
	check(names_of(TallParts.order(bare(on))).has("hair:crown"), "a band leaves the crown")
	var quiver: Dictionary[String, Array] = {"quiver": ["carried", ["carried"]], "hair": ["hair", ["hair:long"]], "skin": ["skin", ["skin"]]}
	check_eq(names_of(TallParts.order(bare(quiver))), ["skin", "hair:long", "carried"], "what is carried on the back is over the hair, a cloak under it")


func _check_worn() -> void:
	var there: Dictionary[StringName, StringName] = {&"skin": &"skin", &"trousers": &"legs", &"vest": &"top_long", &"mail": &"top_short", &"helm": &"hat_full", &"broad": &"held", &"curved": &"held", &"mace": &"held"}
	var kind: Callable = func(n: StringName) -> StringName: return there.get(n, &"")
	var on: Array[StringName] = dress(["skin", "vest", "trousers"])
	check_eq(TallParts.worn(on, [], TallSheet.NONE, kind), on, "what he has on first")
	check_eq(TallParts.worn(on, dress(["armor_t1", "hat_t1"]), &"iron", kind), dress(["skin", "mail", "trousers", "helm", "broad"]), "the armour in the vest's place, a hat and a weapon where nothing was")
	check_eq(TallParts.worn(on, dress(["hat_t2", "armor_rare"]), &"silver", kind), on, "of what there is no picture nothing is put on, and nothing is taken off for it")
	check_eq(TallParts.worn(dress(["skin", "mace"]), [], TallSheet.BASIC, kind), dress(["skin", "mace"]), "his own first weapon")
	check_eq(TallParts.worn(dress(["skin", "mace"]), [], &"iron", kind), dress(["skin", "broad"]), "a better one in its place")
	check_eq(TallParts.worn(dress(["skin", "mace"]), [], &"torch", kind), dress(["skin"]), "with another thing in his hand none")
	var inv: Inventory = Inventory.new()
	inv.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE)
	inv.worn[0] = ItemStack.new(&"hat_t1", 1, ItemDB.Grade.NONE)
	check_eq(TallParts.things(inv), dress(["armor_t1", "hat_t1"]), "what he wears")
	inv.hide_hat = true
	check_eq(TallParts.things(inv), dress(["armor_t1"]), "but not a hat he hides")


static func colour(i: int) -> Color:
	return Color.from_hsv(i / 10.0, 1.0, 1.0)


static func picture(i: int) -> ImageTexture:
	var img: Image = Image.create_empty(32, 96, false, Image.FORMAT_RGBA8)
	img.fill(colour(i))
	return ImageTexture.create_from_image(img)


## The class's own: `rows` rows, a frame of each movement, one with a silver blade, and a dash that no piece has.
static func whole(rows: int) -> TallSheet:
	var anims: Dictionary = {}
	for m: String in MOVES + ["dash", "walk"]:
		var cells: Array = []
		for i: int in rows:
			cells.append([0.0, 0.0, 20.0, 86.0, 110.0, 94.0])
		anims[m] = {"frames": 1.0, "ticks": 5.0, "cells": {"body": cells, "front:iron": cells}}
	return TallSheet.made(picture(9), {"foot": [FOOT.x, FOOT.y], "top": 86.0, "rows": float(rows), "layers": ["body", "front:iron"], "anims": anims}, "whole")


## Two frames as he stands, four as he runs and strikes; in each frame the head is a dot farther to the right, in each row two lower.
static func standard() -> Dictionary:
	var anims: Dictionary = {}
	for m: String in MOVES:
		var frames: int = 2 if m == "idle" else 4
		var heads: Array = []
		for i: int in 8 * frames:
			heads.append([HEAD.x + i % frames, HEAD.y + 2.0 * (i / frames)])
		anims[m] = {"frames": float(frames), "head": heads}
	anims["idle"]["ticks"] = 12.0
	anims["run"]["dots_per_cycle"] = 144.0
	anims["sword"]["lands"] = 2.0
	return {"dots_per_tile": 64.0, "foot": [FOOT.x + 4.0, FOOT.y + 2.0], "top": 86.0, "rows": 8.0, "anims": anims}


static func square(n: String, kind: String, layers: Array, i: int, moves: Array[String] = MOVES, tone: Array = []) -> TallParts.Piece:
	var anims: Dictionary = {}
	for m: String in moves:
		var cells: Array = []
		for c: int in 8 * (2 if m == "idle" else 4):
			cells.append([0.0, 0.0, 10.0, 10.0, 114.0, 130.0])
		var by: Dictionary = {}
		for l: String in layers:
			by[l] = cells if not l.begins_with("back:") else cells.map(func(_c: Array) -> Array: return [])
		anims[m] = {"cells": by}
	return TallParts.made(picture(i), {"kind": kind, "layers": layers, "anims": anims, "tone": tone}, StringName(n), standard())


static func skin() -> TallParts.Piece:
	return square("skin", "skin", ["skin", "front:skin"], 0, MOVES, [[250, 200, 180], [200, 150, 130]])


static func hair() -> TallParts.Piece:
	var rows: Array = []
	for i: int in 8:
		rows.append([float(i), 0.0, 6.0, 6.0, -3.0, -8.0])
	return TallParts.made(picture(7), {"kind": "hair", "on": "head", "layers": ["hair:crown", "hair:long"], "cells": {"hair:crown": rows, "hair:long": rows}}, &"hair", standard())


static func face() -> TallParts.Piece:
	var rows: Array = []
	for i: int in 8:
		rows.append([0.0, 0.0, 6.0, 6.0, -3.0, -2.0] if i != 2 else [])
	return TallParts.made(picture(8), {"kind": "face", "on": "head", "layers": ["face"], "cells": {"face": rows}, "tone": [[240, 190, 140], [190, 140, 100]]}, &"face", standard())


func _check_made() -> void:
	var said: Dictionary = {"kind": "hat_full", "on": "head", "layers": ["hat"], "cells": {"hat": [[0.0, 0.0, 6.0, 6.0, 0.0, 0.0], [], [], [], [], [], [], []]}}
	check(TallParts.made(picture(1), said, &"fine", standard()) != null, "one that is as it should be")
	for wrong: Array in [["kind", "crown"], ["cells", {"hat": [[30.0, 0.0, 6.0, 6.0, 0.0, 0.0], [], [], [], [], [], [], []]}], ["cells", {}]]:
		var bad: Dictionary = said.duplicate()
		bad[wrong[0]] = wrong[1]
		check(TallParts.made(picture(1), bad, &"bad", standard()) == null, "%s: it is none" % [wrong])
	check(TallParts.made(null, said, &"bad", standard()) == null and TallParts.made(picture(1), said, &"bad", {}) == null, "nor one without a picture or a standard")
	var bald: Dictionary = {"kind": "skin", "layers": ["skin"], "anims": {"run": {"cells": {"skin": []}}}}
	check(TallParts.made(picture(1), bald, &"bad", standard()) == null, "nor a skin that does not stand")


## The layers to be seen of `c`, from the back to the front, and the colour of each.
static func seen(c: Character) -> Array:
	return c.tall.get_children().filter(func(s: Node) -> bool: return (s as Sprite2D).visible).map(func(s: Node) -> String: return str(s.name))


static func from(c: Character, l: String) -> Color:
	var s: Sprite2D = c.tall.parts[StringName(l)]
	return s.texture.get_image().get_pixel(0, 0)


func _put(c: Character, m: StringName, frame: int, side: int = Aim.Sector.SOUTH) -> void:
	c.tall.put(c.tall.sheet.moves[c.tall.sheet.shows(m)], frame, side, c.wields, Vector2.ZERO)


func _check_suit() -> void:
	var c: Character = add_node(Character.new()) as Character
	c.class_id = WHO
	c.animate = false
	c.be_tall(true)
	var own: TallSheet = TallSheet.of(WHO)
	check(c.tall.sheet == own, "without pieces it is his class's own sheet")
	c.first = dress(["skin", "face", "hair", "trousers"])
	c.put_on([])
	var suit: TallSheet = c.tall.sheet
	check(suit != own and TallParts.seen(c) == suit, "a suit of his own, and the same one whenever it is asked for")
	_put(c, &"run", 1)
	check_eq(seen(c), ["body", "face", "bottom", "hair_crown", "hair_long", "front_skin", "front_basic"], "his skin and what is over it, and his first weapon")
	check_eq([from(c, "body"), from(c, "bottom"), from(c, "hair.long"), from(c, "front:basic")].map(func(k: Color) -> int: return roundi(k.h * 10.0)), [0, 3, 7, 5], "each out of its own picture")
	var skin_paint: Material = c.tall.parts[&"body"].material
	check(skin_paint != null and c.tall.parts[&"front.skin"].material == skin_paint and c.tall.parts[&"bottom"].material == null, "the skin has the face's colour, and nothing else has")
	var std_foot: Vector2 = Vector2(FOOT.x + 4.0, FOOT.y + 2.0).floor()
	var row: int = TallSheet.ROWS_8[Aim.Sector.SOUTH]
	check_eq(c.tall.parts[&"hair.long"].position, HEAD + Vector2(1.0, 2.0 * row) + Vector2(-3.0, -8.0) - std_foot, "the hair is on the head, wherever that is in this frame")
	check_eq(c.tall.parts[&"hair.long"].region_rect.position.x, float(row), "in the picture of the way he looks")
	check_eq(c.tall.parts[&"bottom"].position, Vector2(114.0, 130.0) - std_foot, "and the rest where its cell says, from the feet of the pieces' own cell")
	_put(c, &"run", 1, Aim.Sector.NORTH)
	check(not seen(c).has("face"), "from behind he has no face")
	_put(c, &"walk", 3)
	check(seen(c).has("bottom") and c.tall.sheet.moves[&"walk"].frames == 4, "he walks as he runs")
	_put(c, &"dash", 0)
	check_eq([seen(c), roundi(from(c, "body").h * 10.0)], [["body"], 9], "what no piece has a picture of he does as his class's sheet has it")
	check(c.tall.parts[&"body"].material == null, "in its own colours")
	check_eq(c.tall.sheet.moves[&"sword"].lands, PackedInt32Array([2, 2, 2, 2, 2, 2, 2, 2]), "his blow lands when the standard says")
	c.wields = &"iron"
	c.put_on(dress(["armor_t1", "hat_t1"]))
	_put(c, &"sword", 2)
	check_eq(seen(c), ["body", "face", "bottom", "top", "hair_long", "hat", "front_skin", "front_top", "front_basic"], "in iron, and with a helmet: his crown is not seen")
	check_eq(roundi(from(c, "front:basic").h * 10.0), 6, "and an iron sword in his hand")
	_put(c, &"dash", 0)
	check_eq([seen(c), roundi(from(c, "front:iron").h * 10.0)], [["body", "front_iron"], 9], "where the class's sheet stands in it is with its own iron one")
	c.put_on(dress(["armor_rare"]))
	_put(c, &"run", 0)
	check(seen(c).has("top") and seen(c).has("hair_crown") and roundi(from(c, "top").h * 10.0) == 2, "a coat over it, and the helmet off")
	_put(c, &"sword", 0)
	check(not seen(c).has("top") and seen(c).has("bottom"), "it has no blow: he strikes without it")
	var before: Array[StringName] = c.first
	c.first = dress(["skin", "face", "hair", "skirts"])
	c.put_on(dress(["armor_rare"]))
	_put(c, &"run", 0)
	check(not seen(c).has("bottom_wide"), "under the coat his skirt has no width")
	_put(c, &"sword", 0)
	check(seen(c).has("bottom_wide"), "and where the coat is not seen, it hides nothing")
	c.first = before
	c.put_on(dress(["armor_t1", "hat_t1"]))
	var again: TallSheet = c.tall.sheet
	var other: Character = add_node(Character.new()) as Character
	other.class_id = WHO
	other.first = c.first
	other.wields = &"iron"
	other.put_on(dress(["armor_t1", "hat_t1"]))
	other.be_tall(true)
	check(other.tall.sheet == again, "two in the same have one between them")
	c.wields = TallSheet.NONE
	c.put_on([])
	_put(c, &"run", 0)
	check(not seen(c).has("front_basic"), "an empty hand")
	c.first = []
	c.put_on([])
	check(c.tall.sheet == own and c.pieces.is_empty(), "and all of it off again: his class's own")
	for n: Character in [c, other] as Array[Character]:
		n.get_parent().remove_child(n)
		n.free()


## A class whose own sheet has five rows, and is mirrored: its pieces have eight, and are not.
func _check_rows() -> void:
	var c: Character = add_node(Character.new()) as Character
	c.class_id = "cleric"
	c.animate = false
	c.first = dress(["skin", "hair"])
	c.put_on([])
	c.be_tall(true)
	_put(c, &"run", 0, Aim.Sector.WEST)
	check(c.tall.scale.x > 0.0 and c.tall.parts[&"hair.long"].region_rect.position.x == float(TallSheet.ROWS_8[Aim.Sector.WEST]), "to the left she has pictures of her own")
	_put(c, &"dash", 0, Aim.Sector.WEST)
	check(c.tall.scale.x < 0.0, "and in what her class's sheet has she is mirrored, as ever")
	c.get_parent().remove_child(c)
	c.free()


## As he plays: what he wears and holds is seen on him at once, and his figure is not stood up anew for it.
func _check_world() -> void:
	var kind: int = Village.new_kind
	Village.new_kind = Village.Kind.RIVER
	var main: Main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Main
	main.save_flags = CliOptions.parse(PackedStringArray(["--no-save", "--map=new", "--class=" + WHO, "--test-no-spawns", "--test-no-creatures", "--look=ma"]))
	add_node(main)
	await await_frames(2)
	TallParts.first = dress(["skin", "face", "hair", "trousers"])  # what --test-parts does
	var view: View3D = View3D.new(main)
	main.add_child(view)
	await await_frames(6)
	var p: Player = main.player
	if check(p.character.tall != null and p.character.tall.sheet != TallSheet.of(WHO), "he is put together as he stands there"):
		var him: int = p.character.tall.get_instance_id()
		p.inventory.armor = ItemStack.new(&"armor_t1", 1, ItemDB.Grade.NONE)
		p.inventory.worn[0] = ItemStack.new(&"hat_t1", 1, ItemDB.Grade.NONE)
		p.inventory.slots[p.inventory.selected] = ItemStack.new(&"sword_t1", 1, ItemDB.Grade.NONE)
		await await_frames(4)
		check_eq(p.character.dress, "skin,face,hair,trousers,mail,helm,broad", "in what he put on")
		check(p.character.tall.get_instance_id() == him and view.cards._of[p].walks == p.character.tall.body(), "the same figure, and his card knows its body")
		await await_frames(4)
		check_eq(p.character.tall.get_instance_id(), him, "and it stays")
	TallParts.first = []
	main.remove_child(view)
	view.free()
	main.get_parent().remove_child(main)
	main.free()
	Village.new_kind = kind
	MapCam.asked = false
	MapCam.use(MapCam.OLD)
