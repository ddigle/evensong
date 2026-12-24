extends "res://tests/base_test.gd"
## Actors: art copies, the anchor table (measured again from the sheets), the character rig (layer
## order per direction, west mirror, anchors and re-pivot applied to every frame, animation),
## movement rules (speed, 8 ways, map bounds, altar footprint and side clearance measured from the
## art, sliding, determinism, facing), drawing between simulation ticks, spawn slots, and the run
## scene main.tscn (local player from the keys, dummies, camera follow and clamp, y-sort parent,
## safe-zone rule, evening toggle).

const CheckRender := preload("res://tools/check_render.gd")

## Our art in game/art and where it was copied from (repo-relative). Checked byte for byte when the
## repo's assets/ folder is next to game/ (it is not in an exported build or a bare game/ copy).
const ART_SOURCES: Dictionary[String, String] = {
	"res://art/chars/base_body_v03_walk.png": "assets/concept/03-pixel/base_body_v03_walk.png",
	"res://art/chars/base_body_v03_idle.png": "assets/concept/03-pixel/base_body_v03_idle.png",
	"res://art/chars/sig_paladin_shield_v02.png": "assets/concept/03-pixel/sig_paladin_shield_v02.png",
	"res://art/chars/sig_miner_pickaxe_v02.png": "assets/concept/03-pixel/sig_miner_pickaxe_v02.png",
	"res://art/chars/sig_archer_bow_v02.png": "assets/concept/03-pixel/sig_archer_bow_v02.png",
	"res://art/chars/sig_cleric_halo_v02.png": "assets/concept/03-pixel/sig_cleric_halo_v02.png",
	"res://art/chars/sig_herbalist_pouch_v03.png": "assets/concept/03-pixel/sig_herbalist_pouch_v03.png",
	"res://art/env/altar_v04.png": "assets/concept/04-env/altar_v04.png",
	"res://art/env/altar_v04_unlit.png": "assets/concept/04-env/altar_v04_unlit.png",
	"res://art/tiles/tiles_grass-soil_v03.png": "assets/concept/04-env/tiles_grass-soil_v03.png",
	"res://art/tiles/tiles_grass-soil_v01.json": "assets/concept/04-env/tiles_grass-soil_v01.json",
	"res://art/tiles/tiles_grass-corruption_v05.png": "assets/concept/04-env/tiles_grass-corruption_v05.png",
	"res://art/tiles/tiles_grass-corruption_v02.json": "assets/concept/03-pixel/tiles_grass-corruption_v02.json",
	"res://art/tiles/tiles_grass_var_1_v02.png": "assets/concept/04-env/tiles_grass_var_1_v02.png",
	"res://art/tiles/tiles_grass_var_2_v02.png": "assets/concept/04-env/tiles_grass_var_2_v02.png",
	"res://art/tiles/tiles_grass_var_3_v02.png": "assets/concept/04-env/tiles_grass_var_3_v02.png",
	"res://art/tiles/tiles_grass_var_4_v02.png": "assets/concept/04-env/tiles_grass_var_4_v02.png",
	"res://art/tiles/tiles_soil_var_1_v01.png": "assets/concept/04-env/tiles_soil_var_1_v01.png",
	"res://art/tiles/tiles_soil_var_2_v01.png": "assets/concept/04-env/tiles_soil_var_2_v01.png",
	"res://art/tiles/tiles_ash_var_1_v02.png": "assets/concept/04-env/tiles_ash_var_1_v02.png",
	"res://art/tiles/tiles_ash_var_2_v02.png": "assets/concept/04-env/tiles_ash_var_2_v02.png",
	"res://art/tiles/tiles_ash_var_3_v02.png": "assets/concept/04-env/tiles_ash_var_3_v02.png",
	"res://art/chars/base_body_v03_pickaxe.png": "assets/concept/03-pixel/base_body_v03_pickaxe.png",
	"res://art/chars/base_body_v03_hoe.png": "assets/concept/03-pixel/base_body_v03_hoe.png",
	"res://art/chars/base_body_v03_sickle.png": "assets/concept/03-pixel/base_body_v03_sickle.png",
	"res://art/chars/base_body_v03_watering.png": "assets/concept/03-pixel/base_body_v03_watering.png",
	"res://art/chars/base_body_v03_sword.png": "assets/concept/03-pixel/base_body_v03_sword.png",
	"res://art/chars/base_body_v03_bow.png": "assets/concept/03-pixel/base_body_v03_bow.png",
	"res://art/chars/base_body_v03_magic.png": "assets/concept/03-pixel/base_body_v03_magic.png",
	"res://art/chars/base_body_v03_throw.png": "assets/concept/03-pixel/base_body_v03_throw.png",
	"res://art/items/item_sprig_healing_v02.png": "assets/concept/04-env/item_sprig_healing_v02.png",
	"res://art/items/item_sprig_buff_v02.png": "assets/concept/04-env/item_sprig_buff_v02.png",
	"res://art/items/item_sprig_poison_v02.png": "assets/concept/04-env/item_sprig_poison_v02.png",
	"res://art/items/item_wild_healing_v02.png": "assets/concept/04-env/item_wild_healing_v02.png",
	"res://art/items/item_wild_buff_v02.png": "assets/concept/04-env/item_wild_buff_v02.png",
	"res://art/items/item_wild_poison_v02.png": "assets/concept/04-env/item_wild_poison_v02.png",
	"res://art/items/item_wild_herb_clump_v02.png": "assets/concept/04-env/item_wild_herb_clump_v02.png",
	"res://art/items/item_mushroom_a_v02.png": "assets/concept/04-env/item_mushroom_a_v02.png",
	"res://art/items/item_mushroom_b_v02.png": "assets/concept/04-env/item_mushroom_b_v02.png",
	"res://art/items/item_mushroom_c_v02.png": "assets/concept/04-env/item_mushroom_c_v02.png",
	"res://art/items/item_mushroom_d_v02.png": "assets/concept/04-env/item_mushroom_d_v02.png",
	"res://art/items/item_mushroom_ash_v02.png": "assets/concept/04-env/item_mushroom_ash_v02.png",
	"res://art/items/item_stone_a_v02.png": "assets/concept/04-env/item_stone_a_v02.png",
	"res://art/items/item_stone_b_v02.png": "assets/concept/04-env/item_stone_b_v02.png",
	"res://art/items/item_stone_c_v02.png": "assets/concept/04-env/item_stone_c_v02.png",
	"res://art/items/item_stone_mossy_v02.png": "assets/concept/04-env/item_stone_mossy_v02.png",
	"res://art/items/item_stone_veined_v02.png": "assets/concept/04-env/item_stone_veined_v02.png",
	"res://art/items/item_stone_mould_v02.png": "assets/concept/04-env/item_stone_mould_v02.png",
	"res://art/items/item_stone_block_v02.png": "assets/concept/04-env/item_stone_block_v02.png",
	# M4a: the base body's hurt and death, the heretic's five sheets, the death bag and the broken shrine's bones
	"res://art/chars/base_body_v03_hurt.png": "assets/concept/03-pixel/base_body_v03_hurt.png",
	"res://art/chars/base_body_v03_death.png": "assets/concept/03-pixel/base_body_v03_death.png",
	"res://art/enemies/heretic_v02_walk.png": "assets/concept/03-pixel/heretic_v02_walk.png",
	"res://art/enemies/heretic_v02_idle.png": "assets/concept/03-pixel/heretic_v02_idle.png",
	"res://art/enemies/heretic_v02_attack.png": "assets/concept/03-pixel/heretic_v02_attack.png",
	"res://art/enemies/heretic_v02_hurt.png": "assets/concept/03-pixel/heretic_v02_hurt.png",
	"res://art/enemies/heretic_v02_death.png": "assets/concept/03-pixel/heretic_v02_death.png",
	"res://art/env/prop_sack_small_v03.png": "assets/concept/04-env/prop_sack_small_v03.png",
	"res://art/env/prop_bone_pile_a_v02.png": "assets/concept/04-env/prop_bone_pile_a_v02.png",
	# M3a: the dungeon (04-env cliff tileset, ore tiles, cracks, props, ore items)
	"res://art/tiles/tiles_dungeon_v02.png": "assets/concept/04-env/tiles_dungeon_v02.png",
	"res://art/tiles/tiles_dungeon_v02_var.png": "assets/concept/04-env/tiles_dungeon_v02_var.png",
	"res://art/tiles/tiles_dungeon_v01.json": "assets/concept/04-env/tiles_dungeon_v01.json",
	"res://art/tiles/tiles_ore_copper_a_v02.png": "assets/concept/04-env/tiles_ore_copper_a_v02.png",
	"res://art/tiles/tiles_ore_copper_b_v02.png": "assets/concept/04-env/tiles_ore_copper_b_v02.png",
	"res://art/tiles/tiles_ore_iron_a_v02.png": "assets/concept/04-env/tiles_ore_iron_a_v02.png",
	"res://art/tiles/tiles_ore_iron_b_v02.png": "assets/concept/04-env/tiles_ore_iron_b_v02.png",
	"res://art/tiles/wall_crack_top_v01.png": "assets/concept/04-env/wall_crack_top_v01.png",
	"res://art/tiles/wall_crack_face_v01.png": "assets/concept/04-env/wall_crack_face_v01.png",
	"res://art/env/heretic_shrine_v02.png": "assets/concept/04-env/heretic_shrine_v02.png",
	"res://art/env/ash_shrine_f01.png": "assets/concept/04-env/heretic-shrine/ash_shrine_f01.png",
	"res://art/env/ash_shrine_f01_emissive.png": "assets/concept/04-env/heretic-shrine/ash_shrine_f01_emissive.png",
	"res://art/env/ash_shrine_cracked_f01.png": "assets/concept/04-env/heretic-shrine/ash_shrine_cracked_f01.png",
	"res://art/env/ash_shrine_cracked_f01_emissive.png": "assets/concept/04-env/heretic-shrine/ash_shrine_cracked_f01_emissive.png",
	"res://art/env/ash_shrine_broken_f01.png": "assets/concept/04-env/heretic-shrine/ash_shrine_broken_f01.png",
	"res://art/env/dungeon_entrance_v02.png": "assets/concept/04-env/dungeon_entrance_v02.png",
	"res://art/env/dungeon_entrance_stairs_v01.png": "assets/concept/04-env/dungeon_entrance_stairs_v01.png",
	"res://art/env/dungeon_entrance_debris_v01.png": "assets/concept/04-env/dungeon_entrance_debris_v01.png",
	"res://art/env/prop_wall_torch_a_v02.png": "assets/concept/04-env/prop_wall_torch_a_v02.png",
	"res://art/env/flame_large_v01.png": "assets/concept/04-env/flame_large_v01.png",
	"res://art/env/prop_lantern_ground_v03_lit.png": "assets/concept/04-env/prop_lantern_ground_v03_lit.png",
	"res://art/env/prop_lantern_ground_v03_emissive.png": "assets/concept/04-env/prop_lantern_ground_v03_emissive.png",
	"res://art/items/item_ore_copper_a_v02.png": "assets/concept/04-env/item_ore_copper_a_v02.png",
	"res://art/items/item_ore_iron_a_v02.png": "assets/concept/04-env/item_ore_iron_a_v02.png",
	# M6a: the alchemy table and the items strip (its potion icons).
	"res://art/env/alchemy_table_v05.png": "assets/concept/04-env/alchemy_table_v05.png",
	"res://art/items/items_v04_strip.png": "assets/concept/04-env/items_v04_strip.png",
	# M5a: the watered soil (the soil tiles' watered copies) and the crops sheet.
	"res://art/tiles/tiles_grass-soil_v03_watered.png": "assets/concept/04-env/tiles_grass-soil_v03_watered.png",
	"res://art/tiles/tiles_soil_var_1_v01_watered.png": "assets/concept/04-env/tiles_soil_var_1_v01_watered.png",
	"res://art/tiles/tiles_soil_var_2_v01_watered.png": "assets/concept/04-env/tiles_soil_var_2_v01_watered.png",
	"res://art/env/crops_v03_sheet.png": "assets/concept/04-env/crops_v03_sheet.png",
	# M5b: holy water's icon and the ash smears purification shows for a moment.
	"res://art/items/item_holy_water_a_v02.png": "assets/concept/04-env/item_holy_water_a_v02.png",
	# M11a: the two hides.
	"res://art/items/item_leather_a_v02.png": "assets/concept/04-env/item_leather_a_v02.png",
	"res://art/items/item_leather_c_v03.png": "assets/concept/04-env/item_leather_c_v03.png",
	"res://art/env/decal_ashcreep_1_v01.png": "assets/concept/04-env/decal_ashcreep_1_v01.png",
	"res://art/env/decal_ashcreep_2_v01.png": "assets/concept/04-env/decal_ashcreep_2_v01.png",
	"res://art/env/decal_ashcreep_3_v01.png": "assets/concept/04-env/decal_ashcreep_3_v01.png",
	# M7a: the stations, the chest, the relic bench's flame, wood and ingots.
	"res://art/env/workbench_v03.png": "assets/concept/04-env/workbench_v03.png",
	"res://art/env/anvil_v03.png": "assets/concept/04-env/anvil_v03.png",
	"res://art/env/relic_bench_v03.png": "assets/concept/04-env/relic_bench_v03.png",
	"res://art/env/storage_chest_v02.png": "assets/concept/04-env/storage_chest_v02.png",
	"res://art/env/flame_small_v01.png": "assets/concept/04-env/flame_small_v01.png",
	# M7b: the axe chop sheet, the tree and its stump, the build sheet (● R37 stone candidate, touch-up v02), the lantern post.
	"res://art/chars/base_body_v03_axe.png": "assets/concept/03-pixel/base_body_v03_axe.png",
	"res://art/env/tree_v02.png": "assets/concept/04-env/tree_v02.png",
	"res://art/env/stump_v01.png": "assets/concept/04-env/stump_v01.png",
	"res://art/env/build_stone_candA_v02.png": "assets/concept/04-env/build_stone_candA_v02.png",
	"res://art/env/prop_lantern_post_c_v03_lit.png": "assets/concept/04-env/prop_lantern_post_c_v03_lit.png",
	"res://art/env/prop_lantern_post_c_v03_emissive.png": "assets/concept/04-env/prop_lantern_post_c_v03_emissive.png",
	"res://art/items/item_log_v02.png": "assets/concept/04-env/item_log_v02.png",
	"res://art/items/item_planks_a_v02.png": "assets/concept/04-env/item_planks_a_v02.png",
	"res://art/items/item_ingot_copper_a_v02.png": "assets/concept/04-env/item_ingot_copper_a_v02.png",
	"res://art/items/item_ingot_iron_a_v02.png": "assets/concept/04-env/item_ingot_iron_a_v02.png",
	# M8: the pilgrim merchant's breathing idle (PixelLab 15차, the base body's idle layout).
	"res://art/npcs/merchant_v02_idle.png": "assets/concept/03-pixel/merchant_v02_idle.png",
	# M11 creature art: the five creatures' standing and walk sheets (PixelLab 16차, cleaned v02).
	"res://art/creatures/hare_v02_rotations.png": "assets/concept/03-pixel/hare_v02_rotations.png",
	"res://art/creatures/hare_v02_walk.png": "assets/concept/03-pixel/hare_v02_walk.png",
	"res://art/creatures/deer_v02_rotations.png": "assets/concept/03-pixel/deer_v02_rotations.png",
	"res://art/creatures/deer_v02_walk.png": "assets/concept/03-pixel/deer_v02_walk.png",
	"res://art/creatures/lamp_fox_v02_rotations.png": "assets/concept/03-pixel/lamp_fox_v02_rotations.png",
	"res://art/creatures/lamp_fox_v02_walk.png": "assets/concept/03-pixel/lamp_fox_v02_walk.png",
	"res://art/creatures/silver_stag_v02_rotations.png": "assets/concept/03-pixel/silver_stag_v02_rotations.png",
	"res://art/creatures/silver_stag_v02_walk.png": "assets/concept/03-pixel/silver_stag_v02_walk.png",
	"res://art/creatures/ash_owl_v02_rotations.png": "assets/concept/03-pixel/ash_owl_v02_rotations.png",
	"res://art/creatures/ash_owl_v02_walk.png": "assets/concept/03-pixel/ash_owl_v02_walk.png",
	# M12a (● brief §5.7 R49): the altar's tier-1 candA with its companions, the heretic-side candB flames, the cracked support pillar.
	"res://art/env/altar_up1_candA_v02.png": "assets/concept/04-env/altar_up1_candA_v02.png",
	"res://art/env/altar_up1_candA_v02_unlit.png": "assets/concept/04-env/altar_up1_candA_v02_unlit.png",
	"res://art/env/altar_up1_candA_v02_litbase.png": "assets/concept/04-env/altar_up1_candA_v02_litbase.png",
	"res://art/env/altar_up1_candA_v02_emissive.png": "assets/concept/04-env/altar_up1_candA_v02_emissive.png",
	"res://art/env/flame_heretic_small_candB_v01.png": "assets/concept/04-env/flame_heretic_small_candB_v01.png",
	"res://art/env/flame_heretic_small_candB_v01_emissive.png": "assets/concept/04-env/flame_heretic_small_candB_v01_emissive.png",
	"res://art/env/flame_heretic_large_candB_v01.png": "assets/concept/04-env/flame_heretic_large_candB_v01.png",
	"res://art/env/flame_heretic_large_candB_v01_emissive.png": "assets/concept/04-env/flame_heretic_large_candB_v01_emissive.png",
	"res://art/env/boss_pillar_candA_v02.png": "assets/concept/04-env/boss_pillar_candA_v02.png",
	# M12 boss art: the heretic leader's six sheets and their flame masks (PixelLab 17차, cleaned v02; the rotations sheet is not drawn).
	"res://art/enemies/boss_leader_v03_walk.png": "assets/concept/03-pixel/boss_leader_v03_walk.png",
	"res://art/enemies/boss_leader_v03_walk_emissive.png": "assets/concept/03-pixel/boss_leader_v03_walk_emissive.png",
	"res://art/enemies/boss_leader_v03_idle.png": "assets/concept/03-pixel/boss_leader_v03_idle.png",
	"res://art/enemies/boss_leader_v03_idle_emissive.png": "assets/concept/03-pixel/boss_leader_v03_idle_emissive.png",
	"res://art/enemies/boss_leader_v03_attack.png": "assets/concept/03-pixel/boss_leader_v03_attack.png",
	"res://art/enemies/boss_leader_v03_attack_emissive.png": "assets/concept/03-pixel/boss_leader_v03_attack_emissive.png",
	"res://art/enemies/boss_leader_v03_hurt.png": "assets/concept/03-pixel/boss_leader_v03_hurt.png",
	"res://art/enemies/boss_leader_v03_hurt_emissive.png": "assets/concept/03-pixel/boss_leader_v03_hurt_emissive.png",
	"res://art/enemies/boss_leader_v03_death.png": "assets/concept/03-pixel/boss_leader_v03_death.png",
	"res://art/enemies/boss_leader_v03_death_emissive.png": "assets/concept/03-pixel/boss_leader_v03_death_emissive.png",
	"res://art/enemies/boss_leader_v03_cast.png": "assets/concept/03-pixel/boss_leader_v03_cast.png",
	"res://art/enemies/boss_leader_v03_cast_emissive.png": "assets/concept/03-pixel/boss_leader_v03_cast_emissive.png",
}
const SIZES: Dictionary[String, Vector2i] = {
	"res://art/chars/base_body_v03_walk.png": Vector2i(192, 96),
	"res://art/chars/base_body_v03_idle.png": Vector2i(128, 96),
	"res://art/npcs/merchant_v02_idle.png": Vector2i(128, 96),
	"res://art/creatures/hare_v02_rotations.png": Vector2i(96, 24),
	"res://art/creatures/hare_v02_walk.png": Vector2i(144, 72),
	"res://art/creatures/deer_v02_rotations.png": Vector2i(160, 36),
	"res://art/creatures/deer_v02_walk.png": Vector2i(240, 108),
	"res://art/creatures/lamp_fox_v02_rotations.png": Vector2i(144, 24),
	"res://art/creatures/lamp_fox_v02_walk.png": Vector2i(216, 72),
	"res://art/creatures/silver_stag_v02_rotations.png": Vector2i(176, 44),
	"res://art/creatures/silver_stag_v02_walk.png": Vector2i(264, 132),
	"res://art/creatures/ash_owl_v02_rotations.png": Vector2i(64, 24),
	"res://art/creatures/ash_owl_v02_walk.png": Vector2i(96, 72),
	"res://art/env/altar_up1_candA_v02.png": Vector2i(56, 64),
	"res://art/env/altar_up1_candA_v02_unlit.png": Vector2i(56, 64),
	"res://art/env/altar_up1_candA_v02_litbase.png": Vector2i(56, 64),
	"res://art/env/altar_up1_candA_v02_emissive.png": Vector2i(56, 64),
	"res://art/env/flame_heretic_small_candB_v01.png": Vector2i(25, 8),
	"res://art/env/flame_heretic_small_candB_v01_emissive.png": Vector2i(25, 8),
	"res://art/env/flame_heretic_large_candB_v01.png": Vector2i(40, 13),
	"res://art/env/flame_heretic_large_candB_v01_emissive.png": Vector2i(40, 13),
	"res://art/env/boss_pillar_candA_v02.png": Vector2i(32, 64),
	"res://art/enemies/boss_leader_v03_walk.png": Vector2i(336, 144),
	"res://art/enemies/boss_leader_v03_walk_emissive.png": Vector2i(336, 144),
	"res://art/enemies/boss_leader_v03_idle.png": Vector2i(224, 144),
	"res://art/enemies/boss_leader_v03_idle_emissive.png": Vector2i(224, 144),
	"res://art/enemies/boss_leader_v03_attack.png": Vector2i(576, 192),
	"res://art/enemies/boss_leader_v03_attack_emissive.png": Vector2i(576, 192),
	"res://art/enemies/boss_leader_v03_hurt.png": Vector2i(336, 144),
	"res://art/enemies/boss_leader_v03_hurt_emissive.png": Vector2i(336, 144),
	"res://art/enemies/boss_leader_v03_death.png": Vector2i(392, 144),
	"res://art/enemies/boss_leader_v03_death_emissive.png": Vector2i(392, 144),
	"res://art/enemies/boss_leader_v03_cast.png": Vector2i(576, 192),
	"res://art/enemies/boss_leader_v03_cast_emissive.png": Vector2i(576, 192),
	"res://art/chars/sig_paladin_shield_v02.png": Vector2i(192, 96),
	"res://art/chars/sig_miner_pickaxe_v02.png": Vector2i(96, 32),
	"res://art/chars/sig_archer_bow_v02.png": Vector2i(96, 32),
	"res://art/chars/sig_cleric_halo_v02.png": Vector2i(12, 5),
	"res://art/chars/sig_herbalist_pouch_v03.png": Vector2i(96, 32),
	"res://art/env/altar_v04.png": Vector2i(48, 57),
	"res://art/env/altar_v04_unlit.png": Vector2i(48, 57),
}

