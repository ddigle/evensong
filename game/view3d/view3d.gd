class_name View3D
extends Node3D
## R96 (view only, game-concept §10 "HD-2D"): the game drawn in 3D. The rules, the saves and the wire stay as they are, in flat world px; this node
## looks at the same scene and draws it again with a camera, a sun and shadows:
##   Ground3D   where a flat point lies in 3D, and back (the mouse)
##   Flat3D     what lies on the ground, as the flat game draws it, laid on the 3D floor
##   Solids3D   the houses, trees and the altar as meshes
##   Cards3D    whoever stands there, as upright pictures
##   Ghost3D    what is about to be built or put down
##   Cave3D     a dungeon's rock and what is in its faces
##   Relics3D   what lies on the first dungeon's floor
##   Deep3D     in their place a new map's dungeons (R112: deep/)
## R101 (사람이 정함): every game with a window is drawn so. It draws the map the player is on, and starts anew when he goes to another; until there is
## one (a join under way) the picture is dark. Without a window (tests, a headless host) nothing draws and this is not there.

## PROVISIONAL (the trial the user approved, prototypes/hd2d-spike on feat/hd2d-spike): the lights and the air by the hour.
const LOOK_UP_PX: float = 8.0
## IMPL: so far before a lamp's middle its halo hangs, that its own case does not hide it (units).
const HALO_BEFORE: float = 0.6
## How far the ring of one of the village's lamps runs that was lit by hand (px; by eye).
const LAMP_WAVE: float = 40.0
const LAMP_UP_PX: float = 14.0
const LAMP_GAIN: float = 2.6
## near_lamp's reach, and with a torch in his hand (one on the ground: 7.1); how much stronger it is then. PROVISIONAL.
const NEAR_REACH: Vector2 = Vector2(5.0, 6.6)
const NEAR_HELD: float = 1.8
const LAMP_COLOUR: Color = Color(1.0, 0.72, 0.4)
const ZONE_GAIN: float = 0.62
const POND_RIM: float = 2.0
## The water's height (units).
const POND_Y: float = -0.13
const EDGE_WOOD: int = 260
## PROVISIONAL (by eye): with the ground turned (MapCam.turns) the picture shows what lies past every side of the map, but not as far: so many trees; how far out
## they stand (px). On the two sides toward the camera each stands so far out that it hides nothing on the map (_hides).
const TURNED_WOOD: int = 420
const TURNED_WOOD_OUT: Vector2 = Vector2(12.0, 220.0)
static var _hidden: Dictionary[String, float] = {}
## The render layer of whoever carries a light.
const CARRIER: int = 4
## PROVISIONAL (by eye): a dungeon's light where no lamp is, a lamp's strength there, how many of the nearest lamps throw shadows.
const ASH_VEINS: float = 0.6  # PROVISIONAL (by eye): the corrupted land's lines against the second dungeon's
## A sky that is suddenly another one (Weather.toward) takes this long to change (s).
const SKY_SEC: float = 2.5
## PROVISIONAL (by eye): the leaves in the air on a still day, and in a full wind.
const LEAVES: int = 170
const LEAVES_IN_WIND: int = 700
## What a speck is in whole dots (bit_look), by its row of ShotArt's "bits": a leaf that turns as it falls, a small cross or a grain of light of what heals, a spark of the
## holy light's, a plus of a place that heals, a firefly that lights up and goes out, dust in still air, a flake of ash, dust off the ground ..
## and a leaf that a wind drives, twice as large.
enum Bit { NONE = -1, LEAF, CROSS, GRAIN, SPARK, PLUS, FLY, MOTE, ASH, DUST, CHIP, EMBER = CHIP + 3, BLOWN = EMBER + 3 }
const ROWS: Dictionary[Bit, int] = {Bit.CROSS: 2, Bit.CHIP: 3, Bit.EMBER: 3, Bit.BLOWN: 2}  ## the sheet's rows each has, from its own on
## PROVISIONAL (by eye): how fast a leaf turns (pictures a second), and what the colour of some is times that of the others.
const LEAF_TURNS: float = 6.0
const TURNS: Dictionary[Bit, float] = {Bit.LEAF: LEAF_TURNS, Bit.FLY: 3.5, Bit.MOTE: 1.5, Bit.ASH: 6.0, Bit.CHIP: 11.0, Bit.BLOWN: 9.0}  # PROVISIONAL (by eye): the others show theirs once in their life
const BY_LIGHT: Array[Bit] = [Bit.LEAF, Bit.ASH, Bit.DUST, Bit.CHIP, Bit.BLOWN]  # they do not shine
const LEAF_OTHER: Vector3 = Vector3(0.9, 1.7, 1.0)
const CHIP_OTHER: Vector3 = Vector3(0.66, 0.66, 0.7)
static var _bits: Dictionary[int, ShaderMaterial] = {}
const CLOUDS: float = 0.3  # PROVISIONAL (by eye): how much of the day's light a cloud takes
const SPARED: float = 0.5  ## PROVISIONAL (judges; three quarters and all of it looked yellow there): so much of the sun whoever stands on feet keeps in the shade: at noon a dark cloak was lost in it
const TURN_NO_MORE: float = 0.8  ## PROVISIONAL (by eye): from the dusk (0.5) to here the figures' shadows on the old maps go back to their flat cards'
const CAVE_DARK: Dictionary[int, Color] = {Config.MAP_DUNGEON: Color(0.35, 0.30, 0.30), Config.MAP_DUNGEON2: Color(0.33, 0.28, 0.36)}
const CAVE_LAMP_GAIN: float = 4.6
const CAVE_SHADOWS: int = 3
## A wall's lamp shines from this far over the rock's top (px), so that the top catches some light and the next room none.
const CAVE_LAMP_OVER: float = 7.0
const CAVE_WIDE: float = 0.26
## The most lamplight a player's card takes (light_on; 1: its own colours as painted; 0: all there is; --test-hero-light). Without it a dungeon's entrance has
## 5.9 (his own light 2.5, the arch's 2.4, both within a tile of his chest) and a dark corridor 3.0: his face was white or yellow. PROVISIONAL: chosen
## blind from 90 pairs, 12-29. At night above ground a heretic takes no more either: his own torch in a procession, half a tile before him, gave him 1.9 to
## 2.6, three of them close together up to 7, and pale hoods were white patches. PROVISIONAL: chosen blind by four, 12-30, of 0.7, 1.0, this and all there is.
const HERO_MOST: float = 1.5
## The same in a wide dungeon's own picture (Deep3D), where nothing gets brighter than white: with 1.6 to 2.7, as he had with two lights of his own, white
## cloth was one yellow patch. PROVISIONAL: chosen blind by three, 12-30, of 0.8 to 1.5 and all there is.
const DEEP_MOST: float = 1.25
## And the least there: what the lamps leave to it he has of himself, in this colour. PROVISIONAL, as DeepLamps' own light.
const DEEP_LEAST: float = 1.05
const DEEP_BODY: Color = Color("#ffdcb0")
## The lights of what somebody does (a skill's flash, a burst, a star's fall) are in this group: they shine on him whole.
const DEEDS: StringName = &"deed_lights"
const CHEST: float = 0.8  ## where it is measured, over his feet
## Whether a lamp is behind the rock is looked at there and this far to both sides of it (px), and what comes of it takes this long: about as long as he
## takes to walk out of a shadow. Measured by the cave's own triangles over the walks through three dungeons (69,000 frames of 1.2 px, 12-29): what
## he takes changes by more than 3% in 6 of them, by 4.9% at most (28.9% when a shrine's own stand hid its fire); standing, nowhere over HERO_MOST by 7%.
const SHADE_AT: Array[float] = [-5.0, 0.0, 5.0]
const SHADE_SEC: float = 0.15
const FOE_LOOKS: int = 6  # as many heretics a frame, in turn (with 25 lamps on the map a look takes 18 us)
const SHADE_LOOKS: int = 3  # as many players are looked at a frame, in turn (a look takes 57 us)
## PROVISIONAL (a Surface holds 60 fps with it on its full screen, 12-25): how large the 3D picture is drawn when it is to be cheap, of the window's size.
const LOW_SCALE: float = 0.67
## The picture as it is meant to be comes down these steps where it is too much for the machine (a Surface's full screen: 30 fps): how large
## the 3D picture is, of the window's size; the last one is drawn as the cheap one is, those from EASE_PLAIN on only without the shade in corners and
## the altar's shadows, which hardly show (the glow and the blur do). Measured there: a 1080p window holds 60 fps on the first step; 2880x1920 takes
## the graphics card 16.2-16.5 ms on step 2 with shade and shadows (57-59 fps, 12-26), 2.1 of them for these two, and 12.4 on the last.
## PROVISIONAL: the steps between, and what they go by (EASE_TIMES times in a row EASE_FRAMES frames on average this much slower than the
## screen, 60 fps or a lower limit, with the graphics card busy this long: a slow processor is not helped by a smaller picture).
const EASE_SCALES: PackedFloat32Array = [1.0, 0.8, 0.6, 0.55, 0.67]
const EASE_PLAIN: int = 2
const EASE_FRAMES: int = 60
const EASE_TIMES: int = 3  # one slow second falls into two
const EASE_LATE: float = 1.12
const EASE_FAR: float = 1.5
## Short of EASE_LATE it is still too much where the graphics card alone fills this much of a frame and frames do come late: 56 fps for good
## (the Surface's full screen on step 2: 18.5 ms a frame, 17.7 of them the card's; 17.0 and 16.2 once the blur cost less, 59 fps and one frame
## in eight late. A 1080p window that keeps up but for a hitch: 15.9).
const EASE_FULL: float = 0.96
const EASE_OVER: float = 1.01
const EASE_GPU_MS: float = 12.0
## The first frames of a map or a step are slow by themselves; a hitch counts as no more than this many frames, or a few would tell of a
## machine that keeps up.
const EASE_SKIP: int = 30
const EASE_MOST: float = 2.0
## R112: a new map's own steps (MapCam.share: the river village, the wide dungeons), whose look hangs on the glow and the blur: smaller first, then
## without the blur (NEW_BARE), smaller once more, and only the last without the glow, which makes the lamps of the night. PROVISIONAL (reckoned from the Surface's numbers of 12-28, 2880x1920: the village's night took 21.6 ms at
## 0.67 and plain, 9 of them whatever the size, and 4.6 for each million dots).
const NEW_SCALES: PackedFloat32Array = [1.0, 0.8, 0.6, 0.5, 0.5, 0.45, 0.45]
const NEW_BARE: int = 4
const NEW_LOW: float = 0.5
## R130: a picture in whole dots (MapCam.dotted) is as large as its dots make it, whatever the step is, and has no blur, so it has steps of its own: no leaf
## cut finer (DOT_PLAIN, cuts_dots; not in a wide dungeon, where none is), the cheap one without the glow (DOT_CHEAP), and larger dots (DOT_LARGER, MapCam.larger).
## That shows less of the world, so it is the last. PROVISIONAL (docs/design/art.md).
const DOT_PLAIN: int = 1
const DOT_CHEAP: int = 2
const DOT_LARGER: int = 3
## PROVISIONAL: MA's camera is far off with a narrow look (MapCam.away): how far behind the player it still draws (units); how high a thing may stand on the ground at the
## picture's lower edge, and how low that may lie at its upper one, for the sun's shadows to be right there (_shade_reach).
const DOTS_FAR: float = 150.0
const DOTS_TALL: float = 16.0
const DOTS_LOW: float = 5.0
## What they reached before that, of the camera's way and behind the player: the whole empty air before it, for which all that stands under it was drawn into them too.
const DOTS_WAS: Vector2 = Vector2(0.3, 40.0)
## From here on the sun's shadows have a plain edge there, and the blur is a box, not a hexagon: in a picture so small it hardly shows.
const NEW_PLAIN_SHADE: int = 2
const NEW_PLAIN_BLUR: int = 3
## Where they come much too late (EASE_FAR) it need not look on for 3 x 60 frames of a halting picture, but NEW_TIMES x NEW_FRAMES, and goes at once to the step
## that will do by the card's own time, of which the share NEW_FIXED does not go by the size; down to the last one with the whole look at most.
const NEW_FRAMES: int = 20
const NEW_TIMES: int = 2
const NEW_FIXED: float = 0.2
const NEW_FILL: float = 0.92
## So many ms are a hitch, not what the card needs.
const NEW_HITCH_MS: float = 100.0
## PROVISIONAL (by eye): how long a map takes to come out of the dark.
const DUSK_SEC: float = 0.45
## PROVISIONAL (by eye): how long a light takes to die down when it is put out (the altar's too, which comes up again as slowly).
const OUT_SEC: float = 0.3
## PROVISIONAL (by eye): how far past what a new map's camera sees of the ground someone still has his card (px): his head is higher than his feet.
const CARD_SIDE_PX: float = 60.0
const CARD_SOUTH_PX: float = 130.0
## PROVISIONAL (by eye): so long (s) the dark needs no word.
const WAIT_SEC: float = 0.4
## Over the HUD (10), whose lines and bars over a dark picture told of a world nobody saw yet; under the pause menu (20).
const CURTAIN_LAYER: int = 15

## The settings' 화질 "가볍게" (or --low): a smaller picture without the soft shade in corners, the glow, the blur and most lamps' shadows.
static var low: bool = false:
	set(v):
		if v != low:
			eased = 0  # picked anew: seen anew
			_eased_on.clear()
			eased_when.clear()
		low = v
		if live != null:
			live._set_low()  # at once, in a paused game too (but for the size of MA's dots: from the next picture on)
## The sun's shadows over all the air before MA's camera, as they were (BenchTown weighs it).
static var wide_shade: bool = false
## The step of EASE_SCALES it is on: kept over the maps, begun again with another window size.
static var eased: int = 0
## Where another new map stood when it was left; `eased` goes by the steps of the map that is shown.
static var _eased_on: Dictionary[MapCam, int] = {}
static var _eased_new: bool = false
static var _eased_dots: bool = false  # by the steps of a picture in whole dots, which are others than those of the same map seen straight
## The window size it was seen in (one picked in the start menu, between two games, begins it again too).
static var _eased_in: Vector2i = Vector2i.ZERO
## When it came down, for the bench's report: [Time.get_ticks_msec(), the step, ms a frame, the graphics card's ms (a full frame at most)].
static var eased_when: Array[Array] = []
## It stays on its step while the parts of the picture are measured (BenchParts).
static var held: bool = false
## The one that draws now (null: none).
static var live: View3D = null
const AHEAD_FRAMES: int = 20  # IMPL: how often it looks whether he walks to a dungeon
static var _floors: Dictionary[int, Array] = {}  # by map: what its floor's meshes were made for (_floor_of), and they
## What the parts are drawn with, by its file or a name (shader, hold): the parts go with their map, and a shader let go with them was read and compiled
## anew for the next one (4 to 6 ms each, on the desktop).
static var _held: Dictionary[String, Resource] = {}

static var _signs_of: Array[StringName] = [&"AllyMark", &"RaiseMark"]  # they draw nothing themselves, and their child is unshaded

