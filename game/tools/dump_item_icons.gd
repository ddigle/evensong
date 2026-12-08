extends SceneTree
## 2-3: saves every item's icon in the old set (ArtStyle.fable false: art files, regions, shrunk and composed pictures, code maps)
## as <id>.png into a folder, for the new icon set's contact sheet (assets/concept/05-ui/fable-icons/src/build.py sheet).
##
##   godot --headless --path game --script res://tools/dump_item_icons.gd -- --out=<absolute folder>
##
## Prints "EVENSONG_ICONS saved <n> <folder>", exit 0 when every item was saved.


func _initialize() -> void:
	var out: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if out.is_empty():
		push_error("dump_item_icons: --out=<folder> missing")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var was: bool = ArtStyle.fable
	ArtStyle.fable = false
	var saved: int = 0
	for id: StringName in ItemDB.ids():
		var tex: Texture2D = ItemIcons.texture_for(id)
		if tex == null:
			push_error("dump_item_icons: no icon for %s" % id)
			continue
		var img: Image = LightGen.to_rgba8(tex.get_image())
		if img.save_png(out.path_join("%s.png" % id)) == OK:
			saved += 1
	ArtStyle.fable = was
	print("EVENSONG_ICONS saved %d %s" % [saved, out])
	quit(0 if saved == ItemDB.count() else 1)
