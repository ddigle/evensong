class_name ShopPanel
extends Node2D
## M8a: the merchant's shop panel (● gameplay-design §3.0 R11 the merchant; PROVISIONAL README "임시값" M8a), drawn in code on the
## HUD's canvas layer (ui/hud.gd) above the open inventory grid, like the chest panel (ui/chest_panel.gd): PLACEHOLDER, no UI
## art. 2-3 text: what the selected or hovered thing is, its price, stock and why it is refused is the HUD's card (ui/info_card.gd).
##   - Header: his name; the money the player holds and its icon at the right; a gold underline.
##   - Buy entries (Config.SHOP_SELLS order, COLUMNS a row; what he has yet, Shop.shown): the item in a slot with its stock left (bottom right, always, rust
##     when sold out and the icon dimmed), then a small silver coin and its price (both dim when the player's money is short). The
##     keyboard's entry has a gold frame.
##     A small green arrow up on the frame at the left: better than the gear the player fights with or wears, and for their class.
##   - A bright strip at the bottom, right over the bag: a click there sells, for the price in the slot. How a new player comes by his first money. Under it
##     the key that sells all that was picked up (Sweep, Main.shop_sweep) and what it brings; pressed once (`armed`) the strip says what goes, and the slots
##     it goes from have gold corners. Any other press and it is as before.
##   - Sell marks over the inventory grid: a stack the merchant buys shows what one fetches (gold digits, top right of its
##     slot); a stack he does not buy is dimmed, and one he buys no more of today too, its price still there, dim (`day`).
##   - A refused click flashes the entry or the slot (a red frame, and its reason's mark: a struck coin = not enough money, a
##     struck bag = no room; "sold out" is the rust 0, "not bought" / "worn out" the struck slot) for FLASH_FRAMES.
## Mouse: hovering an entry selects it (2-3), a click on an entry buys one (buy_requested), a click on an inventory slot sells one, shift-click the whole stack (armour: nothing)
## (sell_requested); Main does the deal (Shop.buy / sell). Keys (Main): the move keys pick an entry, Enter buys it; Tab, Esc or F
## close it.

signal buy_requested(index: int)
signal sell_requested(slot: int, whole: bool)
## A right click on a bag slot: what lies there is to stay when the key sells (Main.shop_stay); a Shift+click on armour, which sells nothing.
signal stay_requested(slot: int)
signal armor_kept

## IMPL layout (px): padding, header, gap above the inventory grid's top row (the chest panel's), entries a row, an entry's
## width and the gap between entries, the coin's size, frames a refusal shows.
const PAD: int = 3
const HEADER: int = 18
const GAP_ABOVE: int = 6
const COLUMNS: int = 4
const ENTRY_W: int = 38
const ENTRY_GAP: int = 2
const COIN_SIZE: int = 7
const FLASH_FRAMES: int = 40
## IMPL (px): how long a corner of a slot about to be emptied is, and how far left of its place in the chest the ribbon hangs (over the price there).
const CORNER: int = 6
const RIBBON_LEFT: int = 12
const TITLE: String = "순례 상인"
## PROVISIONAL (playtest 12-11, together-12; art.md: a dim line under the header was the last thing read): the strip right over the bag, always: how to
## sell him something and how much goes at a click, for the gold digits over its slot (_sell_marks). "금빛 값" was read as paid in gold coins; with no word of the price nobody was sure what the digits are. BUYS_H px with the 2 px between it and the entries.
const BUYS_TOO: String = "가방을 눌러 노란 값에 하나 팔기"
const BUYS_H: int = 27
const BUYS_FILL: Color = Color(Color8(0x9c, 0x6a, 0x1f), 0.62)
const REFUSE: Color = Color8(0xb8, 0x2e, 0x24)
const SHORT: Color = Color8(0xb8, 0x43, 0x2f)
const VEIL: Color = Color(0.102, 0.090, 0.078, 0.62)
## The header's coin (the money icon) made small: its colours, its groove.
const COIN: Array = ["..kkk..", ".kwwsk.", "kwsgsdk", "kwsgsdk", "kssgsdk", ".ksddk.", "..kkk.."]
const COIN_COLORS: Dictionary[String, Color] = {"k": Color8(0x1a, 0x17, 0x14), "w": Color8(0xff, 0xff, 0xff), "s": Color8(0xb7, 0xb9, 0xba),
	"d": Color8(0x8c, 0x8b, 0x8f), "g": Color8(0x5e, 0x5d, 0x5b)}
