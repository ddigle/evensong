class_name Hud
extends CanvasLayer
## Minimal HUD (M2a): the hotbar strip at the bottom centre (icons, stack counts, the selected slot)
## and, toggled with Tab, the rest of the inventory as a grid above it (display only). Drawn in code
## on its own canvas layer, so neither the camera nor the evening darkness touch it. No text: counts
## use a 3x5 pixel digit set drawn here (no font dependency). Colours from brief §4 (base and faith
## rows), no cool greys. The sacred-fire UI layer (game-concept §10) is not this; it is 2차.
## Layout values are IMPL.
## M4a (bind_player): the local player's HP and stamina bars at the top left; while down, two bars at the
## top centre (the time left before it dies, the revive so far, plus the give-up hold under them); while
## dead, the respawn countdown in seconds (the 3x5 digits drawn 3x) at the top centre (the death spot and
## its bag stay in view in the middle). PLACEHOLDERS drawn in
## code (no HUD art exists), kept small for 480x270 at integer scale (● R31).
## M6a: the local player's effects (buff, poison) as small icons under the stamina bar with a 1 px time-left bar
## (EffectMarks, PLACEHOLDERS), and the crafting panel (`crafting`, ui/crafting_panel.gd) that Main opens with Tab
## at a station.
## M7a (PLACEHOLDERS drawn in code): a durability bar in every slot whose item is worn (draw_durability: 14x2 px at the
## slot's bottom, gold over half, amber, rust under a quarter; a broken item's bar is all rust), the armour slot left of
## the hotbar (shown while the inventory is open or armour is worn: the worn piece and its bar, else a dim armour
## outline; a click on it while the inventory is open takes the armour off: armor_clicked), and the chest panel
## (`chest`, ui/chest_panel.gd) that Main opens with F at a storage chest.
## M8a: the merchant's shop panel (`shop`, ui/shop_panel.gd) that Main opens with F at the merchant.
## M9a (PLACEHOLDERS drawn in code, offline: only for a player with `skills_on`; a session draws none until M9c): the skill row
## right of the hotbar (SKILL_GAP apart): the slots 1 2 3 R (slot frames like the hotbar's, the skill's icon (SkillIcons), the key
## on a cap over its lower edge; a cooling slot is veiled from the top by the share of its cooldown left with a
## gold sweep line at the veil's edge; the choice slot 3 is locked (dark, a lock: not in the slice); a named skill not built
## yet (M9b) shows a dim diamond; 2-3: a skill's name or why its key was refused shows as a line of text over the row, in place of
## M9a's red frame), and above it the class
## resource: a bar in the class's colour, or (the herbalist, whose material is items) one pip per healing herb carried, and from where the
## signature's cost is on it a line to the signature's slot (skill_cost_way). In the turned look all of that stands elsewhere (SkillRow).
## M10a (PLACEHOLDERS drawn in code): the zeal's icon (EffectMarks.Kind.ZEAL) and time-left bar after the other effects', and the
## local player's turn prompt while its turn's window is open (Main: show_prayer_prompt): the arrow's key
## (PrayerMark.prompt_texture) at the top centre and the window bar draining under it.
## M10-fix (PLACEHOLDER drawn in code): the nine lamps of the altar as a 3 x 3 grid at the top centre above the prompt, while a
## prayer's lamps show and the local player is at the altar (Main: show_prayer_lamps): participants south of the altar cover its
## bottom lamp row, so everyone there reads the lamps here too.
## M11b: the collection panel (`collection`, ui/collection_panel.gd) that Main opens with K.
## M12a (PLACEHOLDER drawn in code, no text): the boss's HP bar at the top centre while Main shows it (show_boss: the local player in the
## boss's room, the boss awake): the leader's mitre (LeaderArt.MITRE_MAP) at its left, a scarlet fill over clotted blood, one pip per phase
## at its right (the phases reached lit demon orange), its frame ember while the boss is exposed (a pillar's debris). 2-3: the corrupted saint's
## has its cracked halo (SaintView.HALO_MAP) and its fill goes ash grey while it stands on a corruption pool (blows are halved).
## 2-3 text: the boss's name over its bar (and what the changed frame or fill means), the effects as rows (icon, bar, name, and for a moment or
## while the inventory is open what they do; the ward too), why a key was refused as one line over the hotbar (refuse), and the card
## (`card`, ui/info_card.gd) that says what the hovered or selected item, recipe, offer or entry is while a panel is open.
## Playtest 12-11 (milestones): the notes on dark plates (under the boss bar while it shows; a goal's stays longer), a relic got says what
## it is for (_watch_relics), the lamps grid on a framed plate a little lower, and the turn's words (yours under the prompt, another's
## under the grid).

signal armor_clicked(part: int)
## A click on slot `i` of the open inventory (not while the chest's, the merchant's or the collection panel is open: their clicks are their own).
signal slot_clicked(i: int)
## A Shift+click (the controller's X) on armour in the open bag: put it on where it lies.
signal wear_clicked(i: int)
## The weapon's row in the worn gear's panel: the next of its names (Vow.turn).
signal name_clicked

const SLOT: int = 18                 # slot square, px (16 px icon + 1 px frame)
const GAP: int = 2                   # between slots
const BOTTOM: int = 4                # hotbar distance from the viewport's bottom edge
const ROW_GAP: int = 4               # between the hotbar and the inventory grid
const FILL: Color = Color(0.180, 0.165, 0.149, 0.86)     # #2e2a26 (§4 base), a little see-through
const FRAME: Color = Color8(0x4a, 0x42, 0x3a)            # §4 base
const FRAME_DARK: Color = Color8(0x1a, 0x17, 0x14)       # §4 base (ash black)
const SELECT: Color = Color8(0xf4, 0xc9, 0x5d)           # §4 faith gold
const SELECT_INNER: Color = Color8(0x9c, 0x6a, 0x1f)     # §4 faith
const DIGIT: Color = Color8(0xef, 0xe3, 0xc6)            # §4 faith ivory
const FINE_MARK: Color = Color8(0xf4, 0xc9, 0x5d)        # grade 상급 dot
## M4a bars (IMPL layout): HP and stamina at the top left, the down bars at the top centre.
const BAR_AT: Vector2i = Vector2i(4, 4)
const HP_BAR: Vector2i = Vector2i(60, 4)
const STAMINA_BAR: Vector2i = Vector2i(60, 2)
const DOWN_BAR: Vector2i = Vector2i(80, 3)
const DOWN_TOP: int = 24
const COUNT_SCALE: int = 3
const COUNT_TOP: int = 40
const HP_FILL: Color = Color8(0xb8, 0x43, 0x2f)          # warm rust red
const HP_LOST: Color = Color8(0x4a, 0x23, 0x1c)
const STAMINA_FILL: Color = Color8(0xf4, 0xc9, 0x5d)     # §4 faith gold
const STAMINA_LOW: Color = Color8(0x9c, 0x6a, 0x1f)      # §4 faith (below the dash cost)
const BLEED_FILL: Color = Color8(0xa3, 0x49, 0x2c)
const REVIVE_FILL: Color = Color8(0xf4, 0xc9, 0x5d)
const GIVE_UP_FILL: Color = Color8(0xef, 0xe3, 0xc6)
## PROVISIONAL (playtest start-3, not in the docs): the altar's hold bar's width when no prompt shows (px; with one it is the prompt's).
const HOLD_BAR_W: int = 60
## IMPL (named in M6-fix): px between the HUD's effect icons, and from the stamina bar down to them.
const EFFECT_ICON_GAP: int = 3
## 2-3 (IMPL): an effect's row (its icon over the 1 px bar, then its words), and how long a new effect also says what it does.
const EFFECT_ROW: int = 13
const EFFECT_WORDS_MS: int = 5000
## IMPL: the rows the effects and then the signs have under the bars: a card at the left of the grid may begin right below. A sign past them stands
## right of the bars and the hour's mark (sign_at), so far apart (px).
const SIGN_ROWS: int = 4
const SIGN_GAP: int = 6
## 2-3 (IMPL): the refused key's line (refuse): how long it shows (the same words again start over) and how far over the prompt it stands
## (clear of the skill row's own line).
const REFUSED_MS: int = 2200
const REFUSED_RAISE: int = 17
## IMPL: a dark plate behind it (the rust alone is hard to read over bright ground by day).
const REFUSED_PAD: int = 5
const REFUSED_PLATE: float = 0.72
## PROVISIONAL (playtest 12-11 dungeon1-8: notes over the busy village were unreadable): the notes' plates (REFUSED_PLATE dark) reach this
## far past their words (3: the top-right corner's 4 px margin keeps the plate on the screen).
const NOTE_PAD: int = 3
## IMPL: a plate (UiText.LINE + 1 high) begins so far over its line: the letters are 9 px high, so 2 px stay free over and under them.
const PLATE_UP: int = 2
## PROVISIONAL (by eye): a warning among them (warn): its plate, its frame, its words.
const WARN_PLATE: Color = Color(0.29, 0.09, 0.07, 0.88)
const WARN_FRAME: Color = Color8(0xd9, 0x6a, 0x4a)
const WARN_INK: Color = Color8(0xff, 0xd2, 0xa8)
## IMPL: the record of a won fight: its top (Config.NOTES_SHOWN notes end over it) and its margin.
const RECORD_TOP: int = 58
const RECORD_PAD: int = 4
## PROVISIONAL (playtest 12-11): px between the first note and what stands at the top middle over it (notes_at): the boss bar's frame,
## or the down bars' words and the respawn count.
const NOTES_UNDER: int = 3
const NOWHERE: Vector2 = Vector2(-1000.0, -1000.0)
## M6a: an effect's time-left bar (§4 faith ivory).
const EFFECT_LEFT: Color = Color8(0xef, 0xe3, 0xc6)
## M7a: the durability bar (IMPL: its place in a slot and its colours: §4 faith gold, the buff amber, the HP rust), and
## the armour slot's gap from the hotbar and the dim outline of an empty one.
const DUR_AT: Vector2i = Vector2i(2, 14)
const DUR_SIZE: Vector2i = Vector2i(14, 2)
const DUR_HIGH: Color = Color8(0xf4, 0xc9, 0x5d)
const DUR_MID: Color = Color8(0xe0, 0x86, 0x1a)
const DUR_LOW: Color = Color8(0xb8, 0x43, 0x2f)
const TEMPERED: Color = Color8(0xff, 0xf1, 0xc9)
const ARMOR_GAP: int = 6
const ARMOR_EMPTY: Color = Color(1.0, 1.0, 1.0, 0.28)
## M9a (IMPL): the skill row's gap from the hotbar, the icon's place in a slot, the resource bar's height and its gap above the
## slots (from the bar's frame to the slots), the herbalist's pips, and the colours: the cooldown veil (translucent ash black),
## the sweep line (faith gold), the locked slot's fill (ash black), the mark of the signature's cost
## and its line (faith ivory; faith gold once it can be paid) and each class meter (paladin conviction faith gold, archer focus buff amber, cleric faith ivory, miner endurance
## copper, the herbalist's herbs healing red).
const SKILL_GAP: int = 6
const SKILL_BAR_H: int = 2
const SKILL_BAR_GAP: int = 2
const SKILL_PIP: Vector2i = Vector2i(5, 2)
const SKILL_PIP_GAP: int = 1
const SKILL_VEIL: Color = Color(0.102, 0.090, 0.078, 0.72)
const SKILL_SWEEP: Color = Color8(0xf4, 0xc9, 0x5d)
const SKILL_LOCKED_FILL: Color = Color8(0x1a, 0x17, 0x14)
const SKILL_COST_MARK: Color = Color8(0xef, 0xe3, 0xc6)
## 2-3 (● R73, PROVISIONAL: not in the docs): the line of text over the skill row (UiText, centred on the row, its bottom
## SKILL_TEXT_GAP px over the resource bar's frame): a skill's name (NamesKo.skill, gold) for SKILL_NAME_MS when it starts, or why a key
## was refused (NamesKo.skill_refusal, rust) for SKILL_REFUSED_MS; it fades over its last SKILL_TEXT_FADE_MS. It replaces the refused
## slot's red frame (M9a).
const SKILL_TEXT_GAP: int = 1
const SKILL_NAME_MS: int = 1200
const SKILL_REFUSED_MS: int = 1000
const SKILL_TEXT_FADE_MS: int = 300
const SKILL_TEXT_REFUSED: Color = Color(0.9, 0.5, 0.38)
## PROVISIONAL (playtest 12-11, IMPL): px between a skill's card and the line over the skill row.
const SKILL_CARD_GAP: int = 2
## PROVISIONAL (playtest 12-11, night-12): a skill kept from use by its meter (R) or by the weapon in hand (2) shows its icon at SKILL_DIM_ALPHA
## (skill_dim); when R comes ready (the meter at its cost, no cooldown left) it has a gold frame for SKILL_READY_FLASH_MS. Any
## other whose cooldown ends has a fainter one, on the slot's own edge and half as long (docs/design/combat.md): there are five of theirs to one of R's.
const SKILL_DIM_ALPHA: float = 0.4
const SKILL_READY_FLASH_MS: int = 600
const SKILL_BACK_FLASH_MS: int = 300
static var skill_back: Color = Color(SELECT, 0.6)
## IMPL: how long the meter shows the run a blow broke (Thief), fading.
const RUN_BROKE_MS: int = 700
## PROVISIONAL (by eye): what a thief's next blade would add to the run, soon after a dash.
const NEXT_ALPHA: float = 0.45
## A thief's husk (Thief.HUSK) guards the run: a pale frame round its bar, the top of it as long as the husk has left; gold for a moment (RUN_BROKE_MS) when
## it took a blow, gone at once when it ran out. PROVISIONAL (by eye).
const HUSK_FRAME: Color = Color8(0x9f, 0xd8, 0xe0)
const RESOURCE_COLOURS: Dictionary[String, Color] = {
	"paladin": Color8(0xf4, 0xc9, 0x5d), "archer": Color8(0xe0, 0x86, 0x1a), "cleric": Color8(0xef, 0xe3, 0xc6),
	"miner": Color8(0xc0, 0x6a, 0x2e), "herbalist": Color8(0xb8, 0x2e, 0x24),
}
## The inner area a cooldown veil covers (inside the slot's two frames: 14 x 14 at (2, 2)).
const SKILL_INNER: Rect2i = Rect2i(2, 2, 14, 14)
## M10a (IMPL): the turn prompt at the top centre (PrayerMark.prompt_texture, its top PROMPT_TOP px
## from the top) and its draining window bar (PROMPT_BAR, PROMPT_BAR_GAP under the prompt; faith gold over the HUD fill).
const PROMPT_TOP: int = 32  # playtest 12-11: under the lamps grid moved down (was 26)
## PROVISIONAL (playtest 12-11 together-3): px from the window bar down to the turn's words (prayer_answer), and from the grid's frame
## down to another's turn words.
const PROMPT_WORDS_GAP: int = 3
const PROMPT_BAR: Vector2i = Vector2i(40, 2)
const PROMPT_BAR_GAP: int = 4
const PROMPT_FILL: Color = Color8(0xf4, 0xc9, 0x5d)
## M10-fix (IMPL): the lamps' grid (show_prayer_lamps): its top, a lamp's square (a 1 px frame round 5 x 5) and the gap between, in
## the altar's order (turn i = lamp i, row by row from the top left). Each square: an opaque ash-black inside with the picture of
## its Altar.Look (LAMP_*_MAP, ItemIcons colours: lit = a gold flame with an ivory heart over a copper bowl; not yet = the dark
## bowl; the ember of the lamp being answered, whose frame is faith gold; a guttering rust flame; out = a grey wisp over the dark
## bowl); the frame base brown, the answered one's gold.
const LAMPS_TOP: int = 4  # playtest 12-11 together-3: off the top edge (was 1)
const LAMP_CELL: int = 7
const LAMP_GAP: int = 1
## PROVISIONAL (playtest 12-11 together-3: the grid was lost against the roofs): an ash plate round the grid, LAMP_GAP px past its squares,
## inside a 1 px frame of dim ivory (UiText.DIM).
const LAMPS_RIM: Color = Color8(0xb8, 0xa8, 0x8f)
const LAMP_LIT_MAP: PackedStringArray = ["..g..", ".ggg.", ".gsg.", ".ggg.", ".ccc."]
const LAMP_UNLIT_MAP: PackedStringArray = [".....", ".....", ".....", ".....", ".ooo."]
const LAMP_EMBER_MAP: PackedStringArray = [".....", ".....", ".....", "..C..", ".ooo."]
const LAMP_GUTTER_MAP: PackedStringArray = [".....", ".....", "..u..", ".uCu.", ".ooo."]
const LAMP_SOOT_MAP: PackedStringArray = ["...m.", "..m..", "...m.", ".....", ".ooo."]
## 3x5 digits, rows top to bottom, "1" = lit. Plain Arrays (see items/item_icons.gd MAPS).
## M12a (IMPL layout, brief §4 demon row): the boss bar.
const BOSS_BAR: Vector2i = Vector2i(150, 4)
const BOSS_BAR_TOP: int = 16
## 2-3: the name's line over it, and the gap to what its state means.
const BOSS_NAME_TOP: int = 2
const BOSS_STATE_GAP: int = 6
const BOSS_FILL: Color = Color8(0xc8, 0x32, 0x1f)
## 2-3 (offline): the time-of-day mark right of the HP bar (TIME_MARK px square): a gold sun by day, a half sun at dusk and dawn, an ivory
## moon at night.
const TIME_MARK: int = 5
const TIME_SUN: Color = Color8(0xf4, 0xc9, 0x5d)     # §4 faith gold
const TIME_MOON: Color = Color8(0xef, 0xe3, 0xc6)    # §4 faith ivory
const BOSS_LOST: Color = Color8(0x2a, 0x08, 0x08)
const BOSS_PIP_ON: Color = Color8(0xff, 0x7a, 0x1a)
const BOSS_PIP_OFF: Color = Color8(0x5c, 0x10, 0x10)
const BOSS_EXPOSED: Color = Color8(0xdf, 0x90, 0x3f)
const BOSS_PIP: Vector2i = Vector2i(4, 4)
const BOSS_PHASES: int = 2
## 2-2: the input action of each skill slot (Skills.Slot order), for the key it shows.
const SKILL_ACTIONS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_signature"]
const HEAL_ACTION: StringName = &"drink_heal"
const HEAL_ITEM: StringName = &"potion_healing"
## IMPL: the last pixel of the count in the drink key's slot: over the key's cap (KEY_CAP_H), under the vow's cross.
const HEAL_COUNT_AT: Vector2i = Vector2i(SLOT - 3, SLOT - 6)
const CROSS_SIGNS: Dictionary[String, String] = {"십자위": "▲", "십자밑": "▼", "십자왼": "◀", "십자오": "▶"}
const DIGITS: Array[Array] = [
	["111", "101", "101", "101", "111"], ["010", "110", "010", "010", "111"], ["111", "001", "111", "100", "111"],
	["111", "001", "011", "001", "111"], ["101", "101", "111", "001", "001"], ["111", "100", "111", "001", "111"],
	["111", "100", "111", "101", "111"], ["111", "001", "010", "010", "010"], ["111", "101", "111", "101", "111"],
	["111", "101", "111", "001", "111"],
]

var inventory: Inventory
## The inventory grid above the hotbar is shown (Tab).
var open: bool = false
var canvas: Node2D
## M4a: the local player whose vitals the bars show (null: no bars).
var player: Player
var sheltered: bool = false  # show_shelter
## M6a: the crafting panel (ui/crafting_panel.gd), drawn over the rest.
var crafting: CraftingPanel
## M7a: the storage chest panel (ui/chest_panel.gd).
var chest: ChestPanel
## M8a: the shop panel (ui/shop_panel.gd).
var shop: ShopPanel
## M11b: the collection panel (ui/collection_panel.gd).
var collection: CollectionPanel
## What key 3 is (ui/choice_panel.gd), open under the collection's.
var choice: ChoicePanel
## 2-3: the card of the hovered or selected thing (over every panel), where the mouse last moved to (view px), what the panels had selected.
var card: InfoCard
## What is made, on its way from its row to its slot: over every window.
var made: MadeView
## What the card says while no panel is open (Main.read_table; null: nothing).
var board: InfoCard.Content
var worn: WornPanel
var hover_point: Vector2 = NOWHERE
var _selected_seen: Vector2i = Vector2i.ZERO
## 2-3: why the last key was refused, shown until then (msec); when each effect on the HUD was first seen (msec).
var _refused: String = ""
var _refused_until: int = 0
## What the card told of when it was said (_subject): over another thing the line would be wrong, so it goes.
var _refused_on: String = ""
var _effect_since: Dictionary[int, int] = {}
## Playtest 12-11: each effect's percent at the last look (a stronger one starts its words over).
var _effect_pct: Dictionary[int, int] = {}
## M10a: the prayer's prompt for the local player (Main sets it every tick): the direction its open turn wants (Prayer.Dir, -1 =
## none) and the window's ticks left.
var prayer_dir: int = -1
var prayer_left: int = 0
## M10b (a session client): the key it sent for its turn, shown dim where the prompt was until the host's result (-1 = none).
var prayer_sent: int = -1
## M10-fix: the nine lamps as the altar shows them (Altar.Look each; empty = no grid).
var prayer_lamps: PackedInt32Array = PackedInt32Array()
## Playtest 12-11: the class whose turn it is when it is not the local player's ("" = none; Main every tick with the grid).
var prayer_turn: String = ""
## M12a: the boss bar (show_boss): its HP ratio (< 0 = not shown), phase and exposed.
var boss_ratio: float = -1.0
var boss_phase: int = 0
var boss_exposed: bool = false
var boss_who: StringName = BossSim.LEADER
var boss_warded: bool = false
var _shown: String = ""
## Playtest 12-11 (night-12): whether each skill was ready when the skill row was last looked at (-1 = not yet), and until when it flashes (ms).
var _ready_was: Array[int] = [-1, -1, -1, -1]
var _flash_until: Array[int] = [0, 0, 0, 0]
## A thief's run as it was at the last look, the last one a blow broke and how long the bar still shows what is gone (skills_key).
var _run_breaks: int = 0
var _run_broke: int = 0
var _run_broke_until: int = 0
## How many of his husks had taken a blow then, and how long the bar shows the last.
var _husks_struck: int = 0
var _husk_struck_until: int = 0
## The words that stand in the bottom left all the while (NamesKo.TRIAL; "": none).
var trial: String = ""
## Review: whether each skill slot was dim when the row was last looked at (skills_key reads skill_dim once a look; _draw uses these).
var _skill_dims: Array[bool] = []
var _skill_waiting: int = -1  # Player.waiting_skill
## 2-1a (game-concept §14, text in UiText): what a key does here now (Main.show_prompt: [key, words]; empty = nothing), drawn
## above the hotbar; the held item's name for a moment after the selection or the held item changes; notes at the top right.
var prompt: PackedStringArray = PackedStringArray()
var _held_key: String = ""
var _held_name: String = ""
var _held_until: int = 0
## Whether the name of a torch taken in hand tells of the throw (Main).
var torch_tip: Callable = Callable()
var _paused_at: int = -1  # msec; -1 = not paused
var _note_texts: PackedStringArray = PackedStringArray()  # newest first
var _note_warns: Dictionary[String, bool] = {}  # those of them that warn()
var _note_until: PackedInt64Array = PackedInt64Array()  # msec, same order
var _counted: Dictionary[StringName, String] = {}  # what `recount` counts -> its last note's text, shown or not
var _under_way: Dictionary[StringName, bool] = {}  # of those: not all of it yet
var _note_long: Dictionary[String, int] = {}  # msec: the notes said to stay another time than Config.NOTE_MS
## R79 (_watch_armor): the pieces worn whose trait worked at the last look, whether there was one look, whether the note was given.
var _armor_worn: Array[StringName] = []
var _armor_seen: bool = false
var _armor_told: Dictionary[StringName, bool] = {}
## The one recipe kept on the screen with what it still needs (pin_row; null = none), whether its being complete was said, and what the
## last look at the bag saw (_pin_look). Saved with the character ("pinned").
var pinned: Crafting.Recipe = null
## The station it was kept at, or the last of its kind opened since, and the chests beside that one: they count wherever the player is, as they
## will when it is made there (Main looks them up; none in a session).
var pin_station: Crafting.StationAt = null
var pin_chests: Array[WorldData.Chest] = []
var _pin_told: bool = false
var _pin_seen: Vector2i = Vector2i.ZERO
## _watch_wear: the bag at the last look, and of each plain item with durability in it [how many, broken, low or broken, with an element].
var _wear_bag: Inventory = null
var _wear_seen: Dictionary[StringName, PackedInt32Array] = {}
## The plain items whose slots blink, until when (msec). PROVISIONAL (docs/design/gear.md "발굴"): three times lit, slower than three a second.
var _wear_flash: Dictionary[StringName, int] = {}
const WEAR_FLASH_MS: int = 1200
const WEAR_BLINK_MS: int = 200
## The last healing potion is gone (docs/design/combat.md "회복 물약의 키"): the drink key's slot blinks as they do, twice, once he was so long without a foe
## after him, for most who went on without one fell after that fight and not in it. No word and no sound. PROVISIONAL (ticks).
const DRY_CALM_TICKS: int = 60
const DRY_FLASH_MS: int = 4 * WEAR_BLINK_MS
var _dry: int = -1  # ticks without a foe since it went; -1: nothing to show
var _dry_until: int = 0  # msec
var _heals_were: int = 0
var _heals_bag: Inventory = null
## Playtest 12-11 (_watch_relics): the relics already said for the bag shown (by id; a new bag starts it again).
var _relic_told: Dictionary[StringName, bool] = {}
## The tier of the altar here (Main._guide_tick): a relic it is past is not told to raise it.
var altar_tier: int = 0
## And the last it may have in this world (WorldProgress.top_of): nor is a relic that raises it past that, brought from another.
var altar_top: int = Config.ALTAR_TIER_MAX
## A relic bench is there already (Main._guide_tick): how to make one is not told.
var relic_bench: bool = false
## There is an anvil somewhere, or in his bag (Main._stations_gone): what breaks can be mended without making one.
var anvil: bool = true
## Quality 12-11: the prompts whose note (NamesKo.PROMPT_NOTES) was said in this game.
var _prompt_told: Dictionary[String, bool] = {}
## 2-1a (Sfx): as the sounds last saw them: how many of each item are held, of which inventory, the armour worn, the panel open (0 none,
## 1 any, 2 the chest).
var _snd_items: Dictionary[StringName, int] = {}
## What is worn off all the gear of that bag.
var _snd_gone: int = 0
var _snd_second: StringName = &""  # what waits for the first blow to be over (_bag_sounds)
## What each of its slots holds, as a number (the item's and how many): where what came lies (_show_made).
const SLOT_KEY: int = 1 << 20
var _snd_slots: PackedInt64Array = []
var _snd_bag: Inventory = null
var _snd_worn: Array[StringName] = []
var _snd_worn_plain: Array[StringName] = []
var _snd_panel: int = 0
## That inventory has held something (a client's is empty until the host's first message: what that brings was not picked up now).
var _snd_had: bool = false


