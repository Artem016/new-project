extends RefCounted

const SAVE_PATH := "user://autosave.cfg"
const MANOR_TEST_SAVE_PATH := "user://manor_test_checkpoint.cfg"
const VERSION := 1
const SECTION := "victory"


static func save_checkpoint(checkpoint: Dictionary, save_path: String = SAVE_PATH) -> Error:
	var file := ConfigFile.new()
	file.set_value(SECTION, "version", VERSION)
	for key: String in checkpoint:
		file.set_value(SECTION, key, checkpoint[key])
	return write_checkpoint(file, save_path)


static func save_doll_progress(forest_monster_defeated: bool, doll_returned: bool) -> Error:
	var file := ConfigFile.new()
	var result := file.load(SAVE_PATH)
	if result != OK:
		return result
	if file.get_value(SECTION, "version", 0) != VERSION:
		return ERR_INVALID_DATA
	file.set_value(SECTION, "doll_marker", true)
	file.set_value(SECTION, "doll_collected", true)
	var defeated_before: bool = file.get_value(SECTION, "forest_monster_defeated", false) == true
	file.set_value(SECTION, "forest_monster_defeated", defeated_before or forest_monster_defeated)
	if doll_returned and file.get_value(SECTION, "doll_returned", false) != true:
		var potions: Variant = file.get_value(SECTION, "health_potions", 0)
		file.set_value(SECTION, "health_potions", (maxi(potions, 0) if potions is int else 0) + 1)
		file.set_value(SECTION, "doll_returned", true)
	return write_checkpoint(file)


static func write_checkpoint(file: ConfigFile, save_path: String = SAVE_PATH) -> Error:
	var path := ProjectSettings.globalize_path(save_path)
	var temporary_path := "%s.%d.tmp" % [path, OS.get_process_id()]
	var result := file.save(temporary_path)
	if result != OK:
		return result

	result = DirAccess.rename_absolute(temporary_path, path)
	if result != OK:
		DirAccess.remove_absolute(temporary_path)
	return result


static func load_checkpoint(save_path: String = SAVE_PATH) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(save_path) != OK or file.get_value(SECTION, "version", 0) != VERSION:
		return {}

	var position: Variant = file.get_value(SECTION, "position", Vector3.INF)
	var health: Variant = file.get_value(SECTION, "health", 0)
	var camera_yaw: Variant = file.get_value(SECTION, "camera_yaw", INF)
	var camera_pitch: Variant = file.get_value(SECTION, "camera_pitch", INF)
	if not position is Vector3 or not position.is_finite():
		return {}
	if not (health is int or health is float) or not is_finite(float(health)) or health <= 0:
		return {}
	if not camera_yaw is float or not is_finite(camera_yaw) or not camera_pitch is float or not is_finite(camera_pitch):
		return {}
	var health_potions: Variant = file.get_value(SECTION, "health_potions", 0)
	var gold: Variant = file.get_value(SECTION, "gold", 0)
	var opened_chests: Variant = file.get_value(SECTION, "opened_chests", PackedStringArray())
	var visited_houses: Variant = file.get_value(SECTION, "visited_houses", PackedStringArray())
	var monster_position: Variant = file.get_value(SECTION, "monster_position", Vector3.INF)
	var monster_yaw: Variant = file.get_value(SECTION, "monster_yaw", 0.0)
	return {
		"position": position,
		"health": health,
		"camera_yaw": camera_yaw,
		"camera_pitch": camera_pitch,
		"location": file.get_value(SECTION, "location", "marsh"),
		"ambush_defeated": file.get_value(SECTION, "ambush_defeated", true) == true,
		"monster_defeated": file.get_value(SECTION, "monster_defeated", false) == true,
		"health_potions": maxi(health_potions, 0) if health_potions is int else 0,
		"gold": maxi(gold, 0) if gold is int else 0,
		"opened_chests": opened_chests if opened_chests is PackedStringArray else PackedStringArray(),
		"visited_houses": visited_houses if visited_houses is PackedStringArray else PackedStringArray(),
		"ring_quest_started": file.get_value(SECTION, "ring_quest_started", false) == true,
		"ring_found": file.get_value(SECTION, "ring_found", false) == true,
		"ring_returned": file.get_value(SECTION, "ring_returned", false) == true,
		"ring_stone_removed": file.get_value(SECTION, "ring_stone_removed", false) == true,
		"elder_monster_defeated": file.get_value(SECTION, "elder_monster_defeated", false) == true,
		"monster_position": monster_position if monster_position is Vector3 else Vector3.INF,
		"monster_yaw": monster_yaw if monster_yaw is float and is_finite(monster_yaw) else 0.0,
		"monster_looted": file.get_value(SECTION, "monster_looted", false) == true,
		"manor_quest": file.get_value(SECTION, "manor_quest", {}),
		"doll_marker": file.get_value(SECTION, "doll_marker", false) == true,
		"doll_collected": file.get_value(SECTION, "doll_collected", false) == true,
		"doll_returned": file.get_value(SECTION, "doll_returned", false) == true,
		"forest_monster_defeated": file.get_value(SECTION, "forest_monster_defeated", false) == true,
	}
