class_name CraftingPanel
extends Node2D
## M6a: the crafting panel (○ gameplay-design §1 "Tab 인벤토리·제작", §3.5 "작업대 근처에서 Tab"), drawn in code on
## the HUD's canvas layer (ui/hud.gd): the station's icon on top, then one row per recipe the player has
## unlocked (Crafting.shown_recipes): the input (icon, count, the FINE dot) -> the output, and a small mark on
## the herbalist's recipes (● gameplay-design §3.0: gold when this player may brew it; for whom it is, in words, when not). Rows
## that cannot be crafted now (Crafting.refusal) are dimmed, but for the inputs there is enough of, and what is short says how much there is
## of what it takes (12-31: with all of a row dim alike, three who saw it first knew that it could not be made and not what to go for). The selected row has a gold frame. PLACEHOLDER
## (no UI art exists; the sacred-fire UI, game-concept §10, is 2차). Counts are the HUD's 3x5 digits.
## Small for 480x270 at integer scale (● R31): 60 px wide at the top right.
## M7a: a row shows every input of its recipe (up to three, 1 px apart; the panel is as wide as its widest row needs, so
## the alchemy table's stays 60 px), a repair row shows the worn item and its material -> the item with a full
## durability bar (Hud.draw_durability), the hand panel (Crafting.HAND) is headed by the log, and rows beyond what fits
## the view scroll (the selection stays in view; playtest 12-11: a line under the rows counts those above and below, rows_past).
## M11b: an input of several items shows the one the player holds (Crafting.shown_input); a class's recipe shows him who has it that class's mark
## (the herbalist's pouch, the archer's arrow; both PLACEHOLDERS).
## 2-3 text: the station's name in the header and each recipe's after its output (NamesKo.recipe_label; the panel is as wide as the widest,
## dim when it cannot be made now); what the selected one does, its materials held / needed and why it is refused is the HUD's card beside
## the panel (card()). The wheel moves the selection too (the rows past the view's end).
##
## Mouse: hovering a row selects it, a left click crafts it (craft_requested). Keys (Main, PROVISIONAL README
## "M6a 키"): W / S or the arrows move the selection, A / D go on to the next station within reach (benches), Space or Enter
## crafts, F, Tab or Esc closes. Main does the
## craft (Crafting.craft) and calls refresh().

signal craft_requested(index: int)
## A Shift+click: several of it (Crafting.makes_many).
signal craft_many_requested(index: int)
## A click on another station's picture over the heading (benches).
signal bench_requested(at: Crafting.StationAt)
## A right click on a row: keep what it still needs on the screen (Hud.pin_row).
signal pin_requested(index: int)

## IMPL layout (px).
const PAD: int = 3
const HEADER: int = 18
const ROW: int = 18
const ROW_GAP: int = 2
const ARROW_GAP: int = 3
const ARROW_W: int = 5
const MARK_W: int = 3
## PROVISIONAL (not seen on a screen yet), the stations within reach over the heading: how high their strip is, how far one picture is from the next, how
## bright those are that are not open, and the dot on one with new rows (FreshRows).
const BENCHES_H: int = 20
const BENCH_STEP: int = 20
const BENCH_KEY_GAP: int = 4
const BENCH_KEYS_MAX: int = 40
const BENCH_REST: float = 0.5
const BENCH_OVER: float = 0.85
const BENCH_DOT: int = 3
## M7a: between two input slots of a row.
const INPUT_GAP: int = 1
## The width with one input a row (M6a's panel).
const WIDTH: int = PAD + Hud.SLOT + ARROW_GAP + ARROW_W + ARROW_GAP + Hud.SLOT + 2 + MARK_W + PAD
const MARGIN: int = 4
## IMPL (_draw_hammer).
const HOT: Color = Color8(0xff, 0xf1, 0xc9)
const HAMMER_BAR_H: int = 3
const HAMMER_SPECKS: int = 14
const HAMMER_SPECK_FROM: float = 6.0
const HAMMER_SPECK_FALL: float = 14.0
## 2-3 (IMPL): between the class mark and a recipe's name.
const NAME_GAP: int = 3
## IMPL: at least so much between the station's name and the word at the header's right. With 3 they read as one: "작업대G:".
const HEAD_GAP: int = 8
const DIM: Color = Color(0.102, 0.090, 0.078, 0.62)      # #1a1714 (§4 base) over a row that cannot be crafted
const ARROW: Array = ["1....", "11...", "111..", "11...", "1...."]
const MARK: Array = ["111", "1.1", "111", "111", "111"]   # the herbalist's pouch, 3x5
const ARCHER_MARK: Array = [".1.", "111", ".1.", ".1.", "1.1"]   # M11b: the archer's arrow, 3x5
## IMPL: a chest, lid and lock (5x4), at an input slot's top right (_chest_mark).
const CHEST_MARK: Array = ["11111", "11.11", ".....", "11111"]
const CHEST_W: int = 5
## A name tag (9x7) hung on the lower right corner of what a vow's row brings back, most of it outside the slot (_vow_tag): what is kept there gives a
## weapon its name, and the plain call's row has the same picture without it. "k" outline, "i" ivory, "s" its shaded edge, "w" writing.
const VOW_TAG: Array = ["..kkkkkkk", ".kiiiiiik", "kiiiiiiik", "kikiwwwik", "kiiiiiiik", ".kssssssk", "..kkkkkkk"]
const VOW_TAG_INKS: Dictionary[String, Color] = {"k": Color8(0x1a, 0x17, 0x14), "i": Color8(0xef, 0xe3, 0xc6), "s": Color8(0xc9, 0xb0, 0x82), "w": Color8(0x5c, 0x3a, 0x22)}
const MARK_OK: Color = Color8(0xf4, 0xc9, 0x5d)           # §4 faith gold
const MARK_NO: Color = Color8(0xa3, 0x49, 0x2c)           # rust
const SHORT: Color = Hud.SKILL_TEXT_REFUSED
const TALLY_BACK: Color = Color(DIM, 0.8)  # under the count: the picture itself stays bright, it is what the player goes for
const TALLY_LINE: int = 7
const SLASH: Array = ["..1", "..1", ".1.", "1..", "1.."]
## PROVISIONAL (playtest 12-11, dungeon2-8): the panel is opaque (the world and the skill row no longer show through its rows), it ends
## SKILL_ROW_GAP px over the skill row's resource bar (it stands over the skill row's columns at 480 px), and rows past its end are told by a
## line under the last one (MORE_H px): "▲ n" at its left for the rows above, "▼ n" at its right for the rows below.
const PANEL_FILL: Color = Color(0.180, 0.165, 0.149, 1.0)  # Hud.FILL without its see-through
const SKILL_ROW_GAP: int = 2
const MORE_H: int = 12
const MORE_UP: String = "▲ %d"
const MORE_DOWN: String = "▼ %d"
## PROVISIONAL (not seen on a screen yet): a new row (FreshRows): a bar at its left and a tint, much brighter for so many ticks after it came. No word on it: with one the panel
## reaches over the bag, and shows two rows less (measured: 8 of the anvil's 18, not 10).
const NEW_BAR_W: int = 2
const NEW_TINT: float = 0.14
const NEW_GLOW: float = 0.5
const NEW_GLOW_TICKS: int = 45
## PROVISIONAL (playtest 12-11, craft-4): px kept right of the widest name, so the selected row's gold frame does not touch it.
const NAME_PAD_RIGHT: int = 3
const WHOSE_GAP: int = 3
## IMPL: between a name and how many he is short of it (_tags_width).
const TAG_GAP: int = 6
## Round the word on its plate (_whose_tag).
const WHOSE_PAD: int = 2

