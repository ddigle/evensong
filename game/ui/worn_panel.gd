class_name WornPanel
extends Node2D
## "내 장비" (docs/design/gear.md): beside the open bag, over the skill row, what the player fights with and wears, and what it comes to: the damage
## and the defence with everything that adds to them, one real blow before and after, what a death would wear. Read only, every number from the
## rules' own functions (Gear, Collection, Element). View only: nothing is saved or sent. What is worn is slots (Look), the hat's and the top's
## till there are pieces for the others, each read on its card; a click takes it off (Hud, Main.unequip_armor).

const WIDTH: int = InfoCard.WIDTH
## IMPL layout (view px): inside the frame, the title's row, a piece's row (its slot beside two lines of text).
const PAD: int = 4
const HEADER: int = 16
const PIECE: int = 25
const NAME_ROOM: int = WIDTH - 2 * PAD - Hud.SLOT - 4 - InfoCard.RIM
## The parts as they are shown, from head to foot (not the order they are saved and sent in, whose first is the top), by their names in the character's file (docs/design/format.md; "armor" is the top).
const PARTS: Array[StringName] = [&"hat", &"armor", &"gloves", &"bottom", &"shoes", &"cloak"]
## How several parts are shown (○, docs/design/gear.md): six icons in a line and their sum under them, or each beside its name and defence, two in
## a row, which leaves no room for what a death wears.
enum Look { LINE, NAMED }
## IMPL: the slots' steps in either (view px).
const LINE_STEP: Vector2i = Vector2i(23, 22)
const NAMED_STEP: Vector2i = Vector2i(71, 20)
## What makes an outline (UiText.DIM) as bright as the words (UiText.INK): lent.
const LENT: Color = Color(UiText.INK.r / UiText.DIM.r, UiText.INK.g / UiText.DIM.g, UiText.INK.b / UiText.DIM.b)

var rect: Rect2i = Rect2i()
var _weapon: ItemStack = null
var _lines: Array[Array] = []
var _who: Player = null
var _seen: String = ""
var _worn: Dictionary[StringName, ItemStack] = {}
## The deeds the weapon may go by (Hud.vow).
var vow: Vow = Vow.new()
## What gives the weapon in the row its next name (Hud.next_for), and the vow he holds here (Hud.held_vow).
var next_deed: StringName = &""
var held_vow: StringName = &""
## What a piece on him does to it (Hud.vow_mark).
var vow_mark: Callable = func(_s: ItemStack) -> String: return ""
## --test-gear=slots...: parts there are no slots for yet (worn_of's place), what each would add to the defence, and the look.
var test_worn: Dictionary[StringName, ItemStack] = {}
var test_defence: Dictionary[StringName, int] = {}
var look: Look = Look.NAMED


func _init() -> void:
	name = &"WornPanel"
	visible = false


## Shows `p`'s, its bottom right at `at`, with what a death wears when `death` (Hud: there is room for it whatever is on).
func show_for(p: Player, at: Vector2i, death: bool) -> void:
	_who = p
	_worn = worn_of(p) if test_worn.is_empty() else test_worn
	_weapon = weapon(p)
	_lines = rows(p)
	var dying: Array[Array] = []
	if death:
		dying = death_rows(p, _weapon)
	var h: int = 2 * PAD + HEADER + PIECE + slots_height(look, shown().size())
	var room: int = (at.y - Hud.notes_end() - h) / UiText.LINE
	_lines = _lines.slice(0, room)
	if _lines.size() + dying.size() > room:
		dying.clear()  # whole or not at all
	_lines.append_array(dying)
	h += _lines.size() * UiText.LINE
	rect = Rect2i(at - Vector2i(WIDTH, h), Vector2i(WIDTH, h))
	visible = true
	var key: String = "%s|%s|%s|%s|%s" % [rect, _lines, Pad.on, goes_by(_weapon), run_said()] + ("*" if vow.gleams.has(goes_by(_weapon)) else "")
	for s: ItemStack in [_weapon] + _worn.values():
		key += "|" + ("" if s == null else "%s %d %d %s" % [s.id, s.durability, s.tempered, said(p, s) + marked(s)])
	if key != _seen:
		_seen = key
		queue_redraw()


func marked(s: ItemStack) -> String:
	return vow_mark.call(s)


func hide_panel() -> void:
	visible = false
	_who = null
	_seen = ""


