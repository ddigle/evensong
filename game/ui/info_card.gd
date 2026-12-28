class_name InfoCard
extends Node2D
## 2-3 text: the card that says what the hovered or selected thing is (ui/hud.gd makes its content every frame a panel is open and puts it
## at the left of the inventory grid, or beside the crafting / collection panel). One card, one look: the item's icon and name in gold over
## the panels' gold line, then wrapped lines (NamesKo): what it does (ivory), who or where (dim), numbers, why it may not be done now (rust),
## what a click does (dim). View only; the words come from NamesKo, the rules' answers from Crafting.refusal, Shop.buy_refusal, ...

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


## What a card says: an icon and a title, then its blocks: each an Array of [text, colour]. One alone wraps; several flow on rows.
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

	## Takes the lines that say one of `texts` out.
	func leave_out(texts: PackedStringArray) -> void:
		for i: int in range(blocks.size() - 1, -1, -1):
			var first: Array = blocks[i][0]
			if blocks[i].size() == 1 and texts.has(str(first[0])):
				blocks.remove_at(i)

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
	return 2 * PAD + (HEADER if not c.title.is_empty() else 0) + n * UiText.LINE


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
		for seg: Array in row:
			var x: int = seg[0]
			var text: String = seg[1]
			var color: Color = seg[2]
			UiText.draw(self, at + Vector2i(x, 0), text, color)
		at.y += UiText.LINE


func _frame(r: Rect2i, color: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), color)
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), color)


# --- what the cards say ------------------------------------------------------------------------------------------------------

## An item stack: what it does, who or where, the stations that take it, how worn it is.
static func of_stack(s: ItemStack) -> Content:
	var c: Content = Content.new(NamesKo.item(s.id, s.grade), s.id)
	if s.broken() and (Gear.is_armor(s.id) or Config.GEAR_DAMAGE_PCT.has(Element.plain(s.id))):
		c.line(NamesKo.gear_broken(s.id), BAD)  # what it does now, not what it did
	else:
		c.line(NamesKo.item_does(s.id, s.grade))
	c.line(NamesKo.item_note(s.id), UiText.DIM)
	c.line(NamesKo.item_warns(s.id), BAD)
	var at: String = NamesKo.used_at(s.id)
	c.line("재료로 쓰는 곳: " + at if not at.is_empty() else "", UiText.DIM)
	var full: int = s.max_durability()
	if full > 0:
		var low: bool = s.durability * 4 <= full
		c.line("내구 %d/%d%s" % [s.durability, full, " · 부서짐" if s.broken() else ""], BAD if low else UiText.INK)
	return c


## The armour slot: the worn piece, or what goes there.
static func of_armor(worn: ItemStack) -> Content:
	if worn == null:
		var c: Content = Content.new("갑옷 칸")
		c.line("입은 갑옷이 없습니다.")
		c.line("갑옷을 손에 들고 클릭하면 입습니다.", UiText.DIM)
		return c
	var c2: Content = of_stack(worn)
	c2.line("입고 있습니다 · 클릭하면 벗습니다", UiText.GOLD)
	return c2