## R107: where a friend who is down lies, past the picture's edge.
var friend_marks: FriendMarks
var shrine_name: PlaceName
var shot_marks: ShotMarks
var low_hp: LowHp
var host_wait: HostWait


func _init() -> void:
	layer = 10
	name = &"Hud"
	canvas = Node2D.new()
	canvas.name = &"Canvas"
	add_child(canvas)
	canvas.draw.connect(_draw_hud)
	friend_marks = FriendMarks.new()
	add_child(friend_marks)
	shrine_name = PlaceName.new()
	add_child(shrine_name)
	move_child(shrine_name, 0)
	move_child(friend_marks, 0)  # under every word
	shot_marks = ShotMarks.new()
	add_child(shot_marks)
	move_child(shot_marks, 1)  # over a downed friend's lamp at the same place
	low_hp = LowHp.new()
	add_child(low_hp)
	move_child(low_hp, 0)  # under all of it
	crafting = CraftingPanel.new()
	add_child(crafting)
	crafting.pin_requested.connect(pin_row)
	chest = ChestPanel.new()
	chest.needs = pin_needs
	chest.vow_against = vow_against
	add_child(chest)
	shop = ShopPanel.new()
	shop.needs = pin_needs
	add_child(shop)
	collection = CollectionPanel.new()
	add_child(collection)
	worn = WornPanel.new()
	add_child(worn)
	choice = ChoicePanel.new()
	add_child(choice)
	card = InfoCard.new()
	add_child(card)
	made = MadeView.new()
	add_child(made)
	made.landed.connect(_redraw_soon)
	made.struck.connect(_strike_second)
	host_wait = HostWait.new()
	add_child(host_wait)  # over the panels too: nothing in them is answered meanwhile


func _ready() -> void:
	get_viewport().size_changed.connect(_resized)


## Shows `inv` (the local player's inventory).
func bind(inv: Inventory) -> void:
	if inventory != null and inventory.changed.is_connected(_redraw_soon):
		inventory.changed.disconnect(_redraw_soon)
		inventory.changed.disconnect(_refresh_crafting)
	inventory = inv
	if inventory != null:
		inventory.changed.connect(_redraw_soon)
		inventory.changed.connect(_refresh_crafting)
	chest.inventory = inv
	_redraw_soon()


## M6a: the open crafting panel follows the inventory (unlocks, dimmed rows).
func _refresh_crafting() -> void:
	if crafting.is_open():
		crafting.refresh()
	if chest.is_open():
		chest.queue_redraw()
	if shop.is_open():
		shop.queue_redraw()  # M8a: the money held, the sell marks


## M4a: shows `p`'s HP, stamina, down and respawn state.
func bind_player(p: Player) -> void:
	if player != null and is_instance_valid(player):
		if player.skill_started.is_connected(_on_skill_started):
			player.skill_started.disconnect(_on_skill_started)
		if player.skill_refused.is_connected(_on_skill_refused):
			player.skill_refused.disconnect(_on_skill_refused)
		if player.dash_refused.is_connected(_on_dash_refused):
			player.dash_refused.disconnect(_on_dash_refused)
	player = p
	low_hp.player = p
	_breathless_until = 0
	_skill_text = ""
	if p != null:
		p.skill_started.connect(_on_skill_started)
		p.skill_refused.connect(_on_skill_refused)
		p.dash_refused.connect(_on_dash_refused)
	_shown = ""
	_redraw_soon()


## 2-3: the line over the skill row (SKILL_NAME_MS): the skill's name when it starts.
var _skill_text: String = ""
var _skill_text_refused: bool = false
var _skill_text_until: int = 0
## show_record: its lines and until when (ms; 0: not seen yet, its time starts when the place is free).
var _record: PackedStringArray = []
var _record_until: int = 0


func _on_skill_started(_slot: int, id: StringName) -> void:
	_skill_text = NamesKo.skill(id)
	_skill_text_refused = false
	_skill_text_until = Time.get_ticks_msec() + SKILL_NAME_MS


## 2-3: why a key was refused, in place of M9a's red frame (SKILL_REFUSED_MS).
func _on_skill_refused(_slot: int, _id: StringName, why: String) -> void:
	var there: bool = player != null and is_instance_valid(player)
	if why == Potions.WHY_NOT_POTION and there and not player.inventory.slots.any(func(s: ItemStack) -> bool: return s != null and Potions.is_potion(s.id)):
		_say_refused(NamesKo.SKILL_NO_POTION)
		return
	_say_refused(NamesKo.skill_refusal(why, player.class_id() if there else ""))


func _say_refused(text: String, knock: bool = true) -> void:
	if knock:
		Sfx.refuse()
	_skill_text = text
	_skill_text_refused = true
	_skill_text_until = Time.get_ticks_msec() + SKILL_REFUSED_MS


## Space without the stamina for it: the same line, and a frame round the stamina bar as long as it. It knocks once while they stand: Space is hammered.
var _breathless_until: int = 0


func _on_dash_refused() -> void:
	_say_refused(NamesKo.DASH_REFUSED, Time.get_ticks_msec() >= _breathless_until)
	_breathless_until = _skill_text_until


## 2-3 (Main; 2-4a: in a session too): the hour's mark (DayClock.Phase; -1 = none: a client before the host's first word).
var time_phase: int = -1
## How much of the day, or of the night, is gone, in steps of SkillRow's dial (0 without it).
var time_step: int = 0

# --- playtest: guide ---------------------------------------------------------------------------------------------------------------
## PROVISIONAL (playtest 2026-12-11, not in the docs): the next step's line at the top middle (under any note that would run into it), its
## plate as see-through as a refusal's, this far past the text each side.
const NEXT_STEP_TOP: int = 4
const NEXT_STEP_PAD: int = 4
## IMPL (px): the widest that plate may be, the middle half of the view (tests/test_guide.gd).
const NEXT_STEP_W: int = 240
## PROVISIONAL (playtest night-7): the down block's top (its line, then the bars), and under a boss bar this much lower, apart from it.
const DOWN_BOSS_DROP: int = 6
## PROVISIONAL (playtest night-7): the revive bar this much further under the bleed bar, so its name beside it stands clear of the bleed bar.
const REVIVE_GAP: int = 3
## And how much further down the help line goes while that name is shown: it touched it. PROVISIONAL.
const REVIVE_UNDER: int = 2
## PROVISIONAL (playtest night-6): the bag's line this far under the respawn countdown's digits.
const DEAD_BAG_GAP: int = 6
const DEAD_ROW: int = UiText.LINE + 3
## The next step (Main, every tick): [key, words] ([] = none), and the dim row under it ("" = none).
var next_step: PackedStringArray = PackedStringArray()
var next_hint: String = ""
## What the row says by turns with that ("" = nothing): the plate keeps room for it, or it would grow and shrink at each turn.
var next_hint_other: String = ""
var _next_step_key: String = ""
## Main, while the local player is down: nobody else on its map (no one could come).
var down_alone: bool = false
## How far the rose window's light over him has come to getting him up (Main; 0: there is none).
var raising: float = 0.0
## loop 12-23: how it is asked again before the keys are built (Main.nobody_to_raise): in a session the blow comes after Main's tick (the host's
## own player inside NetSession's, a client's with a state), so the first frame drawn down had the last down's answer.
var ask_alone: Callable = Callable()
## Main (offline), from the local player's death to its respawn: a bag fell.
var dead_bag: bool = false
## loop 12-24: Main (a session): the local player's respawn is due and does not come: someone carries the altar.
var dead_waits: bool = false


## playtest start-1: the first hour's next step `words` (key `key` before it, "" = none; empty words hide it), `hint` under it (`other`: next_hint_other).
## Redraws when it, or whether it shows, changes.
func show_next_step(words: String, key: String = "", hint: String = "", other: String = "") -> void:
	next_step = PackedStringArray() if words.is_empty() else PackedStringArray([key, words])
	next_hint = "" if words.is_empty() else hint
	next_hint_other = "" if next_hint.is_empty() else other
	var k: String = "%s|%s|%s|%s" % [" ".join(next_step), next_hint, next_hint_other, next_step_shown()]
	if k != _next_step_key:
		_next_step_key = k
		_redraw_soon()


## How the vow on the tomb's root stands (Main._watch_tomb_vow; NamesKo.vow_now; "" = none, or he is not in its room), or the day's at its fight
## (Main._watch_day_vow). No boss's bar is there to stand
## under (vow_line): it has the next step's place, which waits meanwhile.
var tomb_line: String = ""


func tomb_line_shown() -> bool:
	return not tomb_line.is_empty() and _top_middle_free()


func tomb_line_at() -> Vector2i:
	return next_step_at(UiText.width(tomb_line))


func _draw_tomb_line() -> void:
	if not tomb_line_shown():
		return
	var at: Vector2i = tomb_line_at()
	canvas.draw_rect(Rect2(note_plate(at, tomb_line, true)), Color(FILL, REFUSED_PLATE))
	UiText.draw(canvas, at, tomb_line, UiText.GOLD)


## Whether the next step shows now: not over the open bag or a panel, the boss bar, the prayer's prompt or lamps, or a won fight's record (the top middle is theirs), nor
## while the local player is down or dead.
func next_step_shown() -> bool:
	return not next_step.is_empty() and tomb_line.is_empty() and _top_middle_free()


func _top_middle_free() -> bool:
	if open or crafting.is_open() or chest.is_open() or shop.is_open() or collection.is_open():
		return false
	if boss_ratio >= 0.0 or prayer_dir >= 0 or prayer_sent >= 0 or not prayer_lamps.is_empty() or not record_now().is_empty():
		return false
	return player == null or not is_instance_valid(player) or player.vitals.alive()


## The top-left of the next step's line `w` px wide: always the top middle, the notes stand under it (notes_at).
func next_step_at(w: int) -> Vector2i:
	return Vector2i((view_size().x - w) / 2, NEXT_STEP_TOP)


func next_step_rows() -> int:
	return 1 if next_hint.is_empty() else 2


## The first line clear under the next step, or under the vow on the tomb, which has its place.
func step_end() -> int:
	if tomb_line_shown():
		return NEXT_STEP_TOP + UiText.LINE + 2
	return NEXT_STEP_TOP + (next_step_rows() * (UiText.LINE + 1) + 1 if next_step_shown() else 0)


func _next_step_width() -> int:
	var key: String = "" if next_step[0].is_empty() else key_tag(next_step[0])
	return maxi(UiText.width(key) + (0 if key.is_empty() else Config.PROMPT_KEY_GAP) + UiText.width(next_step[1]), maxi(UiText.width(next_hint), UiText.width(next_hint_other)))


func _draw_next_step() -> void:
	if not next_step_shown():
		return
	var key: String = "" if next_step[0].is_empty() else key_tag(next_step[0])
	var gap: int = 0 if key.is_empty() else Config.PROMPT_KEY_GAP
	var w: int = _next_step_width()
	var at: Vector2i = next_step_at(w)
	canvas.draw_rect(Rect2(at.x - NEXT_STEP_PAD, at.y - PLATE_UP, w + 2 * NEXT_STEP_PAD, next_step_rows() * (UiText.LINE + 1)), Color(FILL, REFUSED_PLATE))
	var x: int = at.x + (w - UiText.width(key) - gap - UiText.width(next_step[1])) / 2
	UiText.draw(canvas, Vector2i(x, at.y), key, UiText.GOLD)
	UiText.draw(canvas, Vector2i(x + UiText.width(key) + gap, at.y), next_step[1])
	UiText.draw(canvas, at + Vector2i((w - UiText.width(next_hint)) / 2, UiText.LINE + 1), next_hint, UiText.DIM)


func show_time(phase: int, gone: float = 0.0) -> void:
	var step: int = roundi(gone * SkillRow.DIAL_STEPS) if SkillRow.on() else 0
	if phase != time_phase or step != time_step:
		rev += 1  # R85 (perf [8])
	time_phase = phase
	time_step = step


## The pause (alone: the world stands still) stops the texts' time too: a note is there for the rest of its time afterwards.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_paused_at = Time.get_ticks_msec()
	elif what == NOTIFICATION_UNPAUSED and _paused_at >= 0:
		later(Time.get_ticks_msec() - _paused_at)
		_paused_at = -1
		if hover_point != NOWHERE and not Pad.on:
			hover_point = canvas.get_local_mouse_position()  # it has moved over the menu, and this heard nothing of it


## The texts' time stood still for `by` ms: the pause, or the dark over a map that is not there yet (View3D).
func later(by: int) -> void:
	for i: int in _note_until.size():
		_note_until[i] += by
	_held_until += by
	_skill_text_until += by
	if _refused_until != 0:
		_refused_until += by
	for slot: int in _flash_until.size():
		_flash_until[slot] += by
	_husk_struck_until += by
	for kind: int in _effect_since:
		_effect_since[kind] += by
	for plain: StringName in _wear_flash:
		_wear_flash[plain] += by


func _process(_delta: float) -> void:
	# R85 (perf [8], 사람이 정함: HUD by revision): the keys are built only when the sim may have moved (a new physics frame: every tick runs
	# in one, NET_TICK_RATE) or the HUD itself changed (rev), not on every drawn frame; and one redraw a frame, here, for all who asked.
	var frame: int = Engine.get_physics_frames()
	if frame != _keys_frame or rev != _keys_rev:
		_keys_frame = frame
		_keys_rev = rev
		if player != null and is_instance_valid(player) and player.vitals.life == Vitals.Life.DOWN and ask_alone.is_valid():
			down_alone = ask_alone.call(player)
		_watch_first_keys()
		_keep_off_speech()
		var key: String = vitals_key() + "|" + skills_key() + "|" + prayer_key() + "|" + boss_key() + "|" + _text_key() \
			+ "|%d/%d|%s|%s|%s|%d/%d" % [time_phase, time_step, effects_key(), signs(), first_key_lines(), _blink_step(), _dry_step()]
		if key != _shown:
			_shown = key
			_dirty = true
	if _dirty:
		_dirty = false
		canvas.queue_redraw()
	_refresh_card()
	_refresh_worn()


## R85 (perf [8]): the HUD's own revision (each change made through it: a note, a prompt, the bag, a player bound), read by _process.
var rev: int = 0
var _keys_frame: int = -1
var _keys_rev: int = -1
var _dirty: bool = false


## R85 (perf [8]): asks for one redraw at this frame's _process (requests from the physics tick and the frame drew twice in a frame).
func _redraw_soon() -> void:
	rev += 1
	_dirty = true


## Another window, and so maybe other picture units (MapCam.screen): what stands open is drawn anew where the mouse now finds it.
func _resized() -> void:
	_redraw_soon()
	for panel: CanvasItem in [crafting, chest, shop, collection, choice] as Array[CanvasItem]:
		if panel != null:
			panel.queue_redraw()


## What the chest aimed at holds most of (Main._show_prompt: item -> how many; `peeking` with none: it is empty), drawn beside the prompt.
var peek: Dictionary[StringName, int] = {}
var peeking: bool = false
## IMPL (px): how many, their icons' step, and the room left before the skill row and after the prompt.
const PEEKS: int = 3
## IMPL (px): the side of the gold corner on a slot with what the kept recipe is short of (draw_needed).
const NEEDED: int = 6
## IMPL (px): the ribbon on a bag slot whose stack is to stay (draw_ribbon): a hymn book's, its end cut to two points.
const RIBBON: Array[String] = ["krrrk", "krlrk", "krlrk", "krlrk", "krrrk", "krkrk", ".k.k."]
const RIBBON_COLORS: Dictionary[String, Color] = {"k": FRAME_DARK, "r": HP_FILL, "l": Color8(0xd9, 0x6a, 0x4a)}
const PEEK_STEP: int = 18
const PEEK_GAP: int = 6


## The place of the peek beside prompt `at` (prompt_rect): `n` icons, as many as end before the skill row, or for none the words, if they do.
static func peek_rect(at: Rect2i, n: int, hotbar: int, view: Vector2i) -> Rect2i:
	var x: int = at.end.x + PEEK_GAP
	var room: int = skill_slot_origin(0, hotbar, view).x - 1 - x
	var w: int = UiText.width(NamesKo.CHEST_EMPTY) if n == 0 else clampi(room / PEEK_STEP, 0, n) * PEEK_STEP - 2
	return Rect2i(x, at.position.y - 1, w if w > 0 and w < room else 0, SLOT - 2)


func _draw_peek(at: Rect2i, view: Vector2i) -> void:
	var r: Rect2i = peek_rect(at, peek.size(), inventory.hotbar_size, view)
	if not r.has_area():
		return
	canvas.draw_rect(Rect2(r.grow_individual(1, 0, 1, 0)), Color(FILL, REFUSED_PLATE))
	if peek.is_empty():
		UiText.draw(canvas, r.position + Vector2i(0, 1), NamesKo.CHEST_EMPTY, UiText.DIM)
		return
	var o: Vector2i = r.position
	for id: StringName in peek:
		if o.x >= r.end.x:
			return
		var tex: Texture2D = ItemIcons.texture_for(id)
		if tex != null:
			canvas.draw_texture(tex, Vector2(o))
		if peek[id] > 1:
			draw_count(canvas, peek[id], o + Vector2i(SLOT - 4, SLOT - 4))
		o.x += PEEK_STEP


## 2-1a: shows what key `key` does here (`words`); with neither the prompt hides, words without a key stand alone (a crop that grows).
## `tells`: the note it brings once, where that hangs on the place and not on its words.
func show_prompt(key: String, words: String = "", tells: String = "") -> void:
	var was: PackedStringArray = prompt
	prompt = PackedStringArray() if key.is_empty() and words.is_empty() else PackedStringArray([key, words])
	if prompt != was:
		rev += 1  # R85 (perf [8])
	if tells.is_empty():
		tells = NamesKo.PROMPT_NOTES.get(words, "")
	if not key.is_empty() and not tells.is_empty() and not _prompt_told.has(tells) \
			and not (NamesKo.PROMPT_NOTES_WAIT.has(tells) and (fighting or not _kept_back.is_empty() or not quiet())):
		_prompt_told[tells] = true
		note(tells)  # quality 12-11: what the short prompt leaves out, once


## Whether that note was said in this game.
func prompt_told(text: String) -> bool:
	return _prompt_told.has(text)


## 2-1a: a note at the top right for `ms` (the newest at the top, at most Config.NOTES_SHOWN). Playtest 12-11: a note that says where
## to go next stays Config.NOTE_GOAL_MS; each stands on a dark plate (_draw_text).
func note(text: String, ms: int = Config.NOTE_MS) -> void:
	Sfx.ui(&"note")
	while _note_texts.size() >= Config.NOTES_SHOWN:
		var out: int = _note_to_drop()
		_note_texts.remove_at(out)
		_note_until.remove_at(out)
	for of: Dictionary in [_note_long, _note_warns]:
		for gone: String in of.keys():
			if not _note_texts.has(gone):
				of.erase(gone)
	if ms == Config.NOTE_MS:
		_note_long.erase(text)
	else:
		_note_long[text] = ms
	_note_texts.insert(0, text)
	_note_until.insert(0, Time.get_ticks_msec() + ms)
	_redraw_soon()  # _text_key has only how many there are


## A note of what comes at the player or his place while there is still something to do about it: in its own colours, framed (_draw_notes).
func warn(text: String, ms: int = Config.NOTE_MS) -> void:
	note(text, ms)
	_note_warns[text] = true


## Takes the note that says `text` off at once: what it told of is over.
func unsay(text: String) -> void:
	var i: int = _note_texts.find(text)
	if i >= 0:
		_note_texts.remove_at(i)
		_note_until.remove_at(i)
		_redraw_soon()


## The note that says `text` says `now` from here on, and stays as long as a new one, without another sound. False: none says it.
func reword(text: String, now: String) -> bool:
	var i: int = _note_texts.find(text)
	if i < 0:
		return false
	_note_texts[i] = now
	_note_until[i] = Time.get_ticks_msec() + Config.NOTE_MS
	_note_long.erase(text)
	_redraw_soon()
	return true


## Whether a note says `text` now.
func noting(text: String) -> bool:
	return _note_texts.has(text)


## The same, or one kept back is to.
func notes_or_will(text: String) -> bool:
	return noting(text) or _kept_back.any(func(kept: Array) -> bool: return _words_of(kept) == text)


## Whether nothing is said now and no boss is fought: no note stands, and the last fight's record has been read (record_now is empty behind a panel too, when
## it has not).
func quiet() -> bool:
	return _note_texts.is_empty() and boss_ratio < 0.0 and (_record.is_empty() or _record_until > 0 and Time.get_ticks_msec() >= _record_until)


## Notes that ask nothing of him now, the oldest first: [what gives its words (note_while), the sound heard with it (&"" = none), how long it stays].
var _kept_back: Array[Array] = []
## Whether he is in a fight, or was till just now (calm): what can wait is kept back then. A warning and what he is to do now never are.
var fighting: bool = false
var _since_fight: int = Config.NOTE_CALM_TICKS  # ticks
var _calm: int = 0  # ticks without a fight and with nothing to read


## A goal's note for when the rest has been read (quiet): what comes with a big moment and asks nothing of him. One at a time.
func note_later(text: String, heard: StringName = &"") -> void:
	note_while(func() -> String: return text, heard)


## The same of what may be over before it is said: `says` gives its words as they are now, and "" as soon as there is no more need to tell him (it is asked
## every tick till then).
func note_while(says: Callable, heard: StringName = &"", ms: int = Config.NOTE_GOAL_MS) -> void:
	_kept_back.append([says, heard, ms])


