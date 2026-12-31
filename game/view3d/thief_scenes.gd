class_name ThiefScenes
extends CastScenes
## docs/design/combat.md "시프", key 3 in 3D (Casts3D plays the chain, View3D asks for the husk): his shadow that goes from foe to foe, and the husk he
## has on. Both are his own body in light: the layers he is drawn in (Character), each on a card of the herd's shader. View only.
## PROVISIONAL (by eye): every size, height and time in here but those the cast itself gives.

## Each cut of the chain: how far before the foe the shadow stands (px), how long it stays there before it runs on (ticks) and how long what it left
## behind can be seen (s): the way from the first to the last is still there when the last falls.
const BESIDE_PX: float = 11.0
const LINGERS: int = 2
const LEFT_SEC: float = 0.35
const WAY_SEC: float = 0.75
const SLASH_WIDE: float = 1.5
const SLASH_DEEPER: float = 0.28
const CHEST: float = 0.75
## The husk: how much bigger than he is, how far behind him it is drawn (units), how it sways (px, a second), from how many ticks before its end it
## flickers; struck, how far it is flung (px) and how long it falls (s); how long one that ran out sinks (s).
const HUSK_BIG: float = 1.16
const HUSK_BEHIND: float = 0.03
const HUSK_SWAY: float = 1.2
const HUSK_SWAYS: float = 5.0
const HUSK_WARNS: int = 30
const HUSK_FLUNG: float = 20.0
const HUSK_FALLS: float = 0.5
const HUSK_SINKS: float = 0.45
const HUSK_SPECK: float = 1.2  # one dot of the picture (dust()'s three and more are smooth boxes from near, as the new village is seen)
const PALE: Vector3 = Vector3(0.55, 1.0, 1.2)

## Out of the picture: shows the poses his shadow is drawn in.
var _poser: Character
var _husk: Node3D
var _husks_struck: int = 0


