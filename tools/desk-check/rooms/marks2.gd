extends "marks.gd"
## The guest's window: it may start some seconds late, so it looks for the three tricks at once until the prayer is told.
func _play() -> void:
	var seen: Dictionary[StringName, bool] = {}
	for i: int in 3600:
		if _told.has(NetProtocol.Note.CHAPEL_SEEN):
			break
		for h: HereticSim in _main.arena_here().heretics if _main.arena_here() != null else [] as Array[HereticSim]:
			if TRICKS.has(h.kind) and not seen.has(h.kind) and h.trick_fill() > 0.6:
				seen[h.kind] = true
				print("FILM %s %s: %s, fill %.2f, marks %s" % [_who, h.kind, h.describe(), h.trick_fill(), _main.arena_here().trick_marks(h)])
				await _shot("%s_%s" % [_who, h.kind])
				break
		await _turn()
	await _film(NetProtocol.Note.CHAPEL_SEEN, "seen", [10, 300, 600])
	await _film(NetProtocol.Note.CHAPEL_DONE, "done", [10])