## What is worn, by part (null: nothing there): the top and the hat, and of the parts nothing is made for yet what is on.
static func worn_of(p: Player) -> Dictionary[StringName, ItemStack]:
	var out: Dictionary[StringName, ItemStack] = {}
	for part: int in Gear.PARTS.size():
		if part <= Gear.PART_HAT or p.inventory.piece(part) != null:
			out[Gear.PARTS[part]] = p.inventory.piece(part)
	return out


## Beside the title, while he is in a world he began in with empty hands (Afresh): which day it is. Said nowhere else.
func run_said() -> String:
	if vow.afresh.is_empty() or _who == null or _who.data == null or _who.data.progress == null:
		return ""
	return NamesKo.AFRESH_NOW.format({"n": _who.data.progress.day})


## The parts there is a place for, in PARTS' order.
func shown() -> Array[StringName]:
	return PARTS.filter(func(part: StringName) -> bool: return _worn.has(part))


static func slots_height(how: Look, n: int) -> int:
	return LINE_STEP.y if how == Look.LINE else ceili(n / 2.0) * NAMED_STEP.y


## Slot `i` in a panel at `panel`, under the weapon's row.
static func slot_rect(panel: Rect2i, how: Look, i: int) -> Rect2i:
	var step: Vector2i = Vector2i(i, 0) * LINE_STEP if how == Look.LINE else Vector2i(i % 2, i / 2) * NAMED_STEP
	return Rect2i(panel.position + Vector2i(PAD, PAD + HEADER + PIECE + 1) + step, Vector2i(Hud.SLOT, Hud.SLOT))


## The parts' slots a pointer or the controller can stand on, in shown()'s order (none: the panel is not shown).
func slots() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for i: int in (shown().size() if visible else 0):
		out.append(slot_rect(rect, look, i))
	return out


## The weapon's row, where it goes by a deed's name or may have its first yet, or a vow is held (no area: none of these): its card tells of them, a click takes
## the next name.
func named() -> Rect2i:
	if not visible or _who == null:
		return Rect2i()
	var tells: bool = not held_vow.is_empty() or _weapon != null and (not goes_by(_weapon).is_empty() or not InfoCard.next_name(_weapon.id, _who.class_id(), next_deed).is_empty())
	if not tells:
		return Rect2i()
	return Rect2i(rect.position + Vector2i(PAD - 1, PAD + HEADER - 1), Vector2i(WIDTH - 2 * PAD + 2, PIECE))


## The deed `s` goes by (&"": none).
## Whether the name `s` goes by has its gleam, which only a silver one shows.
func gleams(s: ItemStack) -> bool:
	return s != null and _who != null and Vow.is_silver(s.id, _who.class_id()) and vow.gleams_on(s.id, _who.class_id())


func goes_by(s: ItemStack) -> StringName:
	return vow.goes_by(s.id, _who.class_id()) if s != null and _who != null else &""


## The weapon's name in its row, by its deed; without its element, which the icon shows too, where both have no room, and the longest one
## ("지도자를 꺾은 강화지팡이") as the circle's row writes it.
func called(s: ItemStack) -> String:
	var by: StringName = goes_by(s)
	var whole: String = NamesKo.item_of_deed(s.id, s.grade, by, _who.class_id())
	if by.is_empty() or UiText.width(whole) <= NAME_ROOM:
		return whole
	var plain: String = NamesKo.item(Element.plain(s.id), s.grade)
	whole = NamesKo.item_of_deed(Element.plain(s.id), s.grade, by, _who.class_id())
	return whole if UiText.width(whole) <= NAME_ROOM else whole.trim_suffix(plain) + plain.replace(" ", "")


## The part whose slot is at view px `point` (&"": none).
func part_at(point: Vector2) -> StringName:
	var i: int = slots().find_custom(func(r: Rect2i) -> bool: return Rect2(r).has_point(point))
	return shown()[i] if i >= 0 else &""


func worn_at_part(part: StringName) -> ItemStack:
	return _worn.get(part)


func part_defence(part: StringName) -> int:
	var s: ItemStack = _worn.get(part)
	return 0 if s == null else test_defence.get(part, 0) if not test_worn.is_empty() else Gear.defence_of(s)


