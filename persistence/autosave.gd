extends RefCounted

const SAVE_PATH := "user://autosave.cfg"
const VERSION := 1
const SECTION := "victory"


static func save_checkpoint(position: Vector3, health: int, camera_yaw: float, camera_pitch: float) -> Error:
	var file := ConfigFile.new()
	file.set_value(SECTION, "version", VERSION)
	file.set_value(SECTION, "position", position)
	file.set_value(SECTION, "health", health)
	file.set_value(SECTION, "camera_yaw", camera_yaw)
	file.set_value(SECTION, "camera_pitch", camera_pitch)

	var path := ProjectSettings.globalize_path(SAVE_PATH)
	var temporary_path := "%s.%d.tmp" % [path, OS.get_process_id()]
	var result := file.save(temporary_path)
	if result != OK:
		return result

	result = DirAccess.rename_absolute(temporary_path, path)
	if result != OK:
		DirAccess.remove_absolute(temporary_path)
	return result


static func load_checkpoint() -> Dictionary:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK or file.get_value(SECTION, "version", 0) != VERSION:
		return {}

	var position: Variant = file.get_value(SECTION, "position", Vector3.INF)
	var health: Variant = file.get_value(SECTION, "health", 0)
	var camera_yaw: Variant = file.get_value(SECTION, "camera_yaw", INF)
	var camera_pitch: Variant = file.get_value(SECTION, "camera_pitch", INF)
	if not position is Vector3 or not position.is_finite() or not health is int or health <= 0:
		return {}
	if not camera_yaw is float or not is_finite(camera_yaw) or not camera_pitch is float or not is_finite(camera_pitch):
		return {}
	return {"position": position, "health": health, "camera_yaw": camera_yaw, "camera_pitch": camera_pitch}