var inventory: Inventory
var class_id: String = ""
## M12a: the world's progress an upgrade row is checked against (Crafting.refusal; offline Main sets it, null = refused like a host's).
var progress: WorldProgress = null
## 2-3: the surface's data, for the upgrade that needs the altar standing.
var surface: WorldData = null
var station: Crafting.StationAt
## The stations he can go on to from here, this one among them (Crafting.stations_near). One or none: nothing is said of it.
var benches: Array[Crafting.StationAt] = []
## The storage chests beside it that what the bag lacks comes from (Crafting.chests_near; Main.open_crafting).
var chests: Array[WorldData.Chest] = []
## The recipe kept on the screen (Hud.pinned): its row's name is gold.
var pinned: Crafting.Recipe = null
## The metal of the last repair, hot (Main.craft_row sets and steps it; null: none).
var hammer: Hammer = null
## What he takes along into a dungeon (Main.open_crafting): a row says how many of its thing he is short of (lacks). Nothing known: nothing is said.
var loadout: Loadout = Loadout.new()
## The rows on top of the list: the repairs of what was worth one when it opened (Crafting.due), and at the workbench, whose meals are last on a list longer
## than the view, what he was short of then. They keep their places while it is open, done or not.
var tops: Array[Crafting.Recipe] = []
## Its blows in time one after another since the window opened: they ring up a scale (SfxScene.HAMMER_STEPS). One that misses starts it again.
var in_time: int = 0
## Of the alchemy table's pots (Brew), since this world was opened: the potions that count towards the next herb, and how many times one was stirred in time.
var stirred: int = 0
var stirs: int = 0
## Whether others may fight along (Main.open_crafting: in a session): a vow's card says what it asks then.
var shared: bool = false
## The vows a boss may be called back with now (Vow; Main._vows_open: none already done): a row each, under the plain call's.
var vows: Array[StringName] = []
## The talents open to him (null: none may be cut in here), a row each for what silver gear he has with him.
var talents: Talents = null
## The kind whose talent he may cut in now and has not, which the next step's line tells him of above ground (Main.talent_to_cut; &"": none): its rows are in
## view as he opens it.
var cut: StringName = &""
## Which rows are new to him (Main; null: none are).
var fresh: FreshRows = null
## Whose vows they are (the day's card says how many he has done).
var deeds: Vow = Vow.new()
## Where what a row is short of is to be had (Main._whence; null: not known).
var whence: Whence = null
var recipes: Array[Crafting.Recipe] = []
var selected: int = 0
## M7a: the first row in view (rows scroll when more than rows_fit()).
var first: int = 0


func _init() -> void:
	name = &"CraftingPanel"
	visible = false


func is_open() -> bool:
	return visible


## Opens on station `at` for a player of `p_class` with `inv`.
func open_for(at: Crafting.StationAt, inv: Inventory, p_class: String) -> void:
	station = at
	inventory = inv
	class_id = p_class
	selected = 0
	first = 0
	_rests = get_local_mouse_position()
	visible = true
	recipes.clear()  # the repair rows kept for the last opening
	_tags.clear()
	tops = Crafting.due(at.kind, inv)
	if at.kind == Crafting.WORKBENCH:
		tops.append_array(Crafting.recipes_for(at.kind).filter(func(r: Crafting.Recipe) -> bool: return lacks(r) > 0))
	refresh()
	selected = first_pick()
	_keep_in_view()
	_show_new()
	_viewed.clear()
	_look_over()
	if fresh != null:
		fresh.meet(at.kind)
		came(recipes.filter(fresh.has))
	queue_redraw()


func close() -> void:
	if visible and fresh != null:
		fresh.read(_viewed)
	_glows.clear()
	visible = false
	hammer = null
	in_time = 0
	station = null
	benches = []
	_over_bench = -1
	chests = []


## Re-reads the recipes the player has unlocked (after a craft, a pick-up) and redraws. A repair row whose item is whole now stays, dimmed, until
## the panel closes, and the selection stays on its recipe: a second press or click meets the same row, not what moved up into its place. Nor one that
## came in above it: the rows keep their places while it is open, and what would have pushed the selected one down stands under it (Crafting.in_place).
func refresh() -> void:
	_batch = null
	var was: Crafting.Recipe = selected_recipe()
	var stood: int = selected - first
	var before: Array[Crafting.Recipe] = recipes
	var now: Array[Crafting.Recipe] = []
	var cuts: Array[Crafting.Recipe] = []
	if station != null and inventory != null:
		var shown: Array[Crafting.Recipe] = Crafting.shown_recipes(station.kind, inventory, progress)
		for r: Crafting.Recipe in Crafting.recipes_for(station.kind):
			# These stay until the window is closed, a raise that a friend made meanwhile too: a click there is not for the row that would come up (a call, and its price).
			if shown.has(r) or ((r.is_repair() or r.enchants() or r.is_upgrade()) and not r.for_him() and recipes.has(r)):
				now.append(r)
				if not r.call.is_empty():
					now.append_array(Crafting.recipes_for(station.kind).filter(func(v: Crafting.Recipe) -> bool: return v.call == r.call and vows.has(v.vow)))
		now.append_array(Crafting.recipes_for(station.kind).filter(func(v: Crafting.Recipe) -> bool: return (v.tomb or v.day) and vows.has(v.vow)))
		cuts = Crafting.recipes_for(station.kind).filter(func(v: Crafting.Recipe) -> bool: return v.rune > 0 and talents != null and talents.open(v.rune) \
			and v.allows(class_id) and Gear.to_enchant(inventory, v.inputs[0].items()) != null)
		# A rune stone's rows while there is one to set, and the one just pressed till the window is closed.
		cuts.append_array(Crafting.recipes_for(station.kind).filter(func(v: Crafting.Recipe) -> bool: return v.stone > RuneStone.NONE \
			and Gear.to_enchant(inventory, v.inputs[0].items()) != null and (recipes.has(v) or Crafting.have_input(inventory, v.inputs[1], Crafting.stores(v, chests)) > 0)))
		var silver: StringName = Vow.silver(class_id)
		if progress != null:
			progress.name_gleams = deeds.gleams_on(silver, class_id)
		if not deeds.goes_by(silver, class_id).is_empty():  # one that has its gleam only while it stands there: just made
			cuts.append_array(Crafting.recipes_for(station.kind).filter(func(v: Crafting.Recipe) -> bool: return v.gleams and v.allows(class_id) \
				and Gear.to_enchant(inventory, v.inputs[0].items()) != null and (recipes.has(v) or not deeds.gleams_on(silver, class_id))))
	if station != null and station.kind == Crafting.CIRCLE and not recipes.is_empty():
		# The element that was on the piece can be put on again now: its row goes to the end, not above the one just pressed.
		var kept: Array[Crafting.Recipe] = recipes.filter(func(r: Crafting.Recipe) -> bool: return now.has(r))
		kept.append_array(now.filter(func(r: Crafting.Recipe) -> bool: return not recipes.has(r)))
		now = kept
	recipes = Crafting.under_their_gear(Crafting.own_first(now, class_id), cuts)
	recipes = Crafting.due_first(recipes, tops)
	if not before.is_empty():
		recipes = Crafting.in_place(before, recipes, was)
	if recipes.has(was):
		selected = recipes.find(was)
	selected = clampi(selected, 0, maxi(recipes.size() - 1, 0))
	_wide()
	_keep_in_view()
	if not before.is_empty() and selected - first != stood:
		_rests = get_local_mouse_position()  # it could not keep its place: a click where it was frames what is there now
	queue_redraw()


