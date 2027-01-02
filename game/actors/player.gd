class_name Player
extends Node2D
## A player in the world: simulation state (feet position, facing) + a Character for the picture.
##
## Offline (main.tscn without --host/--join) the simulation runs in _physics_process (fixed ticks)
## with Movement.step, from the local keys (read_input) when `local_input` is on. In a session
## (net/session.gd) `local_input` is off and the session drives the player: the host steps it with
## apply_input() per input frame (facing derived from the direction, Movement.facing_for), a client
## shows predicted or received states with show_state().
##
## Drawing: the node sits on whole pixels. Every player is drawn between where the last simulation
## tick started (begin_tick, first thing each physics tick) and where it left it, at
## Engine.get_physics_interpolation_fraction(), rounded (draw_position). A player stepped on physics
## ticks (the local player, every player the host simulates, a client's own predicted player) so
## moves in even steps on a monitor faster than 60 Hz instead of 0 / 1 / 2 px jumps; one the tick
## did not move (a host-side player whose frame is late) stands still, and one the tick moved more
## than two steps (a client the host catches up) is drawn where the tick ended. Only `position` follows the
## drawing; `sim_position` (simulation, net state, hashes) is untouched. A player drawn from
## interpolated host states (other players on a client) gets show_state() every frame and is drawn
## where it is. The camera (actors/player_camera.gd) follows the drawn position after this.
##
## Controls (M2a; M2b also in sessions): make_frame() turns one tick of local input (keys, mouse,
## use button) into an input frame and updates the aim (actors/aim.gd: sector, target tile next to
## the feet, facing toward the mouse while aiming, Config.AIM_HOLD_SEC); "use" (left click) with a
## tool selected in the inventory's hotbar puts that tool's body action into the frame, toward the
## target tile. step_frame() runs a frame with the one simulation rule (actors/player_sim.gd):
## actions timed in frames (Config.ACTION_FRAME_TICKS per animation frame), movement locked
## meanwhile, repeated while held (PROVISIONAL values). An action has no world effect yet; it
## reports its target (action_started). Offline, tick_controls() = make_frame() + step_frame() each
## tick. In a session the session builds the local player's frames with make_frame(), the host steps
## every player with step_frame(), and a client shows its predicted and the others' received states
## with show_state(). `controls` (mouse aim, target marker) is on for the local player offline and
## in sessions.
##
## M4a (offline; a session has no damage or dash yet): the simulation state holds the Vitals (HP,
## stamina, dash, stagger, down / dead, actors/vitals.gd) and the playing action's aim. Space dashes,
## F held revives a downed player next to it (combat/arena.gd) or, while down, gives up. take_hit() is
## a hit (the heretic's knife); the picture shows the body's hurt sheet while staggered, its death sheet
## while down (then lying), nothing while dead (the death bag marks the spot). Signals: died (drop the
## bag), respawn_due (Main puts it back at the altar), action_impact on the weapon's hit frame
## (Combat.impact_tick; the pickaxe's is the M3a mining frame).
##
## M6a (`potions_on`: offline, and M6b the local player of a session too, whose frames the session sends; the
## host resolves them itself): a click with a potion selected
## drinks it (Config.DRINK_ANIM), the skill key 1 throws it (the herbalist's, the throw action) toward the
## mouse; action_impact comes on the potion's effect / release frame (Potions.impact_tick) with the slot,
## grade and landing point kept in action_slot / action_grade / action_target; Main applies it. The Vitals
## carry the effects (buff, poison: PlayerSim); EffectMarks shows them over the head. `ui_locked` (the
## crafting panel open) turns every tick's input into an empty frame.
##
## M5a (`farming_on`, offline; M5c: the session's local player too): a click with seeds selected is a USE without an action
## like a torch's (Main plants; in a session the host); the hoe and the watering can land on their own frames
## (Farming.impact_tick), the sickle on its hit frame.
##
## M5b (`purify_on`, offline; M5c: the session's local player too): a click with holy water selected pours it (Config.HOLY_WATER_ANIM; it works on
## Purify.impact_tick, action_impact, Main purifies). request_channel() (Main, on F with nothing to pick up) puts the
## paladin's purification channel into the next frame (PlayerSim.step runs it; channel_started / channel_done /
## channel_broken). While `carrying_altar` (Main sets it) a click asks to put the altar down on the target tile
## (altar_place_requested) and nothing else is used or thrown; an AltarMark shows over the head.
## M5c, in a session: the channel goes as the CHANNEL request (SessionHost.attach_local_op turns F with nothing to pick up
## into it), the click while carrying as ALTAR_PLACE; `carrying_altar` comes from the host's state (its held byte); the
## channel of a player drawn from states comes with show_state().
## M7a (`gear_on`: offline Main's player; M7c: a session's local player and the host's members too): a click with armour
## selected asks to put it on (equip_requested; Main, items/gear.gd; M7c: an ARMOR request); a heretic's knife hit (take_hit
## with `armored`) is lessened by the worn armour and wears it; with Config.GEAR_BROKEN_UNUSABLE a broken item makes no
## frame (gear_refused; M7-fix: the host refuses its USE too).
## M7b: a click with a build piece selected is a USE without an action like a torch's (place_requested: offline Main builds,
## items/building.gd; M7c: the host builds from the USE); the axe plays its own body action and lands on
## Forest.impact_tick (action_impact: offline Main chops; M7c: the host).
## M9a (`skills_on`: offline Main's player and allies; a session's players keep it off until M9c): the skill keys 1 2 3 R
## (combat/skills.gd: Skills.prepare decides a press, the HUD marks a refusal) put a skill's body action into the frame
## (frame.skill, its slot and target); action_item is the skill id then (the herbalist's throw keeps its potion) and
## action_impact comes on the skill's impact frame (Skills.impact_tick): offline Main lands it (Skills.land). `skills` holds the
## cooldowns, the class meter and the refusal mark; step_frame ticks it, take_hit and a poison tick feed the paladin's
## conviction, a death loses the meter. `skill_aim_target` = the ally a heal or buff would go to now (Skills.aim_target from
## `party_provider`, the players on this map: Main's AllyMark draws a ring under it). Without `skills_on` key 1 is M6's throw.
## M9b: a skill's frame carries the selected hotbar slot (a weapon skill's stack: action_slot) and a point skill's point
## (throw_to -> action_target); take_hit takes the paladin's oath ward off a hit (after the armour), shown over the head (WARD).
## M9c (sessions): every frame carries the mouse (`cursor`); a skill key's frame is a SKILL request (the herbalist's key 1 a THROW,
## as since M6b), which a session sends and its host resolves again from its own state (SessionHost._skill). The host's members
## keep `skills_on` with `skills_clock_external`: the host counts their skill clock once a host tick (SessionHost.tick), not once
## a frame. A client's own player has `skills_on` for its keys and HUD; its `skills` shows the host's (the skills message).
## M10a (offline first; M10b: in sessions too, the host's prayer sets it, a client's from the host's events): `prayer_role` (Prayer.Role, the prayer at the altar sets it): while PRAYING the
## frame's move keys are the prayer's answers (they ride in the frame as they are, Prayer.step reads them from last_input) and
## step_frame does not move the player (it faces the altar, prayer_face); nothing else starts (no use, drink, throw, dash, channel;
## a skill key is refused with the HUD's mark, Skills.WHY_PRAYING). While MEDITATING the frame is as usual (a move breaks the
## meditation, Prayer). The zeal (SkillState.zeal_*) shows over the head (EffectMarks.Kind.ZEAL); the PrayerMark shows the turn's
## arrow (not over this machine's own player: its HUD prompt), the joined / left ring and the meditation's ring and bar (Main sets it).
## M11b (`capture_on`: offline Main's player, M11c: a session's local player too): a click with the snare selected (items/capture.gd:
## Capture.refusal on the creature under the mouse, from `herd_provider`) puts the throw into the frame with that creature
## (action_capture), or says why not (capture_refused: nothing starts, nothing is spent); it lands on Capture.impact_tick (action_impact:
## Main takes the creature). A heretic's knife hit counts the world's collection defence with the worn armour's (Collection.defence_bonus).

signal action_started(item: StringName, anim: int, target: Vector2i)
signal action_finished(anim: int)
## M3a: the playing action reached Mining.impact_tick() (the pickaxe lands; offline, Main mines then).
signal action_impact(item: StringName, anim: int, target: Vector2i)
## M3a, offline: a frame used a placeable item (the torch) from hotbar slot `slot` on tile `cell`.
signal place_requested(slot: int, cell: Vector2i)
## M4a: a hit landed (`downed`: it took the player to 0 HP), the down time ran out or the player gave up
## (it is dead now), the respawn time is up, a revive got it back up.
signal hurt(amount: int, downed: bool)
signal died
signal respawn_due
signal revived
## M6a: a drink or a throw the controls did not start (Potions.WHY_*), for the log.
signal potion_refused(what: String, why: String)
## M5b: the purification channel started around tile `cell` / ran its time (purify around `cell`) / was broken (`why`:
## "moved", "dash", "use", "hit", "down"); a holy water pour the controls did not start (Purify.WHY_*); the carrier's
## click to put the altar down on tile `cell`.
signal channel_started(cell: Vector2i)
signal channel_done(cell: Vector2i)
signal channel_broken(why: String)
signal purify_refused(what: String, why: String)
signal altar_place_requested(cell: Vector2i)
## M7a: a click with armour selected in hotbar slot `slot` (Main puts it on); a use the gear rules did not start.
signal equip_requested(slot: int)
signal gear_refused(what: String, why: String)
## M9a: a skill key of slot `slot` (Skills.Slot) was refused (`why`: Skills.WHY_* or a throw's Potions.WHY_*; nothing spent) /
## started skill `id`'s action.
signal skill_refused(slot: int, id: StringName, why: String)
## Space was pressed and the stamina for a dash does not come back in time for it (the HUD says so: his eyes are not on the bar).
signal dash_refused
signal skill_started(slot: int, id: StringName)
## M10a: a use, a drink, a throw or a dash pressed while praying (nothing starts; `what` for the log).
signal prayer_refused(what: String)
## M11b: a click with the snare that was refused (Capture.WHY_*; nothing starts or is spent), at creature `c` (null: none under the mouse).
signal capture_refused(why: String, c: CreatureSim)
## 2-3 text: a click with nothing in hand or with a thing no click uses (WorldItems.use_action's reason; nothing starts).
signal use_refused(why: String)

## Longest tick (px) drawn between its ends: two walking steps (2.4 px) and some float slack. One
## frame per tick is one step; more only while the host catches a client up (net/input_gate.gd),
## and such a tick is drawn at its end (update_draw).
const MAX_DRAWN_STEP_PX: float = 2.5 * Config.WALK_SPEED / Config.NET_TICK_RATE
## IMPL (M4a): the hit flash tint (a placeholder: no flash art exists).
const HIT_FLASH: Color = Color(1.0, 0.55, 0.45)

## Read the move_* actions each physics tick. Off for players driven by tests or the session.
@export var local_input: bool = true
## Mouse aim, hotbar use and body actions (offline local player, see the class comment).
@export var controls: bool = false

