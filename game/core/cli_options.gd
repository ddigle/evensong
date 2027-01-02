class_name CliOptions
extends RefCounted
## Parsed user arguments (the part after "--" on the Godot command line).
##
##   --smoke                      run the smoke checks (core/smoke.gd), print one line, exit 0 / 1
##   --host[=<port>]              host a session (default port Config.DEFAULT_PORT)
##   --join=<address>[:<port>]    join a session
##   --class=<name>               local player class: paladin | miner | archer | cleric | herbalist
##                                (default Config.DEFAULT_CLASS)
##   --seed=<n>                   world seed (default Config.DEFAULT_SEED)
##   --screenshot=<file.png>      save the root viewport after --frames frames, then quit
##   --frames=<n>                 frames to wait before the screenshot (default 10)
##   --scale=<n>                  window size = 480x270 x n (ignored with --headless)
##   --keep-running               after --screenshot, keep running instead of quitting (captures
##                                of two session windows: the first one must not leave early)
##   --overlay                    start with the debug overlay on (F3 toggles it)
##   --no-evening                 start with the evening darkness and the altar light off (F4 toggles)
##   --no-village                 a new world is the plain surface, without its start village (tests, bots: Village.new_kind)
##   --village=<none|front|oak|near>  R106: the start village a new world gets (a saved world keeps its own)
##   --map=<old|new>              R110: new = a new world gets the river village (Village.Kind.RIVER; a saved world keeps its own); old = the oak village
##                                (without either: new since R130, old in a build without the river village's picture: Config.river_is_usual)
##   --look=<old|ma>              R124: ma = a new map (--map=new, or a saved river village) seen with its ground turned by 45 degrees (MapCam.MA); old = as it
##                                lies (without either: Config.NEW_MAPS_USUAL). A session's is its host's, and every guest sees it so; not with --join
##   --low                        R101: the 3D picture drawn cheaper (the settings' 화질 "가볍게")
##   --dummies                    offline: the other classes stand on the next spawn slots (tests, screenshots; R92: a plain start has none)
##   --sfx-tour[=<event>,...]     2-3: instead of the game, every sound effect (or those named) one after another by name (core/sfx_tour.gd)
##   --transport=<enet|steam>     session transport (default enet; steam is a placeholder in M1)
##   --bot=<script>               scripted input for the local player (net/net_bot.gd)
## Session test flags (tests/test_net_session.gd uses them; a human does not need them):
##   --max-players=<1..9>         host: lower the player cap (a refusal test needs fewer processes)
##   --net-out=<dir>              write <dir>/<net-name>.json and marker files; quit when the
##                                session ends (without it a client that loses the host plays on alone)
##   --net-name=<name>            instance name in logs and file names (default host / client)
##   --net-start=<n>              host: start every bot when n clients have joined (default 0 = at once)
##   --net-expect=<n>             host: finish the session when n clients have finished their bots or
##                                left (default -1 = never)
##   --net-expect-refused=<n>     host: ... and the host has refused n joins
##   --net-timeout=<sec>          quit with code 6 after this long (a stuck test cannot hang)
##   --net-lag=<ms>, --net-loss=<percent>   client: simulated round trip and loss (net/link_sim.gd)
##   --test-perturb-generator     this process generates different worlds from the same seed
##                                (SurfaceGen.test_perturb): a joiner must still get the host's world
##   --test-snapshot-chunk-bytes=<1..1024>  host: cut world snapshots into chunks this small
##                                (WorldSnapshot.chunk_bytes), so a small world streams over several ticks
## Items and actions (M2a):
##   --give=<id>[:<count>[:<grade>]],...   debug: put items into the local player's inventory at the
##                                start (ids in items/item_db.gd, grade common | fine for herbs; F5 gives
##                                the debug kit in the game). M2b: a session client asks the host for
##                                them (give requests), which the host honours only in a debug build or
##                                with --test-allow-give
##   --test-allow-give            host: honour clients' debug give requests in an exported (release)
##                                build too (session tests run the exported exe with it)
## Screenshot / test flags (M2a, offline):
##   --test-select=<1..hotbar>    select this hotbar slot at the start
##   --test-inventory             open the inventory grid (Tab) at the start
##   --test-pause                 open the pause menu (Esc) at the start: in a session, its room list (screenshots)
##   --test-aim=<dx>,<dy>         the local player aims at this offset from its feet (px) instead of
##                                the mouse, and always aims
##   --test-action=<action>[:<frame>]   the local player shows this body action frozen at a frame
##                                (frame 1-based, default the middle one)
##   --test-action-lineup[=<frame>]     the local class doing every body
##                                action (rows facing south and east) frozen at a frame (default middle)
## M3a (offline):
##   --start-map=<surface|dungeon|dungeon2|dungeon3>  start on that map (a dungeon: at its arrival point; dungeon3: --third-dungeon too; offline)
##   --bot=<script>               offline too: the bot drives the local player instead of the keys
## M4a (offline screenshot / test flags):
##   --test-at=<x>,<y>            put the local player on tile x,y of the start map (feet low in the tile)
##   --test-heretic=<x>,<y>[/<x>,<y>...]   heretics on those tiles of the start map at the start
##   --test-down                  the local player starts downed (0 HP)
##   --test-ally=<class>[:down]   a second player (no input) beside the local one, downed with :down. M10a: several,
##                                comma-separated (Main.ALLY_OFFSETS around the local player)
##   --test-shrine-hp=<n>         the dungeon shrine starts with n (1..Config.SHRINE_HP) hit points (with --start-map=dungeon)
## M4b (also in sessions: the host applies them to its arenas and members):
##   --test-heretic=...           a host puts them on the surface
##   --test-dungeon-heretic=<x>,<y>[/...]   heretics on those dungeon tiles at the start (offline, host)
##   --test-dungeon2-heretic=<x>,<y>[/...]   2-4b: and on those tiles of the second dungeon (offline, host; their kinds from --test-heretic-kind,
##                                counted from its first again)
##   --test-shrine-hp=<n>         a host's dungeon shrine starts with n hit points
##   --test-join-when=<file>      a client joins once that file is there (test_net_rites)
##   --test-no-spawns             no heretic spawns, no ambush springs, no chapel gathers (offline and host; the test heretics still come)
##   --test-start-hp=<class>:<hp>[,...]   host: members of that class start with that HP (tests: one hit
##                                downs them). M9 review: offline too (the local player and the --test-ally of that class)
## M5a (offline screenshot / test flag):
##   --test-field=<x>,<y>:<soil|healing|buff|poison>[:<stage 0..4>][:wet][:fast][/...]   tilled soil (and a crop at that
##                                stage, wet, planted by the herbalist) on those tiles of the start map at the start,
##                                past the farming rules (outside the light too; never next to ash)
## M5c (sessions: the host applies them; offline too):
##   --test-field=...             a host puts the fields into its surface at the start (late joiners get them)
##   --test-crop-ticks=<n>        ticks of growth per crop stage in place of Config.CROP_STAGE_TICKS (1..that; the
##                                herbalist's crops still grow Config.CROP_HERBALIST_GROWTH_PCT faster): a session test
##                                sees a crop ripen in seconds
## M7b (offline) / M7c (a host puts them into its surface at the start; late joiners get them):
##   --test-build=<x>,<y>:<wall|door|door_open|floor|lantern>[/...]   built pieces on those tiles, past the building rules
##   --test-shelter               a closed, lit room of 5 x 3 tiles (Shelter) on the start map, at the nearest place that takes one (out of the altar's
##                                light, off the stairs), the local player in it
##   --test-flock                 the flock of midday (NoonFlock) with what came up under it, on fields picked bare; use with --time=17000
##   --test-flock-off=N           and the local player so many tiles below it (12)
##   --test-ring                  a ring of mushrooms that was left a day, with its herbs (WildGrowth.kept), at the free place on the surface nearest to
##                                the local player, and him before it (nothing when he starts on another map)
##   --test-sown                  the sprout of the next morning after a wind (WildGrowth.sown), and the local player beside its plot (nothing when he starts
##                                on another map)
##   --test-scarecrow             the morning after the farmer's seventh favour (VillageTales): his new scarecrow, its seed, the note, and the
##                                local player before them
##   --test-grindstone            the same of the smith's: his new grindstone and the note, the local player before it (with --test-altar-tier=1 or
##                                more, which has the smithy up)
##   --test-pinwheel              the same of the miller's: his pinwheel (with --test-altar-tier=2, which has the mill up)
##   --test-long-table            the same of the innkeeper's: the table with the day's requests (with --test-altar-tier=1 or more, which has the inn up)
##   --test-dance[=<px>]          the local player goes round with the village's dance (DanceAlong), when there is one: with --seed, --time and
##                                --test-altar-tier as for the dance itself; px: how high he hops (half as much again at the rest).
##                                Nothing when he starts on another map
##   --test-tracks[=<kind>]       the local player beside this morning's tracks of a rare creature (RareTracks; with --time=<early tick>), of the
##                                kind lamp_fox, silver_stag or ash_owl (the other two are put in the world's collection for it: with --save saved so)
##   --test-favour=<villager>     the local player beside that villager (farmer, innkeeper, smith or miller; who is out at --time and lives here at
##                                --test-altar-tier), its request just handed over: what it does in return (VillageFavour; the farmer's garden is sown and dry for it)
##   --test-seeds=<given|ripe>    the second day: the farmer has given his three seeds (FirstField) just now, or they are ripe and the local player stands by
##                                them with his sickle
##   --test-hello=<villager>[:north]   the local player three tiles from that villager (as --test-favour's), who says hello to him (VillagerHello);
##                                :north: behind it, where its words may lie over him
##   --test-greet[=stroke]        the lamp fox lives in the altar's light (VillageBeasts) and runs out to meet the local player, put outside its edge, now (by
##                                night: with --time=night); =stroke: he stands beside it on its seat and it is being stroked for good.
##                                The fox is put in the world's collection for it: with --save it is saved so
## M8b (offline and a host: the world's shop):
##   --test-hare[=home]          the local player beside the hare (LostHare) in the first dungeon, whatever the day (alone); =home: beside it in the
##                                village, where it lives
##   --test-shop-restock=<n>      the shop's stock comes back every n ticks in place of Config.SHOP_RESTOCK_TICKS (1..that):
##                                a session test sees a restock in seconds (Shop.restock_ticks)
## M9b (offline screenshot / test flag):
##   --test-resource=<n>          the local player's class meter starts at n (0..100, cut to its class's cap; the herbalist has
##                                no meter: give him healing herbs with --give)
## combat.md §3 (offline and a host):
##   --test-choice[=dark]         key 3 has the skill the class chose in this world, or with none chosen its first choice skill (the collection
##                                panel, K, changes it, and what is chosen there is saved with the world); dark: the light goes down for a
##                                moment before the big blow lands (to compare). Without the flag the class's page of the world's collection
##                                opens them (Main._look_door, Skills.fill_choice). In a session
##                                the host's flag counts for everyone (NetSession.choice_on), also for a client that lost its host and
##                                plays on alone; a client's own flag does nothing
##   --test-draw=<off|all|near|held>  whether his own arrow goes with the mouse until it leaves the string (DrawAim): not at all (it flies where he pressed),
##                                all the way, no further than 45 degrees from the press, or not in the last tenth of a second (as without it, and a
##                                session's guest with all or near)
##   --test-thief                 play the thief (Thief), alone: nothing is saved, the screen says so all the while, and the flags that open or join a
##                                session, a world or a character or choose a class are refused beside it
## M9c (a host: its members):
##   --test-start-resource=<class>:<n>[,...]   that class's meter starts at n when it joins and when the bots start (0..100, cut to the cap): a session
##                                test can use a signature at once
## M10a (offline screenshot / test flag):
##   --test-pray=<letters>[,...]  one script per --test-ally in order: the ally joins every prayer's gather and answers its own
##                                turns by the letters (c right, w wrong, l late = no answer, q quit as its turn opens; past
##                                the end the last letter), so one process shows a prayer of several
## M11a (offline screenshot / test flags; M11c: a session host's too: --test-creature, --test-near-creature around its own player,
## --test-collection, --test-no-creatures):
##   --test-creature=<kind>:<n>[,...]   that many creatures of that kind (Config.CREATURES) around the local player on the surface
##                                at the start, Config.CREATURE_TEST_RING_PX from its feet, past the caps
##   --test-no-creatures          no creature spawns or respawns by itself (the test creatures still come)
## M11b (offline screenshot / test flags):
##   --test-at-zone=<dx>,<dy>     the local player stands this many tiles from the rare zone's middle tile
##   --test-near-creature=<kind>:<pct>   one creature of that kind out of breath Config.CAPTURE_TEST_NEAR_PX east of the local player, at
##                                pct percent of its HP (a snare's reach)
##   --test-collection=<n>[,<kills>]     the first n entries of Config.COLLECTION_ENTRIES registered, that many kills counted
##   --test-collection=<class>           that class's page full, its benefit lit
##   --test-road=<n>              a day the pilgrim is due, the first n lamps of his road standing (PilgrimRoad; with --time=<ticks>: by day
##                                the player stands by the next place, by night the pilgrim comes)
##   --test-snuffer=<n>           two days after that, the same: he who puts the lamps out is on his way, the player by the outermost (Snuffer; n 4 or more, with
##                                --time=night, and on the new map with --test-altar-tier=1: its first road has two; alone)
##   --test-shower[=<0..60>[:<0..1>]]   the day of the world's many stars (StarShower), so many seconds before the first is seen (5; 0: in its morning), and
##                                how far out in the picture that one sets out (Star3D.SETS_OUT); alone
##   --test-field-hares[=<s>]    the morning the hares come to the farmer's field (FieldHares), so many seconds into it (40), the player a little off it; alone
##   --test-fireflies[=<0..2>]    the first night the fireflies lead him (FireflyNight), them by that one of their places (0), the player a little off it; alone
##   --test-night-glow=<0..4>     how much of its own colours a heretic gives off at night and in a dungeon (Cards3D.OWN_LIGHT; 0: none), and the hare below
##   --test-see-through=<0..1>    from how much of the player's picture on a foe before him, who hides that, is see-through (Cards3D.HIDES; 0: none ever is)
##   --test-bits=<0..1>[:<size>]   how much lighter than itself the bits of what is picked are (Debris3D.TAKEN_LIGHT), and how much larger (1)
##   --test-hero-light=<0..9>     the most lamplight a player's picture takes, and a heretic's above ground (View3D.HERO_MOST, in a wide dungeon DEEP_MOST; 0: all there is)
##   --test-words=<1..20>        how many px of a 1080 px high window a px of names, speech, bars and numbers takes on a new map, as it is and not
##                                made whole (MapCam.letter; without it 4.6, to the next whole one of the drawn picture)
##   --test-cast-look=<0..2>      the skills' pictures as they were (0), after the rule with the forest still green (1), after the rule (2: the default; CastFx.Look)
##   --test-arc=<0..90>           from how high the look meets the blade of the paladin's, the miner's and the herbalist's blows (degrees, SkillVfx.ARC_SEEN;
##                                90: upright, facing the camera; the camera's own angle or less: level)
## M12a (offline; screenshots and tests):
##   --test-boss[=<dx>,<dy>]      start in the dungeon at the boss's room: on the tile just outside its first doorway (next to the arena,
##                                nothing wakes), or with dx,dy on the room's tile that far from the boss's home (inside: it wakes);
##                                --test-ally allies come along at their offsets
##   --test-boss-hp=<1..99999>    the boss's HP when it wakes (its max HP stays the players' scaling)
##   --test-boss-attack=<cleave|volley|burn|scatter|cross|slam|embers|fan|crush>   the boss uses only that attack (the telegraphs one at a time; three
##                                each: the leader's, the corrupted saint's, the third dungeon's; a boss without that attack draws its own)
##   --test-pillar-hits=<i>:<hits>[,...]   pillar i (1 = the first) starts with that many miner hits (its crack state)
##   --test-altar-tier=<0..Config.ALTAR_TIER_MAX>   the world's altar starts at that tier (its light, its picture)
##   (M12c: --test-boss-hp, --test-boss-attack and --test-pillar-hits work for a session's host too; 2-4c: on both bosses, the pillar hits
##   on the saint's with --boss2)
## M13a (saving, offline: README "M13a"; M13b: in sessions too, README "M13b"):
##   --world=<name>               open the saved world <name> (core/world_save.gd), or make it from --seed when there is none; it is
##                                written on quit, every Config.SAVE_AUTOSAVE_TICKS and on F9. Without it: today's unsaved world.
##                                M13b: a host too (and when a client leaves); with --join it is an error (the world is the host's)
##   --character=<name>           play the saved character <name> (core/character_save.gd: its class, inventory, armour, money),
##                                or make it with --class when there is none (a --class other than the file's is an error).
##                                M13b: a host plays it too; a client brings it to the host (the sheet) and writes it from the
##                                host's inventory messages (on leaving, losing the host, F9, every Config.SAVE_AUTOSAVE_TICKS)
##   --test-duplicate-classes     M13b, test only (the host): two players of one class may join (● R54 refuses them)
##   --hair=<n>, --outfit=<n>     2-2: a new character's body colours (actors/body_colors.gd presets, 0 = drawn); a saved one keeps its own
##   --title                      2-2: show the start menu (scenes/title.tscn) even with other flags (--save-dir, --screenshot ...). With
##                                no flag at all the game starts there too; any other flag starts the game at once as before
##   --save-dir=<folder>          the saves' folder (default Config.SAVE_DIR_DEFAULT); tests always give one
##   --no-save                    open (or make) them but never write a file
##   --list-worlds, --list-characters   print the saved worlds / characters of the folder (EVENSONG_SAVE lines) and quit (M13 review:
##                                not with --host / --join: they only list)
##   --test-autosave-ticks=<n>    test only: write every n ticks in place of Config.SAVE_AUTOSAVE_TICKS
##   --quiet-lines                perf [17]: the play lines (EVENSONG_COMBAT hurt and hit, _ACTION start, _MINE, _HUNT, _SPREAD crept, the
##                                boss's: neither made nor printed; a session's EVENSONG_NET events: not printed) are left out; start, save,
##                                error and test lines still print. Off by default: tests, tools and bots read those lines.
##                                R84 (사람이 정함): on by default in an exported build (OS template feature), where nobody reads them
##   --lines                      R84: the play lines printed in an exported build too (a soak or a bot on the shipped build)
## M13 review:
##   --test-close-after=<ticks>   test only: press the window's close button after that many physics ticks (Main.request_close, the
##                                path a person's window close takes; Godot's --quit-after quits without it)
##   --test-lag-inventory         test only, a client with --net-lag: the host's inventory messages come half the round trip late too
## 2-3 (offline; 2-4a: --time, --test-heretic-kind and --spread-fast for a session's host too, a client has the host's):
##   --time=<day|dusk|night|dawn>  the surface's clock stands still at that hour (screenshots, tests: dusk = the M1 evening); --time=<n>
##                                starts it n ticks into a day (Config.DAY_TICKS of day, then the night) and lets it run. Without it a
##                                --screenshot stands at dusk (as every screenshot before the clock), but for one of a --world: that keeps its
##                                own hour, which is saved with it
##   --weather=<clear|rain|fog|wind>  the surface's weather stays that (Weather), on this machine: give it to host and guests alike. Without it: the world's own while the clock runs, clear while --time
##                                pins it, for a screenshot and in a --bench
##   --test-heretic-kind=<kind>[:elite[:0|1[:poison]]][,...]   (0|1: which of an elite's two tricks; poison: already poisoned) the kinds (Config.HERETIC_KINDS) of the --test-heretic / --test-dungeon-heretic heretics in
##                                order (the last one for the rest; default knife), :elite = an elite
##   --spread-fast                the corruption spreads every Config.SPREAD_FAST_INTERVAL_TICKS in place of SPREAD_INTERVAL_TICKS (to watch
##                                it creep; world/corruption_spread.gd)
##   --dungeon2                   start in front of the second dungeon's entrance, open (the altar at Config.ENTRANCE2_TIER;
##                                2-4b: a host too;
##                                --test-altar-tier=0 with it: sealed)
##   --third-dungeon              the world gets the third dungeon and its way in, sealed until Config.ENTRANCE3_TIER (offline, a host; one that has
##                                them keeps them without this). Until its boss is made no world has it else
##   --dungeon3                   that, and start in front of its entrance, open
##   --test-room=<ambush|ambush2|buried|chapel|find:0..2|hauler|mark|procession|roof|runner|tomb>  offline: start with the iron gear on the middle of the first (second) dungeon's ambush room, which springs,
##                                or before the second one's tomb, or in sight of the first one's chapel, those in it gathered, or (with --time=night) where the procession comes by,
##                                or beside the last one of a fight, who runs for help, or in sight of the elite of the day (whether anybody asks for it or not),
##                                or in sight of who carries the load of the day,
##                                or before the ore with the buried room behind it, or in the room with the second one's quiet thing of a day (silver, a lantern, a load)
##   --boss2[=<dx>,<dy>]          start beside the corrupted saint's room in the second dungeon, ready to fight (the altar at tier 1, the class's
##                                tier-1 weapon in hand, the iron armour on, healing potions and holy water); dx,dy: --test-boss's;
##                                2-4c, a session's host: entrance 2 open, the host there, every member ready (clients walk down)
##   --boss2-gear=<iron|silver|third>   R79: the gear --boss2 puts on (silver: the class's silver weapon and the silver armour; default iron)
##   --altar2[=call]              R79, offline: start at a relic bench near a tier-1 altar (an anvil beside it) with the saint's relic, silver ore and
##                                planks, and corruption at the edge of the tier-2 light (core/altar2_start.gd); =call: both bosses killed, and the
##                                money to call one of them back
##   --test-gear=<show>           offline screenshots of the gear, at --altar2's anvil in iron gear (core/gear_show.gd: SHOWS)
## 2-4a:
##   --test-no-regen              R81, test only: the altar's light does not heal (Arena.regen_on; tests that count HP in the light)
##   --test-no-spread             test only, a session's host: no small shrines, no second entrance and no spread on its surface (the surface
##                                as it was generated or saved; a saved world keeps its spread as it was)
## perf-1211 (offline; README "벤치마크"):
##   --bench=<surface_night|dungeon1_boss|dungeon2_saint>   play that scene for a fixed time, print and write a timing report, quit
##                                (core/bench.gd): its test flags go in front of the others (flags given with it win); never saves, so not
##                                with --world / --character / --host / --join
##   --bench-seconds=<1..600>     the measured game time (default Bench.DEFAULT_SECONDS)
##   --bench-warm=<0..600>        the warm-up game time before it (default the scene's Bench.WARM_TICKS)
##   --bench-parts                after it, what the 3D picture's GPU time goes into, part by part (core/bench_parts.gd)
##   --bench-without=<a,b>        R112, for reading what they are worth: the river village without these of its savings (BenchTown.SAVINGS)
##   --bench-busy                 the graphics card is given other work beside the game's: a quick one keeps its clock then (Bench.keep_busy)
##   --bench-max-fps=<0..1000>    the frame cap while it runs (default Bench.MAX_FPS; 0 = none, vsync only)
##
## Unknown flags are kept in `unknown` and ignored, each with a line that says so (Cli.left_out; the test runner passes its own flags such as
## --only= through the same command line). A bad value for a known flag is an error.

