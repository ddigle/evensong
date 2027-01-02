class_name NetBot
extends RefCounted
## Scripted input for the local player (--bot=<script>): tests drive real sessions with it, and a
## human can use it to set a scene up. One command per ";", run on physics ticks:
##   wait:<ticks>                 stand still
##   move:<dx>,<dy>,<ticks>       hold a direction (-1/0/1 per axis) for that many ticks
##   edit:<x>,<y>,<grass|soil>    host only: debug world edit (floor at cell x,y), logged and
##                                replicated like a real edit (late joiners get it)
##   mark:<name>                  write the marker file <net-out>/<net-name>.<name>.marker
##   leave                        client: leave the session (exit 0)
##   close                        M13 review, test only: press the window's close button (Main.request_close: the host's world is saved, a client leaves its
##                                host, then the game quits)
##   stall:<ms>                   test only: block the whole process that long after this tick, in
##                                the process step (NetSession._process): a long frame, the kind
##                                Godot follows with catch-up physics ticks before it polls the network
## M2b (items and actions; the mouse is the aim set here):
##   walkto:<x>,<y>[,<ticks>]     walk to the centre of tile x,y (gives up after <ticks>, default 600)
##   aim:<dx>,<dy> | aim:off      from now on aim at the feet + (dx, dy) px / stop aiming
##   aimat:<x>,<y>                from now on aim at the centre of tile x,y
##   use:<ticks>                  hold the use button (left click) that many ticks, standing
##   pick[:<times>]               press F (pick up from the target tile) on each of the next <times> ticks
##   select:<1..8>                select that hotbar slot (Q / E)
##   drop[:<count>]               debug: drop <count> (default all) of the selected stack on the target tile
##   give:<id>[:<count>[:<grade>]]  debug: items into the inventory (a client asks the host for them)
## M3b (maps; F = pick is also how a bot goes down the entrance or up the stairs):
##   waitmap:<players>,<map>[,<ticks>]  stand still until at least <players> players are on <map>
##                                (surface / dungeon / 0 / 1) as this machine knows it (the session
##                                sets map_counts each tick); gives up after <ticks> (default 1800)
## M4a (offline; M4b: in sessions too):
##   dash:<dx>,<dy>               press Space this tick, holding that direction (0,0 = the facing)
##   hold:<ticks>                 hold F that many ticks, standing (revive a downed player next to you;
##                                while down, give up)
## M4b (the heretics as this machine draws them, `foes`, and the local player's life, `life`, set by the
## session or Main before each step):
##   aimfoe                       from now on aim at the nearest live heretic (none: not aiming; M4-fix: at
##                                the middle of its figure, Combat.body_centre)
##   fight:<ticks>[,<n>[,<px>]]   hold the use button aimed at the nearest live heretic (its middle) while more than n
##                                (default 0) are there, at most that many ticks; with px, walk toward it
##                                while it is farther than px (melee)
##   closein:<px>[,<ticks>]       walk toward the nearest live heretic until within px of it (default 600)
##   waitfoe:<n>[,<ticks>]        stand until at most n live heretics are there (default 1800)
##   waitlife:<alive|down|dead>[,<ticks>]   stand until the local player is that (default 1800)
##   waitdown:<n>[,<ticks>]       stand until at least n players on this map are down (default 1800)
##   walkdown[:<ticks>]           walk next to the nearest downed player (within 12 px; default 600 ticks)
## M6a (offline: Main handles them; M6b: in sessions too, Main through NetSession.bot_ui, a craft becomes a
## CRAFT request and a throw a THROW frame):
##   tab                          press Tab this tick (the crafting panel at a station, else the inventory)
##   craft:<recipe|row>           craft the row of <recipe> (Crafting.Recipe.id) in the open crafting panel, wherever it stands; or row <row> (1 = the top),
##                                whose order goes by the class (Crafting.own_first)
##   throw                        press the skill key 1 this tick (the herbalist throws the selected potion
##                                toward the aim)
## M5c (the fields as this machine's world has them, `world`, set by the session or Main before each step):
##   waitfield:<x>,<y>,<soil|0..4>[,<ticks>]   stand until tile x,y is tilled soil (soil) or holds a crop at that
##                                stage or later, not withered (default 1800 ticks)
## M7a (offline: Main handles them):
##   store:<n>                    click inventory slot <n> (1 = the hotbar's first) of the open chest panel: store it
##   take:<n>                     click chest slot <n> (1 = the top left) of the open chest panel: take it
##   unequip                      click the armour slot (the open inventory): take the worn armour off
## M7b (offline: Main handles it; building is a click with a piece selected = use, a door is F = pick):
##   wreck                        right-click this tick: take the built piece on the target tile down
## M7c (sessions: store / take / unequip go to Main through NetSession.bot_gear and become CHEST / ARMOR requests, wreck a
## DEMOLISH; the world as this machine has it, `world`):
##   waitwall:<x>,<y>,<none|wall|door|open>[,<ticks>]   stand until tile x,y's wall layer holds that (a built stone wall, a
##                                closed door, an open door, nothing; default 1800 ticks). M7-rf: a floor piece is no wall
##                                kind now: waitfloor
##   waitfloor:<x>,<y>,<none|stone>[,<ticks>]   M7-rf: stand until tile x,y's floor piece layer (WorldData.Layer.FLOOR_PIECE)
##                                holds that (a stone floor piece, nothing; under a wall too; default 1800 ticks)
##   heretic:<x>,<y>[,<kind>[:elite]]   test only, offline and the host: a heretic on tile x,y of the local player's map now (2-4a: of that
##                                kind, Config.HERETIC_KINDS, default knife; :elite = an elite)
##   waitat:<x>,<y>[,<ticks>]     stand until another player on this map (as this machine has it, `others`) has its feet
##                                on tile x,y (default 1800 ticks)
##   waitplaced:<x>,<y>,<placeable>[,<ticks>]   stand until tile x,y holds that placeable (WorldData.PLACEABLE_NAMES:
##                                chest, anvil, stump, tree ...; default 1800 ticks)
##   waitchest:<x>,<y>,<item>[,<ticks>]   stand until the chest with a tile at x,y holds that item (default 1800 ticks)
## M8a (offline: Main handles them; the shop panel is open, F at the merchant = pick):
##   buy:<n>                      click entry <n> (1 = the top left, up to Shop.offers().size()) of the open shop panel: buy one
##   sell:<n>[,all]               click inventory slot <n> (1 = the hotbar's first, up to Config.INVENTORY_SLOTS) of the open shop
##                                panel: sell one (all: shift, the whole stack)
## M8b (sessions: buy / sell go to Main through NetSession.bot_shop and become BUY / SELL requests; the shop as this machine's
## world has it, `world`):
##   waitstock:<n>,<left>[,<ticks>]   stand until entry <n> (1 = the top left) of the world's shop has exactly <left> left
##                                (default 1800 ticks)
## M9a (offline: the skill kit is Main's player's; in a session the keys do what they did before M9a, M9c):
##   skill:<1|2|3|r>              press that skill key this tick (1 = identity, 2 = weapon, 3 = choice, r = signature) toward the aim
## M10a (offline: Main handles them; the prayer as this machine has it, `prayer_*`, set by Main before each step):
##   pray                         press F this tick and let go (a tap: pick_up first, then, untaken, the prayer's: start, join,
##                                leave or meditate at the altar)
##   answer:<w|a|s|d>            press that move key this tick (and let go): a prayer answer
##   answer:auto[,<ticks>]        answer every turn of this player right, <ticks> into its window (default
##                                Config.PRAYER_TEST_ANSWER_TICK), until it is out of the prayer
##   waitturn[:<ticks>]           stand until this player's turn opens (default 1800 ticks)
##   waitprayer:<idle|gather|turns>[,<ticks>]   stand until the prayer is in that phase (default 1800 ticks)
## M10b (sessions: `pray` is the F tap Main sends as PRAY; the prayer as this machine has it: the host's, a client's mirror, its own
## turn's window from when its event arrived there):
##   answer:wrong[,<ticks>]       answer every turn of this player with the opposite key, <ticks> into its window, until it is out
##   hurt:<slot>,<amount>         test only, the host: member slot <slot> takes a hit of <amount> now (Player.take_hit: a
##                                participant hit leaves the prayer, the cleric stops it; nothing reaches a praying player inside
##                                the light in the slice)
## M11a (offline: the creatures as Main has them, `prey`, set before each step):
##   aimprey                      from now on aim at the nearest live creature (the middle of its figure; none: not aiming)
##   hunt:<ticks>[,<n>[,<px>]]    hold the use button aimed at the nearest live creature while more than n (default 0) are there, at
##                                most that many ticks; with px, walk toward it while it is farther than px (melee, or to get in range)
##   waitprey:<n>[,<ticks>]       stand until at most n live creatures are there (default 1800 ticks)
##   waitseen:<n>[,<ticks>]       M11c: stand until at least n live creatures are there (default 1800 ticks; a client: in its view)
##   creature:<kind>,<x>,<y>[,<pct>]   test only, offline and (M11c) the host: a creature of that kind on tile x,y of the surface now; with
##                                pct, out of breath at that percent of its HP (it stands until its rest is over or a hit)
## M11b (offline: the rare creatures as Main has them, `rare`, `rare_ready`; M11c: in a session too, as this machine has them):
##   huntrare:<ticks>[,<px>]      shoot (one press every RARE_SHOT_TICKS: an arrow in the air would kill what is nearly caught) at the
##                                nearest live rare creature until a snare could take it, at most that long; with px, walk to it while
##                                it is farther than that
##   huntrefused:<ticks>[,<px>]   (sessions) huntrare by someone who is no archer: go on until this machine has shown a creature refusing a blow
##                                (a shot at one that bolts misses, so a number of shots proves nothing)
##   waitrefused[:<ticks>]        (sessions) stand until this machine has shown that (default 1800 ticks)
##   snare:<ticks>                walk to the nearest rare creature a snare could take and click on it in reach, until none is left
##   collection                   K: open or close the collection panel
##   choose:<n>                   ask the host for the class's n-th choice skill (key 3; Main.choose_request, without the panel)
## M12a (offline: the boss as Main has it, `boss_aim`, `boss_state`, set before each step; a session has no boss until M12c):
##   aimboss                      from now on aim at the boss (the middle of its figure; none or dead: not aiming)
##   bossfight:<ticks>[,<px>]     hold the use button aimed at the boss while it lives, at most that many ticks; with px, walk toward it
##                                while it is farther than px (melee)
##   waitboss:<sleep|awake|phase2|dead>[,<ticks>]   stand until the boss is in that state (default 1800 ticks)
## M12c (sessions too: the boss as this machine has it, the host's fight or a client's mirror; the map as this machine has it, `world`):
##   walkpath:<x>,<y>[,<ticks>]   walk to the centre of tile x,y along the shortest 4-way path of standing tiles on this machine's map
##                                (find_path: walls, faces, placeables and standing pillars in the way; worked out when it starts),
##                                tile centre to tile centre; gives up after <ticks> (default 1800) or when there is no path
## 2-4a (the surface's hour as this machine has it, `day_phase`):
##   waittime:<day|dusk|night|dawn>[,<ticks>]   stand until the surface's clock is in that phase (default 1800 ticks)
## 2-4b (the corruption pools of this machine's map, `world.pools`: the host's arena puts them there, a client's mirror NetCombat._note_pools):
##   aimpool                      from now on aim at the middle of the nearest pool (none: not aiming); a click aims at the tile next to the
##                                feet toward it, and holy water there reaches a pool that close
##   waitpool:<n>[,<ticks>]       stand until at least n pools lie there (n = 0: until none does; default 1800 ticks)
## A finished bot stands still. Its script starts when the host says go (session flags).