var inventory: Inventory = Inventory.new()
## Aim (updated each controls tick): the mouse in world px, its sector and target tile, and whether
## the player is aiming (facing the mouse).
var aim_point: Vector2 = Vector2.ZERO
var aim_sector: int = Aim.Sector.SOUTH
var aim_cell: Vector2i = Vector2i.ZERO
var aim_active: bool = false
## Offline (TorchThrow): Shift is down this tick, and the tile a click would throw the torch in his hand to (NOWHERE: it would not).
var throws_far: bool = false
## He means to walk, not to run: read with the keys each tick (wants_stroll).
var strolls: bool = false
var throw_cell: Vector2i = TorchThrow.NOWHERE
var _click_far: bool = false  # as the click still waiting (_buffer_use) was made
## Test / screenshot aim: when set, the mouse is this far from the feet and the player always aims.
var test_aim: Variant = null
## Players shown from received states (the other players on a client) hold what the state says;
## every other player holds its inventory's selected stack (held_id()).
var held_from_state: bool = false
var state_held: StringName = &""
## What another machine's player had in hand when its action began (view only: a cleric's drink is no spell; the last potion leaves the hand
## before the drink ends).
var _shown_item: StringName = &""
var _his_weapon: StringName = &""  # a friend's of his class, as it was last in his hand: which of its kinds it is
var told_drinks: bool = false  # and that he drinks or eats with it (PlayerState.drinks): a cast plays the same action
## Whether its action is a skill's (NetCombat.casts; view only: what it holds is not what is heard), and whether the swing met something when it began.
var shown_casts: bool = false
var shown_land: int = -1  # and then on about which of its ticks that lands
var _shown_bites: bool = true
## Which of his weapon's blows he is seen in.
var strokes: Strokes = Strokes.new()
## The ticks of his own that strokes are counted by: of his frames where he is played (step_frame), of the game where he is shown.
var own_clock: int = 0
## IMPL: the picture has an action some ticks before the way it faces and what it holds (Interpolation.sample: those are the older state's): one
## state's time (Config.NET_STATE_HZ).
const SHOWN_LATE_TICKS: int = Config.NET_TICK_RATE / Config.NET_STATE_HZ
## The body action playing (RigData action anim) or -1, ticks since it started, its item and target.
var action_anim: int = -1
var action_tick: int = 0
var action_item: StringName = &""
var action_cell: Vector2i = Vector2i.ZERO
## M4a: the playing action's aim (Combat.aim_code), health and the rest (actors/vitals.gd), and whether
## the last frame held F.
var action_aim: int = 0
var vitals: Vitals = Vitals.new()
## What this player has eaten and what is left of it. The host's and the lone game's: a session's client knows nothing of it yet.
var meal: Meal = Meal.new()
var interact_held: bool = false
## Whether it gets a downed player up right now (Arena._revive says it each tick, of the one it chose; F held alone does not). Not sent: the hits are the
## host's.
var reviving: bool = false
## M6a: drinking and throwing potions (Main turns it on for the offline player; M6b: the session for its local
## player). `ui_locked`: a panel (crafting) takes the keys, the player stands (offline here, in a session
## SessionBots.local_action). The
## playing action's hotbar slot, the grade of the item it plays and a throw's landing point.
var potions_on: bool = false
## ● R124: the key that drinks a healing potion whatever is in hand works, and the HUD has its slot (Main turns it on, in a session too).
var heal_key_on: bool = false
## M5a: a click with seeds selected plants them (Main turns it on for the offline player; M5c: and the session's local
## player, whose seed click is a USE the host plants; off, the click makes no frame, as potions_on did in M6a's sessions).
var farming_on: bool = false
## M5b (Main turns it on offline; M5c: and for the session's local player): holy water and the purification channel. The channel's state (PlayerSim
## channel_tick / channel_cell), whether this player carries the altar (Main sets it; AltarMove) and how long F has been
## held aimed at the altar (Main counts it, Config.ALTAR_PICKUP_HOLD_TICKS).
var purify_on: bool = false
## M7a: armour, its defence and its wear on knife hits (Main turns it on offline; M7c: the session's players too).
var gear_on: bool = false
## The talents cut into its silver gear work, and the elites it fells count for this character (null: neither; Talents).
var talents: Talents = null
## The names its deeds gave its weapon, some with their gleam (Vow; the local player's alone, null: none).
var deed_names: Vow = null
## What it had on when it last went down (Gear.in_use): what a death wears, whatever it takes off or picks in the hotbar while down.
var down_gear: Array[ItemStack] = []
var channel_tick: int = 0
var channel_cell: Vector2i = Vector2i.ZERO
var carrying_altar: bool = false
var altar_hold_ticks: int = 0
## M5-fix: this carrier went down and no place allowed the altar (AltarMove.set_down_fallback); it keeps it and nobody
## searches again until it is up (Main.check_carriers, SessionHost._check_carriers).
var altar_set_down_failed: bool = false
var altar_mark: AltarMark
## R84: another player's name over its head (made on first use: Main._update_head_names, a session only).
var head_name: HeadName = null
var _channel_pending: bool = false
## 2-1b: the input buffer: ticks left for a click, Space and a skill key (0 = none held) and which skill key (BUFFER_KEY_1 = key 1, else
## the Skills.Slot of key 2 3 R). A click and the herbalist's throw are for the hotbar slot selected at the press (_buffer_*_slot).
var _buffer_use: int = 0
var _buffer_use_slot: int = -1
var _buffer_dash: int = 0
var _buffer_drink: int = 0  # the drink key
## "싸우면서 일으키기": a revive counts only while he does nothing else (Arena.reviver_for), and with the attack held down he never did. So while he holds F beside one
## who is down, the attack held or mashed begins no new blow, till that one is up or F is let go. A click by itself still strikes. A cleric, who gets them up at
## once, only taps F: his tap in the middle of a blow is kept till it is over, for `_lift_kept` ticks yet.
var _lift_kept: int = 0
var _lifting: bool = false  # he has been at it himself since F went down
var _f_down: bool = false  # F itself, this tick
## PROVISIONAL (by feel): a click is kept for no more than what takes so long (_first_blow_waits): a tool's work and a drink 36 ticks, a sword's and a bow's blow 48.
const FIRST_BLOW_TICKS: int = 40
var _buffer_skill: int = 0
var _buffer_skill_key: int = -1
var _buffer_skill_slot: int = -1
var _skill_walk: int = 0  # so many ticks yet may a skill pressed on the walk wait for somebody it meets (HeldBlow.skill_waits)
var _skill_walks: bool = false  # and does
var _walked_ago: int = HeldBlow.LIFT_TICKS + 1  # ticks since a walk key was down
var _skill_stood: int = 0  # the ticks he has stood since
var _click_walk: int = 0  # a click by itself (HeldBlow.click_waits), the same way
var click_waits: bool = false  # and it does so in this tick, for what shows it (AimMark3D)
var _press_down: int = 0  # the ticks its button has been down since, till the blow (0: it was let go, or he stood)
const BUFFER_KEY_1: int = -2
var _reeled: bool = false  # staggered when the last frame was made
## A press of the use button that was not for the held item: the HUD took it (take_use, read by the next make_frame), and the button is
## still down from it or from a click with the altar carried (no repeat until it is let go: the click that puts the altar down swings nothing).
var _press_taken: bool = false
## The tick after which a closing window took the keys' presses (take_presses; -1: none).
var _keys_taken: int = -1
## The skill held back while its key is down (the settings' choice).
var aim: SkillAim = SkillAim.new()
var _hold_taken: bool = false
## F has been down since before this player went down (make_frame).
var _f_from_before: bool = false
var ui_locked: bool = false
var action_slot: int = 0
var action_grade: int = ItemDB.Grade.NONE
var action_target: Vector2 = Vector2.ZERO
var effect_marks: EffectMarks
## Before the hand of the local player alone (Main._watch_talents).
var talent_light: TalentLight
## The band his blow leaves in the air, where his figure is a tall one.
var swing_arc: SwingArc
## M9a (Main turns it on offline for its player and the allies; a session's players keep it off until M9c): the skill kit.
## `skills`: the cooldowns, the class meter, the HUD's refusal mark (actors/skill_state.gd).
var skills_on: bool = false
## ThirdHit works where he is (Main), so his weapon's card tells of it.
var third_on: bool = false
## So does a swing that knocks a bolt away (Swat).
var swat_on: bool = false
## On a session's host, a guest: the foes are behind on the screen he swings at (FoeTrail).
var sees_late: bool = false
var skills: SkillState = SkillState.new()
## M9c: the skill clock (SkillState.tick: the cooldowns, the meter's rules, the ward) is counted by someone else once a game
## tick, not by step_frame (a session host's members: SessionHost ticks them on host time, frames or no frames).
var skills_clock_external: bool = false
## M9a: returns the players the near-cursor pick may choose from (Array[Player]: the players on this player's map, in a fixed
## order; Main sets it offline). Unset: this player alone.
var party_provider: Callable = Callable()
## Whether a foe this archer hit lately stands where a star could fall on it (ChoiceCasts.marked; Main; unset: the landing tells).
var mark_provider: Callable = Callable()
## The fight of the map it is on (Main; Arena; a guest's: as he is shown it), for a skill that picks a foe at the press (Thief.pick) or lands on the
## ground (Skills.on_ground).
var arena_provider: Callable = Callable()
## The attack held down while he walks (HeldBlow).
var held_blow: HeldBlow = HeldBlow.new()
## M9a: the skill the playing action is (&"" = none), its slot and the ally it goes to (node instance id, 0 = none).
var action_skill: StringName = &""
var action_skill_slot: int = -1
var action_skill_target: int = 0
## M9a: the ally a heal or buff of this player would go to now (Skills.aim_target, every controls tick; null = none).
var skill_aim_target: Player
## M9 review: a press now would be refused on that ally (the cleric's heal on an ally at full HP: Skills.aim_refused); the ring
## shows dim then.
var skill_aim_refused: bool = false
## M10a: this player's part in the prayer at the altar (Prayer.Role: none, praying, meditating; the prayer sets it), the way it faces
## while praying (toward the altar), and the marks over its head (Main shows them from the prayer).
var prayer_role: int = 0
var prayer_face: int = RigData.Dir.NORTH
var prayer_mark: PrayerMark
## R83 (the human picked the 12-11 report's dungeon1-1): a faint light on the bodies round this player (not the ground) in the dungeons, so a
## heretic's warning reads outside the torches (TorchLight.body_light; _sync_view turns it on).
var body_light: PointLight2D
## M11b (Main turns it on offline; M11c: the session for its local player): the snare's click. `herd_provider` returns the herd of this
## player's map (Creatures, or null: no creatures here; a client's: its mirror), and `action_capture` is the id of the creature the
## playing throw goes to (0 = none).
var capture_on: bool = false
var herd_provider: Callable = Callable()
var action_capture: int = 0
var _mouse_moved_msec: int = -1000000
## make_frame(): the mouse aimed or the use button was held (step_frame() adds "an action plays").
var _aim_input: bool = false

var data: WorldData
## Feet position (float, simulation). `position` is this rounded (or between ticks, see above).
var sim_position: Vector2 = Vector2.ZERO
var facing: int = RigData.Dir.SOUTH
## One of eight: the way he is shown looking (looks).
var shown: WayShown = WayShown.new()
## Whether his arrow goes with the mouse until it leaves.
var drawing: DrawAim = DrawAim.new()
var last_input: Vector2i = Vector2i.ZERO
## Walk animation (input held), idle otherwise.
var walking: bool = false
var character: Character
## Draw between the last two simulation ticks (see the class comment). Off = draw at sim_position.
var smooth_draw: bool = true
## 2-1a (Sfx): what the sounds last saw of this player (-1 = nothing yet: the first look plays nothing).
var _snd_hp: int = -1
var _snd_life: int = -1
var _snd_anim: int = -1
var _snd_tick: int = 0
var _snd_husk: int = 0  ## a thief's husk: the ticks it had left, and how many a blow had met
var _snd_sheds: int = 0
var _snd_dash: bool = false  ## and one that slips past a foe (Thief): it sounds and dusts the same
## A blow has passed them by in this dash already (near_miss).
var _near_missed: bool = false
## Blows that landed and HP an oath kept, since they came to this world (FightRecord).
var blows_taken: int = 0
## Bottles drunk, thrown and poured and dishes eaten, the same way (Vow): by who runs him, offline Main or the host; a guest's machine counts its own
## player's as they leave the bag the host sends (SessionClient._count_bottles).
var bottles_used: int = 0
var ward_saved: int = 0
## Where who strikes him now stands (the ground there), only while the blow is dealt (take_hit): the picture's alone (Feel.player_hp). INF: from no side.
var struck_from: Vector2 = Vector2.INF
## The element on what he wears that took more off that blow, as long (Feel._mail). &"": none, or more made no difference. A guest's machine is not told.
var guarded: StringName = &""
var _snd_channel: bool = false
var _snd_at: Vector2 = Vector2.INF
var _snd_walked: float = 0.0
## 2-1a (Feel): the stagger the effects last saw (a blow restarts it, a poison tick does not), and the hit pause (hold_pose, shown_tick): the syncs
## its pose still has to stay, the action's tick at which it was struck, the one at which its frame would have gone, and the one at which it went (-1: none).
var _snd_hurt: int = 0
var _snd_invuln: int = 0
## His hat was seen to hold in what he does now (_show_held): once for each thing he does.
var _held_told: bool = false
## That hat was whole at the last look (a blow may break the hat that held against it). It keeps the word from one with none whose state came late to a
## guest's machine, the stagger over in it and the invulnerability not.
var _snd_firm: bool = false
var _hold: int = 0
var _hold_from: int = -1
var _hold_to: int = -1
var _hold_gone: int = -1
## How a thief's action under way is drawn (ThiefArt.PLAYS; &"": as it is). View only.
var _plays: StringName = &""
## 2-1a (Feel): syncs since the view last saw an action land (a blow that cuts the swing off the same tick still counts).
var _land_age: int = 1000000
## sim_position when the latest tick started: the drawing moves from here to sim_position.
var tick_from: Vector2 = Vector2.ZERO


func _init() -> void:
	process_physics_priority = -1  # begin_tick() before the session steps this player in the same tick
	character = Character.new()
	character.name = &"Character"
	add_child(character)
	swing_arc = SwingArc.new()
	add_child(swing_arc)
	effect_marks = EffectMarks.new()
	add_child(effect_marks)
	talent_light = TalentLight.new()
	add_child(talent_light)
	altar_mark = AltarMark.new()
	add_child(altar_mark)
	prayer_mark = PrayerMark.new()
	add_child(prayer_mark)
	body_light = TorchLight.body_light()
	add_child(body_light)


func setup(p_data: WorldData, class_id: String, feet: Vector2, p_facing: int = RigData.Dir.SOUTH) -> void:
	data = p_data
	character.class_id = class_id
	sim_position = feet
	tick_from = feet
	facing = p_facing
	last_input = Vector2i.ZERO
	walking = false
	action_anim = -1
	action_tick = 0
	vitals = Vitals.new()
	channel_tick = 0
	carrying_altar = false
	altar_hold_ticks = 0
	altar_set_down_failed = false
	skills = SkillState.new()
	if class_id == "cleric":
		skills.gain(class_id, Config.CLERIC_START_FAITH)  # R83: enough for the first prayer (Config.PRAYER_FAITH_COST)
	action_skill = &""
	action_skill_slot = -1
	action_skill_target = 0
	action_capture = 0
	skill_aim_target = null
	skill_aim_refused = false
	aim.slot = -1
	prayer_role = Prayer.Role.NONE
	prayer_mark.show_mark(PrayerMark.Kind.NONE)
	_sync_view()


func class_id() -> String:
	return character.class_id


func _physics_process(delta: float) -> void:
	begin_tick()
	if local_input and data != null:
		if controls:
			var way: Vector2i = read_input(prayer_role == Prayer.Role.PRAYING)
			strolls = wants_stroll()
			throws_far = TorchThrow.wanted(way)
			tick_controls(way, mouse_world(), mouse_aiming(), Input.is_action_just_pressed(&"use_item"),
				Input.is_action_pressed(&"use_item"), delta, Input.is_action_just_pressed(&"dash"),
				Input.is_action_pressed(&"interact"), Input.is_action_just_pressed(&"skill_1"), aim.read(self), Input.is_action_just_pressed(&"drink_heal"))
		else:
			apply_input(read_input(), delta)
	_step_torch_glow()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and aim != null:
		aim.slot = -1  # the engine lets every key go there: nobody's hand did


func _input(event: InputEvent) -> void:
	if controls and event is InputEventMouseMotion:
		_mouse_moved_msec = Time.get_ticks_msec()


## Where the mouse points in the world (the engine's canvas transform: camera and window stretch).
func mouse_world() -> Vector2:
	_aim_past = Vector2.ZERO
	if test_aim != null:
		var offset: Vector2 = test_aim
		return sim_position + offset
	if Pad.on:
		return Pad.aim_point(self)
	if View3D.live != null:  # R96: the ground under the mouse in the 3D view
		var on_ground: Vector2 = View3D.live.mouse_px()
		if on_ground != Vector2.INF:
			_aim_past = View3D.live.past
			return on_ground
	return get_global_mouse_position() - PlayerCamera.shake_now()  # 2-1a: the camera's shake never moves the aim


## Where the skill of slot `s` goes with the mouse at `mouse`: there. With a controller, where the stick has it for that skill, or had it a moment ago (Pad).
func skill_mouse(s: int, mouse: Vector2) -> Vector2:
	return Pad.aim_point(self, Skills.slot_skill(self, s)) if Pad.on and test_aim == null else mouse


## View3D.past of the last mouse_world(): for a shot alone. A swing is measured over the ground from the feet, and what it means is there.
var _aim_past: Vector2 = Vector2.ZERO


## The bow's arrows and the staff's light; the archer's piercing arrow flies whatever is in the hand.
func _aim_shoots(skill: bool = false) -> bool:
	if skill and Skills.kit_skill(class_id(), Skills.Slot.IDENTITY) == Skills.PIERCING_ARROW:
		return true
	var held: ItemStack = inventory.selected_stack()
	var a: Combat.Attack = Combat.attack_for(held.id) if held != null else null
	return a != null and a.kind != Combat.Kind.MELEE


## The aim code a blow or a shot begun now goes along: make_frame's, for what shows it (AimMark3D). With nothing in hand to strike by: a skill's.
func aims() -> int:
	var held: ItemStack = inventory.selected_stack()
	return _aim_at(aim_point, held == null or Combat.attack_of(self, held.id) == null)


## The aim code of the melee blow begun now, by the skill of slot `slot` or with what he holds, where the mouse is on a foe it reaches (CloseAim); else _aim_at's.
func _blow_at(at: Vector2, slot: int = -1, skill: bool = false) -> int:
	return CloseAim.of(self, at, slot, _aim_at(at, skill))


