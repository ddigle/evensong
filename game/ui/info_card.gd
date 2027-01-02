class_name InfoCard
extends Node2D
## 2-3 text: the card that says what the hovered or selected thing is (ui/hud.gd makes its content every frame a panel is open and puts it
## at the left of the inventory grid, or beside the crafting / collection panel). One card, one look: the item's icon and name in gold over
## the panels' gold line, then wrapped lines (NamesKo): what it does (ivory), who or where (dim), numbers, why it may not be done now (rust),
## what a click does (keys). View only; the words come from NamesKo, the rules' answers from Crafting.refusal, Shop.buy_refusal, ...

## IMPL layout (px): as wide as the free column left of the shop and chest panels at 480 px.
const WIDTH: int = 150
const PAD: int = 4
const HEADER: int = 19
const MARGIN: int = 4
## Between two words of a flowed row (the ingredients).
const SEGMENT_GAP: int = 8
const BAD: Color = Color(0.9, 0.5, 0.38)    # the HUD's refusal rust (Hud.SKILL_TEXT_REFUSED)
## PROVISIONAL (playtest 12-11, craft-7): the tallest a recipe's card grows with its item's own lines (beside the crafting panel it ends over the
## player's head in the view's middle at 480x270: tests/test_text.gd HEAD_Y 107, less MARGIN).
const BESIDE_MAX_H: int = 103
## IMPL: the most a card over the bag's left may take and still start under the effects' row with a refusal's line (tests/test_gear.gd).
const BAG_MAX_H: int = 166
## IMPL: a row of item icons (Content.icons): its height, an icon's step, and how many stand in it; of more the last place is "+n".
const ICONS_H: int = 18
const ICON_STEP: int = 17
const ICONS_MAX: int = 8
## --test-gear=makes_named, makes_log_own: the other ways to show what a material makes (○, docs/design/gear.md): words before the icons; without what
## another class alone makes.
static var test_label: String = ""
static var test_own: bool = false


## The colour of a line that says what a press does: ivory while it would (`works`), dim while there is no room for it or nothing to do it with. Dim
## always, it read as a press that does not work.
static func keys(works: bool = true) -> Color:
	return UiText.INK if works else UiText.DIM


## What a card says: an icon and a title, then its blocks: each an Array of [text, colour]. One alone wraps; several flow on rows. A row of icons is
## one with no text and them as its third (icons).
class Content:
	extends RefCounted
	var icon: StringName = &""
	var title: String = ""
	var blocks: Array[Array] = []
	## Playtest 12-11: a picture that is no item's (a skill's icon), drawn where an item's icon goes.
	var picture: Texture2D = null

	func _init(p_title: String = "", p_icon: StringName = &"") -> void:
		title = p_title
		icon = p_icon

	func line(text: String, color: Color = UiText.INK) -> void:
		if not text.is_empty():
			blocks.append([[text, color]])

	## A row of item icons: [item, whether it is bright] each.
	func icons(items: Array[Array]) -> void:
		if not items.is_empty():
			blocks.append([[InfoCard.test_label, UiText.DIM, items]])

	static func has_icons(block: Array) -> bool:
		var first: Array = block[0]
		return first.size() > 2

	func leave_icons_out() -> void:
		blocks = blocks.filter(func(block: Array) -> bool: return not has_icons(block))

	## Takes the lines that say one of `texts` out.
	func leave_out(texts: PackedStringArray) -> void:
		for i: int in range(blocks.size() - 1, -1, -1):
			var first: Array = blocks[i][0]
			if blocks[i].size() == 1 and not has_icons(blocks[i]) and texts.has(str(first[0])):
				blocks.remove_at(i)

	## The line `text` says `by` now ("": it goes).
	func reword(text: String, by: String) -> void:
		if by.is_empty():
			leave_out([text])
			return
		for block: Array in blocks:
			if block.size() == 1 and block[0][0] == text:
				block[0] = [by, block[0][1]]

	## The line `text`, under the first (what the item does).
	func second(text: String, color: Color = UiText.INK) -> void:
		if not text.is_empty():
			blocks.insert(mini(1, blocks.size()), [[text, color]])

	func says(text: String) -> bool:
		for block: Array in blocks:
			for seg: Array in block:
				if seg[0] == text:
					return true
		return false


var content: Content
var rect: Rect2i = Rect2i()
var _rows: Array[Array] = []
var _seen: String = ""


func _init() -> void:
	name = &"InfoCard"
	visible = false


func hide_card() -> void:
	visible = false
	content = null
	_seen = ""


## Shows `c`: its bottom left at `at` (grows up), or its top right at `at` with `beside` (a card next to a panel grows down).
func show_content(c: Content, at: Vector2i, beside: bool) -> void:
	content = c
	_rows = rows_of(c)
	var size: Vector2i = Vector2i(WIDTH, height_of(c, _rows.size()))
	rect = Rect2i(at - (Vector2i(WIDTH, 0) if beside else Vector2i(0, size.y)), size)
	visible = true
	var key: String = "%s|%s|%s|%s" % [rect, c.icon, c.title, _rows]
	if key != _seen:
		_seen = key
		queue_redraw()


## The card's height for `n` rows of text.
static func height_of(c: Content, n: int) -> int:
	return 2 * PAD + (HEADER if not c.title.is_empty() else 0) + n * UiText.LINE + c.blocks.filter(Content.has_icons).size() * (ICONS_H - UiText.LINE)


## The width a row's text may take: the card's inside less the 1 px rim UiText.draw puts past width() (playtest2 dungeon1-4: a line as wide
## as the inside touched the frame).
const RIM: int = 1


static func row_width() -> int:
	return WIDTH - 2 * PAD - RIM


## The rows of `c` as drawn: each an Array of [x, text, colour].
static func rows_of(c: Content) -> Array[Array]:
	var inside: int = row_width()
	var out: Array[Array] = []
	for block: Array in c.blocks:
		if Content.has_icons(block):
			out.append([[0, block[0][0], block[0][1], block[0][2]]])
			continue
		if block.size() == 1:
			var text: String = block[0][0]
			var color: Color = block[0][1]
			for row: String in UiText.wrap(text, inside):
				out.append([[0, row, color]])
			continue
		var x: int = 0
		var flowed: Array = []
		for seg: Array in block:
			var text: String = seg[0]
			var color: Color = seg[1]
			if x > 0 and x + UiText.width(text) > inside:
				out.append(flowed)
				flowed = []
				x = 0
			if x == 0 and UiText.width(text) > inside:
				# A segment wider than a whole row on its own (a long ingredient): its rows but the last stand alone, the last flows on.
				var parts: PackedStringArray = UiText.wrap(text, inside)
				for i: int in parts.size() - 1:
					out.append([[0, parts[i], color]])
				text = parts[parts.size() - 1]
			flowed.append([x, text, color])
			x += UiText.width(text) + SEGMENT_GAP
		if not flowed.is_empty():
			out.append(flowed)
	return out