## M11b: `snare` clicks this far inside the snare's reach (measured to the figure's middle; its feet are a little farther); `huntrare`
## shoots once in this many ticks (the bow's action and an arrow's flight over its reach).
const SNARE_MARGIN_PX: float = 12.0
const RARE_SHOT_TICKS: int = 100
const OPS: PackedStringArray = ["wait", "move", "edit", "mark", "leave", "stall", "walkto", "aim", "aimat", "use", "pick",
	"select", "drop", "give", "waitmap", "dash", "hold", "aimfoe", "fight", "closein", "waitfoe", "waitlife", "waitdown",
	"walkdown", "tab", "craft", "throw", "waitfield", "store", "take", "unequip", "wreck", "waitwall", "heretic", "waitat",
	"waitplaced", "waitchest", "waitfloor", "buy", "sell", "waitstock", "skill", "pray", "answer", "waitturn", "waitprayer", "hurt",
	"aimprey", "hunt", "waitprey", "creature", "huntrare", "huntrefused", "waitrefused", "snare", "collection", "choose", "waitseen", "aimboss", "bossfight", "waitboss", "walkpath", "waittime",
	"close", "aimpool", "waitpool"]
## M12a: waitboss's states (BossFight's as Main names them: boss_state).
const BOSS_STATES: PackedStringArray = ["sleep", "awake", "phase2", "dead"]
## M7c: waitwall's kinds by name (Walls.KIND_*; M7-rf: "floor" left, a floor piece is waitfloor's).
const WALL_NAMES: Dictionary[String, int] = {"none": Walls.KIND_NONE, "wall": Walls.KIND_STONE, "door": Walls.KIND_DOOR,
	"open": Walls.KIND_DOOR_OPEN}
## Longest stall a script may ask for (a test hook, not a way to hang a session for good).
const MAX_STALL_MS: int = 5000
const WALK_LIMIT_TICKS: int = 600
## M12c: walkpath's default limit, and the most tiles its search looks at (a map of 512 x 512).
const WALKPATH_LIMIT_TICKS: int = 1800
const WALKPATH_SEARCH_MAX: int = 262144
const WAITMAP_LIMIT_TICKS: int = 1800
## walkto stops on an axis within this many px of the target (half a step: 1.2 px per tick).
const ARRIVE_PX: float = 0.6

enum Aiming { NONE, OFFSET, CELL, FOE, PREY, BOSS, POOL }