const DEFAULT_FRAMES: int = 10
## M11a: most creatures one --test-creature entry puts down.
const TEST_CREATURES_MAX: int = 16

var smoke: bool = false
var host: bool = false
var join: bool = false
var port: int = Config.DEFAULT_PORT
var join_address: String = ""
var class_id: String = ""
var world_seed: int = Config.DEFAULT_SEED
var screenshot: String = ""
var frames: int = DEFAULT_FRAMES
var scale: int = 0
var overlay: bool = false
var no_evening: bool = false
var no_village: bool = false
## R106: the kind a new world's start village is (Village.KIND_NAMES; -1: the usual one).
var village: int = -1
## R110: --map=new, --map=old (neither: NewMap).
var map_new: bool = false
var map_old: bool = false
var low: bool = false
var dummies: bool = false
var sfx_tour: bool = false
var sfx_tour_only: Array[StringName] = []
var keep_running: bool = false
var transport: String = Transports.DEFAULT_KIND
var bot: String = ""
var max_players: int = Config.MAX_PLAYERS
var net_out: String = ""
var net_name: String = ""
var net_start: int = 0
var net_expect: int = -1
var net_expect_refused: int = 0
var net_timeout: float = 0.0
var net_lag: int = 0
var net_loss: float = 0.0
var test_perturb_generator: bool = false
var test_snapshot_chunk_bytes: int = 0
var test_allow_give: bool = false
## --give: [item id (StringName), count, grade (ItemDB.Grade, -1 = default)] per entry.
var give: Array[Array] = []
var test_select: int = 0
var test_inventory: bool = false
var test_pause: bool = false
## loop 12-23, test only (--test-join-when=<file>): this client joins once that file is there: its process is up by then, so a late joiner
## comes within a few ticks of a moment (a 5 s mist) however long a busy machine takes to start it. "" = at once.
var test_join_when: String = ""
var test_aim: Variant = null
## --test-action: [RigData action anim, frame (0-based, -1 = middle)], empty when not given.
var test_action: Array[int] = []
## --test-action-lineup: frame (0-based, -1 = middle), -2 when not given.
var test_action_lineup: int = -2
## --start-map (M3a): Config.MAP_SURFACE or MAP_DUNGEON.
var start_map: int = Config.MAP_SURFACE
## M4a test flags: tile (Vector2i or null), heretic tiles, start downed, an ally class (and downed),
## the shrine's starting HP (0 = Config.SHRINE_HP).
var test_at: Variant = null
var test_heretics: Array[Vector2i] = []
var test_down: bool = false
var test_ally: String = ""
var test_ally_down: bool = false
## M10a: every --test-ally in order, [class (String), down (bool)] (test_ally / test_ally_down = the first), and --test-pray's
## script per ally in that order (letters c w l q).
var test_allies: Array[Array] = []
var test_pray: PackedStringArray = []
var test_shrine_hp: int = 0
## M4b test flags: dungeon heretic tiles, spawns off, start HP by class (host).
var test_dungeon_heretics: Array[Vector2i] = []
var test_dungeon2_heretics: Array[Vector2i] = []  # 2-4b
var test_no_spawns: bool = false
## --test-room: "" or one of TEST_ROOMS.
var test_room: String = ""
var test_start_hp: Dictionary[String, int] = {}
## M5a test flag: [tile (Vector2i), crop kind (Farming.KIND_*), stage, wet, fast] per field.
var test_fields: Array[Array] = []
## M5c test flag: ticks per crop stage (0 = Config.CROP_STAGE_TICKS).
var test_crop_ticks: int = 0
## M8b test flag: the shop's restock period in ticks (0 = Config.SHOP_RESTOCK_TICKS).
var test_shop_restock: int = 0
## M9b test flag: the local player's class meter at the start (-1 = as it is: empty).
var test_resource: int = -1
## docs/design/combat.md §3: the choice slot is open (offline), and the light goes down before a big blow of its.
var test_choice: bool = false
var test_choice_dark: bool = false
## A DrawAim.Follow, -1 as nobody said one (DrawAim.FOLLOWS).
var test_draw: int = -1
## docs/design/combat.md "시프": play the thief (Thief), alone, on a world that is never saved.
var test_thief: bool = false
## M9c, test only (the host): each named class's meter starts at that value when it joins (--test-start-resource).
var test_start_resource: Dictionary[String, int] = {}
## M7a test flags: durability left per inventory slot ([slot 0-based, points]) after --give; the armour in that hotbar slot
## (1-based, 0 = none) is put on at the start.
var test_durability: Array[Vector2i] = []
var test_wear: int = 0
## Test flag (offline, screenshots): a show of core/gear_show.gd ("" = none); --altar2 with it.
var test_gear: String = ""
## M7b test flag: [tile (Vector2i), piece (StringName: a build piece's item id, or &"door_open")] per piece put down at the
## start without the building rules.
var test_build: Array[Array] = []
## M11a test flags: [kind (StringName), n] per entry; natural creature spawns off.
var test_creatures: Array[Array] = []
var test_no_creatures: bool = false
var test_shelter: bool = false
var test_ring: bool = false
var test_flock: bool = false
var test_flock_off: int = 12
var test_sown: bool = false
var test_scarecrow: bool = false
var test_grindstone: bool = false
var test_pinwheel: bool = false
var test_long_table: bool = false
var test_dance: bool = false
var test_dance_px: float = 0.0
var test_tracks: bool = false
var test_tracks_of: StringName = &""
var test_favour: StringName = &""
var test_seeds: String = ""
var test_hello: StringName = &""
var test_hello_north: bool = false
var test_greet: String = ""  # "come" or "stroke"
var test_hare: String = ""  # "below" or "home"
## --test-mixed=<kind>: that kind of the first dungeon's is in the second one whatever the day (MixedDay; offline).
var test_mixed: StringName = &""
## --test-pair=<pair>: those two are the most of the first dungeon's whatever the day (a key of DayPair.PAIRS).
var test_pair: StringName = &""
## M11b test flags: tiles from the zone's middle (null = none); [kind, percent] ([] = none); entries (-1 = none) and kills.
var test_at_zone: Variant = null
var test_near_creature: Array = []
var test_collection: int = -1
var test_collection_kills: int = 0
## Its page full, its benefit lit ("": no).
var test_collection_page: String = ""
var test_road: int = -1
var test_snuffer: int = 0
## --test-shower: the seconds before it (-1: no).
var test_shower: int = -1
var test_shower_out: float = -1.0
## --test-field-hares: so many seconds into that morning (-1: no).
var test_field_hares: int = -1
## --test-fireflies: which of their places (-1: no).
var test_fireflies: int = -1
## --test-night-glow (below 0: Cards3D.OWN_LIGHT).
var test_night_glow: float = -1.0
## --test-see-through (below 0: Cards3D.HIDES).
var test_see_through: float = -1.0
## --test-bits (below 0: Debris3D.TAKEN_LIGHT), and its size.
var test_bits_light: float = -1.0
var test_bits_size: float = 1.0
## --test-hero-light (below 0: View3D.HERO_MOST).
var test_hero_light: float = -1.0
## --test-words (0: MapCam.LETTER, made whole).
var test_words: float = 0.0
## --look (empty: as the map has it).
var look: String = ""
## --test-cast-look (below 0: CastFx.Look.RULE).
var test_cast_look: int = -1
## --test-arc (below 0: SkillVfx.ARC_SEEN).
var test_arc: float = -1.0
## M12a: --test-boss (false: off; test_boss_at: null = outside the first doorway, else the offset from the home tile), --test-boss-hp
## (0 = off), --test-boss-attack ("" = off), --test-pillar-hits (pillar index from 0 -> hits), --test-altar-tier (-1 = off).
var test_boss: bool = false
var test_boss_at: Variant = null
var test_boss_hp: int = 0
var test_boss_attack: String = ""
var test_pillar_hits: Dictionary[int, int] = {}
var test_altar_tier: int = -1
## M13a: the saved world and character to open ("" = none: unsaved, as before), the saves' folder ("" = Config.SAVE_DIR_DEFAULT), never
## write, list and quit, the autosave period for tests (0 = Config.SAVE_AUTOSAVE_TICKS); whether --seed was given (a seed that differs from
## an existing world's is an error).
var world_name: String = ""
var character_name: String = ""
var save_dir: String = ""
var no_save: bool = false
var list_worlds: bool = false
var list_characters: bool = false
var test_autosave_ticks: int = 0
## perf [17]: --quiet-lines (lines()).
var quiet_lines: bool = false
var seed_given: bool = false
## M13b, test only (the host): allow two players of one class at once (● R54 refuses it: Roster.allow_duplicates).
var test_duplicate_classes: bool = false
## M13 review, test only: press the window's close button after that many physics ticks (0 = never; Main.request_close), and a client's
## host inventory messages late by half its --net-lag (SessionClient.on_inventory).
var test_close_after: int = 0
var test_lag_inventory: bool = false
var hair: int = 0
var outfit: int = 0
var title: bool = false
## 2-3: --time: the hour the surface's clock stands at ("" = it runs), or the tick it starts at (-1 = the world's own: a new world's
## morning, a saved one's); --test-heretic-kind: [kind (StringName), elite (bool)] per test heretic in order.
var time_pin: String = ""
var time_start: int = -1
## --weather: Weather.Kind, or -1 for the world's own.
var weather: int = -1
var test_heretic_kinds: Array[Array] = []
## 2-3: --spread-fast (WorldRules.make_spread).
var spread_fast: bool = false
## 2-4a: --test-no-spread (a session's host).
var test_no_spread: bool = false
## R81: --test-no-regen (WorldRules.setup_arena).
var test_no_regen: bool = false
## 2-3: --dungeon2, --dungeon3 (Main._apply_test_options; 2-4b: a host's SessionHost.on_opened): before whose way in one starts (0: as ever).
var before_way: int = 0
## --third-dungeon (WorldRules.has_third).
var third_dungeon: bool = false
## 2-3: --boss2 (with test_boss and test_boss_at: Main.put_test_boss).
var boss2: bool = false
## R79: --boss2-gear (Config.READY_GEAR) and --altar2 (Main._start_altar2).
var boss2_gear: String = "iron"
var altar2: bool = false
var altar2_call: bool = false
## perf-1211: --bench's scene ("" = off), its measured seconds, warm-up seconds (-1 = the scene's own) and frame cap.
var bench: String = ""
var bench_seconds: int = Bench.DEFAULT_SECONDS
var bench_warm: int = -1
var bench_max_fps: int = Bench.MAX_FPS
var bench_parts: bool = false
var bench_busy: bool = false
var bench_without: PackedStringArray = []
## 2-2: how many user arguments there were (none: the start menu).
var given: int = 0
var errors: PackedStringArray = []
var unknown: PackedStringArray = []

