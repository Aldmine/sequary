class_name ChartPackage
extends RefCounted

const ENTRY_EVENTS := "events.json"
const ENTRY_AUDIO := ["song.ogg", "song.wav", "song.mp3"]
const ENTRY_ILLUST := ["illustration.jpg", "illustration.jpeg", "illustration.png", "illustration.webp"]

var zip_path: String = ""
var chart: Chart = null
var audio_stream: AudioStream = null
var illustration: Texture2D = null
var warnings: Array = []


static func open(path: String) -> Dictionary:
	var out := {"ok": false, "package": null, "error": ""}
	if not FileAccess.file_exists(path):
		out["error"] = "谱面包不存在：%s" % path
		return out
	var pkg := ChartPackage.new()
	pkg.zip_path = path
	var err := pkg._read()
	if err != "":
		out["error"] = err
		return out
	out["ok"] = true
	out["package"] = pkg
	return out

static func peek(path: String) -> Dictionary:
	var out := {"ok": false, "meta": {}, "error": ""}
	var zr := _open_zip(path)
	if zr == null:
		out["error"] = "无法打开谱面包（不是有效的 zip）：%s" % path
		return out
	var entries := _index(zr)
	var entry := str(entries.get(ENTRY_EVENTS, ""))
	if entry == "":
		zr.close()
		out["error"] = "谱面包缺少 %s：%s" % [ENTRY_EVENTS, path]
		return out
	var data: Variant = JSON.parse_string(zr.read_file(entry).get_string_from_utf8())
	zr.close()
	if typeof(data) != TYPE_DICTIONARY:
		out["error"] = "%s 不是合法的 JSON 对象：%s" % [ENTRY_EVENTS, path]
		return out
	var meta: Dictionary = data.get("meta", {})
	var notes: Variant = data.get("notes", [])
	out["ok"] = true
	out["meta"] = {
		"name": str(meta.get("name", "Untitled")),
		"composer": str(meta.get("composer", "")),
		"charter": str(meta.get("charter", "")),
		"difficulty": str(meta.get("difficulty", "")),
		"level": int(meta.get("level", 0)),
		"notes": notes.size() if notes is Array else 0,
	}
	return out


func _read() -> String:
	var zr := _open_zip(zip_path)
	if zr == null:
		return "无法打开谱面包（不是有效的 zip）：%s" % zip_path
	var entries := _index(zr)

	var ev_entry := str(entries.get(ENTRY_EVENTS, ""))
	if ev_entry == "":
		zr.close()
		return "谱面包缺少 %s：%s" % [ENTRY_EVENTS, zip_path]
	var data: Variant = JSON.parse_string(zr.read_file(ev_entry).get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		zr.close()
		return "%s 不是合法的 JSON 对象：%s" % [ENTRY_EVENTS, zip_path]

	var res := ChartLoader.from_dict(data, zip_path)
	if not bool(res["ok"]):
		zr.close()
		return str(res["error"])
	chart = res["chart"]

	for want in ENTRY_AUDIO:
		var entry := str(entries.get(String(want), ""))
		if entry == "":
			continue
		audio_stream = _decode_audio(String(want), zr.read_file(entry))
		break
	if audio_stream == null:
		warnings.append("缺少音乐（%s），将使用内部时钟：%s" % [ENTRY_AUDIO[0], zip_path])

	for want in ENTRY_ILLUST:
		var entry := str(entries.get(String(want), ""))
		if entry == "":
			continue
		illustration = _decode_image(String(want), zr.read_file(entry))
		break
	if illustration == null:
		warnings.append("缺少曲绘（%s）：%s" % [ENTRY_ILLUST[0], zip_path])

	zr.close()
	return ""

static func preview_audio(path: String) -> AudioStream:
	var zr := _open_zip(path)
	if zr == null:
		return null
	var entries := _index(zr)
	var out: AudioStream = null
	for want in ENTRY_AUDIO:
		var entry := str(entries.get(String(want), ""))
		if entry == "":
			continue
		out = _decode_audio(String(want), zr.read_file(entry))
		break
	zr.close()
	return out

static func _open_zip(path: String) -> ZIPReader:
	if not FileAccess.file_exists(path):
		return null
	var zr := ZIPReader.new()
	if zr.open(path) != OK:
		return null
	return zr

static func _index(zr: ZIPReader) -> Dictionary:
	var map := {}
	for name in zr.get_files():
		var base := String(name).get_file().to_lower()
		if base != "":
			map[base] = name
	return map

static func _decode_audio(name: String, bytes: PackedByteArray) -> AudioStream:
	match name.get_extension().to_lower():
		"ogg":
			return AudioStreamOggVorbis.load_from_buffer(bytes)
		"mp3":
			return AudioStreamMP3.load_from_buffer(bytes)
		"wav":
			return AudioStreamWAV.load_from_buffer(bytes)
	return null

static func _decode_image(name: String, bytes: PackedByteArray) -> Texture2D:
	var img := Image.new()
	var err := ERR_UNAVAILABLE
	match name.get_extension().to_lower():
		"jpg", "jpeg":
			err = img.load_jpg_from_buffer(bytes)
		"png":
			err = img.load_png_from_buffer(bytes)
		"webp":
			err = img.load_webp_from_buffer(bytes)
	if err != OK or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)