## Playtest 12-11 (craft-4): the row the panel opens on: the first altar upgrade whose relic is in the bag and that has not raised the altar yet
## (its tier not passed), else the first row that may be made now, by its turn (_turn: a press there is to take him on, never to make what he has again), else
## the first but for those. Of those from `from` to before `to` (-1: all).
func first_pick(from: int = 0, to: int = -1) -> int:
	var end: int = recipes.size() if to < 0 else mini(to, recipes.size())
	for i: int in range(from, end):
		var r: Crafting.Recipe = recipes[i]
		if not r.is_upgrade() or r.inputs.any(func(ing: Crafting.Ingredient) -> bool: return Crafting.have_input(inventory, ing) < ing.count):
			continue
		var why: String = Crafting.refusal(r, class_id, inventory, progress, surface, chests)
		if not why in [Crafting.WHY_TIER_PAST, Crafting.WHY_TIER_PAST2, Crafting.WHY_TIER_MAX, Crafting.WHY_TIER_NEVER]:
			return i
	for turn: int in TURNS:
		for exact: bool in [true, false]:  # R83: a row its inputs meet at their own grade first (fine herbs open on the fine potion), or the ore of its bars
			for i: int in range(from, end):
				if recipes[i].day or recipes[i].tomb or recipes[i].for_him() or _turn(recipes[i]) != turn:
					continue  # it costs nothing, so it always could: it waits to be looked for; and a talent or a gleam is chosen, never pressed by the way
				if Crafting.refusal(recipes[i], class_id, inventory, progress, surface, chests).is_empty() \
						and (not exact or Crafting.exact_inputs(inventory, recipes[i], chests) or not Crafting.steps(recipes[i], class_id, inventory, progress, surface, chests).is_empty()):
					return _best_of(i, end) if turn < 2 else i
	for i: int in range(from, end):
		if not recipes[i].for_him() and _turn(recipes[i]) < TURNS:
			return i
	return from


## Row `i`, or the one before `to` that makes the same of a higher tier and may be made now as well: iron would be for nothing.
func _best_of(i: int, to: int) -> int:
	var out: int = i
	for k: int in range(i + 1, to):
		if not recipes[i].is_repair() and not recipes[k].is_repair() and not recipes[k].enchants() and Gear.follows(recipes[k].output, recipes[out].output) \
				and Crafting.refusal(recipes[k], class_id, inventory, progress, surface, chests).is_empty():
			out = k
	return out


const TURNS: int = 3


## Whose turn row `r` is when the frame looks for its place: 0 what stands on top (tops), and a weapon of his or an armour that does more than all he has with
## him, 1 the next pickaxe or axe, 2 all else. TURNS: never, gear no better than what he has (a spare is looked for), and what only others fight with.
func _turn(r: Crafting.Recipe) -> int:
	if tops.has(r):
		return 0
	if r.is_repair() or r.enchants() or Gear.max_durability(r.output) == 0 and Gear.base(r.output) != Forest.AXE:
		return 2
	var its: StringName = Gear.base(r.output)
	if Gear.is_armor(r.output) or its == Combat.class_weapon(class_id):
		return 0 if Gear.outdoes_all(inventory, r.output) else TURNS
	if Crafting.OTHERS_WEAPONS.has(its):
		return TURNS
	var best: int = -1  # the best tool of this kind he has
	for s: ItemStack in inventory.slots:
		if s != null and not s.broken() and Gear.base(s.id) == its:
			best = maxi(best, Gear.tier(s.id))
	if best < 0:
		return 2
	return 1 if best < Gear.tier(r.output) and its != Farming.SICKLE else TURNS  # a better sickle reaps no better: it is the herbalist's weapon


## The first time he opens it after a kind's talents did (Talents.fresh), their rows are in view under the one that makes their piece, wherever the frame would
## have rolled the list: it goes on what may be made there. They are not framed: a press would take the price. Later too, while one may be cut (cut) and
## nothing is to be mended. With none of those: as many of the new rows
## (FreshRows) as it can show, rolled no farther than that takes.
func _show_new() -> void:
	var kinds: Array[StringName] = talents.fresh if talents != null else ([] as Array[StringName])
	if kinds.is_empty() and not cut.is_empty() and tops.is_empty():  # what is to be mended comes before it
		kinds = [cut]
	if kinds.is_empty():
		_show_fresh()
		return
	var at: int = recipes.find_custom(func(r: Crafting.Recipe) -> bool: return kinds.has(Talents.kind_of(r.rune)))
	if at < 0:
		return
	talents.fresh = talents.fresh.filter(func(k: StringName) -> bool: return not recipes.any(func(r: Crafting.Recipe) -> bool: return Talents.kind_of(r.rune) == k))
	if in_view(at - 1) and in_view(at) and in_view(at + 1):
		return
	first = clampi(first, maxi(at + 2 - fit(), 0), maxi(at - 1, 0))  # no farther than that takes: what the frame may be on is over them
	if not in_view(selected):
		selected = first_pick(first, first + fit())


## The new rows, as many as it can show; while his own silver weapon is one of them and he has had none, only as far as leaves that in view: the silver
## makes it before all else, and it stands at the top of the list with the other silver rows at its foot.
func _show_fresh() -> void:
	var from: int = first
	var own: int = recipes.find_custom(func(r: Crafting.Recipe) -> bool: return r.id == Vow.silver(class_id))
	var held: bool = own >= 0 and fresh != null and fresh.has(recipes[own]) and not inventory.has_seen(recipes[own].output)
	if held:
		first = clampi(first, maxi(own - fit() + 1, 0), own)
	var most: int = _fresh_among(first, first + fit())
	for to: int in range(0, maxi(recipes.size() - fit(), 0) + 1):
		if held and (to > own or to + fit() <= own):
			continue
		var n: int = _fresh_among(to, to + fit())
		if n > most or (n == most and absi(to - from) < absi(first - from)):
			first = to
			most = n
	if not in_view(selected):
		selected = first_pick(first, first + fit())


## How many of the rows from `from` to before `to` are new.
func _fresh_among(from: int, to: int) -> int:
	return recipes.slice(from, to).filter(fresh.has).size() if fresh != null else 0


## Recipe id -> ticks its row still glows for having come (cool_rows).
var _glows: Dictionary[StringName, int] = {}
## The rows that were in view since it opened: not new any more once it closes.
var _viewed: Dictionary[StringName, bool] = {}


## `rows` have just come, or he opens the window on them: those that are here glow.
func came(rows: Array[Crafting.Recipe]) -> void:
	for r: Crafting.Recipe in rows:
		if recipes.has(r):
			_glows[r.id] = NEW_GLOW_TICKS
	queue_redraw()


## A tick of the open window.
func cool_rows() -> void:
	if _glows.is_empty():
		return
	for id: StringName in _glows.keys():
		_glows[id] -= 1
		if _glows[id] <= 0:
			_glows.erase(id)
	queue_redraw()


func _look_over() -> void:
	for r: Crafting.Recipe in recipes.slice(first, first + fit()):
		_viewed[r.id] = true


## Where the mouse was when a key last moved the frame (INF: it has moved since). A click there, on another row than the framed one (whose
## words the card shows), only frames that row.
var _rests: Vector2 = Vector2.INF


func move_selection(step: int) -> void:
	if recipes.is_empty():
		return
	_rests = get_local_mouse_position()
	selected = posmod(selected + step, recipes.size())
	_keep_in_view()
	queue_redraw()


func selected_recipe() -> Crafting.Recipe:
	return recipes[selected] if selected >= 0 and selected < recipes.size() else null


## M7a: the input slots a row of recipe `r` shows (a repair: the worn item and its material).
static func inputs_shown(r: Crafting.Recipe) -> int:
	return r.inputs.size() + (1 if r.is_repair() else 0)


