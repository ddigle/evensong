extends "res://tests/base_test.gd"
## M4b: combat in sessions, in one process: the real SessionHost and SessionClient flows, the host's
## messages captured and delivered to real clients in order, the clients' input packets back to the host,
## optionally with a fixed one-way delay (tests/test_net_session.gd runs real sessions; tests/test_net_fight.gd
## the combat ones).
##   - the host's checks against a malicious client: an attack from far away (from where the host has the
##     player, the reach and the target tile), too fast (one action at a time), while down (every tile
##     request "down", no dash, no move), a revive from too far, another map's bag ("wrong map")
##   - flows: two players fight one heretic and see the same HP at every batch; a client's arrows kill a
##     heretic (shot events); a client goes down and the host revives it, the reverse, and a cleric's
##     instant revive; death -> the bag -> another player takes it, the respawn at the altar predicted
##     exactly; a client breaks the shrine and heretics still come to the dungeon, a late joiner of the
##     dungeon gets it broken; a surface player gets no dungeon enemy or shot message; a late joiner mid-
##     fight gets the heretic, its wind-up and the downed player; four players fight two heretics with a
##     delay and all agree
##   - the telegraph against the one-way delay: how late after the wind-up appears a dash still dodges
##     (README "M4b 판정"), with and without the fresh wind-up
##   - the host's own clock for a silent client: its invulnerability ends and its down time runs out

const SEED: int = Config.DEFAULT_SEED
## The fight spot on the seed-1 surface: 13 tiles south of the altar's centre (outside the light).
const FIGHT_OFFSET: Vector2 = Vector2(0, 208)
const WEAPON_SLOT: int = Config.START_WEAPON_SLOT
## M13b: the rig's host allows two players of one class (--test-duplicate-classes): these files were written before ● R54. tests/
## test_net_saves.gd sets it false and checks the rule.
var rig_duplicates: bool = true
## The host was started with --test-choice (NetSession.choice_on).
var rig_choice: bool = false
## 2-4a: the rig's surface keeps its tiles (--test-no-spread); tests/test_net_kinds.gd turns the corruption and its small shrines on.
var rig_spread: bool = false
## 2-4b: the rig's host and clients have the second dungeon too, as every real one (Main._add_dungeon2); off, the two maps these files were
## written with (the seed's second dungeon takes about 0.1 s to make).
var rig_dungeon2: bool = false
## And the third.
var rig_dungeon3: bool = false
## The world a rig's host has.
var rig_seed: int = SEED
## With it: the second dungeon has its tomb, as a real host's (Main._add_dungeon2).
var rig_tomb: bool = false


## A NetSession whose messages are captured instead of sent: [peer, kind, payload].
class CaptureSession:
	extends NetSession
	var wire: Array[Array] = []
	## format-29 (review): every entry this machine said (collection_grew) from its first message on, as "id place". A listener a test connects
	## after _join misses what the welcome's own messages would have said.
	var grew: PackedStringArray = []

	func _init() -> void:
		super()
		collection_grew.connect(func(id: StringName, at: int) -> void: grew.append("%s %d" % [id, at]))

	func send_world(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "world", payload])

	func send_welcome(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "welcome", payload])

	func send_joined(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "joined", payload])

	func send_left(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "left", payload])

	func send_refused(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "refused", payload])

	func send_edit(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "edit", payload])

	func send_inventory(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "inventory", payload])

	func send_map_entry(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "map", payload])

	func send_state(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "state", payload])

	func send_keyframe(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "keyframe", payload])

	func send_enemies(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "enemies", payload])

	func send_enemy_keyframe(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "enemy_key", payload])

	func send_shots(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "shots", payload])

	func send_skills(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "skills", payload])  # M9c

	func send_prayer(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "prayer", payload])  # M10b

	## M11 review: what it logged, as "event text".
	var logged: PackedStringArray = []

	func log_event(event: String, text: String) -> void:
		logged.append("%s %s" % [event, text])
		super(event, text)

	func send_wild(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "wild", payload])  # M11c

	func send_wild_keyframe(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "wild_key", payload])

	func send_tally(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "tally", payload])

	func send_world_rows(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "rows", payload])  # format-29: the collection message

	func send_worn(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "worn", payload])  # format-29: a player's worn look

	func send_your_elite(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "elite", payload])

	func send_go(peer: int) -> void:
		wire.append([peer, "go", PackedByteArray()])

	func send_finish(peer: int) -> void:
		wire.append([peer, "finish", PackedByteArray()])

	func send_input(payload: PackedByteArray) -> void:
		wire.append([1, "input", payload])

	func send_hello(payload: PackedByteArray) -> void:
		wire.append([1, "hello", payload])

	func send_sheet(payload: PackedByteArray) -> void:
		wire.append([1, "sheet", payload])  # M13b: a joiner's character, before its hello

	func send_style(payload: PackedByteArray) -> void:
		wire.append([1, "style", payload])  # 2-4a: a joiner's colours, before its hello

	func send_sign(payload: PackedByteArray) -> void:
		wire.append([1, "sign", payload])  # v21: a joiner's name, before its hello

	func send_roster(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "roster", payload])  # v21

	func send_stash(peer: int, payload: PackedByteArray) -> void:
		wire.append([peer, "stash", payload])  # v21

	func send_done() -> void:
		wire.append([1, "done", PackedByteArray()])

	## Captured messages to `peer` (and forgets them).
	func take_for(peer: int) -> Array[Array]:
		var out: Array[Array] = []
		var rest: Array[Array] = []
		for m: Array in wire:
			var to: int = m[0]
			if to == peer:
				out.append(m)
			else:
				rest.append(m)
		wire = rest
		return out


class OpenTransport:
	extends NetTransport

	var from: Dictionary[int, String] = {}

	func address_of(peer_id: int) -> String:
		return from.get(peer_id, "")

	var probed: Array[int] = []

	func probe(peer_id: int, on: bool) -> void:
		probed.erase(peer_id)
		if on:
			probed.append(peer_id)

	var alive: Array[int] = []

	func answers(peer_id: int) -> bool:
		return alive.has(peer_id)

	func can_send_to(_peer_id: int) -> bool:
		return true


class Client:
	extends RefCounted
	var s: CaptureSession
	var peer: int = 0
	var surface: GameWorld
	var dungeon: GameWorld
	var dungeon2: GameWorld = null  ## 2-4b: with rig_dungeon2
	var dungeon3: GameWorld = null  ## with rig_dungeon3
	## This tick's input (the test sets it; idle when null).
	var action: NetBot.Action
	## Off: the client sends nothing (a silent or gone client).
	var ticking: bool = true
	## Every shot event delivered to it, decoded.
	var shot_events: Array[NetProtocol.ShotEvent] = []
	## Every enemy batch delivered to it (decoded), oldest first.
	var batches: Array[NetProtocol.EnemyBatch] = []
	## M10b: every prayer event delivered to it, decoded.
	var prayer_events: Array[NetProtocol.PrayerEvent] = []
	## M11 review: every creature keyframe delivered to it, decoded.
	var wild_keys: Array[NetProtocol.CreatureBatch] = []


class Rig:
	extends RefCounted
	var s: CaptureSession
	var host: SessionHost
	var surface: GameWorld
	var dungeon: GameWorld
	var dungeon2: GameWorld = null  ## 2-4b: with rig_dungeon2
	var dungeon3: GameWorld = null  ## with rig_dungeon3
	var clients: Array[Client] = []
	## One-way delay in ticks (both ways).
	var delay: int = 0
	## M10-fix: extra ticks the host's prayer messages take on the way down (a lost reliable message's resend; order kept).
	var prayer_extra: int = 0
	## The host's own input this tick (idle when null).
	var action: NetBot.Action
	## Client -> host [due tick, peer, payload] and host -> client [due tick, peer, kind, payload].
	var up: Array[Array] = []
	var down: Array[Array] = []
	## The host's HP of every heretic by host tick (id -> {tick: hp}), for the "same HP" checks.
	var hp_at: Dictionary[int, Dictionary] = {}
	## Most messages (kind -> bytes) to clients, for the traffic estimate.
	var bytes_by_kind: Dictionary[String, int] = {}
	## Audit 12-11 #14 (_stall): 1 = the host stands still (the clients tick, nothing is delivered either way); 2 = it catches up (it ticks,
	## the clients do not, their packets wait: Godot runs the physics ticks before the network is polled). 0 = as always.
	var stall: int = 0
	## The real time (ticks) the host's next tick measures since its last (InputGate.ticks_between); then one again.
	var host_elapsed: float = 1.0


func run() -> Array[String]:
	await _check_malicious()
	await _check_leave_still_connected()
	await _check_select_through_dropout()
	await _check_two_fight_one()
	await _check_late_blow()
	await _check_hand_known()
	await _check_cast_known()
	await _check_dug()
	await _check_arrow_kill()
	await _check_revives()
	await _check_death_bag()
	await _check_shrine_and_maps()
	await _check_pick_points()
	await _check_late_join_mid_fight()
	await _check_four_fight()
	await _check_telegraph_window()
	await _check_near_miss_shown()
	await _check_third_left_behind()
	await _check_silent_client()
	# M4-fix
	await _check_two_revivers()
	await _check_idle_then_hit()
	await _check_trickle_client()
	await _check_burst_client()
	await _check_host_stall_swinging()
	await _check_light_dash()
	await _check_host_stall_then_silent()
	await _check_leave_mid_windup()
	await _check_dungeon_death()
	await _check_respawn_waits_for_stream()
	_check_m12c_boss_on()  # M12c (M12a: none in a session)
	_check_looks()  # 2-4a
	_check_ghost()
	return failures


## M12c (M12a: a session had no boss fight and its host refused the altar upgrade): the host's dungeon arena has the seed's boss fight, its
## standing pillars block the host's dungeon, one world progress on both maps at tier 0 (the radius as before), the surface's arena has none;
## the host's craft path takes the world's progress (no relic: missing, not "no altar"). tests/test_net_boss.gd has the rest.
func _check_m12c_boss_on() -> void:
	var r: Rig = _rig()
	var f: BossFight = r.host.arenas[Config.MAP_DUNGEON].boss
	check(f != null and f.sim != null and f.room.room == BossRoom.for_seed(SEED).room, "M12c: a session's dungeon has the seed's boss")
	check(r.host.arenas[Config.MAP_SURFACE].boss == null, "M12c: the surface has none")
	check(f != null and r.dungeon.data.blockers.size() == f.pillars.size() and f.pillars.size() >= 3, "M12c: its pillars block the host's dungeon")
	check(r.surface.data.progress != null and r.surface.data.progress == r.dungeon.data.progress
		and SafeZone.for_world(r.surface.data).radius == Config.safe_radius_px(), "M12c: one world progress, tier 0: the radius as before")
	var inv: Inventory = r.s.local.player.inventory
	var o: Crafting.Outcome = Crafting.craft(Crafting.recipe(Config.ALTAR_UPGRADE), "paladin", inv, r.host.world_progress())
	check(not o.ok() and o.why != Crafting.WHY_NO_ALTAR and r.host.world_progress().altar_tier == 0, "M12c: the host's upgrade path has the progress")
	_free_rig(r)


## 2-4a: a joiner's look (the style message before its hello): its host player wears it and every player info the host sends carries it; none
## or a bad one is the drawn colours, never a refusal; one from a player already in changes nothing; one whose peer left is forgotten.
## Loop 12-26: a guest whose game died is let in again as soon as its old connection proves dead; one that is alive stays, and the newcomer is
## refused. Nobody else waits for anybody.
func _check_ghost() -> void:
	var r: Rig = _rig()
	r.host.roster.allow_duplicates = false
	var net: OpenTransport = r.s.transport as OpenTransport
	var hello: PackedByteArray = NetProtocol.encode_hello(NetProtocol.class_index("archer"))
	r.host.on_sign(50, NetProtocol.encode_sign("mina"))
	r.host.on_hello(50, hello)
	check(member_of_peer(r, 50) != null, "setup: mina is in, and stands still")
	var her: Player = member_of_peer(r, 50).player
	check(r.host.bodies_on(Config.MAP_SURFACE).has(her.sim_position) and r.host.clients_feet_on(Config.MAP_SURFACE).has(her.sim_position), "she is in the way of what is built")
	her.vitals.life = Vitals.Life.DEAD
	check(not r.host.bodies_on(Config.MAP_SURFACE).has(her.sim_position) and r.host.clients_feet_on(Config.MAP_SURFACE).is_empty()
		and r.host.others_on(Config.MAP_SURFACE, null).size() == r.host.bodies_on(Config.MAP_SURFACE).size(), "dead, waiting for the altar unseen, in nobody's")
	her.vitals.life = Vitals.Life.ALIVE
	# She goes below under a ward: who is there already sees it over her.
	her.skills.ward_pct = 50
	her.skills.ward_ticks = 200
	if check(r.host.arenas.has(Config.MAP_DUNGEON), "setup: the dungeon has its arena"):
		r.host.arenas[Config.MAP_SURFACE].slots[her.get_instance_id()] = member_of_peer(r, 50).slot
		r.host.arenas[Config.MAP_DUNGEON].slots[her.get_instance_id()] = member_of_peer(r, 50).slot
		r.host.move_to_map(member_of_peer(r, 50), Config.MAP_DUNGEON)
		var told: Array[NetProtocol.ShotEvent] = r.host.arenas[Config.MAP_DUNGEON].shot_events
		check(told.size() == 1 and told[0].kind == NetProtocol.ShotEvent.Kind.WARD and told[0].slots == 1 << member_of_peer(r, 50).slot and told[0].ticks == 200,
			"a warded player who comes to a map: those on it are told")
		r.host.move_to_map(member_of_peer(r, 50), Config.MAP_SURFACE)
	r.host.on_sign(52, NetProtocol.encode_sign("yuri"))
	r.host.on_hello(52, hello)
	net.from[54] = "10.0.0.9"
	r.host.on_sign(54, NetProtocol.encode_sign("mina"))
	r.host.on_hello(54, hello)
	check(r.host.refused_ms.has(52) and r.host.refused_ms.has(54) and r.host.held.is_empty() and net.probed.is_empty(),
		"another name, or hers from elsewhere: refused as ever")
	# Her game started twice: the first is alive.
	r.host.on_sign(51, NetProtocol.encode_sign("mina"))
	r.host.on_hello(51, hello)
	check(r.host.held.has(51) and net.probed == [50] and not r.host.refused_ms.has(51), "hers from the same place: it waits, the old connection is asked")
	r.host._admit_held()
	check(r.host.held.has(51) and member_of_peer(r, 50) != null, "it waits on")
	net.alive.append(50)
	r.host._admit_held()
	check(r.host.held.is_empty() and r.host.refused_ms.has(51) and member_of_peer(r, 50) != null and net.probed.is_empty(),
		"the old one answers: it stays, the new one is refused, and the connection is timed as ever again")
	# Two wait and one of them gives up: the other waits on.
	for peer: int in [55, 53]:
		r.host.on_sign(peer, NetProtocol.encode_sign("mina"))
		r.host.on_hello(peer, hello)
	r.host.on_peer_disconnected(55)
	check(r.host.held.keys() == [53] and net.probed == [50], "one of two that wait is gone: still asked")
	# Her game died: no answer.
	net.alive.clear()
	r.host._admit_held()
	check(r.host.held.keys() == [53], "one tick is no silence, however long the host stood still before it")
	r.host.held[53].ticks = int(Config.NET_GHOST_SEC * Config.NET_TICK_RATE)
	r.host._admit_held()
	check(member_of_peer(r, 53) != null and member_of_peer(r, 50) == null and r.host.roster.count() == 2 and r.host.held.is_empty()
		and r.s.names[r.host.roster.slot_of(53)] == "mina", "the old one is dead: she is in, by her name")
	_free_rig(r)