## The same as he stands, for what shows it: make_frame's.
func blows() -> int:
	return _blow_at(aim_point)


## Where the mouse was (_aim_at's code) as the blow with the aim code `_pointed_for` began (AimMark3D.tip_way).
var _pointed: int = 0
var _pointed_for: int = -1


## The aim code of the mouse: as it was when what he does now began, as it is while he does nothing.
func points() -> int:
	return aims() if action_anim < 0 else _pointed if action_aim == _pointed_for else action_aim


## M4-fix: the drawn shot flies through the mouse.
func _aim_at(at: Vector2, skill: bool) -> int:
	return Combat.aim_code(at + (_aim_past if _aim_shoots(skill or action_skill == Skills.PIERCING_ARROW) else Vector2.ZERO) - Combat.aim_origin(sim_position))


## 2-1a: the player has moved the mouse at least once (no test aim): the camera may lean toward it (PlayerCamera).
func mouse_used() -> bool:
	return test_aim == null and _mouse_moved_msec > -1000000


## 2-1a (Feel): its own hit landed: the frame of the pose that is shown now stays `ticks` syncs longer than it would have. (From the blow on they would
## not be seen: a frame lasts Config.ACTION_FRAME_TICKS as it is.) A tall figure's pictures go by faster, and its blow leaves a band that goes too (SwingArc):
## it stops at once, as what it struck shudders. A flurry's blows leave no time for it.
func hold_pose(ticks: int = Config.HITSTOP_TICKS) -> void:
	_hold = maxi(_hold, ticks)
	if action_anim >= 0 and _hold_to < 0 and heard_item() != Thief.FLURRY:
		_hold_from = action_tick
		_hold_to = (action_frame() + 1) * Config.ACTION_FRAME_TICKS if character == null or character.tall == null else action_tick + 1


## Whether its pose was held for what it does now.
func pose_held() -> bool:
	return _hold_to >= 0


## The tick of the action under way that its picture shows, once a sync: its own, but for a snare's (Capture.seen_tick) and for a pose that is held. What comes after that goes by the
## faster and ends with the action, which knows nothing of it.
func _shown_tick() -> int:
	if action_anim == Config.CAPTURE_ANIM and Capture.is_snare(heard_item()):
		return Capture.seen_tick(action_tick)
	if _hold_to < 0 or action_tick < _hold_to:
		return action_tick
	if _hold > 0:
		return _hold_to - 1
	if _hold_gone < 0:
		_hold_gone = action_tick
	var last: int = action_ticks(action_anim)
	return _hold_to + (action_tick - _hold_gone) * (last - _hold_to) / maxi(last - _hold_gone, 1)


func _let_go() -> void:
	_hold = 0 if _hold_to >= 0 else _hold
	_hold_from = -1
	_hold_to = -1
	_hold_gone = -1


## 2-1a (Feel): its action's landing frame (impact_tick_of; Config.ACTION_FRAME_TICKS x 2 with an empty hand) came at most `ticks` ago: by the
## action under way, or by the last landing the view saw.
func landed_within(ticks: int) -> bool:
	if _land_age <= ticks:
		return true
	if action_anim < 0:
		return false
	var land: int = landing_tick()
	return action_tick >= land and action_tick - land <= ticks


func landing_tick() -> int:
	var item: StringName = heard_item()
	return _lands_at(item) if not item.is_empty() else Config.ACTION_FRAME_TICKS * 2


## Whether he drinks or eats; of a friend that is told.
func sips() -> bool:
	return action_anim == Config.DRINK_ANIM and Potions.is_drink(heard_item()) and (told_drinks or not held_from_state)


## Whether his weapon is out of his hands for as long as what he does lasts: he throws, drinks or eats.
func empty_handed() -> bool:
	return action_anim == RigData.Anim.THROW or sips()


## The tick on which a figure with a timing of its own (TallActs) is to be seen to strike; -1: he strikes nothing. Which skill a friend does is not told, but what it
## does is, ahead of the picture (SessionClient.draw_others): then it is the one of his class's that lands nearest to that. Till then, if what is in his hand does not play
## this action, it may be the one that lands last, so that his arm never goes back up.
func _seen_to_land() -> int:
	if sips():
		return -1
	var in_hand: ItemDB.ItemDef = ItemDB.get_def(heard_item())
	if held_from_state and (shown_casts or in_hand == null or in_hand.action != action_anim):
		var lands: int = -1
		for id: StringName in Skills.of_class(class_id()):
			if Skills.anim(id) == action_anim:
				var at: int = Skills.impact_tick(id)
				if lands < 0 or (absi(at - shown_land) < absi(lands - shown_land) if shown_casts else at > lands):
					lands = at
		if lands >= 0:
			return lands
	return landing_tick()


## impact_tick_of for the action under way, played with `item`: of a flurry's blows the last that has landed by now.
func _lands_at(item: StringName) -> int:
	return Thief.landing(item, action_tick) if item == Thief.FLURRY else impact_tick_of(item, action_anim)


## What its action is done with, as far as this machine knows.
func heard_item() -> StringName:
	return _shown_item if held_from_state else action_item


## True while the mouse moved within Config.AIM_HOLD_SEC (always with a test aim).
func mouse_aiming() -> bool:
	if test_aim != null:
		return true
	if Pad.on:
		return Pad.aiming()
	return Time.get_ticks_msec() - _mouse_moved_msec < int(Config.AIM_HOLD_SEC * 1000.0)


## One simulation tick of the offline controls: 8-way move input, the mouse in world px, whether the
## mouse aims, use pressed this tick / held. make_frame() + step_frame(): the running action
## advances (and may end), the aim is updated, use may start an action (the selected hotbar item's),
## then the player moves (unless an action locks it) and faces the mouse while aiming or the
## movement otherwise. M4a: `dash` (Space this tick) and `interact` (F held). M6a: `skill` (the skill key 1
## this tick: the herbalist's potion throw). While `ui_locked` (a panel is open) the frame is empty. M9a: `skill_slot` (the skill
## key 2 / 3 / R pressed this tick: Skills.Slot, -1 = none; key 1 is `skill`); with `skills_on` a skill key pressed while a
## panel is open is refused (Skills.WHY_PANEL: the HUD marks it).
func tick_controls(input: Vector2i, mouse: Vector2, aiming: bool, use_pressed: bool, use_held: bool, delta: float,
		dash: bool = false, interact: bool = false, skill: bool = false, skill_slot: int = -1, drink: bool = false) -> void:
	if ui_locked:
		if skills_on and (skill or skill_slot >= 0) and not presses_gone():
			var slot: int = skill_slot if skill_slot >= 0 else Skills.Slot.IDENTITY
			_refuse_skill(slot, Skills.slot_skill(self, slot), Skills.WHY_PANEL)
		input = Vector2i.ZERO
		aiming = false
		use_pressed = false
		use_held = false
		dash = false
		interact = false
		skill = false
		skill_slot = -1
		drink = false
	var f: NetProtocol.InputFrame = make_frame(input, mouse, aiming, use_pressed, use_held, dash, interact, skill,
		skill_slot, drink)
	# The request first, where the frame was made, then the step (the host's order, SessionHost.run_frame): a step over a tile border
	# would put the aimed tile out of reach.
	if f.op == NetProtocol.Op.USE and f.anim < 0:
		place_requested.emit(f.slot, f.cell)
	if f.altar_place:
		altar_place_requested.emit(f.cell)  # M5b: Main puts the carried altar down (or says why not)
	step_frame(f, delta)


## M5b: puts the purification channel into the next frame (Main, on F with nothing to pick up; the frame starts it
## when Purify.channel_refusal allows and the player stands free, PlayerSim.step).
func request_channel() -> void:
	_channel_pending = true


## Why PlayerSim starts no channel right now where the land would take one ("" = it starts): flinching, an action or a dash under way, or
## walking (`dir`: the move keys).
## A session's request says it too (RequestHint).
func channel_wait(dir: Vector2i) -> String:
	if vitals.staggered():
		return Purify.WHY_FLINCH_POOL if Purify.pools_on(data, [Aim.feet_cell(sim_position)] as Array[Vector2i]) else Purify.WHY_FLINCH
	if Skills.busy(self):
		return Skills.WHY_BUSY
	return Prayer.WHY_MOVING if dir != Vector2i.ZERO else ""


## M9a: the skill key pressed this tick other than key 1 (Skills.Slot: 2 = WEAPON, 3 = CHOICE, R = SIGNATURE; -1 = none).
static func pressed_skill_slot() -> int:
	if Input.is_action_just_pressed(&"skill_2"):
		return Skills.Slot.WEAPON
	if Input.is_action_just_pressed(&"skill_3"):
		return Skills.Slot.CHOICE
	if Input.is_action_just_pressed(&"skill_signature"):
		return Skills.Slot.SIGNATURE
	return -1


## M11b: the herd of this player's map (herd_provider; unset or none: null).
func herd_here() -> Creatures:
	if herd_provider.is_valid():
		var got: Creatures = herd_provider.call()
		return got
	return null


func has_mark() -> bool:
	return not mark_provider.is_valid() or mark_provider.call()


## M9a: the players the near-cursor pick may choose from (party_provider; unset: this player alone).
func party() -> Array[Player]:
	if party_provider.is_valid():
		var got: Array[Player] = party_provider.call()
		return got
	var alone: Array[Player] = [self]
	return alone


## M9a: a skill key of slot `slot` resolved by Skills.prepare into frame `f` (the skill's action toward the target tile, its
## slot and target; the herbalist's throw as M6's THROW frame), or refused (the HUD's mark, skill_refused).
func _skill_frame(f: NetProtocol.InputFrame, slot: int, mouse: Vector2) -> void:
	f.cursor = Skills.on_ground(self, Skills.slot_skill(self, slot), mouse)
	var prep: Skills.Prepared = Skills.prepare(self, slot, f.cursor, party())
	if prep.ok() and f.dash:
		# M9 review (PROVISIONAL README "M9a 거부"): the dash pressed in the same tick wins (PlayerSim: an action does not start
		# under a dash, the M6-fix rule), so the key is refused here with its HUD mark instead of vanishing (the host does the
		# same, SessionHost._skill).
		prep.why = Skills.WHY_BUSY
	if not prep.ok():
		_refuse_skill(slot, prep.id, prep.why)
		return
	f.cell = aim_cell
	f.cuts = mid_action()
	f.skill = prep.id
	f.skill_slot = slot
	f.skill_target = prep.target.get_instance_id() if prep.target != null else prep.foe
	if prep.id == Skills.POTION_THROW:
		f.op = NetProtocol.Op.THROW
		f.slot = prep.potion_slot
		f.anim = RigData.Anim.THROW
		f.item = prep.item
		f.throw_to = prep.throw_to
	else:
		f.op = NetProtocol.Op.SKILL  # M9c: a session sends it (the host resolves it again); offline Main plays it as resolved here
		f.anim = Skills.anim(prep.id)
		f.item = prep.id
		f.slot = inventory.selected  # M9b: the weapon skill's stack (its tier-1 damage and wear: Skills.weapon_stack)
		f.throw_to = prep.throw_to  # M9b: a point skill's point (Skills.reach_point)


## M9a: marks slot `slot` refused on the HUD (SkillState.refuse) and says why (skill_refused).
func _refuse_skill(slot: int, id: StringName, why: String) -> void:
	if why.is_empty():
		return
	skills.refuse(slot, why)
	skill_refused.emit(slot, id, why)


var _drink_asked: bool = false


## The drink key pressed in an open window (Main): it is the one key that works there, for it needs neither the feet nor the hand. In the next frame.
func ask_drink() -> void:
	_drink_asked = true


## M9c: a skill key of slot `slot` pressed while a panel holds the keys (a session's input, SessionBots.local_action; offline
## tick_controls does the same): refused with the HUD's mark (Skills.WHY_PANEL).
func refuse_skill_key(slot: int) -> void:
	if skills_on and slot >= 0 and not presses_gone():
		_refuse_skill(slot, Skills.slot_skill(self, slot), Skills.WHY_PANEL)


## M9c: a session client shows a ward of `pct` percent with `ticks` left over this player (the host's ward events; 0 = none).
func show_ward(pct: int, ticks: int) -> void:
	if skills.ward_pct == pct and skills.ward_ticks == ticks:
		return
	skills.ward_pct = pct
	skills.ward_ticks = ticks
	_sync_view()


## M10b: a session client shows zeal of `pct` percent with `ticks` left on this player (the host's ZEAL events; 0 = none): the
## mark over its head (redrawn when it comes or goes), the local HUD's icon and bar. M10-fix: `from_prayer` = a prayer's zeal, not
## only a meditation's (the host's rule; kept should this client go on alone, Main._go_offline_combat).
func show_zeal(pct: int, ticks: int, from_prayer: bool = true) -> void:
	var was: bool = skills.zealous()
	skills.zeal_pct = pct if ticks > 0 else 0
	skills.zeal_ticks = ticks if pct > 0 else 0
	skills.zeal_from_prayer = from_prayer and skills.zealous()
	if was != skills.zealous():
		_sync_view()


## M9a: restores up to `amount` HP (PlayerSim.heal: not past the maximum, only while up). Returns the HP gained.
func heal_hp(amount: int) -> int:
	var st: PlayerSim = to_sim()
	var gained: int = st.heal(amount)
	if gained > 0:
		load_sim(st)
		_sync_view()
	return gained


## M5b: this player carries the altar now (Main: picked up / put down), shown over its head.
func set_carrying_altar(on: bool) -> void:
	carrying_altar = on
	altar_hold_ticks = 0
	altar_set_down_failed = false
	_sync_view()


