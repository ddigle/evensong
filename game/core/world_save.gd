class_name WorldSave
extends RefCounted
## M13a (● game-concept §2 "영속 월드", §12 R54 "저장"): a whole world as one file, the host's (offline = hosting alone, the same file).
## capture() writes the live world, read() checks a file and gives it back (Saved), the apply_* functions put the saved sim state into
## sims a caller has just set up for the loaded maps (Main.open_world). README "M13a" lists every piece of world state and whether it is
## saved, made again from the seed or reset, with the reason.
##
## The rule of what a load gives: **the saved world as it is the moment all its players leave it** (the game's own "the map emptied" rule,
## Arena.on_emptied, BossFight.on_emptied / reset: heretics stay where they stand but forget their targets, an attack under way stops,
## the shots, thrown bottles, strikes and zones in the air are gone, the spawn timer starts over, an awake boss is back asleep at home
## with its pillars whole and its adds gone). Everything that is not a player and outlives a map emptying is saved: every tile of both maps
## (the snapshot's layers: terrain, walls and their cracks, ore, gatherables and crops, corruption and purified ground, the placeables:
## the altar, stations, chests, trees and stumps, built pieces, doors, lanterns, the merchant, the broken shrine, death bags), the drops
## and the next drop id, the chests' contents, the shop's stock and its clock, the rare zone, the collection (entries and kills), the
## world's progress (the altar's tier, the boss defeated), a sleeping boss's pillar hits, every crop's growth and water left, every tree's
## axe hits and every stump's regrowth time, the heretics (where, home, HP, a poison running), the shrine's HP, the creatures (all of
## them, and the deaths waiting to respawn), every random stream's state (the arenas', the herd's, the boss's), the next ids (heretics,
## creatures, the boss's), the prayers made (the next prayer's directions) and the deaths (the next death bag's draw). Player node ids die
## with the process: every field holding one is cleared at load (a heretic's target, threat, taunt and poisoner, a creature's snare
## holder and poisoner, the boss's threat, a pillar's breaker). A carried altar is written put back where it last stood (the placing
## rules; the live game is not touched): nobody carries anything into a load.
##
## File (README "M13a 파일 형식"; little-endian like the wire):
##   header  "EVSW", u16 FORMAT_VERSION, u16 flags (0), u32 section count
##   section 4 ASCII bytes tag, u32 payload length, payload
##   footer  md5 of every byte before it (16 bytes)
## Sections (version 1: each exactly once, any order; an unknown or missing tag refuses the file):
##   META  i64 seed, i64 saved (unix s), i64 world ticks, u32 deaths, u32 prayers, u16 protocol (diagnostic), u8 n + name
##   ITEM  u16 n + n x (u8 len + id): ItemDB's ids in index order (the maps' stacks are indices): the game's table must start with them
##   MAP0  the surface, MAP1 the dungeon: u8 map id, u32 raw size, 16 B content hash (md5), u32 next drop id, u16 x4 the altar's last
##         footprint, u8 a chest's slots and u8 n + n x (u8 len + id) the shop's offers by item (M13 review: the snapshot bytes' shape that
##         hangs on PROVISIONAL values, so fit_raw can read them into a later build's), then u32 packed size + the map's
##         WorldSnapshot.raw_bytes compressed with zstd (the late-join snapshot's form, its decoder's checks, after fit_raw)
##   ARN0  ARN1  a map's arena: u8 1 (0 = none), i64 random state, u32 next id, u32 spawn timer, i32 shrine HP, u16 n heretics + n x
##         HERETIC_BYTES
##   FRM0  FRM1  a map's farm: u8 1, u32 n + n x (u32 tile index, u32 growth ticks in its stage, u32 water left), tile order
##   FOR0  FOR1  a map's forest: u8 1, u32 n + n x (u16 x, u16 y, u16 axe hits), u32 n + n x (u16 x, u16 y, u32 regrowth ticks left)
##   SHOP  u8 1, u32 clock, u32 restocks
##   HERD  u8 1, i64 random state, u32 clock, u32 next id, u16 n + n x creature, u16 n + n x (u8 len + kind, u32 due)
##   BOSS  u8 1, i64 random state, u32 next id, u8 state (0 asleep, 1 awake, 2 dead), u32 clock, u32 state ticks, u8 n + n x (u16 hits,
##         u8 fallen)
## 2-3 (version 2): TIME  u32 the surface's clock (DayClock.ticks), and each heretic of ARN0 / ARN1 ends with u8 len + its kind's name
## (Config.HERETIC_KINDS) and u8 elite (0 / 1). A version 1 file (before 2-3) still reads (TAGS_V1, no TIME, the old heretic record): its
## clock is Config.DAY_START_TICKS (the morning) and every heretic the knife, not an elite. A kind this build's table does not have is
## fitted to the knife. An arena that keeps kinds off (none that is played since 2-4a) takes every heretic as a knife (apply_arena).
## 2-3 (version 3): SPRD  the corruption spread (world/corruption_spread.gd): u8 1 (0 = none: a session's own world from before 2-4a, a bare
## map), u32 clock
## (ticks since its last spread tick), u8 n + n x (u8 kind (CorruptionSpread.Kind), u8 zone (the CORRUPTION value its land carries, not 0:
## kept so a later generator's numbers cannot hand a saved shrine another zone), u16 x, u16 y (the source's footprint's top-left tile),
## i32 hit points, i64 random state). A version 1 or 2 file (before it) still reads (TAGS_V1 / TAGS_V2, no SPRD): its sources start fresh
## (full HP, a new stream, nothing spread yet) and the game that opens it, solo or (2-4a) a session's host, puts its small shrines down
## (WorldRules.place_spread).
## 2-3 (version 4, ● gameplay-design §7 R75): MAP2, ARN2, FRM2, FOR2  the second dungeon like the other maps' sections (Config.MAP_DUNGEON2,
## offline only). A world without one (a session's own) writes MAP2 as u8 255 and the others as none; such a file and one of version 1 to 3
## (TAGS_V1 .. TAGS_V3) read without it, and the offline game then makes it from the seed and puts its entrance down (Main). A session's host
## writes back the second dungeon of the file it opened (Saved.maps): its tiles and what lies there; its heretics start anew.
## 2-3 (version 5, ● gameplay-design §9 R77): BOS2  the corrupted saint: u8 defeated (WorldProgress.boss2_defeated: not in a snapshot, so the maps'
## bytes and the wire stay as they were), then BOSS's form for its fight (u8 0: none). A file of version 1 to 4 (TAGS_V1 .. TAGS_V4) reads without
## it: not defeated, asleep, its pillars whole. 2-4c: a session's host writes its live fight (the second dungeon's arena), as offline.
## R92 (version 6): FOLK  the villagers' requests (WorldProgress day, day_tier, served): u8 1 (0 = none: a world without progress), u32 the day, u8 the
## altar tier at its start, u8 n + n x (u8 len + the id of a villager served that day). A file of version 1 to 5 (TAGS_V1 .. TAGS_V5) reads
## without it: the first day, its tier the altar's, nobody served. format-29: a villager this build does not know is kept without a note
## (WorldProgress.served_unknown: apart from the ones it knows, gone at the same dawn) and written back after the known ones, NAMED_MAX
## names in all; the same name twice refuses the file, known or not.
## format-29 (version 7, docs/design/format.md; the first builds of its branch wrote other shapes under the same number, and none of their
## files was kept: the committed one is tests/fixtures/saves/7): the maps' snapshot
## bytes are the wider ones: a chest's slot is EditLog.STACK_BYTES (7: the inscription and the tempered uses of an item that wears at its
## end; 5 before), and the surface's collection is WorldSnapshot.COLLECTION_BYTES (292 whatever the table holds: the rows registered, every
## row's count, the kills, every class's chosen skill; 6 before: u16 the rows registered, u32 kills). A file of version 1 to 6 (TAGS_V1 ..
## TAGS_V6) reads as before: its maps' bytes are lifted to this shape first (lift_raw: walked by the slot count its MAP section names and by
## the file's version, never by guessing from a size; every new byte 0: no count, no chosen skill; a map the walk cannot lift is refused,
## never read as it is), which is no fitting and
## leaves no note, and the content hash is still checked against the file's (WorldData.content_hash takes the chests in their old shape and
## the collection's first 64 rows as the integer they were). It is
## written back as 7. A 7 file whose slot holds more tempered uses than this build's most is cut with a note; an inscription with bit 6 or 7 set,
## or either on an item that does not wear, refuses the map (the snapshot decoder). A 7 file's collection rows past this build's table (a
## registered bit, a count) and a chosen skill this build's class has not are left out with a note each (fit_raw); the wire refuses them.
## format-29 (version 7), three sections of the surface's progress (items/world_progress.gd), each beginning u8 1:
##   SOLD  the money the merchant bought today: u8 n + n x (u8 len + a lane's name, u16 the money). WorldProgress.bought
##   TALE  the favours each villager has had: u8 n + n x (u8 len + a villager's name, u8 how many, 255 the most). WorldProgress.tales
##   LIFE  u8 the day's marks (WorldProgress.marks: every bit as it is, the six without a meaning too), u16 the pilgrim road
##         (WorldProgress.road: four roads of four bits, every value names four places or none)
## SOLD and TALE are written by name, in the order the progress holds them, and read back as they are: a lane or a villager this build
## does not know is kept, not left out (no note, nothing fitted: the same bytes when it is saved again). A name twice, no name, a first
## byte other than 1, a section cut short or with bytes after it refuse the file. A file of version 1 to 6 reads without them: nothing
## bought, no favours, no marks, no road. None of them is in a map's bytes or its content hash, so a client's hash does not see them.
## format-29 (version 7), the foes' cells:
##   ARNn  after its heretics: u32 the ticks before an elite may spawn there again (Arena.elite_rest; past
##         Config.HERETIC_ELITE_REST_TICKS: cut with a note). A file of version 1 to 6 has none and reads as the whole rest: a world
##         opened again never brings the next elite sooner. And each heretic ends with u8 its marks: bit 0 the priest has raised one
##         (HereticSim.spent), bits 1-2 how often the root sank (sinks, 0..SINKS_MAX: 3 is cut with a note), bit 3 an ordinary one that
##         bears a crystal (bearer), bit 4 it carries the procession's torch (torch: no rule yet, kept as it is), bits 5-7 zero (set:
##         cleared with a note). Before 7: none of them. What else an ambush's wave knows (its march, how often it lost its prey) is
##         not saved: a wave read back stands where it stood and is a room's ordinary heretics.
##   MAP3 ARN3 FRM3 FOR3, MAP4 ARN4 FRM4 FOR4  the places of two maps this game has not (SPARE_MAPS; Config.MAP_COUNT stays 3): MAPn one
##         byte NO_MAP, the three others their "none" (one byte 0). Anything else in one refuses the file ("this game has no map n").
##   BOS3  the third dungeon's boss, as BOS2: u8 1 = killed (WorldProgress.boss3_defeated) + its fight's record (Saved.boss3). No such
##         boss yet: both ride from the file that was opened to the next save (Live.boss3).
##   CALL  u8 the bosses it has a cell for (WorldProgress.BOSSES: 3; another number refuses the file) + a u16 each: the classes that
##         paid for that boss's call (WorldProgress.paid: bit i = Config.CLASSES[i]; a bit of a class this game has not is left out with
##         a note). Whether a boss is called is not here: BOSS, BOS2 and BOS3 say it (killed, and its record not dead: apply_boss).
##   PROC  the night's procession (ProcessionRecord; alone combat/procession.gd's, record and from_file; a session's host steps none, there
##         a file's rides to the next save, Live.procession, until that night is over: it is set at dusk and alive to the dawn's end at
##         most, and when the clock is past its end Main and the host let it go, WorldProgress.day_began; the day it was of is not
##         written): u8 1,
##         u8 the shrine it leaves from (its place in SPRD's sources; NO_PROCESSION 255: none tonight, and then the rest 0), u32 its
##         priest's heretic id on the surface (0: it has not left yet), u16 the ticks prayed (PROCESSION_PRAYED_MAX the most: cut with a
##         note), u8 the escorts that have left (PROCESSION_LEFT_MAX the most: cut with a note), u8 0. A shrine SPRD has not, a priest
##         ARN0 has not, or "none" with a number after it: none tonight, with a note. This build writes one only while its shrine and
##         its priest are still in what it writes (never a file its own reader would fit). Priest 0 is nobody to look for, whatever
##         the escorts' count (they leave before it does), and the shrine's cell is a place among the sources and no more: one broken
##         since (HP 0) or the entrance's is taken as any (the procession goes on when its shrine falls behind it).
##   DGEN  u8 1, u8 the dungeons' generator's number (DUNGEON_GEN: 0, the one there is; another refuses the file: its rooms would be
##         worked out anew from the seed by a generator that did not make them). A session's welcome names the same number.
## A file of version 1 to 6 has none of these sections: no third boss, nothing paid, no procession, generator 0.
## A file that does not read (wrong magic, version, md5, a section or a value out of range, a map whose content hash after decoding is
## not the one saved) is refused whole: read() returns a Saved with `error` and no world (never half a world).
## M13 review: values that only lie outside this build's PROVISIONAL limits (a stack past its size, durability past full, a chest's other
## slot count, the shop's other offers, drops past the most, the shrine's HP, a pillar's hits, a creature kind the table dropped, 2-4a a heretic's
## HP past its kind's: a session's wire refuses one) are fitted
## to this build instead (fit_raw, the sections' readers; Saved.fitted says what), so tuning an 임시값 does not lock a world out. The
## committed fixture (tests/fixtures/saves) fails a test when a change would still do that: then FORMAT_VERSION goes up with a migration.