## Whether what `says` gives still waits to be said.
func keeps(says: Callable) -> bool:
	return _kept_back.any(func(kept: Array) -> bool: return kept[0] == says)


func _words_of(kept: Array) -> String:
	var says: Callable = kept[0]
	return says.call()


## Once a tick (Main._guide_tick), `foes`: a foe that is after somebody is near. What was kept back is said once that is over: one at a time, each after a pause.
func calm(foes: bool) -> void:
	_since_fight = 0 if foes or boss_ratio >= 0.0 else _since_fight + 1
	fighting = _since_fight < Config.NOTE_CALM_TICKS  # what the last blow brings (an entry is counted a tick later) is of the fight
	_calm = 0 if _since_fight == 0 or not quiet() else _calm + 1
	say_kept_back(_calm >= Config.NOTE_CALM_TICKS)


## Says the next of them, if it `may` be said now, to who is up; those there is no need of any more go either way.
func say_kept_back(may: bool = true) -> void:
	if _kept_back.is_empty() or player == null or not is_instance_valid(player) or not player.vitals.alive():
		return
	_kept_back = _kept_back.filter(func(kept: Array) -> bool: return not _words_of(kept).is_empty())
	if _kept_back.is_empty() or not may or fighting or not quiet():
		return
	var next: Array = _kept_back.pop_front()
	var heard: StringName = next[1]
	var ms: int = next[2]
	note(_words_of(next), ms)
	if not heard.is_empty():
		Sfx.ui(heard)


## Which note makes room for a new one: one that still counts (recount: the next one picked up says it again), else any; of those the one with the
## least of its own time left: a goal's note just said outlasts a short one nearly read, a short one just said outlasts a goal's read long since.
## The older of two alike.
func _note_to_drop() -> int:
	var counts: Array[String] = []
	for what: StringName in _under_way:
		counts.append(_counted[what])
	var now: int = Time.get_ticks_msec()
	var out: int = -1
	var out_counts: bool = false
	var least: float = INF
	for i: int in range(_note_texts.size() - 1, -1, -1):
		var c: bool = counts.has(_note_texts[i])
		var left: float = float(_note_until[i] - now) / _note_long.get(_note_texts[i], Config.NOTE_MS)
		if out < 0 or (c and not out_counts) or (c == out_counts and left < least):
			out = i
			out_counts = c
			least = left
	return out


## A note that counts `what`: in place of its last one while that shows, whatever it said, without another sound. `last`: a new note, heard again. It stays `ms` from now.
func recount(what: StringName, text: String, last: bool = false, ms: int = Config.NOTE_MS) -> void:
	var i: int = _note_texts.find(_counted[what]) if _counted.has(what) else -1
	_counted[what] = text
	if last:
		_under_way.erase(what)
	else:
		_under_way[what] = true
	if i >= 0 and not last:
		_note_long.erase(_note_texts[i])
		_note_texts[i] = text
		if ms != Config.NOTE_MS:
			_note_long[text] = ms
		_note_until[i] = Time.get_ticks_msec() + ms
		_redraw_soon()
		return
	if i >= 0:
		_note_texts.remove_at(i)
		_note_until.remove_at(i)
	note(text, ms)


## The record of the fight just won (NamesKo.fight_record), its lines in the top middle for Config.RECORD_MS from when they are first seen: who won it
## lying down reads it once up again.
func show_record(lines: PackedStringArray) -> void:
	_record = lines
	_record_until = 0
	_redraw_soon()


## Its lines now: none once its time is over, and none meanwhile under a panel, a boss's bar, a prayer or while the player is down (they have the place).
func record_now() -> PackedStringArray:
	if (_record_until > 0 and Time.get_ticks_msec() >= _record_until) or open or crafting.is_open() or chest.is_open() or shop.is_open() or collection.is_open() \
			or boss_ratio >= 0.0 or prayer_dir >= 0 or prayer_sent >= 0 or not prayer_lamps.is_empty() \
			or player == null or not is_instance_valid(player) or not player.vitals.alive():
		return PackedStringArray()
	return _record


## Where it stands in a view of `view` px: under four notes, over the player's head.
static func record_rect(lines: PackedStringArray, view: Vector2i) -> Rect2i:
	var w: int = 0
	for line: String in lines:
		w = maxi(w, UiText.width(line))
	return Rect2i((view.x - w) / 2 - RECORD_PAD, RECORD_TOP, w + 2 * RECORD_PAD, lines.size() * UiText.LINE + RECORD_PAD)


func _draw_record(view: Vector2i, now: int) -> void:
	var lines: PackedStringArray = record_now()
	if lines.is_empty():
		return
	var a: float = clampf(float(_record_until - now) / Config.NOTE_FADE_MS, 0.0, 1.0) if _record_until > 0 else 1.0
	var at: Rect2i = record_rect(lines, view)
	canvas.draw_rect(Rect2(at), Color(FILL, REFUSED_PLATE * a))
	for i: int in lines.size():
		UiText.draw(canvas, Vector2i(view.x / 2, at.position.y + RECORD_PAD / 2 + i * UiText.LINE), lines[i], Color(UiText.GOLD if i == 0 else UiText.INK, a), 1)


## 2-3: a key or a click did nothing: says why (NamesKo.refusal) for REFUSED_MS, one line over the hotbar, or in the card while a panel is
## open. The same words again only start the time over (a held button does not stack them). `knock`: one soft knock with it (Sfx.refuse).
func refuse(text: String, knock: bool = true) -> void:
	if knock:
		Sfx.refuse()
	_refused = text
	_refused_until = Time.get_ticks_msec() + REFUSED_MS
	_refused_on = _subject(card_now())


## 2-3: the refusal showing now ("" = none).
func refused_now() -> String:
	return _refused if Time.get_ticks_msec() < _refused_until else ""


## playtest (start-13): the refusal showing goes at once (a pick up just done: an older red line beside it read as its failure).
func clear_refusal() -> void:
	if _refused_until != 0:
		_refused_until = 0
		_redraw_soon()


## playtest (start-3): how far F held on the altar has come (0..1; 0 = no bar), Main._show_altar_ghost. The bar is drawn under the prompt.
var hold_fill: float = 0.0


func set_hold(fill: float) -> void:
	var f: float = clampf(fill, 0.0, 1.0)
	if f != hold_fill:
		hold_fill = f
		_redraw_soon()  # _text_key does not know it


## R79, R116: an armour with a trait of its own (steady, a light dash, a hat's hold) was put on: says once what it does (offline and in a session: it watches the inventory; not
## for one already worn at the first look). While it does it: a broken one says nothing till it is mended (Gear.has_trait).
func _watch_armor() -> void:
	var now: Array[StringName] = []
	for on: ItemStack in Gear.wearing(inventory):
		var id: StringName = Element.plain(on.id)  # R89: with an element or not
		if not Gear.has_trait(on):
			continue
		now.append(id)
		if not _armor_seen or _armor_worn.has(id) or _armor_told.has(id):
			continue
		_armor_told[id] = true
		if Gear.part_of(id) == Gear.PART_HAT:
			note(NamesKo.hat_note(id))
		if Gear.steady_piece(on):
			note(NamesKo.item(id) + (NamesKo.FIRE_COAT_DOES if Gear.fire_piece(on) else NamesKo.STEADY_DOES))
		if Gear.dash_cost(on) < Config.DASH_STAMINA:
			note(NamesKo.dash_armor_note(id))
	_armor_seen = true
	_armor_worn = now


## Whether the next look (_watch_armor) says what armour `id`, put on since the last, does: that he has it on needs no word of its own then (Main._take_up).
func tells_of(id: StringName) -> bool:
	return Gear.is_armor(id) and Gear.has_trait(ItemStack.new(id, 1, 0)) and not _armor_worn.has(Element.plain(id)) and not _armor_told.has(Element.plain(id))


## Piece `id` broke: what he has to go on with (Gear.spare), else where to mend it.
func _broke_word(id: StringName, lost_element: bool) -> String:
	var spare: ItemStack = Gear.spare(inventory, id, player.class_id() if player != null else "", held_vow)
	if spare == null:
		return NamesKo.gear_broke(id, lost_element, anvil)
	var slot: int = inventory.slots.find(spare)
	return NamesKo.gear_broke(id, lost_element, anvil, spare.id, slot if slot < inventory.hotbar_size else -1)


## A piece of gear came down to its last quarter (the bar's rust) or broke since the last look: its sound, its slot blinks, a short note (in a
## fight nobody reads), and for the break a spark (Feel.gear_broke). By the bag alone, offline and in a session: more of an item low or broken
## while there are as many of it (one taken out of a chest worn is no news). Not at the first look at a bag.
func _watch_wear() -> void:
	var now: Dictionary[StringName, PackedInt32Array] = {}
	for s: ItemStack in Gear.all_of(inventory):
		if s == null or s.max_durability() <= 0:
			continue
		var plain: StringName = Element.plain(s.id)
		var n: PackedInt32Array = now.get(plain, PackedInt32Array([0, 0, 0, 0]))
		n[0] += 1
		n[1] += int(s.broken())
		n[2] += int(low(s))
		n[3] += int(not Element.of(s.id).is_empty())
		now[plain] = n
	if _wear_bag == inventory and not wear_quiet:
		var broke: int = 0
		var low: int = 0
		var lost: bool = false  # an element with it
		var last: StringName = &""
		for plain: StringName in now:
			var n: PackedInt32Array = now[plain]
			var was: PackedInt32Array = _wear_seen.get(plain, PackedInt32Array([0, 0, 0, 0]))
			if n[0] != was[0] or (n[1] <= was[1] and n[2] <= was[2]):
				continue
			_wear_flash[plain] = Time.get_ticks_msec() + WEAR_FLASH_MS
			var broken_now: int = maxi(n[1] - was[1], 0)
			broke += broken_now
			low += maxi(n[2] - was[2] - broken_now, 0)
			lost = lost or (broken_now > 0 and n[3] < was[3])
			last = plain
		if broke + low > 0:  # several at once (a death): one line, one sound, one shake
			note(NamesKo.gear_worn(broke, low, lost, anvil) if broke + low > 1 else _broke_word(last, lost) if broke > 0 else NamesKo.gear_low(last))
			Sfx.ui(&"gear_break" if broke > 0 else &"gear_low")
			if broke > 0:
				Feel.gear_broke(player)
	else:
		_wear_flash.clear()
	_wear_bag = inventory
	_wear_seen = now


## A whole set is changed at a chest (Main.chest_suit): how worn the bag's gear is after it is no news. In a session while the host is asked, too.
var wear_quiet: bool = false


func quiet_wear(asked: bool = false) -> void:
	wear_quiet = asked
	_wear_bag = null


## Whether `s` is at its last quarter or broken (draw_durability's rust).
static func low(s: ItemStack) -> bool:
	return s != null and s.max_durability() > 0 and s.durability * 4 <= s.max_durability()


## Whether a player of `class_id` may keep `r` on the screen: a thing it can make or an altar's raise, not a repair, an enchant or a call.
static func can_pin(r: Crafting.Recipe, class_id: String) -> bool:
	return Crafting.pinnable(r, class_id)


## Row `i` of the open crafting panel is kept on the screen, or no more if it was; one at a time.
func pin_row(i: int) -> void:
	if not crafting.is_open() or i < 0 or i >= crafting.recipes.size():
		return
	var r: Crafting.Recipe = crafting.recipes[i]
	if not can_pin(r, crafting.class_id):
		Sfx.refuse()
		return
	_pin(null if r == pinned else r)
	Sfx.ui(&"select")


## format-29: the recipe a character's file kept (CharacterSave.Sheet.pinned; null: none) is on the screen again, as pin_row leaves it. No
## panel is open: its station and the chests near it are found when one is (Main.open_crafting).
func pin_saved(r: Crafting.Recipe) -> void:
	_pin(r)


## Item `id` is to stay in the bag when the chest's key puts its like away or the merchant's sells it, or no longer (Main.chest_stay, shop_stay).
func toggle_stay(id: StringName) -> void:
	chest.toggle_stay(id)
	shop.queue_redraw()
	Sfx.ui(&"select")
	_redraw_soon()


func _pin(r: Crafting.Recipe) -> void:
	pinned = r
	crafting.pinned = r
	pin_station = crafting.station if r != null else null
	pin_chests = Crafting.stores(r, crafting.chests)
	_pin_told = r != null and _pin_full()  # complete already: nothing to wait for
	_pin_seen = _pin_look()
	crafting.queue_redraw()
	chest.queue_redraw()
	shop.queue_redraw()
	_redraw_soon()


## How many of what the kept recipe makes are held or worn (x), and of all it takes (y).
func _pin_look() -> Vector2i:
	if pinned == null or inventory == null:
		return Vector2i.ZERO
	var out: Vector2i = Vector2i.ZERO
	if not pinned.is_upgrade():
		out.x = inventory.count_of(pinned.output)
		for part: int in Gear.PARTS.size():  # format-29: worn on any part
			out.x += int(inventory.piece(part) != null and inventory.piece(part).id == pinned.output)
	for i: Crafting.Ingredient in pinned.inputs:
		out.y += Crafting.have_input(inventory, i, pin_chests)
		var by: Crafting.Recipe = Crafting.made_here(pinned, i, pin_chests)
		if by != null:  # and of what it is made of in the same go: the ore alone goes then
			out.y += Crafting.have_input(inventory, by.inputs[0], pin_chests)
	return out


## What the kept recipe is still short of (none kept: nothing), by the count its line shows, then the ore of its bars: what a chest or the merchant has of it is marked
## (draw_needed) and is first in the look at a shut chest (Main.peek_for). Nothing in chest `at` beside its station: that line has counted it.
func pin_needs(at: WorldData.Chest = null) -> Array[Crafting.Ingredient]:
	if at != null and pin_chests.has(at):
		return []
	var short: Array[Crafting.Ingredient] = Crafting.held_up_by(pinned, inventory, pin_chests)
	return short + Crafting.ores_of(short, inventory, pin_chests)


## A gold corner, top right, on the slot at `o` of `ci`: clear of the arrow of better gear (on the left edge) and of a count (bottom right).
static func draw_needed(ci: CanvasItem, o: Vector2i) -> void:
	for y: int in NEEDED:
		var from: int = SLOT - 2 - NEEDED + y
		ci.draw_rect(Rect2(Vector2(o + Vector2i(from, 2 + y)), Vector2.ONE), FRAME_DARK)
		if y < NEEDED - 1:
			ci.draw_rect(Rect2(Vector2(o + Vector2i(from + 1, 2 + y)), Vector2(NEEDED - 1 - y, 1)), SELECT)


## The red ribbon on the bag's slot at `o` of `ci`, whose stack is to stay (ChestPanel.ribboned): top right, over the frame, clear of a fine
## one's mark (top left) and a count (bottom right). The gold corner there is the chest's and the merchant's slots', never the bag's.
static func draw_ribbon(ci: CanvasItem, o: Vector2i) -> void:
	for y: int in RIBBON.size():
		var row: String = RIBBON[y]
		for x: int in row.length():
			if RIBBON_COLORS.has(row[x]):
				ci.draw_rect(Rect2(Vector2(o + Vector2i(SLOT - 1 - row.length() + x, y)), Vector2.ONE), RIBBON_COLORS[row[x]])


## PROVISIONAL (px): the cross on a thing that breaks his vow, in the corner and over the frame as the ribbon is, for the shoulder of an armour is under it.
const BREAKS: Array[String] = ["krk.krk", "krrkrrk", ".krrrk.", ".krrrk.", "krrkrrk", "krk.krk"]
const BREAKS_COLORS: Dictionary[String, Color] = {"k": FRAME_DARK, "r": Color8(0xf0, 0x6a, 0x4c)}


## The cross on the slot at `o` of `ci` whose stack breaks his vow (vow_mark): no ribbon is ever on gear or a bottle (Storage.stowable).
static func draw_breaks(ci: CanvasItem, o: Vector2i) -> void:
	for y: int in BREAKS.size():
		var row: String = BREAKS[y]
		for x: int in row.length():
			if BREAKS_COLORS.has(row[x]):
				ci.draw_rect(Rect2(Vector2(o + Vector2i(SLOT - row.length() + x, y)), Vector2.ONE), BREAKS_COLORS[row[x]])


func _pin_full() -> bool:
	return pinned != null and inventory != null and Crafting.enough(pinned, inventory, pin_chests)


## The kept recipe goes once it is made: more of its item and less of what it takes at one look, whatever is open by then (a session's answer
## may come after the panel closed); an altar's once it is up. Its last material is told, again if some was used elsewhere since.
func _watch_pin() -> void:
	if pinned == null:
		return
	var seen: Vector2i = _pin_look()
	if (seen.x > _pin_seen.x and seen.y < _pin_seen.y) or (pinned.is_upgrade() and altar_tier > pinned.from_tier()):
		_pin(null)
		return
	_pin_seen = seen
	if not _pin_full():
		_pin_told = false
	elif not _pin_told:
		_pin_told = true
		note(NamesKo.pin_ready(pinned), Config.NOTE_GOAL_MS)


## The kept recipe's line: its name (gold) and the rest. Empty: none, or nothing of the top middle shows now (next_step_shown's rule).
func pin_line() -> PackedStringArray:
	if pinned == null or inventory == null or not _top_middle_free():
		return PackedStringArray()
	return PackedStringArray([NamesKo.recipe_label(pinned) + ":",
		NamesKo.pin_short(pinned, inventory, pin_chests) if not _pin_full() else NamesKo.pin_where(pinned)])


## The top-left of the kept recipe's line `w` px wide: the top middle, under the next step.
func pin_at(w: int) -> Vector2i:
	return Vector2i((view_size().x - w) / 2, step_end())


func _draw_pin() -> void:
	var line: PackedStringArray = pin_line()
	if line.is_empty():
		return
	var name_w: int = UiText.width(line[0]) + Config.PROMPT_KEY_GAP
	var w: int = name_w + UiText.width(line[1])
	var at: Vector2i = pin_at(w)
	canvas.draw_rect(Rect2(at.x - NEXT_STEP_PAD, at.y - PLATE_UP, w + 2 * NEXT_STEP_PAD, UiText.LINE + 1), Color(FILL, REFUSED_PLATE))
	UiText.draw(canvas, at, line[0], UiText.GOLD)
	UiText.draw(canvas, at + Vector2i(name_w, 0), line[1])


## Whether the slot of `s` is lit now by the blink of its wear (_watch_wear).
func _blinks(s: ItemStack) -> bool:
	return low(s) and _wear_flash.has(Element.plain(s.id)) and _blink_step(Element.plain(s.id)) % 2 == 1


## Which step the blink of plain item `id` is at (every one's: the sum, for the redraw's key): down from an odd one, lit, to 0, over.
func _blink_step(id: StringName = &"") -> int:
	var now: int = Time.get_ticks_msec()
	var sum: int = 0
	for plain: StringName in _wear_flash:
		if id.is_empty() or plain == id:
			var left: int = _wear_flash[plain] - now
			sum += (left - 1) / WEAR_BLINK_MS if left > 0 else 0
	return sum


## Once a tick after calm (Main._guide_tick), `out`: he is where he may want one, in a dungeon or in the night.
func watch_dry(out: bool) -> void:
	if not heal_shown():
		return
	var n: int = Potions.heal_count(inventory)
	if _heals_bag != inventory or n > 0:
		_dry = -1
	elif _heals_were > 0:
		_dry = 0
	elif _dry >= 0:
		_dry = _dry + 1 if _since_fight > 0 and player.vitals.alive() else 0
		if out and _dry >= DRY_CALM_TICKS:
			_dry = -1
			_dry_until = Time.get_ticks_msec() + DRY_FLASH_MS
	_heals_bag = inventory
	_heals_were = n


## Which step that blink is at, as _blink_step has it.
func _dry_step() -> int:
	return maxi(_dry_until - Time.get_ticks_msec() - 1, 0) / WEAR_BLINK_MS


## Playtest 12-11 (dungeon1-2, dungeon2-3): a relic came into the bag (a boss's kill gives it straight there): says what it is for, the
## goal's time (offline and in a session: it watches the inventory). `before` and `now` = the bag's counts by id at the last look and now
## (_sounds reads the bag once a look for both, and calls this neither on the first look at a bag nor while it has held nothing yet: a
## client's is empty until the host's first message, and a relic kept in the character is not new). Review: once per relic for the bag
## shown, so one put in a chest and taken back, or picked up from the death bag, is not news again.
func _watch_relics(before: Dictionary[StringName, int], now: Dictionary[StringName, int]) -> void:
	for id: StringName in NamesKo.RELIC_GOT:
		if now.get(id, 0) > before.get(id, 0) and not _relic_told.has(id):
			var which: int = WorldProgress.RELICS.find(id)
			if which >= 0 and (altar_tier > WorldProgress.RELIC_FROM[which] or WorldProgress.RELIC_FROM[which] >= altar_top):  # a spare one, the raise is done
				continue
			_relic_told[id] = true
			if NamesKo.RELIC_BENCH_HOW.has(id) and not relic_bench:
				note(NamesKo.RELIC_BENCH_HOW[id], Config.NOTE_GOAL_MS)  # playtest2 dungeon2-q6: under the goal (the newest first)
			note(NamesKo.RELIC_GOT[id], Config.NOTE_GOAL_MS)


## 2-1a: what the text shows now (redrawn when it changes). Also starts the held item's name when the held stack changes.
func _text_key() -> String:
	var now: int = Time.get_ticks_msec()
	for i: int in range(_note_until.size() - 1, -1, -1):  # notes of several lengths: a newer one may go first
		if _note_until[i] <= now:
			_note_texts.remove_at(i)
			_note_until.remove_at(i)
	var held: String = ""
	if inventory != null:
		_watch_armor()
		_watch_wear()
		_watch_pin()
		var s: ItemStack = inventory.stack_at(inventory.selected)
		held = "%d:%s:%d" % [inventory.selected, s.id if s != null else &"", s.grade if s != null else 0]
		if held != _held_key:
			if not _held_key.is_empty():  # not on the first look: the name shows on a change
				_held_name = _name_held(s)
				_held_until = now + Config.HELD_NAME_MS
				if s != null and s.id == TorchThrow.TORCH and torch_tip.is_valid() and torch_tip.call():
					_held_name = NamesKo.torch_tip(_held_name)
					_held_until = now + TorchThrow.TIP_MS
			_held_key = held
	_sounds()
	var anim: bool = now < _held_until
	for until: int in _note_until:
		if until - now < Config.NOTE_FADE_MS:
			anim = true
	var skill_line: String = _skill_text if now < _skill_text_until else ""
	if not skill_line.is_empty() and _skill_text_until - now < SKILL_TEXT_FADE_MS:
		anim = true
	var refused: String = refused_now()
	if not refused.is_empty() and _refused_until - now < Config.NOTE_FADE_MS:
		anim = true
	var record: int = record_now().size()
	if record > 0 and _record_until == 0:
		_record_until = now + Config.RECORD_MS
	if record > 0 and _record_until - now < Config.NOTE_FADE_MS:
		anim = true
	return " ".join(pin_line()) + (str(peek) if peeking else "") + "%s|%d|%d|%s|%s|%s|%s|%d" % [" ".join(prompt), record, _note_texts.size(), _held_name, skill_line, refused, notes_at(),
		now / 50 if anim else 0]


## 2-3: a panel stands in the top right corner, over the notes' place.
func _panel_top_right() -> bool:
	return crafting.is_open() or collection.is_open()


## The panel that stands there and its card (no area: none is open): what is said in the world keeps to the left of it (SpeechBubble._fold).
func beside() -> Rect2i:
	if not _panel_top_right():
		return Rect2i()
	var panel: Rect2i = CollectionPanel.panel_rect_for(view_size()) if collection.is_open() else crafting.panel_rect()
	return panel.merge(card.rect) if card.visible else panel


## What a character made just now is told of the keys (Main._write_new; null: nothing, or he has done it all).
var first_keys: FirstKeys = null


## Its lines as they show now: where the effects and the signs would stand, so only while there are none; none beside a panel or a boss's bar.
func first_key_lines() -> Array[Array]:
	if first_keys == null or not _top_middle_free() or not signs().is_empty() or not effect_kinds(player).is_empty():
		return []
	return first_keys.lines()