class Command:
	extends RefCounted
	var op: String = ""
	var dir: Vector2i = Vector2i.ZERO
	var ticks: int = 0
	var cell: Vector2i = Vector2i.ZERO
	var terrain: int = 0
	var name: String = ""
	var stall_ms: int = 0
	var offset: Vector2 = Vector2.ZERO
	var aiming: int = Aiming.NONE
	var slot: int = 0
	var count: int = 0
	var item: StringName = &""
	var grade: int = -1
	var map: int = 0


## What the bot does this tick.
class Action:
	extends RefCounted
	var dir: Vector2i = Vector2i.ZERO
	var edit: Command
	var mark: String = ""
	var leave: bool = false
	## M13 review, test only: the window's close button pressed this tick (Main.request_close through NetSession.bot_close).
	var close: bool = false
	## Test only: block the process this long after the tick (NetSession._process).
	var stall_ms: int = 0
	## M2b: where the mouse is (world px) and whether the player aims; the use button.
	var mouse: Vector2 = Vector2.ZERO
	var aiming: bool = false
	var use_pressed: bool = false
	var use_held: bool = false
	var far: bool = false  ## that press throws the torch in hand (Player.throws_far)
	var strolls: bool = false  ## walks (Player.strolls)
	## M2b: a request this tick (op and fields; PICKUP / DROP get the target tile when the frame is built).
	var op: NetProtocol.InputFrame
	## M4a: Space this tick, F held.
	var dash: bool = false
	var interact: bool = false
	## M6a: Tab this tick, a crafting panel row to craft (0-based, -1 = none), the skill key 1 this tick.
	var tab: bool = false
	var craft_row: int = -1
	## The same by the recipe's id (Main.bot_row).
	var craft: StringName = &""
	var skill: bool = false
	## The drink key this tick (● R124).
	var drink: bool = false
	## M7a: a chest panel click this tick (0-based inventory / chest slot, -1 = none), the armour slot clicked.
	var store_slot: int = -1
	var take_slot: int = -1
	var unequip: bool = false
	## M7b: right-click this tick (take a built piece down).
	var demolish: bool = false
	## M7c (test only): put a heretic on this tile of the local player's map this tick (Vector2i, or null).
	var heretic: Variant = null
	## 2-4a: of this kind, an elite.
	var heretic_kind: StringName = HereticSim.KNIFE
	var heretic_elite: bool = false
	## M8a: a shop panel click this tick: an entry to buy (0-based, -1 = none), an inventory slot to sell (-1 = none) and whether
	## the whole stack (shift).
	var buy_entry: int = -1
	var sell_slot: int = -1
	var sell_all: bool = false
	## M9a: a skill key 2 / 3 / R this tick (Skills.Slot, -1 = none; key 1 is `skill`, as M6a's throw).
	var skill_slot: int = -1
	## M10a: F pressed and let go this tick (a tap: Main.pick_up, then the prayer's).
	var f_tap: bool = false
	## M10b (test only, the host): member slot `hurt_slot` takes a hit of `hurt_amount` this tick (-1 = none).
	var hurt_slot: int = -1
	var hurt_amount: int = 0
	## M11a (test only, offline): a creature of this kind goes down on this tile this tick (&"" = none).
	var creature: StringName = &""
	var creature_cell: Vector2i = Vector2i.ZERO
	var creature_pct: int = 0
	## M11b: K pressed this tick (Main.toggle_collection).
	var collection: bool = false
	var choose: int = -1


var commands: Array[Command] = []
## M3b: players per map as this machine knows it (set by the session before each step; waitmap).
var map_counts: Dictionary[int, int] = {}
## M4b: the live heretics' feet as this machine draws them, and the local player's life (Vitals.Life).
var foes: Array[Vector2] = []
var life: int = Vitals.Life.ALIVE
## M4b: where the players on this map that are down lie, as this machine knows it.
var downed: Array[Vector2] = []
## M5c: the local player's map's world as this machine has it (waitfield).
var world: WorldData
## M7c: the other players' feet on the local player's map as this machine has them (waitat).
var others: Array[Vector2] = []
## M10a: the prayer as this machine has it (Main sets it before each step): its phase (Prayer.Phase), whether the local player
## is in it, the direction its open turn wants (-1 = none) and the window tick this step's keys are judged at.
var prayer_phase: int = 0
var prayer_member: bool = false
var prayer_dir: int = -1
var prayer_window: int = 0
## M11a: the live creatures on this map as Main has them: the middle of each figure (Creatures.aim_point).
var prey: Array[Vector2] = []
## M11b: the live rare creatures among them, and whether a snare could take each now.
var rare: Array[Vector2] = []
var rare_ready: Array[bool] = []
## Sessions: how often this machine showed a creature refusing a blow so far (the host: every refused blow).
var rare_refused: int = 0
## M12a: the boss's aim point while it lives (null: no boss or dead) and its state (BOSS_STATES; "" = none), as Main has them.
var boss_aim: Variant = null
var boss_state: String = ""
## 2-4a: the surface's phase (DayClock.Phase, -1 = none known) as this machine has it (waittime).
var day_phase: int = -1
## walkdown stops this near a downed player (well inside Config.REVIVE_REACH_PX).
const DOWN_NEAR_PX: float = 12.0
var index: int = 0
var finished: bool = false
var _left: int = -1
var _aiming: int = Aiming.NONE
var _aim: Vector2 = Vector2.ZERO
var _held_last: bool = false
## M12c: walkpath's tiles still to walk.
var _path: Array[Vector2i] = []


## Parses `text`; returns "" or the first error.
func parse(text: String) -> String:
	commands.clear()
	index = 0
	_left = -1
	_path.clear()
	finished = false
	_aiming = Aiming.NONE
	for part: String in text.split(";", false):
		var item: String = part.strip_edges()
		if item.is_empty():
			continue
		var colon: int = item.find(":")
		var c: Command = Command.new()
		c.op = item if colon < 0 else item.substr(0, colon)
		var args: PackedStringArray = PackedStringArray() if colon < 0 else item.substr(colon + 1).split(",")
		var error: String = _fill(c, args)
		if not error.is_empty():
			return "%s: %s" % [item, error]
		commands.append(c)
	finished = commands.is_empty()
	return ""


