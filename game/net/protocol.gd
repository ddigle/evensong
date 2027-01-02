class_name NetProtocol
extends RefCounted
## Wire format of the session. Every RPC carries one PackedByteArray built here (little endian).
## Decoders check sizes and ranges first and return ok = false instead of reading past the end,
## so a malformed packet is counted and dropped without engine errors.
##
## Channels (one ordered stream each, so the streams do not hold each other up):
##   CH_CONTROL 0 reliable            hello, world chunks, welcome, refused, joined, left, edits,
##                                    keyframe, inventory, map entry, go, done, finish (one ordered
##                                    stream: a joiner gets its world chunks, then the welcome, then
##                                    the rest; M3b: a player entering a map gets that map's chunks,
##                                    then the map entry, then that map's edits)
##   CH_INPUT   1 unreliable ordered  client -> host input frames (and the requests riding on them)
##   CH_STATE   2 unreliable ordered  host -> clients player-state batches
##   CH_ENEMY   3 unreliable ordered  host -> the clients on one map: that map's enemy batches (M4b)
##   CH_CREATURE 4 unreliable ordered host -> one client on the surface: the creatures in its view (M11c)
##
## Input packet  u32 first_seq, u8 count, count x u8 frame code (frames first_seq, first_seq+1, ...),
##               then, only when some of those frames carry a request (M2b): u8 op count, and per op
##               u8 frame index (ascending, one op per frame), u8 op, the op's fields:
##                 USE     u8 map, u8 hotbar slot, s16 x, s16 y (target tile), u8 aim (M4b: Combat.aim_code
##                         toward the mouse; a weapon's attack goes that way)   start that tool's action
##                 PICKUP  u8 map, s16 x, s16 y (target tile)                  F: pick up what lies there
##                 SELECT  u8 hotbar slot                                      Q / E
##                 DROP    u8 map, u8 slot, u8 count (0 = all), s16 x, s16 y   debug: drop onto the tile
##                 GIVE    u8 item index (255 = debug kit), u8 count, u8 grade debug, test builds only
##                 TRAVEL  u8 map, s16 x, s16 y (the entrance / stairs tile)   M3b: F on a way to another map
##                 THROW   u8 map, u8 hotbar slot, s16 x, s16 y (target tile: the facing), u8 aim, s16 x,
##                         s16 y (M6b: the point the bottle is thrown at, world px; the host clamps it to
##                         Config.THROW_RANGE_PX from where it has the thrower)   the skill key 1
##                 CRAFT   u8 map, u16 recipe (index in Crafting.recipes())    M6b: the crafting panel (v29: a u16, it was one byte; its
##                         bit 15, CRAFT_BLOW: not the recipe again but the one more blow on that repair, Hammer)
##                 CHANNEL u8 map                                              M5c: F with nothing to pick up next to
##                         corruption (the paladin's purification channel; the host checks it, PlayerSim runs it)
##                 ALTAR_LIFT  u8 map, s16 x, s16 y (an altar tile)            M5c: F held Config.ALTAR_PICKUP_HOLD_TICKS
##                         (the host counts the F-held frames itself)
##                 ALTAR_PLACE u8 map, s16 x, s16 y (the target tile)          M5c: the carrier's click
##                 DEMOLISH u8 map, s16 x, s16 y (the target tile)             M7c: right-click (take a built piece down)
##                         M7-rf (v9): + u8 the piece the sender saw on top there (Building.PIECE_CODES, 0 = none); the
##                         host takes it down only while it is still the top piece (else `the top piece changed`)
##                 DOOR    u8 map, s16 x, s16 y (a door or its face tile)      M7c: F on a door (open / close it)
##                 ARMOR   u8 hotbar slot (put on the armour there) or 255 (ARMOR_OFF: take it off)   M7c: the armour click
##                         v29: u8 what, u8 value: what 0..23 a slot of the bag, the hotbar's or not (put on what is there; value 0),
##                         255 take off (value: the part, 0..5 in Gear.PARTS' order), 254 the hat (ARMOR_HAT; value 0 show it, 1 hide it)
##                 SWAP    u8 bag slot past the hotbar, u8 the hotbar slot in hand: they change places   v29: the click on the open bag
##                 CHEST   u8 map, s16 x, s16 y (a tile of the chest), u8 move (0 = store, 1 = take), u8 slot (store:
##                         the inventory slot, take: the chest slot)                M7c: a click in the open chest panel
##                 STOW    u8 map, s16 x, s16 y (a tile of the chest), u16 slots (bit i: the bag's slot i past the hotbar; not 0)
##                         v29: the key that puts the bag's materials beside their like (Storage.stow_at). What is to stay in the bag is
##                         the sender's own: its slots are not named, and the host is told of nothing else
##                 SUIT    u8 map, s16 x, s16 y (a tile of the chest), u8 places (bit 0 the weapon, bit i + 1 the part i of Gear.PARTS; not 0),
##                         u32 slots (4 bits for each place from the lowest: the chest slot it changes with; 0 for one not asked),
##                         u8 bare (a bit for each place, as in places: that slot is empty as the sender sees it, and what is worn there goes in)
##                         v29: the key that changes the gear he has on for the set he last put in that chest (Suit.change_at)
##                 FILL    u8 map, s16 x, s16 y (a tile of the chest), u8 the hotbar slot it had (255 none), u8 item index, u16 how many of it (1..999)
##                         the sender is to have on him when it is done: a thing he takes along into a dungeon (Loadout.fill_at). One request for each
##                         v29: the same key with nothing to put away. What lies there and what fits is the host's to count
##                 AIM     u8 aim (Combat.aim_code): where the arrow on the sender's string goes from this frame on   v29: while the bow is drawn
##                         (DrawAim). With none there, or in its last ticks, the host lets it be
##                 BUY     u8 map, s16 x, s16 y (the merchant's tile as the sender has it), u8 offer (its index in
##                         Shop.offers(): one of it)                                M8b: a click on an entry of the open shop panel
##                 SELL    u8 map, s16 x, s16 y (the merchant's tile), u8 inventory slot, u8 whole (0 = one, 1 = the whole
##                         stack as far as the money fits), u8 item index (255 = nothing), u8 grade (M8 review: what the
##                         sender shows in that slot; the host sells only that, else `the slot changed`)
##                                                                                  M8b: a click on an inventory slot (shift: whole)
##                 SKILL   u8 map, u8 skill slot (Skills.Slot: 0 identity, 1 weapon, 2 choice, 3 signature), u8 hotbar slot
##                         (the one selected on the sender's machine: key 2's class weapon, M9 review), s16 x, s16 y (target
##                         tile: the facing, like a USE's), u8 aim (Combat.aim_code toward the mouse), s16 x, s16 y (the
##                         cursor, world px: the one thing the host cannot know; it picks the ally near it for a heal, the point
##                         a point skill lands on, M9c), u8 picked ally (the slot of the ally the sender's machine picked for a
##                         heal, NO_SLOT = none; M9 review: the host takes it within its lag allowance, Skills.pick_with_hint)
##                                                                                  M9c: the skill keys 1 2 3 R (the herbalist's
##                         key 1 stays THROW, below)
##                 PRAY    u8 map                                              M10b: an F tap at the altar (start, join, leave,
##                         meditate: the host runs the offline tap rule on its own state, Prayer.tap)
##                 ANSWER  u8 map, u8 prayer (its number's low byte), u8 turn (0..8), u8 answer (Prayer.Dir 0..3, 4 = two keys at
##                         once)                                                    M10b: a participant's W A S D on its turn
##                 CAPTURE u8 map, u8 hotbar slot, s16 x, s16 y (target tile: the facing, like a USE's), u8 aim, u16 creature id
##                                                                                  M11c: a click with the snare at a creature
##                 CHOOSE  u8 map, u8 choice (0 none, 1..3: the number of one of the sender's class's choice skills)
##                                                                                  v29: the skill of key 3 (refused by this build's host)
##                 HAND    u8 map, u8 villager (its place in VillagerTalk.IDS), u8 the day's low byte (the day the sender asked on: a
##                         request that crossed a dawn is the host's to refuse)     v29: a villager's request handed over (SessionHost._hand).
##                         The villager byte's bit 7, HAND_THING: not a request but his new thing used (VillageTales: the smith's grindstone).
##                         His place + the table's size: his share of the bell tower (Belfry; hand_slot)
##               M9c (v11): THROW's s16 x, s16 y is the cursor too (v6-v10: the point the bottle lands on). The host works the
##               landing point out from where it has the thrower (poison: toward the cursor, Potions.throw_target) or, for a
##               healing or buff potion, throws at the ally nearest the cursor (● gameplay-design §2.1 R42, Skills.pick_ally).
##               M9 review (v11, unreleased): + u8 picked ally after the cursor (as SKILL's).
##               M3b: a request aimed at a tile names the map it was aimed on (the map the sender
##               was on when it made the frame); the host refuses it on any other map ("wrong map").
##               M6b: a USE of a potion is a drink (the host resolves it from the slot, like a tool).
##               frame code = (dx + 1) + 3 * (dy + 1) + 9 * (look + 1) + 45 * dash + 90 * F held, 0..179:
##               8 ways + none, the look = the facing toward the mouse while aiming (0..3) or -1 (the
##               facing follows the movement; the host derives it with the client's rule,
##               Movement.facing_for), M4b: Space pressed this frame (a dash) and F held (a revive of
##               someone next to you, giving up while down). Codes 0..8 are M1's frames, 0..44 M2b's.
##               Requests repeat with their frame until the host acknowledges it, and the host handles
##               them when it handles that frame, at that position.
## State batch   u32 host_tick, u8 count, count x state (17 B):
##               u8 slot, f32 x, f32 y, u8 flags (bits 0-1 facing, bit 2 walking, bits 3-6 body
##               action: 0 = none, else the RigData action anim; v29: 14 = he drinks or eats, DRINK_ACTION), u32 ack, u8 action frames so far (bits 0-5; bits 6-7 the way of the
##               blow of eight, from the facing: 0 the same, 1 the way after it, 2 the one before, 3 refused; view only; v29: with no action
##               1 = he walks and does not run, STATE_STROLLS, only with flags bit 2; else 0),
##               u8 held item (0 = empty hand, else item index + 1), u8 map (M3b: the map the player
##               is on; a client draws only the players on its own map)
##               M4b: flags bit 7 = a vitals block follows (16 B, VITALS_SIZE): u8 hp, u8 stamina, u8
##               life, u8 stamina wait, u8 regen tick, u8 dash ticks, u8 dash direction (0..8 like a frame
##               code, + 9 for each time it has turned), u8 dash cooldown, u8 hurt ticks, u8 invulnerable ticks, u8 hit flash, u8 give-up
##               hold, u16 life ticks, u16 revive ticks. Without it the player is at rest (full HP and
##               stamina, no timer running, up: Vitals.at_rest), so a session without a fight sends M3b's
##               17 B states. A state is 17 or 33 B.
##               M6b: the life byte's bit 7 = an effects block follows the vitals block (7 B, EFFECTS_SIZE):
##               u8 buff percent, u16 buff ticks, u8 poison damage, u16 poison ticks, u8 poison timer. Only
##               while a buff or a poison runs (a player with one is never at rest), so a state is 17, 33 or
##               40 B.
##               Positions are the host's float32 simulation values, sent exactly, so a client that
##               replays its unacknowledged frames from them lands where the host will (M4b: the vitals
##               too: they are part of what the replay starts from).
##               M5c: the action bits = 15 (CHANNEL_ACTION) while the paladin's purification channel runs (it never runs
##               with a body action); the action-frames byte then holds the channel's ticks (1..PURIFY_CHANNEL_TICKS - 1)
##               and the tile it purifies around is the feet tile (a channel never moves). The held-item byte's bit 7
##               (CARRYING_FLAG) = this player carries the altar. Still 17, 33 or 40 B.
##               v29: the held-item byte is the item's index + 1 in the whole byte (0 = empty hand, 1..ITEMS_MAX; HELD_NEVER 255 is
##               refused) and the carrier's flag is bit 7 of the map byte: bits 0-3 the map (STATE_MAP_MASK), bits 4-6 zero or the
##               state is refused (STATE_MAP_SPARE: bits 4-5 are kept for the held item's first element), bit 7 CARRYING_FLAG.
## Player info   u8 class index, u8 look (v18: bits 0-3 the hair, bits 4-7 the outfit: BodyColors presets), v29: u16 the worn look (what
##               the others see of what it wears, Gear.look_of: any value) + state (21, 37 or 44 B), in welcome and joined
## Worn          host -> clients (v29, reliable, new RPC `_rpc_worn`): u8 slot, u16 that player's worn look, to everyone when it changes
##               (WORN_SIZE 3 B). The bits' meaning is gear's to give: any value is taken, and nothing changes it yet
## Your elite    host -> one client (v29, reliable, new RPC `_rpc_your_elite`): u8 kind (Talents.KINDS), an elite of it fell that this player fought: his own
##               character counts it (Talents.count)
## Hello         u16 version, u8 class index (M13b: still 3 B, so an older or newer host still reads the version and refuses it)
## Sheet         client -> host (M13b, v15, reliable, sent just before its hello, only by a client that brings a saved character): its
##               character as its file has it: u16 version, u8 class index, u8 selected hotbar slot, u8 slot count (Config.INVENTORY_SLOTS),
##               per slot the inventory message's slot form (below), the armour slot in that form (v29: the six worn slots and the flags,
##               as the inventory message has them), a u8 for each of Talents.KINDS: how many elites of it he has felled (at most 255 told), u8 seen
##               bytes (seen_bytes()) + the seen
##               bits (bit i of byte i / 8 = ItemDB index i: Inventory.seen), u8 name length (0..Config.SAVE_NAME_MAX) + the name (a-z
##               0-9 _ -, the file's; the host's log only). At most Config.NET_SHEET_MAX_BYTES. The host reads it at the hello, after the
##               version (decode_sheet: every value in range, the item ids and counts the file reader allows, the class the hello's), and
##               refuses the join as "character" with the reason when it does not read; no sheet = a new character (the start kit)
## Style         client -> host (2-4a, v18, reliable, sent just before its hello by every client, a new character's too): u8 look (the player
##               info's). The host keeps it for the hello; missing, malformed or out of range = 0 (the drawn colours), never a refusal. A
##               look does not change during a session
## Sign          client -> host (v21, reliable, sent just before its hello by every client, with its style): u8 length (0..Config.SAVE_NAME_MAX)
##               + the character's name (SaveStore's rule: a-z 0-9 _ -; 0 = none, a game without --character). The host keeps it for the hello;
##               one that does not read is no name, never a refusal. A name does not change during a session. Then u8 the name of deeds it
##               goes by (Vow.shown; DEEDS), bit 7 (DEED_NEW) just gained. Sent again as that one changes: then the host reads this byte alone
## Roster        host -> clients (v21, reliable): u8 count + per player u8 slot, then its name and its name of deeds in the sign's form. Everyone's each time: to
##               a joiner just after its welcome, to the others just before its joined (the name is there when the joined comes), neither with a DEED_NEW;
##               and to all a little after somebody's name of deeds changed, with one for each who just gained his (SessionHost._step_deeds)
## Stash         host -> one client (v21, reliable, as it dies): where its death bag fell: u8 map (255 = no bag fell: then 0, 0), u16 x, u16 y
##               its tile (inside that map). STASH_SIZE 5 B
## World chunk   u32 index + at most NET_SNAPSHOT_CHUNK_BYTES of the packed world (net/world_snapshot.gd),
##               reliable, before the welcome
## Welcome       u16 version, u8 your slot, u8 max players, u32 host tick, u8 bots started,
##               u32 edit position (edits already in the world snapshot; later ones follow as edits),
##               snapshot: u32 raw size, u32 packed size, u32 chunk count, 16 B packed md5,
##               16 B world md5, diagnostic: 16 B generator md5 (the host's generator's world for
##               the seed in the snapshot header, before any edit), format-29: u8 the dungeons' generator
##               (the world file's DGEN, WorldSave.DUNGEON_GEN: one this build has not refuses the
##               welcome), u8 flags (WELCOME_FLAG_*), u8 player count + player infos. WELCOME_FIXED 75 B before the count
## Refused       u8 reason (Refusal). M13b (v15): CLASS_TAKEN + u16 the classes connected players hold now (bit i = Config.CLASSES[i]),
##               CHARACTER + u8 length + the reason (ASCII, at most Config.NET_REFUSAL_WHY_MAX); every other reason stays 1 B (a VERSION
##               refusal is what an older or newer build must still read)
## Inventory     host -> its owner only (M2b): u32 ack (the owner's last frame the host handled when it
##               sent this), u8 selected hotbar slot, u8 slot count, per slot u8 item (0 = empty, else
##               index + 1), u8 count, u8 grade
##               M7c: an item with durability (ItemDB.ItemDef.durability > 0: the tier-1 gear) adds u16 durability left
##               after its grade (v29: then u8 inscription, u8 tempered uses); after the slots the armour slot in the same form (u8 item 0 =
##               none worn; armour only)
##               v29: six worn slots where the one was, in Gear.PARTS' order (the top, which is that armour slot, then hat, gloves, bottom,
##               shoes, cloak: each a piece of its part or none), then u8 flags (bit 0 the hat is not shown; bits 1-7 zero)
##               M13b (v15): after the armour slot u8 seen bytes + the seen bits (the sheet's form): what the player has ever held as the
##               host has it, so the character a client writes is the host's (Inventory.seen unlocks recipes)
## Map entry     host -> the player who went to another map (M3b), after that map's world chunks:
##               u8 map, u32 edit position (that map's edits already in the snapshot), u32 raw size,
##               u32 packed size, u32 chunk count, 16 B packed md5, 16 B world md5, then the
##               player's own state (17 or 33 B, ack = its last frame the host handled) on the new map
## Enemy batch   host -> the clients on one map (M4b), unreliable on CH_ENEMY while anything changes, then
##               once reliable (keyframe), and reliable right after a welcome / map entry: u32 host tick,
##               u8 map, u16 shrine HP (0 = none standing), u8 count, count x enemy (17 B): u32 id, f32 x,
##               f32 y, u8 flags (bits 0-1 facing, bit 2 walking, bits 3-5 HereticSim.State), u16 state
##               start (host tick - state ticks, low 16 bits; 0 for the untimed states idle / chase /
##               return), u8 hp, u8 hit flash ticks left. An enemy missing from a batch is gone.
##               M6b: flags bit 6 = poisoned (the mark over its head; the HP is the host's).
## Shot events   host -> the clients on one map (M4b), reliable: u8 map, u8 count, then per event
##               u8 kind: 0 = let go (u32 id, u8 weapon item index, u8 shooter slot (255 = none), u32 host
##               tick, f32 x, f32 y (the body point it starts from), u8 aim code: 20 B), 1 = stopped
##               (u32 id, u32 host tick, f32 x, f32 y, u8 why (SHOT_STOPS): 18 B). The client flies the
##               shot itself between the two (Combat's speed for the weapon, the same aim vector).
##               M6b, a thrown potion: 2 = thrown (u32 id, u8 potion item index, u8 thrower slot, u32 host
##               tick, f32 x, f32 y (where it left the hand), f32 x, f32 y (where it lands at most): 27 B),
##               3 = broke (u32 id, u8 potion item index, u32 host tick, f32 x, f32 y (the splash), u8 why
##               (FLASK_STOPS): 19 B). The client flies the bottle itself (Arena.flask_points, the host's
##               own steps) and shows the splash from the tick it broke.
##               M9c, the skills (what a client draws; the effects themselves are the host's, its batches carry the HP):
##               4 = a skill's shot let go (SPAWN's 20 B with the skill's index in Skills.ALL for the weapon: the archer's
##               piercing arrow and fan shot; the client flies it at the skill's speed and reach), 5 = a burst (u32 id, u8
##               Arena.BurstKind, u8 owner slot, u8 follow slot (255 = none: it stays), u32 host tick it showed age 0, f32 x,
##               f32 y, u8 radius px, u8 aim code (an arc's middle), u8 half its arc in degrees (180 = a whole ring): 23 B),
##               6 = a strike on its way (u32 id, u8 Arena.StrikeKind, u8 owner slot, u32 tick of age 0, f32 x, f32 y, u8
##               radius px, u8 delay ticks: 21 B; it lands at tick + delay, the hits come with the batches), 7 = a healing
##               zone (u32 id, u8 Arena.ZoneKind, u8 owner slot, u8 follow slot, u32 tick of age 0, f32 x, f32 y, u8 radius
##               px, u16 duration ticks: 23 B), 8 = a zone ended early (u32 id, u32 tick: 9 B; the blessing whose cleric went
##               down, died or left), 9 = a ward (u16 the players' slots as bits, u32 tick, u16 ticks, u8 percent: 10 B).
## Enemy batch, M9c (v11): an 18th byte per heretic, its skill marks: bit 0 stunned, bit 1 slowed, bit 2 taunted (drawn over its
##               head; a stunned one holds its hurt pose). The stun, slow and taunt times are the host's.
## Skills        host -> its owner only (M9c, reliable): u32 host tick, u8 the class meter (the herbalist's herbs come with the
##               inventory, 0 here), u16 cooldown ticks left at that tick for each of the four slots (v29: the choice slot 2
##               too, 0 while no session plays one), u16 the paladin's ticks since he was hurt, u8 his fade rhythm, u8 the archer's
##               focus rhythm, u8 flags (bit 0 the archer moved on his last tick, bit 1 the player moves now, bit 2 it is up): 18 B.
##               The client runs its copy on SkillState's own rule from there (SkillState.tick with "moves now" and "up"
##               held), so the cooldowns count down and an archer standing still gains focus with no message; the host runs
##               the same copy and sends again only when the real state left it (a cooldown started, a hit, a heal, a mined
##               block, a signature spent, the player started or stopped moving, went down, died), at most once a state
##               batch tick (SessionHost._send_skills).
## Prayer        host -> clients (M10b, reliable): u8 count, then per event u8 kind, u32 tick (the host's prayer clock it happened
##               at: a tap's the tick before its step, a step's that tick), then by kind (PRAYER_EVENT_SIZES, with the kind and
##               the tick): 0 START (u8 prayer number low byte, u8 cleric slot, u8 its facing: 8 B), 1 JOIN (u8 slot, u8 facing:
##               7 B), 2 LEAVE (u8 slot, u8 why: Prayer.LEAVE_WHYS: 7 B), 3 STOP (u8 why: Prayer.STOP_WHYS: 6 B), 4 TURN (u8 turn,
##               u8 owner slot, u8 direction: 8 B), 5 RESULT (u8 turn, u8 how: Prayer.ANSWER_WHYS, ok = lit: 7 B), 6 END (u8 lamps
##               lit, u8 participants, u8 zeal %, u8 faith spent; 0 % and 0 faith = it gave nothing: 9 B), 7 MEDITATE (u8 slot, u8
##               facing: 7 B), 8 MEDITATED (u8 slot: 6 B), 9 BROKEN (u8 slot, u8 why: Prayer.LEAVE_WHYS: 7 B), 10 ZEAL (u8 slot, u8
##               zeal %, u16 ticks left at that tick, u8 1 = a prayer's / 0 = only a meditation's (M10-fix: only a prayer's
##               blocks a new prayer); 0 / 0 = it ended early (a death): 10 B), format-29: 11 FOOD (u8 slot, u8 the food, u16 ticks left
##               at that tick; 0 / 0 = its effect ended: 9 B; nothing sends it yet). The prayer's kinds go to the clients
##               on the surface (the altar's map), ZEAL to every client; a welcome and an entry to the surface are followed by the
##               prayer under way (or still shown) as its events since its START with their own ticks, the meditations under way
##               and every player's zeal (SessionHost.send_prayer_snapshot).
## Creature batch host -> one client on the surface (M11c), unreliable on CH_CREATURE on a state batch tick while what it can see
##               changed, then once reliable (keyframe), and reliable right after a welcome / an entry to the surface: u32 host tick,
##               u8 count, count x creature (10 B, CREATURE_SIZE): u16 id, u16 x, u16 y (feet, quarter px: the host's numbers are
##               the host's, a client only draws these), u8 flags (bits 0-1 facing, bit 2 walking, bits 3-5 CreatureSim.State), u8 bits
##               0-2 kind (its index in Config.CREATURES) + marks (bit 3 poisoned, 4 stunned, 5 slowed, 7 refused), u8 hp, u8 hit flash
##               ticks left (bits 0-3) + who holds it with a snare (bits 4-7: slot + 1, 0 = nobody). Only the creatures within
##               Config.NET_CREATURE_VIEW_PX of that client's player; one missing from a batch is gone (or out of its view).
## Collection    host -> every client (M11c, reliable): u16 the entries registered (bit i = Config.COLLECTION_ENTRIES row i), u32 kills
##               (6 B), absolute, on every change and right after a welcome or a map entry.
##               M12c (v14): the world message: the collection's 6 B + u8 the altar's tier (0..Config.ALTAR_TIER_MAX) + u8 the boss
##               defeated (0 / 1): WORLD_SIZE 8 B, absolute, sent when either changed (the same RPC, `_rpc_tally`).
##               format-29 (v29): the collection has a message of its own again (`_rpc_world_rows`, encode_rows) and the world message is
##               without it, with three bosses' cells before its clock and the day's cells after it (WORLD_SIZE_MIN 34 B and what its
##               two lists hold): the history list below, "29".
## Enemy batch, M12c (v14): on the map with the boss's room (Config.MAP_DUNGEON) while the boss is not at rest (awake, or its death frames
##               playing) a boss block follows the heretics (BOSS_SIZE 17 B; its size tells; a batch without one says it rests: asleep at
##               home, or lying dead, as the last block or the snapshot's progress said, so a heretic fight beside a resting boss sends v13's
##               bytes): u8 flags (bits 0-1 facing, bit 2 walking, bits 3-5 BossSim.State, bit 6 phase 2),
##               u8 bits 0-1 the attack under way (BossSim.Attack) + marks (bit 2 stunned, 3 slowed, 4 taunted, 5 poisoned, 6 exposed), f32 x,
##               f32 y, u16 state start (host tick - state ticks, low 16 bits: ATTACK, and DEAD while its death frames play; 0 otherwise),
##               u16 hp, u16 max hp, u8 hit flash ticks left. The boss changes the batch like a heretic does (sent while it changes, a
##               keyframe after, at once when it starts an attack: Config.NET_ENEMY_SEND_ON_ATTACK); a sleeping or dead boss changes nothing.
## Shot events, M12c (v14), the boss fight's events (the dungeon's clients; the host's BossFight writes them on its arena's events):
##               10 = an attack starts (u32 tick it started, u8 bits 0-1 BossSim.Attack (1..3), bits 2-3 its facing, bits 4-7 a volley's
##               bolts, f32 x, f32 y (where it stands), u16 its direction's angle, u16 a volley's middle angle (angles in 1/65536 of a turn):
##               18 B; its telegraph and blow follow from Config.BOSS_ATTACKS), 11 = stopped early (u32 tick, u8 bit 0 the attack under way, bit
##               1 the fire (every bolt and circle): 6 B: a stun before the blow, its return home, a reset, its death, the map emptied),
##               12 = a fire bolt let go (u32 id, u32 tick, f32 x, f32 y (its ground point), u16 angle: 19 B; it flies Config volley speed
##               up to its range), 13 = a bolt stopped (u32 id, u32 tick, f32 x, f32 y, u8 why (BOLT_STOPS): 18 B), 14 = a burning circle
##               (u32 id, u32 tick of age 0, f32 x, f32 y, u8 radius px, u8 telegraph ticks: 19 B; it erupts at tick + telegraph, burns
##               Config show_ticks), 15 = a pillar's state (u8 pillar index, u32 tick, u8 miner hits, u8 dust ticks left (255 = none: not
##               breaking), u8 flags: bit 0 rubble, what happened at that tick: bit 1 a refused blow (the refused mark), bit 2 a landed blow
##               (the flash), bit 3 its debris landed, bit 4 the debris hit the boss, bits 5-7 the players it hit (at most 7): 9 B).
##               SHOT_STOPS gains "pillar" and "boss" (a shot stopped by a pillar or the boss, M12a: sent as "spent" in v13).
## Enemy batch, 2-4a (v18): a heretic's kind and what it is aiming at. The marks byte is full: bits 0-2 as in v11, bits 3-5 the kind (its index
##               in HereticSim.KINDS; v29: zero, the kind is the byte after the marks and the record 19 B), bit 6 elite, bit 7 a priest's
##               shield. Flags bit 7: alive = a priest's heal shows on it, dead = its body
##               is swelling and will burst (the bloated one's only). Its HP goes up to its own kind's (HereticSim.max_hp_of). While it attacks
##               a tail follows its 18 B (v29: 19; enemy_tail): the crossbow, the flagellant, the hound and the root u16 the angle it aims along (1/65536
##               of a turn), the firebomb u16 x, u16 y the ground spot it throws at (1/16 px). A knife's bytes are v17's
## Shot events, 2-4a (v18), the heretics' things that fly or lie (the host's arena writes them; each once at its start, once at an early end: a
##               client computes the middle and an end by age itself). Their ids count apart from the heretics' and the players' shots':
##               16 = a crossbow's bolt or a root's spit let go (u32 id, u32 tick, f32 x, f32 y, u16 angle, u8 FoeShot: 20 B; again when it begins or ceases to go slowly; it flies its
##               kind's bolt_speed up to bolt_range_px), 17 = it stopped (u32 id, u32 tick, f32 x, f32 y, u8 why: FOE_BOLT_STOPS: 18 B), 18 = a
##               firebomb's bottle thrown (u32 id, u32 tick, f32 x, f32 y, f32 x, f32 y (where it lands at most): 25 B; it flies like a thrown
##               potion, Arena.flask_points), 19 = it broke (u32 id, u32 tick, f32 x, f32 y, u8 why: FOE_BOMB_STOPS: 18 B), 20 = burning
##               ground or a corruption pool (u32 id, u32 tick, f32 x, f32 y, u8 radius px, u16 ticks it lasts, u8 Ground: 21 B), 21 = it is
##               gone early: put out, cleansed, cleared (u32 id, u32 tick: 9 B), 22 = a small heretic shrine of the spread was hit and stands
##               (u32 tick, u16 x, u16 y its tile, u8 HP left: 10 B; the surface's only; its break is a world edit).
##               Tick = the host tick it was made or ended on; what is made on a tick has taken that tick's step (after tick t it has taken
##               t - tick + 1).
## World message, 2-4a (v18): the "boss defeated" byte is a bit set (bit 0 the leader, bit 1 the saint), then u32 host tick, u32 the surface's
##               clock at that tick (DayClock.ticks; bit 31 = it stands still, --time): WORLD_SIZE 16 B. Also sent at each phase change; the client
##               runs the clock on from there with the host's ticks.
## Boss, 2-4c (v20): the boss block and the boss events are read on both dungeons (BossSim.who_on: the leader's map 1, the saint's map 2; all
##               refused on the surface, BOLT and BOLT_END on map 2 too: the saint has no volley). The block's 2-bit attack and BOSS_ATTACK's are the attack's place in its map's boss's list + 1
##               (BossSim.attacks_of: cleave, volley, burn on map 1, scatter, cross, slam on map 2; the leader's bytes are v19's: there the place is
##               the BossSim.Attack value); decoded they are BossSim.Attack values again. The block's info bit 7 (refused before) = the saint's last
##               blow was halved by a pool (BossSim.ward_ticks > 0, alive only; refused on map 1 and on a dead boss). Its max HP's bound is its own
##               boss's (BossSim.hp_cap_of). BOSS_ATTACK's bits 4-7: map 1 a volley's bolts (> 0 for the volley only), map 2 the cross's set
##               (BOSS_CROSS_PLUS 1 = +, BOSS_CROSS_X 2 = x; 0 for the scatter and the slam). CIRCLE carries the scatter's circles too (each leaves a
##               corruption pool on map 2: that follows from the map). 23 = RISE: a root comes out of a pool at the saint's call (u32 tick, f32 x,
##               f32 y: 13 B; map 2 only). The second dungeon's snapshot carries the saint's site (net/world_snapshot.gd, `wire`); a world file never.

