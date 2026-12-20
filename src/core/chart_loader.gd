class_name ChartLoader
extends RefCounted

const ALLOWED := {
	"bgboard": ["color"],
	"camera": ["zoom", "offset", "rotation"],
	"block": ["points", "color", "z_index"],
	"path": ["speed", "blocks", "edge_indexes", "z_index"],
	"annotation": ["position", "rotation", "font_size", "color", "ratio", "text", "z_index"],
}

static func from_dict(data: Dictionary, source_path: String = "") -> Dictionary:
	var out := {"ok": false, "chart": null, "error": ""}
	var errors: Array = []
	var chart := Chart.new()
	chart.source_path = source_path

	var meta: Dictionary = data.get("meta", {})
	chart.name = str(meta.get("name", "Untitled"))
	chart.composer = str(meta.get("composer", ""))
	chart.charter = str(meta.get("charter", ""))
	chart.difficulty = str(meta.get("difficulty", ""))
	chart.illustrator = str(meta.get("illustrator", ""))
	chart.intro = str(meta.get("intro", ""))

	var timing_raw = data.get("timing", null)
	if timing_raw is Dictionary:
		chart.offset = float(timing_raw.get("offset", 0.0))
		var rows = timing_raw.get("bpm", [])
		if not (rows is Array):
			errors.append("timing.bpm 必须是数组，每项 {start_beat, bpm}")
			rows = []
		for seg in rows:
			if not (seg is Dictionary):
				errors.append("timing.bpm 表中存在非对象条目")
				continue
			chart.timing.append({
				"start_beat": float(seg.get("start_beat", 0.0)),
				"bpm": float(seg.get("bpm", 120.0)),
			})
		if chart.timing.is_empty():
			chart.timing.append({"start_beat": 0.0, "bpm": 120.0})
		else:
			chart.timing.sort_custom(func(a, b): return float(a["start_beat"]) < float(b["start_beat"]))
			if float(chart.timing[0]["start_beat"]) > 0.0:
				chart.timing.push_front({"start_beat": 0.0, "bpm": float(chart.timing[0]["bpm"])})
	else:
		errors.append("timing 必须是对象 {offset, bpm: [{start_beat, bpm}, ...]}")

	var bg: Dictionary = data.get("bgboard", {})
	chart.bgboard_color = _color(bg.get("color", "#000000"), Color.BLACK)
	chart.bgboard_events = _parse_events(bg.get("events", []), "bgboard", "背景板", chart, errors)

	var block_map := {}
	for bd in data.get("blocks", []):
		if not (bd is Dictionary):
			errors.append("blocks 中存在非对象条目")
			continue
		var b := BlockSpec.new()
		b.id = str(bd.get("id", ""))
		b.color = _block_color(bd.get("color", "#ffffffff"), "块 %s" % b.id, errors)
		b.points = _points(bd.get("points", bd.get("vertices", [])))
		b.z_index = int(bd.get("z_index", 0))
		if b.points.size() != 4:
			errors.append("块 %s 需要 4 个顶点，当前为 %d 个" % [b.id, b.points.size()])
		b.events = _parse_events(bd.get("events", []), "block", "块 %s" % b.id, chart, errors)
		chart.blocks.append(b)
		block_map[b.id] = b

	for pd in data.get("paths", []):
		if not (pd is Dictionary):
			errors.append("paths 中存在非对象条目")
			continue
		var p := PathSpec.new()
		p.id = str(pd.get("id", ""))
		p.block_ids = _str_pair(pd.get("blocks", []))
		p.edge_indexes = _int_pair(pd.get("edge_indexes", []))
		p.speed = float(pd.get("speed", 600.0))
		p.z_index = int(pd.get("z_index", 0))
		p.events = _parse_events(pd.get("events", []), "path", "路径 %s" % p.id, chart, errors)
		chart.paths.append(p)

	for nd in data.get("notes", []):
		if not (nd is Dictionary):
			errors.append("notes 中存在非对象条目")
			continue
		var raw_type = nd.get("type", null)
		var raw_path = nd.get("path", null)
		var raw_beat = nd.get("beat", null)
		if raw_type == null or raw_path == null or raw_beat == null:
			push_warning("音符 %s 缺少必需字段（type / path / beat），已跳过" % str(nd.get("id", "?")))
			continue
		var n := NoteSpec.new()
		n.id = str(nd.get("id", "note_%d" % chart.notes.size()))
		n.type = NoteSpec.normalize_type(str(raw_type))
		if n.type != NoteSpec.TYPE_TAP \
				and n.type != NoteSpec.TYPE_DRAG and n.type != NoteSpec.TYPE_FLICK:
			errors.append("音符 %s 类型非法: %s" % [n.id, n.type])
			continue
		n.path_id = str(raw_path)
		n.beat = float(raw_beat)
		n.speed_scale = maxf(float(nd.get("speed", 1.0)), 0.0)
		n.is_demo = bool(nd.get("demo", false))
		if nd.has("colors") and not n.parse_colors(nd["colors"]):
			errors.append("音符 %s 的 colors 必须是两个 RGBA 颜色" % n.id)
			continue
		chart.notes.append(n)

	for ad in data.get("annotations", []):
		if not (ad is Dictionary):
			errors.append("annotations 中存在非对象条目")
			continue
		var a := AnnotationSpec.new()
		a.id = str(ad.get("id", "anno_%d" % chart.annotations.size()))
		a.text = str(ad.get("text", "Sequary"))
		a.position = _vec2(ad.get("position", []))
		a.rotation = deg_to_rad(float(ad.get("rotation", 0.0)))
		a.font_size = maxi(int(ad.get("font_size", 32)), 0)
		a.color = _color(ad.get("color", "#ffffffff"), Color.WHITE)
		a.ratio = clampf(float(ad.get("ratio", 1.0)), 0.0, 1.0)
		a.z_index = int(ad.get("z_index", 0))
		a.events = _parse_events(ad.get("events", []), "annotation", "注解 %s" % a.id, chart, errors)
		chart.annotations.append(a)

	var cam: Dictionary = data.get("camera", {})
	chart.camera_zoom = maxf(float(cam.get("zoom", 1.0)), 0.1)
	chart.camera_offset = _vec2(cam.get("offset", []))
	chart.camera_rotation = deg_to_rad(float(cam.get("rotation", 0.0)))
	chart.camera_events = _parse_events(cam.get("events", []), "camera", "摄像机", chart, errors)

	errors.append_array(chart.finalize())

	if not errors.is_empty():
		out["error"] = "\n".join(PackedStringArray(errors))
		return out

	out["ok"] = true
	out["chart"] = chart
	return out


