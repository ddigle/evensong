class_name NetSession
extends Node
## The M1 network session: ● host-authoritative co-op (game-concept §13), 2 players first, built
## for ● 9 (Config.MAX_PLAYERS, counted by the host). Node "Net" in main.tscn, at the same path on
## every peer, carries every RPC (payloads: net/protocol.gd). Offline (no --host / --join) it
## does nothing.
##
## Host (--host[=port], player 1 = slot 0): listens, admits joiners (Roster: cap, lowest free spawn
## slot, class), owns the world (WorldData + EditLog) and every player's movement. A joiner gets the
## world itself (WorldSnapshot: all six layers, compressed, in bounded reliable chunks over as many
## ticks as it takes), then the welcome (slot, players, edit log position), then the edits made
## since the snapshot. The host steps its own player from its keys each tick and each client's
## player from that client's input frames (InputGate: order, rate limit by real time, smoothing;
## the facing is derived from the direction), and sends all player states every 3rd tick (20 Hz,
## provisional) while anything changes, then one reliable keyframe, then nothing (quiet).
## Client (--join=addr[:port]): connects, says hello (class), collects the world chunks and on the
## welcome builds its world from them (not from its own generator: the seed and the generator hash
## are only compared and printed), checks the received world's hash, creates the players. Its own
## player is predicted (Prediction: steps at once, replays unacknowledged frames on each host
## state); the other players are drawn 100 ms behind the host (Interpolation). The same Movement
## rules run on both sides.
##
## M2b (items, actions, gatherables, drops): every player's input frame also carries its look (facing
## toward the mouse while aiming) and at most one request: use (start the held tool's body action
## toward the target tile), pick up (F), select a hotbar slot (Q / E), and the debug drop and give.
## The host checks each request when it handles that frame, at that frame's position (reach, target
## tile, item present, rate, net/session_host.gd + items/world_items.gd), and applies it: actions
## become part of the player's state (every batch carries each player's action and held item, so the
## others draw it), world changes (a gatherable picked, drops put down or picked up) go out as
## numbered edits like M1's, and the owner gets its inventory (it lives on the host, one per player;
## nobody else sees it). A client predicts its own action start and hotbar selection at once, like
## its movement, and the host's state wins. The world snapshot carries the gatherables (VEGETATION
## layer) and the drops, so a late joiner sees what was picked and what lies around.
##
## M3b (maps): the host has every map (`worlds`: the surface and the first dungeon, each a GameWorld
## with its own data and its own edit log, `log_for`) and every member is on one of them
## (NetMember.map_id). Going down or up is a TRAVEL request (F on the entrance / the exit stairs),
## checked like a pick up and applied by the host: the member moves to the other map's arrival point,
## and its client gets that map the way a joiner gets the world (the same chunked snapshot, then a map
## entry message, then the edits made meanwhile). A client keeps only the map it is on: edits go to
## the members on their map, nobody else. States carry each player's map; a client draws only the
## players on its own map. Requests aimed at a tile carry the map they were aimed on.
##
## M4b (combat): the host owns every fight. It keeps one Arena per map (combat/arena.gd: heretics, shots,
## the shrine, the spawner) and steps those with players on them after the players' frames; every
## player's HP, stamina, dash, stagger and down / dead state is part of its simulation (Vitals) and of its
## state in the batches. A frame now also says whether Space was pressed (dash) and F held (revive,
## give up), and a USE carries its aim. The host checks and resolves every attack, hit, revive, death (the
## bag: world edits) and respawn (on the surface: a map stream from the dungeon). A client predicts its
## own movement, dash and attack animation and timers (Prediction, PlayerSim.step) but never damage; it
## draws the heretics of its map from the host's enemy batches (sent per map, only to the players on it,
## unreliable while they change, a reliable keyframe after and on entering) and the shots from the host's
## shot events (net/net_combat.gd). The host's own arenas are drawn by a CombatView per map.
##
## M5c (farming, purification, the altar): the host keeps one Farm per map and steps it every tick; tilling, planting,
## watering, harvesting, holy water, the paladin's channel and moving the altar are requests on the frames the host checks
## and applies; fields, crops, purified ground and the altar's place are world edits (snapshots carry them), the channel
## and the carried altar ride in the states.
##
## M7c (stations, gear, the chest, building, doors, trees): placing a station, the chest or a build piece is a USE, taking a
## piece down DEMOLISH, F on a door DOOR, the armour ARMOR, a chest panel click CHEST, the axe a USE whose landing frame the
## host chops on; the host checks and applies every one (net/session_host.gd). Pieces, doors, trees, stumps and stations are
## cell edits, a chest's contents chest slot edits (snapshots carry them all); durability and the armour slot ride in the
## owner's inventory message. A client predicts its body actions (the axe swing too), never what they change.
##
## M8b (the merchant and his shop): the host puts the merchant beside the altar on the surface and keeps the world's one shop
## (WorldData.shop: his stock, its clock); F at him opens the shop panel on this machine, a click is a BUY or SELL request the
## host checks and applies (net/session_host.gd). His tile is a placeable cell edit, the stock a shop stock edit to the surface's
## players, both in the snapshot; the owner gets its inventory. A client never decides a trade: its panel shows its world and
## waits.
##
## M9c (the class skills): a skill key is a SKILL request (the herbalist's key 1 a THROW) carrying the cursor; the host checks it
## against its own state (the class's kit, the slot, the held class weapon, cooldown, resource, down / carrying / busy, the
## request budget, the map) and resolves what the offline game would (the near-cursor ally from its own positions, a point
## skill's point from where it has the caster), lands it on its own clock and keeps the cooldowns, the class meters and the
## heretics' threat. What a client draws comes as events on the shot events message (a skill's shot, bursts, strikes, zones,
## wards) and as marks in the enemy batches (stunned, slowed, taunted); its own cooldowns and meter come in the skills message
## (_rpc_skills, to that player only). A client predicts its own skill's body action, nothing it does.
##
## M10b (the group prayer and meditation): an F tap at the altar is a PRAY request, a participant's W A S D on its turn an ANSWER
## tagged with its prayer and turn; the host keeps the one Prayer of the surface's altar (items/prayer.gd: the offline rule, its
## turns, directions, judging with a lag allowance, lamps, zeal, faith) and says what happened as prayer events (_rpc_vespers: to the
## surface's clients; every player's zeal to every client). A client mirrors it (net/net_prayer.gd) and draws the circle, the lamps
## and the marks from it; its own prompt runs from when its turn's event came; it predicts nothing but the key it pressed.
##
## M11c (hunting, the rare zone, capture, the collection): the host's surface Arena holds the herd and it runs every attack, kill, drop,
## respawn, capture and the one Collection of the world (SessionHost). A client gets the creatures near its player as batches (_rpc_wild,
## a keyframe _rpc_wild_keyframe) and draws them a buffer behind (net/net_combat.gd), the collection as an absolute message to everyone
## (_rpc_tally; format-29: _rpc_world_rows, the rows that changed), the rare zone and the collection in the surface's snapshot. A click with the snare is a CAPTURE request; a client predicts
## only its body action.
##
## M13b (saving in sessions, ● R54): a joiner that brings a saved character sends it just before its hello (_rpc_sheet: the sheet,
## NetProtocol), the hello itself stays 3 bytes so an older or newer host still reads its version. The host reads the sheet at the hello,
## after the version and the class rule (● one player per class at a time: Roster, the refusal "class_taken" with the classes taken), and
## refuses one that does not read ("character", with the reason); without a sheet a joiner is a new character, the start kit. From then on
## the host owns that player's things as before; the inventory message also carries what it has seen, so a client writes its character
## from the host's state (Main). The host opens and writes its world (Main: `loaded` here, SessionHost's sims take it; client_left).
##
## Files: this node holds what both roles share (connection, players, ending, logging) and the RPC
## table. Each @rpc receiver here only hands the payload to its flow, and the flows send through the
## send_* helpers here: net/session_host.gd = host flow, net/session_client.gd = client flow,
## net/session_bots.gd = bots and test hooks (--bot, --net-out results, go / done / finish).
## Machine-readable log lines start with "EVENSONG_NET".