func _check_looks() -> void:
	var r: Rig = _rig()
	var look: int = NetProtocol.look_code(2, 3)
	var styles: Dictionary[int, PackedByteArray] = {40: NetProtocol.encode_style(look), 41: PackedByteArray([255]), 42: PackedByteArray()}
	for peer: int in [40, 41, 42, 43]:
		if styles.has(peer):  # 43 sends none
			r.host.on_style(peer, styles[peer])
		r.host.on_hello(peer, NetProtocol.encode_hello(NetProtocol.class_index("archer")))
		var m: NetMember = member_of_peer(r, peer)
		var want: int = look if peer == 40 else 0
		if check(m != null, "peer %d is let in" % peer):
			check(m.look == want and m.info().look == want and m.player.character.hair_color == NetProtocol.look_hair(want)
				and m.player.character.outfit_color == NetProtocol.look_outfit(want), "peer %d wears look %d" % [peer, want])
	# The welcome the last joiner gets once its world has come.
	var welcome: NetProtocol.Welcome = NetProtocol.decode_welcome(NetProtocol.encode_welcome(r.host._welcome_for(r.host.streams[43])))
	if check(welcome.ok and welcome.players.size() == r.s.members.size(), "the last joiner's welcome reads"):
		var worn: Array[int] = []
		for info: NetProtocol.PlayerInfo in welcome.players:
			worn.append(info.look)
		check(worn.count(look) == 1 and worn.count(0) == worn.size() - 1, "a late joiner's welcome has the first one's look (%s)" % str(worn))
	var bad: int = r.s.bad_messages
	r.host.on_style(40, NetProtocol.encode_style(NetProtocol.look_code(1, 1)))
	check(member_of_peer(r, 40).look == look and r.s.bad_messages == bad + 1, "a look does not change during a session")
	r.host.on_style(50, NetProtocol.encode_style(look))
	r.host.on_peer_disconnected(50)
	check(r.host.pending_styles.is_empty(), "no look is kept for a peer that left")
	_free_rig(r)


# --- the rig ---------------------------------------------------------------------------------------

