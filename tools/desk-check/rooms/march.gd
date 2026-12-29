extends "film.gd"
## Films the heretics' procession (docs/design/foes.md, 발굴 3) on both screens. For march.txt, two lines that start together:
##   script|march.gd|--host=24665 --net-start=1 --class=paladin --test-no-creatures --weather=clear --bot=wait:99999
##   script|march2.gd|--join=127.0.0.1:24665 --class=archer --weather=clear --bot=wait:99999
## Pictures, OUT/<host | client>_<comes>_10: dusk, the words that they come and from where; <prays>_<10 | 300 | 900>: the priest at prayer in the night, the
## guards' torches round him, his ring closing and his halo; <done>_<10 | 60>: the land round him gone to ash, the same tiles on both screens.


func _play() -> void:
	var host: SessionHost = _main.net.host if _who == "host" else null
	var a: Arena = host.arenas[Config.MAP_SURFACE] if host != null else null
	if host != null:
		await _wait(600)  # the other window is up
		a.spawning = false
		a.heretics.clear()
		host.world_progress().day = Config.PROCESSION_FROM_DAY
		while not Procession.comes(a.data.world_seed, host.world_progress().day):
			host.world_progress().day += 1
		host.day.set_ticks(Config.DAY_TICKS - Config.DUSK_TICKS - 1)
	await _film(NetProtocol.Note.PROCESSION_COMES, "comes", [10])
	if host != null:
		await _wait(240)
		host.day.set_ticks(Config.DAY_TICKS + 60)
		a.elite_rest = 0
		a.spawning = true  # or no procession is stepped either
		a.spawn_timer = -100000  # and nobody else comes
		var by: Vector2 = a.procession.march_for_test(a, a.data.world_seed)
		for slot: int in _main.net.slots():
			_main.net.members[slot].player.teleport(by)
	await _film(NetProtocol.Note.PROCESSION_PRAYS, "prays", [10, 300, 900])
	if host != null:
		a.procession.prayed = Config.PROCESSION_PRAYER_TICKS - 60
	await _film(NetProtocol.Note.PROCESSION_DONE, "done", [10, 60])
	print("FILM %s ash %d" % [_who, Procession.ash_taken(_main.world.data)])