static var _current: CliOptions


## This process's flags (parsed once). Use this instead of the Cli autoload's identifier so code
## also compiles where autoloads are not registered yet (--script entry points).
static func current() -> CliOptions:
	if _current == null:
		_current = parse(OS.get_cmdline_user_args())
	return _current


## perf [17]: whether this process prints its play lines (no --quiet-lines). A line that costs is made only when this is true.
static func lines() -> bool:
	return not current().quiet_lines


## M11a: --test-creature=<kind>:<n>[,...]: [kind, n] rows; a kind outside Config.CREATURES or a count outside 1..16 is an error.
static func _parse_creatures(value: String, raw: String, errors: PackedStringArray) -> Array[Array]:
	var out: Array[Array] = []
	for part: String in value.split(",", false):
		var kv: PackedStringArray = part.split(":")
		if kv.size() != 2 or not Config.CREATURES.has(StringName(kv[0])) or not kv[1].is_valid_int() or kv[1].to_int() < 1 \
				or kv[1].to_int() > TEST_CREATURES_MAX:
			errors.append("%s: expected --test-creature=<%s>:<1..%d>[,...]" % [raw, "|".join(Config.CREATURES.keys()),
				TEST_CREATURES_MAX])
			return []
		out.append([StringName(kv[0]), kv[1].to_int()])
	if out.is_empty():
		errors.append("%s: expected --test-creature=<kind>:<n>[,...]" % raw)
	return out