## M7a: the panel's width for rows of `n` inputs.
static func width_for(n: int) -> int:
	var k: int = maxi(n, 1)
	return WIDTH + (k - 1) * (Hud.SLOT + INPUT_GAP)


## M7a: the most input slots any shown row needs.
func inputs_max() -> int:
	var n: int = 1
	for r: Crafting.Recipe in recipes:
		n = maxi(n, inputs_shown(r) if not r.is_repair() else 1 + Crafting.parts(inventory, r.inputs[0], chests).size())
	return n


## 2-3: the widest name of `shown`'s rows (px).
static func names_width(shown: Array[Crafting.Recipe], for_class: String = "") -> int:
	var w: int = 0
	for r: Crafting.Recipe in shown:
		var whose: String = whose_only(r, for_class)
		w = maxi(w, UiText.width(NamesKo.recipe_label(r)) + (WHOSE_GAP + UiText.width(whose) + 2 * WHOSE_PAD - MARK_W - NAME_GAP if not whose.is_empty() else 0))
	return w


## On a plate behind the name of a recipe that a player of `for_class` may never make: whose it is ("": he may). Its row has no mark: the name stands there.
static func whose_only(r: Crafting.Recipe, for_class: String) -> String:
	return "" if for_class.is_empty() or r.allows(for_class) else NamesKo.whose(r.classes)


var _batch: Crafting.Batch = null
var _batch_of: Crafting.Recipe = null


## What a Shift+click on the selected recipe would make. The card asks every frame: tried once for each recipe and state of the bag (refresh).
func batch_now() -> Crafting.Batch:
	var r: Crafting.Recipe = selected_recipe()
	if _batch == null or _batch_of != r:
		_batch_of = r
		_batch = Crafting.batch(r, class_id, inventory, progress, surface, chests)
	return _batch


## The day's vow in a session stands for the silver weapon, which gets the names: it gives no crystal there.
func _icon_of(r: Crafting.Recipe) -> StringName:
	return Vow.silver(class_id) if r.day and shared else r.icon()


## 2-3: what the card says: the selected recipe, or that none is known yet. `who`: the player (InfoCard.of_recipe). While Shift is held it is of
## the batch: how many times, and the materials of all of them; a controller, whose X makes it with nothing held, is told the times alone.
## `quiet`: X is not the recipe's now (Hud._by_the_pad).
func card(who: Player = null, quiet: bool = false) -> InfoCard.Content:
	var r: Crafting.Recipe = selected_recipe()
	if station == null:
		return null
	if hammer != null and hammer.recipe == r and not hammer is Brew:
		return InfoCard.of_hammer(hammer)
	if r == null:
		return InfoCard.of_empty_station(station.kind)
	var b: Crafting.Batch = batch_now() if not quiet and (Pad.on or Input.is_key_pressed(KEY_SHIFT)) else null
	var c: InfoCard.Content = InfoCard.of_recipe(r, class_id, inventory, progress, surface, who, chests, true, b, not Pad.on, whence)
	if r.is_repair() and Crafting.refusal(r, class_id, inventory, progress, surface, chests).is_empty():
		c.leave_out([NamesKo.recipe_does(r)])  # the durability's numbers say it
		c.line(NamesKo.hammer_then(), UiText.DIM)
		InfoCard.make_room(c, [NamesKo.hammer_then()])  # some of its bars there and some to be made first
	elif Hammer.heats(r) and Crafting.refusal(r, class_id, inventory, progress, surface, chests).is_empty():
		c.line(NamesKo.HAMMER_AFTER_MADE, UiText.DIM)
		if InfoCard.height_of(c, InfoCard.rows_of(c).size()) > InfoCard.BESIDE_MAX_H:
			c.blocks.pop_back()  # what it is comes first: the metal says it when it is made
	elif Brew.simmers(r) and (hammer != null or Crafting.refusal(r, class_id, inventory, progress, surface, chests).is_empty()):
		c.line(NamesKo.STIR_THEN, UiText.GOLD if hammer != null else UiText.DIM)
		InfoCard.make_room(c, [NamesKo.hint("craft_many"), NamesKo.item_note(r.output)])
	var short: int = lacks(r)
	if short > 0:
		c.line(NamesKo.takes_along(loadout.wanted()[r.output], short), UiText.GOLD)
		InfoCard.make_room(c, [NamesKo.item_note(r.output), NamesKo.recipe_does(r), NamesKo.hint("craft_many")])  # he takes it along: he knows what it is for
	if pinned != null and Crafting.refusal(r, class_id, inventory, progress, surface, chests).is_empty() \
			and Crafting.takes_from(r, pinned, class_id, inventory, progress, surface, chests):
		c.line(InfoCard.pin_takes(pinned), InfoCard.BAD)
		InfoCard.make_room(c, [NamesKo.HAMMER_AFTER_MADE, NamesKo.hammer_then(), NamesKo.hint("craft_many"), NamesKo.item_note(r.output), NamesKo.recipe_does(r), NamesKo.hint("craft"), NamesKo.hint("repair")])
	if r.gleams:
		var named: StringName = deeds.goes_by(r.output, class_id)
		if not named.is_empty():
			c.blocks.insert(1, [[NamesKo.gleam_on(named), Vow.gleam(named)]])
			if InfoCard.height_of(c, InfoCard.rows_of(c).size()) > InfoCard.BESIDE_MAX_H:  # with where the silver is to be had
				c.reword(NamesKo.GLEAM_DOES, NamesKo.GLEAM_DOES_SHORT)
	if r.day and deeds.next_name() > 0:
		c.line(NamesKo.day_count(deeds), UiText.DIM)
		if InfoCard.height_of(c, InfoCard.rows_of(c).size()) > InfoCard.BESIDE_MAX_H:
			c.blocks.pop_back()
	if r.day and shared:
		c.icon = _icon_of(r)
		c.reword(NamesKo.recipe_does(r, class_id), NamesKo.DAY_DOES_TOGETHER.format({"asks": NamesKo.vow_asks(r.vow, class_id)}))
	elif not r.vow.is_empty() and not r.day:
		InfoCard.vow_words(c, r, class_id, shared)
	return c


## M7a: how many rows fit a view of `view` px. Playtest 12-11 (dungeon2-8): the panel ends SKILL_ROW_GAP over the skill row's resource bar
## (its frame), and a list of `total` rows that do not all fit keeps MORE_H px under its rows for the line that counts the rest.
## A panel `wide` px wide that reaches over the bag's slots ends above them.
## `over`: how much of it the stations over the heading take (over_h).
static func rows_fit(view: Vector2i, total: int = 0, wide: int = 0, over: int = 0) -> int:
	var bottom: int = Hud.skill_row_top(Config.HOTBAR_SLOTS, view) - SKILL_ROW_GAP
	if view.x - MARGIN - wide < Hud.slot_origin(Config.HOTBAR_SLOTS - 1, Config.HOTBAR_SLOTS, view).x + Hud.SLOT:
		bottom = mini(bottom, Hud.slot_origin(Config.INVENTORY_SLOTS - 1, Config.HOTBAR_SLOTS, view).y)
	var room: int = bottom - MARGIN - 2 * PAD - over - HEADER + ROW_GAP
	var fit: int = maxi(room / (ROW + ROW_GAP), 1)
	return maxi((room - MORE_H) / (ROW + ROW_GAP), 1) if total > fit else fit


## The rows this panel shows at once (rows_fit for its list).
func fit() -> int:
	return rows_fit(_view(), recipes.size(), _wide_px if _wide_px > 0 else _wide(), over_h())


## Playtest 12-11 (dungeon2-8): how many rows are past the view's top (x) and bottom (y).
func rows_past() -> Vector2i:
	return Vector2i(first, maxi(recipes.size() - first - fit(), 0))


