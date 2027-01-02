class_name ItemStack
extends RefCounted
## Some of one item in one inventory slot: id, count (1..stack_max) and grade (ItemDB.Grade).
## M7a: `durability` = the points an item with durability has left (ItemDB.ItemDef.durability is its full value: the
## tier-1 gear, Config.GEAR_DURABILITY; 0 for every other item). Such items stack one to a slot, so stacks never mix
## two durabilities. M7c: the inventory message carries it (u16 after an item with durability).

var id: StringName
var count: int
var grade: int
var durability: int = 0
## The uses it does not wear for after a good blow at the anvil (Hammer, Gear.use_wear): 0..Config.HAMMER_KEEPS. format-29: the bag's slot on the
## wire, a chest's cell and the character file carry it (a drop does not; whether a move into a chest keeps it is Storage's rule).
var tempered: int = 0
## format-29 (docs/design/format.md "새김"): what is cut into a piece. `rune` 0 = none, 1..RUNE_MAX (a number this build has no rule for is
## carried as it is); `element2`, a second element, 0 = none, 1..3 = Element.ALL's order. Only an item with durability has either or tempered
## uses. The runes from 1 up are the elites' talents (Talents, whose numbers those are); no rule reads a second element yet.
var rune: int = 0
var element2: int = 0
## The rune stone set into it (RuneStone), 0 = none, 1..STONE_MAX (one this build has no rule for is carried as it is).
var stone: int = 0
## Its last use went by without wearing it (RuneStone.spares). Not in the files, nor on the wire.
var spared: bool = false

const RUNE_MAX: int = 15
const ELEMENT2_MAX: int = 3
const STONE_MAX: int = 3


## `p_durability` -1 = full (the item's ItemDef.durability).
func _init(p_id: StringName, p_count: int, p_grade: int, p_durability: int = -1) -> void:
	id = p_id
	count = p_count
	grade = p_grade
	var full: int = max_durability()
	durability = full if p_durability < 0 else clampi(p_durability, 0, full)


func def() -> ItemDB.ItemDef:
	return ItemDB.get_def(id)


func max_count() -> int:
	var d: ItemDB.ItemDef = def()
	return d.stack_max if d != null else 1


## M7a: the item's full durability (0 = it has none).
func max_durability() -> int:
	var d: ItemDB.ItemDef = def()
	return d.durability if d != null else 0


## M7a: the item has durability and less than full.
func worn() -> bool:
	return max_durability() > 0 and durability < max_durability()


## M7a: the item has durability and none left.
func broken() -> bool:
	return max_durability() > 0 and durability <= 0


## More of `p_id` at `p_grade` may join this stack (same item and grade).
func same_kind(p_id: StringName, p_grade: int) -> bool:
	return id == p_id and grade == p_grade


func room() -> int:
	return max_count() - count


func copy() -> ItemStack:
	var c: ItemStack = ItemStack.new(id, count, grade, durability)
	c.tempered = tempered
	c.rune = rune
	c.element2 = element2
	c.stone = stone
	return c


## `n` of this stack as a stack of its own, all else as it is (grade, durability, inscription, tempered uses).
func part(n: int) -> ItemStack:
	var c: ItemStack = copy()
	c.count = n
	return c


## format-29: the inscription as the wire and the files carry it, one byte: bits 0-3 the rune, 4-5 the second element, 6-7 the rune stone.
func inscription() -> int:
	return clampi(rune, 0, RUNE_MAX) | (clampi(element2, 0, ELEMENT2_MAX) << 4) | (clampi(stone, 0, STONE_MAX) << 6)


## format-29: the tempered uses as the wire and the files carry them, one byte (a writer never sends more than a reader takes).
func tempered_byte() -> int:
	return clampi(tempered, 0, Config.HAMMER_KEEPS)


## Takes the inscription from its byte (one marks_refusal passes).
func inscribe(byte: int) -> void:
	rune = byte & 0x0f
	element2 = (byte >> 4) & 0x03
	stone = (byte >> 6) & 0x03


## The second element's name (Element.ALL), &"" for none.
func element2_name() -> StringName:
	return Element.ALL[element2 - 1] if element2 >= 1 and element2 <= Element.ALL.size() else &""


## Whether it carries anything of format-29's cells (an inscription or tempered uses): false for every item that does not wear.
func marked() -> bool:
	return rune != 0 or element2 != 0 or stone != 0 or tempered != 0


## format-29: why inscription byte `byte` and `uses` tempered uses may not be on an item of `def` ("" = they may; the wire and a chest's cell
## refuse on it): either on an item that does not wear (its kind: a broken piece still wears), more uses than
## Config.HAMMER_KEEPS (a world file and a character file cut that to the most, with a fit note, before this is asked).
static func marks_refusal(def: ItemDB.ItemDef, byte: int, uses: int) -> String:
	if def == null:
		return "no item"
	if def.durability <= 0 and (byte != 0 or uses != 0):
		return "%s does not wear: it has no inscription and no tempered uses (%d, %d)" % [def.id, byte, uses]
	if uses < 0 or uses > Config.HAMMER_KEEPS:
		return "%s tempered %d, at most %d" % [def.id, uses, Config.HAMMER_KEEPS]
	return ""


func _to_string() -> String:
	var dur: String = "" if max_durability() <= 0 or not worn() else " [%d/%d]" % [durability, max_durability()]
	var marks: String = ("" if rune == 0 else " rune=%d" % rune) + ("" if element2 == 0 else " element2=%d" % element2) + ("" if stone == 0 else " stone=%d" % stone) \
		+ ("" if tempered == 0 else " tempered=%d" % tempered)
	return "%s x%d%s%s%s" % [id, count, "" if grade == ItemDB.Grade.NONE else " (%s)" % ItemDB.GRADE_NAMES[grade], dur, marks]