const MAGIC: PackedByteArray = [0x45, 0x56, 0x53, 0x57]
## The file format's version (bumped when a section changes; an older or newer file is refused with both numbers).
const FORMAT_VERSION: int = 7
## 2-3: the oldest version read (version 1: TAGS_V1, the heretic record without its kind; version 2: TAGS_V2, no SPRD; version 3: TAGS_V3, no
## second dungeon; version 4: TAGS_V4, no BOS2; version 5: TAGS_V5, no FOLK; version 6: TAGS_V6, the maps' bytes before format-29).
const FORMAT_VERSION_MIN: int = 1
## format-29: the first version whose ARNn has the elites' rest and each heretic's marks, and with the sections after LIFE (TAGS' last twelve).
const FORMAT_FOES: int = 7
## format-29: the last version whose maps' snapshot bytes are the old shape (lift_raw).
const FORMAT_OLD_MAPS: int = 6
const HEADER_BYTES: int = 12
const FOOTER_BYTES: int = 16
const TAGS_V1: PackedStringArray = ["META", "ITEM", "MAP0", "MAP1", "ARN0", "ARN1", "FRM0", "FRM1", "FOR0", "FOR1", "SHOP", "HERD", "BOSS"]
const TAGS_V2: PackedStringArray = ["META", "ITEM", "MAP0", "MAP1", "ARN0", "ARN1", "FRM0", "FRM1", "FOR0", "FOR1", "SHOP", "HERD", "BOSS",
	"TIME"]
const TAGS_V3: PackedStringArray = ["META", "ITEM", "MAP0", "MAP1", "ARN0", "ARN1", "FRM0", "FRM1", "FOR0", "FOR1", "SHOP", "HERD", "BOSS",
	"TIME", "SPRD"]
const TAGS_V4: PackedStringArray = ["META", "ITEM", "MAP0", "MAP1", "ARN0", "ARN1", "FRM0", "FRM1", "FOR0", "FOR1", "SHOP", "HERD", "BOSS",
	"TIME", "SPRD", "MAP2", "ARN2", "FRM2", "FOR2"]
const TAGS_V5: PackedStringArray = ["META", "ITEM", "MAP0", "MAP1", "ARN0", "ARN1", "FRM0", "FRM1", "FOR0", "FOR1", "SHOP", "HERD", "BOSS",
	"TIME", "SPRD", "MAP2", "ARN2", "FRM2", "FOR2", "BOS2"]
const TAGS_V6: PackedStringArray = ["META", "ITEM", "MAP0", "MAP1", "ARN0", "ARN1", "FRM0", "FRM1", "FOR0", "FOR1", "SHOP", "HERD", "BOSS",
	"TIME", "SPRD", "MAP2", "ARN2", "FRM2", "FOR2", "BOS2", "FOLK"]
## format-29: version 7's sections: 6's, the surface's progress cells (SOLD, TALE, LIFE) and the foes' (two more maps' places, the third
## boss, the calls, the procession, the dungeons' generator): 36. A file this branch wrote as 7 with fewer is refused by their count.
const TAGS: PackedStringArray = ["META", "ITEM", "MAP0", "MAP1", "ARN0", "ARN1", "FRM0", "FRM1", "FOR0", "FOR1", "SHOP", "HERD", "BOSS",
	"TIME", "SPRD", "MAP2", "ARN2", "FRM2", "FOR2", "BOS2", "FOLK", "SOLD", "TALE", "LIFE",
	"MAP3", "ARN3", "FRM3", "FOR3", "MAP4", "ARN4", "FRM4", "FOR4", "BOS3", "CALL", "PROC", "DGEN"]
## format-29: the first version with SOLD, TALE and LIFE.
const FORMAT_LIFE: int = 7
## format-29: the most names a SOLD, a TALE or a FOLK section holds (its count is a u8).
const NAMED_MAX: int = 255
## 2-3: the most spread sources a SPRD section may hold (the entrance + a shrine per ash zone, with room).
const MAX_SPREAD_SOURCES: int = 32
## The maps a world file holds. 2-3: the second dungeon may be missing (OPTIONAL_MAPS). format-29: and the places a version 7 file has
## for maps this game has not (SPARE_MAPS: always "none"; the map that fills one moves it into MAPS and OPTIONAL_MAPS).
const MAPS: Array[int] = [Config.MAP_SURFACE, Config.MAP_DUNGEON, Config.MAP_DUNGEON2]
const OPTIONAL_MAPS: Array[int] = [Config.MAP_DUNGEON2]
const SPARE_MAPS: Array[int] = [3, 4]
const NO_MAP: int = 255
## format-29: a heretic's marks byte in ARNn, and how often a root sinks at most (Arena._sink's two thirds).
const HERETIC_SPENT: int = 0x01
const HERETIC_SINKS_SHIFT: int = 1
const HERETIC_SINKS_MASK: int = 0x03
const HERETIC_BEARER: int = 0x08
const HERETIC_TORCH: int = 0x10
const HERETIC_MARKS: int = 0x1F
const SINKS_MAX: int = 2
## format-29: PROC's "none tonight", the most ticks its priest prays and the most escorts that leave (docs/design/format.md; its rules:
## combat/procession.gd).
const NO_PROCESSION: int = 255
const PROCESSION_PRAYED_MAX: int = 2400
const PROCESSION_LEFT_MAX: int = 20
## format-29: the dungeons' generator's number this game writes and reads (DGEN): the one there is. A change of DungeonGen.build takes
## the next number and keeps this one's generator for the worlds it made.
const DUNGEON_GEN: int = 0
## IMPL: the most bytes a world file may have (two maps' largest snapshots and their sims fit many times; a bigger file is refused before
## it is read), and the most heretics, creatures and waiting respawns a section may hold.
const MAX_FILE_BYTES: int = 32 * 1024 * 1024
const MAX_ACTORS: int = 4096
const BOSS_ASLEEP: int = 0
const BOSS_AWAKE: int = 1
const BOSS_DEAD: int = 2


## What capture() needs of a running world (Main's offline game; M13b: a session host's).
class Live:
	extends RefCounted
	var name: String = ""
	var maps: Dictionary[int, WorldData] = {}
	## Where each map's altar last stood (GameWorld.last_altar_rect): a carried altar is written put back there.
	var last_altar: Dictionary[int, Rect2i] = {}
	var arenas: Dictionary[int, Arena] = {}
	var farms: Dictionary[int, Farm] = {}
	var forests: Dictionary[int, Forest] = {}
	var prayers: int = 0
	var deaths: int = 0
	var ticks: int = 0
	## 2-3: the surface's clock (DayClock.ticks).
	var clock: int = Config.DAY_START_TICKS
	## 2-3: the corruption spread (spread_record; null = none).
	var spread: SpreadRecord = null
	## 2-3: the saint's fight as the file that was opened had it, written when no arena here has one (2-4c: a session's host runs it too).
	var boss2: BossRecord = null
	## format-29: the third boss's fight and the night's procession as the file that was opened had them (Saved.boss3, Saved.procession;
	## null: none): nothing here runs the boss yet, nor a session's host the procession, so they are handed back (the procession until its night
	## is over); alone the procession is the one under way (Procession.record).
	var boss3: BossRecord = null
	var procession: ProcessionRecord = null


## 2-3: the corruption spread as a file keeps it (CorruptionSpread: its clock, and per source its hit points and random state).
class SpreadRecord:
	extends RefCounted
	var clock: int = 0
	var sources: Array[SpreadSourceRecord] = []


class SpreadSourceRecord:
	extends RefCounted
	var kind: int = 0
	## The CORRUPTION value its land carries (1..255).
	var zone: int = 0
	## The source's footprint's top-left tile (how apply_spread finds it again).
	var cell: Vector2i = Vector2i.ZERO
	var hp: int = 0
	var rng_state: int = 0


## A heretic as a file keeps it (the fields that outlive a map emptying; the rest is cleared at load).
class HereticRecord:
	extends RefCounted
	var id: int = 0
	var pos: Vector2 = Vector2.ZERO
	var home: Vector2 = Vector2.ZERO
	var facing: int = 0
	var state: int = 0
	var state_ticks: int = 0
	var hp: int = 0
	var cooldown: int = 0
	var stuck: int = 0
	var poison_damage: int = 0
	var poison_ticks: int = 0
	var poison_timer: int = 0
	var lit_out: bool = false
	var clock: int = 0
	## 2-3 (version 2; a version 1 file's are knives).
	var kind: StringName = HereticSim.KNIFE
	var elite: bool = false
	## format-29 (version 7; a file before it: none of them): its marks byte (HereticSim.spent, sinks, bearer, torch).
	var spent: bool = false
	var sinks: int = 0
	var bearer: bool = false
	var torch: bool = false


class ArenaRecord:
	extends RefCounted
	var rng_state: int = 0
	var next_id: int = 1
	var spawn_timer: int = 0
	var shrine_hp: int = 0
	var heretics: Array[HereticRecord] = []
	## format-29: ticks before an elite may spawn there again (Arena.elite_rest). A record of a file before version 7, which has none: the
	## whole rest (leaving and coming back, or opening the world again, brings no elite sooner).
	var elite_rest: int = Config.HERETIC_ELITE_REST_TICKS


class FarmRecord:
	extends RefCounted
	## Tile index -> (growth ticks in its stage, water ticks left).
	var plots: Dictionary[int, Vector2i] = {}


class ForestRecord:
	extends RefCounted
	var hits: Dictionary[Vector2i, int] = {}
	var regrow: Dictionary[Vector2i, int] = {}


class CreatureRecord:
	extends RefCounted
	var id: int = 0
	var kind: StringName = &""
	var pos: Vector2 = Vector2.ZERO
	var home: Vector2 = Vector2.ZERO
	var facing: int = 0
	var state: int = 0
	var state_ticks: int = 0
	var hp: int = 0
	var target: Vector2 = Vector2.ZERO
	var flee_from: Vector2 = Vector2.ZERO
	var idle_ticks: int = 0
	var walking: bool = false
	var stun_ticks: int = 0
	var slow_pct: int = 0
	var slow_ticks: int = 0
	var poison_damage: int = 0
	var poison_ticks: int = 0
	var poison_timer: int = 0
	var clock: int = 0
	var flash_ticks: int = 0
	var bound: bool = false
	var refused_ticks: int = 0


class HerdRecord:
	extends RefCounted
	var rng_state: int = 0
	var clock: int = 0
	var next_id: int = 1
	var creatures: Array[CreatureRecord] = []
	## [kind (StringName), due (int)] per waiting respawn, in order.
	var waiting: Array[Array] = []


class BossRecord:
	extends RefCounted
	var rng_state: int = 0
	var next_id: int = 1
	var state: int = BOSS_ASLEEP
	var clock: int = 0
	var state_ticks: int = 0
	var hits: PackedInt32Array = PackedInt32Array()
	var fallen: Array[bool] = []


## format-29: the night's procession as a file keeps it (the class comment's PROC). One with no shrine is none: read() gives null for it.
class ProcessionRecord:
	extends RefCounted
	var shrine: int = NO_PROCESSION
	var priest: int = 0
	var prayed: int = 0
	var left: int = 0


## What read() gives: the world, or `error` (then nothing else is set).
class Saved:
	extends RefCounted
	var error: String = ""
	var name: String = ""
	var world_seed: int = 0
	var saved_unix: int = 0
	var ticks: int = 0
	var deaths: int = 0
	var prayers: int = 0
	var protocol: int = 0
	var maps: Dictionary[int, WorldData] = {}
	var hashes: Dictionary[int, String] = {}
	var last_altar: Dictionary[int, Rect2i] = {}
	var arenas: Dictionary[int, ArenaRecord] = {}
	var farms: Dictionary[int, FarmRecord] = {}
	var forests: Dictionary[int, ForestRecord] = {}
	var has_shop_clock: bool = false
	var shop_clock: int = 0
	var shop_restocks: int = 0
	var herd: HerdRecord = null
	var boss: BossRecord = null
	## 2-3: the corrupted saint's fight (null: none, or a file before version 5); whether it was defeated is in the surface's progress.
	var boss2: BossRecord = null
	## format-29: the third boss's fight (null: none, or a file before version 7; killed or not: the surface's progress, boss3_defeated)
	## and the night's procession (null: none tonight, or a file before version 7).
	var boss3: BossRecord = null
	var procession: ProcessionRecord = null
	## 2-3: the surface's clock (a version 1 file: the morning).
	var clock: int = Config.DAY_START_TICKS
	## 2-3: the corruption spread (null: none, or a version 1 or 2 file).
	var spread: SpreadRecord = null
	## Which file it came from (SaveStore.candidates: the file, its .tmp or its .bak; load_from).
	var path: String = ""
	## Why the files tried before it did not read ("" = it was the first: the file itself).
	var skipped: String = ""
	## load_from stopped at this file: it is whole (its checksum is right) and only this build cannot read it, or it cannot be opened now.
	## Nothing older may open in its place: the next save would replace it.
	var stands: bool = false
	## M13 review: what was fitted to this build's PROVISIONAL values (fit_raw and the sections' readers; empty = the file is exactly this
	## build's). Main logs it; the write guard wants it empty (this build never writes a file that needs fitting).
	var fitted: PackedStringArray = []

	func ok() -> bool:
		return error.is_empty()

	## One line for the log and `--list-worlds`.
	func describe() -> String:
		var surface: WorldData = maps.get(Config.MAP_SURFACE, null)
		var progress: WorldProgress = surface.progress if surface != null else null
		var col: Collection = surface.collection if surface != null else null
		return "seed=%d ticks=%d tier=%d boss=%s collection=%d saved=%s" % [world_seed, ticks,
			progress.altar_tier if progress != null else 0, "defeated" if progress != null and progress.boss_defeated else "alive",
			col.count() if col != null else 0, Time.get_datetime_string_from_unix_time(saved_unix, true)]


