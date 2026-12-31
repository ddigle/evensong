class_name Burst3D
extends Splash3D
## View only, as Splash3D: the bursts (Arena.Burst) that are drawn anew for a picture of whole dots, each kind by one of these, in place of its strip, which
## CombatView leaves out there. The ring on the ground (SkillVfx.GROUND) stays.

## Burst kind -> its pictures: of each its sheet of ShotArt, its cell and its foot (px, as CELL and FOOT) and, where a kind has two, for a burst of which radius (px)
## it is drawn (the nearest is taken).
##   sack   a bloated one bursts: the light in him comes out through the rents, what filled him runs out over the rules' circle and no farther, and his sack comes
##          down in flaps. It soon is bare in the middle: the pool lies there, and whoever stands behind is seen.
##   splat  a root's spit that ended (HereticKindsView.splashes: no burst of the arena's): where it flew, and its drops on the ground under that
##   dug    the ground breaks open: earth, and torn roots
##   clear  a corruption pool cleansed: it burns away in light from its rim in, and thin steam goes up
##   doused burning ground put out: its flames sink to embers, a few threads of smoke
const SPLAT: int = -1
const OF: Dictionary[int, Array] = {Arena.BurstKind.BODY_BURST: [["sack", 288.0 / MapCam.DOTS_PX, 44.0 / MapCam.DOTS_PX, 32.0]],
	SPLAT: [["splat", 192.0 / MapCam.DOTS_PX, 38.0 / MapCam.DOTS_PX, 0.0]], Arena.BurstKind.ROOT_DUG: [["dug", 192.0 / MapCam.DOTS_PX, 38.0 / MapCam.DOTS_PX, 16.0]],
	Arena.BurstKind.POOL_CLEAN: [["clear_small", 176.0 / MapCam.DOTS_PX, 30.0 / MapCam.DOTS_PX, 16.0], ["clear", 224.0 / MapCam.DOTS_PX, 38.0 / MapCam.DOTS_PX, 22.0], ["clear_big", 320.0 / MapCam.DOTS_PX, 48.0 / MapCam.DOTS_PX, 34.0]],
	Arena.BurstKind.FIRE_OUT: [["doused", 224.0 / MapCam.DOTS_PX, 38.0 / MapCam.DOTS_PX, 20.0]]}
const SPLAT_TICKS: int = 18  ## as long as its strip (HereticArt "spit_hit": six frames, three ticks each)

var kind: int
var which: int  ## of its kind's pictures
var view: CombatView  ## whose spits have ended (SPLAT; null: nobody's)


func _init(p_kind: int, p_which: int = 0) -> void:
	var row: Array = OF[p_kind][p_which]
	var sheet: String = row[0]
	var cell: float = row[1]
	var foot: float = row[2]
	super(sheet, cell, foot)
	name = StringName("Burst3D_%s" % sheet)
	kind = p_kind
	which = p_which


## Whether a burst of `kind` is drawn by one of these.
static func has(p_kind: int) -> bool:
	return draws() and OF.has(p_kind)


func _look_for(arena: Arena, ground: Ground3D) -> void:
	if kind == SPLAT:
		if view == null or view.kinds_view == null:
			return
		var over: HereticKindsView = view.kinds_view
		for s: Node2D in over.splashes:
			_breaks(s.position, clampi(over.now_ticks(over.splashes[s]) * COLUMNS / SPLAT_TICKS, 0, COLUMNS - 1), ground, int(s.position.x) % 2 == 1)
		return
	for b: Arena.Burst in arena.bursts:
		if b.kind == kind and nearest(kind, b.radius) == which:
			_breaks(b.pos, clampi(b.age * COLUMNS / maxi(Config.SKILL_BURST_TICKS, 1), 0, COLUMNS - 1), ground, b.id % 2 == 1)  # two at once are not twins


## Which of `kind`'s pictures a burst of `radius` has.
static func nearest(p_kind: int, radius: float) -> int:
	var best: int = 0
	var least: float = INF
	for i: int in OF[p_kind].size():
		var of: float = OF[p_kind][i][3]
		if absf(of - radius) < least:
			best = i
			least = absf(of - radius)
	return best