var main: Main
var world: GameWorld
var ground: Ground3D
var flat: Flat3D
var solids: Solids3D
var debris: Debris3D
var cards: Cards3D
var walls: Walls3D
var ghost: Ghost3D
var warn: DeepWarn  # the warnings over the ground where it is not a wide dungeon's floor, which has its own (Deep3D.warn); with the next
var aim_mark: AimMark3D  # these two only through a camera of whole dots (MapCam.dotted), else null
var burning: BurningGround3D
var our_rings: OurRings3D
var pools: Pools3D
var lava: Lava3D
var prints: Prints3D
var cave: Cave3D  # null on the surface
var delve: Deep3D  # it too, where a wide dungeon has its own picture (else null)
var decor: Decor3D  # null in a dungeon
## How many times the light the figures and what is put down take (card.gdshader): more than once by day in the river village alone (Town3D.lift).
var lift: float = 1.0:
	set(v):
		lift = v
		RenderingServer.global_shader_parameter_set(&"folk_lift", v)
var relics: Relics3D  # null on the surface, and where `delve` is not
var drips: Drips3D  # null on the surface and with `delve`
var crumbs: Crumbs3D  # null on the surface
var weather: Weather3D  # null in a dungeon
var star: Star3D  # null in a dungeon
var ward: Ward3D
var snare: Snare3D
var shower: Array[Star3D] = []  # on the night many fall (StarShower)
var fireflies: Fireflies3D  # those that lead him (FireflyNight)
var road: Road3D  # as well
var feast: Feast3D  # likewise
var wild: Wild3D  # null in a dungeon
var rite: Rite3D
var raised: Raise3D
var more_ring: MoreRing3D
var fall: Fall3D
var glints: Glints3D
var stuck: Stuck3D
var flames: Flames3D
var splash: Splash3D
var bursts: Array[Burst3D] = []
var takes: Takes3D
var pour: Pour3D  # only through a camera of whole dots, else null
var grows: Grows3D
var casts: Casts3D
var ice: Ice3D  # null where no water lies in the ground (and in the river village: Town3D.lay)
var town: Town3D  # null but in the river village
var _town_kept: Town3D  # its village while another map is shown: more than a second's work to build
var _caves_kept: Dictionary[int, Cave3D] = {}  # by map: the rock of the narrow dungeons (45 ms to build); what is dug there meanwhile it hears of
var _decor_kept: Decor3D  # the surface's meadow, while he is below
var _delve_kept: Deep3D  # likewise the wide dungeon shown last: half a second's work, about 50 MB on the graphics card
var _ahead: DeepAhead  # or the one he walks to, on its way to be that (null: none)
var _data: WorldData
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var altar_lamp: OmniLight3D
var near_lamp: OmniLight3D  # a faint one the player carries, so that he is never lost in the dark
var lens: Lens3D
var _lens_layer: CanvasLayer
var _even: ColorRect  # MA's picture where its dots are no whole px of the window
var _over: MeshInstance3D
var _over_near: MeshInstance3D  # a new map's while it is blurred: the part of it over what stands nearer than the player
var _over_plain: Material
var _over_far: Material
var _floor_mat: ShaderMaterial
var _altar_lit: float = -1.0  # how much of the altar's light is there (0..1); below 0: not looked at yet
var _zone: Vector4 = Vector4.ZERO
var _altar_energy: float = 0.0
var _lamps: Dictionary[int, OmniLight3D] = {}  # by the flat light's instance id: it may be freed first
var _deeds: Dictionary[int, bool] = {}  # which of _lamps are no lamps: a boss's fire, what flies, what burns on the ground (light_on)
var _dimmed: Dictionary[int, int] = {}  # what flat lamps carried by someone lit (their item mask): here it is the 3D ones' work
var _smoke: Dictionary[Node2D, GPUParticles3D] = {}
var _leaves: GPUParticles3D
var _flies: GPUParticles3D
## The height of the ground under the player as the camera has it (units), smoothed: a step off a bank does not throw the whole picture.
var _high: float = 0.0
## PROVISIONAL (by eye): how fast it follows (1/s).
const HIGH_EASE: float = 10.0
var _signs_mat: ShaderMaterial  # signs.gdshader's: the warnings over what covers the ground
var _decked: int = 0  # of Ground3D.decks, those that have theirs
var _off: Vector2 = Vector2.INF  # from the player to the camera's middle, smoothed (the flat camera goes by whole px)
var _hour: float = -1.0
var _dark: float = 0.0  # what a cast has taken off the light now, and the sun's and the sky's without that
var _plain: Vector2 = Vector2.ZERO
## The surface's weather this frame, and the rain and the fog the light was last set for.
var _sky: Weather = Weather.new()
var _grey: float = 0.0
var _haze: float = 0.0
var _dawn: bool = false
var _mist: float = 0.0  # 1: the middle of the dawn, whose air is thick
var _layers: Dictionary[int, bool] = {}  # by instance id: one may be freed first
var _glints: Dictionary[int, bool] = {}  # CaveView's, that have the glow's mark
var _hung: Dictionary[int, RID] = {}  # unshaded parts of shaded things, by id: the canvas item each hangs on, among the signs
var _marks: Array[MeshInstance3D] = []  # the altar's lamps while a prayer shows them other than lit
var _waited: float = 0.0
var _wait_label: Label
var _curtain: CanvasLayer  # before the flat scene, which nobody is to see
var _dusk: ColorRect  # over the picture, under the HUD: a map comes out of the dark
var _ease_size: Vector2i = Vector2i.ZERO
var _ease_n: int = 0
var _ease_ms: float = 0.0
var _ease_gpu: float = 0.0
var _ease_card: float = 0.0  # as _ease_gpu, but whole
var _ease_late: int = 0  # how many times in a row it was late
var _ease_at: int = 0
static var _sharp: int = 0  # how many hold the window sharp (hold_sharp)


func _init(p_main: Main) -> void:
	name = &"View3D"
	main = p_main
	process_priority = 10  # after the players, the camera and SolidStage
	_curtain = CanvasLayer.new()
	_curtain.name = &"Curtain"
	_curtain.layer = CURTAIN_LAYER
	var dark: ColorRect = ColorRect.new()
	dark.color = Color.BLACK
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.add_child(dark)
	add_child(_curtain)


func _exit_tree() -> void:
	_stop(true)
	if live == null:
		_go_by(MapCam.OLD)  # he left while it waited
	TallSheet.forget()
	_forget(true)
	if _town_kept != null:
		_town_kept.free()
		_town_kept = null
	if _delve_kept != null:
		_delve_kept.free()
		_delve_kept = null
	if _ahead != null:
		_ahead.drop()
		_ahead = null


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if live == self and event.is_action_pressed(&"toggle_evening"):  # Lighting is hidden here and does not hear it
		world.lighting.set_evening(not world.lighting.evening_on)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	TallSheet.take_in()
	var now: GameWorld = main.current_world()
	var on: bool = now != null and now.data != null and main.player != null and is_instance_valid(main.player) \
		and main.player.get_parent() == now.entities
	if on and live == self and (world != now or _data != now.data or solids.stage != now.solids):
		_stop()  # another map, or another world was loaded
		Opening.at("3D: the one before put away")
	if on != (live == self):
		if on and _town_kept == null and not Town3D.is_read(now.data):
			_wait(now.data, delta)
			return
		if on:
			_start()
		else:
			_stop()
	_curtain.visible = live != self
	if live == self:
		_follow(delta)
		_ease()
		if _data.map_id == Config.MAP_SURFACE:
			_look_ahead()
		if town != null and town.unveil():
			_curtain.visible = true  # the dark stays until all of it is there
			_hush(delta)
		elif _dusk.visible:  # by short steps: the frame that builds a map is a long one
			_dusk.color.a = move_toward(_dusk.color.a, 0.0, minf(delta, 1.0 / 30.0) / DUSK_SEC)
			_dusk.visible = _dusk.color.a > 0.0


## The village of `data` comes from the disk, on another thread: the game goes on, the picture is dark. Who walks meanwhile does so by the keys of what he will see.
func _wait(data: WorldData, delta: float) -> void:
	_curtain.visible = true
	_go_by(MapCam.of(data))
	_ask_friends()
	_hush(delta)
	_say_waiting(delta)


## In a session anybody may come, as any class.
func _ask_friends() -> void:
	if MapCam.now.dotted and main.net != null and main.net.role != NetSession.Role.OFFLINE:
		TallSheet.ask(Config.CLASSES)


## The keys, the words and the window's layout are `look`'s.
static func _go_by(look: MapCam) -> void:
	if MapCam.now != look:
		MapCam.use(look)
		_lay_out()


## What the HUD says under the curtain is there to read afterwards.
func _hush(delta: float) -> void:
	if main.hud != null:
		main.hud.later(roundi(delta * 1000.0))


## Says so when it takes long.
func _say_waiting(delta: float) -> void:
	_waited += delta
	if _waited < WAIT_SEC or _wait_label != null:
		return
	_wait_label = MenuTheme.label("마을로 들어가는 중…", UiText.GOLD)
	_wait_label.theme = MenuTheme.get_theme()
	_wait_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wait_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wait_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_curtain.add_child(_wait_label)


# --- on and off --------------------------------------------------------------------------------------------------------------------------

## The shader `path`, which stays for as long as the game runs.
static func shader(path: String) -> Shader:
	if not _held.has(path):
		_held[path] = load(path) as Shader
	return _held[path] as Shader


## `m`, the first that is called `what`, stays: the next one set up like it finds its shader made.
static func hold(what: String, m: Material) -> void:
	if not _held.has(what):
		_held[what] = m


func _start() -> void:
	live = self
	_waited = 0.0
	if _wait_label != null:
		_wait_label.queue_free()
		_wait_label = null
	world = main.current_world()
	_data = world.data
	_forget(false)
	MapCam.use(MapCam.of(_data))  # before anything is built: all of it goes by this
	world.ground.run_wild(MapCam.now.dotted)
	world.stand_zone(MapCam.now.dotted)
	var dotted: bool = MapCam.now.dotted and world.data.map_id == Config.MAP_SURFACE
	world.builds.run_paved(dotted)
	world.fields.run_fine(dotted)
	world.village_floor.run_fine(dotted and world.ground.wild != null)
	Solids3D.dress()
	_lay_out()
	_take_steps()
	main.camera.follow()  # how much of the map it shows goes by it too
	ground = Ground3D.new()
	var below: bool = world.data.map_id != Config.MAP_SURFACE
	var village: int = Village.kind_of(world.data)
	var oak: bool = not below and Village.is_modelled(village)
	if oak:
		Solids3D.heights_into(ground, Vector2(Village.origin_of(world.data) * Config.TILE), village)
	elif not below and Town3D.is_drawn(village):
		var at: Rect2i = Village.rect(world.data)
		Village.layout(village).land.heights_into(ground, Rect2(at.position * Config.TILE, at.size * Config.TILE))
	_set_middle(Town3D.middle_of(world.data) if not below and Town3D.is_drawn(village) else Vector3.ZERO)
	flat = Flat3D.new()
	add_child(flat)
	flat.look_at_canvas(get_viewport().world_2d)
	var above: int = Village.kind_of(main.worlds[Config.MAP_SURFACE].data) if main.worlds.has(Config.MAP_SURFACE) else village
	Solids3D.crown(above)
	if main.worlds.has(Config.MAP_SURFACE) and not Town3D.is_drawn(above):
		Town3D.let_go()
	solids = Solids3D.new()
	add_child(solids)
	solids.setup(world.solids, ground)
	debris = Debris3D.new()
	debris.ground = ground
	add_child(debris)
	debris.ready_all()
	solids.follow(0.0)
	walls = Walls3D.new()
	add_child(walls)
	walls.setup(world.builds, ground)
	Opening.at("3D: ground, solids, walls")
	cards = Cards3D.new()
	cards.data = _data
	add_child(cards)
	ghost = Ghost3D.new()
	add_child(ghost)
	ghost.setup(ground, main.build_ghost, main.ghost)
	if MapCam.now.dotted:
		aim_mark = AimMark3D.new()
		add_child(aim_mark)
		aim_mark.setup(ground)
		burning = BurningGround3D.new()
		add_child(burning)
		burning.setup(world.data, ground)
		our_rings = OurRings3D.new()
		add_child(our_rings)
		our_rings.setup(world.data, ground)
		pools = Pools3D.new()
		add_child(pools)
		pools.setup(ground, world.data.map_id == Config.MAP_SURFACE)
		lava = Lava3D.new()
		add_child(lava)
		lava.setup(world.data, ground, world.lava_view)
		prints = Prints3D.new()
		add_child(prints)
	if below and _caves_kept.has(_data.map_id):
		cave = _caves_kept[_data.map_id]
		_caves_kept.erase(_data.map_id)
	_floor_mat = cave.drawn if cave != null else ShaderMaterial.new()
	_build_floor(oak, below)
	Opening.at("3D: cards, floor")
	if below:
		delve = _kept_delve() if Deep3D.is_drawn(world.data) else null
		if delve != null:
			cave = delve
		elif cave != null:
			add_child(cave)
			cave.come()
		else:
			cave = Cave3D.new()
			add_child(cave)
			cave.setup(world.cave, _floor_mat)
		if delve != null:
			if lava != null and DeepLook.melts(world.data):
				lava.lies_in(delve.shores(), Vector2(world.data.size))
			delve.lay(flat)  # its damp places and its dust are its own: no Drips3D, no Relics3D
		else:
			relics = Relics3D.new()
			add_child(relics)
			drips = Drips3D.new()
			add_child(drips)
			var lair: BossFight = world.data.boss_fight
			drips.setup(world, lair.room.room if lair != null and lair.room != null else Rect2i())
			relics.setup(world.decor, _floor_mat)
		Opening.at("3D: the dungeon")
		crumbs = Crumbs3D.new()
		add_child(crumbs)
		crumbs.setup(world.data, ground)
	else:
		_build_wood()
	if MapCam.now.dotted and delve == null:
		warn = DeepWarn.new()
		add_child(warn)
		warn.over(ground)
		DeepWarn.tells = true
	solids.players = cards.players
	solids.foes = cards.foes_at
	var d: WorldData = world.data
	solids.burnt = func(foot: Vector2) -> bool: return d.get_value(WorldData.Layer.PLACEABLE, Vector2i(((foot - Vector2(0.0, 1.0)) / Config.TILE).floor())) == WorldData.PLACEABLE_BURNT
	cards.cave = cave
	cards.deep = delve
	cards.setup(world.entities, ground, solids)
	Opening.at("3D: wood, cards set up")
	if below and MapCam.now.share > 0.0:
		BossFightView.up_of = cards.up_of
	if not below and Town3D.is_drawn(village):
		town = _kept_town()
		town.lay(ground, flat, world.builds, world.fields)
		ghost.town = town
		cards.town = town
		var yard: VillageView = world.village
		yard.tales_held.assign([&"farmer"] if town.scarecrow == null else [])
		town.scarecrow_new = func() -> bool: return is_instance_valid(yard) and yard.tale_things.has(&"farmer")
		solids.aside = func(e: SolidStage.Seen) -> bool: return town.altar_here and world.altar != null and world.altar.holds(e) or town.tower != null and Tower3D.holds(e)
	Opening.at("3D: village")
	if not below:
		decor = _decor_kept
		_decor_kept = null
		if decor == null:
			decor = Decor3D.new()
			decor.setup(world.decor, ground, cards)
		else:
			decor.come(ground)
		add_child(decor)
		weather = Weather3D.new()
		add_child(weather)
	Opening.at("3D: grass, weather")
	rite = Rite3D.new()
	add_child(rite)
	rite.setup(world.purify_view, ground)
	rite.ready_all()
	raised = Raise3D.new()
	add_child(raised)
	raised.setup(ground, rite)
	more_ring = MoreRing3D.new()
	add_child(more_ring)
	more_ring.setup(ground)
	glints = Glints3D.new()
	add_child(glints)
	glints.setup(ground, func() -> float: return _hour)
	stuck = Stuck3D.new()
	add_child(stuck)
	stuck.setup(world.data, ground)
	stuck.debris = debris
	flames = Flames3D.new()
	add_child(flames)
	splash = Splash3D.new()
	add_child(splash)
	for kind: int in Burst3D.OF:
		for i: int in Burst3D.OF[kind].size():
			bursts.append(Burst3D.new(kind, i))
			bursts[-1].debris = debris
			add_child(bursts[-1])
	casts = Casts3D.new()
	add_child(casts)
	casts.setup(ground)
	grows = Grows3D.new()
	if MapCam.now.dotted:
		pour = Pour3D.new()
		add_child(pour)
		pour.setup(ground)
	takes = Takes3D.new()
	add_child(takes)
	takes.setup(ground, func() -> float: return _hour)
	snare = Snare3D.new()
	add_child(snare)
	snare.setup(ground)
	ward = Ward3D.new()
	add_child(ward)
	ward.setup(ground)
	if not below:
		star = Star3D.new()
		add_child(star)
		star.setup(ground, rite)
		road = Road3D.new()
		add_child(road)
		road.setup(ground)
		feast = Feast3D.new()
		add_child(feast)
		feast.setup(ground, rite)
		fireflies = Fireflies3D.new()
		add_child(fireflies)
		fireflies.setup(ground)
		wild = Wild3D.new()
		add_child(wild)
		wild.setup(world.data, ground)
	Opening.at("3D: rite to wild")
	fall = Fall3D.new()
	add_child(fall)
	fall.setup(rite)
	_build_lights()
	_build_air()
	Opening.at("3D: lights, air")
	cam = Camera3D.new()
	cam.fov = MapCam.now.fov
	cam.near = 4.0
	cam.far = 160.0
	add_child(cam)
	cam.make_current()
	hold_sharp()  # the 3D picture at the window's own size, the HUD as before; first, for the lens measures it
	_lens_layer = CanvasLayer.new()
	_lens_layer.layer = -2  # over the 3D picture, under what is said and the HUD
	add_child(_lens_layer)
	_even = ColorRect.new()
	_even.material = ShaderMaterial.new()
	(_even.material as ShaderMaterial).shader = shader("res://view3d/even.gdshader")
	_even.set_anchors_preset(Control.PRESET_FULL_RECT)
	_even.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_even.visible = false  # (_on_dots)
	_lens_layer.add_child(_even)
	if not get_viewport().size_changed.is_connected(_smooth):
		get_viewport().size_changed.connect(_smooth)
	lens = Lens3D.new()
	_lens_layer.add_child(lens)
	if delve != null:
		_lens_layer.add_child(DeepLook.corners())
	_dusk = ColorRect.new()
	_dusk.color = Color.BLACK
	_dusk.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dusk.visible = CliOptions.current().screenshot.is_empty()  # as _ease(): a screenshot is of the whole picture
	_lens_layer.add_child(_dusk)
	if town != null:
		town.finish(_lens_layer, env)
	cards.speech = CanvasLayer.new()
	cards.speech.layer = -1
	cards.voice = Node2D.new()
	cards.speech.add_child(cards.voice)
	add_child(cards.speech)
	_ask_friends()
	get_viewport().canvas_cull_mask &= ~(Flat3D.WORLD | Flat3D.ABOVE | Flat3D.SIGNS)
	world.lighting.visible = false
	_off = Vector2.INF
	_hour = -1.0
	_dark = 0.0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_ease_begin()
	_set_low()
	Opening.at("3D: camera, lens, village finished")
	add_child(Ready3D.new())  # last: the light picture, where it was picked, has thrown away what was ready by now
	Opening.at("3D: what a fight will draw")