## Bounds-checked little-endian reading: a read past the end returns 0 and turns `ok` off (no engine error, no exception).
class Reader:
	extends RefCounted
	var bytes: PackedByteArray
	var at: int = 0
	var ok: bool = true

	func _init(p_bytes: PackedByteArray, p_at: int = 0) -> void:
		bytes = p_bytes
		at = p_at

	func _has(n: int) -> bool:
		if not ok or at < 0 or at + n > bytes.size():
			ok = false
			return false
		return true

	func u8() -> int:
		if not _has(1):
			return 0
		at += 1
		return bytes.decode_u8(at - 1)

	func u16() -> int:
		if not _has(2):
			return 0
		at += 2
		return bytes.decode_u16(at - 2)

	func u32() -> int:
		if not _has(4):
			return 0
		at += 4
		return bytes.decode_u32(at - 4)

	func s32() -> int:
		if not _has(4):
			return 0
		at += 4
		return bytes.decode_s32(at - 4)

	func s64() -> int:
		if not _has(8):
			return 0
		at += 8
		return bytes.decode_s64(at - 8)

	## A float that must be finite (NaN or infinity turns `ok` off).
	func f64() -> float:
		if not _has(8):
			return 0.0
		at += 8
		var v: float = bytes.decode_double(at - 8)
		if not is_finite(v):
			ok = false
			return 0.0
		return v

	func vec() -> Vector2:
		var x: float = f64()
		var y: float = f64()
		return Vector2(x, y)

	func take(n: int) -> PackedByteArray:
		if n < 0 or not _has(n):
			return PackedByteArray()
		at += n
		return bytes.slice(at - n, at)

	## u8 length + that many ASCII bytes (a byte outside 0x20..0x7e turns `ok` off).
	func text() -> String:
		var n: int = u8()
		var raw: PackedByteArray = take(n)
		for b: int in raw:
			if b < 0x20 or b > 0x7e:
				ok = false
				return ""
		return raw.get_string_from_ascii() if ok else ""

	func done() -> bool:
		return ok and at == bytes.size()


## Little-endian writing onto the end of `bytes`.
class Writer:
	extends RefCounted
	var bytes: PackedByteArray = PackedByteArray()

	func _grow(n: int) -> int:
		var at: int = bytes.size()
		bytes.resize(at + n)
		return at

	func u8(v: int) -> void:
		bytes.encode_u8(_grow(1), clampi(v, 0, 0xFF))

	func u16(v: int) -> void:
		bytes.encode_u16(_grow(2), clampi(v, 0, 0xFFFF))

	func u32(v: int) -> void:
		bytes.encode_u32(_grow(4), clampi(v, 0, 0xFFFFFFFF))

	func s32(v: int) -> void:
		bytes.encode_s32(_grow(4), clampi(v, -0x80000000, 0x7FFFFFFF))

	func s64(v: int) -> void:
		bytes.encode_s64(_grow(8), v)

	func f64(v: float) -> void:
		bytes.encode_double(_grow(8), v)

	func vec(v: Vector2) -> void:
		f64(v.x)
		f64(v.y)

	func text(s: String) -> void:
		var raw: PackedByteArray = s.to_ascii_buffer()
		u8(mini(raw.size(), 255))
		bytes.append_array(raw.slice(0, mini(raw.size(), 255)))

	func put(b: PackedByteArray) -> void:
		bytes.append_array(b)


# --- writing -------------------------------------------------------------------------------------------------------

## The file of world `live` now (the class comment's form). Reads the live world, never changes it.
static func capture(live: Live) -> PackedByteArray:
	var sections: Dictionary[String, PackedByteArray] = {}
	var surface: WorldData = live.maps.get(Config.MAP_SURFACE, null)
	var meta: Writer = Writer.new()
	meta.s64(surface.world_seed if surface != null else 0)
	meta.s64(int(Time.get_unix_time_from_system()))
	meta.s64(live.ticks)
	meta.u32(live.deaths)
	meta.u32(live.prayers)
	meta.u16(NetProtocol.VERSION)
	meta.text(SaveStore.file_stem(live.name))  # as the file is called: text() is ASCII
	sections["META"] = meta.bytes
	var items: Writer = Writer.new()
	var ids: Array[StringName] = ItemDB.ids()
	items.u16(ids.size())
	for id: StringName in ids:
		items.text(String(id))
	sections["ITEM"] = items.bytes
	for m: int in MAPS:
		var data: WorldData = live.maps.get(m, null)
		var last: Rect2i = live.last_altar.get(m, Rect2i())
		sections["MAP%d" % m] = _map_bytes(data, last)
		var arena: Arena = live.arenas.get(m, null)
		sections["ARN%d" % m] = _arena_bytes(arena)
		var farm: Farm = live.farms.get(m, null)
		sections["FRM%d" % m] = _farm_bytes(farm)
		var forest: Forest = live.forests.get(m, null)
		sections["FOR%d" % m] = _forest_bytes(forest)
	for m: int in SPARE_MAPS:  # format-29: the places of maps this game has not: nothing in any of them
		sections["MAP%d" % m] = _map_bytes(null, Rect2i())
		sections["ARN%d" % m] = _arena_bytes(null)
		sections["FRM%d" % m] = _farm_bytes(null)
		sections["FOR%d" % m] = _forest_bytes(null)
	var shop: Writer = Writer.new()
	if surface != null and surface.shop != null:
		shop.u8(1)
		shop.u32(surface.shop.clock)
		shop.u32(surface.shop.restocks)
	else:
		shop.u8(0)
	sections["SHOP"] = shop.bytes
	var surface_arena: Arena = live.arenas.get(Config.MAP_SURFACE, null)
	sections["HERD"] = _herd_bytes(surface_arena.herd if surface_arena != null else null)
	var dungeon_arena: Arena = live.arenas.get(Config.MAP_DUNGEON, null)
	sections["BOSS"] = _boss_bytes(dungeon_arena.boss if dungeon_arena != null else null)
	var time: Writer = Writer.new()
	time.u32(posmod(live.clock, DayClock.cycle()))  # 2-3
	sections["TIME"] = time.bytes
	sections["SPRD"] = _spread_bytes(live.spread)  # 2-3
	var saint_arena: Arena = live.arenas.get(Config.MAP_DUNGEON2, null)
	var saint: Writer = Writer.new()
	saint.u8(1 if WorldProgress.boss2_dead(surface) else 0)
	saint.put(_record_bytes(boss_record(saint_arena.boss) if saint_arena != null and saint_arena.boss != null else live.boss2))
	sections["BOS2"] = saint.bytes  # 2-3
	sections["FOLK"] = _folk_bytes(WorldProgress.of(surface))  # R92
	sections["SOLD"] = _named_bytes(WorldProgress.of(surface), "SOLD")  # format-29
	sections["TALE"] = _named_bytes(WorldProgress.of(surface), "TALE")
	sections["LIFE"] = _life_bytes(WorldProgress.of(surface))
	var third: Writer = Writer.new()
	third.u8(1 if WorldProgress.of(surface) != null and WorldProgress.of(surface).boss3_defeated else 0)
	third.put(_record_bytes(live.boss3))
	sections["BOS3"] = third.bytes
	sections["CALL"] = _call_bytes(WorldProgress.of(surface))
	sections["PROC"] = _procession_bytes(live.procession, mini(live.spread.sources.size(), MAX_SPREAD_SOURCES) if live.spread != null else 0,
		_kept_heretics(surface_arena))
	sections["DGEN"] = PackedByteArray([1, DUNGEON_GEN])
	var out: Writer = Writer.new()
	out.put(MAGIC)
	out.u16(FORMAT_VERSION)
	out.u16(0)
	out.u32(TAGS.size())
	for tag: String in TAGS:
		out.put(tag.to_ascii_buffer())
		out.u32(sections[tag].size())
		out.put(sections[tag])
	out.put(WorldSnapshot.md5(out.bytes))
	return out.bytes


## A map's section: its snapshot bytes as the file keeps them (a carried altar put back on a copy), its content hash, its next drop id
## and where its altar last stood. A missing map: map id NO_MAP and nothing more (refused at load, except for OPTIONAL_MAPS; a spare
## map's place holds nothing else: SPARE_MAPS).
static func _map_bytes(data: WorldData, last: Rect2i) -> PackedByteArray:
	var w: Writer = Writer.new()
	if data == null:
		w.u8(NO_MAP)
		return w.bytes
	data = Dust.thawed(data)  # R89: frozen and burnt ground is not saved
	var raw: PackedByteArray = WorldSnapshot.raw_bytes(data)
	var hash: String = data.content_hash()
	if data.map_id == Config.MAP_SURFACE and not data.altar_rect.has_area() and last.has_area():
		var copy: WorldData = WorldSnapshot.decode_raw(raw)
		if copy != null:
			var none: Array[Vector2] = []
			var rect: Rect2i = AltarMove.set_down_fallback(copy, Arena.spawn_feet(last.get_center()), last, none, none, true)
			if rect.has_area():
				for e: EditLog.WorldEdit in AltarMove.place_edits(rect):
					EditLog.apply_to_data(copy, e)
				raw = WorldSnapshot.raw_bytes(copy)
				hash = copy.content_hash()
				last = rect
	w.u8(data.map_id)
	w.u32(raw.size())
	w.put(hash.hex_decode())
	w.u32(data.drop_serial)
	for v: int in [last.position.x, last.position.y, last.size.x, last.size.y]:
		w.u16(v)
	# M13 review: the shape of the snapshot bytes that hangs on PROVISIONAL values (fit_raw reads it back into a later build's shape): a
	# chest's slots and the shop's offers, by item.
	w.u8(Config.CHEST_SLOTS)
	var offers: Array[Shop.Offer] = []
	if data.shop != null:
		offers = Shop.offers()
	w.u8(offers.size())
	for o: Shop.Offer in offers:
		w.text(String(o.item))
	var packed: PackedByteArray = raw.compress(WorldSnapshot.COMPRESSION)
	w.u32(packed.size())
	w.put(packed)
	return w.bytes


static func _arena_bytes(a: Arena) -> PackedByteArray:
	var w: Writer = Writer.new()
	if a == null:
		w.u8(0)
		return w.bytes
	w.u8(1)
	w.s64(a.rng.state)
	w.u32(a.next_id)
	w.u32(a.spawn_timer)
	w.s32(clampi(a.shrine_hp, 0, Config.SHRINE_HP))
	var kept: Array[HereticSim] = _kept_heretics(a)
	w.u16(kept.size())
	for h: HereticSim in kept:
		w.u32(h.id)
		w.vec(h.pos)
		w.vec(h.home)
		w.u8(h.facing)
		w.u8(h.state)
		w.u32(h.state_ticks)
		w.s32(clampi(h.hp, 0, 0xFFFF))
		w.u32(h.cooldown)
		w.u32(h.stuck)
		w.u32(h.poison_damage)
		w.u32(h.poison_ticks)
		w.u32(h.poison_timer)
		w.u8(1 if h.lit_out else 0)
		w.u32(h.clock)
		w.text(String(h.kind))  # 2-3 (version 2)
		w.u8(1 if h.elite else 0)
		w.u8(heretic_marks(h))  # format-29 (version 7)
	w.u32(clampi(a.elite_rest, 0, Config.HERETIC_ELITE_REST_TICKS))  # format-29 (version 7)
	return w.bytes


## format-29: heretic `h`'s marks byte as ARNn keeps it (the class comment).
static func heretic_marks(h: HereticSim) -> int:
	return (HERETIC_SPENT if h.spent else 0) | (clampi(h.sinks, 0, SINKS_MAX) << HERETIC_SINKS_SHIFT) | (HERETIC_BEARER if h.bearer else 0) \
		| (HERETIC_TORCH if h.torch else 0)


## The heretics of arena `a` a file keeps, in their order (null: none). An awake boss resets at load (the map emptying's rule): the adds
## it called leave with that reset, so they are not written. MAX_ACTORS the most.
static func _kept_heretics(a: Arena) -> Array[HereticSim]:
	var kept: Array[HereticSim] = []
	if a == null:
		return kept
	var adds: Array[int] = []
	if a.boss != null and a.boss.sim != null and a.boss.sim.awake():
		adds = a.boss.sim.adds
	for h: HereticSim in a.heretics:
		if not adds.has(h.id) and kept.size() < MAX_ACTORS:
			kept.append(h)
	return kept


static func _farm_bytes(f: Farm) -> PackedByteArray:
	var w: Writer = Writer.new()
	if f == null:
		w.u8(0)
		return w.bytes
	w.u8(1)
	var keys: Array[int] = []
	keys.assign(f.plots.keys())
	keys.sort()
	w.u32(keys.size())
	for i: int in keys:
		w.u32(i)
		w.u32(f.plots[i].progress)
		w.u32(f.plots[i].water_left)
	return w.bytes


static func _sorted_cells(d: Dictionary[Vector2i, int]) -> Array[Vector2i]:
	var keys: Array[Vector2i] = []
	keys.assign(d.keys())
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return keys


