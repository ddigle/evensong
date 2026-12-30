extends "film.gd"
## The circles a boss puts down (the leader's burn, the saint's scatter and slam), in the same moments, each look one more step from what was: their second ring within was
## taken for the edge of what fills them, and the player's own ring lies where they are half full.
## Pictures: OUT/<attack>_<side>_<tick>_<look>.png, and OUT/none<attack>_<side>.png with nothing on the ground.

## The look's letter: whether the ring within is drawn, whether the player's own rests in a boss's circle, whether the notches light up one after the other.
const LOOKS: Dictionary[String, Array] = {"a": [1.0, false, 0.0], "b": [0.0, false, 0.0], "c": [0.0, true, 0.0], "d": [0.0, true, 1.0]}


func _take(name: String, p: Player) -> void:
	if name.begins_with("none"):
		await super(name, p)
		return
	var warn: DeepWarn = View3D.live.delve.warn if View3D.live.delve != null else null
	if warn == null:
		return
	for look: String in LOOKS:
		var m: ShaderMaterial = warn.material_override
		m.set_shader_parameter(&"within", LOOKS[look][0])
		DeepWarn.own_rests = LOOKS[look][1]
		m.set_shader_parameter(&"clock", LOOKS[look][2])
		warn.follow(_main.arenas[_main.current_map], p.sim_position)
		await super("%s_%s" % [name, look], p)