signal local_player_ready(player: Player)
## M3b: the local player is now on map `map_id` (the host moved it; a client has that map loaded):
## show that map (core/main.gd).
signal local_map_changed(map_id: int)
## The session is over: finished, left, refused, failed, lost the host, timed out. `code` is the
## exit code a test instance quits with (EXIT_*).
signal ended(reason: String, code: int)
## M6b: a bot pressed Tab / asked for a crafting panel row this tick (session flow; Main opens the panel or sends
## the CRAFT request, before the tick's frame is built).
signal bot_ui(tab: bool, craft_row: int, craft: StringName)
## M7c: F at a chest in reach (the local player's keys or bot, SessionHost.attach_local_op): Main opens its panel on this
## machine's world (footprint `rect`); a bot clicked a chest panel slot (store / take, -1 = none) or the armour slot this
## tick (Main sends the CHEST / ARMOR request).
signal chest_wanted(rect: Rect2i)
signal bot_gear(store_slot: int, take_slot: int, unequip: bool)
## 2-3 text: the local player's frame `f` carries a request (host and client, just before it runs or goes out): Main tells its player what
## this machine's world says against it (RequestHint). Nothing of the session hangs on it.
signal request_made(f: NetProtocol.InputFrame)
## M8b: F at the merchant in reach (the local player's keys or bot, SessionHost.attach_local_op): Main opens his shop panel on
## this machine's world (his tile `tile`); a bot clicked a shop panel entry (buy, -1 = none) or an inventory slot (sell, -1 =
## none; `sell_all` shift) this tick (Main sends the BUY / SELL request).
signal shop_wanted(tile: Vector2i)
signal bot_shop(buy_entry: int, sell_slot: int, sell_all: bool)
## M10b: a bot's `pray` this tick (F pressed and let go): Main takes it like the key (its pick up first, then the prayer's tap).
signal bot_tap
## M11c: a bot's `collection` this tick (K: Main opens or closes the panel on this machine).
signal bot_collection
## 2-4a: the corruption's spread just took tiles `cells` of the surface (a host: its spread's tick; a client: the edits that came): Main's HUD
## says when it nears the light.
signal spread_crept(cells: Array[Vector2i])
## The host's: a new day began, and what its morning brought (SessionHost._step_day).
signal day_broke(m: Morning)
## 2-4a: a tile of a heretic shrine on the local player's map broke (WorldData.PLACEABLE_SHRINE_BROKEN or PLACEABLE_ASH_SHRINE_BROKEN; the
## host's edit, a client's as it comes), which one: Main's HUD says whose corruption stops.
signal shrine_broken(placeable: int, cell: Vector2i)
## M13b (host): a client it had admitted left (Main writes the open world then: Config.SAVE_WHEN_CLIENT_LEAVES).
signal client_left(slot: int)
## M13 review, test only (bot "close"): the window's close button, pressed by a bot (Main.request_close).
signal bot_close
## A torch left somebody's hand at `from` for tile `cell` of map `map` (TorchThrow): `mine`, this machine's player's; `late` ticks behind the host.
signal torch_let_go(map: int, from: Vector2, cell: Vector2i, mine: bool, late: int)
## Playtest together-7 (v21): a player came into the room or left it (`joined`), its character's name ("" = none) and class: the host as it
## admits one and as one disconnects, a client from the joined and left messages after its welcome (never for the players already there).
signal room_changed(joined: bool, name: String, class_id: String)
## The names of deeds the others go by were told anew (deeds); the players of `fresh` have just gained theirs.
signal deeds_told(fresh: Array[int])
## Playtest night-6 (v21): where the local player's death bag fell as it died (map -1 = none fell): the host's own from its death, a client's
## from the stash message.
signal death_bag(map: int, cell: Vector2i)
## loop 12-24: entry `id` is new in the world's collection, its `at`th: the host's own as it registers, a client's from the world message.
signal collection_grew(id: StringName, at: int)
## The local player's class chose choice skill `id`, on its key 3 from now on (the host's own as it is taken, a client's from the collection
## message), also when it is the one that was there unchosen.
signal choice_filled(id: StringName)
## The page of the local player's class has opened its choice skills from number `from` up to number `to` (0: the first) to key 3 in the host's world.
signal choices_opened(from: int, to: int)
## Client: an elite of `kind` fell that the local player fought (the host's word): his character counts it.
signal elite_counted(kind: StringName)
## A leader fell where this machine's player is: what they did in the fight (FightRecord).
signal fight_won(record: FightRecord, who: StringName)
## A client's: the tomb's root fell where he is, and what he did since it was opened (the host has that itself: Tomb.record).
signal tomb_won(record: FightRecord)
## Words for this machine's player (NetProtocol.Note, Arena.told): of map `map`, not always the one the player is on.
signal told(note: int, cell: Vector2i, n: int, map: int)