static func _forest_bytes(f: Forest) -> PackedByteArray:
	var w: Writer = Writer.new()
	if f == null:
		w.u8(0)
		return w.bytes
	w.u8(1)
	var hit_cells: Array[Vector2i] = _sorted_cells(f.hits)
	w.u32(hit_cells.size())
	for c: Vector2i in hit_cells:
		w.u16(c.x)
		w.u16(c.y)
		w.u16(f.hits[c])
	var stumps: Array[Vector2i] = _sorted_cells(f.regrow)
	w.u32(stumps.size())
	for c: Vector2i in stumps:
		w.u16(c.x)
		w.u16(c.y)
		w.u32(f.regrow[c])
	return w.bytes


static func _herd_bytes(h: Creatures) -> PackedByteArray:
	var w: Writer = Writer.new()
	if h == null:
		w.u8(0)
		return w.bytes
	w.u8(1)
	w.s64(h.rng.state)
	w.u32(h.clock)
	w.u32(h.next_id)
	var n: int = mini(h.list.size(), MAX_ACTORS)
	w.u16(n)
	for i: int in n:
		var c: CreatureSim = h.list[i]
		w.u32(c.id)
		w.text(String(c.kind))
		w.vec(c.pos)
		w.vec(c.home)
		w.u8(c.facing)
		w.u8(c.state)
		w.u32(c.state_ticks)
		w.s32(clampi(c.hp, 0, 0xFFFF))
		w.vec(c.target)
		w.vec(c.flee_from)
		w.u32(c.idle_ticks)
		w.u8(1 if c.walking else 0)
		w.u32(c.stun_ticks)
		w.u8(clampi(c.slow_pct, 0, 100))
		w.u32(c.slow_ticks)
		w.u32(c.poison_damage)
		w.u32(c.poison_ticks)
		w.u32(c.poison_timer)
		w.u32(c.clock)
		w.u8(c.flash_ticks)
		w.u8(1 if c.bound else 0)
		w.u8(c.refused_ticks)
	var waits: int = mini(h.waiting.size(), MAX_ACTORS)
	w.u16(waits)
	for i: int in waits:
		w.text(String(h.waiting[i].kind))
		w.u32(h.waiting[i].due)
	return w.bytes


static func _boss_bytes(f: BossFight) -> PackedByteArray:
	return _record_bytes(boss_record(f))


## Boss fight `f` as a file keeps it (null: none).
static func boss_record(f: BossFight) -> BossRecord:
	if f == null or f.sim == null:
		return null
	var rec: BossRecord = BossRecord.new()
	rec.rng_state = f.rng.state
	rec.next_id = f.next_id
	rec.state = BOSS_DEAD if f.sim.state == BossSim.State.DEAD else (BOSS_AWAKE if f.sim.awake() else BOSS_ASLEEP)
	var waits: bool = f.called and rec.state == BOSS_DEAD  # a session's: called back offline, it lies here and its pillars with it
	if waits:
		rec.state = BOSS_ASLEEP
	rec.clock = f.sim.clock
	rec.state_ticks = 0 if waits else f.sim.state_ticks
	for i: int in mini(f.pillars.size(), NetProtocol.PILLARS_MAX):
		if waits:  # what the file had: they stand again where it waits
			rec.hits.append(0)
			rec.fallen.append(false)
			continue
		rec.hits.append(mini(f.pillars[i].hits, BossFight.Pillar.hits_per_state() * 3))  # as site() cuts them: a test flag may give more
		rec.fallen.append(f.pillars[i].fallen)
	return rec


static func _record_bytes(rec: BossRecord) -> PackedByteArray:
	var w: Writer = Writer.new()
	if rec == null:
		w.u8(0)
		return w.bytes
	w.u8(1)
	w.s64(rec.rng_state)
	w.u32(rec.next_id)
	w.u8(rec.state)
	w.u32(rec.clock)
	w.u32(rec.state_ticks)
	w.u8(rec.hits.size())
	for i: int in rec.hits.size():
		w.u16(rec.hits[i])
		w.u8(1 if rec.fallen[i] else 0)
	return w.bytes


## 2-3: the spread's section (the class comment's SPRD).
static func _spread_bytes(rec: SpreadRecord) -> PackedByteArray:
	var w: Writer = Writer.new()
	if rec == null:
		w.u8(0)
		return w.bytes
	w.u8(1)
	w.u32(clampi(rec.clock, 0, Config.SPREAD_INTERVAL_TICKS - 1))
	var n: int = mini(rec.sources.size(), MAX_SPREAD_SOURCES)
	w.u8(n)
	for i: int in n:
		var r: SpreadSourceRecord = rec.sources[i]
		w.u8(r.kind)
		w.u8(r.zone)
		w.u16(r.cell.x)
		w.u16(r.cell.y)
		w.s32(clampi(r.hp, 0, Config.ASH_SHRINE_HP))
		w.s64(r.rng_state)
	return w.bytes


## R92: the villagers' section (the class comment's FOLK).
static func _folk_bytes(p: WorldProgress) -> PackedByteArray:
	var w: Writer = Writer.new()
	if p == null:
		w.u8(0)
		return w.bytes
	w.u8(1)
	w.u32(p.day)
	w.u8(p.day_tier)
	var names: Array[StringName] = p.served.duplicate()
	names.append_array(p.served_unknown)  # format-29: after the ones this build knows, those it only keeps
	names = names.slice(0, NAMED_MAX)
	w.u8(names.size())
	for id: StringName in names:
		w.text(String(id))
	return w.bytes


## format-29: SOLD or TALE (`tag`) of progress `p` (the class comment's: the money bought today by lane, a u16 each; the favours each
## villager has had, a u8 each), in the order the progress holds them. A world without progress: none.
static func _named_bytes(p: WorldProgress, tag: String) -> PackedByteArray:
	var named: Dictionary[StringName, int] = {}
	if p != null:
		named = p.bought if tag == "SOLD" else p.tales
	var w: Writer = Writer.new()
	w.u8(1)
	w.u8(mini(named.size(), NAMED_MAX))
	var left: int = NAMED_MAX
	for id: StringName in named:
		if left == 0:
			break
		left -= 1
		w.text(String(id))
		if tag == "SOLD":
			w.u16(named[id])
		else:
			w.u8(named[id])
	return w.bytes


## format-29: the day's marks and the pilgrim road (the class comment's LIFE).
static func _life_bytes(p: WorldProgress) -> PackedByteArray:
	var w: Writer = Writer.new()
	w.u8(1)
	w.u8(p.marks if p != null else 0)
	w.u16(p.road if p != null else 0)
	return w.bytes


## format-29: the classes that paid for each boss's call (the class comment's CALL).
static func _call_bytes(p: WorldProgress) -> PackedByteArray:
	var w: Writer = Writer.new()
	w.u8(WorldProgress.BOSSES)
	for i: int in WorldProgress.BOSSES:
		w.u16(p.paid_by(i) & WorldProgress.class_bits() if p != null else 0)
	return w.bytes


## format-29: the night's procession (the class comment's PROC): `rec` as it is while its shrine is one of the `sources` the file's SPRD
## holds and its priest (if it has left) one of `heretics`, the surface's as ARN0 holds them; else none tonight, what the reader would
## make of it with a note.
static func _procession_bytes(rec: ProcessionRecord, sources: int, heretics: Array[HereticSim]) -> PackedByteArray:
	var on: bool = rec != null and rec.shrine >= 0 and rec.shrine < sources and rec.shrine != NO_PROCESSION and rec.priest >= 0
	if on and rec.priest != 0:
		on = heretics.any(func(h: HereticSim) -> bool: return h.id == rec.priest)
	var w: Writer = Writer.new()
	w.u8(1)
	w.u8(rec.shrine if on else NO_PROCESSION)
	w.u32(rec.priest if on else 0)
	w.u16(clampi(rec.prayed, 0, PROCESSION_PRAYED_MAX) if on else 0)
	w.u8(clampi(rec.left, 0, PROCESSION_LEFT_MAX) if on else 0)
	w.u8(0)
	return w.bytes


# --- reading -------------------------------------------------------------------------------------------------------

static func _refused(why: String) -> Saved:
	var s: Saved = Saved.new()
	s.error = why
	return s


## Whether `bytes` are a world file as some build wrote it (its mark and its checksum), whatever its version.
static func is_whole(bytes: PackedByteArray) -> bool:
	return bytes.size() >= HEADER_BYTES + FOOTER_BYTES and bytes.slice(0, 4) == MAGIC \
		and WorldSnapshot.md5(bytes.slice(0, bytes.size() - FOOTER_BYTES)) == bytes.slice(bytes.size() - FOOTER_BYTES)


## The world in file bytes `bytes`, or a Saved with `error` (the class comment's checks; nothing half made).
static func read(bytes: PackedByteArray) -> Saved:
	if bytes.size() < HEADER_BYTES + FOOTER_BYTES:
		return _refused("not a world file (%d bytes)" % bytes.size())
	if bytes.slice(0, 4) != MAGIC:
		return _refused("not a world file (no EVSW mark)")
	var version: int = bytes.decode_u16(4)
	if version < FORMAT_VERSION_MIN or version > FORMAT_VERSION:
		return _refused("world file format %d, this game reads %d to %d" % [version, FORMAT_VERSION_MIN, FORMAT_VERSION])
	var body: PackedByteArray = bytes.slice(0, bytes.size() - FOOTER_BYTES)
	if not is_whole(bytes):
		return _refused("damaged (its checksum does not match: cut short or changed)")
	var r: Reader = Reader.new(body, 6)
	var flags: int = r.u16()
	var count: int = r.u32()
	var tags: PackedStringArray = [TAGS_V1, TAGS_V2, TAGS_V3, TAGS_V4, TAGS_V5, TAGS_V6, TAGS][version - 1]  # 2-3
	if flags != 0 or count != tags.size():
		return _refused("%d sections (flags %d), version %d has %d" % [count, flags, version, tags.size()])
	var sections: Dictionary[String, PackedByteArray] = {}
	for i: int in count:
		var tag_bytes: PackedByteArray = r.take(4)
		var n: int = r.u32()
		var payload: PackedByteArray = r.take(n)
		if not r.ok:
			return _refused("section %d is cut short" % i)
		var tag: String = tag_bytes.get_string_from_ascii() if _ascii(tag_bytes) else "?"
		if not tags.has(tag) or sections.has(tag):
			return _refused("unknown or repeated section '%s'" % tag)
		sections[tag] = payload
	if not r.done():
		return _refused("bytes after the last section")
	var s: Saved = Saved.new()
	var why: String = _read_meta(sections["META"], s)
	if why.is_empty():
		why = _read_items(sections["ITEM"])
	for m: int in MAPS:
		if why.is_empty() and sections.has("MAP%d" % m):
			why = _read_map(sections["MAP%d" % m], m, s, version)
	for m: int in MAPS:
		if not s.maps.has(m):
			continue  # 2-3: no second dungeon in this file (or a map refused: `why`)
		if why.is_empty():
			why = _read_arena(sections["ARN%d" % m], m, s, version)
		if why.is_empty():
			why = _read_farm(sections["FRM%d" % m], m, s)
		if why.is_empty():
			why = _read_forest(sections["FOR%d" % m], m, s)
	if why.is_empty():
		why = _read_shop(sections["SHOP"], s)
	if why.is_empty():
		why = _read_herd(sections["HERD"], s)
	if why.is_empty():
		why = _read_boss(sections["BOSS"], s)
	if why.is_empty() and version >= 2:
		why = _read_time(sections["TIME"], s)  # 2-3 (a version 1 file: the morning)
	if why.is_empty() and version >= 3:
		why = _read_spread(sections["SPRD"], s)  # 2-3 (a version 1 or 2 file: none)
	if why.is_empty() and version >= 5:
		why = _read_boss2(sections["BOS2"], s)  # 2-3 (a file before it: the saint asleep, not defeated)
	if why.is_empty():
		why = _read_folk(sections["FOLK"] if version >= 6 else PackedByteArray([0]), s)  # R92 (a file before it: the first day)
	if why.is_empty() and version >= FORMAT_LIFE:
		why = _read_named(sections["SOLD"], "SOLD", s)  # format-29 (a file before them: nothing bought, no favours, no marks, no road)
	if why.is_empty() and version >= FORMAT_LIFE:
		why = _read_named(sections["TALE"], "TALE", s)
	if why.is_empty() and version >= FORMAT_LIFE:
		why = _read_life(sections["LIFE"], s)
	if version >= FORMAT_FOES:  # format-29 (a file before them: no third boss, nothing paid, no procession, generator 0)
		for m: int in SPARE_MAPS:
			if why.is_empty():
				why = _read_spare(sections, m)
		if why.is_empty():
			why = _read_boss3(sections["BOS3"], s)
		if why.is_empty():
			why = _read_calls(sections["CALL"], s)
		if why.is_empty():
			why = _read_procession(sections["PROC"], s)
		if why.is_empty():
			why = _read_dungeon_gen(sections["DGEN"])
	if not why.is_empty():
		return _refused(why)
	_refit_village(s)
	return s


## R112: a world of the river village's earlier plan gets the one of now (Village.refit), and who stood where a wall is now stands beside it.
static func _refit_village(s: Saved) -> void:
	var d: WorldData = s.maps[Config.MAP_SURFACE]
	if not Village.refit(d):
		return
	s.fitted.append("%s: the river village laid out as it is now" % Config.MAP_NAMES[Config.MAP_SURFACE])
	s.hashes[Config.MAP_SURFACE] = d.content_hash()
	var out: Callable = func(feet: Vector2) -> Vector2:
		return feet if Movement.can_stand(d, feet) or not Village.near(d, Aim.feet_cell(feet)) else Arena.spawn_feet(Village.open_by(d, Aim.feet_cell(feet)))
	for h: HereticRecord in s.arenas[Config.MAP_SURFACE].heretics:
		h.pos = out.call(h.pos)
		h.home = out.call(h.home)
	if s.herd != null:
		for c: CreatureRecord in s.herd.creatures:
			c.pos = out.call(c.pos)
			c.home = out.call(c.home)