func _world(map: int, generate: bool) -> GameWorld:
	var w: GameWorld = (load("res://scenes/world.tscn") as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.free_camera = false
	w.map_id = map
	add_node(w)
	if generate:
		w.generate(rig_seed)
	return w


## A host (its own player: `host_class` on spawn slot 0) with both maps; spawns off unless `spawns`;
## `start_hp` = --test-start-hp.
func _rig(host_class: String = "paladin", spawns: bool = false, start_hp: Dictionary[String, int] = {}, creatures: bool = false) -> Rig:
	var r: Rig = Rig.new()
	r.surface = _world(Config.MAP_SURFACE, true)
	r.dungeon = _world(Config.MAP_DUNGEON, true)
	r.dungeon.visible = false
	r.s = CaptureSession.new()
	r.s.name = &"HostNet"
	add_node(r.s)
	r.s.set_physics_process(false)
	r.s.set_process(false)
	r.s.world = r.surface
	r.s.worlds = {Config.MAP_SURFACE: r.surface, Config.MAP_DUNGEON: r.dungeon}
	if rig_dungeon2:
		r.dungeon2 = _world(Config.MAP_DUNGEON2, true)
		r.dungeon2.visible = false
		if rig_tomb:
			WorldRules.place_tomb(r.dungeon2, null)
		r.s.worlds[Config.MAP_DUNGEON2] = r.dungeon2
	if rig_dungeon3:
		r.dungeon3 = _world(Config.MAP_DUNGEON3, true)
		r.dungeon3.visible = false
		r.s.worlds[Config.MAP_DUNGEON3] = r.dungeon3
	r.s.options = CliOptions.new()
	r.s.options.test_duplicate_classes = rig_duplicates  # M13b: these rigs join classes twice (● R54 is tested in tests/test_net_saves.gd)
	r.s.options.test_choice = rig_choice
	r.s.options.class_id = host_class
	r.s.options.test_no_spawns = not spawns
	r.s.options.test_no_creatures = not creatures  # M11c: these are the fights' checks; tests/test_net_wild.gd turns the herd on
	r.s.options.test_no_spread = not rig_spread  # 2-4a: and the surface keeps its tiles
	r.s.options.test_start_hp = start_hp
	r.s.role = NetSession.Role.HOST
	r.s.give_allowed = true
	r.s.transport = OpenTransport.new()
	r.host = SessionHost.new(r.s)
	r.s.host = r.host
	r.s.active = true
	r.s.local_map_changed.connect(func(map: int) -> void:
		r.surface.visible = map == Config.MAP_SURFACE
		r.dungeon.visible = map == Config.MAP_DUNGEON
		if r.dungeon2 != null:
			r.dungeon2.visible = map == Config.MAP_DUNGEON2
		if r.dungeon3 != null:
			r.dungeon3.visible = map == Config.MAP_DUNGEON3)
	r.host.on_opened()
	r.s.local.player.inventory.select(WEAPON_SLOT)
	return r


## A client of `class_id` joining as peer `peer`; its host player stands at `at` (Vector2) when it is
## welcomed (null: its spawn slot). Returns once welcomed, its class weapon selected.
func _join(r: Rig, peer: int, class_id: String, at: Variant = null, select_weapon: bool = true) -> Client:
	var c: Client = Client.new()
	c.peer = peer
	c.surface = _world(Config.MAP_SURFACE, false)
	c.dungeon = _world(Config.MAP_DUNGEON, false)
	c.dungeon.visible = false
	c.s = CaptureSession.new()
	c.s.name = StringName("ClientNet%d" % peer)
	add_node(c.s)
	c.s.set_physics_process(false)
	c.s.set_process(false)
	c.s.world = c.surface
	c.s.worlds = {Config.MAP_SURFACE: c.surface, Config.MAP_DUNGEON: c.dungeon}
	if r.dungeon2 != null:
		c.dungeon2 = _world(Config.MAP_DUNGEON2, false)
		c.dungeon2.visible = false
		c.s.worlds[Config.MAP_DUNGEON2] = c.dungeon2
	if r.dungeon3 != null:
		c.dungeon3 = _world(Config.MAP_DUNGEON3, false)
		c.dungeon3.visible = false
		c.s.worlds[Config.MAP_DUNGEON3] = c.dungeon3
	c.s.options = CliOptions.new()
	c.s.options.class_id = class_id
	c.s.role = NetSession.Role.CLIENT
	c.s.client = SessionClient.new(c.s)
	c.s.local_map_changed.connect(func(map: int) -> void:
		c.surface.visible = map == Config.MAP_SURFACE
		c.dungeon.visible = map == Config.MAP_DUNGEON
		if c.dungeon2 != null:
			c.dungeon2.visible = map == Config.MAP_DUNGEON2
		if c.dungeon3 != null:
			c.dungeon3.visible = map == Config.MAP_DUNGEON3)
	r.clients.append(c)
	r.host.on_hello(peer, NetProtocol.encode_hello(NetProtocol.class_index(class_id)))
	var m: NetMember = member_of_peer(r, peer)
	if m != null and at != null:
		var p: Vector2 = at
		m.player.teleport(p)
	for i: int in 4 + r.delay:
		_tick(r)
		if c.s.active:
			break
	if select_weapon and c.s.active:
		c.action = _select(WEAPON_SLOT)
		_tick(r)
	return c


static func member_of_peer(r: Rig, peer: int) -> NetMember:
	for slot: int in r.s.members:
		if r.s.members[slot].peer_id == peer:
			return r.s.members[slot]
	return null


## The host's member of client `c`.
static func hm(r: Rig, c: Client) -> NetMember:
	return member_of_peer(r, c.peer)


static func idle_for(p: Player) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.mouse = p.sim_position
	return a


static func _select(slot: int) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.op = NetProtocol.InputFrame.new()
	a.op.op = NetProtocol.Op.SELECT
	a.op.slot = slot
	return a


## Aim at `at` holding the use button (and optionally other inputs).
static func swing_at(at: Vector2) -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.mouse = at
	a.aiming = true
	a.use_held = true
	return a


static func holding_f() -> NetBot.Action:
	var a: NetBot.Action = NetBot.Action.new()
	a.interact = true
	return a


## One tick of the whole session: every client builds and predicts its frame (its packets go up with the
## delay), the due packets reach the host, the host ticks (its own input: r.action), the host's messages
## go down with the delay and the due ones are delivered in order. Inputs are set per tick by the caller
## (c.action, r.action) and kept.
func _tick(r: Rig, n: int = 1) -> void:
	for i: int in n:
		var next: int = r.s.tick + 1
		for c: Client in r.clients:
			if not c.s.active or not c.ticking or c.s.over or r.stall == 2:
				continue
			c.s.tick += 1
			var a: NetBot.Action = c.action if c.action != null else idle_for(c.s.local.player)
			if c.action != null and not c.action.aiming:
				c.action.mouse = c.s.local.player.sim_position
			c.s.client.tick(a)
			if c.action != null:
				c.action.op = null  # a request goes once
				c.action.dash = false
			for msg: Array in c.s.take_for(1):
				r.up.append([next + r.delay, c.peer, msg[1], msg[2]])
		if r.stall == 1:
			continue
		var rest: Array[Array] = []
		for u: Array in r.up:
			var due: int = u[0]
			if due > next or r.stall == 2:
				rest.append(u)
				continue
			var kind: String = u[2]
			var peer: int = u[1]
			var payload: PackedByteArray = u[3]
			if kind == "input":
				r.host.on_input(peer, payload)
		r.up = rest
		r.s.tick = next
		r.host._last_take_usec = Time.get_ticks_usec() - int(16667.0 * r.host_elapsed)  # one tick of real time per host tick (_stall: other)
		r.host_elapsed = 1.0
		var ha: NetBot.Action = r.action if r.action != null else idle_for(r.s.local.player)
		if r.action != null and not r.action.aiming:
			r.action.mouse = r.s.local.player.sim_position
		r.host.tick(ha, Time.get_ticks_msec())
		if r.action != null:
			r.action.op = null
			r.action.dash = false
		_note_hp(r)
		for c: Client in r.clients:
			for msg: Array in r.s.take_for(c.peer):
				var bytes: PackedByteArray = msg[2]
				var kind: String = msg[1]
				var seen: int = r.bytes_by_kind.get(kind, 0)
				r.bytes_by_kind[kind] = seen + bytes.size()
				r.down.append([next + r.delay + (r.prayer_extra if kind == "prayer" else 0), c.peer, kind, bytes])
		var later: Array[Array] = []
		for d: Array in r.down:
			var due: int = d[0]
			if due > next:
				later.append(d)
				continue
			var peer: int = d[1]
			var kind: String = d[2]
			var payload: PackedByteArray = d[3]
			for c: Client in r.clients:
				if c.peer == peer:
					_deliver(c, kind, payload)
		r.down = later


func _note_hp(r: Rig) -> void:
	for map: int in r.host.arenas:
		for h: HereticSim in r.host.arenas[map].heretics:
			var by: Dictionary = r.hp_at.get(h.id, {})
			by[r.s.tick] = h.hp
			r.hp_at[h.id] = by


func _deliver(c: Client, kind: String, payload: PackedByteArray) -> void:
	if c.s.over:
		return
	match kind:
		"world":
			c.s.client.on_world_chunk(payload)
		"welcome":
			c.s.client.on_welcome(payload)
		"joined":
			c.s.client.on_joined(payload)
		"left":
			c.s.client.on_left(payload)
		"edit":
			c.s.client.on_edit(payload)
		"map":
			c.s.client.on_map_entry(payload)
		"inventory":
			c.s.client.on_inventory(payload)
		"state", "keyframe":
			c.s.client._apply_states(payload)
		"enemies", "enemy_key":
			c.batches.append(NetProtocol.decode_enemies(payload))
			c.s.client._apply_enemies(payload, kind == "enemy_key")
		"shots":
			c.shot_events.append_array(NetProtocol.decode_shots(payload).events)
			c.s.client.on_shots(payload)
		"skills":
			c.s.client.on_skills(payload)  # M9c
		"prayer":
			c.prayer_events.append_array(NetProtocol.decode_prayer(payload).events)
			c.s.client.on_prayer(payload)  # M10b
		"wild", "wild_key":
			if kind == "wild_key":
				c.wild_keys.append(NetProtocol.decode_creatures(payload))
			c.s.client._apply_wild(payload, kind == "wild_key")  # M11c
		"tally":
			c.s.client.on_tally(payload)
		"rows":
			c.s.client.on_world_rows(payload)  # format-29
		"worn":
			c.s.client.on_worn(payload)  # format-29
		"elite":
			c.s.client.on_your_elite(payload)
		"roster":
			c.s.client.on_roster(payload)  # v21
		"stash":
			c.s.client.on_stash(payload)  # v21


## The fight spot on the surface.
static func spot(r: Rig) -> Vector2:
	return r.surface.data.altar_center_px() + FIGHT_OFFSET


## The batches client `c` got whose heretic HP differ from the host's HP at that batch's tick. The host's
## HP is noted right after the tick that encoded the batch, so this checks the codec and the delivery (a
## timing bug would not show here: the client's HP order against the host's, _follows, does that).
static func hp_mismatches(r: Rig, c: Client) -> int:
	var n: int = 0
	for b: NetProtocol.EnemyBatch in c.batches:
		for e: NetProtocol.EnemyState in b.enemies:
			var by: Dictionary = r.hp_at.get(e.id, {})
			if not by.has(b.tick):
				continue
			var want: int = by[b.tick]
			if want != e.hp:
				n += 1
	return n


## `seen` (a client's HP values in order) is a part of `all` (the host's) in the same order, from its
## first value to its last (a batch can miss a value between two hits, never invent or reorder one).
static func _follows(seen: Array, all: Array) -> bool:
	if seen.is_empty() or all.is_empty() or seen[0] != all[0] or seen.back() != all.back():
		return false
	var i: int = 0
	for v: Variant in seen:
		while i < all.size() and all[i] != v:
			i += 1
		if i >= all.size():
			return false
	return true


## Frees a rig's worlds and sessions (each holds four or more worlds; the next check makes its own).
func _free_rig(r: Rig) -> void:
	var nodes: Array[Node] = [r.surface, r.dungeon, r.dungeon2, r.dungeon3, r.s]
	for c: Client in r.clients:
		nodes.append_array([c.surface, c.dungeon, c.dungeon2, c.dungeon3, c.s])
	for n: Node in nodes:
		if n != null and is_instance_valid(n):
			_owned_nodes.erase(n)
			n.get_parent().remove_child(n)
			n.free()


## The host's HP sequence of heretic `id` (consecutive repeats dropped).
static func host_hp_seq(r: Rig, id: int) -> Array:
	var out: Array = []
	var by: Dictionary = r.hp_at.get(id, {})
	var ticks: Array = by.keys()
	ticks.sort()
	for t: Variant in ticks:
		var hp: int = by[t]
		var last: int = out.back() if not out.is_empty() else -1
		if hp != last:
			out.append(hp)
	return out


## The client's prediction counters that must stay 0 (what the prediction itself got wrong).
func check_prediction(label: String, c: Client) -> void:
	var p: Prediction = c.s.client.prediction
	check(p.corrections == 0 and p.facing_corrections == 0 and p.action_corrections == 0 and p.vitals_corrections == 0,
		"%s: the prediction got only the host's events wrong (corrections %d, facing %d, action %d, vitals %d; host events %d)" % [
		label, p.corrections, p.facing_corrections, p.action_corrections, p.vitals_corrections, p.event_corrections])


# --- the host's checks against a malicious client ----------------------------------------------------

## Requests handed straight to run_frame (no wire): the host judges from its own state.
func _check_malicious() -> void:
	var r: Rig = _rig()
	await await_frames(1)
	var f: Vector2 = spot(r)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var h: HereticSim = arena.spawn_heretic(f)
	var c: Client = await _join_quiet(r, 101, "paladin", f + Vector2(70, 0))
	var m: NetMember = hm(r, c)
	m.player.inventory.select(WEAPON_SLOT)
	# Far away: the swing is legal (an adjacent tile), but the host measures from where it has the player.
	var cell: Vector2i = Aim.feet_cell(m.player.sim_position) + Vector2i(-1, 0)
	var use: NetProtocol.InputFrame = _use(Config.MAP_SURFACE, cell, WEAPON_SLOT, Combat.aim_code(h.pos - m.player.sim_position))
	r.host.run_frame(m, use)
	for i: int in PlayerSim.action_ticks(RigData.Anim.SWORD):
		r.host.run_frame(m, NetProtocol.InputFrame.new())
	check(m.combat_count("attacks") == 1 and h.hp == Config.HERETIC_HP,
		"a swing from 70 px away hits nothing: the reach is measured from the host's player (%d attacks, hp %d)" % [
		m.combat_count("attacks"), h.hp])
	r.host.run_frame(m, _use(Config.MAP_SURFACE, Aim.feet_cell(h.pos), WEAPON_SLOT, 128))
	check_eq(m.refused(WorldItems.WHY_REACH), 1, "a use aimed at the heretic's own tile 4 tiles off: out of reach")
	# Too fast: a use on every frame of one packet starts one swing per swing length; the rest are busy.
	m.player.teleport(h.pos + Vector2(14, 0))
	var frames: Array[NetProtocol.InputFrame] = []
	for i: int in 40:
		frames.append(_use(Config.MAP_SURFACE, Aim.feet_cell(m.player.sim_position) + Vector2i(-1, 0), WEAPON_SLOT, 128))
	var hits_before: int = arena.stat("heretic_hits")
	for fr: NetProtocol.InputFrame in frames:
		r.host.run_frame(m, fr)
	var swing: int = PlayerSim.action_ticks(RigData.Anim.SWORD)
	check_eq(m.refused("busy"), 40 - ceili(40.0 / swing), "40 uses in 40 frames: %d start (one per %d-frame swing), the rest busy" % [
		ceili(40.0 / swing), swing])
	check(arena.stat("heretic_hits") - hits_before <= 1, "so at most one sword hit lands in 40 frames")
	arena.hit_heretic(h, Config.HERETIC_HP)  # out of the way for the rest
	# While down: every tile request is refused, a dash and a move do nothing.
	for i: int in swing:
		r.host.run_frame(m, NetProtocol.InputFrame.new())
	m.player.take_hit(Config.PLAYER_HP_MAX)
	check_eq(m.player.vitals.life, Vitals.Life.DOWN, "the member is down")
	var at: Vector2 = m.player.sim_position
	var refused_before: int = m.refused(SessionHost.WHY_DOWN)
	r.host.run_frame(m, _use(Config.MAP_SURFACE, Aim.feet_cell(at) + Vector2i(-1, 0), WEAPON_SLOT, 128))
	r.host.run_frame(m, _op(NetProtocol.Op.PICKUP, Config.MAP_SURFACE, Aim.feet_cell(at) + Vector2i(1, 0)))
	r.host.run_frame(m, _op(NetProtocol.Op.DROP, Config.MAP_SURFACE, Aim.feet_cell(at) + Vector2i(1, 0)))
	r.host.run_frame(m, _op(NetProtocol.Op.TRAVEL, Config.MAP_SURFACE, SurfaceGen.entrance_rect(r.surface.data).position))
	check_eq(m.refused(SessionHost.WHY_DOWN) - refused_before, 4, "down: use, pick up, drop and travel are refused (\"down\")")
	var dash: NetProtocol.InputFrame = NetProtocol.InputFrame.new(0, Vector2i(1, 0))
	dash.dash = true
	r.host.run_frame(m, dash)
	r.host.run_frame(m, NetProtocol.InputFrame.new(0, Vector2i(0, 1)))
	check(m.player.sim_position == at and m.player.vitals.dash_ticks == 0, "down: no dash, no step (still at %s)" % m.player.sim_position)
	# A revive from too far: a member holding F 60 px off adds nothing; next to it, it revives.
	var b: Client = await _join_quiet(r, 102, "miner", at + Vector2(60, 0))
	var mb: NetMember = hm(r, b)
	var held: NetProtocol.InputFrame = NetProtocol.InputFrame.new()
	held.interact = true
	for i: int in Config.REVIVE_TICKS + 30:
		r.host.run_frame(mb, held)
		arena.step(r.host.players_on(Config.MAP_SURFACE))
	check(m.player.vitals.life == Vitals.Life.DOWN and m.player.vitals.revive_ticks == 0,
		"F held from 60 px for %d ticks: no revive progress at all" % (Config.REVIVE_TICKS + 30))
	mb.player.teleport(at + Vector2(Config.REVIVE_REACH_PX - 4.0, 0))
	var ticks: int = 0
	while m.player.vitals.life == Vitals.Life.DOWN and ticks < Config.REVIVE_TICKS + 5:
		r.host.run_frame(mb, held)
		arena.step(r.host.players_on(Config.MAP_SURFACE))
		ticks += 1
	check(m.player.vitals.alive() and ticks == Config.REVIVE_TICKS, "within %.0f px: revived after %d ticks (%d)" % [
		Config.REVIVE_REACH_PX, Config.REVIVE_TICKS, ticks])
	# Another map's bag: a bag in the dungeon; a surface player's pick up naming the dungeon is "wrong map",
	# naming the surface finds nothing there.
	var d: WorldData = r.dungeon.data
	var bag_feet: Vector2 = DungeonGen.arrival_point(d) + Vector2(0, 32)
	var inv: Inventory = Inventory.new()
	inv.add(&"stone_a", 10)
	var o: WorldItems.Outcome = WorldItems.death_drop(d, bag_feet, inv)
	for e: EditLog.WorldEdit in o.edits:
		r.host.apply_world_edit(e, Config.MAP_DUNGEON)
	var bag: Vector2i = o.edits[0].cell if o.ok() else Vector2i.ZERO
	check_eq(d.get_value(WorldData.Layer.PLACEABLE, bag), WorldData.PLACEABLE_BAG, "a bag lies in the dungeon")
	mb.player.teleport(_feet(bag + Vector2i(1, 0)))
	for t: int in Config.NET_OP_INTERVAL_TICKS * Config.NET_OP_BURST:
		mb.refill_ops()
	r.host.run_frame(mb, _op(NetProtocol.Op.PICKUP, Config.MAP_DUNGEON, bag))
	check_eq(mb.refused(WorldItems.WHY_WRONG_MAP), 1, "a surface player picking the dungeon's bag: wrong map")
	r.host.run_frame(mb, _op(NetProtocol.Op.PICKUP, Config.MAP_SURFACE, bag))
	check(d.get_value(WorldData.Layer.PLACEABLE, bag) == WorldData.PLACEABLE_BAG and mb.player.inventory.count_of(&"stone_a") == 0,
		"the same tile on its own map takes nothing of it; the bag stays (refusals %s)" % mb.ops_refused)
	_free_rig(r)


## A client joined without the per-tick loop (for run_frame checks): it is welcomed, nothing more.
func _join_quiet(r: Rig, peer: int, class_id: String, at: Vector2) -> Client:
	var c: Client = _join(r, peer, class_id, at, false)
	c.ticking = false
	await await_frames(1)
	return c


static func _feet(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * Config.TILE + Config.TILE / 2.0, cell.y * Config.TILE + Config.TILE - 2)


static func _op(op: int, map: int, cell: Vector2i, slot: int = 0) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = NetProtocol.InputFrame.new(0, Vector2i.ZERO)
	f.op = op
	f.map = map
	f.cell = cell
	f.slot = slot
	return f


static func _use(map: int, cell: Vector2i, slot: int, aim: int) -> NetProtocol.InputFrame:
	var f: NetProtocol.InputFrame = _op(NetProtocol.Op.USE, map, cell, slot)
	f.aim = aim
	return f


# --- flows -----------------------------------------------------------------------------------------

## The host (paladin, sword) and a client (archer, bow) fight one heretic; at every enemy batch the client
## gets, the heretic's HP is the host's at that batch's tick; both land hits; it dies on both.
## Audit 12-11 #49: a (modified) client that sends LEAVE and stays connected is cut off a few seconds later, like a refused peer that stays.
## Nothing runs for a leaving member (what it holds is what its client writes), so before this it stood there for good: hit once, its
## protection never counting down, its class taken. An honest client closes within Config.NET_LEAVE_WAIT_TICKS.
func _check_leave_still_connected() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var c: Client = _join(r, 150, "cleric")
	var m: NetMember = hm(r, c)
	_tick(r, 4)
	check(c.s.client.begin_leave("test"), "leave: the client asks to leave")
	_tick(r, r.delay * 2 + 4)
	check(m.leaving and r.host.roster.has(150), "leave: the host has its LEAVE, the client is still connected")
	var now: int = Time.get_ticks_msec()
	var cut: Callable = func() -> int:
		var n: int = 0
		for line: String in r.s.logged:
			n += 1 if line.contains("dropped peer=150 reason=left_still_connected") else 0
		return n
	r.host._drop_silent_peers(now + 1000)
	check_eq(cut.call(), 0, "leave: a second later the host still waits")
	r.host._drop_silent_peers(now + 60000)
	check_eq(cut.call(), 1, "leave: a minute later it cuts the client off")
	r.host._drop_silent_peers(now + 120000)
	check_eq(cut.call(), 1, "leave: once")
	r.host.on_peer_disconnected(150)  # what the cut brings over a real link (the rig has none)
	check(not r.host.roster.has(150) and not r.host.roster.taken_classes().has("cleric"), "leave: its slot and class are free")
	_free_rig(r)


## Audit 12-11 #52: a hotbar selection made as the client walks into a 45-tick upstream dropout (past Config.NET_MAX_FRAMES_PER_PACKET frames: the
## frame with the SELECT is never sent again, and an accepted SELECT is not answered) is asked again: host and client agree, and the next
## inventory message leaves the client's hotbar where its player put it.
func _check_select_through_dropout() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	var c: Client = _join(r, 151, "archer", spot(r))
	var m: NetMember = hm(r, c)
	_tick(r, 10)
	var was: int = m.player.inventory.selected
	var want: int = (was + 3) % Config.HOTBAR_SLOTS
	var a: NetBot.Action = _select(want)
	a.dir = Vector2i(1, 0)
	c.action = a
	for i: int in 45:
		_tick(r)
		r.up = r.up.filter(func(u: Array) -> bool: return not (u[1] == c.peer and u[2] == "input"))
	c.action = null
	_tick(r, 40)
	check(c.s.local.player.inventory.selected == want and m.player.inventory.selected == want,
		"select in a dropout: the client on %d, the host on %d (want %d)" % [c.s.local.player.inventory.selected, m.player.inventory.selected, want])
	m.inventory_dirty = true
	_tick(r, r.delay * 2 + 4)
	check_eq(c.s.local.player.inventory.selected, want, "select in a dropout: the next inventory message keeps it")
	_free_rig(r)


func _check_two_fight_one() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var f: Vector2 = spot(r)
	check(r.host.arenas[Config.MAP_SURFACE].herd != null and r.host.arenas[Config.MAP_SURFACE].herd.list.is_empty(),
		"M11c: a session's surface arena holds the herd (here with --test-no-creatures: empty)")
	check(r.host.arenas[Config.MAP_DUNGEON].herd == null, "M11c: the dungeon's has none")
	var h: HereticSim = r.host.arenas[Config.MAP_SURFACE].spawn_heretic(f)
	r.s.local.player.teleport(f + Vector2(-18, 0))
	var c: Client = _join(r, 101, "archer", f + Vector2(72, 0))
	var ticks: int = 0
	while h.alive() and ticks < 900:
		r.action = swing_at(h.pos)
		c.action = swing_at(_drawn_foe(r, c, h.id, h.pos))
		_tick(r)
		ticks += 1
	_tick(r, 20)
	var hm1: NetMember = hm(r, c)
	check(not h.alive(), "the heretic died in %d ticks" % ticks)
	check(r.s.local.combat_count("hits") > 0 and hm1.combat_count("hits") > 0,
		"both landed hits (host sword %d, client bow %d)" % [r.s.local.combat_count("hits"), hm1.combat_count("hits")])
	check_eq(r.s.local.combat_count("kills") + hm1.combat_count("kills"), 1, "one kill")
	check(c.batches.size() > 5, "the client got enemy batches (%d)" % c.batches.size())
	check_eq(hp_mismatches(r, c), 0, "every batch the client got decoded to the host's HP at that tick (codec, delivery)")
	var seen: Array = c.s.client.combat.hp_seen(h.id)
	check(_follows(seen, host_hp_seq(r, h.id)), "the client saw the heretic's HP go %s, in the host's order %s" % [seen,
		host_hp_seq(r, h.id)])
	var last: NetProtocol.EnemyBatch = c.batches.back()
	check(last.enemies.is_empty() or last.enemies[0].state == HereticSim.State.DEAD, "its last batch: the heretic dead or gone")
	check_prediction("two fight one / client", c)
	_free_rig(r)


## A foe walks off as a guest swings: on the host it is just out of his sword's reach as the blow lands, FoeTrail.TICKS before it was in it. It is met
## (tests/test_late_blow.gd has the rule), he knows the blow for his own, and it is not met when the host does not know him for a guest.
func _check_late_blow() -> void:
	for row: Array in [[0, true], [3, true], [0, false]]:
		var known: bool = row[1]
		var r: Rig = _rig("cleric")
		r.delay = row[0]
		await await_frames(1)
		r.s.local.player.teleport(r.surface.data.altar_center_px())
		var at: Vector2 = spot(r)
		var c: Client = _join(r, 101, "paladin", at)
		_tick(r, 12)
		var on_host: Player = hm(r, c).player
		check(on_host.sees_late and not r.s.local.player.sees_late, "late blow: the host knows its guest, and its own player")
		on_host.sees_late = known
		var h: HereticSim = r.host.arenas[Config.MAP_SURFACE].spawn_heretic(at + Vector2(80, 0), HereticSim.CROSSBOW)
		h.stun_ticks = 600
		_tick(r, 12 + 2 * r.delay)
		var sword: Combat.Attack = Combat.attack_of(on_host, &"sword")
		var was: int = h.hp
		var pressed: bool = false
		# the way there and back, as the host lands the blow that much after the press, is not made up for: he stands so much nearer
		var starts: float = sword.reach + 2.0 - (Player.impact_tick_of(&"sword", RigData.Anim.SWORD) + 2 * r.delay) * 40.0 / 60.0
		h.pos = at + Vector2(starts - 40.0 / 60.0 * 10, 0)
		for i: int in 10 + 40 + 2 * r.delay:
			h.pos.x += 40.0 / 60.0
			if i == 9:
				var a: NetBot.Action = swing_at(at + Vector2(40, 0))
				a.use_held = false
				a.use_pressed = true
				c.action = a
				pressed = true
			_tick(r)
			if pressed:
				c.action = null
			if h.hp < was:
				break
		check_eq(h.hp < was, known, "late blow, %d ticks away%s: the foe %.1f px off, a sword's reach %.0f" % [r.delay, "" if known else ", not known for a guest",
			h.pos.x - on_host.sim_position.x, sword.reach])
		if known:
			var his: bool = false
			for i: int in 40:
				c.s.client.combat.bodies[c.s.client.combat.local_slot] = c.s.local.player.get_instance_id()  # as every frame does (SessionClient)
				_drawn_foe(r, c, h.id, h.pos)
				for d: HereticSim in c.s.client.combat.arena.heretics:
					his = his or d.id == h.id and d.hurt_by == c.s.local.player.get_instance_id()
				h.pos.x += 40.0 / 60.0
				_tick(r)
			check(his, "late blow, %d ticks away: his machine knows it for his own" % r.delay)
			r.host.move_to_map(hm(r, c), Config.MAP_DUNGEON)
			_tick(r, 6 + r.delay)
			check(hm(r, c).player.sees_late, "late blow: a guest is one in the dungeon too")
		_free_rig(r)


## The heretic as client `c` draws it now (its position), or `fallback` when it has none.
func _drawn_foe(r: Rig, c: Client, id: int, fallback: Vector2) -> Vector2:
	if c.s.client.combat == null:
		return fallback
	c.s.client.combat.sample(float(r.s.tick - r.delay), SessionClient.interp_delay_ticks())
	for hh: HereticSim in c.s.client.combat.arena.heretics:
		if hh.id == id:
			return hh.pos
	return fallback


## What a guest's third skill brings down he knows for his own as the host does: how it struck, and which way it threw him. What poison does is nobody's.
func _check_cast_known() -> void:
	for row: Array in [["miner", Skills.UPHEAVAL, 3], ["cleric", Skills.EVENING_BELL, 0], ["cleric", Skills.EVENING_BELL, 8], ["archer", Skills.SPIRIT_HERD, 3],
			["herbalist", Skills.NIGHT_FOREST, 3], ["herbalist", Skills.MOON_CAPS, 3]]:
		var class_id: String = row[0]
		var id: StringName = row[1]
		var delay: int = row[2]
		var what: String = "%s, %d ticks away" % [id, delay]
		var r: Rig = _rig("paladin")
		r.delay = delay
		await await_frames(1)
		var f: Vector2 = spot(r)
		var c: Client = _join(r, 101, class_id, f)
		r.s.local.player.teleport(f + Vector2(90, 60))
		var h: HereticSim = r.host.arenas[Config.MAP_SURFACE].spawn_heretic(f + Vector2(-24, 0))
		var nc: NetCombat = c.s.client.combat
		var ids: Array[int] = [hm(r, c).player.get_instance_id(), c.s.local.player.get_instance_id()]
		var told: Array[Array] = [[], []]  # the host's, the guest's: how (-1: not his), which way it was thrown
		var had: Array[int] = [h.hp, h.hp]
		for t: int in 260:
			h.cooldown = 60
			for p: Player in [hm(r, c).player, c.s.local.player] as Array[Player]:
				p.vitals.hp = Config.PLAYER_HP_MAX
				p.skills.door = -1
				p.skills.choice = id
			c.action = NetBot.Action.new()
			c.action.aiming = true
			c.action.mouse = h.pos
			if t == 30 + 2 * delay:
				c.action.skill_slot = Skills.Slot.CHOICE
			_tick(r)
			nc.bodies[nc.local_slot] = ids[1]
			nc.sample(float(r.s.tick - delay), SessionClient.interp_delay_ticks())
			for k: int in 2:
				for seen: HereticSim in [h] as Array[HereticSim] if k == 0 else nc.arena.heretics:
					if seen.id == h.id and seen.hp < had[k]:
						var his: bool = seen.hurt_by == ids[k]
						told[k].append([seen.hurt_how if his else -1, Fall.way(seen.pos, seen.hurt_by, seen.hurt_from, seen.facing).round() if his else Vector2.ZERO])
					if seen.id == h.id:
						had[k] = seen.hp
		check(not told[0].is_empty() and told[1] == told[0], "%s: each blow as the host has it (%s, there %s)" % [what, told[1], told[0]])
		var none: bool = id == Skills.MOON_CAPS
		check(told[1].all(func(v: Array) -> bool: return (v[0] == -1) == none), "%s: his, all of them: %s (%s)" % [what, not none, told[1]])
		_free_rig(r)


## What a guest strikes by hand he knows for his own, and from where, however long the way and however unevenly his frames come (`bunch`: that many ticks' at once); what
## the host strikes beside him he does not.
func _check_hand_known() -> void:
	for row: Array in [[0, 1], [3, 1], [8, 1], [3, 10]]:
		var delay: int = row[0]
		var bunch: int = row[1]
		var r: Rig = _rig("paladin")
		r.delay = delay
		await await_frames(1)
		var f: Vector2 = spot(r)
		var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
		var c: Client = _join(r, 101, "miner", f)
		var his: HereticSim = arena.spawn_heretic(f + Vector2(-16, 0))
		var hosts: HereticSim = arena.spawn_heretic(f + Vector2(26, 0))
		var at: Vector2 = f + Vector2(44, 0)
		r.s.local.player.teleport(at)
		var had: Dictionary[int, int] = {his.id: his.hp, hosts.id: hosts.hp}
		var told: Dictionary[int, PackedInt32Array] = {his.id: [], hosts.id: []}
		for t: int in 260:
			for h: HereticSim in [his, hosts] as Array[HereticSim]:
				h.hp = maxi(h.hp, 1)
				h.cooldown = 60  # they stand and take it
				h.pos = f + Vector2(-16 if h == his else 26, 0)
			c.action = swing_at(his.pos)
			if t % 130 == 100:
				c.action.skill_slot = Skills.Slot.WEAPON
			r.action = swing_at(hosts.pos)
			_tick(r)
			for u: Array in r.up:
				var due: int = u[0]
				u[0] = ceili(due / float(bunch)) * bunch
			var nc: NetCombat = c.s.client.combat
			var me: Player = c.s.local.player
			nc.bodies[nc.local_slot] = me.get_instance_id()  # as every frame does (SessionClient)
			nc.sample(float(r.s.tick - r.delay), SessionClient.interp_delay_ticks())
			for d: HereticSim in nc.arena.heretics:
				if d.hp < had[d.id]:
					told[d.id].append(d.hurt_how if d.hurt_by == me.get_instance_id() else -1)
					if d.hurt_by == me.get_instance_id():
						check(d.hurt_from.distance_to(me.sim_position) < 4.0, "delay %d: from where he stands (%s)" % [delay, d.hurt_from - me.sim_position])
				had[d.id] = d.hp
		var mine: PackedInt32Array = told[his.id]
		check(mine.size() >= 3 and not mine.has(-1) and mine.has(HereticSim.Struck.BY_HAND) and mine.has(HereticSim.Struck.HAND_SKILL),
			"delay %d/%d: each blow of his by hand is his (%s)" % [delay, bunch, mine])
		var other: PackedInt32Array = told[hosts.id]
		check(other.size() >= 2 and other.count(-1) == other.size(), "delay %d/%d: none of the host's beside him is (%s)" % [delay, bunch, other])
		if bunch == 1:
			check_prediction("by hand / delay %d" % delay, c)
		_free_rig(r)


## The walls a guest's pickaxe strikes he knows for his as they take it, however long the way (SessionClient.dug); the ones the host strikes he does not.
func _check_dug() -> void:
	for delay: int in [0, 3, 8]:
		var r: Rig = _rig("paladin")
		r.delay = delay
		await await_frames(1)
		var f: Vector2 = spot(r)
		var c: Client = _join(r, 101, "miner", f)
		r.s.local.player.teleport(f + Vector2(48, 0))
		var at: Vector2i = Aim.feet_cell(f)
		var walls: Array[Vector2i] = [at + Vector2i(-1, 0), at + Vector2i(-1, 1), at + Vector2i(4, 0)]  # two his, one the host's
		for w: Vector2i in walls:
			r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, w, Walls.pack(Walls.KIND_ROCK, 0)), Config.MAP_SURFACE)
		_tick(r, delay * 2 + 6)
		var was: Dictionary[Vector2i, int] = {}
		for w: Vector2i in walls:
			was[w] = c.surface.data.get_value(WorldData.Layer.WALL, w)
		check(was.values().count(Walls.pack(Walls.KIND_ROCK, 0)) == walls.size(), "delay %d: three rocks stand" % delay)
		var told: Array[Array] = [[], [], []]
		var bag: Inventory = r.s.local.player.inventory
		bag.add(&"pickaxe", 1)
		var pick: int = -1
		for k: int in Config.HOTBAR_SLOTS:
			pick = k if bag.stack_at(k) != null and bag.stack_at(k).id == &"pickaxe" else pick
		bag.select(pick)
		c.action = swing_at(Vector2(walls[0] * Config.TILE) + Vector2(8, 8))
		r.action = swing_at(Vector2(walls[2] * Config.TILE) + Vector2(8, 8))
		for t: int in 150:
			_tick(r)
			for i: int in walls.size():
				var now: int = c.surface.data.get_value(WorldData.Layer.WALL, walls[i])
				if now != was[walls[i]]:
					was[walls[i]] = now
					told[i].append(c.s.client.dug(walls[i]))
		check(told[0].size() >= 1 and told[1].size() >= 1 and not told[0].has(false) and not told[1].has(false), "delay %d: what his swings struck is his (%s)" % [delay, told])
		check(told[2].size() >= 1 and not told[2].has(true), "delay %d: what the host's struck is not (%s)" % [delay, told[2]])
		_free_rig(r)
	for boon: bool in [true, false] as Array[bool]:
		await _check_slam_dug(boon)


