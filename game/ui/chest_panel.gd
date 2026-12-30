class_name ChestPanel
extends Node2D
## M7a: the storage chest panel (○ gameplay-design §5 "공유 창고"; PROVISIONAL README "임시값" M7a 공유 창고), drawn in code on the
## HUD's canvas layer (ui/hud.gd) above the open inventory grid: the chest's icon and a gold underline, then its
## Config.CHEST_SLOTS slots in rows of the hotbar's width (the HUD's slot look: icon, count, FINE dot, durability bar).
## 2-3 text: its name, that everyone shares it and how many slots are taken in the header (what a stack is: the HUD's card).
## PLACEHOLDER (no UI art). Main opens it with F at a chest (items/storage.gd) together with the inventory grid.
##
## Mouse: a click on a chest slot asks to take that stack (take_requested), a click on an inventory slot (the HUD's grid,
## Hud.slot_origin) asks to store it (store_requested); Main moves it (Storage.take / store: as much as fits). Keys (Main):
## Tab, Esc or F close it; the put-down key stows the bag's materials beside their like (Main.chest_stow) and, with none
## left to go, takes out what he is short of for the dungeon (Loadout; alone only). While the set of gear the player last
## put into this chest lies in it (Suit), a line under the header shows it, with the key that changes into it (Main.chest_suit).

## R83 (together-8): `half` = a Shift-click, half the stack.
signal store_requested(slot: int, half: bool)
signal take_requested(slot: int, half: bool)
## A right click on inventory slot `slot`: what lies there is to stay in the bag when the put-down key stows, or no longer (Main.chest_stay).
signal stay_requested(slot: int)

## IMPL layout (px): inner padding, the header, the gap above the inventory grid's top row.
const PAD: int = 3
const HEADER: int = 18
const GAP_ABOVE: int = 6
const TITLE: String = "창고"
const SHARED: String = "모두 함께 씁니다"

var inventory: Inventory
var chest: WorldData.Chest
## The player's class (Main), for the mark of gear better than their own.
var class_id: String = ""
## Whether a thing is against his vow (Hud.vow_against): no better gear for him while it stands.
var vow_against: Callable = func(_s: ItemStack) -> bool: return false
## What he takes along into a dungeon (CharacterSave.Sheet.loadout), and whether the put-down key takes what he is short of it out now (Main._fills_now).
var loadout: Loadout = Loadout.new()
var fills: Callable = func() -> bool: return false
## Whether that key would put anything away now (Main._stows_now).
var stows: Callable = func() -> bool: return false
## What the recipe kept on the screen is still short of (Hud.pin_needs): the slots that have some are marked.
var needs: Callable
## The chest's footprint and map (Main closes the panel when it is gone or out of reach: Storage.still_at).
var rect: Rect2i = Rect2i()
var map: int = Config.MAP_SURFACE
## The world the chest is in, as the character's file names it (Main._vow_world).
var world: String = ""
## The player's other set, wherever it lies (CharacterSave.Sheet.suit).
var suit: Suit = Suit.new()
## The set that is on after the key where several coats lie in this chest (Suit.in_turn); null: the one he put away here (`suit`), if any.
var turn: Suit = null
## What the line shows while a session's host is asked for the change (Main.chest_suit): the slots and the bag change a frame or two apart, and the line would jump.
var suit_asked: Dictionary[int, ItemStack] = {}
## A plain set is wanted for a vow (Main._plain_wanted): the line says so of one with nothing better than iron in it.
var plain_wanted: bool = false
## The items that are to stay in the bag when it does (Storage.stow), by name, in the order they were marked: every stack of them, whatever slot
## it lies in. The character's (CharacterSave.Sheet.stays), names of a later build's items among them.
var stays: Array[StringName] = []


func _init() -> void:
	name = &"ChestPanel"
	visible = false


func is_open() -> bool:
	return visible


func open_for(p_chest: WorldData.Chest, p_rect: Rect2i, p_map: int, inv: Inventory) -> void:
	chest = p_chest
	rect = p_rect
	map = p_map
	inventory = inv
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	chest = null
	rect = Rect2i()