## One tick of local input as an input frame (seq 0: a session numbers it). Updates the aim from the
## mouse; a use (pressed, or held with Config.ACTION_REPEAT_WHILE_HELD) of a tool in the selected
## hotbar slot becomes the frame's USE op when no action will still be playing in that frame. The
## look is the facing toward the mouse while aiming or using, -1 otherwise (facing by movement).
##
## M6a (with `potions_on`): a click (not held) with a potion selected drinks it (Config.DRINK_ANIM, when
## Potions.drink_refusal allows), and `skill` throws the selected potion toward the mouse (the throw action;
## Potions.throw_refusal: the herbalist's, Config.THROW_HERBALIST_ONLY). The drink is a USE frame, the throw (M6b)
## a THROW frame, with the action set; the potion works on its effect / release frame (Potions.impact_tick,
## action_impact).
##
## M9a (with `skills_on`): a skill key (`skill` = key 1, `skill_slot` = key 2 / 3 / R as Skills.Slot) goes through the skill kit
## instead (Skills.prepare: the common refusals, then the skill's own): it puts the skill's body action, the skill, its slot and
## the ally it goes to into the frame, or marks the slot refused (skill_refused). The herbalist's identity skill is M6's throw
## (a THROW frame with its potion), a healing or buff potion thrown at the ally nearest the cursor (● R42), poison at the cursor.
##
## `drink` (● R124, with `heal_key_on`): the key that drinks a healing potion out of the bag, whatever is in hand (Potions.heal_slot): the same USE frame as a
## click with that potion in hand.
func make_frame(input: Vector2i, mouse: Vector2, aiming: bool, use_pressed: bool, use_held: bool, dash: bool = false,
		interact: bool = false, skill: bool = false, skill_slot: int = -1, drink: bool = false) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(0, input)
	f.strolls = strolls
	drink = (drink or _drink_asked) and heal_key_on and potions_on
	_drink_asked = false
	var by_pad: bool = Pad.on and test_aim == null
	_walked_ago = 0 if input != Vector2i.ZERO else _walked_ago + 1
	var walks_still: bool = _walked_ago <= (0 if by_pad else HeldBlow.LIFT_TICKS)
	if by_pad:
		Pad.step(skill or skill_slot >= 0 or _buffer_skill > 0 or aim.slot >= 0)
	if _keys_taken >= 0:
		if presses_gone():
			_press_taken = _press_taken or use_pressed
			dash = false
			skill = false
			skill_slot = -1
			drink = false
		_keys_taken = -1
	_hold_taken = use_held and (_press_taken or carrying_altar or (_hold_taken and not use_pressed))
	use_pressed = use_pressed and not _press_taken
	var mashes: bool = held_blow.mashes(use_pressed, inventory.selected != _buffer_use_slot)
	var fight: Arena = arena_provider.call() if (input != Vector2i.ZERO or use_held or use_pressed or _buffer_use > 0 or skill or skill_slot >= 0 or _buffer_skill > 0) and arena_provider.is_valid() else null
	held_blow.watch(fight, sim_position)
	held_blow.walks(sim_position, input, vitals.alive() and not vitals.dashing() and not mid_action() and not vitals.staggered())
	click_waits = false
	_press_taken = false
	var taps: bool = interact and not _f_down
	_f_down = interact
	var lifts: bool = false
	# 2-1b: the input buffer (Config.INPUT_BUFFER_TICKS) holds a press until it can start, or until it runs out (then it goes through
	# as pressed, so a refusal still shows).
	var reels: bool = vitals.staggered()
	if reels and not _reeled:
		clear_input_buffer()  # what he pressed before the blow is gone; what he presses reeling from it waits till he stands
	_reeled = reels
	if ui_locked or carrying_altar or prayer_role == Prayer.Role.PRAYING or not vitals.alive():
		clear_input_buffer()
		if by_pad:
			Pad.forget()
	else:
		var act_ready: bool = not vitals.dashing() and not mid_action() and not reels
		var hold: int = maxi(Config.INPUT_BUFFER_TICKS, 1)  # 1 = goes through at once (no buffer)
		if dash and (not reels or vitals.hurt_ticks <= Config.REEL_DASH_TICKS):
			_buffer_dash = hold
			if _breath_in() > maxi(hold, vitals.hurt_ticks + 1):
				dash_refused.emit()
		dash = not (reels and _buffer_dash == 1) and _buffer_fires(_buffer_dash, _dash_ready() and not reels)
		_buffer_dash = 0 if dash else maxi(_buffer_dash - 1, 1 if reels and _buffer_dash > 0 else 0)
		if dash:
			_lift_kept = 0
			if by_pad:
				Pad.forget()
		if taps and not act_ready and Arena.revive_needed(self) <= Config.PRAYER_TAP_MAX_TICKS and _fallen_beside():
			_lift_kept = maxi(_busy_left(), vitals.dash_ticks) + 2
		interact = interact or _lift_kept > 0
		_lift_kept = maxi(_lift_kept - 1, 0)
		lifts = interact and _fallen_beside()
		_lifting = lifts and (act_ready or _lifting)
		use_pressed = use_pressed and not (lifts and mashes)
		if use_pressed:
			_buffer_use = hold
			_click_walk = HeldBlow.CLICK_TICKS if input != Vector2i.ZERO and not mashes else 0
			_press_down = 1 if use_held and _click_walk > 0 else 0
			_buffer_use_slot = inventory.selected
			_click_far = throws_far
		elif _buffer_use_slot != inventory.selected:
			_buffer_use = 0  # the hotbar was switched since: that click was not for this item
			_press_down = 0
		elif _press_down > 0:
			_press_down = _press_down + 1 if use_held and input != Vector2i.ZERO else 0
		if skill or skill_slot >= 0:
			_buffer_skill = hold
			_buffer_skill_key = skill_slot if skill_slot >= 0 else BUFFER_KEY_1
			_buffer_skill_slot = inventory.selected
			_skill_walk = HeldBlow.SKILL_TICKS if walks_still else 0
			_skill_stood = HeldBlow.STOOD_TICKS - HeldBlow.BACK_TICKS if input == Vector2i.ZERO else 0
		elif _buffer_skill_key == BUFFER_KEY_1 and _buffer_skill_slot != inventory.selected \
				and Skills.kit_skill(class_id(), Skills.Slot.IDENTITY) == Skills.POTION_THROW:
			_buffer_skill = 0  # nor was that throw for this potion
		var owes: bool = owes_swing(inventory.selected_stack())
		var skill_waits: bool = _skill_waits()
		if dash and (_buffer_skill == 1 or _skill_walks):
			_buffer_skill = 0  # he gets away instead
			skill_waits = false
		var over: bool = act_ready or swing_over()
		_skill_stood = _skill_stood + 1 if input == Vector2i.ZERO else 0
		if _skill_stood >= HeldBlow.STOOD_TICKS:
			_skill_walk = 0  # here, then
		if _skill_walk > 0:
			_skill_walk -= 1
			if _skill_walk == 0 and _skill_walks:
				_buffer_skill = 0  # he did not come to anybody: it stays his
		_skill_walks = not skill_waits and over and not dash and _skill_walks_on(fight, mouse)
		var skill_fires: bool = not skill_waits and not _skill_walks and _buffer_fires(_buffer_skill, over and not dash)
		skill = skill_fires and _buffer_skill_key == BUFFER_KEY_1
		skill_slot = _buffer_skill_key if skill_fires and _buffer_skill_key != BUFFER_KEY_1 else -1
		_buffer_skill = 0 if skill_fires else maxi(_buffer_skill - 1, 1 if skill_waits or _skill_walks else 0)
		# The dash wins a tick (PlayerSim), a skill key too: the click waits it out (a key refused starts nothing, so the click goes next).
		var drink_waits: bool = _buffer_use == 1 and (_drink_waits() or _first_blow_waits() or owes)
		if dash and _buffer_use == 1:
			_buffer_use = 0
			drink_waits = false
		# Nor does one start in the last ticks of the cooldown a key waits for: the skill would wait for the whole of it too.
		var makes_way: bool = skill_waits and act_ready
		aiming = aiming or use_held  # (he keeps facing the mouse)
		use_held = use_held and not makes_way and not owes and not _skill_walks and not lifts
		# The drink key goes before a click (with the attack held down it is the drink that starts, not the next blow), and says at once what is against it.
		if drink:
			var why_not_heal: String = heal_refusal()
			if why_not_heal.is_empty():
				_buffer_drink = hold
			else:
				potion_refused.emit("drink", why_not_heal)
		if dash and _buffer_drink == 1:
			_buffer_drink = 0
		var heal_waits: bool = _buffer_drink == 1 and (skill_fires or makes_way or _heal_waits())
		drink = not heal_waits and _buffer_fires(_buffer_drink, over and not dash and not skill_fires and not makes_way)
		_buffer_drink = 0 if drink else 1 if heal_waits else maxi(_buffer_drink - 1, 0)
		_click_walk = maxi(_click_walk - 1, 0) if input != Vector2i.ZERO else 0
		var clicked: bool = _buffer_use > 0 and act_ready and not dash \
			and held_blow.click_waits(fight, self, inventory.selected_stack(), _blow_at(mouse), aim_cell, input, _click_walk)
		click_waits = clicked or _press_down > 0 and act_ready and not dash \
			and held_blow.click_waits(fight, self, inventory.selected_stack(), _blow_at(mouse), aim_cell, input, _click_walk, true)
		use_held = use_held and not click_waits
		use_pressed = not drink_waits and not click_waits and _buffer_fires(_buffer_use, (act_ready or over and _drinks_by_hand()) and not dash and not skill_fires and not makes_way and not owes)
		_buffer_use = 0 if use_pressed or click_waits and not clicked and _press_down >= HeldBlow.HELD_TICKS else 1 if drink_waits or click_waits else maxi(_buffer_use - 1, 0)
		if dash:
			_press_down = 0
	f.dash = dash
	# F still held from before going down (a revive, the altar's lift) is no give-up: that takes a new press.
	if vitals.life != Vitals.Life.DOWN:
		_f_from_before = interact
	elif not interact:
		_f_from_before = false
	f.interact = interact and not (_f_from_before and vitals.life == Vitals.Life.DOWN)
	var slot: int = skill_slot if skill_slot >= 0 else (Skills.Slot.IDENTITY if skill else -1)
	var by_stick: bool = Pad.points(self, mouse)
	var to_mouse: Vector2 = Pad.way_to(self, mouse)
	if by_pad and slot >= 0:
		mouse = skill_mouse(slot, mouse)
		to_mouse = Pad.way(self, true)
		by_stick = true
	# M9c: a SKILL's and a THROW's point on the wire, in whole px (the host's near-cursor pick, a point skill's point, a throw's
	# landing): the skill kit below works from it too, so offline and the host resolve a press alike.
	f.cursor = Vector2(NetProtocol.wire_point(mouse))
	if data != null:
		f.map = data.map_id  # M3b: a request aims at a tile of the map this player stands on
	aim_point = mouse
	aim_sector = Aim.sector(to_mouse, aim_sector) if by_stick else Aim.mouse_sector(sim_position, mouse, aim_sector)
	aim_cell = Aim.target_cell(sim_position, aim_sector)
	f.aim = _blow_at(mouse, slot, skill)
	if action_anim < 0 or slot >= 0:
		_pointed = _aim_at(mouse, skill)
		_pointed_for = f.aim
	var free: bool = vitals.alive() and not mid_action()
	var may_drink: bool = free or vitals.alive() and swing_over()
	var selected: ItemStack = inventory.selected_stack()
	throw_cell = TorchThrow.NOWHERE
	if (_click_far if use_pressed else throws_far) and selected != null and selected.id == TorchThrow.TORCH and data != null and vitals.alive() \
			and not carrying_altar and not ui_locked:
		throw_cell = TorchThrow.as_far(data, sim_position, mouse) if by_pad else TorchThrow.aimed(sim_position, mouse)
	if prayer_role == Prayer.Role.PRAYING:
		# M10a: praying. The move keys are the answers (they stay in the frame; step_frame does not move); nothing else starts:
		# a skill key is refused with its HUD mark, a click, a throw or Space says why in the log (PROVISIONAL README "M10a F").
		f.dash = false
		_channel_pending = false
		skill_aim_target = null
		skill_aim_refused = false
		if skills_on and slot >= 0:
			_refuse_skill(slot, Skills.slot_skill(self, slot), Skills.WHY_PRAYING)
		elif use_pressed or skill or dash or drink:
			prayer_refused.emit("use" if use_pressed or drink else ("throw" if skill else "dash"))
		_aim_input = false
		f.look = -1
		return f
	if skills_on:
		skill_aim_target = Skills.aim_target(self, party(), Vector2(NetProtocol.wire_point(skill_mouse(Skills.Slot.IDENTITY, mouse))))  # M9 review: none while a panel is open or carrying
		skill_aim_refused = Skills.aim_refused(self, skill_aim_target, party())
	if _channel_pending:
		_channel_pending = false
		if purify_on and vitals.alive() and not carrying_altar and data != null \
				and Purify.channel_refusal(data, class_id(), sim_position).is_empty():
			var why_not: String = channel_wait(f.dir)
			if why_not.is_empty():
				f.channel = true
			else:
				purify_refused.emit("channel", why_not)  # playtest2 dungeon2-1: say so (the press is spent, as before)
	if carrying_altar:
		# M5b: the click is the altar's (Main puts it down); nothing is used or thrown meanwhile. M5c: in a session the
		# click is the ALTAR_PLACE request (the host puts it down where it allows).
		f.altar_place = use_pressed and vitals.alive()
		f.cell = aim_cell
		if f.altar_place:
			f.op = NetProtocol.Op.ALTAR_PLACE
		if skills_on and slot >= 0:
			_refuse_skill(slot, Skills.slot_skill(self, slot), Skills.refusal(self, slot))  # M9a: carrying the altar
		if drink and vitals.alive():
			potion_refused.emit("drink", AltarMove.WHY_CARRYING)
	elif skills_on and slot >= 0:
		_skill_frame(f, slot, f.cursor)  # M9a: the skill kit (the herbalist's key 1 = M6's throw through it; M9c: whole px)
	elif free and potions_on and skill:
		var why_throw: String = Potions.throw_refusal(class_id(), selected)
		if why_throw.is_empty():
			f.op = NetProtocol.Op.THROW  # M6b: its own request (the point it is thrown at rides on the wire)
			f.slot = inventory.selected
			f.cell = aim_cell
			f.anim = RigData.Anim.THROW
			f.item = selected.id
			# M6-fix: in whole px, as the wire carries it (NetProtocol THROW), so offline and the host throw at the same
			# point; the arena clamps it to Config.THROW_RANGE_PX again when it leaves the hand (Arena.throw_potion).
			f.throw_to = Potions.throw_point(data, Combat.body_point(sim_position), mouse)
		else:
			potion_refused.emit("throw", why_throw)
	elif may_drink and drink:
		var why_heal: String = heal_refusal()
		if why_heal.is_empty():
			f.op = NetProtocol.Op.USE
			f.slot = Potions.heal_slot(inventory, vitals.hp)
			f.cell = aim_cell
			f.anim = Config.DRINK_ANIM
			f.item = inventory.stack_at(f.slot).id
			f.cuts = mid_action()
		else:
			potion_refused.emit("drink", why_heal)
	elif may_drink and potions_on and use_pressed and selected != null and Potions.is_drink(selected.id):  # M11a: the meat too
		var why_drink: String = Potions.drink_refusal(selected.id, selected.grade, vitals, meal)
		if why_drink.is_empty():
			f.op = NetProtocol.Op.USE
			f.slot = inventory.selected
			f.cell = aim_cell
			f.anim = Config.DRINK_ANIM
			f.item = selected.id
			f.cuts = mid_action()
		else:
			potion_refused.emit("drink", why_drink)
	elif free and capture_on and use_pressed and selected != null and Capture.is_snare(selected.id):
		# M11b: the snare, a click (not repeated), at the creature under the mouse.
		var quarry: CreatureSim = Capture.target_along(herd_here(), sim_position, mouse) if Pad.on and test_aim == null \
				else Capture.target_at(herd_here(), mouse)
		var why_snare: String = Capture.refusal(self, quarry)
		if why_snare.is_empty():
			f.op = NetProtocol.Op.CAPTURE  # M11c: its own request (the creature rides on the wire); offline the same frame
			f.slot = inventory.selected
			f.cell = aim_cell
			f.anim = Config.CAPTURE_ANIM
			f.item = selected.id
			f.capture_id = quarry.id
		else:
			capture_refused.emit(why_snare, quarry)
	elif free and purify_on and use_pressed and selected != null and Purify.is_holy_water(selected.id):
		# M5b: holy water is poured on the target tile (a click, not repeated); it works on its effect frame (Main).
		var why_pour: String = Purify.holy_water_refusal(data, sim_position, aim_cell) if data != null else Purify.WHY_NOTHING
		if why_pour.is_empty():
			f.op = NetProtocol.Op.USE
			f.slot = inventory.selected
			f.cell = aim_cell
			f.anim = Config.HOLY_WATER_ANIM
			f.item = selected.id
		else:
			purify_refused.emit("holy water", why_pour)
	elif free and purify_on and use_pressed and selected != null and Dust.is_dust(selected.id):
		# R89: a dust is thrown like holy water; it works on the same frame.
		var why_dust: String = Dust.refusal(data, sim_position, selected.id, aim_cell) if data != null else Dust.WHY_GONE
		if why_dust.is_empty():
			f.op = NetProtocol.Op.USE
			f.slot = inventory.selected
			f.cell = aim_cell
			f.anim = Config.HOLY_WATER_ANIM
			f.item = selected.id
		else:
			purify_refused.emit("dust", why_dust)
	elif free and use_pressed and throw_cell != TorchThrow.NOWHERE:
		var why_far: String = TorchThrow.refusal(data, sim_position, throw_cell)
		if why_far.is_empty():
			f.op = NetProtocol.Op.THROW
			f.slot = inventory.selected
			f.cell = throw_cell
			f.anim = RigData.Anim.THROW
			f.item = selected.id
		else:
			use_refused.emit(why_far)
	elif free and gear_on and use_pressed and selected != null and Gear.is_armor(selected.id):
		equip_requested.emit(inventory.selected)  # M7a: Main puts it on (no frame, nothing to predict)
	elif free and gear_on and (use_pressed or use_held) and Gear.unusable(selected):
		if use_pressed:
			gear_refused.emit("use", Gear.WHY_BROKEN)  # M7a, Config.GEAR_BROKEN_UNUSABLE
	elif free and (use_pressed or (use_held and not _hold_taken and Config.ACTION_REPEAT_WHILE_HELD)) \
			and not ((mashes or not use_pressed) and walks_still \
			and (held_blow.waits(fight, self, selected, f.aim, aim_cell, input) or RightTool.idle(data, sim_position, selected, aim_cell))):
		var why_use: Array[String] = []
		var anim: int = WorldItems.use_action(sim_position, inventory, inventory.selected, aim_cell, why_use)
		if anim >= 0:
			f.op = NetProtocol.Op.USE
			f.slot = inventory.selected
			f.cell = aim_cell
			f.anim = anim
			f.item = inventory.selected_stack().id
		elif use_pressed and (WorldItems.placeable_in(inventory, inventory.selected) != WorldData.PLACEABLE_NONE \
				or (farming_on and Farming.seed_kind_in(inventory, inventory.selected) != Farming.KIND_NONE) \
				or not Building.piece_in(inventory, inventory.selected).is_empty()) \
				and WorldItems.in_reach(sim_position, aim_cell):
			# M7b: a build piece goes down the same way (a click; offline Main builds it: place_requested).
			# M5a: seeds go down the same way (a click, offline Main plants them: place_requested).
			# M3a: a placeable (the torch) goes down on a click, not repeated while held. A USE without an
			# action: the host (or offline Main) places it; nothing is predicted.
			f.op = NetProtocol.Op.USE
			f.slot = inventory.selected
			f.cell = aim_cell
			f.item = inventory.selected_stack().id
		elif use_pressed:
			use_refused.emit(why_use[0])
	if f.channel:
		# M5c: the channel is a request of its own in a session (CHANNEL; the host decides it again); a frame that
		# already carries another request (a click this tick) starts no channel.
		if f.op == NetProtocol.Op.NONE and f.anim < 0:
			f.op = NetProtocol.Op.CHANNEL
		else:
			f.channel = false
	if f.anim >= 0:
		_press_down = 0
	_aim_input = aiming or use_held
	f.look = Aim.facing(to_mouse, facing) if (_aim_input or f.anim >= 0) else -1
	if f.dash and input == Vector2i.ZERO and vitals.alive() and _dash_ready():  # standing; and only when it goes, or he would step aside
		var here: Arena = arena_provider.call() if arena_provider.is_valid() else null
		var way: Vector2i = WayOut.of(here, sim_position, looks())
		if MapCam.now.turns != 0 or way != looks():
			f.dir = way  # the way he is shown, not the rules' four
	return f


