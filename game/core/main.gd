class_name Main
extends Node2D
## Root of scenes/main.tscn, the run scene (M1 + M2a + M2b).
##
## Offline (no --host / --join): the world (world.tscn without its free camera), the local player
## (class from --class, Config.DEFAULT_CLASS without it) on spawn slot 0, with --dummies the other slice classes as
## static dummies on the next slots facing the altar (so all five signatures show; R92: never without the flag), and a
## PlayerCamera centred on the local player. M2a: the local player has `controls` on (mouse aim,
## hotbar use, body actions, actors/player.gd), the HUD shows its hotbar (ui/hud.gd) and a
## TargetMarker shows the aimed tile (world/target_marker.gd, between the ground and the entities).
## In a session (--host / --join, net/session.gd): no dummies; the session creates every player
## and hands over the local one, which the camera follows; it has `controls` on (mouse aim, target
## marker) and the session builds its frames. The HUD shows its inventory (a client's is the host's
## copy). When the session ends with --net-out (a test instance), or with a refusal or a failed join,
## the process quits with the session's code; a client that loses its host without --net-out plays
## on alone.
##
## Keys (PROVISIONAL, README "임시값"): WASD / arrows move (8 ways), mouse aims, left click uses
## the selected hotbar item, Q / E select the hotbar slot left / right, Tab shows the inventory,
## F picks up what lies on the target tile (M2b: a gatherable, else a drop).
## Development keys: F3 debug lines, F4 evening + altar light on / off, F5 give the debug kit, F6 play
## the next body action (offline; all eight, also magic and throw that no item plays yet), F7 drop
## the selected stack on the target tile (M2b).
## Offline, F / F7 / F5 / Q / E apply at once through the same rules the host uses
## (items/world_items.gd); in a session they become requests on the local player's next frame.
##
## M3a (offline): two maps, each its own GameWorld: the surface (World) and the first dungeon
## (Dungeon, added here, hidden until entered). F on the surface's dungeon entrance takes the local
## player to the dungeon's arrival point, F on the dungeon's exit stairs back to just south of the
## entrance (travel(): the player node moves into the other world, the camera, the marker and the
## darkness switch with it; the dummies stay on the surface). A pickaxe swing that lands
## (Player.action_impact) mines (items/mining.gd), a click with a torch places it (Player.
## place_requested). --start-map=dungeon starts in the dungeon (offline); offline, --bot drives the
## local player (net/net_bot.gd, for screenshots and tests).
## M3b (sessions): both maps exist here too. The host generates the dungeon like offline; a client
## adds an empty dungeon world that the session fills when the host sends it the map. F on the
## entrance or stairs is a TRAVEL request; the session moves the player and says so
## (NetSession.local_map_changed), and Main shows that map (the camera, the marker, the darkness).
## M4a (offline; a session has no enemy, damage or dash yet, M4b): each map has an Arena
## (combat/arena.gd: heretics, shots, the shrine, the spawner) and a CombatView drawing it; the arena of
## the map the local player is on steps every physics tick after the players. The local player starts
## with its class weapon in hotbar slot Config.START_WEAPON_SLOT + 1; Space dashes; a weapon's hit frame
## (Player.action_impact) attacks (Arena.player_attack), except a pickaxe aimed at a wall, which mines
## (Combat.is_mining_swing); dying drops the death bag (WorldItems.death_drop); the respawn puts the
## player back at the altar (spawn slot 0, the surface). Test flags (--test-at, --test-heretic,
## --test-down, --test-ally, --test-shrine-hp) set scenes up for screenshots and tests.
## M4b (sessions): the session owns the combat (net/session_host.gd: an arena and a view per map on the
## host; net/net_combat.gd on a client) and the death, bag and respawn of every player; Main draws the
## HUD of the local player as before. A client that loses its host and plays on alone gets offline
## arenas from then on (the host's heretics are gone with the host).
## M6a (offline; in a session crafting, drinking, throwing and effects stay off until M6b, M3a / M4a style):
## Tab next to a station (the alchemy table, items/crafting.gd, Config.STATION_REACH_TILES) opens the crafting
## panel (ui/crafting_panel.gd) with the inventory and makes the player stand (Player.ui_locked); W / S or the
## arrows pick a row, Space or Enter (or a click) crafts it, F, Tab or Esc closes it; walking away, going down or
## another map closes it too. Away from a station Tab shows the inventory as before. The alchemy table is
## placed like a torch (--give=alchemy_table, WorldItems.place with the bodies around). A potion's effect frame
## (Player.action_impact with a potion) drinks it (Potions.apply), a throw's release frame lets the bottle go
## into the arena (Arena.throw_potion); the skill key 1 throws (the herbalist's).
## M6b (sessions): the same keys. Tab next to a station on the local player's map opens the same panel (the
## station came with the world snapshot or an edit), a row crafted is a CRAFT request to the host (not
## predicted: the host's inventory comes back), drinking and throwing are frames the session sends (the
## client predicts the action, the host decides the effect); the alchemy table is placed like a torch, by the
## host. A bot's tab / craft in a session come here through NetSession.bot_ui.
## M5a (offline; M5c: a session's farms are the host's, net/session_host.gd): each map has a Farm (world/farm.gd), stepped every physics
## tick after the players (Config.FARM_RUNS_WITHOUT_PLAYERS: every map, the local player's or not); its edits go into
## the world. The hoe's landing frame tills the target tile, the watering can's waters it, the sickle aimed at a crop
## harvests it (Farming.is_harvest_swing; elsewhere it attacks as before), a click with seeds plants them (Player.
## place_requested, like the torch), a wild herb picked gives a seed (Config.SEEDS_PER_WILD_HERB). --test-field puts
## fields down at the start (screenshots, tests).
## M5b (offline; M5c: in a session the host does all of it): holy water's effect frame purifies the corrupted tiles around
## the target (Purify.pour); F with nothing to pick up on the target tile starts the paladin's purification channel when
## corruption is on or next to the feet tile (Purify.channel_refusal, Player.request_channel); a finished channel purifies
## around its tile (Purify.channel_done). F held Config.ALTAR_PICKUP_HOLD_TICKS on an altar tile picks the altar up
## (AltarMove; the player carries it: no light, no safe zone, nobody respawns meanwhile), a click puts it down where
## AltarMove.place_refusal allows (an AltarGhost shows where), and the carrier going down sets it down nearby
## (AltarMove.set_down_rect). Whatever follows the altar follows the world (GameWorld.altar_moved: the light; the arena
## syncs itself; the dummies stand on the new spawn slots).
## M5c (sessions): the local player farms, purifies and carries the altar with the same keys; the frames carry the
## requests (a seed's or holy water's USE, CHANNEL, ALTAR_LIFT, ALTAR_PLACE: net/session_host.gd) and the host decides.
## Main shows what this machine has: the channels' motes (_show_purify, from the players' states) and the ghost while
## the local player carries the altar (from the host's state).
## M7a (offline first; M7c below brings it to sessions): the workbench, the anvil and the relic bench are stations like
## the alchemy table (Tab next to one); the hand recipes open once one is unlocked (M7a: Tab away from every station;
## M7-fix: their own key C, toggle_hand, so Tab stays the walkable inventory). A weapon's hit frame attacks with
## its tier-1 damage (Gear.attack_damage) and wears it (Gear.wear_weapon); a click with armour selected puts it on (a
## click on the armour slot of the open inventory takes it off); a death wears what was on (Gear.in_use,
## wear_on_death). F at a storage chest opens the chest panel (ui/chest_panel.gd) with the inventory: a click moves a
## stack between them (Storage.store / take).
## M7b (offline first; M7c below brings it to sessions): a click with a build piece selected puts it on the target tile
## (Building.build: the stone wall, the door, the floor, the lantern post, cheaper in the altar's light); right-click takes
## a built piece down (Building.demolish, a piece back); F on a door opens or closes it (Building.toggle_door); the axe's
## landing frame chops the tree it is aimed
## at (Forest.chop: logs, the stump); every map has a Forest whose stumps grow back (step_forests, like the farms). A
## BuildGhost shows where the selected piece would go and whether it may. --test-build puts pieces down at the start.
## M7c (sessions): the same keys send requests the host decides (net/session_host.gd): a click with a station, the chest or a
## piece is a USE, right-click DEMOLISH, F on a door DOOR (SessionHost.attach_local_op), the armour click and the armour slot
## ARMOR, a click in the chest panel CHEST; F at a chest opens its panel here (NetSession.chest_wanted) on this machine's
## world, whose chest slots the host's edits keep; C opens the hand recipes (a CRAFT request; M7-fix: their own key).
## The build ghost is drawn from this machine's world (gold or red is this machine's answer; the host decides again).
## M8a (offline first; M8b below brings it to sessions): the merchant stands beside the altar on the surface (items/merchant.gd:
## Merchant.settle_edits when the world starts and each time the altar is put down; a prompt over him while the local player is
## next to him; M8: he looks at the local player within the open shop's reach, _show_merchant) and the shop is his (items/shop.gd: one stock for the world, its game clock stepped every physics tick). F aimed at
## him in reach opens the shop panel (ui/shop_panel.gd) with the inventory and the player stands: a click on an entry buys one, a
## click on an inventory slot sells one (shift: the whole stack), the move keys and Enter buy by keyboard, Tab / Esc / F close it;
## going down, another map or the merchant out of reach close it too. Money is an item (ItemDB.MONEY).
## M8b (sessions): the shop is the world's (WorldData.shop of the surface: offline Main puts one there, a session's comes from
## the host with the world). The host places and moves the merchant and keeps the stock; F at him opens the same panel on this
## machine (NetSession.shop_wanted), a click is a BUY / SELL request (not predicted: the host's inventory and stock edits come
## back; the panel marks at once the refusal this machine's own world foresees, as a hint, and sends the request anyway).
## M9a (offline first; a session's players and arenas keep it off until M9c, the herbalist's M6 throw goes on there as it was):
## the skill kit (combat/skills.gd). The local player and the allies have `skills_on` (keys 1 2 3 R, the class resources, the
## HUD's skill row) and the near-cursor pick chooses among the players on the local player's map (players_on); a skill's impact
## frame (Player.action_impact with the skill id) lands it (skill_impact: Skills.land on the map's arena), the herbalist's throw
## lands through potion_impact as before (a healing or buff potion following the ally it was thrown at). The arenas have
## `threat_on` (Arena: damage, heals and the taunt make threat; heretics go after the highest). Mining feeds the miner's
## endurance. An AllyMark rings the ally a heal or buff would go to now (Player.skill_aim_target).
## M9b (offline too): the weapon skills (key 2) and the signatures (key R) land through skill_impact the same way; a melee weapon
## skill's shrine edits go into the world, the strikes and zones they start live in the map's arena (stepped in step_combat).
## --test-resource fills the local player's meter (screenshots).
## M10a (offline first; M10b below brings it to sessions): the group prayer at the surface altar
## and meditation (items/prayer.gd, one Prayer for the surface, stepped every physics tick after the combat). An F press that
## nothing else took (pick_up: a way down, the merchant, a chest, a door, something to pick up, the paladin's channel) and that is
## let go within Config.PRAYER_TAP_MAX_TICKS is a tap (prayer_tap): in the circle it starts, joins, leaves or meditates (Prayer.tap);
## held longer it is no tap (it lifts the altar after ALTAR_PICKUP_HOLD_TICKS, which a prayer or a meditation under way blocks).
## A participant's move keys are its answers (Player.prayer_role); panels, skills, uses and the dash are refused while praying. A
## hit (Player.hurt) is the prayer's too (Prayer.on_hurt). _show_prayer draws it: the circle (PrayerView), the lamps on the altar
## (Altar.show_lamps), the marks over the heads (PrayerMark) and the local player's turn prompt on the HUD. --test-ally takes
## several classes and --test-pray scripts them (join, then answer each of their turns right, wrong, late or quit): one process
## shows a prayer of several.
## M10b (sessions): the same F; an untaken tap (FKey.press: this machine's world) in the circle, or while praying or
## meditating, is a PRAY request (prayer_tap), a participant's key on its turn an ANSWER (NetPrayer.attach, before the frame's
## other requests). The host's prayer (a client: its mirror, NetPrayer) is drawn by the same code (shown_prayer, show_prayer_from);
## a bot's `pray` comes through NetSession.bot_tap.
## M11a (offline first; M11c: a session's herd is the host's, net/session_host.gd): the surface's creatures (combat/creatures.gd):
## the surface arena holds the herd, so every attack path hits them (Arena.hit_creature); step_creatures runs it on the game clock,
## every map's tick like the farms, and puts a kill's drops into the world. The meat eats through potion_impact.
## --test-creature puts some beside the local player, --test-no-creatures stops the natural ones (screenshots, tests).
## M11b (offline first; M11c: a session's are the host's, net/session_host.gd): the world's collection (items/collection.gd: WorldData.collection, one object on
## both maps' data, put there with the arenas, ensure_combat), the rare zone (world/rare_zone.gd: the herd places it, GameWorld shows it),
## the snare (a click: Player.capture_on, Capture.refusal; the throw's start holds the creature, its impact frame takes it, capture_impact), the
## collection panel (K, toggle_collection: the player stands, a prayer refuses it, nothing pauses), the merchant's restock read through the
## world benefit (step_shop). step_creatures tells the collection what the players' inventories have seen and logs what it registered.
## M12a (offline first; a session's dungeon has no boss and its crafting refuses the altar upgrade until M12c): the world's progress
## (items/world_progress.gd: WorldData.progress, one object on both maps' data like the collection, ensure_combat) and the dungeon's boss
## fight (combat/boss_fight.gd: the dungeon arena's `boss`, made in ensure_combat; its relics come back as the arena's edits, its events
## print as EVENSONG_BOSS lines). The HUD's boss bar shows while the local player stands in its room and it is awake (_show_boss_bar).
## The relic bench's altar upgrade (Crafting, craft_row with the world's progress) raises the world's altar tier: the surface world rebuilds
## its light and its altar's picture (GameWorld.altar_tier_changed), the rules that read the safe zone follow it. --test-boss,
## 2-3 (● gameplay-design §7 R79): the raise to tier 2 also cleans the new light's land (the craft's edits, _altar_raised); every raise shows
## (GameWorld.show_altar_raise: here, on a session's host and on its clients) and the HUD says it (_on_altar_raised).
## --test-boss-hp, --test-boss-attack, --test-pillar-hits and --test-altar-tier set scenes up (screenshots, tests); the bot's aimboss,
## bossfight and waitboss read the boss through _bot_tick.
## M13a (offline; a session saves nothing until M13b, the flags refuse it): --world=<name> opens a saved world (core/world_save.gd) or makes
## it from the seed, --character=<name> plays a saved character (core/character_save.gd) or makes it with --class (open_saves, before
## anything is set up). A loaded world's maps replace the generated ones (GameWorld.load_data), the sims are set up on them as for a new
## world and then take their saved state (_apply_loaded: the arenas, the herd, the boss, the farms, the forests, the shop's clock, the
## prayers made, the deaths); the seed every stream reads is then the world's (world_seed()). A character's file fills the local player's
## inventory in spawn (its class is the file's: a new character's start weapon only on making it). Both are written on quit (_exit_tree),
## every Config.SAVE_AUTOSAVE_TICKS of play and on F9 (save_now), never with --no-save. Without either flag nothing changes and nothing
## is written. Tests set `save_flags` before adding a Main to the tree (the process's own flags stay the runner's).
## M13b (sessions): a host opens and makes its world like offline (open_saves before the session starts; the loaded maps into its worlds,
## NetSession.loaded for the session's sims) and plays its own character (NetSession.character); it writes both on quit and at the
## session's end, every Config.SAVE_AUTOSAVE_TICKS of its ticks, on F9 and when a client leaves (_on_client_left, capture_world from the
## session's sims). A client brings its character (NetSession.character: the sheet before its hello; a new one of --class: none) and writes it
## from the host's inventory messages: never before the first one (_character_live), then on leaving, at the session's end, on losing the
## host, every SAVE_AUTOSAVE_TICKS and on F9. A client never writes a world (the flags refuse --world with --join).

## M5-fix / M13a: why restore_altar put the altar back (its log line), unless the caller says another reason.
const WHY_RESTORED_HOST_LEFT: String = "the host went while it was carried"
## Feet offset (px) from the altar centre where --test-action-lineup puts the camera.
const TITLE_SCENE: String = "res://scenes/title.tscn"
const LINEUP_CENTER: Vector2i = Vector2i(0, 110)
const LINEUP_STEP: int = 56
## M10a (IMPL): where --test-ally puts each ally from the local player's feet, in order (the first is M4a's, 18 px east).
const ALLY_OFFSETS: Array[Vector2i] = [Vector2i(18, 0), Vector2i(-18, 0), Vector2i(36, 0), Vector2i(-36, 0), Vector2i(0, 20),
	Vector2i(18, 20), Vector2i(-18, 20), Vector2i(36, 20)]

var player: Player
var dummies: Array[Character] = []
## R92: the oak village's people on this machine (null: another world), the surface data they were made for, and this run's talks with them.
var folk: VillagerFolk
var visit: VillagerTalk.Visit
var hello: VillagerHello = VillagerHello.new()
var straw_word: StrawWord = StrawWord.new()
var _straw_shown: int = 0  # how many of the scarecrow's numbers (Straw.shown) the farmer has been asked about
var _folk_data: WorldData
var _folk_kind: int = Village.Kind.NONE
## R92 (_note_waiting_plots): the plots told of on day _plots_day, and how many looks running another one waited.
var _plots_told: Array[StringName] = []
var _plots_day: int = 0
var _plots_waited: int = 0
## M3a: the worlds by map id (offline: the surface and the dungeon; in a session the surface only),
## and the map the local player is on.
var worlds: Dictionary[int, GameWorld] = {}
var current_map: int = Config.MAP_SURFACE
## M3a: offline --bot (null without it).
var bot: NetBot
var hud: Hud
var pause_menu: PauseMenu
## 2-2: started by the start menu (TitleMenu.start_world): a refused start goes back to it instead of a blank screen.
var from_title: bool = false
var marker: TargetMarker
## M4a (offline): an arena and its view per map; players that are not the local one (--test-ally).
var arenas: Dictionary[int, Arena] = {}
var combat_views: Dictionary[int, CombatView] = {}
var allies: Array[Player] = []
var deaths: int = 0
var combat_on: bool = false
## M5a (offline): a farm per map.
var farms: Dictionary[int, Farm] = {}
var farming_on: bool = false
## M5b (offline): purification and moving the altar on; where the carried altar would go down; how many tiles were
## purified and how often the altar moved (logs, tests); players whose respawn waits for the altar (logged once).
var purify_on: bool = false
var ghost: AltarGhost
var purified: int = 0
var altar_moves: int = 0
var _respawn_waiting: Dictionary[int, bool] = {}
## loop 12-24 (a session): ticks the local player's respawn has been due. Past RESPAWN_LATE_TICKS (PROVISIONAL: longer than the host's answer
## takes) the altar is being carried (SessionHost._respawn waits for it), and the dead screen says so.
const RESPAWN_LATE_TICKS: int = 60
var _respawn_due: int = 0
var _gave: bool = false
## format-29: the recipe the character's file kept on the screen was put back, and what is to stay in the bag (once, _bind): from then on the
## screen's are what a save writes.
var _pin_restored: bool = false
var _debug_action: int = 0
## 2-1b: the hotbar slot X goes back to from the weapon (-1 = none yet).
var _last_tool_slot: int = -1
## M7b (offline): a forest per map (its trees' swings, its stumps' regrowth); the selected piece's ghost.
var forests: Dictionary[int, Forest] = {}
var trees_on: bool = false
var build_ghost: BuildGhost
## M8a (offline): the world's shop (its stock and clock), on; how often the merchant moved. M8b: `shop` is the surface world's
## (WorldData.shop, world_shop()); a session's is the host's and its stock comes with the snapshot and the edits.
var shop: Shop
var shop_on: bool = false
var merchant_moves: int = 0
## M9a (offline): the ring under the ally a heal or buff would go to; skills landed (logs, tests).
var ally_mark: AllyMark
## ● R116: the ring round the fallen friend a rose window put down now would get up.
var raise_mark: AllyMark
var skills_landed: int = 0
## M10a (offline): the surface altar's prayer and its circle; the F press waiting to be a tap (pressed, ticks held, taken by
## something else); the test allies' prayer scripts (--test-pray: ally node id -> letters) and the turns of theirs begun so far.
var prayer: Prayer
var prayer_on: bool = false
## Every choice skill is open to key 3 (offline, --test-choice; docs/design/combat.md §3). Without it the class's page opens them (_look_door).
var choice_on: bool = false
## A choice skill his page has opened to choose, not told of yet: that waits till he stands in the altar's light, where he can (_tell_more).
var _door_more: StringName = &""
var prayer_view: PrayerView
## Playtest 12-11 (_say_prayer): the prayer as its words were last said here: which Prayer, the number whose gather was said, the result
## said, and whether the local player was in it and was its cleric at the last look while it ran.
var _said_prayer: Prayer = null
var _said_number: int = 0
var _said_last: Prayer.Result = null
var _said_member: bool = false
var _said_cleric: bool = false
var _said_cleric_id: int = 0
## PROVISIONAL (playtest 12-11): a prayer's start or end is said only this many ticks after it (an older one came with a snapshot).
const PRAYER_SAID_TICKS: int = 60
## Playtest 12-11: the boss's blows counted at its last reset or death (by its BossFight's instance id: _log_boss says a reset only when
## blows landed since), whether this fight's first pillar was said (_log_boss), whether the saint's pool was (_show_boss_bar).
var _boss_hits_reset: Dictionary[int, int] = {}
var _pillar_said: bool = false
var _ward_said: bool = false
## 2-4c: in a session, whether the world's saint lay dead at the last look (-1 = not looked yet: _say_saint_fell).
var _saint_fell_seen: int = -1
var _f_down: bool = false
var _f_ticks: int = 0
var _f_consumed: bool = false
## 2-3 (_say_shut_out): the reach of the local player's last blow and until when (_ticks_run) it may still land; until when no pillar is spoken of.
var _blow_reach: float = 0.0
var _blow_until: int = 0
var _pillar_quiet_until: int = 0
var _ally_scripts: Dictionary[int, String] = {}
var _ally_turns: Dictionary[int, int] = {}
var _ally_turn_seen: Dictionary[int, int] = {}
## M13a (offline): the flags the saves read (null = this process's: tests set it before _ready), the store (null: nothing open), the open
## world's and character's names ("" = none), whether files are written (false with --no-save), the world loaded (null: generated now),
## the open character (its class and things; null: none open), the ticks of play the world has had and since the last save, the autosave
## period, whether the next write of each keeps the file there as its backup (false while that file did not load: the backup stays), and
## whether the start went through (a refused start writes nothing at quit).
var save_flags: CliOptions = null
var saves: SaveStore = null
var world_name: String = ""
var character_name: String = ""
var save_writes: bool = false
var loaded: WorldSave.Saved = null
var character: CharacterSave.Sheet = null
var world_ticks: int = 0
var autosave_ticks: int = Config.SAVE_AUTOSAVE_TICKS
var _since_save: int = 0
var _rotate_world: bool = true
var _rotate_character: bool = true
var _started: bool = false
var _quit_saved: bool = false
## perf [13]: the autosave's files are written by a WorkerThreadPool task (-1: none under way). The bytes are made here at the tick, as before;
## only SaveStore.write_together (its .tmp files, the note, the renames) runs beside the game. Every other save, the start's finish and
## quitting wait for it first (_join_save), so one save runs at a time and none is lost. What it reports is said when it is done (_end_save).
var _save_task: int = -1
## perf [11]: the hidden surface's village pieces are whole again (VillageView.rest); the merchant was set as seen from away (_show_merchant).
var _village_rested: bool = false
var _merchant_away: bool = false
var _save_err: String = ""
var _save_job: SaveJob = null


## perf [13]: what a save that runs beside the game says when it is done (_save_files' lines and the HUD's note).
class SaveJob:
	extends RefCounted
	var why: String = ""
	var what: PackedStringArray = []
	var parts: Array[SaveStore.Part] = []
	var world_too: bool = false
	var character_too: bool = false
	var t0: int = 0
	var main_ms: float = 0.0
	var ticks: int = 0
	var describe: String = ""
	var background: bool = false
	## R85 (사람이 정함): how long the background task took writing the files (ms; 0 written on the main thread).
	var write_ms: float = 0.0
## M13b: the local player's inventory holds the character as it counts (offline and a host: from the start; a session client: from the
## host's first inventory message on). Before that nothing of the character is written (a refused join leaves its file as it was).
var _character_live: bool = false
## M13 review: a client left (Config.SAVE_WHEN_CLIENT_LEAVES): the host writes the world once at its next tick, however many left in one;
## the world's progress (tier and boss) last seen (-1 = not yet: Config.SAVE_ON_PROGRESS) and a client's relics last seen
## (Config.SAVE_CLIENT_ON_RELIC); whether this Main handles the window's close button (the game's own main scene: request_close), whether
## it was pressed, and the physics ticks run (--test-close-after).
var _left_save_due: bool = false
var _progress_seen: int = -1
var _relics_seen: int = -1
## A client's: the calls of a boss his class has paid for and not been paid back (WorldProgress.paid; -1: not looked yet), and the ticks to the save after
## that changed: the money has gone, or the reward come, by then.
const CALL_SAVE_TICKS: int = 30
var _calls_owed: int = -1
var _call_save_in: int = 0
var _owns_close: bool = false
var _closing: bool = false
## The player was told that the save failed and leaves all the same (leave_unsaved).
var _leave_anyway: bool = false
var _ticks_run: int = 0
## 2-3: the surface's clock (● gameplay-design §3.1 R70 day and night): stepped every tick of play before the combat (the arenas read its
## night), it drives the surface's light (Lighting.show_daylight) and the HUD's mark; the world file keeps it. 2-4a: in a session it is
## NetSession.day: the host steps it (SessionHost), a client runs it by the host's word (SessionClient._run_clock), Main only shows it. The
## phase last logged (EVENSONG_DAY).
var day_clock: DayClock = DayClock.new()
var _day_phase_logged: int = -1
var _weather_logged: int = Weather.Kind.CLEAR
var _rain_said: bool = false
var _shelter: Shelter.State = Shelter.State.NONE
var _shelter_said: Dictionary[Shelter.State, bool] = {}  # what was told of this session
## The warm light of the shelter he rests in (HearthLight), and where it stands (INF: in none).
var _hearth: HearthLight = HearthLight.new()
var _hearth_at: Vector2 = Vector2.INF
## What came up on the surface this morning, for the morning's note.
var _grown: NamesKo.Grown = NamesKo.Grown.NONE
## The road's words by how the pilgrim's night stands, and how often (ticks) the road is looked at and the tiles for its lamps looked for again.
const ROAD_WORDS: Dictionary[Pilgrim.Night, String] = {Pilgrim.Night.DARK: NamesKo.ROAD_DARK, Pilgrim.Night.BARRED: NamesKo.ROAD_BARRED,
	Pilgrim.Night.LATE: NamesKo.ROAD_LATE, Pilgrim.Night.COMES: NamesKo.ROAD_COMES}
const ROAD_LOOK_TICKS: int = 30
const ROAD_TILES_TICKS: int = 300
## The pilgrims' road (PilgrimRoad, Pilgrim): this night's pilgrim, where lamps are wanted now (Road3D shows them), and what was
## last told of it.
var pilgrim: Pilgrim = Pilgrim.new()
var road_wanted: Array[Vector2i] = []
var _road_places: Array = []  # the places those are for
var _road_lit: Dictionary[Vector2i, bool] = {}  # its places, and whether a lamp stood by each when last looked
var _road_out: Dictionary[Vector2i, bool] = {}  # those whose lamp was put out by then (R124)
var lamp_night: LampNight = LampNight.new()
var _road_told: Vector2i = Vector2i(-1, Pilgrim.Night.NONE)  # the night's day and how it stood when last told of
var _thanked_in: WorldProgress = null  # the world whose pilgrim's thanks were last seen, those (WorldProgress.road), and the day of one still to be told of
var _thanked_for: int = 0
var _thanked_on: int = 0
var _paid_seen: int = 0  # Pilgrim.paid when last looked
var _guest_night: int = 0  # a guest: the day of the night the pilgrim is here, till it is known what he left (0: none; -day: a crystal, that night)
## IMPL: ticks a guest waits, once the pilgrim goes, for the word that a lamp was thanked for; none by then: he left silver.
const THANKS_LATE_TICKS: int = 60
var _ring_at: Vector2 = Vector2.INF  # the middle (px) of this morning's ring of mushrooms, till it is told of (INF: none)
var _kept_at: Vector2 = Vector2.INF  # and of the one herbs came up in (WildGrowth.kept)
var _flock_in: WorldProgress = null  # the world the flock of midday was last told of in, and on which of its days (_note_flock)
var _flock_told: int = 0
var _tales_new: Dictionary[StringName, Vector2] = {}  # what a villager's tale brought this morning (VillageTales), by whose it is, and where it stands
## A guest's (_look_for_morning): the day last seen here (0: none), whose things stood then and before the morning waited for, how long that is waited for
## still, and whether the map is yet to be looked at. IMPL: how long the morning's edits have to arrive (ticks).
const MORNING_WAIT_TICKS: int = 60
var _day_seen: int = 0
var _stood_seen: Array[StringName] = []
## And the bell tower's stage (Belfry) as he last saw it, and before the dawn he is to hear of.
var _stage_seen: int = 0
var _stage_stood: int = 0
var _morning_stood: Array[StringName] = []
var _morning_waits: int = 0
var _morning_look: bool = false
var _herbs_at: Vector2 = Vector2.INF  # herbs came up by the first dungeon's entrance (Morning.herbs_at): told of once a run
var _herbs_told: bool = false
var _reclaimed: Array[Vector2i] = []  # something came up on ground taken back (Morning.reclaimed)
var _deer_told: int = -1  # the day he was told of the deer (DeerHerd)
var _deer_at: Vector2 = Vector2.INF  # a session's guest: where the host said they are (NetProtocol.Note.DEER_PASS)
var _ring_due: bool = false  # a morning has come since: they are told of as soon as he is on the surface
var _star_said: int = -1
## The day of whose evening he was, or is still to be, told that many fall that night (_tell_shower).
var _shower_said: int = -1
## The captured creatures that live in the altar's light, on this machine's surface (step_beasts), and the data they were made for.
var beasts: VillageBeasts
var _beasts_data: WorldData
var _tracks: Array[RareTracks.Print] = []  # this morning's (step_tracks), and what they were laid for
var _tracks_for: Array = []
var _beasts_met: bool = false  # they were stepped once: whoever comes from then on is new
## The hare of the dungeon, or of the village it was brought to (step_hare).
var hare: LostHare = LostHare.new()
## The young deer that stayed behind (step_fawn).
var fawn: LostFawn = LostFawn.new()
## The hares of one morning in the farmer's field (step_field_hares).
var field_hares: FieldHares = FieldHares.new()
## The village dances this evening (Feast; step_folk), and the last day it was told of.
var feast: bool = false
var _feast_said: int = -1
## The local player in that dance (step_dance), and the last day one of the dancers spoke of it.
var along: DanceAlong = DanceAlong.new()
## Whose name shows in the village (_name_one).
var _named: HeadName = null
## PROVISIONAL: how long (ticks) the name of whom F was for stays once F is for nobody: as he walks past one the side he looks to turns, and for a few ticks
## it is on neither.
const F_NAME_TICKS: int = 10
var _f_who: StringName = &""  # the villager; empty: the creature
var _f_creature: VillageBeasts.Beast = null
var _f_left: int = 0
## The other players there, each worked out here from where he is drawn (by the id of his node): nothing of a hop is sent.
var _along_too: Dictionary[int, DanceAlong] = {}
var _along_said: int = -1
var _feast_wait: int = 0  # steps till the next look, at once after the surface was away
## The night's falling star (view3d/star3d.gd draws it).
var star: FallingStar = FallingStar.new()
## The many of one night of a world played alone, each that was told of with the way it fell, and how many lay there as that was last told (-1: not yet).
var shower: StarShower = StarShower.new()
## The fireflies that lead him one night of a world played alone (_note_fireflies), and the day they were told of.
var fireflies: FireflyNight = FireflyNight.new()
var _fireflies_told: int = -1
var _shower_ways: Dictionary[FallingStar, Vector2] = {}
var _shower_left: int = -1
## 2-3 (offline; 2-4a: a session's is its host's, SessionHost.spread): the corruption's slow spread on the surface (world/corruption_spread.gd), stepped every
## tick of play on either map (step_spread, like the farms); setup_spread puts the ash zones' small shrines down when the surface has none
## (a new world, a world saved before them). The surface's arena hits its shrines (Arena.spread). Whether the HUD said the corruption is
## creeping near the light yet (once a game).
var spread: CorruptionSpread = null
var _spread_noted: bool = false
var _spread_entrance_noted: bool = false

@onready var world: GameWorld = $World
@onready var camera: PlayerCamera = $Camera
@onready var net: NetSession = $Net


func _ready() -> void:
	Combat.look_from(null)
	Vow.wide = false
	ItemDB.set_trial((save_flags if save_flags != null else CliOptions.current()).test_thief)
	if world.data == null:
		world.generate(save_flags.world_seed if save_flags != null else CliOptions.current().world_seed)
	var options: CliOptions = CliOptions.current()
	if not options.errors.is_empty():
		return  # the Cli autoload reports the bad flags and quits
	if get_tree().current_scene == self:
		# M13 review: the game's own main scene (not a test's Main): the close button comes here first (request_close: a client leaves its
		# host, a downed player dies) and every way out of it quits.
		_owns_close = true
		get_tree().set_auto_accept_quit(false)
		Opening.at("Main is reached")
	hud = Hud.new()
	hud.ask_alone = nobody_to_raise
	hud.torch_tip = func() -> bool: return torches_thrown < TorchThrow.TIPS and TorchThrow.offered()
	add_child(hud)
	pause_menu = PauseMenu.new(self)  # 2-2: Esc
	add_child(pause_menu)
	Opening.at("hud, pause menu")
	View3D.low = pause_menu.settings.cheap()  # R101: a game started by flags too
	add_child(Pad.new(self))  # R89: the controller
	pause_menu.resumed.connect(hud.canvas.queue_redraw)  # the skill row shows the keys picked in 설정
	add_child(Sfx.new())  # 2-1a: sound effects (view only)
	add_child(SfxScene.new(self))  # 2-3: the prayer, the altar, nightfall, travel and refusals heard (view only)
	add_child(Feel.new())  # 2-1a: sparks, damage numbers, the shake and the hit pause (view only)
	Opening.at("sounds, pad, feel")
	if DisplayServer.get_name() != "headless":
		var picture: View3D = View3D.new(self)  # R96, R101: the game's picture
		add_child(picture)
		hud.friend_marks.eye = picture.on_screen
		hud.friend_marks.hung = picture.hung
		hud.shrine_name.eye = picture.on_screen
		hud.shrine_name.numbers = picture.numbers
		hud.shrine_name.him = func() -> Vector2: return player.sim_position if is_instance_valid(player) else Vector2.INF
		hud.shot_marks.eye = picture.on_screen
		Opening.at("View3D made")
	marker = TargetMarker.new()
	marker.name = &"TargetMarker"
	world.add_child(marker)
	world.move_child(marker, world.entities.get_index())
	ghost = AltarGhost.new()
	world.add_child(ghost)
	world.move_child(ghost, world.entities.get_index())  # M5b: where the carried altar would go
	build_ghost = BuildGhost.new()
	world.add_child(build_ghost)
	world.move_child(build_ghost, world.entities.get_index())  # M7b: where the selected build piece would go
	ally_mark = AllyMark.new()
	world.add_child(ally_mark)
	world.move_child(ally_mark, world.entities.get_index())  # M9a: who a heal or buff would go to
	raise_mark = AllyMark.new(true)
	world.add_child(raise_mark)
	world.move_child(raise_mark, world.entities.get_index())
	prayer_view = PrayerView.new()
	world.add_child(prayer_view)
	world.move_child(prayer_view, world.entities.get_index())  # M10a: the prayer circle (the surface's altar)
	world.altar_moved.connect(_on_altar_moved)
	world.altar_raised.connect(_on_altar_raised)  # 2-3: here or, in a session, by anyone
	worlds[Config.MAP_SURFACE] = world
	Opening.at("marks on the ground")
	var session_flags: CliOptions = save_flags if save_flags != null else options  # 2-4: --host / --join from the process or the start menu
	MapCam.asked = not session_flags.join and NewMap.turned([session_flags, options] as Array[CliOptions])  # a guest's is the host's (SessionClient.on_welcome)
	if session_flags.host or session_flags.join:
		if from_title and session_flags.join:
			add_child(JoinCover.new(self))  # 2-4: "접속 중…" until the host lets this player in
		if not open_saves(session_flags):
			return  # M13b: refused (logged): the process quits with the code
		var title_class: String = character.class_id if character != null else session_flags.class_id
		get_window().title = "Evensong (%s, %s)" % ["host" if session_flags.host else "client",
			title_class if not title_class.is_empty() else Config.DEFAULT_CLASS]
		net.local_player_ready.connect(_on_local_player_ready)
		net.client_left.connect(_on_client_left)  # M13b: the host writes the world when a client leaves
		net.bot_close.connect(request_close)  # M13 review, test only: a bot presses the window's close button
		net.local_map_changed.connect(_on_local_map_changed)
		net.ended.connect(_on_net_ended)
		net.bot_ui.connect(_on_bot_ui)  # M6b: a bot's tab / craft in a session
		net.chest_wanted.connect(open_chest)  # M7c: F at a chest opens its panel here
		net.request_made.connect(_on_request_made)  # 2-3: why the host will refuse it, as this machine sees it
		net.bot_gear.connect(_on_bot_gear)  # M7c: a bot's chest panel / armour slot clicks
		net.shop_wanted.connect(open_shop)  # M8b: F at the merchant opens his shop panel here
		net.bot_shop.connect(_on_bot_shop)  # M8b: a bot's shop panel clicks
		net.bot_tap.connect(_f_press)  # M10b: a bot's `pray` (F pressed and let go: a tap once it is let go)
		net.bot_collection.connect(toggle_collection)  # M11c: a bot's K
		net.spread_crept.connect(_note_spread)  # 2-4a: the corruption near the light
		net.day_broke.connect(take_morning)
		net.torch_let_go.connect(_on_torch_let_go)
		net.shrine_broken.connect(_note_broken)  # 2-4a: and where it stops
		net.room_changed.connect(_on_room_changed)  # playtest together-7 (v21): who came in, who left
		net.deeds_told.connect(_on_deeds_told)
		net.elite_counted.connect(func(kind: StringName) -> void: talents.count(kind))
		net.collection_grew.connect(_note_entry)  # loop 12-24
		net.choice_filled.connect(_on_choice_filled)
		net.choices_opened.connect(_tell_choices)
		net.told.connect(_on_told)
		net.fight_won.connect(_on_fight_won)
		net.tomb_won.connect(_on_tomb_won)
		net.death_bag.connect(_on_death_bag)  # playtest night-6 (v21): where the local player's bag fell
		_connect_shop_panel()
		if loaded != null:
			# M13b: the host's saved world (a client's --world is a flag error: the world is the host's).
			world.load_data(loaded.maps[Config.MAP_SURFACE])
			add_dungeon(false)
			worlds[Config.MAP_DUNGEON].load_data(loaded.maps[Config.MAP_DUNGEON])
			_restore_loaded_altar()  # before anyone stands on its spawn slots
		elif session_flags.host and not world_name.is_empty() and session_flags.world_seed != world.data.world_seed:
			world.generate(session_flags.world_seed)  # a new world of a test's own seed (save_flags), as offline
			add_dungeon(false)
			worlds[Config.MAP_DUNGEON].generate(session_flags.world_seed)
		else:
			add_dungeon(session_flags.host)  # the host makes the dungeon; a client gets it from the host
		if session_flags.host:
			_add_dungeon2()  # 2-4b: the host has the second dungeon too, as offline
			_add_dungeon3(session_flags)
		else:
			add_dungeon(false, Config.MAP_DUNGEON2)  # 2-4b: an empty world, filled by its map entry (as the first dungeon's)
			add_dungeon(false, Config.MAP_DUNGEON3)  # the same, whether this host has one or not
		for id: int in worlds:
			net.worlds[id] = worlds[id]
		net.character = character  # M13b: the host's own (its player), a client's (the sheet before its hello); null = a new one
		net.loaded = loaded
		net.day = day_clock  # 2-4a: the one clock this machine's light, HUD and arenas read
		net.pilgrim = pilgrim
		net.lamps = lamp_evening
		if loaded != null:
			world_ticks = loaded.ticks  # M13 review: the world's age goes on (offline: _apply_loaded)
		while not session_flags.test_join_when.is_empty() and not FileAccess.file_exists(session_flags.test_join_when):
			await get_tree().process_frame
		if session_flags.host:
			Combat.look_from(world.data)
			_look_through()
		net.start(world, session_flags)
		return
	if options.list_worlds or options.list_characters:
		return  # the Cli autoload lists the saves and quits
	var flags: CliOptions = save_flags if save_flags != null else options
	if not open_saves(flags):
		return  # refused (logged): the process quits with the code
	_alone = true
	Opening.at("saves opened")
	if loaded != null:
		world.load_data(loaded.maps[Config.MAP_SURFACE])  # M13a: the saved maps replace the generated ones
		add_dungeon(false)
		worlds[Config.MAP_DUNGEON].load_data(loaded.maps[Config.MAP_DUNGEON])
		_restore_loaded_altar()  # before the players stand on its spawn slots
	elif not world_name.is_empty() and flags.world_seed != world.data.world_seed:
		world.generate(flags.world_seed)  # M13a: a new world of a test's own seed (save_flags)
		add_dungeon(false)
		worlds[Config.MAP_DUNGEON].generate(flags.world_seed)
	else:
		add_dungeon()
	Combat.look_from(world.data)
	Vow.wide = DungeonSet.under(world.data).wide
	_look_through()
	_add_dungeon2()
	_add_dungeon3(flags)
	setup_spread(flags.spread_fast)  # 2-3: before anyone stands on the surface (a shrine put down now) and before the arenas (they hit its shrines)
	Opening.at("tomb, spread")
	var start_class: String = character.class_id if character != null else flags.class_id
	spawn(start_class if not start_class.is_empty() else Config.DEFAULT_CLASS)
	Opening.at("player")
	setup_combat()
	setup_farming()
	setup_forests()  # M7b
	purify_on = true  # M5b (offline; M5c: a session's is the host's)
	setup_prayer()  # M10a (offline; M10b: a session's is the host's, shown_prayer)
	_apply_loaded()  # M13a: the saved sims, before the test options (they go on top, like play)
	_apply_test_options(options)
	raise_village(true)  # R92: with everyone the world holds in place, before the merchant looks for his
	setup_shop()  # M8a. M8 review: after the test options, as a host does (the merchant's tile keeps off their pieces and bodies)
	Opening.at("farms to shop")
	_resume_place()  # R85
	if not options.bot.is_empty():
		bot = NetBot.new()
		bot.parse(options.bot)
		player.local_input = false
	_started = true
	_character_live = true
	_show_daylight()  # 2-3: the first frame at the clock's hour
	_note_backup()
	_note_undrawn()
	_begin_afresh()
	_write_new()  # M13a: a world or character made now is written at once
	Opening.at("daylight, first save")


## 2-3 (● R75): the second dungeon's world: the file's map, or (a new world, a file without one) the seed's. 2-4b: offline and on a host.
func _add_dungeon2() -> void:
	add_dungeon(false, Config.MAP_DUNGEON2)
	if loaded != null and loaded.maps.has(Config.MAP_DUNGEON2):
		worlds[Config.MAP_DUNGEON2].load_data(loaded.maps[Config.MAP_DUNGEON2])
	else:
		worlds[Config.MAP_DUNGEON2].generate(world.data.world_seed)
	var tomb_line: String = WorldRules.place_tomb(worlds[Config.MAP_DUNGEON2], loaded)
	if not tomb_line.is_empty():
		print(tomb_line)


## The third dungeon's, for a world that has one (WorldRules.has_third).
func _add_dungeon3(flags: CliOptions) -> void:
	if not WorldRules.has_third(world.data, loaded, flags):
		return
	add_dungeon(false, Config.MAP_DUNGEON3)
	if loaded != null and loaded.maps.has(Config.MAP_DUNGEON3):
		worlds[Config.MAP_DUNGEON3].load_data(loaded.maps[Config.MAP_DUNGEON3])
	else:
		worlds[Config.MAP_DUNGEON3].generate(world.data.world_seed)


## M3a: the dungeon's world (a second world.tscn, hidden until the local player goes down).
## `generate` false (M3b, a session client): no map yet; the session loads the host's dungeon into it.
## 2-3: `map` Config.MAP_DUNGEON2, MAP_DUNGEON3: the second dungeon's, the third's.
func add_dungeon(generate: bool = true, map: int = Config.MAP_DUNGEON) -> void:
	if worlds.has(map):
		return
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.name = &"Dungeon" if map == Config.MAP_DUNGEON else StringName("Dungeon%d" % map)
	w.map_id = map
	w.free_camera = false
	w.auto_generate = generate
	w.dungeons = DungeonSet.under(world.data)  # R112: a new map has wide ones
	w.visible = false
	w.cave_later = _alone
	add_child(w)
	if not generate:
		w.lighting.set_evening(not CliOptions.current().no_evening)
	move_child(w, world.get_index() + 1)
	w.wall_rang.connect(_on_wall_rang.bind(w))
	worlds[map] = w


## PROVISIONAL (IMPL): how long a tick may go on with a dungeon's flat picture (us). Both take 0.2 s in all.
const CAVES_USEC: int = 1000
## This world opened for one who plays alone.
var _alone: bool = false


## The flat pictures of the dungeons nobody has gone down to yet, a little each tick, but not while a foe is after somebody by the player. Whoever
## goes down before they are whole waits for the rest (GameWorld._notification).
func _draw_caves() -> void:
	if player.meal.foes:
		return
	for id: int in worlds:
		var w: GameWorld = _live_world(id)
		if w != null and w.cave != null and not w.visible and w.cave.draw_on(CAVES_USEC):
			return


## The first blow near the room in the rock of world `w` (BuriedRoom), its middle at `at`.
func _on_wall_rang(at: Vector2, w: GameWorld) -> void:
	if hud == null or player == null or w != current_world() or player.sim_position.distance_to(at) > BuriedRoom.RINGS_FAR:
		return
	Sfx.play(&"rocks_call", at, BuriedRoom.RINGS_LOWER)
	hud.note(NamesKo.WALL_RINGS, Config.NOTE_GOAL_MS)


## With --look=ma and no picture (headless) the keys and the words go by the map's camera all the same; else that is View3D's (_start).
func _look_through() -> void:
	if MapCam.asked and View3D.live == null and DisplayServer.get_name() == "headless":
		MapCam.now = MapCam.of(current_world().data)


## The world the local player is on.
func current_world() -> GameWorld:
	var w: GameWorld = worlds.get(current_map, world)
	return w


## M3a: shows map `to` (the other one hidden first: a hidden world's darkness does not apply) and
## moves the target marker into it.
func _show_map(to: int) -> void:
	_vow_told = 0
	_vow_here = false
	if not worlds.has(to):
		return
	for id: int in worlds:
		if id != to:
			worlds[id].visible = false
	var shown: CombatView = _combat_view_of(to)
	if shown != null and not worlds[to].visible:
		shown.catch_up(players_on(to))  # perf [2]: what its view skipped while hidden, drawn before it shows (its sounds only remember)
	worlds[to].visible = true
	current_map = to
	NamesKo.lava_here = to == Config.MAP_DUNGEON3
	_look_through()
	_hearth_at = Vector2.INF  # the room he rested in is on the other map: looked for anew
	var w: GameWorld = worlds[to]
	if marker.get_parent() != w:
		marker.get_parent().remove_child(marker)
		w.add_child(marker)
	w.move_child(marker, w.entities.get_index())
	marker.map_cells = w.data.size
	if build_ghost != null:
		if build_ghost.get_parent() != w:
			build_ghost.get_parent().remove_child(build_ghost)
			w.add_child(build_ghost)
		w.move_child(build_ghost, w.entities.get_index())  # M7b: the build ghost goes with the local player's map
		build_ghost.hide_ghost()
	for ring: AllyMark in [ally_mark, raise_mark] as Array[AllyMark]:
		if ring == null:
			continue
		if ring.get_parent() != w:
			ring.get_parent().remove_child(ring)
			w.add_child(ring)
		w.move_child(ring, w.entities.get_index())  # M9a: the ally rings go with the local player's map
		ring.show_for(null)


## The view of the fight on the map that is shown, whoever runs it: alone, as a session's host or as its guest. (combat_views has only the first.)
func combat_view_here() -> CombatView:
	if net != null and net.role == NetSession.Role.CLIENT:  # (who plays on alone after his host has gone still has a client, and no fight in it)
		var his: Variant = net.client.combat_view if net.client != null else null
		return his if is_instance_valid(his) else null
	return _combat_view_of(current_map)


## perf [2]: the CombatView that draws map `id` on this machine (offline Main's, a host's SessionHost's; a client's mirror is never hidden), or null.
func _combat_view_of(id: int) -> CombatView:
	var raw: Variant = null
	if net != null and net.role == NetSession.Role.HOST and net.host != null:
		raw = net.host.views.get(id, null)
	elif not _in_session():
		raw = combat_views.get(id, null)
	if raw == null or not is_instance_valid(raw):
		return null
	var v: CombatView = raw
	return v


## Audit 1211 #51: whether map `to` is here to walk into (a client that lost its host holds an empty world for a map it never received).
func _map_here(to: int) -> bool:
	return worlds.has(to) and worlds[to].data != null


## M3a: takes the local player to map `to` (offline): its arrival point there (the dungeon: south of
## the exit stairs; the surface: south of the entrance), facing south, its action stopped. Returns
## whether it went. M3-fix: a map with no data is refused (a session client that lost its host before
## the host ever sent it the dungeon plays on alone with an empty dungeon world).
func travel(to: int) -> bool:
	if player == null or to == current_map or _in_session():
		return false
	if not _map_here(to):
		print("EVENSONG_MAP travel refused to=%s: that map was never received" % Config.MAP_NAMES[to])
		return false
	if player.carrying_altar:
		print("EVENSONG_MAP travel refused to=%s: %s" % [Config.MAP_NAMES[to], AltarMove.WHY_CARRYING])  # M5b
		say_refused(AltarMove.WHY_CARRYING, "travel")
		return false
	var from: int = current_map
	var led: bool = from != Config.MAP_SURFACE and to == Config.MAP_SURFACE and world_progress() != null and hare.is_out()
	var with_him: bool = led and hare.goes_up(player.sim_position)
	_show_map(to)
	var w: GameWorld = worlds[to]
	player.get_parent().remove_child(player)
	w.entities.add_child(player)
	player.set_world(w.data, w.arrival_point(from))
	_follow(player)
	marker.refresh()
	print("EVENSONG_MAP travel to=%s feet=%d,%d" % [Config.MAP_NAMES[to], roundi(player.sim_position.x),
		roundi(player.sim_position.y)])
	_note_dark(to)  # playtest: guide
	if led:
		_hare_after_stairs(with_him)
	return true


func _physics_process(delta: float) -> void:
	_ticks_run += 1
	if _ticks_run == CliOptions.current().test_close_after:
		request_close()  # M13 review, test only: the window's close button, pressed now
	if player == null or not is_instance_valid(player):
		return
	_check_crafting()  # M6b: in a session too
	_show_prompt()  # 2-1a: in a session too (as this machine's world has it; the host decides)
	_guide_tick()  # playtest: guide (view only), in a session too
	hud.host_wait.show_wait(net.role == NetSession.Role.CLIENT and net.client != null and net.client.waits())
	_update_head_names()  # R84
	_update_trick_names()
	player.third_on = _in_session() or arenas.has(current_map) and arenas[current_map].third.on
	player.swat_on = _in_session() or arenas.has(current_map) and arenas[current_map].swat.ticks >= 0
	if world != null and world.village != null:
		if world.visible:
			world.village.show_behind(player.sim_position)  # view only: the building or oak he walks behind turns see-through
			_village_rested = false
		elif not _village_rested:
			_village_rested = world.village.rest()  # perf [11]: the hidden surface's pieces come back, then wait
	step_road()
	step_lamps()
	_note_thanks()
	_ring_bell()
	step_folk()  # R92: in a session too (each machine by the clock it has)
	if _ticks_run % ERRAND_TICKS == 0:
		_note_errands()
		_look_for_pot()
	step_dance()
	_note_ring()
	_note_flock()
	_note_fireflies()
	_look_for_shelter()
	_say_arrows()
	_tell_more()
	step_beasts()
	step_hare()
	step_fawn()
	step_field_hares()
	_name_one()
	step_tracks()
	NamesKo.throws_told = _in_session() or player.class_id() == Potions.HERB_CLASS
	NamesKo.road_on = _in_session() or arenas.has(Config.MAP_SURFACE) and arenas[Config.MAP_SURFACE].road_on
	if _in_session():
		_show_altar_ghost(player)  # M5c: where the carried altar would go down (the host decides)
		_show_purify()  # M5c: the channels under way, from the players' states
		_show_build_ghost()  # M7c: from this machine's world (the host decides)
		_redraw_chest()  # M7c: the host's chest slot edits change an open panel
		_redraw_shop()  # M8b: the host's shop stock edits change an open panel
		_show_merchant()  # M8b (M8: and which way he looks)
		_show_rings()  # M9c: as this machine sees the players
		_track_f_tap()  # M10a. M10b: a tap at the altar is a PRAY request (the host decides)
		_show_prayer()  # M10b: the host's prayer (a client: its mirror)
		_show_boss_bar()  # M12c: the host's fight (a client: its mirror)
		_watch_boss(boss_fight())  # playtest 12-11: back home whole, the first pillar (offline: _log_boss)
		_watch_vow_in_session(boss_fight())
		_rest_vow(boss_fight())
		_say_saint_fell()  # 2-4c (playtest 12-11: and the leader's)
		if net.role == NetSession.Role.HOST or net.client != null and net.client.hour != null:
			_show_daylight()  # 2-4a: the session's hour (a client's: from the host's first world message on)
			_look_for_morning()
			_look_for_deer()
			_await_hone()
			_await_hand()
			_note_served()
			_note_shares()
		_say_shut_out()  # 2-3
		_note_lifted()  # playtest start-3: the host lifts the altar
		_show_torches()
		_watch_respawn()  # playtest night-6: the respawn says where the bag lies
		_tick_session_saves()  # M13b: the host's world age and autosave; a client's character from the host's first inventory on
		return
	if bot != null:
		_bot_tick(delta)
	if CliOptions.current().test_dance and player.data == world.data:
		var way: Vector2i = DanceAlong.steer(day_clock.ticks, player.sim_position, world.data.altar_center_px()) if feast else Vector2i.ZERO
		player.tick_controls(way, player.sim_position, false, false, false, delta)
	_track_f_tap()  # M10a: an F press let go soon enough that nothing took is the prayer's tap
	for map: int in worlds:
		Vitals.hurry_alone(players_on(map))  # R82 (night-7): nobody up on the map (offline: the dummies never count), a shorter wait down
	step_altar_hold(player)
	_step_torch()
	step_day()  # 2-3: before the combat (the surface's arena reads the night)
	step_combat(delta)
	step_creatures()  # M11a: after the combat (its kills' drops lie down this tick), on the game clock
	check_carriers()  # M5-fix: after the combat, like the host (SessionHost.tick: arenas, then _check_carriers)
	step_prayer()  # M10a: after the combat (a hit this tick is the prayer's), before the views
	step_spread()  # 2-3: on the game clock, either map (before the farms: they read the corruption this tick left)
	step_farms()
	step_forests()  # M7b
	step_dusts()  # R89
	step_shop()  # M8a
	if _ticks_run % Village.RAISE_RETRY_TICKS == 0:
		raise_village()  # R92
	_show_purify()
	_show_build_ghost()  # M7b
	_show_merchant()  # M8a (M8: and which way he looks)
	_show_rings()
	_show_boss_bar()  # M12a
	_say_shut_out()  # 2-3
	_tick_saves()  # M13a: the world's age, the autosave
	_draw_caves()


## What bot `b` may know before its step: the foes, the prey, the boss, the friends down, the prayer.
func tell_bot(b: NetBot) -> void:
	b.foes.clear()
	if ensure_combat(current_map):
		for h: HereticSim in arenas[current_map].heretics:
			if h.alive():
				b.foes.append(h.pos)
		b.prey.clear()  # M11a: aimprey, hunt, waitprey
		b.rare.clear()  # M11b: huntrare, snare
		b.rare_ready.clear()
		for c: CreatureSim in arenas[current_map].hunted():
			if c.alive():
				b.prey.append(Creatures.aim_point(c))
				if c.rare():
					b.rare.append(Creatures.aim_point(c))
					b.rare_ready.append(c.can_be_taken())
		var f: BossFight = arenas[current_map].boss  # M12a: aimboss, bossfight, waitboss
		b.boss_state = boss_state_of(f)
		b.boss_aim = null
		if f != null and f.sim != null and f.sim.alive():
			b.boss_aim = f.aim_point()
	b.life = player.vitals.life
	b.day_phase = day_clock.phase()  # 2-4a: waittime
	b.downed.clear()
	for p: Player in players_on(current_map):
		if p.vitals.life == Vitals.Life.DOWN:
			b.downed.append(p.sim_position)
	b.world = player.data  # M5c: waitfield
	if prayer != null:
		# M10a: the prayer as this machine has it (answer:auto, waitturn, waitprayer).
		var pid: int = player.get_instance_id()
		b.prayer_phase = prayer.phase
		b.prayer_member = prayer.is_member(pid)
		b.prayer_dir = prayer.prompt_for(pid)
		b.prayer_window = prayer.turn_ticks + 1 if b.prayer_dir >= 0 else 0


func _bot_tick(delta: float) -> void:
	tell_bot(bot)
	var a: NetBot.Action = bot.step(player.sim_position)
	if a.f_tap:
		_f_press()  # M10a: F pressed this tick and let go (the bot holds nothing): a tap once tick_controls ran
	if a.tab:
		toggle_tab()  # M6a
	if a.collection:
		toggle_collection()  # M11b
	var row: int = bot_row(a.craft_row, a.craft)
	if row >= 0:
		craft_row(row)
	if a.store_slot >= 0:
		chest_store(a.store_slot)  # M7a
	if a.take_slot >= 0:
		chest_take(a.take_slot)
	if a.unequip:
		unequip_armor()
	if a.buy_entry >= 0:
		shop_buy(a.buy_entry)  # M8a
	if a.sell_slot >= 0:
		shop_sell(a.sell_slot, a.sell_all)
	if a.demolish:
		demolish()  # M7b: right-click
	if a.heretic != null and ensure_combat(current_map):
		var hc: Vector2i = a.heretic
		arenas[current_map].spawn_heretic(Arena.spawn_feet(hc), a.heretic_kind, a.heretic_elite)  # M7c, test only (bot "heretic")
	if not a.creature.is_empty() and ensure_combat(current_map) and arenas[current_map].herd != null:
		var bot_feet: Vector2 = Arena.spawn_feet(a.creature_cell)  # M11a, test only (bot "creature")
		if a.creature_pct > 0:
			arenas[current_map].herd.put_resting(a.creature, bot_feet, a.creature_pct)
		else:
			arenas[current_map].herd.spawn(a.creature, bot_feet)
	player.tick_controls(a.dir, a.mouse, a.aiming, a.use_pressed, a.use_held, delta, a.dash, a.interact, a.skill,
		a.skill_slot)
	if a.op == null:
		return
	match a.op.op:
		NetProtocol.Op.PICKUP:
			pick_up()
		NetProtocol.Op.SELECT:
			player.inventory.select(a.op.slot)
		NetProtocol.Op.DROP:
			drop_selected()
		NetProtocol.Op.GIVE:
			WorldItems.give(player.inventory, a.op.item_index, a.op.count, a.op.grade)


## (Re)creates the local player and the dummies for a local class (offline).
func spawn(local_class: String) -> void:
	var old: Array[Node2D] = []
	old.append_array(dummies)
	if player != null:
		old.append(player)
	for node: Node2D in old:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.free()
	dummies.clear()
	if current_map != Config.MAP_SURFACE:
		_show_map(Config.MAP_SURFACE)
	player = Player.new()
	player.name = &"LocalPlayer"
	player.controls = true
	player.potions_on = true  # M6a: offline only until M6b
	player.heal_key_on = true
	player.farming_on = true  # M5a (M5c: a session's local player too, _on_local_player_ready)
	player.purify_on = true  # M5b (M5c: likewise)
	player.drawing.follow = _draw_follow()
	player.gear_on = true  # M7a (M7c: a session's local player too)
	player.setup(world.data, local_class, world.spawn_point(0), Config.SPAWN_FACING)
	give_start_weapon(player, true)  # playtest start-1: in hand
	give_start_torches(player)  # R82 (dungeon1-9)
	if character != null and character.class_id == local_class:
		character.to_inventory(player.inventory)  # M13a: the saved character's things (its start weapon only when it was made)
		player.vitals.hp = character.hp  # R82 (p2-base-q2): the HP it left with (it still comes back at the altar)
		player.entered()
		_take_loaded_bag()
	_apply_colors(player)  # 2-2
	_connect_gear(player)
	_connect_skills(player)  # M9a (offline; M9c: sessions)
	player.action_started.connect(_on_action_started)
	player.action_impact.connect(_on_action_impact)
	player.place_requested.connect(_on_place_requested)
	player.potion_refused.connect(_on_potion_refused)
	player.died.connect(_on_died.bind(player))
	player.respawn_due.connect(_on_respawn_due.bind(player))
	player.hurt.connect(_on_hurt.bind(player))
	_connect_purify(player)
	_connect_capture(player)  # M11b
	world.entities.add_child(player)
	# R82 (start-6), R92 (사람이 정함): nobody stands at the start; tests and screenshots ask for the dummies (--dummies).
	var with_dummies: bool = CliOptions.current().dummies
	var slot: int = 1
	for class_id: String in Config.CLASSES:
		if class_id == local_class or not with_dummies:
			continue
		var dummy: Character = Character.new()
		dummy.name = StringName("Dummy_%s" % class_id)
		dummy.class_id = class_id
		dummy.position = world.spawn_point(slot)
		dummy.direction = RigData.facing_toward(dummy.position, world.data.altar_center_px()) as RigData.Dir
		world.entities.add_child(dummy)
		dummies.append(dummy)
		slot += 1
	_follow(player)
	_bind(player)


## R85 (사람이 정함): a saved character left up in a dungeon of this world starts at that dungeon's arrival point (travel: as if it had
## just walked in), when the dungeon is open to it (the second, the third: its seal broken). Else at the altar as before.
## A world made now has no place to come back to, whatever world of its name the character left before (one deleted in the menu).
func _resume_place() -> void:
	if loaded == null or character == null or world_name.is_empty() or character.place_world != world_name or player == null:
		return
	var to: int = character.place_map
	if to == Config.MAP_SURFACE or not worlds.has(to) or not world.data.open_to(to):
		return
	travel(to)
	_waits_told = false


## 2-2: the local player's body colours: the saved character's, else (a new one) the flags' (--hair / --outfit, the menu's choice). 2-4a: the
## same ones a session sends for everyone else's screen (NetSession.local_look); the others' come with them (NetSession.add_member).
func _apply_colors(p: Player) -> void:
	var flags: CliOptions = save_flags if save_flags != null else CliOptions.current()
	if character != null:
		p.character.set_colors(character.hair, character.outfit)
	else:
		p.character.set_colors(flags.hair, flags.outfit)


func _follow(target: Player) -> void:
	camera.target = target
	camera.bounds = current_world().map_rect_px()
	camera.make_current()
	camera.follow()


## Points the HUD and the target marker at the local player; the first time, gives the --give items
## (offline and as the host: at once; a session client asks the host for them).
func _bind(p: Player) -> void:
	if hud == null:
		return
	p.controls = true
	hud.bind(p.inventory)
	hud.bind_player(p)
	if not _pin_restored:
		_pin_restored = true  # format-29: before the first save, which writes what the screen keeps
		if character != null and character.class_id == p.class_id() and not character.pinned.is_empty():
			hud.pin_saved(Crafting.recipe(character.pinned))
		if character != null:
			hud.chest.stays = character.stays.duplicate()
			hud.chest.suit = character.suit.copy()
			hud.chest.loadout = character.loadout.copy()
			vow = character.vow.copy()
			talents = character.talents.copy()
		hud.vow = vow
	marker.player = p
	marker.map_cells = current_world().data.size
	marker.refresh()
	if not _gave:
		_gave = true
		if CliOptions.current().test_pause and pause_menu != null:
			get_tree().create_timer(0.3).timeout.connect(pause_menu.open)  # QA 12-15: the pause menu in a screenshot, offline or in a session, once the 3D picture is there
		for entry: Array in CliOptions.current().give:
			var id: StringName = entry[0]
			var count: int = entry[1]
			var grade: int = entry[2]
			if net.role == NetSession.Role.CLIENT:
				for f: NetProtocol.InputFrame in give_requests(ItemDB.index_of(id), count, ItemDB.normalize_grade(id, grade)):
					net.queue_op(f)
			else:
				p.inventory.add(id, count, grade)


func _draw_follow() -> DrawAim.Follow:
	var said: int = save_flags.test_draw if save_flags != null and save_flags.test_draw >= 0 else CliOptions.current().test_draw
	return (said if said >= 0 else DrawAim.FOLLOWS) as DrawAim.Follow


## The session's local player. Its action / place signals go to the offline handlers, which do nothing
## while in the session (the host decides) but make mining and torches work after continue_offline
## (M3-fix: before, only spawn() connected them, so a client that lost its host could not mine).
func _on_local_player_ready(p: Player) -> void:
	player = p
	Vow.wide = DungeonSet.under(world.data).wide  # a guest has the host's surface by now
	_look_through()  # a guest knows only now
	p.potions_on = true  # M6b: drinking and throwing in sessions (the host decides the effect)
	p.heal_key_on = true
	p.farming_on = true  # M5c: farming, purifying and carrying the altar in sessions (the host decides the result)
	p.purify_on = true
	p.drawing.follow = _draw_follow()
	p.gear_on = true  # M7c: the armour click is an ARMOR request (the host puts it on, wears it, sends its durability)
	for pair: Array in [[p.action_started, _on_action_started], [p.action_impact, _on_action_impact],
			[p.place_requested, _on_place_requested], [p.potion_refused, _on_potion_refused],
			[p.purify_refused, _on_purify_refused], [p.channel_done, _on_channel_done]]:  # 2-3: holy water refused on this machine, as offline
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if not sig.is_connected(handler):
			sig.connect(handler)
	_follow(p)
	_bind(p)
	_apply_colors(p)  # 2-2
	_connect_gear(p)  # M7c
	_connect_skills(p)  # M9c: the skill keys, the near-cursor pick over the players on its map as this machine has them
	if not p.capture_refused.is_connected(_on_capture_refused):
		p.capture_refused.connect(_on_capture_refused)  # M11c: a click this machine refused (the session set capture_on and the herd)
	if not _started:
		# M13b: the session is under way. The host's player holds its character now (SessionHost.on_opened) and the world is its own: a
		# name made now is written at once. A client's player holds nothing of its own until the host's first inventory message
		# (_tick_session_saves): its character is written only from then on.
		_started = true
		_note_backup()
		_note_undrawn()
		if net.is_host():
			_character_live = true
			_take_loaded_bag()  # loop 12-24: before the first write, which would drop it
			_write_new()


## M3b: the session put the local player on map `map_id`: show it, the camera and the marker with it.
func _on_local_map_changed(map_id: int) -> void:
	var leaves: bool = current_map == Config.MAP_SURFACE and map_id != Config.MAP_SURFACE
	_show_map(map_id)
	if player == null:
		return
	if leaves:
		hud.chest.loadout.went_down(player.inventory)
	_follow(player)
	marker.refresh()
	print("EVENSONG_MAP travel to=%s feet=%d,%d" % [Config.MAP_NAMES[map_id], roundi(player.sim_position.x),
		roundi(player.sim_position.y)])
	_note_dark(map_id)  # playtest: guide


func _unhandled_input(event: InputEvent) -> void:
	if player == null or not is_instance_valid(player):
		return
	if pause_menu != null and pause_menu.is_open():
		return  # 2-2: in a session the game runs on under the menu, but its keys do not
	if crafting_open():
		_crafting_input(event)
		return
	if chest_open():
		_chest_input(event)  # M7a
		return
	if shop_open():
		_shop_input(event)  # M8a
		return
	if collection_open():
		_collection_input(event)  # M11b
		return
	if event.is_action_pressed(&"hotbar_prev"):
		select_hotbar(-1)
	elif event.is_action_pressed(&"hotbar_next"):
		select_hotbar(1)
	elif event.is_action_pressed(&"hotbar_swap"):
		swap_hotbar()  # 2-1b
	elif event.is_action_pressed(&"toggle_inventory"):
		toggle_tab()
	elif event.is_action_pressed(&"craft_hand"):
		toggle_hand()  # M7-fix
	elif event.is_action_pressed(&"collection"):
		toggle_collection()  # M11b
	elif event.is_action_pressed(&"interact"):
		_f_press()  # M10a: pick_up now; let go soon and untaken it is the prayer's tap (_track_f_tap)
	elif event.is_action_pressed(&"drop"):
		drop_selected(event is InputEventWithModifiers and (event as InputEventWithModifiers).shift_pressed)  # R83: G, Shift+G half
	elif event.is_action_pressed(&"debug_give"):
		give_debug_kit()
	elif event.is_action_pressed(&"debug_action"):
		debug_next_action()
	elif event.is_action_pressed(&"demolish") and not (event is InputEventMouseButton and hud != null
			and hud.over_bag((hud.canvas.make_input_local(event) as InputEventMouseButton).position)):
		demolish()  # M7b: right-click takes a built piece down (playtest 12-11: not a click on the open bag, which is the bag's)
	elif event.is_action_pressed(&"save_now"):
		save_now("key")  # M13a: F9 (PROVISIONAL README "M13a 키")
	elif event.is_action_pressed(&"ui_cancel") and hud != null and hud.open:
		get_viewport().set_input_as_handled()
		hud.set_open(false)  # the Tab inventory closes on Esc like the panels
	elif event.is_action_pressed(&"ui_cancel") and pause_menu != null and not pause_menu.is_open():
		get_viewport().set_input_as_handled()
		pause_menu.open()  # 2-2: the pause menu (no panel was open: each closes on Esc itself)


## 2-3: tells the local player why its key or click did nothing (NamesKo.refusal; `what` where one reason needs other words; `knock`: heard
## too, not for a tool's swing or a blow, which is heard itself). The log lines stay as they are.
func say_refused(why: String, what: String = "", knock: bool = true) -> void:
	if hud != null and not why.is_empty():
		hud.refuse(NamesKo.refusal(why, what, player != null and is_instance_valid(player) and Village.has_green(Village.kind_of(player.data))), knock)


## 2-3: the local player's request `f` goes to the host (NetSession.request_made): what this machine's world says against it is told at
## once (RequestHint); the host decides.
func _on_request_made(f: NetProtocol.InputFrame) -> void:
	if player == null or not is_instance_valid(player) or hud == null:
		return
	var h: Hammer = hud.crafting.hammer
	if f.op == NetProtocol.Op.CRAFT and not f.blow and h != null and h.recipe == Crafting.recipe_at(f.recipe):
		h.ticks = 0  # it went out only now: the host counts from this frame
	if f.op == NetProtocol.Op.CHANNEL and _downed_beside(player):
		return  # as _on_purify_refused
	var a: RequestHint.Around = RequestHint.Around.new()
	a.kept = _slots_kept()
	if RequestHint.needs_bodies(f):
		a.players = _other_players()
		a.heretics = heretics_on(current_map)
		a.bodies = altar_bodies(current_map) if f.op == NetProtocol.Op.ALTAR_PLACE else _other_bodies()
	a.party = players_on(current_map)
	a.prayer = shown_prayer()
	a.progress = world_progress()
	a.surface = _altar_ground()
	a.fight = arena_here()
	var r: PackedStringArray = RequestHint.refused(player, f, a)
	if (f.op == NetProtocol.Op.PICKUP and r[0].is_empty()) or (f.op == NetProtocol.Op.DROP and not r[0].is_empty()):
		_halves_until = 0  # _half_sent: what it counted on does not come, or more lies in the bag again
	if r[1] == "pickup" and r[0] in [WorldItems.WHY_NOTHING, WorldItems.WHY_OUTSIDE] and _f_elsewhere(player, f.cell):
		return
	if r[1] == "pickup" and r[0] == WorldItems.WHY_NOTHING:
		var here: String = nothing_here(player, f.cell)  # playtest (start-4, craft-1, night-11) in a session too: what this tile is
		if not here.is_empty():
			hud.refuse(here)
			return
	say_refused(r[0], r[1], f.op != NetProtocol.Op.USE or f.anim < 0)


## In a session: the local player's bottle, dust or (`slot` >= 0) skill did nothing where it was to work, and why (SessionHost._say_late; "": a reason this
## build does not know).
func _say_came_to_nothing(why: String, slot: int) -> void:
	if slot >= 0 and slot < SkillState.SLOT_COUNT:
		player._refuse_skill(slot, Skills.slot_skill(player, slot), why if not why.is_empty() else NamesKo.REFUSED_ANY)
	else:
		say_refused_text(NamesKo.REFUSED_ANY if why.is_empty() else NamesKo.refusal(why, "", Village.has_green(Village.kind_of(player.data))))


## The surface, for the upgrade that needs the altar standing on it (Crafting.refusal). A guest in a dungeon hears nothing of the surface: his copy
## has the altar as it was when he left, so there it is asked whether anybody carries it (the states tell of everyone, wherever they are).
func _altar_ground() -> WorldData:
	if world == null or net == null or net.role != NetSession.Role.CLIENT or player == null or player.data == null or player.data.map_id == Config.MAP_SURFACE:
		return world.data if world != null else null
	if _altar_known == null:
		_altar_known = WorldData.new(Vector2i(8, 8))
	_altar_known.altar_rect = Rect2i(0, 0, 3, 3)
	_altar_known.set_value(WorldData.Layer.PLACEABLE, Vector2i(4, 0), WorldData.PLACEABLE_ENTRANCE3 if SurfaceGen.entrance3_rect(world.data).has_area() else WorldData.PLACEABLE_NONE)
	for m: NetMember in net.members.values():
		if m.player != null and is_instance_valid(m.player) and m.player.carrying_altar:
			_altar_known.altar_rect = Rect2i()
	return _altar_known


var _altar_known: WorldData = null  # _altar_ground's answer: nothing but an altar that stands, or none, and whether there is a third way down (the raise's card)


## 2-3: whether F with nothing to pick up on tile `c` means something else for player `p` (let go it is the prayer's tap, held it lifts
## the altar or revives; a purification that runs goes on): nothing is said then.
func _f_elsewhere(p: Player, c: Vector2i) -> bool:
	return p.carrying_altar or p.channel_tick > 0 or AltarMove.is_altar_cell(p.data, c) or Prayer.in_circle(p.data, p.sim_position) or _downed_beside(p)


## 2-3: the local player's blow met what only another class may hurt (RequestHint.shut_out): says whose it is, the same offline, on a host and
## on a client.
func _say_shut_out() -> void:
	var reach: float = RequestHint.blow_reach(player)
	if reach > 0.0:
		_blow_reach = reach
		_blow_until = _ticks_run + RequestHint.BLOW_TICKS
	if _ticks_run >= _blow_until:
		return
	var r: PackedStringArray = RequestHint.shut_out(player, player.herd_here(), boss_fight(), _blow_reach)
	if r[0].is_empty():
		return
	_blow_until = 0
	if r[1] == "pillar":
		if _ticks_run < _pillar_quiet_until:
			return
		_pillar_quiet_until = _ticks_run + RequestHint.PILLAR_AGAIN_TICKS
	say_refused(r[0], r[1], false)


## 2-3: F held past a tap on the altar that will not lift it: says why (a prayer under way, the class).
func _say_lift_refused() -> void:
	if player.carrying_altar or player.prayer_role != Prayer.Role.NONE or player.data == null \
			or not AltarMove.is_altar_cell(player.data, player.aim_cell) or _downed_beside(player):  # the hold raises the one down there
		return
	var pr: Prayer = shown_prayer()
	say_refused(pr.lift_refusal() if pr != null and pr.data == player.data and pr.blocks_lift() else AltarMove.pickup_refusal(player.data,
		player.class_id(), player.sim_position, player.aim_cell))


func _in_session() -> bool:
	return net.role != NetSession.Role.OFFLINE


## A request frame (op and fields only) for NetSession.queue_op.
static func request(op: int, slot: int = 0, count: int = 0) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	f.op = op
	f.slot = slot
	f.count = count
	return f


static func give_request(item_index: int, count: int, grade: int) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = request(NetProtocol.Op.GIVE, 0, count)
	f.item_index = item_index
	f.grade = maxi(grade, 0)
	return f


## A give of `count` as requests of at most WorldItems.GIVE_COUNT_MAX each (the wire count is one
## byte: --give=stone_a:300 on a client is 255 + 45, as offline and on the host).
static func give_requests(item_index: int, count: int, grade: int) -> Array[NetProtocol.InputFrame]:
	var out: Array[NetProtocol.InputFrame] = []
	var left: int = count
	while left > 0:
		var n: int = mini(left, WorldItems.GIVE_COUNT_MAX)
		out.append(give_request(item_index, n, grade))
		left -= n
	return out


## Q / E: the hotbar slot left / right (wrapping).
func select_hotbar(step: int) -> void:
	_select_slot(posmod(player.inventory.selected + step, player.inventory.hotbar_size))
	hud.turned()


## 2-1b (gameplay-design §1 ●, R58): X = the weapon <-> the last other thing held. Holding something else it goes to the weapon
## (remembering that slot); holding the weapon it goes back to the remembered slot. Nothing to swap to: nothing happens.
## ● R124: the weapon in hand, aimed at a tree, an ore or a ripe crop, it goes to the tool that is for (RightTool). He has none in the hotbar: to the last thing held
## as ever (○: fighting beside a tree at night he wants his torch), and only where X would do nothing does a line say what is missing. Nor to a broken one of that kind.
func swap_hotbar() -> void:
	var inv: Inventory = player.inventory
	_mark_tool()
	var to: int = swap_slot(inv, player.class_id(), _last_tool_slot)
	if inv.selected == weapon_slot(inv, player.class_id()):
		var tool: StringName = RightTool.wanted(player.data, player.sim_position, player.class_id(), player.aim_cell)
		if not tool.is_empty() and tool != Gear.base(inv.selected_stack().id):
			var there: int = RightTool.slot_of(inv, tool)
			if there < 0 and (to < 0 or Gear.base(inv.stack_at(to).id) == tool):
				say_refused_text(NamesKo.no_tool(tool, RightTool.lack(inv, tool)))
				return
			to = there if there >= 0 else to
	if to >= 0:
		_select_slot(to)


## Whether X takes the tool `tool` in hand here and now, aimed at what it is for.
func _x_takes(tool: StringName) -> bool:
	var inv: Inventory = player.inventory
	return hud != null and inv.selected == weapon_slot(inv, player.class_id()) and Gear.base(inv.selected_stack().id) != tool and RightTool.slot_of(inv, tool) >= 0


## 2-1b: the hotbar slot X selects from inventory `inv` of class `class_id` (-1 = none): the weapon slot (weapon_slot) unless that
## is selected, then `last_tool` if it still holds something that is not the weapon.
static func swap_slot(inv: Inventory, class_id: String, last_tool: int) -> int:
	var weapon: int = weapon_slot(inv, class_id)
	if weapon < 0:
		return -1
	if inv.selected != weapon:
		return weapon
	if last_tool < 0 or last_tool >= inv.hotbar_size or last_tool == weapon or inv.stack_at(last_tool) == null:
		return -1
	return last_tool


## 2-1b: what he holds is what X goes back to, unless it is the weapon X goes to or the broken one that is whole in place of.
func _mark_tool() -> void:
	var inv: Inventory = player.inventory
	var held: ItemStack = inv.selected_stack()
	var weapon: ItemStack = inv.stack_at(weapon_slot(inv, player.class_id()))
	if held != null and held != weapon and not (held.broken() and weapon != null and not weapon.broken() and Gear.base(held.id) == Gear.base(weapon.id)):
		_last_tool_slot = inv.selected


## 2-1b: the hotbar slot of the class weapon (any tier, Gear.base; a whole one before a broken one), else of the first weapon (Combat.attack_for); -1 = none.
static func weapon_slot(inv: Inventory, class_id: String) -> int:
	var own: StringName = Combat.class_weapon(class_id)
	var first: int = -1
	var broken: int = -1
	for i: int in inv.hotbar_size:
		var st: ItemStack = inv.stack_at(i)
		if st == null or Combat.attack_for(st.id) == null:
			continue
		if not own.is_empty() and Gear.base(st.id) == own:
			if not st.broken():
				return i
			if broken < 0:
				broken = i
		if first < 0:
			first = i
	return broken if broken >= 0 else first


func _select_slot(slot: int) -> void:
	_mark_tool()
	Sfx.ui(&"select")  # 2-1a
	if _in_session():
		net.queue_op(request(NetProtocol.Op.SELECT, slot))
	else:
		player.inventory.select(slot)


## F: pick up what lies on the target tile (offline: at once; in a session: a request). M4a: not while
## down or dead (F held then gives up, Vitals). M10a: returns whether the press was taken (a way down, the merchant, a chest, a door,
## a pick up done, the paladin's channel): an untaken press let go soon is the prayer's tap (_track_f_tap). While praying or meditating
## F takes nothing (its tap ends that, as the prompt says).
func pick_up() -> bool:
	if not player.vitals.alive() or player.prayer_role != Prayer.Role.NONE:
		return false
	var cell: Vector2i = Aim.target_cell(player.sim_position, player.aim_sector)
	var does: FKey.Does = _pressed(player, cell)
	if revive_wins(player, does):
		return true  # quality 12-11: taken by the revive's hold (no window, no prayer tap)
	if does == FKey.Does.NOTHING and _crop_takes_f(player, cell):
		say_refused_text(NamesKo.with_swap(NamesKo.F_CROP) if _x_takes(Farming.SICKLE) else NamesKo.F_CROP)  # playtest (craft-5): F on a ripe crop is taken (no meditation): the sickle harvests
		return true
	if does == FKey.Does.STATION:
		open_crafting(Crafting.station_aimed(current_world().data, player.sim_position, cell))  # R82 (craft-5): offline and in a session
		return true
	if does == FKey.Does.VILLAGER:
		talk_to(FKey.villager(player, cell, folk))  # R92: offline and in a session; no request, and taken: no prayer tap
		return true
	if does == FKey.Does.BEAST:
		var stroked: VillageBeasts.Beast = FKey.beast(player, cell, beasts)
		if stroked != null:
			beasts.stroke(stroked)
		else:
			var its: LostHare = _small_one(player, cell)
			stroked = its.me
			var sat: bool = not its.is_out()
			its.stroke(maxi(sky_day(), 0))
			if sat and its.is_out() and hud != null:
				hud.note(NamesKo.FAWN_COMES if its == fawn else NamesKo.HARE_COMES, Config.NOTE_GOAL_MS)
		Sfx.play(&"stroke", stroked.sim.pos)  # by day what glows on it hardly shows
		return true
	if does == FKey.Does.TOMB:
		_press_tomb(cell)
		return true
	if does == FKey.Does.AGAIN:
		_press_again()
		return true
	if does == FKey.Does.GRINDSTONE:
		hone()
		return true
	if does == FKey.Does.PINWHEEL:
		read_pinwheel()
		return true
	if does == FKey.Does.TABLE:
		read_table()
		return true
	if does == FKey.Does.LAMP:
		_light_lamp(FKey.lamp(player, cell, lamp_evening))
		return true
	if does == FKey.Does.PICK_UP:
		cell = FKey.take_cell(player, cell)  # R82 (night-1): nothing on the aimed tile, the loot under the feet (a session's: attach_local_op)
	lamp_night.his = lamp_night.his or does == FKey.Does.LANTERN
	if does == FKey.Does.CHANNEL and _keeps_channel():
		return true
	if _in_session():
		net.queue_op(request(NetProtocol.Op.PICKUP))
		if does == FKey.Does.PICK_UP and hud != null:
			hud.clear_refusal()  # playtest (start-13): as this machine sees it, taken (the host's refusal comes as RequestHint's)
		return does != FKey.Does.NOTHING  # M10b: as this machine sees it (the host decides again)
	var data: WorldData = current_world().data
	match does:
		FKey.Does.TRAVEL:
			var to: int = WorldItems.portal_destination(data, cell)
			var leaves: bool = current_map == Config.MAP_SURFACE
			var went: bool = travel(to)
			if went and leaves:
				hud.chest.loadout.went_down(player.inventory)
			if not went and not _map_here(to) and hud != null:
				hud.note("닫혀 있습니다")  # 2-3: a client that lost its host plays on without the map (2-4b: dungeon 2's world is there, empty)
			return true  # refused (and logged) for a map never received; F on a way is never a pick up
		FKey.Does.SEALED:
			say_refused(WorldItems.WHY_SEALED, "travel")  # 2-3 (● R75); as in a session (a note a press pushed the others out)
			print("EVENSONG_MAP travel refused to=%s: sealed (altar tier %d)" % [Config.MAP_NAMES[WorldItems.portal_destination(data, cell)],
				WorldProgress.tier_of(data)])
			return true
		FKey.Does.SHOP:
			open_shop(cell)  # M8a: F at the merchant opens his shop (nothing lies on his tile to pick up)
			return true
		FKey.Does.CHEST:
			open_chest(Storage.chest_for(data, player.sim_position, cell))  # M7a: F at a storage chest opens it (nothing lies on a chest tile)
			return true
		FKey.Does.DOOR, FKey.Does.LANTERN:
			toggle_door(cell)  # M7b: F on a door (or its face) opens or closes it; R124: on a lantern put out, lights it
			return true
		FKey.Does.CHANNEL:
			# M5b: F with nothing to pick up, on or next to corruption: the paladin's channel. M5-fix: not F aimed at the altar
			# (that F is the altar's: holding it lifts the altar, PROVISIONAL README "M5b 키").
			player.request_channel()
			return true
	var fell: FallingStar = _star_on(data, cell)
	var o: WorldItems.Outcome = WorldItems.pickup(data, player.sim_position, player.class_id(), player.inventory, cell)
	_apply_offline(o, "pickup", cell)
	if fell != null and fell.took(data, o):
		Collection.deed(player, &"star")
	if o.ok() and o.gathered and farming_on:
		var left: EditLog.WorldEdit = Farming.seeds_left_edit(data, o.item, seed_from_wild(player.inventory, o.item), cell)
		if left != null:
			current_world().apply_edit(left)
	if hud != null and o.ok():
		hud.clear_refusal()  # playtest (start-13): an older refusal does not stay over a pick up done
	elif hud != null and o.why == WorldItems.WHY_NOTHING and not _f_elsewhere(player, cell):
		var here: String = nothing_here(player, cell)
		if not here.is_empty():
			hud.refuse(here, false)  # playtest: what this tile is, in place of "주울 것이 없습니다" (_apply_offline knocked already)
	return does != FKey.Does.NOTHING  # M10a: something lay there (taken, or refused: a full inventory): no prayer tap


func _press_tomb(cell: Vector2i) -> void:
	var spent: bool = Tomb.spent_at(player.data, cell)
	if spent and not _offer_tomb():
		return
	if _in_session():
		net.queue_op(request(NetProtocol.Op.PICKUP))
	elif ensure_combat(current_map) and arenas[current_map].tomb != null:
		var a: Arena = arenas[current_map]
		for e: EditLog.WorldEdit in a.tomb.renew(a, player) if spent else a.tomb.press(a, player):
			current_world().apply_edit(e)


## Ticks left in which one more F at the empty tomb gives the crystals, and what was said of them.
var _tomb_offer: int = 0
var _tomb_said: String = ""


## F on the empty tomb: the first says what the crystals do and which of his go, the second, as soon after as the shut one's (Tomb.press), is meant. Asked on
## his own machine, so nothing of the first goes out.
func _offer_tomb() -> bool:
	var due: Dictionary[StringName, int] = Element.spare(player.inventory, Config.TOMB_CRYSTALS)
	var have: int = 0
	for id: StringName in Element.CRYSTALS:
		have += player.inventory.count_of(id)
	var words: String = NamesKo.tomb_offer(Config.TOMB_CRYSTALS, due, have)
	if due.is_empty():
		_tomb_offer = 0
		say_refused_text(words)
		return false
	if _tomb_offer == 0 or words != _tomb_said:  # others would go now than he was told
		_tomb_offer = Config.TOMB_SURE_TICKS
		_tomb_said = words
		hud.note(words, Config.NOTE_GOAL_MS)
		return false
	if _tomb_offer > Config.TOMB_SURE_TICKS - Tomb.SURE_FROM_TICKS:
		return false
	_tomb_offer = 0
	hud.unsay(_tomb_said)
	return true


## Ticks left in which one more F by the door of a dead boss's room pays for its call.
var _again_sure: int = 0
## What the first said: gone with the second.
var _again_says: String = ""


## Whether F here takes the broken vow again (Vow.lies_open). In a session whoever's broke, and after a friend's press too: he pays for his own, as at the bench.
func _vow_again() -> bool:
	return not vow.again.is_empty() and world_progress() != null \
		and vow.lies_open(boss_fight(), player, _vow_world(), world_progress().call_refusal(Vow.boss_of(vow.again), player.class_id()).is_empty())


## F there, as at the empty tomb: the first says what it asks and costs, the second, as soon after, pays. Both are this machine's alone; a session's host is then
## asked for the plain call, as by the bench's row (craft_row), and his word that it was paid takes the vow (_call_paid).
func _press_again() -> void:
	var r: Crafting.Recipe = Crafting.recipe(vow.again)
	var due: Crafting.Ingredient = Crafting.as_paid(r, player.inventory).inputs[0]
	if Crafting.have_input(player.inventory, due) < due.count:
		say_refused_text(NamesKo.AGAIN_SHORT.format({"price": due.count, "crystals": Config.CALL_CRYSTALS[r.call], "have": Shop.money_in(player.inventory)}))
		return
	if _again_sure == 0:
		_again_sure = Config.TOMB_SURE_TICKS
		_again_says = (NamesKo.AGAIN_JOIN if boss_fight().called else NamesKo.AGAIN_OFFER).format({"asks": NamesKo.vow_asks(r.vow, player.class_id()), "price": NamesKo.call_cost(r, player.inventory)})
		hud.note(_again_says, Config.NOTE_GOAL_MS)
		return
	if _again_sure > Config.TOMB_SURE_TICKS - Tomb.SURE_FROM_TICKS:
		return
	_again_sure = 0
	hud.unsay(_again_says)
	_vows_open()  # the world is told he holds none now, as when the bench opens (WorldProgress.vow_held)
	if _in_session():
		var why: String = Crafting.refusal(r, player.class_id(), player.inventory, world_progress(), world.data if world != null else null)
		if not why.is_empty():
			say_refused(why, "recipe")
		elif _may_ask_call(r):
			net.queue_op(craft_request(Crafting.index_of(r.call)))
			print("EVENSONG_CRAFT request recipe=%s at the door" % r.id)
		return
	var o: Crafting.Outcome = Crafting.craft(r, player.class_id(), player.inventory, world_progress(), world.data if world != null else null)
	if o.ok():
		_boss_called(r, o)
	else:
		say_refused(o.why, "recipe")


## A call paid for by the local player, alone: with a vow or without.
func _boss_called(r: Crafting.Recipe, o: Crafting.Outcome) -> void:
	print("EVENSONG_CRAFT called recipe=%s first=%s" % [r.id, o.first])
	_on_told(NetProtocol.Note.CALL_STANDS if o.first else NetProtocol.Note.CALL_PAID, Walls.NO_CELL, 0,
		WorldProgress.map_of_call(r.call))
	_take_vow(r)


## The tomb of the map the player is on, and what it was when last looked at: whoever brings its root back, all there hear it (nothing is sent of it but the
## map's own change).
var _tomb_of: WorldData = null
var _tomb_rect: Rect2i = Rect2i()
var _tomb_was: int = WorldData.PLACEABLE_NONE
## What a guest was told is in it (TOMB_WARNED; -1: nothing yet since he came, or since it was brought back).
var _tomb_told: int = -1
## The second dungeon's lantern of the day (DayFind), as this machine sees it lit.
var _find_watch: DayFind.Watch = DayFind.Watch.new()


func _watch_tomb() -> void:
	_tomb_offer = maxi(_tomb_offer - 1, 0)
	if player.data != _tomb_of:
		_tomb_of = player.data
		_tomb_offer = 0
		_tomb_on = false
		_tomb_place = null
		_tomb_told = -1
		_tomb_rect = Tomb.on(player.data) if player.data.map_id == Config.MAP_DUNGEON2 else Rect2i()
		_tomb_was = WorldData.PLACEABLE_NONE
	if not _tomb_rect.has_area():
		return
	var now: int = player.data.get_value(WorldData.Layer.PLACEABLE, _tomb_rect.position)
	if _tomb_was == WorldData.PLACEABLE_TOMB_EMPTY and now == WorldData.PLACEABLE_TOMB_SEALED:
		_tomb_offer = 0
		_tomb_told = -1
		hud.note(NamesKo.TOMB_RENEWED, Config.NOTE_GOAL_MS)
		Sfx.play(&"tomb_open", Vector2(_tomb_rect.get_center()) * Config.TILE)
	_tomb_was = now


## What F by player `p` on tile `cell` does with this machine's people, creatures and villagers' things (FKey.press).
func _pressed(p: Player, cell: Vector2i) -> FKey.Does:
	var things: Dictionary[Vector2i, StringName] = {}
	if world != null and world.village != null:
		things = world.village.tale_tiles
	return FKey.press(p, cell, folk, beasts, things, _small_one(p, cell), lamp_evening, p == player and _vow_again())


## The young deer if F by player `p` on tile `cell` is for it, else the hare, or one of the field's that is nearer.
func _small_one(p: Player, cell: Vector2i) -> LostHare:
	if FKey.strokes_hare(p, cell, fawn):
		return fawn
	var one: LostHare = field_hares.stroked(p.sim_position, Vector2(Aim.SECTOR_OFFSETS[posmod(p.aim_sector, 8)]))
	if one == null or not FKey.strokes_hare(p, cell, one):
		return hare
	return hare if FKey.strokes_hare(p, cell, hare) and hare._at.distance_to(p.sim_position) < one._at.distance_to(p.sim_position) else one


## F at the smith's new grindstone (VillageTales.hone): what is in hand does not wear for its next uses, as after the blow at the anvil. Once a day, in a
## session once for each: the host is asked (SessionHost._hone), and it is told of when the bag has the uses (_await_hone).
func hone() -> void:
	var piece: ItemStack = player.inventory.selected_stack()
	var why: String = VillageTales.hone_refusal(world_progress(), piece)
	if not why.is_empty():
		say_refused(why, "hone")
		return
	if not _in_session():
		VillageTales.hone(world_progress(), piece)
		player.inventory.changed.emit()
		_honed(piece.id)
	elif _hone_asked.is_empty():
		var f: NetProtocol.InputFrame = request(NetProtocol.Op.HAND, VillagerTalk.IDS.find(&"smith"), world_progress().day)
		f.thing = true
		net.queue_op(f)
		_hone_asked = piece.id
		_hone_uses = Gear.tempered_uses(player.inventory, piece.id)
		_hone_waits = _ticks_run + BLOW_WAIT_TICKS


## The day's turn at the grindstone was taken for `id`.
func _honed(id: StringName) -> void:
	print("EVENSONG_VILLAGE honed item=%s day=%d" % [id, world_progress().day])
	Sfx.ui(&"hammer_hit")
	Feel.hammered(player, VillageTales.foot(world.data, &"smith") - Vector2(0, FixtureView.GRINDSTONE_TOP.x), FixtureView.GRINDSTONE_TOP.y)
	hud.clear_refusal()
	hud.note(NamesKo.hammered(id))


## What the host was asked for at the grindstone (&"": nothing), the uses its kind had in all, and until when (_ticks_run) an answer is waited for.
var _hone_asked: StringName = &""
var _hone_uses: int = 0
var _hone_waits: int = 0


## In a session: the turn asked for, told of once the bag has it. No answer: the host took none, and does not say why (one who left and came back had
## his today, which his own copy does not know; or the host has him a step too far off): only that it is not to be had now.
func _await_hone() -> void:
	if _hone_asked.is_empty():
		return
	if Gear.tempered_uses(player.inventory, _hone_asked) > _hone_uses:
		world_progress().mark(WorldProgress.MARK_HONED)  # a guest's own copy (the host's has it)
		_honed(_hone_asked)
		_hone_asked = &""
	elif _ticks_run >= _hone_waits:
		_hone_asked = &""
		say_refused_text(NamesKo.REFUSED_ANY)


## F at the miller's pinwheel (VillageTales): tomorrow morning's weather. As often as one likes, and in a session as alone: all of it is in the seed and the day.
func read_pinwheel() -> void:
	var day: int = world_progress().day
	var says: String = NamesKo.PINWHEEL_SAYS[Weather.kind_of(world.data.world_seed, day + 1, 0)]
	hud.clear_refusal()
	if not hud.noting(says):
		hud.note(says)


## F at the innkeeper's table (VillageTales): the card says what everybody in the village wants today, and all of it is as good as told. It stays until F once
## more, a few steps away or a window. In a session as alone: the requests are in the seed and the day, and who was served is on every machine.
func read_table() -> void:
	_reads_table = not _reads_table
	hud.set_open(false)
	hud.clear_refusal()
	print("EVENSONG_VILLAGE table %s" % ("read" if _reads_table else "left"))
	_step_table(true)


var _reads_table: bool = false


func _step_table(here: bool) -> void:
	_reads_table = _reads_table and here and visit != null and not hud.open and VillageTales.reached(world.data, &"innkeeper", player.sim_position)
	if _reads_table:
		visit.read_all(world_progress())
	if hud != null:
		hud.board = InfoCard.of_table(visit, world_progress(), player.inventory) if _reads_table else null


## playtest (start-4, craft-1, night-11): why F found nothing to pick up on tile `c` for player `p`, where "주울 것이 없습니다" misleads ("" = it
## does not): a way to another map in reach but not looked at (F acts on the tile looked at), a standing piece of the start village (scenery:
## the trees and stones are outside), ash for a class that cannot channel, an ore. Words only: what F does is FKey.press's.
static func nothing_here(p: Player, c: Vector2i) -> String:
	var d: WorldData = p.data
	if d == null:
		return ""
	var feet: Vector2i = Aim.feet_cell(p.sim_position)
	for y: int in range(feet.y - Config.REACH_TILES, feet.y + Config.REACH_TILES + 1):
		for x: int in range(feet.x - Config.REACH_TILES, feet.x + Config.REACH_TILES + 1):
			var t: Vector2i = Vector2i(x, y)
			if t != c and d.in_bounds(t) and WorldItems.is_portal(d, t) and WorldItems.in_reach(p.sim_position, t):
				return NamesKo.F_FACE_STAIRS if d.get_value(WorldData.Layer.PLACEABLE, t) == WorldData.PLACEABLE_EXIT else NamesKo.F_FACE_ENTRANCE
	match d.get_value(WorldData.Layer.PLACEABLE, c):
		WorldData.PLACEABLE_VILLAGE:
			return NamesKo.F_VILLAGE
		WorldData.PLACEABLE_TOMB_OPEN:
			return NamesKo.TOMB_OPEN
	if p.purify_on and p.class_id() != Purify.PALADIN and Purify.is_corrupted(d, c):
		return NamesKo.F_ASH.format(NamesKo.facts())
	var ore: String = Mining.unmined(d, p.class_id(), p.inventory, c)
	return NamesKo.refusal(ore) if not ore.is_empty() else ""


## playtest (craft-5): a ripe crop (not withered) on tile `c` of `d`: the sickle harvests it (Farming.harvest_refusal).
static func _ripe_crop(d: WorldData, c: Vector2i) -> bool:
	var f: Farming.Field = Farming.field_at(d, c) if d != null and d.in_bounds(c) else null
	return f != null and f.ripe() and not f.withered


## playtest (craft-5): F by player `p` aimed at a ripe crop on tile `c` is the crop's (refused: the sickle harvests it) only where F would
## otherwise be a meditation or nothing: never while carrying the altar, praying or meditating, beside a downed player (a revive), on the
## altar, nor where its tap starts or joins a prayer (Prayer.tap_does).
func _crop_takes_f(p: Player, c: Vector2i) -> bool:
	var d: WorldData = p.data
	if not _ripe_crop(d, c) or p.carrying_altar or p.prayer_role != Prayer.Role.NONE or _downed_beside(p) or AltarMove.is_altar_cell(d, c):
		return false
	if not Prayer.in_circle(d, p.sim_position):
		return true
	var pr: Prayer = shown_prayer()
	var tap: String = pr.tap_does(p, players_on(d.map_id)) if pr != null and pr.data == d else "meditate"
	return tap != "start" and tap != "join"


## playtest: says `text` as a refused key's line (Hud.refuse, with its knock).
func say_refused_text(text: String) -> void:
	if hud != null:
		hud.refuse(text)


## 2-1a (game-concept §14): the HUD's prompt, what a key does here now: F's press (FKey.press, the one pick_up acts on: a way to
## another map, the merchant, a chest, a door, something to pick up), a revive, the altar's lift, the paladin's channel, the prayer's tap
## (Prayer.tap_does), else Tab at a station.
## Nothing while a panel is open.
func _show_prompt() -> void:
	_watch_circle()
	var k: PackedStringArray = prompt_for(player)
	var panel: bool = crafting_open() or chest_open() or shop_open() or collection_open()
	camera.panel_open = panel or (hud != null and hud.open)  # 2-1a: the camera leans toward the mouse only while no panel is open
	if panel:
		k = PackedStringArray()
	if k.is_empty():
		hud.show_prompt("")
	else:
		hud.show_prompt(k[0], NamesKo.PROMPT_IN_RING[k[1]] if NamesKo.PROMPT_IN_RING.has(k[1]) and _tells_reach() else k[1],
			NamesKo.PURIFY_IN_VAIN if NamesKo.PROMPT_IN_RING.has(k[1]) and _in_vain() else "")
	hud.peeking = not k.is_empty() and k[1] == NamesKo.PROMPT_CHEST
	if hud.peeking:
		hud.peek = peek_for(player, hud.pin_needs)


## Whether the paladin is to hear that the ash he would cleanse here comes back (looked for now and then, till he has heard it).
func _in_vain() -> bool:
	return _ticks_run % ERRAND_LOOK_TICKS == 0 and not hud.prompt_told(NamesKo.PURIFY_IN_VAIN) and _spread_runs() \
		and Purify.comes_back(player.data, Purify.channel_centre(player.sim_position))


## What the chest player `p` aims at holds most of (Hud._draw_peek), what the kept recipe still `needs` of it (Hud.pin_needs) first. In a session too: a client's world has every chest's contents, those of the
## join (WorldSnapshot) and each slot's edit since; a chest not there yet was never filled.
static func peek_for(p: Player, needs: Callable = Callable()) -> Dictionary[StringName, int]:
	var key: Vector2i = p.data.footprint_at(Aim.target_cell(p.sim_position, p.aim_sector)).position
	var there: WorldData.Chest = p.data.chests.get(key)  # WorldData.chest_at would make one
	var short: Array[Crafting.Ingredient] = []
	if there != null and needs.is_valid():
		short = needs.call(there)
	return Storage.most_of(there, Hud.PEEKS, short)


## ○ (docs/design/life.md): a world begins in the altar's circle, and its first screen speaks of the first thing to do alone: F meditates there as ever, but is not
## offered before he has been out of the circle, or stood in it so long.
const MEDITATE_ASKED_AFTER: int = 30 * 60
## The ticks he has been in the circle he began in (-1: he has been out of it).
var circle_ticks: int = 0
## Whether he has meditated this sitting (not saved), and was at it the tick before.
var _meditated: bool = false
var _meditating: bool = false


func _watch_circle() -> void:
	if circle_ticks >= 0:
		circle_ticks = circle_ticks + 1 if Prayer.in_circle(player.data, player.sim_position) else -1
	var now: bool = player.prayer_role == Prayer.Role.MEDITATING
	_meditated = _meditated or _meditating and not now and player.skills.zealous()
	_meditating = now


## 2-1a: [key, words] for player `p` (empty: nothing). The words are NamesKo's and PROVISIONAL. 2-2: the key is the bound one's name.
func prompt_for(p: Player) -> PackedStringArray:
	var d: WorldData = p.data
	var f: String = GameSettings.action_label(&"interact")  # 2-2: the keys the player picked
	if d == null:
		return PackedStringArray()
	if p.vitals.life == Vitals.Life.DOWN:
		# playtest night-7: with nobody up on the map nobody can come, so F held (giving up, the same rule) is waking at the altar.
		return PackedStringArray([f + " 길게", NamesKo.DOWN_WAKE if nobody_to_raise(p) else NamesKo.DOWN_GIVE_UP])
	if not p.vitals.alive():
		return PackedStringArray()
	if p.prayer_role == Prayer.Role.PRAYING:
		return PackedStringArray([f, "기도에서 나가기"])
	if p.prayer_role == Prayer.Role.MEDITATING:
		return PackedStringArray([f, "묵상 끝내기"])
	if p.carrying_altar:
		return PackedStringArray([GameSettings.action_label(&"use_item"), "제단 내려놓기"])
	var cell: Vector2i = Aim.target_cell(p.sim_position, p.aim_sector)
	var does: FKey.Does = _pressed(p, cell)
	if revive_wins(p, does):
		return PackedStringArray([f + " 길게", "소생"])  # quality 12-11
	match does:
		FKey.Does.TRAVEL:
			var to: int = WorldItems.portal_destination(d, cell)
			if not worlds.has(to) or (not _in_session() and worlds[to].data == null):  # audit #51: in a session the host sends it on the way
				return PackedStringArray([f, "닫혀 있음"])  # 2-3: nor for a client that lost its host and plays on (2-4b: a map it never got)
			var dry: bool = Vow.number(hud.held_vow, "dry", p.class_id()) > 0  # he means to go without
			return PackedStringArray([f, NamesKo.way_prompt(to, Gear.to_repair(p.inventory), &"" if dry else hud.chest.loadout.out_of(p.inventory))])
		FKey.Does.SEALED:
			return PackedStringArray([f, "봉인됨 — 제단 %d단계" % Config.tier_to(WorldItems.portal_destination(d, cell))])  # 2-3 (● R75)
		FKey.Does.SHOP:
			return PackedStringArray([f, "상인"])
		FKey.Does.CHEST:
			return PackedStringArray([f, NamesKo.PROMPT_CHEST])
		FKey.Does.DOOR:
			return PackedStringArray([f, "문"])
		FKey.Does.STATION:
			return PackedStringArray([f, _prompt_at(Crafting.station_aimed(d, p.sim_position, cell), p)])  # R82 (craft-5)
		FKey.Does.TOMB:
			if Tomb.spent_at(d, cell):
				return PackedStringArray([f, NamesKo.PROMPT_TOMB_EMPTY[1 if _tomb_offer > 0 else 0]])
			return PackedStringArray([f, NamesKo.PROMPT_TOMB[1 if _tomb_sure > 0 else 0]])
		FKey.Does.AGAIN:
			return PackedStringArray([f, NamesKo.PROMPT_AGAIN[0 if _again_sure == 0 else 2 if boss_fight().called else 1].format({"row": NamesKo.VOW_ROWS[vow.again], "price": NamesKo.call_cost(Crafting.recipe(vow.again), player.inventory)})])
		FKey.Does.PICK_UP:
			cell = FKey.take_cell(p, cell)  # R82 (night-1)
			var on: int = d.get_value(WorldData.Layer.PLACEABLE, cell)
			var what: String = NamesKo.FIND_LOAD if on == WorldData.PLACEABLE_LOAD else "가방"
			if on not in WorldData.BAGS:
				var plant: StringName = WorldItems.plant_to_take(d, p.class_id(), p.inventory, cell)
				if plant.is_empty():
					var drop: WorldData.Drop = WorldItems.drop_to_take(d, p.inventory, cell)
					what = NamesKo.item(drop.item, drop.grade)
				else:
					what = NamesKo.item(plant)
			return PackedStringArray([f, "줍기 · " + what])
		FKey.Does.VILLAGER:
			return PackedStringArray([f, visit.prompt(FKey.villager(p, cell, folk), world_progress(), p.inventory)])  # R92
		FKey.Does.BEAST:
			return PackedStringArray([f, NamesKo.STROKE])
		FKey.Does.GRINDSTONE:
			var piece: ItemStack = p.inventory.selected_stack()
			return PackedStringArray([f, NamesKo.GRINDSTONE if not VillageTales.hone_refusal(world_progress(), piece).is_empty()
				else NamesKo.honing(piece.id)])
		FKey.Does.PINWHEEL:
			return PackedStringArray([f, NamesKo.PINWHEEL])
		FKey.Does.TABLE:
			return PackedStringArray([f, NamesKo.TABLE_SHUT if _reads_table else NamesKo.TABLE])
		FKey.Does.LAMP, FKey.Does.LANTERN:
			return PackedStringArray([f, NamesKo.LIGHT_LAMP])
	if _downed_beside(p):
		return PackedStringArray([f + " 길게", "소생"])  # before the altar (held there F never lifts it: AltarMove.hold_counts) and the channel
	var at: Prayer = shown_prayer()
	if AltarMove.is_altar_cell(d, cell) and not (at != null and at.data == d and at.blocks_lift()):
		return PackedStringArray([f + " 길게", "제단 들기"])
	if does == FKey.Does.CHANNEL:
		var by: Vector2i = Purify.channel_centre(p.sim_position)
		return PackedStringArray([f, NamesKo.PROMPT_PURIFY_WIDE if Purify.stopped_source(d, by) else NamesKo.PROMPT_PURIFY])
	var aimed: PackedStringArray = _aimed_prompt(p, cell)  # playtest: a click's meaning where F has none
	if not aimed.is_empty():
		return aimed
	if Prayer.in_circle(d, p.sim_position):
		var pr: Prayer = shown_prayer()
		var tap: String = pr.tap_does(p, players_on(d.map_id)) if pr != null and pr.data == d else "meditate"
		if tap == "start" and not Prayer.zeal_blocks(p):
			var faith: int = p.skills.resource
			return PackedStringArray([f, NamesKo.PROMPT_PRAY if faith >= Config.PRAYER_FAITH_COST
				else NamesKo.PROMPT_PRAY_SHORT.format({"have": faith, "need": Config.PRAYER_FAITH_COST})])
		if tap == "meditate" and not Prayer.zeal_blocks_meditation(p):
			if circle_ticks < 0 or circle_ticks >= MEDITATE_ASKED_AFTER:
				return PackedStringArray([f, NamesKo.prompt_meditate(not _meditated)])
		if tap == "join" and pr.phase == Prayer.Phase.GATHER and not Prayer.zeal_blocks(p):  # its turns begun, F joins nothing (Prayer.WHY_CLOSED): no words
			return PackedStringArray([f, "기도 참여"])
	var field: Farming.Field = Farming.field_at(d, cell) if d.in_bounds(cell) else null
	if field != null and field.kind != Farming.KIND_NONE and not field.wet and not field.withered and not field.ripe():
		return PackedStringArray([GameSettings.action_label(&"use_item"), NamesKo.PROMPT_DRY])  # playtest (craft-5): where F says nothing
	var farm: Farm = farms.get(d.map_id) if not _in_session() else null  # a session's timers are the host's
	if field != null and farm != null and farm.data == d and farm.ripe_in(cell) > 0:
		return PackedStringArray(["", NamesKo.crop_grows(farm.ripe_in(cell), -1 if farm.rain else farm.wet_for(cell))])
	var station: Crafting.StationAt = Crafting.station_for(d, p.sim_position, cell)  # playtest2 base-6: the one Tab opens, named
	if station != null:
		return PackedStringArray([GameSettings.action_label(&"toggle_inventory"), _prompt_at(station, p)])
	return PackedStringArray()


## playtest (dungeon1-12, night-11, craft-5): [key, words] for what a click does on tile `c` that player `p` looks at, where F does nothing
## (empty: nothing to say): a whole boss pillar for a miner holding a pickaxe (nobody else may break one: no words for them), a standing
## heretic shrine while the corruption spreads (breaking it stops the spread it feeds), a ripe crop where F is the crop's (_crop_takes_f:
## the sickle; F there is refused). A sown dry field's words stand below the prayer's (prompt_for).
func _aimed_prompt(p: Player, c: Vector2i) -> PackedStringArray:
	var d: WorldData = p.data
	var click: String = GameSettings.action_label(&"use_item")
	var fight: BossFight = boss_fight()
	if fight != null and fight.data == d and not fight.defeated():
		var i: int = fight.pillar_at(c)
		var st: ItemStack = p.inventory.selected_stack()
		if i >= 0 and fight.pillars[i].whole() and st != null and BossFight.miner_blow(p, st.id):
			return PackedStringArray([click, NamesKo.PROMPT_PILLAR])
	if _spread_runs():
		var on: int = d.get_value(WorldData.Layer.PLACEABLE, c)
		var held: ItemStack = p.inventory.selected_stack()
		var strikes: bool = held != null and Combat.attack_for(held.id) != null
		if on == WorldData.PLACEABLE_SHRINE:
			return PackedStringArray([click, NamesKo.PROMPT_SHRINE if strikes else NamesKo.PROMPT_SHRINE_ARM])
		if on == WorldData.PLACEABLE_ASH_SHRINE:
			return PackedStringArray([click, NamesKo.PROMPT_ASH_SHRINE if strikes else NamesKo.PROMPT_ASH_SHRINE_ARM])
	if _crop_takes_f(p, c):
		return PackedStringArray([click, NamesKo.PROMPT_HARVEST])
	return PackedStringArray()


## playtest (night-11): whether the corruption spreads in this game: offline Main's spread, a host's (SessionHost.spread); a client has none of
## its own and its host's runs (only --test-no-spread stops it, which a client cannot know).
func _spread_runs() -> bool:
	if net.role == NetSession.Role.HOST:
		return net.host != null and net.host.spread != null
	return net.role == NetSession.Role.CLIENT or spread != null


## M5a (offline): a wild herb picked where it grew gives Config.SEEDS_PER_WILD_HERB seeds of its crop (PROVISIONAL: the
## one way to seeds before the merchant, M8; M8a's merchant sells none; the harvest gives seeds back). What does not fit lies there (Farming.seeds_left_edit). Returns how
## many went in.
static func seed_from_wild(inv: Inventory, herb: StringName) -> int:
	var kind: int = Farming.herb_kind(herb)
	if kind == Farming.KIND_NONE or Config.SEEDS_PER_WILD_HERB <= 0:
		return 0
	var n: int = Farming.seeds_from_wild(inv, herb)  # M5c: the host's rule too
	print("EVENSONG_FARM seed from=%s item=%s count=%d%s" % [herb, Farming.SEEDS[kind], n,
		"" if n == Config.SEEDS_PER_WILD_HERB else " (inventory full)"])
	return n


## PROVISIONAL (not in the docs): how long _half_sent waits for the host's answer.
const HALVES_MS: int = 1000
var _halves: Array[int] = []  # what the stack holds after each half asked for, the first as it was
var _halves_of: Array = []
var _halves_until: int = 0


## F7 (debug): drop the selected stack on the target tile (M4a: not while down or dead).
## R83 (together-8): G puts the held stack down on the aimed tile (it was the debug F7), Shift+G half of it (rounded up), so a friend can be
## handed part of one.
func drop_selected(half: bool = false) -> void:
	drop_slot(player.inventory.selected, half)


## Whether the bag is open and no window with it.
func bag_alone() -> bool:
	return hud != null and hud.open and not crafting_open() and not chest_open() and not shop_open() and not collection_open()


## The same of slot `slot` of the bag (a controller's, Pad.MARK).
func drop_slot(slot: int, half: bool = false) -> void:
	if slot < 0 or not player.vitals.alive():
		return
	_bag_moved = _ticks_run
	var held: ItemStack = player.inventory.stack_at(slot)
	var count: int = Storage.half_of(held.count) if half and held != null else 0
	if _in_session():
		if count > 0:
			count = _half_sent(slot, held)
			if count == 0:
				return
		net.queue_op(request(NetProtocol.Op.DROP, slot, count))
		return
	var cell: Vector2i = Aim.target_cell(player.sim_position, player.aim_sector)
	_apply_offline(WorldItems.drop(current_world().data, player.sim_position, player.inventory,
		slot, count, cell), "drop", cell)


## A session's Shift+G, of slot `slot`: a request names how many, and the bag here changes only with the host's answer. Pressed again before that, half of what
## will be left by then (the second press put the rest down too). 0: nothing will be left.
func _half_sent(slot: int, held: ItemStack) -> int:
	var now: int = Time.get_ticks_msec()
	var same: bool = _halves_of == [slot, held.id, held.grade] and now < _halves_until and _halves.has(held.count)
	if not same:
		_halves = [held.count]
		_halves_of = [slot, held.id, held.grade]
	var left: int = _halves[_halves.size() - 1]
	var count: int = Storage.half_of(left) if left > 0 else 0
	if count > 0:
		_halves.append(left - count)
		_halves_until = now + HALVES_MS
	return count


## Offline: a request's world edits go straight into the world.
func _apply_offline(o: WorldItems.Outcome, what: String, cell: Vector2i) -> void:
	if not o.ok():
		print("EVENSONG_ITEMS %s refused at=%d,%d: %s" % [what, cell.x, cell.y, o.why])
		if not (what == "pickup" and o.why in [WorldItems.WHY_NOTHING, WorldItems.WHY_OUTSIDE] and _f_elsewhere(player, cell)):
			say_refused(o.why, what)
		return
	for e: EditLog.WorldEdit in o.edits:
		current_world().apply_edit(e)
	print("EVENSONG_ITEMS %s item=%s count=%d grade=%s at=%d,%d" % [what, o.item, o.count,
		ItemDB.GRADE_NAMES[clampi(o.grade, 0, 2)], cell.x, cell.y])


## F5: every item of ItemDB.debug_kit() into the local player's inventory (what does not fit is lost).
## In a session a request (the host honours a client's only in debug builds or with --test-allow-give).
func give_debug_kit() -> void:
	if _in_session():
		net.queue_op(give_request(WorldItems.GIVE_KIT, 0, 0))
		return
	for entry: Array in ItemDB.debug_kit():
		var id: StringName = entry[0]
		var count: int = entry[1]
		var grade: int = entry[2] if entry.size() > 2 else -1
		player.inventory.add(id, count, grade)
	print("EVENSONG_ITEMS debug kit given: %s" % player.inventory.describe())


## F6: the next of the eight body actions toward the current aim, whatever is selected (offline).
func debug_next_action() -> void:
	if _in_session() or not player.controls or player.action_anim >= 0:
		return
	player.start_action(RigData.ACTION_ANIMS[_debug_action % RigData.ACTION_ANIMS.size()], &"debug")
	_debug_action += 1


## PROVISIONAL (not in the docs): how long a struck ore is not spoken of again, and how near a foe makes the blow his (px).
const ORE_AGAIN_TICKS: int = 10 * 60
const ORE_FOE_PX: float = 96.0
var _ore_quiet_until: int = 0


## A weapon or the axe struck an ore: says that a pickaxe digs it (and who sells one), on this machine, in a session too.
func _say_ore(item: StringName, target: Vector2i) -> void:
	if player == null or player.data == null or _ticks_run < _ore_quiet_until or Gear.base(item) == Mining.PICKAXE \
			or (Combat.attack_for(item) == null and Gear.base(item) != Forest.AXE):
		return
	var why: String = Mining.unmined(player.data, player.class_id(), player.inventory, target)
	if why.is_empty() or heretics_on(current_map).any(func(feet: Vector2) -> bool: return feet.distance_to(player.sim_position) < ORE_FOE_PX):
		return
	_ore_quiet_until = _ticks_run + ORE_AGAIN_TICKS
	if why == Mining.WHY_PICK and _x_takes(Mining.PICKAXE) and player.inventory.selected_stack().id == item:
		hud.refuse(NamesKo.with_swap(NamesKo.refusal(why)), false)
		return
	say_refused(why, "", false)


## M3a, offline: a pickaxe swing lands (Config.MINING_IMPACT_FRAME): mine the target (items/mining.gd).
## M4a: a weapon's hit frame attacks (Arena.player_attack); the pickaxe mines only when it is aimed at a
## wall or a wall's face (Combat.is_mining_swing) and not at someone before it (Arena.pick_points_at), and attacks otherwise.
func _on_action_impact(item: StringName, anim: int, target: Vector2i) -> void:
	if item == Dust.EARTH and player != null and Dust.refusal(player.data, player.sim_position, item, target).is_empty():
		sense_ore()  # R89: on the machine of the one who uses it, in a session too
	_say_ore(item, target)
	if _in_session() or player == null:
		return
	if Skills.is_skill(item):
		skill_impact(player, item)  # M9a
		return
	if Potions.is_drink(item):
		potion_impact(player, item, anim)  # M6a (M11a: the meat is eaten the same way)
		return
	if Capture.is_snare(item):
		capture_impact(player)  # M11b
		return
	if item == TorchThrow.TORCH:
		_throw_torch(target)
		return
	if purify_on and Purify.is_holy_water(item):
		holy_water_impact(player, target)  # M5b
		return
	if purify_on and Dust.is_dust(item):
		dust_impact(player, item, target)  # R89
		return
	var w: GameWorld = current_world()
	var fight: Arena = arenas[current_map] if ensure_combat(current_map) else null
	if farming_on and (item == Farming.HOE or item == Farming.WATERING_CAN or Arena.harvests(fight, player, item, target, player.action_aim)):
		farm_impact(player, item, target)  # M5a: the sickle aimed at a crop harvests instead of attacking
		return
	if Gear.base(item) == Forest.AXE:
		chop_impact(player, item, target)  # M7b: the axe chops the tree it is aimed at
		return
	if Gear.base(item) == Mining.PICKAXE and ensure_combat(current_map):
		var dug: int = arenas[current_map].dig_roots(player, item, target)  # R75: the miner digs a root out, attacking or mining
		if dug > 0 and CliOptions.lines():  # perf [17]
			print("EVENSONG_COMBAT roots dug n=%d at=%d,%d" % [dug, target.x, target.y])
	if Combat.attack_for(item) != null and (not Combat.is_mining_swing(w.data, item, target) \
			or (ensure_combat(current_map) and arenas[current_map].pick_points_at(player, item, player.action_aim))):
		_attack(player, item)
		return
	if Gear.base(item) != Mining.PICKAXE:
		return  # M7a: the tier-1 pickaxe mines as the pickaxe (no wear: mining power and cost unchanged)
	var r: Mining.Result = Mining.strike(w.data, player.sim_position, player.class_id(), player.inventory, target,
		Gear.playing_stack(player.inventory, player.action_slot, item))
	if r.why == Mining.WHY_NO_WALL:
		return  # a swing at open ground (the surface): nothing to report, as in M2
	w.apply_edits(r.edits)  # perf [6]: the cave redrawn once for the strike
	if player.skills_on and not r.broken.is_empty():
		player.skills.on_mined(player.class_id(), r.broken.size())  # M9a: the miner's endurance
	if CliOptions.lines():  # perf [17]
		print("EVENSONG_MINE at=%d,%d class=%s %s" % [target.x, target.y, player.class_id(),
			r.describe() if r.ok() else "refused: " + r.why])
	say_refused(r.why, "", false)


# --- M4a: combat (offline) ----------------------------------------------------------------------

## R82 (dungeon1-9, 사람이 정함 "시작 짐에 3개"): a new character's Config.START_TORCHES torches (● R11's merchant still sells them). Like the
## weapon, a saved character's own things replace them (CharacterSave.to_inventory).
## They go to the last free hotbar slot (beside the weapon's, Config.START_WEAPON_SLOT; out of the way of the first pickups, which fill the
## first free slots).
static func give_start_torches(p: Player) -> void:
	var inv: Inventory = p.inventory
	if Config.START_TORCHES <= 0 or inv.count_of(&"torch") > 0 or inv.add(&"torch", Config.START_TORCHES) > 0:
		return
	var at: int = -1
	for slot: int in inv.size():
		var s: ItemStack = inv.stack_at(slot)
		if s != null and s.id == &"torch":
			at = slot
			break
	for to: int in range(inv.hotbar_size - 1, at, -1):
		if inv.is_empty_slot(to):
			inv.move(at, to)
			return


## The class weapon (Config.CLASS_WEAPONS) into hotbar slot Config.START_WEAPON_SLOT (offline; SessionHost._equip for a new member).
## playtest start-1: `in_hand` (offline, Main.spawn; a session's members too, SessionHost._equip: the owner gets the selection with its
## inventory): and selected, so the first click swings it. A saved character's own selection comes after (CharacterSave.to_inventory); a
## weapon slot already filled changes nothing. The session tests' bot scripts that act on slot 1 say `select:1` first.
static func give_start_weapon(p: Player, in_hand: bool = false) -> void:
	var weapon: StringName = Combat.class_weapon(p.class_id())
	if weapon.is_empty() or not p.inventory.is_empty_slot(Config.START_WEAPON_SLOT):
		return
	if p.inventory.add(weapon, 1) == 0:
		for slot: int in p.inventory.size():
			var s: ItemStack = p.inventory.stack_at(slot)
			if s != null and s.id == weapon and slot != Config.START_WEAPON_SLOT:
				p.inventory.move(slot, Config.START_WEAPON_SLOT)
				break
	var placed: ItemStack = p.inventory.stack_at(Config.START_WEAPON_SLOT)
	if in_hand and placed != null and placed.id == weapon:
		p.inventory.select(Config.START_WEAPON_SLOT)


## An arena and a view for every map (offline only: a session, and a client that lost its host and
## plays on alone, have none yet, M4b). Spawns are repeatable from the world seed.
func setup_combat() -> void:
	combat_on = true
	for id: int in worlds:
		ensure_combat(id)


## Map `id`'s arena and view, (re)made when missing or when its world got other data (tests swap worlds).
func ensure_combat(id: int) -> bool:
	var w: GameWorld = _live_world(id)
	if not combat_on or w == null or w.data == null:
		return false
	var raw: Variant = combat_views.get(id, null)
	var v: CombatView = null
	if raw != null and is_instance_valid(raw):
		v = raw
	if arenas.has(id) and arenas[id].data == w.data and v != null and v.get_parent() == w:
		return true
	if v != null:
		v.clear()
		v.get_parent().remove_child(v)
		v.free()
	_share_collection(w)  # M11b
	_share_progress(w)  # M12a
	var a: Arena = Arena.new()
	a.setup(w.data, world_seed())
	Opening.at("arena", id)
	WorldRules.setup_arena(a, day_clock, spread, CliOptions.current())
	a.told.connect(_on_told.bind(id))
	if a.hauler != null:
		Hauler.ways(w.data.world_seed, w.data.size)  # while the world opens: 70 ms, up to 100, on the wide one
	a.third.on = true
	a.swat.ticks = Swat.TICKS
	a.road_on = true
	a.mixed_on = true
	a.mixed_as = CliOptions.current().test_mixed
	a.pairs_on = true
	a.pair_as = CliOptions.current().test_pair
	if BossSim.who_on(id) != &"":
		a.boss = BossFight.new()  # M12a: offline (a session's arenas have none until M12c)
		a.boss.setup_for(a, id, w.data.world_seed)  # the dungeon's own seed (a client playing on alone has the host's); 2-3: the saint below
		a.boss.test_hp = CliOptions.current().test_boss_hp
		a.boss.test_attack = maxi(BossSim.ATTACK_NAMES.find(CliOptions.current().test_boss_attack), BossSim.Attack.NONE)
		print("%s room %s" % [_boss_tag(a.boss), a.boss.describe()])
		if w.data.progress != null:
			w.data.progress.keep_fight(a.boss)
	if id == Config.MAP_SURFACE:
		a.herd = Creatures.new()  # M11a: offline (M11c: a session's is the host's, SessionHost._setup_combat)
		a.herd.setup(w.data, world_seed(), not CliOptions.current().test_no_creatures)
		w.show_rare_zone()  # M11b: the herd placed it
	arenas[id] = a
	Opening.at("rules, boss, herd", id)
	v = CombatView.new()
	v.name = &"Combat"
	v.creatures_by_owner = true  # perf [2]: step_creatures shows the herd after its step
	w.add_child(v)
	v.setup(a, w.entities)
	combat_views[id] = v
	Opening.at("fight's pictures", id)
	return true


## World `id` unless it is missing or freed (tests swap worlds).
func _live_world(id: int) -> GameWorld:
	var raw: Variant = worlds.get(id, null)
	if raw == null or not is_instance_valid(raw):
		return null
	var w: GameWorld = raw
	return w


## The players on map `map_id` in a fixed order (the local one first, then the allies).
func players_on(map_id: int) -> Array[Player]:
	var out: Array[Player] = []
	var w: GameWorld = _live_world(map_id)
	if w == null:
		return out
	if _in_session():
		# M5c: the session's players on that map as this machine has them (a client: the others drawn there).
		for slot: int in net.slots():
			var m: NetMember = net.members[slot]
			if m.map_id == map_id and m.player != null and is_instance_valid(m.player) and (m == net.local or m.player.visible):
				out.append(m.player)
		return out
	if player != null and is_instance_valid(player) and player.data == w.data:
		out.append(player)
	for a: Player in allies:
		if is_instance_valid(a) and a.data == w.data:
			out.append(a)
	return out


## The surface's weather now (Weather): --weather's; clear while --time pins the clock, for a screenshot and in a bench; a session's is NetSession's.
func weather() -> Weather:
	var o: CliOptions = CliOptions.current()
	if o.weather >= 0:
		return Weather.of(o.weather)
	var key: int = sky_day()
	var w: GameWorld = _live_world(Config.MAP_SURFACE)
	return Weather.at(w.data.world_seed, key, day_clock.ticks) if key >= 0 and w != null and w.data != null else Weather.new()


## The day the surface's sky goes by (Weather, FallingStar), -1 while there is none: a pinned clock, a screenshot, a bench, no surface.
func sky_day() -> int:
	var o: CliOptions = CliOptions.current()
	if day_clock.pinned or Weather.stands_still(o):
		return -1
	if _in_session():
		return net.sky_day()
	var w: GameWorld = _live_world(Config.MAP_SURFACE)
	if w == null or w.data == null:
		return -1
	return w.data.progress.day if w.data.progress != null else 1


## 2-3 (offline): one tick of the surface's clock (none while --time pins it), its light and the HUD's mark; a new phase is logged. R92: past its
## end a new day begins for the villagers' requests (only here: a loaded or set clock is no day gone by).
func step_day() -> void:
	var was: int = day_clock.ticks
	day_clock.step()
	if loaded != null and WorldProgress.day_began(was, day_clock.ticks):
		loaded.procession = null  # format-29: the file's procession was that night's (set at dusk, alive until the dawn is over): none from here
	var stood: Array[StringName] = VillageTales.standing(world_progress())  # the day's end takes away who was served on it
	if world_progress() != null and world_progress().pass_time(was, day_clock.ticks):
		print("EVENSONG_VILLAGE day=%d tier=%d" % [world_progress().day, world_progress().day_tier])
		_break_day(stood)
		if shop_open():
			hud.shop.queue_redraw()  # his money for the day is whole again
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if land != null and land.data != null:
		star.follow(land.data, _star_day(land.data), day_clock.ticks)
		shower.follow(land.data, sky_day(), day_clock.ticks)
		for e: EditLog.WorldEdit in star.landing(land.data, day_clock.ticks) + shower.landing(land.data, day_clock.ticks):
			land.apply_edit(e)
		for e: EditLog.WorldEdit in NoonFlock.grows(land.data, was, day_clock.ticks, bodies_on(Config.MAP_SURFACE), spread != null and not spread.entrance_open()):
			land.apply_edit(e)
		pilgrim.follow(land.data, _road_day(), day_clock.ticks)  # whichever map is shown
		for e: EditLog.WorldEdit in pilgrim.gift(land.data, day_clock.ticks):
			land.apply_edit(e)
		for e: EditLog.WorldEdit in EveningPot.gift(land.data, day_clock.ticks):
			land.apply_edit(e)
		EveningPot.feed(land.data, day_clock.ticks, players_on(Config.MAP_SURFACE))
		for e: EditLog.WorldEdit in fireflies.step(land.data, sky_day(), day_clock.ticks, bodies_on(Config.MAP_SURFACE)):
			land.apply_edit(e)
	_show_daylight()


## The morning of the day that just began, alone (Morning): put down on the surface, and kept for its notes. `stood`: whose things stood before it.
func _break_day(stood: Array[StringName]) -> void:
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if land == null or land.data == null:
		return
	var bodies: Array[Vector2] = []
	for p: Player in players_on(Config.MAP_SURFACE):
		bodies.append(p.sim_position)
	var farm: Farm = farms.get(Config.MAP_SURFACE)
	if visit != null:
		visit.night_end = lamp_night.ends(land.data)
		visit.night_his = true  # alone
		visit.night_felled = true
		visit.night_told_on = sky_day()
	var put: Callable = func(e: EditLog.WorldEdit) -> void:
		land.apply_edit(e)
		if farm != null and e.kind == EditLog.Kind.CELL:
			farm.sync_cell(e.cell)
	take_morning(Morning.break_on(land.data, stood, bodies, put, spread != null and not spread.entrance_open()))


## What this morning brought (alone, the host's: NetSession.day_broke, a guest's: _look_for_morning): told of by _note_daylight and _note_ring.
func take_morning(m: Morning) -> void:
	for line: String in m.says:
		print(line)
	_grown = m.grown
	_ring_at = m.ring_at
	_kept_at = m.kept_at
	if m.herbs_at.is_finite() and not _herbs_told:
		_herbs_at = m.herbs_at
	_reclaimed = m.reclaimed
	_tales_new = m.tales
	_tower_new = m.tower
	if visit != null and m.tower > Belfry.STAGES and visit.tower_on < 0:
		visit.tower_on = world_progress().day
	_ring_due = false


## A session's guest: a moment after a dawn, when the host's edits of that morning are here, the morning's note, and what else it brought read off the
## map once he is on the surface (Morning.look), as the host is told of it.
func _look_for_morning() -> void:
	var p: WorldProgress = world_progress()
	if net.role != NetSession.Role.CLIENT or p == null or net.client == null or net.client.hour == null or hud == null:
		return
	if _day_seen == 0:  # the day he came in on: no morning of his
		_day_seen = p.day
		net.client.sprung.clear()
	if p.day != _day_seen:
		_day_seen = p.day
		_morning_waits = MORNING_WAIT_TICKS
		if not _morning_look:  # (else he is below since an earlier one, and has yet to hear of what that brought too)
			_morning_stood = _stood_seen
			_stage_stood = _stage_seen
		_morning_look = false
	if net.client.hour.day <= p.day:  # (else the host's dawn is here before this machine's: what it brought is no news of yesterday's)
		_stood_seen = VillageTales.standing(p)
		_stage_seen = Belfry.stage(p)
	if NoonFlock.is_time(day_clock.ticks):  # what came up at midday is none of the next morning's
		for kin: StringName in NoonFlock.KEPT.keys() + [Reclaimed.GREW] + net.client.sprung.keys().filter(Reclaimed.is_at):
			net.client.sprung.erase(kin)
	if _morning_waits > 0 and net.client.hour.day >= p.day:  # the host's own dawn is here: what it brought came before that word
		_morning_waits -= 1
		if _morning_waits == 0:
			var up: bool = current_map == Config.MAP_SURFACE
			if visit != null and visit.tower_on < 0 and Belfry.stands(p) and _stage_stood <= Belfry.STAGES:
				visit.tower_on = p.day  # he may come up, and hear of it, on a later one
			hud.note(NamesKo.dawn(Morning.look(world.data, _morning_stood, net.client.sprung).grown if up else NamesKo.Grown.NONE), Config.DAWN_NOTE_MS)
			_waits_told = up
			_morning_look = true
	if _morning_look and current_map == Config.MAP_SURFACE and player != null and player.data == world.data:
		_morning_look = false
		var by_entrance: Dictionary[StringName, int] = {Morning.BY_ENTRANCE: net.client.sprung.get(Morning.BY_ENTRANCE, 0)}
		for by: Vector2i in Reclaimed.grew_by(net.client.sprung, world.data):
			Reclaimed.note_grew(by_entrance, world.data, by)
		take_morning(Morning.look(world.data, _morning_stood, by_entrance, _stage_stood))
		_ring_due = true
		net.client.sprung.clear()
		_note_ring()
		_note_road_morning()


## The day the pilgrims' road goes by (-1: none): the sky's, and with --test-road or --test-snuffer (alone) the world's own, for a screenshot too.
func _road_day() -> int:
	var asked: bool = CliOptions.current().test_road >= 0 or CliOptions.current().test_snuffer > 0
	return world_progress().day if asked and world_progress() != null and not _in_session() else sky_day()


## One tick of the pilgrims' road on the surface shown: the pilgrim, and twice a second where a lamp is wanted: on a day he is due till nightfall, and
## whenever a lantern is in the bag.
func step_road() -> void:
	var land: GameWorld = world if world != null and world.data != null and world.data.map_id == Config.MAP_SURFACE else null
	var day: int = _road_day()
	if land == null or not land.visible or day < 0:
		if day < 0:
			pilgrim.clear()
		else:
			pilgrim.hide()  # his night goes on (step_day)
		road_wanted.clear()
		_road_places.clear()
		return
	var here: Vector2 = player.sim_position if player.data == land.data and player.vitals.alive() else Vector2.INF
	var from: int = net.client.pilgrim_from(day) if net.role == NetSession.Role.CLIENT and net.client != null else Pilgrim.OWN
	pilgrim.step(land.entities, land.data, day, day_clock.ticks, here, from)
	if _ticks_run % ROAD_LOOK_TICKS != 0:
		return
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(land.data)
	var left: Array[PilgrimRoad.Post] = []
	if PilgrimRoad.comes(day) and day_clock.ticks < Config.DAY_TICKS and PilgrimRoad.followed(all, day).is_empty() or player.inventory.count_of(Building.LANTERN) > 0:
		left = PilgrimRoad.wanted(all)
	var places: Array = left.map(func(p: PilgrimRoad.Post) -> Vector2i: return p.at)
	if places != _road_places or _ticks_run % ROAD_TILES_TICKS == 0:
		_road_places = places
		road_wanted.clear()
		for p: PilgrimRoad.Post in left:
			var c: Vector2i = PilgrimRoad.spot(land.data, p)
			if c.x >= 0:
				road_wanted.append(c)
	_note_road(all, day)
	var a: Arena = arenas.get(Config.MAP_SURFACE, null)
	if a != null and a.snuffer != null and day_clock.ticks >= Config.DAY_TICKS:
		lamp_night.look(a.snuffer.him, _road_out.size())


## What the pilgrim left as he went (PilgrimRoad.thank), alone, on a host and on a guest: the world remembers one more place he thanked for. Whichever map
## is shown (a guest who has no surface yet hears of it there). Silver changes nothing the world keeps: a guest, told only that the pilgrim came, knows it by
## that.
func _note_thanks() -> void:
	var p: WorldProgress = world_progress()
	if p == null or net.role == NetSession.Role.CLIENT and (net.client == null or net.client.hour == null):
		return
	if p != _thanked_in:
		_thanked_on = 0
		_paid_seen = pilgrim.paid
		_guest_night = 0
	elif p.road != _thanked_for:
		_thanked_on = p.day
		_guest_night = -p.day  # a guest's clock may be behind: he has not left yet by it
	_thanked_in = p
	_thanked_for = p.road
	if net.role == NetSession.Role.CLIENT:
		if day_clock.ticks < Pilgrim.LEAVES and _guest_night != -p.day and net.client.pilgrim_from(p.day) > 0:
			_guest_night = p.day
		elif _guest_night == p.day and day_clock.ticks >= Pilgrim.LEAVES + THANKS_LATE_TICKS:
			_guest_night = 0
			pilgrim.paid = p.day
	if pilgrim.paid != _paid_seen:
		_paid_seen = pilgrim.paid
		if hud != null:
			hud.note(NamesKo.road_gift(&"", Pilgrim.SILVER), Config.NOTE_GOAL_MS)
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if _thanked_on > 0 and land != null and land.data != null and hud != null:
		hud.note(NamesKo.road_gift(Pilgrim.crystal(land.data.world_seed, _thanked_on)), Config.NOTE_GOAL_MS)
		_thanked_on = 0


## The road's words: a lamp of it that was set up, and by night whether the pilgrim comes (the morning's: _note_road_morning).
func _note_road(all: Array[PilgrimRoad.Post], day: int) -> void:
	var was: Dictionary[Vector2i, bool] = _road_lit
	_road_lit = {}
	for p: PilgrimRoad.Post in all:
		_road_lit[p.at] = p.lamp.x >= 0
	if hud == null or all.is_empty():
		return
	var dark: Dictionary[Vector2i, bool] = _road_out
	_road_out = {}
	var relit: bool = false
	var gone: Vector2 = Vector2.INF
	for p: PilgrimRoad.Post in all:
		if p.out.x >= 0:
			_road_out[p.at] = true
			if was.get(p.at, false):
				gone = Morning.middle_px(p.out)
		elif p.lamp.x >= 0 and dark.has(p.at):
			relit = day_clock.ticks >= Config.DAY_TICKS  # else the dawn did it
			was[p.at] = true  # no lamp the more
	if gone.is_finite():
		hud.recount(&"road_lamp", NamesKo.road_out(gone - player.sim_position), true, Config.NOTE_GOAL_MS)
	if relit:
		hud.recount(&"road_lamp", NamesKo.ROAD_RELIT, true)  # in place of the one above
	for p: PilgrimRoad.Post in all:
		if p.lamp.x >= 0 and not was.get(p.at, true):
			var left: int = all.filter(func(o: PilgrimRoad.Post) -> bool: return o.road == p.road and o.stretch == p.stretch and o.lamp.x < 0).size()
			hud.note(NamesKo.ROAD_LAMP.format({"n": left}) if left > 0 else NamesKo.ROAD_STRETCH)
	if not PilgrimRoad.comes(day) or day_clock.ticks < Pilgrim.SETS_OUT or day_clock.ticks >= Pilgrim.LEAVES:
		return
	var stands: Vector2i = Vector2i(day, pilgrim.night)
	if ROAD_WORDS.has(pilgrim.night) and stands != _road_told:
		_road_told = stands
		hud.note(ROAD_WORDS[pilgrim.night], Config.NOTE_GOAL_MS)
		print("EVENSONG_ROAD day=%d lamps=%d night=%s" % [day, _road_lit.values().count(true), Pilgrim.Night.keys()[pilgrim.night]])


## The morning of a day the pilgrim is due: how many lamps are wanted, and which way; and to who never had one, where a lamp is made. After the dawn's own.
func _note_road_morning() -> void:
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if land == null or land.data == null or player == null or not PilgrimRoad.comes(_road_day()):
		return
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(land.data)
	if all.is_empty():
		if PilgrimRoad.too_short(land.data):
			hud.note_later(NamesKo.ROAD_SHORT)
		return
	var left: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(all)
	var known: bool = not PilgrimRoad.followed(all, _road_day()).is_empty()
	hud.note_while(func() -> String:
		var way: Vector2 = Villagers.feet(left[0].at) - (player.sim_position if player.data == land.data else land.data.altar_center_px()) if not left.is_empty() \
			else Vector2.ZERO
		return NamesKo.road_wants(way, left.size(), known))
	if not left.is_empty() and not known:
		_note_lantern_how()


func _note_lantern_how() -> void:
	hud.note_while(func() -> String: return NamesKo.LANTERN_HOW if not player.inventory.has_seen(&"lantern") else "")


## The first time the ground breathes in the local player's sight (Breath), once a game: what it is, and what stills it.
var _breath_noted: bool = false


func _note_breath() -> void:
	_note_spill()
	var a: Arena = arena_here() if not _breath_noted and current_map == Config.MAP_DUNGEON2 else null
	if a == null or not a.pools.any(func(pool: Arena.Fire) -> bool: return pool.rising() and Breath.in_view(a, player, pool.pos)):
		return
	_breath_noted = true
	hud.note(NamesKo.GROUND_BREATHES, Config.NOTE_GOAL_MS)


## The same of the third dungeon's lava (LavaSpill).
var _spill_noted: bool = false


func _note_spill() -> void:
	var a: Arena = arena_here() if not _spill_noted and current_map == Config.MAP_DUNGEON3 else null
	if a == null or not a.pools.any(func(pool: Arena.Fire) -> bool: return pool.rising() and LavaSpill.seen_by(a, player, Vector3(pool.pos.x, pool.pos.y, 0.0))):
		return
	_spill_noted = true
	hud.note(NamesKo.LAVA_SPILLS, Config.NOTE_GOAL_MS)


## The first time a root swallows its spit by this player's blow (Gulp), once a game: what did that, and how one who shoots from afar comes to it. Nothing else
## tells of it.
var _gulp_noted: bool = false


func _note_gulp() -> void:
	var a: Arena = arena_here() if not _gulp_noted and current_map == Config.MAP_DUNGEON2 else null
	if a == null or not a.bursts.any(func(b: Arena.Burst) -> bool: return b.kind == Arena.BurstKind.GULP and b.owner_id == player.get_instance_id()):
		return
	_gulp_noted = true
	hud.note(NamesKo.ROOT_GULPED, Config.NOTE_GOAL_MS)


## The first time a root's spit bursts a bloated one in the local player's sight (Config.SPIT_BURSTS_BLOATED), once a game: what that was, and how it is had on purpose.
var _belly_noted: bool = false


func _note_belly() -> void:
	if _belly_noted or current_map != Config.MAP_DUNGEON2 or arena_here() == null:
		return
	var v: CombatView = combat_view_here()
	if v == null or v.kinds_view == null or v.kinds_view.belly_at == Vector2.INF:
		return
	if Breath.in_view(arena_here(), player, v.kinds_view.belly_at):
		_belly_noted = true
		hud.note(NamesKo.SPIT_BURST, Config.NOTE_GOAL_MS)
	v.kinds_view.belly_at = Vector2.INF


## R92: one tick of the oak village's people, on any machine that shows it: where the clock puts them (Villagers), those whose house stands. A
## surface opened or received (its data is new) gets them anew; in a session the host takes what is handed over (VillagerTalk.Visit.alone off). They block nothing.
func step_folk() -> void:
	if world == null or world.data == null:
		return
	if world.data != _folk_data:
		_folk_data = world.data
		if folk != null:
			folk.clear()
		folk = null
		feast = false
		_feast_wait = 0
		# A guest gets the surface anew each time it comes up: the same world, so what was told stays told and the talk goes on.
		var kind: int = Village.kind_of(world.data)
		if visit != null and visit.world_seed == world.data.world_seed and _folk_kind == kind:
			visit.data = world.data
			visit.alone = not _in_session()
		else:
			visit = VillagerTalk.Visit.new(world.data.world_seed, not _in_session(), world.data) if Village.grows(kind) else null
			if visit != null:
				visit.renown.mind(vow, player.class_id(), null)  # what he does below before he is first up here is news
			hello = VillagerHello.new()
			straw_word = StrawWord.new()
			lamp_night = LampNight.new()
			_plots_told.clear()
			_plots_waited = 0
		_folk_kind = kind
		if Village.grows(kind):
			var l: Village.Layout = Village.layout_of(world.data)
			folk = VillagerFolk.new()
			folk.setup(world.entities, l.villagers, Village.origin_of(world.data), l.altar, world.data.world_seed)
	if folk == null or not world.visible or net.role == NetSession.Role.CLIENT and (net.client == null or net.client.hour == null):
		feast = false
		_feast_wait = 0
		_village_calls = &""
		_tower_calls = &""
		_potion_asked = &""
		_step_table(false)
		return  # hidden, or the host's hour is not here yet (_show_daylight)
	var here: bool = player.data == world.data and player.vitals.alive() and not player.ui_locked
	folk.altar_at(world.data.altar_rect)
	folk.first_day(_first_morning(), world.spawn_point(0), hello.waits)
	var stand: Array[StringName] = world.village.standing_plots()
	if visit != null and visit.turns_midday(day_clock.ticks, world_progress()):
		hello.forget(visit.late)
	_feast_wait -= 1
	if _feast_wait < 0:
		_feast_wait = 29
		_look_for_feast(stand)
		folk.rain_at(_rains_today())
		if visit != null:
			visit.today = sky_day()
			visit.among_others = _in_session()
			visit.own_class = player.class_id()
			visit.pilgrim_tonight = PilgrimRoad.comes(_road_day()) and day_clock.ticks < Config.DAY_TICKS and world_progress() != null and world_progress().road == 0 \
				and not PilgrimRoad.posts(world.data).is_empty()  # not with the altar by the way down, where no road is left
			visit.by_altar = folk.stands_by(&"farmer", world.data.altar_center_px(), ORDER_ALTAR_PX)
			visit.hunts = player.class_id() == Config.HUNTER_CLASS
			visit.hunter_about = _plays_here(Config.HUNTER_CLASS)
			if _in_session():
				visit.hears_of_lamps(world_progress())
			visit.lamps_together = LampEvening.awaits(world.data, visit.today) and LampHelp.comes(world.data, visit.today)
			# no word of it once they are out themselves
			visit.lamps_tonight = day_clock.ticks < (LampEvening.FROM if visit.lamps_together else LampEvening.UNTIL) and LampEvening.awaits(world.data, visit.today)
			visit.stars_tonight = visit.today >= 0 and StarShower.night_of(world.data.world_seed) == visit.today \
				and day_clock.ticks < Config.DAY_TICKS
			visit.deer_tomorrow = DeerHerd.side_of(world.data.world_seed, visit.today + 1) if visit.today >= 0 and DeerHerd.comes_on(visit.today + 1) else -1
			visit.mind(world_progress())
			visit.renown.mind(vow, player.class_id(), player.inventory)
		_village_calls = visit.calls(world_progress(), folk.outside, day_clock.phase() == DayClock.Phase.DUSK) if visit != null and not _first_morning() else &""
		_tower_calls = visit.share_held(world_progress(), player.inventory, folk.outside) if visit != null else &""
		_potion_asked = visit.potion_asked(world_progress(), player.inventory) if visit != null else &""
		for id: StringName in VillageTales.THINGS:
			world.village.show_tale(id, VillageTales.stands(world_progress(), id))
		world.village.show_belfry(world_progress())
	if visit != null:
		visit.step()
	folk.light(lamp_evening.errands)
	folk.step(day_clock.ticks, stand, player.sim_position if here else Vector2.INF)
	_step_hello(here)
	_step_order(here)
	_step_straw(here)
	_step_table(here)
	if _ticks_run % Village.RAISE_RETRY_TICKS == 0:
		_note_waiting_plots()
		_note_moved()


## IMPL: how often the bag is looked at for what the villagers asked for (ticks).
const ERRAND_TICKS: int = 10


## IMPL: what comes into the bag or goes out of it so long after he laid something down, had a chest open or lay dead is the same things moved about, not
## gathered (ticks: longer than a session's host takes to answer).
const BAG_MOVED_TICKS: int = 60
var _bag_moved: int = -BAG_MOVED_TICKS


## Something a villager asked for came into the bag, on any map: a note says how much of it there is by now (VillagerTalk.Visit.gathered, and
## gathered_shares for the bell tower).
func _note_errands() -> void:
	var p: WorldProgress = world_progress()
	if visit == null or hud == null or p == null:
		return
	for e: VillagerTalk.Errand in visit.gathered(p, player.inventory):
		hud.recount(e.item, NamesKo.errand(e.who, e.item, e.have, e.need), e.have >= e.need)
		print("EVENSONG_VILLAGE errand id=%s item=%s have=%d need=%d" % ["+".join(e.who), e.item, e.have, e.need])
	if chest_open() or not player.vitals.alive():
		_bag_moved = _ticks_run
	for e: VillagerTalk.Errand in visit.gathered_shares(p, player.inventory, absi(_ticks_run - _bag_moved) < BAG_MOVED_TICKS):
		if _tower_row == e.item and e.have < e.need:
			continue  # the row stands there and counts it
		hud.recount(e.item, NamesKo.tower_count(e), e.have >= e.need)
		print("EVENSONG_BELFRY count=%s item=%s have=%d need=%d" % [e.who[0], e.item, e.have, e.need])


## The evening's pot (EveningPot), as this machine has the day and the clock: the picture on the surface shown, and a note on any map as the last one is served
## and as it is hung. Of a world just opened, or a session just joined, only the second is told.
func _look_for_pot() -> void:
	var p: WorldProgress = world_progress()
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if p == null or land == null or land.data == null or net.role == NetSession.Role.CLIENT and (net.client == null or net.client.hour == null):
		return
	var hung: bool = EveningPot.hangs(land.data, day_clock.ticks)
	if hung and _in_session() and net.role == NetSession.Role.CLIENT:
		p.mark(WorldProgress.MARK_POT)  # a guest's own copy (the host's has it): there till dawn, whoever moves in
	evening_pot.show(hung and land.visible, land.entities, land.data)
	var served: bool = hung or EveningPot.all_served(land.data)
	if p != _pot_in:
		_pot_in = p
		_pot_served = p.day if served else 0
		_pot_hung = 0
	if hud == null:
		return
	if served and _pot_served != p.day:
		_pot_served = p.day
		if not hung:
			var day: int = p.day  # after the thanks for the last one
			hud.note_while(func() -> String: return NamesKo.POT_TONIGHT if world_progress() == p and p.day == day and _pot_hung != day else "")
	if hung and _pot_hung != p.day:
		_pot_hung = p.day
		hud.note_while(_pot_words.bind(p.day))  # the procession of that dusk comes first
		print("EVENSONG_POT day=%d ticks=%d" % [p.day, day_clock.ticks])


## What is said of the pot of day `day`: nothing once it is gone, he had his soup or stands by it.
func _pot_words(day: int) -> String:
	var p: WorldProgress = world_progress()
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if p == null or land == null or land.data == null or p.day != day or not EveningPot.hangs(land.data, day_clock.ticks) or player.meal.potted == day:
		return ""
	var c: Vector2i = EveningPot.places(land.data)[0]
	if player.data == land.data and c != EveningPot.NOWHERE and player.sim_position.distance_to(Villagers.feet(c)) <= EveningPot.REACH:
		return ""
	if LastEvening.on(land.data) and not EveningPot.all_served(land.data):
		return NamesKo.POT_HANGS_BARE
	return NamesKo.pot_hangs(EveningPot.crystal(land.data.world_seed, day))


## The evening the village's lamps are lit by hand (LampEvening), and the tiles of those that are out, for whoever shows them (View3D). Every tick, whichever
## map is shown: its hour goes on. Who is below then hears nothing, and is told once as he comes up while there is time.
var lamp_evening: LampEvening = LampEvening.new()
var lamps_out: Array[Vector2i] = []
var _lamps_said: int = -1  # the day he was told on


func step_lamps() -> void:
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	var data: WorldData = land.data if land != null else null
	if not net.is_host():  # the session's is stepped there (SessionHost._step_day)
		var told: int = net.client.lamps_on(sky_day()) if net.role == NetSession.Role.CLIENT and net.client != null else LampEvening.OWN
		lamp_evening.step(data, sky_day(), day_clock.ticks, told)
	lamps_out.clear()
	if data == null:
		return
	if land.village != null and land.village.show_lamps(lamp_evening.bright()):
		land.lighting.again()
	if not land.visible:
		lamp_evening.seen()  # he is below: he is not told
		return
	_tell_lamps()
	for i: int in lamp_evening.wanted():
		lamps_out.append(Aim.feet_cell(lamp_evening.posts[i].foot))
	if hud != null and not lamp_evening.waiting.is_empty() and day_clock.ticks < LampEvening.UNTIL and _lamps_said != sky_day():
		_lamps_said = sky_day()
		hud.recount(&"lamps", NamesKo.lamps(lamp_evening.lit(), lamp_evening.total, true), true, Config.NOTE_GOAL_MS)  # no count yet, which would go first (Hud)


## F beside a lamp of the village that is out, on their evening. In a session the host is asked, and everybody sees it burn once it does.
func _light_lamp(i: int) -> void:
	if _in_session():
		net.queue_op(request(NetProtocol.Op.LAMP, i))
		return
	lamp_evening.light(i)
	_tell_lamps()


## The lamps lit by hand since the last look, whoever lit them: heard where they stand, counted, and with the last the villagers hop.
func _tell_lamps() -> void:
	if lamp_evening.fresh.is_empty():
		return
	var last: bool = lamp_evening.waiting.is_empty()
	var steps: PackedInt32Array = SfxScene.LAMP_STEPS
	for i: int in lamp_evening.fresh:
		Sfx.play(&"lamp_lit", lamp_evening.posts[i].foot, steps[(steps.size() - 1) * lamp_evening.lit() / maxi(lamp_evening.total, 1)])
		if folk != null and lamp_evening.by.has(i):
			folk.hop(lamp_evening.by[i])
	lamp_evening.fresh.clear()
	if hud != null:
		hud.recount(&"lamps", NamesKo.lamps(lamp_evening.lit(), lamp_evening.total, false), last, Config.NOTE_GOAL_MS)
	if last and folk != null:
		for n: int in VillagerTalk.IDS.size():
			folk.hop(VillagerTalk.IDS[n], n * 6)
		if visit != null and net.role != NetSession.Role.CLIENT and world_progress().tale(LampHelp.KEY) == LampHelp.AFTER:
			visit.promise()
			var by: StringName = folk.near(player.sim_position, Vector2.ZERO, true, Config.VILLAGER_WELCOME_HELLO_PX)
			if not by.is_empty():  # else whoever he meets next (Visit.tells_of_promise): most lamps stand far from where they are by then
				folk.say(by, visit.tells_of_promise())


var evening_pot: EveningPot = EveningPot.new()
var _pot_in: WorldProgress = null  # the world whose days these are: when everybody was seen served, and the pot hung
var _pot_served: int = 0
var _pot_hung: int = 0


## Whether today is the first day of a new world. A file from before the days were counted says so too: its altar is raised by then.
func _first_morning() -> bool:
	var p: WorldProgress = world_progress()
	return sky_day() == 1 and p != null and p.day_tier == 0


## Whether villager `id`, whose call he has heard before, may say something of the day in its place: by day, with the altar standing, and while the row under the
## next step's line tells him that this one asks for something. F has the request first either way.
func _may_remark(id: StringName) -> bool:
	return day_clock.phase() == DayClock.Phase.DAY and world.data.altar_rect.has_area() and hud != null and hud.next_step_shown() \
		and (hud.next_hint == asks_row(id) or hud.next_step[1] == asks_row(id))


## A villager who sees the local player for the first time today says hello (VillagerHello). `here`: he is on the surface, up, with no panel open.
func _step_hello(here: bool) -> void:
	if visit == null:
		return
	var busy: bool = player.carrying_altar or player.prayer_role != Prayer.Role.NONE or _in_fight(player)
	var p: WorldProgress = world_progress()
	var id: StringName = hello.step(folk, world.data, player.sim_position if here and not busy else Vector2.INF, visit.today,
		func(who: StringName) -> bool: return p != null and not hello.is_known(who, p.day) and visit.brings(who, p, player.inventory))
	if id.is_empty():
		return
	if hello.brought:
		hello.knows(id, p.day)
		folk.hail(id, NamesKo.villager_brought(id, p.day))
		print("EVENSONG_VILLAGE brought id=%s" % id)
		return
	var asks: bool = visit.open_request(id, p) != null  # not told yet: who talked to it today is greeted no more
	var tonight: String = visit.tells_of_stars(id, p)
	if tonight.is_empty():
		tonight = visit.tells_of_lamps(id, p)
	if tonight.is_empty():
		tonight = visit.tells_of_promise()
	if tonight.is_empty():
		tonight = visit.tells_of_pilgrim(id, p)
	if tonight.is_empty():
		tonight = visit.tells_of_arms(id, p, player.inventory)
	if tonight.is_empty():
		tonight = visit.tells_of_ground(id, p)
	if tonight.is_empty():
		tonight = visit.tells_of_new_rare(id, p)
	if tonight.is_empty():
		tonight = visit.tells_of_deer(id, p)
	if tonight.is_empty() and not asks:  # who wants something of him says that first
		tonight = visit.tells_of_night(p)
	if tonight.is_empty():
		tonight = NamesKo.villager_hello(id, asks, day_clock.phase(), weather().kind(), visit.today)
		if asks and visit.hears(tonight) and _may_remark(id):
			tonight = visit.remark(id, p, day_clock.phase(), weather().kind())
	folk.hail(id, tonight)
	print("EVENSONG_VILLAGE hello id=%s asks=%s" % [id, asks])


## PROVISIONAL: the farmer says his word on the altar's nine lamps so near to it, to who is so near him (a hello's reach
## to who has had none today: that goes first), once it has been still for so long (ticks): a first evening has its warning of the night, a favour's thanks
## and what he gets ready.
const ORDER_ALTAR_PX: float = 8.0 * Config.TILE  # his evening places are 3 to 6.6 off, his garden and the way from it 10 and more
const ORDER_SEES_PX: float = 5.0 * Config.TILE  # he turns to who is this near (VillagerFolk.step)
const ORDER_STILL_TICKS: int = 3 * 60
const ORDER_PILGRIM_PX: float = 14.0 * Config.TILE  # the pilgrim, who speaks for himself, walks so far while the farmer's bubble stands
var _order_still: int = 0


## That word (VillagerTalk.Visit.order_due), on this machine only: while no note stands, nobody speaks and he is at nothing else; else on another evening.
func _step_order(here: bool) -> void:
	if visit == null or day_clock.phase() == DayClock.Phase.DAY or not visit.order_waits(world_progress()) \
			or not visit.order_due(world_progress(), day_clock.phase(), weather().kind()):
		_order_still = 0
		return
	var still: bool = here and hud != null and hud.quiet() and not player.carrying_altar and player.prayer_role == Prayer.Role.NONE and not _in_fight(player) \
		and not hud.fighting and not SpeechBubble.anyone(world.entities) \
		and not (is_instance_valid(pilgrim.view) and pilgrim.view.position.distance_to(player.sim_position) <= ORDER_PILGRIM_PX)
	_order_still = _order_still + 1 if still else 0
	var near: float = ORDER_SEES_PX if hello.has_met(&"farmer", visit.today) else VillagerHello.REACH_PX
	if _order_still < ORDER_STILL_TICKS or not folk.can_say(&"farmer", player.sim_position, near):
		return
	_order_still = 0
	folk.hail(&"farmer", visit.tells_of_order(&"farmer", world_progress(), day_clock.phase(), weather().kind()))
	print("EVENSONG_VILLAGE order day=%d" % world_progress().day)


## A number stands over the farmer's scarecrow since the last tick: he may have a word on it (StrawWord).
func _step_straw(here: bool) -> void:
	var view: CombatView = combat_view_here() if current_map == Config.MAP_SURFACE else null  # a session's is its own, and a guest's a new one each time he comes up
	var straw: Straw = view.straw if view != null else null
	if straw == null or straw.shown == _straw_shown:
		return
	_straw_shown = straw.shown
	if visit == null or not here or straw.shown == 0:
		return
	var word: StrawWord.Word = straw_word.struck(visit.today, straw.shown_item, straw.shown_amount)
	if word == StrawWord.Word.NONE or not folk.can_say(&"farmer", player.sim_position, StrawWord.SEES_PX):
		return
	straw_word.tells(word)
	folk.hail(&"farmer", visit.of_straw(word))
	print("EVENSONG_VILLAGE straw word=%s item=%s" % [StrawWord.Word.find_key(word), straw.shown_item])


## Whether the local player `p` is being hit, or in the middle of a weapon's blow or a skill (not of the field's work: the sickle on a crop, Arena.harvests).
func _at_arms(p: Player) -> bool:
	var blow: bool = p.action_anim >= 0 and (not p.action_skill.is_empty() or Combat.attack_for(p.action_item) != null) \
		and not Arena.harvests(arena_here(), p, p.action_item, p.action_cell, p.action_aim)
	return p.vitals.hurt_ticks > 0 or p.vitals.flash_ticks > 0 or blow


## Whether player `p` is being hit, dashes or is in the middle of a blow or a tool's work.
func _in_fight(p: Player) -> bool:
	return p.vitals.hurt_ticks > 0 or p.vitals.flash_ticks > 0 or p.vitals.dash_ticks > 0 or p.action_anim >= 0


## One tick of the local player in the village's dance (DanceAlong), on this machine only: his figure's hop, and a word from the nearest dancer the first
## time in a day that he went round with them. Nothing while he is hit or fights, is down, carries, prays or has a panel open.
func step_dance() -> void:
	var there: bool = feast and world.visible and player.data == world.data
	if not there:
		along.rest()
	else:
		var free: bool = player.vitals.alive() and not player.ui_locked and not player.carrying_altar and player.prayer_role == Prayer.Role.NONE
		if along.step(day_clock.ticks, player.sim_position, world.data.altar_center_px(), free, _in_fight(player)) and _along_said != sky_day() \
				and not SpeechBubble.anyone(world.entities):  # else after another turn
			_along_said = sky_day()
			var who: StringName = folk.near(player.sim_position, Vector2.ZERO, true, INF)
			var word: String = NamesKo.FEAST_ALONG.get(who, "")
			folk.say(who, word)
			print("EVENSONG_DANCE day=%d who=%s" % [_along_said, who])
	player.character.rig.position.y = -roundf(along.hop)
	_step_dance_too(there)


## The others in the same dance, seen on this machine to hop as each sees himself. Without a word: that is on his own.
func _step_dance_too(there: bool) -> void:
	var now: Dictionary[int, DanceAlong] = {}
	for p: Player in players_on(Config.MAP_SURFACE) if there else [] as Array[Player]:
		if p == player:
			continue
		var id: int = p.get_instance_id()
		var his: DanceAlong = _along_too.get(id)
		if his == null:
			his = DanceAlong.new()
			his.high = along.high
		his.step(day_clock.ticks, p.sim_position, world.data.altar_center_px(), p.vitals.alive() and not p.carrying_altar
			and p.prayer_role == Prayer.Role.NONE, _in_fight(p))
		p.character.rig.position.y = -roundf(his.hop)
		now[id] = his
	for id: int in _along_too:
		var gone: Player = instance_from_id(id) as Player if not now.has(id) and is_instance_id_valid(id) else null
		if gone != null:
			gone.character.rig.position.y = 0.0
	_along_too = now


## One name at a time of those who live or stay in the village (its people, the pilgrim, the creatures): whom F would speak to or stroke, with nobody
## there the nearest's. Side by side they lay over each other.
func _name_one() -> void:
	var tags: Array[HeadName] = []
	if folk != null:
		tags.append_array(folk.tags())
	if is_instance_valid(pilgrim.view):
		tags.append(pilgrim.view.tag)
	if beasts != null:
		tags.append_array(beasts.tags())
	var small: Array[LostHare] = [hare, fawn]
	small.append_array(field_hares.hares)
	for its: LostHare in small:
		if its.me != null and is_instance_valid(its.me.tag):
			tags.append(its.me.tag)
	var best: HeadName = _f_name()
	if best != null:
		HeadName.only(tags, best)
	else:
		best = HeadName.only_nearest(tags, player.sim_position, _named if is_instance_valid(_named) else null, VillagerFolk.NAME_KEEP_PX)
	if world == null or not SpeechBubble.anyone(world.entities):  # who speaks shows no name: his is not another's for that
		_named = best


## The name of the villager or the creature that F is for now (FKey.press) or was a moment ago, shown unless it speaks; null: F is for neither (dead, or
## for a downed player beside him: revive_wins).
func _f_name() -> HeadName:
	if player.data == null or not player.vitals.alive():
		_f_left = 0
		return null
	var cell: Vector2i = Aim.target_cell(player.sim_position, player.aim_sector)
	var who: StringName = FKey.villager(player, cell, folk)
	var creature: VillageBeasts.Beast = FKey.beast(player, cell, beasts)
	if creature == null and FKey.strokes_hare(player, cell, _small_one(player, cell)):
		creature = _small_one(player, cell).me
	var does: FKey.Does = FKey.Does.NOTHING if who.is_empty() and creature == null else _pressed(player, cell)
	if revive_wins(player, does):
		_f_left = 0
		return null
	if does == FKey.Does.VILLAGER or does == FKey.Does.BEAST:
		_f_who = who if does == FKey.Does.VILLAGER else &""
		_f_creature = creature if _f_who.is_empty() else null
		_f_left = F_NAME_TICKS
	else:
		_f_left = maxi(_f_left - 1, 0)
	if _f_left == 0:
		_f_creature = null
		return null
	if _f_creature != null:
		return _f_creature.tag if is_instance_valid(_f_creature.tag) else null
	return folk.name_him(_f_who, player.sim_position) if folk != null else null


## Twice a second: this morning's tracks of a rare creature (RareTracks), on any machine that shows the surface, whoever plays there.
func step_tracks() -> void:
	if world == null or world.data == null or world.data.map_id != Config.MAP_SURFACE or world.visible and _ticks_run % 30 != 0:
		return
	var day: int = maxi(sky_day(), 0)
	var plain: float = RareTracks.plain(day_clock.ticks)
	if not world.visible or net.role == NetSession.Role.CLIENT and (net.client == null or net.client.hour == null):
		plain = 0.0  # hidden: put away, not to be seen for a moment on another day
	if plain <= 0.0:
		_tracks_for = []
		world.show_tracks(&"", [], 0.0)
		return
	var kind: StringName = RareTracks.kind_of(world.data, day)
	var asked: Array = [world.data.get_instance_id(), day, kind, world.data.altar_rect, WorldProgress.radius_px(world.data)]
	if asked != _tracks_for:  # not again as things are built: they were there first
		_tracks_for = asked
		_tracks = RareTracks.prints(world.data, day)
		if not _tracks.is_empty():
			print("EVENSONG_TRACKS day=%d kind=%s at=%s" % [day, kind, (_tracks[0].at / Config.TILE).floor()])
	world.show_tracks(kind, _tracks, plain)


## The archer of a world from before the classes had their pages is told, once, that his arrows ask for more than they did.
func _say_arrows() -> void:
	var c: Collection = world_collection()
	if c == null or hud == null or _ticks_run % Config.COLLECTION_LOOK_TICKS != 0 or player.class_id() != Config.COLLECTION_CLASS or not c.arrows_dimmed():
		return
	c.told_dimmed()
	hud.note(NamesKo.arrows_dimmed(c.page_count(Config.COLLECTION_CLASS)), Config.NOTE_GOAL_MS)


## What the closed room round this machine's player is (Shelter), for the HUD's sign, told of the first time in a session: a shelter, and what
## keeps a closed room from being one. In the altar's light, which heals faster, no word of it.
func _look_for_shelter() -> void:
	if hud == null:
		return
	var shown: GameWorld = current_world()
	if shown != null and shown.lighting != null:
		_hearth.step(shown.lighting.torches, _hearth_at if player != null and shown.data == player.data else Vector2.INF,
			DayClock.torch_scale_at(day_clock.darkness()) if current_map == Config.MAP_SURFACE else 1.0)
	if _ticks_run % Config.SHELTER_LOOK_TICKS != 0:
		return
	var now: Shelter.State = Shelter.State.NONE
	if player != null and player.data != null and player.vitals.alive() and not SafeZone.for_world(player.data).is_in_safe_zone(player.sim_position):
		now = Shelter.look(player.data, Aim.feet_cell(player.sim_position))
	hud.show_shelter(now == Shelter.State.SHELTER)
	_hearth_at = Shelter.middle_of(player.data, Aim.feet_cell(player.sim_position)) if now == Shelter.State.SHELTER else Vector2.INF
	if now == _shelter:
		return
	_shelter = now
	if now == Shelter.State.SHELTER:
		print("EVENSONG_SHELTER in map=%d" % player.data.map_id)
	if now == Shelter.State.NONE or _shelter_said.has(now):
		return
	_shelter_said[now] = true
	match now:
		Shelter.State.SHELTER:
			hud.note(NamesKo.SHELTER_FIRST, Config.NOTE_GOAL_MS)
		Shelter.State.CLOSED_DARK:
			hud.note(NamesKo.SHELTER_DARK)
		Shelter.State.BY_WAY:
			hud.note(NamesKo.SHELTER_BY_WAY)
		Shelter.State.BY_BOSS:
			hud.note(NamesKo.SHELTER_BY_BOSS)


## One tick of the captured creatures that live in the altar's light (VillageBeasts), on any machine that shows the surface; one that has just come is
## told of.
func step_beasts() -> void:
	if world == null or world.data == null or world.data.map_id != Config.MAP_SURFACE:
		return
	if world.data != _beasts_data:
		if beasts != null:
			beasts.clear()
		beasts = VillageBeasts.new()
		_beasts_data = world.data
		_beasts_met = false
	beasts.mind_away(world.data, player.sim_position if player.data == world.data else Vector2.INF)
	if not world.visible or net.role == NetSession.Role.CLIENT and (net.client == null or net.client.hour == null):
		beasts.rest()
		return
	if CliOptions.current().test_greet == "stroke" and not beasts.beasts.is_empty():
		beasts.beasts[0].stroked = VillageBeasts.STROKE_TICKS / 2 + 1  # at its brightest
	var here: bool = player.data == world.data and player.vitals.alive()
	if _at_arms(player):
		beasts.let_go()
	beasts.lead_day = sky_day()
	beasts.sky.star = star
	beasts.sky.shower = shower
	for k: StringName in beasts.step(world.entities, world.data, maxi(sky_day(), 0), day_clock.ticks, player.sim_position if here else Vector2.INF,
			_ticks_run if day_clock.pinned else -1):
		if _beasts_met and hud != null:
			hud.note(NamesKo.beast_came(k), Config.NOTE_GOAL_MS)
	_beasts_met = true


## One tick of the hare (LostHare) on the map this machine shows: below while it is to be brought up, by the farmer's garden from then on.
func step_hare() -> void:
	var w: GameWorld = current_world()
	var p: WorldProgress = world_progress()
	if w == null or w.data == null or not w.visible or p == null:
		hare.rest()
		return
	var feet: Vector2 = player.sim_position if player.data == w.data and player.vitals.alive() else Vector2.INF
	if LostHare.lives(p):
		if w.data.map_id == Config.MAP_SURFACE:
			hare.at_home(w.entities, w.data, feet)
		else:
			hare.rest()
	elif w.data.map_id == hare.below_in(p) and not _in_session() and (LostHare.gone(p) or CliOptions.current().test_hare == "below"):
		var a: Arena = arenas.get(w.data.map_id)
		if hare.below(w.entities, w.data, feet, Meal.foes_by(player, a)) and hud != null:
			hud.note(NamesKo.HARE_LOST, Config.NOTE_GOAL_MS)
	else:
		hare.rest()


## One tick of the young deer that stayed behind (LostFawn), while the surface is shown; not in a session.
func step_fawn() -> void:
	var w: GameWorld = current_world()
	var a: Arena = arenas.get(Config.MAP_SURFACE)
	if _in_session() and fawn.me != null:  # opened to others with it here
		fawn.rest()
		if a != null and a.herd != null:
			a.herd.deer.trusts = false
	if w == null or w.data == null or not w.visible or w.data.map_id != Config.MAP_SURFACE or _in_session() or a == null or a.herd == null:
		return
	var feet: Vector2 = player.sim_position if player.data == w.data and player.vitals.alive() else Vector2.INF
	var word: LostFawn.Word = fawn.step(w.entities, w.data, a.herd, feet, Meal.foes_by(player, a), players_on(Config.MAP_SURFACE))
	if hud == null:
		return
	match word:
		LostFawn.Word.STAYED:
			var its: LostFawn = fawn
			hud.note_while(func() -> String:
				var way: Vector2 = its.seat - player.sim_position
				var here: bool = its.alone and not its.is_out() and not its.home and player.data == w.data
				return NamesKo.fawn_stayed(way) if here and way.length() > DEER_SEEN_PX else "")
		LostFawn.Word.WAITS:
			hud.note(NamesKo.FAWN_WAITS, Config.NOTE_GOAL_MS)
		LostFawn.Word.HOME:
			hud.note(NamesKo.FAWN_HOME, Config.NOTE_GOAL_MS)
		LostFawn.Word.GOES_ON:
			hud.note(NamesKo.FAWN_GOES_ON, Config.NOTE_GOAL_MS)


## One tick of the hares in the farmer's field (FieldHares), while the surface is shown; not in a session. The farmer's word waits till nobody speaks.
func step_field_hares() -> void:
	var w: GameWorld = current_world()
	if w == null or w.data == null or not w.visible or w.data.map_id != Config.MAP_SURFACE or _in_session() or folk == null:
		field_hares.rest()
		return
	var feet: Vector2 = player.sim_position if player.data == w.data and player.vitals.alive() else Vector2.INF
	var others: PackedVector2Array = []
	for v: VillagerView in folk.views:
		if is_instance_valid(v) and v.visible:
			others.append(v.position)
	var a: Arena = arenas.get(Config.MAP_SURFACE)
	var alarm: bool = _at_arms(player) or Meal.foes_by(player, a)
	field_hares.step(w.entities, w.data, sky_day(), day_clock.ticks, feet, alarm, others)
	if field_hares.has_word(sky_day()) and folk.can_say(&"farmer", feet, FieldHares.CALLS_PX):
		field_hares.tells(sky_day())
		folk.hail(&"farmer", NamesKo.HARES_BY_HIM)
		print("EVENSONG_HARES by him day=%d tick=%d" % [sky_day(), day_clock.ticks])


## He took the stairs from a dungeon, the hare with him (LostHare.goes_up) or not.
func _hare_after_stairs(with_him: bool) -> void:
	if with_him:
		LostHare.settle(world_progress())
		hare.runs_home(world.entities, world.data, player.sim_position)
		print("EVENSONG_HARE lives in the village at %s" % LostHare.den(world.data))
	if hud != null:
		var came: String = NamesKo.HARE_CAME if Village.kind_of(world.data) != Village.Kind.NONE else NamesKo.HARE_CAME_BARE
		hud.note(came if with_him else NamesKo.HARE_LEFT, Config.NOTE_GOAL_MS)


## When it rains on the surface today: the whole day while --weather=rain holds it.
func _rains_today() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var o: CliOptions = CliOptions.current()
	if o.weather == Weather.Kind.RAIN:
		out.append(Vector2i(Config.VILLAGER_STAGGER_TICKS, DayClock.cycle()))  # since they are out: else nobody would be seen
	elif o.weather < 0 and sky_day() >= 0:
		out = Weather.rains(world.data.world_seed, sky_day())
	return out


## Whether the people of the houses `stand` dance this evening, and that they gather for it is told of once.
func _look_for_feast(stand: Array[StringName]) -> void:
	var day: int = sky_day()
	LastEvening.forget(world.data)
	feast = folk.dance(day >= 0 and (Feast.on(world.data.world_seed, day) or LastEvening.on(world.data)) and Feast.has_room(world.data), stand)
	if visit != null:
		visit.feast = feast
	if not feast or _feast_said == day or day_clock.ticks < Feast.TOLD_AT or day_clock.ticks >= Feast.end() or current_map != Config.MAP_SURFACE or hud == null:
		return
	_feast_said = day
	hud.note(NamesKo.LAST_EVENING if LastEvening.on(world.data) else NamesKo.FEAST_TONIGHT, Config.NOTE_GOAL_MS)
	print("EVENSONG_FEAST day=%d ticks=%d" % [day, day_clock.ticks])


## R92: a house the altar's tier brings that something keeps from rising is told of once a day (Village.WAIT_NOTE_TRIES looks after it was due), on every
## machine of a session, from the cells it has: with what it is, if the map shows it.
func _note_waiting_plots() -> void:
	var p: WorldProgress = world_progress()
	if p != null and p.day != _plots_day:
		_plots_day = p.day
		_plots_told.clear()
	var due: Array[StringName] = Village.waiting_plots(world.data, WorldProgress.tier_of(world.data))
	if due.all(func(id: StringName) -> bool: return _plots_told.has(id)):
		_plots_waited = 0
		return
	_plots_waited += 1
	if _plots_waited > Village.WAIT_NOTE_TRIES and hud != null:
		_plots_told.append_array(due)
		var words: String = NamesKo.plot_waits(due)
		if due.size() == 1:
			var at: Vector2i = Village.origin_of(world.data) + Village.layout_of(world.data).plot(due[0]).cells[0]
			words = NamesKo.plot_waits_for(due[0], Village.in_the_way(world.data, due[0]), Morning.middle_px(at) - player.sim_position)
		hud.note(words, Config.NOTE_GOAL_MS)


## What lay where a house stands now was laid beside it, perhaps out of his sight: he is told, on every machine that saw the edits.
func _note_moved() -> void:
	if hud != null and world.drops_moved:
		world.drops_moved = false
		hud.note(NamesKo.DROPS_MOVED, Config.NOTE_GOAL_MS)


## What `id` does in return for its request (VillageFavour), alone: the farmer's watering is done here; the words, "" for none.
func _favour(id: StringName) -> String:
	var watered: int = 0
	if id == &"farmer" and ensure_farm(Config.MAP_SURFACE):
		watered = VillageFavour.water(world.data, farms[Config.MAP_SURFACE], world.apply_edit)
	return _favour_words(id, watered)


func _favour_words(id: StringName, watered: int = 0) -> String:
	# A guest has the dungeon only while he is in it, or as he left it: the smith thanks him and tells of no ore.
	var dw: GameWorld = _live_world(Config.MAP_DUNGEON) if net.role != NetSession.Role.CLIENT else null
	return VillageFavour.words(id, world.data, dw.data if dw != null else null, world_progress().day, player.sim_position, player.class_id(), watered)


## R92: F at villager `id`: it says its line in the bubble; it may tell the day's request or take what it asked for (the silver is in the bag then), in a
## session by asking the host.
func talk_to(id: StringName) -> void:
	hello.met(id, visit.today)
	hello.spoken(day_clock.ticks)
	if _asked != null:
		return  # what was handed over is on its way: the answer first
	if hud != null:
		hud.clear_refusal()
	if visit.tells_again(id, world_progress()):
		folk.say(id, _favour_words(id))  # as it is now: the ore may be dug by now
		return
	var r: VillagerTalk.Reply = visit.talk(id, world_progress(), player.inventory, day_clock.phase(), weather().kind())
	if visit.brings(id, world_progress(), player.inventory):
		hello.knows(id, world_progress().day)
	if r.share != null:
		_gave_share(id, r)
	elif r.asked != null:
		_ask_hand(id, r.asked)
	elif r.asked_share != null:
		_ask_share(id, r.asked_share)
	elif r.gave != null:
		var seeds: Array = FirstField.gifts(world.data, player.inventory) if id == FirstField.WHO else []
		if not seeds.is_empty():
			FirstField.give(world_progress(), player.inventory, seeds)
			r.gifts = r.gifts + seeds
		_thanked(id, r, _favour(id) if seeds.is_empty() else NamesKo.FIELD_SICKLE if seeds.size() > 1 else NamesKo.FIELD_GIVEN)
	else:
		folk.say(id, r.text)


## Villager `id` has his share of the bell tower (Belfry): it flies to him, he hops and thanks, and the note says how many are left. `stage`: whose shares it
## was one of (0: this one's); a dawn that came before the word of it had them all.
func _gave_share(id: StringName, r: VillagerTalk.Reply, stage: int = 0) -> void:
	var at: int = Belfry.stage(world_progress())
	var left: int = Belfry.left(world_progress()).size() if stage == 0 or stage == at else 0
	print("EVENSONG_BELFRY share=%s item=%s n=%d stage=%d left=%d" % [id, r.share.item, r.share.count, stage if stage > 0 else at, left])
	_favour_unsaved = true
	if folk != null and current_map == Config.MAP_SURFACE:
		folk.say(id, r.text)
		_hand_over(id, r.share, false)
	if hud != null:
		hud.note(NamesKo.tower_gave(r.share, left), Config.NOTE_GOAL_MS)


## Villager `id` has what it asked for and says so: `r`, or its favour's words `favour` (VillageFavour, "": none).
func _thanked(id: StringName, r: VillagerTalk.Reply, favour: String) -> void:
	print("EVENSONG_VILLAGE request id=%s item=%s n=%d silver=%d favour=%s" % [id, r.gave.item, r.gave.count, r.gave.reward, favour])
	var same: bool = false
	if r.ends:
		visit.ended[id] = true
	if folk != null and current_map == Config.MAP_SURFACE:
		same = not r.ends and visit.same_again(id, VillageFavour.lasting(id, favour, world.data))
		if not r.ends:
			r.text = visit.thanks(id) if favour.is_empty() or same else favour
		folk.say(id, r.text)
		_hand_over(id, r.gave)
	if not favour.is_empty() and VillageFavour.is_told(id):
		visit.told_favour(id, world_progress(), same)
	if hud != null:
		hud.bag_paid = true
		hud.note(NamesKo.paid(r.gave.reward, r.gifts), Config.NOTE_MS if r.gifts.is_empty() else Config.NOTE_GOAL_MS)


## The hand-over a session's host was asked for (null: none), and those served today that this machine knows of, on which day.
var _asked: VillagerTalk.Asked = null
var _served_seen: Array[StringName] = []
var _served_day: int = 0
## IMPL: the silver comes no later than this (ticks) after the word that a villager was served, or it was someone else's.
const SILVER_LATE_TICKS: int = 30


## In a session: asks the host to take request `r` for villager `id` (SessionHost._hand). Nothing is said before it has (_await_hand).
func _ask_hand(id: StringName, r: VillagerTalk.Request) -> void:
	_asked = VillagerTalk.Asked.new()
	_asked.id = id
	_asked.r = r
	_asked.day = world_progress().day
	_asked.money = Shop.money_in(player.inventory)
	_asked.dry = VillageFavour.dry_plots(world.data).size()
	_asked.until = _ticks_run + BLOW_WAIT_TICKS
	net.queue_op(request(NetProtocol.Op.HAND, VillagerTalk.IDS.find(id), world_progress().day & 0xFF))


## The host's answer to that: the villager served and the silver in the bag. Served without it, someone else was first; neither, it is not to be had now.
func _await_hand() -> void:
	if _asked == null:
		return
	var a: VillagerTalk.Asked = _asked
	if a.stage > 0:
		_await_share(a)
		return
	var p: WorldProgress = world_progress()
	var over: bool = p.day != a.day  # the night ended on the way back: who was served on that day is no longer known here, the silver is
	if (over or p.served.has(a.id)) and Shop.money_in(player.inventory) >= a.money + a.r.reward:
		_asked = null
		if not over:
			_served_seen.append(a.id)
		_thanked(a.id, VillagerTalk.given(a.id, a.r, p), _favour_words(a.id, a.dry) if current_map == Config.MAP_SURFACE else "")
	elif not over and p.served.has(a.id):
		a.late += 1
		_asked = null if a.late > SILVER_LATE_TICKS else a  # _note_served tells of it
	elif _ticks_run >= a.until:
		_asked = null
		say_refused_text(NamesKo.REFUSED_ANY)


## In a session: asks the host to take `id`'s share `r` of the bell tower (Belfry; SessionHost._hand), as _ask_hand does for a request.
func _ask_share(id: StringName, r: VillagerTalk.Request) -> void:
	_asked = VillagerTalk.Asked.new()
	_asked.id = id
	_asked.r = r
	_asked.day = world_progress().day
	_asked.stage = Belfry.stage(world_progress())
	_asked.had = VillagerTalk.held(player.inventory, r.item)
	_asked.until = _ticks_run + BLOW_WAIT_TICKS
	net.queue_op(request(NetProtocol.Op.HAND, NetProtocol.hand_slot(id, true), world_progress().day & 0xFF))


## The host's answer to that: his share is in, and less of it in the bag. In with the bag as it was, someone else was first (_note_shares tells of it).
func _await_share(a: VillagerTalk.Asked) -> void:
	var p: WorldProgress = world_progress()
	var over: bool = Belfry.stage(p) != a.stage  # built on the way back: whose shares they were is no longer known here
	var given: bool = over or Belfry.given(p, a.id)
	var gone: int = a.had - VillagerTalk.held(player.inventory, a.r.item)
	if given and gone > 0:
		_asked = null
		if not over:
			_shares_told.append(a.id)
		var r: VillagerTalk.Reply = VillagerTalk.Reply.new()
		r.share = a.r
		r.share.count = gone  # as many as the host counts players for
		r.text = NamesKo.TOWER_THANKS
		_gave_share(a.id, r, a.stage)
	elif given and not over:
		a.late += 1
		_asked = null if a.late > SILVER_LATE_TICKS else a
	elif _ticks_run >= a.until:
		_asked = null
		say_refused_text(NamesKo.REFUSED_ANY)


## The shares of the stage that goes on which this machine has told of, and that stage (-1: not looked yet).
var _shares_told: Array[StringName] = []
var _shares_stage: int = -1


## In a session: someone else gave a share of the bell tower. It flies to the villager like one's own, and everybody hears how many are left: the tower is the
## whole village's. What was given before one came in is no news.
func _note_shares() -> void:
	var p: WorldProgress = world_progress()
	if p == null or visit == null or net.role == NetSession.Role.CLIENT and (net.client == null or net.client.hour == null):
		return
	if _shares_stage != Belfry.stage(p):
		_shares_told.clear()
		if _shares_stage < 0:
			_shares_told.append_array(Belfry.given_by(p))
		_shares_stage = Belfry.stage(p)
	for id: StringName in Belfry.given_by(p):
		if _shares_told.has(id) or _asked != null and _asked.stage > 0 and _asked.id == id:
			continue
		_shares_told.append(id)
		if folk != null and current_map == Config.MAP_SURFACE:
			var r: VillagerTalk.Request = Belfry.wanted(p, id)
			_show_brought(id, r, NamesKo.tower_ask(id, r))
		if hud != null:
			hud.note(NamesKo.tower_by_other(id, Belfry.left(p).size()), Config.NOTE_GOAL_MS)


## In a session: a villager was served by someone else. It is seen like one's own (what is brought flies to it from whoever stands nearest, and it hops), and
## one whom it had told what it wants hears that it has it. Not of the day one came in on: what was served before that is no news.
func _note_served() -> void:
	var p: WorldProgress = world_progress()
	if p == null or visit == null or net.role == NetSession.Role.CLIENT and (net.client == null or net.client.hour == null):
		return
	if _served_day != p.day:
		_served_seen.clear()
		if _served_day == 0:
			_served_seen.append_array(p.served)
		_served_day = p.day
	for id: StringName in p.served:
		if _served_seen.has(id) or _asked != null and _asked.id == id:
			continue
		_served_seen.append(id)
		if folk != null and current_map == Config.MAP_SURFACE:
			_show_served(id)
		if visit.told(id, p) and hud != null:
			hud.note(NamesKo.ERRAND_BY_OTHER.format({"who": NamesKo.villager(id)}))


## IMPL: how near (px) the one who brought a villager something stands to it at the most: what is told of it is on its way a while.
const BROUGHT_PX: float = 6.0 * Config.TILE


func _show_served(id: StringName) -> void:
	var r: VillagerTalk.Request = VillagerTalk.request(id, world.data.world_seed, world_progress().day, world_progress().day_tier)
	_show_brought(id, r, visit.asks(id, r))


## `r` was brought to villager `id` by someone else; `asks`: how he asks for it.
func _show_brought(id: StringName, r: VillagerTalk.Request, asks: String) -> void:
	for v: VillagerView in folk.views:
		if v.id != id or not v.visible:
			continue
		if v.bubble.talking() and v.bubble.words == asks:
			v.bubble.hush()  # it has what it asks for
		var giver: Player = null
		for q: Player in players_on(Config.MAP_SURFACE):
			if q != player and q.position.distance_to(v.position) <= BROUGHT_PX and (giver == null or q.position.distance_to(v.position) < giver.position.distance_to(v.position)):
				giver = q
		if giver != null:
			Takes3D.handed(r.item, r.count, giver.position, v.position, false)
		folk.hop(id, roundi(Takes3D.SEC * Config.NET_TICK_RATE))


## The elite of the day (DayMark), worked out once a day if somebody asks for a crystal then: for the villagers' words on every machine, until it has
## fallen, and alone for the dungeon it stands in (in a session the host has it: SessionHost._mark_the_day). A guest left alone without that dungeon has none.
func _mark_the_day() -> void:
	var p: WorldProgress = world_progress()
	if p == null or world == null or world.data == null:
		return
	var under: Dictionary[int, Arena] = net.host.arenas if net.host != null else arenas
	var a: Arena = under.get(Config.MAP_DUNGEON, null)
	var todays: Arena = under.get(DayMark.map_of(world.data.world_seed, p), null)
	var here: DayMark = todays.mark if todays != null and net.role != NetSession.Role.CLIENT else null
	_know_mark_world()
	if net.role == NetSession.Role.OFFLINE and here != null and _day_mark_gone == DayMark.day_byte(p.day):
		p.mark(WorldProgress.MARK_ELITE)  # a guest who plays on alone: it fell in the session, and no other stands up today
	if net.role != NetSession.Role.HOST:
		if here == null and not _in_session():
			_day_mark = null
		elif _day_mark == null or _day_mark.day != p.day:
			_day_mark = DayMark.asked(world.data, p)
		for map: int in DayMark.MAPS:
			var one: Arena = under.get(map, null)
			if one != null and one.mark != null and net.role != NetSession.Role.CLIENT:
				one.mark.give(one, _day_mark if one == todays else null, p)
				one.mark.take_fallen()  # alone nobody has to be told: he did it himself
	if a != null and a.hauler != null and net.role != NetSession.Role.HOST:
		a.hauler.give(p if net.role == NetSession.Role.OFFLINE else null)
		a.first_visit.give(p if net.role == NetSession.Role.OFFLINE else null)
	var second: Arena = under.get(Config.MAP_DUNGEON2, null)
	if second != null and second.roamers != null and net.role != NetSession.Role.HOST:
		second.roamers.first = p if net.role == NetSession.Role.OFFLINE else null
	if visit == null:
		return
	if net.role == NetSession.Role.CLIENT:
		visit.mark = _day_mark if _day_mark_gone != DayMark.day_byte(p.day) else null
	else:
		visit.mark = here.spot if here != null and here.to_be_found() else null


## What is known of it is of the world there is now: the host's note on it can come before its day was ever worked out here.
func _know_mark_world() -> void:
	if _day_mark_of == world.data.world_seed:
		return
	_day_mark_of = world.data.world_seed
	_day_mark = null
	_day_mark_gone = -1


## IMPL: how often that is looked at.
const DAY_MARK_LOOK_TICKS: int = 30
var _day_mark: DayMark.Spot = null
## The world it was worked out for (its seed; -1: none yet).
var _day_mark_of: int = -1
## The day (DayMark.day_byte) whose elite is no more, as a session's guest is told (_on_told; -1: none).
var _day_mark_gone: int = -1


## View only: what villager `id` asked for flies to him, he hops as he has it, and the money flies back (Takes3D).
func _hand_over(id: StringName, r: VillagerTalk.Request, pays: bool = true) -> void:
	for v: VillagerView in folk.views:
		if v.id == id:
			Takes3D.handed(r.item, r.count, player.position, v.position, pays)
	folk.hop(id, roundi(Takes3D.SEC * Config.NET_TICK_RATE))


## 2-3: the surface's light and the HUD's mark at the clock's hour (the dungeon's darkness is its own). 2-4a: in a session too.
func _show_daylight() -> void:
	var w: GameWorld = _live_world(Config.MAP_SURFACE)
	if w != null and w.lighting != null:
		w.lighting.show_daylight(day_clock.darkness())
	if hud != null:
		hud.show_time(day_clock.phase(), day_clock.gone())
	if day_clock.phase() != _day_phase_logged:
		var was: int = _day_phase_logged
		_day_phase_logged = day_clock.phase()
		print("EVENSONG_DAY %s" % day_clock.describe())
		_note_daylight(was, _day_phase_logged)  # playtest: guide
	if _ticks_run % 30 == 0:
		_note_weather()
	_note_star()
	_tell_shower()


## The one night many stars fall, told of again that evening (docs/design/life-days.md): the farmer's word of it was in the morning, and nine bots of nine had
## gone down just before the first. Once, on any map, after a fight or a boss and what else there is to read (Hud.note_while), and not once they are over.
func _tell_shower() -> void:
	if hud == null or _shower_said == sky_day() or _shower_words().is_empty():
		return
	_shower_said = sky_day()
	hud.note_while(_shower_words)


func _shower_words() -> String:
	if not _shower_awaited(StarShower.MANY - 1):
		return ""
	if day_clock.phase() == DayClock.Phase.DUSK:
		return NamesKo.SHOWER_SOON
	return NamesKo.SHOWER_NOW if current_map != Config.MAP_SURFACE or _shower_awaited() else ""  # up here each tells of itself (_note_shower)


## Whether it is that evening, or night, and star `n` is still to come.
func _shower_awaited(n: int = 0) -> bool:
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	return land != null and land.data != null and StarShower.awaits(land.data.world_seed, sky_day(), day_clock.ticks, n)


## The night's star as this machine knows it, and one on its way is told of once, with which way it goes from the player.
func _note_star() -> void:
	var w: GameWorld = _live_world(Config.MAP_SURFACE)
	if w == null or w.data == null:
		return
	if net.is_host() and net.host != null:
		shower = net.host.shower  # where they really land
	if _in_session() and current_map != Config.MAP_SURFACE:
		star.forget()
		if not net.is_host():
			shower.forget()
		_shower_ways.clear()
		_shower_left = -1
		return
	star.follow(w.data, _star_day(w.data), day_clock.ticks)
	if not net.is_host():
		shower.follow(w.data, sky_day(), day_clock.ticks)
	_note_shower(w.data)
	if star.at.x < 0 or star.day == _star_said or not star.falls(day_clock.ticks) or hud == null or current_map != Config.MAP_SURFACE or player == null:
		return
	_star_said = star.day
	Sfx.ui(&"star_falls")
	hud.note(NamesKo.star_falls(Vector2(star.at * Config.TILE) - player.sim_position), Config.NOTE_GOAL_MS)
	print("EVENSONG_STAR at=%d,%d item=%s" % [star.at.x, star.at.y, FallingStar.crystal(w.data.world_seed, star.day)])


## The day the night's one star goes by: the sky's, but none on the night many fall.
func _star_day(data: WorldData) -> int:
	return StarShower.other_day(data.world_seed, sky_day())


## What fell from the sky on tile `c` of map `data` and lies there still (null: nothing did).
func _star_on(data: WorldData, c: Vector2i) -> FallingStar:
	if current_map != Config.MAP_SURFACE:
		return null
	return star if star.lies(data, day_clock.ticks) == c else shower.on(data, c, day_clock.ticks)


## The night many fall (StarShower): one note that grows by each one's side as it falls, then how many lie there still and where the nearest is, as they are
## all down, as one is taken and as he comes up from below. A guest counts once the last has had the time to reach him.
func _note_shower(data: WorldData) -> void:
	if shower.stars.is_empty() or hud == null or player == null or current_map != Config.MAP_SURFACE:
		_shower_ways.clear()
		_shower_left = -1
		return
	for s: FallingStar in shower.stars:
		if s.at.x < 0 or not s.falls(day_clock.ticks) or _shower_ways.has(s):
			continue
		_shower_ways[s] = Villagers.feet(s.at) - player.sim_position
		Sfx.ui(&"star_falls")
		hud.recount(&"shower", NamesKo.shower_falls(_shower_ways.values()), false, StarShower.NOTE_MS)
		print("EVENSONG_STAR many=%d at=%d,%d item=%s" % [_shower_ways.size(), s.at.x, s.at.y, s.what(data)])
	if not shower.is_over(day_clock.ticks - (FallingStar.LATE if net.role == NetSession.Role.CLIENT else 0)):
		return
	var left: Array[Vector2i] = shower.left(data, day_clock.ticks)
	if left.size() == _shower_left or left.is_empty() and _shower_left < 0:
		return
	_shower_left = left.size()
	var way: Vector2 = Vector2.INF
	for c: Vector2i in left:
		var to: Vector2 = Villagers.feet(c) - player.sim_position
		way = to if to.length() < way.length() else way
	hud.recount(&"shower", NamesKo.shower_left(left.size(), way), left.is_empty(), StarShower.NOTE_MS)
	print("EVENSONG_STAR left=%d" % left.size())


## The first rain of a game that he stands in with something sown says what it does for it; every change is logged.
func _note_weather() -> void:
	var w: Weather = weather()
	if not _rain_said and hud != null and w.kind() == Weather.Kind.RAIN and current_map == Config.MAP_SURFACE and not world.fields.crops.is_empty() and not hud.fighting and CliOptions.current().weather < 0:
		_rain_said = true
		hud.note(NamesKo.RAIN_FIRST)
	if w.kind() == _weather_logged:
		return
	_weather_logged = w.kind()
	print("EVENSONG_WEATHER %s" % w.describe())


## playtest start-7, night-8: what a phase reached in play means (not the first look, not a pinned clock): the evening (the world's first one,
## from its age: also what the night does and where it is safe, ● R70), and the morning once the dawn is over (the gameplay night ends there).
## loop 12-23: a session's guest that comes in during the evening or the night is told once what it walked into.
func _note_daylight(was: int, now: int) -> void:
	if day_clock.pinned or hud == null:
		return
	if was < 0:
		if net != null and net.role == NetSession.Role.CLIENT and now != DayClock.Phase.DAY:
			hud.note(NamesKo.DUSK_SAFE if current_map == Config.MAP_SURFACE else NamesKo.DUSK_SAFE_BELOW)
			match now:
				DayClock.Phase.DUSK:
					hud.warn(NamesKo.DUSK_FIRST)
				DayClock.Phase.NIGHT:
					hud.warn(NamesKo.NIGHT_JOINED)
				_:
					hud.note(NamesKo.DAWN_JOINED)  # loop 12-24: the gameplay night lasts to the morning
			_first_dusk_said = true
		elif now == DayClock.Phase.DAY and loaded != null:
			_note_road_morning()  # opened again on the day of it
		return
	if now == DayClock.Phase.DUSK:
		# once a run too: a session's client keeps no world age (world_ticks stays 0 there), so it would say it every evening
		if world_ticks < DayClock.cycle() and not _first_dusk_said:
			hud.note(NamesKo.DUSK_SAFE if current_map == Config.MAP_SURFACE else NamesKo.DUSK_SAFE_BELOW)
			hud.warn(NamesKo.DUSK_FIRST)  # the newest stands on top
		else:
			hud.warn(NamesKo.TOWER_BELL if Belfry.stands(world_progress()) and current_map != Config.MAP_SURFACE else NamesKo.DUSK)
		_first_dusk_said = true
		if Belfry.stands(world_progress()):
			_tolls = Belfry.FIRST_TOLL + Belfry.TOLLS * Belfry.TOLL_TICKS
		_call_procession()
		_call_snuffer()
	elif now == DayClock.Phase.DAY and was == DayClock.Phase.DAWN:
		if net != null and net.role == NetSession.Role.CLIENT:
			return  # what came up is on its way: _look_for_morning says it
		hud.note(NamesKo.dawn(_grown), Config.DAWN_NOTE_MS)
		_waits_told = current_map == Config.MAP_SURFACE
		if arenas.has(Config.MAP_SURFACE) and arenas[Config.MAP_SURFACE].procession != null:
			arenas[Config.MAP_SURFACE].procession.night_over()
		_grown = NamesKo.Grown.NONE
		_ring_due = true
		_note_ring()
		_note_road_morning()


## IMPL: who has been this near (px) to what a morning brought has seen it.
const MORNING_SEEN_PX: float = 2.0 * Config.TILE
## IMPL: and to the deer (DeerHerd): they are in his picture.
const DEER_SEEN_PX: float = 10.0 * Config.TILE
## IMPL: how often the map is looked over for the flock of midday (_note_flock).
const FLOCK_LOOK_TICKS: int = 60


## The village's bell rings (Belfry): so many ticks of its ringing are left. On the surface it is heard from its side, in a dungeon from above, softly.
var _tolls: int = 0
## What this morning brought of the tower (Morning.tower).
var _tower_new: int = 0


func _ring_bell() -> void:
	if _tolls <= 0:
		return
	if _tolls % Belfry.TOLL_TICKS == 0:
		var land: GameWorld = _live_world(Config.MAP_SURFACE)
		if current_map != Config.MAP_SURFACE:
			Sfx.ui(&"belfry_below")
		elif land != null and player != null:
			var at: Vector2 = Belfry.foot(land.data)
			Sfx.carried(&"belfry", at, 0.0, minf(1.0, Belfry.HEARD_FROM / maxf(at.distance_to(player.sim_position), 1.0)))
			if land.village != null:
				land.village.ring_bell()
	_tolls -= 1


## This morning's ring of mushrooms, the one herbs came up in, the herbs by the entrance and what a tale brought (VillageTales): each has its word once, on the
## surface (who spent the morning below hears of them as he comes up), one at a time as the rest has been read (_tell_of).
func _note_ring() -> void:
	if not _ring_due or hud == null or player == null or world == null or player.data != world.data:
		return
	var land: WorldData = world.data
	if _ring_at.is_finite():
		_tell_of(_ring_at, Morning.left_round.bind(land, _ring_at, 3, WildGrowth.RING_OF), NamesKo.ring_grew)
	if _kept_at.is_finite():
		_tell_of(_kept_at, Morning.left_round.bind(land, _kept_at, 2, WildGrowth.HEART_OF), NamesKo.ring_kept)
	if _herbs_at.is_finite():
		_tell_of(_herbs_at, WildGrowth.entrance_herbs.bind(land), NamesKo.entrance_herbs)
		_herbs_told = true
	if not _reclaimed.is_empty():
		var all: Array[Vector2i] = _reclaimed
		_tell_of(Morning.middle_px(all[0]), Reclaimed.lying_by.bind(land, all), func(way: Vector2) -> String: return NamesKo.reclaimed_grew(land, all, way))
	for id: StringName in _tales_new:
		var foot: Array[Vector2i] = [Aim.feet_cell(_tales_new[id])]
		_tell_of(_tales_new[id], func() -> Array[Vector2i]: return foot, func(way: Vector2) -> String: return NamesKo.tale_new(id, way))
	_tales_new.clear()
	if _tower_new > 0:
		var stage: int = _tower_new
		_tell_of(Belfry.foot(land), func() -> Array[Vector2i]: return Village.tiles_of(land, Belfry.PLOT), func(way: Vector2) -> String: return NamesKo.tower_dawn(stage, way))
	_tower_new = 0
	_ring_at = Vector2.INF
	_kept_at = Vector2.INF
	_herbs_at = Vector2.INF
	_reclaimed = []


## Has `words` said of what lies at `at` (px) when the rest has been read (Hud.note_while), with the way there from where he is by then (below: from where he
## went down). Not once nothing of it is left (`left`: its tiles), or he has been at one of them.
func _tell_of(at: Vector2, left: Callable, words: Callable) -> void:
	var land: WorldData = player.data
	var way: Array[Vector2] = [at - player.sim_position]
	hud.note_while(func() -> String:
		if player.data == land:
			var cells: Array[Vector2i] = left.call()
			if cells.is_empty() or cells.any(func(c: Vector2i) -> bool: return Morning.middle_px(c).distance_to(player.sim_position) <= MORNING_SEEN_PX):
				return ""
			way[0] = at - player.sim_position
		return words.call(way[0]))


## The flock of midday (NoonFlock) has its word once a day, read off the map on every machine: on the surface, once no fight is on and the rest has been read.
func _note_flock() -> void:
	var p: WorldProgress = world_progress()
	if _ticks_run % FLOCK_LOOK_TICKS != 0 or p == null or hud == null or player == null or world == null or player.data != world.data \
			or p == _flock_in and p.day == _flock_told or _flock_words(p.day).is_empty():
		return
	_flock_in = p
	_flock_told = p.day
	hud.note_while(_flock_words.bind(p.day))


## What is said of the flock of day `day`: nothing once it is over, its herbs are picked or he sees it. Below, it is kept for when he comes up.
func _flock_words(day: int) -> String:
	var p: WorldProgress = world_progress()
	if player.data != world.data:
		_flock_told = 0
		return ""
	if p == null or p.day != day or not NoonFlock.is_time(day_clock.ticks):
		return ""
	var cells: Array[Vector2i] = NoonFlock.there(world.data, day)
	if cells.is_empty() or Morning.middle_px(cells[0]).distance_to(player.sim_position) <= DEER_SEEN_PX:
		return ""
	var has: Callable = func(kin: StringName) -> bool:
		return cells.any(func(c: Vector2i) -> bool: return WildGrowth.family(WorldItems.gatherable_at(world.data, c)) == kin)
	var herbs: bool = has.call(&"wild")
	var mushrooms: bool = has.call(&"mushroom")
	return NamesKo.flock_down(Morning.middle_px(cells[0]) - player.sim_position, herbs, mushrooms)


## The fireflies that gather in the dark (FireflyNight) have their word once a night, on the surface. In a session there are none.
func _note_fireflies() -> void:
	if _in_session():
		if not fireflies.spots.is_empty():
			fireflies.rest()
		return
	if _ticks_run % FLOCK_LOOK_TICKS != 0 or hud == null or _fireflies_told == fireflies.day or _fireflies_words().is_empty():
		return
	_fireflies_told = fireflies.day
	hud.note_while(_fireflies_words)
	print("EVENSONG_FIREFLIES day=%d at=%s" % [fireflies.day, fireflies.spots])


## What is said of them: nothing while he is near enough to see them, nor once he has come to them.
func _fireflies_words() -> String:
	if not fireflies.waits() or current_map != Config.MAP_SURFACE or player == null:
		return ""
	var way: Vector2 = fireflies.middle(0) - player.sim_position
	return NamesKo.fireflies_gather(way) if way.length() > DEER_SEEN_PX else ""


## 2-3 (offline): the corruption spread on the surface: what it still lacks (the rare zone, the small shrines, the second entrance:
## WorldRules.place_spread), then the sources start (WorldRules.make_spread; a loaded world's spread takes its saved state in _apply_loaded).
func setup_spread(fast: bool = false) -> void:
	var w: GameWorld = _live_world(Config.MAP_SURFACE)
	if w == null or w.data == null or w.data.map_id != Config.MAP_SURFACE:
		return
	for line: String in WorldRules.place_spread(w, world_seed(), loaded, worlds.has(Config.MAP_DUNGEON3)):
		print(line)
	var dw: GameWorld = _live_world(Config.MAP_DUNGEON)
	spread = WorldRules.make_spread(w.data, dw.data if dw != null else null, fast)
	print("EVENSONG_SPREAD start %s" % spread.describe())


## R92 (offline): the oak village gains what the altar's tier brings and nobody stands in the way of (WorldRules.raise_village), on either map: when
## the world opens (`opening`: as if it had always stood), when the altar goes up and every Village.RAISE_RETRY_TICKS while something waits.
func raise_village(opening: bool = false) -> void:
	var w: GameWorld = _live_world(Config.MAP_SURFACE)
	if w == null or w.data == null or not Village.waiting(w.data, WorldProgress.tier_of(w.data)):
		return
	var bodies: Array[Vector2] = heretics_on(Config.MAP_SURFACE)
	bodies.append_array(creatures_on(Config.MAP_SURFACE))
	var predicted: Array[Vector2] = []
	for q: Player in players_on(Config.MAP_SURFACE):
		if q != player:
			predicted.append(q.sim_position)
	var line: String = WorldRules.raise_village(w, bodies, bodies_on(Config.MAP_SURFACE), predicted, w.apply_edit)
	if opening:
		w.village.settle()
	if not line.is_empty():
		print("EVENSONG_VILLAGE " + line)


## 2-3 (offline): one tick of the spread on the game clock (either map, like the farms). The tiles it takes go into the surface as edits, shimmer
## a moment (PurifyView.creep) and are logged.
func step_spread() -> void:
	var w: GameWorld = _live_world(Config.MAP_SURFACE)
	if spread == null or w == null or spread.data != w.data:
		return
	var edits: Array[EditLog.WorldEdit] = spread.step()
	if edits.is_empty():
		return
	for e: EditLog.WorldEdit in edits:
		w.apply_edit(e)
	var sa: Arena = arenas.get(Config.MAP_SURFACE, null)
	if sa != null:
		sa.spread_added(spread.newest)  # the heretics' spawn tiles take the new land in place (no full rebuild per spread tick)
	if w.purify_view != null:
		w.purify_view.creep(spread.newest)
	if CliOptions.lines():  # perf [17]
		var at: PackedStringArray = []
		for c: Vector2i in spread.newest:
			at.append("%d,%d" % [c.x, c.y])
		print("EVENSONG_SPREAD crept n=%d at=%s corrupted=%d" % [spread.newest.size(), "/".join(at), Purify.corrupted_count(w.data)])
	_note_spread(spread.newest)


## 2-3: the spread just took tiles `cells` (offline step_spread; 2-4a a session's: NetSession.spread_crept): the first one near the light's
## margin puts a note on the HUD (once a game; not the entrance's: it lies just outside the light, so its first tile would say it ten seconds
## into every game).
func _note_spread(cells: Array[Vector2i]) -> void:
	var w: GameWorld = _live_world(Config.MAP_SURFACE)
	if _spread_noted or hud == null or w == null or w.data == null:
		return
	var zone: SafeZone = CorruptionSpread.guard_zone(w.data)  # the light its margin keeps from
	var near_px: float = zone.radius + (Config.CROP_CORRUPTION_REACH_TILES + Config.SPREAD_NOTE_NEAR_TILES) * Config.TILE
	for c: Vector2i in cells:
		if w.data.get_value(WorldData.Layer.CORRUPTION, c) in [CorruptionSpread.ENTRANCE_ZONE, CorruptionSpread.ENTRANCE2_ZONE, CorruptionSpread.ENTRANCE3_ZONE]:
			continue
		if zone.radius > 0.0 and ((Vector2(c) + Vector2(0.5, 0.5)) * Config.TILE).distance_to(zone.center) <= near_px:
			_spread_noted = true
			hud.warn("오염이 제단 빛 가까이 번져 옵니다")
			print("EVENSONG_SPREAD near the light at=%d,%d" % [c.x, c.y])
			return


## One combat tick on the local player's map (after the local player stepped): the allies' own tick (no
## input: their down / respawn timers), then the arena; its edits go into the world, the view follows.
## The other maps' arenas wait (M4-fix: emptied once when the local player leaves them).
func step_combat(delta: float) -> void:
	if not ensure_combat(current_map):
		return
	for a: Player in allies:
		if is_instance_valid(a) and a.data == current_world().data:
			a.begin_tick()
			a.step_frame(_ally_frame(a), delta)  # M10a: a --test-pray ally's answer (else an empty frame, as before)
	var players: Array[Player] = players_on(current_map)
	var w: GameWorld = current_world()
	var splashed: int = arenas[current_map].stat("splashes")
	for e: EditLog.WorldEdit in arenas[current_map].step(players):
		w.apply_edit(e)
		_log_edit(e)
	_log_boss(arenas[current_map])  # M12a
	if arenas[current_map].stat("splashes") > splashed and not arenas[current_map].splashes.is_empty():
		var s: Arena.Splash = arenas[current_map].splashes.back()
		print("EVENSONG_POTION splash item=%s at=%d,%d players=%d heretics=%d" % [s.item, roundi(s.pos.x), roundi(s.pos.y),
			s.players, s.heretics])
	combat_views[current_map].sync(players)
	# M4-fix: the map just left is emptied once (Arena.on_emptied: an attack under way stops without its
	# knife, shots in the air are gone, the spawn timer starts over), so a heretic frozen mid-swing does not
	# finish it on the player's return.
	for id: int in arenas:
		if id == current_map:
			continue
		for e: EditLog.WorldEdit in arenas[id].take_drops_due():  # 2-4a: an elite killed as the player left still drops
			if _live_world(id) != null:
				worlds[id].apply_edit(e)
		if arenas[id].occupied:
			arenas[id].idle_tick()
			_log_boss(arenas[id])  # M12a: an awake fight left behind resets
			var raw: Variant = combat_views.get(id, null)
			if raw != null and is_instance_valid(raw):
				var v: CombatView = raw
				v.sync([] as Array[Player])


func _attack(p: Player, item: StringName) -> void:
	if not ensure_combat(current_map):
		return
	var a: Arena = arenas[current_map]
	var before: int = a.stat("heretic_hits") + a.stat("shrine_hits") + a.stat("creature_hits") + _boss_hits(a) + a.stat("ash_shrine_hits")
	# M7a: the stack that plays it (its tier-1 damage while not broken), then its use wear (M7c: the host's rule too).
	var stack: ItemStack = Gear.playing_stack(p.inventory, p.action_slot, item)
	var damage: int = Gear.attack_damage(stack, Combat.attack_for(item).damage) if p.gear_on else -1
	var wears: bool = true
	if Thief.blades(p, item):
		damage = Thief.damage(stack, p.skills.resource)
		wears = Thief.second(p.skills)  # two of his blades are one blow of another's
	var edits: Array[EditLog.WorldEdit] = a.player_attack(p, item, p.action_aim, players_on(current_map), 255, damage,
		Element.working(stack) if p.gear_on else &"", Talents.working(stack) if p.gear_on else Talents.NONE, p.gear_on and wears and Gear.quells(stack))
	if p.gear_on and wears and stack != null and stack.max_durability() > 0:
		var was_broken: bool = stack.broken()
		Gear.wear_weapon(p.inventory, p.action_slot, item)
		if stack.broken() and not was_broken:
			print("EVENSONG_GEAR broke item=%s who=%s" % [item, p.name])
	for e: EditLog.WorldEdit in edits:
		current_world().apply_edit(e)
		_log_edit(e)
	_log_boss(a)  # M12a
	var after: int = a.stat("heretic_hits") + a.stat("shrine_hits") + a.stat("creature_hits") + _boss_hits(a) + a.stat("ash_shrine_hits")
	if after > before and CliOptions.lines():  # perf [17]
		print("EVENSONG_COMBAT hit item=%s class=%s hits=%d shrine_hp=%d" % [item, p.class_id(), after - before, a.shrine_hp])


## M11a: one game tick of the surface's creatures (every map's tick, the local player's or not: their spawns and respawns run on the
## game clock, like the farms): the kills' drops go into the world, the kills into the log, the view follows.
func step_creatures() -> void:
	if not ensure_combat(Config.MAP_SURFACE):
		return
	var herd: Creatures = arenas[Config.MAP_SURFACE].herd
	if herd == null:
		return
	var w: GameWorld = worlds[Config.MAP_SURFACE]
	herd.deer.tell(sky_day(), day_clock.ticks)
	for e: EditLog.WorldEdit in herd.step(players_on(Config.MAP_SURFACE), Config.HERD_EMPTY_STRIDE):  # R85
		w.apply_edit(e)
	_note_deer(herd, w.data)
	for k: Creatures.Kill in herd.kills if CliOptions.lines() else []:  # perf [17]
		print("EVENSONG_HUNT killed kind=%s by=%s at=%d,%d drops=%s" % [k.kind, k.who if not k.who.is_empty() else "?", k.at.x, k.at.y,
			Creatures.describe_drops(k.drops)])
	herd.kills.clear()
	for r: Creatures.Kill in herd.refusals:
		print("EVENSONG_HUNT refused kind=%s by=%s: archer only" % [r.kind, r.who if not r.who.is_empty() else "?"])  # M11b
	herd.refusals.clear()
	note_collection()  # M11b
	combat_views[Config.MAP_SURFACE].sync_creatures()


## The deer that cross the fields today (DeerHerd): told of once, when the morning's other notes have been read, unless he is by them already or they are gone
## by then; and one sound for all that run together.
func _note_deer(herd: Creatures, land: WorldData) -> void:
	var deer: DeerHerd = herd.deer
	_hear_deer(deer.ran)
	deer.ran = Vector2.INF
	if deer.crosses():
		_tell_of_deer(deer.day, land, func() -> Vector2: return deer.at)


func _hear_deer(ran: Vector2) -> void:
	if ran.is_finite() and current_map == Config.MAP_SURFACE:
		Sfx.play(&"deer_run", ran)


## `where`: the middle of them by then (px; INF: they are gone).
func _tell_of_deer(day: int, land: WorldData, where: Callable) -> void:
	if _deer_told == day or hud == null or player == null or player.data != land:
		return
	_deer_told = day
	var from: Vector2 = where.call()
	var way: Array[Vector2] = [from - player.sim_position]
	hud.note_while(func() -> String:
		var at: Vector2 = where.call()
		if not at.is_finite():
			return ""
		if player.data == land:
			way[0] = at - player.sim_position
		return NamesKo.deer_pass(way[0]) if way[0].length() > DEER_SEEN_PX else "")


## In a session: the host's machine has the herd itself, a guest's goes by the host's word (which comes again each time he comes up to them) and by what it sees.
func _look_for_deer() -> void:
	if net.is_host():
		var herd: Creatures = net.host.herd_on(Config.MAP_SURFACE)
		if herd != null:
			_note_deer(herd, herd.data)
	elif net.client.combat != null:
		_hear_deer(net.client.combat.deer_ran)
		net.client.combat.deer_ran = Vector2.INF
		var today: bool = DeerHerd.comes_on(sky_day())  # else his clock is in the night before yet: the host's word was faster, and is kept
		if today and day_clock.ticks >= DeerHerd.LAST_LEG:
			_deer_at = Vector2.INF
		if today and _deer_at.is_finite() and player.data == world.data and _morning_waits <= 0:  # the dawn's own word first
			var said: Vector2 = _deer_at
			_deer_at = Vector2.INF
			_tell_of_deer(sky_day(), world.data, func() -> Vector2: return said)


# --- M11b: the rare zone's snare and the world's collection (offline; M11c: a session's are the host's) -------------------------------

## The world's collection (the surface's WorldData.collection; M11c: a session's: the host's, or a client's copy of it), or null.
func world_collection() -> Collection:
	return world.data.collection if world != null and world.data != null else null


# --- M12a: the boss and the world's progress (offline; a session's arenas have no boss until M12c) ----------------------------------

## World `w` shares the one progress (made on the surface's data the first time: one per world, like the collection).
func _share_progress(w: GameWorld) -> void:
	if world == null or world.data == null:
		return
	if world.data.progress == null:
		world.data.progress = WorldProgress.new()
	w.data.progress = world.data.progress


## M12b: the surface's arena sees the world change now (Arena.sync_world: the altar's tier went up), not at its next step, so the log can
## say how many heretics the wider light reached (they walk out of it, Arena._walk_out_of_light). Returns that many.
func _sync_surface_arena() -> int:
	if not arenas.has(Config.MAP_SURFACE):
		return 0
	var a: Arena = arenas[Config.MAP_SURFACE]
	var before: int = a.stat("lit_out")
	a.sync_world()
	return a.stat("lit_out") - before


## The world's progress (the surface's WorldData.progress), or null.
func world_progress() -> WorldProgress:
	return world.data.progress if world != null and world.data != null else null


## The dungeon's boss fight (null: none, or no combat yet). M12c: in a session the host's (a client: its mirror, while it is on the dungeon).
## 2-3: in the second dungeon (offline) the corrupted saint's. 2-4c: a session's too (a client: its mirror there).
func boss_fight() -> BossFight:
	if _in_session():
		return net.bots.boss_here() if BossSim.who_on(current_map) != &"" else null
	var map: int = Config.MAP_DUNGEON if current_map == Config.MAP_SURFACE else current_map
	return arenas[map].boss if arenas.has(map) else null


## M12a: the blows on arena `a`'s boss and its pillars so far (the combat log's hit count).
static func _boss_hits(a: Arena) -> int:
	return a.boss.stat("boss_hits") + a.boss.stat("pillar_hits") if a.boss != null else 0


static func _boss_tag(f: BossFight) -> String:
	return "EVENSONG_BOSS3" if f.id == BossSim.DEMON else "EVENSONG_BOSS2" if f.saint() else "EVENSONG_BOSS"


## Prints arena `a`'s boss events (EVENSONG_BOSS; 2-3: the saint's EVENSONG_BOSS2, its death noted on the HUD). Playtest 12-11
## (dungeon1-2): the leader's death too (the relic it gives says itself: Hud._watch_relics).
func _log_boss(a: Arena) -> void:
	if a == null or a.boss == null:
		return
	var lines: bool = CliOptions.lines()  # perf [17]
	for e: String in a.boss.take_events():
		if lines:
			print("%s %s" % [_boss_tag(a.boss), e])
		if hud == null:
			continue
		if e.begins_with("killed"):
			if a.boss.call_won:
				_on_told(NetProtocol.Note.CALL_WON, Walls.NO_CELL, 0, a.map_id)
				for of: int in a.boss.shares_left:
					_on_told(NetProtocol.Note.CALL_SHARE_LEFT, Walls.NO_CELL, of, a.map_id)
			else:
				hud.note(NamesKo.fell(a.boss.id))
			if a.boss.record != null:
				_on_fight_won(a.boss.record, a.boss.id)
		# Playtest 12-11 (dungeon1-4): back home it is whole again: said when blows had landed since its last reset (one note a retreat:
		# "returns home" comes first, the reset at home).
		if e.begins_with("reset") and a.boss.stat("boss_hits") > _boss_hits_reset.get(a.boss.get_instance_id(), 0):
			hud.note(NamesKo.boss_reset(a.boss.id))
		if e.begins_with("reset") or e.begins_with("killed"):
			_boss_hits_reset[a.boss.get_instance_id()] = a.boss.stat("boss_hits")
		if e.begins_with("reset") or e.begins_with("killed") or e.begins_with("woke"):
			_pillar_said = false
		# (dungeon1-12): the first pillar a miner cracks or breaks in a fight says what its fall does.
		if (e.begins_with("pillar") and not e.contains("refused") or e.begins_with("debris")) and not _pillar_said and not a.boss.defeated():
			_pillar_said = true
			hud.note(NamesKo.PILLAR_DEBRIS)
	_watch_vow(a.boss)
	_rest_vow(a.boss)


## Each tick by fight `f`, alone and in a session: how long a broken vow's boss has lain dead, and how long the one more F is waited for.
func _rest_vow(f: BossFight) -> void:
	_again_sure = maxi(_again_sure - 1, 0)
	vow.rest(f, _vow_world())


## The deeds of this character, and the vow a boss was called back with (Vow; the character's file keeps both).
var vow: Vow = Vow.new()
## The talents open to this character, and the elites on the way to them (the character's file keeps it), alone and in a session: there the host counts and tells
## (NetSession.elite_counted).
var talents: Talents = Talents.new()


## Whose rules they are now, and a word on each elite of the second dungeon felled until its kind's talents are open.
func _watch_talents() -> void:
	player.talents = talents
	player.deed_names = vow
	player.talent_light.step(player)
	HereticKindsView.watched = player
	var w: GameWorld = current_world()
	hud.shot_marks.elites = Talents.marks(arena_here(), player)
	if w != null and w.dust_view != null:
		w.dust_view.mark(Talents.sunk(hud.shot_marks.elites))
	for kind: StringName in talents.news:
		var n: int = talents.felled[kind]
		print("EVENSONG_TALENT %s %d of %d" % [kind, n, Config.TALENT_ELITES])
		if Talents.known(kind) and n <= Config.TALENT_ELITES:
			var row: String = hud.next_hint if not hud.next_hint.is_empty() else "".join(hud.next_step)
			hud.note(NamesKo.talent_count(kind, n, row.ends_with(NamesKo.TALENT_TILL)), Config.NOTE_GOAL_MS if n == Config.TALENT_ELITES else Config.NOTE_MS)
			if crafting_open():
				hud.crafting.refresh()
	talents.news.clear()


## Its fight has begun since the last save: the files are to know (_tick_progress_saves), or closing the game by force would give the vow back.
var _vow_unsaved: bool = false
## A session's favour not in the world's file yet, and how many were served that day when last looked (_tick_progress_saves).
var _favour_unsaved: bool = false
var _served_saved: int = 0
var _shares_saved: int = 0


## The world a vow is taken in, as the character's file has it (SaveStore.name_refusal): its name; a guest is told none of his host's, so its seed.
func _vow_world() -> String:
	return world_name if net.role != NetSession.Role.CLIENT else "guest-%x" % (world.data.world_seed & 0xFFFFFFFF)


## A guest's: he paid for the call of his vow since he came in, or heard that it stands and is paid by him. From then on its end is told him (Note.CALL_WON), and the host's
## bits, which may come before or after that word, say nothing of it.
var _vow_stands: bool = false


## The vow held on a boss of this world who is called no more is over (he fell in a session, or in a build that only carried the key). The tomb's waits for
## its next opening.
func _forget_stale_vow() -> void:
	if Vow.boss_of(vow.taken) in [&"", Config.TOMB_ROOT] or Vow.of_day(vow.taken) or vow.world != _vow_world():
		return
	if net.role == NetSession.Role.CLIENT:
		var heard: int = world_progress().heard_calls if world_progress() != null else -1
		if heard >= 0 and not _vow_stands:  # held from an earlier evening: does that call still stand, and is it one he paid for?
			var boss: int = WorldProgress.boss_of_call(Vow.boss_of(vow.taken))
			_vow_stands = heard & (1 << boss) != 0 and world_progress().paid_by(boss) & (1 << Config.CLASSES.find(player.class_id())) != 0
			if not _vow_stands:
				vow.drop()
		return
	var f: BossFight = world_progress().fight_for(Vow.boss_of(vow.taken)) if world_progress() != null else null
	if f != null and not f.called:
		vow.drop()


## The world and its day on which he last had a boss called back, was beaten by a called one, or saw a vow on one end ("" = not yet in this run: not in the file):
## who has a name by a vow is not told of the next again that day (_after_silver). By the door of its room he is offered another try as ever.
var _tried_on: String = ""


func _vow_day() -> String:
	return "%s %d" % [_vow_world(), sky_day()]


## Whether `at`, on the map shown, is in the room of a called boss that is awake.
func _called_fight_at(at: Vector2) -> bool:
	var f: BossFight = boss_fight()
	return f != null and f.called and f.room != null and f.room.holds(at) and f.sim != null and f.sim.awake()


## The player's weapon goes by the next of its names, in a session too: it is only his own to see. The next save keeps it.
func turn_name() -> void:
	var s: ItemStack = WornPanel.weapon(player)
	if s == null:
		return
	vow.turn(s.id, player.class_id())
	if crafting_open():
		hud.crafting.refresh()  # the anvil's row is of the name it goes by now
	print("EVENSONG_VOW named %s of %d" % [vow.goes_by(s.id, player.class_id()), vow.of_item(s.id, player.class_id()).size()])


## The vows that may be taken here: those not yet done. The tomb's goes with no call: from the second dungeon's opening on, where that has a tomb (a client
## has not seen it yet), whatever became of it, never in place of a boss's, and its row stays after it was taken.
func _vows_open() -> Array[StringName]:
	var out: Array[StringName] = []
	_forget_stale_vow()
	var other: StringName = Vow.boss_of(vow.taken) if vow.world == _vow_world() else &""  # one vow at a time: another boss's waits for that fight
	if other == Config.TOMB_ROOT or Vow.of_day(vow.taken):
		other = &""  # neither was paid for: another may be taken in its place
	var unpaid: bool = vow.taken.is_empty() or Vow.boss_of(vow.taken) == Config.TOMB_ROOT or Vow.of_day(vow.taken)  # no boss's, whatever world that was paid in
	var tomb: bool = unpaid and _tomb_may_open()
	for id: StringName in Config.VOWS:
		var of: StringName = Vow.boss_of(id)
		if not vow.names.has(id) and (other.is_empty() or of == other) and (of != Config.TOMB_ROOT or tomb):
			out.append(id)
	var today: StringName = _day_vow()
	if not today.is_empty():
		out.append(today)
	if world_progress() != null:
		world_progress().vow_held = vow.taken if vow.world == _vow_world() else &""
	return out


## Whether there is a tomb in this world to take a vow for: from the second dungeon's opening on (a client has not seen it yet).
func _tomb_may_open() -> bool:
	var below: GameWorld = worlds.get(Config.MAP_DUNGEON2)
	return world_progress() != null and world_progress().altar_tier >= Config.ENTRANCE2_TIER \
		and (net.role == NetSession.Role.CLIENT or below != null and below.data != null and Tomb.on(below.data).has_area())


## The next name his silver weapon may get here (&"": none now, or he holds a vow already, whose name that is): the first vow of the relic bench he has not kept, else
## the one so many of the day's give, which are for one alone.
func _next_silver() -> StringName:
	var p: WorldProgress = world_progress()
	if p == null or not hud.held_vow.is_empty():
		return &""
	for id: StringName in Config.VOWS:
		if not vow.names.has(id) and (_tomb_may_open() if Vow.boss_of(id) == Config.TOMB_ROOT else p.can_call(Vow.boss_of(id))):
			return id
	return Config.DAY_NAMES.get(vow.next_name(), &"") if p.altar_tier >= Config.ENTRANCE2_TIER else &""


## The vow of the day to be taken here now (DayVow; &"" = none): once in Config.DAY_EVERY days in a world, from the second dungeon's opening on, and never in place of a
## boss's (the tomb's costs nothing: that gives way), whatever world that was paid in (nor for a guest who lost his host: he never had the second dungeon). The one he holds here counts as one he can keep: its row does not go from under it. Broken, it may be taken again.
## `near`: the chests by the bench, where its window is not open on them.
func _day_vow(near: Array[WorldData.Chest] = hud.crafting.chests) -> StringName:
	var p: WorldProgress = world_progress()
	var below: GameWorld = worlds.get(Config.MAP_DUNGEON2)
	var known: bool = below != null and below.data != null  # not to a guest who was not down there yet
	if p == null or not (known or net.role == NetSession.Role.CLIENT) or p.altar_tier < Config.ENTRANCE2_TIER or vow.done_lately(_vow_world(), p.day) \
			or not (vow.taken.is_empty() or Vow.of_day(vow.taken) or Vow.boss_of(vow.taken) == Config.TOMB_ROOT):
		return &""
	var away: Suit = hud.chest.suit
	var in_it: WorldData.Chest = worlds[away.map].data.chest_at(away.cell) \
		if away.world == _vow_world() and worlds.has(away.map) and worlds[away.map].data != null else null
	var gear: Array[ItemStack] = DayVow.owned(player.inventory, near, away, in_it, not _in_session())
	var there: Arena = arenas.get(Config.MAP_DUNGEON2) if not _in_session() else null
	var held: StringName = vow.taken if vow.world == _vow_world() else &""
	return DayVow.pick(world.data.world_seed, p.day, func(id: StringName) -> bool:
		return id == held or DayVow.suits(id, player.class_id(), gear) and (DayVow.is_there(id, below.data, there) if known
			else DayVow.has_rooms(id, world.data.world_seed, DungeonSet.under(world.data).sizes[Config.MAP_DUNGEON2])))


## The day's vow of row `r` is taken, in place of an older one of these; not by a row left over from before a dawn or a win with the bench open. No fight
## that was begun by now counts for it (DayVow.first).
func _take_day(r: Crafting.Recipe) -> void:
	if r.vow != _day_vow():
		hud.crafting.vows = _vows_open()
		return
	if Vow.boss_of(vow.taken) == Config.TOMB_ROOT and vow.world == _vow_world():
		hud.note(NamesKo.VOW_LET_GO_TOMB)
	vow.take(r.vow, _vow_world())
	_vow_unsaved = true
	_vow_told = 0
	_day_on = false
	_day_ends = -1
	_day_from = -1
	print("EVENSONG_VOW taken %s day=%d" % [r.vow, world_progress().day])
	hud.note(NamesKo.DAY_TAKEN % NamesKo.day_now(r.vow, player.class_id(), []), Config.NOTE_GOAL_MS)
	if Vow.number(r.vow, "iron", player.class_id()) > 0:
		_tell_vow()  # a drink's working is over by the time he is down there
	if Vow.number(r.vow, "bare", player.class_id()) > 0:
		hud.note(NamesKo.DAY_BARE_TAKEN, Config.NOTE_GOAL_MS)
	if _in_session():
		hud.note(NamesKo.DAY_TAKEN_TOGETHER, Config.NOTE_GOAL_MS)
	hud.crafting.vows = _vows_open()


## A boss was called back by `r`, with a vow or without: an older one on this boss here is over; one held from another world gives way only to a new one. Or
## `r` is the tomb's, whose vow goes with no call and which no host is asked for.
func _take_vow(r: Crafting.Recipe) -> void:
	_tried_on = _vow_day()
	if vow.world == _vow_world() and Vow.boss_of(vow.taken) == r.call:
		vow.drop()
	if r.vow.is_empty():
		return
	if vow.world == _vow_world() and Vow.boss_of(vow.taken) == Config.TOMB_ROOT and not r.tomb:
		hud.note(NamesKo.VOW_LET_GO_TOMB)
	if Vow.of_day(vow.taken) and vow.world == _vow_world():
		hud.note(NamesKo.DAY_LET_GO)
	vow.take(r.vow, _vow_world())
	_vow_stands = true
	_vow_unsaved = _vow_unsaved or r.tomb
	print("EVENSONG_VOW taken %s" % r.vow)
	if r.tomb and _tomb_spent():
		hud.note(NamesKo.VOW_TOMB_COST.format({"n": Config.TOMB_CRYSTALS}), Config.NOTE_GOAL_MS)
	if _in_session():
		hud.note(NamesKo.VOW_SHARE, Config.NOTE_GOAL_MS)  # first: the newest line stands on top
	hud.note((NamesKo.VOW_TAKEN_TOMB if r.tomb else NamesKo.VOW_TAKEN).format({"asks": NamesKo.vow_asks(r.vow, player.class_id())}), Config.NOTE_GOAL_MS)
	if crafting_open():
		hud.crafting.vows = _vows_open()  # one at a time: the others' rows go
	_vow_told = 0
	_tell_vow()


## Whether the second dungeon's tomb lies there won and empty, as far as this machine has that map (a client only while he is on it).
func _tomb_spent() -> bool:
	var below: GameWorld = worlds.get(Config.MAP_DUNGEON2)
	if net.role == NetSession.Role.CLIENT or below == null or below.data == null:
		return false
	var at: Rect2i = Tomb.on(below.data)
	return at.has_area() and Tomb.spent_at(below.data, at.position)


## The call asked of a session's host last, with its vow or without (craft_row; null: none waits). The host is asked for the plain call: the vow is this
## machine's own, and taken as his word comes that the call was paid (_on_told).
var _call_asked: Crafting.Recipe = null
var _call_asked_at: int = 0


## Whether the host may be asked for the call of `r` now, which then waits for his word. The last one's answer first: a second would be paid for and take its
## place, and neither vow be taken.
func _may_ask_call(r: Crafting.Recipe) -> bool:
	if _call_asked != null and _ticks_run - _call_asked_at <= Config.NET_SWAP_WAIT_TICKS:
		return false
	_call_asked = r
	_call_asked_at = _ticks_run
	return true


## The host's word that the local player's payment for the boss of dungeon `map` was taken.
func _call_paid(map: int) -> void:
	var r: Crafting.Recipe = _call_asked
	_call_asked = null
	if r != null and WorldProgress.map_of_call(r.call) == map:
		_take_vow(r)


## In a session: whether the vow's boss was seen asleep on this map since the player came here, so that he is there from its waking on.
var _vow_here: bool = false


## Whether the fight at the tomb counts for his vow on it: seen from the tomb's opening on, on this map since. The tomb with its room, for whether he is in it
## (Tomb.has_in; null: not looked for on this map yet).
var _tomb_on: bool = false
var _tomb_place: Tomb = null


func _in_tomb_room() -> bool:
	if not _tomb_rect.has_area():
		return false
	if _tomb_place == null:
		_tomb_place = Tomb.new()
		_tomb_place.setup(_tomb_rect, QuietRooms.tombs(player.data.world_seed, player.data.size, player.data.map_id))
	return _tomb_place.has_in(player)


## Each tick, after _watch_tomb (`was`: what the tomb was before it): the vow on the tomb's root (Crafting.Recipe.tomb), alone and in a session. It waits for the
## tomb to be opened, by whomever, while he is in its room; one opened without him is none of it. From then on the fight is his room's, its doorway too, until
## the root is dead. What he did is in the tomb's own record (Tomb.record), of which his host tells a client (_vow_record).
func _watch_tomb_vow(was: int) -> void:
	hud.tomb_line = ""
	if Vow.boss_of(vow.taken) != Config.TOMB_ROOT or vow.world != _vow_world():
		_tomb_on = false
		return
	var inside: bool = _in_tomb_room()
	if not vow.begun and inside and was == WorldData.PLACEABLE_TOMB_SEALED and _tomb_was == WorldData.PLACEABLE_TOMB_OPEN:
		vow.begun = true
		_vow_unsaved = true
		_tomb_on = true
	if not vow.begun:
		if inside:
			var none: FightRecord = FightRecord.new()
			none.pack = _tomb_told if net.role == NetSession.Role.CLIENT else Tomb.turn_of(world_progress())
			hud.tomb_line = NamesKo.vow_now(vow.taken, none, player.get_instance_id(), player.class_id()) \
				if _tomb_was == WorldData.PLACEABLE_TOMB_SEALED else NamesKo.VOW_TOMB_NEXT
		return
	if not _tomb_on:  # left in the middle of it
		_vow_broken("left", null)
		return
	var there: Arena = arena_here() if net.role != NetSession.Role.CLIENT else null
	var own: FightRecord = there.tomb.record if there != null and there.tomb != null else null
	if _tomb_was == WorldData.PLACEABLE_TOMB_EMPTY:
		if own != null:
			_on_tomb_won(own)
		return  # a client: till his host's word (_on_tomb_won, _tomb_unfought)
	var r: FightRecord = _vow_record(own, FightRecord.TOMB)
	var what: Array = _vow_held()
	var why: String = _vow_broken_by(r, what)
	if why.is_empty() and not inside:
		why = "left"
	if not why.is_empty():
		_tomb_on = false
		_vow_broken(why, r, what)
	else:
		hud.tomb_line = _vow_line(r, FightRecord.TOMB)


## A client's: the root fell, and no numbers of his came with that word (they stand before it: SessionClient.on_shots): his host did not have him in the room.
func _tomb_unfought() -> void:
	if _tomb_on and Vow.boss_of(vow.taken) == Config.TOMB_ROOT:
		_tomb_on = false
		hud.tomb_line = ""
		_vow_broken("absent", null)


## The tomb's root fell with him in its room: `r`, whole now, says whether his vow on it was kept.
func _on_tomb_won(r: FightRecord) -> void:
	if not _tomb_on or player == null or hud == null or Vow.boss_of(vow.taken) != Config.TOMB_ROOT:
		return
	_tomb_on = false
	if net.role == NetSession.Role.CLIENT:
		r.pack = maxi(_tomb_told, 0)
	var what: Array = _vow_held()
	var why: String = _vow_broken_by(r, what)
	if why.is_empty():
		why = Vow.missed(vow.taken, r, player.get_instance_id(), player.class_id())
	hud.tomb_line = ""
	_vow_over(why, r, what, VOW_HEARD_AFTER[Config.TOMB_ROOT])


## Whether the fight of the day's vow is under way, how many of its kind had ended before it (DayVow.ends; -1: not on its map), and the number of the first
## that counts (DayVow.first; -1: to be looked up).
var _day_on: bool = false
var _day_ends: int = -1
var _day_from: int = -1
## Those fights as this machine is told of them in a session, whatever he holds; and whether it was one at the last look.
var _day_fights: DayFights = DayFights.new()
var _day_shared: bool = false


## Each tick, after _watch_tomb_vow, whose line it takes: the vow of the day (DayVow), in the second dungeon. Nothing counts till its fight begins. From then
## on it is one fight till it ends, though they lose him and find him again; one that ends otherwise than won (they were kept out, or walled in) is none.
## Nor is one that began with armour on where none may be worn, and he is told: he is right to wear it down to there. While a pack is only after him
## he may still take it off; once it is hurt the next one counts.
## An ambush sprung or a pack hurt before he took the vow, or in a session before he came near, is not looked at, and nothing is said of it. One that can
## never be kept any more (DayVow.hopeless: the packs' last den is cleansed) is let go of without a word: it was not broken, and the bench has another.
func _watch_day_vow() -> void:
	var shared: bool = _in_session()
	if shared:
		_day_fights.look(arena_here() if current_map == Config.MAP_DUNGEON2 else null, player.sim_position, _ticks_run)
	if shared != _day_shared:  # the game was opened to others, or they left: the numbers are others now, and the fight under way is none
		_day_shared = shared
		_day_on = false
		_day_ends = -1
		_day_from = -1
		vow.begun = vow.begun and not Vow.of_day(vow.taken)
	if not Vow.of_day(vow.taken) or vow.world != _vow_world():
		_day_on = false
		_day_ends = -1
		_day_from = -1
		return
	var there: Arena = arenas.get(Config.MAP_DUNGEON2)
	var a: DayFights = _day_fights if shared else DayFights.of(there)
	if shared and current_map == Config.MAP_DUNGEON2 and Vow.boss_of(vow.taken) == Config.DAY_AMBUSH:
		_day_fights.find_rooms(current_world().data, _ticks_run)
	var below: GameWorld = worlds.get(Config.MAP_DUNGEON2)
	var knows: bool = not shared or current_map == Config.MAP_DUNGEON2  # whether a pack is about
	if _ticks_run % DAY_MARK_LOOK_TICKS == 0 and knows and not vow.begun and below != null and below.data != null and DayVow.hopeless(vow.taken, below.data, a):
		print("EVENSONG_VOW let go %s" % vow.taken)
		vow.drop()
		_vow_unsaved = true
		_look_at_vows()
		return
	if _day_from < 0:
		_day_from = DayVow.first(vow.taken, a)
	if current_map != Config.MAP_DUNGEON2:
		a = null
		if shared:
			_day_from = -1  # told of no fight there, it counts from none again
	if a == null or not _day_on and vow.begun:  # out of it, or the game was closed in it
		_day_ends = -1
		_day_on = false
		if vow.begun:
			_vow_broken("gone", null)
		return
	var id: StringName = vow.taken
	var what: Array = _vow_held()
	if _day_ends < 0:
		_day_ends = DayVow.ends(id, a)
	if _vow_told == 0:
		_vow_told = 1
		hud.note(NamesKo.day_now(id, player.class_id(), what), Config.NOTE_GOAL_MS)
	if not _day_on:
		var dressed: bool = not what.is_empty() and Vow.number(id, "bare", player.class_id()) > 0
		var next: int = DayVow.first(id, a)
		if dressed and DayVow.number(id, a) >= _day_from and next > DayVow.number(id, a) and (DayVow.fought(id, a) or DayVow.won(id, a, _day_ends)):
			_day_from = next
			hud.note(NamesKo.DAY_BARE_DRESSED, Config.NOTE_GOAL_MS)
		var counts: bool = DayVow.number(id, a) >= _day_from
		var on: bool = counts and DayVow.fought(id, a) and not dressed
		if on or not counts or dressed or not DayVow.won(id, a, _day_ends):  # else one begun and won since the last look
			_day_ends = DayVow.ends(id, a)
			if not on and DayVow.near(id, a, player.sim_position, _day_from):
				hud.tomb_line = NamesKo.day_now(id, player.class_id(), what)
			if not on:
				return
		_day_on = true
		vow.begun = true
		_vow_unsaved = true
		_vow_bottles = player.bottles_used
	var why: String = _vow_broken_by(null, what)
	var won: bool = DayVow.won(id, a, _day_ends)
	if why.is_empty() and not won and not DayVow.over(id, a):
		hud.tomb_line = NamesKo.day_now(id, player.class_id(), what)
		return
	_day_on = false
	_day_ends = DayVow.ends(id, a)
	if not why.is_empty():
		_vow_broken(why, null, what, VOW_HEARD_AFTER[Config.TOMB_ROOT] if won else 0.0)
	elif won:
		_day_kept(id)
	else:
		vow.begun = false
		_vow_unsaved = true
		hud.note(NamesKo.DAY_UNDECIDED, Config.NOTE_GOAL_MS)


## Offline, as the game starts: who comes with empty hands into the world made now (Afresh) is told that his days count, and has what a new character starts
## with. A run of his in another world is over by it; one in a world of this name, deleted since, was over already.
func _begin_afresh() -> void:
	if loaded != null or world_name.is_empty() or character == null or hud == null or player == null or _in_session():
		return
	if vow.afresh == world_name:
		vow.afresh = ""
		_vow_unsaved = true
	if not Afresh.knows(character) or not Afresh.empty(character):
		return
	vow.afresh = world_name
	_vow_unsaved = true
	if player.inventory.count_of(Combat.class_weapon(player.class_id())) == 0:
		give_start_weapon(player, true)
	give_start_torches(player)
	print("EVENSONG_AFRESH begun world=%s fewest=%d" % [world_name, vow.fewest])
	hud.note(NamesKo.afresh_begun(), Config.NOTE_GOAL_MS)


## That run, every tick: over in a session or in another world; done when the boss falls, on whatever day of the world it is.
func _watch_afresh() -> void:
	if vow.afresh.is_empty():
		return
	var why: String = NamesKo.AFRESH_SESSION if _in_session() else NamesKo.AFRESH_ELSEWHERE if vow.afresh != world_name else ""
	if not why.is_empty():
		vow.afresh = ""
		_vow_unsaved = true
		print("EVENSONG_AFRESH over")
		hud.note(NamesKo.AFRESH_OVER.format({"why": why}), Config.NOTE_GOAL_MS)
		return
	var progress: WorldProgress = world_progress()
	if progress == null or not Afresh.fell(progress):
		return
	var before: int = vow.fewest
	var named: bool = vow.done_afresh(progress.day)
	_vow_unsaved = true
	print("EVENSONG_AFRESH done days=%d before=%d" % [progress.day, before])
	hud.note_later(NamesKo.afresh_done(progress.day, before), &"vow_kept")  # his fall, his relic and the record of the fight come first
	if named:
		hud.note_later(NamesKo.AFRESH_NAMED.format({"weapon": NamesKo.item_of_deed(Vow.silver(player.class_id()), 0, vow.shown(), player.class_id())}))


## What he does for the first time in iron (FirstDeed); and the one of them his weapon's card tells of, looked for anew now and then.
var _firsts: FirstDeed = FirstDeed.new()


func _watch_firsts() -> void:
	hud.held_vow = vow.taken if not vow.taken.is_empty() and vow.world == _vow_world() and not Vow.boss_of(vow.taken).is_empty() else &""
	hud.mark_vow(hud.held_vow, vow.begun)
	if _in_session():
		_firsts.forget()
		if _firsts.stopped(player.sim_position, arena_here(), _ticks_run):
			_done_first(FirstDeed.PROCESSION)
	else:
		_firsts.called = false
		for id: StringName in _firsts.done(arenas):
			_done_first(id)
	if _ticks_run % DAY_MARK_LOOK_TICKS == 0:
		_look_for_next()


func _look_for_next() -> void:
	hud.next_silver = _next_silver()
	if _in_session():
		var land: GameWorld = _live_world(Config.MAP_SURFACE)
		if land == null or land.data == null:
			return
		var left: int = FirstDeed.shrines_on(land.data)
		var comes: bool = _firsts.called if day_clock.phase() != DayClock.Phase.DAY else Procession.comes(land.data.world_seed, sky_day())
		hud.next_deed = FirstDeed.next(vow.names, current_map, comes and left > 0, left)
		return
	var a: Arena = arenas.get(Config.MAP_SURFACE)
	hud.next_deed = FirstDeed.next(vow.names, current_map, FirstDeed.tonight(a, sky_day(), day_clock.phase() != DayClock.Phase.DAY), FirstDeed.shrines(a))


## Deed `id` is done: a name, if the weapon he has now is his iron one (broken or not) and he has not got it yet.
func _done_first(id: StringName) -> void:
	var s: ItemStack = WornPanel.weapon(player)
	if s == null or not Vow.is_iron(s.id, player.class_id()) or not vow.done_first(id):
		return
	_vow_unsaved = true
	print("EVENSONG_VOW first %s" % id)
	hud.note_later(NamesKo.FIRST_NAMED.format({"weapon": NamesKo.item_of_deed(Element.plain(s.id), s.grade, id, player.class_id())}), &"vow_kept")
	_look_for_next()


## The vow of the day `id` was kept: what it gives goes into the bag, or to his feet if that is full, and with it into the files. In a session it gives
## nothing: the bags are the host's to fill, who knows of nobody's vow.
func _day_kept(id: StringName) -> void:
	var gives: StringName = Vow.gives(id)
	var named: bool = vow.keep_day(_vow_world(), world_progress().day)
	_vow_unsaved = true
	print("EVENSONG_VOW kept %s day=%d days=%d" % [id, vow.day_done, vow.days])
	Sfx.later(VOW_HEARD_AFTER[Config.TOMB_ROOT], &"vow_kept")
	var down: bool = not _in_session() and player.inventory.add(gives, 1) > 0
	if down:
		var at: Vector2i = Aim.feet_cell(player.sim_position) * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2)
		var e: EditLog.WorldEdit = EditLog.WorldEdit.drop_put(WorldData.Drop.new(current_world().data.new_drop_id(), gives, 1, ItemDB.normalize_grade(gives), at))
		current_world().apply_edit(e)
		_log_edit(e)
	if named:
		hud.note(NamesKo.VOW_KEPT.format({"weapon": NamesKo.item_of_deed(Vow.silver(player.class_id()), 0, vow.shown(), player.class_id())}), Config.NOTE_GOAL_MS)
	hud.note(NamesKo.DAY_KEPT_TOGETHER.format({"n": vow.days}) if _in_session() else NamesKo.day_kept(id, down), Config.NOTE_GOAL_MS)
	_look_at_vows()


## The vow he held is over: with the bench open its rows are looked at anew.
func _look_at_vows() -> void:
	if crafting_open():
		hud.crafting.vows = _vows_open()
		hud.crafting.refresh()


## A session's _watch_vow, of the fight on this machine's map (`f`; null: none, or a guest just come who has heard nothing of it yet: SessionBots.boss_here.
## A guest's is a shadow of the host's: its record is what the host last said of him, _vow_record). Dead, it waits for the word of the win (_vow_won).
func _watch_vow_in_session(f: BossFight) -> void:
	if hud == null or player == null:
		return
	hud.vow_line = ""
	if net.role == NetSession.Role.CLIENT:
		_forget_stale_vow()
	if f == null or f.sim == null or f.sim.state == BossSim.State.DEAD or vow.taken.is_empty() or vow.world != _vow_world() \
			or Vow.boss_of(vow.taken) != f.call_id():
		return
	if not f.sim.awake() or f.sim.state == BossSim.State.RETURN:  # he walks home to begin anew: asleep for one tick only, which a guest may not see
		_vow_here = true
		if vow.begun:
			_vow_broken("reset", null)
		else:
			_tell_on_the_way(f)
		return
	if not _vow_here:
		_vow_broken("absent", null)  # he came, or came back, to a fight that goes on
		return
	var what: Array = _vow_held()
	if not vow.begun:
		vow.begun = true
		_vow_unsaved = true
		_vow_bottles = player.bottles_used
	var boss: int = f.number()
	var r: FightRecord = _vow_record(f.record, boss)
	var why: String = _vow_broken_by(r, what)
	if not why.is_empty():
		_vow_broken(why, r, what)
	else:
		hud.vow_line = _vow_line(r, boss)


## What the player has done in the fight with `boss` (WorldProgress.BOSS_*, FightRecord.TOMB) that is on where he is, for his vow on it: `own` counts it on this
## machine; a guest's is as his host last said (NetCombat.fight_on), nothing before the first word. The time in it is the host's too: only that breaks a vow.
func _vow_record(own: FightRecord, boss: int) -> FightRecord:
	var r: FightRecord = own
	if net.role == NetSession.Role.CLIENT:
		r = net.client.combat.fight_on(boss, player.get_instance_id()) if net.client != null and net.client.combat != null else null
	if r == null:
		r = FightRecord.new()
	if boss == FightRecord.TOMB and net.role == NetSession.Role.CLIENT:
		r.pack = maxi(_tomb_told, 0)
	return r


## The line of it on the screen, on which a guest's time runs on from that word.
func _vow_line(r: FightRecord, boss: int) -> String:
	var since: int = net.client.combat.fight_since(boss) if net.role == NetSession.Role.CLIENT and net.client != null and net.client.combat != null else 0
	return NamesKo.vow_now(vow.taken, r, player.get_instance_id(), player.class_id(), since)


## The called boss of dungeon `map` fell in a session: a vow still held on it was taken by one who was not at the fight (_vow_won has the others').
func _vow_unfought(map: int) -> void:
	if vow.world == _vow_world() and Vow.boss_of(vow.taken) == WorldProgress.call_on(map):
		_vow_broken("absent", null)


## How near the player had come to the boss of his vow when he was last told what would break it: 0 not yet on this map (_show_map), 1 in his dungeon,
## 2 at his room.
var _vow_told: int = 0
## What he had used up by the time the fight began (Player.bottles_used).
var _vow_bottles: int = 0


## Says what the player has now that would break his vow, if anything.
func _tell_vow() -> void:
	var what: Array = Vow.holding(vow.taken, player)
	var text: String = NamesKo.would_break(what, Vow.of_day(vow.taken)) if not what.is_empty() else ""
	if not text.is_empty() and not hud.noting(text):
		hud.note(text, Config.NOTE_GOAL_MS)


## `f` still sleeps: what would break it told once as he comes to its dungeon and once as he comes to its room, there with what the vow asks, each time he goes there.
func _tell_on_the_way(f: BossFight) -> void:
	if current_map != BossSim.map_of(f.id):
		return
	var now: int = 2 if f.room.floor_px().grow(Config.VOW_TELL_TILES * Config.TILE).has_point(player.sim_position) else 1
	if now > _vow_told:
		_vow_told = now
		var asks: String = NamesKo.VOW_TAKEN.format({"asks": NamesKo.vow_asks(vow.taken, player.class_id())})
		if now == 2 and not hud.noting(asks):  # what it asks, as the fight is a step away: he may have taken it an hour ago, or just now by the door
			hud.note(asks, Config.NOTE_GOAL_MS)
		_tell_vow()


## Each step of `f`'s arena, after its fight's word (_log_boss): whether the vow taken with its call still holds, and the line that says how it stands.
func _watch_vow(f: BossFight) -> void:
	if vow.taken.is_empty() or _in_session() or player == null or hud == null or vow.world != world_name \
			or Vow.boss_of(vow.taken) != f.call_id():
		return
	if not f.called:  # killed since in a build that only carried the key
		vow.drop()
		return
	var awake: bool = f.sim != null and f.sim.awake() and f.record != null
	var why: String = ""
	var what: Array = []
	if not awake:
		why = "reset" if vow.begun else ""
		if why.is_empty():
			_tell_on_the_way(f)
	else:
		what = _vow_held()
		if not vow.begun:
			vow.begun = true
			_vow_unsaved = true
			_vow_bottles = player.bottles_used
		why = _vow_broken_by(f.record, what)
	if not why.is_empty():
		_vow_broken(why, f.record, what)
	else:
		hud.vow_line = NamesKo.vow_now(vow.taken, f.record, player.get_instance_id(), player.class_id()) if awake else ""


## What the player has that breaks his vow now. Of what a bottle does to him only what works as the boss wakes: from then on his own are counted
## (Player.bottles_used), and what another throws at him in a session is not his doing.
func _vow_held() -> Array:
	return [] if vow.begun and Vow.number(vow.taken, "dry", player.class_id()) > 0 else Vow.holding(vow.taken, player)


## What of the vow the fight `r` has broken by now, the player having `what` (_vow_held); "" = nothing. A drink says so, not that it works.
func _vow_broken_by(r: FightRecord, what: Array) -> String:
	if player.vitals.life != Vitals.Life.ALIVE:
		return "fell"
	if Vow.number(vow.taken, "dry", player.class_id()) > 0 and player.bottles_used > _vow_bottles:
		return "drank"
	if not what.is_empty():
		return "worn" if Vow.number(vow.taken, "bare", player.class_id()) > 0 else "held"
	return Vow.broken(vow.taken, r, player.get_instance_id(), player.class_id()) if r != null else ""


## `after`: when it is heard (sec).
func _vow_broken(why: String, r: FightRecord, what: Array = [], after: float = 0.0) -> void:
	print("EVENSONG_VOW broken %s: %s" % [vow.taken, why])
	hud.note(NamesKo.vow_broken(vow.taken, why, r, player.get_instance_id(), player.class_id(), what), Config.NOTE_GOAL_MS)
	hud.vow_line = ""
	if after > 0.0:
		Sfx.later(after, &"vow_broken")
	else:
		Sfx.ui(&"vow_broken")
	if Config.VOWS.has(vow.taken):
		_tried_on = _vow_day()
	vow.broke()
	_look_at_vows()


## PROVISIONAL: whether the vow was kept is heard so long after its boss fell (sec), whose own sound is over by then.
const VOW_HEARD_AFTER: Dictionary[StringName, float] = {Config.CALL_LEADER: 1.0, Config.CALL_SAINT: 2.4, Config.TOMB_ROOT: 1.0}


## A called boss fell to the player: `r`, whole now, says whether the vow was kept (the blow of the last tick too).
func _vow_won(r: FightRecord, who: StringName) -> void:
	if vow.taken.is_empty() or not r.called or vow.world != _vow_world() \
			or Vow.boss_of(vow.taken) != WorldProgress.call_of(who):
		return
	var what: Array = _vow_held()
	var why: String = "absent" if _in_session() and not (vow.begun and _vow_here) else _vow_broken_by(r, what)
	if why.is_empty():
		why = Vow.missed(vow.taken, r, player.get_instance_id(), player.class_id())
	_vow_over(why, r, what, VOW_HEARD_AFTER[WorldProgress.call_of(who)])


## The fight `r` of the vow is over: broken by `why`, or kept ("").
func _vow_over(why: String, r: FightRecord, what: Array, after: float) -> void:
	if not why.is_empty():
		_vow_broken(why, r, what, after)
		return
	print("EVENSONG_VOW kept %s" % vow.taken)
	if Config.VOWS.has(vow.taken):
		_tried_on = _vow_day()
	Sfx.later(after, &"vow_kept")
	_vow_unsaved = _vow_unsaved or net.role == NetSession.Role.CLIENT or Vow.boss_of(vow.taken) == Config.TOMB_ROOT  # else written at the boss's fall
	vow.keep()
	hud.vow_line = ""
	hud.note(NamesKo.VOW_KEPT.format({"weapon": NamesKo.item_of_deed(Vow.silver(player.class_id()), 0, vow.shown(), player.class_id())}), Config.NOTE_GOAL_MS)


## A leader fell where the local player is (offline, or a session's word: NetSession.fight_won).
func _on_fight_won(r: FightRecord, who: StringName) -> void:
	if player != null and hud != null:
		_vow_won(r, who)
		if _in_session() and who == BossSim.LEADER and FirstDeed.won(boss_fight(), player.sim_position):
			_done_first(FirstDeed.LEADER)
	if player != null and hud != null:
		hud.show_record(NamesKo.fight_record(r, who, player.get_instance_id(), player.class_id(), r.remember(who, player.class_id())))


## 2-4c: in a session the saint's death says itself as offline (_log_boss's note) on every machine, whatever map it is on: the host as its fight
## dies, a client as the world message's bit arrives live. The first look only takes the flag (a world opened, or joined, with it dead says
## nothing; a client looks from its first world message on, which brings the flag). Playtest 12-11 (dungeon1-2): the leader's the same way
## (its flag, bit 0 of the same byte).
func _say_saint_fell() -> void:
	var progress: WorldProgress = world_progress()
	if hud == null or progress == null or net.client != null and net.client.tally_msgs == 0:
		return
	var dead: int = 1 if progress.boss2_defeated else 0
	if _saint_fell_seen == 0 and dead == 1:
		_say_fall(BossSim.SAINT)
	_saint_fell_seen = dead
	var leader: int = 1 if progress.boss_defeated else 0
	if _leader_fell_seen == 0 and leader == 1:
		_say_fall(BossSim.LEADER)
	_leader_fell_seen = leader
	var demon: int = 1 if progress.boss3_defeated else 0
	if _demon_fell_seen == 0 and demon == 1:
		_say_fall(BossSim.DEMON)
	_demon_fell_seen = demon


## R85 (사람이 정함): a client watching a boss fall on its own map says it every time (the flags above only say the first; a boss that comes
## back, Config.BOSS_RESPAWNS, falls again). Offline and the host say each kill from the fight's events (_log_boss). The flag's own note
## and the watched fall each stay quiet when the fall was said within FELL_SAID_MS (the same fall, seen both ways, in either order).
const FELL_SAID_MS: int = 5000
## When each boss's fall (WorldProgress.BOSSES) was last said (ms; far past: never).
var _fell_said_ms: Array[int] = [-FELL_SAID_MS - 1, -FELL_SAID_MS - 1, -FELL_SAID_MS - 1]


func _say_fall(who: StringName) -> void:
	var k: int = WorldProgress.boss_on(BossSim.map_of(who))
	if Time.get_ticks_msec() - _fell_said_ms[k] <= FELL_SAID_MS:
		return
	_fell_said_ms[k] = Time.get_ticks_msec()
	hud.note(NamesKo.fell(who))


func _say_watched_fall(f: BossFight, was_dead: bool) -> void:
	if net.client != null and not was_dead and f.sim.state == BossSim.State.DEAD and not f.called:  # a called one's: the host's word (CALL_WON) is on its way
		_say_fall(f.id)


var _leader_fell_seen: int = -1
var _demon_fell_seen: int = -1
## The fight _watch_boss last looked at, whether blows landed on its boss since it was last home whole, whether it was asleep, and each
## pillar's [hits, fallen] then.
var _watched_fight: BossFight = null
var _watched_hurt: bool = false
var _watched_asleep: bool = true
## R85: whether the watched fight's boss was dead at the last look.
var _watched_dead: bool = false
## How many it was as strong as for then (BossSim.fought_by; 1: asleep).
var _watched_people: int = 1
var _watched_pillars: Array[Vector2i] = []


## Playtest 12-11 in a session (dungeon1-4, dungeon1-12): the host drains its boss's events in net/ (_log_boss reads them offline only), so the
## fight this machine draws (`f`: the host's own, a client's mirror) says what _log_boss says from how it changes: back home whole after
## blows landed since it was last home (one note a retreat), the first pillar a miner cracks or breaks in a fight; and how much stronger it is
## for more than one, as it wakes and as another joins. A fight seen for the first time (entering its map: the mirror is new) only takes its state.
func _watch_boss(f: BossFight) -> void:
	if f == null or f.sim == null or hud == null:
		_watched_fight = null
		return
	var b: BossSim = f.sim
	var pillars: Array[Vector2i] = []
	for pl: BossFight.Pillar in f.pillars:
		pillars.append(Vector2i(pl.hits, 1 if pl.fallen or pl.falling >= 0 else 0))
	var asleep: bool = not b.awake()
	var dead: bool = b.state == BossSim.State.DEAD
	var people: int = 1 if asleep else b.fought_by()
	if f != _watched_fight:
		_watched_fight = f
		_watched_hurt = b.awake() and b.hp < b.hp_max
		_watched_asleep = asleep
		_watched_pillars = pillars
		_pillar_said = false
		_watched_dead = dead
		_watched_people = people
		return
	if _in_session():
		_say_watched_fall(f, _watched_dead)  # R85
	_watched_dead = dead
	if asleep != _watched_asleep:
		_pillar_said = false  # it woke, went home or died (_log_boss: woke, reset, killed): the next fight's first pillar is said again
	if people > _watched_people:
		hud.note(NamesKo.boss_grown(f.id, people, float(b.hp_max) / b.own_hp_for(1)))
	_watched_people = people
	if b.awake() and b.hp < b.hp_max:
		_watched_hurt = true
	if b.state == BossSim.State.SLEEP and not _watched_asleep and _watched_hurt:
		hud.note(NamesKo.boss_reset(f.id))
	if asleep:
		_watched_hurt = false
	if not dead and not _pillar_said and pillars.size() == _watched_pillars.size():
		for i: int in pillars.size():
			if pillars[i].x > _watched_pillars[i].x or pillars[i].y > _watched_pillars[i].y:
				_pillar_said = true
				hud.note(NamesKo.PILLAR_DEBRIS)
				break
	_watched_asleep = asleep
	_watched_pillars = pillars


## M12a: the boss's state as the bot reads it (NetBot.BOSS_STATES; "" = none).
static func boss_state_of(f: BossFight) -> String:
	if f == null or f.sim == null:
		return ""
	if not f.sim.alive():
		return "dead"
	if f.sim.state == BossSim.State.SLEEP:
		return "sleep"
	return "phase2" if f.sim.phase >= 2 else "awake"


## M12a: the HUD's boss bar: while the local player is on the dungeon map standing in the boss's room and it is awake (its HP ratio, its
## phase, whether it is exposed), else none. 2-3: the saint's in the second dungeon, dulled while its feet are on a pool (half damage).
## Playtest 12-11 (dungeon1-4): or within its sight (it chases out into the corridor, and walks home in view). (dungeon2-7): the first
## time in a fight the saint stands on a pool, two notes say what that does and what to do.
func _show_boss_bar() -> void:
	var f: BossFight = boss_fight()
	if f == null or f.sim == null or current_map != BossSim.map_of(f.id) or player == null \
			or not f.sim.awake() or not (f.room.holds(player.sim_position)
				or player.sim_position.distance_to(f.sim.pos) <= f.sim.own("sight_px")):
		hud.show_boss(-1.0, 0, false)
		if f == null or f.sim == null or not f.sim.awake():
			_ward_said = false  # the next fight says it again
		return
	var warded: bool = f.saint() and f.warded()
	if warded and not _ward_said:
		_ward_said = true
		hud.note(NamesKo.SAINT_WARDED_HOW)
		hud.note(NamesKo.saint_warded_note())
	hud.show_boss(float(f.sim.hp) / maxi(f.sim.hp_max, 1), f.sim.phase, f.sim.exposed(), f.id, warded)


## M12a: --test-boss: the local player in the dungeon next to the boss's room (outside its first doorway) or on the room's tile `at` from
## the boss's home; --test-pillar-hits. 2-3: --boss2 (or any of them started in the second dungeon): the saint's room, with --boss2 ready to
## fight it (_ready_for_saint).
func put_test_boss(options: CliOptions) -> void:
	if not options.test_boss and options.test_pillar_hits.is_empty():
		return
	if options.boss2 and not _in_session() and worlds.has(Config.MAP_DUNGEON2):
		_ready_for_saint(options)
	var f: BossFight = boss_fight()
	if f == null or f.sim == null:
		print("EVENSONG_BOSS test: no boss room")
		return
	for i: int in options.test_pillar_hits:
		f.set_pillar_hits(i, options.test_pillar_hits[i])
	if not options.test_boss:
		return
	f.wakes_within = INF
	var below: int = BossSim.map_of(f.id)
	if current_map != below:
		travel(below)
	var tile: Vector2i = f.room.home_tile
	if options.test_boss_at != null:
		var off: Vector2i = options.test_boss_at
		tile = f.room.home_tile + off
	elif not f.room.doors.is_empty():
		tile = outside_door(f.room, worlds[below].data)
	player.teleport(Arena.spawn_feet(tile))
	camera.follow()
	var dungeon: GameWorld = worlds[below]
	for i: int in allies.size():
		var a: Player = allies[i]  # --test-ally: the allies come along, at their offsets from the local player (screenshots)
		if not is_instance_valid(a):
			continue
		if a.get_parent() != dungeon.entities:
			a.get_parent().remove_child(a)
			dungeon.entities.add_child(a)
		a.set_world(dungeon.data, player.sim_position + Vector2(ALLY_OFFSETS[i % ALLY_OFFSETS.size()]))
	print("%s test at=%d,%d" % [_boss_tag(f), tile.x, tile.y])


## --test-room (offline): in the iron gear in an ambush room (Ambush; with ":1" or ":2" its others come, Config.AMBUSH_OTHERS), about to spring. The tomb with
## ":1" or ":2": as brought back so often (Config.TOMB_TURNS).
func put_test_room(options: CliOptions) -> void:
	if options.test_room.is_empty() or _in_session():
		return
	var map: int = {"ambush2": Config.MAP_DUNGEON2, "tomb": Config.MAP_DUNGEON2, "find": Config.MAP_DUNGEON2, "procession": Config.MAP_SURFACE}.get(options.test_room.get_slice(":", 0), Config.MAP_DUNGEON)
	if current_map != map:
		travel(map)
	if not ensure_combat(map):
		return
	var a: Arena = arenas[map]
	if options.test_room.get_slice(":", 0) == "tomb":
		if a.tomb != null:
			if options.test_room.contains(":") and world_progress() != null:
				world_progress().tales[Tomb.KEY] = options.test_room.get_slice(":", 1).to_int()
			ready_kit(player)
			player.teleport(Arena.spawn_feet(Vector2i(a.tomb.rect.position.x + 1, a.tomb.rect.end.y)))
			camera.follow()
		return
	if options.test_room.begins_with("find"):
		var found: DayFind.Spot = DayFind.for_test(a.data, options.test_room.get_slice(":", 1).to_int())
		if found != null:
			for e: EditLog.WorldEdit in DayFind.lay(a.data, found):
				current_world().apply_edit(e)
			ready_kit(player)
			player.teleport(Arena.spawn_feet(found.room.get_center()))
			camera.follow()
		return
	if options.test_room == "buried":
		ready_kit(player)
		player.teleport(BuriedRoom.stand_for_test(a.data))
		camera.follow()
		return
	if options.test_room == "mark":
		var p: WorldProgress = world_progress()
		var today: DayMark.Spot = DayMark.of(world_seed(), a.data.size, p.day) if p != null else null
		if today != null:
			ready_kit(player)
			a.elite_rest = 0
			player.teleport(a.mark.stand_for_test(a, today, p))
			camera.follow()
		return
	if options.test_room == "hauler":
		var stand: Vector2 = a.hauler.stand_for_test(a, world_progress())
		if stand != Vector2.ZERO:
			ready_kit(player)
			player.teleport(stand)
			camera.follow()
		return
	if options.test_room == "roof" and a.roof != null:
		ready_kit(player)
		player.teleport(a.roof.stand_for_test(a))
		camera.follow()
		return
	if map != Config.MAP_SURFACE and (a.chapel == null if options.test_room == "chapel" else a.ambush == null or a.ambush.places.is_empty()):
		push_warning("--test-room: this world's dungeon has no such room")
		return
	ready_kit(player)
	a.elite_rest = 0
	if options.test_room == "procession":
		var by: Vector2 = a.procession.march_for_test(a, world_seed())
		if by != Vector2.ZERO:
			player.teleport(by)
	elif options.test_room == "chapel":
		player.teleport(a.chapel.gather_for_test(a))
	elif options.test_room == "runner":
		player.teleport(a.runner.end_of_fight_for_test(a))
	else:
		a.ambush.always = options.test_room.get_slice(":", 1).to_int() if options.test_room.contains(":") else -1
		player.teleport(Arena.spawn_feet(a.ambush.places[0].middle))
	camera.follow()


## 2-3: --boss2: the altar at the tier that opens the second entrance, then down there with the class's tier-1 weapon in hand, the iron armour
## on and some healing potions and holy water.
func _ready_for_saint(options: CliOptions) -> void:
	if options.test_altar_tier < 0 and world_progress() != null:
		world_progress().altar_tier = maxi(world_progress().altar_tier, Config.ENTRANCE2_TIER)
		world.altar_tier_changed()
		_sync_surface_arena()
	if current_map != Config.MAP_DUNGEON2:
		travel(Config.MAP_DUNGEON2)
	ready_kit(player, options.boss2_gear)


## R79: --altar2 (offline): a tier-1 altar, the player at a relic bench near it with Config.ALTAR2_TEST_KIT, corruption at the tier-2 light's
## edge (core/altar2_start.gd).
func _start_altar2(options: CliOptions) -> void:
	if world_progress() == null or not world.data.altar_rect.has_area():
		return
	if options.test_altar_tier < 0:
		world_progress().altar_tier = maxi(world_progress().altar_tier, 1)
		world.altar_tier_changed()
	var at: Vector2i = Altar2Start.set_up(world)
	_sync_surface_arena()
	for id: StringName in Config.ALTAR2_TEST_KIT:
		player.inventory.add(id, Config.ALTAR2_TEST_KIT[id])
	if options.altar2_call:
		world_progress().defeat_boss()
		world_progress().defeat_boss2()
		for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2]:
			if ensure_combat(map) and arenas[map].boss != null:
				arenas[map].boss.sim.hp = 0
				arenas[map].boss.sim.state = BossSim.State.DEAD
		player.inventory.add(&"money", 100)
	if at.x >= 0:
		player.teleport(Arena.spawn_feet(at))
		camera.follow()
	print("EVENSONG_ALTAR test at=%d,%d tier=%d corrupted=%d" % [at.x, at.y, world_progress().altar_tier, Purify.corrupted_count(world.data)])


## 2-3: `p` in tier-1 gear (Config.BOSS2_TEST_KIT beside it), its weapon in hand and its armour on. R79: or in silver (`gear`: Config.READY_GEAR).
static func ready_kit(p: Player, gear: String = "iron") -> void:
	var inv: Inventory = p.inventory
	var suffix: String = Config.READY_GEAR[gear][0]
	var pieces: Array = Config.READY_GEAR[gear].slice(1)  # what is worn
	var weapon: StringName = StringName(String(Combat.class_weapon(p.class_id())) + suffix)
	var kit: Dictionary[StringName, int] = Config.BOSS2_TEST_KIT.duplicate()
	kit[weapon] = 1
	for piece: StringName in pieces:
		if inv.piece(Gear.part_of(piece)) == null:
			kit[piece] = 1
	for id: StringName in kit:
		inv.add(id, maxi(kit[id] - inv.count_of(id), 0))
	for i: int in inv.size():
		var st: ItemStack = inv.stack_at(i)
		if st != null and pieces.has(st.id) and inv.piece(Gear.part_of(st.id)) == null:
			Gear.equip(inv, i, true)
	for i: int in inv.size():
		var st: ItemStack = inv.stack_at(i)
		if st != null and st.id == weapon:
			if i >= Config.HOTBAR_SLOTS:
				inv.move(i, 0)
			inv.select(mini(i, Config.HOTBAR_SLOTS - 1) if i < Config.HOTBAR_SLOTS else 0)
			break


## M12a: the walkable tile just outside the boss room's first doorway (the room's door tile's open neighbour out of the room).
static func outside_door(room: BossRoom.Layout, d: WorldData) -> Vector2i:
	for door: Vector2i in room.doors:
		for step: Vector2i in DungeonGen.STEPS:
			var n: Vector2i = door + step
			if not room.walk.has_point(n) and d.in_bounds(n) and Movement.can_stand(d, Arena.spawn_feet(n)):
				return n
	return room.home_tile


## World `w` shares the one collection (made on the surface's data the first time: one per world).
func _share_collection(w: GameWorld) -> void:
	if world == null or world.data == null:
		return
	if world.data.collection == null:
		world.data.collection = Collection.new()
	world.data.collection.look_at(world.data)
	w.data.collection = world.data.collection


## What the players of the world hold counts (Collection.note_inventory), then the log hears what was registered and which benefit lit.
func note_collection() -> void:
	var col: Collection = world_collection()
	if col == null:
		return
	if player != null and is_instance_valid(player):
		col.note_inventory(player.inventory)
	for a: Player in allies:
		if is_instance_valid(a):
			col.note_inventory(a.inventory)
	if world_ticks % Config.COLLECTION_LOOK_TICKS == 0:
		col.settle(open_maps(world.data, _live_world))
	var fresh: Array[StringName] = col.take_fresh()
	for i: int in fresh.size():
		var unit: String = Collection.row_of(fresh[i])["unit"]
		print("EVENSONG_COLLECTION entry=%s unit=%s count=%d/%d" % [fresh[i], unit, col.count_with(fresh, i), col.there_are()])
		_note_entry(fresh[i], col.count_with(fresh, i))
	for which: StringName in col.take_lit():
		print("EVENSONG_COLLECTION benefit=%s at=%d" % [which, col.counted_for(which)])
	if not fresh.is_empty() or player != null and is_instance_valid(player) and player.skills.door < 0 or world_ticks % Config.COLLECTION_LOOK_TICKS == 0:
		_look_door()


## The maps one can go to now (null: that world is not here): the surface `surface`, the dungeon, the second one once it opens.
static func open_maps(surface: WorldData, world_at: Callable) -> Array[WorldData]:
	var out: Array[WorldData] = [surface]
	for id: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2] as Array[int]:
		if id == Config.MAP_DUNGEON or surface.entrance2_open():
			var w: GameWorld = world_at.call(id)
			out.append(w.data if w != null else null)
	return out


## The entries that came while he fought, and the count with the last of them: one line for all once it is over (Hud.note_while).
var _entries_kept: Array[StringName] = []
var _entries_at: int = 0


func _words_of_entries() -> String:
	return NamesKo.entries_new(_entries_kept, _entries_at, world_collection().there_are())


## 2-1a: entry `id` is new in the world's collection, its `at`th. loop 12-24: a session's too, on every machine (NetSession.collection_grew).
func _note_entry(id: StringName, at: int) -> void:
	if hud != null:
		var waits: bool = hud.keeps(_words_of_entries)
		if waits or hud.fighting:
			if not waits:
				_entries_kept.clear()
				hud.note_while(_words_of_entries, &"", Config.NOTE_MS)
			_entries_kept.append(id)
			_entries_at = at
		else:
			hud.note(NamesKo.entries_new([id], at, world_collection().there_are()))
		var page: String = Collection.row_of(id)["page"]
		var col: Collection = world_collection()
		var now: Dictionary[StringName, int] = {}  # what may have been lit by it: a class being tried lights nothing
		if Collection.number_of(id) < Collection.total():
			now = {&"all": at, &"world": at}
			if Config.CLASSES.has(page) and col != null:
				now[StringName(page)] = col.page_count(page)
		for which: StringName in now:
			if now[which] == Collection.needed_for(which) and not hud.notes_or_will(NamesKo.benefit_lit(which)):
				if waits or hud.fighting:
					hud.note_later(NamesKo.benefit_lit(which))  # after the entries that lit it
				else:
					hud.note(NamesKo.benefit_lit(which), Config.NOTE_GOAL_MS)


## Player `p` gets the snare's click on this machine's herd.
func _connect_capture(p: Player) -> void:
	p.capture_on = true
	p.herd_provider = _local_herd
	if not p.capture_refused.is_connected(_on_capture_refused):
		p.capture_refused.connect(_on_capture_refused)


## The herd of the local player's map (null: none there).
func _local_herd() -> Creatures:
	return arenas[current_map].herd if arenas.has(current_map) else null


## A click with the snare that was refused: nothing started or was spent; the creature it was aimed at shows the refused mark.
func _on_capture_refused(why: String, c: CreatureSim) -> void:
	print("EVENSONG_CAPTURE refused: %s" % why)
	say_refused(why, "capture")
	if c != null:
		c.show_refused()
		if _in_session() and net.client != null and net.client.combat != null:
			net.client.combat.mark_refused(c.id)  # M11c: `c` is the mirror's: it is made anew each frame


## Player `p`'s throw reaches its impact frame (Capture.land): the creature is taken, the catch shows, or nothing is spent.
func capture_impact(p: Player) -> void:
	var r: Capture.Landed = Capture.land(p, _local_herd(), p.action_capture)
	if not r.ok():
		print("EVENSONG_CAPTURE refused: %s" % r.why)
		say_refused(r.why, "capture")
		return
	arenas[current_map].add_burst(Arena.BurstKind.CAPTURE, r.at, float(Config.TILE), 0, p.get_instance_id())
	print("EVENSONG_CAPTURE caught kind=%s who=%s material=%d dropped=%d snares=%d" % [r.kind, p.class_id(), r.given, r.dropped,
		p.inventory.count_of(Capture.SNARE)])


func collection_open() -> bool:
	return hud != null and hud.collection.is_open()


## K: the collection panel (the player stands while it is open, like the other panels; nothing pauses); K, Tab or Esc close it. Refused
## while another panel is open, down or dead, and while praying (Main._praying_refuses). A world with no collection (a test's bare map)
## opens nothing. M11c: in a session it shows this machine's copy of the host's.
func toggle_collection() -> void:
	if collection_open():
		close_collection()
		return
	if player == null or not player.vitals.alive() or crafting_open() or chest_open() or shop_open():
		return
	var col: Collection = world_collection()
	if col == null:
		print("EVENSONG_COLLECTION none here")
		return
	if _praying_refuses("collection"):
		return
	hud.collection.open_for(col, player.class_id(), hud.altar_tier)
	if choice_plays():
		hud.choice.in_light = in_altar_light
		hud.choice.open_for(player)
		if not hud.choice.chosen.is_connected(choose_skill):
			hud.choice.chosen.connect(choose_skill)
	player.ui_locked = true
	print("EVENSONG_COLLECTION open %s" % col.describe())


func close_collection() -> void:
	hud.collection.close()
	hud.choice.close()
	if player != null and is_instance_valid(player):
		player.let_go()


func _collection_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"collection") or event.is_action_pressed(&"toggle_inventory") or event.is_action_pressed(&"ui_cancel"):
		close_collection()
	elif event.is_action_pressed(&"move_left"):
		hud.collection.move_selection(-1)  # 2-3: the entry its card tells of
	elif event.is_action_pressed(&"move_right"):
		hud.collection.move_selection(1)
	elif event.is_action_pressed(&"move_up"):
		hud.collection.move_selection(-CollectionPanel.COLUMNS)
	elif event.is_action_pressed(&"move_down"):
		hud.collection.move_selection(CollectionPanel.COLUMNS)
	elif event.is_action_pressed(&"skill_3") and hud.choice.visible:
		choose_skill(hud.choice.next())
		player.take_presses()  # else the key is refused too: the panel is open
	elif event.is_action_pressed(&"drink_heal") and not event is InputEventJoypadButton:
		player.ask_drink()


## Whether the player stands in the altar's light, where key 3's skill is changed.
func in_altar_light() -> bool:
	var here: Arena = arena_here()
	return here != null and player != null and here.in_light(player.sim_position)


## Choice skill `id` goes into the player's slot 3, or the panel says why not.
func choose_skill(id: StringName) -> void:
	if id.is_empty() or not hud.choice.visible:
		return
	var why: String = Skills.choose_refusal(player, id, in_altar_light())
	hud.choice.say(NamesKo.skill_refusal(why, player.class_id()) if not why.is_empty() else "")
	if why.is_empty() and _in_session():
		var col: Collection = world_collection()
		if col != null and col.chosen_at(Config.CLASSES.find(player.class_id())) != Skills.num_i(id, "number"):
			ask_choice(Skills.num_i(id, "number"))
	elif why.is_empty() and keep_choice(player, id):
		Sfx.ui(&"equip")
	print("EVENSONG_CHOICE %s%s" % [id, " refused: " + why if not why.is_empty() else ""])


## Whether key 3's choice skills are in this game: always (● R113, R124: his class's page of the world opens them, SkillState.door) but for a class that
## is only tried out. In a session both sides fill the slot (Skills.fill_choice), and a client that lost its host plays on with its copy of that world.
func choice_plays() -> bool:
	return _in_session() or choice_on or player != null and player.skills.door >= 0


## ● R113 (docs/design/spine.md 3): how many choice skills the page of the player's class has opened in this world, alone (Skills.choices_open). The
## first to open goes into his slot by itself, is kept as chosen, and is told of; one after it is told of as he next stands in the altar's light, where he
## can choose it (_tell_more; its row and the class's benefit have their notes first). A world whose page was that far before there was a door has nothing chosen
## yet (0) and is told once, when it is opened.
func _look_door() -> void:
	if _in_session() or choice_on or player == null or not Config.CLASSES.has(player.class_id()):
		return
	var col: Collection = world_collection()
	var was: int = player.skills.door
	var now: int = Skills.choices_open(player.class_id(), col)
	if now == was:
		return
	player.skills.door = now
	var can: Array[StringName] = Skills.choices(player.class_id())
	var cell: int = Config.CLASSES.find(player.class_id())
	var first: bool = now > 0 and col.chosen_at(cell) == 0
	if first:
		col.choose(cell, Skills.num_i(can[0], "number"))
	_fill_choice(player)
	_tell_choices(0 if first else was if was >= 0 else now, now)  # opened again as it was: nothing new to tell


## His page has opened his class's choice skills from number `from` up to `to` (0: the first; a session: NetSession.choices_opened).
func _tell_choices(from: int, to: int) -> void:
	var can: Array[StringName] = Skills.choices(player.class_id())
	for i: int in range(from, to):
		print("EVENSONG_CHOICE open %s rows=%d" % [can[i], world_collection().page_count(player.class_id())])
		if i > 0:
			_door_more = can[i]
		elif hud != null:
			hud.note(NamesKo.choice_opened(can[i]), Config.NOTE_GOAL_MS)


## And one he has to choose, once he stands where he can.
func _tell_more() -> void:
	if _door_more.is_empty() or hud == null or _ticks_run % Config.COLLECTION_LOOK_TICKS != 0:
		return
	var here: Arena = arena_here()
	if here != null and here.in_light(player.sim_position):
		hud.note_later(NamesKo.choice_more(_door_more))
		_door_more = &""


## The fight on the map shown here, whoever runs it: Main alone, the host, a client's mirror (null: none here).
func arena_here() -> Arena:
	if not _in_session():
		return arenas.get(current_map, null)
	if net.role == NetSession.Role.HOST:
		return net.host.arenas.get(current_map, null) if net.host != null else null
	var c: NetCombat = net.client.combat if net.client != null else null
	return c.arena if c != null and c.map == current_map else null


## The host has put choice skill `_id` on this player's key 3.
func _on_choice_filled(_id: StringName) -> void:
	if hud != null and hud.choice.visible:
		Sfx.ui(&"equip")


## format-29: choice skill `id` of player `p`'s class (&"": none) is what that class has chosen in this world: the world's collection keeps it
## (Collection.choose: a cell a class, saved with the world at its next save) and his slot 3 is read back from there (_fill_choice). Returns
## whether the cell or the slot changed. Only where the choice skills play (choice_plays) and `id` is open: elsewhere false, and nothing changes.
func keep_choice(p: Player, id: StringName) -> bool:
	if _in_session() or not choice_on and p.skills.door <= 0 or not (id.is_empty() or Skills.choices(p.class_id()).has(id) and not Skills.shut(p, id)):
		return false
	var was: StringName = p.skills.choice
	var col: Collection = world_collection()
	var cell: int = Config.CLASSES.find(p.class_id())
	var kept: bool = col != null and col.choose(cell, Skills.num_i(id, "number"))
	p.skills.choice = id if col == null or cell < 0 else &""  # a map with no collection has nowhere to keep it, nor has the thief a cell
	_fill_choice(p)
	return kept or p.skills.choice != was


## format-29: the choice skill player `p`'s class has chosen in this world (the collection's cell; &"": none), whether or not it plays here.
func kept_choice(p: Player) -> StringName:
	var col: Collection = world_collection()
	return Skills.choice_numbered(p.class_id(), col.chosen_at(Config.CLASSES.find(p.class_id()))) if col != null else &""


## Player `p`'s slot 3, alone, where a choice skill is open to him: the skill his class has chosen in this world (kept_choice), or with none chosen, or one
## that is not open yet (chosen with --test-choice), the first of his class, in his slot only. Elsewhere his slot is left as it is (nothing open:
## empty, and the world's cell as the file had it; a session: Skills.fill_choice).
func _fill_choice(p: Player) -> void:
	if _in_session() or not choice_on and p.skills.door <= 0:
		return
	var kept: StringName = kept_choice(p)
	if Skills.shut(p, kept):
		p.skills.choice = &""
		kept = &""
	if not kept.is_empty() or not Skills.choices(p.class_id()).has(p.skills.choice):
		p.skills.choice = Skills.choice_of(p.class_id(), Skills.num_i(kept, "number"))


func _log_edit(e: EditLog.WorldEdit) -> void:
	if e.kind == EditLog.Kind.CELL and e.layer == WorldData.Layer.PLACEABLE and e.value == WorldData.PLACEABLE_SHRINE_BROKEN:
		print("EVENSONG_COMBAT shrine broken at=%d,%d" % [e.cell.x, e.cell.y])
		if spread != null:
			_note_broken(e.value, e.cell)
	if e.kind == EditLog.Kind.CELL and e.layer == WorldData.Layer.PLACEABLE and e.value == WorldData.PLACEABLE_ASH_SHRINE_BROKEN:
		print("EVENSONG_SPREAD shrine broken at=%d,%d" % [e.cell.x, e.cell.y])  # 2-3
		_note_broken(e.value, e.cell)


## 2-3: the HUD says whose spread a broken shrine's tile stops (offline _log_edit; 2-4a a session's: NetSession.shrine_broken): an ash zone's
## small one, or the dungeon's, the entrance's (one note for its six tile edits).
func _note_broken(placeable: int, cell: Vector2i) -> void:
	if hud == null:
		return
	if placeable == WorldData.PLACEABLE_ASH_SHRINE_BROKEN:
		hud.unsay(NamesKo.SHRINE_CRIES)
		hud.note("이단 사당이 무너졌습니다: 이 구역의 오염이 멈춥니다")
		if _in_session() and player != null and player.data == world.data and _firsts.shrine_fell(cell, player.sim_position, world.data):
			_done_first(FirstDeed.SHRINES)
		if player != null and player.class_id() == Purify.PALADIN:
			hud.note(NamesKo.SEAL_HERE)
	elif not _spread_entrance_noted:
		_spread_entrance_noted = true
		hud.unsay(NamesKo.ALTAR_CRIES)
		hud.note("이단의 제단이 무너졌습니다: 입구의 오염이 멈추고 이단이 뜸해집니다")


func _on_hurt(amount: int, downed: bool, p: Player) -> void:
	if CliOptions.lines():  # perf [17]
		print("EVENSONG_COMBAT hurt who=%s amount=%d hp=%d%s" % [p.name, amount, p.vitals.hp, " DOWN" if downed else ""])
	if downed and p == player and hud != null:
		hud.down_alone = nobody_to_raise(p)  # playtest2 dungeon2-2: the first frame down already (_guide_tick's look comes a tick later)
	# M5b: a carrier that went down sets the altar down nearby. M5-fix: not here in the middle of the arena's step (its
	# heretics half moved) but once the tick's combat is over (check_carriers), in the host's order.
	if prayer_on and prayer != null:
		prayer.on_hurt(p)  # M10a: a participant hit leaves (the cleric: it stops), a meditation breaks, the combat clock
		_log_prayer_events()


## M4a: player `p` died (down time over, or gave up): part of its materials and consumables fall in a
## bag on its tile (● gameplay-design §2.6, WorldItems.death_drop).
func _on_died(p: Player) -> void:
	var w: GameWorld = _world_of(p)
	if w == null:
		return
	deaths += 1
	if p == player and _called_fight_at(p.sim_position):
		_tried_on = _vow_day()
	var o: WorldItems.Outcome = WorldItems.death_drop(w.data, p.sim_position, p.inventory, Config.DEATH_DROP_RULE,
		hash([world_seed(), deaths]))
	for e: EditLog.WorldEdit in o.edits:
		w.apply_edit(e)
	print("EVENSONG_DEATH died who=%s map=%s bag=%s items=%d" % [p.name, Config.MAP_NAMES[w.map_id],
		"none (%s)" % o.why if not o.ok() else "%d,%d" % [o.edits[0].cell.x, o.edits[0].cell.y], o.count])
	if p == player:
		# playtest night-6: the dead screen and the respawn say where the bag is (nothing when none fell).
		_bag_map = w.map_id if o.ok() else -1
		_bag_cell = o.edits[0].cell if o.ok() else Vector2i.ZERO
		if hud != null:
			hud.dead_bag = o.ok()
	if p.gear_on:
		var worn: int = Gear.wear_on_death(p.inventory, p.down_gear)  # M7a: ● §2.6 the gear stays and wears
		if worn > 0:
			print("EVENSONG_GEAR death wear who=%s items=%d" % [p.name, worn])


## M4a: player `p`'s respawn time is up: back at its altar spawn slot on the surface (● §2.6 "부활 지점:
## 제단"), facing Config.SPAWN_FACING, full (Config.RESPAWN_HP).
func _on_respawn_due(p: Player) -> void:
	var slot: int = 0 if p == player else 1 + allies.find(p)
	if not world.data.altar_rect.has_area():
		# M5b (PROVISIONAL README "M5b 들고 있는 동안"): the altar is carried, so there is no altar to respawn at; the dead
		# wait (the respawn is due again every frame, PlayerSim.step) until it is down again.
		if not _respawn_waiting.has(p.get_instance_id()):
			_respawn_waiting[p.get_instance_id()] = true
			print("EVENSONG_DEATH respawn waits who=%s: no altar (carried)" % p.name)
		return
	_respawn_waiting.erase(p.get_instance_id())
	if p == player and current_map != Config.MAP_SURFACE:
		_show_map(Config.MAP_SURFACE)
	if p.get_parent() != world.entities:
		p.get_parent().remove_child(p)
		world.entities.add_child(p)
	p.respawn_at(world.data, world.spawn_point(slot))  # M4b: the rule the host and a prediction share
	if p == player:
		_follow(p)
		marker.refresh()
		if hud != null:
			hud.dead_bag = false
			if _bag_map >= 0:
				hud.note(bag_words(p.sim_position, _bag_map, _bag_cell))  # playtest night-6
		_mind_bag()
		_keep_bag()
	print("EVENSONG_DEATH respawn who=%s feet=%d,%d" % [p.name, roundi(p.sim_position.x), roundi(p.sim_position.y)])


func _world_of(p: Player) -> GameWorld:
	for id: int in worlds:
		if worlds[id].data == p.data:
			return worlds[id]
	return null


# --- playtest: guide (2026-12-11 first-hour playtest; view only: words on the HUD, no rule) --------------------------------------

## The map (-1 = none) and the tile of the local player's last bag until its respawn says where it is (offline: _on_died; a session's deaths
## are the host's, which tells it: _on_death_bag).
var _bag_map: int = -1
var _bag_cell: Vector2i = Vector2i.ZERO
## playtest2 menus-1b: the loaded character's bag (_bag_map / _bag_cell) is still to be named (_note_loaded_bag).
var _bag_note_due: bool = false
## That bag once it is named (_keep_bag): as long as it lies there the character's file keeps it, so each time the world opens it is named again.
var _named_bag_map: int = -1
var _named_bag_cell: Vector2i = Vector2i.ZERO
## The next step is over for this game: a workbench was made and put down, or one stands where the local player stands (playtest2
## dungeon1-2: past it, the world's altar at tier 1).
var _next_done: bool = false
## playtest2 dungeon1-2: the station kinds the local player has stood at (Main.next_step's `met`).
var _next_met: Array[StringName] = []
var _relic_told: Dictionary[StringName, bool] = {}
## By dungeon, the way to it as last told and from where (_way_down_to).
var _ways_told: Dictionary[int, Vector2i] = {}
var _ways_from: Dictionary[int, Vector2i] = {}
## The stations' rows that are new to the local player (_note_new_recipes).
var fresh_rows: FreshRows = FreshRows.new()
var _zone_noted: bool = false
var _dark_noted: Dictionary[int, bool] = {}
## The first evening's two lines were said in this run (_note_daylight).
var _first_dusk_said: bool = false
## The other players on the local player's map at the last look: instance id -> Vitals.Life.
var _lives_seen: Dictionary[int, int] = {}


## Once a tick, offline and in a session (as this machine has the players): the next step and a new hand recipe, whether anyone could come
## to the downed local player, the rare zone's first entry, another player going down on this map.
## R84 (사람이 정함): the other players' names over their heads, those on this player's map within Config.HEAD_NAME_RANGE_PX only.
func _update_head_names() -> void:
	if not _in_session() or net == null:
		return
	for slot: int in net.slots():
		var m: NetMember = net.members[slot]
		if m == net.local or m.player == null or not is_instance_valid(m.player):
			continue
		var near: bool = m.map_id == net.local.map_id and m.player.vitals.life != Vitals.Life.DEAD and m.player.sim_position.distance_to(player.sim_position) <= Config.HEAD_NAME_RANGE_PX
		var name_text: String = net.names.get(slot, "")
		m.player.show_head_name(name_text, near)


## Dusk: whether a procession sets out tonight, and from where (Procession; in a session SessionHost._step_day).
func _call_procession() -> void:
	var a: Arena = arenas.get(Config.MAP_SURFACE, null) if not _in_session() else null
	if a == null or a.procession == null:
		return
	var from: Vector2 = a.procession.call_up(a.spread, world_seed(), sky_day())
	if from != Vector2.ZERO:
		_on_told(NetProtocol.Note.PROCESSION_COMES, Walls.NO_CELL, Procession.compass(from), Config.MAP_SURFACE)


## Dusk: whether somebody comes tonight to put out the lamps of the pilgrims' road (Snuffer; in a session SessionHost._step_day). Nothing is said: the first dark lamp is
## (_note_road). A world opened after dusk calls nobody.
func _call_snuffer() -> void:
	var a: Arena = arenas.get(Config.MAP_SURFACE, null) if not _in_session() else null
	if a != null and a.snuffer != null:
		a.snuffer.call_up(world_seed(), sky_day())


## The first time a roaming pack is within hearing (Roamers.growls), once a game.
var _pack_noted: bool = false


func _note_pack() -> void:
	var a: Arena = arena_here() if not _pack_noted and current_map == Config.MAP_DUNGEON2 else null
	if a == null or not a.heretics.any(func(h: HereticSim) -> bool:
			return Roamers.growls(h) and h.pos.distance_to(player.sim_position) * Config.ROAM_CARRY < Sfx.REACH_PX):
		return
	_pack_noted = true
	hud.note(NamesKo.PACK_ROAMS, Config.NOTE_GOAL_MS)


## What a procession came to: said on any map.
func _note_procession() -> void:
	var a: Arena = arenas.get(Config.MAP_SURFACE, null) if not _in_session() else null
	if a == null or a.procession == null:
		return
	for e: StringName in a.procession.take_events():
		_on_told(Procession.NOTES[e], a.procession.told_at(e), Procession.compass(a.procession.place - a.data.altar_center_px()), Config.MAP_SURFACE)


## What there is to say of where the local player is (NetProtocol.Note; the tile and the number are the words' own): his arena's word offline
## (Arena.told), the host's in a session (NetSession.told).
func _on_told(note: int, cell: Vector2i, n: int, map: int) -> void:
	if note == NetProtocol.Note.DAY_MARK_FELL:
		_know_mark_world()
		_day_mark_gone = n
		if cell == Walls.NO_CELL or visit == null or not visit.told_crystal(world_progress()):
			return
	if note == NetProtocol.Note.DEER_PASS:
		_deer_at = WayMap.middle_of(cell)  # said when the rest has been read: _look_for_deer
		return
	if note == NetProtocol.Note.LAMPS_NIGHT:
		if visit != null and NamesKo.NIGHT_ENDED.has(n):
			visit.night_end = n as LampNight.End
			visit.night_told_on = sky_day() + int(day_clock.ticks >= Config.DAY_TICKS)  # a guest's own clock may have a moment of that night left
			visit.night_his = lamp_night.his
			visit.night_felled = net.local != null and (cell.x >> net.local.slot & 1) == 1
		lamp_night.his = false
		return
	if hud == null or player == null:
		return
	if _in_session():
		var id: StringName = _firsts.hear(note, cell, map, player.sim_position, arena_here(), _ticks_run)
		if not id.is_empty():
			_done_first(id)
		_day_fights.hear(note, cell, map, player.sim_position, arena_here(), _ticks_run)
	var near: bool = cell != Walls.NO_CELL and player.sim_position.distance_to(WayMap.middle_of(cell)) <= Config.RUNNER_HEARD_PX
	if note == NetProtocol.Note.RUNNER_RUNS:
		_runner_ours = near
	elif note == NetProtocol.Note.CHAPEL_SEEN:
		_prayer_ours = near
	if note in [NetProtocol.Note.RUNNER_RUNS, NetProtocol.Note.RUNNER_CAUGHT, NetProtocol.Note.RUNNER_CAME] and not _runner_ours \
			or note in [NetProtocol.Note.CHAPEL_SEEN, NetProtocol.Note.CHAPEL_BROKEN, NetProtocol.Note.CHAPEL_DONE] and not (_prayer_ours or near) \
			or note in [NetProtocol.Note.PACK_HOWLS, NetProtocol.Note.SHRINE_CRIES] and not near:
		return
	var friend: String = ""
	var by: int = Tomb.warned_by(n) if note == NetProtocol.Note.TOMB_WARNED else n
	if _in_session() and net.members.has(by) and net.members[by] != net.local:
		var who: String = net.names.get(by, "")
		friend = NamesKo.friend_name(who, net.members[by].class_id)
	match note:
		NetProtocol.Note.TOMB_WARNED:
			_tomb_sure = Config.TOMB_SURE_TICKS
			_tomb_told = Tomb.warned_of(n)
		NetProtocol.Note.TOMB_OPENED:
			_tomb_sure = 0
		NetProtocol.Note.MEAL_REFUSED:
			if net.local != null and net.local.slot == n:
				say_refused_text(NamesKo.TOLD[note] if cell.x >= Meal.WHYS.size() else NamesKo.refusal(Meal.WHYS[cell.x], "drink"))
			return
		NetProtocol.Note.CAME_TO_NOTHING:
			if net.local != null and net.local.slot == n:
				_say_came_to_nothing(SessionHost.LATE_WHYS[cell.x] if cell.x < SessionHost.LATE_WHYS.size() else "", cell.y - 1)
			return
		NetProtocol.Note.CALL_REFUSED:
			if net.local != null and net.local.slot == n and not net.is_host() and cell.x < Crafting.CALL_WHYS.size():  # the host foresaw his (_on_request_made)
				say_refused(Crafting.CALL_WHYS[cell.x], "recipe")
				_call_asked = null
			return
		NetProtocol.Note.CALL_WON:
			_fell_said_ms[maxi(WorldProgress.boss_on(map), 0)] = Time.get_ticks_msec()  # and not once more as one watched falling
	if note == NetProtocol.Note.CALL_STANDS and not friend.is_empty():
		hud.note(NamesKo.CALL_EACH_HERE if _vow_again() else NamesKo.CALL_EACH, Config.NOTE_GOAL_MS)  # first: the newest line stands on top
	if note == NetProtocol.Note.PACK_DEN:  # the way and how far, from him
		var off: Vector2 = WayMap.middle_of(cell) - player.sim_position
		n = Procession.compass(off) + NamesKo.COMPASS.size() * roundi(off.length() / Config.TILE)
	if NamesKo.TOLD_ENDS.has(note):
		var over: String = _told_as.get(NamesKo.TOLD_ENDS[note], "")
		hud.unsay(over)
	var words: String = NamesKo.told(note, n, map, friend)
	if note == NetProtocol.Note.AMBUSH_MORE:
		ambush_ring.hear(n, cell, map, _ticks_run)
		if words.is_empty():
			_told_as.erase(note)
			return
	if note == NetProtocol.Note.HAULER_RUNS:
		if not near:  # a friend found him: which way that is
			words = NamesKo.HAULER_FAR.format({"at": bag_place(player.sim_position, map, map, cell)})
	_told_as[note] = words
	if NamesKo.TOLD_WARNS.has(note):
		hud.warn(words, Config.NOTE_GOAL_MS)
	else:
		hud.note(words, Config.NOTE_GOAL_MS)
	if _in_session() and note in [NetProtocol.Note.CALL_STANDS, NetProtocol.Note.CALL_PAID] and net.local != null and net.local.slot == n:
		_call_paid(map)
	elif _in_session() and note == NetProtocol.Note.CALL_WON:
		_vow_unfought(map)
	elif net.role == NetSession.Role.CLIENT and note == NetProtocol.Note.TOMB_WON:
		_tomb_unfought()
	if note in [NetProtocol.Note.AMBUSHED, NetProtocol.Note.TOMB_WARNED]:
		Sfx.play(&"knife_ready", player.sim_position)
	elif note == NetProtocol.Note.TOMB_OPENED and map == current_map:
		Sfx.play(&"tomb_open", (Vector2(cell) + Vector2(Config.TOMB_FOOTPRINT) / 2.0) * Config.TILE)
	elif note == NetProtocol.Note.CALL_STANDS:
		Sfx.ui(&"boss_called")  # to everybody, wherever he is
	elif note in [NetProtocol.Note.CHAPEL_DONE, NetProtocol.Note.PROCESSION_DONE] and map == current_map:
		Sfx.play(&"dark_prayer", WayMap.middle_of(cell))
	elif note == NetProtocol.Note.PACK_HOWLS and map == current_map:
		Sfx.carried(&"hound_growl", WayMap.middle_of(cell), SfxEars.HOWL_HIGHER, Config.ROAM_CARRY)
	elif note == NetProtocol.Note.SHRINE_CRIES and map == current_map:
		Sfx.play(&"runner_call", WayMap.middle_of(cell))
	elif note == NetProtocol.Note.RUNNER_RUNS and map == current_map:
		Sfx.play(&"runner_call", player.sim_position + (WayMap.middle_of(cell) - player.sim_position).limit_length(RUNNER_CALL_PX))


## PROVISIONAL: a horn carries: whoever is told of the runner hears it from his side, but no farther off than this (px).
const RUNNER_CALL_PX: float = 6.0 * Config.TILE


## Ticks this machine has run (for what is shown by the time since it was heard).
func ticks_run() -> int:
	return _ticks_run


## Ticks left in which one more F opens the tomb, as this machine was told (Tomb.sure): the prompt's words.
var _tomb_sure: int = 0
## The ring of the ambush won last, as it was told here.
var ambush_ring: AmbushRing = AmbushRing.new()
## Whether the heretic who ran for help last (Runner: one at a time) ran from a fight near the local player: how it ends is told him too, wherever he
## has got to after him.
var _runner_ours: bool = false
## The same of the chapel's prayer; who came near only later is told the rest too.
var _prayer_ours: bool = false
## By NetProtocol.Note, how it was last said here: what ends it (NamesKo.TOLD_ENDS) takes those words down.
var _told_as: Dictionary[int, String] = {}


## The nearest elite's name over its head (docs/design/foes.md, 발굴 1; where the arena has the tricks): one at a time, or side by side they lie over each
## other. The one shown keeps it until another is NAME_KEPT_PX nearer. PROVISIONAL.
const NAME_KEPT_PX: float = 16.0
var _named_elite: int = -1


func _update_trick_names() -> void:
	var a: Arena = arena_here()
	var v: CombatView = combat_view_here()
	if a == null or v == null or not is_instance_valid(v):
		return
	var praying: HereticSim = HereticKindsView.at_prayer(a)
	if praying != null and praying.pos.distance_to(player.sim_position) > Config.RUNNER_HEARD_PX:
		praying = null
	var best: int = -1
	var least: float = INF
	for h: HereticSim in a.heretics:
		if not a.tricks_on or praying != null:
			break  # a priest at prayer alone is named: his flock stands close about him
		if not h.elite or not h.alive() or (h.torch if net.role == NetSession.Role.CLIENT else h.devout) and not Snuffer.is_he(a, h):  # a procession's priest prays, he has no trick to tell (a guest is told of his torch only)
			continue
		var off: float = h.pos.distance_to(player.sim_position)
		if off > maxf(Config.HEAD_NAME_RANGE_PX, h.first_strike_px() + Config.TILE):
			continue
		if h.id == _named_elite:
			off -= NAME_KEPT_PX
		if off < least:
			least = off
			best = h.id
	_named_elite = best
	for h: HereticSim in a.heretics:
		var node: Heretic = v.heretics.get(h.id, null)
		if h == praying and node != null:
			var tells: bool = a.tricks_on and h.elite and not (h.torch if net.role == NetSession.Role.CLIENT else h.devout)
			node.show_trick(NamesKo.SNUFFER if Snuffer.is_he(a, h) else NamesKo.at_prayer(NamesKo.trick(h) if tells else ""), true, Hud.WARN_INK)
		elif node != null and (h.elite or node.trick_name != null):
			node.show_trick(NamesKo.SNUFFER if Snuffer.is_he(a, h) else NamesKo.trick(h), h.id == best)


## PROVISIONAL (by eye): a heretics' shrine that stands so near (tiles) has its name over it, so high over its near edge (px), looked for every so many ticks.
const SHRINE_NAME_TILES: int = 7
const SHRINE_HIGH: Dictionary[int, float] = {WorldData.PLACEABLE_SHRINE: 62.0, WorldData.PLACEABLE_ASH_SHRINE: 24.0}
const SHRINE_TOP: Dictionary[int, float] = {WorldData.PLACEABLE_SHRINE: 54.0, WorldData.PLACEABLE_ASH_SHRINE: 20.0}  # of the solid itself, px over its ground
const SHRINE_LOOK_TICKS: int = 10


## Whoever may break one is told which thing it is before the mouse is on it (_aimed_prompt says the rest).
func _name_shrine() -> void:
	if _ticks_run % SHRINE_LOOK_TICKS != 0:
		return
	var at: Rect2i = shrine_near(player.data, Vector2i((player.sim_position / Config.TILE).floor()), SHRINE_NAME_TILES) \
		if _spread_runs() and player.vitals.alive() else Rect2i()
	var words: String = ""
	var high: float = 0.0
	var top: float = 0.0
	if at.has_area():
		var kind: int = player.data.get_value(WorldData.Layer.PLACEABLE, at.position)
		words = NamesKo.SHRINE_NAMES[kind]
		high = SHRINE_HIGH[kind]
		top = SHRINE_TOP[kind]
	hud.shrine_name.show_over(words, at, high, top)


## The cells of the heretics' shrine that stands nearest to `c` in `d`, its middle within `reach` tiles (none: no area).
static func shrine_near(d: WorldData, c: Vector2i, reach: int) -> Rect2i:
	var best: Rect2i = Rect2i()
	var least: float = float(reach)
	for kind: int in SHRINE_HIGH:
		for all: Rect2i in d.footprints(kind):
			var far: float = (Vector2(all.position) + Vector2(all.size) / 2.0).distance_to(Vector2(c) + Vector2(0.5, 0.5))
			if far <= least:
				least = far
				best = all
	return best


func _guide_tick() -> void:
	if hud == null or player.data == null:
		return
	var arena: Arena = arena_here()
	hud.calm(arena != null and Breath.in_fight(arena, player))
	hud.watch_dry(current_map != Config.MAP_SURFACE or day_clock.night())
	_tomb_sure = maxi(_tomb_sure - 1, 0)
	var tomb_was: int = _tomb_was
	_watch_tomb()
	if _find_watch.lit(player.data, world_progress(), player.sim_position):
		hud.note(NamesKo.FIND_LIT, Config.NOTE_GOAL_MS)
	_watch_tomb_vow(tomb_was)
	_watch_day_vow()
	_watch_afresh()
	_watch_firsts()
	_note_procession()
	_note_pack()
	if _ticks_run % DAY_MARK_LOOK_TICKS == 0:
		_mark_the_day()
		if _in_session():
			net.tell_deeds(vow)
	_note_loaded_bag()
	_tell_what_waits()
	_step_first_field()
	_note_breath()
	_note_gulp()
	_note_belly()
	_watch_leader()
	hud.altar_tier = world_progress().altar_tier if world_progress() != null else 0
	hud.altar_top = WorldProgress.top_of(_altar_ground())
	_update_next_step()
	HereticKindsView.watch_feet = player.sim_position if player.vitals.alive() else Vector2.INF  # R84: the fire under the feet
	if player.vitals.life == Vitals.Life.DOWN:
		hud.down_alone = nobody_to_raise(player)
	hud.raising = _light_over(player) if player.vitals.life == Vitals.Life.DOWN else 0.0
	_check_rare_zone()
	_note_mixed()
	_note_pair()
	_note_friends_down()
	_note_shots()
	_name_shrine()


## Whether the local player's bag still lies where it fell, as far as this machine knows (another may have taken it up).
func _bag_lies(map: int = _bag_map, cell: Vector2i = _bag_cell) -> bool:
	var w: GameWorld = worlds.get(map, null)
	return w == null or (w.data != null and w.data.in_bounds(cell)
		and w.data.get_value(WorldData.Layer.PLACEABLE, cell) == WorldData.PLACEABLE_BAG)


## The local player's bag, if he has one, has been named.
func _keep_bag() -> void:
	if _bag_map >= 0:
		_named_bag_map = _bag_map
		_named_bag_cell = _bag_cell
	_bag_map = -1


## The loaded character's bag, if it fell in this world: to be named (_note_loaded_bag). Alone and as a host.
func _take_loaded_bag() -> void:
	if character != null and loaded != null and not world_name.is_empty() and character.bag_world == world_name and character.bag_map >= 0:
		_bag_map = character.bag_map  # playtest2 menus-1b: named once at the first guide tick (_note_loaded_bag)
		_bag_cell = character.bag_cell
		_bag_note_due = true


## playtest2 menus-1b: the loaded character's bag said once, as a respawn says it, when it still lies there (another may have taken it up).
func _note_loaded_bag() -> void:
	if not _bag_note_due:
		return
	_bag_note_due = false
	if _bag_lies() and player.vitals.alive():
		hud.note(bag_words(player.sim_position, _bag_map, _bag_cell))
		_fell_map = _bag_map
		_fell_cell = _bag_cell
		_fell_looked = -ERRAND_LOOK_TICKS
		_fell_ores = FELL_ORES.duplicate()  # what is in it is seen when it is asked (_fell_with): a loaded world is this machine's own
	_keep_bag()


## How far a rose window's light over the fallen player `p` of this machine's map has come (ChoiceCasts.raising).
func _light_over(p: Player) -> float:
	var a: Arena = arena_here()
	return a.casts.raising(p, players_on(p.data.map_id)) if a != null and p.data.map_id == current_map else 0.0


## playtest night-7: whether no other player on `p`'s map is up (none there, or all of them down or dead): nobody could come to raise it (nor
## does a light that a cleric put over it before she fell).
func nobody_to_raise(p: Player) -> bool:
	if _light_over(p) > 0.0:
		return false
	for o: Player in players_on(p.data.map_id):
		if o != p and o.vitals.alive():
			return false
	return true


## playtest start-1: the next step's line at the top middle (on the surface only: its steps are the surface's), until it is over for good.
## playtest2 dungeon1-2: it goes on past the workbench to the tier-1 raise (over there for good), and shows in the first dungeon too from the
## leader's step on.
func _update_next_step() -> void:
	var inv: Inventory = player.inventory
	_note_new_recipes(inv)
	if player.vitals.alive() and _bag_map < 0:
		for ore: StringName in FELL_ORES:
			_ores_held[ore] = inv.count_of(ore)
	var step: PackedStringArray = PackedStringArray()
	var errand: Errand = null
	var beyond: bool = false  # the line is the third way down's (docs/design/life-third.md 1): it asks for nothing of its own, so under it goes what else would stand alone
	var map: int = player.data.map_id
	if not _next_done and [Config.MAP_SURFACE, Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3].has(map):
		var at: Crafting.StationAt = Crafting.station_near(player.data, player.sim_position)
		if at != null and not _next_met.has(at.kind):
			_next_met.append(at.kind)  # a station stood at counts as made (a session: another's)
		var progress: WorldProgress = WorldProgress.of(player.data)
		errand = _errand()
		var gone: Array[StringName] = _stations_gone()
		if progress != null and progress.altar_tier >= NEXT_STEP_LAST_TIER:
			errand.silver = &"" if _held_to_iron() else silver_wanted(inv, player.class_id())
			if not _in_session():
				errand.silver_in = _station_chests
			var third: bool = progress.altar_tier >= NEXT_STEP_END_TIER
			var relic: StringName = Config.DEMON_RELIC if third else Config.SAINT_RELIC
			_next_done = progress.altar_tier >= WorldProgress.top_of(world.data)
			if not _next_done:
				var lies: bool = _relic_lies(inv, progress, relic)
				var stored: bool = _relic_stored(inv, progress, relic)
				beyond = third and not lies and tier3_stage(inv, progress, map, stored) in [Tier3.ENTER, Tier3.DEMON]
				var on: Callable = tier3_step if third else tier2_step  # QA 12-15 (사람이 정함): past the first hour, on to the tier-2 raise, and to the third
				step = on.call(inv, progress, map, _way_down_to(Config.MAP_DUNGEON3 if third else Config.MAP_DUNGEON2), lies, stored, _not_standing(gone),
					player.class_id() == Mining.MINER_CLASS, Village.present(player.data) and not Village.has_open_ground(Village.kind_of(player.data)),
					_station_chests, Village.has_green(Village.kind_of(player.data)), _digger_about(), errand)
		else:
			var lies: bool = _relic_lies(inv, progress, Config.BOSS_RELIC)
			var stored: bool = _relic_stored(inv, progress, Config.BOSS_RELIC)
			if has_silver_gear(inv) or inv.count_of(Config.BOSS_RELIC) > 0 or stored:
				for kind: StringName in _standing:
					if not _next_met.has(kind):
						_next_met.append(kind)  # past the steps that lead to them, he is not told to make what stands here
			var met: Array[StringName] = _next_met
			if _relic_stands and not met.has(Crafting.RELIC):  # another's (or another character's) does as well as his own, while it stands
				met = _next_met.duplicate()
				met.append(Crafting.RELIC)
			step = next_step(inv, Village.present(player.data), progress, met, player.class_id() == Mining.MINER_CLASS, lies,
				Village.has_open_ground(Village.kind_of(player.data)), stored, gone, _station_chests, Village.has_green(Village.kind_of(player.data)), _digger_about(),
				&"" if _leader_met else weapon_wanted(inv, player.class_id()),
				map == Config.MAP_DUNGEON and _ticks_run <= _leader_until, errand)
			_next_done = step.is_empty() and progress == null
			if map != Config.MAP_SURFACE and not _bench_passed(inv, met, gone, stored) and not lies:
				step = PackedStringArray()  # R84: from the anvil's step on (its iron is mined down there), as from the leader's before
	_sent_down = errand != null and errand.goes
	_herbs_had = errand.herbs_had if errand != null else _herbs_had
	var ash: String = _ash_row() if map == Config.MAP_SURFACE else ""
	var empty: int = 0
	_tower_row = &""
	if ash.is_empty():
		var stores: Dictionary[StringName, Array] = {}
		if not _in_session():
			stores = _station_chests
		ash = mend_way(inv, player.class_id(), stores, _standing.has(Crafting.ANVIL), vow.taken if vow.world == _vow_world() else &"")
	if _next_done or beyond or step.size() != 2:
		var village: PackedStringArray = _village_says() if ash.is_empty() and map == Config.MAP_SURFACE else PackedStringArray(["", ""])
		var alone: String = ash if not ash.is_empty() else village[0]
		if alone.is_empty():
			alone = _aside(true)
		empty = _row_empty + 1 if alone.is_empty() else 0
		if alone.is_empty():
			alone = _tower_says(map)
		var of_name: bool = alone.is_empty()
		if of_name:
			alone = _next_name_says(map)
		if step.size() == 2:
			hud.show_next_step(step[1], step[0], alone, village[1] if alone == village[0] else "")
		else:
			hud.show_next_step(alone)  # no step left to stand over it: that row is the line
		if of_name and not alone.is_empty() and hud.next_step_shown():
			_name_told += 1
	elif not ash.is_empty():
		hud.show_next_step(step[1], step[0], ash)
	else:
		var row: String = _row_under(errand) if errand != null else ""
		hud.show_next_step(step[1], step[0], row, errand.in_turn if errand != null else "")
	_row_empty = empty
	_count_table_said()


## PROVISIONAL (○, docs/design/life-days.md "몫을 세는 줄"): how long the row has nothing to say before it counts a share of the bell tower (ticks: it is
## empty for a moment between two of its words, and while a note says the same).
const TOWER_ROW_AFTER: int = 300
var _row_empty: int = 0
## Of what the row counts now (&"": it does not).
var _tower_row: StringName = &""


## The very last the row has to say, up here and with no foes about: how far he is with a share of the tower.
func _tower_says(map: int) -> String:
	if map != Config.MAP_SURFACE or visit == null or _row_empty < TOWER_ROW_AFTER or arena_here() == null or Breath.in_fight(arena_here(), player):
		return ""
	var e: VillagerTalk.Errand = visit.nearest_share(world_progress(), player.inventory)
	if e == null:
		return ""
	_tower_row = e.item
	return NamesKo.tower_count_row(e)


## The broken shrine he stands by with ash round it yet, as last looked (Reclaimed; Walls.NO_CELL: none).
var _ash_by: Vector2i = Walls.NO_CELL


## What the view shows of that on the ground (Rite3D.show_edge, take_back): the shrine the row speaks of (Walls.NO_CELL: no row), and the one whose last ash
## just went, till the view has taken it.
var ash_ring: Vector2i = Walls.NO_CELL
var ash_back: Vector2i = Walls.NO_CELL


## That row by a broken shrine: how much ash is left close round it ("": none, or foes are about). Once the last is gone, he is told what that brings.
func _ash_row() -> String:
	var at: Vector2i = Reclaimed.broken_by(player.data, Aim.feet_cell(player.sim_position))
	var left: int = Reclaimed.ash_left(player.data, at) if at != Walls.NO_CELL else 0
	if left == 0 and at != Walls.NO_CELL and at == _ash_by:
		hud.note(NamesKo.reclaimed(WorldProgress.tier_of(player.data) >= Reclaimed.ALL_TIER))
		ash_back = at
	_ash_by = at if left > 0 else Walls.NO_CELL
	var arena: Arena = arena_here()
	ash_ring = at if left > 0 and arena != null and not Breath.in_fight(arena, player) else Walls.NO_CELL
	return NamesKo.ASH_LEFT.format({"n": left}) if ash_ring != Walls.NO_CELL else ""


## What the village has for him today (VillagerTalk.Visit.calls; looked for with the feast): from a new world's second day on, the first has enough to say.
var _village_calls: StringName = &""
## Whose share of the bell tower is in the bag whole (VillagerTalk.Visit.share_held): the row when nobody has anything new to ask.
var _tower_calls: StringName = &""
## The potion somebody asked him for today, while he is short of it (VillagerTalk.Visit.potion_asked).
var _potion_asked: StringName = &""


## The row under the line, and by turns with it what the leader is to be beaten for, till he has been in his room (Errand.why; docs/design/life-first.md, ○):
## nothing else says so before he is beaten, and a first-time reader of the first half hour asked it. Alone where the row has nothing to say; and not by the
## dungeon's way in while he is short of potions: who goes down there is to have read of them.
func _row_under(e: Errand) -> String:
	var says: String = _row_of(e)
	if not e.why or says.is_empty():
		return NamesKo.HINT_WHY_LEADER if e.why else says
	if e.way.is_empty() and not e.wants.is_empty():
		return says
	var turns: int = 2 if e.in_turn.is_empty() else 3
	@warning_ignore("integer_division")
	var now: bool = _ticks_run / HINT_TURN_TICKS % turns == 0
	var other: String = says if now else NamesKo.HINT_WHY_LEADER
	if UiText.width(other) > UiText.width(e.in_turn):
		e.in_turn = other
	return NamesKo.HINT_WHY_LEADER if now else says


## What `e` says of the thing the line asks for. Up on the surface with no foe about, what the village has for him today comes before
## mere advice (Errand.advises), till he has heard of it there (docs/design/life-first.md, ○): the line itself never leads to the village. By the dungeon's
## way in the advice comes first again: what he goes down with is settled there.
func _row_of(e: Errand) -> String:
	var says: String = _errand_hint(e)
	var own: String = _aside(false) if says.is_empty() and e.aside else says
	if not e.up or not e.advises() or e.way.is_empty() and not says.is_empty():
		return own
	var village: PackedStringArray = _village_says(own if e.wants.is_empty() or e.brews and _standing.has(Crafting.ALCHEMY) else e.hint())
	if village[0].is_empty():
		return own
	e.in_turn = village[1]
	return village[0]


## What that row says when it has nothing else to (Errand.aside), or stands alone: with `silver`, what is left to make of that (under the saint's line it
## was told already: tier2_step), then the element his weapon has not got. His own bag's alone in a session: no friend's crystals out of a chest.
var _aside_said: String = ""
var _aside_looked: int = -ERRAND_LOOK_TICKS


func _aside(silver: bool) -> String:
	if absi(_ticks_run - _aside_looked) < ERRAND_LOOK_TICKS:
		return _aside_said
	_aside_looked = _ticks_run
	_stations_gone()  # the line is over and looks no more: what stands, and the chests by it
	var inv: Inventory = player.inventory
	_aside_said = ""
	var stores: Dictionary[StringName, Array] = {}
	if not _in_session():
		stores = _station_chests
	if silver and WorldProgress.of(player.data) != null and WorldProgress.of(player.data).altar_tier >= Config.ENTRANCE2_TIER and not _held_to_iron():
		_aside_said = silver_way(inv, silver_wanted(inv, player.class_id()), stores, player.data.map_id)
	if _aside_said.is_empty():
		_aside_said = element_way(inv, player.class_id(), stores, _circle_stands, player.data.map_id == Config.MAP_SURFACE, world_shop())
		if _aside_said == CIRCLE_ROW:
			var kind: int = Village.kind_of(player.data)
			_aside_said = NamesKo.next_place(CIRCLE_ROW, Village.present(player.data) and not Village.has_open_ground(kind), Village.has_green(kind))
		elif not _circle_stands and not _standing.has(Crafting.WORKBENCH):
			_aside_said = ""  # the circle is made there
	var next: StringName = silver_wanted(inv, player.class_id())
	if _aside_said.is_empty() and next.is_empty():
		_aside_said = _after_silver(player.data.map_id == Config.MAP_SURFACE)
	elif _aside_said.is_empty() and player.data.map_id == Config.MAP_SURFACE and world_progress() != null and world_progress().altar_tier >= Config.ENTRANCE2_TIER and not _held_to_iron():
		_aside_said = silver_way(inv, next, stores, Config.MAP_SURFACE, true)
	return _aside_said


## The rest of that row, for who had the whole suit of silver (docs/design/gear-late.md): up here what can be done now, a talent that is open and not cut in yet
## before a name, which is told of till he has got one by a vow (who has knows the way), and not while that boss stands called; the elites of a kind on the way to its talents (none felled yet: not a word) down where they are, and up here when nothing else is left. The
## name's price is said with it: a vow that breaks has cost that. Short of it, the name is what he saves for, after everything else.
## Who has one by a vow is told of the next by _next_name_says.
func _after_silver(up: bool) -> String:
	var name_row: String = ""
	if up:
		var kind: StringName = talent_to_cut(player.inventory, talents, player.class_id())
		if not kind.is_empty():
			return NamesKo.hint_talent(kind)
		if not _named_by_vow():
			name_row = _name_row(false)
			if not name_row.is_empty() and (Shop.money_in(player.inventory) >= call_price(_next_silver()) or _crystals_due(_next_silver()) > 0):
				return name_row
	elif player.data.map_id != Config.MAP_DUNGEON2:
		return ""
	var most: StringName = _elites_begun()
	if most.is_empty():
		return name_row
	var count: String = NamesKo.talent_count(most, talents.felled[most])
	return "" if hud.notes_or_will(count) else count  # the note of the first says the same: after it


## The kind of elites he has felled the most of on the way to its talents (&"": none begun).
func _elites_begun() -> StringName:
	var most: StringName = &""
	for kind: StringName in Talents.KINDS:
		var n: int = talents.felled.get(kind, 0)
		if Talents.known(kind) and n < Config.TALENT_ELITES and n > talents.felled.get(most, 0):
			most = kind
	return most


func _named_by_vow() -> bool:
	return vow.names.any(func(id: StringName) -> bool: return Config.VOWS.has(id))


## The name by a vow he can go for now, with its price ("": none, no relic bench, or that boss stands called); `named`: he has one already.
func _name_row(named: bool) -> String:
	var next: StringName = _next_silver() if _relic_stands else &""
	var price: int = call_price(next)
	if not Config.VOWS.has(next) or price > 0 and not world_progress().call_refusal(Vow.boss_of(next), player.class_id()).is_empty():
		return ""
	return NamesKo.hint_name(NamesKo.item(Vow.silver(player.class_id())), price, Shop.money_in(player.inventory), named, _crystals_due(next))


## How many crystals he would pay for vow `id`'s call, short of its money (0: none are paid, or he has not so many).
func _crystals_due(id: StringName) -> int:
	if call_price(id) == 0:
		return 0
	var due: Crafting.Ingredient = Crafting.as_paid(Crafting.recipe(id), player.inventory).inputs[0]
	return due.count if due.item != ItemDB.MONEY else 0


## The last of all the row has to say (after _tower_says), to who has a name by a vow and the whole suit of silver: the next he has not got, till he has them all. Not
## while he has elites to count, on a day he tried (_tried_on), or once he was shown it for NAME_ROW_TICKS that day. Looked for as often as the row's own word (_aside).
## The merchant's rune stone is told of in its place and its time, for one day in a run of the game (docs/design/gear.md "룬", ○ 총괄: once, and not beside the name).
var _next_name: String = ""
## PROVISIONAL (○, docs/design/gear-late.md): a minute and a half of a day's fifteen. With nothing else to say the row would stand most of some days.
const NAME_ROW_TICKS: int = 90 * 60
## How long it stood before him on `_name_day` (ticks it was seen, not under a window; not in the file).
var _name_told: int = 0
var _name_day: String = ""
## The day the stone was told of ("": not yet).
var _stone_day: String = ""


func _next_name_says(map: int) -> String:
	if map != Config.MAP_SURFACE or _row_empty < TOWER_ROW_AFTER:
		return ""
	if _aside_looked == _ticks_run:
		var today: String = _vow_day()
		if _name_day != today:
			_name_day = today
			_name_told = 0
		var says: bool = _named_by_vow() and _name_told < NAME_ROW_TICKS and _elites_begun().is_empty() and silver_wanted(player.inventory, player.class_id()).is_empty() \
			and arena_here() != null and not Breath.in_fight(arena_here(), player)
		var stone: int = stone_to_buy(player.inventory, _station_chests, world_shop(), world_progress()) if says and (_stone_day.is_empty() or _stone_day == today) else RuneStone.NONE
		if stone > RuneStone.NONE:
			_stone_day = today
			_next_name = NamesKo.hint_stone(stone)
		else:
			_next_name = _name_row(true) if says and _tried_on != today else ""
	return _next_name


## The rune stone `shop` has for who carries bag `inv` and its price, while none is in a piece of his nor lies with him or in `stores` (RuneStone.NONE: none).
static func stone_to_buy(inv: Inventory, stores: Dictionary[StringName, Array], shop: Shop, progress: WorldProgress) -> int:
	if Gear.all_of(inv).any(func(s: ItemStack) -> bool: return s != null and s.stone > RuneStone.NONE):
		return RuneStone.NONE
	for stone: int in range(1, RuneStone.ITEMS.size()):
		var id: StringName = RuneStone.ITEMS[stone]
		if count_with(stores, &"sword_t2", inv, Crafting.Ingredient.new(id, 1)) == 0 and shop != null and Shop.sells_now(id, progress) and shop.left_of(id) > 0 and Shop.money_in(inv) >= Shop.price_of(id):
			return stone
	return RuneStone.NONE


## The first kind whose talents are open to `t`'s character while no silver piece of `class_id`'s own in bag `inv` they go into has one, and what one takes is
## there (&"": none). Of two such pieces one with a talent is enough, broken or not (it stays), till it is out of the bag; another class's silver tool is no
## weapon of his (the anvil has no row for it).
static func talent_to_cut(inv: Inventory, t: Talents, class_id: String) -> StringName:
	if inv.count_of(&"ingot_silver") + inv.count_of(&"ore_silver") < Config.TALENT_INGOTS or Element.spare(inv, Config.TALENT_CRYSTALS).is_empty():
		return &""
	for rune: int in range(1, Talents.LAST + 1, 2):
		if not t.open(rune):
			continue
		var of: Array[ItemStack] = Gear.all_of(inv).filter(func(s: ItemStack) -> bool: return s != null and Talents.fits(s.id, rune))
		of = of.filter(func(s: ItemStack) -> bool: return Gear.is_armor(s.id) or Vow.is_silver(s.id, class_id))
		if of.all(func(s: ItemStack) -> bool: return s.rune == Talents.NONE) and of.any(func(s: ItemStack) -> bool: return not s.broken()):
			return Talents.kind_of(rune)
	return &""


## What it costs to have the boss of vow `id` called back (0: nothing is paid for it).
static func call_price(id: StringName) -> int:
	for row: Array in Config.CALL_RECIPES:
		if row[1] == Vow.boss_of(id):
			for ing: Array in row[3]:
				if ing[0] == &"money":
					return ing[1]
	return 0


## What the village has for him today, in the words of that row ("": nothing, or foes are about), and what the row says next: how he brews (_brew_says) takes
## turns with whatever else there is, the village's or the row's `own`.
func _village_says(own: String = "") -> PackedStringArray:
	var arena: Arena = arena_here()
	if arena == null or Breath.in_fight(arena, player):
		return ["", ""]
	var calls: String = asks_row(_village_calls)
	if _village_calls.is_empty():
		calls = NamesKo.tower_hint(_tower_calls) if not _tower_calls.is_empty() else _field_row
	elif _village_calls == VillagerTalk.Visit.LAMPS:
		calls = NamesKo.HINT_LAMPS
	if _village_calls != VillagerTalk.Visit.LAMPS and _shower_awaited():
		return [NamesKo.HINT_SHOWER, ""]  # for two minutes of a world's life
	var brew: String = _brew_says()
	if brew.is_empty():
		return [calls, ""]
	if calls.is_empty():
		calls = own
	if calls.is_empty() or calls == brew:
		return [brew, ""]
	return [calls, brew] if _second_turn() else [brew, calls]


## How he comes by a potion without the merchant, whom five bots paid twelve for each in five days while they sold him the herbs for two (docs/design/life.md,
## ○): on the day somebody asks for one; and a herbalist, who throws them, from when he can build the table and has herbs for one. With it up, that one is
## named while he has none of it.
func _brew_says() -> String:
	if not _potion_asked.is_empty():
		return _brew_row(_potion_asked)
	var inv: Inventory = player.inventory
	if player.class_id() != Farming.HERB_CLASS or not inv.has_seen(&"planks"):
		return ""
	_stations_gone()  # a look at what stands
	for potion: StringName in Crafting.HERB_OF:
		if inv.count_of(Crafting.HERB_OF[potion]) >= Config.POTION_HERBS and (inv.count_of(potion) == 0 or not _standing.has(Crafting.ALCHEMY)):
			return _brew_row(potion) if _may_say_table() else ""
	return ""


## ○ (docs/design/life.md): who was asked for no potion hears of a table he has not got in the village alone, so many turns of the row a day and on so many
## days of this sitting: a herbalist's bot that made none had it there a hundred times in five days.
const TABLE_TURNS: int = 3
const TABLE_DAYS: int = 3
## Day -> ticks the row stood there on it.
var _table_said: Dictionary[int, int] = {}


func _may_say_table() -> bool:
	_stations_gone()
	if _standing.has(Crafting.ALCHEMY):
		return true
	var day: int = world_progress().day if world_progress() != null else 1
	return (not Village.present(player.data) or Village.near(player.data, Aim.feet_cell(player.sim_position))) \
		and (_table_said.get(day, 0) < TABLE_TURNS * HINT_TURN_TICKS if _table_said.has(day) else _table_said.size() < TABLE_DAYS)


## After the line was asked: one tick more of that row, if it is what stands there.
func _count_table_said() -> void:
	if _potion_asked.is_empty() and hud.next_step_shown() and [NamesKo.HINT_BREW_TABLE, NamesKo.HINT_BREW_PLACE].any(func(words: String) -> bool: return words == hud.next_hint or hud.next_step.has(words)):
		var day: int = world_progress().day if world_progress() != null else 1
		_table_said[day] = _table_said.get(day, 0) + 1


func _brew_row(potion: StringName) -> String:
	_stations_gone()
	return brew_row(potion, _standing.has(Crafting.ALCHEMY), player.inventory.count_of(Crafting.station_icon(Crafting.ALCHEMY)) > 0)


## The way to `potion` with the alchemy table up (`stands`), in his bag (`held`), or not made yet.
static func brew_row(potion: StringName, stands: bool, held: bool) -> String:
	if stands:
		return NamesKo.HINT_BREW.format({"herb": NamesKo.item(Crafting.HERB_OF[potion]), "potion": NamesKo.item(potion)})
	return NamesKo.HINT_BREW_PLACE if held else NamesKo.HINT_BREW_TABLE


## Below, where that row is not seen, he is told the same in the same words once a day, or the leader's line would be all he hears of it: after the day broke
## there, or after the game opened there by day (docs/design/life-first.md, ○). It waits for a fight to be over (Hud.note_while), and is not said while a
## bag lies down there or by the leader's room: he is not to be called up from those. PROVISIONAL: how near that is (tiles from the room's middle).
const WAITS_LEADER_TILES: float = 14.0
var _waits_told: bool = true


func _tell_what_waits() -> void:
	if _waits_told or visit == null or _ticks_run % ERRAND_LOOK_TICKS != 0:
		return
	if current_map == Config.MAP_SURFACE or day_clock.phase() != DayClock.Phase.DAY:
		_waits_told = true
		return
	if not _may_call_up():
		return
	_waits_told = true
	hud.note_while(_what_waits)


## Nothing keeps him below: no bag lies there, and he is not by the leader's room.
func _may_call_up() -> bool:
	var d: WorldData = player.data
	var f: BossFight = boss_fight()
	return not (d.drops.values().any(func(o: WorldData.Drop) -> bool: return d.get_value(WorldData.Layer.PLACEABLE, o.cell()) == WorldData.PLACEABLE_BAG) \
			or f != null and f.room != null and f.room.has_room() and player.sim_position.distance_to(f.room.home_feet()) < WAITS_LEADER_TILES * Config.TILE)


## The farmer's three seeds (FirstField), alone: the day this machine saw last, and what the row under the line says of them.
var _field_day: int = -1
var _field_row: String = ""
var _field_side: int = -1
## For so many looks more the farmer has his praise to say, once nobody speaks and he sees him; PROVISIONAL: about ten seconds.
const PRAISE_LOOKS: int = 20
var _field_praise: int = 0


func _step_first_field() -> void:
	var p: WorldProgress = world_progress()
	if _field_praise > 0 and _ticks_run % ERRAND_LOOK_TICKS == 0:
		_field_praise -= 1
		if folk != null and player.data == world.data and folk.can_say(FirstField.WHO, player.sim_position, StrawWord.SEES_PX):
			_field_praise = 0
			folk.hail(FirstField.WHO, NamesKo.FIELD_PRAISE)
	if not FirstField.runs(p) or _in_session():
		_field_row = ""
		_field_day = -1
		return
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if _ticks_run % ERRAND_LOOK_TICKS != 0 or land == null or land.data == null or not ensure_farm(Config.MAP_SURFACE):
		return
	if _field_day >= 0 and p.day > _field_day:
		FirstField.night_over(p)
	_field_day = p.day
	var was: FirstField.At = FirstField.at(p)
	if was != FirstField.At.RIPE:
		VillageFavour.water(land.data, farms[Config.MAP_SURFACE], land.apply_edit)
	var garden: Vector3i = FirstField.plots(land.data)
	# what is ripe by night is told of in the morning, and not in the middle of what keeps him below
	var may_tell: bool = day_clock.phase() == DayClock.Phase.DAY and (current_map == Config.MAP_SURFACE or _may_call_up())
	var now: FirstField.At = FirstField.step(p, garden, player.inventory.count_of(FirstField.SEED), may_tell)
	_field_row = _field_says(land.data, now, garden) if player.data == land.data else ""
	if now == was:
		return
	print("EVENSONG_FIELD %s day=%d at=%d garden=%s" % [FirstField.At.keys()[now], p.day, day_clock.ticks, garden])
	if now == FirstField.At.RIPE:
		hud.note_while(func() -> String: return NamesKo.FIELD_RIPE if FirstField.at(world_progress()) == FirstField.At.RIPE else "")
	elif now == FirstField.At.OVER and garden.z == 0 and world_collection().progress_of(&"crops_reaped") > 0:
		var table: bool = _made(Crafting.ALCHEMY, player.inventory, _next_met, [])
		hud.note_while(func() -> String: return NamesKo.field_done(table))
		_field_praise = PRAISE_LOOKS


func _field_says(d: WorldData, at: FirstField.At, garden: Vector3i) -> String:
	if at != FirstField.At.GIVEN and at != FirstField.At.RIPE:
		return ""
	var tool: StringName = FirstField.SEED if at == FirstField.At.GIVEN else Farming.SICKLE
	var inv: Inventory = player.inventory
	if not range(inv.hotbar_size).any(func(i: int) -> bool: return inv.stack_at(i) != null and Gear.base(inv.stack_at(i).id) == tool):
		return NamesKo.no_tool(tool, RightTool.lack(inv, tool))
	var c: Vector2i = FirstField.middle(d)
	_field_side = _side_of(c, _field_side)
	return NamesKo.field_row(at, "" if _pictured(Villagers.feet(c)) else NamesKo.side(_field_side), mini(garden.y + garden.z, FirstField.SEEDS) if at == FirstField.At.GIVEN else garden.z)


## Those words as they are now ("": nothing waits for him, or he is up).
func _what_waits() -> String:
	if current_map == Config.MAP_SURFACE or day_clock.phase() != DayClock.Phase.DAY or _first_morning():
		return ""
	visit.today = sky_day()
	visit.lamps_tonight = LampEvening.awaits(world.data, visit.today)
	var who: StringName = visit.calls(world_progress(), func(id: StringName) -> bool: return VillagerTalk.lives(world.data, id), false)
	return "" if who.is_empty() else NamesKo.HINT_LAMPS if who == VillagerTalk.Visit.LAMPS else asks_row(who)


## That row when it is villager `id` who asks for something (_may_remark looks for it).
static func asks_row(id: StringName) -> String:
	return NamesKo.HINT_ASKS.format({"who": NamesKo.villager(id)})


## Where what is short comes from, for the local player now (Whence).
func _whence() -> Whence:
	var w: Whence = Whence.new()
	w.class_id = player.class_id()
	w.progress = world_progress()
	if shop_on and world != null and Merchant.tile_of(world.data) != Walls.NO_CELL and not (_guest() and current_map != Merchant.MAP):
		w.shop = world_shop()  # not a guest's who is away from him: that is as it was when he left
	w.world = world_collection()
	w.clock_known = not _guest()
	w.digger = _digger_about()
	return w


## Whether another player of this game is the miner, whoever sees him.
func _digger_about() -> bool:
	return _plays_here(Mining.MINER_CLASS)


## Whether another player of this game is of class `class_id`.
func _plays_here(class_id: String) -> bool:
	if not _in_session():
		return false
	for slot: int in net.slots():
		if net.members[slot] != net.local and net.members[slot].class_id == class_id:
			return true
	return false


## playtest start-1: the first hour's next step for bag `inv` as [key, words] (key "" = none), or empty once a workbench was made and is no
## longer in the bag (put down). Stones -> the axe by hand -> logs with it -> the workbench by hand -> put down; the counts are the recipes'.
## `village`: the world has its start village (the stones lie outside it).
## playtest2 dungeon1-2: `progress` (the world's; null: over at the bench, as before) carries it on to the tier-1 raise (tier1_step); `met`:
## the station kinds the local player has stood at (one there counts as made).
## loop 12-23: an anvil or a relic bench made and still in the bag is put down first (not with the leader's relic to be used at a relic bench that stands); `miner`: the local player is one (its iron is its own to
## dig); `relic_lies`: the leader's relic lies on the ground (a full bag: BossFight._give_relics). `wide` (R92): the oak village, with real trees and
## open ground of its own (its stones still lie outside). `relic_stored`: the leader's relic is in a storage chest. `gone`: the
## station kinds that do not stand in this world, whatever the character once held in another (_stations_gone). `stores`: what the stations take
## from beside the bag (_station_chests). `green`: the village has a green for the stations (Village.has_green): they are put down there. `digger`:
## another player is the miner (_digger_about). `weapon`: what he is to have before he goes for the leader (weapon_wanted; &"" = nothing). `there`: he is at
## the leader's now (_leader_until): his potions are not counted at him while he drinks them.
static func next_step(inv: Inventory, village: bool = true, progress: WorldProgress = null, met: Array[StringName] = [],
		miner: bool = false, relic_lies: bool = false, wide: bool = false, relic_stored: bool = false,
		gone: Array[StringName] = [], stores: Dictionary[StringName, Array] = {}, green: bool = false, digger: bool = true,
		weapon: StringName = &"", there: bool = false, errand: Errand = null) -> PackedStringArray:
	if progress != null and progress.altar_tier >= NEXT_STEP_LAST_TIER:
		return PackedStringArray()  # R84: a world past the first hour (a new character in a raised world: no stones to pick up)
	if relic_lies:
		return relic_step(inv)  # first of all, a spare station in the bag or a newcomer without one: what lies on the ground may be swept (R81)
	var raising: bool = (inv.count_of(Config.BOSS_RELIC) > 0 or relic_stored) and met.has(Crafting.RELIC)  # a spare workbench or anvil can wait
	if inv.count_of(Crafting.WORKBENCH) > 0 and not raising:
		return PackedStringArray(["", NamesKo.next_place_bench_green() if green else NamesKo.NEXT_PLACE_BENCH if village and not wide else NamesKo.NEXT_PLACE_BENCH_OPEN])
	if _bench_passed(inv, met, gone, relic_stored):
		for what: StringName in [Crafting.ANVIL, Crafting.station_icon(Crafting.RELIC)] as Array[StringName]:
			if progress != null and inv.count_of(what) > 0 and not (raising and what == Crafting.ANVIL):
				return PackedStringArray(["", NamesKo.next_place(what, village and not wide, green)])
		return tier1_step(inv, progress, met, miner, relic_lies, relic_stored, gone, stores, digger, weapon, there, errand)
	var craft: String = GameSettings.action_label(&"craft_hand")
	var bench: Crafting.Ingredient = hand_input(Crafting.WORKBENCH)
	var logs: int = count_any(inv, bench)
	if logs >= bench.count:
		return PackedStringArray([craft, NamesKo.NEXT_BENCH])
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		if s != null and Gear.base(s.id) == Forest.AXE:
			return PackedStringArray(["", NamesKo.next_step(NamesKo.NEXT_LOGS if village and not wide else NamesKo.NEXT_LOGS_OPEN, logs, bench.count)])
	var axe: Crafting.Ingredient = hand_input(Forest.AXE)
	var stones: int = count_any(inv, axe)
	if stones >= axe.count:
		return PackedStringArray([craft, NamesKo.NEXT_AXE])
	return PackedStringArray(["", NamesKo.next_step(NamesKo.NEXT_STONES if village else NamesKo.NEXT_STONES_OPEN, stones, axe.count)])


## R84: a character with better gear than anyone can buy is past the bench too (no stones to pick up). R91 (사람이 정함): tier 1 no longer
## counts: the merchant sells it from the first minute, and its buyer never saw the axe's and the workbench's steps.
static func _bench_passed(inv: Inventory, met: Array[StringName], gone: Array[StringName] = [],
		stored: bool = false) -> bool:
	if (inv.count_of(Config.BOSS_RELIC) > 0 or stored) and met.has(Crafting.RELIC):
		return true  # nothing left but the raise
	if inv.count_of(Crafting.WORKBENCH) > 0:
		return false
	return _made(Crafting.WORKBENCH, inv, met, gone) or _made(Crafting.ANVIL, inv, met, gone) and not gone.is_empty() or _geared(inv, stored)


## Whether his silver gear takes him past the stations (R84, R91): till the leader's relic is in his bag or a chest (`stored`). Then he needs
## them after all.
static func _geared(inv: Inventory, stored: bool = false) -> bool:
	return has_silver_gear(inv) and inv.count_of(Config.BOSS_RELIC) == 0 and not stored


## Whether a station of `kind` was made: stood at in this world, or once held and not `gone` from it.
static func _made(kind: StringName, inv: Inventory, met: Array[StringName], gone: Array[StringName]) -> bool:
	return met.has(kind) or inv.has_seen(Crafting.station_icon(kind)) and not gone.has(kind)


## Whether bag `inv` holds (or wears) any gear of tier 2 (Gear.tier: the silver gear and the rare armour, both made at a station).
static func has_silver_gear(inv: Inventory) -> bool:
	if Gear.wearing(inv).any(func(s: ItemStack) -> bool: return Gear.tier(s.id) > 1):
		return true
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		if s != null and Gear.tier(s.id) > 1:
			return true
	return false


## playtest2 dungeon1-2: the steps past the workbench, the documented way to the tier-1 raise (● §9.3: the leader's relic at the relic bench).
enum Tier1 {NONE, ANVIL, LEADER, RELIC_BENCH, RAISE}
## The tier whose raise ends the first hour's steps (next_step; tier2_step leads on from it).
const NEXT_STEP_LAST_TIER: int = 1
## QA 12-15 (사람이 정함): the tier whose raise, with the saint's relic, ends the next step's line for good, but in a world with the third way down (Tier3).
const NEXT_STEP_END_TIER: int = 2
## QA 12-15 (사람이 정함): the steps past the tier-1 raise, the documented way to the tier-2 raise (● R75: the second dungeon, the saint, the
## altar's second tier with the saint's relic).
enum Tier2 {NONE, ENTER, SAINT, RAISE}


## docs/design/life-third.md 1: the same past the tier-2 raise, in a world with the third way down.
enum Tier3 {NONE, ENTER, DEMON, RAISE}


## The tier-3 step bag `inv` is at, as tier2_stage (NONE but at tier 2): down the third way from the surface, what waits down there, the raise with its relic.
static func tier3_stage(inv: Inventory, progress: WorldProgress, map: int, stored: bool = false) -> Tier3:
	if progress == null or progress.altar_tier != NEXT_STEP_END_TIER:
		return Tier3.NONE
	if inv.count_of(Config.DEMON_RELIC) > 0 or stored:
		return Tier3.RAISE
	if progress.boss3_defeated:
		return Tier3.NONE
	if map == Config.MAP_DUNGEON3:
		return Tier3.DEMON
	return Tier3.ENTER if map == Config.MAP_SURFACE else Tier3.NONE


## The tier-2 step bag `inv` is at in world `progress` on map `map`: the saint's relic in the bag -> the raise (on any map); the saint alive ->
## through the second entrance (the surface), the saint (the second dungeon); else (the saint down, his relic in another's bag; the first
## dungeon) nothing. `stored`: the relic lies in a storage chest, which counts as having it. NONE below tier 1, with the second entrance shut and from tier 2 on.
static func tier2_stage(inv: Inventory, progress: WorldProgress, map: int, stored: bool = false) -> Tier2:
	if progress == null or progress.altar_tier < maxi(NEXT_STEP_LAST_TIER, Config.ENTRANCE2_TIER) \
			or progress.altar_tier >= NEXT_STEP_END_TIER:
		return Tier2.NONE
	if inv.count_of(Config.SAINT_RELIC) > 0 or stored:
		return Tier2.RAISE
	if progress.boss2_defeated:
		return Tier2.NONE
	if map == Config.MAP_DUNGEON2:
		return Tier2.SAINT
	return Tier2.ENTER if map == Config.MAP_SURFACE else Tier2.NONE


## The line for tier2_stage as next_step's [key, words] (empty: none). `way`: where the second entrance lies (_entrance2_way); `relic_lies`, `relic_stored`, `miner`
## as next_step's; `gone`: _not_standing; `crowded`: a village without open ground of its own (NamesKo.next_place); `green`: as next_step's.
static func tier2_step(inv: Inventory, progress: WorldProgress, map: int, way: Vector2i = Vector2i.ZERO, relic_lies: bool = false,
		relic_stored: bool = false, gone: Array[StringName] = [], miner: bool = false, crowded: bool = false,
		stores: Dictionary[StringName, Array] = {}, green: bool = false, digger: bool = true, errand: Errand = null) -> PackedStringArray:
	if relic_lies:
		return relic_step(inv)
	match tier2_stage(inv, progress, map, relic_stored):
		Tier2.ENTER:
			if errand != null:
				errand.tells = silver_way(inv, errand.silver, errand.silver_in, map)
				errand.aside = true
			return PackedStringArray(["", NamesKo.next_enter2(way)])
		Tier2.SAINT:
			if errand != null:
				errand.tells = silver_way(inv, errand.silver, errand.silver_in, map)
				errand.aside = true
			return PackedStringArray(["", NamesKo.NEXT_SAINT])
		Tier2.RAISE:
			return _raise_step(inv, Config.SAINT_RELIC, NamesKo.NEXT_RAISE2, gone, miner, crowded, stores, green, digger, errand)
	return PackedStringArray()


## The same for tier3_stage (`way`: where the third way down lies).
static func tier3_step(inv: Inventory, progress: WorldProgress, map: int, way: Vector2i = Vector2i.ZERO, relic_lies: bool = false,
		relic_stored: bool = false, gone: Array[StringName] = [], miner: bool = false, crowded: bool = false,
		stores: Dictionary[StringName, Array] = {}, green: bool = false, digger: bool = true, errand: Errand = null) -> PackedStringArray:
	if relic_lies:
		return relic_step(inv)
	match tier3_stage(inv, progress, map, relic_stored):
		Tier3.ENTER:
			return PackedStringArray(["", NamesKo.next_enter(Config.MAP_DUNGEON3, way)])
		Tier3.DEMON:
			return PackedStringArray(["", NamesKo.next_demon()])
		Tier3.RAISE:
			return _raise_step(inv, Config.DEMON_RELIC, NamesKo.NEXT_RAISE3, gone, miner, crowded, stores, green, digger, errand)
	return PackedStringArray()


## With the relic `relic` in the bag or a chest: to the relic bench (`line`), which is made and put down first where it stands nowhere.
static func _raise_step(inv: Inventory, relic: StringName, line: String, gone: Array[StringName], miner: bool, crowded: bool,
		stores: Dictionary[StringName, Array], green: bool, digger: bool, errand: Errand) -> PackedStringArray:
	if gone.has(Crafting.RELIC):  # taken up again, or never made in this world
		if inv.count_of(Crafting.station_icon(Crafting.RELIC)) > 0:
			return PackedStringArray(["", NamesKo.next_place(Crafting.station_icon(Crafting.RELIC), crowded, green)])
		if gone.has(Crafting.ANVIL) and inv.count_of(Crafting.ANVIL) > 0:
			return PackedStringArray(["", NamesKo.next_place(Crafting.ANVIL, crowded, green)])
		return PackedStringArray(["", station_step(Crafting.ANVIL if gone.has(Crafting.ANVIL) else Crafting.station_icon(Crafting.RELIC), inv, miner, stores, digger, errand)])
	return PackedStringArray(["", line if inv.count_of(relic) > 0 else NamesKo.NEXT_RELIC_STORED])


## The tier-1 step bag `inv` is at in world `progress` (NONE: none, or over), `met` as next_step's: no anvil made (or stood at) -> the
## anvil; the relic in the bag -> the relic bench, then the raise; the leader alive -> the leader; else (the leader down, his relic in
## another's bag) nothing. `stored`: the relic lies in a storage chest, which counts as having it (its bench is still to be made).
static func tier1_stage(inv: Inventory, progress: WorldProgress, met: Array[StringName] = [], stored: bool = false,
		gone: Array[StringName] = []) -> Tier1:
	if progress == null or progress.altar_tier >= NEXT_STEP_LAST_TIER:
		return Tier1.NONE
	if (inv.count_of(Config.BOSS_RELIC) > 0 or stored) and met.has(Crafting.RELIC):
		return Tier1.RAISE  # the bench stands: no anvil to make for it
	if not _made(Crafting.ANVIL, inv, met, gone) and not (_geared(inv, stored) and gone.has(Crafting.ANVIL)):
		return Tier1.ANVIL
	if inv.count_of(Config.BOSS_RELIC) > 0 or stored:
		return Tier1.RAISE if _made(Crafting.RELIC, inv, met, gone) else Tier1.RELIC_BENCH
	return Tier1.NONE if progress.boss_defeated else Tier1.LEADER


## The line for tier1_stage as next_step's [key, words] (empty: none).
static func tier1_step(inv: Inventory, progress: WorldProgress, met: Array[StringName] = [], miner: bool = false,
		relic_lies: bool = false, relic_stored: bool = false, gone: Array[StringName] = [], stores: Dictionary[StringName, Array] = {},
		digger: bool = true, weapon: StringName = &"", there: bool = false, errand: Errand = null) -> PackedStringArray:
	if relic_lies:
		return relic_step(inv)
	match tier1_stage(inv, progress, met, relic_stored, gone):
		Tier1.ANVIL:
			var line: String = station_step(Crafting.ANVIL, inv, miner, stores, digger, errand)
			var ahead: bool = errand != null and not progress.boss_defeated and inv.count_of(Config.BOSS_RELIC) == 0 and not relic_stored
			if not ahead or not (errand.must_wait() or errand.sent and not errand.up):
				return PackedStringArray(["", line])
			if weapon.is_empty() or errand.sent and not errand.up:  # once down there for him he is not called back when the iron is
				errand.goes = true
				return PackedStringArray(["", leader_step(inv, there, errand)])
			var ore: StringName = errand.wants
			errand.ask(weapon, false)  # the merchant's needs no anvil: he has minutes to wait for the iron
			if not errand.wants.is_empty() and not errand.must_wait():
				return PackedStringArray(["", NamesKo.next_weapon(weapon, true)])
			errand.ask(ore, false)
			return PackedStringArray(["", line])
		Tier1.LEADER:
			if not weapon.is_empty():
				if errand != null:
					errand.ask(weapon, true)
				return PackedStringArray(["", NamesKo.next_weapon(weapon)])
			return PackedStringArray(["", leader_step(inv, there, errand)])
		Tier1.RELIC_BENCH:
			return PackedStringArray(["", station_step(Crafting.station_icon(Crafting.RELIC), inv, miner, stores, digger, errand)])
		Tier1.RAISE:
			return PackedStringArray(["", NamesKo.NEXT_RAISE if inv.count_of(Config.BOSS_RELIC) > 0 else NamesKo.NEXT_RELIC_STORED])
	return PackedStringArray()


## To the first dungeon's leader (`there`: in his room), with the potions for him; none to be had, or not the money, he goes without (Errand.hint).
## With them in the bag a herbalist picks what his mist is made of (Errand.herbs), while he is up where it grows; before that the row speaks of both
## by turns (_errand_hint): who buys no potions is told of the herbs too (docs/design/life.md, ○).
static func leader_step(inv: Inventory, there: bool, errand: Errand) -> String:
	var potions: int = LEADER_POTIONS if there else inv.count_of(&"potion_healing")
	if errand != null:
		errand.ask(&"potion_healing" if potions < LEADER_POTIONS and errand.up else &"", true)
		errand.ready = errand.up and errand.wants.is_empty()
		errand.aside = not there
		var short: bool = inv.count_of(Config.HERBALIST_MATERIAL_ITEM) < errand.herbs
		errand.herbs_had = errand.herbs_had or errand.herbs > 0 and not short
		if errand.up and not there and short and not errand.herbs_had:
			errand.tells = NamesKo.hint_herbs() if errand.wants.is_empty() else NamesKo.hint_herbs_too()
			if errand.wants.is_empty():
				return NamesKo.next_herbs(inv.count_of(Config.HERBALIST_MATERIAL_ITEM), errand.herbs)
		errand.why = errand.up and not there and not errand.met
	return NamesKo.next_leader(errand.way if errand != null else "", errand.deep if errand != null else "")


## The weapon of `tier` of class `class_id` that bag `inv` never had any of (&"": it had one, or a better one still).
static func weapon_wanted(inv: Inventory, class_id: String, tier: int = 1) -> StringName:
	var own: StringName = Combat.class_weapon(class_id)
	for id: StringName in inv.seen:
		if Gear.tier(id) >= tier and Gear.base(id) == own:
			return &""
	return StringName("%s_t%d" % [own, tier])


## The next piece of silver that bag `inv` of class `class_id` never had any of: the weapon, then what guards the most (&"": it had them all, or as good).
static func silver_wanted(inv: Inventory, class_id: String) -> StringName:
	var weapon: StringName = weapon_wanted(inv, class_id, 2)
	if not weapon.is_empty():
		return weapon
	for piece: StringName in [&"armor_t2", &"hat_t2"] as Array[StringName]:
		if not _had_as_good(inv, piece):
			return piece
	return &""


static func _had_as_good(inv: Inventory, piece: StringName) -> bool:
	return inv.seen.keys().any(func(id: StringName) -> bool: return Gear.tier(id) >= 2 and Gear.part_of(id) == Gear.part_of(piece))


## What he is told of together with `item`, the next piece (silver_wanted): with the armour its hat, if he never had that either, or the row sends him up with
## enough for the one and down again for two more (docs/design/gear-late.md, ○ 총괄). His weapon is told of alone: it waits for nothing.
static func silver_with(inv: Inventory, item: StringName) -> Array[StringName]:
	var out: Array[StringName] = [item]
	if item == &"armor_t2" and not _had_as_good(inv, &"hat_t2"):
		out.append(&"hat_t2")
	return out


## Whether the vow he holds here is broken by silver (Config.VOWS' "iron", a day's too): then he is told of none.
func _held_to_iron() -> bool:
	return not vow.taken.is_empty() and vow.world == _vow_world() and Vow.number(vow.taken, "iron", player.class_id()) > 0


## His class's weapon lies broken and he carries no other to go on with (Gear.broken_weapon): where it is mended, or what that takes while he is short of it.
## Before all else the row has to say but the ash at his feet: what it sends him to (a dungeon, potions, a request) he does with it ("": whole, or the vow
## he holds here, `held`, is broken by carrying it). `stores`: as silver_way's. `anvil`: one stands somewhere.
static func mend_way(inv: Inventory, class_id: String, stores: Dictionary[StringName, Array], anvil: bool, held: StringName = &"") -> String:
	var piece: ItemStack = Gear.broken_weapon(inv, class_id)
	if piece == null or not Gear.repair_on or Vow.breaks_carried(held, class_id, piece):
		return ""
	var plain: StringName = Element.plain(piece.id)
	var at: int = Crafting.recipes().find_custom(func(r: Crafting.Recipe) -> bool: return r.repair == plain)
	if at < 0:
		return ""
	var of: Crafting.Ingredient = Crafting.recipes()[at].inputs[0]
	var have: int = count_with(stores, plain, inv, of)
	return NamesKo.hint_mend(plain, anvil, NamesKo.HOW_MORE.format({"of": NamesKo.ingredient(of), "have": have, "need": of.count}) if have < of.count else "")


## What is told of silver to who never had the piece `item` of it ("": he had, or up here not ore enough yet): down in its dungeon what its walls are good
## for and how far he is with it; once he has enough, where to, or what it takes besides. An ore counts as its bar. The armour and its hat are counted as one
## (silver_with), but up here with enough for the first he is told of that. `last`: nothing else is left for the row, so up here he is told how far he is as
## well, and where the rest is. `stores`: none in a session, where only what is in his own bag counts, as of the elements.
static func silver_way(inv: Inventory, item: StringName, stores: Dictionary[StringName, Array], map: int, last: bool = false) -> String:
	var r: Crafting.Recipe = Crafting.recipe(item) if not item.is_empty() else null
	if r == null:
		return ""
	var bars: Crafting.Ingredient = r.inputs[0]
	var have: int = count_with(stores, item, inv, bars) + count_with(stores, bars.item, inv, Crafting.recipe(bars.item).inputs[0])
	var down: bool = map == Config.MAP_DUNGEON2
	var pieces: Array[StringName] = silver_with(inv, item)
	if not down and have >= bars.count and have < _silver_for(pieces):
		pieces = [item]
	var need: int = _silver_for(pieces)
	if have >= need:
		for more: Crafting.Ingredient in r.inputs.slice(1):  # a weapon's plank: who comes up out of a dungeon may have none
			var had: int = count_with(stores, item, inv, more)
			if had < more.count and not made_beside(stores, item, inv, more):
				return NamesKo.HINT_SILVER_SHORT.format({"item": NamesKo.item(item), "more": NamesKo.HOW_MORE.format({"of": NamesKo.ingredient(more), "have": had, "need": more.count})})
		return NamesKo.hint_silver_all(pieces, map == Config.MAP_SURFACE)
	if not down and not last:
		return ""
	return NamesKo.hint_silver(pieces, have, need, down)


static func _silver_for(pieces: Array[StringName]) -> int:
	return pieces.reduce(func(n: int, id: StringName) -> int: return n + Crafting.recipe(id).inputs[0].count, 0)


## What is told of the elements to who has a crystal and whose best weapon of his own class, iron or silver, has none on it ("": nothing to tell, or
## nothing of it can be done from here; docs/design/gear.md, ○). `circle`: one stands in this world; without one that is made first, and with one in the
## bag it is put down (CIRCLE_ROW: the caller says where). An element on his older weapon goes over without a crystal (Crafting.move_to), so none is
## ever asked for it, and who puts one on his iron weapon has not spent them for nothing. Down in a dungeon he is told how many he has of them, for
## its walls and its elites give them. The element is the one he has the most of up to what it takes; of as many, earth, which is the one for the bosses
## the line sends him to.
static func element_way(inv: Inventory, class_id: String, stores: Dictionary[StringName, Array], circle: bool, up: bool, shop: Shop) -> String:
	var best: ItemStack = null
	for s: ItemStack in Gear.all_of(inv):
		if s != null and Gear.base(s.id) == Combat.class_weapon(class_id) and Gear.tier(s.id) >= 1:
			if best == null or Gear.tier(s.id) > Gear.tier(best.id) or Gear.tier(s.id) == Gear.tier(best.id) and not Element.of(s.id).is_empty():
				best = s
	if best == null or best.broken() or not Element.of(best.id).is_empty():
		return ""
	var move: Crafting.Recipe = Crafting.move_to(best.id, inv)
	if move != null and circle:
		return NamesKo.hint_move(move) if up else ""
	if not circle:
		if not up or not Element.CRYSTALS.any(func(id: StringName) -> bool: return inv.count_of(id) > 0):
			return ""
		if inv.count_of(CIRCLE_ROW) > 0:
			return CIRCLE_ROW
		for ing: Crafting.Ingredient in Crafting.recipe(CIRCLE_ROW).inputs:
			var had: int = count_with(stores, CIRCLE_ROW, inv, ing)
			if had < ing.count:
				return NamesKo.HINT_CIRCLE.format({"short": NamesKo.HOW_MORE.format({"of": NamesKo.ingredient(ing), "have": had, "need": ing.count})})
		return NamesKo.HINT_CIRCLE_ALL
	var of: StringName = &""
	var have: int = 0
	for element: StringName in [Element.EARTH, Element.FIRE, Element.ICE] as Array[StringName]:
		var n: int = mini(count_with(stores, Element.variant(best.id, element), inv, Crafting.Ingredient.new(Element.crystal(element), 1)), Config.ELEMENT_CRYSTALS)
		if n > have:
			of = Element.crystal(element)
			have = n
	if have == 0:
		return ""
	var says: String = NamesKo.HINT_ELEMENT
	if have == Config.ELEMENT_CRYSTALS:
		says = NamesKo.HINT_ELEMENT_ALL if up else NamesKo.HINT_ELEMENT_UP
	elif up and have == Config.ELEMENT_CRYSTALS - 1 and shop != null and shop.left_of(of) > 0 and Shop.money_in(inv) >= Shop.price_of(of):
		says = NamesKo.HINT_ELEMENT_ONE
	var words: Dictionary[String, Variant] = {"crystal": NamesKo.item(of), "weapon": NamesKo.item(best.id), "have": have, "need": Config.ELEMENT_CRYSTALS}
	if UiText.width(says.format(words)) + 2 * Hud.NEXT_STEP_PAD > Hud.NEXT_STEP_W:
		says = says.trim_suffix(" 입힙니다")  # the longest name there is: as HINT_ELEMENT_UP goes
	return says.format(words)


## PROVISIONAL (docs/design/balance.md, the leader against each first gear: three help more than the weapon or the armour): the healing potions to
## go to the leader with.
const LEADER_POTIONS: int = 3
## PROVISIONAL (the balance session's runs, 2026-12-30, on the leader still to come: a herbalist with iron and three potions won 18 of 60, with three
## healing herbs besides 29, with six 40): the healing herbs a herbalist goes to him with, one of his mists. Not two: a new world has eight in all
## (Config.GATHER_ON_GRASS), three to six of them within fifty tiles of the altar.
const LEADER_HERBS: int = 3
## This sitting: whether he was in the leader's room with him up, till when a fall is that fight's (_ticks_run), what he went in without, whether a fall there
## is still to be spoken of, and of what it was.
const LEADER_FALL_TICKS: int = 10 * 60  # PROVISIONAL (not in the docs): pushed out of the room, or run from it
var _leader_met: bool = false
var _leader_until: int = -1
var _leader_lack: StringName = &""
var _leader_fell: bool = false
var _leader_told: Dictionary[StringName, bool] = {}
## What he lacks who had the potions and dashed out of no sign: before any armour (docs/design/balance.md: who never dodges loses with all of it).
const LACK_DODGE: StringName = &"dodge"
var first_dodge: FirstDodge = FirstDodge.new()
var first_slam: FirstDodge = FirstDodge.new(true)  # the saint's
var friend_skill: FriendSkill = FriendSkill.new()


## Up again from a fall at the first dungeon's leader, he is told of one thing that would have helped, of each once.
func _watch_leader() -> void:
	var progress: WorldProgress = world_progress()
	var f: BossFight = boss_fight() if current_map == Config.MAP_DUNGEON and progress != null and not progress.boss_defeated else null
	first_dodge.step(f, player)
	first_slam.step(boss_fight() if current_map == Config.MAP_DUNGEON2 and progress != null and not progress.boss2_defeated else null, player)
	var get_out: bool = first_dodge.shown or first_slam.shown
	friend_skill.step(arena_here(), player, get_out)
	if friend_skill.shown:
		player.show_head_name(NamesKo.FRIEND_SKILL, true, UiText.DIM)
	else:
		player.show_head_name(NamesKo.get_out() if get_out else "", get_out, UiText.GOLD)
	if progress == null or progress.boss_defeated:
		return
	if not _earth_told and not hud.fighting and f != null and f.room != null and (f.sim == null or not f.sim.awake()) \
			and f.room.floor_px().grow(Config.VOW_TELL_TILES * Config.TILE).has_point(player.sim_position) and wants_earth(player.inventory, player.class_id()):
		_earth_told = true
		_stations_gone()  # whether a circle stands
		hud.note(NamesKo.leader_earth(_circle_stands or player.inventory.count_of(CIRCLE_ROW) > 0), Config.NOTE_GOAL_MS)
	if player.vitals.alive():
		if f != null and f.room != null and f.sim != null and f.sim.awake() and f.room.holds(player.sim_position):
			if _ticks_run > _leader_until:
				_leader_lack = lacks(player.inventory, herbs_for(player.class_id()))
			_leader_met = true
			_leader_until = _ticks_run + LEADER_FALL_TICKS
		elif _leader_fell and current_map == Config.MAP_SURFACE:
			_leader_fell = false
			if _leader_lack != &"potion_healing" and not first_dodge.knows and not _leader_told.has(LACK_DODGE):
				_leader_lack = LACK_DODGE
			if not _leader_lack.is_empty() and not _leader_told.has(_leader_lack):
				_leader_told[_leader_lack] = true
				hud.note(NamesKo.hold_out(_leader_lack), Config.NOTE_GOAL_MS)
	elif _ticks_run <= _leader_until:
		_leader_fell = true


## Whether he was told, at the door of the first leader, that earth hurts him more (Config.ELEMENT_EARTH_BOSS_PCT): once each time the world is opened.
var _earth_told: bool = false


## Whether a weapon of `class_id` in `inv` could have an element and none of them has earth. Not before he has had a crystal: the words name the
## element and the circle, which mean nothing to him till then (the circle's recipe opens with it).
static func wants_earth(inv: Inventory, class_id: String) -> bool:
	if not Element.CRYSTALS.any(func(id: StringName) -> bool: return inv.seen.has(id)):
		return false
	var mine: Array[ItemStack] = Gear.all_of(inv).filter(func(s: ItemStack) -> bool:
		return s != null and Gear.base(s.id) == Combat.class_weapon(class_id) and Gear.tier(s.id) >= 1)
	return not mine.is_empty() and not mine.any(func(s: ItemStack) -> bool: return Element.of(s.id) == Element.EARTH)


## What bag `inv` wants the most for the leader: the potions, then armour (&"": it has both).
static func lacks(inv: Inventory, herbs: int = 0) -> StringName:
	if inv.count_of(&"potion_healing") < LEADER_POTIONS:
		return &"potion_healing"
	if inv.count_of(Config.HERBALIST_MATERIAL_ITEM) < herbs:
		return Config.HERBALIST_MATERIAL_ITEM
	return &"armor_t1" if inv.armor == null else &""


static func herbs_for(class_id: String) -> int:
	return LEADER_HERBS if class_id == Farming.HERB_CLASS else 0


## loop 12-23: the boss's relic lies on the ground, its winner's bag being full.
static func relic_step(inv: Inventory) -> PackedStringArray:
	return PackedStringArray(["", NamesKo.NEXT_RELIC_LIES if inv.free_slots() > 0 else NamesKo.NEXT_RELIC_LIES_FULL])


## How many planks the workbench saws at once (Config.STATION_RECIPES).
static var _log_makes: int = _planks_a_log()


static func _planks_a_log() -> int:
	for r: Crafting.Recipe in Crafting.recipes_for(Crafting.WORKBENCH):
		if r.output == &"planks":
			return maxi(r.out_count, 1)
	return 1


## loop 12-23: what to do next for station item `what` (the anvil, the relic bench): its first input that is short (the ore first, or the ore
## its ingot is smelted from), else make it. A recipe whose inputs were never in the bag has no row at its bench (Crafting.shown_recipes), so
## the line is the one place that names them. Each is counted with the chests (`stores`) of the station that uses it up: the ore where it is smelted.
## `digger`: as next_step's. Who has no pickaxe is sent to the merchant for the copper too.
## What the merchant alone has and has no more of (`errand`, which is told what is asked for) waits while the rest is seen to.
static func station_step(what: StringName, inv: Inventory, miner: bool, stores: Dictionary[StringName, Array] = {}, digger: bool = true,
		errand: Errand = null) -> String:
	var waits: String = ""
	var waits_for: StringName = &""
	for id: StringName in [&"ore_iron", &"ingot_copper", &"ingot_iron", Config.MINED_ROCK_ITEM, &"planks"] as Array[StringName]:
		var ing: Crafting.Ingredient = station_input(what, id, false)
		var have: int = count_with(stores, what, inv, ing) if ing != null else 0
		if ing == null or have >= ing.count or made_beside(stores, what, inv, ing):
			continue
		var smelted: Crafting.Ingredient = station_input(id, &"ore_copper" if id == &"ingot_copper" else &"ore_iron", false)
		if what == Crafting.ANVIL and id == &"ore_iron":
			var line: String = NamesKo.next_anvil(have, ing.count, miner, digger, errand.iron_way() if errand != null and miner else "")
			if errand != null and miner:
				errand.offer(id, ing.count - have)
			if errand != null and not miner:
				errand.ask(id, digger)
				if errand.must_wait():
					waits = line
					waits_for = id
					errand.wants = &""
					continue
			return line
		if smelted != null:
			var ore: int = count_with(stores, id, inv, smelted)
			var short: int = (ing.count - have) * smelted.count
			if ore >= short:
				return NamesKo.next_input(NamesKo.NEXT_INPUT_SMELT, what, NamesKo.item(id), have, ing.count)
			var from: String = NamesKo.ORE_IRON_MINER if miner else NamesKo.ORE_IRON if digger else NamesKo.ORE_SHOP
			var bought: StringName = &"ore_iron" if not miner and not digger else &""
			if id == &"ingot_copper":
				from = NamesKo.ORE_ANYONE if Mining.has_pick(inv) else NamesKo.ORE_SHOP
				bought = &"" if Mining.has_pick(inv) else &"ore_copper"
			var line: String = NamesKo.next_input(NamesKo.NEXT_INPUT_ORE, what, NamesKo.ingredient(smelted), ore, short, from)
			if errand != null and not bought.is_empty():
				errand.ask(bought, false)
				if errand.must_wait():
					waits = line
					waits_for = bought
					errand.wants = &""
					continue
			return line
		var log: Crafting.Ingredient = station_input(id, &"log", false)
		if id == &"planks" and log != null:
			var logs: int = ceili(float(ing.count - have) / _log_makes) * log.count
			var cut: int = count_with(stores, id, inv, log)
			if cut < logs:
				return NamesKo.next_input(NamesKo.NEXT_INPUT, what, NamesKo.ingredient(log), cut, logs)
		return NamesKo.next_input(NamesKo.NEXT_INPUT_PLANKS if id == &"planks" else NamesKo.NEXT_INPUT, what, NamesKo.ingredient(ing), have, ing.count)
	if not waits.is_empty():
		errand.ask(waits_for, false)
		return waits
	return NamesKo.NEXT_MAKE_ANVIL if what == Crafting.ANVIL else NamesKo.NEXT_RELIC_BENCH


## What the row under the next step's line says of the thing it asks for: the money, the merchant's stock and the bag it was dropped with, as this
## machine knows them now (_errand); and where the first dungeon is, for the line itself.
class Errand:
	extends RefCounted
	## In the bag; and what the merchant gives today for the fields' things in it (sells_for), for a tree's logs (0: no axe) and for one herb. Those
	## four and `back_in` are looked up for the row alone (Main._errand_hint).
	var money: int = 0
	var goods: int = 0
	var tree: int = 0
	var herb: int = 0
	## His stock (null: not known here, taken as full) and the minutes till it comes back (-1: not known).
	var shop: Shop = null
	var back_in: int = -1
	## Ore in the bag the player dropped: where that lies.
	var fell: Dictionary[StringName, String] = {}
	## Whether he is on the surface, and on which side of him the dungeon's way in lies there (NamesKo.COMPASS; "": it is on his screen).
	var up: bool = true
	var way: String = ""
	## Down in the first dungeon: on which side of him its leader's room lies ("": he has been in it).
	var deep: String = ""
	## Down there too: on which side of him the iron is that lies nearest to its stairs. Asked for by the miner's line alone, for it is looked for.
	var iron: Callable = Callable()
	## What the line asks for that the merchant has (&"": nothing of his), and whether it can be done without him or without it.
	var wants: StringName = &""
	var others: bool = false
	var besides: bool = false  # offer: the line does not name the merchant, so the row does
	## The leader before the anvil, while its iron is out: he was sent before (`sent`), and is now (`goes`).
	var sent: bool = false
	var goes: bool = false
	## The healing herbs he is to go to the leader with (herbs_for), and what the row says of a thing that is not bought (by turns with `wants`, if both are).
	var herbs: int = 0
	var herbs_had: bool = false  # once he had them all: neither line nor row speaks of them again (docs/design/life-first.md, ○)
	var tells: String = ""
	var brews: bool = false  # herbs for a healing potion in the bag: not a word of selling them
	var silver: StringName = &""  # the piece of silver he never had of yet (silver_wanted)
	var silver_in: Dictionary[StringName, Array] = {}  # the chests his silver may lie in (chests_by_station; none in a session)
	var met: bool = false  # he has been in the leader's room with him up (Main._leader_met)
	var why: bool = false  # the row says by turns what the leader is to be beaten for (Main._row_under)
	var aside: bool = false  # under this line the row may speak of what it does not ask for, if it has nothing else to say (Main._aside)
	## While the merchant's potions are out, or once he has them (`ready`): the row on how he who has no armour comes by it (coat_row; "": he has some, or nothing
	## towards it).
	var coat: String = ""
	var ready: bool = false  # to the leader, and nothing of the merchant's asked for: he is up, with his potions
	var in_turn: String = ""  # what the row says next, when it says two things by turns (Main._errand_hint): their plate is as wide as the wider needs

	## The side the miner's line names: up here the dungeon's, down there the iron's.
	func iron_way() -> String:
		if not iron.is_valid():
			return way
		var side: String = iron.call()
		return side

	func ask(id: StringName, p_others: bool) -> void:
		wants = id if Shop.offer_of(id) != null else &""
		others = p_others
		besides = false

	## The merchant has all `n` of `id` that are short: the row tells of him besides the way to it the line names. PROVISIONAL (○): so the miner,
	## who has no money yet when the anvil's iron comes up, need not go down for it without a weapon: those wounds bring him down later.
	func offer(id: StringName, n: int) -> void:
		if up and (shop == null or shop.left_of(id) >= n):
			ask(id, true)
			besides = true

	## The row has nothing to say, or what he can go without: the potions and the herbs for the leader.
	func advises() -> bool:
		return wants.is_empty() or wants == &"potion_healing"

	func sold_out() -> bool:
		return shop != null and not wants.is_empty() and shop.left_of(wants) <= 0

	## There is nothing to do for it now.
	func must_wait() -> bool:
		return sold_out() and not others and not fell.has(wants)

	func hint() -> String:
		var potion: bool = wants == &"potion_healing"
		if wants.is_empty() and ready and not coat.is_empty():
			return coat
		if wants.is_empty() or not up and not fell.has(wants):
			return ""
		if sold_out():
			if fell.has(wants):
				return NamesKo.HINT_FELL.format({"where": fell[wants]})
			if potion and not coat.is_empty():
				return coat
			return NamesKo.HINT_POTIONS_OUT if potion else NamesKo.HINT_OUT if others else NamesKo.hint_back_in(back_in)
		if not up:
			return ""
		var price: int = Shop.price_of(wants)
		var how: String = ""
		if money >= price:
			pass
		elif money + goods >= price and not (potion and brews):
			how = NamesKo.HOW_BAG.format({"n": goods})
		elif potion:
			how = NamesKo.HOW_WITHOUT
		elif (besides or not others) and (tree > 0 or herb > 0 and not brews):
			how = NamesKo.HOW_TREE.format({"n": tree}) if tree > 0 else NamesKo.HOW_HERB.format({"n": herb})
		if potion:
			return NamesKo.HINT_POTIONS.format({"how": NamesKo.HOW_PRICE.format({"price": price}) if how.is_empty() else how})
		return (NamesKo.HINT_BUY if how.is_empty() else NamesKo.HINT_BESIDES if besides else NamesKo.HINT_SHORT).format({"price": price, "money": money, "how": how})


## The ores the merchant is the only one to have for who does not dig.
const FELL_ORES: Array[StringName] = [&"ore_iron", &"ore_copper"]
## The bag the player last dropped with such ore in it (map -1: none), which, and what of them he had when last seen on his feet.
var _fell_map: int = -1
var _fell_cell: Vector2i = Vector2i.ZERO
var _fell_ores: Array[StringName] = []
var _ores_held: Dictionary[StringName, int] = {}
## PROVISIONAL (not in the docs): what the screen shows of the surface round him (tiles): so far to either side, north and south. Without a picture only
## (tests); it is as the old camera has it.
const ON_SCREEN: Vector3i = Vector3i(14, 12, 6)
var _way_in: Rect2i = Rect2i()
var _way_in_of: WorldData = null


## IMPL: what is in the bags, his own and the one he dropped, is looked through so often for the row (this runs every tick).
const ERRAND_LOOK_TICKS: int = 30
var _sent_down: bool = false
## This sitting, sent to the leader, he had all the herbs a herbalist is to go with (Errand.herbs): spent since, the line does not send him for them again.
## Those he had and sold before that do not count: he had not been told of them.
var _herbs_had: bool = false
var _fell_said: Dictionary[StringName, String] = {}
var _fell_looked: int = -ERRAND_LOOK_TICKS
var _fell_from: int = -1
var _worth: Vector3i = Vector3i.ZERO
var _worth_with: int = -1
var _worth_looked: int = -ERRAND_LOOK_TICKS


func _errand() -> Errand:
	var e: Errand = Errand.new()
	e.up = player.data.map_id == Config.MAP_SURFACE
	e.sent = _sent_down
	e.met = _leader_met
	e.herbs = herbs_for(player.class_id())
	e.herbs_had = _herbs_had
	e.shop = world_shop()  # a guest down there: as it was when he left
	if e.up:
		e.way = _way_down()
	elif current_map == Config.MAP_DUNGEON:
		e.deep = _way_to_leader()
		e.iron = _way_to_iron
	if _fell_ores.is_empty():
		_fell_looked = -ERRAND_LOOK_TICKS
		return e
	if _ticks_run - _fell_looked >= ERRAND_LOOK_TICKS or _fell_from != player.data.map_id:
		_fell_looked = _ticks_run
		_fell_from = player.data.map_id
		_fell_said = {}
		for ore: StringName in FELL_ORES:
			if _fell_with(ore, _guest()):
				var side: String = e.way + " " if not e.way.is_empty() and _fell_map == Config.MAP_DUNGEON else ""
				_fell_said[ore] = side + bag_place(player.sim_position, player.data.map_id, _fell_map, _fell_cell)
	e.fell = _fell_said
	return e


func _guest() -> bool:
	return _in_session() and net.role == NetSession.Role.CLIENT


## PROVISIONAL (not in the docs): how long the row under the line says each of two things (Errand.wants and Errand.tells) before the other.
const HINT_TURN_TICKS: int = 8 * 60


func _second_turn() -> bool:
	return _ticks_run % (2 * HINT_TURN_TICKS) >= HINT_TURN_TICKS


## The row under the line for `e`, after the line has asked: the money and what would bring more, or when the stock is back; with something else to
## tell besides, the two by turns.
func _errand_hint(e: Errand) -> String:
	if e.wants.is_empty():
		if e.tells.is_empty() and e.ready:
			_look_for_coat(e)
		return e.tells if not e.tells.is_empty() else e.hint()
	if e.sold_out():
		if e.must_wait() and not _guest():
			var ticks: int = e.shop.back_in(world_collection())
			e.back_in = ceili(ticks / (60.0 * Config.NET_TICK_RATE)) if ticks >= 0 else -1
		elif e.up and e.wants == &"potion_healing":
			_look_for_coat(e)
	elif e.up:
		_count_money(e, e.wants)
	e.brews = player.inventory.count_of(Crafting.HERB_OF[&"potion_healing"]) >= Config.POTION_HERBS
	if e.up and e.brews and e.wants == &"potion_healing":
		e.tells = _brew_row(e.wants) if _may_say_table() else e.tells
		if _standing.has(Crafting.ALCHEMY):
			return e.tells  # all it takes is there: before a word of buying
	if e.tells.is_empty():
		return e.hint()
	var second: bool = _second_turn()
	e.in_turn = e.hint() if second else e.tells
	return e.tells if second else e.hint()


func _look_for_coat(e: Errand) -> void:
	_count_money(e, &"armor_t1")
	var iron: String = NamesKo.ORE_IRON_MINER if player.class_id() == Mining.MINER_CLASS else NamesKo.ORE_IRON if _digger_about() else NamesKo.ORE_SHOP
	e.coat = coat_row(player.inventory, _station_chests, e.shop != null and e.shop.left_of(&"armor_t1") > 0, e.money, e.goods, iron)


## Into `e`: his money, and if it does not pay for `item`, what would bring more.
func _count_money(e: Errand, item: StringName) -> void:
	var inv: Inventory = player.inventory
	e.money = Shop.money_in(inv)
	if e.money >= Shop.price_of(item):
		return
	if _ticks_run - _worth_looked >= ERRAND_LOOK_TICKS or _worth_with != e.money:
		_worth_looked = _ticks_run
		_worth_with = e.money
		_worth = Vector3i(sells_for(inv, sale_day(), e.herbs if e.ready or e.wants == &"potion_healing" else 0), 0, mini(Shop.pays_for(&"wild_healing"), Shop.still_buys(&"wild_healing", sale_day())))
		if range(inv.size()).any(func(i: int) -> bool: return inv.stack_at(i) != null and Gear.base(inv.stack_at(i).id) == Forest.AXE):
			_worth.y = mini(Config.TREE_LOGS * Shop.pays_for(&"log"), Shop.still_buys(&"log", sale_day()))
	e.goods = _worth.x
	e.tree = _worth.y
	e.herb = _worth.z


## How who has no armour comes by the iron one with what he has now, the nearest way first: the anvil, the merchant (`sold`: he has it), what the bag brings, or
## what of it is short yet ("": he wears or carries some, or has nothing at all towards it). An ore counts as its ingot, the same anvil smelts it; it is the
## ore that is named, and where it comes from (iron: `iron_from`), as on the line for a station: of an ingot nobody knew whether it is bought, dug or made.
## docs/design/life-days.md, ○: of five bots that had not beaten the leader four had none on the third day, while the row told them to go without.
static func coat_row(inv: Inventory, stores: Dictionary[StringName, Array], sold: bool, money: int, goods: int, iron_from: String = NamesKo.ORE_SHOP) -> String:
	var top: int = Gear.part_of(&"armor_t1")
	if Gear.all_of(inv).any(func(s: ItemStack) -> bool: return s != null and Gear.part_of(s.id) == top):
		return ""
	var any: bool = false
	var short: String = ""
	for ing: Crafting.Ingredient in Crafting.recipe(&"armor_t1").inputs:
		var ore: Crafting.Ingredient = Crafting.recipe(ing.item).inputs[0]
		var have: int = count_with(stores, &"armor_t1", inv, ing) + count_with(stores, ing.item, inv, ore)
		any = any or have > 0
		if have < ing.count and short.is_empty():
			var from: String = iron_from if ing.item == &"ingot_iron" else NamesKo.ORE_ANYONE if Mining.has_pick(inv) else NamesKo.ORE_SHOP
			short = NamesKo.next_input(NamesKo.NEXT_INPUT_ORE, &"armor_t1", NamesKo.ingredient(ore), have, ing.count, from)
	if short.is_empty():
		return NamesKo.HINT_COAT.format({"how": NamesKo.HOW_ANVIL})
	var price: int = Shop.price_of(&"armor_t1")
	if sold and money + goods >= price:
		return NamesKo.HINT_COAT.format({"how": NamesKo.ore_bought(&"armor_t1") if money >= price else NamesKo.HOW_BAG.format({"n": goods})})
	return short if any else ""


## On which side of the player the first dungeon's way in lies ("": on his screen, or there is none).
func _way_down() -> String:
	if _way_in_of != player.data:
		_way_in_of = player.data
		_way_in = SurfaceGen.entrance_rect(player.data)
	if not _way_in.has_area():
		return ""
	var at: Vector2 = Vector2(_way_in.get_center()) * Config.TILE
	return "" if _pictured(at) else NamesKo.side(Procession.compass(at - player.sim_position))


## Whether `at` (px) is on the local player's screen.
func _pictured(at: Vector2) -> bool:
	var way: Vector2 = (at - player.sim_position) / Config.TILE
	return View3D.pictured(at) if View3D.live != null else absf(way.x) <= ON_SCREEN.x and way.y >= -ON_SCREEN.y and way.y <= ON_SCREEN.z


## The player has stood in the leader's room and is still by it: he needs no telling. Till then, the side it lay on last. That its corner is on his
## screen is not enough: from 13 tiles off he sees one more dark room, and nobody in it.
var _leader_seen: bool = false
## PROVISIONAL: so many tiles off the room the line says its side again. Who ran from him, or comes back down after a fall, has lost it.
const SIDE_AGAIN: int = 12
var _leader_side: int = -1
## PROVISIONAL: a side once told stays till the room lies this far (radians) past its edge, or a winding way would change the word at every bend.
const SIDE_KEPT: float = 0.15


## On which side of the player the leader's room lies ("": he is in it or has just been, or there is none). Neither how far nor which room: he is to look for it.
func _way_to_leader() -> String:
	var f: BossFight = boss_fight()
	if f == null or f.room == null or not f.room.has_room():
		return ""
	if f.room.holds(player.sim_position):
		_leader_seen = true
	elif _leader_seen and not f.room.floor_px().grow(SIDE_AGAIN * Config.TILE).has_point(player.sim_position):
		_leader_seen = false
		_leader_side = -1
	if _leader_seen:
		return ""
	_leader_side = _side_of(f.room.home_tile, _leader_side)
	return NamesKo.side(_leader_side)


## On which side of the player tile `c` lies, `told` (-1: none) having been said last.
func _side_of(c: Vector2i, told: int) -> int:
	var way: Vector2 = Vector2(c) + Vector2(0.5, 0.5) - player.sim_position / Config.TILE
	return told if told >= 0 and absf(angle_difference(told * PI / 4.0, way.angle())) <= PI / 8.0 + SIDE_KEPT else Procession.compass(way)


## The iron the miner's line tells of (Walls.NO_CELL: none), the dungeon that is of, and the side told last.
var _iron: Vector2i = Walls.NO_CELL
var _iron_of: WorldData = null
var _iron_side: int = -1


## On which side of the player the iron lies that is nearest to the first dungeon's stairs, till it is mined; then the next ("": there is none to walk to).
## From the stairs and not from him: there the fewest foes are (Config.WIDE_SPAWN_ARRIVAL_MIN_TILES), and it stays the same one while he looks for it.
func _way_to_iron() -> String:
	if _iron_of != player.data or _iron != Walls.NO_CELL and Walls.ore_at(player.data, _iron) != Walls.ORE_IRON:
		_iron_of = player.data
		_iron = Mining.nearest(player.data, Walls.ORE_IRON)
		_iron_side = -1
	if _iron == Walls.NO_CELL:
		return ""
	_iron_side = _side_of(_iron, _iron_side)
	return NamesKo.side(_iron_side)


## The player is up again: the bag he dropped (_bag_map), if ore he had before is gone with it. An older one with ore is kept in mind till then.
func _mind_bag() -> void:
	if _bag_map < 0:
		return
	var gone: Array[StringName] = FELL_ORES.filter(func(ore: StringName) -> bool: return _ores_held.get(ore, 0) > player.inventory.count_of(ore))
	if not gone.is_empty():
		_fell_map = _bag_map
		_fell_cell = _bag_cell
		_fell_looked = -ERRAND_LOOK_TICKS
		_fell_ores = gone


## Whether ore `ore` still lies in that bag. A `guest` sees only the map he is on: of another he believes what he knew last.
func _fell_with(ore: StringName, guest: bool) -> bool:
	if _fell_map < 0 or not _fell_ores.has(ore):
		return false
	var there: GameWorld = worlds.get(_fell_map, null)
	var d: WorldData = player.data if _fell_map == player.data.map_id else there.data if there != null and not guest else null
	if d != null and not d.drops.values().any(func(drop: WorldData.Drop) -> bool: return drop.item == ore and drop.pos / Config.TILE == _fell_cell):
		_fell_ores.erase(ore)
		return false
	return true


## loop 12-23: whether boss relic `relic`, which the bag does not hold, lies on the ground of a map this machine has (a session: the one it is
## on, and of the others what the host says: NetSession.relic_at), while the tier it raises is still to be raised. The first time it is seen there the HUD says so once.
func _relic_lies(inv: Inventory, progress: WorldProgress, relic: StringName) -> bool:
	var boss: int = WorldProgress.RELICS.find(relic)
	if progress == null or not progress.is_down(boss) or progress.altar_tier > WorldProgress.RELIC_FROM[boss] or inv.count_of(relic) > 0:
		return false
	for d: WorldData in _maps_known():
		for drop: WorldData.Drop in d.drops.values():
			if drop.item == relic:
				if not _relic_told.has(relic) and inv.free_slots() == 0 and d == player.data:
					_relic_told[relic] = true
					hud.note(NamesKo.RELIC_FELL, Config.NOTE_GOAL_MS)
				return true
	return net.relic_at(relic) & WorldProgress.RELIC_LIES != 0


## The station kinds the first hour's steps ask for that stand nowhere in this world and are not in the bag: a character who made them in another
## world makes them here again (the line sent it to a relic bench that did not exist). One put in a chest or lying on the ground is not gone. While the
## surface is not to be seen (a session's dungeon) what was gone up there stays so. Looked up anew every STATIONS_LOOK_TICKS.
const STATIONS_LOOK_TICKS: int = 30
var _gone: Array[StringName] = []
## Those that stand on the maps looked at.
var _standing: Array[StringName] = []
var _station_chests: Dictionary[StringName, Array] = {}  # chests_by_station, as last looked at: the chests themselves, so what is in them is as of now
var _surface_known: bool = false
var _gone_at: int = -STATIONS_LOOK_TICKS
var _relic_stands: bool = false  # a relic bench stands on the surface, as last seen up there
var _circle_stands: bool = false  # and a magic circle there, or on a map he sees now
var _stored_is: bool = false  # _relic_stored's last look before the boss is down
var _stored_what: StringName = &""
var _stored_at: int = -STATIONS_LOOK_TICKS
var _gone_held: int = 0


## `gone` (_stations_gone), and the anvil and the relic bench where they are only in the bag.
func _not_standing(gone: Array[StringName]) -> Array[StringName]:
	var out: Array[StringName] = gone.duplicate()
	if not _surface_known:
		return out  # a guest in a dungeon: one may stand up there
	for kind: StringName in [Crafting.ANVIL, Crafting.RELIC] as Array[StringName]:
		if not out.has(kind) and not _standing.has(kind) and player.inventory.count_of(Crafting.station_icon(kind)) > 0:
			out.append(kind)
	return out


func _stations_gone() -> Array[StringName]:
	var held: int = 0
	for value: int in Crafting.STATION_OF:
		held += player.inventory.count_of(Crafting.station_icon(Crafting.STATION_OF[value]))
	if absi(_ticks_run - _gone_at) < STATIONS_LOOK_TICKS and held == _gone_held:
		return _gone  # looked at again at once when one was made or put down
	_gone_held = held
	_gone_at = _ticks_run
	var maps: Array[WorldData] = _maps_known()
	var above: bool = maps.any(func(d: WorldData) -> bool: return d.map_id == Config.MAP_SURFACE)
	var now: Array[StringName] = []
	for value: int in Crafting.STATION_OF:
		var kind: StringName = Crafting.STATION_OF[value]
		var icon: StringName = Crafting.station_icon(kind)
		if [Crafting.WORKBENCH, Crafting.ANVIL, Crafting.RELIC].has(kind) and (above or _gone.has(kind)) and player.inventory.count_of(icon) == 0 \
				and not maps.any(func(d: WorldData) -> bool: return d.layers[WorldData.Layer.PLACEABLE].has(value) or _lies_or_stored(d, icon)):
			now.append(kind)
	_gone = now
	_surface_known = above
	if above:
		hud.relic_bench = not now.has(Crafting.RELIC)  # in a session's dungeon: as it was up there
		hud.anvil = not now.has(Crafting.ANVIL)
	_standing = []
	for value: int in Crafting.STATION_OF:
		if maps.any(func(d: WorldData) -> bool: return d.layers[WorldData.Layer.PLACEABLE].has(value)):
			_standing.append(Crafting.STATION_OF[value])
	_circle_stands = _standing.has(Crafting.CIRCLE) or not above and _circle_stands
	if above:
		_relic_stands = _standing.has(Crafting.RELIC)
		_station_chests = chests_by_station(maps)  # in a session's dungeon: those seen up there
	return _gone


## For the stations the guide's things are made at, the chests each one standing on `maps` takes from and the other stations beside it (Crafting.chests_near):
## kind -> one list a station, those with none left out.
static func chests_by_station(maps: Array[WorldData]) -> Dictionary[StringName, Array]:
	var out: Dictionary[StringName, Array] = {}
	for d: WorldData in maps:
		for value: int in Crafting.STATION_OF:
			var at: Crafting.StationAt = Crafting.StationAt.new()
			at.kind = Crafting.STATION_OF[value]
			at.map = d.map_id
			if at.kind != Crafting.WORKBENCH and at.kind != Crafting.ANVIL:
				continue
			var i: int = d.layers[WorldData.Layer.PLACEABLE].find(value)
			while i >= 0:
				var c: Vector2i = Vector2i(i % d.size.x, i / d.size.x)
				at.rect = d.footprint_at(c)
				if at.rect.position == c:  # once a footprint
					var near: Array[WorldData.Chest] = Crafting.chests_near(d, at)
					if not near.is_empty():
						if not out.has(at.kind):
							out[at.kind] = []
						out[at.kind].append(near)
				i = d.layers[WorldData.Layer.PLACEABLE].find(value, i + 1)
	return out


## Whether item `id` lies on map `d` or in a storage chest there.
static func _lies_or_stored(d: WorldData, id: StringName) -> bool:
	for drop: WorldData.Drop in d.drops.values():
		if drop.item == id:
			return true
	for chest: WorldData.Chest in d.chests.values():
		for st: ItemStack in chest.slots:
			if st != null and st.id == id:
				return true
	return false


## The maps this machine has the present state of, the player's first (a session: the one it is on alone).
func _maps_known() -> Array[WorldData]:
	var maps: Array[WorldData] = [player.data]
	if not _in_session():
		for w: GameWorld in worlds.values():
			if w.data != null and w.data != player.data:
				maps.append(w.data)
	return maps


## Whether boss relic `relic`, which the bag does not hold, lies in a storage chest of a map (as _relic_lies), while the altar is below the tier
## it raises. Without this the next step's line went blank for as long as the relic was put away.
func _relic_stored(inv: Inventory, progress: WorldProgress, relic: StringName) -> bool:
	var boss: int = WorldProgress.RELICS.find(relic)
	if progress == null or progress.altar_tier > WorldProgress.RELIC_FROM[boss] or inv.count_of(relic) > 0:
		_stored_what = &""  # looked for again as soon as it is out of the bag
		return false
	if not progress.is_down(boss):
		# Only one brought from another world (R56) can be there: the chests are looked through now and then.
		if absi(_ticks_run - _stored_at) >= STATIONS_LOOK_TICKS or relic != _stored_what:
			_stored_at = _ticks_run
			_stored_what = relic
			_stored_is = _in_a_chest(relic)
		return _stored_is
	return _in_a_chest(relic)


func _in_a_chest(relic: StringName) -> bool:
	return net.relic_at(relic) & WorldProgress.RELIC_STORED != 0 \
		or _maps_known().any(func(d: WorldData) -> bool: return WorldProgress.in_a_chest(d, relic))


## The way to dungeon `map`'s way down (tiles; as _note_opened says it) from where the player stands, or for who is below from the altar. Looked up again as
## that place changes; the side once told stays as _way_to_leader's does.
func _way_down_to(map: int) -> Vector2i:
	if world == null or world.data == null:
		return Vector2i.ZERO
	var from: Vector2i
	if player != null and player.data == world.data:
		from = Vector2i((player.sim_position / Config.TILE).floor())
	else:
		var altar: Rect2i = world.last_altar_rect
		if not altar.has_area():  # carried by someone when this machine got the surface: from its home, or the map's middle
			altar = Village.altar_home(world.data) if Village.present(world.data) else Rect2i(world.data.size / 2, Vector2i.ONE)
		from = altar.get_center()
	var last: Vector2i = _ways_told.get(map, Vector2i.ZERO)
	if not _ways_from.has(map) or _ways_from[map] != from:
		_ways_from[map] = from
		var way_in: Rect2i = SurfaceGen.way_to(world.data, map)
		var way: Vector2i = way_in.get_center() - from if way_in.has_area() else Vector2i.ZERO
		var told: float = Procession.compass(last) * PI / 4.0
		if last == Vector2i.ZERO or way == Vector2i.ZERO or NamesKo.is_near2(way) != NamesKo.is_near2(last) \
				or absf(angle_difference(told, Vector2(way).angle())) > PI / 8.0 + SIDE_KEPT:
			last = way
			_ways_told[map] = way
	return last


func _entrance2_way() -> Vector2i:
	return _way_down_to(Config.MAP_DUNGEON2)


## playtest2 dungeon1-2: the input holding item `item` of the station recipe that makes `output` (Config.STATION_RECIPES); none: one of
## `item` (`or_one`) or null.
## The guide's line asks every tick: what the table says is looked up once.
static func station_input(output: StringName, item: StringName, or_one: bool = true) -> Crafting.Ingredient:
	var key: Array[StringName] = [output, item]
	if not _station_inputs.has(key):
		_station_inputs[key] = _find_station_input(output, item)
	var found: Crafting.Ingredient = _station_inputs[key]
	return found if found != null or not or_one else Crafting.Ingredient.new(item, 1)


static var _station_inputs: Dictionary[Array, Crafting.Ingredient] = {}


static func _find_station_input(output: StringName, item: StringName) -> Crafting.Ingredient:
	for kind: StringName in Crafting.STATION_ICON:
		for r: Crafting.Recipe in Crafting.recipes_for(kind):
			if r.output != output:
				continue
			for ing: Crafting.Ingredient in r.inputs:
				if ing.items().has(item):
					return ing
	return null


## The first input of the hand recipe that makes `output` (Config.STATION_RECIPES / BUILD_RECIPES).
static func hand_input(output: StringName) -> Crafting.Ingredient:
	for r: Crafting.Recipe in Crafting.recipes_for(Crafting.HAND):
		if r.output == output and not r.inputs.is_empty():
			return r.inputs[0]
	return Crafting.Ingredient.new(output, 1)


## How many of input `ing`'s items bag `inv` holds, together (any grade).
static func count_any(inv: Inventory, ing: Crafting.Ingredient) -> int:
	var n: int = 0
	for id: StringName in ing.items():
		n += inv.count_of(id)
	return n


## count_any, and what the chests beside a station that makes `output` hold of `ing` (`stores`: chests_by_station; the one station that has the
## most: a craft takes from one's). Only of what the bag has held: before that the station lists no row for it (Crafting.unlocked).
static func count_with(stores: Dictionary[StringName, Array], output: StringName, inv: Inventory, ing: Crafting.Ingredient) -> int:
	var stored: int = 0
	var r: Crafting.Recipe = Crafting.recipe(output) if not stores.is_empty() and ing.items().any(func(id: StringName) -> bool: return Crafting.knows(inv, id)) else null
	if r != null and stores.has(r.station):
		for near: Array[WorldData.Chest] in stores[r.station]:
			stored = maxi(stored, Crafting.chests_have(ing, near))
	return count_any(inv, ing) + stored


## Whether what is short of `ing` for `output` is made in the same go at another station that stands beside the one `output` is made at (`stores`:
## chests_by_station; Crafting.Beside): the line says to make the thing there, as its window does.
static func made_beside(stores: Dictionary[StringName, Array], output: StringName, inv: Inventory, ing: Crafting.Ingredient) -> bool:
	var r: Crafting.Recipe = Crafting.recipe(output) if not stores.is_empty() else null
	if r == null or not stores.has(r.station):
		return false
	for near: Array[WorldData.Chest] in stores[r.station]:
		var by: Crafting.Recipe = Crafting.made_here(r, ing, near)
		if by != null and by.station != r.station and not Crafting.held_up_by(r, inv, near).has(ing):
			return true
	return false


## playtest start-1: a hand recipe the bag's things just unlocked says so once (a loaded character and a guest know their own: FreshRows.look). Those of
## the stations wait there: beside one the prompt counts them, and its window marks them. But the circle, which a first crystal brings: nothing else says
## what that is for before he looks at its card (docs/design/gear.md).
const CIRCLE_ROW: StringName = &"magic_circle"
func _note_new_recipes(inv: Inventory) -> void:
	var fresh: Array[Crafting.Recipe] = fresh_rows.look(inv, player.class_id())
	if fresh.is_empty():
		return
	if crafting_open():
		hud.crafting.came(fresh)
	var rows: Array[Crafting.Recipe] = fresh.filter(func(r: Crafting.Recipe) -> bool: return r.station == Crafting.HAND or r.id == CIRCLE_ROW)
	if not rows.is_empty():
		hud.note_while(_recipe_words.bind(rows, rows.filter(func(r: Crafting.Recipe) -> bool: return not inv.has_seen(r.output))))


## The note on `rows`, once what came with them is read: the first log finishes an errand and turns the next step's line, all at once. "": he has made one of
## `new` (those he had never had) meanwhile, so he has found them.
func _recipe_words(rows: Array[Crafting.Recipe], new: Array[Crafting.Recipe]) -> String:
	if new.any(func(r: Crafting.Recipe) -> bool: return player.inventory.has_seen(r.output)):
		return ""
	var its: PackedStringArray = []
	for r: Crafting.Recipe in rows:
		its.append(NamesKo.recipe_label(r) if r.station == Crafting.HAND else NamesKo.AT_STATION % [NamesKo.recipe_label(r), NamesKo.station(r.station)])
	return NamesKo.NEW_RECIPE % " · ".join(its)


## The prompt beside station `at`. The relic bench's says so while a vow of the day is there to be taken, till he has had its window open that day (docs/design/gear-late.md
## "오늘의 차림": nothing else told of it): where it is taken, and no note of its own. Looked for as often as the row's own word (ERRAND_LOOK_TICKS).
var _day_open: String = ""
var _day_there: bool = false
var _day_looked: int = -ERRAND_LOOK_TICKS


func _prompt_at(at: Crafting.StationAt, p: Player) -> String:
	if at.kind == Crafting.RELIC and p == player and fresh_rows.count(at.kind) == 0:
		if absi(_ticks_run - _day_looked) >= ERRAND_LOOK_TICKS:
			_day_looked = _ticks_run
			_day_there = _day_open != _vow_day() and not (Vow.of_day(vow.taken) and vow.world == _vow_world()) and not _day_vow(_craft_chests(at)).is_empty()
		if _day_there:
			return NamesKo.station_prompt(at.kind, 0, 0, true)
	return _station_prompt(at.kind, p)


func _station_prompt(kind: StringName, p: Player) -> String:
	return NamesKo.station_prompt(kind, Gear.to_repair(p.inventory), fresh_rows.count(kind) if p == player else 0)


## playtest night-6: where the bag that fell on map `map` at `cell` lies from feet `feet` on the surface (the respawn's): a way and tiles, or
## the map it is on.
static func bag_words(feet: Vector2, map: int, cell: Vector2i) -> String:
	if map != Config.MAP_SURFACE:
		return NamesKo.bag_dropped(-1, 0, map)
	var d: Vector2 = Vector2(cell) * Config.TILE + Vector2.ONE * (Config.TILE / 2.0) - feet
	var way: int = posmod(roundi(d.angle() / (PI / 4.0)), NamesKo.COMPASS.size())
	return NamesKo.bag_dropped(way, roundi(d.length() / Config.TILE))


## The same in the next step's line, for a player on map `here`.
static func bag_place(feet: Vector2, here: int, map: int, cell: Vector2i) -> String:
	if map != here:
		return NamesKo.bag_where(-1, 0, map)
	var d: Vector2 = (Vector2(cell) + Vector2.ONE / 2.0) * Config.TILE - feet
	return NamesKo.bag_where(posmod(roundi(d.angle() / (PI / 4.0)), NamesKo.COMPASS.size()), roundi(d.length() / Config.TILE), map)


## playtest dungeon1-1: a dungeon reached the first time with no torch in the bag says it is dark and who sells them (once a map).
func _note_dark(map: int) -> void:
	if map == Config.MAP_SURFACE or _dark_noted.has(map) or hud == null or player == null:
		return
	if player.inventory.count_of(&"torch") > 0:
		return
	_dark_noted[map] = true
	hud.note(NamesKo.DARK_FIRST)


## playtest night-13: the rare zone entered the first time this game says what it is.
func _check_rare_zone() -> void:
	if _zone_noted or player.data.map_id != Config.MAP_SURFACE or not player.vitals.alive():
		return
	var z: RareZone = player.data.rare_zone
	if z != null and z.radius > 0 and z.holds(player.sim_position):
		_zone_noted = true
		hud.note(NamesKo.rare_zone())


## The day and world it was last looked up for whether heretics are among the corrupted (_note_mixed).
var _mixed_told: Array[int] = []


## ● R124 (MixedDay): once a day who is in the second dungeon besides those who live there, by the way down to it, or down there who did not hear it above.
func _note_mixed() -> void:
	var p: WorldProgress = world_progress()
	if p == null or net.role == NetSession.Role.CLIENT and (net.client == null or net.client.hour == null):
		return  # a guest does not know the day yet
	var today: Array[int] = [world.data.world_seed, p.day]
	if _mixed_told == today:
		return
	var kind: StringName = CliOptions.current().test_mixed
	if kind == &"":
		kind = MixedDay.kind_on(world.data.world_seed, p.day)
	if kind != &"" and current_map != Config.MAP_DUNGEON2 and not (current_map == Config.MAP_SURFACE and MixedDay.by_the_way(world.data, player.sim_position)):
		return
	_mixed_told = today
	if kind != &"":
		HereticArt.warm([kind])  # a guest never drew one down there
		hud.note(NamesKo.MIXED[kind], Config.NOTE_GOAL_MS)


## The day and world it was last looked up for who is the most of the first dungeon's (_note_pair).
var _pair_told: Array[int] = []


## DayPair: once a day who most of those in the first dungeon are, by the way down to it, or down there who did not hear it above.
func _note_pair() -> void:
	var p: WorldProgress = world_progress()
	if p == null or net.role == NetSession.Role.CLIENT and (net.client == null or net.client.hour == null):
		return  # a guest does not know the day yet
	var today: Array[int] = [world.data.world_seed, p.day]
	if _pair_told == today or current_map != Config.MAP_DUNGEON and not (current_map == Config.MAP_SURFACE and DayPair.by_the_way(world.data, player.sim_position)):
		return
	_pair_told = today
	var pair: StringName = CliOptions.current().test_pair
	if pair == &"":
		pair = DayPair.on(world.data.world_seed, p.day)
	if pair != &"":
		hud.note(NamesKo.PAIRS[pair], Config.NOTE_GOAL_MS)


## playtest together-2: another player on this map going down (or found down) is said to everyone here, wherever on the map he lies (offline
## the --test-ally players; in a session the members this machine has on its map, their vitals from the host's states).
func _note_friends_down() -> void:
	var now: Dictionary[int, int] = {}
	hud.friend_marks.friends.clear()
	hud.friend_marks.standing.clear()
	for o: Player in players_on(player.data.map_id):
		if o == player:
			continue
		var id: int = o.get_instance_id()
		now[id] = o.vitals.life
		if o.vitals.life == Vitals.Life.DOWN and player.vitals.alive():  # down yourself: nobody to go to
			hud.friend_marks.friends.append(o)
		elif o.vitals.alive():
			hud.friend_marks.standing.append(o)
		if o.vitals.life == Vitals.Life.DOWN and _lives_seen.get(id, Vitals.Life.ALIVE) != Vitals.Life.DOWN:
			hud.warn(NamesKo.friend_down(o.class_id(), player.vitals.alive(), Skills.raises_afar(player)))  # down yourself: only who fell
	_lives_seen = now


## The heretics about to shoot at the local player, and those that have just noticed him (ShotMarks shows those out of the picture, and they are heard).
func _note_shots() -> void:
	var a: Arena = net.bots.arena_here() if _in_session() else arenas.get(current_map, null)
	var none: Array[HereticSim] = []
	hud.shot_marks.me = player.sim_position
	hud.shot_marks.bar = Hud.bar_covers(player.inventory.hotbar_size, hud.view_size())
	hud.shot_marks.foes = ShotMarks.aiming_at(a.heretics, player.sim_position, player.data) if a != null and player.vitals.alive() else none
	var others: Array[Vector2] = []
	for o: Player in players_on(player.data.map_id):
		if o != player and o.vitals.alive():
			others.append(o.sim_position)
	hud.shot_marks.woken.step(a.heretics if a != null else none, player.data.map_id if a != null and player.vitals.alive() else -1, player.sim_position, others, hud.shot_marks.out_of_it)
	var woke: HereticSim = hud.shot_marks.woken.woke
	if woke != null and not Sfx.warning():
		Sfx.play(&"foe_wakes", woke.pos)


## M4b: after continue_offline the local player fights offline: its death, bag and respawn are Main's
## again and every map gets an offline arena (the host's heretics went with the host).
func _go_offline_combat() -> void:
	# Audit 12-11 #82: the action under way ends here. A client kept only its action, tick and cell (SessionClient.tick), not its aim, target
	# or skill: landing it offline would put a skill at the map's corner and spend its cost.
	player.action_anim = -1
	player.action_tick = 0
	for pair: Array in [[player.died, _on_died.bind(player)], [player.respawn_due, _on_respawn_due.bind(player)],
			[player.hurt, _on_hurt.bind(player)]]:
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		sig.connect(handler)
	if visit != null:
		visit.alone = true
	_asked = null  # no answer comes any more
	_call_asked = null
	hud.vow_line = ""
	_hone_asked = &""
	_served_day = 0
	_shares_stage = -1
	if world_collection() != null:
		world_collection().counts_here = true
	# M6a: offline now, so potions work (and the throw's skill key).
	player.potions_on = true
	player.heal_key_on = true
	if not player.potion_refused.is_connected(_on_potion_refused):
		player.potion_refused.connect(_on_potion_refused)
	# M5-fix: the host went while someone else carried the altar (the host itself, or another client): this world has no
	# altar and nobody here to put it down. It comes back where it last stood (GameWorld.last_altar_rect), or the nearest
	# allowed place around it (PROVISIONAL README "M5c 호스트를 잃었을 때 제단"), before the offline arena takes its light.
	if not world.data.altar_rect.has_area() and not player.carrying_altar:
		restore_altar(world, bodies_on(Config.MAP_SURFACE))
	world_progress().heard_calls = -1  # no host any more to pay for a boss's call: the bench has the row where a fight of this machine's own is
	world_progress().revision += 1
	_take_over_spread()  # 2-4a: before the arenas (the surface's hits its shrines); the clock (day_clock) goes on from the host's hour
	setup_combat()
	# M5a: and farming (the fields the host's world had, with fresh timers: Farm.setup).
	player.farming_on = true
	setup_farming()
	# M5b: and purification, moving the altar.
	player.purify_on = true
	purify_on = true
	_connect_purify(player)
	# M7a: and gear (M7c: its wear goes on from the durability the host's last inventory carried).
	player.gear_on = true
	if player.vitals.life == Vitals.Life.DOWN:
		player.down_gear = Gear.in_use(player.inventory, player.class_id())  # down as the host went: its stacks were the messages' copies
	_connect_gear(player)
	# M7b: and the trees' regrowth (building and chopping are offline Main's from now on).
	setup_forests()
	# M8a: and the merchant with his shop (the world the host sent has none in M8a: he comes down by the same rule).
	setup_shop()
	# M9a: and the skill kit. M9c: the meter and the cooldowns go on from the host's last skills message (offline from now on).
	player.skills_clock_external = false
	choice_on = net.choice_on
	_fill_choice(player)
	player.party_provider = _local_party  # audit 1211 #50: the session's reads NetMember.map_id, which nothing moves offline
	_connect_skills(player)
	# M11b: and the snare (the world's collection came with setup_combat).
	_connect_capture(player)
	# M10a: and the prayer at the altar (offline from now on). M10b: the host's prayer went with it (a part in it ends here; the zeal
	# the host's last event gave runs on from where it is).
	player.prayer_role = Prayer.Role.NONE
	setup_prayer()


## 2-4a: the host is gone: the corruption goes on from the sources as this machine has them (the surface and the small shrines the host sent,
## their HP as last heard; its spread clock and random streams start anew). A dungeon never visited is unknown: its shrine counts as standing.
func _take_over_spread() -> void:
	var o: CliOptions = save_flags if save_flags != null else CliOptions.current()
	if o.test_no_spread or world.data == null or world.data.map_id != Config.MAP_SURFACE:
		return
	var dw: GameWorld = _live_world(Config.MAP_DUNGEON)
	spread = WorldRules.make_spread(world.data, dw.data if dw != null else null, o.spread_fast)
	for src: CorruptionSpread.Source in spread.sources:
		if spread.standing(src):
			src.hp = net.client.ash_hp.get(src.rect.position, src.hp) if net.client != null else src.hp
	print("EVENSONG_SPREAD taken over %s" % spread.describe())


## --test-ally: a player of `class_id` beside the local one (no input; `down` = it starts downed). M10a: the next one stands at the
## next of ALLY_OFFSETS (the first 18 px east as in M4a), facing the local player; a second of a class is named with its number.
func add_ally(class_id: String, down: bool) -> Player:
	var a: Player = Player.new()
	var same: int = 0
	for b: Player in allies:
		if is_instance_valid(b) and b.class_id() == class_id:
			same += 1
	a.name = StringName("Ally_%s" % class_id) if same == 0 else StringName("Ally_%s_%d" % [class_id, same + 1])
	a.local_input = false
	var w: GameWorld = current_world()
	var at: Vector2 = player.sim_position + Vector2(ALLY_OFFSETS[allies.size() % ALLY_OFFSETS.size()])
	a.setup(w.data, class_id, at, RigData.facing_toward(at, player.sim_position))
	a.skills_on = true  # M9a: its meter grows (a paladin hit, an archer standing); it presses no key
	a.died.connect(_on_died.bind(a))
	a.respawn_due.connect(_on_respawn_due.bind(a))
	a.hurt.connect(_on_hurt.bind(a))
	w.entities.add_child(a)
	allies.append(a)
	if down:
		a.take_hit(Config.PLAYER_HP_MAX)
	return a


## M3a, offline: a click with a torch selected puts it on the target tile. M6a: the same for the alchemy table
## (its footprint may not cover anyone: the other players and the heretics on the map are passed along). M5a: seeds
## are planted (Farm.plant).
func _on_place_requested(slot: int, cell: Vector2i) -> void:
	if visit != null and player != null and current_map == Config.MAP_SURFACE and Building.piece_in(player.inventory, slot) == Building.LANTERN and not visit.lamps_put.has(cell):
		visit.lamps_put.append(cell)
	if _in_session() or player == null:
		return
	if not Building.piece_in(player.inventory, slot).is_empty():
		build(slot, cell)  # M7b
		return
	if farming_on and Farming.seed_kind_in(player.inventory, slot) != Farming.KIND_NONE:
		if ensure_farm(current_map):
			_apply_farm(farms[current_map], farms[current_map].plant(player.sim_position, player.class_id(), player.inventory,
				slot, cell), "plant", cell, player)
		return
	_apply_offline(WorldItems.place(current_world().data, player.sim_position, player.inventory, slot, cell, _other_bodies(),
		[] as Array[Vector2], _other_players()),
		"place", cell)


## The torch in the air (TorchThrow; one at a time: it is there before the next leaves the hand), and how many were thrown in this run.
var torch_out: TorchThrow.Flight = null
var torches_thrown: int = 0


## The torch leaves the hand for tile `cell`: looked at again, for the tile may be another since the click.
func _throw_torch(cell: Vector2i) -> void:
	var why: String = TorchThrow.refusal(player.data, player.sim_position, cell)
	if not why.is_empty():
		print("EVENSONG_ITEMS throw refused at=%d,%d: %s" % [cell.x, cell.y, why])
		say_refused(why, "use")
		return
	if not Potions.take_one(player.inventory, player.action_slot, TorchThrow.TORCH, player.action_grade):
		return
	land_torch()
	var from: Vector2 = Combat.body_point(player.sim_position)
	torch_out = TorchThrow.Flight.new(current_world(), from, cell, 0, CombatView.thrown_aside(player, from))
	torches_thrown += 1


func _step_torch() -> void:
	if torch_out != null and torch_out.step():
		land_torch()


## What this machine shows of a session's torches in the air. They are the host's (SessionHost.torches).
var torches_shown: Array[TorchThrow.Flight] = []


func _on_torch_let_go(map: int, from: Vector2, cell: Vector2i, mine: bool, late: int) -> void:
	if mine:
		torches_thrown += 1
	if map == current_map and current_world() != null and current_world().data != null:
		torches_shown.append(TorchThrow.Flight.new(current_world(), from, cell, late, CombatView.thrown_aside(player if mine else _threw_from(from), from)))


## Another's torch was let go at `from`: he who is seen there (a little behind, NetCombat), for it does not say whose it is.
func _threw_from(from: Vector2) -> Player:
	var near: float = Config.TILE
	var out: Player = null
	for p: Player in players_on(current_map):
		var off: float = Combat.body_point(p.sim_position).distance_to(from)
		if p != player and off < near:
			near = off
			out = p
	return out


func _show_torches() -> void:
	for f: TorchThrow.Flight in torches_shown.duplicate() as Array[TorchThrow.Flight]:
		if f.over():
			torches_shown.erase(f)
			f.gone()
			if is_instance_valid(f.world):
				f.world.lighting.again()  # as in land_torch


## What is in the air comes down now: it is there, or the world is written (no file may miss it).
func land_torch() -> void:
	if net != null and net.host != null and net.is_host():
		net.host.land_torches()
	if torch_out == null:
		return
	var t: TorchThrow.Flight = torch_out
	torch_out = null
	t.gone()
	if not is_instance_valid(t.world) or t.world.data == null or player == null:
		return
	var o: WorldItems.Outcome = TorchThrow.land(t.world.data, t.cell, player.sim_position, player.inventory)
	for e: EditLog.WorldEdit in o.edits:
		t.world.apply_edit(e)
	t.world.lighting.again()  # one lamp went and one came: as many as before, and the new one has not had the hour's share yet
	print("EVENSONG_ITEMS throw item=%s at=%d,%d stands=%s" % [o.item, t.cell.x, t.cell.y,
		t.world.data.get_value(WorldData.Layer.PLACEABLE, t.cell) == WorldData.PLACEABLE_TORCH])


# --- M7b: building, doors, trees (offline) ---------------------------------------------------------------

## The other bodies on the local player's map: the other players' feet and the live heretics' (what a blocking piece or station may not
## cover). M11a: the creatures' too.
func _other_bodies() -> Array[Vector2]:
	var bodies: Array[Vector2] = []
	for p: Player in players_on(current_map):
		if p != player and not p.vitals.dead():
			bodies.append(p.sim_position)
	if _in_session():
		bodies.append_array(net.bots.foe_positions())  # M7c: the heretics as this machine has them (the build ghost)
		bodies.append_array(net.bots.creature_feet())  # M11c: the creatures too
	elif arenas.has(current_map):
		for h: HereticSim in arenas[current_map].heretics:
			if h.alive():
				bodies.append(h.pos)
		for c: CreatureSim in arenas[current_map].hunted():
			if c.alive():
				bodies.append(c.pos)
		if arenas[current_map].boss != null:
			bodies.append_array(arenas[current_map].boss.feet())  # audit 2: the saint's (the leader's the rules read off the map too)
	return bodies


## M7c: the other players' feet on the local player's map (the clearance of Building.clear_of_others; offline the allies).
func _other_players() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Player in players_on(current_map):
		if p != player and not p.vitals.dead():
			out.append(p.sim_position)
	return out


## A click with the piece in hotbar slot `slot` on tile `cell` (Building.build; offline).
func build(slot: int, cell: Vector2i) -> void:
	var w: GameWorld = current_world()
	var o: WorldItems.Outcome = Building.build(w.data, player.sim_position, player.inventory, slot, cell, _other_bodies(),
		[] as Array[Vector2], _other_players())
	if not o.ok():
		print("EVENSONG_BUILD place refused at=%d,%d: %s" % [cell.x, cell.y, o.why])
		say_refused(o.why)
		return
	for e: EditLog.WorldEdit in o.edits:
		w.apply_edit(e)
	print("EVENSONG_BUILD place piece=%s cost=%d at=%d,%d map=%s" % [o.item, o.count, cell.x, cell.y, Config.MAP_NAMES[w.map_id]])


## Right-click: take the built piece on the target tile down (Building.demolish; offline. M7c: in a session a DEMOLISH request
## aimed at the target tile when its frame is built, SessionHost.attach_local_op).
func demolish() -> void:
	if player == null or not player.vitals.alive() or player.carrying_altar or player.ui_locked:
		return
	var cell: Vector2i = Aim.target_cell(player.sim_position, player.aim_sector)
	if _in_session():
		net.queue_op(request(NetProtocol.Op.DEMOLISH))
		return
	var w: GameWorld = current_world()
	var o: WorldItems.Outcome = Building.demolish(w.data, player.sim_position, player.inventory, cell, _other_bodies(),
		_other_players())
	if not o.ok():
		print("EVENSONG_BUILD demolish refused at=%d,%d: %s" % [cell.x, cell.y, o.why])
		say_refused(o.why)
		return
	for e: EditLog.WorldEdit in o.edits:
		w.apply_edit(e)
	print("EVENSONG_BUILD demolish piece=%s refund=%d at=%d,%d" % [o.item, o.count, cell.x, cell.y])


## F on a door (or its face) on tile `cell`: open or close it (Building.toggle_door; offline).
func toggle_door(cell: Vector2i) -> void:
	var w: GameWorld = current_world()
	var o: WorldItems.Outcome = Building.toggle_door(w.data, player.sim_position, cell, _other_bodies(), _other_players())
	if not o.ok():
		print("EVENSONG_BUILD door refused at=%d,%d: %s" % [cell.x, cell.y, o.why])
		say_refused(o.why)
		return
	for e: EditLog.WorldEdit in o.edits:
		w.apply_edit(e)
	print("EVENSONG_BUILD door %s at=%d,%d" % [o.item, o.edits[0].cell.x, o.edits[0].cell.y])


## A forest for every map (offline only, like the farms).
func setup_forests() -> void:
	trees_on = true
	for id: int in worlds:
		ensure_forest(id)


## Map `id`'s forest, (re)made when missing or when its world got other data (tests swap worlds).
func ensure_forest(id: int) -> bool:
	var w: GameWorld = _live_world(id)
	if not trees_on or w == null or w.data == null:
		return false
	if not forests.has(id) or forests[id].data != w.data:
		forests[id] = Forest.new(w.data)
	return true


## One forest tick on every map (stumps grow back), in map order.
func step_forests() -> void:
	if not trees_on:
		return
	var ids: Array[int] = []
	ids.assign(worlds.keys())
	ids.sort()
	for id: int in ids:
		if not ensure_forest(id):
			continue
		var w: GameWorld = worlds[id]
		for e: EditLog.WorldEdit in forests[id].step():
			w.apply_edit(e)
			print("EVENSONG_TREE regrown at=%d,%d map=%s" % [e.cell.x, e.cell.y, Config.MAP_NAMES[id]])


## The axe's landing frame for player `p` aimed at tile `target` (Forest.chop; offline).
func chop_impact(p: Player, item: StringName, target: Vector2i) -> void:
	if not ensure_forest(current_map):
		return
	var w: GameWorld = current_world()
	var r: Forest.Result = forests[current_map].chop(p.sim_position, p.inventory, item, target)
	if not r.ok():
		if r.why != Forest.WHY_NO_TREE:
			print("EVENSONG_TREE chop refused at=%d,%d: %s" % [target.x, target.y, r.why])
			if p == player:
				say_refused(r.why, "", false)
		return
	for e: EditLog.WorldEdit in r.edits:
		w.apply_edit(e)
	if r.felled:
		print("EVENSONG_TREE felled at=%d,%d who=%s %s" % [target.x, target.y, p.name, r.describe()])
	else:
		w.fixtures.shake(target)
		print("EVENSONG_TREE chop at=%d,%d hits=%d/%d" % [target.x, target.y, r.hits, Config.TREE_CHOP_HITS])


## The build ghost: the selected piece on the target tile as long as it is in the hand (not only while the mouse moves: that is where a click puts it),
## gold where it may go.
## The answer is worked out again when the tile, the piece, the world or the pieces held change, and every
## GHOST_RECHECK_TICKS (bodies move).
const GHOST_RECHECK_TICKS: int = 10
var _ghost_ticks: int = 0


func _show_build_ghost() -> void:
	if build_ghost == null:
		return
	_ghost_ticks += 1
	var st: ItemStack = player.inventory.selected_stack()
	var piece: StringName = st.id if st != null and Building.is_piece(st.id) else &""
	# playtest (craft-2): a station or the chest shows where its footprint would go too (WorldItems.place_rect_from).
	var station: int = WorldItems.placeable_in(player.inventory, player.inventory.selected) if piece.is_empty() else WorldData.PLACEABLE_NONE
	if not WorldItems.FOOTPRINT_OF.has(station):
		station = WorldData.PLACEABLE_NONE
	if (piece.is_empty() and station == WorldData.PLACEABLE_NONE) or not player.vitals.alive() \
			or player.carrying_altar or player.ui_locked or player.action_anim >= 0:
		build_ghost.hide_ghost()
		return
	var w: GameWorld = current_world()
	var cell: Vector2i = player.aim_cell
	if not piece.is_empty() and Building.built_at(w.data, cell) == [piece, cell]:  # not on the face below a wall: the next one goes there
		build_ghost.hide_ghost()  # playtest (craft-12): the piece just built there is not hidden under a red ghost
		return
	var key: Array = [cell, piece, station, w.revision, st.count, player.inventory.count_of(piece), _ghost_ticks / GHOST_RECHECK_TICKS,
		Aim.feet_cell(player.sim_position)]
	if build_ghost.visible and build_ghost.key == key:
		return
	build_ghost.key = key
	if station != WorldData.PLACEABLE_NONE:
		_show_station_ghost(w.data, station, cell)
		return
	var why: String = Building.refusal(w.data, player.sim_position, piece, cell, player.inventory.count_of(piece),
		_other_bodies(), _slots_kept(), _other_players())
	build_ghost.show_at(piece, cell, why.is_empty())


## In a session, while someone carries the altar: the feet of those who may appear round the place it left (SessionHost.carried_reserved_feet: the
## host refuses what would cover them, and the ghost was gold there).
func _slots_kept() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if _in_session() and Config.ALTAR_CARRIED_JOIN_AT_HOME and player.data == world.data and not world.data.altar_rect.has_area() \
			and world.last_altar_rect.has_area():
		out = AltarMove.slot_feet(world.last_altar_rect, world.data)
	return out


## playtest (craft-2): the build ghost of station (or chest) `station` aimed at tile `cell`: where a click puts it (WorldItems.place_rect_from),
## gold when WorldItems.place_refusal allows it (offline's bodies; a session's host decides), and the tiles that are themselves refused.
func _show_station_ghost(d: WorldData, station: int, cell: Vector2i) -> void:
	var feet: Vector2 = player.sim_position
	var rect: Rect2i = WorldItems.place_rect_from(station, cell, feet)
	var bodies: Array[Vector2] = _other_bodies()
	var why: String = WorldItems.place_refusal(d, feet, station, cell, bodies, _slots_kept(), _other_players())
	var bad: Array[Vector2i] = []
	bodies.append(feet)
	bodies.append_array(BossFight.feet_on(d))  # a living leader's tiles are red too (place_refusal reads it off the map, audit 2)
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var t: Vector2i = Vector2i(x, y)
			var stood_on: bool = false
			for b: Vector2 in bodies:
				stood_on = stood_on or Rect2(Vector2(t * Config.TILE), Vector2.ONE * Config.TILE).intersects(Movement.feet_box(b))
			if stood_on or BossFight.pillar_ground(d, t) or not WorldItems.tile_refusal(d, t, rect.size != Vector2i.ONE).is_empty():
				bad.append(t)
	build_ghost.show_station(station, rect, why.is_empty(), bad)


# --- M8a: money, the merchant and his shop (offline; M8b: the panel in sessions too) -----------------------------------

## The world's shop (one stock, its clock) and the merchant beside the altar (offline; M8b: a session's are the host's, and a
## client that loses its host and plays on alone keeps the stock its world had). Always there (PROVISIONAL README "M8a 늘 있음":
## no visiting schedule). M8b: the shop lives in the surface's WorldData (world_shop()).
func setup_shop() -> void:
	shop_on = true
	if world != null and world.data != null and world.data.shop == null:
		world.data.shop = shop if shop != null else Shop.new()
	shop = world_shop()
	_connect_shop_panel()
	settle_merchant(world)


## M8b: the world's shop (the surface's WorldData.shop: offline Main's, a session's from the host), or null.
func world_shop() -> Shop:
	return world.data.shop if world != null and world.data != null else null


## The shop panel's clicks go to shop_buy / shop_sell (offline and, M8b, in a session).
func _connect_shop_panel() -> void:
	if hud != null and not hud.shop.buy_requested.is_connected(shop_buy):
		hud.shop.buy_requested.connect(shop_buy)
		hud.shop.sell_requested.connect(shop_sell)
		hud.shop.stay_requested.connect(shop_stay)
		hud.shop.armor_kept.connect(func() -> void: say_refused(Shop.WHY_ARMOR_WHOLE))


## Puts the merchant where Merchant.spot_for says on world `w` (the surface) now, with the players and heretics there as bodies
## (Merchant.settle_edits; he stays where he is when no tile allows him). Returns his tile (Walls.NO_CELL: none). Offline only
## (M8b: a session's host moves him, SessionHost.settle_merchant). M8 review: the clearance (Merchant.spot_refusal's
## `predicted`) is against the other players there (the --test-ally players, M7c's offline rule), never the local one.
func settle_merchant(w: GameWorld) -> Vector2i:
	if w == null or w.data == null or w.map_id != Merchant.MAP:
		return Walls.NO_CELL
	var was: Vector2i = Merchant.tile_of(w.data)
	var players: Array[Vector2] = bodies_on(w.map_id)
	var bodies: Array[Vector2] = players.duplicate()
	bodies.append_array(heretics_on(w.map_id))
	var predicted: Array[Vector2] = []
	for q: Player in players_on(w.map_id):
		if q != player:
			predicted.append(q.sim_position)
	var edits: Array[EditLog.WorldEdit] = Merchant.settle_edits(w.data, bodies, players, predicted)
	for e: EditLog.WorldEdit in edits:
		w.apply_edit(e)
	var now: Vector2i = Merchant.tile_of(w.data)
	if not edits.is_empty():
		merchant_moves += 1
		print("EVENSONG_SHOP merchant at=%d,%d%s" % [now.x, now.y, "" if was == Walls.NO_CELL else " from=%d,%d" % [was.x, was.y]])
	elif now == Walls.NO_CELL:
		print("EVENSONG_SHOP merchant none: no tile beside the altar allows him")
	elif Merchant.target(w.data, bodies, players, predicted) != now:
		print("EVENSONG_SHOP merchant stays at=%d,%d: no tile beside the altar allows him" % [now.x, now.y])
	return now


## One game tick of the shop's clock (every map's, like the farms): the stock comes back every Config.SHOP_RESTOCK_TICKS. Offline
## only (M8b: a session's clock is the host's, SessionHost._step_shop).
func step_shop() -> void:
	var sh: Shop = world_shop()
	if not shop_on or sh == null:
		return
	if sh.step(world_collection()):  # M11b: the world benefit's shorter period
		print("EVENSONG_SHOP restock %d: %s" % [sh.restocks, sh.describe()])
		if shop_open():
			hud.shop.queue_redraw()


## The merchant as this machine shows him: the prompt over him while the local player stands next to him (WorldItems.in_reach),
## up, its hands free; M8: he looks at the local player while it is within the open shop's reach, else south (PROVISIONAL README
## "M8 상인이 보는 쪽", MerchantView.facing_for: this machine's own player only, a picture that is not sent). M8b: in a session
## too (the merchant the host put in this machine's world, the player this machine plays).
func _show_merchant() -> void:
	if current_map != Merchant.MAP and _merchant_away:
		return  # perf [11]: away from his map he looks south with no prompt, set once
	if world_shop() == null or world == null or world.data == null or player == null:
		return
	var t: Vector2i = Merchant.tile_of(world.data)
	var v: MerchantView = world.fixtures.merchant_at(t) if t != Walls.NO_CELL else null
	if v == null:
		return
	var here: bool = current_map == Merchant.MAP
	_merchant_away = not here
	v.facing = MerchantView.facing_for(t, player.sim_position) if here else RigData.Dir.SOUTH
	v.show_prompt(here and player.vitals.alive() and not player.ui_locked and not player.carrying_altar
		and WorldItems.in_reach(player.sim_position, t))


func shop_open() -> bool:
	return hud != null and hud.shop.is_open()


## F at the merchant on tile `tile`: his shop panel with the inventory; the player stands while it is open. M8b: in a session on
## this machine's world (NetSession.shop_wanted), whose stock follows the host's edits. PROVISIONAL Config.SHOP_WHILE_CARRYING
## (on): the altar's carrier opens it too.
func open_shop(tile: Vector2i) -> void:
	var sh: Shop = world_shop()
	if sh == null or not (shop_on or _in_session()) or current_map != Merchant.MAP or crafting_open() or chest_open() \
			or shop_open() or collection_open() or _paused_over() or player == null or not player.vitals.alive() \
			or (player.carrying_altar and not Config.SHOP_WHILE_CARRYING) or _praying_refuses("shop"):
		return
	var col: Collection = world_collection()
	hud.shop.restock = col.restock_ticks(Shop.restock_ticks) if col != null else Shop.restock_ticks  # 2-3: the period it tells
	hud.shop.class_id = player.class_id()
	hud.shop.day = sale_day()
	hud.shop.sweeps = _sweep_look
	hud.shop.stays = func(s: ItemStack) -> bool: return Sweep.goes(s) and hud.chest.stays.has(s.id)
	hud.shop.open_for(sh, player.inventory, tile, current_map)
	hud.set_open(true)
	player.ui_locked = true
	print("EVENSONG_SHOP open at=%d,%d money=%d stock=%s" % [tile.x, tile.y, Shop.money_in(player.inventory), sh.describe()])


## M8 review: in a session the BUY and SELL requests still waiting to go (NetSession.local_ops, paced after a burst) are dropped
## too: a click made while the panel was open never trades after it closed. But for what was sold at once (shop_sweep): he asked for it twice, and the
## requests take a second to go.
func close_shop() -> void:
	hud.shop.close()
	hud.set_open(false)
	if player != null and is_instance_valid(player):
		player.let_go()
	if _in_session():
		var kept: Array[NetProtocol.InputFrame] = []
		for q: NetProtocol.InputFrame in net.local_ops:
			if q.op != NetProtocol.Op.BUY and q.op != NetProtocol.Op.SELL or _sweep_asked.has(q):
				kept.append(q)
		if kept.size() != net.local_ops.size():
			print("EVENSONG_SHOP closed: %d waiting requests dropped" % (net.local_ops.size() - kept.size()))
			net.local_ops = kept


## The first time this sitting that his silver is short: what of his own bag brings some, else what does.
var _sells_told: bool = false


func _say_what_sells(why: String) -> void:
	if why != Shop.WHY_MONEY or _sells_told:
		return
	var outside: Array[StringName] = []
	var herbs: int = herbs_for(player.class_id())  # a herbalist is not told to sell what the next step's line has him gather
	for id: StringName in [&"wild_healing", &"log"] as Array[StringName]:
		if Shop.still_buys(id, sale_day()) > 0 and (id != Config.HERBALIST_MATERIAL_ITEM or player.inventory.count_of(id) >= herbs):
			outside.append(Shop.lane_of(id))
	var text: String = NamesKo.sells_how(best_to_sell(player.inventory, sale_day(), herbs), outside)
	if text.is_empty():
		return  # none of it today
	_sells_told = true
	hud.note(text, Config.NOTE_GOAL_MS)


## The progress of the world whose day the merchant buys by (Config.SHOP_DAY_BUYS; null, a world without: he buys without an end).
func sale_day() -> WorldProgress:
	return world_progress()


## Which of what grows outside in bag `inv` (herbs, mushrooms, logs; the stones are the anvil's) the merchant pays the most for, all of it together
## (&"": none): never what is hard to come by, nor what he buys no more of today (`day`: Shop.still_buys), nor the `herbs` healing herbs he is to keep.
static func best_to_sell(inv: Inventory, day: WorldProgress = null, herbs: int = 0) -> StringName:
	var out: StringName = &""
	var most: int = 0
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		if s == null or not Sweep.picked(s.id):
			continue
		var kept: int = herbs if s.id == Config.HERBALIST_MATERIAL_ITEM else 0
		var brings: int = mini(Shop.pays_for(s.id) * (inv.count_of(s.id) - kept), Shop.still_buys(s.id, day))
		if brings > most:
			most = brings
			out = s.id
	return out


## What he gives today for all of that together (best_to_sell's things), but for `herbs` healing herbs he is to keep.
static func sells_for(inv: Inventory, day: WorldProgress = null, herbs: int = 0) -> int:
	var lanes: Dictionary[StringName, int] = {}
	var out: int = 0
	for i: int in inv.size():
		var s: ItemStack = inv.stack_at(i)
		if s == null or not Sweep.picked(s.id):
			continue
		var lane: StringName = Shop.lane_of(s.id)
		var taken: int = lanes.get(lane, 0)
		var kept: int = mini(herbs, s.count) if s.id == Config.HERBALIST_MATERIAL_ITEM else 0
		herbs -= kept
		var brings: int = mini(Shop.pays_for(s.id) * (s.count - kept), maxi(Shop.still_buys(s.id, day) - taken, 0))
		lanes[lane] = taken + brings
		out += brings
	return out


## A click on entry `index` (or Enter on the selected one): buy one (Shop.buy: all or nothing). M8b: in a session a BUY request
## (the host decides; its inventory and stock edits come back); the refusal this machine's world foresees flashes at once as a
## hint and the request goes anyway. M8 review: an index that is no entry (a bot script's typo) does nothing (logged).
func shop_buy(index: int) -> void:
	if not shop_open():
		return
	if index < 0 or index >= Shop.offers().size():
		print("EVENSONG_SHOP buy ignored: no entry %d" % index)
		return
	hud.shop.selected = clampi(index, 0, hud.shop.entries() - 1)
	if _in_session():
		var hint: String = hud.shop.shop.buy_refusal(player.inventory, index, sale_day()) if hud.shop.shop != null else ""
		if not hint.is_empty():
			hud.shop.flash(hint, index, -1)
			say_refused(hint)
			_say_what_sells(hint)
		_shop_request(NetProtocol.Op.BUY, index, false, hint)
		return
	var d: Shop.Deal = shop.buy(player.inventory, index, sale_day())
	if d.ok():
		print("EVENSONG_SHOP buy item=%s grade=%s price=%d left=%d money=%d" % [d.item, ItemDB.GRADE_NAMES[d.grade], d.money,
			d.left, Shop.money_in(player.inventory)])
	else:
		hud.shop.flash(d.why, index, -1)
		say_refused(d.why)
		_say_what_sells(d.why)
		print("EVENSONG_SHOP buy refused item=%s: %s" % [d.item, d.why])
	hud.shop.queue_redraw()


## A click on inventory slot `slot` while the shop is open: sell one of it, or (`whole`, shift) as many as the money fits. M8b:
## in a session a SELL request, with the hint like shop_buy. M8 review: the request names the item (and grade) this machine
## shows in that slot, and the host sells only that (else `the slot changed`): a click on an inventory one round trip stale
## never sells what the host put there meanwhile. A slot that is empty here sends nothing (there is nothing to name); a slot
## that is no inventory slot does nothing (logged).
func shop_sell(slot: int, whole: bool) -> void:
	if not shop_open():
		return
	if slot < 0 or slot >= player.inventory.size():
		print("EVENSONG_SHOP sell ignored: no inventory slot %d" % slot)
		return
	if _in_session():
		var hint: String = Shop.sell_refusal(player.inventory, slot, whole, sale_day())
		if not hint.is_empty():
			hud.shop.flash(hint, -1, slot)
			_say_unsold(hint, slot)
		elif whole and Shop.cuts(player.inventory, slot, sale_day()):
			hud.note(NamesKo.SOLD_PART, Config.NOTE_GOAL_MS)
		if hint == Shop.WHY_EMPTY:
			print("EVENSONG_SHOP sell not sent slot=%d: %s" % [slot, hint])
			return
		_shop_request(NetProtocol.Op.SELL, slot, whole, hint)
		return
	var d: Shop.Deal = shop.sell(player.inventory, slot, whole, sale_day())
	if d.ok():
		if d.cut:
			hud.note(NamesKo.SOLD_PART, Config.NOTE_GOAL_MS)
		print("EVENSONG_SHOP sell item=%s count=%d got=%d left=%d money=%d" % [d.item, d.count, d.money, d.left,
			Shop.money_in(player.inventory)])
	else:
		hud.shop.flash(d.why, -1, slot)
		_say_unsold(d.why, slot)
		print("EVENSONG_SHOP sell refused slot=%d item=%s: %s" % [slot, d.item, d.why])
	hud.shop.queue_redraw()


## The merchant's key: the first press shows what of all that was picked up goes and what it brings (ShopPanel.armed), the next sells it, if it is still the
## same by then. In a session a SELL request for each stack, as its Shift+click is.
func shop_sweep() -> void:
	if not shop_open() or _sweep_goes():
		return
	var panel: ShopPanel = hud.shop
	var now: Sweep = _sweep_look()
	if now.empty():
		panel.disarm()
		hud.note(NamesKo.still_buys(now.cut_lane, 0) if now.cut else NamesKo.refusal(now.why))
		return
	if not now.same(panel.armed):
		panel.arm(now)
		Sfx.ui(&"select")
		print("EVENSONG_SHOP sweep shown %s money=%d" % [now.lanes, now.money])
		return
	panel.disarm()
	_sweep_asked.clear()
	for slot: int in now.slots:
		if _in_session():
			_sweep_asked.append(_shop_request(NetProtocol.Op.SELL, slot, true, ""))
		else:
			var d: Shop.Deal = shop.sell(player.inventory, slot, true, sale_day())
			print("EVENSONG_SHOP sell item=%s count=%d got=%d left=%d money=%d%s" % [d.item, d.count, d.money, d.left, Shop.money_in(player.inventory),
				"" if d.ok() else " refused: " + d.why])
	if now.cut:
		hud.note(NamesKo.SOLD_PART, Config.NOTE_GOAL_MS)
	panel.queue_redraw()


## The SELLs of the last of these asked of a session's host; some still wait for their turn (NetSession.take_local_token).
var _sweep_asked: Array[NetProtocol.InputFrame] = []


func _sweep_goes() -> bool:
	return _in_session() and net.local_ops.any(func(q: NetProtocol.InputFrame) -> bool: return _sweep_asked.has(q))


## What the merchant's key would sell now. Not what is to stay (the chest's marks), what the recipe on the screen is made of, what a villager told him today
## that he wants, a log while the village builds its bell tower and waits for wood, nor the herbs a herbalist goes to the leader with.
func _sweep_look() -> Sweep:
	var kept: Dictionary[StringName, String] = {}
	for id: StringName in hud.chest.stays:
		kept[id] = Sweep.WHY_STAYS
	for id: StringName in Crafting.goes_into(hud.pinned):
		kept[id] = Sweep.WHY_PINNED
	var p: WorldProgress = world_progress()
	for who: StringName in VillagerTalk.IDS:
		var r: VillagerTalk.Request = visit.open_request(who, p) if visit != null and visit.told(who, p) else null
		if r != null:
			kept[r.item] = Sweep.WHY_ASKED
	if Belfry.left(p).any(func(who: StringName) -> bool: return Belfry.ASKS[who] in [&"log", &"planks"]):
		kept[&"log"] = Sweep.WHY_TOWER
	return Sweep.look(player.inventory, sale_day(), kept, herbs_for(player.class_id()))


## A right click on inventory slot `slot` at the merchant's: that item is to stay when his key sells, or no longer. The chest's marks (chest_stay).
func shop_stay(slot: int) -> void:
	var s: ItemStack = player.inventory.stack_at(slot) if shop_open() else null
	if s == null:
		return
	if not Sweep.goes(s):
		say_refused(Shop.WHY_KEPT_ANYWAY)
		return
	hud.toggle_stay(s.id)
	print("EVENSONG_SHOP stay %s %s" % [s.id, hud.chest.stays.has(s.id)])


## Why the merchant does not take the stack in `slot`: `why`, and for the day's money spent of which lane.
func _say_unsold(why: String, slot: int) -> void:
	var st: ItemStack = player.inventory.stack_at(slot)
	if why == Shop.WHY_DAY and st != null:
		say_refused_text(NamesKo.still_buys(Shop.lane_of(st.id), 0))
	else:
		say_refused(why)


## M8b: a BUY (offer `slot`) or SELL (inventory slot `slot`, `whole`) request at the open panel's merchant tile; `hint` = the
## refusal this machine's world foresees ("" = none), for the log only. M8 review: a SELL names what this machine shows in the
## slot (NetProtocol.seen_in).
func _shop_request(op: int, slot: int, whole: bool, hint: String) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = request(op, slot)
	f.cell = hud.shop.tile
	f.sell_all = whole
	if op == NetProtocol.Op.SELL:
		NetProtocol.seen_in(f, player.inventory.stack_at(slot))
	net.queue_op(f)
	print("EVENSONG_SHOP %s request slot=%d%s at=%d,%d%s" % [NetProtocol.OP_NAMES[op], slot, " all" if whole else "", f.cell.x,
		f.cell.y, "" if hint.is_empty() else " (looks refused here: %s)" % hint])
	return f


## M8b: an open shop panel draws again when the host's shop stock edits changed this machine's world (and reads the world's
## shop: a new world received means a new shop).
var _shop_edits_seen: int = -1
var _shop_day_seen: Array = []  # what the merchant's money for the day went by when last drawn


func _redraw_shop() -> void:
	if not shop_open():
		return
	var sh: Shop = world_shop()
	if sh == null:
		close_shop()
		print("EVENSONG_SHOP closed: no shop in this world")
		return
	if hud.shop.shop != sh:
		hud.shop.shop = sh
		hud.shop.queue_redraw()
	hud.shop.day = sale_day()
	var money: Array = [sale_day().revision, sale_day().people] if sale_day() != null else []
	if money != _shop_day_seen:
		_shop_day_seen = money  # someone sold, the day's money is whole again, or there is more of it for one who came
		hud.shop.queue_redraw()
	var w: GameWorld = current_world()
	if w != null and w.shop_edits != _shop_edits_seen:
		_shop_edits_seen = w.shop_edits
		hud.shop.queue_redraw()


## M8b: a bot's shop panel click in a session (NetSession.bot_shop): an entry to buy, an inventory slot to sell (-1 = none).
func _on_bot_shop(buy_entry: int, sell_slot: int, sell_all: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	if buy_entry >= 0:
		shop_buy(buy_entry)
	if sell_slot >= 0:
		shop_sell(sell_slot, sell_all)


func _shop_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_inventory") or event.is_action_pressed(&"ui_cancel") \
			or _interacts(event) and not _is_enter(event):
		close_shop()
	elif event.is_action_pressed(&"move_left"):
		hud.shop.move_selection(-1)
	elif event.is_action_pressed(&"move_right"):
		hud.shop.move_selection(1)
	elif event.is_action_pressed(&"move_up"):
		hud.shop.move_selection(-ShopPanel.COLUMNS)
	elif event.is_action_pressed(&"move_down"):
		hud.shop.move_selection(ShopPanel.COLUMNS)
	elif _is_enter(event):
		hud.hover_at(Hud.NOWHERE)  # the card is the offer's, and why not if it is refused
		shop_buy(hud.shop.selected)
	elif event.is_action_pressed(&"drop") and not event is InputEventJoypadButton:  # a pad's is its cross, as in the chest
		shop_sweep()
	elif _is_space(event) and _hunted():
		close_shop()  # as the crafting window
	else:
		_window_input(event)


# --- M6a: crafting and potions (offline) ----------------------------------------------------------------

func crafting_open() -> bool:
	return hud != null and hud.crafting.is_open()


## Tab: closes the crafting panel when it is open; next to a station (Crafting.station_near; M6b: in a session
## too, on the map the local player has) opens it, else shows / hides the inventory as before (M2a). M7a: closes the
## chest panel. (M7a opened the hand recipes with Tab away from every station once one was unlocked; M7-fix moved them to
## their own key, toggle_hand.)
func toggle_tab() -> void:
	if collection_open():
		close_collection()  # M11b
		return
	if crafting_open():
		close_crafting()
		return
	if chest_open():
		close_chest()
		return
	if shop_open():
		close_shop()  # M8a
		return
	if player.vitals.alive():
		# playtest2 base-6: the aimed station in reach (prompt_for's tile and rule), else the nearest.
		var at: Crafting.StationAt = Crafting.station_for(current_world().data, player.sim_position,
			Aim.target_cell(player.sim_position, player.aim_sector))
		if at != null:
			open_crafting(at)
			return
	hud.toggle_open()


## M7-fix (PROVISIONAL README "M7-fix 손 제작 창"): C (input `craft_hand`) = the hand recipes (Crafting.HAND) with the
## inventory, anywhere, once one is unlocked (the player stands while the panel is open, like a station's); C, Tab or Esc
## closes it. Tab stays the inventory and the stations' panels (M2a, M6a): M7a opened the hand panel with Tab away from the
## stations, so after the first stone (the axe's recipe) Tab never showed the walkable inventory again. In a session a row
## is a CRAFT request (M7c).
func toggle_hand() -> void:
	if collection_open():
		return  # M11b: its keys are K, Tab and Esc
	if crafting_open():
		close_crafting()
		return
	if chest_open():
		close_chest()
		return
	if shop_open():
		close_shop()  # M8a
		return
	if player == null or not player.vitals.alive():
		return
	if Crafting.shown_recipes(Crafting.HAND, player.inventory).is_empty():
		print("EVENSONG_CRAFT hand: nothing unlocked")
		if hud != null:
			hud.refuse(NamesKo.HAND_EMPTY if Village.present(player.data) else NamesKo.HAND_EMPTY_OPEN)
		return
	open_crafting(Crafting.hand_station(current_map))


## `benches`: those he can go on to from there, as they were in the window that he came from (go_to_bench); none: what is within reach now.
func open_crafting(at: Crafting.StationAt, benches: Array[Crafting.StationAt] = []) -> void:
	if _praying_refuses("crafting"):
		return  # M10a
	if _in_session():  # the request names no station: the host takes the nearest of its kind, and what the panel counts is beside that one
		var nearest: Crafting.StationAt = Crafting.station_of_kind_near(current_world().data, player.sim_position, at.kind)
		at = nearest if nearest != null else at
	# M12a: the altar upgrade's row needs the world's progress (M12c: a session's too: the host's, a client's copy of it; the host decides).
	hud.crafting.progress = world_progress()
	hud.crafting.surface = _altar_ground()
	hud.crafting.shared = _in_session()
	hud.crafting.chests = _craft_chests(at)
	hud.crafting.vows = _vows_open()
	hud.crafting.deeds = vow
	hud.crafting.talents = talents
	hud.crafting.cut = talent_to_cut(player.inventory, talents, player.class_id())
	hud.crafting.fresh = fresh_rows
	hud.crafting.whence = _whence()
	hud.crafting.loadout = hud.chest.loadout
	if hud.pinned != null and hud.pinned.station == at.kind:
		hud.pin_station = at
		hud.pin_chests = Crafting.stores(hud.pinned, hud.crafting.chests)
	hud.crafting.benches = benches if not benches.is_empty() else Crafting.stations_near(current_world().data, player.sim_position, at)
	hud.crafting.open_for(at, player.inventory, player.class_id())
	if at.kind == Crafting.RELIC:
		_day_open = _vow_day()
		_day_there = false
	if not hud.crafting.craft_requested.is_connected(craft_row):
		hud.crafting.craft_requested.connect(craft_row)
		hud.crafting.craft_many_requested.connect(craft_many)
		hud.crafting.bench_requested.connect(go_to_bench)
	hud.set_open(true)
	player.ui_locked = true
	print("EVENSONG_CRAFT open station=%s at=%d,%d recipes=%d chests=%d" % [at.kind, at.rect.position.x, at.rect.position.y,
		hud.crafting.recipes.size(), hud.crafting.chests.filter(func(c: WorldData.Chest) -> bool: return not c is Crafting.Beside).size()])


## docs/design/gear.md "곁의 제작대로": from the open window to that of `at`, another station within reach of where he stands, without leaving the first and
## turning to the other. What the first was in the middle of ends as when it is closed.
func go_to_bench(at: Crafting.StationAt) -> void:
	if not crafting_open() or at == null or at.kind == hud.crafting.station.kind or not Crafting.still_at(current_world().data, player.sim_position, at):
		return
	var benches: Array[Crafting.StationAt] = hud.crafting.benches
	hud.crafting.close()
	open_crafting(at, benches)
	if not crafting_open():
		close_crafting()
		return
	Sfx.ui(&"open")


## The next of them (`step` 1) or the one before (-1); past the last comes the first.
func turn_bench(step: int) -> void:
	var all: Array[Crafting.StationAt] = hud.crafting.benches
	if crafting_open() and all.size() > 1:
		go_to_bench(all[posmod(all.find_custom(func(b: Crafting.StationAt) -> bool: return b.kind == hud.crafting.station.kind) + step, all.size())])


## IMPL: how often the chests beside the kept recipe's station are looked up (what is in them is read live).
const PIN_LOOK_TICKS: int = 30


## Shift with the click (or the key) that makes row `i`: the same up to Config.CRAFT_MANY times, till something is short, the bag is full,
## or it would go on with finer materials than the first took (Crafting.exact_inputs): that takes another press.
## What is made one at a time (Crafting.makes_many): once. In a session as many are asked for as it would be now (Crafting.batch), one after the other as fast as
## the host takes them (NetSession.take_local_token): it makes each only if it still can.
func craft_many(i: int) -> void:
	if not crafting_open() or i < 0 or i >= hud.crafting.recipes.size():
		return
	var r: Crafting.Recipe = hud.crafting.recipes[i]
	if _pot_of(r) != null and _pot_of(r).bright():
		craft_row(i)  # it is stirred, and no more made
		return
	var exact: bool = Crafting.exact_inputs(player.inventory, r, hud.crafting.chests)
	var asks: int = Crafting.batch(r, player.class_id(), player.inventory, world_progress(), hud.crafting.surface, hud.crafting.chests).times if _in_session() else 0
	craft_row(i)
	for n: int in asks - 1:
		net.queue_op(craft_request(Crafting.index_of(r.id)))
		if _pot_of(r) != null:
			_pot_of(r).one_more()
	if _in_session() or not Crafting.makes_many(r):
		return
	for n: int in Config.CRAFT_MANY - 1:
		if not Crafting.goes_on(r, player.class_id(), player.inventory, world_progress(), hud.crafting.surface, hud.crafting.chests, exact):
			return  # the first said why if it was none at all
		craft_row(hud.crafting.recipes.find(r))


## The chests crafting at station `at` takes from (Crafting.chests_near). In a session the host takes from them (SessionHost._craft); a client's
## world has what is in them.
func _craft_chests(at: Crafting.StationAt) -> Array[WorldData.Chest]:
	var w: GameWorld = worlds.get(at.map) if at != null else null
	return Crafting.chests_near(w.data if w != null else null, at)


func close_crafting() -> void:
	hud.crafting.close()
	hud.set_open(false)
	if player != null and is_instance_valid(player):
		player.let_go()


## Closes the panel when the player is no longer at its station (down, another map, the table gone). M7a: the chest
## panel likewise (Storage.still_at). playtest2 base-2: a blow (Vitals.struck: also one a hat held against) closes the crafting, chest and shop panels (review
## 12-12: and the collection), which hold the move keys: the player gets out of a fire (their rule, standing while one is open, stays).
func _check_crafting() -> void:
	_watch_talents()
	_await_blow()
	_await_herb()
	_watch_made()
	_watch_chain()
	_watch_up()
	_await_stow()
	_await_fill()
	_find_put_away()
	_await_suit()
	if collection_open() and not player.vitals.alive():
		close_collection()  # M11b
		print("EVENSONG_COLLECTION closed: down")
	if player.vitals.struck() and (crafting_open() or chest_open() or shop_open() or collection_open()):
		print("EVENSONG_CRAFT panels closed: hit")
		if collection_open():
			close_collection()
		if crafting_open():
			close_crafting()
		if chest_open():
			close_chest()
		if shop_open():
			close_shop()
	if chest_open() and (not player.vitals.alive() or hud.chest.map != current_map
			or not Storage.still_at(current_world().data, player.sim_position, hud.chest.rect)):
		close_chest()
		print("EVENSONG_CHEST closed: not at the chest")
	if shop_open() and (not player.vitals.alive() or hud.shop.map != current_map
			or not Merchant.still_at(current_world().data, player.sim_position, hud.shop.tile)):
		close_shop()  # M8a: down, another map, the merchant gone or out of reach
		print("EVENSONG_SHOP closed: not at the merchant")
	if hud.open and not player.vitals.alive():
		hud.set_open(false)  # the bag lay over what F does now (prompt_for: give up, wake at the altar)
	if hud.pinned != null and _ticks_run % PIN_LOOK_TICKS == 0:
		hud.pin_chests = Crafting.stores(hud.pinned, _craft_chests(hud.pin_station))
	if not crafting_open():
		return
	if _in_session() and _ticks_run % PIN_LOOK_TICKS == 0 and hud.crafting.chests != _craft_chests(hud.crafting.station):
		_recount_chests()  # another player put one up or took one away
	if not player.vitals.alive() or not Crafting.still_at(current_world().data, player.sim_position, hud.crafting.station):
		close_crafting()
		print("EVENSONG_CRAFT closed: not at the station")
		return
	hud.crafting.cool_rows()
	if hud.crafting.hammer != null:
		var pot: Brew = hud.crafting.hammer as Brew
		var was: bool = pot != null and pot.bright()
		if not hud.crafting.hammer.step():
			hud.crafting.hammer = null
		elif pot != null and pot.bright() and not was:
			Sfx.ui(&"simmer")
		hud.crafting.queue_redraw()


## Crafts row `i` of the open panel (Crafting.craft: all or nothing). M6b: in a session a CRAFT request to the
## host (it checks the station, the recipe, the inputs and the room; the inventory it sends back shows it). 2-3: a refused one says why on the
## HUD (say_refused; in a session what this machine can see of it, _on_request_made: the request still goes, the host decides).
func craft_row(i: int) -> void:
	if not crafting_open() or i < 0 or i >= hud.crafting.recipes.size():
		return
	var r: Crafting.Recipe = hud.crafting.recipes[i]
	hud.crafting.selected = i
	var surface: WorldData = world.data if world != null else null
	var pot: Brew = _pot_of(r)
	if pot != null:
		if pot.bright():
			_stir(pot)
			return
	else:
		if hud.crafting.hammer != null and hud.crafting.hammer.recipe == r and not hud.crafting.hammer is Brew:
			_strike(hud.crafting.hammer)
			return
		hud.crafting.hammer = null  # another row pressed, or a pot that was stirred
	var first: bool = not r.is_repair() and not r.enchants() and Gear.first_made(player.inventory, r.output)
	if _in_session() and not r.vow.is_empty() and world_progress() != null and world_progress().vow_held == r.vow:
		say_refused(Crafting.WHY_VOW_HELD, "recipe")  # his own to know: the host hears of the call alone
		return
	if _in_session() and r.gleams:
		_ask_gleam(r)
		return
	var steps: Array[Crafting.Recipe] = Crafting.steps(r, player.class_id(), player.inventory, world_progress(), hud.crafting.surface, hud.crafting.chests)
	hud.made_first(r, steps)
	if _in_session() and not (r.tomb or r.day):
		if not r.call.is_empty() and not _may_ask_call(r):
			return
		net.queue_op(craft_request(Crafting.index_of(r.id if r.vow.is_empty() else r.call)))
		print("EVENSONG_CRAFT request recipe=%s" % r.id)
		var goes: bool = Crafting.refusal(r, player.class_id(), player.inventory, world_progress(), hud.crafting.surface, hud.crafting.chests).is_empty()
		if goes and Hammer.heats(r):  # one made is not in the bag yet: as it will be
			var piece: ItemStack = Gear.most_worn(player.inventory, r.repair) if r.is_repair() else Crafting.forged(r, Crafting.piece_for(r, player.inventory)) if r.forges \
				else ItemStack.new(r.output, 1, r.out_grade)
			hud.crafting.hammer = Hammer.new(r, piece)  # hot from the request on: the blow's comes as much later at the host
		if goes:
			_simmer(r)
			_say_move(r)
			_await_made(r, first)
		if not steps.is_empty():
			_chain_asked = r
			_chain_had = _made_of(r)
			_chain_waits = _ticks_run + CHAIN_WAIT_TICKS
		return
	var up: bool = _goes_up(r)
	var o: Crafting.Outcome = Crafting.craft(r, player.class_id(), player.inventory, world_progress(), surface, hud.crafting.chests)
	if o.ok() and Hammer.heats(r):
		hud.crafting.hammer = Hammer.new(r, o.piece)
	elif o.ok():
		_simmer(r)
	if o.ok() and r.is_upgrade():
		_altar_raised(r, o)
	elif o.ok() and not r.call.is_empty():
		_boss_called(r, o)
	elif o.ok() and r.tomb:
		_take_vow(r)
	elif o.ok() and r.day:
		_take_day(r)
	elif o.ok() and r.gleams:
		_put_gleam(r)
	elif o.ok():
		print("EVENSONG_CRAFT made recipe=%s item=%s count=%d grade=%s stored=%d%s" % [r.id, o.item, o.count, ItemDB.GRADE_NAMES[o.grade], o.stored,
			"" if o.steps.is_empty() else " first=%s" % ",".join(o.steps.map(func(by: Crafting.Recipe) -> String: return by.id))])
		_say_made(r, first, _station_feet())
		_say_move(r)
		if up:
			_up_next(r.output, hud.crafting.station)
	else:
		print("EVENSONG_CRAFT refused recipe=%s: %s" % [r.id, o.why])
		say_refused(o.why, "recipe")
	hud.crafting.refresh()


## The name his silver weapon goes by gets its gleam, for what `r` took.
func _put_gleam(r: Crafting.Recipe) -> void:
	var named: StringName = vow.put_gleam(r.output, player.class_id())
	print("EVENSONG_VOW gleam %s" % named)
	Feel.gleamed(player, _station_feet() - Vector2(0, FixtureView.CIRCLE_TOP.x), Vow.gleam(named))


## And in a session: the host takes the silver, and here it has its gleam at once. It is his own file's, only he sees it and it makes him no stronger, so his
## machine does not wait to be told; but it asks for none it cannot see the silver for, or the host might take that for nothing.
func _ask_gleam(r: Crafting.Recipe) -> void:
	var why: String = Crafting.refusal(r, player.class_id(), player.inventory, world_progress(), hud.crafting.surface, hud.crafting.chests)
	if not why.is_empty():
		say_refused(why, "recipe")
		return
	net.queue_op(craft_request(Crafting.index_of(r.id)))
	_put_gleam(r)
	hud.crafting.refresh()


## What a session's host was asked to make that there is something to say of once the bag has it (_await_made; null: none waits), whether it is the first
## silver, how many of it there were, where the station stands, and till when it is waited for.
var _made_asked: Crafting.Recipe = null
var _made_first: bool = false
var _made_had: int = 0
var _made_up: Crafting.StationAt = null  # the station, when it is to go on him (_goes_up)
var _made_at: Vector2 = Vector2.ZERO
var _made_waits: int = 0


## In a session: `r` was asked for, `first` the first of its kind (Gear.first_made). While one is waited for the next has no moment of its own.
func _await_made(r: Crafting.Recipe, first: bool) -> void:
	var up: bool = _goes_up(r)
	if _made_asked != null or not first and not _names_wait(r) and not up:
		return
	_made_asked = r
	_made_up = hud.crafting.station if up else null
	_made_first = first
	_made_had = _pieces(r.output)
	_made_at = _station_feet()
	_made_waits = _ticks_run + BLOW_WAIT_TICKS


## What a session's host was asked to make with something made first for it (Crafting.Chain; null: nothing), what there was of it, and till when it is
## waited for. The host does all of that or none: when it did none (a friend took the ore out of the chest) the first blow was heard here and nothing came.
var _chain_asked: Crafting.Recipe = null
## PROVISIONAL (ticks): sooner than a blow is given up (BLOW_WAIT_TICKS), for the anvil has rung for nothing and he stands there.
const CHAIN_WAIT_TICKS: int = 90
var _chain_had: int = 0
var _chain_waits: int = 0


func _watch_chain() -> void:
	if _chain_asked == null:
		return
	if _made_of(_chain_asked) > _chain_had or not _in_session():
		_chain_asked = null
	elif _ticks_run >= _chain_waits:
		_chain_asked = null
		say_refused_text(NamesKo.CHAIN_NONE)


## How much there is of what `r` makes; of what it mends, how whole it is.
func _made_of(r: Crafting.Recipe) -> int:
	var n: int = 0
	for s: ItemStack in Gear.all_of(player.inventory):
		if s != null and r.is_repair():
			n += s.durability if Element.plain(s.id) == r.repair else 0
		elif s != null and Crafting.gives(r, s.id):
			n += s.count  # a second door goes onto the first
	return n


## The bag has it: said now, the panel open or not. A host that made none says why itself, and this nothing.
func _watch_made() -> void:
	if _made_asked == null:
		return
	var r: Crafting.Recipe = _made_asked
	if _pieces(r.output) > _made_had:
		_made_asked = null
		_say_made(r, _made_first, _made_at)
		if _made_up != null:
			_up_next(r.output, _made_up)
	elif _ticks_run >= _made_waits or not _in_session():
		_made_asked = null


## IMPL: so long after gear was made it goes on (ticks): once it has flown to its slot (MadeView.FLY_MS) and the anvil has rung.
const UP_AFTER_TICKS: int = 26
## Gear just made (item -> the tick it goes on at), the station it was made at, and what a session's host was asked to put on and was not seen on him yet
## (item -> till when).
var _up_soon: Dictionary[StringName, int] = {}
var _up_from: Crafting.StationAt = null
var _up_asked: Dictionary[StringName, int] = {}
var _up_slot: int = 0  # the weapon's place on the hotbar
var _up_told: Dictionary[StringName, bool] = {}  # Hud.tells_of it, as it was asked for: by the time it is on him the HUD has looked


## Whether what `r` is about to make is to go on him (Gear.to_take_up). Not when one alike lies in his bag: he left that one there, or it is for a friend.
func _goes_up(r: Crafting.Recipe) -> bool:
	if r.is_repair() or r.enchants() or r.forges or Gear.max_durability(r.output) == 0:  # what is forged stays where it was
		return false
	for s: ItemStack in player.inventory.slots:
		if s != null and Element.plain(s.id) == r.output and not s.broken():
			return false
	return _to_take_up(ItemStack.new(r.output, 1, r.out_grade))


func _to_take_up(piece: ItemStack) -> bool:
	return Gear.to_take_up(player.inventory, piece, player.class_id(), hud.held_vow)


func _up_next(id: StringName, from: Crafting.StationAt) -> void:
	_up_soon[id] = _ticks_run + UP_AFTER_TICKS + ceili(hud.made.first_ms * Config.NET_TICK_RATE / 1000.0)  # it sets out as much later
	_up_from = from


## Gear he just made goes on, or to where the weapon he fights with is, when it is better (Gear.to_take_up): what was there goes into the bag. Once: struck,
## gone from the station, in the middle of a blow by then, or with no room, it stays in the bag.
func _watch_up() -> void:
	if player.vitals.struck():
		_up_soon.clear()
	for id: StringName in _up_soon.keys():
		if _ticks_run >= _up_soon[id]:
			_up_soon.erase(id)
			_take_up(id)
	for id: StringName in _up_asked.keys():
		if _is_up(id):
			_up_asked.erase(id)
			_say_up(id)
		elif _ticks_run >= _up_asked[id] or not _in_session():
			_up_asked.erase(id)


## In a session by the requests a click makes (ARMOR, SWAP), for a piece this machine's bag has.
func _take_up(id: StringName) -> void:
	var inv: Inventory = player.inventory
	var piece: ItemStack = null
	for s: ItemStack in inv.slots:
		if s != null and s.id == id and (piece == null or s.durability > piece.durability):
			piece = s
	if piece == null or not player.gear_on or not player.vitals.alive() or _in_fight(player) or player.to_sim().busy_next() or player.carrying_altar \
			or player.prayer_role != Prayer.Role.NONE or not Crafting.still_at(current_world().data, player.sim_position, _up_from) or not _to_take_up(piece):
		return
	_up_told[id] = hud.tells_of(id)
	if Gear.is_armor(id):
		equip_armor(inv.slots.find(piece), true)
	else:
		var steps: Array[Vector2i] = Gear.hand_steps(inv, piece, player.class_id())
		if steps.is_empty():
			return
		player.clear_input_buffer()
		_up_slot = steps[-1].y
		for step: Vector2i in steps:
			if _in_session():
				net.queue_op(request(NetProtocol.Op.SWAP, step.x, step.y))
			else:
				inv.swap_with_hand(step.x, step.y)
	if _in_session():
		_up_asked[id] = _ticks_run + BLOW_WAIT_TICKS
	elif _is_up(id):
		_say_up(id)


func _is_up(id: StringName) -> bool:
	var inv: Inventory = player.inventory
	var on: ItemStack = inv.piece(Gear.part_of(id)) if Gear.is_armor(id) else inv.stack_at(_up_slot)
	return on != null and on.id == id


func _say_up(id: StringName) -> void:
	print("EVENSONG_GEAR taken up item=%s" % id)
	if not Gear.is_armor(id):
		Sfx.ui(&"equip")  # what he puts on the bag tells of (Hud._sounds)
	if not _up_told[id]:
		var slot: int = -1 if Gear.is_armor(id) or _up_slot == player.inventory.selected else _up_slot
		if not hud.reword(NamesKo.first_silver(id), NamesKo.first_silver(id, NamesKo.taken_how(id, slot))):
			hud.note(NamesKo.taken_up(id, slot))


## How many of gear `item` he has, what is worn included.
func _pieces(item: StringName) -> int:
	return Gear.all_of(player.inventory).filter(func(s: ItemStack) -> bool: return s != null and s.id == item).size()


## The day each iron weapon's names were last told of (_say_made).
var _names_said: Dictionary[StringName, int] = {}


func _today() -> int:
	return world_progress().day if world_progress() != null else 0


## Whether `r` makes the iron weapon of his class while it has no name yet: that there are names to be had is said then, once a day however many he makes.
func _names_wait(r: Crafting.Recipe) -> bool:
	if _names_said.get(r.output, -1) == _today():
		return false
	return Vow.is_iron(r.output, player.class_id()) and vow.goes_by(r.output, player.class_id()).is_empty() and not r.is_repair() and not r.enchants()


## `r` was made at a station that stands at `at`, `first` the first of its kind (Gear.first_made).
func _say_made(r: Crafting.Recipe, first: bool, at: Vector2) -> void:
	if first:
		_first_made(r.output, at)
	if _names_wait(r):
		_names_said[r.output] = _today()
		_look_for_next()
		hud.note(NamesKo.FIRST_MADE.format({"asks": NamesKo.vow_asks(hud.next_deed, player.class_id())}), Config.NOTE_GOAL_MS)


## IMPL: the bell comes this long after the blow (_first_made), and the third dungeon's lower one after that.
const FIRST_BELL_SEC: float = 0.22
const THIRD_BELL_SEC: float = 0.75


## The blow a session's host was asked to take, and the uses its piece's kind then has in all (_await_blow; null: none waits).
var _blow_asked: Hammer = null
var _blow_uses: int = 0
var _blow_waits: int = 0
## IMPL: how long an answer is waited for (ticks after the blow).
const BLOW_WAIT_TICKS: int = 180


## A press on the hot row of a repair (Hammer): at the right moment its piece does not wear for a while. It never makes, spends or refuses anything.
## In a session the host is asked for that (SessionHost._strike): the blow is felt at once, the note comes with the uses (_await_blow).
func _strike(h: Hammer) -> void:
	var blow: Hammer.Blow = h.strike()
	if blow == Hammer.Blow.NONE:
		return
	print("EVENSONG_CRAFT hammer item=%s tick=%d %s" % [h.piece.id, h.ticks, Hammer.Blow.keys()[blow]])
	hud.crafting.queue_redraw()
	if blow != Hammer.Blow.HIT or not (_in_session() or Gear.holds(player.inventory, h.piece)):
		Sfx.ui(&"hammer_miss")
		hud.crafting.in_time = 0
		return
	Sfx.ui(&"hammer_hit", SfxScene.HAMMER_STEPS[mini(hud.crafting.in_time, SfxScene.HAMMER_STEPS.size() - 1)])
	var top: Vector2i = FixtureView.anvil_top()
	Feel.hammered(player, _station_feet() - Vector2(0, top.x), top.y, hud.crafting.in_time)
	hud.crafting.in_time += 1
	if _in_session():
		net.queue_op(craft_request(Crafting.index_of(h.recipe.id), true))
		_blow_asked = h
		_blow_uses = Gear.tempered_uses(player.inventory, h.piece.id) - h.piece.tempered + Config.HAMMER_KEEPS
		_blow_waits = _ticks_run + BLOW_WAIT_TICKS
		return
	h.piece.tempered = Config.HAMMER_KEEPS
	player.inventory.changed.emit()
	_say_hammered(h.piece.id)


## The pot of `r` that still simmers (Brew; null: none, or it was stirred).
func _pot_of(r: Crafting.Recipe) -> Brew:
	var pot: Brew = hud.crafting.hammer as Brew
	return pot if pot != null and pot.recipe == r and pot.blow == Hammer.Blow.NONE else null


## One of `r` was brewed, or asked of a session's host: into the pot that simmers, or a new one.
func _simmer(r: Crafting.Recipe) -> void:
	if not Brew.simmers(r):
		return
	if _pot_of(r) != null:
		_pot_of(r).one_more()
	else:
		hud.crafting.hammer = Brew.new(r)


## The herb that is to come out of the last pot a session's host was asked to take as stirred (Crafting.Recipe's; null: none waits), the fewest of it the bag had
## since, and till when it is waited for.
var _pot_asked: Crafting.Recipe = null
var _pot_low: int = 0
var _pot_waits: int = 0


## A press on `pot` while it is brightest. In a session the host counts for itself and gives the herb (SessionHost._stir).
func _stir(pot: Brew) -> void:
	pot.strike()
	var panel: CraftingPanel = hud.crafting
	var herb: Crafting.Ingredient = pot.recipe.inputs[0]
	var left: bool = Brew.leaves(pot.recipe, player.inventory, panel.stirred, pot.potions) if not _in_session() \
		else panel.stirred + pot.potions >= Config.STIR_POTIONS and player.inventory.room_for(herb.item, herb.grade) > 0
	print("EVENSONG_CRAFT stirred recipe=%s potions=%d tick=%d count=%d herb=%d" % [pot.recipe.id, pot.potions, pot.ticks, panel.stirred + pot.potions, int(left)])
	Sfx.ui(&"stir", SfxScene.STIR_STEPS[mini(panel.stirred + pot.potions, SfxScene.STIR_STEPS.size()) - 1])
	Feel.enchanted(player, _station_feet() - Vector2(0, FixtureView.ALCHEMY_TOP.x), FixtureView.ALCHEMY_TOP.y, CraftingPanel.pot_ink(pot), Feel.STIR_MOST)
	panel.stirred = Brew.counted(panel.stirred, pot.potions, left)
	pot.left = left
	panel.stirs += 1
	panel.queue_redraw()
	if not _in_session():
		if left:
			_say_herb(herb.item)
			panel.refresh()
		return
	net.queue_op(craft_request(Crafting.index_of(pot.recipe.id), true))
	if left:
		_pot_asked = pot.recipe
		_pot_low = player.inventory.count_of(herb.item)
		_pot_waits = _ticks_run + BLOW_WAIT_TICKS


func _say_herb(herb: StringName) -> void:
	hud.recount(&"stirred", NamesKo.herb_left(herb), true)


## In a session: says of the herb once the bag has it: one more than the fewest there were, for what was brewed just before may still be coming off.
func _await_herb() -> void:
	if _pot_asked == null:
		return
	var herb: StringName = _pot_asked.inputs[0].item
	var n: int = player.inventory.count_of(herb)
	if n > _pot_low:
		_pot_asked = null
		_say_herb(herb)
	elif _ticks_run >= _pot_waits or not _in_session():
		_pot_asked = null
		hud.crafting.stirred = Config.STIR_POTIONS - 1  # the host missed one of them: it counts fewer, and the next leaves it
	_pot_low = mini(_pot_low, n)


## In place of what it said of the blow before, while that still stands: a set mended one piece after another filled all the notes there is room for.
func _say_hammered(id: StringName) -> void:
	hud.recount(&"hammered", NamesKo.hammered(id), true)


## In a session: says of the last blow sent what it gave, once the bag has it (a host that took none says nothing, and so does this).
func _await_blow() -> void:
	if _blow_asked == null:
		return
	if Gear.tempered_uses(player.inventory, _blow_asked.piece.id) >= _blow_uses:
		_say_hammered(_blow_asked.piece.id)
		_blow_asked = null
	elif _ticks_run >= _blow_waits:
		_blow_asked = null


## Where the open panel's station stands (its bottom's middle).
func _station_feet() -> Vector2:
	return Crafting.foot_of(hud.crafting.station)


## `r` makes, or made, a better piece than one of his with an element on it: that the circle can move it over (Crafting.move_to), which only stands on
## a row there.
func _say_move(r: Crafting.Recipe) -> void:
	var move: Crafting.Recipe = Crafting.move_to(r.output, player.inventory) if not r.enchants() and not r.is_repair() else null
	if move != null:
		hud.note_while(_move_words.bind(r.output))


## Those words for the piece `item` once the rest has been read ("": the row under the next step's line says so already, or it was moved).
func _move_words(item: StringName) -> String:
	var move: Crafting.Recipe = Crafting.move_to(item, player.inventory)
	if move == null or hud.next_hint == NamesKo.hint_move(move) or hud.next_step.has(NamesKo.hint_move(move)):
		return ""
	return NamesKo.move_note(move)


## The first silver gear made (Gear.first_silver) at an anvil whose foot is at `at`: it rings, a bell after it, and sparks all about. The first of the third
## dungeon's for a part of him (first_third) too, with a second bell and what it does about fire. View only.
func _first_made(item: StringName, at: Vector2) -> void:
	print("EVENSONG_CRAFT first %s item=%s" % ["third" if Gear.is_third(item) else "silver", item])
	Sfx.ui(&"hammer_hit")
	Sfx.later(FIRST_BELL_SEC, &"gear_first")
	var top: Vector2i = FixtureView.anvil_top()
	Feel.first_silver(player, at - Vector2(0, top.x), top.y)
	hud.note(NamesKo.first_silver(item))
	if Gear.is_third(item):
		Sfx.later(THIRD_BELL_SEC, &"gear_third")
		hud.note(NamesKo.third_does(item), Config.NOTE_GOAL_MS)


## The offline world's altar went up a tier by upgrade `r`: its light and picture, 2-3 (● R79) the land its craft `o` cleans, the surface's
## arena, and the moment itself (GameWorld.show_altar_raise).
func _altar_raised(r: Crafting.Recipe, o: Crafting.Outcome) -> void:
	world.altar_tier_changed()  # M12a: the world's altar went up a tier
	for e: EditLog.WorldEdit in o.edits:
		world.apply_edit(e)
	if not o.cleansed.is_empty():
		world.purify_view.flash(o.cleansed)
		purified += o.cleansed.size()
	var lit_out: int = _sync_surface_arena()  # M12b: the heretics the wider light reached walk out of it
	var tier: int = WorldProgress.tier_of(world.data)
	print("EVENSONG_ALTAR tier=%d radius_tiles=%d heretics_lit=%d cleansed=%d (recipe=%s)" % [tier, Config.ALTAR_TIER_RADIUS_TILES[tier],
		lit_out, o.cleansed.size(), r.id])
	world.show_altar_raise()
	raise_village()  # R92


## 2-3 (GameWorld.altar_raised): someone raised the altar just now, here or in the session: the HUD says it, and the panel it was raised from
## closes so the moment is seen. Playtest 12-11: then where the way down it opens lies, newest (_note_opened).
func _on_altar_raised(tier: int, cleansed: int) -> void:
	if hud == null:
		return
	if cleansed > 0:
		hud.note(NamesKo.altar_cleansed(cleansed))
	hud.note(NamesKo.altar_raised(tier))
	for i: int in WorldProgress.RELICS.size():
		if WorldProgress.RELIC_FROM[i] < tier and NamesKo.RELIC_GOT.has(WorldProgress.RELICS[i]):
			hud.unsay(NamesKo.RELIC_GOT[WorldProgress.RELICS[i]])  # that it is to be raised
	if tier >= WorldProgress.top_of(world.data):
		hud.note(NamesKo.ALTAR_TOP, Config.ALTAR_TOP_NOTE_MS)  # R83 (dungeon2-10): the slice's last goal, said once (the top tier is reached once)
		LastEvening.begin(world.data, day_clock.ticks)
	_note_opened(tier)
	if camera != null and camera.is_inside_tree() and current_map == Config.MAP_SURFACE and world.data.altar_rect.has_area():
		world.hold_altar_raise(ceili(camera.glance(world.data.altar_center_px(), Config.ALTAR_RAISE_GLANCE_SEC) * Config.NET_TICK_RATE))
	if crafting_open() and hud.crafting.selected >= 0 and hud.crafting.selected < hud.crafting.recipes.size() \
			and hud.crafting.recipes[hud.crafting.selected].is_upgrade():
		if player != null and is_instance_valid(player):
			player.take_use()  # the click that raised it closes the panel at once: it is no use of what is in hand
		close_crafting()


## 2-3 (● R75): the tier that opens a way down says where it opened, from where the altar stands (carried: where it stood).
## The next step's line says it in the same words from now on: no note then, unless that line has nothing of it (who is down in the first dungeon as another
## of the session raises it) or a vow's has its place.
## Playtest 12-11 (dungeon1-8): and what waits there, for Config.NOTE_GOAL_MS, when the raise's own note has been read. In a session too (2-4b opens it there;
## a client's world keeps where the altar last stood as the edits come).
func _note_opened(tier: int) -> void:
	if world == null or world.data == null:
		return
	for map: int in SurfaceGen.opened_by(world.data, tier):
		if player != null and player.data != null:
			_update_next_step()
		var way: Vector2i = _way_down_to(map)
		if hud.next_step != PackedStringArray(["", NamesKo.next_enter(map, way)]) or not hud.tomb_line.is_empty():
			hud.note(NamesKo.entrance_open(map, way), Config.NOTE_GOAL_MS)
		if map == Config.MAP_DUNGEON2:
			hud.note_later(NamesKo.ENTRANCE2_HOLDS)
		elif map == Config.MAP_DUNGEON3:
			hud.note_later(NamesKo.ENTRANCE3_HOLDS)


## M6b: a CRAFT request (the map is set when it is put on a frame, SessionHost.attach_local_op).
## `blow`: the one more blow on that repair (Hammer).
static func craft_request(recipe_index: int, blow: bool = false) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = request(NetProtocol.Op.CRAFT)
	f.recipe = recipe_index
	f.blow = blow
	return f


## v29: a CHOOSE request for choice `n` of the sender's class (its choice skill's "number"; 0 = none), and the local player's asking the
## host for it (SessionHost._choose; a session without the choice skills opens no panel to ask from).
## ask_choice sends none for a number that is no choice (review: the byte holds 0..255, a number past Collection.CHOICE_MAX does not decode
## and the whole packet it rides in is refused; a negative one would go out as 0, "none").
static func choose_request(n: int) -> NetProtocol.InputFrame:
	return request(NetProtocol.Op.CHOOSE, n)


func ask_choice(n: int) -> void:
	if n < 0 or n > Collection.CHOICE_MAX:
		return
	net.queue_op(choose_request(n))


## M6b: a bot's Tab / craft row in a session (NetSession.bot_ui, before the frame is built).
func _on_bot_ui(tab: bool, row: int, id: StringName) -> void:
	if player == null or not is_instance_valid(player):
		return
	if tab:
		toggle_tab()
	var at: int = bot_row(row, id)
	if at >= 0:
		craft_row(at)


## The row a bot presses in the open panel: `row`, or that of recipe `id` (&"": none named). -1: none.
func bot_row(row: int, id: StringName) -> int:
	if id.is_empty():
		return row
	var at: int = hud.crafting.recipes.find(Crafting.recipe(id)) if crafting_open() else -1
	if at < 0:
		print("EVENSONG_CRAFT bot: no row for %s" % id)
	return at


func _crafting_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"move_up", true):
		_walk_rows(-1, event)
	elif event.is_action_pressed(&"move_down", true):
		_walk_rows(1, event)
	elif event.is_action_pressed(&"move_left"):
		turn_bench(-1)
	elif event.is_action_pressed(&"move_right"):
		turn_bench(1)
	elif event.is_action_pressed(&"toggle_inventory") or event.is_action_pressed(&"ui_cancel") \
			or event.is_action_pressed(&"craft_hand") or _interacts(event):  # before Enter, which any may be bound to
		close_crafting()
	elif _is_space(event) and _hunted():
		close_crafting()  # he means to dash, and the window has him stand: nothing is spent by it, and the next press dashes
	elif _is_enter(event) or _is_space(event):
		hud.hover_at(Hud.NOWHERE)  # the card is the row's, and why not if it is refused
		if event is InputEventWithModifiers and (event as InputEventWithModifiers).shift_pressed:
			craft_many(hud.crafting.selected)
		else:
			craft_row(hud.crafting.selected)
	elif event.is_action_pressed(&"drop") and not event is InputEventJoypadButton:  # a pad's is its cross, which walks the rows
		hud.pin_row(hud.crafting.selected)
	else:
		_window_input(event)


## The keys that do in an open window what they do without one: the hotbar's, and the drink key. Not a controller's: its cross walks the window.
func _window_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"hotbar_prev"):
		select_hotbar(-1)
	elif event.is_action_pressed(&"hotbar_next"):
		select_hotbar(1)
	elif event is InputEventJoypadButton:
		pass
	elif event.is_action_pressed(&"hotbar_swap"):
		swap_hotbar()
	elif event.is_action_pressed(&"drink_heal"):
		player.ask_drink()


## The rows go on while the key is held, no faster than a controller's (Pad.REPEAT_MS), and stop at the end: a press there goes round.
var _row_walked: int = 0


func _walk_rows(step: int, event: InputEvent) -> void:
	var panel: CraftingPanel = hud.crafting
	if event.is_echo() and (Time.get_ticks_msec() - _row_walked < Pad.REPEAT_MS or not range(panel.recipes.size()).has(panel.selected + step)):
		return
	_row_walked = Time.get_ticks_msec()
	panel.move_selection(step)


## Whether `event` is the interact key in an open window. Bound to the left button it is no key there: a click counts where it lands, on what the
## window shows (a click beside the window made the selected recipe).
static func _interacts(event: InputEvent) -> bool:
	var click: InputEventMouseButton = event as InputEventMouseButton
	return event.is_action_pressed(&"interact") and (click == null or click.button_index != MOUSE_BUTTON_LEFT)


## The space bar makes too, for the left hand (GameSettings.space_free).
static func _is_space(event: InputEvent) -> bool:
	return GameSettings.is_space(event) and event.is_pressed() and not event.is_echo() and GameSettings.space_free()


## Whether a foe is after somebody near the local player (Meal.foes_by). A guest is not told whom one is after: there any that is near.
func _hunted() -> bool:
	if not _in_session():
		var a: Arena = arenas.get(current_map)
		return Meal.foes_by(player, a)
	var b: BossFight = boss_fight()
	return _foe_near() or b != null and b.sim != null and b.sim.awake()


func _foe_near() -> bool:
	return heretics_on(current_map).any(func(at: Vector2) -> bool: return at.distance_to(player.sim_position) <= Config.MEAL_FOE_TILES * Config.TILE)


static func _is_enter(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var k: InputEventKey = event as InputEventKey
	return k.pressed and not k.echo and (k.physical_keycode == KEY_ENTER or k.physical_keycode == KEY_KP_ENTER)


# --- M7a: gear and the storage chest (offline) -----------------------------------------------------------

func _connect_gear(p: Player) -> void:
	for pair: Array in [[p.equip_requested, equip_armor], [p.gear_refused, _on_gear_refused], [p.use_refused, _on_use_refused]]:
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if not sig.is_connected(handler):
			sig.connect(handler)
	if hud != null and not hud.armor_clicked.is_connected(unequip_armor):
		hud.armor_clicked.connect(unequip_armor)
		hud.slot_clicked.connect(click_slot)
		hud.wear_clicked.connect(wear_slot)
		hud.name_clicked.connect(turn_name)
	if hud != null and not hud.chest.store_requested.is_connected(chest_store):
		hud.chest.store_requested.connect(chest_store)
		hud.chest.take_requested.connect(chest_take)
		hud.chest.stay_requested.connect(chest_stay)


## A click with armour selected in hotbar slot `slot`: put it on (Gear.equip; the piece worn before goes to that slot).
## M7c: in a session an ARMOR request (the host puts it on; its inventory comes back).
func equip_armor(slot: int, bag: bool = false) -> void:
	if player == null or not player.gear_on:
		return
	if _in_session():
		net.queue_op(request(NetProtocol.Op.ARMOR, slot))
		print("EVENSONG_GEAR equip request slot=%d" % slot)
		return
	var piece: ItemStack = player.inventory.stack_at(slot)
	var why: String = Gear.equip(player.inventory, slot, bag)
	if why.is_empty():
		print("EVENSONG_GEAR equip item=%s durability=%d/%d" % [piece.id, piece.durability, piece.max_durability()])  # format-29: the piece put on, whatever its part
	else:
		print("EVENSONG_GEAR equip refused: %s" % why)
		say_refused(why)


## A Shift+click on armour in slot `i` of the open bag: on at once, the piece worn before in its place; what is in hand stays. Refused as the
## click with it in hand is (the host's SessionHost._armor). format-29: in a session from any slot of the bag too (the ARMOR request names it).
func wear_slot(i: int) -> void:
	if player == null or not player.vitals.alive() or not player.gear_on:
		return
	if _praying_refuses("wear"):
		return
	if player.carrying_altar:
		say_refused(AltarMove.WHY_CARRYING)
	elif player.to_sim().busy_next():
		say_refused(SessionHost.WHY_BUSY)
	else:
		equip_armor(i, true)


## A click on the armour slot of the open inventory or on a part's slot beside it: take the piece of `part` off (Gear.PARTS' place; -1: the one
## the armour slot shows). Gear.unequip.
func unequip_armor(part: int = -1) -> void:
	if player == null or not player.gear_on:
		return
	if part < 0:
		var on: ItemStack = hud.slot_piece() if hud != null else Gear.frailest(player.inventory)
		part = Gear.part_of(on.id) if on != null else Gear.PART_TOP
	if _in_session():
		net.queue_op(request(NetProtocol.Op.ARMOR, NetProtocol.ARMOR_OFF, part))  # M7c; format-29: the part to take off
		print("EVENSONG_GEAR unequip request")
		return
	var why: String = Gear.unequip(player.inventory, part)
	print("EVENSONG_GEAR unequip %s" % ("done" if why.is_empty() else "refused: " + why))
	say_refused(why)


## A click on slot `i` of the open inventory: a hotbar slot is taken in hand; a bag slot changes places with the one in hand
## (Inventory.swap_with_hand), the way to what went into the bag with the hotbar full. In a session a SWAP request (the host has the
## inventory: what is shown moves when it comes back); the same click again before that is the same one (NetSession.swap_waits).
func click_slot(i: int) -> void:
	if player == null or not player.vitals.alive() or i < 0 or i >= player.inventory.size():
		return
	var inv: Inventory = player.inventory
	if i < inv.hotbar_size:
		if i != inv.selected:
			_select_slot(i)
		return
	if _in_session():
		var f: NetProtocol.InputFrame = request(NetProtocol.Op.SWAP, i, inv.selected)
		if net.swap_waits(f) or (inv.stack_at(i) == null and inv.selected_stack() == null):
			return
		player.clear_input_buffer()
		Sfx.ui(&"select")
		net.queue_op(f)
		print("EVENSONG_ITEMS bag request slot=%d hand=%d" % [i, inv.selected])
		return
	player.clear_input_buffer()  # a click kept from before was for the other item
	if inv.swap_with_hand(i):
		Sfx.ui(&"select")
		print("EVENSONG_ITEMS bag slot=%d hand=%d %s" % [i, inv.selected, inv.selected_stack()])


func _on_gear_refused(what: String, why: String) -> void:
	print("EVENSONG_GEAR %s refused: %s" % [what, why])
	say_refused(why)


## Playtest 12-11 (dungeon1-2): a click with a relic in hand says where it is used (not that it is no tool).
func _on_use_refused(why: String) -> void:
	var held: ItemStack = player.inventory.selected_stack() if player != null and is_instance_valid(player) else null
	if why == WorldItems.WHY_NOT_TOOL and held != null and NamesKo.RELIC_GOT.has(held.id) and hud != null:
		hud.refuse(NamesKo.RELIC_USE)
		return
	say_refused(why, "use")


func chest_open() -> bool:
	return hud != null and hud.chest.is_open()


## Whether the pause menu is up: in a session F's request opens the chest or the shop a tick or more later, and it opened under the menu, with
## nobody locked once that closed.
func _paused_over() -> bool:
	return pause_menu != null and pause_menu.is_open()


## F at the storage chest on footprint `rect`: its panel with the inventory, the player stands while it is open. M7c: in a
## session on this machine's world (NetSession.chest_wanted), whose chest slots follow the host's edits.
func open_chest(rect: Rect2i) -> void:
	if crafting_open() or chest_open() or shop_open() or collection_open() or _paused_over() or player == null or not player.vitals.alive() \
			or _praying_refuses("chest"):
		return
	var chest: WorldData.Chest = current_world().data.chest_at(rect.position)
	if chest == null:
		return
	hud.chest.class_id = player.class_id()
	hud.chest.world = _vow_world()
	hud.chest.fills = _fills_now
	hud.chest.stows = _stows_now
	hud.chest.plain_wanted = _plain_wanted()
	hud.chest.open_for(chest, rect, current_map, player.inventory)
	if hud.chest.suit.is_at(hud.chest.world, current_map, rect.position):
		hud.chest.suit.prune(chest)
	_line_up(hud.chest.plain_wanted)
	current_world().fixtures.show_chest_open(rect)  # 2-3: its lid up while the window is open (view only)
	hud.set_open(true)
	player.ui_locked = true
	print("EVENSONG_CHEST open at=%d,%d items=%s" % [rect.position.x, rect.position.y, chest.describe()])


func close_chest() -> void:
	if worlds.has(hud.chest.map):
		worlds[hud.chest.map].fixtures.show_chest_open(Rect2i())
	hud.chest.close()
	hud.set_open(false)
	if player != null and is_instance_valid(player):
		player.let_go()


## A click on inventory slot `slot` while the chest is open: store that stack (as much as fits). M7c: in a session a CHEST
## request (the host moves it; its chest slot edits and the inventory come back).
func chest_store(slot: int, half: bool = false) -> void:
	if not chest_open():
		return
	var s: ItemStack = player.inventory.stack_at(slot)
	var place: int = Suit.place_of(s.id, player.class_id()) if s != null else -1
	if place >= 0:
		var put: Suit.Stored = Suit.Stored.new()
		put.place = place
		put.piece = s.copy()
		put.world = hud.chest.world
		put.map = hud.chest.map
		put.cell = hud.chest.rect.position
		put.chest = hud.chest.chest
		put.before = Storage.copy_slots(put.chest)
		_put_away.append(put)
	if _in_session():
		_chest_request(false, slot, half)
		return
	var m: Storage.Moved = Storage.store(hud.chest.chest, player.inventory, slot, half)
	_find_put_away()
	_log_chest("store", m)


## The pieces of gear put into a chest and not seen there yet: offline at once, in a session once the host's edits show them, the window open or not.
var _put_away: Array[Suit.Stored] = []


func _find_put_away() -> void:
	for put: Suit.Stored in _put_away.duplicate():
		put.left -= 1
		var slot: int = put.slot()
		if slot >= 0:
			if hud.chest.suit.is_at(put.world, put.map, put.cell):
				hud.chest.suit.prune(put.chest, slot)
			hud.chest.suit.remember(put.world, put.map, put.cell, put.place, put.piece.id, slot)
			hud.chest.queue_redraw()
		if slot >= 0 or put.left <= 0 or not _in_session():
			_put_away.erase(put)
			_line_up()


## What the open chest's key changes into next, where there is more than one coat to choose (Suit.in_turn). Not in a session: others' gear lies in the chest too.
## `plain`: iron first.
func _line_up(plain: bool = false) -> void:
	var panel: ChestPanel = hud.chest
	panel.turn = null
	if chest_open() and not _in_session():
		panel.turn = Suit.in_turn(panel.chest, player.inventory, player.class_id(), panel.suit if panel.suit.is_at(panel.world, panel.map, panel.rect.position) else null, plain)
	panel.queue_redraw()


## A click on chest slot `slot` while it is open: take that stack (as much as fits). M7c: a CHEST request in a session.
func chest_take(slot: int, half: bool = false) -> void:
	if not chest_open():
		return
	if _in_session():
		_chest_request(true, slot, half)
		return
	var m: Storage.Moved = Storage.take(hud.chest.chest, player.inventory, slot, half)
	_line_up()
	_log_chest("take", m)


## M7c: a CHEST request for the open chest (its footprint's top-left tile): take chest slot `slot` or store inventory slot
## `slot`.
func _chest_request(take_it: bool, slot: int, half: bool = false) -> void:
	var f: NetProtocol.InputFrame = request(NetProtocol.Op.CHEST, slot)
	f.cell = hud.chest.rect.position
	f.chest_take = take_it
	f.chest_half = half
	net.queue_op(f)
	print("EVENSONG_CHEST %s request slot=%d at=%d,%d" % ["take" if take_it else "store", slot, f.cell.x, f.cell.y])


## M7c: an open chest panel draws again when the host's chest slot edits changed this machine's world; the crafting panel, which counts them, too.
var _chest_edits_seen: int = -1
## The world's progress as an open crafting panel was last drawn (WorldProgress.revision): somebody else may raise the altar or pay for a call meanwhile.
var _progress_drawn: int = -1


func _redraw_chest() -> void:
	if not chest_open() and not crafting_open():
		return
	var w: GameWorld = current_world()
	if w != null and w.chest_edits != _chest_edits_seen:
		_chest_edits_seen = w.chest_edits
		hud.chest.queue_redraw()
		if crafting_open():
			_recount_chests()
	if crafting_open() and world_progress() != null and world_progress().revision != _progress_drawn:
		_progress_drawn = world_progress().revision
		hud.crafting.refresh()


func _recount_chests() -> void:
	hud.crafting.chests = _craft_chests(hud.crafting.station)
	hud.crafting.refresh()


## M7c: a bot's chest panel click (store / take, -1 = none) or armour slot click in a session (NetSession.bot_gear).
func _on_bot_gear(store_slot: int, take_slot: int, unequip: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	if store_slot >= 0:
		chest_store(store_slot)
	if take_slot >= 0:
		chest_take(take_slot)
	if unequip:
		unequip_armor()


func _log_chest(what: String, m: Storage.Moved) -> void:
	hud.chest.queue_redraw()
	if m.ok():
		print("EVENSONG_CHEST %s item=%s count=%d left=%d" % [what, m.item, m.count, m.left])
	else:
		print("EVENSONG_CHEST %s refused: %s" % [what, m.why])
		say_refused(m.why)


func _chest_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_inventory") or event.is_action_pressed(&"ui_cancel") or _interacts(event):
		close_chest()
	elif event.is_action_pressed(&"drop") and not event is InputEventJoypadButton:  # a pad's is its cross, which walks the slots
		chest_stow()
	elif event.is_action_pressed(&"craft_hand"):
		chest_suit()
	elif _is_space(event) and _hunted():
		close_chest()  # as the crafting window
	else:
		_window_input(event)


## The gear he has on for the set he last put into the open chest, and back (Suit); nothing where the window shows none. In a session the host does it (a
## SUIT request, SessionHost._suit); it is said once the bag shows it (_await_suit).
func chest_suit() -> void:
	if not chest_open() or _suit_asked != null or hud.chest.suit_pieces().is_empty():
		return
	var panel: ChestPanel = hud.chest
	var places: int = panel.next_suit().mask(panel.chest)
	var why: String = Suit.refusal(player)
	if not why.is_empty():
		print("EVENSONG_CHEST suit refused: %s" % why)
		_say_at_chest(why)
		return
	if _in_session():
		var f: NetProtocol.InputFrame = request(NetProtocol.Op.SUIT, places, panel.suit.words(places))
		f.map = current_map
		f.cell = panel.rect.position
		net.queue_op(f)
		_suit_asked = f
		hud.quiet_wear(true)
		_suit_off = {}
		_suit_on = {}
		_suit_hold = -1
		for place: int in Suit.places():
			if places & (1 << place):
				_suit_on[place] = _copy_of(panel.chest.slots[panel.suit.slots[place]])
				if place == Suit.WEAPON:
					_suit_hold = Suit.weapon_slot(player.inventory, player.class_id(), _suit_on[place])
				_suit_off[place] = _copy_of(_suit_worn(place))
		panel.suit_asked = panel.suit_pieces().duplicate()
		print("EVENSONG_CHEST suit request places=%02x" % places)
		return
	var set_there: Suit = panel.next_suit()
	var done: Suit.Changed = Suit.change(panel.chest, player.inventory, player.class_id(), places, set_there.words(places))
	if done.ok():
		if set_there == panel.turn:  # what comes off now is what is remembered of this chest
			set_there.world = panel.world
			set_there.map = panel.map
			set_there.cell = panel.rect.position
			panel.suit = set_there
		_suited(done.off)
		_line_up()
	else:
		print("EVENSONG_CHEST suit refused: %s" % done.why)
		_say_at_chest(done.why)


## The SUIT asked of a session's host and not answered yet (null: none), and by place what he had on then and what lay in the chest for it (null: nothing).
var _suit_asked: NetProtocol.InputFrame = null
var _suit_off: Dictionary[int, ItemStack] = {}
var _suit_on: Dictionary[int, ItemStack] = {}
var _suit_hold: int = -1  # the slot of the bag with the weapon to be changed (-1: he has none)


## What he has on at `place`: of the weapons in his bag the one the request is about.
func _suit_worn(place: int) -> ItemStack:
	if place == Suit.WEAPON and _suit_hold >= 0:
		return player.inventory.stack_at(_suit_hold)
	return Suit.worn(player.inventory, player.class_id(), place)


static func _copy_of(s: ItemStack) -> ItemStack:
	return s.copy() if s != null else null


## In a session: once the last SUIT is answered (as _await_stow), what he has on now says what was changed, and that is remembered. The session over before
## that, no answer comes: he has on what he has, and is told of a change alone.
func _await_suit() -> void:
	if _suit_asked == null:
		return
	if _in_session() and net.swap_waits(_suit_asked):
		return
	_suit_asked = null
	hud.quiet_wear()
	hud.chest.suit_asked = {}
	var off: Dictionary[int, StringName] = {}
	var alike: bool = true  # the very same on both sides: nothing tells, and nothing is lost by it
	for place: int in _suit_on:
		if Storage.same_stack(_suit_on[place], _suit_off[place]):
			continue
		alike = false
		var now: ItemStack = _suit_worn(place)
		var was: StringName = _suit_off[place].id if _suit_off[place] != null else &""
		if Storage.same_stack(now, _suit_on[place]) or (now.id if now != null else &"") != was:  # the second: another such piece lay there by then
			off[place] = was
	if alike and _in_session() or not off.is_empty():
		_suited(off)
	elif chest_open() and _in_session():
		var why: String = Suit.refusal(player)
		if why.is_empty():  # a guest is not told whom a foe is after
			why = Suit.WHY_FOES if _foe_near() else Suit.WHY_NOTHING
		_say_at_chest(why)


## The other set is on, and what was worn (`off`, by place) lies in the chest.
func _suited(off: Dictionary[int, StringName]) -> void:
	hud.chest.suit.turned(off)
	hud.quiet_wear()
	hud.chest.queue_redraw()
	hud.note(NamesKo.SUIT_DONE_LEFT if off.values().any(func(id: StringName) -> bool: return not id.is_empty()) else NamesKo.SUIT_DONE)
	print("EVENSONG_CHEST suit off=%s worn=%s" % [off.values(), Gear.describe_worn(player.inventory)])


## Whether a set of nothing but iron is wanted: the vow that asks for it (Config.VOWS' "iron", or the day's, alone) is taken here, or no boss's is and it
## may be. Only looks: a vow that is over is let go of at the bench (_vows_open).
func _plain_wanted() -> bool:
	var taken: StringName = vow.taken if vow.world == _vow_world() else &""
	if Vow.of_day(taken):
		if Vow.number(taken, "iron", player.class_id()) > 0:
			return true
		taken = &""  # it gives way to a boss's
	for id: StringName in Config.VOWS:
		if Vow.number(id, "iron", player.class_id()) > 0 and (taken == id
				or taken.is_empty() and not vow.names.has(id) and world_progress() != null and world_progress().can_call(Vow.boss_of(id))):
			return true
	return false


## The bag's materials into the open chest and those about it, each beside its like (Storage.stow). In a session the host does it (a STOW request
## that names the slots, SessionHost._stow); why nothing goes is said here at once, what went once the bag shows it (_await_stow).
func chest_stow() -> void:
	if not chest_open() or _stow_asked != null or not _fill_asked.is_empty():
		return
	var about: Array[WorldData.Chest] = Crafting.chests_about(current_world().data, hud.chest.rect)
	var m: Storage.Stowed = Storage.stow_look(player.inventory, about, hud.chest.stays) if _in_session() \
		else Storage.stow(player.inventory, about, hud.chest.stays)
	if m.items.is_empty():
		if not _chest_fill(m, about):
			_say_not_stowed(m)
		return
	if _in_session():
		var f: NetProtocol.InputFrame = request(NetProtocol.Op.STOW, 0, Storage.stow_mask(player.inventory, hud.chest.stays))
		f.map = current_map
		f.cell = hud.chest.rect.position
		net.queue_op(f)
		_stow_asked = f
		_stow_look = m
		_stow_had = _past_the_hotbar(m)
		print("EVENSONG_CHEST stow request %s slots=%04x" % [m.items, f.count])
		return
	print("EVENSONG_CHEST stowed %s full=%s" % [m.items, m.full])
	hud.note(NamesKo.stowed(m))
	_stowed_ms = Time.get_ticks_msec()


## PROVISIONAL: so long after it put something away the key takes nothing out (ms): who drums on it is not to get back what he did not ask for.
const FILL_AFTER_MS: int = 600
var _stowed_ms: int = -FILL_AFTER_MS


## Whether the chest's key takes out what he is short of (Loadout) as things are: with nothing in the bag for it to put away.
func _fills_now() -> bool:
	if not chest_open():
		return false
	var about: Array[WorldData.Chest] = Crafting.chests_about(current_world().data, hud.chest.rect)
	return hud.chest.loadout.can_fill(player.inventory, about) and Storage.stow_look(player.inventory, about, hud.chest.stays).items.is_empty()


## Whether the open chest's key would put anything of the bag away.
func _stows_now() -> bool:
	return chest_open() and not Storage.stow_look(player.inventory, Crafting.chests_about(current_world().data, hud.chest.rect), hud.chest.stays).items.is_empty()


## The chest's key, with nothing to put away (`m`: what stow found): takes out of the chests `about` what he is short of for the dungeon, or says why not.
## False: this is not what he meant, who has materials on him that have no like there.
func _chest_fill(m: Storage.Stowed, about: Array[WorldData.Chest]) -> bool:
	var loadout: Loadout = hud.chest.loadout
	if loadout.can_fill(player.inventory, about):
		if Time.get_ticks_msec() - _stowed_ms >= FILL_AFTER_MS:
			if _in_session():
				_ask_fill(loadout, about)
				return true
			var done: Loadout.Filled = loadout.fill(player.inventory, about)
			print("EVENSONG_CHEST filled %s short=%s full=%s" % [done.items, done.short, done.full])
			hud.note(NamesKo.filled(done))
			hud.chest.queue_redraw()
		return true
	if m.full or m.left or loadout.wanted().is_empty() or range(player.inventory.hotbar_size, player.inventory.size()).any(
			func(i: int) -> bool: return Storage.stowable(player.inventory.stack_at(i))):
		return false
	_say_not_filled(about)
	return true


## Says why nothing came out of the chests `about` that he takes along.
func _say_not_filled(about: Array[WorldData.Chest]) -> void:
	var short: Dictionary[StringName, int] = hud.chest.loadout.short_of(player.inventory)
	if short.is_empty():
		_say_at_chest(Loadout.WHY_HAS)
	elif about.any(func(c: WorldData.Chest) -> bool: return c.slots.any(func(s: ItemStack) -> bool: return s != null and short.has(s.id))):
		_say_at_chest(Storage.WHY_FULL)
	else:
		hud.note(NamesKo.short_still(short))


## The FILLs asked of a session's host and not all answered yet, what this machine thought they would bring (Loadout.look), and how many of each he had.
var _fill_asked: Array[NetProtocol.InputFrame] = []
var _fill_look: Loadout.Filled = null
var _fill_had: Dictionary[StringName, int] = {}


## In a session: a request for each thing the chests `about` have for him.
func _ask_fill(loadout: Loadout, about: Array[WorldData.Chest]) -> void:
	_fill_look = loadout.look(player.inventory, about)
	_fill_had = {}
	var want: Dictionary[StringName, int] = loadout.wanted()
	for id: StringName in _fill_look.items:
		var slot: int = loadout.slot_of(id)
		var f: NetProtocol.InputFrame = request(NetProtocol.Op.FILL, slot if slot != Loadout.NO_SLOT else NetProtocol.NO_SLOT, want[id])
		f.item_index = ItemDB.index_of(id)
		f.map = current_map
		f.cell = hud.chest.rect.position
		_fill_had[id] = player.inventory.count_of(id)
		net.queue_op(f)
		_fill_asked.append(f)
	print("EVENSONG_CHEST fill request %s" % _fill_look.items)


## In a session: once the last FILL is answered (as _await_stow), says what truly came: a friend may have been first at the chest.
func _await_fill() -> void:
	if _fill_asked.is_empty() or _in_session() and _fill_asked.any(net.swap_waits):
		return
	_fill_asked.clear()
	var came: Loadout.Filled = Loadout.Filled.new()
	came.full = _fill_look.full
	came.short = hud.chest.loadout.short_of(player.inventory)
	for id: StringName in _fill_look.items:
		var n: int = clampi(player.inventory.count_of(id) - _fill_had[id], 0, _fill_look.items[id])
		if n > 0:
			came.items[id] = n
	hud.chest.queue_redraw()
	if not came.items.is_empty():
		print("EVENSONG_CHEST filled %s short=%s full=%s" % [came.items, came.short, came.full])
		hud.note(NamesKo.filled(came))
	elif chest_open() and _in_session():
		_say_not_filled(Crafting.chests_about(current_world().data, hud.chest.rect))


## The STOW asked of a session's host and not answered yet (null: none), what this machine thought it would do (Storage.stow_look), and how much of
## each of those the bag held then.
var _stow_asked: NetProtocol.InputFrame = null
var _stow_look: Storage.Stowed = null
var _stow_had: Dictionary[StringName, int] = {}


## How many of each item in `m` the bag holds past the hotbar.
func _past_the_hotbar(m: Storage.Stowed) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for id: StringName in m.items:
		out[id] = 0
		for i: int in range(player.inventory.hotbar_size, player.inventory.size()):
			var s: ItemStack = player.inventory.stack_at(i)
			if s != null and s.id == id:
				out[id] += s.count
	return out


## In a session: once the last STOW is answered (NetSession.swap_waits: the host sends the bag whether anything went or not, or it is given up), says
## what truly left the bag. Less than was asked (a friend was first at the chest): some stayed. Nothing at all: why, by the chests as they are now.
func _await_stow() -> void:
	if _stow_asked == null or _in_session() and net.swap_waits(_stow_asked):
		return
	_stow_asked = null
	var now: Dictionary[StringName, int] = _past_the_hotbar(_stow_look)
	var went: Storage.Stowed = Storage.Stowed.new()
	went.beside = _stow_look.beside
	went.full = _stow_look.full
	for id: StringName in _stow_look.items:
		var n: int = clampi(_stow_had[id] - now[id], 0, _stow_look.items[id])
		went.full = went.full or n < _stow_look.items[id]
		if n > 0:
			went.items[id] = n
	if not went.items.is_empty():
		print("EVENSONG_CHEST stowed %s full=%s" % [went.items, went.full])
		hud.note(NamesKo.stowed(went))
		_stowed_ms = Time.get_ticks_msec()
	elif chest_open():
		var look: Storage.Stowed = Storage.stow_look(player.inventory, Crafting.chests_about(current_world().data, hud.chest.rect), hud.chest.stays)
		if look.items.is_empty():
			_say_not_stowed(look)


## Says why nothing of `m` went.
func _say_not_stowed(m: Storage.Stowed) -> void:
	var on_bar: bool = chest_open() and Storage.alike_on_bar(player.inventory, Crafting.chests_about(current_world().data, hud.chest.rect))
	_say_at_chest(Storage.WHY_ALIKE_FULL if m.full else Storage.WHY_LEFT if m.left else Storage.WHY_ON_BAR if on_bar else Storage.WHY_NOTHING_ALIKE)


func _say_at_chest(why: String) -> void:
	if hud.card_now() != null:
		say_refused(why)
	else:
		hud.note(NamesKo.refusal(why))  # nothing pointed at, an empty hand: no card to say it in


## A right click on inventory slot `slot` while the chest is open: that item is to stay in the bag when chest_stow puts its like away, or no
## longer. A click on it, half of it, a sale and a recipe take it all the same: there it is picked by hand. This machine's alone, in a session too.
func chest_stay(slot: int) -> void:
	if not chest_open():
		return
	var s: ItemStack = player.inventory.stack_at(slot)
	if s == null:
		return
	if not Storage.stowable(s):
		say_refused(Storage.WHY_STAYS_ANYWAY)
		return
	hud.toggle_stay(s.id)
	print("EVENSONG_CHEST stay %s %s" % [s.id, hud.chest.stays.has(s.id)])


## A potion's effect frame (drink) or release frame (throw) for player `p` (Player.action_slot / action_grade
## / action_target): the drink takes one potion and works on `p` (Potions.apply; refused again here at full HP
## and then nothing is used); the throw takes one and lets the bottle go into the map's arena.
func potion_impact(p: Player, item: StringName, anim: int) -> void:
	var arena: Arena = arenas[current_map] if ensure_combat(current_map) else null
	# M9a: a healing or buff throw (the herbalist's skill) goes to the ally picked when the key was pressed.
	var follow: Player = null
	if p.skills_on and p.action_skill == Skills.POTION_THROW and p.action_skill_target != 0:
		follow = _player_by_id(p.action_skill_target)
	var hp_before: int = p.vitals.hp
	var r: Potions.Released = Potions.release(p, item, anim, arena, 255, follow)  # M6b: the host's rule too
	var what: String = "throw" if r.thrown else "drink"
	if not r.ok():
		print("EVENSONG_POTION %s refused item=%s: %s" % [what, item, r.why])
		if p == player:
			say_refused(r.why)
		return
	p.bottles_used += 1
	if p.skills_on and p.action_skill == Skills.POTION_THROW:
		p.skills.start_cooldown(Skills.Slot.IDENTITY, Skills.cooldown_ticks(Skills.POTION_THROW))  # M9a: committed (0: M6's rate)
	if not r.thrown and r.events & PlayerSim.HEALED and arena != null:
		arena.heal_threat(p.get_instance_id(), p, p.vitals.hp - hp_before, players_on(current_map))  # M9a: a drunk heal
	if r.thrown:
		print("EVENSONG_POTION throw item=%s grade=%s from=%d,%d to=%d,%d" % [item, ItemDB.GRADE_NAMES[r.grade],
			roundi(r.flask.origin.x), roundi(r.flask.origin.y), roundi(r.flask.target.x), roundi(r.flask.target.y)])
		return
	print("EVENSONG_POTION drink item=%s grade=%s hp=%d buff=%d poison=%d%s" % [item, ItemDB.GRADE_NAMES[r.grade],
		p.vitals.hp, p.vitals.buff_ticks, p.vitals.poison_ticks, "" if r.events != 0 or r.eaten else " (no effect)"])


func _on_potion_refused(what: String, why: String) -> void:
	print("EVENSONG_POTION %s refused: %s" % [what, why])
	say_refused(why)


# --- M9a: the skill kit (offline) ---------------------------------------------------------------------------

## Player `p` (the local one) gets the skill kit: `skills_on`, the near-cursor pick over the players on its map, the logs.
func _connect_skills(p: Player) -> void:
	p.skills_on = true
	if not p.party_provider.is_valid():
		p.party_provider = _local_party  # M9c: a session set its own (the players on its map as this machine has them)
	p.mark_provider = _has_mark.bind(p)
	p.arena_provider = arena_here
	for pair: Array in [[p.skill_refused, _on_skill_refused], [p.skill_started, _on_skill_started],
			[p.prayer_refused, _on_prayer_refused]]:  # M10a: a use, a throw or Space while praying (logged)
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if not sig.is_connected(handler):
			sig.connect(handler)


func _has_mark(p: Player) -> bool:
	var arena: Arena = arena_here()
	return arena != null and arena.casts.marked(p)


## Every tick: the rings under the friends the skill keys would go to now.
func _show_rings() -> void:
	ally_mark.show_for(_aim_ring_target(), player.skill_aim_refused)  # M9a (M9 review: dim when refused)
	if not player.skills_on:
		raise_mark.show_for(null)
		return
	var party: Array[Player] = _local_party()
	var at: Vector2 = player.skill_mouse(Skills.Slot.CHOICE, player.aim_point)
	var fallen: Player = Skills.raise_target(player, party, at)
	raise_mark.show_for(fallen if fallen != null else Skills.raise_target(player, party, at, true), fallen == null)


## M9a: the ally the ring goes under (Player.skill_aim_target), or null. M9c: null too when that player is gone (left the session:
## its node freed).
func _aim_ring_target() -> Player:
	if not player.skills_on or player.skill_aim_target == null or not is_instance_valid(player.skill_aim_target):
		return null
	return player.skill_aim_target


## The players on the local player's map (the near-cursor pick's party: the local player first, then the allies).
func _local_party() -> Array[Player]:
	return players_on(current_map)


## The player with node instance id `id` on the local player's map, or null.
func _player_by_id(id: int) -> Player:
	for q: Player in players_on(current_map):
		if q.get_instance_id() == id:
			return q
	return null


## Skill `id` of player `p` reaches its impact frame: it lands on the map's arena (Skills.land: the taunt, the piercing arrow,
## the heal, the ground slam; M9b: the weapon skills and the signatures; the cooldown starts when it worked). M9b: its world
## edits (the shrine breaking under a melee weapon skill) go into the world like an attack's.
func skill_impact(p: Player, id: StringName) -> void:
	var arena: Arena = arenas[current_map] if ensure_combat(current_map) else null
	var r: Skills.Landed = Skills.land(p, id, arena, players_on(current_map))
	if not r.ok():
		print("EVENSONG_SKILL fizzled who=%s skill=%s: %s" % [p.name, id, r.why])
		p._refuse_skill(Skills.slot_in_use(p, id), id, r.why)  # whom it was for fell or is whole again, the meter fell short ...
		return
	current_world().apply_edits(r.edits)
	for e: EditLog.WorldEdit in r.edits:
		_log_edit(e)
	if r.quake != null and CliOptions.lines():
		print("EVENSONG_MINE slam %s" % r.quake.describe())
	skills_landed += 1
	print("EVENSONG_SKILL land who=%s skill=%s taunted=%d hits=%d healed=%d%s damage=%d spent=%d warded=%d shots=%d%s%s cooldown=%d res=%d" % [
		p.name, id, r.taunted, r.hits, r.healed, " to=%s" % r.target.name if r.target != null else "", r.damage, r.spent,
		r.warded, r.shots.size(), " strike=%d,%d" % [roundi(r.strike.pos.x), roundi(r.strike.pos.y)] if r.strike != null else "",
		" zone=%d,%d" % [roundi(r.zone.pos.x), roundi(r.zone.pos.y)] if r.zone != null else "", Skills.cooldown_ticks(id),
		Skills.resource_of(p)])


func _on_skill_refused(slot: int, id: StringName, why: String) -> void:
	print("EVENSONG_SKILL refused key=%s skill=%s: %s" % [Skills.SLOT_KEYS[clampi(slot, 0, 3)], id, why])


func _on_skill_started(slot: int, id: StringName) -> void:
	print("EVENSONG_SKILL start key=%s skill=%s" % [Skills.SLOT_KEYS[clampi(slot, 0, 3)], id])


# --- M10a: the group prayer and meditation (offline; M10b: a session sends the tap to the host and draws its prayer) ------------

## The surface altar's prayer (offline; M10b: a session's is SessionHost.prayer), (re)made when the surface world got other data (tests swap
## worlds).
func setup_prayer() -> void:
	prayer_on = true
	if world == null or world.data == null:
		return
	if prayer == null or prayer.data != world.data:
		prayer = Prayer.new()
		prayer.setup(world.data, world_seed())


## F pressed (the key, or a bot's `pray`): pick_up as before (what it does now), and the press waits to be let go (_track_f_tap).
func _f_press() -> void:
	if player == null or not is_instance_valid(player):
		return
	# A revive done before the key is let go (the cleric's, Arena.revive_needed) takes the press: no prayer tap after it. The others' is a
	# hold (a tap there is refused, Prayer.tap_refusal); praying or meditating the tap leaves it, beside a downed player too.
	var revives: bool = player.vitals.alive() and player.prayer_role == Prayer.Role.NONE \
		and Arena.revive_needed(player) <= Config.PRAYER_TAP_MAX_TICKS and _downed_beside(player)
	_f_consumed = pick_up() or revives
	_f_down = true
	_f_ticks = 0


## Quality 12-11: F aimed at the merchant or a chest (R92: or at a villager) with a downed player in revive reach is the revive's (F held, Arena.reviver_for): their
## windows lock the player (Player.ui_locked: no F held), so with one open the hold could never run. A door or a pick up leaves the hold
## running; a way to another map is as it was.
func revive_wins(p: Player, does: FKey.Does) -> bool:
	return does in [FKey.Does.SHOP, FKey.Does.CHEST, FKey.Does.STATION, FKey.Does.VILLAGER, FKey.Does.BEAST, FKey.Does.GRINDSTONE, FKey.Does.PINWHEEL, FKey.Does.TABLE, FKey.Does.LAMP] and p.vitals.alive() and _downed_beside(p)


## A downed player lies within Config.REVIVE_REACH_PX of player `p` (F there revives, Arena.reviver_for).
func _downed_beside(p: Player) -> bool:
	for o: Player in players_on(p.data.map_id):
		if o != p and o.vitals.life == Vitals.Life.DOWN and o.sim_position.distance_to(p.sim_position) <= Config.REVIVE_REACH_PX:
			return true
	return false


## "싸우면서 일으키기" (docs/design/combat.md): F pressed for a purification in the middle of what he does is kept till that is over, for so many ticks yet. A dash
## or a blow he takes drops it. With the attack held down it is refused as ever: that gives way to nobody but a fallen friend (Player._fallen_beside).
var _channel_kept: int = 0


func _keeps_channel() -> bool:
	_channel_kept = player._busy_left() + 2 if player.mid_action() and not player.vitals.staggered() and not Input.is_action_pressed(&"use_item") else 0
	return _channel_kept > 0


func _step_kept_channel() -> void:
	if _channel_kept <= 0 or player == null or not is_instance_valid(player):
		return
	_channel_kept -= 1
	if not player.vitals.alive() or player.vitals.dashing() or player.vitals.staggered() or player.ui_locked:
		_channel_kept = 0
	elif not player.mid_action():
		_channel_kept = 0
		if _pressed(player, Aim.target_cell(player.sim_position, player.aim_sector)) == FKey.Does.CHANNEL:
			pick_up()
	elif _channel_kept == 0:
		say_refused(Skills.WHY_BUSY)  # he went on with something else


## Once a tick after the local player's frame: an F press still held counts its ticks (past Config.PRAYER_TAP_MAX_TICKS it is a
## hold, never a tap: the altar's lift, a revive, giving up); let go within them and taken by nothing it is the prayer's tap.
func _track_f_tap() -> void:
	_step_kept_channel()
	if not _f_down or player == null or not is_instance_valid(player):
		return
	var held: bool = Input.is_action_pressed(&"interact") if _in_session() else player.interact_held
	if held:
		_f_ticks += 1
		if _f_ticks > Config.PRAYER_TAP_MAX_TICKS:
			_f_down = false
			_say_lift_refused()  # 2-3
		return
	_f_down = false
	if not _f_consumed:
		prayer_tap(player)


## Player `p` tapped F (PROVISIONAL README "M10a F"): at the surface altar's circle (or praying, meditating) it is the prayer's
## (Prayer.tap: start, join, leave, meditate; refusals logged). Elsewhere, down or dead it is nothing. M10b: in a session the local
## player's tap goes to the host as a PRAY request when this machine sees it praying, meditating or in the circle (the host runs
## Prayer.tap on its own state; its events come back). Returns what the tap did (null: no prayer tap, or a session's).
func prayer_tap(p: Player) -> Prayer.Tapped:
	if p == null or not is_instance_valid(p) or not p.vitals.alive():
		return null
	if _in_session():
		if p == player and (p.prayer_role != Prayer.Role.NONE or Prayer.in_circle(p.data, p.sim_position)):
			net.queue_op(request(NetProtocol.Op.PRAY))
			print("EVENSONG_PRAYER tap who=%s (to the host)" % p.name)
		return null
	if not prayer_on or prayer == null or p.data != prayer.data:
		return null
	var id: int = p.get_instance_id()
	if not prayer.is_member(id) and not prayer.is_meditating(id) and not Prayer.in_circle(prayer.data, p.sim_position):
		return null  # away from the altar a tap is nothing to the prayer
	var t: Prayer.Tapped = prayer.tap(p, players_on(Config.MAP_SURFACE), _surface_heretics())
	if not t.ok():
		print("EVENSONG_PRAYER refused %s who=%s: %s" % [t.what, p.name, t.why])
		if p == player:
			say_refused(t.why)
	_log_prayer_events()
	return t


## One prayer tick (offline, after the combat): the --test-pray allies' taps, the prayer's step, its logs and pictures.
func step_prayer() -> void:
	if not prayer_on or prayer == null:
		return
	if prayer.data != world.data:
		setup_prayer()
	_drive_test_allies()
	prayer.step(players_on(Config.MAP_SURFACE))
	_log_prayer_events()
	_show_prayer()


## The live heretics' arena list of the surface (the prayer's combat rule).
func _surface_heretics() -> Array[HereticSim]:
	var out: Array[HereticSim] = []
	if arenas.has(Config.MAP_SURFACE):
		out.append_array(arenas[Config.MAP_SURFACE].heretics)
	return out


## The letter of --test-pray ally `a`'s script for the turn it owns now (c right, w wrong, l late, q quit; past its end the last
## one), counting each turn of its once; "" when it owns none.
func _ally_letter(a: Player) -> String:
	var id: int = a.get_instance_id()
	var script: String = _ally_scripts.get(id, "")
	if script.is_empty() or prayer == null or prayer.turn_owner != id or prayer.current_lamp() < 0:
		return ""
	if _ally_turn_seen.get(id, -1) != prayer.prayers * 100 + prayer.turn:
		_ally_turn_seen[id] = prayer.prayers * 100 + prayer.turn
		var seen: int = _ally_turns.get(id, 0)
		_ally_turns[id] = seen + 1
	var k: int = mini(_ally_turns[id] - 1, script.length() - 1)
	return script[k]


## A --test-pray ally's frame this tick (before the prayer steps): on its turn, Config.PRAYER_TEST_ANSWER_TICK into the window,
## the right direction (c), the opposite (w), or nothing (l: late); other allies and other ticks an empty frame (as before M10a).
func _ally_frame(a: Player) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	if not prayer_on or prayer == null or not _ally_scripts.has(a.get_instance_id()):
		return f
	var d: int = prayer.prompt_for(a.get_instance_id())
	if d < 0 or prayer.turn_ticks + 1 != Config.PRAYER_TEST_ANSWER_TICK:
		return f
	match _ally_letter(a):
		"c":
			f.dir = Prayer.DIR_VECTORS[d]
		"w":
			f.dir = Prayer.DIR_VECTORS[(d + 2) % 4]
	return f


## The --test-pray allies' taps (before the prayer steps): each joins Config.PRAYER_TEST_JOIN_TICK (+ its index x the step) into a
## gather; one whose letter for its turn is q taps again (leaves) as that turn opens.
func _drive_test_allies() -> void:
	if _ally_scripts.is_empty() or prayer == null:
		return
	for a: Player in allies:
		if not is_instance_valid(a) or not _ally_scripts.has(a.get_instance_id()):
			continue
		var id: int = a.get_instance_id()
		var k: int = allies.find(a)
		if prayer.phase == Prayer.Phase.GATHER and not prayer.is_member(id) \
				and prayer.phase_ticks == Config.PRAYER_TEST_JOIN_TICK + k * Config.PRAYER_TEST_JOIN_STEP:
			prayer_tap(a)
		elif prayer.prompt_for(id) >= 0 and prayer.turn_ticks == 0 and _ally_letter(a) == "q":
			prayer_tap(a)


## The prayer this machine shows: offline its own (M10a), a host its session's (M10b: SessionHost.prayer), a client the mirror of
## the host's (NetPrayer.mirror); null before there is one.
func shown_prayer() -> Prayer:
	if net != null and net.role == NetSession.Role.HOST and net.host != null:
		return net.host.prayer
	if net != null and net.role == NetSession.Role.CLIENT and net.client != null:
		return net.client.prayer_net.mirror
	return prayer if prayer_on else null


## The prayer's pictures (offline; M10b: a host's and a client's too, show_prayer_from): the lamps on the altar while it is shown,
## the circle while it runs, every player's mark and the local player's turn prompt on the HUD (a client: its own window, from when
## its turn's event came, and the key it sent until the host's result).
func _show_prayer() -> void:
	var pr: Prayer = shown_prayer()
	if pr == null or world == null or world.data == null:
		return
	var on: bool = pr.data == world.data
	var prompt: int = -1
	var left: int = 0
	var sent: int = -1
	var everyone: Array[Player] = []
	if player != null and is_instance_valid(player):
		everyone.append(player)
		if net.role == NetSession.Role.CLIENT and net.client != null:
			var np: NetPrayer = net.client.prayer_net
			prompt = np.prompt(net.tick)
			left = np.window_left(net.tick)
			sent = np.sent(net.tick)
		elif pr.window_left() > 0:
			prompt = pr.prompt_for(player.get_instance_id())  # the host's own window (its lag allowance is the remote clients')
			left = pr.window_left()
	if _in_session():
		for slot: int in net.slots():
			var q: Player = net.members[slot].player
			if q != player and q != null and is_instance_valid(q):
				everyone.append(q)
	else:
		everyone.append_array(allies)
	show_prayer_from(pr, on, world, prayer_view, everyone, player, hud, prompt, left, sent)
	_say_prayer(pr, on)


## Playtest 12-11 (together-3, together-9): what the shown prayer `pr` did, said on the HUD from its state, so offline, on a host and on a
## client (its mirror) alike: its gather to everyone on the surface (the cleric's own words: its F would stop it), how it ended (the
## lamps and the zeal to who was in it, that it ended to the others), a stop, and a gather nobody joined (the cleric meditates instead:
## Prayer._gathered_alone). Only what began or ended within PRAYER_SAID_TICKS is said (a client's snapshot replays an older one); a new
## Prayer (a session, a test's world, a client's mirror cleared) is taken as it stands, unsaid. `on`: it is this world's.
func _say_prayer(pr: Prayer, on: bool) -> void:
	if pr != _said_prayer:
		_said_prayer = pr
		_said_number = pr.prayers
		_said_last = pr.last
		_said_member = false
		_said_cleric = false
	var id: int = player.get_instance_id() if player != null and is_instance_valid(player) else 0
	var here: bool = on and hud != null and current_map == Config.MAP_SURFACE
	if pr.running() and pr.prayers != _said_number:
		_said_number = pr.prayers
		if here and pr.phase == Prayer.Phase.GATHER and pr.phase_ticks <= PRAYER_SAID_TICKS:
			hud.note(NamesKo.prayer_opens(pr.cleric_id == id))
	if pr.last != _said_last and pr.last != null:
		_said_last = pr.last
		var r: Prayer.Result = pr.last
		if here and pr.shown_until - pr.clock >= Config.PRAYER_RESULT_SHOW_TICKS - PRAYER_SAID_TICKS:
			if r.stopped and r.why == Prayer.WHY_NOBODY:
				if not pr.is_meditating(_said_cleric_id):
					hud.note(NamesKo.PRAYER_NOBODY_ENDED)
				else:
					hud.note(NamesKo.PRAYER_NOBODY if _said_cleric else NamesKo.PRAYER_NOBODY_OTHERS)
			elif r.stopped:
				hud.note(NamesKo.PRAYER_STOPPED)
			else:
				hud.note(NamesKo.prayer_done(r, _said_member))
	if pr.running():
		_said_member = pr.is_member(id)
		_said_cleric = pr.cleric_id == id
		_said_cleric_id = pr.cleric_id


## Draws prayer `pr` (`on`: it is world `w`'s): the lamps on its altar while it is shown, the circle (`view`) while it runs, the marks
## over the heads of `everyone` (none of the turn's arrow over `local`, this machine's own player), and on `hud` the local player's
## prompt `prompt` (Prayer.Dir, -1 = none) with `left` ticks of its window and the key it sent `sent` (-1 = none). M10-fix: and the
## lamps' grid while `local` is at the altar (it prays, meditates, or stands within Config.PRAYER_HUD_LAMPS_REACH_PX). Main every
## tick.
static func show_prayer_from(pr: Prayer, on: bool, w: GameWorld, view: PrayerView, everyone: Array[Player], local: Player, h: Hud,
		prompt: int, left: int, sent: int) -> void:
	var looks: PackedInt32Array = PackedInt32Array()
	if on and pr.showing():
		for i: int in Config.PRAYER_TURNS:
			looks.append(Altar.lamp_look(pr.lamps[i], pr.clock - pr.lamp_ticks[i], i == pr.current_lamp()))
	if w.altar != null:
		w.altar.show_lamps(looks)
	var circle: bool = on and pr.running() and w.data.altar_rect.has_area()
	view.show_circle(circle, w.data.altar_center_px() if circle else Vector2.ZERO, PrayerView.shift_for(pr.phase, pr.phase_ticks))
	for q: Player in everyone:
		if is_instance_valid(q):
			show_prayer_mark(pr, q, on, local)
	if h != null:
		h.show_prayer_prompt(prompt if on else -1, left)
		h.show_prayer_sent(sent if on else -1)
		var near: bool = at_altar(pr, w.data, local)
		h.show_prayer_lamps(looks if near else PackedInt32Array())
		h.show_prayer_turn(turn_class(pr, local) if on and near else "")  # playtest 12-11 (together-3)


## Playtest 12-11 (together-3): the class whose turn is open in prayer `pr` when it is not `local`'s (its own prompt says what to do), else "".
static func turn_class(pr: Prayer, local: Player) -> String:
	if pr.current_lamp() < 0 or local == null or not is_instance_valid(local) or pr.turn_owner == local.get_instance_id():
		return ""
	var owner: Player = pr.person(pr.turn_owner)
	return owner.class_id() if owner != null and owner.character != null else ""


## M10-fix: whether this machine's own player `local` is at prayer `pr`'s altar on map data `d` (the HUD's lamps grid): it prays or
## meditates there, or its feet are within Config.PRAYER_HUD_LAMPS_REACH_PX of the altar's centre.
static func at_altar(pr: Prayer, d: WorldData, local: Player) -> bool:
	if local == null or not is_instance_valid(local) or d == null or not d.altar_rect.has_area():
		return false
	var id: int = local.get_instance_id()
	if pr.is_member(id) or pr.is_meditating(id):
		return true
	return local.data == d and local.sim_position.distance_to(d.altar_center_px()) <= Config.PRAYER_HUD_LAMPS_REACH_PX


## Player `q`'s mark over its head: its turn's arrow (not over this machine's own player `local`: its HUD shows the larger prompt,
## and the arrow over its head would cover the altar's lamp being answered when it stands south of it; the others see it there),
## the joined ring for a while after it joined, the meditation's ring and bar, the left ring for a while after it left, else none.
static func show_prayer_mark(pr: Prayer, q: Player, on: bool, local: Player) -> void:
	var id: int = q.get_instance_id()
	var d: int = pr.prompt_for(id) if on and q != local else -1
	var up: bool = not q.effect_marks.shown.is_empty()  # above the effect marks when it shows some
	var joined: int = pr.joined_at.get(id, -Config.PRAYER_JOINED_MARK_TICKS)
	if d >= 0:
		q.prayer_mark.show_mark(PrayerMark.Kind.TURN, d, 0, up)
	elif on and pr.phase == Prayer.Phase.GATHER and pr.is_member(id) and pr.clock - joined < Config.PRAYER_JOINED_MARK_TICKS:
		# R82 (together-9): the gather's own (it can end at the last join now, PRAYER_GATHER_EARLY): the turns' marks take over
		q.prayer_mark.show_mark(PrayerMark.Kind.JOINED, -1, 0, up)
	elif on and pr.is_meditating(id):
		q.prayer_mark.show_mark(PrayerMark.Kind.MEDITATE, -1, PrayerMark.bar_fill(pr.meditation_ticks(id)), up)
	elif on and pr.left_at.has(id) and pr.clock - pr.left_at[id] < Config.PRAYER_LEFT_MARK_TICKS:
		q.prayer_mark.show_mark(PrayerMark.Kind.LEFT, -1, 0, up)
	else:
		q.prayer_mark.show_mark(PrayerMark.Kind.NONE)


## While the local player prays, a panel (crafting, a chest, the shop) does not open (logged). Returns whether it refused.
func _praying_refuses(what: String) -> bool:
	if player != null and is_instance_valid(player) and player.prayer_role == Prayer.Role.PRAYING:
		print("EVENSONG_PRAYER refused %s who=%s: %s" % [what, player.name, Skills.WHY_PRAYING])
		say_refused(Skills.WHY_PRAYING)
		return true
	return false


func _on_prayer_refused(what: String) -> void:
	print("EVENSONG_PRAYER refused %s who=%s: %s" % [what, player.name if player != null else "?", Skills.WHY_PRAYING])
	say_refused(Skills.WHY_PRAYING)


## The name of the player with node instance id `id` the prayer met (for the logs).
func _prayer_name(id: int) -> String:
	var p: Player = prayer.person(id) if prayer != null else null
	return str(p.name) if p != null and is_instance_valid(p) else str(id)


## Prints the prayer's events since the last call (EVENSONG_PRAYER) and clears them.
func _log_prayer_events() -> void:
	if prayer == null:
		return
	for e: Prayer.Event in prayer.events:
		var who: String = _prayer_name(e.who)
		match e.what:
			"start":
				print("EVENSONG_PRAYER start who=%s faith=%d directions=%s" % [who, prayer.people[e.who].skills.resource,
					Prayer.keys_of(prayer.directions)])
			"join":
				print("EVENSONG_PRAYER join who=%s members=%d" % [who, prayer.members.size()])
			"leave":
				print("EVENSONG_PRAYER left who=%s why=%s members=%d" % [who, e.why, prayer.members.size()])
			"stop":
				print("EVENSONG_PRAYER stopped why=%s lit=%d (nothing given, no faith spent)" % [e.why, prayer.lit_count()])
			"turn":
				print("EVENSONG_PRAYER turn %d who=%s dir=%s" % [e.turn, who, Prayer.DIR_KEYS[e.dir]])
			"answer":
				print("EVENSONG_PRAYER answer turn=%d who=%s %s lamp=%s" % [e.turn, who, e.why,
					Prayer.LAMP_NAMES[prayer.lamps[e.turn]]])
			"end":
				var r: Prayer.Result = prayer.last
				print("EVENSONG_PRAYER end lit=%d participants=%d zeal=%d%% ticks=%d faith=%d%s" % [r.lit, r.participants,
					r.zeal_pct, Config.PRAYER_ZEAL_TICKS if r.zeal_pct > 0 else 0, r.faith,
					"" if r.why.is_empty() else " (%s: nothing given)" % r.why])
			"meditate":
				print("EVENSONG_PRAYER meditate who=%s ticks=%d" % [who, Config.MEDITATE_TICKS])
			"meditated":
				print("EVENSONG_PRAYER meditated who=%s zeal=%d%% ticks=%d" % [who, Config.MEDITATE_ZEAL_PCT,
					Config.MEDITATE_ZEAL_TICKS])
			"broken":
				print("EVENSONG_PRAYER meditation broken who=%s: %s" % [who, e.why])
	prayer.events.clear()


# --- M5a: farming (offline) -------------------------------------------------------------------------------

## A farm for every map (offline only, like the arenas; M5c: a session's farms are the host's, SessionHost.farm_of).
func setup_farming() -> void:
	farming_on = true
	for id: int in worlds:
		ensure_farm(id)


## Map `id`'s farm, (re)made when missing or when its world got other data (tests swap worlds).
func ensure_farm(id: int) -> bool:
	var w: GameWorld = _live_world(id)
	if not farming_on or w == null or w.data == null:
		return false
	if not farms.has(id) or farms[id].data != w.data:
		farms[id] = Farm.new(w.data)
		farms[id].stage_ticks_base = CliOptions.current().test_crop_ticks  # M5c: 0 unless --test-crop-ticks
	return true


## One farm tick on every map (Config.FARM_RUNS_WITHOUT_PLAYERS; false: only where a player is), in map order; the
## edits go into each map's world.
func step_farms() -> void:
	if not farming_on:
		return
	var ids: Array[int] = []
	ids.assign(worlds.keys())
	ids.sort()
	for id: int in ids:
		if not ensure_farm(id):
			continue
		if not Config.FARM_RUNS_WITHOUT_PLAYERS and players_on(id).is_empty():
			continue
		var w: GameWorld = worlds[id]
		farms[id].rain = id == Config.MAP_SURFACE and weather().waters()
		for e: EditLog.WorldEdit in farms[id].step():
			var was: Farming.Field = Farming.field_at(w.data, e.cell)
			w.apply_edit(e)
			_log_field_change(was, Farming.Field.of(e.value), e.cell)


func _log_field_change(was: Farming.Field, now: Farming.Field, c: Vector2i) -> void:
	if was == null or now == null or now.kind == Farming.KIND_NONE:
		return
	if now.stage != was.stage:
		print("EVENSONG_FARM grew at=%d,%d crop=%s stage=%d" % [c.x, c.y, Farming.CROP_NAMES[now.kind], now.stage])
	if now.withered != was.withered:
		print("EVENSONG_FARM %s at=%d,%d crop=%s stage=%d" % ["withered" if now.withered else "revived", c.x, c.y,
			Farming.CROP_NAMES[now.kind], now.stage])


## The hoe's / the watering can's landing frame, or the sickle's on a crop (Farming.is_harvest_swing), for player `p`
## on the local player's map.
func farm_impact(p: Player, item: StringName, target: Vector2i) -> void:
	if not ensure_farm(current_map):
		return
	var farm: Farm = farms[current_map]
	if item == Farming.HOE:
		_apply_farm(farm, farm.till(p.sim_position, target), "till", target, p)
		return
	var what: String = "water" if item == Farming.WATERING_CAN else "harvest"
	var r: Farm.Result = farm.tend(what, p, p.sim_position, target)
	_apply_farm(farm, r, what, target, p)
	for c: Vector2i in Farming.beside(p, target) if r.ok() else [] as Array[Vector2i]:
		var too: Farm.Result = farm.tend(what, p, Farm.next_to(c), c)
		if too.ok():
			_apply_farm(farm, too, what, c, p)


func _apply_farm(farm: Farm, r: Farm.Result, what: String, cell: Vector2i, p: Player) -> void:
	var w: GameWorld = _world_of(p)
	if w == null:
		w = current_world()
	if not r.ok():
		print("EVENSONG_FARM %s refused at=%d,%d class=%s: %s" % [what, cell.x, cell.y, p.class_id(), r.why])
		if p == player:
			say_refused(r.why, "", what == "plant")
		return
	for e: EditLog.WorldEdit in r.edits:
		w.apply_edit(e)
	var f: Farming.Field = Farming.field_at(farm.data, cell)
	var line: String = "EVENSONG_FARM %s at=%d,%d class=%s" % [what, cell.x, cell.y, p.class_id()]
	if what == "harvest":
		line += " item=%s count=%d grade=%s seeds=%d dropped=%d lost=%d" % [r.item, r.count, ItemDB.GRADE_NAMES[r.grade],
			r.seeds, r.dropped, r.lost]
	elif what == "plant":
		line += " item=%s" % r.item
	print(line + (" field=%s" % f.describe() if f != null else " field=none"))


## --test-field (screenshots, tests): fields put down on the start map at the start, past the farming rules (outside the
## light too) but never next to ash (the terrain rule). The farm takes them as they are; one there withers on its first
## tick if it is outside the light or next to corruption.
func apply_test_fields(entries: Array[Array]) -> void:
	if not ensure_farm(current_map):
		return
	put_test_fields(current_world(), farms[current_map], entries)


## The --test-field entries into world `w` (data and views, no edit log) and its farm `farm` (M5c: the host's start too).
static func put_test_fields(w: GameWorld, farm: Farm, entries: Array[Array]) -> void:
	for entry: Array in entries:
		var c: Vector2i = entry[0]
		var kind: int = entry[1]
		var stage: int = entry[2]
		var is_wet: bool = entry[3]
		var fast: bool = entry[4]
		if not w.data.in_bounds(c) or (w.data.terrain_at(c) != Terrain.SOIL and not w.data.can_set_terrain(c, Terrain.SOIL)):
			print("EVENSONG_FARM test field refused at=%d,%d: not soil, cannot be (ash next to it)" % [c.x, c.y])
			continue
		w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.SOIL))
		var f: Farming.Field = Farming.Field.new(kind, stage, is_wet, fast)
		w.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, f.value()))
		farm.sync_cell(c)


# --- M5b: purification and moving the altar (offline) -------------------------------------------------------------

func _connect_purify(p: Player) -> void:
	for pair: Array in [[p.channel_started, _on_channel_started], [p.channel_done, _on_channel_done],
			[p.channel_broken, _on_channel_broken], [p.purify_refused, _on_purify_refused],
			[p.altar_place_requested, _on_altar_place_requested]]:
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if not sig.is_connected(handler):
			sig.connect(handler)


## Holy water's effect frame for player `p` on tile `target` (Purify.pour: checked again, one used, the area purified).
func holy_water_impact(p: Player, target: Vector2i) -> void:
	var w: GameWorld = _world_of(p)
	if w == null:
		return
	var r: Purify.Result = Purify.pour(w.data, p.sim_position, p.inventory, p.action_slot, target)
	p.bottles_used += int(r.ok())
	apply_purify(w, r, "holy water", target, p)


## R89: a dust's effect frame for player `p` on tile `target` (Dust.use).
func dust_impact(p: Player, item: StringName, target: Vector2i) -> void:
	var w: GameWorld = _world_of(p)
	if w == null:
		return
	var r: Dust.Result = dust_of(w).use(p.sim_position, p.inventory, p.action_slot, item, target)
	if not r.ok():
		if p == player:
			say_refused(r.why)
		return
	for e: EditLog.WorldEdit in r.edits:
		w.apply_edit(e)
	var out: int = arenas[w.map_id].douse_on(r.douses, p.get_instance_id()) if ensure_combat(w.map_id) else 0
	print("EVENSONG_DUST %s at=%d,%d tiles=%d%s" % [item, target.x, target.y, r.cells.size(), " fires=%d" % out if out > 0 else ""])


## R89 (offline): the changed ground by map.
var dusts: Dictionary[int, Dust] = {}


func dust_of(w: GameWorld) -> Dust:
	if not dusts.has(w.map_id) or dusts[w.map_id].data != w.data:
		dusts[w.map_id] = Dust.new(w.data)
	return dusts[w.map_id]


## One tick of the changed ground (what goes back), in map order.
func step_dusts() -> void:
	for id: int in worlds:
		var w: GameWorld = worlds[id]
		if w == null or w.data == null:
			continue
		for e: EditLog.WorldEdit in dust_of(w).step(_dust_bodies.bind(id), bodies_on.bind(id)):
			w.apply_edit(e)


## Everyone changed ground may not go back under (the host's: SessionHost.bodies_but).
func _dust_bodies(map_id: int) -> Array[Vector2]:
	var out: Array[Vector2] = altar_bodies(map_id)
	out.append_array(heretics_on(map_id))
	return out


## R89: the ore near the local player shows on this machine's screen, and he is told of what is out of the picture (`pictured`, of world px: a test's own).
func sense_ore(pictured: Callable = View3D.pictured) -> void:
	var w: GameWorld = current_world()
	if w == null or w.dust_view == null:
		return
	var ores: Array[Vector2i] = Dust.ores_near(w.data, player.sim_position)
	w.dust_view.sense(ores, BuriedRoom.sensed(w.data, player.sim_position))
	var away: Array[Vector2i] = ores.filter(func(c: Vector2i) -> bool: return not pictured.call(Dust.middle_of(c)))
	var to: Vector2i = Dust.to_tell(w.data, player.sim_position, player.class_id(), ores, away)
	var off: Vector2 = Dust.middle_of(to) - player.sim_position
	hud.note(NamesKo.sensed(ores.size(), away.size(), Walls.ORE_ITEMS[Walls.ore_at(w.data, to)], Procession.compass(off), maxi(roundi(off.length() / Config.TILE), 1)) if to != Walls.NO_CELL
		else NamesKo.sensed(ores.size()))


## A purification's edits go into world `w` (data and views), the purified tiles flash, the arena follows the corruption
## (Arena.sync_world: its spawn tiles), and a log line.
func apply_purify(w: GameWorld, r: Purify.Result, what: String, cell: Vector2i, p: Player) -> void:
	if not r.ok():
		print("EVENSONG_PURIFY %s refused at=%d,%d class=%s: %s" % [what, cell.x, cell.y, p.class_id(), r.why])
		if p == player:
			say_refused(r.why)
		return
	for e: EditLog.WorldEdit in r.edits:
		w.apply_edit(e)
	w.purify_view.flash(r.cells)
	purified += r.cells.size()
	Collection.deed(p, &"purify", r.cells.size())
	Collection.deed(p, &"cleanse")
	var spawn_tiles: int = -1
	var pools: int = 0
	if ensure_combat(w.map_id):
		var after: Vector2i = arenas[w.map_id].after_purify(r.area, p.get_instance_id())  # R75: the pools on it; the spawn tiles
		pools = after.x
		spawn_tiles = after.y
	print("EVENSONG_PURIFY %s at=%d,%d class=%s tiles=%d corrupted_left=%d spawn_tiles=%d%s" % [what, cell.x, cell.y,
		p.class_id(), r.cells.size(), Purify.corrupted_count(w.data), spawn_tiles, " pools=%d" % pools if pools > 0 else ""])


func _on_channel_started(cell: Vector2i) -> void:
	print("EVENSONG_PURIFY channel start at=%d,%d class=%s ticks=%d" % [cell.x, cell.y, player.class_id(),
		Config.PURIFY_CHANNEL_TICKS])


func _on_channel_done(cell: Vector2i) -> void:
	var w: GameWorld = _world_of(player)
	if w == null:
		return
	var r: Purify.Result = Purify.channel_done(w.data, cell)
	if _in_session():  # the host purifies (after this: SessionHost._purified); that nothing was left to cleanse is said here
		if not r.ok():
			say_refused(r.why)
		return
	apply_purify(w, r, "channel", cell, player)


func _on_channel_broken(why: String) -> void:
	print("EVENSONG_PURIFY channel broken: %s" % why)


func _on_purify_refused(what: String, why: String) -> void:
	print("EVENSONG_PURIFY %s refused: %s" % [what, why])
	if what != "channel" or not _downed_beside(player):  # beside a downed friend F held raises them: no word of a purification
		say_refused(why)


## F held aimed at an altar tile (Config.ALTAR_PICKUP_HOLD_TICKS, AltarMove.pickup_refusal) picks the altar up; letting go
## or aiming away starts the count over. Then, while `p` carries it, the ghost shows where a click would put it.
## M5-fix: a frame counts only by AltarMove.hold_counts (no action, no channel running, no downed player in revive reach:
## the host's rule, so a channel can never finish while its paladin carries the altar, and a revive never lifts it).
## M10a: nor while a prayer is under way or anyone meditates at the altar (Prayer.blocks_lift, PROVISIONAL README "M10a F").
func step_altar_hold(p: Player) -> void:
	if not purify_on or p == null or not is_instance_valid(p):
		return
	var w: GameWorld = _world_of(p)
	if w == null:
		return
	if not p.carrying_altar:
		if p.interact_held and AltarMove.hold_counts(p, players_on(w.map_id)) \
				and not (prayer_on and prayer != null and prayer.blocks_lift()) \
				and AltarMove.pickup_refusal(w.data, p.class_id(), p.sim_position, p.aim_cell).is_empty():
			p.altar_hold_ticks += 1
			if p.altar_hold_ticks >= Config.ALTAR_PICKUP_HOLD_TICKS:
				pick_up_altar(p)
		else:
			p.altar_hold_ticks = 0
	_show_altar_ghost(p)


## While player `p` carries the altar the ghost shows where a click would put it down, gold where the placing rules allow
## (on this machine's world: in a session the host decides, M5c), dark red where not; nothing otherwise.
func _show_altar_ghost(p: Player) -> void:
	if ghost == null or p == null or not is_instance_valid(p):
		return
	if p == player and hud != null:  # playtest (start-3): how far F held on the altar has come (offline and in a session)
		hud.set_hold(0.0 if p.carrying_altar else float(p.altar_hold_ticks) / Config.ALTAR_PICKUP_HOLD_TICKS)
	var w: GameWorld = _world_of(p)
	if w == null or not p.carrying_altar:
		ghost.home = Rect2i()
		ghost.show_at(Rect2i(), false)
		return
	# playtest (start-3): carried in a world with the start village, its home on the plaza outlined in gold (the way back). R84 (사람이 정함):
	# in a world without the village, where it was lifted from (GameWorld.last_altar_rect; the host's edits keep it on a client too).
	ghost.home = Village.altar_home(w.data) if Village.present(w.data) else w.last_altar_rect
	var rect: Rect2i = AltarMove.place_rect(p.sim_position, p.aim_cell)
	# M7c: worked out again only when the footprint, the world, a body's or a heretic's tile change, and every
	# GHOST_RECHECK_TICKS (like the build ghost): M7b's seal check (Building.reaches from the nine new spawn slots) takes
	# about 24 ms, and done every tick it held the host below 60 ticks a second while someone carried the altar (its
	# clients' clocks then ran ahead of its states: the M5c `altar` session's other players were drawn past their newest
	# state). The host still decides the put down with the full rule (SessionHost._altar_place).
	var bodies: Array[Vector2] = bodies_on(w.map_id)
	var heretics: Array[Vector2] = heretics_on(w.map_id)
	var wild: Array[Vector2] = creatures_on(w.map_id)
	_altar_ghost_ticks += 1
	# M11 review: of the creatures only whether one is under it: their tiles change far oftener than the seal check can afford.
	var key: Array = [rect, w.revision, _altar_ghost_ticks / GHOST_RECHECK_TICKS, _cells_of(bodies), _cells_of(heretics),
		AltarMove.covers_a_body(rect, wild)]
	if key != _altar_ghost_key:
		_altar_ghost_key = key
		bodies.append_array(wild)
		_altar_ghost_ok = AltarMove.place_refusal(w.data, rect, bodies, heretics).is_empty()
	ghost.radius = WorldProgress.radius_px(w.data)  # M12a: the light the tier gives
	ghost.show_at(rect, _altar_ghost_ok)


## M7c: the carried altar's ghost: the answer, what it was worked out for, the ticks shown.
var _altar_ghost_key: Array = []
var _altar_ghost_ok: bool = false
var _altar_ghost_ticks: int = 0


## M7c: the tiles of feet `points` (a ghost's cache key).
static func _cells_of(points: Array[Vector2]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for pt: Vector2 in points:
		out.append(Aim.feet_cell(pt))
	return out


## Player `p` takes the altar out of the world and carries it (AltarMove.pickup_edits).
func pick_up_altar(p: Player) -> void:
	var w: GameWorld = _world_of(p)
	if w == null or not w.data.altar_rect.has_area():
		return
	var from: Rect2i = w.data.altar_rect
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(w.data):
		w.apply_edit(e)  # the world keeps where it stood (GameWorld.last_altar_rect: the set-down's last fallback)
	p.altar_hold_ticks = 0
	p.set_carrying_altar(true)
	print("EVENSONG_ALTAR picked up who=%s class=%s from=%d,%d" % [p.name, p.class_id(), from.position.x, from.position.y])
	if p == player and hud != null:
		hud.note(NamesKo.ALTAR_LIFTED)  # playtest (start-3): what lifting it stops, said once as it happens


var _carry_seen: bool = false
var _life_seen: int = Vitals.Life.ALIVE


## Playtest together-7 (v21, NetSession.room_changed): a player came into the room or left it: said to everyone there (its name, else its
## class), and the pause menu's list follows if it is open.
func _on_room_changed(joined: bool, name: String, class_id: String) -> void:
	print("EVENSONG_ROOM %s name=%s class=%s" % ["joined" if joined else "left", name, class_id])
	if hud != null:
		hud.note(NamesKo.room_joined(name, class_id) if joined else NamesKo.room_left(name, class_id))
	if pause_menu != null and pause_menu.is_open():
		pause_menu.refresh_room()


## Who gained a name of deeds and is still to be told of, by slot: [the character's name, class, name of deeds].
var _others_named: Dictionary[int, Array] = {}


## The others' names of deeds (NetSession.deeds_told): the pause menu's list shows them; those of `fresh` were gained just now, which is said in one line for
## all of them, when nothing else is (Hud.note_while): who won together gains together.
func _on_deeds_told(fresh: Array[int]) -> void:
	if pause_menu != null and pause_menu.is_open():
		pause_menu.refresh_room()
	if hud == null or fresh.is_empty():
		return
	var waits: bool = hud.keeps(_words_of_others)
	if not waits:
		_others_named.clear()
	for slot: int in fresh:
		_others_named[slot] = [net.names.get(slot, ""), net.members[slot].class_id, net.deeds.get(slot, &"")]
		print("EVENSONG_ROOM named slot=%d deed=%s" % [slot, net.deeds.get(slot, &"")])
	if not waits:
		hud.note_while(_words_of_others)


func _words_of_others() -> String:
	return NamesKo.others_named(_others_named.values()) if _in_session() else ""


## Playtest night-6 in a session (v21, NetSession.death_bag): the local player died and its bag fell on map `map` at `cell` (map -1: none fell),
## the host's word (offline: _on_died). The dead screen's line until the respawn, which says where it lies (_watch_respawn).
func _on_death_bag(map: int, cell: Vector2i) -> void:
	_bag_map = map
	_bag_cell = cell
	if hud != null:
		hud.dead_bag = map >= 0
	print("EVENSONG_DEATH bag told map=%d at=%d,%d" % [map, cell.x, cell.y])


## Playtest night-6 in a session: the local player up again after its death (the host respawned it; offline: _on_respawn_due) says where the
## bag lies, once.
func _watch_respawn() -> void:
	var life: int = player.vitals.life
	_respawn_due = _respawn_due + 1 if life == Vitals.Life.DEAD and player.vitals.life_ticks >= Config.RESPAWN_TICKS else 0
	if hud != null:
		var stands: bool = current_map == Config.MAP_SURFACE and world != null and world.data != null and world.data.altar_rect.has_area()
		var coming: bool = net.client != null and net.client.receiver.chunks > 0  # the host's answer: the surface is on its way
		hud.dead_waits = _respawn_due > RESPAWN_LATE_TICKS and not stands and not coming  # late for another reason than the altar: not said
	if _life_seen == Vitals.Life.DEAD and life == Vitals.Life.ALIVE and hud != null:
		hud.dead_bag = false
		if _bag_map >= 0 and (net.client != null and _bag_map != current_map or _bag_lies()):  # a client knows only its own map as it is now
			hud.note(bag_words(player.sim_position, _bag_map, _bag_cell))
			print("EVENSONG_DEATH bag said map=%d at=%d,%d" % [_bag_map, _bag_cell.x, _bag_cell.y])
		_mind_bag()
		_keep_bag()
	_life_seen = life


## playtest (start-3) in a session: the host lifts the altar (net/), so the local player's carrying flag turning on (the host's own player's, a
## client's from its state) says what pick_up_altar says offline, once as it happens.
func _note_lifted() -> void:
	var on: bool = player.carrying_altar
	if on and not _carry_seen and hud != null:
		hud.note(NamesKo.ALTAR_LIFTED)
	_carry_seen = on


## The feet of the players on map `map_id` (bodies a footprint may not cover) and of its live heretics.
func bodies_on(map_id: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for q: Player in players_on(map_id):
		if not q.vitals.dead():
			out.append(q.sim_position)
	return out


## M11 review: the feet of the live creatures on map `map_id`, as this machine has them.
func creatures_on(map_id: int) -> Array[Vector2]:
	if _in_session():
		return net.bots.creature_feet() if map_id == net.local_map() else ([] as Array[Vector2])
	return arenas[map_id].herd.feet() if arenas.has(map_id) and arenas[map_id].herd != null else ([] as Array[Vector2])


## M11 review: the bodies an altar's footprint may not cover (AltarMove.place_refusal's `bodies`): the players' and the creatures'.
func altar_bodies(map_id: int) -> Array[Vector2]:
	var out: Array[Vector2] = bodies_on(map_id)
	out.append_array(creatures_on(map_id))
	return out


func heretics_on(map_id: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if _in_session():
		return net.bots.foe_positions() if map_id == net.local_map() else out  # M5c: as this machine has them
	if arenas.has(map_id):
		for h: HereticSim in arenas[map_id].heretics:
			if h.alive():
				out.append(h.pos)
	return out


func _on_altar_place_requested(cell: Vector2i) -> void:
	place_altar(player, cell)


## Player `p` carrying the altar puts it down aiming at tile `cell` (AltarMove.place_rect / place_refusal). Returns ""
## or why not.
func place_altar(p: Player, cell: Vector2i) -> String:
	var w: GameWorld = _world_of(p)
	if w == null or not p.carrying_altar:
		return AltarMove.WHY_NO_ALTAR
	var rect: Rect2i = AltarMove.place_rect(p.sim_position, cell)
	var why: String = AltarMove.place_refusal(w.data, rect, altar_bodies(w.map_id), heretics_on(w.map_id), p.sim_position)
	if not why.is_empty():
		print("EVENSONG_ALTAR place refused at=%d,%d who=%s: %s" % [rect.position.x, rect.position.y, p.name, why])
		if p == player:
			say_refused(why)
		return why
	_put_altar(w, p, rect, "placed")
	return ""


## The carrier `p` went down: the altar comes down at the nearest allowed place around it (AltarMove.set_down_fallback:
## then ignoring the heretics, then around where it last stood, GameWorld.last_altar_rect). M5-fix: never over anything,
## and when nothing allows it (no place within Config.ALTAR_SET_DOWN_SEARCH_TILES of either) `p` keeps it (logged once;
## README "알려진 문제 (M5-fix)"). Returns whether it came down.
func set_altar_down(p: Player) -> bool:
	var w: GameWorld = _world_of(p)
	if w == null:
		return false
	var rect: Rect2i = AltarMove.set_down_fallback(w.data, p.sim_position, w.last_altar_rect, altar_bodies(w.map_id),
		heretics_on(w.map_id))
	if not rect.has_area():
		p.altar_set_down_failed = true
		print("EVENSONG_ALTAR set down failed who=%s: no place allows it, still carried" % p.name)
		return false
	_put_altar(w, p, rect, "set down")
	return true


## M5-fix: every carrier that is down or dead now sets the altar down, once a tick after the combat (offline
## _physics_process; the host's SessionHost._check_carriers). A carrier for whom no place was found tries again once it
## is up again (Player.altar_set_down_failed).
func check_carriers() -> void:
	if not purify_on:
		return
	var all: Array[Player] = [player]
	all.append_array(allies)
	for p: Player in all:
		if p == null or not is_instance_valid(p) or not p.carrying_altar:
			continue
		if p.vitals.alive():
			p.altar_set_down_failed = false
		elif not p.altar_set_down_failed:
			set_altar_down(p)


## M5-fix: world `w` has no altar and nobody here carries it (a client playing on after it lost the host while the host
## or another client carried it): it comes back where it last stood (`w.last_altar_rect`), or at the nearest place the
## placing rules allow around that (with `bodies`, ignoring heretics: the offline arena is not set up yet), or, with no
## place known (joined while it was carried), around the local player. Returns the footprint, empty when none allowed
## it (then a respawn waits as while it is carried; logged). M13a: also a loaded world saved with none (`why` says which, in the log).
func restore_altar(w: GameWorld, bodies: Array[Vector2], why: String = WHY_RESTORED_HOST_LEFT) -> Rect2i:
	var from: Vector2 = player.sim_position if player != null and is_instance_valid(player) and player.data == w.data \
		else Vector2(w.data.size * Config.TILE) / 2.0
	return restore_altar_at(w, from, bodies, why)


## restore_altar's work: where it last stood if the placing rules allow (with `bodies`), else the nearest allowed place
## around that, else around `from` (AltarMove.set_down_fallback, home first); the edits go into `w`.
static func restore_altar_at(w: GameWorld, from: Vector2, bodies: Array[Vector2], why: String = WHY_RESTORED_HOST_LEFT) -> Rect2i:
	var none: Array[Vector2] = []
	var rect: Rect2i = AltarMove.set_down_fallback(w.data, from, w.last_altar_rect, bodies, none, true)
	if not rect.has_area():
		print("EVENSONG_ALTAR restore failed: no place allows it (last stood %s)" % w.last_altar_rect)
		return rect
	for e: EditLog.WorldEdit in AltarMove.place_edits(rect):
		w.apply_edit(e)
	print("EVENSONG_ALTAR restored at=%d,%d (%s) light=%d,%d" % [rect.position.x, rect.position.y, why,
		roundi(w.data.altar_center_px().x), roundi(w.data.altar_center_px().y)])
	return rect


func _put_altar(w: GameWorld, p: Player, rect: Rect2i, what: String) -> void:
	for e: EditLog.WorldEdit in AltarMove.place_edits(rect):
		w.apply_edit(e)
	p.set_carrying_altar(false)
	ghost.show_at(Rect2i(), false)
	altar_moves += 1
	print("EVENSONG_ALTAR %s at=%d,%d who=%s light=%d,%d" % [what, rect.position.x, rect.position.y, p.name,
		roundi(w.data.altar_center_px().x), roundi(w.data.altar_center_px().y)])


## The surface's altar moved (GameWorld.altar_moved): the arena works out its light and spawn tiles again, and the
## dummies stand on the new spawn slots facing it (they stay where they were while it is carried).
func _on_altar_moved() -> void:
	if arenas.has(Config.MAP_SURFACE):
		arenas[Config.MAP_SURFACE].sync_world()
	if not world.data.altar_rect.has_area():
		if shop_on and Merchant.tile_of(world.data) != Walls.NO_CELL:
			var t: Vector2i = Merchant.tile_of(world.data)
			print("EVENSONG_SHOP merchant waits at=%d,%d: the altar is carried" % [t.x, t.y])  # M8a (PROVISIONAL)
		return
	var slot: int = 1
	for d: Character in dummies:
		if not is_instance_valid(d) or not d.name.begins_with("Dummy_"):
			continue
		d.position = world.spawn_point(slot)
		d.direction = RigData.facing_toward(d.position, world.data.altar_center_px()) as RigData.Dir
		slot += 1
	if shop_on:
		settle_merchant(world)  # M8a: the merchant goes beside the altar's new place (the same rule)


## The channels under way on the shown map, for its PurifyView (one per channelling player). Also how far the own player's would reach, before he
## begins it (_tells_reach): F's words cannot say.
func _show_purify() -> void:
	var w: GameWorld = current_world()
	if w == null or w.purify_view == null:
		return
	var list: Array[PurifyView.Channel] = []
	for q: Player in players_on(current_map):
		if q.channel_tick > 0:
			list.append(PurifyView.Channel.new(q.channel_cell, q.channel_tick, Purify.channel_reach(w.data, q.channel_cell)))
	if player != null and player.data == w.data and _offers_purify() and _tells_reach():
		var at: Vector2i = Purify.channel_centre(player.sim_position)
		list.append(PurifyView.Channel.new(at, 0, Purify.channel_reach(w.data, at)))
	if not list.is_empty() or not w.purify_view.channels.is_empty():
		w.purify_view.show_channels(list)


## Whether F's words offer the purification (_show_prompt).
func _offers_purify() -> bool:
	return hud.prompt.size() == 2 and (NamesKo.PROMPT_IN_RING.has(hud.prompt[1]) or NamesKo.PROMPT_IN_RING.values().has(hud.prompt[1]))


## Whether how far it would reach is told, by a ring and by F's words: only when it would begin, not in the middle of a walk, a swing or a flinch. Nor in
## a fight or while the ground breathes, where the circles on it are the blows to come.
func _tells_reach() -> bool:
	if hud.fighting:
		return false
	if player.vitals.life != Vitals.Life.ALIVE or player.channel_tick > 0 or player.walking or not player.channel_wait(Vector2i.ZERO).is_empty():
		return false
	var a: Arena = arena_here()
	return a == null or not a.pools.any(func(pool: Arena.Fire) -> bool: return pool.rising())


func _on_action_started(item: StringName, anim: int, target: Vector2i) -> void:
	if _in_session():
		return  # the session logs actions itself
	if Capture.is_snare(item):
		var herd: Creatures = _local_herd()  # M11b: the snare holds it from the click to the impact frame
		Capture.begin(player, herd, herd.by_id(player.action_capture) if herd != null else null)
	if CliOptions.lines():  # perf [17]
		print("EVENSONG_ACTION start item=%s action=%s facing=%s target=%d,%d" % [item, RigData.ANIM_NAMES[anim],
			RigData.DIR_NAMES[player.facing], target.x, target.y])


## M11b: --test-near-creature: a creature of `kind` out of breath beside the local player (Config.CAPTURE_TEST_NEAR_PX east), at `pct` percent HP.
func put_test_near_creature(kind: StringName, pct: int) -> void:
	var herd: Creatures = _local_herd()
	if herd == null:
		return
	herd.put_resting(kind, player.sim_position + Vector2(Config.CAPTURE_TEST_NEAR_PX, 0.0), pct)
	combat_views[Config.MAP_SURFACE].sync_creatures()


func _settle_herd() -> void:
	var herd: Creatures = arenas[Config.MAP_SURFACE].herd if arenas.has(Config.MAP_SURFACE) else null
	if herd != null:
		herd.settle()


## --test-tracks: the local player stands by this morning's tracks (RareTracks), of a `kind` (&"": the day's): the world holds the others already, and
## its altar is at the tier that kind comes at.
func put_test_tracks(kind: StringName) -> void:
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if land == null or land.data.collection == null:
		return
	for k: StringName in RareTracks.ENTRIES:
		if not kind.is_empty() and k != kind:
			land.data.collection.register(RareTracks.ENTRIES[k])
	if not kind.is_empty() and Creatures.tier_of(kind) > WorldProgress.tier_of(land.data):
		land.data.progress.altar_tier = Creatures.tier_of(kind)
		land.altar_tier_changed()
		_sync_surface_arena()
		_settle_herd()
	var prints: Array[RareTracks.Print] = RareTracks.prints(land.data, maxi(sky_day(), 0))
	if prints.is_empty():
		print("EVENSONG_TEST_TRACKS none")
		return
	var by: RareTracks.Print = prints[prints.size() / 2]
	for off: float in [1.5, -1.5, 2.5, -2.5, 0.0] as Array[float]:
		var feet: Vector2 = by.at + by.way.orthogonal() * off * Config.TILE
		var c: Vector2i = Vector2i((feet / Config.TILE).floor())
		if land.data.in_bounds(c) and land.data.blocked_grid()[c.y * land.data.size.x + c.x] == 0:
			player.teleport(feet)
			camera.follow()
			break
	print("EVENSONG_TEST_TRACKS kind=%s prints=%d at=%s" % [RareTracks.kind_of(land.data, maxi(sky_day(), 0)), prints.size(), Aim.feet_cell(by.at)])


## --test-greet: the lamp fox lives here and the local player is put where it comes out to meet him, long away (`by_it`: beside its seat).
func put_test_greet(by_it: bool) -> void:
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if land == null or land != world or land.data.collection == null:
		return
	land.data.collection.register(VillageBeasts.ENTRIES[&"lamp_fox"])
	var zone: SafeZone = SafeZone.for_world(land.data)
	var seat: Vector2i = VillageBeasts.seats(land.data, zone)[0] if zone.radius > 0.0 else Vector2i(-1, -1)
	if seat.x < 0:
		return
	var home: Vector2 = Villagers.feet(seat)
	var spots: Array[Vector2] = []
	for i: int in 16:  # from the south on, where the view shows most
		var way: Vector2 = Vector2.from_angle(PI / 2.0 + ceili(i / 2.0) * (TAU / 16.0) * (1.0 if i % 2 == 0 else -1.0))
		spots.append(home + way * 1.3 * Config.TILE if by_it else zone.center + way * (zone.radius + 2.5 * Config.TILE))
	for at: Vector2 in spots:
		if not VillageBeasts.is_way(land.data, at, at) or not by_it and VillageBeasts.way_out(land.data, zone, home, at).is_empty():
			continue
		player.teleport(at)
		camera.follow()
		step_beasts()
		if not by_it:
			beasts.put_test_away()
		print("EVENSONG_TEST_GREET seat=%s at=%s" % [seat, Aim.feet_cell(at)])
		return
	print("EVENSONG_TEST_GREET no place")


## --test-hare: the local player beside the hare (LostHare), in the room of the dungeon it sits in (LostHare.map_of), whatever the day, or `home`, in the village it lives in.
func put_test_hare(home: bool) -> void:
	if _in_session() or world_progress() == null:
		return
	if home:
		LostHare.settle(world_progress())
	elif current_map != LostHare.map_of(world_progress()):
		travel(LostHare.map_of(world_progress()))
	step_hare()
	if hare.seat.is_finite():
		for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN, Vector2.UP] as Array[Vector2]:  # below it he would hide it
			if Movement.can_stand(current_world().data, hare.seat + way * 1.3 * Config.TILE):
				player.teleport(hare.seat + way * 1.3 * Config.TILE)
				player.aim_sector = Aim.sector(-way)
				camera.follow()
				break
	print("EVENSONG_TEST_HARE home=%s seat=%s at=%s" % [home, Aim.feet_cell(hare.seat) if hare.seat.is_finite() else "none", Aim.feet_cell(player.sim_position)])


## M11b: --test-collection: the first `n` entries (table order) registered, `kills` kills counted.
func put_test_collection(n: int, kills: int) -> void:
	var col: Collection = world_collection()
	if col != null:
		col.put_test(n, kills)


## --test-hello: the local player three tiles from villager `id` (east of it, or north), where the clock has it, in its sight: it says hello.
func put_test_hello(id: StringName) -> void:
	raise_village(true)
	step_folk()
	var its: Array[VillagerView] = []
	if folk != null and world.visible:
		its.assign(folk.views.filter(func(v: VillagerView) -> bool: return v.id == id and v.visible))
	for i: int in 16 if not its.is_empty() else 0:
		var at: Vector2 = its[0].position + Vector2.from_angle(i * TAU / 16.0 - (PI / 2.0 if CliOptions.current().test_hello_north else 0.0)) * 3.0 * Config.TILE
		var c: Vector2i = Aim.feet_cell(at)
		if world.data.in_bounds(c) and not Movement.is_blocked(world.data, c) and Combat.ground_clear(world.data, its[0].position, at):
			player.teleport(at)
			camera.follow()
			hello._wait = 0  # before it walks on
			print("EVENSONG_TEST_HELLO id=%s at=%s" % [id, c])
			return
	print("EVENSONG_TEST_HELLO none")


## --test-favour: (the farmer's) the village's garden sown and dry, the local player beside villager `id` where the clock has it, and its request handed over.
## `hands`: false leaves him before that, with it in his bag.
func put_test_favour(id: StringName, hands: bool = true, sown: bool = true) -> void:
	raise_village(true)
	step_folk()
	var its: Array[VillagerView] = []
	if folk != null and world.visible:
		its.assign(folk.views.filter(func(v: VillagerView) -> bool: return v.id == id and v.visible))
	var r: VillagerTalk.Request = visit.open_request(id, world_progress()) if not its.is_empty() else null
	if r == null:
		print("EVENSONG_TEST_FAVOUR none")
		return
	var d: WorldData = world.data
	for off: Vector2i in Village.layout(Village.kind_of(d)).soil if id == &"farmer" and sown else [] as Array[Vector2i]:
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, off + Village.origin_for(d.size, Village.kind_of(d)), Farming.Field.new(1, 1).value()))
	for off: Vector2 in [Vector2(20, 0), Vector2(-20, 0), Vector2(0, 20), Vector2(0, -20)] as Array[Vector2]:
		var c: Vector2i = Aim.feet_cell(its[0].position + off)
		if d.in_bounds(c) and d.blocked_grid()[c.y * d.size.x + c.x] == 0:
			player.teleport(its[0].position + off)
			camera.follow()
			break
	player.inventory.add(r.item, r.count)
	talk_to(id)
	if hands:
		talk_to(id)
	print("EVENSONG_TEST_FAVOUR id=%s at=%s" % [id, Aim.feet_cell(player.sim_position)])


## --test-seeds: the farmer's seeds (FirstField) as he gives them, or ripe (`ripe`) and the local player by them.
func put_test_seeds(ripe: bool) -> void:
	var p: WorldProgress = world_progress()
	p.day = maxi(p.day, FirstField.FROM_DAY)
	if not ripe:
		put_test_favour(FirstField.WHO, true, false)
		return
	raise_village(true)
	p.served.append(FirstField.WHO)  # or the row would be his request's
	FirstField.give(p, player.inventory, [[Farming.SICKLE, 1]])
	var garden: Array[Vector2i] = VillageFavour._garden(world.data)
	for i: int in mini(FirstField.SEEDS, garden.size()):
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, garden[i], Farming.Field.new(Farming.seed_kind(FirstField.SEED), Farming.RIPE_STAGE).value()))
	for step: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)] as Array[Vector2i]:
		if not garden.is_empty() and not Movement.is_blocked(world.data, garden[0] + step):
			player.teleport(Villagers.feet(garden[0] + step))
			camera.follow()
			break


## --test-road: a day the pilgrim is due, with the first `n` lamps of his road standing. By day the local player stands by the next place wanted (the last
## lamp if none is), by night where he is: the pilgrim comes to the altar.
func put_test_road(n: int) -> void:
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if land == null or land.data == null:
		return
	world_progress().day = PilgrimRoad.FIRST_DAY
	for i: int in n:
		var left: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(PilgrimRoad.posts(land.data))
		var c: Vector2i = PilgrimRoad.spot(land.data, left[0]) if not left.is_empty() else Vector2i(-1, -1)
		if c.x >= 0:
			land.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_LANTERN))
	var all: Array[PilgrimRoad.Post] = PilgrimRoad.posts(land.data)
	var next: Array[PilgrimRoad.Post] = PilgrimRoad.wanted(all)
	if all.is_empty() or day_clock.ticks >= Config.DAY_TICKS or player.data != land.data or CliOptions.current().test_at != null:
		return
	var by: Vector2i = PilgrimRoad.spot(land.data, next[0]) if not next.is_empty() else all[-1].lamp
	if by.x >= 0:
		player.teleport(Arena.spawn_feet(by + Vector2i(0, 2)))
		camera.follow()


## --test-snuffer: a night after the pilgrim's with the first `n` lamps of his road standing: who puts them out is on his way, the local player by the
## outermost.
func put_test_snuffer(n: int) -> void:
	if _in_session():
		return
	put_test_road(n)
	world_progress().day += Snuffer.AFTER_DAYS
	if not ensure_combat(Config.MAP_SURFACE):
		return
	var a: Arena = arenas[Config.MAP_SURFACE]
	a.snuffer.start_for_test(a)
	if a.snuffer.him == null:
		push_warning("--test-snuffer: fewer than %d lamps of the road are lit" % Snuffer.LAMPS_LEAST)
	elif player.data == a.data and CliOptions.current().test_at == null:
		var by: Vector2 = Arena.spawn_feet(a.snuffer.lamps[0])
		for t: int in 16:
			var feet: Vector2 = by + Vector2(0.0, 4.0 * Config.TILE).rotated(TAU * t / 16.0)
			if Movement.can_stand(a.data, feet):
				player.teleport(feet)
				camera.follow()
				break


## --test-shower: the day of the world's many stars, `secs` before the first is seen (0: that day's morning, for the farmer's word).
func put_test_shower(secs: int) -> void:
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if land == null or land.data == null:
		return
	world_progress().day = StarShower.night_of(land.data.world_seed)
	if secs > 0:
		day_clock.set_ticks(StarShower.tick_of(0) - FallingStar.FALL_TICKS - secs * Config.NET_TICK_RATE)


## --test-field-hares: the morning they come (FieldHares), `secs` into it, the local player ten tiles from the field, on the altar's side.
func put_test_field_hares(secs: int) -> void:
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if land == null or land.data == null or world_progress() == null or current_map != Config.MAP_SURFACE or not FieldHares.field(land.data).is_finite():
		print("EVENSONG_TEST_HARES surface with a farmer only")
		return
	world_progress().day = FieldHares.DAY
	day_clock.set_ticks(secs * Config.NET_TICK_RATE)
	var middle: Vector2 = FieldHares.field(land.data)
	var toward: Vector2 = middle.direction_to(land.data.altar_center_px())
	for i: int in 16:
		var feet: Vector2 = Villagers.feet(Aim.feet_cell(middle + toward.rotated(PI / 16.0 * ((i + 1) / 2) * (1 if i % 2 == 0 else -1)) * 10.0 * Config.TILE))
		if Movement.can_stand(land.data, feet):
			player.teleport(feet)
			camera.follow()
			break


## --test-fireflies: the first night they come (FireflyNight), them by place `n`, the local player eight tiles off it (to the altar's side).
func put_test_fireflies(n: int) -> void:
	var land: GameWorld = _live_world(Config.MAP_SURFACE)
	if land == null or land.data == null or world_progress() == null or current_map != Config.MAP_SURFACE:
		print("EVENSONG_TEST_FIREFLIES surface only")
		return
	var p: WorldProgress = world_progress()
	p.tales.erase(FireflyNight.KEY)
	p.day = maxi(p.day, FireflyNight.FROM_DAY)
	while not FireflyNight.comes(land.data, p.day) and p.day < 1000:
		p.day += 1
	day_clock.set_ticks(FireflyNight.AT)
	fireflies.step(land.data, sky_day(), day_clock.ticks, [])
	if fireflies.spots.is_empty():
		print("EVENSONG_TEST_FIREFLIES none")
		return
	fireflies.leg = n
	var to: Vector2 = fireflies.middle(n)
	player.teleport(to + to.direction_to(land.data.altar_center_px()) * 8.0 * Config.TILE)
	camera.follow()
	print("EVENSONG_TEST_FIREFLIES day=%d at=%s" % [p.day, fireflies.spots])


## Screenshot / test flags (core/cli_options.gd).
## M11a: --test-creature: `entries` = [kind, n] rows beside the local player on the surface, on a ring of Config.CREATURE_TEST_RING_PX from
## its feet (a turn divided among them, the nearest spot on the line toward the player that can_walk and Movement allow; none: left out).
func put_test_creatures(entries: Array[Array]) -> void:
	if entries.is_empty() or not arenas.has(Config.MAP_SURFACE) or arenas[Config.MAP_SURFACE].herd == null \
			or current_map != Config.MAP_SURFACE:
		return
	arenas[Config.MAP_SURFACE].herd.put_ring(entries, player.sim_position)
	combat_views[Config.MAP_SURFACE].sync_creatures()


func _apply_test_options(options: CliOptions) -> void:
	day_clock.take_options(options)  # 2-3: --time=<hour>
	if options.start_map != Config.MAP_SURFACE:
		travel(options.start_map)
	elif options.before_way > 0 and SurfaceGen.way_to(world.data, options.before_way).has_area():
		if options.test_altar_tier < 0 and world_progress() != null:  # 2-3: --dungeon2
			world_progress().altar_tier = maxi(world_progress().altar_tier, Config.tier_to(options.before_way))
			world.altar_tier_changed()
			_sync_surface_arena()
		player.teleport(world.arrival_point(options.before_way))
		camera.follow()
	elif options.altar2:
		_start_altar2(options)
	if options.test_select > 0:
		player.inventory.select(options.test_select - 1)
	if options.test_inventory:
		hud.set_open(true)
	if options.test_aim != null:
		var aim: Vector2 = options.test_aim
		player.test_aim = aim
	if not options.test_action.is_empty():
		player.freeze_action(options.test_action[0], options.test_action[1])
	if options.test_action_lineup > -2:
		spawn_action_lineup(options.test_action_lineup)
	if options.test_at != null:
		var at: Vector2i = options.test_at
		player.teleport(Arena.spawn_feet(at))
		camera.follow()
	if options.test_at_zone != null and world.data.rare_zone != null:
		var from_mid: Vector2i = options.test_at_zone
		player.teleport(Arena.spawn_feet(world.data.rare_zone.center + from_mid))  # M11b
		camera.follow()
	for i: int in options.test_allies.size():
		var spec: Array = options.test_allies[i]  # M10a: several (the first as M4a's single --test-ally)
		var ally_class: String = spec[0]
		var ally_down: bool = spec[1]
		var ally: Player = add_ally(ally_class, ally_down)
		if i < options.test_pray.size():
			_ally_scripts[ally.get_instance_id()] = options.test_pray[i]  # M10a: --test-pray
	for q: Player in players_on(current_map):
		if options.test_start_hp.has(q.class_id()) and q.vitals.alive():
			# M9 review: offline too (the local player and the ally of that class: a hurt ally for the heal's ring in screenshots).
			q.vitals.hp = clampi(options.test_start_hp[q.class_id()], 1, Config.PLAYER_HP_MAX)
	if options.test_down:
		player.take_hit(Config.PLAYER_HP_MAX)
	if options.test_shrine_hp > 0 and arenas.has(current_map) and arenas[current_map].shrine_rect().has_area():
		arenas[current_map].shrine_hp = options.test_shrine_hp
	if arenas.has(current_map):
		WorldRules.put_test_heretics(arenas[current_map], options.test_heretics, options)
		combat_views[current_map].sync(players_on(current_map))
	put_test_creatures(options.test_creatures)  # M11a
	if not options.test_near_creature.is_empty():
		var near_kind: StringName = options.test_near_creature[0]
		var near_pct: int = options.test_near_creature[1]
		put_test_near_creature(near_kind, near_pct)  # M11b
	if options.test_collection >= 0:
		put_test_collection(options.test_collection, options.test_collection_kills)  # M11b
	if not options.test_collection_page.is_empty() and world_collection() != null:
		world_collection().put_test_page(options.test_collection_page)
	if options.test_altar_tier >= 0 and world_progress() != null:
		world_progress().altar_tier = options.test_altar_tier  # M12a: the light and the picture follow
		world.altar_tier_changed()
		_sync_surface_arena()  # M12b
		_settle_herd()
	if options.test_road >= 0 and world_progress() != null:
		put_test_road(options.test_road)
	if options.test_snuffer > 0 and world_progress() != null:
		put_test_snuffer(options.test_snuffer)
	if options.test_shower >= 0 and world_progress() != null:
		put_test_shower(options.test_shower)
		print("EVENSONG_TEST_SHOWER day=%d tick=%d" % [world_progress().day, day_clock.ticks])
	if options.test_fireflies >= 0:
		put_test_fireflies(options.test_fireflies)
	if options.test_field_hares >= 0:
		put_test_field_hares(options.test_field_hares)
	put_test_boss(options)  # M12a
	put_test_room(options)
	if not options.test_fields.is_empty():
		apply_test_fields(options.test_fields)  # M5a
	put_test_build(current_world(), options.test_build)  # M7b: pieces put down without the rules (screenshots, tests)
	if options.test_shelter:
		put_test_shelter()
	if options.test_ring:
		put_test_ring()
	if options.test_flock:
		put_test_flock()
	if options.test_scarecrow:
		put_test_tale(&"farmer")
	if options.test_grindstone:
		put_test_tale(&"smith")
	if options.test_pinwheel:
		put_test_tale(&"miller")
	if options.test_long_table:
		put_test_tale(&"innkeeper")
	if options.test_sown:
		put_test_sown()
	if options.test_dance and player.data != world.data:
		print("EVENSONG_TEST_DANCE surface only")
	elif options.test_dance:
		player.local_input = false
		if options.test_dance_px > 0.0:
			along.high = Vector2(1.0, 1.5) * options.test_dance_px
		player.teleport(Feast.point(world.data.altar_center_px(), 0.4))
	if options.test_tracks:
		put_test_tracks(options.test_tracks_of)
	if not options.test_greet.is_empty():
		put_test_greet(options.test_greet == "stroke")
	if not options.test_hare.is_empty():
		put_test_hare(options.test_hare == "home")
	if not options.test_hello.is_empty():
		put_test_hello(options.test_hello)
	if not options.test_favour.is_empty():
		put_test_favour(options.test_favour)
	if not options.test_seeds.is_empty():
		put_test_seeds(options.test_seeds == "ripe")
	for d: Vector2i in options.test_durability:
		var st: ItemStack = player.inventory.stack_at(d.x)  # M7a: a worn item for screenshots and tests
		if st != null and st.max_durability() > 0:
			st.durability = clampi(d.y, 0, st.max_durability())
			player.inventory.changed.emit()
	if options.test_wear > 0:
		equip_armor(options.test_wear - 1)
	if player.class_id() == Thief.ID:
		hud.trial = NamesKo.TRIAL
		hud.note(NamesKo.THIEF_START, Config.NOTE_GOAL_MS)
	if options.test_choice:
		choice_on = true
		player.skills.door = -1
		_fill_choice(player)
	if options.test_resource >= 0:
		player.skills.resource = clampi(options.test_resource, 0, Skills.resource_cap(player.class_id()))  # M9b
	var below: int = Config.MAP_DUNGEON if current_map == Config.MAP_SURFACE else current_map  # R75: --start-map=dungeon2
	if arenas.has(below):
		WorldRules.put_test_heretics(arenas[below], options.test_dungeon_heretics, options)
		combat_views[below].sync(players_on(below))
	if arenas.has(Config.MAP_DUNGEON2) and not options.test_dungeon2_heretics.is_empty():
		WorldRules.put_test_heretics(arenas[Config.MAP_DUNGEON2], options.test_dungeon2_heretics, options)  # 2-4b (a host: SessionHost)
		combat_views[Config.MAP_DUNGEON2].sync(players_on(Config.MAP_DUNGEON2))
	if not options.test_gear.is_empty() and not _in_session():
		GearShow.start(self, options.test_gear, options.frames, not options.screenshot.is_empty())
	marker.refresh()


## --test-ring: a ring of mushrooms that was left a day, with its herbs, at the free place on the surface nearest to the local player, and its morning's note.
## Nothing for one who is not on the surface, here and in put_test_sown.
func put_test_ring() -> void:
	if player.data != world.data:
		print("EVENSONG_TEST_RING surface only")
		return
	var d: WorldData = world.data
	var from: Vector2i = Aim.feet_cell(player.sim_position)
	var zone: SafeZone = SafeZone.for_world(d)
	var best: Vector2i = Vector2i(-1, -1)
	for y: int in d.size.y:
		for x: int in d.size.x:
			var c: Vector2i = Vector2i(x, y)
			if (best.x < 0 or (c - from).length_squared() < (best - from).length_squared()) and (WildGrowth.RING + WildGrowth.RING_HEART).all(
					func(off: Vector2i) -> bool: return WildGrowth.spot_ok(d, c + off, Terrain.GRASS, zone)):
				best = c
	print("EVENSONG_TEST_RING at=%s" % best)
	if best.x < 0:
		return
	for off: Vector2i in WildGrowth.RING + WildGrowth.RING_HEART:
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, best + off,
			WorldItems.value_of(WildGrowth.RING_OF[0] if WildGrowth.RING.has(off) else WildGrowth.HEART_OF[0])))
	player.teleport(Arena.spawn_feet(best + Vector2i(0, 5)))
	camera.follow()
	_kept_at = (Vector2(best) + Vector2(0.5, 0.5)) * Config.TILE
	_ring_due = true
	_note_ring()


## --test-flock: the flock of midday (NoonFlock) as if this were its first day and that hour (with --time=17000 the clock says so too), on fields picked bare,
## and the local player as many tiles below it as --test-flock-off says.
func put_test_flock() -> void:
	var p: WorldProgress = world_progress()
	if player.data != world.data or p == null:
		print("EVENSONG_TEST_FLOCK surface only")
		return
	p.day = maxi(p.day, NoonFlock.FROM_DAY)
	for c: Vector2i in WorldItems.gatherable_cells(world.data):
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0))
	for e: EditLog.WorldEdit in NoonFlock.grows(world.data, NoonFlock.AT - 1, NoonFlock.AT):
		world.apply_edit(e)
	var cells: Array[Vector2i] = NoonFlock.there(world.data, p.day)
	print("EVENSONG_TEST_FLOCK day=%d at=%s" % [p.day, cells])
	if not cells.is_empty():
		player.teleport(Arena.spawn_feet(cells[0] + Vector2i(1, CliOptions.current().test_flock_off)))
		camera.follow()


## --test-sown: what the wind sows on the next morning there is one, now, and the local player on a free tile beside it.
func put_test_sown() -> void:
	if player.data != world.data or world_progress() == null:
		print("EVENSONG_TEST_SOWN surface only")
		return
	var day: int = world_progress().day + 1
	while not WildGrowth.blew_on(world.data.world_seed, day - 1):
		day += 1
	var got: Array[EditLog.WorldEdit] = WildGrowth.sown(world.data, day)
	print("EVENSONG_TEST_SOWN at=%s" % (got[0].cell if not got.is_empty() else Vector2i(-1, -1)))
	if got.is_empty():
		return
	world.apply_edit(got[0])
	if ensure_farm(Config.MAP_SURFACE):
		farms[Config.MAP_SURFACE].sync_cell(got[0].cell)
	for off: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)] as Array[Vector2i]:
		var c: Vector2i = got[0].cell + off
		if world.data.in_bounds(c) and not Movement.is_blocked(world.data, c):
			player.teleport(Arena.spawn_feet(c))
			camera.follow()
			return


## --test-scarecrow, --test-grindstone, --test-pinwheel, --test-long-table: the morning after the favour that brings it (VillageTales.gives) of the farmer, the smith, the miller or the innkeeper (`id`; VillageTales): his
## new thing, what comes with it and the note, the local player before it.
func put_test_tale(id: StringName) -> void:
	if player.data != world.data or world_progress() == null or not VillageTales.foot(world.data, id).is_finite():
		print("EVENSONG_TEST_TALE no village here")
		return
	raise_village(true)
	world_progress().tales[id] = VillageTales.gives(id)
	world_progress().served.erase(id)
	var before: Array[StringName] = VillageTales.standing(world_progress())
	before.erase(id)
	for e: EditLog.WorldEdit in VillageTales.morning(world.data, world_progress().day):
		world.apply_edit(e)
	_tales_new = Morning.new_tales(world.data, before)
	var its: Array[Vector2i] = VillageTales.tiles(world.data, id)
	var at: Vector2i = its[0] if VillageTales.PRESSED.has(id) and not its.is_empty() else VillageTales.spots(world.data)[0]
	for off: Vector2i in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i.ZERO] as Array[Vector2i]:
		if not Movement.is_blocked(world.data, at + off):
			player.teleport(Arena.spawn_feet(at + off))
			player.aim_sector = Aim.sector(Vector2(-off))
			camera.follow()
			break
	_feast_wait = 0
	_ring_due = true
	_note_ring()
	print("EVENSONG_TEST_TALE id=%s foot=%s by=%s at=%s" % [id, VillageTales.foot(world.data, id), at, Aim.feet_cell(player.sim_position)])


## --test-shelter: a closed, lit room (its floor 5 x 3 tiles under the north wall's face) on the shown map, the nearest to the local player that makes a
## shelter outside the altar's light, and him in it. Free ground only; what rock stands where its walls go stays.
func put_test_shelter() -> void:
	var w: GameWorld = current_world()
	var d: WorldData = w.data
	var from: Vector2i = Aim.feet_cell(player.sim_position)
	var corners: Array[Vector2i] = []
	for y: int in range(1, d.size.y - 6):
		for x: int in range(1, d.size.x - 6):
			corners.append(Vector2i(x, y))
	corners.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - from).length_squared() < (b - from).length_squared())
	var zone: SafeZone = SafeZone.for_world(d)
	for at: Vector2i in corners:
		var room: Rect2i = Rect2i(at, Vector2i(5, 4))
		var door: Vector2i = at + Vector2i(2, 4)
		var feet: Vector2 = Arena.spawn_feet(at + Vector2i(2, 2))
		if zone.radius > 0.0 and feet.distance_to(zone.center) < zone.radius + 6.0 * Config.TILE or not _takes_room(d, room, door):
			continue
		var before: Array[EditLog.WorldEdit] = []
		var edits: Array[EditLog.WorldEdit] = []
		for y: int in range(room.position.y - 1, room.end.y + 1):
			for x: int in range(room.position.x - 1, room.end.x + 1):
				var c: Vector2i = Vector2i(x, y)
				if room.has_point(c):
					edits.append(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, 0))
				elif not Walls.is_wall(d, c):
					edits.append(Building.edit_for(&"door" if c == door else &"stone_wall", c))
		edits.append(Building.edit_for(&"lantern", at + Vector2i(0, 1)))
		for e: EditLog.WorldEdit in edits:
			before.append(EditLog.WorldEdit.new(e.layer, e.cell, d.get_value(e.layer, e.cell)))
			w.apply_edit(e)
		if Shelter.holds(d, at + Vector2i(2, 2)):
			player.teleport(feet)
			camera.follow()
			print("EVENSONG_TEST_SHELTER map=%d at=%s" % [d.map_id, at])
			return
		for e: EditLog.WorldEdit in before:  # by the stairs, or a boss's room
			w.apply_edit(e)
	print("EVENSONG_TEST_SHELTER map=%d no place" % d.map_id)


## Whether `room` is free ground, and where its walls go free ground or rock; the tile of its door, and the two before it, free.
static func _takes_room(d: WorldData, room: Rect2i, door: Vector2i) -> bool:
	var blocked: PackedByteArray = d.blocked_grid()
	for y: int in range(room.position.y - 1, room.end.y + 1):
		for x: int in range(room.position.x - 1, room.end.x + 1):
			var c: Vector2i = Vector2i(x, y)
			if d.get_value(WorldData.Layer.PLACEABLE, c) != WorldData.PLACEABLE_NONE \
					or blocked[y * d.size.x + x] != 0 and (room.has_point(c) or c == door or not Walls.is_wall(d, c)):
				return false
	for i: int in [1, 2] as Array[int]:
		if blocked[(door.y + i) * d.size.x + door.x] != 0:
			return false
	return true


## M7b: --test-build's pieces (entries [tile, piece item id or &"door_open"]) into world `w` without the building rules.
## M7c: a session's host does the same before anyone joins (SessionHost._setup_forests).
static func put_test_build(w: GameWorld, entries: Array[Array]) -> void:
	for entry: Array in entries:
		var bc: Vector2i = entry[0]
		var bpiece: StringName = entry[1]
		var be: EditLog.WorldEdit = Building.edit_for(bpiece, bc)
		if bpiece == &"door_open":
			be = EditLog.WorldEdit.new(WorldData.Layer.WALL, bc, Walls.pack(Walls.KIND_DOOR_OPEN, 0))
		w.apply_edit(be)


## The local class doing every body action, frozen at `frame` (-1 = each action's middle frame): a
## row facing south and a row facing east, around a point south of the altar. The local player is
## hidden there and the camera follows it.
func spawn_action_lineup(frame: int) -> void:
	for d: Character in dummies:
		d.get_parent().remove_child(d)
		d.free()
	dummies.clear()
	var center: Vector2 = world.data.altar_center_px() + Vector2(LINEUP_CENTER)
	player.teleport(center)
	player.local_input = false
	player.visible = false
	var n: int = RigData.ACTION_ANIMS.size()
	for row: int in 2:
		for i: int in n:
			var anim: int = RigData.ACTION_ANIMS[i]
			var c: Character = Character.new()
			c.name = StringName("Lineup_%s_%d" % [RigData.ANIM_NAMES[anim], row])
			c.animate = false
			c.class_id = player.class_id()
			c.direction = RigData.Dir.SOUTH if row == 0 else RigData.Dir.EAST
			c.show_action(anim, frame if frame >= 0 else RigData.frame_count(anim) / 2)
			c.position = center + Vector2((i - (n - 1) / 2.0) * LINEUP_STEP, -30 + row * 80).round()
			world.entities.add_child(c)
			dummies.append(c)
	camera.follow()


func _on_net_ended(reason: String, code: int) -> void:
	var options: CliOptions = CliOptions.current()
	var playing_on: bool = options.net_out.is_empty() and code == NetSession.EXIT_FAILED and reason == "lost the host" and player != null \
		and not _closing
	_left_save_due = false  # the end's write below covers it
	# M13b: what this machine owns, now: the host its world (and character), a client its character as the host last sent it
	# (Config.SAVE_CLIENT_ON_HOST_LOST). A refused or failed join was never live: nothing is written.
	var why: String = "host_lost" if reason == "lost the host" else ("left" if reason == "left" else "ended")
	var writes: bool = _started and (net.is_host() or _character_live) and (why != "host_lost" or Config.SAVE_CLIENT_ON_HOST_LOST)
	if playing_on:
		var saved: bool = writes and save_now(why)
		var kept: Dictionary[int, BossFight.Site] = {}
		for map: int in [Config.MAP_DUNGEON, Config.MAP_DUNGEON2, Config.MAP_DUNGEON3]:  # 2-4c: the saint's too
			var dungeon: GameWorld = _live_world(map)
			var site: BossFight.Site = BossFight.dead_site_on(dungeon.data if dungeon != null else null)  # audit 2: before its mirror goes
			if site != null:
				kept[map] = site
		get_window().title = str(ProjectSettings.get_setting("application/config/name"))  # no client any more
		net.continue_offline()  # alone now: the keys drive the player as offline, its inventory is its own
		_respawn_due = 0
		if hud != null:
			hud.dead_waits = false  # loop 12-24: only a session's tick watches it
		_go_offline_combat()
		for map2: int in kept:
			if arenas.has(map2) and arenas[map2].boss != null:
				arenas[map2].boss.keep_dead_pillars(kept[map2].hits, kept[map2].fallen)  # audit 2: as the host's fight left them
		if from_title and pause_menu != null:
			pause_menu.open_lost(saved)  # 2-4: says so and offers the start menu; 혼자 계속하기 is the rule above
		elif pause_menu != null and pause_menu.is_open():
			pause_menu.close()  # it was open over the session, which nothing stops: again as the pause of a game played alone
			pause_menu.open()
		return
	_quit_saved = _quit_saved or not writes
	_leave_ended(why, reason, code)


## The session is over: this machine's part of it is written, then the game goes back to the start menu or quits. When the write fails the
## player is asked first (_saved_to_leave), and 다시 comes back here.
func _leave_ended(why: String, reason: String, code: int) -> void:
	if not _saved_to_leave(why, _leave_ended.bind(why, reason, code)):
		return
	if from_title and not _closing:
		to_title(RoomText.ended(net, reason, code))  # 2-4: a session started from the menu ends there, with the reason
		return
	get_tree().quit(code)


## M13b (host): a client it had admitted left: the open world is written (Config.SAVE_WHEN_CLIENT_LEAVES), with the host's own character.
## M13 review: at the host's next tick (_tick_session_saves), once however many left together (each write reads the whole file back).
func _on_client_left(_slot: int) -> void:
	if Config.SAVE_WHEN_CLIENT_LEAVES and net.is_host() and not net.over and not world_name.is_empty():
		_left_save_due = true


## M13 review: the window's close button (NOTIFICATION_WM_CLOSE_REQUEST on the game's own main scene; a test's --test-close-after). A client in
## a session leaves its host first (SessionClient.begin_leave: every request it sent is the host's before its character is written; the
## session's end writes it and quits, _on_net_ended). Offline and on a host the files are written, with the death of a downed player
## (_saved_out), and the game quits; when they cannot be written the player is asked (_saved_to_leave). A second press while leaving or asked
## quits at once (_exit_tree writes what there is).
func request_close() -> void:
	if _closing:
		die_if_down()
		get_tree().quit()
		return
	_closing = true
	print("EVENSONG_SAVE close requested role=%s" % NetSession.ROLE_NAMES[net.role])
	if net.client != null and net.role == NetSession.Role.CLIENT and not net.over and net.client.begin_leave("window"):
		return
	_close_now()


func _close_now() -> void:
	if _saved_out(_close_now):
		get_tree().quit()


## _saved_to_leave for the player's own way out (the window closed, back to the start menu): once that is sure, a downed player dies (die_if_down)
## and the files are written again with it. Not before: who cannot save and goes on playing has not left, and may still be revived.
func _saved_out(again: Callable) -> bool:
	if not _saved_to_leave("quit", again):
		return false
	if not die_if_down():
		return true
	_quit_saved = false
	return _saved_to_leave("quit", again)


## The files are written while the game is still on screen, before it is left. True: go on (written: the game stops there; nothing to write; or
## the player leaves all the same). False: they could not be written; the pause menu says so and asks (PauseMenu.open_unsaved): `again` tries once more,
## leave_unsaved leaves, and while there is a game left to play (not a session that ended) it can also go on. A run nobody watches (a bot, a
## test's flags) is not asked: it leaves, and _exit_tree tries once more.
func _saved_to_leave(why: String, again: Callable) -> bool:
	if _quit_saved or _leave_anyway or not _has_saves():
		return true
	_quit_saved = save_now(why)
	get_tree().paused = _quit_saved  # quitting still runs a tick: a host would take a friend's request into a chest no file has any more
	var o: CliOptions = CliOptions.current()
	if _quit_saved or pause_menu == null or not o.bot.is_empty() or not o.net_out.is_empty() or o.test_close_after > 0:
		return true
	pause_menu.open_unsaved(again, saves != null and _save_err == SaveStore.WRITTEN_SINCE)
	return false


## The pause menu's 저장하지 않고 나가기: `leave` goes through (_exit_tree still tries once more).
func leave_unsaved(leave: Callable) -> void:
	_leave_anyway = true
	leave.call()


## The player goes on playing after a save on leaving failed.
func stay() -> void:
	_closing = false


## 2-2 (the pause menu's 저장하고 첫 화면으로): back to the start menu, which shows `why` ("" = nothing went wrong). The files are written first,
## with the death of a downed player, as a closed window would have it (_saved_out). 2-4: a host too (its clients lose the
## connection: the pause menu asked); a client leaves its host first as request_close does, or gives up a join (JoinCover's 취소), and the
## session's end comes back here (_on_net_ended).
func to_title(why: String = "") -> void:
	if net.role == NetSession.Role.CLIENT and not net.over:
		if not net.client.begin_leave("menu"):
			net.end_session("left", NetSession.EXIT_OK)
		return
	if not _saved_out(to_title.bind(why)):
		return
	TitleMenu.last_error = why
	if _started:
		TitleMenu.attempt = null  # it was played: the menu opens on its first screen, not on the room or the address
	get_tree().paused = false
	if _owns_close:
		get_tree().set_auto_accept_quit(true)
	get_tree().change_scene_to_file(TITLE_SCENE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _owns_close:
		request_close()


## M13 review (Config.LEAVE_WHILE_DOWN_DIES, ● gameplay-design §2.6): the local player leaves while down (the window closed offline or on a
## host): it dies now as if its down time ran out (the bag in the world, the gear worn), so the files written next hold the death. Returns
## whether it died. (A client's is the host's to do: its LEAVE, SessionHost._leave.) In a world no file keeps nobody dies on leaving.
func die_if_down() -> bool:
	if not Config.LEAVE_WHILE_DOWN_DIES or not _started or player == null or not is_instance_valid(player):
		return false
	if net.host != null and net.role == NetSession.Role.HOST:
		return net.host.die_on_leave(net.local)
	if world_name.is_empty():
		return false  # no file keeps this world (a client that lost its host and went on alone): its bag would be lost with it
	if _in_session() or not player.vitals.die_now():
		return false
	print("EVENSONG_DEATH died on leaving who=%s" % player.name)
	_on_died(player)
	return true


# --- M13a / M13b: saving (offline, M13b: in sessions too; README "M13a", "M13b") --------------------------------------------------------

## The seed the world's streams read (the arenas, the herd's rare zone, the prayer's directions, the death bags): the open world's own
## (loaded, or made now), else --seed as before (an unsaved start is unchanged).
func world_seed() -> int:
	if not world_name.is_empty() and world != null and world.data != null:
		return world.data.world_seed
	return CliOptions.current().world_seed


## Opens what `flags` name (--world, --character): reads the files (the file, else its .bak or .tmp: SaveStore.candidates) and
## checks --class and --seed against them. A name with no file is made later (_write_new). Returns false when a file does not load or a
## flag conflicts (EVENSONG_SAVE error; the process quits with Config.EXIT_SAVE_REFUSED or 2 unless `save_flags` came from a test); true
## otherwise (nothing named: nothing open, nothing ever written).
func open_saves(flags: CliOptions) -> bool:
	world_name = flags.world_name
	character_name = flags.character_name
	if world_name.is_empty() and character_name.is_empty():
		return true
	saves = SaveStore.new(flags.save_root())
	save_writes = not flags.no_save
	autosave_ticks = flags.test_autosave_ticks if flags.test_autosave_ticks > 0 else Config.SAVE_AUTOSAVE_TICKS
	print("EVENSONG_SAVE folder=%s writes=%s autosave=%d" % [saves.shown_root(), "on" if save_writes else "off (--no-save)",
		autosave_ticks])
	if save_writes and not _finish_saves():
		return false
	if not world_name.is_empty():
		var path: String = saves.world_path(world_name)
		var cut_off: bool = false
		if SaveStore.lone_tmp(path):
			var cut: WorldSave.Saved = WorldSave.load_from(path)
			cut_off = not cut.ok() and not cut.stands
			if cut_off and not _set_aside_cut_write(path, "world", world_name, cut.error):
				return _refuse_start("world %s does not load: %s" % [world_name, cut.error], Config.EXIT_SAVE_REFUSED)
		if not cut_off and SaveStore.exists(path):
			var s: WorldSave.Saved = WorldSave.load_from(path)
			if not s.ok():
				return _refuse_start("world %s does not load: %s" % [world_name, s.error], Config.EXIT_SAVE_REFUSED)
			if flags.seed_given and flags.world_seed != s.world_seed:
				return _refuse_start("world %s has seed %d: --seed=%d conflicts (a world keeps its seed)" % [world_name, s.world_seed,
					flags.world_seed], 2)
			if not _place_loaded(path, s.path):
				return false
			loaded = s
			_rotate_world = s.path != path + SaveStore.BAK_EXT  # loaded from its backup: the broken file is not kept as the backup
			print("EVENSONG_SAVE world loaded name=%s file=%s %s hash=%s dungeon=%s%s" % [world_name, s.path.get_file(), s.describe(),
				s.hashes[Config.MAP_SURFACE], s.hashes[Config.MAP_DUNGEON], "" if s.skipped.is_empty() else " (skipped %s)" % s.skipped])
			if not s.fitted.is_empty():
				print("EVENSONG_SAVE world fitted name=%s to this game's values: %s" % [world_name, "; ".join(s.fitted)])
		else:
			print("EVENSONG_SAVE world new name=%s seed=%d" % [world_name, flags.world_seed])
		saves.remember(path)
	if not character_name.is_empty():
		var cpath: String = saves.character_path(character_name)
		var cut_off_c: bool = false
		if SaveStore.lone_tmp(cpath):
			var cut_c: CharacterSave.Result = CharacterSave.load_from(cpath)
			cut_off_c = not cut_c.ok() and not cut_c.stands
			if cut_off_c and not _set_aside_cut_write(cpath, "character", character_name, cut_c.error):
				return _refuse_start("character %s does not load: %s" % [character_name, cut_c.error], Config.EXIT_SAVE_REFUSED)
		if not cut_off_c and SaveStore.exists(cpath):
			var r: CharacterSave.Result = CharacterSave.load_from(cpath)
			if not r.ok():
				return _refuse_start("character %s does not load: %s" % [character_name, r.error], Config.EXIT_SAVE_REFUSED)
			if not flags.class_id.is_empty() and flags.class_id != r.character.class_id:
				return _refuse_start("character %s is %s %s (a class is fixed): --class=%s conflicts" % [character_name,
					"an" if "aeiou".contains(r.character.class_id.left(1)) else "a", r.character.class_id, flags.class_id], 2)
			if not _place_loaded(cpath, r.path):
				return false
			character = r.character
			character.name = character_name
			_rotate_character = r.path != cpath + SaveStore.BAK_EXT
			print("EVENSONG_SAVE character loaded name=%s file=%s %s%s" % [character_name, r.path.get_file(), character.describe(),
				"" if r.skipped.is_empty() else " (skipped %s)" % r.skipped])
			if not r.fitted.is_empty():
				print("EVENSONG_SAVE character fitted name=%s to this game's values: %s" % [character_name, "; ".join(r.fitted)])
			var hat: StringName = CharacterSave.give_hat(character)
			if not hat.is_empty():
				print("EVENSONG_SAVE character given name=%s hat=%s (it is from before the hats)" % [character_name, hat])
		elif flags.class_id.is_empty():
			return _refuse_start("character %s does not exist: making it needs --class (its class is fixed for good)" % character_name,
				2)
		else:
			print("EVENSONG_SAVE character new name=%s class=%s" % [character_name, flags.class_id])
		saves.remember(cpath)
	return true


## A save of the open names that was cut off, or that another program blocked, is put in place before anything is read (SaveStore.finish: the
## world and the character of one save). When that cannot be done now the start is refused: what would load is older, and saving it would
## lose the newer one. Returns whether the start goes on.
func _finish_saves() -> bool:
	var paths: PackedStringArray = []
	if not world_name.is_empty():
		paths.append(saves.world_path(world_name))
	if not character_name.is_empty():
		paths.append(saves.character_path(character_name))
	_join_save()  # perf [13]
	var err: String = saves.finish(paths)
	return err.is_empty() or _refuse_start("the last save is not in place: %s" % err, Config.EXIT_SAVE_REFUSED,
		"다른 프로그램이 저장 파일을 쓰고 있습니다. 잠시 뒤 다시 해 보세요.")


## The file that loaded (`from`) is `path`'s .tmp (an older build cut off between its renames): it becomes the file now, or the next save would
## write over the only copy. With --no-save it stays. Returns whether the start goes on.
func _place_loaded(path: String, from: String) -> bool:
	if not save_writes or from != path + SaveStore.TMP_EXT:
		return true
	var err: String = SaveStore.place(path, false)
	return err.is_empty() or _refuse_start("the last save is not in place: %s" % err, Config.EXIT_SAVE_REFUSED,
		"다른 프로그램이 저장 파일을 쓰고 있습니다. 잠시 뒤 다시 해 보세요.")


## M13 review: the only file of name `name` is a .tmp that does not load (`why`): the process died in the very first write, so nothing was
## ever saved under the name. It is new again: the .tmp is set aside as <file>.tmp.broken (with --no-save it stays and the start reads
## past it). False when it cannot be moved (the start is refused, as before).
func _set_aside_cut_write(path: String, what: String, name: String, why: String) -> bool:
	if not save_writes:
		print("EVENSONG_SAVE %s %s: only a cut-off first write is there (%s); --no-save: left as it is, the name is new" % [what, name, why])
		return true
	var to: String = SaveStore.set_aside(path + SaveStore.TMP_EXT)
	if to.is_empty():
		return false
	print("EVENSONG_SAVE %s %s: only a cut-off first write was there (%s); kept as %s, the name is new" % [what, name, why, to.get_file()])
	return true


## A start that cannot go on: logged, nothing is ever written, and the process quits with `code` (a test's Main only stops: `save_flags`).
## The start menu shows `shown` (none: `why`).
func _refuse_start(why: String, code: int, shown: String = "") -> bool:
	printerr("EVENSONG_SAVE error: %s" % why)
	save_writes = false
	if save_flags == null and is_inside_tree():
		get_tree().quit(code)
	elif from_title and is_inside_tree():
		TitleMenu.last_error = "시작하지 못했습니다: %s" % (shown if not shown.is_empty() else why)  # 2-2: back to the menu, which shows why
		get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)
	return false


## The loaded world's sims (set up on its maps like a new world's a moment ago) take their saved state (WorldSave.apply_*: the map emptied,
## the herd, the boss, the fields' and stumps' timers, the shop's clock, the prayers made, the deaths, the world's age).
func _apply_loaded() -> void:
	if loaded == null:
		return
	for id: int in loaded.arenas:
		if arenas.has(id):
			WorldSave.apply_arena(arenas[id], loaded.arenas[id])
	if arenas.has(Config.MAP_SURFACE):
		WorldSave.apply_herd(arenas[Config.MAP_SURFACE].herd, loaded.herd)
	if arenas.has(Config.MAP_DUNGEON):
		WorldSave.apply_boss(arenas[Config.MAP_DUNGEON].boss, loaded.boss)
	if arenas.has(Config.MAP_DUNGEON2):
		WorldSave.apply_boss(arenas[Config.MAP_DUNGEON2].boss, loaded.boss2)  # 2-3 (a file from before it: asleep, its pillars whole)
	if arenas.has(Config.MAP_DUNGEON3):
		WorldSave.apply_boss(arenas[Config.MAP_DUNGEON3].boss, loaded.boss3)
	for id: int in loaded.farms:
		if farms.has(id):
			WorldSave.apply_farm(farms[id], loaded.farms[id])
	for id: int in loaded.forests:
		if forests.has(id):
			WorldSave.apply_forest(forests[id], loaded.forests[id])
	var sh: Shop = world_shop()
	if sh != null and loaded.has_shop_clock:
		sh.clock = loaded.shop_clock
		sh.restocks = loaded.shop_restocks
	if prayer != null:
		prayer.prayers = loaded.prayers
	deaths = loaded.deaths
	world_ticks = loaded.ticks
	day_clock.set_ticks(loaded.clock)  # 2-3 (a file from before it: the morning)
	WorldSave.apply_spread(spread, loaded.spread)  # 2-3 (a file from before it: the sources fresh, nothing spread yet)
	if arenas.has(Config.MAP_SURFACE) and arenas[Config.MAP_SURFACE].procession != null:
		arenas[Config.MAP_SURFACE].procession.from_file(loaded.procession)


## A loaded surface with no altar (no place allowed it when it was saved: WorldSave writes a carried altar put down) gets it back now, before
## anyone stands on its spawn slots: where it last stood or the nearest place the placing rules allow (restore_altar, the M5-fix rule).
func _restore_loaded_altar() -> void:
	if loaded == null or world.data.altar_rect.has_area():
		return
	world.last_altar_rect = loaded.last_altar.get(Config.MAP_SURFACE, Rect2i())
	restore_altar(world, [] as Array[Vector2], "the saved world had none")


## A world or a character named for the first time is written now (so it is there to list and to load even if the process dies), and a new
## character takes what the fresh player holds (the start weapon, --give).
func _write_new() -> void:
	var new_character: bool = not character_name.is_empty() and character == null and player != null
	if new_character:
		character = CharacterSave.from_inventory(character_name, player.class_id(), player.inventory)
		character.hair = player.character.hair_color  # 2-2
		character.outfit = player.character.outfit_color
		character.hp = CharacterSave.hp_to_save(player.vitals)  # R82 (p2-base-q2)
		character.gifts = PackedStringArray([CharacterSave.HAT_GIFT])  # made with the hats there: nothing to make up for
		_tell_keys()
	if save_writes:
		if not _save_files("new", not world_name.is_empty() and loaded == null, new_character) and hud != null:
			hud.note(_unsaved_words())  # at once, not at the first autosave


## A character made just now: his player may be new too (FirstKeys). Not a bot's.
func _tell_keys() -> void:
	if hud != null and CliOptions.current().bot.is_empty():
		hud.first_keys = FirstKeys.new()
		hud.turn_hint = TurnHint.new()


## The world or the character opened from its backup because its file is broken: the player is told (the last save's progress is missing).
func _note_backup() -> void:
	if hud != null and not (_rotate_world and _rotate_character):
		hud.note("저장 파일이 깨져 그 전 저장을 열었습니다")


## A world or a host's with the river village, on a build without its picture (Town3D.is_drawn): its walls stand unseen, so he is told.
func _note_undrawn() -> void:
	if hud == null or world == null or world.data == null or world.data.map_id != Config.MAP_SURFACE:
		return
	if Village.kind_of(world.data) == Village.Kind.RIVER and not Town3D.is_drawn(Village.Kind.RIVER):
		hud.note(NamesKo.VILLAGE_UNDRAWN, Config.NOTE_GOAL_MS)


## Whether this game writes anything (a started one with a name open, without --no-save).
func _has_saves() -> bool:
	return save_writes and _started and not (world_name.is_empty() and character_name.is_empty())


## Writes the open world and the open character now (`why`: quit, autosave, key, a test's; M13b: left, host_lost, ended), both as one save
## (_save_files). Returns whether it counts (false: nothing open, --no-save, or it failed: logged, the save before it stands). M13b: in a
## session the host writes its world (from its session's sims) and its own character; a client writes only its character, and only once
## the host's first inventory message came (_character_live); a client never writes a world (the flags refuse --world with --join).
## perf [13]: the autosave writes its files beside the game (_save_files `background`): it counts as written once its bytes are made, and its
## note and lines come when the files are in place (_end_save).
func save_now(why: String) -> bool:
	if not _has_saves():
		return false
	var background: bool = why in ["autosave", "vow", "favour"] and Config.SAVE_AUTOSAVE_BACKGROUND
	var ok: bool = _save_files(why, not world_name.is_empty() and net.role != NetSession.Role.CLIENT,
		not character_name.is_empty() and _character_live, background)
	_since_save = 0
	# 2-1a; playtest2 dungeon1-6: not over a milestone's notes (the progress, relic and call saves come after them: the goal stays the newest);
	# perf [13]: a save under way says it when its files are in place (_end_save).
	if hud != null and why != "quit" and _save_task < 0 and not (ok and why in ["progress", "relic", "vow", "call", "favour"]):
		hud.note("저장했습니다" if ok else _unsaved_words())
	return ok


## The open world's file now (WorldSave.capture of both maps and their sims; the live game untouched). M13b: a host's from its session's
## maps and sims (SessionHost.live_world).
func capture_world() -> PackedByteArray:
	if net.host != null:
		return WorldSave.capture(net.host.live_world(world_name, world_ticks))
	var live: WorldSave.Live = WorldSave.Live.new()
	live.name = world_name
	for id: int in worlds:
		var w: GameWorld = _live_world(id)
		if w != null and w.data != null:
			live.maps[id] = w.data
			live.last_altar[id] = w.last_altar_rect
	live.arenas = arenas
	live.farms = farms
	live.forests = forests
	live.prayers = prayer.prayers if prayer != null else 0
	live.deaths = deaths
	live.ticks = world_ticks
	live.clock = day_clock.ticks  # 2-3
	live.spread = WorldSave.spread_record(spread)  # 2-3 (null: none)
	live.boss2 = loaded.boss2 if loaded != null else null  # 2-3: only used when the second dungeon has no fight here
	live.boss3 = loaded.boss3 if loaded != null else null  # format-29: as boss2, when the third dungeon has no fight here (or there is none)
	var land: Arena = arenas.get(Config.MAP_SURFACE, null)
	live.procession = land.procession.record() if land != null and land.procession != null else loaded.procession if loaded != null else null
	return WorldSave.capture(live)


## Writes the open world and the open character as one save (SaveStore.write_together): what moved between the pockets and a chest is in both
## files or in neither, so when one of the two cannot be written the other is not either.
## perf [13]: `background` (the autosave): the parts are made here as always (the world's bytes at this tick, checked by its reader), then
## written by a WorkerThreadPool task; _end_save finishes it. A save already under way is waited for first, whatever this one is (review 12-12:
## its lines printed, its note not: this save says its own, so the HUD does not say "saved" twice).
func _save_files(why: String, world_too: bool, character_too: bool, background: bool = false) -> bool:
	_join_save(false)
	land_torch()
	var job: SaveJob = SaveJob.new()
	job.t0 = Time.get_ticks_usec()
	job.why = why
	job.world_too = world_too
	job.character_too = character_too
	if world_too:
		job.parts.append(_world_part(why))
		job.what.append("world " + world_name)
	if character_too:
		job.parts.append(_character_part(why))
		job.what.append("character " + character_name)
	if job.parts.has(null):
		return false
	if job.parts.is_empty():
		return true
	job.ticks = world_ticks
	job.describe = character.describe() if character_too else ""
	job.main_ms = (Time.get_ticks_usec() - job.t0) / 1000.0
	if background:
		job.background = true
		_save_job = job
		_save_task = WorkerThreadPool.add_task(_write_save.bind(job.parts), false, "autosave")
		return true
	_save_err = saves.write_together(job.parts)
	return _said_save(job, _save_err)


## perf [13]: the save task's body (a worker thread): the files only (SaveStore keeps no state the game reads meanwhile).
func _write_save(parts: Array[SaveStore.Part]) -> void:
	var t0: int = Time.get_ticks_usec()
	_save_err = saves.write_together(parts)
	_save_write_ms = (Time.get_ticks_usec() - t0) / 1000.0  # R85: read by _end_save after the task is waited for


## R85: the last background write's time (written by the task, read after it is done).
var _save_write_ms: float = 0.0


## perf [13]: the save under way, if its files are in place (`wait`: waits for them): its lines and the HUD's note (`note`).
func _end_save(wait: bool, note: bool = true) -> void:
	if _save_task < 0 or not wait and not WorkerThreadPool.is_task_completed(_save_task):
		return
	WorkerThreadPool.wait_for_task_completion(_save_task)
	_save_task = -1
	var job: SaveJob = _save_job
	_save_job = null
	job.write_ms = _save_write_ms
	var ok: bool = _said_save(job, _save_err)
	if note and hud != null and not (ok and job.why in ["vow", "favour"]):  # nothing over the fight that just began, nor over a villager's thanks
		hud.note("저장했습니다" if ok else _unsaved_words())  # 2-1a


func _unsaved_words() -> String:
	return "저장하지 못했습니다 · 다른 창에서 이어 한 저장입니다" if _save_err == SaveStore.WRITTEN_SINCE else "저장하지 못했습니다"


## perf [13]: waits for a save under way (before another save, the start's finish, quitting: `note` false, nothing more is shown).
func _join_save(note: bool = true) -> void:
	_end_save(true, note)


## What a save that wrote (`err` "": in place) says, and the backups' rotation it leaves. Returns whether it counts.
func _said_save(job: SaveJob, err: String) -> bool:
	if job.world_too:
		_rotate_world = err.is_empty() or job.parts[0].rotate
	if job.character_too:
		_rotate_character = err.is_empty() or job.parts[-1].rotate
	if not err.is_empty():
		printerr("EVENSONG_SAVE error: %s not saved (%s): %s" % [" and ".join(job.what), job.why, err])
		return false
	if not saves.unplaced.is_empty():
		print("EVENSONG_SAVE %s put in place at the next save or start (%s)" % [" and ".join(job.what), saves.unplaced])
	if job.world_too:
		# perf [13]: ms = the game's own wait; R85 (사람이 정함): write_ms = the background task's time writing the files (0: none)
		print("EVENSONG_SAVE world saved name=%s why=%s bytes=%d ticks=%d ms=%.1f write_ms=%.1f" % [world_name, job.why,
			job.parts[0].bytes.size(), job.ticks, job.main_ms if job.background else (Time.get_ticks_usec() - job.t0) / 1000.0, job.write_ms])
	if job.character_too:
		print("EVENSONG_SAVE character saved name=%s why=%s %s bytes=%d" % [character_name, job.why, job.describe, job.parts[-1].bytes.size()])
	return true


## The open world as its file, or null (logged) when its own reader would refuse it.
func _world_part(why: String) -> SaveStore.Part:
	var bytes: PackedByteArray = capture_world()
	var back: WorldSave.Saved = WorldSave.read(bytes)
	if not back.ok() or not back.fitted.is_empty():
		# Never a file its own reader refuses (it would replace a good one and rotate it into the backup), nor one this build's reader would
		# have to fit (M13 review: this build writes only what it reads exactly): the files there are kept.
		printerr("EVENSONG_SAVE error: world %s not saved (%s): the file would not load (%s); the files there are kept" % [world_name, why,
			back.error if not back.ok() else "it would need fitting: " + "; ".join(back.fitted)])
		return null
	return SaveStore.part(saves.world_path(world_name), bytes, _rotate_world)


## The open character as its file, or null (logged) like _world_part.
func _character_part(why: String) -> SaveStore.Part:
	if player == null or not is_instance_valid(player):
		return null
	var before: CharacterSave.Sheet = character
	character = CharacterSave.from_inventory(character_name, player.class_id(), player.inventory)
	character.hair = player.character.hair_color  # 2-2: the look is the body's
	character.outfit = player.character.outfit_color
	character.hp = CharacterSave.hp_to_save(player.vitals)  # R82 (p2-base-q2)
	# playtest2 menus-1b: the last bag goes with the character while it lies there, named or not; one in another world stays.
	# loop 12-24: a host's too (a client's world has no name here).
	var unnamed: bool = _bag_map >= 0
	if not world_name.is_empty() and (unnamed or _named_bag_map >= 0 and _bag_lies(_named_bag_map, _named_bag_cell)):
		character.bag_world = world_name
		character.bag_map = _bag_map if unnamed else _named_bag_map
		character.bag_cell = _bag_cell if unnamed else _named_bag_cell
	elif before != null and not before.bag_world.is_empty() and before.bag_world != world_name:
		character.bag_world = before.bag_world
		character.bag_map = before.bag_map
		character.bag_cell = before.bag_cell
	# R85 (사람이 정함): up in a dungeon of a world a file keeps (offline), it comes back there; one in another world stays.
	if not world_name.is_empty() and not _in_session() and current_map != Config.MAP_SURFACE and player.vitals.life == Vitals.Life.ALIVE:
		character.place_world = world_name
		character.place_map = current_map
	elif before != null and not before.place_world.is_empty() and before.place_world != world_name:
		character.place_world = before.place_world
		character.place_map = before.place_map
	# format-29: what the inventory does not hold. The recipe kept on the screen is the screen's (the file's until it was put back: _bind);
	# the gifts it has had and a later build's keys are the file's, and go on as they were read.
	if hud != null and _pin_restored:
		character.pinned = hud.pinned.id if hud.pinned != null else &""
		character.stays = hud.chest.stays.duplicate()  # the panel's likewise
		character.suit = hud.chest.suit.copy()
		character.loadout = hud.chest.loadout.copy()
		character.vow = vow.copy()
		character.talents = talents.copy()
	elif before != null:
		character.pinned = before.pinned
		character.stays = before.stays.duplicate()
		character.suit = before.suit.copy()
		character.loadout = before.loadout.copy()
		character.vow = before.vow.copy()
		character.talents = before.talents.copy()
	if before != null:
		character.gifts = before.gifts.duplicate()
		character.kept = before.kept.duplicate(true)
	else:
		character.gifts = PackedStringArray([CharacterSave.HAT_GIFT])  # a guest's new character: as _write_new's
	var bytes: PackedByteArray = CharacterSave.encode(character)
	var back: CharacterSave.Result = CharacterSave.read(bytes)
	if not back.ok() or not back.fitted.is_empty():
		printerr("EVENSONG_SAVE error: character %s not saved (%s): the file would not load (%s); the files there are kept" % [
			character_name, why, back.error if not back.ok() else "it would need fitting: " + "; ".join(back.fitted)])
		return null
	return SaveStore.part(saves.character_path(character_name), bytes, _rotate_character)


## M13b: a session tick. A client's player holds its character as the host has it from the host's first inventory message on: then a
## new character is written at once (its start kit is the host's) and from then on it is written like offline. The host's world ages and
## both autosave every `autosave_ticks` of their own ticks.
func _tick_session_saves() -> void:
	if net.client != null and not _character_live and net.client.inventories > 0:
		_character_live = true
		if not character_name.is_empty() and character == null and save_writes:
			_tell_keys()
			if not _save_files("new", false, true) and hud != null:
				hud.note(_unsaved_words())
	if _left_save_due:
		_left_save_due = false
		save_now("left")  # M13 review: once for every client that left since the last tick
	_tick_saves()


## One offline tick (M13b: or session tick): the world's age (a client's world is the host's), the progress and relic writes (M13 review),
## and the autosave every `autosave_ticks` of play.
func _tick_saves() -> void:
	if net.role != NetSession.Role.CLIENT:
		world_ticks += 1
	if not save_writes:
		return
	_tick_progress_saves()
	_end_save(false)  # perf [13]: an autosave written beside the game says so once it is done
	if autosave_ticks <= 0:
		return
	_since_save += 1
	if _since_save >= autosave_ticks:
		save_now("autosave")


## How many relics `inv` has, whichever boss's.
static func relics_in(inv: Inventory) -> int:
	return inv.count_of(Config.BOSS_RELIC) + inv.count_of(Config.SAINT_RELIC) + inv.count_of(Config.DEMON_RELIC)


## M13 review: offline and on a host the world (and the character) is written as soon as the world's progress changes (Config.SAVE_ON_PROGRESS:
## the boss killed, the altar raised); a client writes its character as soon as the host's inventory raised its relics
## (Config.SAVE_CLIENT_ON_RELIC), and when it paid for a boss's call or was paid back. The first tick only takes the values (a loaded world's, a test's flags). A host's
## also once a villager was served, beside the game: a guest keeps the silver in a file of his own, and a host that is killed would open the day with that
## request unanswered.
func _tick_progress_saves() -> void:
	if net.role == NetSession.Role.CLIENT:
		if not Config.SAVE_CLIENT_ON_RELIC or not _character_live or character_name.is_empty() or player == null:
			return
		var relics: int = relics_in(player.inventory)
		if _relics_seen >= 0 and relics > _relics_seen:
			save_now("relic")
		_relics_seen = relics
		var owed: int = 0
		if world_progress() != null:
			for paid: int in world_progress().paid:
				owed += int(paid & (1 << Config.CLASSES.find(player.class_id())) != 0)
		if _calls_owed >= 0 and owed != _calls_owed:
			_call_save_in = CALL_SAVE_TICKS
		_calls_owed = owed
		if _call_save_in > 0:
			_call_save_in -= 1
			if _call_save_in == 0:
				save_now("call")
		if _vow_unsaved:
			_vow_unsaved = false
			save_now("vow")
		return
	var progress: WorldProgress = world_progress()
	if not Config.SAVE_ON_PROGRESS or progress == null or world_name.is_empty():
		return
	var now: int = progress.calls * 32 + (16 if progress.boss3_defeated else 0) + progress.altar_tier * 4 + (2 if progress.boss2_defeated else 0) + (1 if progress.boss_defeated else 0)
	if _progress_seen >= 0 and net.is_host() and progress.served.size() > _served_saved:
		_favour_unsaved = true
	if _progress_seen >= 0 and net.is_host() and Belfry.given_by(progress).size() > _shares_saved:
		_favour_unsaved = true
	_served_saved = progress.served.size()
	_shares_saved = Belfry.given_by(progress).size()
	if _progress_seen >= 0 and now != _progress_seen:
		save_now("progress")
		_favour_unsaved = false
	elif _vow_unsaved:
		save_now("vow")
	elif _favour_unsaved and _save_task < 0:
		save_now("favour")
		_favour_unsaved = false
	_vow_unsaved = false
	_progress_seen = now


## Quitting (get_tree().quit(), --quit-after, a test freeing this Main): the open world and character are written, unless they just were
## (_saved_to_leave: the window closed, back to the start menu, a session's end).
func _exit_tree() -> void:
	Vow.wide = false
	if MapCam.asked:
		MapCam.asked = false
		Combat.look_from(null)
		MapCam.now = MapCam.OLD
	_join_save(false)  # perf [13]: an autosave under way is finished before anything quits
	if _started and not _quit_saved:
		_quit_saved = true
		save_now("quit")