## The card of part `part`: the piece's own, as the slot beside the hotbar's; nothing on: what goes there.
func part_card(part: StringName) -> InfoCard.Content:
	var s: ItemStack = _worn.get(part)
	if test_worn.is_empty():
		return InfoCard.of_armor(s, "", _who.inventory) if s != null else InfoCard.of_bare(part, _who.inventory)
	var c: InfoCard.Content = InfoCard.Content.new(NamesKo.PARTS[part] + (" 칸" if s == null else ""), s.id if s != null and not lent(part) else &"")
	c.picture = ItemIcons.outline_of(part) if lent(part) else null
	if s == null:
		c.line(NamesKo.PART_EMPTY, UiText.DIM)
	elif part_defence(part) > 0:
		c.line(NamesKo.part_defence(part_defence(part)))
		c.line(InfoCard._left_line(s), UiText.DIM)
	return c


## The weapon in hand (none: the one X takes, Main.weapon_slot, then the one a death would wear, in the bag; null: no weapon at all).
static func weapon(p: Player) -> ItemStack:
	var inv: Inventory = p.inventory
	var hand: ItemStack = inv.stack_at(inv.selected)
	if hand == null or Combat.attack_for(hand.id) == null:
		hand = inv.stack_at(Main.weapon_slot(inv, p.class_id()))
	if hand == null:
		for s: ItemStack in Gear.in_use(inv, p.class_id()):
			if not Gear.is_armor(s.id):
				hand = s
	return hand


## The second line of piece `s`: what it does now, and its durability left.
static func said(p: Player, s: ItemStack) -> String:
	var does: String = "방어 %d" % Gear.defence_of(s) if Gear.is_armor(s.id) else "피해 %d" % InfoCard._damage(s, p)
	return does if s.max_durability() <= 0 else "%s · 내구 %d/%d" % [does, s.durability, s.max_durability()]


## What it comes to, as [text, colour] a row: the defence, a heretic's knife as it lands (and a crossbow's bolt when an element worn tells them
## apart; what it adds stands there, it is of that hit alone).
static func rows(p: Player) -> Array[Array]:
	var inv: Inventory = p.inventory
	var out: Array[Array] = []
	var shared: int = Collection.defence_bonus(p.data)
	out.append([NamesKo.worn_sum(Gear.defence(inv), shared), UiText.INK])
	var knife: String = _hit(NamesKo.WORN_STRUCK.format({"of": NamesKo.WORN_KNIFE}), &"knife", inv, shared, Element.Hit.BLOW)
	if UiText.width(knife) > WIDTH - 2 * PAD - InfoCard.RIM:
		knife = _hit(NamesKo.WORN_KNIFE, &"knife", inv, shared, Element.Hit.BLOW)
	out.append([knife, UiText.INK])
	if Element.guard(inv, Element.Hit.SHOT) != Element.guard(inv, Element.Hit.BLOW):
		out.append([_hit(NamesKo.WORN_SHOT, &"crossbow", inv, shared, Element.Hit.SHOT), UiText.INK])
	return out


## What a death would wear (Gear.in_use), what is worn in one word; `shown`: the weapon the panel shows.
static func death_rows(p: Player, shown: ItemStack) -> Array[Array]:
	var inv: Inventory = p.inventory
	var out: Array[Array] = []
	var names: PackedStringArray = []
	var other: bool = false
	for s: ItemStack in Gear.in_use(inv, p.class_id()):
		if s.max_durability() <= 0 or s.durability <= 0:
			continue
		if not Gear.is_armor(s.id):
			names.append(NamesKo.item(Element.plain(s.id)))
			other = s != shown
		elif not names.has(NamesKo.WORN_ALL):
			names.append(NamesKo.WORN_ALL)
	if other and names.size() > 1:
		names.reverse()  # the armour on before the weapon only carried, which the word is of
	if not names.is_empty():
		for row: String in UiText.wrap(NamesKo.worn_death(names, other), WIDTH - 2 * PAD - InfoCard.RIM):
			out.append([row, UiText.DIM])
	return out


## The blow of heretic kind `kind`, named `of`.
static func _hit(of: String, kind: StringName, inv: Inventory, shared: int, how: Element.Hit) -> String:
	var amount: int = Config.HERETIC_KINDS[kind]["damage"]
	var more: int = Element.guard(inv, how)
	var half: bool = Gear.defence(inv) + shared + more > amount * Config.ARMOR_MAX_CUT_PCT / 100
	return NamesKo.worn_hit(of, amount, Gear.after_armor(amount, inv, shared + more), Element.guarding(inv, how), more, half)


