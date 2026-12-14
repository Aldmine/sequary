class_name ChartFilePicker
extends Control

signal canceled
signal picked(path: String)

const DESIGN_SIZE := Vector2(540, 960)
const CARD := Color("#15151c")
const CARD_DEEP := Color("#101016")
const LINE := Color(1, 1, 1, 0.09)
const TEXT := Color("#f2f2f5")
const MUTED := Color(1, 1, 1, 0.45)
const ACCENT := Color("#ffd166")
const DANGER := Color("#ff8a8a")

var start_dir := ""
var _on_pick := Callable()
var _panel: PanelContainer
var _path_edit: LineEdit
var _list: FileListView
var _hint: Label
var _select_btn: Button
var _current_dir := ""
var _last_zip := ""
var _closed := false
var _last_tap_at := -1
var _last_tap_row := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	_build()
	resized.connect(_layout)
	_layout()
	var first := start_dir.strip_edges()
	if first != "" and FileAccess.file_exists(first):
		first = first.get_base_dir()
	_navigate(first if first != "" else _fallback_dir())


func open(dir: String, on_pick: Callable) -> void:
	start_dir = dir
	_on_pick = on_pick
	if is_node_ready():
		_navigate(dir)


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.76)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = DESIGN_SIZE
	_panel.size = DESIGN_SIZE
	_panel.pivot_offset = Vector2.ZERO
	_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	_panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	var title := Label.new()
	title.text = "选择谱面包"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 28)
	head.add_child(title)

	_hint = Label.new()
	_hint.visible = false
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", DANGER)
	box.add_child(_hint)

	var path_row := HBoxContainer.new()
	path_row.add_theme_constant_override("separation", 8)
	box.add_child(path_row)
	_path_edit = LineEdit.new()
	_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_edit.custom_minimum_size = Vector2(0, 46)
	_path_edit.add_theme_font_size_override("font_size", 16)
	_path_edit.text_submitted.connect(func(_text: String): _go_path())
	_path_edit.text_changed.connect(func(_text: String): _update_buttons())
	path_row.add_child(_path_edit)
	var go := _button("前往", 78, 46)
	go.pressed.connect(_go_path)
	path_row.add_child(go)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	box.add_child(nav)
	var up := _button("↑  上一级", 0, 46)
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	up.pressed.connect(_go_up)
	nav.add_child(up)
	var refresh := _button("刷新", 0, 46)
	refresh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refresh.pressed.connect(func(): _navigate(_current_dir))
	nav.add_child(refresh)

	var sep := HSeparator.new()
	box.add_child(sep)

	_list = FileListView.new()
	_list.picker = self
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_list)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	box.add_child(foot)
	var cancel := _button("取消", 0, 54)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_cancel)
	foot.add_child(cancel)
	_select_btn = _button("选择", 0, 54)
	_select_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_select_btn.disabled = true
	_select_btn.add_theme_stylebox_override("normal", _button_style(ACCENT.darkened(0.35)))
	_select_btn.add_theme_stylebox_override("hover", _button_style(ACCENT.darkened(0.35)))
	_select_btn.add_theme_stylebox_override("pressed", _button_style(ACCENT.darkened(0.48)))
	_select_btn.add_theme_color_override("font_color", Color("#1b1407"))
	_select_btn.pressed.connect(_accept)
	foot.add_child(_select_btn)


func _layout() -> void:
	if _panel == null:
		return
	var s := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	s = maxf(s, 0.01)
	_panel.scale = Vector2(s, s)
	_panel.size = DESIGN_SIZE
	_panel.position = (size - DESIGN_SIZE * s) * 0.5


func _navigate(raw: String, keep_name := "") -> void:
	var dir := _clean_dir(raw)
	var da := DirAccess.open(dir)
	if da == null:
		_show_error("无法打开：%s" % raw)
		return
	_current_dir = dir
	_last_zip = ""
	_path_edit.text = dir
	_path_edit.caret_column = 0
	var dirs: Array = []
	for n in DirAccess.get_directories_at(dir):
		if not str(n).begins_with("."):
			dirs.append(str(n))
	var files: Array = []
	for n in DirAccess.get_files_at(dir):
		var name := str(n)
		if name.begins_with(".") or name.get_extension().to_lower() != "zip":
			continue
		files.append(name)
	dirs.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	files.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	var rows: Array = []
	for n in dirs:
		rows.append({"name": n, "path": dir.path_join(n), "dir": true})
	for n in files:
		rows.append({"name": n, "path": dir.path_join(n), "dir": false})
	_list.set_rows(rows, keep_name)
	_clear_hint()
	_update_buttons()


func _clean_dir(raw: String) -> String:
	var text := raw.strip_edges()
	if text.begins_with("file://"):
		text = text.trim_prefix("file://")
	if text == "":
		return _current_dir
	if not text.begins_with("res://") and not text.begins_with("user://") \
			and not text.is_absolute_path():
		text = _current_dir.path_join(text)
	text = text.replace("\\", "/")
	while text.length() > 1 and text.ends_with("/") and not text.ends_with(":/"):
		text = text.left(text.length() - 1)
	return text.simplify_path()


