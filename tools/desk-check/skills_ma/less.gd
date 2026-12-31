extends "film.gd"
## The settings' 번쩍임 줄이기: the skills that flash the widest, each as it is and with it on (_less), then the settings (settings_<class>.png).
const THESE: Dictionary[StringName, Array] = {&"paladin": [Skills.BULWARK], &"cleric": [Skills.ROSE_WINDOW, Skills.EVENING_BELL]}


func _all(p: Player) -> void:
	for id: StringName in THESE[p.class_id()]:
		for less: bool in [false, true] as Array[bool]:
			CastFx.less = less
			await _skill(p, Skills.Slot.CHOICE, id, Vector2.RIGHT, "_less" if less else "")
	CastFx.less = false
	_main.pause_menu.open()
	_main.pause_menu._open_settings()
	for i: int in 5:
		await process_frame
	if not _blind:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/settings_%s.png" % [OS.get_environment("OUT"), p.class_id()])
