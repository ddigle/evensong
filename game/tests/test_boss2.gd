extends "res://tests/base_test.gd"
## 2-3 (● gameplay-design §9 "보스 2 타락한 성자", R77): the corrupted saint's rules.

const B := preload("res://tests/test_boss.gd")
## The heretic leader's fight of leader_trace() as the build before this piece ran it (recorded on main 6df28cc + r77_world.evw): its wire
## events' bytes, its notes, its random stream and its file section.
const LEADER_GOLDEN: String = "be82e04452fec5b0c6ebbe3c282f00fe"

var _nodes: Array[Node] = []


func run() -> Array[String]:
	check_eq(leader_trace(), LEADER_GOLDEN, "the leader fight is byte for byte the one before this piece")
	for n: Node in _nodes:
		if is_instance_valid(n) and n.get_parent() == null:
			n.free()
	return failures


func player(d: WorldData, class_id: String, at: Vector2) -> Player:
	var p: Player = Player.new()
	p.setup(d, class_id, at)
	p.skills_on = true
	p.potions_on = true
	_nodes.append(p)
	return p


## A whole logged fight with the leader: a paladin circling it and a miner beside it, a pillar broken, the phase 2 call, a reset, a kill.
## Returns an MD5 of everything it put out.
func leader_trace() -> String:
	var d: WorldData = B.open_dungeon()
	d.progress = WorldProgress.new()
	var pillars: Array[Vector2i] = [Vector2i(17, 12), Vector2i(25, 12)]
	var a: Arena = B.fight_on(d, B.test_room(pillars))
	a.logging = true
	var out: PackedByteArray = PackedByteArray()
	var p: Player = player(d, "paladin", B.near_home(a, Vector2(0, 24)))
	var m: Player = player(d, "miner", B.near_home(a, Vector2(60, 0)))
	var party: Array[Player] = [p, m]
	for t: int in 3600:
		p.sim_position = a.boss.sim.home + Vector2.from_angle(t / 90.0) * (30.0 + 50.0 * absf(sin(t / 200.0)))
		p.vitals.hp = Config.PLAYER_HP_MAX
		m.vitals.hp = Config.PLAYER_HP_MAX
		if t % 30 == 0:
			a.boss.hit(7, p.get_instance_id())
		if t == 900:
			for i: int in 20:
				a.boss.blow(0, m.get_instance_id(), true)
		if t == 1500:
			a.boss.hit(a.boss.sim.hp / 2 + 40, m.get_instance_id())
		if t == 2400:
			a.boss.reset("trace")
		if t == 3300:
			a.boss.hit(100000, p.get_instance_id())
		for e: EditLog.WorldEdit in a.step(party):
			EditLog.apply_to_data(d, e)
		if not a.shot_events.is_empty():
			out.append_array(NetProtocol.encode_shots(d.map_id, a.shot_events))
			a.shot_events.clear()
		if t % 100 == 0:
			out.append_array((a.boss.describe() + str(a.boss.rng.state) + str(a.heretics.size())).to_utf8_buffer())
			out.append_array(WorldSave._boss_bytes(a.boss))
	out.append_array("\n".join(a.boss.take_events()).to_utf8_buffer())
	return WorldSnapshot.md5(out).hex_encode()
