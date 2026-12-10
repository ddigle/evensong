class_name ArtStyle
extends RefCounted
## 2-2b (game-concept §14, ● R67 새 화풍, concept-art-brief §5.6): which picture set the screen draws. View only: the world, the
## rules and the wire are the same either way, so two machines in one session may differ.
## false = the pictures from before R67. true = the front-village set, assets/concept/04-env/fable-surface (src/build.py,
## src/actions.py) copied byte for byte to res://art/fable/: the surface ground (world/tilesets/surface_fable.tres), trees and stumps,
## the gatherables on the ground, ground decor (world/decor_view.gd), and the player body: walk, idle, the 11 body actions and poses,
## the 5 signature layers and the colour presets (actors/rig_data.gd, actors/body_colors.gd). 2-3: also the altar at both tiers
## (world/altar.gd), the surface's dungeon entrance (world/fixture_view.gd) and the crops (world/field_view.gd), from
## assets/concept/04-env/fable-structures (src/build.py); the five surface creatures (actors/creature_view.gd) and the pilgrim merchant
## (world/merchant_view.gd), from assets/concept/03-pixel/fable-creatures (src/build_f02.py; the merchant src/build.py). 2-3: the heretics
## (actors/heretic_art.gd) and every item's icon in the hotbar, inventory, chest, shop, crafting panel and on the ground as a drop (items/item_icons.gd,
## assets/concept/05-ui/fable-icons). 2-3 (R75): the second dungeon: its tiles, corrupted floor and silver (world/cave_view.gd), its
## entrance on the surface (world/fixture_view.gd; both res://art/fable/dungeon2/, assets/concept/04-env/fable-dungeon2) and the corrupted
## with their effects (res://art/fable/corrupted/, assets/concept/03-pixel/fable-corrupted). 2-3: the crafting stations, the storage chest
## (shut and open), the placed lantern, the lantern post and the sack (world/fixture_view.gd) and the built walls, doors and floor pieces
## (world/build_view.gd, world/build_ghost.gd; res://art/fable/stations/, assets/concept/04-env/fable-stations). The first dungeon
## (res://art/fable/dungeon1/, assets/concept/04-env/fable-dungeon1): its tiles, copper, iron and wall decor (world/cave_view.gd), floor
## decor (world/decor_view.gd), the heretic shrine with its fire; and, in both dungeons, the cracks, the wall torches and the way out
## (world/fixture_view.gd). The heretic leader, his pillars and his fight's effects (combat/leader_art.gd, res://art/fable/leader/,
## assets/concept/03-pixel/fable-leader). The marks over heads, the HP bars (actors/hp_bar.gd) and the projectiles (combat/shot_art.gd;
## 05-ui/fable-marks, 03-pixel/fable-shots).
## 2-3 (● R70, 2026-12-08): the new set is the default of the start menu (GameSettings.FABLE_DEFAULT; the old set stays a setting).
## This variable's own default stays false: a game started by flags (tests, bots, sessions) draws the old set unless --fable-art,
## so world seeds and the tests do not move.
## Set before a world is drawn: --fable-art (core/cli.gd) or the start menu's setting (core/game_settings.gd).

const DIR: String = "res://art/fable/"

static var fable: bool = false
## --fable-art was given: the menu's setting cannot turn the set off for this run.
static var forced: bool = false
## A game is running (Main is in the tree): the set stays as it is until the game ends, so the pause menu's setting takes effect at
## the next start (the ground, trees and decor are drawn once; the two sets must not mix on one screen).
static var locked: bool = false