## How the hotbar is turned, for the same (null: nothing, or he has turned it).
var turn_hint: TurnHint = null:
	set(value):
		turn_hint = value
		_redraw_soon()


## The hotbar was turned by its keys (Main.select_hotbar). Counted while this is told: a list scrolled in a shop turns it too, unseen.
func turned() -> void:
	if turn_hint == null or not turn_hint_rect().has_area():
		return
	turn_hint.turned()
	if turn_hint.over():
		turn_hint = null


## Where that stands: left of the hotbar, and of the armour slot while it shows; in the turned look the mouse stays (without it every judge asked how the
## eight are picked). No area: not now (one thing or none to pick, the bag open,
## a window that reaches down there, down).
func turn_hint_rect() -> Rect2i:
	if (turn_hint == null and (Pad.on or not SkillRow.on())) or inventory == null or open or _panel_top_right() or player == null or not is_instance_valid(player) or player.vitals.life != Vitals.Life.ALIVE \
			or range(inventory.hotbar_size).filter(func(i: int) -> bool: return inventory.stack_at(i) != null).size() < 2:
		return Rect2i()
	var beside: Vector2i = armor_slot_origin(inventory.hotbar_size, view_size()) if Gear.frailest(inventory) != null else slot_origin(0, inventory.hotbar_size, view_size())
	var its: Vector2i = TurnHint.size()
	return Rect2i(beside - Vector2i(its.x + TURN_HINT_GAP, (its.y - SLOT) / 2), its)


const TURN_HINT_GAP: int = 4


func _draw_turn_hint() -> void:
	var r: Rect2i = turn_hint_rect()
	if not r.has_area():
		return
	var drawn: Array[String] = TurnHint.picture()
	for y: int in drawn.size():
		for i: int in drawn[y].length():
			var ch: String = drawn[y][i]
			if TurnHint.COLOURS.has(ch):
				canvas.draw_rect(Rect2(Vector2(r.position + Vector2i(i, y)), Vector2.ONE), TurnHint.COLOURS[ch])
	if not drawn.is_empty():
		return
	var x: int = r.position.x + 1
	for key: String in TurnHint.keys():
		var plate: Rect2i = Rect2i(x, r.position.y + 1, UiText.width(key) + 2, r.size.y - 2)
		_draw_key_plate(plate, key)
		x = plate.end.x + TurnHint.KEY_GAP


func _watch_first_keys() -> void:
	if first_keys == null or player == null or not is_instance_valid(player):
		return
	first_keys.look(player, Time.get_ticks_msec())
	if first_keys.over():
		first_keys = null


func _draw_first_keys() -> void:
	var its: Array[Array] = first_key_lines()
	for i: int in its.size():
		var name_of: String = its[i][0]
		var words: String = its[i][1]
		var key: String = key_tag(name_of)
		var at: Vector2i = effect_icon_at(i) + Vector2i(NOTE_PAD - 1, 1)
		var w: int = UiText.width(key) + Config.PROMPT_KEY_GAP + UiText.width(words)
		canvas.draw_rect(Rect2(at.x - NOTE_PAD, at.y - PLATE_UP, w + 2 * NOTE_PAD, UiText.LINE + 1), Color(FILL, REFUSED_PLATE))
		UiText.draw(canvas, at, key, UiText.GOLD)
		UiText.draw(canvas, at + Vector2i(UiText.width(key) + Config.PROMPT_KEY_GAP, 0), words, UiText.GOLD if its[i][2] else UiText.INK)


## The player rests in a shelter (Main._look_for_shelter): a gold word under the effects.
func show_shelter(on: bool) -> void:
	sheltered = on


## The lines under the effects, each with its colour: the shelter he rests in, and how long a soup still works (dim while it rests: Meal).
func signs() -> Array[Array]:
	var out: Array[Array] = []
	if sheltered:
		out.append([NamesKo.SHELTER, UiText.GOLD])
	if player != null and is_instance_valid(player) and player.meal.soup > 0:
		out.append([NamesKo.fed(player.meal.soup), UiText.DIM if player.meal.wait > 0 else UiText.INK])
	return out


## Where line `i` of signs() stands while `effects` effects are shown.
func sign_at(i: int, effects: int) -> Vector2i:
	if effects + i < SIGN_ROWS:
		return effect_icon_at(effects + i) + Vector2i(0, (EffectMarks.FABLE_SIZE - 9) / 2)
	var at: Vector2i = Vector2i(bars_end() - 2 + SIGN_GAP, BAR_AT.y - 2)
	var its: Array[Array] = signs()
	for k: int in range(maxi(SIGN_ROWS - effects, 0), i):
		var text: String = its[k][0]
		at.x += UiText.width(text) + SIGN_GAP
	return at


## Where the first note stands: its top right at the view's right edge, under the lines of the top middle (the next step, the kept recipe), so that
## those never move for it; beside a panel there its top left, under the effects, or under the panel's card when one of the notes would run into that (not under a hovered stack's: that stands low at the left, the notes over it).
func notes_at() -> Vector2i:
	if not _panel_top_right():
		# Playtest 12-11: in a boss fight they stand under its name and bar (a pillar's or the saint's pool's note would cover them), and
		# while the local player is down or dead under the bars and the count at the top middle.
		var y: int = BOSS_BAR_TOP + BOSS_BAR.y + 1 + NOTES_UNDER + (UiText.LINE + 1 if not vow_line.is_empty() else 0) if boss_fill(boss_ratio) >= 0 \
			else step_end() + (UiText.LINE + 2 if not pin_line().is_empty() else 0)
		if player != null and is_instance_valid(player) and player.vitals.life != Vitals.Life.ALIVE:
			y = maxi(y, centre_stack_end(boss_ratio >= 0.0, dead_lines().size()) + NOTES_UNDER)
		if not prayer_lamps.is_empty():  # under the nine lamps, the turn's arrow and its words, whether it is his turn or not
			y = maxi(y, prompt_words_at(view_size()).y + UiText.LINE + NOTES_UNDER + PLATE_UP)
		return Vector2i(view_size().x - 4, y)
	var at: Vector2i = Vector2i(4, effect_icon_at(mini(_effect_since.size() + signs().size(), maxi(_effect_since.size(), SIGN_ROWS))).y)
	var rows: PackedStringArray = note_rows()[0]
	for text: String in rows:
		if card.visible and card.rect.position.x > at.x and at.x + UiText.width(text) + NOTE_PAD >= card.rect.position.x:
			at.y = maxi(at.y, card.rect.end.y + 2)
	at.y = maxi(at.y, _under_speech)
	return at


## Beside a panel: the row the notes went down to, clear of what somebody says in the world under them (0: their own place). They stay there till they are
## gone or the panel is closed: a note half read does not jump back up as the bubble goes.
var _under_speech: int = 0
var _speech_seen: Vector3i = Vector3i.ZERO  # for which bubble, line of it and how many notes that was settled


## Settled once for each line said and each note that comes, not as the bubble slides. With no room under it before the prompt's line they stay where they are.
func _keep_off_speech() -> void:
	if not _panel_top_right() or _note_texts.is_empty():
		_under_speech = 0
		_speech_seen = Vector3i.ZERO
		return
	var says: SpeechBubble = SpeechBubble.speaking(player.get_parent()) if player != null and is_instance_valid(player) else null
	if says == null:
		return
	var seen: Vector3i = Vector3i(says.get_instance_id() & 0x7FFFFFFF, says.serial, _note_texts.size())
	if seen == _speech_seen:
		return
	_speech_seen = seen
	var rows: PackedStringArray = note_rows()[0]
	var y: int = clear_of(notes_at(), rows, says.on_screen())
	if y + rows.size() * (UiText.LINE + 1) <= prompt_rect("", "", 1, view_size()).position.y:
		_under_speech = y


## What stands in the two top corners (HUD px): the bars with the hour, under them the effects, the signs and the first keys, and the notes, but for those beside
## a panel, which keep off what is said themselves (_keep_off_speech). What is said in the world leaves it clear (SpeechBubble).
func top_corners() -> Array[Rect2i]:
	var out: Array[Rect2i] = [Rect2i(0, 0, bars_end(), effect_icon_at(0).y)]
	if player == null or not is_instance_valid(player):
		return out
	var kinds: Array[int] = effect_kinds(player)
	for i: int in kinds.size():
		out.append(effect_plate(i, effect_words(player, kinds[i])))
	var its: Array[Array] = signs()
	for i: int in its.size():
		var text: String = its[i][0]
		out.append(note_plate(sign_at(i, kinds.size()), text, true))
	var keys: Array[Array] = first_key_lines()
	for i: int in keys.size():
		var words: String = key_tag(str(keys[i][0])) + str(keys[i][1])
		out.append(Rect2i(effect_icon_at(i), Vector2i(UiText.width(words) + Config.PROMPT_KEY_GAP + 2 * NOTE_PAD, EFFECT_ROW)))
	if not _panel_top_right():
		var rows: PackedStringArray = note_rows()[0]
		var at: Vector2i = notes_at()
		for i: int in rows.size():
			out.append(note_plate(at + Vector2i(0, i * (UiText.LINE + 1)), rows[i], false))
	return out


## The row under `speech` for notes of `rows` that begin at `at` (their left end), `at`'s own where none of them lies on it.
static func clear_of(at: Vector2i, rows: PackedStringArray, speech: Rect2i) -> int:
	for i: int in rows.size():
		if note_plate(at + Vector2i(0, i * (UiText.LINE + 1)), rows[i], true).intersects(speech):
			return maxi(at.y, speech.end.y + PLATE_UP + 1)
	return at.y


## The notes' lines as they are drawn and which note each is of. A long one goes on in the next row: beside a panel in the top right corner before
## the panel (its last words, what to do, were behind it), else before the bars at the top left (it lay over the HP).
func note_rows() -> Array:
	var rows: PackedStringArray = []
	var of: PackedInt32Array = []
	var room: int = note_room(view_size())
	if _panel_top_right():
		var panel: Rect2i = CollectionPanel.panel_rect_for(view_size()) if collection.is_open() else crafting.panel_rect()
		room = maxi(panel.position.x - 4 - 2 * NOTE_PAD, 60)
	for i: int in _note_texts.size():
		for line: String in UiText.wrap(_note_texts[i], room):
			rows.append(line)
			of.append(i)
	return [rows, of]


## Playtest 12-11: the bottom of what the top middle shows for a downed player (the down block: its line, bars and help line; `boss`: lower,
## under a boss bar) or a dead one (its count, and `lines` under it: dead_lines). The notes stand under it, so the block keeps the top.
static func centre_stack_end(boss: bool = false, lines: int = 0) -> int:
	var down: int = DOWN_TOP + (DOWN_BOSS_DROP if boss else 0) + down_block_tall()
	return maxi(down, COUNT_TOP + 5 * COUNT_SCALE + (DEAD_BAG_GAP + UiText.LINE + (lines - 1) * DEAD_ROW if lines > 0 else 0))


## Playtest night-7: the down block's height at most (its line, the bleed, revive and give-up bars, the help line).
static func down_block_tall() -> int:
	return 2 * UiText.LINE + 2 + 3 * (DOWN_BAR.y + 3) + REVIVE_GAP + 4


## The px a note's row may be wide with no panel open (note_rows).
static func note_room(view: Vector2i) -> int:
	return view.x - 4 - NOTE_PAD - bars_end()


## Playtest 12-11: the dark plate behind a note whose line starts at `at` (its top; the right end, or with `left` the left end).
static func note_plate(at: Vector2i, text: String, left: bool) -> Rect2i:
	var w: int = UiText.width(text)
	var x: int = at.x - NOTE_PAD if left else at.x - w - NOTE_PAD
	return Rect2i(x, at.y - PLATE_UP, w + 2 * NOTE_PAD, UiText.LINE + 1)


## The same for a line whose top middle is `at`.
static func mid_plate(at: Vector2i, text: String) -> Rect2i:
	return note_plate(at - Vector2i(UiText.width(text) / 2, 0), text, true)


## R92: the bag's next change is a villager's payment (Main.talk_to): it sounds like coins, as at the merchant.
var bag_paid: bool = false


## 2-1a (Sfx): a panel opening or closing (2-3: the chest's lid is its own); what the bag's change sounds like where it changed (Sfx.bag_event:
## a pick up, a craft at its station, into or out of the chest, coins at the merchant); 2-3: armour put on or taken off. Playtest 12-11: the
## same counts tell _watch_relics a relic came (one walk over the bag a look).
func _sounds() -> void:
	var panel: int = 2 if chest.is_open() else int(open or crafting.is_open() or shop.is_open() or collection.is_open())
	if panel != _snd_panel:
		if panel == 2 or _snd_panel == 2:
			Sfx.ui(&"chest_open" if panel == 2 else &"chest_close")
		else:
			Sfx.ui(&"open" if panel == 1 else &"close")
		_snd_panel = panel
	if inventory == null:
		return
	if not crafting.is_open() and made.is_processing():
		made.clear()
	var items: Dictionary[StringName, int] = {}
	var slots: PackedInt64Array = []
	for i: int in inventory.size():
		var s: ItemStack = inventory.stack_at(i)
		slots.append(hash(s.id) * SLOT_KEY + s.count if s != null else 0)
		if s != null:
			items[s.id] = items.get(s.id, 0) + s.count
	var on: Array[StringName] = []
	var on_plain: Array[StringName] = []
	for s: ItemStack in Gear.wearing(inventory):
		on.append(s.id)
		on_plain.append(Element.plain(s.id))
	var gone: int = 0
	for s: ItemStack in Gear.all_of(inventory):
		gone += s.max_durability() - s.durability if s != null and s.worn() else 0
	if _snd_bag != inventory:
		_snd_had = false
		_relic_told.clear()
	elif _snd_had:
		_watch_relics(_snd_items, items)
		_forged_on = forged_on(_snd_worn, on, _snd_items, items) if crafting.is_open() else &""
		# R89: only its element came or went (the circle, the break): nothing was put on.
		if _forged_on.is_empty() and on != _snd_worn and (on_plain != _snd_worn_plain or Sfx.gained(_snd_items, items)):
			_dressed(on)
		elif items != _snd_items or not _forged_on.is_empty():
			var place: StringName = Sfx.AT_SHOP if shop.is_open() or bag_paid else (Sfx.AT_CHEST if chest.is_open() else &"")
			_bag_sounds(Sfx.bag_event(_snd_items, items, crafting.station.kind if crafting.is_open() else place))
			if crafting.is_open():
				_show_made(items, slots, on)
		elif gone < _snd_gone and crafting.is_open():  # mended out of a chest alone: nothing left the bag
			_bag_sounds(Sfx.bag_event(_snd_items, items, crafting.station.kind))
	bag_paid = false
	_snd_bag = inventory
	_snd_had = _snd_had or not items.is_empty() or not on.is_empty()
	_snd_worn = on
	_snd_worn_plain = on_plain
	_snd_items = items
	_snd_slots = slots
	_snd_gone = gone


## The piece of what he wears (`was`, now `on`) that was forged anew where it is (Crafting.Recipe.forges; &"": none): what it is made of went from there, and not
## into the bag, as when he puts one on in its place.
static func forged_on(was: Array[StringName], on: Array[StringName], had: Dictionary[StringName, int], has: Dictionary[StringName, int]) -> StringName:
	for id: StringName in on:
		for of: StringName in was if Gear.is_third(id) and not was.has(id) else ([] as Array[StringName]):
			if not on.has(of) and not Gear.is_third(of) and Gear.part_of(of) == Gear.part_of(id) and has.get(of, 0) <= had.get(of, 0) and has.get(id, 0) >= had.get(id, 0):
				return id
	return &""


var _forged_on: StringName = &""


## What he wears is `on` now, and was _snd_worn: the piece that came, or, where none did, the one that went, is heard as what it is made of.
func _dressed(on: Array[StringName]) -> void:
	var came: Array[StringName] = on.filter(func(id: StringName) -> bool: return not _snd_worn.has(id))
	var went: Array[StringName] = _snd_worn.filter(func(id: StringName) -> bool: return not on.has(id))
	if not came.is_empty() or not went.is_empty():
		Feel.dressed(player, (came if not came.is_empty() else went)[0], not came.is_empty())


## The sound of what was made waits for the one of what was made first for it (made_first).
func _bag_sounds(ev: StringName) -> void:
	if crafting.is_open() and made.first_ms > 0.0:
		_snd_second = ev
	else:
		Sfx.ui(ev)


func _strike_second() -> void:
	if not _snd_second.is_empty():
		Sfx.ui(_snd_second)
	_snd_second = &""


## `r` was pressed and `steps` are made for it in the same go (Crafting.steps): they sound and light up in its row at once, itself a moment later.
func made_first(r: Crafting.Recipe, steps: Array[Crafting.Recipe]) -> void:
	var row: int = crafting.recipes.find(r)
	if steps.is_empty() or not crafting.is_open() or not crafting.in_view(row):
		return
	var of: int = maxi(steps.find_custom(func(by: Crafting.Recipe) -> bool: return by.station != r.station), 0)  # the saw at the workbench beside the anvil, which rings itself a moment later
	var blow: StringName = Sfx.CRAFT_EVENTS.get(steps[of].station, &"")
	Sfx.ui(blow)
	for j: int in r.inputs.size():
		var by: int = steps.find_custom(func(s: Crafting.Recipe) -> bool: return s.output == r.inputs[j].item)
		if by >= 0:
			made.show_first(steps[by].station, r.inputs[j].item, crafting.slot_of(row, j))


## What the bag has more of since the last look, now `items` (item -> count) in `slots` (what each holds, as a number) and `on` him, was made at the open
## station: it flies from its row to the slot it went to (MadeView), what he wears to the armour slot.
func _show_made(items: Dictionary[StringName, int], slots: PackedInt64Array, on: Array[StringName]) -> void:
	var kind: StringName = crafting.station.kind
	var what: StringName = MadeView.made_at(kind, _snd_items, items)
	var to: Vector2i = Vector2i(-1, -1)
	var slot: int = -1
	var had: int = -1
	if not _forged_on.is_empty():
		what = _forged_on
		to = armor_slot_origin(inventory.hotbar_size, view_size())
	elif what.is_empty() and kind == Crafting.CIRCLE:
		for id: StringName in on:
			if not Element.of(id).is_empty() and not _snd_worn.has(id):
				what = id
				to = armor_slot_origin(inventory.hotbar_size, view_size())
	else:
		for i: int in slots.size():
			var s: ItemStack = inventory.stack_at(i)
			if to.x < 0 and s != null and s.id == what and (i >= _snd_slots.size() or slots[i] != _snd_slots[i]):
				to = slot_origin(i, inventory.hotbar_size, view_size())
				slot = i
				if kind != Crafting.CIRCLE and not Gear.is_third(what) or Gear.max_durability(what) == 0:  # what was changed where it lies is there all the while
					had = _snd_slots[i] % SLOT_KEY if i < _snd_slots.size() and _snd_slots[i] / SLOT_KEY == slots[i] / SLOT_KEY else 0
	var makes: Callable = func(r: Crafting.Recipe) -> bool: return Crafting.gives(r, what)
	var row: int = crafting.selected  # the one pressed (Main.craft_row); in a session he may be on another by the time it is made
	if row >= crafting.recipes.size() or not makes.call(crafting.recipes[row]):
		row = crafting.recipes.find_custom(makes)
	if to.x >= 0 and crafting.in_view(row):
		made.show_made(kind, what, crafting.output_slot(row), to, slot, had)


## 2-1a: the prompt and the held item's name above the hotbar (not while the inventory grid is open), the notes at the top right.
func _draw_text() -> void:
	var view: Vector2i = view_size()
	var now: int = Time.get_ticks_msec()
	if inventory != null and not open:
		var y: int = slot_origin(0, inventory.hotbar_size, view).y - UiText.LINE - 3
		if prompt.size() == 2:
			var x: int = prompt_rect(prompt[0], prompt[1], inventory.hotbar_size, view).position.x
			canvas.draw_rect(Rect2(prompt_plate(prompt[0], prompt[1], inventory.hotbar_size, view)), Color(FILL, REFUSED_PLATE))
			if not prompt[0].is_empty():
				UiText.draw(canvas, Vector2i(x, y), key_tag(prompt[0]), UiText.GOLD)
			UiText.draw(canvas, Vector2i(x + _key_width(prompt[0]), y), prompt[1])
			if peeking:
				_draw_peek(prompt_rect(prompt[0], prompt[1], inventory.hotbar_size, view), view)
			y -= UiText.LINE + 1
		if not refused_now().is_empty() and skill_slot_at(hover_point) < 0:  # playtest 12-11: under a skill's card the card has it
			var fade: float = clampf(float(_refused_until - now) / Config.NOTE_FADE_MS, 0.0, 1.0)
			var at: Vector2i = refused_at(inventory.hotbar_size, view)
			canvas.draw_rect(Rect2(refused_plate(_refused, inventory.hotbar_size, view)), Color(FILL, REFUSED_PLATE * fade))
			UiText.draw(canvas, at, _refused, Color(SKILL_TEXT_REFUSED, fade), 1)
		elif now < _held_until and not _held_name.is_empty():
			var a: float = clampf(float(_held_until - now) / Config.NOTE_FADE_MS, 0.0, 1.0)
			canvas.draw_rect(Rect2(mid_plate(Vector2i(view.x / 2, y), _held_name)), Color(FILL, REFUSED_PLATE * a))
			UiText.draw(canvas, Vector2i(view.x / 2, y), _held_name, Color(UiText.DIM, a), 1)
	_draw_notes(now)
	_draw_skill_text(view, now)
	_draw_record(view, now)


## 2-3: beside a panel in the top right corner the notes stand at the left. A warning's rows (warn) share one plate, framed.
func _draw_notes(now: int) -> void:
	var at: Vector2i = notes_at()
	var left: bool = _panel_top_right()
	var shown: Array = note_rows()
	var rows: PackedStringArray = shown[0]
	var of: PackedInt32Array = shown[1]
	var i: int = 0
	while i < rows.size():
		var a: float = clampf(float(_note_until[of[i]] - now) / Config.NOTE_FADE_MS, 0.0, 1.0)
		var warns: bool = _note_warns.has(_note_texts[of[i]])
		var plate: Rect2i = note_plate(at, rows[i], left)
		var to: int = i + 1
		while warns and to < rows.size() and of[to] == of[i]:
			plate = plate.merge(note_plate(at + Vector2i(0, (to - i) * (UiText.LINE + 1)), rows[to], left))
			to += 1
		canvas.draw_rect(Rect2(plate), Color(WARN_PLATE, WARN_PLATE.a * a) if warns else Color(FILL, REFUSED_PLATE * a))  # playtest 12-11: as a refusal's
		if warns:
			canvas.draw_rect(Rect2(plate).grow(-0.5), Color(WARN_FRAME, a), false, 1.0)
		while i < to:
			UiText.draw(canvas, at, rows[i], Color(WARN_INK if warns else UiText.INK, a), 0 if left else 2)
			at.y += UiText.LINE + 1
			i += 1


## playtest (start-3): F held on the altar (hold_fill > 0): a 1 px fill bar right under the prompt, as wide as it (HOLD_BAR_W without one),
## styled like the give-up bar (GIVE_UP_FILL on FILL in a dark frame), in the 3 px between the prompt and the hotbar.
func _draw_hold_bar() -> void:
	if hold_fill <= 0.0 or inventory == null or open:
		return
	var view: Vector2i = view_size()
	var y: int = slot_origin(0, inventory.hotbar_size, view).y - UiText.LINE - 3
	var w: int = HOLD_BAR_W
	if prompt.size() == 2:
		w = prompt_rect(prompt[0], prompt[1], inventory.hotbar_size, view).size.x
	_bar(Vector2i((view.x - w) / 2, y + UiText.LINE + 1), Vector2i(w, 1), hold_fill, GIVE_UP_FILL, FILL)


## The prompt's line ("[key] words", centred over the hotbar, right over it): its box in a view of `view` px (UiText.LINE high). Quality 12-11:
## it ends before the skill row (tests/test_text.gd), whose line (skill_text_left) stands on nearly the same rows.
static func prompt_rect(key: String, words: String, hotbar: int, view: Vector2i) -> Rect2i:
	var w: int = _key_width(key) + UiText.width(words)
	return Rect2i((view.x - w) / 2, slot_origin(0, hotbar, view).y - UiText.LINE - 3, w, UiText.LINE)