## 2: facing left the input frames (the host derives it); late join gets the world as a snapshot.
## 3 (M2b): frames carry the look and requests, states the body action and held item, inventories,
## drop edits, gatherables and drops in the world snapshot.
## 4 (M3b): maps in sessions: states carry the map, tile requests the map they aim on, TRAVEL, edits
## the map they change, the snapshot header its map, the map entry message.
## 5 (M4b): combat in sessions: frame codes carry the dash and F held, a USE its aim, states the vitals
## block, the enemy batches and the shot events per map.
## 6 (M6b): potions and crafting in sessions: THROW and CRAFT requests, the effects block after the vitals,
## the heretic's poison flag, the thrown and broke events of a thrown potion.
## 7 (M5c): farming, purification and moving the altar in sessions: CHANNEL, ALTAR_LIFT and ALTAR_PLACE requests, the
## channel in a state's action bits, the carried altar in its held-item byte (fields, crops, purified ground and the
## altar's place are world edits and snapshot layers as before).
## 8 (M7c): building, doors, trees, stations, gear and the storage chest in sessions: DEMOLISH, DOOR, ARMOR and CHEST
## requests, durability and the armour slot in the inventory message, the chest slot edit (net/edit_log.gd) and the chests'
## contents in the world snapshot (net/world_snapshot.gd). Built walls, doors, floor pieces, lanterns, trees, stumps and
## stations are cell edits and snapshot layers as before.
## 9 (M7-rf): floor pieces are a layer of their own (WorldData.Layer.FLOOR_PIECE, under the wall layer: a wall or a door may
## stand on one): the world snapshot carries seven layers (the header's layer count 7; a joiner refuses a floor piece value
## that is none of WorldData.FLOOR_PIECE_*), a floor piece is a cell edit on layer 6 (net/edit_log.gd). A version 8 peer
## would read a floor piece as the retired wall kind 6 and miss the seventh layer: refused with `version`. M7-rf review: a
## DEMOLISH carries the piece its sender saw on top (one byte more): two clicks on one wall never take the floor piece too.
## 10 (M8b): the merchant and his shop in sessions: BUY and SELL requests, the shop stock edit (net/edit_log.gd, code 0x43) and
## the shop's stock in the world snapshot (net/world_snapshot.gd: one byte more for a world without a shop). The merchant's
## tile is a PLACEABLE cell edit and a snapshot layer as before (value 17, M8a). A version 9 peer would read neither the
## snapshot's last byte nor the new edit code: refused with `version`. M8 review (v10 was not released yet, so the number
## stays): a SELL carries the item and grade its sender showed in the slot (two bytes more).
## 11 (M9c): the class skills in sessions: the SKILL request (11 B; M9 review, still v11: 13 B with the hotbar slot and the picked
## ally, THROW 12 B with the picked ally, the thrown event 28 B with the ally a bottle follows), THROW's point is the cursor (the
## host throws a healing or buff potion at the ally nearest it, ● gameplay-design §2.1 R42), the heretic's skill marks byte in the enemy batch (18 B a
## heretic: stunned, slowed, taunted), the skill events in the shot events message (kinds 4 to 9: a skill's shot, a burst, a
## strike, a zone, a zone ended, a ward) and the owner's skills message (cooldowns and the class meter, a new RPC). A version 10
## peer would read a skill frame as an unknown op and every enemy batch one byte short: refused with `version`.
## 12 (M10b): the group prayer and meditation in sessions: the PRAY (1 B) and ANSWER (4 B) requests and the prayer message (a new
## RPC: the prayer's events to the surface's clients, every player's zeal to every client). A version 11 peer would read both
## requests as unknown ops and never hear of a prayer: refused with `version`. The world, the snapshot and the edits are unchanged.
## 13 (M11c): hunting, capture and the collection in sessions: the CAPTURE request (9 B), the creature batches (new RPCs `_rpc_wild`
## on CH_CREATURE and `_rpc_wild_keyframe`), the collection message (new RPC `_rpc_tally`), the shot stop "creature", the rare zone and
## the collection in the world snapshot (net/world_snapshot.gd) and the surface's content hash. The new RPCs sort after `_rpc_refused`, so
## a version 12 peer on either side still hears `refused: version` (M10-fix, tests/test_net.gd RPC_STABLE).
## 14 (M12c): the boss fight, the cracked pillars, the relic and the altar's tier in sessions: the boss block in the dungeon's enemy batch, the
## boss events in the shot events message (kinds 10 to 15), the shot stops "pillar" and "boss", the world message (the collection message +
## the altar's tier and the boss defeated: 8 B), the progress block in every snapshot and the boss site in the dungeon's
## (net/world_snapshot.gd), the altar's tier in the surface's content hash once above 0. No new RPC and no new request (the altar upgrade is a
## CRAFT): `_rpc_hello` and `_rpc_refused` keep their numbers, so a version 13 peer on either side hears `refused: version`.
## 15 (M13b): saving in sessions: a joiner brings its character (the sheet, a new RPC `_rpc_sheet` client -> host, sent before the hello; the
## hello keeps its 3 B), the refusal "character" and the classes taken in a "class_taken" refusal (● R54 one player per class), the seen bits
## in the inventory message. The new RPC sorts after `_rpc_refused`, so `_rpc_hello` (6) and `_rpc_refused` (13) keep their numbers and a
## version 14 peer on either side hears `refused: version` (tests/test_net.gd RPC_STABLE). The world, the snapshot and the edits are unchanged.
## 16 (2-2c, ● R68): the PLACEABLE layer gains the start village's values 18-20 (WorldData.PLACEABLE_VILLAGE, _FLOOR, _WATER), which a
## version 15 peer would draw and walk wrongly. The messages are unchanged.
## 17 (2-3, ● R79): the altar's tier goes to 2 and the item and recipe tables grew at their ends (the silver gear, its recipes and repairs, the second
## altar upgrade): a version 16 peer would refuse a tier, an item or a CRAFT index it does not know. The messages are unchanged.
## 18 (2-4a): day and night, the heretic kinds, the corruption's spread and the players' colours in sessions: the kind, elite and shield bits and
## the aim tail in the enemy batch, the events 16 to 22 in the shot events message, the clock and the saint's bit in the world message, the look
## byte in the player info and the style message (new RPC `_rpc_style` client -> host; it sorts after `_rpc_refused`, so `_rpc_hello` (6) and
## `_rpc_refused` (13) keep their numbers). All eight kinds are read on every map; the maps stay two until v19, the boss the leader until v20.
## 19 (2-4b): the second dungeon in sessions: map id 2 is valid wherever a map byte stands (Config.MAP_COUNT 3). No message changed.
## 20 (2-4c): the corrupted saint in sessions: the boss block and BOSS_ATTACK on both dungeons with the attack as its place in that map's boss's
## list (BossSim.attacks_of: a v19 peer would read the saint's as the leader's), the block's warded bit, BOSS_ATTACK's cross count, the event RISE
## (23) and the saint's site in the second dungeon's snapshot (the file comment below "Boss, 2-4c"). No new RPC.
## 21 (session notes): the room's names (the sign client -> host, new RPC `_rpc_sign`; the roster host -> clients, `_rpc_roster`) and where a
## client's death bag fell, to it (`_rpc_stash`). The new RPCs sort after `_rpc_refused`, so `_rpc_hello` (6) and `_rpc_refused` (13) keep their
## numbers and a version 20 peer on either side hears `refused: version`. No message changed.
## 22 (R81 decisions): the recipe table grew at its end (the alchemy table at the workbench: a version 21 peer would refuse that CRAFT
## index) and the host's rules changed (a death drops half rounded down, the altar's light heals, old drops are swept). No message changed.
## 23 (R82 decisions): a joiner's sheet ends with its saved HP (one byte, 1..Config.PLAYER_HP_MAX), and the host's rules changed (F takes what lies
## under the feet, a lone downed player's shorter wait, the prayer's longer gather that ends early, a self heal, the start torches).
## 24 (R83 decisions): a CHEST request may move half a stack (two more move codes), a client may drop (the G key, no longer debug only), and
## the host's rules changed (every stone counts, fine herbs make the plain potions, the night's heretics wander and leave by day, the saint's
## numbers and roots, the cleric's start faith).
## 25 (R89, the basic enchant): the item table grew at its end (the crystals, the magic circle, the gear with an element on it: a version 24 peer
## would read none of their indices), so did the recipes, the PLACEABLE layer has the value 24 (the circle), and the host's rules changed (ore,
## rock and elites give crystals, an element's part of a blow and of a hit). No message changed.
## 26 (R89, the element dusts): three more items and recipes at the ends of their tables, and the PLACEABLE values 25 and 26 (frozen water, burnt
## ground), which a version 25 peer would take for walls. No message changed.
## 27 (R93, the oak village's turned houses): walking, lines and shots meet what stands in a half-filled cell, not the whole cell, so a version 26
## peer would walk another way than its host. No message changed.
## 28 (R106, the near village): a new world may hold a third village (Village.Kind.NEAR), whose half-filled cells a version 27 peer knows nothing of.
## No message changed.
## 29 (the wider formats, docs/design/format.md; one number for all of them): room for the tables to come, before they
## grow. An item's number: a state's held-item byte is the item's index + 1 in the whole byte (it shared the byte with the altar carrier's flag,
## which left 127 items; now ITEMS_MAX 254, and 255 is refused), the carrier's flag is bit 7 of the state's map byte (bits 0-3 the map, bits
## 4-6 zero or the state is refused), and a CRAFT's recipe is a u16 (3 B: the recipes will pass 256). A version 28 peer on either
## side hears `refused: version` (the one new RPC, the collection message's below, sorts after every older one).
## The cells of each piece: an item with durability adds, after its durability, u8 inscription (ItemStack.inscription: bits 0-3 a rune, 4-5 a
## second element, 6-7 the rune stone) and u8 tempered uses (0..Config.HAMMER_KEEPS), so its slot in the inventory message and the sheet is 7 B (an item
## without is 3 B as before), a chest slot (the chest edit, the snapshot's chests) 7 B. A set bit 6 or 7, more uses than the most, or either on
## an item that does not wear refuses the slot. The runes are the elites' talents (Talents: cut in alone, carried here); nothing sets a second element yet.
## The collection: its block in the surface's snapshot is COLLECTION_SIZE (292 B) whatever the table holds: 16 B the rows registered (row i in
## byte i / 8 at bit i % 8), 128 x u16 a row's count, u32 kills, 16 x u8 a class's chosen skill (Collection). It left the world message
## (`_rpc_tally`: then 10 B, u8 the altar's tier, u8 the bosses defeated, u32 host tick, u32 the clock; "The day" below) for a message of its own, the
## collection message (new RPC `_rpc_world_rows`, reliable): u32 kills, 16 x u8 a class's chosen skill, u8 k, k x (u8 the row in bits 0-6 with
## bit 7 = registered, u16 its count): ROWS_HEADER_SIZE 21 B + ROWS_ROW_SIZE 3 B a row, the rows ascending. Right after a welcome or a map
## entry it names every row of the table (45 B with today's eight), after that only the rows that changed (a kill alone: none). A row or a
## bit past the table, a count on such a row, a chosen skill the class has not (Collection.choice_known) refuse the message and the
## snapshot. The new RPC sorts after `_rpc_world`, the last name before it, so every older RPC keeps its number (tests/test_net.gd RPC_V28).
## Nothing raises a count yet.
## The choice slot (key 3): the skills message is SKILLS_SIZE 18 B (16 before): the cooldown of every slot, the choice slot's too (a u16
## each: the longest choice skill rests 1800 ticks), and the cells after them two bytes on (SKILLS_*_AT). A new request, CHOOSE (op 23, 2 B:
## u8 map, u8 the choice: 0 none, 1..Collection.CHOICE_MAX the number of one of the sender's class's choice skills). It needs no answer of
## its own: the collection message carries every class's chosen skill. A host refuses a CHOOSE of one the class's page has
## not opened in its world as it refuses key 3 (Skills.WHY_SHUT).
## The day (the villagers, the merchant, the pilgrim road: WorldProgress): the world message goes on after its clock (WORLD_*_AT) with u32
## the day (1 the first), u8 the altar's tier at its start, u16 the villagers served on it (bit i = VillagerTalk.IDS[i]), u8 n + n x u16 the
## money the merchant bought today by lane, u8 m + m x u8 the favours each villager has had (VillagerTalk.IDS' order, up to the last who has
## had any: no 0 at the end; one more than the table: the bell tower's number, Belfry.number), u16 the pilgrim road (WorldProgress.road: four roads of four bits), u16 the tick this night's pilgrim set out at, u16 the village's lamps to be lit by hand (LampEvening.word) and the hare's bit (WORLD_HARE): WORLD_SIZE_MIN 34 B + 2 n + m (nine of
## them the bosses' cells before the clock, below; the road was one byte, two roads, until the fourth road). The day's marks are the host's alone
## and are not sent. A message is walked by its two counts: one cut short, one with a byte after its end, a count past what it holds, a day
## 0 or past WORLD_DAY_MAX, a day's tier past the altar's most, a served bit or a favour of a villager past the table, a last favour of 0
## refuse it. The lanes are Config.SHOP_LANES' in its order, up to the last with any money (more of them, or a last one of 0, refuse it). A new
## request, HAND (op 24, 3 B: u8 map, u8 the villager, u8 the day's low byte): a favour (SessionHost._hand), with the villager byte's bit 7 the
## smith's grindstone (SessionHost._hone). A prayer event, FOOD (kind 11, 9 B: u8 slot, u8 the food, 0 = it ended, u16 its ticks left,
## FOOD_TICKS_MAX the most): SessionHost._food_changes, Meal.told. The host passes the days (SessionHost._step_day); a client keeps all of this
## in its progress and goes on to the next day by its own clock (SessionClient._run_day).
## The foes (● spine "형식", the format's row 6). An enemy record is 19 B: the heretic's kind is a byte of its own after the marks
## (ENEMY_KIND_AT 18: its index in HereticSim.KINDS; one past the table refuses the batch), so a kind table may grow past eight; its bit 7 (KIND_LADEN) is
## the load of the day (HereticSim.laden: a knife's alone, up and no elite, or the batch is refused), its bit 6 (KIND_KEEPER) a shrine's keeper
## (HereticSim.keeper: not in the second dungeon, up, no elite and without a load, or refused), its bit 5 (KIND_HELD) that a talent stunned it
## (HereticSim.by_talent: stunned, or refused; for its sound and the colour of its stars). The marks' bits
## 3-5, where the kind was: MARK_TRICK (an elite with its kind's other trick, HereticSim.trick), MARK_PRAYING (the priest whose prayer runs, or
## the elite who stands by a lamp to put it out, HereticSim.prayer) and MARK_TORCH (it carries a procession's torch, HereticSim.torch). What the first two say more comes after the kind's own tail (EnemyState.more):
## of a trick u8 what it is at (TRICK_DOES: the firebomb's ring, the flagellant's oath, the priest's raising, the root under the ground; TRICK_SPENT: the
## priest has raised one), and of a root under the ground u8 the ticks before it comes up and two u16 where; of a prayer u16 the host tick it began on (as
## far as it has come: a blow that sets it back moves that on). The world message has a cell for each of three
## bosses before its clock (WORLD_BOSSES_AT 2, WORLD_BOSS_SIZE 3 B each, in WorldProgress's order: the leader, the saint, a third that no
## map has yet): u8 whether its fight was called back (BossFight.called: 0 / 1, anything else refuses the message), u16 the classes that
## paid for that call (bit i = Config.CLASSES[i]; a bit that is no class's refuses it). Bit 2 of the defeated byte is the third boss
## (DEFEATED_THIRD; bits 3-7 refuse). The clock and all after it are those nine bytes further on (WORLD_TICK_AT 11). The host sends the
## message when a fight's call changes too (SessionHost.called_bits: no revision counts it); a client puts the bit on the fight it mirrors
## (SessionClient._keep_calls: on the message, and when it makes the mirror), which stands up at it (NetBoss.on_called), and into its progress with
## the classes that paid, which the relic bench's row reads (WorldProgress.call_refusal). Which generator made the dungeons (the
## file's DGEN) is a byte of the welcome, after the generator md5 (WELCOME_DUNGEON_GEN_AT 73; the welcome's fixed part is 75 B with the flags after it): a
## welcome that names another than this build's (WorldSave.DUNGEON_GEN, 0) is refused, and the client ends as on any bad welcome. It is
## not in a snapshot: a snapshot's bytes are the file's map bytes and are hashed, and the seed they begin with is every dungeon's alike.
## The pilgrim road is a u16 (four roads of four bits) in the world message as in the file's LIFE.
## What is worn (the format's row 3). Six parts where one armour slot was (Gear.PARTS: the top, hat, gloves, bottom, shoes, cloak): the
## inventory message and the sheet have six slots there and a byte of flags after them (WORN_HIDE_HAT; write_worn, read_worn: a piece that
## is not of its part, a flag this build has not refuse the message). The largest sheet is past the old 320 B, so
## Config.NET_SHEET_MAX_BYTES is 512. An ARMOR request is 2 B (what, value: above) and names any slot of the bag, a part to take off, or
## the hat to show or hide. A player info is 21 B (INFO_SIZE): a u16 worn look after the look (INFO_WORN_AT), and a new message tells
## everyone when it changes (new RPC `_rpc_worn`, which sorts after `_rpc_world_rows`). The hats (gear.md 1) came
## into the first of the five slots with nothing changed here; Gear.look_of is 0, so the worn look is 0 and the worn message never sent.
## The choice skills' casts (docs/design/combat.md "세션에 붙이는 차례"). Two shot events after RISE: 24 = CAST, a choice skill at work (u32 id, u8 the
## skill (Skills.choice_code), u8 owner slot, u32 tick of age 0, f32 x, f32 y where its caster stood, u16 the angle it goes along (0: it goes nowhere),
## u8 n + n x (f32 x, f32 y) the spots it comes down on, in order, and for star_rain n x (u8 CastFoe, u32 id) whom each is for: CAST_SIZE 22 B + 8 n
## (+ 5 n); its times and sizes are its row's), also to a newcomer while it is there; 25 = CAST_MARK, archer `owner` with star_rain in slot 3 hit a foe
## (u8 owner slot, u8 CastFoe, u32 its id, u32 tick: 11 B): his own machine shows whom a star would fall on. BOLT_STOPS and FOE_BOLT_STOPS gain "bulwark"
## (a bulwark or a risen rock), and FOE_BOLT_STOPS "struck" (a swing: its byte says whose). The welcome says whether the choice skills play here (WELCOME_FLAG_CHOICE) and
## whether the host's world is seen with its ground turned (WELCOME_FLAG_TURNED); another bit refuses it.
## The blows (docs/design/combat.md "세션에 붙이는 차례", 조각 3). A BURST's kind byte keeps its kind in the low six bits: bit 7 (BURST_BLOW) is a basic
## attack's third blow, bit 6 (BURST_WALLED) what a skill threw against a wall, neither a skill cast there (both at once refuse it). Two more shot
## events: 26 = NEAR_MISS, player `owner` dashed through a blow (u8 slot, u32 tick: 6 B); 27 = FIGHT, a leader fell, what one of those there did in
## the fight (u8 the boss as WorldProgress counts them, 255 = the root in the tomb (FightRecord.TOMB), u8 slot, u8 1 = it had been called back, 2 = it is still on, u8 the most players there, u32 its
## ticks, then u32 a number of FightRecord.Did: 9 B + 4 each). One still on goes to him alone (SessionHost._send_fights).
## The bag: a new request SWAP (op 25, 2 B: above) changes a slot past the hotbar with the one in hand (Main.click_slot). Its answer is the
## owner's inventory message, done or refused (SessionHost._swap).
## The names of deeds: the sign and, for each player, the roster end in one byte more (deed_byte), and a client signs again as its own changes.
const VERSION: int = 29

const CH_CONTROL: int = 0
const CH_INPUT: int = 1
const CH_STATE: int = 2
const CH_ENEMY: int = 3
const CH_CREATURE: int = 4

## Why the host refused a hello. Names are what the logs and test results print. M13b: CLASS_TAKEN is on (● R54), CHARACTER = the
## character the joiner brought does not read (decode_sheet's reason rides along).
enum Refusal { NONE, FULL, VERSION, CLASS, CLASS_TAKEN, BAD_HELLO, CHARACTER }
const REFUSAL_NAMES: PackedStringArray = ["none", "full", "version", "class", "class_taken", "bad_hello", "character"]

## Requests riding on input frames (M2b). M6b: THROW (the skill key 1), CRAFT (the crafting panel). M5c: CHANNEL (the
## paladin's purification channel), ALTAR_LIFT (F held on the altar), ALTAR_PLACE (the carrier's click). M7c: DEMOLISH
## (right-click), DOOR (F on a door), ARMOR (put the armour on / take it off), CHEST (store / take in the chest panel).
## M8b: BUY and SELL (the open shop panel's clicks). M9c: SKILL (the skill keys 1 2 3 R; the herbalist's key 1 is THROW).
## M10b: PRAY (an F tap at the altar) and ANSWER (a participant's answer to its turn). M11c: CAPTURE (a click with the snare).
## M13 review (v15): LEAVE = the client is leaving (no fields): the frames before it ran on the host first (SessionHost._leave).
## v29: CHOOSE (the choice skill of key 3: InputFrame.slot is the choice; the host judges it, SessionHost._choose). HAND (a villager's
## request handed over: InputFrame.slot is the villager's place in VillagerTalk.IDS, InputFrame.count the low byte of the day it was asked on).
enum Op { NONE, USE, PICKUP, SELECT, DROP, GIVE, TRAVEL, THROW, CRAFT, CHANNEL, ALTAR_LIFT, ALTAR_PLACE, DEMOLISH, DOOR, ARMOR,
	CHEST, BUY, SELL, SKILL, PRAY, ANSWER, CAPTURE, LEAVE, CHOOSE, HAND, SWAP, STOW, SUIT, LAMP, FILL, AIM }
const OP_NAMES: PackedStringArray = ["none", "use", "pickup", "select", "drop", "give", "travel", "throw", "craft", "channel",
	"altar_lift", "altar_place", "demolish", "door", "armor", "chest", "buy", "sell", "skill", "pray", "answer", "capture", "leave", "choose",
	"hand", "swap", "stow", "suit", "lamp", "fill", "aim"]
## Field bytes per op (after the frame index and the op byte). M4b: USE + the aim byte.
## M7-rf review: DEMOLISH + the piece seen (6). M8b: BUY 6, SELL 7. M8 review: SELL + the item and grade seen (9). M9c: SKILL 11.
## M9 review: SKILL + the hotbar slot and the picked ally (13), THROW + the picked ally (12). M10b: PRAY 1, ANSWER 4. M11c: CAPTURE 9.
## M13 review: LEAVE 0. v29: CRAFT 3 (its recipe a u16), CHOOSE 2 (its map, the choice), HAND 3 (its map, the villager, the day's low byte).
## v29: a USE's slot may be one past the hotbar: the drink key's potion.
## v29: ARMOR 2 (what, value). SWAP 2: the slot of the bag past the hotbar (InputFrame.slot) and the hotbar slot in the sender's hand
## (InputFrame.count) that change places (Inventory.swap_with_hand). STOW 7: a chest's tile and the slots of the bag to put away (InputFrame.count).
## SUIT 11: a chest's tile, the places to change (InputFrame.slot, Suit.mask) and the chest slot of each, seen empty or not (InputFrame.count, Suit.words).
## LAMP 2: its map, the lamp of the village to light (InputFrame.slot, LampEvening). FILL 9: a chest's tile, the hotbar slot (InputFrame.slot, NO_SLOT none),
## the item (item_index) and how many of it are to be on him (InputFrame.count). AIM 1: where the arrow on his string goes now (InputFrame.aim, DrawAim.turns).
const OP_SIZES: PackedInt32Array = [0, 7, 5, 1, 7, 3, 5, 12, 3, 1, 5, 5, 6, 5, 2, 7, 6, 9, 13, 1, 4, 9, 0, 2, 3, 2, 7, 11, 2, 9, 1]
## A SUIT's InputFrame.count: the chest slots, Suit.SLOT_BITS for each of its seven places, and from this bit on one for each slot seen empty.
const SUIT_BARE_AT: int = 28
const SUIT_SLOTS: int = (1 << SUIT_BARE_AT) - 1
## M8b: a SELL request's whole byte.
const SELL_ONE: int = 0
const SELL_WHOLE: int = 1
## M8 review: a SELL's item byte when its sender showed nothing in the slot (Main never sends one; tests and old frames may).
const SELL_SEEN_NONE: int = 255
## M7c: an ARMOR request's slot that takes the worn armour off (any other is the hotbar slot whose armour goes on).
## v29: InputFrame.slot is what it asks (a slot of the bag below Config.INVENTORY_SLOTS, ARMOR_OFF or ARMOR_HAT) and InputFrame.count its
## value: for a slot 0, for ARMOR_OFF the part to take off (Gear.PARTS' place), for ARMOR_HAT whether the hat is hidden (0 shown, 1 hidden).
const ARMOR_OFF: int = 255
const ARMOR_HAT: int = 254
## v29: the flags after the six worn slots of a sheet and an inventory message: bit 0 the hat is not shown; the others zero.
const WORN_HIDE_HAT: int = 0x01
## v29: the worn message (u8 slot, u16 worn look).
const WORN_SIZE: int = 3
## M7c: a CHEST request's move byte.
const CHEST_STORE: int = 0
const CHEST_TAKE: int = 1
## R83: the same moves, half the stack (InputFrame.chest_half).
const CHEST_STORE_HALF: int = 2
const CHEST_TAKE_HALF: int = 3
## M5c: a state's action bits while the purification channel runs (no RigData action is 15), and the flag of the altar carrier. v29: the
## flag is bit 7 of the state's map byte (it was the held-item byte's, which left 7 bits for an item). The map is that byte's bits 0-3
## (Config.MAP_COUNT is far below 16) and its bits 4-6 are spare: a state with one set is refused (bits 4-5 are kept for the held item's
## first element, docs/design/format.md "고른 것" 2).
const CHANNEL_ACTION: int = 15
## v29: and while he drinks or eats: that is the action of a cast too (Config.DRINK_ANIM), and the others took the one for the other.
const DRINK_ACTION: int = 14
## An action's frames so far take six bits of their byte (the longest is 48); over them which way of eight its blow goes (PlayerState.turn).
const STATE_TICK_MASK: int = 0x3F
const STATE_TURN_AT: int = 6
## v29: that byte of who plays none, while he walks and does not run (PlayerState.strolls).
const STATE_STROLLS: int = 1
const CARRYING_FLAG: int = 0x80
const STATE_MAP_MASK: int = 0x0F
const STATE_MAP_SPARE: int = 0x70
## v29 (● spine "형식": 아이템 254종): the most items ItemDB may hold. An item's index + 1 is one byte wherever a message or a file writes it
## (0 = nothing: a state's held item, a stack, a chest slot), and 255 is never an item: a state's held-item byte with it is refused
## (HELD_NEVER), as it is "none" where an index stands alone (SELL_SEEN_NONE, WorldItems.GIVE_KIT).
const ITEMS_MAX: int = 254
const HELD_NEVER: int = 255

const INPUT_HEADER: int = 5
const STATE_HEADER: int = 5
## A state without its vitals block (and with it: STATE_SIZE + VITALS_SIZE, M4b).
const STATE_SIZE: int = 17
## v29: 21 B (the worn look).
const INFO_SIZE: int = 21
## 2-4a: where a player info's state starts (after the class and the look; v29: and the worn look, a u16 at INFO_WORN_AT), and the style message.
const INFO_STATE_AT: int = 4
const INFO_WORN_AT: int = 2
const STYLE_SIZE: int = 1
## v21: the stash message's size, and its map byte when no bag fell.
const STASH_SIZE: int = 5
const STASH_NONE: int = 255
const VITALS_SIZE: int = 16
const VITALS_FLAG: int = 0x80
## M6b: the effects block after the vitals block (its flag: bit 7 of the vitals block's life byte).
const EFFECTS_SIZE: int = 7
const EFFECTS_FLAG: int = 0x80
## M6b: the enemy flag of a poisoned heretic.
const ENEMY_POISONED: int = 0x40
## M9c: the enemy's skill marks byte (its 18th): stunned, slowed, taunted.
const MARK_STUNNED: int = 0x01
const MARK_SLOWED: int = 0x02
const MARK_TAUNTED: int = 0x04
const MARKS_SKILL: int = MARK_STUNNED | MARK_SLOWED | MARK_TAUNTED
## 2-4a (v18): the rest of the marks byte, the flags' last bit (alive: a priest's heal shows; dead: the body will burst) and the tail's sizes
## (enemy_tail) with the spot's units per px. format-29: the kind left the marks byte's bits 3-5 for a byte of its own, the record's 19th
## (ENEMY_KIND_AT: its index in HereticSim.KINDS, a u8: the kinds to come fit); the three bits are marks since: a named elite's trick, a prayer under
## way, a procession's torch. None is left.
const MARK_TRICK: int = 0x08
const MARK_PRAYING: int = 0x10
const MARK_TORCH: int = 0x20
const TRICK_DOES: int = 0x01
const TRICK_SPENT: int = 0x02
const ENEMY_KIND_AT: int = 18
const KIND_LADEN: int = 0x80
const KIND_KEEPER: int = 0x40
const KIND_HELD: int = 0x20
const MARK_ELITE: int = 0x40
const MARK_SHIELDED: int = 0x80
const ENEMY_HEAL_OR_BURST: int = 0x80
const ENEMY_TAIL_ANGLE: int = 2
const ENEMY_TAIL_SPOT: int = 4
const SPOT_UNITS: float = 16.0
## M4b: enemy batches and shot events. M9c: 18 B a heretic (the marks byte). 2-4a: ENEMY_SIZE is the record without its tail (enemy_tail).
## format-29: 19 B (the kind's byte).
const ENEMY_HEADER: int = 4 + 1 + 2 + 1
const ENEMY_SIZE: int = 19
## Most enemies one batch carries (lowest ids first; at most 18 are alive, Arena.cap with five players or more and
## the rest of the last pack of hounds, plus corpses and what is called; the tomb brings 31 at most, Config.TOMB_CROWD).
const ENEMY_BATCH_MAX: int = 64
const SHOT_SPAWN_SIZE: int = 20
const SHOT_END_SIZE: int = 18
## M6b: a thrown potion's events. M9 review: the thrown event + the slot of the ally the bottle follows (NO_SLOT = none).
const FLASK_THROW_SIZE: int = 28
const FLASK_SPLASH_SIZE: int = 19
## M9c: the skill events (kinds 4 to 9, each with its kind byte) and the owner's skills message.
const SKILL_SHOT_SIZE: int = 20
const BURST_SIZE: int = 23
const STRIKE_SIZE: int = 21
const STRIKE_ROOF: int = 2  ## after the last Arena.StrikeKind: its `sub` that is no player's strike: the dungeon's loose roof coming down (LooseRoof)
const ZONE_SIZE: int = 23
const ZONE_END_SIZE: int = 9
const WARD_SIZE: int = 10
## v29: a choice skill's cast (without its spots; with them cast_size) and an archer's mark. The most spots of one: IMPL, above every row's.
const CAST_SIZE: int = 22
const CAST_SPOT_SIZE: int = 8
const CAST_FOE_SIZE: int = 5
const CAST_SPOTS_MAX: int = 16
const CAST_MARK_SIZE: int = 11
## v29: a burst that is no skill's cast (the bits over its kind), a near miss, one player's numbers of a won fight or of one that is on.
const BURST_KIND_MASK: int = 0x3F
const BURST_WALLED: int = 0x40
const BURST_BLOW: int = 0x80
const NEAR_MISS_SIZE: int = 6
## NEAR_MISS' slot with this bit: nothing passed through him, but his next blow bites all the same (`sub` 1, Talents.dashes).
const NEAR_MISS_SLIP: int = 0x80
const FIGHT_CALLED: int = 1
const FIGHT_ON: int = 2
const FIGHT_ROW_AT: int = 9
const FIGHT_SIZE: int = FIGHT_ROW_AT + 4 * FightRecord.DID_COUNT
## v29: what an id in a CAST or a CAST_MARK is the id of (a boss has none: 0).
enum CastFoe { HERETIC, CREATURE, BOSS }
## v29: the skills message's cells: u32 host tick, u8 the class meter, SkillState.SLOT_COUNT x u16 a slot's cooldown (the choice slot's
## too: 0, 1 and 3 only before, and the message 16 B), u16 since_hurt, u8 decay_tick, u8 focus_tick, u8 flags.
const SKILLS_TICK_AT: int = 0
const SKILLS_RESOURCE_AT: int = 4
const SKILLS_COOLDOWNS_AT: int = 5
const SKILLS_SINCE_HURT_AT: int = SKILLS_COOLDOWNS_AT + 2 * SkillState.SLOT_COUNT
const SKILLS_DECAY_AT: int = SKILLS_SINCE_HURT_AT + 2
const SKILLS_FOCUS_AT: int = SKILLS_DECAY_AT + 1
const SKILLS_FLAGS_AT: int = SKILLS_FOCUS_AT + 1
const SKILLS_SIZE: int = SKILLS_FLAGS_AT + 1
## M10b: the prayer message's events by PrayerEvent.Kind (the kind byte and the tick included), and the most one message carries.
## format-29: FOOD, 9 B.
const PRAYER_EVENT_SIZES: PackedInt32Array = [8, 7, 7, 6, 8, 7, 9, 7, 6, 7, 10, 9]
const PRAYER_EVENTS_MAX: int = 255
## format-29: the longest a FOOD event's effect has left (18 minutes; its cell is a u16).
const FOOD_TICKS_MAX: int = 18 * 60 * 60  # PROVISIONAL: docs/design/format.md "음식" (18분까지); life's foods set their own times under it
## M9c: a skills message's flags.
const SKILLS_WAS_MOVING: int = 0x01
const SKILLS_MOVING: int = 0x02
const SKILLS_ALIVE: int = 0x04
## M9c: a slot byte that names no player (a burst that follows nobody, an offline owner).
const NO_SLOT: int = 255
## M11c: a creature batch: the header, a creature, the most one carries (the caps add up to 13 alive; a test flag may pass that), the px a
## position's unit stands for, and the marks in the kind byte. A creature id wraps at CREATURE_ID_MAX (Creatures.spawn).
const CREATURE_HEADER: int = 4 + 1
const CREATURE_SIZE: int = 10
const CREATURE_BATCH_MAX: int = 64
const CREATURE_POS_UNITS: float = 4.0
const CREATURE_ID_MAX: int = 65535
const CREATURE_KIND_MASK: int = 0x07
const CREATURE_POISONED: int = 0x08
const CREATURE_STUNNED: int = 0x10
const CREATURE_SLOWED: int = 0x20
const CREATURE_REFUSED: int = 0x80
const CREATURE_MARKS: int = CREATURE_POISONED | CREATURE_STUNNED | CREATURE_SLOWED | CREATURE_REFUSED
## M11c: the collection's block in a snapshot (WorldSnapshot.COLLECTION_BYTES; a world file's map holds the same bytes). format-29 (v29, world
## format 7): its size does not follow the table: the registered bits, every row's count (u16), the kills (u32), every class's chosen skill,
## at these offsets. COLLECTION_SIZE_V6: the block before (u16 the registered bits, u32 kills), which a world file of format 1 to 6 holds
## (WorldSave.lift_raw).
const COLLECTION_COUNTS_AT: int = Collection.BITS_BYTES
const COLLECTION_KILLS_AT: int = COLLECTION_COUNTS_AT + 2 * Collection.ROWS
const COLLECTION_CHOSEN_AT: int = COLLECTION_KILLS_AT + 4
const COLLECTION_SIZE: int = COLLECTION_CHOSEN_AT + Collection.CLASSES
const COLLECTION_SIZE_V6: int = 6
## format-29: the collection message (encode_rows): its bytes before the rows (u32 kills, every class's chosen skill, u8 how many rows), a
## row's bytes (u8 the row + ROW_REGISTERED, u16 its count), the registered bit of a row's first byte.
const ROWS_CHOSEN_AT: int = 4
const ROWS_COUNT_AT: int = ROWS_CHOSEN_AT + Collection.CLASSES
const ROWS_HEADER_SIZE: int = ROWS_COUNT_AT + 1
const ROWS_ROW_SIZE: int = 3
const ROW_REGISTERED: int = 0x80
## M12c: the world message (the altar's tier and the boss defeated; format-29: the collection left it for its own message), the enemy batch's
## boss block, the boss events (each with
## its kind byte), why a fire bolt stopped, the boss stop event's bits, the pillar event's flags, the most pillars a site or an event names, a
## pillar not breaking, an angle's units (a whole turn), the boss block's phase bit and marks.
## 2-4a: the world message + the host tick and the surface's clock at it, the clock's "stands still" bit, the defeated byte's bits.
## format-29: + the day's cells after the clock, each named from the one before it (a cell put in front of the tick moves WORLD_TICK_AT and
## nothing else): the day, the altar's tier at its start, the villagers served on it, then the two lists, the road and its pilgrim, whose places move
## with the lists (the count of the first is at WORLD_LANES_AT; decode_world walks from there). WORLD_SIZE_MIN: a message with nothing in
## either list (world_size: with n lanes and m villagers).
## format-29: the bosses' cells between the defeated byte and the tick, WorldProgress.BOSSES of them (the leader, the saint, the third
## dungeon's), WORLD_BOSS_SIZE each: u8 1 = it was called back and is not killed since (BossFight.called: it stands
## asleep in its room till somebody wakes it; 0 or 1), u16 the classes that paid for its call (WorldProgress.paid: bit i = Config.CLASSES[i]).
## The first byte's bits 1 and 2: the boss's relic lies on the ground of some map, is in a storage chest of one (WorldProgress.relic_places, the host's
## look at all of them). Any bit more refuses the message, and these two of a boss without a relic.
const WORLD_TIER_AT: int = 0
const WORLD_DEFEATED_AT: int = 1
const WORLD_BOSSES_AT: int = 2
const WORLD_BOSS_SIZE: int = 3
const WORLD_BOSS_CALLED: int = 1
const WORLD_BOSS_RELIC_SHIFT: int = 1
const WORLD_TICK_AT: int = WORLD_BOSSES_AT + WorldProgress.BOSSES * WORLD_BOSS_SIZE
const WORLD_CLOCK_AT: int = WORLD_TICK_AT + 4
const WORLD_DAY_AT: int = WORLD_CLOCK_AT + 4
const WORLD_DAY_TIER_AT: int = WORLD_DAY_AT + 4
const WORLD_SERVED_AT: int = WORLD_DAY_TIER_AT + 1
const WORLD_LANES_AT: int = WORLD_SERVED_AT + 2
## format-29: the road's bytes near the message's end (a u16: WorldProgress.ROADS roads of four bits), and the least message: the two
## counts, the road and its pilgrim after WORLD_LANES_AT.
const WORLD_ROAD_SIZE: int = 2
## And after it two: the tick of the day (u16) this night's pilgrim set out at, 0 = he does not come (Pilgrim.set_out). No value refuses the
## message: one past the day's end is read as a way walked to its end (Pilgrim.follow).
const WORLD_PILGRIM_SIZE: int = 2
## And the last two: the evening the village's lamps are lit by hand (u16: LampEvening.word), and by the bit above it (WORLD_HARE) whether the hare lives in the
## village (LostHare.lives), by the last (WORLD_HELP) whether the villagers go out to the lamps too (LampHelp.goes). No value refuses the message.
const WORLD_LAMPS_SIZE: int = 2
const WORLD_HARE: int = 1 << 14
const WORLD_HELP: int = 1 << 15
const WORLD_TAIL_SIZE: int = WORLD_ROAD_SIZE + WORLD_PILGRIM_SIZE + WORLD_LAMPS_SIZE
const WORLD_SIZE_MIN: int = WORLD_LANES_AT + 2 + WORLD_TAIL_SIZE
## format-29: the last day a world message names (the world file's FOLK has the same end, and WorldProgress.pass_time stays on it).
const WORLD_DAY_MAX: int = WorldProgress.DAY_MAX
const CLOCK_PINNED: int = 0x80000000
const DEFEATED_LEADER: int = 0x01
const DEFEATED_SAINT: int = 0x02
## format-29: the third dungeon's boss (no such boss yet: this build's host never sets it).
const DEFEATED_THIRD: int = 0x04
const BOSS_SIZE: int = 17
const BOSS_ATTACK_SIZE: int = 18
const BOSS_STOP_SIZE: int = 6
const BOLT_SIZE: int = 19
const BOLT_END_SIZE: int = 18
const CIRCLE_SIZE: int = 19
const PILLAR_SIZE: int = 9
const BOLT_STOPS: PackedStringArray = ["wall", "player", "spent", "bulwark"]
const BOSS_STOP_ATTACK: int = 0x01
const BOSS_STOP_FIRE: int = 0x02
const PILLAR_FALLEN: int = 0x01
const PILLAR_REFUSED: int = 0x02
const PILLAR_HIT: int = 0x04
const PILLAR_LANDED: int = 0x08
const PILLAR_BOSS: int = 0x10
const PILLAR_PLAYERS_SHIFT: int = 5
const PILLAR_PLAYERS_MAX: int = 7
const PILLARS_MAX: int = 8
const PILLAR_NOT_FALLING: int = 255
const ANGLE_UNITS: float = 65536.0
const BOSS_FLAG_PHASE2: int = 0x40
const BOSS_MARK_STUNNED: int = 0x04
const BOSS_MARK_SLOWED: int = 0x08
const BOSS_MARK_TAUNTED: int = 0x10
const BOSS_MARK_POISONED: int = 0x20
const BOSS_MARK_EXPOSED: int = 0x40
const BOSS_MARKS: int = BOSS_MARK_STUNNED | BOSS_MARK_SLOWED | BOSS_MARK_TAUNTED | BOSS_MARK_POISONED | BOSS_MARK_EXPOSED
## 2-4c (v20): the block's info bit 7: the saint's last blow was halved (not one of BOSS_MARKS: a dead boss's marks are refused apart).
const BOSS_MARK_WARDED: int = 0x80
## 2-4c: BOSS_ATTACK's count for the saint's cross: its + and its x.
const BOSS_CROSS_PLUS: int = 1
const BOSS_CROSS_X: int = 2
const RISE_SIZE: int = 13
## IMPL (named in M6-fix): a thrown event whose landing point is farther than Config.THROW_RANGE_PX + this (px) from
## where it left the hand is refused (the host clamps it to the range; the slack takes float rounding).
const FLASK_RANGE_SLACK_PX: float = 1.0
const SHOT_EVENTS_MAX: int = 255
## v29: a NOTE (event kind 28): words the host has every machine it is sent to say (Arena.told, SessionHost.tell): u8 which
## (Note: add new ones at the end only), u8 the map it is about, u16 u16 its tile there (NOTE_NOWHERE both: Walls.NO_CELL), u8 a number of its own. One this build does not
## know is passed over alone (NetCombat.on_shots), the events round it are taken.
## TOMB_WARNED's number is the slot of who pressed and what is in the tomb (Tomb.warning). MEAL_REFUSED's that of who may not eat, and its tile's x says why (Meal.WHYS). RUNNER_*'s tile is where he set out: said to those near it only (Main._on_told).
## CALL_*: of the boss of the map it names, told on every map (REFUSED: on the payer's machine alone). STANDS and PAID: the number is the payer's slot; REFUSED: his slot too,
## the tile's x is which of Crafting.CALL_WHYS; SHARE_LEFT (of a first kill's relic too): the class (Config.CLASSES) whose share lies where it stood.
## CHAPEL_*'s tile is the priest's: said to who was near as it began, or is now. PROCESSION_*: told on every map; the number is which way from the altar
## (NamesKo.COMPASS), the tile where he prays (COMES, NONE: none). DAY_MARK_FELL: told on every map; the number is the day (DayMark.day_byte), the tile
## where it fell; none for who comes to the surface later on that day: nothing is said, the villagers send nobody there any more.
## CAME_TO_NOTHING: for the machine of the one whose slot is the number: what he began did nothing where it was to work; the "tile" is why
## (SessionHost.LATE_WHYS) and the slot of the skill it was plus one (0: a bottle, a dust). PACK_HOWLS (Roamers): said to who is near the leader, its tile.
## HAULER_* (Hauler): the tile is his.
## PACK_DEN: its leader fell; the middle of the room it came from (each reads the way there from where he is: Main._on_told). DEN_QUIET: that one was
## purified; how many are left.
## DEER_PASS (DeerHerd): told to those on the surface as they come in, and to who comes there while they cross: the tile they are at.
## SHRINE_CRIES (ShrineWatch): a small shrine or the first dungeon's altar was struck, its first tile; said to who is near.
## FELLED: for the machine of the one whose slot is the number, who has just gone down: the "tile" is by what (SessionHost.FELLED_WHYS). No line of its own:
## the one over his down bars says it.
## LAMPS_NIGHT: told on every map as the day breaks after a night in which a lamp of the pilgrims' road was out: how it ended (LampNight.End), and for its cell
## (x, 0): who stood by as the one who did it fell, a bit for each slot (LampNight.by). No line of its own: a villager speaks of it.
## FIRST_FIELD: how far the farmer's three seeds have come (the number, FirstField.KEY's), told on every map as it changes, and to who comes to the surface
## while there is something to do; for its cell (x, 0) as it is over: who sowed or cut there, a bit for each slot (FirstField.by; 0: it came to nothing).
## AMBUSH_MORE: the ring an ambush won leaves (Ambush.Ring), its room's middle; which of them and how many waves it has called (Ambush.told_of).
enum Note { AMBUSHED, AMBUSH_BEATEN, TOMB_WARNED, TOMB_OPENED, TOMB_WON, RUNNER_RUNS, RUNNER_CAUGHT, RUNNER_CAME,
	MEAL_REFUSED, CALL_STANDS, CALL_PAID, CALL_REFUSED, CALL_WON, CALL_SHARE_LEFT,
	CHAPEL_SEEN, CHAPEL_BROKEN, CHAPEL_DONE,
	PROCESSION_COMES, PROCESSION_PRAYS, PROCESSION_STOPPED, PROCESSION_DONE, PROCESSION_NONE, DAY_MARK_FELL,
	CAME_TO_NOTHING, PACK_HOWLS, HAULER_RUNS, HAULER_CAUGHT, HAULER_GONE, PACK_DEN, DEN_QUIET, DEER_PASS, SHRINE_CRIES, FELLED, AMBUSH_MORE,
	LAMPS_NIGHT, FIRST_FIELD }