## So with the rock round a miner's ground slam, which it strikes only with his page's benefit (Collection.boon).
func _check_slam_dug(boon: bool) -> void:
	var r: Rig = _rig("paladin")
	r.delay = 8
	await await_frames(1)
	var c: Client = _join(r, 101, "miner", spot(r))
	var at: Vector2i = Aim.feet_cell(spot(r))
	var walls: Array[Vector2i] = [at + Vector2i(-2, 0), at + Vector2i(2, 0)]
	for w: Vector2i in walls:
		r.host.apply_world_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, w, Walls.pack(Walls.KIND_ROCK, 0)), Config.MAP_SURFACE)
	for d: WorldData in [r.surface.data, c.surface.data] as Array[WorldData]:
		if d.collection == null:
			d.collection = Collection.new()
		for i: int in Collection.page_rows("miner") if boon else PackedInt32Array():
			d.collection.register(Collection.id_at(i))
	_tick(r, 24)
	check_eq(Collection.boon(c.s.local.player), boon, "slam: whether the guest has the benefit")
	var act: NetBot.Action = NetBot.Action.new()
	act.mouse = spot(r) + Vector2(0, 40)
	act.aiming = true
	act.skill = true  # key 1
	c.action = act
	_tick(r)
	c.action = NetBot.Action.new()
	var told: Array[bool] = []
	for t: int in 90:
		var was: Array[int] = [c.surface.data.get_value(WorldData.Layer.WALL, walls[0]), c.surface.data.get_value(WorldData.Layer.WALL, walls[1])]
		_tick(r)
		for i: int in walls.size():
			if c.surface.data.get_value(WorldData.Layer.WALL, walls[i]) != was[i]:
				told.append(c.s.client.dug(walls[i]))
	check_eq(told, [true, true] as Array[bool] if boon else [] as Array[bool], "slam: the rock it struck is his, without the benefit it strikes none")
	_free_rig(r)