func _draw() -> void:
	if content == null:
		return
	draw_rect(Rect2(rect), Color(Hud.FILL, 0.94))
	_frame(rect, Hud.FRAME_DARK)
	_frame(rect.grow(-1), Hud.FRAME)
	var at: Vector2i = rect.position + Vector2i(PAD, PAD)
	if not content.title.is_empty():
		var x: int = at.x
		var tex: Texture2D = ItemIcons.texture_for(content.icon) if not content.icon.is_empty() else content.picture
		if tex != null:
			# an item's icon is 16 px; an old-set skill icon 12 px, centred on the same square
			var inset: int = (16 - tex.get_width()) / 2 if tex.get_width() < 16 else 0
			draw_texture(tex, Vector2(at.x - 1 + inset, at.y - 1 + inset))
			x += 18
		UiText.draw(self, Vector2i(x, at.y + 2), content.title, UiText.GOLD)
		draw_rect(Rect2(at.x, at.y + HEADER - 4, rect.size.x - 2 * PAD, 1), Hud.SELECT_INNER)
		at.y += HEADER
	for row: Array in _rows:
		var lead: Array = row[0]
		if lead.size() > 3:
			var items: Array[Array] = lead[3]
			_draw_icons(at, str(lead[1]), items)
			at.y += ICONS_H
			continue
		for seg: Array in row:
			var x: int = seg[0]
			var text: String = seg[1]
			var color: Color = seg[2]
			UiText.draw(self, at + Vector2i(x, 0), text, color)
		at.y += UiText.LINE


func _draw_icons(at: Vector2i, label: String, items: Array[Array]) -> void:
	var before: int = 0 if label.is_empty() else UiText.width(label) + 5
	var n: int = icons_shown(items.size(), before)
	if before > 0:
		UiText.draw(self, at + Vector2i(0, 2), label, UiText.DIM)
		at.x += before
	for i: int in n:
		var id: StringName = items[i][0]
		var bright: bool = items[i][1]
		var tex: Texture2D = ItemIcons.texture_for(id)
		if tex != null:
			draw_texture(tex, Vector2(at + Vector2i(i * ICON_STEP - 1, 0)), Color.WHITE if bright else Color(1, 1, 1, Hud.SKILL_DIM_ALPHA))
	if n < items.size():
		UiText.draw(self, at + Vector2i(n * ICON_STEP + 1, 2), "+%d" % (items.size() - n), UiText.DIM)


## How many of `n` icons a row shows, `before` px of it taken: all, or one place less for "+n".
static func icons_shown(n: int, before: int = 0) -> int:
	var most: int = mini((row_width() - before + 1) / ICON_STEP, ICONS_MAX)
	return n if n <= most else most - 1


func _frame(r: Rect2i, color: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), color)
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), color)


# --- what the cards say ------------------------------------------------------------------------------------------------------

## An item stack: what it does, who or where, the stations that take it, how worn it is.
static func of_stack(s: ItemStack, who: Player = null) -> Content:
	var c: Content = Content.new(NamesKo.item(s.id, s.grade), s.id)
	if s.broken() and (Gear.is_armor(s.id) or Config.GEAR_DAMAGE_PCT.has(Gear.like(s.id))):
		c.line(NamesKo.gear_broken(s.id), BAD)  # what it does now, not what it did
	else:
		c.line(NamesKo.item_does(s.id, s.grade))
	if Talents.fits(s.id, s.rune):
		c.line(NamesKo.talent_of(s), UiText.GOLD if not s.broken() else UiText.DIM)
		c.line(NamesKo.talent_does(s.rune, true))
	c.line(third_line(s, who))
	c.line(swat_line(s, who))
	c.line(NamesKo.item_note(s.id), UiText.DIM)
	c.line(NamesKo.item_warns(s.id), BAD)
	c.line(_used_line(s, who), UiText.DIM)
	if s.max_durability() > 0:
		var left: Array = [[_left_line(s), BAD if _low(s) else UiText.INK]]
		if s.tempered > 0 and not s.broken():
			left.append([NamesKo.tempered(s.tempered), UiText.GOLD])  # on the same row: with one of its own the longest cards ran over
		if RuneStone.fits(s.id, s.stone):
			left.append([NamesKo.STONE_IN[s.stone], UiText.GOLD if not s.broken() else UiText.DIM])
		c.blocks.append(left)
	return c


## What the third blow in a row with `s` does, where it works for `who` (ThirdHit). The first line to go where a card is too tall.
static func third_line(s: ItemStack, who: Player) -> String:
	return NamesKo.THIRD_HITS.get(Gear.base(s.id), "") if who != null and who.third_on and not Thief.blades(who, s.id) else ""


## That a swing with `s` knocks a bolt out of the air, where it does for `who` (Swat). Goes before that one.
static func swat_line(s: ItemStack, who: Player) -> String:
	return NamesKo.SWAT if who != null and who.swat_on and Swat.can(who, s.id) else ""


## Beside the panel while the metal of a repair is hot (Hammer).
static func of_hammer(h: Hammer) -> Content:
	var c: Content = Content.new(NamesKo.recipe(h.recipe), h.piece.id)
	c.line(NamesKo.HAMMER_MENDED if h.recipe.is_repair() else NamesKo.HAMMER_MADE)
	return c


## Where an element is put on gear: once `who` had a crystal to put there.
static func _used_line(s: ItemStack, who: Player = null) -> String:
	var at: String = NamesKo.used_at(s.id)
	if at.is_empty() or s.max_durability() > 0 and who != null and not Element.CRYSTALS.any(who.inventory.has_seen):
		return ""
	return ("원소를 입히는 곳: " if ItemDB.get_def(s.id) != null and s.max_durability() > 0 else "재료로 쓰는 곳: ") + at  # gear is no material: it comes back


static func _left_line(s: ItemStack) -> String:
	return "내구 %d/%d%s" % [s.durability, s.max_durability(), " · 부서짐" if s.broken() else ""]