func _fill(c: Command, args: PackedStringArray) -> String:
	match c.op:
		"wait":
			if args.size() != 1 or not _whole(args[0], 0):
				return "expected wait:<ticks>"
			c.ticks = args[0].to_int()
		"move":
			if args.size() != 3 or not _axis(args[0]) or not _axis(args[1]) or not _whole(args[2], 1):
				return "expected move:<dx>,<dy>,<ticks> with dx, dy in -1..1"
			c.dir = Vector2i(args[0].to_int(), args[1].to_int())
			c.ticks = args[2].to_int()
		"edit":
			if args.size() != 3 or not _whole(args[0], 0) or not _whole(args[1], 0):
				return "expected edit:<x>,<y>,<grass|soil>"
			var terrain: int = Terrain.NAMES.find(args[2])
			if terrain < 0 or not EditLog.EDITABLE_TERRAINS.has(terrain):
				return "terrain must be grass or soil"
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
			c.terrain = terrain
		"mark":
			if args.size() != 1 or not args[0].is_valid_filename() or args[0].is_empty():
				return "expected mark:<name>"
			c.name = args[0]
		"leave":
			if args.size() != 0:
				return "leave takes no arguments"
		"close":
			if args.size() != 0:
				return "close takes no arguments"
		"stall":
			if args.size() != 1 or not _whole(args[0], 1) or args[0].to_int() > MAX_STALL_MS:
				return "expected stall:<ms> with ms in 1..%d" % MAX_STALL_MS
			c.stall_ms = args[0].to_int()
		"walkto":
			if args.size() < 2 or args.size() > 3 or not _whole(args[0], 0) or not _whole(args[1], 0) \
					or (args.size() == 3 and not _whole(args[2], 1)):
				return "expected walkto:<x>,<y>[,<ticks>]"
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
			c.ticks = args[2].to_int() if args.size() == 3 else WALK_LIMIT_TICKS
		"walkpath":
			if args.size() < 2 or args.size() > 3 or not _whole(args[0], 0) or not _whole(args[1], 0) \
					or (args.size() == 3 and not _whole(args[2], 1)):
				return "expected walkpath:<x>,<y>[,<ticks>]"
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
			c.ticks = args[2].to_int() if args.size() == 3 else WALKPATH_LIMIT_TICKS
		"aim":
			if args.size() == 1 and args[0] == "off":
				c.aiming = Aiming.NONE
			elif args.size() == 2 and args[0].is_valid_float() and args[1].is_valid_float():
				c.aiming = Aiming.OFFSET
				c.offset = Vector2(args[0].to_float(), args[1].to_float())
			else:
				return "expected aim:<dx>,<dy> or aim:off"
		"aimat":
			if args.size() != 2 or not _whole(args[0], 0) or not _whole(args[1], 0):
				return "expected aimat:<x>,<y>"
			c.aiming = Aiming.CELL
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
		"use":
			if args.size() != 1 or not _whole(args[0], 1):
				return "expected use:<ticks>"
			c.ticks = args[0].to_int()
		"pick":
			if args.size() > 1 or (args.size() == 1 and not _whole(args[0], 1)):
				return "expected pick[:<times>]"
			c.ticks = args[0].to_int() if args.size() == 1 else 1
		"select":
			if args.size() != 1 or not _whole(args[0], 1) or args[0].to_int() > Config.HOTBAR_SLOTS:
				return "expected select:<1..%d>" % Config.HOTBAR_SLOTS
			c.slot = args[0].to_int() - 1
		"drop":
			if args.size() > 1 or (args.size() == 1 and not _whole(args[0], 1)) or (args.size() == 1 and args[0].to_int() > 255):
				return "expected drop[:<count 1..255>]"
			c.count = args[0].to_int() if args.size() == 1 else 0
		"give":
			if args.size() != 1:
				return "expected give:<id>[:<count>[:<grade>]]"
			var parts: PackedStringArray = args[0].split(":")
			c.item = StringName(parts[0])
			if not ItemDB.has(c.item):
				return "unknown item %s" % parts[0]
			c.count = parts[1].to_int() if parts.size() > 1 and _whole(parts[1], 1) else 1
			if parts.size() > 1 and not _whole(parts[1], 1) or c.count > 255:
				return "count must be 1..255"
			if parts.size() > 2:
				c.grade = ItemDB.grade_from_name(parts[2])
				if not ItemDB.valid_grade(c.item, c.grade):
					return "%s takes no grade %s" % [parts[0], parts[2]]
		"dash":
			if args.size() != 2 or not _axis(args[0]) or not _axis(args[1]):
				return "expected dash:<dx>,<dy> with dx, dy in -1..1"
			c.dir = Vector2i(args[0].to_int(), args[1].to_int())
		"hold":
			if args.size() != 1 or not _whole(args[0], 1):
				return "expected hold:<ticks>"
			c.ticks = args[0].to_int()
		"aimfoe":
			if args.size() != 0:
				return "aimfoe takes no arguments"
		"aimprey":
			if args.size() != 0:
				return "aimprey takes no arguments"
		"aimboss":
			if args.size() != 0:
				return "aimboss takes no arguments"
		"aimpool":
			if args.size() != 0:
				return "aimpool takes no arguments"
		"waitpool":
			if args.size() < 1 or args.size() > 2 or not _whole(args[0], 0) or (args.size() == 2 and not _whole(args[1], 1)):
				return "expected waitpool:<n>[,<ticks>]"
			c.count = args[0].to_int()
			c.ticks = args[1].to_int() if args.size() == 2 else WAITMAP_LIMIT_TICKS
		"bossfight":
			if args.size() < 1 or args.size() > 2 or not _whole(args[0], 1) or (args.size() > 1 and not _whole(args[1], 1)):
				return "expected bossfight:<ticks>[,<px>]"
			c.ticks = args[0].to_int()
			c.offset = Vector2(args[1].to_float() if args.size() > 1 else 0.0, 0.0)
		"waitboss":
			if args.size() < 1 or args.size() > 2 or not BOSS_STATES.has(args[0]) or (args.size() == 2 and not _whole(args[1], 1)):
				return "expected waitboss:<%s>[,<ticks>]" % "|".join(BOSS_STATES)
			c.item = StringName(args[0])
			c.ticks = args[1].to_int() if args.size() == 2 else WAITMAP_LIMIT_TICKS
		"hunt":
			if args.size() < 1 or args.size() > 3 or not _whole(args[0], 1) or (args.size() > 1 and not _whole(args[1], 0)) \
					or (args.size() > 2 and not _whole(args[2], 1)):
				return "expected hunt:<ticks>[,<n>[,<px>]]"
			c.ticks = args[0].to_int()
			c.count = args[1].to_int() if args.size() > 1 else 0
			c.offset = Vector2(args[2].to_float() if args.size() > 2 else 0.0, 0.0)
		"waitprey", "waitseen":
			if args.size() < 1 or args.size() > 2 or not _whole(args[0], 0) or (args.size() == 2 and not _whole(args[1], 1)):
				return "expected %s:<n>[,<ticks>]" % c.op
			c.count = args[0].to_int()
			c.ticks = args[1].to_int() if args.size() == 2 else WAITMAP_LIMIT_TICKS
		"creature":
			if args.size() < 3 or args.size() > 4 or not Config.CREATURES.has(StringName(args[0])) or not _whole(args[1], 0) \
					or not _whole(args[2], 0) or (args.size() == 4 and not (_whole(args[3], 1) and args[3].to_int() <= 100)):
				return "expected creature:<%s>,<x>,<y>[,<pct>]" % "|".join(Config.CREATURES.keys())
			c.item = StringName(args[0])
			c.cell = Vector2i(args[1].to_int(), args[2].to_int())
			c.count = args[3].to_int() if args.size() == 4 else 0
		"huntrare", "huntrefused":
			if args.size() < 1 or args.size() > 2 or not _whole(args[0], 1) or (args.size() == 2 and not _whole(args[1], 1)):
				return "expected %s:<ticks>[,<px>]" % c.op
			c.ticks = args[0].to_int()
			c.offset = Vector2(args[1].to_float() if args.size() == 2 else 0.0, 0.0)
		"snare":
			if args.size() != 1 or not _whole(args[0], 1):
				return "expected snare:<ticks>"
			c.ticks = args[0].to_int()
		"choose":
			if args.size() != 1 or not _whole(args[0], 1) or args[0].to_int() > Collection.CHOICE_MAX:
				return "expected choose:<1..%d>" % Collection.CHOICE_MAX
			c.count = args[0].to_int()
		"tab", "throw", "unequip", "wreck", "pray", "collection":
			if args.size() != 0:
				return "%s takes no arguments" % c.op
		"answer":
			# M10a: a key (count = Prayer.Dir) or auto (count -1, ticks = how far into each window).
			if args.size() == 1 and Prayer.DIR_KEYS.has(args[0].to_lower()):
				c.count = Prayer.DIR_KEYS.find(args[0].to_lower())
			elif args.size() >= 1 and args.size() <= 2 and (args[0] == "auto" or args[0] == "wrong") \
					and (args.size() == 1 or (_whole(args[1], 1) and args[1].to_int() <= Config.PRAYER_ANSWER_WINDOW_TICKS)):
				c.count = -1 if args[0] == "auto" else -2  # M10b: wrong = the opposite key
				c.ticks = args[1].to_int() if args.size() == 2 else Config.PRAYER_TEST_ANSWER_TICK
			else:
				return "expected answer:<w|a|s|d> or answer:<auto|wrong>[,<1..%d>]" % Config.PRAYER_ANSWER_WINDOW_TICKS
		"hurt":
			if args.size() != 2 or not _whole(args[0], 0) or args[0].to_int() >= Config.MAX_PLAYERS or not _whole(args[1], 1) \
					or args[1].to_int() > Config.PLAYER_HP_MAX:
				return "expected hurt:<slot 0..%d>,<1..%d>" % [Config.MAX_PLAYERS - 1, Config.PLAYER_HP_MAX]
			c.slot = args[0].to_int()
			c.count = args[1].to_int()
		"waitturn", "waitrefused":
			if args.size() > 1 or (args.size() == 1 and not _whole(args[0], 1)):
				return "expected %s[:<ticks>]" % c.op
			c.ticks = args[0].to_int() if args.size() == 1 else WAITMAP_LIMIT_TICKS
		"waitprayer":
			if args.size() < 1 or args.size() > 2 or not Prayer.PHASE_NAMES.has(args[0]) \
					or (args.size() == 2 and not _whole(args[1], 1)):
				return "expected waitprayer:<%s>[,<ticks>]" % "|".join(Prayer.PHASE_NAMES)
			c.count = Prayer.PHASE_NAMES.find(args[0])
			c.ticks = args[1].to_int() if args.size() == 2 else WAITMAP_LIMIT_TICKS
		"store", "take":
			if args.size() != 1 or not _whole(args[0], 1):
				return "expected %s:<slot>" % c.op
			c.count = args[0].to_int() - 1
		"skill":
			var keys: PackedStringArray = ["1", "2", "3", "r"]
			if args.size() != 1 or not keys.has(args[0].to_lower()):
				return "expected skill:<1|2|3|r>"
			c.slot = keys.find(args[0].to_lower())
		"craft":
			if args.size() != 1 or args[0].is_empty() or args[0].is_valid_int() and not _whole(args[0], 1):
				return "expected craft:<recipe|row>"
			if args[0].is_valid_int():
				c.count = args[0].to_int() - 1
			elif Crafting.recipe(StringName(args[0])) == null:
				return "unknown recipe %s" % args[0]
			else:
				c.item = StringName(args[0])
				c.count = -1
		"buy":
			if args.size() != 1 or not _whole(args[0], 1) or args[0].to_int() > Shop.offers().size():
				return "expected buy:<entry 1..%d>" % Shop.offers().size()
			c.count = args[0].to_int() - 1
		"sell":
			if args.size() < 1 or args.size() > 2 or not _whole(args[0], 1) or args[0].to_int() > Config.INVENTORY_SLOTS \
					or (args.size() == 2 and args[1] != "all"):
				return "expected sell:<slot 1..%d>[,all]" % Config.INVENTORY_SLOTS
			c.count = args[0].to_int() - 1
			c.slot = 1 if args.size() == 2 else 0
		"fight":
			if args.size() < 1 or args.size() > 3 or not _whole(args[0], 1) or (args.size() >= 2 and not _whole(args[1], 0)) \
					or (args.size() == 3 and not args[2].is_valid_float()):
				return "expected fight:<ticks>[,<n>[,<px>]]"
			c.ticks = args[0].to_int()
			c.count = args[1].to_int() if args.size() >= 2 else 0
			c.offset = Vector2(args[2].to_float() if args.size() == 3 else 0.0, 0.0)
		"walkdown":
			if args.size() > 1 or (args.size() == 1 and not _whole(args[0], 1)):
				return "expected walkdown[:<ticks>]"
			c.ticks = args[0].to_int() if args.size() == 1 else WALK_LIMIT_TICKS
		"waitdown":
			if args.size() < 1 or args.size() > 2 or not _whole(args[0], 1) or (args.size() == 2 and not _whole(args[1], 1)):
				return "expected waitdown:<n>[,<ticks>]"
			c.count = args[0].to_int()
			c.ticks = args[1].to_int() if args.size() == 2 else WAITMAP_LIMIT_TICKS
		"closein":
			if args.size() < 1 or args.size() > 2 or not args[0].is_valid_float() or (args.size() == 2 and not _whole(args[1], 1)):
				return "expected closein:<px>[,<ticks>]"
			c.offset = Vector2(args[0].to_float(), 0.0)
			c.ticks = args[1].to_int() if args.size() == 2 else WALK_LIMIT_TICKS
		"waitfoe":
			if args.size() < 1 or args.size() > 2 or not _whole(args[0], 0) or (args.size() == 2 and not _whole(args[1], 1)):
				return "expected waitfoe:<n>[,<ticks>]"
			c.count = args[0].to_int()
			c.ticks = args[1].to_int() if args.size() == 2 else WAITMAP_LIMIT_TICKS
		"waitlife":
			if args.size() < 1 or args.size() > 2 or not Vitals.LIFE_NAMES.has(args[0]) or (args.size() == 2 and not _whole(args[1], 1)):
				return "expected waitlife:<alive|down|dead>[,<ticks>]"
			c.count = Vitals.LIFE_NAMES.find(args[0])
			c.ticks = args[1].to_int() if args.size() == 2 else WAITMAP_LIMIT_TICKS
		"waitfield":
			if args.size() < 3 or args.size() > 4 or not _whole(args[0], 0) or not _whole(args[1], 0) \
					or not (args[2] == "soil" or (_whole(args[2], 0) and args[2].to_int() < Farming.STAGES)) \
					or (args.size() == 4 and not _whole(args[3], 1)):
				return "expected waitfield:<x>,<y>,<soil|0..%d>[,<ticks>]" % (Farming.STAGES - 1)
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
			c.count = -1 if args[2] == "soil" else args[2].to_int()
			c.ticks = args[3].to_int() if args.size() == 4 else WAITMAP_LIMIT_TICKS
		"waitwall":
			if args.size() < 3 or args.size() > 4 or not _whole(args[0], 0) or not _whole(args[1], 0) \
					or not WALL_NAMES.has(args[2]) or (args.size() == 4 and not _whole(args[3], 1)):
				return "expected waitwall:<x>,<y>,<%s>[,<ticks>]" % "|".join(WALL_NAMES.keys())
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
			c.count = WALL_NAMES[args[2]]
			c.ticks = args[3].to_int() if args.size() == 4 else WAITMAP_LIMIT_TICKS
		"waitfloor":
			if args.size() < 3 or args.size() > 4 or not _whole(args[0], 0) or not _whole(args[1], 0) \
					or not WorldData.FLOOR_PIECE_NAMES.has(args[2]) or (args.size() == 4 and not _whole(args[3], 1)):
				return "expected waitfloor:<x>,<y>,<%s>[,<ticks>]" % "|".join(WorldData.FLOOR_PIECE_NAMES)
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
			c.count = WorldData.FLOOR_PIECE_NAMES.find(args[2])
			c.ticks = args[3].to_int() if args.size() == 4 else WAITMAP_LIMIT_TICKS
		"heretic":
			if args.size() < 2 or args.size() > 3 or not _whole(args[0], 0) or not _whole(args[1], 0):
				return "expected heretic:<x>,<y>[,<kind>[:elite]]"
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
			c.item = HereticSim.KNIFE
			if args.size() == 3:
				c.item = StringName(args[2].trim_suffix(":elite"))
				c.count = 1 if args[2].ends_with(":elite") else 0
				if not HereticSim.KINDS.has(c.item):
					return "expected heretic:<x>,<y>[,<%s>[:elite]]" % "|".join(Config.HERETIC_KINDS.keys())
		"waittime":
			if args.size() < 1 or args.size() > 2 or not DayClock.PHASE_NAMES.has(args[0]) or (args.size() == 2 and not _whole(args[1], 1)):
				return "expected waittime:<%s>[,<ticks>]" % "|".join(DayClock.PHASE_NAMES)
			c.count = DayClock.PHASE_NAMES.find(args[0])
			c.ticks = args[1].to_int() if args.size() == 2 else WAITMAP_LIMIT_TICKS
		"waitat":
			if args.size() < 2 or args.size() > 3 or not _whole(args[0], 0) or not _whole(args[1], 0) \
					or (args.size() == 3 and not _whole(args[2], 1)):
				return "expected waitat:<x>,<y>[,<ticks>]"
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
			c.ticks = args[2].to_int() if args.size() == 3 else WAITMAP_LIMIT_TICKS
		"waitplaced":
			if args.size() < 3 or args.size() > 4 or not _whole(args[0], 0) or not _whole(args[1], 0) \
					or not WorldData.PLACEABLE_NAMES.has(args[2]) or (args.size() == 4 and not _whole(args[3], 1)):
				return "expected waitplaced:<x>,<y>,<placeable>[,<ticks>]"
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
			c.count = WorldData.PLACEABLE_NAMES.find(args[2])
			c.ticks = args[3].to_int() if args.size() == 4 else WAITMAP_LIMIT_TICKS
		"waitchest":
			if args.size() < 3 or args.size() > 4 or not _whole(args[0], 0) or not _whole(args[1], 0) \
					or not ItemDB.has(StringName(args[2])) or (args.size() == 4 and not _whole(args[3], 1)):
				return "expected waitchest:<x>,<y>,<item>[,<ticks>]"
			c.cell = Vector2i(args[0].to_int(), args[1].to_int())
			c.item = StringName(args[2])
			c.ticks = args[3].to_int() if args.size() == 4 else WAITMAP_LIMIT_TICKS
		"waitstock":
			if args.size() < 2 or args.size() > 3 or not _whole(args[0], 1) or args[0].to_int() > Shop.offers().size() \
					or not _whole(args[1], 0) or (args.size() == 3 and not _whole(args[2], 1)):
				return "expected waitstock:<entry 1..%d>,<left>[,<ticks>]" % Shop.offers().size()
			c.slot = args[0].to_int() - 1
			c.count = args[1].to_int()
			c.ticks = args[2].to_int() if args.size() == 3 else WAITMAP_LIMIT_TICKS
		"waitmap":
			if args.size() < 2 or args.size() > 3 or not _whole(args[0], 1) or (args.size() == 3 and not _whole(args[2], 1)):
				return "expected waitmap:<players>,<map>[,<ticks>]"
			c.count = args[0].to_int()
			c.map = Config.MAP_NAMES.find(args[1]) if not args[1].is_valid_int() else args[1].to_int()
			if not NetProtocol.valid_map(c.map):
				return "unknown map %s" % args[1]
			c.ticks = args[2].to_int() if args.size() == 3 else WAITMAP_LIMIT_TICKS
		_:
			return "unknown command (%s)" % ", ".join(OPS)
	return ""


