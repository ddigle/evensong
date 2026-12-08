extends SceneTree
## Measures the torso / head anchors of the base body sheets (actors/rig_measure.gd) and writes
## res://actors/rig_anchors.gd and (2-3) the front-village body's res://actors/rig_anchors_fable.gd.
##
##   godot --headless --path game --script res://tools/build_rig_anchors.gd
##
## Prints one "EVENSONG_ANCHORS <set> <anim> <row> torso=... head=..." line per sheet row and
## "EVENSONG_ANCHORS saved <path> error=<n> md5=<hash>" per file, exit 0 when both are saved. Same sheets -> same files
## (tests/test_actors.gd measures again and compares with the committed tables).

const OUT_PATH: String = "res://actors/rig_anchors.gd"
const FABLE_OUT_PATH: String = "res://actors/rig_anchors_fable.gd"


func _initialize() -> void:
	var t0: int = Time.get_ticks_msec()
	var failed: bool = false
	for fable: bool in [false, true]:
		var torso: Array[Array] = RigMeasure.measure_all(RigData.ANCHOR_TORSO, fable)
		var head: Array[Array] = RigMeasure.measure_all(RigData.ANCHOR_HEAD, fable)
		for anim: int in RigData.ANIM_NAMES.size():
			for row: int in RigData.ROWS:
				var t: Array = torso[anim]
				var h: Array = head[anim]
				print("EVENSONG_ANCHORS %s %s %s torso=%s head=%s" % ["fable" if fable else "v03", RigData.ANIM_NAMES[anim],
					RigData.DIR_NAMES[row], str(t[row]), str(h[row])])
		var path: String = FABLE_OUT_PATH if fable else OUT_PATH
		var source: String = RigMeasure.anchors_source(torso, head, fable)
		var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
		var err: Error = FileAccess.get_open_error()
		if f != null:
			f.store_string(source)
			f.close()
		failed = failed or err != OK
		print("EVENSONG_ANCHORS saved %s error=%d md5=%s ms=%d" % [path, err, FileAccess.get_md5(path),
			Time.get_ticks_msec() - t0])
	quit(1 if failed else 0)