## The dark plate under it, as a note's: over the ground, a shrine or a fire the words alone were hard to read.
static func prompt_plate(key: String, words: String, hotbar: int, view: Vector2i) -> Rect2i:
	var r: Rect2i = prompt_rect(key, words, hotbar, view)
	return Rect2i(r.position.x - NOTE_PAD, r.position.y - PLATE_UP, r.size.x + 2 * NOTE_PAD, UiText.LINE + 1)


## How far the words stand from the line's left: past the key and its gap (0 without a key).
static func _key_width(key: String) -> int:
	return 0 if key.is_empty() else UiText.width(key_tag(key)) + Config.PROMPT_KEY_GAP


## Review (12-12): key `key` as the prompt and the next step's line show it: in [ ], or in < > when its name has a bracket (GameSettings.
## SHORT_KEYS' '[' and ']': '[]] 묵상' read as nothing).
static func key_tag(key: String) -> String:
	if key.contains("[") or key.contains("]"):
		return "<" + key + ">"
	return "[" + key + "]"


## 2-3: the top middle of the refused key's line.
static func refused_at(hotbar: int, view: Vector2i) -> Vector2i:
	return Vector2i(view.x / 2, slot_origin(0, hotbar, view).y - UiText.LINE - 3 - REFUSED_RAISE)


## The dark plate under it when it says `text`.
static func refused_plate(text: String, hotbar: int, view: Vector2i) -> Rect2i:
	var at: Vector2i = refused_at(hotbar, view)
	var wide: int = UiText.width(text) + 2 * REFUSED_PAD
	return Rect2i(at.x - wide / 2, at.y - PLATE_UP, wide, UiText.LINE + 1)


# --- 2-3: the card -----------------------------------------------------------------------------------------------------------

## The mouse is at `point` (view px): the slot under it is what the card tells of. (A selection moved by a key takes the card back.)
func hover_at(point: Vector2) -> void:
	hover_point = point


## The inventory slot under the mouse while the grid is open, or -1.
func hovered_slot() -> int:
	return slot_at(hover_point)


## The slot of the open grid at view px `point`, or -1.
func slot_at(point: Vector2) -> int:
	if not open or inventory == null:
		return -1
	for i: int in inventory.size():
		if Rect2(Rect2i(slot_origin(i, inventory.hotbar_size, view_size()), Vector2i(SLOT, SLOT))).has_point(point):
			return i
	return -1


## What the card says now (null = no card): the hovered stack (at the merchant what it sells for, at the chest what a click does), the
## chest's hovered stack, the armour slot, else the selected recipe, offer or collection entry, else the stack in hand.
func card_now() -> InfoCard.Content:
	if collection.is_open() and not choice.hovered.is_empty():
		return InfoCard.of_choice(choice.hovered, player)
	if collection.is_open() and not collection.pointed.is_empty() and collection.collection != null:
		return InfoCard.of_benefit(collection.pointed, collection.collection)
	if collection.is_open():
		return InfoCard.of_entry(collection.selected_row(), collection.collection, collection.altar) if collection.collection != null else null
	var skill: int = skill_slot_at(hover_point)
	if skill >= 0:
		return InfoCard.of_skill(player.class_id(), skill, player.inventory.selected_stack(), player)  # playtest 12-11: with the bag open or closed
	if over_heal(hover_point):
		return heal_card()
	if not open or inventory == null:
		return board
	var slot: int = hovered_slot()
	var stack: ItemStack = inventory.stack_at(slot)
	if stack != null and shop.is_open():
		return _vowed(InfoCard.of_sale(stack, inventory, _who(), shop.day, chest.stay_hint(stack) if Sweep.goes(stack) else ""), stack)
	if chest.is_open():
		var i: int = chest.chest_slot_at(hover_point)
		var there: ItemStack = chest.chest.slots[i] if i >= 0 else null
		if there != null or stack != null:
			var c: InfoCard.Content = InfoCard.of_gear(there if there != null else stack, inventory, _who())
			var room: int = inventory.room_for_stack(there) if there != null else Storage.room_in(chest.chest.slots, stack)
			c.line(NamesKo.hint("take" if there != null else "store"), InfoCard.keys(room > 0))  # gold is what is better, over it
			if there == null and not chest.stay_hint(stack).is_empty():
				c.line(chest.stay_hint(stack), InfoCard.keys())
			return _vowed(c, stack) if there == null else c
	if stack != null:
		var c2: InfoCard.Content = InfoCard.of_gear(stack, inventory, _who(), crafting.chests, next_for(stack))  # none but at a station
		if slot >= inventory.hotbar_size:
			c2.line(NamesKo.hint("swap"), InfoCard.keys())
		elif slot == inventory.selected and not stack.worn() and stack.inscription() == 0 and not Pad.on and not crafting.is_open():  # worn gear never goes down (WorldItems.WHY_WORN), nor a talent; a pad's cross walks the slots
			c2.line(NamesKo.hint("drop"), InfoCard.keys())  # R83 (together-8): the held stack goes down on the aimed tile
		if Pad.on and Pad.can_drop() and not stack.worn() and stack.inscription() == 0 and not crafting.is_open():
			c2.line(NamesKo.hint("pad_drop_half" if stack.count > 1 and Pad.can_halve() else "pad_drop"), InfoCard.keys())  # its own button: any slot of the bag
		if player.heal_key_on and Potions.effect_of(stack.id) == Potions.Effect.HEAL:
			c2.line(NamesKo.hint("heal"), InfoCard.keys())
		if Gear.is_armor(stack.id):
			c2.line(NamesKo.hint("wear"), InfoCard.keys())  # format-29: from any slot of the bag, in a session too
		return _vowed(c2, stack)
	if Rect2(Rect2i(armor_slot_origin(inventory.hotbar_size, view_size()), Vector2i(SLOT, SLOT))).has_point(hover_point):
		# Beside a chest or the merchant a Shift+click on armour stores or sells it.
		var from: String = "" if shop.is_open() or chest.is_open() else NamesKo.WEAR_FROM_BAG  # format-29: in a session too
		return _vowed(InfoCard.of_armor(slot_piece(), from, inventory, crafting.chests), slot_piece())
	if not worn.part_at(hover_point).is_empty():
		return _vowed(worn.part_card(worn.part_at(hover_point)), worn.worn_at_part(worn.part_at(hover_point)))
	if Rect2(worn.named()).has_point(hover_point):
		return InfoCard.of_names(vow, worn._weapon, player.class_id(), worn.next_deed, held_vow)
	if crafting.is_open():
		return _by_the_pad(crafting.card(_who(), Pad.on and slot >= 0), slot, ["craft", "craft_many", "craft_or_many", "repair", "enchant", "move", "raise", "call"])
	if shop.is_open():
		return _by_the_pad(InfoCard.of_offer(shop.shop, inventory, shop.selected, shop.restock, _who(), shop.day), slot, ["buy"]) if shop.shop != null else null
	var held: ItemStack = inventory.stack_at(inventory.selected)
	return _vowed(InfoCard.of_gear(held, inventory, _who(), [] as Array[WorldData.Chest], next_for(held)), held) if held != null else null


## Card `c` of his stack `s`, last on it what `s` does to his vow (vow_mark).
func _vowed(c: InfoCard.Content, s: ItemStack) -> InfoCard.Content:
	if not vow_mark(s).is_empty():
		InfoCard.end_with(c, vow_mark(s), s, inventory, _who())
	return c


## What the weapon or thing taken in hand is called over the hotbar.
func _name_held(s: ItemStack) -> String:
	var class_id: String = player.class_id() if player != null else ""
	return NamesKo.item_of_deed(s.id, s.grade, vow.goes_by(s.id, class_id), class_id) if s != null else ""


## The player the HUD is of (null: none now).
func _who() -> Player:
	return player if player != null and is_instance_valid(player) else null


## Card `c` of the selected recipe or offer while the controller's frame stands on the empty bag slot `slot`: without the line of what A does
## (`hints`), for there A is that slot's. A mouse there leaves Enter and Space to the recipe.
static func _by_the_pad(c: InfoCard.Content, slot: int, hints: PackedStringArray) -> InfoCard.Content:
	if c != null and Pad.on and slot >= 0:
		var lines: PackedStringArray = []
		for h: String in hints:
			lines.append(NamesKo.hint(h))
		c.leave_out(lines)
	return c


## Playtest 12-11 (start-9): the skill slot (Skills.Slot) under view px `point`, or -1 (none while the skill row is not shown).
func skill_slot_at(point: Vector2) -> int:
	if player == null or not is_instance_valid(player) or not player.skills_on:
		return -1
	var hotbar: int = inventory.hotbar_size if inventory != null else Config.HOTBAR_SLOTS
	for slot: int in SkillState.SLOT_COUNT:
		if Rect2(skill_slot_rect(slot, hotbar, view_size())).has_point(point):
			return slot
	return -1


## ● R124: the slot right of the skills, what the drink key takes next (Potions.heal_slot) and how many healing potions are left: from the first he ever had
## on, dim while he has none.
func heal_shown() -> bool:
	return player != null and is_instance_valid(player) and player.heal_key_on and player.skills_on and inventory != null and inventory.has_seen(HEAL_ITEM)


func over_heal(point: Vector2) -> bool:
	return heal_shown() and not collection.is_open() \
		and Rect2(heal_slot_rect(inventory.hotbar_size, view_size())).has_point(point)


func heal_next() -> ItemStack:
	return inventory.stack_at(Potions.heal_slot(inventory, player.vitals.hp))


func heal_card() -> InfoCard.Content:
	var next: ItemStack = heal_next()
	var c: InfoCard.Content = InfoCard.of_stack(next if next != null else ItemStack.new(HEAL_ITEM, 1, ItemDB.Grade.COMMON), player)
	if next == null:
		c.line(NamesKo.refusal(Potions.WHY_NO_HEAL), SKILL_TEXT_REFUSED)
	c.line(NamesKo.hint("heal"), InfoCard.keys(next != null))
	return _vowed(c, next) if next != null else c


## What card `c` tells of ("" = no card).
static func _subject(c: InfoCard.Content) -> String:
	return "%s|%s" % [c.icon, c.title] if c != null else ""


## The worn gear's panel: with the bag alone open, over the skill row and its line; under a skill's card it goes.
func _refresh_worn() -> void:
	if not open or inventory == null or _who() == null or not player.vitals.alive() or crafting.is_open() or chest.is_open() or shop.is_open() or collection.is_open() \
			or skill_slot_at(hover_point) >= 0:
		worn.hide_panel()
		return
	worn.vow = vow
	worn.next_deed = next_for(WornPanel.weapon(player))
	worn.held_vow = held_vow
	worn.vow_mark = vow_mark
	# Wide key names lift it (skill_text_lift): what a death wears is left out then, whatever is on, or it would come and go with the gear.
	worn.show_for(player, worn_at(inventory.hotbar_size, view_size()), skill_text_lift(inventory.hotbar_size, view_size()) == 0)


## Where the notes at the right end at the lowest, all Config.NOTES_SHOWN of them under a boss's bar (notes_at).
static func notes_end() -> int:
	return BOSS_BAR_TOP + BOSS_BAR.y + 1 + NOTES_UNDER + Config.NOTES_SHOWN * (UiText.LINE + 1)


## The bottom right of the worn gear's panel.
static func worn_at(hotbar: int, view: Vector2i) -> Vector2i:
	return Vector2i(view.x - InfoCard.MARGIN, skill_text_at(hotbar, view).y - skill_text_lift(hotbar, view) - SKILL_CARD_GAP)


## The card follows what it tells of: beside the panel whose row or entry it is, else left of the inventory grid, its bottom level with the
## grid's. A refusal while a panel is open is the card's last line (playtest 12-11: also under a skill's card, which would cover its line).
func _refresh_card() -> void:
	var picked: Vector2i = Vector2i(crafting.selected, shop.selected)
	if picked != _selected_seen:
		_selected_seen = picked
		hover_point = NOWHERE  # whatever slot lies under a mouse that rests: the row's card, not the skill's or the armour's
	var c: InfoCard.Content = card_now()
	if _subject(c) != _refused_on:
		_refused_until = 0
	var why: String = refused_now() if open or collection.is_open() or skill_slot_at(hover_point) >= 0 else ""
	if not why.is_empty():
		if c == null:
			c = InfoCard.Content.new()
		if not c.says(why):
			c.line(why, SKILL_TEXT_REFUSED)
	if c == null:
		card.hide_card()
		return
	var view: Vector2i = view_size()
	var hotbar: int = inventory.hotbar_size if inventory != null else Config.HOTBAR_SLOTS
	if (skill_slot_at(hover_point) >= 0 or over_heal(hover_point)) and not collection.is_open():  # there the card is the entry's
		# playtest 12-11: a skill's card stands over the skill row (its line too), its right edge at the view's margin
		var x: int = mini(skill_slot_origin(0, hotbar, view).x, view.x - InfoCard.MARGIN - InfoCard.WIDTH)
		card.show_content(c, Vector2i(x, skill_text_at(hotbar, view).y - skill_text_lift(hotbar, view) - SKILL_CARD_GAP), false)
		return
	var beside: Rect2i = Rect2i()
	if collection.is_open():
		beside = CollectionPanel.panel_rect_for(view)
	elif crafting.is_open() and inventory.stack_at(hovered_slot()) == null:
		beside = crafting.panel_rect()
	if beside.has_area():
		card.show_content(c, beside.position - Vector2i(InfoCard.MARGIN, 0), true)
	else:
		card.show_content(c, Vector2i(InfoCard.MARGIN, slot_origin(0, inventory.hotbar_size, view).y - ROW_GAP), false)


## 2-3: the skill row's line (see SKILL_NAME_MS), centred over the row.
func _draw_skill_text(view: Vector2i, now: int) -> void:
	if _skill_text.is_empty() or now >= _skill_text_until or player == null or not is_instance_valid(player) or not player.skills_on:
		return
	var hotbar: int = inventory.hotbar_size if inventory != null else Config.HOTBAR_SLOTS
	var a: float = clampf(float(_skill_text_until - now) / SKILL_TEXT_FADE_MS, 0.0, 1.0)
	var c: Color = SKILL_TEXT_REFUSED if _skill_text_refused else UiText.GOLD
	var at: Vector2i = skill_text_left(_skill_text, hotbar, view, "" if open else refused_now())
	canvas.draw_rect(Rect2(note_plate(at, _skill_text, true)), Color(FILL, REFUSED_PLATE * a))
	UiText.draw(canvas, at, _skill_text, Color(c, a))


## 2-3: the top middle of the skill row's line (its bottom SKILL_TEXT_GAP px over the resource bar's frame).
static func skill_text_at(hotbar: int, view: Vector2i) -> Vector2i:
	var left: int = skill_slot_origin(0, hotbar, view).x
	return Vector2i((left + skill_slot_rect(Skills.Slot.SIGNATURE, hotbar, view).end.x) / 2, skill_row_top(hotbar, view) - SKILL_TEXT_GAP - UiText.LINE)


## Quality 12-11: the top-left of the skill row's line `text`: centred over the row (skill_text_at), but its plate never left of its first slot, where the
## prompt over the hotbar (prompt_rect) ends on nearly the same rows. Lifted by wide key names it is on the rows of a refused key's line: over a long
## `refused` that would run into it.
static func skill_text_left(text: String, hotbar: int, view: Vector2i, refused: String = "") -> Vector2i:
	var mid: Vector2i = skill_text_at(hotbar, view)
	var at: Vector2i = Vector2i(maxi(mid.x - UiText.width(text) / 2, skill_slot_origin(0, hotbar, view).x + NOTE_PAD), mid.y - skill_text_lift(hotbar, view))
	var plate: Rect2i = refused_plate(refused, hotbar, view) if not refused.is_empty() else Rect2i()
	if plate.intersects(note_plate(at, text, true)):
		at.y = plate.position.y - UiText.LINE
	return at


## M10a: what the prayer's HUD shows now (redrawn when it changes): the zeal's time-left bar, the turn prompt and its bar.
func prayer_key() -> String:
	if player == null or not is_instance_valid(player):
		return ""
	return "%d/%d/%d/%d/%s/%s" % [zeal_fill(player.skills.zeal_ticks), prayer_dir, prompt_fill(prayer_left), prayer_sent,
		str(prayer_lamps), prayer_turn]


## M12a: what the boss bar shows (redrawn when it changes).
func boss_key() -> String:
	return "%d/%d/%s/%s/%s/%s" % [boss_fill(boss_ratio), boss_phase, boss_exposed, boss_who, boss_warded, vow_line + tomb_line]


## Under the bar: how the vow taken with the call stands (NamesKo.vow_now; "" = none, or broken).
var vow_line: String = ""
## The deeds the player's silver weapon may go by (Main's own), the one it goes by said when it comes into the hand.
var vow: Vow = Vow.new()
## The deed in iron to tell of next on that weapon's card (FirstDeed.next; Main's, &"": none), and the silver one's (Main._next_silver).
var next_deed: StringName = &""
var next_silver: StringName = &""
## The vow he holds in this world (Main's, &"": none).
var held_vow: StringName = &""
## The one whose breakers are marked on him and in his bag (mark_vow; &"": none), and whether its fight is on: from then on what he uses breaks it too.
var _marked: StringName = &""
var _marked_fight: bool = false


## Main's, each tick.
func mark_vow(id: StringName, fight: bool) -> void:
	if id == _marked and fight == _marked_fight:
		return
	_marked = id
	_marked_fight = fight
	_redraw_soon()


## What stack `s` of his does to his vow, as its card says it last (&"": nothing, and no mark on its slot).
func vow_mark(s: ItemStack) -> String:
	if _marked.is_empty() or _who() == null:
		return ""
	if Vow.breaks_worn(_marked, player.class_id(), s):
		return NamesKo.VOW_WEAR if _marked_fight else NamesKo.VOW_STRIP if Gear.wearing(inventory).has(s) else ""
	return NamesKo.VOW_CARRIED if Vow.breaks_carried(_marked, player.class_id(), s) \
		else NamesKo.VOW_USED if _marked_fight and Vow.breaks_used(_marked, player.class_id(), s) else ""


## Whether `s`, his or in a chest, is no better gear for him while the vow stands: what is marked, and armour not to be worn in its fight.
func vow_against(s: ItemStack) -> bool:
	return not vow_mark(s).is_empty() or not _marked.is_empty() and _who() != null and Vow.breaks_worn(_marked, player.class_id(), s)


## The worn piece the slot beside the hotbar shows, and a click there takes off: of those that break his vow, else of all, the one with the least left.
func slot_piece() -> ItemStack:
	return Gear.frailest(inventory, func(s: ItemStack) -> bool: return not vow_mark(s).is_empty())


## What gives weapon `s` its next name (&"": nothing, or it is no weapon of his).
func next_for(s: ItemStack) -> StringName:
	return &"" if s == null or player == null else next_deed if Vow.is_iron(s.id, player.class_id()) else next_silver if Vow.is_silver(s.id, player.class_id()) else &""


## M12a: the boss bar (Main, every tick offline): `ratio` of its HP (< 0 = hide it), its phase and whether it is exposed;
## 2-3: which boss's (BossSim.id), and whether its feet are on a pool.
func show_boss(ratio: float, phase: int, exposed: bool, who: StringName = BossSim.LEADER, warded: bool = false) -> void:
	boss_ratio = ratio
	boss_phase = phase
	boss_exposed = exposed
	boss_who = who
	boss_warded = warded


## M12a: the boss bar's filled width (px) for HP ratio `ratio` (at least 1 px while it lives; -1 = hidden).
static func boss_fill(ratio: float) -> int:
	if ratio < 0.0:
		return -1
	return clampi(ceili(ratio * BOSS_BAR.x), 1 if ratio > 0.0 else 0, BOSS_BAR.x)


## M12a: the boss bar's top-left in a view of `view` px.
static func boss_bar_at(view: Vector2i) -> Vector2i:
	return Vector2i((view.x - BOSS_BAR.x) / 2, BOSS_BAR_TOP)


func vow_line_at() -> Vector2i:
	return Vector2i(view_size().x / 2 - UiText.width(vow_line) / 2, BOSS_BAR_TOP + BOSS_BAR.y + 1 + NOTES_UNDER)


func _draw_boss_bar() -> void:
	var w: int = boss_fill(boss_ratio)
	if w < 0:
		return
	var at: Vector2i = boss_bar_at(view_size())
	# 2-3: its name, and what the frame or the fill says now.
	var named: String = NamesKo.boss(boss_who)
	var state: String = NamesKo.boss_state(boss_who, boss_exposed, boss_warded)
	var name_x: int = view_size().x / 2 - (UiText.width(named) + (BOSS_STATE_GAP + UiText.width(state) if not state.is_empty() else 0)) / 2
	UiText.draw(canvas, Vector2i(name_x, BOSS_NAME_TOP), named)
	UiText.draw(canvas, Vector2i(name_x + UiText.width(named) + BOSS_STATE_GAP, BOSS_NAME_TOP), state, UiText.GOLD if boss_exposed and not boss_warded else UiText.DIM)
	if not vow_line.is_empty():
		var line_at: Vector2i = vow_line_at()
		canvas.draw_rect(Rect2(note_plate(line_at, vow_line, true)), Color(FILL, REFUSED_PLATE))  # as a note's: the new dungeon's walls are bright
		UiText.draw(canvas, line_at, vow_line, UiText.GOLD)
	canvas.draw_rect(Rect2(Vector2(at - Vector2i.ONE), Vector2(BOSS_BAR + Vector2i(2, 2))), BOSS_EXPOSED if boss_exposed else FRAME_DARK)
	canvas.draw_rect(Rect2(Vector2(at), Vector2(BOSS_BAR)), BOSS_LOST)
	if w > 0:
		canvas.draw_rect(Rect2(Vector2(at), Vector2(w, BOSS_BAR.y)), SaintView.WARD if boss_warded else BOSS_FILL)
	var mark: Array = SaintView.HALO_MAP if boss_who != BossSim.LEADER else LeaderArt.MITRE_MAP
	var colours: Dictionary[String, Color] = DemonView.CROWN_COLOURS if boss_who == BossSim.DEMON else SaintView.HALO_COLOURS if boss_who == BossSim.SAINT else LeaderArt.MITRE_COLOURS
	var first: String = mark[0]
	var mitre_w: int = first.length()
	var mitre_at: Vector2i = at + Vector2i(-mitre_w - 4, BOSS_BAR.y / 2 - mark.size() / 2 - 1)
	for y: int in mark.size():
		var row: String = mark[y]
		for x: int in row.length():
			var ch: String = row[x]
			if colours.has(ch):
				canvas.draw_rect(Rect2(Vector2(mitre_at + Vector2i(x, y)), Vector2.ONE), colours[ch])
	for i: int in BOSS_PHASES:
		var pip: Vector2i = at + Vector2i(BOSS_BAR.x + 4 + i * (BOSS_PIP.x + 2), 0)
		canvas.draw_rect(Rect2(Vector2(pip - Vector2i.ONE), Vector2(BOSS_PIP + Vector2i(2, 2))), FRAME_DARK)
		canvas.draw_rect(Rect2(Vector2(pip), Vector2(BOSS_PIP)), BOSS_PIP_ON if i < boss_phase else BOSS_PIP_OFF)


## M10a: the local player's turn prompt (Main, every tick): direction `dir` (Prayer.Dir, -1 = none), `left` ticks of the window.
func show_prayer_prompt(dir: int, left: int) -> void:
	prayer_dir = dir
	prayer_left = left if dir >= 0 else 0


## M10-fix: the altar's nine lamps as `looks` (Altar.Look each, in its order; empty = none; Main every tick).
func show_prayer_lamps(looks: PackedInt32Array) -> void:
	if looks != prayer_lamps:
		prayer_lamps = looks.duplicate()


## Playtest 12-11 (together-3): whose turn it is when it is another's (`class_id`; "" = none: no turn open, or it is the local player's,
## whose prompt says what to do). Main every tick.
func show_prayer_turn(class_id: String) -> void:
	prayer_turn = class_id