const NOTE_SIZE: int = 8
const NOTE_NOWHERE: int = 0xFFFF
## 2-4a (v18): the heretics' events (ShotEvent.Kind FOE_BOLT to ASH_SHRINE, in order): their names (counts, logs), their bytes with the kind byte,
## what a FOE_BOLT (`sub`: FoeShot) and a GROUND (`sub`: Ground; BREATH: a pool that comes up for Config.BREATH_RISE_TICKS first) is, why a bolt or a spit ended ("gone": its root left with the fight) and a
## bottle ("light": it broke in the altar light, no fire), and the longest ground a decoder takes (IMPL: above every Config ticks of one).
## A bolt that begins to go slowly, or ceases to (Talents.SPITS), is a FOE_BOLT again: its id, that tick, where it was before it, how it goes on.
enum FoeShot { BOLT, SPIT, SLOW_BOLT, SLOW_SPIT }
enum Ground { FIRE, POOL, BREATH }
const FOE_EVENT_NAMES: PackedStringArray = ["foe_bolt", "foe_bolt_end", "foe_bomb", "foe_bomb_end", "ground", "ground_end", "ash_shrine"]
const FOE_EVENT_SIZES: PackedInt32Array = [20, 18, 25, 18, 21, 9, 10]
## "struck" (a swing knocked it out of the air: Swat) has the slot of whose swing it was in the high four bits of its byte.
const FOE_BOLT_STOPS: PackedStringArray = ["wall", "player", "light", "spent", "gone", "bulwark", "struck"]
const STRUCK_SLOT_SHIFT: int = 4
const FOE_BOMB_STOPS: PackedStringArray = ["burst", "light"]
const GROUND_TICKS_MAX: int = 1200
## Why a shot stopped (Arena.Shot.stopped_by), by wire index. M11c: "creature".
## M12c: "pillar" (a cracked pillar in the way: the refused mark) and "boss" (it hit the boss).
const SHOT_STOPS: PackedStringArray = ["spent", "wall", "heretic", "shrine", "player", "creature", "pillar", "boss"]
## M6b: why a thrown potion broke (Arena.Flask.stopped_by), by wire index.
const FLASK_STOPS: PackedStringArray = ["landed", "wall"]
const HELLO_SIZE: int = 3
const WELCOME_FIXED: int = 2 + 1 + 1 + 4 + 1 + 4 + 4 + 4 + 4 + 16 + 16 + 16 + 1 + 1
## format-29: where the welcome names the dungeons' generator (after the generator md5, the last of its fixed part).
const WELCOME_DUNGEON_GEN_AT: int = WELCOME_FIXED - 2
## v29: and its flags: bit 0 every choice skill is open in this session, whatever the pages say (NetSession.choice_on); bit 1 the host sees his world through
## MapCam.MA, and so do all (where a shot and the mouse meet a body goes by it: Combat.look_from); the others zero.
const WELCOME_FLAGS_AT: int = WELCOME_FIXED - 1
const WELCOME_FLAG_CHOICE: int = 0x01
const WELCOME_FLAG_TURNED: int = 0x02
const INVENTORY_HEADER: int = 6
## The map entry with an at-rest state (+ VITALS_SIZE with a vitals block, M4b).
const MAP_ENTRY_SIZE: int = 1 + 4 + 4 + 4 + 4 + 16 + 16 + STATE_SIZE
## Where the map entry's state starts (its fixed head; named in M4-fix).
const MAP_ENTRY_STATE_AT: int = MAP_ENTRY_SIZE - STATE_SIZE
const INVENTORY_SLOT_BYTES: int = 3
## M7c: the durability an item that has it adds to its slot (u16).
const DURABILITY_BYTES: int = 2
## v29: what such an item adds after its durability: u8 inscription, u8 tempered uses (ItemStack.marks_refusal says what they may be).
const MARKS_BYTES: int = 2
## v29: the slot of an item with durability.
const GEAR_SLOT_BYTES: int = INVENTORY_SLOT_BYTES + DURABILITY_BYTES + MARKS_BYTES
## v29: a CRAFT's recipe is its u16's bits 0-14; bit 15 = InputFrame.blow.
const CRAFT_BLOW: int = 0x8000
## v29: a HAND's villager is its byte's bits 0-6; bit 7 = InputFrame.thing.
const HAND_THING: int = 0x80
## Directions (9) x looks (none + 4 facings) x dash (M4b) x F held (M4b), and from STROLL_CODE on who walks: 8 ways x looks.
const CODE_COUNT: int = 220
const DIR_CODES: int = 9
const LOOK_CODES: int = 45
const DASH_CODE: int = 45
const INTERACT_CODE: int = 90
## v29: a walk (InputFrame.strolls) has no code with a dash or with F held: that frame is a run (told_strolls).
const STROLL_CODE: int = 180
const STROLL_WAYS: int = 8


## One tick of a player's input: an 8-way direction (-1/0/1 per axis), the look (facing toward the
## mouse while aiming, -1 = none: the host derives the facing from the direction with the client's
## rule), and at most one request (op) with its fields. `anim` and `item` are not sent: whoever runs
## the frame resolves a USE into the action and the item it plays (the host from its inventory).
class InputFrame:
	extends RefCounted
	var seq: int = 0
	var dir: Vector2i = Vector2i.ZERO
	var look: int = -1
	var op: int = Op.NONE
	## The hotbar or bag slot a request names; a BUY's offer; v29: a CHOOSE's choice (0 = none, 1..Collection.CHOICE_MAX), a HAND's villager
	## (its place in VillagerTalk.IDS).
	var slot: int = 0
	var cell: Vector2i = Vector2i.ZERO
	## How many a request names; v29: a HAND's day (the low byte of the day its sender asked on), an ARMOR's value (the part to take off, the
	## hat hidden or not).
	var count: int = 0
	var item_index: int = 0
	var grade: int = 0
	## M3b: the map a tile request (USE, PICKUP, DROP, TRAVEL) was aimed on.
	var map: int = Config.MAP_SURFACE
	## Resolved, not sent: the body action a USE starts (-1 = none) and the item playing it.
	var anim: int = -1
	var item: StringName = &""
	## M6a: a potion throw's landing point (world px, clamped to Config.THROW_RANGE_PX, Potions.throw_target).
	## M6b: sent with a THROW in whole px (the host clamps it again from where it has the thrower).
	var throw_to: Vector2 = Vector2.ZERO
	## M6b: a CRAFT's recipe (its index in Crafting.recipes()).
	var recipe: int = 0
	## v29: that CRAFT is the one more blow on the repair `recipe` just done (Hammer): it makes and spends nothing.
	var blow: bool = false
	## v29: that HAND is at the new thing of the villager `slot` (VillageTales), nothing is handed over (SessionHost._hone).
	var thing: bool = false
	## M4a, on the wire since M4b: Space this frame (a dash), F held (revive someone / give up while down),
	## and a USE's aim (Combat.aim_code, -1 = toward the tile; on the wire a USE always carries one: -1 is
	## sent as 0, and the game always sets it, Player.make_frame).
	var dash: bool = false
	var interact: bool = false
	var aim: int = -1
	## M5b, resolved, not sent: the frame starts the paladin's purification channel (PlayerSim.step), and a click of the
	## player carrying the altar asks to put it down on `cell`. M5c: in a session they ride as the CHANNEL and ALTAR_PLACE
	## requests (the host decides `channel` again from its own state, SessionHost.run_frame).
	var channel: bool = false
	var altar_place: bool = false
	## M7c: a CHEST request takes chest slot `slot` (else it stores inventory slot `slot`); its `cell` is a tile of the chest.
	var chest_take: bool = false
	## R83 (together-8): a CHEST request moves half the stack (rounded up; Shift-click) instead of all that fits.
	var chest_half: bool = false
	## M7-rf review: a DEMOLISH's piece its sender saw on top of `cell` (Building.piece_code, 0 = none; set where the frame is
	## aimed, SessionHost.attach_local_op).
	var piece: int = 0
	## M8b: a BUY's offer is `slot` (its index in Shop.offers()) and a SELL's inventory slot is `slot`; a SELL sells the whole
	## stack (as far as the money fits) when `sell_all`. Both aim at the merchant's tile `cell`. M8 review: a SELL's
	## `item_index` and `grade` are what its sender showed in that slot (NetProtocol.seen_in).
	var sell_all: bool = false
	## M9a, resolved: the skill the frame starts (Skills; &"" = none), its slot (Skills.Slot) and the ally it goes to (node
	## instance id, 0 = none). M9c: a SKILL request carries `skill_slot` on the wire (the host resolves the skill, its target and
	## its point again from its own state: SessionHost._skill); `skill` and `skill_target` stay resolved, not sent.
	var skill: StringName = &""
	var skill_slot: int = -1
	var skill_target: int = 0
	## Resolved, not sent: that skill, or a drink, begins in the place of the rest of a swing (Player.swing_over).
	var cuts: bool = false
	## He walks this tick, and does not run (Player.strolls). In a session only as far as its code says so (told_strolls).
	var strolls: bool = false
	## M11b: the creature a snare is thrown at (Creatures.by_id). M11c: sent with a CAPTURE; the host looks it up itself.
	var capture_id: int = 0
	## M9c: the mouse in world px when the frame was made (Player.make_frame), sent with a SKILL and a THROW in whole px: the
	## one thing about a skill the host cannot know (the near-cursor ally, ● R42; a point skill's point).
	var cursor: Vector2 = Vector2.ZERO
	## M9 review: sent with a SKILL and a THROW: the session slot of the ally the sender's machine picked for a heal or buff
	## (`skill_target` as a slot, SessionHost.pick_slot_of; NO_SLOT = none). The host takes it within its lag allowance.
	var pick: int = 255
	## M10b: an ANSWER's prayer (Prayer.number: the low byte), its turn and the answer (Prayer.Dir, Prayer.WIRE_SEVERAL).
	var prayer_no: int = 0
	var turn: int = 0
	var answer: int = -1

	func _init(p_seq: int = 0, p_dir: Vector2i = Vector2i.ZERO) -> void:
		seq = p_seq
		dir = p_dir

	## The request part equals `o`'s (op and its fields). M9c: a THROW's and a SKILL's cursor (the wire's whole px of it), a
	## SKILL's slot byte. M9 review: a SKILL's hotbar `slot` and both ops' picked ally. M10b: PRAY's map, ANSWER's map and fields.
	func same_request(o: InputFrame) -> bool:
		if o != null and op == Op.PRAY:
			return o.op == op and map == o.map
		if o != null and op == Op.ANSWER:
			return o.op == op and map == o.map and prayer_no == o.prayer_no and turn == o.turn and answer == o.answer
		if o != null and op == Op.CAPTURE:
			return o.op == op and map == o.map and slot == o.slot and cell == o.cell and capture_id == o.capture_id
		if o != null and op == Op.SKILL:
			return o.op == op and cell == o.cell and map == o.map and skill_slot == o.skill_slot and slot == o.slot \
				and pick == o.pick and NetProtocol.wire_point(cursor) == NetProtocol.wire_point(o.cursor)
		return o != null and op == o.op and slot == o.slot and cell == o.cell and count == o.count \
			and item_index == o.item_index and grade == o.grade and (map == o.map or not NetProtocol.op_has_map(op)) \
			and (op != Op.THROW or (NetProtocol.wire_point(cursor) == NetProtocol.wire_point(o.cursor) and pick == o.pick)) \
			and (op != Op.CRAFT or recipe == o.recipe and blow == o.blow) and (op != Op.AIM or aim == o.aim) and (op != Op.HAND or thing == o.thing) \
			and (op != Op.CHEST or chest_take == o.chest_take and chest_half == o.chest_half) and (op != Op.DEMOLISH or piece == o.piece) \
			and (op != Op.SELL or sell_all == o.sell_all)

	func describe_op() -> String:
		match op:
			Op.USE:
				return "use map=%d slot=%d at=%d,%d aim=%d" % [map, slot, cell.x, cell.y, aim]
			Op.PICKUP:
				return "pickup map=%d at=%d,%d" % [map, cell.x, cell.y]
			Op.SELECT:
				return "select slot=%d" % slot
			Op.DROP:
				return "drop map=%d slot=%d count=%d at=%d,%d" % [map, slot, count, cell.x, cell.y]
			Op.GIVE:
				return "give item=%d count=%d grade=%d" % [item_index, count, grade]
			Op.TRAVEL:
				return "travel map=%d at=%d,%d" % [map, cell.x, cell.y]
			Op.THROW:
				return "throw map=%d slot=%d at=%d,%d cursor=%d,%d pick=%d" % [map, slot, cell.x, cell.y, roundi(cursor.x),
					roundi(cursor.y), pick]
			Op.SKILL:
				return "skill map=%d key=%s slot=%d at=%d,%d cursor=%d,%d pick=%d" % [map, Skills.SLOT_KEYS[skill_slot]
					if skill_slot >= 0 and skill_slot < Skills.SLOT_KEYS.size() else "?", slot, cell.x, cell.y, roundi(cursor.x),
					roundi(cursor.y), pick]
			Op.CRAFT:
				return "craft map=%d recipe=%d%s" % [map, recipe, " blow" if blow else ""]
			Op.PRAY:
				return "pray map=%d" % map
			Op.ANSWER:
				return "answer map=%d prayer=%d turn=%d dir=%s" % [map, prayer_no, turn, Prayer.DIR_KEYS[answer]
					if answer >= 0 and answer < Prayer.DIR_KEYS.size() else ("several" if answer == Prayer.WIRE_SEVERAL else "?")]
			Op.CAPTURE:
				return "capture map=%d slot=%d at=%d,%d creature=%d" % [map, slot, cell.x, cell.y, capture_id]
			Op.LEAVE:
				return "leave"
			Op.CHOOSE:
				return "choose map=%d choice=%d" % [map, slot]
			Op.HAND:
				return "hand map=%d villager=%d day=%d%s" % [map, slot, count, " thing" if thing else ""]
			Op.CHANNEL:
				return "channel map=%d" % map
			Op.ALTAR_LIFT:
				return "altar_lift map=%d at=%d,%d" % [map, cell.x, cell.y]
			Op.ALTAR_PLACE:
				return "altar_place map=%d at=%d,%d" % [map, cell.x, cell.y]
			Op.DEMOLISH:
				return "demolish map=%d at=%d,%d saw=%s" % [map, cell.x, cell.y, Building.PIECE_CODES[piece] if piece >= 0
					and piece < Building.PIECE_CODES.size() else &"?"]
			Op.DOOR:
				return "door map=%d at=%d,%d" % [map, cell.x, cell.y]
			Op.ARMOR:
				if slot == ARMOR_HAT:
					return "armor hat %s" % ("hidden" if count != 0 else "shown")
				return "armor off part=%d" % count if slot == ARMOR_OFF else "armor slot=%d" % slot
			Op.SWAP:
				return "swap slot=%d hand=%d" % [slot, count]
			Op.STOW:
				return "stow map=%d at=%d,%d slots=%04x" % [map, cell.x, cell.y, count]
			Op.FILL:
				return "fill map=%d at=%d,%d item=%s to=%d slot=%d" % [map, cell.x, cell.y,
					ItemDB.id_at(item_index) if item_index >= 0 and item_index < ItemDB.count() else &"?", count, slot]
			Op.SUIT:
				return "suit map=%d at=%d,%d places=%02x slots=%07x bare=%02x" % [map, cell.x, cell.y, slot, count & SUIT_SLOTS, count >> SUIT_BARE_AT]
			Op.LAMP:
				return "lamp map=%d lamp=%d" % [map, slot]
			Op.AIM:
				return "aim %d" % aim
			Op.CHEST:
				return "chest map=%d at=%d,%d %s%s slot=%d" % [map, cell.x, cell.y, "take" if chest_take else "store", " half" if chest_half else "",
					slot]
			Op.BUY:
				var o: Shop.Offer = Shop.offer_at(slot)
				return "buy map=%d at=%d,%d offer=%d item=%s" % [map, cell.x, cell.y, slot, o.item if o != null else &"?"]
			Op.SELL:
				return "sell map=%d at=%d,%d slot=%d%s saw=%s:%s" % [map, cell.x, cell.y, slot, " all" if sell_all else "",
					ItemDB.id_at(item_index) if item_index >= 0 and item_index < ItemDB.count()
					else &"nothing" if item_index == SELL_SEEN_NONE else &"?",
					ItemDB.GRADE_NAMES[grade] if grade >= 0 and grade < ItemDB.GRADE_NAMES.size() else "?"]
		return "none"


## A player's replicated state. `ack` = the last input frame of this player the host has handled.
class PlayerState:
	extends RefCounted
	var slot: int = 0
	var pos: Vector2 = Vector2.ZERO
	var facing: int = RigData.Dir.SOUTH
	var walking: bool = false
	## He walks and does not run (Player.strolls), and plays no action. For the others' picture of him; no rule reads it.
	var strolls: bool = false
	var ack: int = 0
	## M2b: the body action playing (RigData action anim, -1 = none), its frames so far, the held item.
	var action: int = -1
	var action_tick: int = 0
	## While it plays: which of the ways next to the facing the blow goes (WayShown.turn: -1, 0, 1). For the others' picture of him; no rule reads it.
	var turn: int = 0
	## And whether it is a drink or a bite, not a cast (Player.sips). For the others' picture of him too.
	var drinks: bool = false
	var held: StringName = &""
	## M3b: the map the player is on.
	var map: int = Config.MAP_SURFACE
	## M4b: the player's vitals, or null when they are at rest (Vitals.at_rest: full, up, no timer).
	var vitals: Vitals = null
	## M5c: the purification channel's ticks (0 = none; PlayerSim.channel_tick; it purifies around the feet tile) and
	## whether the player carries the altar (Player.carrying_altar).
	var channel: int = 0
	var carrying: bool = false

	func same_as(o: PlayerState) -> bool:
		return o != null and slot == o.slot and pos == o.pos and facing == o.facing and walking == o.walking and strolls == o.strolls \
			and ack == o.ack and action == o.action and action_tick == o.action_tick and turn == o.turn and drinks == o.drinks and held == o.held and map == o.map \
			and NetProtocol.same_vitals(vitals, o.vitals) and channel == o.channel and carrying == o.carrying

	## The vitals (a fresh, full set when at rest).
	func vitals_or_full() -> Vitals:
		return vitals.copy() if vitals != null else Vitals.new()


## Who a player is (class) and where they are.
class PlayerInfo:
	extends RefCounted
	var class_index: int = 0
	## 2-4a: the body's colours (NetProtocol.look_code; 0 = the drawn ones).
	var look: int = 0
	## v29: what the others see of what it wears (Gear.look_of: sixteen bits, any value).
	var worn: int = 0
	var state: PlayerState = PlayerState.new()


class InputPacket:
	extends RefCounted
	var ok: bool = false
	var frames: Array[InputFrame] = []
	## Frames with an invalid code (dropped with their request; their seq is still used up).
	var bad_frames: int = 0


class StateBatch:
	extends RefCounted
	var ok: bool = false
	var tick: int = 0
	var states: Array[PlayerState] = []


class Hello:
	extends RefCounted
	var ok: bool = false
	var version: int = 0
	var class_index: int = -1


class Welcome:
	extends RefCounted
	var ok: bool = false
	var version: int = VERSION
	var slot: int = 0
	var max_players: int = Config.MAX_PLAYERS
	var tick: int = 0
	var bots_started: bool = false
	## Edits already contained in the snapshot (the index of the next live edit).
	var edit_position: int = 0
	var raw_size: int = 0
	var packed_size: int = 0
	var chunk_count: int = 0
	var packed_md5: PackedByteArray = PackedByteArray()
	var world_md5: PackedByteArray = PackedByteArray()
	## Diagnostic only: hash of the world the host's generator makes from the seed (no edits). The
	## seed itself is in the snapshot header (WorldData.world_seed).
	var generator_md5: PackedByteArray = PackedByteArray()
	## format-29: the generator the host's dungeons were made by (the world file's DGEN). Not a diagnostic: a client that has not that
	## generator takes no welcome (decode_welcome), so that nothing it makes from the seed can differ from the host's.
	var dungeon_gen: int = WorldSave.DUNGEON_GEN
	## v29: every choice skill is open here (WELCOME_FLAG_CHOICE).
	var choice_on: bool = false
	## v29: the ground is turned under the camera here (WELCOME_FLAG_TURNED).
	var turned: bool = false
	var players: Array[PlayerInfo] = []


## M3b: what a player who went to another map gets after that map's world chunks: which map, the
## snapshot's numbers (checked like the welcome's) and its own state there.
class MapEntry:
	extends RefCounted
	var ok: bool = false
	var map: int = Config.MAP_SURFACE
	## Edits of that map already in the snapshot (the index of its next live edit).
	var edit_position: int = 0
	var raw_size: int = 0
	var packed_size: int = 0
	var chunk_count: int = 0
	var packed_md5: PackedByteArray = PackedByteArray()
	var world_md5: PackedByteArray = PackedByteArray()
	var state: PlayerState = PlayerState.new()


## A player's inventory as the host sends it to its owner (M2b).
class InventoryState:
	extends RefCounted
	var ok: bool = false
	var ack: int = 0
	var selected: int = 0
	var stacks: Array[ItemStack] = []
	## M7c: the armour worn (null = none). Every stack keeps its durability.
	var armor: ItemStack = null
	## v29: what is worn on the five other parts (Inventory.worn) and whether the hat is hidden.
	var worn: Array[ItemStack] = [null, null, null, null, null]
	var hide_hat: bool = false
	## M13b: every item the player has ever held, as the host has it (Inventory.seen), in ItemDB order.
	var seen: Array[StringName] = []


## M13b: a joiner's character on the wire (the sheet, before its hello): what CharacterSave keeps of it. `why` says why it does not read
## ("" = it does).
class SheetMsg:
	extends RefCounted
	var ok: bool = false
	var why: String = ""
	var version: int = 0
	var class_index: int = -1
	var selected: int = 0
	var stacks: Array[ItemStack] = []
	var armor: ItemStack = null
	## v29: what is worn on the five other parts (CharacterSave.Sheet.worn) and whether the hat is hidden.
	var worn: Array[ItemStack] = [null, null, null, null, null]
	var hide_hat: bool = false
	## v29: the elites it has felled, by kind (Talents.felled).
	var felled: Dictionary[StringName, int] = {}
	var seen: Array[StringName] = []
	var name: String = ""
	## R82 (p2-base-q2): the HP it was saved with.
	var hp: int = Config.PLAYER_HP_MAX

	## The class id ("" for an index out of range).
	func class_id() -> String:
		return NetProtocol.class_name_of(class_index)

	## As a CharacterSave sheet (its stacks copied): what the host puts into the joiner's inventory.
	func to_sheet() -> CharacterSave.Sheet:
		var c: CharacterSave.Sheet = CharacterSave.Sheet.new()
		c.name = name
		c.class_id = class_id()
		for i: int in mini(stacks.size(), Config.INVENTORY_SLOTS):
			c.stacks[i] = stacks[i].copy() if stacks[i] != null else null
		c.selected = selected
		c.armor = armor.copy() if armor != null else null
		for i: int in c.worn.size():
			c.worn[i] = worn[i].copy() if worn[i] != null else null  # v29
		c.hide_hat = hide_hat
		c.talents.felled = felled.duplicate()
		c.seen = seen.duplicate()
		c.hp = hp
		return c


## M13b: a refusal as the client reads it: the reason's name, the classes taken (CLASS_TAKEN), the reason text (CHARACTER).
class RefusalMsg:
	extends RefCounted
	var ok: bool = false
	var name: String = "bad_refusal"
	var taken: PackedStringArray = []
	var why: String = ""

	## One line for the log and the console: the name, then what it carries.
	func describe() -> String:
		if name == "class_taken":
			var free: PackedStringArray = []
			for c: String in Config.CLASSES:
				if not taken.has(c):
					free.append(c)
			return "class_taken (taken: %s; free: %s)" % [", ".join(taken) if not taken.is_empty() else "none",
				", ".join(free) if not free.is_empty() else "none"]
		if name == "character" and not why.is_empty():
			return "character (%s)" % why
		return name


## M4b: one heretic as the host sends it (HereticSim's drawn part).
class EnemyState:
	extends RefCounted
	var id: int = 0
	var pos: Vector2 = Vector2.ZERO
	var facing: int = RigData.Dir.SOUTH
	var walking: bool = false
	var state: int = HereticSim.State.IDLE
	## Host tick the state started (low 16 bits), 0 for the untimed states (NetProtocol.timed_state).
	var since: int = 0
	var hp: int = Config.HERETIC_HP
	var flash: int = 0
	## M6b: poisoned (flags bit 6).
	var poisoned: bool = false
	## M9c: the skill marks (the marks byte): stunned, slowed, taunted.
	var stunned: bool = false
	var slowed: bool = false
	var taunted: bool = false
	## 2-4a (v18): its kind (HereticSim.KINDS), an elite, a priest's shield on it, a priest's heal showing on it (alive), its body swelling to
	## burst (dead, the bloated one's).
	var kind: StringName = HereticSim.KNIFE
	var elite: bool = false
	var shielded: bool = false
	var healed: bool = false
	var bursting: bool = false
	## 2-4a: the tail while it attacks (NetProtocol.enemy_tail): the angle it aims along (radians; HereticSim.attack_dir) or the ground spot it
	## throws at (HereticSim.attack_at); 0 and ZERO for what its kind and state do not send.
	var angle: float = 0.0
	var spot: Vector2 = Vector2.ZERO
	## Named elites: it has its kind's other trick, is at it now, and (a priest) has done it; a root under the ground: the ticks before it is up at `spot`.
	var trick: bool = false
	var does: bool = false
	var spent: bool = false
	var up_in: int = 0
	## A priest whose prayer runs (an elite: or who puts a lamp out): the host tick (low 16 bits) it began on.
	var praying: bool = false
	var prays_since: int = 0
	## It carries a procession's torch (a body too: it goes out on the screen).
	var torch: bool = false
	## It carries the load of the day (up).
	var laden: bool = false
	var keeper: bool = false
	## It is a talent that stunned it.
	var held: bool = false

	## Equal as the wire has them (the angle and the spot by their codes).
	func same_as(o: EnemyState) -> bool:
		return o != null and id == o.id and pos == o.pos and facing == o.facing and walking == o.walking \
			and state == o.state and since == o.since and hp == o.hp and flash == o.flash and poisoned == o.poisoned \
			and marks() == o.marks() and kind == o.kind and laden == o.laden and keeper == o.keeper and held == o.held and healed == o.healed and bursting == o.bursting \
			and does == o.does and spent == o.spent and up_in == o.up_in and prays_since == o.prays_since \
			and NetProtocol.angle_code(angle) == NetProtocol.angle_code(o.angle) \
			and NetProtocol.spot_code(spot) == NetProtocol.spot_code(o.spot)

	## M9c: the marks byte. 2-4a: with the elite and the shield (format-29: the kind is not in it any more: kind_index).
	func marks() -> int:
		return (NetProtocol.MARK_STUNNED if stunned else 0) | (NetProtocol.MARK_SLOWED if slowed else 0) \
			| (NetProtocol.MARK_TAUNTED if taunted else 0) \
			| (NetProtocol.MARK_ELITE if elite else 0) | (NetProtocol.MARK_SHIELDED if shielded else 0) \
			| (NetProtocol.MARK_TRICK if trick else 0) | (NetProtocol.MARK_PRAYING if praying else 0) \
			| (NetProtocol.MARK_TORCH if torch else 0)

	## format-29: the kind's byte (its index in HereticSim.KINDS; a kind the table has not goes as the knife, the first), with its load, whether it keeps a shrine
	## and whether a talent holds it.
	func kind_byte() -> int:
		return maxi(HereticSim.KINDS.find(kind), 0) | (NetProtocol.KIND_LADEN if laden else 0) | (NetProtocol.KIND_KEEPER if keeper else 0) \
			| (NetProtocol.KIND_HELD if held else 0)

	## What such a byte says, taken over. False: no kind of the table.
	func take_kind(byte: int) -> bool:
		var index: int = byte & ~(NetProtocol.KIND_LADEN | NetProtocol.KIND_KEEPER | NetProtocol.KIND_HELD)
		if index >= HereticSim.KINDS.size():
			return false
		kind = HereticSim.KINDS[index]
		laden = byte & NetProtocol.KIND_LADEN != 0
		keeper = byte & NetProtocol.KIND_KEEPER != 0
		held = byte & NetProtocol.KIND_HELD != 0
		return true

	## 2-4a: bytes after its record (ENEMY_SIZE).
	func tail() -> int:
		return NetProtocol.enemy_tail(kind, state)

	## A root under the ground.
	func sunk() -> bool:
		return trick and does and kind == HereticSim.ROOT

	## The bytes after those: a trick's, a root's way up, a prayer's.
	func more() -> int:
		return (1 if trick else 0) + (1 + NetProtocol.ENEMY_TAIL_SPOT if sunk() else 0) + (2 if praying else 0)

	## Whether what it says of its trick, its prayer, its load, its shrine and the talent that holds it can be, on map `map`.
	func fits(map: int) -> bool:
		var up: bool = state != HereticSim.State.DEAD
		if trick and not elite or praying and not (up and (kind == HereticSim.PRIEST or elite)) or spent and kind != HereticSim.PRIEST \
				or laden and not (up and kind == HereticSim.KNIFE and not elite) \
				or keeper and not (up and not elite and not laden and map < Config.MAP_DUNGEON2) or held and not stunned:
			return false
		if not does:
			return true
		if kind == HereticSim.ROOT:
			return up and state != HereticSim.State.ATTACK and up_in > 0 and up_in <= roundi(Config.HERETIC_TRICKS[HereticSim.ROOT]["sink"] as float)
		return state == HereticSim.State.ATTACK and kind in [HereticSim.FIREBOMB, HereticSim.FLAGELLANT, HereticSim.PRIEST]


