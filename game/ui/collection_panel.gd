class_name CollectionPanel
extends Node2D
## M11b: the world's collection panel (game-concept §4; ● §2 the units and scopes; 코덱스·채색 필사본 UI is 2차, so this is a PLACEHOLDER drawn in
## code, no UI art), on the HUD's canvas layer like the chest and shop panels. Key K (Main.toggle_collection)
## opens it; the player stands while it is open (Player.ui_locked), K, Tab or Esc close it, going down closes it, a prayer refuses it, and
## the game goes on behind it (no pause).
##   - One page at a time: the class's of who opens it first; everybody's and the other classes' (docs/design/life.md 1) by the tabs down its left
##     side, each with the class's weapon, or with the move keys past the first or the last cell.
##   - Header: its name, the page's, entries registered / all of the page's, a gold underline.
##   - One cell per row of the page (Config.COLLECTION_ENTRIES): what its `pic` names (an item's or a skill's icon), else the creature (CreatureView.icon: its east standing picture,
##     cropped to what is drawn), the first picture of a sheet (`img`) or the item (ItemIcons) once registered,
##     its dark silhouette until then (a "deed" entry's picture, darker). One that takes several has a pip for each, or (more than PIPS_MAX) a bar.
##     Its unit (생물, 자원, 업적) is on its card.
##   - 2-3: the selected entry (the mouse over it, or the move keys) has a gold frame; what it is, how it is registered and how far it is is
##     the HUD's card beside the panel (ui/info_card.gd).
##   - One line per benefit (class, all, world): its mark, what it gives (NamesKo.benefit) and that it is held; before that a lock, as the choice's rows under it have,
##     and how many entries of which page it waits for (not "1/5": who saw that first took it for received). Over them, on a page that leaves a row of
##     cells empty, what is counted there and what fills it (NamesKo.BENEFITS_FOR).
##     The one under the mouse has a pale frame, and the card tells it in full (`pointed`, InfoCard.of_benefit).
## What it shows is read from the Collection (the world's); it redraws when that changes.

const PAD: int = 4
const HEADER: int = 16
const COLUMNS: int = 5
## IMPL: five across, so that everybody's ten take two rows and the choice's panel has its place under this one (ChoicePanel.rect_for), and a cell that holds
## the largest picture (the silver stag's east standing one, 22 x 31) inside its frame, so that the panel stays clear of the player.
const CELL: int = 36
const CELL_GAP: int = 2
const BENEFIT_GAP: int = 3
const BENEFIT_H: int = 18
## In a benefit's line: where what it gives begins, how far from its end what it waits for stops, and the least between the two, or they read as one sentence.
const BENEFIT_TEXT_X: int = 20
const BENEFIT_END: int = 3
const BENEFIT_APART: int = 9
const TITLE: String = "컬렉션"
const MARGIN: int = 4
const PIP: int = 2
const PIP_GAP: int = 2
const PIPS_A_ROW: int = 5
const PIPS_MAX: int = 10
## A tab: a 16 px picture in its frame.
const TAB: int = 18
const TAB_GAP: int = 2
const PAGE_MARK_ALL: StringName = &"benefit_all"
const SILHOUETTE: Color = Color8(0x3f, 0x37, 0x30)
## What takes many times is no secret: its picture shows, darker until it is done.
const NOT_YET: Color = Color(0.55, 0.52, 0.5)
const CELL_DARK: Color = Color8(0x1a, 0x17, 0x14)
## A tab that is not the page shown.
const TAB_VEIL: Color = Color(0.102, 0.090, 0.078, 0.4)
const UNIT_COLOURS: Dictionary[String, Color] = {"creature": Color8(0xc0, 0x6a, 0x2e), "resource": Color8(0xef, 0xe3, 0xc6),
	"achievement": Color8(0xf4, 0xc9, 0x5d)}
## The benefits, left to right, and their marks' pictures (ItemIcons.MAPS).
const BENEFIT_LINES: int = 3
## The marks drawn for them; another class's is its weapon.
const BENEFIT_MAPS: Dictionary[StringName, StringName] = {&"archer": &"benefit_class", &"all": &"benefit_all", &"world": &"benefit_world"}

