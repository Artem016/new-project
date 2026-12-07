extends RefCounted

const SAVE_PATH := "user://autosave.cfg"
const VERSION := 1
const SECTION := "victory"


static func save_checkpoint(checkpoint: Dictionary) -> Error:
	var file := ConfigFile.new()
	file.set_value(SECTION, "version", VERSION)
	for key: String in checkpoint:
		file.set_value(SECTION, key, checkpoint[key])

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
	var health_potions: Variant = file.get_value(SECTION, "health_potions", 0)
	var monster_position: Variant = file.get_value(SECTION, "monster_position", Vector3.INF)
	var monster_yaw: Variant = file.get_value(SECTION, "monster_yaw", 0.0)
	return {
		"position": position,
		"health": health,
		"camera_yaw": camera_yaw,
		"camera_pitch": camera_pitch,
		"monster_defeated": file.get_value(SECTION, "monster_defeated", false) == true,
		"health_potions": maxi(health_potions, 0) if health_potions is int else 0,
		"monster_position": monster_position if monster_position is Vector3 else Vector3.INF,
		"monster_yaw": monster_yaw if monster_yaw is float and is_finite(monster_yaw) else 0.0,
		"monster_looted": file.get_value(SECTION, "monster_looted", false) == true,
	}