## Lets go of what was kept of a map that is not there any more (another world was loaded), or of everything.
func _forget(all: bool) -> void:
	for id: int in _caves_kept.keys():
		var c: Cave3D = _caves_kept[id]
		if all or not main.worlds.has(id) or main.worlds[id].cave != c.cave or main.worlds[id].data != c.data:
			c.leave()
			c.free()
			_caves_kept.erase(id)
	if _decor_kept != null and (all or not main.worlds.has(Config.MAP_SURFACE) or not _decor_kept.is_of(main.worlds[Config.MAP_SURFACE])):
		_decor_kept.leave()
		_decor_kept.free()
		_decor_kept = null


## The village of the world that is shown: the one from before, if it lies in the same place.
func _kept_town() -> Town3D:
	var t: Town3D = _town_kept
	_town_kept = null
	if t != null and not t.take(world.data):
		t.free()
		t = null
	if t == null:
		t = Town3D.new()
		t.setup(world.data)
	add_child(t)
	t.come()
	return t


## Has the wide dungeon he walks to built before he is there.
func _look_ahead() -> void:
	if _ahead != null:
		var made: Deep3D = _ahead.follow()
		if made != null:
			_keep_delve(made)
	elif Engine.get_process_frames() % AHEAD_FRAMES == 0:
		var to: WorldData = DeepAhead.due(_data, main.worlds, main.player.position, main.net != null and main.net.role == NetSession.Role.CLIENT)
		if to != null and (_delve_kept == null or not _delve_kept.is_of(to)):
			_ahead = DeepAhead.new(to)


func _keep_delve(made: Deep3D) -> void:
	_ahead = null
	if _delve_kept != null:
		_delve_kept.free()
	_delve_kept = made


## The wide dungeon `world` is: the one shown last, the one built ahead, or a new one.
func _kept_delve() -> Deep3D:
	if _ahead != null:
		if _delve_kept == null or not _delve_kept.is_of(world.data):
			_keep_delve(_ahead.finish())
		else:
			_ahead.drop()
			_ahead = null
	var d: Deep3D = _delve_kept
	_delve_kept = null
	if d != null and not d.take(world.cave):
		d.free()
		d = null
	if d != null:
		add_child(d)
		return d
	d = Deep3D.new()
	add_child(d)
	d.setup(world.cave, _floor_mat)
	return d


## Which place of the map lies in the middle of the 3D world: its corner, or in the river village the altar, for whose shaders every place is told from there.
## All that is drawn is a child of this node and goes by places from the map's corner; only a ray and `hero` are the world's own.
func _set_middle(at: Vector3) -> void:
	position = -at
	RenderingServer.global_shader_parameter_set(&"flat_origin", Ground3D.px_of(at))


## The window drawn at its own size while anything holds it so (this view, TitleBack), in the project's 480x270 when none does. Counted, for one
## may go after the next has come (a guest's JoinCover is freed once the game it covered is drawn).
static func hold_sharp() -> void:
	_sharp += 1
	_show_sharp()


static func let_sharp_go() -> void:
	_sharp -= 1
	_show_sharp()


static func _show_sharp() -> void:
	(Engine.get_main_loop() as SceneTree).root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if _sharp > 0 else Window.CONTENT_SCALE_MODE_VIEWPORT


static func _lay_out() -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	MapCam.window = root.size
	root.content_scale_size = MapCam.now.screen()


## `for_good`: this view goes too, and nothing is kept.
func _stop(for_good: bool = false) -> void:
	if live != self:
		return
	if _is_new():
		_eased_on[_place()] = eased
	live = null
	if town != null and not for_good:
		remove_child(town)
		_town_kept = town
	let_sharp_go()
	cards.leave()
	walls.leave()
	ghost.leave()
	rite.leave()
	if decor != null:
		decor.leave()
		if not for_good:
			remove_child(decor)
			_decor_kept = decor
	if delve != null and not for_good and delve.at_rest():
		remove_child(delve)
		_delve_kept = delve
	if cave != null and delve == null and not for_good:
		cave.rest()
		remove_child(cave)
		_caves_kept[_data.map_id] = cave
	elif cave != null:
		cave.leave()
	if relics != null:
		relics.leave()
	for id: int in _glints:
		var g: Sprite2D = instance_from_id(id) as Sprite2D
		if g != null and g.material != null:
			RenderingServer.canvas_item_set_material(g.get_canvas_item(), g.material.get_rid())
	_glints.clear()
	for id: int in _dimmed:
		var l: PointLight2D = instance_from_id(id) as PointLight2D
		if l != null:
			l.range_item_cull_mask = _dimmed[id]
	_dimmed.clear()
	for id: int in _hung:
		var part: Node2D = instance_from_id(id) as Node2D
		if part != null and part.get_parent() is CanvasItem:
			RenderingServer.canvas_item_set_parent(part.get_canvas_item(), (part.get_parent() as CanvasItem).get_canvas_item())
		RenderingServer.free_rid(_hung[id])
	_hung.clear()
	for id: int in _layers:
		var item: CanvasItem = instance_from_id(id) as CanvasItem
		if item != null:
			item.visibility_layer = 1
	_layers.clear()
	if is_instance_valid(world):
		world.lighting.visible = true
	for w: GameWorld in main.worlds.values() if for_good else [] as Array[GameWorld]:
		w.ground.run_wild(false)  # else it stays on the land above while he is below
		w.stand_zone(false)
		if w.builds != null:  # a guest's map he has not been to has none yet
			w.builds.run_paved(false)
		if w.fields != null:
			w.fields.run_fine(false)
		if w.village_floor != null:
			w.village_floor.run_fine(false)
	if is_inside_tree():
		get_viewport().scaling_3d_scale = 1.0
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		get_viewport().canvas_cull_mask |= Flat3D.WORLD | Flat3D.ABOVE | Flat3D.SIGNS
	BossFightView.up_of = Callable()
	RenderingServer.global_shader_parameter_set(&"hero", Vector3(0, -1000, 0))
	RenderingServer.global_shader_parameter_set(&"past_roof", 0.0)
	if for_good:
		set_kinds()
	MapCam.use(MapCam.OLD)
	_lay_out()
	_set_middle(Vector3.ZERO)
	_lamps.clear()
	_deeds.clear()
	_altar_lit = -1.0
	_smoke.clear()
	_marks.clear()
	for n: Node in get_children():
		if n != _curtain:
			n.queue_free()
	flat = null
	solids = null
	debris = null
	rite = null
	raised = null
	more_ring = null
	fall = null
	glints = null
	stuck = null
	flames = null
	splash = null
	bursts.clear()
	takes = null
	pour = null
	grows = null
	casts = null
	cards = null
	walls = null
	ghost = null
	if warn != null:
		DeepWarn.tells = false
	warn = null
	aim_mark = null
	burning = null
	our_rings = null
	pools = null
	lava = null
	prints = null
	cave = null
	delve = null
	relics = null
	drips = null
	crumbs = null
	ice = null
	decor = null
	weather = null
	star = null
	ward = null
	snare = null
	shower.clear()
	feast = null
	wild = null
	town = null


## The steps of the map that is shown.
static func scales() -> PackedFloat32Array:
	return NEW_SCALES if _is_new() else EASE_SCALES


static func _is_new() -> bool:
	return MapCam.now.share > 0.0 and not CliOptions.current().bench_without.has("steps")


static func last_step() -> int:
	return DOT_LARGER if MapCam.now.dotted else scales().size() - 1


## Whose steps are kept apart: a camera's, and where one looks at every map, those of the dungeons (they are lighter) from the surface's.
static func _place() -> MapCam:
	return MapCam.CAVE if MapCam.now.dotted and live != null and live._data.map_id != Config.MAP_SURFACE else MapCam.now


## A map begins on its own steps: an old one where the last old one was, a new one where it was itself, or a step over the other's.
static func _take_steps() -> void:
	var fresh: bool = _is_new()
	var dotted: bool = MapCam.now.dotted
	if dotted != _eased_dots:
		_eased_on.clear()
	if fresh != _eased_new or dotted != _eased_dots:
		eased = 0
		eased_when.clear()
	if fresh:
		var had: int = _eased_on.get(_place(), 0 if dotted else maxi(eased - 1, 0))
		eased = mini(had, last_step())
	_eased_new = fresh
	_eased_dots = dotted


## Whether the picture is the cheap one: picked, or come down to.
static func cheap() -> bool:
	return low or eased >= (DOT_CHEAP if MapCam.now.dotted else scales().size() - 1)


## Whether a new map is without its blur: in whole dots (MapCam.dotted) always, for it would lie between them.
static func bare() -> bool:
	return cheap() or MapCam.now.dotted or _is_new() and eased >= NEW_BARE


## Whether what is painted with half the picture's dots is cut finer (halves.gdshaderinc): the first thing to go where that is too much, for it is the least seen.
static func cuts_dots() -> bool:
	return MapCam.now.dotted and not low and eased < DOT_PLAIN and not CliOptions.current().bench_without.has("halves")


## How the picture is drawn: as it is meant to be, or cheap.
func _set_low() -> void:
	var dotted: bool = MapCam.now.dotted
	MapCam.larger = MapCam.LARGER if dotted and (low or eased >= DOT_LARGER) else 1.0
	if not dotted:  # (_on_dots)
		get_viewport().scaling_3d_scale = (NEW_LOW if _is_new() else LOW_SCALE) if low else scales()[eased]
	var whole: bool = not low and eased < (DOT_PLAIN if dotted else EASE_PLAIN)
	env.ssao_enabled = whole and delve == null
	RenderingServer.global_shader_parameter_set(&"dots_cut", cuts_dots())
	env.glow_enabled = not cheap() and (town == null or town.glows())
	lens.visible = not cheap() and not MapCam.now.dotted and town == null and delve == null
	if delve != null:
		cam.attributes = null if bare() else DeepLook.blur()
	altar_lamp.shadow_enabled = whole and town == null
	if MapCam.now.share > 0.0:
		set_ways()
	else:
		set_kinds()
	if town != null:
		env.ssao_enabled = false
		town.set_cheap(bare(), cam)


## The engine's ways (set_kinds) by the step; without `shade` or `blur` that one is as the project has it (BenchTown weighs them).
static func set_ways(shade: bool = true, blur: bool = true) -> void:
	var without: PackedStringArray = CliOptions.current().bench_without
	shade = shade and not without.has("shade")
	blur = blur and not without.has("blur")
	set_kinds(shade and plain_shade(), blur, blur and _is_new() and eased >= NEW_PLAIN_BLUR)


## Whether the sun's shadows on a new map have a plain edge: where the light picture was picked, and in the straight look on the later steps. Not on those of the
## turned one: there it saved nothing to speak of (the Surface on 12-31: 0.02 of 8 ms), and the change has every 3D pipeline made again (_tell_edge), in a fight too.
static func plain_shade() -> bool:
	return _is_new() and (low or not MapCam.now.dotted and eased >= NEW_PLAIN_SHADE)


static var _edge: int = -1  # the quality of the sun's shadows the engine has (_tell_edge); -1: the project's, for it was told none yet
static var edges_told: int = 0  # so often it was told one