## Expected visible layers per class and direction (south, east, north, west), back to front.
## Written out here on purpose (brief §5.6): back gear behind the body facing south / east / west,
## in front facing north; shield, pouch and halo always in front.
const ORDER: Dictionary[String, Array] = {
	"paladin": [[&"body", &"arm"], [&"body", &"arm"], [&"body", &"arm"], [&"body", &"arm"]],
	"miner": [[&"back", &"body"], [&"back", &"body"], [&"body", &"back"], [&"back", &"body"]],
	"archer": [[&"back", &"body"], [&"back", &"body"], [&"body", &"back"], [&"back", &"body"]],
	"cleric": [[&"body", &"float"], [&"body", &"float"], [&"body", &"float"], [&"body", &"float"]],
	"herbalist": [[&"body", &"waist"], [&"body", &"waist"], [&"body", &"waist"], [&"body", &"waist"]],
}
## Re-pivot x (south, east, north): the v03 sheets (03-pixel 21차) are cut with the feet on the frame bottom, so none.
const PIVOT: Array[Array] = [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0],
	[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]]
const TICK: float = 1.0 / 60.0


func run() -> Array[String]:
	_check_art()
	_check_fable()
	_check_fable_structures()
	_check_anchor_table()
	_check_layer_order()
	_check_mirror()
	_check_layers_follow_anchors()
	_check_animation()
	_check_movement_open_ground()
	_check_movement_bounds()
	_check_movement_altar()
	_check_altar_side_clearance()
	_check_movement_never_blocked()
	_check_draw_smoothing()
	_check_facing()
	_check_spawn_slots()
	_check_chip_spark()
	_check_root_sort()
	await _check_main_scene()
	return failures


