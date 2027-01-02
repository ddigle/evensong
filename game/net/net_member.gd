class_name NetMember
extends RefCounted
## One player of a session: spawn slot, peer, class and the Player node in the world. The host
## gives a remote client's member an InputGate; a client gives every other player an Interpolation.
## M2b: the host keeps every member's inventory (Player.inventory, the one copy that counts), counts
## its requests (done, refused by reason) and rate-limits them (request tokens); a client's own
## member holds the inventory the host last sent it.
## M3b: every member is on one map (`map_id`). On the host that is the truth (its Player lives in that
## map's world and steps on its data); a client knows its own map (the one it has loaded) and the
## others' from their states, and draws only the players on its own map.
## M4b: the host owns every member's vitals (its Player's PlayerSim), and the state carries them. It keeps
## the member's clock against host time while it is timed (M4-fix, SessionHost.run_client_frames: the clock
## debt; frames held back so they never run ahead; the host steps it itself more than
## Config.NET_HOST_STEPS_AFTER_TICKS behind: host_steps), and what the member's player went through (combat).

var slot: int = -1
## Peer id on the host (1 = the host itself); 0 on clients, which only know slots.
var peer_id: int = 0
var class_id: String = ""
## 2-4a: its body's colours (NetProtocol.look_code; 0 = the drawn ones), as NetSession.add_member put them on its Player.
var look: int = 0
## format-29: what the others see of what it wears (Gear.look_of), as everyone was last told: the host's own reckoning (SessionHost._send_worn),
## on a client the player info's and the worn message's. Nothing draws it yet.
var worn_look: int = 0
## M3b: the map this player is on (Config.MAP_SURFACE, MAP_DUNGEON).
var map_id: int = Config.MAP_SURFACE
var player: Player
## Host: input check of a remote client's frames.
var gate: InputGate
## Host: the tick a packet of a remote client's frames last came (one who stands still sends none), and what a boss's fall last put into its
## bag ([item, count] rows), when and on which map: for SessionHost._share_back.
var heard_tick: int = 0
var share: Array = []
var share_tick: int = 0
var share_map: int = 0
## Host: the last refusal of a boss's call it was told, and when (SessionHost._say_refused).
var refusal_told: String = ""
var refusal_told_tick: int = 0
## Client: another player's received states.
var interp: Interpolation
## Host (M2b): request budget in ticks (a request costs Config.NET_OP_INTERVAL_TICKS, a tick adds 1,
## at most NET_OP_BURST requests' worth), requests handled by op name and refused by reason, and
## whether the owner needs its inventory sent.
var op_budget: int = OP_BUDGET_MAX
var ops_done: Dictionary[String, int] = {}
var ops_refused: Dictionary[String, int] = {}
var inventory_dirty: bool = false
## Host (M3b): pickaxe swings that landed on nothing breakable, by reason (Mining: no wall, too hard, ...).
var swings_missed: Dictionary[String, int] = {}
## Actions this member's player started (host: simulated; client: seen), by action name.
var actions_seen: Dictionary[String, int] = {}
const OP_BUDGET_MAX: int = Config.NET_OP_BURST * Config.NET_OP_INTERVAL_TICKS
## Host (M4b; M4-fix): host ticks minus frames run while this member is timed (its clock debt), frames
## held back for a later tick (they would have run ahead of host time), ticks the host stepped it itself,
## a respawn waiting for a map stream to end, and combat counts (hurt, downed, died, revived, hits and
## kills on heretics).
var clock_debt: int = 0
## Audit 12-11 #14: real time minus host ticks while this member is timed (a host stall: Godot runs at most 8 of the lost physics ticks), signed
## (the catch-up ticks that measure no time take it back). Its whole ticks let that many more frames run (SessionHost.run_client_frames).
var clock_lost: float = 0.0
var frames_held: int = 0
var host_steps: int = 0
var host_stepping: bool = false
var respawn_pending: bool = false
## Host (M5c): consecutive frames of this member with F held while up (the altar is picked up after
## Config.ALTAR_PICKUP_HOLD_TICKS of them, SessionHost._altar_lift), and whether its waiting respawn was logged (the
## altar is carried).
var altar_hold: int = 0
var respawn_wait_logged: bool = false
## Host (M13 review): its LEAVE request ran (SessionHost._leave): nothing of it runs any more; it is gone once its client disconnects.
var leaving: bool = false
## Host: the piece of gear this member mended or made last while the one more blow on it may come (Hammer; null: none), its recipe, and the host tick it was
## done at (SessionHost._strike).
var hot: ItemStack = null
var hot_recipe: Crafting.Recipe = null
var hot_at: int = 0
## And what it brewed last (Brew): the potions in that pot (0: none), which hot_recipe and hot_at go for too, and those stirred towards the next herb.
var pot: int = 0
var stirred: int = 0
var combat: Dictionary[String, int] = {}
## Host (M9c): this member's client's copy of its skill state as the host works it out (the last skills message's state run on with
## its moving / up flags, SessionHost._tick_skills: what the client shows now) and how many skills messages it got
## (SessionHost._send_skills sends again when the real state left the copy).
var skills_copy: SkillState = SkillState.new()
var skills_copy_moving: bool = false
var skills_copy_alive: bool = true
var skills_msgs: int = 0
## Host: what this member's client was last told of a fight that is on (SessionHost._send_fights), by boss: [its FightRecord, what was told (Vector3i)].
var fights_told: Dictionary[int, Array] = {}
## Host (M10b): this member's zeal as its last ZEAL event said it (percent, the host tick it runs out; 0 / 0 = none), so a zeal
## given, renewed or ended early (a death) goes out once and one running out on time sends nothing.
var zeal_sent_pct: int = 0
var zeal_sent_until: int = 0
## M10-fix: and whether it said a prayer's zeal (not only a meditation's).
var zeal_sent_prayer: bool = false
## Host: until which of its ticks this member's roast and soup work as its last FOOD event said (0: none; SessionHost._food_changes).
var roast_sent_until: int = 0
var soup_sent_until: int = 0
## Host (M11c): this client's creature batches (what it can see differs per client: SessionHost._send_creatures).
var creature_cast: StateBroadcast = StateBroadcast.new()
var _last_action_start: float = -1.0