## Each time the engine is told this, the same as it has or not, it throws away all the 3D pipelines it has made, and makes them again for the next picture: up
## to 200 of them on the desktop, some tens of ms, each time somebody went down into a dungeon or came up. So only what is new to it: between two maps nothing, but where one of them has an edge
## of its own (plain_shade: in the straight look their steps differ).
static func _tell_edge(edge: RenderingServer.ShadowQuality) -> void:
	var has: int = _edge
	if has < 0:
		has = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality")
	if edge == has:
		return
	_edge = edge
	edges_told += 1
	RenderingServer.directional_soft_shadow_filter_set_quality(edge)


## The engine's ways with the sun's shadows and its own blur, that hold for all it draws: only the new maps have this blur, so it is the quickest there, which is not
## to be told from the next one (no dot in a thousand differs by more than 8 of 255); `box`: its shape. Without a word: as the project has them.
static func set_kinds(plain_shade: bool = false, quick_blur: bool = false, box: bool = false) -> void:
	var soft: RenderingServer.ShadowQuality = ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality")
	var blur: RenderingServer.DOFBlurQuality = ProjectSettings.get_setting("rendering/camera/depth_of_field/depth_of_field_bokeh_quality")
	var shape: RenderingServer.DOFBokehShape = ProjectSettings.get_setting("rendering/camera/depth_of_field/depth_of_field_bokeh_shape")
	var jitter: bool = ProjectSettings.get_setting("rendering/camera/depth_of_field/depth_of_field_use_jitter")
	_tell_edge(RenderingServer.SHADOW_QUALITY_HARD if plain_shade else soft)
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_VERY_LOW if quick_blur else blur, jitter)
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(RenderingServer.DOF_BOKEH_BOX if box else shape)


## The step after `step` for frames `ms` apart on average with the graphics card busy `gpu_ms` of it, where `due` ms are wanted.
static func eased_to(step: int, ms: float, gpu_ms: float, due: float) -> int:
	var full: bool = gpu_ms > due * EASE_FULL and ms > due * EASE_OVER
	if gpu_ms < EASE_GPU_MS or ms < due * EASE_LATE and not full:
		return step
	return mini(step + (2 if ms > due * EASE_FAR and not _is_new() else 1), last_step())


## A new map's step for a card that takes `card_ms` on step `step`, where `due` are wanted.
static func step_for(step: int, card_ms: float, due: float) -> int:
	if MapCam.now.dotted:
		return mini(step + 2, last_step())
	var to: int = step
	while to < NEW_BARE - 1 and card_ms * (NEW_FIXED + (1.0 - NEW_FIXED) * pow(NEW_SCALES[to] / NEW_SCALES[step], 2.0)) > due * NEW_FILL:
		to += 1
	return maxi(to, mini(step + 1, NEW_SCALES.size() - 1))


func _ease_begin() -> void:
	_ease_n = -EASE_SKIP
	_ease_ms = 0.0
	_ease_gpu = 0.0
	_ease_card = 0.0
	_ease_late = 0
	_ease_at = Time.get_ticks_usec()


## Once a frame: sees whether the picture is too much for the machine. Not for a screenshot or a film, which are always whole, nor while another
## window has the machine (a measuring run counts all the same).
func _ease() -> void:
	var size: Vector2i = get_window().size
	if size != _ease_size:
		if (_ease_size != Vector2i.ZERO or _eased_in != size) and eased > 0:
			eased = 0
			eased_when.clear()
			_set_low()
		if _ease_size != Vector2i.ZERO or _eased_in != size:
			_eased_on.clear()
		_ease_size = size
		_eased_in = size
		_ease_begin()
	var now: int = Time.get_ticks_usec()
	var ms: float = (now - _ease_at) / 1000.0
	_ease_at = now
	var flags: CliOptions = CliOptions.current()
	if not flags.screenshot.is_empty() or not Engine.get_write_movie_path().is_empty():
		return
	if get_window().mode == Window.MODE_MINIMIZED or flags.bench.is_empty() and not get_window().has_focus():
		_ease_begin()
		return
	var hz: float = DisplayServer.screen_get_refresh_rate()
	var fps: float = minf(hz, 60.0) if hz > 0.0 else 60.0
	if Engine.max_fps > 0:
		fps = minf(fps, Engine.max_fps)
	_ease_frame(ms, RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()), 1000.0 / fps)


## A frame `ms` after the one before, the graphics card busy `gpu_ms` of it, where `due` ms are wanted: comes down a step when they have
## been late for EASE_TIMES * EASE_FRAMES frames. Never up by itself: it would go back and forth.
func _ease_frame(ms: float, gpu_ms: float, due: float) -> void:
	if low or held or eased >= last_step():
		return
	_ease_n += 1
	if _ease_n <= 0:
		return
	_ease_ms += minf(ms, due * EASE_MOST)
	_ease_gpu += minf(gpu_ms, due)  # a full frame at most: a hitch of the card is not a card that is full
	_ease_card += minf(gpu_ms, NEW_HITCH_MS)
	var far: bool = _ease_n == NEW_FRAMES and _is_new() and minf(_ease_ms, _ease_card) > _ease_n * due * EASE_FAR
	if _ease_n < EASE_FRAMES and not far:
		return
	var mean: float = _ease_ms / _ease_n
	var gpu: float = _ease_gpu / _ease_n
	var step: int = eased_to(eased, mean, gpu, due)
	if far or _is_new() and step > eased and mean > due * EASE_FAR:
		step = step_for(eased, _ease_card / _ease_n, due)
	if MapCam.now.dotted and delve != null and eased < DOT_PLAIN and step == DOT_PLAIN:
		step = DOT_CHEAP
	_ease_n = 0
	_ease_ms = 0.0
	_ease_gpu = 0.0
	_ease_card = 0.0
	_ease_late = _ease_late + 1 if step != eased else 0
	if _ease_late < (NEW_TIMES if far else EASE_TIMES):
		return
	eased = step
	eased_when.append([Time.get_ticks_msec(), step, mean, gpu])
	_set_low()
	if MapCam.now.dotted:
		MapCam.fit(_whole_picture())
	print("EVENSONG_VIEW3D eased step=%d of %d scale=%.2f ms=%.1f gpu=%.1f window=%dx%d" % [step, last_step(), 1.0 / MapCam.dot_px if MapCam.now.dotted else get_viewport().scaling_3d_scale, mean, gpu, get_window().size.x,
		get_window().size.y])
	_ease_begin()


## Which picture each part of the world is in: what lies under the entities, what lies over them, or neither (it is 3D, or light).
func _sort_layers() -> void:
	_put(world, Flat3D.WORLD)
	var line: int = world.entities.get_index()
	for n: Node in world.get_children():
		var c: CanvasItem = n as CanvasItem
		if c == null:
			continue
		var layer: int = Flat3D.UNDER if c.get_index() < line else Flat3D.ABOVE
		if c is DebugOverlay and MapCam.now.share > 0.0:
			layer = Flat3D.SIGNS  # lines on the ground: there the upper picture does not lie on it
		if c == world.entities or c == world.lighting or delve != null and (c == world.cave or c == world.decor):
			layer = Flat3D.NOWHERE
		elif c.name == &"SkillGround":  # its children are signs, but for the pools and burnt stones that lie in the light like the floor
			layer = Flat3D.WORLD
			for part: Node in c.get_children():
				if part is CanvasItem:
					_put(part as CanvasItem, Flat3D.UNDER if part.name.begins_with("HereticKindsGroundLit") else Flat3D.SIGNS)
		elif layer == Flat3D.UNDER and (_signs_of.has(c.name) or _unshaded(c)):
			layer = Flat3D.SIGNS
		_put(c, layer)
	if world.purify_view != null:
		_hang(world.purify_view.glow)
	if world.dust_view != null:
		_hang(world.dust_view.stars)
	if Engine.get_process_frames() % 600 == 0:
		for d: Dictionary in [_glints, _dimmed, _layers] as Array[Dictionary]:
			for id: int in d.keys():
				if not is_instance_id_valid(id):
					d.erase(id)
	if world.cave != null:
		for g: Sprite2D in world.cave.glints:
			if not _glints.has(g.get_instance_id()):
				_glints[g.get_instance_id()] = true
				RenderingServer.canvas_item_set_material(g.get_canvas_item(), Cards3D.glow_mark().get_rid())
	_put(world.builds.walls_part(), Flat3D.NOWHERE)
	for n: Node in main.get_children():
		if n is Feel:
			_put(n as Feel, Flat3D.ABOVE)
			(n as Feel).up_of = cards.up_of
			(n as Feel).glow = glints.flash
			(n as Feel).healed = debris.mend


## Among the signs, while what it is a part of stays where it is.
func _hang(part: Node2D) -> void:
	if part == null or _hung.has(part.get_instance_id()):
		return
	var on: RID = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(on, part.get_canvas())
	RenderingServer.canvas_item_set_visibility_layer(on, Flat3D.SIGNS)
	RenderingServer.canvas_item_set_default_texture_filter(on, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	RenderingServer.canvas_item_set_parent(part.get_canvas_item(), on)
	_hung[part.get_instance_id()] = on


static func _unshaded(c: CanvasItem) -> bool:
	var m: CanvasItemMaterial = c.material as CanvasItemMaterial
	return m != null and m.light_mode == CanvasItemMaterial.LIGHT_MODE_UNSHADED


func _put(c: CanvasItem, layer: int) -> void:
	if c.visibility_layer != layer:
		c.visibility_layer = layer
		_layers[c.get_instance_id()] = true


# --- what is built once ------------------------------------------------------------------------------------------------------------------

func _build_floor(oak: bool, below: bool) -> void:
	_floor_mat.shader = shader("res://view3d/ground.gdshader")
	_floor_mat.set_shader_parameter(&"flat_view", flat.under.get_texture())
	flat.lend_signs(_floor_mat)
	_floor_mat.set_shader_parameter(&"cave", 1.0 if below else 0.0)
	_floor_mat.set_shader_parameter(&"veins", 1.0 if Config.look_of(world.data.map_id) == Config.MAP_DUNGEON2 else 0.0 if below else ASH_VEINS)
	if below:
		_floor_mat.set_shader_parameter(&"rock", load(Cave3D.STONE_PNG[Config.look_of(world.data.map_id)]) as Texture2D)
	else:
		flat.lend_ash(_floor_mat, world.builds, world.fields)
	_floor_mat.set_shader_parameter(&"meadow", load(TilesetBuilder.MACRO_PATH) as Texture2D)
	var bare: bool = not below and world.ground.wild != null  # the flat picture has no meadow then
	_floor_mat.set_shader_parameter(&"meadow_fine", bare)
	_floor_mat.set_shader_parameter(&"meadow_dots", load(Flat3D.MEADOW_DOTS) as Texture2D if bare else null)
	_floor_mat.set_shader_parameter(&"flat_size", Vector2(Flat3D.SIZE))
	_signs_mat = ShaderMaterial.new()
	_signs_mat.shader = shader("res://view3d/signs.gdshader")
	flat.lend_signs(_signs_mat)
	_signs_mat.render_priority = 1  # over the water, which one looks through
	_decked = 0
	var map: Rect2i = Rect2i(world.map_rect_px())
	_floor_mat.set_shader_parameter(&"map_size", Vector2(map.size))
	var fine: Rect2i = Rect2i()
	if oak:
		var grown: int = ceili(Ground3D.FADE_PX / 32.0) * 32
		var at: Vector2i = Village.origin_of(world.data) * Config.TILE
		var from: Vector2i = Vector2i((Vector2(at) / 32.0).floor()) * 32 - Vector2i(grown, grown)
		var to: Vector2i = Vector2i((Vector2(at + Village.layout_of(world.data).size * Config.TILE) / 32.0).ceil()) * 32 + Vector2i(grown, grown)
		fine = Rect2i(from, to - from)
	if below and Deep3D.is_drawn(world.data):
		pass  # it has its own floor
	elif below:
		for m: ArrayMesh in _floor_of([[map, 16, Rect2i(), 256]]):
			_mesh(m)
	elif Town3D.is_drawn(Village.kind_of(world.data)):  # the village has its own land; the open land's runs under its rim
		var r: Rect2i = Village.rect(world.data)
		for m: ArrayMesh in _floor_of([[map.grow(1024), 32, Rect2i(r.position * Config.TILE, r.size * Config.TILE), 512]]):
			_mesh(m).position.y = -Town3D.OVER
	else:
		for m: ArrayMesh in _floor_of([[map.grow(1024), 32, fine, 512], [fine, 4, Rect2i(), 256]]):
			_mesh(m)
	if oak:
		var pond: MeshInstance3D = MeshInstance3D.new()
		var q: PlaneMesh = PlaneMesh.new()
		var wet: Rect2 = Rect2(Vector2(Village.layout_of(world.data).water[0]), Vector2.ONE)
		for c: Vector2i in Village.layout_of(world.data).water:
			wet = wet.merge(Rect2(Vector2(c), Vector2.ONE))
		q.size = Vector2(wet.size.x, wet.size.y / Ground3D.A) + Vector2.ONE * 2.0 * POND_RIM
		pond.mesh = q
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = shader("res://view3d/water.gdshader")
		pond.material_override = m
		var p: Vector2 = Vector2(Village.origin_of(world.data) * Config.TILE) + wet.get_center() * Config.TILE
		pond.position = Vector3(p.x * Ground3D.PX, POND_Y, p.y / Ground3D.A * Ground3D.PX)
		pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pond)
		_sign_sheet(Rect2(p - q.size * Vector2(0.5, 0.5 * Ground3D.A) / Ground3D.PX, q.size * Vector2(1.0, Ground3D.A) / Ground3D.PX), Ground3D.ICE_TOP)
		ice = Ice3D.new()
		add_child(ice)
		ice.setup(ground, world.dust_view)
	_over = MeshInstance3D.new()
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2(Flat3D.SIZE.x, Flat3D.SIZE.y / MapCam.now.page) * Ground3D.PX
	_over.mesh = sheet
	_over.material_override = _over_mat("over", 20)
	_over.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_over)
	_over_near = null
	if MapCam.now.share > 0.0:
		_over_plain = _over.material_override
		_over_far = _over_mat("over_far", 20)
		_over_near = MeshInstance3D.new()
		_over_near.mesh = sheet
		_over_near.material_override = _over_mat("over_near", 21)
		_over_near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_over_near.visible = false
		_over.add_child(_over_near)


func _over_mat(how: String, order: int) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = shader("res://view3d/%s.gdshader" % how)
	m.set_shader_parameter(&"view", flat.above.get_texture())
	m.render_priority = order + (6 if MapCam.now.dotted else 0)  # there after the marks on the ground (AimMark3D.TURN) and Ghost3D
	return m


## The signs over `r` (world px), whose top lies `high` (units): the floor under it has them too, where nobody sees them.
func _sign_sheet(r: Rect2, high: float) -> void:
	var s: MeshInstance3D = MeshInstance3D.new()
	var q: PlaneMesh = PlaneMesh.new()
	q.size = Vector2(r.size.x, r.size.y / Ground3D.A) * Ground3D.PX
	s.mesh = q
	s.material_override = _signs_mat
	s.position = Vector3(r.get_center().x * Ground3D.PX, high + 0.01, r.get_center().y / Ground3D.A * Ground3D.PX)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(s)