## A recipe at a crafting station for a player of `class_id` with `inv`: what it makes, its materials (held / needed, rust when short), why
## it may not be made now or which keys make it.
static func of_recipe(r: Crafting.Recipe, class_id: String, inv: Inventory, progress: WorldProgress, surface: WorldData = null) -> Content:
	var c: Content = Content.new(NamesKo.recipe(r), r.output)
	c.line(NamesKo.recipe_does(r))
	if r.is_upgrade() and progress != null and progress.altar_tier > r.from_tier():
		c.line(NamesKo.UPGRADE_DONE, UiText.DIM)  # playtest 12-11 (dungeon2-10): done, nothing short; the next relic while there is one
		for n: Crafting.Recipe in Crafting.recipes() if progress.can_raise() else []:
			if n.is_upgrade() and n.from_tier() == progress.altar_tier and not n.inputs.is_empty():
				c.line(NamesKo.upgrade_next(n.inputs[0].item), UiText.DIM)
				if height_of(c, rows_of(c).size()) > BESIDE_MAX_H:
					c.blocks.pop_back()
				break
		return c
	var block: Array = []
	for i: Crafting.Ingredient in r.inputs:
		var have: int = Crafting.have_input(inv, i)
		block.append(["%s %d/%d" % [NamesKo.ingredient(i), have, i.count],
			UiText.INK if have >= i.count else BAD])
	if block.size() > 0:
		c.blocks.append(block)
	var why: String = Crafting.refusal(r, class_id, inv, progress, surface)
	if not r.classes.is_empty() and r.allows(class_id):
		c.line(NamesKo.refusal(r.class_refusal(), "recipe"), UiText.DIM)
	if why.is_empty():
		c.line(NamesKo.hint("repair" if r.is_repair() else "enchant" if r.enchants() else ("raise" if r.is_upgrade() else "craft")), UiText.DIM)
	else:
		c.line(NamesKo.refusal(why, "recipe"), BAD)
	# Playtest 12-11 (craft-7): the item's own lines, as its card in the bag says them (who uses it or where it goes, dim; what a click with it
	# does to its holder, rust), over the last line while the card stays BESIDE_MAX_H tall: the warning first. (dungeon2-10) An upgrade short of
	# the saint's relic: where it comes from.
	var extras: Array[Array] = []
	if not r.is_upgrade() and not r.is_repair() and not r.enchants():
		extras = [[NamesKo.item_warns(r.output), BAD], [NamesKo.item_note(r.output), UiText.DIM]]
	elif r.inputs.any(func(i: Crafting.Ingredient) -> bool: return i.item == Config.SAINT_RELIC and Crafting.have_input(inv, i) < i.count):
		extras = [[NamesKo.SAINT_RELIC_FROM, UiText.DIM]]
	if not extras.is_empty():
		var at: int = c.blocks.size() - 1
		for extra: Array in extras:
			var text: String = extra[0]
			if text.is_empty():
				continue
			c.blocks.insert(at, [[text, extra[1]]])
			if height_of(c, rows_of(c).size()) > BESIDE_MAX_H:
				c.blocks.remove_at(at)
	return c


## Playtest 12-11 (start-9): the skill slot `slot` (Skills.Slot) of class `class_id`: the skill's name and icon, what it does
## (NamesKo.skill_does), the weapon it needs (slot 2), what the signature spends and how its meter fills, the cooldown. The choice slot
## (● R42: none in the slice) says so. `held`: the stack in hand (a weapon skill's damage is with that weapon, Skills.weapon_damage's rule). `who`:
## the player (the archer's arrows with the collection's benefit, Collection.arrow_damage; null: without).
static func of_skill(class_id: String, slot: int, held: ItemStack = null, who: Player = null) -> Content:
	if slot == Skills.Slot.CHOICE and who != null and not Skills.slot_skill(who, slot).is_empty():
		return of_choice(Skills.slot_skill(who, slot), who)
	if slot == Skills.Slot.CHOICE:
		var none: Content = Content.new(NamesKo.SKILL_CHOICE)
		none.picture = SkillIcons.lock_texture()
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
	c.line(NamesKo.skill_does(id, hurts))
	if slot == Skills.Slot.WEAPON:
		c.line(NamesKo.SKILL_NEEDS_WEAPON % NamesKo.josa(NamesKo.item(Combat.class_weapon(class_id)), "을", "를"), UiText.DIM)
	if slot == Skills.Slot.SIGNATURE:
		var cost: int = Skills.signature_cost(class_id)
		if Skills.resource_cap(class_id) <= 0:
			c.line(NamesKo.SKILL_SPENDS_HERBS % cost, UiText.GOLD)
		elif class_id == "archer":
			c.line(NamesKo.SKILL_SPENDS_ALL % cost, UiText.GOLD)
		else:
			c.line(NamesKo.SKILL_SPENDS % [NamesKo.RESOURCES.get(class_id, ""), cost], UiText.GOLD)
		c.line(NamesKo.resource_how(class_id), UiText.DIM)
	var cool: int = Skills.cooldown_ticks(id)
	if cool > 0:
		c.line(NamesKo.SKILL_COOLDOWN % NamesKo.span(cool), UiText.DIM)
	return c