## M10-fix: the picture of a lamp of Altar.Look `look` in the grid (5 x 5 ItemIcons letters).
static func lamp_map(look: int) -> PackedStringArray:
	match look:
		Altar.Look.LIT:
			return LAMP_LIT_MAP
		Altar.Look.EMBER:
			return LAMP_EMBER_MAP
		Altar.Look.GUTTER:
			return LAMP_GUTTER_MAP
		Altar.Look.SOOT:
			return LAMP_SOOT_MAP
	return LAMP_UNLIT_MAP


## M10-fix: the top-left of lamp `i`'s square in the grid for a view of `view` px.
static func lamp_cell_at(view: Vector2i, i: int) -> Vector2i:
	var size: int = 3 * LAMP_CELL + 2 * LAMP_GAP
	return Vector2i((view.x - size) / 2 + (i % 3) * (LAMP_CELL + LAMP_GAP), LAMPS_TOP + (i / 3) * (LAMP_CELL + LAMP_GAP))


## Playtest 12-11: the lamps grid's plate with its frame (LAMPS_RIM) for a view of `view` px.
static func lamps_rect(view: Vector2i) -> Rect2i:
	var first: Vector2i = lamp_cell_at(view, 0)
	var size: int = 3 * LAMP_CELL + 2 * LAMP_GAP
	return Rect2i(first - Vector2i.ONE * (LAMP_GAP + 1), Vector2i.ONE * (size + 2 * (LAMP_GAP + 1)))


## M10-fix: the lamps' grid (see prayer_lamps). Playtest 12-11: on an ash plate in a dim ivory frame; under it, while another's turn is
## open, whose it is. Not over a downed or dead player's lines.
func _draw_prayer_lamps() -> void:
	if prayer_lamps.is_empty() or player != null and is_instance_valid(player) and not player.vitals.alive():
		return
	var view: Vector2i = view_size()
	var plate: Rect2i = lamps_rect(view)
	canvas.draw_rect(Rect2(plate), FRAME_DARK)
	_frame(plate, LAMPS_RIM)
	if not prayer_turn.is_empty() and prayer_dir < 0 and prayer_sent < 0:
		_plated(Vector2i(view.x / 2, plate.end.y + PROMPT_WORDS_GAP), NamesKo.prayer_turn_of(prayer_turn))
	for i: int in mini(prayer_lamps.size(), Config.PRAYER_TURNS):
		var at: Vector2i = lamp_cell_at(view, i)
		var look: int = prayer_lamps[i]
		_frame(Rect2i(at, Vector2i(LAMP_CELL, LAMP_CELL)), SELECT if look == Altar.Look.EMBER else FRAME)
		canvas.draw_rect(Rect2(Vector2(at + Vector2i.ONE), Vector2(LAMP_CELL - 2, LAMP_CELL - 2)), FRAME_DARK)
		var rows: PackedStringArray = lamp_map(look)
		for y: int in rows.size():
			for x: int in rows[y].length():
				var ch: String = rows[y][x]
				if ItemIcons.PALETTE.has(ch):
					canvas.draw_rect(Rect2(Vector2(at + Vector2i(1 + x, 1 + y)), Vector2.ONE), ItemIcons.PALETTE[ch])


## M10b: the key a session client sent for its turn (Prayer.Dir, -1 = none; Main every tick): its arrow drawn dim where the prompt
## was (SENT_TINT) until the host's result comes. What the client predicts of an answer: the key, not the lamp.
func show_prayer_sent(dir: int) -> void:
	prayer_sent = dir if dir >= 0 and dir < Prayer.DIR_KEYS.size() else -1


## M10a: the zeal's time-left bar (px, as effect_fill) for `ticks` left of the longest zeal (a prayer's or a meditation's).
static func zeal_fill(ticks: int) -> int:
	return effect_fill(ticks, PackedInt32Array([Config.PRAYER_ZEAL_TICKS, Config.MEDITATE_ZEAL_TICKS]))


## M10a: the window bar's lit px for `left` ticks of Config.PRAYER_ANSWER_WINDOW_TICKS (at least 1 while it is open).
static func prompt_fill(left: int) -> int:
	if left <= 0:
		return 0
	return clampi(ceili(float(left) / Config.PRAYER_ANSWER_WINDOW_TICKS * PROMPT_BAR.x), 1, PROMPT_BAR.x)


## M10a: the effects the HUD shows for player `p` (EffectMarks.kinds_of its vitals, 2-3: its ward, then its zeal).
static func effect_kinds(p: Player) -> Array[int]:
	var kinds: Array[int] = EffectMarks.kinds_of(p.vitals)
	if p.skills.warded():
		kinds.append(EffectMarks.Kind.WARD)
	if p.skills.zealous():
		kinds.append(EffectMarks.Kind.ZEAL)
	return kinds


## 2-3: the percent effect `kind` of `p` has now (0 = it has none to say: poison).
static func effect_pct(p: Player, kind: int) -> int:
	match kind:
		EffectMarks.Kind.BUFF:
			return p.vitals.buff_pct - 100
		EffectMarks.Kind.WARD:
			return p.skills.ward_pct
		EffectMarks.Kind.ZEAL:
			return p.skills.zeal_pct
	return 0


## 2-3: the time-left bar (px) of effect `kind` of `p`.
static func effect_bar(p: Player, kind: int) -> int:
	match kind:
		EffectMarks.Kind.BUFF:
			return effect_fill(p.vitals.buff_ticks, Config.BUFF_TICKS)
		EffectMarks.Kind.POISON:
			return effect_fill(p.vitals.poison_ticks, Config.POISON_TICKS)
		EffectMarks.Kind.WARD:
			return effect_fill(p.skills.ward_ticks, PackedInt32Array([Skills.num_i(Skills.GUARDIAN_OATH, "ward_ticks")]))
	return zeal_fill(p.skills.zeal_ticks)


## 2-3: what effect `kind` of `p` says beside its icon: its name, and what it does while it is new or the inventory is open.
func effect_words(p: Player, kind: int) -> String:
	var since: int = _effect_since.get(kind, 0)
	if not open and Time.get_ticks_msec() - since >= EFFECT_WORDS_MS:
		return NamesKo.effect(kind)
	return NamesKo.effect(kind) + " · " + NamesKo.effect_does(kind, effect_pct(p, kind))


## 2-3: what the effects' rows show now (redrawn when it changes). Notes when an effect was first seen.
func effects_key() -> String:
	if player == null or not is_instance_valid(player):
		_effect_since.clear()
		return ""
	var kinds: Array[int] = effect_kinds(player)
	for kind: int in _effect_since.keys():
		if not kinds.has(kind):
			_effect_since.erase(kind)
			_effect_pct.erase(kind)
	var parts: PackedStringArray = []
	for kind: int in kinds:
		var pct: int = effect_pct(player, kind)
		if not _effect_since.has(kind) or pct > _effect_pct.get(kind, pct):
			_effect_since[kind] = Time.get_ticks_msec()  # playtest 12-11 (together-11): a stronger one (a prayer's zeal over a meditation's) is new
		_effect_pct[kind] = pct
		parts.append("%d:%d:%s" % [kind, effect_bar(player, kind), effect_words(player, kind)])
	return "/".join(parts)


## M10a: the top-left of the turn prompt's arrow for a view of `view` px.
static func prompt_origin(view: Vector2i) -> Vector2i:
	return Vector2i((view.x - PrayerMark.PROMPT) / 2, PROMPT_TOP)


## M10a: the window bar's inside (its 1 px dark frame around it) under the prompt's arrow.
static func prompt_bar_at(view: Vector2i) -> Vector2i:
	return Vector2i((view.x - PROMPT_BAR.x) / 2, PROMPT_TOP + PrayerMark.PROMPT + PROMPT_BAR_GAP)


## M10a: the turn prompt (see prayer_dir) and the window bar draining. M10b: or, after a session client answered, the key it sent, looking
## sent ("pressed, waiting", not a new prompt), no bar.
func _draw_prayer_prompt() -> void:
	var d: int = prayer_dir if prayer_dir >= 0 else prayer_sent
	if d < 0:
		return
	var view: Vector2i = view_size()
	canvas.draw_texture(PrayerMark.prompt_texture(d, prayer_dir < 0), Vector2(prompt_origin(view)))
	if prayer_dir < 0:
		return
	var bar: Vector2i = prompt_bar_at(view)
	_bar(bar, PROMPT_BAR, float(prompt_fill(prayer_left)) / PROMPT_BAR.x, PROMPT_FILL, FILL)
	_plated(prompt_words_at(view), NamesKo.prayer_answer())  # playtest 12-11 together-3


## Playtest 12-11: the top middle of the words under the turn prompt's window bar (its frame's bottom + PROMPT_WORDS_GAP).
static func prompt_words_at(view: Vector2i) -> Vector2i:
	return Vector2i(view.x / 2, prompt_bar_at(view).y + PROMPT_BAR.y + 1 + PROMPT_WORDS_GAP)


## M9a: what the skill row shows now (redrawn when it changes): per slot its veil height and refusal mark, the resource. Playtest 12-11
## (night-12): and whether each is dim, and its flash, which starts here when it is ready and was not the last time.
func skills_key() -> String:
	if player == null or not is_instance_valid(player) or not player.skills_on:
		return ""
	var now: int = Time.get_ticks_msec()
	var flashes: String = ""
	for slot: int in SkillState.SLOT_COUNT:
		var ready: int = 1 if player.skills.cooldown(slot) <= 0 \
			and (Skills.can_spend_signature(player) if slot == Skills.Slot.SIGNATURE else not Skills.slot_skill(player, slot).is_empty()) else 0
		if ready == 1 and _ready_was[slot] == 0:
			_flash_until[slot] = now + (SKILL_READY_FLASH_MS if slot == Skills.Slot.SIGNATURE else SKILL_BACK_FLASH_MS)
		elif ready == 0:
			_flash_until[slot] = 0  # used at once: it is not ready any more
		_ready_was[slot] = ready
		flashes += "f" if now < _flash_until[slot] else "-"
	if player.skills.breaks != _run_breaks:
		_run_breaks = player.skills.breaks
		_run_broke = player.skills.broke
		_run_broke_until = now + RUN_BROKE_MS if _run_broke >= Config.THIEF_RUN_TOLD else 0
	var parts: PackedStringArray = [player.class_id(), Skills.slot_skill(player, Skills.Slot.CHOICE), str(Skills.resource_of(player)), flashes]
	if now < _run_broke_until:
		parts.append(str(now / 50))
	if player.skills.sheds != _husks_struck:
		_husks_struck = player.skills.sheds
		_husk_struck_until = now + RUN_BROKE_MS
	parts.append("husk%d%s" % [player.skills.husk, "!" if now < _husk_struck_until else ""])
	_skill_dims.resize(SkillState.SLOT_COUNT)
	_skill_waiting = player.waiting_skill()
	parts.append(str(_skill_waiting))
	for slot: int in SkillState.SLOT_COUNT:
		_skill_dims[slot] = skill_dim(player, slot)
		parts.append("%d/%d/%d" % [skill_veil_rows(player, slot, SkillRow.ICON if SkillRow.on() else SKILL_INNER.size.y), 1 if player.skills.shows_refusal(slot) else 0, 1 if _skill_dims[slot] else 0])
	if heal_shown():
		var next: ItemStack = heal_next()
		parts.append("heal%d/%d/%s/%s" % [Potions.heal_count(inventory), next.grade if next != null else -1, player.waits_to_drink(), vow_mark(next) if next != null else ""])
	return "/".join(parts)


## Playtest 12-11 (night-12): whether skill slot `slot` of `p` is dim: R without the meter for its cost, 2 without the class weapon in hand or
## with it broken (Skills.refusal's own answers), the herbalist's throw without a potion in hand or poison on the hotbar. A cooldown is its veil, not this.
static func skill_dim(p: Player, slot: int) -> bool:
	if slot == Skills.Slot.SIGNATURE:
		return not Skills.can_spend_signature(p)
	if slot == Skills.Slot.WEAPON:
		var why: String = Skills.refusal(p, slot)
		return why == Skills.WHY_NO_WEAPON or why == Skills.WHY_BROKEN
	if Skills.slot_skill(p, slot) == Skills.POTION_THROW:
		return not Potions.throw_refusal(p.class_id(), p.inventory.stack_at(Skills.throw_slot(p))).is_empty()
	return false


## M9a: the rows of a slot's inner area (`of` of them) its cooldown veil covers (0 = ready): the share of the cooldown left, rounded up.
static func skill_veil_rows(p: Player, slot: int, of: int = SKILL_INNER.size.y) -> int:
	var left: int = p.skills.cooldown(slot)
	if left <= 0:
		return 0
	var full: int = maxi(Skills.cooldown_ticks(Skills.slot_skill(p, slot)), left)
	return clampi(ceili(float(left) / full * of), 1, of)


## What the bars show now (redrawn when it changes).
func vitals_key() -> String:
	if player == null or not is_instance_valid(player):
		return ""
	var v: Vitals = player.vitals
	return "%s%s%d/%d/%d/%d/%d/%d/%d/%d" % ["waits " if dead_waits else "", "!" if Time.get_ticks_msec() < _breathless_until else "", v.life, v.hp, v.stamina, v.life_ticks, v.revive_ticks, v.give_up_ticks,
		effect_fill(v.buff_ticks, Config.BUFF_TICKS), effect_fill(v.poison_ticks, Config.POISON_TICKS)]


## M6a: the time-left bar's width (px, 0..EffectMarks.FABLE_SIZE: the icon's) for `ticks` left of an effect whose longest
## duration is the largest of `durations` (by grade); -1 when it is not on.
static func effect_fill(ticks: int, durations: PackedInt32Array) -> int:
	if ticks <= 0:
		return -1
	var longest: int = 1
	for d: int in durations:
		longest = maxi(longest, d)
	return clampi(ceili(float(ticks) / longest * EffectMarks.FABLE_SIZE), 1, EffectMarks.FABLE_SIZE)


## M6a: the top-left of the HUD's effect icon `i` (in effect_kinds order), EFFECT_ICON_GAP below the stamina bar; 2-3: one row each
## (EFFECT_ROW apart), its words to the right.
static func effect_icon_at(i: int) -> Vector2i:
	if SkillRow.on():
		return Vector2i(BAR_AT.x, SkillRow.EFFECTS_TOP + i * EFFECT_ROW)
	return BAR_AT + Vector2i(0, HP_BAR.y + 3 + STAMINA_BAR.y + EFFECT_ICON_GAP + i * EFFECT_ROW)


## The dark plate behind effect `i`'s icon, bar and `words`: a row high, so those of two rows meet and never lie over each other.
static func effect_plate(i: int, words: String) -> Rect2i:
	return Rect2i(effect_icon_at(i) - Vector2i(NOTE_PAD, PLATE_UP), Vector2i(EffectMarks.FABLE_SIZE + EFFECT_ICON_GAP + UiText.width(words) + 2 * NOTE_PAD, EFFECT_ROW))


## playtest night-7: a downed player's seconds left before it dies (rounded up).
static func down_seconds(v: Vitals) -> int:
	return ceili(float(maxi(Config.DOWN_TICKS - v.life_ticks, 0)) / Config.NET_TICK_RATE)


## The respawn countdown in whole seconds (rounded up) for a dead player's vitals.
static func respawn_seconds(v: Vitals) -> int:
	return ceili(float(maxi(Config.RESPAWN_TICKS - v.life_ticks, 0)) / Config.NET_TICK_RATE)


func set_open(value: bool) -> void:
	if value and not open and is_inside_tree():
		hover_point = canvas.get_local_mouse_position()  # 2-3: a slot that opens under the mouse
	open = value
	_redraw_soon()


func toggle_open() -> void:
	set_open(not open)


## Top-left of slot `i` in viewport px for a view of `view` px (hotbar at the bottom centre, the other
## slots in rows of hotbar_size above it, bottom row first).
static func slot_origin(i: int, hotbar: int, view: Vector2i) -> Vector2i:
	var width: int = hotbar * SLOT + (hotbar - 1) * GAP
	var left: int = (view.x - width) / 2
	var bottom: int = view.y - BOTTOM - SLOT
	if i < hotbar:
		return Vector2i(left + i * (SLOT + GAP), bottom)
	var k: int = i - hotbar
	var row: int = k / hotbar
	var col: int = k % hotbar
	return Vector2i(left + col * (SLOT + GAP), bottom - ROW_GAP - SLOT - row * (SLOT + GAP))


func view_size() -> Vector2i:
	return Vector2i(canvas.get_viewport_rect().size)


func _draw_hud() -> void:
	_draw_vitals()
	_draw_time_mark()  # 2-3
	_draw_skill_row()  # M9a
	_draw_heal_slot()
	_draw_prayer_prompt()  # M10a
	_draw_prayer_lamps()  # M10-fix
	_draw_boss_bar()  # M12a
	_draw_next_step()  # playtest: guide
	_draw_tomb_line()
	_draw_pin()
	_draw_first_keys()
	_draw_text()  # 2-1a
	_draw_hold_bar()  # playtest (start-3)
	if not trial.is_empty():
		var words: Rect2i = trial_rect(trial, view_size())
		canvas.draw_rect(Rect2(words), Color(FILL, REFUSED_PLATE))
		UiText.draw(canvas, words.position + Vector2i(NOTE_PAD, 1), trial, UiText.DIM)
	if inventory == null:
		return
	var view: Vector2i = view_size()
	var count: int = inventory.size() if open else inventory.hotbar_size
	for i: int in count:
		var o: Vector2i = slot_origin(i, inventory.hotbar_size, view)
		var shown: ItemStack = stack_shown(i)
		_draw_slot(o, shown, i == inventory.selected)
		if chest.ribboned(shown):
			draw_ribbon(canvas, o)
		if not vow_mark(shown).is_empty():
			draw_breaks(canvas, o)
	for i: int in better_slots():
		if stack_shown(i) != null:
			ShopPanel.draw_better(canvas, slot_origin(i, inventory.hotbar_size, view))
	if open or Gear.frailest(inventory) != null:
		_draw_armor_slot(armor_slot_origin(inventory.hotbar_size, view))
	_draw_turn_hint()


## What slot `i` of the bag is drawn with: what it holds, but for what is still on its way there (MadeView).
func stack_shown(i: int) -> ItemStack:
	var s: ItemStack = inventory.stack_at(i)
	var had: int = made.waiting(i, s)
	if had <= 0:
		return null if had == 0 else s
	var was: ItemStack = s.copy()
	was.count = had
	return was


## Where the trial's words stand in a view of `view` px: the bottom left corner.
static func trial_rect(words: String, view: Vector2i) -> Rect2i:
	return Rect2i(0, view.y - UiText.LINE - 1, UiText.width(words) + 2 * NOTE_PAD, UiText.LINE + 1)


## The open bag's slots with gear better than what the player wears or fights with (the merchant's green arrow), but for what breaks his vow. None while
## it is shut: the hotbar is looked at in a fight.
func better_slots() -> Array[int]:
	if not open or inventory == null or player == null or not is_instance_valid(player):
		return []
	return Gear.bettering(inventory, player.class_id()).filter(func(i: int) -> bool: return not vow_against(inventory.stack_at(i)))


## M7a: top-left of the armour slot (left of the hotbar's first slot, ARMOR_GAP apart).
static func armor_slot_origin(hotbar: int, view: Vector2i) -> Vector2i:
	return slot_origin(0, hotbar, view) - Vector2i(ARMOR_GAP + SLOT, 0)


## M9a: top-left of skill slot `slot` (Skills.Slot: 1 2 3 R from the left), SKILL_GAP right of the hotbar's last slot.
static func skill_slot_origin(slot: int, hotbar: int, view: Vector2i) -> Vector2i:
	return skill_slot_rect(slot, hotbar, view).position


static func skill_slot_rect(slot: int, hotbar: int, view: Vector2i) -> Rect2i:
	if SkillRow.on():
		return SkillRow.slot_rect(slot, hotbar, view)
	var last: Vector2i = slot_origin(hotbar - 1, hotbar, view)
	return Rect2i(last.x + SLOT + SKILL_GAP + slot * (SLOT + GAP), last.y, SLOT, SLOT)


## The top-left of the drink key's slot (heal_shown), SKILL_GAP right of the skill row.
static func heal_slot_origin(hotbar: int, view: Vector2i) -> Vector2i:
	return heal_slot_rect(hotbar, view).position


static func heal_slot_rect(hotbar: int, view: Vector2i) -> Rect2i:
	if SkillRow.on():
		return SkillRow.heal_rect(hotbar, view)
	return Rect2i(skill_slot_origin(SkillState.SLOT_COUNT - 1, hotbar, view) + Vector2i(SLOT + SKILL_GAP, 0), Vector2i(SLOT, SLOT))


## The top of all that stands there, the bar's frame or the slots' (wide key names stand over it: skill_text_lift).
static func skill_row_top(hotbar: int, view: Vector2i) -> int:
	return (skill_slot_origin(0, hotbar, view) if SkillRow.on() else skill_bar_rect(hotbar, view).position).y - 1


## Where the bars at the top left begin, and where they and the hour's mark end: no note's plate comes nearer the left.
static func bars_at() -> Vector2i:
	return BAR_AT + (Vector2i(SkillRow.BARS_IN, 0) if SkillRow.on() else Vector2i.ZERO)


static func bars_end() -> int:
	if SkillRow.on():
		return SkillRow.DIAL.end.x + 2
	return bars_at().x + HP_BAR.x + 4 + TIME_MARK + 2


## M9a: the resource bar's inside (its 1 px dark frame around it): over the skill row, one px in from its ends; in the turned look under the breath's.
static func skill_bar_rect(hotbar: int, view: Vector2i) -> Rect2i:
	if SkillRow.on():
		return SkillRow.METER
	var o: Vector2i = skill_slot_origin(0, hotbar, view)
	var w: int = SkillState.SLOT_COUNT * SLOT + (SkillState.SLOT_COUNT - 1) * GAP
	return Rect2i(Vector2i(o.x + 1, o.y - SKILL_BAR_GAP - 1 - SKILL_BAR_H), Vector2i(w - 2, SKILL_BAR_H))


## What the slots at the picture's bottom cover, the hotbar's, the skills' with their bar and the drink key's: down to the edge (ShotMarks).
static func bar_covers(hotbar: int, view: Vector2i) -> Rect2:
	var from: Vector2i = slot_origin(0, hotbar, view)
	var top: int = skill_row_top(hotbar, view)
	return Rect2(from.x, top, heal_slot_rect(hotbar, view).end.x - from.x, view.y - top)


## M9a: how many herb pips fit the bar.
static func skill_pips(hotbar: int, view: Vector2i) -> int:
	return (skill_bar_rect(hotbar, view).size.x + SKILL_PIP_GAP) / (SKILL_PIP.x + SKILL_PIP_GAP)


## M9a: the x (from the bar's left) of the mark of the signature's cost on a bar `w` px wide for a meter of `cap`.
static func skill_cost_x(cost: int, cap: int, w: int) -> int:
	return clampi(ceili(float(cost) * w / maxi(cap, 1)) - 1, 0, w - 1)


## The way from the mark of `class_id`'s signature cost on the bar (the herbalist's: under the last herb it takes) to the signature's slot: down, along
## between the bar and the slots, and into the slot's edge. The mark alone said to nobody whose it was (judges: docs/design/art.md). Empty: no cost.
static func skill_cost_way(class_id: String, hotbar: int, view: Vector2i) -> Array[Rect2i]:
	var cost: int = Skills.signature_cost(class_id)
	if cost <= 0:
		return []
	var bar: Rect2i = skill_bar_rect(hotbar, view)
	var slot: Vector2i = skill_slot_origin(Skills.Slot.SIGNATURE, hotbar, view)
	var cap: int = Skills.resource_cap(class_id)
	var from: Vector2i = bar.position + (Vector2i(skill_cost_x(cost, cap, bar.size.x), 0) if cap > 0
		else Vector2i((cost - 1) * (SKILL_PIP.x + SKILL_PIP_GAP) + SKILL_PIP.x / 2, bar.size.y))
	var to: int = slot.x + SLOT / 2
	return [Rect2i(from, Vector2i(1, slot.y - 1 - from.y)), Rect2i(mini(from.x, to), slot.y - 2, absi(to - from.x) + 1, 1), Rect2i(to, slot.y - 2, 1, 3)]