## The floor's meshes, kept for the next time its map is shown (they take a while, and only a new world changes them). In squares, as the Mobile
## renderer gives a mesh the light of eight lamps at most. `parts`: a rect, how fine it is, the hole in it, how wide the squares are.
func _floor_of(parts: Array[Array]) -> Array[ArrayMesh]:
	var key: Array = [parts, ground.origin, Village.kind_of(world.data), Ground3D.A]  # the two growing villages lie alike, their hills do not
	if not _floors.has(_data.map_id) or _floors[_data.map_id][0] != key:
		var made: Array[ArrayMesh] = []
		for part: Array in parts:
			var r: Rect2i = part[0]
			var d: int = part[1]
			var hole: Rect2i = part[2]
			var side: int = part[3]
			for y: int in range(r.position.y, r.end.y, side):
				for x: int in range(r.position.x, r.end.x, side):
					var m: ArrayMesh = ground.floor_mesh(Rect2i(x, y, side, side).intersection(r), d, hole)
					if m != null and m.get_surface_count() > 0:
						made.append(m)
		_floors[_data.map_id] = [key, made]
	return _floors[_data.map_id][1]


func _mesh(m: ArrayMesh) -> MeshInstance3D:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = m
	n.material_override = _floor_mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n


## Trees past the map's edge, where the camera sees over it: only a picture, nobody gets there.
func _build_wood() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = world.data.world_seed
	var map: Rect2 = world.map_rect_px()
	if MapCam.now.turns != 0:
		var half: Vector2 = map.size / 2.0 + Vector2.ONE * TURNED_WOOD_OUT.y
		for i: int in TURNED_WOOD:
			var way: Vector2 = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][i % 4]
			var tree: int = rng.randi_range(0, 9)
			var from: float = TURNED_WOOD_OUT.x
			if MapCam.now.in_picture(way).y > 0.0:
				from = maxf(from, _hides(tree, way))
			var out: float = from + rng.randf() * rng.randf() * (TURNED_WOOD_OUT.y - from)
			_plant(map.get_center() + way * (map.size / 2.0 + Vector2.ONE * out) + way.orthogonal() * half * rng.randf_range(-1.0, 1.0), tree)
		return
	for i: int in EDGE_WOOD:
		var out: float = 12.0 + rng.randf() * rng.randf() * 330.0
		var p: Vector2 = Vector2(rng.randf_range(map.position.x - 300.0, map.end.x + 300.0), map.position.y - out * Ground3D.per_px())
		if i % 5 == 1:
			p = Vector2(map.position.x - out, rng.randf_range(map.position.y, map.end.y))
		elif i % 5 == 2:
			p = Vector2(map.end.x + out, rng.randf_range(map.position.y, map.end.y))
		_plant(p, rng.randi_range(0, 9))


## So far (px) from its foot toward the map's middle a tree on the side `way` hides the ground (MA: told of once).
static func _hides(tree: int, way: Vector2) -> float:
	var key: String = "%s %d %s" % [Solids3D.crowned, tree, way]
	if not _hidden.has(key):
		var down: Vector3 = MapCam.now.turned(Vector3.BACK) / tan(MapCam.now.angle)
		var most: float = 0.0
		var points: PackedVector3Array = Solids3D.mesh(StringName("tree_%d" % tree)).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for p: Vector3 in points:
			most = maxf(most, (down * p.y - p).dot(Vector3(way.x, 0.0, way.y)))
		_hidden[key] = most / Ground3D.PX
	return _hidden[key]


func _plant(at: Vector2, tree: int) -> void:
	var n: MeshInstance3D = MeshInstance3D.new()
	n.mesh = Solids3D.mesh(StringName("tree_%d" % tree))
	n.position = ground.at(at)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_instance_shader_parameter(&"tree_tall", -1.0)  # bark, and no more: nobody stands behind it
	add_child(n)


func _build_lights() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 0.95
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 2.2
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_curve = 1.4
	env.fog_density = 0.75
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 64.0
	sun.shadow_blur = 0.6
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 0.8
	sun.light_angular_distance = 0.0
	add_child(sun)
	altar_lamp = _omni(14.0, Color(1.0, 0.82, 0.55))
	altar_lamp.shadow_enabled = true
	altar_lamp.shadow_blur = 1.4
	altar_lamp.shadow_caster_mask = 1 | CARRIER  # not the altar's own (Solids3D puts it on layer 2)
	near_lamp = _omni(NEAR_REACH.x, Color(1.0, 0.85, 0.66))
	if cave != null:
		sun.visible = false
		sun.shadow_enabled = false
	if delve != null:
		delve.look.air_into(env, sun)


static func near_energy(hour: float) -> float:
	return maxf(hour - 0.3, 0.0) * 1.1


func _omni(reach: float, c: Color) -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.light_color = c
	add_child(l)
	return l


func _build_air() -> void:
	if cave != null:  # dust in the still air
		_flies = _specks(70, 9.0, 0.045, Color(0.62, 0.55, 0.47, 0.5), Bit.MOTE)
		var dm: ParticleProcessMaterial = _flies.process_material as ParticleProcessMaterial
		dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		dm.emission_box_extents = Vector3(18.0, 1.1, 18.0)
		dm.direction = Vector3(0.3, -1.0, 0.1)
		dm.initial_velocity_min = 0.02
		dm.initial_velocity_max = 0.12
		dm.gravity = Vector3.ZERO
		_flies.visibility_aabb = AABB(Vector3(-20, -3, -20), Vector3(40, 6, 40))
		_flies.preprocess = 8.0
		_flies.visible = delve == null  # its lamps have their own
		add_child(_flies)
		hold("cave dust", dm)
		return
	_leaves = _specks(LEAVES_IN_WIND, 9.0, 0.075, Color(0.72, 0.33, 0.1, 1.0), Bit.LEAF)
	var lm: ParticleProcessMaterial = _leaves.process_material as ParticleProcessMaterial
	lm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	lm.emission_box_extents = Vector3(30.0, 2.0, 30.0)
	lm.direction = Vector3(1, -0.5, 0.2)
	lm.initial_velocity_min = 0.3
	lm.initial_velocity_max = 0.9
	lm.gravity = Vector3(0.05, -0.18, 0.0)
	_leaves.visibility_aabb = AABB(Vector3(-40, -14, -40), Vector3(80, 20, 80))
	_leaves.preprocess = 8.0
	add_child(_leaves)
	hold("leaves", lm)
	_flies = _specks(110, 6.0, 0.05, Color(2.6, 2.1, 0.8, 1.0), Bit.FLY)
	var fm: ParticleProcessMaterial = _flies.process_material as ParticleProcessMaterial
	fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fm.emission_box_extents = Vector3(26.0, 0.7, 28.0)
	fm.initial_velocity_min = 0.1
	fm.initial_velocity_max = 0.35
	fm.gravity = Vector3.ZERO
	fm.spread = 180.0
	_flies.visibility_aabb = AABB(Vector3(-30, -3, -32), Vector3(60, 6, 64))
	_flies.preprocess = 5.0
	add_child(_flies)
	hold("flies", fm)


## Loose specks of colour `col`, squares `size` units wide; through a camera of whole dots those that are a `bit` have its small picture instead (speck.gdshader).
static func _specks(n: int, life: float, size: float, col: Color, bit: Bit = Bit.NONE) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var g: Gradient = Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.set_color(1, Color(col, 0.0))
	g.add_point(0.15, col)
	g.add_point(0.75, col)
	var gt: GradientTexture1D = GradientTexture1D.new()
	gt.gradient = g
	gt.use_hdr = true
	m.color_ramp = gt
	if not _held.has("speck"):
		hold("speck", m.duplicate() as Material)  # the caller sets `m` up, but the engine makes a shader for it as it is here too (4 ms)
		_held["speck"].get_rid()  # it is made for who asks
	p.process_material = m
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(size, size)
	p.draw_pass_1 = q
	if bit != Bit.NONE and MapCam.now.dotted:
		q.material = bit_look(bit)
		return p
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	hold("specks", sm)
	q.material = sm
	return p


## The look of bit `bit` in whole dots.
static func bit_look(bit: Bit) -> ShaderMaterial:
	if not _bits.has(bit):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = shader("res://view3d/speck.gdshader")
		m.set_shader_parameter(&"bits", ShotArt.sheet("bits"))
		m.set_shader_parameter(&"row", bit)
		m.set_shader_parameter(&"turns", TURNS.get(bit, 0.0))
		m.set_shader_parameter(&"glows", 0.0 if BY_LIGHT.has(bit) else 1.0)
		if bit == Bit.LEAF or bit == Bit.BLOWN:
			m.set_shader_parameter(&"other", LEAF_OTHER)
		elif bit == Bit.CHIP:
			m.set_shader_parameter(&"other", CHIP_OTHER)
		m.set_shader_parameter(&"rows", ROWS.get(bit, 1))
		m.set_shader_parameter(&"flocks", float(bit == Bit.BLOWN))
		_bits[bit] = m
	return _bits[bit]


func _chimney() -> GPUParticles3D:
	var p: GPUParticles3D = _specks(44, 5.0, 0.15, Color(0.86, 0.8, 0.76, 0.34))
	var m: ParticleProcessMaterial = p.process_material as ParticleProcessMaterial
	m.direction = Vector3(0.45, 1.0, 0.0)
	m.spread = 14.0
	(m.color_ramp as GradientTexture1D).gradient.set_offset(2, 0.3)  # thinner from there on
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 0.8
	m.gravity = Vector3(0.12, 0.05, 0.0)
	var c: Curve = Curve.new()
	c.max_value = 3.0
	c.add_point(Vector2(0, 0.7))
	c.add_point(Vector2(1, 2.4))
	var ct: CurveTexture = CurveTexture.new()
	ct.curve = c
	m.scale_curve = ct
	p.preprocess = 4.0
	return p


# --- every frame -------------------------------------------------------------------------------------------------------------------------

## The players this machine has: a session's on every map, else those on this one.
func _everyone() -> Array[Player]:
	if main.net == null or main.net.members.is_empty():
		return cards.folk()
	var out: Array[Player] = []
	for m: NetMember in main.net.members.values():
		if m.player != null and is_instance_valid(m.player):
			out.append(m.player)
	return out