## M4b: one map's enemies and its shrine at a host tick.
class EnemyBatch:
	extends RefCounted
	var ok: bool = false
	var tick: int = 0
	var map: int = Config.MAP_SURFACE
	var shrine_hp: int = 0
	var enemies: Array[EnemyState] = []
	## M12c: the boss block (null: the batch has none).
	var boss: BossState = null


## M12c: the boss as the host sends it (BossSim's drawn part; NetProtocol.boss_of).
class BossState:
	extends RefCounted
	var pos: Vector2 = Vector2.ZERO
	var facing: int = RigData.Dir.SOUTH
	var walking: bool = false
	var state: int = BossSim.State.SLEEP
	var attack: int = BossSim.Attack.NONE
	var phase: int = 1
	## Host tick the state started (low 16 bits; 0 for the untimed ones, NetProtocol.boss_timed).
	var since: int = 0
	var hp: int = 1
	var hp_max: int = 1
	var flash: int = 0
	var stunned: bool = false
	var slowed: bool = false
	var taunted: bool = false
	var poisoned: bool = false
	var exposed: bool = false
	## 2-4c: the saint's last blow was halved by a pool (BOSS_MARK_WARDED; the ward ring shows).
	var warded: bool = false

	func marks() -> int:
		return (NetProtocol.BOSS_MARK_STUNNED if stunned else 0) | (NetProtocol.BOSS_MARK_SLOWED if slowed else 0) \
			| (NetProtocol.BOSS_MARK_TAUNTED if taunted else 0) | (NetProtocol.BOSS_MARK_POISONED if poisoned else 0) \
			| (NetProtocol.BOSS_MARK_EXPOSED if exposed else 0)

	func same_as(o: BossState) -> bool:
		return o != null and pos == o.pos and facing == o.facing and walking == o.walking and state == o.state and attack == o.attack \
			and phase == o.phase and since == o.since and hp == o.hp and hp_max == o.hp_max and flash == o.flash and marks() == o.marks() \
			and warded == o.warded

	func describe() -> String:
		return "%s%s hp=%d/%d phase=%d at %.1f,%.1f" % [BossSim.STATE_NAMES[state], "/" + BossSim.ATTACK_NAMES[attack] if attack != 0 else "",
			hp, hp_max, phase, pos.x, pos.y]


## M12c: the world message (the world's progress, absolute; format-29: the collection has its own, RowsState).
class WorldState:
	extends RefCounted
	var ok: bool = false
	var tier: int = 0
	## The leader. 2-4a: and the saint.
	var defeated: bool = false
	var saint_defeated: bool = false
	## format-29: the third dungeon's boss; which bosses were called back and are not killed since (bit i: WorldProgress.BOSS_LEADER,
	## BOSS_SAINT, BOSS_THIRD), and the classes that paid for each one's call (WorldProgress.paid).
	var third_defeated: bool = false
	var called: int = 0
	var paid: PackedInt32Array = [0, 0, 0]
	## Where the relics the altar still wants are (WorldProgress.relic_at).
	var relics: int = 0
	## 2-4a: the surface's clock (DayClock.ticks) at host tick `tick`; pinned: it stands still there (--time).
	var tick: int = 0
	var clock: int = 0
	var pinned: bool = false
	## format-29 (WorldProgress): the day it is, the altar's tier at its start, the villagers served on it (bit i = VillagerTalk.IDS[i]).
	var day: int = 1
	var day_tier: int = 0
	var served: int = 0
	## format-29: the money the merchant bought today, a number a lane (Config.SHOP_LANES' order; whatever is past its end: none), the
	## favours each villager has had (VillagerTalk.IDS' order; whoever is past its end has had none), the pilgrim road (WorldProgress.road).
	var bought: PackedInt32Array = PackedInt32Array()
	var tales: PackedByteArray = PackedByteArray()
	var road: int = 0
	## When this night's pilgrim set out (the day's tick, 0: he does not come).
	var set_out: int = 0
	## The day's evening of lamps (LampEvening.word; 0: none).
	var lamps: int = 0
	## The hare lives in the village (LostHare).
	var hare: bool = false
	## The villagers go out to the lamps (LampHelp).
	var help: bool = false

	## How many favours villager `i` of VillagerTalk.IDS has had; past the last of them the bell tower's number (Belfry.number).
	func tale_at(i: int) -> int:
		return tales[i] if i >= 0 and i < tales.size() else 0

	## format-29: whether boss `boss` (WorldProgress.BOSS_*) lies called back.
	func called_at(boss: int) -> bool:
		return boss >= 0 and boss < WorldProgress.BOSSES and (called & (1 << boss)) != 0


## M4b: a shot let go (SPAWN) or stopped (END). M6b: a potion thrown (THROW) or broken (SPLASH). M9c: the skills' events (a skill's
## shot, a burst, a strike, a zone and its early end, a ward; see the file comment).
class ShotEvent:
	extends RefCounted
	enum Kind { SPAWN, END, THROW, SPLASH, SKILL_SHOT, BURST, STRIKE, ZONE, ZONE_END, WARD, BOSS_ATTACK, BOSS_STOP, BOLT, BOLT_END, CIRCLE,
		PILLAR, FOE_BOLT, FOE_BOLT_END, FOE_BOMB, FOE_BOMB_END, GROUND, GROUND_END, ASH_SHRINE, RISE, CAST, CAST_MARK, NEAR_MISS, FIGHT, NOTE }
	var kind: int = Kind.SPAWN
	var id: int = 0
	## SPAWN: the weapon item, the shooter's slot (255 = none), the aim code. THROW / SPLASH: the potion item;
	## THROW: the thrower's slot. A torch's THROW (TorchThrow.event_of): `target` is a point of the tile it goes to, `id` 0; no SPLASH follows, but the
	## tile's own edit.
	var item: StringName = &""
	var owner: int = 255
	var aim: int = 0
	## The host tick it was let go / stopped, where (the body point it flies at), why it stopped (END: SHOT_STOPS,
	## SPLASH: FLASK_STOPS). THROW: `pos` = where it left the hand, `target` = where it lands at most.
	var tick: int = 0
	var pos: Vector2 = Vector2.ZERO
	var why: int = 0
	var target: Vector2 = Vector2.ZERO
	## M9c (the skill events): SKILL_SHOT's skill is `item`; BURST / STRIKE / ZONE: `sub` (Arena.BurstKind / StrikeKind /
	## ZoneKind), `follow` (the slot it follows, NO_SLOT = it stays), `radius` (whole px), a burst's arc (`aim`, `arc_deg`), a
	## strike's delay / a zone's duration / a ward's ticks (`ticks`); WARD: `slots` (bit per player slot), `pct`.
	var sub: int = 0
	var follow: int = 255
	var radius: float = 0.0
	var arc_deg: float = 360.0
	var ticks: int = 0
	var slots: int = 0
	var pct: int = 0
	## M12c (the boss events): BOSS_ATTACK: `sub` the attack, `face` its facing, `pos` where it stands, `angle` its direction, `base` a
	## volley's middle angle, `count` its bolts; BOSS_STOP: `flags` (BOSS_STOP_*); BOLT: `angle`; BOLT_END: `why` (BOLT_STOPS); CIRCLE:
	## `radius`, `ticks` its telegraph; PILLAR: `id` the pillar's index, `hits`, `falling` (dust ticks left, -1 = none), `flags` (PILLAR_*).
	## The angles are the wire's (NetProtocol.wire_angle) once decoded. 2-4c: `sub` a BossSim.Attack of either boss (the wire sends its place in
	## its map's list); a cross's `count` its set (BOSS_CROSS_PLUS, BOSS_CROSS_X). RISE: `pos` where the root comes out.
	var face: int = 0
	var angle: float = 0.0
	var base: float = 0.0
	var count: int = 0
	var hits: int = 0
	var falling: int = -1
	var flags: int = 0
	## 2-4a (the heretics' events): FOE_BOLT: `sub` (FoeShot), `pos`, `angle`; FOE_BOLT_END: `pos`, `why` (FOE_BOLT_STOPS); FOE_BOMB: `pos`,
	## `target`; FOE_BOMB_END: `pos`, `why` (FOE_BOMB_STOPS); GROUND: `sub` (Ground), `pos` (feet level), `radius`, `ticks` it lasts; GROUND_END:
	## only the id; ASH_SHRINE: `cell` its tile, `hp` left (no id).
	var cell: Vector2i = Vector2i.ZERO
	var hp: int = 0
	## v29: CAST: `item` the choice skill, `pos` where its caster stood, `angle` its way, where it comes down in order and, a star each, on whom
	## (CastFoe, id). CAST_MARK: `sub` (CastFoe) and `id` of the foe `owner` hit. NOTE: `sub` which (Note, or one unknown), `id` its map, `cell`, `count`.
	var spots: PackedVector2Array = PackedVector2Array()
	var foes: Array[Vector2i] = []
	## v29: BURST: `flags` (BURST_*). FIGHT: `sub` the boss, `flags` (FIGHT_*), `count` the most players there, `ticks`, his numbers by Did.
	var row: PackedInt32Array = PackedInt32Array()

	## 2-4a: "foe_bolt" ... "ash_shrine" (FOE_EVENT_NAMES) for a heretics' event, "" for the others.
	func foe_name() -> String:
		return NetProtocol.FOE_EVENT_NAMES[kind - Kind.FOE_BOLT] if NetProtocol.is_foe_event(kind) else ""

	func same_as(o: ShotEvent) -> bool:
		return o != null and kind == o.kind and id == o.id and item == o.item and owner == o.owner and aim == o.aim \
			and tick == o.tick and pos == o.pos and why == o.why and target == o.target and sub == o.sub \
			and follow == o.follow and radius == o.radius and arc_deg == o.arc_deg and ticks == o.ticks and slots == o.slots \
			and pct == o.pct and face == o.face and NetProtocol.angle_code(angle) == NetProtocol.angle_code(o.angle) \
			and NetProtocol.angle_code(base) == NetProtocol.angle_code(o.base) and count == o.count and hits == o.hits \
			and falling == o.falling and flags == o.flags and cell == o.cell and hp == o.hp and spots == o.spots and foes == o.foes and row == o.row


class ShotEvents:
	extends RefCounted
	var ok: bool = false
	var map: int = Config.MAP_SURFACE
	var events: Array[ShotEvent] = []
	var strange: int = 0  ## events of an item that is none of their kind's (a later build's): each is left out alone, the others count


## M10b: one event of the prayer message (see the class comment; the fields a kind does not carry stay as they are).
class PrayerEvent:
	extends RefCounted
	enum Kind { START, JOIN, LEAVE, STOP, TURN, RESULT, END, MEDITATE, MEDITATED, BROKEN, ZEAL, FOOD }
	var kind: int = Kind.START
	## The host's prayer clock it happened at.
	var tick: int = 0
	## The player it is about (a session slot): the cleric (START), who joined, left, owns the turn, meditates, has the zeal.
	var slot: int = 0
	## START: the prayer's number (low byte).
	var number: int = 0
	## START, JOIN, MEDITATE: the way the player faces while praying (RigData.Dir: toward the altar).
	var face: int = 0
	## LEAVE / BROKEN: Prayer.LEAVE_WHYS; STOP: Prayer.STOP_WHYS; RESULT: Prayer.ANSWER_WHYS (code).
	var why: int = 0
	## TURN / RESULT: the turn (= its lamp); TURN: the direction (Prayer.Dir).
	var turn: int = 0
	var dir: int = 0
	## END: lamps lit, participants, the zeal % given and the faith spent (0 and 0: nothing given).
	var lit: int = 0
	var participants: int = 0
	var pct: int = 0
	var faith: int = 0
	## ZEAL: the zeal % (pct) and its ticks left at `tick` (0 / 0: it ended early); M10-fix: a prayer's zeal (true) or only a
	## meditation's (SkillState.zeal_from_prayer: whose zeal blocks a new prayer, kept should a client go on alone).
	## format-29: FOOD: its ticks left at `tick` too (FOOD_TICKS_MAX the most).
	var ticks: int = 0
	var prayer_zeal: bool = false
	## format-29: FOOD: the food `slot` has eaten, its number in the foods' table (Meal.DISHES, from 1; any 1..255 is carried as it is); 0 = its
	## effect ended (then `ticks` is 0 too).
	var food: int = 0

	func describe() -> String:
		return "%s tick=%d slot=%d n=%d face=%d why=%d turn=%d dir=%d lit=%d par=%d pct=%d faith=%d ticks=%d%s%s" % [
			NetProtocol.PRAYER_KIND_NAMES[kind] if kind >= 0 and kind < NetProtocol.PRAYER_KIND_NAMES.size() else "?", tick, slot,
			number, face, why, turn, dir, lit, participants, pct, faith, ticks,
			(" from=%s" % ("prayer" if prayer_zeal else "meditation")) if kind == Kind.ZEAL and pct > 0 else "",
			(" food=%d" % food) if kind == Kind.FOOD else ""]


## M10b: a decoded prayer message (ok = false when malformed).
class PrayerEvents:
	extends RefCounted
	var ok: bool = false
	var events: Array[PrayerEvent] = []


## M11c: one creature as the host sends it (CreatureSim's drawn part). `holder` = the slot of the archer whose snare holds it (NO_SLOT =
## nobody).
class CreatureState:
	extends RefCounted
	var id: int = 0
	var kind: StringName = &""
	var pos: Vector2 = Vector2.ZERO
	var facing: int = RigData.Dir.SOUTH
	var walking: bool = false
	var state: int = CreatureSim.State.IDLE
	var hp: int = 0
	var flash: int = 0
	var poisoned: bool = false
	var stunned: bool = false
	var slowed: bool = false
	var refused: bool = false
	var holder: int = NetProtocol.NO_SLOT

	func same_as(o: CreatureState) -> bool:
		return o != null and id == o.id and kind == o.kind and pos == o.pos and facing == o.facing and walking == o.walking \
			and state == o.state and hp == o.hp and flash == o.flash and poisoned == o.poisoned and stunned == o.stunned \
			and slowed == o.slowed and refused == o.refused and holder == o.holder


## M11c: the creatures one client can see at a host tick.
class CreatureBatch:
	extends RefCounted
	var ok: bool = false
	var tick: int = 0
	var creatures: Array[CreatureState] = []


## M11c: the world's collection as the host has it (a snapshot's block). format-29: the registered rows as Collection.bits() gives them, every
## row's count (Collection.ROWS of them), every class's chosen skill (Collection.CLASSES of them).
class CollectionState:
	extends RefCounted
	var ok: bool = false
	var bits: PackedByteArray = Collection.no_bits()
	var kills: int = 0
	var counts: PackedInt32Array = []
	var chosen: PackedByteArray = []


## format-29: a collection message: the kills and every class's chosen skill, and the rows it names (`rows[k]` the row's number, `registered[k]`
## 1 / 0, `counts[k]` its count), which Collection.take_rows takes.
class RowsState:
	extends RefCounted
	var ok: bool = false
	var kills: int = 0
	var chosen: PackedByteArray = []
	var rows: PackedInt32Array = []
	var registered: PackedByteArray = []
	var counts: PackedInt32Array = []


## M10b: PrayerEvent.Kind's names (logs, results).
const PRAYER_KIND_NAMES: PackedStringArray = ["start", "join", "leave", "stop", "turn", "result", "end", "meditate", "meditated",
	"broken", "zeal", "food"]


## M9c: a player's own skill state as the host sends it to that player (the skills message): the host tick, its SkillState then
## (the meter, the cooldowns, the meter's rhythms; no ward: wards are events, no refusal mark: the client's own) and how the
## host has it moving and up then (the client's copy runs on with those, SkillState.tick).
class SkillsState:
	extends RefCounted
	var ok: bool = false
	var tick: int = 0
	var state: SkillState = SkillState.new()
	var moving: bool = false
	var alive: bool = true


# --- frame codes -----------------------------------------------------------------------------

static func frame_code(dir: Vector2i, look: int = -1, dash: bool = false, interact: bool = false, strolls: bool = false) -> int:
	if strolls and not dash and not interact and dir != Vector2i.ZERO:
		var way: int = dir_code(dir)
		return STROLL_CODE + STROLL_WAYS * (clampi(look, -1, 3) + 1) + (way if way < DIR_CODES / 2 else way - 1)  # without the one that stands
	return (clampi(dir.x, -1, 1) + 1) + 3 * (clampi(dir.y, -1, 1) + 1) + DIR_CODES * (clampi(look, -1, 3) + 1) \
		+ (DASH_CODE if dash else 0) + (INTERACT_CODE if interact else 0)


## Frame for a code, or null for a code outside 0..CODE_COUNT - 1.
static func frame_from_code(code: int, seq: int) -> InputFrame:
	if code < 0 or code >= CODE_COUNT:
		return null
	if code >= STROLL_CODE:
		var way: int = (code - STROLL_CODE) % STROLL_WAYS
		var walk: InputFrame = InputFrame.new(seq, dir_from_code(way if way < DIR_CODES / 2 else way + 1))
		walk.look = (code - STROLL_CODE) / STROLL_WAYS - 1
		walk.strolls = true
		return walk
	var d: int = code % DIR_CODES
	var f: InputFrame = InputFrame.new(seq, Vector2i(d % 3 - 1, d / 3 - 1))
	f.look = (code % LOOK_CODES) / DIR_CODES - 1
	f.dash = (code % INTERACT_CODE) >= DASH_CODE
	f.interact = code >= INTERACT_CODE
	return f


## Whether the host will see `f` walk: who sends it steps by that too, or the two would have him in two places.
static func told_strolls(f: InputFrame) -> bool:
	return f.strolls and f.dir != Vector2i.ZERO and not f.dash and not f.interact


## A direction (-1..1 per axis) as 0..8 (a frame code's direction part), and back.
static func dir_code(dir: Vector2i) -> int:
	return (clampi(dir.x, -1, 1) + 1) + 3 * (clampi(dir.y, -1, 1) + 1)


static func dir_from_code(code: int) -> Vector2i:
	return Vector2i(code % 3 - 1, code / 3 - 1)


## Whether requests of kind `op` carry a map (they aim at a tile of it; M6b: a throw, a craft at a station of it; M10b: the prayer
## at the surface's altar).
static func op_has_map(op: int) -> bool:
	return op == Op.USE or op == Op.PICKUP or op == Op.DROP or op == Op.TRAVEL or op == Op.THROW or op == Op.CRAFT \
		or op == Op.CHANNEL or op == Op.ALTAR_LIFT or op == Op.ALTAR_PLACE or op == Op.DEMOLISH or op == Op.DOOR \
		or op == Op.CHEST or op == Op.BUY or op == Op.SELL or op == Op.SKILL or op == Op.PRAY or op == Op.ANSWER \
		or op == Op.CAPTURE or op == Op.CHOOSE or op == Op.HAND or op == Op.STOW or op == Op.SUIT or op == Op.LAMP or op == Op.FILL


static func valid_map(map: int) -> bool:
	return map >= 0 and map < Config.MAP_COUNT


## M9c: a world point as the wire carries it (a THROW's and a SKILL's cursor): whole px, within s16.
static func wire_point(p: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi(p.x), -32768, 32767), clampi(roundi(p.y), -32768, 32767))


## M8 review: a SELL frame `f` names stack `seen` (what its sender shows in the slot: its item index and grade; an empty slot
## names SELL_SEEN_NONE, grade 0).
static func seen_in(f: InputFrame, seen: ItemStack) -> void:
	f.item_index = ItemDB.index_of(seen.id) if seen != null else SELL_SEEN_NONE
	f.grade = seen.grade if seen != null else 0


## M8 review: whether stack `st` is what SELL frame `f` names (seen_in): the same item and grade (an empty slot: nothing named).
static func shows(f: InputFrame, st: ItemStack) -> bool:
	if st == null:
		return f.item_index == SELL_SEEN_NONE
	return ItemDB.index_of(st.id) == f.item_index and st.grade == f.grade


static func class_index(class_id: String) -> int:
	return Config.CLASSES.find(class_id)


## Class id for an index, "" when out of range.
static func class_name_of(index: int) -> String:
	return Config.CLASSES[index] if index >= 0 and index < Config.CLASSES.size() else ""


# --- input -----------------------------------------------------------------------------------

## Consecutive frames (frames[i].seq = frames[0].seq + i), at most NET_MAX_FRAMES_PER_PACKET.
static func encode_inputs(frames: Array[InputFrame]) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	if frames.is_empty():
		return out
	out.resize(INPUT_HEADER + frames.size())
	out.encode_u32(0, frames[0].seq)
	out.encode_u8(4, frames.size())
	var ops: int = 0
	for i: int in frames.size():
		out.encode_u8(INPUT_HEADER + i, frame_code(frames[i].dir, frames[i].look, frames[i].dash, frames[i].interact, frames[i].strolls))
		if frames[i].op != Op.NONE:
			ops += 1
	if ops == 0:
		return out
	out.append(ops)
	for i: int in frames.size():
		var f: InputFrame = frames[i]
		if f.op == Op.NONE:
			continue
		var at: int = out.size()
		out.resize(at + 2 + OP_SIZES[f.op])
		out.encode_u8(at, i)
		out.encode_u8(at + 1, f.op)
		_put_op(out, at + 2, f)
	return out


static func _put_op(out: PackedByteArray, at: int, f: InputFrame) -> void:
	if op_has_map(f.op):
		out.encode_u8(at, f.map)
		at += 1
	match f.op:
		Op.USE:
			out.encode_u8(at, f.slot)
			out.encode_s16(at + 1, f.cell.x)
			out.encode_s16(at + 3, f.cell.y)
			out.encode_u8(at + 5, clampi(f.aim, 0, Combat.AIM_STEPS - 1))
		Op.PICKUP, Op.TRAVEL, Op.ALTAR_LIFT, Op.ALTAR_PLACE, Op.DOOR:
			out.encode_s16(at, f.cell.x)
			out.encode_s16(at + 2, f.cell.y)
		Op.DEMOLISH:
			out.encode_s16(at, f.cell.x)
			out.encode_s16(at + 2, f.cell.y)
			out.encode_u8(at + 4, clampi(f.piece, 0, 255))
		Op.SELECT:
			out.encode_u8(at, f.slot)
		Op.ARMOR:
			out.encode_u8(at, clampi(f.slot, 0, 255))
			out.encode_u8(at + 1, clampi(f.count, 0, 255))  # v29: its value
		Op.CHEST:
			out.encode_s16(at, f.cell.x)
			out.encode_s16(at + 2, f.cell.y)
			out.encode_u8(at + 4, (CHEST_TAKE_HALF if f.chest_half else CHEST_TAKE) if f.chest_take else (CHEST_STORE_HALF if f.chest_half else CHEST_STORE))
			out.encode_u8(at + 5, clampi(f.slot, 0, 255))
		Op.BUY:
			out.encode_s16(at, f.cell.x)
			out.encode_s16(at + 2, f.cell.y)
			out.encode_u8(at + 4, clampi(f.slot, 0, 255))
		Op.SELL:
			out.encode_s16(at, f.cell.x)
			out.encode_s16(at + 2, f.cell.y)
			out.encode_u8(at + 4, clampi(f.slot, 0, 255))
			out.encode_u8(at + 5, SELL_WHOLE if f.sell_all else SELL_ONE)
			out.encode_u8(at + 6, clampi(f.item_index, 0, 255))
			out.encode_u8(at + 7, clampi(f.grade, 0, 255))
		Op.DROP:
			out.encode_u8(at, f.slot)
			out.encode_u8(at + 1, f.count)
			out.encode_s16(at + 2, f.cell.x)
			out.encode_s16(at + 4, f.cell.y)
		Op.GIVE:
			out.encode_u8(at, f.item_index)
			out.encode_u8(at + 1, f.count)
			out.encode_u8(at + 2, f.grade)
		Op.THROW:
			# M9c (v11): the point is the cursor (the host works the landing out; v6-v10 sent the landing point).
			var tp: Vector2i = wire_point(f.cursor)
			out.encode_u8(at, f.slot)
			out.encode_s16(at + 1, f.cell.x)
			out.encode_s16(at + 3, f.cell.y)
			out.encode_u8(at + 5, clampi(f.aim, 0, Combat.AIM_STEPS - 1))
			out.encode_s16(at + 6, tp.x)
			out.encode_s16(at + 8, tp.y)
			out.encode_u8(at + 10, clampi(f.pick, 0, 255))  # M9 review
		Op.SKILL:
			var sp: Vector2i = wire_point(f.cursor)
			out.encode_u8(at, clampi(f.skill_slot, 0, 255))
			out.encode_u8(at + 1, clampi(f.slot, 0, 255))  # M9 review: the hotbar slot (key 2's class weapon)
			out.encode_s16(at + 2, f.cell.x)
			out.encode_s16(at + 4, f.cell.y)
			out.encode_u8(at + 6, clampi(f.aim, 0, Combat.AIM_STEPS - 1))
			out.encode_s16(at + 7, sp.x)
			out.encode_s16(at + 9, sp.y)
			out.encode_u8(at + 11, clampi(f.pick, 0, 255))  # M9 review: the ally the sender picked
		Op.CRAFT:
			out.encode_u16(at, clampi(f.recipe, 0, CRAFT_BLOW - 1) | (CRAFT_BLOW if f.blow else 0))  # v29: a u16
		Op.ANSWER:
			out.encode_u8(at, f.prayer_no & 0xFF)  # M10b
			out.encode_u8(at + 1, clampi(f.turn, 0, 255))
			out.encode_u8(at + 2, clampi(f.answer, 0, 255))
		Op.CAPTURE:
			out.encode_u8(at, f.slot)  # M11c
			out.encode_s16(at + 1, f.cell.x)
			out.encode_s16(at + 3, f.cell.y)
			out.encode_u8(at + 5, clampi(f.aim, 0, Combat.AIM_STEPS - 1))
			out.encode_u16(at + 6, f.capture_id & 0xFFFF)
		Op.CHOOSE:
			out.encode_u8(at, clampi(f.slot, 0, 255))  # v29: the choice
		Op.HAND:
			out.encode_u8(at, clampi(f.slot, 0, HAND_THING - 1) | (HAND_THING if f.thing else 0))  # v29: the villager
			out.encode_u8(at + 1, f.count & 0xFF)  # the day's low byte
		Op.SWAP:
			out.encode_u8(at, clampi(f.slot, 0, 255))  # v29: the bag's slot, then the hand's
			out.encode_u8(at + 1, clampi(f.count, 0, 255))
		Op.STOW:
			out.encode_s16(at, f.cell.x)
			out.encode_s16(at + 2, f.cell.y)
			out.encode_u16(at + 4, f.count & Storage.EVERY_SLOT)
		Op.SUIT:
			out.encode_s16(at, f.cell.x)
			out.encode_s16(at + 2, f.cell.y)
			out.encode_u8(at + 4, f.slot & 0xFF)
			out.encode_u32(at + 5, f.count & SUIT_SLOTS)
			out.encode_u8(at + 9, f.count >> SUIT_BARE_AT & 0xFF)
		Op.LAMP:
			out.encode_u8(at, clampi(f.slot, 0, 255))
		Op.FILL:
			out.encode_s16(at, f.cell.x)
			out.encode_s16(at + 2, f.cell.y)
			out.encode_u8(at + 4, clampi(f.slot, 0, NO_SLOT))
			out.encode_u8(at + 5, clampi(f.item_index, 0, 255))
			out.encode_u16(at + 6, clampi(f.count, 0, 0xFFFF))
		Op.AIM:
			out.encode_u8(at, clampi(f.aim, 0, Combat.AIM_STEPS - 1))


## The op's fields at `at` into `f`; false when a field is out of range (map, slots, item, grade).
static func _get_op(bytes: PackedByteArray, at: int, op: int, f: InputFrame) -> bool:
	f.op = op
	if op_has_map(op):
		f.map = bytes.decode_u8(at)
		at += 1
		if not valid_map(f.map):
			return false
	match op:
		Op.USE:
			f.slot = bytes.decode_u8(at)
			f.cell = Vector2i(bytes.decode_s16(at + 1), bytes.decode_s16(at + 3))
			f.aim = bytes.decode_u8(at + 5)
			return f.slot < Config.INVENTORY_SLOTS  # v29: past the hotbar a healing potion only, which is the host's to say (SessionHost.run_frame)
		Op.PICKUP, Op.TRAVEL, Op.ALTAR_LIFT, Op.ALTAR_PLACE, Op.DOOR:
			f.cell = Vector2i(bytes.decode_s16(at), bytes.decode_s16(at + 2))
			return true
		Op.DEMOLISH:
			f.cell = Vector2i(bytes.decode_s16(at), bytes.decode_s16(at + 2))
			f.piece = bytes.decode_u8(at + 4)
			return f.piece < Building.PIECE_CODES.size()
		Op.ARMOR:
			f.slot = bytes.decode_u8(at)
			f.count = bytes.decode_u8(at + 1)  # v29: any slot of the bag with value 0, a part to take off, the hat shown or hidden
			if f.slot == ARMOR_OFF:
				return f.count < Gear.PARTS.size()
			return f.count <= 1 if f.slot == ARMOR_HAT else f.slot < Config.INVENTORY_SLOTS and f.count == 0
		Op.CHEST:
			f.cell = Vector2i(bytes.decode_s16(at), bytes.decode_s16(at + 2))
			var move: int = bytes.decode_u8(at + 4)
			f.chest_take = move == CHEST_TAKE or move == CHEST_TAKE_HALF
			f.chest_half = move == CHEST_STORE_HALF or move == CHEST_TAKE_HALF
			f.slot = bytes.decode_u8(at + 5)
			if move < CHEST_STORE or move > CHEST_TAKE_HALF:
				return false
			return f.slot < (Config.CHEST_SLOTS if f.chest_take else Config.INVENTORY_SLOTS)
		Op.BUY:
			# M8b: an offer the shop has (one of it: no count on the wire).
			f.cell = Vector2i(bytes.decode_s16(at), bytes.decode_s16(at + 2))
			f.slot = bytes.decode_u8(at + 4)
			return f.slot < Shop.offers().size()
		Op.SELL:
			f.cell = Vector2i(bytes.decode_s16(at), bytes.decode_s16(at + 2))
			f.slot = bytes.decode_u8(at + 4)
			var whole: int = bytes.decode_u8(at + 5)
			f.sell_all = whole == SELL_WHOLE
			f.item_index = bytes.decode_u8(at + 6)
			f.grade = bytes.decode_u8(at + 7)
			return f.slot < Config.INVENTORY_SLOTS and (whole == SELL_ONE or whole == SELL_WHOLE) \
				and (f.item_index < ItemDB.count() or f.item_index == SELL_SEEN_NONE) and f.grade < ItemDB.GRADE_NAMES.size()
		Op.CHANNEL:
			f.channel = true  # M5c: what the sender asks for; the host decides it again (SessionHost.run_frame)
			return true
		Op.SELECT:
			f.slot = bytes.decode_u8(at)
			return f.slot < Config.HOTBAR_SLOTS
		Op.DROP:
			f.slot = bytes.decode_u8(at)
			f.count = bytes.decode_u8(at + 1)
			f.cell = Vector2i(bytes.decode_s16(at + 2), bytes.decode_s16(at + 4))
			return f.slot < Config.INVENTORY_SLOTS
		Op.GIVE:
			f.item_index = bytes.decode_u8(at)
			f.count = bytes.decode_u8(at + 1)
			f.grade = bytes.decode_u8(at + 2)
			return (f.item_index < ItemDB.count() or f.item_index == WorldItems.GIVE_KIT) and f.grade < ItemDB.GRADE_NAMES.size()
		Op.THROW:
			f.slot = bytes.decode_u8(at)
			f.cell = Vector2i(bytes.decode_s16(at + 1), bytes.decode_s16(at + 3))
			f.aim = bytes.decode_u8(at + 5)
			f.cursor = Vector2(bytes.decode_s16(at + 6), bytes.decode_s16(at + 8))
			f.throw_to = f.cursor  # M9c: until the host works the landing out (SessionHost._throw)
			f.pick = bytes.decode_u8(at + 10)
			return f.slot < Config.HOTBAR_SLOTS and slot_or_none(f.pick)
		Op.SKILL:
			f.skill_slot = bytes.decode_u8(at)
			f.slot = bytes.decode_u8(at + 1)
			f.cell = Vector2i(bytes.decode_s16(at + 2), bytes.decode_s16(at + 4))
			f.aim = bytes.decode_u8(at + 6)
			f.cursor = Vector2(bytes.decode_s16(at + 7), bytes.decode_s16(at + 9))
			f.pick = bytes.decode_u8(at + 11)
			return f.skill_slot < SkillState.SLOT_COUNT and f.slot < Config.HOTBAR_SLOTS and slot_or_none(f.pick)
		Op.CRAFT:
			f.recipe = bytes.decode_u16(at) & ~CRAFT_BLOW
			f.blow = bytes.decode_u16(at) & CRAFT_BLOW != 0
			return f.recipe < Crafting.recipe_count()
		Op.PRAY:
			return true  # M10b: the map only (the host runs the tap rule on its own state)
		Op.ANSWER:
			f.prayer_no = bytes.decode_u8(at)
			f.turn = bytes.decode_u8(at + 1)
			f.answer = bytes.decode_u8(at + 2)
			return f.turn < Config.PRAYER_TURNS and f.answer <= Prayer.WIRE_SEVERAL
		Op.CAPTURE:
			f.slot = bytes.decode_u8(at)
			f.cell = Vector2i(bytes.decode_s16(at + 1), bytes.decode_s16(at + 3))
			f.aim = bytes.decode_u8(at + 5)
			f.capture_id = bytes.decode_u16(at + 6)
			return f.slot < Config.HOTBAR_SLOTS and f.capture_id != 0  # ids count from 1; a stale one is the host's to refuse
		Op.LEAVE:
			return true  # M13 review: no fields
		Op.LAMP:
			f.slot = bytes.decode_u8(at)  # v29: whether it is still to be lit is the host's to say
			return f.slot < LampEvening.MOST
		Op.CHOOSE:
			f.slot = bytes.decode_u8(at)  # v29: whether the sender's class has that choice is the host's to say
			return f.slot <= Collection.CHOICE_MAX
		Op.HAND:
			f.slot = bytes.decode_u8(at) & ~HAND_THING  # v29: whether it is still that day is the host's to say
			f.thing = bytes.decode_u8(at) & HAND_THING != 0
			f.count = bytes.decode_u8(at + 1)
			return f.slot < VillagerTalk.IDS.size() * (1 if f.thing else 2)  # past the table: their shares of the bell tower
		Op.SWAP:
			f.slot = bytes.decode_u8(at)  # v29: a slot of the bag past the hotbar, and one of the hotbar
			f.count = bytes.decode_u8(at + 1)
			return f.slot >= Config.HOTBAR_SLOTS and f.slot < Config.INVENTORY_SLOTS and f.count < Config.HOTBAR_SLOTS
		Op.STOW:
			f.cell = Vector2i(bytes.decode_s16(at), bytes.decode_s16(at + 2))
			f.count = bytes.decode_u16(at + 4)
			return f.count != 0 and f.count >> (Config.INVENTORY_SLOTS - Config.HOTBAR_SLOTS) == 0
		Op.FILL:
			f.cell = Vector2i(bytes.decode_s16(at), bytes.decode_s16(at + 2))
			f.slot = bytes.decode_u8(at + 4)
			f.item_index = bytes.decode_u8(at + 5)
			f.count = bytes.decode_u16(at + 6)
			return (f.slot < Config.HOTBAR_SLOTS or f.slot == NO_SLOT) and f.item_index < ItemDB.count() and f.count >= 1 and f.count <= Loadout.MOST
		Op.AIM:
			f.aim = bytes.decode_u8(at)
			return true
		Op.SUIT:
			f.cell = Vector2i(bytes.decode_s16(at), bytes.decode_s16(at + 2))
			f.slot = bytes.decode_u8(at + 4)
			f.count = bytes.decode_u32(at + 5) | bytes.decode_u8(at + 9) << SUIT_BARE_AT
			return f.slot != 0 and f.slot >> Suit.places() == 0 and bytes.decode_u32(at + 5) <= SUIT_SLOTS and bytes.decode_u8(at + 9) >> Suit.places() == 0
	return false