func _go_path() -> void:
	var text := _clean_dir(_path_edit.text)
	if FileAccess.file_exists(text):
		if text.get_extension().to_lower() == "zip":
			_pick(text)
			return
		_show_error("这里只支持 .zip 谱面包。")
		return
	_navigate(text)


func _go_up() -> void:
	var parent := _current_dir.get_base_dir()
	if parent == "" or parent == _current_dir:
		return
	_navigate(parent)


func _fallback_dir() -> String:
	for d in [OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS),
			OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS),
			OS.get_environment("EXTERNAL_STORAGE"), "user://"]:
		var p := str(d).strip_edges()
		if p != "" and DirAccess.open(p) != null:
			return p
	return "user://"


func _on_row_tap(index: int) -> void:
	if index < 0 or index >= _list.rows.size():
		return
	var now := Time.get_ticks_msec()
	var double := index == _last_tap_row and now - _last_tap_at <= 360
	_last_tap_row = index
	_last_tap_at = now
	var row: Dictionary = _list.rows[index]
	if bool(row["dir"]):
		_last_tap_row = -1
		_navigate(str(row["path"]))
		return
	_last_zip = str(row["path"])
	_list.selected = index
	_list.queue_redraw()
	_update_buttons()
	if double:
		_pick(_last_zip)


func _update_buttons() -> void:
	if _select_btn == null:
		return
	var typed := _clean_dir(_path_edit.text)
	var typed_ok := FileAccess.file_exists(typed) and typed.get_extension().to_lower() == "zip"
	_select_btn.disabled = not typed_ok and (_last_zip == "" or not FileAccess.file_exists(_last_zip))


func _accept() -> void:
	var text := _clean_dir(_path_edit.text)
	if FileAccess.file_exists(text) and text.get_extension().to_lower() == "zip":
		_pick(text)
		return
	if _last_zip != "" and FileAccess.file_exists(_last_zip):
		_pick(_last_zip)
		return
	_show_error("请先选中一个 .zip 谱面包。")


func _pick(path: String) -> void:
	if _closed:
		return
	_closed = true
	picked.emit(path)
	if _on_pick.is_valid():
		_on_pick.call(path)
	queue_free()


func _cancel() -> void:
	if _closed:
		return
	_closed = true
	canceled.emit()
	queue_free()


func _show_error(text: String) -> void:
	if _hint == null:
		return
	_hint.text = text
	_hint.visible = true


func _clear_hint() -> void:
	if _hint == null:
		return
	_hint.text = ""
	_hint.visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_cancel()
		get_viewport().set_input_as_handled()


func _button(text: String, width: float, height: float) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, height)
	b.add_theme_font_size_override("font_size", 17)
	return b


func _button_style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.corner_radius_top_left = 8
	s.corner_radius_top_right = 8
	s.corner_radius_bottom_left = 8
	s.corner_radius_bottom_right = 8
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s


func _panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = CARD
	s.border_color = LINE
	s.set_border_width_all(1)
	s.corner_radius_top_left = 18
	s.corner_radius_top_right = 18
	s.corner_radius_bottom_left = 18
	s.corner_radius_bottom_right = 18
	return s


