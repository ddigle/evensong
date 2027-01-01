class_name Renown
extends RefCounted
## What the village's people know of what the player carries (docs/design/life.md "발굴", ○): the name his weapon goes by (Vow), its gleam, his first silver weapon,
## the rare armour he has on. What is new since the last look each who has a word for it (NamesKo.VILLAGER_RENOWN) says once, at the next talk or as he says
## hello (VillagerTalk.Visit.tells_of_arms), one such word a day; a name that was there before only now and then, as the other old things (Visit._notice).
## Nothing is stored or sent: of each player his own machine knows. Only of what he has with him: a weapon given away or left in a chest is not spoken of, nor
## a name while his weapon goes by another.

## The kinds: a vow kept (a boss's, the tomb's), the days' vows, begun again with empty hands, first done in iron; and what is no deed.
const VOW: StringName = &"vow"
const DAY: StringName = &"day"
const AFRESH: StringName = &"afresh"
const FIRST: StringName = &"first"
const GLEAM: StringName = &"gleam"
const SILVER: StringName = &"silver"
const RARE: StringName = &"rare"
const RARE_ARMOR: StringName = &"armor_rare"

var _vow: Vow
var _class: String = ""
## All there was at any look (a name by its id, a gleam by its name's: _gleam), and whether the bag was among it yet.
var _had: Dictionary[StringName, bool] = {}
var _bag_seen: bool = false
## What each has not spoken of yet, the newest last, and the day each last spoke of any of it.
var _news: Dictionary[StringName, Array] = {}
var _told: Dictionary[StringName, int] = {}


## Looks at `inv` (null: not there yet) and the names of `vow`, those of `class_id`. What is there at the first look is no news, nor what another character has.
func mind(vow: Vow, class_id: String, inv: Inventory) -> void:
	if vow == null:
		return
	var first: bool = vow != _vow or class_id != _class
	if first:
		_vow = vow
		_class = class_id
		_bag_seen = false
		_had.clear()
		_news.clear()
	for id: StringName in vow.known():
		_comes(id, kind_of(id), first)
	for id: StringName in vow.gleams:
		_comes(_gleam(id), GLEAM, first)
	if inv == null:
		return
	for kind: StringName in [SILVER, RARE] as Array[StringName]:
		if _bears(kind, inv) != null:
			_comes(kind, kind, not _bag_seen)
	_bag_seen = true


func _comes(key: StringName, kind: StringName, old: bool) -> void:
	if _had.has(key):
		return
	_had[key] = true
	if old:
		return
	for who: StringName in NamesKo.VILLAGER_RENOWN:
		if NamesKo.VILLAGER_RENOWN[who].has(kind):
			var news: Array = _news.get_or_add(who, [])
			news.append(key)


## What `who` says on day `day` of something new that is in `inv` ("": nothing).
func tells(who: StringName, inv: Inventory, day: int) -> String:
	if _vow == null or inv == null or _told.get(who, -1) == day:
		return ""
	var news: Array = _news.get(who, [])
	for i: int in range(news.size() - 1, -1, -1):
		var key: StringName = news[i]
		var line: String = _line(who, key, inv)
		if not line.is_empty():
			news.remove_at(i)
			_told[who] = day
			return line
	return ""


## The line `who` has on the name a weapon of his goes by, the first of those he has with him, whenever he got it ("": none).
func of_old(who: StringName, inv: Inventory) -> String:
	if _vow == null or inv == null:
		return ""
	for s: ItemStack in Gear.all_of(inv):
		var id: StringName = _vow.goes_by(s.id, _class) if s != null else &""
		var line: String = _line(who, id, inv) if not id.is_empty() else ""
		if not line.is_empty():
			return line
	return ""


func _line(who: StringName, key: StringName, inv: Inventory) -> String:
	var s: ItemStack = _bears(key, inv)
	var kind: StringName = kind_of(key)
	var lines: Dictionary = NamesKo.VILLAGER_RENOWN.get(who, {})
	if s == null or not lines.has(kind):
		return ""
	return str(lines[kind]).format({"weapon": NamesKo.item_of_deed(Element.plain(s.id), s.grade, _vow.goes_by(s.id, _class), _class)})


## The stack in `inv` that `key` is true of now (null: none).
func _bears(key: StringName, inv: Inventory) -> ItemStack:
	for s: ItemStack in (Gear.wearing(inv) if key == RARE else Gear.all_of(inv)):
		if s == null:
			continue
		var id: StringName = _vow.goes_by(s.id, _class)
		if key == RARE and Element.plain(s.id) == RARE_ARMOR or key == SILVER and Vow.is_silver(s.id, _class) \
				or not id.is_empty() and (key == id or key == _gleam(id) and _vow.gleams_on(s.id, _class) and Vow.is_silver(s.id, _class)):
			return s
	return null


static func _gleam(id: StringName) -> StringName:
	return StringName("gleam_" + String(id))


## The kind of `key`: a name's by what it was given for.
static func kind_of(key: StringName) -> StringName:
	if key in [SILVER, RARE]:
		return key
	if String(key).begins_with("gleam_"):
		return GLEAM
	if Config.FIRST_NAMES.has(key):
		return FIRST
	if Config.AFRESH_NAMES.has(key):
		return AFRESH
	return DAY if Config.DAY_NAMES.values().has(key) else VOW