## PROVISIONAL (by eye): how much is left of a price he cannot pay yet. Not red: at the start that is all of them, and red says something is wrong.
const SHORT_OF: float = 0.42
## A slot's "no room" mark (a small bag, struck) and the strike (rows of "1" = drawn in REFUSE).
const BAG: Array = [".kk.", "kwwk", "kwwk", ".kk."]
const BAG_COLORS: Dictionary[String, Color] = {"k": Color8(0x1a, 0x17, 0x14), "w": Color8(0x8c, 0x58, 0x30)}

## The mark (on the slot's left edge) of gear better than the player's own: a small green arrow up, chosen by eyes new to the
## game. Its head is wider than its stem of three (with a stem of one and a head of three it was a cross, and a gold one a blessing; with no stem, a
## part of the blade); not gold, as the tier's star, the fittings and the durability are; not at the top left, where the icons have their tier's stars.
const BETTER: Array = ["...k...", "..kgk..", ".kgggk.", "kgggggk", "kkgggkk", ".kgggk.", ".kkkkk."]
const BETTER_COLORS: Dictionary[String, Color] = {"k": Color8(0x1a, 0x17, 0x14), "g": Color8(0xa8, 0xd8, 0x5c)}
## IMPL (px in the slot): its top left. A badge on the frame, two px of it in the gap to the slot before (Hud.GAP): inside, every weapon leans on
## its grip there, and the arrow stood on the hilts (30 px of the sword's, now 8).
const BETTER_AT: Vector2i = Vector2i(-2, 7)

var shop: Shop
var inventory: Inventory
## The merchant's tile and map (Main closes the panel when he is gone or out of reach: Merchant.still_at).
var tile: Vector2i = Walls.NO_CELL
var map: int = Config.MAP_SURFACE
## The keyboard's entry.
var selected: int = 0
## 2-3: his restock period in ticks (Main: shorter with the collection's world benefit), for the card.
var restock: int = Config.SHOP_RESTOCK_TICKS
## The player's class (Main), for the mark of an offer better than their own gear (Gear.betters).
var class_id: String = ""
## The progress of the world whose day it is (Main.sale_day; null: he buys without an end), and what he has yet hangs on.
var day: WorldProgress = null
## As ChestPanel's.
var needs: Callable
## What the key that sells all at once would sell now (Main._sweep_look), whether a stack is of what it sells and is to stay, and what it was asked for
## once already (null: it was not): the next press sells that.
var sweeps: Callable = func() -> Sweep: return null
var stays: Callable = func(_s: ItemStack) -> bool: return false
var armed: Sweep = null
## The last refusal (Shop.WHY_*) and what it flashes: an entry (>= 0) or an inventory slot (>= 0), frames left.
var refused_why: String = ""
var flash_entry: int = -1
var flash_slot: int = -1
var flash_left: int = 0


func _init() -> void:
	name = &"ShopPanel"
	visible = false


func is_open() -> bool:
	return visible


func open_for(p_shop: Shop, inv: Inventory, p_tile: Vector2i, p_map: int) -> void:
	shop = p_shop
	inventory = inv
	tile = p_tile
	map = p_map
	selected = clampi(selected, 0, maxi(entries() - 1, 0))
	_rests = get_local_mouse_position()
	_clear_flash()
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	disarm()
	shop = null
	tile = Walls.NO_CELL
	_clear_flash()


## How many buy entries there are (Shop.shown).
func entries() -> int:
	return Shop.shown(day)


func rows() -> int:
	return ceili(float(entries()) / COLUMNS)


## The panel's rect for a view of `view` px: as wide as the hotbar (+ padding, the chest panel's width), its bottom GAP_ABOVE
## over the inventory grid's top row.
func panel_rect_for(view: Vector2i) -> Rect2i:
	var cols: int = inventory.hotbar_size if inventory != null else Config.HOTBAR_SLOTS
	var inv_size: int = inventory.size() if inventory != null else Config.INVENTORY_SLOTS
	var top_inv: Vector2i = Hud.slot_origin(inv_size - 1, cols, view)
	var w: int = cols * Hud.SLOT + (cols - 1) * Hud.GAP + 2 * PAD
	var h: int = PAD + HEADER + BUYS_H + rows() * Hud.SLOT + (rows() - 1) * Hud.GAP + PAD
	var left: int = Hud.slot_origin(0, cols, view).x - PAD
	return Rect2i(left, top_inv.y - GAP_ABOVE - h, w, h)


func panel_rect() -> Rect2i:
	return panel_rect_for(_view())


