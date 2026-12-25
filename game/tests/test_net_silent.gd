extends "res://tests/test_net_litany.gd"
## M10b: the prayer session "silent" (tests/test_net_vigil.gd's), in a file of its own so that each prayer file stays far inside the runner's
## 120 s per file. The runner flags of test_net_session.gd apply.


func _run_litany(only: PackedStringArray) -> void:
	if only.is_empty() or only.has("silent"):
		await _session_silent()
