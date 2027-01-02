class_name Feel
extends Node2D
## 2-1a (game-concept §14): hit feel, view only (AGENTS.md R58: nothing the simulation, the wire or the host sees; never
## Engine.time_scale). Main adds one; the views call the static functions below, which do nothing when none is in the tree
## (tests, tools), like Sfx. What it does:
##   - a hit spark (art/vfx/hit_star.png, by hand, assets/concept/03-pixel/fable-hit-star; the half size ones hit_spark.png: PixelLab
##     vfx_workbench's impact_burst preset scaled down, assets/concept/03-pixel/prompts.md 18차) and a damage number rising over whoever lost HP (a heal: a green number, poison: a yellow one alone); blows that come
##     very fast on the same one add up in one number, and no two numbers lie on each other (Config.NUMBER_JOIN_MS);
##   - the camera shake (PlayerCamera.add_trauma): the local player hurt or downed, its own hit or kill, its own swing chipping
##     a wall or a tree, the boss killed near it;
##   - the hit pause, view only: a hit foe's picture shakes for Config.HITSTOP_TICKS syncs (the views keep a count and ask
##     jitter()) and, on its own hit, the local player's pose holds as long (Player.hold_pose).
## The effects are this node's children in world px, above the maps and unshaded (they read in the dark); only a view on the
## shown map makes any (shown(): hidden maps still sync). Whose blow it was stands on the foe (HereticSim.hurt_by); a guest's machine is not
## told, and knows his own by where and when they came down (NetCombat.OwnBlow).
##   - what his own blow weighs goes by how he struck (Config.BLOW_WEIGHTS): from afar no pose of his is held, the foe it met shakes longer.

enum Tone { FOE, HURT, HEAL, POISON, WARDED }

const SPARK: Texture2D = preload("res://art/vfx/hit_spark.png")
## PROVISIONAL (chosen blind by three, 12-30): one of full size lies on the body it is at, so it is a star with little in its middle: the other's
## filled disc hid the foe for 0.2 s, all through a flurry.
const STAR: Texture2D = preload("res://art/vfx/hit_star.png")
## The same where the picture is of whole dots (MapCam.dotted), which are half a px of what is written over it: drawn so much finer, and as large and no less bright.
const STAR_FINE: Texture2D = preload("res://art/vfx/hit_star_fine.png")
## The small one there, in place of SPARK (a filled disc that turns into a wheel): its px are dots.
const STAR_SMALL: Texture2D = preload("res://art/vfx/hit_star_small.png")
const FINE: int = 2
## The sheet: 3 x 2 cells of 26 x 27, frames left to right then down, 71 ms each (the fifth is blank), the burst's middle
## at (13, 14) of a cell.
const SPARK_GRID: Vector2i = Vector2i(3, 2)
const SPARK_FRAMES: int = 4
const SPARK_FRAME_MS: int = 71
const SPARK_ORIGIN: Vector2 = Vector2(13, 14)
## PROVISIONAL (2-1a): number colours by Tone (ivory on a foe, rust on a player, green heal, the poison yellow of the splash;
## 2-3: ash grey for a blow the corrupted saint's pool halved)
## and spark tints (gold-white on a foe, rust on a player, stone grey and wood brown for chips).
const TONE_COLOURS: Array[Color] = [UiText.INK, Color(0.88, 0.42, 0.3), Color(0.6, 0.82, 0.4), Color(0.84, 0.81, 0.25),
	Color8(0x8f, 0x84, 0x76)]
## PROVISIONAL (read blind by three, 12-30): the density of the corners of a number's rim. With none the ivory is lost on the day's pale stones,
## a full one is a black slab.
const NUMBER_RIM_CORNERS: float = 0.6
const SPARK_FOE: Color = Color.WHITE
## R89: the spark of the local player's own blow whose element tells on that sort of foe (Element.blow), in Element.ALL's order.
const SPARK_ELEMENT: Array[Color] = [Color(1.0, 0.5, 0.18), Color(0.5, 0.82, 1.0), Color(0.72, 0.86, 0.36)]
const SPARK_NEAR_MISS: Color = Color(0.72, 0.86, 1.0)
## A priest's shield took all of a blow (foe_held): SHARDS, bits of the picture of one that breaks (shield_break_f01: whole, then what is left of them), fly off
## its ring, HELD_RIM_PX from the middle of the body, and lie in a light of its violet. PROVISIONAL (by eye): how far, how wide apart (radians) and how long;
## fewer than fly off one that breaks (seven, to 14 px).
const SHARD: Texture2D = preload("res://art/fable/skills/vfx/shield_break_f01.png")
const SHARDS: Array[Array] = [[Rect2(121, 19, 4, 3), Rect2(168, 20, 3, 3)], [Rect2(116, 10, 3, 3), Rect2(139, 15, 3, 1)], [Rect2(97, 28, 3, 3), Rect2(140, 30, 1, 3)]]
const HELD_LIGHT: Color = Color8(0xb4, 0x93, 0xcf)
const HELD_LIGHT_SIZE: float = 0.5
const HELD_RIM_PX: float = 7.0
const HELD_FLY_PX: float = 9.0
const HELD_SPREAD: float = 0.8
const HELD_MS: int = 260
## Armour he wears took its part of a blow on the local player (_mail): it sounds over the blow as it did when he put it on (dressed), and MAIL_BITS, two
## bits of STAR (whole, then what is left of them) in its colour, fly up off him: on the side he was struck from (over the marks of it), or, struck from none, from
## before or from behind, to both. Never below his middle, and under the numbers: what the ground and the next blow say is not theirs to hide. By the piece; in
## the colour of an element (SPARK_ELEMENT) where one he wears took more off this very blow: the ice off what flies, the earth off a blow by hand (_guarded;
## on a guest's machine as far as it can tell how the blow came). PROVISIONAL (by eye; nobody has listened): which ways (MAIL_TURNS: radians from straight up, by the side's x), and the colours.
const MAIL: Dictionary[StringName, StringName] = {&"armor_t1": &"mail_iron", &"hat_t1": &"mail_iron", &"armor_rare": &"mail_hide",
	&"armor_t2": &"mail_silver", &"hat_t2": &"mail_silver", &"armor_t3": &"mail_silver", &"hat_t3": &"mail_silver"}
const MAIL_COLOURS: Dictionary[StringName, Color] = {&"mail_iron": Color8(0xb4, 0xb8, 0xc0), &"mail_hide": Color8(0xd0, 0x9a, 0x5c),
	&"mail_silver": Color8(0xe4, 0xf2, 0xff)}