## It: ivory, and gold once the signature can be paid. Its dark bed is drawn before the slots (_draw_skill_row): R's flash goes over that.
func _draw_cost_way(way: Array[Rect2i]) -> void:
	if way.is_empty():
		return
	canvas.draw_rect(Rect2(way[0].grow_individual(1, 0, 1, 0)), FRAME_DARK)
	for part: Rect2i in way:
		canvas.draw_rect(Rect2(part), SELECT if Skills.can_spend_signature(player) else SKILL_COST_MARK)


## M9a: the skill row (see the class comment).
func _draw_skill_row() -> void:
	if player == null or not is_instance_valid(player) or not player.skills_on:
		return
	var view: Vector2i = view_size()
	var hotbar: int = inventory.hotbar_size if inventory != null else Config.HOTBAR_SLOTS
	if SkillRow.on():
		_draw_skills_apart(hotbar, view)
		_draw_meter()
		return
	var class_id: String = player.class_id()
	var way: Array[Rect2i] = skill_cost_way(class_id, hotbar, view)
	if not way.is_empty():
		canvas.draw_rect(Rect2(way[1].grow_individual(1, 0, 1, 1)), FRAME_DARK)  # over it lies the bar's own frame, and a thief's husk round that
	for slot: int in SkillState.SLOT_COUNT:
		var o: Vector2i = skill_slot_origin(slot, hotbar, view)
		var r: Rect2i = Rect2i(o, Vector2i(SLOT, SLOT))
		var skill: StringName = Skills.slot_skill(player, slot)
		var locked: bool = skill.is_empty()
		canvas.draw_rect(Rect2(r), SKILL_LOCKED_FILL if locked else FILL)
		_frame(r, FRAME_DARK)  # 2-3: a refusal is the line over the row now (_draw_skill_text), not a red frame
		_frame(r.grow(-1), FRAME)
		var tex: Texture2D = SkillIcons.lock_texture() if locked else SkillIcons.texture_for(skill)
		canvas.draw_texture(tex, Vector2(o + Vector2i(1, 1)),
			Color(1, 1, 1, SKILL_DIM_ALPHA) if locked or (slot < _skill_dims.size() and _skill_dims[slot]) else Color.WHITE)  # playtest 12-11
		var rows: int = skill_veil_rows(player, slot)
		if rows > 0:
			var veil: Rect2i = Rect2i(o + SKILL_INNER.position, Vector2i(SKILL_INNER.size.x, rows))
			canvas.draw_rect(Rect2(veil), SKILL_VEIL)
			canvas.draw_rect(Rect2(Vector2(veil.position.x, veil.end.y - 1), Vector2(veil.size.x, 1)), SKILL_SWEEP)
		if Time.get_ticks_msec() < _flash_until[slot]:
			if slot == Skills.Slot.SIGNATURE:
				_frame(r.grow(1), SELECT)  # playtest 12-11: it has come ready
			else:
				_frame(r, skill_back)
		if slot == _skill_waiting:
			_frame(r, SELECT)  # its key is taken: it goes when the action playing is over
		if not locked:  # bright and with its key a lock was a skill that looks like one (judges: docs/design/art.md)
			_draw_key_small(o, skill_key_small(skill_key_name(slot)))
	var plates: Array[Rect2i] = skill_key_plates(hotbar, view)
	for slot: int in plates.size():
		if plates[slot].has_area() and not Skills.slot_skill(player, slot).is_empty():
			_draw_key_plate(plates[slot], skill_key_shown(slot))
	var bar: Rect2i = skill_bar_rect(hotbar, view)
	var colour: Color = RESOURCE_COLOURS.get(class_id, SKILL_COST_MARK)
	var cap: int = Skills.resource_cap(class_id)
	if cap > 0:
		_bar(bar.position, bar.size, float(player.skills.resource) / cap, colour, FILL)
		var gone: float = clampf(float(_run_broke_until - Time.get_ticks_msec()) / RUN_BROKE_MS, 0.0, 1.0)
		if gone > 0.0:
			var kept: int = ceili(float(player.skills.resource) / cap * bar.size.x)
			canvas.draw_rect(Rect2(bar.position.x + kept, bar.position.y - 1, ceili(float(_run_broke) / cap * bar.size.x) - kept, bar.size.y + 2),
				Color(SKILL_TEXT_REFUSED, gone))
		if player.skills.husk > 0 or Time.get_ticks_msec() < _husk_struck_until:
			var round_it: Rect2i = bar.grow(1)
			_frame(round_it, HUSK_FRAME if player.skills.husk > 0 else SELECT)
			if player.skills.husk > 0:
				var left: int = ceili(float(player.skills.husk) / Skills.num_i(Thief.HUSK, "husk_ticks") * round_it.size.x)
				canvas.draw_rect(Rect2(round_it.position.x + left, round_it.position.y, round_it.size.x - left, 1), FRAME_DARK)
		if player.skills.dashed > 0:  # a thief's next blade: what it would add shows ahead of the run
			var at: int = ceili(float(player.skills.resource) / cap * bar.size.x)
			var next: int = mini(ceili(float(player.skills.resource + Thief.next_adds(player.skills)) / cap * bar.size.x), bar.size.x)
			canvas.draw_rect(Rect2(bar.position.x + at, bar.position.y, next - at, bar.size.y), Color(colour, NEXT_ALPHA))
		_draw_cost_way(way)
		return
	# The herbalist: one pip per healing herb carried (the bar's frame, the pips lit from the left).
	canvas.draw_rect(Rect2(bar.grow(1)), FRAME_DARK)
	var have: int = Skills.resource_of(player)
	for i: int in skill_pips(hotbar, view):
		var at: Vector2 = Vector2(bar.position.x + i * (SKILL_PIP.x + SKILL_PIP_GAP), bar.position.y)
		canvas.draw_rect(Rect2(at, Vector2(SKILL_PIP)), colour if i < have else FILL)
	_draw_cost_way(way)


## The drink key's slot (heal_shown): the potion it takes next, what is left of all of them, over the cap of its key.
func _draw_heal_slot() -> void:
	if not heal_shown():
		return
	var view: Vector2i = view_size()
	var r: Rect2i = heal_slot_rect(inventory.hotbar_size, view)
	var o: Vector2i = r.position
	var next: ItemStack = heal_next()
	var dry: bool = _dry_step() % 2 == 1
	if SkillRow.on():
		SkillRow.frame(canvas, r, DUR_LOW if dry else SELECT if player.waits_to_drink() else FRAME, DUR_LOW if dry else FRAME_DARK)
		o += SkillRow.ICON_AT - Vector2i.ONE  # as a slot whose picture is there
	else:
		canvas.draw_rect(Rect2(r), FILL)
		_frame(r, DUR_LOW if dry else SELECT if player.waits_to_drink() else FRAME_DARK)
		_frame(r.grow(-1), DUR_LOW if dry else FRAME)
	canvas.draw_texture(ItemIcons.texture_for(HEAL_ITEM), Vector2(o + Vector2i(1, 1)), Color.WHITE if next != null else Color(1, 1, 1, SKILL_DIM_ALPHA))
	if next != null:
		if next.grade == ItemDB.Grade.FINE:
			canvas.draw_rect(Rect2(Vector2(r.position + SkillRow.HEAL_FINE_AT if SkillRow.on() else o + Vector2i(2, 2)), Vector2(2, 2)), FINE_MARK)
		draw_count(canvas, Potions.heal_count(inventory), r.position + SkillRow.HEAL_COUNT_AT if SkillRow.on() else o + HEAL_COUNT_AT)
		if not vow_mark(next).is_empty():
			draw_breaks(canvas, o - Vector2i(SkillRow.BREAKS_LEFT if SkillRow.on() else 0, 0))
	if not SkillRow.on():
		_draw_key_small(o, skill_key_small(key_name(HEAL_ACTION)))
	var plate: Rect2i = heal_key_plate(inventory.hotbar_size, view)
	if plate.has_area():
		_draw_key_plate(plate, skill_key_text(key_name(HEAL_ACTION)))


## The skills in the turned look (SkillRow): R's frame is ivory once it can be paid.
func _draw_skills_apart(hotbar: int, view: Vector2i) -> void:
	var now: int = Time.get_ticks_msec()
	var paid: bool = Skills.can_spend_signature(player)
	var keys: Array[Rect2i] = SkillRow.keys(hotbar, view)
	for slot: int in SkillState.SLOT_COUNT:
		var r: Rect2i = SkillRow.slot_rect(slot, hotbar, view)
		var skill: StringName = Skills.slot_skill(player, slot)
		var signature: bool = slot == Skills.Slot.SIGNATURE
		var flashes: bool = now < _flash_until[slot]
		if flashes and signature:
			SkillRow.plate(canvas, r.grow(2), SELECT, SkillRow.CUT + 1)
		SkillRow.frame(canvas, r, SELECT if slot == _skill_waiting else skill_back if flashes and not signature else DIGIT if signature and paid else FRAME)
		var dim: bool = skill.is_empty() or (slot < _skill_dims.size() and _skill_dims[slot])
		canvas.draw_texture(SkillIcons.lock_texture() if skill.is_empty() else SkillIcons.texture_for(skill), Vector2(r.position + SkillRow.ICON_AT),
			Color(1, 1, 1, SKILL_DIM_ALPHA) if dim else Color.WHITE)
		var rows: int = skill_veil_rows(player, slot, SkillRow.ICON)
		if rows > 0:
			var veil: Rect2i = Rect2i(r.position + SkillRow.ICON_AT, Vector2i(SkillRow.ICON, rows))
			canvas.draw_rect(Rect2(veil), SKILL_VEIL)
			canvas.draw_rect(Rect2(veil.position.x, veil.end.y - 1, veil.size.x, 1), SKILL_SWEEP)
		if not skill.is_empty():
			_draw_key_plate(keys[slot], skill_key_shown(slot), SkillRow.KEY_SHORT if signature and not paid else DIGIT)


## What R is paid from, there: the class's bar, or the healing herbs carried, one leaf each.
func _draw_meter() -> void:
	var class_id: String = player.class_id()
	if Skills.signature_cost(class_id) <= 0:
		return
	var r: Rect2i = SkillRow.METER
	var paid: bool = Skills.can_spend_signature(player)
	var whole: Color = RESOURCE_COLOURS.get(class_id, SKILL_COST_MARK)
	var colour: Color = whole if paid else whole.darkened(SkillRow.SHORT_BY)
	var cap: int = Skills.resource_cap(class_id)
	var have: int = Skills.resource_of(player)
	var now: int = Time.get_ticks_msec()
	canvas.draw_rect(Rect2(r.grow(1)), FRAME_DARK)
	canvas.draw_rect(Rect2(r), SkillRow.TROUGH)
	if SkillRow.MARKS.has(class_id):
		SkillRow.dots(canvas, SkillRow.MARKS[class_id], Vector2i(BAR_AT.x + 1, r.position.y + 1), whole)
	if cap <= 0:
		for i: int in r.size.x / SkillRow.LEAF_STEP:
			SkillRow.dots(canvas, SkillRow.LEAF, r.position + Vector2i(i * SkillRow.LEAF_STEP, 0), colour if i < have else SkillRow.LEAF_NONE, false)
	else:
		var to: Callable = func(n: int) -> int: return clampi(ceili(float(n) / cap * r.size.x), 0, r.size.x)
		var kept: int = to.call(have)
		var part: Callable = func(from: int, end: int, of: Color) -> void:
			if end > from:
				canvas.draw_rect(Rect2(r.position.x + from, r.position.y, end - from, r.size.y), of)
		part.call(0, kept, colour)
		canvas.draw_rect(Rect2(r.position.x, r.end.y - 1, kept, 1), colour.darkened(SkillRow.SHORT_BY))
		if player.skills.dashed > 0:  # a thief's next blade: what it would add shows ahead of the run
			part.call(kept, to.call(have + Thief.next_adds(player.skills)), Color(whole, NEXT_ALPHA))
		if now < _run_broke_until:
			part.call(kept, to.call(_run_broke), Color(SKILL_TEXT_REFUSED, float(_run_broke_until - now) / RUN_BROKE_MS))
		if player.skills.husk > 0 or now < _husk_struck_until:
			var round_it: Rect2i = r.grow(1)
			_frame(round_it, HUSK_FRAME if player.skills.husk > 0 else SELECT)
			if player.skills.husk > 0:
				var left: int = ceili(float(player.skills.husk) / Skills.num_i(Thief.HUSK, "husk_ticks") * round_it.size.x)
				canvas.draw_rect(Rect2(round_it.position.x + left, round_it.position.y, round_it.size.x - left, 1), FRAME_DARK)
	var x: int = SkillRow.cost_x(class_id)
	var key: Rect2i = SkillRow.cost_key(class_id)
	canvas.draw_rect(Rect2(x - 1, r.position.y, 3, key.position.y - r.position.y), FRAME_DARK)
	canvas.draw_rect(Rect2(x, r.position.y, 1, key.position.y - r.position.y), SELECT if paid else SKILL_COST_MARK)
	_draw_key_plate(key, skill_key_shown(Skills.Slot.SIGNATURE), DIGIT if paid else SkillRow.KEY_SHORT)


## The key `text` of the skill slot at `o` on a cap over the slot's lower edge ("": it stands above the slot, _draw_key_plate). In the corner and bare, as it
## was, it was a stack's count to who saw it first: "one fire arrow left".
func _draw_key_small(o: Vector2i, text: String) -> void:
	if text.is_empty():
		return
	var cap: Rect2i = skill_key_cap(o, text)
	_draw_key_cap(cap)
	for i: int in text.length():
		for k: int in 15:
			if _key_dot(text[i], k):
				canvas.draw_rect(Rect2(Vector2(cap.position + Vector2i(1 + 4 * i + k % 3, 1 + k / 3)), Vector2.ONE), FRAME_DARK)


static func _key_dot(sign_: String, k: int) -> bool:
	return str(DIGITS[sign_.to_int()][k / 3])[k % 3] == "1" if sign_.is_valid_int() else SkillIcons.KEY_GLYPHS[sign_][k] == "1"


## 2-2: the whole name (playtest2 menus-5b) of a key that does not go on a cap, over the slot.
func _draw_key_plate(plate: Rect2i, text: String, face: Color = DIGIT) -> void:
	_draw_key_cap(plate, face)
	canvas.draw_string(UiText.FONT, Vector2(plate.position.x + (plate.size.x - UiText.width(text) + 1) / 2, plate.end.y - 1), Pad.words(text), HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.SIZE, FRAME_DARK)


## A key as it lies on a keyboard: pale, its near side darker, a dark edge round it.
func _draw_key_cap(cap: Rect2i, face: Color = DIGIT) -> void:
	canvas.draw_rect(Rect2(cap.grow(1)), FRAME_DARK)
	canvas.draw_rect(Rect2(cap), face)
	canvas.draw_rect(Rect2(cap.position.x, cap.end.y - 1, cap.size.x, 1), KEY_SIDE if face == DIGIT else face.darkened(SkillRow.SHORT_BY))


## How high a small cap is, how far it hangs out under its slot (px; the dark edge comes on top: BOTTOM), and how many letters go on one: two such
## side by side are a px apart. PROVISIONAL (judges; by eye).
const KEY_CAP_H: int = 7
const KEY_HANGS: int = 2
const KEY_LETTERS: int = 4
const KEY_SIDE: Color = Color8(0xa8, 0x98, 0x7c)
## R84 (사람이 정함: names were cut, 숫4 -> 숫, Caps -> Ca, PgUp and PgDn both Pg): a name that goes on no small cap (in Korean, or longer) stands whole on one
## above the slot, centred on it and over the resource bar, up to this wide; only a name wider than that is cut. Two such side by side would run into each
## other: the second stands a row higher (skill_key_plates).
const SKILL_KEY_OUT_MAX_W: int = SLOT + 2 * SKILL_GAP    # Space, the widest common one, is 29
## The plate's rows above the baseline (Galmuri9's tallest glyphs, 9 px, and 2 px margin).
const SKILL_KEY_PLATE_UP: int = 11


## The name of skill slot `slot`'s key (GameSettings.action_label), whole: the names that begin alike keep what tells them apart (마우스 8 and 9, the cross's four).
static func skill_key_name(slot: int) -> String:
	return key_name(SKILL_ACTIONS[slot])


## The cross's four are their arrows, which go on a small cap.
static func key_name(action: StringName) -> String:
	var text: String = GameSettings.action_label(action).replace("마우스 ", "마")
	return CROSS_SIGNS.get(text, text)


## It as it is shown.
static func skill_key_shown(slot: int) -> String:
	return skill_key_text(skill_key_name(slot))


## The key's name whole, or (R84) its longest start that fits SKILL_KEY_OUT_MAX_W.
static func skill_key_text(label: String) -> String:
	var n: int = label.length()
	while n > 1 and UiText.width(label.left(n)) > SKILL_KEY_OUT_MAX_W:
		n -= 1
	return label.left(n)


## What stands on the small cap for the key `text` (its whole name: HomePage cut would be Home, another key): it in capitals, or "" when it does not go on one.
static func skill_key_small(text: String) -> String:
	var small: String = text.to_upper()
	if small.length() > KEY_LETTERS:
		return ""
	for sign_: String in small:
		if not sign_.is_valid_int() and not SkillIcons.KEY_GLYPHS.has(sign_):
			return ""
	return small


## The small cap with `small` of the slot at `o`: over the middle of the slot's lower edge.
static func skill_key_cap(o: Vector2i, small: String) -> Rect2i:
	var w: int = 4 * small.length() + 1
	return Rect2i(o + Vector2i((SLOT - w) / 2, SLOT + KEY_HANGS - KEY_CAP_H), Vector2i(w, KEY_CAP_H))


## The cap for the key's name `text` over the slot at `o`: over the resource bar's frame (the bar went through it).
static func skill_key_plate(o: Vector2i, text: String) -> Rect2i:
	var at: Vector2i = Vector2i(UiText.width(text) + 2, SKILL_KEY_PLATE_UP + 1)
	return Rect2i(o + Vector2i((SLOT - at.x) / 2, -at.y - SKILL_BAR_GAP - SKILL_BAR_H - 2), at)


## Those over the skill row by slot (no area: that slot's is a small one): one that would run into the one before it stands a row higher.
static func skill_key_plates(hotbar: int, view: Vector2i) -> Array[Rect2i]:
	if SkillRow.on():
		return SkillRow.keys(hotbar, view)
	var out: Array[Rect2i] = []
	for slot: int in SkillState.SLOT_COUNT:
		var text: String = skill_key_shown(slot)
		var plate: Rect2i = Rect2i()
		if not text.is_empty() and skill_key_small(skill_key_name(slot)).is_empty():
			plate = skill_key_plate(skill_slot_origin(slot, hotbar, view), text)
		if plate.has_area() and slot > 0 and out[slot - 1].has_area() and out[slot - 1].grow(1).intersects(plate):
			plate.position.y -= plate.size.y + 1    # their dark edges one line
		out.append(plate)
	return out


## The same over the drink key's slot (no area: it is on a small one), a row higher where it would run into the signature's.
static func heal_key_plate(hotbar: int, view: Vector2i) -> Rect2i:
	var name_: String = key_name(HEAL_ACTION)
	if SkillRow.on():
		return SkillRow.heal_key(skill_key_text(name_), hotbar, view)
	if name_.is_empty() or not skill_key_small(name_).is_empty():
		return Rect2i()
	var plate: Rect2i = skill_key_plate(heal_slot_origin(hotbar, view), skill_key_text(name_))
	var beside: Rect2i = skill_key_plates(hotbar, view)[-1]
	if beside.has_area() and beside.grow(1).intersects(plate):
		plate.position.y = beside.position.y - plate.size.y - 1
	return plate


## How much higher the row's line of words stands over such plates.
static func skill_text_lift(hotbar: int, view: Vector2i) -> int:
	var top: int = skill_text_at(hotbar, view).y + UiText.LINE + SKILL_TEXT_GAP
	var least: int = top
	var plates: Array[Rect2i] = skill_key_plates(hotbar, view)
	plates.append(heal_key_plate(hotbar, view))
	for plate: Rect2i in plates:
		if plate.has_area():
			least = mini(least, plate.position.y)
	return top - least


## M7a: the armour slot: of what is worn slot_piece (and its bar), else a dim armour outline.
func _draw_armor_slot(o: Vector2i) -> void:
	var r: Rect2i = Rect2i(o, Vector2i(SLOT, SLOT))
	canvas.draw_rect(Rect2(r), FILL)
	_frame(r, FRAME_DARK)
	_frame(r.grow(-1), FRAME)
	var tex: Texture2D = ItemIcons.texture_for(&"armor_t1")
	var on: ItemStack = slot_piece()
	if on == null:
		if tex != null:
			canvas.draw_texture(tex, Vector2(o + Vector2i(1, 1)), ARMOR_EMPTY)
		return
	var icon: Texture2D = ItemIcons.texture_for(on.id)
	if icon != null:
		canvas.draw_texture(icon, Vector2(o + Vector2i(1, 1)))
	if on.worn():
		draw_durability(canvas, o, on.durability, on.max_durability())
	else:
		draw_tempered(canvas, o, on)
	if not vow_mark(on).is_empty():
		draw_breaks(canvas, o)
	if _blinks(on):
		_frame(r, DUR_LOW)
		_frame(r.grow(-1), DUR_LOW)


## M7a: a durability bar on `ci` in the slot at `o` for `left` of `full` points (nothing when full or no durability):
## DUR_SIZE at DUR_AT over the ash black, gold over half, amber over a quarter, rust under; broken = all rust.
static func draw_durability(ci: CanvasItem, o: Vector2i, left: int, full: int) -> void:
	if full <= 0 or left >= full:
		return
	var at: Vector2 = Vector2(o + DUR_AT)
	if left <= 0:
		ci.draw_rect(Rect2(at, Vector2(DUR_SIZE)), DUR_LOW)
		return
	ci.draw_rect(Rect2(at, Vector2(DUR_SIZE)), FRAME_DARK)
	var ratio: float = float(left) / full
	var w: int = clampi(ceili(ratio * DUR_SIZE.x), 1, DUR_SIZE.x)
	var c: Color = DUR_HIGH if ratio > 0.5 else (DUR_MID if ratio > 0.25 else DUR_LOW)
	ci.draw_rect(Rect2(at, Vector2(w, DUR_SIZE.y)), c)


## The uses a whole piece does not wear for (ItemStack.tempered), where its durability bar will be: near white, shorter with each.
static func draw_tempered(ci: CanvasItem, o: Vector2i, s: ItemStack) -> void:
	if s.tempered > 0:
		ci.draw_rect(Rect2(Vector2(o + DUR_AT), Vector2(ceili(float(DUR_SIZE.x) * s.tempered / Config.HAMMER_KEEPS), DUR_SIZE.y)), TEMPERED)


## Playtest 12-11 (together-8): whether view px `point` is on the open bag: its grid (the slots and the gaps between them), the armour slot or
## the worn gear's panel (a click there is no use of what is in hand).
func over_bag(point: Vector2) -> bool:
	if not open or inventory == null:
		return false
	var view: Vector2i = view_size()
	var hb: int = inventory.hotbar_size
	var top_left: Vector2i = Vector2i(slot_origin(0, hb, view).x, slot_origin(inventory.size() - 1, hb, view).y)
	var bottom_right: Vector2i = slot_origin(hb - 1, hb, view) + Vector2i(SLOT, SLOT)
	if Rect2(Rect2i(top_left, bottom_right - top_left)).has_point(point) or worn.visible and Rect2(worn.rect).has_point(point):
		return true
	return Rect2(Rect2i(armor_slot_origin(hb, view), Vector2i(SLOT, SLOT))).has_point(point)


## What a mouse button may be bound to that works with the bag open (Main), and what the player polls (Player.read), which a click on the bag is not.
const BAG_ACTIONS: Array[StringName] = [&"toggle_inventory", &"craft_hand", &"collection", &"hotbar_prev", &"hotbar_next", &"hotbar_swap", &"drop"]
const PRESSES: Array[StringName] = [&"dash", &"skill_1", &"skill_2", &"skill_3", &"skill_signature", &"drink_heal"]