## Entry `i`'s rect (its slot at the left, the price to its right), COLUMNS a row, top row first.
func entry_rect(i: int) -> Rect2i:
	var p: Rect2i = panel_rect()
	return Rect2i(p.position + Vector2i(PAD + (i % COLUMNS) * (ENTRY_W + ENTRY_GAP), PAD + HEADER + (i / COLUMNS) * (Hud.SLOT + Hud.GAP)),
		Vector2i(ENTRY_W, Hud.SLOT))


## Where entry `i`'s small coin goes (its price's digits follow it, 1 px apart).
func coin_at(i: int) -> Vector2i:
	var r: Rect2i = entry_rect(i)
	return r.position + Vector2i(Hud.SLOT + 2, (Hud.SLOT - COIN_SIZE) / 2)


## 2-3: the money icon, at the header's right end.
func header_icon_at() -> Vector2i:
	var p: Rect2i = panel_rect()
	return Vector2i(p.end.x - PAD - 17, p.position.y + PAD)


## The entry at viewport point `point`, or -1.
func entry_at(point: Vector2) -> int:
	for i: int in entries():
		if Rect2(entry_rect(i)).has_point(point):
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


## The key was pressed once: `what` is shown, and sold on the next press of it.
func arm(what: Sweep) -> void:
	armed = what
	queue_redraw()


func disarm() -> void:
	if armed != null:
		armed = null
		queue_redraw()


## The strip's two lines: how to sell one and the key that sells all that was picked up, or, pressed once, what goes and the key again. The second is ""
## where there is nothing of it (or the controller's button closes the window).
func strip_told() -> PackedStringArray:
	var now: Sweep = armed if armed != null else sweeps.call()
	if now == null or now.empty() or Pad.on and not Pad.can_stow():
		return [BUYS_TOO, ""]
	return [NamesKo.sweep_takes(now) if armed != null else BUYS_TOO, NamesKo.sweep_key(now, armed != null)]


## A click at viewport point `point` (`shift` held: a whole stack): an entry asks to buy one, an inventory slot to sell. Returns
## whether it was one of them.
func click_at(point: Vector2, shift: bool = false) -> bool:
	disarm()
	var e: int = entry_at(point)
	if e >= 0:
		var sees: bool = e == selected or point != _rests
		_rests = Vector2.INF
		selected = e
		if sees:
			buy_requested.emit(e)
		queue_redraw()
		return true
	var s: int = inventory_slot_at(point)
	if s >= 0:
		var stack: ItemStack = inventory.stack_at(s)
		if shift and stack != null and Gear.is_armor(stack.id):
			armor_kept.emit()
			return true  # that click puts it on in the bag alone (Hud.wear_clicked): here by habit it would sell what was just bought
		sell_requested.emit(s, shift)
		return true
	return false


## As CraftingPanel._rests: a click on another entry than the one a key framed, the mouse not moved since, only frames it.
var _rests: Vector2 = Vector2.INF


## The keyboard: moves the selected entry by `step` (left / right = 1, up / down = COLUMNS), staying on the entries.
func move_selection(step: int) -> void:
	selected = clampi(selected + step, 0, entries() - 1)
	_rests = get_local_mouse_position()
	queue_redraw()


## A refusal to show: `why` (Shop.WHY_*) on entry `entry` (-1 = none) or inventory slot `slot` (-1 = none).
func flash(why: String, entry: int, slot: int) -> void:
	refused_why = why
	flash_entry = entry
	flash_slot = slot
	flash_left = FLASH_FRAMES
	queue_redraw()


func _clear_flash() -> void:
	refused_why = ""
	flash_entry = -1
	flash_slot = -1
	flash_left = 0


func _process(_delta: float) -> void:
	if flash_left > 0:
		flash_left -= 1
		if flash_left == 0:
			_clear_flash()
			queue_redraw()


func _input(event: InputEvent) -> void:
	if visible and event is InputEventMouseMotion:
		_rests = Vector2.INF
		var e: int = entry_at(get_local_mouse_position())
		if e >= 0 and e != selected:
			selected = e
			queue_redraw()
	if visible and event.is_pressed() and (event is InputEventKey or event is InputEventMouseButton) and not event.is_action(&"drop"):
		disarm()
	if not visible or not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	var at: int = inventory_slot_at((make_input_local(event) as InputEventMouseButton).position)
	if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and at >= 0:
		stay_requested.emit(at)
		get_viewport().set_input_as_handled()
	if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and click_at(get_local_mouse_position(), mb.shift_pressed):
		get_viewport().set_input_as_handled()