const MAIL_BITS: Array[Rect2] = [Rect2(31, 13, 4, 3), Rect2(56, 14, 2, 1)]
## PROVISIONAL (nobody has listened): how much lower what he takes off sounds than it did when he put it on (dressed), in semitones.
const TAKEN_OFF_LOWER: float = -3.0
## A dash the rare armour makes lighter (Player.light_dash) sounds so much higher (semitones), and leaves half the dust (Debris3D.dashes). PROVISIONAL: nobody has listened.
const LIGHT_DASH: float = 3.0
## The silver armour keeps him from flinching in a corruption pool (Gear.steady): its sound and its two bits at the first pulse, then not before he has been
## out of one for so many physics frames (a pool's pulses are 30 apart). PROVISIONAL.
const STOOD_FRAMES: int = 90
const MAIL_TURNS: Dictionary[int, Vector2] = {-1: Vector2(-0.85, -0.4), 0: Vector2(-1.1, 1.1), 1: Vector2(0.4, 0.85)}
## What a better weapon is made of is heard over his basic blow by hand (_metal; docs/design/gear.md "쇠로 때린 느낌", ○): by its tier, one sound a swing however many
## it met, and silver throws two of MAIL_BITS off the far side of the first of them. Nothing with a broken one, on the third blow (third_shown: that one has its own
## picture), nor where the saint's pool took half (ward_hit rings already); no bits where the weapon's element tells (the spark's colour says so), but those of a name
## with its gleam (gleam_of), which fly in its colour whatever the element. A bow and a light have no metal to hear: of silver, what they shot throws the two bits alone
## (silver_shot). METAL_HEARD: false = none of it. PROVISIONAL (measured, nobody has listened): the sounds are far over the thud (3 kHz and 6 kHz, 0.1 s) and far from
## a shield's (0.4 kHz), a turn (semitones) off the last one each time.
const METAL_HEARD: bool = true
const METAL: Dictionary[int, StringName] = {1: &"blow_iron", 2: &"blow_silver", 3: &"blow_silver"}
const METAL_WEAPONS: Array[StringName] = [&"sword", &"pickaxe", &"sickle"]
const METAL_PITCHES: Array[float] = [0.0, -1.0, 1.0]
const METAL_BITS: PackedFloat32Array = [-0.5, 0.5]
## The third dungeon's metal, as its icons have it (ItemIcons.RED): the two bits off a foe its weapon met, and the half that goes of what that leaves in the air
## (SwingArc.THIRD). Its armour's bits stay silver's: red off himself as he is struck says that he is hurt. PROVISIONAL (○, by distance in OKLab, x100: 9 or more
## from every colour that says something; nobody has seen it in the game), until the metal has its name.
const THIRD_METAL: Color = Color8(0xce, 0x68, 0x7c)
## What flies off the scarecrow (straw_hit), and how much lower than on an armour the thump is (semitones). PROVISIONAL: nobody has seen or heard it.
const STRAW: Color = Color8(0xe0, 0xc0, 0x68)
const STRAW_LOWER: float = -4.0
## Physics frames within which those he met are met by one swing.
const METAL_SWING_FRAMES: int = 12
## PROVISIONAL (by eye, the desktop 12-30): how far over that number a broken run's word starts: over what he has just cut out of the foe beside him too.
const RUN_UP: int = 28
const HAMMER_SPARKS: int = 4
## Struck in time one after another at an open anvil (CraftingPanel.in_time, which the notes go up by), each throws one pair more than the last to both
## sides, up to so many (half of the first silver's). PROVISIONAL (by eye).
const HAMMER_PAIRS: int = 3
## The first silver gear made (docs/design/gear.md): embers thrown off the anvil's top, in pairs to both sides, one pair every FIRST_GAP_SEC, and a harder
## shake. FIRST_ORDER: each pair's place, 0 out to the side .. 5 up.
const FIRST_ORDER: Array[int] = [2, 0, 4, 1, 5, 3]
const FIRST_GAP_SEC: float = 0.05
## However many sparks a blow on metal throws, they light the ground as one (Glints3D.flash): how much, a foe's own spark 1. One each, all at one spot, made
## the night round the anvil nearly white for a frame or two. Struck in time it is no brighter. PROVISIONAL (measured on the desktop: at 1 the night's
## picture went from 72 to 77 where the four had made it 114, too little to be seen on the ground).
const HAMMER_LIGHT: float = 2.0
## No brighter than this is the pot stirred in time, by day as the hammer, at night half of it: PROVISIONAL (by eye, in the night's picture the bottles on the
## table were lost in it).
const STIR_MOST: float = Glints3D.NIGHT * HAMMER_LIGHT / 2.0
## What flies off struck metal (Ember): a streak with the dark rim of STAR's rays, from the edge of the star there outward, then
## down; each has a smaller one behind it, EMBER_TURN (radians) higher. PROVISIONAL (by eye, on the desktop's picture of 2027-01-01: with no rim, as streaks or
## as dots, they are lost before the flowers): where they start round it, how far they fly and fall (px), how long they are and last, and the colours they
## cool through.
const EMBER_FROM: Vector2 = Vector2(15, 12)
const EMBER_FLY: Vector2 = Vector2(28, 22)
const EMBER_FALL: float = 17.0
const EMBER_LONG: float = 7.0
const EMBER_MS: int = 360
const EMBER_SMALL: float = 0.65
const EMBER_TURN: float = 0.3
const EMBER_RIM: Color = Color8(0x24, 0x14, 0x16)
const EMBER_COOLS: Array[Color] = [Color8(0xff, 0xfc, 0xe0), Color8(0xff, 0xe2, 0x80), Color8(0xff, 0xa8, 0x38), Color8(0xe2, 0x5c, 0x1c), Color8(0x96, 0x30, 0x18)]
const SPARK_HURT: Color = Color(1.0, 0.55, 0.45)
const CHIP_STONE: Color = Color(0.72, 0.7, 0.66)
const CHIP_WOOD: Color = Color(0.78, 0.58, 0.38)
## Playtest night-5: a player hurt by a fire's or a pool's pulse (by_pulse; quality 12-11: not a blow taken standing there) gets a small
## orange flicker at the feet, not the hurt mark over the body (the fire hits every few ticks and the big mark hid him). PROVISIONAL: half
## the spark, just above the feet.
const SPARK_BURN: Color = Color(1.0, 0.62, 0.22)
const BURN_SCALE: float = 0.5
const BURN_UP: int = 3
## A blow on a player: of STAR's rays only those on the side it came from (STRUCK: by which of the eight ways that is, what is kept of a frame), in SPARK_HURT,
## so far that way from BODY_UP (STRUCK_OFF) that they stand clear of him: he flashes as red as they are. Nothing struck him from a side: the whole star, over the
## middle. The paladin's oath took part of it: the cross of its own picture (oath_f01, OATH_FRAMES of it) stands there instead, OATH_PX off. PROVISIONAL (by eye).
const STRUCK: Dictionary[Vector2i, Rect2] = {
	Vector2i(1, 0): Rect2(15, 0, 11, 27), Vector2i(1, 1): Rect2(11, 11, 15, 16), Vector2i(0, 1): Rect2(0, 16, 26, 11), Vector2i(-1, 1): Rect2(0, 11, 16, 16),
	Vector2i(-1, 0): Rect2(0, 0, 11, 27), Vector2i(-1, -1): Rect2(0, 0, 16, 17), Vector2i(0, -1): Rect2(0, 0, 26, 12), Vector2i(1, -1): Rect2(11, 0, 15, 17),
	Vector2i.ZERO: Rect2(0, 0, 26, 27),
}
const STRUCK_OFF: Vector2 = Vector2(9, 12)
const OATH: Texture2D = preload("res://art/fable/skills/vfx/oath_f01.png")
const OATH_FRAMES: PackedInt32Array = [1, 1, 2]
const OATH_CELL: Rect2 = Rect2(60, 60, 26, 26)
const OATH_ORIGIN: Vector2 = Vector2(13, 13)
const OATH_PX: float = 11.0
const OATH_LIGHT: Color = Color8(0xf4, 0xd2, 0x7a)
## How a blow on the local player shakes: as Config.SHAKE_HURT when it takes HURT_MIDDLE (a knife's without armour), by the root of what it takes, no less
## and no more than these; however many land, no more than the heaviest. PROVISIONAL (by hand).
const HURT_MIDDLE: float = 12.0
const HURT_SHAKES: Vector2 = Vector2(0.35, 0.65)
## Quality 12-11 (art review 9): a chip's spark (its first frames a filled 14 px disc) is drawn at this scale and stands this far to one side, so it does not
## cover the torso of who struck. PROVISIONAL (by eye).
const HURT_SCALE: float = 0.5
const HURT_SIDE_PX: float = 9.0
## IMPL (quality 12-11, by_pulse): an arena that stepped burning ground within this many physics frames runs the pulses on this machine (a
## blow lands in the tick before its ground's step, at most a frame or two of catching up later).
const GROUND_FRAMES: int = 2
## IMPL (2-1a): where on a figure the spark and the number start, up from the feet (px; a 32 px character).
const BODY_UP: int = 12
const HEAD_UP: int = 30
## PROVISIONAL (read blind by five, 12-30): a heretic's number starts so far over what stands highest over its head (its bar: 4 px over that one's
## upper row). Lower, a front foe's lies on the bar of the one behind.
const OVER_HEAD_PX: int = 2
## IMPL (2-1a): where the number of a foe starts that does not say how high its head is.
const FOE_HEAD_UP: int = 36

static var _live: Feel = null
## Where who struck a player with feet at that place is, for a guest's machine, which nobody tells (NetCombat.struck_from).
static var guess: Callable
## And how it came to him (NetCombat.struck_how).
static var guess_how: Callable
## Whether the wall at a tile was struck by this player just now, for a guest's machine, which sees it fall a round trip later (SessionClient.dug).
static var digs: Callable
## Whether the third blow of the local player's shows now (ThirdHit's burst; CombatView._tell_third).
static var third_shown: bool = false
## Whether his last that met somebody was the second of the three, where they are counted (ThirdHit.second; a guest's machine does not know).
static var second_shown: bool = false
## PROVISIONAL (nobody has listened yet): what a foe sounds like as his second blow in a row meets it, higher than ever, that the next is known to be the third
## while he can still choose whom it meets. By the table's semitones: &"hit_second" 4, &"hit_second_3" 3; &"hit": as any other, off.
const SECOND_HIT: StringName = &"hit_second"

## How many times each event happened (one EVENSONG_FEEL line when the node leaves: the record that the effects fired).
var played: Dictionary[StringName, int] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _frame: int = -1
var _spawned: int = 0
var _chip_frame: int = -1
var _metal_frame: int = -METAL_SWING_FRAMES
var _metal_turn: int = 0
var _stood_frame: int = -STOOD_FRAMES