## The set the key changes into (null: none here).
func next_suit() -> Suit:
	if turn != null:
		return turn
	return suit if suit.is_at(world, map, rect.position) else null


## Its pieces, by place (Suit); none: no line. Nor with a controller whose button for it does something else.
func suit_pieces() -> Dictionary[int, ItemStack]:
	if not suit_asked.is_empty():
		return suit_asked
	if chest == null or next_suit() == null or Pad.on and not Pad.can_suit():
		return {}
	return next_suit().pieces(chest)


## The px that line takes under the header: the slots stay where they are, the window is taller by it.
func suit_height() -> int:
	if suit_pieces().is_empty():
		return 0
	return Hud.SLOT + 3 + (UiText.LINE if not suit_says().is_empty() else 0)


## The words under the line ("": no coat in it, no words): that it is for the vow that wants plain gear, else its coat and what that one alone does.
func suit_says() -> String:
	if suit_plain():
		return NamesKo.SUIT_PLAIN
	var coat: ItemStack = suit_pieces().get(Gear.PART_TOP + 1, null)
	return NamesKo.suit_coat(coat) if coat != null else ""


## Whether the set in the chest is the one for the vow that wants plain gear: a weapon and a coat at least, for a lone iron hat is no set to fight in.
func suit_plain() -> bool:
	if not plain_wanted:
		return false
	var there: Dictionary[int, ItemStack] = suit_pieces()
	return there.has(Suit.WEAPON) and there.has(Gear.PART_TOP + 1) and there.values().all(func(s: ItemStack) -> bool: return Gear.tier(s.id) < 2)


## What the line says of how worn the set is ("": nothing to say): at its last quarter or broken, as the bag's blink has it.
func suit_wear() -> String:
	var out: String = ""
	for s: ItemStack in suit_pieces().values():
		if s.broken():
			return NamesKo.SUIT_BROKEN
		if Hud.low(s):
			out = NamesKo.SUIT_LOW
	return out


## The key and what it does, in fewer words where the line has no room for more.
func suit_told() -> String:
	var n: int = suit_pieces().size()
	var room: int = panel_rect().size.x - 2 * PAD - n * (Hud.SLOT + 1) - 4 - (UiText.width(suit_wear()) + 6 if not suit_wear().is_empty() else 0)
	return NamesKo.hint("suit") if UiText.width(NamesKo.hint("suit")) <= room else NamesKo.hint("suit_short")


## Columns per row (the hotbar's width).
func columns() -> int:
	return inventory.hotbar_size if inventory != null else Config.HOTBAR_SLOTS


## The panel's rect for a view of `view` px: as wide as the hotbar (+ padding), its bottom GAP_ABOVE over the inventory
## grid's top row.
func panel_rect_for(view: Vector2i) -> Rect2i:
	var cols: int = columns()
	var n: int = chest.slots.size() if chest != null else Config.CHEST_SLOTS
	var rows: int = ceili(float(n) / cols)
	var inv_size: int = inventory.size() if inventory != null else Config.INVENTORY_SLOTS
	var top_inv: Vector2i = Hud.slot_origin(inv_size - 1, cols, view)
	var w: int = cols * Hud.SLOT + (cols - 1) * Hud.GAP + 2 * PAD
	var h: int = PAD + HEADER + suit_height() + rows * Hud.SLOT + (rows - 1) * Hud.GAP + PAD
	var left: int = Hud.slot_origin(0, cols, view).x - PAD
	return Rect2i(left, top_inv.y - GAP_ABOVE - h, w, h)


func panel_rect() -> Rect2i:
	return panel_rect_for(_view())


## Top-left of chest slot `i` (rows of columns(), top row first).
func slot_origin(i: int) -> Vector2i:
	var p: Rect2i = panel_rect()
	var cols: int = columns()
	return p.position + Vector2i(PAD + (i % cols) * (Hud.SLOT + Hud.GAP), PAD + HEADER + suit_height() + (i / cols) * (Hud.SLOT + Hud.GAP))


