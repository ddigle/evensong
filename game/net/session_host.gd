class_name SessionHost
extends RefCounted
## Host flow of the session (net/session.gd holds the shared state and the RPC table): admitting
## or refusing joiners, streaming each joiner its world snapshot and then welcoming it, world edits,
## input frames, the host tick and the state batches, dropping silent connections.
##
## A joiner's way in: hello -> admitted (roster slot, a member at its spawn slot, the other players
## hear "joined") -> the world packed at that moment (WorldSnapshot) goes out in chunks, at most
## Config.NET_SNAPSHOT_CHUNKS_PER_TICK per tick -> after the last chunk, in the same tick: welcome
## (players as they are now, the snapshot's edit log position) + every edit made since the snapshot.
## Only then does it count as a remote peer (state batches, edits, joined / left, go): everything
## on the reliable channel reaches it after the world, in order.
##
## M2b: each tick the host builds its own player's frame from its keys / mouse / bot (Player.make_frame)
## and runs it like a client's: run_frame() checks the frame's request at that frame's position and
## applies it before the frame is stepped (PlayerSim.step). Use: the slot must hold a tool, the target
## tile must be next to the feet, no action may still be playing ("busy"); a refused use is simply not
## started (the client's prediction is corrected by the next state). Select, pick up, drop and give
## also pass the request rate (NetMember tokens, "rate"); give from a client only in debug builds or
## with --test-allow-give ("give off"). World changes go out as numbered edits (apply_world_edit); a
## member whose inventory changed gets it after the tick (ack = its last handled frame). Members are
## handled in slot order, frames in seq order, edits applied at once: two players picking up the same
## thing in one tick -> the lower slot gets it, the other finds nothing.
##
## M3a: a USE of a placeable (the torch) places it on the target tile (WorldItems.place, request rate
## like pick up) instead of starting an action; a pickaxe swing that lands (Mining.impact_tick) mines
## (items/mining.gd): on the surface there are no walls, so nothing changes there.
##
## M3b (maps): every member is on a map (NetMember.map_id) and every request runs on that map's data.
## A request aimed at a tile names the map it was aimed on; on any other map it is refused ("wrong
## map": frames a client made before it heard that it moved, or a forged id). TRAVEL (F on the
## entrance / the exit stairs): request rate like pick up, refused while the member's last map entry
## is still streaming ("still loading"), then WorldItems.travel (in reach, a way there). Applied at
## once: the member moves to the other map's arrival point (its Player node into that map's world),
## the frame then steps there. A client gets that map like a joiner gets the world: a stream of the
## map's snapshot (WorldSnapshot, the same chunks and rate), then the map entry (its own state there),
## then that map's edits made since the snapshot. Edits are numbered per map and go only to the
## members on that map whose entry is complete (peers_on). Mining is checked twice: the use (tool in
## the slot, the target next to the feet, not busy: one swing at a time, so the action's length is
## its rate) and the swing that lands (a wall there whose hardness is within the class's cap). Two
## swings landing on one tile in one tick: members in slot order, edits at once, so the lower slot's
## breaks it and the other one finds no wall.
##
## M4b (combat): every member (the host's own player too) gets its class weapon when it joins
## (Config.START_WEAPON_SLOT). One Arena per map (combat/arena.gd), stepped each tick after every member's
## frames when someone is on that map, like offline. Frames carry the dash, F held and a USE's aim; the
## host checks them where it checks the rest: a request while down or dead is refused ("down"), a use while
## dashing or staggered is "busy". On a weapon's hit frame (Combat.impact_tick) the host resolves the
## attack from its own state of that player at that tick (Arena.player_attack: the reach, the arc and the
## walls measured from where the host has the player, the aim the frame carried; the pickaxe aimed at a
## wall mines instead, M4a's rule). Hits on players, revives (F held, Arena), deaths (the bag:
## WorldItems.death_drop, world edits) and respawns (PlayerSim.respawn at the member's spawn slot on the
## surface; from the dungeon the member is moved there and its client is sent the surface) all happen
## here, on host time, with no rewind but a guest's blow by hand (FoeTrail; README "M4b 판정"). M4-fix: while a member's timers run its frames
## are held to host time (run_client_frames: never ahead of it; more than Config.NET_HOST_STEPS_AFTER_TICKS
## behind, the host steps it itself), so a client can neither hold its down time, its invulnerability or its
## respawn by not sending (or by sending a frame now and then), nor cut its stagger or its dash cooldown
## short with saved-up frames. A map whose last player leaves is emptied (Arena.on_emptied: attacks stop
## without their knife, shots in the air are gone).
## What clients get: the vitals in every state batch (NetProtocol's vitals block), each map's enemies as
## an enemy batch to the members on that map (peers_on) every Config.NET_STATE_HZ tick while they change,
## at once on a tick an attack starts (Config.NET_ENEMY_SEND_ON_ATTACK), a reliable keyframe when they stop,
## and a keyframe right after a welcome or a map entry (with the shots in flight); the shot events of each
## map (let go, stopped) at the end of the tick.
##
## M6b (potions and crafting): a USE of a potion is a drink (the host checks it like a tool's use: in reach,
## not busy, and Potions.drink_refusal: not at full HP), THROW (the skill key 1) a throw (Potions.throw_refusal:
## a potion, the herbalist's; in reach, not busy; the point it goes to rides along and is clamped to
## Config.THROW_RANGE_PX from where the host has the thrower when it leaves the hand). On the effect / release
## frame the host runs Potions.release (the offline rule): the potion is used, the drink works, the bottle goes
## into the map's arena, whose thrown / broke events go out with the shot events. CRAFT (the crafting panel):
## request rate, then a station of the recipe's kind within reach of where the host has the player on that map
## (Crafting.station_of_kind_near, M6-fix) and Crafting.craft on its inventory and the chests beside that station (class, grades, inputs, room); the
## owner gets its inventory. The alchemy table is placed like a torch (WorldItems.place with the bodies on that map). The
## effects travel in the vitals block (players) and the enemy batches (a heretic's poison); a late client and a
## map entry get the bottles in the air and the splashes being shown as events after the enemy keyframe.
##
## M5c (farming, purification and moving the altar: M5a / M5b offline first, here the host decides): one Farm per map
## (world/farm.gd, farm_of), stepped every tick after the arenas (Config.FARM_RUNS_WITHOUT_PLAYERS: every map); its
## edits (a stage, a crop withering or reviving, a tile drying) go out like any other world edit of that map. A seed's
## USE plants (request rate like a torch, Farm.plant: ● R37 the poison herb for the herbalist only, tilled soil in the
## light); the hoe's and the watering can's landing frames till and water, the sickle's on a crop harvests (Farming.
## is_harvest_swing, the grade by who cuts it), all on the host's state of the player then. A wild herb picked gives its
## seed (Farming.seeds_from_wild). Holy water's USE (Purify.holy_water_refusal: in reach, something corrupted there; not
## busy) plays its action and purifies on its effect frame (Purify.pour); CHANNEL starts the paladin's channel when
## Purify.channel_refusal allows (the class, corruption on or next to the feet tile) and PlayerSim runs it from the
## member's frames like an action; on CHANNEL_DONE the host purifies around its tile (Purify.channel_done). Purified
## tiles are edits; the map's arena follows (Arena.sync_world: its spawn tiles). ALTAR_LIFT picks the altar up when the
## host counted Config.ALTAR_PICKUP_HOLD_TICKS frames of F held itself (NetMember.altar_hold) and AltarMove.pickup_refusal
## allows; the carrier is the host's state (Player.carrying_altar, in its state's held byte); ALTAR_PLACE puts it down
## where AltarMove.place_refusal allows with the host's bodies and heretics. A carrier going down (or leaving) sets it down
## near it (AltarMove.set_down_rect); while it is carried nobody respawns (they wait), joiners appear at the spawn slots
## of where it was picked up, and the carrier may not travel, channel, use or throw.
##
## M7c (the workbench chain, gear, the chest, building, doors and trees: M7a / M7b offline first, here the host decides): a
## USE of a station or the chest places it like the alchemy table (WorldItems.place; the chest only in the light); CRAFT
## takes every recipe (the chain, the repairs, the build pieces; HAND needs no station); a USE of a build piece builds
## (Building.build with the other players' and the heretics' feet, the carried-altar slots and the M7c clearance: no other
## player within Config.BLOCK_CLEARANCE_PX); DEMOLISH (right-click) takes a built piece down (Building.demolish); DOOR (F on a
## door) opens or closes it (Building.toggle_door, the same clearance on closing); ARMOR puts the armour on or takes it off
## (Gear.equip / unequip); CHEST stores or takes one stack at a chest the player stands at (Storage.transfer). All of them pay
## the request budget like a pick up ("rate"). The axe's landing frame chops (one Forest per map, forest_of: its stumps grow
## back every tick, like the farms). A weapon's hit frame attacks with its tier-1 damage and wears it (Gear.attack_damage /
## wear_weapon), the worn armour takes its part of a knife hit and wears (Player.take_hit, gear_on), a death wears what was
## on (Gear.in_use, wear_on_death): the owner gets its inventory (durability and the armour slot ride in it, NetProtocol
## v8). Built pieces, doors, trees, stumps and stations are cell edits of their map; a chest's contents change by chest slot
## edits (EditLog.Kind.CHEST) that go to that map's players, and the snapshot carries every chest's contents, so a late
## joiner or a player entering the map gets them. Members are handled in slot order and every edit is applied at once: two
## players taking the same stack in one tick, the lower slot gets it and the other finds the slot empty (nothing doubles,
## nothing is lost).
##
## M8b (the merchant and his shop: M8a offline first, here the host decides): the host puts the merchant beside the altar on the
## surface when it opens (Merchant.settle_edits straight into the world before anyone joins, like --test-build: every joiner
## gets him with its snapshot) together with the world's one shop (WorldData.shop: his stock, its game clock stepped every tick
## after the forests, the offline Main's order). Putting the altar down moves him by the same rule (cell edits to the surface's
## players); while it is carried he waits. BUY and SELL (the open shop panel's clicks) pay the request budget like a pick up
## ("rate"), then: the surface (Merchant.WHY_SURFACE), the merchant standing on the request's tile (Shop.WHY_NO_MERCHANT),
## the player within Config.STATION_REACH_TILES of him (the open panel's rule, Merchant.still_at: WorldItems.WHY_REACH), then
## Shop.buy / sell on its inventory (stock, money, room, what he sells and buys: all or nothing, the Korean refusals). A buy's
## new count left is a shop stock edit (EditLog.Kind.SHOP) to the surface's players, a restock one per offer that changed; the
## owner gets its inventory. Members run in slot order and the edits apply at once: two players buying the last one in one
## tick, the lower slot gets it and the other is refused (Shop.WHY_SOLD_OUT), its money untouched.
##
## M9c (the class skills: M9a / M9b offline first, here the host decides): every member has the skill kit (Player.skills_on) and
## its skill clock runs on host time (skills_clock_external: once a host tick before the frames, _tick_skills), every arena keeps
## threat (Arena.threat_on). SKILL (the skill keys 1 2 3 R) pays the request budget ("rate"), then its target tile must be in reach
## (it only turns the player) and the offline rule runs on the host's own state (_skill: Skills.prepare with the members on that
## map in slot order: the class's kit decides the skill of the slot, so no client can play another class's skill; the held class
## weapon is the host's selection; down, dead, carrying, busy, the cooldown, the resource; the near-cursor ally from the host's
## positions; a point skill's point pulled in from where the host has the caster). THROW (the herbalist's key 1) runs the same
## refusals and, for a healing or buff potion, throws at the ally nearest the frame's cursor (● §2.1 R42). The skill's action plays
## like a USE's; its impact frame lands it on the map's arena (_skill_impact: Skills.land, the offline rule), a melee skill's shrine
## edits go out like a swing's, a worn weapon or spent herbs send the owner its inventory. Mining feeds the miner's endurance. What
## clients draw: the skill shots' and the arena's bursts, strikes, zones, zone ends and wards as shot events (Arena.skill_events,
## at the end of the tick), the heretics' stun, slow and taunt as marks in the enemy batches; a late joiner and a map entry get
## what still shows (send_combat_snapshot). Each client gets its own cooldowns and meter in the skills message (_send_skills).
##
## M10b (the group prayer and meditation: M10a offline first, here the host decides): the host keeps the surface altar's one Prayer
## (items/prayer.gd, `prayer`: answers by request, a lag allowance) and steps it every tick after the carriers (offline Main's
## order: combat, carriers, prayer). PRAY (an F tap its machine saw untaken at the altar) pays the request budget and runs the
## offline tap on the host's own state of the member (Prayer.tap: leave, quit, join, start or meditate, with every refusal: a
## non-cleric's tap meditates, a tap outside the circle is refused, faith, combat, zeal, the gather, a full circle). ANSWER (a
## participant's key on its turn) pays the budget and is taken by Prayer.submit (this prayer and turn, open, its own, once); the
## step judges it within the window and Config.PRAYER_ANSWER_LAG_TICKS. A hit (Player.hurt) is the prayer's too (on_hurt). While a
## member prays every other request of its is refused (Config.PRAYER_REFUSES_REQUESTS) and nobody lifts the altar while a prayer
## or a meditation is under way (Prayer.blocks_lift). What happened goes out at the end of the tick as prayer events
## (_send_prayer: to the surface's clients) and each player's zeal as it is given or ends early (to every client); a welcome and an
## entry to the surface get the prayer under way since its start, the meditations and the zeals (send_prayer_snapshot).
##
## M11c (hunting, the rare zone, capture, the collection: M11a / M11b offline first, here the host decides): the surface's Arena holds the
## world's herd (combat/creatures.gd, its own random stream from the world seed), stepped every tick after the arenas (the offline Main's
## order) whoever is on the surface, so every attack path hits creatures on the host's state and clock. A kill's drops are ordinary drop
## edits, whoever's class the killing blow was. CAPTURE (a click with the snare) pays the request budget and runs the offline
## Capture.refusal on the host's own state of that player and that creature id (_capture): class, a snare in that hotbar slot, the creature,
## its reach, its HP, up, not carrying, not praying; the action's start holds the creature (Capture.begin), its impact frame takes it
## (_capture_land: Capture.land). The world's one Collection is on every map's data (_setup_collection): the host tells it what the
## members hold (_note_collection), its arrow and defence benefits are read where the hits are worked out, the restock in _step_shop.
## What clients get: on a state batch tick the creatures within Config.NET_CREATURE_VIEW_PX of their player, while those change, then a
## reliable keyframe (_send_creatures, one StateBroadcast per member: a herd wandering elsewhere sends nothing), and a keyframe on
## arriving on the surface (send_combat_snapshot); the collection, absolute, to every client on any change (_send_collection) and right
## after a welcome or a map entry (send_collection_snapshot). format-29: the collection message names every row of the table for someone
## who just arrived and after that the rows that changed (_collection_told); the world message goes without the collection (_send_world).
##
## M12c (the boss, the cracked pillars, the relic and the altar's tier: M12a / M12b offline first, here the host decides): the world's one
## WorldProgress is on every map's data (_setup_progress: the altar's tier, the boss defeated; --test-altar-tier) and the dungeon's arena owns
## the boss fight (combat/boss_fight.gd, _setup_combat: its room and pillars from the world seed, --test-boss-hp / --test-boss-attack /
## --test-pillar-hits), stepped with the arena, so every attack path and skill of every member reaches the boss and the pillars on the host's
## state and clock (a non-miner's blow on a pillar is refused there: the refused mark goes to every client). Its body rides in the dungeon's
## enemy batch (the boss block: _send_enemies, NetProtocol.boss_of), what clients draw goes out as the arena's shot events (an attack's start
## with its telegraph, a stop, a bolt let go and stopped, a burning circle, a pillar's state after a blow, a refusal, its dust, its debris,
## its restoring), a member arriving on the dungeon gets the fight as it is (send_combat_snapshot: the boss in the keyframe, the attack under
## way, the bolts, circles and pillars as events) and the dungeon's snapshot carries the boss site. The kill gives every member on the dungeon
## its relics (BossFight._give_relics into the host's inventories: _step_boss sends them; one that does not fit lies down as a drop edit) and
## sets the world's flag. The altar upgrade is the relic bench's CRAFT (_craft with the world's progress: the bench in reach, the relic held,
## the tier below the slice's maximum, all or nothing); its success redraws the host's light and altar and syncs the surface's arena
## (_altar_raised). The tier and the flag go to every client in the world message (_send_world) when they change and
## after a welcome or a map entry; the surface's snapshot carries them too.
## 2-4c: the second dungeon's arena owns the corrupted saint the same way (BossFight.setup_for by map: its block in that map's batch, its
## events, its site in that map's snapshot, its own relic, its flag boss2_defeated, which stops entrance 2's spread); --boss2 opens entrance 2
## and readies every member for it, and the test flags reach it (--test-pillar-hits: the saint's with --boss2). The file's BOS2 is its live
## fight (WorldSave.capture).
##
## M13b (saving in sessions: the world is the host's, every character its player's device's, ● R54): a host that opened a saved world
## (NetSession.loaded, Main reads the file) sets its sims up on the loaded maps as for a new world and then puts the saved state into them
## (_apply_loaded_combat in _setup_combat before the test flags, the fields' and stumps' timers in _setup_farms / _setup_forests,
## _apply_loaded_rest: the shop's clock, the prayers, the deaths), offline Main._apply_loaded's order; Main writes the world from them
## (live_world). Its own saved character goes into its player after the start kit (NetSession.character). A joiner's character comes as the
## sheet before its hello (on_sheet keeps it per peer, bounded); on_hello reads it after the version and the class rule and refuses one that
## does not read ("character", with the reason: sizes, item ids, counts, grades, durability, slots, the class the hello says, the version);
## one that reads replaces the start kit in the new member's inventory, and the host owns it from then on as before. ● One player per class
## at a time: the roster refuses a class a connected player holds (the host's own included) as "class_taken" with the classes taken; a
## leaver frees its class (and Main writes the world: client_left).
##
## 2-4a (day and night, the heretic kinds and elites, the corruption's spread: 2-3's offline rules, here the host decides; what both set up is
## WorldRules): `day` is the surface's one clock (Main's, NetSession.day), stepped every tick whatever map anyone is on (_step_day, before the
## arenas: they read its night); the world message carries it after a welcome, a map entry and at each change of its phase, a client works out
## the hour between. `spread` takes its tiles on the game clock (_step_spread, after the prayer, before the farms) as the surface's edits, its
## small shrines and the second entrance put down before anyone can join (_setup_spread; --test-no-spread: none of it). The arenas play the
## kinds (their caps and intervals by the players on the map: Arena.people_pct; PROVISIONAL: HP and spread speed are the solo ones): what a heretic
## does rides in its record of the batch, what it lets go or leaves is a shot event at its start and one at an early end
## (Arena.foe_snapshot_events for an arriving member, with the original starts). The world file gets the clock and the spread as they are.

## The boss a FIGHT event names -> the one a vow names (_send_fights).
const VOW_BOSS: Dictionary[int, StringName] = {WorldProgress.BOSS_LEADER: Config.CALL_LEADER, WorldProgress.BOSS_SAINT: Config.CALL_SAINT, FightRecord.TOMB: Config.TOMB_ROOT}
## M4b: why a request is refused while its player is down or dead.
const WHY_DOWN: String = "down"
## M8 review: a SELL whose slot holds another item or grade than the one its sender showed there (NetProtocol.shows).
const WHY_SLOT_CHANGED: String = "the slot changed"


## A joiner whose hello waits (_wait_for_ghost).
class Held:
	extends RefCounted
	var hello: PackedByteArray
	var ghost: int = 0  # the member's peer it may take the place of
	var ticks: int = 0  # how long it has waited: the host's own ticks, as after a host that stood still the answer has yet to be read


## A joiner whose world is still being sent, or (M3b, `entry`) a member being sent the map it went to.
class Stream:
	extends RefCounted
	var peer: int = 0
	var slot: int = 0
	## M3b: the map being sent, and whether this is a map entry (true) or the join (false).
	var map: int = Config.MAP_SURFACE
	var entry: bool = false
	var snapshot: WorldSnapshot.Packed
	var sender: WorldSnapshot.Sender
	## Edit log position when the snapshot was taken.
	var edit_position: int = 0
	var started_ms: int = 0
	## Host ticks that sent chunks to this joiner.
	var ticks: int = 0


var s: NetSession
var roster: Roster
## Batch / keyframe / quiet decisions.
var broadcast: StateBroadcast = StateBroadcast.new()
var refusals: Dictionary[String, int] = {}
## Joiners still receiving their world, and (M3b) members still receiving the map they went to, by peer.
var streams: Dictionary[int, Stream] = {}
var snapshots_sent: int = 0
## M3b: map entries completed, travels done.
var map_entries: int = 0
var travels: int = 0
var snapshot_bytes_sent: int = 0
## Every finished stream, for the test results: slot, chunks, ticks, edit position, catch-up edits
## (the last Config.NET_STREAM_RECORDS_MAX).
var streams_done: Array[Dictionary] = []
## Ticks whose traffic still counts as joining (NetStats bucket "joining", not "<moving>/<players>"):
## the tick that sent chunks or a welcome and the next two, since ENet sends at the end of the frame
## and the bytes are counted on the next tick.
var joining_ticks: int = 0
## M3b: the same for map entries (NetStats bucket "entering").
var entering_ticks: int = 0

var connected_ms: Dictionary[int, int] = {}
var refused_ms: Dictionary[int, int] = {}
## Audit 12-11 #49: when each member that sent LEAVE did (ms; _drop_silent_peers cuts one still connected past Config.NET_LEAVE_GRACE_SEC).
var leaving_ms: Dictionary[int, int] = {}
var held: Dictionary[int, Held] = {}  # by peer: a joiner that waits (_wait_for_ghost)
## Gatherables picked and drops picked up (whole or in part) in this session, for the results.
var pickups: int = 0
var _last_take_usec: int = 0
## Something a request changed this tick (a selection shows in the state batch: not quiet).
var _changed: bool = false
## The classes whose turn at the smith's grindstone was today (_hone), but for the host's own (WorldProgress.MARK_HONED: its world's file has that): by
## class, so one who left and came back has had his.
var _honed: Array[String] = []
## Remote frames handled this tick (each moves the acknowledgement in the next state batch).
var _frames: int = 0
## M4b: the arenas, their views and their enemy broadcasts by map; deaths so far (the bag's seed);
## counters for the results.
var arenas: Dictionary[int, Arena] = {}
var views: Dictionary[int, CombatView] = {}
var enemy_casts: Dictionary[int, StateBroadcast] = {}
var deaths: int = 0
var enemy_batches_sent: int = 0
var enemy_keyframes_sent: int = 0
var enemy_urgent_sends: int = 0
var shot_messages_sent: int = 0
## M5c: the farms by map; where the altar was last picked up (joiners appear around it while it is carried; the last
## place a set-down falls back to); counters: tiles purified, altar lifts and puts.
var farms: Dictionary[int, Farm] = {}
var altar_home: Rect2i = Rect2i()
var purified: int = 0
var altar_lifts: int = 0
var altar_puts: int = 0
## M7c: the forests by map (the trees' swings, the stumps' regrowth); counters: pieces built and taken down, doors opened
## and closed, chest moves, trees felled.
var forests: Dictionary[int, Forest] = {}
var builds_done: int = 0
var demolished: int = 0
var doors_toggled: int = 0
var chest_moves: int = 0
var felled: int = 0
## M8b: buys and sales done, restocks, how often the merchant moved (the start included), refused shop requests by reason.
var buys: int = 0
var sales: int = 0
var restocks: int = 0
var merchant_moves: int = 0
var shop_refusals: Dictionary[String, int] = {}
## M9c: skills landed (by skill id), fizzled (by reason), skills messages sent and their bytes.
var skills_landed: Dictionary[String, int] = {}
var skills_fizzled: Dictionary[String, int] = {}
var skills_msgs_sent: int = 0
var skills_bytes_sent: int = 0
## M10b: the surface altar's prayer; the events of this tick for the surface's clients; the prayer under way (or still shown)
## since its START and the meditations under way (by slot), for a welcome or an entry (send_prayer_snapshot); the peers that got
## the snapshot this tick (they have this tick's events in it); node instance id -> slot of every member seen (a leaving
## member's events still name its slot); counters: tap and answer refusals by reason, prayer messages and bytes, every answer
## taken with the window tick it came at (1 = the tick after its turn opened).
var prayer: Prayer
var _prayer_out: Array[NetProtocol.PrayerEvent] = []
var _prayer_history: Array[NetProtocol.PrayerEvent] = []
var _meditations: Dictionary[int, NetProtocol.PrayerEvent] = {}
var _prayer_fresh: Dictionary[int, bool] = {}
var _slot_by_id: Dictionary[int, int] = {}
var prayer_refusals: Dictionary[String, int] = {}
var prayer_msgs_sent: int = 0
var prayer_bytes_sent: int = 0
var answer_ticks: Array[int] = []
var _answer_keys: Vector2i = Vector2i.ZERO
## M11c: creature batches and keyframes sent and their bytes, kills and captures, refused captures by reason, collection messages, the
## collection's revision last sent.
var creature_batches_sent: int = 0
var creature_keyframes_sent: int = 0
var creature_bytes_sent: int = 0
var hunt_kills: int = 0
var hunt_refused: int = 0
var captures: int = 0
var capture_refusals: Dictionary[String, int] = {}
var collection_msgs_sent: int = 0
var _collection_sent: int = -1
var _collection_at: int = -Config.NET_COLLECTION_COUNT_TICKS
## format-29: the collection as the clients were last told (a collection message names the rows that are not as they are here).
var _collection_told: Collection = Collection.new()
## M12c: the progress revision last sent in the world message, the boss kills whose relics went out (2-4c: by map), upgrades done, boss
## log lines.
var _progress_sent: int = -1
var _lamps_sent: int = 0  # the evening of lamps (LampEvening.word), as the world message said it last
var _set_out_sent: int = 0  # when tonight's pilgrim set out, as the world message said it last
var _boss_kills_seen: Dictionary[int, int] = {}
var upgrades: int = 0
var boss_lines: int = 0
## M13b: joiners' characters waiting for their hello (raw sheet bytes by peer, cut one byte past Config.NET_SHEET_MAX_BYTES), the
## characters that came in (the host's own included), and the character each slot brought (its name, "new" for a new one; results).
var pending_sheets: Dictionary[int, PackedByteArray] = {}
var characters_in: int = 0
var character_names: Dictionary[int, String] = {}
## 2-4a: joiners' looks waiting for their hello (by peer; none: the drawn colours).
var pending_styles: Dictionary[int, int] = {}
## Playtest together-7 (v21): joiners' character names waiting for their hello (by peer; none: "").
var pending_names: Dictionary[int, String] = {}
var pending_deeds: Dictionary[int, StringName] = {}
## PROVISIONAL: so long after somebody's name of deeds changed all are told (ticks): friends who won a fight together gain theirs within one message.
const DEEDS_WAIT_TICKS: int = 60
## When that is due (-1 = nothing to tell), who gained his since the last time, and by slot what each was already said to have: a name is news once.
var _deeds_at: int = -1
var _deeds_new: Array[int] = []
var _deeds_said: Dictionary[int, Array] = {}
## M13 review: LEAVE requests run (_leave).
var leaves: int = 0
## 2-4a: the surface's clock (NetSession.day, or one of its own in a rig without), the phase last sent in the world message; the corruption's
## spread (null: --test-no-spread); for the results: the heretic kinds that were on a played map ("<kind>" or "elite <kind>" -> how many),
## the heretics' events sent by name, the most live heretics on each map.
var day: DayClock = null
var _deer_told: int = -1  # the day those on the surface were told of the deer (DeerHerd)
var _phase_sent: int = -1
## format-29: the bosses lying called back as the clients were last told (called_bits).
var _calls_sent: int = 0
## The same of where the relics are (relic_places), as last looked, and when.
var _relics_sent: int = 0
var _relics: int = 0
var _relics_at: int = -RELICS_LOOK_TICKS
## PROVISIONAL (not in the docs): how often the host looks through the maps for a relic. Half a second, as Main looks for the stations.
const RELICS_LOOK_TICKS: int = 30
var spread: CorruptionSpread = null
## The night's falling star: this machine puts down what it leaves.
var star: FallingStar = FallingStar.new()
## How the night goes for the lamps of the pilgrims' road: who was on the surface or not, every machine is told as the day breaks (_break_day).
var lamp_night: LampNight = LampNight.new()
var first_field: FirstField = FirstField.new()
var _field_told: int = -1  # its number as the guests know it
## And on the night many fall, all of them (Main shows its own player the same).
var shower: StarShower = StarShower.new()
var kinds_seen: Dictionary[String, int] = {}
var _kind_ids: Dictionary[Vector2i, bool] = {}
var fx_seen: Dictionary[String, int] = {}
var alive_max: Dictionary[int, int] = {}


func _init(p_session: NetSession) -> void:
	s = p_session
	roster = Roster.new(s.options.max_players, s.options.test_duplicate_classes)
	if s.day == null:
		s.day = DayClock.new()  # 2-4a: a test rig that ticks without on_opened (Main hands over its own clock before start)
	day = s.day


func on_opened() -> void:
	if s.day == null:
		s.day = DayClock.new()
	day = s.day  # 2-4a
	s.choice_on = s.options.test_choice
	_setup_progress()  # M12c: before the arenas (their light reads the tier, the fight the flag) and 2-4a the spread (its sources read it)
	_setup_spread()  # 2-4a: before anyone stands on the surface, as offline
	var slot: int = roster.admit(1, s.local_class())
	s.local = s.add_member(slot, 1, s.local_class(), spawn_feet(slot), Config.SPAWN_FACING, Config.MAP_SURFACE, s.local_look())
	s.names[slot] = s.options.character_name if NetProtocol.valid_name(s.options.character_name) else ""  # v21: the room's names
	s.know_deeds()
	s.deeds[slot] = s.own_deed
	_deeds_said[slot] = [s.own_deed]
	s.local.player.potions_on = true  # M6b: the host's own player drinks and throws (its frames go through run_frame)
	s.local.player.party_provider = _local_party  # M9c: the near-cursor pick of its own frames (Main may set the same)
	s.local.player.farming_on = true  # M5c: and farms, purifies, carries the altar
	s.local.player.purify_on = true
	s.local.player.capture_on = true  # M11c: its click runs through Capture.refusal here too, then the CAPTURE request (run_frame)
	s.local.player.herd_provider = _local_herd
	var before: int = Config.MAP_DUNGEON2 if s.options.boss2 else s.options.before_way
	if before > 0 and SurfaceGen.way_to(s.world.data, before).has_area():
		# 2-4b: --dungeon2 as offline Main._apply_test_options: once the spread has put entrance 2 down, it opens (tier 1, unless
		# --test-altar-tier) and the host stands in front of it. Before the arenas: their light reads the tier. 2-4c: --boss2 too (then
		# down beside the saint's room: _put_at_saint).
		if s.options.test_altar_tier < 0:
			world_progress().altar_tier = maxi(world_progress().altar_tier, Config.tier_to(before))
			s.world.altar_tier_changed()
		s.local.player.teleport(s.world.arrival_point(before))
	_equip(s.local)
	if s.character != null and s.character.class_id == s.local.class_id:
		s.character.to_inventory(s.local.player.inventory)  # M13b: the host's own saved character (its start kit only when it was made)
		s.local.worn_look = Gear.look_of(s.local.player.inventory)  # format-29: what a joiner's welcome says of it
		s.local.player.vitals.hp = s.character.hp  # R82 (p2-base-q2): the HP it left with
		s.local.player.entered()
		characters_in += 1
	_ready_kit(s.local)
	_setup_combat()
	_setup_test_creatures()  # M11c
	_setup_farms()
	_setup_forests()  # M7c
	raise_village(false)  # R92: before the merchant looks for his tile
	_setup_shop()  # M8b: after the test pieces (the merchant's tile keeps off them)
	_setup_prayer()  # M10b
	_apply_loaded_rest()  # M13b: the saved world's shop clock, prayers made, deaths (its arenas, herd, boss, fields, stumps: in the setups)
	day.take_options(s.options)  # 2-4a: --time on top of the world's hour
	s.log_event("time", "%s tick=%d" % [day.describe(), s.tick])
	if spread != null:
		s.log_event("spread", "start %s" % spread.describe())
	s.active = true
	_last_take_usec = Time.get_ticks_usec()
	s.log_event("hosting", "port=%d slot=%d class=%s" % [s.options.port, slot, s.local.class_id])
	s.local_player_ready.emit(s.local.player)
	_put_at_saint()  # 2-4c: after Main has the player (it shows the map the move puts it on)
	s.bots.mark("ready")
	if s.options.net_start <= 0:
		s.bots.start_bots()


func on_peer_connected(peer_id: int) -> void:
	connected_ms[peer_id] = Time.get_ticks_msec()


func on_peer_disconnected(peer_id: int) -> void:
	connected_ms.erase(peer_id)
	refused_ms.erase(peer_id)
	leaving_ms.erase(peer_id)
	_let_go_of(peer_id)
	streams.erase(peer_id)
	pending_sheets.erase(peer_id)  # M13b: a character that came without its hello
	pending_styles.erase(peer_id)
	pending_names.erase(peer_id)
	pending_deeds.erase(peer_id)
	if not roster.has(peer_id):
		return
	var leaving: NetMember = s.members.get(roster.slot_of(peer_id), null)
	if leaving != null and leaving.player != null and leaving.player.carrying_altar:
		# M5c: the altar does not leave with its carrier (PROVISIONAL Config.ALTAR_SET_DOWN_WHEN_CARRIER_LEAVES: around its
		# feet, or false: where it was picked up first; M5-fix: either way by the placing rules, never over anything).
		_set_altar_down(leaving, true)
	if leaving != null:
		_share_back(leaving)
		first_field.left(leaving.slot, leaving.class_id)
	var slot: int = roster.release(peer_id)
	broadcast.note_activity(s.tick)
	s.bots.note_gone(peer_id)  # a player who left will not finish a bot any more
	s.remove_member(slot)
	if not s.bots.finishing:  # after "finish" the clients' lists are frozen and they are leaving too
		var payload: PackedByteArray = PackedByteArray([slot])
		for peer: int in remote_peers():
			s.send_left(peer, payload)
	var name: String = s.names.get(slot, "")
	s.log_event("left", "peer=%d slot=%d players=%d classes=%s name=%s" % [peer_id, slot, roster.count(), ",".join(roster.taken_classes()),
		name])
	character_names.erase(slot)
	s.names.erase(slot)
	s.deeds.erase(slot)
	_deeds_new.erase(slot)
	s.client_left.emit(slot)  # M13b: Main writes the open world (Config.SAVE_WHEN_CLIENT_LEAVES)
	if leaving != null:
		s.room_changed.emit(false, name, leaving.class_id)  # playtest together-7