## M7a: a click on the armour slot while the inventory is open takes off the piece it shows, one on a part's slot in the worn gear's panel that one
## (armor_clicked, Main), one on another slot is slot_clicked.
## Playtest 12-11 (together-8): any other mouse button pressed on the open bag (a gap between slots, a right click) is the bag's too: it
## reaches neither the world (Main's demolish) nor, when it is the use button, the held item (Player.take_use). The wheel still turns the hotbar.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover_at(canvas.get_local_mouse_position())  # 2-3
	if not open or inventory == null or not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if not mb.pressed or mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return
	var at: Vector2 = (canvas.make_input_local(mb) as InputEventMouseButton).position
	if not over_bag(at):
		return
	var mine: bool = player != null and is_instance_valid(player)
	var windows: bool = chest.is_open() or shop.is_open()  # which it closes; it would craft, in that one
	if mb.button_index != MOUSE_BUTTON_LEFT and not mb.is_action(&"use_item") and (windows and mb.is_action(&"interact")
			or BAG_ACTIONS.any(func(a: StringName) -> bool: return mb.is_action(a))):
		return  # a side button that opened the bag closes it again, wherever the pointer is
	if mine and PRESSES.any(func(a: StringName) -> bool: return mb.is_action(a)):
		player.take_presses()
	if mb.button_index == MOUSE_BUTTON_LEFT:
		if _part_clicked(at):
			if mine:
				player.take_use()  # this click is the HUD's: it uses nothing the player holds
			get_viewport().set_input_as_handled()
			return
		var i: int = slot_at(at)
		if i >= 0 and (chest.is_open() or shop.is_open() or collection.is_open()):
			return  # the open panel's (a sale, a store), as before
		if i >= 0:
			if mine:
				player.take_use()
			_click_bag(i, mb.shift_pressed)
			get_viewport().set_input_as_handled()
			return
	if mine and (mb.button_index == MOUSE_BUTTON_LEFT or mb.is_action(&"use_item")):
		player.take_use()
	get_viewport().set_input_as_handled()


# --- R89: the controller in an open window (core/pad.gd) ---------------------------------------------------

## The place the controller stands on (view px, NOWHERE: none), framed by _pad_frame; hover_point follows it, so the cards show as under a mouse.
var pad_at: Vector2 = NOWHERE
var _pad_frame: PadFrame = null


## The gold frame round the place the controller stands on, over every window.
class PadFrame:
	extends Control
	var at: Rect2i = Rect2i()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func put(r: Rect2i) -> void:
		visible = r.has_area()
		if at != r:
			at = r
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(at.grow(1)).grow(-0.5), SELECT, false, 1.0)
		draw_rect(Rect2(at.grow(2)).grow(-0.5), FRAME_DARK, false, 1.0)


## What a click can land on in the windows open now, each as its rect (view px).
func pad_targets() -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var view: Vector2i = view_size()
	if collection.is_open():
		for i: int in collection.rows_of(collection.page).size():
			out.append(CollectionPanel.cell_rect(i, view))
		for j: int in collection.pages().size():
			out.append(CollectionPanel.tab_rect(j, view))
		for j: int in CollectionPanel.BENEFIT_LINES:
			out.append(CollectionPanel.benefit_rect(j, view))
		for i: int in (choice.ids.size() if choice.visible else 0):
			out.append(ChoicePanel.row_rect(i, view))
		return out
	if crafting.is_open():
		for i: int in crafting.recipes.size():
			if crafting.in_view(i):
				out.append(crafting.row_rect(i))
	elif chest.is_open() and chest.chest != null:
		for i: int in chest.chest.slots.size():
			out.append(Rect2i(chest.slot_origin(i), Vector2i(SLOT, SLOT)))
	elif shop.is_open():
		for i: int in shop.entries():
			out.append(shop.entry_rect(i))
	if open and inventory != null:
		for i: int in inventory.size():
			out.append(Rect2i(slot_origin(i, inventory.hotbar_size, view), Vector2i(SLOT, SLOT)))
		out.append(Rect2i(armor_slot_origin(inventory.hotbar_size, view), Vector2i(SLOT, SLOT)))
		out.append_array(worn.slots())
		if worn.named().has_area():
			out.append(worn.named())
		if player != null and is_instance_valid(player) and player.skills_on:
			for slot: int in SkillState.SLOT_COUNT:  # to read their cards: a press does nothing
				out.append(skill_slot_rect(slot, inventory.hotbar_size, view))
	return out


## The controller holds an open window: it stands on what it stood on, or (a window just opened, a list that changed) on the window's own first
## place: the selected recipe, offer or entry, else the slot in hand.
func pad_enter() -> void:
	var all: Array[Rect2i] = pad_targets()
	var here: Rect2i = _target_at(all, pad_at)
	if not here.has_area() and not all.is_empty():
		here = all[0]
		if collection.is_open():
			here = all[clampi(collection.selected, 0, all.size() - 1)]
		elif crafting.is_open():
			here = all[clampi(crafting.selected - crafting.first, 0, all.size() - 1)]
		elif not chest.is_open() and not shop.is_open() and inventory != null:
			here = all[clampi(inventory.selected, 0, all.size() - 1)]
		_pad_stand(here)
	if _pad_frame == null:
		_pad_frame = PadFrame.new()
		add_child(_pad_frame)
	_pad_frame.put(here)


func pad_leave() -> void:
	if pad_at == NOWHERE:
		return
	pad_at = NOWHERE
	hover_at(NOWHERE)
	if _pad_frame != null:
		_pad_frame.put(Rect2i())


## To the nearest place in direction `d` (4 ways); past the list's end a crafting list turns on.
func pad_step(d: Vector2i) -> void:
	var all: Array[Rect2i] = pad_targets()
	var from: Rect2i = _target_at(all, pad_at)
	if not from.has_area():
		return
	if crafting.is_open() and d.x == 0 and crafting.row_at(pad_at) >= 0:
		var to: int = crafting.selected + d.y
		if to >= 0 and to < crafting.recipes.size():
			crafting.move_selection(d.y)
			_pad_stand(crafting.row_rect(crafting.selected))
			return
	var next: Rect2i = nearest(all, from, d)
	if next.has_area():
		_pad_stand(next)


## The rect of `all` nearest to `from` going `d`: the one ahead with the least way, a way aside counting double (none: an empty rect).
static func nearest(all: Array[Rect2i], from: Rect2i, d: Vector2i) -> Rect2i:
	var best: Rect2i = Rect2i()
	var least: float = INF
	var c: Vector2 = Rect2(from).get_center()
	for r: Rect2i in all:
		var v: Vector2 = Rect2(r).get_center() - c
		var ahead: float = v.dot(Vector2(d))
		var aside: float = absf(v.dot(Vector2(d.y, d.x)))
		# A wide entry holds the slots over and under it: what overlaps `from` across the way is straight ahead.
		var gap: float = maxf(aside - (r.size.x if d.x == 0 else r.size.y) / 2.0, 0.0)
		if ahead <= 1.0 or r == from or (d.y == 0 and aside > ahead + 1.0):
			continue
		var cost: float = ahead + 2.0 * gap + aside * 0.01
		if cost < least:
			least = cost
			best = r
	return best


static func _target_at(all: Array[Rect2i], point: Vector2) -> Rect2i:
	for r: Rect2i in all:
		if Rect2(r).has_point(point):
			return r
	return Rect2i()


func _pad_stand(r: Rect2i) -> void:
	pad_at = Rect2(r).get_center()
	hover_at(pad_at)
	choice.hovered = choice.at(pad_at) if choice.visible else &""
	if collection.is_open():
		collection.point_at(pad_at)
	if crafting.is_open() and crafting.row_at(pad_at) >= 0:
		crafting.selected = crafting.row_at(pad_at)
		crafting.queue_redraw()
	elif shop.is_open() and shop.entry_at(pad_at) >= 0:
		shop.selected = shop.entry_at(pad_at)
		shop.queue_redraw()
	elif collection.is_open() and collection.entry_at(pad_at) >= 0:
		collection.selected = collection.entry_at(pad_at)
		collection.queue_redraw()
	# _refresh_card takes the pointer off a slot when a selection moved by the keys: this one moved with it
	_selected_seen = Vector2i(crafting.selected, shop.selected)


## A click at `at` on the armour slot or on a part's slot with something on: armor_clicked with the part it takes off. Whether it was one.
func _part_clicked(at: Vector2) -> bool:
	if Rect2(Rect2i(armor_slot_origin(inventory.hotbar_size, view_size()), Vector2i(SLOT, SLOT))).has_point(at):
		var on: ItemStack = slot_piece()
		armor_clicked.emit(Gear.part_of(on.id) if on != null else Gear.PART_TOP)
		return true
	if Rect2(worn.named()).has_point(at):
		name_clicked.emit()
		return true
	var part: int = Gear.PARTS.find(worn.part_at(at))
	if part < 0 or inventory.piece(part) == null:
		return false
	armor_clicked.emit(part)
	return true


## A click there (`shift`: Shift+click), as the windows take the mouse's.
func pad_click(shift: bool) -> void:
	if pad_at != NOWHERE and choice.visible and not choice.at(pad_at).is_empty():
		choice.chosen.emit(choice.at(pad_at))
		return
	if pad_at == NOWHERE:
		return
	if collection.is_open():
		collection.click_at(pad_at)
		return
	if crafting.is_open() and crafting.click_at(pad_at, shift) >= 0:
		return
	if open and inventory != null and _part_clicked(pad_at):  # whatever window is open beside the bag, as the mouse's click
		return
	if chest.is_open():
		chest.click_at(pad_at, shift)
		return
	if shop.is_open():
		shop.click_at(pad_at, shift)
		return
	if not open or inventory == null:
		return
	if slot_at(pad_at) >= 0:
		_click_bag(slot_at(pad_at), shift)


func _click_bag(i: int, shift: bool) -> void:
	var stack: ItemStack = inventory.stack_at(i)
	if shift and stack != null and Gear.is_armor(stack.id):
		wear_clicked.emit(i)
	else:
		slot_clicked.emit(i)


## The controller came to hand or was put down: every text is laid out again (Pad.words, GameSettings.action_label).
func relabel() -> void:
	if Pad.on and pad_at == NOWHERE:
		hover_at(NOWHERE)  # what lay under the mouse
	_shown = ""
	_redraw_soon()
	card.queue_redraw()
	for c: CanvasItem in [crafting, chest, shop, collection] as Array[CanvasItem]:
		c.queue_redraw()


func _draw_slot(o: Vector2i, stack: ItemStack, selected: bool) -> void:
	var r: Rect2i = Rect2i(o, Vector2i(SLOT, SLOT))
	canvas.draw_rect(Rect2(r), FILL)
	_frame(r, SELECT if selected else FRAME_DARK)
	_frame(r.grow(-1), SELECT_INNER if selected else FRAME)
	if stack == null:
		return
	var tex: Texture2D = ItemIcons.texture_for(stack.id)
	if tex != null:
		canvas.draw_texture(tex, Vector2(o + Vector2i(1, 1)))
	if stack.grade == ItemDB.Grade.FINE:
		canvas.draw_rect(Rect2(Vector2(o + Vector2i(2, 2)), Vector2(2, 2)), FINE_MARK)
	if stack.count > 1:
		draw_count(canvas, stack.count, o + Vector2i(SLOT - 3, SLOT - 3))
	if stack.worn():
		draw_durability(canvas, o, stack.durability, stack.max_durability())  # M7a
	else:
		draw_tempered(canvas, o, stack)
	if _blinks(stack):
		_frame(r, DUR_LOW)
		_frame(r.grow(-1), DUR_LOW)


## The stamina bar's colour: whether there is enough for a dash (Player.dash_cost).
func stamina_color() -> Color:
	var enough: bool = player.vitals.stamina >= player.dash_cost()
	if SkillRow.on():
		return SkillRow.BREATH if enough else SkillRow.BREATH_LOW
	return STAMINA_FILL if enough else STAMINA_LOW


## What the fallen player is told under their bars.
func down_help() -> String:
	if down_alone and raising <= 0.0 and player != null and player.vitals.revive_ticks <= 0 and (player.missed_the_dash() or NamesKo.DOWN_HOW.has(player.felled_by)):
		var how: String = NamesKo.DOWN_HOW.get(player.felled_by, NamesKo.DOWN_WAYS.get(player.felled_by, NamesKo.DOWN_DASH))
		return how.format({"dash": GameSettings.action_label(&"dash")})
	return NamesKo.down_line(down_alone, raising > 0.0, player != null and player.vitals.revive_ticks > 0)


## The top of that line in a down block whose first line is at `top`: under its bars, clear of the revive bar's name while that is shown.
static func down_help_y(top: int, risen: bool, gives_up: bool) -> int:
	return top + UiText.LINE + 2 + (DOWN_BAR.y + 3 + REVIVE_GAP + REVIVE_UNDER if risen else 0) + (DOWN_BAR.y + 3 if gives_up else 0) + DOWN_BAR.y + 4


## The one dark plate behind a down block `wide` px wide, from its first line at `top` to its help line at `help_y`.
static func down_plate(top: int, wide: int, help_y: int, view: Vector2i) -> Rect2i:
	return Rect2i((view.x - wide) / 2 - NOTE_PAD, top - PLATE_UP, wide + 2 * NOTE_PAD, help_y - top + PLATE_UP + UiText.LINE)


## M4a: the HP and stamina bars, the down bars, the respawn countdown.
func _draw_vitals() -> void:
	if player == null or not is_instance_valid(player):
		return
	var v: Vitals = player.vitals
	var view: Vector2i = view_size()
	var breath: Vector2i = bars_at() + Vector2i(0, SkillRow.STAMINA_DOWN if SkillRow.on() else HP_BAR.y + 3)
	if SkillRow.on():
		SkillRow.dots(canvas, SkillRow.HEART, BAR_AT + Vector2i(1, 0), SkillRow.HEART_RED)
		SkillRow.dots(canvas, SkillRow.BOLT, Vector2i(BAR_AT.x + 1, breath.y - 1), stamina_color())
	_bar(bars_at(), HP_BAR, float(v.hp) / Config.PLAYER_HP_MAX, HP_FILL, HP_LOST)
	_bar(breath, STAMINA_BAR, float(v.stamina) / Config.STAMINA_MAX, stamina_color(), FILL)
	if Time.get_ticks_msec() < _breathless_until:
		_frame(Rect2i(breath, STAMINA_BAR).grow(1), SKILL_TEXT_REFUSED)
	# M6a: an icon per effect (EffectMarks), its time left as a 1 px bar under it. M10a: the zeal after them. 2-3: its words beside it.
	var kinds: Array[int] = effect_kinds(player)
	for i: int in kinds.size():
		var at: Vector2i = effect_icon_at(i)
		var words: String = effect_words(player, kinds[i])
		canvas.draw_rect(Rect2(effect_plate(i, words)), Color(FILL, REFUSED_PLATE))  # as a note's: they stand over the bare world
		canvas.draw_texture(EffectMarks.texture(kinds[i]), Vector2(at))
		var fill: int = effect_bar(player, kinds[i])
		UiText.draw(canvas, at + Vector2i(EffectMarks.FABLE_SIZE + EFFECT_ICON_GAP, (EffectMarks.FABLE_SIZE - 9) / 2), words)
		canvas.draw_rect(Rect2(Vector2(at + Vector2i(0, EffectMarks.FABLE_SIZE + 1)), Vector2(EffectMarks.FABLE_SIZE, 1)), FRAME_DARK)
		canvas.draw_rect(Rect2(Vector2(at + Vector2i(0, EffectMarks.FABLE_SIZE + 1)), Vector2(fill, 1)), EFFECT_LEFT)
	var its: Array[Array] = signs()
	for i: int in its.size():
		var text: String = its[i][0]
		var color: Color = its[i][1]
		canvas.draw_rect(Rect2(note_plate(sign_at(i, kinds.size()), text, true)), Color(FILL, REFUSED_PLATE))
		UiText.draw(canvas, sign_at(i, kinds.size()), text, color)
	if v.life == Vitals.Life.DOWN:
		# playtest night-7: the line with the seconds left over the bleed bar (it stands between a boss bar and these), the revive bar only
		# while someone fills it, named; under them who could come.
		var help: String = down_help()
		var wide: int = maxi(UiText.width(help), DOWN_BAR.x + 2 * (UiText.width(NamesKo.DOWN_REVIVE) + 3))
		var top: int = DOWN_TOP + (DOWN_BOSS_DROP if boss_ratio >= 0.0 else 0)  # the notes stand under it (notes_at)
		var risen: float = maxf(float(v.revive_ticks) / Config.REVIVE_TICKS, raising)
		var help_y: int = down_help_y(top, risen > 0.0, v.give_up_ticks > 0)
		var says: String = NamesKo.down(player.felled_by, down_seconds(v))
		canvas.draw_rect(Rect2(down_plate(top, maxi(wide, UiText.width(says)), help_y, view)), Color(FILL, REFUSED_PLATE))
		UiText.draw(canvas, Vector2i(view.x / 2, top), says, UiText.INK, 1)
		var at: Vector2i = Vector2i((view.x - DOWN_BAR.x) / 2, top + UiText.LINE + 2)
		_bar(at, DOWN_BAR, 1.0 - float(v.life_ticks) / Config.DOWN_TICKS, BLEED_FILL, FILL)
		if risen > 0.0:
			at.y += DOWN_BAR.y + 3 + REVIVE_GAP
			_bar(at, DOWN_BAR, clampf(risen, 0.0, 1.0), REVIVE_FILL, FILL)
			UiText.draw(canvas, Vector2i(at.x - 3, at.y + DOWN_BAR.y / 2 - 5), NamesKo.DOWN_REVIVE, UiText.GOLD, 2)  # its glyphs' middle
		if v.give_up_ticks > 0:
			at.y += DOWN_BAR.y + 3
			_bar(at, Vector2i(DOWN_BAR.x, 1), float(v.give_up_ticks) / Config.GIVE_UP_HOLD_TICKS, GIVE_UP_FILL, FILL)
		UiText.draw(canvas, Vector2i(view.x / 2, help_y), help, UiText.INK, 1)
	elif v.life == Vitals.Life.DEAD:
		var n: int = respawn_seconds(v)
		var w: int = (str(n).length() * 4 - 1) * COUNT_SCALE
		if not dead_waits:
			_draw_number_scaled(n, Vector2i((view.x - w) / 2, COUNT_TOP), COUNT_SCALE)
		_plated(Vector2i(view.x / 2, COUNT_TOP - UiText.LINE - 3), NamesKo.DEAD_WAITS if dead_waits else NamesKo.DEAD)  # 2-3
		var lines: PackedStringArray = dead_lines()
		for i: int in lines.size():
			_plated(Vector2i(view.x / 2, COUNT_TOP + 5 * COUNT_SCALE + DEAD_BAG_GAP + i * DEAD_ROW), lines[i])


## Under a dead player's count: what the fight took the most by, then that a bag fell (playtest night-6), which is said again once he is up.
func dead_lines() -> PackedStringArray:
	var out: PackedStringArray = []
	if not worst_line().is_empty():
		out.append(worst_line())
	if dead_bag:
		out.append(NamesKo.DEAD_BAG)
	return out


## docs/design/combat.md: what took the most of him in the whole fight (Player.worst), of what the down screen can tell him how to get out of.
func worst_line() -> String:
	if player == null or not is_instance_valid(player) or not NamesKo.DOWN_HOW.has(player.worst):
		return ""
	return NamesKo.DEAD_WORST % [NamesKo.FELLED_BY[player.worst], player.worst_blows]


## `text` in ivory on its own dark plate, its top middle at `at`.
func _plated(at: Vector2i, text: String) -> void:
	canvas.draw_rect(Rect2(mid_plate(at, text)), Color(FILL, REFUSED_PLATE))
	UiText.draw(canvas, at, text, UiText.INK, 1)


## 2-3: the hour's mark right of the HP bar (nothing for -1); in the turned look a dial.
func _draw_time_mark() -> void:
	if time_phase < 0:
		return
	if SkillRow.on():
		SkillRow.dial(canvas, time_phase, float(time_step) / SkillRow.DIAL_STEPS)
		return
	var at: Vector2 = Vector2(BAR_AT + Vector2i(HP_BAR.x + 4, -1))
	var c: Vector2 = at + Vector2(TIME_MARK, TIME_MARK) / 2.0
	var r: float = TIME_MARK / 2.0
	canvas.draw_circle(c + Vector2.ONE, r, FRAME_DARK)
	match time_phase:
		DayClock.Phase.DAY:
			canvas.draw_circle(c, r, TIME_SUN)
		DayClock.Phase.NIGHT:
			canvas.draw_circle(c, r, TIME_MOON)
			canvas.draw_circle(c + Vector2(1.5, -1.0), r - 0.5, FRAME_DARK)
		_:
			var half: PackedVector2Array = []  # the sun on the horizon: its upper half
			for i: int in 9:
				half.append(c + Vector2(r, 0.0).rotated(PI + PI * i / 8.0))
			canvas.draw_colored_polygon(half, TIME_SUN)
			canvas.draw_line(c + Vector2(-r - 1.0, 0.5), c + Vector2(r + 1.0, 0.5), TIME_MOON)


## A bar at `at` of `size` filled `ratio` (0..1) with `fill` over `back`, in a 1 px dark frame.
func _bar(at: Vector2i, size: Vector2i, ratio: float, fill: Color, back: Color) -> void:
	var r: Rect2i = Rect2i(at - Vector2i.ONE, size + Vector2i(2, 2))
	canvas.draw_rect(Rect2(r), FRAME_DARK)
	canvas.draw_rect(Rect2(Vector2(at), Vector2(size)), back)
	var w: int = clampi(ceili(clampf(ratio, 0.0, 1.0) * size.x), 0, size.x)
	if w > 0:
		canvas.draw_rect(Rect2(Vector2(at), Vector2(w, size.y)), fill)


## `n` in the 3x5 digits drawn `zoom` times, top-left at `at`, with a dark shadow.
func _draw_number_scaled(n: int, at: Vector2i, zoom: int) -> void:
	var x: int = at.x
	for ch: String in str(n):
		var rows: Array = DIGITS[ch.to_int()]
		for pass_i: int in 2:
			var color: Color = FRAME_DARK if pass_i == 0 else DIGIT
			var shift: int = zoom / 2 if pass_i == 0 else 0
			for dy: int in 5:
				for dx: int in 3:
					if str(rows[dy])[dx] == "1":
						canvas.draw_rect(Rect2(Vector2(x + dx * zoom + shift, at.y + dy * zoom + shift), Vector2(zoom, zoom)),
							color)
		x += 4 * zoom


## A 1 px frame just inside `r` (whole pixels: four filled strips).
func _frame(r: Rect2i, color: Color) -> void:
	canvas.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), color)
	canvas.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), color)
	canvas.draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 2), color)
	canvas.draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 2), color)


## `n` in the 3x5 digits of `color` on `on`, right-aligned, its bottom-right pixel at `bottom_right`; with `edge` a dark edge all round. A shadow to the
## lower right alone left the digits' gaps to a pale picture under them: a 44 on mushrooms was read as 49, a 48 on ore as 98 (docs/design/art.md).
static func draw_digits(on: CanvasItem, n: int, bottom_right: Vector2i, color: Color = DIGIT, edge: bool = true, times: bool = false) -> void:
	var its: Array[Array] = []
	if times:
		its.append(TIMES)
	for ch: String in str(n):
		its.append(DIGITS[ch.to_int()])
	var from: Vector2i = bottom_right - Vector2i(its.size() * 4 - 2, 4)
	var lit: Array[Vector2] = []
	for i: int in its.size():
		var rows: Array = its[i]
		for dy: int in 5:
			for dx: int in 3:
				if str(rows[dy])[dx] == "1":
					lit.append(Vector2(from + Vector2i(4 * i + dx, dy)))
	if edge:
		for px: Vector2 in lit:
			on.draw_rect(Rect2(px - Vector2.ONE, Vector2(3, 3)), FRAME_DARK)
	for px: Vector2 in lit:
		on.draw_rect(Rect2(px, Vector2.ONE), color)


const TIMES: Array[String] = ["000", "000", "101", "010", "101"]


## How many of a thing there are, at the lower right of its slot: in the turned look with a times sign (four of five judges took the bare count for a key).
static func draw_count(on: CanvasItem, n: int, bottom_right: Vector2i, color: Color = DIGIT) -> void:
	draw_digits(on, n, bottom_right, color, true, SkillRow.on())