func _init() -> void:
	name = &"Feel"
	z_index = Config.FEEL_Z
	material = FixtureView.unshaded_material()
	_rng.randomize()


func _enter_tree() -> void:
	_live = self


func _exit_tree() -> void:
	if _live == self:
		_live = null
	if not played.is_empty():
		var parts: PackedStringArray = []
		for ev: StringName in played:
			parts.append("%s=%d" % [ev, played[ev]])
		print("EVENSONG_FEEL " + " ".join(parts))


## True when there are effects and `host` is on the shown map.
static func shown(host: CanvasItem) -> bool:
	return _live != null and is_instance_valid(_live) and host.is_visible_in_tree()


## A foe (heretic, creature, the boss) with feet at `feet` lost `amount` HP (`killed`: to 0; `poison`: a poison tick, which
## shows only its number). `up` = how far up its body's middle is (the spark), `head` how far up its number starts (above
## its HP bar). `warded` (2-3): the saint's pool halved it (a grey number). `shield` (length 1): a shield on that side of its body took half of it: a grey number
## and a small star where the shield is, his pose holds for half as long, and its body does not shake. Returns the hit pause's length (syncs) for the view's shake.
static func foe_hit(host: CanvasItem, feet: Vector2, amount: int, killed: bool, poison: bool, up: int = BODY_UP,
		head: int = FOE_HEAD_UP, boss: bool = false, warded: bool = false, kind: Element.Foe = Element.Foe.HERETIC, by: int = -1,
		how: HereticSim.Struck = HereticSim.Struck.AFAR, shield: Vector2 = Vector2.ZERO) -> int:
	if not shown(host) or amount <= 0:
		return 0
	if poison and not killed:
		_live._number(host, feet, head, amount, Tone.POISON)
		return 0
	_live._count(&"boss_hit" if boss else &"foe_hit")
	var me: Player = local_player()
	var own: int = own_blow(me, by, how)
	var mine: bool = own >= 0
	var foe: Element.Foe = Element.Foe.BOSS if boss else kind
	var tint: Color = spark_of(me.action_item, me.inventory.selected_stack(), foe) if mine else SPARK_FOE
	if shield != Vector2.ZERO:
		_live._spark(feet - Vector2(0, up) + MapCam.now.in_picture(shield) * HELD_RIM_PX, SPARK_FOE, HURT_SCALE, feet)
		_live._number(host, feet, head, amount, Tone.WARDED)
		if mine:
			var half: int = Config.BLOW_WEIGHTS[own][3]
			_hold(me, half / 2)
		return 0
	_live._spark(feet - Vector2(0, up), tint, 1.0, feet)
	_live._number(host, feet, head, amount, Tone.WARDED if warded else Tone.FOE)
	if me == null:
		return Config.HITSTOP_TICKS
	var far: float = me.sim_position.distance_to(feet)
	var ends: bool = boss and killed and far <= Config.SHAKE_NEAR_PX
	if ends:
		PlayerCamera.add_trauma(Config.SHAKE_BOSS_DEATH)  # whoever did it; of his own blow the rest is as of any other
	if mine:
		var weighs: Array = Config.BLOW_WEIGHTS[own]
		var kills: float = weighs[1]
		var shakes: float = Config.SHAKE_BOSS_DEATH if ends else kills if killed else weighs[0]
		var holds: int = weighs[3]
		if not poison:
			Rumble.feel(Rumble.Motor.MINE, shakes)
		if holds > 0:
			_live._count(&"own_hit")
			_hold(me, holds)
			if not ends:
				PlayerCamera.add_trauma(shakes, kills)
		else:
			_live._count(&"own_far")
			PlayerCamera.raise_trauma(shakes)
		if own == HereticSim.Struck.BY_HAND and not warded or own == HereticSim.Struck.AFAR and not warded and not poison and _shoots(me.action_item):
			_live._metal(me, feet, up, tint == SPARK_FOE)
		return Config.HITSTOP_TICKS if boss else weighs[2]  # a leader's warnings are read off his body
	return Config.HITSTOP_TICKS


## A shield took all of a blow on the heretic with feet at `feet`: shards fly off the shield's ring `toward` (length 1) whoever struck, and the pose of the local
## player whose blow by hand it was holds for half as long as one that bites. No number, no shake.
static func foe_held(host: CanvasItem, feet: Vector2, toward: Vector2, by: int, how: HereticSim.Struck) -> void:
	if not shown(host):
		return
	_live._count(&"foe_held")
	_live._shards(feet, toward)
	var me: Player = local_player()
	var own: int = own_blow(me, by, how)
	if own >= 0:
		var holds: int = Config.BLOW_WEIGHTS[own][3]
		_hold(me, holds / 2)


## The horned one's shield took its part of a blow: shards fly off it `toward` (length 1), the way it looks, its feet at `at`.
static func guarded(host: CanvasItem, at: Vector2, toward: Vector2) -> void:
	if not shown(host):
		return
	_live._count(&"guarded")
	_live._shards(at, toward)


## A miner's blow bit the boss's pillar whose middle on the ground is `at` (`broke`: its last, and it leans; `by` and `how`: HereticSim's hurt_by and hurt_how): a star
## and two bits of its stone off the side he stands on (a friend's, or a rock's: the near one). Where it was the local player's own it weighs what any blow of his does,
## a kill's where it broke: it is the hardest thing he strikes, and told his hand less than a wall did.
static func pillar_hit(host: CanvasItem, at: Vector2, broke: bool, by: int, how: HereticSim.Struck) -> void:
	if not shown(host):
		return
	_live._count(&"pillar_hit")
	var me: Player = local_player()
	var own: int = own_blow(me, by, how)
	var weighs: Array = Config.BLOW_WEIGHTS[how]
	var holds: int = weighs[3]
	var side: Vector2 = at.direction_to(me.sim_position) if own >= 0 and holds > 0 and me.sim_position != at else Vector2.DOWN
	var foot: Vector2 = at + side * BARK_PX
	_live._spark(foot - Vector2(0.0, FACE_UP), CHIP_STONE, 1.0, foot)
	if _live._room():
		for turn: float in METAL_BITS:
			_live._bit(foot, int(FACE_UP), MapCam.now.in_picture(side).rotated(turn), CHIP_STONE)
	if own < 0:
		return
	var kills: float = weighs[1]
	var shakes: float = kills if broke else weighs[0]
	Rumble.feel(Rumble.Motor.MINE, shakes)
	if holds > 0:
		_live._count(&"own_pillar")
		_hold(me, holds)
		PlayerCamera.add_trauma(shakes, kills)
	else:
		PlayerCamera.raise_trauma(shakes)


## The sound of a foe that lost HP and lives, by who struck it and how (`poison`: that did).
static func struck_sound(by: int, how: HereticSim.Struck, poison: bool) -> StringName:
	return SECOND_HIT if second_shown and not poison and own_blow(local_player(), by, how) in [HereticSim.Struck.BY_HAND, HereticSim.Struck.AFAR] else &"hit"


## Whether a blow was the local player `me`'s: its HereticSim.Struck, or -1. `by` and `how`: HereticSim's hurt_by and hurt_how.
static func own_blow(me: Player, by: int, how: HereticSim.Struck) -> int:
	return how if me != null and by == me.get_instance_id() else -1


## His pose holds as what he struck shudders; a guest sees what it did a round trip later, and his does only while his swing is fresh and has not held (foreseen).
static func _hold(me: Player, ticks: int) -> void:
	if not guess.is_valid() or me.landed_within(Config.OWN_HIT_TICKS) and not me.pose_held():
		me.hold_pose(ticks)


## A guest's blow by hand `how` comes down on the boss as he sees it (NetCombat.meets): his pose holds at once, for the word of it comes the states' delay and a round
## trip later, his hand on its way back by then. What he struck, its number and its sound wait for that word.
static func foreseen(me: Player, how: int) -> void:
	if is_instance_valid(_live):
		_live._count(&"own_foreseen")
		var holds: int = Config.BLOW_WEIGHTS[how][3]
		me.hold_pose(holds)


## Player `p`'s gear broke (Hud._watch_wear): a spark at its body and a short shake, for itself only.
static func gear_broke(p: Player) -> void:
	if p == null or not is_instance_valid(p) or not shown(p) or p != local_player():
		return
	_live._spark(p.sim_position - Vector2(0, BURN_UP), SPARK_FOE, 1.0, p.sim_position)
	PlayerCamera.add_trauma(Config.SHAKE_OWN_HIT)


