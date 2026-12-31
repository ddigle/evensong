class_name TorchLight
extends RefCounted
## Light of a torch (M3a): a PointLight2D at texture scale 1 whose texture is a disc of hard
## concentric steps (no dither, so a face on the edge does not get a checkerboard; the altar light
## needs a hard copy for characters for the same reason). It lights the ground and the actors.
## Light only: the safe zone stays the altar's (SafeZone), whether a torch counts as safety is not in
## the docs. Textures are built once per radius and kept (AltarLight's rule: never swap a light's
## texture while the old one is freed in 4.7.2).

## PROVISIONAL look (not in docs): light amount per step and where each step ends (fraction of the
## radius).
const STEP_AMOUNTS: PackedFloat32Array = [1.0, 0.7, 0.45, 0.22]
const STEP_ENDS: PackedFloat32Array = [0.45, 0.7, 0.88, 1.0]

static var _textures: Dictionary[int, ImageTexture] = {}


## Light amount at distance `d` px from the centre of a torch of `radius` px.
static func amount_at(d: float, radius: int) -> float:
	for i: int in STEP_ENDS.size():
		if d <= STEP_ENDS[i] * radius:
			return STEP_AMOUNTS[i]
	return 0.0


## White RGB, alpha = light amount; 2 * (radius + 1) texels, the centre between the middle texels.
static func image(radius: int, amount: Callable = amount_at) -> Image:
	var size: int = 2 * (radius + 1)
	var data: PackedByteArray = PackedByteArray()
	data.resize(size * size * 4)
	var i: int = 0
	var c: float = size / 2.0
	for y: int in size:
		for x: int in size:
			var a: float = amount.call(Vector2(x + 0.5 - c, y + 0.5 - c).length(), radius)
			data[i] = 255
			data[i + 1] = 255
			data[i + 2] = 255
			data[i + 3] = roundi(a * 255.0)
			i += 4
	return Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)


static func texture_for(radius: int) -> ImageTexture:
	if not _textures.has(radius):
		_textures[radius] = ImageTexture.create_from_image(image(radius))
	return _textures[radius]


## R94: a village lamp's or window's light: the same reach, but it fades in many small steps, so no rings lie on the painted ground.
## PROVISIONAL (by eye): how many.
const SOFT_STEPS: int = 12

static var _soft: Dictionary[int, ImageTexture] = {}


static func soft_amount_at(d: float, radius: int) -> float:
	var t: float = clampf(1.0 - d / radius, 0.0, 1.0)
	return ceilf(smoothstep(0.0, 1.0, t) * SOFT_STEPS) / SOFT_STEPS if t > 0.0 else 0.0


static func soft_texture_for(radius: int) -> ImageTexture:
	if not _soft.has(radius):
		_soft[radius] = ImageTexture.create_from_image(image(radius, soft_amount_at))
	return _soft[radius]


## R83 (dungeon1-1): a player's body light (Config.BODY_LIGHT_*): on the actor layer only, so the bodies near it show and the ground stays dark.
static func body_light() -> PointLight2D:
	var l: PointLight2D = make(Config.BODY_LIGHT_RADIUS_PX, Config.BODY_LIGHT_ENERGY, Vector2(0.0, -Config.BODY_LIGHT_UP_PX))
	l.name = &"BodyLight"
	l.range_item_cull_mask = Config.LIGHT_LAYER_ACTORS
	l.enabled = false
	return l


## How many times as far a player's own light `l` reaches as with neither fire armour nor torch (set_body_light).
static func wider(l: PointLight2D) -> float:
	return l.texture.get_width() * l.texture_scale / texture_for(Config.BODY_LIGHT_RADIUS_PX).get_width()


## R89: `l` (body_light's) as it is, or a fire armour's: wider, and on the ground too. `torch`: 0..1 of what a torch in his hand makes of it; the wider of
## the two is the one there is. Not `below`: he has none of his own there, the torch's comes up from nothing.
static func set_body_light(l: PointLight2D, fire: bool, torch: float = 0.0, below: bool = true) -> void:
	var bare: Vector2 = Vector2(Config.BODY_LIGHT_RADIUS_PX, Config.BODY_LIGHT_ENERGY if below else 0.0)
	var least: Vector2 = Vector2(Config.ELEMENT_FIRE_LIGHT_RADIUS_PX, Config.ELEMENT_FIRE_LIGHT_ENERGY) if fire else bare
	var much: Vector2 = bare.lerp(
		Vector2(Config.HELD_TORCH_LIGHT_RADIUS_PX, Config.HELD_TORCH_LIGHT_ENERGY), torch).max(least)
	var drawn: int = maxi(int(least.x), Config.HELD_TORCH_LIGHT_RADIUS_PX if torch > 0.0 else 0)
	var tex: Texture2D = texture_for(drawn)
	var part: float = (much.x + 1.0) / (drawn + 1.0)
	if l.texture == tex and is_equal_approx(l.texture_scale, part) and is_equal_approx(l.energy, much.y):
		return
	l.texture_scale = part
	l.energy = much.y
	if l.texture == tex:
		return
	l.texture = tex
	l.range_item_cull_mask = Config.LIGHT_LAYER_ACTORS | (Config.LIGHT_LAYER_WORLD if fire or torch > 0.0 else 0)


## R83 (dungeon1-1): a small light on something burning or shining in flight (a fire on the ground, a flask, the holy light's bolt).
static func small(radius: int, energy: float, pos: Vector2 = Vector2.ZERO) -> PointLight2D:
	var l: PointLight2D = make(radius, energy, pos)
	l.name = &"SmallLight"
	return l


## A torch light of `radius` px and `energy` at `pos` (world px), on the ground and actor light layers.
static func make(radius: int, energy: float, pos: Vector2) -> PointLight2D:
	var l: PointLight2D = PointLight2D.new()
	l.texture = texture_for(radius)
	l.texture_scale = 1.0
	l.blend_mode = Light2D.BLEND_MODE_ADD
	l.color = Config.TORCH_LIGHT_COLOR
	l.energy = energy
	l.range_item_cull_mask = Config.LIGHT_LAYER_WORLD | Config.LIGHT_LAYER_ACTORS
	l.shadow_enabled = false
	l.position = pos
	return l