## The panel's rect in viewport px for a view of `view` px and `rows` rows (at least one row of room; M7a: at most
## rows_fit) of `n` inputs.
static func panel_rect_for(view: Vector2i, rows: int, n: int = 1, wide: int = 0, over: int = 0) -> Rect2i:
	var shown: int = clampi(rows, 1, rows_fit(view, rows, wide, over))
	var h: int = PAD + over + HEADER + shown * (ROW + ROW_GAP) - ROW_GAP + PAD + (MORE_H if rows > shown else 0)
	var w: int = maxi(width_for(n), wide)
	return Rect2i(view.x - MARGIN - w, MARGIN, w, h)


## 2-3: wide enough for the rows' names and the station's.
func panel_rect() -> Rect2i:
	return panel_rect_for(_view(), recipes.size(), inputs_max(), _wide(), over_h())


## How wide the panel is, as it was last worked out: fit() is asked for every row, and what the rows take is counted over the whole bag (0.3 ms).
var _wide_px: int = 0


func _wide() -> int:
	var w: int = width_for(inputs_max()) + (NAME_GAP + maxi(names_width(recipes, class_id), _tags_width()) + NAME_PAD_RIGHT if not recipes.is_empty() else 0)
	if station != null:
		for what: String in ["pin", "unpin"]:  # and its word on the right, whichever of the two it is (pin_hint)
			w = maxi(w, 2 * PAD + Hud.SLOT + 3 + UiText.width(NamesKo.station(station.kind)) + HEAD_GAP + UiText.width(_pin_word(what)) + NAME_PAD_RIGHT)
		if over_h() > 0:
			w = maxi(w, PAD + 1 + UiText.width(bench_keys()[0]) + BENCH_KEY_GAP + benches.size() * BENCH_STEP + _bench_tail())
	_wide_px = w
	return w


## How many of what `r` makes he is short of, of what he takes along: as many are neither on him nor in the chests beside the station. 0 for what is not his
## to make.
func lacks(r: Crafting.Recipe) -> int:
	return loadout.short_of(inventory, chests).get(r.output, 0) if inventory != null and r.allows(class_id) else 0


## How wide what a row says of that was at its widest since the window opened, by what it makes: nothing moves aside under the pointer as he makes them.
var _tags: Dictionary[StringName, int] = {}


## The widest name with that after it.
func _tags_width() -> int:
	var w: int = 0
	for r: Crafting.Recipe in recipes:
		var n: int = lacks(r)
		var was: int = _tags.get(r.output, 0)
		if n > 0:
			_tags[r.output] = maxi(was, TAG_GAP + UiText.width(NamesKo.short_by(n)))
		if _tags.has(r.output) and r.allows(class_id):
			w = maxi(w, UiText.width(NamesKo.recipe_label(r)) + _tags[r.output])
	return w


## Whether row `i` is in view (M7a: the rows scroll).
func in_view(i: int) -> bool:
	return i >= first and i < first + fit() and i < recipes.size()


## The line under the rows on top (tops), as the one under the heading: what is made begins there. No size: there are none, or the last of them is out of
## view.
func rule_rect() -> Rect2i:
	var last: int = recipes.filter(func(r: Crafting.Recipe) -> bool: return tops.has(r)).size() - 1
	if last < 0 or not in_view(last) or not in_view(last + 1):
		return Rect2i()
	var row: Rect2i = row_rect(last)
	return Rect2i(row.position.x, row.end.y, row.size.x, 1)


## Row `i`'s rect (its input slot to its mark), where it is drawn (M7a: counted from the first row in view).
func row_rect(i: int) -> Rect2i:
	var p: Rect2i = panel_rect()
	return Rect2i(p.position + Vector2i(PAD, PAD + over_h() + HEADER + (i - first) * (ROW + ROW_GAP)), Vector2i(p.size.x - 2 * PAD, ROW))


func input_slot(i: int, j: int = 0) -> Vector2i:
	return row_rect(i).position + Vector2i(j * (Hud.SLOT + INPUT_GAP), 0)


func arrow_at(i: int) -> Vector2i:
	var n: int = inputs_max()
	return row_rect(i).position + Vector2i(n * Hud.SLOT + (n - 1) * INPUT_GAP + ARROW_GAP, (ROW - 5) / 2)


func output_slot(i: int) -> Vector2i:
	return arrow_at(i) + Vector2i(ARROW_W + ARROW_GAP, -(ROW - 5) / 2)


func header_icon_at() -> Vector2i:
	return panel_rect().position + Vector2i(PAD + 1, PAD + over_h() + 1)


## How high what stands over the heading is: nothing with no other station within reach.
func over_h() -> int:
	return BENCHES_H if benches.size() > 1 else 0


## Where station `i` of them has its picture: counted from the panel's right end, which stands where it is however wide the next one's rows are, so none moves
## from under the mouse.
func bench_rect(i: int) -> Rect2i:
	var end: Vector2i = Vector2i(panel_rect().end.x, panel_rect().position.y + PAD)
	return Rect2i(end - Vector2i(_bench_tail() + (benches.size() - i) * BENCH_STEP, 0), Vector2i(Hud.SLOT, BENCHES_H - 3))


## From the last of them to the panel's right end: the word behind them.
func _bench_tail() -> int:
	return PAD + NAME_PAD_RIGHT + UiText.width(bench_keys()[1])


## The one of them at viewport point `point`, or -1.
func bench_at(point: Vector2) -> int:
	for i: int in benches.size() if over_h() > 0 else 0:
		if Rect2(bench_rect(i)).has_point(point):
			return i
	return -1


## What is written before and behind them: the keys that go on to the one before and the next; a controller has a button for the next alone. Not keys with long
## names: the window would be wider for them.
func bench_keys() -> PackedStringArray:
	if Pad.on:
		return ["", Pad.label(Pad.MARK) if Pad.can_turn() else ""]
	var keys: PackedStringArray = [GameSettings.action_label(&"move_left"), GameSettings.action_label(&"move_right")]
	return keys if UiText.width(keys[0]) + UiText.width(keys[1]) <= BENCH_KEYS_MAX else PackedStringArray(["", ""])


## How much lies between the station's name and `word` at the header's right end.
func head_room(word: String) -> int:
	return head_word_at(word).x - header_icon_at().x - Hud.SLOT - 2 - UiText.width(NamesKo.station(station.kind))


func head_word_at(word: String) -> Vector2i:
	return Vector2i(panel_rect().end.x - PAD - NAME_PAD_RIGHT - UiText.width(word), header_icon_at().y + 2)


## The row at viewport point `point`, or -1.
func row_at(point: Vector2) -> int:
	for i: int in recipes.size():
		if in_view(i) and Rect2(row_rect(i)).has_point(point):
			return i
	return -1


## What the header says of keeping the selected recipe on the screen ("" where it cannot be: Hud.can_pin).
func pin_hint() -> String:
	var r: Crafting.Recipe = selected_recipe()
	if not Hud.can_pin(r, class_id) or (Pad.on and not Pad.can_pin()):
		return ""
	return _pin_word("unpin" if r == pinned else "pin")


## By the key or, with a controller in hand, its button (the key's own word would name another, far longer one).
static func _pin_word(what: String) -> String:
	return NamesKo.hint("pad_" + what if Pad.on else what)


## A click at viewport point `point`: selects the row there and asks to craft it (_rests: not yet), `shift` several times. Returns the row or -1.
func click_at(point: Vector2, shift: bool = false) -> int:
	var i: int = row_at(point)
	if i >= 0:
		var sees: bool = i == selected or point != _rests
		_rests = Vector2.INF
		selected = i
		queue_redraw()
		if sees and shift:
			craft_many_requested.emit(i)
		elif sees:
			craft_requested.emit(i)
	return i