enum Role { OFFLINE, HOST, CLIENT }
const ROLE_NAMES: PackedStringArray = ["offline", "host", "client"]

const EXIT_OK: int = 0
const EXIT_REFUSED: int = 3
const EXIT_FAILED: int = 4
## The world received from the host failed its checks (sizes, md5 of the chunks, world hash).
const EXIT_WORLD_MISMATCH: int = 5
const EXIT_TIMEOUT: int = 6


var role: Role = Role.OFFLINE
## The surface's world (main.tscn's World). M3b: `worlds` has every map's GameWorld by map id (the host
## generates them all; a client has the surface and an empty dungeon world it fills on entering).
var world: GameWorld
var worlds: Dictionary[int, GameWorld] = {}
## Every choice skill is open to everyone's key 3 here (docs/design/combat.md §3): the host's --test-choice, a client's from the welcome. Without it the
## page of each one's class in the host's world opens them, as alone (Skills.fill_choice).
var choice_on: bool = false
var options: CliOptions
var transport: NetTransport
## Players by slot.
var members: Dictionary[int, NetMember] = {}
var local: NetMember
## M3b: one edit log per map (log_for). A client has the log of the map it is on.
var edit_logs: Dictionary[int, EditLog] = {}
## The surface's log (M1 / M2 code and tests).
var edit_log: EditLog:
	get:
		return log_for(Config.MAP_SURFACE)
	set(value):
		edit_logs[Config.MAP_SURFACE] = value
var tick: int = 0
var link: LinkSim = LinkSim.new()
var stats: NetStats = NetStats.new()
## Hash of the world this machine's generator makes from the session seed (no edits). The host sets
## it at start (its world is still the bare seed world then); a client only on the welcome, for the
## diagnostic (SessionClient compares it with the host's), and "" before that.
var generator_hash: String = ""
var active: bool = false
var over: bool = false
var end_reason: String = ""
var bad_messages: int = 0
var unknown_senders: int = 0
## Test only (bot "stall:<ms>"): milliseconds this process was blocked on purpose, in all.
var stalled_ms: int = 0
## The host's: ticks that never came because a frame took longer than Godot catches up on (a busy machine, a test's stall; SessionReport late_sec).
var late_ticks: float = 0.0
## Requests from the local keys or bot (select, pick up, drop, give: frames with only an op) waiting
## for the next frame of the local player that has no request yet (one per frame).
var local_ops: Array[NetProtocol.InputFrame] = []
## Host: debug give and debug drop requests from clients are honoured (debug builds, or
## --test-allow-give).
var give_allowed: bool = false
## Ticks whose traffic counts as "req" (a request was handled or sent, _count_traffic).
var request_ticks: int = 0
## Pacing of local_ops: the host's request budget, kept here too (NetMember.op_budget).
var local_budget: int = NetMember.OP_BUDGET_MAX
## M13b (Main sets them before start): the saved character this machine plays (its class; null = a new one of --class: the start kit) and,
## on a host, the saved world it opened (null = a world made now). A client sends its character before its hello (the sheet); the host puts
## its own into its player and the world's saved sims into its own (SessionHost._apply_loaded*).
var character: CharacterSave.Sheet = null
var loaded: WorldSave.Saved = null
## 2-4a (Main sets it before start: its own, the one clock this machine's light, HUD and arenas read): the surface's clock. A host steps it and
## sends it (the world message), a client sets it from there. null: a test's session without one.
var day: DayClock = null
## The surface's pilgrim (Pilgrim), set by Main as the clock is: the host walks him (SessionHost._step_day), and each machine draws its own.
var pilgrim: Pilgrim = Pilgrim.new()
## The evening the village's lamps are lit by hand, set by Main as the pilgrim is: the host's own is the session's (SessionHost._step_day, _lamp).
var lamps: LampEvening = LampEvening.new()
## Playtest together-7 (v21): every player's character name by slot ("" = none; the host's own included). The host fills it from each joiner's
## sign message, a client from the roster messages.
var names: Dictionary[int, String] = {}
## The name of deeds each goes by (Vow.shown), by slot, as `names`; and of this machine's own character the one it told of last, with all it had then.
var deeds: Dictionary[int, StringName] = {}
var own_deed: StringName = &""
var _own_deeds: Array[StringName] = []

