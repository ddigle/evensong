class_name TalentLight
extends Node2D
## docs/design/gear-late.md "가" (● R124): the light before the local player's hand while his next blow bites (Talents.FANGS), on the side he aims at, or on the
## weapon itself where a tall figure has it in its hand (TallFigure.weapon, ● R128): the shorter its
## rays the less time is left. It flies off with that blow and only goes out when the time is up. Main._watch_talents steps it; a guest's
## machine counts the time itself (SessionClient._count_slip). The other talents tell of themselves in the same `light`: a foe that cowers (Heretic.stun_stars), the rim of a pool that dries (HereticKindsView).
## Dots drawn in code with the figures' dark line about them, so that they are seen on a bright field too; unshaded. PROVISIONAL (by eye), every size and time.

## What is so called a card of the 3D view leaves unlit (Cards3D._glow), as long as nothing of it is half clear.
const NAME: StringName = &"Halo"
## The talents' colour, none of the game's other signs: yellow is the rim of a thing, red a foe's warning, pale gold a lamp's, green a ring's, pale blue the
## ice's spark, violet the heretics' own (a priest's shield, a kept shrine, the corruption). VIOLET is the other one looked at (tools/desk-check/talent_light).
const ROSE: Color = Color8(0xff, 0x8f, 0xd0)
const VIOLET: Color = Color8(0xd0, 0x9c, 0xff)
const CORE: Color = Color8(0xf4, 0xfb, 0xff)
const LINE: Color = Color8(0x19, 0x10, 0x0f)
## Where the hand's is: so far from the middle of the body toward what he aims at. Of a tall figure only where nothing of its weapon is to be seen.
const REACH: float = 13.0
const UP: float = 11.0
## The weapons it is on the end of: a blade. Of a bow, a pick and a sickle the end is now one, now the other, from step to step: it is in their middle.
const BY_END: Array[StringName] = [&"sword"]
## Its rays (px) with all its time left, and how often they beat (ticks).
const RAYS: int = 4
const BEAT: int = 10
## On a tall figure it is ShotArt's "star", dot for dot: cells of STAR, its rays from the longest on; and which of them is as large as RAYS and as the dots that fly.
const STAR: int = 41
const STARS: Array[int] = [4, 3, 2, 1, 0]
const FLYING: Array[int] = [4, 4, 4, 3]
## The dots that fly off with the blow: how many, how wide apart (radians), how far (px) and how long (ticks).
const FLY_DOTS: int = 5
const FLY_WIDE: float = 0.38
const FLY_PX: float = 13.0
const FLY_TICKS: int = 12
static var light: Color = ROSE

## What is shown (tests read it): the ticks the next blow bites yet, the ticks since the last one that did flew off (-1: none).
var hand: int = 0
var flying: int = -1
## A tall figure throws, drinks or eats, or is shown throwing for what it has no picture of (TallActs.SHOWN): its hands have no weapon for it to be on.
var away: bool = false
var _way: Vector2 = Vector2.RIGHT
var _clock: int = 0
var _at: Vector2 = Vector2.ZERO  # where it is (px from his feet, in the picture); what flies off flies from where it was
var _grain: float = 1.0  # and what it is laid on (px): a tall figure's dots are finer
## Whose blows were counted last (another character's file brings its own), and how many had the bite.
var _of: Talents = null
var _bitten: int = 0


func _init() -> void:
	name = NAME
	material = FixtureView.unshaded_material()
	light_mask = Config.LIGHT_LAYER_ACTORS
	visible = false


## A tick of player `p`, whose light it is.
func step(p: Player) -> void:
	_clock += 1
	var bit: bool = p.talents != null and p.talents == _of and p.talents.bitten != _bitten
	_of = p.talents
	_bitten = p.talents.bitten if p.talents != null else 0
	if bit:
		flying = 0
	elif flying >= 0:
		flying = flying + 1 if flying + 1 < FLY_TICKS else -1
	var way: Vector2 = MapCam.now.in_picture(p.aim_point - p.sim_position)
	if way.length() > 1.0 and flying <= 0:
		_way = way.normalized()
	hand = Talents.bites_for(p)
	away = p.character.tall != null and (p.empty_handed() or p.character.tall.seen_move() == TallActs.THROW)
	if flying <= 0:
		_at = _place(p)
	var was: bool = visible
	visible = hand > 0 and not away or flying >= 0
	if visible or was:
		queue_redraw()


func _place(p: Player) -> Vector2:
	var tall: TallFigure = p.character.tall
	_grain = 1.0
	if tall != null and Talents.working(p.inventory.selected_stack()) == Talents.FANGS:
		var on: Vector2 = tall.weapon(BY_END.has(Combat.class_weapon(p.class_id())))
		if on != Vector2.INF:
			_grain = TallSheet.DOT
			return on.snappedf(_grain)
	return (_way * REACH - Vector2(0, UP + (tall.over() / 2 if tall != null else 0))).round()


func _draw() -> void:
	var at: Vector2 = _at
	if flying >= 0:
		var gone: float = float(flying) / FLY_TICKS
		for i: int in FLY_DOTS:
			var way: Vector2 = _way.rotated((i - FLY_DOTS / 2) * FLY_WIDE)
			_dot(at + way * FLY_PX * (1.0 - (1.0 - gone) * (1.0 - gone)), 3 if gone < 0.35 else 2 if gone < 0.7 else 1)
	elif hand > 0 and not away:
		var ray: int = ceili(float(RAYS * hand) / Config.TALENT_SLIP_TICKS) - int(_clock / (BEAT / 2) % 2 == 1)
		_star(at, maxi(ray, 1))


## `size` px across, its line about it.
func _dot(at: Vector2, size: int) -> void:
	if _grain < 1.0:
		_fine_star(at, FLYING[size])
		return
	var box: Rect2 = Rect2(at.snappedf(_grain) - Vector2.ONE * floorf(size / 2.0), Vector2.ONE * size)
	draw_rect(box.grow(1.0), LINE)
	draw_rect(box, light)


func _star(at: Vector2, ray: int) -> void:
	if _grain < 1.0:
		_fine_star(at, STARS[ray])
		return
	for pass_: Color in [LINE, light] as Array[Color]:
		var more: float = 1.0 if pass_ == LINE else 0.0
		draw_rect(Rect2(at - Vector2(ray + 1, 0), Vector2(2 * ray + 3, 1)).grow(more), pass_)
		draw_rect(Rect2(at - Vector2(0, ray + 1), Vector2(1, 2 * ray + 3)).grow(more), pass_)
		draw_rect(Rect2(at - Vector2.ONE, Vector2.ONE * 3).grow(more), pass_)
	draw_rect(Rect2(at - Vector2(1, 0), Vector2(3, 1)), CORE)
	draw_rect(Rect2(at - Vector2(0, 1), Vector2(1, 3)), CORE)


func _fine_star(at: Vector2, which: int) -> void:
	var size: Vector2 = Vector2.ONE * STAR
	draw_texture_rect_region(ShotArt.sheet("star"), Rect2(at.snappedf(_grain) - Vector2.ONE * (STAR / 2) * _grain, size * _grain), Rect2(Vector2(which * STAR, 0), size),
		light / ROSE)