## The way he looks, one of eight on the map: the rules' facing, but in a turned picture the way he is shown.
func looks() -> Vector2i:
	return PlayerSim.facing_vector(facing) if MapCam.now.turns == 0 else Aim.SECTOR_OFFSETS[shown.sector]


## The arrow on his string goes with the mouse up to the tick it leaves; a controller's while the stick is pushed, and nothing goes with either in a window.
func _draw_on(frame: NetProtocol.InputFrame, begun: bool) -> void:
	if begun:
		drawing.from = action_aim
	var left: int = _lands_at(action_item) - action_tick
	if begun or left < 0 or ui_locked or Pad.on and not Pad.aiming():
		return
	action_aim = drawing.at(action_aim, frame.aim, left)
	facing = Aim.facing(Combat.aim_vector(action_aim), facing)


## A session's guest, with the frame of the tick to come made: it tells the host where the arrow on his string goes, if it has nothing else to say (DrawAim).
func tell_draw(frame: NetProtocol.InputFrame) -> void:
	if drawing.follow == DrawAim.Follow.OFF or frame.op != NetProtocol.Op.NONE or frame.aim < 0 or frame.aim == action_aim or ui_locked \
			or not DrawAim.turns(action_item, action_anim, action_tick + 1) or Pad.on and not Pad.aiming():
		return
	var to: Vector2 = Combat.aim_vector(frame.aim)
	if _lands_at(action_item) - action_tick - 1 < DrawAim.HELD_TICKS + DrawAim.LAST_WORD or Aim.facing(to, facing) != facing or shown.turned_by(to):
		frame.op = NetProtocol.Op.AIM
		frame.item = action_item


## After a tick of `frame`: his blow's way, his dash's, the mouse's while he aims (on his own machine: a host hears of it with a blow), else the way he
## walks.
func look_on(frame: NetProtocol.InputFrame) -> void:
	if vitals.dashing():
		shown.aims(Vector2(vitals.dash_dir), _drawn_facing(vitals, facing))
	elif action_anim == RigData.Anim.WATERING:  # a tile is found from his feet, a blow's way from his chest: the can points at what gets wet
		shown.aims(Vector2(action_cell - Aim.feet_cell(sim_position)), facing)
	elif action_anim >= 0:
		shown.aims(Combat.aim_vector(action_aim), facing)
	elif _aim_input:
		shown.aims(Combat.aim_vector(frame.aim), facing)
	elif walking:
		shown.goes(Vector2(frame.dir))
	_show_way()


var _told_at: float = 0.0


## Another's player as his states show him, before they do (show_state): his blow's way is told with it, and where he walks is seen
## (along a wall that is the way he slides, not the key he holds).
func look_told(at: Interpolation.Snap) -> void:
	if at.vitals != null and at.vitals.dashing():
		shown.aims(Vector2(at.vitals.dash_dir), _drawn_facing(at.vitals, at.facing))
	elif at.action >= 0:
		shown.told(at.facing, at.turn)
	elif at.walking and at.pos.distance_squared_to(sim_position) > 0.0001:
		shown.goes(at.pos - sim_position, clampf(at.tick - _told_at, 0.0, 6.0))
	_told_at = at.tick


## The rules' way, `rules`, that a body is drawn by: in a dash the dash's own. They turn him to the mouse while he aims, and he is not to go with his back first (● the
## dash is a charge). Nothing of the rules reads it.
static func _drawn_facing(v: Vitals, rules: int) -> int:
	return Movement.facing_for(v.dash_dir, rules) if v.dashing() else rules


## Turns the drawn body: the rules' way, or with the ground turned the picture that shows him so.
func _show_way() -> void:
	var by: int = _drawn_facing(vitals, facing)
	shown.keep(by)
	var seen: int = by if MapCam.now.turns == 0 else shown.picture(by)
	character.side = -1 if MapCam.now.turns == 0 else MapCam.now.side(shown.sector)
	if character.direction != seen:  # perf [16] (_sync_view)
		character.direction = seen as RigData.Dir


## Runs one input frame with PlayerSim.step (the frame's `anim` = the use it starts, -1 for none)
## and shows the result. Emits action_finished, then action_started. Returns the step's event bits
## (PlayerSim.STARTED, DIED, RESPAWN ...; M4b: the host handles a death and a respawn with them).
func step_frame(frame: NetProtocol.InputFrame, delta: float) -> int:
	own_clock += 1
	last_input = frame.dir
	interact_held = frame.interact
	strolls = frame.strolls
	var before: int = action_anim
	var poison_amount: int = vitals.poison_damage
	var was_channel: bool = channel_tick > 0
	var hp_before: int = vitals.hp
	var st: PlayerSim = to_sim()
	var events: int = 0
	if prayer_role == Prayer.Role.PRAYING:
		# M10a: praying, the move keys are answers (last_input keeps them for Prayer.step): no move, no dash, no action, no channel;
		# the player faces the altar.
		events = st.step(data, Vector2i.ZERO, prayer_face, -1, frame.cell, delta, false, frame.interact, frame.aim, false)
	else:
		# M10a: a meditating player standing still faces the altar (a move breaks the meditation, Prayer).
		var look: int = prayer_face if prayer_role == Prayer.Role.MEDITATING and frame.dir == Vector2i.ZERO and frame.look < 0 \
			else frame.look
		if frame.cuts:
			owe()
		events = st.step(data, frame.dir, look, frame.anim, frame.cell, delta, frame.dash and not Thief.bound(self), frame.interact, frame.aim,
			frame.channel, dash_cost(), frame.cuts, frame.strolls)
	if frame.op == NetProtocol.Op.AIM and events & PlayerSim.STARTED == 0:
		st.turn_arrow(action_item, frame.aim)
	load_sim(st)
	if events & PlayerSim.STARTED:
		plays(frame)
		if skills_on and action_skill_slot == Skills.Slot.SIGNATURE:
			skills.hold(class_id(), _lands_at(action_item))
	elif action_anim < 0:
		plays_nothing()
		skills.end_hold(false)
	if drawing.follow != DrawAim.Follow.OFF and action_anim >= 0 and DrawAim.draws(action_item):
		_draw_on(frame, events & PlayerSim.STARTED != 0)
	if not skills_clock_external:
		pay_owed()
	Thief.step(self)
	if events & PlayerSim.DASHED:
		Thief.dashed(self)
	if skills_on:
		# M9a: the game clock (cooldowns, the refusal mark) and the class meter; a poison tick is damage taken (the paladin's
		# conviction), a death loses the meter. M9c: a session host's members count their clock on host time instead.
		if not skills_clock_external:
			skills.tick(class_id(), on_foot(), vitals.alive())
		if events & PlayerSim.POISON_TICK:
			skills.on_hurt(class_id(), maxi(hp_before - vitals.hp, 0))
		if events & PlayerSim.DIED:
			skills.on_death()
	aim_active = (_aim_input or action_anim >= 0) and vitals.alive()
	look_on(frame)
	_sync_view()
	if events & PlayerSim.ENDED:
		action_finished.emit(before)
	if events & PlayerSim.STARTED:
		action_started.emit(action_item, action_anim, action_cell)
		if not action_skill.is_empty():
			skill_started.emit(action_skill_slot, action_skill)
	if action_anim >= 0 and action_tick == _lands_at(action_item):
		skills.end_hold(true)
		action_impact.emit(action_item, action_anim, action_cell)
	if events & PlayerSim.CHANNEL_STARTED:
		channel_started.emit(channel_cell)
	if events & PlayerSim.CHANNEL_DONE:
		channel_done.emit(channel_cell)
	elif was_channel and channel_tick == 0:
		var why: String = "down"
		if events & PlayerSim.CHANNEL_BROKEN:
			why = "dash" if events & PlayerSim.DASHED else ("use" if RigData.is_action(frame.anim) else "moved")
		channel_broken.emit(why)
	if events & PlayerSim.POISON_TICK:
		hurt.emit(poison_amount, events & PlayerSim.DOWNED != 0)
	if events & PlayerSim.DIED:
		died.emit()
	if events & PlayerSim.RESPAWN:
		respawn_due.emit()
	return events


## The tick of an action played with `item` on which it lands: a weapon's hit frame (Combat.impact_tick),
## M6a: a potion's effect / release frame (Potions.impact_tick). M5b: holy water's effect frame (Purify.impact_tick).
static func impact_tick_of(item: StringName, anim: int) -> int:
	if Skills.is_skill(item):
		return Skills.impact_tick(item)  # M9a: a skill's action lands on its own frame (Config.SKILLS "impact")
	if Potions.is_drink(item):
		return Potions.impact_tick(anim)
	if Capture.is_snare(item):
		return Capture.impact_tick()  # M11b
	if item == TorchThrow.TORCH:
		return Potions.impact_tick(RigData.Anim.THROW)
	if Purify.is_holy_water(item) or Dust.is_dust(item):
		return Purify.impact_tick()
	var farm_tick: int = Farming.impact_tick(item)  # M5a: the hoe tills, the watering can waters on their own frame
	if farm_tick >= 0:
		return farm_tick
	if Gear.base(item) == Forest.AXE:
		return Forest.impact_tick()  # M7b: the axe's chop
	return Combat.impact_tick(item)


## M6a: potion `id` at `grade` works on this player (drunk or splashed, Potions.apply). Returns the PlayerSim
## event bits (HEALED, BUFFED, POISONED; 0 = nothing happened).
func apply_potion(id: StringName, grade: int) -> int:
	var st: PlayerSim = to_sim()
	var events: int = Potions.apply(st, id, grade)
	if events != 0:
		load_sim(st)
		_sync_view()
	return events


## What it does in the action that `frame` has just begun: with which thing (its stack: a potion's grade), where a throw lands, which skill (&"" for a use or
## a drink) of which slot, for whom. A session's client says so of its own player too, whose action the prediction steps (SessionClient.tick).
func plays(frame: NetProtocol.InputFrame) -> void:
	action_item = frame.item
	_plays = ThiefArt.play_of(self, frame)
	action_slot = frame.slot
	var played: ItemStack = inventory.stack_at(frame.slot)
	action_grade = played.grade if played != null and played.id == frame.item else ItemDB.normalize_grade(frame.item)
	action_target = frame.throw_to
	action_skill = frame.skill
	action_skill_slot = frame.skill_slot if not frame.skill.is_empty() else -1
	action_skill_target = frame.skill_target if not frame.skill.is_empty() else 0
	action_capture = frame.capture_id  # M11b


func plays_nothing() -> void:
	action_skill = &""
	action_skill_slot = -1
	action_skill_target = 0
	action_capture = 0