## 2-2b (● R67): res://art/fable is a byte copy of assets/concept/04-env/fable-surface, and with ArtStyle.fable the rig draws the
## new body. 2-3 (R70): every action has its own sheet in the v03 layout, the signature layer shows on the fable anchors, and the
## colour presets swap the fable ramps.
func _check_fable() -> void:
	var repo: String = ProjectSettings.globalize_path("res://").path_join("..")
	var src_dir: String = repo.path_join("assets/concept/04-env/fable-surface")
	# 2-3 (● R70): the altar, the dungeon entrance and the crops come from fable-structures (its src/build.py --copy)
	var structures_dir: String = repo.path_join("assets/concept/04-env/fable-structures")
	# 2-3: the creatures and the merchant come from 03-pixel/fable-creatures (its src/build.py --copy)
	var creatures_dir: String = repo.path_join("assets/concept/03-pixel/fable-creatures")
	var files: int = 0
	for f: String in DirAccess.get_files_at(ArtStyle.DIR):
		if f.ends_with(".png") or f.ends_with(".json"):
			files += 1
			for dir: String in [src_dir, structures_dir, creatures_dir]:
				var src: String = dir.path_join(f)
				if FileAccess.file_exists(src):
					check_eq(FileAccess.get_md5(ArtStyle.DIR + f), FileAccess.get_md5(src), "%s is a byte copy of %s" % [f, dir.get_file()])
	check(files >= 64, "res://art/fable holds the set (%d files)" % files)
	# 2-3 (R75): the second dungeon's tiles and entrance, the corrupted's sheets and effects (their src/build.py --copy)
	var folders: Dictionary[String, String] = {"dungeon2": "04-env/fable-dungeon2", "corrupted": "03-pixel/fable-corrupted",
		"corrupted/vfx": "03-pixel/fable-corrupted/vfx", "stations": "04-env/fable-stations"}
	for sub: String in folders:
		var from: String = repo.path_join("assets/concept").path_join(folders[sub])
		var off: PackedStringArray = []
		for f: String in DirAccess.get_files_at(ArtStyle.DIR + sub):
			if (f.ends_with(".png") or f.ends_with(".json")) and FileAccess.get_md5(ArtStyle.DIR + sub.path_join(f)) != FileAccess.get_md5(from.path_join(f)):
				off.append(f)
		check(off.is_empty(), "res://art/fable/%s is a byte copy of %s: %s" % [sub, folders[sub], ", ".join(off)])
	for anim: int in RigData.ANIM_NAMES.size():
		var old: Vector2i = Vector2i(RigData.sheet_for(anim, false).get_size())
		check_eq(Vector2i(RigData.sheet_for(anim, true).get_size()), old, "fable %s: the v03 sheet size" % RigData.ANIM_NAMES[anim])
	ArtStyle.fable = true
	var c: Character = Character.new()
	c.animate = false
	c.class_id = "paladin"
	c.set_colors(1, 1)
	check(c.body.texture == RigData.FABLE_IDLE_SHEET and c.body.material != null, "fable: idle sheet, colour preset on")
	check(c.signature.path == ArtStyle.DIR + "sig_paladin_shield_f01.png", "fable: the new shield")
	# Playtest p2-start-3: facing south the miner's pickaxe (on his back, under the body) peeks beside the head and rests on the shoulder: no
	# pixel over the head's top (it read as a second halo there) and touching the body (walk frame 0, the cell the layer is drawn on).
	var pick: Image = (load(ArtStyle.DIR + "sig_miner_pickaxe_f01.png") as Texture2D).get_image().get_region(Rect2i(0, 0, 32, 32))
	var south: Image = RigData.FABLE_WALK_SHEET.get_image().get_region(Rect2i(0, 0, 32, 32))
	var touches: bool = false
	for i: int in 32 * 32:
		var at: Vector2i = Vector2i(i % 32, i / 32)
		if pick.get_pixelv(at).a > 0.5:
			for n: Vector2i in [at + Vector2i.LEFT, at + Vector2i.RIGHT, at + Vector2i.UP, at + Vector2i.DOWN]:
				touches = touches or Rect2i(0, 0, 32, 32).has_point(n) and south.get_pixelv(n).a > 0.5
	check(pick.get_used_rect().position.y >= south.get_used_rect().position.y and touches,
		"fable: the pickaxe facing south rests beside the head (top row %d, the head's %d), touching the body" % [pick.get_used_rect().position.y,
		south.get_used_rect().position.y])
	c.walking = true
	c.direction = RigData.Dir.NORTH
	c.frame = 3
	check(c.body.texture == RigData.FABLE_WALK_SHEET and c.body.region_rect == Rect2(96, 64, 32, 32), "fable: walk north frame 3")
	c.show_action(RigData.Anim.SWORD, 2)
	c.set_frame(2)
	check(c.body.texture == RigData.FABLE_SHEETS[RigData.Anim.SWORD], "fable: the sword sheet")
	check_eq(c.body.region_rect, Rect2(192, 128, 64, 64), "fable: sword north frame 2 (start column first)")
	check(c.signature_sprite().visible, "fable: the signature layer shows in an action")
	_check_hand_light(c)
	c.end_action()
	for dir: int in 4:  # the cleric's lamp staff (its class since _check_hand_light) is worn on the back: behind the body but facing north
		c.direction = dir as RigData.Dir
		check_eq(c.draw_order(), [&"body", &"back"] if dir == RigData.Dir.NORTH else [&"back", &"body"], "fable: %s lamp staff" % RigData.DIR_NAMES[dir])
	c.free()
	# the swap: each fable ramp colour is on the body (BodyColors sources), and the presets name the same colours by index
	var walk: Image = RigData.FABLE_WALK_SHEET.get_image()
	var seen: Dictionary[Color, bool] = {}
	for y: int in walk.get_height():
		for x: int in walk.get_width():
			if walk.get_pixel(x, y).a > 0.5:
				seen[walk.get_pixel(x, y)] = true
	for col: Color in BodyColors.FABLE_HAIR + BodyColors.FABLE_OUTFIT:
		check(seen.has(col), "fable: swap source %s is drawn on the walk sheet" % col.to_html(false))
	check_eq(BodyColors.FABLE_HAIR_PRESETS.size(), BodyColors.HAIR_PRESETS.size(), "fable: as many hair presets")
	check_eq(BodyColors.FABLE_OUTFIT_PRESETS.size(), BodyColors.OUTFIT_PRESETS.size(), "fable: as many outfit presets")
	check_eq(BodyColors.hair_name(2), "금발", "fable: hair preset 2 is still blond")
	ArtStyle.fable = false
	check_eq(BodyColors.outfit_name(0), "생성", "old set: outfit 0 named for its colour")