## The pictures and silhouettes per entry id.
static var _pictures: Dictionary[String, ImageTexture] = {}
static var _shadows: Dictionary[String, ImageTexture] = {}
static var _marks: Dictionary[StringName, ImageTexture] = {}

var collection: Collection
## The page it shows ("": everybody's) and whose it opened for.
var page: String = ""
var mine: String = ""
## The altar's tier as it was opened.
var altar: int = 0
## 2-3: the entry of the page the card tells of.
var selected: int = 0
## The benefit whose line the mouse or the pad's frame is on (&"": none).
var pointed: StringName = &""
var _seen: int = -1


func _init() -> void:
	name = &"CollectionPanel"
	visible = false


func is_open() -> bool:
	return visible


func open_for(c: Collection, class_id: String = "", altar_tier: int = Config.ALTAR_TIER_MAX) -> void:
	collection = c
	altar = altar_tier
	mine = class_id
	pointed = &""
	turn_to(mine if pages().has(mine) else "")
	_seen = c.revision
	visible = true
	queue_redraw()


func close() -> void:
	visible = false
	collection = null


## The pages there are, in the tabs' order: everybody's, the classes'; a class that is only being tried has its own for itself.
func pages() -> PackedStringArray:
	var out: PackedStringArray = [""]
	for id: String in Config.CLASSES:
		if not rows_of(id).is_empty():
			out.append(id)
	if not mine.is_empty() and not out.has(mine) and not rows_of(mine).is_empty():
		out.append(mine)
	return out


## The rows of page `id`, as its world has them.
func rows_of(id: String) -> PackedInt32Array:
	return collection.rows_on(id) if collection != null else Collection.page_rows(id)


func turn_to(to: String, at: int = 0) -> void:
	page = to
	selected = at
	queue_redraw()


func selected_row() -> Dictionary:
	return Collection.row_at(rows_of(page)[selected])


## 2-3: the move keys (Main): left / right = 1, on to the page before or after past its ends; up / down = COLUMNS, staying on the entries (down onto a shorter row: its last).
func move_selection(step: int) -> void:
	pointed = &""
	var to: int = selected + step
	var last: int = rows_of(page).size() - 1
	if step == COLUMNS and to > last and last / COLUMNS > selected / COLUMNS:
		to = last  # a row under his that does not reach as far
	if to >= 0 and to < rows_of(page).size():
		selected = to
		queue_redraw()
	elif absi(step) == 1:
		var all: PackedStringArray = pages()
		var next: String = all[posmod(all.find(page) + step, all.size())]
		turn_to(next, 0 if step > 0 else rows_of(next).size() - 1)


## 2-3: the entry at view point `point`, or -1.
func entry_at(point: Vector2) -> int:
	for i: int in rows_of(page).size():
		if Rect2(cell_rect(i, _view())).has_point(point):
			return i
	return -1


## The benefit whose line is at view point `point` (&"": none).
func benefit_at(point: Vector2) -> StringName:
	for j: int in BENEFIT_LINES:
		if Rect2(benefit_rect(j, _view())).has_point(point):
			return shown_benefits()[j]
	return &""


## The mouse, or the pad's frame, is at view point `point`.
func point_at(point: Vector2) -> void:
	if benefit_at(point) != pointed:
		pointed = benefit_at(point)
		queue_redraw()


## A click at view point `point`: on a tab it turns to its page. Whether it was one.
func click_at(point: Vector2) -> bool:
	var all: PackedStringArray = pages()
	for j: int in all.size():
		if Rect2(tab_rect(j, _view())).has_point(point):
			turn_to(all[j])
			return true
	return false


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventMouse:
		return
	if event is InputEventMouseMotion:
		point_at(get_local_mouse_position())
	var i: int = entry_at(get_local_mouse_position())
	if event is InputEventMouseMotion and i >= 0 and i != selected:
		selected = i
		queue_redraw()
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and click_at(get_local_mouse_position()):
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible and collection != null and collection.revision != _seen:
		_seen = collection.revision
		queue_redraw()