class FileListView:
	extends Control

	const ROW_H := 60.0
	const ICON := 36.0

	var picker: ChartFilePicker
	var rows: Array = []
	var selected := -1
	var scroll := 0.0
	var _press_y := 0.0
	var _press_index := -1
	var _press_scroll := 0.0
	var _dragging := false
	var _touch_index := -1
	var _vel := 0.0
	var _last_y := 0.0
	var _last_at := 0
	var _hover := -1

	func _ready() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_ALL
		set_process(true)

	func set_rows(value: Array, keep_name := "") -> void:
		rows = value
		selected = -1
		for i in range(rows.size()):
			if str(rows[i]["name"]) == keep_name:
				selected = i
				break
		scroll = 0.0
		_vel = 0.0
		queue_redraw()

	func _content_h() -> float:
		return maxf(float(rows.size()) * ROW_H, 1.0)

	func _max_scroll() -> float:
		return maxf(_content_h() - size.y, 0.0)

	func _row_at(pos: Vector2) -> int:
		if pos.x < 0 or pos.x > size.x or pos.y < 0 or pos.y > size.y:
			return -1
		var i := int(floorf((pos.y + scroll) / ROW_H))
		return i if i >= 0 and i < rows.size() else -1

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), CARD_DEEP)
		var font := get_theme_default_font()
		var fs := 17
		var first := maxi(int(floorf(scroll / ROW_H)), 0)
		var last := mini(int(ceilf((scroll + size.y) / ROW_H)), rows.size())
		for i in range(first, last):
			var top := float(i) * ROW_H - scroll
			var rect := Rect2(0, top, size.x, ROW_H)
			if i == selected:
				draw_rect(rect.grow(-4), Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.14))
				draw_rect(Rect2(4, top + 8, 3, ROW_H - 16), ACCENT)
			elif i == _hover:
				draw_rect(rect.grow(-4), Color(1, 1, 1, 0.045))
			if i > 0:
				draw_line(Vector2(48, top), Vector2(size.x - 8, top), LINE, 1.0)
			var row: Dictionary = rows[i]
			var icon_rect := Rect2(12, top + (ROW_H - ICON) * 0.5, ICON, ICON)
			var is_dir := bool(row["dir"])
			draw_rect(icon_rect, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.14) if is_dir
				else Color(0.55, 0.72, 1.0, 0.14))
			var icon := "›" if is_dir else "ZIP"
			var isz := 24 if is_dir else 11
			var iw := font.get_string_size(icon, HORIZONTAL_ALIGNMENT_LEFT, -1, isz).x
			draw_string(font, Vector2(icon_rect.position.x + (ICON - iw) * 0.5,
				icon_rect.position.y + ICON * 0.5 + isz * 0.34), icon,
				HORIZONTAL_ALIGNMENT_LEFT, -1, isz, ACCENT if is_dir else Color("#8fb7ff"))
			var color := TEXT if is_dir or i == selected else Color(1, 1, 1, 0.82)
			var text := _fit(font, str(row["name"]), size.x - 72, fs)
			draw_string(font, Vector2(60, top + ROW_H * 0.5 + 6), text,
				HORIZONTAL_ALIGNMENT_LEFT, size.x - 72, fs, color)
		_draw_scrollbar()

	func _fit(font: Font, text: String, width: float, fs: int) -> String:
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= width:
			return text
		var out := text
		while out.length() > 1:
			out = out.left(out.length() - 1)
			if font.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= width:
				return out + "…"
		return "…"

	func _draw_scrollbar() -> void:
		var max_s := _max_scroll()
		if max_s <= 0.0:
			return
		var track := Rect2(size.x - 5, 4, 3, size.y - 8)
		draw_rect(track, Color(1, 1, 1, 0.05))
		var h := maxf(track.size.y * size.y / _content_h(), 28.0)
		var y := track.position.y + (track.size.y - h) * clampf(scroll / max_s, 0.0, 1.0)
		draw_rect(Rect2(track.position.x, y, track.size.x, h), Color(1, 1, 1, 0.28))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.device == InputEvent.DEVICE_ID_EMULATION:
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				_scroll_by(-70.0)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				_scroll_by(70.0)
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_press(mb.position)
				else:
					_release(mb.position)
				accept_event()
		elif event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			if mm.device == InputEvent.DEVICE_ID_EMULATION:
				return
			_hover = _row_at(mm.position)
			queue_redraw()
			if _press_index >= 0 and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				_drag_to(mm.position)
				accept_event()
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				_touch_index = st.index
				_press(st.position)
			elif st.index == _touch_index:
				_touch_index = -1
				_release(st.position)
				accept_event()
		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			if sd.index == _touch_index:
				_drag_to(sd.position)
				accept_event()
		elif event is InputEventPanGesture:
			_scroll_by((event as InputEventPanGesture).delta.y * 24.0)
			accept_event()

	func _press(pos: Vector2) -> void:
		grab_focus()
		_vel = 0.0
		_press_y = pos.y
		_press_index = _row_at(pos)
		_press_scroll = scroll
		_dragging = false
		_last_y = pos.y
		_last_at = Time.get_ticks_msec()

	func _drag_to(pos: Vector2) -> void:
		if _press_index < 0 and _max_scroll() <= 0.0:
			return
		var dy := pos.y - _press_y
		if not _dragging and absf(dy) < 6.0:
			return
		_dragging = true
		var now := Time.get_ticks_msec()
		var dt := maxf(float(now - _last_at) / 1000.0, 0.001)
		_vel = clampf(-(pos.y - _last_y) / dt, -2400.0, 2400.0)
		_last_y = pos.y
		_last_at = now
		scroll = clampf(_press_scroll - dy, 0.0, _max_scroll())
		queue_redraw()

	func _release(pos: Vector2) -> void:
		var index := _row_at(pos)
		if not _dragging and index == _press_index and index >= 0:
			picker._on_row_tap(index)
		elif _dragging and Time.get_ticks_msec() - _last_at > 90:
			_vel = 0.0
		_press_index = -1
		_dragging = false
		queue_redraw()

	func _scroll_by(dy: float) -> void:
		_vel = 0.0
		scroll = clampf(scroll + dy, 0.0, _max_scroll())
		queue_redraw()

	func _process(delta: float) -> void:
		if _dragging or absf(_vel) < 8.0:
			return
		var before := scroll
		scroll = clampf(scroll + _vel * delta, 0.0, _max_scroll())
		if is_equal_approx(scroll, before):
			_vel = 0.0
		else:
			_vel *= pow(0.015, delta)
		queue_redraw()