## The rows that set gear `next` beside `mine`, the piece it takes the place of (`label` says which): the damage or the defence, the durability
## left, and of the rest (the pool's flinch, the element) what changes. Better gold, worse rust, the same dim. `who`: as of_skill's. Empty
## without both or when nothing would change.
static func compare(label: String, mine: ItemStack, next: ItemStack, who: Player = null) -> Array:
	var out: Array = []
	if mine == null or next == null:
		return out
	var armor: bool = Gear.is_armor(next.id)
	var was: int = Gear.defence_of(mine) if armor else _damage(mine, who)
	var now: int = Gear.defence_of(next) if armor else _damage(next, who)
	var left: int = mine.durability if mine.max_durability() > 0 else -1
	var left_now: int = next.durability if next.max_durability() > 0 else -1
	var had: StringName = Element.working(mine)
	var has: StringName = Element.working(next)
	var held_firm: bool = armor and Gear.steady_piece(mine)
	var holds_firm: bool = armor and Gear.steady_piece(next)
	var shot_was: bool = armor and Gear.firm_shot(mine)
	var shot_now: bool = armor and Gear.firm_shot(next)
	var fire_was: bool = armor and Gear.fire_piece(mine)
	var fire_now: bool = armor and Gear.fire_piece(next)
	var dash: int = Gear.dash_cost(mine) if armor else 0
	var dash_now: int = Gear.dash_cost(next) if armor else 0
	if was == now and left == left_now and had == has and held_firm == holds_firm and shot_was == shot_now and fire_was == fire_now and dash == dash_now:
		return out
	out.append([label, UiText.DIM])
	if was != now or Element.plain(mine.id) != Element.plain(next.id):  # the same piece repaired or enchanted: only what changes
		out.append(["%s %d→%d" % ["방어" if armor else "피해", was, now], _better(now - was)])
	if left < 0 or left_now < 0:
		if left != left_now:
			out.append(["내구 %d" % left_now if left < 0 else NamesKo.NEVER_WEARS, UiText.INK])
	elif left != left_now:
		out.append(["내구 %d→%d" % [left, left_now], BAD if _low(next) else _better(left_now - left)])  # about to break is no gain
	if fire_was != fire_now:
		var says: String = NamesKo.COMPARE_FIRE_COAT if fire_now else NamesKo.COMPARE_FIRE_COAT_NOT
		if Gear.part_of(Element.plain(next.id)) == Gear.PART_HAT:
			says = NamesKo.COMPARE_FIRE_HAT if fire_now else NamesKo.COMPARE_FIRE_HAT_NOT
		out.append([says, _better(1 if fire_now else -1)])
	if held_firm != holds_firm:
		out.append([NamesKo.COMPARE_STEADY if holds_firm else NamesKo.COMPARE_FLINCHES, _better(1 if holds_firm else -1)])
	if shot_was != shot_now:
		out.append([NamesKo.COMPARE_SHOT if shot_now else NamesKo.COMPARE_SHOT_NOT, _better(1 if shot_now else -1)])
	if dash != dash_now:
		out.append(["%s %d→%d" % [NamesKo.COMPARE_DASH, dash, dash_now], _better(dash - dash_now)])
	if had != has:
		out.append(["%s→%s" % [NamesKo.ELEMENTS.get(had, NamesKo.NO_ELEMENT), NamesKo.ELEMENTS.get(has, NamesKo.NO_ELEMENT)],
			_better(-1 if has.is_empty() else 1 if had.is_empty() else 0)])
	return out


## At its last quarter (its durability line's rust).
static func _low(s: ItemStack) -> bool:
	return s.durability * 4 <= s.max_durability()


## That a recipe takes what `pinned`, the one kept on the screen, is then short of: in one row.
static func pin_takes(pinned: Crafting.Recipe) -> String:
	var text: String = NamesKo.pin_takes(pinned)
	return text if UiText.width(text) <= row_width() else NamesKo.PIN_TAKES_SHORT


## `texts` go off a recipe's card in turn while it is taller than it may be.
static func make_room(c: Content, texts: PackedStringArray) -> void:
	_fit(c, BESIDE_MAX_H, texts)


## Leaves lines of `texts` out of `c` in turn until it is no taller than `most`.
static func _fit(c: Content, most: int, texts: PackedStringArray) -> void:
	if height_of(c, rows_of(c).size()) > most:
		c.leave_icons_out()  # the first to go
	for text: String in texts:
		if height_of(c, rows_of(c).size()) <= most:
			return
		if text.contains("\n"):  # a note of two lines (note_of): its first goes before what repairs it
			var last: String = text.get_slice("\n", 1)
			c.reword(text, last)
			if height_of(c, rows_of(c).size()) <= most:
				return
			text = last
		c.leave_out([text])


## Card `c` of stack `s` ends with `line`, for which its own words make room (BAG_MAX_H).
static func end_with(c: Content, line: String, s: ItemStack, inv: Inventory, who: Player) -> void:
	c.line(line, BAD)
	_fit(c, BAG_MAX_H, [swat_line(s, who), third_line(s, who), with_hat(s, inv), note_of(s, inv), NamesKo.item_does(s.id, s.grade)])


static func _better(by: int) -> Color:
	return UiText.GOLD if by > 0 else BAD if by < 0 else UiText.DIM


## What a basic attack with weapon `s` does before the foe's side of it (the archer's with the collection's benefit).
static func _damage(s: ItemStack, who: Player) -> int:
	if Thief.blades(who, s.id):
		return Thief.damage(s, 0)
	var amount: int = Gear.attack_damage(s, Combat.attack_for(Gear.base(s.id)).damage)
	return Collection.arrow_damage(amount, who) if Combat.attack_for(Gear.base(s.id)).kind == Combat.Kind.ARROW else amount


## An item stack held, in the bag or in a chest, for the holder of `inv`: with what it would change (Gear.rival), which takes the place of the
## stations it goes to and of a durability line it says again (not of one about to break). BAG_MAX_H with the two rows of a chest's click under it: the
## third blow goes first (third_line), then who uses it, then the item's own words. A material: what it makes (Crafting.makes, `chests` those beside
## the open station), the first of all to go; a worn piece: what repairs it (note_of). `next`: the deed to do with it next (next_name).
static func of_gear(s: ItemStack, inv: Inventory, who: Player = null, chests: Array[WorldData.Chest] = [], next: StringName = &"") -> Content:
	var c: Content = of_stack(s, who)
	var deed: String = next_name(s.id, who.class_id(), next) if who != null else ""
	c.line(deed)
	if inv != null:
		var made: Array[Array] = Crafting.makes(s.id, who.class_id() if who != null else "", inv, chests)
		if test_own and who != null:
			made = made.filter(func(row: Array) -> bool: return Crafting.recipes().any(func(r: Crafting.Recipe) -> bool: return r.output == row[0] and r.allows(who.class_id())))
		c.icons(made)  # under the stations it goes to
		if not made.is_empty():  # they show what it is for: not in words as well
			c.reword(NamesKo.item_does(s.id, s.grade), NamesKo.item_does(s.id, s.grade, true))
			c.reword(NamesKo.item_note(s.id), NamesKo.item_note(s.id, true))
	var note: String = note_of(s, inv, chests)
	c.reword(NamesKo.item_note(s.id), note)
	c.second(with_hat(s, inv))
	var mine: ItemStack = _rival(inv, s, who)
	var rows: Array = compare(_against(inv, mine), mine, s, who)
	if mine != null and mine.max_durability() <= 0:
		rows = rows.filter(func(seg: Array) -> bool: return seg[0] != "내구 %d" % s.durability)  # its own line has it
	var spare: PackedStringArray = [swat_line(s, who), third_line(s, who), with_hat(s, inv), deed]
	if Talents.fits(s.id, s.rune):
		spare.append_array([_used_line(s, who), note])  # its talent's words before where another element is put on
	if rows.size() > 1:
		c.leave_out([_used_line(s, who)])
		if s.durability != mine.durability and mine.max_durability() > 0 and not _low(s):
			c.leave_out([_left_line(s)])
		var bare: Array = rows.filter(func(seg: Array) -> bool: return seg[0] not in [NamesKo.COMPARE_STEADY, NamesKo.COMPARE_SHOT, NamesKo.COMPARE_FIRE_COAT, NamesKo.COMPARE_FIRE_HAT])  # its own words above say those
		c.blocks.append(bare if bare.size() > 1 else rows)
		spare.append_array([note, NamesKo.item_does(s.id, s.grade)])
	_fit(c, BAG_MAX_H - 2 * UiText.LINE, spare)
	return c