## The flows (net/session_host.gd, net/session_client.gd, net/session_bots.gd). host or client is
## null for the other role.
var host: SessionHost
var client: SessionClient
var bots: SessionBots

var _start_ms: int = 0
var _stall_ms: int = 0


func _init() -> void:
	bots = SessionBots.new(self)


func instance_name() -> String:
	if options != null and not options.net_name.is_empty():
		return options.net_name
	return ROLE_NAMES[role]


## Starts hosting or joining as `p_options` says (--host / --join).
func start(p_world: GameWorld, p_options: CliOptions) -> void:
	world = p_world
	if not worlds.has(Config.MAP_SURFACE):
		worlds[Config.MAP_SURFACE] = world
	options = p_options
	role = Role.HOST if options.host else Role.CLIENT
	_start_ms = Time.get_ticks_msec()
	give_allowed = gives_allowed(OS.is_debug_build(), options.test_allow_give)
	generator_hash = world.data.content_hash() if role == Role.HOST else ""
	bots.setup(options.bot)
	if role == Role.CLIENT:
		link = LinkSim.new(options.net_lag, options.net_loss, hash(instance_name()))
		client = SessionClient.new(self)
	else:
		host = SessionHost.new(self)
	transport = Transports.make(options.transport)
	var o: NetTransport.Options = NetTransport.Options.new()
	o.port = options.port
	o.address = options.join_address
	transport.configure(o)
	transport.opened.connect(_on_opened)
	transport.open_failed.connect(_on_open_failed)
	var scene_mp: SceneMultiplayer = multiplayer as SceneMultiplayer
	if scene_mp != null:
		scene_mp.server_relay = false  # clients only ever talk to the host (also the Steam default)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	if role == Role.HOST:
		log_event("starting", "transport=%s port=%d max_players=%d seed=%d" % [transport.kind(), o.port,
			host.roster.max_players, world.data.world_seed])
		transport.host(multiplayer)
	else:
		log_event("starting", "transport=%s address=%s port=%d lag_ms=%d loss=%s" % [transport.kind(), o.address,
			o.port, link.lag_ms, link.loss_percent])
		transport.join(multiplayer)


func is_host() -> bool:
	return role == Role.HOST


## M3b: the edit log of map `map_id` (a new one the first time).
func log_for(map_id: int) -> EditLog:
	if not edit_logs.has(map_id):
		edit_logs[map_id] = EditLog.new()
	return edit_logs[map_id]


## M3b: the GameWorld of map `map_id` (the surface's is `world`; null for a map this session has none of).
func world_of(map_id: int) -> GameWorld:
	if worlds.has(map_id):
		return worlds[map_id]
	return world if map_id == Config.MAP_SURFACE else null


## Where boss relic `relic` is on the maps of a session (WorldProgress.RELIC_LIES, RELIC_STORED), by its host's look at all of them: a machine has the
## present state of the map it is on alone. 0 alone, and until a guest has heard.
func relic_at(relic: StringName) -> int:
	var places: int = 0
	if role == Role.HOST and host != null:
		places = host.relic_places()
	elif role == Role.CLIENT and client != null and client.hour != null:
		places = client.hour.relics
	return WorldProgress.relic_at(places, relic)


## The surface's weather as every machine of the session works it out; a guest that has not heard the hour yet: clear.
func weather() -> Weather:
	if options != null and options.weather >= 0:
		return Weather.of(options.weather)
	var key: int = sky_day()
	return Weather.at(world.data.world_seed, key, day.ticks) if key >= 0 else Weather.new()


## The day the surface's sky goes by (Weather, FallingStar): the world's (WorldProgress.day; a guest's as told and counted on,
## SessionClient._run_day), so a world has the sky of its day alone and in a session. -1 while there is none: no surface, a pinned clock, a guest
## without the hour.
func sky_day() -> int:
	if world == null or world.data == null or day == null or day.pinned or Weather.stands_still(options) \
			or role == Role.CLIENT and (client == null or client.hour == null):
		return -1
	return world.data.progress.day if world.data.progress != null else 1


## M3b: the map the local player is on (the surface before it exists).
func local_map() -> int:
	return local.map_id if local != null else Config.MAP_SURFACE