static func decode_inputs(bytes: PackedByteArray) -> InputPacket:
	var p: InputPacket = InputPacket.new()
	if bytes.size() < INPUT_HEADER:
		return p
	var first: int = bytes.decode_u32(0)
	var count: int = bytes.decode_u8(4)
	if count < 1 or count > Config.NET_MAX_FRAMES_PER_PACKET or bytes.size() < INPUT_HEADER + count:
		return p
	var frames: Array[InputFrame] = []
	for i: int in count:
		frames.append(frame_from_code(bytes[INPUT_HEADER + i], first + i))
	var at: int = INPUT_HEADER + count
	if at < bytes.size():
		var ops: int = bytes.decode_u8(at)
		at += 1
		if ops < 1 or ops > count:
			return p
		var last_index: int = -1
		for k: int in ops:
			if at + 2 > bytes.size():
				return p
			var index: int = bytes.decode_u8(at)
			var op: int = bytes.decode_u8(at + 1)
			if index <= last_index or index >= count or op <= Op.NONE or op >= OP_SIZES.size() \
					or at + 2 + OP_SIZES[op] > bytes.size():
				return p
			last_index = index
			var target: InputFrame = frames[index] if frames[index] != null else InputFrame.new()
			if not _get_op(bytes, at + 2, op, target):
				return p
			at += 2 + OP_SIZES[op]
		if at != bytes.size():
			return p
	for f: InputFrame in frames:
		if f == null:
			p.bad_frames += 1
		else:
			p.frames.append(f)
	p.ok = true
	return p


# --- states ----------------------------------------------------------------------------------

static func encode_states(tick: int, states: Array[PlayerState]) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(STATE_HEADER)
	out.encode_u32(0, tick)
	out.encode_u8(4, states.size())
	for s: PlayerState in states:
		var at: int = out.size()
		out.resize(at + state_size(s))
		_put_state(out, at, s)
	return out


static func decode_states(bytes: PackedByteArray) -> StateBatch:
	var b: StateBatch = StateBatch.new()
	if bytes.size() < STATE_HEADER:
		return b
	var count: int = bytes.decode_u8(4)
	if count > Config.MAX_PLAYERS or bytes.size() < STATE_HEADER + STATE_SIZE * count:
		return b
	b.tick = bytes.decode_u32(0)
	var at: int = STATE_HEADER
	for i: int in count:
		var n: int = state_size_at(bytes, at)
		if n < 0:
			return b
		var s: PlayerState = _get_state(bytes, at)
		if s == null:
			return b
		b.states.append(s)
		at += n
	b.ok = at == bytes.size()
	return b


## M4b: a state's size on the wire (17 B, or 33 B with its vitals block; M6b: 40 B with its effects block).
static func state_size(s: PlayerState) -> int:
	return STATE_SIZE + vitals_size(s.vitals)


## M6b: the bytes vitals `v` take after a state: none at rest, the vitals block, plus the effects block while a
## buff or a poison runs.
static func vitals_size(v: Vitals) -> int:
	if v == null or v.at_rest():
		return 0
	return VITALS_SIZE + (EFFECTS_SIZE if v.has_effects() else 0)


## The size of the state at `at` from its flags byte (M6b: and its vitals block's life byte), or -1 when it
## does not fit in `bytes`.
static func state_size_at(bytes: PackedByteArray, at: int) -> int:
	if at < 0 or bytes.size() < at + STATE_SIZE:
		return -1
	var n: int = STATE_SIZE
	if (bytes.decode_u8(at + 9) & VITALS_FLAG) != 0:
		n += VITALS_SIZE
		if bytes.size() < at + n:
			return -1
		if (bytes.decode_u8(at + STATE_SIZE + 2) & EFFECTS_FLAG) != 0:
			n += EFFECTS_SIZE
	return n if bytes.size() >= at + n else -1


static func _put_state(out: PackedByteArray, at: int, s: PlayerState) -> void:
	var action: int = s.action if RigData.is_action(s.action) else 0
	var tick: int = clampi(s.action_tick, 0, STATE_TICK_MASK) | posmod(s.turn, 3) << STATE_TURN_AT if action != 0 else 0
	if action == 0 and s.channel > 0:
		action = CHANNEL_ACTION  # M5c: the channel rides in the action bits (it never runs with a body action)
		tick = clampi(s.channel, 1, 255)
	elif action == 0 and s.walking and s.strolls:
		tick = STATE_STROLLS
	elif action == Config.DRINK_ANIM and s.drinks:
		action = DRINK_ACTION
	var with_vitals: bool = s.vitals != null and not s.vitals.at_rest()
	out.encode_u8(at, s.slot)
	out.encode_float(at + 1, s.pos.x)
	out.encode_float(at + 5, s.pos.y)
	out.encode_u8(at + 9, (s.facing & 3) | (4 if s.walking else 0) | (action << 3) | (VITALS_FLAG if with_vitals else 0))
	out.encode_u32(at + 10, s.ack)
	out.encode_u8(at + 14, tick)
	out.encode_u8(at + 15, ItemDB.index_of(s.held) + 1 if not s.held.is_empty() else 0)
	out.encode_u8(at + 16, clampi(s.map, 0, STATE_MAP_MASK) | (CARRYING_FLAG if s.carrying else 0))  # v29: the carrier's flag rides here
	if with_vitals:
		put_vitals(out, at + STATE_SIZE, s.vitals)


## The state at `at` (its vitals block too: the caller checked the size with state_size_at), or null.
static func _get_state(bytes: PackedByteArray, at: int) -> PlayerState:
	var s: PlayerState = PlayerState.new()
	s.slot = bytes.decode_u8(at)
	s.pos = Vector2(bytes.decode_float(at + 1), bytes.decode_float(at + 5))
	var flags: int = bytes.decode_u8(at + 9)
	s.facing = flags & 3
	s.walking = (flags & 4) != 0
	var action: int = (flags >> 3) & 15
	if action == DRINK_ACTION:
		s.drinks = true
		action = Config.DRINK_ANIM
	s.ack = bytes.decode_u32(at + 10)
	var tick: int = bytes.decode_u8(at + 14)
	var held: int = bytes.decode_u8(at + 15)
	var map_byte: int = bytes.decode_u8(at + 16)
	s.map = map_byte & STATE_MAP_MASK
	if s.slot >= Config.MAX_PLAYERS or not (is_finite(s.pos.x) and is_finite(s.pos.y)) or not valid_map(s.map):
		return null
	if (map_byte & STATE_MAP_SPARE) != 0:
		return null  # v29: a spare bit is never set (nothing is dropped unread)
	if (flags & VITALS_FLAG) != 0:
		if state_size_at(bytes, at) < 0:
			return null
		s.vitals = get_vitals(bytes, at + STATE_SIZE)
		if s.vitals == null or s.vitals.at_rest():
			return null  # an at-rest block is never sent: one is malformed
	s.carrying = (map_byte & CARRYING_FLAG) != 0
	if action == CHANNEL_ACTION:
		# M5c: the purification channel (ticks 1 .. PURIFY_CHANNEL_TICKS - 1: it ends on the tick it reaches the time).
		if tick < 1 or tick >= Config.PURIFY_CHANNEL_TICKS:
			return null
		s.channel = tick
		action = 0
		tick = 0
	elif action == 0:
		s.strolls = tick == STATE_STROLLS and s.walking
		if tick != 0 and not s.strolls:
			return null
		tick = 0
	else:
		var turn: int = tick >> STATE_TURN_AT
		tick &= STATE_TICK_MASK
		if not RigData.is_action(action) or tick >= PlayerSim.action_ticks(action) or turn > 2:
			return null
		s.turn = turn if turn < 2 else -1
	if held == HELD_NEVER or held > ItemDB.count():
		return null  # v29: 255 is no item whatever the table holds
	s.action = action if action != 0 else -1
	s.action_tick = tick
	s.held = ItemDB.id_at(held - 1) if held > 0 else &""
	return s


# --- player info -----------------------------------------------------------------------------

static func encode_info(info: PlayerInfo) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(INFO_STATE_AT + state_size(info.state))
	out.encode_u8(0, info.class_index)
	out.encode_u8(1, info.look & 0xFF)  # 2-4a
	out.encode_u16(INFO_WORN_AT, info.worn & 0xFFFF)  # v29
	_put_state(out, INFO_STATE_AT, info.state)
	return out


## Info at `at`, or null when it does not fit or is out of range (2-4a: a look whose presets BodyColors does not have).
static func decode_info(bytes: PackedByteArray, at: int = 0) -> PlayerInfo:
	if at < 0 or bytes.size() < at + INFO_SIZE or state_size_at(bytes, at + INFO_STATE_AT) < 0:
		return null
	var info: PlayerInfo = PlayerInfo.new()
	info.class_index = bytes.decode_u8(at)
	info.look = bytes.decode_u8(at + 1)
	info.worn = bytes.decode_u16(at + INFO_WORN_AT)  # v29: any value (its bits are gear's to name)
	if class_name_of(info.class_index).is_empty() or not valid_look(info.look):
		return null
	var s: PlayerState = _get_state(bytes, at + INFO_STATE_AT)
	if s == null:
		return null
	info.state = s
	return info


## M4b: the size of the info at `at` (v29: 21, 37 or 44 B), or -1.
static func info_size_at(bytes: PackedByteArray, at: int) -> int:
	var n: int = state_size_at(bytes, at + INFO_STATE_AT)
	return INFO_STATE_AT + n if n > 0 else -1


# --- the look (2-4a) ---------------------------------------------------------------------------

## A body's colours as one byte: the hair preset in bits 0-3, the outfit preset in bits 4-7 (BodyColors.HAIR_PRESETS, OUTFIT_PRESETS; a preset
## they do not have = the nearest, as Character.set_colors takes it). 0 = the drawn colours.
static func look_code(hair: int, outfit: int) -> int:
	return BodyColors.hair_index(hair) | (BodyColors.outfit_index(outfit) << 4)


static func look_hair(look: int) -> int:
	return look & 0x0F


static func look_outfit(look: int) -> int:
	return (look >> 4) & 0x0F


static func valid_look(look: int) -> bool:
	return look >= 0 and look <= 0xFF and look_hair(look) < BodyColors.HAIR_PRESETS.size() and look_outfit(look) < BodyColors.OUTFIT_PRESETS.size()


## The style message: a joiner's look, just before its hello.
static func encode_style(look: int) -> PackedByteArray:
	return PackedByteArray([look & 0xFF])


## The look of a style message (0, the drawn colours, when it does not read: never a refusal).
static func decode_style(bytes: PackedByteArray) -> int:
	return bytes[0] if bytes.size() == STYLE_SIZE and valid_look(bytes[0]) else 0


# --- the room's names, the death bag (v21) ----------------------------------------------------------------------------------------

## A character's name as the wire carries it (SaveStore's rule: a-z 0-9 _ - and, R83 (v24), Hangul syllables, at most Config.SAVE_NAME_MAX
## characters; "" = none): u8 length + its UTF-8 bytes (a syllable is three).
static func _append_name(out: PackedByteArray, name: String) -> void:
	var raw: PackedByteArray = name_bytes(name)
	out.append(raw.size())
	out.append_array(raw)


## R83: the UTF-8 bytes of a name the wire may carry (none when it may not).
static func name_bytes(name: String) -> PackedByteArray:
	return name.to_utf8_buffer() if valid_name(name) else PackedByteArray()


## A name the wire may carry: empty (none) or a save's name as SaveStore writes it (lowercase).
static func valid_name(name: String) -> bool:
	return name.is_empty() or (SaveStore.name_refusal(name).is_empty() and name == name.to_lower())


## [name, bytes read] of a name at `at` (["", -1] when it does not read).
static func _read_name(bytes: PackedByteArray, at: int) -> Array:
	if at >= bytes.size():
		return ["", -1]
	var n: int = bytes[at]
	if n > NAME_MAX_BYTES or at + 1 + n > bytes.size():
		return ["", -1]
	var name: String = SaveStore.name_from_utf8(bytes.slice(at + 1, at + 1 + n))
	if n > 0 and name.is_empty() or not valid_name(name):
		return ["", -1]
	return [name, 1 + n]


## R83: the most bytes a name takes on the wire (every character a Hangul syllable).
const NAME_MAX_BYTES: int = 3 * Config.SAVE_NAME_MAX


## The names of deeds a character may go by (Vow.known), as the sign and the roster carry them: the place here + 1 (0 = none). A new one goes at the end.
const DEEDS: Array[StringName] = [&"few_wounds", &"stepped_aside", &"short_night", &"dry_flask", &"remembers_iron", &"unburied", &"worn_in", &"unchanging",
	&"empty_handed", &"unstopped", &"first_ambush", &"first_chapel", &"first_leader", &"first_procession", &"first_shrines"]
## Bit 7 of that byte: it was gained just now, and not chosen or brought along.
const DEED_NEW: int = 0x80


static func deed_byte(id: StringName, fresh: bool = false) -> int:
	var at: int = DEEDS.find(id)
	return 0 if at < 0 else (at + 1) | (DEED_NEW if fresh else 0)


## The name of deeds of byte `b` (&"" = none, or one this build does not know).
static func deed_of(b: int) -> StringName:
	var at: int = (b & ~DEED_NEW) - 1
	return DEEDS[at] if at >= 0 and at < DEEDS.size() else &""


static func deed_is_new(b: int) -> bool:
	return b >= DEED_NEW and not deed_of(b).is_empty()


## The sign message: a joiner's character name, just before its hello, and by what name of deeds it goes (deed_byte).
static func encode_sign(name: String, deed: int = 0) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	_append_name(out, name)
	out.append(deed)
	return out


## The name of a sign message ("" when it does not read, or none: never a refusal).
static func decode_sign(bytes: PackedByteArray) -> String:
	var r: Array = _read_name(bytes, 0)
	var used: int = r[1]
	return r[0] if used >= 0 and used + 1 == bytes.size() else ""


## The deed_byte of a sign message (-1 when it does not read).
static func sign_deed(bytes: PackedByteArray) -> int:
	var used: int = _read_name(bytes, 0)[1]
	return bytes[used] if used >= 0 and used + 1 == bytes.size() else -1


## The roster message: every player's name by slot ("" = none), and the name of deeds it goes by; those of `fresh` gained theirs just now.
static func encode_roster(names: Dictionary[int, String], deeds: Dictionary[int, StringName] = {}, fresh: Array[int] = []) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	var slots: Array[int] = []
	slots.assign(names.keys())
	slots.sort()
	out.append(slots.size())
	for slot: int in slots:
		out.append(slot)
		_append_name(out, names[slot])
		var deed: StringName = deeds.get(slot, &"")
		out.append(deed_byte(deed, fresh.has(slot)))
	return out


class RosterMsg:
	extends RefCounted
	var ok: bool = false
	var names: Dictionary[int, String] = {}
	var deeds: Dictionary[int, StringName] = {}
	var fresh: Array[int] = []


## Every slot in range (Config.MAX_PLAYERS), once, every name readable, no byte left over. A name of deeds this build does not know is none.
static func decode_roster(bytes: PackedByteArray) -> RosterMsg:
	var m: RosterMsg = RosterMsg.new()
	if bytes.is_empty() or bytes[0] > Config.MAX_PLAYERS:
		return m
	var at: int = 1
	for i: int in bytes[0]:
		if at >= bytes.size():
			return m
		var slot: int = bytes[at]
		if slot >= Config.MAX_PLAYERS or m.names.has(slot):
			return m
		var r: Array = _read_name(bytes, at + 1)
		var used: int = r[1]
		if used < 0 or at + 1 + used >= bytes.size():
			return m
		m.names[slot] = r[0]
		var deed: int = bytes[at + 1 + used]
		m.deeds[slot] = deed_of(deed)
		if deed_is_new(deed):
			m.fresh.append(slot)
		at += 2 + used
	m.ok = at == bytes.size()
	return m


## The stash message: where its owner's death bag fell (map -1 = none fell).
static func encode_stash(map: int, cell: Vector2i) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(STASH_SIZE)
	out[0] = STASH_NONE if map < 0 else map
	out.encode_u16(1, maxi(cell.x, 0) if map >= 0 else 0)
	out.encode_u16(3, maxi(cell.y, 0) if map >= 0 else 0)
	return out


class StashMsg:
	extends RefCounted
	var ok: bool = false
	var map: int = -1
	var cell: Vector2i = Vector2i.ZERO


## The map a valid one (or none), the tile inside that map's size (R112: `dungeons`: the world's).
static func decode_stash(bytes: PackedByteArray, dungeons: DungeonSet = DungeonSet.OLD) -> StashMsg:
	var m: StashMsg = StashMsg.new()
	if bytes.size() != STASH_SIZE:
		return m
	var map: int = bytes[0]
	var cell: Vector2i = Vector2i(bytes.decode_u16(1), bytes.decode_u16(3))
	if map == STASH_NONE:
		m.ok = cell == Vector2i.ZERO
		return m
	if map >= Config.MAP_COUNT:
		return m
	var size: Vector2i = Config.MAP_SIZE if map == Config.MAP_SURFACE else dungeons.sizes[map]
	if cell.x >= size.x or cell.y >= size.y:
		return m
	m.map = map
	m.cell = cell
	m.ok = true
	return m


# --- hello / refused -------------------------------------------------------------------------

static func encode_hello(p_class_index: int, version: int = VERSION) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(HELLO_SIZE)
	out.encode_u16(0, version)
	out.encode_u8(2, p_class_index)
	return out


static func decode_hello(bytes: PackedByteArray) -> Hello:
	var h: Hello = Hello.new()
	if bytes.size() != HELLO_SIZE:
		return h
	h.version = bytes.decode_u16(0)
	h.class_index = bytes.decode_u8(2)
	h.ok = true
	return h


## M13b: a CLASS_TAKEN refusal carries the classes held (`taken`, class ids), a CHARACTER one its reason (`why`, cut to
## Config.NET_REFUSAL_WHY_MAX ASCII characters); the others are the one byte they always were.
static func encode_refusal(reason: Refusal, taken: PackedStringArray = [], why: String = "") -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray([int(reason)])
	if reason == Refusal.CLASS_TAKEN:
		var bits: int = 0
		for c: String in taken:
			var i: int = class_index(c)
			if i >= 0 and i < 16:
				bits |= 1 << i
		out.resize(3)
		out.encode_u16(1, bits)
	elif reason == Refusal.CHARACTER:
		var raw: PackedByteArray = _ascii_bytes(why, Config.NET_REFUSAL_WHY_MAX)
		out.append(raw.size())
		out.append_array(raw)
	return out


## Refusal name, "bad_refusal" for a malformed payload.
static func decode_refusal(bytes: PackedByteArray) -> String:
	return decode_refusal_msg(bytes).name


## M13b: the refusal with what it carries (RefusalMsg), or ok = false / name "bad_refusal" for a malformed payload (a size that is not
## its reason's, a class bit past the classes, a reason text that is no printable ASCII).
static func decode_refusal_msg(bytes: PackedByteArray) -> RefusalMsg:
	var r: RefusalMsg = RefusalMsg.new()
	if bytes.is_empty() or bytes[0] >= REFUSAL_NAMES.size():
		return r
	var reason: int = bytes[0]
	if reason == Refusal.CLASS_TAKEN:
		if bytes.size() != 3:
			return r
		var bits: int = bytes.decode_u16(1)
		if bits >> Config.CLASSES.size() != 0:
			return r
		for i: int in Config.CLASSES.size():
			if bits & (1 << i):
				r.taken.append(Config.CLASSES[i])
	elif reason == Refusal.CHARACTER:
		if bytes.size() < 2 or bytes.size() != 2 + bytes[1] or bytes[1] > Config.NET_REFUSAL_WHY_MAX:
			return r
		var raw: PackedByteArray = bytes.slice(2)
		for b: int in raw:
			if b < 0x20 or b > 0x7e:
				return r
		r.why = raw.get_string_from_ascii()
	elif bytes.size() != 1:
		return r
	r.name = REFUSAL_NAMES[reason]
	r.ok = true
	return r


