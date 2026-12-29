extends "film.gd"
## Films the sealed tomb (docs/design/foes.md, 발굴 5) opened by a guest, on both screens. For tomb.txt, two lines that start together:
##   script|tomb.gd|--host=24660 --net-start=1 --class=paladin --test-no-creatures --weather=clear --bot=wait:99999
##   script|tomb2.gd|--join=127.0.0.1:24660 --class=archer --weather=clear --bot=wait:99999
## Pictures, OUT/<host | client>_<warned | opened | root | won>_<ticks since it was told here>.png: warned: the guest's own words on his screen, his name on
## the host's; opened: the candles out, the hounds coming up; root: it is up; won: the empty tomb and what lies before it.

func _play() -> void:
	var host: SessionHost = _main.net.host
	if _who == "host":
		var t: Tomb = host.arenas[Config.MAP_DUNGEON2].tomb
		for slot: int in _main.net.slots():
			var m: NetMember = _main.net.members[slot]
			host.move_to_map(m, Config.MAP_DUNGEON2)
			m.player.teleport(Arena.spawn_feet(Vector2i(t.rect.position.x + (2 if m == _main.net.local else 1), t.rect.end.y)))
	await _wait(120)
	if _who == "client":
		var at: Rect2i = Tomb.on(_main.player.data)
		_main.net.bots.bot.parse("aimat:%d,%d;wait:99999" % [at.position.x + 1, at.end.y - 1])
		await _wait(10)
		print("FILM client reads %s" % [_main.prompt_for(_main.player)])
		_main.pick_up()
	await _film(NetProtocol.Note.TOMB_WARNED, "warned", [6])
	if _who == "client":
		await _wait(Tomb.SURE_FROM_TICKS)
		print("FILM client reads %s" % [_main.prompt_for(_main.player)])
		_main.pick_up()
	await _film(NetProtocol.Note.TOMB_OPENED, "opened", [6, 100, 130, 170, 260])
	for i: int in 3000:
		if _main.arena_here().heretics.any(func(h: HereticSim) -> bool: return h.kind == HereticSim.ROOT and h.alive()):
			break
		if _who == "host" and i % 60 == 59 and host.arenas[Config.MAP_DUNGEON2].tomb._rising == 0:
			_fell(host.arenas[Config.MAP_DUNGEON2].tomb.pack)
		await _turn()
	await _wait(60)
	await _shot("%s_root_60" % _who)
	if _who == "host":
		await _wait(120)
		_fell([host.arenas[Config.MAP_DUNGEON2].tomb.root])
	await _film(NetProtocol.Note.TOMB_WON, "won", [10])