## Another's gear broke, who stands at `feet` (BenchWork): the spark he has of it himself, and two bits of its metal. It shakes nobody else's view.
static func other_broke(host: CanvasItem, feet: Vector2) -> void:
	if not shown(host) or not _live._room():
		return
	_live._count(&"other_broke")
	_live._spark(feet - Vector2(0, BURN_UP), SPARK_FOE, 1.0, feet)
	for turn: float in [MAIL_TURNS[0].x, MAIL_TURNS[0].y]:
		_live._bit(feet, BODY_UP, Vector2.UP.rotated(turn), MAIL_COLOURS[&"mail_iron"])


## Player `p` struck the repaired metal at its moment (Hammer): sparks fly off it, `up` px over the ground at `at` (world px), their light with them. `run`:
## how many he struck in time right before it.
static func hammered(p: Player, at: Vector2, up: int, run: int = 0) -> void:
	if p == null or not is_instance_valid(p) or not shown(p):
		return
	for i: int in HAMMER_SPARKS:
		_live._spark(at - Vector2(0, up), SPARK_BURN if i % 2 == 1 else SPARK_FOE, 1.0, at, false)
	_live._hammer_light(at, up, Glints3D.SEC)
	for i: int in mini(run, HAMMER_PAIRS):
		_live._count(&"hammer_pair")
		if _live.is_inside_tree():
			_live.get_tree().create_timer(FIRST_GAP_SEC * (i + 1)).timeout.connect(_live._ember_pair.bind(i, at, up))
	PlayerCamera.add_trauma(Config.SHAKE_CHIP)


## The first silver gear of player `p` made `up` px over the ground at `at` (world px): sparks fly off it to both sides.
static func first_silver(p: Player, at: Vector2, up: int) -> void:
	if p == null or not is_instance_valid(p) or not shown(p):
		return
	for i: int in FIRST_ORDER.size():
		if i == 0 or not _live.is_inside_tree():
			_live._ember_pair(i, at, up)
		else:
			_live.get_tree().create_timer(FIRST_GAP_SEC * i).timeout.connect(_live._ember_pair.bind(i, at, up))
	_live._hammer_light(at, up, FIRST_GAP_SEC * (FIRST_ORDER.size() - 1) + Glints3D.SEC)
	PlayerCamera.add_trauma(Config.SHAKE_OWN_KILL)


## Another's work at the anvil with its top `up` px over the ground at `at` (BenchWork.Did `did`): a pair of embers for a piece made, two and their light for a
## blow in time, all of first_silver's for that. It shakes nobody else's view.
static func forged(host: CanvasItem, at: Vector2, up: int, did: int) -> void:
	if not shown(host):
		return
	var pairs: int = [0, 1, 2, FIRST_ORDER.size()][clampi(did, 0, 3)]
	for i: int in pairs:
		_live._count(&"forged")
		if i == 0 or not _live.is_inside_tree():
			_live._ember_pair(i, at, up)
		else:
			_live.get_tree().create_timer(FIRST_GAP_SEC * i).timeout.connect(_live._ember_pair.bind(i, at, up))
	if did >= BenchWork.Did.STRUCK:
		_live._hammer_light(at, up, FIRST_GAP_SEC * (pairs - 1) + Glints3D.SEC)


## The light of all that flies off metal struck `up` px over the ground at `at`, for `sec`.
func _hammer_light(at: Vector2, up: int, sec: float) -> void:
	_count(&"hammer_light")
	if glow.is_valid():
		glow.call(at, float(up), SPARK_BURN, HAMMER_LIGHT, sec)


func _ember_pair(i: int, at: Vector2, up: int) -> void:
	if not _room():
		return
	for side: float in [-1.0, 1.0]:
		for small: bool in [true, false]:
			var turn: float = PI / 2.0 * (FIRST_ORDER[i] + 0.5) / FIRST_ORDER.size() + (EMBER_TURN if small else 0.0)
			var way: Vector2 = Vector2(side * cos(turn), -sin(turn))
			var e: Ember = Ember.new()
			e.feet = at
			e.start = at - Vector2(0, up) + way * EMBER_FROM
			e.size = EMBER_SMALL if small else 1.0
			e.fly = way * EMBER_FLY * e.size
			add_child(e)
			e._process(0.0)


## The spark of a blow with `item`, `stack` in hand, on a `foe`: its element's colour where the element tells.
static func spark_of(item: StringName, stack: ItemStack, foe: Element.Foe) -> Color:
	var element: StringName = Element.working(stack) if stack != null and stack.id == item else &""
	return SPARK_FOE if element.is_empty() or Element.blow(100, element, foe) == 100 else SPARK_ELEMENT[Element.ALL.find(element)]


## Player `p`'s HP went from `before` to its HP now (`poison`: by its poison tick; `downed`: it just went down).
static func player_hp(p: Player, before: int, poison: bool, downed: bool) -> void:
	if not shown(p):
		return
	var hp: int = p.vitals.hp
	var me: bool = p == local_player()
	if hp > before:
		_live._number(p, p.sim_position, HEAD_UP, hp - before, Tone.HEAL)
		if _live.healed.is_valid():
			_live.healed.call(p.sim_position, hp - before)
		return
	if hp == before and not downed:
		return
	var pulse: bool = not downed and by_pulse(p, poison)
	var poisoned: bool = poison and not downed and not pulse
	if before > hp:
		_live._number(p, p.sim_position, HEAD_UP, before - hp, Tone.POISON if poisoned else Tone.HURT)
	if poisoned:
		return
	if pulse:
		_live._count(&"player_burn")
		_live._spark(p.sim_position - Vector2(0, BURN_UP), SPARK_BURN, BURN_SCALE, p.sim_position)
		if me and p.gear_on:
			_live._stood(p)
	else:
		_live._count(&"player_hurt")
		var from: Vector2 = blow_from(p)
		_live._struck(p.sim_position, side_of(from, p.sim_position), p.skills_on and p.skills.warded())
		if me and not downed and p.gear_on:
			_live._mail(p, side_of(from, p.sim_position), _guarded(p, before - hp))
	if me and downed:
		PlayerCamera.add_trauma(Config.SHAKE_DOWNED)
		Rumble.feel(Rumble.Motor.TAKEN, Config.SHAKE_DOWNED)
	elif me:
		PlayerCamera.add_trauma(hurt_shake(before - hp), HURT_SHAKES.y)
		Rumble.feel(Rumble.Motor.TAKEN, hurt_shake(before - hp))


## Where who struck `p` just now stands, as far as this machine can tell; INF: nowhere, or nobody did.
static func blow_from(p: Player) -> Vector2:
	if p.struck_from == Vector2.INF and guess.is_valid():
		return guess.call(p.sim_position)
	return p.struck_from


## The way (length 1, over the ground as the picture is turned) that blow sends him; ZERO: from no side.
static func sent(p: Player) -> Vector2:
	var from: Vector2 = blow_from(p)
	return Vector2.ZERO if from == Vector2.INF or from.distance_to(p.sim_position) < 1.0 else MapCam.now.in_picture(from.direction_to(p.sim_position))


static func hurt_shake(lost: int) -> float:
	return clampf(Config.SHAKE_HURT * sqrt(lost / HURT_MIDDLE), HURT_SHAKES.x, HURT_SHAKES.y)


## Which of the picture's eight ways `from` lies from somebody with feet at `feet`; ZERO: nowhere (INF: nothing struck him from a side; or right where he is).
static func side_of(from: Vector2, feet: Vector2) -> Vector2i:
	if from == Vector2.INF or from.distance_to(feet) < 1.0:
		return Vector2i.ZERO
	return Vector2i(Vector2.from_angle(roundf(MapCam.now.in_picture(from - feet).angle() / (PI / 4.0)) * PI / 4.0).snapped(Vector2.ONE))


## Player `p` dashed through a blow (Player.near_miss): a pale spark where they were, and a word.
static func near_miss(p: Player) -> void:
	if not shown(p):
		return
	_live._count(&"near_miss")
	_live._spark(p.sim_position - Vector2(0, BODY_UP), SPARK_NEAR_MISS, 1.0, p.sim_position)
	_live._word(p.sim_position, HEAD_UP, NamesKo.NEAR_MISS, Tone.FOE)


## The swing of player `p` knocked a bolt out of the air at `at`: a small spark there, and his own pose holds as on a blow that bites.
static func swatted(p: Player, at: Vector2) -> void:
	if not shown(p):
		return
	_live._count(&"swat")
	_live._spark(at - Vector2(0, Config.SHOT_DRAW_LIFT_PX), SPARK_FOE, HURT_SCALE, at)
	if p == local_player():
		var weighs: Array = Config.BLOW_WEIGHTS[HereticSim.Struck.BY_HAND]
		var shakes: float = weighs[0]
		var holds: int = weighs[3]
		p.hold_pose(holds)
		PlayerCamera.raise_trauma(shakes)
		Rumble.feel(Rumble.Motor.MINE, shakes)