func _view() -> Vector2i:
	return Vector2i(get_viewport_rect().size)


func _draw() -> void:
	if shop == null or inventory == null:
		return
	var p: Rect2i = panel_rect()
	draw_rect(Rect2(p), Hud.FILL)
	_frame(p, Hud.FRAME_DARK)
	_frame(p.grow(-1), Hud.FRAME)
	var icon: Texture2D = ItemIcons.texture_for(ItemDB.MONEY)
	if icon != null:
		draw_texture(icon, Vector2(header_icon_at()))
	var money: int = Shop.money_in(inventory)
	UiText.draw(self, p.position + Vector2i(PAD + 3, PAD + 2), TITLE, UiText.GOLD)
	UiText.draw(self, Vector2i(header_icon_at().x - 3, p.position.y + PAD + 2), "가진 은화 %d" % money, UiText.INK, 2)
	draw_rect(Rect2(p.position.x + PAD, p.position.y + PAD + HEADER - 1, p.size.x - 2 * PAD, 1), Hud.SELECT_INNER)
	var strip: Rect2i = Rect2i(p.position.x + PAD, p.end.y - PAD - BUYS_H + 2, p.size.x - 2 * PAD, BUYS_H - 2)
	draw_rect(Rect2(strip), BUYS_FILL)
	var told: PackedStringArray = strip_told()
	var gold: Color = UiText.GOLD if armed != null else UiText.INK
	UiText.draw(self, Vector2i(strip.get_center().x, strip.position.y + (2 if not told[1].is_empty() else 8)), told[0], gold, 1)
	UiText.draw(self, Vector2i(strip.get_center().x, strip.position.y + 2 + UiText.LINE), told[1], gold, 1)
	var all: Array[Shop.Offer] = Shop.offers()
	var marked: Array[int] = needed()
	for i: int in entries():
		_entry(i, all[i], money, marked.has(i))
	_sell_marks()


## Whether entry `i` is in stock and better than the player's own (BETTER marks it).
func better(i: int) -> bool:
	var o: Shop.Offer = Shop.offers()[i]
	return shop.left_of(o.item) > 0 and Gear.betters(inventory, ItemStack.new(o.item, 1, o.grade), class_id)


## The arrow in the slot at `o` of `ci` (the merchant's, the open bag's, a chest's): clear of the tier's stars (top left), the durability (under
## it), an element's stone (right), a count (bottom right) and what a sale fetches (top right).
static func draw_better(ci: CanvasItem, o: Vector2i) -> void:
	var px: Dictionary[Vector2i, Color] = better_px(o)
	for at: Vector2i in px:
		ci.draw_rect(Rect2(Vector2(at), Vector2.ONE), px[at])


## The px draw_better draws.
static func better_px(o: Vector2i) -> Dictionary[Vector2i, Color]:
	var out: Dictionary[Vector2i, Color] = {}
	for y: int in BETTER.size():
		var row: String = BETTER[y]
		for x: int in row.length():
			if BETTER_COLORS.has(row[x]):
				out[o + BETTER_AT + Vector2i(x, y)] = BETTER_COLORS[row[x]]
	return out


## The entries in stock the recipe kept on the screen is still short of (Hud.pin_needs). Asked once a drawing, as ChestPanel's.
func needed() -> Array[int]:
	var out: Array[int] = []
	if needs.is_valid():
		var short: Array[Crafting.Ingredient] = needs.call()
		var all: Array[Shop.Offer] = Shop.offers()
		for i: int in entries():
			if shop.left_of(all[i].item) > 0 and Crafting.does_any(ItemStack.new(all[i].item, 1, all[i].grade), short):
				out.append(i)
	return out


