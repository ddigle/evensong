extends SceneTree
## Tells what this machine's picture shows of the sparrows in the trees in a session (tests/test_net_life.gd), in a game played by its own flags and bot:
##   godot --headless --path game --script res://tests/fixtures/birds_driver.gd -- <flags of a host or a guest>
## The host puts a tree by either player's place, each with something to pick a way off (TREES). Each bot's last three commands are its aim at its tree, its blow
## and the look after it: it waits before them, the axe in its hand, till every machine shows sparrows in both trees (the marker `perched`, in --net-out). Lines:
##   BIRDS flew <tree> to <tile>   the sparrows of that tree set out for that tile here

## The day of the host's world, and by a tile it has drawn (TreeBirds.drawn; tests/test_net_life.gd asks for it of its seed) where its tree leads.
const DAY: int = 3
const TREES: Dictionary[Vector2i, Vector2i] = {Vector2i(69, 51): Vector2i(77, 51), Vector2i(59, 51): Vector2i(50, 51)}
const PERCHED: String = "perched"


class Feller:
	extends NetBot
	var main: Main
	var view: View3D
	var told: bool = false

	func step(feet: Vector2 = Vector2.ZERO) -> NetBot.Action:
		if index != commands.size() - 3:
			return super.step(feet)
		var still: NetBot.Action = NetBot.Action.new()
		still.mouse = feet
		var bag: Inventory = main.player.inventory
		for i: int in Config.HOTBAR_SLOTS:
			var s: ItemStack = bag.stack_at(i)
			if s != null and s.id == Forest.AXE:
				if bag.selected != i:
					still.op = NetProtocol.InputFrame.new()
					still.op.op = NetProtocol.Op.SELECT
					still.op.slot = i
				elif not told and _sit():
					told = true
					still.mark = PERCHED
				elif told and _all_told():
					return super.step(feet)
				return still
		return still

	func _sit() -> bool:
		return view.wild != null and TREES.keys().all(func(c: Vector2i) -> bool:
			var flock: Array[Wild3D.Beast] = view.wild.beasts.filter(func(b: Wild3D.Beast) -> bool: return b.herd == c + Wild3D.TREE_KEY)
			return not flock.is_empty() and flock.all(func(b: Wild3D.Beast) -> bool: return b.doing == Wild3D.Doing.REST and b.up > 0.0))

	func _all_told() -> bool:
		var o: CliOptions = CliOptions.current()
		var n: int = 0
		for file: String in DirAccess.get_files_at(o.net_out):
			n += int(file.ends_with("." + PERCHED + ".marker"))
		return n >= TREES.size()


var _said: Dictionary[Vector2i, bool] = {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_go()


func _go() -> void:
	while not current_scene is Main or (current_scene as Main).player == null:
		await process_frame
	var main: Main = current_scene
	if main.net.role == NetSession.Role.HOST:
		main.world_progress().day = DAY
		for c: Vector2i in TREES:
			main.net.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_TREE))
			main.net.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, TREES[c], WorldItems.value_of(&"wild_healing")))
	var view: View3D = View3D.new(main)
	main.add_child(view)
	var feller: Feller = Feller.new()
	feller.main = main
	feller.view = view
	feller.parse(CliOptions.current().bot)
	main.net.bots.bot = feller
	while is_instance_valid(main):
		if view.wild != null:
			for key: Vector2i in view.wild._trees:
				var to: Vector2i = view.wild._trees[key]
				if to != TreeBirds.NOWHERE and not _said.has(key):
					_said[key] = true
					print("BIRDS flew %s to %s" % [key - Wild3D.TREE_KEY, to])
		await process_frame
