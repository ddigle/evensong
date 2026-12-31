extends SceneTree
## Tells what this machine's picture shows of the village's life in a session (tests/test_net_life.gd), in a game played by its own flags and bot:
##   godot --headless --path game --script res://tests/fixtures/life_driver.gd -- <flags of a host or a guest>
## The picture (View3D), which a game without a window has none of, is put in for it, and once the bot's script is at its last command the player goes
## round with the dancers. The host's day stands still until every game's bot is there and a villager has said hello to it (its marker `met`, in
## --net-out): however slow the machines are, nobody misses the evening. Lines:
##   LIFE bits <r>,<g>,<b> something small flew up (Debris3D.burst with bits), in that colour
##   LIFE own_hop / ally_hop ms=<t>      the local player's figure, another's, was off the ground for the first time in the dance, at the wall clock's <t>
##   LIFE hello id=<villager> far=<px>   that villager said hello here, so far from this machine's own player
##   LIFE together / LIFE odd            both are wholly in the dance and off the ground; or are, and not as high as each other (once each)
##   LIFE clock <ticks> ms=<t>           the day's clock here while the ring turns, twice a second: by it alone the beat goes
##   LIFE feast others=<n>               the village dances, as this machine has it, and so many others are drawn
## The host puts HERB and SHROOM down once a guest is in: nobody saw them made at the start.

const HERB: Vector2i = Vector2i(68, 47)
const SHROOM: Vector2i = Vector2i(57, 49)
const MET: String = "met"
## The day of the host's world: one that ends in a dance (tests/test_net_life.gd asks for it of its seed).
const DAY: int = 3


## The bot of the flags, but for its last command (a wait), which begins as the day goes on: then it goes round with the ring while the village dances.
class Dancer:
	extends NetBot
	var main: Main
	var met: bool = false

	func step(feet: Vector2 = Vector2.ZERO) -> NetBot.Action:
		if index == commands.size() - 1 and main.day_clock.pinned:
			var still: NetBot.Action = NetBot.Action.new()
			still.mouse = feet
			if not met and not main.hello._met.is_empty():
				met = true
				still.mark = MET
			return still
		var a: NetBot.Action = super.step(feet)
		if main.feast and index == commands.size() - 1:
			a.dir = DanceAlong.steer(main.day_clock.ticks, feet, main.world.data.altar_center_px())
		return a


var _said: Dictionary[String, bool] = {}
var _put: bool = false
var _debris: Debris3D
var _greeted: Dictionary[StringName, int] = {}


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
	if main.net.role == NetSession.Role.HOST:
		main.day_clock.pinned = true
		main.world_progress().day = DAY
	while is_instance_valid(main):
		if view.debris != _debris and view.debris != null:  # another one with each map, and with the world a guest is sent
			_debris = view.debris
			_debris.child_entered_tree.connect(_on_debris)
		_look(main)
		await physics_frame


func _on_debris(n: Node) -> void:
	var p: GPUParticles3D = n as GPUParticles3D
	if p != null and p.draw_pass_1 in [Debris3D._box, Debris3D._quads.get(View3D.Bit.CHIP)]:  # the second in a picture of whole dots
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
	if main.net.role == NetSession.Role.HOST and main.day_clock.pinned and _all_met(CliOptions.current()):
		main.day_clock.pinned = false
		main.net.host._phase_sent = -1  # the guests hear of the hour with the next world message
	for id: StringName in main.hello._met:
		if _greeted.get(id, -2) != main.hello._met[id]:
			_greeted[id] = main.hello._met[id]
			for v: VillagerView in main.folk.views:
				if is_instance_valid(v) and v.id == id:
					print("LIFE hello id=%s far=%.0f" % [id, v.position.distance_to(main.player.sim_position)])
	if main.player.character.rig.position.y < 0.0:
		_once("own_hop")
	for p: Player in others:
		if p.character.rig.position.y < 0.0:
			_once("ally_hop")
		var his: DanceAlong = main._along_too.get(p.get_instance_id())
		if his != null and his._much >= 1.0 and main.along._much >= 1.0:
			if p.character.rig.position.y != main.player.character.rig.position.y:
				_once("odd")
			elif p.character.rig.position.y < 0.0:
				_once("together")
	if main.feast:
		_once("feast others=%d" % others.size())
		if main.day_clock.ticks >= Feast.TURNS_FROM and Engine.get_physics_frames() % 30 == 0:
			print("LIFE clock %d ms=%d" % [main.day_clock.ticks, _ms()])


func _all_met(o: CliOptions) -> bool:
	var met: int = 0
	for file: String in DirAccess.get_files_at(o.net_out):
		met += int(file.ends_with("." + MET + ".marker"))
	return met > o.net_expect


func _once(what: String) -> void:
	if not _said.has(what):
		_said[what] = true
		print("LIFE %s ms=%d" % [what, _ms()])


static func _ms() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)
