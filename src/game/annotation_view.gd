class_name AnnotationView
extends Node2D

const DEFAULT_FONT_PATH := "res://assets/fonts/SourceHanSerifSC-Medium.otf"

static var _font: Font = null

var spec: AnnotationSpec = null
var label: Label = null
var _text := ""
var _primed := false
var _need_measure := true
var _color_set := false
var _color_last := Color.WHITE

func setup(s: AnnotationSpec) -> void:
	spec = s

	label = Label.new()
	label.text = s.text
	_text = s.text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", s.font_size)
	label.add_theme_color_override("font_color", s.color)
	var f := _get_font()
	if f != null:
		label.add_theme_font_override("font", f)
	add_child(label)

	apply_time(0.0)

func apply_time(t_ms: float) -> void:
	if spec == null or label == null:
		return
	if _primed and spec.events.is_empty():
		return
	_primed = true
	var st := spec.state_at(t_ms)
	var ap: Vector2 = st["position"]
	position = Vector2(ap.x, -ap.y)
	rotation = -float(st["rotation"])
	z_index = clampi(int(st["z_index"]), -4096, 4096)

	var txt := str(st["text"])
	if txt != _text:
		_text = txt
		label.text = txt
		_need_measure = true

	var fs := maxi(int(st["font_size"]), 0)
	if label.get_theme_font_size("font_size") != fs:
		label.add_theme_font_size_override("font_size", fs)
		_need_measure = true

	var c: Color = st["color"]
	if not _color_set or c != _color_last:
		_color_set = true
		_color_last = c
		label.add_theme_color_override("font_color", c)

	var r := clampf(float(st["ratio"]), 0.0, 1.0)

	if _need_measure:
		_need_measure = false
		label.visible_ratio = 1.0
		label.size = label.get_minimum_size()
		label.position = -label.size * 0.5
	label.visible_ratio = r

static func _get_font() -> Font:
	if _font == null and ResourceLoader.exists(DEFAULT_FONT_PATH):
		var res = load(DEFAULT_FONT_PATH)
		if res is Font:
			_font = res
	return _font
