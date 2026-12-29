class_name WornPanel
extends Node2D
## "내 장비" (docs/design/gear.md): beside the open bag, over the skill row, what the player fights with and wears, and what it comes to: the damage
## and the defence with everything that adds to them, one real blow before and after, what a death would wear. Read only, every number from the
## rules' own functions (Gear, Collection, Element). View only: nothing is saved or sent. One part worn (worn_of, today's armour) is a row like the
## weapon's; more are slots (Look), each read on its card: six such rows do not fit (docs/design/gear.md).

const WIDTH: int = InfoCard.WIDTH
## IMPL layout (view px): inside the frame, the title's row, a piece's row (its slot beside two lines of text).
const PAD: int = 4
const HEADER: int = 16
const PIECE: int = 25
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
var _pieces: Array[ItemStack] = []
var _lines: Array[Array] = []
var _who: Player = null
var _seen: String = ""
var _worn: Dictionary[StringName, ItemStack] = {}
## --test-gear=slots...: parts there are no slots for yet (worn_of's place), what each would add to the defence, and the look.
var test_worn: Dictionary[StringName, ItemStack] = {}
var test_defence: Dictionary[StringName, int] = {}
var look: Look = Look.LINE


func _init() -> void:
	name = &"WornPanel"
	visible = false


## Shows `p`'s, its bottom right at `at`, with what a death wears when `death` (Hud: there is room for it whatever is on).
func show_for(p: Player, at: Vector2i, death: bool) -> void:
	_who = p
	_worn = worn_of(p) if test_worn.is_empty() else test_worn
	_pieces = pieces(p)
	_lines = rows(p, many())
	var dying: Array[Array] = []
	if death:
		dying = death_rows(p, _pieces[0], many())
	var h: int = 0
	if many():
		_pieces.resize(1)
		h = height(0, 1) + slots_height(look, shown().size())
		var room: int = (at.y - Hud.notes_end() - h) / UiText.LINE
		_lines = _lines.slice(0, room)
		if _lines.size() + dying.size() > room:
			dying.clear()  # whole or not at all
	_lines.append_array(dying)
	h = h + _lines.size() * UiText.LINE if many() else height(_lines.size(), _pieces.size())
	rect = Rect2i(at - Vector2i(WIDTH, h), Vector2i(WIDTH, h))
	visible = true
	var key: String = "%s|%s|%s" % [rect, _lines, Pad.on]
	for s: ItemStack in _pieces + (_worn.values() if many() else []):
		key += "|" + ("" if s == null else "%s %d %d %s" % [s.id, s.durability, s.tempered, said(p, s)])
	if key != _seen:
		_seen = key
		queue_redraw()


func hide_panel() -> void:
	visible = false
	_who = null
	_seen = ""


## What is worn, by part (null: nothing there).
static func worn_of(p: Player) -> Dictionary[StringName, ItemStack]:
	var out: Dictionary[StringName, ItemStack] = {&"armor": p.inventory.armor}
	for part: int in range(Gear.PART_HAT, Gear.PARTS.size()):
		if p.inventory.piece(part) != null:
			out[Gear.PARTS[part]] = p.inventory.piece(part)
	return out


## Whether the parts are slots here, not the one row.
func many() -> bool:
	return _worn.size() > 1


## The parts there is a place for, in PARTS' order.
func shown() -> Array[StringName]:
	return PARTS.filter(func(part: StringName) -> bool: return _worn.has(part))


static func slots_height(how: Look, n: int) -> int:
	return LINE_STEP.y if how == Look.LINE else ceili(n / 2.0) * NAMED_STEP.y


## Slot `i` in a panel at `panel`, under the weapon's row.
static func slot_rect(panel: Rect2i, how: Look, i: int) -> Rect2i:
	var step: Vector2i = Vector2i(i, 0) * LINE_STEP if how == Look.LINE else Vector2i(i % 2, i / 2) * NAMED_STEP
	return Rect2i(panel.position + Vector2i(PAD, PAD + HEADER + PIECE + 1) + step, Vector2i(Hud.SLOT, Hud.SLOT))


## The parts' slots a pointer or the controller can stand on, in shown()'s order (none: no such slots here, or the panel is not shown).
func slots() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for i: int in (shown().size() if visible and many() else 0):
		out.append(slot_rect(rect, look, i))
	return out


## The part whose slot is at view px `point` (&"": none).
func part_at(point: Vector2) -> StringName:
	var i: int = slots().find_custom(func(r: Rect2i) -> bool: return Rect2(r).has_point(point))
	return shown()[i] if i >= 0 else &""


func part_defence(part: StringName) -> int:
	var s: ItemStack = _worn.get(part)
	return 0 if s == null else test_defence.get(part, 0) if not test_worn.is_empty() else Gear.defence_of(s)


## The card of part `part`: its own numbers. Nothing of a click: none does anything here yet.
func part_card(part: StringName) -> InfoCard.Content:
	var s: ItemStack = _worn.get(part)
	var c: InfoCard.Content = InfoCard.Content.new(NamesKo.PARTS[part] + (" 칸" if s == null else ""), s.id if s != null and not lent(part) else &"")
	c.picture = ItemIcons.outline_of(part) if lent(part) else null
	if s == null:
		c.line(NamesKo.PART_EMPTY, UiText.DIM)
	elif part_defence(part) > 0:
		c.line(NamesKo.part_defence(part_defence(part)))
		c.line(InfoCard._left_line(s), UiText.DIM)
	return c


static func height(lines: int, parts: int) -> int:
	return 2 * PAD + HEADER + parts * PIECE + lines * UiText.LINE