const TEST_ROOMS: PackedStringArray = ["ambush", "ambush:1", "ambush:2", "ambush2", "ambush2:1", "ambush2:2", "chapel", "procession", "runner", "tomb", "tomb:1", "tomb:2", "mark", "buried", "hauler", "roof", "find:0", "find:1", "find:2"]


## 2-3: --test-heretic-kind=<kind>[:elite][,...]: [kind, elite] rows; a kind outside Config.HERETIC_KINDS is an error.
static func _parse_heretic_kinds(value: String, raw: String, errors: PackedStringArray) -> Array[Array]:
	var out: Array[Array] = []
	for part: String in value.split(",", false):
		var kv: PackedStringArray = part.split(":")
		var more: String = ":".join(kv.slice(1))
		if not Config.HERETIC_KINDS.has(StringName(kv[0])) or more not in ["", "elite", "elite:0", "elite:1", "elite:0:poison", "elite:1:poison"]:
			errors.append("%s: expected --test-heretic-kind=<%s>[:elite[:0|1[:poison]]][,...]" % [raw, "|".join(Config.HERETIC_KINDS.keys())])
			return []
		var row: Array = [StringName(kv[0]), kv.size() > 1]
		if kv.size() > 2:
			row.append(kv[2] == "1")  # the trick: NamesKo.TRICKS' first or second
			row.append(kv.size() > 3)
		out.append(row)
	if out.is_empty():
		errors.append("%s: expected --test-heretic-kind=<kind>[:elite][,...]" % raw)
	return out


## 2-3: the [kind, elite] of test heretic `i` (--test-heretic-kind in order, the last one for the rest; none: a knife, not an elite).
func test_heretic_kind(i: int) -> Array:
	if test_heretic_kinds.is_empty():
		return [HereticSim.KNIFE, false]
	return test_heretic_kinds[mini(i, test_heretic_kinds.size() - 1)]


