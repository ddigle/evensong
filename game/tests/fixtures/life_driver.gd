extends SceneTree
## Tells what this machine's picture shows of the village's life in a session (tests/test_net_life.gd), in a game played by its own flags and bot:
##   godot --headless --path game --script res://tests/fixtures/life_driver.gd -- <flags of a host or a guest>
## The picture (View3D), which a game without a window has none of, is put in for it, and once the bot's script is at its last command the player goes
## round with the dancers. Lines:
##   LIFE bits <r>,<g>,<b> something small flew up (Debris3D.burst with bits), in that colour
##   LIFE own_hop / ally_hop ms=<t>      the local player's figure, another's, was off the ground for the first time in the dance, at the wall clock's <t>
##   LIFE clock <ticks> ms=<t>           the day's clock here during the dance, twice a second: by it alone the beat goes
##   LIFE feast others=<n>               the village dances, as this machine has it, and so many others are drawn
## The host puts HERB and SHROOM down once a guest is in: nobody saw them made at the start.

const HERB: Vector2i = Vector2i(70, 49)
const SHROOM: Vector2i = Vector2i(57, 49)


## The bot of the flags, but for its last command (a wait): then it goes round with the ring while the village dances.
class Dancer:
	extends NetBot
	var main: Main

	func step(feet: Vector2 = Vector2.ZERO) -> NetBot.Action:
		var a: NetBot.Action = super.step(feet)
		if main.feast and index == commands.size() - 1:
			a.dir = DanceAlong.steer(main.day_clock.ticks, feet, main.world.data.altar_center_px())
		return a


var _said: Dictionary[String, bool] = {}
var _put: bool = false
var _debris: Debris3D


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	var main: Main = current_scene
	var view: View3D = View3D.new(main)
	main.add_child(view)
	var dancer: Dancer = Dancer.new()
	dancer.main = main
	dancer.parse(CliOptions.current().bot)
	main.net.bots.bot = dancer
	while is_instance_valid(main):
		if view.debris != _debris and view.debris != null:  # another one with each map, and with the world a guest is sent
			_debris = view.debris
			_debris.child_entered_tree.connect(_on_debris)
		_look(main)
		await physics_frame


func _on_debris(n: Node) -> void:
	var p: GPUParticles3D = n as GPUParticles3D
	if p != null and p.draw_pass_1 == Debris3D._box:
		_tell_bits.call_deferred(p)  # it has its colour then


func _tell_bits(p: GPUParticles3D) -> void:
	var tint: Vector3 = p.get_instance_shader_parameter(&"tint")
	var c: Color = Color(tint.x, tint.y, tint.z).linear_to_srgb()
	print("LIFE bits %.2f,%.2f,%.2f" % [c.r, c.g, c.b])


func _look(main: Main) -> void:
	var others: Array[Node] = main.world.entities.get_children().filter(func(n: Node) -> bool: return n is Player and n != main.player)
	if main.net.role == NetSession.Role.HOST and not _put and not others.is_empty():
		_put = true
		main.net.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, HERB, WorldItems.value_of(&"wild_healing")))
		main.net.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, SHROOM, WorldItems.value_of(&"mushroom_c")))
	if main.player.character.rig.position.y < 0.0:
		_once("own_hop")
	for p: Player in others:
		if p.character.rig.position.y < 0.0:
			_once("ally_hop")
	if main.feast:
		_once("feast others=%d" % others.size())
		if Engine.get_physics_frames() % 30 == 0:
			print("LIFE clock %d ms=%d" % [main.day_clock.ticks, _ms()])


func _once(what: String) -> void:
	if not _said.has(what):
		_said[what] = true
		print("LIFE %s ms=%d" % [what, _ms()])


static func _ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)
