extends "film.gd"
## The word over the head of who has got out of nothing yet (FirstDodge), from the leader's first sign under him till it goes, and what he is told up again
## on the surface after a fall there. Pictures: OUT/word_<ticks since the sign began>.png (the blow lands at 36), word_out.png (he has stepped out of the
## next one), word_note.png.

const TICKS: Array[int] = [2, 11, 26, 40, 90]


func _init() -> void:
	_of = "word"


func _film(f: BossFight, p: Player, attack: int, _kind: String) -> void:
	await _stand(f, p, SIDES["south"] * FAR[attack], 200)
	f.begin_attack(attack, p, [p])
	var from: int = Engine.get_physics_frames()
	for tick: int in TICKS:
		while Engine.get_physics_frames() < from + tick:
			_keep(f, p)
			await physics_frame
		await _shot("word_%02d" % tick, f, p)
		from = Engine.get_physics_frames() - tick
	f.begin_attack(attack, p, [p])
	for i: int in 6:
		await physics_frame
	p.teleport(f.sim.home + Vector2(0, 60))
	for i: int in 6:
		await physics_frame
	await _shot("word_out", f, p)
	_main.first_dodge.knows = false
	_main.travel(Config.MAP_SURFACE)
	_main._leader_lack = &"armor_t1"
	_main._leader_fell = true
	for i: int in 120:
		await physics_frame
	await _shot("word_note", f, p)