## How many frames of its action a tick plays: two in a thief's swing, a skill's its row's.
func pace() -> int:
	if action_anim < 0:
		return 1
	if not action_skill.is_empty():
		return maxi(Skills.num_i(action_skill, "pace"), 1)
	return Config.THIEF_PACE if Thief.blades(self, action_item) else 1


## Whether he walks, for his meter (SkillState.tick): a dash is no walking, so an archer out of a blow's way keeps his focus.
func on_foot() -> bool:
	return walking and not vitals.dashing()


## Its action will still play on the next frame, so none can start then.
func mid_action() -> bool:
	return action_anim >= 0 and action_tick + pace() < action_ticks(action_anim)


## The simulation state (a copy).
func to_sim() -> PlayerSim:
	var st: PlayerSim = PlayerSim.new()
	st.pos = sim_position
	st.facing = facing
	st.walking = walking
	st.action = action_anim
	st.action_tick = action_tick
	st.pace = pace()
	st.action_cell = action_cell
	st.action_aim = action_aim
	st.vit = vitals.copy()
	st.channel_tick = channel_tick
	st.channel_cell = channel_cell
	return st


## Takes a simulation state (no drawing: step_frame() and show_state() do that).
func load_sim(st: PlayerSim) -> void:
	sim_position = st.pos
	facing = st.facing
	walking = st.walking
	action_anim = st.action
	action_tick = st.action_tick
	action_cell = st.action_cell
	action_aim = st.action_aim
	if st.vit.life == Vitals.Life.DOWN and vitals.life != Vitals.Life.DOWN:
		down_gear = Gear.in_use(inventory, class_id())
	vitals = st.vit
	channel_tick = st.channel_tick
	channel_cell = st.channel_cell


## M4a: a hit of `amount` (PlayerSim.hurt: nothing while down, dead or invulnerable). Returns the
## PlayerSim event bits (HURT, DOWNED; SHED: a thief's husk took it; 0 = it did not land). M7a: `armored` (a heretic's knife) with `gear_on`: the worn
## armour takes its defence off (Gear.after_armor) and wears when the hit lands (Gear.wear_armor). M11b: the world's collection adds its
## defence, with or without armour on. 2-3 (● R79): `pool` = a corruption pool's pulse: who wears the silver armour takes it without flinching
## (Gear.steady before this hit's wear, PlayerSim.hurt's `steady`). R89: `how` it comes, for the armour's element (Element.guard). A hat holds against
## some of them the same way (Gear.firm_against), and the third dungeon's coat and hat against burning ground (Gear.stands_fire).
## `from`: struck_from.
func take_hit(amount: int, armored: bool = false, pool: bool = false, how: Element.Hit = Element.Hit.NONE, from: Vector2 = Vector2.INF) -> int:
	if armored and skills_on and Thief.sheds(self, pool):  # armoured: a foe's, all of them
		Feel.shed(self)
		return PlayerSim.SHED
	var st: PlayerSim = to_sim()
	var was_channel: bool = channel_tick > 0
	var steady: bool = gear_on and (pool and Gear.steady(inventory) or Gear.firm_against(inventory, how, hands_busy())
			or how == Element.Hit.FIRE and Gear.stands_fire(inventory, busy())) \
			or was_channel and Collection.boon(self)
	var saved: int = 0
	var guard: StringName = &""
	if armored and gear_on:
		var bonus: int = Collection.defence_bonus(data)
		var without: int = Gear.after_armor(amount, inventory, bonus)
		amount = Gear.after_armor(amount, inventory, bonus + Element.guard(inventory, how))
		guard = Element.guarding(inventory, how) if amount < without else &""
	if skills_on:
		var whole: int = amount
		amount = Skills.after_ward(amount, skills)  # M9b: the oath's ward, after the armour
		saved = whole - amount
	var hp_before: int = vitals.hp
	# playtest2 dungeon2-q5: a skill's action before its impact (a blow stops the action: nothing is spent, and nothing said so).
	var cut_skill: StringName = action_skill if action_anim >= 0 and action_tick < impact_tick_of(action_item, action_anim) else &""
	var cut_slot: int = action_skill_slot
	var events: int = st.hurt(amount, steady, pool)
	if events == 0:
		if talents != null and armored and not pool and not Arena.pulsing and vitals.alive() and vitals.dashing():
			talents.slip()
		return 0
	blows_taken += 1
	_dealt = amount
	if events & PlayerSim.DOWNED:
		felled_by = &""
		worst = &""
	ward_saved += saved
	if armored and gear_on:
		Gear.wear_armor(inventory)
	load_sim(st)
	if skills_on:
		skills.on_hurt(class_id(), hp_before - vitals.hp)  # M9a: the paladin's conviction grows with the damage taken
		if class_id() == Thief.ID and vitals.hp < hp_before and not Arena.pulsing and Thief.broken(skills) >= Config.THIEF_RUN_TOLD:
			Feel.run_broken(self)
	struck_from = from
	guarded = guard
	_sync_view()
	struck_from = Vector2.INF
	guarded = &""
	if was_channel and channel_tick == 0:
		channel_broken.emit("down" if events & PlayerSim.DOWNED else "hit")  # M5b
	if skills_on and not cut_skill.is_empty() and action_anim < 0 and events & PlayerSim.DOWNED == 0:
		_refuse_skill(cut_slot, cut_skill, Skills.WHY_CUT)  # playtest2 dungeon2-q5: the skill line says it was cut
	hurt.emit(amount, events & PlayerSim.DOWNED != 0)
	return events


## Whether it does one of the things with the hands a hat keeps going (Config.HATS_HANDS): it drinks or eats, pours holy water, purifies, gets a
## fallen one up. By the item: a skill plays the same action.
func hands_busy() -> bool:
	return channel_tick > 0 or reviving or action_anim >= 0 \
		and (action_anim == Config.DRINK_ANIM and Potions.is_drink(action_item) or Purify.is_holy_water(action_item))


## Whether it does anything a hit can break off (it stands still for all of it: Config.ACTION_LOCKS_MOVEMENT).
func busy() -> bool:
	return action_anim >= 0 or channel_tick > 0 or reviving


## A blow passed them by (Arena.near_miss): in a dash, once a dash, some stamina comes back and it shows. Returns whether it counted.
func near_miss() -> bool:
	if _near_missed or not vitals.alive() or not vitals.dashing() or Config.NEAR_MISS_STAMINA <= 0:
		return false
	_near_missed = true
	vitals.stamina = mini(vitals.stamina + Config.NEAR_MISS_STAMINA, Config.STAMINA_MAX)
	show_near_miss()
	return true


## His swing knocked a bolt out of the air at `at` (Swat): what it looks and sounds like.
func show_swat(at: Vector2) -> void:
	if is_visible_in_tree():
		Sfx.play(&"swat", at)
	Feel.swatted(self, at)


## What it looks and sounds like (a session's client: at the host's word).
func show_near_miss() -> void:
	if is_visible_in_tree():  # the host of a guest on another map hears nothing from there
		Sfx.play(&"near_miss", sim_position)
	Feel.near_miss(self)


## M4a: a revive (combat/arena.gd) gets a downed player up with Config.REVIVE_HP.
func revive_now() -> void:
	var st: PlayerSim = to_sim()
	st.revive()
	load_sim(st)
	_sync_view()
	revived.emit()


## M4a: back to full (a respawn): vitals reset, no action, the picture shown again.
func respawn_vitals() -> void:
	vitals.reset()
	action_anim = -1
	action_tick = 0
	walking = false
	_sync_view()


## M4b: the respawn (PlayerSim.respawn, the rule the host and a client's prediction share): on `p_data`
## (the surface) at feet `feet`, facing Config.SPAWN_FACING, full; drawn there at once.
func respawn_at(p_data: WorldData, feet: Vector2) -> void:
	data = p_data
	var st: PlayerSim = to_sim()
	st.respawn(feet)
	load_sim(st)
	tick_from = feet
	_sync_view()


## Aiming after a frame stepped elsewhere (a client's prediction): the last make_frame()'s input
## or an action playing.
func refresh_aim() -> void:
	aim_active = _aim_input or action_anim >= 0


## What the player holds: the received state's item for a player shown from states, else its
## selected hotbar stack (&"" for an empty hand).
func held_id() -> StringName:
	if held_from_state:
		return state_held
	var stack: ItemStack = inventory.selected_stack()
	return stack.id if stack != null else &""


## What the others see in his hand (NetMember.state): the bottle while he drinks, the drink key's too, with another thing in his slot.
func seen_id() -> StringName:
	return action_item if _drinks() else held_id()


## What a tall figure (TallActs.held) has in its hand: in an act what he began it with, whatever slot he has gone to since; and in a skill the weapon of his class,
## which most of them ask for nowhere (Skills.refusal). What he throws is in it till it flies.
func wielded_id() -> StringName:
	if action_anim == RigData.Anim.THROW and action_tick >= landing_tick() and (action_skill.is_empty() or action_skill == Skills.POTION_THROW) \
			and Gear.base(heard_item()) != Combat.class_weapon(class_id()):
		return &""
	if _casts_unsaid():
		return own_weapon_id()
	if action_anim < 0 or held_from_state or action_item.is_empty():
		return seen_id()
	if action_skill.is_empty() or action_skill == Skills.POTION_THROW:
		return action_item
	var i: int = action_slot if action_skill_slot == Skills.Slot.WEAPON else Skills.best_slot(inventory, class_id())
	var s: ItemStack = inventory.stack_at(i)
	return s.id if s != null and Gear.base(s.id) == Combat.class_weapon(class_id()) else Combat.class_weapon(class_id())


## The weapon of his class that he has, whatever is in his hand: the best one that is whole; a friend's as it was last in his.
func own_weapon_id() -> StringName:
	if held_from_state:
		return _his_weapon if not _his_weapon.is_empty() else Combat.class_weapon(class_id())
	var s: ItemStack = inventory.stack_at(Skills.best_slot(inventory, class_id()))
	return s.id if s != null else Combat.class_weapon(class_id())


## Whether a friend's action is one a skill of his class has, or his weapon: which it is the host does not say, and that weapon is in his hand in both. (A throw:
## what is in his hand says it.)
func _casts_unsaid() -> bool:
	if not held_from_state or action_anim < 0 or action_anim == RigData.Anim.THROW or sips():
		return false
	var item: StringName = heard_item()
	if action_anim == Config.HOLY_WATER_ANIM and (Purify.is_holy_water(item) or Dust.is_dust(item)):
		return false
	var his: Array[StringName] = Skills.choices(class_id())
	for slot: int in SkillState.SLOT_COUNT:
		his.append(Skills.kit_skill(class_id(), slot))
	return his.any(func(id: StringName) -> bool: return not id.is_empty() and Skills.anim(id) == action_anim)


func _drinks() -> bool:
	return action_anim == Config.DRINK_ANIM and Potions.is_drink(action_item)


## Starts body action `anim` toward the current aim (facing and target fixed until it ends).
func start_action(anim: int, item: StringName = &"") -> void:
	if not RigData.is_action(anim):
		return
	action_anim = anim
	action_tick = 0
	action_item = item
	action_cell = aim_cell
	facing = Aim.facing(aim_point - sim_position, facing)
	walking = false
	_sync_view()
	action_started.emit(item, anim, action_cell)


## Shows body action `anim` frozen at `frame` (-1 = its middle frame) and stops reading input
## (--test-action screenshots). With a test aim the aim and facing follow it first.
func freeze_action(anim: int, frame: int) -> void:
	if not RigData.is_action(anim):
		return
	local_input = false
	if test_aim != null:
		var offset: Vector2 = test_aim
		aim_point = sim_position + offset
		aim_sector = Aim.mouse_sector(sim_position, aim_point, aim_sector)
		aim_cell = Aim.target_cell(sim_position, aim_sector)
		aim_active = true
		facing = Aim.facing(offset, facing)
	var f: int = frame if frame >= 0 else RigData.frame_count(anim) / 2
	action_anim = anim
	action_tick = clampi(f, 0, RigData.frame_count(anim) - 1) * Config.ACTION_FRAME_TICKS
	action_cell = aim_cell
	walking = false
	_sync_view()


## The frame of the playing action (0 when none).
func action_frame() -> int:
	return action_tick / Config.ACTION_FRAME_TICKS if action_anim >= 0 else 0


## How many simulation ticks body action `anim` lasts.
static func action_ticks(anim: int) -> int:
	return PlayerSim.action_ticks(anim)


## The HUD took the use button's press (a click on its armour slot): this player uses nothing with it (Input polling, which a handled
## event does not stop: _physics_process, SessionBots.local_action).
func take_use() -> void:
	_press_taken = true


## The window that closed took the presses of this moment (a quick click on 계속하기 swung the sword, Space there dashed): what Input still calls
## just pressed in the next tick is nobody's. A button held since before is no press: it goes on.
func take_presses() -> void:
	_keys_taken = Engine.get_physics_frames()


## A window took the presses this tick would see (take_presses): they do nothing here, and nothing is said about them.
func presses_gone() -> bool:
	return _keys_taken >= 0 and Engine.get_physics_frames() <= _keys_taken + 1


## The panel that held this player closed: its keys and the button still down on it (a click on a slot, Tab before letting go) start nothing here.
func let_go() -> void:
	ui_locked = false
	for action: StringName in [&"use_item", &"dash", &"skill_1", &"skill_2", &"skill_3", &"skill_signature", &"drink_heal"]:
		if Input.is_action_pressed(action) or Input.is_action_just_pressed(action):
			take_presses()
	take_hold()


## The use button, down by now, does nothing till it is up or pressed anew (make_frame).
func take_hold() -> void:
	_hold_taken = true


## 2-1b: forgets the held presses (Config.INPUT_BUFFER_TICKS): a panel, the altar carried, praying, down or staggered, another map.
func clear_input_buffer() -> void:
	_buffer_use = 0
	_press_down = 0
	_buffer_dash = 0
	_buffer_skill = 0
	_buffer_skill_key = -1
	_skill_walks = false
	_buffer_drink = 0
	_lift_kept = 0


## Whether nothing but the action playing (or a blow he reels from) keeps the skill key in the buffer from starting: then it waits till that is over,
## however long, for with the attack held down a key came out in one of four presses only (12 ticks of a sword's 48). So it does for the last ticks of
## its cooldown (ready_soon). What is refused for another reason says so in time.
func _skill_waits() -> bool:
	var slot: int = _buffer_skill_key if _buffer_skill_key != BUFFER_KEY_1 else int(Skills.Slot.IDENTITY)
	return skills_on and _buffer_skill > 0 and (_busy_left() > 0 and not swing_over() or skills.cooldown(slot) > 0) and action_skill_slot != slot and ready_soon(slot) \
		and Skills.refusal(self, slot) in ["", Skills.WHY_BUSY, Skills.WHY_COOLDOWN]


