extends "res://tests/base_test.gd"
## Runner self-test fixture (tests/test_core.gd runs the runner on it alone). Not a game test. Expected: FAIL (cut off), exit 1.


func run() -> Array[String]:
	tree.quit()
	await tree.create_timer(30.0).timeout
	return failures
