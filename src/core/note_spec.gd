class_name NoteSpec
extends RefCounted

const TYPE_TAP := "tap"
const TYPE_DRAG := "drag"
const TYPE_FLICK := "flick"
const LEGACY_TYPE_SLIDE := "slide"

static func normalize_type(raw: String) -> String:
	if raw == LEGACY_TYPE_SLIDE:
		return TYPE_FLICK
	return raw

var id: String = ""
var type: String = TYPE_TAP
var path_id: String = ""
var beat: float = 0.0
var speed_scale: float = 1.0
var is_demo: bool = false
var multi: bool = false

var path: PathSpec = null
var time_ms: float = 0.0
var dist_len: float = 0.0
var travel_ms: float = 0.0
var spawn_ms: float = 0.0
var start_color: Color = Color.WHITE
var end_color: Color = Color.WHITE
var colors: Array = []

func flight_colors() -> Array:
	if colors.size() == 2 and colors[0] is Color and colors[1] is Color:
		return colors.duplicate()
	return [start_color, end_color]

func color_at(progress: float) -> Color:
	var pair := flight_colors()
	return (pair[0] as Color).lerp(pair[1], clampf(progress, 0.0, 1.0))

func parse_colors(raw: Variant) -> bool:
	if not (raw is Array) or raw.size() != 2:
		return false
	var parsed: Array = []
	for value in raw:
		var col := _parse_color(value)
		if not is_finite(col.r) or not is_finite(col.g) or not is_finite(col.b) or not is_finite(col.a):
			return false
		parsed.append(col)
	colors = parsed
	return true

static func _parse_color(value: Variant) -> Color:
	if value is String:
		var text: String = value.strip_edges().trim_prefix("#")
		if text.length() == 6 or text.length() == 8:
			if _is_hex_text(text):
				return Color.html("#" + text)
	if value is Array and value.size() == 4:
		for component in value:
			if not (component is float or component is int) or not is_finite(float(component)):
				return Color(NAN, NAN, NAN, NAN)
		return Color(
			clampf(float(value[0]), 0.0, 1.0),
			clampf(float(value[1]), 0.0, 1.0),
			clampf(float(value[2]), 0.0, 1.0),
			clampf(float(value[3]), 0.0, 1.0))
	if value is Color:
		return value
	return Color(NAN, NAN, NAN, NAN)

static func _is_hex_text(text: String) -> bool:
	for i in range(text.length()):
		if not "0123456789abcdef".contains(text.substr(i, 1).to_lower()):
			return false
	return true

func progress_raw(t_ms: float) -> float:
	if speed_scale <= 0.0 or dist_len <= 0.001 or travel_ms <= 0.001:
		return 1.0
	var d := path.distance_between(spawn_ms, t_ms) * maxf(speed_scale, 0.01)
	return d / dist_len

func progress_at(t_ms: float) -> float:
	return clampf(progress_raw(t_ms), 0.0, 1.0)

func display_name() -> String:
	match type:
		TYPE_TAP: return "Tap"
		TYPE_DRAG: return "Drag"
		TYPE_FLICK: return "Flick"
	return type