## The item's note, for a worn piece of gear with what repairs it and how much of that `inv` has (`chests`: beside the open anvil): in as many lines,
## or where it would run over, on a line of its own (a number alone on the last line read as a stray).
static func note_of(s: ItemStack, inv: Inventory, chests: Array[WorldData.Chest] = []) -> String:
	var r: Crafting.Recipe = Crafting.recipe(StringName("repair_%s" % Element.plain(s.id))) if inv != null and s.worn() and Gear.repair_on else null
	var whole: String = NamesKo.item_note(s.id)
	if r == null:
		return whole
	var note: String = NamesKo.mend_note(s.id, r.inputs[0], Crafting.have_input(inv, r.inputs[0], chests))
	return note if UiText.wrap(note, row_width()).size() <= UiText.wrap(whole, row_width()).size() else note.replace(" " + NamesKo.MEND, "\n" + NamesKo.MEND)


## What an armour's own numbers leave unsaid: its defence with the hat that goes with it (Config.HAT_OF), the two together what the armour gave
## alone before there were hats. "" for anything else, for a broken one, and with a hat on.
static func with_hat(s: ItemStack, inv: Inventory) -> String:
	var hat: StringName = Config.HAT_OF.get(Element.plain(s.id), &"")
	if hat.is_empty() or s.broken() or inv == null or inv.piece(Gear.PART_HAT) != null:
		return ""
	return NamesKo.WITH_HAT.format({"hat": NamesKo.item(hat), "n": Gear.defence_of(s) + Gear.defence_of(ItemStack.new(hat, 1, 0))})


static func _rival(inv: Inventory, s: ItemStack, who: Player) -> ItemStack:
	return Gear.rival(inv, s, who.class_id() if who != null else "")


static func _against(inv: Inventory, mine: ItemStack) -> String:
	if mine == null:
		return ""
	return NamesKo.COMPARE_WORN if Gear.is_armor(mine.id) else NamesKo.COMPARE_HAND if mine == inv.stack_at(inv.selected) else NamesKo.COMPARE_BAG


## What making `r` would change (compare): a new piece beside the one it takes the place of, the piece it repairs or enchants before and after.
static func _recipe_change(r: Crafting.Recipe, inv: Inventory, who: Player) -> Array:
	if r.is_upgrade() or inv == null or Gear.max_durability(r.output) <= 0:
		return []
	# format-29: the piece after is the piece itself with only what the craft changes (Crafting.craft): what is cut into it and its tempered
	# uses stay, as they do when it is made.
	if r.is_repair():
		var worn: ItemStack = Gear.most_worn(inv, r.repair)
		if worn == null:
			return []
		var mended: ItemStack = worn.copy()
		mended.durability = mended.max_durability()
		return compare(NamesKo.COMPARE_REPAIR, worn, mended, who)
	if r.for_him():
		return []  # no number of it changes
	if r.enchants():
		var piece: ItemStack = Gear.to_enchant(inv, r.inputs[0].items())
		if piece == null or Element.working(piece).is_empty():  # nothing lost: the card's name says what it gets
			return []
		var enchanted: ItemStack = piece.copy()
		enchanted.id = r.output
		return compare(NamesKo.COMPARE_ENCHANT, piece, enchanted, who)
	var silver: ItemStack = Crafting.piece_for(r, inv) if r.forges else null
	if silver != null:
		return compare(NamesKo.COMPARE_FORGE, silver, Crafting.forged(r, silver), who)
	var made: ItemStack = ItemStack.new(r.output, 1, r.out_grade)
	var mine: ItemStack = _rival(inv, made, who)
	if r.forges and mine != null and not Element.of(mine.id).is_empty():  # the element comes with the silver one, which he has not got: nothing is said of it
		made.id = Element.variant(made.id, Element.of(mine.id))
	return compare(_against(inv, mine), mine, made, who)


## The card of part `part` (Gear.PARTS) with nothing on: how to put a piece of `inv` there on, or where one is made.
static func of_bare(part: StringName, inv: Inventory) -> Content:
	var c: Content = Content.new(NamesKo.PARTS[part] + " 칸")
	c.line(NamesKo.PART_EMPTY)
	var has: bool = inv.slots.any(func(s: ItemStack) -> bool: return s != null and Gear.part_of(s.id) == Gear.PARTS.find(part))
	c.line(NamesKo.part_wear(part) if has else NamesKo.part_make(part), keys(has))
	return c


## The weapon's row in the worn gear's panel: the vow he holds here (`held`, whatever he has in hand, no weapon too), the deed `weapon` goes by, what that was,
## what gives it its next name (`next`: Hud.next_for), and the other names it may have.
static func of_names(vow: Vow, weapon: ItemStack, class_id: String, next: StringName = &"", held: StringName = &"") -> Content:
	if weapon == null:
		var bare: Content = Content.new(NamesKo.WORN_NO_WEAPON)
		bare.line(NamesKo.vow_on(held, class_id) if not held.is_empty() else "", UiText.GOLD)
		return bare
	var by: StringName = vow.goes_by(weapon.id, class_id)
	var c: Content = Content.new(NamesKo.item_of_deed(Element.plain(weapon.id), weapon.grade, by, class_id), weapon.id)
	if not by.is_empty():
		c.line((NamesKo.FIRST_DONE if Config.FIRST_NAMES.has(by) else NamesKo.DEED_DONE).format({"asks": NamesKo.vow_asks(by, class_id)}))
	if Config.AFRESH_NAMES.has(by) and vow.fewest > 0:
		c.line(NamesKo.AFRESH_FEWEST.format({"n": vow.fewest}))
	c.line(NamesKo.vow_on(held, class_id) if not held.is_empty() else "", UiText.GOLD)
	c.line(next_name(weapon.id, class_id, next))
	var others: Array = vow.of_item(weapon.id, class_id).filter(func(id: StringName) -> bool: return id != by).map(func(id: StringName) -> String: return NamesKo.VOWS[id])
	if not others.is_empty():
		c.line(NamesKo.DEED_OTHERS % ", ".join(others), UiText.DIM)
		c.line(NamesKo.hint("rename"), keys())
		if height_of(c, rows_of(c).size()) > BAG_MAX_H:  # most of them there are, and a vow held: how many
			c.reword(NamesKo.DEED_OTHERS % ", ".join(others), NamesKo.DEED_OTHERS % ("%d가지" % others.size()))
	return c


## On `class_id`'s iron weapon: what done with it gives it its next name (`next`: FirstDeed.next); on his silver one the next vow (Main._next_silver); "" on
## anything else.
static func next_name(item: StringName, class_id: String, next: StringName) -> String:
	if next.is_empty() or not (Vow.is_iron(item, class_id) if Config.FIRST_NAMES.has(next) else Vow.is_silver(item, class_id)):
		return ""
	return NamesKo.next_name(next, class_id)


## The slot beside the hotbar: the worn piece it shows (Gear.frailest), or what goes there. `from`: where a Shift+click puts armour on now ("": nowhere, it sells or stores there).
static func of_armor(worn: ItemStack, from: String = "", inv: Inventory = null, chests: Array[WorldData.Chest] = []) -> Content:
	if worn == null:
		var c: Content = Content.new("입는 칸")
		c.line("입은 것이 없습니다.")
		var has: bool = inv != null and inv.slots.any(func(s: ItemStack) -> bool: return s != null and Gear.is_armor(s.id))
		c.line("입을 것을 손에 들고 클릭하면 입습니다.", keys(has))
		if not from.is_empty():
			c.line(from + " " + NamesKo.hint("wear"), keys(has))
		return c
	var c2: Content = of_stack(worn)
	c2.reword(NamesKo.item_note(worn.id), note_of(worn, inv, chests))
	c2.second(with_hat(worn, inv))
	c2.line("입고 있습니다 · 클릭하면 벗습니다", UiText.GOLD)
	_fit(c2, BAG_MAX_H, [with_hat(worn, inv)])
	return c2