static func _whole(text: String, minimum: int) -> bool:
	return text.is_valid_int() and text.to_int() >= minimum


static func _axis(text: String) -> bool:
	return text.is_valid_int() and absi(text.to_int()) <= 1


## Advances one tick. `feet` = the local player's feet now (walkto and the aim need it).
func step(feet: Vector2 = Vector2.ZERO) -> Action:
	var a: Action = Action.new()
	_fill_aim(a, feet)
	_advance(a, feet)
	a.use_pressed = a.use_held and not _held_last
	_held_last = a.use_held
	return a


func _advance(a: Action, feet: Vector2) -> void:
	while not finished:
		var c: Command = commands[index]
		match c.op:
			"wait", "move":
				if _left < 0:
					_left = c.ticks
				if _left > 0:
					_left -= 1
					a.dir = c.dir
					if _left == 0:
						_next()
					return
				_next()
			"edit":
				a.edit = c
				_next()
				return
			"mark":
				a.mark = c.name
				_next()
				return
			"leave":
				a.leave = true
				_next()
				return
			"close":
				a.close = true
				_next()
				return
			"stall":
				a.stall_ms = c.stall_ms
				_next()
				return
			"walkto":
				if _left < 0:
					_left = c.ticks
				var target: Vector2 = (Vector2(c.cell) + Vector2(0.5, 0.5)) * Config.TILE
				var d: Vector2 = target - feet
				a.dir = Vector2i(_toward(d.x), _toward(d.y))
				_left -= 1
				if a.dir == Vector2i.ZERO or _left <= 0:
					_next()
				if a.dir != Vector2i.ZERO:
					return
			"walkpath":
				if _left < 0:
					_left = c.ticks
					_path = find_path(world, Aim.feet_cell(feet), c.cell)
				_left -= 1
				while not _path.is_empty():
					var at: Vector2 = (Vector2(_path[0]) + Vector2(0.5, 0.5)) * Config.TILE
					var dp: Vector2 = at - feet
					a.dir = Vector2i(_toward(dp.x), _toward(dp.y))
					if a.dir != Vector2i.ZERO:
						break
					_path.pop_front()
				if _path.is_empty() or _left <= 0:
					_path.clear()
					_next()
				if a.dir != Vector2i.ZERO:
					return
			"aim", "aimat":
				_aiming = c.aiming
				_aim = c.offset if c.aiming == Aiming.OFFSET else (Vector2(c.cell) + Vector2(0.5, 0.5)) * Config.TILE
				_next()
				_fill_aim(a, feet)
			"use":
				if _left < 0:
					_left = c.ticks
				if _left > 0:
					_left -= 1
					a.use_held = true
					if _left == 0:
						_next()
					return
				_next()
			"pick":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				a.op = NetProtocol.InputFrame.new()
				a.op.op = NetProtocol.Op.PICKUP
				if _left <= 0:
					_next()
				return
			"select":
				a.op = NetProtocol.InputFrame.new()
				a.op.op = NetProtocol.Op.SELECT
				a.op.slot = c.slot
				_next()
				return
			"drop":
				a.op = NetProtocol.InputFrame.new()
				a.op.op = NetProtocol.Op.DROP
				a.op.count = c.count
				a.op.slot = -1  # the selected slot, filled in when the frame is built
				_next()
				return
			"dash":
				a.dir = c.dir
				a.dash = true
				_next()
				return
			"tab":
				a.tab = true
				_next()
				return
			"collection":
				a.collection = true  # M11b
				_next()
				return
			"choose":
				a.choose = c.count
				_next()
				return
			"huntrare", "huntrefused":
				if _left < 0:
					_left = c.ticks
				var rare_at: int = _nearest_rare(feet, false)
				if rare_at < 0 or _left <= 0 or (rare_ready[rare_at] if c.op == "huntrare" else rare_refused > 0):
					_next()
				else:
					_left -= 1
					var spot_r: Vector2 = rare[rare_at]
					a.aiming = true
					a.mouse = spot_r
					if c.offset.x > 0.0 and feet.distance_to(spot_r) > c.offset.x:
						a.dir = Vector2i(_toward(spot_r.x - feet.x), _toward(spot_r.y - feet.y))
					else:
						a.use_held = _left % RARE_SHOT_TICKS == 0
					return
			"waitrefused":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if rare_refused > 0 or _left <= 0:
					_next()
				return
			"snare":
				if _left < 0:
					_left = c.ticks
				var taken_at: int = _nearest_rare(feet, true)
				if taken_at < 0 or _left <= 0:
					_next()
				else:
					_left -= 1
					var spot_s: Vector2 = rare[taken_at]
					a.aiming = true
					a.mouse = spot_s
					if feet.distance_to(spot_s) > Config.CAPTURE_REACH_PX - SNARE_MARGIN_PX:
						a.dir = Vector2i(_toward(spot_s.x - feet.x), _toward(spot_s.y - feet.y))
					else:
						a.use_held = _left % 2 == 0  # a press every other tick (NetBot.step: pressed = held, not held before)
					return
			"pray":
				a.f_tap = true  # M10a
				_next()
				return
			"answer":
				if c.count >= 0:
					a.dir = Prayer.DIR_VECTORS[c.count]  # M10a: one tick, then let go
					_next()
					return
				if not prayer_member:
					_next()  # out of the prayer (or never in it): done, the next command this tick
				else:
					if prayer_dir >= 0 and prayer_window >= c.ticks:
						a.dir = Prayer.DIR_VECTORS[prayer_dir if c.count == -1 else (prayer_dir + 2) % 4]  # M10b: -2 = wrong
					return
			"hurt":
				a.hurt_slot = c.slot  # M10b, test only (the host)
				a.hurt_amount = c.count
				_next()
				return
			"waitturn", "waitprayer":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				var met: bool = prayer_dir >= 0 if c.op == "waitturn" else prayer_phase == c.count
				if met or _left <= 0:
					_next()
				return
			"craft":
				a.craft_row = c.count
				a.craft = c.item
				_next()
				return
			"throw":
				a.skill = true
				_next()
				return
			"skill":
				if c.slot == Skills.Slot.IDENTITY:
					a.skill = true
				else:
					a.skill_slot = c.slot
				_next()
				return
			"store":
				a.store_slot = c.count
				_next()
				return
			"take":
				a.take_slot = c.count
				_next()
				return
			"buy":
				a.buy_entry = c.count
				_next()
				return
			"sell":
				a.sell_slot = c.count
				a.sell_all = c.slot == 1
				_next()
				return
			"unequip":
				a.unequip = true
				_next()
				return
			"wreck":
				a.demolish = true
				_next()
				return
			"hold":
				if _left < 0:
					_left = c.ticks
				if _left > 0:
					_left -= 1
					a.interact = true
					if _left == 0:
						_next()
					return
				_next()
			"waitfield":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if field_ready(world, c.cell, c.count) or _left <= 0:
					_next()
				return
			"waitwall":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if (world != null and world.in_bounds(c.cell) and Walls.kind_at(world, c.cell) == c.count) or _left <= 0:
					_next()
				return
			"waitfloor":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if (world != null and world.in_bounds(c.cell)
						and world.get_value(WorldData.Layer.FLOOR_PIECE, c.cell) == c.count) or _left <= 0:
					_next()
				return
			"heretic":
				a.heretic = c.cell
				a.heretic_kind = c.item
				a.heretic_elite = c.count > 0
				_next()
				return
			"waittime":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if day_phase == c.count or _left <= 0:
					_next()
				return
			"waitat", "waitplaced", "waitchest", "waitstock":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if _waited(c) or _left <= 0:
					_next()
				return
			"waitmap":
				if _left < 0:
					_left = c.ticks
				var there: int = map_counts.get(c.map, 0)
				_left -= 1
				if there >= c.count or _left <= 0:
					_next()
				return
			"aimfoe":
				_aiming = Aiming.FOE
				_next()
				_fill_aim(a, feet)
			"aimprey":
				_aiming = Aiming.PREY
				_next()
				_fill_aim(a, feet)
			"aimboss":
				_aiming = Aiming.BOSS
				_next()
				_fill_aim(a, feet)
			"aimpool":
				_aiming = Aiming.POOL
				_next()
				_fill_aim(a, feet)
			"waitpool":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				var pools: int = world.pools.size() if world != null else 0
				if (pools >= c.count if c.count > 0 else pools == 0) or _left <= 0:
					_next()
				return
			"bossfight":
				if _left < 0:
					_left = c.ticks
				if boss_aim == null or _left <= 0:
					_next()
				else:
					_left -= 1
					var spot_b: Vector2 = boss_aim
					a.aiming = true
					a.mouse = spot_b
					if c.offset.x > 0.0 and feet.distance_to(spot_b) > c.offset.x:
						a.dir = Vector2i(_toward(spot_b.x - feet.x), _toward(spot_b.y - feet.y))
					else:
						a.use_held = true
					return
			"waitboss":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if boss_state == String(c.item) or _left <= 0:
					_next()
				return
			"hunt":
				if _left < 0:
					_left = c.ticks
				var quarry: Variant = _nearest(prey, feet)
				if quarry == null or _left <= 0 or prey.size() <= c.count:
					_next()
				else:
					_left -= 1
					var spot: Vector2 = quarry
					a.aiming = true
					a.mouse = spot
					if c.offset.x > 0.0 and feet.distance_to(spot) > c.offset.x:
						a.dir = Vector2i(_toward(spot.x - feet.x), _toward(spot.y - feet.y))
					else:
						a.use_held = true
					return
			"waitprey", "waitseen":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if (prey.size() <= c.count if c.op == "waitprey" else prey.size() >= c.count) or _left <= 0:
					_next()
				return
			"creature":
				a.creature = c.item
				a.creature_cell = c.cell
				a.creature_pct = c.count
				_next()
				return
			"fight":
				if _left < 0:
					_left = c.ticks
				var target: Variant = nearest_foe(feet)
				if target == null or _left <= 0 or foes.size() <= c.count:
					_next()
				else:
					_left -= 1
					var at: Vector2 = target
					a.aiming = true
					a.mouse = Combat.body_centre(at)  # M4-fix: the middle of the figure, like a player clicking on it
					if c.offset.x > 0.0 and feet.distance_to(at) > c.offset.x:
						a.dir = Vector2i(_toward(at.x - feet.x), _toward(at.y - feet.y))
					else:
						a.use_held = true
					return
			"closein":
				if _left < 0:
					_left = c.ticks
				var foe: Variant = nearest_foe(feet)
				_left -= 1
				var near: bool = foe == null
				if not near:
					var to: Vector2 = foe
					near = feet.distance_to(to) <= c.offset.x
					if not near and _left > 0:
						a.dir = Vector2i(_toward(to.x - feet.x), _toward(to.y - feet.y))
						return
				_next()
			"waitfoe":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if foes.size() <= c.count or _left <= 0:
					_next()
				return
			"waitlife":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if life == c.count or _left <= 0:
					_next()
				return
			"waitdown":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				if downed.size() >= c.count or _left <= 0:
					_next()
				return
			"walkdown":
				if _left < 0:
					_left = c.ticks
				_left -= 1
				var mate: Variant = _nearest(downed, feet)
				var near: bool = mate == null
				if not near:
					var to: Vector2 = mate
					near = feet.distance_to(to) <= DOWN_NEAR_PX
					if not near and _left > 0:
						a.dir = Vector2i(_toward(to.x - feet.x), _toward(to.y - feet.y))
						return
				_next()
			"give":
				a.op = NetProtocol.InputFrame.new()
				a.op.op = NetProtocol.Op.GIVE
				a.op.item_index = ItemDB.index_of(c.item)
				a.op.count = c.count
				a.op.grade = maxi(c.grade, 0) if c.grade >= 0 else ItemDB.normalize_grade(c.item)
				_next()
				return