func _follow(delta: float) -> void:
	_sort_layers()
	var p: Player = main.player
	var hero: Vector2 = Cards3D.between(p)
	var shake: Vector2 = PlayerCamera.shake_now()
	var off: Vector2 = main.camera.global_position - shake - p.position
	if _off == Vector2.INF or _off.distance_to(off) > 160.0:
		_off = off
		_high = ground.height(hero)
	else:
		_off = _off.lerp(off, 1.0 - exp(-delta * 22.0))
		_high = lerpf(_high, ground.height(hero), 1.0 - exp(-delta * HIGH_EASE))
	var middle: Vector2 = hero + _off
	var view_px: Vector2 = main.camera.get_viewport_rect().size / main.camera.zoom
	var look: MapCam = MapCam.now
	var deep: Vector2 = Vector2(1.0, look.per_px())
	var shows: Vector2 = view_px * deep if look.share == 0.0 else look.reach(view_px).size.max(look.reach(view_px).position.abs() * 2.0) / Wild3D.SHOWS
	if flat.fit(view_px):
		_floor_mat.set_shader_parameter(&"flat_size", Vector2(flat.size))
		if look.share == 0.0:
			(_over.mesh as PlaneMesh).size = Vector2(flat.size.x, flat.size.y / look.page) * Ground3D.PX
		cards.near = Rect2(Cards3D.NEAR.position * flat.scale * deep, Cards3D.NEAR.size * flat.scale * deep) if look.share == 0.0 \
			else look.reach(view_px).grow_individual(CARD_SIDE_PX, CARD_SIDE_PX, CARD_SIDE_PX, CARD_SOUTH_PX)
	cards.row = hero.y
	flat.follow(middle, Vector2(middle.x, hero.y + (middle.y - hero.y) / look.per_letter()))
	if ice != null:
		ice.follow(delta)
	if town != null:
		town.mind_altar()
	solids.follow(delta)
	walls.follow(world.revision)
	rite.follow()
	_follow_ash()
	fall.follow(world.data.boss_fight)
	glints.follow(delta)
	if main.hud != null:
		glints.heat(main.hud.crafting, delta)
		glints.cool(delta, Crafting.foot_of(main.hud.crafting.station) if glints.ember.visible and main.hud.crafting.station != null else Vector2.INF)
	glints.cast(cards.folk(), cave != null)
	var fight: Arena = main.arena_here()
	var shots: CombatView = main.combat_view_here()
	stuck.follow(fight, flat, delta, shots)
	splash.follow(fight, ground)
	for b: Burst3D in bursts:
		b.view = shots
		b.hero = hero
		b.follow(fight, ground)
		flat.tell_signs(b.told())
	casts.follow(fight, main.choice_plays(), delta)
	casts.husk(p, hero, fight)
	casts.show_aim(main.player, fight, main.player.skill_mouse(main.player.aim.slot, main.player.mouse_world()) if main.player.aim.slot >= 0 else Vector2.ZERO)
	takes.follow(p, delta)
	if pour != null:
		pour.follow(cards.folk())
	takes.drinks(cards.folk())
	debris.dashes(cards.folk())
	if fall.watch(_everyone(), p) and CliOptions.current().screenshot.is_empty():  # the picture jumps to the altar: as into another map
		_dusk.color.a = 1.0
		_dusk.visible = true
	ghost.data = world.data
	ghost.deep = delve != null
	var signs: DeepWarn = delve.warn if delve != null else warn
	ghost.threat = signs != null and signs.warns
	ghost.follow(WorldProgress.tier_of(world.data), Village.kind_of(world.data) != Village.Kind.FRONT)
	ghost.point(main.marker, world.data)
	flat.tell_signs(ghost.told())
	if cave != null:
		cave.follow()
		if delve != null:
			delve.follow_flat(flat)
		else:
			relics.follow()
			drips.follow(flat)
		if crumbs != null:
			crumbs.follow(fight.roof if fight != null else null, flat)
	if debris.follow(delve):  # in the frame in which the wall is gone
		for b: Burst3D in bursts:
			if b.kind == Burst3D.WALL:
				b.follow(fight, ground)
	if decor != null:
		decor.hold(rite.held)
		decor.follow(middle, shows)
	var fought: Arena = main.arena_here()
	cards.told = fought != null and fought.casts.mirror
	cards.hero = p
	cards.hero_at = hero
	cards.floor_at = _high
	# the camera: as far off as makes a px at the middle as big as the flat game's
	var dist: float = look.away(view_px.y)
	var foot: Vector3 = ground.at(middle) * Vector3(1, 0, 1)
	var up: Vector3 = look.lift(view_px.y)
	cards.eye = foot + Vector3(up.x, _high + up.y, up.z) + look.back() * dist
	if look.dotted:
		_on_dots(look, view_px.y, hero)
	if look.share > 0.0:
		_stand_over(look, view_px.y)
	cards.window = get_viewport().get_visible_rect().size
	cards.screen = Lens3D.picture_px(get_viewport()).y / cards.window.y
	cards.said = 1.0 if look.share == 0.0 else look.letter(cards.window.y * cards.screen) / cards.screen
	cards.speech.scale = Vector2.ONE / cards.screen
	cards.voice.scale = Vector2.ONE * cards.said * cards.screen
	cards.speech.visible = not _dusk.visible
	if decor != null:
		decor.tread(cards.walkers(), delta)
		if town != null:
			town.tread(decor.feet, decor.walk)
		var flat_grass: Dictionary[int, Vector2] = ghost.under()
		flat_grass.merge(cards.lying(maxi(Decor3D.PRESSED - flat_grass.size(), 0)))
		if prints != null:
			prints.follow(world.tracks, ground, flat)
			flat_grass.merge(prints.under(maxi(Decor3D.PRESSED - flat_grass.size(), 0)))
		decor.press(flat_grass, delta)
	cards.follow(middle, delta)
	_candles()
	flames.follow(cards)  # after them: a torch that has just come down has its fire at once
	grows.follow(self, delta)
	_floor_mat.set_shader_parameter(&"flat_at", flat.corner)
	_signs_mat.set_shader_parameter(&"flat_at", flat.corner)
	_signs_mat.set_shader_parameter(&"flat_size", Vector2(flat.size))
	if town != null:
		town.laid.set_shader_parameter(&"flat_at", flat.corner)
		town.laid.set_shader_parameter(&"flat_size", Vector2(flat.size))
		flat.tell_signs(town.told)
	if decor != null:
		flat.tell_signs(decor.told())
	while _decked < ground.decks.size():  # the jetty comes with the solids
		var planks: Rect2 = ground.decks[_decked]
		_decked += 1
		_sign_sheet(Rect2(planks.position + Vector2(0, 4), planks.size - Vector2(0, 8)), Ground3D.DECK_TOP)
		if warn != null:
			warn.raised(planks)
	if look.share == 0.0:
		_over.position = cards.lies(flat.above_corner + Vector2(flat.size) / 2.0)
	cam.position = cards.eye
	cam.rotation = Vector3(-deg_to_rad(look.tilt), look.yaw, 0)
	cam.h_offset = shake.x * Ground3D.PX
	cam.v_offset = -shake.y * Ground3D.PX
	if cave == null:
		_sky.toward(main.weather(), 2.0 if _hour < 0.0 else delta / SKY_SEC)
	else:
		_sky = Weather.new()  # no weather below, whatever it does above
	RenderingServer.global_shader_parameter_set(&"wet", _sky.damp)
	RenderingServer.global_shader_parameter_set(&"gale", _sky.wind)
	solids.wind = _sky.wind
	_floor_mat.set_shader_parameter(&"rain", _sky.rain)
	if town != null:
		town.laid.set_shader_parameter(&"rain", _sky.rain)
	if _leaves != null:
		_blow(_sky.wind)
	env.fog_depth_begin = dist + lerpf(14.0, -1.0, _mist)
	env.fog_depth_end = dist + lerpf(75.0, 34.0, _mist)
	if delve != null:
		DeepLook.depth_into(env, cam, dist)
	if town != null:
		town.show_lamps(main.lamp_evening.bright())
		town.follow(delta)
		if town.tower != null:
			town.tower.follow(solids)
		town.depth_into(env, cam, dist, _mist)
		town.seen_from(foot, delta)
	var at: Vector3 = ground.at(hero, 10.0)
	RenderingServer.global_shader_parameter_set(&"hero", at + position)
	near_lamp.position = at + look.turned(Vector3(0, 0.6, 0.6))
	if _leaves != null:
		_leaves.position = foot + Vector3(0, 9.0, 0)
		_leaves.visible = town == null or not town.has_in_it(foot)
	_flies.position = foot + Vector3(0, 0.9, 0)
	_light(delta)
	if cave == null:  # below, his own light is the wider one (Player.body_light)
		var held: float = (cards.hero as Player).torch_glow
		near_lamp.omni_range = lerpf(NEAR_REACH.x, NEAR_REACH.y, held)
		near_lamp.light_energy = near_energy(_hour) * lerpf(1.0, NEAR_HELD, held)
	if wild != null:
		wild.follow(middle, shows, cards.walkers(), _hour, _sky, delta, look.corners(view_px))
		wild.struck(cards.folk())
	if star != null:
		star.follow(world.data, main.star, main.day_clock.ticks, middle)
		_follow_shower(middle, view_px)
		fireflies.follow(main.fireflies, main.day_clock.ticks)
	if ward != null:
		ward.follow(HereticKindsView.shown_arena())
	if snare != null:
		snare.follow(fight.herd if fight != null else null, delta * Config.NET_TICK_RATE, cards)
	if road != null:
		road.follow(main.road_wanted + main.lamps_out)
		for foot_px: Vector2 in main.lamp_evening.waves:
			rite.wave(foot_px, LAMP_WAVE, 1.0, Road3D.HUE, 0.0)
		main.lamp_evening.waves.clear()
		var lamps: Array[PointLight2D] = world.village.lamps()  # none in the river village: Town3D has its own
		for i: int in mini(lamps.size(), main.lamp_evening.posts.size()):
			var head: Vector3 = solids.lifts.get(lamps[i], Vector3.ZERO)
			road.halo(i, head + (cam.position - head).normalized() * HALO_BEFORE,
				0.0 if main.lamp_evening.out.has(i) or not lamps[i].visible else 1.0 - smoothstep(Road3D.HALO_TILL, 1.0, _hour))
	if feast != null:
		feast.follow(main.feast, main.day_clock.ticks, world.data.altar_center_px(), delta, main.along.rounds)
	if weather != null:
		weather.follow(_sky, ground, foot, _hour, delta)
		if MapCam.now.dotted:
			weather.wade(cards.walkers(), world.data, _sky.damp, town.bars if town != null else null, ground)
	if delve != null:
		_shine(ground.at(hero), delta)
	elif cave != null:
		_shadows(at)
	if warn != null:
		warn.follow(HereticKindsView.shown_arena(), hero, casts.lit, false)
	if aim_mark != null:
		aim_mark.follow(p, hero, main.marker, ghost.top_at, fight, delve != null, casts.lit, flat, ghost.place(), ghost.may(), ghost.home())
		aim_mark.follow_friends([main.ally_mark, main.raise_mark] as Array[AllyMark], p)
		burning.follow(fight, flat)
		our_rings.follow(fight, flat, cards, main.prayer_view if main.current_map == Config.MAP_SURFACE else null, main.ghost,
			shots.boss_view if shots != null else null)
		pools.follow(fight, flat)
		lava.follow(flat)
	if raised != null:
		raised.follow(world.raise_view if is_instance_valid(world.raise_view) else null, flat)
	if more_ring != null:
		more_ring.follow(main.ambush_ring, main.current_map, main.ticks_run(), flat, delta)
	_calm_folk(delta)
	_mark_lamps()


## A wide dungeon's light, and what goes by where everybody stands.
func _shine(feet: Vector3, delta: float) -> void:
	var folk: Array[Vector3] = []
	folk.assign(cards.walkers().values().map(func(p: Vector2) -> Vector3: return ground.at(p)))
	delve.burn(world.lighting.torches, cards, ground, delta)
	var axis: Vector3 = -cam.basis.z  # to where it meets the ground
	var things: Array[Vector3] = []
	if delve.behind_arch().has_area():
		things.assign(cards.things_in(delve.behind_arch()).map(func(p: Vector2) -> Vector3: return ground.at(p)))
	delve.shine(cam.position + axis * (cam.position.y / maxf(-axis.y, 0.05)), feet, folk, things, cheap())
	delve.warn.follow(HereticKindsView.shown_arena(), cards.hero_at if cards.hero.is_visible_in_tree() else Vector2.INF, casts.lit,
		not MapCam.now.dotted)
	delve.stars.follow(world.dust_view, world.data)


## Takes `share` of the sun's and the sky's light away for a moment (Casts3D.dark), or gives it back.
func _darken(share: float) -> void:
	if _dark == 0.0:
		_plain = Vector2(sun.light_energy, env.ambient_light_energy)
	_dark = share
	sun.light_energy = _plain.x * (1.0 - share)
	env.ambient_light_energy = _plain.y * (1.0 - share)


## card.gdshader's folk_spared at this hour (0 day, 0.5 dusk, 1 night): by the moon nobody is spared, whoever goes in the dark is to be dark; nor `below`, where
## there is no sun, nor in the other looks.
static func spared_at(hour: float, below: bool) -> float:
	return 0.0 if below or not MapCam.now.dotted else SPARED * clampf(2.0 - 2.0 * hour, 0.0, 1.0)


## The hour and every lamp as the flat game's Lighting has them.
func _light(_delta: float) -> void:
	var l: Lighting = world.lighting
	var hour: float = 0.0
	if l.evening_on:
		hour = 1.0 if cave != null else (l.daylight_shown if l.daylight_shown >= 0.0 else 0.5)
	var dawn: bool = main.day_clock.phase() == DayClock.Phase.DAWN
	if hour != _hour or dawn != _dawn or _grey != _sky.rain or _haze != _sky.fog:
		_hour = hour
		_dawn = dawn
		if _dark > 0.0:
			_darken(0.0)
		_set_hour(hour, dawn)
		if town == null:  # else Town3D.air_into's. By this night's faint moon nobody turns to it (card.gdshader): his own lamp would light one side of him
			var turning: float = smoothstep(TURN_NO_MORE, 0.5, hour) if sun.visible and sun.shadow_enabled else 0.0
			RenderingServer.global_shader_parameter_set(&"town_sun", sun.global_basis.z * turning)
		RenderingServer.global_shader_parameter_set(&"folk_spared", spared_at(hour, cave != null))
		_set_sky()
	if casts.dark != _dark:
		_darken(casts.dark)
	var t: float = Time.get_ticks_msec() / 1000.0
	var zone: SafeZone = l.altar_light.zone
	var lit: bool = zone != null and l.altar_light.is_lit()
	_altar_lit = float(lit) if _altar_lit < 0.0 else move_toward(_altar_lit, float(lit), get_process_delta_time() / OUT_SEC)
	altar_lamp.visible = _altar_lit > 0.0 and (town == null or not town.altar_here)  # there it has its own
	if town != null:
		town.set_altar_light(_altar_lit)
	if lit:
		altar_lamp.position = ground.at(zone.center, 0.0) + Vector3(0, 3.3, 0.4)
		_altar_energy = lerpf(0.25, 3.2, hour) * (1.0 + 0.05 * sin(t * 7.0) + 0.03 * sin(t * 17.0))
		_zone = Vector4(zone.center.x, zone.center.y, zone.radius * l.altar_light.ground_light.texture_scale,
			l.altar_light.ground_light.energy * ZONE_GAIN * lerpf(0.35, 1.0, hour))
	altar_lamp.light_energy = _altar_energy * _altar_lit
	RenderingServer.global_shader_parameter_set(&"zone", Vector4(_zone.x, _zone.y, _zone.z, _zone.w * _altar_lit) if _altar_lit > 0.0 else Vector4.ZERO)
	if delve != null:  # all its lamps are its own (_shine)
		return
	var seen: Dictionary[int, bool] = {}
	for n: Node in l.torches.get_children():
		var flat_lamp: PointLight2D = n as PointLight2D
		if flat_lamp == null or not flat_lamp.visible or flat_lamp.self_modulate.a < 1.0:  # its house does not stand yet, or comes up (VillageView)
			continue
		seen[flat_lamp.get_instance_id()] = true
		if solids.lifts.has(flat_lamp):
			_lamp(flat_lamp, solids.lifts[flat_lamp])
		elif flat_lamp.name.begins_with("TorchLight_") or flat_lamp.name.begins_with("LanternLight_"):  # its flame is before the face, a rock's or
				# a wall's, over its tile, not on or in it: by its foot
			var foot_y: float = (flat_lamp.name.get_slice("_", 2).to_int() + 1) * Config.TILE - LAMP_UP_PX / 2.0
			_lamp(flat_lamp, ground.at(Vector2(flat_lamp.position.x, foot_y), LAMP_UP_PX))
		elif cave != null and cave.surface(flat_lamp.position)[1] == Vector3.BACK:  # on a wall's face
			var on_wall: Vector3 = cave.surface(flat_lamp.position)[0]
			_lamp(flat_lamp, Vector3(on_wall.x, (Cave3D.up + CAVE_LAMP_OVER) * Ground3D.PX, on_wall.z + 0.7))
		else:
			_lamp(flat_lamp, ground.at(flat_lamp.position + Vector2(0, LAMP_UP_PX), LAMP_UP_PX))
	var carried: Dictionary[PointLight2D, Cards3D.Card] = cards.lights()
	for flat_lamp: PointLight2D in carried:
		seen[flat_lamp.get_instance_id()] = true
		if flat_lamp.range_item_cull_mask != 0:
			_dimmed[flat_lamp.get_instance_id()] = flat_lamp.range_item_cull_mask
			flat_lamp.range_item_cull_mask = 0
		var holder: Node2D = carried[flat_lamp].node
		if not (holder is Player or holder.has_meta(&"shrine_rect") or holder is Heretic and cave == null):
			_deeds[flat_lamp.get_instance_id()] = true
		if carried[flat_lamp].mesh != null:
			carried[flat_lamp].mesh.layers = CARRIER  # his own light throws no shadow of him
		var off: Vector2 = flat_lamp.global_position - holder.global_position
		_lamp(flat_lamp, ground.at(carried[flat_lamp].at if carried[flat_lamp].at != Vector2.INF else holder.position, maxf(-off.y, LAMP_UP_PX) / MapCam.now.rise) + MapCam.now.turned(Vector3(off.x * Ground3D.PX, 0.0, 0.5)))
		var l3: OmniLight3D = _lamps[flat_lamp.get_instance_id()]
		l3.shadow_caster_mask = 1
		if cave != null and is_on(flat_lamp):  # a wide one hangs high, or the floor would get it aslant and stay dark
			l3.position.y = maxf(l3.position.y, l3.omni_range * CAVE_WIDE)
			l3.light_energy *= maxf(pow(l3.position.y, l3.omni_attenuation), 1.0)
	for id: int in _lamps.keys():
		if not seen.has(id) and not _dies(_lamps[id]):
			_lamps[id].queue_free()
			_lamps.erase(id)
			_deeds.erase(id)
	for v: Variant in solids.lifts.keys():
		if is_instance_valid(v) and v is VillageSmoke:
			var n: Node2D = v
			if not _smoke.has(n):
				_smoke[n] = _chimney()
				_smoke[n].position = solids.lifts[n]
				add_child(_smoke[n])
			_smoke[n].visible = n.is_visible_in_tree() and n.self_modulate.a >= 1.0  # not before its house stands
			var puff: StandardMaterial3D = (_smoke[n].draw_pass_1 as QuadMesh).material as StandardMaterial3D
			puff.albedo_color = Color.WHITE.lerp(Color(0.34, 0.33, 0.44), _hour)