## A client's arrows alone kill a heretic: every hit is its own, the shot events reach it (let go, stopped
## at the heretic), and the client draws arrows in the air between them.
func _check_arrow_kill() -> void:
	var r: Rig = _rig("cleric")
	r.delay = 3
	await await_frames(1)
	var f: Vector2 = spot(r)
	var h: HereticSim = r.host.arenas[Config.MAP_SURFACE].spawn_heretic(f)
	r.s.local.player.teleport(r.surface.data.altar_center_px() + Vector2(0, 40))  # in the light, out of sight
	var c: Client = _join(r, 101, "archer", f + Vector2(80, 0))
	var drawn_shots: int = 0
	var ticks: int = 0
	var worst_gap: float = 0.0
	var losses: int = 0
	var known: int = 0
	var had: int = h.hp
	while h.alive() and ticks < 900:
		c.s.client.combat.bodies[c.s.client.combat.local_slot] = c.s.local.player.get_instance_id()  # as every frame does (SessionClient)
		var drawn: Vector2 = _drawn_foe(r, c, h.id, h.pos)
		for d: HereticSim in c.s.client.combat.arena.heretics:
			if d.id == h.id and d.hp < had:
				had = d.hp
				losses += 1
				known += 1 if d.hurt_by == c.s.local.player.get_instance_id() else 0
		if h.walking:
			worst_gap = maxf(worst_gap, drawn.distance_to(h.pos))
		c.action = swing_at(drawn)
		_tick(r)
		drawn_shots = maxi(drawn_shots, c.s.client.combat.arena.shots.size())
		ticks += 1
	_tick(r, 30)
	var m: NetMember = hm(r, c)
	check(not h.alive() and m.combat_count("kills") == 1 and r.s.local.combat_count("hits") == 0,
		"the archer's arrows killed it alone in %d ticks (%d hits)" % [ticks, m.combat_count("hits")])
	var spawns: int = 0
	var at_heretic: int = 0
	for e: NetProtocol.ShotEvent in c.shot_events:
		if e.kind == NetProtocol.ShotEvent.Kind.SPAWN and e.owner == m.slot and e.item == &"bow":
			spawns += 1
		elif e.kind == NetProtocol.ShotEvent.Kind.END and NetProtocol.SHOT_STOPS[e.why] == "heretic":
			at_heretic += 1
	var on: int = r.host.arenas[Config.MAP_SURFACE].stat("third_hits")
	check(spawns >= ceili(float(Config.HERETIC_HP) / 12.0) and on == m.combat_count("hits") / 3 and at_heretic + on == m.combat_count("hits"),
		"shot events: %d arrows let go by its slot, %d stopped at the heretic, every third of its hits flew on (%d)" % [spawns, at_heretic, on])
	check(drawn_shots >= 1, "the client drew its arrows in the air")
	check(losses >= 2 and known == losses, "the archer's machine knows each of them for his own arrow (%d of %d)" % [known, losses])
	check_eq(h.hurt_by, m.player.get_instance_id(), "and the host whose they are")
	check_prediction("arrow kill / client", c)
	check(worst_gap > 0.0 and worst_gap <= Config.HERETIC_SPEED * (2 * r.delay + SessionClient.interp_delay_ticks() + 3) / 60.0,
		"a chasing heretic is drawn at most its speed x (delay + buffer) from the host's (%.1f px)" % worst_gap)
	note("arrow kill (3-tick delay each way): the chasing heretic was drawn up to %.1f px from where the host had it; the archer shot at that and killed it (host time, no rewind)" % worst_gap)
	_free_rig(r)


## A client goes down (a heretic's knife, start HP 12) and the host holds F next to it: back up after
## Config.REVIVE_TICKS host ticks, seen by the client; the reverse; a cleric revives at once.
func _check_revives() -> void:
	var start: Dictionary[String, int] = {"archer": 12}
	var r: Rig = _rig("paladin", false, start)
	await await_frames(1)
	var f: Vector2 = spot(r)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var h: HereticSim = arena.spawn_heretic(f)
	r.s.local.player.teleport(r.surface.data.altar_center_px() + Vector2(0, 40))
	var c: Client = _join(r, 101, "archer", f + Vector2(16, 0))
	var m: NetMember = hm(r, c)
	var ticks: int = 0
	while m.player.vitals.alive() and ticks < 200:
		_tick(r)
		ticks += 1
	_tick(r, 3)
	check(m.player.vitals.life == Vitals.Life.DOWN and c.s.local.player.vitals.life == Vitals.Life.DOWN,
		"the heretic downed the client (12 HP) after %d ticks; the client shows itself down" % ticks)
	check_eq(c.s.local.player.felled_by, HereticSim.KNIFE, "and by what")
	arena.hit_heretic(h, Config.HERETIC_HP)  # out of the way (it would go for the reviver)
	r.s.local.player.teleport(m.player.sim_position + Vector2(12, 0))
	r.action = holding_f()
	var revive_ticks: int = 0
	var mid_seen: int = 0
	while m.player.vitals.life == Vitals.Life.DOWN and revive_ticks < Config.REVIVE_TICKS + 10:
		_tick(r)
		revive_ticks += 1
		mid_seen = maxi(mid_seen, c.s.local.player.vitals.revive_ticks)
	r.action = null
	_tick(r, 3)
	check(m.player.vitals.alive() and revive_ticks == Config.REVIVE_TICKS, "the host (paladin) revived it in %d ticks (%d)" % [
		Config.REVIVE_TICKS, revive_ticks])
	check(c.s.local.player.vitals.alive() and c.s.local.player.felled_by.is_empty(), "up again: forgotten, for the next fall")
	check(mid_seen > Config.REVIVE_TICKS / 2, "the client saw the revive's progress (up to %d ticks)" % mid_seen)
	check(c.s.local.player.vitals.alive() and c.s.local.player.vitals.hp == Config.REVIVE_HP,
		"the client is up again with %d HP" % Config.REVIVE_HP)
	check(c.s.client.prediction.event_corrections >= 2, "going down and getting up were the host's events (%d)" % c.s.client.prediction.event_corrections)
	check_prediction("revived client", c)
	# The reverse: the host is down, the archer holds F next to it.
	_tick(r, Config.HURT_INVULN_TICKS + 5)
	r.s.local.player.take_hit(Config.PLAYER_HP_MAX)
	_tick(r, 2)
	c.action = holding_f()
	var back_ticks: int = 0
	while not r.s.local.player.vitals.alive() and back_ticks < Config.REVIVE_TICKS + 10:
		_tick(r)
		back_ticks += 1
	c.action = null
	_tick(r, 3)
	check(r.s.local.player.vitals.alive() and absi(back_ticks - Config.REVIVE_TICKS) <= 2,
		"the client (archer) revived the host in %d ticks (%d: its F reaches the host a tick or two late)" % [Config.REVIVE_TICKS, back_ticks])
	# A cleric revives at once.
	var cl: Client = _join(r, 102, "cleric", m.player.sim_position + Vector2(-14, 0))
	_tick(r, Config.HURT_INVULN_TICKS + 5)
	m.player.take_hit(Config.PLAYER_HP_MAX)
	_tick(r, 2)
	cl.action = holding_f()
	var instant: int = 0
	while not m.player.vitals.alive() and instant < 20:
		_tick(r)
		instant += 1
	cl.action = null
	_tick(r, 3)
	check(m.player.vitals.alive() and instant <= 2, "a cleric revives at once (%d ticks after its F frame was sent)" % instant)
	check(c.s.local.player.vitals.alive(), "the archer sees itself up again")
	check_prediction("cleric reviver", cl)
	_free_rig(r)


## A client gives up while down: its bag (world edits) reaches everyone on the map; another client takes
## it; the dead one respawns at its spawn slot on the very frame the host does (no correction).
func _check_death_bag() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var f: Vector2 = spot(r)
	var a: Client = _join(r, 101, "herbalist", f)
	var b: Client = _join(r, 102, "miner", f + Vector2(16, 0))
	var ma: NetMember = hm(r, a)
	var mb: NetMember = hm(r, b)
	ma.player.inventory.add(&"stone_a", 20)
	ma.player.inventory.add(&"wild_healing", 6)
	ma.inventory_dirty = true
	_tick(r, 3)
	ma.player.take_hit(Config.PLAYER_HP_MAX)
	_tick(r, 3)
	a.action = holding_f()
	var t: int = 0
	while ma.player.vitals.life != Vitals.Life.DEAD and t < Config.GIVE_UP_HOLD_TICKS + 20:
		_tick(r)
		t += 1
	a.action = null
	_tick(r, 3)
	var bag: Vector2i = _find_bag(r.surface.data)
	check(ma.player.vitals.life == Vitals.Life.DEAD and r.surface.data.get_value(WorldData.Layer.PLACEABLE, bag) == WorldData.PLACEABLE_BAG,
		"held F %d ticks while down: dead, a bag at %s" % [t, bag])
	check(ma.player.inventory.count_of(&"stone_a") == 10 and ma.player.inventory.count_of(&"wild_healing") == 3
		and ma.player.inventory.count_of(&"sickle") == 1, "half of each stack fell (the weapon stays): %s" % ma.player.inventory.describe())
	for c: Client in [a, b]:
		check(c.surface.data.get_value(WorldData.Layer.PLACEABLE, bag) == WorldData.PLACEABLE_BAG
			and c.surface.data.drops.size() == r.surface.data.drops.size() and c.surface.data.content_hash() == r.surface.data.content_hash(),
			"peer %d: the bag and its drops came as edits (world = host's)" % c.peer)
	b.action = NetBot.Action.new()
	b.action.mouse = _feet(bag) - Vector2(0, 2)
	b.action.aiming = true
	_tick(r, 2)
	b.action.op = NetProtocol.InputFrame.new()
	b.action.op.op = NetProtocol.Op.PICKUP
	_tick(r, 4)
	b.action = null
	_tick(r, 3)
	check(mb.player.inventory.count_of(&"stone_a") == 10 and mb.player.inventory.count_of(&"wild_healing") == 3
		and r.surface.data.get_value(WorldData.Layer.PLACEABLE, bag) == WorldData.PLACEABLE_NONE,
		"the miner took the whole bag (%s); it is gone" % mb.player.inventory.describe())
	check(b.s.local.player.inventory.count_of(&"stone_a") == 10 and b.surface.data.content_hash() == r.surface.data.content_hash()
		and a.surface.data.content_hash() == r.surface.data.content_hash(), "both clients see it gone; the miner's inventory came back")
	var left: int = Config.RESPAWN_TICKS + 10
	while not ma.player.vitals.alive() and left > 0:
		_tick(r)
		left -= 1
	_tick(r, 4)
	check(ma.player.vitals.alive() and ma.player.sim_position == r.surface.spawn_point(ma.slot)
		and a.s.local.player.sim_position == ma.player.sim_position and a.s.client.prediction.respawns == 1,
		"respawned at its spawn slot %s; the client predicted the same respawn" % ma.player.sim_position)
	check_prediction("dead and respawned client", a)
	_free_rig(r)


## The one bag tile of `data` (Walls.NO_CELL when none).
static func _find_bag(data: WorldData) -> Vector2i:
	for y: int in data.size.y:
		for x: int in data.size.x:
			if data.get_value(WorldData.Layer.PLACEABLE, Vector2i(x, y)) == WorldData.PLACEABLE_BAG:
				return Vector2i(x, y)
	return Walls.NO_CELL