## `text` as printable ASCII bytes (others become '?'), at most `max_bytes`.
static func _ascii_bytes(text: String, max_bytes: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	for i: int in mini(text.length(), max_bytes):
		var c: int = text.unicode_at(i)
		out.append(c if c >= 0x20 and c <= 0x7e else 0x3f)
	return out


# --- sheet (M13b: a joiner's character) ------------------------------------------------------

## The seen bits' byte count: one bit per item of ItemDB.
static func seen_bytes() -> int:
	return ceili(ItemDB.count() / 8.0)


## Appends u8 seen_bytes() + the bits of `seen` (item ids; unknown ones are left out).
static func write_seen(out: PackedByteArray, seen: Array[StringName]) -> void:
	var n: int = seen_bytes()
	var bits: PackedByteArray = PackedByteArray()
	bits.resize(n)
	for id: StringName in seen:
		var i: int = ItemDB.index_of(id)
		if i >= 0 and i < n * 8:
			bits[i >> 3] = bits[i >> 3] | (1 << (i & 7))
	out.append(n)
	out.append_array(bits)


## The seen bits at `at`: [ids (Array[StringName]), size in bytes], or [null, -1] when malformed (a byte count other than seen_bytes(), a
## bit past the items, too few bytes).
static func read_seen(bytes: PackedByteArray, at: int) -> Array:
	var n: int = seen_bytes()
	if at < 0 or bytes.size() < at + 1 or bytes[at] != n or bytes.size() < at + 1 + n:
		return [null, -1]
	var ids: Array[StringName] = []
	for i: int in n * 8:
		if bytes[at + 1 + (i >> 3)] & (1 << (i & 7)):
			if i >= ItemDB.count():
				return [null, -1]
			ids.append(ItemDB.id_at(i))
	return [ids, 1 + n]


## The sheet of character `c` (its class, slots, selection, armour, what it has seen, its name).
static func encode_sheet(c: CharacterSave.Sheet, version: int = VERSION) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(5)
	out.encode_u16(0, version)  # R82 (v23): the saved HP comes last, after the name
	out.encode_u8(2, maxi(class_index(c.class_id), 0))
	out.encode_u8(3, clampi(c.selected, 0, Config.HOTBAR_SLOTS - 1))
	out.encode_u8(4, Config.INVENTORY_SLOTS)
	for i: int in Config.INVENTORY_SLOTS:
		write_slot(out, c.stacks[i] if i < c.stacks.size() else null)
	write_worn(out, c.armor, c.worn, c.hide_hat)  # v29: six parts and the flags where the armour slot was
	for kind: StringName in Talents.KINDS:
		var n: int = c.talents.felled.get(kind, 0)
		out.append(clampi(n, 0, 255))  # v29: what the host opens its talents by
	write_seen(out, c.seen)
	var name: PackedByteArray = name_bytes(c.name)  # R83 (v24): UTF-8, a Hangul syllable three bytes
	out.append(name.size())
	out.append_array(name)
	out.append(clampi(c.hp, 1, Config.PLAYER_HP_MAX))  # R82 (p2-base-q2)
	return out


## The sheet in `bytes` (SheetMsg), or ok = false with `why`: its size, its version (`version` is set whenever two bytes came, so the host
## can tell), the class index, the selection, the slot count, every slot as the file reader checks it (a known item, a count its stack
## allows, a grade it can have, durability up to full; an empty slot with nothing else set), the armour slot (armour only), the elites felled,
## the seen bits, the name (a save's name: SaveStore.name_refusal) and no byte left over.
static func decode_sheet(bytes: PackedByteArray) -> SheetMsg:
	var m: SheetMsg = SheetMsg.new()
	if bytes.size() > Config.NET_SHEET_MAX_BYTES:
		m.why = "%d bytes, at most %d" % [bytes.size(), Config.NET_SHEET_MAX_BYTES]
		return m
	if bytes.size() < 2:
		m.why = "%d bytes: cut short" % bytes.size()
		return m
	m.version = bytes.decode_u16(0)
	if m.version != VERSION:
		m.why = "version %d, this host reads %d" % [m.version, VERSION]
		return m
	if bytes.size() < 5:
		m.why = "%d bytes: cut short" % bytes.size()
		return m
	m.class_index = bytes.decode_u8(2)
	if class_name_of(m.class_index).is_empty():
		m.why = "class index %d (there are %d classes)" % [m.class_index, Config.CLASSES.size()]
		return m
	m.selected = bytes.decode_u8(3)
	if m.selected >= Config.HOTBAR_SLOTS:
		m.why = "selected slot %d, at most %d" % [m.selected + 1, Config.HOTBAR_SLOTS]
		return m
	var slots: int = bytes.decode_u8(4)
	if slots != Config.INVENTORY_SLOTS:
		m.why = "%d slots, not %d" % [slots, Config.INVENTORY_SLOTS]
		return m
	var at: int = 5
	for i: int in slots:
		var got: Array = read_slot(bytes, at)
		var n: int = got[1]
		if n < 0:
			m.why = "slot %d: %s" % [i + 1, slot_refusal(bytes, at)]
			return m
		var st: ItemStack = got[0]
		at += n
		m.stacks.append(st)
	var worn_got: Array = read_worn(bytes, at)  # v29
	var worn_n: int = worn_got[2]
	if worn_n < 0:
		m.why = worn_got[3]
		return m
	var pieces: Array[ItemStack] = worn_got[0]
	m.armor = pieces[0]
	m.worn = pieces.slice(1)
	m.hide_hat = worn_got[1]
	at += worn_n
	if bytes.size() < at + Talents.KINDS.size():
		m.why = "the elites felled are cut short"
		return m
	for kind: StringName in Talents.KINDS:
		if bytes[at] > 0:
			m.felled[kind] = bytes[at]
		at += 1
	var seen_got: Array = read_seen(bytes, at)
	var seen_n: int = seen_got[1]
	if seen_n < 0:
		m.why = "the seen items are malformed"
		return m
	var seen_ids: Array = seen_got[0]
	m.seen.assign(seen_ids)
	at += seen_n
	if bytes.size() < at + 1 or bytes.size() < at + 1 + bytes[at]:
		m.why = "the name is cut short"
		return m
	var name_n: int = bytes[at]
	var raw: PackedByteArray = bytes.slice(at + 1, at + 1 + name_n)
	at += 1 + name_n
	m.name = SaveStore.name_from_utf8(raw)  # R83 (v24): UTF-8, checked byte by byte
	if name_n > NAME_MAX_BYTES or name_n > 0 and m.name.is_empty():
		m.why = "the name is not a save's name"
		return m
	if bytes.size() < at + 1:
		m.why = "the HP is cut short"
		return m
	m.hp = bytes[at]  # R82 (p2-base-q2)
	at += 1
	if m.hp < 1 or m.hp > Config.PLAYER_HP_MAX:
		m.why = "HP %d, not 1..%d" % [m.hp, Config.PLAYER_HP_MAX]
		return m
	if at != bytes.size():
		m.why = "%d bytes left over" % (bytes.size() - at)
		return m
	m.ok = true
	return m


## M13b: why the slot at `at` does not read (read_slot's checks, in words for a refusal).
static func slot_refusal(bytes: PackedByteArray, at: int) -> String:
	if at < 0 or bytes.size() < at + INVENTORY_SLOT_BYTES:
		return "cut short"
	var item: int = bytes.decode_u8(at)
	var count: int = bytes.decode_u8(at + 1)
	var grade: int = bytes.decode_u8(at + 2)
	if item == 0:
		return "an empty slot with a count or grade"
	var id: StringName = ItemDB.id_at(item - 1)
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	if def == null:
		return "unknown item %d" % (item - 1)
	if count < 1 or count > def.stack_max:
		return "%s count %d, must be 1..%d" % [id, count, def.stack_max]
	if not ItemDB.valid_grade(id, grade):
		return "%s cannot have grade %d" % [id, grade]
	if def.durability > 0:
		if bytes.size() < at + GEAR_SLOT_BYTES:
			return "cut short"
		var left: int = bytes.decode_u16(at + INVENTORY_SLOT_BYTES)
		if left > def.durability:
			return "%s durability %d, at most %d" % [id, left, def.durability]
		var marks: String = ItemStack.marks_refusal(def, bytes.decode_u8(at + INVENTORY_SLOT_BYTES + DURABILITY_BYTES),
			bytes.decode_u8(at + INVENTORY_SLOT_BYTES + DURABILITY_BYTES + 1))
		if not marks.is_empty():
			return marks
	return "malformed"


# --- welcome ---------------------------------------------------------------------------------

static func encode_welcome(w: Welcome) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(WELCOME_FIXED)
	out.encode_u16(0, w.version)
	out.encode_u8(2, w.slot)
	out.encode_u8(3, w.max_players)
	out.encode_u32(4, w.tick)
	out.encode_u8(8, 1 if w.bots_started else 0)
	out.encode_u32(9, w.edit_position)
	out.encode_u32(13, w.raw_size)
	out.encode_u32(17, w.packed_size)
	out.encode_u32(21, w.chunk_count)
	_put_md5(out, 25, w.packed_md5)
	_put_md5(out, 41, w.world_md5)
	_put_md5(out, 57, w.generator_md5)
	out.encode_u8(WELCOME_DUNGEON_GEN_AT, w.dungeon_gen)
	out.encode_u8(WELCOME_FLAGS_AT, (WELCOME_FLAG_CHOICE if w.choice_on else 0) | (WELCOME_FLAG_TURNED if w.turned else 0))
	out.append(w.players.size())
	for info: PlayerInfo in w.players:
		out.append_array(encode_info(info))
	return out


static func decode_welcome(bytes: PackedByteArray) -> Welcome:
	var w: Welcome = Welcome.new()
	if bytes.size() < WELCOME_FIXED + 1:
		return w
	w.version = bytes.decode_u16(0)
	w.slot = bytes.decode_u8(2)
	w.max_players = bytes.decode_u8(3)
	w.tick = bytes.decode_u32(4)
	w.bots_started = bytes.decode_u8(8) != 0
	w.edit_position = bytes.decode_u32(9)
	w.raw_size = bytes.decode_u32(13)
	w.packed_size = bytes.decode_u32(17)
	w.chunk_count = bytes.decode_u32(21)
	w.packed_md5 = bytes.slice(25, 41)
	w.world_md5 = bytes.slice(41, 57)
	w.generator_md5 = bytes.slice(57, 73)
	w.dungeon_gen = bytes.decode_u8(WELCOME_DUNGEON_GEN_AT)
	var flags: int = bytes.decode_u8(WELCOME_FLAGS_AT)
	w.choice_on = flags & WELCOME_FLAG_CHOICE != 0
	w.turned = flags & WELCOME_FLAG_TURNED != 0
	var at: int = WELCOME_FIXED
	var count: int = bytes.decode_u8(at)
	at += 1
	if count > Config.MAX_PLAYERS or bytes.size() < at + INFO_SIZE * count:
		return w
	for i: int in count:
		var n: int = info_size_at(bytes, at)
		var info: PlayerInfo = decode_info(bytes, at) if n > 0 else null
		if info == null:
			return w
		w.players.append(info)
		at += n
	if at != bytes.size():
		return w
	# Chunk size is the host's (WorldSnapshot.chunk_bytes): the receiver checks the exact count.
	w.ok = w.slot < Config.MAX_PLAYERS and w.max_players >= 1 and w.max_players <= Config.MAX_PLAYERS \
		and w.packed_size > 0 and w.chunk_count >= WorldSnapshot.chunks_for(w.packed_size, Config.NET_SNAPSHOT_CHUNK_BYTES) \
		and w.chunk_count <= w.packed_size and w.dungeon_gen == WorldSave.DUNGEON_GEN and flags & ~(WELCOME_FLAG_CHOICE | WELCOME_FLAG_TURNED) == 0
	return w


static func _put_md5(out: PackedByteArray, at: int, md5: PackedByteArray) -> void:
	for i: int in 16:
		out.encode_u8(at + i, md5[i] if i < md5.size() else 0)


# --- map entry (M3b) -------------------------------------------------------------------------

static func encode_map_entry(e: MapEntry) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(MAP_ENTRY_SIZE - STATE_SIZE + state_size(e.state))
	out.encode_u8(0, e.map)
	out.encode_u32(1, e.edit_position)
	out.encode_u32(5, e.raw_size)
	out.encode_u32(9, e.packed_size)
	out.encode_u32(13, e.chunk_count)
	_put_md5(out, 17, e.packed_md5)
	_put_md5(out, 33, e.world_md5)
	_put_state(out, MAP_ENTRY_STATE_AT, e.state)
	return out


## The map entry, or ok = false (size, map id, chunk count against the packed size, the state).
static func decode_map_entry(bytes: PackedByteArray) -> MapEntry:
	var e: MapEntry = MapEntry.new()
	if bytes.size() < MAP_ENTRY_SIZE or bytes.size() != MAP_ENTRY_STATE_AT + state_size_at(bytes, MAP_ENTRY_STATE_AT):
		return e
	e.map = bytes.decode_u8(0)
	e.edit_position = bytes.decode_u32(1)
	e.raw_size = bytes.decode_u32(5)
	e.packed_size = bytes.decode_u32(9)
	e.chunk_count = bytes.decode_u32(13)
	e.packed_md5 = bytes.slice(17, 33)
	e.world_md5 = bytes.slice(33, MAP_ENTRY_STATE_AT)
	var st: PlayerState = _get_state(bytes, MAP_ENTRY_STATE_AT)
	if st == null or not valid_map(e.map) or st.map != e.map:
		return e
	e.state = st
	e.ok = e.packed_size > 0 and e.chunk_count >= WorldSnapshot.chunks_for(e.packed_size, Config.NET_SNAPSHOT_CHUNK_BYTES) \
		and e.chunk_count <= e.packed_size
	return e


# --- inventory (M2b) -------------------------------------------------------------------------

static func encode_inventory(inv: Inventory, ack: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(INVENTORY_HEADER)
	out.encode_u32(0, ack)
	out.encode_u8(4, inv.selected)
	out.encode_u8(5, inv.size())
	for i: int in inv.size():
		write_slot(out, inv.stack_at(i))
	write_worn(out, inv.armor, inv.worn, inv.hide_hat)  # M7c: the armour slot after the slots; v29: the six parts and the flags
	var seen: Array[StringName] = []
	seen.assign(inv.seen.keys())
	write_seen(out, seen)  # M13b: what it has ever held (the character a client writes is the host's)
	return out


## v29: what is worn, after the slots of a sheet and of an inventory message, at the end of `out`: six slots in Gear.PARTS' order (the
## top `top`, then `worn`: hat, gloves, bottom, shoes, cloak; each in write_slot's form) and u8 flags (WORN_HIDE_HAT).
static func write_worn(out: PackedByteArray, top: ItemStack, worn: Array[ItemStack], hide_hat: bool) -> void:
	write_slot(out, top)
	for i: int in Gear.PARTS.size() - 1:
		write_slot(out, worn[i] if i < worn.size() else null)
	out.append(WORN_HIDE_HAT if hide_hat else 0)


## v29: what is worn at `at`: [the six pieces (Array[ItemStack] in Gear.PARTS' order, null = none), whether the hat is hidden, the size in
## bytes, ""], or [.., .., -1, why] for a malformed one: a slot that does not read, a piece that is not of its part (Gear.worn_refusal:
## one piece of armour of that part), a flag this build has not, too few bytes.
static func read_worn(bytes: PackedByteArray, at: int) -> Array:
	var pieces: Array[ItemStack] = []
	var from: int = at
	for part: int in Gear.PARTS.size():
		var got: Array = read_slot(bytes, at)
		var n: int = got[1]
		if n < 0:
			return [pieces, false, -1, "%s: %s" % [Gear.PARTS[part], slot_refusal(bytes, at)]]
		var st: ItemStack = got[0]
		var why: String = Gear.worn_refusal(st, part)
		if not why.is_empty():
			return [pieces, false, -1, why]
		pieces.append(st)
		at += n
	if bytes.size() < at + 1:
		return [pieces, false, -1, "the worn flags are cut short"]
	if bytes[at] & ~WORN_HIDE_HAT:
		return [pieces, false, -1, "worn flags %d: only %d is this game's" % [bytes[at], WORN_HIDE_HAT]]
	return [pieces, bytes[at] == WORN_HIDE_HAT, at + 1 - from, ""]


## v29: the elite message: an elite of `kind` fell that its receiver fought.
static func encode_your_elite(kind: StringName) -> PackedByteArray:
	return PackedByteArray([Talents.KINDS.find(kind)])


## v29: the kind the elite message in `bytes` names, &"" for one of another size or a kind this build has no talents for.
static func decode_your_elite(bytes: PackedByteArray) -> StringName:
	return Talents.KINDS[bytes[0]] if bytes.size() == 1 and bytes[0] < Talents.KINDS.size() else &""


## v29: the worn message: player `slot`'s worn look.
static func encode_worn(slot: int, look: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(WORN_SIZE)
	out.encode_u8(0, clampi(slot, 0, 255))
	out.encode_u16(1, look & 0xFFFF)
	return out


## v29: the worn message in `bytes`: Vector2i(slot, worn look), or (-1, 0) for one of another size or a slot there is none of (any look
## is taken: its bits are gear's to name).
static func decode_worn(bytes: PackedByteArray) -> Vector2i:
	if bytes.size() != WORN_SIZE or bytes.decode_u8(0) >= Config.MAX_PLAYERS:
		return Vector2i(-1, 0)
	return Vector2i(bytes.decode_u8(0), bytes.decode_u16(1))


## M7c: one slot (u8 item + 1 or 0, u8 count, u8 grade; for an item with durability u16 durability, v29: u8 inscription, u8 tempered uses) at
## the end of `out`: INVENTORY_SLOT_BYTES or GEAR_SLOT_BYTES.
static func write_slot(out: PackedByteArray, st: ItemStack) -> void:
	var at: int = out.size()
	var with_durability: bool = st != null and st.max_durability() > 0
	out.resize(at + (GEAR_SLOT_BYTES if with_durability else INVENTORY_SLOT_BYTES))
	if st == null:
		return
	out.encode_u8(at, ItemDB.index_of(st.id) + 1)
	out.encode_u8(at + 1, st.count)
	out.encode_u8(at + 2, st.grade)
	if with_durability:
		out.encode_u16(at + INVENTORY_SLOT_BYTES, clampi(st.durability, 0, st.max_durability()))
		out.encode_u8(at + INVENTORY_SLOT_BYTES + DURABILITY_BYTES, st.inscription())
		out.encode_u8(at + INVENTORY_SLOT_BYTES + DURABILITY_BYTES + 1, st.tempered_byte())


## M7c: the slot at `at`: [the stack (null = empty), its size in bytes], or [null, -1] for a malformed one (the item, a
## count within its stack size, a grade the item can have, an empty slot with fields, durability above its full value; v29: an inscription
## with bit 6 or 7 set, more tempered uses than Config.HAMMER_KEEPS).
static func read_slot(bytes: PackedByteArray, at: int) -> Array:
	if at < 0 or bytes.size() < at + INVENTORY_SLOT_BYTES:
		return [null, -1]
	var item: int = bytes.decode_u8(at)
	var count: int = bytes.decode_u8(at + 1)
	var grade: int = bytes.decode_u8(at + 2)
	if item == 0:
		return [null, INVENTORY_SLOT_BYTES] if count == 0 and grade == 0 else [null, -1]
	var id: StringName = ItemDB.id_at(item - 1)
	var def: ItemDB.ItemDef = ItemDB.get_def(id)
	if def == null or count < 1 or count > def.stack_max or not ItemDB.valid_grade(id, grade):
		return [null, -1]
	if def.durability <= 0:
		return [ItemStack.new(id, count, grade), INVENTORY_SLOT_BYTES]
	if bytes.size() < at + GEAR_SLOT_BYTES:
		return [null, -1]
	var left: int = bytes.decode_u16(at + INVENTORY_SLOT_BYTES)
	var inscription: int = bytes.decode_u8(at + INVENTORY_SLOT_BYTES + DURABILITY_BYTES)
	var tempered: int = bytes.decode_u8(at + INVENTORY_SLOT_BYTES + DURABILITY_BYTES + 1)
	if left > def.durability or not ItemStack.marks_refusal(def, inscription, tempered).is_empty():
		return [null, -1]
	var st: ItemStack = ItemStack.new(id, count, grade, left)
	st.inscribe(inscription)
	st.tempered = tempered
	return [st, GEAR_SLOT_BYTES]


## The inventory, or ok = false for a malformed one (slot count, selection, a malformed slot; M7c: an armour slot holding
## something that is no armour, bytes left over; v29: read_worn's reasons).
static func decode_inventory(bytes: PackedByteArray) -> InventoryState:
	var inv: InventoryState = InventoryState.new()
	if bytes.size() < INVENTORY_HEADER:
		return inv
	var slots: int = bytes.decode_u8(5)
	if slots != Config.INVENTORY_SLOTS or bytes.size() < INVENTORY_HEADER + INVENTORY_SLOT_BYTES * (slots + Gear.PARTS.size()) + 1:
		return inv
	inv.ack = bytes.decode_u32(0)
	inv.selected = bytes.decode_u8(4)
	if inv.selected >= Config.HOTBAR_SLOTS:
		return inv
	var at: int = INVENTORY_HEADER
	for i: int in slots:
		var got: Array = read_slot(bytes, at)
		var n: int = got[1]
		if n < 0:
			return inv
		var st: ItemStack = got[0]
		at += n
		inv.stacks.append(st)
	var worn_got: Array = read_worn(bytes, at)  # v29: six parts and the flags where the armour slot was
	var worn_n: int = worn_got[2]
	if worn_n < 0:
		return inv
	var pieces: Array[ItemStack] = worn_got[0]
	inv.armor = pieces[0]
	inv.worn = pieces.slice(1)
	inv.hide_hat = worn_got[1]
	at += worn_n
	var seen_got: Array = read_seen(bytes, at)  # M13b
	var seen_n: int = seen_got[1]
	if seen_n < 0:
		return inv
	var seen_ids: Array = seen_got[0]
	inv.seen.assign(seen_ids)
	at += seen_n
	if at != bytes.size():
		return inv
	inv.ok = true
	return inv


# --- vitals (M4b) --------------------------------------------------------------------------------

## Both null (at rest) or the same replicated vitals.
static func same_vitals(a: Vitals, b: Vitals) -> bool:
	var x: Vitals = a if a != null else Vitals.new()
	var y: Vitals = b if b != null else Vitals.new()
	return x.same_wire(y)


## The vitals block (VITALS_SIZE) at `at`; M6b: then the effects block (EFFECTS_SIZE) while a buff or a poison
## runs, flagged in the life byte's bit 7 (`out` holds vitals_size(v) bytes from `at`).
static func put_vitals(out: PackedByteArray, at: int, v: Vitals) -> void:
	var effects: bool = v.has_effects()
	out.encode_u8(at, clampi(v.hp, 0, 255))
	out.encode_u8(at + 1, clampi(v.stamina, 0, 255))
	out.encode_u8(at + 2, v.life | (EFFECTS_FLAG if effects else 0))
	out.encode_u8(at + 3, clampi(v.stamina_wait, 0, 255))
	out.encode_u8(at + 4, clampi(v.regen_tick, 0, 255))
	out.encode_u8(at + 5, clampi(v.dash_ticks, 0, 255))
	out.encode_u8(at + 6, dir_code(v.dash_dir) + DIR_CODES * v.dash_turns)
	out.encode_u8(at + 7, clampi(v.dash_cooldown, 0, 255))
	out.encode_u8(at + 8, clampi(v.hurt_ticks, 0, 255))
	out.encode_u8(at + 9, clampi(v.invuln_ticks, 0, 255))
	out.encode_u8(at + 10, clampi(v.flash_ticks, 0, 255))
	out.encode_u8(at + 11, clampi(v.give_up_ticks, 0, 255))
	out.encode_u16(at + 12, clampi(v.life_ticks, 0, 65535))
	out.encode_u16(at + 14, clampi(v.revive_ticks, 0, 65535))
	if effects:
		var e: int = at + VITALS_SIZE
		out.encode_u8(e, clampi(v.buff_pct, 0, 255))
		out.encode_u16(e + 1, clampi(v.buff_ticks, 0, 65535))
		out.encode_u8(e + 3, clampi(v.poison_damage, 0, 255))
		out.encode_u16(e + 4, clampi(v.poison_ticks, 0, 65535))
		out.encode_u8(e + 6, clampi(v.poison_timer, 0, 255))


## The vitals block at `at` (M6b: with its effects block when flagged), or null when a field is out of its
## range (the Config limits it can reach) or the block does not fit.
static func get_vitals(bytes: PackedByteArray, at: int) -> Vitals:
	if at < 0 or bytes.size() < at + VITALS_SIZE:
		return null
	var v: Vitals = Vitals.new()
	v.hp = bytes.decode_u8(at)
	v.stamina = bytes.decode_u8(at + 1)
	var life: int = bytes.decode_u8(at + 2)
	v.life = life & ~EFFECTS_FLAG
	v.stamina_wait = bytes.decode_u8(at + 3)
	v.regen_tick = bytes.decode_u8(at + 4)
	v.dash_ticks = bytes.decode_u8(at + 5)
	var dir: int = bytes.decode_u8(at + 6)
	v.dash_cooldown = bytes.decode_u8(at + 7)
	v.hurt_ticks = bytes.decode_u8(at + 8)
	v.invuln_ticks = bytes.decode_u8(at + 9)
	v.flash_ticks = bytes.decode_u8(at + 10)
	v.give_up_ticks = bytes.decode_u8(at + 11)
	v.life_ticks = bytes.decode_u16(at + 12)
	v.revive_ticks = bytes.decode_u16(at + 14)
	if v.hp > Config.PLAYER_HP_MAX or v.stamina > Config.STAMINA_MAX or v.life > Vitals.Life.DEAD \
			or v.stamina_wait > Config.STAMINA_REGEN_DELAY_TICKS or v.regen_tick >= maxi(Config.STAMINA_REGEN_TICKS, 1) \
			or v.dash_ticks > Config.DASH_TICKS or dir >= DIR_CODES * (Vitals.DASH_TURNS + 1) \
			or v.dash_cooldown > Config.DASH_COOLDOWN_TICKS + Config.DASH_TICKS or v.hurt_ticks > Config.HURT_TICKS \
			or v.invuln_ticks > Config.HURT_INVULN_TICKS or v.flash_ticks > Config.HIT_FLASH_TICKS \
			or v.give_up_ticks > Config.GIVE_UP_HOLD_TICKS:
		return null
	v.dash_dir = dir_from_code(dir % DIR_CODES)
	v.dash_turns = dir / DIR_CODES
	if (life & EFFECTS_FLAG) != 0:
		if bytes.size() < at + VITALS_SIZE + EFFECTS_SIZE:
			return null
		var e: int = at + VITALS_SIZE
		v.buff_pct = bytes.decode_u8(e)
		v.buff_ticks = bytes.decode_u16(e + 1)
		v.poison_damage = bytes.decode_u8(e + 3)
		v.poison_ticks = bytes.decode_u16(e + 4)
		v.poison_timer = bytes.decode_u8(e + 6)
		if not effects_valid(v) or not v.has_effects():
			return null  # a flagged block with no effect is never sent
	return v


## M6b: the effects within the values the rules can give them (Config "M6a"): a buff's percent and time, a
## poison's damage, time and timer.
static func effects_valid(v: Vitals) -> bool:
	var max_pct: int = 100
	for p: int in Config.BUFF_SPEED_PCT:
		max_pct = maxi(max_pct, p)
	var max_buff: int = 0
	for t: int in Config.BUFF_TICKS:
		max_buff = maxi(max_buff, t)
	var max_damage: int = 0
	for d: int in Config.POISON_DAMAGE:
		max_damage = maxi(max_damage, d)
	var max_poison: int = 0
	for t2: int in Config.POISON_TICKS:
		max_poison = maxi(max_poison, t2)
	return v.buff_ticks <= max_buff and v.buff_pct <= max_pct and v.buff_pct >= 100 and v.poison_ticks <= max_poison \
		and v.poison_damage <= max_damage and v.poison_timer <= Config.POISON_INTERVAL_TICKS


# --- enemies and shots (M4b) ---------------------------------------------------------------------

## Whether a heretic state counts its ticks (the batch sends when it started; the others send 0).
static func timed_state(state: int) -> bool:
	return state == HereticSim.State.ATTACK or state == HereticSim.State.HURT or state == HereticSim.State.EDGE \
		or state == HereticSim.State.DEAD


## 2-4a (v18): the bytes that follow a heretic's 18 (0, 2 or 4): while it attacks, what its kind aims along (ENEMY_TAIL_ANGLE: the crossbow, the
## flagellant, the hound, the root) or at (ENEMY_TAIL_SPOT: the firebomb, the third dungeon's; zero: the horned one's blow is not its heavy one).
static func enemy_tail(kind: StringName, state: int) -> int:
	if state != HereticSim.State.ATTACK:
		return 0
	match kind:
		HereticSim.CROSSBOW, HereticSim.FLAGELLANT, HereticSim.HOUND, HereticSim.ROOT:
			return ENEMY_TAIL_ANGLE
		HereticSim.FIREBOMB, HereticSim.HORNED, HereticSim.SHADOW, HereticSim.SCORCHER:
			return ENEMY_TAIL_SPOT
	return 0


## 2-4a: ground spot `p` as the wire's two u16 (1/16 px, 0 .. 4095.9 px), and back.
static func spot_code(p: Vector2) -> Vector2i:
	return Vector2i(clampi(roundi(p.x * SPOT_UNITS), 0, 65535), clampi(roundi(p.y * SPOT_UNITS), 0, 65535))


static func wire_spot(code: Vector2i) -> Vector2:
	return Vector2(code) / SPOT_UNITS


## A heretic's state at host tick `tick`.
static func enemy_of(h: HereticSim, tick: int) -> EnemyState:
	var e: EnemyState = EnemyState.new()
	e.id = h.id
	e.pos = h.pos
	e.facing = h.facing
	e.walking = h.walking
	e.state = h.state
	e.since = (tick - h.state_ticks) & 0xFFFF if timed_state(h.state) else 0
	e.hp = h.hp
	e.flash = h.flash_ticks
	e.poisoned = h.alive() and h.poisoned()
	e.stunned = h.stunned()  # M9c: the skill marks (alive only)
	e.slowed = h.slowed()
	e.taunted = h.taunted() or h.alive() and (h.errand or h.flees or h.startled > 0)  # all are drawn as the "!" over it (Heretic.show_sim)
	e.kind = h.kind  # 2-4a
	e.elite = h.elite
	e.shielded = h.shielded()
	e.healed = h.alive() and h.heal_ticks > 0
	e.bursting = not h.alive() and h.burst_in > 0
	match e.tail():
		ENEMY_TAIL_ANGLE:
			e.angle = h.attack_dir.angle()
		ENEMY_TAIL_SPOT:
			e.spot = h.attack_at
	e.trick = h.trick and h.elite
	if e.trick:
		e.spent = h.spent and h.kind == HereticSim.PRIEST
		e.does = h.state == HereticSim.State.ATTACK and (h.kind == HereticSim.FIREBOMB and h.ring or h.kind == HereticSim.FLAGELLANT and h.oath
			or h.kind == HereticSim.PRIEST and h.cast_kind == HereticSim.Cast.RAISE) or h.kind == HereticSim.ROOT and h.alive() and h.state != HereticSim.State.ATTACK and h.sink_in > 0  # what fits() takes: one record that does not is the whole batch refused
	if e.sunk():
		e.up_in = h.sink_in
		e.spot = h.attack_at
	e.torch = h.torch
	e.laden = h.laden and h.alive()
	e.keeper = h.keeper and h.alive()
	e.held = h.by_talent and h.stunned()
	e.praying = h.alive() and h.prayer > 0
	e.prays_since = (tick - h.prayer) & 0xFFFF if e.praying else 0
	return e


## M12c: `boss` (null = none) goes after the heretics (the boss block).
static func encode_enemies(tick: int, map: int, shrine_hp: int, enemies: Array[EnemyState], boss: BossState = null) -> PackedByteArray:
	var n: int = mini(enemies.size(), ENEMY_BATCH_MAX)
	var out: PackedByteArray = PackedByteArray()
	var size: int = ENEMY_HEADER + (BOSS_SIZE if boss != null else 0)
	for i: int in n:
		size += ENEMY_SIZE + enemies[i].tail() + enemies[i].more()
	out.resize(size)
	out.encode_u32(0, tick)
	out.encode_u8(4, map)
	out.encode_u16(5, clampi(shrine_hp, 0, 65535))
	out.encode_u8(7, n)
	var at: int = ENEMY_HEADER
	for i: int in n:
		var e: EnemyState = enemies[i]
		out.encode_u32(at, e.id)
		out.encode_float(at + 4, e.pos.x)
		out.encode_float(at + 8, e.pos.y)
		out.encode_u8(at + 12, (e.facing & 3) | (4 if e.walking else 0) | ((e.state & 7) << 3) | (ENEMY_POISONED if e.poisoned else 0)
			| (ENEMY_HEAL_OR_BURST if e.healed or e.bursting else 0))
		out.encode_u16(at + 13, e.since & 0xFFFF)
		out.encode_u8(at + 15, clampi(e.hp, 0, 255))
		out.encode_u8(at + 16, clampi(e.flash, 0, 255))
		out.encode_u8(at + 17, e.marks())  # M9c
		out.encode_u8(at + ENEMY_KIND_AT, e.kind_byte())  # format-29
		match e.tail():  # 2-4a
			ENEMY_TAIL_ANGLE:
				out.encode_u16(at + ENEMY_SIZE, angle_code(e.angle))
			ENEMY_TAIL_SPOT:
				var spot: Vector2i = spot_code(e.spot)
				out.encode_u16(at + ENEMY_SIZE, spot.x)
				out.encode_u16(at + ENEMY_SIZE + 2, spot.y)
		at += ENEMY_SIZE + e.tail()
		if e.trick:
			out.encode_u8(at, (TRICK_DOES if e.does else 0) | (TRICK_SPENT if e.spent else 0))
			at += 1
		if e.sunk():
			var up_at: Vector2i = spot_code(e.spot)
			out.encode_u8(at, e.up_in)
			out.encode_u16(at + 1, up_at.x)
			out.encode_u16(at + 3, up_at.y)
			at += 1 + ENEMY_TAIL_SPOT
		if e.praying:
			out.encode_u16(at, e.prays_since)
			at += 2
	if boss != null:
		_put_boss(out, at, boss, map)  # M12c; 2-4c: its attack by its map's list
	return out


## The batch, or ok = false (size, map, count, a state or field out of range, a NaN, ids twice; M12c: a boss block off the boss's map or
## out of range (2-4c: on a map without a boss, BossSim.who_on); 2-4a: HP past its kind's, a skill mark, a shield or a poison on a dead one, a
## dead one that will burst and is not bloated; format-29: a kind the table has not, a spare bit of the marks byte, a trick or a prayer that
## cannot be: EnemyState.fits).
static func decode_enemies(bytes: PackedByteArray) -> EnemyBatch:
	var b: EnemyBatch = EnemyBatch.new()
	if bytes.size() < ENEMY_HEADER:
		return b
	var count: int = bytes.decode_u8(7)
	if count > ENEMY_BATCH_MAX or bytes.size() < ENEMY_HEADER + ENEMY_SIZE * count:
		return b
	b.tick = bytes.decode_u32(0)
	b.map = bytes.decode_u8(4)
	b.shrine_hp = bytes.decode_u16(5)
	if not valid_map(b.map) or b.shrine_hp > Config.SHRINE_HP:
		return b
	var ids: Dictionary[int, bool] = {}
	var at: int = ENEMY_HEADER
	for i: int in count:
		if at + ENEMY_SIZE > bytes.size():
			return b
		var e: EnemyState = EnemyState.new()
		e.id = bytes.decode_u32(at)
		e.pos = Vector2(bytes.decode_float(at + 4), bytes.decode_float(at + 8))
		var flags: int = bytes.decode_u8(at + 12)
		e.facing = flags & 3
		e.walking = (flags & 4) != 0
		e.state = (flags >> 3) & 7
		e.poisoned = (flags & ENEMY_POISONED) != 0
		e.since = bytes.decode_u16(at + 13)
		e.hp = bytes.decode_u8(at + 15)
		e.flash = bytes.decode_u8(at + 16)
		var marks: int = bytes.decode_u8(at + 17)  # M9c
		e.stunned = (marks & MARK_STUNNED) != 0
		e.slowed = (marks & MARK_SLOWED) != 0
		e.taunted = (marks & MARK_TAUNTED) != 0
		if e.state >= HereticSim.STATE_NAMES.size() or not e.take_kind(bytes.decode_u8(at + ENEMY_KIND_AT)):  # 2-4a; format-29: a byte of its own
			return b
		var dead: bool = e.state == HereticSim.State.DEAD
		e.elite = (marks & MARK_ELITE) != 0
		e.shielded = (marks & MARK_SHIELDED) != 0
		e.healed = not dead and (flags & ENEMY_HEAL_OR_BURST) != 0
		e.bursting = dead and (flags & ENEMY_HEAL_OR_BURST) != 0
		if not (is_finite(e.pos.x) and is_finite(e.pos.y)) or e.hp > HereticSim.max_hp_of(e.kind, e.elite) or e.flash > Config.HIT_FLASH_TICKS \
				or ids.has(e.id) or (e.since != 0 and not timed_state(e.state)) \
				or (dead and (e.poisoned or (marks & (MARKS_SKILL | MARK_SHIELDED)) != 0)) or (e.bursting and e.kind != HereticSim.BLOATED):
			return b
		at += ENEMY_SIZE
		var tail: int = e.tail()
		if at + tail > bytes.size():
			return b
		if tail == ENEMY_TAIL_ANGLE:
			e.angle = wire_angle(bytes.decode_u16(at))
		elif tail == ENEMY_TAIL_SPOT:
			e.spot = wire_spot(Vector2i(bytes.decode_u16(at), bytes.decode_u16(at + 2)))
		at += tail
		e.torch = (marks & MARK_TORCH) != 0
		e.trick = (marks & MARK_TRICK) != 0
		if e.trick:
			if at + 1 > bytes.size() or bytes.decode_u8(at) & ~(TRICK_DOES | TRICK_SPENT) != 0:
				return b
			e.does = bytes.decode_u8(at) & TRICK_DOES != 0
			e.spent = bytes.decode_u8(at) & TRICK_SPENT != 0
			at += 1
		if e.sunk():
			if at + 1 + ENEMY_TAIL_SPOT > bytes.size():
				return b
			e.up_in = bytes.decode_u8(at)
			e.spot = wire_spot(Vector2i(bytes.decode_u16(at + 1), bytes.decode_u16(at + 3)))
			at += 1 + ENEMY_TAIL_SPOT
		e.praying = (marks & MARK_PRAYING) != 0
		if e.praying:
			if at + 2 > bytes.size():
				return b
			e.prays_since = bytes.decode_u16(at)
			at += 2
		if not e.fits(b.map):
			return b
		ids[e.id] = true
		b.enemies.append(e)
	if bytes.size() != at and bytes.size() != at + BOSS_SIZE:
		return b
	if bytes.size() == at + BOSS_SIZE:
		# M12c: the boss block, only on the boss's map. 2-4c: on either boss's.
		b.boss = _get_boss(bytes, at, b.map)
		if b.boss == null:
			return b
	b.ok = true
	return b


# --- the boss (M12c) ------------------------------------------------------------------------------------------------

## Whether boss state `state` sends when it started: an attack, and its death while its frames play (`state_ticks` since then).
static func boss_timed(state: int, state_ticks: int) -> bool:
	return state == BossSim.State.ATTACK or (state == BossSim.State.DEAD and state_ticks < boss_death_ticks())


## Ticks the boss's death frames take (a dead boss sent later is drawn lying: its state start 0).
static func boss_death_ticks() -> int:
	return HereticSim.FRAME_COUNTS[HereticSim.Anim.DEATH] * Config.HERETIC_DEATH_FRAME_TICKS


## The boss of fight `f` as the host sends it at host tick `tick` (null: no boss, or it rests: asleep, or dead with its death frames played).
static func boss_of(f: BossFight, tick: int) -> BossState:
	if f == null or f.sim == null or boss_at_rest(f.sim):
		return null
	var b: BossSim = f.sim
	var o: BossState = BossState.new()
	o.pos = b.pos
	o.facing = b.facing
	o.walking = b.walking
	o.state = b.state
	o.attack = b.attack if b.state == BossSim.State.ATTACK else BossSim.Attack.NONE
	o.phase = b.phase
	o.since = (tick - b.state_ticks) & 0xFFFF if boss_timed(b.state, b.state_ticks) else 0
	if o.since == 0 and b.state == BossSim.State.DEAD and boss_timed(b.state, b.state_ticks):
		o.since = 0xFFFF  # M12c-fix (review): 0 reads "lying already"; a death on a tick that is a multiple of 65536 goes one tick earlier
	o.hp = b.hp
	o.hp_max = b.hp_max
	o.flash = b.flash_ticks if b.alive() else 0
	o.stunned = b.stunned()
	o.slowed = b.slowed()
	o.taunted = b.taunted()
	o.poisoned = b.poisoned()
	o.exposed = b.exposed()
	o.warded = b.ward_ticks > 0 and b.alive()  # 2-4c: a dead boss shows no ring (_die clears it too; its marks would be refused)
	return o


## 2-4c: attack `attack` (BossSim.Attack) as the wire sends it on map `map`: its place in the list of the boss there + 1 (BossSim.attacks_of;
## the leader's are their Attack values). 0 for NONE and for an attack that is not that boss's.
static func attack_index(map: int, attack: int) -> int:
	return BossSim.attacks_of(BossSim.who_on(map)).find(attack) + 1


## 2-4c: the BossSim.Attack the wire's `index` names on map `map` (NONE for 0, past the list, or a map without a boss).
static func attack_at(map: int, index: int) -> int:
	var list: Array[int] = BossSim.attacks_of(BossSim.who_on(map))
	return list[index - 1] if index >= 1 and index <= list.size() else BossSim.Attack.NONE


## Whether boss `b` rests (no block in its map's batches): asleep, or dead with its death frames played.
static func boss_at_rest(b: BossSim) -> bool:
	return b.state == BossSim.State.SLEEP or (b.state == BossSim.State.DEAD and b.state_ticks >= boss_death_ticks())


static func _put_boss(out: PackedByteArray, at: int, o: BossState, map: int) -> void:
	out.encode_u8(at, (o.facing & 3) | (4 if o.walking else 0) | ((o.state & 7) << 3) | (BOSS_FLAG_PHASE2 if o.phase >= 2 else 0))
	out.encode_u8(at + 1, (attack_index(map, o.attack) & 3) | (o.marks() & BOSS_MARKS) | (BOSS_MARK_WARDED if o.warded else 0))
	out.encode_float(at + 2, o.pos.x)
	out.encode_float(at + 6, o.pos.y)
	out.encode_u16(at + 10, o.since & 0xFFFF)
	out.encode_u16(at + 12, clampi(o.hp, 0, 65535))
	out.encode_u16(at + 14, clampi(o.hp_max, 0, 65535))
	out.encode_u8(at + 16, clampi(o.flash, 0, 255))


## The boss block at `at` on map `map`, or null (a map without a boss, a reserved bit, a state or attack out of range, an attack outside
## ATTACK, HP above its max or above the most its map's boss wakes with (2-4c: BossSim.hp_cap_of), a living boss at 0 HP, a dead one with HP,
## marks, a flash or a walk, a start for an untimed state, a flash past Config.BOSS_FLASH_TICKS, a NaN; 2-4c: the warded bit on the leader's
## map or on a dead boss).
static func _get_boss(bytes: PackedByteArray, at: int, map: int) -> BossState:
	var who: StringName = BossSim.who_on(map)
	if who.is_empty():
		return null
	var flags: int = bytes.decode_u8(at)
	var info: int = bytes.decode_u8(at + 1)
	var o: BossState = BossState.new()
	o.facing = flags & 3
	o.walking = (flags & 4) != 0
	o.state = (flags >> 3) & 7
	o.phase = 2 if (flags & BOSS_FLAG_PHASE2) != 0 else 1
	o.attack = attack_at(map, info & 3)
	o.warded = (info & BOSS_MARK_WARDED) != 0
	o.stunned = (info & BOSS_MARK_STUNNED) != 0
	o.slowed = (info & BOSS_MARK_SLOWED) != 0
	o.taunted = (info & BOSS_MARK_TAUNTED) != 0
	o.poisoned = (info & BOSS_MARK_POISONED) != 0
	o.exposed = (info & BOSS_MARK_EXPOSED) != 0
	o.pos = Vector2(bytes.decode_float(at + 2), bytes.decode_float(at + 6))
	o.since = bytes.decode_u16(at + 10)
	o.hp = bytes.decode_u16(at + 12)
	o.hp_max = bytes.decode_u16(at + 14)
	o.flash = bytes.decode_u8(at + 16)
	var dead: bool = o.state == BossSim.State.DEAD
	if (flags & 0x80) != 0 or (o.warded and (who != BossSim.SAINT or dead)) or o.state >= BossSim.STATE_NAMES.size() \
			or (o.attack != BossSim.Attack.NONE) != (o.state == BossSim.State.ATTACK) or o.hp_max < 1 \
			or o.hp_max > BossSim.hp_cap_of(who) or o.hp > o.hp_max or (o.hp == 0) != dead \
			or (dead and (o.marks() != 0 or o.flash != 0 or o.walking)) or o.flash > Config.BOSS_FLASH_TICKS \
			or (o.since != 0 and o.state != BossSim.State.ATTACK and not dead) or not (is_finite(o.pos.x) and is_finite(o.pos.y)):
		return null
	return o


## M12c: an angle (radians) as the wire's u16 (1/65536 of a turn).
static func angle_code(angle: float) -> int:
	return posmod(roundi(angle / TAU * ANGLE_UNITS), roundi(ANGLE_UNITS))


## M12c: the angle (radians, -PI..PI) of wire code `code`.
static func wire_angle(code: int) -> float:
	var a: float = float(code) / ANGLE_UNITS * TAU
	return a - TAU if a > PI else a


static func encode_shots(map: int, events: Array[ShotEvent]) -> PackedByteArray:
	var n: int = mini(events.size(), SHOT_EVENTS_MAX)
	var out: PackedByteArray = PackedByteArray([map, n])
	for i: int in n:
		var e: ShotEvent = events[i]
		var at: int = out.size()
		if e.kind == ShotEvent.Kind.SPAWN or e.kind == ShotEvent.Kind.SKILL_SHOT:
			out.resize(at + SHOT_SPAWN_SIZE)
			out.encode_u8(at, e.kind)
			out.encode_u32(at + 1, e.id)
			# M9c: a skill's shot names its skill (Skills.ALL), a weapon's its item (ItemDB).
			out.encode_u8(at + 5, Skills.ALL.find(e.item) if e.kind == ShotEvent.Kind.SKILL_SHOT else ItemDB.index_of(e.item))
			out.encode_u8(at + 6, clampi(e.owner, 0, 255))
			out.encode_u32(at + 7, e.tick)
			out.encode_float(at + 11, e.pos.x)
			out.encode_float(at + 15, e.pos.y)
			out.encode_u8(at + 19, clampi(e.aim, 0, Combat.AIM_STEPS - 1))
		elif e.kind == ShotEvent.Kind.THROW:
			out.resize(at + FLASK_THROW_SIZE)
			out.encode_u8(at, ShotEvent.Kind.THROW)
			out.encode_u32(at + 1, e.id)
			out.encode_u8(at + 5, ItemDB.index_of(e.item))
			out.encode_u8(at + 6, clampi(e.owner, 0, 255))
			out.encode_u32(at + 7, e.tick)
			out.encode_float(at + 11, e.pos.x)
			out.encode_float(at + 15, e.pos.y)
			out.encode_float(at + 19, e.target.x)
			out.encode_float(at + 23, e.target.y)
			out.encode_u8(at + 27, clampi(e.follow, 0, 255))  # M9 review: the ally it follows (NO_SLOT = none)
		elif e.kind == ShotEvent.Kind.SPLASH:
			out.resize(at + FLASK_SPLASH_SIZE)
			out.encode_u8(at, ShotEvent.Kind.SPLASH)
			out.encode_u32(at + 1, e.id)
			out.encode_u8(at + 5, ItemDB.index_of(e.item))
			out.encode_u32(at + 6, e.tick)
			out.encode_float(at + 10, e.pos.x)
			out.encode_float(at + 14, e.pos.y)
			out.encode_u8(at + 18, e.why)
		elif e.kind == ShotEvent.Kind.BURST:
			out.resize(at + BURST_SIZE)
			out.encode_u8(at, ShotEvent.Kind.BURST)
			out.encode_u32(at + 1, e.id)
			out.encode_u8(at + 5, clampi(e.sub, 0, BURST_KIND_MASK) | e.flags & ~BURST_KIND_MASK & 0xFF)
			out.encode_u8(at + 6, clampi(e.owner, 0, 255))
			out.encode_u8(at + 7, clampi(e.follow, 0, 255))
			out.encode_u32(at + 8, e.tick)
			out.encode_float(at + 12, e.pos.x)
			out.encode_float(at + 16, e.pos.y)
			out.encode_u8(at + 20, clampi(roundi(e.radius), 0, 255))
			out.encode_u8(at + 21, clampi(e.aim, 0, Combat.AIM_STEPS - 1))
			out.encode_u8(at + 22, clampi(roundi(e.arc_deg / 2.0), 0, 180))
		elif e.kind == ShotEvent.Kind.STRIKE:
			out.resize(at + STRIKE_SIZE)
			out.encode_u8(at, ShotEvent.Kind.STRIKE)
			out.encode_u32(at + 1, e.id)
			out.encode_u8(at + 5, clampi(e.sub, 0, 255))
			out.encode_u8(at + 6, clampi(e.owner, 0, 255))
			out.encode_u32(at + 7, e.tick)
			out.encode_float(at + 11, e.pos.x)
			out.encode_float(at + 15, e.pos.y)
			out.encode_u8(at + 19, clampi(roundi(e.radius), 0, 255))
			out.encode_u8(at + 20, clampi(e.ticks, 0, 255))
		elif e.kind == ShotEvent.Kind.ZONE:
			out.resize(at + ZONE_SIZE)
			out.encode_u8(at, ShotEvent.Kind.ZONE)
			out.encode_u32(at + 1, e.id)
			out.encode_u8(at + 5, clampi(e.sub, 0, 255))
			out.encode_u8(at + 6, clampi(e.owner, 0, 255))
			out.encode_u8(at + 7, clampi(e.follow, 0, 255))
			out.encode_u32(at + 8, e.tick)
			out.encode_float(at + 12, e.pos.x)
			out.encode_float(at + 16, e.pos.y)
			out.encode_u8(at + 20, clampi(roundi(e.radius), 0, 255))
			out.encode_u16(at + 21, clampi(e.ticks, 0, 65535))
		elif e.kind == ShotEvent.Kind.ZONE_END:
			out.resize(at + ZONE_END_SIZE)
			out.encode_u8(at, ShotEvent.Kind.ZONE_END)
			out.encode_u32(at + 1, e.id)
			out.encode_u32(at + 5, e.tick)
		elif e.kind == ShotEvent.Kind.WARD:
			out.resize(at + WARD_SIZE)
			out.encode_u8(at, ShotEvent.Kind.WARD)
			out.encode_u16(at + 1, clampi(e.slots, 0, 65535))
			out.encode_u32(at + 3, e.tick)
			out.encode_u16(at + 7, clampi(e.ticks, 0, 65535))
			out.encode_u8(at + 9, clampi(e.pct, 0, 255))
		elif e.kind == ShotEvent.Kind.CAST:
			_put_cast(out, e)
		elif e.kind == ShotEvent.Kind.CAST_MARK:
			out.resize(at + CAST_MARK_SIZE)
			out.encode_u8(at, ShotEvent.Kind.CAST_MARK)
			out.encode_u8(at + 1, clampi(e.owner, 0, 255))
			out.encode_u8(at + 2, clampi(e.sub, 0, 255))
			out.encode_u32(at + 3, e.id)
			out.encode_u32(at + 7, e.tick)
		elif e.kind == ShotEvent.Kind.NEAR_MISS:
			out.resize(at + NEAR_MISS_SIZE)
			out.encode_u8(at, ShotEvent.Kind.NEAR_MISS)
			out.encode_u8(at + 1, clampi(e.owner, 0, NEAR_MISS_SLIP - 1) | (NEAR_MISS_SLIP if e.sub > 0 else 0))
			out.encode_u32(at + 2, e.tick)
		elif e.kind == ShotEvent.Kind.FIGHT:
			out.resize(at + FIGHT_SIZE)
			out.encode_u8(at, ShotEvent.Kind.FIGHT)
			out.encode_u8(at + 1, clampi(e.sub, 0, 255))
			out.encode_u8(at + 2, clampi(e.owner, 0, 255))
			out.encode_u8(at + 3, e.flags & (FIGHT_CALLED | FIGHT_ON))
			out.encode_u8(at + 4, clampi(e.count, 0, 255))
			out.encode_u32(at + 5, maxi(e.ticks, 0))
			for k: int in FightRecord.DID_COUNT:
				out.encode_u32(at + FIGHT_ROW_AT + 4 * k, maxi(e.row[k], 0) if k < e.row.size() else 0)
		elif e.kind == ShotEvent.Kind.NOTE:
			out.resize(at + NOTE_SIZE)
			out.encode_u8(at, ShotEvent.Kind.NOTE)
			out.encode_u8(at + 1, clampi(e.sub, 0, 255))
			out.encode_u8(at + 2, e.id)
			out.encode_u16(at + 3, NOTE_NOWHERE if e.cell == Walls.NO_CELL else e.cell.x)
			out.encode_u16(at + 5, NOTE_NOWHERE if e.cell == Walls.NO_CELL else e.cell.y)
			out.encode_u8(at + 7, clampi(e.count, 0, 255))
		elif is_boss_event(e.kind):
			_put_boss_event(out, e, map)  # M12c; 2-4c: the attack by its map's list, RISE
		elif is_foe_event(e.kind):
			_put_foe_event(out, e)  # 2-4a
		else:
			out.resize(at + SHOT_END_SIZE)
			out.encode_u8(at, ShotEvent.Kind.END)
			out.encode_u32(at + 1, e.id)
			out.encode_u32(at + 5, e.tick)
			out.encode_float(at + 9, e.pos.x)
			out.encode_float(at + 13, e.pos.y)
			out.encode_u8(at + 17, e.why)
	return out


## The events, or ok = false (size, map, a kind, a weapon that shoots nothing, a NaN, a why; M9c: a skill that shoots nothing,
## a burst / strike / zone kind out of range, a slot that is no player's, a radius of 0, a strike's delay or a zone's duration of
## 0, a ward naming nobody or past its rule's numbers).
static func decode_shots(bytes: PackedByteArray) -> ShotEvents:
	var s: ShotEvents = ShotEvents.new()
	if bytes.size() < 2:
		return s
	s.map = bytes.decode_u8(0)
	var count: int = bytes.decode_u8(1)
	if not valid_map(s.map):
		return s
	var at: int = 2
	for i: int in count:
		if at >= bytes.size():
			return s
		var e: ShotEvent = ShotEvent.new()
		e.kind = bytes.decode_u8(at)
		if e.kind == ShotEvent.Kind.SPAWN or e.kind == ShotEvent.Kind.SKILL_SHOT:
			if at + SHOT_SPAWN_SIZE > bytes.size():
				return s
			e.id = bytes.decode_u32(at + 1)
			var item: int = bytes.decode_u8(at + 5)
			e.owner = bytes.decode_u8(at + 6)
			e.tick = bytes.decode_u32(at + 7)
			e.pos = Vector2(bytes.decode_float(at + 11), bytes.decode_float(at + 15))
			e.aim = bytes.decode_u8(at + 19)
			if not (is_finite(e.pos.x) and is_finite(e.pos.y)):
				return s
			if e.kind == ShotEvent.Kind.SKILL_SHOT:
				e.item = Skills.ALL[item] if item < Skills.ALL.size() else &""
				if not e.item.is_empty() and not Skills.shoots(e.item):
					e.item = &""
			else:
				e.item = ItemDB.id_at(item) if item < ItemDB.count() else &""
				var a: Combat.Attack = Combat.attack_for(e.item) if not e.item.is_empty() else null
				if a == null or a.kind == Combat.Kind.MELEE:
					e.item = &""
			at += SHOT_SPAWN_SIZE
			if e.item.is_empty():
				s.strange += 1
				continue
		elif e.kind == ShotEvent.Kind.END:
			if at + SHOT_END_SIZE > bytes.size():
				return s
			e.id = bytes.decode_u32(at + 1)
			e.tick = bytes.decode_u32(at + 5)
			e.pos = Vector2(bytes.decode_float(at + 9), bytes.decode_float(at + 13))
			e.why = bytes.decode_u8(at + 17)
			if e.why >= SHOT_STOPS.size() or not (is_finite(e.pos.x) and is_finite(e.pos.y)):
				return s
			at += SHOT_END_SIZE
		elif e.kind == ShotEvent.Kind.THROW:
			if at + FLASK_THROW_SIZE > bytes.size():
				return s
			e.id = bytes.decode_u32(at + 1)
			var index: int = bytes.decode_u8(at + 5)
			e.item = TorchThrow.TORCH if index == ItemDB.index_of(TorchThrow.TORCH) else _potion_at(index)
			e.owner = bytes.decode_u8(at + 6)
			e.tick = bytes.decode_u32(at + 7)
			e.pos = Vector2(bytes.decode_float(at + 11), bytes.decode_float(at + 15))
			e.target = Vector2(bytes.decode_float(at + 19), bytes.decode_float(at + 23))
			e.follow = bytes.decode_u8(at + 27)
			if not (is_finite(e.pos.x) and is_finite(e.pos.y) and is_finite(e.target.x) \
					and is_finite(e.target.y)) or e.pos.distance_to(e.target) > Config.THROW_RANGE_PX + FLASK_RANGE_SLACK_PX \
					or not slot_or_none(e.follow):
				return s
			at += FLASK_THROW_SIZE
			if e.item.is_empty():
				s.strange += 1
				continue
		elif e.kind == ShotEvent.Kind.SPLASH:
			if at + FLASK_SPLASH_SIZE > bytes.size():
				return s
			e.id = bytes.decode_u32(at + 1)
			e.item = _potion_at(bytes.decode_u8(at + 5))
			e.tick = bytes.decode_u32(at + 6)
			e.pos = Vector2(bytes.decode_float(at + 10), bytes.decode_float(at + 14))
			e.why = bytes.decode_u8(at + 18)
			if e.why >= FLASK_STOPS.size() or not (is_finite(e.pos.x) and is_finite(e.pos.y)):
				return s
			at += FLASK_SPLASH_SIZE
			if e.item.is_empty():
				s.strange += 1
				continue
		elif e.kind == ShotEvent.Kind.BURST:
			if at + BURST_SIZE > bytes.size():
				return s
			e.id = bytes.decode_u32(at + 1)
			e.sub = bytes.decode_u8(at + 5) & BURST_KIND_MASK
			e.flags = bytes.decode_u8(at + 5) & ~BURST_KIND_MASK
			e.owner = bytes.decode_u8(at + 6)
			e.follow = bytes.decode_u8(at + 7)
			e.tick = bytes.decode_u32(at + 8)
			e.pos = Vector2(bytes.decode_float(at + 12), bytes.decode_float(at + 16))
			e.radius = bytes.decode_u8(at + 20)
			e.aim = bytes.decode_u8(at + 21)
			var half: int = bytes.decode_u8(at + 22)
			e.arc_deg = half * 2.0
			if e.sub >= Arena.BurstKind.size() or e.flags == (BURST_BLOW | BURST_WALLED) or not slot_or_none(e.owner) or not slot_or_none(e.follow) or e.radius <= 0.0 \
					or half < 1 or half > 180 or not (is_finite(e.pos.x) and is_finite(e.pos.y)):
				return s
			at += BURST_SIZE
		elif e.kind == ShotEvent.Kind.STRIKE:
			if at + STRIKE_SIZE > bytes.size():
				return s
			e.id = bytes.decode_u32(at + 1)
			e.sub = bytes.decode_u8(at + 5)
			e.owner = bytes.decode_u8(at + 6)
			e.tick = bytes.decode_u32(at + 7)
			e.pos = Vector2(bytes.decode_float(at + 11), bytes.decode_float(at + 15))
			e.radius = bytes.decode_u8(at + 19)
			e.ticks = bytes.decode_u8(at + 20)
			if e.sub > STRIKE_ROOF or not slot_or_none(e.owner) or e.radius <= 0.0 or e.ticks <= 0 \
					or not (is_finite(e.pos.x) and is_finite(e.pos.y)):
				return s
			at += STRIKE_SIZE
		elif e.kind == ShotEvent.Kind.ZONE:
			if at + ZONE_SIZE > bytes.size():
				return s
			e.id = bytes.decode_u32(at + 1)
			e.sub = bytes.decode_u8(at + 5)
			e.owner = bytes.decode_u8(at + 6)
			e.follow = bytes.decode_u8(at + 7)
			e.tick = bytes.decode_u32(at + 8)
			e.pos = Vector2(bytes.decode_float(at + 12), bytes.decode_float(at + 16))
			e.radius = bytes.decode_u8(at + 20)
			e.ticks = bytes.decode_u16(at + 21)
			if e.sub >= Arena.ZoneKind.size() or not slot_or_none(e.owner) or not slot_or_none(e.follow) or e.radius <= 0.0 \
					or e.ticks <= 0 or not (is_finite(e.pos.x) and is_finite(e.pos.y)):
				return s
			at += ZONE_SIZE
		elif e.kind == ShotEvent.Kind.ZONE_END:
			if at + ZONE_END_SIZE > bytes.size():
				return s
			e.id = bytes.decode_u32(at + 1)
			e.tick = bytes.decode_u32(at + 5)
			at += ZONE_END_SIZE
		elif e.kind == ShotEvent.Kind.WARD:
			if at + WARD_SIZE > bytes.size():
				return s
			e.slots = bytes.decode_u16(at + 1)
			e.tick = bytes.decode_u32(at + 3)
			e.ticks = bytes.decode_u16(at + 7)
			e.pct = bytes.decode_u8(at + 9)
			if e.slots == 0 or e.slots >= (1 << Config.MAX_PLAYERS) or e.ticks <= 0 or e.ticks > Skills.max_ward_ticks() \
					or e.pct <= 0 or e.pct > 100:
				return s
			at += WARD_SIZE
		elif e.kind == ShotEvent.Kind.CAST:
			var cast_bytes: int = _get_cast(bytes, at, e)
			if cast_bytes <= 0:
				return s
			at += cast_bytes
		elif e.kind == ShotEvent.Kind.CAST_MARK:
			if at + CAST_MARK_SIZE > bytes.size():
				return s
			e.owner = bytes.decode_u8(at + 1)
			e.sub = bytes.decode_u8(at + 2)
			e.id = bytes.decode_u32(at + 3)
			e.tick = bytes.decode_u32(at + 7)
			if e.owner >= Config.MAX_PLAYERS or e.sub >= CastFoe.size():
				return s
			at += CAST_MARK_SIZE
		elif e.kind == ShotEvent.Kind.NEAR_MISS:
			if at + NEAR_MISS_SIZE > bytes.size():
				return s
			e.owner = bytes.decode_u8(at + 1) & (NEAR_MISS_SLIP - 1)
			e.sub = int(bytes.decode_u8(at + 1) & NEAR_MISS_SLIP > 0)
			e.tick = bytes.decode_u32(at + 2)
			if e.owner >= Config.MAX_PLAYERS:
				return s
			at += NEAR_MISS_SIZE
		elif e.kind == ShotEvent.Kind.FIGHT:
			if at + FIGHT_SIZE > bytes.size():
				return s
			e.sub = bytes.decode_u8(at + 1)
			e.owner = bytes.decode_u8(at + 2)
			e.flags = bytes.decode_u8(at + 3)
			e.count = bytes.decode_u8(at + 4)
			e.ticks = bytes.decode_u32(at + 5)
			for k: int in FightRecord.DID_COUNT:
				e.row.append(bytes.decode_s32(at + FIGHT_ROW_AT + 4 * k))
			if e.sub >= WorldProgress.BOSSES and e.sub != FightRecord.TOMB or e.owner >= Config.MAX_PLAYERS or e.flags > (FIGHT_CALLED | FIGHT_ON) or e.count < 1 or e.count > Config.MAX_PLAYERS \
					or Array(e.row).any(func(n: int) -> bool: return n < 0):
				return s
			at += FIGHT_SIZE
		elif e.kind == ShotEvent.Kind.NOTE:
			if at + NOTE_SIZE > bytes.size():
				return s
			e.sub = bytes.decode_u8(at + 1)  # any: who is told passes over what it does not know
			e.id = bytes.decode_u8(at + 2)
			e.cell = Vector2i(bytes.decode_u16(at + 3), bytes.decode_u16(at + 5))
			if e.cell == Vector2i(NOTE_NOWHERE, NOTE_NOWHERE):
				e.cell = Walls.NO_CELL
			e.count = bytes.decode_u8(at + 7)
			if not valid_map(e.id):
				return s
			at += NOTE_SIZE
		elif is_boss_event(e.kind):
			var size: int = boss_event_size(e.kind)
			if at + size > bytes.size() or not _get_boss_event(bytes, at, e, s.map):
				return s
			at += size  # M12c
		elif is_foe_event(e.kind):
			var bytes_in: int = FOE_EVENT_SIZES[e.kind - ShotEvent.Kind.FOE_BOLT]
			if at + bytes_in > bytes.size() or not _get_foe_event(bytes, at, e, s.map):
				return s
			at += bytes_in  # 2-4a
		else:
			return s
		s.events.append(e)
	s.ok = at == bytes.size()
	return s


## v29: a CAST's bytes with its `n` spots (`aimed`: and whom each is for).
static func cast_size(n: int, aimed: bool) -> int:
	return CAST_SIZE + n * (CAST_SPOT_SIZE + (CAST_FOE_SIZE if aimed else 0))


static func _put_cast(out: PackedByteArray, e: ShotEvent) -> void:
	var at: int = out.size()
	var aimed: bool = e.item == Skills.STAR_RAIN
	var n: int = mini(e.spots.size(), CAST_SPOTS_MAX)
	out.resize(at + cast_size(n, aimed))
	out.encode_u8(at, ShotEvent.Kind.CAST)
	out.encode_u32(at + 1, e.id)
	out.encode_u8(at + 5, Skills.choice_code(e.item))
	out.encode_u8(at + 6, clampi(e.owner, 0, 255))
	out.encode_u32(at + 7, e.tick)
	out.encode_float(at + 11, e.pos.x)
	out.encode_float(at + 15, e.pos.y)
	out.encode_u16(at + 19, angle_code(e.angle))
	out.encode_u8(at + 21, n)
	for i: int in n:
		out.encode_float(at + CAST_SIZE + i * CAST_SPOT_SIZE, e.spots[i].x)
		out.encode_float(at + CAST_SIZE + i * CAST_SPOT_SIZE + 4, e.spots[i].y)
		if aimed:
			out.encode_u8(at + CAST_SIZE + n * CAST_SPOT_SIZE + i * CAST_FOE_SIZE, e.foes[i].x)
			out.encode_u32(at + CAST_SIZE + n * CAST_SPOT_SIZE + i * CAST_FOE_SIZE + 1, e.foes[i].y)


## The CAST at `at` into `e`: how many bytes it was (0: it is none).
static func _get_cast(bytes: PackedByteArray, at: int, e: ShotEvent) -> int:
	if at + CAST_SIZE > bytes.size():
		return 0
	e.id = bytes.decode_u32(at + 1)
	e.item = Skills.choice_coded(bytes.decode_u8(at + 5))
	e.owner = bytes.decode_u8(at + 6)
	e.tick = bytes.decode_u32(at + 7)
	e.pos = Vector2(bytes.decode_float(at + 11), bytes.decode_float(at + 15))
	e.angle = wire_angle(bytes.decode_u16(at + 19))
	var n: int = bytes.decode_u8(at + 21)
	var aimed: bool = e.item == Skills.STAR_RAIN
	var size: int = cast_size(n, aimed)
	if e.item.is_empty() or n < 1 or n > CAST_SPOTS_MAX or at + size > bytes.size() or not slot_or_none(e.owner) \
			or not (is_finite(e.pos.x) and is_finite(e.pos.y)):
		return 0
	for i: int in n:
		var spot: Vector2 = Vector2(bytes.decode_float(at + CAST_SIZE + i * CAST_SPOT_SIZE), bytes.decode_float(at + CAST_SIZE + i * CAST_SPOT_SIZE + 4))
		if not (is_finite(spot.x) and is_finite(spot.y)):
			return 0
		e.spots.append(spot)
		if aimed:
			var foe: int = at + CAST_SIZE + n * CAST_SPOT_SIZE + i * CAST_FOE_SIZE
			if bytes.decode_u8(foe) >= CastFoe.size():
				return 0
			e.foes.append(Vector2i(bytes.decode_u8(foe), bytes.decode_u32(foe + 1)))
	return size


## M12c: whether event kind `kind` is the boss fight's (BOSS_ATTACK to PILLAR; 2-4c: and RISE).
static func is_boss_event(kind: int) -> bool:
	return (kind >= ShotEvent.Kind.BOSS_ATTACK and kind <= ShotEvent.Kind.PILLAR) or kind == ShotEvent.Kind.RISE


## 2-4c: a root rising out of a pool at the saint's call at host tick `tick` at `pos` (its feet), as the wire sends it.
static func rise_event(tick: int, pos: Vector2) -> ShotEvent:
	var e: ShotEvent = ShotEvent.new()
	e.kind = ShotEvent.Kind.RISE
	e.tick = tick
	e.pos = pos
	return e


## M12c: the bytes of a boss event of kind `kind` (its kind byte included).
static func boss_event_size(kind: int) -> int:
	match kind:
		ShotEvent.Kind.BOSS_ATTACK:
			return BOSS_ATTACK_SIZE
		ShotEvent.Kind.BOSS_STOP:
			return BOSS_STOP_SIZE
		ShotEvent.Kind.BOLT:
			return BOLT_SIZE
		ShotEvent.Kind.BOLT_END:
			return BOLT_END_SIZE
		ShotEvent.Kind.CIRCLE:
			return CIRCLE_SIZE
		ShotEvent.Kind.PILLAR:
			return PILLAR_SIZE
		ShotEvent.Kind.RISE:
			return RISE_SIZE
	return 0


## `map`: the map the message is for (2-4c: BOSS_ATTACK's attack goes as its place in that map's boss's list, attack_index).
static func _put_boss_event(out: PackedByteArray, e: ShotEvent, map: int) -> void:
	var at: int = out.size()
	out.resize(at + boss_event_size(e.kind))
	out.encode_u8(at, e.kind)
	match e.kind:
		ShotEvent.Kind.BOSS_ATTACK:
			out.encode_u32(at + 1, e.tick)
			out.encode_u8(at + 5, (attack_index(map, e.sub) & 3) | ((e.face & 3) << 2) | (clampi(e.count, 0, 15) << 4))
			out.encode_float(at + 6, e.pos.x)
			out.encode_float(at + 10, e.pos.y)
			out.encode_u16(at + 14, angle_code(e.angle))
			out.encode_u16(at + 16, angle_code(e.base))
		ShotEvent.Kind.BOSS_STOP:
			out.encode_u32(at + 1, e.tick)
			out.encode_u8(at + 5, e.flags & (BOSS_STOP_ATTACK | BOSS_STOP_FIRE))
		ShotEvent.Kind.BOLT:
			out.encode_u32(at + 1, e.id)
			out.encode_u32(at + 5, e.tick)
			out.encode_float(at + 9, e.pos.x)
			out.encode_float(at + 13, e.pos.y)
			out.encode_u16(at + 17, angle_code(e.angle))
		ShotEvent.Kind.BOLT_END:
			out.encode_u32(at + 1, e.id)
			out.encode_u32(at + 5, e.tick)
			out.encode_float(at + 9, e.pos.x)
			out.encode_float(at + 13, e.pos.y)
			out.encode_u8(at + 17, clampi(e.why, 0, 255))
		ShotEvent.Kind.CIRCLE:
			out.encode_u32(at + 1, e.id)
			out.encode_u32(at + 5, e.tick)
			out.encode_float(at + 9, e.pos.x)
			out.encode_float(at + 13, e.pos.y)
			out.encode_u8(at + 17, clampi(roundi(e.radius), 0, 255))
			out.encode_u8(at + 18, clampi(e.ticks, 0, 255))
		ShotEvent.Kind.PILLAR:
			out.encode_u8(at + 1, clampi(e.id, 0, 255))
			out.encode_u32(at + 2, e.tick)
			out.encode_u8(at + 6, clampi(e.hits, 0, 255))
			out.encode_u8(at + 7, PILLAR_NOT_FALLING if e.falling < 0 else clampi(e.falling, 0, 254))
			out.encode_u8(at + 8, e.flags & 0xFF)
		ShotEvent.Kind.RISE:
			out.encode_u32(at + 1, e.tick)
			out.encode_float(at + 5, e.pos.x)
			out.encode_float(at + 9, e.pos.y)


## M12c: the boss event at `at` on map `map` into `e` (its kind set): false when it is out of range (an attack 0 or a volley without bolts or
## another attack with some, a stop naming nothing, a bolt's why, a circle of radius or telegraph 0, a pillar past PILLARS_MAX, hits past the
## broken state's, dust past the telegraph, rubble that is not broken, players hit without a landing, a NaN; 2-4c: any on a map without a boss,
## a bolt or its end where that map's boss has no volley (the saint), a cross's count that is neither BOSS_CROSS_PLUS nor BOSS_CROSS_X or a count
## on the scatter or the slam or any of the demon's, a RISE off the second dungeon).
static func _get_boss_event(bytes: PackedByteArray, at: int, e: ShotEvent, map: int) -> bool:
	var who: StringName = BossSim.who_on(map)
	if who.is_empty():
		return false  # 2-4c: the surface has no boss
	var volleys: bool = BossSim.attacks_of(who).has(BossSim.Attack.VOLLEY)
	match e.kind:
		ShotEvent.Kind.BOSS_ATTACK:
			e.tick = bytes.decode_u32(at + 1)
			var bits: int = bytes.decode_u8(at + 5)
			e.sub = attack_at(map, bits & 3)
			e.face = (bits >> 2) & 3
			e.count = bits >> 4
			e.pos = Vector2(bytes.decode_float(at + 6), bytes.decode_float(at + 10))
			e.angle = wire_angle(bytes.decode_u16(at + 14))
			e.base = wire_angle(bytes.decode_u16(at + 16))
			var count_ok: bool = (e.count > 0) == (e.sub == BossSim.Attack.VOLLEY)
			if who == BossSim.SAINT:
				count_ok = e.count == 0 if e.sub != BossSim.Attack.CROSS else (e.count == BOSS_CROSS_PLUS or e.count == BOSS_CROSS_X)
			return e.sub != BossSim.Attack.NONE and count_ok and is_finite(e.pos.x) and is_finite(e.pos.y)
		ShotEvent.Kind.BOSS_STOP:
			e.tick = bytes.decode_u32(at + 1)
			e.flags = bytes.decode_u8(at + 5)
			return e.flags != 0 and (e.flags & ~(BOSS_STOP_ATTACK | BOSS_STOP_FIRE)) == 0
		ShotEvent.Kind.BOLT:
			e.id = bytes.decode_u32(at + 1)
			e.tick = bytes.decode_u32(at + 5)
			e.pos = Vector2(bytes.decode_float(at + 9), bytes.decode_float(at + 13))
			e.angle = wire_angle(bytes.decode_u16(at + 17))
			return volleys and is_finite(e.pos.x) and is_finite(e.pos.y)
		ShotEvent.Kind.BOLT_END:
			e.id = bytes.decode_u32(at + 1)
			e.tick = bytes.decode_u32(at + 5)
			e.pos = Vector2(bytes.decode_float(at + 9), bytes.decode_float(at + 13))
			e.why = bytes.decode_u8(at + 17)
			return volleys and e.why < BOLT_STOPS.size() and is_finite(e.pos.x) and is_finite(e.pos.y)
		ShotEvent.Kind.CIRCLE:
			e.id = bytes.decode_u32(at + 1)
			e.tick = bytes.decode_u32(at + 5)
			e.pos = Vector2(bytes.decode_float(at + 9), bytes.decode_float(at + 13))
			e.radius = bytes.decode_u8(at + 17)
			e.ticks = bytes.decode_u8(at + 18)
			return e.radius > 0.0 and e.ticks > 0 and is_finite(e.pos.x) and is_finite(e.pos.y)
		ShotEvent.Kind.PILLAR:
			e.id = bytes.decode_u8(at + 1)
			e.tick = bytes.decode_u32(at + 2)
			e.hits = bytes.decode_u8(at + 6)
			var dust: int = bytes.decode_u8(at + 7)
			e.falling = -1 if dust == PILLAR_NOT_FALLING else dust
			e.flags = bytes.decode_u8(at + 8)
			var broken: int = BossFight.Pillar.hits_per_state() * 3
			var fallen: bool = (e.flags & PILLAR_FALLEN) != 0
			return e.id < PILLARS_MAX and e.hits <= broken and e.falling <= roundi(Config.BOSS_PILLARS["telegraph_ticks"]) \
				and (not fallen or (e.hits == broken and e.falling < 0)) and (e.falling < 0 or e.hits == broken) \
				and ((e.flags & PILLAR_LANDED) != 0 or (e.flags & (PILLAR_BOSS | (PILLAR_PLAYERS_MAX << PILLAR_PLAYERS_SHIFT))) == 0) \
				and ((e.flags & PILLAR_LANDED) == 0 or fallen)
		ShotEvent.Kind.RISE:
			e.tick = bytes.decode_u32(at + 1)
			e.pos = Vector2(bytes.decode_float(at + 5), bytes.decode_float(at + 9))
			return who == BossSim.SAINT and is_finite(e.pos.x) and is_finite(e.pos.y)
	return false


# --- the heretics' events (2-4a, v18) ----------------------------------------------------------------------------

## Whether event kind `kind` is one of the heretics' things (FOE_BOLT to ASH_SHRINE).
static func is_foe_event(kind: int) -> bool:
	return kind >= ShotEvent.Kind.FOE_BOLT and kind <= ShotEvent.Kind.ASH_SHRINE


static func _foe_event(kind: int, id: int, tick: int, pos: Vector2 = Vector2.ZERO) -> ShotEvent:
	var e: ShotEvent = ShotEvent.new()
	e.kind = kind
	e.id = id
	e.tick = tick
	e.pos = pos
	return e


## A crossbow's bolt or a root's spit (`sub`: FoeShot.BOLT, SPIT) as let go, or as it went on when a talent last slowed it or let it be, whenever it is asked for
## (a late joiner gets the original start).
static func foe_bolt_of(b: BossFight.Bolt, sub: int) -> ShotEvent:
	var e: ShotEvent = _foe_event(ShotEvent.Kind.FOE_BOLT, b.id, b.turned if b.turned >= 0 else b.born, b.turned_at if b.turned >= 0 else b.origin)
	e.angle = b.dir.angle()
	e.sub = sub + FoeShot.SLOW_BOLT if b.dragged else sub
	return e


## Its end on host tick `tick`, where it is, why (Bolt.stopped_by; one that stopped by nothing is "gone"; a spit in a bloated one's belly, "foe", goes as one that came to its end:
## a guest sees it splash there).
static func foe_bolt_end_of(b: BossFight.Bolt, tick: int) -> ShotEvent:
	var e: ShotEvent = _foe_event(ShotEvent.Kind.FOE_BOLT_END, b.id, tick, b.pos)
	var why: int = FOE_BOLT_STOPS.find("spent" if b.stopped_by == "foe" else b.stopped_by)
	e.why = why if why >= 0 else FOE_BOLT_STOPS.find("gone")
	if b.stopped_by == "struck":
		e.owner = b.knocked_by
	return e


## A firebomb's bottle as thrown (Arena.bombs).
static func foe_bomb_of(f: Arena.Flask) -> ShotEvent:
	var e: ShotEvent = _foe_event(ShotEvent.Kind.FOE_BOMB, f.id, f.born, f.origin)
	e.target = f.target
	return e


## Where it broke on host tick `tick` (Flask.pos: the body-point height it flew at); `lit`: in the altar light, so nothing burns. The fire it
## leaves is its own GROUND event.
static func foe_bomb_end_of(f: Arena.Flask, tick: int, lit: bool) -> ShotEvent:
	var e: ShotEvent = _foe_event(ShotEvent.Kind.FOE_BOMB_END, f.id, tick, f.pos)
	e.why = FOE_BOMB_STOPS.find("light" if lit else "burst")
	return e


## Burning ground or a corruption pool (`sub`: Ground) as made. `ticks`: it is gone after host tick `tick` + ticks - 1 (a pool starts at age 1 and
## counts to one more: Arena.add_pool).
static func ground_of(g: Arena.Fire, sub: int) -> ShotEvent:
	var e: ShotEvent = _foe_event(ShotEvent.Kind.GROUND, g.id, g.born, g.pos)
	e.radius = g.radius
	e.ticks = g.ticks - 1 if sub != Ground.FIRE else g.ticks
	e.sub = sub
	return e


static func pool_of(g: Arena.Fire) -> ShotEvent:
	return ground_of(g, Ground.BREATH if g.rise > 0 else Ground.POOL)


## It is gone early on host tick `tick` (put out, cleansed, cleared).
static func ground_end_of(g: Arena.Fire, tick: int) -> ShotEvent:
	return _foe_event(ShotEvent.Kind.GROUND_END, g.id, tick)


## A small shrine of the spread (a CorruptionSpread.Source of Kind.SHRINE) still standing, as it is at host tick `tick`.
static func ash_shrine_of(src: CorruptionSpread.Source, tick: int) -> ShotEvent:
	var e: ShotEvent = _foe_event(ShotEvent.Kind.ASH_SHRINE, 0, tick)
	e.cell = src.rect.position
	e.hp = src.hp
	return e


static func _put_foe_event(out: PackedByteArray, e: ShotEvent) -> void:
	var at: int = out.size()
	out.resize(at + FOE_EVENT_SIZES[e.kind - ShotEvent.Kind.FOE_BOLT])
	out.encode_u8(at, e.kind)
	if e.kind == ShotEvent.Kind.ASH_SHRINE:
		out.encode_u32(at + 1, e.tick)
		out.encode_u16(at + 5, clampi(e.cell.x, 0, 65535))
		out.encode_u16(at + 7, clampi(e.cell.y, 0, 65535))
		out.encode_u8(at + 9, clampi(e.hp, 0, 255))
		return
	out.encode_u32(at + 1, e.id)
	out.encode_u32(at + 5, e.tick)
	if e.kind == ShotEvent.Kind.GROUND_END:
		return
	out.encode_float(at + 9, e.pos.x)
	out.encode_float(at + 13, e.pos.y)
	match e.kind:
		ShotEvent.Kind.FOE_BOLT:
			out.encode_u16(at + 17, angle_code(e.angle))
			out.encode_u8(at + 19, clampi(e.sub, 0, 255))
		ShotEvent.Kind.FOE_BOLT_END:
			var whose: int = clampi(e.owner, 0, Config.MAX_PLAYERS - 1) if e.why == FOE_BOLT_STOPS.find("struck") else 0
			out.encode_u8(at + 17, clampi(e.why, 0, 15) | whose << STRUCK_SLOT_SHIFT)
		ShotEvent.Kind.FOE_BOMB_END:
			out.encode_u8(at + 17, clampi(e.why, 0, 255))
		ShotEvent.Kind.FOE_BOMB:
			out.encode_float(at + 17, e.target.x)
			out.encode_float(at + 21, e.target.y)
		ShotEvent.Kind.GROUND:
			out.encode_u8(at + 17, clampi(roundi(e.radius), 0, 255))
			out.encode_u16(at + 18, clampi(e.ticks, 0, 65535))
			out.encode_u8(at + 20, clampi(e.sub, 0, 255))


## The heretics' event at `at` into `e` (its kind set) on map `map`: false when it is out of range (a NaN, a `sub` or a `why` that is none, a
## bottle thrown past the reach Arena._throw_bomb keeps (the THROW check's), a ground of radius 0, of no time or past GROUND_TICKS_MAX, a small
## shrine off the surface, broken or with more HP than one has).
static func _get_foe_event(bytes: PackedByteArray, at: int, e: ShotEvent, map: int) -> bool:
	if e.kind == ShotEvent.Kind.ASH_SHRINE:
		e.tick = bytes.decode_u32(at + 1)
		e.cell = Vector2i(bytes.decode_u16(at + 5), bytes.decode_u16(at + 7))
		e.hp = bytes.decode_u8(at + 9)
		return map == Config.MAP_SURFACE and e.hp >= 1 and e.hp <= Config.ASH_SHRINE_HP
	e.id = bytes.decode_u32(at + 1)
	e.tick = bytes.decode_u32(at + 5)
	if e.kind == ShotEvent.Kind.GROUND_END:
		return true
	e.pos = Vector2(bytes.decode_float(at + 9), bytes.decode_float(at + 13))
	if not (is_finite(e.pos.x) and is_finite(e.pos.y)):
		return false
	match e.kind:
		ShotEvent.Kind.FOE_BOLT:
			e.angle = wire_angle(bytes.decode_u16(at + 17))
			e.sub = bytes.decode_u8(at + 19)
			return e.sub < FoeShot.size()
		ShotEvent.Kind.FOE_BOLT_END:
			e.why = bytes.decode_u8(at + 17) & ((1 << STRUCK_SLOT_SHIFT) - 1)
			var whose: int = bytes.decode_u8(at + 17) >> STRUCK_SLOT_SHIFT
			if e.why != FOE_BOLT_STOPS.find("struck"):
				return e.why < FOE_BOLT_STOPS.size() and whose == 0
			e.owner = whose
			return whose < Config.MAX_PLAYERS
		ShotEvent.Kind.FOE_BOMB_END:
			e.why = bytes.decode_u8(at + 17)
			return e.why < FOE_BOMB_STOPS.size()
		ShotEvent.Kind.FOE_BOMB:
			e.target = Vector2(bytes.decode_float(at + 17), bytes.decode_float(at + 21))
			return is_finite(e.target.x) and is_finite(e.target.y) \
				and e.pos.distance_to(e.target) <= Config.THROW_RANGE_PX + FLASK_RANGE_SLACK_PX
		ShotEvent.Kind.GROUND:
			e.radius = bytes.decode_u8(at + 17)
			e.ticks = bytes.decode_u16(at + 18)
			e.sub = bytes.decode_u8(at + 20)
			return e.radius >= 1.0 and e.ticks >= 1 and e.ticks <= GROUND_TICKS_MAX and e.sub < Ground.size()
	return false


## M9c: a slot byte naming a player (below Config.MAX_PLAYERS) or nobody (NO_SLOT).
static func slot_or_none(slot: int) -> bool:
	return slot == NO_SLOT or (slot >= 0 and slot < Config.MAX_PLAYERS)


# --- the owner's skills (M9c) --------------------------------------------------------------------------

## The skills message for a player whose skill state is `st` at host tick `tick` (SKILLS_SIZE B), moving and up as given: the
## class meter (the herbalist's herbs come with his inventory: his meter is 0), every slot's cooldown (v29: the choice slot's too), the
## meter's rhythms (SkillState: since_hurt, decay_tick, focus_tick, was_moving).
static func encode_skills(tick: int, st: SkillState, moving: bool, alive: bool) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(SKILLS_SIZE)
	out.encode_u32(SKILLS_TICK_AT, tick)
	out.encode_u8(SKILLS_RESOURCE_AT, clampi(st.resource, 0, 255))
	for slot: int in SkillState.SLOT_COUNT:
		out.encode_u16(SKILLS_COOLDOWNS_AT + 2 * slot, clampi(st.cooldown(slot), 0, 65535))
	out.encode_u16(SKILLS_SINCE_HURT_AT, clampi(st.since_hurt, 0, 65535))
	out.encode_u8(SKILLS_DECAY_AT, clampi(st.decay_tick, 0, 255))
	out.encode_u8(SKILLS_FOCUS_AT, clampi(st.focus_tick, 0, 255))
	out.encode_u8(SKILLS_FLAGS_AT, (SKILLS_WAS_MOVING if st.was_moving else 0) | (SKILLS_MOVING if moving else 0) | (SKILLS_ALIVE if alive else 0))
	return out


## The skills message, or ok = false (its size, a meter past the largest cap, a cooldown past the longest skill's (Skills.max_cooldown:
## the choice skills' too), a rhythm past its rule's, an unknown flag).
static func decode_skills(bytes: PackedByteArray) -> SkillsState:
	var k: SkillsState = SkillsState.new()
	if bytes.size() != SKILLS_SIZE:
		return k
	k.tick = bytes.decode_u32(SKILLS_TICK_AT)
	var st: SkillState = k.state
	st.resource = bytes.decode_u8(SKILLS_RESOURCE_AT)
	if st.resource > Skills.max_resource():
		return k
	for slot: int in SkillState.SLOT_COUNT:
		var cd: int = bytes.decode_u16(SKILLS_COOLDOWNS_AT + 2 * slot)
		if cd > Skills.max_cooldown():
			return k
		st.cooldowns[slot] = cd
	st.since_hurt = bytes.decode_u16(SKILLS_SINCE_HURT_AT)
	st.decay_tick = bytes.decode_u8(SKILLS_DECAY_AT)
	st.focus_tick = bytes.decode_u8(SKILLS_FOCUS_AT)
	var flags: int = bytes.decode_u8(SKILLS_FLAGS_AT)
	if st.since_hurt > Config.PALADIN_CONVICTION_DECAY_DELAY_TICKS or st.decay_tick >= maxi(Config.PALADIN_CONVICTION_DECAY_TICKS, 1) \
			or st.focus_tick > maxi(Config.ARCHER_FOCUS_GAIN_TICKS, Config.ARCHER_FOCUS_DRAIN_TICKS) \
			or (flags & ~(SKILLS_WAS_MOVING | SKILLS_MOVING | SKILLS_ALIVE)) != 0:
		return k
	st.was_moving = (flags & SKILLS_WAS_MOVING) != 0
	k.moving = (flags & SKILLS_MOVING) != 0
	k.alive = (flags & SKILLS_ALIVE) != 0
	k.ok = true
	return k


# --- the prayer (M10b) ---------------------------------------------------------------------------------------------

## The prayer message: at most PRAYER_EVENTS_MAX events, each PRAYER_EVENT_SIZES[kind] B (see the class comment). M10-fix: more is
## an error (logged, the newest cut): a snapshot's history past it (some 8 players mashing F through a gather) would draw wrong.
static func encode_prayer(events: Array[PrayerEvent]) -> PackedByteArray:
	var n: int = mini(events.size(), PRAYER_EVENTS_MAX)
	if events.size() > PRAYER_EVENTS_MAX:
		push_error("EVENSONG_NET prayer message cut: %d events, %d sent" % [events.size(), PRAYER_EVENTS_MAX])
	var out: PackedByteArray = PackedByteArray([n])
	for i: int in n:
		var e: PrayerEvent = events[i]
		var at: int = out.size()
		out.resize(at + PRAYER_EVENT_SIZES[e.kind])
		out.encode_u8(at, e.kind)
		out.encode_u32(at + 1, maxi(e.tick, 0))
		at += 5
		match e.kind:
			PrayerEvent.Kind.START:
				out.encode_u8(at, e.number & 0xFF)
				out.encode_u8(at + 1, clampi(e.slot, 0, 255))
				out.encode_u8(at + 2, clampi(e.face, 0, 255))
			PrayerEvent.Kind.JOIN, PrayerEvent.Kind.MEDITATE:
				out.encode_u8(at, clampi(e.slot, 0, 255))
				out.encode_u8(at + 1, clampi(e.face, 0, 255))
			PrayerEvent.Kind.LEAVE, PrayerEvent.Kind.BROKEN:
				out.encode_u8(at, clampi(e.slot, 0, 255))
				out.encode_u8(at + 1, clampi(e.why, 0, 255))
			PrayerEvent.Kind.STOP:
				out.encode_u8(at, clampi(e.why, 0, 255))
			PrayerEvent.Kind.TURN:
				out.encode_u8(at, clampi(e.turn, 0, 255))
				out.encode_u8(at + 1, clampi(e.slot, 0, 255))
				out.encode_u8(at + 2, clampi(e.dir, 0, 255))
			PrayerEvent.Kind.RESULT:
				out.encode_u8(at, clampi(e.turn, 0, 255))
				out.encode_u8(at + 1, clampi(e.why, 0, 255))
			PrayerEvent.Kind.END:
				out.encode_u8(at, clampi(e.lit, 0, 255))
				out.encode_u8(at + 1, clampi(e.participants, 0, 255))
				out.encode_u8(at + 2, clampi(e.pct, 0, 255))
				out.encode_u8(at + 3, clampi(e.faith, 0, 255))
			PrayerEvent.Kind.MEDITATED:
				out.encode_u8(at, clampi(e.slot, 0, 255))
			PrayerEvent.Kind.ZEAL:
				out.encode_u8(at, clampi(e.slot, 0, 255))
				out.encode_u8(at + 1, clampi(e.pct, 0, 255))
				out.encode_u16(at + 2, clampi(e.ticks, 0, 65535))
				out.encode_u8(at + 4, 1 if e.prayer_zeal and e.pct > 0 else 0)
			PrayerEvent.Kind.FOOD:
				out.encode_u8(at, clampi(e.slot, 0, 255))
				out.encode_u8(at + 1, clampi(e.food, 0, 255))
				out.encode_u16(at + 2, clampi(e.ticks, 0, 65535))
	return out


## The prayer message, or ok = false (its size, a kind, a slot that is no player's, a facing, a why, a turn or direction out of
## range, an end past its rule's numbers, a zeal past the longest or with only one of its % and its time; format-29: a food's time past
## FOOD_TICKS_MAX, or only one of its food and its time).
static func decode_prayer(bytes: PackedByteArray) -> PrayerEvents:
	var r: PrayerEvents = PrayerEvents.new()
	if bytes.is_empty():
		return r
	var count: int = bytes.decode_u8(0)
	var at: int = 1
	var max_zeal: int = maxi(Config.PRAYER_ZEAL_TICKS, Config.MEDITATE_ZEAL_TICKS)
	for i: int in count:
		if at + 5 > bytes.size():
			return r
		var e: PrayerEvent = PrayerEvent.new()
		e.kind = bytes.decode_u8(at)
		if e.kind >= PRAYER_EVENT_SIZES.size() or at + PRAYER_EVENT_SIZES[e.kind] > bytes.size():
			return r
		e.tick = bytes.decode_u32(at + 1)
		var f: int = at + 5
		var good: bool = true
		match e.kind:
			PrayerEvent.Kind.START:
				e.number = bytes.decode_u8(f)
				e.slot = bytes.decode_u8(f + 1)
				e.face = bytes.decode_u8(f + 2)
				good = e.slot < Config.MAX_PLAYERS and e.face < 4
			PrayerEvent.Kind.JOIN, PrayerEvent.Kind.MEDITATE:
				e.slot = bytes.decode_u8(f)
				e.face = bytes.decode_u8(f + 1)
				good = e.slot < Config.MAX_PLAYERS and e.face < 4
			PrayerEvent.Kind.LEAVE, PrayerEvent.Kind.BROKEN:
				e.slot = bytes.decode_u8(f)
				e.why = bytes.decode_u8(f + 1)
				good = e.slot < Config.MAX_PLAYERS and e.why < Prayer.LEAVE_WHYS.size()
			PrayerEvent.Kind.STOP:
				e.why = bytes.decode_u8(f)
				good = e.why < Prayer.STOP_WHYS.size()
			PrayerEvent.Kind.TURN:
				e.turn = bytes.decode_u8(f)
				e.slot = bytes.decode_u8(f + 1)
				e.dir = bytes.decode_u8(f + 2)
				good = e.turn < Config.PRAYER_TURNS and e.slot < Config.MAX_PLAYERS and e.dir < 4
			PrayerEvent.Kind.RESULT:
				e.turn = bytes.decode_u8(f)
				e.why = bytes.decode_u8(f + 1)
				good = e.turn < Config.PRAYER_TURNS and e.why < Prayer.ANSWER_WHYS.size()
			PrayerEvent.Kind.END:
				e.lit = bytes.decode_u8(f)
				e.participants = bytes.decode_u8(f + 1)
				e.pct = bytes.decode_u8(f + 2)
				e.faith = bytes.decode_u8(f + 3)
				good = e.lit <= Config.PRAYER_TURNS and e.participants >= 1 and e.participants <= Config.MAX_PLAYERS \
					and e.pct <= 100 and e.faith <= Skills.max_resource()
			PrayerEvent.Kind.MEDITATED:
				e.slot = bytes.decode_u8(f)
				good = e.slot < Config.MAX_PLAYERS
			PrayerEvent.Kind.ZEAL:
				e.slot = bytes.decode_u8(f)
				e.pct = bytes.decode_u8(f + 1)
				e.ticks = bytes.decode_u16(f + 2)
				var from: int = bytes.decode_u8(f + 4)
				e.prayer_zeal = from == 1
				good = e.slot < Config.MAX_PLAYERS and e.pct <= 100 and e.ticks <= max_zeal and (e.pct == 0) == (e.ticks == 0) \
					and from <= 1 and (from == 0 or e.pct > 0)
			PrayerEvent.Kind.FOOD:
				e.slot = bytes.decode_u8(f)
				e.food = bytes.decode_u8(f + 1)
				e.ticks = bytes.decode_u16(f + 2)
				good = e.slot < Config.MAX_PLAYERS and e.ticks <= FOOD_TICKS_MAX and (e.food == 0) == (e.ticks == 0)
		if not good:
			return r
		r.events.append(e)
		at += PRAYER_EVENT_SIZES[e.kind]
	r.ok = at == bytes.size()
	return r


# --- the creatures and the collection (M11c) -----------------------------------------------------------------------------------------

## Creature kinds in table order: a creature's kind on the wire is its index here.
static func creature_kind_at(index: int) -> StringName:
	var kinds: Array = Config.CREATURES.keys()
	if index < 0 or index >= kinds.size():
		return &""
	var k: StringName = kinds[index]
	return k


static func creature_kind_index(kind: StringName) -> int:
	return Config.CREATURES.keys().find(kind)


## Creature `c` as it goes out; `holder` = the slot of the archer whose snare holds it (NO_SLOT = nobody).
static func creature_of(c: CreatureSim, holder: int) -> CreatureState:
	var e: CreatureState = CreatureState.new()
	e.id = c.id
	e.kind = c.kind
	e.pos = c.pos
	e.facing = c.facing
	e.walking = c.walking
	e.state = c.state
	e.hp = c.hp
	e.flash = c.flash_ticks
	e.poisoned = c.poisoned()
	e.stunned = c.stunned()
	e.slowed = c.slowed()
	e.refused = c.alive() and c.refused_ticks > 0
	e.holder = holder if c.held() else NO_SLOT
	return e


## A batch of `creatures` (at most CREATURE_BATCH_MAX, the first ones) at host tick `tick`.
static func encode_creatures(tick: int, creatures: Array[CreatureState]) -> PackedByteArray:
	var n: int = mini(creatures.size(), CREATURE_BATCH_MAX)
	var out: PackedByteArray = PackedByteArray()
	out.resize(CREATURE_HEADER + CREATURE_SIZE * n)
	out.encode_u32(0, tick)
	out.encode_u8(4, n)
	for i: int in n:
		var e: CreatureState = creatures[i]
		var at: int = CREATURE_HEADER + CREATURE_SIZE * i
		out.encode_u16(at, e.id & 0xFFFF)
		out.encode_u16(at + 2, clampi(roundi(e.pos.x * CREATURE_POS_UNITS), 0, 65535))
		out.encode_u16(at + 4, clampi(roundi(e.pos.y * CREATURE_POS_UNITS), 0, 65535))
		out.encode_u8(at + 6, (e.facing & 3) | (4 if e.walking else 0) | ((e.state & 7) << 3))
		out.encode_u8(at + 7, (creature_kind_index(e.kind) & CREATURE_KIND_MASK) | (CREATURE_POISONED if e.poisoned else 0) \
			| (CREATURE_STUNNED if e.stunned else 0) | (CREATURE_SLOWED if e.slowed else 0) | (CREATURE_REFUSED if e.refused else 0))
		out.encode_u8(at + 8, clampi(e.hp, 0, 255))
		out.encode_u8(at + 9, clampi(e.flash, 0, 15) | (((e.holder + 1) & 15) << 4 if e.holder != NO_SLOT else 0))
	return out


## The batch, or ok = false (size, count, a kind, a state, a flag or an id out of range, HP past its kind's, ids twice, a mark on a corpse).
static func decode_creatures(bytes: PackedByteArray) -> CreatureBatch:
	var b: CreatureBatch = CreatureBatch.new()
	if bytes.size() < CREATURE_HEADER:
		return b
	var count: int = bytes.decode_u8(4)
	if count > CREATURE_BATCH_MAX or bytes.size() != CREATURE_HEADER + CREATURE_SIZE * count:
		return b
	b.tick = bytes.decode_u32(0)
	var ids: Dictionary[int, bool] = {}
	for i: int in count:
		var at: int = CREATURE_HEADER + CREATURE_SIZE * i
		var e: CreatureState = CreatureState.new()
		e.id = bytes.decode_u16(at)
		e.pos = Vector2(bytes.decode_u16(at + 2), bytes.decode_u16(at + 4)) / CREATURE_POS_UNITS
		var flags: int = bytes.decode_u8(at + 6)
		e.facing = flags & 3
		e.walking = (flags & 4) != 0
		e.state = (flags >> 3) & 7
		var bits: int = bytes.decode_u8(at + 7)
		e.kind = creature_kind_at(bits & CREATURE_KIND_MASK)
		e.poisoned = (bits & CREATURE_POISONED) != 0
		e.stunned = (bits & CREATURE_STUNNED) != 0
		e.slowed = (bits & CREATURE_SLOWED) != 0
		e.refused = (bits & CREATURE_REFUSED) != 0
		e.hp = bytes.decode_u8(at + 8)
		var last: int = bytes.decode_u8(at + 9)
		e.flash = last & 15
		var who: int = last >> 4
		e.holder = who - 1 if who > 0 else NO_SLOT
		if e.id == 0 or ids.has(e.id) or (flags & 0xC0) != 0 or (bits & ~(CREATURE_KIND_MASK | CREATURE_MARKS)) != 0 or e.kind.is_empty() \
				or e.state >= CreatureSim.STATE_NAMES.size() or e.flash > Config.HIT_FLASH_TICKS or who > Config.MAX_PLAYERS:
			return b
		var full: int = Config.CREATURES[e.kind]["hp"]
		var dead: bool = e.state == CreatureSim.State.DEAD
		if e.hp > full or dead != (e.hp == 0) or (dead and ((bits & CREATURE_MARKS) != 0 or e.walking or e.holder != NO_SLOT)):
			return b
		ids[e.id] = true
		b.creatures.append(e)
	b.ok = true
	return b


## The collection's block of a snapshot for `col` (COLLECTION_SIZE).
static func encode_collection(col: Collection) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(COLLECTION_SIZE)
	out.fill(0)
	var registered: PackedByteArray = col.bits()
	for i: int in registered.size():
		out[i] = registered[i]
	for i: int in Collection.ROWS:
		out.encode_u16(COLLECTION_COUNTS_AT + 2 * i, col.count_at(i))
	out.encode_u32(COLLECTION_KILLS_AT, col.kills)
	for i: int in Collection.CLASSES:
		out[COLLECTION_CHOSEN_AT + i] = col.chosen_at(i)
	return out


## The collection's block, or ok = false (its size, an entry the table does not have; format-29: a count on a row the table does not have, a
## chosen skill its class has not, Collection.choice_known).
static func decode_collection(bytes: PackedByteArray) -> CollectionState:
	var c: CollectionState = CollectionState.new()
	if bytes.size() != COLLECTION_SIZE:
		return c
	c.bits = bytes.slice(0, COLLECTION_COUNTS_AT)
	c.kills = bytes.decode_u32(COLLECTION_KILLS_AT)
	c.chosen = bytes.slice(COLLECTION_CHOSEN_AT, COLLECTION_SIZE)
	c.ok = Collection.bits_known(c.bits)
	c.counts.resize(Collection.ROWS)
	for i: int in Collection.ROWS:
		c.counts[i] = bytes.decode_u16(COLLECTION_COUNTS_AT + 2 * i)
		if c.counts[i] != 0 and Collection.row_at(i).is_empty():
			c.ok = false
	for i: int in Collection.CLASSES:
		if not Collection.choice_known(i, c.chosen[i]):
			c.ok = false
	return c


## format-29: the collection message for `col` naming `rows` (row numbers of its table, ascending: Collection.all_rows for someone who just
## arrived, Collection.rows_differing after a change).
static func encode_rows(col: Collection, rows: PackedInt32Array) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.resize(ROWS_HEADER_SIZE + ROWS_ROW_SIZE * rows.size())
	out.fill(0)
	out.encode_u32(0, col.kills)
	for i: int in Collection.CLASSES:
		out[ROWS_CHOSEN_AT + i] = col.chosen_at(i)
	out[ROWS_COUNT_AT] = rows.size()
	var registered: PackedByteArray = col.bits()
	for k: int in rows.size():
		var at: int = ROWS_HEADER_SIZE + ROWS_ROW_SIZE * k
		out[at] = rows[k] | (ROW_REGISTERED if Collection.bit_of(registered, rows[k]) else 0)
		out.encode_u16(at + 1, col.count_at(rows[k]))
	return out


## format-29: the collection message, or ok = false (its size, rows that do not ascend (so none twice), a chosen skill its class has not). A row
## this build's table does not have (a later build's, which only ever adds at the end) is passed over, and the rest is taken.
static func decode_rows(bytes: PackedByteArray) -> RowsState:
	var c: RowsState = RowsState.new()
	if bytes.size() < ROWS_HEADER_SIZE or bytes.size() != ROWS_HEADER_SIZE + ROWS_ROW_SIZE * bytes.decode_u8(ROWS_COUNT_AT):
		return c
	c.kills = bytes.decode_u32(0)
	c.chosen = bytes.slice(ROWS_CHOSEN_AT, ROWS_COUNT_AT)
	for i: int in Collection.CLASSES:
		if not Collection.choice_known(i, c.chosen[i]):
			return c
	var last: int = -1
	for k: int in bytes.decode_u8(ROWS_COUNT_AT):
		var at: int = ROWS_HEADER_SIZE + ROWS_ROW_SIZE * k
		var row: int = bytes.decode_u8(at) & ~ROW_REGISTERED
		if row <= last:
			return c
		last = row
		if Collection.row_at(row).is_empty():
			continue
		c.rows.append(row)
		c.registered.append(1 if (bytes.decode_u8(at) & ROW_REGISTERED) != 0 else 0)
		c.counts.append(bytes.decode_u16(at + 1))
	c.ok = true
	return c


## format-29: a world message's size with `lanes` lanes' money and `villagers` villagers' favours in it.
static func world_size(lanes: int, villagers: int) -> int:
	return WORLD_SIZE_MIN + 2 * lanes + villagers


## format-29: the villagers served on `progress`'s day as the world message's bits (bit i = VillagerTalk.IDS[i]; someone the table has
## not has no bit).
static func served_bits(progress: WorldProgress) -> int:
	var bits: int = 0
	if progress == null:
		return bits
	for i: int in VillagerTalk.IDS.size():
		if progress.served.has(VillagerTalk.IDS[i]):
			bits |= 1 << i
	return bits


## format-29: the favours the villagers have had as the world message's list: one of VillagerTalk.IDS a byte, in its order, up to the last
## who has had any (nobody: empty). Behind them all the bell tower's number (Belfry.number), once it has begun.
static func tale_list(progress: WorldProgress) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	if progress == null:
		return out
	for i: int in VillagerTalk.IDS.size() + 1:
		var n: int = clampi(progress.tale(VillagerTalk.IDS[i]), 0, WorldProgress.TALE_MAX) if i < VillagerTalk.IDS.size() else Belfry.number(progress)
		if n > 0:
			out.resize(i + 1)
			out[i] = n
	return out


## The money the merchant bought today as the world message's list: one number a lane in Config.SHOP_LANES' order, up to the last with any (nothing
## bought: empty; a name the table has not is not sent).
static func lane_list(progress: WorldProgress) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	var i: int = 0
	for lane: StringName in Config.SHOP_LANES:
		var spent: int = progress.bought.get(lane, 0) if progress != null else 0
		i += 1
		if spent > 0:
			out.resize(i)
			out[i - 1] = mini(spent, WorldProgress.SOLD_MAX)
	return out


## M12c: the world message: progress `progress` (null = tier 0, nothing defeated). format-29: without the collection (encode_rows).
## 2-4a: the surface's clock `day` as it stands after host tick `tick`. format-29: and the day's cells (null = the first day, nobody served,
## no favours, no road), the lanes' money up to the last that has any (lane_list). format-29: `called` the bosses that lie called back (bit i:
## WorldProgress.BOSS_*; the sender's fights know, not the progress), and beside each the classes that paid for its call; `relics`: WorldProgress.relic_places.
static func encode_world(progress: WorldProgress, tick: int, day: DayClock, called: int, set_out: int = 0, lamps: int = 0,
		relics: int = 0) -> PackedByteArray:
	var tales: PackedByteArray = tale_list(progress)
	var lanes: PackedInt32Array = lane_list(progress)
	var out: PackedByteArray = PackedByteArray()
	out.resize(world_size(lanes.size(), tales.size()))
	out.encode_u8(WORLD_TIER_AT, progress.altar_tier if progress != null else 0)
	out.encode_u8(WORLD_DEFEATED_AT, (DEFEATED_LEADER if progress != null and progress.boss_defeated else 0)
		| (DEFEATED_SAINT if progress != null and progress.boss2_defeated else 0)
		| (DEFEATED_THIRD if progress != null and progress.boss3_defeated else 0))
	for i: int in WorldProgress.BOSSES:
		out.encode_u8(WORLD_BOSSES_AT + i * WORLD_BOSS_SIZE, (WORLD_BOSS_CALLED if (called & (1 << i)) != 0 else 0)
			| WorldProgress.relic_at(relics, WorldProgress.RELICS[i]) << WORLD_BOSS_RELIC_SHIFT)
		out.encode_u16(WORLD_BOSSES_AT + i * WORLD_BOSS_SIZE + 1, progress.paid_by(i) if progress != null else 0)
	out.encode_u32(WORLD_TICK_AT, tick)
	out.encode_u32(WORLD_CLOCK_AT, day.ticks | (CLOCK_PINNED if day.pinned else 0))
	out.encode_u32(WORLD_DAY_AT, progress.day if progress != null else 1)
	out.encode_u8(WORLD_DAY_TIER_AT, progress.day_tier if progress != null else 0)
	out.encode_u16(WORLD_SERVED_AT, served_bits(progress))
	var at: int = WORLD_LANES_AT
	out.encode_u8(at, lanes.size())
	for i: int in lanes.size():
		out.encode_u16(at + 1 + 2 * i, lanes[i])
	at += 1 + 2 * lanes.size()
	out.encode_u8(at, tales.size())
	for i: int in tales.size():
		out.encode_u8(at + 1 + i, tales[i])
	at += 1 + tales.size()
	out.encode_u16(at, progress.road if progress != null else 0)
	out.encode_u16(at + WORLD_ROAD_SIZE, clampi(set_out, 0, 0xFFFF))
	out.encode_u16(at + WORLD_ROAD_SIZE + WORLD_PILGRIM_SIZE, (lamps & (WORLD_HARE - 1)) | (WORLD_HARE if LostHare.lives(progress) else 0)
		| (WORLD_HELP if LampHelp.goes(progress) else 0))
	return out


## M12c: the world message, or ok = false (its size, a tier past Config.ALTAR_TIER_MAX, a defeated bit that is no boss's; 2-4a: an hour past
## the day's end). format-29: its size is walked by its two counts (too short for its fixed cells, for the lanes it counts or for the
## villagers it counts, or a byte after its end: not one), and a day that is none (0, past WORLD_DAY_MAX), a day's tier past the altar's
## most, a served bit or a favour of a villager VillagerTalk.IDS has not, a last favour of 0 (the list ends at the last who has had any), and
## the same of the lanes: one more than Config.SHOP_LANES has, a last one of 0.
## format-29: a boss's first byte with a bit that is neither its call nor its relic's, a paying class Config.CLASSES has not.
static func decode_world(bytes: PackedByteArray) -> WorldState:
	var w: WorldState = WorldState.new()
	if bytes.size() < WORLD_SIZE_MIN:
		return w
	w.tier = bytes.decode_u8(WORLD_TIER_AT)
	var bosses: int = bytes.decode_u8(WORLD_DEFEATED_AT)
	w.defeated = (bosses & DEFEATED_LEADER) != 0
	w.saint_defeated = (bosses & DEFEATED_SAINT) != 0
	w.third_defeated = (bosses & DEFEATED_THIRD) != 0
	var cells: bool = true
	for i: int in WorldProgress.BOSSES:
		var call: int = bytes.decode_u8(WORLD_BOSSES_AT + i * WORLD_BOSS_SIZE)
		w.paid[i] = bytes.decode_u16(WORLD_BOSSES_AT + i * WORLD_BOSS_SIZE + 1)
		if (call & WORLD_BOSS_CALLED) != 0:
			w.called |= 1 << i
		var relic: int = call >> WORLD_BOSS_RELIC_SHIFT
		w.relics |= relic << i * WorldProgress.RELIC_BITS
		cells = cells and relic <= (0 if WorldProgress.RELICS[i].is_empty() else WorldProgress.RELIC_LIES | WorldProgress.RELIC_STORED) and (w.paid[i] & ~WorldProgress.class_bits()) == 0
	w.tick = bytes.decode_u32(WORLD_TICK_AT)
	var clock: int = bytes.decode_u32(WORLD_CLOCK_AT)
	w.pinned = (clock & CLOCK_PINNED) != 0
	w.clock = clock & ~CLOCK_PINNED
	w.day = bytes.decode_u32(WORLD_DAY_AT)
	w.day_tier = bytes.decode_u8(WORLD_DAY_TIER_AT)
	w.served = bytes.decode_u16(WORLD_SERVED_AT)
	var at: int = WORLD_LANES_AT
	var lanes: int = bytes.decode_u8(at)
	at += 1
	if at + 2 * lanes + 1 + WORLD_TAIL_SIZE > bytes.size():
		return w  # not the lanes it counts, the villagers' count and the road's end
	for i: int in lanes:
		w.bought.append(bytes.decode_u16(at + 2 * i))
	at += 2 * lanes
	var villagers: int = bytes.decode_u8(at)
	at += 1
	if at + villagers + WORLD_TAIL_SIZE != bytes.size():
		return w  # not the villagers it counts and the road's end, or a byte after it
	w.tales = bytes.slice(at, at + villagers)
	w.road = bytes.decode_u16(at + villagers)
	w.set_out = bytes.decode_u16(at + villagers + WORLD_ROAD_SIZE)
	var last: int = bytes.decode_u16(at + villagers + WORLD_ROAD_SIZE + WORLD_PILGRIM_SIZE)
	w.lamps = last & (WORLD_HARE - 1)
	w.hare = (last & WORLD_HARE) != 0
	w.help = (last & WORLD_HELP) != 0
	w.ok = w.tier <= Config.ALTAR_TIER_MAX and (bosses & ~(DEFEATED_LEADER | DEFEATED_SAINT | DEFEATED_THIRD)) == 0 and cells \
		and w.clock < DayClock.cycle() \
		and w.day >= 1 and w.day <= WORLD_DAY_MAX and w.day_tier <= Config.ALTAR_TIER_MAX \
		and (w.served >> VillagerTalk.IDS.size()) == 0 and villagers <= VillagerTalk.IDS.size() + 1 and Belfry.is_number(w.tale_at(VillagerTalk.IDS.size())) \
		and (villagers == 0 or w.tales[villagers - 1] != 0) and lanes <= Config.SHOP_LANES.size() and (lanes == 0 or w.bought[lanes - 1] != 0)
	return w


## M6b: the potion at item index `index` (&"" when it is no potion).
static func _potion_at(index: int) -> StringName:
	var id: StringName = ItemDB.id_at(index) if index < ItemDB.count() else &""
	return id if not id.is_empty() and Potions.is_potion(id) else &""


## A HAND's villager byte: his place in VillagerTalk.IDS, or, for his share of the bell tower (Belfry), so many places past the table's end.
static func hand_slot(id: StringName, share: bool = false) -> int:
	return VillagerTalk.IDS.find(id) + (VillagerTalk.IDS.size() if share else 0)


static func hand_is_share(f: InputFrame) -> bool:
	return f.op == Op.HAND and f.slot >= VillagerTalk.IDS.size()


static func hand_to(f: InputFrame) -> StringName:
	return VillagerTalk.IDS[f.slot % VillagerTalk.IDS.size()]
