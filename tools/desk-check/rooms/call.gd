extends "film.gd"
## Films a boss called back in a session (docs/design/foes.md §3) on both screens. For call.txt, two lines that start together:
##   script|call.gd|--host=24662 --net-start=1 --class=paladin --test-no-creatures --weather=clear --bot=wait:99999
##   script|call2.gd|--join=127.0.0.1:24662 --class=archer --weather=clear --bot=wait:99999
## Both stand by a relic bench with money for a call, the leader killed before. The guest pays first, then the host; the guest stays up as it is killed.
## Pictures, OUT/<host | client>_<row | stands | paid | asleep | won>_<ticks since it was told here>.png: row: the guest's panel; stands, paid: who called it and
## who joined, on both screens, the panel's row after it; asleep: both before the boss, whole and asleep in its room; won: its fall, on the host's
## screen in the room, on the guest's up on the surface with whose share lies there.

const LEADER: StringName = Config.CALL_LEADER


func _play() -> void:
	var data: WorldData = _main.world.data
	var bench: Vector2i = data.altar_rect.position + Vector2i(-1, 6)
	var host: SessionHost = _main.net.host
	if _who == "host":
		for x: int in Config.RELIC_BENCH_FOOTPRINT.x:
			host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, bench + Vector2i(x, 0), WorldData.PLACEABLE_RELIC), Config.MAP_SURFACE)
		host.world_progress().defeat_boss()
		var f: BossFight = host.boss_fight()
		f.sim.state = BossSim.State.DEAD
		f.sim.state_ticks = NetProtocol.boss_death_ticks()
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			m.player.teleport(Arena.spawn_feet(bench + Vector2i(0 if m == _main.net.local else 1, 1)))
			m.player.inventory.add(ItemDB.MONEY, 100)
			m.inventory_dirty = true
	await _wait(400)  # what the first kill says has gone
	if _who == "client":
		await _pay("row")
	await _film(NetProtocol.Note.CALL_STANDS, "stands", [10])
	if _who == "host":
		await _wait(200)
		await _pay("row")
	await _film(NetProtocol.Note.CALL_PAID, "paid", [10])
	await _wait(120)
	_main.close_crafting()
	if _who == "host":
		await _wait(60)
		_down([_main.net.local, _main.net.members[1]])
	await _wait(300 if _who == "client" else 240)
	await _shot("%s_asleep_0" % _who)
	print("FILM %s: boss %s hp %d called %s, paid %s" % [_who, BossSim.STATE_NAMES[_main.boss_fight().sim.state], _main.boss_fight().sim.hp, _main.boss_fight().called,
		_main.world_progress().paid])
	if _who == "host":
		await _wait(60)
		_up_again()
		await _wait(120)
		var f2: BossFight = host.boss_fight()
		f2.wake(host.players_on(Config.MAP_DUNGEON))
		f2.hit(f2.sim.hp, _main.player.get_instance_id())
	await _film(NetProtocol.Note.CALL_WON, "won", [10, 90])
	print("FILM %s: ore %d, money %d, paid %s" % [_who, _main.player.inventory.count_of(&"ore_iron"), _main.player.inventory.count_of(ItemDB.MONEY), _main.world_progress().paid])


## The guest who paid goes up before it falls.
func _up_again() -> void:
	_main.net.host.move_to_map(_main.net.members[1], Config.MAP_SURFACE)


func _down(who: Array[NetMember]) -> void:
	var host: SessionHost = _main.net.host
	var f: BossFight = host.boss_fight()
	var gate: Vector2i = f.room.home_tile
	for d: Vector2i in BossRoom.doorways(f.data, f.room.walk):
		for step: Vector2i in DungeonGen.STEPS:
			if not f.room.holds(Arena.spawn_feet(d + step)) and not Arena.terrain_blocked(f.data, d + step):
				gate = d + step  # on its floor they would wake it: it is seen asleep from the door
	for m: NetMember in who:
		host.move_to_map(m, Config.MAP_DUNGEON)
		m.player.teleport(Arena.spawn_feet(gate))


## The relic bench's panel opened, a picture of the call's row, and the row pressed.
func _pay(name: String) -> void:
	_main.open_crafting(Crafting.station_near(_main.player.data, _main.player.sim_position))
	await _wait(6)
	var rows: Array[Crafting.Recipe] = _main.hud.crafting.recipes
	var i: int = rows.find(Crafting.recipe(LEADER))
	print("FILM %s: row %d of %d, %s" % [_who, i, rows.size(), Crafting.refusal(Crafting.recipe(LEADER), _main.player.class_id(), _main.player.inventory, _main.world_progress())])
	_main.hud.crafting.selected = i
	_main.hud.crafting.refresh()
	await _wait(2)
	await _shot("%s_%s_0" % [_who, name])
	_main.craft_row(i)
