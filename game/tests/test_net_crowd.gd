extends "res://tests/test_net_herd.gd"
## M11c: the session "herd" (every creature of the caps around the players, its traffic), in a file of its own so that both files stay far
## inside the runner's 120 s. The session is tests/test_net_herd.gd's.


func _run_sessions(only: PackedStringArray) -> void:
	if only.is_empty() or only.has("herd"):
		await _session_herd()
