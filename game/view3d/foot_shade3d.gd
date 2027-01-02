class_name FootShade3D
extends MultiMeshInstance3D
## The dark where a figure touches the ground, on every map: the players, the folk, the foes, the beasts and the bosses alike. It is as wide as the feet are in
## the very picture that is drawn (feet_in), so another sheet or a larger figure needs no number here. Cards3D fills it anew in every frame; and a second one, for
## what grows and lies in the open (FinePlants, FineFinds, FineDrops), whenever that is another.

const MOST: int = 96
const MOST_LYING: int = 768
## What of a picture is its feet: its lowest rows (world px); and what hangs so low that it darkens the ground too, a hem or a shield: half of what that is
## wider counts. More than AIR_PX over the ground it is in the air.
const BAND_PX: float = 2.0
const HEM_PX: float = 4.0
const AIR_PX: float = 3.0
## PROVISIONAL (by eye): half the shade's width past the feet's on either side, and how deep it is on the ground: at least, and more the wider the feet (units).
const PAST: float = 0.15
const DEEP: float = 0.17
const DEEPER: float = 0.17
## PROVISIONAL (by eye): how much of it is left, and how much wider it is, under who is in the air.
const AIR: float = 0.5
const AIR_WIDER: float = 1.25
const OTHER: float = 0.3  ## IMPL: _measure()
const UNKNOWN: Vector3 = Vector3(0.0, -1.0, 0.0)
const BELOW: Vector3 = Vector3(0.09, 0.06, 0.07)  ## PROVISIONAL (by eye): foot_shade.gdshader's `dark` by the lamps' light
const FOLLOW: float = 14.0  ## IMPL: how fast it goes to the next picture's feet (a second)
const SLOPE_PX: float = 3.0  ## IMPL: how far from the feet the ground's slope is looked at, and how far they go till it is again
const UP: float = 0.02
## IMPL: how much nearer it is drawn, in depth alone (units): over every stone of the paving, as laid.gdshader; on stairs, whose steps stand over the slope the
## feet go by, more (STEEP: how far the ground leans there). Less than the figures' own cards (card.gdshader: 0.5).
const NEARER: Vector2 = Vector2(0.12, 0.38)
const STEEP: float = 0.05

## IMPL: in the turn of what is half clear, after our rings and the pools and before the fog that lies over it all (Weather3D.DOTS_TURN). What is drawn first is what is
## furthest, less this; the picture goes some 7 units to and fro.
const BEFORE_FOG: float = -30.0

## By sheet: feet_in() of each of its cells, or UNKNOWN.
static var _sheets: Dictionary[Texture2D, Dictionary] = {}

var _n: int = 0


## `below`: on a map without a sun (a wide dungeon has a light of that kind, which is none).
func _init(below: bool, most: int = MOST) -> void:
	name = &"FootShade"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2(2.0, 2.0)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = sheet
	multimesh.instance_count = most
	multimesh.visible_instance_count = 0
	var look: ShaderMaterial = ShaderMaterial.new()
	look.shader = View3D.shader("res://view3d/foot_shade.gdshader")
	if below:
		look.set_shader_parameter(&"in_sun", 1.0)
		look.set_shader_parameter(&"dark", BELOW)
	material_override = look
	if MapCam.now.dotted:
		sorting_offset = BEFORE_FOG


func begin() -> void:
	_n = 0


## One more: `at` where the middle of the feet is (units), `lies` the ground's two directions there, `wide` the feet (units), `much` of it (0..1); `deep` what it is
## the other way where somebody lies (units).
func put(at: Vector3, lies: Basis, wide: float, much: float, deep: float = 0.0) -> void:
	if _n >= multimesh.instance_count or much < 0.02:
		return
	var half: Vector2 = half_of(wide, deep)
	multimesh.set_instance_transform(_n, Transform3D(Basis(lies.x * half.x, lies.y, lies.z * half.y), at + Vector3(0.0, UP, 0.0)))
	multimesh.set_instance_custom_data(_n, Color(half.x, half.y, much, lerpf(NEARER.x, NEARER.y, minf((1.0 - lies.y.y) / STEEP, 1.0))))
	_n += 1


## Half of it (units), along the picture and into it.
static func half_of(wide: float, deep: float) -> Vector2:
	return Vector2(wide / 2.0 + PAST, maxf(DEEP + DEEPER * wide, deep / 2.0 + PAST))


func end() -> void:
	multimesh.visible_instance_count = _n


## The picture of the body of figure `n`; null: nobody who stands on feet.
static func body_of(n: Node2D) -> Sprite2D:
	if n is Player:
		return (n as Player).character.seen_body()
	if n is Heretic:
		return (n as Heretic).body if (n as Heretic).tall == null else (n as Heretic).tall.body()
	if n is CreatureView:
		return (n as CreatureView).body
	if n is VillagerView:
		return (n as VillagerView).body if (n as VillagerView).tall == null else (n as VillagerView).tall.body()
	if n is MerchantView:
		return (n as MerchantView).body if (n as MerchantView).tall == null else (n as MerchantView).tall.body()
	if n is BossView:
		return (n as BossView).body if (n as BossView).tall == null else (n as BossView).tall.body()
	return null