## What the altar's own drawing shows of a lamp that is not lit during a prayer (Altar.Look): an ember, soot, a guttering flame.
func _mark_lamps() -> void:
	var a: Altar = world.altar
	var n: int = a.looks.size() if a != null and a.seen != null else 0
	var in_town: bool = town != null and town.altar_here  # its flames are no nine: a mark for a lit one too
	if Flames3D.draws():
		_fine_lamps(a, n, in_town)
		n = 0
	for i: int in n:
		if i >= _marks.size():
			var q: QuadMesh = QuadMesh.new()
			q.size = Vector2(2.4, 3.0) * Ground3D.PX
			var sm: StandardMaterial3D = StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			q.material = sm
			var made: MeshInstance3D = MeshInstance3D.new()
			made.mesh = q
			made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(made)
			_marks.append(made)
		var look: int = a.looks[i]
		_marks[i].visible = look == Altar.Look.EMBER or look == Altar.Look.SOOT or look == Altar.Look.GUTTER or in_town and look == Altar.Look.LIT
		if _marks[i].visible:
			var p: Vector3 = a.lamp_at(i)
			_marks[i].position = town.lamp_at(i) if in_town else ground.at(a.position, p.z + 1.5) + Vector3(p.x, 0.0, p.y / MapCam.OLD.sine) * Ground3D.PX  # within its model (Solids3D.lifts)
			((_marks[i].mesh as QuadMesh).material as StandardMaterial3D).albedo_color = _mark_color(look)
	for i: int in range(n, _marks.size()):
		_marks[i].visible = false


## The same in the picture's own dots, drawn with the other flames; where its model has the nine, those that are lit burn there already.
func _fine_lamps(a: Altar, n: int, in_town: bool) -> void:
	var feet: PackedVector3Array = []
	var looks: PackedInt32Array = []
	for i: int in n:
		if in_town or a.looks[i] != Altar.Look.LIT:
			var p: Vector3 = a.lamp_at(i)
			feet.append(town.lamp_at(i) if in_town else ground.at(a.position, p.z) + Vector3(p.x, 0.0, p.y / MapCam.OLD.sine) * Ground3D.PX)
			looks.append(a.looks[i])
	flames.lamps = feet
	flames.lamp_looks = looks
	flames.cups = in_town


## The candles on the stones round the rare zone (RareZoneView): no solid has them.
func _candles() -> void:
	var feet: PackedVector3Array = []
	var wicks: PackedVector2Array = []
	if world.rare_view != null:
		world.rare_view.give_way(world.data, world.revision)
		for s: Sprite2D in world.rare_view.standing:
			if s.visible:
				feet.append(ground.at(Cards3D.foot_on(Aim.cell_of(s.position - Vector2(0.0, 1.0)))))  # where its stone stands
				wicks.append(FineFinds.top(FineFinds.cell_of(s)))
	flames.candles = feet
	flames.wicks = wicks


## The ground round a broken shrine (Main._ash_row): its edge while the row is up, the light round it once it is taken back; none of it in a fight.
func _follow_ash() -> void:
	var out: bool = main.current_map == Config.MAP_SURFACE
	var fight: bool = out and main.arena_here() != null and Breath.in_fight(main.arena_here(), main.player)
	if fight:
		rite.drop_run()
	if out and main.ash_back != Walls.NO_CELL:
		if not fight:
			rite.take_back(main.ash_back)
		main.ash_back = Walls.NO_CELL
	rite.show_edge(main.ash_ring if out else Walls.NO_CELL)


## The many stars of one night (Main.shower), each by its own Star3D: the first sets out in the picture.
func _follow_shower(me: Vector2, view_px: Vector2) -> void:
	var stars: Array[FallingStar] = main.shower.stars
	while shower.size() > stars.size():
		shower[-1].queue_free()
		shower.pop_back()
	while shower.size() < stars.size():
		var s: Star3D = Star3D.new()
		add_child(s)
		s.setup(ground, rite)
		shower.append(s)
	for i: int in stars.size():
		shower[i].follow(world.data, stars[i], main.day_clock.ticks, me, view_px if i == 0 else Vector2.ZERO)


## Every player's card takes no more than HERO_MOST of what the lamps give (what stands or hangs there, the way in, the altar, his own light), but all of
## DEEDS, the bosses' fire, a village beast's flare, what flies and what burns on the ground. A procession's torches are lamps. The ground and the lamps stay as
## they are, and the foes below ground (_calm_foes). In a wide dungeon's
## own picture (Deep3D) it is DEEP_MOST, and no less than DEEP_LEAST. That is what he shows of it, `lift` and all.
func _calm_folk(delta: float = INF) -> void:
	var asked: float = CliOptions.current().test_hero_light
	var most: float = (asked if asked >= 0.0 else HERO_MOST if delve == null else DEEP_MOST) / lift
	if most <= 0.0 and delve == null:
		return
	var least: float = DEEP_LEAST if asked < 0.0 else minf(asked, DEEP_LEAST)
	var deeds: Array[Node] = get_tree().get_nodes_in_group(DEEDS)
	var turn: int = Engine.get_process_frames()
	var folk: Array[Player] = cards.folk()
	var turns: int = ceili(float(folk.size()) / SHADE_LOOKS)
	for p: Player in folk:
		var c: Cards3D.Card = cards._of[p]
		turn += 1
		if c.at.distance_to(c.shared_at) > Config.TILE:  # new, or put somewhere else
			c.shares.clear()
		c.shared_at = c.at
		var light: Vector2 = light_on(c.at, deeds, c.shares, delta / SHADE_SEC, delta == INF or turn % turns == 0, p == cards.hero)
		if most > 0.0:
			c.mesh.set_instance_shader_parameter(&"calm", calm(light.x, light.y, most))
		if delve != null:
			c.mesh.set_instance_shader_parameter(&"body", bears((light.x + light.y) * lift, least))
	if delve == null and cave == null:
		_calm_foes(deeds, most)


## The heretics' cards above ground: no more than `most` of the lamps for them either.
func _calm_foes(deeds: Array[Node], most: float) -> void:
	var foes: Array[Cards3D.Card] = cards.foes()
	for i: int in mini(foes.size(), FOE_LOOKS):
		var c: Cards3D.Card = foes[(Engine.get_process_frames() * FOE_LOOKS + i) % foes.size()]
		var light: Vector2 = light_on(c.at, deeds) if _hour > 0.0 else Vector2.ZERO
		var much: float = calm(light.x, light.y, most)
		if much != c.calm:
			c.calm = much
			c.mesh.set_instance_shader_parameter(&"calm", much)


## What is left of a card's colours so that of `lamps` it shows `most`, and of `deeds` all.
static func calm(lamps: float, deeds: float, most: float) -> float:
	return (most + deeds) / (lamps + deeds) if lamps > most else 1.0


## The light a player has of himself in a wide dungeon where he takes `has` of what falls on him: the flat game's body light, on nobody but him, whichever way he looks.
static func bears(has: float, least: float = DEEP_LEAST) -> Vector3:
	var c: Color = DEEP_BODY.srgb_to_linear() * maxf(least - has, 0.0)
	return Vector3(c.r, c.g, c.b)


## The light on the chest of who stands at `p` (world px), as the renderer has it on a card (its fall, and diffuse_lambert_wrap on the card's normal):
## x of the lamps, y of the rest (`deeds`: DEEDS' and _deeds'). One that throws no shadows shines through everything, in the picture too (_past_rock).
## `mine`: on the player himself, whose own light in a wide dungeon is not on him.
func light_on(p: Vector2, deeds: Array[Node] = get_tree().get_nodes_in_group(DEEDS), shares: Dictionary[int, Vector2] = {},
		step: float = INF, look: bool = true, mine: bool = false) -> Vector2:
	var at: Vector3 = ground.at(p) + Vector3(0.0, CHEST, 0.0)
	var sum: Vector2 = Vector2(falls(near_lamp, near_lamp.position, at) + falls(altar_lamp, altar_lamp.position, at), 0.0)
	if delve != null:
		sum += delve.lamps.on_card(at)
		if not mine:
			sum.x += _past_rock(delve.lamps.own.get_instance_id(), delve.lamps.own, at, shares, step, look)
	for id: int in _lamps:
		var l: OmniLight3D = _lamps[id]
		if _deeds.has(id):
			sum.y += falls(l, l.position, at)
		else:
			sum.x += _past_rock(id, l, at, shares, step, look)
	for n: Node in deeds:
		var l: OmniLight3D = n as OmniLight3D
		sum.y += falls(l, to_local(l.global_position), at)
	return sum


## What of `l` falls on a card at `at`: where it throws shadows (_shadows), by how much of the card it reaches past the rock. `shares` has what that was, and it
## moves by at most `step` toward what the last `look` saw.
func _past_rock(id: int, l: OmniLight3D, at: Vector3, shares: Dictionary[int, Vector2], step: float, look: bool) -> float:
	var much: float = falls(l, l.position, at)
	if much < 0.01 or cave == null or not l.shadow_enabled or l.position.distance_to(at) < 1.0:  # his own may be in the rock he leans on
		shares.erase(id)
		return much if much >= 0.01 else 0.0
	var is_new: bool = not shares.has(id)
	var share: Vector2 = Vector2.ZERO if is_new else shares[id]
	if look or is_new:
		share.y = 0.0
		for off: float in SHADE_AT:
			share.y += float(cave.clear(at + Vector3(off * Ground3D.PX, 0.0, 0.0), l.position)) / SHADE_AT.size()
	share.x = share.y if is_new else move_toward(share.x, share.y, step)
	shares[id] = share
	return much * share.x


static func falls(l: OmniLight3D, from: Vector3, at: Vector3) -> float:
	var to: Vector3 = from - at
	var d: float = maxf(to.length(), 0.01)
	if not l.visible or d >= l.omni_range:
		return 0.0
	var facing: Vector3 = MapCam.now.turned(Vector3(0.0, 0.75, 0.66)).normalized()  # card.gdshader's NORMAL
	return l.light_energy * pow(1.0 - pow(d / l.omni_range, 4.0), 2.0) * pow(d, -l.omni_attenuation) * (facing.dot(to / d) + 1.0) / 4.0


## In a dungeon the lamps nearest the player throw shadows, so that their light stays in its room.
func _shadows(at: Vector3) -> void:
	var near: Array[OmniLight3D] = []
	for l: OmniLight3D in _lamps.values():
		if l.visible:
			near.append(l)
	near.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool: return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	for i: int in near.size():
		near[i].shadow_enabled = i < (1 if cheap() else CAVE_SHADOWS) and near[i].omni_range > 2.5


static func is_on(from: PointLight2D) -> bool:
	return from.enabled and from.energy > 0.01


## One frame of a lamp that was put out: false when nothing of it is left.
func _dies(l: OmniLight3D) -> bool:
	var most: float = l.get_meta(&"most", l.light_energy)
	l.set_meta(&"most", most)
	l.light_energy = move_toward(l.light_energy, 0.0, most * get_process_delta_time() / OUT_SEC)
	l.visible = l.visible and l.light_energy > 0.0
	return l.visible


func _lamp(from: PointLight2D, at: Vector3) -> void:
	var id: int = from.get_instance_id()
	if not _lamps.has(id):
		_lamps[id] = _omni(1.0, LAMP_COLOUR)
		_lamps[id].visible = false
	var l: OmniLight3D = _lamps[id]
	if not is_on(from):
		_dies(l)
		return
	l.visible = true
	l.remove_meta(&"most")
	l.light_color = LAMP_COLOUR.lerp(from.color, 1.0 if cave != null else HearthLight.own_share(from))
	l.position = at
	l.omni_range = from.texture.get_width() * from.texture_scale / 2.0 * Ground3D.PX * 1.4
	l.light_energy = from.energy * (CAVE_LAMP_GAIN if cave != null else LAMP_GAIN) * minf(_hour * 2.0, 1.0)


static func _mark_color(look: int) -> Color:
	match look:
		Altar.Look.LIT:
			return Config.ALTAR_LIGHT_COLOR
		Altar.Look.EMBER:
			return Altar.EMBER
		Altar.Look.SOOT:
			return Altar.SOOT
	return Altar.GUTTER_TIP


## 0 day, 0.5 the dusk, 1 night (DayClock.darkness).
## R107 (화면 갈래): the dawn is not the dusk run back: a pale rose sun from the other side, blue shade, mist over the far fields; the dusk's sun is
## gold and its shade violet, so that the grass keeps its green.
func _set_hour(v: float, dawn: bool = false) -> void:
	RenderingServer.global_shader_parameter_set(&"shine", lerpf(0.35, 1.9, v))
	lift = 1.0
	_mist = 0.0  # below ground too, whatever the hour was above
	near_lamp.visible = v > 0.3
	near_lamp.light_energy = near_energy(v)
	RenderingServer.global_shader_parameter_set(&"clouds", 0.0 if cave != null or town != null else lerpf(CLOUDS, 0.0, minf(v * 1.6, 1.0)))
	if delve != null:
		RenderingServer.global_shader_parameter_set(&"shine", DeepLook.SHINE)
		near_lamp.visible = false
		return
	if cave != null:
		env.ambient_light_color = Color.WHITE.lerp(CAVE_DARK[Config.look_of(world.data.map_id)], v)
		env.ambient_light_energy = 1.0
		env.background_color = Color(0.012, 0.01, 0.014)
		env.fog_light_color = env.background_color
		return
	var k: float = minf(v * 2.0, 1.0)
	var m: float = maxf(v * 2.0 - 1.0, 0.0)
	_floor_mat.set_shader_parameter(&"moon", m)
	if town != null:
		town.laid.set_shader_parameter(&"moon", m)
	var low: Color = Color(1.0, 0.82, 0.76) if dawn else Color(1.0, 0.76, 0.48)
	sun.light_color = Color(1.0, 0.93, 0.8).lerp(low, k).lerp(Color(0.5, 0.6, 1.0), m)
	sun.light_energy = lerpf(lerpf(1.62, 1.05 if dawn else 1.22, k), 0.26, m)
	var side: Vector3 = Vector3(0.95, 0.46, 0.34) if dawn else Vector3(-0.95, 0.42, 0.3)
	var from: Vector3 = Vector3(-0.62, 0.8, 0.42).lerp(side, k).lerp(Vector3(0.5, 0.85, 0.45), m).normalized()
	sun.look_at_from_position(from * 40.0, Vector3.ZERO)
	var shade: Color = Color(0.58, 0.68, 0.94) if dawn else Color(0.55, 0.52, 0.84)
	env.ambient_light_color = Color(0.66, 0.66, 0.82).lerp(shade, k).lerp(Color(0.24, 0.27, 0.5), m)
	env.ambient_light_energy = lerpf(lerpf(0.86, 0.78, k), 0.85, m)
	var sky: Color = Color(0.80, 0.76, 0.84) if dawn else Color(0.85, 0.48, 0.36)
	var far: Color = Color(0.93, 0.8, 0.6).lerp(sky, k).lerp(Color(0.05, 0.05, 0.12), m)
	if dawn:
		_mist = minf(k, 1.0 - m)
	env.background_color = far
	env.fog_light_color = far
	if town != null:
		town.set_hour(v)
		lift = town.lift()
		town.air_into(env, sun, dawn)
		env.glow_enabled = not cheap() and town.glows()
	_flies.visible = v > 0.55