## The light in the praying cleric's hands (Character.hand_light): the body's cell of its own sheet in every direction, mirrored with the
## rig facing west; nobody else's, no other action's, not while drinking, not in the old set.
func _check_hand_light(c: Character) -> void:
	check_eq(RigData.FABLE_MAGIC_LIGHT.get_size(), RigData.FABLE_SHEETS[RigData.Anim.MAGIC].get_size(), "hand light: the magic sheet's cells")
	c.show_action(RigData.Anim.MAGIC, 3)
	check(not c.hand_light.visible, "hand light: not the paladin's")
	c.class_id = "cleric"
	var sheet: Image = RigData.FABLE_MAGIC_LIGHT.get_image()
	for dir: int in 4:
		c.direction = dir as RigData.Dir
		check(c.hand_light.visible and c.hand_light.region_rect == c.body.region_rect and c.hand_light.offset == c.body.position
			and c.hand_light.scale == c.rig.scale, "hand light %s: on the body's cell" % RigData.DIR_NAMES[dir])
		check(not sheet.get_region(Rect2i(c.hand_light.region_rect)).is_invisible(), "hand light %s: there on the casting frame" % RigData.DIR_NAMES[dir])
	check_eq(c.draw_order().size(), 2, "hand light: not a rig layer (body and lamp staff)")
	c.hands_lit = false
	c.show_action(RigData.Anim.MAGIC, 3)
	check(not c.hand_light.visible, "hand light: off while drinking")
	c.hands_lit = true
	# Another machine's cleric, as the states show it: a drink (a potion in the hand as it began, gone by its end) is no spell.
	var far: Player = Player.new()
	far.local_input = false
	far.setup(_open_world(), "cleric", Vector2(200, 200))
	far.held_from_state = true
	add_node(far)
	var sfx: Sfx = add_node(Sfx.new()) as Sfx
	sfx.open = true
	for held: StringName in [&"potion_healing", &"holy_light"]:
		sfx.played.clear()
		far.state_held = held
		far.show_state(far.sim_position, RigData.Dir.SOUTH, false, false, RigData.Anim.MAGIC, 1)
		far.state_held = &"" if held == &"potion_healing" else held
		far.show_state(far.sim_position, RigData.Dir.SOUTH, false, false, RigData.Anim.MAGIC, 20)
		check_eq(far.character.hand_light.visible, held == &"holy_light", "hand light on another machine: %s in hand" % held)
		far.show_state(far.sim_position, RigData.Dir.SOUTH, false, false, RigData.Anim.MAGIC, PlayerSim.action_ticks(RigData.Anim.MAGIC) - 1)
		check_eq(sfx.played.keys(), [&"drink" if held == &"potion_healing" else &"magic"] as Array[StringName], "and its sound")
		far.show_state(far.sim_position, RigData.Dir.SOUTH, false)
	c.show_action(RigData.Anim.THROW, 3)
	check(not c.hand_light.visible, "hand light: the magic action only")
	ArtStyle.fable = false
	c.show_action(RigData.Anim.MAGIC, 3)
	check(not c.hand_light.visible, "hand light: not in the old set")
	ArtStyle.fable = true


## 2-3 (● R70): with the new set the surface's dungeon entrance is fable-structures' arch (steps drawn in, no stairs overlay) on the old
## arch's place with its ash decal, and the fields draw its crop sheets (crops_v03's 112x48 layout; dry and watered differ only in the
## seed mound). The altar's own checks are in test_altar_tier.gd.
func _check_fable_structures() -> void:
	var d: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var rect: Rect2i = d.footprints(WorldData.PLACEABLE_ENTRANCE)[0]
	var holder: Node2D = Node2D.new()
	var layers: Array[Node2D] = []
	for i: int in 3:
		var layer: Node2D = Node2D.new()
		holder.add_child(layer)
		layers.append(layer)
	var fx: FixtureView = FixtureView.new()
	holder.add_child(fx)
	var was: bool = ArtStyle.fable
	ArtStyle.fable = true
	fx.setup(d, layers[0], layers[1], layers[2])
	var n: Node2D = fx.nodes[rect.position]
	var arch: Sprite2D = n.get_node_or_null(^"Arch") as Sprite2D
	check(arch != null and arch.texture == FixtureView.FABLE_ENTRANCE, "fable: the entrance's arch")
	check(n.get_node_or_null(^"Stairs") == null, "fable: its steps are in the picture (no stairs overlay)")
	if arch != null:
		check_eq(Vector2i(arch.position + n.position), FixtureView.arch_origin(rect, rect.end.y * Config.TILE - 1), "fable: on the arch's place")
		check_eq(FixtureView.FABLE_ENTRANCE.get_size(), FixtureView.ARCH.get_size(), "fable: the arch's canvas")
	check(fx.debris.has(rect.position) and fx.debris[rect.position].texture == FixtureView.FABLE_DEBRIS, "fable: its ash decal")
	check_eq(fx.verify()["mismatches"], 0, "fable: fixtures = data")
	var dry: Texture2D = FieldView.crop_sheet(false)
	var wet: Texture2D = FieldView.crop_sheet(true)
	check(dry != null and dry.resource_path == FieldView.FABLE_CROPS_PATHS[false], "fable: the dry crop sheet")
	check(wet != null and wet.resource_path == FieldView.FABLE_CROPS_PATHS[true], "fable: the watered one")
	if dry != null and wet != null:
		check_eq(Vector2i(dry.get_size()), Vector2i(112, 48), "fable crops: crops_v03's layout")
		var a: Image = LightGen.to_rgba8(dry.get_image())
		var b: Image = LightGen.to_rgba8(wet.get_image())
		var differ_out: int = 0
		var differ_mound: int = 0
		for y: int in 48:
			for x: int in 112:
				var ca: Color = a.get_pixel(x, y)
				var cb: Color = b.get_pixel(x, y)
				if (ca.a8 > 0 or cb.a8 > 0) and ca != cb:  # the import's alpha-border fill colours clear pixels too
					if x < 16:
						differ_mound += 1
					else:
						differ_out += 1
		check(differ_mound > 20 and differ_out == 0, "fable crops: dry and watered differ in the seed mound only (%d px, %d elsewhere)" % [differ_mound, differ_out])
	ArtStyle.fable = false
	check(FieldView.crop_sheet(false).resource_path != FieldView.FABLE_CROPS_PATHS[false], "old set: the old crop sheet")
	ArtStyle.fable = was
	holder.free()


func _check_art() -> void:
	for path: String in SIZES:
		var tex: Texture2D = load(path) as Texture2D
		if check(tex != null, "%s loads" % path):
			check_eq(Vector2i(tex.get_size()), SIZES[path], "%s size" % path)
	var repo: String = ProjectSettings.globalize_path("res://").path_join("..")
	var compared: int = 0
	for path: String in ART_SOURCES:
		var src: String = repo.path_join(ART_SOURCES[path])
		if not FileAccess.file_exists(src):
			continue
		compared += 1
		check_eq(FileAccess.get_md5(path), FileAccess.get_md5(src), "%s is a byte copy of %s" % [path, ART_SOURCES[path]])
	if compared == 0:
		note("art provenance: assets/ not found next to game/, byte comparison skipped")
	else:
		note("art provenance: %d/%d files byte-identical to assets/concept" % [compared, ART_SOURCES.size()])


## The committed table equals a fresh measurement of the sheets (R27 rule, actors/rig_measure.gd).
func _check_anchor_table() -> void:
	var t0: int = Time.get_ticks_msec()
	var torso: Array[Array] = RigMeasure.measure_all(RigData.ANCHOR_TORSO)
	var head: Array[Array] = RigMeasure.measure_all(RigData.ANCHOR_HEAD)
	var ms: int = Time.get_ticks_msec() - t0
	check_eq(str(RigAnchors.TORSO), str(torso), "rig_anchors.gd TORSO = measured (run tools/build_rig_anchors.gd)")
	check_eq(str(RigAnchors.HEAD), str(head), "rig_anchors.gd HEAD = measured (run tools/build_rig_anchors.gd)")
	var source: String = FileAccess.get_file_as_string("res://actors/rig_anchors.gd")
	check_eq(source, RigMeasure.anchors_source(torso, head), "rig_anchors.gd is exactly the tool's output")
	# 2-3: the front-village body's own table (ArtStyle.fable)
	var ft: Array[Array] = RigMeasure.measure_all(RigData.ANCHOR_TORSO, true)
	var fh: Array[Array] = RigMeasure.measure_all(RigData.ANCHOR_HEAD, true)
	check_eq(FileAccess.get_file_as_string("res://actors/rig_anchors_fable.gd"), RigMeasure.anchors_source(ft, fh, true),
		"rig_anchors_fable.gd is exactly the tool's output (run tools/build_rig_anchors.gd)")
	for anim: int in RigData.ANIM_NAMES.size():
		for row: int in RigData.ROWS:
			for f: int in RigData.frame_count(anim):
				var t: Vector2i = ft[anim][row][f]
				var h: Vector2i = fh[anim][row][f]
				check(absi(t.x) <= RigData.TORSO_RADIUS and absi(t.y) <= RigData.TORSO_RADIUS, "fable torso anchor in radius")
				check(absi(h.x) <= RigData.HEAD_RADIUS and absi(h.y) <= RigData.HEAD_RADIUS, "fable head anchor in radius")
	for anim: int in RigData.ANIM_NAMES.size():
		for row: int in RigData.ROWS:
			for f: int in RigData.frame_count(anim):
				var t: Vector2i = RigData.anchor(anim, RigData.ANCHOR_TORSO, row, f)
				var h: Vector2i = RigData.anchor(anim, RigData.ANCHOR_HEAD, row, f)
				check(absi(t.x) <= RigData.TORSO_RADIUS and absi(t.y) <= RigData.TORSO_RADIUS, "torso anchor in radius")
				check(absi(h.x) <= RigData.HEAD_RADIUS and absi(h.y) <= RigData.HEAD_RADIUS, "head anchor in radius")
			# Walk frame 0 is the reference itself.
			if anim == RigData.Anim.WALK:
				check_eq(RigData.anchor(anim, RigData.ANCHOR_TORSO, row, 0), Vector2i.ZERO, "walk frame 0 torso = 0")
				check_eq(RigData.anchor(anim, RigData.ANCHOR_HEAD, row, 0), Vector2i.ZERO, "walk frame 0 head = 0")
			check_eq(RigData.shift(anim, row), PIVOT[anim][row], "re-pivot %s %s" % [RigData.ANIM_NAMES[anim],
				RigData.DIR_NAMES[row]])
	# ● R63 face lock: in the walk the head never slides sideways and only bobs by 1 px (03-pixel 21차).
	for row: int in RigData.ROWS:
		for f: int in RigData.frame_count(RigData.Anim.WALK):
			var h: Vector2i = RigData.anchor(RigData.Anim.WALK, RigData.ANCHOR_HEAD, row, f)
			check(h.x == 0 and absi(h.y) <= 1, "walk %s frame %d head moves at most 1 px up or down" % [RigData.DIR_NAMES[row], f])
	note("anchors measured again in %d ms: idle torso %s, idle head %s" % [ms, str(torso[1]), str(head[1])])


func _new_character(class_id: String, dir: int, walking: bool = false) -> Character:
	var c: Character = Character.new()
	c.animate = false
	c.class_id = class_id
	c.direction = dir as RigData.Dir
	c.walking = walking
	return c


func _check_layer_order() -> void:
	for class_id: String in Config.CLASSES:
		var c: Character = _new_character(class_id, RigData.Dir.SOUTH)
		var expected: Array = ORDER[class_id]
		for dir: int in 4:
			c.direction = dir as RigData.Dir
			for walking: bool in [false, true]:
				c.walking = walking
				var cell: Array = expected[dir]
				var want: Array[StringName] = []
				want.assign(cell)
				check_eq(c.draw_order(), want, "%s %s draw order" % [class_id, RigData.DIR_NAMES[dir]])
		c.free()
	# Direction changes after the first refresh re-order the rig (north -> south and back).
	var miner: Character = _new_character("miner", RigData.Dir.NORTH)
	miner.direction = RigData.Dir.SOUTH
	check_eq(miner.draw_order(), [&"back", &"body"] as Array[StringName], "north -> south puts the pickaxe back behind")
	miner.direction = RigData.Dir.NORTH
	check_eq(miner.draw_order(), [&"body", &"back"] as Array[StringName], "south -> north puts the pickaxe in front")
	check(miner.signature_sprite().visible, "signature layer visible")
	var hidden: int = 0
	for slot: StringName in RigData.SLOTS:
		if slot != miner.signature.slot and miner.slots[slot].visible:
			hidden += 1
	check_eq(hidden, 0, "only the class's own signature slot is visible")
	miner.free()
	allow_error("Character: unknown class 'wizard'")
	var bad: Character = _new_character("wizard", RigData.Dir.SOUTH)
	check_eq(bad.class_id, Config.DEFAULT_CLASS, "unknown class keeps the previous class")
	bad.free()