## 2-3: how many of its slots hold something.
func taken() -> int:
	var n: int = 0
	for st: ItemStack in chest.slots:
		n += 1 if st != null else 0
	return n


## What the header says beside the name: the key that stows, or takes out what he is short of (`fill`), in fewer words where its name is a long one, else
## SHARED (a controller whose button for it closes the window).
func told(fill: bool = false) -> String:
	if not (Pad.on and not Pad.can_stow()):
		var what: String = ("pad_" if Pad.on else "") + ("fill" if fill else "stow")
		for words: String in [what, what + "_short"]:
			if UiText.width(NamesKo.hint(words)) <= told_room():
				return NamesKo.hint(words)
	return SHARED


## The colour told() is said in: gold for what he is short of, else a key's as on the cards (InfoCard.keys).
func told_colour(fill: bool = false) -> Color:
	if told(fill) == SHARED:
		return UiText.DIM
	var goes: bool = stows.call()
	return UiText.GOLD if fill else InfoCard.keys(goes)


## The px between the name and the count of the slots, a gap at either end.
func told_room() -> int:
	var n: int = chest.slots.size() if chest != null else Config.CHEST_SLOTS
	return panel_rect().end.x - PAD - 2 - UiText.width("%d/%d" % [n, n]) - 6 - (header_icon_at().x + Hud.SLOT + 2 + UiText.width(TITLE) + 6)


func header_icon_at() -> Vector2i:
	return panel_rect().position + Vector2i(PAD + 1, PAD + 1)


## The chest slot at viewport point `point`, or -1.
func chest_slot_at(point: Vector2) -> int:
	if chest == null:
		return -1
	for i: int in chest.slots.size():
		if Rect2(Rect2i(slot_origin(i), Vector2i(Hud.SLOT, Hud.SLOT))).has_point(point):
			return i
	return -1


## The inventory slot at viewport point `point` (the HUD's open grid), or -1.
func inventory_slot_at(point: Vector2) -> int:
	if inventory == null:
		return -1
	for i: int in inventory.size():
		if Rect2(Rect2i(Hud.slot_origin(i, inventory.hotbar_size, _view()), Vector2i(Hud.SLOT, Hud.SLOT))).has_point(point):
			return i
	return -1


## A click at viewport point `point`: a chest slot asks to take it, an inventory slot to store it. Returns whether it
## was one of them.
func click_at(point: Vector2, half: bool = false) -> bool:
	var c: int = chest_slot_at(point)
	if c >= 0:
		take_requested.emit(c, half)
		return true
	var i: int = inventory_slot_at(point)
	if i >= 0:
		store_requested.emit(i, half)
		return true
	return false


## Item `id` is to stay in the bag, or no longer.
func toggle_stay(id: StringName) -> void:
	if stays.has(id):
		stays.erase(id)
	else:
		stays.append(id)


## Whether the ribbon of what is to stay is on a bag slot with `stack` in it: while the window is open whose key would put it away.
func ribboned(stack: ItemStack) -> bool:
	return visible and Storage.stowable(stack) and stays.has(stack.id)


## The card's line under a bag slot with `stack`: what the right click (the controller's Pad.MARK) does there, "" where it does nothing.
func stay_hint(stack: ItemStack) -> String:
	if not Storage.stowable(stack) or Pad.on and not Pad.can_mark():
		return ""
	return NamesKo.hint(("pad_" if Pad.on else "") + ("unstay" if stays.has(stack.id) else "stay"))


## A right click at viewport point `point`: on an inventory slot asks that what lies there stay. Returns whether it did.
func right_click_at(point: Vector2) -> bool:
	if inventory_slot_at(point) < 0:
		return false
	stay_requested.emit(inventory_slot_at(point))
	return true


func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and right_click_at((make_input_local(event) as InputEventMouseButton).position):
		get_viewport().set_input_as_handled()
	if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and click_at(get_local_mouse_position(), mb.shift_pressed):
		get_viewport().set_input_as_handled()


func _view() -> Vector2i:
	return Vector2i(get_viewport_rect().size)


