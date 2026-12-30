extends "film.gd"
## Under five players' skills on a boss, is it still seen where the next blow comes down? film.gd's fight and rounds (quiet: the same moment with no skill), and for
## each picture where on it the ground is that will be struck and where not, by the signs' own shapes (DeepSign.covers): numbered spots are laid on both
## pictures of a pair afterwards, and people say which of them are not to be stood on. Pictures: OUT/<class>_<fight>_<quiet|one|two>_up_<ticks>.png.
## Words: OUT/crowd_<class>_<fight>.txt, "SPOTS <picture> <x>,<y>,<in it>,<px east of the boss's place>,<px south of it> ...".

const STEP: int = 10
const FAR: int = 90
const EDGE_PX: float = 5.0  ## nearer to an edge than this no spot is asked about


## Of the short blow the first and the last of its warning, of the others the time when all five skills are down.
func _ages() -> PackedInt32Array:
	return [20, 34] if _fight == "cleave" else [34, 46]


## The fires come under the same three, whoever has hit him harder.
func _danger(a: Arena) -> void:
	for i: int in _all.size():
		_boss().sim.threat[_all[i].get_instance_id()] = 1000 - i
	super(a)


func _shot(name: String, a: Arena) -> void:
	if not name.contains("_up_"):
		return
	var signs: Array[DeepSign] = DeepWarn.signs(a)
	var home: Vector2 = _boss().sim.home
	var line: String = "SPOTS %s" % name
	for y: int in range(-FAR, FAR + 1, STEP):
		for x: int in range(-FAR, FAR + 1, STEP):
			var at: Vector2 = home + Vector2(x, y)
			var is_in: bool = _struck(signs, at)
			var clear: bool = Movement.can_stand(a.data, at)
			for k: int in 8:
				clear = clear and _struck(signs, at + Vector2.from_angle(TAU * k / 8.0) * EDGE_PX) == is_in
			if clear:
				var s: Vector2 = _ground_px(at)
				line += " %d,%d,%d,%d,%d" % [s.x, s.y, int(is_in), x, y]
	_say(line)
	await super(name, a)


static func _struck(signs: Array[DeepSign], at: Vector2) -> bool:
	return signs.any(func(s: DeepSign) -> bool: return s.covers(at))


## Where in the saved picture the bare ground at `p` is (_at is about a figure's waist).
func _ground_px(p: Vector2) -> Vector2:
	var v: View3D = View3D.live
	if v == null:
		return p
	return v.cam.unproject_position(v.ground.at(p) + v.position) * root.get_final_transform().get_scale()  # the texture's size says too much (View3D)
