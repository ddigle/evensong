extends "film.gd"
## Films the one who runs for help (docs/design/foes.md, 발굴) on both screens. For runner.txt, two lines that start together:
##   script|runner.gd|--host=24661 --net-start=1 --class=paladin --test-no-creatures --weather=clear --bot=wait:99999
##   script|runner2.gd|--join=127.0.0.1:24661 --class=archer --weather=clear --bot=wait:99999
## Pictures, OUT/<host | client>_<runs | came>_<ticks since it was told here>.png: runs: he shouts, the "!" over him, then he is off; came: he got there.

func _play() -> void:
	if _who == "host":
		var host: SessionHost = _main.net.host
		var a: Arena = host.arenas[Config.MAP_DUNGEON]
		for slot: int in _main.net.slots():
			host.move_to_map(_main.net.members[slot], Config.MAP_DUNGEON)
		await _wait(60)
		var at: Vector2 = a.runner.end_of_fight_for_test(a)
		for slot: int in _main.net.slots():
			var p: Player = _main.net.members[slot].player
			var by: Vector2 = at + (Vector2.ZERO if p == _main.player else Vector2(0.0, 12.0))
			p.teleport(by if Movement.can_stand(a.data, by) else at)
	await _film(NetProtocol.Note.RUNNER_RUNS, "runs", [6, 40, 80, 110, 150])
	await _film(NetProtocol.Note.RUNNER_CAME, "came", [6, 200, 400])