## Whether `n` lies dead: its picture is where it lies, however far from the tile's edge its place is sorted by.
static func fallen(n: Node2D) -> bool:
	if n is Heretic:
		return (n as Heretic).anim == HereticSim.Anim.DEATH
	if n is CreatureView:
		return not (n as CreatureView).body.region_enabled  # its corpse is a picture of its own
	return false


## The feet in what `body` shows now, in world px from its figure `n`'s place: x their middle, y how wide they are (0: there is nothing), z how high its lowest
## row is over the ground there: at most AIR_PX it stands farther back, else it is in the air. UNKNOWN: its sheet is still looked at.
static func under(n: Node2D, body: Sprite2D) -> Vector3:
	var to: Transform2D = n.global_transform.affine_inverse() * body.global_transform
	var drawn: Rect2 = body.get_rect()
	if body.texture == null or is_zero_approx(to.y.y) or is_zero_approx(to.x.x):
		return Vector3.ZERO
	var cell: Rect2i = Rect2i(body.region_rect) if body.region_enabled else Rect2i(body.frame_coords * Vector2i(drawn.size), Vector2i(drawn.size))
	var tool: bool = n is Player and RigData.is_action((n as Player).character.anim)
	var px: float = absf(to.y.y)
	var feet: Vector3 = _in_sheet(body.texture, cell, 1.0 / px, tool)
	if feet.y <= 0.0:
		return feet
	return Vector3((to * Vector2(drawn.position.x + feet.x, 0.0)).x, feet.y * absf(to.x.x), -to.origin.y - (drawn.position.y + feet.z) * to.y.y)


## feet_in() of cell `cell` of sheet `tex`, whose `tool` hangs lower than the feet in some of its pictures.
static func _in_sheet(tex: Texture2D, cell: Rect2i, per_px: float, tool: bool) -> Vector3:
	if not _sheets.has(tex):
		_sheets[tex] = {}
	var known: Dictionary = _sheets[tex]
	if not known.has(cell):
		known[cell] = UNKNOWN
		look(tex, func(img: Image) -> void: _measure(img, cell, per_px, tool, known))
	return known[cell]


## Calls `then` with the picture of `tex`. Texture2D.get_image() waits for the graphics card (15 ms at a sheet's first look, on the desktop): it is asked
## for, and comes some frames later.
static func look(tex: Texture2D, then: Callable) -> void:
	var card: RenderingDevice = RenderingServer.get_rendering_device()
	var there: RID = RenderingServer.texture_get_rd_texture(tex.get_rid()) if card != null and not tex is AtlasTexture else RID()
	var size: Vector2i = Vector2i(tex.get_size())
	var bytes: int = size.x * size.y * 4
	var got: Callable = func(data: PackedByteArray) -> void:
		if data.size() >= bytes:
			then.call(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data.slice(0, bytes)))
		else:  # not in plain colours
			then.call(LightGen.to_rgba8(tex.get_image()))
	if not there.is_valid() or card.texture_get_data_async(there, 0, got) != OK:
		then.call(LightGen.to_rgba8(tex.get_image()))


## Writes feet_in() of every cell of `img` as large as `cell` into `known`. The pictures of one movement (a row) stand alike, as the middle one of them does, or
## the shade would go in and out with every breath and step; but for one that is quite another (OTHER), who falls, and one in the air. With a `tool` they stand as
## in the first of them, where it is not swung yet. A sheet of a single row has the four sides in it, each by itself.
static func _measure(img: Image, cell: Rect2i, per_px: float, tool: bool, known: Dictionary) -> void:
	known[cell] = feet_in(img, cell, per_px)  # it may lie across the others
	var all: Vector2i = img.get_size() / cell.size
	for y: int in all.y:
		var row: Array[Vector3] = []
		var ground: float = 0.0
		for x: int in all.x:
			row.append(feet_in(img, Rect2i(Vector2i(x, y) * cell.size, cell.size), per_px))
			ground = maxf(ground, row[x].z)
		var stand: Array[Vector3] = row.filter(func(f: Vector3) -> bool: return f.y > 0.0 and f.z >= ground - AIR_PX * per_px)
		stand.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
		for x: int in all.x:
			var feet: Vector3 = row[0] if tool else row[x]
			if not tool and all.y > 1 and stand.has(feet):
				var mean: Vector3 = (stand[(stand.size() - 1) / 2] + stand[stand.size() / 2]) / 2.0
				if absf(feet.y - mean.y) <= OTHER * mean.y:
					feet = mean
			known[Rect2i(Vector2i(x, y) * cell.size, cell.size)] = feet


## The feet in part `cell` of `img`, which has `per_px` px to a world px: x their middle, y how wide they are, z the row under the lowest of them (all in its
## px, from the cell's corner).
static func feet_in(img: Image, cell: Rect2i, per_px: float = 1.0) -> Vector3:
	var whole: Rect2i = img.get_region(cell).get_used_rect()
	if not whole.has_area():
		return Vector3.ZERO
	var ends: Vector2 = Vector2.ZERO
	for band: float in [BAND_PX, HEM_PX] as Array[float]:
		var high: int = clampi(roundi(band * per_px), 1, whole.size.y)
		var low: Rect2i = img.get_region(Rect2i(cell.position + Vector2i(0, whole.end.y - high), Vector2i(cell.size.x, high))).get_used_rect()
		ends += Vector2(low.position.x, low.end.x) / 2.0
	return Vector3((ends.x + ends.y) / 2.0, ends.y - ends.x, whole.end.y)