## 2-4a: edit `e` was just applied to map `map` here (shrine_broken).
func note_edit(e: EditLog.WorldEdit, map: int) -> void:
	if map == local_map() and e.kind == EditLog.Kind.CELL and e.layer == WorldData.Layer.PLACEABLE \
			and e.value in [WorldData.PLACEABLE_SHRINE_BROKEN, WorldData.PLACEABLE_ASH_SHRINE_BROKEN]:
		shrine_broken.emit(e.value, e.cell)


## M3b: the world this machine shows: the local player's map's.
func view_world() -> GameWorld:
	var w: GameWorld = world_of(local_map())
	return w if w != null else world


## Whether a host honours clients' debug give and debug drop requests: only in a debug build (the
## editor binary running the project, as the tests and a developer do) or with --test-allow-give; an
## exported release refuses them (refusals "give off", "drop off").
static func gives_allowed(debug_build: bool, flag: bool) -> bool:
	return debug_build or flag


## Pays for a waiting local request like the host will (false: not yet).
func take_local_token() -> bool:
	if local_budget < Config.NET_OP_INTERVAL_TICKS:
		return false
	local_budget -= Config.NET_OP_INTERVAL_TICKS
	return true


## Queues a request of the local player (a frame whose op and fields are set; PICKUP and DROP take
## the target tile when the frame is built). A hotbar selection is applied at once (predicted; 2-1b: the host's too);
## everything else waits for the host. At most Config.NET_LOCAL_OPS_MAX wait; one beyond that is
## dropped and logged ("request_dropped").
func queue_op(op_frame: NetProtocol.InputFrame) -> void:
	if role == Role.OFFLINE:
		return
	if local_ops.size() >= Config.NET_LOCAL_OPS_MAX:
		log_event("request_dropped", "%s: %d requests already waiting" % [op_frame.describe_op(), local_ops.size()])
		return
	# 2-1b: the host's own selection is applied at once too, so several wheel notches in one frame step from each other.
	if op_frame.op == NetProtocol.Op.SELECT and local != null:
		local.player.inventory.select(op_frame.slot)
	local_ops.append(op_frame)


## Whether SWAP request `f` is under way already: waiting for a frame here, or sent and not answered yet (SessionClient.swaps). A swap
## undoes itself, so a second click on the slot before the first is seen done would put everything back. A STOW, a SUIT and a FILL likewise: once it waits no more the
## bag here is as the host left it (Main._await_stow, _await_suit, _await_fill).
func swap_waits(f: NetProtocol.InputFrame) -> bool:
	if local_ops.any(func(q: NetProtocol.InputFrame) -> bool: return q.same_request(f)):
		return true
	return client != null and client.swap_waits(f)


func seconds_running() -> float:
	return (Time.get_ticks_msec() - _start_ms) / 1000.0


## The local player's class: the saved character's (M13b), else --class, else Config.DEFAULT_CLASS.
func local_class() -> String:
	if character != null and not character.class_id.is_empty():
		return character.class_id
	return options.class_id if not options.class_id.is_empty() else Config.DEFAULT_CLASS


## 2-4a: the local player's look (NetProtocol.look_code): the saved character's colours, else --hair and --outfit (Main._apply_colors' rule).
func local_look() -> int:
	if character != null:
		return NetProtocol.look_code(character.hair, character.outfit)
	return NetProtocol.look_code(options.hair, options.outfit)


# --- connection ------------------------------------------------------------------------------

func _on_opened() -> void:
	if role == Role.HOST:
		host.on_opened()
	else:
		client.on_opened()


func _on_open_failed(reason: String) -> void:
	end_session("failed: %s" % reason, EXIT_FAILED)