## A material's line: its name, held / needed, and how many of it come out of `chests`. Where that is wider than a row (an input of several
## items) and one of them alone is taken, that one is named instead; still wider: how many come out of them on a line of its own.
static func _material(inv: Inventory, i: Crafting.Ingredient, chests: Array[WorldData.Chest]) -> PackedStringArray:
	var stored: int = Crafting.from_chests(inv, i, chests)
	var text: String = "%s %d/%d" % [NamesKo.ingredient(i), Crafting.have_input(inv, i, chests), i.count]
	if stored == 0:
		return PackedStringArray([text])
	var from: String = NamesKo.from_chests(stored)
	var taken: Array[Array] = Crafting.parts(inv, i, chests)
	if UiText.width(text + " · " + from) > row_width() and not i.others.is_empty() and taken.size() == 1:
		var id: StringName = taken[0][0]
		var one: Crafting.Ingredient = Crafting.Ingredient.new(id, i.count, i.grade)
		one.or_finer = i.or_finer
		text = "%s %d/%d" % [NamesKo.ingredient(one), Crafting.have_input(inv, one, chests), i.count]
	var whole: String = text + " · " + from
	return PackedStringArray([whole]) if UiText.width(whole) <= row_width() else PackedStringArray([text, from])


## What `steps` (Crafting.steps), made first for `r`, take of the bag and of `chests`: a line for each kind, one for how many of them all come out of the
## chests, and one for what is left of each.
static func _chain_lines(r: Crafting.Recipe, steps: Array[Crafting.Recipe], inv: Inventory, chests: Array[WorldData.Chest]) -> PackedStringArray:
	var times: Dictionary[Crafting.Recipe, int] = {}
	for by: Crafting.Recipe in steps:
		times[by] = times.get(by, 0) + 1
	var out: PackedStringArray = []
	var left: Dictionary[StringName, int] = {}
	var stored: int = 0
	for by: Crafting.Recipe in times:
		var takes: Crafting.Ingredient = Crafting.input_of(by.inputs[0], times[by])
		var says: String = NamesKo.chain(by, times[by], r.station)
		out.append(says if UiText.width(says) <= row_width() else NamesKo.chain(by, times[by]))
		left[takes.item] = Crafting.have_input(inv, takes, chests) - takes.count
		stored += Crafting.from_chests(inv, takes, chests)
	if stored > 0:
		out.append(NamesKo.CHAIN_STORED % stored)
	if not left.is_empty():
		out.append(NamesKo.chain_left(left, row_width()))
	return out