## A member with a new Player (driven by the session, not the keys) added under `parent`.
static func create(data: WorldData, parent: Node, p_slot: int, p_peer_id: int, p_class_id: String, pos: Vector2,
		facing: int) -> NetMember:
	var m: NetMember = NetMember.new()
	m.slot = p_slot
	m.peer_id = p_peer_id
	m.class_id = p_class_id
	m.player = Player.new()
	m.player.name = StringName("Player%d" % p_slot)
	m.player.local_input = false
	m.player.setup(data, p_class_id, pos, facing)
	parent.add_child(m.player)
	return m


## Removes the Player node from the world.
func remove_player() -> void:
	if is_instance_valid(player):
		player.get_parent().remove_child(player)
		player.free()
	player = null


func state() -> NetProtocol.PlayerState:
	var s: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
	s.slot = slot
	s.pos = player.sim_position
	s.facing = player.facing
	s.walking = player.walking
	s.strolls = player.strolls and player.walking and player.action_anim < 0 and player.channel_tick == 0
	s.ack = gate.last_seq if gate != null else 0
	s.action = player.action_anim
	s.action_tick = player.action_tick
	s.drinks = player.sips()
	s.turn = player.shown.turn(player.facing) if player.action_anim >= 0 else 0
	s.held = player.seen_id()
	s.map = map_id
	s.vitals = player.vitals.copy() if not player.vitals.at_rest() else null
	s.channel = player.channel_tick  # M5c
	s.carrying = player.carrying_altar
	return s


func info() -> NetProtocol.PlayerInfo:
	var i: NetProtocol.PlayerInfo = NetProtocol.PlayerInfo.new()
	i.class_index = NetProtocol.class_index(class_id)
	i.look = look
	i.worn = worn_look  # format-29
	i.state = state()
	return i


## Host: one tick of request budget.
func refill_ops() -> void:
	op_budget = mini(op_budget + 1, OP_BUDGET_MAX)


## Host: pays for a request; false when the member is over its rate.
func take_op() -> bool:
	if op_budget < Config.NET_OP_INTERVAL_TICKS:
		return false
	op_budget -= Config.NET_OP_INTERVAL_TICKS
	return true


## Counts an action this member's player started (host: run; client: its own, predicted).
func count_action(action: int) -> void:
	var name: String = RigData.ANIM_NAMES[action]
	var n: int = actions_seen.get(name, 0)
	actions_seen[name] = n + 1


## Host (M4b): how many of combat event `what` this member's player went through.
func combat_count(what: String) -> int:
	var n: int = combat.get(what, 0)
	return n


## Host: how many requests were refused for `why`.
func refused(why: String) -> int:
	var n: int = ops_refused.get(why, 0)
	return n


## Host (M4b): one more of combat event `what` ("hurt", "downed", "died", "revived", "hits", "kills").
func count_combat(what: String, n: int = 1) -> void:
	var v: int = combat.get(what, 0)
	combat[what] = v + n


func count_done(op_name: String) -> void:
	var n: int = ops_done.get(op_name, 0)
	ops_done[op_name] = n + 1


## Counts a refused request; returns how many were refused for `why` so far.
func count_refused(why: String) -> int:
	var n: int = ops_refused.get(why, 0)
	n += 1
	ops_refused[why] = n
	return n


## Notes an action shown at host tick `t` (with its frames so far): counts each start once, also when the estimate of the
## host's tick stepped back (Interpolation.RemoteClock) and an action shown before shows again.
func note_action(action: int, action_tick: int, t: float) -> void:
	if action < 0:
		return
	var start: float = t - action_tick
	if start > _last_action_start + 1.5:
		var name: String = RigData.ANIM_NAMES[action]
		var n: int = actions_seen.get(name, 0)
		actions_seen[name] = n + 1
	_last_action_start = maxf(_last_action_start, start)