func _check_mirror() -> void:
	for class_id: String in Config.CLASSES:
		var east: Character = _new_character(class_id, RigData.Dir.EAST, true)
		var west: Character = _new_character(class_id, RigData.Dir.WEST, true)
		for f: int in RigData.frame_count(RigData.Anim.WALK):
			east.frame = f
			west.frame = f
			check_eq(west.rig.scale, Vector2(-1, 1), "%s west mirrors the rig" % class_id)
			check_eq(east.rig.scale, Vector2(1, 1), "%s east not mirrored" % class_id)
			check_eq(west.body.region_rect, east.body.region_rect, "%s west uses the east body frame %d" % [class_id, f])
			check_eq(west.signature_sprite().region_rect, east.signature_sprite().region_rect, "%s west layer = east" % class_id)
			check_eq(west.signature_sprite().position, east.signature_sprite().position, "%s west layer pos = east" % class_id)
		for dir: int in [RigData.Dir.SOUTH, RigData.Dir.NORTH]:
			east.direction = dir as RigData.Dir
			check_eq(east.rig.scale, Vector2(1, 1), "%s %s not mirrored" % [class_id, RigData.DIR_NAMES[dir]])
		east.free()
		west.free()
	# The frame is centred on the feet, so the mirror keeps whole pixels: body x -16..16 -> 16..-16.
	check_eq(RigData.FRAME_ORIGIN, Vector2i(16, 32), "frame origin = feet (bottom centre)")


## Every class, animation, direction and frame: body frame region and signature layer position =
## v01 position + re-pivot + anchor (+ halo bob), relative to the feet.
func _check_layers_follow_anchors() -> void:
	var checked: int = 0
	for class_id: String in Config.CLASSES:
		var c: Character = _new_character(class_id, RigData.Dir.SOUTH)
		var sig: RigData.Signature = c.signature
		for anim: int in RigData.BASE_ANIMS:
			c.walking = anim == RigData.Anim.WALK
			check_eq(c.anim, anim, "walking selects the %s animation" % RigData.ANIM_NAMES[anim])
			check(c.body.texture == RigData.sheet(anim), "%s uses the %s sheet" % [class_id, RigData.ANIM_NAMES[anim]])
			for dir: int in 4:
				c.direction = dir as RigData.Dir
				var row: int = 1 if dir == RigData.Dir.WEST else dir
				for f: int in RigData.frame_count(anim):
					c.frame = f
					check_eq(c.body.region_rect, Rect2(f * 32, row * 32, 32, 32), "body frame region")
					check_eq(c.body.position, Vector2(-16, -32), "body sits on the feet")
					var bob: int = 0
					if sig.slot == RigData.SLOT_FLOAT and anim == RigData.Anim.WALK and f >= 2 and f <= 4:
						bob = -1
					var anchor: Vector2i = RigData.anchor(anim, sig.anchor, row, f)
					var pivots: Array = PIVOT[anim]
					var pivot: int = pivots[row]
					var want: Vector2i = sig.pos_v01 + Vector2i(0, pivot + bob) + anchor - Vector2i(16, 32)
					check_eq(c.signature_sprite().position, Vector2(want), "%s %s %s frame %d layer position" % [
						class_id, RigData.ANIM_NAMES[anim], RigData.DIR_NAMES[dir], f])
					checked += 1
		# Layer source cell per layout.
		for dir: int in 3:
			c.direction = dir as RigData.Dir
			var region: Rect2 = c.signature_sprite().region_rect
			match class_id:
				"paladin":
					check_eq(region, Rect2(0, dir * 32, 32, 32), "shield: first cell of row %d" % dir)
				"cleric":
					check_eq(region, Rect2(0, 0, 12, 5), "halo: whole image")
				_:
					check_eq(region, Rect2(dir * 32, 0, 32, 32), "%s: column %d" % [class_id, dir])
		c.free()
	check_eq(checked, 5 * (6 + 4) * 4, "layer positions checked")
	# The halo sits just above the head top in walk frame 0 (v03 head top rows: S 2, E 0, N 2).
	var halo: RigData.Signature = RigData.signature_for("cleric")
	for row: int in 3:
		var bottom: int = RigData.layer_frame_pos(halo, RigData.Anim.WALK, row, 0).y + 4
		check_eq(bottom, 0, "halo bottom row on row 0, above the head top (%s)" % RigData.DIR_NAMES[row])


func _check_animation() -> void:
	var c: Character = _new_character("cleric", RigData.Dir.SOUTH)
	check_eq(c.anim, RigData.Anim.IDLE, "starts idle")
	c.advance(Config.IDLE_FRAME_TIME * 0.99)
	check_eq(c.frame, 0, "idle frame holds")
	c.advance(Config.IDLE_FRAME_TIME * 0.02)
	check_eq(c.frame, 1, "idle frame advances after IDLE_FRAME_TIME")
	c.advance(Config.IDLE_FRAME_TIME * 3.0)
	check_eq(c.frame, 0, "idle wraps after 4 frames")
	c.walking = true
	check_eq([c.anim, c.frame], [RigData.Anim.WALK, 0], "walking restarts at walk frame 0")
	c.advance(Config.WALK_FRAME_TIME * 7.0 + 0.001)
	check_eq(c.frame, 1, "walk wraps after 6 frames")
	c.walking = true
	check_eq(c.frame, 1, "setting walking again does not restart")
	c.walking = false
	check_eq([c.anim, c.frame], [RigData.Anim.IDLE, 0], "stopping restarts idle")
	c.free()


func _open_world() -> WorldData:
	var data: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	for c: Vector2i in Forest.tree_cells(data):
		data.set_value(WorldData.Layer.PLACEABLE, c, WorldData.PLACEABLE_NONE)  # M7b: open ground (no trees)
	return data


func _run_ticks(data: WorldData, pos: Vector2, input: Vector2i, ticks: int) -> Vector2:
	var p: Vector2 = pos
	for i: int in ticks:
		p = Movement.step(data, p, input, TICK)
	return p


func _check_movement_open_ground() -> void:
	var data: WorldData = _open_world()
	var start: Vector2 = Vector2(400, 400)
	for input: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var p: Vector2 = _run_ticks(data, start, input, 60)
		check_between(p.distance_to(start), Config.WALK_SPEED - 0.01, Config.WALK_SPEED + 0.01, "1 s straight %s = WALK_SPEED" % input)
		check(is_equal_approx((p - start).normalized().dot(Vector2(input)), 1.0), "moves along %s" % input)
	for input: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		var p: Vector2 = _run_ticks(data, start, input, 60)
		check_between(p.distance_to(start), Config.WALK_SPEED - 0.01, Config.WALK_SPEED + 0.01, "1 s diagonal %s = WALK_SPEED" % input)
		check(is_equal_approx(absf(p.x - start.x), absf(p.y - start.y)), "diagonal %s is 45 degrees" % input)
	check_eq(Movement.step(data, start, Vector2i.ZERO, TICK), start, "no input, no move")
	check_eq(Movement.velocity(Vector2i(5, -9)), Movement.velocity(Vector2i(1, -1)), "input is clamped to -1..1")
	check_between(Config.WALK_SPEED, 64.0, 80.0, "walk speed in the M1 range")


func _check_movement_bounds() -> void:
	var data: WorldData = _open_world()
	var w: float = data.size.x * Config.TILE
	var h: float = data.size.y * Config.TILE
	check_eq(_run_ticks(data, Vector2(20, 400), Vector2i(-1, 0), 120).x, Config.FEET_HALF_WIDTH, "stops at the west edge")
	check_eq(_run_ticks(data, Vector2(w - 20, 400), Vector2i(1, 0), 120).x, w - Config.FEET_HALF_WIDTH, "stops at the east edge")
	check_eq(_run_ticks(data, Vector2(400, 60), Vector2i(0, -1), 120).y, Config.HEAD_ROOM_PX, "stops below the north edge (head room)")
	check_eq(_run_ticks(data, Vector2(400, h - 20), Vector2i(0, 1), 120).y, h, "stops at the south edge")
	var corner: Vector2 = _run_ticks(data, Vector2(30, 60), Vector2i(-1, -1), 240)
	check_eq(corner, Vector2(Config.FEET_HALF_WIDTH, Config.HEAD_ROOM_PX), "diagonal into the corner stops in the corner")
	check(Movement.can_stand(data, corner), "corner position is valid")
	check(not Movement.can_stand(data, Vector2(2, 400)), "feet box over the west edge is not valid")
	check(not Movement.can_stand(data, Vector2(400, h + 1)), "feet below the map are not valid")