## The hat of `p` kept on what he was at when a blow landed (Player._show_held): said over the number of what it took, for himself only.
static func hat_held(p: Player) -> void:
	if not shown(p) or p != local_player():
		return
	_live._count(&"hat_held")
	_live._word(p.sim_position, HEAD_UP + RUN_UP, NamesKo.HAT_HELD, Tone.FOE)


## A blow broke the run of thief `p`: said over the number of what it took.
static func run_broken(p: Player) -> void:
	if not shown(p) or p != local_player():
		return
	_live._count(&"run_broken")
	_live._word(p.sim_position, HEAD_UP + RUN_UP, NamesKo.THIEF_RUN_BROKEN, Tone.HURT)


## The husk of thief `p` took a blow for him.
static func shed(p: Player) -> void:
	if not shown(p):
		return
	_live._count(&"shed")
	_live._word(p.sim_position, HEAD_UP, NamesKo.THIEF_SHED, Tone.FOE)


## Quality 12-11: whether player `p` lost HP to burning ground's or a corruption pool's own pulse (shown at the feet), not to a blow taken
## standing there: the arena says so while its pulse hurts (Arena.pulsing: offline and a host, whose arenas step their ground). A pool's
## pulse on the silver armour comes with `poison` (no flinch) and is still one. A session client's arenas are mirrors that never pulse
## (Arena.ground_frame stays old): there it goes by the feet in a fire or a pool, as before (no pulse times on the wire), never for a poison tick: that
## one's own, in silver in a pool, looks like one and is none while no poison is on him.
static func by_pulse(p: Player, poison: bool) -> bool:
	if Engine.get_physics_frames() - Arena.ground_frame <= GROUND_FRAMES:
		return Arena.pulsing
	if poison:
		return p.vitals.poison_ticks <= 0 and p.gear_on and Gear.steady(p.inventory) and HereticKindsView.pool_at(p.sim_position)
	return HereticKindsView.burning_at(p.sim_position)


## The foot (px) of the side of the rock at tile `c` that is seen where the ground is turned: the south one (Debris3D.depth_of: `deep` tiles down), or the east one;
## INF: rock lies before both. A chip flies off it, FACE_UP px up (PROVISIONAL, by eye: the middle of a face).
const FACE_UP: float = 10.0
## And a trunk's bark so far (px) from its middle, on the side of who swings at it, as high. PROVISIONAL (by eye).
const BARK_PX: float = 6.0


static func face_of(data: WorldData, c: Vector2i, deep: float) -> Vector2:
	if not Walls.is_wall(data, c + Vector2i(0, 1)):
		return (Vector2(c) + Vector2(0.5, deep)) * Config.TILE
	return Vector2.INF if Walls.is_wall(data, c + Vector2i(1, 0)) else (Vector2(c) + Vector2(1.0, deep - 0.5)) * Config.TILE


## A wall (or, `wood`, a tree) at tile `c` took a swing; a small shake when it was the local player's. One chip a frame (the
## miner's swing hits a whole patch of walls at once: the first one shows it). Playtest p2-start-1: the hurt spark's half size
## beside the tile's middle (a swinger south of it has his head there), away from `host` when it is the swinger (a tree's), else either side. Where the ground is turned it
## flies off what is struck (face_of, BARK_PX).
static func chip(host: CanvasItem, c: Vector2i, wood: bool) -> void:
	if not shown(host) or _live._chip_frame == Engine.get_process_frames():
		return
	_live._chip_frame = Engine.get_process_frames()
	var at: Vector2 = Vector2(c * Config.TILE) + Vector2(Config.TILE, Config.TILE) / 2.0
	_live._count(&"chip")
	var face: Vector2 = Vector2.INF
	if MapCam.now.dotted and not wood and host is GameWorld:
		face = face_of((host as GameWorld).data, c, Debris3D.depth_of((host as GameWorld).data, true))
	elif MapCam.now.dotted and wood and host is Player:  # beside the middle it lay on the ground behind the trunk there
		face = at + at.direction_to((host as Player).sim_position) * BARK_PX
	if face != Vector2.INF:
		_live._spark(face - Vector2(0.0, FACE_UP), CHIP_WOOD if wood else CHIP_STONE, HURT_SCALE, face)
	else:
		_live._spark(at + Vector2(_live._side_away(host as Player, at), 0.0), CHIP_WOOD if wood else CHIP_STONE, HURT_SCALE)
	var me: Player = local_player()
	if me == null:
		return
	if digs.call(c) if digs.is_valid() and not wood else me.landed_within(Config.OWN_HIT_TICKS) \
			and me.sim_position.distance_to(at) <= Config.OWN_HIT_REACH_PX + Config.TILE:
		_live._count(&"own_chip")
		PlayerCamera.add_trauma(Config.SHAKE_CHIP)
		Rumble.feel(Rumble.Motor.MINE, Config.SHAKE_CHIP)


## A loss of `amount` HP on a foe poisoned now or at the last look is taken for its poison tick (PROVISIONAL: no client sees
## which; a blow that small on a poisoned foe passes for one too). `pct`: what it takes of every hit now (a leader under a pillar's debris: more).
static func poison_tick(poisoned: bool, amount: int, pct: float = 100.0) -> bool:
	return poisoned and amount <= ceili(Config.POISON_DAMAGE[Config.POISON_DAMAGE.size() - 1] * pct / 100.0)


## What the miner's falling rocks sound like, lower (semitones). PROVISIONAL (nobody has heard it).
const CAVE_IN_SOUNDS: Array[StringName] = [&"rocks_call", &"rocks_land"]
const CAVE_IN_LOWER: float = -4.0


## Rock came down round `at` (px) on `host`'s map (BuriedRoom): the ground shakes, the more the nearer.
static func cave_in(host: CanvasItem, at: Vector2) -> void:
	if not shown(host):
		return
	for ev: StringName in CAVE_IN_SOUNDS:
		Sfx.play(ev, at, CAVE_IN_LOWER)
	var me: Player = local_player()
	if me != null:
		PlayerCamera.add_trauma(Config.SHAKE_CAVE_IN * clampf(1.0 - me.sim_position.distance_to(at) / Config.SHAKE_NEAR_PX, 0.0, 1.0))


## The player the shown camera follows (null: none).
static func local_player() -> Player:
	var cam: PlayerCamera = PlayerCamera.live()
	if cam == null or not is_instance_valid(cam.target):
		return null
	return cam.target as Player


## The x offset of a picture with `left` syncs of its hit pause to go (alternating 1 px, 2 px while more than HITSTOP_TICKS are; 0 when over).
static func jitter(left: int) -> Vector2:
	return Vector2(1.0 if left % 2 == 1 else -1.0, 0.0) * (2.0 if left > Config.HITSTOP_TICKS else 1.0) if left > 0 else Vector2.ZERO


func _count(ev: StringName) -> void:
	played[ev] = played.get(ev, 0) + 1


## False once Config.FEEL_SPAWNS_PER_FRAME effects started this frame.
func _room() -> bool:
	var f: int = Engine.get_process_frames()
	if f != _frame:
		_frame = f
		_spawned = 0
	_spawned += 1
	return _spawned <= Config.FEEL_SPAWNS_PER_FRAME


## HURT_SIDE_PX to that side of `at` in the picture that is away from player `p` (null, or standing square before it: either side).
func _side_away(p: Player, at: Vector2) -> float:
	var off: float = MapCam.now.in_picture(p.sim_position - at).x if p != null else 0.0
	if absf(off) < 1.0:
		return HURT_SIDE_PX if _rng.randi() % 2 == 0 else -HURT_SIDE_PX
	return -signf(off) * HURT_SIDE_PX


func _scatter() -> Vector2:
	return Vector2(_rng.randi_range(-Config.FEEL_SCATTER_PX, Config.FEEL_SCATTER_PX),
		_rng.randi_range(-Config.FEEL_SCATTER_PX, Config.FEEL_SCATTER_PX))


## How far up what belongs to a place is moved in the 3D picture (Cards3D.up_of: this node is drawn on one flat sheet at the player's height,
## the village's banks are not). Invalid: no 3D picture, not at all.
var up_of: Callable = Callable()


## Told of each spark that starts, so that the 3D picture has its light: feet (world px), how far up (px), colour, size (Glints3D.flash).
var glow: Callable = Callable()
## Told of each player that gets HP back: feet (world px), how much (Debris3D.mend).
var healed: Callable = Callable()