static func parse(argv: PackedStringArray) -> CliOptions:
	argv = Bench.expand(argv)  # perf-1211: --bench=<scene>'s test flags first
	var o: CliOptions = CliOptions.new()
	o.given = argv.size()
	o.quiet_lines = OS.has_feature("template")  # R84: an exported build is quiet unless --lines
	for raw: String in argv:
		if not raw.begins_with("--"):
			o.unknown.append(raw)
			continue
		var body: String = raw.substr(2)
		var eq: int = body.find("=")
		var key: String = body if eq < 0 else body.substr(0, eq)
		var value: String = "" if eq < 0 else body.substr(eq + 1)
		var has_value: bool = eq >= 0
		match key:
			"smoke":
				o.smoke = true
			"title":
				o.title = true
			"hair":
				o.hair = _parse_range(value, raw, o.errors, 0, BodyColors.HAIR_PRESETS.size() - 1)
			"outfit":
				o.outfit = _parse_range(value, raw, o.errors, 0, BodyColors.OUTFIT_PRESETS.size() - 1)
			"overlay":
				o.overlay = true
			"no-evening":
				o.no_evening = true
			"no-village":
				o.no_village = true
			"village":
				if Village.KIND_NAMES.has(value):
					o.village = Village.KIND_NAMES[value]
				else:
					o.errors.append("%s: none, front, oak or near" % raw)
			"map":
				if value in ["old", "new"]:
					o.map_new = value == "new"
					o.map_old = value == "old"
				else:
					o.errors.append("%s: old or new" % raw)
			"low":
				o.low = true
			"dummies":
				o.dummies = true
			"sfx-tour":
				o.sfx_tour = true
				for ev: String in value.split(",", false):
					o.sfx_tour_only.append(StringName(ev))
					if not SfxTable.EVENTS.has(StringName(ev)):
						o.errors.append("%s: no sound %s (core/sfx_table.gd)" % [raw, ev])
			"keep-running":
				o.keep_running = true
			"test-perturb-generator":
				o.test_perturb_generator = true
			"test-allow-give":
				o.test_allow_give = true
			"test-lag-inventory":
				o.test_lag_inventory = true
			"test-close-after":
				o.test_close_after = _parse_positive(value, raw, o.errors, 0)
			"test-duplicate-classes":
				o.test_duplicate_classes = true
			"test-snapshot-chunk-bytes":
				o.test_snapshot_chunk_bytes = _parse_positive(value, raw, o.errors, 0)
				if o.test_snapshot_chunk_bytes > Config.NET_SNAPSHOT_CHUNK_BYTES:
					o.errors.append("%s: at most %d" % [raw, Config.NET_SNAPSHOT_CHUNK_BYTES])
					o.test_snapshot_chunk_bytes = 0
			"host":
				o.host = true
				if has_value:
					o.port = _parse_port(value, raw, o.errors)
			"join":
				o.join = true
				_parse_join(value, raw, o)
			"class":
				if not Config.CLASSES.has(value):
					o.errors.append("%s: class must be one of %s" % [raw, ", ".join(Config.CLASSES)])
				else:
					o.class_id = value
			"seed":
				if not value.is_valid_int():
					o.errors.append("%s: seed must be an integer" % raw)
				else:
					o.world_seed = value.to_int()
					o.seed_given = true
			"world", "character":
				var why: String = SaveStore.name_refusal(value)
				if not why.is_empty():
					o.errors.append("%s: %s" % [raw, why])
				elif key == "world":
					o.world_name = SaveStore.normalize_name(value)
				else:
					o.character_name = SaveStore.normalize_name(value)
			"save-dir":
				if value.strip_edges().is_empty():
					o.errors.append("%s: expected a folder" % raw)
				else:
					o.save_dir = value
			"no-save":
				o.no_save = true
			"quiet-lines":
				o.quiet_lines = true
			"lines":
				o.quiet_lines = false  # R84
			"list-worlds":
				o.list_worlds = true
			"list-characters":
				o.list_characters = true
			"test-autosave-ticks":
				o.test_autosave_ticks = _parse_positive(value, raw, o.errors, 0)
			"screenshot":
				if not value.to_lower().ends_with(".png"):
					o.errors.append("%s: screenshot must be a .png path" % raw)
				else:
					o.screenshot = value
			"frames":
				o.frames = _parse_positive(value, raw, o.errors, DEFAULT_FRAMES)
			"scale":
				o.scale = _parse_positive(value, raw, o.errors, 0)
			"transport":
				if not Transports.KINDS.has(value):
					o.errors.append("%s: transport must be one of %s" % [raw, ", ".join(Transports.KINDS)])
				else:
					o.transport = value
			"start-map":
				if value == "surface":
					o.start_map = Config.MAP_SURFACE
				elif value == "dungeon":
					o.start_map = Config.MAP_DUNGEON
				elif value == "dungeon2":
					o.start_map = Config.MAP_DUNGEON2
				elif value == "dungeon3":
					o.start_map = Config.MAP_DUNGEON3
					o.third_dungeon = true
				else:
					o.errors.append("%s: map must be surface, dungeon, dungeon2 or dungeon3" % raw)
			"bot":
				var bot_error: String = "empty script" if value.strip_edges().is_empty() else NetBot.new().parse(value)
				if not bot_error.is_empty():
					o.errors.append("%s: %s" % [raw, bot_error])
				else:
					o.bot = value
			"max-players":
				o.max_players = _parse_positive(value, raw, o.errors, Config.MAX_PLAYERS)
				if o.max_players > Config.MAX_PLAYERS:
					o.errors.append("%s: at most %d players (● game-concept §7)" % [raw, Config.MAX_PLAYERS])
					o.max_players = Config.MAX_PLAYERS
			"net-out":
				if value.is_empty():
					o.errors.append("%s: expected a folder" % raw)
				else:
					o.net_out = value
			"net-name":
				if value.is_empty() or not value.is_valid_filename():
					o.errors.append("%s: expected a name usable as a file name" % raw)
				else:
					o.net_name = value
			"net-start":
				o.net_start = _parse_count(value, raw, o.errors, 0)
			"net-expect":
				o.net_expect = _parse_count(value, raw, o.errors, -1)
			"net-expect-refused":
				o.net_expect_refused = _parse_count(value, raw, o.errors, 0)
			"net-timeout":
				if not value.is_valid_float() or value.to_float() <= 0.0:
					o.errors.append("%s: expected seconds > 0" % raw)
				else:
					o.net_timeout = value.to_float()
			"net-lag":
				o.net_lag = _parse_count(value, raw, o.errors, 0)
			"net-loss":
				if not value.is_valid_float() or value.to_float() < 0.0 or value.to_float() > 100.0:
					o.errors.append("%s: expected a percentage 0..100" % raw)
				else:
					o.net_loss = value.to_float()
			"give":
				_parse_give(value, raw, o)
			"test-select":
				o.test_select = _parse_positive(value, raw, o.errors, 0)
				if o.test_select > Config.HOTBAR_SLOTS:
					o.errors.append("%s: the hotbar has %d slots" % [raw, Config.HOTBAR_SLOTS])
					o.test_select = 0
			"test-inventory":
				o.test_inventory = true
			"test-pause":
				o.test_pause = true
			"test-join-when":
				o.test_join_when = value
			"test-aim":
				var parts: PackedStringArray = value.split(",")
				if parts.size() != 2 or not parts[0].is_valid_float() or not parts[1].is_valid_float():
					o.errors.append("%s: expected --test-aim=<dx>,<dy>" % raw)
				else:
					o.test_aim = Vector2(parts[0].to_float(), parts[1].to_float())
			"test-action":
				var action_parts: PackedStringArray = value.split(":")
				var anim: int = RigData.ANIM_NAMES.find(action_parts[0])
				var action_frame: int = _parse_frame(action_parts[1] if action_parts.size() > 1 else "", anim, raw, o.errors)
				if not RigData.is_action(anim) or action_parts.size() > 2:
					o.errors.append("%s: expected --test-action=<%s>[:<frame>]" % [raw, "|".join(_action_names())])
				elif action_frame >= -1:
					o.test_action = [anim, action_frame]
			"test-action-lineup":
				o.test_action_lineup = _parse_frame(value, RigData.Anim.PICKAXE, raw, o.errors) if has_value else -1
			"test-at":
				var at: Array[Vector2i] = _parse_tiles(value, raw, o.errors)
				if at.size() == 1:
					o.test_at = at[0]
				elif not at.is_empty():
					o.errors.append("%s: expected --test-at=<x>,<y>" % raw)
			"test-heretic":
				o.test_heretics = _parse_tiles(value, raw, o.errors)
			"test-heretic-kind":
				o.test_heretic_kinds = _parse_heretic_kinds(value, raw, o.errors)
			"time":
				if DayClock.ticks_for(value) >= 0:
					o.time_pin = value
				elif value.is_valid_int() and value.to_int() >= 0:
					o.time_start = value.to_int()
				else:
					o.errors.append("%s: expected --time=<day|dusk|night|dawn> or a tick >= 0" % raw)
			"weather":
				o.weather = Weather.NAMES.find(value)
				if o.weather < 0:
					o.errors.append("%s: expected --weather=<%s>" % [raw, "|".join(Weather.NAMES)])
			"spread-fast":
				o.spread_fast = true
			"test-no-spread":
				o.test_no_spread = true
			"test-no-regen":
				o.test_no_regen = true
			"dungeon2":
				o.before_way = Config.MAP_DUNGEON2
			"dungeon3":
				o.before_way = Config.MAP_DUNGEON3
				o.third_dungeon = true
			"third-dungeon":
				o.third_dungeon = true
			"altar2":
				o.altar2 = true
				o.altar2_call = value == "call"
				if value not in ["", "call"]:
					o.errors.append("%s: expected --altar2[=call]" % raw)
			"test-gear":
				if not GearShow.SHOWS.has(value):
					o.errors.append("%s: expected --test-gear=<%s>" % [raw, "|".join(GearShow.SHOWS)])
				else:
					o.test_gear = value
					o.altar2 = true
			"boss2-gear":
				if not Config.READY_GEAR.has(value):
					o.errors.append("%s: expected --boss2-gear=<%s>" % [raw, "|".join(Config.READY_GEAR.keys())])
				else:
					o.boss2_gear = value
			"test-down":
				o.test_down = true
			"test-ally":
				# M10a: several, comma-separated (at most Config.MAX_PLAYERS - 1 beside the local player).
				o.test_allies.clear()
				for part: String in value.split(",", false):
					var ally: PackedStringArray = part.split(":")
					if not Config.CLASSES.has(ally[0]) or ally.size() > 2 or (ally.size() == 2 and ally[1] != "down"):
						o.errors.append("%s: expected --test-ally=<%s>[:down][,...]" % [raw, "|".join(Config.CLASSES)])
						o.test_allies.clear()
						break
					o.test_allies.append([ally[0], ally.size() == 2])
				if o.test_allies.size() >= Config.MAX_PLAYERS:
					o.errors.append("%s: at most %d allies" % [raw, Config.MAX_PLAYERS - 1])
					o.test_allies.clear()
				elif value.split(",", false).is_empty():
					o.errors.append("%s: expected --test-ally=<%s>[:down][,...]" % [raw, "|".join(Config.CLASSES)])
				if not o.test_allies.is_empty():
					var first: Array = o.test_allies[0]
					o.test_ally = first[0]
					o.test_ally_down = first[1]
			"test-pray":
				# M10a: one script per --test-ally (in order): a letter per turn of its own, c right, w wrong, l late, q quit.
				o.test_pray.clear()
				for script: String in value.split(",", false):
					var ok: bool = not script.is_empty()
					for ch: String in script:
						ok = ok and "cwlq".contains(ch)
					if not ok:
						o.errors.append("%s: expected --test-pray=<letters c w l q>[,...]" % raw)
						o.test_pray.clear()
						break
					o.test_pray.append(script)
				if value.split(",", false).is_empty():
					o.errors.append("%s: expected --test-pray=<letters c w l q>[,...]" % raw)
			"test-shrine-hp":
				# M4-fix: at most Config.SHRINE_HP (a client refuses an enemy batch with more: decode_enemies).
				if not value.is_valid_int() or value.to_int() < 1 or value.to_int() > Config.SHRINE_HP:
					o.errors.append("%s: expected --test-shrine-hp=<1..%d>" % [raw, Config.SHRINE_HP])
				else:
					o.test_shrine_hp = value.to_int()
			"test-dungeon-heretic":
				o.test_dungeon_heretics = _parse_tiles(value, raw, o.errors)
			"test-dungeon2-heretic":
				o.test_dungeon2_heretics = _parse_tiles(value, raw, o.errors)
			"test-no-spawns":
				o.test_no_spawns = true
			"test-shelter":
				o.test_shelter = true
			"test-ring":
				o.test_ring = true
			"test-flock":
				o.test_flock = true
			"test-flock-off":
				o.test_flock_off = int(value)
			"test-sown":
				o.test_sown = true
			"test-scarecrow":
				o.test_scarecrow = true
			"test-grindstone":
				o.test_grindstone = true
			"test-pinwheel":
				o.test_pinwheel = true
			"test-long-table":
				o.test_long_table = true
			"test-dance":
				o.test_dance = true
				o.test_dance_px = value.to_float()
			"test-tracks":
				o.test_tracks = true
				o.test_tracks_of = StringName(value)
				if not value.is_empty() and not RareTracks.ENTRIES.has(o.test_tracks_of):
					o.errors.append("%s: expected --test-tracks[=lamp_fox|silver_stag|ash_owl]" % raw)
			"test-favour":
				o.test_favour = StringName(value)
				if not VillagerTalk.knows(o.test_favour):
					o.errors.append("%s: expected --test-favour=<farmer|innkeeper|smith|miller>" % raw)
			"test-seeds":
				o.test_seeds = value
				if value not in ["given", "ripe"]:
					o.errors.append("%s: expected --test-seeds=<given|ripe>" % raw)
			"test-hello":
				o.test_hello = StringName(value.trim_suffix(":north"))
				o.test_hello_north = value.ends_with(":north")
				if not VillagerTalk.knows(o.test_hello):
					o.errors.append("%s: expected --test-hello=<farmer|innkeeper|smith|miller>[:north]" % raw)
			"test-greet":
				o.test_greet = "come" if value.is_empty() else value
				if not o.test_greet in ["come", "stroke"]:
					o.errors.append("%s: expected --test-greet[=stroke]" % raw)
			"test-hare":
				o.test_hare = "below" if value.is_empty() else value
				if not o.test_hare in ["below", "home"]:
					o.errors.append("%s: expected --test-hare[=home]" % raw)
			"test-mixed":
				o.test_mixed = StringName(value)
				if not Config.HERETIC_MIX["dungeon"].has(o.test_mixed):
					o.errors.append("%s: expected --test-mixed=<%s>" % [raw, "|".join(Config.HERETIC_MIX["dungeon"].keys())])
			"test-pair":
				o.test_pair = StringName(value)
				if not DayPair.PAIRS.has(o.test_pair):
					o.errors.append("%s: expected --test-pair=<%s>" % [raw, "|".join(DayPair.PAIRS.keys())])
			"test-no-creatures":
				o.test_no_creatures = true
			"test-room":
				if value not in TEST_ROOMS:
					o.errors.append("%s: expected --test-room=<%s>" % [raw, "|".join(TEST_ROOMS)])
				o.test_room = value
			"test-boss", "boss2":
				o.test_boss = true  # M12a
				o.boss2 = o.boss2 or key == "boss2"  # 2-3
				if not value.is_empty():
					var boss_xy: PackedStringArray = value.split(",")
					if boss_xy.size() != 2 or not boss_xy[0].is_valid_int() or not boss_xy[1].is_valid_int():
						o.errors.append("%s: expected --%s[=<dx>,<dy>]" % [raw, key])
					else:
						o.test_boss_at = Vector2i(boss_xy[0].to_int(), boss_xy[1].to_int())
			"test-boss-hp":
				if not value.is_valid_int() or value.to_int() < 1 or value.to_int() > 99999:
					o.errors.append("%s: expected --test-boss-hp=<1..99999>" % raw)
				else:
					o.test_boss_hp = value.to_int()
			"test-boss-attack":
				if value == "none" or not BossSim.ATTACK_NAMES.has(value):
					o.errors.append("%s: expected --test-boss-attack=<%s>" % [raw, "|".join(BossSim.ATTACK_NAMES.slice(1))])
				else:
					o.test_boss_attack = value
			"test-pillar-hits":
				for part: String in value.split(",", false):
					var kv: PackedStringArray = part.split(":")
					if kv.size() != 2 or not kv[0].is_valid_int() or not kv[1].is_valid_int() or kv[0].to_int() < 1 \
							or kv[0].to_int() > roundi(Config.BOSS_PILLARS["count"]) or kv[1].to_int() < 0 or kv[1].to_int() > 99:
						o.errors.append("%s: expected --test-pillar-hits=<1..%d>:<0..99>[,...]" % [raw, roundi(Config.BOSS_PILLARS["count"])])
						break
					o.test_pillar_hits[kv[0].to_int() - 1] = kv[1].to_int()
			"test-altar-tier":
				if not value.is_valid_int() or value.to_int() < 0 or value.to_int() > Config.ALTAR_TIER_MAX:
					o.errors.append("%s: expected --test-altar-tier=<0..%d>" % [raw, Config.ALTAR_TIER_MAX])
				else:
					o.test_altar_tier = value.to_int()
			"test-creature":
				o.test_creatures = _parse_creatures(value, raw, o.errors)
			"test-at-zone":
				var zone_xy: PackedStringArray = value.split(",")
				if zone_xy.size() != 2 or not zone_xy[0].is_valid_int() or not zone_xy[1].is_valid_int():
					o.errors.append("%s: expected --test-at-zone=<dx>,<dy>" % raw)
				else:
					o.test_at_zone = Vector2i(zone_xy[0].to_int(), zone_xy[1].to_int())
			"test-near-creature":
				var near: PackedStringArray = value.split(":")
				if near.size() != 2 or not Config.CREATURES.has(StringName(near[0])) or not near[1].is_valid_int() \
						or near[1].to_int() < 1 or near[1].to_int() > 100:
					o.errors.append("%s: expected --test-near-creature=<%s>:<1..100>" % [raw, "|".join(Config.CREATURES.keys())])
				else:
					o.test_near_creature = [StringName(near[0]), near[1].to_int()]
			"test-collection":
				var col: PackedStringArray = value.split(",")
				if Config.CLASSES.has(value):
					o.test_collection_page = value
				elif col.size() > 2 or not col[0].is_valid_int() or col[0].to_int() < 0 or col[0].to_int() > Collection.total() \
						or (col.size() == 2 and (not col[1].is_valid_int() or col[1].to_int() < 0)):
					o.errors.append("%s: expected --test-collection=<0..%d>[,<kills>] or a class" % [raw, Collection.total()])
				else:
					o.test_collection = col[0].to_int()
					o.test_collection_kills = col[1].to_int() if col.size() == 2 else 0
			"test-night-glow":
				if not value.is_valid_float() or value.to_float() < 0.0 or value.to_float() > 4.0:
					o.errors.append("%s: expected --test-night-glow=<0..4>" % raw)
				else:
					o.test_night_glow = value.to_float()
			"test-see-through":
				if not value.is_valid_float() or value.to_float() < 0.0 or value.to_float() > 1.0:
					o.errors.append("%s: expected --test-see-through=<0..1>" % raw)
				else:
					o.test_see_through = value.to_float()
			"test-bits":
				var how: PackedStringArray = value.split(":")
				if how.size() > 2 or not how[0].is_valid_float() or how[0].to_float() < 0.0 or how[0].to_float() > 1.0 \
						or how.size() == 2 and (not how[1].is_valid_float() or how[1].to_float() < 0.1 or how[1].to_float() > 4.0):
					o.errors.append("%s: expected --test-bits=<0..1>[:<0.1..4>]" % raw)
				else:
					o.test_bits_light = how[0].to_float()
					o.test_bits_size = how[1].to_float() if how.size() == 2 else 1.0
			"test-hero-light":
				if not value.is_valid_float() or value.to_float() < 0.0 or value.to_float() > 9.0:
					o.errors.append("%s: expected --test-hero-light=<0..9>" % raw)
				else:
					o.test_hero_light = value.to_float()
			"look":
				if value not in ["old", "ma"]:
					o.errors.append("%s: old or ma" % raw)
				else:
					o.look = value
			"test-words":
				if not value.is_valid_float() or value.to_float() < 1.0 or value.to_float() > 20.0:
					o.errors.append("%s: expected --test-words=<1..20>" % raw)
				else:
					o.test_words = value.to_float()
			"test-cast-look":
				if not value.is_valid_int() or value.to_int() < 0 or value.to_int() > 2:
					o.errors.append("%s: expected --test-cast-look=<0..2>" % raw)
				else:
					o.test_cast_look = value.to_int()
			"test-arc":
				if not value.is_valid_float() or value.to_float() < 0.0 or value.to_float() > 90.0:
					o.errors.append("%s: expected --test-arc=<0..90>" % raw)
				else:
					o.test_arc = value.to_float()
			"test-road":
				if not value.is_valid_int() or value.to_int() < 0 or value.to_int() > 20:
					o.errors.append("%s: expected --test-road=<0..20>" % raw)
				else:
					o.test_road = value.to_int()
			"test-snuffer":
				if not value.is_valid_int() or value.to_int() < Snuffer.LAMPS_LEAST or value.to_int() > 20:
					o.errors.append("%s: expected --test-snuffer=<%d..20>" % [raw, Snuffer.LAMPS_LEAST])
				else:
					o.test_snuffer = value.to_int()
			"test-shower":
				var of: PackedStringArray = (value if not value.is_empty() else "5").split(":")
				if of.size() > 2 or not of[0].is_valid_int() or of[0].to_int() < 0 or of[0].to_int() > 60 \
						or of.size() == 2 and (not of[1].is_valid_float() or of[1].to_float() < 0.0 or of[1].to_float() > 1.0):
					o.errors.append("%s: expected --test-shower[=<0..60>[:<0..1>]]" % raw)
				else:
					o.test_shower = of[0].to_int()
					o.test_shower_out = of[1].to_float() if of.size() == 2 else -1.0
			"test-field-hares":
				if not value.is_empty() and (not value.is_valid_int() or value.to_int() < 0 or value.to_int() > FieldHares.UNTIL / Config.NET_TICK_RATE):
					o.errors.append("%s: expected --test-field-hares[=<0..%d>]" % [raw, FieldHares.UNTIL / Config.NET_TICK_RATE])
				else:
					o.test_field_hares = 40 if value.is_empty() else value.to_int()
			"test-fireflies":
				if not value.is_empty() and (not value.is_valid_int() or value.to_int() < 0 or value.to_int() >= FireflyNight.PLACES):
					o.errors.append("%s: expected --test-fireflies[=<0..%d>]" % [raw, FireflyNight.PLACES - 1])
				else:
					o.test_fireflies = value.to_int()
			"test-start-hp":
				for part: String in value.split(",", false):
					var kv: PackedStringArray = part.split(":")
					if kv.size() != 2 or not Config.CLASSES.has(kv[0]) or not kv[1].is_valid_int() or kv[1].to_int() < 1 \
							or kv[1].to_int() > Config.PLAYER_HP_MAX:
						o.errors.append("%s: expected --test-start-hp=<class>:<1..%d>[,...]" % [raw, Config.PLAYER_HP_MAX])
						break
					o.test_start_hp[kv[0]] = kv[1].to_int()
			"test-field":
				o.test_fields = _parse_fields(value, raw, o.errors)
			"test-crop-ticks":
				if not value.is_valid_int() or value.to_int() < 1 or value.to_int() > Config.CROP_STAGE_TICKS:
					o.errors.append("%s: expected --test-crop-ticks=<1..%d>" % [raw, Config.CROP_STAGE_TICKS])
				else:
					o.test_crop_ticks = value.to_int()
			"test-shop-restock":
				if not value.is_valid_int() or value.to_int() < 1 or value.to_int() > Config.SHOP_RESTOCK_TICKS:
					o.errors.append("%s: expected --test-shop-restock=<1..%d>" % [raw, Config.SHOP_RESTOCK_TICKS])
				else:
					o.test_shop_restock = value.to_int()
			"test-resource":
				if not value.is_valid_int() or value.to_int() < 0 or value.to_int() > 100:
					o.errors.append("%s: expected --test-resource=<0..100>" % raw)
				else:
					o.test_resource = value.to_int()
			"test-choice":
				if not value.is_empty() and value != "dark":
					o.errors.append("%s: expected --test-choice[=dark]" % raw)
				o.test_choice = true
				o.test_choice_dark = value == "dark"
			"test-draw":
				if DrawAim.WORDS.has(value):
					o.test_draw = DrawAim.WORDS[value]
				else:
					o.errors.append("%s: expected --test-draw=<off|all|near|held>" % raw)
			"test-thief":
				o.test_thief = true
			"test-start-resource":
				for part: String in value.split(",", false):
					var kv: PackedStringArray = part.split(":")
					if kv.size() != 2 or not Config.CLASSES.has(kv[0]) or not kv[1].is_valid_int() or kv[1].to_int() < 0 \
							or kv[1].to_int() > 100:
						o.errors.append("%s: expected --test-start-resource=<class>:<0..100>[,...]" % raw)
						break
					o.test_start_resource[kv[0]] = kv[1].to_int()
			"test-durability":
				for part: String in value.split("/", false):
					var kv: PackedStringArray = part.split(":")
					if kv.size() != 2 or not kv[0].is_valid_int() or not kv[1].is_valid_int() or kv[0].to_int() < 1 \
							or kv[0].to_int() > Config.INVENTORY_SLOTS or kv[1].to_int() < 0 or kv[1].to_int() > 65535:
						o.errors.append("%s: expected --test-durability=<1..%d>:<points>[/...]" % [raw, Config.INVENTORY_SLOTS])
						break
					o.test_durability.append(Vector2i(kv[0].to_int() - 1, kv[1].to_int()))
			"test-build":
				o.test_build = _parse_build(value, raw, o.errors)
			"test-wear":
				if not value.is_valid_int() or value.to_int() < 1 or value.to_int() > Config.HOTBAR_SLOTS:
					o.errors.append("%s: expected --test-wear=<1..%d>" % [raw, Config.HOTBAR_SLOTS])
				else:
					o.test_wear = value.to_int()
			"bench":
				if not Bench.SCENES.has(value):
					o.errors.append("%s: expected --bench=<%s>" % [raw, "|".join(Bench.SCENES)])
				else:
					o.bench = value
			"bench-seconds":
				o.bench_seconds = _parse_range(value, raw, o.errors, 1, Bench.MAX_SECONDS)
			"bench-warm":
				o.bench_warm = _parse_range(value, raw, o.errors, 0, Bench.MAX_SECONDS)
			"bench-parts":
				o.bench_parts = true
			"bench-busy":
				o.bench_busy = true
			"bench-without":
				o.bench_without = value.split(",", false)
				for name: String in o.bench_without:
					if not BenchTown.SAVINGS.has(name):
						o.errors.append("%s: expected --bench-without=<%s>, several with commas" % [raw, "|".join(BenchTown.SAVINGS)])
			"bench-max-fps":
				o.bench_max_fps = _parse_range(value, raw, o.errors, 0, Bench.MAX_FPS_LIMIT)
			_:
				o.unknown.append(raw)
	if o.host and o.join:
		o.errors.append("--host and --join cannot be used together")
	if o.join and not o.world_name.is_empty():
		# M13b: ● R54 the world is the host's (a client plays the host's world and never writes it); a client brings its character.
		o.errors.append("--world: the world is the host's (--host --world=<name>); a client joins with --character=<name>")
	if not o.look.is_empty() and o.join:
		o.errors.append("--look: the world is the host's, and everyone sees it as he does (--host --look=ma)")
	if o.map_new and (o.no_village or o.village >= 0):
		o.errors.append("--map=new: brings its own village; not with --village / --no-village")
	if not o.bench.is_empty():
		o.no_save = true  # perf-1211: a bench never writes (its scene's test flags would go into a world)
		if o.host or o.join or not o.world_name.is_empty() or not o.character_name.is_empty():
			o.errors.append("--bench: offline on a world of its own; not with --world / --character / --host / --join")
	if o.test_thief:
		o.no_save = true  # no file and no message knows his class
		if o.host or o.join or o.title or not o.world_name.is_empty() or not o.character_name.is_empty() or not o.class_id.is_empty():
			o.errors.append("--test-thief: alone and never saved; not with --host / --join / --title / --world / --character / --class")
		o.class_id = Thief.ID
	if (o.list_worlds or o.list_characters) and (o.host or o.join):
		# M13 review: the list flags only list (a host would otherwise open its port and make the names it was given first).
		o.errors.append("--list-worlds / --list-characters: they only list the saves; start without --host / --join")
	return o


