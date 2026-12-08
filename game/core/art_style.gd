class_name ArtStyle
extends RefCounted
## 2-2b (game-concept §14, ● R67 새 화풍, concept-art-brief §5.6): which picture set the screen draws. View only: the world, the
## rules and the wire are the same either way, so two machines in one session may differ.
## false = the pictures from before R67. PROVISIONAL default (brief §5.6 ○: the person judges the new style by playing first).
## true = the front-village set, assets/concept/04-env/fable-surface (src/build.py) copied byte for byte to res://art/fable/:
##   the surface ground (world/tilesets/surface_fable.tres), trees and stumps, the gatherables on the ground, ground decor
##   (world/decor_view.gd), and the player body's walk and idle (actors/rig_data.gd). Everything else keeps its old picture
##   (body actions and poses show a still of the new body, see RigData; signature layers, colour presets, enemies, the altar,
##   the dungeon, item icons).
## Set before a world is drawn: --fable-art (core/cli.gd) or the start menu's setting (core/game_settings.gd).

const DIR: String = "res://art/fable/"

static var fable: bool = false
## --fable-art was given: the menu's setting cannot turn the set off for this run.
static var forced: bool = false
## A game is running (Main is in the tree): the set stays as it is until the game ends, so the pause menu's setting takes effect at
## the next start (the ground, trees and decor are drawn once; the two sets must not mix on one screen).
static var locked: bool = false
