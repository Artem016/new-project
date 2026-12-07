extends Label

var displayed_fps := -1


func _process(_delta: float) -> void:
	var fps := roundi(Engine.get_frames_per_second())
	if fps != displayed_fps:
		displayed_fps = fps
		text = "%d FPS" % fps