## R92: the day and who was served on it, into the surface's progress. format-29: a villager this build does not know is kept as the file
## names it, apart from the known ones and with no note (a note would keep this world from being saved: Main._world_part); the same name
## twice is no FOLK, whoever it is.
static func _read_folk(bytes: PackedByteArray, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	var surface: WorldData = s.maps.get(Config.MAP_SURFACE, null)
	if has == 0:
		if surface != null and surface.progress != null:
			surface.progress.day_tier = surface.progress.altar_tier
		return "" if r.done() else "FOLK is not one"
	var day: int = r.u32()
	var tier: int = r.u8()
	var n: int = r.u8()
	var served: Array[StringName] = []
	var unknown: Array[StringName] = []
	for i: int in n:
		var id: StringName = StringName(r.text())
		if not r.ok or served.has(id) or unknown.has(id):
			return "FOLK is not one"
		if VillagerTalk.knows(id):
			served.append(id)
		else:
			unknown.append(id)
	if has != 1 or not r.done() or day < 1 or day > WorldProgress.DAY_MAX:
		return "FOLK is not one"
	if tier > Config.ALTAR_TIER_MAX:
		s.fitted.append("FOLK: the day's altar tier %d cut to %d" % [tier, Config.ALTAR_TIER_MAX])
		tier = Config.ALTAR_TIER_MAX
	if surface != null:
		if surface.progress == null:
			surface.progress = WorldProgress.new()
		surface.progress.day = day
		surface.progress.day_tier = tier
		surface.progress.served = served
		surface.progress.served_unknown = unknown
	return ""


## format-29: the surface's progress for a cell of SOLD, TALE or LIFE to go into (made when the world has none; null: no surface).
static func _progress_for(s: Saved) -> WorldProgress:
	var surface: WorldData = s.maps.get(Config.MAP_SURFACE, null)
	if surface == null:
		return null
	if surface.progress == null:
		surface.progress = WorldProgress.new()
	return surface.progress


## format-29: the four sections of spare map `m` (SPARE_MAPS): each must hold "none", as capture writes it.
static func _read_spare(sections: Dictionary[String, PackedByteArray], m: int) -> String:
	if sections["MAP%d" % m] != PackedByteArray([NO_MAP]):
		return "this game has no map %d (MAP%d holds one)" % [m, m]
	for tag: String in ["ARN%d" % m, "FRM%d" % m, "FOR%d" % m]:
		if sections[tag] != PackedByteArray([0]):
			return "this game has no map %d (%s holds something)" % [m, tag]
	return ""


## format-29: BOS3: whether the third boss was killed, and its fight's record (BOS2's shape; Saved.boss3).
static func _read_boss3(bytes: PackedByteArray, s: Saved) -> String:
	if bytes.is_empty() or bytes[0] > 1:
		return "BOS3 is not one"
	var p: WorldProgress = _progress_for(s) if bytes[0] == 1 else null
	if p != null:
		p.boss3_defeated = true
	return _read_boss(bytes.slice(1), s, "BOS3")


## format-29: CALL: the classes that paid for each boss's call, into the surface's progress (WorldProgress.paid).
static func _read_calls(bytes: PackedByteArray, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var n: int = r.u8()
	if r.ok and n != WorldProgress.BOSSES:
		return "CALL has %d bosses' cells, this game's has %d" % [n, WorldProgress.BOSSES]
	var paid: PackedInt32Array = []
	for i: int in WorldProgress.BOSSES:
		paid.append(r.u16())
	if not r.done():
		return "CALL is not one"
	var any: bool = false
	for i: int in WorldProgress.BOSSES:
		var unknown: int = paid[i] & ~WorldProgress.class_bits()
		if unknown != 0:
			s.fitted.append("call %d: paid by classes this game has not (bits %d): left out" % [i, unknown])
			paid[i] &= WorldProgress.class_bits()
		any = any or paid[i] != 0
	var p: WorldProgress = _progress_for(s) if any else null  # nothing to keep: a world without progress stays without
	if p != null:
		p.paid = paid
	return ""


## format-29: PROC: the night's procession (Saved.procession; null: none tonight). Read after SPRD and the arenas: its shrine is one of the
## spread's sources, its priest one of the surface's heretics.
static func _read_procession(bytes: PackedByteArray, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	var p: ProcessionRecord = ProcessionRecord.new()
	p.shrine = r.u8()
	p.priest = r.u32()
	p.prayed = r.u16()
	p.left = r.u8()
	var spare: int = r.u8()
	if has != 1 or spare != 0 or not r.done():
		return "PROC is not one"
	if p.shrine == NO_PROCESSION:
		if p.priest != 0 or p.prayed != 0 or p.left != 0:
			s.fitted.append("procession: none tonight, yet priest %d, %d ticks prayed, %d escorts gone: left out" % [p.priest, p.prayed, p.left])
		return ""
	var sources: int = s.spread.sources.size() if s.spread != null else 0
	var arena: ArenaRecord = s.arenas.get(Config.MAP_SURFACE, null)
	var walks: bool = p.priest == 0
	if arena != null and not walks:
		walks = arena.heretics.any(func(h: HereticRecord) -> bool: return h.id == p.priest)
	if p.shrine >= sources:
		s.fitted.append("procession: shrine %d of %d: none tonight" % [p.shrine, sources])
		return ""
	if not walks:
		s.fitted.append("procession: its priest, heretic %d, is not on the surface: none tonight" % p.priest)
		return ""
	if p.prayed > PROCESSION_PRAYED_MAX:
		s.fitted.append("procession: %d ticks prayed cut to %d" % [p.prayed, PROCESSION_PRAYED_MAX])
		p.prayed = PROCESSION_PRAYED_MAX
	if p.left > PROCESSION_LEFT_MAX:
		s.fitted.append("procession: %d escorts gone cut to %d" % [p.left, PROCESSION_LEFT_MAX])
		p.left = PROCESSION_LEFT_MAX
	s.procession = p
	return ""


## format-29: DGEN: the dungeons' generator's number, which must be this game's (a session's welcome names the same number and is
## refused the same way: NetProtocol.decode_welcome). Not fitted with a note as a value past this build's table is (docs/design/format.md,
## principle 3, rule 1: a shape or a state's number is refused): fitting it would have this build's generator make the dungeons of a
## world that says another made them.
static func _read_dungeon_gen(bytes: PackedByteArray) -> String:
	if bytes.size() != 2 or bytes[0] != 1:
		return "DGEN is not one"
	if bytes[1] != DUNGEON_GEN:
		return "dungeon generator %d, this game has %d" % [bytes[1], DUNGEON_GEN]
	return ""


## format-29: SOLD or TALE (`tag`): names with a number each (a u16 of money, a u8 of favours), into the surface's progress as they are, in
## their order. A name this build does not know is kept (the class comment).
static func _read_named(bytes: PackedByteArray, tag: String, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	var n: int = r.u8()
	var read: Dictionary[StringName, int] = {}
	for i: int in n:
		var id: StringName = StringName(r.text())
		var v: int = r.u16() if tag == "SOLD" else r.u8()
		if not r.ok or id.is_empty() or read.has(id):
			return "%s is not one" % tag
		read[id] = v
	if has != 1 or not r.done():
		return "%s is not one" % tag
	if read.is_empty():
		return ""  # nothing to keep: a world without progress stays without
	var p: WorldProgress = _progress_for(s)
	if p != null and tag == "SOLD":
		p.bought = read
	elif p != null:
		p.tales = read
	return ""


## format-29: LIFE: the day's marks and the pilgrim road, into the surface's progress as they are (no bit of either is refused or cleared).
static func _read_life(bytes: PackedByteArray, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	var marks: int = r.u8()
	var road: int = r.u16()
	if has != 1 or not r.done():
		return "LIFE is not one"
	if marks == 0 and road == 0:
		return ""
	var p: WorldProgress = _progress_for(s)
	if p != null:
		p.marks = marks
		p.road = road
	return ""


## 2-3: the corruption spread (SPRD).
static func _read_spread(bytes: PackedByteArray, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	if has == 0:
		return "" if r.done() else "SPRD is not one"
	var rec: SpreadRecord = SpreadRecord.new()
	rec.clock = r.u32()
	var n: int = r.u8()
	if has != 1 or n > MAX_SPREAD_SOURCES:
		return "SPRD is not one"
	for i: int in n:
		var src: SpreadSourceRecord = SpreadSourceRecord.new()
		src.kind = r.u8()
		src.zone = r.u8()
		src.cell = Vector2i(r.u16(), r.u16())
		src.hp = r.s32()
		src.rng_state = r.s64()
		if src.kind >= CorruptionSpread.KIND_NAMES.size() or src.zone == 0 or src.hp < 0:
			return "SPRD source %d is not one" % i
		if src.hp > Config.ASH_SHRINE_HP:
			s.fitted.append("spread source %d: its HP %d cut to %d" % [i, src.hp, Config.ASH_SHRINE_HP])  # a tuned ASH_SHRINE_HP
			src.hp = Config.ASH_SHRINE_HP
		rec.sources.append(src)
	if not r.done():
		return "SPRD is not one"
	if rec.clock >= Config.SPREAD_INTERVAL_TICKS:
		s.fitted.append("the spread's clock %d past this game's %d ticks: 0" % [rec.clock, Config.SPREAD_INTERVAL_TICKS])  # a tuned interval
		rec.clock = 0
	s.spread = rec
	return ""


## 2-3: the surface's clock.
static func _read_time(bytes: PackedByteArray, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var t: int = r.u32()
	if not r.done():
		return "TIME is not one"
	if t >= DayClock.cycle():
		s.fitted.append("the clock %d past this game's day of %d ticks: the morning" % [t, DayClock.cycle()])  # a tuned DAY_TICKS
		t = Config.DAY_START_TICKS
	s.clock = t
	return ""


static func _ascii(b: PackedByteArray) -> bool:
	for v: int in b:
		if v < 0x20 or v > 0x7e:
			return false
	return true


static func _read_meta(bytes: PackedByteArray, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	s.world_seed = r.s64()
	s.saved_unix = r.s64()
	s.ticks = r.s64()
	s.deaths = r.u32()
	s.prayers = r.u32()
	s.protocol = r.u16()
	s.name = r.text()
	if not r.done() or s.ticks < 0:
		return "META is not one"
	return ""


static func _read_items(bytes: PackedByteArray) -> String:
	var r: Reader = Reader.new(bytes)
	var n: int = r.u16()
	var ids: Array[StringName] = ItemDB.ids()
	if n > ids.size():
		return "saved with %d item kinds, this game knows %d" % [n, ids.size()]
	for i: int in n:
		var id: String = r.text()
		if r.ok and StringName(id) != ids[i]:
			return "item %d is '%s' in the file, '%s' in this game (the item table changed)" % [i, id, ids[i]]
	if not r.done():
		return "ITEM is not one"
	return ""


## The map of section MAP<m> (`bytes`) into `s`, or why not. `version`: the file's, which says the shape of the map's bytes (lift_raw). It has
## no default (review): a caller that left it out would read an old file's bytes as this build's.
static func _read_map(bytes: PackedByteArray, m: int, s: Saved, version: int) -> String:
	if OPTIONAL_MAPS.has(m) and bytes.size() == 1 and bytes[0] == NO_MAP:
		return ""  # 2-3: a world without a second dungeon
	var r: Reader = Reader.new(bytes)
	var map_id: int = r.u8()
	var raw_size: int = r.u32()
	var hash: String = r.take(16).hex_encode()
	var serial: int = r.u32()
	var last: Rect2i = Rect2i(r.u16(), r.u16(), r.u16(), r.u16())
	var chest_slots: int = r.u8()
	var offer_ids: Array[StringName] = []
	var offer_count: int = r.u8()
	for i: int in offer_count:
		offer_ids.append(StringName(r.text()))
	var packed_size: int = r.u32()
	var packed: PackedByteArray = r.take(packed_size)
	if not r.done() or map_id != m or chest_slots < 1:
		return "map %d's section is not one" % m
	if packed.is_empty() or raw_size < WorldSnapshot.HEADER_SIZE or raw_size > WorldSnapshot.MAX_RAW * 2:
		return "map %s does not decode" % Config.MAP_NAMES[m]
	var raw: PackedByteArray = packed.decompress(raw_size, WorldSnapshot.COMPRESSION)
	if raw.size() != raw_size:
		return "map %s does not decode" % Config.MAP_NAMES[m]
	# format-29: an older file's map in this build's shape, before anything is fitted: the bytes compared below (was anything fitted, is the
	# hash the file's) are the lifted ones, and the lift itself is no fitting (no note).
	var lifted: PackedByteArray = lift_raw(raw, chest_slots, version)
	if lifted.is_empty():
		return "map %s does not decode" % Config.MAP_NAMES[m]  # not the layout its version names (never read as it is: lift_raw)
	raw = lifted
	var notes: PackedStringArray = []
	var fitted: PackedByteArray = fit_raw(raw, chest_slots, offer_ids, notes)
	var data: WorldData = WorldSnapshot.decode_raw(fitted)
	if data == null or data.map_id != m:
		return "map %s does not decode" % Config.MAP_NAMES[m]
	if fitted == raw and data.content_hash() != hash:
		return "map %s decodes to another world (hash %s, saved %s)" % [Config.MAP_NAMES[m], data.content_hash(), hash]
	for note: String in notes:
		s.fitted.append("%s: %s" % [Config.MAP_NAMES[m], note])
	if fitted != raw:
		hash = data.content_hash()  # fitted to this build: the world as it opens now (the file's own md5 vouched for the bytes)
	if serial < 1 or serial > 0x7FFFFFFF:
		return "map %s's next drop id %d" % [Config.MAP_NAMES[m], serial]
	if last.has_area() and not Rect2i(Vector2i.ZERO, data.size).encloses(last):
		return "map %s's last altar place lies off the map" % Config.MAP_NAMES[m]
	data.drop_serial = serial
	data.boss_site = null  # the boss fight comes from the seed and BOSS (apply_boss), not from the snapshot's site
	if data.collection != null:
		data.collection.take_fresh()  # decoding registers every entry as new: nothing new happened (no log line, no benefit line)
	if data.world_seed != s.world_seed:
		return "map %s has seed %d, the world %d" % [Config.MAP_NAMES[m], data.world_seed, s.world_seed]
	s.maps[m] = data
	s.hashes[m] = hash
	s.last_altar[m] = last
	return ""


## format-29 (review): whether a map's bytes name more chests than a map may hold (WorldSnapshot.MAX_CHESTS: the strict decoder refuses such
## a map). lift_raw and fit_raw both ask here before they walk the chests: a hostile file of a few KB can name 65535 chests of one slot each
## over megabytes of zeros, and walking them cost over a second before the refusal. The lift answers with no bytes (the map is refused there:
## it hands nothing back unlifted), the fitting with the bytes as they are (the decoder refuses them). The two gates need not be equal for
## what a file may open as, since nothing unlifted reaches the fitting any more: each is there for its own walk's cost.
static func too_many_chests(n: int) -> bool:
	return n > WorldSnapshot.MAX_CHESTS


## M13 review: the saved snapshot bytes `raw` of one map, as the build that wrote them shaped them (`chest_slots` slots a chest, `offer_ids`
## the shop's offers in their order: the MAP section says), in this build's shape, so that tuning a PROVISIONAL value (README 임시값: a
## stack's size, an item's durability, the chest's slots, the shop's offers and caps, the most drops, the altar's top tier, a pillar's
## hits) does not lock a world out: counts and durability are cut to this build's most, the drops past Config.MAX_DROPS left out (the
## newest), a chest's stacks put into its first Config.CHEST_SLOTS slots (one that finds no free slot is lost), the shop's stock matched to
## this build's offers by item (a new offer full, a gone one dropped), the collection's entries past this build's table dropped (format-29:
## and the counts of such rows, and a chosen skill this build's class has not), the tier
## and the pillars' hits cut. Each change goes into `notes`. The layout is checked as it is walked; bytes that are not that layout come back
## as they are (the strict snapshot decoder then refuses them: damage stays a refusal). The late-join snapshot itself stays strict.
## format-29 (review): the notes come with the fitted bytes only. Where the walk stops and `raw` comes back as it is, nothing was changed
## and `notes` gets nothing: a map of this build's shape whose section names another slot count (5, 17) walked its chests the wrong way,
## noted "chests had 5 slots" and stopped at the shop, and the file then opened unchanged with that note alone.
static func fit_raw(raw: PackedByteArray, chest_slots: int, offer_ids: Array[StringName], notes: PackedStringArray) -> PackedByteArray:
	var hs: int = WorldSnapshot.HEADER_SIZE
	var said: PackedStringArray = []  # what was changed: handed over with the fitted bytes only (the comment above)
	if raw.size() < hs or raw.decode_u8(20) != WorldData.LAYER_COUNT or chest_slots < 1:
		return raw
	var size: Vector2i = Vector2i(raw.decode_u16(0), raw.decode_u16(2))
	if size.x < 1 or size.y < 1 or size.x > WorldSnapshot.MAX_SIDE or size.y > WorldSnapshot.MAX_SIDE:
		return raw
	var at: int = hs + WorldData.LAYER_COUNT * size.x * size.y
	if raw.size() < at + 2:
		return raw
	var out: PackedByteArray = raw.slice(0, at)
	var cut: Array[int] = [0, 0, 0]  # counts cut, durability cut, tempered uses cut
	# The drops (u16 n + DROP_BYTES each, by id: the oldest first).
	var drops: int = raw.decode_u16(at)
	at += 2
	if raw.size() < at + WorldData.DROP_BYTES * drops + 2:
		return raw
	var kept: int = mini(drops, Config.MAX_DROPS)
	var head: PackedByteArray = PackedByteArray([0, 0])
	head.encode_u16(0, kept)
	out.append_array(head)
	for i: int in kept:
		var d: PackedByteArray = raw.slice(at + WorldData.DROP_BYTES * i, at + WorldData.DROP_BYTES * (i + 1))
		var def: ItemDB.ItemDef = ItemDB.get_def(ItemDB.id_at(d.decode_u8(4)))
		if def != null and d.decode_u8(5) > def.stack_max:
			d.encode_u8(5, def.stack_max)
			cut[0] += 1
		out.append_array(d)
	if drops > kept:
		said.append("%d drops past the most (%d) left out" % [drops - kept, Config.MAX_DROPS])
	at += WorldData.DROP_BYTES * drops
	# The chests (u16 n + per chest u16 x, u16 y, chest_slots stacks).
	var chests: int = raw.decode_u16(at)
	at += 2
	if too_many_chests(chests):
		return raw  # unwalked (too_many_chests): the decoder refuses it
	var chest_bytes: int = 4 + EditLog.STACK_BYTES * chest_slots
	if raw.size() < at + chest_bytes * chests + 1:
		return raw
	head = PackedByteArray([0, 0])
	head.encode_u16(0, chests)
	out.append_array(head)
	var lost: int = 0
	for i: int in chests:
		var c: int = at + chest_bytes * i
		out.append_array(raw.slice(c, c + 4))
		var slots: Array[PackedByteArray] = []
		for k: int in Config.CHEST_SLOTS:
			var empty: PackedByteArray = PackedByteArray()
			empty.resize(EditLog.STACK_BYTES)
			slots.append(empty)
		var extra: Array[PackedByteArray] = []
		for k: int in chest_slots:
			var st: PackedByteArray = _fit_stack(raw.slice(c + 4 + EditLog.STACK_BYTES * k, c + 4 + EditLog.STACK_BYTES * (k + 1)), cut)
			if k < Config.CHEST_SLOTS:
				slots[k] = st
			elif st[0] != 0:
				extra.append(st)
		for st: PackedByteArray in extra:
			var free: int = -1
			for k: int in slots.size():
				if slots[k][0] == 0:
					free = k
					break
			if free < 0:
				lost += 1
			else:
				slots[free] = st
		for st: PackedByteArray in slots:
			out.append_array(st)
	if chest_slots != Config.CHEST_SLOTS:
		said.append("chests had %d slots, now %d%s" % [chest_slots, Config.CHEST_SLOTS,
			" (%d stacks found no slot and are lost)" % lost if lost > 0 else ""])
	at += chest_bytes * chests
	# The shop (u8 offers + a count each), matched to this build's offers by item.
	var offers: int = raw.decode_u8(at)
	at += 1
	if raw.size() < at + offers or (offers != 0 and offers != offer_ids.size()):
		return raw
	if offers == 0:
		out.append(0)
	else:
		var now: Array[Shop.Offer] = Shop.offers()
		var stock: PackedByteArray = PackedByteArray()
		var changed: bool = now.size() != offers
		for k: int in now.size():
			var j: int = offer_ids.find(now[k].item)
			var left: int = now[k].cap if j < 0 else mini(raw.decode_u8(at + j), now[k].cap)
			changed = changed or j != k or (j >= 0 and left != raw.decode_u8(at + j))
			stock.append(left)
		out.append(stock.size())
		out.append_array(stock)
		if changed:
			said.append("the shop's stock matched to this game's %d offers (%d saved)" % [now.size(), offers])
	at += offers
	# The rare zone (copied), the collection (entries past this build's table dropped).
	if raw.size() < at + 1:
		return raw
	var zone: int = raw.decode_u8(at)
	var zone_end: int = at + 1 + (WorldSnapshot.ZONE_BYTES if zone == 1 else 0)
	if raw.size() < zone_end + 1:
		return raw
	out.append_array(raw.slice(at, zone_end))
	at = zone_end
	var has_col: int = raw.decode_u8(at)
	var col_end: int = at + 1 + (WorldSnapshot.COLLECTION_BYTES if has_col == 1 else 0)
	if raw.size() < col_end + 1:
		return raw
	var col: PackedByteArray = raw.slice(at, col_end)
	if has_col == 1:
		# format-29: the block is the same size whatever the table holds. What this build's table and classes have no place for goes, each
		# kind with its note: a registered row past the table (as before), a count on such a row, a chosen skill the class has not.
		var entries_out: int = 0
		var counts_out: int = 0
		for i: int in range(Collection.total(), Collection.ROWS):
			if not Collection.row_at(i).is_empty():
				continue
			var bit_at: int = 1 + (i >> 3)
			if (col[bit_at] & (1 << (i & 7))) != 0:
				col[bit_at] &= ~(1 << (i & 7))
				entries_out += 1
			var count_at: int = 1 + NetProtocol.COLLECTION_COUNTS_AT + 2 * i
			if col.decode_u16(count_at) != 0:
				col.encode_u16(count_at, 0)
				counts_out += 1
		if entries_out > 0:
			said.append("collection entries past this game's %d left out" % Collection.total())
		if counts_out > 0:
			said.append("%d collection counts past this game's %d rows left out" % [counts_out, Collection.total()])
		var chosen_out: int = 0
		for i: int in Collection.CLASSES:
			var chosen_at: int = 1 + NetProtocol.COLLECTION_CHOSEN_AT + i
			if not Collection.choice_known(i, col[chosen_at]):
				col[chosen_at] = 0
				chosen_out += 1
		if chosen_out > 0:
			said.append("%d chosen skills this game's classes do not have left out" % chosen_out)
	out.append_array(col)
	at = col_end
	# The progress (the tier cut to this build's top), the boss site (each pillar's hits cut to its broken state).
	var has_progress: int = raw.decode_u8(at)
	var progress_end: int = at + 1 + (WorldSnapshot.PROGRESS_BYTES if has_progress == 1 else 0)
	if raw.size() < progress_end + 1:
		return raw
	var progress: PackedByteArray = raw.slice(at, progress_end)
	if has_progress == 1 and progress[1] > Config.ALTAR_TIER_MAX:
		said.append("the altar's tier %d cut to %d" % [progress[1], Config.ALTAR_TIER_MAX])
		progress[1] = Config.ALTAR_TIER_MAX
	out.append_array(progress)
	at = progress_end
	var site: PackedByteArray = raw.slice(at)
	if site.size() >= 1 + WorldSnapshot.SITE_BYTES and site[0] == 1:
		var n: int = site.decode_u8(1 + WorldSnapshot.SITE_BYTES - 1)
		var broken: int = BossFight.Pillar.hits_per_state() * 3
		var pillars_cut: int = 0
		for k: int in n:
			var p: int = 1 + WorldSnapshot.SITE_BYTES + WorldSnapshot.SITE_PILLAR_BYTES * k
			if site.size() < p + WorldSnapshot.SITE_PILLAR_BYTES:
				break
			if site[p + 4] > broken or (site[p + 5] == 1 and site[p + 4] != broken):
				site[p + 4] = broken if site[p + 5] == 1 else mini(site[p + 4], broken)
				pillars_cut += 1
		if pillars_cut > 0:
			said.append("%d boss pillars' hits cut to this game's broken state (%d)" % [pillars_cut, broken])
	out.append_array(site)
	if cut[0] > 0:
		said.append("%d stacks cut to their stack size" % cut[0])
	if cut[1] > 0:
		said.append("%d stacks' durability cut to full" % cut[1])
	if cut[2] > 0:
		said.append("%d stacks' tempered uses cut to this game's most (%d)" % [cut[2], Config.HAMMER_KEEPS])
	notes.append_array(said)
	return out


## format-29: the snapshot bytes `raw` of one map as a file of `version` holds them (`chest_slots` slots a chest, as its MAP section says), in
## the shape of FORMAT_VERSION: for a version up to FORMAT_OLD_MAPS every chest slot gets its two new bytes (EditLog.STACK_BYTES_V6 ->
## STACK_BYTES: no inscription, no tempered uses) and a collection (the map whose flag says it has one: the surface) its new cells
## (WorldSnapshot.COLLECTION_BYTES_V6 -> COLLECTION_BYTES: the rows registered and the kills as they were, no count, no chosen skill), all
## else as it is. Only the version says which shape `raw` has: bytes of a newer version come back as they are, and bytes of a version up
## to FORMAT_OLD_MAPS come back lifted or not at all. Where the walk cannot go on (too short, a size or a layer count that is none, more chests
## than a map holds, a tail that ends early) the answer is no bytes, which _read_map refuses. It must never be `raw` itself: bytes of this
## build's shape under an old version's number would then be fitted and decoded as they are (review of commit 4: a chest whose old-shape
## walk ran off the end opened without a note, and one that needed fitting opened unchecked against the file's hash, marks and all). Every
## later step of the lift (a new tail of the map's bytes) is to refuse the same way.
static func lift_raw(raw: PackedByteArray, chest_slots: int, version: int) -> PackedByteArray:
	if version > FORMAT_OLD_MAPS:
		return raw
	var none: PackedByteArray = PackedByteArray()  # what is not that layout is not handed back: see above
	var hs: int = WorldSnapshot.HEADER_SIZE
	if raw.size() < hs or raw.decode_u8(20) != WorldData.LAYER_COUNT or chest_slots < 1:
		return none
	var size: Vector2i = Vector2i(raw.decode_u16(0), raw.decode_u16(2))
	if size.x < 1 or size.y < 1 or size.x > WorldSnapshot.MAX_SIDE or size.y > WorldSnapshot.MAX_SIDE:
		return none
	var at: int = hs + WorldData.LAYER_COUNT * size.x * size.y
	if raw.size() < at + 2:
		return none
	at += 2 + WorldData.DROP_BYTES * raw.decode_u16(at)
	if raw.size() < at + 2:
		return none
	var chests: int = raw.decode_u16(at)
	at += 2
	if too_many_chests(chests):
		return none  # unwalked (too_many_chests)
	var old_chest: int = 4 + EditLog.STACK_BYTES_V6 * chest_slots
	if raw.size() < at + old_chest * chests:
		return none
	var out: PackedByteArray = raw.slice(0, at)
	var unmarked: PackedByteArray = PackedByteArray()
	unmarked.resize(EditLog.STACK_BYTES - EditLog.STACK_BYTES_V6)
	for i: int in chests:
		var c: int = at + old_chest * i
		out.append_array(raw.slice(c, c + 4))
		for k: int in chest_slots:
			var st: int = c + 4 + EditLog.STACK_BYTES_V6 * k
			out.append_array(raw.slice(st, st + EditLog.STACK_BYTES_V6))
			out.append_array(unmarked)
	# The shop (u8 offers + a count each) and the rare zone as they are, then the collection where the map has one.
	var shop_at: int = at + old_chest * chests
	if raw.size() < shop_at + 1:
		return none
	var zone_at: int = shop_at + 1 + raw.decode_u8(shop_at)
	if raw.size() < zone_at + 1:
		return none
	var col_at: int = zone_at + 1 + (WorldSnapshot.ZONE_BYTES if raw.decode_u8(zone_at) == 1 else 0)
	if raw.size() < col_at + 1:
		return none
	out.append_array(raw.slice(shop_at, col_at + 1))
	var rest: int = col_at + 1
	if raw.decode_u8(col_at) == 1:
		if raw.size() < rest + WorldSnapshot.COLLECTION_BYTES_V6:
			return none
		var col: PackedByteArray = PackedByteArray()
		col.resize(WorldSnapshot.COLLECTION_BYTES)
		col.fill(0)
		col.encode_u16(0, raw.decode_u16(rest))  # the rows registered: the first sixteen
		col.encode_u32(NetProtocol.COLLECTION_KILLS_AT, raw.decode_u32(rest + 2))
		out.append_array(col)
		rest += WorldSnapshot.COLLECTION_BYTES_V6
	out.append_array(raw.slice(rest))
	return out


## M13 review: one chest stack's bytes (EditLog.STACK_BYTES: item + 1, count, grade, durability, format-29: inscription, tempered uses) with its
## count, durability and tempered uses cut to this build's (cut[0], cut[1], cut[2] count them); an unknown item or an empty slot as it is.
static func _fit_stack(st: PackedByteArray, cut: Array[int]) -> PackedByteArray:
	if st.size() != EditLog.STACK_BYTES or st[0] == 0:
		return st
	var def: ItemDB.ItemDef = ItemDB.get_def(ItemDB.id_at(st[0] - 1))
	if def == null:
		return st
	if st[1] > def.stack_max:
		st[1] = def.stack_max
		cut[0] += 1
	if st.decode_u16(3) > def.durability:
		st.encode_u16(3, def.durability)
		cut[1] += 1
	if def.durability > 0 and st[6] > Config.HAMMER_KEEPS:
		st[6] = Config.HAMMER_KEEPS  # format-29: a file from a build whose hammer kept more (an item that does not wear with any: refused)
		cut[2] += 1
	return st


## Whether `p` is inside map `data` (px) with a little slack (feet may sit on the edge).
static func _on_map(p: Vector2, data: WorldData) -> bool:
	var size: Vector2 = Vector2(data.size * Config.TILE)
	return p.x >= 0.0 and p.y >= 0.0 and p.x <= size.x and p.y <= size.y


## The arena of section ARN<m> (`bytes`) into `s`, or why not. `version`: the file's (no default, as _read_map's).
static func _read_arena(bytes: PackedByteArray, m: int, s: Saved, version: int) -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	if has == 0:
		return "" if r.done() else "arena %d is not one" % m
	var data: WorldData = s.maps[m]
	var a: ArenaRecord = ArenaRecord.new()
	a.rng_state = r.s64()
	a.next_id = r.u32()
	a.spawn_timer = r.u32()
	a.shrine_hp = r.s32()
	var n: int = r.u16()
	if has != 1 or a.shrine_hp < 0 or a.next_id < 1 or n > MAX_ACTORS:
		return "arena %d's numbers are out of range" % m
	if a.shrine_hp > Config.SHRINE_HP:
		s.fitted.append("arena %d: the shrine's HP %d cut to %d" % [m, a.shrine_hp, Config.SHRINE_HP])  # M13 review: a tuned SHRINE_HP
		a.shrine_hp = Config.SHRINE_HP
	var ids: Dictionary[int, bool] = {}
	for i: int in n:
		var h: HereticRecord = HereticRecord.new()
		h.id = r.u32()
		h.pos = r.vec()
		h.home = r.vec()
		h.facing = r.u8()
		h.state = r.u8()
		h.state_ticks = r.u32()
		h.hp = r.s32()
		h.cooldown = r.u32()
		h.stuck = r.u32()
		h.poison_damage = r.u32()
		h.poison_ticks = r.u32()
		h.poison_timer = r.u32()
		var lit: int = r.u8()
		h.clock = r.u32()
		h.lit_out = lit == 1
		var elite: int = 0
		if version >= 2:
			# 2-3: its kind and elite (a version 1 file's are knives, not elites).
			var kind: String = r.text()
			elite = r.u8()
			h.kind = StringName(kind)
			h.elite = elite == 1
			if r.ok and not Config.HERETIC_KINDS.has(h.kind):
				s.fitted.append("arena %d: heretic %d of a kind this game has not (%s): a knife" % [m, h.id, kind])
				h.kind = HereticSim.KNIFE
		if version >= FORMAT_FOES:
			# format-29: its marks (a file before 7: none).
			var marks: int = r.u8()
			h.spent = (marks & HERETIC_SPENT) != 0
			h.sinks = (marks >> HERETIC_SINKS_SHIFT) & HERETIC_SINKS_MASK
			h.bearer = (marks & HERETIC_BEARER) != 0
			h.torch = (marks & HERETIC_TORCH) != 0
			if r.ok and (marks & ~HERETIC_MARKS) != 0:
				s.fitted.append("arena %d: heretic %d's marks without a meaning (%d) cleared" % [m, h.id, marks & ~HERETIC_MARKS])
			if r.ok and h.sinks > SINKS_MAX:
				s.fitted.append("arena %d: heretic %d sank %d times, cut to %d" % [m, h.id, h.sinks, SINKS_MAX])
				h.sinks = SINKS_MAX
		if not r.ok or elite > 1 or h.id < 1 or h.id >= a.next_id or ids.has(h.id) or not _on_map(h.pos, data) or not _on_map(h.home, data) \
				or h.facing > RigData.Dir.WEST or h.state >= HereticSim.STATE_NAMES.size() or h.hp < 0 or h.hp > 0xFFFF or lit > 1 \
				or h.state_ticks > 0x7FFFFFFF or h.cooldown > 0x7FFFFFFF or h.poison_ticks > 0x7FFFFFFF:
			return "arena %d's heretic %d is not one" % [m, i]
		var full: int = HereticSim.max_hp_of(h.kind, h.elite)
		if h.hp > full:
			# 2-4a: a tuned kind's HP (or a kind fitted to the knife): a session's client refuses a batch with a heretic past its maximum.
			s.fitted.append("arena %d: heretic %d's HP %d cut to its kind's %d" % [m, h.id, h.hp, full])
			h.hp = full
		ids[h.id] = true
		a.heretics.append(h)
	if version >= FORMAT_FOES:
		# format-29: the elites' rest (a file before 7: the whole rest, the record's own).
		a.elite_rest = r.u32()
		if r.ok and a.elite_rest > Config.HERETIC_ELITE_REST_TICKS:
			s.fitted.append("arena %d: the elites' rest %d cut to %d" % [m, a.elite_rest, Config.HERETIC_ELITE_REST_TICKS])  # a tuned rest
			a.elite_rest = Config.HERETIC_ELITE_REST_TICKS
	if not r.done():
		return "arena %d is not one" % m
	s.arenas[m] = a
	return ""


static func _read_farm(bytes: PackedByteArray, m: int, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	if has == 0:
		return "" if r.done() else "farm %d is not one" % m
	var cells: int = s.maps[m].size.x * s.maps[m].size.y
	var n: int = r.u32()
	if has != 1 or n > cells:
		return "farm %d is not one" % m
	var f: FarmRecord = FarmRecord.new()
	var last: int = -1
	for i: int in n:
		var index: int = r.u32()
		var progress: int = r.u32()
		var water: int = r.u32()
		if not r.ok or index <= last or index >= cells or progress > 0x7FFFFFFF or water > 0x7FFFFFFF:
			return "farm %d's plot %d is not one" % [m, i]
		last = index
		f.plots[index] = Vector2i(progress, water)
	if not r.done():
		return "farm %d is not one" % m
	s.farms[m] = f
	return ""


static func _read_forest(bytes: PackedByteArray, m: int, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	if has == 0:
		return "" if r.done() else "forest %d is not one" % m
	var data: WorldData = s.maps[m]
	var f: ForestRecord = ForestRecord.new()
	var n: int = r.u32()
	if has != 1 or n > data.size.x * data.size.y:
		return "forest %d is not one" % m
	for i: int in n:
		var c: Vector2i = Vector2i(r.u16(), r.u16())
		var hits: int = r.u16()
		if not r.ok or not data.in_bounds(c) or f.hits.has(c):
			return "forest %d's tree %d is not one" % [m, i]
		f.hits[c] = hits
	var k: int = r.u32()
	if k > data.size.x * data.size.y:
		return "forest %d is not one" % m
	for i: int in k:
		var c: Vector2i = Vector2i(r.u16(), r.u16())
		var left: int = r.u32()
		if not r.ok or not data.in_bounds(c) or f.regrow.has(c) or left > 0x7FFFFFFF:
			return "forest %d's stump %d is not one" % [m, i]
		f.regrow[c] = left
	if not r.done():
		return "forest %d is not one" % m
	s.forests[m] = f
	return ""


static func _read_shop(bytes: PackedByteArray, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	if has == 1:
		s.has_shop_clock = true
		s.shop_clock = r.u32()
		s.shop_restocks = r.u32()
	if has > 1 or not r.done() or s.shop_clock > 0x7FFFFFFF or s.shop_restocks > 0x7FFFFFFF:
		return "SHOP is not one"
	return ""


static func _read_herd(bytes: PackedByteArray, s: Saved) -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	if has == 0:
		return "" if r.done() else "HERD is not one"
	var data: WorldData = s.maps[Config.MAP_SURFACE]
	var h: HerdRecord = HerdRecord.new()
	h.rng_state = r.s64()
	h.clock = r.u32()
	h.next_id = r.u32()
	var n: int = r.u16()
	if has != 1 or h.next_id < 1 or h.next_id > NetProtocol.CREATURE_ID_MAX or n > MAX_ACTORS or h.clock > 0x7FFFFFFF:
		return "HERD's numbers are out of range"
	var ids: Dictionary[int, bool] = {}
	for i: int in n:
		var c: CreatureRecord = CreatureRecord.new()
		c.id = r.u32()
		c.kind = StringName(r.text())
		c.pos = r.vec()
		c.home = r.vec()
		c.facing = r.u8()
		c.state = r.u8()
		c.state_ticks = r.u32()
		c.hp = r.s32()
		c.target = r.vec()
		c.flee_from = r.vec()
		c.idle_ticks = r.u32()
		var walking: int = r.u8()
		c.stun_ticks = r.u32()
		c.slow_pct = r.u8()
		c.slow_ticks = r.u32()
		c.poison_damage = r.u32()
		c.poison_ticks = r.u32()
		c.poison_timer = r.u32()
		c.clock = r.u32()
		c.flash_ticks = r.u8()
		var bound: int = r.u8()
		c.refused_ticks = r.u8()
		c.walking = walking == 1
		c.bound = bound == 1
		if r.ok and not String(c.kind).is_empty() and not Config.CREATURES.has(c.kind):
			s.fitted.append("HERD: a creature of kind '%s', which this game has not, left out" % c.kind)  # M13 review: a tuned table
			continue
		if not r.ok or c.id < 1 or c.id > NetProtocol.CREATURE_ID_MAX or ids.has(c.id) or not Config.CREATURES.has(c.kind) \
				or not _on_map(c.pos, data) or not _on_map(c.home, data) or c.facing > RigData.Dir.WEST \
				or c.state >= CreatureSim.STATE_NAMES.size() or c.hp < 0 or c.hp > 0xFFFF or walking > 1 or bound > 1 \
				or c.slow_pct > 100 or c.state_ticks > 0x7FFFFFFF or c.idle_ticks > 0x7FFFFFFF or c.poison_ticks > 0x7FFFFFFF \
				or c.stun_ticks > 0x7FFFFFFF or c.slow_ticks > 0x7FFFFFFF or c.clock > 0x7FFFFFFF:
			return "HERD's creature %d is not one" % i
		ids[c.id] = true
		h.creatures.append(c)
	var waits: int = r.u16()
	if waits > MAX_ACTORS:
		return "HERD's waiting respawns are out of range"
	for i: int in waits:
		var kind: StringName = StringName(r.text())
		var due: int = r.u32()
		if r.ok and not String(kind).is_empty() and not Config.CREATURES.has(kind) and due <= 0x7FFFFFFF:
			s.fitted.append("HERD: a waiting respawn of kind '%s', which this game has not, left out" % kind)  # M13 review
			continue
		if not r.ok or not Config.CREATURES.has(kind) or due > 0x7FFFFFFF:
			return "HERD's waiting respawn %d is not one" % i
		h.waiting.append([kind, due])
	if not r.done():
		return "HERD is not one"
	s.herd = h
	return ""


## 2-3: the saint's section: whether it was defeated (into the surface's progress), then its fight in BOSS's form.
static func _read_boss2(bytes: PackedByteArray, s: Saved) -> String:
	if bytes.is_empty() or bytes[0] > 1:
		return "BOS2 is not one"
	var surface: WorldData = s.maps.get(Config.MAP_SURFACE, null)
	if bytes[0] == 1 and surface != null:
		if surface.progress == null:
			surface.progress = WorldProgress.new()
		surface.progress.boss2_defeated = true
	return _read_boss(bytes.slice(1), s, "BOS2")


static func _read_boss(bytes: PackedByteArray, s: Saved, tag: String = "BOSS") -> String:
	var r: Reader = Reader.new(bytes)
	var has: int = r.u8()
	if has == 0:
		return "" if r.done() else "%s is not one" % tag
	var b: BossRecord = BossRecord.new()
	b.rng_state = r.s64()
	b.next_id = r.u32()
	b.state = r.u8()
	b.clock = r.u32()
	b.state_ticks = r.u32()
	var n: int = r.u8()
	var broken: int = BossFight.Pillar.hits_per_state() * 3
	if has != 1 or b.state > BOSS_DEAD or n > NetProtocol.PILLARS_MAX or b.next_id < 1 or b.clock > 0x7FFFFFFF \
			or b.state_ticks > 0x7FFFFFFF:
		return "%s's numbers are out of range" % tag
	for i: int in n:
		var hits: int = r.u16()
		var fallen: int = r.u8()
		if not r.ok or fallen > 1:
			return "%s's pillar %d is not one" % [tag, i]
		if hits > broken:
			s.fitted.append("%s: pillar %d's hits %d cut to %d" % [tag, i, hits, broken])  # M13 review: a tuned BOSS_PILLARS hits_per_state
			hits = broken
		b.hits.append(hits)
		b.fallen.append(fallen == 1)
	if not r.done():
		return "%s is not one" % tag
	if tag == "BOS2":
		s.boss2 = b
	elif tag == "BOS3":
		s.boss3 = b
	else:
		s.boss = b
	return ""


## The world in file `path` and, when it does not read, the next of SaveStore.candidates (its .bak, its .tmp): the first that reads,
## with `path` set to the file it came from; else a Saved with every file's refusal in `error`. A missing file: error "missing". A whole file
## of another build, or one that cannot be opened now, is not passed over (Saved.stands).
static func load_from(path: String) -> Saved:
	var tried: PackedStringArray = []
	for p: String in SaveStore.candidates(path):
		var bytes: PackedByteArray = SaveStore.read_bytes(p, MAX_FILE_BYTES)
		var s: Saved = read(bytes) if not bytes.is_empty() else _refused("empty, unreadable or larger than %d bytes" % MAX_FILE_BYTES)
		if s.ok():
			s.path = p
			s.skipped = "; ".join(tried)
			return s
		var held: bool = bytes.is_empty() and SaveStore.held(p)
		tried.append("%s: %s" % [p.get_file(), s.error if not held else "cannot be opened now"])
		if held or is_whole(bytes):
			s = _refused("; ".join(tried))
			s.stands = true
			return s
	return _refused("missing" if tried.is_empty() else "; ".join(tried))


# --- putting the saved sims back (after the caller set its sims up on the loaded maps) ---------------------------------------

## Arena `a` (set up on the loaded map) takes its saved state, then the map empties (the class comment's rule). A heretic in the altar's light
## (the world was saved while the altar was carried, its light off, and the file has it put back) walks out of it, like one that a raised
## altar's wider light reaches (HereticSim.lit_out, Config.HERETIC_WALKS_OUT_OF_RAISED_LIGHT); it could not take a step there.
static func apply_arena(a: Arena, rec: ArenaRecord) -> void:
	if a == null or rec == null:
		return
	a.rng.state = rec.rng_state
	a.next_id = rec.next_id
	a.spawn_timer = rec.spawn_timer
	a.elite_rest = clampi(rec.elite_rest, 0, Config.HERETIC_ELITE_REST_TICKS)  # format-29: the file's (one before version 7: the whole rest)
	a.shrine_hp = rec.shrine_hp if a.shrine_rect().has_area() else 0
	a.heretics.clear()
	for r: HereticRecord in rec.heretics:
		var h: HereticSim = HereticSim.new()
		h.id = r.id
		h.pos = BossFight.off_pillars(a.data, Dust.beside(a.data, r.pos))  # R89; an awake boss's pillars are whole again
		h.home = BossFight.off_pillars(a.data, r.home)
		h.facing = r.facing
		h.state = r.state
		h.state_ticks = r.state_ticks
		h.hp = r.hp
		h.cooldown = r.cooldown
		h.stuck = r.stuck
		h.poison_damage = r.poison_damage
		h.poison_ticks = r.poison_ticks
		h.poison_timer = r.poison_timer
		h.lit_out = r.lit_out
		h.clock = r.clock
		if a.kinds_on:
			h.kind = r.kind  # 2-3
			h.elite = r.elite
			h.trick = a.has_trick(h)
			h.hp = mini(h.hp, h.max_hp())  # 2-4a: never past its kind's (the reader fits a file's; a session's wire refuses more)
			h.spent = r.spent  # format-29: its marks (a bare arena's knives have none)
			h.sinks = clampi(r.sinks, 0, SINKS_MAX)
			h.bearer = r.bearer
			h.torch = r.torch
		else:
			h.hp = mini(h.hp, Config.HERETIC_HP)  # 2-3: kinds off (a bare arena): a knife, not an elite
		a.heretics.append(h)
	a.occupied = true
	a.idle_tick()  # on_emptied: nobody is there (targets, an attack under way, the air, the spawn timer)
	if Config.HERETIC_WALKS_OUT_OF_RAISED_LIGHT and not Config.HERETIC_ENTERS_LIGHT:
		for h: HereticSim in a.heretics:
			if h.alive() and not Combat.box_outside_light(a.data, a.safe, h.pos):
				h.pos = _beside_altar(a.data, h.pos)
				h.lit_out = true


## `feet`, or when the altar put back stands on them the nearest free tile around it (from inside its tiles there is no way out).
static func _beside_altar(data: WorldData, feet: Vector2) -> Vector2:
	var tiles: Rect2i = data.altar_rect
	if not Rect2(tiles.position * Config.TILE, tiles.size * Config.TILE).intersects(Movement.feet_box(feet)):
		return feet
	var best: Vector2 = feet
	var around: Rect2i = tiles.grow(1)
	for y: int in range(around.position.y, around.end.y):
		for x: int in range(around.position.x, around.end.x):
			var at: Vector2 = Arena.spawn_feet(Vector2i(x, y))
			if Movement.can_stand(data, at) and (best == feet or at.distance_squared_to(feet) < best.distance_squared_to(feet)):
				best = at
	return best


## The herd (set up on the loaded surface: its first fill is replaced) takes its saved state. A snare's hold and a poison's thrower were
## players of the process that saved it: released and nobody's.
static func apply_herd(h: Creatures, rec: HerdRecord) -> void:
	if h == null or rec == null:
		return
	h.rng.state = rec.rng_state
	h.clock = rec.clock
	h.next_id = rec.next_id
	h.list.clear()
	for r: CreatureRecord in rec.creatures:
		var c: CreatureSim = CreatureSim.new()
		c.id = r.id
		c.kind = r.kind
		c.pos = _beside_altar(h.data, Dust.beside(h.data, r.pos))  # R89; the altar carried when it was written is put back, perhaps on it
		c.home = r.home
		c.facing = r.facing
		c.state = r.state
		c.state_ticks = r.state_ticks
		c.hp = r.hp
		c.target = r.target
		c.flee_from = r.flee_from
		c.idle_ticks = r.idle_ticks
		c.walking = r.walking
		c.stun_ticks = r.stun_ticks
		c.slow_pct = r.slow_pct
		c.slow_ticks = r.slow_ticks
		c.poison_damage = r.poison_damage
		c.poison_ticks = r.poison_ticks
		c.poison_timer = r.poison_timer
		c.clock = r.clock
		c.flash_ticks = r.flash_ticks
		c.bound = r.bound
		c.refused_ticks = r.refused_ticks
		h.list.append(c)
	h.waiting.clear()
	for row: Array in rec.waiting:
		var w: Creatures.Respawn = Creatures.Respawn.new()
		w.kind = row[0]
		w.due = row[1]
		h.waiting.append(w)
	h.edits.clear()
	h.kills.clear()
	h.refusals.clear()


## The boss fight (set up from the seed and the world's progress: asleep, or dead with its pillars as rubble) takes its random stream and
## ids; a boss that slept when saved keeps its clock and its pillars' hits (an awake one: the reset, which BossFight.setup already is).
## M13 review: a dead one keeps its pillars as the fight left them (BossFight.setup lays every pillar of a dead boss down as rubble: right for
## a world whose boss died by a flag, not for one killed in play with pillars still standing, which block where they stand): standing,
## cracked or rubble as saved (a broken one is rubble: the quiet arena lays a falling pillar down at once).
static func apply_boss(f: BossFight, rec: BossRecord) -> void:
	if f == null or rec == null or f.sim == null:
		return
	f.rng.state = rec.rng_state
	f.next_id = rec.next_id
	if rec.state != BOSS_DEAD and f.defeated():
		f.call_back()  # killed, yet not lying dead: it was called back and not killed since
	if rec.state == BOSS_AWAKE:
		return
	f.sim.clock = rec.clock
	if rec.state == BOSS_DEAD and f.sim.state == BossSim.State.DEAD:
		f.sim.state_ticks = rec.state_ticks
		f.keep_dead_pillars(rec.hits, rec.fallen)
	if rec.state == BOSS_ASLEEP and f.sim.state == BossSim.State.SLEEP:
		for i: int in mini(rec.hits.size(), f.pillars.size()):
			if rec.hits[i] != f.pillars[i].hits or rec.fallen[i] != f.pillars[i].fallen:
				f.set_pillar_hits(i, rec.hits[i])


## The farm (set up on the loaded map: every field's timer at its stage's start) takes the saved timers of the fields it has.
static func apply_farm(f: Farm, rec: FarmRecord) -> void:
	if f == null or rec == null:
		return
	for i: int in f.plots:
		if rec.plots.has(i):
			f.plots[i].progress = rec.plots[i].x
			f.plots[i].water_left = rec.plots[i].y


## The forest (set up on the loaded map: no axe hits, every stump's whole time) takes the saved hits of the trees still standing and the
## saved time of the stumps it has.
static func apply_forest(f: Forest, rec: ForestRecord) -> void:
	if f == null or rec == null:
		return
	f.hits.clear()
	for c: Vector2i in rec.hits:
		if Forest.is_tree(f.data, c):
			f.hits[c] = rec.hits[c]
	for c: Vector2i in rec.regrow:
		if f.regrow.has(c):
			f.regrow[c] = rec.regrow[c]


## 2-3: the spread (set up on the loaded surface: fresh sources) takes the saved clock and, per source found again (its kind and tile), its
## zone, random state and hit points (a standing shrine 1..Config.ASH_SHRINE_HP, a broken one 0). A source the file does not have stays
## fresh.
static func apply_spread(spread: CorruptionSpread, rec: SpreadRecord) -> void:
	if spread == null or rec == null:
		return
	spread.clock = rec.clock
	for r: SpreadSourceRecord in rec.sources:
		for s: CorruptionSpread.Source in spread.sources:
			if s.kind != r.kind or s.rect.position != r.cell:
				continue
			s.rng.state = r.rng_state
			s.zone = r.zone if r.zone > 0 else s.zone
			if s.kind == CorruptionSpread.Kind.SHRINE:
				s.hp = clampi(r.hp, 1, Config.ASH_SHRINE_HP) if spread.tile_standing(s) else 0
			break


## 2-3: what the file keeps of the spread `spread` (null: none).
static func spread_record(spread: CorruptionSpread) -> SpreadRecord:
	if spread == null:
		return null
	var rec: SpreadRecord = SpreadRecord.new()
	rec.clock = mini(spread.clock, Config.SPREAD_INTERVAL_TICKS - 1)
	for s: CorruptionSpread.Source in spread.sources:
		var r: SpreadSourceRecord = SpreadSourceRecord.new()
		r.kind = s.kind
		r.zone = clampi(s.zone, 1, 255)
		r.cell = s.rect.position
		r.hp = clampi(s.hp, 0, Config.ASH_SHRINE_HP)
		r.rng_state = s.rng.state
		rec.sources.append(r)
	return rec
