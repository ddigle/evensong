extends "res://tests/base_test.gd"
## Runner self-test fixture (tests/test_core.gd runs the runner on this folder). Not a game test. Expected: FAIL (past the runner's --timeout), and it
## never wakes afterwards: its node is freed by then, and a line of its own would show that it went on.


func run() -> Array[String]:
	var node: Node = add_node(Node.new())
	while is_instance_valid(node):
		await await_frames(2)
		await tree.physics_frame
	print("EVENSONG_FIXTURE woke after its cleanup")
	return failures