## A client breaks the shrine: heretics still come to the dungeon (docs/design/foes.md 5), every
## client below gets the broken shrine as edits, a late arrival gets it in its map snapshot. Meanwhile a
## surface player gets no enemy or shot message of the dungeon.
func _check_shrine_and_maps() -> void:
	var r: Rig = _rig("cleric", true)
	await await_frames(1)
	var d: WorldData = r.dungeon.data
	var da: Arena = r.host.arenas[Config.MAP_DUNGEON]
	var rect: Rect2i = da.shrine_rect()
	check(rect.has_area() and da.spawning, "the dungeon has a standing shrine and spawns")
	r.s.local.player.teleport(r.surface.data.altar_center_px() + Vector2(0, 40))
	var up: Client = _join(r, 103, "herbalist", r.surface.data.altar_center_px() + Vector2(24, 40))
	var a: Client = _join(r, 101, "paladin")
	var b: Client = _join(r, 102, "archer")
	var shrine_side: Vector2 = Vector2((rect.position.x + rect.size.x / 2.0) * Config.TILE, (rect.end.y + 1) * Config.TILE - 2)
	for c: Client in [a, b]:
		var m: NetMember = hm(r, c)
		r.host.move_to_map(m, Config.MAP_DUNGEON)
		m.player.teleport(shrine_side + (Vector2(0, 0) if c == a else Vector2(20, 0)))
	_tick(r, 4)
	check(a.s.local.map_id == Config.MAP_DUNGEON and b.s.local.map_id == Config.MAP_DUNGEON, "two clients went down")
	da.shrine_hp = 2 * 14 + 1  # three sword hits
	var spawned_before: int = da.stat("spawned")
	_tick(r, Config.HERETIC_SPAWN_INTERVAL_TICKS + 2)
	var spawned_open: int = da.stat("spawned") - spawned_before
	check(spawned_open >= 1, "with the shrine standing the dungeon spawned (%d)" % spawned_open)
	var shrine_mid: Vector2 = Vector2(rect.get_center() * Config.TILE)
	var t: int = 0
	while da.shrine_rect().has_area() and t < 400:
		a.action = swing_at(shrine_mid)
		b.action = swing_at(shrine_mid)
		_tick(r)
		t += 1
	a.action = null
	b.action = null
	_tick(r, 6)
	check(not da.shrine_rect().has_area() and da.shrine_hp == 0, "the client paladin and archer broke the shrine in %d ticks" % t)
	var broken_by: int = hm(r, a).combat_count("attacks") + hm(r, b).combat_count("attacks")
	check(broken_by > 0, "by their attacks (%d)" % broken_by)
	for c: Client in [a, b]:
		check(c.dungeon.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_SHRINE_BROKEN) == rect.size.x * rect.size.y
			and c.dungeon.data.content_hash() == d.content_hash(), "peer %d: the broken shrine came as edits (dungeon = host's)" % c.peer)
		check_eq(c.s.client.combat.shrine_hp_at(float(r.s.tick)), 0, "peer %d: its shrine HP is 0" % c.peer)
	var after: int = da.stat("spawned")
	_tick(r, 3 * da.spawn_interval())  # twice as long once the shrine is broken
	check(da.spawns_now() and da.stat("spawned") > after,
		"three spawn intervals later: heretics still come to the dungeon (spawned %d -> %d)" % [after, da.stat("spawned")])
	# The surface player got nothing of the dungeon's combat; the two below did.
	var upr: SessionClient = up.s.client
	check(upr.enemy_msgs_on(Config.MAP_DUNGEON) == 0 and upr.shot_msgs_on(Config.MAP_DUNGEON) == 0
		and upr.combat.other_map == 0, "the surface player got no dungeon enemy or shot message (enemy %d, shot %d)" % [
		upr.enemy_msgs_on(Config.MAP_DUNGEON), upr.shot_msgs_on(Config.MAP_DUNGEON)])
	check(a.s.client.enemy_msgs_on(Config.MAP_DUNGEON) > 0 and b.s.client.shot_msgs_on(Config.MAP_DUNGEON) > 0,
		"the two below got the dungeon's enemies (%d) and shots (%d)" % [a.s.client.enemy_msgs_on(Config.MAP_DUNGEON),
		b.s.client.shot_msgs_on(Config.MAP_DUNGEON)])
	# The surface player goes down later: the shrine is broken in its map snapshot, its enemies = the host's.
	r.host.move_to_map(hm(r, up), Config.MAP_DUNGEON)
	_tick(r, 4)
	check(up.s.local.map_id == Config.MAP_DUNGEON and up.dungeon.data.count_value(WorldData.Layer.PLACEABLE,
		WorldData.PLACEABLE_SHRINE_BROKEN) == rect.size.x * rect.size.y, "a later arrival got the broken shrine in its map snapshot")
	check_eq(upr.combat.latest_hash(), r.host.combat_hash(Config.MAP_DUNGEON), "and the dungeon's heretics as the host has them")
	check_prediction("shrine breaker", a)
	_free_rig(r)


## The client miner under a north wall, a heretic 16 px east, the mouse on its body (the marked tile is the wall's): the host gives the blow
## to the heretic; the mouse on the wall it mines.
func _check_pick_points() -> void:
	var r: Rig = _rig("cleric")
	await await_frames(1)
	var d: WorldData = r.dungeon.data
	var c: Client = _join(r, 101, "miner")
	var m: NetMember = hm(r, c)
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	var at: Vector2i = Walls.NO_CELL
	var home: Vector2i = Aim.feet_cell(m.player.sim_position)
	for i: int in 81:
		var t: Vector2i = home + Vector2i(i % 9 - 4, i / 9 - 4)
		if Walls.is_face(d, t + Vector2i(0, -1)) and Walls.is_face(d, t + Vector2i(1, -1)) and not Movement.is_blocked(d, t) \
				and not Movement.is_blocked(d, t + Vector2i(1, 0)) and Walls.hardness(d, t + Vector2i(0, -2)) <= Config.HARDNESS_CAP_MINER:
			at = t
			break
	if not check(at != Walls.NO_CELL, "a spot under a wall near the arrival point"):
		return
	m.player.teleport(Arena.spawn_feet(at))
	_tick(r, 12)
	var foe: HereticSim = r.host.arenas[Config.MAP_DUNGEON].spawn_heretic(m.player.sim_position + Vector2(16, 0))
	foe.stun_ticks = 6000
	var before: String = d.content_hash()
	for wall: bool in [false, true]:
		foe.hp = Config.HERETIC_HP
		foe.pos = m.player.sim_position + Vector2(16, 0)
		c.action = swing_at(Combat.body_centre(foe.pos) if not wall else m.player.sim_position - Vector2(0, 24))
		_tick(r, 2)
		c.action = null
		_tick(r, PlayerSim.action_ticks(RigData.Anim.PICKAXE) + 12)
		check(Walls.owner_of(d, m.player.action_cell) != Walls.NO_CELL, "setup: the marked tile is the wall's (%s)" % m.player.action_cell)
		check_eq([foe.hp < Config.HERETIC_HP, d.content_hash() != before], [not wall, wall],
			"the mouse on the %s: [the heretic hit, the wall mined]" % ["wall" if wall else "heretic"])
	_free_rig(r)


## A late joiner mid-fight: the welcome has the downed host (vitals), the keyframe after it the heretic in
## its wind-up with the host's numbers; drawn at once, the wind-up shows.
func _check_late_join_mid_fight() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var f: Vector2 = spot(r)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var h: HereticSim = arena.spawn_heretic(f)
	var a: Client = _join(r, 101, "archer", f + Vector2(18, 0))
	r.s.local.player.teleport(f + Vector2(-60, 0))
	r.s.local.player.take_hit(Config.PLAYER_HP_MAX)
	var t: int = 0
	while not (h.state == HereticSim.State.ATTACK and h.state_ticks >= 10) and t < 400:
		a.action = swing_at(f)
		_tick(r)
		t += 1
	a.action = null
	check(h.state == HereticSim.State.ATTACK, "mid-fight: the heretic is %d ticks into an attack" % h.state_ticks)
	var late: Client = _join(r, 102, "cleric", null, false)
	check(late.s.active, "a late joiner came in")
	var on_late: NetMember = late.s.members[r.s.local.slot]
	late.s.client.draw_others()
	check(on_late.interp.latest().vitals != null and on_late.interp.latest().vitals.life == Vitals.Life.DOWN,
		"its welcome had the host down")
	check_eq(late.s.client.combat.latest_hash(), r.host.combat_hash(Config.MAP_SURFACE),
		"its keyframe after the welcome: the heretic as the host has it")
	late.s.client.combat.sample(float(r.s.tick - r.delay), SessionClient.interp_delay_ticks())
	var shown: HereticSim = null
	for hh: HereticSim in late.s.client.combat.arena.heretics:
		if hh.id == h.id:
			shown = hh
	check(shown != null and shown.state == HereticSim.State.ATTACK and absi(shown.state_ticks - h.state_ticks) <= 1
		and shown.hp == h.hp, "drawn at once: the wind-up %d ticks in (host %d), HP %d" % [shown.state_ticks if shown != null else -1,
		h.state_ticks, h.hp])
	_free_rig(r)


## Four players (host + 3 clients) fight two heretics with a 3-tick delay each way: everyone's HP view
## matches the host's at every batch, both die, the enemy view ends equal, the predictions only took host
## events. Also measured: how far a client draws a heretic from where the host has it (delay + buffer).
func _check_four_fight() -> void:
	var r: Rig = _rig("paladin")
	r.delay = 3
	await await_frames(1)
	var f: Vector2 = spot(r)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	var h1: HereticSim = arena.spawn_heretic(f)
	var h2: HereticSim = arena.spawn_heretic(f + Vector2(48, 0))
	r.s.local.player.teleport(f + Vector2(-18, 0))
	var cs: Array[Client] = [_join(r, 101, "archer", f + Vector2(24, -60)), _join(r, 102, "miner", f + Vector2(66, 0)),
		_join(r, 103, "cleric", f + Vector2(24, 70))]
	var worst_gap: float = 0.0
	var t: int = 0
	while (h1.alive() or h2.alive()) and t < 1500:
		var target: HereticSim = h1 if h1.alive() else h2
		r.action = swing_at(target.pos)
		for c: Client in cs:
			var mine: HereticSim = h2 if (c.peer == 102 and h2.alive()) or not h1.alive() else h1
			var drawn: Vector2 = _drawn_foe(r, c, mine.id, mine.pos)
			worst_gap = maxf(worst_gap, drawn.distance_to(mine.pos))
			c.action = swing_at(drawn)
		_tick(r)
		t += 1
	r.action = null
	for c: Client in cs:
		c.action = null
	_tick(r, Config.HERETIC_CORPSE_TICKS + 60)
	check(not h1.alive() and not h2.alive(), "four players killed two heretics in %d ticks" % t)
	var kills: int = r.s.local.combat_count("kills")
	for c: Client in cs:
		kills += hm(r, c).combat_count("kills")
		check_eq(hp_mismatches(r, c), 0, "four/peer %d: every batch decoded to the host's HP at that tick (codec, delivery)" % c.peer)
		check(_follows(c.s.client.combat.hp_seen(h1.id), host_hp_seq(r, h1.id))
			and _follows(c.s.client.combat.hp_seen(h2.id), host_hp_seq(r, h2.id)),
			"four/peer %d: both heretics' HP went the host's way (%s, %s)" % [c.peer, c.s.client.combat.hp_seen(h1.id),
			c.s.client.combat.hp_seen(h2.id)])
		check_eq(c.s.client.combat.latest_hash(), r.host.combat_hash(Config.MAP_SURFACE), "four/peer %d: its last enemy view = the host's" % c.peer)
		c.s.client.combat.sample(float(r.s.tick - r.delay), SessionClient.interp_delay_ticks())
		check(c.s.client.combat.arena.heretics.is_empty() and r.host.arenas[Config.MAP_SURFACE].heretics.is_empty(),
			"four/peer %d: the corpses are gone on the host and from its picture" % c.peer)
		check_eq(c.s.local.player.sim_position, hm(r, c).player.sim_position, "four/peer %d: where the host has it" % c.peer)
		check_prediction("four/peer %d" % c.peer, c)
	check_eq(kills, 2, "two kills")
	var total: int = 0
	for k: String in r.bytes_by_kind:
		total += r.bytes_by_kind[k]
	note("four fight, host -> 3 clients over %d ticks: %s (all %d B)" % [r.s.tick, r.bytes_by_kind, total])
	_free_rig(r)


# --- the telegraph against the delay ---------------------------------------------------------------

## A client stands in a heretic's reach; the heretic starts its attack at host tick T. With a one-way delay
## of D ticks, the client draws the wind-up from tick T + D on (the batch goes at once, the wind-up is
## drawn fresh); a dash pressed R ticks after that dodges the knife (lands at T + 30) while the dash frame
## reaches the host by then: R <= 29 - 2 D. Measured for D = 0, 3, 6, 9 by trying every R.
## Assumed, not measured (M4-fix review): the client draws at host time "now - D" (its RemoteClock exact, so
## "seen D ticks after" follows from the sample time the test passes), and nothing of a map entry's build time
## (README "M4b 판정"). The test's link delays only what this rig delays (all messages, both ways).
func _check_telegraph_window() -> void:
	var lines: PackedStringArray = []
	for d: int in [0, 3, 6, 9]:
		var expect: int = Config.HERETIC_TELEGRAPH_TICKS - 1 - 2 * d
		var early: Array = await _dodge_try(d, 0)
		var last_in: Array = await _dodge_try(d, expect)
		var too_late: Array = await _dodge_try(d, expect + 1)
		var seen_after: int = last_in[1]
		var e0: bool = early[0]
		var l0: bool = last_in[0]
		var t0: bool = too_late[0]
		var latest: int = expect if e0 and l0 and not t0 else -1
		check(e0 and l0 and not t0,
			"delay %d ticks each way: a dash pressed 0 or %d ticks after the wind-up shows dodges, %d ticks after is hit (%s %s %s)" % [
			d, expect, expect + 1, early[0], last_in[0], too_late[0]])
		check_eq(seen_after, d, "delay %d: the wind-up shows %d ticks after the host started it" % [d, d])
		lines.append("one-way %d ms: wind-up seen %d ms after it started, dash still in time up to %d ms after (%d ms without the fresh wind-up)" % [
			roundi(d * 1000.0 / 60.0), roundi(seen_after * 1000.0 / 60.0), roundi((latest + 1) * 1000.0 / 60.0),
			roundi((latest + 1 - SessionClient.interp_delay_ticks()) * 1000.0 / 60.0)])
	note("telegraph %d ms, host time, no rewind: %s" % [roundi(Config.HERETIC_TELEGRAPH_TICKS * 1000.0 / 60.0), "; ".join(lines)])