## A notch of the wheel at `point`: a list longer than its view goes on under the mouse, a short one moves the frame as the keys do.
func wheel(step: int, point: Vector2) -> void:
	var last: int = maxi(recipes.size() - fit(), 0)
	if last == 0:
		move_selection(step)
		return
	first = clampi(first + step, 0, last)
	_look_over()
	var under: int = row_at(point)
	selected = under if under >= 0 else clampi(selected, first, first + fit() - 1)
	_rests = point if under < 0 else Vector2.INF
	queue_redraw()


func _keep_in_view() -> void:
	var shown: int = fit()
	first = clampi(first, 0, maxi(recipes.size() - shown, 0))
	if selected < first:
		first = selected
	elif selected >= first + shown:
		first = selected - shown + 1
	_look_over()


## The station's picture that the mouse is over (bench_at).
var _over_bench: int = -1


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		_rests = Vector2.INF
		if bench_at(get_local_mouse_position()) != _over_bench:
			_over_bench = bench_at(get_local_mouse_position())
			queue_redraw()
		var hover: int = row_at(get_local_mouse_position())
		if hover >= 0 and hover != selected:
			selected = hover
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and bench_at(get_local_mouse_position()) >= 0:
			bench_requested.emit(benches[bench_at(get_local_mouse_position())])
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and click_at(get_local_mouse_position(), mb.shift_pressed) >= 0:
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and row_at(get_local_mouse_position()) >= 0:
			selected = row_at(get_local_mouse_position())
			pin_requested.emit(selected)
			get_viewport().set_input_as_handled()
		elif mb.pressed and Rect2(panel_rect()).has_point(get_local_mouse_position()) \
				and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			wheel(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1, get_local_mouse_position())  # 2-3
			get_viewport().set_input_as_handled()


func _view() -> Vector2i:
	return Vector2i(get_viewport_rect().size)


func _draw() -> void:
	if station == null:
		return
	var p: Rect2i = panel_rect()
	draw_rect(Rect2(p), PANEL_FILL)
	_frame(p, Hud.FRAME_DARK)
	_frame(p.grow(-1), Hud.FRAME)
	_draw_benches(p)
	var icon: Texture2D = ItemIcons.texture_for(Crafting.station_icon(station.kind))  # M6-fix: the station's own
	if icon != null:
		draw_texture(icon, Vector2(header_icon_at()))
	UiText.draw(self, header_icon_at() + Vector2i(Hud.SLOT + 2, 2), NamesKo.station(station.kind), UiText.GOLD)
	var pin: String = pin_hint() if hammer == null else _pot_word(hammer as Brew) if hammer is Brew else NamesKo.HAMMER_ENDS.get(hammer.blow, NamesKo.HAMMER_NOW)
	if head_room(pin) >= HEAD_GAP:
		var missed: bool = hammer != null and (hammer.blow == Hammer.Blow.EARLY or hammer.blow == Hammer.Blow.LATE)
		UiText.draw(self, head_word_at(pin), pin, InfoCard.keys() if hammer == null else UiText.DIM if missed else UiText.GOLD)
	draw_rect(Rect2(p.position.x + PAD, p.position.y + PAD + over_h() + HEADER - 1, p.size.x - 2 * PAD, 1), Hud.SELECT_INNER)
	draw_rect(Rect2(rule_rect()), Hud.SELECT_INNER)
	for i: int in recipes.size():
		if not in_view(i):
			continue
		var r: Crafting.Recipe = recipes[i]
		var made: StringName = _icon_of(r)
		var why: String = Crafting.refusal(r, class_id, inventory, progress, surface, chests)
		var refused: bool = not why.is_empty()
		if r.is_repair():
			var worn: ItemStack = Gear.most_worn(inventory, r.repair)
			made = worn.id if worn != null else r.repair  # R89: with its element, which the repair leaves on it
		_inputs(i)
		_pixels(ARROW, arrow_at(i), Hud.DIGIT)
		_slot(output_slot(i), made, r.out_count, r.out_grade, Gear.max_durability(r.output) if r.is_repair() else -1)
		if not r.vow.is_empty() or r.for_him():
			_vow_tag(output_slot(i), tag_ink(r))
		var whose: String = whose_only(r, class_id)
		if not r.classes.is_empty() and whose.is_empty() and not r.for_him():
			_pixels(ARCHER_MARK if r.classes.has(Config.HUNTER_CLASS) else MARK, output_slot(i) + Vector2i(Hud.SLOT + 2, (ROW - 5) / 2), MARK_OK)
		if refused and (hammer == null or r != hammer.recipe):
			draw_rect(Rect2(row_rect(i)), DIM)
			if why == Crafting.WHY_MISSING:
				_inputs(i, short_of(r, class_id, inventory, progress, surface, chests))
		if fresh != null and fresh.has(r):
			_new_mark(i)
		var name_at: Vector2i = output_slot(i) + Vector2i(Hud.SLOT + 2 + (MARK_W + NAME_GAP if whose.is_empty() else 0), 3)
		UiText.draw(self, name_at, NamesKo.recipe_label(r), UiText.GOLD if r == pinned else Color(UiText.DIM, 0.75) if refused else UiText.INK)  # 2-3
		if not whose.is_empty():
			_whose_tag(whose, name_at + Vector2i(UiText.width(NamesKo.recipe_label(r)) + WHOSE_GAP, 0))
		var short: int = lacks(r)
		if short > 0:  # as bright on a dim row: what he has nothing to make it of is what he is to go for
			UiText.draw(self, name_at + Vector2i(UiText.width(NamesKo.recipe_label(r)) + TAG_GAP, 0), NamesKo.short_by(short), UiText.GOLD)
		if i == selected:
			_frame(row_rect(i).grow(1), Hud.SELECT)
		if hammer != null and r == hammer.recipe:
			_draw_hammer(i)
	# M7a: more rows above / below the view (playtest 12-11: counted on a line under the rows, at its left / right).
	var past: Vector2i = rows_past()
	var line_y: int = p.end.y - PAD - MORE_H + 1
	var more: PackedStringArray = more_words()
	if past.x > 0:
		UiText.draw(self, Vector2i(p.position.x + PAD + 1, line_y), more[0], UiText.GOLD)
	if past.y > 0:
		var down: String = more[1]
		UiText.draw(self, Vector2i(p.end.x - PAD - 1 - UiText.width(down), line_y), down, UiText.GOLD)


## The stations within reach, the open one bright on a gold line, and the keys that go on to the next.
func _draw_benches(p: Rect2i) -> void:
	if over_h() == 0:
		return
	var line: int = p.position.y + PAD + BENCHES_H - 2
	draw_rect(Rect2(p.position.x + PAD, line, p.size.x - 2 * PAD, 1), Hud.SELECT_INNER)
	var keys: PackedStringArray = bench_keys()
	var row: int = p.position.y + PAD + 3
	UiText.draw(self, Vector2i(bench_rect(0).position.x - BENCH_KEY_GAP - UiText.width(keys[0]), row), keys[0], InfoCard.keys())
	UiText.draw(self, Vector2i(p.end.x - _bench_tail(), row), keys[1], InfoCard.keys())
	for i: int in benches.size():
		var at: Rect2i = bench_rect(i)
		var open: bool = benches[i].kind == station.kind
		var icon: Texture2D = ItemIcons.texture_for(Crafting.station_icon(benches[i].kind))
		if icon != null:
			draw_texture(icon, Vector2(at.position) + Vector2(1, 1), Color(1, 1, 1, 1.0 if open else BENCH_OVER if i == _over_bench else BENCH_REST))
		if open:
			draw_rect(Rect2(at.position.x, line - 1, at.size.x, 2), Hud.SELECT)
		elif fresh != null and fresh.count(benches[i].kind) > 0:
			draw_rect(Rect2(at.end.x - BENCH_DOT, at.position.y + 1, BENCH_DOT, BENCH_DOT), UiText.GOLD)