## Whether the skill in the buffer, which could go now, is for somebody he still walks to.
func _skill_walks_on(fight: Arena, mouse: Vector2) -> bool:
	if not skills_on or _buffer_skill <= 0 or _skill_walk <= 0:
		return false
	var slot: int = _buffer_skill_key if _buffer_skill_key != BUFFER_KEY_1 else int(Skills.Slot.IDENTITY)
	var id: StringName = Skills.slot_skill(self, slot)
	if not id in HeldBlow.SKILLS or not Skills.refusal(self, slot) in ["", Skills.WHY_BUSY]:
		return false
	return held_blow.skill_waits(fight, self, id, _blow_at(skill_mouse(slot, mouse), slot), _skill_walks)


## Whether the swing playing has landed, so that a skill or a drink may begin in the place of the rest of it (Config.SKILL_CUTS_SWING). Their own rest stays.
func swing_over() -> bool:
	return Config.SKILL_CUTS_SWING and mid_action() and action_skill.is_empty() and Combat.attack_for(action_item) != null and action_tick >= _lands_at(action_item)


## The ticks the next swing still waits for what a skill or a drink cut off the last one. They run while he does nothing else; a blow he reels from ends them, as it
## would have ended that swing. Each machine counts its own (never sent): a session's host by its clock, as the cooldowns (SessionHost._tick_skills).
var owed: int = 0


## A skill or a drink begins now in the place of the rest of the swing playing.
func owe() -> void:
	owed = _busy_left()


## Whether the next swing with `with` waits for more than `slack` ticks yet.
func owes_swing(with: ItemStack, slack: int = 0) -> bool:
	return owed > slack and with != null and Combat.attack_for(with.id) != null


## A tick of them.
func pay_owed() -> void:
	if vitals.staggered() or not vitals.alive():
		owed = 0
	elif action_anim < 0 and not vitals.dashing():
		owed = maxi(owed - 1, 0)


## The ticks till the action playing, or the blow he reels from, lets him begin another.
func _busy_left() -> int:
	if vitals.staggered():
		return vitals.hurt_ticks
	return ceili(float(action_ticks(action_anim) - action_tick) / pace()) - 1 if mid_action() else 0


## Whether skill slot `slot` can be paid for and its cooldown is over by the time he could begin it, or less than Config.INPUT_BUFFER_TICKS later.
func ready_soon(slot: int) -> bool:
	return skills.cooldown(slot) < _busy_left() + maxi(Config.INPUT_BUFFER_TICKS, 1) and (slot != Skills.Slot.SIGNATURE or Skills.can_spend_signature(self))


## The same of a click with something to drink in hand. A weapon's does not wait: who clicks for each blow would strike once more after his last.
func _drink_waits() -> bool:
	var held: ItemStack = inventory.selected_stack()
	return _drinks_by_hand() and (mid_action() and not swing_over() or vitals.staggered()) and Potions.drink_refusal(held.id, held.grade, vitals, meal).is_empty()


## The same of a click with a weapon in hand while he still does something with another thing: who took up his sword with the axe in the tree and clicked once
## struck nobody, as often as not ("바꾼 뒤의 첫 타"). After a skill, after the same weapon's blow and after one as long as a sword's it is kept as long as any press.
func _first_blow_waits() -> bool:
	var held: ItemStack = inventory.selected_stack()
	return held != null and mid_action() and action_skill.is_empty() and action_item != held.id and Combat.attack_for(held.id) != null \
			and action_ticks(action_anim) <= FIRST_BLOW_TICKS


## Whether what a click would use is drunk or eaten.
func _drinks_by_hand() -> bool:
	var held: ItemStack = inventory.selected_stack()
	return potions_on and held != null and Potions.is_drink(held.id)


## Why the drink key would drink nothing now ("": it would).
func heal_refusal() -> String:
	var at: int = Potions.heal_slot(inventory, vitals.hp)
	if at < 0:
		return Potions.WHY_NO_HEAL
	var s: ItemStack = inventory.stack_at(at)
	return Potions.drink_refusal(s.id, s.grade, vitals, meal)


## The same of the drink key, a dash too. Not while he drinks: pressed twice in need it would take two.
func _heal_waits() -> bool:
	return (mid_action() and not _drinks() and not swing_over() or vitals.staggered() or vitals.dashing()) and heal_refusal().is_empty()


## Whether the drink key was pressed and goes as soon as it can, for the HUD.
func waits_to_drink() -> bool:
	return _buffer_drink > 0 and _heal_waits()


## The skill slot whose key was pressed and goes as soon as it can (_skill_waits; -1: none), for the HUD.
func waiting_skill() -> int:
	if not _skill_waits() and not _skill_walks:
		return -1
	return _buffer_skill_key if _buffer_skill_key != BUFFER_KEY_1 else int(Skills.Slot.IDENTITY)


## Whether the dash he is in is one his armour makes lighter (Gear.dash_cost; as far as this machine knows what he wears).
func light_dash() -> bool:
	return gear_on and vitals.dashing() and dash_cost() < Config.DASH_STAMINA


## What a dash takes of this player now: by the armour worn (Gear.dash_cost), never sent (the host and a client's prediction each read their bag).
func dash_cost() -> int:
	return Gear.dash_cost(inventory.armor) if gear_on else Config.DASH_STAMINA


func _dash_ready() -> bool:
	return not vitals.dashing() and not Thief.bound(self) and vitals.dash_cooldown <= 1 and vitals.stamina >= dash_cost() and (not mid_action()
		or Config.DASH_CANCEL_FROM_TICK >= 0 and action_tick + 1 >= Config.DASH_CANCEL_FROM_TICK)


## The ticks till he has the stamina for a dash (0: he has it).
func _breath_in() -> int:
	var short: int = dash_cost() - vitals.stamina
	return vitals.stamina_wait + short * Config.STAMINA_REGEN_TICKS - vitals.regen_tick if short > 0 else 0


## Whether the dash pressed now (`dash`) or waiting in the buffer starts in this tick's frame (SkillAim asks before make_frame).
func dash_goes(dash: bool) -> bool:
	return (dash or _buffer_dash > 0) and not vitals.staggered() and _dash_ready()


## 2-1b: a held press with `left` ticks goes through now: it can start (`ready`), or this is its last tick.
static func _buffer_fires(left: int, ready: bool) -> bool:
	return left > 0 and (ready or left == 1)


func _process(delta: float) -> void:
	update_draw(Engine.get_physics_interpolation_fraction())
	if character.tall != null:  # its steps go by the way it is drawn
		character.tall.went(Cards3D.between(self), delta, Vector2(looks()), vitals.dashing(), strolls)


## R84: this (another) player's name over its head, shown when `near` (HeadName). Over the one at this machine: a word to him, in its own `ink`, whole.
func show_head_name(name_text: String, near: bool, ink: Color = UiText.INK) -> void:
	if head_name == null:
		if name_text.is_empty() or not near:
			return
		head_name = HeadName.new()
		head_name.rest_on(not effect_marks.shown.is_empty(), carrying_altar, prayer_mark.kind != PrayerMark.Kind.NONE)
		add_child(head_name)
	head_name.show_name(name_text, near, ink)


## What put him down last (struck_by, NamesKo.FELLED_BY; on a guest's machine as the host tells it, NetProtocol.Note.FELLED). &"": not known.
var felled_by: StringName = &""
## PROVISIONAL (docs/design/combat.md): what took the most in so many ticks before he fell is what put him down, not the last scratch.
const FELLED_TICKS: int = 3 * 60
## PROVISIONAL (docs/design/combat.md): who has not dashed in so many ticks before he fell is told that a dash goes through it (missed_the_dash).
const DASH_KNOWN_TICKS: int = 10 * 60
## And what no dash through it helps against: the ground, which one walks out of; and what goes off all around its maker or along a line from it, where a dash
## at it ends still inside (the saint's two, the demon's and a body that bursts have words of their own: NamesKo.DOWN_HOW).
const NO_DASH_HELPS: Array[StringName] = [&"", &"fire_hits", &"pool_hits", &"burst_hits", &"cross", &"slam", &"fan", &"crush"]
## What took more than half of all he lost in the fight with a boss that he fell in, in WORST_BLOWS blows or more, where that is another thing than put him down (&"":
## nothing did, or he fell elsewhere), and in how many blows. Hud.worst_line. A guest does not know it.
var worst: StringName = &""
var worst_blows: int = 0
## PROVISIONAL (docs/design/combat.md).
const WORST_BLOWS: int = 3
const FIGHT_GONE_TICKS: int = 30  # so long after the last tick of one he is not in it
var _fight: FightRecord = null
var _fought_at: int = 0
var _lost: Dictionary[StringName, Vector2i] = {}  # in _fight: what took how much (x) in how many blows (y)
var _blows: Array[Blow] = []  # of the last FELLED_TICKS, the oldest first
var _dealt: int = 0  # by the last take_hit that landed
var _clock: int = 0
var _up_at: int = 0  # the last tick he was on his feet
var _dashed_at: int = -DASH_KNOWN_TICKS


class Blow:
	extends RefCounted
	var what: StringName
	var amount: int
	var at: int

	func _init(p_what: StringName, p_amount: int, p_at: int) -> void:
		what = p_what
		amount = p_amount
		at = p_at


## Whoever struck him says with `what` (NamesKo.FELLED_BY), once take_hit is back with `ev`.
func struck_by(what: StringName, ev: int) -> void:
	if ev & PlayerSim.HURT == 0:
		return
	while not _blows.is_empty() and _clock - _blows[0].at > FELLED_TICKS:
		_blows.pop_front()
	_blows.append(Blow.new(what, _dealt, _clock))
	var fights_on: bool = _fight != null and _clock - _fought_at <= FIGHT_GONE_TICKS
	if fights_on:
		_lost[what] = _lost.get(what, Vector2i.ZERO) + Vector2i(_dealt, 1)
	if ev & PlayerSim.DOWNED == 0:
		return
	var of: Dictionary[StringName, int] = {}
	for b: Blow in _blows:
		of[b.what] = of.get(b.what, 0) + b.amount
	felled_by = what
	for k: StringName in of:
		if of[k] > of[felled_by]:
			felled_by = k
	_blows.clear()
	if fights_on:
		_find_worst()


## A tick of the fight `r` with a boss where he is (FightRecord.step). One that woke anew, as after everybody left it, is another.
func fights(r: FightRecord) -> void:
	if r != _fight:
		_fight = r
		_lost.clear()
	_fought_at = _clock


func _find_worst() -> void:
	var all: int = 0
	for k: StringName in _lost:
		all += _lost[k].x
	for k: StringName in _lost:
		if _lost[k].x * 2 > all and _lost[k].y >= WORST_BLOWS and k != felled_by:
			worst = k
			worst_blows = _lost[k].y


## Start of a simulation tick (every physics tick, before anything steps this player; code that
## drives a player outside the tree calls it itself). Whatever moves the player during the tick is
## drawn from here.
func begin_tick() -> void:
	tick_from = sim_position
	_clock += 1
	if vitals.alive():
		_up_at = _clock
	if vitals.dashing():
		_dashed_at = _clock


## Whether what put him down was a blow that he could have dashed through, and he had not dashed at all for a while.
func missed_the_dash() -> bool:
	return not felled_by in NO_DASH_HELPS and _up_at - _dashed_at >= DASH_KNOWN_TICKS


## One simulation tick with an 8-way input (-1/0/1 per axis) and nothing else (the M1 frame: no
## look, no use). The facing follows the input (Movement.facing_for).
func apply_input(input: Vector2i, delta: float) -> void:
	step_frame(NetProtocol.InputFrame.new(0, input), delta)


## Shows a state decided elsewhere. `tick` = it is this player's move in the current simulation tick
## (a client's own prediction step): drawn from the tick's start like apply_input. Otherwise (a host
## correction, another player's interpolated state) the drawing keeps its offset to sim_position, so
## a correction moves the whole step and an unchanged state changes nothing.
## `p_action` / `p_action_tick` (M2b): the body action shown (-1 = none) and its frames so far.
## `p_vitals` (M4b): the vitals shown (a copy is kept; null = at rest: full and up).
## `p_channel` (M5c): the purification channel's ticks shown (0 = none; it purifies around the feet tile).
func show_state(pos: Vector2, p_facing: int, p_walking: bool, tick: bool = false, p_action: int = -1,
		p_action_tick: int = 0, p_vitals: Vitals = null, p_channel: int = 0) -> void:
	if not tick:
		tick_from += pos - sim_position
	sim_position = pos
	facing = p_facing
	walking = p_walking
	if p_action != action_anim or (p_action_tick < action_tick or p_action_tick <= SHOWN_LATE_TICKS) and not state_held.is_empty():  # (a late state may step the tick back)
		_shown_item = state_held
	action_anim = p_action if RigData.is_action(p_action) else -1
	action_tick = p_action_tick if action_anim >= 0 else 0
	if action_anim < 0:
		plays_nothing()
	if not state_held.is_empty() and Gear.base(state_held) == Combat.class_weapon(class_id()):
		_his_weapon = state_held
	vitals = p_vitals.copy() if p_vitals != null else Vitals.new()
	channel_tick = maxi(p_channel, 0) if action_anim < 0 else 0
	if channel_tick > 0:
		channel_cell = Aim.feet_cell(pos)
	own_clock = Engine.get_physics_frames()
	_sync_view()


## M3a: moves the player onto another map's data at feet position `feet`, facing south, any action
## stopped (Main.travel). M4-fix: a dash under way stops too (its cooldown runs on), so a dash pressed just
## before F on the stairs does not carry on from the arrival point (host, offline and, through the host's
## state, the prediction alike).
func set_world(p_data: WorldData, feet: Vector2) -> void:
	data = p_data
	action_anim = -1
	action_tick = 0
	walking = false
	facing = RigData.Dir.SOUTH
	vitals.end_dash()
	channel_tick = 0  # M5b: another map ends a purification channel
	clear_input_buffer()  # 2-1b: a press held for the old map starts nothing on this one
	strokes = Strokes.new()
	aim.slot = -1
	teleport(feet)


## Puts the player at a feet position (spawn, tests). No drawing between the old and new place.
func teleport(feet: Vector2) -> void:
	sim_position = feet
	tick_from = feet
	_sync_view()


## Draws the node at `fraction` (0..1) of the way from tick_from to sim_position, on whole pixels.
## A tick that moved the player further than MAX_DRAWN_STEP_PX (the host applying several of a
## client's frames at once while it catches up) is drawn where it ended: the straight line between
## its ends could cut a corner the steps went around (through the altar, for instance).
func update_draw(fraction: float) -> void:
	if drawn_between():
		position = draw_position(tick_from, sim_position, fraction)
	else:
		position = sim_position.round()


## Whether the last tick's way is drawn, or just its end (update_draw): one that slips past a foe goes far, but on a line his feet could walk.
func drawn_between() -> bool:
	return smooth_draw and (tick_from.distance_to(sim_position) <= MAX_DRAWN_STEP_PX or Thief.slid(self))


## Whole-pixel point `fraction` (clamped to 0..1) of the way from `from` to `to`.
static func draw_position(from: Vector2, to: Vector2, fraction: float) -> Vector2:
	return from.lerp(to, clampf(fraction, 0.0, 1.0)).round()