## One try: [dodged, ticks from the attack's start until the client drew the wind-up].
func _dodge_try(d: int, react: int) -> Array:
	var r: Rig = _rig("cleric")
	r.delay = d
	await await_frames(1)
	var f: Vector2 = spot(r)
	var arena: Arena = r.host.arenas[Config.MAP_SURFACE]
	r.s.local.player.teleport(r.surface.data.altar_center_px() + Vector2(0, 40))
	var c: Client = _join(r, 101, "miner", f + Vector2(16, 0), false)
	var m: NetMember = hm(r, c)
	var h: HereticSim = arena.spawn_heretic(f)
	h.cooldown = 0
	var start: int = -1
	var seen: int = -1
	var dashed: bool = false
	var hp: int = m.player.vitals.hp
	for t: int in 120:
		if start < 0 and h.state == HereticSim.State.ATTACK:
			start = r.s.tick
		if seen >= 0 and not dashed and r.s.tick >= seen + react:
			c.action = NetBot.Action.new()
			c.action.dir = Vector2i(1, 0)
			c.action.dash = true
			dashed = true
		elif dashed:
			c.action = null
		_tick(r)
		if start < 0 and h.state == HereticSim.State.ATTACK:
			start = r.s.tick
		if start >= 0 and seen < 0:
			c.s.client.combat.sample(float(r.s.tick - d), SessionClient.interp_delay_ticks())
			for hh: HereticSim in c.s.client.combat.arena.heretics:
				if hh.state == HereticSim.State.ATTACK:
					seen = r.s.tick
		if start >= 0 and r.s.tick > start + Config.HERETIC_TELEGRAPH_TICKS + 2:
			break
	var dodged: bool = m.player.vitals.hp == hp and start >= 0
	_note_near_miss(r, c, m, dodged and react == Config.HERETIC_TELEGRAPH_TICKS - 1 - 2 * d, "delay %d, dashed %d after" % [d, react])
	_free_rig(r)
	return [dodged, seen - start if seen >= 0 and start >= 0 else -1]


## combat.md "아슬아슬하게 비키기" in a session: the host alone judges the client's dash by the tick the knife came (`passed`: through it, not long gone);
## the client hears of the stamina with the host's state, as of a hit, and is no prediction error for it; that it passed it is told once.
func _note_near_miss(r: Rig, c: Client, m: NetMember, passed: bool, label: String) -> void:
	check_eq(r.host.arenas[Config.MAP_SURFACE].stat("near_misses"), int(passed), label + ": near misses the host counted")
	check_eq(c.s.client.combat.arena.stat("near_misses"), 0, label + ": none of the client's own")
	r.host.arenas[Config.MAP_SURFACE].heretics.clear()
	_tick(r, 2 * r.delay + 6)
	c.s.client.combat.passed.clear()
	c.s.client.combat.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
	check_eq(c.s.client.combat.passed, ([m.slot] if passed else []) as Array[int], label + ": shown on the client's own screen")
	c.s.client.combat.sample(float(r.s.tick), SessionClient.interp_delay_ticks())
	check_eq(c.s.client.combat.passed.size(), int(passed), label + ": once")
	var mine: Vitals = c.s.client.prediction.sim.vit
	var ahead: int = 1 + 2 * r.delay / Config.STAMINA_REGEN_TICKS  # the client is that much further in getting it back
	check(absi(mine.stamina - m.player.vitals.stamina) <= ahead, label + ": the same stamina on both (%d, the host's %d)" % [mine.stamina, m.player.vitals.stamina])
	check_prediction(label, c)


## When a guest's screen shows and sounds a near miss, once: his own as soon as he hears of it, another's as the dash he sees drawn gets there.
func _check_near_miss_shown() -> void:
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	sfx.clock_ms = 1000
	var r: Rig = _rig("cleric")
	await await_frames(1)
	var c: Client = _join(r, 101, "miner", spot(r))
	_tick(r, 3)
	var late: int = roundi(SessionClient.interp_delay_ticks())
	var tick: int = r.s.tick + 10
	for slot: int in [c.s.local.slot, r.s.local.slot] as Array[int]:
		var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
		e.kind = NetProtocol.ShotEvent.Kind.NEAR_MISS
		e.owner = slot
		e.tick = tick
		c.s.client.combat._on_skill_event(e)
		var heard: Array[int] = []
		for t: int in range(-2, late + 3):
			sfx.clock_ms += 1000
			sfx.played.clear()
			c.s.client._draw_combat(float(tick + t))
			if sfx.played.has(&"near_miss"):
				heard.append(t)
		check_eq(heard, [0 if slot == c.s.local.slot else late] as Array[int], "a near miss of slot %d on the screen of slot %d" % [slot, c.s.local.slot])
	_free_rig(r)


## Up or down the stairs the count of the third blow starts over, and who stays behind goes on with his. The host counts a guest's as the guest does.
func _check_third_left_behind() -> void:
	var r: Rig = _rig("cleric")
	await await_frames(1)
	var c: Client = _join(r, 101, "miner", spot(r))
	_tick(r, 3)
	var m: NetMember = hm(r, c)
	check(r.host.arenas[Config.MAP_SURFACE].third.on, "setup: it is counted")
	var both: Array[Player] = [m.player, r.s.local.player]
	for p: Player in both:
		for i: int in 2:
			p.strokes.begins(&"sword", p.own_clock)
			p.strokes.lands(&"sword", p.own_clock)
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	r.host.move_to_map(m, Config.MAP_SURFACE)
	for p: Player in both:
		p.strokes.begins(&"sword", p.own_clock)
	check_eq(both.map(func(p: Player) -> int: return p.strokes.of_three()), [0, 2], "the next is his first; of the one who stayed it is the third")
	_free_rig(r)


# --- the host's clock for a silent client --------------------------------------------------------

## A client that stops sending after a hit: its invulnerability still ends (the host steps it after
## Config.NET_HOST_STEPS_AFTER_TICKS); downed and silent, it still dies on time.
func _check_silent_client() -> void:
	var r: Rig = _rig("cleric")
	await await_frames(1)
	var c: Client = _join(r, 101, "miner", spot(r))
	var m: NetMember = hm(r, c)
	c.ticking = false
	m.player.take_hit(10)
	var t: int = 0
	while m.player.vitals.invuln_ticks > 0 and t < 200:
		_tick(r)
		t += 1
	check(m.player.vitals.invuln_ticks == 0 and t <= Config.HURT_INVULN_TICKS + Config.NET_HOST_STEPS_AFTER_TICKS + 2,
		"a silent client's invulnerability ended on host time after %d ticks (stepped by the host %d times)" % [t, m.host_steps])
	_tick(r, 10)
	m.player.take_hit(Config.PLAYER_HP_MAX)
	t = 0
	while m.player.vitals.life == Vitals.Life.DOWN and t < Config.DOWN_TICKS + 200:
		_tick(r)
		t += 1
	check(m.player.vitals.life == Vitals.Life.DEAD and t <= Config.DOWN_TICKS + Config.NET_HOST_STEPS_AFTER_TICKS + 2,
		"a silent downed client died after %d ticks (down time %d + the host's wait)" % [t, Config.DOWN_TICKS])
	c.ticking = true
	_tick(r, Config.RESPAWN_TICKS + 40)
	check(m.player.vitals.alive(), "and it respawned when it was due")
	_free_rig(r)


# --- M4-fix ----------------------------------------------------------------------------------------

## ● gameplay-design §2.6 "성직자는 즉시" whoever else holds F too and whatever the slots' order: a paladin
## host (slot 0) and a cleric client revive a downed client at once; a downed archer host, revived by a
## paladin and a cleric client in either slot order, too (before: the first reviver in slot order set the
## time, 300 ticks; review probes).
func _check_two_revivers() -> void:
	# The host (paladin, slot 0) and a cleric client hold F by a downed archer client.
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var f: Vector2 = spot(r)
	var down: Client = _join(r, 101, "archer", f)
	var cl: Client = _join(r, 102, "cleric", f + Vector2(-10, 0))
	var md: NetMember = hm(r, down)
	r.s.local.player.teleport(f + Vector2(10, 0))
	md.player.take_hit(Config.PLAYER_HP_MAX)
	_tick(r, 2)
	r.action = holding_f()
	cl.action = holding_f()
	var t: int = 0
	while md.player.vitals.life == Vitals.Life.DOWN and t < Config.REVIVE_TICKS + 10:
		_tick(r)
		t += 1
	check(md.player.vitals.alive() and t <= 3, "paladin host (slot 0) + cleric client holding F: revived at once (%d ticks)" % t)
	_free_rig(r)
	# A downed archer host: a paladin and a cleric client, both slot orders.
	for order: Array in [["paladin", "cleric"], ["cleric", "paladin"]]:
		var class_a: String = order[0]
		var class_b: String = order[1]
		var r2: Rig = _rig("archer")
		await await_frames(1)
		var at: Vector2 = spot(r2)
		r2.s.local.player.teleport(at)
		var c1: Client = _join(r2, 101, class_a, at + Vector2(10, 0))
		var c2: Client = _join(r2, 102, class_b, at + Vector2(-10, 0))
		r2.s.local.player.take_hit(Config.PLAYER_HP_MAX)
		_tick(r2, 2)
		c1.action = holding_f()
		c2.action = holding_f()
		var u: int = 0
		while r2.s.local.player.vitals.life == Vitals.Life.DOWN and u < Config.REVIVE_TICKS + 10:
			_tick(r2)
			u += 1
		check(r2.s.local.player.vitals.alive() and u <= 3, "%s (slot %d) and %s (slot %d) holding F by the downed host: revived at once (%d ticks)" % [
			class_a, hm(r2, c1).slot, class_b, hm(r2, c2).slot, u])
		_free_rig(r2)


## A client that stood still for over a second is hit (host events only): with a one-way delay of 3 or 9
## ticks the host never steps it itself and the prediction takes the hit as the host's event alone (no
## vitals correction): the clock debt counts only while it is timed (README "M4-fix 클라이언트 시계").
## Before, the idle second counted as silence: the host stepped it at once and then ran its frames too.
func _check_idle_then_hit() -> void:
	for d: int in [3, 9]:
		var r: Rig = _rig("cleric")
		r.delay = d
		await await_frames(1)
		var c: Client = _join(r, 101, "miner", spot(r))
		var m: NetMember = hm(r, c)
		_tick(r, 70)  # standing: no frame at all
		var start_hp: int = m.player.vitals.hp
		m.player.take_hit(12)
		var t: int = 0
		while (not m.player.vitals.idle() or not c.s.local.player.vitals.idle()) and t < 400:
			_tick(r)
			t += 1
		_tick(r, 2 * d + 6)
		check(m.player.vitals.idle() and m.player.vitals.hp == start_hp - 12, "delay %d: the hit landed and its timers ran out (%d ticks)" % [d, t])
		check_eq(m.host_steps, 0, "delay %d: the host never stepped the client itself" % d)
		check_eq(c.s.local.player.sim_position, m.player.sim_position, "delay %d: where the host has it" % d)
		check(c.s.client.prediction.event_corrections >= 1, "delay %d: the hit came as the host's event" % d)
		check_prediction("idle then hit, delay %d" % d, c)
		_free_rig(r)


## A downed client that sends one frame every 20 ticks still dies on host time (the clock debt passes the
## threshold, the host steps it; before, any frame reset the host's silence count, review probe: 94 of 1800
## down ticks after 1890 host ticks).
func _check_trickle_client() -> void:
	var r: Rig = _rig("cleric")
	await await_frames(1)
	var c: Client = _join(r, 101, "miner", spot(r))
	var m: NetMember = hm(r, c)
	_tick(r, 5)
	m.player.take_hit(Config.PLAYER_HP_MAX)
	var t: int = 0
	while m.player.vitals.life == Vitals.Life.DOWN and t < Config.DOWN_TICKS + 300:
		c.ticking = t % 20 == 0
		_tick(r)
		t += 1
	c.ticking = true
	check(m.player.vitals.life == Vitals.Life.DEAD and t <= Config.DOWN_TICKS + Config.NET_HOST_STEPS_AFTER_TICKS + 2,
		"a client trickling a frame every 20 ticks died %d host ticks after going down (down time %d + the host's wait %d; host steps %d)" % [
		t, Config.DOWN_TICKS, Config.NET_HOST_STEPS_AFTER_TICKS, m.host_steps])
	_free_rig(r)


## Audit 12-11 #14: the host stands still for `n` ticks of real time (a long frame) while the clients tick on; Godot then runs at most 8 of the
## lost physics ticks back to back (the first measures the whole stall, the others none), and only after them the clients' packets come.
func _stall(r: Rig, n: int) -> void:
	r.stall = 1
	_tick(r, n)
	r.stall = 2
	for k: int in mini(n, 8):
		r.host_elapsed = float(n) if k == 0 else 0.0
		_tick(r)
	r.stall = 0


