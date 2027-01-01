class_name HostWait
extends Node2D
## One line in the middle of the guest's screen, from when the host's machine has been silent for Config.NET_WAIT_TICKS until its first word (a child of Hud,
## over all it draws). Without it nothing tells a friend's game that stands still from foes that wait: what the host decides stays as it was last told, friends
## and foes in their last pose and blows that take nothing off, while the guest himself still walks (his steps are his own machine's guess).
## It stands, it does not fade: a note would be gone before the host is back. Under all that the top middle ever holds, over the guest's head.

const WORDS: String = "방을 연 친구의 답을 기다립니다"
const GAP: int = 4


func _init() -> void:
	name = &"HostWait"
	visible = false


func show_wait(on: bool) -> void:
	visible = on
	if on:
		position = Vector2(top_middle(Vector2i(get_viewport_rect().size)))


## Where the line's top middle stands in a view of `view` px.
static func top_middle(view: Vector2i) -> Vector2i:
	return Vector2i(view.x / 2, Hud.centre_stack_end(true, true) + GAP)


func _draw() -> void:
	draw_rect(Rect2(Hud.mid_plate(Vector2i.ZERO, WORDS)), Hud.FILL)  # solid: words of a panel or of one who is down may lie under it
	UiText.draw(self, Vector2i.ZERO, WORDS, UiText.GOLD, 1)