func _check_movement_altar() -> void:
	var data: WorldData = _open_world()
	var fp: Rect2 = Rect2(Vector2(data.altar_rect.position * Config.TILE), Vector2(data.altar_rect.size * Config.TILE))
	check_eq(fp, Rect2(992, 736, 48, 48), "altar footprint px (3x3 at the map centre)")
	var c: Vector2 = fp.get_center()
	var hw: float = Config.FEET_HALF_WIDTH
	var west: float = float(Config.ALTAR_SIDE_CLEARANCE.x)
	var east: float = float(Config.ALTAR_SIDE_CLEARANCE.y)
	check(west > 0.0 and east > 0.0, "the altar has side clearance on both sides %s" % Config.ALTAR_SIDE_CLEARANCE)
	# North and south faces: the feet box stops flush against the footprint (no side clearance).
	check_eq(_run_ticks(data, Vector2(c.x, fp.end.y + 40), Vector2i(0, -1), 120), Vector2(c.x, fp.end.y + Config.FEET_HEIGHT),
		"from the south: feet box top touches the footprint bottom")
	check_eq(_run_ticks(data, Vector2(c.x, fp.position.y - 40), Vector2i(0, 1), 120), Vector2(c.x, fp.position.y),
		"from the north: feet touch the footprint top")
	for x: float in [fp.position.x - hw + 1.0, fp.end.x + hw - 1.0]:
		check_eq(_run_ticks(data, Vector2(x, fp.end.y + 40), Vector2i(0, -1), 120).y, fp.end.y + Config.FEET_HEIGHT,
			"from the south at the corner column x=%.0f: still flush with the footprint" % x)
	# West and east faces: while the feet are level with the footprint the side clearance holds.
	for y: float in [fp.position.y + 0.5, fp.position.y + 1.0, c.y, fp.end.y - 1.0, fp.end.y - 0.5]:
		check_eq(_run_ticks(data, Vector2(fp.position.x - 40, y), Vector2i(1, 0), 120), Vector2(fp.position.x - hw - west, y),
			"from the west at y=%.1f: the feet keep %d px from the face" % [y, roundi(west)])
		check_eq(_run_ticks(data, Vector2(fp.end.x + 40, y), Vector2i(-1, 0), 120), Vector2(fp.end.x + hw + east, y),
			"from the east at y=%.1f: the feet keep %d px from the face" % [y, roundi(east)])
	# Not level with it: on the top edge the box is above the footprint (passes along the north face);
	# on the bottom edge the character is drawn in front of the altar and stops flush as before.
	check(_run_ticks(data, Vector2(fp.position.x - 40, fp.position.y), Vector2i(1, 0), 120).x > fp.end.x + hw,
		"feet on the top edge pass along the north face")
	check_eq(_run_ticks(data, Vector2(fp.position.x - 40, fp.end.y), Vector2i(1, 0), 120), Vector2(fp.position.x - hw, fp.end.y),
		"feet on the bottom edge (drawn in front) stop flush against the footprint")
	check_eq(_run_ticks(data, Vector2(fp.end.x + 40, fp.end.y), Vector2i(-1, 0), 120), Vector2(fp.end.x + hw, fp.end.y),
		"and from the east")
	# Walking north along either face at the clearance slides past; one pixel closer, the band's
	# bottom stops the feet on the footprint's bottom edge (drawn in front there).
	var along_w: Vector2 = _run_ticks(data, Vector2(fp.position.x - hw - west, fp.end.y + 10), Vector2i(0, -1), 90)
	check(along_w.x == fp.position.x - hw - west and along_w.y < fp.position.y, "walks north along the west face (%s)" % along_w)
	var along_e: Vector2 = _run_ticks(data, Vector2(fp.end.x + hw + east, fp.end.y + 10), Vector2i(0, -1), 90)
	check(along_e.x == fp.end.x + hw + east and along_e.y < fp.position.y, "walks north along the east face (%s)" % along_e)
	check_eq(_run_ticks(data, Vector2(fp.position.x - hw - west + 1.0, fp.end.y + 10), Vector2i(0, -1), 90).y, fp.end.y,
		"one pixel closer: stops on the footprint's bottom edge")
	# Diagonal into the south face slides east along it, then passes the corner.
	var p: Vector2 = Vector2(fp.position.x + 6, fp.end.y + 10)
	for i: int in 30:
		p = Movement.step(data, p, Vector2i(1, -1), TICK)
	check_eq(p.y, fp.end.y + Config.FEET_HEIGHT, "diagonal slides along the south face")
	check(p.x > fp.position.x + 6 + 20, "and keeps moving east (%.1f)" % p.x)
	# Diagonal into the west face slides north along it (26 ticks: still level with the footprint).
	p = Vector2(fp.position.x - 30, c.y)
	for i: int in 26:
		p = Movement.step(data, p, Vector2i(1, -1), TICK)
	check(p.x == fp.position.x - hw - west and p.y > fp.position.y and p.y < c.y - 20.0,
		"diagonal slides north along the west face (%s)" % p)
	# Box edges: touching is allowed, half a pixel more is not.
	check(Movement.can_stand(data, Vector2(fp.position.x - hw - west, c.y)), "touching the west band is allowed")
	check(not Movement.can_stand(data, Vector2(fp.position.x - hw - west + 0.5, c.y)), "half a pixel into the west band is blocked")
	check(Movement.can_stand(data, Vector2(fp.end.x + hw + east, c.y)), "touching the east band is allowed")
	check(not Movement.can_stand(data, Vector2(fp.end.x + hw + east - 0.5, c.y)), "half a pixel into the east band is blocked")
	check(Movement.can_stand(data, Vector2(fp.position.x - hw, fp.end.y)), "beside the footprint on its bottom edge is allowed")
	check(not Movement.can_stand(data, c), "standing on the altar is blocked")
	check_eq(Movement.blocked_cells(data, fp).size(), 9, "all 9 footprint cells are blocked")
	check_eq(Movement.side_bands(data).size(), 2, "two side bands")
	check(Movement.side_bands(WorldData.new(Vector2i(8, 8))).is_empty(), "no altar, no side bands")
	# Already inside (bad data): moving out is allowed, not stuck.
	var out: Vector2 = _run_ticks(data, Vector2(fp.position.x + 2, c.y), Vector2i(-1, 0), 30)
	check(out.x < fp.position.x - hw - west + 0.01, "a player inside the footprint can walk out (%.1f)" % out.x)


## Body pixels (dx, dy from the feet) of every frame of the base body facing `dir`, walk and idle.
static func _body_pixels(dir: int) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	var row: int = RigData.sheet_row(dir)
	for anim: int in RigData.BASE_ANIMS:
		var sheet: Image = LightGen.to_rgba8(RigData.sheet(anim).get_image())
		for f: int in RigData.frame_count(anim):
			var r: Rect2i = RigData.body_rect(row, f, anim)
			for y: int in r.size.y:
				for x: int in r.size.x:
					if sheet.get_pixel(r.position.x + x, r.position.y + y).a8 == 0:
						continue
					var dx: int = x - RigData.FRAME_ORIGIN.x
					if RigData.is_mirrored(dir):
						dx = -dx - 1
					out[Vector2i(dx, y - RigData.FRAME_ORIGIN.y)] = true
	return out


## Pixels of `pixels` (offsets from the node at `node`) that land on an opaque altar art pixel.
static func _on_altar_art(pixels: Dictionary[Vector2i, bool], node: Vector2i, art: Image, art_origin: Vector2i) -> int:
	var n: int = 0
	for offset: Vector2i in pixels:
		var a: Vector2i = node + offset - art_origin
		if a.x >= 0 and a.y >= 0 and a.x < art.get_width() and a.y < art.get_height() and art.get_pixel(a.x, a.y).a8 > 0:
			n += 1
	return n


## The side clearance is measured, not guessed: the base body's widest reach left / right of the
## feet (every direction and frame) against the altar art's opaque columns. Then, pressed against
## either face at every level row, no body pixel of any frame lies on the altar art (the character
## is drawn behind the altar there, so it would be hidden). Carried gear is measured and noted.
func _check_altar_side_clearance() -> void:
	var reach_left: int = 0
	var reach_right: int = 0
	var body: Array[Dictionary] = []
	for dir: int in 4:
		var px: Dictionary[Vector2i, bool] = _body_pixels(dir)
		body.append(px)
		for offset: Vector2i in px:
			reach_left = maxi(reach_left, -offset.x)
			reach_right = maxi(reach_right, offset.x)
	var art: Image = LightGen.to_rgba8(Altar.LIT.get_image())
	var art_left: int = art.get_width()
	var art_right: int = -1
	for y: int in art.get_height():
		for x: int in art.get_width():
			if art.get_pixel(x, y).a8 > 0:
				art_left = mini(art_left, x)
				art_right = maxi(art_right, x)
	var hw: int = roundi(Config.FEET_HALF_WIDTH)
	var fp_w: int = Config.ALTAR_FOOTPRINT.x * Config.TILE
	# West: node.x + reach_right < footprint x + art_left. East: node.x - reach_left > footprint x + art_right.
	var want: Vector2i = Vector2i(maxi(0, reach_right + 1 - art_left - hw), maxi(0, art_right + 1 + reach_left - fp_w - hw))
	check_eq(Config.ALTAR_SIDE_CLEARANCE, want, "side clearance from the body reach (left %d, right %d px) and the art columns %d..%d" % [
		reach_left, reach_right, art_left, art_right])
	note("altar side clearance %s: body reaches %d px left / %d px right of the feet, altar art opaque columns %d..%d of %d" % [
		Config.ALTAR_SIDE_CLEARANCE, reach_left, reach_right, art_left, art_right, fp_w])
	var data: WorldData = _open_world()
	var fp: Rect2i = Rect2i(data.altar_rect.position * Config.TILE, data.altar_rect.size * Config.TILE)
	var altar_y: int = fp.end.y  # the Altar node's y: characters whose feet are above it are drawn behind it
	var hidden: int = 0
	var rows: int = 0
	var pressed_x: Vector2i = Vector2i(-1, -1)
	for y: int in range(fp.position.y + 1, fp.end.y):
		for side: int in 2:
			var start: Vector2 = Vector2(fp.position.x - 40 if side == 0 else fp.end.x + 40, y)
			var pressed: Vector2 = _run_ticks(data, start, Vector2i(1 if side == 0 else -1, 0), 120)
			var node: Vector2i = Vector2i(pressed.round())
			if node.y >= altar_y:
				continue
			rows += 1
			pressed_x[side] = node.x
			for dir: int in 4:
				var px: Dictionary[Vector2i, bool] = body[dir]
				hidden += _on_altar_art(px, node, art, fp.position)
	check(rows >= 2 * (fp.size.y - 2), "pressed against both faces at every level row (%d)" % rows)
	check_eq(hidden, 0, "no body pixel of any frame lies on the altar art while pressed against a side face")
	# Carried gear (back, arm, waist, float layers) may reach further than the body: how far behind
	# the art's edge it can get at the pressed positions (README known issues).
	var gear: Array = _widest_composites()
	var gear_left: int = gear[0]
	var gear_right: int = gear[1]
	var behind_west: int = pressed_x.x + gear_right - (fp.position.x + art_left) + 1
	var behind_east: int = (fp.position.x + art_right) - (pressed_x.y - gear_left) + 1
	note("altar sides: carried gear can still reach %d px behind the west edge (%s) and %d px behind the east edge (%s); the body never" % [
		maxi(behind_west, 0), gear[3], maxi(behind_east, 0), gear[2]])


## [widest reach left of the feet, right of the feet, which composite reaches left, which right] over
## every class, direction and frame (body + signature layer, tools/check_render.gd compose()).
static func _widest_composites() -> Array:
	var left: int = 0
	var right: int = 0
	var which_left: String = ""
	var which_right: String = ""
	for class_id: String in Config.CLASSES:
		for dir: int in 4:
			for anim: int in RigData.BASE_ANIMS:
				for f: int in RigData.frame_count(anim):
					var used: Rect2i = CheckRender.compose(class_id, dir, anim, f).get_used_rect()
					var name: String = "%s facing %s" % [class_id, RigData.DIR_NAMES[dir]]
					if 32 - used.position.x > left:
						left = 32 - used.position.x
						which_left = name
					if used.end.x - 1 - 32 > right:
						right = used.end.x - 1 - 32
						which_right = name
	return [left, right, which_left, which_right]


