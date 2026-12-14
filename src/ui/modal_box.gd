class_name ModalBox
extends Control

signal closed(value: String, checked: bool)

var _checkbox: CheckBox = null
var _default_button: Button = null
var _done := false

static func open(host: Node, title: String, body: String, buttons: Array,
		checkbox_text := "") -> ModalBox:
	var m := ModalBox.new()
	m._build(title, body, buttons, checkbox_text)
	host.add_child(m)
	m._focus_default.call_deferred()
	return m

func _build(title: String, body: String, buttons: Array, checkbox_text: String) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	margin.add_child(vb)

	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 24)
	vb.add_child(title_label)

	var body_label := Label.new()
	body_label.text = body
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.custom_minimum_size = Vector2(460, 0)
	body_label.add_theme_font_size_override("font_size", 16)
	vb.add_child(body_label)

	if checkbox_text != "":
		_checkbox = CheckBox.new()
		_checkbox.text = checkbox_text
		_checkbox.add_theme_font_size_override("font_size", 16)
		vb.add_child(_checkbox)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	for b in buttons:
		var btn := Button.new()
		btn.text = str(b)
		btn.custom_minimum_size = Vector2(104, 40)
		btn.add_theme_font_size_override("font_size", 16)
		btn.pressed.connect(_finish.bind(str(b)))
		row.add_child(btn)
		if _default_button == null:
			_default_button = btn

func _focus_default() -> void:
	if is_instance_valid(_default_button):
		_default_button.grab_focus()

func _finish(value: String) -> void:
	if _done:
		return
	_done = true
	visible = false
	closed.emit(value, _checkbox != null and _checkbox.button_pressed)
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish("")