## A recipe at a crafting station for a player of `class_id` with `inv`: what it makes, its materials (held / needed, rust when short), why
## it may not be made now or which keys make it (`many`: and that a Shift+click makes several, where that works). Gear: what it would change
## (compare; `who`: as of_skill's). `batch`: how many times that would be now, said in place of the most it may be; `sums`: the materials as all
## of them together take. `whence`: where what is short is to be had (null: it is said to be short).
static func of_recipe(r: Crafting.Recipe, class_id: String, inv: Inventory, progress: WorldProgress, surface: WorldData = null,
		who: Player = null, chests: Array[WorldData.Chest] = [], many: bool = false, batch: Crafting.Batch = null, sums: bool = false,
		whence: Whence = null) -> Content:
	chests = Crafting.stores(r, chests)
	if batch != null and batch.times == 0:
		batch = null
	var c: Content = Content.new(NamesKo.recipe(r), r.icon())
	var does: String = NamesKo.recipe_does(r, class_id, r.is_upgrade() and not SurfaceGen.opened_by(surface, r.from_tier() + 1).is_empty())
	var does_short: String = NamesKo.element_does(r.output) if r.enchants() else ""
	var onto: String = ""
	if r.enchants() and not r.moves() and not r.for_him() and Gear.two_to_enchant(inv, r.inputs[0].items()):  # which of them, in the place of what becomes of it once broken
		var held: ItemStack = inv.stack_at(inv.selected)
		onto = NamesKo.ENCHANTS_HELD if held != null and held == Gear.to_enchant(inv, r.inputs[0].items()) else NamesKo.ENCHANTS_HOLD
		does_short += " " + onto
		does = does_short
	var change: Array = _recipe_change(r, inv, who)
	if not r.forges or change.is_empty():  # what it changes in the piece he has says it all
		c.line(does)
	if r.is_upgrade() and progress != null and progress.altar_tier > r.from_tier():
		c.line(NamesKo.UPGRADE_DONE, UiText.DIM)  # playtest 12-11 (dungeon2-10): done, nothing short; the next relic while there is one
		for n: Crafting.Recipe in Crafting.recipes() if progress.can_raise(surface) else []:
			if n.is_upgrade() and n.from_tier() == progress.altar_tier and not n.inputs.is_empty():
				c.line(NamesKo.upgrade_next(n.inputs[0].item), UiText.DIM)
				if height_of(c, rows_of(c).size()) > BESIDE_MAX_H:
					c.blocks.pop_back()
				break
		return c
	if not change.is_empty():
		c.blocks.append(change)
	var steps: Array[Crafting.Recipe] = Crafting.steps(r, class_id, inv, progress, surface, chests)
	var held_up: Array[Crafting.Ingredient] = Crafting.held_up_by(r, inv, chests)
	var cut: ItemStack = Crafting.piece_for(r, inv) if r.rune > 0 or r.stone > RuneStone.NONE else null
	var which: bool = cut != null and Crafting.two_for(r, inv)
	var over: bool = cut != null and r.rune > 0 and Talents.fits(cut.id, cut.rune)
	var block: Array = []
	for one: Crafting.Ingredient in Crafting.as_paid(r, inv).inputs:
		var i: Crafting.Ingredient = Crafting.input_of(one, batch.times) if sums and batch != null else one
		var have: int = Crafting.have_input(inv, i, chests)
		if have == 0 and not steps.is_empty() and Crafting.made_here(r, one, chests) != null:
			continue  # all of it is made first: its line below says how many
		var color: Color = BAD if have < i.count and held_up.has(one) else UiText.INK
		var says: PackedStringArray = [NamesKo.cuts_into(cut, inv)] if which and over and one == r.inputs[0] else _material(inv, i, chests)
		if not r.call.is_empty() and have < i.count:
			says[0] += NamesKo.or_crystals(r, inv)
		block.append([says[0], color])
		if says.size() > 1:
			c.blocks.append(block)
			c.line(says[1], color)
			block = []
	if block.size() > 0:
		c.blocks.append(block)
	var made_first: PackedStringArray = _chain_lines(r, steps, inv, chests)
	for text: String in made_first:
		c.line(text)
	var why: String = Crafting.refusal(r, class_id, inv, progress, surface, chests)
	if r.rune > 0:
		if over:
			c.line(NamesKo.talent_goes(cut.rune), BAD)
	elif not r.classes.is_empty() and r.allows(class_id) and not r.gleams:
		c.line(NamesKo.refusal(r.class_refusal(), "recipe"), UiText.DIM)
	var held: Array = Vow.holding(r.vow, who) if not r.vow.is_empty() and who != null and why.is_empty() else []
	if Vow.number(r.vow, "bare", class_id) > 0:  # what he wears at the bench he takes off down there
		c.line(NamesKo.DAY_BARE_WARNS, BAD)
		c.line(NamesKo.DAY_BARE_BREAKS)
	elif not held.is_empty():
		c.line(NamesKo.VOW_HOLDS.format({"held": NamesKo.held(held)}), BAD)
	if r.moves() and why.is_empty():
		c.line(NamesKo.move_costs(r))
	if why.is_empty():
		c.line(NamesKo.hint("repair" if r.is_repair() else "move" if r.moves() else "talent" if r.rune > 0 else "gleam" if r.gleams else "stone" if r.stone > RuneStone.NONE else "enchant" if r.enchants() else "call" if not r.call.is_empty() else "day" if r.tomb or r.day else ("raise" if r.is_upgrade() else "craft")), keys())
	else:
		c.line(NamesKo.refusal(why, "recipe"), BAD)
	if not change.is_empty() and height_of(c, rows_of(c).size()) > BESIDE_MAX_H:
		# Of its words what the numbers do not say stays (the sickle reaps, what the new element does).
		var rest: String = does_short if r.enchants() else "" if r.is_repair() else NamesKo.item_does_too(r.output, r.out_grade)
		c.reword(does, rest)
		if height_of(c, rows_of(c).size()) > BESIDE_MAX_H:
			change.remove_at(0)  # what it is set beside
		if not onto.is_empty() and height_of(c, rows_of(c).size()) > BESIDE_MAX_H:
			c.reword(rest, onto)  # the longest name there is: which of two it goes on stays
		_fit(c, BESIDE_MAX_H, [rest])
		if r.forges and height_of(c, rows_of(c).size()) > BESIDE_MAX_H:  # beside the rare coat's dash: the pool its silver stood in goes unsaid, the fire is new
			change.assign(change.filter(func(seg: Array) -> bool: return seg[0] != NamesKo.COMPARE_STEADY))
	# Playtest 12-11 (craft-7): the item's own lines, as its card in the bag says them (who uses it or where it goes, dim; what a click with it
	# does to its holder, rust), over the last line while the card stays BESIDE_MAX_H tall: the warning first. (dungeon2-10) An upgrade short of
	# the saint's relic: where it comes from. Not a build piece's: what it takes to put up and how to take it down were read as said of this window.
	# What is short is red already: where it is to be had instead, unless that is too long for what stands there.
	var short: String = NamesKo.refusal(why, "recipe")
	var from: String = ""
	for says: String in whence.says(r, inv, chests) if whence != null and why == Crafting.WHY_MISSING else PackedStringArray():
		c.reword(short, says)
		if height_of(c, rows_of(c).size()) <= BESIDE_MAX_H:
			from = says
			break
		c.reword(says, short)
	var extras: Array[Array] = []
	if not r.is_upgrade() and not r.is_repair() and not r.enchants() and not r.sets_fight():
		extras = [[NamesKo.TOWER_AXE if Forest.fells(r.output) > 0 and progress != null and Belfry.wants_wood(progress) else "", UiText.INK], [NamesKo.item_warns(r.output) if r.classes.is_empty() or r.classes.has(class_id) else "", BAD], [with_hat(ItemStack.new(r.output, 1, r.out_grade), inv), UiText.INK], ["" if NamesKo.only_made(r) or Building.PIECES.has(r.output) else NamesKo.item_note(r.output), UiText.DIM]]
		if r.forges:  # which of two, and what it loses: nothing
			var two: bool = Crafting.two_for(r, inv)
			extras.push_front([NamesKo.forge_keeps(Crafting.piece_for(r, inv), row_width()), UiText.DIM])
			extras.push_front([(NamesKo.FORGES_HELD if Crafting.piece_for(r, inv) == inv.stack_at(inv.selected) else NamesKo.FORGES_HOLD) if two else "", UiText.INK])
	elif from.is_empty() and r.inputs.any(func(i: Crafting.Ingredient) -> bool: return NamesKo.RELIC_FROM.has(i.item) and Crafting.have_input(inv, i) < i.count):
		extras = [[NamesKo.RELIC_FROM[r.inputs[0].item], UiText.DIM]]
	elif r.rune > 0:
		extras = [["" if over or not which else NamesKo.CUTS_HELD if cut == inv.stack_at(inv.selected) else NamesKo.CUTS_HOLD, UiText.INK],
			[NamesKo.TALENT_STAYS, UiText.DIM]]
	elif r.stone > RuneStone.NONE and which:
		extras = [[NamesKo.SETS_HELD if cut == inv.stack_at(inv.selected) else NamesKo.SETS_HOLD, UiText.INK]]
	if not extras.is_empty():
		var at: int = c.blocks.size() - 1
		for extra: Array in extras:
			var text: String = extra[0]
			if text.is_empty():
				continue
			c.blocks.insert(at, [[text, extra[1]]])
			if height_of(c, rows_of(c).size()) > BESIDE_MAX_H:
				c.blocks.remove_at(at)
	if many and why.is_empty() and Crafting.makes_many(r) and steps.is_empty():
		c.line(NamesKo.hint("craft_many") if batch == null else NamesKo.batch(batch), keys())
		if height_of(c, rows_of(c).size()) > BESIDE_MAX_H:  # no row left: both in the last one, the keys unsaid
			c.blocks.pop_back()
			c.reword(NamesKo.hint("craft"), NamesKo.hint("craft_or_many") if batch == null else NamesKo.batch(batch, not (sums and batch.spares)))  # Shift held: why it leaves off before what one click does
	if not r.vow.is_empty() and not r.day:
		vow_words(c, r, class_id)
	if height_of(c, rows_of(c).size()) > BESIDE_MAX_H:  # materials of three digits, each with its chest's share in a line of its own
		c.leave_out([does])
	if not made_first.is_empty() and height_of(c, rows_of(c).size()) > BESIDE_MAX_H:  # three materials and a chest's share of one: what is left over goes unsaid
		c.leave_out([made_first[-1]])
	if r.forges and height_of(c, rows_of(c).size()) > BESIDE_MAX_H:  # and that it is whole again
		change.assign(change.filter(func(seg: Array) -> bool: return not str(seg[0]).begins_with("내구 ")))
	return c


