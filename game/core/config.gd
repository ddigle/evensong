class_name Config
extends RefCounted
## Game-wide constants.
##
## Three kinds, kept apart so the human can review them (game/README.md "임시값"):
##   ●  decided in docs/ (binding)
##   PROVISIONAL  a docs proposal (○) or open question (?) that M1 needs a value for. Each one names
##                the doc that leaves it open. Change it only after the human decides.
##   IMPL  an implementation choice made by an agent (not a design decision).

# --- ● decided ------------------------------------------------------------------------------

## ● 16px tiles (gameplay-design §3.1, R18).
const TILE: int = 16
## ● internal resolution 480x270, viewport stretch, integer scale, aspect expand (game-concept §7·§13, R31).
const VIEW_SIZE: Vector2i = Vector2i(480, 270)
## ● default window = 4x at 1080p (game-concept §7, R31).
const WINDOW_SIZE: Vector2i = Vector2i(1920, 1080)
## ● up to 9 players (game-concept §7, R11). Enforced by the host (stage G3).
const MAX_PLAYERS: int = 9
## ● slice classes (game-concept §12, R23).
const CLASSES: PackedStringArray = ["paladin", "miner", "archer", "cleric", "herbalist"]
## ● character frames 32x32, feet on frame row y=31 (concept-art-brief §5.6, R20·R26).
const CHAR_FRAME: Vector2i = Vector2i(32, 32)
## ● the class whose kill leaves the hide whole, every other class's damages it (gameplay-design §3.0 R11 archer row, §3.4 "생물을
## 아처가 잡으면 가죽이 온전, 다른 클래스는 손상").
const HUNTER_CLASS: String = "archer"

# --- PROVISIONAL (○ / ?) --------------------------------------------------------------------

## PROVISIONAL (○ surface size not decided, gameplay-design §3.1 R12 "경계 있는 하나의 연속 맵").
## Surface start area in tiles.
const MAP_SIZE: Vector2i = Vector2i(128, 96)
## PROVISIONAL (? altar safe radius not decided, game-concept §7·§9.3; spike used 7 tiles = 112 px).
const SAFE_RADIUS_TILES: int = 7
## PROVISIONAL (○ R29 altar footprint 3x3 tiles, concept-art-brief §5.7).
const ALTAR_FOOTPRINT: Vector2i = Vector2i(3, 3)
## PROVISIONAL (○ fields inside the altar light, game-concept §9.7 / gameplay-design §3.8).
## Tilled soil patches the generator places inside the safe radius: count and size range (tiles).
const SOIL_PATCH_COUNT: int = 3
const SOIL_PATCH_MIN: Vector2i = Vector2i(2, 2)
const SOIL_PATCH_MAX: Vector2i = Vector2i(4, 3)
## PROVISIONAL (○ 2~3 fixed corruption zones, game-concept §12: an unmarked bullet in a section
## headed "제안"; the count inside that range, their size and distance are not decided either).
const ASH_ZONE_COUNT: int = 3
const ASH_ZONE_RADIUS_MIN: int = 5
const ASH_ZONE_RADIUS_MAX: int = 8
## PROVISIONAL (not in docs): grass tiles kept between the safe radius and any ash cell.
const ASH_CLEARANCE_TILES: int = 4
## PROVISIONAL (not in docs; M1 spec asks for ~64-80 px/s): walk speed in px/s, the same in all
## 8 directions (diagonals are normalised). 72 px/s = 4.5 tiles/s.
const WALK_SPEED: float = 72.0
## PROVISIONAL (which keys: ● R139; docs/design/combat.md "걷기"): with Shift held, or the stick pushed half way, he walks and does not run. No potion makes that quicker:
## over about 40 his picture runs (TallGait.RUN_PX).
const STROLL_SPEED: float = 36.0
## PROVISIONAL (? surface light: day/night vs eternal dusk, gameplay-design §3.1, game-concept §7).
## M1 shows one constant evening (no cycle), switchable off with F4. Warm grey so shadows stay
## brown, never blue (game-concept §10). Spike light module value.
const EVENING_COLOR: Color = Color(0.40, 0.34, 0.31)
## PROVISIONAL (spike light module values): altar light colour and energy, added on top of the
## evening (inside ~ evening + energy * colour = about the painted colours).
const ALTAR_LIGHT_COLOR: Color = Color(1.0, 0.97, 0.91)
const ALTAR_LIGHT_ENERGY: float = 0.65
## PROVISIONAL (? safe radius edge not decided; spike suggested a dithered edge for the ground
## and a hard-edged copy for characters): width of the ground light's dithered band in px,
## inside the radius (no lit pixel ever lies outside the safe zone).
const SAFE_EDGE_BAND_PX: int = 16
## PROVISIONAL (not in docs; M1 spec "20-30 Hz"): host player-state batches per second. The host
## sends one every NET_TICK_RATE / NET_STATE_HZ physics ticks while anyone's state changes, then one
## reliable keyframe, then nothing until someone moves again.
const NET_STATE_HZ: int = 20
## PROVISIONAL (not in docs; M1 spec "~100 ms"): how far behind the newest host state a client
## draws the other players (interpolation buffer). 2 batch intervals at 20 Hz.
const NET_INTERP_DELAY_MS: int = 100
## ● (game-concept §2 역할 / §7 / §12 R54, gameplay-design §5: "한 세션에 같은 클래스는 한 명", only at the same time): the host
## refuses a join whose class a connected player (the host included) already has (refusal "class_taken", with the classes taken);
## a player who leaves frees its class. M1-M12 allowed duplicates (this was false). Tests that need more players than classes (the
## 9-player structure) start their host with --test-duplicate-classes (Roster.allow_duplicates); offline nothing changes.
const NET_UNIQUE_CLASSES: bool = true
## PROVISIONAL (not in docs; the nearest rule is "부활 지점: 제단", gameplay-design §2.6·§5 ○): a
## player appears on a free SPAWN_SLOTS place around the altar (alone, as host or joining) facing
## this way.
const SPAWN_FACING: RigData.Dir = RigData.Dir.SOUTH

# --- PROVISIONAL, M2a (items, hotbar, aim, body actions) ------------------------------------

## PROVISIONAL (not in docs; gameplay-design §1 ○ only says weapons and tools are switched on the
## hotbar with Q / E): hotbar slots per player.
const HOTBAR_SLOTS: int = 8
## PROVISIONAL (not in docs): inventory slots per player; the hotbar is the first HOTBAR_SLOTS of them.
const INVENTORY_SLOTS: int = 24
## PROVISIONAL (not in docs): stack size per item kind (items/item_db.gd).
const STACK_TOOL: int = 1
const STACK_MATERIAL: int = 99
const STACK_GATHERABLE: int = 99
## PROVISIONAL (not in docs; ● gameplay-design §2.1 R12 only decides the aim type, "에임형 (마우스
## 방향 스킬샷)"): the player faces the mouse while aiming = the use button held, an action
## playing, or the mouse moved within the last AIM_HOLD_SEC seconds. Otherwise the facing follows
## the movement as in M1 (Movement.facing_for).
const AIM_HOLD_SEC: float = 1.0
## PROVISIONAL (not in docs): length of one body action frame in simulation ticks (6 = 0.1 s). An
## action lasts its frame count times this (pickaxe 0.6 s, sword 0.8 s, throw 0.7 s).
const ACTION_FRAME_TICKS: int = 6
## PROVISIONAL (not in docs): a body action locks movement (and the facing) until it ends.
const ACTION_LOCKS_MOVEMENT: bool = true
## PROVISIONAL (○ gameplay-design §3.2 "홀드하면 연속", said for mining): holding the use button
## starts the action again as soon as it ends.
const ACTION_REPEAT_WHILE_HELD: bool = true

# --- PROVISIONAL, M2b (gatherables, drops, pickup) ------------------------------------------

## PROVISIONAL (○ brief §5.7 slice range "야생 약초·균류 채집물" and game-concept §12 name the wild
## herbs and fungi, not how many or where; the stones are not in the docs: the agent took them from
## the 04-env/prompts.md batch label "칸 0~19 채집물"): gatherables SurfaceGen scatters over clean
## grass outside the altar light, per item id, in this order. The three wild herbs (the herbs of the
## ● R28 crops: healing, buff, poison; wild ones are the agent's reading of "야생 약초"), the four
## clean mushrooms and the four clean stones. The herb clump is an item but is not scattered.
const GATHER_ON_GRASS: Dictionary[StringName, int] = {
	&"wild_healing": 8, &"wild_buff": 8, &"wild_poison": 8,
	&"mushroom_a": 4, &"mushroom_b": 4, &"mushroom_c": 4, &"mushroom_d": 4,
	&"stone_a": 6, &"stone_b": 5, &"stone_c": 5, &"stone_mossy": 4,
}
## PROVISIONAL (04-env/prompts.md marks these three "오염 쪽"; counts not in docs): gatherables on ash.
const GATHER_ON_ASH: Dictionary[StringName, int] = {&"mushroom_ash": 6, &"stone_veined": 4, &"stone_mould": 4}
## PROVISIONAL (not in docs; the stage-4 mockups put the gatherables outside the light, the fields
## inside): gatherables lie at least this many tiles beyond the safe radius (cell centres).
const GATHER_CLEARANCE_TILES: int = 1
## PROVISIONAL (docs/design/life.md "채집과 농사"): a field picked bare is full again after about this many mornings (WildGrowth: 1 of WILD_DAYS each);
## what grows keeps this far off whoever is there (tiles: past the picture's edge); its own random stream.
const WILD_DAYS: int = 4
const WILD_AWAY_TILES: int = 20
const WILD_SALT: int = 0x3117D
## PROVISIONAL (not in docs): gatherables lie at least this many tiles inside the map edge
## (SurfaceGen.gatherable_spot_ok).
const GATHER_EDGE_TILES: int = 2
## PROVISIONAL (○ gameplay-design §3.2 "마우스 방향의 인접 타일", said for mining; §3.4 ○ "F로 식물·드롭
## 줍기"): F, a use and the debug drop act on the target tile, which must be within this many tiles
## (Chebyshev) of the feet tile and not the feet tile itself. The host refuses anything further.
const REACH_TILES: int = 1

# --- PROVISIONAL, M3a (maps, the first dungeon, mining, torches) ----------------------------

## PROVISIONAL (○ game-concept §12 "지상 시작 구역 + 첫 던전 1개" and gameplay-design §3.1 ○ "던전 =
## 별도 맵": that it is a separate map is a proposal, its size is not in the docs): the first dungeon's
## size in tiles. About 2 x 3 screens.
const DUNGEON_SIZE: Vector2i = Vector2i(64, 48)
## PROVISIONAL (not in docs): rooms the generator tries to place (the arrival room and the shrine room
## included), their size range in tiles (walls not counted; the top row of a room is the face of its
## north wall), the rock kept between two rooms and to the map edge, and the width of corridors.
const DUNGEON_ROOM_COUNT: int = 7
const DUNGEON_ROOM_MIN: Vector2i = Vector2i(7, 6)
const DUNGEON_ROOM_MAX: Vector2i = Vector2i(12, 9)
const DUNGEON_ROOM_GAP: int = 3
const DUNGEON_CORRIDOR_WIDTH: int = 3
## PROVISIONAL (not in docs): unbreakable bedrock ring around the dungeon, in tiles.
const DUNGEON_BORDER_TILES: int = 2
## PROVISIONAL (○ brief §5.7 slice range "광맥 1~2종"; which kinds, how many and how big are not in the
## docs; the 04-env candidates are copper and iron): ore veins per kind and their size range in tiles.
const DUNGEON_VEINS: Dictionary[StringName, int] = {&"copper": 9, &"iron": 5}
const DUNGEON_VEIN_SIZE_MIN: int = 2
const DUNGEON_VEIN_SIZE_MAX: int = 5
## PROVISIONAL (not in docs; the 04-env dungeon mockup hangs wall torches on a room's north wall):
## decorative wall torches the generator hangs on room north walls, one every this many tiles, two
## beside the exit stairs in the arrival room, as decoration with a small light. A spot that is not
## plain rock with a face below moves to the nearest good one on that wall; every room whose north
## wall has a good spot gets at least one, and the arrival room always one (the exit is placed so
## that it leaves a spot, and the arrival room's torches come before the ore veins;
## DungeonGen._place_wall_torches, M3-fix). A wall torch falls with its wall when the wall is mined
## (Mining.strike).
const DUNGEON_WALL_TORCH_SPACING: int = 6
## PROVISIONAL (○ game-concept §12: the first dungeon is the first corruption source; the heretic
## shrine's size is not in the docs, the 04-env candidate heretic_shrine_v02 is 48 px wide): the
## shrine's footprint in tiles, kept in the room farthest from the arrival. Its fire is off and it
## cannot be destroyed in M3a (destroying it is M4).
const SHRINE_FOOTPRINT: Vector2i = Vector2i(3, 2)
## PROVISIONAL (not in docs; ○ gameplay-design §3.1 "지상의 입구로 진입"): the surface dungeon entrance's
## footprint and where SurfaceGen tries to put it: this many tiles from the altar footprint's top-left
## cell (east of the altar, outside its light); if that spot is not clear the generator searches
## outward for the nearest clear one.
const ENTRANCE_FOOTPRINT: Vector2i = Vector2i(2, 1)
const ENTRANCE_OFFSET_TILES: Vector2i = Vector2i(10, 1)
## PROVISIONAL (not in docs): the exit stairs in the dungeon (2 tiles of the arrival room's north wall
## face, below unbreakable rock). The arrival point is just south of them.
const EXIT_FOOTPRINT: Vector2i = Vector2i(2, 1)
## PROVISIONAL (not in docs; part of the arrival point above): a player arriving on a map stands in the
## middle of the tiles just south of the entrance / exit stairs, its feet this many px above that tile
## row's bottom edge (DungeonGen.arrival_below; named in M3-fix, the value M3a used).
const ARRIVAL_FEET_INSET_PX: int = 4
## PROVISIONAL (● gameplay-design §3.0 R11 miner row: everyone mines "느리고 1×1, 경도 상한", the miner
## "3×3 고속, 상위 경도"; gameplay-design §3.1 (no ●/○ mark) "벽 타일에 경도 등급. 곡괭이 등급이 경도
## 이상이어야 파괴 … 상위 광석은 상위 곡괭이"; the numbers are not in the docs): hardness grade of each wall
## kind / ore, the highest grade a common player and the miner can break, hits a tile takes before it
## breaks, and hits one pickaxe swing deals (the miner's swing counts double: "고속"). §3.1's pickaxe
## tiers are NOT modelled: there is one pickaxe (no grade) and the class cap below stands in for the
## pickaxe grade (README "임시값", for the human to confirm).
const HARDNESS_ROCK: int = 1
const HARDNESS_COPPER: int = 1
const HARDNESS_IRON: int = 2
const HARDNESS_CAP_COMMON: int = 1
const HARDNESS_CAP_MINER: int = 2
const WALL_HITS_ROCK: int = 6
const WALL_HITS_COPPER: int = 8
const WALL_HITS_IRON: int = 10
const MINING_POWER_COMMON: int = 1
const MINING_POWER_MINER: int = 2
## PROVISIONAL (not in docs): the swing lands on this frame of the pickaxe action (0-based; the 4th of
## 6 frames is where the pick hits the ground in 03-pixel base_body_v03_pickaxe).
const MINING_IMPACT_FRAME: int = 3
## PROVISIONAL (● the miner mines 3×3, R11; whether the 3×3 is centred on the hit tile or reaches away
## from the player is not in the docs): true = the 3×3 starts at the hit tile and extends away from the
## player (centred across the swing), false = centred on the hit tile.
const MINER_AREA_AWAY: bool = true
## PROVISIONAL (not in docs; ○ gameplay-design §3.2 "채굴 시 드롭은 인벤토리로 자동"): what breaking a
## rock tile gives (the stone gatherable; an ore tile gives its ore item instead); what does not fit
## the inventory lies on the broken tile as a drop.
const MINED_ROCK_ITEM: StringName = &"stone_a"
## PROVISIONAL (not in docs; the 04-env dungeon mockups are not darkened): the dungeon's darkness
## (CanvasModulate). It has no altar and so no altar light.
const DUNGEON_DARK_COLOR: Color = Color(0.13, 0.11, 0.10)
## PROVISIONAL (gameplay-design §3.0 ● R11 lists the torch in the basic kit, "기본 키트 (횃불, 발판)";
## how far it lights and whether it counts as safety are not in the docs: it is light only, the safe
## zone stays the altar's): a placed torch's light radius (px), colour and energy, and a decorative
## wall torch's radius and energy.
const TORCH_LIGHT_RADIUS_PX: int = 80
const TORCH_LIGHT_COLOR: Color = Color(1.0, 0.86, 0.62)
const TORCH_LIGHT_ENERGY: float = 0.95
## PROVISIONAL (R83, the human picked the 12-11 report's dungeon1-1 "반경 24~32px"): every player's faint body light in the dungeons (actors
## only: TorchLight.body_light), BODY_LIGHT_UP_PX over the feet; small lights (ground and actors: TorchLight.small) on a burning patch of
## ground (FIRE_FLOOR_LIGHT), a firebomb's flask in flight (FLASK_LIGHT) and the holy light's bolt (HOLY_BOLT_LIGHT).
const BODY_LIGHT_RADIUS_PX: int = 30
const BODY_LIGHT_ENERGY: float = 0.55
const BODY_LIGHT_UP_PX: float = 10.0
## PROVISIONAL (○ docs/design/gear.md "횃불 던지기"): the same light with a torch in his hand, on the ground too (seen by himself; it is no lamp for any
## rule): as wide as a fire armour's (ELEMENT_FIRE_LIGHT_RADIUS_PX; the two do not add up) and a little stronger, half way in the picture of the first
## dungeon from his own to one on the ground beside him. So many ticks to come up or go down.
const HELD_TORCH_LIGHT_RADIUS_PX: int = 56
const HELD_TORCH_LIGHT_ENERGY: float = 0.7
const HELD_TORCH_LIGHT_TICKS: int = 12
const FIRE_FLOOR_LIGHT_RADIUS_PX: int = 26
const FIRE_FLOOR_LIGHT_ENERGY: float = 0.6
const FLASK_LIGHT_RADIUS_PX: int = 16
const FLASK_LIGHT_ENERGY: float = 0.6
const HOLY_BOLT_LIGHT_RADIUS_PX: int = 20
const HOLY_BOLT_LIGHT_ENERGY: float = 0.6
const WALL_TORCH_LIGHT_RADIUS_PX: int = 48
const WALL_TORCH_LIGHT_ENERGY: float = 0.8

# --- PROVISIONAL, M4a (health, stamina, dash, basic attacks, death, the heretic, spawning) -----
# Offline first (M4a); M4b brings all of it to sessions, the host deciding. README "임시값" M4a.

## PROVISIONAL (○ gameplay-design §2.4 "HP + 방어력 … 스태미나(대시·방패)"; no numbers in the docs): a
## player's hit points and stamina. No armour or defence stat (equipment is M7): damage is taken whole
## (PLAYER_DEFENCE = 0).
const PLAYER_HP_MAX: int = 100
const PLAYER_DEFENCE: int = 0
const STAMINA_MAX: int = 100
## PROVISIONAL (not in docs): stamina comes back one point every STAMINA_REGEN_TICKS ticks (30 / s),
## starting STAMINA_REGEN_DELAY_TICKS after it was spent.
const STAMINA_REGEN_TICKS: int = 2
const STAMINA_REGEN_DELAY_TICKS: int = 30
## PROVISIONAL (R81, 사람이 정함 "제단 빛 안에서 천천히, 싸우는 중에는 멈춤"; the numbers are not in the docs): a player up with
## its feet in the altar's light (SafeZone) gets ALTAR_REGEN_HP every ALTAR_REGEN_TICKS (1 HP/s: 0 -> 100 in under two minutes,
## slower than a potion's 30), starting ALTAR_REGEN_DELAY_TICKS after it last lost HP (Arena._altar_regen, the host's rule).
const ALTAR_REGEN_HP: int = 1
const ALTAR_REGEN_TICKS: int = 60
const ALTAR_REGEN_DELAY_TICKS: int = 5 * 60
## PROVISIONAL (docs/design/life.md "주민, 낮밤, 건설"): in a shelter (Shelter) one HP comes back every SHELTER_REGEN_TICKS, after the same wait: half the
## altar's pace. Its floor is SHELTER_MAX_TILES at the most and lies SHELTER_KEEP_TILES off a dungeon's stairs and a boss's room, on the surface
## SHELTER_KEEP_SURFACE_TILES off a dungeon's way in (a wall and its face stand between); where a player rests is looked up every SHELTER_LOOK_TICKS.
const SHELTER_REGEN_TICKS: int = 120
const SHELTER_MAX_TILES: int = 25
const SHELTER_KEEP_TILES: int = 8
const SHELTER_KEEP_SURFACE_TILES: int = 3
const SHELTER_LOOK_TICKS: int = 30
## PROVISIONAL (○ gameplay-design §2.5 "모두 대시 1회 (스태미나)"; cost, cooldown, distance, speed and
## invulnerability are not in the docs): Space dashes once: costs DASH_STAMINA, lasts DASH_TICKS at
## DASH_SPEED px/s (= 40 px) in the held direction (the facing without one, or out of a slam: WayOut) with the same wall /
## fixture / altar collision as walking (Movement.step), cannot start again for DASH_COOLDOWN_TICKS,
## and while it lasts the player takes no damage when DASH_INVULNERABLE. It does not start during a
## stagger or while down. 2-1b: during a body action see DASH_CANCEL_FROM_TICK.
const DASH_STAMINA: int = 35
const DASH_TICKS: int = 10
const DASH_SPEED: float = 240.0
const DASH_COOLDOWN_TICKS: int = 30
const DASH_INVULNERABLE: bool = true
## PROVISIONAL (docs/design/combat.md "늦게 누른 방향"): Space and a way pressed together do not go down in one tick. A way that comes within so many ticks after Space
## turns what is left of the dash (PlayerSim.turns_dash). With a fourth tick he who stood is hit more often than without it. No real hand was measured.
const DASH_TURN_TICKS: int = 3
## PROVISIONAL (docs/design/combat.md "아슬아슬하게 비키기"): a blow that would have landed on somebody in the DASH_TICKS of a dash (Arena.near_miss,
## once a dash; not burning ground or a pool) gives back this much stamina, less than the dash cost; who struck at arm's length reels this long
## (a leader and one that charges or shoots do not).
const NEAR_MISS_STAMINA: int = 20
const NEAR_MISS_STUN_TICKS: int = 40
## PROVISIONAL (2-1b dash cancel, gameplay-design §1 / game-concept §14; the window is not in the docs): Space cuts a playing body
## action (a swing, a drink, a throw, a skill's) from this tick of it on and dashes; whatever it had not landed yet is lost (its impact
## frame never comes, so nothing is spent and no cooldown starts, as when a hit cuts it off: combat/skills.gd).
## 0 = at any time; -1 = never (the M4 rule: no dash during an action).
const DASH_CANCEL_FROM_TICK: int = 0
## PROVISIONAL (2-1b input buffer, game-concept §14; not in the docs): a click, Space or a skill key pressed while it cannot start yet
## (an action playing, the dash's cooldown) is kept this many ticks and starts on the first tick it can. 0 = off. A skill's key and a click with a
## drink in hand that only wait for the action playing are kept till it is over (Player._skill_waits), and a click with a weapon taken up in the middle of
## what he did with another thing (Player._first_blow_waits); a dash drops them. A blow drops all that was
## pressed before it; those two and Space pressed while he reels from it (HURT_TICKS) start when he stands. A skill's key also waits for a cooldown
## that is over less than this many ticks after he could begin (Player.ready_soon).
const INPUT_BUFFER_TICKS: int = 12
## PROVISIONAL (○ docs/design/combat.md "스킬이 휘두르기의 남은 동작을 끊는다"): a skill's key or a drink begins as soon as the swing playing has landed, in the place of
## what is left of it, and the next swing waits that much longer (Player.owed): as many swings and skills in a minute as without.
const SKILL_CUTS_SWING: bool = true
## PROVISIONAL (docs/design/combat.md): Space pressed this many ticks or fewer before the end of a stagger dashes when it is over (HURT_TICKS: whenever
## it was pressed; 8: only he who presses since he was struck, not he who was too late to dodge).
const REEL_DASH_TICKS: int = HURT_TICKS
## PROVISIONAL (2-1b knockback, user 2026-12-03: enemies only, a little; ○ gameplay-design §2.4): a player's basic weapon hit (a swing,
## an arrow or bolt, not a skill) pushes a heretic or a creature still alive this many px away (walls and the light stop it, as the
## slam's push). The boss and players are never pushed. 0 = off.
const HIT_PUSH_PX: float = 4.0
## PROVISIONAL (docs/design/combat.md "기본 공격의 셋째 타"; ThirdHit): blows no farther apart than this are one run (tools/pack_bot.gd: with 90 the
## step from one foe to the next broke most of them). What the third does, by base weapon: push_px (all of it, with the blow's own), stun_ticks, slow_pct
## for slow_ticks, spread_pct of the damage on whoever stands within spread_px of the one struck, through: the arrow flies on to one more. Then its
## picture (an Arena.BurstKind, borrowed with its sound), show_px wide, show_at_px before him or (show_on) over each it struck.
const THIRD_GAP_TICKS: int = 150
## PROVISIONAL: how many the third bolt spreads to, the nearest first (with no end to it five in a heap gave the cleric two thirds more).
const THIRD_SPREAD_MOST: int = 2
const THIRD_HITS: Dictionary[StringName, Dictionary] = {
	&"sword": {"push_px": 14.0, "burst": Arena.BurstKind.SLAM, "show_px": 14.0, "show_at_px": 18.0},
	&"bow": {"through": 1.0, "burst": Arena.BurstKind.RAIN, "show_px": 10.0},
	&"holy_light": {"spread_px": 24.0, "spread_pct": 50.0, "burst": Arena.BurstKind.HOLY, "show_px": 24.0},
	&"pickaxe": {"stun_ticks": 20.0, "burst": Arena.BurstKind.DAZE, "show_px": 10.0, "show_on": 1.0},
	&"sickle": {"slow_pct": 50.0, "slow_ticks": 60.0, "burst": Arena.BurstKind.SWEEP, "show_px": 22.0},
}
## PROVISIONAL, all of it (docs/design/combat.md "시프"; Thief, alone with --test-thief). THIEF_LOOK: whose clothes he wears
## till his own are drawn. THIEF_WEAPON: his twin blades (쌍검), and THIEF_GEAR: whose rows they and their better ones go by (the anvil's, the damage,
## the wear and the mending: Gear.like), by tier; items of the trial alone (ItemDB.set_trial). One blade: its damage, its reach (the pickaxe's: a heretic stops at HERETIC_ATTACK_RANGE_PX, and with the 20
## of the design a thief who stood his ground never touched one) and arc; his swing plays THIEF_PACE times as fast as the sword's. The run: what
## a blade that meets somebody adds, the most of it, the percent of damage a point gives, how long it stays with nobody met, then a point gone
## every THIEF_RUN_FADE_TICKS. THIEF_RUN_TOLD: a run of at least this much says that it broke. His dashes have no DASH_COOLDOWN_TICKS between them (his
## stamina is good for two), and the first blade to meet somebody within THIEF_DASH_TICKS of the end of one adds THIEF_DASH_RUN.
const THIEF_LOOK: String = "archer"
const THIEF_WEAPON: StringName = &"dagger"
const THIEF_GEAR: Dictionary[StringName, StringName] = {&"dagger": &"sword", &"dagger_t1": &"sword_t1", &"dagger_t2": &"sword_t2", &"dagger_t3": &"sword_t3"}
const THIEF_DAMAGE: int = 5
const THIEF_REACH_PX: float = 22.0
const THIEF_ARC_DEG: float = 110.0
const THIEF_PACE: int = 2
const THIEF_RUN_PER_BLADE: int = 5
const THIEF_RUN_MOST: int = 100
const THIEF_RUN_PCT: float = 0.6
const THIEF_RUN_KEPT_TICKS: int = 240
const THIEF_RUN_FADE_TICKS: int = 6
const THIEF_RUN_TOLD: int = 20
const THIEF_DASH_TICKS: int = 60
const THIEF_DASH_RUN: int = 10
## PROVISIONAL (docs/design/combat.md "시프"): his skills by Skills.Slot (key 3: THIEF_CHOICES, with --test-choice too) and their numbers, SKILLS' way. Apart from
## SKILLS: those go over the wire. The damage of the first two grows with the run, blade by blade, and feeds it; the last spends it. "pace": as
## THIEF_PACE. Reckoned with knives that come one at a time (12-30, 32 runs of 20, the plain weapons, damage a second, standard error 0.13 at
## most): stepping out of every blow he does 16.2 (15.6 before his dashes) and a paladin with his skill 16.0; out of none he does 12.1, a miner with
## his 13.7.
const THIEF_KIT: Array[StringName] = [&"slip_behind", &"flurry", &"", &"finisher"]
const THIEF_SKILLS: Dictionary[StringName, Dictionary] = {
	## 파고들기: past the foe nearest the cursor, within `range_px` of him, to `past_px` beyond it; there it is cut, if it is still within `reach_px`.
	&"slip_behind": {"cooldown": 6 * 60, "anim": RigData.Anim.SWORD, "impact": 4, "pace": 2, "damage": 10, "range_px": 96.0, "past_px": 14.0, "reach_px": 44.0},
	## 연속 베기: where he stands, a cut every `cut_ticks`, whoever is before him then.
	&"flurry": {"cooldown": 6 * 60, "anim": RigData.Anim.SWORD, "impact": 1, "damage": 4, "cuts": 4, "cut_ticks": 12, "reach_px": THIEF_REACH_PX, "arc_deg": THIEF_ARC_DEG},
	## 마무리 일격: the nearest foe before him; `least` of the run at the least, all of it spent, each point `damage_per_run_pct` percent of one more;
	## `back_pct` percent of what was spent comes back when it falls.
	&"finisher": {"cooldown": 10 * 60, "anim": RigData.Anim.SWORD, "impact": 3, "damage": 10, "damage_per_run_pct": 20, "least": 50, "back_pct": 100, "reach_px": 28.0,
		"arc_deg": THIEF_ARC_DEG},
	## 그림자 잇기 (key 3): his shadow cuts the foe nearest the cursor within `range_px`, then ever the next nearest within `link_px` of the last, `most` of
	## them, each once; the first after `delay_ticks`, then one every `step_ticks`, each `deeper` more than the one before. He stands still for
	## `held_ticks` at the least and till it is through, and from its first cut on no blow lands on him.
	&"shadow_chain": {"number": 1, "cooldown": 20 * 60, "anim": RigData.Anim.SWORD, "impact": 1, "damage": 6, "deeper": 2, "most": 5, "range_px": 80.0,
		"link_px": 48.0, "delay_ticks": 6, "step_ticks": 8, "held_ticks": 36},
	## 허물벗기 (key 3): for `husk_ticks` the first blow that would land on him lands on his husk: nothing of it reaches him, and the foes within `near_px`
	## stop for `stun_ticks`. No damage of its own: with 10 of it he was past the fifth the others' choices stay in (8% over, 32 runs).
	&"shed_skin": {"number": 2, "cooldown": 25 * 60, "anim": RigData.Anim.SWORD, "impact": 6, "pace": 3, "husk_ticks": 2 * 60, "near_px": 40.0, "stun_ticks": 20},
}
## What he can choose for key 3, the first one first (CHOICE_SKILLS' way, and apart from it: a saved world and a session go by that).
const THIEF_CHOICES: Array[StringName] = [&"shadow_chain", &"shed_skin"]
## PROVISIONAL (docs/design/combat.md "벽에 박기"): a foe a skill pushes (not a basic hit) that something a shot stops at holds back before half of
## its push is thrown against it (Arena.shove): WALL_HIT_PCT percent of that blow again, rounded down, at least 1, and it reels this long. 0 percent = off.
const WALL_HIT_PCT: int = 40
const WALL_HIT_STUN_TICKS: int = 30
const WALL_HIT_SHOW_PX: float = 16.0
## PROVISIONAL (not in docs): a hit staggers a player for HURT_TICKS (no moving, no new action or dash;
## the playing action is cut off) while base_body_v03_hurt plays at HURT_FRAME_TICKS a frame, and no
## further damage lands for HURT_INVULN_TICKS. The heretic uses the same stagger rule
## (HERETIC_HURT_FRAME_TICKS).
const HURT_FRAME_TICKS: int = 3
const HURT_TICKS: int = 18
const HURT_INVULN_TICKS: int = 30
## PROVISIONAL (not in docs): friendly fire. Off: players' attacks never hurt players.
const FRIENDLY_FIRE: bool = false
## PROVISIONAL (gameplay-design §2.6 ● R12 writes the flow: "다운 상태 → 아군이 F 홀드로 소생 (성직자는 즉시,
## 다른 클래스는 5초) → 30초 넘기면 사망"; recorded here as values): at 0 HP a player goes DOWN
## (base_body_v03_death, DEATH_FRAME_TICKS a frame, then lying); another player within REVIVE_REACH_PX
## holding F revives it, a cleric at once (REVIVE_TICKS_CLERIC 0), anyone else after REVIVE_TICKS; after
## DOWN_TICKS down it dies. The down timer keeps running during a revive; letting go resets the revive.
const DEATH_FRAME_TICKS: int = 6
const DOWN_TICKS: int = 30 * 60
## R82 (night-7, 사람이 정함 "혼자면 줄인다"; the 10 s is PROVISIONAL): with nobody up on its map to raise it, a downed player waits at most
## this long (Vitals.hurry_alone: its down count jumps ahead, and runs on from there if someone comes).
const DOWN_TICKS_ALONE: int = 10 * 60
## R82 (dungeon1-9, 사람이 정함): torches in a new character's start kit (Main.give_start_torches), for the first dungeon's dark.
const START_TORCHES: int = 3
## R82 (dungeon1-7, 사람이 정함; ● R42 is the ally nearest the cursor): the cleric's heal with nobody near the cursor heals the cleric itself
## (Skills.prepare), in place of "no ally near the cursor".
const HEAL_SELF_WHEN_NONE: bool = true
const REVIVE_TICKS: int = 5 * 60
const REVIVE_TICKS_CLERIC: int = 0
## PROVISIONAL (not in docs): how near (feet to feet, px) a reviver stands, and the HP a revived player
## gets back.
const REVIVE_REACH_PX: float = 24.0
const REVIVE_HP: int = 30
## PROVISIONAL (not in docs; alone nobody can revive you): holding F this long while down gives up (dies
## at once) instead of waiting out DOWN_TICKS.
const GIVE_UP_HOLD_TICKS: int = 60
## PROVISIONAL (gameplay-design §2.6 ● "부활 지점: 제단", §5 ○; the delay and the HP are not in the docs):
## a dead player comes back after RESPAWN_TICKS at its altar spawn slot on the surface with RESPAWN_HP.
const RESPAWN_TICKS: int = 5 * 60
const RESPAWN_HP: int = PLAYER_HP_MAX
## ● gameplay-design §2.6 (R81, 사람이 정함: 스택마다 절반, 내림): what part of
## the inventory's materials and consumables (every kind but tools; tools and equipment stay) falls in
## the death bag. DEATH_DROP_HALF: half of every such stack (rounded down: a stack of one stays). DEATH_DROP_KINDS: every stack
## of DEATH_DROP_RANDOM_KINDS item kinds picked at random.
const DEATH_DROP_HALF: int = 0
const DEATH_DROP_KINDS: int = 1
const DEATH_DROP_RULE: int = DEATH_DROP_HALF
const DEATH_DROP_RANDOM_KINDS: int = 3
## PROVISIONAL (not in docs; gameplay-design §2.1 ● real-time, aimed; §1 ○ "좌클릭: 기본 공격 / 들고 있는
## 도구 사용", "광부는 곡괭이가 무기이자 도구"; the skill kit is ? §2.2): each class's basic attack is the
## weapon item of its class held in the hotbar, used with left click like any tool (anyone may use any
## weapon). Paladin sword (melee arc), archer bow (arrow), cleric holy light (bolt, the magic action),
## miner pickaxe (melee; it mines a wall instead when the target tile is a wall), herbalist sickle
## (melee; not in the docs).
const CLASS_WEAPONS: Dictionary[String, StringName] = {
	"paladin": &"sword", "archer": &"bow", "cleric": &"holy_light", "miner": &"pickaxe", "herbalist": &"sickle",
}
## PROVISIONAL (not in docs; supersedes M2a's empty start offline): the offline local player starts with
## its class weapon in this hotbar slot (0-based; the last, so the debug kit and --give keep their M2 /
## M3 slots). M4b: in a session the host gives every player its class weapon there when it joins.
const START_WEAPON_SLOT: int = 7
## PROVISIONAL (not in docs): attacks by weapon item: [kind (Combat.Kind: 0 melee, 1 arrow, 2 bolt),
## damage, reach px (melee: feet to feet; shots: travel), arc degrees (melee), hit frame (0-based frame
## of the body action that hits / lets go; the pickaxe's is MINING_IMPACT_FRAME, one impact for mining
## and fighting), shot speed px/s]. The attack rate is the action's length (Config.ACTION_FRAME_TICKS a
## frame, repeated while held).
const WEAPON_ATTACKS: Dictionary[StringName, Array] = {
	&"sword": [0, 14, 26.0, 120.0, 2, 0.0],  # playtest 12-24 (사람이 정함: a shorter wind-up): was frame 4; the swing is as long as before
	# 120, as wide as the sickle's (it was 90): at 90 the hounds of the dungeon 2 ambush slipped beside it, and the miner alone lived through 96
	# of ambush_bot's 160, now 145 (the herbalist 140). Mining looks at the marked tile only; what counts as aimed at a foe: PICK_POINT_ARC_DEG.
	&"pickaxe": [0, 10, 22.0, 120.0, 3, 0.0],
	&"sickle": [0, 10, 22.0, 120.0, 3, 0.0],  # R84 (사람이 정함: the herbalist's damage up, about +30%; was 8, boss2_bot)
	&"bow": [1, 12, 160.0, 0.0, 3, 220.0],  # ● 2027-01-01: short before the arrow leaves and long after (18 of the 48 ticks, PROVISIONAL); was frame 6
	&"holy_light": [2, 10, 128.0, 0.0, 3, 150.0],
}
## ● 2027-01-01: the movements a weapon's plain blows are made in, in turn (Strokes; a weapon not in it has the one), each by its name in the figure's sheet.
## One the sheet has not is shown by the action's own (TallActs.of), which is the cut from over the shoulder. The first again when THIRD_GAP_TICKS have gone by.
const WEAPON_STROKES: Dictionary[StringName, Array] = {
	&"sword": [&"cut", &"side", &"thrust"],
	&"sickle": [&"side", &"cut"],
}
## And a skill's, by the action it is done with (● R134: a skill has no movement of its own, it borrows one of a weapon's; what is not here is shown by the
## action's own). PROVISIONAL: with a sickle there is but the sweep, 240 degrees round him.
const CAST_STROKES: Dictionary[int, StringName] = {RigData.Anim.SICKLE: &"side"}
## PROVISIONAL (not in docs; ● game-concept §12 slice "이단 적 1종(근접)" in the 03-pixel hand-off): one
## heretic's hit points and the damage of its knife.
const HERETIC_HP: int = 40
const HERETIC_DAMAGE: int = 12
## PROVISIONAL (not in docs): chase speed (px/s, slower than walking so a player can get away).
const HERETIC_SPEED: float = 46.0
## PROVISIONAL (○ gameplay-design §2.3 aggro "위협" until M9; here the nearest player only): a heretic
## targets the nearest player on its map that is up, within HERETIC_SIGHT_PX with no wall between, and
## gives up beyond HERETIC_LEASH_PX from where it spawned (walks back home). M9a: with threat on (Arena.threat_on: offline; M9c:
## every session arena too) the valid target with the highest threat comes first (the M9a threat rows below), the nearest when no
## valid target has any.
const HERETIC_SIGHT_PX: float = 112.0
const HERETIC_LEASH_PX: float = 256.0
## ● R84 (사람이 정함: a heretic hit from out of sight turns on the shooter). PROVISIONAL numbers: for HERETIC_ALERT_TICKS after a player's hit
## (each hit starts it again) it sees that player out to HERETIC_ALERT_SIGHT_PX (a bow's reach and more; walls still hide, the light still
## keeps out, the leash still holds).
const HERETIC_ALERT_TICKS: int = 6 * 60
## R85 (사람이 정함: 이단 목표 고르기 간격, perf-1211's skip list): a heretic looks over the players for its target every this many ticks
## (Arena._target_now; a hit or a taunt at once). PROVISIONAL: 0.1 s, under a blow's warning (a telegraph is longer), so a chase still reads.
const HERETIC_RETARGET_TICKS: int = 6
## R85 (사람이 정함: 빈 맵의 동물 무리 덜 돌림): with no player on the surface its creatures step once in this many ticks (Creatures.step).
## PROVISIONAL: a quarter (perf-1211: the herd was about 0.3 ms of a dungeon tick).
const HERD_EMPTY_STRIDE: int = 4
const HERETIC_ALERT_SIGHT_PX: float = 320.0
## ● R84 (사람이 정함: names over the heads only when near, about 5 tiles): how near another player must stand for its name to show.
const HEAD_NAME_RANGE_PX: float = 5.0 * TILE
## PROVISIONAL (not in docs): starts its attack when the target is this near (feet to feet), the knife
## lands on everyone up within HERETIC_HIT_REACH_PX in a HERETIC_HIT_ARC_DEG arc, and it waits
## HERETIC_ATTACK_COOLDOWN_TICKS after an attack.
const HERETIC_ATTACK_RANGE_PX: float = 22.0
## PROVISIONAL (12-30): a charger whose blow rests (flagellant; hound, where its side is in the wall) stops as near as the knife does and steps back when nearer
## than this, instead of standing on the player's very place, where neither could be seen.
const HERETIC_REST_NEAR_PX: float = 18.0
const HERETIC_HIT_REACH_PX: float = 28.0
const HERETIC_HIT_ARC_DEG: float = 120.0
const HERETIC_ATTACK_COOLDOWN_TICKS: int = 45
## PROVISIONAL (? hit column, 03-pixel/prompts.md 13차 "M4에 넘길 것": candidates south 3-4, east 4-5,
## north 5-6): the attack sheet column (1 = the first played column) the knife lands on, south / east /
## north (west = east). The first of each pair.
const HERETIC_HIT_COLUMN: PackedInt32Array = [3, 4, 5]
## PROVISIONAL (not in docs; 13차 asks for the attack / hurt / death frame times): the telegraph (the
## knife raised, the columns before the hit column, the last of them held) lasts HERETIC_TELEGRAPH_TICKS
## in every direction; the rest of the attack plays at HERETIC_ATTACK_FRAME_TICKS a frame; hurt and death
## at their own frame times; a dead heretic lies HERETIC_CORPSE_TICKS more, then is gone.
const HERETIC_TELEGRAPH_TICKS: int = 30
const HERETIC_ATTACK_FRAME_TICKS: int = 6
const HERETIC_HURT_FRAME_TICKS: int = 3
const HERETIC_DEATH_FRAME_TICKS: int = 6
const HERETIC_CORPSE_TICKS: int = 120
## PROVISIONAL (not in docs): a hit staggers a heretic (hurt frames, its chase stops) but does not cut off
## an attack it has started (false), so a fast weapon cannot keep it from ever striking; true = it does.
const HERETIC_HURT_INTERRUPTS_ATTACK: bool = false
## PROVISIONAL (game-concept §9.3: the altar's safe radius = light, spawn suppression, corruption
## resistance; whether an enemy walks into the light is not written): false = a heretic never steps into
## the altar light, never targets or hurts a player inside it.
const HERETIC_ENTERS_LIGHT: bool = false
## PROVISIONAL (not in docs): what a heretic does when its target steps into the light: stands at the
## edge facing it this many seconds, then walks home (0 = turns back at once). M4-fix: the seconds count
## from when it started watching, hits included (a hit staggers it but does not start the wait over), so
## shooting it from inside the light cannot keep it at the edge (README "M4a 빛 가장자리").
const HERETIC_LIGHT_EDGE_WAIT_SEC: float = 4.0
## PROVISIONAL (not in docs; the M3a row keeps torches light only): true would make a torch's light count
## as the altar's for heretics (no entering, no targeting, no spawning). Off.
const TORCH_LIGHT_IS_SAFE: bool = false
## PROVISIONAL (game-concept §9.3 spawn suppression ●/○ as written there; numbers not in docs): heretics
## alive at once per map (surface, dungeon), ticks between spawn tries on a map with a player on it (the
## first one interval after the map is entered), the least distance (px) from every player, how far
## around the corruption zones the surface spawns reach (tiles), and how far (walking tiles from the
## arrival point) the dungeon spawns stay from the arrival room. The caps and the interval are a lone player's (HERETIC_PER_PLAYER_PCT).
const HERETIC_CAP_SURFACE: int = 4
## (● docs/design/spine.md 7): each player after the first on a map raises its cap, and shortens its interval, by HERETIC_PER_PLAYER_PCT percent of
## the lone player's, up to HERETIC_PLAYERS_MAX players (twice as many, twice as often). On top of the night's factor.
const HERETIC_PER_PLAYER_PCT: int = 25
const HERETIC_PLAYERS_MAX: int = 5
const HERETIC_CAP_DUNGEON: int = 6
const HERETIC_SPAWN_INTERVAL_TICKS: int = 480
const HERETIC_SPAWN_MIN_PLAYER_PX: float = 160.0
const HERETIC_SPAWN_ASH_REACH_TILES: int = 2
const HERETIC_SPAWN_ARRIVAL_MIN_TILES: int = 14
## PROVISIONAL (● gameplay-design §3.0 paladin row "오염 원천은 누구나 전투로 파괴 가능"; its HP is not in
## the docs): the heretic shrine's hit points. When broken it stays a broken (blocking) placeable and
## the entrance's corruption stops (CorruptionSpread); the dungeon's heretics keep coming, SHRINE_BROKEN_INTERVAL_FACTOR times as far apart
## (docs/design/foes.md 5: breaking it is felt down there too, and the elites and their crystals stay).
const SHRINE_HP: int = 150
const SHRINE_BROKEN_INTERVAL_FACTOR: int = 2
## PROVISIONAL (not in docs; M4-fix moved the first two here from the IMPL rows, values unchanged, because
## they decide whether a shot hits): a shot (arrow, bolt) is drawn SHOT_DRAW_LIFT_PX above its ground point
## and hits a body (a heretic; a player only with FRIENDLY_FIRE) when the drawn shot is inside the body's
## drawn box: BODY_HIT_RADIUS_PX either side of the feet, from the feet up BODY_HIT_HEIGHT_PX (the heretic
## sheets' figure: opaque rows 3..31 of the 32 px walk cell, measured). The aim is measured from where the
## shot is drawn leaving the shooter (Combat.aim_origin) to the mouse, so the drawn shot flies through the
## cursor and a click anywhere on the figure hits (README "M4-fix 화살 조준").
const BODY_HIT_RADIUS_PX: float = 8.0
const SHOT_DRAW_LIFT_PX: int = 12
const BODY_HIT_HEIGHT_PX: float = 28.0
## PROVISIONAL (measured on the px of its picture, 29 wide on a tile of 16): a shot that passes a heretics' shrine within so many px strikes it too (Arena.shrine_beside).
const SHRINE_SHOT_PX: float = 10.0
## PROVISIONAL (not in docs): how far inside the sides of that box the miner's aim must run to count as pointed at the figure and not at the
## wall behind it (Combat.points_at): a line that only grazes the box's edge still mines.
const PICK_POINT_INSET_PX: float = 1.0
## PROVISIONAL (not in docs): and how wide around the aim that figure's feet may be, the pickaxe's old swing. Its blow is wider now
## (WEAPON_ATTACKS); with that here too, a swing at a wall that mined would turn on somebody at the miner's side.
const PICK_POINT_ARC_DEG: float = 90.0

# --- PROVISIONAL, M4b (combat in sessions: the host decides, README "임시값" M4b) ----------------

## PROVISIONAL (not in docs; ● host authority, game-concept §13): how a client draws the host's enemies.
## Positions, HP, hurt and death are drawn NET_INTERP_DELAY_MS behind the newest host state like the
## other players; true = a heretic's attack (the wind-up, the knife raised: the telegraph) is drawn from
## the newest state at once, without that delay, so a player sees it as early as the wire allows
## (net/net_combat.gd). false = the attack waits for the delay like the rest.
const NET_ENEMY_WINDUP_FRESH: bool = true

# --- PROVISIONAL, M6a (crafting, the alchemy table, potions, drinking, the potion throw, effects) ---
# Offline first (M6a); in a session crafting, drinking, throwing and effects stay off until M6b (as M3a and
# M4a did). README "임시값" M6a.

## PROVISIONAL (○ gameplay-design §3.5 "작업대 근처에서 Tab"; how near is not in the docs): Tab opens the
## crafting panel while the feet tile is within this many tiles (Chebyshev) of a station's footprint
## (items/crafting.gd). Farther, Tab shows the inventory as before (M2a).
const STATION_REACH_TILES: int = 2
## PROVISIONAL (○ docs/design/gear.md "곁의 상자에서 꺼내 만들기"): crafting at a station takes what the bag lacks from the storage chests whose
## footprint lies within this many tiles (Chebyshev) of the station's, no wall or door between (Crafting.chests_near).
const CRAFT_CHEST_TILES: int = 4
## PROVISIONAL (○ docs/design/gear.md "한 번에 여러 개"): a Shift+click makes a recipe this many times at most (Crafting.makes_many).
const CRAFT_MANY: int = 5
## PROVISIONAL (○ gameplay-design §3.5 "레시피는 재료를 처음 획득했을 때 해금 (그라운디드 분석기 방식)"): true = a
## recipe shows in the panel once its player has had every one of its input items (any grade) in the
## inventory; false = every recipe of the station shows from the start. Default true: it is the one rule the
## docs propose, and in the slice it costs nothing (the inputs are the wild herbs, and picking them is the
## loop's first step), so the human can judge it in play; false is there for testing.
const RECIPES_UNLOCK_ON_FIRST_GET: bool = true
## PROVISIONAL (○ game-concept §9.7 "조제는 연금술대 자리의 조제대에서 한다"; its size is not in the docs): the
## alchemy table's footprint in tiles. The 48x32 04-env art (alchemy_table_v05) stands on it with its back
## half over the tile behind, like the shrine and the entrance arch (art taller than the footprint).
const ALCHEMY_FOOTPRINT: Vector2i = Vector2i(3, 1)
## PROVISIONAL (not in docs): a potion stack's size.
const STACK_POTION: int = 10
## PROVISIONAL (● game-concept §12 R28: one potion per crop, healing / buff / status; the amounts are not in
## the docs): wild herbs of a kind per potion (one potion out). The potion's grade is the herbs' grade.
const POTION_HERBS: int = 2
## PROVISIONAL (● gameplay-design §3.0 R11 herbalist row: FINE (상급) potions and status potions are the
## herbalist's; whether anyone else may brew the COMMON healing and buff potions is not written): true =
## anyone may (the row's "공용 수행" column limits the grade, not the verb), false = only the herbalist brews.
const COMMON_POTIONS_ANYONE: bool = true
## PROVISIONAL (not in docs): a healing potion's HP by grade [none, COMMON, FINE] (drunk or splashed).
const POTION_HEAL_HP: PackedInt32Array = [0, 30, 50]
## PROVISIONAL (not in docs; the one buff of M6a): the buff potion raises walking speed (not the dash) to this
## percent for this many ticks, by grade [none, COMMON, FINE].
const BUFF_SPEED_PCT: PackedInt32Array = [100, 125, 140]
const BUFF_TICKS: PackedInt32Array = [0, 20 * 60, 30 * 60]
## PROVISIONAL (○ gameplay-design §2.4 "상태이상: 약초사 담당. 중독·둔화·취약·출혈"; the one status effect of
## M6a is poison, the poison potion's; numbers not in docs): damage per poison tick by grade, ticks between
## two, and how long it lasts by grade (300 ticks = 10 poison ticks). It hits the HP without a stagger, an
## invulnerability or a defence, and does not cut off an action (a player's) or an attack (a heretic's).
const POISON_DAMAGE: PackedInt32Array = [0, 2, 3]
const POISON_INTERVAL_TICKS: int = 30
const POISON_TICKS: PackedInt32Array = [0, 300, 300]
## PROVISIONAL (docs/design/combat.md §2): on a dungeon's leader the same poison lasts twice as long. Not on the others: 40 damage a bottle
## would clear a whole pack of them, and it would double the time a priest cannot cast.
const POISON_BOSS_TICKS: PackedInt32Array = [0, 600, 600]
## PROVISIONAL (not in docs): a buff or poison on someone who already has one: the time left becomes the
## longer of the two and the strength the larger (no stacking).
const EFFECT_REFRESH_KEEPS_STRONGER: bool = true
## PROVISIONAL (not in docs): a player's buff and poison end when it goes down (and so when it dies); a
## heretic's poison ends when it dies.
const EFFECTS_END_ON_DOWN: bool = true
## PROVISIONAL (not in docs; no drink art exists, 03-pixel has no drink action): drinking plays this body
## action (the cleric's magic action, "기도·치료" in brief §5.6) and the potion works on DRINK_EFFECT_FRAME
## (0-based); a hit before that cuts the drink off and nothing is used.
const DRINK_ANIM: int = RigData.Anim.MAGIC
const DRINK_EFFECT_FRAME: int = 3
## PROVISIONAL (not in docs): drinking a healing potion at full HP is refused (nothing used); false = it is
## drunk and wasted.
const DRINK_AT_FULL_HP: bool = false
## PROVISIONAL (not in docs): drinking the poison potion poisons the drinker (true; the one way a player gets
## the status in M6a, friendly fire being off); false = it is refused.
const DRINK_POISON_HARMS: bool = true
## PROVISIONAL (○ gameplay-design §2.2: the herbalist's identity skill is the potion throw; §3.0 puts potions
## with the herbalist): only the herbalist throws (true); false = anyone throws. M9 review: with the skill kit on (offline and
## every session member since M9a / M9c) key 1 is each class's identity skill, and only the herbalist's is the throw, so false
## lets no other class throw any more (the host refuses another class's THROW: Skills.WHY_NO_SKILL). Potions.herbalist_only
## (a static copy, tests flip it).
const THROW_HERBALIST_ONLY: bool = true
## PROVISIONAL (not in docs): the thrown bottle flies from the thrower's body point toward the mouse, at
## most THROW_RANGE_PX, at THROW_SPEED px/s over bodies (lobbed), stopped by what stops a shot (walls,
## blocking placeables); where it lands it splashes everyone within THROW_SPLASH_RADIUS_PX of the splash
## point with no wall between. It leaves the hand on THROW_RELEASE_FRAME (0-based) of the throw action. M9a (offline; sessions M9c):
## the throw is the herbalist's identity skill and a healing or buff potion goes to the ally nearest the cursor within
## THROW_RANGE_PX (● gameplay-design §2.1 R42, Skills.prepare), following it in flight; poison stays aimed at the mouse.
const THROW_RANGE_PX: float = 96.0
const THROW_SPEED: float = 192.0
const THROW_SPLASH_RADIUS_PX: float = 24.0
const THROW_RELEASE_FRAME: int = 3
## PROVISIONAL (○ docs/design/gear.md "횃불 던지기", items/torch_throw.gd): a torch flies as far as a bottle and as fast.
const TORCH_THROW_RANGE_PX: float = THROW_RANGE_PX

# --- PROVISIONAL, M6b (potions and crafting in sessions: the host decides, README "임시값" M6b) -----------

## PROVISIONAL (not in docs; ● gameplay-design §2.6 names the revive: F held next to a downed ally, the cleric at
## once): a thrown healing potion that splashes a downed player gets it up (true) or not (false: it heals only
## the players who are up, a downed one still needs F). Default false: §2.6 gives the revive one way, and a
## potion that revives from 6 tiles away would make the cleric's instant revive (● §2.6) one of two.
const THROW_HEAL_REVIVES: bool = false

# --- PROVISIONAL, M5a (fields, seeds, watering, growth, harvest, withering) -------------------------------
# Offline first (M5a); M5c brings the same rules to sessions (the host's farm, net/session_host.gd). README "임시값" M5a.
# ● decided and followed as written: the three crops (game-concept §12 R28) and who plants what (§12 R37: the
# healing and buff herbs anyone at COMMON grade, poison-herb seeds the herbalist only). Everything below is ○ or
# not in the docs.

## PROVISIONAL (○ game-concept §9.7 / gameplay-design §3.8 "밭은 제단 빛(반경) 안에서만 일군다"): true = the hoe tills a
## grass tile only while the whole tile (its four corners) lies inside the altar's safe radius, the rule SurfaceGen
## used for the M1 soil patches (Farming.in_light); false = any grass tile of the surface (soil still never next to
## ash: no soil + ash tile art, WorldData.can_set_terrain).
const TILL_ONLY_IN_LIGHT: bool = true
## R82 (p2-base-3, 사람이 정함 "시작 밭은 마을 예외, 창고와 같은 결"): the start village's garden soil counts as lit for the fields (tilling,
## planting, withering: Farming.crop_light) wherever the altar is.
const START_FIELD_ALWAYS_LIT: bool = true
## PROVISIONAL (not in docs): a seed stack's size.
const STACK_SEED: int = 99
## PROVISIONAL (not in docs; no merchant until M8: M8a's does not sell seeds, ● R11 lists none): picking a wild herb (a
## gatherable, not a drop) also gives this many seeds of its crop (offline in M5a; M5c: the host's pickup too,
## Farming.seeds_from_wild). The wild herb is the crop's wild plant.
const SEEDS_PER_WILD_HERB: int = 1
## PROVISIONAL (○ §9.7 "물주기 → 성장 단계"; how long water lasts is not in the docs): a watered tile stays wet this
## many ticks (watering again starts the count over), then dries.
const WATER_TICKS: int = 60 * 60
## PROVISIONAL (○ §9.7 "씨앗 → 성장 4~6단계 → 수확물"; the 04-env crops_v03 sheet draws stages 0..4): ticks of growth a
## crop needs per stage (0 seed -> 1 -> 2 -> 3 -> 4 ripe). A crop grows only while its tile is wet and it has not
## withered.
const CROP_STAGE_TICKS: int = 40 * 60
## PROVISIONAL (○ §9.7 / gameplay-design §3.8 "약초사는 성장이 빠르고"): a crop the herbalist planted grows at this
## percent of the common speed (200 = each stage takes half as long).
const CROP_HERBALIST_GROWTH_PCT: int = 200
## PROVISIONAL (○ §9.7 "약초사는 … 상급 등급을 거두며"; ● gameplay-design §3.4 lets the picker decide a wild herb's grade):
## true = the harvester decides (the herbalist's harvest is FINE, anyone else's COMMON), false = the planter (a crop the
## herbalist planted gives FINE to whoever harvests it).
const CROP_GRADE_BY_HARVESTER: bool = true
## PROVISIONAL (not in docs): what one ripe crop gives: herbs of its kind (the wild herbs' items, so the M6 potions
## brew from them) and seeds of its kind. What does not fit the inventory lies on the tile (like mining, M3a).
const CROP_HARVEST_HERBS: int = 2
const CROP_HARVEST_SEEDS: int = 1
## PROVISIONAL (○ §9.7 / gameplay-design §3.8 "오염에 닿은 작물은 시든다"; "닿은" is not defined): a crop withers while a
## corrupted tile (CORRUPTION layer) lies within this many tiles of it (Chebyshev, its own tile included). 2 is the
## nearest a field can lie to the ash: no tile art has soil and ash corners, so soil stays a tile away from ash.
const CROP_CORRUPTION_REACH_TILES: int = 2
## PROVISIONAL (not in docs): seeds go only where the crop would grow (true: not outside the light, not next to
## corruption, see Farming.withers_at); false = on any tilled soil (and it withers at once there).
const PLANT_ONLY_WHERE_IT_GROWS: bool = true
## PROVISIONAL (not in docs): crops grow, dry and wither on every map every tick, whether or not a player is on it
## (true); false = only on maps with a player (like the heretics, M4a).
const FARM_RUNS_WITHOUT_PLAYERS: bool = true
## PROVISIONAL (not in docs): the action frame (0-based) on which the hoe tills and the one on which the watering can
## waters (read off the 03-pixel sheets: the blade hits the soil on the hoe's 4th frame, like the pickaxe; the water
## reaches the ground on the can's 6th).
const HOE_IMPACT_FRAME: int = 3
const WATER_IMPACT_FRAME: int = 5

# --- PROVISIONAL, M5b (purification: holy water and the paladin's channel; placing and moving the altar) -----------
# Offline first (M5b); M5c brings the same rules to sessions (the host decides). README "임시값" M5b.
# ● decided and followed as written: anyone purifies a few tiles with holy water, the paladin channels a wide
# purification (gameplay-design §3.0 R11 paladin row); the altar's position and moving are free (game-concept §9.3);
# respawning is at the altar (gameplay-design §2.6). Everything below is ○ or not in the docs.

## PROVISIONAL (not in docs; ● §3.0 "누구나 성수로 타일 몇 개 정화", "상점의 성수 (소량 정화, 비쌈)" = the merchant: M8a, SHOP_SELLS): a holy
## water stack's size, and the tiles one holy water purifies: every corrupted tile within this many tiles (Chebyshev) of
## the target tile (1 = the 3x3 around it, "타일 몇 개").
const STACK_HOLY_WATER: int = 10
const HOLY_WATER_RADIUS_TILES: int = 1
## PROVISIONAL (not in docs; no sprinkling art exists): pouring holy water plays this body action (the magic action,
## the cleric's "기도·치료" in brief §5.6, as drinking does) and purifies on HOLY_WATER_EFFECT_FRAME (0-based); a hit
## before that cuts it off and nothing is used.
const HOLY_WATER_ANIM: int = RigData.Anim.MAGIC
const HOLY_WATER_EFFECT_FRAME: int = 3
## PROVISIONAL (○ gameplay-design §3.7 "팔라딘이 오염 타일 위에서 스킬 채널링 → 반경 N타일 정화", §1 ○ "F … 정화 시작"): F (with
## nothing to pick up on the target tile) starts the paladin's channel while a corrupted tile lies within this many tiles
## (Chebyshev) of the feet tile (0 = only standing on corruption, 1 = on it or next to it).
const PURIFY_START_REACH_TILES: int = 1
## PROVISIONAL (○ §3.7, numbers not in the docs): the channel lasts this many ticks; when it completes, every corrupted
## tile whose centre lies within PURIFY_RADIUS_TILES tiles of the feet tile's centre (a disc) is purified. Moving,
## dashing, using an item, a hit and going down break it (nothing purified).
const PURIFY_CHANNEL_TICKS: int = 3 * 60
const PURIFY_RADIUS_TILES: int = 3
## PROVISIONAL (● gameplay-design §3.0 R11, the paladin's "원천 봉인", "반경 확장"; docs/design/foes.md 안 6 ○): begun at most SEAL_NEAR tiles from a
## source that was stopped (Purify.stopped_source) the channel reaches this far. Counted, 36 shrines just broken: 116 tiles instead of 29.
const PURIFY_SEAL_RADIUS_TILES: int = 7
const PURIFY_SEAL_NEAR_TILES: int = 3
## PROVISIONAL (not in docs; no channel pose exists): the channel shows this body action, looped (a placeholder).
const PURIFY_ANIM: int = RigData.Anim.MAGIC
## PROVISIONAL (○ game-concept §9.3 "제단 … 위치 자유, 이동 자유" ●; how is not in the docs): holding F this many ticks aimed
## at an altar tile in reach picks the altar up (its footprint leaves the world); left click puts it down. true = anyone
## may move it; false = only the paladin.
const ALTAR_PICKUP_HOLD_TICKS: int = 2 * 60
const ALTAR_MOVE_ANYONE: bool = true
## PROVISIONAL (not in docs): when the carrier goes down, the altar is set down at the nearest place the placing rules
## allow (reach aside), searched in rings of growing distance (tiles, Chebyshev, of the footprint centre) around the
## carrier's feet tile up to this far. M5-fix: then the same ignoring the heretics, then around where it was picked up
## (AltarMove.set_down_fallback); never over anything (a footprint place_refusal refuses is never used).
const ALTAR_SET_DOWN_SEARCH_TILES: int = 64
## PROVISIONAL (M5-fix; ○ game-concept §5 "제단(코어)의 안전 반경은 오염을 밀어낸다", §9.3 "안전 반경(빛, 스폰 억제, 오염 저항)";
## what a moved light does to the corruption it lands on is not in the docs): true = the altar may go down wherever its
## footprint is clean, so its light may cover corrupted tiles. That corruption stays (nothing pushes it back and nothing
## spreads in the slice: only purification clears it), heretics may spawn on the zone's ring right at the light's edge
## (never inside it, M4a) and lit crops within CROP_CORRUPTION_REACH_TILES of it wither. §9.7's slice line ("고정 오염
## 구역 옆 밭으로 시험한다") needs a light beside a zone, and the generated altar keeps ASH_CLEARANCE_TILES of grass.
## false = a footprint is refused while a corrupted tile's centre lies within the safe radius + ASH_CLEARANCE_TILES of
## its centre (the M1 generator's margin, AltarMove.light_corruption_refusal).
const ALTAR_LIGHT_MAY_COVER_CORRUPTION: bool = true

# --- PROVISIONAL, M5c (farming, purification and the altar in sessions: the host decides, README "임시값" M5c) -----------
# Everything M5a / M5b decided offline holds on the host as it is (one rule set: items/farming.gd, items/purify.gd,
# items/altar_move.gd, world/farm.gd). Only what a session adds that offline never meets is below; not in the docs.

## PROVISIONAL (not in docs; ● gameplay-design §2.6 puts players at the altar, and a carried altar has no spawn slots, M5b):
## a player who joins while the altar is carried appears at the spawn slots around the place it was picked up (true) or
## around the carrier's feet (false).
const ALTAR_CARRIED_JOIN_AT_HOME: bool = true
## PROVISIONAL (not in docs): a carrier who leaves the session (disconnects) sets the altar down at the nearest place the
## placing rules allow around its feet, like a carrier going down (true, M5b's set-down rule); false = it goes back to
## where it was picked up.
const ALTAR_SET_DOWN_WHEN_CARRIER_LEAVES: bool = true

# --- PROVISIONAL, M7a (the workbench chain, tier-1 gear, durability, shared storage) ---------------------------------
# M7a added these offline first; M7c's host runs the same rules in sessions. README "임시값" M7a.

## PROVISIONAL (○ gameplay-design §3.5 "기본 작업대 → 모루(대장간) → 성물 제작대 → (이후 티어)"; the slice takes "작업대 체인
## 2~3단계", game-concept §12, a proposal there too): the footprints (tiles) of the three stations and the storage chest. Each 48x32 / 32x32
## 04-env picture stands on its footprint with its opaque bottom row on the footprint's bottom row of pixels (like the
## alchemy table, M6a). The anvil's picture is 28 px wide: two tiles; the others are 42-44 px: three.
const WORKBENCH_FOOTPRINT: Vector2i = Vector2i(3, 1)
const ANVIL_FOOTPRINT: Vector2i = Vector2i(2, 1)
const RELIC_BENCH_FOOTPRINT: Vector2i = Vector2i(3, 1)
const CHEST_FOOTPRINT: Vector2i = Vector2i(3, 1)
## PROVISIONAL (○ §3.5 the chain; recipes, amounts and which station smelts are not in the docs). One row per recipe:
## [station kind, output item, output count, [[input item, count], ...]]. Stations: "hand" (no station: Tab away from
## every station once a hand recipe is unlocked), "workbench", "anvil", "relic". The chain: the basic workbench from logs
## by hand -> planks, the anvil and the storage chest at the workbench -> smelting ore into ingots (1 : 1, no furnace:
## the docs name none), the tier-1 gear (● §3.0 R11 "누구나 모루에서 1~2티어 제작", so no class limit) and the relic bench at the
## anvil -> at the relic bench only the torch (the slice has no relic yet: prayer M10, the altar upgrade M12, the
## collection M11 are what a relic bench would make; the torch's placed picture is the 04-env brass lantern, the relic
## bench's picture shows a brass lamp being made, and lights are anyone's to build, ○ §3.3). Logs come from --give until
## the tree (M7b); stone_a is the mined rock (Config.MINED_ROCK_ITEM) and lies on the surface.
## STONES (PROVISIONAL, the docs know one 돌: gameplay-design §7): every recipe that takes stone takes any of them, the mined rock first.
## R83 (the human picked the 12-11 report's craft-8: a lone non-miner found too few plain stones): the mossy and the two ash-side stones
## count too, last (they sell).
const STONES: Array = [&"stone_a", &"stone_b", &"stone_c", &"stone_mossy", &"stone_veined", &"stone_mould"]
const STATION_RECIPES: Array = [
	["hand", &"workbench", 1, [[&"log", 4]]],
	["workbench", &"planks", 2, [[&"log", 1]]],
	["workbench", &"anvil", 1, [[STONES, 10], [&"ore_iron", 2], [&"planks", 2]]],
	["workbench", &"storage_chest", 1, [[&"planks", 8], [&"ingot_iron", 1]]],
	["anvil", &"ingot_copper", 1, [[&"ore_copper", 1]]],
	["anvil", &"ingot_iron", 1, [[&"ore_iron", 1]]],
	["anvil", &"sword_t1", 1, [[&"ingot_iron", 2], [&"planks", 1]]],
	["anvil", &"bow_t1", 1, [[&"planks", 3], [&"ingot_copper", 1]]],
	["anvil", &"holy_light_t1", 1, [[&"ingot_copper", 2], [&"ingot_iron", 1]]],
	["anvil", &"pickaxe_t1", 1, [[&"ingot_iron", 2], [&"planks", 2]]],
	["anvil", &"sickle_t1", 1, [[&"ingot_iron", 1], [&"ingot_copper", 1], [&"planks", 1]]],
	["anvil", &"armor_t1", 1, [[&"ingot_iron", 2], [&"ingot_copper", 1]]],  # until the hats: 3 iron, its defence 4 (HAT_RECIPES)
	["anvil", &"relic_bench", 1, [[&"planks", 4], [&"ingot_copper", 2], [&"ingot_iron", 1]]],
	["relic", &"torch", 4, [[&"ingot_copper", 1], [&"planks", 1]]],
]
## PROVISIONAL (● gameplay-design §3.0 R11: tier 1 is anyone's at the anvil, ○ §3.5 too; the items, numbers and kinds are not
## in the docs): each tier-1 weapon is its class's basic weapon made better (Config.CLASS_WEAPONS: same body action, same
## attack shape, the miner's pickaxe mines exactly as the pickaxe does), by base item. Gear never changes the small body's looks
## (● game-concept §12 R21 default looks): the picture is the base weapon's. A tall figure's hand shows the tier (TallActs.held).
const GEAR_T1_BASE: Dictionary[StringName, StringName] = {
	&"sword_t1": &"sword", &"bow_t1": &"bow", &"holy_light_t1": &"holy_light", &"pickaxe_t1": &"pickaxe",
	&"sickle_t1": &"sickle",
}
## PROVISIONAL (not in docs; ● gameplay-design §7 R79 names the 150): a tier-1 weapon's damage in percent of its base weapon's
## (Config.WEAPON_ATTACKS), while not broken. 150: the sword's 14 becomes 21, so a heretic (40 HP) falls in two swings instead of three.
const GEAR_T1_DAMAGE_PCT: int = 150
## 2-3 (● R79): a silver weapon's; GEAR_DAMAGE_PCT: every better weapon's percent by item (Gear.attack_damage; an item not in it: 100).
const GEAR_T2_DAMAGE_PCT: int = 200
## ● docs/design/spine.md 2 (the third dungeon's gear).
const GEAR_T3_DAMAGE_PCT: int = 250
const GEAR_DAMAGE_PCT: Dictionary[StringName, int] = {
	&"sword_t1": GEAR_T1_DAMAGE_PCT, &"bow_t1": GEAR_T1_DAMAGE_PCT, &"holy_light_t1": GEAR_T1_DAMAGE_PCT,
	&"pickaxe_t1": GEAR_T1_DAMAGE_PCT, &"sickle_t1": GEAR_T1_DAMAGE_PCT,
	&"sword_t2": GEAR_T2_DAMAGE_PCT, &"bow_t2": GEAR_T2_DAMAGE_PCT, &"holy_light_t2": GEAR_T2_DAMAGE_PCT,
	&"pickaxe_t2": GEAR_T2_DAMAGE_PCT, &"sickle_t2": GEAR_T2_DAMAGE_PCT,
	&"sword_t3": GEAR_T3_DAMAGE_PCT, &"bow_t3": GEAR_T3_DAMAGE_PCT, &"holy_light_t3": GEAR_T3_DAMAGE_PCT,
	&"pickaxe_t3": GEAR_T3_DAMAGE_PCT, &"sickle_t3": GEAR_T3_DAMAGE_PCT,
}
## PROVISIONAL (○ gameplay-design §2.4 "HP + 방어력(피해 감소)"; numbers and slots are not in the docs): one armour piece,
## worn in the inventory's one armour slot (equipped with a click while it is selected in the hotbar). While worn and not
## broken it takes this much off every heretic knife hit (Config.HERETIC_DAMAGE 12 -> 9; 8 with its hat), as far as ARMOR_MAX_CUT_PCT lets it.
## Poison is not lessened (M6a: poison ignores defence).
const ARMOR_T1_DEFENCE: int = 3
## ● docs/design/spine.md 2 (사람이 정함 2026-12-27): all defence together (armour, its element, the collection) takes at most this percent off one
## hit, so whatever is stacked it takes at most twice the hits to go down. What is left rounds up (a hit of 19 lands 10 at the least, one of 1 lands 1).
## The paladin's oath is a skill, not defence: it comes off what is left, past the half (Skills.after_ward, "스킬은 따로").
const ARMOR_MAX_CUT_PCT: int = 50
## PROVISIONAL (● gameplay-design §2.6 R12: "장착 장비는 유지하되 내구도 손상"; the amounts, use wear and which items wear
## are not in the docs): durability points of the items that have it (only the tier-1 gear: the basic weapon each class
## starts with and the basic tools made by hand, M2-M4, have none, so nobody is ever left without a basic attack or a pickaxe). 2-3: silver a bit above (○ R79).
const GEAR_DURABILITY: Dictionary[StringName, int] = {
	&"sword_t1": 120, &"bow_t1": 120, &"holy_light_t1": 120, &"pickaxe_t1": 120, &"sickle_t1": 120, &"armor_t1": 100,
	&"armor_rare": 140,
	&"sword_t2": 160, &"bow_t2": 160, &"holy_light_t2": 160, &"pickaxe_t2": 160, &"sickle_t2": 160, &"armor_t2": 130,
	&"hat_t1": 100, &"hat_t2": 130,
	&"sword_t3": 200, &"bow_t3": 200, &"holy_light_t3": 200, &"pickaxe_t3": 200, &"sickle_t3": 200, &"armor_t3": 160, &"hat_t3": 160,
}
## PROVISIONAL (not in docs): use wear. A weapon loses GEAR_WEAR_PER_ATTACK on every attack it lands on its hit frame (a
## swing or a shot let go, hit or miss; not a mining or harvest swing of the tier-1 pickaxe / sickle, whose mining power is
## the base tool's); the worn armour loses GEAR_WEAR_PER_HIT on every knife hit it takes.
const GEAR_WEAR_PER_ATTACK: int = 1
const GEAR_WEAR_PER_HIT: int = 1
## PROVISIONAL (● §2.6 "장착 장비는 유지하되 내구도 손상"; the amount is not in the docs): on death what the player had on when it
## went down (the worn armour and the weapon in hand; not the spares it carries) keeps its place and loses this percent of its full durability
## (rounded up). The death bag rule (M4a) is unchanged: gear never goes into the bag.
const GEAR_DEATH_WEAR_PCT: int = 20
## PROVISIONAL (not in docs): what a broken item (durability 0) does. False = it still works as its base item (a broken
## sword_t1 hits like the basic sword, broken armour takes nothing off); true = it cannot be used at all.
const GEAR_BROKEN_UNUSABLE: bool = false
## DECIDED by the human (2026-10-26; README "M7-fix 수리" is now "사람이 정함 2026-10-26"; ● gameplay-design §3.0 R11's three
## tiers, "공용 수행 = 누구나, 낮은 효율"): anyone may repair at the anvil, at the higher common cost GEAR_REPAIR_COST_ANYONE.
## The engineer's cheaper repair (● §2.6 R12 "기술자 수리 = 기술자 일감") is the class-only tier and comes with the engineer,
## who is not in the slice. M7-fix had it false (nobody repaired: the repair rows never shown, a repair craft refused with
## Crafting.WHY_NO_REPAIR); the switch stays so tests can turn it off (Gear.repair_on).
const GEAR_REPAIR_AT_ANVIL: bool = true
## PROVISIONAL (the human decided "anyone, at a higher cost"; the number is not in the docs; README "임시값" M7-rf 수리 비용):
## how many of its material (GEAR_REPAIR_MATERIAL) one repair at the anvil takes. M7a's rule took 1; 2 is the higher common
## cost, so that the engineer's future repair (not built: no engineer in the slice) can be the cheaper one.
const GEAR_REPAIR_COST_ANYONE: int = 2
## PROVISIONAL (not in the docs): each item's repair material at the anvil (GEAR_REPAIR_COST_ANYONE of it gives the most worn
## one of that item the player carries, the worn armour included, its full durability).
const GEAR_REPAIR_MATERIAL: Dictionary[StringName, StringName] = {
	&"sword_t1": &"ingot_iron", &"pickaxe_t1": &"ingot_iron", &"armor_t1": &"ingot_iron",
	&"bow_t1": &"ingot_copper", &"holy_light_t1": &"ingot_copper", &"sickle_t1": &"ingot_copper",
}
## PROVISIONAL (○ gameplay-design §5 "공유 창고: 제단 옆"; the size and the rule are not in the docs): a storage chest's
## slots, and whether it may only be put down with its whole footprint inside the altar's light (true: "next to the
## altar" read as "in its light"; every corner of every footprint tile inside the safe zone, the field rule
## Farming.in_light) or, in a world with the start village, on free ground anywhere inside it (Storage.place_ok: the plaza's light holds
## no other free ground in sight, ● R68 keeps the paths clear). It stays where it is when the altar moves (its contents belong to the map,
## not to a player).
const CHEST_SLOTS: int = 16
const CHEST_ONLY_IN_LIGHT: bool = true

# --- PROVISIONAL, M7b (building, the tree and the axe) ---------------------------------------------------------------
# M7b added these offline first; M7c's host runs the same rules in sessions. README "임시값" M7b.

## PROVISIONAL (○ gameplay-design §3.3 "제단 반경 안은 건설 비용 감소 또는 즉시 건설"; the chosen half is the cost: a
## piece goes down at once everywhere): how many of a build piece one tile takes, inside the altar's light (every corner of
## the tile inside the safe zone, the field rule Farming.in_light) and outside it (and in the dungeon, which has no altar).
const BUILD_COST_IN_LIGHT: int = 1
const BUILD_COST_OUTSIDE_LIGHT: int = 2
## R82 (p2-base-q3, 사람이 정함): a lantern post costs BUILD_COST_IN_LIGHT everywhere (it is made to light what lies outside the light).
const LANTERN_COST_FLAT: bool = true
## R82 (start-11, 사람이 정함; ○ gameplay-design §3.3 "우클릭 철거"): the right-click also puts a placed station, an empty storage chest or a floor
## torch back into the inventory (WorldItems.take_back).
const TAKE_BACK_PLACED: bool = true
## PROVISIONAL (○ §3.3 "우클릭 철거"; what it gives back is not in the docs): right-click takes any built piece down (anyone's:
## the docs track no owner) and gives this many of its piece back (M7b: a full inventory refused it; M7-fix: what does not
## fit lies at the feet as a drop, README "M7-fix 철거").
const BUILD_REFUND: int = 1
## PROVISIONAL (○ §3.1 the surface is "사는 층", building is listed there; whether the dungeon allows it is not in the docs):
## build pieces may go down in the dungeon too (outside the light, so at BUILD_COST_OUTSIDE_LIGHT).
const BUILD_IN_DUNGEON: bool = true
## PROVISIONAL (not in the docs; the task's "never sealing the spawn slots or arrival points"): a piece (or any other blocking
## thing put down: a station, the chest, the altar) may not leave a spot where players appear (WorldItems.reserved_feet:
## the altar's spawn slots, the arrival point below the way in) unable to walk this many tiles (Chebyshev) away from its
## tile, when it could before. Doors count as open (anyone opens them); trees, walls and blocking placeables block. 12 is
## more than the light's radius + the spawn slots' reach, so a closed ring without a door can not wall the light in.
## M7-fix: the other players' feet walk the same way (a piece or a station may not wall another player in; README "M7-fix
## 다른 사람 가두기").
const BUILD_SEAL_REACH_TILES: int = 12
## PROVISIONAL (○ gameplay-design §1 F "상호작용 (… 문 …)"; who opens is not in the docs): any player opens and closes a
## door with F (heretics never do: a closed door is a wall to them). False = only the player who built it (not modelled
## yet: there is no owner, so false would mean nobody).
const DOOR_ANYONE: bool = true
## PROVISIONAL (○ §3.3 "벽·바닥·문·작업대·조명은 공용"; recipes and amounts are not in the docs; ● R37 walls are stone only):
## the build pieces made at the basic workbench, rows like STATION_RECIPES ([station, output, count, [[input, count]]]),
## appended after the repairs (a CRAFT index keeps its meaning). The stone wall, door, floor and lantern post are the four
## pieces of §3.3 (the brief's build sheet build_stone_candA: wall, door, floor; the 04-env lantern post c with its stone
## base and wooden pole = the light). The axe (○ game-concept §12 R37 "벌목 도구는 도끼") is a hand recipe from stones:
## the tree needs the axe before any log exists (the workbench needs logs), and the stones (STONES) lie on the surface.
const BUILD_RECIPES: Array = [
	["workbench", &"stone_wall", 2, [[STONES, 2]]],
	["workbench", &"door", 1, [[&"planks", 3], [STONES, 2]]],
	["workbench", &"stone_floor", 4, [[STONES, 2]]],
	["workbench", &"lantern", 1, [[&"planks", 2], [STONES, 1]]],
	["hand", &"axe", 1, [[STONES, 2]]],
]
## PROVISIONAL (● gameplay-design §3.0 R11 "누구나 농사"; how the two tools are had is not in the docs): the hoe and the watering can by hand, from
## what any class gathers on the surface. STATION_RECIPES' form; appended after every other recipe (a CRAFT index keeps its meaning).
const FARM_RECIPES: Array = [
	["hand", &"hoe", 1, [[STONES, 1], [&"log", 1]]],
	["hand", &"watering_can", 1, [[STONES, 1], [&"log", 2]]],
	# PROVISIONAL (R81, 사람이 정함 "작업대에서 만듦"; the inputs are not in the docs): the alchemy table, so the field's herbs
	# brew potions (gameplay-design §3.8). Last in the list: every older recipe index keeps its meaning.
	["workbench", &"alchemy_table", 1, [[&"planks", 4], [STONES, 4]]],
]
## PROVISIONAL (○ brief §5.7 "랜턴(건설 조명)"; its reach is not in the docs: the 04-env mockup draws a small pool): the lantern
## post's light (light/torch_light.gd, the placed torch's hard steps). Light only: the safe zone is still the altar's alone.
const LANTERN_LIGHT_RADIUS_PX: int = 80
const LANTERN_LIGHT_ENERGY: float = 0.95
## PROVISIONAL (● game-concept §12 R37 "나무 1종을 누구나 벤다"; how many, where and how far apart are not in the docs):
## SurfaceGen step 6 puts this many trees (each the trunk's one tile) on clean grass, at least TREE_SPACING_TILES apart
## (Chebyshev), every trunk centre at least TREE_LIGHT_CLEARANCE_TILES beyond the safe radius (20 tiles from the altar's
## centre: the start's meadow stays open for building and for moving the altar a screen away; wood is a walk out of the
## light), no ash within TREE_ASH_CLEARANCE_TILES (corruption zones and the heretics'
## spawn band around them have no trees), at least TREE_EDGE_TILES from the map's sides and TREE_TOP_TILES from its top
## (the crown), nothing growing, lying or standing in the crown's tiles and around the trunk (TREE_CLEAR_SIDE_TILES to
## either side, from TREE_CLEAR_ABOVE_TILES above to TREE_CLEAR_BELOW_TILES below the trunk; M7-fix named them, the values
## are M7b's), not within TREE_ENTRANCE_CLEARANCE_TILES of the entrance's footprint. Its own random stream (TREE_SALT), so
## the M1-M3 steps are as they were.
const TREE_COUNT: int = 30
const TREE_SPACING_TILES: int = 4
const TREE_LIGHT_CLEARANCE_TILES: int = 13
const TREE_ASH_CLEARANCE_TILES: int = 3
const TREE_EDGE_TILES: int = 3
const TREE_TOP_TILES: int = 6
const TREE_CLEAR_SIDE_TILES: int = 2
const TREE_CLEAR_ABOVE_TILES: int = 4
const TREE_CLEAR_BELOW_TILES: int = 1
const TREE_ENTRANCE_CLEARANCE_TILES: int = 3
const TREE_SALT: int = 0x7EE5
## R82 (start-2, 사람이 정함 "남쪽 문 밖 6칸 안 풀밭에 돌 2~3개"): a village world's start stones outside the south gate (SurfaceGen
## _place_gate_stones: the kinds, how far from the gate, their own random stream). The axe takes any of the three.
const GATE_STONES: Array[StringName] = [&"stone_a", &"stone_a", &"stone_b"]
const GATE_STONE_REACH_TILES: int = 6
const GATE_STONE_SALT: int = 0x5701E
## PROVISIONAL (○ game-concept §12 "○ 벌목 도구는 도끼"; numbers not in the docs): only the axe chops (any class: ● R37
## anyone; another tool aimed at a trunk does what it always did); a tree falls after TREE_CHOP_HITS swings that land
## (Config.AXE_IMPACT_FRAME of the axe action) and gives TREE_LOGS logs (what does not fit lies on the trunk tile as a
## drop), leaving its stump. The stump blocks like the trunk (TREE_STUMP_BLOCKS) and grows back into a tree after
## TREE_REGROW_TICKS (0 = never: the stump stays).
const TREE_CHOP_HITS: int = 5
const TREE_LOGS: int = 4
const TREE_REGROW_TICKS: int = 5 * 60 * 60
const TREE_STUMP_BLOCKS: bool = true
## PROVISIONAL (03-pixel 14차 "M7b에 넘길 것": every direction strikes on sheet column 4 = frame index 3, like the pickaxe
## and the hoe): the axe's swing lands on this frame of its action.
const AXE_IMPACT_FRAME: int = 3

# --- PROVISIONAL, M7c (sessions: building, doors, trees, stations, gear, the chest) ----------------------------------
# M7c brings M7a and M7b into sessions (the host decides every result). README "임시값" M7c.

## PROVISIONAL (not in the docs; README "임시값" M7c 막기 여유): a door that closes and a new wall, door or lantern post block at
## once on the host, but a client walking there meets them a round trip later (its frames reach the host first, the edit
## comes back after), so its prediction would walk where the host does not and be pulled back. So a door does not close, and
## a blocking piece does not go down, while another player's feet box is within this many px of the tiles that would block:
## no frame that player predicted before the edit arrived can reach them. 24 px is what a walk covers (Config.WALK_SPEED
## 72 px/s) in 333 ms: a round trip plus the host's input buffering up to about 280 ms (a dash covers 40 px: README "M7c 예측").
## The closer's or the builder's own feet keep the M7b rules (not in the doorway, not under the piece); heretics too (nobody
## predicts them). Offline the same rule holds against the other players there (--test-ally).
const BLOCK_CLEARANCE_PX: float = 24.0

# --- PROVISIONAL, M7-rf (the human's decisions of 2026-10-26: repair, the floor piece's layer) ----------------------------
# The human moved floor pieces to the floor side (● gameplay-design §3.1 layers, ● §3.3 R37 "건설 벽은 바닥 위 별도 층"): a
# floor piece is WorldData.Layer.FLOOR_PIECE, a wall or a door may stand on one. README "임시값" M7-rf.

## PROVISIONAL (not in the docs, nor in the decision; README "임시값" M7-rf 벽 아래 바닥): whether a floor piece may go down on a
## tile that already holds a built wall or door (slid under it). False (the recommendation): refused, "lay the floor first"
## (Building.WHY_FLOOR_FIRST): the floor goes down first, then the wall or door on it; a wall taken down shows the floor again.
## M7-rf review: the same for the tile below a standing built wall or door (its face tile, a door's doorway, open or closed:
## what is drawn there is the wall's face or the door, and it belongs to that wall, Walls.owner_of). Tests turn it on through
## Building.floor_under_wall.
const BUILD_FLOOR_UNDER_WALL: bool = false

# --- PROVISIONAL, M8a (money, the merchant beside the altar, his shop; offline first) ------------------------------------
# M8a adds these offline (a session has no merchant until M8b). README "임시값" M8a. ● decided and followed as written: the
# merchant NPC beside the altar ("제단 곁 상인 NPC (순례 상인)") is required in the slice as the substitute for the verbs of the
# four classes the slice leaves out (gameplay-design §3.0 R11, the line after the table; game-concept §12 R23 five classes);
# tier 1 of the access rule is "상점 또는 기본 수단으로 누구나 얻는다. 성능 상한이 있고 지속 공급이 안 된다" (§3.0 R11); the
# currency is money, not resource exchange, not offering (R41). Its name, how it is earned and every price are ● R41 "정하지
# 않았다": every value below is PROVISIONAL.

## PROVISIONAL (● R41 the currency is money; its name is not decided): money is an inventory item (ItemDB `money`, kind MONEY,
## a code-drawn coin) that stacks to STACK_MONEY, so picking up, dropping, the chest, the death bag (half of every stack, M4a)
## and the inventory's wire carry it as they carry every item. 250, not a bigger stack: a stack's count is one byte in a drop,
## a chest slot, the snapshot and the inventory message (at most 255), and a bigger stack would need a new wire format.
## The name the screen shows is NamesKo.ITEMS' (ui/names_ko.gd; the human names it).
const STACK_MONEY: int = 250
## PROVISIONAL (● R11 "제단 곁 상인"; which tile is not in the docs): the merchant stands on one tile of the surface: the tile at
## MERCHANT_OFFSET from the altar footprint's top-left tile (two tiles east of the altar's east edge, two rows below its bottom
## row: in the light, beside the spawn slots, not under them), else the nearest allowed tile around it, rings of growing Chebyshev
## distance out to MERCHANT_SEARCH_TILES, row by row in a ring (Merchant.spot_for). Allowed (Merchant.spot_refusal): the whole
## tile in the altar's light (four corners, the field rule), more than MERCHANT_ALTAR_GAP_TILES tiles from the altar's
## footprint (his body is never drawn half behind the altar), grass with nothing on it (no placeable, built wall, door or its
## doorway, field, gatherable, corruption, drop; a floor piece is fine), no spot where players appear (WorldItems.reserved_feet)
## and no body under it, and no spot where players appear walled in by him (Building.seals). It is worked out when the world
## starts and again when the altar is put down; nothing else moves him (Main.settle_merchant).
const MERCHANT_OFFSET: Vector2i = Vector2i(5, 4)
const MERCHANT_SEARCH_TILES: int = 7
const MERCHANT_ALTAR_GAP_TILES: int = 1
## PROVISIONAL (not in the docs): the merchant blocks walking like a fixture (true). He is a placeable tile either way
## (WorldData.PLACEABLE_MERCHANT), so placing, building, tilling, dropping and the altar keep off his tile.
const MERCHANT_BLOCKS: bool = true
## PROVISIONAL (● §3.0 R11 대체 수단 column; stocks and prices are ● R41 "정하지 않았다"): what the merchant sells, one row each
## [item, price in money, stock cap], in the panel's order. Exactly the column's entries whose item exists in the slice: the
## herbalist's "상점 포션 … 성능 상한" and the cleric's "상점 치유 포션 (소량)" (the healing and buff potions at SHOP_GRADE only:
## the cap; poison is the herbalist's status potion and the column does not list it), the paladin's "상점의 성수 (소량 정화,
## 비쌈)" (holy water, the dearest consumable, the smallest stock), the engineer's "기본 키트 (횃불, 발판)" (the torch: 발판 does not
## exist), the miner's "상점의 저급 광석 소량" (copper ore, the lower of the slice's two ores, a small stock) and the rune
## master's "상점 1티어 장비" (the six tier-1 pieces, one of each: the tier cap; dearer than their materials, the anvil being the
## better way, tier 2 of the rule). The wizard's charms (no elements) and the thief's keys (no locked chests) have no item in the
## slice. M11a: the archer's "상점의 일반 가죽·고기" (hunting exists now, so its items do): the worn hide (the shop's 일반 가죽, the same
## item, README "M11a 일반 가죽") and the meat, at the end so an offer's index keeps its meaning. M12c-fix (review; README "M12 철광석"): iron ore
## too, at the end, a small stock: the slice's station chain needs iron (the anvil 2 ore, the relic bench 1 ingot) and only the miner mines
## it (Config.HARDNESS_CAP_MINER), so without it a party with no miner could beat the boss and never build the relic bench its relic
## raises the altar at (● game-concept §9.3 R49 "아처가 없는 파티의 진행이 막힌다"; ● gameplay-design §3.0 R11 "어떤 클래스가 비어도 진행은 되지만",
## the miner's 대체 수단 "상점의 저급 광석 소량"). M8a's "the lower of the slice's two ores" reading is superseded for iron: its stock (3) is exactly
## the anvil's 2 and the relic bench's 1 per restock; its price above what he pays (4) and low enough that the tier-1 gear stays dearer
## than its materials (the armour's 2 iron + 1 copper: 2 x 10 + 8 < 30). ● R116: a few element crystals, for the wizard's part, at the end. PROVISIONAL
## (docs/design/gear.md 5): one of each a restock and 20 apiece, so an enchant (ELEMENT_CRYSTALS of one element) is two of his restocks and 40, a
## holy water's price: dearer than a gather, which gives an iron ore tile's crystal one time in four and an elite's always. He buys none back.
## ● docs/design/spine.md (R113): silver ore, 3 a restock for 30, at the end and once the saint is dead (SHOP_AFTER_SAINT). He buys none back either.
## ● 2027-01-02: a rune stone, dear and one at a time (RuneStone). The 90 is ○ (docs/design/gear.md "룬"): who has his silver puts by 95 to 130 a day, so it is
## one a day at the most, or every other day with a boss called back for a name (CALL_RECIPES: 40, 80) between. He buys none back.
const SHOP_SELLS: Array = [
	[&"potion_healing", 12, 3],
	[&"potion_buff", 12, 3],
	[&"holy_water", 40, 2],
	[&"torch", 3, 10],
	[&"ore_copper", 8, 5],
	[&"sword_t1", 30, 1],
	[&"bow_t1", 24, 1],
	[&"holy_light_t1", 30, 1],
	[&"pickaxe_t1", 30, 1],
	[&"sickle_t1", 24, 1],
	[&"armor_t1", 30, 1],
	[&"hide_worn", 10, 3],
	[&"meat", 6, 4],
	[&"ore_iron", 10, 3],
	[&"crystal_fire", 20, 1],
	[&"crystal_ice", 20, 1],
	[&"crystal_earth", 20, 1],
	[&"ore_silver", 30, 3],
	[&"rune_steady", 90, 1],
]
## ● docs/design/spine.md (R113 "성자를 잡은 뒤"): of SHOP_SELLS, what he has only in a world whose corrupted saint is dead (Shop.sells_now). Until then
## his panel does not show it, so these are the table's last rows (tests/test_shop.gd).
const SHOP_AFTER_SAINT: Array[StringName] = [&"ore_silver", &"rune_steady"]
## PROVISIONAL (● R11 "성능 상한" read as no high grade): the grade the shop's graded items (the potions) come in: COMMON
## (ItemDB.Grade.COMMON = 1).
const SHOP_GRADE: int = 1
## PROVISIONAL (● R41 "얻는 길 … 정하지 않았다"): how money is earned: the merchant buys what players gather or make, at these
## prices (money each, any grade). Gathered: the surface's stones and mushrooms, the wild herbs (= the crops' harvest), mined
## rock and ore, logs; made: planks, ingots, potions, the tier-1 gear (an item with durability: SHOP_SELL_WORN_SCALED). He never
## pays as much for a thing as he asks for it, and never more for a made thing than for what it is made of (every recipe and
## repair; tests/test_shop.gd walks them; but for potions stirred in time, STIR_POTIONS), so no chain of buying, crafting and selling makes money. Not bought: tools, seeds,
## placeables, build pieces, holy water, money and the debug-only stone block and herb clump. What he buys is gone (it never
## joins his stock).
const SHOP_BUYS: Dictionary[StringName, int] = {
	&"stone_a": 1, &"stone_b": 1, &"stone_c": 1, &"stone_mossy": 1, &"stone_veined": 1, &"stone_mould": 1,
	&"mushroom_a": 1, &"mushroom_b": 1, &"mushroom_c": 1, &"mushroom_d": 1, &"mushroom_ash": 1,
	&"wild_healing": 2, &"wild_buff": 2, &"wild_poison": 2,
	&"log": 2, &"planks": 1, &"ore_copper": 3, &"ore_iron": 4, &"ingot_copper": 3, &"ingot_iron": 4,
	&"potion_healing": 4, &"potion_buff": 4, &"potion_poison": 4,
	&"sword_t1": 8, &"bow_t1": 6, &"holy_light_t1": 6, &"pickaxe_t1": 8, &"sickle_t1": 6, &"armor_t1": 8, &"hat_t1": 4,
	&"hide_worn": 3, &"hide_fine": 7, &"meat": 2, &"rare_essence": 12,
	&"ore_third": 4,  # ○ 총괄 (docs/design/gear-third.md 7): nothing else is left to do with it after a set
}
## PROVISIONAL (○ docs/design/life.md "4. 벌이의 천장"): the lanes of what he buys, and the money he pays for each in a day by the altar's tier (a tier
## past the last: the last's). One purse for the whole world, full again at dawn (WorldProgress.bought); the thing that reaches the end of it is still
## bought at its price. Every SHOP_BUYS item is in one lane. The names are in the world files (SOLD) and their order is the lanes' numbers: only ever
## added to, at the end.
const SHOP_LANES: Dictionary[StringName, Array] = {
	&"stone": [&"stone_a", &"stone_b", &"stone_c", &"stone_mossy", &"stone_veined", &"stone_mould"],
	&"mushroom": [&"mushroom_a", &"mushroom_b", &"mushroom_c", &"mushroom_d", &"mushroom_ash"],
	&"herb": [&"wild_healing", &"wild_buff", &"wild_poison"],
	&"potion": [&"potion_healing", &"potion_buff", &"potion_poison"],
	&"wood": [&"log", &"planks"],
	&"ore": [&"ore_copper", &"ore_iron", &"ingot_copper", &"ingot_iron",
		&"sword_t1", &"bow_t1", &"holy_light_t1", &"pickaxe_t1", &"sickle_t1", &"armor_t1", &"hat_t1", &"ore_third"],
	&"hunt": [&"hide_worn", &"hide_fine", &"meat", &"rare_essence"],
}
const SHOP_DAY_BUYS: Array[int] = [100, 200, 200, 300]
## PROVISIONAL (○ docs/design/life.md, "세션의 날"): so much more of it for each who plays with the first (four: 175), as the enemies grow (HERETIC_PER_PLAYER_PCT).
const SHOP_DAY_PER_PLAYER_PCT: int = 25
## PROVISIONAL (not in the docs): an item with durability sells for its SHOP_BUYS price times the share of its durability left,
## rounded down (a sword_t1 at 60 / 120 sells for 4); one that comes to 0 (broken, or nearly) is refused (Shop.WHY_WORN_OUT).
## False = a worn item is refused, only a full one sells.
const SHOP_SELL_WORN_SCALED: bool = true
## PROVISIONAL (● R11 "지속 공급이 안 된다"; how the stock comes back is not in the docs): every SHOP_RESTOCK_TICKS of game time
## (simulation ticks the shop counts from the world's start, never the wall clock) every item's stock goes back to its cap.
## One merchant, one stock for the whole world. 0 = never: what is sold is gone for good.
const SHOP_RESTOCK_TICKS: int = 10 * 60 * 60

# --- PROVISIONAL, M8b (the merchant and his shop in sessions) ------------------------------------------------------------
# M8b brings M8a to sessions; the host decides every trade (● game-concept §13). README "임시값" M8b. The other M8b rules reuse
# M8a's values (the merchant's spot and moves, the open panel's reach Config.STATION_REACH_TILES, the restock period).

## PROVISIONAL (not in the docs): the player carrying the altar may still open the shop and trade (true: M8a's offline
## behaviour, kept in sessions; README "M8b 든 사람의 거래"). False: the panel does not open while carrying (Main.open_shop)
## and the host refuses a carrier's BUY / SELL (AltarMove.WHY_CARRYING, SessionHost._blocked_while_carrying).
const SHOP_WHILE_CARRYING: bool = true

# --- PROVISIONAL, M9a (the skill kit: slots and keys, cooldowns, refusals, class resources, the near-cursor ally pick, threat,
# the five identity skills) ----------------------------------------------------------------------------------------------------
# Offline first (M9a, like M5a-M8a); M9c turned them on in sessions too (every member keeps Player.skills_on, every host arena
# Arena.threat_on; the herbalist's healing / buff throw goes to the ally nearest the cursor there too). README "임시값" M9a. ● decided and
# followed as written: real-time, aimed skill shots (gameplay-design §2.1 R12); heals and buffs go to the ally nearest the cursor
# (§2.1 R42; "잡는 반경 같은 숫자는 정하지 않았다"); the hybrid kit of four slots, 1 identity (fixed), 2 weapon (decided by the
# equipped weapon), 3 choice (an unlock pool), 4 signature (fixed, spends the class resource) (§2.2 R42); the slice count "5클래스
# × 고정 2 + 무기군 5 = 15" (identity + signature + one weapon group skill per class: no choice skill in the slice). What each
# skill does is not designed ("각 클래스의 스킬 내용은 층 3에서 정하고"): every skill below is a PROVISIONAL placeholder fitted
# to the ● class roles (game-concept §3: paladin tank, archer low-risk ranged, cleric healer, miner terrain, herbalist buffer).

## PROVISIONAL (● §2.2 R42 slots; the skills are layer 3, not designed; keys ○ §1 "1 2 3 스킬, R 시그니처"): each class's kit,
## one skill id per slot in Skills.Slot order [identity (key 1), weapon (key 2: Config.SKILL_BY_WEAPON decides it, so &"" here),
## choice (key 3: not in the slice, always &""), signature (key R)]. The identity skills are built (SKILLS, M9a), the signatures
## and the weapon skills too (M9b); a key whose skill had no SKILLS row would be refused "not built yet".
const SKILL_KITS: Dictionary[String, Array] = {
	"paladin": [&"taunt", &"", &"", &"guardian_oath"],
	"archer": [&"piercing_arrow", &"", &"", &"arrow_rain"],
	"cleric": [&"heal", &"", &"", &"blessing"],
	"miner": [&"ground_slam", &"", &"", &"rockfall"],
	"herbalist": [&"potion_throw", &"", &"", &"healing_mist"],
}
## PROVISIONAL (● §2.2 R42 "무기 스킬 — 장착 무기가 정함 … 클래스당 무기군 2개, 무기군마다 스킬 1"; the slice has one weapon group
## per class, ○ numbers): the weapon skill of each class weapon (by base item: a tier-1 weapon is its base's). Key 2 is refused
## unless the class weapon is the held hotbar item (M9b: and, with Gear.broken_unusable, not broken). Built in M9b.
const SKILL_BY_WEAPON: Dictionary[StringName, StringName] = {
	&"sword": &"crushing_blow", &"bow": &"fan_shot", &"holy_light": &"holy_burst", &"pickaxe": &"heavy_strike",
	&"sickle": &"sweep",
}
## PROVISIONAL (placeholders, README "M9 스킬 <클래스> <슬롯>"; not in the docs): one table of numbers per built skill. Every row:
## `cooldown` (game ticks, from the tick it lands), `anim` (the body action it plays, RigData.Anim: the slice's own, no new art),
## `impact` (0-based frame of that action on which it lands; a hit before then cuts it off: nothing spent, no cooldown). Then the
## skill's own numbers:
## - taunt (팔라딘 도발, ● R42 names it): every heretic alive within `radius_px` of the paladin's feet with nothing blocking between
##   (not one walking home) is forced onto him for `taunt_ticks` and his threat on it goes to the top (Arena.taunt). 2-3 R73: with the
##   heretic kinds (offline, Arena.kinds_on) it reaches `pull_radius_px` (7 tiles: the crossbow keeps 4-7.5 tiles), so it pulls the ones
##   that keep their distance (TAUNT_PULLS_KEEPERS below).
## - piercing_arrow (아처 꿰뚫는 화살): an arrow along the aim that passes through heretics (each hit once), `damage` each, flying
##   `reach_px` at `speed` px/s; a wall or the shrine stops it.
## - heal (성직자 치유): `heal_hp` to the ally nearest the cursor (● R42) within `range_px` of the cleric (himself too); nobody there
##   or that ally at full HP = refused, nothing spent.
## - ground_slam (광부 땅 울리기): every heretic within `radius_px` of the miner's feet, nothing blocking between, takes `damage`
##   (a hit: staggered by the M4 rule, Config.HERETIC_HURT_INTERRUPTS_ATTACK) and is pushed `push_px` straight away from him
##   (stopped by walls and the light; a heretic mid-swing is pushed too). No world edit.
## - potion_throw (약초사 약제 투척, ● R42 names it; M6's throw): its numbers stay M6's (THROW_*); cooldown 0 = M6's rate (the
##   throw action and the potion it uses); impact = THROW_RELEASE_FRAME.
## M9b, the weapon skills (key 2: the held class weapon decides it, ● §2.2 R42 B; `damage` is the base weapon's: a tier-1 weapon
## lands Config.GEAR_T1_DAMAGE_PCT of it while not broken (Gear.attack_damage, like its basic attack) and every use wears it
## once (Gear.wear_weapon, like an attack); the melee ones hit the standing shrine like a swing):
## - crushing_blow (팔라딘 검 내려치기): a melee arc of `reach_px` / `arc_deg` along the aim, `damage` to every heretic in it with
##   nothing blocking, and each one left alive is stunned for `stun_ticks` (○ §2.4 "기절", SKILL_STUN_CANCELS_ATTACK).
## - fan_shot (아처 활 부채 사격): `arrows` ordinary arrows (each stops at the first heretic, like the bow's) along the aim and
##   `spread_aim` aim codes (of Combat.AIM_STEPS) apart, `damage` each, `reach_px` at `speed` px/s.
## - holy_burst (성직자 성광 폭발): a burst at the cursor point (pulled in to `range_px` of the cleric's feet and to the last point
##   before a wall, Skills.reach_point), `damage` to every heretic whose feet are within `radius_px` of it with nothing blocking
##   between the point and its body point. At once on the impact frame.
## - heavy_strike (광부 곡괭이 내리찍기): a melee arc of `reach_px` / `arc_deg`, `damage`; combat only: it never mines, even
##   aimed at a wall.
## - sweep (약초사 낫 휩쓸기): a wide melee arc of `reach_px` / `arc_deg`, `damage`, and each heretic left alive is slowed by
##   `slow_pct` percent of its walking speed for `slow_ticks` (○ §2.4 herbalist status "둔화"; the slow rule below) and thrown `push_px` from his feet
##   (○ combat.md "휩쓸기의 밀침"; no wall hurts it more, and a hound that has been tripped lies where it is).
## M9b, the signatures (key R: spend the class resource when they land, Config.SKILL_SIGNATURE_COST; not enough then = they fizzle,
## nothing spent, no cooldown):
## - guardian_oath (팔라딘 수호의 맹세, ● game-concept §3 "강공 억제·상쇄"): every player up within `radius_px` of the paladin's
##   feet (himself too) takes `ward_pct` percent less from every hit for `ward_ticks` (SkillState.ward; SKILL_WARD_* below). 8 s: BOSS2 hp_base.
## - arrow_rain (아처 화살비): a volley on the cursor point (Skills.reach_point, `range_px`) that lands `delay_ticks` later (a
##   warning ring shows meanwhile) on every heretic within `radius_px` with nothing blocking: `damage` plus
##   `damage_per_focus_pct` percent of the focus spent (all of it, at least SKILL_SIGNATURE_COST: 30 -> 10, 100 -> 22).
##   PROVISIONAL (○ combat.md "늦게 떨어지는 R"): it and the rockfall come down 0.8 s after the press, as what the key 3 calls down does. At 1.3 s
##   two in three, aimed right at a foe who walks, met nobody. No sooner than SKILL_FALL_TICKS: they are to be seen falling.
## - blessing (성직자 축복): a ring of `radius_px` around the cleric that follows him for `duration_ticks` and heals every player
##   up inside it `heal_hp` every `interval_ticks` (the first an interval after it lands; 8 x 5 = 40). It ends when he is down,
##   dead or gone. Its heals are threat for him (the M9a heal rule) but grow no faith (they would refill what it spent).
## - rockfall (광부 낙석): rocks fall on the cursor point (Skills.reach_point, `range_px`) `delay_ticks` after it lands (a warning
##   ring, then the rocks seen falling): `damage` to every heretic within `radius_px` with nothing blocking, and each one left
##   alive is stunned for `stun_ticks`. No world edit (no rubble, no wall: terrain-changing skills are M12).
## - healing_mist (약초사 회복 안개): a cloud on the cursor point (Skills.reach_point, `range_px` = the throw's) for
##   `duration_ticks` that heals every player up inside `radius_px` of it `heal_hp` every `interval_ticks` (10 x 4 = 40). It
##   spends SKILL_SIGNATURE_COST healing herbs (Config.HERBALIST_MATERIAL_ITEM, any grade).
const SKILLS: Dictionary[StringName, Dictionary] = {
	&"taunt": {"cooldown": 10 * 60, "anim": RigData.Anim.MAGIC, "impact": 2, "radius_px": 64.0, "pull_radius_px": 112.0,
		"taunt_ticks": 4 * 60},
	&"piercing_arrow": {"cooldown": 6 * 60, "anim": RigData.Anim.BOW, "impact": 3, "damage": 13, "reach_px": 240.0,
		"speed": 260.0},
	&"heal": {"cooldown": 5 * 60, "anim": RigData.Anim.MAGIC, "impact": 3, "heal_hp": 25, "range_px": 112.0},
	&"ground_slam": {"cooldown": 8 * 60, "anim": RigData.Anim.PICKAXE, "impact": 3, "radius_px": 40.0, "damage": 8,  # ○ was 6: with the heavy strike and a plain blow 38 of a knife's 40
		"push_px": 16.0},
	&"potion_throw": {"cooldown": 0, "anim": RigData.Anim.THROW, "impact": THROW_RELEASE_FRAME},
	&"crushing_blow": {"cooldown": 8 * 60, "anim": RigData.Anim.SWORD, "impact": 2, "damage": 20, "reach_px": 28.0,
		"arc_deg": 120.0, "stun_ticks": 60},
	&"fan_shot": {"cooldown": 5 * 60, "anim": RigData.Anim.BOW, "impact": 3, "damage": 8, "arrows": 3, "spread_aim": 12,
		"reach_px": 160.0, "speed": 220.0},
	&"holy_burst": {"cooldown": 6 * 60, "anim": RigData.Anim.MAGIC, "impact": 3, "damage": 14, "range_px": 112.0,
		"radius_px": 24.0},
	&"heavy_strike": {"cooldown": 6 * 60, "anim": RigData.Anim.PICKAXE, "impact": 3, "damage": 22, "reach_px": 24.0,
		"arc_deg": 90.0},
	&"sweep": {"cooldown": 6 * 60, "anim": RigData.Anim.SICKLE, "impact": 3, "damage": 18, "reach_px": 26.0, "arc_deg": 240.0,
		"slow_pct": 40, "slow_ticks": 3 * 60, "push_px": 16.0},
	&"guardian_oath": {"cooldown": 20 * 60, "anim": RigData.Anim.MAGIC, "impact": 3, "radius_px": 64.0, "ward_pct": 50,
		"ward_ticks": 8 * 60},
	&"arrow_rain": {"cooldown": 15 * 60, "anim": RigData.Anim.BOW, "impact": 3, "range_px": 160.0, "radius_px": 32.0,
		"delay_ticks": 15, "damage": 6, "damage_per_focus_pct": 16},
	&"blessing": {"cooldown": 20 * 60, "anim": RigData.Anim.MAGIC, "impact": 3, "radius_px": 64.0, "duration_ticks": 4 * 60,
		"interval_ticks": 30, "heal_hp": 5},
	&"rockfall": {"cooldown": 15 * 60, "anim": RigData.Anim.PICKAXE, "impact": 3, "range_px": 128.0, "radius_px": 28.0,
		"delay_ticks": 30, "damage": 24, "stun_ticks": 60},
	&"healing_mist": {"cooldown": 15 * 60, "anim": RigData.Anim.THROW, "impact": THROW_RELEASE_FRAME,
		"range_px": THROW_RANGE_PX, "radius_px": 32.0, "duration_ticks": 5 * 60, "interval_ticks": 30, "heal_hp": 4},
}
## PROVISIONAL (○ docs/design/combat.md §3, slot 3): the skills a class can put into the choice slot, the first one first. Apart from SKILL_KITS
## and SKILLS: which one it is belongs to the player (SkillState.choice). The collection of the world opens them (CHOICE_OPENS), alone and in a
## session (● R124); --test-choice opens them all.
## A saved world keeps the pick by its row's "number" (1 to 3 within its class, 0 = none), not by its place here: once given it never changes.
const CHOICE_SKILLS: Dictionary[String, Array] = {"paladin": [&"bulwark", &"judgement"], "archer": [&"spirit_herd", &"star_rain"],
	"cleric": [&"evening_bell", &"rose_window"], "miner": [&"upheaval", &"bright_vein"], "herbalist": [&"moon_caps", &"night_forest"]}
## ● docs/design/spine.md 3 (R113): with so many rows of his class's page registered in a world its first, second and third choice skill are his there
## (Skills.choices_open). A page has five rows and a class two of these skills so far.
const CHOICE_OPENS: PackedInt32Array = [3, 5, 7]
## Their numbers, SKILLS' way. All of them: the damage takes the best weapon of the class in the bag, costs no meter, meets each foe once a cast;
## a foe left alive is pushed `push_px`, and `stun_ticks` cut off its wind-up (ChoiceCasts).
const CHOICE_ROWS: Dictionary[StringName, Dictionary] = {
	## PROVISIONAL (○ combat.md §3), 팔라딘 심판의 검: on the cursor point (Skills.reach_point) `delay_ticks` after the hand comes down (its ring shows meanwhile);
	## whoever it hits goes for the paladin (`taunt_ticks`).
	&"judgement": {"number": 2, "cooldown": 25 * 60, "anim": RigData.Anim.MAGIC, "impact": 2, "damage": 10, "range_px": 96.0, "radius_px": 36.0,
		"delay_ticks": 30, "push_px": 16.0, "stun_ticks": 20, "taunt_ticks": 4 * 60},
	## PROVISIONAL (○ combat.md §3), 광부 대지 융기: rocks rise along the aim, one every `step_px` out to `reach_px`, `step_ticks` apart, till something stops the
	## line; each hits what stands within `radius_px`, nobody past `reach_px` + CHOICE_PAST_PX. A root is dug out (its kind's dig_damage), a pillar takes one blow. No world edit.
	## The rocks stand `cover_ticks` after the last of them and stop what the heretics and the leaders shoot (no arrow of a player's, and nobody's step).
	&"upheaval": {"number": 1, "cooldown": 25 * 60, "anim": RigData.Anim.PICKAXE, "impact": 3, "damage": 10, "reach_px": 96.0, "radius_px": 14.0,
		"delay_ticks": 1, "step_px": 16.0, "step_ticks": 4, "push_px": 16.0, "stun_ticks": 20, "cover_ticks": 2 * 60},
	## PROVISIONAL (○ combat.md §3), 아처 숲의 영혼들: a herd runs along the aim out to `reach_px`, two `radius_px` wide; whoever it passes is thrown `apart_px` aside,
	## to the side of the line it stood on. It fills no focus and is no arrow (no arrow benefit of the collection), but like one
	## it leaves a rare creature that a snare could take alive (R91), and so does a star.
	&"spirit_herd": {"number": 1, "cooldown": 20 * 60, "anim": RigData.Anim.BOW, "impact": 3, "damage": 12, "reach_px": 128.0, "radius_px": 24.0,
		"delay_ticks": 6, "step_px": 16.0, "step_ticks": 4, "apart_px": 16.0},
	## PROVISIONAL (○ combat.md §3), 약초사 하룻밤 숲: on the cursor point `delay_ticks` after the hand; what is left alive in it drags roots about (`slow_pct` for
	## `slow_ticks`; a leader's are its own shorter ones, BossFight.slow).
	&"night_forest": {"number": 2, "cooldown": 25 * 60, "anim": RigData.Anim.THROW, "impact": THROW_RELEASE_FRAME, "damage": 10, "range_px": 96.0,
		"radius_px": 40.0, "delay_ticks": 30, "stun_ticks": 20, "slow_pct": 70, "slow_ticks": 4 * 60},
	## PROVISIONAL (○ combat.md §3), 팔라딘 빛의 성벽: a ring of shields where he stood: for `delay_ticks` no arrow, spit or fire bolt from outside comes in (a flask
	## does, from above); then it is flung out at the foes in it. No blow, breath or charge is stopped by it.
	&"bulwark": {"number": 1, "cooldown": 25 * 60, "anim": RigData.Anim.MAGIC, "impact": 2, "damage": 10, "radius_px": 48.0, "delay_ticks": 3 * 60,
		"push_px": 24.0},
	## PROVISIONAL (○ combat.md §3), 아처 별비: a star for each of the last `most` foes his own hits met in `marks_ticks`, within `range_px` and in sight, `step_ticks`
	## apart; each falls on its foe wherever that walked, and on nobody else. With none marked nothing is spent.
	&"star_rain": {"number": 2, "cooldown": 20 * 60, "anim": RigData.Anim.BOW, "impact": 3, "damage": 12, "range_px": 160.0, "radius_px": 0.0,
		"marks_ticks": 5 * 60, "most": 6, "delay_ticks": 36, "step_ticks": 5, "stun_ticks": 20},
	## PROVISIONAL (○ combat.md §3), 인도자 저녁 종: `tolls` blows where he stood, `step_ticks` apart, each on everyone; fires and pools in it go out.
	&"evening_bell": {"number": 1, "cooldown": 25 * 60, "anim": RigData.Anim.MAGIC, "impact": 2, "damage": 4, "radius_px": 80.0, "delay_ticks": 30,
		"step_ticks": 60, "tolls": 3, "push_px": 8.0},
	## PROVISIONAL (○ combat.md §3), 인도자 장미창: light on the cursor point heals who stands in it `heal_hp` every `heal_every` for `delay_ticks` (no faith for
	## it), then strikes the foes in it and gets `raises` of those down in it up, as F does (● R116; ○ how: "사람이 고를 것" 8).
	&"rose_window": {"number": 2, "cooldown": 25 * 60, "anim": RigData.Anim.MAGIC, "impact": 2, "damage": 12, "range_px": 112.0, "radius_px": 40.0,
		"delay_ticks": 3 * 60, "heal_hp": 3, "heal_every": 30, "stun_ticks": 20, "raises": 1},
	## PROVISIONAL (○ combat.md §3), 광부 빛나는 광맥: around him; each heretic or leader it meets gives `endurance`, `endurance_max` at most.
	&"bright_vein": {"number": 2, "cooldown": 25 * 60, "anim": RigData.Anim.PICKAXE, "impact": 3, "damage": 10, "radius_px": 64.0, "delay_ticks": 18,
		"endurance": 6, "endurance_max": 30},
	## PROVISIONAL (○ combat.md §3), 약초사 달버섯: no blow: the poison bottle's poison (`damage` a tick, no weapon's share) on whoever stands in it, and a praying
	## priest is hushed (`hush_ticks`).
	&"moon_caps": {"number": 1, "cooldown": 30 * 60, "anim": RigData.Anim.THROW, "impact": THROW_RELEASE_FRAME, "damage": 2, "range_px": 96.0,
		"radius_px": 48.0, "delay_ticks": 24, "poison_ticks": 5 * 60, "poison_boss_ticks": 10 * 60, "hush_ticks": 20},
}
## PROVISIONAL (IMPL): how long a cast of slot 3 stays in the arena after its last blow, for the picture to end.
const CHOICE_SHOW_TICKS: int = 105
## PROVISIONAL (IMPL): and how long one whose rocks gave cover stays after that is over, for them to sink and
## their dust to settle (0.9 s).
const CHOICE_SINK_TICKS: int = 56
## PROVISIONAL (IMPL): one that runs in a line meets nobody whose feet are farther along it than its `reach_px` (what its card says) and this.
const CHOICE_PAST_PX: float = 8.0
## PROVISIONAL (○ gameplay-design §2.4 "군중 제어: 팔라딘(도발·기절·밀치기)"; how a stun works is not in the docs): a stunned
## heretic does nothing for its stun (no walking, no new attack, its attack cooldown waits; a hit on it adds no stagger on top);
## a stun that lands during its attack's wind-up or swing cancels that attack (no knife; the attack cooldown follows, as after a
## swing) when this is on. A second stun keeps the longer time. Its taunt, poison and slow run on meanwhile. Off: the attack is
## not cancelled but paused with the heretic (its wind-up counts on after the stun, so its knife lands that much later; it shows
## its hurt pose meanwhile, the knife still out).
const SKILL_STUN_CANCELS_ATTACK: bool = true
# PROVISIONAL (○ §2.4 "상태이상: 약초사 담당. 중독·둔화·취약·출혈"; the slow's rule is not in the docs): a slowed heretic walks
# (chasing and going home) at (100 - slow) percent of Config.HERETIC_SPEED; its attacks are not slowed. A stronger
# slow holds for its own time, then a weaker one for what is left of its own (Slow, combat/slow.gd). Only heretics are slowed (no
# friendly fire); a death or the map emptying ends it (no constant of its own: Arena.slow_heretic, README "M9b 둔화").

## PROVISIONAL (● game-concept §3 paladin "강공 억제·상쇄"; how is not in the docs): a warded player takes ward percent less from a
## hit (Player.take_hit: after the armour, rounded down, never below SKILL_WARD_MIN_DAMAGE). Poison ticks are not hits (not
## warded). A second ward keeps the stronger percent and the longer time; a death ends it.
const SKILL_WARD_MIN_DAMAGE: int = 1
## PROVISIONAL (● §2.1 R42 "커서에서 가장 가까운 아군이 받는다 … 잡는 반경 같은 숫자는 정하지 않았다"): a single-target heal or buff
## (the cleric's heal, the herbalist's healing or buff throw) goes to the ally (up, not down or dead, the caster too) whose body's
## middle (Combat.body_centre: the figure the player points at, half Config.BODY_HIT_HEIGHT_PX above the feet; M9 review: the feet
## before) is nearest the cursor point, within this many px of the cursor (2.5 tiles) and whose feet are within the skill's range
## of the caster's (Skills.pick_ally; ties: the lower player slot, offline the local player first). No line-of-sight check.
## Nobody = refused, nothing spent. The area heals and buffs (oath, blessing, mist) reach everyone in their area (README).
const SKILL_GRAB_RADIUS_PX: float = 40.0
## PROVISIONAL (M9 review, sessions; not in the docs): a SKILL / THROW carries the ally its sender's machine picked (the gold ring,
## from the players as drawn there: others a buffer and the one-way lag behind). The host takes that ally while it is up on the
## caster's map, within the skill's range of the caster (host positions) and within SKILL_GRAB_RADIUS_PX plus this many px of the
## cursor (what a walk covers in about a third of a second: the drawing buffer and a round trip); else the host picks by its own
## positions (Skills.prepare `hint`).
const SKILL_PICK_LAG_PX: float = 24.0
## PROVISIONAL (○ §2.2 class resources "신념 / 집중 / 신앙 / 지구력 / 재료"; caps and rates are not in the docs; README "M9a 자원"): each
## meter's cap (0 = no meter: the herbalist's material is items), what the signature spends (M9b; the archer's is the least it
## needs and it spends all of its focus, the task's "화살비 … 소모한 집중에 비례"; the herbalist's is that many healing herbs), and
## whether a meter is lost on death (the cooldowns run on: the game clock).
const SKILL_RESOURCE_CAP: Dictionary[String, int] = {"paladin": 100, "archer": 100, "cleric": 100, "miner": 100, "herbalist": 0}
const SKILL_SIGNATURE_COST: Dictionary[String, int] = {"paladin": 50, "archer": 30, "cleric": 50, "miner": 40, "herbalist": 3}
const SKILL_RESOURCE_LOST_ON_DEATH: bool = true
## PROVISIONAL (○ §2.2 "팔라딘: 신념 (피해를 받거나 막을수록 쌓임)"; no block exists in the slice: the right-click "방패 들기" of ○ §1 is not
## built): conviction gained per HP of damage the paladin takes (a knife hit after armour, a poison tick), and once he has taken
## none for PALADIN_CONVICTION_DECAY_DELAY_TICKS it fades 1 every PALADIN_CONVICTION_DECAY_TICKS ("out of combat").
const PALADIN_CONVICTION_PER_HP: int = 1
## PROVISIONAL (docs/design/combat.md §2, the meters fill in a fight too): conviction per foe a taunt pulls, and the most one taunt gives.
## With nobody hitting him it is gone again before the next taunt (the fading below): a taunt pays for a fight, not for standing about.
const PALADIN_CONVICTION_PER_TAUNTED: int = 3
const PALADIN_CONVICTION_TAUNT_MAX: int = 15
const PALADIN_CONVICTION_DECAY_DELAY_TICKS: int = 5 * 60
const PALADIN_CONVICTION_DECAY_TICKS: int = 30
## PROVISIONAL (○ §2.2 "아처: 집중 (정지 상태에서 쌓임)", §2.5 "정지 시 집중이 쌓이고 이동하면 빠진다"): focus +1 every
## ARCHER_FOCUS_GAIN_TICKS standing (alive, not walking; an action played standing counts: 0 -> 100 in 10 s), -1 every
## ARCHER_FOCUS_DRAIN_TICKS walking (100 -> 0 in about 3.3 s). A dash counts as standing (Player.on_foot; ○ combat.md): with it draining, who
## dashed out of everything had no arrow rain left before a leader.
const ARCHER_FOCUS_GAIN_TICKS: int = 6
const ARCHER_FOCUS_DRAIN_TICKS: int = 2
## PROVISIONAL (○ §2.2 "성직자: 신앙 (기도·성물·봉헌으로 쌓임)"; prayer is M10, relics and offerings are not in the slice): in M9a faith
## grows with the HP the cleric's skills heal, this much per HP (the heal). No fading. M10a: the group prayer spends it
## (Config.PRAYER_FAITH_COST, ● R45 "성직자의 신앙을 쓴다", game-concept §9.4 "기도에 소모") and adds none (○ gameplay-design §2.2 lists
## prayer among what grows it: the two read differently, README "M10a 신앙" asks the human).
const CLERIC_FAITH_PER_HP: int = 1
## PROVISIONAL (docs/design/combat.md §2): faith per foe a holy burst hits, and the most one burst gives.
const CLERIC_FAITH_PER_BURST_HIT: int = 3
const CLERIC_FAITH_BURST_MAX: int = 9
## PROVISIONAL (R83, the human picked the 12-11 report's together-4): a cleric starts (Player.setup: a game, a join) with this much faith, one
## prayer's worth, so the first party can pray at once. Death still empties it (SKILL_RESOURCE_LOST_ON_DEATH).
const CLERIC_START_FAITH: int = 30
## PROVISIONAL (○ §2.2 "광부: 지구력 (채굴로 쌓임 → 전투에서 지형 스킬로 씀)"): endurance per block the miner breaks mining (a 3x3 swing that
## breaks nine gives nine times this). No fading.
const MINER_ENDURANCE_PER_BLOCK: int = 4
## PROVISIONAL (docs/design/combat.md §2): endurance per swing of the pickaxe (its basic attack, the heavy strike) that hits a foe, however
## many it hits. Without it a miner who fights without mining never has a rockfall.
const MINER_ENDURANCE_PER_BLOW: int = 2
## PROVISIONAL (○ §2.2 "약초사: 재료 (채집한 약초·독을 소모)"): the herbalist's material is the healing herb in his inventory (wild or
## harvested: the same item, any grade); the HUD shows it as pips, his signature spends SKILL_SIGNATURE_COST of them.
const HERBALIST_MATERIAL_ITEM: StringName = &"wild_healing"
## PROVISIONAL (○ gameplay-design §2.3 "위협 수치가 가장 높은 대상을 공격 … 피해량에 비례 … 힐은 위협을 넓게 조금씩"; README "M9a 위협"): a
## heretic keeps a threat per player (Arena, host-only state: offline in M9a, the host's arenas since M9c). Damage adds THREAT_PER_DAMAGE per HP it loses
## (weapon hits, skills, poison ticks: the thrower's); a heal adds THREAT_HEAL_PCT percent of the HP healed (at least 1) to
## every heretic engaged with (has a target) a player within THREAT_HEAL_REACH_PX of the healed ally; the taunt puts the
## paladin TAUNT_THREAT_MARGIN above the top. It goes after the valid target (the M4 rules: up, in sight, outside the light)
## with the highest threat (ties: the nearer); with no threat on any valid target, the nearest (M4). A heretic that loses its
## target (no valid one left), walks home or whose map empties forgets its threat (THREAT_FORGOTTEN_WITH_TARGET; false = it
## keeps it until it dies).
const THREAT_PER_DAMAGE: int = 1
const THREAT_HEAL_PCT: int = 50
const THREAT_HEAL_REACH_PX: float = 96.0
## PROVISIONAL (docs/design/combat.md §5): 60 = the largest HP of an ordinary kind up to dungeon 2, so a taunted one looks at the paladin until it
## dies; an elite or a leader may turn away and is taunted again.
const TAUNT_THREAT_MARGIN: int = 60
## PROVISIONAL (docs/design/combat.md §5; ● gameplay-design §3.0 "팔라딘 부재 시 광부·시프가 어그로를 잡되 약하게"): the threat of a point of damage by
## its dealer's class, in percent of THREAT_PER_DAMAGE (a class left out: 100; the miner's too while a paladin stands on the map). A pillar's debris is no threat (BossFight.hit `whole`): 12% of
## the leader's HP at once would keep it on the miner for half a minute.
const THREAT_CLASS_PCT: Dictionary[String, int] = {"paladin": 200, "miner": 150}
const THREAT_FORGOTTEN_WITH_TARGET: bool = true

# --- PROVISIONAL, M10a (the group prayer at the altar, meditation, zeal; offline first) -----------------------------------
# ● decided (R45, game-concept §9.3·§9.4, gameplay-design §3.6), followed as written: a cleric starts the prayer with F at the altar;
# the players inside the circle round the altar join with one F (no holding); turns go round the participants and the one whose
# turn it is enters the shown direction with W A S D in time (they do not move while praying); the turns are fixed whatever the
# head count; one turn = one of the altar's 3x3 lamps (success lights it, failure flickers it out); the lamps lit at the end and
# the head count (with a cap) set the effect, which never goes below a floor (no debuff, a failure never cancels); a participant
# hit or quitting leaves alone, the cleric hit or quitting stops it all; no start in combat; the effect is timed and a death
# removes it; no new prayer while the effect lasts; it costs the cleric's faith; the slice's one prayer is zeal (attack); with
# no cleric or alone anyone meditates at the altar (short, no turns) for a small buff. Every number and open rule below is ○ or
# not in the docs (README "임시값" M10a). M10b brings it to sessions (the host decides; protocol v12, the M10b block below).

## PROVISIONAL (● R45 "제단 둘레 원 안의 사람"; its size is not in the docs): the prayer circle = feet within this many px of the
## altar's centre (4 tiles: the 3x3 footprint's half and 2.5 tiles around; everyone who can aim at an altar tile stands in it).
## Starting, joining and meditating need it.
const PRAYER_CIRCLE_RADIUS_PX: float = 64.0
## PROVISIONAL (● R45 "F로 시작 … F를 한 번 눌러 참여"; tap and hold are not in the docs, README "M10a F"): an F press released within
## this many ticks that nothing else took (a pick up, the shop, a chest, a door, a way down, the paladin's channel) is a prayer tap:
## it starts the prayer (a cleric with someone else in the circle), joins it (the gather), leaves it (a participant) or meditates.
## Held longer it is no tap (holding F still lifts the altar after ALTAR_PICKUP_HOLD_TICKS, M5b).
const PRAYER_TAP_MAX_TICKS: int = 20
## PROVISIONAL (○ R45; when joining is open is not in the docs, README "M10a 모이기"; R82 together-9, 사람이 정함: 3 s -> 6 s): after the
## cleric starts, the gather lasts this long; joining is open only then (the turns begin after it; no one joins mid-way).
const PRAYER_GATHER_TICKS: int = 6 * 60
## R82 (together-9, 사람이 정함): the gather ends at once when everyone up in the circle has joined (Prayer.all_joined), with enough of them.
const PRAYER_GATHER_EARLY: bool = true
## PROVISIONAL (● R45 "차례 수는 인원과 상관없이 고정이다 (○ 9 = 등잔 9개)"): the turns of a prayer, one per lamp.
const PRAYER_TURNS: int = 9
## PROVISIONAL (○ R45 "입력 시간 … 1.5초 안팎", the window an answer counts in) and the pause after it (not in the docs) before the next
## turn opens: every turn lasts the same (window + gap), so the prayer lasts gather + 9 x 2 s = 21 s (○ R45 "15~30초").
const PRAYER_ANSWER_WINDOW_TICKS: int = 90
const PRAYER_TURN_GAP_TICKS: int = 30
## PROVISIONAL (not in the docs, README "M10a 방향"): the nine directions are drawn at the start from a seeded generator (the world seed
## and the prayers so far), no direction more than this many times in a row.
const PRAYER_MAX_SAME_RUN: int = 2
## PROVISIONAL (○ R45 "게임 시간 5분"): how long a prayer's zeal lasts (game ticks, down too; a death ends it).
const PRAYER_ZEAL_TICKS: int = 5 * 60 * 60
## PROVISIONAL (● R45 the answers move it above or below a base, the head count adds with a cap, never a debuff; the numbers are
## ○, README "M10a 열정 크기"): zeal % = BASE + (lamps lit - PAR) x PER_LAMP + min((participants - 1) x PER_MEMBER, MEMBER_CAP), never
## below FLOOR. 0 lamps alone = 5, par alone = 15, 9 lamps with 5 or more = 31.
const PRAYER_ZEAL_BASE_PCT: int = 15
const PRAYER_ZEAL_PAR_LAMPS: int = 5
const PRAYER_ZEAL_PER_LAMP_PCT: int = 2
const PRAYER_ZEAL_PER_MEMBER_PCT: int = 2
const PRAYER_ZEAL_MEMBER_CAP_PCT: int = 8
const PRAYER_ZEAL_FLOOR_PCT: int = 5
## PROVISIONAL (● R45 "성직자의 신앙을 쓴다 (○ 양)"; when is not in the docs, README "M10a 신앙"): the faith a prayer costs. Checked at the
## start, spent when it completes (a prayer stopped spends nothing, like M9's "끊기면 아무것도 쓰지 않음"); too little then = it gives
## nothing.
const PRAYER_FAITH_COST: int = 30
## PROVISIONAL (● R45 "전투 중에는 시작할 수 없다"; what combat is is not in the docs, README "M10a 전투 중"): combat = the starter took
## damage within COMBAT_HURT_TICKS, or a live heretic engaged with someone (a target, or watching the light's edge) stands within
## COMBAT_REACH_PX of the light's rim, whatever the altar's tier (7 tiles + 5 at the first). Meditation follows the same rule.
const PRAYER_COMBAT_HURT_TICKS: int = 5 * 60
const PRAYER_COMBAT_REACH_PX: float = 5.0 * TILE
## PROVISIONAL (● R45 "효과가 남은 동안은 다시 기도할 수 없다"; who blocks is ○, README "M10a 효과가 남은 동안"): a cleric who still has
## zeal may not start a prayer, a player who still has it may not join one or meditate. M10-fix: a meditation's zeal blocks only a
## new meditation, not a prayer (MEDITATION_ZEAL_BLOCKS_PRAYER).
const PRAYER_ZEAL_BLOCKS: bool = true
## PROVISIONAL (● R45 / gameplay-design §3.0 "누구나 제단에서 짧은 묵상 → 소형 버프"; the numbers are not in the docs, README "M10a 묵상"):
## anyone's tap in the circle with no prayer under way (a cleric's when no other living player stands in the circle; M10-fix: no
## other who could join, PRAYER_COMPANY_MUST_BE_ABLE_TO_JOIN; and a cleric whose gather ends alone, PRAYER_MIN_PARTICIPANTS) meditates:
## standing MEDITATE_TICKS (moving, a dash, an action or a hit breaks it, nothing given), then zeal MEDITATE_ZEAL_PCT for
## MEDITATE_ZEAL_TICKS. No faith, no turns. A prayer starting at the altar breaks every meditation there.
const MEDITATE_TICKS: int = 3 * 60
const MEDITATE_ZEAL_PCT: int = 5
const MEDITATE_ZEAL_TICKS: int = 5 * 60 * 60  # docs/design/combat.md §4: 2 minutes ran out in the middle of a boss fought alone
## PROVISIONAL (● R45 "참여자는 피해가 늘어난다"; which damage counts is ○, README "M10a 열정이 세는 피해"): zeal raises every hit a player's
## weapon (basic attacks: melee arcs, arrows, holy light; on heretics and the heretic shrine) and damaging skill lands (the piercing
## arrow, the ground slam, the crushing blow, the fan shot, the holy burst, the heavy strike, the sweep, the arrow rain, the
## rockfall), set when it leaves the hand (a shot or a strike keeps it); a thrown poison's ticks do not count (an effect, not a
## hit: ZEAL_COUNTS_POISON). A hit gains damage x zeal %, rounded, at least ZEAL_MIN_BONUS.
const ZEAL_COUNTS_POISON: bool = false
const ZEAL_MIN_BONUS: int = 1

# --- PROVISIONAL, M10b (the prayer in sessions: the host decides) ---------------------------------------------------------
## PROVISIONAL (● R45 "입력 시간은 호스트 왕복을 견딜 만큼 넉넉하게 … 반응 속도가 아니라 주의를 본다"; how the host judges is not in the docs,
## README "M10b 답 판정"): the host takes a participant's ANSWER (tagged with its prayer and turn) up to this many ticks after the
## window (PRAYER_ANSWER_WINDOW_TICKS) closed on the host's clock, so an answer pressed at the end of the window its machine shows
## (from the moment the turn's event arrived there) survives the turn's way down and the answer's way up (0.5 s: a 120 ms round
## trip with 5 % loss measured 9 ticks past the window, README "측정" M10b. M10-fix: a turn's event lost once comes again an ENet
## resend later (about a round trip and a margin), which the client's window starts late by: the 30 ticks hold a round trip of
## about 450 ms with nothing lost on the way down, about 200 ms with one resend; README "M10b 답 판정"). Every turn of a session's
## prayer lasts that much longer (window + this + PRAYER_TURN_GAP_TICKS = 2.5 s, the prayer 25.5 s: ○ R45 "15~30초"). An answer to a turn whose result went out, to a
## turn not open yet or to another's turn is refused. Offline it is 0 (no lag).
const PRAYER_ANSWER_LAG_TICKS: int = 30
## PROVISIONAL (not in the docs; offline M10a's "기도 중 거부" brought to the host, README "M10b 기도 중 요청"): while a member prays the
## host refuses every request of its but PRAY (it leaves), ANSWER and SELECT (`praying`): a use, a throw, a skill, a pick up, a
## trade, a craft, a way down, the altar. The frame still does not move it (Player.step_frame).
const PRAYER_REFUSES_REQUESTS: bool = true

# --- PROVISIONAL, M10-fix (the review of M10a/b: who is alone, whose zeal blocks, joining under lag) -------------------------
## PROVISIONAL (● R45 "성직자가 없거나 혼자일 때 … 묵상"; what "alone" is is ○, README "M10 검토 혼자"): a cleric's tap starts a prayer only
## when another player who could join stands up in the circle; one whose prayer's zeal still lasts (it may not join) is no company,
## so with only such players around the cleric meditates. False = anyone up in the circle is company (M10a).
const PRAYER_COMPANY_MUST_BE_ABLE_TO_JOIN: bool = true
## PROVISIONAL (● R45 "혼자일 때 → 묵상"; not in the docs, README "M10 검토 혼자 남은 모이기"): a gather that ends with fewer participants
## than this (the cleric alone: nobody joined, or all who did left) is no prayer: it stops (`nobody joined`: nothing given, no faith
## spent) and the cleric meditates instead (when he may). A prayer that loses its others during the turns goes on (● R45).
const PRAYER_MIN_PARTICIPANTS: int = 2
## PROVISIONAL (● R45 "효과가 남은 동안은 다시 기도할 수 없다"; whose zeal blocks is ○, README "M10 검토 묵상의 열정"): false = a meditation's
## small zeal does not block starting or joining a group prayer (only a prayer's zeal does, PRAYER_ZEAL_BLOCKS), so the fallback never
## locks the main rite out; any zeal still blocks a new meditation; a prayer's zeal ending over a meditation's makes it a prayer's.
const MEDITATION_ZEAL_BLOCKS_PRAYER: bool = false
## PROVISIONAL (not in the docs; the joining side of "M10b 답 판정", README "M10 검토 늦은 참여"): the host still takes a join that arrives
## within this many ticks of the turns' start (turn 0 open; not one who left this prayer): a client sees the gather end one way late
## and its tap arrives one way later. Offline 0 (no lag). The joiner goes to the end of the turn order (turn 0 is the cleric's).
const PRAYER_JOIN_LAG_TICKS: int = 30

# --- PROVISIONAL, M11a (hunting: the creatures, the hides and the meat; offline first) --------------------------------------
# Offline first (M11a, like M5a-M10a; M11c: a session's are the host's, the same table). README "임시값" M11a. ● decided and followed as written:
# anyone hunts, the hide is damaged and the yield low, no capture; the archer alone gets the whole hide (gameplay-design §3.0 R11
# archer row, §3.4); the merchant's substitute is 일반 가죽·고기 (§3.0 R11). Every creature, name and number below is a placeholder.

## PROVISIONAL (○ / not in the docs: game-concept §12 "컬렉션은 아처 구역 1개, 항목 5~10개", §3 "희귀 생물 포획·사냥"; names are placeholders,
## README "M11a 생물 표"): every creature kind, in spawn order. `rare`: lives only in the rare zone (M11b).
## `tier`: comes by itself from this altar tier on (docs/design/life.md 2, ○: the stag and the owl with the second dungeon's way, so an archer has
## somebody new to go for then). Till then CREATURE_STAND_IN has its place in the zone, which is as full as ever (Creatures.comes_as).
## `hp`; `walk_speed` (wandering, px/s, below Config.WALK_SPEED) and `flee_speed` (a burst above it, so a player on foot falls
## behind for `flee_ticks`, then the creature stops and rests `rest_ticks`, when walking catches it: the bow's reach is the natural
## way, melee the slower one, the ● common tier); `alert_px` (it bolts from a player up within this, feet to feet, wandering or
## idle; a hit makes it bolt at once, resting too); `wander_px` (how far from home it wanders); `cap` (alive at once) and
## `respawn_ticks` (game clock, from the death); `hit_radius_px` and `hit_height_px` (the drawn figure's box a shot must be
## inside, Combat.shot_hits_body's rule at its size; M11a's rule, R85 (사람이 정함) re-measured on the f02 sheets): the height is the kind's tallest picture, CreatureView.height_of, the width half
## its south standing picture + 1 px, no more than its widest standing picture + 2 px, README "M11 생물 그림"; the snare's
## click, Capture.target_at, and the gold ring go by the same box); `drops_hunter` and `drops_other` ([item, count] rows by the killing blow's class: ● the archer's whole hide,
## everyone else's damaged one and fewer, no dice).
const CREATURES: Dictionary[StringName, Dictionary] = {
	&"hare": {"rare": false, "tier": 0, "hp": 10, "walk_speed": 28.0, "flee_speed": 112.0, "flee_ticks": 80, "rest_ticks": 120,
		"alert_px": 72.0, "wander_px": 64.0, "cap": 6, "respawn_ticks": 3 * 60 * 60, "hit_radius_px": 7.0, "hit_height_px": 16.0,
		"drops_hunter": [[&"hide_fine", 1], [&"meat", 1]], "drops_other": [[&"hide_worn", 1]]},
	&"deer": {"rare": false, "tier": 0, "hp": 30, "walk_speed": 24.0, "flee_speed": 96.0, "flee_ticks": 90, "rest_ticks": 120,
		"alert_px": 64.0, "wander_px": 96.0, "cap": 4, "respawn_ticks": 5 * 60 * 60, "hit_radius_px": 8.0, "hit_height_px": 23.0,
		"drops_hunter": [[&"hide_fine", 2], [&"meat", 2]], "drops_other": [[&"hide_worn", 1], [&"meat", 1]]},
	&"lamp_fox": {"rare": true, "tier": 0, "hp": 55, "walk_speed": 30.0, "flee_speed": 124.0, "flee_ticks": 90, "rest_ticks": 100,
		"alert_px": 96.0, "wander_px": 48.0, "cap": 1, "respawn_ticks": 8 * 60 * 60, "hit_radius_px": 9.0, "hit_height_px": 20.0,
		"drops_hunter": [[&"hide_fine", 2], [&"meat", 1]], "drops_other": []},
	&"silver_stag": {"rare": true, "tier": 1, "hp": 56, "walk_speed": 26.0, "flee_speed": 112.0, "flee_ticks": 100, "rest_ticks": 100,
		"alert_px": 88.0, "wander_px": 64.0, "cap": 1, "respawn_ticks": 10 * 60 * 60, "hit_radius_px": 10.0, "hit_height_px": 31.0,
		"drops_hunter": [[&"hide_fine", 3], [&"meat", 2]], "drops_other": []},
	&"ash_owl": {"rare": true, "tier": 1, "hp": 55, "walk_speed": 28.0, "flee_speed": 128.0, "flee_ticks": 80, "rest_ticks": 110,
		"alert_px": 104.0, "wander_px": 48.0, "cap": 1, "respawn_ticks": 8 * 60 * 60, "hit_radius_px": 7.0, "hit_height_px": 16.0,
		"drops_hunter": [[&"hide_fine", 1], [&"meat", 1]], "drops_other": []},
}
## Who has the place of a rare kind that does not come yet. PROVISIONAL: once it does come, one that stood in for it gives up its place as soon as
## everybody is this far from it (px). From by the altar that is at once in every world (the nearest fox was 376 off in 40 seeds of either village), so
## the kinds are there by the morning the farmer tells of them; an old map's picture reaches 275, a new one's farther to the north alone.
const CREATURE_STAND_IN: StringName = &"lamp_fox"
const CREATURE_GIVES_WAY_PX: float = 320.0
## PROVISIONAL (not in the docs): an unalarmed creature stands between these many ticks (drawn from its own stream), then walks to a
## spot within its wander_px of home (a spot it may not stand on: it stands on). A dead one lies this long, then is gone (the drop
## is on the ground from the killing blow).
const CREATURE_IDLE_TICKS_MIN: int = 90
const CREATURE_IDLE_TICKS_MAX: int = 300
const CREATURE_CORPSE_TICKS: int = 45
## PROVISIONAL (not in the docs): where a creature may be put down: grass on the surface (no soil, ash or fixture under it; no doorway)
## at least CREATURE_SPAWN_LIGHT_CLEARANCE_TILES beyond the safe radius, CREATURE_SPAWN_ASH_CLEARANCE_TILES (Chebyshev) from every
## corrupted tile, CREATURE_SPAWN_EDGE_TILES from the map's edge and (respawns; the world's start has no player yet)
## CREATURE_SPAWN_MIN_PLAYER_PX from every player. Walking it keeps out of the light and off corrupted tiles (Creatures.can_walk).
const CREATURE_SPAWN_LIGHT_CLEARANCE_TILES: int = 5
const CREATURE_SPAWN_ASH_CLEARANCE_TILES: int = 3
const CREATURE_SPAWN_EDGE_TILES: int = 2
const CREATURE_SPAWN_MIN_PLAYER_PX: float = 160.0
## PROVISIONAL (not in the docs; the ● R11 "수율 낮음" gives no number): what eating one meat heals (left click through the M6 drink path:
## Config.DRINK_ANIM, DRINK_EFFECT_FRAME; refused at full HP like a healing potion, Config.DRINK_AT_FULL_HP). Well below the common
## healing potion (Config.POTION_HEAL_HP).
const MEAT_HEAL_HP: int = 12
## PROVISIONAL (docs/design/life.md "요리와 사육", ○; items/meal.gd): the three dishes, made at the workbench by anyone (STATION_RECIPES' form; the herb
## of any grade, a common one first). None is eaten while a foe that is after somebody is within MEAL_FOE_TILES (three roasts eaten between the leader's
## blows did over half of what three potions do: measured 12-30). The wait is the altar's own (ALTAR_REGEN_DELAY_TICKS): none is eaten so soon after a
## loss of HP either, and the soup rests for as long. A soup is not eaten over another that has more than SOUP_AGAIN_TICKS left. The merchant neither sells nor buys them.
const FOOD_RECIPES: Array = [
	["workbench", &"roast_meat", 1, [[&"meat", 1], [&"wild_healing", 1]]],
	["workbench", &"mushroom_soup", 1, [[MUSHROOMS, 2], [&"meat", 1]]],
	["workbench", &"pot_stew", 1, [[MUSHROOMS, 4], [&"meat", 2], [&"wild_healing", 2]]],
]
## Any of them does. Not the corrupted land's (&"mushroom_ash"): what grew there heals nobody.
const MUSHROOMS: Array = [&"mushroom_a", &"mushroom_b", &"mushroom_c", &"mushroom_d"]
const MEAL_WAIT_TICKS: int = 5 * 60
const MEAL_FOE_TILES: int = 10
const ROAST_HEAL_HP: int = 20
const ROAST_TICKS: int = 10 * 60
const SOUP_TICKS: int = 10 * 60 * 60
const SOUP_EVERY_TICKS: int = 4 * 60
const SOUP_AGAIN_TICKS: int = 5 * 60 * 60
const STEW_RADIUS_TILES: int = 6
const STEW_RADIUS_PX: float = STEW_RADIUS_TILES * TILE
## PROVISIONAL (M11 creature art, not in the docs; README "M11 생물 그림 달아날 때 걸음"): a fleeing creature steps its six walk frames this
## many ticks each (wandering: CreatureSim.WALK_FRAME_TICKS 7, the heretic's). It runs about four times its walking speed (112 px/s against
## 28 for the hare), so at 7 ticks a frame its legs would slide; at 4 one cycle is 0.4 s, about a body length a stride for the deer.
## A picture only: nothing in the simulation, the hashes or on the wire reads it (a client has the state from the batch).
const CREATURE_FLEE_FRAME_TICKS: int = 4

# --- PROVISIONAL, M11b (the rare zone, capture, the collection, the rare material and gear; offline first) ------------------
# Offline first (M11b, like M5a-M10a; M11c: a session's is the host's, the same tables). README "임시값" M11b. ● decided and followed as written: the
# collection is the world's (월드마다 독립; game-concept §4), its units are 자원 / 생물 / 업적, its benefits go to a class / all classes / the
# world, 희귀 생물 포획·사냥은 아처만, a rare collectible's material is required for a specific piece of gear. Every number, name and rule
# below is ○ or not in the docs: gameplay-design §3.4 ○ (capture: the archer's snare, HP low enough, register), §3.5 ○ (first
# acquire), game-concept §12 "항목 5~10개".

## PROVISIONAL (game-concept §12 "컬렉션은 아처 구역 1개"; size and distance are not in the docs): the one rare zone, a disc on the surface
## chosen from the world seed (RareZone.place): radius in tiles; its middle at least RARE_ZONE_MIN_ALTAR_TILES from the altar's;
## RARE_ZONE_EDGE_TILES of map outside the disc; no corrupted tile in the disc's bounding square grown by RARE_ZONE_ASH_CLEARANCE_TILES; at
## least RARE_ZONE_MIN_OPEN_PCT of its tiles grass a player can stand on. No tile changes: the zone is a place in the world's state
## and a picture.
const RARE_ZONE_RADIUS_TILES: int = 9
const RARE_ZONE_MIN_ALTAR_TILES: int = 30
const RARE_ZONE_EDGE_TILES: int = 2
const RARE_ZONE_ASH_CLEARANCE_TILES: int = 3
const RARE_ZONE_MIN_OPEN_PCT: int = 85
## PROVISIONAL (○ gameplay-design §3.4 "희귀 생물의 HP를 일정 이하로 낮춘 뒤"; the number is not in the docs): capture is refused while the
## creature's HP is above this percent of its full HP. The rare kinds' HP in CREATURES are such that a bow, a tier-1 bow, a silver bow, and each with
## the archer's collection benefit can each land a creature inside it (tests/test_capture.gd; README "M11b 잡히는 HP").
const CAPTURE_HP_PCT: int = 30
## PROVISIONAL (○ §3.4 "포획 시도"; not in the docs): the snare reaches this far, feet to feet, with no tile that stops a shot between. A
## click picks the live creature whose figure's middle is nearest the mouse within its hit box + CAPTURE_GRAB_PX. It plays
## CAPTURE_ANIM (the throw action: no new body art) and lands on CAPTURE_IMPACT_FRAME; from the click to that frame the creature is
## held. One snare is spent and CAPTURE_MATERIAL_COUNT of RARE_MATERIAL given on the impact frame: no dice.
const CAPTURE_REACH_PX: float = 40.0
const CAPTURE_GRAB_PX: float = 6.0
const CAPTURE_ANIM: int = RigData.Anim.THROW
const CAPTURE_IMPACT_FRAME: int = 3
const CAPTURE_MATERIAL_COUNT: int = 1
## PROVISIONAL (not in the docs; ● game-concept §4 "희귀 수집품에서 나오는 특정 재료 → 특정 장비 제작에 필수"): the rare material's item, and
## the snare's stack size.
const RARE_MATERIAL: StringName = &"rare_essence"
const STACK_SNARE: int = 20
## PROVISIONAL (game-concept §4 ● units 자원 / 생물 / 업적, §12 "항목 5~10개"; which entries is not in the docs; names are placeholders): the
## collection, one row per entry in the panel's order: `id`, `unit` ("creature", "resource", "achievement"), `how` it is registered and
## `what`: "hunt" = a kill of that prey kind, by anyone; "capture" = a capture of that rare kind; "item" = a player of the world held that
## item for the first time; "kills" = `count` creatures of any kind killed, by anyone (a capture is no kill); "deed" = `count` times what players of
## the row's class did (Collection.did: `what`). `page`: whose page it is on ("": everybody's) and `tier`: the altar's tier it is meant for
## (docs/design/life.md 1 and 3). `pic`: the item's or the skill's icon it shows (else that of `what`). `left`: what the world may run out of
## (Collection.settle: a world with none left has the row, whatever was counted). `at`: the only map where it is counted; it lies behind the altar's
## tier `tier` - 1 (Collection.shut). `after`: it counts from that tier of the altar on. Those of tier 3 are only in a world with the third way down
## (Collection.third). Each class has one such of its second tier's two, a trip or two long: the fifth row lights its benefit.
## The rows' numbers are what files and messages hold: new ones go at the end. Counted for two of them: a channel beside a broken shrine takes 116 tiles
## (PURIFY_SEAL_RADIUS_TILES), a holy burst three of the pools of one breath of the saint's (Breath): no row is to be full after one or two of those.
const COLLECTION_ENTRIES: Array = [
	{"id": &"hunt_hare", "page": "", "tier": 1, "unit": "creature", "how": "hunt", "what": &"hare", "count": 1},
	{"id": &"hunt_deer", "page": "", "tier": 1, "unit": "creature", "how": "hunt", "what": &"deer", "count": 1},
	{"id": &"take_lamp_fox", "page": "archer", "tier": 1, "unit": "creature", "how": "capture", "what": &"lamp_fox", "count": 1},
	{"id": &"take_silver_stag", "page": "archer", "tier": 2, "unit": "creature", "how": "capture", "what": &"silver_stag", "count": 1},
	{"id": &"take_ash_owl", "page": "archer", "tier": 2, "unit": "creature", "how": "capture", "what": &"ash_owl", "count": 1},
	{"id": &"first_hide_fine", "page": "archer", "tier": 1, "unit": "resource", "how": "item", "what": &"hide_fine", "count": 1},
	{"id": &"first_rare_essence", "page": "archer", "tier": 1, "unit": "achievement", "how": "deed", "what": &"capture", "count": 3, "pic": &"snare"},
	{"id": &"hunted_ten", "page": "", "tier": 1, "unit": "achievement", "how": "kills", "what": &"", "count": 10, "pic": &"meat"},
	{"id": &"paladin_purify", "page": "paladin", "tier": 1, "unit": "achievement", "how": "deed", "what": &"purify", "count": 200, "pic": &"holy_water",
		"left": &"corruption"},
	{"id": &"paladin_taunt", "page": "paladin", "tier": 1, "unit": "achievement", "how": "deed", "what": &"taunt", "count": 30, "pic": &"taunt"},
	{"id": &"paladin_elite", "page": "paladin", "tier": 1, "unit": "achievement", "how": "deed", "what": &"elite", "count": 3, "pic": &"sword_t1"},
	{"id": &"miner_dig", "page": "miner", "tier": 1, "unit": "resource", "how": "deed", "what": &"dig", "count": 600, "pic": &"pickaxe"},
	{"id": &"miner_iron", "page": "miner", "tier": 1, "unit": "resource", "how": "deed", "what": &"iron", "count": 8, "pic": &"ore_iron", "left": &"iron"},
	{"id": &"miner_slam", "page": "miner", "tier": 1, "unit": "achievement", "how": "deed", "what": &"slam", "count": 30, "pic": &"ground_slam"},
	{"id": &"cleric_heal", "page": "cleric", "tier": 1, "unit": "achievement", "how": "deed", "what": &"heal", "count": 100, "pic": &"heal"},
	{"id": &"cleric_pray", "page": "cleric", "tier": 1, "unit": "achievement", "how": "deed", "what": &"pray", "count": 3, "pic": &"holy_light"},
	{"id": &"cleric_burst", "page": "cleric", "tier": 1, "unit": "achievement", "how": "deed", "what": &"burst", "count": 30, "pic": &"holy_burst"},
	{"id": &"herbalist_gather", "page": "herbalist", "tier": 1, "unit": "resource", "how": "deed", "what": &"gather", "count": 30, "pic": &"wild_healing"},
	{"id": &"herbalist_brew", "page": "herbalist", "tier": 1, "unit": "achievement", "how": "deed", "what": &"brew", "count": 10, "pic": &"potion_healing"},
	{"id": &"herbalist_throw", "page": "herbalist", "tier": 1, "unit": "achievement", "how": "deed", "what": &"throw", "count": 8, "pic": &"potion_throw"},
	{"id": &"crops_reaped", "page": "", "tier": 1, "unit": "resource", "how": "deed", "what": &"reap", "count": 20, "pic": &"sickle"},
	{"id": &"elite_down", "page": "", "tier": 1, "unit": "achievement", "how": "deed", "what": &"elite_down", "count": 1,
		"img": "res://art/enemies/heretic_knife_f01_idle_elite.png"},
	{"id": &"shrine_broken", "page": "", "tier": 1, "unit": "achievement", "how": "deed", "what": &"shrine", "count": 1,
		"img": "res://art/env/ash_shrine_f01.png", "there": true},
	{"id": &"favours_done", "page": "", "tier": 1, "unit": "achievement", "how": "deed", "what": &"favour", "count": 5, "pic": &"money", "there": true},
	{"id": &"star_found", "page": "", "tier": 1, "unit": "resource", "how": "deed", "what": &"star", "count": 1, "pic": &"crystal_fire"},
	{"id": &"dishes_made", "page": "", "tier": 1, "unit": "achievement", "how": "deed", "what": &"cook", "count": 3, "pic": &"mushroom_soup"},
	{"id": &"called_down", "page": "", "tier": 1, "unit": "achievement", "how": "deed", "what": &"called", "count": 1, "pic": BOSS_RELIC},
	{"id": &"paladin_cleanse", "page": "paladin", "tier": 2, "unit": "achievement", "how": "deed", "what": &"cleanse", "count": 12, "pic": &"guardian_oath",
		"left": &"corruption"},
	{"id": &"paladin_corrupted", "page": "paladin", "tier": 2, "unit": "achievement", "how": "deed", "what": &"elite", "count": 3, "pic": &"sword_t2",
		"at": MAP_DUNGEON2},
	{"id": &"miner_pillar", "page": "miner", "tier": 2, "unit": "achievement", "how": "deed", "what": &"pillar", "count": 3, "pic": &"rockfall"},
	{"id": &"miner_root", "page": "miner", "tier": 2, "unit": "achievement", "how": "deed", "what": &"root", "count": 10, "pic": &"pickaxe_t2", "at": MAP_DUNGEON2},
	{"id": &"cleric_douse", "page": "cleric", "tier": 2, "unit": "achievement", "how": "deed", "what": &"douse", "count": 30, "pic": &"holy_water"},
	{"id": &"cleric_deep_heal", "page": "cleric", "tier": 2, "unit": "achievement", "how": "deed", "what": &"heal", "count": 150, "pic": &"blessing",
		"at": MAP_DUNGEON2},
	{"id": &"herbalist_reap", "page": "herbalist", "tier": 2, "unit": "resource", "how": "deed", "what": &"reap", "count": 40, "pic": &"seed_healing"},
	{"id": &"herbalist_poison", "page": "herbalist", "tier": 2, "unit": "achievement", "how": "deed", "what": &"venom", "count": 10, "pic": &"potion_poison",
		"at": MAP_DUNGEON2},
	# PROVISIONAL (○ docs/design/life-third.md 3), to be measured once its boss stands. The elites' picture is the one they borrow.
	{"id": &"paladin_third", "page": "paladin", "tier": 3, "unit": "achievement", "how": "deed", "what": &"taunt", "count": 20, "pic": &"armor_t2",
		"at": MAP_DUNGEON3},
	{"id": &"paladin_third_elite", "page": "paladin", "tier": 3, "unit": "achievement", "how": "deed", "what": &"elite", "count": 3,
		"img": "res://art/enemies/heretic_firebomb_f01_idle_elite.png", "at": MAP_DUNGEON3},
	{"id": &"archer_third", "page": "archer", "tier": 3, "unit": "achievement", "how": "deed", "what": &"capture", "count": 10, "pic": RARE_MATERIAL, "after": 2},
	{"id": &"archer_third_elite", "page": "archer", "tier": 3, "unit": "achievement", "how": "deed", "what": &"elite", "count": 3,
		"img": "res://art/enemies/heretic_firebomb_f01_idle_elite.png", "at": MAP_DUNGEON3},
	{"id": &"miner_third", "page": "miner", "tier": 3, "unit": "resource", "how": "deed", "what": &"dig", "count": 300, "pic": &"ore_third", "at": MAP_DUNGEON3},
	{"id": &"miner_third_elite", "page": "miner", "tier": 3, "unit": "achievement", "how": "deed", "what": &"elite", "count": 3,
		"img": "res://art/enemies/heretic_firebomb_f01_idle_elite.png", "at": MAP_DUNGEON3},
	{"id": &"cleric_third", "page": "cleric", "tier": 3, "unit": "achievement", "how": "deed", "what": &"heal", "count": 200, "pic": &"holy_light_t2",
		"at": MAP_DUNGEON3},
	{"id": &"cleric_third_elite", "page": "cleric", "tier": 3, "unit": "achievement", "how": "deed", "what": &"elite", "count": 3,
		"img": "res://art/enemies/heretic_firebomb_f01_idle_elite.png", "at": MAP_DUNGEON3},
	{"id": &"herbalist_third", "page": "herbalist", "tier": 3, "unit": "achievement", "how": "deed", "what": &"throw", "count": 8, "pic": &"potion_buff",
		"at": MAP_DUNGEON3},
	{"id": &"herbalist_third_elite", "page": "herbalist", "tier": 3, "unit": "achievement", "how": "deed", "what": &"elite", "count": 3,
		"img": "res://art/enemies/heretic_firebomb_f01_idle_elite.png", "at": MAP_DUNGEON3},
]
## Rows of a class that is only being tried (the thief, --test-thief): "deed" rows like the table's, numbered from Collection.TEST_ROWS_AT on, so
## that they never take a number of the table's. They count for no benefit. PROVISIONAL (○ docs/design/combat.md "시프"): his first three.
const COLLECTION_TEST_ENTRIES: Array = [
	{"id": &"thief_run", "page": "thief", "tier": 1, "unit": "achievement", "how": "deed", "what": &"run", "count": 5, "pic": &"flurry"},
	{"id": &"thief_behind", "page": "thief", "tier": 1, "unit": "achievement", "how": "deed", "what": &"behind", "count": 30, "pic": &"slip_behind"},
	{"id": &"thief_finish", "page": "thief", "tier": 1, "unit": "achievement", "how": "deed", "what": &"finish", "count": 10, "pic": &"finisher"},
]
## IMPL: how often (ticks) the rows of what a world runs out of are looked at, and the least time between two messages that only bring counts.
const COLLECTION_LOOK_TICKS: int = 60
const NET_COLLECTION_COUNT_TICKS: int = 60
## PROVISIONAL (game-concept §4 ● scopes 특정 클래스 / 전체 클래스 / 월드; thresholds and effects are not in the docs): how many entries light each
## of the three benefits (of every page for the last two). &"class": of each class's own page (docs/design/spine.md 41: five), what NamesKo.BENEFITS
## says (docs/design/life.md 3; Collection.boon): the arrows of COLLECTION_CLASS (basic attacks and its skills) deal COLLECTION_ARROW_PCT percent more,
## rounded to nearest, at least 1; no blow breaks the paladin's purification but the one that fells him; the miner's ground slam strikes the rock within
## COLLECTION_QUAKE_PX of his feet as his pickaxe does; the cleric's heal puts out the fires and pools within COLLECTION_DOUSE_PX of whom it heals; the
## herbalist's watering can and sickle reach the tiles left and right of the one they are for. &"all": +COLLECTION_DEFENCE armour defence for everyone, also with no armour on, where Gear.after_armor
## applies defence. &"world": the merchant restocks every COLLECTION_RESTOCK_TICKS of game time, not SHOP_RESTOCK_TICKS (the clock already
## running is kept, so one past the new time restocks on the next tick); Collection.world_benefit is what M12 can read.
const COLLECTION_BENEFITS: Dictionary[StringName, int] = {&"class": 5, &"all": 5, &"world": 8}
const COLLECTION_CLASS: String = "archer"
const COLLECTION_ARROW_PCT: int = 10
## PROVISIONAL (life.md 3 names no distance): the slam's own reach (SKILLS &"ground_slam" "radius_px") and the holy burst's (&"holy_burst").
const COLLECTION_QUAKE_PX: float = 40.0
const COLLECTION_DOUSE_PX: float = 24.0
const COLLECTION_DEFENCE: int = 1
const COLLECTION_RESTOCK_TICKS: int = 7 * 60 * 60
## PROVISIONAL (○ gameplay-design §3.4 "아처 전용 도구(올가미·덫)"; ● game-concept §4 the rare material is required for specific gear; recipes are
## not in the docs): rows like STATION_RECIPES + a fifth column, the classes that may craft it (empty = anyone), appended after
## BUILD_RECIPES (a CRAFT index keeps its meaning). An input is [item, count] or [[item, item, ...], count] (any of those items, the first ones first). The
## snare is the archer's at the basic workbench (the herbalist's poison recipe's rule); the rare armour anyone's at the anvil.
const COLLECTION_RECIPES: Array = [
	["workbench", &"snare", 2, [[[&"planks", &"log"], 1], [[&"hide_worn", &"hide_fine"], 1]], ["archer"]],
	["anvil", &"armor_rare", 1, [[&"rare_essence", 3], [&"hide_fine", 2]], []],
]
## PROVISIONAL (○ §2.4 "방어력"; the numbers are not in the docs; ● game-concept §12 R21 no new looks): the armour pieces' defence by item
## (Gear.defence); the rare armour's full durability is in GEAR_DURABILITY. Its repair materials are apart from GEAR_REPAIR_MATERIAL so
## that a CRAFT index keeps its meaning (appended after COLLECTION_RECIPES); any of them does, the first taken first (docs/design/gear.md 3:
## only the archer gets whole hides, so with those alone a party without one could not repair it).
## With the hats (docs/design/gear.md 1) a set's is what the one armour's was: iron 3 + 1, silver 3 + 2 (● R79's 5), rare 3 + the silver hat's 2 (● R116's 5), the third 4 + 3 (● spine.md's 7).
const ARMOR_DEFENCE: Dictionary[StringName, int] = {&"armor_t1": ARMOR_T1_DEFENCE, &"armor_rare": 3, &"armor_t2": 3, &"hat_t1": 1, &"hat_t2": 2, &"armor_t3": 4, &"hat_t3": 3}
const GEAR_REPAIR_RARE: Dictionary[StringName, Array] = {&"armor_rare": [&"hide_worn", &"hide_fine"]}

# --- PROVISIONAL, M12a (the boss: the heretic leader, its arena, the cracked pillars, its relic, the altar's tier 1; offline first) ---
# Offline first (M12a, like M5a-M11a): a session's arenas never make the boss fight and a session's crafting refuses the altar upgrade (no
# world progress there yet) until M12c. README "임시값" M12a. ● decided and followed as written: one boss, the heretic leader (이단의 지도자),
# in the first dungeon (game-concept §6, §11, §12); the miner's terrain element is a cracked support pillar the miner breaks and whose
# debris then falls, four picture states (§12 R49, brief §5.7 R49); breaking it is the miner's alone (gameplay-design §3.0 R11 miner row,
# class-only column "보스전 지형 상호작용") and the boss stays beatable without one (§3.0: progress never blocked, the ceiling lower); the
# only thing the altar's next tier needs is the boss drop (game-concept §9.3 R49, gameplay-design §4 R49): no collection entry, no
# world benefit, no other resource, no class; the upgraded altar looks like candA (brief §5.7 R49); heretic-side fire is demon orange
# (candB, brief §5.7 R49), the faith-side flames stay candle gold. Every number, name and rule below is ○ or not in the docs.

## PROVISIONAL (not in the docs; the task's "the room farthest by walking path from the stairs that is big enough, never the shrine's"): the
## boss's room in the first dungeon is the generated room (DungeonGen.build of the world seed: the rooms as generated, before anyone
## mined) whose centre tile is farthest from the arrival tile by walking steps (Arena.arrival_distances), among the rooms at least this
## big (tiles, the north wall's face row counted, as DungeonGen.Layout.rooms), never the shrine's room or the arrival room. When no room is
## that big, the biggest other room (its walkable area; ties: the farther). No tile edit: the generated worlds' golden hashes stay.
const BOSS_ARENA_MIN_SIZE: Vector2i = Vector2i(9, 7)
## PROVISIONAL (not in the docs; ○ game-concept §6 "이단의 지도자"): the boss's numbers. hp_base at one player (● R124, the human: 1000; was 1200), hp_per_player_pct more per other
## player on the dungeon map when it wakes, or who comes while it fights (n capped at players_cap: x (1 + pct/100 (n - 1)); ● spine.md 7); its walk (speed px/s, Movement.step like a
## heretic, no pathfinding); sight_px: how far it picks a target (the M9 threat table, else the nearest; a player in its own room is always
## seen, one outside only with nothing between: BOSS_SEES_THROUGH_WALLS); reset_ticks: with no living player in its room that long it walks
## home and resets (full HP, its adds removed, the pillars restored); leash_px: dragged farther than that from home it does the same at
## once; home_stuck_ticks: walking home and stuck that long, it is put home. hit_radius_px / hit_height_px: the box a shot hits and
## melee_bonus_px: the extra melee reach (its body is bigger than a heretic's). M12 boss art: the box refitted to the sheet by the M11a
## hit-box rule (README "M12 보스 그림": height = its tallest picture 45 px, 2r = its south / north body 26 px; M12a: 40 and 20 for the
## code-drawn placeholder); melee_bonus_px kept.
## stun_pct: a stun on it lasts that percent (at least 1 tick) and is followed by stun_immune_ticks in which no stun takes (so the paladin
## cannot lock it; the debris's stun ignores both); slow_pct: a slow's strength and time are that percent. recover_ticks: after an attack
## before the next one (phase 2: x phase2_cadence_pct). Phase 2 at phase2_hp_pct of its HP: the cadence and phase2_bolts in a volley, and
## phase2_adds ordinary heretics called once per fight (a reset removes them and re-arms the call). exposed_ticks / exposed_damage_pct:
## after the debris hit it takes that percent of every hit. debris_damage_pct of its max HP and debris_stun_ticks from a pillar's debris.
## wake_px (○ docs/design/foes.md): the leader sleeps till one is within that of its feet in its room, or a blow lands on it or on one of its pillars. In 8 of
## 100 wide dungeons and 24 of 100 old ones the only way to the heretics' altar is through its room: at 3 tiles (the chapel's) a body gets by in all but one.
const BOSS: Dictionary[String, float] = {
	"hp_base": 1000.0, "hp_per_player_pct": 80.0, "players_cap": 9.0,
	"speed": 38.0, "sight_px": 256.0, "reset_ticks": 480.0, "leash_px": 320.0, "home_stuck_ticks": 120.0,
	"hit_radius_px": 13.0, "hit_height_px": 45.0, "melee_bonus_px": 4.0,
	"stun_pct": 40.0, "stun_immune_ticks": 240.0, "slow_pct": 50.0,
	"recover_ticks": 60.0, "phase2_hp_pct": 50.0, "phase2_cadence_pct": 65.0, "phase2_bolts": 5.0, "phase2_adds": 2.0,
	"exposed_ticks": 300.0, "exposed_damage_pct": 150.0, "debris_damage_pct": 12.0, "debris_stun_ticks": 180.0, "wake_px": 48.0,
}
## PROVISIONAL (not in the docs): the slam's push does not move the boss (false); true = it is pushed like a heretic.
const BOSS_PUSHABLE: bool = false
## PROVISIONAL (not in the docs; M12c-fix, review): false = a player outside the boss's room is a target (its attacks, the burn's circles)
## only with a clear line from its body to theirs (the heretics' sight, Combat.line_clear: walls and standing pillars stop it); inside the
## room nobody hides. true = M12a-c: anyone within BOSS sight_px, through walls (a player behind the room's wall got burning circles).
const BOSS_SEES_THROUGH_WALLS: bool = false
## PROVISIONAL (● R84's rule for the heretics, HERETIC_ALERT_TICKS; for the bosses it is not in the docs): how long a boss knows who struck it.
const BOSS_ALERT_TICKS: int = 6 * 60
## PROVISIONAL (not in the docs): how long it knows where the one it goes for is once a wall hides him.
const BOSS_KEEP_TICKS: int = 60
## PROVISIONAL (not in the docs; the task's "the arena goes quiet" at its death; M12c-fix, review): the phase-2 heretics it called that are
## still up are removed when it dies (true), like its reset removes them; false = M12a-c: they fight on after the kill.
const BOSS_ADDS_LEAVE_AT_DEATH: bool = true
## PROVISIONAL (not in the docs; M12c-fix, review): a relic that fits no inventory at the kill and finds the map already holding MAX_DROPS
## drops takes the place of the oldest drop that is no relic (true: that drop is gone); false = M12a-c: that relic is lost (the boss never
## comes back, BOSS_RESPAWNS, so the altar could never go up in such a world).
const RELIC_DISPLACES_DROP: bool = true
## PROVISIONAL (not in the docs; the task's three attacks, every one with a readable telegraph of at least 0.5 s like the heretics'): per
## attack: telegraph (ticks from its start to the hit: the boss stands and the picture shows it), after (ticks it stands once it hit), the
## numbers of its hit, and how often it is picked (weight_near when the target is within the cleave's trigger_px, weight_far otherwise,
## drawn from the boss's own random stream). cleave: every player up in arc_deg around the aim within reach_px (feet to feet, no wall
## between) takes damage (● R124, the human: 16; was 22). volley: bolts (phase 2: BOSS phase2_bolts) spread_deg apart fanned at its target, each flying speed px/s up to
## range_px from its body point; one hits the first player up whose drawn box it is inside (a dashing one it passes) and stops at what
## stops a shot. burn: a circle of radius_px under up to `circles` players (the highest threat first, else the nearest) that erupts
## after the telegraph: every player up whose feet are inside takes damage; it shows burning show_ticks after. The boss stands cast_ticks
## of the burn's telegraph, then walks on while the circles wait.
const BOSS_ATTACKS: Dictionary[StringName, Dictionary] = {
	&"cleave": {"telegraph": 36, "after": 18, "reach_px": 36.0, "arc_deg": 150.0, "damage": 16, "trigger_px": 34.0,
		"weight_near": 3, "weight_far": 0},
	&"volley": {"telegraph": 42, "after": 12, "bolts": 3, "spread_deg": 16.0, "speed": 110.0, "range_px": 224.0, "damage": 14,
		"weight_near": 1, "weight_far": 2},
	&"burn": {"telegraph": 60, "after": 0, "cast_ticks": 24, "circles": 3, "radius_px": 18.0, "damage": 18, "show_ticks": 24,
		"weight_near": 1, "weight_far": 2},
}
## PROVISIONAL (○ docs/design/foes.md): with more than one up before a boss, a blow it aims at one of them (cleave, volley, cross, slam) has one of its circles
## come up under another besides (two under two from `two_from` on; the leader's burn, the saint's scatter): BossFight._aside. From phase `from_phase` on;
## the circle goes off `apart_ticks` after the blow lands, so that nobody has both to dodge at once.
const BOSS_ASIDE: Dictionary[String, int] = {"from_phase": 2, "apart_ticks": 25, "two_from": 5}
## PROVISIONAL (● game-concept §12 R49 the cracked support pillar the miner breaks, its debris then falls, four picture states; "잔해가 하는 일과
## 숫자는 정하지 않았다"): count pillars (at least min_count when the room allows) inside the boss's room, each one tile, at least margin_tiles from
## the room's walkable edge (a free ring round it), home_gap_tiles from the boss's home tile, door_gap_tiles from any doorway tile and
## spacing_tiles from each other (Chebyshev; when fewer than min_count fit, the door gap, then the home gap, then (M12c-fix) the spacing
## down to 2 are cut by one); the first drawn from the boss's random stream, the rest farthest from those picked and the home.
## hits_per_state miner blows per state (intact -> cracked -> badly cracked -> broken); a blow is one landed hit of the miner's pickaxe
## (basic or tier-1) or of a miner's damaging skill reaching it. Broken: telegraph_ticks of dust and pebbles over the fall circle
## (fall_radius_px around the pillar's middle), then the debris falls: the boss under it (feet inside) takes BOSS debris_damage_pct of its
## max HP, debris_stun_ticks (its stun immunity ignored) and is exposed; every player up under it takes player_damage (a stagger:
## Player.take_hit; a dash avoids it) - a team call. The rubble stays (PILLAR_RUBBLE_BLOCKS).
const BOSS_PILLARS: Dictionary[String, float] = {
	"count": 4.0, "min_count": 3.0, "margin_tiles": 1.0, "home_gap_tiles": 3.0, "door_gap_tiles": 2.0, "spacing_tiles": 3.0,
	"hits_per_state": 3.0, "telegraph_ticks": 48.0, "fall_radius_px": 32.0, "player_damage": 20.0,
}
## PROVISIONAL (R83, the human picked the 12-11 report's dungeon2-6: the saint stops 33-35 px before its target, past the leader's 32): the fall
## circle of the saint's pillars (BossFight.fall_radius_for; the leader's keeps BOSS_PILLARS fall_radius_px).
const SAINT_FALL_RADIUS_PX: float = 40.0
## PROVISIONAL (not in the docs): a broken pillar's rubble blocks nothing (false).
const PILLAR_RUBBLE_BLOCKS: bool = false
## PROVISIONAL (● R49 the altar's next tier needs the boss drop; ○ gameplay-design §5 "보스 드롭은 인원수만큼 분배"; the item, its name and
## number are not in the docs): the boss's relic (its shown name: NamesKo.ITEMS), one per player on the dungeon map at the kill
## (BOSS_RELICS_PER_PLAYER) straight into each inventory (what does not fit lies at that player's feet as a drop, or on the nearest free tile
## by the death bag's rule: never an open door, its doorway or a bag); the merchant neither
## sells nor buys it (not in SHOP_SELLS / SHOP_BUYS); it stays in the inventory on death (○ gameplay-design §2.6 "장착·퀘스트 아이템 제외":
## WorldItems.death_drop_counts leaves ItemDB.Kind.RELIC); the chest takes it like any item. STACK_RELIC: its stack.
const BOSS_RELIC: StringName = &"boss_relic"
const BOSS_RELICS_PER_PLAYER: int = 1
const STACK_RELIC: int = 9
## PROVISIONAL (not in the docs; the slice has one dungeon and one boss): the boss does not come back once killed (false).
const BOSS_RESPAWNS: bool = false
## PROVISIONAL (● R49 the boss drop alone raises the altar; ○ game-concept §9.3 "안전 반경 … 티어가 오르면 넓어진다"; the radius and the
## recipe are not in the docs): the altar upgrade is a relic bench recipe (the M6 / M7 crafting frame, unlocked by the first relic held:
## Config.RECIPES_UNLOCK_ON_FIRST_GET) taking exactly one relic and nothing else; it raises the world's altar tier by one (WorldProgress,
## not an item) up to ALTAR_TIER_MAX (at the maximum it is refused and nothing is spent). ALTAR_TIER_RADIUS_TILES: the safe
## radius = the light's by tier (tier 0 is SAFE_RADIUS_TILES, as before; ● gameplay-design §7 R79: tier 2 is 12). Appended after every other
## recipe of its time (a CRAFT index keeps its meaning).
## 2-3 (● R79 "단계마다 그 단계의 성유물만 쓴다"): ALTAR_UPGRADE_FROM: the tier each upgrade raises from (the leader's relic 0 -> 1, the saint's
## 1 -> 2: ALTAR_UPGRADE2_RECIPES, the third dungeon's 2 -> 3, in a world that has one: WorldProgress.top_of); on any other tier it is refused.
## ALTAR_CLEANSE_TIER (● R79; ○ from that tier on, docs/design/life-third.md 6): the raise to it also makes the corrupted land in the new light and at its edge clean (CorruptionSpread.cleanse_cells).
const ALTAR_UPGRADE: StringName = &"altar_upgrade"
const ALTAR_UPGRADE_RECIPES: Array = [["relic", ALTAR_UPGRADE, 1, [[BOSS_RELIC, 1]]]]
const ALTAR_UPGRADE2: StringName = &"altar_upgrade2"
const ALTAR_UPGRADE3: StringName = &"altar_upgrade3"
const ALTAR_UPGRADE_FROM: Dictionary[StringName, int] = {ALTAR_UPGRADE: 0, ALTAR_UPGRADE2: 1, ALTAR_UPGRADE3: 2}
const ALTAR_CLEANSE_TIER: int = 2
## Calling a dead boss back (● docs/design/spine.md 4: 40 / 80 / 160 money, 4 of the stage's ore and a crystal, no relic; the rules docs/design/foes.md 3):
## relic bench rows without an item out, shown once that boss was killed. BOSS_CALL_REWARD: [item, count] rows for the one who paid.
const CALL_LEADER: StringName = &"call_leader"
const CALL_SAINT: StringName = &"call_saint"
const CALL_DEMON: StringName = &"call_demon"
## A vow that broke, taken again by its boss's door (Vow.lies_open): so long after the boss fell, and no farther from a tile of the doorway.
const VOW_AGAIN_TICKS: int = 120
const VOW_AGAIN_TILES: float = 2.5
const CALL_RECIPES: Array = [["relic", CALL_LEADER, 1, [[&"money", 40]]], ["relic", CALL_SAINT, 1, [[&"money", 80]]], ["relic", CALL_DEMON, 1, [[&"money", 160]]]]
## Who is short of that money pays so many crystals in its stead, whichever he has the most of first (Crafting.as_paid): ● 2027-01-02 the saint's 80 or 4; the
## others' at the same 20 money a crystal (○ 총괄).
const CALL_CRYSTALS: Dictionary[StringName, int] = {CALL_LEADER: 2, CALL_SAINT: 4, CALL_DEMON: 8}
const BOSS_CALL_REWARD: Dictionary[StringName, Array] = {
	CALL_LEADER: [[&"ore_iron", 4], [ANY_CRYSTAL, 1]], CALL_SAINT: [[&"ore_silver", 4], [ANY_CRYSTAL, 1]],
	CALL_DEMON: [[&"ore_third", 4], [ANY_CRYSTAL, 1]]}
## The vows a boss may be called back with (Vow), at the price of the plain call: "boss", and what it asks: at most "blows" taken, at least "near" dashed
## through, at most "ticks" long, nothing drunk, eaten, thrown or poured ("dry"), no silver nor rare gear on him or in the bag ("iron"). VOW_CLASS: a
## class's own numbers, vow -> class -> the same keys. The ids are in the character files. PROVISIONAL, for an
## ordinary hand to keep one try in three: bots all in silver, alone, 60 fights a class (docs/design/gear-late.md): one blow at most in 20 to 53 % of them;
## 4 dashed through (the paladin and the cleric), 3 (the others) in 30 to 43 %, one more asked of a player, who can wait for the blow; none took 78 s:
## the time only keeps him from dashing about a leader he does not strike. The saint's: 60 fights a class, the thief too, by a bot that walks round his
## pools: the time is the fastest third's in silver; without a bottle, or in iron, the blows are what is hard (each half second in burning ground is
## one): the number nearest one fight in three, 28 to 42 % of them (the archer's time anew, with the bow of 18 ticks: 98 % by 100 s, 35 % by 84). The tomb's (its "boss" TOMB_ROOT, the fight from the tomb's opening on): the number
## nearest one fight in three of 60 a class, in silver, by a bot that stays in the room (23 to 41 %).
const VOWS: Dictionary[StringName, Dictionary] = {
	&"few_wounds": {"boss": CALL_LEADER, "blows": 1},
	&"stepped_aside": {"boss": CALL_LEADER, "near": 5, "ticks": 90 * 60},
	&"short_night": {"boss": CALL_SAINT, "ticks": 100 * 60},
	&"dry_flask": {"boss": CALL_SAINT, "dry": 1, "blows": 2},
	&"remembers_iron": {"boss": CALL_SAINT, "iron": 1, "blows": 3},
	&"unburied": {"boss": TOMB_ROOT, "blows": 2}}
## The vows of the day (DayVow; ○ docs/design/gear-late.md, "오늘의 차림"): a fight of the second dungeon ("boss": the ambush, or the roaming pack till its
## leader is dead) and what to win it in, as VOWS says it; "gives": the crystal it gives, once in DAY_EVERY days. The days go down this table a row at a time, from a
## row the world's seed picks: rows side by side differ in the fight. A fight or a gear that turns out too easy or hopeless gets "off": 1 (DayVow.offered)
## and stays, last: who holds it can still keep it, and the ids are in the character files. "bare": no armour and no hat on in the fight; what lies in the bag
## is his. PROVISIONAL, all of it. Measured (balance, 100 fights a kind, alone): an ordinary hand wins 98 to 100 of them in any of these gears, so they are
## a small errand and no trial. To go without a bottle cost him nothing (HP lost 17 -> 19 at the ambush, 19 -> 20 with the pack), so it is off; bare it is twice
## as much (37, 43), and a beginner wins 45 to 52 (a miner 1 and 4 of 20): the card says so (NamesKo.DAY_BARE_WARNS).
const DAY_AMBUSH: StringName = &"day_ambush"
const DAY_PACK: StringName = &"day_pack"
const DAY_VOWS: Dictionary[StringName, Dictionary] = {
	&"ambush_in_iron": {"boss": DAY_AMBUSH, "iron": 1, "gives": &"crystal_fire"},
	&"pack_bare": {"boss": DAY_PACK, "bare": 1, "gives": &"crystal_ice"},
	&"ambush_bare": {"boss": DAY_AMBUSH, "bare": 1, "gives": &"crystal_earth"},
	&"pack_in_iron": {"boss": DAY_PACK, "iron": 1, "gives": &"crystal_fire"},
	&"ambush_dry": {"boss": DAY_AMBUSH, "dry": 1, "gives": &"crystal_earth", "off": 1},
	&"pack_dry": {"boss": DAY_PACK, "dry": 1, "gives": &"crystal_ice", "off": 1}}
## PROVISIONAL (○ 총괄): days from one that was kept to the next, in one world; the table goes on a row every so many too. Every day, a crystal that is always
## won was half again what an hour gives by itself; 1 = a day, once these fights are harder.
const DAY_EVERY: int = 2
## PROVISIONAL: how many of them, on whatever days, give the silver weapon a name (as a kept vow does): no row of days is asked, a missed one costs nothing.
const DAY_NAMES: Dictionary[int, StringName] = {5: &"worn_in", 12: &"unchanging"}
## What is done for the first time with the iron weapon of one's class in hand (FirstDeed; ○ 총괄, docs/design/gear-late.md "철 무기의 이름"): each gives a name
## both that weapon and the silver one may go by. PROVISIONAL, which five they are. The ids are in the character files.
const FIRST_NAMES: Array[StringName] = [&"first_ambush", &"first_chapel", &"first_leader", &"first_procession", &"first_shrines"]
## Begun again with empty hands (Afresh; ○ docs/design/gear-late.md, "빈손으로 다시"): the boss whose fall ends it, and the names that come with it, each with the
## most days it may take (0 = any). PROVISIONAL: nobody measured how many days one who knows the way needs (the first leader is no goal: he stands six minutes
## from the start, docs/design/balance.md). The ids are in the character files.
const AFRESH_BOSS: StringName = CALL_SAINT
const AFRESH_NAMES: Dictionary[StringName, int] = {&"empty_handed": 0, &"unstopped": 10}
## A name's gleam (Vow.gleams; ○ 총괄, docs/design/gear-late.md "이름을 벼리기"): GLEAM_INGOTS of silver at the anvil, once for each name, and what flies off the foe
## his silver weapon meets has its colour while it goes by that name (Feel). One for each sort of deed, by the boss the vow was for; DEED_DAY, DEED_AFRESH and
## DEED_FIRST the others: fifteen could not be told apart. PROVISIONAL (chosen by their distance in OKLab, x100: 14 or more from each other, 8.8 from every colour
## that says something, the elements, silver, the talents, the elites, a shield, the warnings, the numbers, but the saint's from the light of a healing, 6.9;
## nobody has seen them in the game).
const GLEAM_INGOTS: int = 1
const DEED_DAY: StringName = &"day"
const DEED_AFRESH: StringName = &"afresh"
const DEED_FIRST: StringName = &"first"
const GLEAMS: Dictionary[StringName, Color] = {CALL_LEADER: Color8(0x5a, 0x86, 0xff), CALL_SAINT: Color8(0xff, 0xf0, 0x00), TOMB_ROOT: Color8(0x58, 0xb0, 0x30),
	DEED_DAY: Color8(0x2f, 0xbf, 0xb0), DEED_AFRESH: Color8(0xff, 0xc8, 0xa8), DEED_FIRST: Color8(0xa8, 0x66, 0x4a)}
## PROVISIONAL (○): where two or more fought, a vow is kept only by one who did so much (percent) of his part, the boss's HP by as many as they were:
## damage dealt, HP healed and damage his oath kept from anyone (FightRecord.given). Standing far off is no way to take no blow.
const VOW_SHARE_PCT: int = 50
## PROVISIONAL: how near the boss's room, still outside it, one is told what would break his vow as he goes in (tiles).
const VOW_TELL_TILES: int = 4
const VOW_CLASS: Dictionary[StringName, Dictionary] = {
	&"stepped_aside": {"miner": {"near": 4}, "archer": {"near": 4}, "herbalist": {"near": 4}},
	&"short_night": {"archer": {"ticks": 84 * 60}, "cleric": {"ticks": 88 * 60}, "miner": {"ticks": 98 * 60}, "herbalist": {"ticks": 117 * 60}, "thief": {"ticks": 98 * 60}},
	&"dry_flask": {"miner": {"blows": 3}, "herbalist": {"blows": 4}},
	&"remembers_iron": {"archer": {"blows": 4}, "miner": {"blows": 4}, "herbalist": {"blows": 6}},
	&"unburied": {"miner": {"blows": 5}, "herbalist": {"blows": 5}, "thief": {"blows": 4}}}
## A class's own numbers in a world of wide dungeons (Vow.wide), before those of VOW_CLASS: vow -> class -> the same keys. PROVISIONAL (○ balance.md "지도자의 다짐, 새 지도": in silver,
## an ordinary hand, 60 fights a class, one fewer counted for the bot as above): by the narrow ones' numbers 3 to 7 % of these four's fights kept it, by these
## 20 to 35 %; the archer's and the cleric's, who strike from afar, stay as they were (28 and 32 %). The saint's three (○, balance.md "성자의 다짐, 새 지도": 60 fights
## a class): in the wide room those two are struck least (1.4 and 1.5 times, 2.6 and 2.1 in the narrow one), and 50 to 100 % of these classes' fights kept it by the narrow ones' numbers, 28 to 42 %
## by these; the archer's and the cleric's without a bottle 53 %, for 1 is the least there is: a 0 asks nothing (Vow.number). Who is not here kept 27 to 45 % by the old ones.
const WIDE_VOW_CLASS: Dictionary[StringName, Dictionary] = {
	&"stepped_aside": {"paladin": {"near": 4}, "miner": {"near": 3}, "herbalist": {"near": 3}, "thief": {"near": 4}},
	&"short_night": {"paladin": {"ticks": 95 * 60}, "archer": {"ticks": 81 * 60}, "cleric": {"ticks": 84 * 60}, "herbalist": {"ticks": 110 * 60}},
	&"dry_flask": {"archer": {"blows": 1}, "cleric": {"blows": 1}, "miner": {"blows": 2}, "herbalist": {"blows": 3}},
	&"remembers_iron": {"archer": {"blows": 1}, "cleric": {"blows": 1}, "herbalist": {"blows": 5}}}
## The tomb's, where another pack than the first is in it (TOMB_TURNS' index -> class -> the most blows, "" = every other class). PROVISIONAL (○ 총괄): the bloated strike
## less often and harder, so by the numbers above 45 to 97 % of 40 fights a class kept it (the same bot in silver); by these 35 to 52 %. The root with hounds: 20 to 47 %
## by those above.
const TOMB_VOW_BLOWS: Dictionary[int, Dictionary] = {1: {"": 1, "archer": 2}}
## The tomb's in a world of wide dungeons (Vow.wide), the first pack's too: by the pack, then the class. Who is not here goes by those above; a pack in neither has
## the first's. PROVISIONAL (○ balance.md "무덤의 다짐, 새 지도": the number nearest one fight in three kept, in silver with three potions, in 78 worlds; with
## the bloated one for everybody, though for four classes none at all came nearest: 56 to 79 % of theirs are kept).
const WIDE_TOMB_VOW_BLOWS: Dictionary[int, Dictionary] = {
	0: {"paladin": 2, "archer": 2, "cleric": 1, "miner": 8, "herbalist": 7, "thief": 3},
	1: {"": 1},
	2: {"paladin": 2, "archer": 2, "cleric": 1, "miner": 5, "herbalist": 6, "thief": 4}}
const ALTAR_TIER_MAX: int = 3
const ALTAR_TIER_RADIUS_TILES: PackedInt32Array = [SAFE_RADIUS_TILES, 9, 12, 15]
## PROVISIONAL M12b (not in the docs; ○ game-concept §9.3 the light grows with the tier, and a heretic never stands in the light, M4a): when the
## altar goes up a tier, a heretic standing where the wider light now reaches forgets its target and walks straight out of it (away from
## the altar's middle, never nearer it) and makes its home where it got out - the creatures' M11a rule (Creatures._walk_clear) for a
## heretic (Arena._walk_out_of_light). false: it stays where it stands (M12a: it could not move, every step being into the light).
const HERETIC_WALKS_OUT_OF_RAISED_LIGHT: bool = true
## PROVISIONAL (○ brief §5.7 R49 "이단 쪽 불의 색 = 악마 주황"; where the fire sits, its light and its size are not in the docs): the standing
## heretic shrine burns with the demon-orange flames (FixtureView: the large flame on its two front corners, the small one on its top
## skull, where the 04-env candidates sheet put them) and an orange point light (light only: never safety); a broken shrine's fire is out.
## The boss's fire is the same colours (its brazier flame, its bolts and burning ground).
const HERETIC_FIRE_LIGHT_COLOR: Color = Color(1.0, 0.48, 0.10)
const HERETIC_FIRE_LIGHT_RADIUS_PX: int = 72
const HERETIC_FIRE_LIGHT_ENERGY: float = 0.9
const BOSS_FIRE_LIGHT_RADIUS_PX: int = 64
const BOSS_FIRE_LIGHT_ENERGY: float = 0.8
## PROVISIONAL (○ 12-31, view only): asleep a boss's fire (the saint's halo) burns down to so much of itself, over so many ticks once it lay down again;
## woken it is up again in so few: from the door one sees that it does not know one yet, and when it does.
const BOSS_FIRE_ASLEEP: float = 0.3
const BOSS_FIRE_SINK_TICKS: int = 60
const BOSS_FIRE_RISE_TICKS: int = 8

# --- PROVISIONAL, 2-3 (the heretic kinds, the elite, the surface's day and night; offline first) ---------------------------------
# ● decided (R70, docs/gameplay-design.md §9 and §3.1): five first-tier heretic kinds (knife, crossbow, firebomb, flagellant, priest) and
# what each does, the elite (the same kind: more HP, a little bigger, another colour, one more trick, a bigger reward), the surface's light is
# a day/night cycle (night: twice the heretics, elites, the altar's light the safety; the dungeon as it is). Every number below is ○ ("game/core/
# config.gd 임시값", §9) or not in the docs. 2-4a: in sessions too, with the same numbers however many play (PROVISIONAL: only the bosses' HP is
# scaled by the players, §9).

## PROVISIONAL (○ gameplay-design §3.1 R70 "낮 약 10분 + 밤 약 5분"; the blends are not in the docs): the surface's clock (DayClock) in ticks of
## play: DAY_TICKS of day, then NIGHT_TICKS of night (the gameplay night: Arena's night rules); the day's last DUSK_TICKS blend its light to
## the night's, the night's last DAWN_TICKS back to the day's. A new world (and one saved before 2-3) starts at DAY_START_TICKS (morning).
const DAY_TICKS: int = 10 * 60 * 60
const NIGHT_TICKS: int = 5 * 60 * 60
const DUSK_TICKS: int = 60 * 60
const DAWN_TICKS: int = 60 * 60
const DAY_START_TICKS: int = 0
## PROVISIONAL (● §3.1 "낮에는 그림 색 그대로, 밤에는 어두워지고"; ● game-concept §10 shadows warm, never blue): the surface's darkness colour
## by the light of the hour: the day the painted colours (white), half way through the dusk EVENING_COLOR (the M1 evening, so a pinned dusk
## looks as before), the night NIGHT_COLOR (darker, warm). The altar light's energy follows the same way (ALTAR_LIGHT_DAY_ENERGY by day: a
## faint warm disc that still shows the safe radius on the painted colours; ALTAR_LIGHT_ENERGY at dusk; ALTAR_LIGHT_NIGHT_ENERGY at night),
## and the torches' and lanterns' lights scale from nothing by day to their own energy from half way through the dusk on.
const DAY_COLOR: Color = Color(1.0, 1.0, 1.0)
const NIGHT_COLOR: Color = Color(0.28, 0.23, 0.20)
const ALTAR_LIGHT_DAY_ENERGY: float = 0.18
const ALTAR_LIGHT_NIGHT_ENERGY: float = 0.78

## PROVISIONAL (● §9 R70 the kinds and what each does; every number ○ "game/core/config.gd 임시값"): one row per heretic kind (HereticSim.kind),
## in this order (the save names a kind by its key). `knife` is the M4 heretic: its numbers are the HERETIC_* rows above, unchanged.
## Every row: hp, damage (a hit, a bolt, a pulse of burning ground; the priest none), speed (px/s), sight_px (in sight within this, no wall
## between), telegraph (ticks of warning before the blow), cooldown (ticks after an attack), recover (ticks an attack goes on after its blow;
## the knife's is its sheet's swing). Then the kind's own:
##   knife      attack_range_px (starts its swing this near); the elite slashes again `elite_gap` ticks after the first knife
##   crossbow   keep_min_px / keep_max_px (backs off nearer than the first, closes in farther than the second, aims between: the aim line
##              shows the telegraph, the direction locked when it starts), bolt_speed (px/s), bolt_range_px; the elite shoots elite_shots
##              bolts elite_gap ticks apart along the same line
##   firebomb   keep_min_px / keep_max_px (as the crossbow; the far one at most THROW_RANGE_PX), the flask lobbed at the spot the target stood on
##              when the wind-up started (a ring marks it), fire_radius_px, fire_ticks, fire_interval (a pulse of `damage` every so many ticks
##              on every player up inside, never a heretic; the fire never spreads); the elite throws a second flask elite_gap ticks later at
##              where its target is then
##   flagellant charge_range_px (crouches when its target is this near, the direction locked), charge_speed (px/s), charge_px (how far a
##              charge goes at most), hit_radius_px (the first player up whose feet come this near takes the blow and the charge ends;
##              a dodging one is passed), wall_stun (ticks stunned when it runs into a wall); the elite charges twice, the second crouch
##              elite_gap ticks
##   priest     keep_px (stays about this far from its target player: backs off nearer, closes in past it by HERETIC_PRIEST_SLACK_PX),
##              cast_range_px (another heretic this near, nothing between), heal_hp (the most wounded one in range: the lowest HP share),
##              shield_hp / shield_ticks (none wounded: a shield on the nearest engaged one without one, absorbing that much damage);
##              the elite's shield goes on up to elite_shields engaged ones in range at once
## R75 (● §9: the corrupted of the second dungeon, appended; their spawn mix is "dungeon2"):
##   hound      comes `pack` at a time, each to its own side of the target flank_px out; crouches within charge_range_px and lunges like the
##              flagellant's charge (charge_speed, charge_px, hit_radius_px; wall_stun 0: a wall only stops it); the elite lunges twice;
##              after its (last) lunge it stands where it is for `rest` ticks of its cooldown; a fierce one (HereticSim.fierce: an ambush's, a howling
##              leader's) has fierce_cooldown in the cooldown's place
##   bloated    walks up; within burst_range_px it swells for its telegraph and bursts: `damage` on every player up and every other heretic within burst_radius_px, and a
##              corruption pool (pool_radius_px, an elite's elite_pool_radius_px; pool_damage every pool_interval ticks for pool_ticks); killed,
##              its body swells death_swell ticks and bursts the same
##   root       stands on corrupted floor and never moves; spits along its aim (locked when the telegraph starts): bolt_speed, bolt_range_px;
##              the elite elite_shots spits elite_spread_deg apart; a miner's pickaxe on or next to its tile digs it out for dig_damage
## The third dungeon's (○ docs/design/foes.md 8, appended; their spawn mix is "dungeon3"; names and pictures borrowed for now):
##   horned     half of a blow that comes at it from the side it looks to is lost on its shield (HereticSim.guards, GUARD_PCT); it turns with its target,
##              but not in an attack; every slam_every-th attack is the heavy one: a circle slam_radius_px wide slam_ahead_px in front of it fills for
##              slam_telegraph ticks, slam_damage lands in it, and it stands slam_recover ticks as it stood; the elite slams twice before it stands
##   shadow     within vanish_range_px it is gone (`gone` ticks: nothing meets it) and a circle strike_radius_px wide lies behind_px behind its target, by a
##              wall beside him; there it stands from then on, and strikes as the telegraph ends, unless a blow meets it first; the elite does so twice
##   scorcher   keeps its distance as the firebomb does; a line of line_spots circles (the firebomb's fires, line_gap_px apart, the middle one on its
##              target) fills, `damage` lands in them all as what flies does, and they burn (fire_damage a pulse); the elite's is a cross of two lines
const HERETIC_KINDS: Dictionary[StringName, Dictionary] = {
	&"knife": {"hp": HERETIC_HP, "damage": HERETIC_DAMAGE, "speed": HERETIC_SPEED, "sight_px": HERETIC_SIGHT_PX,
		"telegraph": HERETIC_TELEGRAPH_TICKS, "cooldown": HERETIC_ATTACK_COOLDOWN_TICKS, "recover": 0,
		"attack_range_px": HERETIC_ATTACK_RANGE_PX, "elite_gap": 18},
	&"crossbow": {"hp": 28, "damage": 10, "speed": 40.0, "sight_px": 144.0, "telegraph": 40, "cooldown": 100, "recover": 18,
		"keep_min_px": 64.0, "keep_max_px": 120.0, "bolt_speed": 170.0, "bolt_range_px": 168.0, "elite_shots": 3, "elite_gap": 10},
	&"firebomb": {"hp": 32, "damage": 4, "speed": 40.0, "sight_px": 128.0, "telegraph": 36, "cooldown": 150, "recover": 18,
		"keep_min_px": 48.0, "keep_max_px": 96.0, "fire_radius_px": 20.0, "fire_ticks": 4 * 60, "fire_interval": 30, "elite_gap": 16},
	&"flagellant": {"hp": 44, "damage": 16, "speed": 44.0, "sight_px": 112.0, "telegraph": 36, "cooldown": 90, "recover": 0,
		"charge_range_px": 96.0, "charge_speed": 168.0, "charge_px": 128.0, "hit_radius_px": 10.0, "wall_stun": 100, "elite_gap": 18},
	&"priest": {"hp": 24, "damage": 0, "speed": 42.0, "sight_px": 128.0, "telegraph": 40, "cooldown": 240, "recover": 16,
		"keep_px": 80.0, "cast_range_px": 112.0, "heal_hp": 14, "shield_hp": 16, "shield_ticks": 10 * 60, "elite_shields": 3},
	&"hound": {"hp": 22, "damage": 10, "speed": 80.0, "sight_px": 144.0, "telegraph": 22, "cooldown": 75, "recover": 0, "pack": 3,
		"flank_px": 30.0, "charge_range_px": 46.0, "charge_speed": 210.0, "charge_px": 60.0, "hit_radius_px": 10.0, "wall_stun": 0,
		"rest": 36, "elite_gap": 14, "fierce_cooldown": 44},
	&"bloated": {"hp": 60, "damage": 18, "speed": 26.0, "sight_px": 144.0, "telegraph": 48, "cooldown": 60, "recover": 0,
		"burst_range_px": 24.0, "burst_radius_px": 32.0, "death_swell": 30, "pool_radius_px": 22.0, "elite_pool_radius_px": 34.0,
		"pool_ticks": 6 * 60, "pool_interval": 30, "pool_damage": 4},
	&"root": {"hp": 48, "damage": 10, "speed": 0.0, "sight_px": 152.0, "telegraph": 40, "cooldown": 100, "recover": 18,
		"bolt_speed": 130.0, "bolt_range_px": 168.0, "elite_shots": 3, "elite_spread_deg": 16.0, "dig_damage": 40},
	&"horned": {"hp": 50, "damage": 16, "speed": 38.0, "sight_px": 144.0, "telegraph": 36, "cooldown": 60, "recover": 14,
		"attack_range_px": HERETIC_ATTACK_RANGE_PX, "slam_every": 2, "slam_damage": 26, "slam_telegraph": 50, "slam_recover": 90,
		"slam_ahead_px": 16.0, "slam_radius_px": 26.0},
	&"shadow": {"hp": 45, "damage": 16, "speed": 54.0, "sight_px": 160.0, "telegraph": 54, "gone": 36, "cooldown": 110, "recover": 30,
		"vanish_range_px": 104.0, "behind_px": 12.0, "strike_radius_px": 24.0},
	&"scorcher": {"hp": 60, "damage": 18, "speed": 40.0, "sight_px": 144.0, "telegraph": 48, "cooldown": 150, "recover": 18,
		"keep_min_px": 48.0, "keep_max_px": 96.0, "line_spots": 3, "line_gap_px": 34.0, "fire_damage": 4},
}
## PROVISIONAL (● §9 R75 "정예 … 보상이 더 크다"; the rows are not in the docs): what a corrupted elite's kill drops (HERETIC_ELITE_DROPS' form); an
## ordinary one drops nothing, like a heretic, and a bloated one that bursts by itself leaves nothing.
const CORRUPTED_ELITE_DROPS: Array = [[&"money", 20], [&"ore_silver", 1], [ANY_CRYSTAL, 1]]
## R89: a drop row's item that is one of the element crystals (Element.elite_crystal).
const ANY_CRYSTAL: StringName = &"any_crystal"
## PROVISIONAL (○ docs/design/foes.md 8): an elite's of the third dungeon. With its ore sold (4) all of an hour's elites are 2,325 money, under the 2,400 of
## docs/design/spine.md (docs/design/balance.md, #1472; 28 was over it).
const THIRD_ELITE_DROPS: Array = [[&"money", 26], [&"ore_third", 1], [ANY_CRYSTAL, 1]]
## PROVISIONAL (○ docs/design/foes.md 8, half): how much of a blow from in front the horned one's shield lets through.
const GUARD_PCT: int = 50
## ● R124 (Talents, docs/design/gear-late.md "가"), the numbers PROVISIONAL: so many elites of a kind open its two; cutting one in takes so many silver ingots
## and crystals of any kind. LEADER: ordinary foes so near (px, 3 tiles) a kill cower so long, each once in its life. FANGS: a blow within SLIP ticks of a foe's blow that passed through his dash,
## or that he dashed from while it was on its way, has an ordinary foe stand still so long, or the nearest in COWER px if it falls. WIDE: ticks a pool no farther than POOL px (3 tiles) from him loses beside its own one. SCATTERED: how far a foe sees him so near a pool, in percent. HIDDEN: how far off he is told of an elite. SPITS: so near him a foe's
## bolt goes at so much of its speed.
const TALENT_ELITES: int = 3
## ○ docs/design/gear.md "룬" (RuneStone): the gear from this tier up has the place for a rune stone, and so many lie in one slot.
const STONE_TIER: int = 2
const STACK_RUNE: int = 5
const TALENT_MARKS_TILES: int = 24
const TALENT_DRAG_PX: float = 48.0
const TALENT_DRAG_PCT: int = 60
const TALENT_INGOTS: int = 1
const TALENT_CRYSTALS: int = 2
const TALENT_COWER_PX: float = 48.0
const TALENT_POOL_PX: float = 48.0
const TALENT_COWER_TICKS: int = 60
const TALENT_SLIP_TICKS: int = 90
const TALENT_FANGS_TICKS: int = 40
const TALENT_DRIES: int = 1
const TALENT_HIDDEN_PCT: int = 50
## Named elites (○ docs/design/foes.md, 발굴 1; Arena.tricks_on): half the elites of each kind have this trick in place of the
## kind's first one (HERETIC_KINDS elite_*), rolled from the id; their HP and drops are the same. PROVISIONAL, all of it (px, ticks):
##   knife      after its slash it leaps leap_px back over leap ticks (the crouch and the leap fit into the slash's own frames: NetCombat.sample_foe counts on
##              that) and is ready again after `cooldown`
##   crossbow   `shots` bolts at once, spread_deg apart
##   firebomb   a player nearer than near_px (all of it burns): `spots` fires round itself, ring_px away, for `burn` ticks: out for a second
##              before the next ones
##   flagellant once at hp_pct of its HP: its crouch is `telegraph` long, and a wall stuns it stun_pct percent as long
##   priest     raises one fallen ordinary heretic in its cast range at hp_pct of its HP, once in its life; then its glow is out
##   hound      killed, the hounds within calm_px that see it cower for calm ticks
##   bloated    `spots` small pools of pool_px, ring_px away, in place of the one
##   root       brought down to two thirds and to one third of its HP it sinks for `sink` ticks and comes up on corrupted ground reach_from to
##              reach_to tiles away; purified (or built on) meanwhile, or none there: it stays
const HERETIC_TRICKS: Dictionary[StringName, Dictionary] = {
	&"knife": {"leap_px": 32.0, "leap": 12, "cooldown": 24},
	&"crossbow": {"shots": 3, "spread_deg": 16.0},
	&"firebomb": {"near_px": 46.0, "spots": 8, "ring_px": 34.0, "burn": 140},
	&"flagellant": {"hp_pct": 50, "telegraph": 24, "stun_pct": 200},
	&"priest": {"hp_pct": 50},
	&"hound": {"calm_px": 128.0, "calm": 3 * 60},
	&"bloated": {"spots": 3, "ring_px": 26.0, "pool_px": 16.0},
	&"root": {"sink": 60, "reach_from": 2, "reach_to": 6},
}
## PROVISIONAL (● gameplay-design §8 R73: each class's answer to one heretic kind, the 15 skills otherwise as they are; the numbers and the
## edges are not in the docs). Offline only (the kinds are: a session has no crossbow, firebomb, flagellant or priest).
## - TAUNT_PULLS_KEEPERS (paladin → crossbow): a crossbow, firebomb or priest taunted onto its target (Config.SKILLS taunt) stops keeping its
##   distance and walks up to TAUNT_PULL_CLOSE_PX (the knife's reach) before it shoots, throws or casts; blocked, it acts from where it stands.
## - PIERCE_BREAKS_SHIELD (archer → the priest's shield): the piercing arrow breaks a heretic's shield whole and all its damage reaches the HP.
## - HOLY_DOUSES_FIRE (cleric → firebomb): the holy burst puts out every burning ground whose circle meets its own, nothing blocking between.
## - ROCKS_DAZE_CHARGE (miner → flagellant): a flagellant the rockfall hits in its attack is stunned its kind's wall_stun (as when it runs into
##   a wall) instead of the rocks' stun; ROCKS_DAZE_IN_CROUCH counts its crouch too ("돌진 중": the rocks fall 0.8 s after the press, so
##   who presses as he sees it crouch meets the run, and who presses before that the crouch).
## - POISON_BLOCKS_PRIEST (herbalist → the priest's heal): a poisoned heretic is never chosen for a priest's heal or shield, and a cast whose
##   heretic got poisoned meanwhile fizzles.
const TAUNT_PULLS_KEEPERS: bool = true
const TAUNT_PULL_CLOSE_PX: float = 22.0
const PIERCE_BREAKS_SHIELD: bool = true
const HOLY_DOUSES_FIRE: bool = true
const ROCKS_DAZE_CHARGE: bool = true
const ROCKS_DAZE_IN_CROUCH: bool = true
const POISON_BLOCKS_PRIEST: bool = true
## PROVISIONAL (docs/design/combat.md §6, the answers to dungeon 2's kinds; sessions too, the host decides):
## - SWEEP_TRIPS_HOUND_TICKS (herbalist → hound): a hound in its crouch or its leap in the sweep's arc, up to SWEEP_TRIPS_HOUND_PX off (it crouches
##   within charge_range_px: farther than the blade hurts), drops it and lies stunned this long (0 = off).
## - BURST_HURTS_FOES (bloated → its own pack): a bloated one's burst hurts the heretics and corrupted in its circle as it does the players
##   (credited to who killed it; one that bursts by itself, to nobody); another bloated one it kills swells in turn. Not a leader.
const SWEEP_TRIPS_HOUND_TICKS: int = 45
const SWEEP_TRIPS_HOUND_PX: float = 48.0
const BURST_HURTS_FOES: bool = true
## PROVISIONAL (○ docs/design/foes.md, "적끼리 맞는다"; sessions too, the host decides): a flagellant's run hurts the heretics and corrupted it runs through as
## it does a player, each once a run, and goes on (credited to whom it runs at: he drew it there). Not a hound's leap.
const CHARGE_HURTS_FOES: bool = true
## PROVISIONAL (○ docs/design/foes.md, "적이 바위를 친다"; sessions too, the host decides): in the dungeons the rock a flagellant runs into comes down, and so does the one tile of it nearest
## to a bloated one that bursts, of those its burst reaches; ore in it falls. Not iron (the miner's), bedrock, what was built or a torch
## hangs on, nor within BOSS_ROCK_TILES of a boss's room, nor round the buried room before somebody has dug into it. Counted (30 runs of ten minutes, an ordinary hand that knows nothing of
## it, the new worlds): 4.0 tiles in the first dungeon (1 to 9), 7.4 in the second (2 to 14), in a fight mostly one, and no new way in any.
const FOES_BREAK_ROCK: bool = true
const BOSS_ROCK_TILES: int = 2
## So long after the burst, that it is seen to come of it (what is run into comes down at once).
const BURST_ROCK_TICKS: int = 8
## PROVISIONAL (○ docs/design/foes.md, "침이 부푼 자를 터뜨린다"; sessions too, the host decides): a root's spit that meets a bloated one on its way ends in its
## belly, and that one swells and bursts as a killed one does (credited to whom the root spat at: he had it stand there). Past any other foe it flies on, and past the last of an ambush that
## has not begun an attack yet (HereticSim.untried): without that it was burst so, its reward given for nothing, in 21 of 80 ambushes of AMBUSH's own order (an ordinary hand that knows
## nothing of this, silver, the new worlds).
const SPIT_BURSTS_BLOATED: bool = true
## IMPL (2-3): a priest between keep_px and keep_px + HERETIC_PRIEST_SLACK_PX from its target stands (casts); a heretic backing off walks
## toward a point this far straight behind it; a priest's heal shows on the one it lands on this many ticks (HereticSim.heal_ticks; a
## shield shows while it lasts).
const HERETIC_PRIEST_SLACK_PX: float = 24.0
const HERETIC_BACK_OFF_AIM_PX: float = 32.0
const HERETIC_HEAL_SHOW_TICKS: int = 30
## PROVISIONAL (○ §9 "종류마다 섞이는 비율"): the weights a spawn's kind is drawn by, per place: the surface by day, the surface by night, the
## dungeon. A kind left out (or 0) never spawns there.
const HERETIC_MIX: Dictionary[String, Dictionary] = {
	"surface_day": {&"knife": 5, &"crossbow": 2, &"firebomb": 1, &"flagellant": 1, &"priest": 1},
	"surface_night": {&"knife": 3, &"crossbow": 2, &"firebomb": 2, &"flagellant": 2, &"priest": 1},
	"dungeon": {&"knife": 4, &"crossbow": 2, &"firebomb": 1, &"flagellant": 2, &"priest": 1},
	"dungeon2": {&"hound": 3, &"bloated": 3, &"root": 4},
	"dungeon3": {&"horned": 4, &"shadow": 3, &"scorcher": 3},
}
## PROVISIONAL (● §9 R70 the elite: "체력이 많고 몸이 조금 크며 색이 다르다 … 보상이 더 크다", where: "정예는 지상에서는 밤에만, 던전에서는 깊은
## 곳에"; the numbers are ○): an elite has HERETIC_ELITE_HP_PCT percent of its kind's HP; a spawn is an elite at HERETIC_ELITE_PCT_NIGHT percent on
## the surface at night (never by day) and at HERETIC_ELITE_PCT_DEEP percent in the dungeon on a spawn tile at least HERETIC_ELITE_DEEP_TILES
## walking tiles from the arrival (the spawn tiles start at HERETIC_SPAWN_ARRIVAL_MIN_TILES); its kill drops HERETIC_ELITE_DROPS ([item, count]
## rows: money; an ordinary heretic drops nothing, as before). Drawn ~1.2x and recoloured (actors/heretic.gd).
const HERETIC_ELITE_HP_PCT: int = 200
const HERETIC_ELITE_PCT_NIGHT: int = 20
const HERETIC_ELITE_PCT_DEEP: int = 30
const HERETIC_ELITE_DEEP_TILES: int = 30
## PROVISIONAL (docs/design/foes.md 5): after an elite spawns, no other on that map for this long, so hunting nothing but elites stays under
## the income ceilings of docs/design/spine.md (alone; without it, --rest=0, 1,028 and 3,493 money an hour in the dungeons). That rests on
## HERETIC_ELITE_PCT_DEEP being 30 and on the rest being counted down before the tick's spawn try (Arena.step): change either and count again
## (tools/elite_income.gd: every foe falls as it comes, the mean of eight seeds). With 1, 2, 3, 5
## players (more are as 5), the whole party's: the surface 308, 326, 337, 379 (the night's third of an hour); dungeon 1 656, 744, 791, 876; dungeon 2
## 1,568, 1,603, 1,785, 1,908; the wide ones 648 to 893 and 1,618 to 1,955. Each one's share falls, but the money lies on the ground for whoever takes
## it: one who gets it all among five has 23, 34 and 22% more than alone.
const HERETIC_ELITE_REST_TICKS: int = 30 * 60
## PROVISIONAL (○ docs/design/foes.md, 발굴 2): the ambush rooms (Ambush). AMBUSH: who comes for one player, by dungeon, the
## last an elite; more players (HERETIC_PER_PLAYER_PCT) repeat the row before it. Sprung on the middle (that many tiles round it), the first comes
## AMBUSH_WARN_TICKS later and the others AMBUSH_GAP_TICKS apart, so that one alone can meet them one or two at a time (in the second dungeon many at a
## time: AMBUSH_TOGETHER); from AMBUSH_FROM_TILES steps outside the room, out of the AMBUSH_ABREAST nearest places nobody sees. Then the room rests, counted while someone is on the map.
## Measured with tools/ambush_bot.gd, which never dodges and uses no skill or potion (five classes, four seeds each), waiting in the room's middle /
## in its corner: alone with the iron gear it lived through 13 / 16 of 20 in dungeon 1 (basic gear 13 / 16). Every fight was over within a minute.
const AMBUSH: Dictionary[int, Array] = {MAP_DUNGEON: [&"knife", &"crossbow", &"flagellant"], MAP_DUNGEON2: [&"hound", &"root", &"hound", &"root", &"hound", &"hound",
	&"hound", &"root", &"hound", &"root", &"hound", &"bloated"],
	MAP_DUNGEON3: [&"horned", &"shadow", &"shadow", &"scorcher"]}
## PROVISIONAL (○ 총괄, docs/design/foes.md "날마다 다른 매복"): the other orders a dungeon's ambush comes in, by turns with AMBUSH's from the day after its world first
## beat one there (Ambush.order_on). One is told from another by who comes first, and by the words as it is sprung (NamesKo.AMBUSHED_BY). The last is the elite: no hound
## (DayFights takes an elite hound for a pack's leader), and no priest, who hurts nobody alone. "together" come at a time (without: as AMBUSH_TOGETHER), "gap" ticks
## apart (without: as AMBUSH_GAPS; never fewer). The slow bodies set out so long before the hounds that they are in the room first in 33 of 40 rooms, else about with
## them. HP lost alone (a bot with Ambush.always, the new worlds, six classes, 72 fights a number), AMBUSH's own last: dungeon 1, iron, a novice 21.3, 21.1, 22.7; dungeon
## 2, silver over iron, who heeds half the warnings 57.9, 53.7, 55.8, a novice 96.2, 89.6, 96.5.
const AMBUSH_OTHERS: Dictionary[int, Array] = {
	MAP_DUNGEON: [
		{"kinds": [&"priest", &"flagellant", &"crossbow"]},
		{"kinds": [&"firebomb", &"flagellant", &"firebomb"]}],
	MAP_DUNGEON2: [
		{"kinds": [&"root", &"root", &"root", &"root", &"hound", &"hound", &"hound", &"hound", &"hound", &"hound", &"hound", &"root"], "together": 4},
		{"kinds": [&"bloated", &"bloated", &"bloated", &"bloated", &"hound", &"hound", &"hound", &"root", &"hound", &"hound", &"hound", &"root", &"hound", &"bloated"], "together": 4, "gap": 4 * 60}],
	MAP_DUNGEON3: [
		{"kinds": [&"shadow", &"shadow", &"shadow", &"shadow", &"shadow", &"horned"]},
		{"kinds": [&"scorcher", &"shadow", &"scorcher", &"shadow"], "together": 1}]}
const AMBUSH_MIDDLE_TILES: int = 1
## PROVISIONAL (○ 총괄, docs/design/foes.md "한 물결 더"): an ambush beaten there leaves a ring on the room's middle for AMBUSH_MORE_TICKS. Whoever steps on it, all who stand being in the
## room, calls the next of the orders, as often in a row as there are numbers here: so much silver ore lies on the ring when that wave is beaten. While the elites rest it is a promise,
## kept as they have rested. Once a day (Ambush.called_day): who called it in both rooms whenever they had rested would have half as much silver again (the ceiling, where
## each falls as he comes: 80 ore an hour from the elites, with this 121, once a day 94).
const AMBUSH_MORE: Dictionary[int, Array] = {MAP_DUNGEON2: [1, 2]}
const AMBUSH_MORE_TICKS: int = 20 * 60
const AMBUSH_WARN_TICKS: int = 60
const AMBUSH_GAP_TICKS: int = 240
## The second dungeon's comes AMBUSH_TOGETHER at a time, AMBUSH_GAPS apart, each from another side (of the AMBUSH_SIDES nearest places); its hounds are
## fierce (HERETIC_KINDS fierce_cooldown), and its roots come up in the room itself, on corrupted ground (purified: a hound comes instead), AMBUSH_ROOT_OFF_PX
## from everybody. Measured alone with the silver weapon, the iron armour and no potion (tools/ambush_bot.gd, the wide dungeon, 120 fights a row): who heeds
## half the warnings (--minds=0.5) wins 95% and loses 54 HP, no class wins fewer than 91%; who never dodges wins 51%. Seven at a time: 88% and 66 (the herbalist).
## The third's come two at a time and AMBUSH_GAPS apart: each of its kinds is a fight by itself, and two of them ask two things at once; the scorchers one by one, for two fires at
## once leave no ground to stand on. Measured alone, silver, no potion, who heeds half the warnings (five classes, nine worlds, 45 fights each): won 44, 45, 44, HP lost 34.5, 49.7,
## 28.3 by order; the second dungeon's by the same hand 179 of 180, 39. Six in a wave and 8 seconds between two pairs: 34, 58 and 41 of 60.
const AMBUSH_TOGETHER: Dictionary[int, int] = {MAP_DUNGEON2: 6, MAP_DUNGEON3: 2}
const AMBUSH_GAPS: Dictionary[int, int] = {MAP_DUNGEON2: 3 * 60, MAP_DUNGEON3: 10 * 60}
const AMBUSH_SIDES: int = 60
const AMBUSH_ROOT_OFF_PX: float = 56.0
## So many of a crowd (an ambush's of the second dungeon, a howling pack's: HereticSim.crowd) warn one player at a time (Arena._has_turn).
const CROWD_AT_ONCE: int = 3
const AMBUSH_REST_TICKS: int = 10 * 60 * 60
const AMBUSH_FROM_TILES: Array[int] = [4, 18]
const AMBUSH_ABREAST: int = 4
const AMBUSH_WAY_TILES: int = 900
## With no way in so many times in a row, AMBUSH_GAP_TICKS apart, the rest of the wave gives up.
const AMBUSH_SHUT_OUT: int = 3
## One of the wave that lost sight of its prey walks on this long before it looks again (but for who is within AMBUSH_CLOSE_PX; and a blow has it look
## at once): at a corner that hid and showed him by turns it stood for good. What it then loses counts only so long after the loss before.
const AMBUSH_BLIND_TICKS: int = 60
## Having lost it so many times without a blow of its own between, on its march or at rest in the room, it goes to where it last saw it instead, with eyes for nobody farther off for so
## long; nobody there, back to its own place in the room (HereticSim.post), if the way stays open: one shut in its face leaves it there, as on any
## march. After twice as many it goes no farther and is as any other from there on.
const AMBUSH_LOSSES: int = 3
const AMBUSH_SEEK_TICKS: int = 180
## The way back to its march for one that was drawn off (WayMap): so many tiles of the map are looked at a tick, at most MARCH_MAP_TILES in all (a
## wide dungeon has 6,120; a wave shares one map and waits 10 ticks at most, but each that seeks where it last saw its prey has its own, one after
## the other: five of them in the widest wait up to 44), and from the wave's middle to its own place at most MARCH_LAST_TILES.
const MARCH_MAP_STEP: int = 250
const MARCH_MAP_TILES: int = 8000
const MARCH_LAST_TILES: int = 100
## A map nobody has asked for so long is dropped.
const MARCH_MAP_REST_TICKS: int = 600
const AMBUSH_CLOSE_PX: float = 2.0 * TILE
## PROVISIONAL (○ docs/design/foes.md, 다음 발굴): the second dungeon's roaming pack (Roamers): an elite hound and ROAM_PACK more, the first ROAM_FIRST_TICKS
## after somebody came down (before anything else, or the cap is full and none ever comes to who kills nothing), the next ROAM_REST_TICKS after the leader
## fell, at least ROAM_FAR_PX from everybody. They walk at ROAM_PACE of a hound's speed (80 px/s; a player walks 72) and stand ROAM_STANDS_TICKS in each room.
## The leader growls every ROAM_GROWL_TICKS as it goes, heard as if ROAM_CARRY of the way off (Sfx.REACH_PX 360: so out to 600 px, where the screen shows 240
## aside and 135 up). The search for a way takes ROAM_STEP_TILES a tick.
const ROAM: bool = true
const ROAM_FIRST_TICKS: int = 6 * 60
const ROAM_REST_TICKS: int = 3 * 60 * 60
const ROAM_PACK: int = 4
## A room with so many corrupted tiles is a den: a pack comes up nowhere else (Roamers.is_den). Of 40 worlds 35 (the old size) and 38 (the wide one)
## have one or more, mostly two or three.
const ROAM_DEN_TILES: int = 5
## Once it has seen somebody the leader howls: ROAM_CALL_TICKS later ROAM_CALLED more come from behind him (Roamers._howl).
## Measured as AMBUSH_TOGETHER (tools/roam_bot.gd): 96%, 27 HP, no class fewer than 87%; who never dodges 67%. Eight called: 88%, 36 HP, the miner 66%.
const ROAM_CALLED: int = 6
const ROAM_CALL_TICKS: int = 60
const ROAM_FAR_PX: float = 288.0
const ROAM_PACE: float = 0.55
const ROAM_STANDS_TICKS: int = 4 * 60
const ROAM_GROWL_TICKS: int = 4 * 60
const ROAM_CARRY: float = 0.6
const ROAM_STRAY_PX: float = 5.0 * TILE
## So far behind the one before it each of the others walks, and so far from each other they stand (a hound is two tiles long).
const ROAM_APART_TILES: int = 3
const ROAM_APART_PX: float = 2.0 * TILE
## PROVISIONAL (○ 총괄, docs/design/foes.md "부푼 자의 무리"): every so many days its leader drives bloated ones (Roamers.drives_on): not three, or the days of the
## ambush's orders and MixedDay.EVERY would always meet the same. At their own speed (px/s), so near one behind the other: burst_radius_px reaches the next one,
## not the one after it, and at 18 of 60 HP a burst fells only who was hurt before. Measured (tools/roam_bot.gd, the wide dungeon, silver, five classes x 12 worlds):
## the longest chain of a fight one body in 90 of 120, two in 25, three in 2 (48 px apart, four called instead of six: 105, 4, 0); HP lost, the hounds' and theirs, 31 and 27 for who
## heeds half the warnings, 90 and 54 for a novice. With no hound at their head whoever shoots is never touched, and one who strikes gets no elite: it bursts.
const ROAM_DRIVE_EVERY: int = 2
const ROAM_DRIVE_APART_PX: float = 22.0
const ROAM_DRIVE_SPEED: float = 26.0
const ROAM_SEEK_TILES: int = 6000
const ROAM_STEP_TILES: int = 250
## PROVISIONAL (○ docs/design/foes.md, 발굴 5): the second dungeon's sealed tomb (Tomb), once a world. TOMB_FOOTPRINT tiles, two of floor
## round it in a room of TOMB_ROOM_MIN. F twice within TOMB_SURE_TICKS opens it; TOMB_RISE_TICKS later TOMB_PACK foes (TOMB_TURNS) for one player (TOMB_PER_PLAYER_PCT
## percent more for each of the others, TOMB_PLAYERS_MAX at most) come up round it, none nearer to a player than TOMB_CLEAR_PX while there is room; TOMB_PACKS packs in all, the next
## TOMB_RISE_TICKS after the one before is dead or TOMB_PACK_TICKS after it came (TOMB_CROWD), an elite root with the last. The root dead, it is won, and TOMB_REWARD
## lies before the tomb. tools/tomb_bot.gd in iron, five classes with 4 worlds each, one who never dodges / one who does: 5 x 3 won 19 and 20 of 20 in
## half a minute, 125 and 39 HP lost; 4 x 3 19 and 20, 91 and 27; 6 x 3 14 and 20, 164 and 63.
const TOMB_FOOTPRINT: Vector2i = Vector2i(3, 2)
const TOMB_ROOM_MIN: Vector2i = Vector2i(7, 6)
const TOMB_SURE_TICKS: int = 5 * 60
const TOMB_RISE_TICKS: int = 90
const TOMB_PACK: int = 5
## PROVISIONAL (○ 총괄, docs/design/foes.md "봉인된 무덤"): who its packs are of, each over and over: as it is found, then each time it was brought back the next
## of these, and round again (Tomb.turn_of). One is told from another by the first press's words (NamesKo.TOMB_INSIDE). HP lost alone, next to the hounds' (a bot in iron,
## five classes, 80 fights each; +- one standard error): the bloated +3.5 +-4.0, a root to four hounds -4.4 +-3.4; a novice +11.1 +-5.2 and -21.9 +-4.9, who
## falls in 24, 10 and 11 of the 80. By turns hounds and bloated, or roots, were much easier (a novice 42 and 38 less).
const TOMB_TURNS: Array = [[&"hound"], [&"bloated"], [&"root", &"hound", &"hound", &"hound", &"hound"]]
## Measured (tools/party_bot.gd, seeds 1-17, the basic gear and the iron): with HERETIC_PER_PLAYER_PCT's 25 a player of two lost half of what one alone
## does, of four a sixth; with 100 as much, or half.
const TOMB_PER_PLAYER_PCT: int = 100
const TOMB_PLAYERS_MAX: int = 4
## With more than so many of its packs still up the next pack waits past its time: thirty at once is the most, whoever is slow (one alone never has more).
const TOMB_CROWD: int = 10
const TOMB_PACKS: int = 3
## Of a pack TOMB_ABREAST come up every TOMB_STAGGER_TICKS, TOMB_APART tiles (across, down) from the others while there is room, or it is one heap.
const TOMB_ABREAST: int = 2
const TOMB_STAGGER_TICKS: int = 20
const TOMB_APART: Vector2i = Vector2i(3, 2)
const TOMB_PACK_TICKS: int = 12 * 60
const TOMB_CLEAR_PX: float = 40.0
const TOMB_REWARD: Array = [[&"ore_silver", 4], [ANY_CRYSTAL, 1], [ANY_CRYSTAL, 1]]
## PROVISIONAL (○ docs/design/gear-late.md, 빈 무덤): the crystals that bring an empty one back (Tomb.renew): two more than come out of it, the reward's and
## its elite root's.
const TOMB_CRYSTALS: int = 5
## The tomb's root, brought back at the relic bench with a vow on the fight for it (VOWS, Crafting.Recipe.tomb).
const TOMB_ROOT: StringName = &"tomb_root"
const TOMB_LIGHT_RADIUS_PX: int = 40
const TOMB_LIGHT_ENERGY: float = 0.6
## PROVISIONAL (○ docs/design/foes.md, 다음 발굴): the saint's breath (Breath) in the second dungeon while it sleeps: the first BREATH_FIRST_TICKS after somebody
## came down, then every BREATH_EVERY_TICKS, once tainted floor is in view within BREATH_REACH_PX of a player no waking enemy is within BREATH_FIGHT_PX
## of. At most BREATH_SPOTS circles for each and BREATH_MOST in all, BREATH_APART_PX apart; each fills up for BREATH_RISE_TICKS, then lies BREATH_LIES_TICKS as
## a pool. Its harm to one who stands in it to the end, unarmoured, is no more than one healing potion gives back (POTION_HEAL_HP). Counted over 20 walks
## from the way in to the saint's door (11 s in the middle, the wide dungeon): with a first after 10 s and one in 40 s six saw none, with these all saw one, and
## hardly any was hurt (0.2 pulses); with 7 s of mining in every 12, two breaths in 43 s and 1.5 pulses for one who minds nothing, 0.5 for one who steps aside.
const BREATH: bool = true
const BREATH_FIRST_TICKS: int = 3 * 60
const BREATH_EVERY_TICKS: int = 20 * 60
const BREATH_RISE_TICKS: int = 60
const BREATH_LIES_TICKS: int = 5 * 60
const BREATH_INTERVAL_TICKS: int = 30
const BREATH_DAMAGE: int = 3
const BREATH_POOL_PX: float = 16.0
const BREATH_REACH_PX: float = 104.0
const BREATH_FIGHT_PX: float = 192.0
const BREATH_APART_PX: float = 30.0
const BREATH_SPOTS: int = 8
const BREATH_MOST: int = 16
## PROVISIONAL (○ docs/design/foes.md "큰 숨"): on half of the days (Breath.great_on) it comes up in one circle instead, as wide as the saint's slam and as far from him as
## the saint then stands: whoever fights from afar met that circle for the first time in the saint's room. It fills up as long as the small ones, strikes once and
## leaves nothing. Its middle lies NEAR to FAR px from him, where the straight way out is open, for ROOM px beyond the rim too, and ends at nobody asleep
## (FOES_PX). Its harm and how seldom it comes: counted, so that who heeds no circle loses in ten minutes of such a day what he does on a day of the small ones, going
## about (4.6 HP for 3.2, an error of 1.2 on the difference) as well as digging in one place (28 for 65).
const BREATH_GREAT_PX: float = 48.0
const BREATH_GREAT_DAMAGE: int = 6
const BREATH_GREAT_EVERY_TICKS: int = 80 * 60
const BREATH_GREAT_NEAR_PX: float = 20.0
const BREATH_GREAT_FAR_PX: float = 34.0
const BREATH_GREAT_ROOM_PX: float = 16.0
const BREATH_GREAT_FOES_PX: float = 80.0
## PROVISIONAL (○ docs/design/foes.md, 발굴 4): the first dungeon's chapel (Chapel): an elite priest and CHAPEL_FLOCK (one
## more for every two players after the first) pray in a ring of CHAPEL_RING_PX and see nobody until one of them is hit or someone comes within
## CHAPEL_WAKE_PX. From the first time someone sees them the prayer takes CHAPEL_PRAYER_TICKS: the priest dead before that, the others stand
## stunned for CHAPEL_LOST_TICKS; done, all of them have a priest's shield. CHAPEL_REST_TICKS after they are gone they gather again.
## Measured with tools/chapel_bot.gd, which goes straight for the priest, never dodges and uses no skill or potion (five classes, eight seeds
## each): alone it lived through 39 of 40 with the iron gear (the archer 7 of 8) and 29 of 40 with the basic (the cleric 2 of 8, the archer 5);
## the prayer was done in 2 of the 80, else the priest was dead after 3 to 11 seconds.
const CHAPEL_FLOCK: Array[StringName] = [&"knife", &"flagellant", &"knife"]
const CHAPEL_RING_PX: float = 26.0
const CHAPEL_WAKE_PX: float = 3.0 * TILE
const CHAPEL_SEEN_PX: float = 12.0 * TILE
const CHAPEL_PRAYER_TICKS: int = 12 * 60
const CHAPEL_LOST_TICKS: int = 3 * 60
const CHAPEL_REST_TICKS: int = 10 * 60 * 60
## PROVISIONAL (docs/design/foes.md, 발굴 "오늘의 표적", ○): DayMark: how many places of each dungeon the elite of the day has to stand on by turns,
## and how far apart (tiles). It shares the elites' rest (HERETIC_ELITE_REST_TICKS) and comes once a day.
const DAY_MARK_PLACES: int = 5
const DAY_MARK_APART_TILES: int = 8
## PROVISIONAL (○ docs/design/foes.md, 발굴 3): the procession (Procession): one night in PROCESSION_EVERY_DAYS from day
## PROCESSION_FROM_DAY on, PROCESSION_GUARDS (for one player; more by HERETIC_PER_PLAYER_PCT) and an elite priest set out PROCESSION_GAP_TICKS apart. The
## prayer takes PROCESSION_PRAYER_TICKS (a blow on him takes PROCESSION_BLOW_TICKS back) within PROCESSION_NEAR_TILES of the land the light or the village keeps clean; PROCESSION_ASH_TILES round go to ash, up to
## PROCESSION_ASH_MOST tiles not purified yet, of all the prayers together (with that many they do not come). They come from a shrine PROCESSION_FAR_TILES
## from there before a nearer one, and wait while somebody is within PROCESSION_HOLD_PX of it, PROCESSION_HOLD_LOOKS seconds at most. The first search
## for the way goes over PROCESSION_WAY_TILES at most (in vain that takes some 30 ms); a strayed one looks for it every PROCESSION_LOOK_TICKS, and
## after PROCESSION_LOOKS in vain no more. They count toward the night's cap, and come when it is full too.
## Measured with tools/procession_bot.gd (one player alone who waits at the very place, three potions; five classes, eight seeds): the novice, who never
## dodges, stopped 38 of 40 with the basic gear (the archer 6 of 8) and all 40 with the iron, the ordinary hand all 80, in 7 to 20 seconds. What
## there is to it is to find the place in time.
const PROCESSION_FROM_DAY: int = 3
const PROCESSION_EVERY_DAYS: int = 3
const PROCESSION_GUARDS: Array[StringName] = [&"knife", &"crossbow", &"flagellant", &"knife"]
const PROCESSION_GAP_TICKS: int = 36
const PROCESSION_PRAYER_TICKS: int = 40 * 60
const PROCESSION_BLOW_TICKS: int = 60
const PROCESSION_FAR_TILES: float = 16.0
const PROCESSION_HOLD_PX: float = 48.0
const PROCESSION_HOLD_LOOKS: int = 5  # a second apart
const PROCESSION_NEAR_TILES: int = 3
const PROCESSION_THERE_PX: float = 20.0
const PROCESSION_ASH_TILES: int = 2
const PROCESSION_ASH_MOST: int = 60
const PROCESSION_LOOK_TICKS: int = 3 * 60
const PROCESSION_WAY_TILES: int = 8000
const PROCESSION_LOOKS: int = 3
const PROCESSION_TORCH_RADIUS_PX: int = 40
const PROCESSION_TORCH_ENERGY: float = 0.8
## PROVISIONAL (○ docs/design/foes.md, 발굴): the last one of a fight runs for help in the first dungeon (Runner). Two that fell within
## RUNNER_FELL_TICKS and RUNNER_NEAR_PX of him make it a fight; he looks for somebody who has seen nobody at most RUNNER_WAY_TILES of walking away
## (over RUNNER_LOOK_TILES tiles, RUNNER_LOOK_STEP a tick), stands for RUNNER_SHOUT_TICKS (the time to go for him), runs at RUNNER_SPEED (a player: WALK_SPEED) for RUNNER_TICKS at most and calls those within
## RUNNER_NEAR_PX of him once he is RUNNER_THERE_PX from the one he ran to.
const RUNNER_FELL_TICKS: int = 20 * 60
const RUNNER_NEAR_PX: float = 12.0 * TILE
const RUNNER_WAY_TILES: int = 60
const RUNNER_LOOK_TILES: int = 4000
const RUNNER_LOOK_STEP: int = 60
const RUNNER_SPEED: float = 64.0
const RUNNER_SHOUT_TICKS: int = 75
const RUNNER_TICKS: int = 20 * 60
const RUNNER_THERE_PX: float = 2.0 * TILE
## PROVISIONAL: a player so near where he set out (about half a screen) is of that fight, and hears of him.
const RUNNER_HEARD_PX: float = 16.0 * TILE
## PROVISIONAL (docs/design/foes.md "달아나는 자"; by bots, game/tools/hauler_bot.gd): who carries the load of the day (Hauler). His room is HAULER_WAY_TILES of
## walking from where he stands, HAULER_WAY_LEAST at least, one of up to HAULER_WAYS in turn. He sees people HAULER_SEES_PX off (a knife: HERETIC_SIGHT_PX), needs
## HAULER_STARTS_TICKS to shoulder it, runs at HAULER_SPEED (a player: WALK_SPEED) round them by HAULER_ROUND_PX, looking for the way over HAULER_LOOK_TILES tiles,
## HAULER_LOOK_STEP a tick; who is before him within HAULER_STOPPED_PX stops him; at its end he digs for
## HAULER_DIGS_TICKS, dust flying every HAULER_DUST_TICKS, and turns on who comes within HAULER_FOUND_PX; left alone in a fight for HAULER_LEFT_TICKS he is gone. ○ (총괄, 12-30): three iron ores
## and nothing else. Alone in iron, 120 chases each on the wide dungeon: who dashes after him catches him 66% of the time (58 to 75 by class), who only walks 8%.
const HAULER_WAY_TILES: int = 45
const HAULER_WAY_LEAST: int = 20
const HAULER_WAYS: int = 3
const HAULER_SEES_PX: float = 9.0 * TILE
const HAULER_STARTS_TICKS: int = 24
const HAULER_SPEED: float = 110.0
const HAULER_ROUND_PX: float = 4.0 * TILE
const HAULER_LOOK_TILES: int = 6000
const HAULER_LOOK_STEP: int = 300
const HAULER_STOPPED_PX: float = 26.0
const HAULER_DIGS_TICKS: int = 120
const HAULER_DUST_TICKS: int = 15
const HAULER_FOUND_PX: float = 3.0 * TILE
const HAULER_LEFT_TICKS: int = 5 * 60
const HAULER_DROPS: Array = [[&"ore_iron", 3]]
## PROVISIONAL (○ docs/design/foes.md "날마다 하나"): the quiet thing of the day in the second dungeon (DayFind): so much silver ore lies before a rock with
## so many blows in it (all but the last: the cracks at their widest). Worth what the hauler drops (30 at the merchant's), without a fight; the lantern gives nothing.
## And what the load of a pilgrim who went before holds (18).
const DAY_FIND_ORE: int = 1
const DAY_FIND_ROCK_HITS: int = WALL_HITS_ROCK - 1
const DAY_FIND_LOAD: Array = [[&"potion_healing", 1], [&"torch", 2]]
## PROVISIONAL (docs/design/foes.md "사당을 지키는 자들"; by bots, game/tools/shrine_bot.gd): who keep a small shrine of the surface (ShrineWatch), in the order they
## rise, WATCH_FIRST_TICKS after the first blow and then WATCH_GAP_TICKS apart, on corrupted ground within WATCH_FAR tiles of it and WATCH_OFF_PX off everybody.
## One at the first shrine of a world, all of them after it; more for more people (HERETIC_PER_PLAYER_PCT). While one is up it takes WATCH_PCT percent of a blow. ○ (총괄,
## 12-30). Broken, they are stunned for WATCH_LOST_TICKS. No ground for one WATCH_MISSES times, or nobody within WATCH_LEFT_PX: no more come.
const WATCH: Array[StringName] = [&"knife", &"crossbow", &"knife"]
## The same of the heretics' altar in the first dungeon, on any ground, a world's first too: two, as one goes there on the first day (a bot's bare novice
## lost nearly twice as much health to three).
const WATCH_ALTAR: Array[StringName] = [&"knife", &"crossbow"]
const WATCH_PCT: int = 50
const WATCH_FIRST_TICKS: int = 45
const WATCH_GAP_TICKS: int = 90
const WATCH_FAR: int = 6
const WATCH_OFF_PX: float = 3.0 * TILE
const WATCH_LEFT_PX: float = 18.0 * TILE
const WATCH_MISSES: int = 3
const WATCH_LOST_TICKS: int = 3 * 60
const WATCH_REST_TICKS: int = 5 * 60 * 60
## PROVISIONAL (docs/design/foes.md "금 간 천장", ○ 총괄, 12-30): the first dungeon's roof is loose at up to ROOF_PLACES bends and crossings (LooseRoof), with at
## least ROOF_FLOOR_LEAST of the 25 tiles round it floor, so many tiles off the rooms something happens in, from each other and from where the elite of the day
## may stand (counted, 40 seeds: one to three in every dungeon, mostly two in the old and three in the wide). ROOF_APART: no two in one view.
const ROOF_PLACES: int = 3
const ROOF_FLOOR_LEAST: int = 15
const ROOF_OFF_ROOMS: int = 2
const ROOF_APART: int = 14
const ROOF_OFF_MARKS: int = 5
## PROVISIONAL (○ 총괄): it comes down so long after it was shaken (its circle shows meanwhile) by a blow whose circle comes within ROOF_NEAR_PX of it: a player
## loses what the leader's pillar costs him (BOSS_PILLARS), a foe, an elite too, that much of its whole health, and stands stunned. Then it hangs anew.
const ROOF_WARN_TICKS: int = 60
const ROOF_NEAR_PX: float = 16.0
const ROOF_FOE_PCT: int = 50
const ROOF_STUN_TICKS: int = 90
const ROOF_REST_TICKS: int = 5 * 60 * 60
## PROVISIONAL: what the last of an ambush leaves where no elite may come.
const BEARER_DROPS: Array = [[ANY_CRYSTAL, 1]]
const HERETIC_ELITE_DROPS: Array = [[&"money", 12], [ANY_CRYSTAL, 1]]
## PROVISIONAL (docs/design/gear.md 9): one in so many of the first dungeon's elites leaves an iron ore too, as the second's leave silver. The fewest that keep
## a sword's repairs under a quarter of what the fights there pay (a paladin of ordinary hand: 5.8 iron and 150 coins a hundred foes).
const ELITE_IRON_ONE_IN: int = 5
## PROVISIONAL (● §9 R70 "밤의 지상은 수와 빈도가 두 배이고 재 구역에서 먼 곳에도 나온다"; how far is ○): at night the surface's cap is
## HERETIC_NIGHT_FACTOR times HERETIC_CAP_SURFACE and its spawn tries come HERETIC_NIGHT_FACTOR times as often; HERETIC_NIGHT_FREE_PCT percent of
## them are put down away from the ash zones: on any standable tile outside the light between HERETIC_SPAWN_MIN_PLAYER_PX and
## HERETIC_NIGHT_SPAWN_MAX_PLAYER_PX from a player (the others near the ash zones as by day).
const HERETIC_NIGHT_FACTOR: int = 2
const HERETIC_NIGHT_FREE_PCT: int = 50
const HERETIC_NIGHT_SPAWN_MAX_PLAYER_PX: float = 320.0
## PROVISIONAL (R83, the human picked the 12-11 report's night-10 "밤에만 둘레 2~4칸을 천천히"): a surface heretic with no target wanders at
## night (Arena._wander): to spots HERETIC_NIGHT_WANDER_PX [min, max] from its home, a leg every HERETIC_NIGHT_WANDER_LEG_TICKS, walking the first
## HERETIC_NIGHT_WANDER_WALK_TICKS of it at HERETIC_NIGHT_WANDER_SPEED_PCT of its speed.
const HERETIC_NIGHT_WANDER_PX: Array[float] = [32.0, 64.0]
## IMPL (R83, night-4 "화면 쪽 페이드인만"): a surface heretic's picture fades in this long when it comes (CombatView._fade_in).
const HERETIC_FADE_IN_SEC: float = 0.8
const HERETIC_NIGHT_WANDER_LEG_TICKS: int = 5 * 60
const HERETIC_NIGHT_WANDER_WALK_TICKS: int = 3 * 60
const HERETIC_NIGHT_WANDER_SPEED_PCT: float = 40.0
## ● R116 (사람이 정함): from when the second entrance opens until the corrupted saint is dead a pack of hounds is among the surface's night. PROVISIONAL
## (docs/design/foes.md §6): one spawn in NIGHT_PACK_ONE_IN is a pack, none of it an elite, only with room for all of it under the cap; it stands
## for as many spawns, so the tries after it stay out and the night has no more of them than before (Arena._night_pack).
const NIGHT_PACK_ONE_IN: int = 11
## IMPL (2-3): mixed into the hash a spawn's kind and elite roll are drawn from (with the world seed, the map and the heretic's id: no random
## stream, so the arenas' spawn stream stays byte-identical and a loaded world draws what the one that never stopped would).
const HERETIC_KIND_SALT: int = 0x4B1D5

# --- PROVISIONAL, 2-3 (the corruption's slow spread; offline first) ----------------------------------------------------------
# ● decided (R70, docs/gameplay-design.md §3.7, game-concept §5): corruption creeps from its sources one tile at a time; the sources are the
# surface round the dungeon entrance (until the dungeon's heretic shrine is broken) and a small breakable heretic shrine in the middle of each
# ash zone (breaking it stops that zone); it never comes within the altar light + 2 tiles (CROP_CORRUPTION_REACH_TILES) nor into the start
# village; spread land stays until purified. Every number below is ○ (§3.7 "구현 임시값"). 2-4a: in sessions
# too, as fast however many play (PROVISIONAL).

## PROVISIONAL (○ §3.7 "틱 간격"): every this many ticks of the game clock (10 s; the offline game steps it every tick on either map, like the
## farms and the herd) each active source takes one tile next to its own corrupted land. --spread-fast: SPREAD_FAST_INTERVAL_TICKS.
const SPREAD_INTERVAL_TICKS: int = 10 * 60
const SPREAD_FAST_INTERVAL_TICKS: int = 15
## PROVISIONAL (○ §3.7 "원천마다 번지는 최대 반경"): a shrine's land reaches at most this many tiles from the shrine (an ash zone reaches about
## ASH_ZONE_RADIUS_MAX + ASH_EDGE_NOISE_TILES), the entrance's from the entrance's middle.
const SPREAD_SHRINE_RADIUS_TILES: int = 15
const SPREAD_ENTRANCE_RADIUS_TILES: int = 10
## IMPL: the spread's margin keeps from the light at least as wide as this tier's (CorruptionSpread.guard_zone), so a raise to it finds no spread
## land in its margin. Not the highest tier's: the raise to tier 2 cleanses instead (ALTAR_CLEANSE_TIER) and older worlds stay as they were.
const SPREAD_GUARD_TIER: int = 1
## (○ §3.7 "희귀 생물 구역에도 번지지 않음": no own number) The spread keeps out of the square the rare zone's site keeps clear of ash (its
## radius + RARE_ZONE_ASH_CLEARANCE_TILES from its middle, Chebyshev): the zone is placed again from the map on every load (RareZone.place),
## so spread ash there would move it (CorruptionSpread.in_rare_zone).
## PROVISIONAL (● §3.7 R70 "작은 이단 사당(부술 수 있음)"; its size and toughness ○): the small shrine is one tile (WorldData.PLACEABLE_ASH_SHRINE,
## it blocks) with this many hit points (five sword blows); broken by attacks like the dungeon's shrine, it stays as PLACEABLE_ASH_SHRINE_BROKEN
## (still blocking). Its fire is the heretic side's demon orange with a small light (light only, never safety).
const ASH_SHRINE_HP: int = 60
const ASH_SHRINE_LIGHT_RADIUS_PX: int = 32
const ASH_SHRINE_LIGHT_ENERGY: float = 0.4
## IMPL: the shrine goes on the ash zone's middle tile, or the nearest free tile (its ash first) within this many tiles (none free: that zone has none).
const ASH_SHRINE_SEARCH_TILES: int = 4
## IMPL: the spread's own random streams (with the world seed and the source: no generator, arena, herd or boss stream moves), how long a
## newly crept tile shimmers (PurifyView), and how near the light's margin a crept tile is for the HUD's one-time note.
const SPREAD_SALT: int = 0x5B4EAD
const SPREAD_SHIMMER_TICKS: int = 90
const SPREAD_NOTE_NEAR_TILES: int = 3

# --- PROVISIONAL, 2-3 (the second dungeon: the corrupted region, its enemies, silver; offline first) ------------------------------------
# ● decided (R75, docs/gameplay-design.md §7 and §9, game-concept §14): the corrupted region is a second dungeon on its own map; its entrance
# lies on the surface's far side, sealed until the altar's tier 1, then open and a corruption source; three corrupted kinds (the hound, the
# bloated, the root: HERETIC_KINDS) with elites under the heretics' rule; boss 2 is the next piece (a room is kept for it). Every number
# below is not in the docs. Offline only until 2-4.

## PROVISIONAL (● R75 "제단 1단계에서 봉인이 풀리고"): the altar tier that opens the second entrance.
const ENTRANCE2_TIER: int = 1
## PROVISIONAL (● R75 "지상 먼 쪽"; how far is not in the docs): the second entrance goes this many tiles from the side of the surface that lies
## farther from the altar (an altar within ENTRANCE2_SIDE_SLACK_TILES of the middle: the side away from the first entrance), in the altar's
## row, or on the nearest clear spot to that one (SurfaceGen.entrance2_spot), at least ENTRANCE2_MIN_TILES from the altar and the first entrance.
const ENTRANCE2_EDGE_TILES: int = 12
const ENTRANCE2_SIDE_SLACK_TILES: int = 8
const ENTRANCE2_MIN_TILES: int = 24
## PROVISIONAL: no corruption within this many tiles of its footprint when it is put down (its own land starts clean).
const ENTRANCE2_ASH_CLEARANCE_TILES: int = 3
## PROVISIONAL (not in docs): the second dungeon's generator numbers (DungeonGen's rules; the first dungeon's numbers where none is given here):
## its size, the rooms tried besides the boss's, ore veins per kind, the tiles between wall torches (sparser: darker) and its darkness.
const DUNGEON2_SIZE: Vector2i = Vector2i(72, 54)
const DUNGEON2_ROOM_COUNT: int = 8
const DUNGEON2_VEINS: Dictionary[StringName, int] = {&"silver": 9, &"iron": 4, &"copper": 2}
const DUNGEON2_WALL_TORCH_SPACING: int = 11
const DUNGEON2_DARK_COLOR: Color = Color(0.12, 0.085, 0.085)
## PROVISIONAL: the room kept empty for boss 2 (the next piece): its size (the first boss's room needs BOSS_ARENA_MIN_SIZE). No corrupted
## patch and no spawn in it; the arrival is the room farthest from it that takes the exit stairs.
const DUNGEON2_BOSS_ROOM_SIZE: Vector2i = Vector2i(15, 11)
## PROVISIONAL (● §9 R75 "오염 땅에 박혀": where the roots stand): corrupted patches grown over the rooms' and corridors' floor: how many, how big
## (tiles), how far they stay from the arrival point (tiles, Chebyshev) and their CORRUPTION value (a purify takes them away like the surface's).
const DUNGEON2_PATCHES: int = 14
const DUNGEON2_PATCH_MIN: int = 8
const DUNGEON2_PATCH_MAX: int = 20
const DUNGEON2_PATCH_ARRIVAL_TILES: int = 8
const DUNGEON2_ZONE: int = 1
## PROVISIONAL (○ gameplay-design §3.1 R112: 새 던전의 방과 통로): the dungeons of a world whose surface is a new map (DungeonSet.WIDE; every other
## world keeps the numbers above). People there are about 1.3 times as tall and the camera sees 6.7 tiles south of them: rooms about 1.5 times
## as large and corridors of 4 tiles fill the picture with floor. The maps grow so that all rooms find a place, the veins with the length of wall,
## the torches keep as many lamps in the picture. BOSS_ARENA_MIN_SIZE is any room, so that the leader takes the farthest; the heretics come from
## 26 steps on, or some would come inside the arrival room. The numbers of rooms and the heretics' caps stay.
const WIDE_DUNGEON_SIZE: Vector2i = Vector2i(80, 60)
const WIDE_DUNGEON2_SIZE: Vector2i = Vector2i(90, 68)
const WIDE_ROOM_MIN: Vector2i = Vector2i(12, 11)
const WIDE_ROOM_MAX: Vector2i = Vector2i(19, 14)
const WIDE_ROOM_GAP: int = 2
const WIDE_CORRIDOR_WIDTH: int = 4
const WIDE_DUNGEON2_BOSS_ROOM_SIZE: Vector2i = Vector2i(21, 15)
const WIDE_BOSS_ARENA_MIN_SIZE: Vector2i = Vector2i(12, 11)
const WIDE_SPAWN_ARRIVAL_MIN_TILES: int = 26
## PROVISIONAL: the share of the spawn tiles an elite may stand on is the old dungeons' (64 and 80 %; from 30 steps on it was 92 and 96).
const WIDE_ELITE_DEEP_TILES: int = 43
const WIDE_DUNGEON_VEINS: Dictionary[StringName, int] = {&"copper": 12, &"iron": 7}
const WIDE_DUNGEON2_VEINS: Dictionary[StringName, int] = {&"silver": 13, &"iron": 5, &"copper": 3}
const WIDE_DUNGEON_WALL_TORCH_SPACING: int = 8
const WIDE_DUNGEON2_WALL_TORCH_SPACING: int = 13
const WIDE_PATCHES: int = 20
const WIDE_PATCH_MIN: int = 11
const WIDE_PATCH_MAX: int = 28
const WIDE_PATCH_ARRIVAL_TILES: int = 11
## PROVISIONAL (the new ore, only in the second dungeon; its numbers are not in the docs): silver's hardness (anyone mines it, like copper) and
## the hits a tile takes.
## PROVISIONAL: the second dungeon's heretic cap (a hound pack may go past it by its size less one) and the ticks between two spawn tries.
const CORRUPTED_CAP: int = 8
const CORRUPTED_SPAWN_INTERVAL_TICKS: int = 300
const HARDNESS_SILVER: int = 1
const WALL_HITS_SILVER: int = 12
## ● R124 (사람이 정함): a silver pickaxe's blow brings down a wall that is left with so many hits or fewer (rock 6 -> 4 blows, silver ore 12 -> 10).
const SILVER_PICK_LEFT_HITS: int = 2

# --- PROVISIONAL, the third dungeon (○ docs/design/foes.md 4, 7 and 8; the order is the human's of 2027-01-02: its rules first, in borrowed pictures) -----

## The altar tier that opens its way in (○ docs/design/life-third.md 1: the moment the altar goes up), and how far that lies from the second's (tiles).
const ENTRANCE3_TIER: int = 2
const ENTRANCE3_FROM_SECOND_TILES: int = 24
## As large as the wide second one, with the same room for its boss; 14 veins are 40 tiles and more: a set each for four. Under an old surface as the
## old second one: what a dungeon is laid out by is read from its size (DungeonSet.of).
const WIDE_DUNGEON3_VEINS: Dictionary[StringName, int] = {&"third": 14, &"iron": 4, &"copper": 3}
const DUNGEON3_VEINS: Dictionary[StringName, int] = {&"third": 10, &"iron": 3, &"copper": 2}
## Its ore: anyone mines it, in as many hits as a wall can count (Walls.HITS_MAX); a silver pickaxe's 13.
const HARDNESS_THIRD: int = 1
const WALL_HITS_THIRD: int = 15
## Lava (WorldData.PLACEABLE_LAVA): round pools, how many are tried for, the radii drawn from (tiles; 1.5 covers 9 of them, 2.3 21). None in the boss's room or so near the arrival (DungeonSet.patch_from), none so near the way to the boss (tiles), to another, and none that
## cuts off a tile one could walk to.
const LAVA_POOLS: int = 9
const WIDE_LAVA_POOLS: int = 16
const LAVA_RADII: Array[float] = [1.5, 1.5, 2.3]
const LAVA_OFF_WAY_TILES: int = 2
const LAVA_APART_TILES: int = 2
## PROVISIONAL (○ 총괄, docs/design/foes.md 8): the lava runs over while the boss sleeps (LavaSpill). Each pool with somebody within LAVA_SPILL_NEAR_PX every
## LAVA_SPILL_EVERY_TICKS, one at a time round anybody: LAVA_SPILL_GAP_TICKS after one has burnt out the next. A circle LAVA_SPILL_PX wider than the pool fills up for
## BREATH_RISE_TICKS, then the ground in it burns LAVA_SPILL_BURN_TICKS: a pulse every LAVA_SPILL_INTERVAL_TICKS, of LAVA_SPILL_DAMAGE on a player (as the demon's floor: no
## shield of skill or arm stops what burns underfoot, armour and a ward lessen it) and LAVA_SPILL_FOES on a foe. An elite it kills leaves what it has if a player struck it
## within LAVA_LOOT_TICKS.
const LAVA_SPILLS: bool = true
const LAVA_SPILL_NEAR_PX: float = 160.0
const LAVA_SPILL_EVERY_TICKS: int = 30 * 60
const LAVA_SPILL_GAP_TICKS: int = 4 * 60
const LAVA_SPILL_PX: float = 24.0
const LAVA_SPILL_BURN_TICKS: int = 5 * 60
const LAVA_SPILL_INTERVAL_TICKS: int = 30
const LAVA_SPILL_DAMAGE: int = 4
const LAVA_SPILL_FOES: int = 8
const LAVA_LOOT_TICKS: int = 10 * 60

# --- PROVISIONAL, 2-3 (boss 2, the corrupted saint: the second dungeon's kept room; offline first) -----------------------------------------
# ● decided (R77, docs/gameplay-design.md §9): three attacks (the scattered corruption, the inverted cross, the kneeling slam), half damage while
# its feet are on a corruption pool, phase 2 at half HP (five circles; once a fight two bloated ones and two roots out of the pools still there),
# the first boss's pillars (BOSS_PILLARS), its death stops the second entrance's spread for good and gives every player on the map one relic
# (● R79: it raises the altar to tier 2, ALTAR_UPGRADE2). The numbers below are not in the docs. Offline only until 2-4; 2-4c: a session's host runs it too (SessionHost._setup_boss, BossFight.setup_for).

## PROVISIONAL: BOSS's keys with the saint's numbers (the leader's where nothing is said; hit box: the same picture size, 45 px tall and 26 wide).
## phase2_circles: the scatter's circles in phase 2; phase2_adds: the bloated ones it calls once per fight, phase2_roots: the roots, each out of
## its own standing pool (fewer pools = fewer roots); ● R79: it calls them when the scatter it makes first in phase 2 lands. pool_damage_pct
## (● R77 half): what it takes of any hit with its feet on a pool, after the exposure (● R79: not of a pillar's debris, which lands whole).
## pools_max: the pools of its scatter and its called bloated ones on the map at once (past it a circle still hits and leaves none). wake_px: it wakes as one
## comes into its room (nobody has to go through that).
## hp_base (tools/boss2_bot.gd, ten seeds, 8 potions, with ARMOR_MAX_CUT_PCT, 2026-12-29): silver wins all, in 78-99 s (archer, cleric) to 116-146 s
## (herbalist); iron wins 9-10 of 10 in 109-192 s, the herbalist 10 with 6 herbs, 8 without (171-255 s).
## The mark for a class alone: silver, 3 potions, thirty seeds: 21-27 won, none more than 6 under the classes' median. Archer 29, cleric 30, miner 27,
## herbalist (6 herbs) 24, paladin 23 with the oath's 8 s (18 with 5 s).
## Seconds to win / damage taken there (medians of the fights won; the quickest archer 83 s, cleric 75 s): archer 93 / 104, cleric 86 / 118, miner 112 / 123,
## herbalist 130 / 176, paladin 114 / 159.
const BOSS2: Dictionary[String, float] = {
	"hp_base": 2100.0, "hp_per_player_pct": 80.0, "players_cap": 9.0,
	"speed": 38.0, "sight_px": 256.0, "reset_ticks": 480.0, "leash_px": 320.0, "home_stuck_ticks": 120.0,
	"hit_radius_px": 13.0, "hit_height_px": 45.0, "melee_bonus_px": 4.0,
	"stun_pct": 40.0, "stun_immune_ticks": 240.0, "slow_pct": 50.0,
	"recover_ticks": 60.0, "phase2_hp_pct": 50.0, "phase2_cadence_pct": 65.0, "phase2_circles": 5.0, "phase2_adds": 2.0, "phase2_roots": 2.0,
	"exposed_ticks": 300.0, "exposed_damage_pct": 150.0, "debris_damage_pct": 12.0, "debris_stun_ticks": 180.0,
	"wake_px": INF, "pool_damage_pct": 50.0, "pools_max": 8.0,
}
## PROVISIONAL: the saint's attacks (BOSS_ATTACKS' form: telegraph, after, weight_near within the slam's trigger_px, weight_far past it).
## scatter: `circles` circles of radius_px (phase 2: BOSS2 phase2_circles), one under each target (the highest threat first), the others on
## open floor of its room spread_min_px .. spread_max_px from its target and at least gap_px from each other; `telegraph` ticks later each
## hits every player up inside for `damage` and leaves a corruption pool (the bloated row's numbers: pool_*). It stands cast_ticks of that
## (throw_tick: its picture lets go), then glides on while they fall.
## cross: four beams from its body, length_px long and half_width_px to each side of their line, + the first time of a fight and x the next,
## in turn; walls and standing pillars stop a beam; show_ticks: the light stays drawn after the hit. Not picked when its target is out of reach.
## slam: every player up within radius_px of its feet, nothing between.
## R83 (the human picked the 12-11 report's "-20%"): scatter, cross and slam damage 12 / 20 / 24 -> 10 / 16 / 19 (its pools as before).
const BOSS2_ATTACKS: Dictionary[StringName, Dictionary] = {
	&"scatter": {"telegraph": 54, "after": 0, "cast_ticks": 36, "throw_tick": 24, "circles": 3, "radius_px": 22.0, "damage": 10,
		"spread_min_px": 30.0, "spread_max_px": 84.0, "gap_px": 34.0,
		"pool_ticks": 6 * 60, "pool_interval": 30, "pool_damage": 4, "weight_near": 2, "weight_far": 3},
	&"cross": {"telegraph": 48, "after": 18, "length_px": 128.0, "half_width_px": 8.0, "damage": 16, "show_ticks": 18,
		"weight_near": 2, "weight_far": 3},
	&"slam": {"telegraph": 48, "after": 24, "radius_px": 48.0, "damage": 19, "trigger_px": 44.0, "weight_near": 3, "weight_far": 0},
}
## PROVISIONAL (quality 12-11, not in the docs): how near the saint walks to a melee class's player (its class weapon melee: Config.CLASS_WEAPONS)
## before it stops (feet to feet; it stopped at the slam's trigger_px x 0.75 = 33 px, past every melee reach): inside the shortest melee weapon's
## reach with its melee_bonus_px (the pickaxe's and the sickle's 22 + 4), so a melee player who lets it come lands his swing. A ranged class's
## (archer, cleric) still 33 px (review: the nearer stop only gave them less room from the slam). Its slam still starts within trigger_px; the
## leader stops as before.
## R83 (the human picked 24, the 12-11 report): 24 puts it inside every melee reach (boss2_bot at 33 -> 24 with the old damage, 30 fights:
## melee wins 8/18 -> 3/18; ranged unchanged; the same round took its attacks' damage down 20%, BOSS2_ATTACKS).
const SAINT_STOP_PX: float = 24.0
## PROVISIONAL (● R77 "성자의 성유물"; ● R79: it raises the altar to tier 2, ALTAR_UPGRADE2): the saint's relic, one per player on its map at the
## kill, kept, dropped and displaced like the leader's (BOSS_RELIC's rules: ItemDB.Kind.RELIC).
const SAINT_RELIC: StringName = &"saint_relic"
## IMPL: mixed into the saint's own random stream (BOSS_SALT's use, with the second dungeon's map id).
const SAINT_SALT: int = 0x5A1272
## IMPL (--boss2, Main.ready_kit): what the ready character carries beside its tier-1 weapon and armour.
const BOSS2_TEST_KIT: Dictionary[StringName, int] = {&"potion_healing": 3, &"holy_water": 3}
## PROVISIONAL (R79's look at the fight; not in the docs): a root the saint calls attacks only once it is up (ticks, nearly the rising picture's 40):
## its first warning (40 ticks) ran hidden behind the roots bursting out round it.
const SAINT_ROOT_RISE_TICKS: int = 36
## IMPL: how long the saint's ward shows after a blow it halved (ticks).
const SAINT_WARD_SHOW_TICKS: int = 14
## PROVISIONAL (view only; not in the docs): its halo lights most of its room (which has no wall torches: with the leader's 64 px a player three tiles
## off, the called roots and the pillars' cracks could not be seen), pale so its vestment reads white. Dead, the fallen halo still glows
## (radius and energy below).
const SAINT_LIGHT_COLOR: Color = Color(0.95, 0.87, 0.70)
const SAINT_LIGHT_RADIUS_PX: int = 136
const SAINT_LIGHT_ENERGY: float = 0.85
const SAINT_DEAD_LIGHT_RADIUS_PX: int = 64
const SAINT_DEAD_LIGHT_ENERGY: float = 0.75

# --- the third dungeon's boss (docs/design/foes.md 8, ○; its names and its looks are borrowed for now) ---------------------------------------
## PROVISIONAL (measured 01-02, a hand that leaves three warnings of four, silver made as strong as the third tier: 2600 HP was over in 81 s, under the 85 meant for it;
## 3000 alone lost half the fights, most to the crush, so that went 22 -> 18: 73 of 100 won, 91 s): the demon, BOSS2's form. It fights with the saint's three kinds of blow (BossSim.like) and leaves fire where
## the saint leaves pools: that is no ward of its own, it takes the floor from under who fights it. No blow on it is halved.
## At half it calls one of each of BOSS3_CALLS, once a fight, as the leader calls his. fires_max: of its fires burning at once (past it a circle still
## hits and leaves none). keeps_px: none of them catches with its middle within so many px of a fallen pillar's, and those that burn
## there go out as it lands: with their radius of 22 the floor is clear for 34 px round it.
const BOSS3: Dictionary[String, float] = {
	"hp_base": 3000.0, "hp_per_player_pct": 80.0, "players_cap": 9.0,
	"speed": 40.0, "sight_px": 256.0, "reset_ticks": 480.0, "leash_px": 320.0, "home_stuck_ticks": 120.0,
	"hit_radius_px": 13.0, "hit_height_px": 45.0, "melee_bonus_px": 4.0,
	"stun_pct": 40.0, "stun_immune_ticks": 240.0, "slow_pct": 50.0,
	"recover_ticks": 60.0, "phase2_hp_pct": 50.0, "phase2_cadence_pct": 65.0, "phase2_circles": 5.0,
	"exposed_ticks": 300.0, "exposed_damage_pct": 150.0, "debris_damage_pct": 12.0, "debris_stun_ticks": 180.0,
	"wake_px": INF, "fires_max": 8.0, "keeps_px": 56.0,
}
const BOSS3_CALLS: Array[StringName] = [&"horned", &"shadow"]
## PROVISIONAL (the paper's times and damages; the rest the saint's): its attacks, BOSS2_ATTACKS' form.
## embers: the scatter; a circle leaves a fire of its own size (fire_ticks, a pulse of fire_damage every fire_interval), no pool.
## fan: the cross's beams, three of them from its body toward who it goes for, spread_deg apart. Too near there is no room between them: beside or behind it.
## crush: the slam, wider and slower.
const BOSS3_ATTACKS: Dictionary[StringName, Dictionary] = {
	&"embers": {"telegraph": 54, "after": 0, "cast_ticks": 36, "throw_tick": 24, "circles": 3, "radius_px": 22.0, "damage": 14,
		"spread_min_px": 30.0, "spread_max_px": 84.0, "gap_px": 34.0,
		"fire_ticks": 8 * 60, "fire_interval": 30, "fire_damage": 4, "weight_near": 2, "weight_far": 3},
	&"fan": {"telegraph": 48, "after": 18, "length_px": 160.0, "half_width_px": 8.0, "lines": 3, "spread_deg": 30.0, "damage": 18, "show_ticks": 18,
		"weight_near": 2, "weight_far": 3},
	&"crush": {"telegraph": 60, "after": 24, "radius_px": 56.0, "damage": 18, "trigger_px": 44.0, "weight_near": 3, "weight_far": 0},
}
## What the demon leaves (BOSS_RELIC's rules). PROVISIONAL: its name; what it is for comes with the altar's third tier (docs/design/life-third.md).
const DEMON_RELIC: StringName = &"demon_relic"
## IMPL: SAINT_SALT's use, with the third dungeon's map id.
const DEMON_SALT: int = 0xDE3012

# --- 2-3 (the altar's tier 2 and the silver gear, ● gameplay-design §7 R79) ------------------------------------------------------------
# ● decided: the saint's relic raises a tier-1 altar (its light 12 tiles; the corruption in the new light and at its edge goes), the silver
# gear is tier 2 and anyone's at the anvil as soon as silver is in hand, the five weapons do 200% (GEAR_DAMAGE_PCT), the armour takes 5 off
# (ARMOR_DEFENCE) and its wearer does not flinch from a corruption pool (the damage stays). Amounts, durability and repair are ○.

## ● R79: each silver weapon is its class's basic weapon made better (GEAR_T1_BASE's rule, apart from it so the older items keep their indices).
const GEAR_T2_BASE: Dictionary[StringName, StringName] = {
	&"sword_t2": &"sword", &"bow_t2": &"bow", &"holy_light_t2": &"holy_light", &"pickaxe_t2": &"pickaxe", &"sickle_t2": &"sickle",
}
## ● R79: the armour whose wearer does not flinch from a corruption pool's pulses while it is not broken (Gear.steady: no stagger, nothing it
## does breaks off, and no moment of invulnerability either). The heretics' fire and every other blow stagger as before.
const STEADY_ARMOR: Array[StringName] = [&"armor_t2", &"armor_t3"]
## ● R116: the armour that makes a dash cost less than DASH_STAMINA (Gear.dash_cost): the silver holds, the rare one evades. ○ Not while broken.
const DASH_ARMOR: Dictionary[StringName, int] = {&"armor_rare": 28}
## PROVISIONAL (○ R79; a second dungeon holds about 30 silver tiles that never come back, a corrupted elite drops one): STATION_RECIPES' form. The
## whole set of one class (a weapon, the armour and its hat: HAT_RECIPES) takes 10 ore.
const SILVER_RECIPES: Array = [
	["anvil", &"ingot_silver", 1, [[&"ore_silver", 1]]],
	["anvil", &"sword_t2", 1, [[&"ingot_silver", 4], [&"planks", 1]]],
	["anvil", &"bow_t2", 1, [[&"ingot_silver", 4], [&"planks", 1]]],
	["anvil", &"holy_light_t2", 1, [[&"ingot_silver", 4], [&"planks", 1]]],
	["anvil", &"pickaxe_t2", 1, [[&"ingot_silver", 4], [&"planks", 1]]],
	["anvil", &"sickle_t2", 1, [[&"ingot_silver", 4], [&"planks", 1]]],
	["anvil", &"armor_t2", 1, [[&"ingot_silver", 4]]],
]
## ● R84 (사람이 정함; was ○ R79 iron or copper): silver gear is repaired with one silver ingot (GEAR_REPAIR_SILVER_COST, under the common
## GEAR_REPAIR_COST_ANYONE: silver is the dearer metal). A world out of silver ore still mends nothing silver: the second dungeon keeps its ore.
const GEAR_REPAIR_SILVER: Dictionary[StringName, StringName] = {
	&"sword_t2": &"ingot_silver", &"pickaxe_t2": &"ingot_silver", &"armor_t2": &"ingot_silver",
	&"bow_t2": &"ingot_silver", &"holy_light_t2": &"ingot_silver", &"sickle_t2": &"ingot_silver",
}
const GEAR_REPAIR_SILVER_COST: int = 1
## PROVISIONAL (docs/design/gear.md 1, 5; ○ what they do): the hats, in tables of their own at the end of every list (an item's, a recipe's index
## keeps its meaning). Each takes over a part of its armour's defence and metal. Nobody sells them; the merchant buys the iron one (SHOP_BUYS).
const HAT_RECIPES: Array = [
	["anvil", &"hat_t1", 1, [[&"ingot_iron", 1], [&"ingot_copper", 1]]],
	["anvil", &"hat_t2", 1, [[&"ingot_silver", 2]]],
]
const GEAR_REPAIR_HAT: Dictionary[StringName, StringName] = {&"hat_t1": &"ingot_iron", &"hat_t2": &"ingot_silver"}
const GEAR_REPAIR_HAT_COST: int = 1
## ○ What a hat does while it is not broken: no blow breaks off what its wearer does with the hands (Player.hands_busy: drinks, pours holy water, purifies,
## gets a fallen one up), and with HATS_SHOT nothing that flies at him breaks off anything at all. The damage and the moment of invulnerability are any blow's.
const HATS_HANDS: Array[StringName] = [&"hat_t1", &"hat_t2", &"hat_t3"]
## PROVISIONAL (○ 총괄 2027-01-02, docs/design/gear-late.md; its name too): the silver axe, a tool and no weapon: anyone's, once, and like the stone one it never
## wears (so no repair, no element). A tree that is left with so many of its TREE_CHOP_HITS or fewer falls: 5 -> 3, as a wall before the silver pickaxe
## (SILVER_PICK_LEFT_HITS). Silver is left over from the fifth day on, when the bell tower asks for 120 logs and 120 planks. Nobody sells or buys it.
const SILVER_TOOL_BASE: Dictionary[StringName, StringName] = {&"axe_t2": &"axe"}
const SILVER_TOOL_RECIPES: Array = [["anvil", &"axe_t2", 1, [[&"ingot_silver", 4], [&"planks", 1]]]]
const SILVER_AXE_LEFT_HITS: int = 2
const HATS_SHOT: Array[StringName] = [&"hat_t2", &"hat_t3"]
## ● 2027-01-02 (docs/design/gear-third.md 1): the third dungeon's ground burns. While it is not broken the coat of these keeps burning ground from stopping its
## wearer's walk, the hat from breaking off what he does, a blow and a skill too (Gear.stands_fire). The damage and the moment of invulnerability stay.
const FIRE_ARMOR: Array[StringName] = [&"armor_t3", &"hat_t3"]
## PROVISIONAL (docs/design/gear-third.md 2, 3; the names too): the third dungeon's gear, each forged anew of its silver piece (Crafting.Recipe.forges): that piece, so many
## bars of the third ore and so many crystals of any element. It does all that the silver did (Gear.is_silver), what is in it stays, and silver mends it. In tables of
## their own at the end of every list. Nobody sells any of it; the merchant buys the ore (SHOP_BUYS).
const GEAR_T3_BASE: Dictionary[StringName, StringName] = {
	&"sword_t3": &"sword", &"bow_t3": &"bow", &"holy_light_t3": &"holy_light", &"pickaxe_t3": &"pickaxe", &"sickle_t3": &"sickle",
}
const THIRD_RECIPES: Array = [["anvil", &"ingot_third", 1, [[&"ore_third", 1]]]]
## Any does; the ice last, which puts out fire as dust.
const FORGE_CRYSTALS: Array = [&"crystal_fire", &"crystal_earth", &"crystal_ice"]
const THIRD_FORGES: Array = [
	["anvil", &"sword_t3", 1, [[&"sword_t2", 1], [&"ingot_third", 4], [FORGE_CRYSTALS, 4]]],
	["anvil", &"bow_t3", 1, [[&"bow_t2", 1], [&"ingot_third", 4], [FORGE_CRYSTALS, 4]]],
	["anvil", &"holy_light_t3", 1, [[&"holy_light_t2", 1], [&"ingot_third", 4], [FORGE_CRYSTALS, 4]]],
	["anvil", &"pickaxe_t3", 1, [[&"pickaxe_t2", 1], [&"ingot_third", 4], [FORGE_CRYSTALS, 4]]],
	["anvil", &"sickle_t3", 1, [[&"sickle_t2", 1], [&"ingot_third", 4], [FORGE_CRYSTALS, 4]]],
	["anvil", &"armor_t3", 1, [[&"armor_t2", 1], [&"ingot_third", 4], [FORGE_CRYSTALS, 8]]],
	["anvil", &"hat_t3", 1, [[&"hat_t2", 1], [&"ingot_third", 2], [FORGE_CRYSTALS, 4]]],
]
const GEAR_REPAIR_THIRD: Dictionary[StringName, StringName] = {
	&"sword_t3": &"ingot_silver", &"bow_t3": &"ingot_silver", &"holy_light_t3": &"ingot_silver", &"pickaxe_t3": &"ingot_silver",
	&"sickle_t3": &"ingot_silver", &"armor_t3": &"ingot_silver", &"hat_t3": &"ingot_silver",
}
const GEAR_REPAIR_THIRD_COST: int = 1
## ● 2027-01-02 (docs/design/gear-third.md 1): a plain blow with the third dungeon's weapon that meets somebody takes QUELL_TICKS off one fire on the ground, the
## nearest of those whose edge is within QUELL_PX (three tiles) of his own feet, once a fire (Arena._quell): a heretic's goes out, the demon's burns half as long.
const QUELL_PX: float = 48.0
const QUELL_TICKS: int = 4 * 60
## The hat that goes with an armour: a character from before the hats is given the one of its best armour, once (CharacterSave.give_hat), so its
## defence is what it was.
const HAT_OF: Dictionary[StringName, StringName] = {&"armor_t1": &"hat_t1", &"armor_rare": &"hat_t2", &"armor_t2": &"hat_t2", &"armor_t3": &"hat_t3"}
## IMPL: the rows a panel shows under another though they are later in the list (Crafting.recipes_for): each hat's under its armour's.
const RECIPES_UNDER: Dictionary[StringName, StringName] = {
	&"hat_t1": &"armor_t1", &"hat_t2": &"armor_t2", &"repair_hat_t1": &"repair_armor_t1", &"repair_hat_t2": &"repair_armor_t2",
	&"hat_t3": &"armor_t3", &"repair_hat_t3": &"repair_armor_t3",
}
## PROVISIONAL (○ docs/design/gear.md "망치질", items/hammer.gd): physics ticks from the repair. The moment is 26 of the 62 that count, so even a
## press at any time meets it about two times in five; a press in the first GRACE is a double click. HAMMER_KEEPS uses are 6 to 10 % of a piece.
const HAMMER_KEEPS: int = 10
const HAMMER_GRACE_TICKS: int = 10
const HAMMER_FROM_TICKS: int = 30
const HAMMER_UNTIL_TICKS: int = 56
const HAMMER_TICKS: int = 72
## How long the end of it shows; presses on the row do nothing meanwhile (the next worn piece is not repaired by a press too many).
const HAMMER_REST_TICKS: int = 24
## PROVISIONAL (Hammer.allows): how far a blow's ticks at the host may be from the moment. Over a link of 50 or 100 ms each way,
## +-30 ms of jitter and 5 % loss they were within 4 of the sender's, once 8 (4992 blows, tests/test_net_potions.gd's rig).
const HAMMER_LAG_TICKS: int = 12
## PROVISIONAL (○ docs/design/gear.md "젓기", items/brew.gd): of so many potions stirred in time at the alchemy table one herb is left, a sixth of what went in. For
## every stir one, ten herbs would be nine potions and not five. Three potions sell for 12 and the five herbs in them for 10: the one made
## thing that fetches more than what is in it, and only stirred; herbs are not to be had of the merchant, so none are bought to be sold again. The first so many stirs of a run have the anvil's frame and bar round the row.
const STIR_POTIONS: int = 3
const STIR_SHOWN: int = 3
## ● R79: the saint's relic raises tier 1 to tier 2 (ALTAR_UPGRADE_FROM).
const ALTAR_UPGRADE2_RECIPES: Array = [["relic", ALTAR_UPGRADE2, 1, [[SAINT_RELIC, 1]]]]
## ○ docs/design/spine.md 1 (the light 15 tiles wide): the third dungeon's boss's raises tier 2 to tier 3.
const ALTAR_UPGRADE3_RECIPES: Array = [["relic", ALTAR_UPGRADE3, 1, [[DEMON_RELIC, 1]]]]
## IMPL (view only, world/altar_raise.gd): how long the ring of light runs from the altar to the new light's edge (ticks), and how long the
## flare over the altar plays (art/fable/altar_raise_f01.png).
const ALTAR_RAISE_RING_TICKS: int = 48
const ALTAR_RAISE_FLARE_TICKS: int = 50
## PROVISIONAL (view only; not in the docs): the village has no room for a relic bench by the altar, so the raise happens just off the screen:
## PlayerCamera.glance goes there first (seconds), stays while the ring and the flare play, and comes back. How far inside the screen the
## altar's middle then is (px; tier 2 stands 54 px over it) and how far inside the player stays.
const GLANCE_GO_SEC: float = 0.4
const GLANCE_BACK_SEC: float = 0.5
const ALTAR_RAISE_GLANCE_SEC: float = 1.6
const GLANCE_INSET_PX: Vector2 = Vector2(40.0, 58.0)
const GLANCE_KEEP_PX: Vector2 = Vector2(24.0, 24.0)
## IMPL (--altar2, core/altar2_start.gd): what the player at the relic bench holds, and how far from the altar's middle the four patches of
## corruption put there lie and their radius (tiles: some of each inside the new light and its edge, some past it).
const ALTAR2_TEST_KIT: Dictionary[StringName, int] = {SAINT_RELIC: 1, &"ore_silver": 30, &"planks": 10, &"ingot_iron": 4, &"ingot_copper": 4}
const ALTAR2_TEST_ASH_TILES: Vector2i = Vector2i(13, 4)
## IMPL (--boss2-gear): the gear sets Main.ready_kit gives (the weapon's suffix after the class's, the armour and its hat).
const READY_GEAR: Dictionary[String, Array] = {"iron": ["_t1", &"armor_t1", &"hat_t1"], "silver": ["_t2", &"armor_t2", &"hat_t2"], "third": ["_t3", &"armor_t3", &"hat_t3"]}

# --- PROVISIONAL, R89 (the basic enchant, items/element.gd) --------------------------------------------------------------
## PROVISIONAL (docs/loop.md B "무기나 갑옷의 능력이 조금 달라지는 것으로"; no number is in the docs). Weapons, a basic attack's damage in percent
## more: fire on heretics (the corrupted ones too), ice on beasts, earth on the bosses and the heretic shrines. Under a step of gear (iron 150%,
## silver 200%) each, and one sort of enemy only, so which one to wear depends on where one goes.
const ELEMENT_FIRE_HERETIC_PCT: int = 15
const ELEMENT_ICE_BEAST_PCT: int = 25
const ELEMENT_EARTH_BOSS_PCT: int = 15
## Armours: defence more against what flies (a bolt, a spit, a boss's shots) and against blows (a knife, a charge, a boss's sweep); fire: how far
## its wearer's own light reaches underground (px; BODY_LIGHT_RADIUS_PX without) and that it lights the ground too.
const ELEMENT_ICE_SHOT_DEFENCE: int = 3
const ELEMENT_EARTH_BLOW_DEFENCE: int = 2
const ELEMENT_FIRE_LIGHT_RADIUS_PX: int = 56
const ELEMENT_FIRE_LIGHT_ENERGY: float = 0.6
## One enchant takes this many crystals of its element.
const ELEMENT_CRYSTALS: int = 2
## A broken ore tile (a dungeon has a few dozen) and a broken rock tile give a crystal this often, in a thousand; an elite heretic always one.
const CRYSTAL_ORE_PERMILLE: int = 250
const CRYSTAL_ROCK_PERMILLE: int = 15
const MAGIC_CIRCLE_FOOTPRINT: Vector2i = Vector2i(3, 1)
## STATION_RECIPES' form, the last of the recipes: the magic circle; the enchants themselves are Crafting._add_enchants.
const CIRCLE_RECIPES: Array = [
	["workbench", &"magic_circle", 1, [[STONES, 6], [[&"crystal_fire", &"crystal_ice", &"crystal_earth"], 1]]],
]

## The dusts (items/dust.gd; ● game-concept §9.5): one crystal ground at the circle gives two; the tiles round the target each changes; how long
## the ice bears (40 s) and burnt ground lies open (90 s); how far the ore is sensed and how long it shows (15 s).
const DUST_RECIPES: Array = [
	["circle", &"dust_fire", 2, [[&"crystal_fire", 1]]],
	["circle", &"dust_ice", 2, [[&"crystal_ice", 1]]],
	["circle", &"dust_earth", 2, [[&"crystal_earth", 1]]],
]
const STACK_DUST: int = 10
const DUST_RADIUS_TILES: int = 1
const ICE_TICKS: int = 40 * 60
const BURNT_TICKS: int = 90 * 60
## A patch that would shut a player in asks again after this long.
const DUST_WAIT_TICKS: int = 30
const SENSE_RADIUS_TILES: int = 12
const SENSE_TICKS: int = 15 * 60

# --- PROVISIONAL, M13a (saving: the world file and the character files; offline first) ------------------------------------
## PROVISIONAL (● game-concept §12 R54: the host saves the world and opens it again; when it writes is not in the docs): besides on quit and
## on the save key (F9, project.godot "save_now", README 임시값 "M13a 키"), the offline game (hosting alone) writes the open world and the open
## character every this many ticks of play (5 minutes at NET_TICK_RATE 60). 0 = only on quit and the key.
const SAVE_AUTOSAVE_TICKS: int = 5 * 60 * 60
## IMPL (perf [13]): the autosave's files are written beside the game (a WorkerThreadPool task; the bytes are made at the tick as before).
## Its "ms" in the EVENSONG_SAVE line is then the game's own wait. Every other save and quitting wait for it first.
const SAVE_AUTOSAVE_BACKGROUND: bool = true
## PROVISIONAL (not in the docs): a save's rename that another program blocks is tried this often, this far apart (80 ms in all: the game
## stands still meanwhile). A file still held then is put in place at the next save or start (SaveStore.finish).
const SAVE_TRIES: int = 5
const SAVE_TRY_WAIT_MS: int = 20

# --- PROVISIONAL, M13b (saving in sessions: the host's world, each client's character, the class rule) --------------------------
## PROVISIONAL (● game-concept §12 R54 "호스트가 월드를 저장"; when is not in the docs): a session host writes its open world (and its own
## open character) also when a client it admitted leaves (the leaver's client writes that character at the same moment, so the world's
## chests and the character agree as far as two machines can), besides on quit, F9 and every SAVE_AUTOSAVE_TICKS of host ticks.
const SAVE_WHEN_CLIENT_LEAVES: bool = true
## PROVISIONAL (● R54 "캐릭터는 각자 기기에"; when a client writes is not in the docs): a client writes its open character (as the host's
## inventory messages last had it; never before the first one, so a refused or failed join writes nothing) on leaving or quitting, on
## losing the host, on F9 and every SAVE_AUTOSAVE_TICKS of its ticks. It never writes the host's world.
const SAVE_CLIENT_ON_HOST_LOST: bool = true

# --- PROVISIONAL, M13 review (leaving, progress) ---------------------------------------------------------------------------------
## PROVISIONAL (● R54 "캐릭터는 각자 기기에"; how a client leaves is not in the docs): a client that leaves (the window's close button, a bot's
## leave) first sends a LEAVE request and writes its character only once the host's inventory message for it came (every request it sent
## is the host's by then: nothing it dropped, placed, stored or sold is both in the world file and in the character file). It waits at most
## this many of its ticks (2 s); then it writes what it has and logs that what was in flight may differ.
const NET_LEAVE_WAIT_TICKS: int = 2 * 60
## PROVISIONAL (audit 12-11 #49; not in the docs): the host cuts off a member still connected this long after its LEAVE (a modified client;
## an honest one closes within NET_LEAVE_WAIT_TICKS). Nothing runs for a leaving member, so before it stood there for good, holding its class.
const NET_LEAVE_GRACE_SEC: float = 3.0
## PROVISIONAL (review 12-11, not in the docs): a client's surface clock does not step back when a state batch comes late (SessionClient._run_clock):
## a step back of at most this many host ticks (100 ms; a late batch measured 1-2) holds it until the host's time passes it, a new hour message's
## too (review 12-12). A longer one (a stall, a correction) is taken, and so is a pinned clock.
const NET_CLOCK_HOLD_TICKS: int = 6
## PROVISIONAL (● gameplay-design §2.6 사망: the bag and the wear; closing the window while down is not in the docs): a downed player who
## leaves (a client's LEAVE, the window's close button offline or on the host) dies first, as if its down time ran out: its death bag lies in
## the world and its gear wears before its character is written. false: it keeps everything (closing the window escapes the death). Not in
## a world no file keeps (a client that lost its host and went on alone): no bag would be there to come back to, so it keeps everything.
const LEAVE_WHILE_DOWN_DIES: bool = true
## PROVISIONAL (● R54 "영속 월드"; when is not in the docs): the open world (and the open character) is written as soon as the world's progress
## changes (the boss killed, the altar raised), offline and on a host, so a crash afterwards cannot bring a killed boss back.
const SAVE_ON_PROGRESS: bool = true
## PROVISIONAL (● R54; not in the docs): a client writes its character as soon as the host's inventory message raises the relics it holds
## (Config.BOSS_RELIC: the boss does not come back, BOSS_RESPAWNS false), so a client that crashes after the kill keeps its relic.
const SAVE_CLIENT_ON_RELIC: bool = true

# --- PROVISIONAL, R92 (the oak village's people: world/villagers.gd, items/villager_talk.gd; offline first) -----------------------------

## PROVISIONAL (○ gameplay-design §3.1 R92; none of these is in the docs): a villager walks at this speed (px/s, under half a player's WALK_SPEED).
const VILLAGER_SPEED: float = 32.0
## PROVISIONAL: how long one stands at a spot of its day at the least (each spot its own share of it, Villagers.PAUSE_SHARES), and how often it
## looks another way there.
const VILLAGER_PAUSE_TICKS: int = 15 * 60
const VILLAGER_LOOK_TICKS: int = 4 * 60
## PROVISIONAL: they leave home, set out for the altar (at the dusk's start) and go home each up to this much apart, so they never move in step.
const VILLAGER_STAGGER_TICKS: int = 20 * 60
## PROVISIONAL: how far into the night they set out for home.
const VILLAGER_HOME_TICKS: int = 60 * 60
## IMPL (view only): coming out of a door or going in fades over this many ticks.
const VILLAGER_FADE_TICKS: int = 20
## PROVISIONAL (○ docs/design/life.md "첫날 아침"): in a new world the farmer waits for its player by the altar (Villagers.welcome): no nearer to where he comes
## into the world than this (px; F reaches VILLAGER_TALK_PX), with a hello for one who comes or goes this near (px; on other days
## VillagerHello.REACH_PX), this long after he spoke to him (ticks of the clock: the first logs are felled and brought by then), and to this tick of the day at
## the latest.
const VILLAGER_WELCOME_PX: float = 40.0
const VILLAGER_WELCOME_HELLO_PX: float = 8.0 * TILE
const VILLAGER_WELCOME_TICKS: int = 5 * 60 * 60
const VILLAGER_WELCOME_LAST: int = 7 * 60 * 60
## PROVISIONAL: the reach of F on a villager (px between the feet), where it also stops and turns to this machine's player; it waits so at most
## VILLAGER_WAIT_TICKS (then walks on), and makes up the time lost walking half as fast again.
const VILLAGER_TALK_PX: float = 28.0
const VILLAGER_WAIT_TICKS: int = 60 * 60
## IMPL (view only): seconds a step's picture stays (slower than a player's WALK_FRAME_TIME, as they walk slower).
const VILLAGER_WALK_FRAME_TIME: float = 0.19
## PROVISIONAL (view only): a speech bubble stays BUBBLE_BASE_SEC and BUBBLE_CHAR_SEC a letter, fading over the last BUBBLE_FADE_SEC; its lines are
## at most BUBBLE_TEXT_W px wide (15 or so Hangul), and it keeps BUBBLE_MARGIN_PX from the screen's edges.
const BUBBLE_BASE_SEC: float = 2.0
const BUBBLE_CHAR_SEC: float = 0.09
const BUBBLE_FADE_SEC: float = 0.4
const BUBBLE_TEXT_W: int = 150
const BUBBLE_MARGIN_PX: int = 6
## PROVISIONAL (● R92 하루에 하나씩, 보상은 화폐; ○ which things, how many and for how much): each villager's requests:
## [item, the altar tier it is first asked at, the fewest, the most, silver for each]. Only what any class can go on getting (herbs from the
## field, logs, planks, any stone, meat, copper and silver ore, what is made of them): the mushrooms do not grow back, iron is the miner's, a whole
## hide the archer's. Each pays more than the merchant (SHOP_BUYS) and never more than the thing costs bought from him or made from what he sells.
const VILLAGER_REQUESTS: Dictionary[StringName, Array] = {
	&"farmer": [
		[&"wild_healing", 0, 3, 5, 4], [&"log", 0, 3, 5, 4], [&"stone_a", 0, 5, 8, 2], [&"wild_buff", 0, 3, 4, 4], [&"planks", 1, 4, 6, 3],
		[&"meat", 0, 2, 3, 5], [&"potion_buff", 1, 1, 2, 9]],
	&"innkeeper": [
		[&"meat", 1, 2, 4, 5], [&"log", 1, 4, 6, 4], [&"wild_healing", 1, 3, 5, 4], [&"potion_healing", 1, 1, 2, 9], [&"potion_buff", 2, 1, 2, 9],
		[&"crystal_fire", 1, 1, 1, 18], [&"torch", 1, 3, 5, 3]],
	&"smith": [
		[&"ore_copper", 1, 3, 5, 6], [&"log", 1, 4, 6, 4], [&"stone_a", 1, 6, 9, 2], [&"ingot_copper", 1, 2, 3, 7], [&"ore_silver", 2, 2, 3, 12],
		[&"planks", 1, 4, 6, 3], [&"meat", 1, 2, 3, 5], [&"crystal_fire", 1, 1, 1, 18]],
	&"miller": [
		[&"planks", 2, 4, 6, 3], [&"wild_buff", 2, 3, 4, 4], [&"log", 2, 3, 5, 4], [&"meat", 2, 2, 3, 5], [&"ingot_copper", 2, 2, 3, 7],
		[&"stone_a", 2, 6, 9, 2], [&"potion_healing", 2, 1, 2, 9]],
}
## PROVISIONAL (○ docs/design/life-third.md 2): what each asks for from that tier on every second time the turn comes to one of its rows, in the place of it
## (by the row's item; the rows as above). No row more, or the turns (VillagerTalk._turn_of) and the crystals counted by them would shift.
const VILLAGER_REQUESTS_BY_TURNS: Dictionary[StringName, Dictionary] = {
	&"farmer": {&"meat": [&"roast_meat", 3, 1, 2, 10]},
	&"innkeeper": {&"meat": [&"mushroom_soup", 3, 1, 2, 13]},
	&"smith": {&"ore_silver": [&"ore_third", 3, 2, 3, 16]},
	&"miller": {&"meat": [&"pot_stew", 3, 1, 1, 26]},
}
## PROVISIONAL (○, as VILLAGER_WELCOME_PX): what one asks for on a new world's first day: the next step has its player fell a tree just then.
## Not for one who asks for crystals: VillagerTalk.crystals_asked counts by the turns alone.
const VILLAGER_FIRST_REQUEST: Dictionary[StringName, StringName] = {&"farmer": &"log"}

# --- IMPL (agent choices) -------------------------------------------------------------------

## IMPL: seed used when no --seed is given.
const DEFAULT_SEED: int = 1
## docs/design/life-first.md "새 모습이 기본이다" (● R130): a new map (--map=new) and its turned look (--look=ma) are what a game gets where nobody says. This one
## word turns all of it (NewMap). It stands here, for what reads it as a script loads (Village.new_kind) may lead to nothing else.
const NEW_MAPS_USUAL: bool = true
## The picture of the river village (Town3D.SCENE). The public repository has none.
const RIVER_TOWN: String = "res://art/river_village/town/town.scn"
## IMPL: ground view chunk size in display cells (TileMapLayer per chunk, spike RESULTS §3).
const GROUND_CHUNK: int = 32
## IMPL: TileMapLayer rendering quadrant for ground chunks (a canvas item takes at most 15 lights,
## spike RESULTS §4; 8 cells = 128 px squares).
const GROUND_QUADRANT: int = 8
## IMPL: weight of each inner-tile variant against the plain Wang tile (weight 1).
const VARIANT_WEIGHT: float = 0.25
## IMPL: ash edge raggedness: noise amplitude in tiles and frequency per tile.
const ASH_EDGE_NOISE_TILES: float = 3.0
const ASH_EDGE_NOISE_FREQUENCY: float = 0.2
## IMPL: free camera pan speed (px/s) in world.tscn (map viewer; main.tscn uses PlayerCamera).
const FREE_CAMERA_SPEED: float = 240.0
## IMPL: default host port for --host. Tests use a block of NET_TEST_PORT_COUNT ports from
## NET_TEST_PORT_FIRST by default (tests/run_all.gd: -- --port-base=<n> or EVENSONG_TEST_PORT_BASE
## picks another, the runner probes the whole block first).
const DEFAULT_PORT: int = 24600
const NET_TEST_PORT_FIRST: int = 24621
const NET_TEST_PORT_LAST: int = 24640
const NET_TEST_PORT_COUNT: int = NET_TEST_PORT_LAST - NET_TEST_PORT_FIRST + 1
## IMPL: the fixed simulation tick (= the project's physics ticks per second, Godot default 60).
## Host and clients step every player with Movement.step(..., NET_TICK) once per input frame.
const NET_TICK_RATE: int = 60
const NET_TICK: float = 1.0 / NET_TICK_RATE
## IMPL: client input packets per second (every 2nd tick). Each packet repeats every input frame the
## host has not acknowledged yet (at most NET_MAX_FRAMES_PER_PACKET), so a lost packet costs nothing.
const NET_INPUT_HZ: int = 30
const NET_MAX_FRAMES_PER_PACKET: int = 32
## IMPL: host rate limit per client: one input frame per tick, with a burst allowance of this many
## frames (0.5 s) for packets that arrive bunched.
const NET_INPUT_BURST: int = 30
## IMPL: the host keeps up to this many received frames per client waiting and applies one per tick
## (more when it falls behind), so other players see a client walk smoothly.
const NET_INPUT_JITTER_FRAMES: int = 3
## IMPL: when a client has fallen behind (bunched packets, a host hitch), the host applies at most
## this many of its frames per tick: others see it catch up at 4x walking speed instead of a jump.
const NET_INPUT_CATCH_UP_FRAMES: int = 4
## IMPL: late join world snapshot (net/world_snapshot.gd): the compressed world goes out in chunks
## of at most this many bytes (one chunk + headers fits one ~1400 B UDP datagram, no ENet
## fragmentation), at most this many chunks per host tick to each joiner (8 KB per tick = 480 KB/s).
const NET_SNAPSHOT_CHUNK_BYTES: int = 1024
const NET_SNAPSHOT_CHUNKS_PER_TICK: int = 8
## IMPL: connection limits. ENet accepts more peers than MAX_PLAYERS so the host can tell a tenth
## player "full" instead of the transport silently dropping it (the host does the counting).
const NET_TRANSPORT_PEER_LIMIT: int = 16
## IMPL: ENet packet throttle per connection (interval ms, acceleration, deceleration;
## ENetPacketPeer.throttle_configure). ENet lowers the throttle by `deceleration` on every
## acknowledgement whose round trip is more than 2 x variance above the previous epoch's lowest, and
## a low throttle drops that share of unreliable packets (our state batches) and shrinks the window of
## reliable data in flight. With both ends polling at 60 Hz the round trip is quantised (about 16 or
## 33 ms on localhost) and drifts with the frames' phase; with frequent reliable messages (a host
## editing every 4 ticks) the throttle fell to 0 in about 1.5 s and a walking client got no state
## batch for seconds (measured, H-fix). M1 traffic is small (at most about 23 KB/s for 9 players), so
## the throttle never lowers: deceleration 0. Interval and acceleration are ENet's defaults.
const NET_ENET_THROTTLE: Vector3i = Vector3i(5000, 2, 0)
## PROVISIONAL: how long a machine may stand still before its connection is ended (ENetPacketPeer.set_timeout: resends at doubling intervals, then
## between so many and so many ms without an answer). A game answers nothing while it draws a map for the first time, which is one frame of it: 2.5 to
## 3.4 s on a desktop as it joins or goes down, and with ENet's own 5 s a guest who came in just as the host went down was cut off (01-01). One who has
## really gone keeps standing there so long; should he come back meanwhile, NET_GHOST_SEC finds it out.
const NET_ENET_TIMEOUT: Vector3i = Vector3i(32, 20000, 30000)
## IMPL (M2b): a player's requests ride on its input frames (one per frame). Pick up, drop and give:
## the host takes at most one every NET_OP_INTERVAL_TICKS ticks per player, with a burst of
## NET_OP_BURST, and refuses the rest as "rate". A use is bounded by the action it starts (one at a
## time; a refused use costs a check and a counter), a hotbar select by the frames themselves (it
## changes no world state, and a client predicts it, so a "rate" refusal would leave its hotbar
## wrong). Ten a second is above anyone pressing keys and well below a client spamming every frame.
const NET_OP_INTERVAL_TICKS: int = 6
const NET_OP_BURST: int = 4
## IMPL (M2b): local requests (keys, --give) waiting for a frame (NetSession.queue_op); one beyond
## this is dropped and logged. A client's --give list of the debug kit's items fits.
const NET_LOCAL_OPS_MAX: int = 64
## PROVISIONAL (not in the docs): how long a client takes no second click on the bag slot it asked to change with its hand (2 s, as
## NET_LEAVE_WAIT_TICKS): the answer comes within a round trip, and a request lost for good must not close the slot.
const NET_SWAP_WAIT_TICKS: int = 2 * 60
## IMPL (M2b): the host logs a member's refused requests per reason: the first this many, then every
## NET_REFUSAL_LOG_EVERY-th (with the count). The counters (results) count every one.
const NET_REFUSAL_LOG_FIRST: int = 8
const NET_REFUSAL_LOG_EVERY: int = 60
## IMPL (○ docs/design/foes.md §3): a client nothing was heard from once NET_SHARE_SURE_TICKS had gone by since its share of a boss, gone within
## NET_SHARE_BACK_TICKS (ENet lets a dead line go after 5 to 30 s) without having left: the share never reached it and lies where the boss stood.
const NET_SHARE_SURE_TICKS: int = 60
const NET_SHARE_BACK_TICKS: int = 35 * 60
## IMPL: the same reason for a refused call is told its sender again after so long, however often he asks.
const NET_REFUSAL_SAY_TICKS: int = 120
## IMPL (M3-fix): the host keeps at most this many finished streams (joins and map entries,
## SessionHost.streams_done) and a client at most this many left maps (SessionClient.left_maps) for
## the test results; older ones are dropped, so a client travelling up and down all session long does
## not grow them without bound.
const NET_STREAM_RECORDS_MAX: int = 64
## IMPL (R81): the edits a map's log on the host keeps (SessionHost._trim_logs, once it holds twice this): only a stream's catch-up reads
## old edits, and a stream starts at the log's end.
const NET_EDIT_LOG_KEEP: int = 1024
## IMPL (M2b): most items lying on the ground at once (a debug drop beyond it is refused), so a
## spamming client cannot grow the world or the late-join snapshot without bound.
const MAX_DROPS: int = 256
## PROVISIONAL (R81, 사람이 정함 "오래된 것부터 지움"; the number is not in the docs): past this many drops on a map, each step
## (Arena._sweep_drops) removes the oldest plain drops (WorldItems.oldest_plain_drops: no relic, none in a death bag) back down
## to it, so MAX_DROPS - this is room kept for a death bag, a felled tree's logs and an elite's reward (the 12-11 soak filled
## 256 after ~165 min and a death made no bag).
const DROPS_SWEEP_AT: int = MAX_DROPS - 64
## PROVISIONAL (not in the docs): so many of the newest loose drops stay all the same, as long as the map holds no more than MAX_DROPS. With
## enough forgotten death bags on a map (their things never go, R81) the sweep took whatever was put down there the next tick.
const DROPS_LOOSE_KEPT: int = 32
## IMPL: a join that has not been welcomed after this long fails (ENet itself gives up after ~31 s).
const NET_CONNECT_TIMEOUT_SEC: float = 10.0
## IMPL: the host drops a connection that has not said hello after this long, and a refused one
## that is still connected after REFUSE_GRACE (the refused client normally leaves by itself).
const NET_HELLO_TIMEOUT_SEC: float = 5.0
const NET_REFUSE_GRACE_SEC: float = 2.0
## PROVISIONAL (loop 12-26): how long a joiner whose name, class and address are a member's waits for that one's connection to answer
## (SessionHost._wait_for_ghost; under NET_CONNECT_TIMEOUT_SEC with the world still to come; a game that stands still for a moment as it loads a
## map is no dead one), and how often (ms) it is asked.
const NET_GHOST_SEC: float = 4.0
const NET_GHOST_ASK_MS: int = 250
## PROVISIONAL (01-01): after how long without a word from the host's machine a guest reads that he waits for it (SessionClient.waits). A machine
## that walks down stands still for 1.2 s each time and for 1.3 s on the way up, 2.2 s when it is moved there at once (alone, the desktop, 01-01; a host who
## walks down with guests was not measured): nothing is said of that.
const NET_WAIT_TICKS: int = 3 * NET_TICK_RATE
## IMPL: class of the local player when --class is not given.
const DEFAULT_CLASS: String = "paladin"
## IMPL: seconds per frame. Walk = the stage-3 walk GIFs (120 ms); idle (4 breathing frames) slower.
const WALK_FRAME_TIME: float = 0.12
const IDLE_FRAME_TIME: float = 0.2
## IMPL: collision box at the feet (half width, height in px): Rect2(x - 5, y - 4, 10, 4).
## Movement collides this box with the map bounds and with blocked cells (the altar footprint).
const FEET_HALF_WIDTH: float = 5.0
const FEET_HEIGHT: float = 4.0
## IMPL: extra room (px, beyond the feet box) the feet keep from the altar footprint's west and
## east faces while they are level with it (feet between its top and bottom edge, where the
## character is drawn behind the altar). The base body (v03, style B) reaches 11 px right and 12 px left of the feet
## in its widest frame (any direction, walk or idle) and the altar art is opaque from column 0 to 46
## of its 48 px footprint, so with (7, 6) a body pressed against either face touches the art
## without going behind it. Carried gear on the back or arm can still reach behind the edge (README).
## tests/test_actors.gd measures it again from the sheets and the art.
const ALTAR_SIDE_CLEARANCE: Vector2i = Vector2i(7, 6)
## IMPL: the feet stay at least this far below the map's top edge, so the head (frame row 4 =
## 28 px above the feet) never leaves the map.
const HEAD_ROOM_PX: float = 28.0
## IMPL (the places; spawning around the altar at all is PROVISIONAL, see SPAWN_FACING): spawn
## slots around the altar, feet offsets in px from the altar centre. Slot 0 = local player (G2); G3
## hands them out to joining players (up to Config.MAX_PLAYERS). All lie inside the safe zone and
## outside the footprint (tests/test_actors.gd).
const SPAWN_SLOTS: Array[Vector2i] = [
	Vector2i(-54, 8), Vector2i(54, 8), Vector2i(0, -26), Vector2i(-36, 52), Vector2i(36, 52),
	Vector2i(-54, -30), Vector2i(54, -30), Vector2i(-80, 30), Vector2i(80, 30),
]
## IMPL: canvas light layers (CanvasItem.light_mask / Light2D.range_item_cull_mask bits). The
## ground and the altar get the dithered altar light, characters a hard-edged copy (spike RESULTS §4).
const LIGHT_LAYER_WORLD: int = 1
const LIGHT_LAYER_ACTORS: int = 2
## IMPL (M3a): map ids. Each player is on exactly one map; the surface is 0, the first dungeon 1.
const MAP_SURFACE: int = 0
const MAP_DUNGEON: int = 1
## 2-3 (● gameplay-design §7 R75): the second dungeon, the corrupted region. 2-4b: in sessions too.
const MAP_DUNGEON2: int = 2
## IMPL (M3b): how many maps a game has (map ids 0..MAP_COUNT - 1); the wire's decoders and a world file refuse any other map id. 2-4b: the
## second dungeon is one of them in sessions too (2-3 counted it apart for the offline game and the file).
const MAP_COUNT: int = 4
const MAP_NAMES: PackedStringArray = ["surface", "dungeon", "dungeon2", "dungeon3"]
## The third dungeon (○ docs/design/foes.md 8): only where the surface has its way in (WorldRules.has_third: --third-dungeon puts it down).
const MAP_DUNGEON3: int = 3


## Whose pictures, colours and light dungeon `map` has. The third borrows the second's until it has its own.
static func look_of(map: int) -> int:
	return MAP_DUNGEON2 if map == MAP_DUNGEON3 else map


## The altar tier from which the way down to dungeon `map` is open.
static func tier_to(map: int) -> int:
	match map:
		MAP_DUNGEON2:
			return ENTRANCE2_TIER
		MAP_DUNGEON3:
			return ENTRANCE3_TIER
	return 0


## IMPL (M3a): the dungeon's wall faces (measured from 04-env tiles_dungeon_v02): a wall tile's front
## face starts this many px below the wall tile's centre row and is FACE_HEIGHT_PX tall, so it covers
## the tile below the wall (blocked: collision = what is drawn) and 3 px of the next one.
const FACE_TOP_PX: int = 3
const FACE_HEIGHT_PX: int = 24
## IMPL: flame mask = pixels that differ between altar_f01 and altar_f01_unlit and are at least
## this bright (0-255 luma). Keeps the 81 flame pixels (9 lamps x 9), drops the warm glow on the
## stone (spike light module value).
const FLAME_MIN_LUMA: float = 148.0
## IMPL (M4a): ticks a hit flash shows on a character, a heretic or the shrine; a shot moves in steps of
## at most SHOT_STEP_PX inside a tick (M4-fix: and every tile between two steps counts, Combat.cells_on_line,
## so it never slips between two walls that touch at a corner). The hit box and the draw lift are
## PROVISIONAL rows above (M4-fix).
const HIT_FLASH_TICKS: int = 6
const SHOT_STEP_PX: float = 2.0
## IMPL (M4a, named in M4-fix, values unchanged): a spawn try picks this many random spawn tiles before it
## gives up until the next interval; a heretic is home within HERETIC_HOME_ARRIVE_PX, walks home rather
## than idles when farther than HERETIC_HOME_IDLE_PX, makes the spot it is stuck at its home after
## HERETIC_HOME_STUCK_TICKS without getting closer; an axis closer than HERETIC_AXIS_DEAD_ZONE_PX is not
## walked along (no jitter on a straight line).
const HERETIC_SPAWN_TRIES: int = 24
const HERETIC_HOME_ARRIVE_PX: float = 1.5
## PROVISIONAL (not in the docs): one that loses its target this near its home stays there and has its home there: a step to the corner, the player
## out of sight, a step back, in sight again: it twitched on the spot for up to half a minute.
const HERETIC_HOME_NEAR_PX: float = 40.0
const HERETIC_HOME_IDLE_PX: float = 2.0
const HERETIC_HOME_STUCK_TICKS: int = 60
const HERETIC_AXIS_DEAD_ZONE_PX: float = 0.5
## IMPL (M4b): a map's enemy batch goes out at once on a tick a heretic starts an attack (not on the next
## 20 Hz batch tick: up to 2 ticks earlier on the telegraph's clock).
const NET_ENEMY_SEND_ON_ATTACK: bool = true
## IMPL (M4b; M4-fix: counted against host time): while a member is "timed" (its vitals run a timer,
## Vitals.idle false: stagger, invulnerability, dash, down, dead, stamina coming back; or a body action
## plays) the host keeps its clock debt: +1 per host tick, -1 per frame of it the host runs. Its frames may never
## run ahead of host time (no frame while the debt is 0: a client cannot fast-forward a stagger or a dash
## cooldown with saved-up frames), and when they fall more than this many ticks behind with its vitals
## running, the host steps it itself with an empty frame each tick (a client that stops sending, or sends
## a frame now and then, cannot hold its down time, its respawn or its invulnerability). The debt starts at
## 0 whenever the member is idle, so a client that stood still and is hit only owes the ticks until it
## hears of the hit (about a round trip): 30 ticks covers a one-way delay of about 200 ms with no host step.
const NET_HOST_STEPS_AFTER_TICKS: int = 30
## IMPL (M6a): a splash shows this many ticks (code-drawn frames, combat/combat_view.gd); the thrown bottle
## is drawn this many px higher at the middle of its flight (an arc on top of SHOT_DRAW_LIFT_PX).
const SPLASH_SHOW_TICKS: int = 18
const THROW_ARC_PX: float = 10.0
## IMPL (M5a): a field tile's VEGETATION value (items/farming.gd): FIELD_BASE + crop kind * FIELD_KIND_STEP + stage *
## FIELD_STAGE_STEP + flags (withered 4, wet 2, planted by the herbalist 1). Gatherables use 1..15, so 64.. is free and
## every field value (64..223) fits a byte.
const FIELD_BASE: int = 64
const FIELD_KIND_STEP: int = 40
const FIELD_STAGE_STEP: int = 8
## IMPL (M5b, placeholder effects drawn in code, world/purify_view.gd): a purified tile shows a gold outline that shrinks
## for PURIFY_FLASH_TICKS and an ash smear (04-env decal_ashcreep) for PURIFY_ASH_TICKS (the ash going away: "ash, then
## grass" on the screen while the world turns to grass at once); the channel shows PURIFY_MOTES motes on a ring at the
## purified radius, one more lit per 1 / PURIFY_MOTES of the channel.
const PURIFY_FLASH_TICKS: int = 30
const PURIFY_ASH_TICKS: int = 60
const PURIFY_MOTES: int = 16
## IMPL (M9a, placeholder effects drawn in code, combat/combat_view.gd): a skill's burst (the taunt's ring, the slam's ring, the
## heal's sparks over the healed ally) shows this many ticks; the heal's sparks spread this far (px); a refused skill key's red
## mark on the HUD shows this many ticks.
const SKILL_BURST_TICKS: int = 18
const SKILL_HEAL_SHOW_RADIUS_PX: float = 10.0
const SKILL_REFUSED_SHOW_TICKS: int = 24
## IMPL (M9b, placeholder effects drawn in code, combat/combat_view.gd): a strike's rocks or arrows are seen falling for its last
## SKILL_FALL_TICKS ticks from SKILL_FALL_HEIGHT_PX above the ground; a stunned heretic holds hurt frame SKILL_STUN_FRAME.
const SKILL_FALL_TICKS: int = 15
const SKILL_FALL_HEIGHT_PX: int = 45
const SKILL_STUN_FRAME: int = 1
## IMPL (M9c): the most steps a session client's own skill copy runs in one tick to catch up with the host's time as heard
## (SessionClient._run_skills_copy).
const NET_SKILLS_COPY_STEPS: int = 8
## IMPL (M11c): a client gets the creatures within this box around its player (half width, half height, px; the box's middle lies
## NET_CREATURE_VIEW_NORTH_PX north of the feet), so a herd wandering far off sends it nothing. HD-2D: the slanted camera sees much farther
## to the north and at the top corners than the flat picture did (test_net_wild works its corners out): 614 px to a side in a maximized
## window of 2560x1080, 505 north in half a window of 1440p, and to the south half the window's height; 24 px more where the camera leans
## toward the mouse. A 32:9 screen and an upright one still see a little past it. Another camera has it taller (MapCam.told).
## M11 review: the box stops at the map's edge as the camera does (SessionHost.in_view), so a view that fits in it always lies inside it.
const NET_CREATURE_VIEW_PX: Vector2 = Vector2(640.0, 455.0)
const NET_CREATURE_VIEW_NORTH_PX: float = 85.0
## IMPL (M11c): on a host a snare holds a creature this many ticks more than offline: the hold counts host ticks, the throw a client's
## frames, which a lost packet or the input jitter buffer (NET_INPUT_JITTER_FRAMES) can bring a few ticks late. Only a fleeing creature
## would use them (one at rest stands anyway).
const NET_CAPTURE_HOLD_SLACK_TICKS: int = 12
## IMPL: how much sooner than the host counts a guest's next swing may come after a skill that cut one off (Player.owed): his frames come unevenly.
const NET_OWED_SLACK_TICKS: int = 12
## IMPL (M10a, measured from art/fable/altar_f01.png and altar_f01_unlit.png; tests/test_prayer.gd measures them again): the nine lamps'
## flame columns, top-left of each 2 x 5 flame in the altar picture, in the turns' order (row by row from the top left: turn i
## lights lamp i), and the box around a flame (relative to it) holding every pixel the lit and the unlit pictures differ in for
## that lamp (its flame and the glow on the stone): a lamp is drawn lit or unlit by that box of either picture.
const PRAYER_LAMP_FLAMES: Array[Vector2i] = [
	Vector2i(10, 8), Vector2i(23, 8), Vector2i(36, 8), Vector2i(10, 18), Vector2i(23, 18), Vector2i(36, 18),
	Vector2i(10, 28), Vector2i(23, 28), Vector2i(36, 28),
]
const PRAYER_LAMP_BOX: Rect2i = Rect2i(-4, -1, 9, 7)
## IMPL (M10a, placeholder pictures drawn in code: world/prayer_view.gd, actors/prayer_mark.gd, world/altar.gd): a failed lamp flickers
## this many ticks (on and off every PRAYER_FLICKER_STEP) before it goes out; the lamps of a prayer that ended (or stopped) stay
## shown this long before the altar shows its own picture again; a participant who left shows the left mark this long, one who
## joined the joined mark (both only for a while, so during the turns only the turn's arrow floats over the heads, many of them
## in front of the altar's lamps).
const PRAYER_FLICKER_TICKS: int = 60
const PRAYER_FLICKER_STEP: int = 6
const PRAYER_RESULT_SHOW_TICKS: int = 2 * 60
const PRAYER_LEFT_MARK_TICKS: int = 2 * 60
const PRAYER_JOINED_MARK_TICKS: int = 2 * 60
## IMPL (M10a, test only: --test-pray): a scripted ally taps to join this many ticks into the gather (+ its index x the step) and
## answers this many ticks into its turn's window (late = never).
const PRAYER_TEST_JOIN_TICK: int = 20
const PRAYER_TEST_JOIN_STEP: int = 10
const PRAYER_TEST_ANSWER_TICK: int = 30
## IMPL (M10b, a session client): the key it pressed for its turn shows dim on its HUD (where the prompt was) until the host's
## result arrives, at most this many ticks (the window and the host's lag allowance).
const PRAYER_SENT_SHOW_TICKS: int = PRAYER_ANSWER_WINDOW_TICKS + PRAYER_ANSWER_LAG_TICKS
## IMPL (M10-fix: participants south of the altar cover its bottom lamp row): while a prayer's lamps show, the HUD of a player who
## prays, meditates or stands this close to the altar's centre also draws the nine lamps as a small grid (Hud.show_prayer_lamps).
const PRAYER_HUD_LAMPS_REACH_PX: float = 2.0 * PRAYER_CIRCLE_RADIUS_PX
## IMPL (M11a): a spawn try picks this many random tiles before it gives up for CREATURE_SPAWN_RETRY_TICKS; the creatures' random stream is
## its own (CREATURE_SALT with the world seed: heretic spawns, prayer directions and the generators never read it, nor it them); a wander
## ends within CREATURE_ARRIVE_PX of its spot; a kill's drops lie CREATURE_DROP_SPREAD_PX apart on its tile (both show); a test creature
## (--test-creature) stands on a ring CREATURE_TEST_RING_PX from the local player (outside every alert radius but the rare ones').
const CREATURE_SPAWN_TRIES: int = 32
const CREATURE_SPAWN_RETRY_TICKS: int = 60
const CREATURE_SALT: int = 0xC2EA7
const CREATURE_ARRIVE_PX: float = 1.5
const CREATURE_DROP_SPREAD_PX: int = 8
const CREATURE_TEST_RING_PX: float = 104.0
## IMPL (M11 review): a creature that stands where it may not (Creatures._walk_clear) looks along each of the eight ways, CREATURE_CLEAR_STEP_PX at a
## time, this far for ground it may stand on; farther than that it goes straight out of the light.
const CREATURE_CLEAR_REACH_PX: float = 320.0
const CREATURE_CLEAR_STEP_PX: float = 8.0
## IMPL (M11b): random centres RareZone.place tries before it walks every tile (RARE_ZONE_SALT with the world seed: its own stream); a
## rare creature keeps its feet box this far inside the zone when it is put down; a click of no use on a rare creature marks it this many
## ticks; a held creature waits this many ticks past the snare's impact frame (the hold ends by itself when the throw is cut off);
## the zone's boundary stones around its rim; a test's near creature stands this far from the player's feet.
const RARE_ZONE_TRIES: int = 256
const RARE_ZONE_SALT: int = 0x51A4E
const RARE_SPAWN_INSET_PX: float = 16.0
const CREATURE_REFUSED_SHOW_TICKS: int = 30
const CAPTURE_HOLD_SLACK_TICKS: int = 2
const RARE_ZONE_MARKERS: int = 16
const CAPTURE_TEST_NEAR_PX: float = 28.0
## IMPL (M12a): mixed into the boss fight's own random stream (with the world seed and the dungeon's map id), so heretic spawns, prayer
## directions, creature spawns and every older stream stay byte-identical (tests/test_boss_keeps.gd).
const BOSS_SALT: int = 0xB05512
## IMPL (M12a): walking home, a boss within this of its home (px) is home (then it resets). M12c-fix: the comment named a bolt step too; bolts
## step by Config.SHOT_STEP_PX.
const BOSS_HOME_ARRIVE_PX: float = 1.5
## IMPL (M12a): how long the boss shows its hit flash after a blow (ticks, a heretic's: HIT_FLASH_TICKS).
const BOSS_FLASH_TICKS: int = HIT_FLASH_TICKS
## IMPL (M12a): how long a pillar shows the refused mark after a blow that is no miner's (ticks, a creature's: CREATURE_REFUSED_SHOW_TICKS).
const PILLAR_REFUSED_SHOW_TICKS: int = CREATURE_REFUSED_SHOW_TICKS
## IMPL (M13a): a save's name (--world=, --character=) is at most this many characters (SaveStore.name_refusal: a-z 0-9 _ -, lowercased).
const SAVE_NAME_MAX: int = 32
## IMPL (M13a): the folder the saves go to without --save-dir (Godot's user:// with the project's custom user dir "Evensong": %APPDATA%\Evensong
## on Windows, README "M13a 파일과 자리").
const SAVE_DIR_DEFAULT: String = "user://saves"
## IMPL (M13a): the largest character file read (a hand-made one bigger than this is refused before it is parsed; a real one is a few KB).
const CHARACTER_FILE_MAX_BYTES: int = 64 * 1024
## IMPL (M13a): the exit code of a start whose world or character file does not load (every candidate refused: the file, its .tmp, its .bak).
## Bad flags stay 2 (core/cli.gd), and so does a --class or --seed that conflicts with the file.
const EXIT_SAVE_REFUSED: int = 3
## IMPL (M13b): the most bytes a client's character on the wire (NetProtocol sheet, before its hello) may have; a real one is at most
## 310 B (format-29: 24 slots and the armour of 7 B each when every one is a piece that wears, the five other parts empty (3 B each) and
## the worn flags, the seen bits, a Hangul name of 32 syllables, R83; 246 B with a 32-letter one). With a piece that wears on every part it
## is 330 B, and 347 B with 254 items (tests/test_net.gd prints them): past the 320 this was, so 512. The host refuses a bigger one as
## "character" without reading it.
const NET_SHEET_MAX_BYTES: int = 512
## IMPL (M13b): the longest reason text a "character" refusal carries to the client (ASCII; cut there).
const NET_REFUSAL_WHY_MAX: int = 120


## Whether a new world is the river village's where nobody says. A build without its picture makes the oak village's: there one would walk an empty meadow
## and into houses nobody sees. (--map=new makes it all the same: Cli.)
static func river_is_usual() -> bool:
	return NEW_MAPS_USUAL and ResourceLoader.exists(RIVER_TOWN)


static func safe_radius_px() -> float:
	return float(SAFE_RADIUS_TILES * TILE)


## M12a: the safe radius (= the altar light's) at altar tier `tier` (Config.ALTAR_TIER_RADIUS_TILES; tier 0 = safe_radius_px()).
static func safe_radius_px_at(tier: int) -> float:
	return float(ALTAR_TIER_RADIUS_TILES[clampi(tier, 0, ALTAR_TIER_RADIUS_TILES.size() - 1)] * TILE)

# --- 2-1a text (game-concept §14) -------------------------------------------------------------------
## PROVISIONAL (2-1a, not in docs): a top-right note stays this long, fades over its last NOTE_FADE_MS, at most NOTES_SHOWN at once.
const NOTE_MS: int = 4000
## IMPL (R83): the top tier's closing line (NamesKo.ALTAR_TOP) stays longer.
const ALTAR_TOP_NOTE_MS: int = 8000
## PROVISIONAL (docs/design/life-days.md "알림"): the morning's first word, 30 letters read in 4.3 s at 8 a second.
const DAWN_NOTE_MS: int = 5000
const NOTE_FADE_MS: int = 600
const NOTES_SHOWN: int = 4
## PROVISIONAL (playtest 12-11 dungeon1-8: a 4 s lead was missed): a note that says where to go next (a relic got, the second dungeon open).
const NOTE_GOAL_MS: int = 10000
## PROVISIONAL (docs/design/life-first.md "첫 엿새", 2): a note that can wait is said after this many ticks without a fight and with nothing else to read.
const NOTE_CALM_TICKS: int = 90
## PROVISIONAL (docs/design/combat.md "싸움의 기록"): how long the record of a won fight stays in the top middle.
const RECORD_MS: int = 12000
## PROVISIONAL (2-1a): the held item's name shows above the hotbar this long after the selection changes.
const HELD_NAME_MS: int = 1500
## PROVISIONAL (2-1a): px between a prompt's [key] and its words.
const PROMPT_KEY_GAP: int = 3
## PROVISIONAL (2-1a, Sfx): a footstep sound every this many px walked (a walk is Config.WALK_SPEED px/s: about 4.5 a second).
const STEP_PX: float = 16.0

# --- 2-1a hit feel (game-concept §14, core/feel.gd; view only: nothing the simulation or the wire sees) ---------------
## PROVISIONAL (2-1a, ● gameplay-design §1 R58 "약하게"): the camera leans toward the mouse by this share of the mouse's
## offset from the screen's middle, at most CAMERA_LEAD_MAX_PX, easing in at CAMERA_LEAD_RATE (per second).
const CAMERA_LEAD_SHARE: float = 0.15
const CAMERA_LEAD_MAX_PX: float = 24.0
const CAMERA_LEAD_RATE: float = 8.0
## PROVISIONAL (2-1a): the shake. Events add trauma (0..1, falling SHAKE_DECAY_PER_SEC); the camera moves up to
## SHAKE_MAX_PX x trauma² (whole px, at least 1 while there is trauma), a new random offset every SHAKE_STEP_MS.
const SHAKE_MAX_PX: float = 6.0
const SHAKE_DECAY_PER_SEC: float = 2.2
const SHAKE_STEP_MS: int = 33
## PROVISIONAL (2-1a): trauma per event: the local player hurt, downed; its own hit landing, killing (the boss too: others'
## blows on it shake nobody, nine players would keep the screen shaking); the boss killed within SHAKE_NEAR_PX of the local
## player; its own swing chipping a wall or a tree; a room caving in (BuriedRoom), less the farther within SHAKE_NEAR_PX.
const SHAKE_HURT: float = 0.5
const SHAKE_DOWNED: float = 0.8
const SHAKE_OWN_HIT: float = 0.35
const SHAKE_OWN_KILL: float = 0.5
const SHAKE_BOSS_DEATH: float = 1.0
const SHAKE_CHIP: float = 0.25
const SHAKE_CAVE_IN: float = 1.0
const SHAKE_NEAR_PX: float = 240.0
## PROVISIONAL (2-1a): the hit pause, view only: a hit foe's picture shakes for this many view syncs (one a tick: about 67 ms), and (its own hit) the
## frame of the local player's blow stays so many longer than it would (Player.hold_pose).
const HITSTOP_TICKS: int = 4
## PROVISIONAL (12-30): what a blow of the player's own weighs, by HereticSim.Struck: the shake as it hits and as it kills; for how many ticks the foe
## shudders, and his pose holds on (0: his hands are elsewhere, the foe alone tells it); how far one it kills slides (px, Fall). Under a trauma of 0.4 every shake
## is a px either way (SHAKE_MAX_PX): it is the length that tells them apart. A basic blow, then keys 1 and 2, R, and the choice skill the heaviest (its picture
## shakes the ground besides, CastFx). Of several foes in one tick the strongest alone, but by hand (those that hold his pose) up to what a kill shakes.
const BLOW_WEIGHTS: Dictionary[HereticSim.Struck, Array] = {
	HereticSim.Struck.BY_HAND: [SHAKE_OWN_HIT, SHAKE_OWN_KILL, 4, 4, 10.0],
	HereticSim.Struck.AFAR: [0.15, 0.2, 8, 0, 10.0],
	HereticSim.Struck.HAND_SKILL: [0.4, 0.52, 8, 6, 12.0],
	HereticSim.Struck.AFAR_SKILL: [0.22, 0.27, 10, 0, 12.0],
	HereticSim.Struck.SIGNATURE: [0.4, 0.5, 12, 0, 14.0],
	HereticSim.Struck.CAST: [0.45, 0.55, 14, 0, 15.0]}
## PROVISIONAL (2-1a, Feel): a wall within OWN_HIT_REACH_PX of the local player whose swing landed at most OWN_HIT_TICKS ago was chipped by him; and so long after it
## his pose may still hold for what it hit.
const OWN_HIT_REACH_PX: float = 40.0
const OWN_HIT_TICKS: int = 6
## PROVISIONAL (2-1a): a damage number rises NUMBER_RISE_PX over NUMBER_MS, fading over the last NUMBER_FADE_SHARE of it;
## numbers and sparks land up to FEEL_SCATTER_PX off so several on one target do not stack.
const NUMBER_MS: int = 700
const NUMBER_RISE_PX: float = 14.0
const NUMBER_SINK_PX: float = 7.0    # one under the feet: nothing is in its way there, and it stays near him
const NUMBER_FADE_SHARE: float = 0.35
## PROVISIONAL (read blind by three, 12-30): what the same one loses again within NUMBER_JOIN_MS is added to the number that is still up (his flurry's four
## cuts, nine players on one foe; one player's ordinary blows are 400 ms apart at the least), which stays NUMBER_STAYS_MS more (it fades only when no
## more can come) and takes no more NUMBER_JOIN_MOST_MS after it started. Any others that would lie on each other go NUMBER_LINE_PX apart, the older one up.
const NUMBER_JOIN_MS: int = 260
const NUMBER_JOIN_MOST_MS: int = 1000
const NUMBER_STAYS_MS: int = 510
const NUMBER_LINE_PX: float = 10.0
const FEEL_SCATTER_PX: int = 3
## IMPL (2-1a): the effects' z (above every map's figures and marks) and at most this many new ones a frame (a burst of
## edits cannot flood the screen).
const FEEL_Z: int = 200
const FEEL_SPAWNS_PER_FRAME: int = 12
