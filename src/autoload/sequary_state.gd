extends Node

signal display_changed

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
	"render_scale": 1,
	"texture_filter": "linear",
	"vsync": false,
	"renderer": "opengl",
	"device_tier": "",
}

const GPU_SOFTWARE := ["swiftshader", "llvmpipe", "softpipe", "software", "basic render"]
const GPU_LOW := ["adreno 50", "adreno 505", "adreno 506", "mali-400", "mali-450", "mali-t7", "tegra"]
const GPU_MEDIUM := ["adreno 61", "mali-g52", "mali-g57", "intel hd", "hd graphics", "uhd graphics", "vega 3", "vega 6", "vega 8"]
const GPU_HIGH := ["adreno 66", "adreno 73", "mali-g76", "mali-g78", "apple", "geforce", "rtx", "gtx", "radeon rx", "arc"]

var selected_chart_path := ""
var last_result: Dictionary = {}
var practice_mode := false
var autoplay_mode := false

var _external: Array = []
var _external_loaded := false

func _ready() -> void:
	_load_settings()
	if str(settings["device_tier"]) == "":
		settings["device_tier"] = _detect_device_tier()
		save_settings()
	if not vulkan_allowed():
		settings["renderer"] = "opengl"
	_sync_renderer_override()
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
		settings["render_scale"] = clampi(int(cf.get_value("display", "render_scale", 1)), 1, 4)
		var tf := str(cf.get_value("display", "texture_filter", "linear"))
		settings["texture_filter"] = "nearest" if tf == "nearest" else "linear"
		settings["vsync"] = bool(cf.get_value("display", "vsync", false))
		var rr := str(cf.get_value("display", "renderer", "opengl"))
		settings["renderer"] = "vulkan" if rr == "vulkan" else "opengl"
		settings["device_tier"] = str(cf.get_value("device", "tier", ""))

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
	cf.set_value("display", "render_scale", int(settings["render_scale"]))
	cf.set_value("display", "texture_filter", str(settings["texture_filter"]))
	cf.set_value("display", "vsync", bool(settings["vsync"]))
	cf.set_value("display", "renderer", str(settings["renderer"]))
	cf.set_value("device", "tier", str(settings["device_tier"]))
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

func set_render_scale(divisor: int) -> void:
	settings["render_scale"] = clampi(divisor, 1, 4)
	save_settings()

func set_texture_filter(mode: String) -> void:
	settings["texture_filter"] = "nearest" if mode == "nearest" else "linear"
	save_settings()

func set_vsync(on: bool) -> void:
	settings["vsync"] = on
	save_settings()

func set_renderer(mode: String) -> void:
	var next := "vulkan" if mode == "vulkan" else "opengl"
	if next == "vulkan" and not vulkan_allowed():
		next = "opengl"
	settings["renderer"] = next
	save_settings()
	_sync_renderer_override()

func vulkan_allowed() -> bool:
	return str(settings.get("device_tier", "")) != "low"

func renderer_override_path() -> String:
	if OS.has_feature("template"):
		return OS.get_executable_path().get_base_dir().path_join("override.cfg")
	return ProjectSettings.globalize_path("res://override.cfg")

func _sync_renderer_override() -> void:
	var path := renderer_override_path()
	if str(settings["renderer"]) == "vulkan" and vulkan_allowed():
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string("[rendering]\n\nrenderer/rendering_method=\"mobile\"\nrendering_device/driver.windows=\"vulkan\"\n")
			f.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

func _detect_device_tier() -> String:
	var mem := OS.get_memory_info()
	var ram_gb := float(mem.get("physical", 0)) / 1073741824.0
	return classify_device_tier(
		RenderingServer.get_video_adapter_name(),
		ram_gb,
		OS.get_processor_count(),
		DisplayServer.screen_get_size().x)

func classify_device_tier(gpu_name: String, ram_gb: float, cores: int, screen_x: int) -> String:
	var tier := _gpu_tier(gpu_name)
	if tier == "software":
		return "low"
	if tier == "low":
		if ram_gb <= 0.0 or ram_gb <= 4.0 or cores <= 4:
			return "low"
		return "medium"
	if tier == "medium":
		if ram_gb > 0.0 and ram_gb <= 4.0:
			return "low"
		if ram_gb > 0.0 and ram_gb <= 6.0 and screen_x > 1920:
			return "low"
		return "medium"
	if tier == "high":
		if ram_gb <= 0.0 or ram_gb >= 6.0:
			return "high"
		return "medium"
	if ram_gb > 0.0 and ram_gb <= 4.0:
		return "low"
	if cores > 0 and cores <= 2:
		return "low"
	if cores > 0 and cores <= 4 and ram_gb > 0.0 and ram_gb <= 6.0:
		return "low"
	return "medium"

func _gpu_tier(gpu_name: String) -> String:
	var n := gpu_name.to_lower()
	if n.strip_edges() == "":
		return "unknown"
	for k in GPU_SOFTWARE:
		if n.contains(str(k)):
			return "software"
	for k in GPU_LOW:
		if n.contains(str(k)):
			return "low"
	for k in GPU_MEDIUM:
		if n.contains(str(k)):
			return "medium"
	for k in GPU_HIGH:
		if n.contains(str(k)):
			return "high"
	return "unknown"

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
	var win := get_tree().root
	if win != null:
		win.content_scale_factor = 1.0
		win.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST \
			if str(settings["texture_filter"]) == "nearest" else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED \
		if bool(settings["vsync"]) else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0 if bool(settings["fps_unlimited"]) else int(settings["max_fps"])
	display_changed.emit()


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