func _draw() -> void:
	if _who == null or not is_instance_valid(_who):
		return
	draw_rect(Rect2(rect), Color(Hud.FILL, 0.94))
	_frame(rect, Hud.FRAME_DARK)
	_frame(rect.grow(-1), Hud.FRAME)
	var at: Vector2i = rect.position + Vector2i(PAD, PAD)
	UiText.draw(self, at, NamesKo.WORN_TITLE, UiText.GOLD)
	var run: String = run_said()
	if not run.is_empty():
		UiText.draw(self, at + Vector2i(rect.size.x - 2 * PAD - InfoCard.RIM - UiText.width(run), 0), run, UiText.DIM)
	draw_rect(Rect2(at.x, at.y + HEADER - 3, rect.size.x - 2 * PAD, 1), Hud.SELECT_INNER)
	at.y += HEADER
	_piece(at, _weapon)
	at.y += PIECE
	for i: int in shown().size():
		_slot(slot_rect(rect, look, i), shown()[i])
	at.y += slots_height(look, shown().size())
	for row: Array in _lines:
		var text: String = row[0]
		var color: Color = row[1]
		UiText.draw(self, at, text, color)
		at.y += UiText.LINE


## What part `part`'s slot shows: the icon of what is worn there, or the part's outline.
func picture(part: StringName) -> Texture2D:
	var s: ItemStack = _worn.get(part)
	return ItemIcons.texture_for(s.id) if s != null and not lent(part) else ItemIcons.outline_of(part)


## Whether a scene (test_worn) has a piece on part `part` that is no item yet: an armour's stack stands for it, and the part's outline, bright, for its
## icon. A second armour's icon there read as two armours on.
func lent(part: StringName) -> bool:
	var s: ItemStack = test_worn.get(part)
	return s != null and Gear.part_of(s.id) != Gear.PARTS.find(part)


## What picture(part) is drawn through.
func shade(part: StringName) -> Color:
	return LENT if lent(part) else Color.WHITE


## Part `part`'s slot at `r`.
func _slot(r: Rect2i, part: StringName) -> void:
	var s: ItemStack = _worn.get(part)
	draw_rect(Rect2(r), Hud.FILL)
	_frame(r, Hud.FRAME_DARK)
	_frame(r.grow(-1), Hud.FRAME)
	var tex: Texture2D = picture(part)
	if tex != null:
		draw_texture(tex, Vector2(r.position + Vector2i.ONE), shade(part))
	if s != null:
		if s.worn():
			Hud.draw_durability(self, r.position, s.durability, s.max_durability())
		else:
			Hud.draw_tempered(self, r.position, s)
		if not marked(s).is_empty():
			Hud.draw_breaks(self, r.position)
	if look == Look.NAMED:
		var n: int = part_defence(part)
		UiText.draw(self, Vector2i(r.end.x + 3, r.position.y + 3), NamesKo.PARTS[part] + (" +%d" % n if n > 0 else ""), UiText.DIM if s == null else UiText.INK)


## Weapon `s` with its row's top left at `at`: its slot, its name, what it does.
func _piece(at: Vector2i, s: ItemStack) -> void:
	var slot: Rect2i = Rect2i(at + Vector2i(0, 3), Vector2i(Hud.SLOT, Hud.SLOT))
	draw_rect(Rect2(slot), Hud.FILL)
	_frame(slot, Hud.FRAME_DARK)
	_frame(slot.grow(-1), Hud.FRAME)
	var x: int = at.x + Hud.SLOT + 4
	if s == null:
		UiText.draw(self, Vector2i(x, at.y + 6), NamesKo.WORN_NO_WEAPON, UiText.DIM)
		return
	var tex: Texture2D = ItemIcons.texture_for(s.id)
	if tex != null:
		draw_texture(tex, Vector2(slot.position + Vector2i.ONE))
	if s.worn():
		Hud.draw_durability(self, slot.position, s.durability, s.max_durability())
	else:
		Hud.draw_tempered(self, slot.position, s)
	if not marked(s).is_empty():
		Hud.draw_breaks(self, slot.position)
	UiText.draw(self, Vector2i(x, at.y), called(s), UiText.INK if goes_by(s).is_empty() else Vow.gleam(goes_by(s)) if gleams(s) else UiText.GOLD)
	UiText.draw(self, Vector2i(x, at.y + UiText.LINE), said(_who, s), InfoCard.BAD if s.max_durability() > 0 and InfoCard._low(s) else UiText.DIM)


func _frame(r: Rect2i, color: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), color)
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), color)