## M13a: the saves' folder these flags name (--save-dir, else Config.SAVE_DIR_DEFAULT).
## 2-2: whether this process starts at the menu (scenes/title.tscn): no flag at all, or --title.
func wants_title() -> bool:
	return title or given == 0


func save_root() -> String:
	return save_dir if not save_dir.is_empty() else Config.SAVE_DIR_DEFAULT


## "<x>,<y>[/<x>,<y>...]" -> tiles (whole numbers >= 0); an error and none if bad.
static func _parse_tiles(value: String, raw: String, errors: PackedStringArray) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for part: String in value.split("/"):
		var xy: PackedStringArray = part.split(",")
		if xy.size() != 2 or not xy[0].is_valid_int() or not xy[1].is_valid_int() or xy[0].to_int() < 0 or xy[1].to_int() < 0:
			errors.append("%s: expected tiles <x>,<y>[/<x>,<y>...]" % raw)
			return [] as Array[Vector2i]
		out.append(Vector2i(xy[0].to_int(), xy[1].to_int()))
	return out


## M5a: "<x>,<y>:<soil|healing|buff|poison>[:<stage 0..4>][:wet][:fast][/...]" -> [tile, kind, stage, wet, fast] per
## field; an error and none if bad.
static func _parse_fields(value: String, raw: String, errors: PackedStringArray) -> Array[Array]:
	var out: Array[Array] = []
	var usage: String = "%s: expected --test-field=<x>,<y>:<soil|healing|buff|poison>[:<0..%d>][:wet][:fast][/...]" % [
		raw, Farming.RIPE_STAGE]
	for part: String in value.split("/"):
		var bits: PackedStringArray = part.split(":")
		var kind: int = -1
		if bits.size() > 1:
			kind = Farming.KIND_NONE if bits[1] == "soil" else Farming.CROP_NAMES.find(bits[1])
		if bits.size() < 2 or kind < 0 or bits[1] == "none":
			errors.append(usage)
			return [] as Array[Array]
		var tiles: Array[Vector2i] = _parse_tiles(bits[0], raw, errors)
		if tiles.size() != 1:
			errors.append(usage)
			return [] as Array[Array]
		var stage: int = 0
		var is_wet: bool = false
		var fast: bool = false
		for i: int in range(2, bits.size()):
			if bits[i] == "wet":
				is_wet = true
			elif bits[i] == "fast" and kind != Farming.KIND_NONE:
				fast = true
			elif bits[i].is_valid_int() and bits[i].to_int() >= 0 and bits[i].to_int() <= Farming.RIPE_STAGE \
					and kind != Farming.KIND_NONE:
				stage = bits[i].to_int()
			else:
				errors.append(usage)
				return [] as Array[Array]
		out.append([tiles[0], kind, stage, is_wet, fast])
	return out