## Random walks never end inside the altar or outside the map, and are deterministic.
func _check_movement_never_blocked() -> void:
	var data: WorldData = _open_world()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var inputs: Array[Vector2i] = []
	rng.seed = 7
	for i: int in 3000:
		if i % 20 == 0:
			inputs.append(Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1)))
		else:
			inputs.append(inputs[i - 1])
	var runs: Array[PackedVector2Array] = []
	var bad: int = 0
	for run_index: int in 2:
		var p: Vector2 = data.altar_center_px() + Vector2(Config.SPAWN_SLOTS[0])
		var trail: PackedVector2Array = []
		for input: Vector2i in inputs:
			p = Movement.step(data, p, input, TICK)
			trail.append(p)
			if not Movement.can_stand(data, p):
				bad += 1
		runs.append(trail)
	check_eq(bad, 0, "random walk (2 x 3000 ticks) never stands on the altar or off the map")
	check(runs[0] == runs[1], "same inputs -> same positions (deterministic)")


## Drawing between simulation ticks (Player.update_draw / draw_position): whole pixels, from the
## previous tick to the current one, simulation untouched. On a 144 Hz display (frames every 1/144 s,
## ticks every 1/60 s) the drawn steps become even.
func _check_draw_smoothing() -> void:
	var a: Vector2 = Vector2(10.0, 20.0)
	check_eq(Player.draw_position(a, Vector2(11.2, 20.0), 0.0), Vector2(10, 20), "fraction 0 = the previous tick")
	check_eq(Player.draw_position(a, Vector2(11.2, 20.0), 1.0), Vector2(11, 20), "fraction 1 = this tick, rounded")
	check_eq(Player.draw_position(a, Vector2(14.0, 26.0), 0.5), Vector2(12, 23), "half way between the ticks")
	check_eq(Player.draw_position(a, Vector2(14.0, 26.0), 0.3), Vector2(11, 22), "rounded to whole pixels")
	check_eq(Player.draw_position(a, Vector2(14.0, 26.0), 1.7), Vector2(14, 26), "fraction clamped to 1")
	check_eq(Player.draw_position(a, Vector2(14.0, 26.0), -0.5), Vector2(10, 20), "and to 0")
	var data: WorldData = _open_world()
	var start: Vector2 = Vector2(400.3, 400.0)
	var smooth: Player = Player.new()
	var plain: Player = Player.new()
	plain.smooth_draw = false
	for p: Player in [smooth, plain]:
		p.local_input = false
		p.setup(data, "paladin", start, RigData.Dir.SOUTH)
	check(smooth.smooth_draw, "players draw between ticks by default")
	# One second walking east (and a stop), physics at 60 Hz, frames at 144 Hz.
	var frames: int = 144
	var ticks_done: int = 0
	var steps_smooth: Dictionary[int, int] = {}
	var steps_plain: Dictionary[int, int] = {}
	var prev_smooth: float = smooth.position.x
	var prev_plain: float = plain.position.x
	var same_sim: bool = true
	var off_segment: int = 0
	for frame: int in range(1, frames + 1):
		var t: float = float(frame) / frames
		while (ticks_done + 1) * TICK <= t + 1e-9:
			ticks_done += 1
			var input: Vector2i = Vector2i(1, 0) if ticks_done <= 50 else Vector2i.ZERO
			for p: Player in [smooth, plain]:
				p.begin_tick()
				p.apply_input(input, TICK)
			same_sim = same_sim and smooth.sim_position == plain.sim_position and smooth.facing == plain.facing \
				and smooth.walking == plain.walking
		var fraction: float = (t - ticks_done * TICK) / TICK
		smooth.update_draw(fraction)
		plain.update_draw(fraction)
		var lo: float = minf(smooth.tick_from.x, smooth.sim_position.x)
		var hi: float = maxf(smooth.tick_from.x, smooth.sim_position.x)
		if smooth.position.x < roundf(lo) or smooth.position.x > roundf(hi):
			off_segment += 1
		var ds: int = roundi(smooth.position.x - prev_smooth)
		var dp: int = roundi(plain.position.x - prev_plain)
		steps_smooth[ds] = steps_smooth.get(ds, 0) + 1
		steps_plain[dp] = steps_plain.get(dp, 0) + 1
		prev_smooth = smooth.position.x
		prev_plain = plain.position.x
	check(same_sim, "drawing between ticks never changes the simulation (position, facing, walking)")
	check_eq(off_segment, 0, "drawn between the previous and this tick, every frame")
	check_eq(smooth.position, smooth.sim_position.round(), "after the stop: drawn exactly on the simulation")
	check_eq(smooth.position, plain.position, "and where plain drawing puts it")
	check(not steps_smooth.has(2), "no 2 px jump between two 144 Hz frames %s" % steps_smooth)
	check(steps_plain.has(2), "(plain drawing at the rounded tick position does jump 2 px %s)" % steps_plain)
	note("144 Hz frames over 50 walking ticks: drawn x steps between ticks %s, at the rounded tick %s (px: frames)" % [
		steps_smooth, steps_plain])
	# A correction (show_state without tick) moves the whole step; an unchanged state changes nothing.
	smooth.teleport(Vector2(100.0, 100.0))
	smooth.begin_tick()
	smooth.apply_input(Vector2i(1, 0), TICK)
	check_eq(smooth.tick_from, Vector2(100.0, 100.0), "the step is drawn from where the tick started")
	smooth.show_state(smooth.sim_position, smooth.facing, smooth.walking)
	check_eq(smooth.tick_from, Vector2(100.0, 100.0), "an unchanged state keeps the drawing step")
	smooth.show_state(smooth.sim_position + Vector2(0, 5), smooth.facing, smooth.walking)
	check_eq(smooth.tick_from, Vector2(100.0, 105.0), "a correction moves the whole step")
	# A client's predicted step: begin_tick, then the step shown as part of the tick.
	var before_tick: Vector2 = smooth.sim_position
	smooth.begin_tick()
	smooth.show_state(before_tick + Vector2(1.2, 0), smooth.facing, true, true)
	check(smooth.tick_from == before_tick and smooth.sim_position == before_tick + Vector2(1.2, 0),
		"a predicted step is drawn from the tick's start")
	smooth.update_draw(0.5)
	check_eq(smooth.position, (before_tick + Vector2(0.6, 0)).round(), "half way through it at fraction 0.5")
	# A tick that does not move the player (a host-side player whose frame is late): it stands still,
	# it does not jump back to where the previous tick started.
	smooth.begin_tick()
	smooth.update_draw(0.0)
	check_eq(smooth.position, smooth.sim_position.round(), "a tick without a step draws the player where it is")
	# Two frames in one tick (a client caught up by one frame) are still drawn between the ends.
	smooth.teleport(Vector2(200.0, 200.0))
	smooth.begin_tick()
	smooth.apply_input(Vector2i(1, 0), TICK)
	smooth.apply_input(Vector2i(1, 0), TICK)
	smooth.update_draw(0.5)
	check_eq(smooth.position, Vector2(201, 200), "two steps in a tick: drawn half way at fraction 0.5")
	# Many frames in one tick (the host catching a client up after a hitch) going around the altar's
	# corner: the straight line between the tick's ends cuts through the altar, so the tick is drawn
	# at its end, never on that line.
	var world: WorldData = SurfaceGen.generate(Config.DEFAULT_SEED)
	var altar_px: Rect2 = Rect2(Vector2(world.altar_rect.position * Config.TILE), Vector2(world.altar_rect.size * Config.TILE))
	var corner: Player = Player.new()
	corner.local_input = false
	corner.setup(world, "archer", altar_px.position + Vector2(-14.0, altar_px.size.y + 12.0), RigData.Dir.NORTH)
	corner.begin_tick()
	for i: int in 60:
		corner.apply_input(Vector2i(0, -1), TICK)  # north past the altar's west side
	for i: int in 30:
		corner.apply_input(Vector2i(1, 0), TICK)  # then east above its north side
	var inside: int = 0
	var off_end: int = 0
	for k: int in 11:
		corner.update_draw(k / 10.0)
		if corner.position != corner.sim_position.round():
			off_end += 1
		if altar_px.has_point(corner.position + Vector2(0.0, -1.0)):
			inside += 1
	var chord_mid: Vector2 = Player.draw_position(corner.tick_from, corner.sim_position, 0.5)
	check(altar_px.has_point(chord_mid + Vector2(0.0, -1.0)), "(the chord of this tick does cross the altar at %s)" % chord_mid)
	check(off_end == 0 and inside == 0, "a 90-step tick is drawn where it ended, never inside the altar (%d off, %d inside)" % [
		off_end, inside])
	check(corner.sim_position.y < altar_px.position.y and corner.sim_position.x > altar_px.position.x,
		"(the steps really went around the corner: %s)" % corner.sim_position)
	corner.free()
	smooth.free()
	plain.free()


func _check_facing() -> void:
	var S: int = RigData.Dir.SOUTH
	var E: int = RigData.Dir.EAST
	var N: int = RigData.Dir.NORTH
	var W: int = RigData.Dir.WEST
	var cases: Array[Array] = [
		[Vector2i(0, 0), S, S], [Vector2i(0, 0), W, W],
		[Vector2i(1, 0), S, E], [Vector2i(-1, 0), S, W], [Vector2i(0, -1), E, N], [Vector2i(0, 1), N, S],
		[Vector2i(1, -1), N, N], [Vector2i(1, -1), E, E], [Vector2i(1, -1), S, E], [Vector2i(1, -1), W, E],
		[Vector2i(-1, 1), S, S], [Vector2i(-1, 1), N, W],
	]
	for case: Array in cases:
		var input: Vector2i = case[0]
		var current: int = case[1]
		var want: int = case[2]
		check_eq(Movement.facing_for(input, current), want, "facing for %s from %s" % [input, RigData.DIR_NAMES[current]])
	check_eq(RigData.facing_toward(Vector2(0, 0), Vector2(10, 3)), E, "facing toward east")
	check_eq(RigData.facing_toward(Vector2(0, 0), Vector2(-3, -10)), N, "facing toward north")


## Playtest p2-start-1: a chip (a tree or a wall taking a swing) in the new set is the hurt spark's half size beside the tile's middle, where a
## swinger standing south of it has his head: on the side away from the swinger, either side when he stands square below it or the host is
## not a player (a wall's, GameWorld). The old set's stays full size on the middle.
func _check_chip_spark() -> void:
	var feel: Feel = add_node(Feel.new()) as Feel
	var data: WorldData = _open_world()
	var tree: Vector2i = Vector2i(40, 40)
	var mid: Vector2 = Vector2(tree * Config.TILE) + Vector2(Config.TILE, Config.TILE) / 2.0
	var p: Player = Player.new()
	p.local_input = false
	p.setup(data, "miner", mid + Vector2(0.0, Config.TILE), RigData.Dir.NORTH)
	add_node(p)
	var wall: Node2D = add_node(Node2D.new()) as Node2D
	var was: bool = ArtStyle.fable
	var side_far: float = Feel.HURT_SIDE_PX - Config.FEEL_SCATTER_PX * Feel.HURT_SCALE - 1.0
	for case: Array in [[false, 0.0, true], [true, 0.0, true], [true, -6.0, true], [true, 6.0, true], [true, 0.0, false]]:
		ArtStyle.fable = case[0]
		var stand: float = case[1]
		p.teleport(mid + Vector2(stand, Config.TILE))
		feel._chip_frame = -1  # as on a new frame (one chip a frame, a few effects a frame)
		feel._frame = -1
		Feel.chip(p if case[2] else wall, tree, true)
		var spark: Feel.Spark = feel.get_child(feel.get_child_count() - 1) as Feel.Spark
		var dx: float = spark.position.x - mid.x if spark != null else INF
		var what: String = "%s, %s" % ["new set" if case[0] else "old set", ("swinger %+.0f px" % stand) if case[2] else "a wall"]
		if not case[0]:
			check(spark != null and spark.scale.x == 1.0 and absf(dx) <= Config.FEEL_SCATTER_PX, "%s: full size on the middle (%.0f)" % [what, dx])
		elif stand == 0.0:
			check(spark != null and is_equal_approx(spark.scale.x, Feel.HURT_SCALE) and absf(dx) >= side_far,
				"%s: half size beside the middle (%.0f)" % [what, dx])
		else:
			check(spark != null and is_equal_approx(spark.scale.x, Feel.HURT_SCALE) and dx * -signf(stand) >= side_far,
				"%s: half size on the side away from him (%.0f)" % [what, dx])
	ArtStyle.fable = was
	for n: Node in [feel, p, wall]:
		n.get_parent().remove_child(n)
		n.free()


