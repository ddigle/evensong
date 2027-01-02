class_name BenchWork
extends RefCounted
## In a session: what one of them does at a station, as the others who are on that map hear and see it (docs/design/gear.md). Whoever does it has his own from
## his panel, his bag and Feel, and nothing of this. The host tells it the way it tells a skill's burst (Arena.BurstKind.WORKED, which has the fields already):
## it stands where the station does, `aim` is which sound is its own (HEARD) and `radius` what was done (Did). Nothing of it is kept, and alone there is none.

## BROKE is done at no station: a piece of gear he uses or wears gave out, where he stands (broke). From LIT on it is what was made at the circle (light_of): gold, or the
## colour of the element that was put on. From STIRRED on a pot at the alchemy table (Brew), by its potion's effect. From HEATED on it was made as MADE is and is
## hot now (hot_of): the metal on the anvil (Hammer), or the pot, by its potion's effect. By number on the wire: at the end only.
enum Did { NONE, MADE, STRUCK, FIRST, BROKE, LIT, FIRE, ICE, EARTH, STIRRED, STIRRED_BUFF, STIRRED_POISON, HEATED, SIMMERS, SIMMERS_BUFF, SIMMERS_POISON }
## What each station sounds like: of Sfx.CRAFT_EVENTS, and a meal cooked at the workbench (Sfx.bag_event). &"": nothing, it is seen alone (tell). By place on
## the wire: at the end only.
const HEARD: Array[StringName] = [&"craft_alchemy", &"craft_wood", &"craft_anvil", &"craft_relic", &"craft_hand", &"craft_food", &"gear_break", &"stir", &""]
const ANVIL: StringName = &"craft_anvil"
const BREAK: StringName = &"gear_break"
## PROVISIONAL (nobody has listened): so much quieter than his own work, in dB.
const QUIETER: float = -4.0
## PROVISIONAL: what is made at one station is told once in so many ticks, whoever makes it: a heap of planks is not a saw for each.
const GAP_TICKS: int = 60


## Player `p` did `did` at the station with footprint `rect` (none: by hand) by recipe `r`. A blow in time and the first silver are told always, and
## what is hot now too, within GAP_TICKS for its light alone: a pot that was just stirred is not heard again, and glows.
static func tell(a: Arena, p: Player, r: Crafting.Recipe, rect: Rect2i, did: Did) -> void:
	if a == null or r == null or r.is_upgrade() or not r.call.is_empty():
		return  # the altar and a boss called back have their own moment, for all
	var stirred: bool = did >= Did.STIRRED and did <= Did.STIRRED_POISON
	var sound: int = HEARD.find(&"stir" if stirred else &"craft_food" if r.station == Crafting.WORKBENCH and Potions.is_food(r.output) else Sfx.CRAFT_EVENTS.get(r.station, &""))
	var foot: Vector2 = Vector2(rect.position * Config.TILE) + Vector2(rect.size * Config.TILE) * Vector2(0.5, 1.0) if rect.has_area() else p.sim_position
	var at: int = place(p, rect)
	if sound < 0:
		return
	if did == Did.MADE:
		did = hot_of(r)
		if a.now - a.worked.get(at, a.now - GAP_TICKS) < GAP_TICKS:
			if did == Did.MADE:
				return
			sound = HEARD.find(&"")
	if not HEARD[sound].is_empty():
		a.worked[at] = a.now
	a.add_burst(Arena.BurstKind.WORKED, foot, float(light_of(r.output) if did == Did.MADE and r.station == Crafting.CIRCLE else did), 0, p.get_instance_id()).aim = sound


## Whether a piece of player `p`'s gear broke since the last look (Inventory.broke), and the others told: several at once (a death) are one.
static func broke(a: Arena, p: Player) -> bool:
	if p.inventory.broke == 0:
		return false
	p.inventory.broke = 0
	if a != null:
		a.add_burst(Arena.BurstKind.WORKED, p.sim_position, float(Did.BROKE), 0, p.get_instance_id()).aim = HEARD.find(BREAK)
	return true


## What is made by `r` once it is made: hot, as in its maker's own window (Main.craft_row), or MADE.
static func hot_of(r: Crafting.Recipe) -> Did:
	if Hammer.heats(r):
		return Did.HEATED
	return (Did.SIMMERS + maxi(Potions.effect_of(r.output), 0)) as Did if Brew.simmers(r) else Did.MADE


## What flies up at the circle for `made`, as on the row of who made it (MadeView.answer).
static func light_of(made: StringName) -> Did:
	return (Did.LIT + 1 + Element.ALL.find(MadeView.element_of(made))) as Did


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
	var did: int = roundi(b.radius)
	if did != Did.STRUCK and b.aim < HEARD.size() and not HEARD[b.aim].is_empty():
		Sfx.play(HEARD[b.aim], b.pos, 0.0, QUIETER)
	if did == Did.STRUCK or did == Did.FIRST:
		Sfx.play(&"hammer_hit", b.pos, 0.0, QUIETER)


## What it looks like there (HereticKindsView): embers off the anvil and the light of what is hot on it or in the pot, light over the circle, bits off him whose
## gear broke. `host`: of that map.
static func show(host: CanvasItem, b: Arena.Burst) -> void:
	if not others(b) or b.aim >= HEARD.size():
		return
	var did: int = roundi(b.radius)
	if did == Did.HEATED or did == Did.FIRST:
		Glints3D.heated(host, b.pos, -1)
	elif did >= Did.SIMMERS and did <= Did.SIMMERS_POISON:
		Glints3D.heated(host, b.pos, did - Did.SIMMERS)
	elif did == Did.STRUCK or did >= Did.STIRRED and did <= Did.STIRRED_POISON:
		Glints3D.cooled(host, b.pos)
	if did == Did.BROKE:
		Feel.other_broke(host, b.pos)
	elif did >= Did.LIT and did <= Did.EARTH:
		Feel.enchanted(host, b.pos - Vector2(0, FixtureView.CIRCLE_TOP.x), FixtureView.CIRCLE_TOP.y, MadeView.GOLD if did == Did.LIT else Feel.SPARK_ELEMENT[did - Did.FIRE])
	elif did >= Did.STIRRED and did <= Did.STIRRED_POISON:
		Feel.enchanted(host, b.pos - Vector2(0, FixtureView.ALCHEMY_TOP.x), FixtureView.ALCHEMY_TOP.y, Glints3D.SPLASHES[did - Did.STIRRED], Feel.STIR_MOST)
	elif HEARD[b.aim] == ANVIL:
		var top: Vector2i = FixtureView.anvil_top()
		Feel.forged(host, b.pos - Vector2(0, top.x), top.y, Did.MADE if did == Did.HEATED else did)