func _draw() -> void:
	if chest == null:
		return
	var p: Rect2i = panel_rect()
	draw_rect(Rect2(p), Hud.FILL)
	_frame(p, Hud.FRAME_DARK)
	_frame(p.grow(-1), Hud.FRAME)
	var icon: Texture2D = ItemIcons.texture_for(&"storage_chest")
	if icon != null:
		draw_texture(icon, Vector2(header_icon_at()))
	var text_at: Vector2i = header_icon_at() + Vector2i(Hud.SLOT + 2, 1)
	UiText.draw(self, text_at, TITLE, UiText.GOLD)
	var fill: bool = fills.call()
	UiText.draw(self, text_at + Vector2i(UiText.width(TITLE) + 6, 0), told(fill), told_colour(fill))
	UiText.draw(self, Vector2i(p.end.x - PAD - 2, text_at.y), "%d/%d" % [taken(), chest.slots.size()], UiText.INK, 2)
	draw_rect(Rect2(p.position.x + PAD, p.position.y + PAD + HEADER - 1, p.size.x - 2 * PAD, 1), Hud.SELECT_INNER)
	_draw_suit(p.position + Vector2i(PAD, PAD + HEADER))
	var marked: Array[int] = needed()
	for i: int in chest.slots.size():
		_slot(slot_origin(i), chest.slots[i])
		if better(i):
			ShopPanel.draw_better(self, slot_origin(i))
		if marked.has(i):
			Hud.draw_needed(self, slot_origin(i))


## The line of the other set from `at` on: the key, how worn it is, the pieces at the right end as they lie in their slots.
func _draw_suit(at: Vector2i) -> void:
	var there: Array[ItemStack] = []
	there.assign(suit_pieces().values())
	if there.is_empty():
		return
	var w: int = panel_rect().size.x - 2 * PAD
	UiText.draw(self, at + Vector2i(2, 3), suit_told(), UiText.GOLD)
	if not suit_wear().is_empty():
		UiText.draw(self, at + Vector2i(2 + UiText.width(suit_told()) + 6, 3), suit_wear(), InfoCard.BAD)
	for i: int in there.size():
		_slot(at + Vector2i(w - (there.size() - i) * (Hud.SLOT + 1) + 1, 0), there[i])
	UiText.draw(self, at + Vector2i(2, Hud.SLOT + 1), suit_says(), UiText.DIM)
	draw_rect(Rect2(at.x, at.y + suit_height() - 2, w, 1), Hud.SELECT_INNER)


## Whether chest slot `i` has gear better than the player's own (the merchant's green arrow, ShopPanel.better's rule).
func better(i: int) -> bool:
	return Gear.betters(inventory, chest.slots[i], class_id) and not vow_against.call(chest.slots[i])


## The chest's slots with what the recipe kept on the screen is still short of. Asked once a drawing: the needs are counted anew.
func needed() -> Array[int]:
	var out: Array[int] = []
	if needs.is_valid():
		var short: Array[Crafting.Ingredient] = needs.call(chest)
		for i: int in chest.slots.size():
			if Crafting.does_any(chest.slots[i], short):
				out.append(i)
	return out


func _slot(o: Vector2i, stack: ItemStack) -> void:
	var r: Rect2i = Rect2i(o, Vector2i(Hud.SLOT, Hud.SLOT))
	draw_rect(Rect2(r), Hud.FILL)
	_frame(r, Hud.FRAME_DARK)
	_frame(r.grow(-1), Hud.FRAME)
	if stack == null:
		return
	var tex: Texture2D = ItemIcons.texture_for(stack.id)
	if tex != null:
		draw_texture(tex, Vector2(o + Vector2i(1, 1)))
	if stack.grade == ItemDB.Grade.FINE:
		draw_rect(Rect2(Vector2(o + Vector2i(2, 2)), Vector2(2, 2)), Hud.FINE_MARK)
	if stack.count > 1:
		Hud.draw_digits(self, stack.count, o + Vector2i(Hud.SLOT - 3, Hud.SLOT - 3))
	if stack.worn():
		Hud.draw_durability(self, o, stack.durability, stack.max_durability())


func _frame(r: Rect2i, color: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), color)
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), color)