## The first line of the card `c` of a boss's vow, as much as it has the room for: what is asked, the name it gives, and that a broken one costs only that.
## In a session (`shared`) what is asked more there goes before the last, which he hears as he takes the vow.
static func vow_words(c: Content, r: Crafting.Recipe, class_id: String, shared: bool = false) -> void:
	var does: String = NamesKo.recipe_does(r, class_id)
	var brief: String = does if r.tomb else NamesKo.vow_does(NamesKo.VOW_DOES_SHORT, r, class_id)
	var forms: PackedStringArray = [does, brief]
	if shared:
		var near: bool = Vow.number(r.vow, "near", class_id) > 0
		for more: String in [NamesKo.VOW_SHARE_SHORT, NamesKo.VOW_SHARE] as Array[String]:
			more = NamesKo.VOW_SHARE_NEAR if near else more
			forms = PackedStringArray(["%s %s." % [does, more], "%s %s." % [brief, more]]) + forms
	elif not r.tomb:
		forms = PackedStringArray([NamesKo.vow_does(NamesKo.VOW_DOES_STILL, r, class_id), NamesKo.vow_does(NamesKo.VOW_DOES_SHORT_STILL, r, class_id)]) + forms
	for words: String in forms:
		c.blocks[0] = [[words, UiText.INK]]
		if height_of(c, rows_of(c).size()) <= BESIDE_MAX_H:
			return


## Playtest 12-11 (start-9): the skill slot `slot` (Skills.Slot) of class `class_id`: the skill's name and icon, what it does
## (NamesKo.skill_does), the weapon it needs (slot 2), what the signature spends and how its meter fills, the cooldown. The choice slot
## with nothing in it says what opens it (SkillState.door), or that this game has none. `held`: the stack in hand (a weapon skill's damage is with that weapon, Skills.weapon_damage's rule). `who`:
## the player (the archer's arrows with the collection's benefit, Collection.arrow_damage; null: without).
static func of_skill(class_id: String, slot: int, held: ItemStack = null, who: Player = null) -> Content:
	if slot == Skills.Slot.CHOICE and who != null and not Skills.slot_skill(who, slot).is_empty():
		return of_choice(Skills.slot_skill(who, slot), who)
	if slot == Skills.Slot.CHOICE:
		var none: Content = Content.new(NamesKo.SKILL_CHOICE)
		none.picture = SkillIcons.lock_texture()
		if who != null and who.skills.door >= 0:
			none.line(NamesKo.choice_shut(class_id, Config.CHOICE_OPENS[0], true))
			none.line(NamesKo.deeds_now(_on_page(who)), UiText.DIM)
		else:
			none.line(NamesKo.SKILL_CHOICE_NONE, UiText.DIM)
		return none
	var id: StringName = Skills.kit_skill(class_id, slot)
	var c: Content = Content.new(NamesKo.skill(id))
	c.picture = SkillIcons.texture_for(id)
	var with_it: bool = slot == Skills.Slot.WEAPON and held != null and Gear.base(held.id) == Combat.class_weapon(class_id)
	var hurts: int = Gear.attack_damage(held, Skills.num_i(id, "damage")) if with_it else -1
	if Skills.CLASS_GEAR_SKILLS.has(id) and who != null:
		hurts = Skills.class_damage(who, Skills.num_i(id, "damage"))  # the best weapon of his class in the bag
	if id == Skills.PIERCING_ARROW or id == Skills.FAN_SHOT:
		hurts = Collection.arrow_damage(hurts if hurts >= 0 else Skills.num_i(id, "damage"), who)
	var most: int = -1
	if id == Skills.ARROW_RAIN:
		hurts = Collection.arrow_damage(_with_best(who, Skills.focus_damage(Skills.signature_cost(class_id))), who)
		most = Collection.arrow_damage(_with_best(who, Skills.focus_damage(Skills.resource_cap(class_id))), who)
	if class_id == Thief.ID and who != null:
		hurts = Thief.skill_damage(who, id, Skills.signature_cost(class_id), held if with_it else null)
		most = Thief.skill_damage(who, id, Skills.resource_cap(class_id), held if with_it else null)
	c.line(NamesKo.skill_does(id, hurts, most))
	c.line(NamesKo.skill_answers(id), UiText.DIM)
	c.line(NamesKo.skill_on_boss(id), UiText.DIM)
	if (id == Skills.HEAL or id == Skills.GROUND_SLAM) and Collection.boon(who):
		c.line(NamesKo.benefit(StringName(class_id)), UiText.GOLD)
	if slot == Skills.Slot.WEAPON:
		c.line(NamesKo.SKILL_NEEDS_WEAPON % NamesKo.josa(NamesKo.item(Combat.class_weapon(class_id)), "을", "를"), UiText.DIM)
	if slot == Skills.Slot.SIGNATURE:
		var cost: int = Skills.signature_cost(class_id)
		if Skills.resource_cap(class_id) <= 0:
			c.line(NamesKo.SKILL_SPENDS_HERBS % cost, UiText.GOLD)
		elif class_id == "archer":
			c.line(NamesKo.SKILL_SPENDS_ALL % cost, UiText.GOLD)
		elif class_id == Thief.ID:
			c.line(NamesKo.THIEF_SPENDS % cost, UiText.GOLD)
		else:
			c.line(NamesKo.SKILL_SPENDS % [NamesKo.RESOURCES.get(class_id, ""), cost], UiText.GOLD)
		c.line(NamesKo.resource_how(class_id), UiText.DIM)
	c.line(NamesKo.skill_rests(id), UiText.DIM)
	return c


static func _with_best(who: Player, damage: int) -> int:
	return Skills.class_damage(who, damage) if who != null else damage


## Choice skill `id` as player `who` would do it.
static func of_choice(id: StringName, who: Player) -> Content:
	var c: Content = Content.new(NamesKo.skill(id))
	c.picture = SkillIcons.texture_for(id)
	if id == Thief.CHAIN:
		var blows: PackedInt32Array = Thief.chain_blows(who)
		c.line(NamesKo.skill_does(id, blows[0], blows[-1]))
	else:
		c.line(NamesKo.skill_does(id, Skills.choice_damage(who, id)))
	c.line(NamesKo.skill_rests(id), UiText.DIM)
	if Skills.shut(who, id):
		c.line(NamesKo.choice_shut(who.class_id(), Config.CHOICE_OPENS[Skills.choices(who.class_id()).find(id)], false), UiText.GOLD)
		c.line(NamesKo.deeds_now(_on_page(who)), UiText.DIM)
	return c


## How many entries the page of `who`'s class has in the world he is in.
static func _on_page(who: Player) -> int:
	var page: Collection = Collection.of(who.data)
	return page.page_count(who.class_id()) if page != null else 0


## Benefit `which` of the collection `col` (CollectionPanel.pointed): in full, and what it takes.
static func of_benefit(which: StringName, col: Collection) -> Content:
	var c: Content = Content.new(NamesKo.benefit(which))
	c.picture = CollectionPanel.mark_texture(which)
	c.line(NamesKo.benefit_does(which))
	if col.benefit(which):
		c.line(NamesKo.BENEFIT_TAKEN, UiText.GOLD)
	else:
		c.line(NamesKo.benefit_takes(which, Collection.needed_for(which)), UiText.GOLD)
		c.line(NamesKo.deeds_now(col.counted_for(which)), UiText.DIM)
	return c


## The crafting panel with nothing to make yet: what is made there, and how its rows come.
static func of_empty_station(kind: StringName) -> Content:
	var c: Content = Content.new(NamesKo.station(kind), Crafting.station_icon(kind))
	var does: String = NamesKo.station_does(kind)
	c.line(does if not does.is_empty() else "아직 아는 제작법이 없습니다.")
	c.line("재료를 손에 넣으면 제작법이 나타납니다.", UiText.DIM)
	return c