## What the rain and the fog make of the hour's light (after _set_hour). PROVISIONAL (by eye).
func _set_sky() -> void:
	_grey = _sky.rain
	_haze = _sky.fog
	RenderingServer.global_shader_parameter_set(&"overcast", maxf(_grey, _haze * 0.7) if cave == null and MapCam.now.dotted else 0.0)
	if cave != null or _grey <= 0.0 and _haze <= 0.0:
		return
	var dull: float = maxf(_grey, _haze * 0.7)
	sun.light_energy *= 1.0 - 0.62 * dull
	sun.light_color = sun.light_color.lerp(Color(0.86, 0.9, 1.0), dull * 0.7)
	env.ambient_light_energy *= 1.0 + 0.1 * dull
	env.ambient_light_color = env.ambient_light_color.lerp(Color(0.62, 0.7, 0.84) * lerpf(1.0, 0.45, maxf(_hour * 2.0 - 1.0, 0.0)), dull * 0.6)
	var far: Color = Color(0.7, 0.75, 0.8).lerp(Color(0.09, 0.1, 0.17), _hour)
	env.background_color = env.background_color.lerp(far, dull)
	env.fog_light_color = env.background_color
	_mist = maxf(_mist, maxf(_haze, _grey * 0.35))
	RenderingServer.global_shader_parameter_set(&"clouds", 0.0 if town != null else lerpf(CLOUDS, 0.0, minf(_hour * 1.6, 1.0)) * (1.0 - dull))  # one grey sky, no shade that drifts
	_flies.visible = _flies.visible and _grey < 0.3


## The leaves in the air by the wind: more of them, and faster.
func _blow(wind: float) -> void:
	_leaves.amount_ratio = lerpf(LEAVES / float(LEAVES_IN_WIND), 1.0, wind)
	_leaves.speed_scale = 1.0 + 2.0 * wind


# --- the mouse ---------------------------------------------------------------------------------------------------------------------------

## The world px on the ground under the mouse (INF: none, the sky), or for one who stands before it that far up him (Cards3D.pointed_at).
func mouse_px() -> Vector2:
	return meant_at(get_viewport().get_mouse_position())


func meant_at(screen: Vector2) -> Vector2:
	var at: Vector2 = ground_under(screen)
	past = Vector2.ZERO
	if at == Vector2.INF or MapCam.now.share == 0.0:
		return at
	var from: Vector3 = _eye(screen) - _shake()
	var dir: Vector3 = cam.project_ray_normal(screen)
	var who: Vector2 = cards.pointed_at(from, dir, at)
	if who != Vector2.INF:
		return who
	var over: Vector2 = ground.hit(from - Vector3(0.0, Config.SHOT_DRAW_LIFT_PX / MapCam.now.rise * Ground3D.PX, 0.0), dir)  # the ground itself, so far up: on a bank it is not flat
	if over != Vector2.INF:
		past = over + Combat.lifted(Config.SHOT_DRAW_LIFT_PX) - at
	return at


## What a shot's aim takes besides the last `meant_at` (Player.make_frame): it flies Config.SHOT_DRAW_LIFT_PX over the ground, and what the mouse is on
## there lies nearer to the camera than the ground behind it. With this it is seen to go through the mouse, as in the flat game, where a px up is a px of
## the ground; on a figure, whose height the rules reckon so, and in the old maps' picture nothing is needed.
var past: Vector2 = Vector2.ZERO


## Where the ray through `screen` begins, told from the map's corner as all here.
func _eye(screen: Vector2) -> Vector3:
	return cam.project_ray_origin(screen) - position


## 2-1a: the camera's shake never moves the aim.
func _shake() -> Vector3:
	return cam.basis.x * cam.h_offset + cam.basis.y * cam.v_offset


func ground_under(screen: Vector2) -> Vector2:
	if cam == null or not cam.is_inside_tree():
		return Vector2.INF
	var from: Vector3 = _eye(screen) - _shake()
	var dir: Vector3 = cam.project_ray_normal(screen)
	var at: Vector2 = cave.hit(from, dir) if cave != null else ground.hit(from, dir)
	if at == Vector2.INF:
		return at
	return _on_wall(from, dir, at)


## `at`, the ground behind what a ray points at, or a place on the tile of the built wall whose top it meets before that: the top stands
## Walls3D.HEIGHT up, so its north rim lies over the tile behind it, and pointing at the stone there took that tile.
func _on_wall(from: Vector3, dir: Vector3, at: Vector2) -> Vector2:
	var d: WorldData = world.data
	if d == null or dir.y >= -0.01 or Walls.is_natural(d, Aim.feet_cell(at)):
		return at
	if MapCam.now.turns != 0:
		return _on_wall_aslant(from, dir, at)
	var c: Vector2i = Vector2i((at / Config.TILE).floor())
	var south: int = ceili(4.0 * Ground3D.per_px())
	for i: int in (south + 2) * 5:  # the walls about it, the nearest to the eye first; on a bank (Walls3D.stands) their tops lie higher than that over `at`
		var wall: Vector2i = c + Vector2i(i % 5 - 2, south - i / 5)
		if not d.in_bounds(wall) or not Walls3D.topped(d, wall):
			continue
		var on: Vector2 = ground.px_of(from + dir * ((from.y - Walls3D.top_of(d, ground, wall)) / -dir.y))
		if Walls3D.foot_of(d, wall).has_point(on):
			return Vector2(on.x, clampf(at.y, wall.y * Config.TILE + 2.0, (wall.y + 1) * Config.TILE - 2.0))  # well inside: feet_cell counts its rim to the tile above
		var foot: Rect2 = Walls3D.foot_of(d, wall)
		if at.y < foot.position.y and BuildView.shows_face(d, wall):  # on a bank the ray through its face may come down behind it
			var in_face: Vector3 = from + dir * ((foot.end.y / Ground3D.A * Ground3D.PX - from.z) / dir.z)
			var low: Vector2 = Walls3D.stands(ground, foot)
			if in_face.x / Ground3D.PX >= foot.position.x and in_face.x / Ground3D.PX < foot.end.x and in_face.y > low.x and in_face.y < low.y + Walls3D.HEIGHT * Ground3D.PX:
				return Vector2(in_face.x / Ground3D.PX, foot.end.y - 2.0)
	return at


## The same for a camera round which the ground is turned: it sees two sides of a wall and its top. Its south side is the rules' face; on another side or its
## top the wall's own tile is meant.
func _on_wall_aslant(from: Vector3, dir: Vector3, at: Vector2) -> Vector2:
	var d: WorldData = world.data
	var out: Vector2 = at
	var nearest: float = (ground.at(at) - from).dot(dir)
	var look: Vector2 = MapCam.now.on_map(Vector2.DOWN)  # toward the camera
	var far: float = ceilf(4.0 * Ground3D.per_px()) * Config.TILE  # as far off as _on_wall looks
	var tiles: Rect2i = Rect2i(Aim.cell_of(at), Vector2i.ONE).expand(Aim.cell_of(at + look * far)).grow(2)
	for y: int in range(tiles.position.y, tiles.end.y):
		for x: int in range(tiles.position.x, tiles.end.x):
			var c: Vector2i = Vector2i(x, y)
			if absf((Vector2(c) * Config.TILE - at).cross(look)) > 3.0 * Config.TILE or not d.in_bounds(c) or not Walls3D.topped(d, c):
				continue
			var foot: Rect2 = Walls3D.foot_of(d, c)
			var low: Vector2 = Walls3D.stands(ground, foot)
			var top: float = low.y + Walls3D.HEIGHT * Ground3D.PX
			var stone: AABB = AABB(Vector3(foot.position.x * Ground3D.PX, low.x, foot.position.y / Ground3D.A * Ground3D.PX),
				Vector3(foot.size.x * Ground3D.PX, top - low.x, foot.size.y / Ground3D.A * Ground3D.PX))
			var found: Variant = stone.intersects_ray(from, dir)
			if found == null:
				continue
			var met: Vector3 = found
			if (met - from).dot(dir) >= nearest:
				continue
			nearest = (met - from).dot(dir)
			var on: Vector2 = Ground3D.px_of(met)
			var own: Rect2 = Rect2(Vector2(c) * Config.TILE, Vector2.ONE * Config.TILE).grow(-2.0)  # well inside, as in _on_wall
			var face: bool = BuildView.shows_face(d, c) and on.y > foot.end.y - 0.1 and met.y < top - 0.01
			out = Vector2(clampf(on.x, own.position.x, own.end.x), foot.end.y - 2.0 if face else clampf(on.y, own.position.y, own.end.y))
	return out


## Whether world px `p` is in the picture (without a 3D picture: yes).
static func pictured(p: Vector2) -> bool:
	return live == null or not live.is_inside_tree() or live.get_viewport().get_visible_rect().has_point(live.on_screen(p))


## Where a figure whose feet are at world px `p` stands in the picture (about its waist; what is so many px `up` over the ground there). Behind the camera, or without a picture yet: on the side
## it lies on, far out.
func on_screen(p: Vector2, up: float = 8.0) -> Vector2:
	var middle: Vector2 = get_viewport().get_visible_rect().size / 2.0
	if cam != null and cam.is_inside_tree() and ground != null:
		var at: Vector3 = ground.at(p, up)
		if (cam.transform.affine_inverse() * at).z < -1.0:
			return cam.unproject_position(at + position)
	if not is_instance_valid(main.player):  # the moment a session ends
		return middle
	return middle + (p - main.player.position) * Vector2(1.0, 1.0 / Ground3D.A) * 100.0


## Where in the picture the place `up` px over the feet of him at world px `p` is, in what is drawn over all there and is held to him `high` px over them
## (Cards3D.OVERLAYS; a name: Cards3D.head()): such a px is as large in every look, and he is not.
func hung(p: Vector2, high: float, up: float) -> Vector2:
	return cam.unproject_position(cards.lies(p - cards.up_of(p, high) - Vector2(0.0, up)) + position)


## Where the numbers and words of blows are in the picture now (Feel.told_of).
func numbers() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if cam != null and cam.is_inside_tree() and cards != null:
		for r: Rect2 in Feel.told_of(null):
			var from: Vector2 = cam.unproject_position(cards.lies(r.position) + position)
			out.append(Rect2(from, cam.unproject_position(cards.lies(r.end) + position) - from))
	return out


## The picture's size in px of the window, without its black bars.
func _whole_picture() -> Vector2:
	var w: Viewport = get_viewport()
	return w.get_visible_rect().size * w.get_final_transform().get_scale()


## The window has another size, and in a paused game no picture is laid out for it (_on_dots): till the next is, the engine smooths MA's.
func _smooth() -> void:
	if live == self and is_instance_valid(_even) and _even.visible:  # it begins with a layout of its own, before it has one
		_even.visible = false
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR


## MA's picture is drawn small and enlarged (MapCam.fit): where a dot is no whole px of the window by _even, or, once that costs too much, smoothed. The eye goes from dot to dot with the player's
## feet always on the corner of one, so that no dot of a figure is ever cut; `high`: the picture's height in px of the game's.
func _on_dots(look: MapCam, high: float, hero: Vector2) -> void:
	var w: Viewport = get_viewport()
	var most: Vector2 = _whole_picture()
	cards.dots = (most * MapCam.dots / most.y + Vector2.ONE * 0.001).floor()  # the engine cuts it to whole ones, and shows as much in them
	cards.lens = Vector2(cards.dots.x * most.y / most.x, cards.dots.y) * cards._lens(1.0)
	var feet: Vector3 = ground.at(hero) * Vector3(1, 0, 1) + Vector3(0, _high, 0)
	var off: Vector3 = cards.eye - feet
	for i: int in 2:
		var way: Vector3 = look.turned(Vector3.RIGHT if i == 0 else Vector3(0.0, cos(look.angle), -sin(look.angle)))
		var dot: float = off.dot(look.back()) / cards.lens[i]  # one at his feet
		var middle: float = fposmod(cards.dots[i] / 2.0, 1.0) * dot  # of an odd number of them the picture's middle lies in one
		off += way * (snappedf(off.dot(way) - middle, dot) + middle - off.dot(way))
	cards.eye = feet + off
	var dist: float = look.away(high)
	var wide: bool = wide_shade or CliOptions.current().bench_without.has("reach")
	var reach: Vector2 = Vector2(dist * DOTS_WAS.x, dist + DOTS_WAS.y) if wide else _shade_reach(look, high, dist)
	cam.near = reach.x
	cam.far = dist + DOTS_FAR
	sun.directional_shadow_max_distance = reach.y
	sun.directional_shadow_fade_start = 0.8 if wide else 0.98
	var dot: float = most.y / MapCam.dots
	var whole: bool = is_equal_approx(dot, roundf(dot))
	_even.visible = not whole and dot > 1.0 and not cheap() and not CliOptions.current().bench_without.has("even")
	(_even.material as ShaderMaterial).set_shader_parameter(&"dots", cards.dots)
	var mode: Viewport.Scaling3DMode = Viewport.SCALING_3D_MODE_NEAREST if whole or _even.visible else Viewport.SCALING_3D_MODE_BILINEAR
	if w.scaling_3d_mode != mode:
		w.scaling_3d_mode = mode
	w.scaling_3d_scale = MapCam.dots / most.y
	MapCam.fit(most)  # from the next picture on
	if get_tree().root.size != MapCam.window:
		_lay_out()


## From where to where before the camera (units) there is something to see in MA's picture, `high` px of the game's high, the player `dist` off. The sun's shadows are drawn
## for just that: their one picture spans it, however much of it is air.
static func _shade_reach(look: MapCam, high: float, dist: float) -> Vector2:
	var whole: float = high * Ground3D.PX
	return Vector2(maxf(dist - (1.0 - look.feet) * whole / tan(look.angle) - DOTS_TALL / look.sine, dist * DOTS_WAS.x), dist + look.feet * whole / tan(look.angle) + DOTS_LOW / look.sine)


## A new map's upper picture: upright before the camera, filling its view (`high` px of the game's), a px of it for each drawn one.
func _stand_over(look: MapCam, high: float) -> void:
	var window: Viewport = get_viewport()
	var whole: Vector2 = window.get_visible_rect().size * window.get_final_transform().get_scale()  # its texture says too much of a stretched window
	var drawn: Vector2 = (whole * window.scaling_3d_scale + Vector2.ONE * 0.01).floor()  # as the engine counts them
	cards.stand(drawn, look.letter(drawn.y))
	flat.write(cards.paper, cards.letter)
	var size: Vector2 = Vector2(drawn.x / drawn.y, 1.0) * high * Ground3D.PX
	var sheet: PlaneMesh = _over.mesh as PlaneMesh
	if sheet.size != size:
		sheet.size = size
	_over.transform = Transform3D(Basis(Vector3.UP, look.yaw) * Basis(Vector3.RIGHT, PI / 2.0 - look.angle), cards.lies(cards.paper.position + drawn / 2.0 / cards.letter))
	var blurred: bool = cam.attributes != null
	if _over_near.visible != blurred:
		_over_near.visible = blurred
		_over.material_override = _over_far if blurred else _over_plain


## Where in the window something may be said (Cards3D.shown's px): not under the HUD's line at the top, nor its hotbar and the key's line over that.
func seen_px() -> Rect2:
	var top: float = main.hud.step_end() if main.hud != null else 0
	var foot: float = Hud.prompt_rect("", "", 1, Vector2i(cards.window)).position.y
	return Rect2(Vector2(0.0, top) / cards.said, Vector2(cards.window.x, foot - top) / cards.said)
