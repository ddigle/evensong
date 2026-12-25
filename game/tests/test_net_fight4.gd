extends "res://tests/test_net_fight.gd"
## M4b, M4-fix: the other two combat sessions: "fight4" (four players in one fight) and "fightlag" (a lagging, lossy client struck while it
## stands still). The sessions are tests/test_net_session.gd's; --net-sessions=fight4 or fightlag runs one of them.


func _run_sessions(only: PackedStringArray) -> void:
	if only.is_empty() or only.has("fight4"):
		await _session_fight4()
	if only.is_empty() or only.has("fightlag"):
		await _session_fightlag()