## The weapon in hand (none: the one X takes, Main.weapon_slot, then the one a death would wear, in the bag; null: no weapon at all), then the
## armour worn (null: none).
static func pieces(p: Player) -> Array[ItemStack]:
	var inv: Inventory = p.inventory
	var hand: ItemStack = inv.stack_at(inv.selected)
	if hand == null or Combat.attack_for(hand.id) == null:
		hand = inv.stack_at(Main.weapon_slot(inv, p.class_id()))
	if hand == null:
		for s: ItemStack in Gear.in_use(inv, p.class_id()):
			if s != inv.armor:
				hand = s
	return [hand, inv.armor]


## The second line of piece `s`: what it does now, and its durability left.
static func said(p: Player, s: ItemStack) -> String:
	var does: String = "방어 %d" % Gear.defence_of(s) if Gear.is_armor(s.id) else "피해 %d" % InfoCard._damage(s, p)
	return does if s.max_durability() <= 0 else "%s · 내구 %d/%d" % [does, s.durability, s.max_durability()]


## What it comes to, as [text, colour] a row: the defence when the collection adds to the armour's, a heretic's knife as it lands (and a
## crossbow's bolt when the armour's element tells them apart; what it adds stands there, it is of that hit alone).
static func rows(p: Player, sum: bool = false) -> Array[Array]:
	var inv: Inventory = p.inventory
	var out: Array[Array] = []
	var shared: int = Collection.defence_bonus(p.data)
	if sum:
		out.append([NamesKo.worn_sum(Gear.defence(inv), shared), UiText.INK])
	elif shared > 0:
		out.append([NamesKo.worn_defence(Gear.defence(inv), shared), UiText.INK])
	out.append([_hit(NamesKo.WORN_KNIFE, &"knife", inv, shared, Element.Hit.BLOW), UiText.INK])
	if UiText.width(NamesKo.WORN_STRUCK + str(out[-1][0])) <= WIDTH - 2 * PAD - InfoCard.RIM:
		out[-1][0] = NamesKo.WORN_STRUCK + str(out[-1][0])
	if Element.guard(inv, Element.Hit.SHOT) != Element.guard(inv, Element.Hit.BLOW):
		out.append([_hit(NamesKo.WORN_SHOT, &"crossbow", inv, shared, Element.Hit.SHOT), UiText.INK])
	return out


## What a death would wear (Gear.in_use), `shown` the weapon the panel shows; `all`: what is worn in one word.
static func death_rows(p: Player, shown: ItemStack, all: bool = false) -> Array[Array]:
	var inv: Inventory = p.inventory
	var out: Array[Array] = []
	var names: PackedStringArray = []
	var other: bool = false
	for s: ItemStack in Gear.in_use(inv, p.class_id()):
		if s.max_durability() > 0 and s.durability > 0:
			names.append(NamesKo.WORN_ALL if all and s == inv.armor else NamesKo.item(Element.plain(s.id)))
			other = other or s != shown and s != inv.armor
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
	return NamesKo.worn_hit(of, amount, Gear.after_armor(amount, inv, shared + more), Element.working(inv.armor), more, half)


func _draw() -> void:
	if _who == null or not is_instance_valid(_who):
		return
	draw_rect(Rect2(rect), Color(Hud.FILL, 0.94))
	_frame(rect, Hud.FRAME_DARK)
	_frame(rect.grow(-1), Hud.FRAME)
	var at: Vector2i = rect.position + Vector2i(PAD, PAD)
	UiText.draw(self, at, NamesKo.WORN_TITLE, UiText.GOLD)
	draw_rect(Rect2(at.x, at.y + HEADER - 3, rect.size.x - 2 * PAD, 1), Hud.SELECT_INNER)
	at.y += HEADER
	for i: int in _pieces.size():
		_piece(at, _pieces[i], i == 1)
		at.y += PIECE
	if many():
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
	return test_worn.get(part) != null and part != &"armor"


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
	if look == Look.NAMED:
		var n: int = part_defence(part)
		UiText.draw(self, Vector2i(r.end.x + 3, r.position.y + 3), NamesKo.PARTS[part] + (" +%d" % n if n > 0 else ""), UiText.DIM if s == null else UiText.INK)


## One piece with its row's top left at `at`: its slot, its name, what it does.
func _piece(at: Vector2i, s: ItemStack, armor: bool) -> void:
	var slot: Rect2i = Rect2i(at + Vector2i(0, 3), Vector2i(Hud.SLOT, Hud.SLOT))
	draw_rect(Rect2(slot), Hud.FILL)
	_frame(slot, Hud.FRAME_DARK)
	_frame(slot.grow(-1), Hud.FRAME)
	var x: int = at.x + Hud.SLOT + 4
	if s == null:
		UiText.draw(self, Vector2i(x, at.y + 6), NamesKo.WORN_NO_ARMOR if armor else NamesKo.WORN_NO_WEAPON, UiText.DIM)
		return
	var tex: Texture2D = ItemIcons.texture_for(s.id)
	if tex != null:
		draw_texture(tex, Vector2(slot.position + Vector2i.ONE))
	if s.worn():
		Hud.draw_durability(self, slot.position, s.durability, s.max_durability())
	else:
		Hud.draw_tempered(self, slot.position, s)
	UiText.draw(self, Vector2i(x, at.y), NamesKo.item(s.id, s.grade))
	UiText.draw(self, Vector2i(x, at.y + UiText.LINE), said(_who, s), InfoCard.BAD if s.max_durability() > 0 and InfoCard._low(s) else UiText.DIM)


func _frame(r: Rect2i, color: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), color)
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), color)