## The picture of an entry's row: the first of the sheet `img`, the icon its `pic` names, the creature's east standing picture (cropped) or the item's icon.
static func picture_of(row: Dictionary) -> Image:
	var what: StringName = row["what"]
	var how: String = row["how"]
	if row.has("img"):
		var path: String = row["img"]
		var sheet: Image = LightGen.to_rgba8((load(path) as Texture2D).get_image())
		var first: Image = sheet.get_region(Rect2i(0, 0, 32, 32))
		return first.get_region(first.get_used_rect())
	if row.has("pic"):
		var pic: StringName = row["pic"]
		return LightGen.to_rgba8((ItemIcons.texture_for(pic) if ItemDB.has(pic) else SkillIcons.texture_for(pic)).get_image())
	if how == "item":
		return LightGen.to_rgba8(ItemIcons.texture_for(what).get_image())
	return CreatureView.icon(what)


## `img` as a silhouette: every drawn pixel SILHOUETTE.
static func shadow_of(img: Image) -> Image:
	var out: Image = Image.create_empty(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a8 >= 128:
				out.set_pixel(x, y, SILHOUETTE)
	return out


static func picture_texture(row: Dictionary) -> ImageTexture:
	var key: String = row["id"]
	if not _pictures.has(key):
		_pictures[key] = ImageTexture.create_from_image(picture_of(row))
	return _pictures[key]


static func shadow_texture(row: Dictionary) -> ImageTexture:
	var key: String = row["id"]
	if not _shadows.has(key):
		_shadows[key] = ImageTexture.create_from_image(shadow_of(picture_of(row)))
	return _shadows[key]


static func mark_texture(which: StringName) -> Texture2D:
	return _mark(BENEFIT_MAPS[which]) if BENEFIT_MAPS.has(which) else ItemIcons.texture_for(Config.CLASS_WEAPONS[String(which)])


static func _mark(map: StringName) -> ImageTexture:
	if not _marks.has(map):
		_marks[map] = ImageTexture.create_from_image(ItemIcons.image_from_map(map))
	return _marks[map]


## How many rows of cells there is room for: the longest page's.
static func rows() -> int:
	var most: int = 0
	for id: String in [""] + Array(Config.CLASSES):
		most = maxi(most, Collection.page_rows(id).size())
	return ceili(float(most) / COLUMNS)


## The panel's rect for a view of `view` px: at the top right, like the crafting panel, clear of the player in the view's middle (the
## game goes on behind it).
static func panel_rect_for(view: Vector2i) -> Rect2i:
	var w: int = 2 * PAD + TAB + TAB_GAP + COLUMNS * CELL + (COLUMNS - 1) * CELL_GAP
	var h: int = PAD + HEADER + rows() * CELL + (rows() - 1) * CELL_GAP + BENEFIT_GAP + BENEFIT_LINES * (BENEFIT_H + CELL_GAP) - CELL_GAP + PAD
	return Rect2i(view.x - w - MARGIN, MARGIN, w, h)


## Tab `j`'s rect, one under the other down its left side.
static func tab_rect(j: int, view: Vector2i) -> Rect2i:
	return Rect2i(panel_rect_for(view).position + Vector2i(PAD, PAD + HEADER + j * (TAB + TAB_GAP)), Vector2i(TAB, TAB))


## Cell `i`'s rect (the page's order, COLUMNS a row, the top row first).
static func cell_rect(i: int, view: Vector2i) -> Rect2i:
	var p: Rect2i = panel_rect_for(view)
	return Rect2i(p.position + Vector2i(PAD + TAB + TAB_GAP + (i % COLUMNS) * (CELL + CELL_GAP), PAD + HEADER + (i / COLUMNS) * (CELL + CELL_GAP)),
		Vector2i(CELL, CELL))


## Where a picture of `size` goes in cell `i`: centred.
static func picture_at(i: int, size: Vector2i, view: Vector2i) -> Vector2i:
	var r: Rect2i = cell_rect(i, view)
	return r.position + (r.size - size) / 2


## The bar of cell `i`, along its bottom.
static func bar_rect(i: int, view: Vector2i) -> Rect2i:
	var r: Rect2i = cell_rect(i, view)
	return Rect2i(r.position.x + 4, r.end.y - 7, CELL - 8, 3)


## Pip `k`'s rect of a cell `i` that takes `need` (PIPS_A_ROW a row from the cell's bottom left, the first row on top).
static func pip_rect(i: int, k: int, need: int, view: Vector2i) -> Rect2i:
	var r: Rect2i = cell_rect(i, view)
	var row_count: int = ceili(float(need) / PIPS_A_ROW)
	var across: int = PIPS_A_ROW * PIP + (PIPS_A_ROW - 1) * PIP_GAP
	var top: int = r.end.y - 3 - row_count * PIP - (row_count - 1) * PIP_GAP
	return Rect2i(r.position.x + (CELL - across) / 2 + (k % PIPS_A_ROW) * (PIP + PIP_GAP), top + (k / PIPS_A_ROW) * (PIP + PIP_GAP), PIP, PIP)


## Benefit `j`'s rect (2-3: one under the other across the panel's inside, under the cells).
static func benefit_rect(j: int, view: Vector2i) -> Rect2i:
	var p: Rect2i = panel_rect_for(view)
	var from_end: int = (BENEFIT_LINES - j) * (BENEFIT_H + CELL_GAP) - CELL_GAP
	return Rect2i(p.position.x + PAD + TAB + TAB_GAP, p.end.y - PAD - from_end, p.size.x - 2 * PAD - TAB - TAB_GAP, BENEFIT_H)


## Whether page `id` leaves the last row of cells empty, for the benefits' heading, and where that goes: over the first line, by its left end.
static func has_heading(id: String, third: bool = false) -> bool:
	return Collection.page_rows(id, third).size() <= (rows() - 1) * COLUMNS


static func heading_at(view: Vector2i) -> Vector2i:
	return benefit_rect(0, view).position + Vector2i(1, -UiText.LINE - 2)


func _view() -> Vector2i:
	return Vector2i(get_viewport_rect().size)


func _draw() -> void:
	if collection == null:
		return
	var view: Vector2i = _view()
	var p: Rect2i = panel_rect_for(view)
	draw_rect(Rect2(p), Hud.FILL)
	_frame(p, Hud.FRAME_DARK)
	_frame(p.grow(-1), Hud.FRAME)
	_header(p)
	var all: PackedStringArray = pages()
	for j: int in all.size():
		_tab(tab_rect(j, view), all[j])
	var shown: PackedInt32Array = rows_of(page)
	for i: int in shown.size():
		_cell(i, Collection.row_at(shown[i]), view)
	if has_heading(page, collection.third):
		UiText.draw(self, heading_at(view), NamesKo.BENEFITS_FOR, UiText.INK)
	for j: int in BENEFIT_LINES:
		_benefit(j, view)


## Its name and the page's, "2/5" at the right, the gold underline.
func _header(p: Rect2i) -> void:
	UiText.draw(self, p.position + Vector2i(PAD + 1, PAD - 1), "%s · %s" % [TITLE, NamesKo.page(page)], UiText.GOLD)
	UiText.draw(self, Vector2i(p.end.x - PAD - 1, p.position.y + PAD - 1), "%d/%d" % [collection.page_count(page), rows_of(page).size()],
		UiText.INK, 2)
	draw_rect(Rect2(p.position.x + PAD, p.position.y + PAD + HEADER - 3, p.size.x - 2 * PAD, 1), Hud.SELECT_INNER)


## Page `id`'s tab: the class's weapon, dimmed unless it is the page shown; gold once the page is full.
func _tab(r: Rect2i, id: String) -> void:
	var here: bool = id == page
	draw_rect(Rect2(r), Hud.FILL if here else CELL_DARK)
	if id.is_empty():
		draw_texture(_mark(PAGE_MARK_ALL), Vector2(r.position + Vector2i(1, 1)))
	else:
		var weapon: StringName = Config.CLASS_WEAPONS.get(id, &"dagger")
		draw_texture(ItemIcons.texture_for(weapon), Vector2(r.position + Vector2i(1, 1)))
	if not here:
		draw_rect(Rect2(r.grow(-1)), TAB_VEIL)
	_frame(r, Hud.SELECT if here else (Hud.SELECT_INNER if collection.page_count(id) == rows_of(id).size() else Hud.FRAME_DARK))


## Cell `i` for `row`.
func _cell(i: int, row: Dictionary, view: Vector2i) -> void:
	var r: Rect2i = cell_rect(i, view)
	var id: StringName = row["id"]
	var done: bool = collection.has(id)
	draw_rect(Rect2(r), Hud.FILL if done else CELL_DARK)
	_frame(r, Hud.SELECT_INNER if done else Hud.FRAME_DARK)
	var shut: bool = not done and Collection.shut(row, altar)
	var plain: bool = done or row["how"] in ["deed", "kills"] and not row.has("img") and not shut
	var tex: ImageTexture = picture_texture(row) if plain else shadow_texture(row)
	draw_texture(tex, Vector2(picture_at(i, Vector2i(tex.get_size()), view)), Color.WHITE if done or not plain else NOT_YET)
	if i == selected:
		_frame(r.grow(1), Hud.SELECT)
	if shut:
		return
	var need: int = row["count"]
	var have: int = collection.progress_of(id)
	if need > PIPS_MAX:
		var bar: Rect2i = bar_rect(i, view)
		draw_rect(Rect2(bar), Hud.FRAME)
		draw_rect(Rect2(bar.position, Vector2i(ceili(float(bar.size.x) * have / need), bar.size.y)), Hud.SELECT)
	elif need > 1:
		for k: int in need:
			draw_rect(Rect2(pip_rect(i, k, need, view)), Hud.SELECT if k < have else Hud.FRAME)


## The benefits' lines: the class's of the page shown (of everybody's: of who looks; a class being tried has none: the archer's), then everybody's two.
func shown_benefits() -> Array[StringName]:
	var whose: String = mine if page.is_empty() else page
	return [StringName(whose if Config.CLASSES.has(whose) else Config.COLLECTION_CLASS), &"all", &"world"]


## "그림 3개 더" (on another page than the class's own "아처 3개 더"): how many more entries, and whose, benefit `which` waits for with `have` of them;
## "받음" once it is lit.
static func waits_text(which: StringName, have: int, on: String = "") -> String:
	var n: int = Collection.needed_for(which) - have
	var whose: String = NamesKo.PAGES_TOGETHER
	if Config.CLASSES.has(String(which)):
		whose = NamesKo.PAGE_HERE if on == String(which) else NamesKo.page(String(which))
	return NamesKo.BENEFIT_WAITS.format({"page": whose, "n": n}) if n > 0 else NamesKo.BENEFIT_HELD


## Benefit line `j`: its mark, what it gives and that he has it, framed like a registered cell (the brighter frame is the selected one's alone); dim and
## with a lock before, and what it waits for.
func _benefit(j: int, view: Vector2i) -> void:
	var r: Rect2i = benefit_rect(j, view)
	var which: StringName = shown_benefits()[j]
	var lit: bool = collection.benefit(which)
	draw_rect(Rect2(r), Hud.FILL if lit else CELL_DARK)
	_frame(r, UiText.INK if which == pointed else Hud.SELECT_INNER if lit else Hud.FRAME_DARK)
	draw_texture(mark_texture(which) if lit else SkillIcons.lock_texture(), Vector2(r.position + Vector2i(2, 1)))
	UiText.draw(self, r.position + Vector2i(BENEFIT_TEXT_X, 3), NamesKo.benefit(which), UiText.INK if lit else UiText.DIM)
	UiText.draw(self, Vector2i(r.end.x - BENEFIT_END, r.position.y + 3), waits_text(which, collection.counted_for(which), page),
		UiText.GOLD if lit else UiText.DIM, 2)


func _frame(r: Rect2i, color: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
	draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), color)
	draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), color)