## How much of the light of a torch in his hand there is by now (0..1): what is seen, his own or a friend's, no rule's.
var torch_glow: float = 0.0


func _step_torch_glow() -> void:
	if action_anim == RigData.Anim.THROW and heard_item() == TorchThrow.TORCH and action_tick >= impact_tick_of(TorchThrow.TORCH, action_anim):
		torch_glow = 0.0  # it is in the air, its light with it (TorchThrow.Flight): his hand has none till the throw is over
	elif not (held_from_state and action_anim == Config.DRINK_ANIM):  # a friend who drinks shows the bottle (seen_id): his torch burns on, as on his own screen
		torch_glow = move_toward(torch_glow, float(vitals.alive() and not carrying_altar and held_id() == TorchThrow.TORCH), 1.0 / Config.HELD_TORCH_LIGHT_TICKS)
	_light_body()


## Above ground his own is View3D.near_lamp, and a friend has none but his torch's.
func _light_body() -> void:
	var below: bool = data != null and data.map_id != Config.MAP_SURFACE
	TorchLight.set_body_light(body_light, controls and gear_on and Element.glows(inventory), torch_glow, below)  # R89: seen by himself, on the host too
	body_light.enabled = data != null and vitals.life != Vitals.Life.DEAD and (below or torch_glow > 0.0 and not controls)


func _sync_view() -> void:
	_near_missed = _near_missed and vitals.dashing()
	position = sim_position.round()
	strokes.see(self, own_clock)
	_sounds()
	character.stroke = strokes.shows
	# perf [16]: Character's direction and walking setters redraw the rig every time (about 5 us each); only a change, or a walk/idle
	# that is not the one shown, goes through (the same value redraws what is already drawn).
	_show_way()
	if character.walking != walking or character.action < 0 and character.anim != (RigData.Anim.WALK if walking else RigData.Anim.IDLE):
		character.walking = walking
	character.wields = TallActs.held(class_id(), wielded_id()) if not carrying_altar else TallSheet.NONE
	if character.tall != null:
		character.arms = character.wields if TallSheet.KINDS.has(character.wields) else TallActs.held(class_id(), own_weapon_id())
	character.visible = vitals.life != Vitals.Life.DEAD
	character.modulate = HIT_FLASH if vitals.flash_ticks > 0 else Color.WHITE
	_light_body()
	var kinds: Array[int] = EffectMarks.kinds_of(vitals)  # M6a
	if skills_on and skills.warded() and vitals.life != Vitals.Life.DEAD:
		kinds.append(EffectMarks.Kind.WARD)  # M9b: the paladin's oath wards this player
	if skills.zealous() and vitals.life != Vitals.Life.DEAD:
		kinds.append(EffectMarks.Kind.ZEAL)  # M10a: the prayer's zeal
	effect_marks.show_kinds(kinds)
	if vitals.life == Vitals.Life.DOWN:
		character.show_action(RigData.Anim.DEATH, mini(vitals.life_ticks / Config.DEATH_FRAME_TICKS,
			RigData.frame_count(RigData.Anim.DEATH) - 1))
	elif vitals.hurt_ticks > 0:
		character.show_action(RigData.Anim.HURT, mini((Config.HURT_TICKS - vitals.hurt_ticks) / Config.HURT_FRAME_TICKS,
			RigData.frame_count(RigData.Anim.HURT) - 1), null, Config.HURT_TICKS - vitals.hurt_ticks)
	elif action_anim >= 0:
		if action_tick < _hold_from:  # another one
			_let_go()
		var shows: int = _shown_tick()
		var f: int = shows / Config.ACTION_FRAME_TICKS
		character.hands_lit = not sips()
		if _plays.is_empty() or character.tall != null:
			character.drinks = character.tall != null and sips()
			character.eats = character.drinks and Potions.is_food(heard_item())
			character.show_action(action_anim, f, null, shows, _seen_to_land() if character.tall != null else -1)
		else:
			ThiefArt.show(character, _plays, f)
	elif channel_tick > 0:
		character.hands_lit = true
		character.drinks = false
		if character.tall != null:
			character.show_action(Config.PURIFY_ANIM, 0, null, TallActs.kept(channel_tick - 1, action_ticks(Config.PURIFY_ANIM), RITE_RAISED), RITE_RAISED)
		else:
			character.show_action(Config.PURIFY_ANIM, channel_frame(channel_tick))  # M5b: a placeholder pose, looped
	else:
		character.end_action()
	swing_arc.follow(self)
	if action_anim < 0:
		_let_go()
	if _hold_to < 0 or action_tick >= _hold_to:
		_hold = maxi(_hold - 1, 0)
	altar_mark.visible = carrying_altar  # M5b
	altar_mark.raise(not kinds.is_empty(), character.tall != null, character.tall.over() if character.tall != null else 0)  # 2-3: else it sits on the head
	if head_name != null:
		head_name.rest_on(not kinds.is_empty(), carrying_altar, prayer_mark.kind != PrayerMark.Kind.NONE)


## The state this player came in with (a saved HP, a teammate already hurt or down) is no blow: the next look compares with it.
func entered() -> void:
	_snd_hp = vitals.hp
	_snd_life = vitals.life
	_snd_hurt = vitals.hurt_ticks
	_snd_invuln = vitals.invuln_ticks
	_snd_firm = Gear.firm_hands(inventory.piece(Gear.PART_HAT))


## `held`: a blow landed and did not stagger him (Gear.firm_against), as his state tells here and on a guest's machine alike. Said when without his hat
## something would have been lost of it, once for each drink, swing or prayer: a prayer the full page keeps on anyway (Collection.boon) is not, nor an
## action that has done its work, nor F held with nobody to raise.
func _show_held(held: bool) -> void:
	if not (channel_tick > 0 or _f_from_before or action_anim >= 0) or action_anim >= 0 and (action_anim != _snd_anim or action_tick < _snd_tick):
		_held_told = false
	if held and _snd_firm and not _held_told and (channel_tick > 0 and not Collection.boon(self)
			or action_anim >= 0 and action_tick < impact_tick_of(action_item, action_anim) or _raising()):
		_held_told = true
		Feel.hat_held(self)


## Whether one of his party lies within his reach whom he could get up now. Not one whom somebody else is getting up already, unless he would do it at once. A
## guest is told how far that is and not by whom: what has been done while he himself was busy is another's.
func _fallen_beside() -> bool:
	return party().any(func(q: Player) -> bool:
		return q != self and q.vitals.life == Vitals.Life.DOWN and q.sim_position.distance_to(sim_position) <= Config.REVIVE_REACH_PX \
				and (q.vitals.revive_ticks <= 0 or _lifting or Arena.revive_needed(self) <= Config.PRAYER_TAP_MAX_TICKS))


## He holds F by a fallen one, in his own frames (_f_from_before, while he lives): `reviving` is the host's alone to know.
func _raising() -> bool:
	return _f_from_before and action_anim < 0 and get_parent() != null and get_parent().get_children().any(func(n: Node) -> bool:
		return n is Player and (n as Player).vitals.life == Vitals.Life.DOWN and (n as Player).sim_position.distance_to(sim_position) <= Config.REVIVE_REACH_PX)


## 2-1a (Sfx, view only): hurt (HP down), down or dead, a dash's start, an action's landing frame, a step every Config.STEP_PX
## walked (grass on the surface, stone below). Nothing on the first look.
func _sounds() -> void:
	var first: bool = _snd_hp < 0
	_land_age = mini(_land_age + 1, 1000000)
	if not first and is_visible_in_tree():  # 2-1a: a hidden map still syncs; nothing from it is heard or shown
		var downed: bool = vitals.life != _snd_life and vitals.life != Vitals.Life.ALIVE
		if downed:
			Sfx.play(&"death", sim_position)
		elif vitals.hp < _snd_hp:
			Sfx.play(&"hurt", sim_position)
		elif vitals.life != _snd_life:
			Sfx.play(&"revive", sim_position)  # 2-3: up again, revived or at the altar
		if channel_tick > 0 and not _snd_channel:
			Sfx.play(&"channel", sim_position)  # 2-3: the paladin's purification starts
		if vitals.life == _snd_life or downed:
			# Poison staggers nobody and shields from nothing; a blow a hat held against (Gear.firm_against) shields all the same.
			var poison: bool = vitals.hurt_ticks <= _snd_hurt and vitals.invuln_ticks <= _snd_invuln
			if vitals.hp < _snd_hp and not poison:
				character.shoved = Feel.sent(self)
			Feel.player_hp(self, _snd_hp, poison, downed)
			_show_held(not downed and vitals.hp < _snd_hp and vitals.hurt_ticks <= _snd_hurt and vitals.invuln_ticks > _snd_invuln)
		if (vitals.dashing() or Thief.sliding(self)) and not _snd_dash:
			Sfx.play(&"dash", sim_position, Feel.LIGHT_DASH if light_dash() else 0.0)
		if skills.sheds != _snd_sheds:
			Sfx.play(&"shield_break", sim_position)
		elif (skills.husk > 0) != (_snd_husk > 0):
			Sfx.play(&"mist" if skills.husk > 0 else &"fire_out", sim_position)  # borrowed, as the cuts' sound is
		if action_anim >= 0:
			var from: int = _snd_tick if action_anim == _snd_anim and action_tick >= _snd_tick else -1
			if held_from_state and (from < 0 or action_tick <= SHOWN_LATE_TICKS):
				_shown_bites = _front_bites()  # as it begins: the wall this swing breaks is gone here before the swing lands
			if from < 0 and action_anim == RigData.Anim.BOW and action_tick <= SHOWN_LATE_TICKS:
				Sfx.play(&"bow_draw_third" if third_drawn() else &"bow_draw", sim_position)
			var prays: bool = shown_casts or action_anim == Config.DRINK_ANIM and Potions.is_drink(heard_item()) and not sips()  # with a bottle in his hand
			var ev: StringName = Sfx.action_event(action_anim, heard_item(), _tool_bites(), strokes.seen_on(character)) if not prays else &""
			var land: int = landing_tick()
			if not ev.is_empty() and from < land and land <= action_tick:
				Sfx.play(ev, sim_position)
				_land_age = action_tick - land
				if action_anim == RigData.Anim.AXE and data != null \
						and Forest.chop_refusal(data, sim_position, action_item, action_cell).is_empty():
					Feel.chip(self, action_cell, true)  # 2-1a: a tree takes the swing (its hits are the host's: not in the world)
		if walking and vitals.alive() and _snd_at != Vector2.INF:
			_snd_walked += minf(sim_position.distance_to(_snd_at), MAX_DRAWN_STEP_PX)
			if _snd_walked >= Config.STEP_PX:
				_snd_walked = 0.0
				Sfx.play(Village.tread(data, sim_position), sim_position)
	_snd_hp = vitals.hp
	_snd_life = vitals.life
	_snd_hurt = vitals.hurt_ticks
	_snd_invuln = vitals.invuln_ticks
	_snd_firm = Gear.firm_hands(inventory.piece(Gear.PART_HAT))
	_snd_dash = vitals.dashing() or Thief.sliding(self)
	_snd_husk = skills.husk
	_snd_sheds = skills.sheds
	_snd_channel = channel_tick > 0
	_snd_anim = action_anim
	_snd_tick = action_tick
	_snd_at = sim_position


## 2-3 (Sfx): the pickaxe or the axe in this action meets a wall or a tree (a swing at nothing is only heard in the air). Another machine's
## player: _front_bites, its target is not in its state.
func _tool_bites() -> bool:
	if held_from_state:
		return _shown_bites
	if data == null or action_item.is_empty():
		return true
	if Gear.base(action_item) == Mining.PICKAXE:
		return Combat.is_mining_swing(data, action_item, action_cell)
	if Gear.base(action_item) == Forest.AXE:
		return Forest.chop_refusal(data, sim_position, action_item, action_cell).is_empty()
	return true


## Whether what it holds would meet a wall or a tree on one of the three tiles before it.
func _front_bites() -> bool:
	return data == null or _front().any(func(c: Vector2i) -> bool:
		return Combat.is_mining_swing(data, _shown_item, c) or Forest.chop_refusal(data, sim_position, _shown_item, c).is_empty())


func _front() -> Array[Vector2i]:
	var ahead: Vector2i = FRONT[facing]
	var on: Vector2i = Aim.feet_cell(sim_position) + ahead
	var across: Vector2i = Vector2i(ahead.y, ahead.x)
	return [on, on - across, on + across]


## Whether this swing is at a crop or, of one played here, at a wall, and strikes nobody unless it points at him (Strokes.strikes).
func works() -> bool:
	return reaps() or not held_from_state and data != null and Combat.is_mining_swing(data, action_item, action_cell)


## Whether the arrow he draws is his third (ThirdHit), which goes on through the one it meets, as far as he who draws it is concerned: his string is heard to be
## heavier, for the arrow still goes with his mouse then (DrawAim). A blade goes where it was begun: to hear of it then would be too late.
func third_drawn() -> bool:
	return third_on and strokes.of_three() == 2 and ThirdHit.num(action_item, "through") > 0.0


## Whether the sickle is at a crop, and strikes nobody; of another machine's player, whether there is one before it.
func reaps() -> bool:
	return data != null and (_front() if held_from_state else [action_cell] as Array[Vector2i]).any(func(c: Vector2i) -> bool:
		return Farming.is_harvest_swing(data, heard_item(), c))


## The tile before a body, by RigData.Dir.
const FRONT: Array[Vector2i] = [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT]


## PROVISIONAL (by eye): a tall figure has what it holds up so many ticks after a channel began, as in a cast, and keeps it there (TallActs.kept).
const RITE_RAISED: int = 18


## M5b: the frame of Config.PURIFY_ANIM a channel `ticks` in shows (the action looped, Config.ACTION_FRAME_TICKS a
## frame).
static func channel_frame(ticks: int) -> int:
	return ((maxi(ticks, 1) - 1) / Config.ACTION_FRAME_TICKS) % RigData.frame_count(Config.PURIFY_ANIM)


## 1 while `action` is held; with `taps` for a tick too when it went down and up again within one drawn frame.
static func _down(action: StringName, taps: bool) -> int:
	return 1 if Input.is_action_pressed(action) or taps and Input.is_action_just_pressed(action) else 0


## The move_* actions (WASD / arrows) as an 8-way input, else a controller's left stick: the way on the map that the picture shows going there (`four`: one
## of four ways, Pad.move_dir, for a prayer's answer, which a short tap on a slow picture is too: the arrow itself is the answer, not a way).
## The walk's key is down, or the stick that walks is not pushed far.
static func wants_stroll() -> bool:
	return Input.is_action_pressed(&"walk") or Pad.strolls()


static func read_input(four: bool = false) -> Vector2i:
	var x: int = _down(&"move_right", four) - _down(&"move_left", four)
	var y: int = _down(&"move_down", four) - _down(&"move_up", four)
	var way: Vector2i = Vector2i(x, y) if x != 0 or y != 0 else Pad.move_dir(four)
	return way if four else MapCam.now.key(way)