## Playtest p2-dungeon2-3: a root the saint calls rises on a player's feet (a scatter pool is centred on him) and tied with him in the y-sort,
## drawn over him whole. A root's node sorts a few px above its feet, so a player standing on them draws in front, its picture (and the old
## set's roots sign) where it was; other kinds sort at their feet. Either set.
func _check_root_sort() -> void:
	var was: bool = ArtStyle.fable
	var feet: Vector2 = Vector2(200.0, 300.0)
	for fable: bool in [false, true]:
		ArtStyle.fable = fable
		for k: StringName in [HereticSim.ROOT, HereticSim.KNIFE]:
			var h: HereticSim = HereticSim.new()
			h.make(k, false)
			h.pos = feet
			var node: Heretic = add_node(Heretic.new()) as Heretic
			node.show_sim(h)
			var drawn: bool = node.position + node.rig.position == feet and node.position + node.kind_sign.position == feet
			if k == HereticSim.ROOT:
				check(node.position.x == feet.x and node.position.y < feet.y and drawn,
					"a root sorts above its feet (%s), drawn on them (fable %s)" % [node.position, fable])
			else:
				check(node.position == feet and drawn, "a %s sorts at its feet (fable %s)" % [k, fable])
			node.get_parent().remove_child(node)
			node.free()
	ArtStyle.fable = was


func _check_spawn_slots() -> void:
	var data: WorldData = _open_world()
	var zone: SafeZone = SafeZone.for_world(data)
	check_eq(Config.SPAWN_SLOTS.size(), Config.MAX_PLAYERS, "one spawn slot per player (9)")
	var boxes: Array[Rect2] = []
	for i: int in Config.SPAWN_SLOTS.size():
		var p: Vector2 = data.altar_center_px() + Vector2(Config.SPAWN_SLOTS[i])
		check(Movement.can_stand(data, p), "spawn slot %d is free ground" % i)
		check(zone.is_in_safe_zone(p), "spawn slot %d is inside the safe zone" % i)
		var box: Rect2 = Rect2(p - Vector2(12, 28), Vector2(24, 28))
		for other: Rect2 in boxes:
			check(not other.intersects(box), "spawn slot %d does not overlap an earlier one" % i)
		boxes.append(box)


func _check_main_scene() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if not check(packed != null, "main.tscn loads"):
		return
	var main: Main = packed.instantiate() as Main
	if not check(main != null, "main.tscn root is Main"):
		return
	CliOptions.current().dummies = true  # --dummies (R92: a plain start has none)
	add_node(main)
	await await_frames(2)
	var world: GameWorld = main.world
	if not check(world.data != null and main.player != null, "world generated and local player spawned"):
		return
	check(world.camera == null, "main.tscn drops the free camera")
	check(main.camera.is_current(), "player camera is current")
	check(world.entities.y_sort_enabled, "entities are y-sorted")
	check(world.altar != null and world.altar.get_parent() == world.entities, "altar is in the y-sorted entities")
	check_eq(world.altar.position.y, float(world.data.altar_rect.end.y * Config.TILE), "altar sorts by its footprint bottom")
	var player: Player = main.player
	var want_class: String = CliOptions.current().class_id if not CliOptions.current().class_id.is_empty() else Config.DEFAULT_CLASS
	check_eq(player.class_id(), want_class, "local player class from --class (default %s)" % Config.DEFAULT_CLASS)
	check(player.get_parent() == world.entities, "player is in the y-sorted entities")
	check_eq(player.sim_position, world.spawn_point(0), "player on spawn slot 0")
	check_eq(player.facing, Config.SPAWN_FACING, "player starts facing Config.SPAWN_FACING")
	check_eq(int(player.character.direction), Config.SPAWN_FACING, "player drawn facing Config.SPAWN_FACING")
	check_eq(player.position, player.sim_position.round(), "player node on whole pixels")
	var classes: PackedStringArray = [player.class_id()]
	for i: int in main.dummies.size():
		var d: Character = main.dummies[i]
		classes.append(d.class_id)
		check(d.get_parent() == world.entities, "dummy %s is y-sorted" % d.class_id)
		check_eq(d.position, world.spawn_point(i + 1), "dummy %s on slot %d" % [d.class_id, i + 1])
		check_eq(int(d.direction), RigData.facing_toward(d.position, world.data.altar_center_px()), "dummy %s faces the altar" % d.class_id)
		check(not d.walking, "dummy %s stands (idle)" % d.class_id)
		check(world.is_in_safe_zone(d.position), "dummy %s stands in the light" % d.class_id)
	classes.sort()
	var all: PackedStringArray = Config.CLASSES.duplicate()
	all.sort()
	check_eq(classes, all, "all five slice classes are on screen")
	check(world.is_in_safe_zone(player.position), "spawn is safe")
	# Camera centred on the player, whole pixels.
	check_eq(main.camera.get_screen_center_position(), player.position, "camera centred on the player")

	# Keys: move_right for some physics ticks moves the player east, faces east, walks.
	check_eq(Player.read_input(), Vector2i.ZERO, "no keys -> no input")
	var x0: float = player.sim_position.x
	Input.action_press("move_right")
	Input.action_press("move_down")
	check_eq(Player.read_input(), Vector2i(1, 1), "move_right + move_down -> (1, 1)")
	Input.action_release("move_down")
	for i: int in 12:  # spawn slot 0 is 20 px from the altar's west side band: stay clear of it
		await tree.physics_frame
	check(player.character.walking, "walking while the key is held")
	Input.action_release("move_right")
	await tree.physics_frame
	await tree.physics_frame
	var moved: float = player.sim_position.x - x0
	var step: float = Config.WALK_SPEED * TICK
	check(moved > step * 6.0, "move_right moved the player east (%.2f px)" % moved)
	check(absf(moved / step - roundf(moved / step)) < 0.01, "moved a whole number of ticks (%.2f px)" % moved)
	check_eq(player.facing, RigData.Dir.EAST, "faces east")
	check(not player.character.walking, "idle after release")
	await await_frames(1)
	check(player.tick_from == player.sim_position and player.position == player.sim_position.round(),
		"standing: each physics tick starts the drawing where the player is (drawn at %s, sim %s)" % [player.position,
		player.sim_position])
	check_eq(main.camera.get_screen_center_position(), player.position, "camera follows the player")
	check_eq(main.camera.global_position, main.camera.global_position.round(), "camera on whole pixels")
	# Camera clamps at the map corners.
	player.local_input = false
	var view: Vector2 = main.camera.get_viewport_rect().size
	var map: Rect2 = world.map_rect_px()
	player.teleport(Vector2(10, 40))
	await await_frames(1)
	check_eq(main.camera.get_screen_center_position(), (view / 2.0).round(), "camera clamps at the north-west corner")
	player.teleport(map.end - Vector2(10, 0))
	await await_frames(1)
	check_eq(main.camera.get_screen_center_position(), (map.end - view / 2.0).round(), "camera clamps at the south-east corner")
	# Safe-zone rule for logic.
	check(not world.is_in_safe_zone(player.position), "far corner is not safe")
	var edge: Vector2 = world.safe_zone.center + Vector2(world.safe_zone.radius, 0)
	check(world.is_in_safe_zone(edge), "exactly on the radius is safe")
	check(not world.is_in_safe_zone(edge + Vector2(0.01, 0)), "just past the radius is not")
	# Evening toggle (F4 action).
	check(world.lighting.evening_on, "evening on by default")
	var press: InputEventAction = InputEventAction.new()
	press.action = &"toggle_evening"
	press.pressed = true
	Input.parse_input_event(press)
	await await_frames(2)
	check(not world.lighting.evening_on and not world.lighting.evening.visible, "toggle_evening turns the evening off")
	check(not world.lighting.altar_light.ground_light.enabled and not world.lighting.altar_light.actor_light.enabled,
		"and the altar light")
	Input.parse_input_event(press)
	await await_frames(2)
	check(world.lighting.evening_on and world.lighting.evening.visible and world.lighting.altar_light.is_lit(),
		"toggle_evening again turns both back on")
	# Respawn with another local class: the other four become dummies.
	main.spawn("cleric")
	check_eq(main.player.class_id(), "cleric", "respawn as cleric")
	var dummy_classes: PackedStringArray = []
	for d: Character in main.dummies:
		dummy_classes.append(d.class_id)
	check_eq(dummy_classes, PackedStringArray(["paladin", "miner", "archer", "herbalist"]), "dummies are the other classes")
	var items: int = world.items.plants.size() + world.items.drops.size()
	var trees: int = Forest.tree_cells(world.data).size()
	var creatures: int = main.combat_views[Config.MAP_SURFACE].creatures.size()  # M11a: the herd's views
	var shrines: int = world.data.footprints(WorldData.PLACEABLE_ASH_SHRINE).size()  # 2-3: the ash zones' small shrines (offline)
	check_eq(shrines, Config.ASH_ZONE_COUNT, "2-3: the offline game put the ash zones' shrines down")
	check_eq(world.entities.get_child_count() - items - trees - creatures - shrines, 1 + 1 + 4 + 1 + 1 + 1,
		"entities: altar + player + 4 dummies (old ones freed) + the dungeon entrance (M3a) + the merchant (M8a) + the second entrance (R75) besides the %d gatherables and drops (M2b), the %d trees (M7b) and the %d small shrines (2-3)" % [items, trees, shrines])
	# R92 (사람이 정함): a plain start, whatever the character: nobody stands there.
	CliOptions.current().dummies = false
	main.spawn("cleric")
	check(main.dummies.is_empty() and world.entities.get_children().all(func(n: Node) -> bool: return not n.name.begins_with("Dummy_")),
		"R92: without --dummies only the player stands at the start")
	check(CliOptions.parse(PackedStringArray(["--dummies"])).dummies and not CliOptions.parse(PackedStringArray()).dummies, "R92: the flag asks for them")