func _on_peer_connected(peer_id: int) -> void:
	if role == Role.HOST and not over:
		host.on_peer_connected(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if role == Role.HOST:
		host.on_peer_disconnected(peer_id)


func _on_server_disconnected() -> void:
	if role == Role.CLIENT and not over:
		client.on_server_disconnected()


# --- ticks -----------------------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if role == Role.OFFLINE or over:
		return
	var now: int = Time.get_ticks_msec()
	if options.net_timeout > 0.0 and now - _start_ms > int(options.net_timeout * 1000.0):
		end_session("timeout after %.0f s" % options.net_timeout, EXIT_TIMEOUT)
		return
	if role == Role.CLIENT and not client.before_tick(now, _start_ms):
		return
	if not active:
		return
	tick += 1
	local_budget = mini(local_budget + 1, NetMember.OP_BUDGET_MAX)
	var action: NetBot.Action = bots.local_action()
	if role == Role.HOST:
		host.tick(action, now)
	else:
		client.count_silence(transport.word_came())
		client.tick(action)
	_count_traffic()


func _process(_delta: float) -> void:
	if role == Role.CLIENT and active and not over:
		client.draw_others()
	if _stall_ms > 0:
		# Test only: a long frame outside the physics ticks. Godot then runs its catch-up physics ticks
		# first and polls the network after them (SceneTree.process), so the input frames a client
		# sent meanwhile reach the host's gates only after the tick that measured the lost time.
		var ms: int = _stall_ms
		_stall_ms = 0
		OS.delay_msec(ms)
		stalled_ms += ms


## Test only (bot "stall:<ms>"): block the process for `ms` in this frame's process step.
func stall_after_tick(ms: int) -> void:
	log_event("stall", "ms=%d tick=%d" % [ms, tick])
	_stall_ms += ms


## Traffic by situation: "<moving>/<players>" (walking players), "act<acting>/<players>" while any
## player plays a body action (M2b), "req/<players>" around a request (M2b: the host handled one, or
## this client sent one; that tick and the next two), "joining" while the host sends a joiner its
## world. M3b: " split" is added while the players are on more than one map, and "entering" counts
## the ticks the host sends a player the map it went to.
func _count_traffic() -> void:
	var moving: int = 0
	var acting: int = 0
	var maps: Dictionary[int, bool] = {}
	for slot: int in members:
		if members[slot].player.walking:
			moving += 1
		if members[slot].player.action_anim >= 0:
			acting += 1
		maps[members[slot].map_id] = true
	var key: String = "%d/%d" % [moving, members.size()] if acting == 0 else "act%d/%d" % [acting, members.size()]
	# M4b: a fight (a heretic not idle at home or a shot in the air on a map with players) is its own bucket.
	var fighting: bool = host.fighting() if host != null else (client != null and client.combat != null and client.combat.fighting())
	if fighting:
		key = "fight/%d" % members.size()
	if request_ticks > 0:
		request_ticks -= 1
		if acting == 0 and not fighting:
			key = "req/%d" % members.size()
	if maps.size() > 1:
		key += " split"
	if host != null and host.entering_ticks > 0:
		host.entering_ticks -= 1
		key = "entering"
	if host != null and host.joining_ticks > 0:
		host.joining_ticks -= 1
		key = "joining"
	stats.add(key, transport.pop_stats())


# --- RPC receivers (each hands over to its flow) ----------------------------------------------

## Host: a joiner introduces itself.
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_hello(payload: PackedByteArray) -> void:
	if role == Role.HOST:
		host.on_hello(multiplayer.get_remote_sender_id(), payload)


## Host (M13b): a joiner's saved character, just before its hello (NetProtocol sheet). Named so it sorts after `_rpc_refused` (see
## `_rpc_vespers`): `_rpc_hello` and `_rpc_refused` keep their numbers and an older or newer peer still hears `refused: version`.
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_sheet(payload: PackedByteArray) -> void:
	if role == Role.HOST:
		host.on_sheet(multiplayer.get_remote_sender_id(), payload)


## Host (2-4a): a joiner's look, just before its hello (NetProtocol style). Named so it sorts after `_rpc_refused` (see `_rpc_vespers`).
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_style(payload: PackedByteArray) -> void:
	if role == Role.HOST:
		host.on_style(multiplayer.get_remote_sender_id(), payload)


## Host (v21): a joiner's character name, just before its hello, and later its name of deeds (NetProtocol sign). Named so it sorts after `_rpc_refused` (see `_rpc_vespers`).
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_sign(payload: PackedByteArray) -> void:
	if role == Role.HOST:
		host.on_sign(multiplayer.get_remote_sender_id(), payload)


## Client (v21): everyone's names (NetProtocol roster). Sorts after `_rpc_refused`.
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_roster(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_roster(payload)


## Client (v21): where its death bag fell (NetProtocol stash). Sorts after `_rpc_refused`.
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_stash(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_stash(payload)


## Client: one chunk of the world snapshot (before the welcome).
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_world(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_world_chunk(payload)


## Client: admitted; the world is complete.
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_welcome(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_welcome(payload)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_refused(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_refused(payload)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_joined(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_joined(payload)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_left(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_left(payload)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_edit(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_edit(payload)


## Client (M3b): the map it went to is complete (its chunks came first); its edits follow.
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_map(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_map_entry(payload)


## Client: its own inventory as the host has it (M2b).
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_inventory(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_inventory(payload)


## Host: a client's input frames.
@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _rpc_input(payload: PackedByteArray) -> void:
	if role == Role.HOST:
		host.on_input(multiplayer.get_remote_sender_id(), payload)


## Client: a state batch (unreliable; may be late, lost or, through the link simulation, held back).
@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _rpc_state(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_state(payload)


## Client: the reliable state after everything went quiet.
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_keyframe(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_keyframe(payload)


## Client (M4b): an enemy batch of the map it is on (unreliable; may be late, lost or held back).
@rpc("authority", "call_remote", "unreliable_ordered", 3)
func _rpc_enemies(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_enemies(payload)


## Client (M4b): the reliable enemy batch (after they went quiet, after a welcome or a map entry).
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_enemy_keyframe(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_enemy_keyframe(payload)


## Client (M4b): shots let go and stopped on the map it is on.
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_shots(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_shots(payload)


## Client (M9c): its own skill state (cooldowns, the class meter) as the host has it.
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_skills(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_skills(payload)


## Client (M10b): prayer events (the surface's prayer and meditations, every player's zeal). Named "vespers", not "prayer", on
## purpose: Godot numbers a node's RPCs by their sorted names, and a version refusal only reaches an older or newer build when
## `_rpc_hello` and `_rpc_refused` keep their numbers (6 and 13 since v9; a new RPC must sort after `_rpc_refused`; tests/test_net.gd
## RPC_STABLE). "_rpc_prayer" sorted before `_rpc_refused` and a v11 client was never told `refused: version`.
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_vespers(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_prayer(payload)


## Client (M11c): the creatures in its view (unreliable; may be late, lost or held back). The names sort after `_rpc_refused` (see above).
@rpc("authority", "call_remote", "unreliable_ordered", 4)
func _rpc_wild(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_wild(payload)


## Client (M11c): the reliable creature batch (after they went quiet, after a welcome or an entry to the surface).
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_wild_keyframe(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_wild_keyframe(payload)


## Client (M11c): the world's collection as the host has it. M12c: the world message (the world's progress, 2-4a: the hour); format-29: the
## collection has its own (_rpc_world_rows).
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_tally(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_tally(payload)


## Client (format-29, v29): the collection message (NetProtocol.encode_rows: the kills, the chosen skills, the rows that changed). Its name
## sorts after `_rpc_world`, the last one before it, so no older RPC's number moved (tests/test_net.gd RPC_V28).
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_world_rows(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_world_rows(payload)


## Client (format-29, v29): a player's worn look (NetProtocol.encode_worn), to everyone when it changes. Its name sorts after
## `_rpc_world_rows`, so no older RPC's number moved (tests/test_net.gd RPC_V28).
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_worn(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_worn(payload)


## Client (v29): an elite this player fought fell (NetProtocol.encode_your_elite), to him alone. Its name sorts after `_rpc_worn`, so no older
## RPC's number moved (tests/test_net.gd RPC_V28).
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_your_elite(payload: PackedByteArray) -> void:
	if role == Role.CLIENT:
		client.on_your_elite(payload)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_go() -> void:
	if role == Role.CLIENT:
		bots.on_go()


## Host: a client's bot finished its script.
@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_done() -> void:
	if role == Role.HOST:
		bots.on_done(multiplayer.get_remote_sender_id())


## Client: the host is done; settle, write the result, leave.
@rpc("authority", "call_remote", "reliable", 0)
func _rpc_finish() -> void:
	if role == Role.CLIENT:
		bots.on_finish()


# --- RPC senders (the flows call these) --------------------------------------------------------

func send_hello(payload: PackedByteArray) -> void:
	_rpc_hello.rpc_id(1, payload)


func send_sheet(payload: PackedByteArray) -> void:
	_rpc_sheet.rpc_id(1, payload)


func send_style(payload: PackedByteArray) -> void:
	_rpc_style.rpc_id(1, payload)


func send_sign(payload: PackedByteArray) -> void:
	_rpc_sign.rpc_id(1, payload)


func send_roster(peer: int, payload: PackedByteArray) -> void:
	_rpc_roster.rpc_id(peer, payload)


## What the character brings along is no news.
func know_deeds() -> void:
	if character != null:
		own_deed = character.vow.shown()
		_own_deeds = character.vow.names.duplicate()


## The deeds of this machine's own player as they are now (Main, now and then): the others are told as another name of them is shown, and whether it was
## gained since the last look.
func tell_deeds(vow: Vow) -> void:
	if not active or local == null:
		return
	var shown: StringName = vow.shown()
	var b: int = NetProtocol.deed_byte(shown, not _own_deeds.has(shown))
	if _own_deeds.size() != vow.names.size():
		_own_deeds = vow.names.duplicate()
	if shown == own_deed:
		return
	own_deed = shown
	if role == Role.HOST:
		host.on_deed(local.slot, b)
	else:
		send_sign(NetProtocol.encode_sign(options.character_name, b))


## This machine's own player hears of his own from his own machine.
func say_deeds(fresh: Array[int]) -> void:
	deeds_told.emit(fresh.filter(func(slot: int) -> bool: return members.has(slot) and members[slot] != local))


func send_stash(peer: int, payload: PackedByteArray) -> void:
	_rpc_stash.rpc_id(peer, payload)


func send_world(peer: int, payload: PackedByteArray) -> void:
	_rpc_world.rpc_id(peer, payload)


func send_welcome(peer: int, payload: PackedByteArray) -> void:
	_rpc_welcome.rpc_id(peer, payload)


func send_refused(peer: int, payload: PackedByteArray) -> void:
	_rpc_refused.rpc_id(peer, payload)


func send_joined(peer: int, payload: PackedByteArray) -> void:
	_rpc_joined.rpc_id(peer, payload)


func send_left(peer: int, payload: PackedByteArray) -> void:
	_rpc_left.rpc_id(peer, payload)


func send_edit(peer: int, payload: PackedByteArray) -> void:
	_rpc_edit.rpc_id(peer, payload)


func send_inventory(peer: int, payload: PackedByteArray) -> void:
	_rpc_inventory.rpc_id(peer, payload)


func send_map_entry(peer: int, payload: PackedByteArray) -> void:
	_rpc_map.rpc_id(peer, payload)


## Client -> host input (through the link simulation, so it may run later; dropped once over).
func send_input(payload: PackedByteArray) -> void:
	if active and not over:
		_rpc_input.rpc_id(1, payload)


func send_state(peer: int, payload: PackedByteArray) -> void:
	_rpc_state.rpc_id(peer, payload)


func send_keyframe(peer: int, payload: PackedByteArray) -> void:
	_rpc_keyframe.rpc_id(peer, payload)


func send_enemies(peer: int, payload: PackedByteArray) -> void:
	_rpc_enemies.rpc_id(peer, payload)


func send_enemy_keyframe(peer: int, payload: PackedByteArray) -> void:
	_rpc_enemy_keyframe.rpc_id(peer, payload)


func send_shots(peer: int, payload: PackedByteArray) -> void:
	_rpc_shots.rpc_id(peer, payload)


func send_skills(peer: int, payload: PackedByteArray) -> void:
	_rpc_skills.rpc_id(peer, payload)


func send_prayer(peer: int, payload: PackedByteArray) -> void:
	_rpc_vespers.rpc_id(peer, payload)


func send_wild(peer: int, payload: PackedByteArray) -> void:
	_rpc_wild.rpc_id(peer, payload)


func send_wild_keyframe(peer: int, payload: PackedByteArray) -> void:
	_rpc_wild_keyframe.rpc_id(peer, payload)


func send_tally(peer: int, payload: PackedByteArray) -> void:
	_rpc_tally.rpc_id(peer, payload)


func send_world_rows(peer: int, payload: PackedByteArray) -> void:
	_rpc_world_rows.rpc_id(peer, payload)


func send_worn(peer: int, payload: PackedByteArray) -> void:
	_rpc_worn.rpc_id(peer, payload)


func send_your_elite(peer: int, payload: PackedByteArray) -> void:
	_rpc_your_elite.rpc_id(peer, payload)


func send_go(peer: int) -> void:
	_rpc_go.rpc_id(peer)


func send_done() -> void:
	_rpc_done.rpc_id(1)


func send_finish(peer: int) -> void:
	_rpc_finish.rpc_id(peer)


# --- ending ----------------------------------------------------------------------------------

func end_session(reason: String, code: int) -> void:
	if over:
		return
	over = true
	end_reason = reason
	if role == Role.CLIENT or not bots.finishing:
		bots.write_result(reason)
	log_event("ended", "reason=\"%s\" code=%d ticks=%d" % [reason, code, tick])
	# Not inside an RPC handler (SceneMultiplayer is polling then): close on the next idle step.
	_close_and_emit.call_deferred(reason, code)


func _close_and_emit(reason: String, code: int) -> void:
	close()
	ended.emit(reason, code)


## Closes the connection (offline afterwards). Players stay where they are.
func close() -> void:
	active = false
	if multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.disconnect(_on_peer_connected)
		multiplayer.peer_disconnected.disconnect(_on_peer_disconnected)
		multiplayer.server_disconnected.disconnect(_on_server_disconnected)
	if transport != null:
		transport.close()
	link.clear()


## After losing the host without --net-out: keep playing alone (own player on the local keys,
## the other players removed).
func continue_offline() -> void:
	for slot: int in slots():
		if members[slot] != local:
			remove_member(slot)
	if local != null:
		local.player.local_input = true
		local.player.controls = true
	local_ops.clear()
	if client != null:
		client.drop_combat()  # M4b: the heretics were the host's; Main sets up its own offline combat
	if world != null and world.data != null and world.data.progress != null:
		world.data.progress.people = 1
	log_event("offline", "playing on alone")
	role = Role.OFFLINE


func _exit_tree() -> void:
	if role != Role.OFFLINE and not over:
		over = true
		close()


# --- players ---------------------------------------------------------------------------------

## A player on map `map_id`. The host puts it into that map's world (it steps there); a client into the
## world it shows, hidden unless it is on the client's own map (the client has no other map). 2-4a: in its own colours (`look`:
## NetProtocol.look_code).
func add_member(slot: int, peer_id: int, class_id: String, pos: Vector2, facing: int,
		map_id: int = Config.MAP_SURFACE, look: int = 0) -> NetMember:
	var w: GameWorld = view_world() if role == Role.CLIENT else world_of(map_id)
	if w == null:
		w = world
	var m: NetMember = NetMember.create(w.data, w.entities, slot, peer_id, class_id, pos, facing)
	m.map_id = map_id
	m.look = look
	if look != 0:
		m.player.character.set_colors(NetProtocol.look_hair(look), NetProtocol.look_outfit(look))
	m.player.skills_on = true  # M9c: the skill kit (the host's clock: SessionHost; a client draws the others' wards)
	members[slot] = m
	if role == Role.CLIENT and local != null:
		m.player.visible = map_id == local.map_id
	return m


## M3b: puts member `m`'s Player node under world `w`'s entities (y-sorted with that map's things).
static func move_player_node(m: NetMember, w: GameWorld) -> void:
	var p: Player = m.player
	if p.get_parent() == w.entities:
		return
	if p.get_parent() != null:
		p.get_parent().remove_child(p)
	w.entities.add_child(p)


func remove_member(slot: int) -> void:
	if not members.has(slot):
		return
	var m: NetMember = members[slot]
	members.erase(slot)
	m.remove_player()


func slots() -> Array[int]:
	var out: Array[int] = []
	out.assign(members.keys())
	out.sort()
	return out


# --- results and logs ------------------------------------------------------------------------

func positions_hash() -> String:
	return SessionReport.positions_hash(members)


func result(reason: String) -> Dictionary:
	return SessionReport.build(self, reason)


## The page of the local player's class had opened choice skills up to `was` (-1: nobody had looked yet) and has up to `now`; `first`: his class has just got
## its first in this world, however far the page was. Says what is new to him (choices_opened).
func tell_choices(was: int, now: int, first: bool) -> void:
	var from: int = 0 if first else was if was >= 0 else now
	if from < now:
		choices_opened.emit(from, now)


func log_event(event: String, text: String) -> void:
	if CliOptions.lines():  # perf [17]: --quiet-lines
		print("EVENSONG_NET %s %s %s" % [instance_name(), event, text])


## Audit 12-11 #62: the world hash an edit's log line carries: the map's content hash in a session test (--net-out: the real sessions read
## it), else "-" (an md5 of the whole map for each edit cost a purification of 50 edits a frame on the host and every client there).
func edit_hash_text(data: WorldData) -> String:
	return data.content_hash().left(12) if options != null and not options.net_out.is_empty() else "-"