## Audit 12-11 #14: after a host stall a client that keeps swinging is back at its usual input delay within a second (its unacknowledged
## frames): the time the stall lost counts for its timed frames too (NetMember.clock_lost), where before every stall added its lost ticks to
## the delay for as long as the player kept a timer running. The rule that saved-up frames never run a timer faster than real time holds: a
## dashing client is not stepped by the host through a stall.
func _check_host_stall_swinging() -> void:
	var r: Rig = _rig("cleric")
	r.delay = 2
	await await_frames(1)
	var c: Client = _join(r, 101, "paladin", spot(r))
	var m: NetMember = hm(r, c)
	_tick(r, 20)
	c.action = swing_at(m.player.sim_position + Vector2(24, 0))
	_tick(r, 60)
	var usual: int = c.s.client.prediction.pending.size()
	for n: int in [18, 42]:
		_stall(r, n)
		_tick(r, 60)
		var after: int = c.s.client.prediction.pending.size()
		check(after <= usual + 3, "a %d ms host stall while swinging: %d unacknowledged frames a second later (%d before)" % [
			n * 1000 / Config.NET_TICK_RATE, after, usual])
	c.action = null
	_tick(r, 120)
	var steps: int = m.host_steps
	var dash: NetBot.Action = NetBot.Action.new()
	dash.dir = Vector2i(0, 1)
	dash.dash = true
	c.action = dash
	_tick(r)
	c.action = null
	_tick(r, 2)
	_stall(r, 42)
	_tick(r, 60)
	check_eq(m.host_steps, steps, "a 700 ms host stall in a dash: the host never steps the client itself")
	check_eq(c.s.client.prediction.vitals_corrections, 0, "and nothing of its vitals is corrected")
	_free_rig(r)


## ● R116: a guest in the rare armour dashes for 28 on their own screen at once and on the host alike, with nothing to set right: four in a row,
## where 35 gives three.
func _check_light_dash() -> void:
	var r: Rig = _rig("cleric")
	r.delay = 2
	await await_frames(1)
	var c: Client = _join(r, 101, "paladin", spot(r))
	var m: NetMember = hm(r, c)
	m.player.inventory.wear(ItemStack.new(&"armor_rare", 1, 0))
	m.inventory_dirty = true
	_tick(r, 20)
	var mine: Player = c.s.local.player
	mine.gear_on = true  # as Main has it for a session's own player
	check(mine.inventory.armor != null and mine.inventory.armor.id == &"armor_rare", "setup: the guest knows what they wear")
	var last: int = 0
	for n: int in 4:
		var had: int = c.s.client.prediction.sim.vit.stamina
		last = had
		var dash: NetBot.Action = NetBot.Action.new()
		dash.dir = Vector2i(0, 1) if n % 2 == 0 else Vector2i(0, -1)
		dash.dash = true
		c.action = dash
		_tick(r)
		c.action = null
		check_eq(c.s.client.prediction.sim.vit.stamina, had - 28, "dash %d: 28 at once on the guest's screen" % n)
		_tick(r, 2 * r.delay + 6)
		check_eq(m.player.vitals.stamina, c.s.client.prediction.sim.vit.stamina, "dash %d: the host has as much" % n)
		_tick(r, Config.DASH_COOLDOWN_TICKS)
	check(last >= 28 and last < 35, "setup: the fourth began where 35 would not have (%d)" % last)
	check_eq(c.s.client.prediction.vitals_corrections, 0, "nothing to set right (%s)" % c.s.client.prediction.last_vitals_mismatch)
	_free_rig(r)


## Audit 12-11 #14 review: a host stall does not switch off the M4-fix fallback. A downed client keeps sending through a 700 ms and a 1 s host
## stall, then goes silent: the host still steps it itself, so it dies on host time (the stall's allowance may add at most its own ticks to
## the wait). Before: the stall's allowance capped the debt below the threshold, the host never stepped it and it stayed down for good.
func _check_host_stall_then_silent() -> void:
	for n: int in [42, 60]:
		var r: Rig = _rig("cleric")
		await await_frames(1)
		var c: Client = _join(r, 101, "miner", spot(r))
		var m: NetMember = hm(r, c)
		_tick(r, 20)
		m.player.take_hit(Config.PLAYER_HP_MAX)
		_tick(r, 4)
		_stall(r, n)
		_tick(r, 20)
		c.ticking = false
		var t: int = 0
		while m.player.vitals.life == Vitals.Life.DOWN and t < Config.DOWN_TICKS + 600:
			_tick(r)
			t += 1
		check(m.player.vitals.life == Vitals.Life.DEAD and m.host_steps > 0
			and t <= Config.DOWN_TICKS + Config.NET_HOST_STEPS_AFTER_TICKS + InputGate.MAX_REFILL_TICKS,
			"a %d ms host stall, then a silent downed client: it died on host time after %d ticks (life %s, stepped by the host %d times)" % [
				n * 1000 / Config.NET_TICK_RATE, t, m.player.vitals.life, m.host_steps])
		_free_rig(r)


## A modified client sends saved-up frames at once: after a hit, 30 frames walking east in one packet do not
## move it before its stagger (Config.HURT_TICKS) has run on host time; two dash frames 41 frames apart sent
## together start at least the dash's cooldown apart in host ticks (before: walking 5 host ticks after the
## hit, dashes 12 ticks apart; review probes). The host holds the frames back (InputGate.put_back).
func _check_burst_client() -> void:
	var r: Rig = _rig("cleric")
	await await_frames(1)
	var c: Client = _join(r, 101, "miner", spot(r))
	var m: NetMember = hm(r, c)
	_tick(r, 40)
	c.ticking = false
	m.player.take_hit(10)
	var hit_at: int = r.s.tick
	var at: Vector2 = m.player.sim_position
	var next: int = m.gate.last_seq + 1
	var walk: Array[NetProtocol.InputFrame] = []
	for i: int in 30:
		walk.append(NetProtocol.InputFrame.new(next + i, Vector2i(1, 0)))
	r.host.on_input(c.peer, NetProtocol.encode_inputs(walk))
	var moved_at: int = -1
	for i: int in 60:
		_tick(r)
		if moved_at < 0 and m.player.sim_position != at:
			moved_at = r.s.tick
	check(moved_at - hit_at >= Config.HURT_TICKS, "30 walking frames in one packet after a hit: it moved %d host ticks after the hit (stagger %d)" % [
		moved_at - hit_at, Config.HURT_TICKS])
	check(m.frames_held > 0, "the host held frames back (%d)" % m.frames_held)
	_tick(r, 200)  # its timers run out, stamina full
	next = m.gate.last_seq + 1
	var burst: Array[NetProtocol.InputFrame] = []
	for i: int in 64:
		var fr: NetProtocol.InputFrame = NetProtocol.InputFrame.new(next + i, Vector2i(0, 1))
		fr.dash = i == 0 or i == 41
		burst.append(fr)
	var dash_ticks: Array[int] = []
	var dashes: int = m.combat_count("dashes")
	r.host.on_input(c.peer, NetProtocol.encode_inputs(burst.slice(0, 32)))
	r.host.on_input(c.peer, NetProtocol.encode_inputs(burst.slice(32, 64)))
	for i: int in 120:
		_tick(r)
		if m.combat_count("dashes") > dashes:
			dashes = m.combat_count("dashes")
			dash_ticks.append(r.s.tick)
	check(dash_ticks.size() == 2 and dash_ticks[1] - dash_ticks[0] >= Config.DASH_COOLDOWN_TICKS + Config.DASH_TICKS,
		"two dash frames 41 frames apart sent at once: dashes at host ticks %s (cooldown %d + dash %d)" % [dash_ticks,
		Config.DASH_COOLDOWN_TICKS, Config.DASH_TICKS])
	_free_rig(r)


## A dungeon heretic in its wind-up by the stairs when the last player there flees up; the map empties:
## the attack stops without its knife, an arrow in the air is gone, no urgent enemy batch is made for the
## empty map. Back down at the arrival point (at the heretic's side) the client is not hit before a whole
## new telegraph after its map entry (before: the frozen wind-up struck about 8 ticks after the arrival).
func _check_leave_mid_windup() -> void:
	var r: Rig = _rig("cleric")
	r.delay = 3
	await await_frames(1)
	var c: Client = _join(r, 101, "archer")
	var m: NetMember = hm(r, c)
	var da: Arena = r.host.arenas[Config.MAP_DUNGEON]
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	_tick(r, 12)
	check(c.s.local.map_id == Config.MAP_DUNGEON, "the client went down")
	var arrival: Vector2 = DungeonGen.arrival_point(r.dungeon.data)
	var h: HereticSim = da.spawn_heretic(arrival + Vector2(14, 0))
	check(Movement.can_stand(r.dungeon.data, h.pos), "the heretic stands by the arrival point")
	da.player_attack(m.player, &"bow", Combat.aim_code(Vector2.DOWN))
	var t: int = 0
	while not (h.state == HereticSim.State.ATTACK and h.state_ticks >= 8) and t < 120:
		_tick(r)
		t += 1
	check(h.state == HereticSim.State.ATTACK and h.state_ticks < Config.HERETIC_TELEGRAPH_TICKS, "mid wind-up (%d ticks in)" % h.state_ticks)
	r.host.move_to_map(m, Config.MAP_SURFACE)
	_tick(r)
	check(h.state != HereticSim.State.ATTACK and da.shots.is_empty() and da.stat("knife_swings") == 0,
		"the dungeon emptied: the attack stopped without its knife, the arrow is gone")
	var urgent: int = r.host.enemy_urgent_sends
	_tick(r, 60)
	check(da.attacks_started == 0 and r.host.enemy_urgent_sends == urgent, "nothing urgent is sent for the empty map")
	var hp: int = m.player.vitals.hp
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	t = 0
	while c.s.local.map_id != Config.MAP_DUNGEON and t < 60:
		_tick(r)
		t += 1
	var entered: int = r.s.tick
	while r.s.tick - entered < Config.HERETIC_TELEGRAPH_TICKS:
		_tick(r)
	check(m.player.vitals.hp == hp and m.player.sim_position.distance_to(h.pos) < Config.HERETIC_HIT_REACH_PX,
		"back down at its side: no knife within a telegraph of the map entry (hp %d, %.1f px)" % [m.player.vitals.hp,
		m.player.sim_position.distance_to(h.pos)])
	c.s.client.combat.sample(float(r.s.tick - r.delay), SessionClient.interp_delay_ticks())
	check(c.s.client.combat.arena.shots.is_empty(), "the client draws no stale arrow")
	_free_rig(r)


## A client dies in the dungeon (gives up): its bag stays below, the host respawns it at its spawn slot on
## the surface and streams it the surface; the client ends there, alive, where the host has it, with no
## prediction error (the review's probe, now a test).
func _check_dungeon_death() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var a: Client = _join(r, 101, "herbalist")
	var m: NetMember = hm(r, a)
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	_tick(r, 8)
	check(a.s.local.map_id == Config.MAP_DUNGEON, "the client went down")
	m.player.inventory.add(&"stone_a", 20)
	m.inventory_dirty = true
	_tick(r, 3)
	m.player.take_hit(Config.PLAYER_HP_MAX)
	_tick(r, 3)
	a.action = holding_f()
	var t: int = 0
	while m.player.vitals.life != Vitals.Life.DEAD and t < 200:
		_tick(r)
		t += 1
	a.action = null
	var died_at: int = r.s.tick
	t = 0
	while not (m.player.vitals.alive() and a.s.local.map_id == Config.MAP_SURFACE) and t < Config.RESPAWN_TICKS + 200:
		_tick(r)
		t += 1
	_tick(r, 10)
	check(m.map_id == Config.MAP_SURFACE and m.player.sim_position == r.surface.spawn_point(m.slot) and m.player.vitals.alive(),
		"died in the dungeon: respawned %d ticks later at its spawn slot on the surface" % (r.s.tick - died_at - 10))
	check(a.s.local.map_id == Config.MAP_SURFACE and a.s.local.player.sim_position == m.player.sim_position
		and a.s.local.player.vitals.alive(), "the client is on the surface where the host has it, alive")
	check(a.dungeon.data.content_hash() == r.dungeon.data.content_hash()
		and r.dungeon.data.count_value(WorldData.Layer.PLACEABLE, WorldData.PLACEABLE_BAG) == 1, "the bag stays in the dungeon (its copy = the host's)")
	check(a.surface.data.content_hash() == r.surface.data.content_hash(), "its surface = the host's")
	check_prediction("dungeon death", a)
	_free_rig(r)


## The respawn waits while the member's map is still streaming (SessionHost.respawn_pending): a dead
## client is moved to the dungeon a few ticks before its respawn, with 1-byte snapshot chunks (the dungeon
## takes about 40 ticks); the respawn comes only after that map entry, then it is sent the surface.
func _check_respawn_waits_for_stream() -> void:
	var r: Rig = _rig("paladin")
	await await_frames(1)
	var a: Client = _join(r, 101, "miner", spot(r))
	var m: NetMember = hm(r, a)
	m.player.take_hit(Config.PLAYER_HP_MAX)
	_tick(r, 2)
	a.action = holding_f()
	var t: int = 0
	while m.player.vitals.life != Vitals.Life.DEAD and t < 200:
		_tick(r)
		t += 1
	a.action = null
	while m.player.vitals.life_ticks < Config.RESPAWN_TICKS - 5:
		_tick(r)
	var saved: int = WorldSnapshot.chunk_bytes
	WorldSnapshot.chunk_bytes = 1
	r.host.move_to_map(m, Config.MAP_DUNGEON)
	WorldSnapshot.chunk_bytes = saved
	var pending_ticks: int = 0
	var respawned_while_streaming: bool = false
	t = 0
	while not (m.player.vitals.alive() and a.s.local.map_id == Config.MAP_SURFACE) and t < 400:
		_tick(r)
		t += 1
		if m.respawn_pending:
			pending_ticks += 1
		if m.player.vitals.alive() and r.host.streams.has(a.peer) and r.host.streams[a.peer].map == Config.MAP_DUNGEON:
			respawned_while_streaming = true
	_tick(r, 10)
	check(pending_ticks > 10 and not respawned_while_streaming,
		"the respawn waited %d ticks for the dungeon's stream to end" % pending_ticks)
	check(m.map_id == Config.MAP_SURFACE and m.player.vitals.alive() and m.player.sim_position == r.surface.spawn_point(m.slot),
		"then respawned at its spawn slot on the surface")
	check(a.s.local.map_id == Config.MAP_SURFACE and a.s.local.player.sim_position == m.player.sim_position
		and a.surface.data.content_hash() == r.surface.data.content_hash(), "the client followed (surface = host's)")
	_free_rig(r)
