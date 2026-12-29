class_name WornPanel
extends Node2D
## "내 장비" (docs/design/gear.md): beside the open bag, over the skill row, what the player fights with and wears, and what it comes to: the damage
## and the defence with everything that adds to them, one real blow before and after, what a death would wear. Read only, every number from the
## rules' own functions (Gear, Collection, Element). View only: nothing is saved or sent. The six parts (○) do not fit as rows: with the hat they
## become one line of icons (docs/design/gear.md).

const WIDTH: int = InfoCard.WIDTH
## IMPL layout (view px): inside the frame, the title's row, a piece's row (its slot beside two lines of text).
const PAD: int = 4
const HEADER: int = 16
const PIECE: int = 25

var rect: Rect2i = Rect2i()
var _pieces: Array[ItemStack] = []
var _lines: Array[Array] = []
var _who: Player = null
var _seen: String = ""


func _init() -> void:
	name = &"WornPanel"
	visible = false


## Shows `p`'s, its bottom right at `at`, with what a death wears when `death` (Hud: there is room for it whatever is on).
func show_for(p: Player, at: Vector2i, death: bool) -> void:
	_who = p
	_pieces = pieces(p)
	_lines = rows(p)
	if death:
		_lines.append_array(death_rows(p, _pieces[0]))
	var h: int = height(_lines.size(), _pieces.size())
	rect = Rect2i(at - Vector2i(WIDTH, h), Vector2i(WIDTH, h))
	visible = true
	var key: String = "%s|%s|%s" % [rect, _lines, Pad.on]
	for s: ItemStack in _pieces:
		key += "|" + ("" if s == null else "%s %d %d %s" % [s.id, s.durability, s.tempered, said(p, s)])
	if key != _seen:
		_seen = key
		queue_redraw()


func hide_panel() -> void:
	visible = false
	_who = null
	_seen = ""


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
static func rows(p: Player) -> Array[Array]:
	var inv: Inventory = p.inventory
	var out: Array[Array] = []
	var shared: int = Collection.defence_bonus(p.data)
	if shared > 0:
		out.append([NamesKo.worn_defence(Gear.defence(inv), shared), UiText.INK])
	out.append([_hit(NamesKo.WORN_KNIFE, &"knife", inv, shared, Element.Hit.BLOW), UiText.INK])
	if UiText.width(NamesKo.WORN_STRUCK + str(out[-1][0])) <= WIDTH - 2 * PAD - InfoCard.RIM:
		out[-1][0] = NamesKo.WORN_STRUCK + str(out[-1][0])
	if Element.guard(inv, Element.Hit.SHOT) != Element.guard(inv, Element.Hit.BLOW):
		out.append([_hit(NamesKo.WORN_SHOT, &"crossbow", inv, shared, Element.Hit.SHOT), UiText.INK])
	return out


## What a death would wear (Gear.in_use), `shown` the weapon the panel shows.
static func death_rows(p: Player, shown: ItemStack) -> Array[Array]:
	var inv: Inventory = p.inventory
	var out: Array[Array] = []
	var names: PackedStringArray = []
	var other: bool = false
	for s: ItemStack in Gear.in_use(inv, p.class_id()):
		if s.max_durability() > 0 and s.durability > 0:
			names.append(NamesKo.item(Element.plain(s.id)))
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
	for row: Array in _lines:
		var text: String = row[0]
		var color: Color = row[1]
		UiText.draw(self, at, text, color)
		at.y += UiText.LINE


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
