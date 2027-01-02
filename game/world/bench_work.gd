class_name BenchWork
extends RefCounted
## In a session: what one of them does at a station, as the others who are on that map hear and see it (docs/design/gear.md). Whoever does it has his own from
## his panel, his bag and Feel, and nothing of this. The host tells it the way it tells a skill's burst (Arena.BurstKind.WORKED, which has the fields already):
## it stands where the station does, `aim` is which sound is its own (HEARD) and `radius` what was done (Did). Nothing of it is kept, and alone there is none.

enum Did { NONE, MADE, STRUCK, FIRST }
## What each station sounds like: of Sfx.CRAFT_EVENTS, and a meal cooked at the workbench (Sfx.bag_event). By place on the wire: at the end only.
const HEARD: Array[StringName] = [&"craft_alchemy", &"craft_wood", &"craft_anvil", &"craft_relic", &"craft_hand", &"craft_food"]
const ANVIL: StringName = &"craft_anvil"
## PROVISIONAL (nobody has listened): so much quieter than his own work, in dB.
const QUIETER: float = -4.0
## PROVISIONAL: what is made at one station is told once in so many ticks, whoever makes it: a heap of planks is not a saw for each.
const GAP_TICKS: int = 60


## Player `p` did `did` at the station with footprint `rect` (none: by hand) by recipe `r`. A blow in time and the first silver are told always.
static func tell(a: Arena, p: Player, r: Crafting.Recipe, rect: Rect2i, did: Did) -> void:
	if a == null or r == null or r.is_upgrade() or not r.call.is_empty():
		return  # the altar and a boss called back have their own moment, for all
	var sound: int = HEARD.find(&"craft_food" if r.station == Crafting.WORKBENCH and Potions.is_food(r.output) else Sfx.CRAFT_EVENTS.get(r.station, &""))
	var foot: Vector2 = Vector2(rect.position * Config.TILE) + Vector2(rect.size * Config.TILE) * Vector2(0.5, 1.0) if rect.has_area() else p.sim_position
	var at: int = place(p, rect)
	if sound < 0 or did == Did.MADE and a.now - a.worked.get(at, a.now - GAP_TICKS) < GAP_TICKS:
		return
	a.worked[at] = a.now
	a.add_burst(Arena.BurstKind.WORKED, foot, float(did), 0, p.get_instance_id()).aim = sound


## What GAP_TICKS goes by: the station, or by hand the man himself, wherever he walks.
static func place(p: Player, rect: Rect2i) -> int:
	return rect.position.y * 65536 + rect.position.x if rect.has_area() else -p.get_instance_id()


## Whether `b` is another's work, and not the local player's own.
static func others(b: Arena.Burst) -> bool:
	var me: Player = Feel.local_player()
	return b.kind == Arena.BurstKind.WORKED and (me == null or b.owner_id != me.get_instance_id())


## What `b` sounds like, there (SfxEars).
static func hear(b: Arena.Burst) -> void:
	if not others(b):
		return
	if roundi(b.radius) != Did.STRUCK and b.aim < HEARD.size():
		Sfx.play(HEARD[b.aim], b.pos, 0.0, QUIETER)
	if roundi(b.radius) >= Did.STRUCK:
		Sfx.play(&"hammer_hit", b.pos, 0.0, QUIETER)


## The embers off the anvil it was done at (HereticKindsView). `host`: of that map.
static func show(host: CanvasItem, b: Arena.Burst) -> void:
	if not others(b) or b.aim >= HEARD.size() or HEARD[b.aim] != ANVIL:
		return
	var top: Vector2i = FixtureView.anvil_top()
	Feel.forged(host, b.pos - Vector2(0, top.x), top.y, roundi(b.radius))