## M13b: a joiner's saved character, before its hello (NetProtocol sheet). Kept for the hello, which reads it after the version (a peer
## already in, refused, or with one already waiting sends a malformed message: counted, ignored).
func on_sheet(peer_id: int, payload: PackedByteArray) -> void:
	if not s.active or s.over:
		return
	if roster.has(peer_id) or refused_ms.has(peer_id) or pending_sheets.has(peer_id):
		s.bad_messages += 1
		return
	pending_sheets[peer_id] = payload.slice(0, Config.NET_SHEET_MAX_BYTES + 1)  # one byte past the limit is enough to refuse it


## 2-4a: a joiner's look, before its hello (NetProtocol style: one that does not read is 0, the drawn colours). From a peer already in or refused
## it is counted and ignored: a look does not change during a session.
func on_style(peer_id: int, payload: PackedByteArray) -> void:
	if not s.active or s.over:
		return
	if roster.has(peer_id) or refused_ms.has(peer_id):
		s.bad_messages += 1
		return
	pending_styles[peer_id] = NetProtocol.decode_style(payload)


## Playtest together-7 (v21): a joiner's character name, before its hello (NetProtocol sign: one that does not read is no name). From a peer
## refused it is counted and ignored; from one already in only the name of deeds is taken: the other does not change during a session.
func on_sign(peer_id: int, payload: PackedByteArray) -> void:
	if not s.active or s.over:
		return
	var deed: int = NetProtocol.sign_deed(payload)
	if refused_ms.has(peer_id) or roster.has(peer_id) and deed < 0:
		s.bad_messages += 1
		return
	if roster.has(peer_id):
		on_deed(roster.slot_of(peer_id), deed)
		return
	pending_names[peer_id] = NetProtocol.decode_sign(payload)
	pending_deeds[peer_id] = NetProtocol.deed_of(deed)


## The player of `slot` goes by the name of deeds of byte `b` from now on (NetProtocol.deed_byte).
func on_deed(slot: int, b: int) -> void:
	var id: StringName = NetProtocol.deed_of(b)
	var said: Array = _deeds_said.get_or_add(slot, [])
	var fresh: bool = NetProtocol.deed_is_new(b) and not said.has(id)
	if not fresh and s.deeds.get(slot, &"") == id:
		return
	s.deeds[slot] = id
	_deeds_new.erase(slot)
	if fresh:
		said.append(id)
		_deeds_new.append(slot)
	if _deeds_at < 0:
		_deeds_at = s.tick + DEEDS_WAIT_TICKS


func _step_deeds() -> void:
	if _deeds_at < 0 or s.tick < _deeds_at:
		return
	_deeds_at = -1
	var payload: PackedByteArray = NetProtocol.encode_roster(s.names, s.deeds, _deeds_new)
	for peer: int in remote_peers():
		s.send_roster(peer, payload)
	var fresh: Array[int] = _deeds_new
	_deeds_new = []
	s.say_deeds(fresh)


## A joiner introduces itself. M13b: the character it sent just before (the sheet) is read here, after the version and the class rule:
## one that does not read refuses the join ("character", with the reason); without one it is a new character (the start kit, M12's way).
## `may_wait`: it may first wait for its own ghost to go.
func on_hello(peer_id: int, payload: PackedByteArray, may_wait: bool = true) -> void:
	if not s.active or s.over:
		return
	if roster.has(peer_id) or refused_ms.has(peer_id) or held.has(peer_id):
		s.bad_messages += 1
		return
	connected_ms.erase(peer_id)
	var hello: NetProtocol.Hello = NetProtocol.decode_hello(payload)
	var class_id: String = NetProtocol.class_name_of(hello.class_index)
	var reason: NetProtocol.Refusal = NetProtocol.Refusal.NONE
	var why: String = ""
	var sheet: NetProtocol.SheetMsg = null
	if not hello.ok:
		reason = NetProtocol.Refusal.BAD_HELLO
	elif hello.version != NetProtocol.VERSION:
		reason = NetProtocol.Refusal.VERSION
	else:
		reason = roster.refusal_for(class_id)
		var again: String = pending_names.get(peer_id, "")
		var ghost: int = _ghost_of(peer_id, again, class_id) if may_wait and reason != NetProtocol.Refusal.NONE else 0
		if ghost != 0:
			_wait_for_ghost(peer_id, ghost, payload)
			return
	if reason == NetProtocol.Refusal.NONE and pending_sheets.has(peer_id):
		sheet = NetProtocol.decode_sheet(pending_sheets[peer_id])
		if not sheet.ok:
			reason = NetProtocol.Refusal.CHARACTER
			why = sheet.why
		elif sheet.class_id() != class_id:
			reason = NetProtocol.Refusal.CHARACTER
			why = "the character's class is %s, the hello says %s" % [sheet.class_id(), class_id]
	pending_sheets.erase(peer_id)
	var look: int = pending_styles.get(peer_id, 0)
	pending_styles.erase(peer_id)
	var name: String = pending_names.get(peer_id, "")
	var deed: StringName = pending_deeds.get(peer_id, &"")
	pending_names.erase(peer_id)
	pending_deeds.erase(peer_id)
	if reason != NetProtocol.Refusal.NONE:
		_refuse(peer_id, reason, why, class_id)
		return
	var slot: int = roster.admit(peer_id, class_id)
	var m: NetMember = s.add_member(slot, peer_id, class_id, spawn_feet(slot), Config.SPAWN_FACING, Config.MAP_SURFACE, look)
	m.gate = InputGate.new()
	m.player.sees_late = true
	m.heard_tick = s.tick
	_equip(m)
	if sheet != null:
		sheet.to_sheet().to_inventory(m.player.inventory)  # M13b: what it brought, in place of the start kit
		m.player.talents.felled = sheet.felled.duplicate()  # which talents are open to him (_craft)
		m.player.vitals.hp = sheet.hp  # R82 (p2-base-q2): the HP it left with (decode_sheet checked 1..max)
		m.player.entered()
		characters_in += 1
		character_names[slot] = sheet.name if not sheet.name.is_empty() else "unnamed"
	else:
		character_names[slot] = "new"
	_ready_kit(m)  # 2-4c: --boss2 readies every member, on top of what it brought
	m.worn_look = Gear.look_of(m.player.inventory)  # format-29: in its joined and in later welcomes
	broadcast.note_activity(s.tick)
	var stream: Stream = _stream(peer_id, slot, Config.MAP_SURFACE, false)
	streams[peer_id] = stream
	s.names[slot] = name
	s.deeds[slot] = deed
	_deeds_said[slot] = [deed]
	var joined: PackedByteArray = NetProtocol.encode_info(m.info())
	var names: PackedByteArray = NetProtocol.encode_roster(s.names, s.deeds)
	for peer: int in remote_peers():
		s.send_roster(peer, names)  # v21: the name first, so it is there when the joined comes
		s.send_joined(peer, joined)
	s.log_event("joined", ("peer=%d slot=%d class=%s players=%d world_bytes=%d raw=%d chunks=%d encode_us=%d character=%s " +
		"items=%d money=%d") % [peer_id, slot, class_id, roster.count(), stream.snapshot.bytes.size(), stream.snapshot.raw_size,
		stream.snapshot.chunk_count(), stream.snapshot.encode_usec, character_names[slot], _item_count(m.player.inventory),
		m.player.inventory.count_of(ItemDB.MONEY)])
	s.room_changed.emit(true, name, class_id)  # playtest together-7


## Loop 12-26: a guest whose game died comes back while its old connection still stands in the room (ENet gives one up only after several
## seconds): it was refused as its own ghost, and told to come with another character. The member of this name and class from the same address, or 0.
## It may as well be alive (a game started twice; one who stands still sends nothing), so nobody is sent away for it: _wait_for_ghost.
func _ghost_of(from: int, name: String, class_id: String) -> int:
	if name.is_empty():
		return 0
	for peer: int in roster.peers():
		var slot: int = roster.slot_of(peer)
		if peer != 1 and s.members.has(slot) and s.members[slot].class_id == class_id and s.names.get(slot, "") == name \
				and s.transport.address_of(peer) == s.transport.address_of(from):
			return peer
	return 0


## The newcomer's hello waits while the old connection is asked whether it is alive: it answers, and the newcomer is refused as ever; it does
## not within Config.NET_GHOST_SEC, and it is let go and the newcomer comes in.
func _wait_for_ghost(peer_id: int, ghost: int, payload: PackedByteArray) -> void:
	s.transport.probe(ghost, true)
	held[peer_id] = Held.new()
	held[peer_id].hello = payload
	held[peer_id].ghost = ghost


func _admit_held() -> void:
	for id: int in held.keys():
		var h: Held = held[id]
		h.ticks += 1
		var alive: bool = roster.has(h.ghost) and s.transport.answers(h.ghost)
		if not alive and roster.has(h.ghost) and h.ticks > int(Config.NET_GHOST_SEC * Config.NET_TICK_RATE):
			s.log_event("dropped", "peer=%d reason=no_answer" % h.ghost)
			s.multiplayer.multiplayer_peer.disconnect_peer(h.ghost)
			on_peer_disconnected(h.ghost)  # now: ENet tells only when its goodbye too has gone unanswered (nobody is in the room by then)
		var gone: bool = not roster.has(h.ghost)
		if gone or alive:
			s.log_event("held", "peer=%d behind=%d %s" % [id, h.ghost, "came_back" if gone else "still_there"])
			_let_go_of(id)
			on_hello(id, h.hello, false)


## Peer `id` waits no more.
func _let_go_of(id: int) -> void:
	if not held.has(id):
		return
	var ghost: int = held[id].ghost
	held.erase(id)
	if not held.values().any(func(h: Held) -> bool: return h.ghost == ghost):
		s.transport.probe(ghost, false)


## The stacks in `inv`'s slots (the log's measure of what a joiner brought).
static func _item_count(inv: Inventory) -> int:
	var n: int = 0
	for i: int in inv.size():
		if inv.stack_at(i) != null:
			n += 1
	return n


## M13b: `why` (CHARACTER) and the classes taken (CLASS_TAKEN: `class_id` is the joiner's) go with the refusal and into the log.
func _refuse(peer_id: int, reason: NetProtocol.Refusal, why: String = "", class_id: String = "") -> void:
	var name: String = NetProtocol.REFUSAL_NAMES[reason]
	var seen: int = refusals.get(name, 0)
	refusals[name] = seen + 1
	refused_ms[peer_id] = Time.get_ticks_msec()
	var taken: PackedStringArray = roster.taken_classes() if reason == NetProtocol.Refusal.CLASS_TAKEN else PackedStringArray()
	# The refused client disconnects itself after reading this (disconnect_peer() here would drop
	# the message unsent); the host only cuts it off after NET_REFUSE_GRACE_SEC.
	s.send_refused(peer_id, NetProtocol.encode_refusal(reason, taken, why))
	var detail: String = ""
	if reason == NetProtocol.Refusal.CLASS_TAKEN:
		detail = " class=%s taken=%s" % [class_id, ",".join(taken)]
	elif reason == NetProtocol.Refusal.CHARACTER:
		detail = " why=\"%s\"" % why
	s.log_event("refused", "peer=%d reason=%s players=%d%s" % [peer_id, name, roster.count(), detail])


## A stream of map `map`'s world (packed now, with that map's log position) to `peer`.
func _stream(peer_id: int, slot: int, map: int, entry: bool) -> Stream:
	var stream: Stream = Stream.new()
	stream.peer = peer_id
	stream.slot = slot
	stream.map = map
	stream.entry = entry
	stream.snapshot = WorldSnapshot.encode(s.world_of(map).data)
	stream.sender = WorldSnapshot.Sender.new(stream.snapshot)
	stream.edit_position = s.log_for(map).size()
	stream.started_ms = Time.get_ticks_msec()
	return stream


## Sends every joiner (and, M3b, every member entering a map) its next chunks; a joiner whose last
## chunk went out is welcomed, an entering member gets its map entry.
func _pump_streams() -> void:
	for peer: int in streams.keys():
		var st: Stream = streams[peer]
		if not s.transport.can_send_to(peer):
			continue
		var chunks: Array[PackedByteArray] = st.sender.take(Config.NET_SNAPSHOT_CHUNKS_PER_TICK)
		for chunk: PackedByteArray in chunks:
			s.send_world(peer, chunk)
			snapshot_bytes_sent += chunk.size()
		if not chunks.is_empty():
			st.ticks += 1
		if st.entry:
			entering_ticks = 3
		else:
			joining_ticks = 3
		if st.sender.done():
			streams.erase(peer)
			if st.entry:
				_enter_map(st)
			else:
				_welcome(st)


## R81 (the 12-11 report: the host's log grew 50 -> 986 in 16 min and never shrank): a map's log keeps Config.NET_EDIT_LOG_KEEP edits once
## it holds twice that, and never one a stream of that map still has to send (_catch_up reads from its edit_position on). Nothing else
## reads old edits: a joiner, or a member entering the map, gets the world itself.
func _trim_logs() -> void:
	for map: int in Config.MAP_COUNT:
		var log: EditLog = s.log_for(map)
		if log == null or log.edits.size() <= 2 * Config.NET_EDIT_LOG_KEEP:
			continue
		var cut: int = log.size() - Config.NET_EDIT_LOG_KEEP
		for st: Stream in streams.values():
			if st.map == map:
				cut = mini(cut, st.edit_position)
		log.trim_before(cut)


## The edits of the stream's map made since its snapshot, to its peer (after the welcome / map entry).
func _catch_up(st: Stream) -> int:
	var log: EditLog = s.log_for(st.map)
	var n: int = 0
	for index: int in range(st.edit_position, log.size()):
		s.send_edit(st.peer, EditLog.encode_one(log.edit_at(index), index, st.map))
		n += 1
	return n


func _record_stream(st: Stream, catch_up: int) -> void:
	snapshots_sent += 1
	streams_done.append({"slot": st.slot, "chunks": st.snapshot.chunk_count(), "bytes": st.snapshot.bytes.size(),
		"ticks": st.ticks, "edit_position": st.edit_position, "catch_up_edits": catch_up,
		"kind": "map" if st.entry else "join", "map": st.map, "raw": st.snapshot.raw_size,
		"ms": Time.get_ticks_msec() - st.started_ms})
	if streams_done.size() > Config.NET_STREAM_RECORDS_MAX:
		streams_done.pop_front()  # test results only (M3-fix: TRAVEL has no cooldown, so no unbounded list)


func _welcome(st: Stream) -> void:
	s.send_welcome(st.peer, NetProtocol.encode_welcome(_welcome_for(st)))
	s.send_roster(st.peer, NetProtocol.encode_roster(s.names, s.deeds))  # v21: the names of everyone there
	var catch_up: int = _catch_up(st)
	send_combat_snapshot(st.peer, st.map)
	send_prayer_snapshot(st.peer, st.map)  # M10b
	send_collection_snapshot(st.peer)  # M11c
	_record_stream(st, catch_up)
	s.log_event("welcomed", "peer=%d slot=%d chunks=%d bytes=%d ticks=%d edit_position=%d catch_up_edits=%d stream_ms=%d" % [
		st.peer, st.slot, st.snapshot.chunk_count(), st.snapshot.bytes.size(), st.ticks, st.edit_position, catch_up,
		Time.get_ticks_msec() - st.started_ms])
	if not s.bots.bots_started and s.options.net_start > 0 and remote_peers().size() >= s.options.net_start:
		s.bots.start_bots()


## M3b: the member of stream `st` has its map's chunks: the map entry (with its state there), then the
## map's edits made since.
func _enter_map(st: Stream) -> void:
	if not s.members.has(st.slot) or s.members[st.slot].peer_id != st.peer or s.members[st.slot].map_id != st.map:
		return  # gone (or moved on, which TRAVEL refuses while streaming)
	var m: NetMember = s.members[st.slot]
	var e: NetProtocol.MapEntry = NetProtocol.MapEntry.new()
	e.map = st.map
	e.edit_position = st.edit_position
	e.raw_size = st.snapshot.raw_size
	e.packed_size = st.snapshot.bytes.size()
	e.chunk_count = st.snapshot.chunk_count()
	e.packed_md5 = st.snapshot.packed_md5
	e.world_md5 = st.snapshot.world_md5
	e.state = m.state()
	s.send_map_entry(st.peer, NetProtocol.encode_map_entry(e))
	var catch_up: int = _catch_up(st)
	send_combat_snapshot(st.peer, st.map)
	send_prayer_snapshot(st.peer, st.map)  # M10b: the surface's prayer (another map: nothing, the zeals reach every client)
	send_collection_snapshot(st.peer)  # M11c: what changed while the map's snapshot was on its way
	map_entries += 1
	_record_stream(st, catch_up)
	s.log_event("entered", "peer=%d slot=%d map=%s chunks=%d bytes=%d raw=%d ticks=%d edit_position=%d catch_up_edits=%d stream_ms=%d" % [
		st.peer, st.slot, Config.MAP_NAMES[st.map], st.snapshot.chunk_count(), st.snapshot.bytes.size(), st.snapshot.raw_size,
		st.ticks, st.edit_position, catch_up, Time.get_ticks_msec() - st.started_ms])


func _welcome_for(st: Stream) -> NetProtocol.Welcome:
	var w: NetProtocol.Welcome = NetProtocol.Welcome.new()
	w.slot = st.slot
	w.max_players = roster.max_players
	w.tick = s.tick
	w.bots_started = s.bots.bots_started
	w.edit_position = st.edit_position
	w.raw_size = st.snapshot.raw_size
	w.packed_size = st.snapshot.bytes.size()
	w.chunk_count = st.snapshot.chunk_count()
	w.packed_md5 = st.snapshot.packed_md5
	w.world_md5 = st.snapshot.world_md5
	w.generator_md5 = s.generator_hash.hex_decode()
	w.choice_on = s.choice_on
	w.turned = MapCam.of(s.world_of(Config.MAP_SURFACE).data).turns != 0
	w.dungeon_gen = WorldSave.DUNGEON_GEN  # format-29: the world's (a file that names another is not opened: WorldSave._read_dungeon_gen)
	for slot: int in s.slots():
		w.players.append(s.members[slot].info())
	return w


# --- world edits -----------------------------------------------------------------------------

## The debug floor edit (bot "edit"): checks (EditLog.check), applies, logs and sends. Returns "" or
## why it was refused.
func edit(world_edit: EditLog.WorldEdit) -> String:
	var why: String = EditLog.check(s.world.data, world_edit)
	if not why.is_empty():
		s.log_event("edit_refused", "%s: %s" % [world_edit.describe(), why])
		return why
	apply_world_edit(world_edit)
	return ""


## Applies, logs and sends an edit the rules already allowed (debug edit, or a request's outcome) on
## map `map` (M3b: numbered in that map's log, sent to the members on that map). 2-3: `quiet` = no log line of its own (the raise's hundreds of
## edits in one tick: each line hashes the map; the caller logs them as one).
func apply_world_edit(world_edit: EditLog.WorldEdit, map: int = Config.MAP_SURFACE, quiet: bool = false) -> void:
	var w: GameWorld = s.world_of(map)
	var log: EditLog = s.log_for(map)
	w.apply_edit(world_edit)
	var payload: PackedByteArray = EditLog.encode_one(world_edit, log.size(), map)
	log.append(world_edit)
	for peer: int in peers_on(map):
		s.send_edit(peer, payload)
	s.note_edit(world_edit, map)
	if quiet:
		return
	s.log_event("edit", "%s index=%d map=%d world=%s" % [world_edit.describe(), log.size() - 1, map, s.edit_hash_text(w.data)])


# --- requests (M2b) --------------------------------------------------------------------------

