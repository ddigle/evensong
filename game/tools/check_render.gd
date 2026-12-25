extends SceneTree
## Windowed render check: what the GPU actually draws (needs a renderer, so not part of the
## headless tests). Run from the repo root in a desktop session (a window opens for a few seconds):
##
##   godot --path game --script res://tools/check_render.gd [-- --out=build/render_check] [--save] [--only=<part,...>]
##
## Parts (each prints "EVENSONG_RENDER <part> ok|FAIL ..."):
##   ground   every screen pixel around the altar (480x270, the whole safe-zone disc and its
##            surroundings): lit (evening on / off colour ratio) exactly where the ground light
##            texel is lit (LightGen.light_at = texture, which test_light.gd checks against
##            is_in_safe_zone() texel by texel). Reports the ring of pixels within the edge band
##            +/- 8 px separately. Nothing lit outside the radius, the inner disc fully lit.
##   flames   the 81 flame pixels show the lit art colours exactly with the evening on (unshaded).
##   actor    a character standing on the radius: each of its pixels is lit exactly where
##            is_in_safe_zone(pixel centre) (hard actor light, no dither on the body).
##   rig      5 classes x 4 directions x (walk 6 + idle 4 frames + the 8 body actions' 55 frames, M2a),
##            evening off: the screen equals the background plus a CPU composite of the sheets (layer
##            order, re-pivot + anchors, west mirror, 64 action cells on the feet, the held signature
##            hidden), pixel for pixel.
##   items    (M2b) the gatherables and a drop on screen, evening off: the screen equals the screen
##            without them plus each one's art (world picture / icon) on its tile, pixel for pixel.
##   wild_net (M11c) a host's creatures, the rare zone and the collection panel drawn by a client from the wire: the host's picture to the
##            pixel (a batch, a snapshot, a collection message).
##   boss     (M12a) evening off on the quiet spot: the heretic leader's view (BossView; M12 boss art: its own six sheets, the fire's
##            glow drawn over the body, its shadow, marks and light hidden) for every frame of its six sheets (the hurt sheet's 0-2: what
##            a hit shows) in four directions equals the background plus the cell cut from the sheet's PNG file (the cell sizes and feet
##            written here) on the feet (west mirrored), pixel for pixel; the four pillar pictures on their tiles (PillarArt) pixel for
##            pixel; the HUD's boss bar (frame, fill, the mitre, the phase pips) on its exact pixels. Then in the dark dungeon (darkness
##            on): the cleave's wedge, a burning circle and a fire bolt (BossFightView) keep their own colours where they are drawn
##            (unshaded) while the floor stays dark; the boss standing south: every glow pixel of its frame in the sheet's colour, the rest
##            of it dark, its light brightening the floor beside its flame more than as far on the other side; the standing shrine's
##            demon-orange flames glow in the dark (their glow pixels unshaded). Then the surface altar at tier 1:
##            candA's lit picture on its shifted place (evening off, pixel for pixel) and, with the evening on, a ground pixel 8 tiles out
##            lit at tier 1 and not at tier 0.
##   m12b     (M12b) the altar at tier 1 around its middle (480x270): every screen pixel lit (evening on / off ratio) exactly where the
##            9-tile ground light's texel is (the M1 ground rule at tier 1: none outside 144 px), candA's 97 flame pixels in their art colours
##            with the evening on and off; candA's nine prayer lamps during a prayer (lit, not yet, soot, ember, out, guttering: the boxes
##            of the covered ones = candA's unlit picture but for the drawn marks, the flames unshaded at evening, nothing else changed, its
##            own picture after); the dark dungeon's standing shrine: its three flame rects show the demon palette and no candle gold, the
##            wall torches' flames on the same screen candle gold and no demon colour; a breaking pillar's dust ring (its dots every 2 px on
##            the fall circle and the ring closing in, unshaded, the pillar and the boss hidden) in the dust colour on the dark floor;
##            M12c-fix: a cracked and a badly cracked pillar in the dark with their glints shown and hidden: the glints change only their
##            own pixels, each brighter, more pixels the second state.
##   ysort    overlapping characters and a character behind / in front of the altar: the one with
##            the lower feet (and the altar by its footprint bottom) is drawn on top. Two more walk
##            into the altar's west and east faces (Movement, side clearance) and stand behind it:
##            none of their pixels may fall on the altar art (nothing of them hidden).
##   cave     (M3a) the seed-1 dungeon around its arrival room, darkness off, its entities hidden,
##            walls partly mined (crack stages 1-3 on faced and side walls, a broken tile): the screen
##            equals a CPU composite of the cliff tiles each display cell has (CaveView.drawn_at) plus
##            the ore and crack overlays, pixel for pixel. The surface world is hidden meanwhile.
##   dark     (M3a) the dungeon's darkness with one placed torch (the other lights off, the other
##            entities hidden): pixels farther than the torch radius stay dark (darkness on / off ratio),
##            pixels in its inner step are lit; the torch's spot is not the safe zone (light only).
##   cave_net (M3b) the dungeon as a session client gets it: the host's seed-1 dungeon mined with the
##            real rules (Mining.strike: a miner's 3x3 cracked and another broken, a common player's
##            cracks at stages 2 and 3), applied edit by edit to the host's view; a client world built
##            from a map snapshot taken half way (WorldSnapshot, Receiver.finish for the dungeon) gets the
##            rest as live edits. Both screens (darkness off, entities hidden) must be the same pixels,
##            and equal the CPU composite of the client's data (tiles + ore and crack overlays).
##   heretic  (M4a) the heretic's five sheets, every frame, facing south / east / north / west, evening off:
##            the screen equals the background plus the CPU composite (the sheet cell for the row, the
##            feet on the node: a 32 cell's (16, 32), a 64 cell's (32, 48), west = east mirrored), pixel
##            for pixel; then a hurt heretic's HP bar (unshaded) on its exact pixels.
##   bars     (M4a) the HUD's HP and stamina bars and the respawn countdown digits for set vitals: their
##            exact pixels (frame, filled part, the rest). The rig part above covers the players' hurt
##            and death poses (shown like actions, the signature hidden on the death frames).
##   combat_net (M4b) what a session client draws of the host's combat: heretics in every state (a wind-up,
##            a hurt one with its HP bar and hit flash, a dying one, a walking one), an arrow and a bolt in the
##            air and a downed player with its bleed-out and revive bars, drawn by the host's CombatView from
##            its arena, then by a client's from what the wire carries (an enemy batch, shot events, the
##            player's state with its vitals block, decoded into a NetCombat and a Player, sampled at the
##            batch's tick): both screens must be the same pixels, and the heretics, shots and bars must be
##            there (the screen differs from the background).
##   crafting (M6a) the crafting panel open for a herbalist who may brew all six recipes, then for a paladin
##            (four rows dimmed): every opaque pixel it draws on its exact place (the frames, the station icon
##            and the underline, each row's input and output slot frames and icons, the arrows, the herbalist
##            marks, the selected row's gold frame); dimmed rows' icons darker than the icon colours.
##   potions  (M6a) evening off, on one screen: an alchemy table placed through the world's edits, a poisoned
##            heretic (its sheet frame and the poison mark), a thrown bottle half way (the potion icon on its
##            arc) and two splashes (frames 0 and 1): the screen equals the background plus their CPU
##            composites, pixel for pixel; (M6-fix) with the evening on, the bottle's and the splashes' pixels still
##            their own colours (unshaded) while the ground around them darkens; then a player's buff and poison
##            marks over its head and the HUD's effect icons and time-left bars on their exact pixels.
##   potions_net (M6b) what a session client draws of the host's potions: a real host arena (logging on) where a
##            herbalist threw two bottles (one broke a few ticks ago: its splash; one in the air) at a poisoned
##            heretic, and a player with a buff and a poison; drawn by the host's CombatView and Player, then by a
##            client from the wire (the enemy batch with the poison flag, the thrown / broke events, the player's
##            state with its effects block) sampled at the host's tick: the same pixels, with the bottle, the splash
##            and the marks there. Then the crafting panel a client opens at a table that came in a world snapshot,
##            for the inventory that came in an inventory message: the same pixels as the panel opened offline.
##   fields   (M5a) evening off, around the altar: lit grass tilled (floor edits) next to the M1 soil patches, the entities
##            hidden: the ground equals a CPU composite of the tile each display cell shows, read from the PNG files
##            (soil drawn as soil). Then crops of the three kinds at stages 0..4 and withered, some wet, and wet bare
##            soil: the screen equals that ground plus the wet quarters (each wet tile = the four quarters around its
##            vertex of the watered copies of the tiles those display cells show, read from the watered PNGs) and the
##            crops (their sheet cell on the tile, the mound recoloured to the dry / watered soil by a table written out
##            here), pixel for pixel. Then with the evening on: the wet and crop pixels well inside the light stay lit
##            (the wet patches on the ground's light layer, the crops on the actors').
##   purify   (M5b) evening off, at a corruption zone's edge, the entities hidden: a finished channel's tiles purified
##            through the world's edits; the ground equals the CPU composite of the tiles the display cells show, read from
##            the PNG files (the purified tiles drawn as grass, the zone's new edge from the grass <-> ash set). Then the
##            purification's first frame: that ground plus each purified tile's ash smear (the 04-env decal PNG, centred
##            in its tile, chosen by the rule written out here) and its gold outline (the tile's border pixels), pixel for
##            pixel; with the evening on the gold stays its colour (unshaded) and the smears darken (the ground's light).
##            Then a channel's motes at its last tick: 16 gold 2x2 motes (ivory top-left) on the ring at (radius + 0.5)
##            tiles, positions written out here, exactly those pixels changed, with the evening on.
##   altar    (M5b) the altar moved 13 tiles west through the world's edits: around its new place, every screen pixel lit
##            (evening on / off ratio) exactly where the new zone's ground light texel is lit (the old place, on screen,
##            dark); the flames there unshaded. Then a player carrying the altar: the mark over its head on its exact
##            pixels (the character map written out here) and unshaded; the place ghost's outline and light-edge dots in
##            gold (allowed) and deep red (refused) on their exact pixels. The altar goes back home afterwards.
##   fields_net (M5c) what a session client draws of the host's fields, purification and carried altar: the host's
##            world farmed with the real rules (Farm: tilled, planted by four classes, watered, grown), a client world from a
##            surface snapshot taken half way, the rest as live edits (the altar lifted and put down 13 tiles west, so the
##            fields wither; a channel's purification at the north zone's edge, flashing on the client from its edits);
##            the host's carrier and channelling paladin and the client's copies of them from a state batch (the carrier
##            bit, the channel in the action bits) with the channel's motes. Around the old fields and at the zone's edge
##            both screens are the same pixels and differ from the bare world.
##   stations (M7a) evening off, the workbench, the anvil, the relic bench and the storage chest put down through the world's
##            edits: the screen equals the background plus each picture at a place written out here (centred on its
##            footprint, its last opaque row on the footprint's last pixel row) and the relic bench's flame (frame 0, held)
##            at (37, -4) of its picture, pixel for pixel.
##   gear_hud (M7a) the HUD's durability bars on worn tier-1 gear (gold, amber, rust, broken; none when full) and the armour
##            slot with the worn piece and its bar, on their exact pixels (colours and rules written out here).
##   m7_panels (M7a) the chest panel over the open inventory (its place, frames, header, slots, icons, counts, a worn bow's
##            bar) and the anvil's crafting panel with one-, two- and three-input rows and the repair row of a worn sword
##            (the widened panel's place, the slots and arrows at the layout written out here), every opaque pixel. M7-rf:
##            the repair row shows by default (the human's decision) and its material's count digit "2" (anyone's higher
##            cost) on its exact pixels.
##   builds   (M7b) evening off, the entities hidden: built pieces put down through the world's edits (a room of stone walls
##            with a closed door and floor pieces inside, an open door, an L, a vertical run, a lone wall, a pair): the
##            screen equals the background plus a CPU composite from the build sheet PNG by the sheet's assembly rule written
##            out here (floor pieces first by the variant rule; then row by row from the north: each wall's top by its
##            neighbour mask, its inner corner dots, its face from the tile below's top when that is no wall, its kind by the
##            west / east neighbours' faces, a door's face the door), pixel for pixel. M7-rf: the floor pieces are their own
##            layer and the room's walls and closed door stand on them (under the whole room), an open door and its doorway
##            over them; then the north wall's middle taken down (the floor piece under it shows, the composite again), and
##            at the end everything taken down, the open door's floor piece last in a frame of its own (it shows once the
##            door is down; taken up, the screen is the background again: the map's last piece too). Then a
##            lantern post (its PNG at its tile's bottom, centred) with the entities shown.
##   trees    (M7b) evening off, the seed's trees on screen (the other entities hidden): the screen equals the background
##            plus each tree's PNG at (x*16 + 8 - 32, (y+1)*16 - 1 - 72), pasted in the order of their feet (the y-sort); then
##            one felled (a stump edit): its stump PNG at the same place.
##   build_ghost (M7b) evening on, the build ghost on a tile: allowed = the piece's own pixels (the lone top over the lone
##            face for a wall, the post for a lantern) on the world's even checkerboard squares and the blocked tiles'
##            1 px outline in faith gold; refused = the same squares and outline in deep red; unshaded (their colours in
##            the evening), on their exact pixels (rules written out here).
##   builds_net (M7c) a session's built world on a client: the host's world with a room of stone walls, an open door, a
##            floor piece, a lantern post, the three stations and the chest, the client's from a surface snapshot plus the
##            rest as edits through the wire codec (a wall, the door closing, a chest slot, a tree felled to a stump), and
##            a miner's axe swing from a state batch: around the room, the stations, the stump and the swing both screens are
##            the same pixels, differ from the bare world, and the client's build and fixture views equal its data. M7-rf:
##            the room's bottom row and the open door's doorway stand on floor pieces in the snapshot, and the wall through
##            the wire goes onto a floor piece laid through the wire just before it.
##   merchant (M8a; M8: the 03-pixel sheet) evening off, the merchant put down through the world's edits: for each way he
##            faces (south / east / north / west) and each of his four breathing frames the screen equals the background plus
##            the sheet PNG's cell (rows south / east / north, west = the east cell mirrored, read from the file here), his feet
##            on his tile's middle 4 px above its bottom; then the evening on: for every facing and frame the prompt over him
##            (centred, its bottom 2 px above that cell's first opaque row, measured here) on its exact pixels (unshaded)
##            while his body darkens like a character's; taken away, nothing drawn.
##   shop_panel (M8a) the shop panel over the open inventory (the chest panel's place and width; 2-3: its name and the money held in the header;
##            eleven entries four a row: slot, icon, the stock always, a small coin and the price, ivory or rust when short; the
##            selected entry's gold frame; a sold-out entry's icon veiled), the sell marks over the inventory (the price a stack
##            fetches in gold top right, a stack not bought veiled), every opaque pixel on the layout written out here; then a
##            refusal (money short): the entry's frame red and its coin struck.
##   shop_net (M8b) a session's merchant and shop on a client: the host's seed-1 world with the merchant beside the altar and
##            its shop (a holy water sold), the client's from a surface snapshot; then through the wire codec the second holy
##            water sold (a shop stock edit) and the altar carried 13 tiles west and put down with the merchant following (cell
##            edits). Around his new and his old tile both screens are the same pixels, he is drawn on the client at the new
##            one (it differs from the bare world there) and gone from the old one, the client's fixtures equal its data; then
##            the shop panel each machine opens (the host's from its shop and its inventory, the client's from its world's
##            shop and the inventory an inventory message brought): the same pixels, the sold-out holy water veiled.
##   skills_hud (M9a) the HUD's skill row for an archer, every opaque pixel on the layout written out here: the slots' frames (2-3: the
##            refused R slot's too, its refusal is the line of text over the row and nothing else on the screen), the icons from their character maps (the piercing arrow, the "not built yet" diamond on 2 and
##            R, the lock on the ash-black choice slot 3), the keys' glyphs 1 2 3 R with their shadows, the half-cooled slot's gold
##            sweep line (the icon pixels under the translucent veil darker), the resource bar's frame, its fill for 50 focus and the
##            ivory tick at the signature's minimum; then the herbalist's five herb pips of twelve; with skills off nothing there.
##   skills_fx (M9a) evening off, then on: a taunt burst's ring (frame 1: its 2x2 dots on the ring written out here) and the ally
##            ring under an ally's feet (AllyMark's map) on their exact pixels, nothing else changed, unshaded (the same pixels in
##            the evening).
##   skills_fx2 (M9b) evening off, then on: a rockfall's warning ring (outer and inner dot rings, the plus) under its falling
##            rocks, a healing mist (its edge and puffs), the sweep's arc and the blessing's ring, every pixel on the rules written
##            out here, nothing else changed, unshaded (the same in the evening); the strike's ring and the zones on the ground
##            layer before the entities.
##   rare_zone (M11b) evening off: the rare zone's tint (TINT over the ground exactly where its picture has it, nothing outside) and its
##            boundary stones (every pixel of the stone on each spot); evening on: the flames keep their colours, the stones darken.
##   capture_marks (M11b) a rare creature low enough for a snare: the HP bar with its notch, the ring's dots in both phases under the body,
##            the rope to where it was thrown from, the refused cross, every pixel on its place; evening on: ring and rope keep their
##            colours; a hurt prey has neither ring nor notch.
##   creatures (M11a; M11 creature art) every kind, direction (west = east mirrored), standing cell and six walk frames against the sheets
##            cut here, the corpse, the flash, the HP bar over the tallest cell, a stun's mark, darker at dusk.
##   collection_panel (M11b) the panel half filled (the layout written out here): frames, 2-3: the header's and the benefits' words, registered cells' pictures,
##            the others' silhouettes, the unit dots, the kills' pips, the benefit marks lit and dimmed, every opaque pixel on its place.
## Exit 0 = all ok, 1 = a mismatch (images saved to --out), 2 = run with --headless.

const CliScript := preload("res://core/cli.gd")
const WORLD_SCENE: String = "res://scenes/world.tscn"
## Screen pixels whose evening-off brightness (r+g+b, 0..3) is below this are too dark to classify.
const MIN_BRIGHTNESS: float = 0.3
## Ratio (evening on / off) above this counts as lit. Lit ~ 0.97, dark ~ 0.35 (Config colours).
const LIT_RATIO: float = 0.66

var out_dir: String = "build/render_check"
## --save: keep every capture in out_dir (for a human look), not only the failing ones.
var save_all: bool = false
## M9a: --only=<part,...>: run only these parts (the names after `_check_`, e.g. skills_hud); empty = all.
var only: PackedStringArray = []
var failed: int = 0
var world: GameWorld
var zone: SafeZone


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	ArtStyle.fable = false  # R101: it checks the flat scene of the set from before R67; a window's Cli has turned the new one on
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg == "--save":
			save_all = true
		elif arg.begins_with("--only="):
			only = arg.substr(7).split(",", false)  # M9a: only these parts (by their function's name after _check_)
	if DisplayServer.get_name() == "headless":
		printerr("EVENSONG_RENDER error: needs a renderer; run without --headless in a desktop session")
		quit(2)
		return
	root.size = Config.VIEW_SIZE * CliScript.fitting_scale(DisplayServer.screen_get_usable_rect().size)
	root.move_to_center()
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	world = packed.instantiate() as GameWorld
	world.auto_generate = false
	root.add_child(world)
	world.generate(Config.DEFAULT_SEED)
	# M7b: the quiet spot most parts look at, (400, 400), stays open meadow as it was before the trees: the trees whose
	# pictures could reach that screen are taken away from this check's world (the trees part looks elsewhere).
	var quiet: Rect2i = Rect2i(Vector2i(400, 400) - Config.VIEW_SIZE / 2 - Vector2i(48, 16), Config.VIEW_SIZE + Vector2i(96, 112))
	for t: Vector2i in Forest.tree_cells(world.data):
		if quiet.has_point(t * Config.TILE):
			world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, t, WorldData.PLACEABLE_NONE))
	world.overlay.visible = false
	world.camera.set_process(false)
	world.camera.make_current()
	zone = world.safe_zone
	await _frames(3)
	var view: Vector2i = Vector2i(root.get_visible_rect().size)
	if view != Config.VIEW_SIZE:
		_fail("setup", "viewport is %s, expected %s (window %s)" % [view, Config.VIEW_SIZE, root.size])
	else:
		if _want("ground_and_flames"):
			await _check_ground_and_flames()
		if _want("actor_light"):
			await _check_actor_light()
		if _want("rig"):
			await _check_rig()
		if _want("heretic"):
			await _check_heretic()
		if _want("bars"):
			await _check_bars()
		if _want("combat_net"):
			await _check_combat_net()
		if _want("crafting"):
			await _check_crafting()
		if _want("potions"):
			await _check_potions()
		if _want("potions_net"):
			await _check_potions_net()
		if _want("fields"):
			await _check_fields()
		if _want("items"):
			await _check_items()
		if _want("ysort"):
			await _check_ysort()
		if _want("cave_and_dark"):
			await _check_cave_and_dark()
		if _want("purify"):
			await _check_purify()
		if _want("altar_move"):
			await _check_altar_move()
		if _want("fields_net"):
			await _check_fields_net()
		if _want("stations"):
			await _check_stations()
		if _want("gear_hud"):
			await _check_gear_hud()
		if _want("m7_panels"):
			await _check_m7_panels()
		if _want("builds"):
			await _check_builds()
		if _want("trees"):
			await _check_trees()
		if _want("build_ghost"):
			await _check_build_ghost()
		if _want("builds_net"):
			await _check_builds_net()  # M7c
		if _want("merchant"):
			await _check_merchant()  # M8a
		if _want("shop_panel"):
			await _check_shop_panel()
		if _want("shop_net"):
			await _check_shop_net()  # M8b
		if _want("skills_hud"):
			await _check_skills_hud()  # M9a
		if _want("skills_fx"):
			await _check_skills_fx()
		if _want("skills_fx2"):
			await _check_skills_fx2()  # M9b
		if _want("skills_net"):
			await _check_skills_net()  # M9c
		if _want("prayer_lamps"):
			await _check_prayer_lamps()  # M10a
		if _want("prayer_marks"):
			await _check_prayer_marks()
		if _want("prayer_net"):
			await _check_prayer_net()  # M10b
		if _want("creatures"):
			await _check_creatures()  # M11a
		if _want("rare_zone"):
			await _check_rare_zone()  # M11b
		if _want("capture_marks"):
			await _check_capture_marks()
		if _want("collection_panel"):
			await _check_collection_panel()
		if _want("wild_net"):
			await _check_wild_net()  # M11c
		if _want("boss"):
			await _check_boss()  # M12a
		if _want("m12b"):
			await _check_m12b()  # M12b
		if _want("boss_net"):
			await _check_boss_net()  # M12c
	print("EVENSONG_RENDER done %s failed_parts=%d window=%dx%d" % ["ok" if failed == 0 else "FAIL", failed,
		root.size.x, root.size.y])
	quit(0 if failed == 0 else 1)


## 2-3: the pixels of `box` in text colour `c` (UiText draws Galmuri9 without smoothing: its ink is the colour itself, give or take the
## rounding to 8 bits).
func _ink(img: Image, box: Rect2i, c: Color) -> int:
	var n: int = 0
	for y: int in range(box.position.y, box.end.y):
		for x: int in range(box.position.x, box.end.x):
			var got: Color = img.get_pixel(x, y)
			if absi(got.r8 - c.r8) <= 1 and absi(got.g8 - c.g8) <= 1 and absi(got.b8 - c.b8) <= 1:
				n += 1
	return n


## Pastes `img` (RGBA8) with its top-left at `at` (opaque pixels only) into `dst`.
static func paste_at(dst: Image, img: Image, at: Vector2i) -> void:
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			var p: Vector2i = at + Vector2i(x, y)
			if c.a8 == 0 or p.x < 0 or p.y < 0 or p.x >= dst.get_width() or p.y >= dst.get_height():
				continue
			dst.set_pixelv(p, c)


## M12a: the boss fight's pictures (see the header). M12 boss art: the boss from its own sheets.
func _check_boss() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	# The world's own entities (the meadow's weeds and stones) hidden while the boss frames and the pillars are compared: the v03 attack
	# south's fire reaches 10 rows under the feet, onto a weed that y-sorts in front of it (README "M12 보스 그림" 다시 뽑기 (v03)).
	var hidden: Array[CanvasItem] = _hide_entities()
	var bg: Image = await _capture()
	var views: Array[BossView] = []
	var feet_list: Array[Vector2i] = []
	var sims: Array[BossSim] = []
	for dir: int in 4:
		for col: int in 7:
			var b: BossSim = BossSim.new()
			b.facing = dir
			var feet: Vector2i = Vector2i(34 + col * 66, 56 + dir * 66)
			b.pos = Vector2(origin + feet)
			var v: BossView = BossView.new()
			world.entities.add_child(v)
			v.shadow.visible = false
			v.marks.visible = false
			views.append(v)
			sims.append(b)
			feet_list.append(feet)
	var total: int = 0
	var screens: int = 0
	var posed_wrong: int = 0
	# Every frame of the six sheets in four directions (seven a row: the 8-frame sheets take a second screen), the fire's glow drawn
	# over the body (unshaded: with the evening off, its pixels' own colours as the body's), the light off: = the background + the cell
	# cut from the PNG file read here, its feet on the node (west the east row mirrored).
	for a: int in BossView.SHEETS.size():
		var png: Image = Image.load_from_file(ProjectSettings.globalize_path(BossView.SHEETS[a].resource_path))
		png.convert(Image.FORMAT_RGBA8)
		var cell: Vector2i = Vector2i(64, 64) if a == BossSim.Anim.ATTACK or a == BossSim.Anim.CAST else Vector2i(56, 48)
		var feet_in: Vector2i = Vector2i(32, 54) if cell.x == 64 else Vector2i(28, 48)
		var first: int = 1 if cell.x == 64 else 0
		# The hurt sheet's frames a hit shows (0-2, the stun's 1 among them; 3-5 are never shown: BossSim.frame).
		var count: int = 3 if a == BossSim.Anim.HURT else BossSim.FRAME_COUNTS[a]
		for page: int in ceili(count / 7.0):
			var expected: Image = bg.duplicate() as Image
			for i: int in views.size():
				var f: int = page * 7 + i % 7
				views[i].visible = f < count
				if not views[i].visible:
					continue
				var b2: BossSim = sims[i]
				_pose_boss(b2, a, f)
				views[i].show_sim(b2)
				if views[i].anim != a or views[i].frame != f:
					posed_wrong += 1
				views[i].light.enabled = false
				views[i].body.modulate = Color.WHITE  # the hurt poses' flash (test_boss_art checks it)
				views[i].glow.modulate = Color.WHITE
				var row: int = RigData.sheet_row(b2.facing)
				var cellimg: Image = png.get_region(Rect2i(Vector2i((first + f) * cell.x, row * cell.y), cell))
				if RigData.is_mirrored(b2.facing):
					cellimg.flip_x()
					paste_at(expected, cellimg, feet_list[i] + Vector2i(feet_in.x - cell.x, -feet_in.y))
				else:
					paste_at(expected, cellimg, feet_list[i] - feet_in)
			var got: Image = await _capture()
			var n: int = count_diff(got, expected)
			total += n
			screens += 1
			if n > 0 or save_all:
				_save(got, "boss_%s_%d_got.png" % [BossSim.ANIM_NAMES[a], page])
				_save(expected, "boss_%s_%d_expected.png" % [BossSim.ANIM_NAMES[a], page])
	for v2: BossView in views:
		world.entities.remove_child(v2)
		v2.free()
	# The pillars' four pictures on their tiles.
	var pillar_expected: Image = bg.duplicate() as Image
	var pnodes: Array[Node2D] = []
	for k: int in 4:
		var tile: Vector2i = Vector2i(origin.x / Config.TILE + 3 + 4 * k, origin.y / Config.TILE + 9)
		var n2: Node2D = Node2D.new()
		n2.position = Vector2(tile.x * Config.TILE + Config.TILE / 2, (tile.y + 1) * Config.TILE)
		var s: Sprite2D = Sprite2D.new()
		s.centered = false
		s.texture = PillarArt.texture(k)
		s.position = Vector2(PillarArt.origin(tile)) - n2.position
		s.light_mask = Config.LIGHT_LAYER_WORLD
		n2.add_child(s)
		world.entities.add_child(n2)
		pnodes.append(n2)
		paste_at(pillar_expected, PillarArt.image(k), PillarArt.origin(tile) - origin)
	var pillar_got: Image = await _capture()
	var pillar_bad: int = count_diff(pillar_got, pillar_expected)
	if pillar_bad > 0 or save_all:
		_save(pillar_got, "boss_pillars_got.png")
		_save(pillar_expected, "boss_pillars_expected.png")
	for n3: Node2D in pnodes:
		world.entities.remove_child(n3)
		n3.free()
	for ci: CanvasItem in hidden:
		ci.visible = true
	# The HUD's boss bar: 60% in phase 2, exposed.
	var hud: Hud = Hud.new()
	root.add_child(hud)
	hud.show_boss(0.6, 2, true)
	hud.canvas.queue_redraw()
	var bar_got: Image = await _capture()
	var want: Dictionary[Vector2i, Color] = {}
	var at: Vector2i = Hud.boss_bar_at(Config.VIEW_SIZE)
	var fill: int = Hud.boss_fill(0.6)
	for y: int in range(at.y - 1, at.y + Hud.BOSS_BAR.y + 1):
		for x: int in range(at.x - 1, at.x + Hud.BOSS_BAR.x + 1):
			var inside: bool = Rect2i(at, Hud.BOSS_BAR).has_point(Vector2i(x, y))
			want[Vector2i(x, y)] = Hud.BOSS_EXPOSED if not inside else (Hud.BOSS_FILL if x < at.x + fill else Hud.BOSS_LOST)
	for i2: int in Hud.BOSS_PHASES:
		var pip: Vector2i = at + Vector2i(Hud.BOSS_BAR.x + 4 + i2 * (Hud.BOSS_PIP.x + 2), 0)
		for y2: int in Hud.BOSS_PIP.y:
			for x2: int in Hud.BOSS_PIP.x:
				want[pip + Vector2i(x2, y2)] = Hud.BOSS_PIP_ON if i2 < 2 else Hud.BOSS_PIP_OFF
	var first: String = BossView.MITRE_MAP[0]
	var mitre_at: Vector2i = at + Vector2i(-first.length() - 4, Hud.BOSS_BAR.y / 2 - BossView.MITRE_MAP.size() / 2 - 1)
	for y3: int in BossView.MITRE_MAP.size():
		var row: String = BossView.MITRE_MAP[y3]
		for x3: int in row.length():
			if BossView.MITRE_COLOURS.has(row[x3]):
				want[mitre_at + Vector2i(x3, y3)] = BossView.MITRE_COLOURS[row[x3]]
	var bar_bad: int = _count_wrong(bar_got, want)
	if bar_bad > 0 or save_all:
		_save(bar_got, "boss_bar_got.png")
	root.remove_child(hud)
	hud.free()
	# The dark dungeon: the telegraphs and a bolt keep their colours; the shrine's fire glows.
	var dun: GameWorld = _dungeon_world()
	dun.visible = true
	world.visible = false
	dun.entities.visible = true
	dun.lighting.set_evening(true)
	var a3: Arena = Arena.new()
	a3.setup(dun.data, Config.DEFAULT_SEED)
	a3.spawning = false
	a3.boss = BossFight.new()
	a3.boss.setup(a3, Config.DEFAULT_SEED)
	var fview: BossFightView = BossFightView.new()
	dun.add_child(fview)
	fview.setup(a3.boss, dun.entities)
	var f: BossFight = a3.boss
	f.wake([] as Array[Player])
	f.frozen = true
	f.sim.state = BossSim.State.ATTACK
	f.sim.attack = BossSim.Attack.CLEAVE
	f.sim.attack_dir = Vector2.DOWN
	f.sim.state_ticks = 20
	var circle: BossFight.Circle = BossFight.Circle.new()
	circle.pos = f.sim.pos + Vector2(-40, 30)
	circle.radius = BossSim.attack_num(BossSim.Attack.BURN, "radius_px")
	circle.telegraph = 60
	circle.age = 30
	f.circles.append(circle)
	var bolt: BossFight.Bolt = BossFight.Bolt.new()
	bolt.pos = f.sim.pos + Vector2(48, 6)
	bolt.dir = Vector2.RIGHT
	f.bolts.append(bolt)
	fview.sync()
	fview.boss.light.enabled = false  # the floor near the circle stays dark: only the telegraphs' own colours show there
	dun.camera.make_current()
	dun.camera.position = f.sim.pos.round()
	dun.camera.reset_smoothing()
	var dorigin: Vector2i = Vector2i(f.sim.pos.round()) - Config.VIEW_SIZE / 2
	var dark: Image = await _capture()
	var tele_px: int = 0
	var tele_bad: int = 0
	var wedge_end: Vector2 = f.sim.pos + Vector2.DOWN * BossSim.attack_num(BossSim.Attack.CLEAVE, "reach_px")
	var ring_dot: Vector2 = circle.pos + Vector2.RIGHT * circle.radius
	var bolt_px: Vector2 = (bolt.pos + Vector2(0, -Config.SHOT_DRAW_LIFT_PX)).round()
	for spot: Array in [[wedge_end, BossFightView.ORANGE], [ring_dot, BossFightView.ORANGE], [bolt_px, BossFightView.ORANGE]]:
		var wp: Vector2 = spot[0]
		var want_c: Color = spot[1]
		var sp: Vector2i = Vector2i(wp.floor()) - dorigin
		tele_px += 1
		if dark.get_pixelv(sp).to_rgba32() != want_c.to_rgba32():
			tele_bad += 1
	var floor_min: float = INF
	for off: Vector2i in [Vector2i(0, -6), Vector2i(-6, 0), Vector2i(6, -4), Vector2i(-4, 6)]:
		floor_min = minf(floor_min, _brightness(dark.get_pixelv(Vector2i(circle.pos.floor()) - dorigin + off)))
	var floor_dark: bool = floor_min < _brightness(BossFightView.ORANGE) * 0.5
	# M12 boss art: the boss itself in the dark, standing south (idle frame 0): its fire's glow in the sheet's own colours (unshaded),
	# the rest of its picture dark, and its light on the flame (the floor beside the flame lit more than as far on the other side).
	f.circles.clear()
	f.bolts.clear()
	f.sim.state = BossSim.State.CHASE
	f.sim.walking = false
	f.sim.clock = 0
	f.sim.flash_ticks = 0
	f.sim.facing = RigData.Dir.SOUTH
	fview.sync()
	fview.boss.light.enabled = false
	var boss_dark: Image = await _capture()
	fview.boss.light.enabled = true
	var boss_lit: Image = await _capture()
	var feet_s: Vector2i = Vector2i(f.sim.pos.round()) - dorigin
	var gimg: Image = BossView.glow_texture(BossSim.Anim.IDLE).get_image()
	gimg.convert(Image.FORMAT_RGBA8)
	var simg: Image = Image.load_from_file(ProjectSettings.globalize_path(BossView.SHEETS[BossSim.Anim.IDLE].resource_path))
	simg.convert(Image.FORMAT_RGBA8)
	var r0: Rect2i = BossView.frame_rect(BossSim.Anim.IDLE, 0, 0)
	var boss_glow_px: int = 0
	var boss_glow_ok: int = 0
	var body_shown: float = 0.0
	var body_art: float = 0.0
	for y6: int in r0.size.y:
		for x6: int in r0.size.x:
			var sp: Vector2i = feet_s + Vector2i(x6, y6) - Vector2i(28, 48)
			var gc6: Color = gimg.get_pixel(r0.position.x + x6, r0.position.y + y6)
			var bc6: Color = simg.get_pixel(r0.position.x + x6, r0.position.y + y6)
			if gc6.a8 > 0:
				boss_glow_px += 1
				if boss_dark.get_pixelv(sp).to_rgba32() == gc6.to_rgba32():
					boss_glow_ok += 1
			elif bc6.a8 > 0:
				body_shown += _brightness(boss_dark.get_pixelv(sp))
				body_art += _brightness(bc6)
	var body_dim: bool = body_shown < body_art * 0.6
	var fp: Vector2i = Vector2i(BossView.fire_point(BossSim.Anim.IDLE, 0, 0))
	var near_gain: float = 0.0
	var far_gain: float = 0.0
	for oy: int in range(-1, 2):
		for ox: int in range(-1, 2):
			var near_p: Vector2i = feet_s + Vector2i(fp.x - 12 + ox, fp.y + oy)
			var far_p: Vector2i = feet_s + Vector2i(-fp.x + 12 + ox, fp.y + oy)
			near_gain += _brightness(boss_lit.get_pixelv(near_p)) - _brightness(boss_dark.get_pixelv(near_p))
			far_gain += _brightness(boss_lit.get_pixelv(far_p)) - _brightness(boss_dark.get_pixelv(far_p))
	var light_on_flame: bool = fp.x < 0 and near_gain > 0.05 and near_gain > far_gain * 1.3
	if save_all or boss_glow_ok != boss_glow_px or not body_dim or not light_on_flame:
		_save(boss_dark, "boss_in_dark_got.png")
		_save(boss_lit, "boss_in_dark_lit_got.png")
	var shrine: Rect2i = DungeonGen.shrine_rect(dun.data)
	dun.camera.position = Vector2(FixtureView.foot_of(shrine)).round()
	dun.camera.reset_smoothing()
	var sorigin: Vector2i = Vector2i(dun.camera.position) - Config.VIEW_SIZE / 2
	var fire: Image = await _capture()
	var glow: Image = FixtureView.heretic_glow_texture(true).get_image()
	glow.convert(Image.FORMAT_RGBA8)
	var glow_seen: int = 0
	var art: Vector2i = FixtureView.shrine_origin(shrine) - sorigin
	var fw: int = glow.get_width() / FixtureView.FLAME_FRAMES
	for k2: int in FixtureView.FLAME_LOOP:
		var seen_k: int = 0
		for y4: int in glow.get_height():
			for x4: int in fw:
				var gc: Color = glow.get_pixel(k2 * fw + x4, y4)
				if gc.a8 == 0:
					continue
				if fire.get_pixelv(art + Vector2i(3, 22) + Vector2i(x4, y4)).to_rgba32() == gc.to_rgba32():
					seen_k += 1
		glow_seen = maxi(glow_seen, seen_k)
	fview.clear()
	dun.queue_free()
	world.visible = true
	world.camera.make_current()
	# The surface altar at tier 1.
	world.lighting.set_evening(false)
	world.data.progress = WorldProgress.new()
	var centre: Vector2i = Vector2i(world.data.altar_center_px().round())
	var aorigin: Vector2i = _look_at(centre)
	var probe: Vector2i = centre + Vector2i(8 * Config.TILE, 0) - aorigin
	world.lighting.set_evening(true)
	var eve0: Image = await _capture()
	world.data.progress.raise_altar()
	world.altar_tier_changed()
	var eve1: Image = await _capture()
	world.lighting.set_evening(false)
	var bg2: Image = await _capture()
	var lit1: bool = _brightness(eve1.get_pixelv(probe)) > _brightness(eve0.get_pixelv(probe)) * 1.3
	var up: Image = LightGen.to_rgba8(Altar.LIT_UP1.get_image())
	var altar_bad: int = 0
	var shown: Vector2i = world.altar.art_origin() - aorigin
	for y5: int in up.get_height():
		for x5: int in up.get_width():
			var c5: Color = up.get_pixel(x5, y5)
			if c5.a8 == 255 and bg2.get_pixelv(shown + Vector2i(x5, y5)).to_rgba32() != c5.to_rgba32():
				altar_bad += 1
	if altar_bad > 0 or save_all:
		_save(bg2, "boss_altar_tier1_got.png")
	world.data.progress.altar_tier = 0
	world.altar_tier_changed()
	world.data.progress = null
	world.altar_tier_changed()
	var line: String = ("boss_screens=%d boss_mismatches=%d posed_wrong=%d pillar_mismatches=%d bar_pixels=%d bar_mismatches=%d " \
		+ "telegraph_px=%d telegraph_wrong=%d floor_dark=%s boss_glow=%d/%d boss_body_dim=%s boss_light_near_far=%.2f/%.2f " \
		+ "shrine_glow_px=%d altar_tier1_wrong=%d tier1_lit_8_tiles=%s") % [screens, total, posed_wrong, pillar_bad, want.size(), bar_bad,
		tele_px, tele_bad, floor_dark, boss_glow_ok, boss_glow_px, body_dim, near_gain, far_gain, glow_seen, altar_bad, lit1]
	if total == 0 and posed_wrong == 0 and pillar_bad == 0 and bar_bad == 0 and tele_bad == 0 and floor_dark and glow_seen > 10 \
			and altar_bad == 0 and lit1 and boss_glow_px > 40 and boss_glow_ok == boss_glow_px and body_dim and light_on_flame:
		print("EVENSONG_RENDER boss ok %s" % line)
	else:
		_fail("boss", line)
		_save(dark, "boss_dark_got.png")
		_save(fire, "boss_fire_got.png")


## M12b: the altar at tier 1, its lamps in a prayer, the shrine's fire against the torches', a pillar's dust ring (see the header).
func _check_m12b() -> void:
	var lines: PackedStringArray = []
	var bad_parts: int = 0
	world.data.progress = WorldProgress.new()
	world.data.progress.raise_altar()
	world.altar_tier_changed()
	var z1: SafeZone = world.safe_zone
	var origin: Vector2i = _look_at(Vector2i(z1.center))
	world.lighting.set_evening(true)
	var eve: Image = await _capture()
	world.lighting.set_evening(false)
	var day: Image = await _capture()
	var band: int = Config.SAFE_EDGE_BAND_PX
	var flame_px: Dictionary[Vector2i, bool] = {}
	var mask: Image = Altar.tier_flame_image(1)
	var art: Vector2i = world.altar.art_origin()
	for y: int in mask.get_height():
		for x: int in mask.get_width():
			if mask.get_pixel(x, y).a8 > 0:
				flame_px[art + Vector2i(x, y) - origin] = true
	var mismatches: int = 0
	var checked: int = 0
	var lit_outside: int = 0
	var ring_lit: int = 0
	for sy: int in Config.VIEW_SIZE.y:
		for sx: int in Config.VIEW_SIZE.x:
			var s: Vector2i = Vector2i(sx, sy)
			if flame_px.has(s):
				continue
			var b: Color = day.get_pixel(sx, sy)
			if _brightness(b) < MIN_BRIGHTNESS:
				continue
			var lit: bool = _brightness(eve.get_pixel(sx, sy)) / _brightness(b) > LIT_RATIO
			var px: Vector2i = origin + s
			checked += 1
			var c: Vector2 = Vector2(px) + Vector2(0.5, 0.5)
			if lit and not z1.is_in_safe_zone(c):
				lit_outside += 1
			if lit and c.distance_to(z1.center) > Config.safe_radius_px_at(0) + 1.0:
				ring_lit += 1
			if lit != (LightGen.light_at(z1, LightGen.Edge.DITHER, band, px) > 0.5):
				mismatches += 1
	var lit_art: Image = LightGen.to_rgba8(Altar.LIT_UP1.get_image())
	var flame_wrong: int = 0
	for s2: Vector2i in flame_px:
		var ap: Vector2i = s2 + origin - art
		for img: Image in [eve, day]:
			if img.get_pixelv(s2).to_rgba32() != lit_art.get_pixelv(ap).to_rgba32():
				flame_wrong += 1
	var ground_ok: bool = mismatches == 0 and lit_outside == 0 and ring_lit > 1000 and checked > 100000 and flame_wrong == 0 \
		and flame_px.size() == 97
	lines.append("ground checked=%d mismatches=%d lit_outside=%d lit_beyond_7_tiles=%d flames=%d flames_wrong=%d" % [checked, mismatches,
		lit_outside, ring_lit, flame_px.size(), flame_wrong])
	if not ground_ok:
		bad_parts += 1
		_save(eve, "m12b_ground_evening.png")
		_save(day, "m12b_ground_day.png")
	# candA's lamps in a prayer (the M10a lamp check at tier 1).
	var altar: Altar = world.altar
	var bg: Image = day
	var lit_look: int = Altar.Look.LIT
	var looks: PackedInt32Array = PackedInt32Array([lit_look, Altar.Look.UNLIT, Altar.Look.SOOT, lit_look, Altar.Look.EMBER,
		lit_look, Altar.Look.GUTTER, Altar.Look.UNLIT, lit_look])
	altar.show_lamps(looks)
	var got: Image = await _capture()
	world.lighting.set_evening(true)
	var eve2: Image = await _capture()
	world.lighting.set_evening(false)
	altar.show_lamps(PackedInt32Array())
	var after: Image = await _capture()
	var unlit: Image = LightGen.to_rgba8(Altar.UNLIT_UP1.get_image())
	var want: Dictionary[Vector2i, Color] = {}
	var keep: Dictionary[Vector2i, Color] = {}
	var a0: Vector2i = art - origin
	for i: int in looks.size():
		var f: Vector2i = Altar.lamp_flame(i, 1)
		var box: Rect2i = Altar.lamp_box(i, 1)
		if looks[i] != lit_look:
			for y2: int in range(box.position.y, box.end.y):
				for x2: int in range(box.position.x, box.end.x):
					want[a0 + Vector2i(x2, y2)] = unlit.get_pixel(x2, y2)
		else:
			for y3: int in Altar.FLAME_SIZE.y:
				for x3: int in Altar.FLAME_SIZE.x:
					var q: Vector2i = f + Vector2i(x3, y3)
					if mask.get_pixelv(q).a8 > 0:
						keep[a0 + q] = lit_art.get_pixelv(q)
		if looks[i] == Altar.Look.EMBER:
			for q2: Vector2i in Altar.EMBER_PIXELS:
				want[a0 + f + q2] = Altar.EMBER
				keep[a0 + f + q2] = Altar.EMBER
	# The covered lamps' boxes are candA's unlit picture except the drawn marks (the soot, the ember, the guttering flame: M10a's
	# placeholders, checked at tier 0 by prayer_lamps): those pixels are left out here.
	var marks: Dictionary[Vector2i, bool] = {}
	for i3: int in looks.size():
		var f3: Vector2i = Altar.lamp_flame(i3, 1)
		if looks[i3] == Altar.Look.SOOT or looks[i3] == Altar.Look.GUTTER:
			for my: int in Altar.FLAME_SIZE.y:
				for mx: int in Altar.FLAME_SIZE.x:
					marks[a0 + f3 + Vector2i(mx, my)] = true
	var lamp_bad: int = 0
	for p: Vector2i in want:
		if keep.has(p) or marks.has(p):
			continue
		if got.get_pixelv(p).to_rgba32() != want[p].to_rgba32():
			lamp_bad += 1
	var others: int = 0
	var boxes: Array[Rect2i] = []
	for i2: int in looks.size():
		boxes.append(Rect2i(a0 + Altar.lamp_box(i2, 1).position, Altar.lamp_box(i2, 1).size))
	for y4: int in got.get_height():
		for x4: int in got.get_width():
			var p4: Vector2i = Vector2i(x4, y4)
			if got.get_pixelv(p4).to_rgba32() == bg.get_pixelv(p4).to_rgba32():
				continue
			var in_box: bool = false
			for bx: Rect2i in boxes:
				in_box = in_box or bx.has_point(p4)
			if not in_box:
				others += 1
	var keep_bad: int = _count_wrong(eve2, keep)
	var back: int = count_diff(after, bg)
	var lamps_ok: bool = lamp_bad == 0 and others == 0 and keep_bad == 0 and back == 0 and want.size() > 100 and keep.size() >= 4 * 9
	lines.append("lamps covered_px=%d wrong=%d other_changed=%d unshaded=%d evening_wrong=%d own_picture_after=%d" % [want.size(), lamp_bad,
		others, keep.size(), keep_bad, back])
	if not lamps_ok:
		bad_parts += 1
		_save(got, "m12b_lamps_got.png")
		_save(eve2, "m12b_lamps_eve.png")
	world.data.progress = null
	world.altar_tier_changed()
	# The shrine's fire in the dark against the wall torches' flames.
	var dun: GameWorld = _dungeon_world()
	dun.visible = true
	world.visible = false
	dun.entities.visible = true
	dun.lighting.set_evening(true)
	var shrine: Rect2i = DungeonGen.shrine_rect(dun.data)
	dun.camera.make_current()
	dun.camera.position = Vector2(FixtureView.foot_of(shrine)).round() + Vector2(0, -24)
	dun.camera.reset_smoothing()
	var sorigin: Vector2i = Vector2i(dun.camera.position) - Config.VIEW_SIZE / 2
	var fire: Image = await _capture()
	var demon: Dictionary[int, bool] = {}
	var gold: Dictionary[int, bool] = {}
	for tex: Texture2D in [FixtureView.HERETIC_FLAME_LARGE, FixtureView.HERETIC_FLAME_SMALL]:
		var im: Image = LightGen.to_rgba8(tex.get_image())
		for y5: int in im.get_height():
			for x5: int in im.get_width():
				if im.get_pixel(x5, y5).a8 > 0:
					demon[im.get_pixel(x5, y5).to_rgba32()] = true
	for tex2: Texture2D in [FixtureView.FLAME, FixtureView.SMALL_FLAME]:
		var im2: Image = LightGen.to_rgba8(tex2.get_image())
		for y6: int in im2.get_height():
			for x6: int in im2.get_width():
				if im2.get_pixel(x6, y6).a8 > 0:
					gold[im2.get_pixel(x6, y6).to_rgba32()] = true
	var shrine_demon: int = 0
	var shrine_gold: int = 0
	var sart: Vector2i = FixtureView.shrine_origin(shrine) - sorigin
	for spec: Array in FixtureView.SHRINE_FLAMES:
		var large: bool = spec[0]
		var at: Vector2i = spec[1]
		var tex3: Texture2D = FixtureView.HERETIC_FLAME_LARGE if large else FixtureView.HERETIC_FLAME_SMALL
		var r: Rect2i = Rect2i(sart + at, Vector2i(tex3.get_width() / FixtureView.FLAME_FRAMES, tex3.get_height()))
		for y7: int in range(r.position.y, r.end.y):
			for x7: int in range(r.position.x, r.end.x):
				var cc: int = fire.get_pixel(x7, y7).to_rgba32()
				if demon.has(cc):
					shrine_demon += 1
				if gold.has(cc):
					shrine_gold += 1
	var torch_gold: int = 0
	var torch_demon: int = 0
	var torches: int = 0
	var view_rect: Rect2i = Rect2i(Vector2i.ZERO, Config.VIEW_SIZE)
	for n: Node in dun.fixtures.nodes.values():
		if not is_instance_valid(n):
			continue
		for ch: Node in n.get_children():
			var sp: Sprite2D = ch as Sprite2D
			if sp == null or sp.texture != FixtureView.FLAME:
				continue
			var lr: Rect2 = sp.get_rect()
			var tr: Rect2i = Rect2i(Vector2i((sp.global_position + lr.position).round()) - sorigin, Vector2i(lr.size))
			if not view_rect.encloses(tr):
				continue
			torches += 1
			for y8: int in range(tr.position.y, tr.end.y):
				for x8: int in range(tr.position.x, tr.end.x):
					var c8: int = fire.get_pixel(x8, y8).to_rgba32()
					if gold.has(c8):
						torch_gold += 1
					if demon.has(c8):
						torch_demon += 1
	var fire_ok: bool = shrine_demon > 20 and shrine_gold == 0 and torches >= 1 and torch_gold > 5 and torch_demon == 0
	lines.append("fire shrine_demon_px=%d shrine_gold_px=%d torches=%d torch_gold_px=%d torch_demon_px=%d" % [shrine_demon, shrine_gold,
		torches, torch_gold, torch_demon])
	if not fire_ok:
		bad_parts += 1
		_save(fire, "m12b_fire_got.png")
	# A breaking pillar's dust ring on the dark floor (the pillar and the boss hidden).
	var a: Arena = Arena.new()
	a.setup(dun.data, Config.DEFAULT_SEED)
	a.spawning = false
	a.boss = BossFight.new()
	a.boss.setup(a, Config.DEFAULT_SEED)
	var fview: BossFightView = BossFightView.new()
	dun.add_child(fview)
	fview.setup(a.boss, dun.entities)
	var pil: BossFight.Pillar = a.boss.pillars[0]
	var tele: int = roundi(Config.BOSS_PILLARS["telegraph_ticks"])
	pil.hits = BossFight.Pillar.hits_per_state() * 3
	pil.falling = tele / 2
	fview.sync()
	fview.boss.visible = false
	fview.above.visible = false
	for pn: Node2D in fview.pillar_nodes:
		pn.visible = false
	dun.camera.position = pil.centre().round()
	dun.camera.reset_smoothing()
	var porigin: Vector2i = Vector2i(dun.camera.position) - Config.VIEW_SIZE / 2
	var dust: Image = await _capture()
	var rr: float = Config.BOSS_PILLARS["fall_radius_px"]
	var dots: Dictionary[Vector2i, bool] = {}
	var nd: int = maxi(ceili(TAU * rr / BossFightView.DUST_RING_STEP_PX), 6)
	for k: int in nd:
		dots[Vector2i((pil.centre() + Vector2.from_angle(TAU * k / nd) * rr).floor()) - porigin] = true
	var inner: float = rr * float(pil.falling) / float(tele)
	var ni: int = maxi(ceili(TAU * inner / BossFightView.DOT_PX), 6)
	for k2: int in ni:
		dots[Vector2i((pil.centre() + Vector2.from_angle(TAU * k2 / ni) * inner).floor()) - porigin] = true
	var dust_ok_px: int = 0
	for dp: Vector2i in dots:
		if dust.get_pixelv(dp).to_rgba32() == BossFightView.DUST.to_rgba32():
			dust_ok_px += 1
	var floor_dark: float = INF
	for off: Vector2i in [Vector2i(0, -24), Vector2i(-24, 0), Vector2i(20, 4)]:
		floor_dark = minf(floor_dark, _brightness(dust.get_pixelv(Vector2i(pil.centre().floor()) - porigin + off)))
	var is_dark: bool = floor_dark < _brightness(BossFightView.DUST) * 0.5
	var dust_ok: bool = dust_ok_px == dots.size() and dots.size() > 100 and is_dark
	lines.append("dust ring_dots=%d in_dust_colour=%d floor_dark=%s" % [dots.size(), dust_ok_px, is_dark])
	if not dust_ok or save_all:
		if not dust_ok:
			bad_parts += 1
		_save(dust, "m12b_dust_got.png")
	# M12c-fix (review: in the dark the cracked and badly cracked pillars read alike at 1x): the same pillar cracked, then badly cracked,
	# its glints shown and then hidden: what they change is only their own pixels (PillarArt.glint_image), brighter, more the second state.
	pil.falling = -1
	fview.ground.visible = false
	fview.pillar_nodes[0].visible = true
	var glint_px: Array[int] = []
	var glint_off: int = 0
	var glint_darker: int = 0
	for look: int in [1, 2]:
		pil.hits = BossFight.Pillar.hits_per_state() * look
		fview.sync()
		var gnode: Sprite2D = fview.pillar_nodes[0].get_node(^"Glints") as Sprite2D
		gnode.visible = true
		var with_g: Image = await _capture()
		gnode.visible = false
		var without_g: Image = await _capture()
		var gimg: Image = PillarArt.glint_image(look)
		var at: Vector2i = PillarArt.origin(pil.tile) - porigin
		var n: int = 0
		for y: int in with_g.get_height():
			for x: int in with_g.get_width():
				var c1: Color = with_g.get_pixel(x, y)
				var c0: Color = without_g.get_pixel(x, y)
				if c1.to_rgba32() == c0.to_rgba32():
					continue
				var gp: Vector2i = Vector2i(x, y) - at
				var on_glint: bool = gp.x >= 0 and gp.y >= 0 and gp.x < gimg.get_width() and gp.y < gimg.get_height() \
					and gimg.get_pixelv(gp).a8 > 0
				if not on_glint:
					glint_off += 1
				elif _brightness(c1) <= _brightness(c0):
					glint_darker += 1
				else:
					n += 1
		glint_px.append(n)
		gnode.visible = true
		if save_all:
			_save(with_g, "m12b_glints_%d_got.png" % look)
	var glints_ok: bool = glint_off == 0 and glint_darker == 0 and glint_px[0] > 0 and glint_px[1] > glint_px[0]
	lines.append("glints cracked=%d badly=%d off_glint=%d darker=%d" % [glint_px[0], glint_px[1], glint_off, glint_darker])
	if not glints_ok:
		bad_parts += 1
	fview.clear()
	dun.queue_free()
	world.visible = true
	world.camera.make_current()
	if bad_parts == 0:
		print("EVENSONG_RENDER m12b ok %s" % " | ".join(lines))
	else:
		_fail("m12b", " | ".join(lines))


## M12a: sets boss `b` to show sheet `a` (BossSim.Anim; M12 boss art: CAST too) at frame `f`.
static func _pose_boss(b: BossSim, a: int, f: int) -> void:
	b.hp = 100
	b.hp_max = 100
	b.flash_ticks = 0
	b.stun_ticks = 0
	b.walking = a == BossSim.Anim.WALK
	b.clock = f * (HereticSim.WALK_FRAME_TICKS if a == BossSim.Anim.WALK else HereticSim.IDLE_FRAME_TICKS)
	b.state_ticks = 0
	b.state = BossSim.State.CHASE
	match a:
		BossSim.Anim.ATTACK, BossSim.Anim.CAST:
			b.state = BossSim.State.ATTACK
			b.attack = BossSim.Attack.CLEAVE if a == BossSim.Anim.ATTACK else BossSim.Attack.VOLLEY
			var pre: int = BossSim.hit_frame(a, b.row())
			var blow: int = BossSim.strike_tick(b.attack)
			b.state_ticks = f * Config.HERETIC_ATTACK_FRAME_TICKS if f < pre else blow + (f - pre) * Config.HERETIC_ATTACK_FRAME_TICKS
		BossSim.Anim.HURT:
			b.flash_ticks = Config.HIT_FLASH_TICKS - 2 * f  # a hit shows frames 0-2 (BossSim.frame; a stun holds 1): f < 3
		BossSim.Anim.DEATH:
			b.state = BossSim.State.DEAD
			b.state_ticks = f * Config.HERETIC_DEATH_FRAME_TICKS


## M9c: a host's skills drawn by a client from the wire (the shot events message's skill events, the enemy batch's marks, the
## players' wards) are the host's picture to the pixel: a paladin's taunt and crushing blow (a stun and a taunt over a heretic,
## the arc), a sweep (a slow), the oath (its ring, the shield over the warded), a fan shot in the air, an arrow rain on its
## way, a healing mist and a blessing following its cleric; then a client's HUD skill row from the owner's skills message = the
## same row drawn from the host's skill state.
func _check_skills_net() -> void:
	world.lighting.set_evening(true)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var tick: int = 3000
	var host_a: Arena = Arena.new()
	host_a.setup(world.data, 1)
	host_a.spawning = false
	host_a.logging = true
	host_a.threat_on = true
	host_a.now = tick
	var h1: HereticSim = host_a.spawn_heretic(Vector2(origin + Vector2i(150, 140)) + Vector2(0.25, 0.25))
	var h2: HereticSim = host_a.spawn_heretic(Vector2(origin + Vector2i(330, 140)) + Vector2(0.25, 0.25))
	for h: HereticSim in [h1, h2]:
		h.clock = tick
		h.facing = RigData.Dir.WEST
	var specs: Array[Array] = [["paladin", Vector2i(176, 140)], ["herbalist", Vector2i(356, 140)], ["archer", Vector2i(240, 200)],
		["cleric", Vector2i(110, 210)]]
	var hosts: Array[Player] = []
	var slots: Dictionary[int, int] = {}
	for i: int in specs.size():
		var spec: Array = specs[i]
		var cls: String = spec[0]
		var at: Vector2i = spec[1]
		var hp: Player = Player.new()
		hp.local_input = false
		hp.skills_on = true
		hp.setup(world.data, cls, Vector2(origin + at), RigData.Dir.WEST)
		hp.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 3)
		hp.skills.resource = 100
		hp.action_slot = Config.START_WEAPON_SLOT
		hosts.append(hp)
		slots[hp.get_instance_id()] = i
	host_a.slots = slots
	var pal: Player = hosts[0]
	var herb: Player = hosts[1]
	var arc: Player = hosts[2]
	var cle: Player = hosts[3]
	var land: Array[Array] = [[pal, Skills.TAUNT, h1.pos], [pal, Skills.CRUSHING_BLOW, h1.pos], [herb, Skills.SWEEP, h2.pos],
		[pal, Skills.GUARDIAN_OATH, h1.pos], [arc, Skills.FAN_SHOT, h2.pos], [arc, Skills.ARROW_RAIN, h2.pos + Vector2(0, 30)],
		[herb, Skills.HEALING_MIST, Vector2(origin + Vector2i(300, 210))], [cle, Skills.BLESSING, cle.sim_position]]
	var landed: int = 0
	for row: Array in land:
		var who: Player = row[0]
		var id: StringName = row[1]
		var at2: Vector2 = row[2]
		who.action_aim = Combat.aim_code(at2 - Combat.aim_origin(who.sim_position))
		who.action_target = at2
		if Skills.land(who, id, host_a, hosts, slots[who.get_instance_id()]).ok():
			landed += 1
	host_a.step(hosts)
	host_a.announce_skill_events()
	for p: Player in hosts:
		world.entities.add_child(p)
		p.teleport(p.sim_position)
	var host_v: CombatView = CombatView.new()
	host_v.name = &"HostSkills"
	world.add_child(host_v)
	host_v.setup(host_a, world.entities)
	host_v.sync(hosts)
	var host_img: Image = await _capture()
	host_v.clear()
	world.remove_child(host_v)
	host_v.free()
	for p: Player in hosts:
		world.entities.remove_child(p)
	# The client: the wire, decoded.
	var events: NetProtocol.ShotEvents = NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_SURFACE, host_a.shot_events))
	var batch: PackedByteArray = NetProtocol.encode_enemies(tick, Config.MAP_SURFACE, 0, host_a.enemy_states(tick))
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_SURFACE, world.data)
	nc.local_slot = 7
	nc.on_batch(NetProtocol.decode_enemies(batch), batch, true)
	nc.on_shots(events)
	var positions: Dictionary[int, Vector2] = {}
	for i: int in hosts.size():
		positions[i] = hosts[i].sim_position
	nc.sample(float(tick), 0.0, positions)
	for h3: HereticSim in nc.arena.heretics:
		h3.clock = tick
	var clients: Array[Player] = []
	for i: int in hosts.size():
		var cp: Player = Player.new()
		cp.local_input = false
		cp.skills_on = true
		cp.setup(world.data, hosts[i].class_id(), hosts[i].sim_position, RigData.Dir.WEST)
		var w: Vector2i = nc.ward_at(i, float(tick))
		cp.show_ward(w.x, w.y)
		world.entities.add_child(cp)
		clients.append(cp)
	var client_v: CombatView = CombatView.new()
	client_v.name = &"ClientSkills"
	world.add_child(client_v)
	client_v.setup(nc.arena, world.entities)
	client_v.sync(clients)
	var client_img: Image = await _capture()
	client_v.clear()
	world.remove_child(client_v)
	client_v.free()
	for cp2: Player in clients:
		world.entities.remove_child(cp2)
		cp2.free()
	var n: int = count_diff(client_img, host_img)
	var drawn: int = count_diff(host_img, bg)
	var warded: int = 0
	for p2: Player in hosts:
		if p2.skills.warded():
			warded += 1
	# The HUD: an archer client's skill row from the owner's skills message = the host's.
	world.lighting.set_evening(false)
	var hud_imgs: Array[Image] = []
	var st: SkillState = SkillState.new()
	st.start_cooldown(Skills.Slot.IDENTITY, Skills.cooldown_ticks(Skills.PIERCING_ARROW) / 3)
	st.start_cooldown(Skills.Slot.SIGNATURE, Skills.cooldown_ticks(Skills.ARROW_RAIN) - 100)
	st.resource = 37
	for from_wire: bool in [false, true]:
		var hud: Hud = Hud.new()
		root.add_child(hud)
		var hp2: Player = Player.new()
		hp2.setup(world.data, "archer", Vector2(400, 400))
		hp2.skills_on = true
		hud.bind(hp2.inventory)
		hud.bind_player(hp2)
		if from_wire:
			hp2.skills.take_clock(NetProtocol.decode_skills(NetProtocol.encode_skills(tick, st, false, true)).state)
		else:
			hp2.skills.take_clock(st)
		hud.canvas.queue_redraw()
		hud_imgs.append(await _capture())
		root.remove_child(hud)
		hud.free()
		hp2.free()
	var hud_diff: int = count_diff(hud_imgs[0], hud_imgs[1])
	var line: String = "landed=%d heretics=%d bursts=%d strikes=%d zones=%d shots=%d warded=%d client_vs_host=%d pixels_drawn=%d hud_diff=%d" % [
		landed, nc.arena.heretics.size(), nc.arena.bursts.size(), nc.arena.strikes.size(), nc.arena.zones.size(),
		nc.arena.shots.size(), warded, n, drawn, hud_diff]
	if n > 0 or save_all:
		_save(host_img, "skills_net_host.png")
		_save(client_img, "skills_net_client.png")
	for p3: Player in hosts:
		p3.free()
	if n == 0 and hud_diff == 0 and drawn > 2000 and landed == land.size() and nc.arena.heretics.size() == 2 \
			and nc.arena.bursts.size() == host_a.bursts.size() and nc.arena.strikes.size() == 1 and nc.arena.zones.size() == 2 \
			and nc.arena.shots.size() == host_a.shots.size() and warded >= 1 and h1.stunned() and h1.taunted() and h2.slowed():
		print("EVENSONG_RENDER skills_net ok %s" % line)
	else:
		_fail("skills_net", line)


func _want(part: String) -> bool:
	return only.is_empty() or only.has(part)


func _fail(part: String, message: String) -> void:
	failed += 1
	print("EVENSONG_RENDER %s FAIL %s" % [part, message])


func _frames(n: int) -> void:
	for i: int in n:
		await process_frame


func _capture() -> Image:
	await _frames(2)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _save(img: Image, file_name: String) -> void:
	var dir: String = out_dir if out_dir.is_absolute_path() else ProjectSettings.globalize_path("res://").path_join(out_dir)
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png(dir.path_join(file_name))


## Camera centred on a whole pixel; returns the world pixel at screen (0, 0).
func _look_at(center: Vector2i) -> Vector2i:
	world.camera.position = Vector2(center)
	world.camera.reset_smoothing()
	return center - Config.VIEW_SIZE / 2


static func _brightness(c: Color) -> float:
	return c.r + c.g + c.b


func _check_ground_and_flames() -> void:
	var origin: Vector2i = _look_at(Vector2i(zone.center))
	world.lighting.set_evening(true)
	var eve: Image = await _capture()
	world.lighting.set_evening(false)
	var day: Image = await _capture()
	if save_all:
		_save(eve, "ground_evening.png")
		_save(day, "ground_day.png")
	var band: int = Config.SAFE_EDGE_BAND_PX
	var mismatches: int = 0
	var checked: int = 0
	var skipped: int = 0
	var ring: int = 0
	var ring_lit: int = 0
	var ring_dark: int = 0
	var lit_outside: int = 0
	var flame_px: Dictionary[Vector2i, bool] = {}
	var mask: Image = Altar.flame_image()
	var art: Vector2i = world.altar.art_origin()
	for y: int in mask.get_height():
		for x: int in mask.get_width():
			if mask.get_pixel(x, y).a8 > 0:
				flame_px[art + Vector2i(x, y) - origin] = true
	var diff: Image = Image.create_empty(Config.VIEW_SIZE.x, Config.VIEW_SIZE.y, false, Image.FORMAT_RGBA8)
	for sy: int in Config.VIEW_SIZE.y:
		for sx: int in Config.VIEW_SIZE.x:
			var s: Vector2i = Vector2i(sx, sy)
			if flame_px.has(s):
				continue  # unshaded: same colour both ways, checked below
			var b: Color = day.get_pixel(sx, sy)
			if _brightness(b) < MIN_BRIGHTNESS:
				skipped += 1
				continue
			var a: Color = eve.get_pixel(sx, sy)
			var lit: bool = _brightness(a) / _brightness(b) > LIT_RATIO
			var px: Vector2i = origin + s
			var want: bool = LightGen.light_at(zone, LightGen.Edge.DITHER, band, px) > 0.5
			checked += 1
			var d: float = (Vector2(px) + Vector2(0.5, 0.5)).distance_to(zone.center)
			if lit and not zone.is_in_safe_zone(Vector2(px) + Vector2(0.5, 0.5)):
				lit_outside += 1
			if d >= zone.radius - band - 8.0 and d <= zone.radius + 8.0:
				ring += 1
				if lit:
					ring_lit += 1
				else:
					ring_dark += 1
			if lit != want:
				mismatches += 1
				diff.set_pixel(sx, sy, Color.MAGENTA)
	var line: String = "screen=%d checked=%d skipped_dark=%d mismatches=%d ring_px=%d (lit %d, dark %d) lit_outside_zone=%d" % [
		Config.VIEW_SIZE.x * Config.VIEW_SIZE.y, checked, skipped, mismatches, ring, ring_lit, ring_dark, lit_outside]
	if mismatches == 0 and lit_outside == 0 and ring_lit > 0 and ring_dark > 0:
		print("EVENSONG_RENDER ground ok %s" % line)
	else:
		_fail("ground", line)
		_save(eve, "ground_evening.png")
		_save(day, "ground_day.png")
		_save(diff, "ground_diff.png")
	# Flames: lit art colours exactly, with and without the evening.
	var lit_art: Image = LightGen.to_rgba8(Altar.LIT.get_image())
	var wrong: int = 0
	var max_diff: int = 0
	for s: Vector2i in flame_px:
		var art_px: Vector2i = s + origin - art
		var want: Color = lit_art.get_pixel(art_px.x, art_px.y)
		for img: Image in [eve, day]:
			var got: Color = img.get_pixel(s.x, s.y)
			var dmax: int = maxi(absi(got.r8 - want.r8), maxi(absi(got.g8 - want.g8), absi(got.b8 - want.b8)))
			max_diff = maxi(max_diff, dmax)
			if dmax > 0:
				wrong += 1
	var fline: String = "pixels=%d wrong=%d max_channel_diff=%d" % [flame_px.size(), wrong, max_diff]
	if flame_px.size() == 81 and wrong == 0:
		print("EVENSONG_RENDER flames ok %s" % fline)
	else:
		_fail("flames", fline)


func _check_actor_light() -> void:
	# A paladin facing south whose body the radius line crosses (east edge of the zone).
	var feet: Vector2i = Vector2i(zone.center) + Vector2i(int(zone.radius) - 2, 20)
	var origin: Vector2i = _look_at(Vector2i(zone.center) + Vector2i(int(zone.radius) - 40, 0))
	world.lighting.set_evening(false)
	var bg: Image = await _capture()
	var c: Character = Character.new()
	c.animate = false
	c.class_id = "paladin"
	c.position = Vector2(feet)
	world.entities.add_child(c)
	var day: Image = await _capture()
	world.lighting.set_evening(true)
	var eve: Image = await _capture()
	var pixels: int = 0
	var lit_count: int = 0
	var mismatches: int = 0
	var skipped: int = 0
	var flips: int = 0
	for sy: int in Config.VIEW_SIZE.y:
		var prev: int = -1
		for sx: int in Config.VIEW_SIZE.x:
			var b: Color = day.get_pixel(sx, sy)
			if b == bg.get_pixel(sx, sy):
				continue  # not a character pixel (or one identical to the ground behind it)
			if _brightness(b) < MIN_BRIGHTNESS:
				skipped += 1
				continue
			pixels += 1
			var lit: bool = _brightness(eve.get_pixel(sx, sy)) / _brightness(b) > LIT_RATIO
			var want: bool = zone.is_in_safe_zone(Vector2(origin + Vector2i(sx, sy)) + Vector2(0.5, 0.5))
			lit_count += int(lit)
			if lit != want:
				mismatches += 1
			if prev >= 0 and prev != int(lit):
				flips += 1
			prev = int(lit)
	world.entities.remove_child(c)
	c.free()
	var line: String = "feet=%s pixels=%d lit=%d dark=%d skipped_dark=%d mismatches=%d lit_dark_switches_in_rows=%d" % [
		feet, pixels, lit_count, pixels - lit_count, skipped, mismatches, flips]
	if pixels > 100 and mismatches == 0 and lit_count > 0 and lit_count < pixels:
		print("EVENSONG_RENDER actor ok %s" % line)
	else:
		_fail("actor", line)
		_save(eve, "actor_evening.png")
		_save(day, "actor_day.png")


## compose() canvas: 64 wide (a 64 action cell fits exactly) and tall enough for an action cell
## (48 px above the feet, 16 below) and the halo; the feet point.
const COMPOSE_SIZE: Vector2i = Vector2i(64, 72)
const COMPOSE_FEET: Vector2i = Vector2i(32, 56)


## CPU composite of one character frame (walk, idle or a body action) on a COMPOSE_SIZE canvas
## whose feet point is COMPOSE_FEET.
static func compose(class_id: String, dir: int, anim: int, frame: int) -> Image:
	var canvas: Image = Image.create_empty(COMPOSE_SIZE.x, COMPOSE_SIZE.y, false, Image.FORMAT_RGBA8)
	var feet: Vector2i = COMPOSE_FEET
	var row: int = RigData.sheet_row(dir)
	var drawn: int = RigData.drawn_frame(anim, frame)
	var sig: RigData.Signature = RigData.signature_for(class_id)
	var frame_origin: Vector2i = feet - RigData.FRAME_ORIGIN
	for slot: StringName in RigData.draw_order(row):
		if slot == RigData.SLOT_BODY:
			var sheet: Image = LightGen.to_rgba8(RigData.sheet(anim).get_image())
			var r: Rect2i = RigData.body_rect(row, drawn, anim)
			canvas.blit_rect_mask(sheet, sheet, r, frame_origin - RigData.body_offset(anim))
		elif slot == sig.slot and not RigData.hides_signature(sig, anim):
			var layer: Image = LightGen.to_rgba8(sig.texture.get_image())
			var r: Rect2i = sig.source_rect(row)
			canvas.blit_rect_mask(layer, layer, r, frame_origin + RigData.layer_frame_pos(sig, anim, row, drawn))
	if RigData.is_mirrored(dir):
		canvas.flip_x()  # centred on the feet: local x -> -x
	return canvas


## Pastes a composite (feet at COMPOSE_FEET) onto `dst` with the feet at screen point `feet`,
## except where `keep` (same size as dst, may be null) is opaque.
static func paste(dst: Image, comp: Image, feet: Vector2i, keep: Image = null) -> void:
	var o: Vector2i = feet - COMPOSE_FEET
	for y: int in comp.get_height():
		for x: int in comp.get_width():
			var c: Color = comp.get_pixel(x, y)
			var p: Vector2i = o + Vector2i(x, y)
			if c.a8 == 0 or p.x < 0 or p.y < 0 or p.x >= dst.get_width() or p.y >= dst.get_height():
				continue
			if keep != null and keep.get_pixel(p.x, p.y).a8 > 0:
				continue
			dst.set_pixel(p.x, p.y, c)


static func count_diff(a: Image, b: Image) -> int:
	if a.get_data() == b.get_data():
		return 0
	var n: int = 0
	for y: int in a.get_height():
		for x: int in a.get_width():
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				n += 1
	return n


func _check_rig() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var chars: Array[Character] = []
	var feet_list: Array[Vector2i] = []
	for ci: int in Config.CLASSES.size():
		for dir: int in 4:
			var c: Character = Character.new()
			c.animate = false
			c.class_id = Config.CLASSES[ci]
			c.direction = dir as RigData.Dir
			var feet: Vector2i = Vector2i(60 + ci * 80, 60 + dir * 60)
			c.position = Vector2(origin + feet)
			world.entities.add_child(c)
			chars.append(c)
			feet_list.append(feet)
	var frames_checked: int = 0
	var action_frames: int = 0
	var total_mismatch: int = 0
	# Within a class column the rows go down the screen, so pasting in list order = the y-sort order
	# where an action cell (16 px below the feet) reaches the next row's cell (48 px above its feet).
	for anim: int in RigData.ANIM_NAMES.size():
		for f: int in RigData.frame_count(anim):
			var expected: Image = bg.duplicate() as Image
			for i: int in chars.size():
				var c: Character = chars[i]
				if RigData.is_action(anim) or RigData.is_pose(anim):
					c.show_action(anim, f)
				else:
					c.end_action()
					c.walking = anim == RigData.Anim.WALK
					c.frame = f
				paste(expected, compose(c.class_id, c.direction, anim, f), feet_list[i])
			var got: Image = await _capture()
			var n: int = count_diff(got, expected)
			frames_checked += 1
			if RigData.is_action(anim):
				action_frames += 1
			total_mismatch += n
			if n > 0 or save_all:
				_save(got, "rig_%s_%d_got.png" % [RigData.ANIM_NAMES[anim], f])
				_save(expected, "rig_%s_%d_expected.png" % [RigData.ANIM_NAMES[anim], f])
	for c: Character in chars:
		world.entities.remove_child(c)
		c.free()
	var line: String = "characters=%d frames=%d (actions %d) screens=%d pixels=%d mismatches=%d" % [chars.size(),
		frames_checked, action_frames, frames_checked, frames_checked * Config.VIEW_SIZE.x * Config.VIEW_SIZE.y,
		total_mismatch]
	if total_mismatch == 0:
		print("EVENSONG_RENDER rig ok %s" % line)
	else:
		_fail("rig", line)


## M4a: CPU composite of heretic animation `a` frame `f` facing `dir` (feet at COMPOSE_FEET). Written
## out from the 13차 hand-off, not from Heretic's own functions: rows south 0, east 1, north 2 (west =
## east, mirrored), the feet at a 32 cell's (16, 32) and a 64 cell's (32, 48).
const HERETIC_ROWS: Array[int] = [0, 1, 2, 1]

static func compose_heretic(dir: int, a: int, f: int) -> Image:
	var canvas: Image = Image.create_empty(COMPOSE_SIZE.x, COMPOSE_SIZE.y, false, Image.FORMAT_RGBA8)
	var sheet: Image = LightGen.to_rgba8(Heretic.SHEETS[a].get_image())
	var c: int = Heretic.CELLS[a]
	var r: Rect2i = Rect2i((HereticSim.FIRST_COLUMN[a] + f) * c, HERETIC_ROWS[dir] * c, c, c)
	var feet_in_cell: Vector2i = Vector2i(16, 32) if c == 32 else Vector2i(32, 48)
	canvas.blit_rect_mask(sheet, sheet, r, COMPOSE_FEET - feet_in_cell)
	if RigData.is_mirrored(dir):
		canvas.flip_x()
	return canvas


## M4a: every heretic frame in 4 directions against the CPU composite, then the HP bar.
func _check_heretic() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var nodes: Array[Heretic] = []
	var feet_list: Array[Vector2i] = []
	var sims: Array[HereticSim] = []
	for dir: int in 4:
		for col: int in 8:
			var h: HereticSim = HereticSim.new()
			h.facing = dir
			var feet: Vector2i = Vector2i(28 + col * 56, 50 + dir * 64)
			h.pos = Vector2(origin + feet)
			var n: Heretic = Heretic.new()
			world.entities.add_child(n)
			nodes.append(n)
			sims.append(h)
			feet_list.append(feet)
	var screens: int = 0
	var total: int = 0
	for a: int in HereticSim.ANIM_NAMES.size():
		var expected: Image = bg.duplicate() as Image
		for i: int in nodes.size():
			var h: HereticSim = sims[i]
			var col: int = i % 8
			var f: int = col % HereticSim.FRAME_COUNTS[a]
			_pose_heretic(h, a, f)
			nodes[i].show_sim(h)
			paste(expected, compose_heretic(h.facing, a, nodes[i].frame), feet_list[i])
		var got: Image = await _capture()
		var n: int = count_diff(got, expected)
		screens += 1
		total += n
		if n > 0 or save_all:
			_save(got, "heretic_%s_got.png" % HereticSim.ANIM_NAMES[a])
			_save(expected, "heretic_%s_expected.png" % HereticSim.ANIM_NAMES[a])
	# The HP bar of a hurt heretic (one node, the rest hidden).
	for i: int in nodes.size():
		nodes[i].visible = i == 0
	var hurt: HereticSim = sims[0]
	_pose_heretic(hurt, HereticSim.Anim.IDLE, 0)
	hurt.hp = Config.HERETIC_HP / 2
	nodes[0].show_sim(hurt)
	var bar_expected: Image = bg.duplicate() as Image
	paste(bar_expected, compose_heretic(hurt.facing, HereticSim.Anim.IDLE, nodes[0].frame), feet_list[0])
	var left: Vector2i = feet_list[0] + Vector2i(-Heretic.BAR_SIZE.x / 2 - 1, Heretic.BAR_Y - 1)
	bar_expected.fill_rect(Rect2i(left, Heretic.BAR_SIZE + Vector2i(2, 2)), Heretic.BAR_BACK)
	bar_expected.fill_rect(Rect2i(left + Vector2i.ONE, Vector2i(Heretic.bar_fill(0.5), Heretic.BAR_SIZE.y)), Heretic.BAR_FILL)
	var bar_got: Image = await _capture()
	var bar_n: int = count_diff(bar_got, bar_expected)
	if bar_n > 0 or save_all:
		_save(bar_got, "heretic_bar_got.png")
		_save(bar_expected, "heretic_bar_expected.png")
	for n2: Heretic in nodes:
		world.entities.remove_child(n2)
		n2.free()
	var line: String = "heretics=%d screens=%d mismatches=%d bar_mismatches=%d" % [nodes.size(), screens, total, bar_n]
	if total == 0 and bar_n == 0:
		print("EVENSONG_RENDER heretic ok %s" % line)
	else:
		_fail("heretic", line)


## Sets `h` to show animation `a` at frame `f` (HereticSim.frame() picks the frame from its state).
static func _pose_heretic(h: HereticSim, a: int, f: int) -> void:
	h.hp = Config.HERETIC_HP
	h.walking = a == HereticSim.Anim.WALK
	h.clock = f * (HereticSim.WALK_FRAME_TICKS if a == HereticSim.Anim.WALK else HereticSim.IDLE_FRAME_TICKS)
	h.state_ticks = 0
	match a:
		HereticSim.Anim.ATTACK:
			h.state = HereticSim.State.ATTACK
			var pre: int = HereticSim.hit_frame(h.row())
			h.state_ticks = f * Config.HERETIC_ATTACK_FRAME_TICKS if f < pre else Config.HERETIC_TELEGRAPH_TICKS + (f - pre) * Config.HERETIC_ATTACK_FRAME_TICKS
		HereticSim.Anim.HURT:
			h.state = HereticSim.State.HURT
			h.state_ticks = f * Config.HERETIC_HURT_FRAME_TICKS
		HereticSim.Anim.DEATH:
			h.state = HereticSim.State.DEAD
			h.state_ticks = f * Config.HERETIC_DEATH_FRAME_TICKS
		_:
			h.state = HereticSim.State.CHASE if a == HereticSim.Anim.WALK else HereticSim.State.IDLE


## M4a: the HUD bars for set vitals: HP 60 / 100 and stamina 20 (below the dash cost), then dead with
## the countdown; their pixels exactly.
func _check_bars() -> void:
	world.lighting.set_evening(false)
	_look_at(Vector2i(400, 400))
	var hud: Hud = Hud.new()
	root.add_child(hud)
	var p: Player = Player.new()
	p.vitals.hp = 60
	p.vitals.stamina = 20
	hud.bind_player(p)
	var got: Image = await _capture()
	var want: Dictionary[Vector2i, Color] = {}
	var hp_rect: Rect2i = Rect2i(Hud.BAR_AT, Hud.HP_BAR)
	var hp_fill: int = ceili(0.6 * Hud.HP_BAR.x)
	for y: int in range(hp_rect.position.y - 1, hp_rect.end.y + 1):
		for x: int in range(hp_rect.position.x - 1, hp_rect.end.x + 1):
			var inside: bool = hp_rect.has_point(Vector2i(x, y))
			want[Vector2i(x, y)] = Hud.FRAME_DARK if not inside else (Hud.HP_FILL if x < hp_rect.position.x + hp_fill else Hud.HP_LOST)
	var st_at: Vector2i = Hud.BAR_AT + Vector2i(0, Hud.HP_BAR.y + 3)
	var st_fill: int = ceili(0.2 * Hud.STAMINA_BAR.x)
	for x: int in range(st_at.x, st_at.x + Hud.STAMINA_BAR.x):
		for y: int in range(st_at.y, st_at.y + Hud.STAMINA_BAR.y):
			if x < st_at.x + st_fill:
				want[Vector2i(x, y)] = Hud.STAMINA_LOW
	var bad: int = 0
	for at: Vector2i in want:
		var c: Color = got.get_pixelv(at)
		if c.to_rgba32() != want[at].to_rgba32():
			bad += 1
	# Dead: the countdown's digits (3x) at the centre, ivory, with their shadow.
	p.vitals.life = Vitals.Life.DEAD
	p.vitals.life_ticks = 61
	hud.canvas.queue_redraw()
	var dead: Image = await _capture()
	var secs: int = Hud.respawn_seconds(p.vitals)
	var digit_px: int = 0
	var w: int = (str(secs).length() * 4 - 1) * Hud.COUNT_SCALE
	var top: Vector2i = Vector2i((Config.VIEW_SIZE.x - w) / 2, Hud.COUNT_TOP)
	var rows: Array = Hud.DIGITS[str(secs)[0].to_int()]
	for dy: int in 5:
		for dx: int in 3:
			if str(rows[dy])[dx] == "1":
				for sy: int in Hud.COUNT_SCALE:
					for sx: int in Hud.COUNT_SCALE:
						digit_px += 1
						if dead.get_pixel(top.x + dx * Hud.COUNT_SCALE + sx, top.y + dy * Hud.COUNT_SCALE + sy).to_rgba32() != Hud.DIGIT.to_rgba32():
							bad += 1
	root.remove_child(hud)
	hud.free()
	p.free()
	var line: String = "bar_pixels=%d digit_pixels=%d (%d s) mismatches=%d" % [want.size(), digit_px, secs, bad]
	if bad == 0:
		print("EVENSONG_RENDER bars ok %s" % line)
	else:
		_fail("bars", line)
		_save(got, "bars_got.png")
		_save(dead, "bars_dead_got.png")


## M6a: the crafting panel's opaque pixels (see the header).
func _check_crafting() -> void:
	world.lighting.set_evening(false)
	_look_at(Vector2i(400, 400))
	var hud: Hud = Hud.new()
	root.add_child(hud)
	var inv: Inventory = Inventory.new()
	for herb: StringName in [&"wild_healing", &"wild_buff", &"wild_poison"]:
		inv.add(herb, 4, ItemDB.Grade.COMMON)
		inv.add(herb, 2, ItemDB.Grade.FINE)
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ALCHEMY
	at.rect = Rect2i(10, 10, 3, 1)
	hud.crafting.open_for(at, inv, "herbalist")
	hud.crafting.selected = 2
	hud.crafting.queue_redraw()
	var got: Image = await _capture()
	var panel: CraftingPanel = hud.crafting
	var want: Dictionary[Vector2i, Color] = _panel_pixels(panel, true)
	var bad: int = _count_wrong(got, want)
	# A paladin: the FINE and poison rows are dimmed (darker than their icons), the others exact.
	panel.open_for(at, inv, "paladin")
	panel.selected = 1  # a dimmed row (its gold frame is not compared; row 0's would cover the header line)
	panel.queue_redraw()
	var dim_got: Image = await _capture()
	var want_free: Dictionary[Vector2i, Color] = {}
	var darker: int = 0
	var dim_px: int = 0
	var full: Dictionary[Vector2i, Color] = _panel_pixels(panel, false)
	for i: int in panel.recipes.size():
		var rect: Rect2i = panel.row_rect(i)
		var dimmed: bool = not Crafting.refusal(panel.recipes[i], "paladin", inv).is_empty()
		for p: Vector2i in full:
			if not rect.grow(1).has_point(p):
				continue
			if dimmed and _brightness(full[p]) > 0.6:  # the icons, arrows, digits (the dark frames barely change)
				dim_px += 1
				if _brightness(dim_got.get_pixelv(p)) < _brightness(full[p]) - 0.05:
					darker += 1
			elif not dimmed:
				want_free[p] = full[p]
	bad += _count_wrong(dim_got, want_free)
	if bad > 0 or save_all:
		_save(got, "crafting_got.png")
		_save(dim_got, "crafting_dim_got.png")
	var rows: int = panel.recipes.size()
	root.remove_child(hud)
	hud.free()
	var line: String = "rows=%d pixels=%d free_pixels=%d dimmed=%d/%d mismatches=%d" % [rows, want.size(),
		want_free.size(), darker, dim_px, bad]
	if bad == 0 and darker == dim_px and dim_px > 100 and rows == 6:
		print("EVENSONG_RENDER crafting ok %s" % line)
	else:
		_fail("crafting", line)


## The opaque pixels the crafting panel draws (viewport px -> colour): frames, the station icon, the
## underline, each row's slots, icons (not under a count or the FINE dot), arrow and mark, and (with
## `selected`) the selected row's gold frame.
static func _panel_pixels(panel: CraftingPanel, selected: bool) -> Dictionary[Vector2i, Color]:
	var want: Dictionary[Vector2i, Color] = {}
	var p: Rect2i = panel.panel_rect()
	_frame_pixels(want, p, Hud.FRAME_DARK)
	_frame_pixels(want, p.grow(-1), Hud.FRAME)
	_icon_pixels(want, &"alchemy_table", panel.header_icon_at(), Rect2i())
	for x: int in range(p.position.x + CraftingPanel.PAD, p.end.x - CraftingPanel.PAD):
		want[Vector2i(x, p.position.y + CraftingPanel.PAD + CraftingPanel.HEADER - 1)] = Hud.SELECT_INNER
	for i: int in panel.recipes.size():
		var r: Crafting.Recipe = panel.recipes[i]
		for slot: Array in [[panel.input_slot(i), r.inputs[0].item, r.inputs[0].count, r.inputs[0].grade],
				[panel.output_slot(i), r.output, r.out_count, r.out_grade]]:
			var o: Vector2i = slot[0]
			var item: StringName = slot[1]
			var n: int = slot[2]
			var g: int = slot[3]
			var sq: Rect2i = Rect2i(o, Vector2i(Hud.SLOT, Hud.SLOT))
			_frame_pixels(want, sq, Hud.FRAME_DARK)
			_frame_pixels(want, sq.grow(-1), Hud.FRAME)
			var skip: Rect2i = Rect2i(o + Vector2i(Hud.SLOT - 3 - 4 * str(n).length(), Hud.SLOT - 8), Vector2i(4 * str(n).length() + 2, 7)) \
				if n > 1 else Rect2i()
			_icon_pixels(want, item, o + Vector2i(1, 1), skip, Rect2i(o + Vector2i(2, 2), Vector2i(2, 2)) if g == ItemDB.Grade.FINE else Rect2i())
			for sy: int in range(skip.position.y, skip.end.y):
				for sx: int in range(skip.position.x, skip.end.x):
					want.erase(Vector2i(sx, sy))  # the count and its shadow cover the frame there too
			if g == ItemDB.Grade.FINE:
				for d: Vector2i in [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3), Vector2i(3, 3)]:
					want[o + d] = Hud.FINE_MARK
		_rows_pixels(want, CraftingPanel.ARROW, panel.row_rect(i).position + Vector2i(Hud.SLOT + CraftingPanel.ARROW_GAP,
			(CraftingPanel.ROW - 5) / 2), Hud.DIGIT)
		if not r.classes.is_empty():
			_rows_pixels(want, CraftingPanel.MARK, panel.output_slot(i) + Vector2i(Hud.SLOT + 2, (CraftingPanel.ROW - 5) / 2),
				CraftingPanel.MARK_OK if r.allows(panel.class_id) else CraftingPanel.MARK_NO)
		if selected and i == panel.selected:
			_frame_pixels(want, panel.row_rect(i).grow(1), Hud.SELECT)
	return want


static func _frame_pixels(want: Dictionary[Vector2i, Color], r: Rect2i, c: Color) -> void:
	for x: int in range(r.position.x, r.end.x):
		want[Vector2i(x, r.position.y)] = c
		want[Vector2i(x, r.end.y - 1)] = c
	for y: int in range(r.position.y + 1, r.end.y - 1):
		want[Vector2i(r.position.x, y)] = c
		want[Vector2i(r.end.x - 1, y)] = c


static func _icon_pixels(want: Dictionary[Vector2i, Color], item: StringName, at: Vector2i, skip: Rect2i, skip2: Rect2i = Rect2i()) -> void:
	var img: Image = LightGen.to_rgba8(ItemIcons.texture_for(item).get_image())
	for y: int in img.get_height():
		for x: int in img.get_width():
			var p: Vector2i = at + Vector2i(x, y)
			if img.get_pixel(x, y).a8 == 255 and not skip.has_point(p) and not skip2.has_point(p):
				want[p] = img.get_pixel(x, y)


static func _rows_pixels(want: Dictionary[Vector2i, Color], rows: Array, at: Vector2i, c: Color) -> void:
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			if row[x] == "1":
				want[at + Vector2i(x, y)] = c


static func _count_wrong(img: Image, want: Dictionary[Vector2i, Color]) -> int:
	var bad: int = 0
	for p: Vector2i in want:
		if img.get_pixelv(p).to_rgba32() != want[p].to_rgba32():
			bad += 1
	return bad


## M6a: the alchemy table, a poisoned heretic, a bottle in flight and two splashes against their CPU
## composites; a player's effect marks and the HUD's effect icons (see the header).
func _check_potions() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var table_at: Vector2i = Vector2i(origin.x / Config.TILE + 3, origin.y / Config.TILE + 4)
	var edits: Array[EditLog.WorldEdit] = []
	for x: int in range(table_at.x - 1, table_at.x + 2):
		edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(x, table_at.y), WorldData.PLACEABLE_ALCHEMY))
	for e: EditLog.WorldEdit in edits:
		world.apply_edit(e)
	var rect: Rect2i = Rect2i(table_at - Vector2i(1, 0), Config.ALCHEMY_FOOTPRINT)
	var a: Arena = Arena.mirror(world.data)
	var h: HereticSim = HereticSim.new()
	h.id = 1
	h.pos = Vector2(origin + Vector2i(170, 120))
	h.poison_ticks = 100
	a.heretics.append(h)
	var f: Arena.Flask = Arena.Flask.new()
	f.id = 2
	f.item = &"potion_poison"
	f.origin = Vector2(origin + Vector2i(260, 120))
	f.target = f.origin + Vector2(80, 0)
	f.pos = f.origin + Vector2(40, 0)
	a.flasks.append(f)
	var splashes: Array[Arena.Splash] = []
	for k: int in 2:
		var s: Arena.Splash = Arena.Splash.new()
		s.id = 3 + k
		s.item = [&"potion_healing", &"potion_buff"][k]
		s.pos = Vector2(origin + Vector2i(120 + k * 90, 210))
		s.age = k * Config.SPLASH_SHOW_TICKS / CombatView.SPLASH_FRAMES
		a.splashes.append(s)
		splashes.append(s)
	var view: CombatView = CombatView.new()
	world.add_child(view)
	view.setup(a, world.entities)
	view.sync()
	var got: Image = await _capture()
	var expected: Image = bg.duplicate() as Image
	var table_img: Image = LightGen.to_rgba8(FixtureView.TABLE.get_image())
	# Written out here (not FixtureView.table_origin): the art centred on the 3 tiles, its last opaque row
	# (measured from the image) on the footprint's last pixel row.
	var bottom: int = 0
	for y: int in table_img.get_height():
		for x: int in table_img.get_width():
			if table_img.get_pixel(x, y).a8 > 0:
				bottom = y
	var table_top_left: Vector2i = Vector2i(rect.position.x * Config.TILE + (rect.size.x * Config.TILE - table_img.get_width()) / 2,
		rect.end.y * Config.TILE - 1 - bottom)
	_paste_at(expected, table_img, table_top_left - origin)
	var hfeet: Vector2i = Vector2i(h.pos.round()) - origin
	paste(expected, compose_heretic(h.facing, HereticSim.Anim.IDLE, 0), hfeet)
	_paste_at(expected, EffectMarks.image(EffectMarks.Kind.POISON), hfeet + EffectMarks.icon_offset(0, 1))
	var bottle: Image = LightGen.to_rgba8(ItemIcons.texture_for(&"potion_poison").get_image())
	_paste_at(expected, bottle, Vector2i(f.pos.round()) - origin + CombatView.flask_offset(f.progress()))
	for s2: Arena.Splash in splashes:
		_paste_at(expected, CombatView.splash_image(Potions.effect_of(s2.item), CombatView.splash_frame(s2.age)),
			Vector2i(s2.pos.round()) - origin - Vector2i(CombatView.SPLASH_HALF, CombatView.SPLASH_HALF))
	var n: int = count_diff(got, expected)
	var drawn: int = count_diff(got, bg)
	if n > 0 or save_all:
		_save(got, "potions_got.png")
		_save(expected, "potions_expected.png")
	# M6-fix: in the dark (the evening on, outside the light) the bottle and the splashes keep their own colours
	# (unshaded like the bolt and the marks; the bottle was shaded and all but vanished in the dark dungeon).
	world.lighting.set_evening(true)
	var dark: Image = await _capture()
	world.lighting.set_evening(false)
	var lit_want: Dictionary[Vector2i, Color] = {}
	_image_pixels(lit_want, bottle, Vector2i(f.pos.round()) - origin + CombatView.flask_offset(f.progress()))
	var bottle_pixels: int = lit_want.size()
	for s3: Arena.Splash in splashes:
		_image_pixels(lit_want, CombatView.splash_image(Potions.effect_of(s3.item), CombatView.splash_frame(s3.age)),
			Vector2i(s3.pos.round()) - origin - Vector2i(CombatView.SPLASH_HALF, CombatView.SPLASH_HALF))
	var dark_bad: int = _count_wrong(dark, lit_want)
	var darker: int = 0  # the background around them did darken (the evening is on)
	for y: int in range(0, dark.get_height(), 8):
		for x: int in range(0, dark.get_width(), 8):
			if not lit_want.has(Vector2i(x, y)) and _brightness(dark.get_pixel(x, y)) < _brightness(bg.get_pixel(x, y)) * LIT_RATIO:
				darker += 1
	if dark_bad > 0 or save_all:
		_save(dark, "potions_dark_got.png")
	view.clear()
	world.remove_child(view)
	view.free()
	for e2: EditLog.WorldEdit in edits:
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, e2.cell, WorldData.PLACEABLE_NONE))
	# A player with both effects: its marks over the head; the HUD's icons and time-left bars.
	var p: Player = Player.new()
	world.entities.add_child(p)
	p.local_input = false  # no ticks: the effects stay as set
	p.setup(world.data, "cleric", Vector2(origin + Vector2i(240, 150)))
	p.apply_potion(&"potion_buff", ItemDB.Grade.FINE)
	p.apply_potion(&"potion_poison", ItemDB.Grade.COMMON)
	p.vitals.buff_ticks = Config.BUFF_TICKS[ItemDB.Grade.FINE] / 2
	var hud: Hud = Hud.new()
	root.add_child(hud)
	hud.bind_player(p)
	var marks_got: Image = await _capture()
	var want: Dictionary[Vector2i, Color] = {}
	var pfeet: Vector2i = Vector2i(p.sim_position.round()) - origin
	for i: int in 2:
		var img: Image = EffectMarks.image(i)
		_image_pixels(want, img, pfeet + EffectMarks.icon_offset(i, 2))
		_image_pixels(want, img, Hud.effect_icon_at(i))
		var fill: int = Hud.effect_fill(p.vitals.buff_ticks, Config.BUFF_TICKS) if i == EffectMarks.Kind.BUFF \
			else Hud.effect_fill(p.vitals.poison_ticks, Config.POISON_TICKS)
		for x: int in EffectMarks.SIZE:
			want[Hud.effect_icon_at(i) + Vector2i(x, EffectMarks.SIZE + 1)] = Hud.EFFECT_LEFT if x < fill else Hud.FRAME_DARK
	var mark_bad: int = _count_wrong(marks_got, want)
	if mark_bad > 0 or save_all:
		_save(marks_got, "potions_marks_got.png")
	root.remove_child(hud)
	hud.free()
	world.entities.remove_child(p)
	p.free()
	var line: String = "screen_mismatches=%d drawn=%d mark_pixels=%d mark_mismatches=%d dark_pixels=%d (bottle %d) dark_mismatches=%d darkened=%d" % [
		n, drawn, want.size(), mark_bad, lit_want.size(), bottle_pixels, dark_bad, darker]
	if n == 0 and drawn > 1000 and mark_bad == 0 and want.size() > 100 and dark_bad == 0 and bottle_pixels > 50 			and darker > 500:
		print("EVENSONG_RENDER potions ok %s" % line)
	else:
		_fail("potions", line)


func _check_potions_net() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var tick: int = 2000
	var a: Arena = Arena.new()
	a.setup(world.data, Config.DEFAULT_SEED)
	a.spawning = false
	a.logging = true
	a.now = tick
	var h: HereticSim = a.spawn_heretic(Vector2(origin + Vector2i(300, 130)) + Vector2(0.25, 0.25))
	a.poison_heretic(h, Config.POISON_DAMAGE[ItemDB.Grade.FINE], Config.POISON_TICKS[ItemDB.Grade.FINE])
	var thrower: Player = Player.new()
	thrower.local_input = false
	thrower.setup(world.data, "herbalist", Vector2(origin + Vector2i(90, 200)) + Vector2(0.4, 0.3))
	var events: Array[NetProtocol.ShotEvent] = []
	var no_players: Array[Player] = []
	var first: Arena.Flask = a.throw_potion(thrower, &"potion_healing", ItemDB.Grade.FINE, thrower.sim_position + Vector2(60, -40), 1)
	var second: Arena.Flask = null
	for t: int in 40:
		a.now = tick + t
		if first.done and second == null and a.splashes.size() == 1 and a.splashes[0].age == 3:
			second = a.throw_potion(thrower, &"potion_poison", ItemDB.Grade.FINE, Combat.body_centre(h.pos), 1)
		a.step(no_players)
		events.append_array(a.shot_events)
		a.shot_events.clear()
		if second != null and not second.done and second.progress() > 0.4:
			break
	var now: int = a.now
	var p: Player = Player.new()
	p.local_input = false
	p.setup(world.data, "cleric", Vector2(origin + Vector2i(200, 90)))
	p.apply_potion(&"potion_buff", ItemDB.Grade.FINE)
	p.apply_potion(&"potion_poison", ItemDB.Grade.COMMON)
	world.entities.add_child(p)
	var host_v: CombatView = CombatView.new()
	host_v.name = &"HostPotions"
	world.add_child(host_v)
	host_v.setup(a, world.entities)
	host_v.sync([p] as Array[Player])
	var host_img: Image = await _capture()
	var host_flasks: int = a.flasks.size()
	var host_splashes: int = a.splashes.size()
	host_v.clear()
	world.remove_child(host_v)
	host_v.free()
	world.entities.remove_child(p)
	# The client: the wire, decoded.
	var payload: PackedByteArray = NetProtocol.encode_enemies(now, Config.MAP_SURFACE, 0, a.enemy_states(now))
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_SURFACE, world.data)
	nc.local_slot = 2
	nc.on_batch(NetProtocol.decode_enemies(payload), payload, true)
	nc.on_shots(NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_SURFACE, events)))
	nc.sample(float(now), 0.0)
	for hh: HereticSim in nc.arena.heretics:
		hh.clock = h.clock  # the idle cycle is the client's own clock; the same frame here
	var st: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
	st.pos = p.sim_position
	st.facing = p.facing
	st.vitals = p.vitals.copy()
	var wire: NetProtocol.StateBatch = NetProtocol.decode_states(NetProtocol.encode_states(now, [st] as Array[NetProtocol.PlayerState]))
	var client_p: Player = Player.new()
	client_p.local_input = false
	client_p.setup(world.data, "cleric", p.sim_position)
	client_p.show_state(wire.states[0].pos, wire.states[0].facing, false, false, -1, 0, wire.states[0].vitals)
	world.entities.add_child(client_p)
	var client_v: CombatView = CombatView.new()
	client_v.name = &"ClientPotions"
	world.add_child(client_v)
	client_v.setup(nc.arena, world.entities)
	client_v.sync([client_p] as Array[Player])
	var client_img: Image = await _capture()
	var marks: Array[int] = client_p.effect_marks.shown.duplicate()
	var foe_marked: bool = false
	for hn2: Heretic in client_v.heretics.values():
		foe_marked = hn2.marks.shown == ([EffectMarks.Kind.POISON] as Array[int])
	client_v.clear()
	world.remove_child(client_v)
	client_v.free()
	world.entities.remove_child(client_p)
	client_p.free()
	p.free()
	thrower.free()
	var n: int = count_diff(client_img, host_img)
	var drawn: int = count_diff(host_img, bg)
	var ok_scene: bool = n == 0 and drawn > 1000 and host_flasks == 1 and host_splashes == 1 and nc.arena.flasks.size() == 1 \
		and nc.arena.splashes.size() == 1 and foe_marked and marks == ([EffectMarks.Kind.BUFF, EffectMarks.Kind.POISON] as Array[int])
	if n > 0 or save_all:
		_save(host_img, "potions_net_host.png")
		_save(client_img, "potions_net_client.png")
	# The client's crafting panel: a table that came in a world snapshot, the inventory in an inventory message.
	var table_at: Vector2i = Vector2i(origin.x / Config.TILE + 5, origin.y / Config.TILE + 6)
	var edits: Array[EditLog.WorldEdit] = []
	for x: int in range(table_at.x - 1, table_at.x + 2):
		edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(x, table_at.y), WorldData.PLACEABLE_ALCHEMY))
	for e: EditLog.WorldEdit in edits:
		world.apply_edit(e)
	var feet: Vector2 = Vector2((table_at.x + 0.5) * Config.TILE, (table_at.y + 2) * Config.TILE - 2)
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(world.data)
	var rx: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
	for i: int in packed.chunk_count():
		rx.add(packed.chunk(i))
	var got_data: WorldData = rx.finish(packed.chunk_count(), packed.bytes.size(), packed.packed_md5, packed.raw_size,
		packed.world_md5, Config.MAP_SURFACE)
	for e2: EditLog.WorldEdit in edits:
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, e2.cell, WorldData.PLACEABLE_NONE))
	var inv: Inventory = Inventory.new()
	inv.add(&"wild_healing", 4, ItemDB.Grade.FINE)
	inv.add(&"wild_poison", 2, ItemDB.Grade.COMMON)
	inv.add(&"potion_buff", 3, ItemDB.Grade.COMMON)
	var hud: Hud = Hud.new()
	root.add_child(hud)
	var at_off: Crafting.StationAt = Crafting.StationAt.new()
	at_off.kind = Crafting.ALCHEMY
	at_off.rect = Rect2i(table_at - Vector2i(1, 0), Config.ALCHEMY_FOOTPRINT)
	hud.crafting.open_for(at_off, inv, "herbalist")
	var panel_off: Image = await _capture()
	var rows_off: int = hud.crafting.recipes.size()
	var inv_c: Inventory = Inventory.new()
	SessionClient.take_inventory(inv_c, NetProtocol.decode_inventory(NetProtocol.encode_inventory(inv, 7)), inv.selected)
	var at_c: Crafting.StationAt = Crafting.station_near(got_data, feet) if got_data != null else null
	var panel_ok: bool = at_c != null and at_c.rect == at_off.rect
	if panel_ok:
		hud.crafting.open_for(at_c, inv_c, "herbalist")
	var panel_c: Image = await _capture()
	var rows_c: int = hud.crafting.recipes.size()
	root.remove_child(hud)
	hud.free()
	var pn: int = count_diff(panel_c, panel_off)
	var panel_drawn: int = count_diff(panel_off, bg)
	if pn > 0 or save_all:
		_save(panel_off, "potions_net_panel_offline.png")
		_save(panel_c, "potions_net_panel_client.png")
	panel_ok = panel_ok and pn == 0 and rows_c == rows_off and rows_off == 4 and panel_drawn > 1000
	var line: String = "client_vs_host=%d pixels_drawn=%d flasks=%d splashes=%d marks=%s foe_marked=%s panel_rows=%d/%d panel_vs_offline=%d panel_drawn=%d" % [
		n, drawn, nc.arena.flasks.size(), nc.arena.splashes.size(), marks, foe_marked, rows_c, rows_off, pn, panel_drawn]
	if ok_scene and panel_ok:
		print("EVENSONG_RENDER potions_net ok %s" % line)
	else:
		_fail("potions_net", line)


## Pastes the opaque pixels of `img` with its top-left at screen point `at`.
static func _paste_at(dst: Image, img: Image, at: Vector2i) -> void:
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			var q: Vector2i = at + Vector2i(x, y)
			if c.a8 == 0 or q.x < 0 or q.y < 0 or q.x >= dst.get_width() or q.y >= dst.get_height():
				continue
			dst.set_pixelv(q, c)


static func _image_pixels(want: Dictionary[Vector2i, Color], img: Image, at: Vector2i) -> void:
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a8 == 255:
				want[at + Vector2i(x, y)] = img.get_pixel(x, y)


## M4b: the host's combat as the host draws it and as a client draws it from the wire (see the header).
func _check_combat_net() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var tick: int = 1000
	var host_a: Arena = Arena.mirror(world.data)
	var poses: Array[Array] = [  # [state, state ticks, hp, flash, walking, facing]
		[HereticSim.State.ATTACK, 12, Config.HERETIC_HP, 0, false, RigData.Dir.EAST],
		[HereticSim.State.HURT, 7, 22, 4, false, RigData.Dir.WEST],
		[HereticSim.State.DEAD, 9, 0, 2, false, RigData.Dir.SOUTH],
		[HereticSim.State.CHASE, 0, 30, 0, true, RigData.Dir.NORTH],
		[HereticSim.State.EDGE, 40, 14, 0, false, RigData.Dir.SOUTH],
	]
	for i: int in poses.size():
		var pose: Array = poses[i]
		var h: HereticSim = host_a.spawn_heretic(Vector2(origin + Vector2i(60 + i * 80, 120)) + Vector2(0.25, 0.25))
		h.state = pose[0]
		h.state_ticks = pose[1]
		h.hp = pose[2]
		h.flash_ticks = pose[3]
		h.walking = pose[4]
		h.facing = pose[5]
		h.clock = tick
	var shots: Array[Array] = [[&"bow", 20, Vector2(origin + Vector2i(120, 200)) + Vector2(0.3, 0.2)],
		[&"holy_light", 150, Vector2(origin + Vector2i(300, 210)) + Vector2(0.2, 0.3)]]
	var events: Array[NetProtocol.ShotEvent] = []
	for s: Array in shots:
		var item: StringName = s[0]
		var aim: int = s[1]
		var at: Vector2 = s[2]
		var a: Combat.Attack = Combat.attack_for(item)
		var shot: Arena.Shot = Arena.Shot.new()
		shot.id = host_a.next_id
		host_a.next_id += 1
		shot.kind = a.kind
		shot.dir = Combat.aim_vector(aim)
		shot.aim = aim
		shot.item = item
		shot.pos = at
		host_a.shots.append(shot)
		var e: NetProtocol.ShotEvent = NetProtocol.ShotEvent.new()
		e.id = shot.id
		e.item = item
		e.aim = aim
		e.owner = 3
		e.tick = tick
		e.pos = at - shot.dir * (a.speed / Config.NET_TICK_RATE)  # let go this tick: one step flown
		events.append(e)
	var down_feet: Vector2 = Vector2(origin + Vector2i(380, 200))
	var host_p: Player = Player.new()
	host_p.local_input = false
	host_p.setup(world.data, "archer", down_feet, RigData.Dir.EAST)
	host_p.take_hit(Config.PLAYER_HP_MAX)
	host_p.vitals.life_ticks = 200
	host_p.vitals.revive_ticks = 120
	host_p.vitals.flash_ticks = 0
	host_p.teleport(down_feet)  # its own vitals, drawn as the host has them
	world.entities.add_child(host_p)
	var host_v: CombatView = CombatView.new()
	host_v.name = &"HostCombat"
	world.add_child(host_v)
	host_v.setup(host_a, world.entities)
	host_v.sync([host_p] as Array[Player])
	var host_img: Image = await _capture()
	host_v.clear()
	world.remove_child(host_v)
	host_v.free()
	world.entities.remove_child(host_p)
	# The client: the wire, decoded.
	var payload: PackedByteArray = NetProtocol.encode_enemies(tick, Config.MAP_SURFACE, 0, host_a.enemy_states(tick))
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_SURFACE, world.data)
	nc.local_slot = 1
	nc.on_batch(NetProtocol.decode_enemies(payload), payload, true)
	nc.on_shots(NetProtocol.decode_shots(NetProtocol.encode_shots(Config.MAP_SURFACE, events)))
	nc.sample(float(tick), 0.0)
	for h: HereticSim in nc.arena.heretics:
		h.clock = tick  # the walk cycle is the client's own clock; the same frame here
	var st: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
	st.pos = down_feet
	st.facing = host_p.facing
	st.vitals = host_p.vitals.copy()
	var wire: NetProtocol.StateBatch = NetProtocol.decode_states(NetProtocol.encode_states(tick, [st] as Array[NetProtocol.PlayerState]))
	var client_p: Player = Player.new()
	client_p.local_input = false
	client_p.setup(world.data, "archer", down_feet, RigData.Dir.EAST)
	client_p.show_state(wire.states[0].pos, wire.states[0].facing, false, false, -1, 0, wire.states[0].vitals)
	world.entities.add_child(client_p)
	var client_v: CombatView = CombatView.new()
	client_v.name = &"ClientCombat"
	world.add_child(client_v)
	client_v.setup(nc.arena, world.entities)
	client_v.sync([client_p] as Array[Player])
	var client_img: Image = await _capture()
	client_v.clear()
	world.remove_child(client_v)
	client_v.free()
	world.entities.remove_child(client_p)
	client_p.free()
	host_p.free()
	var n: int = count_diff(client_img, host_img)
	var drawn: int = count_diff(host_img, bg)
	var line: String = "heretics=%d shots=%d downed=1 client_vs_host=%d pixels_drawn=%d" % [nc.arena.heretics.size(),
		nc.arena.shots.size(), n, drawn]
	if n > 0 or save_all:
		_save(host_img, "combat_net_host.png")
		_save(client_img, "combat_net_client.png")
	if n == 0 and drawn > 2000 and nc.arena.heretics.size() == poses.size() and nc.arena.shots.size() == shots.size():
		print("EVENSONG_RENDER combat_net ok %s" % line)
	else:
		_fail("combat_net", line)


## M2b: gatherables (ItemView, world pictures) and a drop (its icon) drawn exactly on their tiles.
func _check_items() -> void:
	world.lighting.set_evening(false)
	var data: WorldData = world.data
	var cells: Array[Vector2i] = WorldItems.gatherable_cells(data)
	if cells.is_empty():
		_fail("items", "no gatherables in the world")
		return
	# Centre on the gatherable with the most others on its screen (but its screen inside the map).
	var c0: Vector2i = cells[0]
	var best: int = -1
	var half: Vector2i = Config.VIEW_SIZE / 2 / Config.TILE
	for c: Vector2i in cells:
		if c.x < half.x or c.y < half.y or c.x >= data.size.x - half.x or c.y >= data.size.y - half.y:
			continue
		var around: int = 0
		for o: Vector2i in cells:
			if absi(o.x - c.x) < half.x and absi(o.y - c.y) < half.y:
				around += 1
		if around > best:
			best = around
			c0 = c
	var drop_cell: Vector2i = c0 + Vector2i(2, 1)
	var drop: WorldData.Drop = WorldData.Drop.new(data.new_drop_id(), &"pickaxe", 1, ItemDB.Grade.NONE,
		drop_cell * Config.TILE + Vector2i(Config.TILE / 2, Config.TILE / 2))
	world.apply_edit(EditLog.WorldEdit.drop_put(drop))
	var origin: Vector2i = _look_at(c0 * Config.TILE + Vector2i(8, 8))
	var sprites: Array[Sprite2D] = []
	sprites.append_array(world.items.plants.values())
	sprites.append_array(world.items.drops.values())
	for sp: Sprite2D in sprites:
		sp.visible = false
	var bg: Image = await _capture()
	for sp: Sprite2D in sprites:
		sp.visible = true
	var got: Image = await _capture()
	var expected: Image = bg.duplicate() as Image
	var screen: Rect2i = Rect2i(origin, Config.VIEW_SIZE)
	var shown: int = 0
	for c: Vector2i in cells:
		var top_left: Vector2i = c * Config.TILE
		if screen.intersects(Rect2i(top_left, Vector2i(Config.TILE, Config.TILE))):
			_blend(expected, ItemView.world_picture(WorldItems.gatherable_at(data, c)), top_left - origin)
			shown += 1
	_blend(expected, ItemIcons.texture_for(drop.item), drop.pos - Vector2i(8, 8) - origin)
	var n: int = count_diff(got, expected)
	world.apply_edit(EditLog.WorldEdit.drop_remove(drop.id))
	var line: String = "gatherables_on_screen=%d drops=1 pixels=%d mismatches=%d" % [shown, Config.VIEW_SIZE.x *
		Config.VIEW_SIZE.y, n]
	if n > 0 or save_all:
		_save(got, "items_got.png")
		_save(expected, "items_expected.png")
	if n == 0 and shown > 0:
		print("EVENSONG_RENDER items ok %s" % line)
	else:
		_fail("items", line)


## M5a: the ground's PNG per TilesetBuilder part id (perf [1]: GroundView.part_at), and the watered copies of the soil ones (written out here).
const GROUND_FILES: Dictionary[int, String] = {
	0: "tiles_grass-soil_v03.png", 1: "tiles_grass-corruption_v05.png",
	10: "tiles_grass_var_1_v02.png", 11: "tiles_grass_var_2_v02.png", 12: "tiles_grass_var_3_v02.png",
	13: "tiles_grass_var_4_v02.png", 20: "tiles_soil_var_1_v01.png", 21: "tiles_soil_var_2_v01.png",
	30: "tiles_ash_var_1_v02.png", 31: "tiles_ash_var_2_v02.png", 32: "tiles_ash_var_3_v02.png",
}
const WET_FILES: Dictionary[int, String] = {
	0: "tiles_grass-soil_v03_watered.png", 20: "tiles_soil_var_1_v01_watered.png", 21: "tiles_soil_var_2_v01_watered.png",
}
## The crops sheet's mound browns -> the dry / watered soil's (04-env prompts.md: the mound takes the soil's colours),
## the seed mound's two lighter browns only in column 0, the harvest column (5) never.
const MOUND_TO_DRY: Dictionary[int, int] = {0x5b2e15: 0x56321b, 0x723f0e: 0x6a4528, 0x83501c: 0x7f5531}
const MOUND_TO_WET: Dictionary[int, int] = {0x5b2e15: 0x331f16, 0x723f0e: 0x4b3021, 0x83501c: 0x5c3c27}
const SEED_TO_DRY: Dictionary[int, int] = {0x8c5a2c: 0x6a4528, 0xb0814e: 0x7f5531}
const SEED_TO_WET: Dictionary[int, int] = {0x8c5a2c: 0x4b3021, 0xb0814e: 0x84603f}


static func _png(file: String) -> Image:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://art/" + file))
	img.convert(Image.FORMAT_RGBA8)
	return img


## The crop sheet cell (col, row) with its mound in the dry or the watered soil's colours.
static func _crop_cell(sheet: Image, col: int, row: int, is_wet: bool) -> Image:
	var cell: Image = sheet.get_region(Rect2i(col * 16, row * 16, 16, 16))
	var mound: Dictionary[int, int] = MOUND_TO_WET if is_wet else MOUND_TO_DRY
	var seed_mound: Dictionary[int, int] = SEED_TO_WET if is_wet else SEED_TO_DRY
	for y: int in 16:
		for x: int in 16:
			var c: Color = cell.get_pixel(x, y)
			var rgb: int = (c.r8 << 16) | (c.g8 << 8) | c.b8
			var to: int = mound.get(rgb, -1)
			if to < 0 and col == 0:
				to = seed_mound.get(rgb, -1)
			if c.a8 > 0 and to >= 0 and col != 5:
				cell.set_pixel(x, y, Color8((to >> 16) & 0xff, (to >> 8) & 0xff, to & 0xff, c.a8))
	return cell


## M5a: tilled and watered soil and the crops (see the header).
func _check_fields() -> void:
	world.lighting.set_evening(false)
	var data: WorldData = world.data
	var centre: Vector2 = data.altar_center_px()
	var origin: Vector2i = _look_at(Vector2i(centre) + Vector2i(0, 8))
	var screen: Rect2i = Rect2i(origin, Config.VIEW_SIZE)
	# Field tiles: wholly lit, on the screen, nothing on them, soil allowed; grass ones get tilled first.
	var cells: Array[Vector2i] = []
	var tilled: Array[Vector2i] = []
	for y: int in range(data.altar_rect.position.y - 8, data.altar_rect.end.y + 8):
		for x: int in range(data.altar_rect.position.x - 8, data.altar_rect.end.x + 8):
			var c: Vector2i = Vector2i(x, y)
			if not screen.encloses(Rect2i(c * 16, Vector2i(16, 16))) or not Farming.in_light(data, c) \
					or data.get_value(WorldData.Layer.PLACEABLE, c) != 0 or data.get_value(WorldData.Layer.VEGETATION, c) != 0 \
					or not data.can_set_terrain(c, Terrain.SOIL):
				continue
			cells.append(c)
			if data.terrain_at(c) == Terrain.GRASS:
				tilled.append(c)
	for c: Vector2i in tilled:
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c, Terrain.SOIL))
	var hidden: Array[CanvasItem] = []
	for n: Node in world.entities.get_children():
		var ci: CanvasItem = n as CanvasItem
		if ci != null and ci.visible:
			ci.visible = false
			hidden.append(ci)
	world.decals.visible = false
	var ground_got: Image = await _capture()
	# The ground from the PNG files: every display cell on the screen, the tile it shows.
	var ground_want: Image = Image.create_empty(Config.VIEW_SIZE.x, Config.VIEW_SIZE.y, false, Image.FORMAT_RGBA8)
	var files: Dictionary[int, Image] = {}
	var unknown: int = 0
	for dy: int in range(origin.y / 16 - 2, (origin.y + Config.VIEW_SIZE.y) / 16 + 2):
		for dx: int in range(origin.x / 16 - 2, (origin.x + Config.VIEW_SIZE.x) / 16 + 2):
			var drawn: Vector3i = world.ground.part_at(Vector2i(dx, dy))
			if not GROUND_FILES.has(drawn.x):
				unknown += 1
				continue
			if not files.has(drawn.x):
				files[drawn.x] = _png("tiles/" + GROUND_FILES[drawn.x])
			ground_want.blit_rect(files[drawn.x], Rect2i(drawn.y * 16, drawn.z * 16, 16, 16), Vector2i(dx * 16 + 8, dy * 16 + 8) - origin)
	var ground_bad: int = count_diff(ground_got, ground_want)
	# The fields: 3 kinds x (stages 0..4, withered), every 4th wet; then wet bare soil; the rest dry bare soil.
	var sheet: Image = _png("env/crops_v03_sheet.png")
	var want: Image = ground_got.duplicate() as Image
	var wet_cells: Array[Vector2i] = []
	var crop_cells: Array[Vector2i] = []
	var crop_images: Array[Image] = []
	for i: int in cells.size():
		var c: Vector2i = cells[i]
		var f: Farming.Field = null
		if i < 18:
			f = Farming.Field.new(1 + i / 6, mini(i % 6, Farming.RIPE_STAGE), i % 4 == 0, false, i % 6 == 5)
		elif i < 24:
			f = Farming.Field.new(Farming.KIND_NONE, 0, true)
		if f == null:
			continue
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c, f.value()))
		if f.wet:
			wet_cells.append(c)
		if f.kind != Farming.KIND_NONE:
			crop_cells.append(c)
			crop_images.append(_crop_cell(sheet, 6 if f.withered else f.stage, f.kind - 1, f.wet))
	for c: Vector2i in wet_cells:
		for k: int in 4:
			var q: Vector2i = Vector2i(k % 2, k / 2)
			var drawn2: Vector3i = world.ground.part_at(c + q - Vector2i.ONE)
			if not WET_FILES.has(drawn2.x):
				unknown += 1
				continue
			if not files.has(100 + drawn2.x):
				files[100 + drawn2.x] = _png("tiles/" + WET_FILES[drawn2.x])
			want.blit_rect(files[100 + drawn2.x], Rect2i(drawn2.y * 16 + (1 - q.x) * 8, drawn2.z * 16 + (1 - q.y) * 8, 8, 8),
				c * 16 + q * 8 - origin)
	for i2: int in crop_cells.size():
		_paste_at(want, crop_images[i2], crop_cells[i2] * 16 - origin)
	var got: Image = await _capture()
	var fields_bad: int = count_diff(got, want)
	var drawn_px: int = count_diff(got, ground_got)
	# The evening on: wet and crop pixels well inside the light stay lit.
	world.lighting.set_evening(true)
	var eve: Image = await _capture()
	world.lighting.set_evening(false)
	var checked: int = 0
	var dark: int = 0
	for y2: int in Config.VIEW_SIZE.y:
		for x2: int in Config.VIEW_SIZE.x:
			var p: Vector2i = Vector2i(x2, y2)
			if want.get_pixelv(p) == ground_got.get_pixelv(p):
				continue  # not a field pixel (or one equal to the ground)
			if Vector2(origin + p).distance_to(centre) > Config.safe_radius_px() - Config.SAFE_EDGE_BAND_PX - 4:
				continue
			if _brightness(got.get_pixelv(p)) < MIN_BRIGHTNESS:
				continue
			checked += 1
			if _brightness(eve.get_pixelv(p)) < _brightness(got.get_pixelv(p)) * LIT_RATIO:
				dark += 1
	if ground_bad > 0 or fields_bad > 0 or dark > 0 or save_all:
		_save(ground_got, "fields_ground_got.png")
		_save(ground_want, "fields_ground_expected.png")
		_save(got, "fields_got.png")
		_save(want, "fields_expected.png")
		_save(eve, "fields_evening_got.png")
	# Back to the world as it was (the later parts use it).
	for c2: Vector2i in cells:
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.VEGETATION, c2, 0))
	for c3: Vector2i in tilled:
		world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c3, Terrain.GRASS))
	for ci2: CanvasItem in hidden:
		ci2.visible = true
	world.decals.visible = true
	var line: String = "tiles=%d tilled=%d crops=%d wet=%d ground_mismatches=%d mismatches=%d drawn=%d unknown=%d lit_checked=%d dark=%d" % [
		cells.size(), tilled.size(), crop_cells.size(), wet_cells.size(), ground_bad, fields_bad, drawn_px, unknown, checked, dark]
	if ground_bad == 0 and fields_bad == 0 and unknown == 0 and dark == 0 and crop_cells.size() == 18 and wet_cells.size() >= 8 \
			and tilled.size() > 0 and drawn_px > 1000 and checked > 500:
		print("EVENSONG_RENDER fields ok %s" % line)
	else:
		_fail("fields", line)


static func _blend(dst: Image, tex: Texture2D, at: Vector2i) -> void:
	var img: Image = tex.get_image()
	img.convert(Image.FORMAT_RGBA8)
	dst.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)


## Feet position after walking `dir` from `start` until something stops it (Movement rules).
func _pressed(start: Vector2, dir: Vector2i) -> Vector2i:
	var p: Vector2 = start
	for i: int in 240:
		p = Movement.step(world.data, p, dir, Config.NET_TICK)
	return Vector2i(p.round())


## Opaque pixels of `comp` (feet at COMPOSE_FEET) pasted with the feet at `feet` that land on an
## opaque pixel of `mask`.
static func _hidden_by(comp: Image, feet: Vector2i, mask: Image) -> int:
	var o: Vector2i = feet - COMPOSE_FEET
	var n: int = 0
	for y: int in comp.get_height():
		for x: int in comp.get_width():
			var p: Vector2i = o + Vector2i(x, y)
			if comp.get_pixel(x, y).a8 > 0 and p.x >= 0 and p.y >= 0 and p.x < mask.get_width() and p.y < mask.get_height() \
					and mask.get_pixel(p.x, p.y).a8 > 0:
				n += 1
	return n


func _check_ysort() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(zone.center))
	var bg: Image = await _capture()
	var fp: Rect2i = Rect2i(world.data.altar_rect.position * Config.TILE, world.data.altar_rect.size * Config.TILE)
	# Altar alpha on screen (the altar is in front of characters whose feet are above its bottom).
	var altar_alpha: Image = Image.create_empty(Config.VIEW_SIZE.x, Config.VIEW_SIZE.y, false, Image.FORMAT_RGBA8)
	var art: Image = LightGen.to_rgba8(Altar.LIT.get_image())
	altar_alpha.blit_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), world.altar.art_origin() - origin)
	# [class, dir, feet (world)], added in this order; y-sort must draw by feet y.
	var setups: Array[Array] = [
		["miner", RigData.Dir.SOUTH, Vector2i(fp.position.x - 60, fp.end.y + 30)],   # front of the pair
		["paladin", RigData.Dir.EAST, Vector2i(fp.position.x - 66, fp.end.y + 24)],  # behind it (added later)
		["archer", RigData.Dir.SOUTH, Vector2i(fp.position.x + 12, fp.end.y - 3)],   # behind the altar
		["cleric", RigData.Dir.NORTH, Vector2i(fp.position.x + 34, fp.end.y + 6)],   # in front of the altar
		["miner", RigData.Dir.EAST, _pressed(Vector2(fp.position.x - 40, fp.position.y + 30), Vector2i(1, 0))],  # at the west face
		["archer", RigData.Dir.WEST, _pressed(Vector2(fp.end.x + 40, fp.position.y + 20), Vector2i(-1, 0))],   # at the east face
	]
	var chars: Array[Character] = []
	for s: Array in setups:
		var c: Character = Character.new()
		c.animate = false
		c.class_id = s[0]
		c.direction = s[1]
		var feet: Vector2i = s[2]
		c.position = Vector2(feet)
		world.entities.add_child(c)
		chars.append(c)
	var got: Image = await _capture()
	if save_all:
		_save(got, "ysort.png")
	# Expected: background, then characters by feet y (the altar is already in the background:
	# characters above its bottom row keep the altar's pixels).
	var order: Array[int] = [0, 1, 2, 3, 4, 5]
	order.sort_custom(func(a: int, b: int) -> bool: return chars[a].position.y < chars[b].position.y)
	var expected: Image = bg.duplicate() as Image
	var altar_y: float = world.altar.position.y
	var side_hidden: int = 0
	for i: int in order:
		var c: Character = chars[i]
		var keep: Image = altar_alpha if c.position.y < altar_y else null
		var comp: Image = compose(c.class_id, c.direction, c.anim, c.frame)
		if i >= 4:
			side_hidden += _hidden_by(comp, Vector2i(c.position) - origin, altar_alpha)
		paste(expected, comp, Vector2i(c.position) - origin, keep)
	var n: int = count_diff(got, expected)
	# The setups must actually overlap something, or the check proves nothing.
	var naive: Image = bg.duplicate() as Image
	for i: int in chars.size():
		var c: Character = chars[i]
		paste(naive, compose(c.class_id, c.direction, c.anim, c.frame), Vector2i(c.position) - origin)
	var naive_diff: int = count_diff(naive, expected)
	for c: Character in chars:
		world.entities.remove_child(c)
		c.free()
	var line: String = "characters=%d mismatches=%d pixels_that_tree_order_would_get_wrong=%d side_pixels_hidden=%d" % [
		chars.size(), n, naive_diff, side_hidden]
	if n == 0 and naive_diff > 0 and side_hidden == 0:
		print("EVENSONG_RENDER ysort ok %s" % line)
	else:
		_fail("ysort", line)
		_save(got, "ysort_got.png")
		_save(expected, "ysort_expected.png")


# --- M3a: the dungeon --------------------------------------------------------------------------

func _check_cave_and_dark() -> void:
	var dun: GameWorld = (load(WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	dun.auto_generate = false
	dun.map_id = Config.MAP_DUNGEON
	root.add_child(dun)
	dun.generate(Config.DEFAULT_SEED)
	dun.overlay.visible = false
	dun.camera.set_process(false)
	world.visible = false
	dun.visible = true
	dun.camera.make_current()
	await _check_cave(dun)
	await _check_dark(dun)
	root.remove_child(dun)
	dun.free()
	await _check_cave_net()
	world.visible = true
	world.camera.make_current()


func _cave_look_at(dun: GameWorld, center: Vector2i) -> Vector2i:
	dun.camera.position = Vector2(center)
	dun.camera.reset_smoothing()
	return center - Config.VIEW_SIZE / 2


## Walls around the seed-1 arrival room mined to show every crack stage on faced and side walls and
## a broken tile (direct edits, the kind mining makes). Returns the tiles touched.
static func mine_for_show(dun: GameWorld) -> Array[Vector2i]:
	var d: WorldData = dun.data
	var exit: Rect2i = DungeonGen.exit_rect(d)
	var room_top: int = exit.position.y
	var done: Array[Vector2i] = []
	var faced: Array[Vector2i] = []
	var side: Array[Vector2i] = []
	for x: int in range(exit.position.x - 8, exit.end.x + 8):
		var c: Vector2i = Vector2i(x, room_top - 1)
		if Walls.kind_at(d, c) == Walls.KIND_ROCK and Walls.is_face(d, c + Vector2i(0, 1)) \
				and d.get_value(WorldData.Layer.PLACEABLE, c) == 0 and Walls.max_hits(d, c) > 0:
			faced.append(c)
	for y: int in range(room_top + 1, room_top + 6):
		for x: int in range(exit.position.x - 8, exit.end.x + 8):
			var c: Vector2i = Vector2i(x, y)
			if Walls.kind_at(d, c) == Walls.KIND_ROCK and not Walls.is_face(d, c + Vector2i(0, 1)) \
					and not Movement.is_blocked(d, c + Vector2i(1, 0)) and Walls.max_hits(d, c) > 0:
				side.append(c)
				break
	var stage_hits: Array[int] = [1, Config.WALL_HITS_ROCK / 2, Config.WALL_HITS_ROCK - 1]
	for i: int in mini(3, faced.size()):
		dun.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, faced[i], Walls.pack(Walls.KIND_ROCK, stage_hits[i])))
		done.append(faced[i])
	for i: int in mini(3, side.size()):
		dun.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, side[i], Walls.pack(Walls.KIND_ROCK, stage_hits[i])))
		done.append(side[i])
	if faced.size() > 3:
		var gone: Vector2i = faced[faced.size() - 1]
		dun.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, gone, 0))
		done.append(gone)
	return done


func _check_cave(dun: GameWorld) -> void:
	dun.lighting.set_evening(false)
	dun.entities.visible = false
	var mined: Array[Vector2i] = mine_for_show(dun)
	var exit: Rect2i = DungeonGen.exit_rect(dun.data)
	var origin: Vector2i = _cave_look_at(dun, exit.position * Config.TILE + Vector2i(16, 60))
	var got: Image = await _capture()
	var composite: Array = cave_composite(dun, origin)
	var expected: Image = composite[0]
	var overlays: int = composite[1]
	var stages: Dictionary[int, bool] = {}
	var faced_cracks: int = 0
	for c: Vector2i in mined:
		var stage: int = Walls.crack_stage(Walls.hits_at(dun.data, c), Walls.max_hits(dun.data, c))
		if stage > 0:
			stages[stage] = true
			if Walls.is_face(dun.data, c + Vector2i(0, 1)):
				faced_cracks += 1
	var n: int = count_diff(got, expected)
	var line: String = "cliff tiles + %d overlays on screen, crack stages %s (%d on faced walls), mined tiles %d, mismatches=%d" % [
		overlays, stages.keys(), faced_cracks, mined.size(), n]
	if n > 0 or save_all:
		_save(got, "cave_got.png")
		_save(expected, "cave_expected.png")
	if n == 0 and stages.size() == 3 and faced_cracks > 0 and overlays > 3:
		print("EVENSONG_RENDER cave ok %s" % line)
	else:
		_fail("cave", line)
	dun.entities.visible = true


## What the screen with world pixel `origin` at (0, 0) must show of dungeon world `dun` (darkness off,
## entities hidden): each display cell's cliff tile (CaveView.drawn_at) and the ore and crack overlays
## from the data, with the positions written out here. [image, overlays drawn].
static func cave_composite(dun: GameWorld, origin: Vector2i) -> Array:
	var expected: Image = Image.create_empty(Config.VIEW_SIZE.x, Config.VIEW_SIZE.y, false, Image.FORMAT_RGBA8)
	expected.fill(Color(0, 0, 0, 1))
	var view: CaveView = dun.cave
	var atlases: Dictionary[int, Image] = {}
	var r: Rect2i = view.display_rect()
	for dy: int in range(r.position.y, r.end.y):
		for dx: int in range(r.position.x, r.end.x):
			var at: Vector2i = Vector2i(dx, dy) * Config.TILE + Vector2i(8, 8) - origin
			if at.x <= -Config.TILE or at.y <= -Config.TILE or at.x >= Config.VIEW_SIZE.x or at.y >= Config.VIEW_SIZE.y:
				continue
			var t: Vector3i = view.drawn_at(Vector2i(dx, dy))
			if t.x < 0:
				continue
			if not atlases.has(t.x):
				var src: TileSetAtlasSource = view.table.tile_set.get_source(t.x) as TileSetAtlasSource
				atlases[t.x] = LightGen.to_rgba8(src.texture.get_image())
			expected.blend_rect(atlases[t.x], Rect2i(t.y * Config.TILE, t.z * Config.TILE, Config.TILE, Config.TILE), at)
	# Overlays from the data with the art files and the positions written out here (not the sprites'):
	# ore pixels on the wall tile (rows above the face only on a faced wall), then per cracked wall the
	# top crack (on the tile; on a faced wall just above where the face starts, 8 + FACE_TOP_PX - 16)
	# and, when faced, the face crack (16x24 from 8 + FACE_TOP_PX below the tile's top).
	var overlays: int = 0
	var top_art: Image = LightGen.to_rgba8(CaveView.CRACK_TOP.get_image())
	var face_art: Image = LightGen.to_rgba8(CaveView.CRACK_FACE.get_image())
	var screen: Rect2i = Rect2i(origin - Vector2i(32, 32), Config.VIEW_SIZE + Vector2i(64, 64))
	for c: Vector2i in Walls.wall_cells(dun.data):
		if not screen.has_point(c * Config.TILE):
			continue
		var faced: bool = Walls.is_face(dun.data, c + Vector2i(0, 1))
		var tile_px: Vector2i = c * Config.TILE - origin
		var ore: int = Walls.ore_at(dun.data, c)
		if ore != Walls.ORE_NONE:
			var ore_img: Image = LightGen.to_rgba8(CaveView.ore_texture(ore, c).get_image())
			var rows: int = Config.TILE / 2 + Config.FACE_TOP_PX if faced else Config.TILE
			expected.blend_rect(ore_img, Rect2i(0, 0, Config.TILE, rows), tile_px)
			overlays += 1
		var stage: int = Walls.crack_stage(Walls.hits_at(dun.data, c), Walls.max_hits(dun.data, c))
		if stage == 0:
			continue
		var top_y: int = Config.TILE / 2 + Config.FACE_TOP_PX - Config.TILE if faced else 0
		expected.blend_rect(top_art, Rect2i((stage - 1) * Config.TILE, 0, Config.TILE, Config.TILE), tile_px + Vector2i(0, top_y))
		overlays += 1
		if faced:
			expected.blend_rect(face_art, Rect2i((stage - 1) * Config.TILE, 0, Config.TILE, Config.FACE_HEIGHT_PX),
				tile_px + Vector2i(0, Config.TILE / 2 + Config.FACE_TOP_PX))
			overlays += 1
	return [expected, overlays]


## M3b: the host's dungeon mined with the real rules, edit by edit; a client's built from a map snapshot
## half way plus the rest as live edits; both drawn the same, and as the composite says.
func _check_cave_net() -> void:
	var host_w: GameWorld = _dungeon_world()
	var client_w: GameWorld = _dungeon_world(false)
	var d: WorldData = host_w.data
	# (swinger class, feet tile, target tile, swings) on the seed-1 arrival room (README M3b).
	var plan: Array[Array] = [
		[Mining.MINER_CLASS, Vector2i(34, 15), Vector2i(33, 15), 1],   # 3x3 west: 6 rock tiles at stage 1
		["cleric", Vector2i(34, 15), Vector2i(34, 14), 3],             # the face north-west: its rock at stage 2
		["cleric", Vector2i(36, 15), Vector2i(36, 14), 5],             # the face north: its rock at stage 3
		[Mining.MINER_CLASS, Vector2i(41, 15), Vector2i(42, 15), 3],   # 3x3 east: broken
	]
	var edits: Array[EditLog.WorldEdit] = []
	var inv: Inventory = Inventory.new()
	for step_index: int in plan.size():
		var step: Array = plan[step_index]
		var class_id: String = step[0]
		var feet_cell: Vector2i = step[1]
		var target: Vector2i = step[2]
		var swings: int = step[3]
		var feet: Vector2 = Vector2(feet_cell.x * Config.TILE + Config.TILE / 2.0, feet_cell.y * Config.TILE + Config.TILE - 2)
		for i: int in swings:
			var res: Mining.Result = Mining.strike(d, feet, class_id, inv, target)
			for e: EditLog.WorldEdit in res.edits:
				host_w.apply_edit(e)  # as SessionHost.apply_world_edit
				edits.append(e)
		if step_index == 1:
			# Half way the client enters the map: a map snapshot of the host's dungeon as it is now.
			_load_snapshot(host_w, client_w)
			snapshot_edits = edits.size()
	if client_w.data == null:
		return
	# The rest reaches the client as live edits (GameWorld.apply_edit, as SessionClient.on_edit).
	for i: int in range(snapshot_edits, edits.size()):
		client_w.apply_edit(edits[i])
	var same_data: bool = client_w.data.content_hash() == host_w.data.content_hash()
	var stages: Dictionary[int, bool] = {}
	var broken: int = 0
	for c: Vector2i in Walls.wall_cells(DungeonGen.generate(Config.DEFAULT_SEED)):
		if not Walls.is_wall(d, c):
			broken += 1
		else:
			var stage: int = Walls.crack_stage(Walls.hits_at(d, c), Walls.max_hits(d, c))
			if stage > 0:
				stages[stage] = true
	var shots: Array[Image] = []
	var origin: Vector2i = Vector2i.ZERO
	for w: GameWorld in [host_w, client_w]:
		host_w.visible = w == host_w
		client_w.visible = w == client_w
		w.camera.make_current()
		origin = _cave_look_at(w, Vector2i(38 * Config.TILE, 15 * Config.TILE))
		shots.append(await _capture())
	var composite: Array = cave_composite(client_w, origin)
	var expected: Image = composite[0]
	var overlays: int = composite[1]
	var n_expected: int = count_diff(shots[1], expected)
	var n_host: int = count_diff(shots[0], shots[1])
	var line: String = "%d edits (%d after the client's snapshot of %d B), crack stages %s, %d broken, %d overlays, same data %s, client vs composite %d, host vs client %d" % [
		edits.size(), edits.size() - snapshot_edits, snapshot_bytes, stages.keys(), broken, overlays, same_data, n_expected, n_host]
	if n_expected > 0 or n_host > 0 or save_all:
		_save(shots[0], "cave_net_host.png")
		_save(shots[1], "cave_net_client.png")
		_save(expected, "cave_net_expected.png")
	if same_data and n_expected == 0 and n_host == 0 and stages.size() == 3 and broken >= 6 and snapshot_edits > 0 \
			and snapshot_edits < edits.size():
		print("EVENSONG_RENDER cave_net ok %s" % line)
	else:
		_fail("cave_net", line)
	for w: GameWorld in [host_w, client_w]:
		root.remove_child(w)
		w.free()


var snapshot_edits: int = 0
var snapshot_bytes: int = 0


## A dungeon world for the check (darkness off, entities hidden). `generate` false: empty (a client's).
func _dungeon_world(generate: bool = true) -> GameWorld:
	var w: GameWorld = (load(WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.map_id = Config.MAP_DUNGEON
	root.add_child(w)
	if generate:
		w.generate(Config.DEFAULT_SEED)
	w.overlay.visible = false
	w.camera.set_process(false)
	w.visible = false
	w.lighting.set_evening(false)
	w.entities.visible = false
	return w


## The client's world from a map snapshot of the host's world now (the join path, checked for the dungeon).
func _load_snapshot(host_w: GameWorld, client_w: GameWorld) -> void:
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(host_w.data)
	var rx: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
	for i: int in packed.chunk_count():
		rx.add(packed.chunk(i))
	var got: WorldData = rx.finish(packed.chunk_count(), packed.bytes.size(), packed.packed_md5, packed.raw_size, packed.world_md5,
		Config.MAP_DUNGEON)
	if got == null:
		_fail("cave_net", "map snapshot refused: %s" % rx.error)
		return
	client_w.load_data(got)
	snapshot_bytes = packed.bytes.size()


func _check_dark(dun: GameWorld) -> void:
	var feet: Vector2 = dun.arrival_point()
	var cell: Vector2i = Aim.feet_cell(feet) + Vector2i(0, 2)
	dun.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, cell, WorldData.PLACEABLE_TORCH))
	var light: PointLight2D = dun.fixtures.light_nodes[cell]
	for child: Node in dun.lighting.torches.get_children():
		var l: PointLight2D = child as PointLight2D
		if l != null and l != light:
			l.enabled = false
	var torch_node: Node2D = dun.fixtures.nodes[cell]
	for child: Node in dun.entities.get_children():
		var ci: CanvasItem = child as CanvasItem
		if ci != null:
			ci.visible = child == torch_node
	var center: Vector2i = Vector2i(light.position)
	var origin: Vector2i = _cave_look_at(dun, center)
	dun.lighting.set_evening(true)
	var dark: Image = await _capture()
	dun.lighting.set_evening(false)
	var bright: Image = await _capture()
	if save_all:
		_save(dark, "dark_on.png")
		_save(bright, "dark_off.png")
	var sprite_rect: Rect2i = Rect2i(FixtureView.torch_origin(cell) - origin, FixtureView.LANTERN.get_size())
	var r: float = float(Config.TORCH_LIGHT_RADIUS_PX)
	var far_lit: int = 0
	var near_dark: int = 0
	var far: int = 0
	var near: int = 0
	for y: int in Config.VIEW_SIZE.y:
		for x: int in Config.VIEW_SIZE.x:
			if sprite_rect.has_point(Vector2i(x, y)):
				continue
			var off: Color = bright.get_pixel(x, y)
			if _brightness(off) < MIN_BRIGHTNESS:
				continue
			var ratio: float = _brightness(dark.get_pixel(x, y)) / _brightness(off)
			var dist: float = (Vector2(origin + Vector2i(x, y)) + Vector2(0.5, 0.5)).distance_to(light.position)
			if dist > r + 2.0:
				far += 1
				if ratio > 0.3:
					far_lit += 1
			elif dist < TorchLight.STEP_ENDS[0] * r - 2.0:
				near += 1
				if ratio < 0.75:
					near_dark += 1
	for child: Node in dun.entities.get_children():
		var ci: CanvasItem = child as CanvasItem
		if ci != null:
			ci.visible = true
	var safe: bool = dun.is_in_safe_zone(light.position)
	var line: String = "far pixels %d (lit %d), inner-step pixels %d (dark %d), safe zone at the torch: %s" % [far, far_lit,
		near, near_dark, safe]
	if far > 1000 and near > 500 and far_lit == 0 and near_dark == 0 and not safe:
		print("EVENSONG_RENDER dark ok %s" % line)
	else:
		_fail("dark", line)
		_save(dark, "dark_on.png")
		_save(bright, "dark_off.png")


# --- M5b: purification and the moved altar -------------------------------------------------------------------------

## The ground on the screen at `origin` from the PNG files: every display cell, the tile it shows (GROUND_FILES).
## Returns [image, unknown sources].
func _ground_png(origin: Vector2i) -> Array:
	var want: Image = Image.create_empty(Config.VIEW_SIZE.x, Config.VIEW_SIZE.y, false, Image.FORMAT_RGBA8)
	var files: Dictionary[int, Image] = {}
	var unknown: int = 0
	for dy: int in range(origin.y / 16 - 2, (origin.y + Config.VIEW_SIZE.y) / 16 + 2):
		for dx: int in range(origin.x / 16 - 2, (origin.x + Config.VIEW_SIZE.x) / 16 + 2):
			var drawn: Vector3i = world.ground.part_at(Vector2i(dx, dy))
			if not GROUND_FILES.has(drawn.x):
				unknown += 1
				continue
			if not files.has(drawn.x):
				files[drawn.x] = _png("tiles/" + GROUND_FILES[drawn.x])
			want.blit_rect(files[drawn.x], Rect2i(drawn.y * 16, drawn.z * 16, 16, 16), Vector2i(dx * 16 + 8, dy * 16 + 8) - origin)
	return [want, unknown]


func _hide_entities() -> Array[CanvasItem]:
	var hidden: Array[CanvasItem] = []
	for n: Node in world.entities.get_children():
		var ci: CanvasItem = n as CanvasItem
		if ci != null and ci.visible:
			ci.visible = false
			hidden.append(ci)
	return hidden


## M5b: the purified ground, the flash with its ash smears, the channel's motes (see the header).
func _check_purify() -> void:
	world.lighting.set_evening(false)
	var data: WorldData = world.data
	var pv: PurifyView = world.purify_view
	pv.auto_tick = false
	# A zone's southern edge tile with grass below it.
	var a: Vector2i = Vector2i(-1, -1)
	for y: int in range(8, data.size.y - 8):
		for x: int in range(16, data.size.x - 16):
			var c: Vector2i = Vector2i(x, y)
			if a.x < 0 and data.get_value(WorldData.Layer.CORRUPTION, c) != 0 and data.terrain_at(c + Vector2i(0, 1)) == Terrain.GRASS \
					and data.get_value(WorldData.Layer.CORRUPTION, c + Vector2i(0, -2)) != 0:
				a = c
	if a.x < 0:
		_fail("purify", "no zone edge found")
		return
	var centre_tile: Vector2i = a + Vector2i(0, 1)
	var origin: Vector2i = _look_at(centre_tile * 16 + Vector2i(8, 8))
	var hidden: Array[CanvasItem] = _hide_entities()
	world.decals.visible = false
	var r: Purify.Result = Purify.channel_done(data, centre_tile)
	var undo: Array[EditLog.WorldEdit] = []
	for c2: Vector2i in r.cells:
		undo.append(EditLog.WorldEdit.new(WorldData.Layer.FLOOR, c2, data.terrain_at(c2)))
		undo.append(EditLog.WorldEdit.new(WorldData.Layer.CORRUPTION, c2, data.get_value(WorldData.Layer.CORRUPTION, c2)))
	for e: EditLog.WorldEdit in r.edits:
		world.apply_edit(e)
	var grass: int = 0
	for c3: Vector2i in r.cells:
		grass += int(data.terrain_at(c3) == Terrain.GRASS)
	var ground_got: Image = await _capture()
	var png: Array = _ground_png(origin)
	var ground_want: Image = png[0]
	var unknown: int = png[1]
	var ground_bad: int = count_diff(ground_got, ground_want)
	# The first frame: the smears (written out: decal (x * 7 + y * 13) mod 3, centred) and the gold borders.
	pv.flash(r.cells)
	var want: Image = ground_got.duplicate() as Image
	var gold_px: Dictionary[Vector2i, bool] = {}
	var ash_px: Dictionary[Vector2i, bool] = {}
	var decals: Array[Image] = [_png("env/decal_ashcreep_1_v01.png"), _png("env/decal_ashcreep_2_v01.png"),
		_png("env/decal_ashcreep_3_v01.png")]
	for c4: Vector2i in r.cells:
		var d: Image = decals[posmod(c4.x * 7 + c4.y * 13, 3)]
		var at: Vector2i = c4 * 16 + (Vector2i(16, 16) - d.get_size()) / 2 - origin
		for y2: int in d.get_height():
			for x2: int in d.get_width():
				var px: Color = d.get_pixel(x2, y2)
				if px.a8 == 255:
					want.set_pixelv(at + Vector2i(x2, y2), px)
					ash_px[at + Vector2i(x2, y2)] = true
				elif px.a8 != 0:
					unknown += 1  # the decals have no half-transparent pixels (04-env 손질 규칙)
	for c5: Vector2i in r.cells:
		for i: int in 16:
			for p: Vector2i in [Vector2i(i, 0), Vector2i(i, 15), Vector2i(0, i), Vector2i(15, i)]:
				var s: Vector2i = c5 * 16 + p - origin
				want.set_pixelv(s, PurifyView.GOLD)
				gold_px[s] = true
				ash_px.erase(s)
	var got: Image = await _capture()
	var flash_bad: int = count_diff(got, want)
	world.lighting.set_evening(true)
	var eve: Image = await _capture()
	var gold_wrong: int = 0
	for s2: Vector2i in gold_px:
		if eve.get_pixelv(s2) != PurifyView.GOLD:
			gold_wrong += 1
	var ash_lit: int = 0
	for s3: Vector2i in ash_px:
		if _brightness(eve.get_pixelv(s3)) > _brightness(got.get_pixelv(s3)) * LIT_RATIO:
			ash_lit += 1
	# The motes of a channel on its last tick, evening on (unshaded), over the purified ground with the flash gone.
	pv.advance(Config.PURIFY_ASH_TICKS)
	var bg: Image = await _capture()
	pv.show_channels([PurifyView.Channel.new(centre_tile, Config.PURIFY_CHANNEL_TICKS)] as Array[PurifyView.Channel])
	var motes: Image = await _capture()
	var mote_want: Image = bg.duplicate() as Image
	var ring_c: Vector2 = (Vector2(centre_tile) + Vector2(0.5, 0.5)) * 16.0
	var ring_r: float = (Config.PURIFY_RADIUS_TILES + 0.5) * 16.0
	for i2: int in Config.PURIFY_MOTES:
		var ang: float = TAU * float(i2) / float(Config.PURIFY_MOTES) - PI / 2.0
		var tl: Vector2i = Vector2i((ring_c + Vector2(cos(ang), sin(ang)) * ring_r).round()) - Vector2i.ONE - origin
		for k: int in 4:
			mote_want.set_pixelv(tl + Vector2i(k % 2, k / 2), PurifyView.GOLD)
		mote_want.set_pixelv(tl, PurifyView.IVORY)
	var mote_bad: int = count_diff(motes, mote_want)
	var mote_px: int = count_diff(motes, bg)
	pv.show_channels([] as Array[PurifyView.Channel])
	world.lighting.set_evening(false)
	if ground_bad > 0 or flash_bad > 0 or gold_wrong > 0 or ash_lit > 0 or mote_bad > 0 or save_all:
		_save(ground_got, "purify_ground_got.png")
		_save(ground_want, "purify_ground_expected.png")
		_save(got, "purify_flash_got.png")
		_save(want, "purify_flash_expected.png")
		_save(eve, "purify_flash_evening.png")
		_save(motes, "purify_motes_got.png")
		_save(mote_want, "purify_motes_expected.png")
	# Back as it was.
	for e2: EditLog.WorldEdit in undo:
		world.apply_edit(e2)
	for ci: CanvasItem in hidden:
		ci.visible = true
	world.decals.visible = true
	var line: String = "tiles=%d grass=%d ground_mismatches=%d flash_mismatches=%d gold=%d gold_wrong=%d ash=%d ash_lit=%d motes_px=%d mote_mismatches=%d unknown=%d" % [
		r.cells.size(), grass, ground_bad, flash_bad, gold_px.size(), gold_wrong, ash_px.size(), ash_lit, mote_px, mote_bad, unknown]
	if r.cells.size() > 3 and grass == r.cells.size() and ground_bad == 0 and flash_bad == 0 and gold_wrong == 0 and ash_lit == 0 \
			and ash_px.size() > 20 and mote_bad == 0 and mote_px == 4 * Config.PURIFY_MOTES and unknown == 0:
		print("EVENSONG_RENDER purify ok %s" % line)
	else:
		_fail("purify", line)


## M5b: the moved altar's light, the carried mark and the ghost (see the header).
func _check_altar_move() -> void:
	var data: WorldData = world.data
	var home: Rect2i = data.altar_rect
	var old_zone: SafeZone = world.safe_zone
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(data):
		world.apply_edit(e)
	var to: Rect2i = AltarMove.set_down_rect(data, (Vector2(home.position) + Vector2(-12, 1)) * Config.TILE)
	for e2: EditLog.WorldEdit in AltarMove.place_edits(to):
		world.apply_edit(e2)
	var z: SafeZone = world.safe_zone
	var origin: Vector2i = _look_at(Vector2i(z.center) + Vector2i(80, 0))
	# Only the altar among the entities (the gatherables take the actors' hard light, not the ground's dither).
	var hidden: Array[CanvasItem] = _hide_entities()
	world.altar.visible = true
	hidden.erase(world.altar)
	world.lighting.set_evening(true)
	var eve: Image = await _capture()
	world.lighting.set_evening(false)
	var day: Image = await _capture()
	var flame_px: Dictionary[Vector2i, bool] = {}
	var mask: Image = Altar.flame_image()
	var art: Vector2i = world.altar.art_origin()
	for y: int in mask.get_height():
		for x: int in mask.get_width():
			if mask.get_pixel(x, y).a8 > 0:
				flame_px[art + Vector2i(x, y) - origin] = true
	var band: int = Config.SAFE_EDGE_BAND_PX
	var mismatches: int = 0
	var checked: int = 0
	var old_lit: int = 0
	var old_seen: int = 0
	for sy: int in Config.VIEW_SIZE.y:
		for sx: int in Config.VIEW_SIZE.x:
			var s: Vector2i = Vector2i(sx, sy)
			if flame_px.has(s):
				continue
			var b: Color = day.get_pixelv(s)
			if _brightness(b) < MIN_BRIGHTNESS:
				continue
			var lit: bool = _brightness(eve.get_pixelv(s)) / _brightness(b) > LIT_RATIO
			var px: Vector2i = origin + s
			checked += 1
			if lit != (LightGen.light_at(z, LightGen.Edge.DITHER, band, px) > 0.5):
				mismatches += 1
			if old_zone.is_in_safe_zone(Vector2(px) + Vector2(0.5, 0.5)) and not z.is_in_safe_zone(Vector2(px) + Vector2(0.5, 0.5)):
				old_seen += 1
				old_lit += int(lit)
	var flames_wrong: int = 0
	var lit_art: Image = LightGen.to_rgba8(Altar.LIT.get_image())
	for f: Vector2i in flame_px:
		var a: Vector2i = f + origin - art
		if eve.get_pixelv(f) != lit_art.get_pixelv(a):
			flames_wrong += 1
	# A player carrying the altar: the mark over its head (written out: 9x6, top-left at the feet + (-4, -53)).
	var rows: PackedStringArray = ["..g.g.g..", ".kgkgkgk.", "kkkkkkkkk", "khhhhhhhk", "kmmmmmmmk", "kkkkkkkkk"]
	var feet: Vector2i = Vector2i(z.center) + Vector2i(150, 30)
	var p: Player = Player.new()
	p.local_input = false
	p.setup(data, "paladin", Vector2(feet))
	p.character.animate = false
	world.entities.add_child(p)
	world.lighting.set_evening(false)
	var before_mark: Image = await _capture()
	p.set_carrying_altar(true)
	world.lighting.set_evening(true)
	var mark_eve: Image = await _capture()
	world.lighting.set_evening(false)
	var mark_day: Image = await _capture()
	var mark_wrong: int = 0
	var mark_n: int = 0
	for my: int in rows.size():
		for mx: int in rows[my].length():
			var ch: String = rows[my][mx]
			if ch == ".":
				continue
			mark_n += 1
			var sp: Vector2i = feet + Vector2i(-4 + mx, -53 + my) - origin
			var want_c: Color = ItemIcons.PALETTE[ch]
			if mark_eve.get_pixelv(sp) != want_c or mark_day.get_pixelv(sp) != want_c:
				mark_wrong += 1
	var mark_changed: int = count_diff(mark_day, before_mark)
	world.entities.remove_child(p)
	p.free()
	# The ghost: outline and light-edge dots, gold then deep red (written out).
	var ghost: AltarGhost = AltarGhost.new()
	world.add_child(ghost)
	world.move_child(ghost, world.entities.get_index())
	var gr: Rect2i = Rect2i(Aim.feet_cell(Vector2(feet)) + Vector2i(-6, -2), Vector2i(3, 3))
	var ghost_px: Dictionary[Vector2i, bool] = {}
	var lo: Vector2i = gr.position * 16
	var hi: Vector2i = gr.end * 16 - Vector2i.ONE
	for gx: int in range(lo.x, hi.x + 1):
		ghost_px[Vector2i(gx, lo.y) - origin] = true
		ghost_px[Vector2i(gx, hi.y) - origin] = true
	for gy: int in range(lo.y, hi.y + 1):
		ghost_px[Vector2i(lo.x, gy) - origin] = true
		ghost_px[Vector2i(hi.x, gy) - origin] = true
	var gc: Vector2 = (Vector2(gr.position) + Vector2(1.5, 1.5)) * 16.0
	for deg: int in range(0, 360, 6):
		var ang: float = deg_to_rad(float(deg))
		ghost_px[Vector2i((gc + Vector2(cos(ang), sin(ang)) * (Config.safe_radius_px() - 1.0)).floor()) - origin] = true
	var ghost_wrong: int = 0
	var ghost_seen: int = 0
	world.lighting.set_evening(true)
	for allowed: bool in [true, false]:
		ghost.show_at(gr, allowed)
		var gimg: Image = await _capture()
		var col: Color = AltarGhost.GOLD if allowed else AltarGhost.RED
		for gp: Vector2i in ghost_px:
			if gp.x < 0 or gp.y < 0 or gp.x >= Config.VIEW_SIZE.x or gp.y >= Config.VIEW_SIZE.y:
				continue
			ghost_seen += 1
			if gimg.get_pixelv(gp) != col:
				ghost_wrong += 1
	world.remove_child(ghost)
	ghost.free()
	world.lighting.set_evening(false)
	if mismatches > 0 or old_lit > 0 or flames_wrong > 0 or mark_wrong > 0 or ghost_wrong > 0 or save_all:
		_save(eve, "altar_evening.png")
		_save(day, "altar_day.png")
		_save(mark_eve, "altar_mark_evening.png")
	# Home again.
	for ci: CanvasItem in hidden:
		ci.visible = true
	for e3: EditLog.WorldEdit in AltarMove.pickup_edits(data):
		world.apply_edit(e3)
	for e4: EditLog.WorldEdit in AltarMove.place_edits(home):
		world.apply_edit(e4)
	var line: String = "moved_to=%d,%d checked=%d mismatches=%d old_zone_px=%d old_zone_lit=%d flames=%d wrong=%d mark=%d mark_wrong=%d mark_changed=%d ghost_px=%d ghost_wrong=%d home=%s" % [
		to.position.x, to.position.y, checked, mismatches, old_seen, old_lit, flame_px.size(), flames_wrong, mark_n, mark_wrong,
		mark_changed, ghost_seen, ghost_wrong, data.altar_rect == home]
	if to.has_area() and mismatches == 0 and checked > 50000 and old_seen > 1000 and old_lit == 0 and flame_px.size() == 81 \
			and flames_wrong == 0 and mark_wrong == 0 and mark_n == 46 and mark_changed == mark_n and ghost_wrong == 0 \
			and ghost_seen > 200 and data.altar_rect == home:
		print("EVENSONG_RENDER altar ok %s" % line)
	else:
		_fail("altar", line)


# --- M5c: what a session client draws of the host's fields, purification and carried altar ---------------------------

## A surface world for the check (evening off; hidden until shown). `generate` false: empty (a client's).
func _surface_world(generate: bool = true) -> GameWorld:
	var w: GameWorld = (load(WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	w.auto_generate = false
	w.map_id = Config.MAP_SURFACE
	root.add_child(w)
	if generate:
		w.generate(Config.DEFAULT_SEED)
	w.overlay.visible = false
	w.camera.set_process(false)
	w.visible = false
	w.lighting.set_evening(false)
	if w.purify_view != null:
		w.purify_view.auto_tick = false  # the flashes age only by hand here (both worlds show the same age)
	return w


# --- M7b ----------------------------------------------------------------------------------------------------------------

const BUILD_PNG: String = "env/build_stone_candA_v02.png"


## The sheet's assembly rule, written out here (04-env/prompts.md "건설 벽·문·바닥 후보" 조립), from the data: what tile `c`
## of `d` draws (built walls and doors; the floor piece is drawn apart, first: M7-rf, its own layer, under a wall too):
## [sheet rect, world px] pairs in order.
static func build_parts(d: WorldData, c: Vector2i) -> Array[Array]:
	var out: Array[Array] = []
	var k: int = Walls.kind_at(d, c)
	if k != Walls.KIND_STONE and k != Walls.KIND_DOOR and k != Walls.KIND_DOOR_OPEN:
		return out
	var built: Callable = func(t: Vector2i) -> bool:
		var kk: int = Walls.kind_at(d, t)
		return kk == Walls.KIND_STONE or kk == Walls.KIND_DOOR or kk == Walls.KIND_DOOR_OPEN
	var walled: Callable = func(t: Vector2i) -> bool:
		var kk: int = Walls.kind_at(d, t)
		return kk >= Walls.KIND_ROCK and kk <= Walls.KIND_DOOR_OPEN
	var m: int = (1 if built.call(c + Vector2i(0, -1)) else 0) + (2 if built.call(c + Vector2i(1, 0)) else 0) \
		+ (4 if built.call(c + Vector2i(0, 1)) else 0) + (8 if built.call(c + Vector2i(-1, 0)) else 0)
	out.append([Rect2i((m % 8) * 16, (m / 8) * 16, 16, 16), c * 16])
	# Dots: NE, NW, SE, SW at x 0, 16, 32, 48 of row 32.
	var corners: Array = [[1, -1], [-1, -1], [1, 1], [-1, 1]]
	for i: int in 4:
		var dx: int = corners[i][0]
		var dy: int = corners[i][1]
		if built.call(c + Vector2i(dx, 0)) and built.call(c + Vector2i(0, dy)) and not built.call(c + Vector2i(dx, dy)):
			out.append([Rect2i(i * 16, 32, 16, 16), c * 16])
	var face: Callable = func(t: Vector2i) -> bool:
		return built.call(t) and d.in_bounds(t + Vector2i(0, 1)) and not walled.call(t + Vector2i(0, 1))
	if face.call(c):
		var src_x: int = 0
		if k == Walls.KIND_DOOR:
			src_x = 64
		elif k == Walls.KIND_DOOR_OPEN:
			src_x = 80
		else:
			var w: bool = face.call(c + Vector2i(-1, 0))
			var e: bool = face.call(c + Vector2i(1, 0))
			src_x = 32 if (w and e) else (16 if e else (48 if w else 0))
		out.append([Rect2i(src_x, 48, 16, 24), (c + Vector2i(0, 1)) * 16])
	return out


## The expected picture of the built tiles `cells` of `d` over `bg`: every floor piece first (M7-rf: the FLOOR_PIECE layer,
## under a wall or door too; the variant rule written out), then the walls and doors by build_parts, rows from the north.
func _builds_expected(bg: Image, d: WorldData, cells: Array[Vector2i], origin: Vector2i) -> Image:
	var sheet: Image = _png(BUILD_PNG)
	var expected: Image = bg.duplicate() as Image
	for c3: Vector2i in cells:
		if d.get_value(WorldData.Layer.FLOOR_PIECE, c3) == WorldData.FLOOR_PIECE_STONE:
			var v: int = posmod(c3.x * 7 + c3.y * 13 + (c3.x / 3) * 5, 3)
			_paste_at(expected, sheet.get_region(Rect2i(64 + v * 16, 32, 16, 16)), c3 * 16 - origin)
	for c4: Vector2i in cells:
		for part: Array in build_parts(d, c4):
			var src: Rect2i = part[0]
			var at: Vector2i = part[1]
			_paste_at(expected, sheet.get_region(src), at - origin)
	return expected


func _check_builds() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(560, 1200))
	var hidden: Array[CanvasItem] = _hide_entities()
	var bg: Image = await _capture()
	var o: Vector2i = origin / 16 + Vector2i(3, 2)
	var walls: Array[Vector2i] = []
	for x: int in range(0, 6):
		walls.append(o + Vector2i(x, 0))
		walls.append(o + Vector2i(x, 5))
	for y: int in range(1, 5):
		walls.append(o + Vector2i(0, y))
		walls.append(o + Vector2i(5, y))
	for t: Vector2i in [Vector2i(9, 2), Vector2i(10, 2), Vector2i(9, 3), Vector2i(9, 4), Vector2i(13, 1), Vector2i(13, 2),
			Vector2i(13, 3), Vector2i(16, 4), Vector2i(19, 6), Vector2i(20, 6), Vector2i(22, 3), Vector2i(23, 3), Vector2i(24, 3)]:
		walls.append(o + t)
	# [tile, layer, value]. M7-rf: the floor pieces first: the room's whole 6x6 (its walls and its closed door stand on them),
	# under the open door and its doorway (o + (23, 3), (23, 4)), and the two loose ones.
	var edits: Array[Array] = []
	for y2: int in range(0, 6):
		for x2: int in range(0, 6):
			edits.append([o + Vector2i(x2, y2), WorldData.Layer.FLOOR_PIECE, WorldData.FLOOR_PIECE_STONE])
	for t2: Vector2i in [Vector2i(23, 3), Vector2i(23, 4), Vector2i(11, 7), Vector2i(12, 7)]:
		edits.append([o + t2, WorldData.Layer.FLOOR_PIECE, WorldData.FLOOR_PIECE_STONE])
	for c: Vector2i in walls:
		edits.append([c, WorldData.Layer.WALL, Walls.pack(Walls.KIND_STONE, 0)])
	edits.append([o + Vector2i(2, 5), WorldData.Layer.WALL, Walls.pack(Walls.KIND_DOOR, 0)])
	edits.append([o + Vector2i(23, 3), WorldData.Layer.WALL, Walls.pack(Walls.KIND_DOOR_OPEN, 0)])
	for e: Array in edits:
		var ec: Vector2i = e[0]
		var el: int = e[1]
		var ev: int = e[2]
		world.apply_edit(EditLog.WorldEdit.new(el, ec, ev))
	var d: WorldData = world.data
	var cells: Array[Vector2i] = []
	for e2: Array in edits:
		var c2: Vector2i = e2[0]
		if not cells.has(c2):
			cells.append(c2)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var on_floor: int = 0
	for c6: Vector2i in cells:
		if Walls.is_built(d, c6) and d.has_floor_piece(c6):
			on_floor += 1
	var expected: Image = _builds_expected(bg, d, cells, origin)
	await _frames(1)
	var got: Image = await _capture()
	var n: int = count_diff(got, expected)
	var drawn: int = count_diff(got, bg)
	if n > 0 or save_all:
		_save(got, "builds_got.png")
		_save(expected, "builds_expected.png")
	# M7-rf: the north wall's middle taken down (a WALL edit): the floor piece under it shows again, the neighbours follow.
	var taken: Vector2i = o + Vector2i(3, 0)
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, taken, 0))
	var expected3: Image = _builds_expected(bg, d, cells, origin)
	await _frames(1)
	var got3: Image = await _capture()
	var n3: int = count_diff(got3, expected3)
	var changed3: int = count_diff(got3, got)
	if n3 > 0 or save_all:
		_save(got3, "builds_down_got.png")
		_save(expected3, "builds_down_expected.png")
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, taken, Walls.pack(Walls.KIND_STONE, 0)))
	await _frames(1)
	# The lantern post among the entities (shown again), its picture at its tile's bottom, centred.
	var post_at: Vector2i = o + Vector2i(16, 8)
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, post_at, WorldData.PLACEABLE_LANTERN))
	var with_post: Image = got.duplicate() as Image
	var post: Image = _png("env/prop_lantern_post_c_v03_lit.png")
	_paste_at(with_post, post, Vector2i(post_at.x * 16 + 8 - 16, (post_at.y + 1) * 16 - 1 - 46) - origin)
	var got2: Image = await _capture()
	var n2: int = count_diff(got2, with_post)
	if n2 > 0 or save_all:
		_save(got2, "builds_post_got.png")
		_save(with_post, "builds_post_expected.png")
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, post_at, WorldData.PLACEABLE_NONE))
	# M7-rf: everything taken down but the open door and its floor piece, a frame; the door taken down (its floor piece
	# shows: the map's last built thing), a frame; that floor piece taken up in a frame of its own: the screen is the
	# background again (M7b kept the map's last piece drawn: earlier take-downs in the same frame hid that).
	var last: Vector2i = o + Vector2i(23, 3)
	for e3: Array in edits:
		var c5: Vector2i = e3[0]
		var l5: int = e3[1]
		if c5 != last:
			world.apply_edit(EditLog.WorldEdit.new(l5, c5, 0))
	await _frames(1)
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.WALL, last, 0))
	await _frames(1)
	var floor_left: int = count_diff(await _capture(), bg)
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.FLOOR_PIECE, last, 0))
	await _frames(1)
	var bare: Image = await _capture()
	var cleared: int = count_diff(bare, bg)
	if cleared > 0 or save_all:
		_save(bare, "builds_cleared_got.png")
	for ci: CanvasItem in hidden:
		ci.visible = true
	var line: String = ("pieces=%d on_floor=%d drawn=%d mismatches=%d wall_down_mismatches=%d wall_down_changed=%d " +
		"post_mismatches=%d last_floor_px=%d cleared_left=%d") % [cells.size(), on_floor, drawn, n, n3, changed3, n2, floor_left,
		cleared]
	if n == 0 and n2 == 0 and n3 == 0 and changed3 > 0 and on_floor == 21 and floor_left > 100 and cleared == 0 and drawn > 5000:
		print("EVENSONG_RENDER builds ok %s" % line)
	else:
		_fail("builds", line)


func _check_trees() -> void:
	world.lighting.set_evening(false)
	var d: WorldData = world.data
	var trees: Array[Vector2i] = Forest.tree_cells(d)
	# The screen with the most trees on it (their pictures wholly inside), by a 16 px grid of centres.
	var best: Vector2i = Vector2i.ZERO
	var best_n: int = -1
	for cy: int in range(Config.VIEW_SIZE.y / 2, d.size.y * 16 - Config.VIEW_SIZE.y / 2, 32):
		for cx: int in range(Config.VIEW_SIZE.x / 2, d.size.x * 16 - Config.VIEW_SIZE.x / 2, 32):
			var view: Rect2i = Rect2i(Vector2i(cx, cy) - Config.VIEW_SIZE / 2, Config.VIEW_SIZE)
			var n0: int = 0
			for t: Vector2i in trees:
				if view.encloses(Rect2i(Vector2i(t.x * 16 + 8 - 32, (t.y + 1) * 16 - 1 - 72), Vector2i(64, 80))):
					n0 += 1
			if n0 > best_n:
				best_n = n0
				best = Vector2i(cx, cy)
	var origin: Vector2i = _look_at(best)
	var hidden: Array[CanvasItem] = _hide_entities()
	var bg: Image = await _capture()
	var on_screen: Array[Vector2i] = []
	for t2: Vector2i in trees:
		if Rect2i(origin, Config.VIEW_SIZE).intersects(Rect2i(Vector2i(t2.x * 16 + 8 - 32, (t2.y + 1) * 16 - 1 - 72), Vector2i(64, 80))):
			on_screen.append(t2)
			var node: CanvasItem = world.fixtures.nodes[t2] as CanvasItem
			node.visible = true
	on_screen.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var tree_img: Image = _png("env/tree_v02.png")
	var stump_img: Image = _png("env/stump_v01.png")
	var expected: Image = bg.duplicate() as Image
	for t3: Vector2i in on_screen:
		_paste_at(expected, tree_img, Vector2i(t3.x * 16 + 8 - 32, (t3.y + 1) * 16 - 1 - 72) - origin)
	var got: Image = await _capture()
	var n: int = count_diff(got, expected)
	var drawn: int = count_diff(got, bg)
	if n > 0 or save_all:
		_save(got, "trees_got.png")
		_save(expected, "trees_expected.png")
	# One felled: the stump on the same canvas and place.
	var felled: Vector2i = on_screen[0] if not on_screen.is_empty() else trees[0]
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, felled, WorldData.PLACEABLE_STUMP))
	var expected2: Image = bg.duplicate() as Image
	for t4: Vector2i in on_screen:
		_paste_at(expected2, stump_img if t4 == felled else tree_img, Vector2i(t4.x * 16 + 8 - 32, (t4.y + 1) * 16 - 1 - 72) - origin)
	var got2: Image = await _capture()
	var n2: int = count_diff(got2, expected2)
	if n2 > 0 or save_all:
		_save(got2, "trees_stump_got.png")
		_save(expected2, "trees_stump_expected.png")
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, felled, WorldData.PLACEABLE_TREE))
	for ci: CanvasItem in hidden:
		if is_instance_valid(ci):
			ci.visible = true  # (the felled tree's node was replaced: its new one is visible)
	var line: String = "trees=%d drawn=%d mismatches=%d stump_mismatches=%d" % [on_screen.size(), drawn, n, n2]
	if n == 0 and n2 == 0 and on_screen.size() >= 2 and drawn > 2 * 1500:
		print("EVENSONG_RENDER trees ok %s" % line)
	else:
		_fail("trees", line)


## The ghost's pixels (rules written out here): the piece's picture's opaque pixels on even (x + y) world squares (the tile's
## top-left is even) in their colours (allowed) or deep red (refused), and the blocked tiles' border in gold / deep red.
static func ghost_pixels(piece: StringName, cell: Vector2i, allowed: bool) -> Dictionary[Vector2i, Color]:
	var gold: Color = Color8(0xf4, 0xc9, 0x5d)
	var red: Color = Color8(0x5c, 0x10, 0x10)
	var want: Dictionary[Vector2i, Color] = {}
	var pic: Image
	var at: Vector2i = cell * 16
	var tall: bool = false
	if piece == &"lantern":
		pic = _png("env/prop_lantern_post_c_v03_lit.png")
		at = Vector2i(cell.x * 16 + 8 - 16, (cell.y + 1) * 16 - 1 - 46)
	else:
		var sheet: Image = _png(BUILD_PNG)
		pic = Image.create_empty(16, 40, false, Image.FORMAT_RGBA8)
		pic.blit_rect(sheet, Rect2i(0, 0, 16, 16), Vector2i.ZERO)
		pic.blend_rect(sheet, Rect2i(0, 48, 16, 24), Vector2i(0, 16))
		tall = true
	for y: int in pic.get_height():
		for x: int in pic.get_width():
			var p: Vector2i = at + Vector2i(x, y)
			var px: Color = pic.get_pixel(x, y)
			if px.a8 >= 128 and posmod(p.x + p.y, 2) == 0:
				want[p] = Color(px.r, px.g, px.b, 1.0) if allowed else red
	var h: int = 32 if tall else 16
	for x2: int in 16:
		want[cell * 16 + Vector2i(x2, 0)] = gold if allowed else red
		want[cell * 16 + Vector2i(x2, h - 1)] = gold if allowed else red
	for y2: int in range(1, h - 1):
		want[cell * 16 + Vector2i(0, y2)] = gold if allowed else red
		want[cell * 16 + Vector2i(15, y2)] = gold if allowed else red
	return want


func _check_build_ghost() -> void:
	world.lighting.set_evening(true)
	var origin: Vector2i = _look_at(Vector2i(560, 1200))
	var hidden: Array[CanvasItem] = _hide_entities()
	var ghost: BuildGhost = BuildGhost.new()
	world.add_child(ghost)
	world.move_child(ghost, world.entities.get_index())
	var cell: Vector2i = origin / 16 + Vector2i(10, 6)
	var bad: int = 0
	var pixels: int = 0
	for spec: Array in [[&"stone_wall", true], [&"stone_wall", false], [&"lantern", true], [&"lantern", false]]:
		var piece: StringName = spec[0]
		var allowed: bool = spec[1]
		ghost.show_at(piece, cell, allowed)
		var got: Image = await _capture()
		var want: Dictionary[Vector2i, Color] = ghost_pixels(piece, cell, allowed)
		var shifted: Dictionary[Vector2i, Color] = {}
		for p: Vector2i in want:
			shifted[p - origin] = want[p]
		var wrong: int = _count_wrong(got, shifted)
		pixels += want.size()
		bad += wrong
		if wrong > 0 or save_all:
			_save(got, "ghost_%s_%s_got.png" % [piece, allowed])
	ghost.get_parent().remove_child(ghost)
	ghost.free()
	for ci: CanvasItem in hidden:
		ci.visible = true
	world.lighting.set_evening(false)
	var line: String = "pixels=%d mismatches=%d" % [pixels, bad]
	if bad == 0 and pixels > 600:
		print("EVENSONG_RENDER build_ghost ok %s" % line)
	else:
		_fail("build_ghost", line)


## A still player for the check (no input, no idle animation) on world `w`.
static func _still_player(w: GameWorld, class_id: String, feet: Vector2) -> Player:
	var p: Player = Player.new()
	p.local_input = false
	p.setup(w.data, class_id, feet)
	p.character.animate = false
	w.entities.add_child(p)
	return p


## (M5c) The host's world farmed, purified and its altar moved with the real rules, edit by edit; a client world from a
## surface snapshot taken half way, the rest as live edits (as SessionClient.on_edit: a corrupted tile made clean flashes).
## The host's players (one carrying the altar, a paladin channelling) and the client's copies of them from the wire (a
## state batch: the carrier bit, the channel in the action bits) with their channels' motes. Around the old fields (soil,
## crops of every stage, withered now, wet patches, the carrier's mark) and at the zone's edge (the purified ground, the ash
## smears, the gold, the motes) both screens must be the same pixels and differ from the bare world.
func _check_fields_net() -> void:
	world.visible = false
	var host_w: GameWorld = _surface_world()
	var client_w: GameWorld = _surface_world(false)
	var bare_w: GameWorld = _surface_world()
	var d: WorldData = host_w.data
	var farm: Farm = Farm.new(d)
	var edits: Array[EditLog.WorldEdit] = []
	var inv: Inventory = Inventory.new()
	inv.add(&"seed_healing", 5)
	inv.add(&"seed_buff", 5)
	inv.add(&"seed_poison", 5)
	# Tilled and planted with the farm's actions (feet one tile south of each tile), then some grown and some watered.
	var plan: Array[Array] = [[Vector2i(62, 51), "seed_healing", "paladin"], [Vector2i(63, 51), "seed_buff", "herbalist"],
		[Vector2i(64, 51), "seed_poison", "herbalist"], [Vector2i(58, 45), "seed_buff", "archer"],
		[Vector2i(59, 46), "seed_poison", "herbalist"], [Vector2i(57, 47), "seed_healing", "miner"]]
	for step: Array in plan:
		var c: Vector2i = step[0]
		var feet: Vector2 = Arena.spawn_feet(c + Vector2i(0, 1))
		var results: Array[Farm.Result] = []
		if d.terrain_at(c) != Terrain.SOIL:
			results.append(farm.till(feet, c))
		_apply_results(host_w, results, edits)
		results.clear()
		var item: StringName = StringName(str(step[1]))
		results.append(farm.plant(feet, str(step[2]), inv, _slot_of(inv, item), c))
		_apply_results(host_w, results, edits)
		results.clear()
		if c.x % 2 == 0:
			results.append(farm.water(feet, c))
			_apply_results(host_w, results, edits)
	farm.stage_ticks_base = 20
	for t: int in 70:
		for e: EditLog.WorldEdit in farm.step():
			host_w.apply_edit(e)
			edits.append(e)
	_load_surface_snapshot(host_w, client_w)
	var snap: int = edits.size()
	# The altar moves 13 tiles west (lifted, put down): the fields fall outside the light and wither (the farm's edits).
	var home: Rect2i = d.altar_rect
	for e: EditLog.WorldEdit in AltarMove.pickup_edits(d):
		host_w.apply_edit(e)
		edits.append(e)
	for e2: EditLog.WorldEdit in AltarMove.place_edits(Rect2i(Vector2i(49, 45), Config.ALTAR_FOOTPRINT)):
		host_w.apply_edit(e2)
		edits.append(e2)
	for e3: EditLog.WorldEdit in farm.step():
		host_w.apply_edit(e3)
		edits.append(e3)
	# A channel's purification at the north zone's edge.
	var edge: Vector2i = Vector2i(60, 15)
	var r: Purify.Result = Purify.channel_done(d, edge)
	for e4: EditLog.WorldEdit in r.edits:
		host_w.apply_edit(e4)
		edits.append(e4)
	host_w.purify_view.flash(r.cells)
	if client_w.data == null:
		_fail("fields_net", "no client world")
		return
	var flashed: int = 0
	for i: int in range(snap, edits.size()):
		var e5: EditLog.WorldEdit = edits[i]
		var purifies: bool = e5.kind == EditLog.Kind.CELL and e5.layer == WorldData.Layer.CORRUPTION and e5.value == 0 \
			and Purify.is_corrupted(client_w.data, e5.cell)
		client_w.apply_edit(e5)
		if purifies:
			client_w.purify_view.flash([e5.cell] as Array[Vector2i])
			flashed += 1
	var same_data: bool = client_w.data.content_hash() == d.content_hash()
	var fields: Dictionary = SessionReport.fields_of(d)
	# The players: the host's (a carrier among the old fields, a paladin channelling at the edge) and the client's from
	# the wire.
	var carrier_feet: Vector2 = Arena.spawn_feet(Vector2i(61, 49))
	var pal_feet: Vector2 = Arena.spawn_feet(edge + Vector2i(1, 2))
	var host_carrier: Player = _still_player(host_w, "herbalist", carrier_feet)
	host_carrier.set_carrying_altar(true)
	var host_pal: Player = _still_player(host_w, "paladin", pal_feet)
	host_pal.channel_tick = 120
	host_pal.channel_cell = Aim.feet_cell(pal_feet)
	host_pal.show_state(pal_feet, RigData.Dir.SOUTH, false, false, -1, 0, null, 120)
	var states: Array[NetProtocol.PlayerState] = []
	for p: Player in [host_carrier, host_pal]:
		var st: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
		st.slot = states.size()
		st.pos = p.sim_position
		st.facing = p.facing
		st.channel = p.channel_tick
		st.carrying = p.carrying_altar
		states.append(st)
	var batch: NetProtocol.StateBatch = NetProtocol.decode_states(NetProtocol.encode_states(1, states))
	var client_players: Array[Player] = []
	for st2: NetProtocol.PlayerState in batch.states:
		var cp: Player = _still_player(client_w, "herbalist" if st2.slot == 0 else "paladin", st2.pos)
		cp.show_state(st2.pos, st2.facing, st2.walking, false, st2.action, st2.action_tick, st2.vitals, st2.channel)
		cp.set_carrying_altar(st2.carrying)
		client_players.append(cp)
	host_w.purify_view.show_channels([PurifyView.Channel.new(host_pal.channel_cell, host_pal.channel_tick)] as Array[PurifyView.Channel])
	var cpal: Player = client_players[1]
	client_w.purify_view.show_channels([PurifyView.Channel.new(cpal.channel_cell, cpal.channel_tick)] as Array[PurifyView.Channel])
	var spots: Array[Vector2i] = [Vector2i(61 * Config.TILE, 48 * Config.TILE), Vector2i(edge.x * Config.TILE, edge.y * Config.TILE)]
	var host_vs_client: int = 0
	var drawn: int = 0
	var shots: Array[Image] = []
	for spot: Vector2i in spots:
		var imgs: Array[Image] = []
		for w: GameWorld in [host_w, client_w, bare_w]:
			for o: GameWorld in [host_w, client_w, bare_w]:
				o.visible = o == w
			w.camera.make_current()
			_cave_look_at(w, spot)
			imgs.append(await _capture())
		host_vs_client += count_diff(imgs[0], imgs[1])
		drawn += count_diff(imgs[1], imgs[2])
		shots.append_array(imgs)
	var carried: bool = client_players[0].carrying_altar and client_players[0].altar_mark.visible
	# The client's motes on their exact pixels (the gold below-right of each ivory corner, PurifyView's rule).
	var zone_origin: Vector2i = spots[1] - Config.VIEW_SIZE / 2
	var motes_ok: int = 0
	var pts: Array[Vector2i] = PurifyView.mote_points(cpal.channel_cell)
	for mi: int in PurifyView.motes_lit(cpal.channel_tick):
		var sp: Vector2i = pts[mi] - zone_origin
		if shots[4].get_pixelv(sp) == PurifyView.IVORY and shots[4].get_pixelv(sp + Vector2i.ONE) == PurifyView.GOLD:
			motes_ok += 1
	var crops: Dictionary = fields["crops"]
	var line: String = "%d edits (%d after the client's snapshot), same data %s, crops %d withered %d wet %d, purified %d (flashed %d on the client), carrier mark %s, channel %d (motes %d/%d), host vs client %d, drawn %d" % [
		edits.size(), edits.size() - snap, same_data, crops.size(), fields["withered"], fields["wet"],
		r.cells.size(), flashed, carried, cpal.channel_tick, motes_ok, PurifyView.motes_lit(cpal.channel_tick), host_vs_client, drawn]
	if host_vs_client > 0 or save_all:
		for i: int in shots.size():
			_save(shots[i], "fields_net_%d.png" % i)
	var withered: int = fields["withered"]
	if same_data and host_vs_client == 0 and drawn > 1500 and withered >= 5 and flashed == r.cells.size() and r.cells.size() > 3 \
			and carried and cpal.channel_tick == 120 and motes_ok == PurifyView.motes_lit(120) and snap > 0 and snap < edits.size() and home != d.altar_rect:
		print("EVENSONG_RENDER fields_net ok %s" % line)
	else:
		_fail("fields_net", line)
	for w2: GameWorld in [host_w, client_w, bare_w]:
		root.remove_child(w2)
		w2.free()
	world.visible = true
	world.camera.make_current()


## A farm result's edits (when it is ok) into world `w`, kept in `edits`.
static func _apply_results(w: GameWorld, results: Array[Farm.Result], edits: Array[EditLog.WorldEdit]) -> void:
	for res: Farm.Result in results:
		if not res.ok():
			continue
		for e: EditLog.WorldEdit in res.edits:
			w.apply_edit(e)
			edits.append(e)


static func _slot_of(inv: Inventory, id: StringName) -> int:
	for i: int in inv.size():
		var st: ItemStack = inv.stack_at(i)
		if st != null and st.id == id:
			return i
	return -1


## The client's surface from a snapshot of the host's world now (the join path).
func _load_surface_snapshot(host_w: GameWorld, client_w: GameWorld) -> void:
	var packed: WorldSnapshot.Packed = WorldSnapshot.encode(host_w.data)
	var rx: WorldSnapshot.Receiver = WorldSnapshot.Receiver.new()
	for i: int in packed.chunk_count():
		rx.add(packed.chunk(i))
	var got: WorldData = rx.finish(packed.chunk_count(), packed.bytes.size(), packed.packed_md5, packed.raw_size, packed.world_md5,
		Config.MAP_SURFACE)
	if got == null:
		_fail("fields_net", "surface snapshot refused: %s" % rx.error)
		return
	client_w.load_data(got)
	client_w.lighting.set_evening(false)
	client_w.purify_view.auto_tick = false


# --- M7a ---------------------------------------------------------------------------------------------------------------

## M7a: the three stations and the chest put down through the world's edits (evening off, the flames held on frame 0):
## the screen equals the background plus each picture at a place written out here (centred on its footprint, its last
## opaque row, measured from the image, on the footprint's last pixel row) and the relic bench's flame frame 0 at (37, -4)
## of its picture.
func _check_stations() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var y: int = origin.y / Config.TILE + 9
	var x0: int = origin.x / Config.TILE + 5
	var rows: Array[Array] = [[WorldData.PLACEABLE_WORKBENCH, Vector2i(3, 1), "res://art/env/workbench_v03.png"],
		[WorldData.PLACEABLE_ANVIL, Vector2i(2, 1), "res://art/env/anvil_v03.png"],
		[WorldData.PLACEABLE_RELIC, Vector2i(3, 1), "res://art/env/relic_bench_v03.png"],
		[WorldData.PLACEABLE_CHEST, Vector2i(3, 1), "res://art/env/storage_chest_v02.png"]]
	var expected: Image = bg.duplicate() as Image
	var rects: Array[Rect2i] = []
	var x: int = x0
	for row: Array in rows:
		var p: int = row[0]
		var size: Vector2i = row[1]
		var rect: Rect2i = Rect2i(Vector2i(x, y), size)
		x += size.x + 1
		rects.append(rect)
		for ty: int in range(rect.position.y, rect.end.y):
			for tx: int in range(rect.position.x, rect.end.x):
				world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(tx, ty), p))
		var path: String = row[2]
		var img: Image = LightGen.to_rgba8((load(path) as Texture2D).get_image())
		var bottom: int = 0
		for iy: int in img.get_height():
			for ix: int in img.get_width():
				if img.get_pixel(ix, iy).a8 > 0:
					bottom = iy
		var top_left: Vector2i = Vector2i(rect.position.x * Config.TILE + (rect.size.x * Config.TILE - img.get_width()) / 2,
			rect.end.y * Config.TILE - 1 - bottom)
		_paste_at(expected, img, top_left - origin)
		if p == WorldData.PLACEABLE_RELIC:
			var flame: Image = LightGen.to_rgba8((load("res://art/env/flame_small_v01.png") as Texture2D).get_image())
			_paste_at(expected, flame.get_region(Rect2i(0, 0, 4, 7)), top_left + Vector2i(37, -4) - origin)
	world.fixtures.set_process(false)
	for anchor: Vector2i in world.fixtures.nodes:
		var f: Sprite2D = world.fixtures.nodes[anchor].get_node_or_null(^"Flame") as Sprite2D
		if f != null:
			f.frame = 0
	var got: Image = await _capture()
	var n: int = count_diff(got, expected)
	var drawn: int = count_diff(got, bg)
	if n > 0 or save_all:
		_save(got, "stations_got.png")
		_save(expected, "stations_expected.png")
	world.fixtures.set_process(true)
	for rect2: Rect2i in rects:
		for ty2: int in range(rect2.position.y, rect2.end.y):
			for tx2: int in range(rect2.position.x, rect2.end.x):
				world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(tx2, ty2), WorldData.PLACEABLE_NONE))
	var line: String = "drawn=%d mismatches=%d" % [drawn, n]
	if n == 0 and drawn > 1500:
		print("EVENSONG_RENDER stations ok %s" % line)
	else:
		_fail("stations", line)


## M7a: the HUD with worn gear: the hotbar's durability bars (14x2 at (2, 14) of the slot: ash black under, gold over half,
## amber over a quarter, rust under, all rust when broken; none when full) and the armour slot left of the hotbar (6 px
## apart) with the worn piece and its bar, on their exact pixels (colours and rules written out here).
func _check_gear_hud() -> void:
	world.lighting.set_evening(false)
	_look_at(Vector2i(400, 400))
	var hud: Hud = Hud.new()
	root.add_child(hud)
	var inv: Inventory = Inventory.new()
	var lefts: Array[int] = [120, 70, 40, 20, 0]  # full, gold, amber, rust, broken
	for id: StringName in [&"sword_t1", &"bow_t1", &"holy_light_t1", &"pickaxe_t1", &"sickle_t1"]:
		inv.add(id, 1)
	for i: int in lefts.size():
		inv.stack_at(i).durability = lefts[i]
	inv.wear(ItemStack.new(&"armor_t1", 1, 0, 30))
	inv.select(7)
	hud.bind(inv)
	var got: Image = await _capture()
	var view: Vector2i = Config.VIEW_SIZE
	var width: int = 8 * 18 + 7 * 2
	var left: int = (view.x - width) / 2
	var top: int = view.y - 4 - 18
	var want: Dictionary[Vector2i, Color] = {}
	var dark: Color = Color8(0x1a, 0x17, 0x14)
	var gold: Color = Color8(0xf4, 0xc9, 0x5d)
	var amber: Color = Color8(0xe0, 0x86, 0x1a)
	var rust: Color = Color8(0xb8, 0x43, 0x2f)
	var bars: Array[Array] = []
	for i2: int in lefts.size():
		bars.append([Vector2i(left + i2 * 20, top), lefts[i2], 120])
	var armour_at: Vector2i = Vector2i(left - 6 - 18, top)
	bars.append([armour_at, 30, 100])
	var bar_px: int = 0
	for b: Array in bars:
		var o: Vector2i = b[0]
		var l: int = b[1]
		var full: int = b[2]
		if l >= full:
			continue
		var w: int = 0 if l <= 0 else clampi(ceili(float(l) / full * 14.0), 1, 14)
		var ratio: float = float(l) / full
		var c: Color = gold if ratio > 0.5 else (amber if ratio > 0.25 else rust)
		for by: int in 2:
			for bx: int in 14:
				var px: Vector2i = o + Vector2i(2 + bx, 14 + by)
				if l <= 0:
					want[px] = rust
				else:
					want[px] = c if bx < w else dark
				bar_px += 1
	# The full sword's slot shows no bar: where its icon is opaque the icon, elsewhere never a bar colour.
	var no_bar: int = 0
	var sword_icon: Image = LightGen.to_rgba8(ItemIcons.texture_for(&"sword_t1").get_image())
	for by2: int in 2:
		for bx2: int in 14:
			var q: Vector2i = Vector2i(left + 2 + bx2, top + 14 + by2)
			var col: Color = got.get_pixelv(q)
			var ic: Color = sword_icon.get_pixel(1 + bx2, 13 + by2)
			if ic.a8 == 255:
				if col.to_rgba32() != ic.to_rgba32():
					no_bar += 1
			elif col.to_rgba32() == gold.to_rgba32() or col.to_rgba32() == dark.to_rgba32():
				no_bar += 1
	# The armour slot: its frames and the armour icon above the bar.
	_frame_pixels(want, Rect2i(armour_at, Vector2i(18, 18)), dark)
	_frame_pixels(want, Rect2i(armour_at, Vector2i(18, 18)).grow(-1), Color8(0x4a, 0x42, 0x3a))
	_icon_pixels(want, &"armor_t1", armour_at + Vector2i(1, 1), Rect2i(armour_at + Vector2i(2, 14), Vector2i(14, 2)))
	var bad: int = _count_wrong(got, want)
	if bad > 0 or save_all:
		_save(got, "gear_hud_got.png")
	root.remove_child(hud)
	hud.free()
	var line: String = "bar_pixels=%d pixels=%d full_slot_bar=%d mismatches=%d" % [bar_px, want.size(), no_bar, bad]
	if bad == 0 and bar_px == 5 * 28 and no_bar == 0:
		print("EVENSONG_RENDER gear_hud ok %s" % line)
	else:
		_fail("gear_hud", line)


## M7a: the chest panel (above the open inventory grid) and the anvil's crafting panel with rows of one, two and three
## inputs and a repair row: every opaque pixel they draw on its place (frames, header icons and underlines, slot frames,
## icons, counts left out, the durability bars), the slots and arrows placed by the layout written out here. M7-fix: the
## repair row shows only with Gear.repair_on (Config.GEAR_REPAIR_AT_ANVIL). M7-rf: on by default (the human's decision), and
## the repair row's material shows its count 2 (Config.GEAR_REPAIR_COST_ANYONE, anyone's higher cost): the digit's lit
## pixels written out here (the HUD's 3x5 "2", bottom-right 3 px in from the slot's corner).
const DIGIT_TWO: Array = ["111", "001", "111", "100", "111"]


func _check_m7_panels() -> void:
	var repair_default: bool = Gear.repair_on
	world.lighting.set_evening(false)
	_look_at(Vector2i(400, 400))
	var hud: Hud = Hud.new()
	root.add_child(hud)
	var inv: Inventory = Inventory.new()
	inv.add(&"planks", 12)
	inv.add(&"ingot_iron", 9)
	inv.add(&"ingot_copper", 5)
	inv.add(&"ore_copper", 3)
	inv.add(&"ore_iron", 2)
	inv.add(&"sword_t1", 1)
	inv.stack_at(5).durability = 30
	hud.bind(inv)
	hud.set_open(true)
	var chest: WorldData.Chest = WorldData.Chest.new()
	chest.slots[0] = ItemStack.new(&"stone_a", 40, 0)
	chest.slots[3] = ItemStack.new(&"bow_t1", 1, 0, 50)
	chest.slots[9] = ItemStack.new(&"log", 7, 0)
	hud.chest.open_for(chest, Rect2i(10, 10, 3, 1), Config.MAP_SURFACE, inv)
	var got: Image = await _capture()
	var want: Dictionary[Vector2i, Color] = {}
	var panel: ChestPanel = hud.chest
	var p: Rect2i = panel.panel_rect()
	var view: Vector2i = Config.VIEW_SIZE
	var grid_left: int = (view.x - (8 * 18 + 7 * 2)) / 2
	var top_inv_row: int = view.y - 4 - 18 - 4 - 18 - 20
	var chest_h: int = 3 + 18 + 2 * 18 + 2 + 3
	var chest_ok: bool = p == Rect2i(grid_left - 3, top_inv_row - 6 - chest_h, 8 * 18 + 7 * 2 + 6, chest_h)
	_frame_pixels(want, p, Hud.FRAME_DARK)
	_frame_pixels(want, p.grow(-1), Hud.FRAME)
	_icon_pixels(want, &"storage_chest", p.position + Vector2i(4, 4), Rect2i())
	for ux: int in range(p.position.x + 3, p.end.x - 3):
		want[Vector2i(ux, p.position.y + 3 + 18 - 1)] = Hud.SELECT_INNER
	for i: int in chest.slots.size():
		var o: Vector2i = p.position + Vector2i(3 + (i % 8) * 20, 3 + 18 + (i / 8) * 20)
		_slot_pixels(want, o, chest.slots[i])
	var bad_chest: int = _count_wrong(got, want)
	if bad_chest > 0 or save_all:
		_save(got, "chest_panel_got.png")
	hud.chest.close()
	hud.set_open(false)
	# The anvil's panel: smelting (one input), the gear (two, three inputs), the relic bench, the sword's repair.
	var at: Crafting.StationAt = Crafting.StationAt.new()
	at.kind = Crafting.ANVIL
	at.rect = Rect2i(10, 10, 2, 1)
	hud.crafting.open_for(at, inv, "miner")
	hud.crafting.selected = 0
	hud.crafting.queue_redraw()
	var got2: Image = await _capture()
	var cp: CraftingPanel = hud.crafting
	var want2: Dictionary[Vector2i, Color] = {}
	var n_in: int = 3
	var width: int = 3 + n_in * 18 + (n_in - 1) + 3 + 5 + 3 + 18 + 2 + 3 + 3 + 3 + UiText.width("성물 제작대") + 3  # 2-3: and its widest name (playtest 12-11: and 3 px)
	var pr: Rect2i = cp.panel_rect()
	var layout_ok: bool = pr.size.x == width and pr.end.x == view.x - 4 and pr.position.y == 4
	_frame_pixels(want2, pr, Hud.FRAME_DARK)
	_frame_pixels(want2, pr.grow(-1), Hud.FRAME)
	_icon_pixels(want2, &"anvil", pr.position + Vector2i(4, 4), Rect2i())
	for ux2: int in range(pr.position.x + 3, pr.end.x - 3):
		want2[Vector2i(ux2, pr.position.y + 3 + 18 - 1)] = Hud.SELECT_INNER
	var repair_rows: int = 0
	var repair_cost: int = 0
	var digit_want: Dictionary[Vector2i, Color] = {}
	var three_rows: int = 0
	for i2: int in cp.recipes.size():
		if not cp.in_view(i2):
			continue
		var r: Crafting.Recipe = cp.recipes[i2]
		var row: Vector2i = cp.row_rect(i2).position
		var ins: Array[ItemStack] = []
		if r.is_repair():
			repair_rows += 1
			ins.append(ItemStack.new(r.repair, 1, 0, Gear.most_worn(inv, r.repair).durability))
			ins.append(ItemStack.new(r.inputs[0].item, r.inputs[0].count, 0))
			repair_cost = r.inputs[0].count
			var digit_br: Vector2i = row + Vector2i(19, 0) + Vector2i(18 - 3, 18 - 3)
			for dy: int in 5:
				for dx: int in 3:
					if str(DIGIT_TWO[dy])[dx] == "1":
						digit_want[digit_br + Vector2i(dx - 2, dy - 4)] = Hud.DIGIT
		else:
			for ing: Crafting.Ingredient in r.inputs:
				ins.append(ItemStack.new(ing.item, ing.count, 0))
		if r.inputs.size() == 3:
			three_rows += 1
		for j: int in ins.size():
			_slot_pixels(want2, row + Vector2i(j * 19, 0), ins[j])
		var arrow: Vector2i = row + Vector2i(n_in * 18 + (n_in - 1) + 3, (18 - 5) / 2)
		_rows_pixels(want2, CraftingPanel.ARROW, arrow, Hud.DIGIT)
		_slot_pixels(want2, arrow + Vector2i(5 + 3, -6), ItemStack.new(r.output, r.out_count, r.out_grade))
		if i2 == cp.selected:
			_frame_pixels(want2, cp.row_rect(i2).grow(1), Hud.SELECT)
	# Rows that cannot be crafted now are dimmed: compare only the rows that can.
	var free_want: Dictionary[Vector2i, Color] = {}
	for q: Vector2i in want2:
		var dimmed: bool = false
		for i3: int in cp.recipes.size():
			if cp.in_view(i3) and cp.row_rect(i3).grow(1).has_point(q) and not Crafting.refusal(cp.recipes[i3], "miner", inv).is_empty():
				dimmed = true
		if not dimmed:
			free_want[q] = want2[q]
	var bad_panel: int = _count_wrong(got2, free_want)
	var bad_digit: int = _count_wrong(got2, digit_want)
	var named: int = 0  # 2-3: the rows with their name right of the output slot
	for i4: int in cp.recipes.size():
		if cp.in_view(i4) and _ink(got2, Rect2i(cp.output_slot(i4).x + 18 + 5, cp.row_rect(i4).position.y, 40, 18), UiText.INK) > 15:
			named += 1
	if bad_panel > 0 or bad_digit > 0 or save_all:
		_save(got2, "crafting_anvil_got.png")
	var rows: int = cp.recipes.size()
	root.remove_child(hud)
	hud.free()
	var line: String = "chest_pixels=%d chest_mismatches=%d chest_place=%s anvil_rows=%d three_input_rows=%d repair_rows=%d repair_default=%s repair_cost=%d cost_digit_mismatches=%d anvil_pixels=%d anvil_mismatches=%d width=%d named=%d" % [
		want.size(), bad_chest, str(chest_ok), rows, three_rows, repair_rows, str(repair_default), repair_cost, bad_digit,
		free_want.size(), bad_panel, pr.size.x, named]
	if bad_chest == 0 and chest_ok and bad_panel == 0 and layout_ok and repair_rows == 1 and three_rows >= 1 and rows == 10 \
			and repair_default and repair_cost == 2 and digit_want.size() == 11 and bad_digit == 0 and named >= 3:
		print("EVENSONG_RENDER m7_panels ok %s" % line)
	else:
		_fail("m7_panels", line)


## The pixels one HUD-style slot at `o` draws for `stack` (null = an empty slot): frames, the icon (not under the count),
## the FINE dot, the durability bar (written out: 14x2 at (2, 14); gold over half, amber over a quarter, rust under; all rust
## when broken).
static func _slot_pixels(want: Dictionary[Vector2i, Color], o: Vector2i, stack: ItemStack) -> void:
	var sq: Rect2i = Rect2i(o, Vector2i(18, 18))
	_frame_pixels(want, sq, Hud.FRAME_DARK)
	_frame_pixels(want, sq.grow(-1), Hud.FRAME)
	if stack == null:
		return
	var n: int = stack.count
	var skip: Rect2i = Rect2i(o + Vector2i(18 - 3 - 4 * str(n).length(), 18 - 8), Vector2i(4 * str(n).length() + 2, 7)) if n > 1 else Rect2i()
	var bar: Rect2i = Rect2i(o + Vector2i(2, 14), Vector2i(14, 2)) if stack.worn() else Rect2i()
	_icon_pixels(want, stack.id, o + Vector2i(1, 1), skip, bar)
	for sy: int in range(skip.position.y, skip.end.y):
		for sx: int in range(skip.position.x, skip.end.x):
			want.erase(Vector2i(sx, sy))
	if stack.worn():
		var full: int = stack.max_durability()
		var l: int = stack.durability
		var ratio: float = float(l) / full
		var w: int = 0 if l <= 0 else clampi(ceili(ratio * 14.0), 1, 14)
		var gold: Color = Color8(0xf4, 0xc9, 0x5d)
		var amber: Color = Color8(0xe0, 0x86, 0x1a)
		var rust: Color = Color8(0xb8, 0x43, 0x2f)
		var c: Color = gold if ratio > 0.5 else (amber if ratio > 0.25 else rust)
		for by: int in 2:
			for bx: int in 14:
				var px: Vector2i = o + Vector2i(2 + bx, 14 + by)
				want[px] = rust if l <= 0 else (c if bx < w else Color8(0x1a, 0x17, 0x14))


# --- M7c ----------------------------------------------------------------------------------------------------------------

## M7c: a session's built world drawn on a client = the host's. The host's world gets a closed room with an open door, a
## floor piece and a lantern post south of the light, the three stations and the chest by the altar, a stump where a tree
## was, by edits; a client's world loads a surface snapshot taken half way and takes the rest as edits through the wire
## codec (EditLog.encode_one / decode_one: another wall, the door closing, a chest slot, a tree felled). A miner swinging the
## axe on the host and its copy from a state batch on the client (the axe action's frame from the wire). Around the room,
## the stations and the stump both screens must be the same pixels and differ from the bare world.
## M7-rf (protocol v9): the room's bottom row and the open door's doorway stand on floor pieces in the snapshot, and the
## wall that comes through the wire goes onto a floor piece laid through the wire just before it (the FLOOR_PIECE layer).
func _check_builds_net() -> void:
	world.visible = false
	var host_w: GameWorld = _surface_world()
	var client_w: GameWorld = _surface_world(false)
	var bare_w: GameWorld = _surface_world()
	var d: WorldData = host_w.data
	var edits: Array[EditLog.WorldEdit] = []
	var room: Array[Vector2i] = []
	for x: int in range(60, 66):
		room.append(Vector2i(x, 57))
	for y: int in range(58, 61):
		room.append_array([Vector2i(60, y), Vector2i(65, y)])
	for x2: int in [60, 62, 63, 64]:
		room.append(Vector2i(x2, 61))
	for fx0: int in range(60, 65):
		edits.append(Building.edit_for(Building.STONE_FLOOR, Vector2i(fx0, 61)))  # M7-rf: under the bottom row and the door
	edits.append(Building.edit_for(Building.STONE_FLOOR, Vector2i(61, 62)))  # M7-rf: the open door's doorway
	for c: Vector2i in room:
		edits.append(Building.edit_for(Building.STONE_WALL, c))
	edits.append(EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(61, 61), Walls.pack(Walls.KIND_DOOR_OPEN, 0)))
	edits.append(Building.edit_for(Building.STONE_FLOOR, Vector2i(62, 59)))
	edits.append(Building.edit_for(Building.LANTERN, Vector2i(67, 60)))
	for st: Array in [[WorldData.PLACEABLE_WORKBENCH, Rect2i(59, 51, 3, 1)], [WorldData.PLACEABLE_ANVIL, Rect2i(62, 51, 2, 1)],
			[WorldData.PLACEABLE_RELIC, Rect2i(65, 51, 3, 1)], [WorldData.PLACEABLE_CHEST, Rect2i(62, 44, 3, 1)]]:
		var value: int = st[0]
		var rect: Rect2i = st[1]
		for y3: int in range(rect.position.y, rect.end.y):
			for x3: int in range(rect.position.x, rect.end.x):
				edits.append(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, Vector2i(x3, y3), value))
	var trees: Array[Vector2i] = Forest.tree_cells(d)
	var tree: Vector2i = Vector2i(83, 52)
	for e: EditLog.WorldEdit in edits:
		host_w.apply_edit(e)
	_load_surface_snapshot(host_w, client_w)
	if client_w.data == null:
		_fail("builds_net", "no client world")
		return
	var snap: int = edits.size()
	var later: Array[EditLog.WorldEdit] = [Building.edit_for(Building.STONE_FLOOR, Vector2i(65, 61)),
		Building.edit_for(Building.STONE_WALL, Vector2i(65, 61)),
		EditLog.WorldEdit.new(WorldData.Layer.WALL, Vector2i(61, 61), Walls.pack(Walls.KIND_DOOR, 0)),
		EditLog.WorldEdit.chest_slot(Vector2i(62, 44), 0, ItemStack.new(&"stone_a", 30, ItemDB.Grade.NONE)),
		EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, tree, WorldData.PLACEABLE_STUMP)]
	var wired: int = 0
	for i: int in later.size():
		host_w.apply_edit(later[i])
		edits.append(later[i])
		var got: Array = EditLog.decode_one(EditLog.encode_one(later[i], snap + i, Config.MAP_SURFACE))
		var ge: EditLog.WorldEdit = got[1]
		if ge != null and client_w.apply_edit(ge):
			wired += 1
	var same_data: bool = client_w.data.content_hash() == d.content_hash()
	# A miner swinging the axe beside another tree: the host's player, and the client's from a state batch.
	var other: Vector2i = trees[1] if trees[1] != tree else trees[2]
	var axe_feet: Vector2 = Arena.spawn_feet(other + Vector2i(1, 1))
	var hp: Player = _still_player(host_w, "miner", axe_feet)
	var axe_frame: int = 3
	hp.show_state(axe_feet, RigData.Dir.WEST, false, false, RigData.Anim.AXE, axe_frame * Config.ACTION_FRAME_TICKS)
	var s: NetProtocol.PlayerState = NetProtocol.PlayerState.new()
	s.pos = hp.sim_position
	s.facing = hp.facing
	s.action = hp.action_anim
	s.action_tick = hp.action_tick
	s.held = &"axe"
	var batch: NetProtocol.StateBatch = NetProtocol.decode_states(NetProtocol.encode_states(1, [s] as Array[NetProtocol.PlayerState]))
	var cp: Player = _still_player(client_w, "miner", axe_feet)
	if batch.ok:
		var st2: NetProtocol.PlayerState = batch.states[0]
		cp.show_state(st2.pos, st2.facing, st2.walking, false, st2.action, st2.action_tick)
	var spots: Array[Vector2i] = [Vector2i(63 * Config.TILE, 58 * Config.TILE), Vector2i(63 * Config.TILE, 48 * Config.TILE),
		Vector2i(tree.x * Config.TILE, (tree.y - 1) * Config.TILE), Vector2i(other.x * Config.TILE, (other.y - 1) * Config.TILE)]
	var host_vs_client: int = 0
	var drawn: int = 0
	var shots: Array[Image] = []
	# M7-fix: the relic bench's candle animates by time and the worlds are captured one after the other, so every flame is
	# held on frame 0 (like `stations`): a first M7-fix run differed by 3 px there, the candle's frame.
	for fw: GameWorld in [host_w, client_w, bare_w]:
		fw.fixtures.set_process(false)
		for anchor: Vector2i in fw.fixtures.nodes:
			var flame: Sprite2D = fw.fixtures.nodes[anchor].get_node_or_null(^"Flame") as Sprite2D
			if flame != null:
				flame.frame = 0
	for spot: Vector2i in spots:
		var imgs: Array[Image] = []
		for w: GameWorld in [host_w, client_w, bare_w]:
			for o: GameWorld in [host_w, client_w, bare_w]:
				o.visible = o == w
			w.camera.make_current()
			_cave_look_at(w, spot)
			imgs.append(await _capture())
		host_vs_client += count_diff(imgs[0], imgs[1])
		drawn += count_diff(imgs[1], imgs[2])
		shots.append_array(imgs)
	var b: Dictionary = SessionReport.builds_of(client_w.data)
	var view: Dictionary[String, int] = client_w.builds.verify()
	var fx: Dictionary[String, int] = client_w.fixtures.verify()
	var on_floor: int = 0
	for fc: Vector2i in [Vector2i(60, 61), Vector2i(61, 61), Vector2i(62, 61), Vector2i(63, 61), Vector2i(64, 61), Vector2i(65, 61)]:
		if Walls.is_built(client_w.data, fc) and client_w.data.has_floor_piece(fc):
			on_floor += 1
	var line: String = "%d edits (%d after the client's snapshot, %d through the wire), same data %s, walls %d doors %d open %d floors %d (a wall or door on %d) stumps %d chests %s, build view %s, fixtures %s, axe frame %d, host vs client %d, drawn %d" % [
		edits.size(), edits.size() - snap, wired, same_data, b["walls"], b["doors"], b["open_doors"], b["floors"], on_floor,
		b["stumps"], b["chests"], view, fx, cp.action_tick / Config.ACTION_FRAME_TICKS, host_vs_client, drawn]
	if host_vs_client > 0 or save_all:
		for i2: int in shots.size():
			_save(shots[i2], "builds_net_%d.png" % i2)
	var mism: int = view.get("mismatches", -1) + fx.get("mismatches", -1)
	if same_data and wired == later.size() and host_vs_client == 0 and drawn > 4000 and mism == 0 and b["walls"] == room.size() + 1 \
			and b["doors"] == 1 and b["floors"] == 8 and on_floor == 6 and b["stumps"] == 1 and cp.action_anim == RigData.Anim.AXE \
			and cp.action_tick == hp.action_tick:
		print("EVENSONG_RENDER builds_net ok %s" % line)
	else:
		_fail("builds_net", line)
	for w2: GameWorld in [host_w, client_w, bare_w]:
		root.remove_child(w2)
		w2.free()
	world.visible = true
	world.camera.make_current()


# --- M8a ----------------------------------------------------------------------------------------------------------------

## M8: the merchant's look written out here (not read from MerchantView's code): the 03-pixel sheet PNG's 32 px cell for facing
## `dir` (rows south / east / north; west = the east cell mirrored) and breathing frame `f`.
const M8_ROW_OF: Array[int] = [0, 1, 2, 1]


static func merchant_frame(dir: int, f: int) -> Image:
	var sheet: Image = _png("npcs/merchant_v02_idle.png")
	var cell: Image = sheet.get_region(Rect2i(f * 32, M8_ROW_OF[dir] * 32, 32, 32))
	if dir == 3:
		cell.flip_x()
	return cell


## The first row of `img` with an opaque pixel (the top of his hat or pack).
static func _first_opaque_row(img: Image) -> int:
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a8 >= 128:
				return y
	return -1


## M8a: the merchant put down through the world's edits (evening off, his breathing held): for each way he faces and each of his
## four frames the screen equals the background plus the sheet's cell written out above with his feet on the tile's middle, 4 px
## above its bottom (row 31 of the cell just above the feet); then with the evening on, for every facing and frame the prompt
## over him (MerchantView.prompt_image, centred, its bottom 2 px above the cell's first opaque row measured here) on its exact
## pixels (unshaded) while his body is darker than its art (the actors' light, no altar light here).
func _check_merchant() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var c: Vector2i = Vector2i(origin.x / Config.TILE + 9, origin.y / Config.TILE + 9)
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_MERCHANT))
	var v: MerchantView = world.fixtures.merchant_at(c)
	if v == null:
		_fail("merchant", "no merchant view on %s" % c)
		return
	v.animate = false
	var feet: Vector2i = Vector2i(c.x * 16 + 8, (c.y + 1) * 16 - 4)
	var corner: Vector2i = feet - Vector2i(16, 32) - origin
	var bad_frames: int = 0
	var drawn: int = 0
	var screens: int = 0
	for dir: int in 4:
		v.facing = dir
		for f: int in 4:
			v.frame = f
			var expected: Image = bg.duplicate() as Image
			_paste_at(expected, merchant_frame(dir, f), corner)
			var got: Image = await _capture()
			screens += 1
			var n: int = count_diff(got, expected)
			drawn = maxi(drawn, count_diff(got, bg))
			if n > 0:
				bad_frames += 1
			if n > 0 or save_all:
				_save(got, "merchant_%s_%d_got.png" % [RigData.DIR_NAMES[dir], f])
				_save(expected, "merchant_%s_%d_expected.png" % [RigData.DIR_NAMES[dir], f])
	# The prompt, the evening on: over every facing and frame.
	world.lighting.set_evening(true)
	v.show_prompt(true)
	var prompt_pixels: int = 0
	var bad_prompt: int = 0
	var lit_south: Image = null
	for dir2: int in 4:
		v.facing = dir2
		for f2: int in 4:
			v.frame = f2
			var lit: Image = await _capture()
			if dir2 == 0 and f2 == 0:
				lit_south = lit
			var top: int = _first_opaque_row(merchant_frame(dir2, f2))
			var want: Dictionary[Vector2i, Color] = {}
			_image_pixels(want, MerchantView.prompt_image(), corner + Vector2i((32 - 13) / 2, top - 2 - 11))
			prompt_pixels += want.size()
			var wrong: int = _count_wrong(lit, want)
			bad_prompt += wrong
			if wrong > 0 or save_all:
				_save(lit, "merchant_prompt_%s_%d_got.png" % [RigData.DIR_NAMES[dir2], f2])
	var frame0: Image = merchant_frame(0, 0)
	var darker: int = 0
	var body_px: int = 0
	for y2: int in range(20, 30):
		for x2: int in range(10, 22):
			var art: Color = frame0.get_pixel(x2, y2)
			if art.a8 < 255 or _brightness(art) < 0.2:
				continue  # the outline: black stays black
			body_px += 1
			if _brightness(lit_south.get_pixelv(corner + Vector2i(x2, y2))) < _brightness(art) - 0.05:
				darker += 1
	v.show_prompt(false)
	v.facing = 0
	world.lighting.set_evening(false)
	world.apply_edit(EditLog.WorldEdit.new(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE))
	var gone: bool = world.fixtures.merchant_at(c) == null
	var line: String = "screens=%d bad_frames=%d drawn=%d prompt_pixels=%d prompt_mismatches=%d body_darker=%d/%d removed=%s" % [
		screens, bad_frames, drawn, prompt_pixels, bad_prompt, darker, body_px, str(gone)]
	if screens == 16 and bad_frames == 0 and drawn > 300 and bad_prompt == 0 and prompt_pixels == 16 * 117 and darker == body_px \
			and body_px > 50 and gone:
		print("EVENSONG_RENDER merchant ok %s" % line)
	else:
		_fail("merchant", line)


## M11 creature art: every kind's cell (W x H), written out here as the art step packed its sheets (03-pixel prompts.md "PixelLab 16차").
const M11_CELLS: Dictionary[StringName, Vector2i] = {&"hare": Vector2i(24, 24), &"deer": Vector2i(40, 36), &"lamp_fox": Vector2i(36, 24),
	&"silver_stag": Vector2i(44, 44), &"ash_owl": Vector2i(16, 24)}


## M11 creature art: the cell of `kind` in sheet row `row` (south, east, north), cut here from the imported PNG itself (not through CreatureView):
## frame -1 = the rotations sheet's standing cell (one row: south, east, north, west), else the walk sheet's frame (rows south, east, north).
static func _m11_cell(kind: StringName, row: int, f: int) -> Image:
	var s: Vector2i = M11_CELLS[kind]
	var file: String = "res://art/creatures/%s_v02_%s.png" % [kind, "rotations" if f < 0 else "walk"]
	var sheet: Image = LightGen.to_rgba8((load(file) as Texture2D).get_image())
	return sheet.get_region(Rect2i(Vector2i(row * s.x, 0) if f < 0 else Vector2i(f * s.x, row * s.y), s))


## The first row of `img` with an opaque pixel.
static func _m11_top(img: Image) -> int:
	for y: int in img.get_height():
		for x: int in img.get_width():
			if img.get_pixel(x, y).a8 >= 128:
				return y
	return img.get_height()


## M11 creature art: the creatures as a CreatureView draws them, against the sheets cut here: every kind in every direction (west = east
## mirrored) standing (the rotations' cell) and on each of the six walk frames, the cell's bottom middle on the feet, no bob; every corpse
## facing east and west (the south standing picture on its side, bottom middle on the feet); the hit flash (Player.HIT_FLASH on every
## drawn pixel); the HP bar (the heretic's colours: every px on its place, 2 px over the kind's tallest cell, measured here); a stun's mark
## over it; with the evening on the hard light darkens the picture.
func _check_creatures() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var feet: Vector2i = origin + Vector2i(200, 180)
	var v: CreatureView = CreatureView.new()
	world.entities.add_child(v)
	var c: CreatureSim = CreatureSim.new()
	c.id = 1
	var screens: int = 0
	var bad: int = 0
	var drawn: int = 0
	var dirs: Array[int] = [RigData.Dir.SOUTH, RigData.Dir.EAST, RigData.Dir.NORTH, RigData.Dir.WEST]
	for kind: StringName in Config.CREATURES:
		c.kind = kind
		c.hp = c.hp_max()
		c.pos = Vector2(feet)
		c.state = CreatureSim.State.WANDER
		var s: Vector2i = M11_CELLS[kind]
		for dir: int in dirs:
			c.facing = dir
			var row: int = 1 if dir == RigData.Dir.WEST else dir  # written out: west shows the east row
			var west: bool = dir == RigData.Dir.WEST
			for f: int in range(-1, 6):
				c.walking = f >= 0
				c.clock = CreatureSim.WALK_FRAME_TICKS * maxi(f, 0)
				v.show_sim(c)
				var img: Image = _m11_cell(kind, row, f)
				if west:
					img.flip_x()
				var off: Vector2i = Vector2i(-(s.x / 2), -s.y)  # written out: bottom middle on the feet (even widths: the mirror lands on it)
				var expected: Image = bg.duplicate() as Image
				_paste_at(expected, img, feet - origin + off)
				var got: Image = await _capture()
				screens += 1
				var n: int = count_diff(got, expected)
				drawn = maxi(drawn, count_diff(got, bg))
				if n > 0:
					bad += 1
				if n > 0 or save_all:
					_save(got, "creature_%s_%s_%d_got.png" % [kind, RigData.DIR_NAMES[dir], f])
					_save(expected, "creature_%s_%s_%d_expected.png" % [kind, RigData.DIR_NAMES[dir], f])
	# The corpse: every kind's south standing picture turned a quarter clockwise (on its side, the head east), bottom middle on the feet;
	# facing west, mirrored (the head west).
	var corpse_wrong: int = 0
	c.hp = 0
	c.walking = false
	c.state = CreatureSim.State.DEAD
	for kind2: StringName in Config.CREATURES:
		c.kind = kind2
		for dir2: int in [RigData.Dir.EAST, RigData.Dir.WEST]:
			c.facing = dir2
			v.show_sim(c)
			var corpse: Image = _m11_cell(kind2, 0, -1)
			corpse.rotate_90(CLOCKWISE)
			corpse = corpse.get_region(corpse.get_used_rect())
			var cx: int = -(corpse.get_width() / 2)
			if dir2 == RigData.Dir.WEST:
				corpse.flip_x()
				cx = -cx - corpse.get_width()
			var want_corpse: Image = bg.duplicate() as Image
			_paste_at(want_corpse, corpse, feet - origin + Vector2i(cx, -corpse.get_height()))
			var got_corpse: Image = await _capture()
			var n_corpse: int = count_diff(got_corpse, want_corpse)
			corpse_wrong += n_corpse
			if n_corpse > 0 or save_all:
				_save(got_corpse, "creature_corpse_%s_%s_got.png" % [kind2, RigData.DIR_NAMES[dir2]])
	c.kind = &"deer"
	c.facing = RigData.Dir.EAST
	var stand: Image = _m11_cell(&"deer", 1, -1)
	# The flash: every drawn pixel is the picture times Player.HIT_FLASH.
	c.state = CreatureSim.State.IDLE
	c.hp = c.hp_max()
	c.flash_ticks = 3
	v.show_sim(c)
	var pic: Image = stand
	var at: Vector2i = feet - origin + Vector2i(-20, -36)
	var got_flash: Image = await _capture()
	var flash_wrong: int = 0
	var flash_px: int = 0
	for y: int in pic.get_height():
		for x: int in pic.get_width():
			var px: Color = pic.get_pixel(x, y)
			if px.a8 < 255:
				continue
			flash_px += 1
			var want_px: Color = px * Player.HIT_FLASH
			var got_px: Color = got_flash.get_pixel(at.x + x, at.y + y)
			if absf(want_px.r - got_px.r) > 0.02 or absf(want_px.g - got_px.g) > 0.02 or absf(want_px.b - got_px.b) > 0.02:
				flash_wrong += 1
	# The HP bar at half, the stun's mark over it: 2 px over the deer's tallest cell (its 21 cells measured here).
	c.flash_ticks = 0
	c.hp = c.hp_max() / 2
	c.stun_ticks = 10
	v.show_sim(c)
	var got_bar: Image = await _capture()
	var highest: int = 36
	for r: int in 3:
		for f2: int in range(-1, 6):
			highest = mini(highest, _m11_top(_m11_cell(&"deer", r, f2)))
	var top: int = -(36 - highest) - 2 - 2 - 2
	var left: Vector2i = feet - origin + Vector2i(-Heretic.BAR_SIZE.x / 2 - 1, top)
	var want_bar: Dictionary[Vector2i, Color] = {}
	for bx: int in Heretic.BAR_SIZE.x + 2:
		for by: int in 4:
			want_bar[left + Vector2i(bx, by)] = Heretic.BAR_BACK
	var fill: int = Heretic.bar_fill(0.5)
	for bx2: int in fill:
		for by2: int in 2:
			want_bar[left + Vector2i(1 + bx2, 1 + by2)] = Heretic.BAR_FILL
	var bar_wrong: int = _count_wrong(got_bar, want_bar)
	var mark_y: int = feet.y - origin.y + top - 6 - EffectMarks.SIZE
	var mark: Dictionary[Vector2i, Color] = {}
	_image_pixels(mark, EffectMarks.image(EffectMarks.Kind.STUN), Vector2i(feet.x - origin.x + EffectMarks.icon_offset(0, 1).x, mark_y))
	var mark_wrong: int = _count_wrong(got_bar, mark)
	# The evening: outside the light the picture is darkened, its outline stays dark.
	c.hp = c.hp_max()
	c.stun_ticks = 0
	v.show_sim(c)
	world.lighting.set_evening(true)
	var dusk: Image = await _capture()
	var darker: int = 0
	var body_px: int = 0
	for y2: int in pic.get_height():
		for x2: int in pic.get_width():
			var art: Color = pic.get_pixel(x2, y2)
			if art.a8 < 255 or _brightness(art) < 0.2:
				continue
			body_px += 1
			if _brightness(dusk.get_pixelv(at + Vector2i(x2, y2))) < _brightness(art) - 0.05:
				darker += 1
	world.lighting.set_evening(false)
	world.entities.remove_child(v)
	v.free()
	var line: String = "screens=%d bad=%d drawn=%d corpse_wrong=%d flash=%d/%d bar_wrong=%d mark_wrong=%d dusk=%d/%d" % [screens, bad, drawn,
		corpse_wrong, flash_wrong, flash_px, bar_wrong, mark_wrong, darker, body_px]
	if screens == 140 and bad == 0 and drawn > 300 and corpse_wrong == 0 and flash_wrong == 0 and flash_px > 300 and bar_wrong == 0 \
			and mark_wrong == 0 and body_px > 200 and darker * 10 >= body_px * 9:
		print("EVENSONG_RENDER creatures ok %s" % line)
	else:
		_fail("creatures", line)


## M8a: the shop panel over the open inventory (the layout written out here: the chest panel's place and width, 3 + 18 header,
## entries 38 px wide 2 apart, 4 a row, rows 20 apart; an entry = an 18 px slot, its stock (always, rust when 0), a 5 px coin 2 px
## right of the slot and centred, the price 1 px after it (ivory, rust when short)); the selected entry's gold frame; the sold-out
## holy water's icon veiled (darker); the sell marks over the inventory (the price one fetches in gold digits, top right; a stack
## not bought veiled); every opaque pixel on its place.
const M8_COIN: Array = [".kkk.", "khhhk", "khghk", "khhhk", ".kkk."]


func _check_shop_panel() -> void:
	world.lighting.set_evening(false)
	_look_at(Vector2i(400, 400))
	var hud: Hud = Hud.new()
	root.add_child(hud)
	var inv: Inventory = Inventory.new()
	inv.add(ItemDB.MONEY, 30)
	inv.add(&"stone_a", 40)
	inv.add(&"wild_healing", 6, ItemDB.Grade.FINE)
	inv.add(&"sword_t1", 1)
	inv.add(&"pickaxe", 1)
	inv.stack_at(3).durability = 60
	hud.bind(inv)
	hud.set_open(true)
	var shop: Shop = Shop.new()
	shop.stock[&"holy_water"] = 0
	hud.shop.open_for(shop, inv, Vector2i(10, 10), Config.MAP_SURFACE)
	hud.shop.selected = 1
	hud.shop.queue_redraw()
	var got: Image = await _capture()
	var view: Vector2i = Config.VIEW_SIZE
	var grid_left: int = (view.x - (8 * 18 + 7 * 2)) / 2
	var top_inv_row: int = view.y - 4 - 18 - 4 - 18 - 20
	var h: int = 3 + 18 + 13 + 4 * 18 + 3 * 2 + 3  # M11a: 13 offers, a fourth row (M12c-fix: 14, still four rows); playtest 12-11: the line that he buys
	var p: Rect2i = Rect2i(grid_left - 3, top_inv_row - 6 - h, 8 * 18 + 7 * 2 + 6, h)
	var place_ok: bool = hud.shop.panel_rect() == p
	var want: Dictionary[Vector2i, Color] = {}
	var dark: Color = Hud.FRAME_DARK
	var ivory: Color = Hud.DIGIT
	var rust: Color = Color8(0xb8, 0x43, 0x2f)
	var gold: Color = Color8(0xf4, 0xc9, 0x5d)
	_frame_pixels(want, p, dark)
	_frame_pixels(want, p.grow(-1), Hud.FRAME)
	_icon_pixels(want, ItemDB.MONEY, Vector2i(p.end.x - 3 - 17, p.position.y + 3), Rect2i())  # 2-3: at the right end, the words left of it
	var title_ink: int = _ink(got, Rect2i(p.position.x + 4, p.position.y + 4, 60, 13), UiText.GOLD)
	var money_ink: int = _ink(got, Rect2i(p.end.x - 3 - 17 - 80, p.position.y + 4, 78, 13), UiText.INK)
	var buys_ink: int = _ink(got, Rect2i(p.position.x + 4, p.position.y + 3 + 18, p.size.x - 8, 12), UiText.DIM)  # playtest 12-11
	for ux: int in range(p.position.x + 3, p.end.x - 3):
		want[Vector2i(ux, p.position.y + 3 + 18 - 1)] = Hud.SELECT_INNER
	var coin_colors: Dictionary[String, Color] = {"k": dark, "h": Color8(0xd2, 0xcb, 0xb8), "g": gold}
	var veiled: Rect2i = Rect2i()
	var offers: Array[Shop.Offer] = Shop.offers()
	for i: int in offers.size():
		var o: Shop.Offer = offers[i]
		var at: Vector2i = p.position + Vector2i(3 + (i % 4) * 40, 3 + 18 + 13 + (i / 4) * 20)
		var sq: Rect2i = Rect2i(at, Vector2i(18, 18))
		_frame_pixels(want, sq, dark)
		_frame_pixels(want, sq.grow(-1), Hud.FRAME)
		var left: int = shop.left_of(o.item)
		var n: String = str(left)
		var skip: Rect2i = Rect2i(at + Vector2i(18 - 3 - 4 * n.length(), 18 - 8), Vector2i(4 * n.length() + 2, 7))
		_icon_pixels(want, o.item, at + Vector2i(1, 1), skip)
		if left <= 0:
			veiled = sq.grow(-2)
			for vy: int in range(veiled.position.y, veiled.end.y):
				for vx: int in range(veiled.position.x, veiled.end.x):
					want.erase(Vector2i(vx, vy))
		for sy: int in range(skip.position.y, skip.end.y):
			for sx: int in range(skip.position.x, skip.end.x):
				want.erase(Vector2i(sx, sy))
		_digits(want, left, at + Vector2i(18 - 3, 18 - 3), rust if left <= 0 else ivory, true)
		var coin: Vector2i = at + Vector2i(18 + 2, (18 - 5) / 2)
		for cy: int in 5:
			var crow: String = M8_COIN[cy]
			for cx: int in 5:
				if coin_colors.has(crow[cx]):
					want[coin + Vector2i(cx, cy)] = coin_colors[crow[cx]]
		var digits: int = str(o.price).length()
		_digits(want, o.price, coin + Vector2i(5 + 1 + 4 * digits - 2, 4), ivory if 30 >= o.price else rust, false)
		if i == 1:
			_frame_pixels(want, Rect2i(at, Vector2i(38, 18)).grow(1), Hud.SELECT)
	# The sell marks: the stones fetch 1, the FINE herbs 2, the sword worn to 60 / 120 fetches 4; money and the pickaxe veiled.
	var marks: Dictionary[int, int] = {1: 1, 2: 2, 3: 4}
	for slot: int in marks:
		_digits(want, marks[slot], Hud.slot_origin(slot, 8, view) + Vector2i(18 - 3, 6), gold, true)
	var veil_px: int = 0
	var veil_darker: int = 0
	for veil_slot: Array in [[0, ItemDB.MONEY], [4, &"pickaxe"]]:
		var vs: int = veil_slot[0]
		var vid: StringName = veil_slot[1]
		var vo: Vector2i = Hud.slot_origin(vs, 8, view)
		var icon: Image = LightGen.to_rgba8(ItemIcons.texture_for(vid).get_image())
		for iy: int in range(1, 15):
			for ix: int in range(1, 15):
				var ic: Color = icon.get_pixel(ix, iy)
				if ic.a8 == 255 and _brightness(ic) >= 0.6 and not (vs == 0 and iy >= 9):  # bright pixels (the veil is dark)
					veil_px += 1
					if _brightness(got.get_pixelv(vo + Vector2i(1 + ix, 1 + iy))) < _brightness(ic) - 0.1:
						veil_darker += 1
	var holy_icon: Image = LightGen.to_rgba8(ItemIcons.texture_for(&"holy_water").get_image())
	var holy_at: Vector2i = veiled.position - Vector2i(1, 1)
	var holy_px: int = 0
	var holy_darker: int = 0
	for hy: int in range(1, 9):
		for hx: int in range(1, 15):
			var hc: Color = holy_icon.get_pixel(hx, hy)
			if hc.a8 == 255 and _brightness(hc) >= 0.6:
				holy_px += 1
				if _brightness(got.get_pixelv(holy_at + Vector2i(hx, hy))) < _brightness(hc) - 0.1:
					holy_darker += 1
	var bad: int = _count_wrong(got, want)
	if bad > 0 or save_all:
		_save(got, "shop_panel_got.png")
	# A refusal: the holy water's entry clicked with 30 money: its frame in red and the coin struck.
	hud.shop.flash(Shop.WHY_MONEY, 2, -1)
	var got2: Image = await _capture()
	var at2: Vector2i = p.position + Vector2i(3 + 2 * 40, 3 + 18 + 13)
	var want2: Dictionary[Vector2i, Color] = {}
	_frame_pixels(want2, Rect2i(at2, Vector2i(18, 18)), ShopPanel.REFUSE)
	var coin2: Vector2i = at2 + Vector2i(18 + 2, (18 - 5) / 2) - Vector2i(1, 1)
	for k: int in 7:
		want2[coin2 + Vector2i(k, k)] = ShopPanel.REFUSE
	var bad2: int = _count_wrong(got2, want2)
	root.remove_child(hud)
	hud.free()
	var line: String = "place=%s pixels=%d mismatches=%d entries=%d veil_darker=%d/%d sold_out_darker=%d/%d refusal_pixels=%d refusal_mismatches=%d header_ink=%d/%d buys_ink=%d" % [
		str(place_ok), want.size(), bad, offers.size(), veil_darker, veil_px, holy_darker, holy_px, want2.size(), bad2, title_ink, money_ink, buys_ink]
	if place_ok and bad == 0 and want.size() > 2000 and offers.size() == 14 and veil_darker == veil_px and veil_px > 30 \
			and holy_darker == holy_px and holy_px > 15 and bad2 == 0 and title_ink > 60 and money_ink > 60 and buys_ink > 60:
		print("EVENSONG_RENDER shop_panel ok %s" % line)
	else:
		_fail("shop_panel", line)


## The HUD's 3x5 number `n` (Hud.DIGITS) right-aligned with its bottom-right lit pixel at `bottom_right`, in `c`, with the ash-black
## shadow 1 px down-right first when `shadow`.
static func _digits(want: Dictionary[Vector2i, Color], n: int, bottom_right: Vector2i, c: Color, shadow: bool) -> void:
	var text: String = str(n)
	var x: int = bottom_right.x - (text.length() * 4 - 1) + 1
	var y: int = bottom_right.y - 4
	for ch: String in text:
		var rows: Array = Hud.DIGITS[ch.to_int()]
		for pass_i: int in 2:
			if pass_i == 0 and not shadow:
				continue
			for dy: int in 5:
				for dx: int in 3:
					if str(rows[dy])[dx] == "1":
						var s: int = 1 if pass_i == 0 else 0
						want[Vector2i(x + dx + s, y + dy + s)] = Hud.FRAME_DARK if pass_i == 0 else c
		x += 4


# --- M8b ----------------------------------------------------------------------------------------------------------------

## M8b: one edit made on the host's world and carried to the client's through the wire codec (EditLog.encode_one / decode_one,
## index `index`). Returns whether the client took it.
static func _wire_edit(host_w: GameWorld, client_w: GameWorld, e: EditLog.WorldEdit, index: int) -> bool:
	host_w.apply_edit(e)
	var got: Array = EditLog.decode_one(EditLog.encode_one(e, index, Config.MAP_SURFACE))
	var ge: EditLog.WorldEdit = got[1]
	return ge != null and client_w.apply_edit(ge)


## M8b: see the header ("shop_net").
func _check_shop_net() -> void:
	world.visible = false
	var host_w: GameWorld = _surface_world()
	var client_w: GameWorld = _surface_world(false)
	var bare_w: GameWorld = _surface_world()
	var d: WorldData = host_w.data
	d.shop = Shop.new()
	for e: EditLog.WorldEdit in Merchant.settle_edits(d):
		host_w.apply_edit(e)
	var inv: Inventory = Inventory.new()
	inv.add(ItemDB.MONEY, 120)
	inv.add(&"stone_a", 12)
	inv.add(&"wild_buff", 3)
	var first: Shop.Deal = d.shop.buy(inv, 2)
	var old_tile: Vector2i = Merchant.tile_of(d)
	_load_surface_snapshot(host_w, client_w)
	if client_w.data == null:
		_fail("shop_net", "no client world")
		return
	var snap_ok: bool = first.ok() and client_w.data.shop != null and client_w.data.shop.left_at(2) == 1 \
		and Merchant.tile_of(client_w.data) == old_tile
	var second: Shop.Deal = d.shop.buy(inv, 2)
	var sent: int = 0
	var wired: int = 0
	var edits: Array[EditLog.WorldEdit] = [EditLog.WorldEdit.shop_stock(2, second.left)]
	edits.append_array(AltarMove.pickup_edits(d))
	for e1: EditLog.WorldEdit in edits:
		if _wire_edit(host_w, client_w, e1, sent):
			wired += 1
		sent += 1
	var placed: Array[EditLog.WorldEdit] = AltarMove.place_edits(Rect2i(Vector2i(49, 45), Config.ALTAR_FOOTPRINT))
	for e2: EditLog.WorldEdit in placed:
		if _wire_edit(host_w, client_w, e2, sent):
			wired += 1
		sent += 1
	for e3: EditLog.WorldEdit in Merchant.settle_edits(d):
		if _wire_edit(host_w, client_w, e3, sent):
			wired += 1
		sent += 1
	var new_tile: Vector2i = Merchant.tile_of(d)
	var same_data: bool = client_w.data.content_hash() == d.content_hash()
	var fx: Dictionary[String, int] = client_w.fixtures.verify()
	var moved_ok: bool = new_tile != old_tile and Merchant.tile_of(client_w.data) == new_tile \
		and client_w.fixtures.merchant_at(new_tile) != null and client_w.fixtures.merchant_at(old_tile) == null \
		and fx.get("mismatches", -1) == 0 and fx.get("merchants", -1) == 1
	# Breathing animates by time and the worlds are captured one after the other: every merchant held on frame 0.
	for w0: GameWorld in [host_w, client_w]:
		var mv: MerchantView = w0.fixtures.merchant_at(new_tile)
		if mv != null:
			mv.animate = false
			mv.frame = 0
	var host_vs_client: int = 0
	var drawn: int = 0
	var shots: Array[Image] = []
	for spot: Vector2i in [new_tile * Config.TILE, old_tile * Config.TILE]:
		var imgs: Array[Image] = []
		for w: GameWorld in [host_w, client_w, bare_w]:
			for o: GameWorld in [host_w, client_w, bare_w]:
				o.visible = o == w
			w.camera.make_current()
			_cave_look_at(w, spot)
			imgs.append(await _capture())
		host_vs_client += count_diff(imgs[0], imgs[1])
		if spot == new_tile * Config.TILE:
			drawn = count_diff(imgs[1], imgs[2])
		shots.append_array(imgs)
	# The panels: the host's and the client's (its world's shop, the inventory an inventory message brought), over one world.
	for o2: GameWorld in [host_w, client_w, bare_w]:
		o2.visible = o2 == host_w
	host_w.camera.make_current()
	_cave_look_at(host_w, new_tile * Config.TILE)
	var msg: NetProtocol.InventoryState = NetProtocol.decode_inventory(NetProtocol.encode_inventory(inv, 0))
	var cinv: Inventory = Inventory.new()
	if msg.ok:
		SessionClient.take_inventory(cinv, msg, msg.selected)
	var no_panel: Image = await _capture()
	var panels: Array[Image] = []
	for side: Array in [[d.shop, inv], [client_w.data.shop, cinv]]:
		var hud: Hud = Hud.new()
		root.add_child(hud)
		var sh: Shop = side[0]
		var pinv: Inventory = side[1]
		hud.bind(pinv)
		hud.set_open(true)
		hud.shop.open_for(sh, pinv, new_tile, Config.MAP_SURFACE)
		hud.shop.queue_redraw()
		panels.append(await _capture())
		root.remove_child(hud)
		hud.free()
	var panel_diff: int = count_diff(panels[0], panels[1])
	var panel_drawn: int = count_diff(panels[1], no_panel)
	var holy_veiled: bool = client_w.data.shop.left_at(2) == 0
	if host_vs_client > 0 or panel_diff > 0 or save_all:
		for i: int in shots.size():
			_save(shots[i], "shop_net_%d.png" % i)
		_save(panels[0], "shop_net_panel_host.png")
		_save(panels[1], "shop_net_panel_client.png")
	var line: String = "snapshot %s, %d edits through the wire (%d taken), same data %s, merchant %s -> %s moved %s, fixtures %s, host vs client %d, drawn %d, panels differ %d (panel drawn %d px), holy water sold out %s" % [
		str(snap_ok), sent, wired, str(same_data), old_tile, new_tile, str(moved_ok), fx, host_vs_client, drawn, panel_diff,
		panel_drawn, str(holy_veiled)]
	if snap_ok and wired == sent and same_data and moved_ok and host_vs_client == 0 and drawn > 300 and panel_diff == 0 \
			and panel_drawn > 3000 and holy_veiled and msg.ok:
		print("EVENSONG_RENDER shop_net ok %s" % line)
	else:
		_fail("shop_net", line)
	for w2: GameWorld in [host_w, client_w, bare_w]:
		root.remove_child(w2)
		w2.free()
	world.visible = true
	world.camera.make_current()


## M9a: the HUD's skill row for an archer (written out here: the row 6 px right of the hotbar, slots 18 px 2 apart; in a slot the
## two 1 px frames (ash black, the base frame; 2-3: the same while refused, see below), the 12 px icon at (3, 3) from its character map (M9b: 2 = the
## fan shot's, R = the arrow rain's, both built now), the key's 3x5
## glyph (1 2 3 / R) with its ash-black shadow one px down-right, bottom-right at (15, 15); the choice slot filled ash black under
## its lock; a cooling slot's sweep line (faith gold) on the last veiled row of the 14 x 14 inside at (2, 2), the icon pixels under
## the translucent veil darker than the icon; the resource bar's frame ring 6..3 px above the slots, its fill (buff amber) for 50
## of 100 and the ivory tick at the archer's signature minimum (30)); 2-3 (R73, in place of M9a's rust frame): a refused key draws its
## reason in pale rust (e57f61) inside the 14 rows over the bar's frame (the 12 px line and its rim) and changes no other pixel; then the herbalist's herb pips (healing red, one per herb)
## and, with skills off (a session until M9c), nothing drawn there at all. Playtest 12-11 (night-12): the archer holds no bow, so slot 2's
## icon is dim (its bright pixels darker than the icon's); with the bow in hand they are the icon's.
func _check_skills_hud() -> void:
	world.lighting.set_evening(false)
	_look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var hud: Hud = Hud.new()
	root.add_child(hud)
	var p: Player = Player.new()
	p.setup(world.data, "archer", Vector2(400, 400))
	p.skills_on = true
	hud.bind(p.inventory)
	hud.bind_player(p)
	# Slot 1 (the piercing arrow) half cooled (7 of 14 rows veiled), slot 2 the fan shot (M9b), slot 3 locked, slot R (the arrow
	# rain, M9b) refused (2-3: its frame stays, the line comes with the signal below); focus 50.
	var full: int = Skills.cooldown_ticks(Skills.PIERCING_ARROW)
	p.skills.start_cooldown(Skills.Slot.IDENTITY, full / 2)
	p.skills.refuse(Skills.Slot.SIGNATURE, Skills.WHY_RESOURCE)
	p.skills.resource = 50
	hud.canvas.queue_redraw()
	var got: Image = await _capture()
	var view: Vector2i = Config.VIEW_SIZE
	var hotbar_left: int = (view.x - (8 * 18 + 7 * 2)) / 2
	var top: int = view.y - 4 - 18
	var x0: int = hotbar_left + 7 * 20 + 18 + 6
	var dark: Color = Color8(0x1a, 0x17, 0x14)
	var base: Color = Color8(0x4a, 0x42, 0x3a)
	var gold: Color = Color8(0xf4, 0xc9, 0x5d)
	var ivory: Color = Color8(0xef, 0xe3, 0xc6)
	var amber: Color = Color8(0xe0, 0x86, 0x1a)
	var glyphs: Array[Array] = [
		["010", "110", "010", "010", "111"], ["111", "001", "111", "100", "111"], ["111", "001", "011", "001", "111"],
		["110", "101", "110", "101", "101"],
	]
	var maps: Array[Array] = [SkillIcons.MAPS[&"piercing_arrow"], SkillIcons.MAPS[&"fan_shot"], SkillIcons.LOCK_MAP,
		SkillIcons.MAPS[&"arrow_rain"]]
	var want: Dictionary[Vector2i, Color] = {}
	var veiled: Array[Vector2i] = []
	var fan_px: Dictionary[Vector2i, Color] = {}  # playtest 12-11: slot 2's icon, dim without the bow
	var veil_rows: int = 7
	for slot: int in 4:
		var o: Vector2i = Vector2i(x0 + slot * 20, top)
		if slot == 2:
			for y: int in range(2, 16):
				for x: int in range(2, 16):
					want[o + Vector2i(x, y)] = dark
		_frame_pixels(want, Rect2i(o, Vector2i(18, 18)), dark)
		_frame_pixels(want, Rect2i(o + Vector2i(1, 1), Vector2i(16, 16)), base)
		var rows: Array = maps[slot]
		for my: int in 12:
			var line: String = rows[my]
			for mx: int in 12:
				if ItemIcons.PALETTE.has(line[mx]):
					var q: Vector2i = o + Vector2i(3 + mx, 3 + my)
					if slot == 0 and my + 3 < 2 + veil_rows:
						veiled.append(q)
					elif slot == 1:
						fan_px[q] = ItemIcons.PALETTE[line[mx]]
					else:
						want[q] = ItemIcons.PALETTE[line[mx]]
		if slot == 0:
			for x2: int in range(2, 16):
				var sq: Vector2i = o + Vector2i(x2, 2 + veil_rows - 1)
				want[sq] = gold
				veiled.erase(sq)
		var g: Array = glyphs[slot]
		for pass_i: int in 2:
			for gy: int in 5:
				var gl: String = g[gy]
				for gx: int in 3:
					if gl[gx] == "1":
						var gp: Vector2i = o + Vector2i(13 + gx, 11 + gy) + (Vector2i.ONE if pass_i == 0 else Vector2i.ZERO)
						want[gp] = dark if pass_i == 0 else ivory
						veiled.erase(gp)
						fan_px.erase(gp)
	# The resource bar: the ring of its frame, the fill for 50 of 100 (38 of 76 px) and the ivory tick at 30 (x 22).
	var bar_at: Vector2i = Vector2i(x0 + 1, top - 5)
	var bar_px: int = 0
	for x3: int in range(x0, x0 + 78):
		want[Vector2i(x3, top - 6)] = dark
		want[Vector2i(x3, top - 3)] = dark
	for y3: int in [top - 5, top - 4]:
		want[Vector2i(x0, y3)] = dark
		want[Vector2i(x0 + 77, y3)] = dark
		for x4: int in 38:
			want[bar_at + Vector2i(x4, y3 - bar_at.y)] = amber
			bar_px += 1
		want[Vector2i(bar_at.x + 22, y3)] = ivory
	var bad: int = _count_wrong(got, want)
	var veil_not_darker: int = 0
	var o0: Vector2i = Vector2i(x0, top)
	var arrow: Array = SkillIcons.MAPS[&"piercing_arrow"]
	var veil_bright: int = 0
	for q2: Vector2i in veiled:
		var arrow_row: String = arrow[q2.y - o0.y - 3]
		var src: Color = ItemIcons.PALETTE[arrow_row[q2.x - o0.x - 3]]
		if _brightness(src) <= _brightness(dark) + 0.01:
			continue  # the outline is the veil's own colour: nothing to darken
		veil_bright += 1
		if _brightness(got.get_pixelv(q2)) >= _brightness(src):
			veil_not_darker += 1
	# 2-3: the refused key's reason over the row (Player.skill_refused, as a refused press sends it).
	p.skill_refused.emit(Skills.Slot.SIGNATURE, &"arrow_rain", Skills.WHY_RESOURCE)
	var got_line: Image = await _capture()
	var line_px: int = 0
	var line_stray: int = 0
	var line_box: Rect2i = Rect2i(x0, top - 6 - 14, 78, 14)
	for ly: int in got.get_height():
		for lx: int in got.get_width():
			var lc: Color = got_line.get_pixel(lx, ly)
			if lc.to_rgba32() == got.get_pixel(lx, ly).to_rgba32():
				continue
			if not line_box.has_point(Vector2i(lx, ly)):
				line_stray += 1
			elif absi(lc.r8 - 0xe5) <= 1 and absi(lc.g8 - 0x7f) <= 1 and absi(lc.b8 - 0x61) <= 1:
				line_px += 1  # (0.9, 0.5, 0.38): halves of a step, a GPU may round either way
	if bad > 0 or veil_not_darker > 0 or line_px < 40 or line_stray > 0 or save_all:
		_save(got, "skills_hud_got.png")
		_save(got_line, "skills_hud_refused_got.png")
	# Playtest 12-11: slot 2 dim without the bow (every bright icon pixel darker), as drawn with the bow in hand.
	var dim_bright: int = 0
	var dim_not_darker: int = 0
	for q3: Vector2i in fan_px:
		if _brightness(fan_px[q3]) <= _brightness(dark) + 0.01:
			continue
		dim_bright += 1
		if _brightness(got.get_pixelv(q3)) >= _brightness(fan_px[q3]):
			dim_not_darker += 1
	Main.give_start_weapon(p)
	p.inventory.select(Config.START_WEAPON_SLOT)
	hud.canvas.queue_redraw()
	var got_bow: Image = await _capture()
	var bad_bow: int = _count_wrong(got_bow, fan_px)
	if dim_not_darker > 0 or bad_bow > 0 or save_all:
		_save(got_bow, "skills_hud_bow_got.png")
	# The herbalist: five healing herbs = five lit pips of twelve (5 x 2, 1 px apart).
	var herb: Player = Player.new()
	herb.setup(world.data, "herbalist", Vector2(400, 400))
	herb.skills_on = true
	herb.inventory.add(Config.HERBALIST_MATERIAL_ITEM, 5)
	hud.bind(herb.inventory)
	hud.bind_player(herb)
	var got2: Image = await _capture()
	var pips: Dictionary[Vector2i, Color] = {}
	var red: Color = Color8(0xb8, 0x2e, 0x24)
	for i: int in 5:
		for py: int in 2:
			for px: int in 5:
				pips[bar_at + Vector2i(i * 6 + px, py)] = red
	for x5: int in range(x0, x0 + 78):
		pips[Vector2i(x5, top - 6)] = dark
		pips[Vector2i(x5, top - 3)] = dark
	var bad2: int = _count_wrong(got2, pips)
	var lit_beyond: int = 0
	for i2: int in range(5, 12):
		if got2.get_pixelv(bar_at + Vector2i(i2 * 6, 0)).to_rgba32() == red.to_rgba32():
			lit_beyond += 1
	if bad2 > 0 or lit_beyond > 0 or save_all:
		_save(got2, "skills_hud_herbs_got.png")
	# Skills off: the row's place is the background.
	herb.skills_on = false
	hud.canvas.queue_redraw()
	var got3: Image = await _capture()
	var off_diff: int = 0
	for y6: int in range(top - 6, top + 18):
		for x6: int in range(x0, x0 + 78):
			if got3.get_pixel(x6, y6).to_rgba32() != bg.get_pixel(x6, y6).to_rgba32():
				off_diff += 1
	root.remove_child(hud)
	hud.free()
	p.free()
	herb.free()
	var line2: String = "pixels=%d bar_fill=%d veiled=%d (bright %d) veil_not_darker=%d mismatches=%d refusal_line=%d (stray %d) herb_pixels=%d herb_mismatches=%d lit_beyond=%d off_diff=%d dim=%d (not darker %d) bow_pixels=%d bow_mismatches=%d" % [
		want.size(), bar_px, veiled.size(), veil_bright, veil_not_darker, bad, line_px, line_stray, pips.size(), bad2, lit_beyond, off_diff,
		dim_bright, dim_not_darker, fan_px.size(), bad_bow]
	if bad == 0 and veil_not_darker == 0 and veil_bright >= 5 and bar_px == 76 and line_px >= 40 and line_stray == 0 and bad2 == 0 and lit_beyond == 0 and off_diff == 0 \
			and dim_bright >= 5 and dim_not_darker == 0 and fan_px.size() > 20 and bad_bow == 0:
		print("EVENSONG_RENDER skills_hud ok %s" % line2)
	else:
		_fail("skills_hud", line2)


## M9a: the skills' drawn effects, evening off then on: a taunt burst's ring (its frame-1 picture, CombatView.burst_image, written
## out here as the dots on the ring: 2x2, faith gold with a dark corner at (1, 1)) centred on its feet and the ally ring under an
## ally's feet (AllyMark's map, centred one px above the feet), both unshaded: the same pixels with the evening on.
func _check_skills_fx() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var a: Arena = Arena.new()
	a.setup(world.data, 1)
	a.spawning = false
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(a, world.entities)
	var burst_feet: Vector2 = Vector2(origin + Vector2i(150, 140))
	var b: Arena.Burst = a.add_burst(Arena.BurstKind.TAUNT, burst_feet, 32.0)
	b.age = 6  # frame 1 of 3 over 18 ticks
	view.sync([] as Array[Player])
	var mark: AllyMark = AllyMark.new()
	world.add_child(mark)
	world.move_child(mark, world.entities.get_index())
	var ghost: Player = Player.new()
	ghost.setup(world.data, "cleric", Vector2(origin + Vector2i(330, 150)))
	mark.show_for(ghost)
	var got: Image = await _capture()
	world.lighting.set_evening(true)
	var eve: Image = await _capture()
	world.lighting.set_evening(false)
	var want: Dictionary[Vector2i, Color] = {}
	# The ring of frame 1: radius 32 * 2 / 3, one dot per 6 px of its circumference (at least 8), turned half a dot.
	var r: float = 32.0 * 2.0 / 3.0
	var dots: int = maxi(8, ceili(TAU * r / 6.0))
	var gold: Color = Color8(0xf4, 0xc9, 0x5d)
	var corner: Color = Color8(0x9c, 0x6a, 0x1f)
	var c: Vector2i = Vector2i(burst_feet) - origin
	for k: int in dots:
		var ang: float = TAU * (k + 0.5) / dots
		var dp: Vector2i = c + Vector2i(roundi(r * cos(ang)), roundi(r * sin(ang)))
		for dy: int in 2:
			for dx: int in 2:
				want[dp + Vector2i(dx, dy)] = corner if dx == 1 and dy == 1 else gold
	var ring_feet: Vector2i = Vector2i(ghost.position) - origin
	for my: int in AllyMark.MAP.size():
		var line: String = AllyMark.MAP[my]
		for mx: int in line.length():
			if line[mx] == "g":
				want[ring_feet + Vector2i(mx - 7, my - 3)] = gold
	var bad: int = _count_wrong(got, want)
	var bad_eve: int = _count_wrong(eve, want)
	var others: int = 0
	for y: int in got.get_height():
		for x: int in got.get_width():
			var q: Vector2i = Vector2i(x, y)
			if not want.has(q) and got.get_pixelv(q).to_rgba32() != bg.get_pixelv(q).to_rgba32():
				others += 1
	if bad > 0 or bad_eve > 0 or others > 0 or save_all:
		_save(got, "skills_fx_got.png")
	view.clear()
	root.remove_child(view)
	view.free()
	world.remove_child(mark)
	mark.free()
	ghost.free()
	var line2: String = "pixels=%d dots=%d mismatches=%d evening_mismatches=%d other_changed=%d" % [want.size(), dots, bad, bad_eve,
		others]
	if bad == 0 and bad_eve == 0 and others == 0 and want.size() > 60:
		print("EVENSONG_RENDER skills_fx ok %s" % line2)
	else:
		_fail("skills_fx", line2)


## M9b: the weapon skills' and signatures' drawn effects, evening off then on (each rule written out here, not read from
## CombatView): a rockfall strike's warning (frame 3 of 4, 50 ticks into 60: its outer ring of 1 px rust dots one per 4 px of the
## circumference at the radius 28, its inner ring of ash-black dots at 3/4 of it, a 3x3 rust plus in the middle) under its seven
## falling rocks (4x4 map, golden-angle spots within 0.8 of the radius, each map's bottom middle on its spot, 30 px up with 10
## ticks left), a healing mist (frame 1: its edge of 1 px healing-red dots one per 4 px at the radius 32, nine puffs (5x5 map, an
## ivory heart; later over earlier) at golden-angle spots within 0.8 of the radius turned a sixteenth of a turn), the sweep's arc (frame 1 of 3: 2x2
## iron-light dots with an iron corner on the ring at 2/3 of 26, one per 6 px of the whole ring, only those within 120 degrees
## of the aim east), the blessing's ring (frame 2: 2x2 ivory dots with a gold corner on the radius 40, one per 6 px, turned a dot);
## nothing else changed and the same pixels in the evening (unshaded).
func _check_skills_fx2() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var a: Arena = Arena.new()
	a.setup(world.data, 1)
	a.spawning = false
	var view: CombatView = CombatView.new()
	root.add_child(view)
	view.setup(a, world.entities)
	var strike_at: Vector2i = Vector2i(90, 150)
	var mist_at: Vector2i = Vector2i(210, 150)
	var arc_at: Vector2i = Vector2i(300, 140)
	var bless_at: Vector2i = Vector2i(400, 150)
	var s: Arena.Strike = a.add_strike(Arena.StrikeKind.ROCKS, Vector2(origin + strike_at), 28.0, 60, 10, 30, 0)
	s.age = 50
	var z: Arena.Zone = a.add_zone(Arena.ZoneKind.MIST, Vector2(origin + mist_at), 32.0, 300, 30, 4, 0)
	z.age = 8
	var zb: Arena.Zone = a.add_zone(Arena.ZoneKind.BLESSING, Vector2(origin + bless_at), 40.0, 300, 30, 5, 0)
	zb.age = 16
	var b: Arena.Burst = a.add_burst(Arena.BurstKind.SWEEP, Vector2(origin + arc_at), 26.0, 0)
	b.aim = 0
	b.arc_deg = 240.0
	b.age = 6
	view.sync([] as Array[Player])
	var got: Image = await _capture()
	world.lighting.set_evening(true)
	var eve: Image = await _capture()
	world.lighting.set_evening(false)
	var want: Dictionary[Vector2i, Color] = {}
	var rust: Color = Color8(0xb8, 0x43, 0x2f)
	var ash: Color = Color8(0x1a, 0x17, 0x14)
	var red: Color = Color8(0xb8, 0x2e, 0x24)
	var ivory: Color = Color8(0xef, 0xe3, 0xc6)
	var gold: Color = Color8(0xf4, 0xc9, 0x5d)
	var iron: Color = Color8(0xa3, 0x9d, 0x92)
	var iron_light: Color = Color8(0xd2, 0xcb, 0xb8)
	# The strike's warning ring (the ground layer), then the rocks over it (with the entities).
	for ring: Array in [[28.0, rust], [21.0, ash]]:
		var rr: float = ring[0]
		var rc: Color = ring[1]
		var n: int = maxi(8, ceili(TAU * rr / 4.0))
		for k: int in n:
			var ang: float = TAU * k / n
			want[strike_at + Vector2i(roundi(rr * cos(ang)), roundi(rr * sin(ang)))] = rc
	for o: Vector2i in [Vector2i.ZERO, Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		want[strike_at + o] = rust
	var rock: Array = [".kk.", "kmhk", "kmmk", ".kk."]
	var rock_colours: Dictionary[String, Color] = {"k": ash, "m": iron, "h": iron_light}
	for k2: int in 7:
		var rr2: float = 28.0 * 0.8 * sqrt((k2 + 0.5) / 7.0)
		var a2: float = k2 * 2.399963
		var spot: Vector2i = Vector2i(roundi(rr2 * cos(a2)), roundi(rr2 * sin(a2)))
		for y: int in 4:
			var line: String = rock[y]
			for x: int in 4:
				if rock_colours.has(line[x]):
					want[strike_at + spot - Vector2i(2, 3) + Vector2i(x, y) - Vector2i(0, 30)] = rock_colours[line[x]]
	# The mist: its edge, then its puffs.
	var me: int = maxi(8, ceili(TAU * 32.0 / 4.0))
	for k3: int in me:
		var a3: float = TAU * k3 / me
		want[mist_at + Vector2i(roundi(32.0 * cos(a3)), roundi(32.0 * sin(a3)))] = red
	var puff: Array = [".rrr.", "rrsrr", "rsssr", "rrsrr", ".rrr."]
	for k4: int in 9:
		var rr4: float = 32.0 * 0.8 * sqrt((k4 + 0.5) / 9.0)
		var a4: float = k4 * 2.399963 + 1 * TAU / 16.0
		var spot4: Vector2i = Vector2i(roundi(rr4 * cos(a4)), roundi(rr4 * sin(a4)))
		for y4: int in 5:
			var line4: String = puff[y4]
			for x4: int in 5:
				if line4[x4] == "r":
					want[mist_at + spot4 + Vector2i(x4 - 2, y4 - 2)] = red
				elif line4[x4] == "s":
					want[mist_at + spot4 + Vector2i(x4 - 2, y4 - 2)] = ivory
	# The sweep's arc (frame 1: the ring at 2/3 of 26, dots within 120 degrees of east).
	var ra: float = 26.0 * 2.0 / 3.0
	var na: int = maxi(8, ceili(TAU * ra / 6.0))
	for k5: int in na:
		var a5: float = TAU * (k5 + 0.5) / na
		if absf(Vector2.RIGHT.angle_to(Vector2.from_angle(a5))) > deg_to_rad(120.0) + 0.0001:
			continue
		var dp: Vector2i = arc_at + Vector2i(roundi(ra * cos(a5)), roundi(ra * sin(a5)))
		for dy: int in 2:
			for dx: int in 2:
				want[dp + Vector2i(dx, dy)] = iron if dx == 1 and dy == 1 else iron_light
	# The blessing's ring (frame 2: turned a whole dot).
	var nb: int = maxi(8, ceili(TAU * 40.0 / 6.0))
	for k6: int in nb:
		var a6: float = TAU * (k6 + 1.0) / nb
		var bp: Vector2i = bless_at + Vector2i(roundi(40.0 * cos(a6)), roundi(40.0 * sin(a6)))
		for dy2: int in 2:
			for dx2: int in 2:
				want[bp + Vector2i(dx2, dy2)] = gold if dx2 == 1 and dy2 == 1 else ivory
	var bad: int = _count_wrong(got, want)
	var bad_eve: int = _count_wrong(eve, want)
	var others: int = 0
	for y7: int in got.get_height():
		for x7: int in got.get_width():
			var q: Vector2i = Vector2i(x7, y7)
			if not want.has(q) and got.get_pixelv(q).to_rgba32() != bg.get_pixelv(q).to_rgba32():
				others += 1
	if bad > 0 or bad_eve > 0 or others > 0 or save_all:
		_save(got, "skills_fx2_got.png")
	var ground_ok: bool = view.ground != null and view.ground.get_index() < world.entities.get_index()
	view.clear()
	root.remove_child(view)
	view.free()
	var line2: String = "pixels=%d mismatches=%d evening_mismatches=%d other_changed=%d ground_layer=%s" % [want.size(), bad, bad_eve,
		others, str(ground_ok)]
	if bad == 0 and bad_eve == 0 and others == 0 and want.size() > 400 and ground_ok:
		print("EVENSONG_RENDER skills_fx2 ok %s" % line2)
	else:
		_fail("skills_fx2", line2)


## M10a: the altar's lamps during a prayer (rules written out here: each lamp's box from Config.PRAYER_LAMP_BOX round its flame,
## Config.PRAYER_LAMP_FLAMES, the pictures read from the PNG files): evening off, the altar's own picture first; then the lamps lit,
## lit, out (soot), lit, being answered (ember), unlit, unlit, lit, unlit: every lamp not lit shows its box of the unlit PNG, the
## ember and the soot their pixels, nothing else changed; evening on, the lit lamps' flame pixels (the bright ones that differ from
## the unlit PNG, Config.FLAME_MIN_LUMA), the ember and the soot keep their colours (unshaded); the altar's own picture again after.
func _check_prayer_lamps() -> void:
	world.lighting.set_evening(false)
	var altar: Altar = world.altar
	var origin: Vector2i = _look_at(Vector2i(world.data.altar_center_px().round()))
	var bg: Image = await _capture()
	var lit_look: int = Altar.Look.LIT
	var looks: PackedInt32Array = PackedInt32Array([lit_look, lit_look, Altar.Look.SOOT, lit_look, Altar.Look.EMBER,
		Altar.Look.UNLIT, Altar.Look.GUTTER, lit_look, Altar.Look.UNLIT])
	altar.show_lamps(looks)
	var got: Image = await _capture()
	world.lighting.set_evening(true)
	var eve: Image = await _capture()
	world.lighting.set_evening(false)
	altar.show_lamps(PackedInt32Array())
	var after: Image = await _capture()
	var unlit: Image = Image.load_from_file(ProjectSettings.globalize_path("res://art/env/altar_v04_unlit.png"))
	var lit: Image = Image.load_from_file(ProjectSettings.globalize_path("res://art/env/altar_v04.png"))
	unlit.convert(Image.FORMAT_RGBA8)
	lit.convert(Image.FORMAT_RGBA8)
	var art: Vector2i = altar.art_origin() - origin
	var ember: Color = Color8(0xdf, 0x90, 0x3f)
	var soot: Color = Color8(0x1a, 0x17, 0x14)
	var want: Dictionary[Vector2i, Color] = {}
	var keep: Dictionary[Vector2i, Color] = {}  # unshaded pixels: the same with the evening on
	# The lamps' flames (measured from the art, written out here: rows y 8, 18, 28 and columns x 10, 23, 36) and the box round each.
	var spots: Array[Vector2i] = [Vector2i(10, 8), Vector2i(23, 8), Vector2i(36, 8), Vector2i(10, 18), Vector2i(23, 18),
		Vector2i(36, 18), Vector2i(10, 28), Vector2i(23, 28), Vector2i(36, 28)]
	for i: int in looks.size():
		var f: Vector2i = spots[i]
		var box: Rect2i = Rect2i(f + Vector2i(-4, -1), Vector2i(9, 7))
		if looks[i] != lit_look:
			for y: int in range(box.position.y, box.end.y):
				for x: int in range(box.position.x, box.end.x):
					want[art + Vector2i(x, y)] = unlit.get_pixel(x, y)
		else:
			for y2: int in 5:
				for x2: int in 2:
					var lc: Color = lit.get_pixel(f.x + x2, f.y + y2)
					var luma: float = 0.299 * lc.r8 + 0.587 * lc.g8 + 0.114 * lc.b8
					if lc != unlit.get_pixel(f.x + x2, f.y + y2) and luma >= Config.FLAME_MIN_LUMA:
						keep[art + f + Vector2i(x2, y2)] = lc
		if looks[i] == Altar.Look.EMBER:
			for q: Vector2i in [Vector2i(0, 3), Vector2i(1, 3), Vector2i(0, 4), Vector2i(1, 4)]:
				want[art + f + q] = ember
				keep[art + f + q] = ember
		if looks[i] == Altar.Look.SOOT:
			for q2: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				want[art + f + q2] = soot
				keep[art + f + q2] = soot
		if looks[i] == Altar.Look.GUTTER:
			# The guttering flame: copper base (row 4) under rust tips ((1, 2), (0, 3), (1, 3)).
			for q3: Vector2i in [Vector2i(0, 4), Vector2i(1, 4), Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3)]:
				var gc: Color = Color8(0xc0, 0x6a, 0x2e) if q3.y == 4 else Color8(0xc4, 0x42, 0x1c)
				want[art + f + q3] = gc
				keep[art + f + q3] = gc
	var bad: int = _count_wrong(got, want)
	var others: int = 0
	var changed: int = 0
	for y3: int in got.get_height():
		for x3: int in got.get_width():
			var p: Vector2i = Vector2i(x3, y3)
			var differs: bool = got.get_pixelv(p).to_rgba32() != bg.get_pixelv(p).to_rgba32()
			if differs:
				changed += 1
			if not want.has(p) and differs:
				others += 1
	var eve_bad: int = _count_wrong(eve, keep)
	var back: int = 0
	for y4: int in after.get_height():
		for x4: int in after.get_width():
			if after.get_pixel(x4, y4).to_rgba32() != bg.get_pixel(x4, y4).to_rgba32():
				back += 1
	if bad > 0 or others > 0 or eve_bad > 0 or back > 0 or save_all:
		_save(got, "prayer_lamps_got.png")
		_save(eve, "prayer_lamps_eve.png")
	var line: String = "pixels=%d changed=%d mismatches=%d other_changed=%d unshaded=%d evening_mismatches=%d own_picture_after=%d" % [
		want.size(), changed, bad, others, keep.size(), eve_bad, back]
	if bad == 0 and others == 0 and eve_bad == 0 and back == 0 and changed > 60 and keep.size() >= 4 * 9 + 4:
		print("EVENSONG_RENDER prayer_lamps ok %s" % line)
	else:
		_fail("prayer_lamps", line)


## M10a: the prayer's other pictures (rules written out here): evening off, the prayer circle (a dashed faith-gold ring on the radius
## between ash-dark lines one px inside and outside, 24 of every 32 of 512 steps, shifted a step), over four players (figures hidden,
## no effect marks: just above the head) the turn's arrow
## (right), the joined spark, the left spark (iron) and the meditation's spark and bar (4 of 7 lit), the zeal mark over a fifth
## and, on the HUD bound to it, the turn prompt (the arrow 3x at the top centre, the window bar's frame and its lit part: 20 of 40
## for 45 ticks left), the zeal icon with its time bar and (M10-fix) the lamps' grid above the prompt (nine squares 7 px, 1 px
## apart: a frame, base brown or the answered lamp's gold, round an ash inside holding the lamp's picture: lit, not yet, the ember,
## out, guttering; playtest 12-11: on an ash plate in a dim ivory frame, 4 px down) and the turn's words under the bar (their ink in
## their box); nothing else changed (the HUD's bars as they were); evening on, the same.
func _check_prayer_marks() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var players: Array[Player] = []
	var spots: Array[Vector2i] = [Vector2i(250, 160), Vector2i(290, 160), Vector2i(330, 160), Vector2i(370, 160), Vector2i(410, 160)]
	for s: Vector2i in spots:
		var p: Player = Player.new()
		p.local_input = false
		world.entities.add_child(p)
		p.setup(world.data, "archer", Vector2(origin + s))
		p.character.visible = false
		players.append(p)
	var hud: Hud = Hud.new()
	root.add_child(hud)
	hud.bind_player(players[4])
	var view: PrayerView = PrayerView.new()
	world.add_child(view)
	world.move_child(view, world.entities.get_index())
	var bg: Image = await _capture()
	var centre: Vector2 = Vector2(origin + Vector2i(110, 150))
	view.show_circle(true, centre, 1)
	players[0].prayer_mark.show_mark(PrayerMark.Kind.TURN, Prayer.Dir.RIGHT)
	players[1].prayer_mark.show_mark(PrayerMark.Kind.JOINED)
	players[2].prayer_mark.show_mark(PrayerMark.Kind.LEFT)
	players[3].prayer_mark.show_mark(PrayerMark.Kind.MEDITATE, -1, 4)
	players[4].skills.add_zeal(21, Config.PRAYER_ZEAL_TICKS / 2)
	players[4].effect_marks.show_kinds([EffectMarks.Kind.ZEAL] as Array[int])
	hud.show_prayer_prompt(Prayer.Dir.DOWN, 45)
	var lamp_looks: PackedInt32Array = [Altar.Look.LIT, Altar.Look.UNLIT, Altar.Look.EMBER, Altar.Look.SOOT, Altar.Look.GUTTER,
		Altar.Look.LIT, Altar.Look.LIT, Altar.Look.UNLIT, Altar.Look.SOOT]
	hud.show_prayer_lamps(lamp_looks)
	var got: Image = await _capture()
	world.lighting.set_evening(true)
	var eve: Image = await _capture()
	world.lighting.set_evening(false)
	var want: Dictionary[Vector2i, Color] = {}
	var gold: Color = Color8(0xf4, 0xc9, 0x5d)
	var ivory: Color = Color8(0xef, 0xe3, 0xc6)
	var ash: Color = Color8(0x1a, 0x17, 0x14)
	# The ring (shifted 1 step): 512 steps round it, 24 of every 32 drawn; ash-dark one px inside and outside the radius, then gold
	# on the radius over them.
	var dots: int = 0
	var rad: float = 64.0  # the circle's radius, written out here
	for pass_i: int in 2:
		for k: int in 512:
			if posmod(k + 1, 32) >= 24:
				continue
			var ang: float = TAU * k / 512
			var dv: Vector2 = Vector2(cos(ang), sin(ang))
			if pass_i == 0:
				want[Vector2i((centre + dv * (rad - 1.0)).round()) - origin] = ash
				want[Vector2i((centre + dv * (rad + 1.0)).round()) - origin] = ash
			else:
				want[Vector2i((centre + dv * rad).round()) - origin] = gold
				dots += 1
	var feet: Array[Vector2i] = []
	for p2: Player in players:
		feet.append(Vector2i(p2.sim_position.round()) - origin)
	# The arrow (right) = the up map turned: right[y][x] = up[n - 1 - x][y].
	var n: int = PrayerMark.ARROW_MAP.size()
	var right: Image = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y: int in n:
		for x: int in n:
			var row: String = PrayerMark.ARROW_MAP[n - 1 - x]
			var ch: String = row[y]
			if ItemIcons.PALETTE.has(ch):
				right.set_pixel(x, y, ItemIcons.PALETTE[ch])
	_image_pixels(want, right, feet[0] + Vector2i(-4, -45))
	# The spark (5 x 5, a gold plus in an ash outline: no ring): gold, the left one iron; its top-left 43 px over the feet; the bar 45 px
	# over them.
	var ring: Image = Image.create_empty(5, 5, false, Image.FORMAT_RGBA8)
	var grey: Image = Image.create_empty(5, 5, false, Image.FORMAT_RGBA8)
	for y2: int in 5:
		var frow: String = PrayerMark.SPARK_MAP[y2]
		for x2: int in 5:
			var c: String = frow[x2]
			if ItemIcons.PALETTE.has(c):
				ring.set_pixel(x2, y2, ItemIcons.PALETTE[c])
				grey.set_pixel(x2, y2, ItemIcons.PALETTE["m" if c == "g" else c])
	_image_pixels(want, ring, feet[1] + Vector2i(-2, -43))
	_image_pixels(want, grey, feet[2] + Vector2i(-2, -43))
	_image_pixels(want, ring, feet[3] + Vector2i(-2, -43))
	for bx: int in 7:
		want[feet[3] + Vector2i(-3 + bx, -45)] = ivory if bx < 4 else ash
	_image_pixels(want, EffectMarks.image(EffectMarks.Kind.ZEAL), feet[4] + Vector2i(-3, -44))
	# The HUD: the prompt (the down arrow 3x) at the top centre, its bar's frame and lit part; the zeal icon and its bar.
	var down: Image = Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y6: int in n:
		var drow: String = PrayerMark.ARROW_MAP[n - 1 - y6]
		for x6: int in n:
			if ItemIcons.PALETTE.has(drow[x6]):
				down.set_pixel(x6, y6, ItemIcons.PALETTE[drow[x6]])
	var top: Vector2i = Vector2i((Config.VIEW_SIZE.x - n * 3) / 2, 32)  # playtest 12-11: under the grid moved down (was 26)
	for y3: int in n:
		for x3: int in n:
			var dc: Color = down.get_pixel(x3, y3)
			if dc.a8 == 255:
				for sy: int in 3:
					for sx: int in 3:
						want[top + Vector2i(x3 * 3 + sx, y3 * 3 + sy)] = dc
	var bar: Vector2i = Vector2i((Config.VIEW_SIZE.x - 40) / 2, 32 + n * 3 + 4)
	var hud_back: Dictionary[Vector2i, bool] = {}  # the bar's translucent back: not compared
	for y4: int in range(-1, 3):
		for x4: int in range(-1, 41):
			var q: Vector2i = bar + Vector2i(x4, y4)
			if y4 == -1 or y4 == 2 or x4 == -1 or x4 == 40:
				want[q] = ash
			elif x4 < 20:
				want[q] = gold
			else:
				hud_back[q] = true
	# M10-fix: the lamps' grid (written out here): 3 x 3 squares of 7 px, 1 px apart, centred, its top 4 px down (playtest 12-11; was
	# 1); a frame (base brown 4a423a; the ember's faith gold) round 5 x 5 ash with the lamp's picture (g gold, s ivory, c copper, o
	# copper dark, C copper light, u rust, m iron). Playtest 12-11: the grid on an ash plate 1 px past its squares (the gaps ash too)
	# inside a 1 px frame of dim ivory b8a88f.
	var lamp_pics: Dictionary[int, PackedStringArray] = {
		Altar.Look.LIT: PackedStringArray(["..g..", ".ggg.", ".gsg.", ".ggg.", ".ccc."]),
		Altar.Look.UNLIT: PackedStringArray([".....", ".....", ".....", ".....", ".ooo."]),
		Altar.Look.EMBER: PackedStringArray([".....", ".....", ".....", "..C..", ".ooo."]),
		Altar.Look.GUTTER: PackedStringArray([".....", ".....", "..u..", ".uCu.", ".ooo."]),
		Altar.Look.SOOT: PackedStringArray(["...m.", "..m..", "...m.", ".....", ".ooo."]),
	}
	var lamp_colours: Dictionary[String, Color] = {"g": gold, "s": ivory, "c": Color8(0xc0, 0x6a, 0x2e), "o": Color8(0x8c, 0x4a, 0x22),
		"C": Color8(0xdf, 0x90, 0x3f), "u": Color8(0xc4, 0x42, 0x1c), "m": Color8(0xa3, 0x9d, 0x92)}
	var grid_x: int = (Config.VIEW_SIZE.x - 23) / 2
	for py: int in 27:
		for px: int in 27:
			var rim: bool = px == 0 or py == 0 or px == 26 or py == 26
			want[Vector2i(grid_x - 2 + px, 2 + py)] = Color8(0xb8, 0xa8, 0x8f) if rim else ash
	for li: int in 9:
		var cell: Vector2i = Vector2i(grid_x + (li % 3) * 8, 4 + (li / 3) * 8)
		var pic: PackedStringArray = lamp_pics[lamp_looks[li]]
		for cy: int in 7:
			for cx: int in 7:
				var q2: Vector2i = cell + Vector2i(cx, cy)
				if cx == 0 or cy == 0 or cx == 6 or cy == 6:
					want[q2] = gold if lamp_looks[li] == Altar.Look.EMBER else Color8(0x4a, 0x42, 0x3a)
				else:
					var ch: String = pic[cy - 1][cx - 1]
					want[q2] = lamp_colours[ch] if lamp_colours.has(ch) else ash
	var icon: Vector2i = Hud.effect_icon_at(0)
	_image_pixels(want, EffectMarks.image(EffectMarks.Kind.ZEAL), icon)
	var zfill: int = clampi(ceili(float(Config.PRAYER_ZEAL_TICKS / 2) / Config.PRAYER_ZEAL_TICKS * 7), 1, 7)
	for zx: int in 7:
		want[icon + Vector2i(zx, 8)] = ivory if zx < zfill else ash
	# 2-3: the zeal's words right of its icon (their own box, not compared pixel by pixel).
	var words: Rect2i = Rect2i(icon + Vector2i(7 + 2, -3), Vector2i(UiText.width(hud.effect_words(hud.player, EffectMarks.Kind.ZEAL)) + 3, UiText.LINE + 3))
	var words_ink: int = _ink(got, words, UiText.INK)
	# Playtest 12-11: the turn's words under the window bar (their own box, centred, 3 px under the bar's frame; not compared pixel by pixel).
	var answer: int = UiText.width(NamesKo.prayer_answer())
	var answer_box: Rect2i = Rect2i(Vector2i(Config.VIEW_SIZE.x / 2 - answer / 2 - 2, bar.y + 2 + 1 + 3 - 2), Vector2i(answer + 4, UiText.LINE + 3))
	var answer_ink: int = _ink(got, answer_box, UiText.INK)
	var bad: int = _count_wrong(got, want)
	var bad_eve: int = _count_wrong(eve, want)
	var others: int = 0
	for y5: int in got.get_height():
		for x5: int in got.get_width():
			var pq: Vector2i = Vector2i(x5, y5)
			if not want.has(pq) and not hud_back.has(pq) and not words.has_point(pq) and not answer_box.has_point(pq) \
					and got.get_pixelv(pq).to_rgba32() != bg.get_pixelv(pq).to_rgba32():
				others += 1
	if bad > 0 or bad_eve > 0 or others > 0 or save_all:
		_save(got, "prayer_marks_got.png")
	root.remove_child(hud)
	hud.free()
	world.remove_child(view)
	view.free()
	for p3: Player in players:
		world.entities.remove_child(p3)
		p3.free()
	var line: String = "pixels=%d dots=%d mismatches=%d evening_mismatches=%d other_changed=%d words_ink=%d answer_ink=%d" % [want.size(), dots,
		bad, bad_eve, others, words_ink, answer_ink]
	if bad == 0 and bad_eve == 0 and others == 0 and want.size() > 600 and words_ink > 40 and answer_ink > 20:
		print("EVENSONG_RENDER prayer_marks ok %s" % line)
	else:
		_fail("prayer_marks", line)


## M10b: a host's prayer drawn by a client from the wire is the host's picture to the pixel. Four pray round the altar (the host's
## Prayer in session mode: answers submitted, the cleric right, the paladin wrong, the archer right 100 ticks into its turn (inside
## the lag allowance), the miner hit at turn 3 tick 100); at three moments (turn 3 tick 110: the miner's left ring, its lamp
## guttering; turn 4 tick 20: the ember, the turn's arrow over the cleric, the soot; after the end: the result's lamps and the
## zeal marks of the three, the ZEAL events) the altar's lamps, the circle and the marks are drawn from the host's prayer and then
## from a client's mirror fed the wire's events (NetPrayer: decoded, applied, its clock the host's) on the same players: no pixel
## differs. Then the HUD's sent key (a client's dim arrow, Hud.show_prayer_sent) blends its colours over the scene as written here.
func _check_prayer_net() -> void:
	world.lighting.set_evening(false)
	var centre: Vector2 = world.data.altar_center_px()
	_look_at(Vector2i(centre.round()))
	var bg: Image = await _capture()
	var pr: Prayer = Prayer.new()
	pr.setup(world.data, Config.DEFAULT_SEED)
	pr.answers_from_keys = false
	pr.lag_ticks = Config.PRAYER_ANSWER_LAG_TICKS
	pr.clock = 5000
	var classes: PackedStringArray = ["cleric", "paladin", "archer", "miner"]
	var offsets: Array[Vector2] = [Vector2(-40, 12), Vector2(40, 12), Vector2(-26, 38), Vector2(26, 38)]
	var ps: Array[Player] = []
	var s: NetSession = NetSession.new()
	var slots: Dictionary[int, int] = {}
	for i: int in 4:
		var p: Player = Player.new()
		p.local_input = false
		p.skills_on = true
		p.setup(world.data, classes[i], centre + offsets[i])
		world.entities.add_child(p)
		ps.append(p)
		var m: NetMember = NetMember.new()
		m.slot = i
		m.player = p
		m.class_id = classes[i]
		s.members[i] = m
		slots[p.get_instance_id()] = i
	s.local = s.members[2]  # the client drawing it is the archer's (no arrow over its own head)
	ps[0].skills.resource = 100
	var none: Array[HereticSim] = []
	var wire: Array[NetProtocol.PrayerEvent] = []
	for p2: Player in ps:
		pr.tap(p2, ps, none)
		Smoke._wire_prayer(pr, slots, wire)
	var view: PrayerView = PrayerView.new()
	world.add_child(view)
	world.move_child(view, world.entities.get_index())
	var np: NetPrayer = NetPrayer.new()
	np.setup(world.data)
	var at: PackedInt32Array = [20, 20, 100, 1000]  # the cleric, the paladin (wrong), the archer, the miner (never)
	var moments: Array[Array] = [[3, 110], [4, 20], [-1, 0]]
	var results: PackedStringArray = []
	var bad: int = 0
	var drawn_min: int = 1 << 30
	var applied: int = 0
	for mo: Array in moments:
		var want_turn: int = mo[0]
		var want_ticks: int = mo[1]
		var guard: int = 0
		while guard < 4000:
			var done: bool = (want_turn >= 0 and pr.turn == want_turn and pr.turn_ticks == want_ticks) \
				or (want_turn < 0 and not pr.running() and pr.last != null and pr.clock - pr.shown_until < -60)
			if done:
				break
			var owner: int = slots.get(pr.turn_owner, -1)
			if pr.current_lamp() >= 0 and owner >= 0 and pr.turn_ticks + 1 == at[owner]:
				pr.submit(pr.turn_owner, pr.number(), pr.turn, pr.directions[pr.turn] if owner != 1 else (pr.directions[pr.turn] + 2) % 4)
			pr.step(ps)
			if pr.turn == 3 and pr.turn_ticks == 100 and pr.is_member(ps[3].get_instance_id()):
				pr.on_hurt(ps[3])
			Smoke._wire_prayer(pr, slots, wire)
			guard += 1
		for i2: int in 4:
			var sk: SkillState = ps[i2].skills
			if sk.zealous() and want_turn < 0:
				wire.append(SessionHost.zeal_event(i2, sk, pr.clock))
		for p7: Player in ps:
			p7._sync_view()  # its zeal mark (the prayer gave it; nothing stepped it here)
		# The host's picture.
		Main.show_prayer_from(pr, true, world, view, ps, ps[2], null, -1, 0, -1)
		var host_img: Image = await _capture()
		var drawn: int = count_diff(host_img, bg)
		drawn_min = mini(drawn_min, drawn)
		# The client's: its mirror from the wire (only what came since), the same players with their zeal from the events.
		var zeal_kept: Array[Vector2i] = []
		for p3: Player in ps:
			zeal_kept.append(Vector2i(p3.skills.zeal_pct, p3.skills.zeal_ticks))
			p3.show_zeal(0, 0)
		var msg: NetProtocol.PrayerEvents = NetProtocol.decode_prayer(NetProtocol.encode_prayer(wire))
		np.apply(s, msg.events, 0, true)
		applied += msg.events.size()
		wire.clear()
		np.tick(s, pr.clock)
		for p4: Player in ps:
			p4.prayer_mark.show_mark(PrayerMark.Kind.NONE)
		Main.show_prayer_from(np.mirror, true, world, view, ps, ps[2], null, -1, 0, -1)
		var client_img: Image = await _capture()
		var n: int = count_diff(client_img, host_img)
		bad += n
		if n > 0 or save_all:
			_save(host_img, "prayer_net_host_%d.png" % results.size())
			_save(client_img, "prayer_net_client_%d.png" % results.size())
		results.append("%s:%d/%d" % ["end" if want_turn < 0 else "t%d+%d" % [want_turn, want_ticks], n, drawn])
		for i3: int in 4:
			ps[i3].skills.zeal_pct = zeal_kept[i3].x
			ps[i3].skills.zeal_ticks = zeal_kept[i3].y
	var lamps: String = NetPrayer.lamps_word(pr.last.lamps) if pr.last != null else "?"
	# The HUD's sent key: the down arrow drawn 3x at the prompt's place, its gold as ivory, at Hud.SENT_ALPHA over the scene.
	world.altar.show_lamps(PackedInt32Array())
	view.show_circle(false)
	for p5: Player in ps:
		p5.prayer_mark.show_mark(PrayerMark.Kind.NONE)
		p5.show_zeal(0, 0)
	var under: Image = await _capture()
	var hud: Hud = Hud.new()
	root.add_child(hud)
	hud.show_prayer_sent(Prayer.Dir.DOWN)
	hud.canvas.queue_redraw()
	var sent_img: Image = await _capture()
	var n2: int = PrayerMark.ARROW_MAP.size()
	var top: Vector2i = Vector2i((Config.VIEW_SIZE.x - n2 * 3) / 2, 32)  # playtest 12-11 (was 26)
	var sent_bad: int = 0
	var sent_px: int = 0
	var gold: Color = Color8(0xf4, 0xc9, 0x5d)
	var ivory: Color = Color8(0xef, 0xe3, 0xc6)
	for y: int in n2:
		var row: String = PrayerMark.ARROW_MAP[n2 - 1 - y]
		for x: int in n2:
			if not ItemIcons.PALETTE.has(row[x]):
				continue
			var c: Color = ItemIcons.PALETTE[row[x]]
			var base: Color = ivory if c.to_rgba32() == gold.to_rgba32() else c
			for sy: int in 3:
				for sx: int in 3:
					var q: Vector2i = top + Vector2i(x * 3 + sx, y * 3 + sy)
					var u: Color = under.get_pixelv(q)
					var want: Color = u.lerp(base, 0.6)
					var got: Color = sent_img.get_pixelv(q)
					sent_px += 1
					if absi(got.r8 - want.r8) > 2 or absi(got.g8 - want.g8) > 2 or absi(got.b8 - want.b8) > 2:
						sent_bad += 1
	var outside: int = count_diff(sent_img, under) - (n2 * 3 * n2 * 3 - _same_count(sent_img, under, top, n2 * 3))
	root.remove_child(hud)
	hud.free()
	world.remove_child(view)
	view.free()
	for p6: Player in ps:
		world.entities.remove_child(p6)
		p6.free()
	s.free()
	var line: String = "moments=%s lamps=%s events=%d mismatches=%d drawn_min=%d sent_px=%d sent_mismatches=%d other_changed=%d" % [
		",".join(results), lamps, applied, bad, drawn_min, sent_px, sent_bad, outside]
	if bad == 0 and drawn_min > 200 and lamps == "lololollo" and sent_bad == 0 and sent_px > 100 and outside == 0:
		print("EVENSONG_RENDER prayer_net ok %s" % line)
	else:
		_fail("prayer_net", line)


## The pixels of the `size` x `size` square at `top` that are the same in `a` and `b`.
static func _same_count(a: Image, b: Image, top: Vector2i, size: int) -> int:
	var n: int = 0
	for y: int in size:
		for x: int in size:
			if a.get_pixelv(top + Vector2i(x, y)) == b.get_pixelv(top + Vector2i(x, y)):
				n += 1
	return n


# --- M12c ---------------------------------------------------------------------------------------------------------------

## The pixels inside `rect` (screen px) that differ between `a` and `b`.
static func _diff_in(a: Image, b: Image, rect: Rect2i) -> int:
	var n: int = 0
	var r: Rect2i = rect.intersection(Rect2i(Vector2i.ZERO, Vector2i(a.get_width(), a.get_height())))
	for y: int in range(r.position.y, r.end.y):
		for x: int in range(r.position.x, r.end.x):
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				n += 1
	return n


## M12c: what a client draws of the boss fight from the wire is the host's picture to the pixel, in the dark dungeon: a host fight on the seed-1
## dungeon with the boss mid-volley (its bolts in the air), burning circles waiting, one pillar cracked, one badly cracked, one breaking (its
## dust) and one rubble, the boss exposed, taunted and slowed, drawn by a BossFightView on the host's dungeon; then the client's dungeon from
## the host's map snapshot, its NetCombat fed the batch with the boss block and the fight's late-join events (BossFight.snapshot_events) and
## sampled at that tick, drawn by its own BossFightView. M12 boss art: the boss's fire glow and its light follow its frame (the wire's),
## not the clock (M12a's staff flame did): both shown. Then the
## shrine's demon-orange fire on the client's dungeon (the snapshot's standing shrine) and a client's surface at tier 1 from the host's
## snapshot: candA's pixels and the 9-tile light as the host draws them.
func _check_boss_net() -> void:
	world.visible = false
	var host_w: GameWorld = _dungeon_world()
	var client_w: GameWorld = _dungeon_world(false)
	host_w.data.progress = WorldProgress.new()
	var a: Arena = Arena.new()
	a.setup(host_w.data, Config.DEFAULT_SEED)
	a.spawning = false
	a.logging = true
	a.boss = BossFight.new()
	a.boss.setup(a, Config.DEFAULT_SEED)
	var f: BossFight = a.boss
	var p: Player = Player.new()
	p.setup(host_w.data, "paladin", f.sim.home + Vector2(-24, 28))
	var players: Array[Player] = [p]
	var tick: int = 4000
	a.now = tick
	a.step(players)
	f.set_pillar_hits(0, BossFight.Pillar.hits_per_state())
	f.set_pillar_hits(1, BossFight.Pillar.hits_per_state() * 2 + 1)
	f.set_pillar_hits(2, BossFight.Pillar.hits_per_state() * 3 - 1)
	f.set_pillar_hits(3, BossFight.Pillar.hits_per_state() * 3)
	f.begin_attack(BossSim.Attack.BURN, p, players)
	for i: int in BossSim.attack_length(BossSim.Attack.BURN) + 1:
		tick += 1
		a.now = tick
		a.step(players)
	f.begin_attack(BossSim.Attack.VOLLEY, p, players)
	for i2: int in BossSim.strike_tick(BossSim.Attack.VOLLEY) + 9:
		tick += 1
		a.now = tick
		a.step(players)
		if i2 == BossSim.strike_tick(BossSim.Attack.VOLLEY) - 10:
			f.blow(2, p.get_instance_id(), true)  # its dust comes down while the bolts fly
	f.sim.exposed_ticks = 50
	f.sim.taunt_by = p.get_instance_id()
	f.sim.taunt_ticks = 50
	f.sim.slow_pct = 20
	f.sim.slow_ticks = 50
	f.sim.flash_ticks = 0
	var ready: bool = not f.bolts.is_empty() and not f.circles.is_empty() and f.pillars[2].falling > 0 and f.sim.state == BossSim.State.ATTACK
	host_w.visible = true
	host_w.entities.visible = true
	host_w.lighting.set_evening(true)
	var hview: BossFightView = BossFightView.new()
	host_w.add_child(hview)
	hview.setup(f, host_w.entities)
	host_w.camera.make_current()
	host_w.camera.position = Vector2(f.room.floor_px().get_center().round())
	host_w.camera.reset_smoothing()
	var origin: Vector2i = Vector2i(host_w.camera.position) - Config.VIEW_SIZE / 2
	var host_img: Image = await _capture()
	var room: Rect2i = Rect2i(Vector2i(f.room.floor_px().position) - origin, Vector2i(f.room.floor_px().size))
	# The client: its dungeon from the host's map snapshot, the batch and the fight's events off the wire.
	_load_snapshot(host_w, client_w)
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_DUNGEON, client_w.data)
	var batch: PackedByteArray = NetProtocol.encode_enemies(tick, Config.MAP_DUNGEON, a.shrine_hp_now(), a.enemy_states(tick),
		NetProtocol.boss_of(f, tick))
	var b: NetProtocol.EnemyBatch = NetProtocol.decode_enemies(batch)
	nc.on_batch(b, batch, true)
	var events: PackedByteArray = NetProtocol.encode_shots(Config.MAP_DUNGEON, f.snapshot_events())
	nc.on_shots(NetProtocol.decode_shots(events))
	nc.sample(float(tick), 0.0)
	hview.clear()
	host_w.remove_child(hview)
	hview.free()
	host_w.visible = false
	client_w.visible = true
	client_w.entities.visible = true
	client_w.lighting.set_evening(true)
	var cview: BossFightView = BossFightView.new()
	client_w.add_child(cview)
	cview.setup(nc.arena.boss, client_w.entities)
	client_w.camera.make_current()
	client_w.camera.position = Vector2(origin + Config.VIEW_SIZE / 2)
	client_w.camera.reset_smoothing()
	var client_img: Image = await _capture()
	var fight_bad: int = _diff_in(client_img, host_img, room)
	var fight_drawn: int = 0
	if fight_bad > 0 or save_all:
		_save(host_img, "boss_net_host.png")
		_save(client_img, "boss_net_client.png")
	# The shrine's fire on the client's dungeon (the snapshot's standing shrine): its glow at its corner.
	var shrine: Rect2i = DungeonGen.shrine_rect(client_w.data)
	client_w.camera.position = Vector2(FixtureView.foot_of(shrine)).round()
	client_w.camera.reset_smoothing()
	var sorigin: Vector2i = Vector2i(client_w.camera.position) - Config.VIEW_SIZE / 2
	var fire: Image = await _capture()
	var glow: Image = FixtureView.heretic_glow_texture(true).get_image()
	glow.convert(Image.FORMAT_RGBA8)
	var fw: int = glow.get_width() / FixtureView.FLAME_FRAMES
	var art: Vector2i = FixtureView.shrine_origin(shrine) - sorigin
	var glow_seen: int = 0
	for k: int in FixtureView.FLAME_LOOP:
		var seen_k: int = 0
		for y: int in glow.get_height():
			for x: int in fw:
				var gc: Color = glow.get_pixel(k * fw + x, y)
				if gc.a8 != 0 and fire.get_pixelv(art + Vector2i(3, 22) + Vector2i(x, y)).to_rgba32() == gc.to_rgba32():
					seen_k += 1
		glow_seen = maxi(glow_seen, seen_k)
	fight_drawn = _diff_in(client_img, await _blank_of(client_w, origin), room)
	cview.clear()
	client_w.queue_free()
	host_w.queue_free()
	p.free()
	# A client's surface at tier 1 from the host's snapshot: candA and the light, the host's to the pixel.
	world.visible = true
	world.camera.make_current()
	world.data.progress = WorldProgress.new()
	world.data.progress.raise_altar()
	world.altar_tier_changed()
	var centre: Vector2i = Vector2i(world.data.altar_center_px().round())
	_look_at(centre)
	world.lighting.set_evening(true)
	var surf_host: Image = await _capture()
	var came: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(world.data))
	var keep: WorldData = world.data
	var altar_bad: int = -1
	var light_w: int = 0
	if came != null:
		world.load_data(came)
		light_w = world.lighting.altar_light.actor_light.texture.get_width()
		var surf_client: Image = await _capture()
		altar_bad = count_diff(surf_client, surf_host)
		if altar_bad > 0 or save_all:
			_save(surf_host, "boss_net_altar_host.png")
			_save(surf_client, "boss_net_altar_client.png")
		world.load_data(keep)
	world.data.progress.altar_tier = 0
	world.altar_tier_changed()
	world.lighting.set_evening(false)
	var line: String = "fight_mismatches=%d drawn=%d batch=%dB events=%dB bolts=%d circles=%d looks=%s glow=%d altar_mismatches=%d light=%d tier=%d" % [
		fight_bad, fight_drawn, batch.size(), events.size(), f.bolts.size(), f.circles.size(), SessionHost._looks(f), glow_seen, altar_bad,
		light_w, came.progress.altar_tier if came != null else -1]
	if ready and b.ok and fight_bad == 0 and fight_drawn > 300 and glow_seen > 20 and altar_bad == 0 and light_w == 290:
		print("EVENSONG_RENDER boss_net ok %s" % line)
	else:
		_fail("boss_net", "%s ready=%s" % [line, ready])


## World `w` without the fight's drawing (the room as it is), looked at from `origin`.
func _blank_of(w: GameWorld, origin: Vector2i) -> Image:
	var views: Array[BossFightView] = []
	for child: Node in w.get_children():
		var v: BossFightView = child as BossFightView
		if v != null:
			views.append(v)
	for v2: BossFightView in views:
		v2.clear()
	w.camera.position = Vector2(origin + Config.VIEW_SIZE / 2)
	w.camera.reset_smoothing()
	return await _capture()


# --- M11c ---------------------------------------------------------------------------------------------------------------

## M11c: what a client draws from the wire is the host's picture to the pixel. The creatures: one of every kind, walking, fleeing and standing,
## hurt, flashing, poisoned, stunned, slowed, refused, a corpse, one a snare holds with its rope and one a snare could take with its glow,
## drawn by a CombatView from the host's herd, then by another from a NetCombat mirror fed the encoded batch and sampled at that tick. The
## rare zone: from a surface snapshot decoded (RareZoneView on the data that came). The collection panel: on a copy fed the message.
## M11 creature art review: the host's creatures take their clock from the herd (Creatures.spawn), which stands at the batch's tick like a
## session host's (its herd counts host ticks); the tick is one where the walk frame, the flee frame and the ring's blink all differ from a
## creature clock of 0, so a creature that kept its own clock (ticks since it came) would show here.
func _check_wild_net() -> void:
	world.lighting.set_evening(false)
	var data: WorldData = world.data
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var tick: int = 7792
	var herd: Creatures = Creatures.mirror(data)
	herd.clock = tick
	var arena: Arena = Arena.mirror(data)
	arena.herd = herd
	var keys: Array = Config.CREATURES.keys()
	var holder: Vector2 = Vector2(origin + Vector2i(60, 70))
	for i: int in 12:
		var kind: StringName = keys[i % keys.size()]
		var c: CreatureSim = herd.spawn(kind, Vector2(origin + Vector2i(60 + 62 * (i % 6), 100 + 90 * (i / 6))))
		c.facing = [RigData.Dir.SOUTH, RigData.Dir.EAST, RigData.Dir.NORTH, RigData.Dir.WEST][i % 4]
		c.walking = i % 3 == 1
		match i:
			1:
				c.flash_ticks = 3
			2:
				c.hp = c.hp_max() * Config.CAPTURE_HP_PCT / 100
			3:
				c.hp = c.hp_max() / 2
				c.poison_ticks = 9
				c.poison_damage = 1
			4:
				c.stun_ticks = 9
			5:
				c.slow_pct = 30
				c.slow_ticks = 9
			6:
				c.refused_ticks = 3
			7:
				c.hp = 0
				c.state = CreatureSim.State.DEAD
				c.walking = false
			8:
				c.hp = c.hp_max() * Config.CAPTURE_HP_PCT / 100
				c.hold_ticks = 9
				c.held_from = Combat.body_point(holder)
				c.held_by = 1
			10:
				c.state = CreatureSim.State.FLEE  # M11 creature art: its walk steps at the flee frame time
	var states: Array[NetProtocol.CreatureState] = []
	for c2: CreatureSim in herd.list:
		states.append(NetProtocol.creature_of(c2, 0 if c2.held_by != 0 else NetProtocol.NO_SLOT))
	var view: CombatView = CombatView.new()
	world.add_child(view)
	view.setup(arena, world.entities)
	view.sync_creatures()
	var host_img: Image = await _capture()
	var drawn: int = count_diff(host_img, bg)
	view.clear()
	world.remove_child(view)
	view.free()
	# The client's: the batch off the wire into its mirror, sampled at that tick.
	var payload: PackedByteArray = NetProtocol.encode_creatures(tick, states)
	var nc: NetCombat = NetCombat.new()
	nc.reset(Config.MAP_SURFACE, data)
	var b: NetProtocol.CreatureBatch = NetProtocol.decode_creatures(payload)
	nc.on_creatures(b, true)
	var slots_drawn: Dictionary[int, Vector2] = {0: holder}
	nc.sample(float(tick), 0.0, slots_drawn)
	var mirror: CombatView = CombatView.new()
	world.add_child(mirror)
	mirror.setup(nc.arena, world.entities)
	mirror.sync_creatures()
	var client_img: Image = await _capture()
	var creature_bad: int = count_diff(client_img, host_img)
	if creature_bad > 0 or save_all:
		_save(host_img, "wild_net_host.png")
		_save(client_img, "wild_net_client.png")
	mirror.clear()
	world.remove_child(mirror)
	mirror.free()
	# The rare zone from a snapshot.
	var z: RareZone = RareZone.place(data, data.world_seed)
	data.rare_zone = z
	world.show_rare_zone()
	var hidden: Array[CanvasItem] = _hide_entities()
	_look_at(Vector2i(z.center_px()))
	var zone_host: Image = await _capture()
	var came: WorldData = WorldSnapshot.decode_raw(WorldSnapshot.raw_bytes(data))
	var same_zone: bool = came != null and came.rare_zone != null
	var zone_bad: int = -1
	if same_zone:
		world.rare_view.setup(came)
		var zone_client: Image = await _capture()
		zone_bad = count_diff(zone_client, zone_host)
	world.rare_view.setup(data)
	for item: CanvasItem in hidden:
		item.visible = true
	# The panel on the message's copy.
	var col: Collection = Collection.new()
	col.put_test(5, 7)
	var hud: Hud = Hud.new()
	root.add_child(hud)
	hud.collection.open_for(col)
	var panel_host: Image = await _capture()
	hud.collection.close()
	var msg: NetProtocol.CollectionState = NetProtocol.decode_collection(NetProtocol.encode_collection(col))
	var copy: Collection = Collection.new()
	copy.take_state(msg.bits, msg.kills)
	hud.collection.open_for(copy)
	var panel_client: Image = await _capture()
	var panel_bad: int = count_diff(panel_client, panel_host)
	root.remove_child(hud)
	hud.free()
	var line: String = "creatures=%d drawn=%d mismatches=%d bytes=%d zone_mismatches=%d panel_mismatches=%d" % [states.size(), drawn, creature_bad, payload.size(),
		zone_bad, panel_bad]
	if creature_bad == 0 and drawn > 800 and b.ok and states.size() == 12 and zone_bad == 0 and panel_bad == 0:
		print("EVENSONG_RENDER wild_net ok %s" % line)
	else:
		_fail("wild_net", line)


# --- M11b ---------------------------------------------------------------------------------------------------------------

## M11b: the rare zone's picture on the seed's real ground (see the header).
func _check_rare_zone() -> void:
	world.lighting.set_evening(false)
	var data: WorldData = world.data
	var z: RareZone = RareZone.place(data, data.world_seed)
	if z == null:
		_fail("rare_zone", "no zone on this world")
		return
	data.rare_zone = z
	world.show_rare_zone()
	var hidden: Array[CanvasItem] = _hide_entities()
	var mid: Vector2i = Vector2i(z.center_px())
	var origin: Vector2i = _look_at(mid)
	world.rare_view.visible = false
	var bg: Image = await _capture()
	world.rare_view.visible = true
	var got: Image = await _capture()
	var half: int = 144  # 9 tiles, written out
	var at: Vector2i = mid - Vector2i(half, half)
	var tint: Image = RareZoneView.tint_image(half)
	var stones: Dictionary[Vector2i, Color] = {}
	var stone: Image = RareZoneView.image()
	for c: Vector2i in world.rare_view.spots:
		var top_left: Vector2i = Vector2i((c.x * 16 + 8 - 4), (c.y + 1) * 16 - 9) - origin  # bottom middle on the tile's bottom middle
		_image_pixels(stones, stone, top_left)
	var on_px: int = 0
	var off_px: int = 0
	var wrong: int = 0
	var stone_px: int = 0
	for y: int in got.get_height():
		for x: int in got.get_width():
			var s: Vector2i = Vector2i(x, y)
			if stones.has(s):
				stone_px += 1
				if got.get_pixelv(s).to_rgba32() != stones[s].to_rgba32():
					wrong += 1
				continue
			var q: Vector2i = s + origin - at
			var inside: bool = q.x >= 0 and q.y >= 0 and q.x < tint.get_width() and q.y < tint.get_height() and tint.get_pixelv(q).a8 > 0
			var b: Color = bg.get_pixelv(s)
			var g: Color = got.get_pixelv(s)
			if inside:
				on_px += 1
				var want: Color = b.lerp(Color(0.957, 0.788, 0.365), 0.10)  # written out: the faint gold
				if absf(g.r - want.r) > 0.012 or absf(g.g - want.g) > 0.012 or absf(g.b - want.b) > 0.012:
					wrong += 1
			else:
				off_px += 1
				if g.to_rgba32() != b.to_rgba32():
					wrong += 1
	# The evening: the flames unshaded, a stone's body darker than by day.
	world.lighting.set_evening(true)
	var dusk: Image = await _capture()
	world.lighting.set_evening(false)
	var flames: Dictionary[Vector2i, Color] = {}
	var flame: Image = RareZoneView.image(true)
	var darker: int = 0
	var body: int = 0
	for c2: Vector2i in world.rare_view.spots:
		var top_left2: Vector2i = Vector2i((c2.x * 16 + 8 - 4), (c2.y + 1) * 16 - 9) - origin
		var box: Rect2i = Rect2i(Vector2i.ZERO, Config.VIEW_SIZE)
		if box.encloses(Rect2i(top_left2, stone.get_size())):
			_image_pixels(flames, flame, top_left2)
			for yy: int in stone.get_height():
				for xx: int in stone.get_width():
					var sc: Vector2i = top_left2 + Vector2i(xx, yy)
					if stone.get_pixel(xx, yy).a8 == 255 and flame.get_pixel(xx, yy).a8 == 0 and _brightness(stone.get_pixel(xx, yy)) > 0.5:
						body += 1
						if _brightness(dusk.get_pixelv(sc)) < _brightness(stone.get_pixel(xx, yy)) * 0.8:
							darker += 1
	var flame_wrong: int = _count_wrong(dusk, flames)
	world.rare_view.visible = false
	for ci: CanvasItem in hidden:
		ci.visible = true
	if save_all or wrong > 0:
		_save(got, "rare_zone_got.png")
	var line: String = "tint=%d off=%d stones=%d wrong=%d flames=%d/%d dusk=%d/%d" % [on_px, off_px, stone_px, wrong, flame_wrong, flames.size(), darker, body]
	if wrong == 0 and on_px > 20000 and off_px > 1000 and stone_px > 200 and flame_wrong == 0 and flames.size() >= 3 and body > 20 and darker == body:
		print("EVENSONG_RENDER rare_zone ok %s" % line)
	else:
		_fail("rare_zone", line)


## M11b: the pixels of a creature's body (`kind` standing, facing east) with feet at screen point `feet` (M11 creature art: its rotations
## sheet's east cell, cut here, the cell's bottom middle on the feet).
static func _body_pixels(want: Dictionary[Vector2i, Color], kind: StringName, feet: Vector2i) -> void:
	var s: Vector2i = M11_CELLS[kind]
	_image_pixels(want, _m11_cell(kind, 1, -1), feet + Vector2i(-(s.x / 2), -s.y))


## M11b: the HP bar over a creature of `kind` at `hp` of `full`, with feet at `feet`, its notch at column 4 when `notch`.
static func _bar_pixels(want: Dictionary[Vector2i, Color], kind: StringName, hp: int, full: int, feet: Vector2i, notch: bool) -> void:
	var top: int = feet.y - CreatureView.height_of(kind) - 2 - 2 - 2
	var left: int = feet.x - 8
	for y: int in range(top, top + 4):
		for x: int in range(left, left + 16):
			want[Vector2i(x, y)] = Heretic.BAR_BACK
	var fill: int = clampi(ceili(14.0 * hp / full), 1, 14)
	for y2: int in range(top + 1, top + 3):
		for x2: int in fill:
			want[Vector2i(left + 1 + x2, y2)] = Heretic.BAR_FILL
		if notch:
			want[Vector2i(left + 1 + 4, y2)] = Color8(0xef, 0xe3, 0xc6)


func _check_capture_marks() -> void:
	world.lighting.set_evening(false)
	var origin: Vector2i = _look_at(Vector2i(400, 400))
	var bg: Image = await _capture()
	var feet: Vector2i = origin + Vector2i(200, 180)
	var at: Vector2i = feet - origin
	var v: CreatureView = CreatureView.new()
	world.entities.add_child(v)
	var c: CreatureSim = CreatureSim.new()
	c.id = 1
	c.kind = &"lamp_fox"
	c.hp = 13
	c.pos = Vector2(feet)
	c.facing = RigData.Dir.EAST
	var gold: Color = Color8(0xf4, 0xc9, 0x5d)
	var bad: Array[int] = []
	var drawn: int = 0
	for phase: int in 2:
		c.clock = CreatureView.GLOW_STEP_TICKS * phase
		v.show_sim(c)
		var want: Dictionary[Vector2i, Color] = {}
		for p: Vector2i in CreatureView.glow_pixels(c.kind, phase):
			want[at + p] = gold
		_body_pixels(want, c.kind, at)
		_bar_pixels(want, c.kind, 13, c.hp_max(), at, true)
		var got: Image = await _capture()
		bad.append(_count_wrong(got, want))
		drawn += want.size()
		if save_all:
			_save(got, "capture_ring_%d.png" % phase)
	# The rope, while held.
	c.clock = 0
	c.hold_ticks = 5
	c.held_from = c.pos + Vector2(-30, -6)
	v.show_sim(c)
	var with_rope: Dictionary[Vector2i, Color] = {}
	for p3: Vector2i in CreatureView.glow_pixels(c.kind, 0):
		with_rope[at + p3] = gold
	for p2: Vector2i in CreatureView.rope_pixels(Vector2i(-30, -6)):
		with_rope[at + p2] = Color8(0xdc, 0xc4, 0x9a)  # the rope over the ring (M11 creature art: the fox's new legs leave (-4, -4) open)
	_body_pixels(with_rope, c.kind, at)
	var got_rope: Image = await _capture()
	var rope_wrong: int = _count_wrong(got_rope, with_rope)
	# Unshaded at dusk.
	world.lighting.set_evening(true)
	var dusk: Image = await _capture()
	world.lighting.set_evening(false)
	var marks: Dictionary[Vector2i, Color] = {}
	for p5: Vector2i in CreatureView.glow_pixels(c.kind, 0):
		marks[at + p5] = gold
	for p4: Vector2i in CreatureView.rope_pixels(Vector2i(-30, -6)):
		marks[at + p4] = Color8(0xdc, 0xc4, 0x9a)
	var cover: Dictionary[Vector2i, Color] = {}
	_body_pixels(cover, c.kind, at)
	for s: Vector2i in cover:
		marks.erase(s)
	var dusk_wrong: int = _count_wrong(dusk, marks)
	# The refused cross over its head (a healthy one: no ring, no bar).
	c.hold_ticks = 0
	c.hp = c.hp_max()
	c.refused_ticks = 5
	v.show_sim(c)
	var with_cross: Dictionary[Vector2i, Color] = {}
	_body_pixels(with_cross, c.kind, at)
	var top: int = -CreatureView.height_of(c.kind) - 2 - 2 - 2
	_rows_pixels(with_cross, ["11...11", "111.111", ".11111.", "..111..", ".11111.", "111.111", "11...11"], at + Vector2i(-3, top - 6 - 7),
		Color8(0xb8, 0x2e, 0x24))  # written out: the shop panel's refusal red
	var got_cross: Image = await _capture()
	var cross_wrong: int = _count_wrong(got_cross, with_cross)
	# A hurt prey: its bar without a notch, no ring (the screen is the background but for body and bar).
	c.kind = &"deer"
	c.hp = 2
	c.refused_ticks = 0
	v.show_sim(c)
	var prey: Dictionary[Vector2i, Color] = {}
	_body_pixels(prey, c.kind, at)
	_bar_pixels(prey, c.kind, 2, 30, at, false)
	var got_prey: Image = await _capture()
	var prey_wrong: int = _count_wrong(got_prey, prey)
	var stray: int = 0
	for y: int in got_prey.get_height():
		for x: int in got_prey.get_width():
			var q: Vector2i = Vector2i(x, y)
			if not prey.has(q) and got_prey.get_pixelv(q).to_rgba32() != bg.get_pixelv(q).to_rgba32():
				stray += 1
	world.entities.remove_child(v)
	v.free()
	var line: String = "ring=%s drawn=%d rope=%d dusk=%d/%d cross=%d prey=%d stray=%d" % [bad, drawn, rope_wrong, dusk_wrong, marks.size(), cross_wrong, prey_wrong, stray]
	if bad == [0, 0] and drawn > 300 and rope_wrong == 0 and dusk_wrong == 0 and marks.size() >= 18 and cross_wrong == 0 and prey_wrong == 0 and stray == 0:
		print("EVENSONG_RENDER capture_marks ok %s" % line)
	else:
		_fail("capture_marks", line)


func _check_collection_panel() -> void:
	world.lighting.set_evening(false)
	_look_at(Vector2i(400, 400))
	var hud: Hud = Hud.new()
	root.add_child(hud)
	var col: Collection = Collection.new()
	for id: StringName in [&"hunt_hare", &"take_lamp_fox", &"first_hide_fine", &"hunt_deer"]:
		col.register(id)
	col.kills = 3
	hud.collection.open_for(col)
	var got: Image = await _capture()
	if save_all:
		_save(got, "collection_panel.png")
	var dark: Color = Hud.FRAME_DARK
	var ivory: Color = Hud.DIGIT
	var gold: Color = Color8(0xf4, 0xc9, 0x5d)
	var faith: Color = Color8(0x9c, 0x6a, 0x1f)
	var shade: Color = Color8(0x3f, 0x37, 0x30)
	# Top right; 4 + 4 x 40 + 3 x 2 + 4 across; 2-3: 4 + 16 + 2 x 40 + 2 + 3 + 3 x 18 + 2 x 2 + 4 down (M11 creature art: cells 40).
	var p: Rect2i = Rect2i(480 - 174 - 4, 4, 174, 167)
	var place_ok: bool = CollectionPanel.panel_rect_for(Config.VIEW_SIZE) == p
	var want: Dictionary[Vector2i, Color] = {}
	_frame_pixels(want, p, dark)
	_frame_pixels(want, p.grow(-1), Hud.FRAME)
	# The header: its name left, "4/8" right (2-3: text, its ink), the underline.
	var title_ink: int = _ink(got, Rect2i(p.position.x + 4, p.position.y + 3, 40, 13), UiText.GOLD)
	var count_ink: int = _ink(got, Rect2i(p.end.x - 4 - 22, p.position.y + 3, 22, 13), UiText.INK)
	for ux: int in range(p.position.x + 4, p.end.x - 4):
		want[Vector2i(ux, p.position.y + 17)] = faith
	# The cells: [picture, registered, unit colour].
	var copper: Color = Color8(0xc0, 0x6a, 0x2e)
	var east: Dictionary[StringName, Image] = {}
	for kind: StringName in M11_CELLS:
		var cut: Image = _m11_cell(kind, 1, -1)  # M11 creature art: the east standing cell, cropped to what is drawn
		east[kind] = cut.get_region(cut.get_used_rect())
	var pictures: Array[Array] = [
		[east[&"hare"], true, copper], [east[&"deer"], true, copper],
		[east[&"lamp_fox"], true, copper], [east[&"silver_stag"], false, copper],
		[east[&"ash_owl"], false, copper],
		[LightGen.to_rgba8(ItemIcons.texture_for(&"hide_fine").get_image()), true, ivory],
		[ItemIcons.image_from_map(&"rare_essence"), false, ivory], [ItemIcons.image_from_map(&"tally"), false, gold],
	]
	for i: int in pictures.size():
		var r: Rect2i = Rect2i(p.position + Vector2i(4 + (i % 4) * 42, 4 + 16 + (i / 4) * 42), Vector2i(40, 40))
		var img: Image = pictures[i][0]
		var done: bool = pictures[i][1]
		var unit: Color = pictures[i][2]
		if not done:
			for y: int in range(r.position.y, r.end.y):
				for x: int in range(r.position.x, r.end.x):
					want[Vector2i(x, y)] = dark
		_frame_pixels(want, r, faith if done else dark)
		if i == 0:
			_frame_pixels(want, r.grow(1), gold)  # 2-3: the selected entry
		var pic_at: Vector2i = r.position + (Vector2i(40, 40) - img.get_size()) / 2
		for y2: int in img.get_height():
			for x2: int in img.get_width():
				var px: Color = img.get_pixel(x2, y2)
				if done and px.a8 == 255:
					want[pic_at + Vector2i(x2, y2)] = px
				elif not done and px.a8 >= 128:
					want[pic_at + Vector2i(x2, y2)] = shade
		for dy: int in 2:
			for dx: int in 2:
				want[r.position + Vector2i(2 + dx, 2 + dy)] = unit
		if i == 7:
			# The kills: ten pips in two rows of five, the first three lit.
			for k: int in 10:
				var pip: Vector2i = Vector2i(r.position.x + (40 - 18) / 2 + (k % 5) * 4, r.end.y - 3 - 6 + (k / 5) * 4)
				for py: int in 2:
					for pxx: int in 2:
						want[pip + Vector2i(pxx, py)] = gold if k < 3 else Hud.FRAME
	# The benefits (2-3: a line each): the class's lit at 3 (4 registered), the others dim; what each gives and n / needed (their ink).
	var lit: Array[bool] = [true, false, false]
	var lines_ink: PackedInt32Array = []
	var maps: Array[StringName] = [&"benefit_class", &"benefit_all", &"benefit_world"]
	var veiled: Dictionary[Vector2i, Color] = {}
	for j: int in 3:
		var b: Rect2i = Rect2i(p.position.x + 4, p.end.y - 4 - 58 + j * 20, 166, 18)
		_frame_pixels(want, b, gold if lit[j] else dark)
		if lit[j]:
			_image_pixels(want, ItemIcons.image_from_map(maps[j]), b.position + Vector2i(2, 1))
		else:
			_image_pixels(veiled, ItemIcons.image_from_map(maps[j]), b.position + Vector2i(2, 1))
		lines_ink.append(_ink(got, Rect2i(b.position + Vector2i(21, 2), Vector2i(110, 14)), UiText.INK if lit[j] else UiText.DIM))
		lines_ink.append(_ink(got, Rect2i(Vector2i(b.end.x - 24, b.position.y + 2), Vector2i(22, 14)), UiText.GOLD if lit[j] else UiText.DIM))
	var wrong: int = _count_wrong(got, want)
	var dimmer: int = 0
	var dim_px: int = 0
	for s: Vector2i in veiled:
		if _brightness(veiled[s]) > 0.5:
			dim_px += 1
			if _brightness(got.get_pixelv(s)) < _brightness(veiled[s]) * 0.6:
				dimmer += 1
	# Everything lit: every cell's picture, the three marks.
	for row: Dictionary in Config.COLLECTION_ENTRIES:
		var id2: StringName = row["id"]
		col.register(id2)
	col.kills = 12
	var full: Image = await _capture()
	if save_all:
		_save(full, "collection_panel_full.png")
	var want2: Dictionary[Vector2i, Color] = {}
	for j2: int in 3:
		var b2: Rect2i = Rect2i(p.position.x + 4, p.end.y - 4 - 58 + j2 * 20, 166, 18)
		_frame_pixels(want2, b2, gold)
		_image_pixels(want2, ItemIcons.image_from_map(maps[j2]), b2.position + Vector2i(2, 1))
	for k2: int in 10:
		var last: Rect2i = Rect2i(p.position + Vector2i(4 + 3 * 42, 4 + 16 + 42), Vector2i(40, 40))
		var pip2: Vector2i = Vector2i(last.position.x + 11 + (k2 % 5) * 4, last.end.y - 3 - 6 + (k2 / 5) * 4)
		want2[pip2] = gold
	var full_wrong: int = _count_wrong(full, want2)
	root.remove_child(hud)
	hud.free()
	var said: bool = title_ink > 30 and count_ink > 8
	for ink: int in lines_ink:
		said = said and ink > 8
	var line: String = "place=%s px=%d wrong=%d dim=%d/%d full=%d header_ink=%d/%d lines_ink=%s" % [place_ok, want.size(), wrong, dimmer, dim_px,
		full_wrong, title_ink, count_ink, lines_ink]
	if place_ok and said and want.size() > 1200 and wrong == 0 and dim_px > 40 and dimmer == dim_px and full_wrong == 0:
		print("EVENSONG_RENDER collection_panel ok %s" % line)
	else:
		_save(got, "collection_panel_got.png")
		_fail("collection_panel", line)