## M7b: --test-build=<x>,<y>:<wall|door|door_open|floor|lantern>[/...].
const TEST_BUILD_PIECES: Dictionary[String, StringName] = {"wall": &"stone_wall", "door": &"door", "door_open": &"door_open",
	"floor": &"stone_floor", "lantern": &"lantern"}


static func _parse_build(value: String, raw: String, errors: PackedStringArray) -> Array[Array]:
	var out: Array[Array] = []
	var usage: String = "%s: expected --test-build=<x>,<y>:<wall|door|door_open|floor|lantern>[/...]" % raw
	for part: String in value.split("/"):
		var bits: PackedStringArray = part.split(":")
		if bits.size() != 2 or not TEST_BUILD_PIECES.has(bits[1]):
			errors.append(usage)
			return [] as Array[Array]
		var tiles: Array[Vector2i] = _parse_tiles(bits[0], raw, errors)
		if tiles.size() != 1:
			errors.append(usage)
			return [] as Array[Array]
		out.append([tiles[0], TEST_BUILD_PIECES[bits[1]]])
	return out


## Whole number >= 0.
static func _parse_count(value: String, raw: String, errors: PackedStringArray, fallback: int) -> int:
	if not value.is_valid_int() or value.to_int() < 0:
		errors.append("%s: expected a whole number >= 0" % raw)
		return fallback
	return value.to_int()