## What the line under the rows says of those above and of those below ("" = none), and how many of them are new, as far as there is room for the words:
## those below first.
func more_words() -> PackedStringArray:
	var past: Vector2i = rows_past()
	var up: String = MORE_UP % past.x if past.x > 0 else ""
	var down: String = MORE_DOWN % past.y if past.y > 0 else ""
	var room: int = panel_rect().size.x - 2 * PAD - 2 - HEAD_GAP
	var news: String = NamesKo.new_recipes(_fresh_among(first + fit(), recipes.size()))
	if not news.is_empty() and UiText.width(up) + UiText.width(down + news) <= room:
		down += news
	news = NamesKo.new_recipes(_fresh_among(0, first))
	if not news.is_empty() and UiText.width(up + news) + UiText.width(down) <= room:
		up += news
	return [up, down]


func _new_mark(i: int) -> void:
	var row: Rect2 = Rect2(row_rect(i))
	var left: int = _glows.get(recipes[i].id, 0)
	var glow: float = float(left) / NEW_GLOW_TICKS
	draw_rect(row, Color(MARK_OK, NEW_TINT + NEW_GLOW * glow * glow))
	draw_rect(Rect2(row.position, Vector2(NEW_BAR_W, row.size.y)), HOT if glow > 0.0 else MARK_OK)


## The hot row `i` (Hammer): light over the piece as bright as the metal, and under the row a mark running to the bright stretch where the blow
## counts. After a good blow the light goes out in sparks, after a poor one at once.
## A pot (Brew) glows in its potion's colour, and once he has stirred a few (Config.STIR_SHOWN) by that alone: no frame, no bar.
func _draw_hammer(i: int) -> void:
	var row: Rect2i = row_rect(i)
	var o: Vector2i = output_slot(i)
	var c: Vector2 = Vector2(o) + Vector2(Hud.SLOT, Hud.SLOT) / 2.0
	if hammer.blow == Hammer.Blow.NONE:
		var hot: bool = Hammer.judge(hammer.ticks) == Hammer.Blow.HIT
		var ink: Color = HOT if not hammer is Brew else pot_ink(hammer).lerp(Color.WHITE, 0.5 if hot else 0.0)
		draw_rect(Rect2(Vector2(o), Vector2(Hud.SLOT, Hud.SLOT)), Color(ink, 0.55 * hammer.glow()))
		if hammer is Brew and stirs >= Config.STIR_SHOWN:
			return
		_frame(row.grow(1), HOT if hot else MARK_NO.lerp(MARK_OK, hammer.glow()))
		var px: float = float(row.size.x) / Config.HAMMER_TICKS
		var bar: Rect2 = Rect2(row.position.x, row.end.y - HAMMER_BAR_H, row.size.x, HAMMER_BAR_H)
		draw_rect(bar, Hud.FRAME_DARK)
		draw_rect(Rect2(bar.position.x + roundf(px * Config.HAMMER_FROM_TICKS), bar.position.y,
			roundf(px * (Config.HAMMER_UNTIL_TICKS - Config.HAMMER_FROM_TICKS)), HAMMER_BAR_H), HOT if hot else MARK_OK)
		draw_rect(Rect2(bar.position.x + minf(roundf(px * hammer.ticks), bar.size.x - 2.0), bar.position.y - 1.0, 2, HAMMER_BAR_H + 2), Hud.DIGIT)
		return
	if hammer.blow != Hammer.Blow.HIT:
		return
	var left: float = 1.0 - float(hammer.since) / Config.HAMMER_REST_TICKS
	draw_rect(Rect2(Vector2(o), Vector2(Hud.SLOT, Hud.SLOT)), Color(HOT, 0.8 * left))
	_frame(row.grow(1), Color(HOT, left))
	for k: int in HAMMER_SPECKS:
		MadeView.put(self, hammer_speck(k, c, left), Color(HOT if k % 3 == 0 else MARK_OK, minf(left * 2.0, 1.0)))


## What a pot glows in: its potion's colour, as where a bottle of it breaks.
static func pot_ink(pot: Hammer) -> Color:
	return Glints3D.SPLASHES[maxi(Potions.effect_of(pot.recipe.output), 0)]


func _pot_word(pot: Brew) -> String:
	return NamesKo.stir_done(0 if pot.left else stirred) if pot.blow == Hammer.Blow.HIT else NamesKo.STIR_NOW if pot.bright() else NamesKo.STIR_WAIT


## The px speck `k` of a good blow on what lies round `c` is on with so much of its time `left` (1 to 0): out from the edge of the picture, and down.
static func hammer_speck(k: int, c: Vector2, left: float) -> PackedVector2Array:
	var way: Vector2 = Vector2.from_angle(TAU * k / HAMMER_SPECKS + 0.2)
	var far: float = 10.0 + 8.0 * (k % 3)
	var gone: float = 1.0 - left
	var at: Vector2 = c + way * lerpf(HAMMER_SPECK_FROM, far, 1.0 - left * left) + Vector2(0.0, HAMMER_SPECK_FALL * gone * gone)
	return MadeView.stroke(at, way * far * 2.0 * left + Vector2(0.0, 2.0 * HAMMER_SPECK_FALL * gone), MadeView.long_now(k % 2 == 0, left))


## What a player is to go for to make `r`: the inputs there is too little of, if nothing else keeps him from it (Crafting.refusal says one reason).
static func short_of(r: Crafting.Recipe, for_class: String, inv: Inventory, world: WorldProgress = null, land: WorldData = null,
		near: Array[WorldData.Chest] = []) -> Array[Crafting.Ingredient]:
	if Crafting.refusal(r, for_class, inv, world, land, near) != Crafting.WHY_MISSING:
		return []
	return Crafting.held_up_by(r, inv, near)


## Row `i`'s inputs. With `short` (short_of) once more, over the row's dimming: those with how much there is of them.
func _inputs(i: int, short: Array[Crafting.Ingredient] = []) -> void:
	var r: Crafting.Recipe = recipes[i]
	var o: Vector2i = input_slot(i)
	var next: Vector2i = Vector2i(Hud.SLOT + INPUT_GAP, 0)
	if r.is_repair():
		# M7a: the worn item (its bar as it is) and the material -> the item at full durability.
		var worn: ItemStack = Gear.most_worn(inventory, r.repair)
		_slot(o, worn.id if worn != null else r.repair, 1, ItemDB.Grade.NONE, worn.durability if worn != null else Gear.max_durability(r.repair))
		o += next
	if r.inputs.is_empty():
		UiText.draw(self, o + Vector2i(1, 3), NamesKo.VOW_FREE, UiText.DIM)
	var from: Array[WorldData.Chest] = Crafting.stores(r, chests)
	var free: int = inputs_max() - inputs_shown(r)
	for ing: Crafting.Ingredient in Crafting.as_paid(r, inventory).inputs:
		var piece: ItemStack = Gear.to_enchant(inventory, ing.items(), r.rune, r.stone) if ing.stays else null  # R89: as worn as it is
		var parts: Array[Array] = parts_of(r, ing, free, raw_of(r, ing) if short.is_empty() else &"")
		free -= parts.size() - 1
		for part: Array in parts:
			var id: StringName = part[0]
			var n: int = part[1]
			var as_: Crafting.Ingredient = part[2]
			_slot(o, id, 1 if short.has(ing) else n, as_.grade, piece.durability if piece != null else -1)
			if mends_from_chest(r, id) if r.is_repair() and as_ == ing else Crafting.from_chests(inventory, as_, from) > 0:
				_chest_mark(o)
			if short.has(ing):
				_frame(Rect2i(o, Vector2i(Hud.SLOT, Hud.SLOT)), SHORT)
				_tally(Crafting.have_input(inventory, ing, from), ing.count, o)
			o += next