## Figure `who` as it is drawn now, in light, its feet on world px `at`: a card for each of its layers. What of it is under its feet is left out.
func shade(who: Character, at: Vector2, hue: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	n.rotation.y = MapCam.now.yaw
	n.position = over(at)
	put(n)
	_dress(n, who, hue)
	return n


## Gives `n` the layers of `who` as it is now.
func _dress(n: Node3D, who: Character, hue: Vector3) -> void:
	var up: float = 1.0 / MapCam.now.rise
	var i: int = 0
	for layer: Node in who.rig.get_children():
		var s: Sprite2D = layer as Sprite2D
		if s == null or not s.visible or s.texture == null:
			continue
		if i == n.get_child_count():
			var fresh: MeshInstance3D = MeshInstance3D.new()
			fresh.mesh = Cards3D.unit()
			fresh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(fresh)
		var card: MeshInstance3D = n.get_child(i)
		var size: Vector2 = Vector2(s.region_rect.size.x, minf(s.region_rect.size.y, -s.position.y))
		var side: float = (s.position.x + size.x / 2.0) * who.rig.scale.x
		card.visible = size.y > 0.0
		card.material_override = _shade_mat(s.texture)
		card.position = Vector3(side * PX, 0.0, 0.002 * i)
		card.scale = Vector3(size.x * PX, maxf(size.y, 1.0) * PX * up, 1.0)
		card.set_instance_shader_parameter(&"cell", Vector4(s.region_rect.position.x, s.region_rect.position.y, size.x, size.y))
		card.set_instance_shader_parameter(&"flip", 1.0 if who.rig.scale.x < 0.0 else 0.0)
		card.set_instance_shader_parameter(&"hue", hue)
		i += 1
	for more: int in range(i, n.get_child_count()):
		(n.get_child(more) as MeshInstance3D).visible = false


static func _shade_mat(tex: Texture2D) -> ShaderMaterial:
	var id: String = "shade_%d" % tex.get_instance_id()
	if not _mats.has(id):
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load(GHOST) as Shader
		m.set_shader_parameter(&"sheet", tex)
		_mats[id] = m
	return _mats[id] as ShaderMaterial


## Its layers go together: from `a` of it there to `b`.
func _fade(n: Node3D, a: float, b: float, sec: float, after: float = 0.0) -> void:
	for card: Node in n.get_children():
		run(card as MeshInstance3D, &"there", a, b, sec, after)


## The thief looking `way`, his sword on frame `f` of its sheet (ThiefArt.ARC_UP too).
func _pose(way: Vector2, f: int) -> Character:
	if _poser == null:
		_poser = Character.new()
		_poser.visible = false
		_poser.animate = false
		add_child(_poser)
		_poser.set_class_id(Thief.ID)
	_poser.set_direction(way_of(MapCam.now.in_picture(way)))
	_poser.show_action(RigData.Anim.SWORD, ThiefArt.RAISED if f == ThiefArt.ARC_UP else f, ThiefArt.sheet_up() if f == ThiefArt.ARC_UP else null)
	_poser._refresh()
	return _poser


## Made ahead, for him alone: a shadow in each of its two sheets.
func ready_scenes() -> Array[Node3D]:
	var out: Array[Node3D] = super()
	if View3D.live != null and View3D.live.main.player.class_id() == Thief.ID:
		for f: int in [ThiefArt.ARC, ThiefArt.ARC_UP]:
			var n: Node3D = shade(_pose(Vector2.RIGHT, f), View3D.live.main.player.position, SILVER)
			n.position.y -= 3.0
			out.append(n)
	return out


## The sheet's way (RigData.Dir) for one that runs along `dir`: sideways unless it goes more up or down than that.
static func way_of(dir: Vector2) -> int:
	if absf(dir.x) >= absf(dir.y):
		return RigData.Dir.WEST if dir.x < 0.0 else RigData.Dir.EAST
	return RigData.Dir.NORTH if dir.y < 0.0 else RigData.Dir.SOUTH


# --- the shadow's chain -------------------------------------------------------------------------------------------------------------------------

## From where to where the shadow goes to foe `i`, and where it stands to cut it.
static func _leg(c: ChoiceCasts.Cast, i: int) -> Vector2:
	var from: Vector2 = c.from if i == 0 else c.spots[i - 1]
	var way: Vector2 = c.spots[i] - from
	return way.normalized() if way.length() > 1.0 else Vector2.RIGHT


static func _stands_at(c: ChoiceCasts.Cast, i: int) -> Vector2:
	return c.from if i < 0 else c.spots[i] - _leg(c, i) * BESIDE_PX


## It leaves him.
func chain_out(c: ChoiceCasts.Cast, s: Show) -> void:
	s.yoke = shade(_pose(_leg(c, 0), ThiefArt.RAISED), c.from, SILVER * 1.1)
	shock(c.from, 0.9, SILVER, 0.3, true)
	bits(over(c.from, 0.6), 16, Color(0.8, 2.0, 1.6), 0.5, {"box": Vector3(0.4, 0.6, 0.2), "g": 0.0, "slow": 0.3, "fast": 1.6})


## It runs to the next, wherever that walks.
func chain_runs(c: ChoiceCasts.Cast, s: Show) -> void:
	if s.yoke == null or s.done >= c.spots.size():
		return
	var i: int = s.done
	var began: int = c.lands_at(i - 1) + LINGERS if i > 0 else 0
	var k: float = clampf(float(c.age - began) / maxi(c.lands_at(i) - began, 1), 0.0, 1.0)
	s.yoke.position = over(_stands_at(c, i - 1).lerp(_stands_at(c, i), k), 0.25 * sin(k * PI))
	_dress(s.yoke, _pose(_leg(c, i), ThiefArt.RAISED), SILVER * 1.1)


## It cuts: what stays of it there, a crescent that is larger each time, and the way it came: bright at this foe, faint at the one before. The last is gold.
func chain_cuts(c: ChoiceCasts.Cast, s: Show) -> void:
	var i: int = s.done - 1
	var last: bool = s.done == c.spots.size()
	var at: Vector2 = c.spots[i]
	var hue: Vector3 = GOLD * 1.2 if last else SILVER * 1.3
	var left: Node3D = shade(_pose(_leg(c, i), ThiefArt.ARC if i % 2 == 0 else ThiefArt.ARC_UP), _stands_at(c, i), hue)
	_fade(left, 1.0, 0.0, LEFT_SEC * (2.0 if last else 1.0), 0.1)
	drop(left, LEFT_SEC * 2.0 + 0.15)
	var from: Vector3 = over(_stands_at(c, i - 1), CHEST)
	var to: Vector3 = over(at, CHEST)
	if from.distance_to(to) > 0.1:
		var way: MeshInstance3D = beam(Beam.STREAK, to, Vector2(0.4, from.distance_to(to)), hue)
		along(way, (from - to).normalized())
		run(way, &"there", 1.0, 0.0, WAY_SEC * 0.6, WAY_SEC * 0.4)
		drop(way, WAY_SEC + 0.05)
	if last and s.yoke != null:
		s.yoke.queue_free()
		s.yoke = null
	if not c.marks.is_empty() and not c.met.has(c.marks[i]):
		return  # it had fallen before its turn: only passed by
	var wide: float = SLASH_WIDE + SLASH_DEEPER * i
	var cut: MeshInstance3D = beam(Beam.SLASH, to + MapCam.now.turned(Vector3(0.0, 0.0, 0.3)), Vector2(wide, wide), hue * 1.5)
	cut.rotation.z = (0.5 if i % 2 == 0 else -2.4) + rng.randf_range(-0.2, 0.2)
	run(cut, &"grow", 0.1, 1.0, 0.1)
	run(cut, &"there", 1.0, 0.0, 0.18, 0.08)
	drop(cut, 0.3)
	if not View3D.cheap() or last:
		bits(to, 8 + 4 * i, Color(hue.x, hue.y, hue.z) * 1.6, 0.45, {"slow": 1.5, "fast": 4.0 + i, "spread": 70.0})
	_shake(at, SHAKE_MIDDLE if last else SHAKE_SMALL)
	if i == 0 or last:
		shock(at, 1.7 if last else 0.9, hue, 0.35)
	if last:
		lamp(over(at, 1.0), Color(1.0, 0.82, 0.45), 6.0, 4.5, 0.45)


# --- the husk --------------------------------------------------------------------------------------------------------------------------------

## The husk of `p`, whom `at` (world px) is drawn at, as it is now: a rim of light round him while he has it on. `a`: the fight shown (null: none).
func husk(p: Player, at: Vector2, a: Arena) -> void:
	var on: bool = p.skills.husk > 0 and p.is_visible_in_tree()
	if not on and _husk == null:
		_husks_struck = p.skills.sheds
		return
	home = null
	var hue: Vector3 = PALE * (0.45 if p.skills.husk <= HUSK_WARNS and p.skills.husk / 4 % 2 == 0 else 1.0)
	if on:
		if _husk == null:
			_husk = shade(p.character, at, PALE)
			_fade(_husk, 0.0, 1.0, 0.2)
			bits(over(at, 0.6), 18, Color(0.8, 1.6, 2.0), 0.5, {"box": Vector3(0.5, 0.7, 0.2), "g": 0.0, "slow": 0.2, "fast": 1.0, "radial": -3.0})
		_dress(_husk, p.character, hue)
		var sway: float = sin(p.skills.husk * HUSK_SWAYS / Config.NET_TICK_RATE) * HUSK_SWAY * PX
		_husk.position = over(at) + MapCam.now.turned(Vector3(sway, 0.0, -HUSK_BEHIND))
		_husk.scale = Vector3(HUSK_BIG, HUSK_BIG, 1.0)
	if p.skills.sheds != _husks_struck:
		_husks_struck = p.skills.sheds
		if _husk != null:
			_flung(at, a)
	elif not on:
		_sunk(at)


## It is struck in his place: flung away from the nearest foe, over him, and falls to pieces; the ring is as wide as the foes start back.
func _flung(at: Vector2, a: Arena) -> void:
	var n: Node3D = _husk
	_husk = null
	var away: Vector2 = Vector2.LEFT
	var near: float = INF
	for h: HereticSim in (a.heretics if a != null else [] as Array[HereticSim]):
		if h.alive() and h.pos.distance_to(at) < near and h.pos != at:
			near = h.pos.distance_to(at)
			away = (at - h.pos).normalized()
	n.position = over(at) + MapCam.now.turned(Vector3(0.0, 0.0, 0.06))
	for card: Node in n.get_children():
		(card as MeshInstance3D).set_instance_shader_parameter(&"hue", PALE * 2.0)
	ease_to(n, ^"position", over(at + away * HUSK_FLUNG, 0.1) + MapCam.now.turned(Vector3(0.0, 0.0, 0.06)), HUSK_FALLS * 0.7)
	ease_to(n, ^"rotation:z", -1.1 if away.x >= 0.0 else 1.1, HUSK_FALLS, Tween.TRANS_QUAD, Tween.EASE_IN)
	_fade(n, 1.0, 0.0, HUSK_FALLS * 0.6, HUSK_FALLS * 0.4)
	drop(n, HUSK_FALLS + 0.05)
	bits(over(at, CHEST), 34, Color(1.1, 2.2, 2.6), 0.6, {"box": Vector3(0.4, 0.6, 0.2), "dir": Vector3(away.x, 0.5, away.y), "slow": 1.5, "fast": 5.5, "spread": 60.0})
	shock(at, Skills.num_f(Thief.HUSK, "near_px") * PX, PALE * 1.4, 0.4, true)
	lamp(over(at, 1.0), Color(0.6, 0.9, 1.0), 6.0, 4.5, 0.35)
	_shake(at, SHAKE_SMALL)


## Its time is over: it slips off him to the ground and is gone.
func _sunk(at: Vector2) -> void:
	var n: Node3D = _husk
	_husk = null
	n.position = over(at) + MapCam.now.turned(Vector3(0.0, 0.0, 0.04))
	ease_to(n, ^"scale", Vector3(HUSK_BIG * 1.3, 0.12, 1.0), HUSK_SINKS, Tween.TRANS_QUAD, Tween.EASE_IN)
	_fade(n, 0.8, 0.0, HUSK_SINKS * 0.6, HUSK_SINKS * 0.4)
	drop(n, HUSK_SINKS + 0.05)
	bits(over(at, 0.15), 24, Color(0.45, 0.55, 0.6), 0.7, {"box": Vector3(0.5, 0.08, 0.3), "size": HUSK_SPECK, "g": 0.6, "slow": 0.3, "fast": 1.4, "spread": 85.0, "damp": 2.0,
		"solid": true})