static func _parse_positive(value: String, raw: String, errors: PackedStringArray, fallback: int) -> int:
	if not value.is_valid_int() or value.to_int() < 1:
		errors.append("%s: expected a whole number >= 1" % raw)
		return fallback
	return value.to_int()


static func _parse_range(value: String, raw: String, errors: PackedStringArray, lo: int, hi: int) -> int:
	if not value.is_valid_int() or value.to_int() < lo or value.to_int() > hi:
		errors.append("%s: expected %d..%d" % [raw, lo, hi])
		return lo
	return value.to_int()


static func _parse_port(value: String, raw: String, errors: PackedStringArray) -> int:
	if not value.is_valid_int() or value.to_int() < 1 or value.to_int() > 65535:
		errors.append("%s: port must be 1..65535" % raw)
		return Config.DEFAULT_PORT
	return value.to_int()


## "<id>[:<count>[:<grade>]],..." -> o.give.
static func _parse_give(value: String, raw: String, o: CliOptions) -> void:
	if value.is_empty():
		o.errors.append("%s: expected --give=<id>[:<count>[:<grade>]],..." % raw)
		return
	for entry: String in value.split(","):
		var parts: PackedStringArray = entry.split(":")
		var id: StringName = StringName(parts[0])
		if not ItemDB.has(id):
			var names: PackedStringArray = []
			for known: StringName in ItemDB.ids():
				names.append(String(known))
			o.errors.append("%s: unknown item '%s' (items: %s)" % [raw, parts[0], ", ".join(names)])
			return
		var count: int = 1
		if parts.size() > 1:
			if not parts[1].is_valid_int() or parts[1].to_int() < 1:
				o.errors.append("%s: count of %s must be a whole number >= 1" % [raw, parts[0]])
				return
			count = parts[1].to_int()
		var grade: int = -1
		if parts.size() > 2:
			grade = ItemDB.grade_from_name(parts[2])
			var def: ItemDB.ItemDef = ItemDB.get_def(id)
			if grade < ItemDB.Grade.COMMON or not def.graded or parts.size() > 3:
				o.errors.append("%s: %s takes %s" % [raw, parts[0], "a grade common | fine" if def.graded else "no grade"])
				return
		o.give.append([id, count, grade])


## A 1-based frame number of `anim` ("" = the middle one, -1) -> 0-based; -2 and an error if bad.
static func _parse_frame(value: String, anim: int, raw: String, errors: PackedStringArray) -> int:
	if value.is_empty():
		return -1
	var n: int = RigData.frame_count(anim) if RigData.is_action(anim) else 8
	if not value.is_valid_int() or value.to_int() < 1 or value.to_int() > n:
		errors.append("%s: frame must be 1..%d" % [raw, n])
		return -2
	return value.to_int() - 1


static func _action_names() -> PackedStringArray:
	var out: PackedStringArray = []
	for anim: int in RigData.ACTION_ANIMS:
		out.append(RigData.ANIM_NAMES[anim])
	return out


## "<address>", "<address>:<port>", "[<ipv6>]" or "[<ipv6>]:<port>".
static func _parse_join(value: String, raw: String, o: CliOptions) -> void:
	if value.is_empty():
		o.errors.append("%s: expected --join=<address>[:<port>]" % raw)
		return
	var address: String = value
	var port_text: String = ""
	if value.begins_with("["):
		var close: int = value.find("]")
		if close < 0:
			o.errors.append("%s: missing ] in IPv6 address" % raw)
			return
		address = value.substr(1, close - 1)
		var rest: String = value.substr(close + 1)
		if not rest.is_empty():
			if not rest.begins_with(":"):
				o.errors.append("%s: expected :<port> after ]" % raw)
				return
			port_text = rest.substr(1)
	elif value.count(":") == 1:
		address = value.get_slice(":", 0)
		port_text = value.get_slice(":", 1)
	if address.is_empty():
		o.errors.append("%s: empty address" % raw)
		return
	o.join_address = address
	if not port_text.is_empty():
		o.port = _parse_port(port_text, raw, o.errors)