## Runs one input frame of member `m`: its request first (checked at this frame's position), then the
## step. The frame's `anim` is decided here, whatever the sender resolved.
func run_frame(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	frame.anim = -1
	frame.item = &""
	frame.channel = false  # M5c: decided here (_channel), whatever the sender resolved
	if m.gate != null:
		_frames += 1
	if frame.op != NetProtocol.Op.NONE:
		s.request_ticks = 3
	# M5c: F held while up, frame after frame (the altar is picked up after Config.ALTAR_PICKUP_HOLD_TICKS of them).
	# M5-fix: by the shared rule (AltarMove.hold_counts: no action, no channel, no downed player in revive reach) and only
	# with an altar tile in reach of this frame's feet, so F held anywhere else (or while reviving) never counts.
	m.altar_hold = m.altar_hold + 1 if frame.interact and AltarMove.hold_counts(p, players_on(m.map_id)) \
		and AltarMove.altar_in_reach(p.data, p.sim_position) else 0
	if frame.op == NetProtocol.Op.LEAVE:
		_leave(m)  # M13 review: before any refusal (down, carrying, praying: leaving is always allowed)
	elif frame.op == NetProtocol.Op.AIM:
		pass  # Player.step_frame, below: it turns the arrow on his string, or nothing
	elif NetProtocol.op_has_map(frame.op) and frame.map != m.map_id:
		_refuse_early(m, frame, WorldItems.WHY_WRONG_MAP)
	elif NetProtocol.op_has_map(frame.op) and not p.vitals.alive():
		_refuse_early(m, frame, WHY_DOWN)  # M4b: nothing but F held (give up) and Q / E while down or dead
	elif p.carrying_altar and _blocked_while_carrying(frame.op):
		_refuse_early(m, frame, AltarMove.WHY_CARRYING)  # M5c: the carrier's click is the altar's (M5b)
	elif Config.PRAYER_REFUSES_REQUESTS and p.prayer_role == Prayer.Role.PRAYING and _blocked_while_praying(frame.op):
		_refuse_early(m, frame, Skills.WHY_PRAYING)  # M10b: praying, only its tap, its answer and Q / E (README "M10b 기도 중 요청")
	elif frame.op == NetProtocol.Op.PRAY:
		_pray(m, frame)  # M10b
	elif frame.op == NetProtocol.Op.ANSWER:
		_answer(m, frame)
	elif frame.op == NetProtocol.Op.TRAVEL:
		_travel(m, frame)
	elif frame.op == NetProtocol.Op.CHANNEL:
		_channel(m, frame)
	elif frame.op == NetProtocol.Op.ALTAR_LIFT:
		_altar_lift(m, frame)
	elif frame.op == NetProtocol.Op.ALTAR_PLACE:
		_altar_place(m, frame)
	elif frame.op == NetProtocol.Op.DEMOLISH:
		_demolish(m, frame)  # M7c
	elif frame.op == NetProtocol.Op.DOOR:
		_door(m, frame)
	elif frame.op == NetProtocol.Op.ARMOR:
		_armor(m, frame)
	elif frame.op == NetProtocol.Op.SWAP:
		_swap(m, frame)  # v29
	elif frame.op == NetProtocol.Op.CHEST:
		_chest(m, frame)
	elif frame.op == NetProtocol.Op.STOW:
		_stow(m, frame)  # v29
	elif frame.op == NetProtocol.Op.FILL:
		_fill(m, frame)  # v29
	elif frame.op == NetProtocol.Op.SUIT:
		_suit(m, frame)  # v29
	elif frame.op == NetProtocol.Op.BUY:
		_buy(m, frame)  # M8b
	elif frame.op == NetProtocol.Op.SELL:
		_sell(m, frame)
	elif frame.op == NetProtocol.Op.SKILL:
		_skill(m, frame)  # M9c
	elif frame.op == NetProtocol.Op.CHOOSE:
		_choose(m, frame)
	elif frame.op == NetProtocol.Op.HAND:
		if frame.thing:
			_hone(m, frame)
		else:
			_hand(m, frame)
	elif frame.op == NetProtocol.Op.LAMP:
		_lamp(m, frame)
	elif frame.op == NetProtocol.Op.CAPTURE:
		_capture(m, frame)  # M11c
	elif frame.op == NetProtocol.Op.USE and frame.slot >= p.inventory.hotbar_size and not Potions.heals_in(p.inventory, frame.slot):
		_refuse_bag(m, frame)
	elif frame.op == NetProtocol.Op.USE and WorldItems.placeable_in(p.inventory, frame.slot) != WorldData.PLACEABLE_NONE:
		_place(m, frame)
	elif frame.op == NetProtocol.Op.USE and not Building.piece_in(p.inventory, frame.slot).is_empty():
		_build(m, frame)  # M7c
	elif frame.op == NetProtocol.Op.USE and _potion_in(p, frame.slot):
		_drink(m, frame)
	elif frame.op == NetProtocol.Op.USE and Farming.seed_kind_in(p.inventory, frame.slot) != Farming.KIND_NONE:
		_plant(m, frame)  # M5c
	elif frame.op == NetProtocol.Op.USE and frame.slot >= 0 and frame.slot < p.inventory.size() \
			and p.inventory.stack_at(frame.slot) != null and Purify.is_holy_water(p.inventory.stack_at(frame.slot).id):
		_pour_start(m, frame)  # M5c
	elif frame.op == NetProtocol.Op.USE and frame.slot >= 0 and frame.slot < p.inventory.size() \
			and p.inventory.stack_at(frame.slot) != null and Dust.is_dust(p.inventory.stack_at(frame.slot).id):
		_dust_start(m, frame)  # R89
	elif frame.op == NetProtocol.Op.USE and p.gear_on and frame.slot >= 0 and frame.slot < p.inventory.size() \
			and Gear.unusable(p.inventory.stack_at(frame.slot)):
		_refuse_op(m, frame, Gear.WHY_BROKEN)  # M7-fix: Config.GEAR_BROKEN_UNUSABLE is the host's rule too (Player.make_frame)
	elif frame.op == NetProtocol.Op.USE:
		var why: Array[String] = []
		var anim: int = WorldItems.use_action(p.sim_position, p.inventory, frame.slot, frame.cell, why)
		if anim >= 0 and (busy(p) or p.owes_swing(p.inventory.stack_at(frame.slot), Config.NET_OWED_SLACK_TICKS)):
			anim = -1
			why.append(WHY_BUSY)
		if anim >= 0:
			frame.anim = anim
			frame.item = p.inventory.stack_at(frame.slot).id
		else:
			_refuse_op(m, frame, why[0])
	elif frame.op == NetProtocol.Op.THROW:
		_throw(m, frame)
	elif frame.op == NetProtocol.Op.CRAFT:
		_craft(m, frame)
	elif frame.op != NetProtocol.Op.NONE:
		_run_op(m, frame)
	var events: int = p.step_frame(frame, Config.NET_TICK)
	_channel_events(m, events)  # M5c
	if frame.anim >= 0 and events & PlayerSim.STARTED:
		# M6-fix: a use, a drink or a throw counts as done when its action started (a dash pressed in the same frame
		# wins over it: nothing starts, no potion is used).
		m.count_done(_action_op_name(frame))
		if frame.op == NetProtocol.Op.CAPTURE:
			var herd: Creatures = herd_on(m.map_id)  # M11c: the snare holds it from the throw's start to the impact frame
			Capture.begin(p, herd, herd.by_id(p.action_capture) if herd != null else null, Config.NET_CAPTURE_HOLD_SLACK_TICKS)
	if p.action_anim >= 0 and p.action_tick == 0:
		m.count_action(p.action_anim)
		s.log_event("action", "slot=%d item=%s action=%s target=%d,%d aim=%d" % [m.slot, p.action_item,
			RigData.ANIM_NAMES[p.action_anim], p.action_cell.x, p.action_cell.y, p.action_aim])
	if p.action_anim >= 0 and p.action_tick == Player.impact_tick_of(p.action_item, p.action_anim):
		if Skills.is_skill(p.action_item):
			_skill_impact(m)  # M9c: a skill's impact frame
		elif Capture.is_snare(p.action_item):
			_capture_land(m)  # M11c: the snare's impact frame
		elif Potions.is_drink(p.action_item):
			_potion(m)  # M6b: the drink's effect frame, the throw's release frame (M11a: the meat's too)
		else:
			_impact(m)
	if events & PlayerSim.DASHED:
		m.count_combat("dashes")
	if events & PlayerSim.DIED:
		_died(m)
	if events & PlayerSim.RESPAWN:
		_respawn(m)


## M4b: member `m`'s action reached its hit frame (Combat.impact_tick). The pickaxe aimed at a wall or a
## wall's face mines (M3b's _mine), unless it points at someone before it (Arena.pick_points_at); any other weapon swing is an attack
## from the host's state of the player now (M4a's pickaxe rule: never both; a pickaxe swing that is no mining swing counts as
## "no wall", as in M3b).
func _impact(m: NetMember) -> void:
	var p: Player = m.player
	var item: StringName = p.action_item
	if Purify.is_holy_water(item):
		_pour(m)  # M5c: holy water's effect frame
		return
	if Dust.is_dust(item):
		_dust(m)  # R89
		return
	if item == TorchThrow.TORCH:
		_let_torch_go(m)
		return
	var here: Arena = arenas.get(m.map_id, null)
	if item == Farming.HOE or item == Farming.WATERING_CAN or Arena.harvests(here, p, item, p.action_cell, p.action_aim):
		_farm_impact(m, item)  # M5c: the sickle aimed at a crop harvests instead of attacking (M5a's rule)
		return
	if Gear.base(item) == Forest.AXE:
		_chop(m)  # M7c: the axe chops the tree it is aimed at (M7b's rule)
		return
	if Gear.base(item) == Mining.PICKAXE and arenas.has(m.map_id):
		var dug: int = arenas[m.map_id].dig_roots(p, item, p.action_cell)  # 2-4b (R75): the miner digs a root out, attacking or mining (offline's)
		if dug > 0:
			m.count_done("dig")
			_changed = true
			s.log_event("roots_dug", "slot=%d map=%d n=%d at=%d,%d" % [m.slot, m.map_id, dug, p.action_cell.x, p.action_cell.y])
	# M7a: a tier-1 pickaxe mines as the pickaxe (Gear.base); aimed elsewhere it attacks (M7c: with its tier-1 damage and
	# wear, _attack).
	if Gear.base(item) == Mining.PICKAXE and p.action_anim == RigData.Anim.PICKAXE:
		var wall: bool = Combat.is_mining_swing(p.data, item, p.action_cell)
		var a: Arena = arenas.get(m.map_id, null)
		if wall and (a == null or not a.pick_points_at(p, item, p.action_aim)):
			_mine(m)
			return
		if not wall:
			var n: int = m.swings_missed.get(Mining.WHY_NO_WALL, 0)
			m.swings_missed[Mining.WHY_NO_WALL] = n + 1
	if Combat.attack_for(item) != null:
		_attack(m, item)


## M4b: member `m`'s weapon lands on its map's arena (host state, host time: no rewind but FoeTrail's). M7c: with the damage of the stack
## that plays it (Gear.attack_damage: a tier-1 weapon's, while not broken) and its use wear (Gear.wear_weapon, offline
## Main._attack's rule); the owner gets its inventory when it wore.
func _attack(m: NetMember, item: StringName) -> void:
	var a: Arena = arenas.get(m.map_id, null)
	if a == null:
		return
	m.count_combat("attacks")
	var p: Player = m.player
	var stack: ItemStack = Gear.playing_stack(p.inventory, p.action_slot, item)
	var damage: int = Gear.attack_damage(stack, Combat.attack_for(item).damage) if p.gear_on else -1
	var edits: Array[EditLog.WorldEdit] = a.player_attack(p, item, p.action_aim, players_on(m.map_id), m.slot, damage,
		Element.working(stack) if p.gear_on else &"", Talents.working(stack) if p.gear_on else Talents.NONE, p.gear_on and Gear.quells(stack))
	if p.gear_on and stack != null and stack.max_durability() > 0:
		var was_broken: bool = stack.broken()
		Gear.wear_weapon(p.inventory, p.action_slot, item)
		m.inventory_dirty = true
		if stack.broken() and not was_broken:
			s.log_event("gear", "slot=%d broke item=%s" % [m.slot, item])
	for e: EditLog.WorldEdit in edits:
		apply_world_edit(e, m.map_id)
		_changed = true
	var shrine: Array[EditLog.WorldEdit] = _shrine_edits(edits)  # M12c: a kill's relic drop is no shrine
	if not shrine.is_empty():
		s.log_event("shrine_broken", "slot=%d map=%d at=%d,%d" % [m.slot, m.map_id, shrine[0].cell.x, shrine[0].cell.y])


## M4b: member `m` died (down time over, or it gave up): part of its materials and consumables fall in a
## bag on its tile (● gameplay-design §2.6, WorldItems.death_drop: world edits on its map, so every client
## there and every later one gets it), its owner gets its inventory.
func _died(m: NetMember) -> void:
	var p: Player = m.player
	deaths += 1
	m.count_combat("died")
	var o: WorldItems.Outcome = WorldItems.death_drop(p.data, p.sim_position, p.inventory, Config.DEATH_DROP_RULE,
		hash([p.data.world_seed, deaths]))
	for e: EditLog.WorldEdit in o.edits:
		apply_world_edit(e, m.map_id)
	if o.ok():
		m.inventory_dirty = true
		_changed = true
	s.log_event("died", "slot=%d map=%s bag=%s items=%d" % [m.slot, Config.MAP_NAMES[m.map_id],
		"%d,%d" % [o.edits[0].cell.x, o.edits[0].cell.y] if o.ok() else "none (%s)" % o.why, o.count])
	# Playtest night-6 (v21): its owner learns where the bag lies (the dead screen's line, the respawn's note): the host's own here, a client's
	# by the stash message.
	var bag_map: int = m.map_id if o.ok() else -1
	var bag_cell: Vector2i = o.edits[0].cell if o.ok() else Vector2i.ZERO
	if m == s.local:
		s.death_bag.emit(bag_map, bag_cell)
	elif m.peer_id > 1 and s.transport.can_send_to(m.peer_id):  # one already gone (its disconnect not yet handled) is not sent to
		s.send_stash(m.peer_id, NetProtocol.encode_stash(bag_map, bag_cell))
	if p.gear_on:
		# M7c: ● gameplay-design §2.6 R12 the gear stays and wears (Gear.wear_on_death, offline Main._on_died's rule).
		var worn: int = Gear.wear_on_death(p.inventory, p.down_gear)
		if worn > 0:
			m.inventory_dirty = true
			s.log_event("gear", "slot=%d death wear items=%d %s" % [m.slot, worn, _gear_line(p.inventory)])


## M13 review (README "M13b 나가기"): client member `m` is leaving: its LEAVE request ran after every request it sent before it (frames run
## in order), so the world and its inventory now hold all of them. A downed member dies now (die_on_leave: closing the window is no way out
## of the death); its inventory goes to its client once more (the acknowledgement its character file is written on:
## SessionClient.begin_leave) and nothing of it runs any more (run_client_frames). It is gone when its client disconnects
## (on_peer_disconnected: the slot, the class, the world written).
func _leave(m: NetMember) -> void:
	if m.leaving or m.gate == null:
		return
	m.leaving = true
	leaving_ms[m.peer_id] = Time.get_ticks_msec()
	var died: bool = die_on_leave(m)
	m.inventory_dirty = true
	_changed = true
	leaves += 1
	s.log_event("leave", "slot=%d seq=%d died=%s items=%d money=%d" % [m.slot, m.gate.last_seq, died, _item_count(m.player.inventory),
		m.player.inventory.count_of(ItemDB.MONEY)])


## M13 review: member `m` leaves while down (a client's LEAVE; the host's own player when its window closes, Main.request_close): with
## Config.LEAVE_WHILE_DOWN_DIES it dies now as if its down time ran out (the bag in the world, the gear worn: _died, ● gameplay-design
## §2.6). Returns whether it died.
func die_on_leave(m: NetMember) -> bool:
	if not Config.LEAVE_WHILE_DOWN_DIES or m == null or m.player == null or not m.player.vitals.die_now():
		return false
	s.log_event("died_leaving", "slot=%d map=%s" % [m.slot, Config.MAP_NAMES[m.map_id]])
	_died(m)
	return true


## M4b: member `m`'s respawn time is up: back at its spawn slot on the surface (● §2.6 "부활 지점: 제단"),
## PlayerSim.respawn (the prediction does the same on the same frame when the client is on the surface).
## From the dungeon it is moved to the surface first (its client is sent the surface, like a TRAVEL);
## while its last map is still streaming the respawn waits (respawn_pending).
func _respawn(m: NetMember) -> void:
	if not s.world.data.altar_rect.has_area():
		# M5c (README "M5b 들고 있는 동안"): the altar is carried: no spawn slot to come back at; the dead wait (on whatever
		# map they are) until it is down again (then the next tick, respawn_pending).
		m.respawn_pending = true
		if not m.respawn_wait_logged:
			m.respawn_wait_logged = true
			s.log_event("respawn_waits", "slot=%d: no altar (carried)" % m.slot)
		return
	m.respawn_wait_logged = false
	if m.map_id != Config.MAP_SURFACE:
		if streams.has(m.peer_id):
			m.respawn_pending = true
			return
		move_to_map(m, Config.MAP_SURFACE)
	m.respawn_pending = false
	m.player.respawn_at(s.world.data, s.world.spawn_point(m.slot))
	m.count_combat("respawned")
	broadcast.note_activity(s.tick)
	_changed = true
	s.log_event("respawn", "slot=%d feet=%d,%d" % [m.slot, roundi(m.player.sim_position.x), roundi(m.player.sim_position.y)])


## M3a: the swing of member `m` lands on its action's target tile (M3b: on its map; refused swings
## are counted by reason: "no wall", "too hard"; Mining.strike's "out of reach" cannot happen while
## Config.ACTION_LOCKS_MOVEMENT holds the feet still, see there).
func _mine(m: NetMember) -> void:
	var p: Player = m.player
	var r: Mining.Result = Mining.strike(p.data, p.sim_position, m.class_id, p.inventory, p.action_cell,
		Gear.playing_stack(p.inventory, p.action_slot, p.action_item))
	if not r.ok():
		var n: int = m.swings_missed.get(r.why, 0)
		m.swings_missed[r.why] = n + 1
		return
	var cave: CaveView = s.world_of(m.map_id).cave
	if cave != null:
		cave.begin_batch()  # perf [6], like GameWorld.apply_edits: the host's cave redrawn once per strike
	for e: EditLog.WorldEdit in r.edits:
		apply_world_edit(e, m.map_id)
	if cave != null:
		cave.end_batch()
	if not r.gained.is_empty():
		m.inventory_dirty = true
	if p.skills_on and not r.broken.is_empty():
		p.skills.on_mined(m.class_id, r.broken.size())  # M9c: the miner's endurance (offline Main's rule)
	_changed = true
	m.count_done("mine")
	s.log_event("mine", "slot=%d map=%d tick=%d at=%d,%d %s" % [m.slot, m.map_id, s.tick, p.action_cell.x, p.action_cell.y,
		r.describe()])


## M3b: TRAVEL (F on the entrance / the exit stairs): rate, not while the last map entry streams, then
## WorldItems.travel on the member's map; the member moves to the map it leads to.
func _travel(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	if streams.has(m.peer_id):
		_refuse_op(m, frame, WorldItems.WHY_LOADING)
		return
	var why: Array[String] = []
	var to: int = WorldItems.travel(p.data, p.sim_position, frame.cell, why)
	if to < 0 or s.world_of(to) == null:
		_refuse_op(m, frame, why[0] if not why.is_empty() else WorldItems.WHY_NOT_PORTAL)
		return
	var from: int = m.map_id
	move_to_map(m, to)
	m.count_done("travel")
	travels += 1
	_changed = true
	s.log_event("travel", "slot=%d from=%s to=%s at=%d,%d feet=%d,%d" % [m.slot, Config.MAP_NAMES[from], Config.MAP_NAMES[to],
		frame.cell.x, frame.cell.y, roundi(p.sim_position.x), roundi(p.sim_position.y)])


## M3b: member `m` goes to map `to`: its arrival point there (facing south, any action stopped), its
## Player node into that map's world; a client is sent the map (a stream, then the map entry), the
## host's own player shows the map at once (local_map_changed). 2-4b: the arrival point is the one of the way in from the map it leaves
## (up from the second dungeon: south of entrance 2).
func move_to_map(m: NetMember, to: int) -> void:
	var w: GameWorld = s.world_of(to)
	var from: int = m.map_id
	m.map_id = to
	if arenas.has(from):
		arenas[from].casts.forget(m.player.get_instance_id())
	NetSession.move_player_node(m, w)
	m.player.set_world(w.data, w.arrival_point(from))
	broadcast.note_activity(s.tick)
	if arenas.has(to):  # those there see his ward too (he himself gets the map's in send_combat_snapshot)
		arenas[to].shot_events.append_array(arenas[to].ward_events([m.player] as Array[Player], s.tick))
	if m == s.local:
		s.local_map_changed.emit(to)
	elif m.gate != null:
		streams[m.peer_id] = _stream(m.peer_id, m.slot, to, true)


## M3a: a USE of a placeable item: rate, then WorldItems.place. M6b: the alchemy table too (M6a refused it in a
## session), its footprint clear of every body on that map (the other players, the heretics), like offline.
func _place(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var extra: Array[Vector2] = []
	if m.map_id == Config.MAP_SURFACE:
		extra = carried_reserved_feet()
	var o: WorldItems.Outcome = WorldItems.place(p.data, p.sim_position, p.inventory, frame.slot, frame.cell, bodies_but(m.map_id, p), extra,
		others_on(m.map_id, p))
	if not o.ok():
		_refuse_op(m, frame, o.why)
		return
	for e: EditLog.WorldEdit in o.edits:
		apply_world_edit(e, m.map_id)
	m.count_done("place")
	m.inventory_dirty = true
	_changed = true
	s.log_event("place", "slot=%d map=%d item=%s at=%d,%d" % [m.slot, m.map_id, o.item, frame.cell.x, frame.cell.y])


## M4b / M6b: why a use, a drink or a throw is refused while an action still plays, a dash or a stagger runs.
const WHY_BUSY: String = "busy"


## The player cannot start an action in its next frame (one plays on, it dashes or it is staggered).
static func busy(p: Player) -> bool:
	return p.to_sim().busy_next() or p.vitals.dashing() or p.vitals.staggered()


## M6b: hotbar slot `slot` of `p` holds a potion, or the slot past it the drink key's (● R124: all that is used from there, run_frame).
static func _potion_in(p: Player, slot: int) -> bool:
	var st: ItemStack = p.inventory.stack_at(slot)
	return st != null and Potions.is_drink(st.id)  # M11a: the meat is eaten the same way


## M6b: a USE of a potion = a drink (Config.DRINK_ANIM): in reach (the target tile only sets the facing, as for a
## tool), not busy, and drinkable now (Potions.drink_refusal on the host's vitals: not at full HP ...).
func _drink(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	var st: ItemStack = p.inventory.stack_at(frame.slot)
	var why: String = Potions.drink_refusal(st.id, st.grade, p.vitals, p.meal)
	if why.is_empty() and not WorldItems.in_reach(p.sim_position, frame.cell):
		why = WorldItems.WHY_REACH
	if why.is_empty() and busy(p) and not p.swing_over():
		why = WHY_BUSY
	if not why.is_empty():
		_refuse_op(m, frame, why)
		_say_meal(m, st.id, why)
		return
	frame.cuts = p.mid_action()
	frame.anim = Config.DRINK_ANIM
	frame.item = st.id


## A USE of a slot past the hotbar with no healing potion there: it went while the request was on its way (put elsewhere, given away), or a client
## that asks for what no key does. Nothing is used; his own machine is told, for it had him begin.
func _refuse_bag(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	_refuse_op(m, frame, Potions.WHY_GONE)
	if m != s.local and _first_told(m, Potions.WHY_GONE):
		_say_late(m, Potions.WHY_GONE)


## Why member `m` cannot eat dish `item` now, for his own machine to say: it let him begin, not knowing whom a foe is after, nor of a blow under way.
func _say_meal(m: NetMember, item: StringName, why: String) -> bool:
	if not Meal.is_dish(item) or not Meal.WHYS.has(why):
		return false
	tell(NetProtocol.Note.MEAL_REFUSED, Vector2i(Meal.WHYS.find(why), 0), m.slot, m.map_id)
	return true


## Why what a member began came to nothing where it was to work, by its number in a CAME_TO_NOTHING note: only ever added to, at the end.
const LATE_WHYS: Array[String] = [Skills.WHY_RESOURCE, Skills.WHY_FULL_HP, Skills.WHY_NO_ALLY, Skills.WHY_NO_MARK, Skills.WHY_NO_FOE, Skills.WHY_NO_ROOM,
	Skills.WHY_NONE_IN_REACH, Potions.WHY_STRONGER, Potions.WHY_GONE, Purify.WHY_NOTHING, Purify.WHY_GONE, WorldItems.WHY_REACH, Dust.WHY_NO_WATER,
	Dust.WHY_NO_TREE, Dust.WHY_GONE]
## The number of a reason that is not among them: none of theirs, however many they become.
const LATE_UNKNOWN: int = 255


static func late_number(why: String) -> int:
	var n: int = LATE_WHYS.find(why)
	return n if n >= 0 else LATE_UNKNOWN


## What member `m` began (a bottle, a dust, or the skill of `slot`) did nothing: another was first, its HP filled up on the way ... It was let begin, so
## its own machine has to be told why.
func _say_late(m: NetMember, why: String, slot: int = -1) -> void:
	tell(NetProtocol.Note.CAME_TO_NOTHING, Vector2i(late_number(why), slot + 1), m.slot, m.map_id)


## What puts a player down (Player.felled_by), by its number in a FELLED note: only ever added to, at the end.
const FELLED_WHYS: Array[StringName] = [&"knife", &"crossbow", &"flagellant", &"hound", &"root", &"fire_hits", &"pool_hits", &"burst_hits",
	&"cleave", &"bolt", &"burn", &"scatter", &"cross", &"slam", &"debris", &"roof", &"horned", &"shadow", &"scorcher",
	&"embers", &"fan", &"crush"]


## By what, of the number in a FELLED note (&"": a later build's).
static func felled_name(number: int) -> StringName:
	return FELLED_WHYS[number] if number >= 0 and number < FELLED_WHYS.size() else &""


## Member `m` went down: its own machine is told by what, which only the arenas here know. This machine's own player has it from them.
func _say_felled(m: NetMember) -> void:
	var why: int = FELLED_WHYS.find(m.player.felled_by)
	if m == s.local or why < 0:
		return
	s.log_event("felled", "map=%d slot=%d by=%s" % [m.map_id, m.slot, m.player.felled_by])
	arenas[m.map_id].shot_events.append(_note_event(NetProtocol.Note.FELLED, Vector2i(why, 0), m.slot, m.map_id))


## M6b: THROW (the skill key 1): the selected potion, the thrower's class (Potions.throw_refusal), in reach (the
## target tile sets the facing), not busy. The point thrown at rides on the frame (Player.action_target); the
## arena clamps it to Config.THROW_RANGE_PX from where the host has the thrower when it leaves the hand.
## M9c (the herbalist's identity skill, members with `skills_on`: every member of a session): the skill's common refusals too
## (Skills.refusal: carrying, the cooldown ...), and the frame's point is its cursor: a healing or buff potion goes to the ally
## nearest it (● gameplay-design §2.1 R42, Skills.pick_ally on the host's positions: nobody = refused, nothing used) and lands on
## that ally's body point (following it, Arena), poison toward the cursor (Potions.throw_target from where the host has the
## thrower, whole px: offline make_frame's rule).
## M9 review: the THROW carries the ally its sender's machine picked (frame.pick: the host takes it within its lag allowance,
## Skills.pick_with_hint); a dash pressed in the same frame refuses it (the key's rule, Player._skill_frame); another class's THROW
## is refused while the skill kit is on (its key 1 is its own identity skill: Config.THROW_HERBALIST_ONLY off lets nobody else
## throw any more).
## A torch in that slot goes its own way (_throw_torch).
func _throw(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	var st: ItemStack = p.inventory.stack_at(frame.slot) if frame.slot < p.inventory.hotbar_size else null
	if st != null and st.id == TorchThrow.TORCH:
		_throw_torch(m, frame)
		return
	var why: String = Potions.throw_refusal(m.class_id, st)
	if why.is_empty() and p.skills_on and Skills.kit_skill(m.class_id, Skills.Slot.IDENTITY) != Skills.POTION_THROW:
		why = Skills.WHY_NO_SKILL
	if why.is_empty() and not WorldItems.in_reach(p.sim_position, frame.cell):
		why = WorldItems.WHY_REACH
	if why.is_empty() and busy(p) and not (p.skills_on and p.swing_over()):
		why = WHY_BUSY
	if why.is_empty() and p.skills_on and frame.dash:
		why = Skills.WHY_BUSY
	var target: Player = null
	if why.is_empty() and p.skills_on:
		why = Skills.refusal(p, Skills.Slot.IDENTITY)
		if why.is_empty():
			var origin: Vector2 = Combat.body_point(p.sim_position)
			if Skills.throw_picks_ally(st.id):
				target = Skills.pick_with_hint(players_on(m.map_id), p, frame.cursor, Config.THROW_RANGE_PX, _pick_hint(frame))
				if target == null:
					why = Skills.WHY_NO_ALLY
				else:
					frame.throw_to = Potions.throw_target(origin, Combat.body_point(target.sim_position)).round()
			else:
				frame.throw_to = Potions.throw_point(p.data, origin, frame.cursor)
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	frame.anim = RigData.Anim.THROW
	frame.item = st.id
	if p.skills_on:
		frame.cuts = p.mid_action()
		frame.skill = Skills.POTION_THROW
		frame.skill_slot = Skills.Slot.IDENTITY
		frame.skill_target = target.get_instance_id() if target != null else 0


## The torches in the air, of every map (TorchThrow.Falling).
var torches: Array[TorchThrow.Falling] = []


## THROW of a torch: at the frame's tile, by the rules it has alone (TorchThrow.reaches from where the host has the thrower, TorchThrow.refusal).
func _throw_torch(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	var why: String = "" if TorchThrow.reaches(p.sim_position, frame.cell) else WorldItems.WHY_REACH
	if why.is_empty():
		why = TorchThrow.refusal(p.data, p.sim_position, frame.cell)
	if why.is_empty() and busy(p):
		why = WHY_BUSY
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	frame.anim = RigData.Anim.THROW
	frame.item = TorchThrow.TORCH


## It leaves member `m`'s hand (offline: Main._throw_torch): looked at again, for the tile may be another since the click.
func _let_torch_go(m: NetMember) -> void:
	var p: Player = m.player
	var why: String = TorchThrow.refusal(p.data, p.sim_position, p.action_cell)
	if why.is_empty() and not Potions.take_one(p.inventory, p.action_slot, TorchThrow.TORCH, p.action_grade):
		why = Potions.WHY_GONE
	if not why.is_empty():
		var n: int = m.count_refused(why)
		s.log_event("torch_refused", "slot=%d map=%d at=%d,%d: %s n=%d" % [m.slot, m.map_id, p.action_cell.x, p.action_cell.y, why, n])
		_say_late(m, why)
		return
	m.inventory_dirty = true
	_changed = true
	torches.append(TorchThrow.Falling.new(m.map_id, p, m.slot, p.action_cell))
	var from: Vector2 = Combat.body_point(p.sim_position)
	if arenas.has(m.map_id):
		arenas[m.map_id].shot_events.append(TorchThrow.event_of(m.slot, from, p.action_cell, s.tick))
	s.torch_let_go.emit(m.map_id, from, p.action_cell, m == s.local, 0)
	s.log_event("torch_thrown", "slot=%d map=%d at=%d,%d" % [m.slot, m.map_id, p.action_cell.x, p.action_cell.y])


func _step_torches() -> void:
	for t: TorchThrow.Falling in torches.duplicate() as Array[TorchThrow.Falling]:
		t.left -= 1
		if t.left <= 0:
			_land_torch(t)


## What is in the air comes down now: the world is written (Main._save_files), and no file may miss it.
func land_torches() -> void:
	while not torches.is_empty():
		_land_torch(torches[0])


## Offline: Main.land_torch. Its thrower may have left since: then nobody has it back.
func _land_torch(t: TorchThrow.Falling) -> void:
	torches.erase(t)
	var w: GameWorld = s.world_of(t.map)
	if w == null or w.data == null:
		return
	var m: NetMember = s.members.get(t.slot, null)
	if m != null and (m.player == null or m.player.get_instance_id() != t.by):
		m = null
	var o: WorldItems.Outcome = TorchThrow.land(w.data, t.cell, t.feet, m.player.inventory if m != null else null)
	for e: EditLog.WorldEdit in o.edits:
		if s.active:
			apply_world_edit(e, t.map)
		else:
			w.apply_edit(e)  # the end's save: nobody is there to tell
	var stands: bool = w.data.get_value(WorldData.Layer.PLACEABLE, t.cell) == WorldData.PLACEABLE_TORCH
	if m != null and not stands:
		m.inventory_dirty = true
	_changed = true
	s.log_event("torch_down", "slot=%d map=%d at=%d,%d stands=%s" % [t.slot, t.map, t.cell.x, t.cell.y, stands])


## M6-fix: the request name an accepted action frame counts under once its action started (run_frame). M9 review: a SKILL counts
## as "skill" then (once, whatever it plays: the herbalist's key 1 through SKILL too), not when it is accepted.
static func _action_op_name(frame: NetProtocol.InputFrame) -> String:
	if frame.op == NetProtocol.Op.THROW:
		return "throw"
	if frame.op == NetProtocol.Op.SKILL:
		return "skill"
	if frame.op == NetProtocol.Op.CAPTURE:
		return "capture"
	return "drink" if Potions.is_drink(frame.item) else "use"


## M9 review: the player a SKILL / THROW frame says its sender picked (frame.pick, a member slot), or null.
func _pick_hint(frame: NetProtocol.InputFrame) -> Player:
	if frame.pick == NetProtocol.NO_SLOT or not s.members.has(frame.pick):
		return null
	return s.members[frame.pick].player


## M9 review: puts the slot of the ally frame `f`'s skill picked on this machine (f.skill_target, a node instance id) into f.pick
## (NetProtocol.NO_SLOT = none), so the host can take the ally this machine's ring showed (Skills.pick_with_hint).
static func note_pick(session: NetSession, f: NetProtocol.InputFrame) -> void:
	f.pick = NetProtocol.NO_SLOT
	if f.skill_target == 0 or (f.op != NetProtocol.Op.SKILL and f.op != NetProtocol.Op.THROW):
		return
	for slot: int in session.slots():
		var q: Player = session.members[slot].player
		if q != null and is_instance_valid(q) and q.get_instance_id() == f.skill_target:
			f.pick = slot
			return


## M6b: member `m`'s potion reaches its effect / release frame: Potions.release (the offline rule) on the host's
## state of it; the potion used shows in its inventory, a throw's bottle flies in its map's arena (its events go
## to that map's clients).
func _potion(m: NetMember) -> void:
	var p: Player = m.player
	var item: StringName = p.action_item
	var a: Arena = arenas.get(m.map_id, null)
	# M9c: a healing or buff throw (the herbalist's skill) goes to the ally picked when it started (offline Main.potion_impact).
	var follow: Player = null
	if p.skills_on and p.action_skill == Skills.POTION_THROW and p.action_skill_target != 0:
		var fm: NetMember = member_of(p.action_skill_target)
		if fm != null and fm.map_id == m.map_id:
			follow = fm.player
	var hp_before: int = p.vitals.hp
	var r: Potions.Released = Potions.release(p, item, p.action_anim, a, m.slot, follow)
	if not r.ok():
		var n: int = m.count_refused(r.why)
		s.log_event("potion_refused", "slot=%d %s item=%s: %s n=%d" % [m.slot, "throw" if r.thrown else "drink", item,
			r.why, n])
		if not _say_meal(m, item, r.why):
			_say_late(m, r.why)
		return
	p.bottles_used += 1
	if p.skills_on and p.action_skill == Skills.POTION_THROW:
		p.skills.start_cooldown(Skills.Slot.IDENTITY, Skills.cooldown_ticks(Skills.POTION_THROW))  # M9c: committed (0: M6's rate)
	if not r.thrown and r.events & PlayerSim.HEALED and a != null:
		a.heal_threat(p.get_instance_id(), p, p.vitals.hp - hp_before, players_on(m.map_id))  # M9c: a drunk heal (M9a rule)
	m.inventory_dirty = true
	_changed = true
	if r.thrown:
		m.count_combat("throws")
		s.log_event("throw", "slot=%d map=%d item=%s grade=%s id=%d from=%d,%d to=%d,%d" % [m.slot, m.map_id, item,
			ItemDB.GRADE_NAMES[r.grade], r.flask.id, roundi(r.flask.origin.x), roundi(r.flask.origin.y),
			roundi(r.flask.target.x), roundi(r.flask.target.y)])
		return
	m.count_combat("drinks")
	s.log_event("drink", "slot=%d map=%d item=%s grade=%s hp=%d buff=%d poison=%d%s" % [m.slot, m.map_id, item,
		ItemDB.GRADE_NAMES[r.grade], p.vitals.hp, p.vitals.buff_ticks, p.vitals.poison_ticks,
		"" if r.events != 0 else " (no effect)"])


## M6b: CRAFT: request rate (like a pick up), a recipe that exists, a station of its kind within
## Config.STATION_REACH_TILES of where the host has the player on its map (M6-fix: Crafting.station_of_kind_near,
## so another kind of station nearer does not hide it; M6b looked only at the nearest station), then
## Crafting.craft on the player's inventory (unlocked, the class, the inputs of the recipe's grade, room: all or
## nothing). The owner gets its inventory. What the bag lacks comes from the chests beside that station as they are now (Crafting.chests_near);
## what left them goes to the map as a CHEST's edits do, so of two who want the last of it the second finds what the first left.
func _craft(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var r: Crafting.Recipe = Crafting.recipe_at(frame.recipe)
	if r == null or r.tomb or r.day:  # the vow on the tomb is each machine's own, the day's for one alone: neither is asked of a host
		_refuse_op(m, frame, Crafting.WHY_BAD_RECIPE)
		return
	if r.rune > 0 and not p.talents.open(r.rune):
		_refuse_op(m, frame, Crafting.WHY_LOCKED)  # his own machine shows no such row
		return
	var of: int = WorldProgress.map_of_call(r.call)
	var at: Crafting.StationAt = Crafting.station_of_kind_near(p.data, p.sim_position, r.station)
	if at == null and (r.call.is_empty() or not Vow.by_door(boss_fight(of), p)):  # a call is paid for by its boss's door too: a broken vow taken again (Main._press_again)
		_refuse_op(m, frame, Crafting.WHY_NO_STATION)
		return
	if frame.blow:
		_strike(m, frame, r)
		return
	# M12c: the world's progress (the altar upgrade raises its tier: the relic held, below the slice's maximum, all or nothing).
	var chests: Array[WorldData.Chest] = Crafting.chests_near(p.data, at)
	var before: Array[Array] = []
	for chest: WorldData.Chest in chests:
		before.append(Storage.copy_slots(chest))
	var first: bool = not r.is_repair() and not r.enchants() and Gear.first_made(p.inventory, r.output)  # as Main asks of his own
	# Whether a name has its gleam (WorldProgress.name_gleams) is known to each machine of its own player alone: here it is the host's, and not asked.
	var o: Crafting.Outcome = Crafting.craft(r, m.class_id, p.inventory, null if r.gleams else world_progress(), s.world.data, chests)
	if not o.ok():
		_refuse_op(m, frame, o.why)
		if not r.call.is_empty() and Crafting.CALL_WHYS.has(o.why):
			_say_refused(m, o.why, of)
		return
	if not r.call.is_empty():
		tell(NetProtocol.Note.CALL_STANDS if o.first else NetProtocol.Note.CALL_PAID, Walls.NO_CELL, m.slot, of, true)
	for i: int in chests.size():
		if chests[i] is Crafting.Beside:
			continue
		var was: Array[ItemStack] = before[i]
		var key: Vector2i = p.data.chests.find_key(chests[i])
		for e: EditLog.WorldEdit in Storage.slot_edits(key, was, chests[i]):
			apply_world_edit(e, m.map_id)
	m.pot = 0 if not Brew.simmers(r) else m.pot + 1 if m.pot > 0 and m.hot_recipe == r and s.tick - m.hot_at < Config.HAMMER_TICKS else 1
	m.hot = o.piece if Hammer.heats(r) else null  # another thing made: the last one's metal is left, as alone
	m.hot_recipe = r
	m.hot_at = s.tick
	var heard: Arena = arenas.get(m.map_id, null)
	BenchWork.tell(heard, p, r, at.rect if at != null else Rect2i(), BenchWork.Did.FIRST if first else BenchWork.Did.MADE)
	m.count_done("craft")
	m.inventory_dirty = true
	_changed = true
	var by: Vector2i = at.rect.position if at != null else Aim.feet_cell(p.sim_position)
	s.log_event("craft", "slot=%d map=%d recipe=%s item=%s count=%d grade=%s station=%d,%d stored=%d steps=%d" % [m.slot, m.map_id, r.id,
		o.item, o.count, ItemDB.GRADE_NAMES[o.grade], by.x, by.y, o.stored, o.steps.size()])
	if r.is_upgrade():
		_altar_raised(m, r, o)


## A villager's request handed over (VillagerTalk): one a day for each villager, for all who play. The sender's bag pays and has the silver, and the farmer
## waters the garden in return (VillageFavour); everyone hears that it is served with the next world message. A villager's share of the bell tower goes the
## same way (Belfry; NetProtocol.hand_is_share), once he has nothing else to ask for today: whole, for as many as play here now, and nothing is paid for it.
func _hand(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	var progress: WorldProgress = world_progress()
	var id: StringName = NetProtocol.hand_to(frame)
	var share: bool = NetProtocol.hand_is_share(frame)
	var why: String = ""
	var r: VillagerTalk.Request = null
	if not m.take_op():
		why = "rate"
	elif p.carrying_altar:
		why = AltarMove.WHY_CARRYING  # as alone (FKey.villager)
	elif not VillagerTalk.may_meet(p.data, id, p.sim_position):
		why = WorldItems.WHY_REACH
	elif frame.count != progress.day & 0xFF:
		why = VillagerTalk.WHY_OTHER_DAY
	else:
		r = VillagerTalk.request(id, p.data.world_seed, progress.day, progress.day_tier)
		if share:
			var first: bool = r != null and not progress.served.has(id)
			r = Belfry.share(progress, id)
			why = Belfry.WHY_NONE if first else Belfry.give(progress, id, p.inventory)
		else:
			why = VillagerTalk.hand_over(id, r, p.inventory, progress) if r != null else VillagerTalk.WHY_SERVED
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	var watered: int = 0
	if id == &"farmer" and not share:
		watered = VillageFavour.water(p.data, farm_of(Config.MAP_SURFACE), func(e: EditLog.WorldEdit) -> void: apply_world_edit(e, Config.MAP_SURFACE))
		var seeds: Array = FirstField.gifts(p.data, p.inventory)
		if not seeds.is_empty():
			FirstField.give(progress, p.inventory, seeds)
			first_field.given(p.data, m.class_id)
			s.log_event("first_field", "slot=%d day=%d sickle=%s" % [m.slot, progress.day, seeds.size() > 1])
	p.inventory.changed.emit()
	m.count_done("hand")
	m.inventory_dirty = true
	_changed = true
	if share:
		s.log_event("belfry", "slot=%d villager=%s item=%s n=%d stage=%d left=%d day=%d" % [m.slot, id, r.item, r.count, Belfry.stage(progress),
			Belfry.left(progress).size(), progress.day])
		return
	s.log_event("favour", "slot=%d villager=%s item=%s n=%d silver=%d day=%d tale=%d watered=%d" % [m.slot, id, r.item, r.count, r.reward, progress.day,
		progress.tale(id), watered])


## F at a villager's new thing (VillageTales): only the smith's grindstone does something, for what the sender has in hand, once a day for each who plays.
func _hone(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	var own: bool = m == s.local
	var piece: ItemStack = p.inventory.selected_stack()
	var why: String = VillageTales.piece_refusal(piece)
	if not m.take_op():
		why = "rate"
	elif p.carrying_altar:
		why = AltarMove.WHY_CARRYING  # as alone: F is the altar's then (FKey.press)
	elif frame.slot != VillagerTalk.IDS.find(&"smith") or not VillageTales.reached(p.data, &"smith", p.sim_position):
		why = WorldItems.WHY_REACH
	elif own and world_progress().marked(WorldProgress.MARK_HONED) or _honed.has(m.class_id):
		why = VillageTales.WHY_DONE
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	piece.tempered = Config.HAMMER_KEEPS
	if own:
		world_progress().mark(WorldProgress.MARK_HONED)
	else:
		_honed.append(m.class_id)
	p.inventory.changed.emit()
	m.count_done("hone")
	m.inventory_dirty = true
	_changed = true
	s.log_event("honed", "slot=%d item=%s day=%d" % [m.slot, piece.id, world_progress().day])


## F at one of the village's lamps on the evening they are lit by hand. One that burns by now (another was first, or night has begun and they come on by
## themselves) is no refusal: whoever asked sees it burn.
func _lamp(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	var why: String = ""
	if not m.take_op():
		why = "rate"
	elif p.carrying_altar:
		why = AltarMove.WHY_CARRYING  # as alone (FKey.lamp)
	elif not s.lamps.reaches(p.data, p.sim_position, frame.slot):
		why = WorldItems.WHY_REACH
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	if not s.lamps.wanted().has(frame.slot):
		return
	if s.lamps.light(frame.slot):
		_changed = true  # the day's mark goes into the world's file
	m.count_done("lamp")
	s.log_event("lamp", "slot=%d lamp=%d lit=%d/%d day=%d" % [m.slot, frame.slot, s.lamps.lit(), s.lamps.total, world_progress().day])


## The one more blow on what `r` mended or made (Hammer), which its sender's machine judged a hit: the piece does not wear for its next Config.HAMMER_KEEPS uses,
## if `m` did that last, the ticks since then allow it and it still has the piece. One blow each; it never makes, spends or mends.
func _strike(m: NetMember, frame: NetProtocol.InputFrame, r: Crafting.Recipe) -> void:
	if Brew.simmers(r):
		_stir(m, frame, r)
		return
	var piece: ItemStack = m.hot
	var since: int = s.tick - m.hot_at
	m.hot = null
	if piece == null or m.hot_recipe != r or not Gear.holds(m.player.inventory, piece):
		_refuse_op(m, frame, Hammer.LOG_COLD)
		return
	if not Hammer.allows(since):
		_refuse_op(m, frame, Hammer.LOG_MISSED)
		return
	piece.tempered = Config.HAMMER_KEEPS
	m.player.inventory.changed.emit()
	m.count_done("hammer")
	var at: Crafting.StationAt = Crafting.station_of_kind_near(m.player.data, m.player.sim_position, r.station)
	var heard: Arena = arenas.get(m.map_id, null)
	BenchWork.tell(heard, m.player, r, at.rect if at != null else Rect2i(), BenchWork.Did.STRUCK)
	m.inventory_dirty = true
	_changed = true
	s.log_event("hammer", "slot=%d item=%s ticks=%d" % [m.slot, piece.id, since])


## And the one at the alchemy table (Brew): the host's own count says whether a herb is left of it.
func _stir(m: NetMember, frame: NetProtocol.InputFrame, r: Crafting.Recipe) -> void:
	var potions: int = m.pot
	var since: int = s.tick - m.hot_at
	m.pot = 0
	if potions == 0 or m.hot_recipe != r:
		_refuse_op(m, frame, Hammer.LOG_COLD)
		return
	if not Hammer.allows(since):
		_refuse_op(m, frame, Hammer.LOG_MISSED)
		return
	var left: bool = Brew.leaves(r, m.player.inventory, m.stirred, potions)
	m.stirred = Brew.counted(m.stirred, potions, left)
	m.count_done("stir")
	var at: Crafting.StationAt = Crafting.station_of_kind_near(m.player.data, m.player.sim_position, r.station)
	var heard: Arena = arenas.get(m.map_id, null)
	BenchWork.tell(heard, m.player, r, at.rect if at != null else Rect2i(), (BenchWork.Did.STIRRED + maxi(Potions.effect_of(r.output), 0)) as BenchWork.Did)
	if left:
		m.inventory_dirty = true
		_changed = true
	s.log_event("stir", "slot=%d recipe=%s potions=%d ticks=%d herb=%d" % [m.slot, r.id, potions, since, int(left)])


## Whether a later notch of the host's own wheel waits to go: it shows already (NetSession.queue_op), and this one would step the hand back.
func _select_waits() -> bool:
	for q: NetProtocol.InputFrame in s.local_ops:
		if q.op == NetProtocol.Op.SELECT:
			return true
	return false


## F on the tomb, shut, or empty once its guest's own screen has asked him (Main._press_tomb offline).
func _press_tomb(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var a: Arena = arenas.get(m.map_id, null)
	if a == null or a.tomb == null or not WorldItems.in_pick_reach(m.player.sim_position, frame.cell):
		_refuse_op(m, frame, WorldItems.WHY_REACH)
		return
	var spent: bool = Tomb.spent_at(a.data, a.tomb.rect.position)
	for e: EditLog.WorldEdit in a.tomb.renew(a, m.player) if spent else a.tomb.press(a, m.player):
		apply_world_edit(e, m.map_id)
	m.inventory_dirty = m.inventory_dirty or spent
	_changed = true
	m.count_done("tomb")


## Select, then pick up, drop, give: rate, then the rules (items/world_items.gd).
func _run_op(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if frame.op == NetProtocol.Op.SELECT:
		# Not rate limited: at most one per frame, frames are limited by the input gate, and it changes
		# no world state (only the held item in the state batches). The client predicted it, so an
		# accepted one sends nothing back; a refused one sends the owner its inventory (_refuse_op).
		if frame.slot < 0 or frame.slot >= p.inventory.hotbar_size:
			_refuse_op(m, frame, WorldItems.WHY_BAD_SLOT)
			return
		if m != s.local or not _select_waits():
			p.inventory.select(frame.slot)
		m.count_done("select")
		_changed = true
		return
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var o: WorldItems.Outcome = null
	match frame.op:
		NetProtocol.Op.PICKUP:
			if Tomb.sealed_at(p.data, frame.cell) or Tomb.spent_at(p.data, frame.cell):
				_press_tomb(m, frame)
				return
			var fell: FallingStar = _star_on(p.data, m.map_id, frame.cell)
			o = WorldItems.pickup(p.data, p.sim_position, m.class_id, p.inventory, frame.cell)
			if fell != null and fell.took(p.data, o):
				Collection.deed(p, &"star")
		NetProtocol.Op.DROP:
			# R83 (together-8): the G key, anyone's (R81 keeps the drops and the edit log bounded, so a client's loop of drops no longer grows them)
			var slot: int = frame.slot if frame.slot >= 0 else p.inventory.selected
			o = WorldItems.drop(p.data, p.sim_position, p.inventory, slot, frame.count, frame.cell)
		NetProtocol.Op.GIVE:
			if m.peer_id != 1 and not s.give_allowed:
				_refuse_op(m, frame, "give off")
				return
			o = WorldItems.give(p.inventory, frame.item_index, frame.count, frame.grade)
	if o == null:
		_refuse_op(m, frame, "unknown request")
		return
	if not o.ok():
		_refuse_op(m, frame, o.why)
		return
	for e: EditLog.WorldEdit in o.edits:
		apply_world_edit(e, m.map_id)
	var op_name: String = NetProtocol.OP_NAMES[frame.op]
	m.count_done(op_name)
	m.inventory_dirty = true
	_changed = true
	if frame.op == NetProtocol.Op.PICKUP:
		pickups += 1
	s.log_event(op_name, "slot=%d item=%s count=%d grade=%s at=%d,%d" % [m.slot, o.item, o.count,
		ItemDB.GRADE_NAMES[clampi(o.grade, 0, 2)], frame.cell.x, frame.cell.y])
	if frame.op == NetProtocol.Op.PICKUP and o.gathered and Farming.herb_kind(o.item) != Farming.KIND_NONE:
		# M5c: a wild herb picked where it grew gives its crop's seed (M5a's offline rule, README "M5a 씨앗 얻기").
		var seeds: int = Farming.seeds_from_wild(p.inventory, o.item)
		s.log_event("seed", "slot=%d from=%s item=%s count=%d" % [m.slot, o.item, Farming.SEEDS[Farming.herb_kind(o.item)],
			seeds])
		var left: EditLog.WorldEdit = Farming.seeds_left_edit(p.data, o.item, seeds, frame.cell)
		if left != null:
			apply_world_edit(left, m.map_id)


## Counts a refused request. A client predicted its hotbar selection, so a refused select sends the
## owner its inventory (the host's selection and ack). The log line is thinned per member and reason
## (the first Config.NET_REFUSAL_LOG_FIRST, then every NET_REFUSAL_LOG_EVERY-th, with the count), so a
## client sending a refused request every frame cannot flood the host log; the counters see them all.
func _refuse_op(m: NetMember, frame: NetProtocol.InputFrame, why: String) -> void:
	var n: int = m.count_refused(why)
	if frame.op in [NetProtocol.Op.SELECT, NetProtocol.Op.SWAP, NetProtocol.Op.STOW, NetProtocol.Op.SUIT, NetProtocol.Op.FILL] and m.gate != null:
		m.inventory_dirty = true  # v29: a SWAP's sender waits for one (SessionClient.swaps), a STOW's, a SUIT's and a FILL's too
	if n <= Config.NET_REFUSAL_LOG_FIRST or n % Config.NET_REFUSAL_LOG_EVERY == 0:
		s.log_event("request_refused", "slot=%d %s: %s n=%d" % [m.slot, frame.describe_op(), why, n])


## Whether member `m` was not told `why` within Config.NET_REFUSAL_SAY_TICKS (a client may ask every frame): he is now.
func _first_told(m: NetMember, why: String) -> bool:
	if m.refusal_told == why and s.tick - m.refusal_told_tick < Config.NET_REFUSAL_SAY_TICKS:
		return false
	m.refusal_told = why
	m.refusal_told_tick = s.tick
	return true


## Why the call of the boss on map `of` was refused, to client `m` alone (the host foresees his own: Main._on_request_made): once in
## Config.NET_REFUSAL_SAY_TICKS for the same reason. The log has it from _refuse_op.
func _say_refused(m: NetMember, why: String, of: int) -> void:
	if m == s.local or not peers_on(m.map_id).has(m.peer_id) or not _first_told(m, why):
		return
	var e: NetProtocol.ShotEvent = _note_event(NetProtocol.Note.CALL_REFUSED, Vector2i(Crafting.CALL_WHYS.find(why), 0), m.slot, of)
	s.send_shots(m.peer_id, NetProtocol.encode_shots(m.map_id, [e] as Array[NetProtocol.ShotEvent]))
	shot_messages_sent += 1


## The host's own frame for this tick (keys / mouse / bot) with one waiting local request attached.
func _local_frame(action: NetBot.Action) -> NetProtocol.InputFrame:
	var p: Player = s.local.player
	p.throws_far = action.far
	p.strolls = action.strolls
	var f: NetProtocol.InputFrame = p.make_frame(action.dir, action.mouse, action.aiming, action.use_pressed,
		action.use_held, action.dash, action.interact, action.skill, action.skill_slot, action.drink)  # M9c: the keys 2 3 R too
	note_pick(s, f)  # M9 review
	_attach_answer(p, f)  # M10b: praying, a key pressed in the window it shows is this player's ANSWER (as a client's)
	attach_local_op(s, p, f, action)
	if f.op != NetProtocol.Op.NONE:
		s.request_made.emit(f)  # 2-3
	return f


## M10b: the host's own player's frame `f` while it prays: its move keys are no move (they are zeroed, it faces the altar) and a key
## pressed from rest while its turn's window is open on this machine (Config.PRAYER_ANSWER_WINDOW_TICKS from the turn's opening, the
## window its HUD shows) becomes the ANSWER request for that turn, like a client's (NetPrayer.attach).
func _attach_answer(p: Player, f: NetProtocol.InputFrame) -> void:
	var before: Vector2i = _answer_keys
	_answer_keys = f.dir
	if prayer == null:
		return
	var id: int = p.get_instance_id()
	var open: bool = prayer.prompt_for(id) >= 0 and prayer.turn_ticks < Config.PRAYER_ANSWER_WINDOW_TICKS
	NetPrayer.attach(p, f, before, open, prayer.number(), prayer.turn)


## Puts a request on frame `f` unless it already carries a use: the bot's request of this tick at
## once (a script that spams requests really sends them every frame), else the next waiting one from
## the keys, paced like the host's rate (NetSession.take_local_token; a select is not rate limited and
## goes on the next free frame) so key presses and --give normally are not refused as "rate" (they
## still can be when the host gets them bunched, after a lost packet or a host hitch: README).
## PICKUP / DROP aim at the target tile; a DROP without a slot drops the selected one. A client
## applies a hotbar selection at once (predicted). M3b: F (PICKUP) on an entrance or stairs tile of the
## player's map is a TRAVEL there, and every tile request names the map the player is on. M5c: F held on the altar
## counts toward ALTAR_LIFT (hold_altar), and F with nothing to pick up next to corruption is the paladin's CHANNEL
## (wants_channel). M7c: F at a chest in reach opens its panel here (NetSession.chest_wanted, no request), F on a door is
## DOOR, a DEMOLISH aims at the target tile (M7-rf review: and carries the piece this machine's world has on top there). M8b: F at
## the merchant in reach opens his shop panel here (NetSession.shop_wanted, no request); BUY / SELL carry their own tile.
static func attach_local_op(session: NetSession, p: Player, f: NetProtocol.InputFrame, action: NetBot.Action) -> void:
	var pr: Prayer = session.host.prayer if session.host != null else (session.client.prayer_net.mirror if session.client != null else null)
	if pr != null and pr.data == p.data and pr.blocks_lift():
		p.altar_hold_ticks = 0  # as offline (Main.step_altar_hold): no bar fills for what is refused
	else:
		hold_altar(p, f, players_with(session, p))  # M5c: may put ALTAR_LIFT on this frame
	var q: NetProtocol.InputFrame = null
	if action.op != null:
		if f.op != NetProtocol.Op.NONE:
			session.queue_op(action.op)
			return
		q = action.op
		if session.role == NetSession.Role.CLIENT and q.op == NetProtocol.Op.SELECT:
			p.inventory.select(q.slot)
	elif f.op == NetProtocol.Op.NONE and not session.local_ops.is_empty() \
			and (session.local_ops[0].op == NetProtocol.Op.SELECT or session.local_ops[0].op == NetProtocol.Op.LEAVE
				or session.take_local_token()):
		q = session.local_ops.pop_front()
	if q == null:
		return
	f.op = q.op
	f.slot = q.slot
	f.count = q.count
	f.item_index = q.item_index
	f.grade = q.grade
	f.cell = q.cell
	f.recipe = q.recipe
	f.blow = q.blow
	f.thing = q.thing
	f.chest_take = q.chest_take
	f.chest_half = q.chest_half
	f.sell_all = q.sell_all  # M8b
	if q.op == NetProtocol.Op.PICKUP or q.op == NetProtocol.Op.DROP or q.op == NetProtocol.Op.DEMOLISH:
		f.cell = p.aim_cell
	if q.op == NetProtocol.Op.DEMOLISH:
		f.piece = Building.top_code(p.data, f.cell) if p.data != null else 0  # M7-rf review: what it shows on top
	if q.op == NetProtocol.Op.PICKUP and p.data != null and WorldItems.is_portal(p.data, f.cell):
		f.op = NetProtocol.Op.TRAVEL
		# 2-1b: a held Space (Player.make_frame) was for this map. The host moves the player before it steps this frame, and a client makes
		# frames here for a round trip yet: either would dash on the other map (a dash names no map).
		f.dash = false
		p.clear_input_buffer()
	elif q.op == NetProtocol.Op.PICKUP and p.data != null and p.data.shop != null and Merchant.at(p.data, p.sim_position, f.cell):
		# M8b: F at the merchant opens his shop panel on this machine (Main; offline Main.pick_up's order: after the ways, before
		# the chest); nothing goes to the host until a click buys or sells.
		session.shop_wanted.emit(f.cell)
		f.op = NetProtocol.Op.NONE
		return
	elif q.op == NetProtocol.Op.PICKUP and p.data != null and Storage.chest_for(p.data, p.sim_position, f.cell).has_area():
		# M7c: F at a chest opens its panel on this machine (Main); nothing goes to the host until a click moves a stack.
		session.chest_wanted.emit(Storage.chest_for(p.data, p.sim_position, f.cell))
		f.op = NetProtocol.Op.NONE
		return
	elif q.op == NetProtocol.Op.PICKUP and p.data != null and (Building.door_cell(p.data, f.cell) != Walls.NO_CELL or Building.lamp_out(p.data, f.cell)):
		f.op = NetProtocol.Op.DOOR  # M7c: F on a door or its face opens or closes it (offline Main.pick_up's order); R124: or lights a lantern
	if q.op == NetProtocol.Op.PICKUP and f.op == NetProtocol.Op.PICKUP and p.data != null:
		f.cell = FKey.take_cell(p, f.cell)  # R82 (night-1): nothing on the aimed tile, the loot under the feet (the host's pickup takes that tile)
	if q.op == NetProtocol.Op.DROP and q.slot < 0:
		f.slot = p.inventory.selected
	if q.op == NetProtocol.Op.PRAY and p.data != null and p.data.altar_rect.has_area():
		# M10b: a tap turns the player toward the altar on this frame (where the host's prayer has it face when it joins, starts or
		# meditates), so the prediction's facing is the host's whatever the host decides (IMPL "M10b 기도 탭의 바라보기").
		f.look = RigData.facing_toward(p.sim_position, p.data.altar_center_px())
	if q.op == NetProtocol.Op.PICKUP and f.op == NetProtocol.Op.PICKUP and wants_channel(p, f.cell):
		# M5c: F with nothing to pick up next to corruption is the paladin's channel (offline Main.pick_up's rule); the
		# frame starts it at once in the client's prediction, and the host decides it again (_channel).
		f.op = NetProtocol.Op.CHANNEL
		f.channel = true
	if p.data != null and NetProtocol.op_has_map(f.op):
		f.map = p.data.map_id


## M5c: F aimed at tile `c` would start player `p`'s purification channel (as offline: nothing to pick up there, the
## paladin with corruption on or next to its feet tile, not carrying the altar, not channelling already). M5-fix: not F
## aimed at an altar tile (Main.pick_up's rule: that F is the altar's).
static func wants_channel(p: Player, c: Vector2i) -> bool:
	return p.data != null and p.purify_on and not p.carrying_altar and p.channel_tick == 0 and p.vitals.alive() \
		and not AltarMove.is_altar_cell(p.data, c) and not Tomb.sealed_at(p.data, c) and not Tomb.spent_at(p.data, c) \
		and WorldItems.pickup_check(p.data, p.sim_position, c) in [WorldItems.WHY_NOTHING, WorldItems.WHY_OUTSIDE] \
		and Purify.channel_refusal(p.data, p.class_id(), p.sim_position).is_empty()


## M5-fix: the players on player `p`'s map as `session` has them (a client: the others as drawn, their vitals from the
## states), `p` included; AltarMove.hold_counts reads who lies downed near it.
static func players_with(session: NetSession, p: Player) -> Array[Player]:
	var out: Array[Player] = []
	var map: int = p.data.map_id if p.data != null else Config.MAP_SURFACE
	for slot: int in session.slots():
		var m: NetMember = session.members[slot]
		if m.player != null and is_instance_valid(m.player) and m.map_id == map:
			out.append(m.player)
	return out


## M5c: F held aimed at an altar tile counts on player `p` (the local one: its keys or bot); after
## Config.ALTAR_PICKUP_HOLD_TICKS frames of it frame `f` carries the ALTAR_LIFT request (the host counts the F-held frames
## itself before it lifts). Letting go, aiming away, an action, going down or carrying start the count over (offline
## Main.step_altar_hold's rule). M5-fix: so do a running channel and a downed player within revive reach (`players`,
## AltarMove.hold_counts), as on the host.
static func hold_altar(p: Player, f: NetProtocol.InputFrame, players: Array[Player] = []) -> void:
	if p.data == null or not p.purify_on or not f.interact or not AltarMove.hold_counts(p, players) \
			or not AltarMove.pickup_refusal(p.data, p.class_id(), p.sim_position, p.aim_cell).is_empty():
		p.altar_hold_ticks = 0
		return
	p.altar_hold_ticks += 1
	if p.altar_hold_ticks >= Config.ALTAR_PICKUP_HOLD_TICKS and f.op == NetProtocol.Op.NONE:
		p.altar_hold_ticks = 0
		f.op = NetProtocol.Op.ALTAR_LIFT
		f.cell = p.aim_cell
		f.map = p.data.map_id


## Each member whose inventory changed gets it (its own only), with its last handled frame.
func _send_inventories() -> void:
	var peers: Array[int] = remote_peers()
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		if not m.inventory_dirty or m.gate == null or not peers.has(m.peer_id):
			continue
		m.inventory_dirty = false
		s.send_inventory(m.peer_id, NetProtocol.encode_inventory(m.player.inventory, m.gate.last_seq))


## format-29: everyone is told a member's worn look when it is not what they were last told (the worn message). Looked at every tick, so
## whatever changes what is worn (a request, a death, a piece that breaks) is seen here and not in each of those places. Gear.look_of is 0
## for every inventory of this build: nothing is ever sent.
func _send_worn() -> void:
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		var look: int = Gear.look_of(m.player.inventory)
		if look == m.worn_look:
			continue
		m.worn_look = look
		var payload: PackedByteArray = NetProtocol.encode_worn(slot, look)
		for peer: int in remote_peers():
			s.send_worn(peer, payload)


## The elites that fell this tick, to each client that fought them (Talents.fell counted them on its member): its own character's file keeps the number. The
## host's own player counts on his character's at once (Main._watch_talents).
func _send_elites() -> void:
	var peers: Array[int] = remote_peers()
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		if m == s.local or m.player.talents == null or m.player.talents.news.is_empty():
			continue
		for kind: StringName in m.player.talents.news:
			if peers.has(m.peer_id):
				s.send_your_elite(m.peer_id, NetProtocol.encode_your_elite(kind))
				s.log_event("talent", "slot=%d elite=%s" % [slot, kind])
		m.player.talents.news.clear()


# --- movement --------------------------------------------------------------------------------

## A client's input frames.
func on_input(peer_id: int, payload: PackedByteArray) -> void:
	if s.over:
		return
	var slot: int = roster.slot_of(peer_id)
	if slot < 0 or not s.members.has(slot) or s.members[slot].gate == null:
		s.unknown_senders += 1
		return
	s.members[slot].gate.receive(NetProtocol.decode_inputs(payload))
	s.members[slot].heard_tick = s.tick


func tick(action: NetBot.Action, now: int) -> void:
	_changed = false
	var ids: Dictionary[int, int] = {}  # M9c: the players' slots by node id (the arenas' events name players by slot)
	for slot: int in s.slots():
		ids[s.members[slot].player.get_instance_id()] = slot
	for map: int in arenas:
		arenas[map].now = s.tick
		arenas[map].slots = ids
	_slot_by_id.merge(ids, true)  # M10b: a member who leaves this tick is still named by its slot in the prayer's events
	if prayer != null:
		prayer.clock = s.tick - 1  # M10b: this tick's taps happen before its step (Prayer.Event.tick), the step makes it s.tick
	for slot: int in s.slots():
		s.members[slot].refill_ops()
	_tick_skills()  # M9c: the skill clocks, before this tick's frames
	for map: int in Config.MAP_NAMES.size():
		Vitals.hurry_alone(players_on(map))  # R82 (night-7): nobody up on the map, a shorter wait down
	# Every player runs the same frame rule (run_frame): the facing follows the look or the direction
	# (Movement.facing_for), requests are checked at the frame's position.
	run_frame(s.local, _local_frame(action))
	# Real time since the last tick refills the input gates (a hitch's lost ticks included).
	var now_usec: int = Time.get_ticks_usec()
	var elapsed_ticks: float = InputGate.ticks_between(_last_take_usec, now_usec)
	_last_take_usec = now_usec
	s.late_ticks += maxf(elapsed_ticks - Engine.max_physics_steps_per_frame, 0.0)
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		if m.gate == null:
			continue
		run_client_frames(m, m.gate.take(elapsed_ticks), elapsed_ticks)
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		if m.respawn_pending and not streams.has(m.peer_id):
			_respawn(m)
	_step_torches()
	_step_day()  # 2-4a: before the arenas (the surface's reads the night), like offline Main
	_step_arenas()
	_step_boss()  # M12c: the fight's log lines, a kill's relics (in this tick's frames or the step) to their owners
	_step_creatures()  # M11c: after the combat (its kills' drops lie down this tick), like offline Main
	_check_carriers()  # M5c: a carrier who went down this tick sets the altar down
	_step_deeds()
	_step_prayer()  # M10b: after the combat and the carriers (a hit this tick is the prayer's), like offline Main
	_step_spread()  # 2-4a: then the spread (the farms read the corruption this tick left), like offline Main
	_step_farms()  # M5c: after the players and the arenas, like offline (Main: players, combat, farms)
	_step_first_field()
	_step_forests()  # M7c: then the stumps grow back (offline Main: farms, forests)
	_step_dusts()  # R89
	for slot: int in s.slots():
		var on: Arena = arenas.get(s.members[slot].map_id, null)
		BenchWork.broke(on, s.members[slot].player)
	_step_shop()  # M8b: then the shop's clock (offline Main: forests, shop)
	if s.tick % Village.RAISE_RETRY_TICKS == 0 and not s.bots.finishing:
		raise_village(true)  # R92
	_trim_logs()
	# A request's change, or any client frame handled (its acknowledgement goes out): not quiet.
	if _changed or _frames > 0:
		broadcast.note_activity(s.tick)
	_frames = 0
	for slot: int in s.members:
		var pl: Player = s.members[slot].player
		if pl.walking or pl.action_anim >= 0 or pl.channel_tick > 0 or not pl.vitals.idle():
			broadcast.note_activity(s.tick)  # before this tick's batch decision (M4b: a timer runs)
			break
	if action.edit != null:
		edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, action.edit.cell, action.edit.terrain))
	if action.heretic != null:
		# M7c, test only (bot "heretic"): a heretic on the host's map now (a session test brings one in on cue).
		var hc: Vector2i = action.heretic
		var ha: Arena = arenas.get(s.local.map_id, null)
		if ha != null:
			var h: HereticSim = ha.spawn_heretic(Arena.spawn_feet(hc), action.heretic_kind, action.heretic_elite)
			s.log_event("heretic", "map=%d id=%d at=%d,%d kind=%s%s" % [s.local.map_id, h.id, hc.x, hc.y, h.kind, ":elite" if h.elite else ""])
	if not action.creature.is_empty():
		_put_bot_creature(action)  # M11c, test only (bot "creature")
	if action.hurt_slot >= 0:
		# M10b, test only (bot "hurt"): a member takes a hit now (Player.take_hit: the prayer hears it like a heretic's).
		var hit: NetMember = s.members.get(action.hurt_slot, null)
		var landed: int = hit.player.take_hit(action.hurt_amount) if hit != null else 0
		s.log_event("test_hurt", "slot=%d amount=%d landed=%s" % [action.hurt_slot, action.hurt_amount, landed != 0])
	if not action.mark.is_empty():
		s.bots.mark(action.mark)
	if action.leave:
		s.log_event("bot", "leave is for clients; the host ignores it")
	if action.close:
		s.bot_close.emit()  # test only, as a client's (SessionBots.client_after_tick): Main.request_close
	if action.stall_ms > 0:
		s.stall_after_tick(action.stall_ms)
	_drop_silent_peers(now)
	_pump_streams()
	var batch_tick: bool = s.tick % (Config.NET_TICK_RATE / Config.NET_STATE_HZ) == 0
	if batch_tick:
		_send_states()
	_send_enemies(batch_tick)
	_send_creatures(batch_tick)  # M11c
	_send_shot_events()
	_send_fights()
	_send_prayer()  # M10b
	_send_world()  # M11c: the collection; M12c: and the world's progress
	_send_inventories()
	_send_worn()  # format-29
	_send_elites()
	if batch_tick:
		_send_skills()  # M9c
	s.bots.host_after_tick(now)


## Runs the frames the input gate gave client member `m` this host tick, against host time (M4-fix,
## Config.NET_HOST_STEPS_AFTER_TICKS): while the member is timed (vitals running a timer, or a body action
## playing) its clock debt grows by one a host tick and shrinks by one a frame it runs; a frame that would
## run with no debt left waits for a later tick (put back in the gate), so its timers (stagger, dash and its
## cooldown, invulnerability, down and respawn time, the action) never run faster than the host's clock.
## When its vitals run and the debt passes the threshold (a client that went quiet, or sends a frame now and
## then), the host steps it itself with an empty frame each tick. Idle, the debt is 0.
## Audit 12-11 #14: `elapsed` is the real time (ticks) this host tick measured. Time a host stall lost (beyond the ticks Godot ran) counts too
## (NetMember.clock_lost): that many more frames may run, so the timers still never run faster than real time, and a client that keeps a timer
## running is no longer left behind by every stall. The host-step threshold reads the debt alone.
func run_client_frames(m: NetMember, frames: Array[NetProtocol.InputFrame], elapsed: float = 1.0) -> void:
	if m.leaving:
		return  # M13 review: after its LEAVE nothing of it runs (the gate took the frames: acknowledged, never run)
	if timed(m):
		m.clock_debt += 1
		m.clock_lost += clampf(elapsed, 0.0, float(InputGate.MAX_REFILL_TICKS)) - 1.0
	else:
		m.clock_debt = 0
		m.clock_lost = 0.0
	# The sum is bounded by capping the stall's allowance, never the debt: the host-step threshold reads the debt, and a debt held under it
	# after a long stall left a silent timed client unstepped for good (audit #14 review: a downed client that never died).
	var ahead: int = mini(maxi(0, floori(m.clock_lost)), InputGate.MAX_REFILL_TICKS - maxi(m.clock_debt, 0))
	var ran: int = 0
	for frame: NetProtocol.InputFrame in frames:
		if m.leaving:
			ran += 1
			continue  # M13 review: the frames after its LEAVE in this tick's take: acknowledged, never run
		var was_timed: bool = timed(m)
		if was_timed and m.clock_debt + ahead <= 0:
			break
		run_frame(m, frame)
		ran += 1
		if was_timed:
			m.clock_debt -= 1
	if ran < frames.size():
		var held: Array[NetProtocol.InputFrame] = []
		held.assign(frames.slice(ran))
		m.gate.put_back(held)
		m.frames_held += held.size()
	if not timed(m) or m.leaving:
		m.clock_debt = 0
		m.clock_lost = 0.0
		m.host_stepping = false
		return
	if m.clock_debt <= Config.NET_HOST_STEPS_AFTER_TICKS:
		if m.clock_debt < Config.NET_HOST_STEPS_AFTER_TICKS:
			m.host_stepping = false
		return
	if m.player.vitals.idle():
		m.clock_debt = Config.NET_HOST_STEPS_AFTER_TICKS  # only an action (M5c: or a channel) plays: it waits for the frames
		return
	if not m.host_stepping:
		m.host_stepping = true
		s.log_event("host_steps", "slot=%d: %d ticks behind the host while %s" % [m.slot, m.clock_debt,
			m.player.vitals.describe()])
	m.host_steps += 1
	run_frame(m, NetProtocol.InputFrame.new())
	m.clock_debt -= 1


## M4-fix: member `m` is timed: its vitals run a timer (Vitals.idle false) or a body action plays. Its
## frames are then its clock (a client records one every tick, Prediction.step_frame). M5c: or its purification
## channel runs (like an action: the host waits for its frames).
static func timed(m: NetMember) -> bool:
	return not m.player.vitals.idle() or m.player.action_anim >= 0 or m.player.channel_tick > 0


## One state batch for everybody while something changed, a reliable keyframe once it stops.
func _send_states() -> void:
	var states: Array[NetProtocol.PlayerState] = []
	for slot: int in s.slots():
		states.append(s.members[slot].state())
	match broadcast.decide(s.tick, states):
		StateBroadcast.Send.BATCH:
			for peer: int in remote_peers():
				s.send_state(peer, broadcast.payload)
		StateBroadcast.Send.KEYFRAME:
			for peer: int in remote_peers():
				s.send_keyframe(peer, broadcast.payload)


## Whether `p`'s client is on its way out: its LEAVE ran, and what comes into his bag here since then no longer reaches him.
func is_leaving(p: Player) -> bool:
	return s.members.values().any(func(m: NetMember) -> bool: return m.player == p and m.leaving)


## Member `m`'s connection ended: his share of a boss (its relic, a called one's reward), if his line was dead already as he got it (nobody can tell then: one who stands still
## is as silent), goes to where the boss stood, and everybody hears whose it is.
func _share_back(m: NetMember) -> void:
	if m.share.is_empty() or m.leaving or m.heard_tick > m.share_tick + Config.NET_SHARE_SURE_TICKS or s.tick - m.share_tick > Config.NET_SHARE_BACK_TICKS:
		return
	for e: EditLog.WorldEdit in boss_fight(m.share_map).lay_share(m.share):
		apply_world_edit(e, m.share_map)
	tell(NetProtocol.Note.CALL_SHARE_LEFT, Walls.NO_CELL, Config.CLASSES.find(m.class_id), m.share_map, true)


func _drop_silent_peers(now: int) -> void:
	_admit_held()
	var peer: MultiplayerPeer = s.multiplayer.multiplayer_peer
	for id: int in connected_ms.keys():
		if now - connected_ms[id] > int(Config.NET_HELLO_TIMEOUT_SEC * 1000.0):
			connected_ms.erase(id)
			s.log_event("dropped", "peer=%d reason=no_hello" % id)
			peer.disconnect_peer(id)
	for id: int in refused_ms.keys():
		if now - refused_ms[id] > int(Config.NET_REFUSE_GRACE_SEC * 1000.0):
			refused_ms.erase(id)
			s.log_event("dropped", "peer=%d reason=refused_still_connected" % id)
			peer.disconnect_peer(id)
	for id: int in leaving_ms.keys():
		if now - leaving_ms[id] > int(Config.NET_LEAVE_GRACE_SEC * 1000.0):
			leaving_ms.erase(id)
			s.log_event("dropped", "peer=%d reason=left_still_connected" % id)
			peer.disconnect_peer(id)


## Welcomed clients (not the host itself, not a joiner still loading its world) a message can
## still reach.
func remote_peers() -> Array[int]:
	var out: Array[int] = []
	for peer: int in roster.peers():
		if peer != 1 and not (streams.has(peer) and not streams[peer].entry) and s.transport.can_send_to(peer):
			out.append(peer)
	return out


## M3b: the welcomed clients on map `map` whose entry to it is complete (they get its live edits; one
## still receiving the map gets the edits made meanwhile after its map entry).
func peers_on(map: int) -> Array[int]:
	var out: Array[int] = []
	for peer: int in remote_peers():
		var slot: int = roster.slot_of(peer)
		if slot < 0 or not s.members.has(slot) or s.members[slot].map_id != map:
			continue
		if streams.has(peer) and streams[peer].entry:
			continue
		out.append(peer)
	return out


## Nobody is half-way in: no connection without hello, no refused one still there, no world still
## being sent.
func settled() -> bool:
	return connected_ms.is_empty() and refused_ms.is_empty() and streams.is_empty()


# --- combat (M4b) ----------------------------------------------------------------------------------

## A new member's start: its class weapon in Config.START_WEAPON_SLOT (as offline), the test start HP
## (--test-start-hp=<class>:<hp>), its hits logged and counted.
func _equip(m: NetMember) -> void:
	Main.give_start_weapon(m.player, true)  # playtest start-1: in hand, as offline (the owner gets the selection with its inventory)
	Main.give_start_torches(m.player)  # R82 (dungeon1-9), as offline
	m.player.gear_on = true  # M7c: armour, its defence and its wear on knife hits, tier-1 damage and wear (the host's rules)
	m.player.talents = Talents.new()  # what is cut into his gear works here too, and the elites he fights are counted (_send_elites)
	m.player.skills_on = true  # M9c: the skill kit, its clock on host time (_tick_skills)
	m.player.skills_clock_external = true
	m.player.mark_provider = _has_mark.bind(m)
	_fill_choice(m)
	m.inventory_dirty = true
	if s.options.test_start_hp.has(m.class_id):
		m.player.vitals.hp = clampi(s.options.test_start_hp[m.class_id], 1, Config.PLAYER_HP_MAX)
	set_test_resource(m)
	m.player.hurt.connect(_on_member_hurt.bind(m))
	m.player.revived.connect(_on_member_revived.bind(m))
	m.player.channel_broken.connect(_on_member_channel_broken.bind(m))  # M5-fix: every break, a hit's too


## M9c, test only (--test-start-resource): the class meter starts there (cut to its cap; the herbalist's material is items: --give). Once as the
## member joins and once more as the bots start (SessionBots): the paladin's fades while the other processes are still starting.
func set_test_resource(m: NetMember) -> void:
	if s.options.test_start_resource.has(m.class_id):
		m.player.skills.resource = clampi(s.options.test_start_resource[m.class_id], 0, Skills.resource_cap(m.class_id))


func _on_member_hurt(amount: int, downed: bool, m: NetMember) -> void:
	m.count_combat("hurt")
	if downed:
		m.count_combat("downed")
	if m.player.gear_on and not Gear.wearing(m.player.inventory).is_empty():
		m.inventory_dirty = true  # M7c: what is worn took its part and wore (Player.take_hit): the owner sees its durability
	s.log_event("hurt", "slot=%d map=%d amount=%d hp=%d%s" % [m.slot, m.map_id, amount, m.player.vitals.hp,
		" DOWN" if downed else ""])
	if prayer != null:
		prayer.on_hurt(m.player)  # M10b: a participant hit leaves (the cleric: it stops), a meditation breaks, the combat clock
		_harvest_prayer()


func _on_member_revived(m: NetMember) -> void:
	m.count_combat("revived")
	s.log_event("revived", "slot=%d map=%d hp=%d" % [m.slot, m.map_id, m.player.vitals.hp])


## One Arena (and its view, and its enemy broadcast) per map this host has, like offline (Main.setup_combat);
## spawns from the world seed unless --test-no-spawns; the test heretics (--test-heretic on the surface,
## --test-dungeon-heretic, 2-4b: --test-dungeon2-heretic) and the shrine's test HP (--test-shrine-hp). 2-4c: both dungeons' arenas own their
## boss (_setup_boss). M11c: the world's collection first, and the surface's arena holds the herd (natural creatures unless
## --test-no-creatures), which places the rare zone.
func _setup_combat() -> void:
	_setup_collection()
	for map: int in s.worlds:
		var w: GameWorld = s.worlds[map]
		if w == null or w.data == null:
			continue
		var a: Arena = Arena.new()
		a.setup(w.data, w.data.world_seed)
		a.logging = true
		a.told.connect(tell.bind(map))
		a.third.on = true
		a.trails = true
		a.swat.ticks = Swat.TICKS
		WorldRules.setup_arena(a, day, spread, s.options)  # M9c: threat; 2-4a: the kinds and elites, the night, the small shrines
		if a.hauler != null:
			Hauler.ways(w.data.world_seed, w.data.size)  # while the session opens, as Main.ensure_combat
		if BossSim.who_on(map) != &"":
			_setup_boss(a, w)  # M12c: before its view (CombatView draws the fight it finds); 2-4c: the saint's too
		a.mixed_on = true
		a.mixed_as = s.options.test_mixed
		a.pairs_on = true
		a.pair_as = s.options.test_pair
		if map == Config.MAP_SURFACE:
			a.road_on = true
			a.herd = Creatures.new()
			a.herd.setup(w.data, w.data.world_seed, not s.options.test_no_creatures)
			w.show_rare_zone()
		arenas[map] = a
		enemy_casts[map] = StateBroadcast.new()
		var v: CombatView = CombatView.new()
		v.name = &"Combat"
		v.creatures_by_owner = true  # perf [2]: _step_creatures shows the herd after its step
		w.add_child(v)
		v.setup(a, w.entities)
		views[map] = v
	_apply_loaded_combat()  # M13b: a saved world's heretics, herd and boss, before the test flags (they go on top, like play)
	var pillars_on: int = Config.MAP_DUNGEON2 if s.options.boss2 else Config.MAP_DUNGEON  # 2-4c: --test-pillar-hits is the saint's with --boss2
	for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3]:
		var fight: BossFight = boss_fight(map)
		if fight == null:
			continue
		if map == pillars_on:
			for i: int in s.options.test_pillar_hits:
				fight.set_pillar_hits(i, s.options.test_pillar_hits[i])
		arenas[map].shot_events.clear()  # nobody is on the map yet: the pillars' states go with the snapshot
		s.log_event(_boss_tag(fight), "room %s" % fight.describe())
	if arenas.has(Config.MAP_SURFACE):
		WorldRules.put_test_heretics(arenas[Config.MAP_SURFACE], s.options.test_heretics, s.options)
	if arenas.has(Config.MAP_DUNGEON):
		WorldRules.put_test_heretics(arenas[Config.MAP_DUNGEON], s.options.test_dungeon_heretics, s.options)
		if s.options.test_shrine_hp > 0 and arenas[Config.MAP_DUNGEON].shrine_rect().has_area():
			arenas[Config.MAP_DUNGEON].shrine_hp = s.options.test_shrine_hp
	if arenas.has(Config.MAP_DUNGEON2):
		WorldRules.put_test_heretics(arenas[Config.MAP_DUNGEON2], s.options.test_dungeon2_heretics, s.options)


## The players on map `map` in slot order (the arena's fixed order).
func players_on(map: int) -> Array[Player]:
	var out: Array[Player] = []
	for slot: int in s.slots():
		if s.members[slot].map_id == map:
			out.append(s.members[slot].player)
	return out


## The member whose Player node has instance id `id`, or null.
func member_of(id: int) -> NetMember:
	for slot: int in s.members:
		if s.members[slot].player != null and s.members[slot].player.get_instance_id() == id:
			return s.members[slot]
	return null


## Every map with a player on it steps its arena (revives, heretics, shots, spawns; a map nobody is on
## waits, M4a); its world edits (the shrine breaking) go out like any other; the hits are logged.
func _step_arenas() -> void:
	var maps: Array[int] = []
	maps.assign(arenas.keys())
	maps.sort()
	for map: int in maps:
		var players: Array[Player] = players_on(map)
		var a: Arena = arenas[map]
		if not players.is_empty():
			var were: int = a.people
			var up: Array[Player] = players.filter(func(p: Player) -> bool: return p.vitals.alive())
			var edits: Array[EditLog.WorldEdit] = a.step(players)
			for p: Player in up:
				if p.vitals.life == Vitals.Life.DOWN:
					_say_felled(member_of(p.get_instance_id()))
			if a.people != were:
				s.log_event("people", "map=%d players=%d cap=%d interval=%d" % [map, a.people, a.cap(), a.spawn_interval()])
			if a.attacks_started > 0:
				for h: HereticSim in a.heretics:
					if h.state == HereticSim.State.ATTACK and h.state_ticks == 0:
						var target: NetMember = member_of(h.target_id)
						s.log_event("heretic_attack", "map=%d heretic=%d slot=%d at=%d,%d kind=%s" % [map, h.id,
							target.slot if target != null else -1, roundi(h.pos.x), roundi(h.pos.y), h.kind])
			for e: EditLog.WorldEdit in edits:
				apply_world_edit(e, map)
				_changed = true
			var shrine: Array[EditLog.WorldEdit] = _shrine_edits(edits)  # M12c: the boss's relic drops are no shrine
			if not shrine.is_empty():
				s.log_event("shrine_broken", "map=%d at=%d,%d (a shot)" % [map, shrine[0].cell.x, shrine[0].cell.y])
			for sp: Arena.Splash in a.splashes:
				if sp.age == 0:  # M6b: broke this tick
					_changed = true
					s.log_event("splash", "map=%d id=%d item=%s at=%d,%d why=%s players=%d heretics=%d" % [map, sp.id,
						sp.item, roundi(sp.pos.x), roundi(sp.pos.y), sp.why, sp.players, sp.heretics])
			_note_kinds(map)
		else:
			for e: EditLog.WorldEdit in a.take_drops_due():  # 2-4a: an elite killed on the tick its last player left still drops
				apply_world_edit(e, map)
		var emptied: bool = players.is_empty() and a.occupied
		if emptied:
			# M4-fix: its last player left: attacks stop without the knife, the shots in the air are gone
			# (README "M4-fix 빈 지도"); the map then waits as before.
			var cancelled: int = a.stat("attacks_cancelled")
			a.idle_tick()
			s.log_event("map_emptied", "map=%d heretics=%d attacks_cancelled=%d" % [map, a.heretics.size(),
				a.stat("attacks_cancelled") - cancelled])
		_flush_hits(map)
		# M4-fix: a map nobody is on is drawn once more when it empties, then left alone (it does not change).
		if (emptied or not players.is_empty()) and views.has(map) and is_instance_valid(views[map]):
			views[map].sync(players)


## 2-4a results: the kinds on map `map` after its step and the most live heretics it had.
func _note_kinds(map: int) -> void:
	var a: Arena = arenas[map]
	for h: HereticSim in a.heretics:
		var key: Vector2i = Vector2i(map, h.id)
		if not _kind_ids.has(key):
			_kind_ids[key] = true
			var kind: String = ("elite " if h.elite else "") + String(h.kind)
			var n: int = kinds_seen.get(kind, 0)
			kinds_seen[kind] = n + 1
	var most: int = alive_max.get(map, 0)
	alive_max[map] = maxi(most, a.alive_heretics())


## The hits on map `map`'s heretics since the last tick: logged, counted per member. M6-fix: a poison tick counts
## as the thrower's "poison_hits" (not "hits", the weapon hits) and its line says POISON; its kill is a kill.
func _flush_hits(map: int) -> void:
	var a: Arena = arenas[map]
	for h: Arena.Hit in a.hits:
		var m: NetMember = member_of(h.by_id)
		var slot: int = m.slot if m != null else -1
		if not h.creature.is_empty():
			# M11c: a blow on a creature (its death is the herd's line, _step_creatures).
			if m != null:
				m.count_combat("creature_hits")
			s.log_event("hunt", "hit slot=%d kind=%s id=%d amount=%d hp=%d%s" % [slot, h.creature, h.heretic_id, h.amount, h.hp_after,
				" KILLED" if h.killed else ""])
			continue
		if m != null:
			m.count_combat("poison_hits" if h.poison else "hits")
			if h.killed:
				m.count_combat("kills")
		s.log_event("hit", "slot=%d map=%d heretic=%d amount=%d hp=%d%s%s" % [slot, map, h.heretic_id, h.amount, h.hp_after,
			" POISON" if h.poison else "", " KILLED" if h.killed else ""])
	a.hits.clear()


## Each map's enemy batch to the members on it (peers_on): on a batch tick while something changed, a
## reliable keyframe once it stops (StateBroadcast per map), and at once on a tick a heretic starts an
## attack (Config.NET_ENEMY_SEND_ON_ATTACK).
func _send_enemies(batch_tick: bool) -> void:
	for map: int in arenas:
		var a: Arena = arenas[map]
		var urgent: bool = Config.NET_ENEMY_SEND_ON_ATTACK and (a.attacks_started > 0 or _boss_attacked(a))
		if not batch_tick and not urgent:
			continue
		var bc: StateBroadcast = enemy_casts[map]
		bc.note_activity(s.tick)
		var payload: PackedByteArray = enemy_payload(map)
		match bc.decide_encoded(s.tick, payload):
			StateBroadcast.Send.BATCH:
				if urgent and not batch_tick:
					enemy_urgent_sends += 1
				for peer: int in peers_on(map):
					s.send_enemies(peer, payload)
					enemy_batches_sent += 1
			StateBroadcast.Send.KEYFRAME:
				for peer: int in peers_on(map):
					s.send_enemy_keyframe(peer, payload)
					enemy_keyframes_sent += 1


## Words of map `map` (Arena.told: NetProtocol.Note, its tile, a number of its own) for every member there, this machine's too; `everywhere`: for those on
## the other maps as well. They go out with the tick's shot events; who arrives later is not told.
func tell(note: int, cell: Vector2i, n: int, map: int, everywhere: bool = false) -> void:
	s.log_event("told", "map=%d note=%d at=%d,%d n=%d" % [map, note, cell.x, cell.y, n])
	for on: int in arenas:
		if on != map and not everywhere:
			continue
		arenas[on].shot_events.append(_note_event(note, cell, n, map))
		if s.local != null and s.local.map_id == on:
			s.told.emit(note, cell, n, map)


static func _note_event(note: int, cell: Vector2i, n: int, map: int) -> NetProtocol.ShotEvent:
	var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
	e.kind = NetProtocol.ShotEvent.Kind.NOTE
	e.sub = note
	e.id = map
	e.cell = cell
	e.count = n
	return e


## A member who just arrived on map `map` (welcome, map entry): its enemies as a reliable keyframe and the
## shots in the air there (as let-go events).
func send_combat_snapshot(peer: int, map: int) -> void:
	var a: Arena = arenas.get(map, null)
	if a == null:
		return
	s.send_enemy_keyframe(peer, enemy_payload(map))
	enemy_keyframes_sent += 1
	if map == Config.MAP_SURFACE:
		_creature_snapshot(peer)  # M11c
	var flying: Array[NetProtocol.ShotEvent] = a.foe_snapshot_events(s.tick)  # 2-4a: first: the burning ground, then what flies
	for shot: Arena.Shot in a.shots:
		if not shot.done:
			flying.append(Arena.shot_event(shot))  # M9c: a skill's shot names its skill
	# M6b: the thrown potions in the air and the splashes still shown.
	for f: Arena.Flask in a.flasks:
		if not f.done:
			flying.append(a.flask_event(f))
	for sp: Arena.Splash in a.splashes:
		flying.append(Arena.splash_event(sp))
	# M9c: the bursts still shown, the strikes on their way, the zones (clouds, a blessing) and the players warded there now (the
	# taunts, stuns and slows are marks in the keyframe above).
	flying.append_array(a.skill_snapshot_events())
	flying.append_array(a.ward_events(players_on(map), s.tick))
	for under: int in DayMark.MAPS if map == Config.MAP_SURFACE else [] as Array[int]:
		var below: Arena = arenas.get(under, null)
		if below != null and below.mark != null and below.mark.gone():
			flying.append(_note_event(NetProtocol.Note.DAY_MARK_FELL, Walls.NO_CELL, DayMark.day_byte(below.mark.spot.day), under))
	if map == Config.MAP_SURFACE and world_progress() != null and world_progress().tale(FirstField.KEY) > 0:
		flying.append(_note_event(NetProtocol.Note.FIRST_FIELD, Vector2i.ZERO, world_progress().tale(FirstField.KEY), map))
	if a.herd != null and a.herd.deer.crosses():
		var at: Vector2 = a.herd.deer.at
		flying.append(_note_event(NetProtocol.Note.DEER_PASS, Aim.feet_cell(at), Procession.compass(at - a.herd.data.altar_center_px()), map))
	if a.boss != null:
		flying.append_array(a.boss.snapshot_events())  # M12c: the attack under way, the fire, every pillar
	if not flying.is_empty():
		s.send_shots(peer, NetProtocol.encode_shots(map, flying))
		shot_messages_sent += 1


## Each map's shot events of this tick to the members on it. M9c: with this tick's new bursts, strikes and zones first put in
## (Arena.announce_skill_events: after the step, so their ages are this tick's).
func _send_shot_events() -> void:
	for map: int in arenas:
		var a: Arena = arenas[map]
		a.announce_skill_events()
		if a.shot_events.is_empty():
			continue
		for e: NetProtocol.ShotEvent in a.shot_events:
			if NetProtocol.is_foe_event(e.kind):  # 2-4a results
				var n: int = fx_seen.get(e.foe_name(), 0)
				fx_seen[e.foe_name()] = n + 1
		var payload: PackedByteArray = NetProtocol.encode_shots(map, a.shot_events)
		for peer: int in peers_on(map):
			s.send_shots(peer, payload)
			shot_messages_sent += 1
		a.shot_events.clear()


## Each client in a fight a vow may be on (a called boss's, the opened tomb's) hears what he has done in it so far, he alone: as it begins, with every blow
## he takes or slips past, and as the time one of its vows leaves is over (no time but the host's breaks one). Whether he holds a vow only his own machine knows.
func _send_fights() -> void:
	for map: int in arenas:
		var on: Dictionary[int, FightRecord] = _fights_on(arenas[map])
		if on.is_empty():
			continue
		for peer: int in peers_on(map):
			var m: NetMember = s.members[roster.slot_of(peer)]
			var id: int = m.player.get_instance_id()
			for boss: int in on:
				var r: FightRecord = on[boss]
				if boss == FightRecord.TOMB and not r.has_here(id):
					continue
				var over: int = Vow.times_over(VOW_BOSS[boss], r.ticks, m.class_id)
				var now: Vector3i = Vector3i(r.of(id, FightRecord.Did.BLOWS), r.of(id, FightRecord.Did.NEAR), over)
				var was: Array = m.fights_told.get(boss, [])
				if not was.is_empty() and was[0] == r and was[1] == now:
					continue
				m.fights_told[boss] = [r, now]
				s.send_shots(peer, NetProtocol.encode_shots(map, [r.event(id, m.slot, boss, true)] as Array[NetProtocol.ShotEvent]))
				shot_messages_sent += 1


## The fights that go on in `a` and a vow may be on, by boss as a FIGHT event names it.
static func _fights_on(a: Arena) -> Dictionary[int, FightRecord]:
	var on: Dictionary[int, FightRecord] = {}
	if a.boss != null and a.boss.called and a.boss.record != null and a.boss.sim.awake():
		on[a.boss.number()] = a.boss.record
	if a.tomb != null and a.tomb.record != null and a.tomb.is_open(a):
		on[FightRecord.TOMB] = a.tomb.record
	return on


## Something fighting on a map with players (the traffic's "fight" bucket).
func fighting() -> bool:
	for map: int in arenas:
		if arenas[map].fighting() and not players_on(map).is_empty():
			return true
	return false


## Every map's enemies quiet (their last batch followed by a keyframe) and no shot in the air: a test
## session may finish (its clients then hold the host's last enemy state).
func combat_quiet() -> bool:
	for map: int in arenas:
		var a: Arena = arenas[map]
		if enemy_casts[map].dirty or not a.casts.list.is_empty() or not a.shots.is_empty() or not a.flasks.is_empty() or not a.splashes.is_empty() or a.foe_things():
			return false
		if a.boss != null and (not a.boss.bolts.is_empty() or not a.boss.circles.is_empty() or a.boss.falling_any()):
			return false  # M12c
	return true


## md5 of map `map`'s enemy batch body now (NetCombat.latest_hash on a client that got the last one).
func combat_hash(map: int) -> String:
	var a: Arena = arenas.get(map, null)
	if a == null:
		return ""
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(enemy_payload(map).slice(4))
	return ctx.finish().hex_encode()


## Map `map`'s enemy batch now (M12c: with its boss block on the boss's map).
func enemy_payload(map: int) -> PackedByteArray:
	var a: Arena = arenas[map]
	return NetProtocol.encode_enemies(s.tick, map, a.shrine_hp_now(), a.enemy_states(s.tick), NetProtocol.boss_of(a.boss, s.tick))


## M12c: arena `a`'s boss started an attack this tick (its batch goes at once, like a heretic's: Config.NET_ENEMY_SEND_ON_ATTACK).
static func _boss_attacked(a: Arena) -> bool:
	return a.boss != null and a.boss.sim != null and a.boss.sim.state == BossSim.State.ATTACK and a.boss.sim.state_ticks == 0


## The live heretics on the local player's map (the host's bot aims at them).
func foe_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var a: Arena = arenas.get(s.local_map(), null)
	if a != null:
		for h: HereticSim in a.heretics:
			if h.alive():
				out.append(h.pos)
	return out


func combat_result() -> Dictionary:
	var maps: Dictionary = {}
	for map: int in arenas:
		var a: Arena = arenas[map]
		maps[str(map)] = {"hash": combat_hash(map), "heretics": a.heretics.size(), "alive": a.alive_heretics(),
			"shrine_hp": a.shrine_hp_now(), "stats": a.stats, "shots": a.shots.size(),
			"enemy_batches": enemy_casts[map].batches, "enemy_keyframes": enemy_casts[map].keyframes,
			"boss": a.boss.stats if a.boss != null else {},
			"pools": a.pools.size(), "roots_dug": a.stat("roots_dug"), "pools_cleansed": a.stat("pools_cleansed")}  # 2-4b
	return {"maps": maps, "deaths": deaths, "enemy_batches_sent": enemy_batches_sent,
		"enemy_keyframes_sent": enemy_keyframes_sent, "enemy_urgent_sends": enemy_urgent_sends,
		"shot_messages_sent": shot_messages_sent}


# --- day and night, the corruption's spread (2-4a) -----------------------------------------------------------

## The spread on the host's surface (offline Main.setup_spread's steps, WorldRules): what the surface still lacks goes straight into the world,
## unlogged, before anyone can join (a joiner gets it with its snapshot), after NetSession.start took generator_hash (a joiner compares that
## with its own generation). --test-no-spread: nothing is placed or stepped, and the file opened keeps its spread (live_world).
func _setup_spread() -> void:
	var w: GameWorld = s.world_of(Config.MAP_SURFACE)
	if w == null or w.data == null or s.options.test_no_spread:
		return
	for line: String in WorldRules.place_spread(w, w.data.world_seed, s.loaded, s.world_of(Config.MAP_DUNGEON3) != null):
		print(line)
	var dw: GameWorld = s.world_of(Config.MAP_DUNGEON)
	spread = WorldRules.make_spread(w.data, dw.data if dw != null else null, s.options.spread_fast)


## One tick of the surface's clock, whatever map anyone is on (none while --time pins it); a new phase is logged and goes to every client
## (_send_world). Past its end the night's procession is let go and a day begins, as alone (Main.step_day, WorldProgress.pass_time): its
## morning is put down on the surface (Morning) as edits like any other, whatever map anyone is on. At dusk the next procession is called, and
## who puts out the lamps of the road.
func _step_day() -> void:
	var was: int = day.phase()
	var before: int = day.ticks
	day.step()
	var sa: Arena = arenas.get(Config.MAP_SURFACE, null)
	var walk: Procession = sa.procession if sa != null else null
	if walk != null and WorldProgress.day_began(before, day.ticks):
		walk.night_over()
	var progress: WorldProgress = world_progress()
	if progress != null:
		progress.people = s.members.size()
		var stood: Array[StringName] = VillageTales.standing(progress)  # the day's end takes away who was served on it
		if progress.pass_time(before, day.ticks):
			_changed = true
			_honed.clear()
			s.log_event("day", "day=%d tier=%d" % [progress.day, progress.day_tier])
			if not s.bots.finishing:
				_break_day(stood)
	if day.phase() != was:
		s.log_event("time", "%s tick=%d" % [day.describe(), s.tick])
		if walk != null and progress != null and day.phase() == DayClock.Phase.DUSK:
			var from: Vector2 = walk.call_up(sa.spread, sa.data.world_seed, progress.day)
			if from != Vector2.ZERO:
				tell(NetProtocol.Note.PROCESSION_COMES, Walls.NO_CELL, Procession.compass(from), Config.MAP_SURFACE, true)
		if sa != null and sa.snuffer != null and progress != null and day.phase() == DayClock.Phase.DUSK:
			sa.snuffer.call_up(sa.data.world_seed, progress.day)
	if progress != null:
		_mark_the_day(progress)
	if walk != null:
		for e: StringName in walk.take_events():
			tell(Procession.NOTES[e], walk.told_at(e), Procession.compass(walk.place - sa.data.altar_center_px()), Config.MAP_SURFACE, true)
	var w: GameWorld = s.world_of(Config.MAP_SURFACE)
	if w != null and w.data != null and not s.bots.finishing:
		star.follow(w.data, StarShower.other_day(w.data.world_seed, s.sky_day()), day.ticks)
		shower.follow(w.data, s.sky_day(), day.ticks)
		for e: EditLog.WorldEdit in star.landing(w.data, day.ticks) + shower.landing(w.data, day.ticks):
			apply_world_edit(e, Config.MAP_SURFACE)
		for e: EditLog.WorldEdit in NoonFlock.grows(w.data, before, day.ticks, bodies_on(Config.MAP_SURFACE), spread != null and not spread.entrance_open()):
			apply_world_edit(e, Config.MAP_SURFACE)
		s.lamps.step(w.data, s.sky_day(), day.ticks)
		if sa != null and sa.snuffer != null and day.ticks >= Config.DAY_TICKS and s.tick % Main.ROAD_LOOK_TICKS == 0:
			lamp_night.look(sa.snuffer.him, PilgrimRoad.relit(w.data).size())
			var fell: Vector2 = lamp_night.fell()
			for m: NetMember in s.members.values():
				if fell.is_finite() and m.map_id == Config.MAP_SURFACE and m.player != null and m.player.sim_position.distance_to(fell) <= FirstDeed.NEAR_PX:
					lamp_night.by |= 1 << m.slot
		s.pilgrim.follow(w.data, s.sky_day(), day.ticks)
		for e: EditLog.WorldEdit in s.pilgrim.gift(w.data, day.ticks):
			apply_world_edit(e, Config.MAP_SURFACE)
			s.log_event("pilgrim", "day=%d item=%s n=%d road=%x" % [s.sky_day(), e.drop.item, e.drop.count, w.data.progress.road])
		for e: EditLog.WorldEdit in EveningPot.gift(w.data, day.ticks):
			apply_world_edit(e, Config.MAP_SURFACE)
			s.log_event("pot", "day=%d item=%s" % [w.data.progress.day, e.drop.item])
		EveningPot.feed(w.data, day.ticks, players_on(Config.MAP_SURFACE))


## What fell from the sky on tile `c` of map `map` and lies there still (null: nothing did; as Main._star_on alone).
func _star_on(data: WorldData, map: int, c: Vector2i) -> FallingStar:
	if map != Config.MAP_SURFACE:
		return null
	return star if star.lies(data, day.ticks) == c else shower.on(data, c, day.ticks)


## The elite of the day for the arena of the dungeon it stands in (DayMark, as Main._mark_the_day alone), and everybody told as it falls; and the day of who
## carries the load in the first (Hauler).
func _mark_the_day(progress: WorldProgress) -> void:
	var a: Arena = arenas.get(Config.MAP_DUNGEON, null)
	if a != null and a.hauler != null:
		a.hauler.give(progress)
		a.first_visit.give(progress)
	var second: Arena = arenas.get(Config.MAP_DUNGEON2, null)
	if second != null and second.roamers != null:
		second.roamers.first = progress
	var w: GameWorld = s.world_of(Config.MAP_SURFACE)
	if w == null or w.data == null:
		return
	for map: int in DayMark.MAPS:
		var below: Arena = arenas.get(map, null)
		if below == null or below.mark == null:
			continue
		var fell: Vector2i = below.mark.take_fallen()
		if fell != Walls.NO_CELL:
			tell(NetProtocol.Note.DAY_MARK_FELL, fell, DayMark.day_byte(below.mark.foe_day), map, true)
		if below.mark.spot == null and s.tick % Main.DAY_MARK_LOOK_TICKS == 0 or below.mark.spot != null and below.mark.spot.day != progress.day:
			var today: DayMark.Spot = DayMark.asked(w.data, progress)
			below.mark.give(below, today if today != null and today.map == map else null, progress)


## The morning of the day that just began (`stood`: whose things stood before it), and Main hears of it. One log line for all its edits.
func _break_day(stood: Array[StringName]) -> void:
	var w: GameWorld = s.world_of(Config.MAP_SURFACE)
	if w == null or w.data == null:
		return
	var bodies: Array[Vector2] = []
	for p: Player in players_on(Config.MAP_SURFACE):
		bodies.append(p.sim_position)
	var farm: Farm = farm_of(Config.MAP_SURFACE)
	var night: LampNight.End = lamp_night.ends(w.data)
	if night != LampNight.End.NONE:
		tell(NetProtocol.Note.LAMPS_NIGHT, Vector2i(lamp_night.by, 0), night, Config.MAP_SURFACE, true)
	lamp_night.by = 0
	var before: int = s.log_for(Config.MAP_SURFACE).size()
	var m: Morning = Morning.break_on(w.data, stood, bodies, func(e: EditLog.WorldEdit) -> void:
		apply_world_edit(e, Config.MAP_SURFACE, true)
		if e.kind == EditLog.Kind.CELL:
			farm.sync_cell(e.cell), spread != null and not spread.entrance_open())
	var last: int = s.log_for(Config.MAP_SURFACE).size()
	s.log_event("morning", "edits=%d index=%d world=%s" % [last - before, last - 1, s.edit_hash_text(w.data)])
	s.day_broke.emit(m)


## One tick of the spread on the game clock, whatever map anyone is on: the tiles it takes go out as the surface's edits (quiet: one line for
## the tick), the surface's arena takes them in place, they shimmer on the host's screen and Main hears of them (the note near the light).
## A test session that is finishing (its result written, its clients leaving) creeps no more.
func _step_spread() -> void:
	if spread == null or s.bots.finishing:
		return
	var edits: Array[EditLog.WorldEdit] = spread.step()
	if edits.is_empty():
		return
	for e: EditLog.WorldEdit in edits:
		apply_world_edit(e, Config.MAP_SURFACE, true)
	var sa: Arena = arenas.get(Config.MAP_SURFACE, null)
	if sa != null:
		sa.spread_added(spread.newest)
	var w: GameWorld = s.world_of(Config.MAP_SURFACE)
	if w.purify_view != null:
		w.purify_view.creep(spread.newest)
	var at: PackedStringArray = []
	for c: Vector2i in spread.newest:
		at.append("%d,%d" % [c.x, c.y])
	s.log_event("spread", "crept n=%d at=%s index=%d corrupted=%d world=%s" % [spread.newest.size(), "/".join(at),
		s.log_for(Config.MAP_SURFACE).size() - 1, Purify.corrupted_count(w.data), s.edit_hash_text(w.data)])  # perf [14]: the hash with --net-out only
	s.spread_crept.emit(spread.newest)


## R92: the oak village gains what the altar's tier brings and nobody stands in the way of (offline Main.raise_village's rule and times). `logged`: as
## the surface's edits to its players, one log line for all; else straight into the world (the start: nobody has joined yet).
func raise_village(logged: bool) -> void:
	var w: GameWorld = s.world_of(Config.MAP_SURFACE)
	if w == null or w.data == null or not Village.waiting(w.data, WorldProgress.tier_of(w.data)):
		return
	var bodies: Array[Vector2] = heretic_feet(Config.MAP_SURFACE)
	bodies.append_array(creature_feet(Config.MAP_SURFACE))
	var put: Callable = apply_world_edit.bind(Config.MAP_SURFACE, true) if logged else w.apply_edit
	var line: String = WorldRules.raise_village(w, bodies, bodies_on(Config.MAP_SURFACE), clients_feet_on(Config.MAP_SURFACE), put)
	if not logged:
		w.village.settle()
	if not line.is_empty():
		s.log_event("village", "%s index=%d world=%s" % [line, s.log_for(Config.MAP_SURFACE).size(), s.edit_hash_text(w.data)])


# --- farming, purification, the altar (M5c) ----------------------------------------------------------------

## The farm of map `map` (made when missing, or when the map got other data); null for a map this session has none of.
func farm_of(map: int) -> Farm:
	var w: GameWorld = s.world_of(map)
	if w == null or w.data == null:
		return null
	var f: Farm = farms.get(map, null)
	if f == null or f.data != w.data:
		f = Farm.new(w.data)
		f.stage_ticks_base = s.options.test_crop_ticks if s.options != null else 0
		farms[map] = f
	return f


## A farm for every map this host has, and the test fields (--test-field) on the surface before anyone joins (straight
## into the world: a joiner gets them with its snapshot).
func _setup_farms() -> void:
	for map: int in s.worlds:
		farm_of(map)
		if s.loaded != null and farms.has(map):
			var farm_rec: WorldSave.FarmRecord = s.loaded.farms.get(map, null)
			WorldSave.apply_farm(farms[map], farm_rec)  # M13b: the saved fields' timers
	if s.options != null and not s.options.test_fields.is_empty():
		var f: Farm = farm_of(Config.MAP_SURFACE)
		if f != null:
			Main.put_test_fields(s.world, f, s.options.test_fields)


## One farm tick on every map (Config.FARM_RUNS_WITHOUT_PLAYERS; false: only where a player is), in map order; each edit
## goes out to that map's players like any other (a stage, withering or reviving, drying).
func _step_farms() -> void:
	var maps: Array[int] = []
	maps.assign(farms.keys())
	maps.sort()
	var rains: bool = not maps.is_empty() and s.weather().waters()
	for map: int in maps:
		if not Config.FARM_RUNS_WITHOUT_PLAYERS and players_on(map).is_empty():
			continue
		var f: Farm = farm_of(map)
		if f == null:
			continue
		f.rain = rains and map == Config.MAP_SURFACE
		for e: EditLog.WorldEdit in f.step():
			var was: Farming.Field = Farming.field_at(f.data, e.cell)
			apply_world_edit(e, map)
			var now: Farming.Field = Farming.Field.of(e.value)
			if was != null and now != null and now.kind != Farming.KIND_NONE \
					and (now.stage != was.stage or now.withered != was.withered):
				s.log_event("field", "map=%d at=%d,%d %s" % [map, e.cell.x, e.cell.y, now.describe()])


## The farmer's three seeds (FirstField), as Main._step_first_field alone; everyone is told as it goes on.
func _step_first_field() -> void:
	var p: WorldProgress = world_progress()
	var farm: Farm = farm_of(Config.MAP_SURFACE) if p != null and s.tick % Main.ERRAND_LOOK_TICKS == 0 else null
	if farm == null:
		return
	if _field_told < 0:
		_field_told = p.tale(FirstField.KEY)  # as the world was opened: who comes hears of it as he comes
	var bags: Dictionary[String, Inventory] = {}
	for m: NetMember in s.members.values():
		if m.player != null:
			bags[m.class_id] = m.player.inventory
	first_field.look(farm.data, farm, func(e: EditLog.WorldEdit) -> void: apply_world_edit(e, Config.MAP_SURFACE), bags, day.phase() == DayClock.Phase.DAY)
	var n: int = p.tale(FirstField.KEY)
	if n == _field_told:
		return
	_field_told = n
	var over: bool = FirstField.at(p) == FirstField.At.OVER and first_field.cut and FirstField.plots(farm.data).z == 0
	tell(NetProtocol.Note.FIRST_FIELD, Vector2i(first_field.by if over else 0, 0), n, Config.MAP_SURFACE, true)


## A seed's USE: request rate (like a torch), then Farm.plant on the member's map (● R37: the poison herb's seeds the
## herbalist only; tilled soil in reach, nothing planted there, where it would grow). The owner gets its inventory.
func _plant(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var f: Farm = farm_of(m.map_id)
	if f == null:
		_refuse_op(m, frame, Farming.WHY_NO_GROUND)
		return
	var r: Farm.Result = f.plant(p.sim_position, m.class_id, p.inventory, frame.slot, frame.cell)
	if not r.ok():
		_refuse_op(m, frame, r.why)
		return
	for e: EditLog.WorldEdit in r.edits:
		apply_world_edit(e, m.map_id)
	m.count_done("plant")
	first_field.worked(p.data, m.slot, frame.cell, false)
	m.inventory_dirty = true
	_changed = true
	s.log_event("farm", "slot=%d map=%d what=plant at=%d,%d class=%s item=%s field=%s" % [m.slot, m.map_id, frame.cell.x,
		frame.cell.y, m.class_id, r.item, _field_name(p.data, frame.cell)])


## The hoe's / the watering can's landing frame, or the sickle's on a crop, for member `m` on its map's farm, from the
## host's state of it now (its feet, its class, its inventory). A swing that does nothing is counted by reason
## (NetMember.swings_missed, like mining).
func _farm_impact(m: NetMember, item: StringName) -> void:
	var p: Player = m.player
	var f: Farm = farm_of(m.map_id)
	if f == null:
		return
	var what: String = "harvest"
	var r: Farm.Result = null
	if item == Farming.HOE:
		what = "till"
		r = f.till(p.sim_position, p.action_cell)
	elif item == Farming.WATERING_CAN:
		what = "water"
	if r == null:
		r = f.tend(what, p, p.sim_position, p.action_cell)
	if not r.ok():
		var n: int = m.swings_missed.get(r.why, 0)
		m.swings_missed[r.why] = n + 1
		s.log_event("farm_refused", "slot=%d map=%d what=%s at=%d,%d class=%s: %s" % [m.slot, m.map_id, what, p.action_cell.x,
			p.action_cell.y, m.class_id, r.why])
		return
	_farmed(m, r, what, p.action_cell)
	for c: Vector2i in Farming.beside(p, p.action_cell) if what != "till" else [] as Array[Vector2i]:
		var too: Farm.Result = f.tend(what, p, Farm.next_to(c), c)
		if too.ok():
			_farmed(m, too, what, c)


## What member `m` did (`what`) to tile `c` of its map's farm came to `r`.
func _farmed(m: NetMember, r: Farm.Result, what: String, c: Vector2i) -> void:
	for e: EditLog.WorldEdit in r.edits:
		apply_world_edit(e, m.map_id)
	m.count_done(what)
	if what == "harvest":
		first_field.worked(m.player.data, m.slot, c, true)
	_changed = true
	var extra: String = ""
	if what == "harvest":
		m.inventory_dirty = true
		extra = " item=%s count=%d grade=%s seeds=%d dropped=%d lost=%d" % [r.item, r.count, ItemDB.GRADE_NAMES[r.grade],
			r.seeds, r.dropped, r.lost]
	s.log_event("farm", "slot=%d map=%d what=%s at=%d,%d class=%s%s field=%s" % [m.slot, m.map_id, what, c.x,
		c.y, m.class_id, extra, _field_name(m.player.data, c)])


## A tile's field for the logs ("soil", "none", or the crop: "healing,stage=2,wet").
static func _field_name(data: WorldData, c: Vector2i) -> String:
	var f: Farming.Field = Farming.field_at(data, c)
	if f != null:
		return f.describe().replace(" ", ",")
	return "soil" if Farming.is_tilled(data, c) else "none"


## Holy water's USE: in reach with something corrupted around the target (Purify.holy_water_refusal), not busy; it plays
## Config.HOLY_WATER_ANIM and works on its effect frame (_pour).
func _pour_start(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	var why: String = Purify.holy_water_refusal(p.data, p.sim_position, frame.cell)
	if why.is_empty() and busy(p):
		why = WHY_BUSY
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	frame.anim = Config.HOLY_WATER_ANIM
	frame.item = Purify.HOLY_WATER


## Holy water's effect frame (Purify.pour, offline Main's rule: checked again, one used, the area purified).
func _pour(m: NetMember) -> void:
	var p: Player = m.player
	var r: Purify.Result = Purify.pour(p.data, p.sim_position, p.inventory, p.action_slot, p.action_cell)
	if r.ok():
		p.bottles_used += 1
		m.inventory_dirty = true
	else:
		_say_late(m, r.why)
	_purified(m, r, "holy_water", p.action_cell)


## R89: a dust's USE (Dust.refusal, not busy), like holy water's; and its effect frame: the ground it changes goes out as edits.
func _dust_start(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	var item: StringName = p.inventory.stack_at(frame.slot).id
	var why: String = Dust.refusal(p.data, p.sim_position, item, frame.cell)
	if why.is_empty() and busy(p):
		why = WHY_BUSY
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	frame.anim = Config.HOLY_WATER_ANIM
	frame.item = item


func _dust(m: NetMember) -> void:
	var p: Player = m.player
	var r: Dust.Result = dust_of(m.map_id, p.data).use(p.sim_position, p.inventory, p.action_slot, p.action_item, p.action_cell)
	if not r.ok():
		var n: int = m.swings_missed.get(r.why, 0)
		m.swings_missed[r.why] = n + 1
		_say_late(m, r.why)
		return
	m.inventory_dirty = true
	for e: EditLog.WorldEdit in r.edits:
		apply_world_edit(e, m.map_id)
	m.count_done("dust")
	_changed = true
	var a: Arena = arenas.get(m.map_id, null)
	var out: int = a.douse_on(r.douses, p.get_instance_id()) if a != null else 0
	s.log_event("dust", "slot=%d map=%d item=%s at=%d,%d tiles=%d%s" % [m.slot, m.map_id, p.action_item, p.action_cell.x, p.action_cell.y, r.cells.size(),
		" fires=%d" % out if out > 0 else ""])


## R89: the changed ground by map, as offline Main's.
var dusts: Dictionary[int, Dust] = {}


func dust_of(map: int, data: WorldData) -> Dust:
	if not dusts.has(map) or dusts[map].data != data:
		dusts[map] = Dust.new(data)
	return dusts[map]


## One tick of the changed ground of every map (after the forests, as offline Main).
func _step_dusts() -> void:
	for map: int in forests:
		var w: GameWorld = s.world_of(map)
		if w == null or w.data == null:
			continue
		for e: EditLog.WorldEdit in dust_of(map, w.data).step(bodies_but.bind(map, null), others_on.bind(map, null),
				clients_feet_on.bind(map)):
			apply_world_edit(e, map)


## CHANNEL (F with nothing to pick up): Purify.channel_refusal on the host's state (● the paladin; corruption on or next
## to the feet tile), not busy, not channelling already. The frame then starts it when the player stands free
## (PlayerSim.step).
func _channel(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	var why: String = Purify.channel_refusal(p.data, m.class_id, p.sim_position)
	if why.is_empty() and (busy(p) or p.channel_tick > 0):
		why = WHY_BUSY
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	frame.channel = true


## What member `m`'s frame did to its channel: started (counted), ran its time (purify around its tile). A break is
## counted by _on_member_channel_broken (M5-fix: Player.channel_broken, so a heretic's hit between frames counts too).
func _channel_events(m: NetMember, events: int) -> void:
	var p: Player = m.player
	if events & PlayerSim.CHANNEL_STARTED:
		m.count_done("channel")
		s.log_event("channel", "slot=%d map=%d start at=%d,%d" % [m.slot, m.map_id, p.channel_cell.x, p.channel_cell.y])
	if events & PlayerSim.CHANNEL_DONE:
		_purified(m, Purify.channel_done(p.data, p.channel_cell), "channel", p.channel_cell)


## M5-fix: member `m`'s channel broke (Player.channel_broken: in its frame by moving, a dash, a use or a poison tick's
## down, or outside it by a heretic's hit in the arena's step): counted and logged, whatever broke it.
func _on_member_channel_broken(why: String, m: NetMember) -> void:
	m.count_combat("channel_broken")
	s.log_event("channel", "slot=%d map=%d broken: %s" % [m.slot, m.map_id, why])


## A pour or a finished channel of member `m` on its map: the edits out, the purified tiles flash on the host's screen,
## the map's arena follows (Arena.after_purify, as offline: 2-4b the pools on the tiles cleansed, its spawn tiles). Refused: counted, logged.
func _purified(m: NetMember, r: Purify.Result, what: String, cell: Vector2i) -> void:
	if not r.ok():
		var n: int = m.swings_missed.get(r.why, 0)
		m.swings_missed[r.why] = n + 1
		s.log_event("purify_refused", "slot=%d map=%d what=%s at=%d,%d: %s" % [m.slot, m.map_id, what, cell.x, cell.y, r.why])
		return
	for e: EditLog.WorldEdit in r.edits:
		apply_world_edit(e, m.map_id)
	var w: GameWorld = s.world_of(m.map_id)
	if w != null and w.purify_view != null:
		w.purify_view.flash(r.cells)
	purified += r.cells.size()
	Collection.deed(m.player, &"purify", r.cells.size())
	Collection.deed(m.player, &"cleanse")
	var spawn_tiles: int = -1
	var pools: int = 0
	var a: Arena = arenas.get(m.map_id, null)
	if a != null:
		var after: Vector2i = a.after_purify(r.area, m.player.get_instance_id())
		pools = after.x
		spawn_tiles = after.y
	m.count_done("purify_" + what)
	_changed = true
	s.log_event("purify", "slot=%d map=%d what=%s at=%d,%d tiles=%d corrupted_left=%d spawn_tiles=%d%s" % [m.slot, m.map_id,
		what, cell.x, cell.y, r.cells.size(), Purify.corrupted_count(m.player.data), spawn_tiles, " pools=%d" % pools if pools > 0 else ""])


## What a carrier may not do (its click is the altar's, M5b): use, throw, channel, travel, lift. M7c: take a piece down
## (offline Main.demolish refuses it too). M8b: BUY and SELL only when PROVISIONAL Config.SHOP_WHILE_CARRYING is off (by default
## a carrier trades, as offline).
static func _blocked_while_carrying(op: int) -> bool:
	return op == NetProtocol.Op.USE or op == NetProtocol.Op.THROW or op == NetProtocol.Op.CHANNEL or op == NetProtocol.Op.SKILL \
		or op == NetProtocol.Op.TRAVEL or op == NetProtocol.Op.ALTAR_LIFT or op == NetProtocol.Op.DEMOLISH \
		or op == NetProtocol.Op.CAPTURE \
		or (not Config.SHOP_WHILE_CARRYING and (op == NetProtocol.Op.BUY or op == NetProtocol.Op.SELL))


## Where member slot `slot` appears: its spawn slot around the altar (GameWorld.spawn_point); while the altar is carried,
## around the place it was picked up (or around its carrier: PROVISIONAL Config.ALTAR_CARRIED_JOIN_AT_HOME, README "M5c 들고
## 있는 동안 참가"). M5-fix: while it is carried those spots are no spawn slots of a standing altar, so a slot something
## now blocks (the carrier's own surroundings) is skipped for the next standable one in slot order, and with none
## standable the map's arrival point (south of the entrance). The home slots are kept clear while it is carried
## (carried_reserved_feet), so this is the rare case.
func spawn_feet(slot: int) -> Vector2:
	if s.world.data.altar_rect.has_area() or not altar_home.has_area():
		return s.world.spawn_point(slot)
	var around: Rect2i = altar_home
	if not Config.ALTAR_CARRIED_JOIN_AT_HOME:
		for m: NetMember in s.members.values():
			if m.player != null and m.player.carrying_altar:
				around = Rect2i(Aim.feet_cell(m.player.sim_position) - Config.ALTAR_FOOTPRINT / 2, Config.ALTAR_FOOTPRINT)
	var feet: Array[Vector2] = AltarMove.slot_feet(around, s.world.data)
	for i: int in feet.size():
		var at: Vector2 = feet[(slot + i) % feet.size()]
		if Movement.can_stand(s.world.data, at):
			return at
	return s.world.arrival_point()


## M5-fix: while the altar is carried with Config.ALTAR_CARRIED_JOIN_AT_HOME, the spawn slots around where it was picked
## up are where joiners appear (spawn_feet), so a blocking placeable may not cover them (WorldItems.place's
## "where players appear", as for a standing altar's slots, M6-fix); none otherwise.
func carried_reserved_feet() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if not s.world.data.altar_rect.has_area() and altar_home.has_area() and Config.ALTAR_CARRIED_JOIN_AT_HOME:
		out = AltarMove.slot_feet(altar_home, s.world.data)
	return out


## ALTAR_LIFT: request rate, F held Config.ALTAR_PICKUP_HOLD_TICKS frames as the host counted them (NetMember.altar_hold),
## no action or channel playing, then AltarMove.pickup_refusal (the surface, in reach, an altar tile, the class). The
## footprint leaves the world (edits) and the member carries it.
func _altar_lift(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	if m.altar_hold < Config.ALTAR_PICKUP_HOLD_TICKS:
		_refuse_op(m, frame, AltarMove.WHY_HOLD)
		return
	if prayer != null and m.map_id == Config.MAP_SURFACE and prayer.blocks_lift():
		_refuse_op(m, frame, prayer.lift_refusal())  # M10b: offline Main.step_altar_hold's rule (README "M10a F")
		return
	if p.action_anim >= 0 or p.channel_tick > 0:
		_refuse_op(m, frame, WHY_BUSY)
		return
	var why: String = AltarMove.pickup_refusal(p.data, m.class_id, p.sim_position, frame.cell)
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	var from: Rect2i = p.data.altar_rect
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(p.data):
		apply_world_edit(e, m.map_id)
	p.set_carrying_altar(true)
	altar_home = from
	m.altar_hold = 0
	altar_lifts += 1
	m.count_done("altar_lift")
	_changed = true
	_altar_followers(m.map_id)
	s.log_event("altar", "slot=%d map=%d picked_up from=%d,%d" % [m.slot, m.map_id, from.position.x, from.position.y])
	var waits: Vector2i = Merchant.tile_of(p.data)
	if waits != Walls.NO_CELL:
		s.log_event("merchant", "waits at=%d,%d: the altar is carried" % [waits.x, waits.y])  # M8b (PROVISIONAL "M8a 상인이 옮김")


## ALTAR_PLACE (the carrier's click): carrying, request rate, the target tile in reach, then AltarMove.place_refusal with
## the host's bodies and live heretics on that map.
func _altar_place(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not p.carrying_altar:
		_refuse_op(m, frame, AltarMove.WHY_NOT_CARRYING)
		return
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	if not WorldItems.in_reach(p.sim_position, frame.cell):
		_refuse_op(m, frame, WorldItems.WHY_REACH)
		return
	var rect: Rect2i = AltarMove.place_rect(p.sim_position, frame.cell)
	var bodies: Array[Vector2] = bodies_on(m.map_id)
	bodies.append_array(creature_feet(m.map_id))  # M11 review: a creature under the footprint could never walk out
	var why: String = AltarMove.place_refusal(p.data, rect, bodies, heretic_feet(m.map_id), p.sim_position)
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	_put_altar(m, rect, "placed")


## The altar comes down on footprint `rect` from carrier `m` (edits; the light, the safe zone, the spawn slots follow the
## world), and `m` carries nothing.
func _put_altar(m: NetMember, rect: Rect2i, what: String) -> void:
	for e: EditLog.WorldEdit in AltarMove.place_edits(rect):
		apply_world_edit(e, m.map_id)
	m.player.set_carrying_altar(false)
	altar_puts += 1
	m.count_done("altar_" + what)
	_changed = true
	_altar_followers(m.map_id)
	var data: WorldData = s.world_of(m.map_id).data
	s.log_event("altar", "slot=%d map=%d %s at=%d,%d light=%d,%d" % [m.slot, m.map_id, what, rect.position.x, rect.position.y,
		roundi(data.altar_center_px().x), roundi(data.altar_center_px().y)])
	settle_merchant(true)  # M8b: the merchant goes beside the altar's new place (the same rule as offline)


## Carrier `m` went down (or leaves: `leaving`, its own feet no body any more): the altar comes down at the nearest place
## the placing rules allow around its feet (M5b's offline rule; M5-fix: AltarMove.set_down_fallback, then ignoring the
## heretics, then around where it was picked up, never over anything). A carrier leaving with
## Config.ALTAR_SET_DOWN_WHEN_CARRIER_LEAVES off tries where it was picked up first. When nothing allows it, a carrier who
## went down keeps it (tried again once it is up) and one who leaves takes it along (logged; README "알려진 문제 (M5-fix)").
## Returns whether it came down.
func _set_altar_down(m: NetMember, leaving: bool = false) -> bool:
	var p: Player = m.player
	var bodies: Array[Vector2] = []
	for q: Player in players_on(m.map_id):
		if not (leaving and q == p) and not q.vitals.dead():
			bodies.append(q.sim_position)
	bodies.append_array(creature_feet(m.map_id))  # M11 review
	var rect: Rect2i = AltarMove.set_down_fallback(p.data, p.sim_position, altar_home, bodies, heretic_feet(m.map_id),
		leaving and not Config.ALTAR_SET_DOWN_WHEN_CARRIER_LEAVES)
	if not rect.has_area():
		p.altar_set_down_failed = true
		s.log_event("altar", "slot=%d map=%d set_down failed: no place allows it%s" % [m.slot, m.map_id,
			" (it leaves with its carrier)" if leaving else ", still carried"])
		return false
	_put_altar(m, rect, "set_down")
	return true


## Every carrier that is down or dead now sets the altar down (once a tick, after the arenas: a knife or a poison tick).
## M5-fix: one for whom no place was found tries again once it is up (Player.altar_set_down_failed).
func _check_carriers() -> void:
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		if not m.player.carrying_altar:
			continue
		if m.player.vitals.alive():
			m.player.altar_set_down_failed = false
		elif not m.player.altar_set_down_failed:
			_set_altar_down(m)


## The altar moved on map `map`: its arena works out its light and spawn tiles now (it also does at its next step).
func _altar_followers(map: int) -> void:
	var a: Arena = arenas.get(map, null)
	if a != null:
		a.sync_world()


## The feet of the players on map `map` (bodies a footprint may not cover).
func bodies_on(map: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for q: Player in players_on(map):
		if not q.vitals.dead():
			out.append(q.sim_position)
	return out


## M8 review: the feet of the clients' players on map `map` (everyone there but the host's own player: their machines predict
## their walking a round trip ahead, so a blocking tile that appears keeps Config.BLOCK_CLEARANCE_PX from them).
func clients_feet_on(map: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		if m.map_id == map and m != s.local and not m.player.vitals.dead():
			out.append(m.player.sim_position)
	return out


## M11c: the feet of the live creatures on map `map` (M11a: they count as bodies for blocking pieces, placing and closing doors).
func creature_feet(map: int) -> Array[Vector2]:
	var herd: Creatures = herd_on(map)
	return herd.feet() if herd != null else ([] as Array[Vector2])


## The feet of the live heretics on map `map`.
func heretic_feet(map: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var a: Arena = arenas.get(map, null)
	if a != null:
		for h: HereticSim in a.heretics:
			if h.alive():
				out.append(h.pos)
	return out


## M11c results: the herd (alive, killed, captured, refused blows), the batches sent, the captures and why some were refused, the
## world's collection (format-29, review: with its counts and chosen skills, which a client's report is compared with), the rare zone.
func hunt_result() -> Dictionary:
	var herd: Creatures = herd_on(Config.MAP_SURFACE)
	var col: Collection = collection()
	return {"alive": herd.alive_count() if herd != null else 0, "stats": herd.stats if herd != null else {}, "kills": hunt_kills,
		"refused": hunt_refused, "captures": captures, "capture_refusals": capture_refusals, "batches": creature_batches_sent,
		"keyframes": creature_keyframes_sent, "bytes": creature_bytes_sent, "collection_msgs": collection_msgs_sent,
		"collection": col.describe() if col != null else "none",
		"counts": col.describe_counts() if col != null else "none", "chosen": col.describe_chosen() if col != null else "none",
		"zone": s.world.data.rare_zone.describe() if s.world.data.rare_zone != null else "none"}


## M5c results: per map the farm's counters; the tiles purified; the altar's lifts and puts and where it was last picked up.
func fields_result() -> Dictionary:
	var by_map: Dictionary = {}
	for map: int in farms:
		by_map[str(map)] = farms[map].stats
	return {"farms": by_map, "purified": purified, "altar_lifts": altar_lifts, "altar_puts": altar_puts,
		"altar_home": "%d,%d" % [altar_home.position.x, altar_home.position.y] if altar_home.has_area() else "none"}


# --- building, doors, trees, gear, the chest (M7c) ---------------------------------------------------------------------

## The other players' feet on map `map` (player `p` left out): M7c's clearance (Building.clear_of_others).
func others_on(map: int, p: Player) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for q: Player in players_on(map):
		if q != p and not q.vitals.dead():
			out.append(q.sim_position)
	return out


## The bodies a blocking piece may not cover on map `map`, player `p`'s own feet left out (Building checks them apart):
## the other players' and the live heretics'.
func bodies_but(map: int, p: Player) -> Array[Vector2]:
	var out: Array[Vector2] = others_on(map, p)
	out.append_array(heretic_feet(map))
	out.append_array(creature_feet(map))  # M11c: M11a's rule (offline Main._other_bodies)
	return out


## A USE of a build piece: request rate (like a torch), then Building.build on the member's map (the M7b rules: reach, the
## cost in or out of the light, open ground, bodies, the spots where players appear and sealing; M7c: no other player within
## Config.BLOCK_CLEARANCE_PX). The edit goes to the map, the owner gets its inventory.
func _build(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var extra: Array[Vector2] = []  # audit 12-11 #13: as _place (the old `x if c else [] as T` cast the whole expression: off the surface it failed)
	if m.map_id == Config.MAP_SURFACE:
		extra = carried_reserved_feet()
	var o: WorldItems.Outcome = Building.build(p.data, p.sim_position, p.inventory, frame.slot, frame.cell,
		bodies_but(m.map_id, p), extra, others_on(m.map_id, p))
	if not o.ok():
		_refuse_op(m, frame, o.why)
		return
	for e: EditLog.WorldEdit in o.edits:
		apply_world_edit(e, m.map_id)
	builds_done += 1
	m.count_done("build")
	m.inventory_dirty = true
	_changed = true
	s.log_event("build", "slot=%d map=%d piece=%s cost=%d at=%d,%d" % [m.slot, m.map_id, o.item, o.count, frame.cell.x,
		frame.cell.y])


## DEMOLISH (right-click): request rate, not while carrying the altar (offline Main.demolish), then Building.demolish on the
## member's map (anyone's piece, in reach; a dungeon wall is mined, not taken down; M7-fix: the refund that does not fit is
## a drop at the feet, and an open door under a wall comes down only as a closing door would: the host's bodies and the
## other players' clearance). M7-rf review: only the piece the sender saw on top (frame.piece), else `the top piece changed`
## (two clicks on one wall, from two players in one tick or one player's second click before the first came back, never take
## the floor piece under it unseen).
func _demolish(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var o: WorldItems.Outcome = Building.demolish(p.data, p.sim_position, p.inventory, frame.cell, bodies_but(m.map_id, p),
		others_on(m.map_id, p), frame.piece)
	if not o.ok():
		_refuse_op(m, frame, o.why)
		return
	for e: EditLog.WorldEdit in o.edits:
		apply_world_edit(e, m.map_id)
	demolished += 1
	m.count_done("demolish")
	m.inventory_dirty = true
	_changed = true
	s.log_event("demolish", "slot=%d map=%d piece=%s at=%d,%d" % [m.slot, m.map_id, o.item, o.edits[0].cell.x,
		o.edits[0].cell.y])


## DOOR (F on a door or its face): request rate, then Building.toggle_door on the member's map with the host's bodies (the
## other players and the live heretics: nobody in the doorway when it closes) and, M7c, no other player within
## Config.BLOCK_CLEARANCE_PX of the doorway when it closes (README "M7c 예측": a door never closes on a client's prediction).
func _door(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var o: WorldItems.Outcome = Building.toggle_door(p.data, p.sim_position, frame.cell, bodies_but(m.map_id, p),
		others_on(m.map_id, p))
	if not o.ok():
		_refuse_op(m, frame, o.why)
		return
	for e: EditLog.WorldEdit in o.edits:
		apply_world_edit(e, m.map_id)
	doors_toggled += 1
	m.count_done("door")
	_changed = true
	s.log_event("door", "slot=%d map=%d %s at=%d,%d" % [m.slot, m.map_id, o.item, o.edits[0].cell.x, o.edits[0].cell.y])


## ARMOR: request rate, then put the armour in that hotbar slot on (Gear.equip: alive, no action playing, not carrying the
## altar: offline the click only puts it on then) or take it off (ARMOR_OFF, Gear.unequip: a free slot). The owner gets its
## inventory. format-29: the slot is any of the bag (a Shift+click there, Main.wear_slot), taking off names the part (the frame's count:
## Gear.PARTS' place), and ARMOR_HAT shows or hides the hat (the count 0 / 1; in any state: nothing moves).
func _armor(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	if frame.slot == NetProtocol.ARMOR_HAT:
		p.inventory.set_hide_hat(frame.count != 0)
		m.count_done("armor_hat")
		m.inventory_dirty = true
		_changed = true
		s.log_event("armor", "slot=%d hat %s" % [m.slot, "hidden" if p.inventory.hide_hat else "shown"])
		return
	var off: bool = frame.slot == NetProtocol.ARMOR_OFF
	var why: String = ""
	if not off and not p.vitals.alive():
		why = WHY_DOWN
	elif not off and p.carrying_altar:
		why = AltarMove.WHY_CARRYING
	elif not off and p.to_sim().busy_next():  # dashing or staggered it may, as offline: the click was lost without a word
		why = WHY_BUSY
	else:
		why = Gear.unequip(p.inventory, frame.count) if off else Gear.equip(p.inventory, frame.slot, true)
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	m.count_done("armor_off" if off else "armor_on")
	m.inventory_dirty = true
	_changed = true
	s.log_event("armor", "slot=%d %s worn=%s" % [m.slot, "off" if off else "on", Gear.describe_worn(p.inventory)])


## v29: SWAP (a click on a slot of the open bag past the hotbar): request rate, then Main.click_slot's own rule: only one who is up. Offline
## neither an action, the altar in the arms nor a prayer keeps a click from the bag, so none does here. The client does not foresee it: its
## inventory comes back whether anything moved or not (that also tells it that a next click on the slot is a new one: SessionClient.swaps).
func _swap(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	if not m.player.vitals.alive():
		_refuse_op(m, frame, WHY_DOWN)
		return
	var moved: bool = m.player.inventory.swap_with_hand(frame.slot, frame.count)
	m.count_done("swap")
	m.inventory_dirty = true
	_changed = true
	s.log_event("swap", "slot=%d bag=%d hand=%d %s" % [m.slot, frame.slot, frame.count, "done" if moved else "nothing there"])


## CHEST (a click in the open chest panel): request rate, then Storage.transfer on the member's map (a chest with a tile at
## the request's tile, the player within Config.STATION_REACH_TILES of it, store or take what fits). The chest slot edits go
## to the map (a late joiner gets the contents in its snapshot), the owner gets its inventory. Two players moving the same
## stack in one tick: members run in slot order and the edits are applied at once, so the second finds what the first left.
func _chest(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var moved: Storage.Moved = Storage.transfer(p.data, p.sim_position, p.inventory, frame.cell, frame.chest_take, frame.slot, frame.chest_half)
	if not moved.ok():
		_refuse_op(m, frame, moved.why)
		return
	for e: EditLog.WorldEdit in moved.edits:
		apply_world_edit(e, m.map_id)
	chest_moves += 1
	m.count_done("chest_take" if frame.chest_take else "chest_store")
	m.inventory_dirty = true
	_changed = true
	var key: Vector2i = moved.edits[0].cell if not moved.edits.is_empty() else frame.cell
	s.log_event("chest", "slot=%d map=%d %s item=%s count=%d left=%d at=%d,%d" % [m.slot, m.map_id,
		"take" if frame.chest_take else "store", moved.item, moved.count, moved.left, key.x, key.y])


## STOW (the put-down key in the open chest panel): request rate, then Storage.stow_at on the member's map: what lies in the slots its sender
## names, each into the chests about that already hold its like. All of it in one frame, so of two at one chest the second finds what the first
## left, as with CHEST. Nothing that goes: refused, nothing changed (its sender's screen had another chest than this one now is).
func _stow(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var done: Storage.Stowed = Storage.stow_at(p.data, p.sim_position, p.inventory, frame.cell, frame.count)
	if done.items.is_empty():
		_refuse_op(m, frame, done.why if not done.why.is_empty() else Storage.WHY_ALIKE_FULL if done.full else Storage.WHY_NOTHING_ALIKE)
		return
	for e: EditLog.WorldEdit in done.edits:
		apply_world_edit(e, m.map_id, true)
	chest_moves += 1
	m.count_done("stow")
	m.inventory_dirty = true
	_changed = true
	s.log_event("chest", "slot=%d map=%d stow items=%s full=%s edits=%d at=%d,%d" % [m.slot, m.map_id, done.items, done.full, done.edits.size(),
		frame.cell.x, frame.cell.y])


## FILL (the put-down key in the open chest panel with nothing to put away): request rate, then Loadout.fill_at on the member's map: so much of one thing
## that he has as many as he asks for. As with STOW the second of two at one chest finds what the first left.
func _fill(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var id: StringName = ItemDB.id_at(frame.item_index)
	var done: Loadout.Filled = Loadout.fill_at(p.data, p.sim_position, p.inventory, frame.cell, id, frame.count, frame.slot)
	if done.items.is_empty():
		_refuse_op(m, frame, done.why)
		return
	for e: EditLog.WorldEdit in done.edits:
		apply_world_edit(e, m.map_id, true)
	chest_moves += 1
	m.count_done("fill")
	m.inventory_dirty = true
	_changed = true
	s.log_event("chest", "slot=%d map=%d fill item=%s count=%d short=%d edits=%d at=%d,%d" % [m.slot, m.map_id, id, done.items[id], done.short.get(id, 0),
		done.edits.size(), frame.cell.x, frame.cell.y])


## SUIT (the change key in the open chest panel): request rate, the armour click's own refusals (_armor), no foe about that is after somebody, then
## Suit.change_at on the member's map with the class he plays here: which slots is his to say, whether what lies in them can be worn is not.
func _suit(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var why: String = Suit.refusal(p)
	if why.is_empty():
		var done: Suit.Changed = Suit.change_at(p.data, p.sim_position, p.inventory, p.class_id(), frame.cell, frame.slot, frame.count)
		why = done.why
		if done.ok():
			for e: EditLog.WorldEdit in done.edits:
				apply_world_edit(e, m.map_id, true)
			chest_moves += 1
			m.count_done("suit")
			m.inventory_dirty = true
			_changed = true
			s.log_event("chest", "slot=%d map=%d suit off=%s worn=%s edits=%d at=%d,%d" % [m.slot, m.map_id, done.off.values(), Gear.describe_worn(p.inventory),
				done.edits.size(), frame.cell.x, frame.cell.y])
	if not why.is_empty():
		_refuse_op(m, frame, why)


## The forest of map `map` (made when missing, or when the map got other data); null for a map this session has none of.
func forest_of(map: int) -> Forest:
	var w: GameWorld = s.world_of(map)
	if w == null or w.data == null:
		return null
	var f: Forest = forests.get(map, null)
	if f == null or f.data != w.data:
		f = Forest.new(w.data)
		forests[map] = f
	return f


## A forest for every map this host has, and the test pieces (--test-build) on the surface before anyone joins (straight
## into the world past the rules, like --test-field: a joiner gets them with its snapshot).
func _setup_forests() -> void:
	for map: int in s.worlds:
		forest_of(map)
		if s.loaded != null and forests.has(map):
			var forest_rec: WorldSave.ForestRecord = s.loaded.forests.get(map, null)
			WorldSave.apply_forest(forests[map], forest_rec)  # M13b: the saved axe hits and stumps' times
	if s.options != null and not s.options.test_build.is_empty():
		Main.put_test_build(s.world, s.options.test_build)


## One forest tick on every map (the stumps grow back: their edits go to that map's players), in map order (offline
## Main.step_forests: every map).
func _step_forests() -> void:
	var maps: Array[int] = []
	maps.assign(forests.keys())
	maps.sort()
	for map: int in maps:
		var f: Forest = forest_of(map)
		if f == null:
			continue
		for e: EditLog.WorldEdit in f.step():
			apply_world_edit(e, map)
			s.log_event("tree", "map=%d regrown at=%d,%d" % [map, e.cell.x, e.cell.y])


## The axe's landing frame for member `m`: Forest.chop on its map's forest from the host's state of it now (its feet, its
## inventory, its action's target tile). A swing that chops nothing is counted by reason (swings_missed, like mining).
## The tree shakes on the host's screen; the stump and the logs (a drop for what does not fit) are edits and inventory.
func _chop(m: NetMember) -> void:
	var p: Player = m.player
	var f: Forest = forest_of(m.map_id)
	if f == null:
		return
	var r: Forest.Result = f.chop(p.sim_position, p.inventory, p.action_item, p.action_cell)
	if not r.ok():
		var n: int = m.swings_missed.get(r.why, 0)
		m.swings_missed[r.why] = n + 1
		return
	for e: EditLog.WorldEdit in r.edits:
		apply_world_edit(e, m.map_id)
	m.count_done("chop")
	_changed = true
	if r.felled:
		felled += 1
		m.inventory_dirty = true
		s.log_event("tree", "slot=%d map=%d felled at=%d,%d %s" % [m.slot, m.map_id, p.action_cell.x, p.action_cell.y,
			r.describe()])
		return
	var w: GameWorld = s.world_of(m.map_id)
	if w != null and w.fixtures != null:
		w.fixtures.shake(p.action_cell)
	s.log_event("tree", "slot=%d map=%d chop at=%d,%d hits=%d/%d" % [m.slot, m.map_id, p.action_cell.x, p.action_cell.y,
		r.hits, Config.TREE_CHOP_HITS])


## A log line's gear part: the durability of every item with durability `inv` holds, and what is worn.
static func _gear_line(inv: Inventory) -> String:
	var parts: PackedStringArray = []
	for st: ItemStack in inv.slots:
		if st != null and st.max_durability() > 0:
			parts.append(Gear.describe(st))
	return "gear=[%s] armor=%s" % [", ".join(parts), Gear.describe_worn(inv)]


## M7c results: pieces built and taken down, doors toggled, chest moves, trees felled, every forest's counters.
func builds_result() -> Dictionary:
	var by_map: Dictionary = {}
	for map: int in forests:
		by_map[str(map)] = forests[map].stats
	return {"built": builds_done, "demolished": demolished, "doors": doors_toggled, "chest_moves": chest_moves,
		"felled": felled, "forests": by_map}


# --- the merchant and his shop (M8b) ------------------------------------------------------------------------------------

## The world's shop (the surface's WorldData.shop; null before _setup_shop).
func shop() -> Shop:
	var w: GameWorld = s.world_of(Merchant.MAP)
	return w.data.shop if w != null and w.data != null else null


## When the host opens: the world's shop on the surface (a new one unless the world has one) and the merchant beside the altar,
## straight into the world: nobody has joined yet, so every joiner gets both with its snapshot (no edit, like --test-build).
func _setup_shop() -> void:
	var w: GameWorld = s.world_of(Merchant.MAP)
	if w == null or w.data == null:
		return
	if w.data.shop == null:
		w.data.shop = Shop.new()
	settle_merchant(false)
	s.log_event("shop", "open stock=%s" % w.data.shop.describe())


## Puts the merchant where Merchant.spot_for says on the surface now (the players and the live heretics there as bodies; he
## stays where he is when no tile allows him). `logged`: as cell edits to the surface's players (the altar was put down), else
## straight into the world (the start). Returns his tile (Walls.NO_CELL: none). M8 review: he keeps
## Config.BLOCK_CLEARANCE_PX from the clients' feet (Merchant.spot_refusal's `predicted`: their prediction runs a round trip
## ahead, M7c), not from the host's own player; when that leaves no tile, without it (Merchant.target).
func settle_merchant(logged: bool) -> Vector2i:
	var w: GameWorld = s.world_of(Merchant.MAP)
	if w == null or w.data == null:
		return Walls.NO_CELL
	var was: Vector2i = Merchant.tile_of(w.data)
	var players: Array[Vector2] = bodies_on(Merchant.MAP)
	var bodies: Array[Vector2] = players.duplicate()
	bodies.append_array(heretic_feet(Merchant.MAP))
	var predicted: Array[Vector2] = clients_feet_on(Merchant.MAP)  # M8 review: the clearance (M7c's rule) from the clients
	var edits: Array[EditLog.WorldEdit] = Merchant.settle_edits(w.data, bodies, players, predicted)
	for e: EditLog.WorldEdit in edits:
		if logged:
			apply_world_edit(e, Merchant.MAP)
		else:
			w.apply_edit(e)
	var now: Vector2i = Merchant.tile_of(w.data)
	if not edits.is_empty():
		merchant_moves += 1
		s.log_event("merchant", "at=%d,%d%s" % [now.x, now.y, "" if was == Walls.NO_CELL else " from=%d,%d" % [was.x, was.y]])
	elif now == Walls.NO_CELL:
		s.log_event("merchant", "none: no tile beside the altar allows him")
	elif Merchant.target(w.data, bodies, players, predicted) != now:
		s.log_event("merchant", "stays at=%d,%d: no tile beside the altar allows him" % [now.x, now.y])
	return now


## One tick of the shop's clock (game time: host ticks, never the wall clock). A restock goes out as one shop stock edit per
## offer whose count changed, to the surface's players.
func _step_shop() -> void:
	var sh: Shop = shop()
	if sh == null:
		return
	var before: PackedByteArray = sh.stock_bytes()
	if not sh.step(collection()):  # M11c: the world benefit's shorter period
		return
	restocks += 1
	for i: int in sh.changed_since(before):
		apply_world_edit(EditLog.WorldEdit.shop_stock(i, sh.left_at(i)), Merchant.MAP)
	s.log_event("shop", "restock n=%d %s" % [sh.restocks, sh.describe()])


## Why member `m` may not trade at the merchant with BUY / SELL `frame` now ("" = it may): the request budget ("rate"), the
## surface (Merchant.WHY_SURFACE: the merchant stays there; a frame aimed on another map than the member's is "wrong map"
## before this, run_frame), the merchant standing on the request's tile (Shop.WHY_NO_MERCHANT), the player within
## Config.STATION_REACH_TILES of him (Merchant.still_at, the open panel's rule: WorldItems.WHY_REACH).
func _shop_refusal(m: NetMember, frame: NetProtocol.InputFrame) -> String:
	if not m.take_op():
		return "rate"
	var p: Player = m.player
	if m.map_id != Merchant.MAP or p.data == null or p.data.shop == null:
		return Merchant.WHY_SURFACE
	var at: Vector2i = Merchant.tile_of(p.data)
	if at == Walls.NO_CELL or at != frame.cell:
		return Shop.WHY_NO_MERCHANT
	if not Merchant.still_at(p.data, p.sim_position, at):
		return WorldItems.WHY_REACH
	return ""


## BUY (a click on an entry of the open shop panel): _shop_refusal, then Shop.buy of offer `frame.slot` on the member's
## inventory (one, all or nothing: in stock, the price in hand, room once it is paid; no count rides on the wire, any count a
## forged frame holds is ignored). The new count left goes to the surface as a shop stock edit, the owner gets its inventory.
func _buy(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var why: String = _shop_refusal(m, frame)
	var d: Shop.Deal = null
	if why.is_empty():
		d = shop().buy(m.player.inventory, frame.slot, world_progress())
		why = d.why
	if not why.is_empty():
		_refuse_shop(m, frame, why)
		return
	buys += 1
	apply_world_edit(EditLog.WorldEdit.shop_stock(frame.slot, d.left), Merchant.MAP)
	m.count_done("buy")
	m.inventory_dirty = true
	_changed = true
	s.log_event("shop", "slot=%d buy item=%s grade=%s price=%d left=%d money=%d" % [m.slot, d.item, ItemDB.GRADE_NAMES[d.grade],
		d.money, d.left, Shop.money_in(m.player.inventory)])


## SELL (a click on an inventory slot of the open shop panel, shift = the whole stack): _shop_refusal, a slot of the inventory
## (WorldItems.WHY_BAD_SLOT), what the sender showed there (M8 review: a stack of another item or grade is WHY_SLOT_CHANGED, so
## a click on an inventory a round trip stale never sells what came into that slot meanwhile; an empty slot is Shop's 빈 칸),
## then Shop.sell on the member's inventory (what he buys, worth something, the money fitting). Nothing joins the stock (what
## he buys is gone), so only the owner hears of it (its inventory).
func _sell(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var why: String = _shop_refusal(m, frame)
	var d: Shop.Deal = null
	if why.is_empty() and (frame.slot < 0 or frame.slot >= m.player.inventory.size()):
		why = WorldItems.WHY_BAD_SLOT
	var held: ItemStack = m.player.inventory.stack_at(frame.slot) if why.is_empty() else null
	if held != null and not NetProtocol.shows(frame, held):
		why = WHY_SLOT_CHANGED
	if why.is_empty():
		d = shop().sell(m.player.inventory, frame.slot, frame.sell_all, world_progress())
		why = d.why
	if not why.is_empty():
		_refuse_shop(m, frame, why)
		return
	sales += 1
	m.count_done("sell")
	m.inventory_dirty = true
	_changed = true
	s.log_event("shop", "slot=%d sell item=%s count=%d got=%d left=%d money=%d" % [m.slot, d.item, d.count, d.money, d.left,
		Shop.money_in(m.player.inventory)])


## A refused BUY / SELL: counted by reason (the results) and like any refused request (_refuse_op: the member's counters and
## the thinned log line).
func _refuse_shop(m: NetMember, frame: NetProtocol.InputFrame, why: String) -> void:
	var n: int = shop_refusals.get(why, 0)
	shop_refusals[why] = n + 1
	_refuse_op(m, frame, why)


## run_frame's refusals before a request's own handler (wrong map, down, carrying the altar): M8 review: a BUY or SELL is
## counted in the shop's refusals too (_refuse_shop), anything else as before (_refuse_op).
func _refuse_early(m: NetMember, frame: NetProtocol.InputFrame, why: String) -> void:
	if frame.op == NetProtocol.Op.BUY or frame.op == NetProtocol.Op.SELL:
		_refuse_shop(m, frame, why)
	elif frame.op == NetProtocol.Op.CAPTURE:
		_refuse_capture(m, frame, why)  # M11c
	else:
		_refuse_op(m, frame, why)


# --- the class skills (M9c) ----------------------------------------------------------------------------------------

## The host's own player's near-cursor pick: the players on its map in slot order.
func _local_party() -> Array[Player]:
	return players_on(s.local.map_id) if s.local != null else ([] as Array[Player])


## M9c: one tick of every member's skill clock (cooldowns, the meter's rules, the ward; SkillState.tick), on host time: a member
## whose client sends no frames (it stands) still cools down, an archer standing still gains focus. Before this tick's frames, so
## a cooldown a frame starts this tick first counts on the next (IMPL "M9c 스킬 시계").
func _tick_skills() -> void:
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		var p: Player = m.player
		if p.skills_on and p.skills_clock_external:
			p.skills.tick(m.class_id, p.on_foot(), p.vitals.alive())
			p.pay_owed()
			m.skills_copy.tick(m.class_id, m.skills_copy_moving, m.skills_copy_alive)  # its client's copy runs alike


## M9c: SKILL (the skill keys 1 2 3 R): the request budget first ("rate", like a pick up: a client spamming the key every frame is
## cut off), the target tile in reach (it only turns the player, like a USE's: WorldItems.WHY_REACH), then the offline rule on the
## host's own state (Skills.prepare: the class's kit decides the skill of the slot (the choice slot is locked); the held class
## weapon = the host's selection; down, dead, carrying, a panel, busy, the cooldown, the resource; the near-cursor ally among the
## members on that map from the host's positions, nobody = refused; a point skill's point pulled in to its range and the last point
## before a wall from where the host has the caster). The frame then plays the skill's body action (like a USE's) and its impact
## frame lands it (_skill_impact). The herbalist's key 1 through SKILL is his throw (the same rule as THROW's, the selected potion).
## M9 review: the request's hotbar slot (the one its sender had selected) is the stack key 2 plays (and the potion key 1
## throws), so a SELECT queued behind it cannot swap the weapon; the ally its sender picked (frame.pick) is taken within the lag
## allowance (Skills.pick_with_hint); a dash pressed in the same frame refuses it (WHY_BUSY, before the budget: the dash wins, as
## on the sender's machine); it counts as done when its action starts (run_frame), not here.
func _skill(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	frame.skill = &""
	frame.skill_target = 0
	if frame.dash:
		_refuse_op(m, frame, Skills.WHY_BUSY)
		return
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	if not p.skills_on:
		_refuse_op(m, frame, Skills.WHY_NO_SKILL)
		return
	if not WorldItems.in_reach(p.sim_position, frame.cell):
		_refuse_op(m, frame, WorldItems.WHY_REACH)
		return
	var prep: Skills.Prepared = Skills.prepare(p, frame.skill_slot, frame.cursor, players_on(m.map_id), frame.slot,
		_pick_hint(frame))
	if not prep.ok():
		_refuse_op(m, frame, prep.why)
		if m != s.local and LATE_WHYS.has(prep.why) and _first_told(m, prep.why):  # a meter that faded on the way here, an ally healed: his screen had let him
			_say_late(m, prep.why, frame.skill_slot)
		return
	frame.anim = RigData.Anim.THROW if prep.id == Skills.POTION_THROW else Skills.anim(prep.id)
	frame.item = prep.item if prep.id == Skills.POTION_THROW else prep.id
	# frame.slot stays the request's: the weapon skill's stack (its tier-1 damage and wear), the thrown potion's.
	frame.throw_to = prep.throw_to  # a point skill's point, a throw's landing point
	frame.cuts = p.mid_action()
	frame.skill = prep.id
	frame.skill_target = prep.target.get_instance_id() if prep.target != null else 0


## CHOOSE: what key 3 of member `m`'s class is in this world from now on (the collection's cell: it stays when he leaves), by the offline rule
## (Skills.choose_refusal: one of his class's that its page has opened, in the altar's light, the slot not resting). The collection message is its answer.
func _choose(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	if not m.take_op():
		_refuse_op(m, frame, "rate")
		return
	var id: StringName = Skills.choice_numbered(m.class_id, frame.slot)
	var a: Arena = arenas.get(m.map_id, null)
	var why: String = Skills.choose_refusal(m.player, id, a != null and a.in_light(m.player.sim_position))
	if not why.is_empty():
		_refuse_op(m, frame, why)
		return
	var changed: bool = collection().choose(Config.CLASSES.find(m.class_id), frame.slot)
	m.count_done("choose")
	s.log_event("choice", "slot=%d class=%s skill=%s" % [m.slot, m.class_id, id])
	_fill_choice(m)
	if changed and m == s.local:
		s.choice_filled.emit(id)


## Key 3 of member `m` is what his class chose in this world, once its page has opened one (Skills.fill_choice).
func _fill_choice(m: NetMember) -> void:
	Skills.fill_choice(m.player, collection(), s.choice_on)


## ● R113, R124: the pages of the members' classes looked at, as alone (Main._look_door). The first skill a page opens is kept as what that class chose
## here, so the collection message puts it on its key 3 and tells of it; the host's own player is told here.
func _open_choices(col: Collection) -> void:
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		var was: int = m.player.skills.door
		_fill_choice(m)
		var now: int = m.player.skills.door
		var cell: int = Config.CLASSES.find(m.class_id)
		var first: bool = now > 0 and col.chosen_at(cell) == 0 and col.choose(cell, Skills.num_i(m.player.skills.choice, "number"))
		if first or now > was:
			s.log_event("choice", "slot=%d class=%s open=%d rows=%d" % [m.slot, m.class_id, now, col.page_count(m.class_id)])
		if m == s.local:
			s.tell_choices(was, now, first)


## Whether a star of member `m` had anybody to fall on now.
func _has_mark(m: NetMember) -> bool:
	var a: Arena = arenas.get(m.map_id, null)
	return a != null and a.casts.marked(m.player)


## M9c: member `m`'s skill reaches its impact frame: Skills.land on its map's arena (the offline rule, with its slot for its shots'
## events). A fizzle (the healed ally gone or down, too little resource now) spends nothing. A melee skill's shrine edits go out
## like a swing's; a worn weapon (a weapon skill) or herbs spent (the healing mist) send the owner its inventory.
func _skill_impact(m: NetMember) -> void:
	var p: Player = m.player
	var id: StringName = p.action_item
	var a: Arena = arenas.get(m.map_id, null)
	var r: Skills.Landed = Skills.land(p, id, a, players_on(m.map_id), m.slot)
	if not r.ok():
		var n: int = skills_fizzled.get(r.why, 0)
		skills_fizzled[r.why] = n + 1
		m.count_combat("skills_fizzled")
		s.log_event("skill_fizzled", "slot=%d map=%d skill=%s: %s" % [m.slot, m.map_id, id, r.why])
		_say_late(m, r.why, Skills.slot_in_use(p, id))
		return
	var cave: CaveView = s.world_of(m.map_id).cave if r.quake != null else null
	if cave != null:
		cave.begin_batch()  # as _mine's
	for e: EditLog.WorldEdit in r.edits:
		apply_world_edit(e, m.map_id)
		_changed = true
	if cave != null:
		cave.end_batch()
	if r.wore or (m.class_id == "herbalist" and r.spent > 0) or r.quake != null and not r.quake.gained.is_empty():
		m.inventory_dirty = true
	if r.quake != null:
		s.log_event("mine", "slot=%d map=%d slam %s" % [m.slot, m.map_id, r.quake.describe()])
	var landed: int = skills_landed.get(String(id), 0)
	skills_landed[String(id)] = landed + 1
	m.count_combat("skills")
	var to: NetMember = member_of(r.target.get_instance_id()) if r.target != null else null
	s.log_event("skill", "slot=%d map=%d skill=%s taunted=%d hits=%d healed=%d to=%d damage=%d spent=%d warded=%d shots=%d%s%s cooldown=%d res=%d" % [
		m.slot, m.map_id, id, r.taunted, r.hits, r.healed, to.slot if to != null else -1, r.damage, r.spent, r.warded,
		r.shots.size() + (1 if r.shot != null else 0),
		" strike=%d,%d" % [roundi(r.strike.pos.x), roundi(r.strike.pos.y)] if r.strike != null else "",
		" zone=%d,%d" % [roundi(r.zone.pos.x), roundi(r.zone.pos.y)] if r.zone != null else "", Skills.cooldown_ticks(id),
		Skills.resource_of(p)])
	if r.cast != null:
		s.log_event("cast", "slot=%d map=%d skill=%s id=%d at=%d,%d spots=%d" % [m.slot, m.map_id, id, r.cast.id, roundi(r.cast.spots[0].x),
			roundi(r.cast.spots[0].y), r.cast.spots.size()])


## M9c: each client whose own skill state left the copy its client runs (NetMember.skills_copy: the last message run on with its
## flags, the same SkillState rule) gets it again (the skills message, its own only; on state batch ticks): a cooldown started, a
## hit, a heal, a mined block, a signature spent, it started or stopped moving, went down or died. An archer standing still, a
## cooldown counting down, a paladin's conviction fading send nothing: the client works them out alike.
func _send_skills() -> void:
	var peers: Array[int] = remote_peers()
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		var p: Player = m.player
		if m.gate == null or not peers.has(m.peer_id) or not p.skills_on:
			continue
		var moving: bool = p.on_foot()
		var alive: bool = p.vitals.alive()
		# The first one goes out once the client is in (its copy starts from it, not from the hello: the world took time to send).
		# An archer who starts or stops moving leaves the copy on his first tick of it (SkillState.was_moving), so the flags need
		# no check of their own; going down or dying does (every meter stops then).
		if m.skills_msgs > 0 and p.skills.same_clock(m.skills_copy) and alive == m.skills_copy_alive:
			continue
		var payload: PackedByteArray = NetProtocol.encode_skills(s.tick, p.skills, moving, alive)
		s.send_skills(m.peer_id, payload)
		m.skills_copy.take_clock(p.skills)
		m.skills_copy_moving = moving
		m.skills_copy_alive = alive
		m.skills_msgs += 1
		skills_msgs_sent += 1
		skills_bytes_sent += payload.size()


## M9c results: skills landed by id, fizzled by reason, skills messages sent, each member's skill state.
func skills_result() -> Dictionary:
	var members: Dictionary = {}
	for slot: int in s.slots():
		var p: Player = s.members[slot].player
		members[str(slot)] = {"class": s.members[slot].class_id, "res": Skills.resource_of(p), "meter": p.skills.resource,
			"cd": Array(p.skills.cooldowns), "ward": p.skills.ward_ticks, "msgs": s.members[slot].skills_msgs}
	return {"landed": skills_landed, "fizzled": skills_fizzled, "msgs": skills_msgs_sent, "bytes": skills_bytes_sent,
		"members": members}


## M8b results: buys, sales, restocks, the merchant's moves and tile, the stock, refused shop requests by reason.
func shop_result() -> Dictionary:
	var sh: Shop = shop()
	var w: GameWorld = s.world_of(Merchant.MAP)
	var at: Vector2i = Merchant.tile_of(w.data) if w != null else Walls.NO_CELL
	return {"buys": buys, "sales": sales, "restocks": restocks, "merchant_moves": merchant_moves,
		"merchant": "%d,%d" % [at.x, at.y] if at != Walls.NO_CELL else "none", "stock": sh.describe() if sh != null else "none",
		"refused": shop_refusals}


# --- hunting, capture, the collection (M11c) ---------------------------------------------------------------------------------

## The world's collection (the surface's WorldData.collection; null before _setup_collection).
func collection() -> Collection:
	return s.world.data.collection if s.world != null and s.world.data != null else null


## One Collection for the world, on every map's data (offline Main._share_collection's rule). A world that came with one keeps it.
func _setup_collection() -> void:
	if s.world == null or s.world.data == null:
		return
	if s.world.data.collection == null:
		s.world.data.collection = Collection.new()
	s.world.data.collection.look_at(s.world.data)
	for map: int in s.worlds:
		var w: GameWorld = s.worlds[map]
		if w != null and w.data != null:
			w.data.collection = s.world.data.collection
	_fill_choice(s.local)  # it was equipped before the collection was here


## The test flags offline Main reads in _apply_test_options: --test-creature around the host's own player, --test-near-creature beside it,
## --test-collection. They go in before anyone joins.
func _setup_test_creatures() -> void:
	var herd: Creatures = herd_on(Config.MAP_SURFACE)
	if herd == null:
		return
	var feet: Vector2 = s.local.player.sim_position
	herd.put_ring(s.options.test_creatures, feet)
	if not s.options.test_near_creature.is_empty():
		var kind: StringName = s.options.test_near_creature[0]
		var pct: int = s.options.test_near_creature[1]
		herd.put_resting(kind, feet + Vector2(Config.CAPTURE_TEST_NEAR_PX, 0.0), pct)
	if s.options.test_collection >= 0 and collection() != null:
		collection().put_test(s.options.test_collection, s.options.test_collection_kills)
	if not s.options.test_collection_page.is_empty() and collection() != null:
		collection().put_test_page(s.options.test_collection_page)


## M11c, test only (bot "creature"): a creature on a tile of the surface now, out of breath at the given percent when it has one.
func _put_bot_creature(action: NetBot.Action) -> void:
	var herd: Creatures = herd_on(Config.MAP_SURFACE)
	if herd == null:
		return
	var feet: Vector2 = Arena.spawn_feet(action.creature_cell)
	var c: CreatureSim = herd.put_resting(action.creature, feet, action.creature_pct) if action.creature_pct > 0 \
		else herd.spawn(action.creature, feet)
	s.log_event("creature", "id=%d kind=%s hp=%d at=%d,%d" % [c.id, c.kind, c.hp, action.creature_cell.x, action.creature_cell.y])


## The herd of map `map` (null: none there).
func herd_on(map: int) -> Creatures:
	var a: Arena = arenas.get(map, null)
	return a.herd if a != null else null


## The herd of the host's own player's map (Player.herd_provider).
func _local_herd() -> Creatures:
	return herd_on(s.local.map_id) if s.local != null else null


## One tick of the world's creatures (the game clock, whoever is on the surface: the offline Main's rule): the kills' drops and a
## capture's overflow go out as world edits, the kills and refused blows to the log, the collection hears what the members hold.
func _step_creatures() -> void:
	var herd: Creatures = herd_on(Config.MAP_SURFACE)
	if herd == null:
		return
	herd.deer.tell(s.sky_day(), day.ticks)
	for e: EditLog.WorldEdit in herd.step(players_on(Config.MAP_SURFACE), Config.HERD_EMPTY_STRIDE):  # R85
		apply_world_edit(e, Config.MAP_SURFACE)
		_changed = true
	if _deer_told != herd.deer.day and herd.deer.crosses():
		_deer_told = herd.deer.day
		var at: Vector2 = herd.deer.at
		tell(NetProtocol.Note.DEER_PASS, Aim.feet_cell(at), Procession.compass(at - herd.data.altar_center_px()), Config.MAP_SURFACE)
	for k: Creatures.Kill in herd.kills:
		var by: NetMember = member_of(k.by)
		hunt_kills += 1
		if by != null:
			by.count_combat("creature_kills")
		s.log_event("hunt", "killed slot=%d kind=%s by=%s at=%d,%d drops=%s" % [by.slot if by != null else -1, k.kind,
			k.who if not k.who.is_empty() else "?", k.at.x, k.at.y, Creatures.describe_drops(k.drops)])
	herd.kills.clear()
	for r: Creatures.Kill in herd.refusals:
		var who: NetMember = member_of(r.by)
		hunt_refused += 1
		if who != null:
			who.count_combat("creature_refused")
		s.log_event("hunt", "refused slot=%d kind=%s by=%s: archer only" % [who.slot if who != null else -1, r.kind,
			r.who if not r.who.is_empty() else "?"])
	herd.refusals.clear()
	_note_collection()
	if views.has(Config.MAP_SURFACE) and is_instance_valid(views[Config.MAP_SURFACE]):
		views[Config.MAP_SURFACE].sync_creatures()


## What the members hold counts (Collection.note_inventory), then the log hears what was registered and which benefit lit.
func _note_collection() -> void:
	var col: Collection = collection()
	if col == null:
		return
	for slot: int in s.slots():
		col.note_inventory(s.members[slot].player.inventory)
	if s.tick % Config.COLLECTION_LOOK_TICKS == 0:
		col.settle(Main.open_maps(s.world.data, s.world_of))
	var fresh: Array[StringName] = col.take_fresh()
	for i: int in fresh.size():
		var unit: String = Collection.row_of(fresh[i])["unit"]
		s.log_event("collection", "entry=%s unit=%s count=%d/%d" % [fresh[i], unit, col.count_with(fresh, i), col.there_are()])
		s.collection_grew.emit(fresh[i], col.count_with(fresh, i))
	for which: StringName in col.take_lit():
		s.log_event("collection", "benefit=%s at=%d" % [which, col.counted_for(which)])
	if not fresh.is_empty() or s.tick % Config.COLLECTION_LOOK_TICKS == 0:
		_open_choices(col)


## CAPTURE (a click with the snare at a creature): a dash pressed in the same frame refuses it (the dash wins, as for a skill), the request
## budget ("rate"), then the offline rule on the host's own state (Capture.refusal: up, not carrying, not praying, an archer, a
## snare, the creature with that id alive, rare, in reach, its HP low enough), the snare in the hotbar slot the request names, its
## target tile in reach (it only turns the player, like a USE's), not busy. The frame then plays the throw (run_frame's step); its start
## holds the creature, its impact frame takes it (_capture_land). Refused: nothing is spent, the creature shows the refused mark.
func _capture(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	var p: Player = m.player
	if frame.dash:
		_refuse_capture(m, frame, Skills.WHY_BUSY)
		return
	if not m.take_op():
		_refuse_capture(m, frame, "rate")
		return
	var herd: Creatures = herd_on(m.map_id)
	var c: CreatureSim = herd.by_id(frame.capture_id) if herd != null else null
	var why: String = Capture.refusal(p, c)
	var st: ItemStack = p.inventory.stack_at(frame.slot) if frame.slot < p.inventory.hotbar_size else null
	if why.is_empty() and (st == null or not Capture.is_snare(st.id)):
		why = Capture.WHY_NO_SNARE
	if why.is_empty() and not WorldItems.in_reach(p.sim_position, frame.cell):
		why = WorldItems.WHY_REACH
	if why.is_empty() and busy(p):
		why = WHY_BUSY
	if not why.is_empty():
		if c != null:
			c.show_refused()
		_refuse_capture(m, frame, why)
		return
	frame.anim = Config.CAPTURE_ANIM
	frame.item = st.id


## Member `m`'s snare reaches its impact frame: Capture.land on its map's herd (the offline rule, everything checked again): one snare
## and the creature are gone, the entry registers (Creatures.capture), the material goes into its inventory (what does not fit lies
## down: an edit of _step_creatures), the catch shows. Refused (it died meanwhile, ...): nothing is spent.
func _capture_land(m: NetMember) -> void:
	var p: Player = m.player
	var r: Capture.Landed = Capture.land(p, herd_on(m.map_id), p.action_capture)
	if not r.ok():
		var n: int = capture_refusals.get(r.why, 0)
		capture_refusals[r.why] = n + 1
		m.count_refused(r.why)
		s.log_event("capture", "slot=%d refused on landing: %s" % [m.slot, r.why])
		return
	var a: Arena = arenas.get(m.map_id, null)
	if a != null:
		a.add_burst(Arena.BurstKind.CAPTURE, r.at, float(Config.TILE), 0, p.get_instance_id())
	captures += 1
	m.count_combat("captures")
	m.inventory_dirty = true
	_changed = true
	s.log_event("capture", "slot=%d caught kind=%s at=%d,%d material=%d dropped=%d snares=%d" % [m.slot, r.kind, roundi(r.at.x),
		roundi(r.at.y), r.given, r.dropped, p.inventory.count_of(Capture.SNARE)])


## A refused CAPTURE: counted by reason (the results) and like any refused request (_refuse_op).
func _refuse_capture(m: NetMember, frame: NetProtocol.InputFrame, why: String) -> void:
	var n: int = capture_refusals.get(why, 0)
	capture_refusals[why] = n + 1
	_refuse_op(m, frame, why)


## The states of `herd`'s creatures now (their list's order); a snare's thrower by its slot.
func _creature_states(herd: Creatures) -> Array[NetProtocol.CreatureState]:
	var out: Array[NetProtocol.CreatureState] = []
	for c: CreatureSim in herd.list:
		out.append(NetProtocol.creature_of(c, _holder_slot(c.held_by)))
	return out


## The slot of the player with node instance id `id` (a snare's thrower) while that player is still there: _slot_by_id keeps those who left
## (the prayer's events), and M11 review: their slot may be someone else's by now. NetProtocol.NO_SLOT otherwise.
func _holder_slot(id: int) -> int:
	var slot: int = _slot_by_id.get(id, NetProtocol.NO_SLOT)
	var m: NetMember = s.members.get(slot, null)
	return slot if m != null and m.player.get_instance_id() == id else NetProtocol.NO_SLOT


## Those of `all` that a player whose feet are at `feet` on a map of `area` can see (PlayerCamera.widest).
static func in_view(all: Array[NetProtocol.CreatureState], feet: Vector2, area: Rect2, deep: float = 1.0) -> Array[NetProtocol.CreatureState]:
	var box: Rect2 = PlayerCamera.widest(feet, area, deep)
	var out: Array[NetProtocol.CreatureState] = []
	for e: NetProtocol.CreatureState in all:
		if e.pos == e.pos.clamp(box.position, box.end):
			out.append(e)
	return out


## Each client on the surface: on a batch tick the creatures in its view while they changed, a reliable keyframe once they stop (its own
## StateBroadcast: M4b's rule per client, since two players see different creatures).
func _send_creatures(batch_tick: bool) -> void:
	var herd: Creatures = herd_on(Config.MAP_SURFACE)
	if not batch_tick or herd == null:
		return
	var peers: Array[int] = peers_on(Config.MAP_SURFACE)
	if peers.is_empty():
		return
	var all: Array[NetProtocol.CreatureState] = _creature_states(herd)
	var area: Rect2 = s.world_of(Config.MAP_SURFACE).map_rect_px()
	var deep: float = MapCam.of(s.world_of(Config.MAP_SURFACE).data).told()
	for peer: int in peers:
		var m: NetMember = s.members[roster.slot_of(peer)]
		var payload: PackedByteArray = NetProtocol.encode_creatures(s.tick, in_view(all, m.player.sim_position, area, deep))
		m.creature_cast.note_activity(s.tick)
		match m.creature_cast.decide_encoded(s.tick, payload):
			StateBroadcast.Send.BATCH:
				s.send_wild(peer, payload)
				creature_batches_sent += 1
				creature_bytes_sent += payload.size()
			StateBroadcast.Send.KEYFRAME:
				s.send_wild_keyframe(peer, payload)
				creature_keyframes_sent += 1
				creature_bytes_sent += payload.size()


## A member who just arrived on the surface (welcome, map entry): the creatures in its view, reliable.
func _creature_snapshot(peer: int) -> void:
	var herd: Creatures = herd_on(Config.MAP_SURFACE)
	var slot: int = roster.slot_of(peer)
	if herd == null or not s.members.has(slot):
		return
	var m: NetMember = s.members[slot]
	var area: Rect2 = s.world_of(Config.MAP_SURFACE).map_rect_px()
	var payload: PackedByteArray = NetProtocol.encode_creatures(s.tick, in_view(_creature_states(herd), m.player.sim_position, area,
		MapCam.of(s.world_of(Config.MAP_SURFACE).data).told()))
	s.send_wild_keyframe(peer, payload)
	m.creature_cast.sent(payload)
	creature_keyframes_sent += 1
	creature_bytes_sent += payload.size()


## format-29: the bosses that wait called back here, as the world message's bits (bit i: WorldProgress.BOSS_LEADER, BOSS_SAINT): the fights
## know (BossFight.called), not the progress, so the message goes when this changes too (_calls_sent).
func called_bits() -> int:
	var bits: int = 0
	for map: int in arenas:
		var f: BossFight = boss_fight(map)
		var boss: int = WorldProgress.boss_on(map)
		if f != null and f.called and boss >= 0:
			bits |= 1 << boss
	return bits


## Where the relics the altar still wants are, on every map of this world: what a guest's line of the next step, and the host's own below, cannot see.
func relic_places() -> int:
	if s.tick - _relics_at >= RELICS_LOOK_TICKS or s.tick < _relics_at:
		_relics_at = s.tick
		var maps: Array[WorldData] = []
		for map: int in arenas:
			var w: GameWorld = s.world_of(map)
			if w != null and w.data != null:
				maps.append(w.data)
		var progress: WorldProgress = world_progress()
		_relics = progress.relic_places(maps) if progress != null else 0
	return _relics


## M12c: the world message to every client (on any map): the world's progress (the altar's tier, the boss defeated), sent when it changed.
## 2-4a: and the surface's clock, sent at each change of its phase (a client works out the hour between from the host's ticks). M11c: the
## collection went with it; format-29: it has its own message (_send_collection), so a change of the collection alone sends no hour.
func _send_world() -> void:
	var progress: WorldProgress = world_progress()
	var progress_rev: int = progress.revision if progress != null else -1
	var calls: int = called_bits()
	var relics: int = relic_places()
	if progress_rev != _progress_sent or day.phase() != _phase_sent or calls != _calls_sent or s.pilgrim.set_out() != _set_out_sent \
			or s.lamps.word() != _lamps_sent or relics != _relics_sent:
		_progress_sent = progress_rev
		_phase_sent = day.phase()
		_calls_sent = calls
		_set_out_sent = s.pilgrim.set_out()
		_lamps_sent = s.lamps.word()
		_relics_sent = relics
		var payload: PackedByteArray = NetProtocol.encode_world(progress, s.tick, day, calls, _set_out_sent, _lamps_sent, relics)
		for peer: int in remote_peers():
			s.send_tally(peer, payload)
	_send_collection()


## format-29: the collection message to every client when the collection changed (a client on any map, since its panel shows it there too):
## the kills and the chosen skills, and the rows whose registered bit or count is not what the clients were last told (a kill alone: no row).
## Someone still receiving the world is not among them and is told every row when it arrives (send_collection_snapshot). What only counts further
## waits until Config.NET_COLLECTION_COUNT_TICKS after the last message.
func _send_collection() -> void:
	var col: Collection = collection()
	if col == null or col.revision == _collection_sent:
		return
	var rows: PackedInt32Array = col.rows_differing(_collection_told)
	var now: bool = col.kills != _collection_told.kills or col.chosen() != _collection_told.chosen() or col.bits() != _collection_told.bits()
	if not now and not rows.is_empty() and s.tick - _collection_at < Config.NET_COLLECTION_COUNT_TICKS:
		return
	_collection_sent = col.revision
	if not now and rows.is_empty():
		return  # nothing a message would say (the first look at a world with nothing in its collection)
	_collection_at = s.tick
	var payload: PackedByteArray = NetProtocol.encode_rows(col, rows)
	_collection_told.take_from(col)
	_collection_told.take_fresh()
	for peer: int in remote_peers():
		s.send_world_rows(peer, payload)
		collection_msgs_sent += 1


## A member who just arrived (welcome, map entry): the collection as it is now, after the snapshot that may be older (format-29: the collection
## message naming every row of the table). M12c: and the world's progress (the world message), 2-4a: and the hour.
func send_collection_snapshot(peer: int) -> void:
	if collection() == null and world_progress() == null:
		return
	s.send_tally(peer, NetProtocol.encode_world(world_progress(), s.tick, day, called_bits(), s.pilgrim.set_out(), s.lamps.word(), relic_places()))
	if collection() != null:
		s.send_world_rows(peer, NetProtocol.encode_rows(collection(), Collection.all_rows()))
		collection_msgs_sent += 1


# --- the boss, its pillars, the relic, the altar's tier (M12c) ------------------------------------------------------------------

## The world's progress (the surface's WorldData.progress; null before _setup_progress).
func world_progress() -> WorldProgress:
	return s.world.data.progress if s.world != null and s.world.data != null else null


## One WorldProgress for the world, on every map's data (offline Main._share_progress's rule); --test-altar-tier on it (the host's light and
## altar follow). A world that came with one keeps it.
func _setup_progress() -> void:
	if s.world == null or s.world.data == null:
		return
	if s.world.data.progress == null:
		s.world.data.progress = WorldProgress.new()
	var progress: WorldProgress = s.world.data.progress
	if s.options.test_altar_tier >= 0:
		progress.altar_tier = clampi(s.options.test_altar_tier, 0, Config.ALTAR_TIER_MAX)
	for map: int in s.worlds:
		var w: GameWorld = s.worlds[map]
		if w != null and w.data != null:
			w.data.progress = progress
	if progress.altar_tier > 0:
		s.world.altar_tier_changed()


## The dungeon arena `a`'s boss fight (its room from the world seed, like offline Main.ensure_combat; 2-4c: the leader or the saint by map,
## BossFight.setup_for) and the test flags offline Main reads (each fight takes only an attack of its own).
func _setup_boss(a: Arena, w: GameWorld) -> void:
	a.boss = BossFight.new()
	a.boss.setup_for(a, w.data.map_id, w.data.world_seed)
	a.boss.players_now = players_on.bind(w.data.map_id)  # M12c-fix: the members on its map at a blow (a leaver's Player is freed at once)
	a.boss.away = is_leaving
	a.boss.test_hp = s.options.test_boss_hp
	a.boss.test_attack = maxi(BossSim.ATTACK_NAMES.find(s.options.test_boss_attack), BossSim.Attack.NONE)
	if w.data.progress != null:
		w.data.progress.keep_fight(a.boss)
	# M13b: the test pillar hits go on after a saved world's, then the room is logged (_setup_combat)


## 2-4c, --boss2: member `m` ready to fight the saint as offline (Main.ready_kit: the class's tier-1 weapon in hand, or --boss2-gear's, the
## armour on, healing potions and holy water). Without the flag nothing.
func _ready_kit(m: NetMember) -> void:
	if s.options.boss2:
		Main.ready_kit(m.player, s.options.boss2_gear)
		m.inventory_dirty = true


## 2-4c, --boss2: the host's own player down in the second dungeon beside the saint's room (offline Main.put_test_boss: outside its first
## doorway, or --boss2=<dx>,<dy> from its home tile). Its clients come down entrance 2 (open: on_opened).
func _put_at_saint() -> void:
	var f: BossFight = boss_fight(Config.MAP_DUNGEON2)
	if not s.options.boss2 or f == null or f.room == null or not f.room.has_room():
		return
	var below: GameWorld = s.world_of(Config.MAP_DUNGEON2)
	var tile: Vector2i = f.room.home_tile
	if s.options.test_boss_at != null:
		var off: Vector2i = s.options.test_boss_at
		tile = f.room.home_tile + off
	elif not f.room.doors.is_empty():
		tile = Main.outside_door(f.room, below.data)
	move_to_map(s.local, Config.MAP_DUNGEON2)
	s.local.player.teleport(Arena.spawn_feet(tile))
	s.log_event("boss2", "test at=%d,%d" % [tile.x, tile.y])


## M13b: a saved world's sims (NetSession.loaded, WorldSave.apply_*: the moment everyone left) into the arenas set up on its maps, in
## offline Main._apply_loaded's order: every arena (its heretics, its spawn timer, its random stream; then the map empties), the herd,
## the boss's stream, ids and a sleeping boss's pillar hits. The test flags go on after (_setup_combat).
func _apply_loaded_combat() -> void:
	if s.loaded == null:
		return
	var maps: Array[int] = []
	maps.assign(arenas.keys())
	maps.sort()
	for map: int in maps:
		var rec: WorldSave.ArenaRecord = s.loaded.arenas.get(map, null)
		WorldSave.apply_arena(arenas[map], rec)
	if arenas.has(Config.MAP_SURFACE):
		arenas[Config.MAP_SURFACE].procession.from_file(s.loaded.procession)
	WorldSave.apply_herd(herd_on(Config.MAP_SURFACE), s.loaded.herd)
	WorldSave.apply_boss(boss_fight(), s.loaded.boss)
	WorldSave.apply_boss(boss_fight(Config.MAP_DUNGEON2), s.loaded.boss2)  # 2-4c (a file from before it: asleep, its pillars whole)
	WorldSave.apply_boss(boss_fight(Config.MAP_DUNGEON3), s.loaded.boss3)
	for map: int in maps:
		arenas[map].shot_events.clear()  # the emptying's events: nobody has joined yet


## M13b: the rest of a saved world's state (offline Main._apply_loaded): the shop's clock, the prayers made (the next prayer's directions),
## the deaths (the next death bag's draw), 2-4a: the hour and the spread (a file from before them: the morning, its sources fresh).
func _apply_loaded_rest() -> void:
	if s.loaded == null:
		return
	var sh: Shop = shop()
	if sh != null and s.loaded.has_shop_clock:
		sh.clock = s.loaded.shop_clock
		sh.restocks = s.loaded.shop_restocks
	if prayer != null:
		prayer.prayers = s.loaded.prayers
	deaths = s.loaded.deaths
	day.set_ticks(s.loaded.clock)
	WorldSave.apply_spread(spread, s.loaded.spread)


## M13b: the world as a file now (WorldSave.Live of the host's maps and sims; Main writes it). `name` and `ticks` are Main's.
func live_world(name: String, ticks: int) -> WorldSave.Live:
	var live: WorldSave.Live = WorldSave.Live.new()
	live.name = name
	for map: int in s.worlds:
		var w: GameWorld = s.worlds[map]
		if w != null and is_instance_valid(w) and w.data != null:
			live.maps[map] = w.data
			live.last_altar[map] = w.last_altar_rect
	live.arenas = arenas
	live.farms = farms
	live.forests = forests
	live.prayers = prayer.prayers if prayer != null else 0
	live.deaths = deaths
	live.ticks = ticks
	live.clock = day.ticks  # 2-4a: the hour and the spread went on here
	live.spread = WorldSave.spread_record(spread)
	if s.loaded != null and spread == null:
		live.spread = s.loaded.spread  # --test-no-spread: the file's as it was
	if s.loaded != null:
		live.boss3 = s.loaded.boss3  # format-29: for a world without the third dungeon here
	if arenas.has(Config.MAP_SURFACE):
		live.procession = arenas[Config.MAP_SURFACE].procession.record()
	return live  # 2-4c: the saint's BOS2 is its live fight (WorldSave.capture reads the second dungeon's arena)


## The boss fight of map `map` (the first dungeon's leader by default; 2-4c: the second's saint; null: none).
func boss_fight(map: int = Config.MAP_DUNGEON) -> BossFight:
	var a: Arena = arenas.get(map, null)
	return a.boss if a != null else null


## 2-4c: the log tag of fight `f`'s lines ("boss" the leader's, "boss2" the saint's: offline Main's EVENSONG_BOSS / EVENSONG_BOSS2).
static func _boss_tag(f: BossFight) -> String:
	return "boss3" if f.id == BossSim.DEMON else "boss2" if f.saint() else "boss"


## After this tick's frames and arenas: every boss's log lines; a kill's relics (BossFight._give_relics put them into the host's
## inventories): their owners get their inventories. 2-4c: each map's fight counts its own kills (the saint's tagged "boss2"); the saint's kill
## logs the spread as it is then (entrance 2 stopped from the next spread tick on: CorruptionSpread.active).
func _step_boss() -> void:
	for map: int in arenas:
		var f: BossFight = arenas[map].boss
		if f == null:
			continue
		for line: String in f.take_events():
			boss_lines += 1
			s.log_event(_boss_tag(f), "%s tick=%d" % [line, s.tick])
		var killed: int = f.stat("killed")
		if killed <= _boss_kills_seen.get(map, 0):
			continue
		_boss_kills_seen[map] = killed
		if f.record != null and s.local != null and s.local.map_id == map:
			s.fight_won.emit(f.record, f.id)
		if f.call_won:
			tell(NetProtocol.Note.CALL_WON, Walls.NO_CELL, 0, map, true)
		for of: int in f.shares_left:
			tell(NetProtocol.Note.CALL_SHARE_LEFT, Walls.NO_CELL, of, map, true)
		if f.saint() and spread != null:
			s.log_event("spread", "boss2 killed tick=%d %s" % [s.tick, spread.describe()])
		for slot: int in s.slots():
			var m: NetMember = s.members[slot]
			var pid: int = m.player.get_instance_id()
			if f.rewarded.has(pid):
				m.share = f.rewarded[pid]
				m.share_tick = s.tick
				m.share_map = map
				m.inventory_dirty = true
				if f.call_won:
					m.count_combat("call_rewards")
			if not f.relics_given.has(pid):
				continue
			m.inventory_dirty = true
			m.count_combat("relics")
			s.log_event("relic", "slot=%d class=%s given=%d dropped=%d held=%d item=%s" % [m.slot, m.class_id, f.relics_given[pid],
				f.relics_dropped.get(pid, 0), m.player.inventory.count_of(f.relic()), f.relic()])


## The altar went up a tier (member `m`'s upgrade, recipe `r`): the host's light and altar picture (GameWorld.altar_tier_changed), the
## surface's arena at once (Arena.sync_world: its light rule and spawn tiles; the heretics the wider light reached walk out, M12b). The
## world message tells the clients (_send_world). 2-3 (● gameplay-design §7 R79): the land craft `o` cleans goes out as the surface's edits,
## whichever map the bench is on (clients on the surface flash them, SessionClient.on_edit; the others get them with the map), and the moment
## shows here (GameWorld.show_altar_raise; a client's when the tier reaches it).
func _altar_raised(m: NetMember, r: Crafting.Recipe, o: Crafting.Outcome) -> void:
	upgrades += 1
	s.world.altar_tier_changed()
	for e: EditLog.WorldEdit in o.edits:
		apply_world_edit(e, Config.MAP_SURFACE, true)
	if not o.cleansed.is_empty():
		s.world.purify_view.flash(o.cleansed)
		purified += o.cleansed.size()
		s.log_event("cleanse", "slot=%d tiles=%d edits=%d index=%d corrupted_left=%d world=%s" % [m.slot, o.cleansed.size(), o.edits.size(),
			s.log_for(Config.MAP_SURFACE).size(), Purify.corrupted_count(s.world.data), s.world.data.content_hash().left(12)])
	s.world.show_altar_raise()
	raise_village(true)  # R92
	var lit: int = 0
	var spawn_tiles: int = -1
	var sa: Arena = arenas.get(Config.MAP_SURFACE, null)
	if sa != null:
		var before: int = sa.stat("lit_out")
		sa.sync_world()
		lit = sa.stat("lit_out") - before
		spawn_tiles = sa.spawn_cells.size()
	var tier: int = WorldProgress.tier_of(s.world.data)
	s.log_event("altar", "tier=%d radius_tiles=%d radius_px=%d heretics_lit=%d spawn_tiles=%d slot=%d recipe=%s" % [tier,
		Config.ALTAR_TIER_RADIUS_TILES[tier], roundi(WorldProgress.radius_px(s.world.data)), lit, spawn_tiles, m.slot, r.id])


## M12c results: the world's progress, the boss as the host has it, its stats and the upgrades.
func boss_result() -> Dictionary:
	var progress: WorldProgress = world_progress()
	var f: BossFight = boss_fight()
	var out: Dictionary = {"progress": progress.describe() if progress != null else "none", "upgrades": upgrades,
		"radius_px": roundi(WorldProgress.radius_px(s.world.data)), "light_px": _light_width(), "lines": boss_lines,
		"altar_picture": altar_picture(s.world_of(Config.MAP_SURFACE)), "ring_lit": ring_lit(s.world_of(Config.MAP_SURFACE))}
	if f != null and f.sim != null:
		out["boss"] = f.sim.describe()
		out["state"] = BossSim.STATE_NAMES[f.sim.state]
		out["hp"] = f.sim.hp
		out["hp_max"] = f.sim.hp_max
		out["looks"] = _looks(f)
		out["stats"] = f.stats
		out["site"] = f.site().describe()
	var f2: BossFight = boss_fight(Config.MAP_DUNGEON2)
	if f2 != null and f2.sim != null:
		# 2-4c: the saint's fields, the same as the leader's
		out["boss2"] = {"boss": f2.sim.describe(), "state": BossSim.STATE_NAMES[f2.sim.state], "hp": f2.sim.hp, "hp_max": f2.sim.hp_max,
			"looks": _looks(f2), "stats": f2.stats, "site": f2.site().describe()}
	var sa: Arena = arenas.get(Config.MAP_SURFACE, null)
	out["spawn_tiles"] = sa.spawn_cells.size() if sa != null else -1
	out["spread"] = spread.describe() if spread != null else "none"  # 2-4c
	return out


## M12c: what world `w`'s altar shows ("none" without one): its solid's key (layout.json `altars`: "altar_1" at tier 1), else its picture's file.
static func altar_picture(w: GameWorld) -> String:
	if w == null or w.altar == null or not is_instance_valid(w.altar) or w.altar.sprite == null:
		return "none"
	if w.altar.seen != null:
		return w.altar.seen.spec.key
	return w.altar.sprite.texture.resource_path.get_file().get_basename()


## M12c: whether world `w`'s light rule takes the tile 8 tiles east of its altar's middle (the ring tier 1 adds: the fields' and the
## spawns' rule, Farming.in_light / the safe zone).
static func ring_lit(w: GameWorld) -> bool:
	if w == null or w.data == null or not w.data.altar_rect.has_area():
		return false
	return Farming.in_light(w.data, Aim.feet_cell(w.data.altar_center_px()) + Vector2i(8, 0))


## The pillars' picture states of fight `f` ("0123").
static func _looks(f: BossFight) -> String:
	var out: String = ""
	for p: BossFight.Pillar in f.pillars:
		out += str(p.look())
	return out


## The surface altar light's texture width (texels: the light's radius drawn on this machine).
func _light_width() -> int:
	var w: GameWorld = s.world_of(Config.MAP_SURFACE)
	if w == null or w.lighting == null or w.lighting.altar_light == null or w.lighting.altar_light.actor_light == null \
			or w.lighting.altar_light.actor_light.texture == null:
		return 0
	return w.lighting.altar_light.actor_light.texture.get_width()


## The first slot of `inv` holding `id` (-1 = none; tests).
static func slot_with(inv: Inventory, id: StringName) -> int:
	for i: int in inv.size():
		var st: ItemStack = inv.stack_at(i)
		if st != null and st.id == id:
			return i
	return -1


## Those of `edits` that leave a shrine broken (a drop is none, nor the rock a foe brought down: Arena._fell_rock).
static func _shrine_edits(edits: Array[EditLog.WorldEdit]) -> Array[EditLog.WorldEdit]:
	var out: Array[EditLog.WorldEdit] = []
	for e: EditLog.WorldEdit in edits:
		if e.kind == EditLog.Kind.CELL and e.layer == WorldData.Layer.PLACEABLE and e.value == WorldData.PLACEABLE_SHRINE_BROKEN:
			out.append(e)
	return out


# --- the group prayer and meditation (M10b) -------------------------------------------------------------------------------

## The surface altar's prayer (items/prayer.gd, the offline rule): answers by request (Prayer.submit) with the lag allowance
## (Config.PRAYER_ANSWER_LAG_TICKS); its clock is the host tick (tick: before the frames s.tick - 1, the step makes it s.tick).
func _setup_prayer() -> void:
	var w: GameWorld = s.world_of(Config.MAP_SURFACE)
	if w == null or w.data == null:
		return
	prayer = Prayer.new()
	prayer.setup(w.data, w.data.world_seed)
	prayer.answers_from_keys = false
	prayer.lag_ticks = Config.PRAYER_ANSWER_LAG_TICKS
	prayer.join_lag_ticks = Config.PRAYER_JOIN_LAG_TICKS  # M10-fix: a join that saw the gather on its machine
	prayer.clock = s.tick


## M10b: what a praying member may not ask for (Config.PRAYER_REFUSES_REQUESTS): every request but its tap (it leaves), its answer
## and Q / E (offline: the hotbar still selects while praying).
static func _blocked_while_praying(op: int) -> bool:
	return op != NetProtocol.Op.NONE and op != NetProtocol.Op.PRAY and op != NetProtocol.Op.ANSWER and op != NetProtocol.Op.SELECT \
		and op != NetProtocol.Op.SWAP  # as offline: the bag opens and its slots move while praying (Main.click_slot)


## The live heretics' list of the surface's arena (the prayer's combat rule).
func _surface_heretics() -> Array[HereticSim]:
	var out: Array[HereticSim] = []
	if arenas.has(Config.MAP_SURFACE):
		out.append_array(arenas[Config.MAP_SURFACE].heretics)
	return out


## PRAY (an F tap its machine saw untaken in the altar's circle, or while it prays or meditates): the request budget ("rate"), the
## surface, then the offline tap on the host's own state of the member (Prayer.tap with the surface's players and heretics: a
## participant leaves (the cleric: it stops), a meditation stops, else join, start or meditate with their refusals). A non-cleric's
## tap with no prayer under way meditates; a tap outside the circle is `outside the prayer circle`.
func _pray(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	if not m.take_op():
		_refuse_prayer(m, frame, "rate")
		return
	if prayer == null or m.map_id != Config.MAP_SURFACE:
		_refuse_prayer(m, frame, Prayer.WHY_SURFACE)
		return
	var t: Prayer.Tapped = prayer.tap(m.player, players_on(Config.MAP_SURFACE), _surface_heretics())
	_harvest_prayer()
	if not t.ok():
		_refuse_prayer(m, frame, t.why)
		return
	m.count_done("pray")
	_changed = true
	s.log_event("pray", "slot=%d %s" % [m.slot, t.what])


## ANSWER (a participant's key on its turn, tagged with its prayer and turn): the request budget ("rate"), then Prayer.submit (in
## the prayer, this prayer, this turn, open, its own, once); the step judges it this tick.
func _answer(m: NetMember, frame: NetProtocol.InputFrame) -> void:
	if not m.take_op():
		_refuse_prayer(m, frame, "rate")
		return
	if prayer == null or m.map_id != Config.MAP_SURFACE:
		_refuse_prayer(m, frame, Prayer.WHY_NOT_PRAYING)
		return
	var why: String = prayer.submit(m.player.get_instance_id(), frame.prayer_no, frame.turn, frame.answer)
	if not why.is_empty():
		_refuse_prayer(m, frame, why)
		return
	var at: int = prayer.turn_ticks + 1  # the window tick the step judges it at
	answer_ticks.append(at)
	m.count_done("answer")
	s.log_event("answer", "slot=%d prayer=%d turn=%d dir=%s at=%d" % [m.slot, frame.prayer_no, frame.turn,
		Prayer.DIR_KEYS[frame.answer] if frame.answer < Prayer.DIR_KEYS.size() else "several", at])


## A refused PRAY / ANSWER: counted by reason (the results) and like any refused request (_refuse_op).
func _refuse_prayer(m: NetMember, frame: NetProtocol.InputFrame, why: String) -> void:
	var n: int = prayer_refusals.get(why, 0)
	prayer_refusals[why] = n + 1
	_refuse_op(m, frame, why)


## One prayer tick after the combat and the carriers (the surface's players: the gone, down and dead leave; the meditations; the
## gather, the turns, the end), its events harvested.
func _step_prayer() -> void:
	if prayer == null:
		return
	prayer.step(players_on(Config.MAP_SURFACE))
	_harvest_prayer()


## The prayer's events since the last call (a tap, a hit, the step) as wire events (this tick's message; the prayer's own kinds
## into the history a snapshot sends, the meditations by slot), logged; the prayer's list cleared.
func _harvest_prayer() -> void:
	if prayer == null:
		return
	for e: Prayer.Event in prayer.events:
		var slot: int = _slot_by_id.get(e.who, 0)
		var ev: NetProtocol.PrayerEvent = wire_event(prayer, e, slot)
		if ev == null:
			continue
		match ev.kind:
			NetProtocol.PrayerEvent.Kind.START:
				_prayer_history.clear()
			NetProtocol.PrayerEvent.Kind.MEDITATE:
				_meditations[ev.slot] = ev
			NetProtocol.PrayerEvent.Kind.MEDITATED, NetProtocol.PrayerEvent.Kind.BROKEN:
				_meditations.erase(ev.slot)
		if ev.kind <= NetProtocol.PrayerEvent.Kind.END:
			_prayer_history.append(ev)
		_prayer_out.append(ev)
		s.log_event("prayer", ev.describe() + (" directions=%s" % Prayer.keys_of(prayer.directions)
			if ev.kind == NetProtocol.PrayerEvent.Kind.START else ""))
	prayer.events.clear()


## Prayer `pr`'s event `e` (its player at session slot `slot`) as the wire's (null for none it knows): its clock, the slot, and by
## kind the prayer's number and the facing (start, join, meditate), the why's code (leave, stop, broken; Prayer.*_WHYS), the turn
## and its direction or how it was decided, the result (end: pr.last). core/smoke.gd uses it too.
static func wire_event(pr: Prayer, e: Prayer.Event, slot: int) -> NetProtocol.PrayerEvent:
	var ev: NetProtocol.PrayerEvent = NetProtocol.PrayerEvent.new()
	ev.tick = e.tick
	ev.slot = slot
	var who: Player = pr.person(e.who)
	var face: int = who.prayer_face if who != null and is_instance_valid(who) else RigData.Dir.NORTH
	match e.what:
		"start":
			ev.kind = NetProtocol.PrayerEvent.Kind.START
			ev.number = pr.number()
			ev.face = face
		"join":
			ev.kind = NetProtocol.PrayerEvent.Kind.JOIN
			ev.face = face
		"leave":
			ev.kind = NetProtocol.PrayerEvent.Kind.LEAVE
			ev.why = maxi(Prayer.LEAVE_WHYS.find(e.why), 0)
		"stop":
			ev.slot = 0
			ev.kind = NetProtocol.PrayerEvent.Kind.STOP
			ev.why = maxi(Prayer.STOP_WHYS.find(e.why), 0)
		"turn":
			ev.kind = NetProtocol.PrayerEvent.Kind.TURN
			ev.turn = e.turn
			ev.dir = e.dir
		"answer":
			ev.slot = 0
			ev.kind = NetProtocol.PrayerEvent.Kind.RESULT
			ev.turn = e.turn
			ev.why = maxi(Prayer.ANSWER_WHYS.find(e.why), 0)
		"end":
			ev.slot = 0  # no slot on the wire (stop, result, end)
			ev.kind = NetProtocol.PrayerEvent.Kind.END
			ev.lit = pr.last.lit
			ev.participants = pr.last.participants
			ev.pct = pr.last.zeal_pct
			ev.faith = pr.last.faith
		"meditate":
			ev.kind = NetProtocol.PrayerEvent.Kind.MEDITATE
			ev.face = face
		"meditated":
			ev.kind = NetProtocol.PrayerEvent.Kind.MEDITATED
		"broken":
			ev.kind = NetProtocol.PrayerEvent.Kind.BROKEN
			ev.why = maxi(Prayer.LEAVE_WHYS.find(e.why), 0)
		_:
			return null
	return ev


## Every member's zeal as a ZEAL event (to `out`) when it is not what its last one said: given or renewed (a prayer's end, a
## meditation's), or ended early (a death); one that runs out on time sends nothing (the clients count it down alike).
func _zeal_changes(out: Array[NetProtocol.PrayerEvent]) -> void:
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		var sk: SkillState = m.player.skills
		var pct: int = sk.zeal_pct if sk.zealous() else 0
		var until: int = s.tick + sk.zeal_ticks if pct > 0 else 0
		var from_prayer: bool = pct > 0 and sk.zeal_from_prayer
		if pct == m.zeal_sent_pct and until == m.zeal_sent_until and from_prayer == m.zeal_sent_prayer:
			continue
		var on_time: bool = pct == 0 and m.zeal_sent_until <= s.tick
		m.zeal_sent_pct = pct
		m.zeal_sent_until = until
		m.zeal_sent_prayer = from_prayer
		if not on_time:
			out.append(zeal_event(slot, sk, s.tick))


## IMPL: a dish that works this many ticks longer or shorter than its eater was told is news (a tick or two are lost on the way to another map).
const FOOD_NEWS_TICKS: int = 30


## What each guest has eaten (Meal) as a FOOD event to `out`, when it began, began anew, or ended before its time (he went down): as his zeal is told.
func _food_changes(out: Array[NetProtocol.PrayerEvent]) -> void:
	for slot: int in s.slots():
		var m: NetMember = s.members[slot]
		if m == s.local:
			continue
		var roast: int = s.tick + m.player.meal.roast if m.player.meal.roast > 0 else 0
		var soup: int = s.tick + m.player.meal.soup if m.player.meal.soup > 0 else 0
		if roast == 0 and soup == 0:
			if maxi(m.roast_sent_until, m.soup_sent_until) > s.tick + FOOD_NEWS_TICKS:
				out.append(_food_event(slot, 0, 0))
			m.roast_sent_until = 0
			m.soup_sent_until = 0
			continue
		if roast > 0 and absi(roast - m.roast_sent_until) > FOOD_NEWS_TICKS:
			m.roast_sent_until = roast
			out.append(_food_event(slot, Meal.DISHES.find(Meal.ROAST) + 1, m.player.meal.roast))
		if soup > 0 and absi(soup - m.soup_sent_until) > FOOD_NEWS_TICKS:
			m.soup_sent_until = soup
			out.append(_food_event(slot, Meal.DISHES.find(Meal.SOUP) + 1, m.player.meal.soup))


func _food_event(slot: int, food: int, ticks: int) -> NetProtocol.PrayerEvent:
	var ev: NetProtocol.PrayerEvent = NetProtocol.PrayerEvent.new()
	ev.kind = NetProtocol.PrayerEvent.Kind.FOOD
	ev.tick = s.tick
	ev.slot = slot
	ev.food = food
	ev.ticks = ticks
	return ev


## A ZEAL event of slot `slot` whose skill state is `sk` at host tick `tick`.
static func zeal_event(slot: int, sk: SkillState, tick: int) -> NetProtocol.PrayerEvent:
	var ev: NetProtocol.PrayerEvent = NetProtocol.PrayerEvent.new()
	ev.kind = NetProtocol.PrayerEvent.Kind.ZEAL
	ev.tick = tick
	ev.slot = slot
	ev.pct = sk.zeal_pct if sk.zealous() else 0
	ev.ticks = sk.zeal_ticks if ev.pct > 0 else 0
	ev.prayer_zeal = ev.pct > 0 and sk.zeal_from_prayer  # M10-fix: whose zeal blocks a new prayer
	return ev


## End of the tick: this tick's prayer events to the clients on the surface (not to one that got the snapshot this tick: it has
## them), the zeal changes to every client.
func _send_prayer() -> void:
	var zeal: Array[NetProtocol.PrayerEvent] = []
	_zeal_changes(zeal)
	_food_changes(zeal)
	if not _prayer_out.is_empty() or not zeal.is_empty():
		var here: Array[NetProtocol.PrayerEvent] = []
		here.append_array(_prayer_out)
		here.append_array(zeal)
		var surface: PackedByteArray = NetProtocol.encode_prayer(here)
		var only_zeal: PackedByteArray = NetProtocol.encode_prayer(zeal)
		var on_surface: Array[int] = peers_on(Config.MAP_SURFACE)
		for peer: int in remote_peers():
			var full: bool = on_surface.has(peer) and not _prayer_fresh.has(peer)
			if not full and zeal.is_empty():
				continue
			var payload: PackedByteArray = surface if full else only_zeal
			s.send_prayer(peer, payload)
			prayer_msgs_sent += 1
			prayer_bytes_sent += payload.size()
	_prayer_out.clear()
	_prayer_fresh.clear()


## A member who just arrived on map `map` (welcome, map entry): on the surface, the prayer under way or still shown (its events
## since its START with their own ticks), the meditations under way and every player's zeal (another map: nothing; the zeals reach
## every client as they change). It has this tick's events in it (_send_prayer skips it this tick).
func send_prayer_snapshot(peer: int, map: int) -> void:
	if prayer == null or map != Config.MAP_SURFACE:
		return
	var evs: Array[NetProtocol.PrayerEvent] = []
	if prayer.showing():
		evs.append_array(_prayer_history)
	for slot: int in _meditations:
		evs.append(_meditations[slot])
	for slot: int in s.slots():
		var sk: SkillState = s.members[slot].player.skills
		if sk.zealous():
			evs.append(zeal_event(slot, sk, s.tick))
	_prayer_fresh[peer] = true
	if evs.is_empty():
		return
	var payload: PackedByteArray = NetProtocol.encode_prayer(evs)
	s.send_prayer(peer, payload)
	prayer_msgs_sent += 1
	prayer_bytes_sent += payload.size()


## M10b results: the prayer's counters, lamps, last result, refusals, the answers taken (their window ticks), the messages, each
## member's zeal (% and the host tick it runs out).
func prayer_result() -> Dictionary:
	if prayer == null:
		return {}
	var zeal: Dictionary = {}
	for slot: int in s.slots():
		var sk: SkillState = s.members[slot].player.skills
		if sk.zealous():
			zeal[str(slot)] = [sk.zeal_pct, s.tick + sk.zeal_ticks]
	var last: Dictionary = {}
	if prayer.last != null:
		last = {"stopped": prayer.last.stopped, "why": prayer.last.why, "lit": prayer.last.lit,
			"participants": prayer.last.participants, "zeal": prayer.last.zeal_pct, "faith": prayer.last.faith,
			"lamps": NetPrayer.lamps_word(prayer.last.lamps)}
	return {"stats": prayer.stats, "prayers": prayer.prayers, "phase": Prayer.PHASE_NAMES[prayer.phase],
		"lamps": NetPrayer.lamps_word(prayer.lamps), "last": last, "refused": prayer_refusals, "answers": answer_ticks,
		"msgs": prayer_msgs_sent, "bytes": prayer_bytes_sent, "zeal": zeal, "tick": s.tick}