## `high`: how far over the feet it is (px).
func raised(feet: Vector2, high: float = 0.0) -> Vector2:
	var up: Vector2 = up_of.call(feet, high) if up_of.is_valid() else Vector2.ZERO
	return up


## `feet`: of the figure it is at (none: `at` itself). `lights`: with a light of its own. Returns the spark (null: enough this frame).
func _spark(at: Vector2, tint: Color, size: float = 1.0, feet: Vector2 = Vector2.INF, lights: bool = true) -> Spark:
	if not _room():
		return null
	var s: Spark = Spark.new()
	s.feet = feet if feet != Vector2.INF else at
	s.start = (at + (_scatter() * size).round()).round()
	s.position = s.start - raised(s.feet, s.feet.y - s.start.y)
	s.modulate = tint
	var small: bool = size < 1.0
	s.texture = (STAR_SMALL if MapCam.now.dotted else SPARK) if small else star()
	var fine: int = 1 if small else finer()
	s.scale = Vector2.ONE * (as_dots() if MapCam.now.dotted else 1.0) * (1.0 if small and MapCam.now.dotted else size)
	s.offset = -SPARK_ORIGIN * fine
	add_child(s)
	if lights and glow.is_valid():
		glow.call(s.feet, s.feet.y - at.y, tint, size)
	return s


## The star's picture, and how many of its px are one of STAR's.
static func star() -> Texture2D:
	return STAR_FINE if MapCam.now.dotted else STAR


static func finer() -> int:
	return FINE if MapCam.now.dotted else 1


## The scale at which a px of STAR_FINE is one dot, whatever the window's shape: what is written over the picture has two or three to a px (MapCam.letter).
static func as_dots() -> float:
	return 1.0 / MapCam.now.letter(MapCam.dots) if MapCam.now.dotted else 1.0


## What is not drawn anew has its steps cut into those dots (SkillVfx.look).
static func _cut(s: Sprite2D, tex: Texture2D) -> void:
	if MapCam.now.dotted:
		s.use_parent_material = false
		s.material = SkillVfx.look(tex)


func _struck(feet: Vector2, side: Vector2i, oath: bool) -> void:
	if not _room():
		return
	var s: Struck = Struck.new()
	s.oath = oath
	if oath:
		_cut(s, OATH)
	else:
		s.fine = finer()
		s.scale = Vector2.ONE * as_dots()
	s.side = side
	s.feet = feet
	s.start = (feet - Vector2(0, BODY_UP) + (Vector2(side).normalized() * OATH_PX if oath else Vector2(side) * STRUCK_OFF)).round()
	add_child(s)
	s._process(0.0)
	if glow.is_valid():
		glow.call(feet, float(BODY_UP), OATH_LIGHT if oath else SPARK_HURT, HURT_SCALE)


## The element `p` wears that took more off the blow he just lost `lost` HP to (&"": none). Nobody tells a guest's machine: there by how it came, and where he
## lost more than his defence alone is (no more, and half of the blow was off without it: Gear.after_armor).
static func _guarded(p: Player, lost: int) -> StringName:
	if not p.guarded.is_empty() or not guess_how.is_valid():
		return p.guarded
	var how: Element.Hit = guess_how.call(p.sim_position)
	return Element.guarding(p.inventory, how) if lost > Gear.defence(p.inventory) + Collection.defence_bonus(p.data) else &""


## What `p` wears took its part of a blow from `side` (MAIL), `by` an element of it. Nothing that defends, or all of it broken: nothing.
func _mail(p: Player, side: Vector2i, by: StringName) -> void:
	var worn: ItemStack = Gear.takes_blows(p.inventory)
	if worn == null:
		return
	var ev: StringName = MAIL.get(Element.plain(worn.id), &"mail_iron")
	_count(&"mail")
	Sfx.play(ev, p.sim_position)
	if not _room():
		return
	var turns: Vector2 = MAIL_TURNS[side.x]
	for turn: float in [turns.x, turns.y]:
		_bit(p.sim_position, BODY_UP, Vector2.UP.rotated(turn), MAIL_COLOURS[ev] if by.is_empty() else SPARK_ELEMENT[Element.ALL.find(by)])


## A pulse hurt `p`: in a corruption pool, in the armour that keeps him from flinching there, or as he walks through fire in the one that keeps him walking, it
## shows that it does (STOOD_FRAMES). What his hat holds shows at the hat (hat_held).
func _stood(p: Player) -> void:
	var walks: bool = Gear.stands_fire(p.inventory, false) and not p.busy() and not p.vitals.staggered() and HereticKindsView.burning_at(p.sim_position)
	if not walks and not (Gear.steady(p.inventory) and HereticKindsView.pool_at(p.sim_position)):
		return
	var since: int = Engine.get_physics_frames() - _stood_frame
	_stood_frame = Engine.get_physics_frames()
	if since < STOOD_FRAMES:
		return
	var ev: StringName = MAIL[Element.plain(p.inventory.armor.id)]
	_count(&"stood")
	Sfx.play(ev, p.sim_position)
	if not _room():
		return
	for turn: float in [MAIL_TURNS[0].x, MAIL_TURNS[0].y]:
		_bit(p.sim_position, BODY_UP, Vector2.UP.rotated(turn), MAIL_COLOURS[ev])


## The local player `p` put armour `id` on, or (not `on`) took it off: it sounds as it will when it takes its part of a blow (MAIL), and put on, two bits in
## its colour fly up off him. A broken one, which takes none, only rustles.
static func dressed(p: Player, id: StringName, on: bool) -> void:
	var piece: ItemStack = p.inventory.piece(Gear.part_of(id)) if on and p != null else null
	var ev: StringName = MAIL.get(Element.plain(id), &"equip") if piece == null or not piece.broken() else &"equip"
	Sfx.ui(ev, 0.0 if on else TAKEN_OFF_LOWER)
	if piece == null or not MAIL_COLOURS.has(ev) or not shown(p) or not _live._room():
		return
	_live._count(&"dressed")
	for turn: float in [MAIL_TURNS[0].x, MAIL_TURNS[0].y]:
		_live._bit(p.sim_position, BODY_UP, Vector2.UP.rotated(turn), MAIL_COLOURS[ev])


## The sound of the weapon `id` in stack `stack` on a basic blow by hand (&"": it has none).
static func metal_of(id: StringName, stack: ItemStack) -> StringName:
	if not METAL_HEARD or stack == null or stack.id != id or stack.broken() or Gear.base(id) not in METAL_WEAPONS:
		return &""
	return METAL.get(Gear.tier(id), &"")


## Whether what `id` in stack `stack` shot as a basic blow shows its silver where it strikes.
static func silver_shot(id: StringName, stack: ItemStack) -> bool:
	return METAL_HEARD and stack != null and stack.id == id and not stack.broken() and METAL.get(Gear.tier(id), &"") == &"blow_silver" and _shoots(id)


## Whether the basic blow of `item` flies: what else of his meets a foe from afar (a splash, a burst) is no blow of it.
static func _shoots(item: StringName) -> bool:
	var a: Combat.Attack = Combat.attack_for(item)
	return a != null and a.kind != Combat.Kind.MELEE


## The colour of the gleam on the name `me`'s silver weapon `id` goes by, that one still in hand and whole (NO_GLEAM: none).
const NO_GLEAM: Color = Color.TRANSPARENT
static func gleam_of(me: Player, id: StringName) -> Color:
	var held: ItemStack = me.inventory.selected_stack()
	if me.deed_names == null or held == null or held.id != id or held.broken() or not Vow.is_silver(id, me.class_id()) or not me.deed_names.gleams_on(id, me.class_id()):
		return NO_GLEAM
	return Vow.gleam(me.deed_names.goes_by(id, me.class_id()))


## A name got its gleam at the circle whose middle on the ground is `foot`: what will fly off his foes flies up there.
static func gleamed(host: CanvasItem, foot: Vector2, gleam: Color) -> void:
	if not shown(host) or not _live._room():
		return
	_live._count(&"gleam")
	for turn: float in [MAIL_TURNS[0].x, MAIL_TURNS[0].y]:
		_live._bit(foot, BODY_UP, Vector2.UP.rotated(turn), gleam)


## Another's work at the circle whose middle on the ground is `foot`, its top `up` px over it (BenchWork): what was put on, in its colour `tint`, flies up and
## lights the ground there, no brighter than `most`.
static func enchanted(host: CanvasItem, foot: Vector2, up: int, tint: Color, most: float = INF) -> void:
	if not shown(host) or not _live._room():
		return
	_live._count(&"enchanted")
	for turn: float in [MAIL_TURNS[0].x, MAIL_TURNS[0].y]:
		_live._bit(foot, BODY_UP, Vector2.UP.rotated(turn), tint)
	if _live.glow.is_valid():
		_live.glow.call(foot, float(up), tint, HAMMER_LIGHT, Glints3D.SEC, most)