## Choice skill `id` as player `who` would do it.
static func of_choice(id: StringName, who: Player) -> Content:
	var c: Content = Content.new(NamesKo.skill(id))
	c.picture = SkillIcons.texture_for(id)
	c.line(NamesKo.skill_does(id, Skills.class_damage(who, Skills.num_i(id, "damage"))))
	c.line(NamesKo.SKILL_COOLDOWN % NamesKo.span(Skills.cooldown_ticks(id)), UiText.DIM)
	return c


## The crafting panel with nothing to make yet.
static func of_empty_station(kind: StringName) -> Content:
	var c: Content = Content.new(NamesKo.station(kind), Crafting.station_icon(kind))
	c.line("아직 아는 제작법이 없습니다.")
	c.line("재료를 손에 넣으면 나타납니다.", UiText.DIM)
	return c


## The merchant's offer `index`: the item, its price and stock, why it may not be bought now. `restock`: his restock period in ticks.
static func of_offer(shop: Shop, inv: Inventory, index: int, restock: int) -> Content:
	var o: Shop.Offer = Shop.offer_at(index)
	if o == null:
		return null
	var c: Content = Content.new(NamesKo.item(o.item, o.grade), o.item)
	c.line(NamesKo.item_does(o.item, o.grade))
	c.line(NamesKo.item_note(o.item), UiText.DIM)
	var left: int = shop.left_of(o.item)
	c.blocks.append([["값 은화 %d" % o.price, UiText.GOLD if Shop.money_in(inv) >= o.price else BAD],
		["남은 수 %d" % left, UiText.INK if left > 0 else BAD]])
	c.line("%s마다 다시 채웁니다" % NamesKo.span(restock) if restock > 0 else "", UiText.DIM)
	var why: String = shop.buy_refusal(inv, index)
	if why.is_empty():
		c.line(NamesKo.hint("buy"), UiText.DIM)
	else:
		c.line(NamesKo.refusal(why), BAD)
	return c


## A stack of the player's at the merchant: the item and what it sells for.
static func of_sale(s: ItemStack) -> Content:
	var c: Content = of_stack(s)
	if s.id == ItemDB.MONEY:
		return c
	var each: int = Shop.pays_for_stack(s)
	if each <= 0:
		c.line(NamesKo.refusal(Shop.WHY_WORN_OUT if Shop.pays_for(s.id) > 0 else Shop.WHY_NOT_BOUGHT), BAD)
		return c
	if s.count == 1:
		c.line("팔면 은화 %d" % each, UiText.GOLD)
	else:
		c.blocks.append([["하나에 은화 %d" % each, UiText.GOLD], ["모두 %d" % (each * s.count), UiText.GOLD]])
	c.line(NamesKo.hint("sell" if s.count > 1 else "sell_one"), UiText.DIM)
	return c


## A collection entry (Config.COLLECTION_ENTRIES row): how it is registered, how far it is.
static func of_entry(row: Dictionary, col: Collection) -> Content:
	var id: StringName = row["id"]
	var c: Content = Content.new(NamesKo.entry(id))
	c.line(NamesKo.entry_how(row))
	var need: int = row["count"]
	if col.has(id):
		c.line("등록했습니다", UiText.GOLD)
	elif need > 1:
		c.line("지금까지 %d/%d" % [mini(col.progress_of(id), need), need], UiText.DIM)
	else:
		c.line("아직 등록하지 않았습니다", UiText.DIM)
	return c
