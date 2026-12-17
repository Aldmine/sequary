extends Node

const SETTINGS_PATH := "user://sequary_settings.cfg"
const EXTERNAL_PATH := "user://loaded_charts.cfg"
const IMPORT_DIR := "user://user_charts"

const CHART_DIRS := [
	"res://charts",
]
const HALL_MUSIC_DB := -8.0

var settings := {
	"bgboard_alpha": 0.96,
	"master_volume": 1.0,
	"hall_music_volume": 1.0,
	"ui_volume": 1.0,
	"chart_music_volume": 1.0,
	"hit_sfx_volume": 1.0,
	"fps_unlimited": false,
	"max_fps": 60,
	"chart_offset_ms": 0,
	"practice_pause_miss": false,
	"practice_pause_nbad": false,
	"multi_highlight": true,
}

var selected_chart_path := ""
var last_result: Dictionary = {}
var practice_mode := false
var autoplay_mode := false

var _external: Array = []
var _external_loaded := false

func _ready() -> void:
	_load_settings()
	_apply_display_settings()
	_apply_audio_settings.call_deferred()


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		settings["bgboard_alpha"] = clampf(float(cf.get_value("display", "bgboard_alpha", 0.96)), 0.4, 1.0)
		settings["fps_unlimited"] = bool(cf.get_value("display", "fps_unlimited", false))
		settings["max_fps"] = clampi(int(cf.get_value("display", "max_fps", 60)), 20, 120)
		settings["chart_offset_ms"] = clampi(int(cf.get_value("play", "chart_offset_ms", 0)), -500, 500)
		settings["master_volume"] = clampf(float(cf.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
		settings["hall_music_volume"] = clampf(float(cf.get_value("audio", "hall_music_volume", 1.0)), 0.0, 1.0)
		settings["ui_volume"] = clampf(float(cf.get_value("audio", "ui_volume", 1.0)), 0.0, 1.0)
		settings["chart_music_volume"] = clampf(float(cf.get_value("audio", "chart_music_volume", 1.0)), 0.0, 1.0)
		settings["hit_sfx_volume"] = clampf(float(cf.get_value("audio", "hit_sfx_volume", 1.0)), 0.0, 1.0)
		settings["practice_pause_miss"] = bool(cf.get_value("practice", "pause_miss", false))
		settings["practice_pause_nbad"] = bool(cf.get_value("practice", "pause_nbad", false))
		settings["multi_highlight"] = bool(cf.get_value("display", "multi_highlight", true))

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("display", "bgboard_alpha", float(settings["bgboard_alpha"]))
	cf.set_value("display", "fps_unlimited", bool(settings["fps_unlimited"]))
	cf.set_value("display", "max_fps", int(settings["max_fps"]))
	cf.set_value("play", "chart_offset_ms", int(settings["chart_offset_ms"]))
	cf.set_value("audio", "master_volume", float(settings["master_volume"]))
	cf.set_value("audio", "hall_music_volume", float(settings["hall_music_volume"]))
	cf.set_value("audio", "ui_volume", float(settings["ui_volume"]))
	cf.set_value("audio", "chart_music_volume", float(settings["chart_music_volume"]))
	cf.set_value("audio", "hit_sfx_volume", float(settings["hit_sfx_volume"]))
	cf.set_value("practice", "pause_miss", bool(settings["practice_pause_miss"]))
	cf.set_value("practice", "pause_nbad", bool(settings["practice_pause_nbad"]))
	cf.set_value("display", "multi_highlight", bool(settings["multi_highlight"]))
	cf.save(SETTINGS_PATH)
	_apply_audio_settings()
	_apply_display_settings()

func set_bgboard_alpha(value: float) -> void:
	settings["bgboard_alpha"] = clampf(value, 0.4, 1.0)
	save_settings()

func set_master_volume(value: float) -> void:
	settings["master_volume"] = clampf(value, 0.0, 1.0)
	save_settings()

func set_hall_music_volume(value: float) -> void:
	settings["hall_music_volume"] = clampf(value, 0.0, 1.0)
	save_settings()

func set_ui_volume(value: float) -> void:
	settings["ui_volume"] = clampf(value, 0.0, 1.0)
	save_settings()

func set_chart_music_volume(value: float) -> void:
	settings["chart_music_volume"] = clampf(value, 0.0, 1.0)
	save_settings()

func set_hit_sfx_volume(value: float) -> void:
	settings["hit_sfx_volume"] = clampf(value, 0.0, 1.0)
	save_settings()

func set_max_fps(value: int) -> void:
	settings["max_fps"] = clampi(value, 20, 120)
	save_settings()

func set_fps_unlimited(on: bool) -> void:
	settings["fps_unlimited"] = on
	save_settings()

func set_multi_highlight(on: bool) -> void:
	settings["multi_highlight"] = on
	save_settings()

func set_chart_offset_ms(value: int) -> void:
	settings["chart_offset_ms"] = clampi(value, -500, 500)
	save_settings()

func _apply_audio_settings() -> void:
	var v := clampf(float(settings["master_volume"]), 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
	var root := get_tree().root
	var music := root.get_node_or_null("MenuMusic")
	if music != null:
		music.set("volume_db", hall_music_db())
	var sfx := root.get_node_or_null("UiSfxPlayer")
	if sfx != null:
		var ui_db := linear_to_db(maxf(clampf(float(settings["ui_volume"]), 0.0, 1.0), 0.0001))
		sfx.set("volume_db", ui_db)
		var others := sfx.get_node_or_null("Others")
		if others != null:
			others.set("volume_db", ui_db)

func hall_music_db() -> float:
	return HALL_MUSIC_DB + linear_to_db(maxf(clampf(float(settings["hall_music_volume"]), 0.0, 1.0), 0.0001))

func hall_music_linear() -> float:
	return db_to_linear(hall_music_db())

func chart_music_db() -> float:
	return linear_to_db(maxf(clampf(float(settings["chart_music_volume"]), 0.0, 1.0), 0.0001))

func hit_sfx_db() -> float:
	return linear_to_db(maxf(clampf(float(settings["hit_sfx_volume"]), 0.0, 1.0), 0.0001))

func _apply_display_settings() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0 if bool(settings["fps_unlimited"]) else int(settings["max_fps"])


func list_charts() -> Array:
	_ensure_external()
	var result: Array = []
	var seen := {}
	for dir in CHART_DIRS:
		var da := DirAccess.open(dir)
		if da == null:
			continue
		var files := da.get_files()
		for file in files:
			if file.get_extension().to_lower() != "zip":
				continue
			var full: String = String(dir).path_join(file)
			if seen.has(full):
				continue
			seen[full] = true
			var res := ChartPackage.peek(full)
			if bool(res["ok"]):
				var meta: Dictionary = res["meta"]
				result.append({
					"path": full,
					"name": str(meta["name"]),
					"composer": str(meta["composer"]),
					"charter": str(meta["charter"]),
					"difficulty": str(meta["difficulty"]),
					"level": int(meta["level"]),
					"notes": int(meta["notes"]),
					"builtin": true,
					"missing": false,
				})
			else:
				push_warning("谱面包加载失败 %s：%s" % [full, str(res["error"])])

	var dirty := false
	for i in _external.size():
		var e: Dictionary = _external[i]
		var full := str(e["path"])
		if seen.has(full):
			continue
		seen[full] = true
		var missing := not FileAccess.file_exists(full)
		if not missing:
			var res := ChartPackage.peek(full)
			if bool(res["ok"]):
				var fresh := _entry_from(full, res["meta"])
				if fresh != e:
					_external[i] = fresh
					e = fresh
					dirty = true
			else:
				missing = true
		result.append({
			"path": full,
			"name": str(e["name"]),
			"composer": str(e["composer"]),
			"charter": str(e["charter"]),
			"difficulty": str(e["difficulty"]),
			"level": int(e["level"]),
			"notes": int(e["notes"]),
			"builtin": false,
			"missing": missing,
		})
	if dirty:
		save_external()
	return result

func import_chart(src: String) -> Dictionary:
	var probe := ChartPackage.peek(src)
	if not bool(probe["ok"]):
		return {"ok": false, "error": str(probe["error"]), "path": ""}
	DirAccess.make_dir_recursive_absolute(IMPORT_DIR)
	var dst := _copy_into_import(src)
	if dst == "":
		return {"ok": false, "error": "无法读取或写入：%s" % src, "path": ""}
	var res := add_external_chart(dst)
	res["path"] = dst
	return res

func _copy_into_import(src: String) -> String:
	var stem := src.get_file().get_basename().strip_edges()
	if stem == "":
		stem = "chart"
	var dst := IMPORT_DIR.path_join(stem + ".zip")
	var need_copy := true
	if FileAccess.file_exists(dst):
		if FileAccess.get_md5(dst) == FileAccess.get_md5(src):
			need_copy = false
		else:
			var n := 2
			while FileAccess.file_exists(IMPORT_DIR.path_join("%s (%d).zip" % [stem, n])):
				n += 1
			dst = IMPORT_DIR.path_join("%s (%d).zip" % [stem, n])
	if need_copy:
		var bytes := FileAccess.get_file_as_bytes(src)
		if bytes.is_empty():
			return ""
		var f := FileAccess.open(dst, FileAccess.WRITE)
		if f == null:
			return ""
		f.store_buffer(bytes)
		f.close()
	return dst

func add_external_chart(path: String) -> Dictionary:
	_ensure_external()
	var res := ChartPackage.peek(path)
	if not bool(res["ok"]):
		return {"ok": false, "error": str(res["error"])}
	var entry := _entry_from(path, res["meta"])
	for i in _external.size():
		if str(_external[i]["path"]) == path:
			_external[i] = entry
			save_external()
			return {"ok": true, "error": ""}
	_external.append(entry)
	save_external()
	return {"ok": true, "error": ""}

func remove_external_chart(path: String) -> void:
	_ensure_external()
	for i in range(_external.size() - 1, -1, -1):
		if str(_external[i]["path"]) == path:
			_external.remove_at(i)
	save_external()
	if path.get_base_dir() == IMPORT_DIR and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func is_external_chart(path: String) -> bool:
	_ensure_external()
	for e in _external:
		if str(e["path"]) == path:
			return true
	return false

func _ensure_external() -> void:
	if _external_loaded:
		return
	_external_loaded = true
	var cf := ConfigFile.new()
	if cf.load(EXTERNAL_PATH) != OK:
		return
	var items: Variant = cf.get_value("charts", "items", [])
	if items is Array:
		for it in items:
			if it is Dictionary and str(it.get("path", "")) != "":
				_external.append(_entry_from(str(it["path"]), it))

func save_external() -> void:
	var cf := ConfigFile.new()
	cf.set_value("charts", "items", _external.duplicate(true))
	cf.save(EXTERNAL_PATH)

func _entry_from(path: String, meta: Dictionary) -> Dictionary:
	return {
		"path": path,
		"name": str(meta.get("name", meta.get("title", "Untitled"))),
		"composer": str(meta.get("composer", "")),
		"charter": str(meta.get("charter", "")),
		"difficulty": str(meta.get("difficulty", "")),
		"level": int(meta.get("level", 0)),
		"notes": int(meta.get("notes", 0)),
	}