## The basic blow of the local player `me`, by hand or from afar, met one with feet at `feet`, its middle `up` over them: the metal of what is one is heard, and two
## bits fly off the far side, in the gleam of the name his weapon goes by or, with `bits`, of silver or of the third metal.
func _metal(me: Player, feet: Vector2, up: int, bits: bool) -> void:
	var ev: StringName = metal_of(me.action_item, me.inventory.selected_stack())
	var silver: bool = ev == &"blow_silver" or silver_shot(me.action_item, me.inventory.selected_stack())
	var gleam: Color = gleam_of(me, me.action_item)
	var now: int = Engine.get_physics_frames()
	if ev.is_empty() and not silver and gleam == NO_GLEAM or third_shown or now - _metal_frame < METAL_SWING_FRAMES:
		return
	_metal_frame = now
	if not ev.is_empty():
		_metal_turn = (_metal_turn + 1) % METAL_PITCHES.size()
		_count(ev)
		Sfx.play(ev, feet, SfxTable.semitones(SECOND_HIT) if second_shown else METAL_PITCHES[_metal_turn])
	if gleam == NO_GLEAM and not (bits and silver) or not _room():
		return
	var away: Vector2 = MapCam.now.in_picture(me.sim_position.direction_to(feet))
	var own: Color = THIRD_METAL if Gear.is_third(me.action_item) else MAIL_COLOURS[&"mail_silver"]
	for turn: float in METAL_BITS:
		_bit(feet, up, (away if away != Vector2.ZERO else Vector2.UP).rotated(turn), own if gleam == NO_GLEAM else gleam)


## `me` tried a weapon on what stands with its foot at `foot` (Straw): `amount` over it, two straws and a dull thump, and the weapon's metal (`metal`, &"": none)
## by itself, without the sound of a foe struck. His pose holds as it does for a foe (`how` he struck), for that is how the weapon feels; nothing shakes. `id`: the weapon or
## the skill it was, for the gleam of the weapon's name.
static func straw_hit(me: Player, foot: Vector2, amount: int, metal: StringName, id: StringName = &"", how: HereticSim.Struck = HereticSim.Struck.AFAR) -> void:
	if not shown(me) or amount <= 0:
		return
	_live._count(&"straw")
	var holds: int = Config.BLOW_WEIGHTS[how][3]
	if holds > 0:
		me.hold_pose(holds)  # on a guest's machine too: here nobody has to be asked whether he met it
	_live._number(me, foot, Straw.HEAD_UP, amount, Tone.FOE)
	Sfx.play(&"mail_hide", foot, STRAW_LOWER)
	if not metal.is_empty():
		Sfx.play(metal, foot)
	if not _live._room():
		return
	var gleam: Color = gleam_of(me, id)
	for turn: float in METAL_BITS:
		_live._bit(foot, Straw.MIDDLE_UP, MapCam.now.in_picture(me.sim_position.direction_to(foot)).rotated(turn), STRAW if gleam == NO_GLEAM else gleam)


## One of MAIL_BITS in `tint`, off the middle (`up` over the feet at `feet`) of a figure along `way` in the picture, under the numbers.
func _bit(feet: Vector2, up: int, way: Vector2, tint: Color) -> void:
	var s: Shard = Shard.new()
	s.texture = star()
	s.fine = finer()
	s.scale = Vector2.ONE * as_dots()
	s.modulate = tint
	s.look.assign(MAIL_BITS)
	s.feet = feet
	s.way = way
	s.start = feet - Vector2(0, up) + way * HELD_RIM_PX
	add_child(s)
	move_child(s, 0)
	s._process(0.0)


func _shards(feet: Vector2, toward: Vector2) -> void:
	if not _room():
		return
	var way: Vector2 = MapCam.now.in_picture(toward) if toward != Vector2.ZERO else Vector2.UP
	for i: int in SHARDS.size():
		var s: Shard = Shard.new()
		s.look.assign(SHARDS[i])
		_cut(s, SHARD)
		s.feet = feet
		s.way = way.rotated((i - 1) * HELD_SPREAD)
		s.start = feet - Vector2(0, BODY_UP) + s.way * HELD_RIM_PX
		add_child(s)
		s._process(0.0)
	if glow.is_valid():
		glow.call(feet, float(BODY_UP), HELD_LIGHT, HELD_LIGHT_SIZE)


## `whose` HP changed by `amount`: added to its number of that tone that is still taking more (Number.takes), else a new one.
func _number(whose: CanvasItem, feet: Vector2, up: int, amount: int, tone: int) -> void:
	for c: Node in get_children():
		var last: Number = c as Number
		if last != null and last.whose == whose.get_instance_id() and last.tone == tone and last.takes(feet):
			_count(&"number")
			var before: float = last.wide
			last.add(amount)
			if last.wide > before:
				_part()
			return
	var n: Number = _word(feet, up, Number.said(amount, tone), tone)
	if n != null:
		n.whose = whose.get_instance_id()
		n.amount = amount


## `text` rising from `up` px over `feet` (null: enough this frame).
func _word(feet: Vector2, up: int, text: String, tone: int) -> Number:
	if not _room():
		return null
	_count(&"number")
	var n: Number = Number.new()
	n.text = text
	n.tone = tone
	n.start = (feet - Vector2(0, up) + Vector2(_scatter().x, 0.0)).round()
	n.rise = Config.NUMBER_RISE_PX if up >= 0 else -Config.NUMBER_SINK_PX
	n.feet = feet
	add_child(n)
	_part()
	n.show_up()
	return n