## The merchant's offer `index`: the item, its price and stock, why it may not be bought now. `restock`: his restock period in ticks. Gear: what
## it would change (compare; `who`: as of_skill's). `day`: ShopPanel.day.
static func of_offer(shop: Shop, inv: Inventory, index: int, restock: int, who: Player = null, day: WorldProgress = null) -> Content:
	var o: Shop.Offer = Shop.offer_at(index)
	if o == null:
		return null
	var c: Content = Content.new(NamesKo.item(o.item, o.grade), o.item)
	var new_to_him: bool = Element.CRYSTALS.has(o.item) and not Element.CRYSTALS.any(inv.has_seen)
	c.line(NamesKo.CRYSTAL_NEW.format({"element": NamesKo.ELEMENTS[Element.ALL[Element.CRYSTALS.find(o.item)]]}) if new_to_him else NamesKo.item_does(o.item, o.grade))
	c.line(NamesKo.item_note(o.item), UiText.DIM)
	var piece: ItemStack = ItemStack.new(o.item, 1, o.grade)
	c.second(with_hat(piece, inv))
	var mine: ItemStack = _rival(inv, piece, who)
	var change: Array = compare(_against(inv, mine), mine, piece, who)
	if not change.is_empty():
		c.blocks.append(change)
	var left: int = shop.left_of(o.item)
	# Ivory, as in its entry: gold is what the merchant pays (ShopPanel.BUYS_TOO, of_sale).
	c.blocks.append([["값 은화 %d" % o.price, UiText.INK if Shop.money_in(inv) >= o.price else BAD],
		["남은 수 %d" % left, UiText.INK if left > 0 else BAD]])
	c.line("남은 수는 %s마다 찹니다" % NamesKo.span(restock) if restock > 0 else "", UiText.DIM)
	var why: String = shop.buy_refusal(inv, index, day)
	if why.is_empty():
		c.line(NamesKo.hint("buy"), keys())
	else:
		c.line(NamesKo.SOLD_OUT if why == Shop.WHY_SOLD_OUT and restock > 0 else NamesKo.refusal(why), BAD)
	_fit(c, BAG_MAX_H, [NamesKo.item_note(o.item), with_hat(piece, inv)])
	return c


## A stack of the player's at the merchant: the item, what it sells for and, with `day` (ShopPanel.day), what he still buys of its lane. `stay`: the line of
## the right click there (ChestPanel.stay_hint), if it is of what his key sells at once.
static func of_sale(s: ItemStack, inv: Inventory = null, who: Player = null, day: WorldProgress = null, stay: String = "") -> Content:
	var c: Content = of_gear(s, inv, who)
	if s.id == ItemDB.MONEY:
		return c
	for drawn: bool in [false, true]:
		var note: String = NamesKo.item_note(s.id, drawn)
		for words: String in NamesKo.SELLS:
			if note.ends_with(words):
				c.reword(note, note.trim_suffix(words).strip_edges())
	var each: int = Shop.pays_for_stack(s)
	if each <= 0:
		c.line(NamesKo.refusal(Shop.WHY_WORN_OUT if Shop.pays_for(s.id) > 0 else Shop.WHY_NOT_BOUGHT), BAD)
		_fit(c, BAG_MAX_H, [swat_line(s, who), third_line(s, who), with_hat(s, inv), note_of(s, inv), NamesKo.item_does(s.id, s.grade)])
		return c
	var still: int = Shop.still_buys(s.id, day)
	if still <= 0:
		c.line(NamesKo.still_buys(Shop.lane_of(s.id), 0), BAD)
		_fit(c, BAG_MAX_H, [swat_line(s, who), third_line(s, who), with_hat(s, inv), note_of(s, inv), NamesKo.item_does(s.id, s.grade)])
		return c
	var n: int = mini(s.count, Shop.takes(still, each))
	if s.count == 1:
		c.line("팔면 은화 %d" % each, UiText.GOLD)
	else:
		c.blocks.append([["하나에 은화 %d" % each, UiText.GOLD], [("모두 %d" if n == s.count else "%d개에 %%d" % n) % (each * n), UiText.GOLD]])
	if day != null:
		c.line(NamesKo.still_buys(Shop.lane_of(s.id), still), UiText.DIM)
	c.line(NamesKo.hint("sell" if s.count > 1 else "sell_one"), keys(inv == null or Shop.sell_refusal(inv, inv.slots.find(s), false, day).is_empty()))
	if not stay.is_empty():
		c.line(stay, keys())
	_fit(c, BAG_MAX_H, [swat_line(s, who), third_line(s, who), with_hat(s, inv), note_of(s, inv), NamesKo.item_does(s.id, s.grade)])
	return c


## The innkeeper's table (VillageTales): what each who lives in the village of `v` wants today, how much of it bag `inv` has, and what it pays. What two of
## them want is counted once: the second has what the first leaves.
static func of_table(v: VillagerTalk.Visit, p: WorldProgress, inv: Inventory) -> Content:
	var c: Content = Content.new(NamesKo.BOARD)
	var spoken: Dictionary[StringName, int] = {}
	for id: StringName in VillagerTalk.IDS:
		if not VillagerTalk.lives(v.data, id):
			continue
		var r: VillagerTalk.Request = v.open_request(id, p)
		if r == null:
			c.blocks.append([[NamesKo.villager(id), UiText.DIM], [NamesKo.BOARD_NOT_YET if v.waits(id, p) else NamesKo.BOARD_DONE, UiText.DIM]])
			continue
		var taken: int = spoken.get(r.item, 0)
		var have: int = clampi(VillagerTalk.held(inv, r.item) - taken, 0, r.count)
		spoken[r.item] = taken + have
		c.blocks.append([[NamesKo.villager(id), UiText.INK], [NamesKo.BOARD_PAYS.format({"money": r.reward}), UiText.DIM]])
		c.blocks.append([["", UiText.INK], [NamesKo.wanted_of(r.item, have, r.count), UiText.GOLD if have >= r.count else UiText.INK]])  # set in under the name
	if not spoken.is_empty():
		c.line(NamesKo.BOARD_HOW, UiText.DIM)
	elif EveningPot.all_served(v.data):
		c.line(NamesKo.BOARD_POT, UiText.GOLD)
	return c


## A collection entry (Config.COLLECTION_ENTRIES row): how it is registered, how far it is. One nobody can come at yet, with the altar at tier `altar`: its name.
static func of_entry(row: Dictionary, col: Collection, altar: int = Config.ALTAR_TIER_MAX) -> Content:
	var id: StringName = row["id"]
	var c: Content = Content.new(NamesKo.entry(id))
	if Collection.shut(row, altar) and not col.has(id):
		c.line(NamesKo.entry_shut(row), UiText.DIM)
		return c
	c.line(NamesKo.entry_how(row))
	var need: int = row["count"]
	var unit: String = row["unit"]
	var far: Array = ["아직 등록하지 않았습니다", UiText.DIM]
	if col.has(id):
		far = ["등록했습니다", UiText.GOLD]
	elif need > 1:
		far = ["지금까지 %d/%d" % [mini(col.progress_of(id), need), need], UiText.DIM]
	c.blocks.append([[NamesKo.UNITS[unit], CollectionPanel.UNIT_COLOURS[unit]], far])
	return c