## What input `ing` of `r` is made of first, now that the row is pressed (Crafting.Chain); empty: there is enough of it, or `r` cannot be made.
func raw_of(r: Crafting.Recipe, ing: Crafting.Ingredient) -> StringName:
	if Crafting.have_input(inventory, ing, Crafting.stores(r, chests)) >= ing.count or not Crafting.refusal(r, class_id, inventory, progress, surface, chests).is_empty():
		return &""
	var by: Crafting.Recipe = Crafting.made_here(r, ing, chests)
	return by.inputs[0].item if by != null else &""


## What the slots of input `ing` of `r` show, each [item, count, the input it is taken as]. What is made first for it, of `raw` (raw_of), is there as what
## goes as the row is pressed: the ore itself in the bar's place or, where some bars are there and the row has a `free` slot, those bars and the ore behind
## them (without one: the bars, all of them; the card says the rest). The bar it is made into first is the card's to tell.
func parts_of(r: Crafting.Recipe, ing: Crafting.Ingredient, free: int, raw: StringName) -> Array[Array]:
	var from: Array[WorldData.Chest] = Crafting.stores(r, chests)
	var out: Array[Array] = []
	if raw.is_empty() and r.is_repair():
		for part: Array in Crafting.parts(inventory, ing, chests):  # one worn hide and one whole: both
			out.append([part[0], part[1], ing])
		return out
	var there: int = Crafting.have_input(inventory, ing, from)
	if raw.is_empty() or there > 0:
		var goes_on: ItemStack = Gear.to_enchant(inventory, ing.items(), r.rune, r.stone) if (r.rune > 0 or r.stone > RuneStone.NONE) and ing.stays else null  # the very one it is cut into
		out.append([goes_on.id if goes_on != null else Crafting.shown_input(inventory, ing, from), ing.count if raw.is_empty() or free < 1 else there, ing])
	if not raw.is_empty() and (there == 0 or free > 0):
		var by: Crafting.Recipe = Crafting.made_here(r, ing, from)
		var goes: Crafting.Ingredient = Crafting.input_of(by.inputs[0], Crafting.times_first(by, ing, inventory, from))
		out.append([raw, goes.count, goes])
	return out


## Where row `i` shows its input `j`: the first slot of it.
func slot_of(i: int, j: int) -> Vector2i:
	var r: Crafting.Recipe = recipes[i]
	var free: int = inputs_max() - inputs_shown(r)
	var k: int = int(r.is_repair())
	for before: int in j:
		var n: int = parts_of(r, r.inputs[before], free, raw_of(r, r.inputs[before])).size()
		k += n
		free -= n - 1
	return input_slot(i, k)


## Not in the rust of what is short: nothing is to be fetched for it.
func _whose_tag(whose: String, at: Vector2i) -> void:
	var plate: Rect2i = Rect2i(at - Vector2i(0, 2), Vector2i(UiText.width(whose) + 2 * WHOSE_PAD, UiText.LINE + 2))
	draw_rect(Rect2(plate), PANEL_FILL)
	_frame(plate, UiText.DIM)
	UiText.draw(self, at + Vector2i(WHOSE_PAD, 0), whose, UiText.INK)


## Along the bottom of the slot at `o`: `have` of `need` in the 3x5 digits. Two of two digits ("12/80") are a px wider than the slot.
func _tally(have: int, need: int, o: Vector2i) -> void:
	var text: String = "%d/%d" % [have, need]
	var wide: int = text.length() * 4 - 1
	var at: Vector2i = o + Vector2i(maxi(Hud.SLOT - 2 - wide, 0), Hud.SLOT - 7)
	draw_rect(Rect2(o + Vector2i(1, Hud.SLOT - TALLY_LINE - 2), Vector2(Hud.SLOT - 2, TALLY_LINE + 1)), TALLY_BACK)
	for ch: String in text:
		var rows: Array = SLASH if ch == "/" else Hud.DIGITS[ch.to_int()]
		_pixels(rows, at + Vector2i.ONE, Hud.FRAME_DARK)
		_pixels(rows, at, Hud.WARN_INK)
		at.x += 4


## A slot at `o` with `item`, its count and grade dot; M7a: `durability` >= 0 draws its bar (Hud.draw_durability) when less
## than full (a repair's output: full, so no bar).
func _slot(o: Vector2i, item: StringName, count: int, grade: int, durability: int = -1) -> void:
	var r: Rect2i = Rect2i(o, Vector2i(Hud.SLOT, Hud.SLOT))
	draw_rect(Rect2(r), Hud.FILL)
	_frame(r, Hud.FRAME_DARK)
	_frame(r.grow(-1), Hud.FRAME)
	var tex: Texture2D = ItemIcons.texture_for(item)
	if tex != null:
		draw_texture(tex, Vector2(o + Vector2i(1, 1)))
	if grade == ItemDB.Grade.FINE:
		draw_rect(Rect2(Vector2(o + Vector2i(2, 2)), Vector2(2, 2)), Hud.FINE_MARK)
	if count > 1:
		Hud.draw_count(self, count, o + Vector2i(Hud.SLOT - 3, Hud.SLOT - 3))
	if durability >= 0:
		Hud.draw_durability(self, o, durability, Gear.max_durability(item))


## Whether repair `r` takes some of `id`, one of the items its material may be, out of a chest: the mark on that item's slot.
func mends_from_chest(r: Crafting.Recipe, id: StringName) -> bool:
	return not chests.is_empty() and Crafting.plan(inventory, r.inputs[0], chests).any(func(t: Crafting.Take) -> bool: return t.chest != null and t.item == id)


## On the input slot at `o`: some of it comes out of a chest beside the station.
func _chest_mark(o: Vector2i) -> void:
	var at: Vector2i = o + Vector2i(Hud.SLOT - CHEST_W - 2, 2)
	draw_rect(Rect2(Vector2(at - Vector2i.ONE), Vector2(CHEST_W + 2, CHEST_MARK.size() + 2)), PANEL_FILL)
	_pixels(CHEST_MARK, at, MARK_OK)


## On the output slot at `o`: this row is a vow's, a talent's or a gleam's, on paper of `ink`.
func _vow_tag(o: Vector2i, ink: Color) -> void:
	var inks: Dictionary[String, Color] = VOW_TAG_INKS.duplicate()
	if ink != inks["i"]:
		inks["i"] = ink
		inks["s"] = ink.darkened(0.25)
	var at: Vector2i = o + Vector2i(Hud.SLOT - 4, Hud.SLOT - 7)
	for y: int in VOW_TAG.size():
		var row: String = VOW_TAG[y]
		for x: int in row.length():
			if row[x] != ".":
				draw_rect(Rect2(Vector2(at + Vector2i(x, y)), Vector2.ONE), inks[row[x]])


## The paper of row `r`'s tag: ivory, but the gleam's the colour the name he goes by now would have.
func tag_ink(r: Crafting.Recipe) -> Color:
	var named: StringName = deeds.goes_by(r.output, class_id) if r.gleams else &""
	return Vow.gleam(named) if not named.is_empty() else VOW_TAG_INKS["i"]


## `rows` ("1" = lit) at `at` in `color`.
func _pixels(rows: Array, at: Vector2i, color: Color) -> void:
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			if row[x] == "1":
				draw_rect(Rect2(Vector2(at + Vector2i(x, y)), Vector2.ONE), color)


func _frame(r: Rect2i, color: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), color)
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), color)