## M12c: the shortest 4-way path of tiles a player can stand on in the middle of (Movement.can_stand) on `data` from tile `from` to tile
## `to`: the tiles after `from`, `to` last (empty: no data, `to` cannot be stood on, or no path). Ties: DungeonGen.STEPS's order.
static func find_path(data: WorldData, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if data == null or not data.in_bounds(to) or not Movement.can_stand(data, (Vector2(to) + Vector2(0.5, 0.5)) * Config.TILE):
		return out
	var parent: Dictionary[Vector2i, Vector2i] = {from: from}
	var queue: Array[Vector2i] = [from]
	var i: int = 0
	while i < queue.size() and i < WALKPATH_SEARCH_MAX:
		var c: Vector2i = queue[i]
		i += 1
		if c == to:
			break
		for d: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = c + d
			if parent.has(n) or not data.in_bounds(n) or not Movement.passes(data, c, n, c == from):
				continue
			parent[n] = c
			queue.append(n)
	if not parent.has(to):
		return out
	var at: Vector2i = to
	while at != from:
		out.push_front(at)
		at = parent[at]
	return out


## The direction (-1/0/1) that brings an axis distance `d` toward 0, 0 when within ARRIVE_PX.
static func _toward(d: float) -> int:
	if absf(d) <= ARRIVE_PX:
		return 0
	return 1 if d > 0.0 else -1


## M11b: the index in `rare` of the nearest one (`ready`: of those a snare could take), -1 for none.
func _nearest_rare(feet: Vector2, ready: bool) -> int:
	var best: int = -1
	var best_d: float = INF
	for i: int in rare.size():
		var d: float = feet.distance_to(rare[i])
		if d < best_d and (not ready or rare_ready[i]):
			best = i
			best_d = d
	return best


func _fill_aim(a: Action, feet: Vector2) -> void:
	a.aiming = _aiming != Aiming.NONE
	match _aiming:
		Aiming.OFFSET:
			a.mouse = feet + _aim
		Aiming.CELL:
			a.mouse = _aim
		Aiming.PREY:
			var quarry: Variant = _nearest(prey, feet)
			if quarry != null:
				a.aiming = true
				a.mouse = quarry
		Aiming.BOSS:
			a.aiming = boss_aim != null
			if boss_aim != null:
				var at: Vector2 = boss_aim
				a.mouse = at
			else:
				a.mouse = feet
		Aiming.POOL:
			var middles: Array[Vector2] = []
			if world != null:
				for pool: Vector3 in world.pools:
					middles.append(Vector2(pool.x, pool.y))
			var near: Variant = _nearest(middles, feet)
			a.aiming = near != null
			a.mouse = feet
			if near != null:
				var middle: Vector2 = near
				a.mouse = middle
		Aiming.FOE:
			var foe: Variant = nearest_foe(feet)
			a.aiming = foe != null
			if foe != null:
				var foe_feet: Vector2 = foe
				a.mouse = Combat.body_centre(foe_feet)  # M4-fix: the middle of the figure
			else:
				a.mouse = feet
		_:
			a.mouse = feet


## M5c: tile `c` of `data` is tilled soil (`stage` -1) or holds a crop at `stage` or later, not withered.
static func field_ready(data: WorldData, c: Vector2i, stage: int) -> bool:
	if data == null or not data.in_bounds(c) or not Farming.is_tilled(data, c):
		return false
	if stage < 0:
		return true
	var f: Farming.Field = Farming.field_at(data, c)
	return f != null and f.kind != Farming.KIND_NONE and not f.withered and f.stage >= stage


## M7c: whether the condition of a waitat / waitplaced / waitchest command holds now.
func _waited(c: Command) -> bool:
	match c.op:
		"waitat":
			for o: Vector2 in others:
				if Aim.feet_cell(o) == c.cell:
					return true
			return false
		"waitplaced":
			return world != null and world.get_value(WorldData.Layer.PLACEABLE, c.cell) == c.count
		"waitchest":
			if world == null or world.get_value(WorldData.Layer.PLACEABLE, c.cell) != WorldData.PLACEABLE_CHEST:
				return false
			var key: Vector2i = world.footprint_at(c.cell).position
			if not world.chests.has(key):
				return false
			for st: ItemStack in world.chests[key].slots:
				if st != null and st.id == c.item:
					return true
		"waitstock":
			return world != null and world.shop != null and world.shop.left_at(c.slot) == c.count  # M8b
	return false


## M4b: the nearest live heretic's feet to `feet` (Vector2), or null when none is there.
func nearest_foe(feet: Vector2) -> Variant:
	return _nearest(foes, feet)


static func _nearest(points: Array[Vector2], feet: Vector2) -> Variant:
	var best: Variant = null
	var best_d: float = INF
	for f: Vector2 in points:
		var d: float = f.distance_to(feet)
		if d < best_d:
			best_d = d
			best = f
	return best


## Total ticks of wait/move commands (how long the script runs at least).
func duration_ticks() -> int:
	var n: int = 0
	for c: Command in commands:
		if c.op == "wait" or c.op == "move":
			n += c.ticks
	return n


func _next() -> void:
	index += 1
	_left = -1
	if index >= commands.size():
		finished = true