static func _parse_events(raw, kind: String, label: String, chart: Chart, errors: Array) -> Array:
	var out: Array = []
	if raw == null:
		return out
	if not (raw is Array):
		errors.append("%s 的 events 必须是数组" % label)
		return out
	var allowed: Array = ALLOWED[kind]
	for ed in raw:
		if not (ed is Dictionary):
			errors.append("%s 的 events 中存在非对象条目" % label)
			continue
		var e := AnimEvent.new()
		e.property = str(ed.get("property", ""))
		if not allowed.has(e.property):
			errors.append("%s 存在非法属性: %s" % [label, e.property])
			continue
		e.start = float(ed.get("start", 0.0))
		e.end = float(ed.get("end", e.start))
		e.easing = float(ed.get("easing", 1.0))
		e.layer = int(ed.get("layer", 0))
		if e.end < e.start - 0.0001:
			errors.append("%s 的事件 end 早于 start（属性 %s）" % [label, e.property])
			continue
		var base = _default_value(e.property)
		e.from = _parse_value(e.property, ed.get("from", null), base, label, errors)
		e.to = _parse_value(e.property, ed.get("to", null), e.from, label, errors)
		e.start_ms = chart.beat_to_time(e.start)
		e.end_ms = chart.beat_to_time(e.end)
		out.append(e)
	AnimEvent.sort_by_start(out)
	return out

static func _default_value(prop: String):
	match prop:
		"color":
			return Color.WHITE
		"points":
			return PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		"offset", "position":
			return Vector2.ZERO
		"blocks":
			return ["", ""]
		"edge_indexes":
			return [0, 0]
		"text":
			return ""
		"z_index":
			return 0
	return 0.0

static func _parse_value(prop: String, v, fallback, label: String, errors: Array):
	if v == null:
		return fallback
	match prop:
		"color":
			return _color(v, fallback)
		"points":
			var pts := _points(v)
			if pts.size() != 4:
				errors.append("%s 的 points 事件需要 4 个顶点，当前为 %d 个" % [label, pts.size()])
				return fallback
			return pts
		"offset", "position":
			return _vec2(v)
		"blocks":
			return _str_pair(v)
		"edge_indexes":
			return _int_pair(v)
		"z_index":
			return int(v)
		"text":
			return str(v)
		"rotation":
			return deg_to_rad(float(v))
	return float(v)


static func _points(value) -> PackedVector2Array:
	var out := PackedVector2Array()
	if not (value is Array):
		return out
	for p in value:
		if p is Array and p.size() >= 2:
			out.append(Vector2(float(p[0]), float(p[1])))
		elif p is Vector2:
			out.append(p)
	return out

static func _vec2(value) -> Vector2:
	if value is Array and value.size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	if value is Vector2:
		return value
	return Vector2.ZERO

static func _str_pair(value) -> Array:
	var out := ["", ""]
	if value is Array:
		for i in range(mini(2, value.size())):
			out[i] = str(value[i])
	return out

static func _int_pair(value) -> Array:
	var out := [0, 0]
	if value is Array:
		for i in range(mini(2, value.size())):
			out[i] = int(value[i])
	return out

static func _block_color(value, label: String, errors: Array) -> Color:
	if value == null:
		return Color.WHITE
	if value is String:
		var s: String = value.strip_edges().trim_prefix("#")
		if s.length() != 8:
			errors.append("%s 的颜色必须是 #rrggbbaa（八位十六进制），当前为 %s" % [label, value])
			return Color.WHITE
	return _color(value, Color.WHITE)

static func _color(value, fallback: Color) -> Color:
	if value is String:
		var s: String = value.strip_edges().trim_prefix("#")
		if s.length() == 6 or s.length() == 8:
			var r := s.substr(0, 2).hex_to_int() / 255.0
			var g := s.substr(2, 2).hex_to_int() / 255.0
			var b := s.substr(4, 2).hex_to_int() / 255.0
			var a := 1.0
			if s.length() == 8:
				a = s.substr(6, 2).hex_to_int() / 255.0
			return Color(r, g, b, a)
	elif value is Array and value.size() >= 3:
		var a2 := 1.0
		if value.size() > 3:
			a2 = float(value[3])
		return Color(float(value[0]), float(value[1]), float(value[2]), a2)
	elif value is Color:
		return value
	return fallback