## Entry `i` (offer `o`), for a player holding `money`; `marked`: the kept recipe is short of it.
func _entry(i: int, o: Shop.Offer, money: int, marked: bool) -> void:
	var r: Rect2i = entry_rect(i)
	var o_slot: Vector2i = r.position
	var sq: Rect2i = Rect2i(o_slot, Vector2i(Hud.SLOT, Hud.SLOT))
	draw_rect(Rect2(sq), Hud.FILL)
	var refused: bool = flash_entry == i and flash_left > 0
	_frame(sq, REFUSE if refused else Hud.FRAME_DARK)
	_frame(sq.grow(-1), Hud.FRAME)
	var tex: Texture2D = ItemIcons.texture_for(o.item)
	if tex != null:
		draw_texture(tex, Vector2(o_slot + Vector2i(1, 1)))
	var left: int = shop.left_of(o.item)
	if left <= 0:
		draw_rect(Rect2(sq.grow(-2)), VEIL)
	if better(i):
		draw_better(self, o_slot)
	if marked:
		Hud.draw_needed(self, o_slot)
	Hud.draw_count(self, left, o_slot + Vector2i(Hud.SLOT - 3, Hud.SLOT - 3), SHORT if left <= 0 else Hud.DIGIT)
	var coin: Vector2i = coin_at(i)
	var left_of_it: float = 1.0 if money >= o.price else SHORT_OF
	_map(COIN, coin, COIN_COLORS, left_of_it)
	var digits: String = str(o.price)
	Hud.draw_digits(self, o.price, coin + Vector2i(COIN_SIZE + 1 + 4 * digits.length() - 2, COIN_SIZE - 2), Color(Hud.DIGIT, left_of_it), false)
	if i == selected:
		_frame(r.grow(1), Hud.SELECT)
	if refused and refused_why == Shop.WHY_MONEY:
		_strike(Rect2i(coin - Vector2i(1, 1), Vector2i(COIN_SIZE + 2, COIN_SIZE + 2)))
	elif refused and refused_why == Shop.WHY_FULL:
		var bag_at: Vector2i = r.end - Vector2i(6, 6)
		_map(BAG, bag_at, BAG_COLORS)
		_strike(Rect2i(bag_at - Vector2i(1, 1), Vector2i(6, 6)))


## Over the open inventory grid: the price one of each stack fetches (gold, top right), the stacks he does not buy dimmed, and a
## refused sale's slot struck in red.
func _sell_marks() -> void:
	var view: Vector2i = _view()
	var arrows: Array[int] = Gear.bettering(inventory, class_id)
	for slot: int in inventory.size():
		var st: ItemStack = inventory.stack_at(slot)
		var o: Vector2i = Hud.slot_origin(slot, inventory.hotbar_size, view)
		var sq: Rect2i = Rect2i(o, Vector2i(Hud.SLOT, Hud.SLOT))
		if st != null:
			var each: int = Shop.pays_for_stack(st)
			var buys: bool = each > 0 and Shop.still_buys(st.id, day) > 0
			if buys:
				Hud.draw_digits(self, each, o + Vector2i(Hud.SLOT - 3, 6), Hud.SELECT, true)
			else:
				draw_rect(Rect2(sq.grow(-1)), VEIL)
				if arrows.has(slot):
					for at: Vector2i in better_px(o).keys().filter(func(q: Vector2i) -> bool: return not sq.grow(-1).has_point(q)):
						draw_rect(Rect2(Vector2(at), Vector2.ONE), VEIL)  # the arrow (Hud's) stands out of its slot: dimmed as one
			if each > 0 and not buys:
				Hud.draw_digits(self, each, o + Vector2i(Hud.SLOT - 3, 6), UiText.DIM, true)
			if stays.call(st):
				Hud.draw_ribbon(self, o - Vector2i(RIBBON_LEFT, 0))
		if armed != null and armed.slots.has(slot):
			for r: Rect2i in corners(sq):
				draw_rect(Rect2(r), Hud.SELECT)
		if flash_slot == slot and flash_left > 0:
			_frame(sq, REFUSE)
			_strike(sq.grow(-2))


## The gold corners on a slot `sq` that the key is about to empty: two px thick, over its frame.
static func corners(sq: Rect2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var r: Rect2i = sq.grow(1)
	for x: int in [r.position.x, r.end.x - CORNER]:
		for y: int in [r.position.y, r.end.y - 2]:
			out.append(Rect2i(x, y, CORNER, 2))
	for x: int in [r.position.x, r.end.x - 2]:
		for y: int in [r.position.y, r.end.y - CORNER]:
			out.append(Rect2i(x, y, 2, CORNER))
	return out


## A red diagonal from the top-left to the bottom-right of `r`, 1 px.
func _strike(r: Rect2i) -> void:
	var n: int = mini(r.size.x, r.size.y)
	for k: int in n:
		draw_rect(Rect2(Vector2(r.position + Vector2i(k, k)), Vector2.ONE), REFUSE)


func _map(rows_map: Array, at: Vector2i, colors: Dictionary[String, Color], share: float = 1.0) -> void:
	for y: int in rows_map.size():
		var row: String = rows_map[y]
		for x: int in row.length():
			var ch: String = row[x]
			if colors.has(ch):
				draw_rect(Rect2(Vector2(at + Vector2i(x, y)), Vector2.ONE), Color(colors[ch], share))


func _frame(r: Rect2i, color: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), color)
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), color)