## Where in the upper picture (px) the numbers of `who` (null: of anyone) are now, and the words, which are all said of the player.
static func told_of(who: Node2D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _live == null or not is_instance_valid(_live):
		return out
	for c: Node in _live.get_children():
		var n: Number = c as Number
		if n != null and (who == null or n.whose == 0 or n.whose == who.get_instance_id()):
			out.append(Rect2(n.position - Vector2(n.wide / 2.0, UiText.LINE), Vector2(n.wide, UiText.LINE)))
	return out


## No two numbers lie on each other, neither where they are now nor once they have all risen: the newest stay over their heads, the older ones go
## up out of their way (one that sinks, down); of those of one frame the higher does, and of two that sink the one of who stands farther back, as with the
## bars (Cards3D._part_bars). Of one that sinks and one that rises, the shorter way.
func _part() -> void:
	var all: Array[Number] = []
	for c: Node in get_children():
		var n: Number = c as Number
		if n != null and not n.is_queued_for_deletion():
			n.at = n.rests()
			all.append(n)
	all.sort_custom(func(a: Number, b: Number) -> bool:
		if a.told != b.told:
			return a.told > b.told
		if a.rise * b.rise < 0.0:
			return a.rise > b.rise
		return a.feet.y > b.feet.y if a.rise < 0.0 and a.feet.y != b.feet.y else a.at.y > b.at.y)
	for i: int in all.size():
		var n: Number = all[i]
		var way: float = 0.0    # once it has begun to make way it goes on that way, so this ends
		var under: int = 0
		while under < i:
			var m: Number = all[under]
			var over: float = m.at.y - m.risen - n.at.y + n.risen    # how far n is over m now, and in the end
			var ends: float = m.at.y - m.rise - n.at.y + n.rise
			if minf(over, ends) < Config.NUMBER_LINE_PX - 0.01 and maxf(over, ends) > 0.01 - Config.NUMBER_LINE_PX \
					and absf(n.at.x - m.at.x) < (n.wide + m.wide) / 2.0:
				var up: float = Config.NUMBER_LINE_PX - minf(over, ends)
				var down: float = Config.NUMBER_LINE_PX + maxf(over, ends)
				if way == 0.0:
					way = signf(n.rise) if m.rise * n.rise > 0.0 else 1.0 if up < down else -1.0
				var need: float = up if way > 0.0 else -down
				n.pushed += need
				n.at.y -= need
				under = 0
			else:
				under += 1


## One hit spark: plays its frames once and goes.
class Spark:
	extends Sprite2D

	var start: Vector2 = Vector2.ZERO
	var feet: Vector2 = Vector2.ZERO
	var _born: int = Time.get_ticks_msec()

	func _init() -> void:
		hframes = Feel.SPARK_GRID.x
		vframes = Feel.SPARK_GRID.y
		centered = false
		offset = -Feel.SPARK_ORIGIN
		use_parent_material = true

	func _process(_delta: float) -> void:
		var age: int = Time.get_ticks_msec() - _born
		var f: int = age / Feel.SPARK_FRAME_MS
		if f >= Feel.SPARK_FRAMES:
			queue_free()
		else:
			frame = f
			position = start - (get_parent() as Feel).raised(feet, feet.y - start.y)


## One that flies off struck metal (EMBER_FROM).
class Ember:
	extends Node2D

	var feet: Vector2 = Vector2.ZERO
	var start: Vector2 = Vector2.ZERO
	var fly: Vector2 = Vector2.ZERO
	var size: float = 1.0
	var _born: int = Time.get_ticks_msec()
	var _gone: float = 0.0

	func _init() -> void:
		use_parent_material = true

	func _process(_delta: float) -> void:
		_gone = float(Time.get_ticks_msec() - _born) / Feel.EMBER_MS
		if _gone >= 1.0:
			queue_free()
			return
		var left: float = 1.0 - _gone
		var at: Vector2 = start + fly * (1.0 - left * left) + Vector2(0.0, Feel.EMBER_FALL * _gone * _gone)
		position = at.snapped(Vector2.ONE * Feel.as_dots()) - (get_parent() as Feel).raised(feet, feet.y - start.y)
		queue_redraw()

	## Its head is here. Cells of one dot: along it one after another, the rim under them all.
	func _draw() -> void:
		var dot: float = Feel.as_dots()
		var way: Vector2 = (fly * 2.0 * (1.0 - _gone) + Vector2(0.0, 2.0 * Feel.EMBER_FALL * _gone)).normalized()
		var long: int = maxi(roundi(Feel.EMBER_LONG * size * (1.0 - 0.7 * _gone) / dot), 2)
		var wide: int = 2 if size == 1.0 and dot < 1.0 and _gone < 0.65 else 1
		var thick: Vector2 = Vector2(1, wide) if absf(way.x) >= absf(way.y) else Vector2(wide, 1)
		for rim: bool in [true, false]:
			for i: int in long:
				var cell: Vector2 = (-way * i).round()
				if rim:
					draw_rect(Rect2((cell - Vector2(1, 0)) * dot, (thick + Vector2(2, 0)) * dot), Feel.EMBER_RIM)
					draw_rect(Rect2((cell - Vector2(0, 1)) * dot, (thick + Vector2(0, 2)) * dot), Feel.EMBER_RIM)
				else:
					var cool: int = roundi(_gone * (Feel.EMBER_COOLS.size() - 2) + 1.5 * i / long)
					draw_rect(Rect2(cell * dot, thick * dot), Feel.EMBER_COOLS[mini(cool, Feel.EMBER_COOLS.size() - 1)])


## A blow on a player (STRUCK, OATH).
class Struck:
	extends Sprite2D

	var oath: bool = false
	var fine: int = 1
	var side: Vector2i = Vector2i.ZERO
	var feet: Vector2 = Vector2.ZERO
	var start: Vector2 = Vector2.ZERO
	var _born: int = Time.get_ticks_msec()

	func _init() -> void:
		region_enabled = true
		centered = false
		use_parent_material = true

	func _process(_delta: float) -> void:
		var f: int = (Time.get_ticks_msec() - _born) / Feel.SPARK_FRAME_MS
		if f >= (Feel.OATH_FRAMES.size() if oath else Feel.SPARK_FRAMES):
			queue_free()
			return
		if oath:
			texture = Feel.OATH
			region_rect = Rect2(Feel.OATH_CELL.position + Vector2(Feel.OATH.get_height() * Feel.OATH_FRAMES[f], 0), Feel.OATH_CELL.size)
			offset = -Feel.OATH_ORIGIN
		else:
			var keep: Rect2 = Feel.STRUCK[side]
			var cell: Vector2 = Feel.STAR.get_size() / Vector2(Feel.SPARK_GRID)
			texture = Feel.STAR if fine == 1 else Feel.STAR_FINE
			modulate = Feel.SPARK_HURT
			region_rect = Rect2((cell * Vector2(f % Feel.SPARK_GRID.x, f / Feel.SPARK_GRID.x) + keep.position) * fine, keep.size * fine)
			offset = (keep.position - Feel.SPARK_ORIGIN) * fine
		position = start - (get_parent() as Feel).raised(feet, feet.y - start.y)


## A bit off a shield that held (SHARDS), or off his own armour (MAIL): fast at first, half of it gone halfway.
class Shard:
	extends Sprite2D

	var look: Array[Rect2] = []
	var fine: int = 1  ## of its picture's px in one of `look`'s
	var feet: Vector2 = Vector2.ZERO
	var start: Vector2 = Vector2.ZERO
	var way: Vector2 = Vector2.ZERO
	var _born: int = Time.get_ticks_msec()

	func _init() -> void:
		texture = Feel.SHARD
		region_enabled = true
		centered = false
		use_parent_material = true

	func _process(_delta: float) -> void:
		var gone: float = float(Time.get_ticks_msec() - _born) / Feel.HELD_MS
		if gone >= 1.0:
			queue_free()
			return
		var of: Rect2 = look[0 if gone < 0.5 else 1]
		region_rect = Rect2(of.position * fine, of.size * fine)
		offset = -(region_rect.size / 2.0).floor()  # whole pixels
		var left: float = 1.0 - gone
		position = (start + way * Feel.HELD_FLY_PX * (1.0 - left * left)).round() - (get_parent() as Feel).raised(feet, feet.y - start.y)


## One damage number, or a word (Galmuri9, UiText): rises easing out, fades at the end, goes.
class Number:
	extends Node2D

	## IMPL (by eye): how fast it goes up a line (a second), and the hop of one that is added to.
	const PUSH_RATE: float = 30.0
	const HOP_PX: float = 3.0
	const HOP_MS: int = 120

	var text: String = "":
		set(to):
			text = to
			wide = UiText.width(to) + 2.0
	var wide: float = 0.0
	var tone: int = Feel.Tone.FOE
	var start: Vector2 = Vector2.ZERO
	var feet: Vector2 = Vector2.ZERO
	## Who lost or got it (0: a word) and how much.
	var whose: int = 0
	var amount: int = 0
	## How far up the others under it need it (px; _part).
	var pushed: float = 0.0
	## How far it rises by itself in the end, and has now (px; below 0: it sinks, one that starts under the feet).
	var rise: float = Config.NUMBER_RISE_PX
	var risen: float = 0.0
	## Where it comes to rest but for its rise, at the last _part.
	var at: Vector2 = Vector2.ZERO
	var _push: float = 0.0
	## The frame it started in, or was last added to.
	var told: int = Engine.get_process_frames()
	var _born: int = Time.get_ticks_msec()
	var _last: int = _born

	func _init() -> void:
		use_parent_material = true

	## Whether what the one it is of loses now, at `at`, still goes into it.
	func takes(at: Vector2) -> bool:
		var now: int = Time.get_ticks_msec()
		return not is_queued_for_deletion() and now - _last <= Config.NUMBER_JOIN_MS and now - _born <= Config.NUMBER_JOIN_MOST_MS \
			and at.distance_to(feet) <= Config.TILE

	static func said(much: int, how: int) -> String:
		return ("+%d" if how == Feel.Tone.HEAL else "%d") % much

	func add(more: int) -> void:
		amount += more
		text = said(amount, tone)
		_last = Time.get_ticks_msec()
		told = Engine.get_process_frames()
		queue_redraw()

	## Where it would be but for its rise.
	func rests() -> Vector2:
		return start - Vector2(0.0, pushed) - (get_parent() as Feel).raised(feet, feet.y - start.y)

	## A new one starts where there is room, it does not slide there.
	func show_up() -> void:
		_push = pushed
		position = rests()

	func _process(delta: float) -> void:
		var now: int = Time.get_ticks_msec()
		var ends: int = maxi(_born + Config.NUMBER_MS, _last + Config.NUMBER_STAYS_MS)
		if now >= ends:
			queue_free()
			return
		_push = lerpf(pushed, _push, exp(-delta * PUSH_RATE))
		risen = rise * (1.0 - pow(1.0 - minf(float(now - _born) / Config.NUMBER_MS, 1.0), 3.0))
		var hop: float = HOP_PX * maxf(1.0 - float(now - _last) / HOP_MS, 0.0) if _last > _born else 0.0
		position = (start - Vector2(0.0, _push + risen + hop * signf(rise))).round() - (get_parent() as Feel).raised(feet, feet.y - start.y)
		modulate.a = clampf(float(ends - now) / (Config.NUMBER_MS * Config.NUMBER_FADE_SHARE), 0.0, 1.0)

	func _draw() -> void:
		UiText.draw(self, Vector2i(0, -UiText.LINE), text, Feel.TONE_COLOURS[tone], 1, Feel.NUMBER_RIM_CORNERS)
