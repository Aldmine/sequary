extends Control

signal scrub(t_ms: float)
signal range_changed(from_ms: float, to_ms: float)

const DESIGN_SHORT_PX := 720.0
const DESIGN_SHORT_CM := 10.0
const HANDLE_CM := 0.75
const TRI := HANDLE_CM / DESIGN_SHORT_CM * DESIGN_SHORT_PX
const TRACK_H := 24.0
const TRACK_Y := TRI + 16.0
const EDGE := 8.0

const TRACK_COL := Color("#555f")
const SPAN_COL := Color("#aaaf")
const CURSOR_COL := Color("#6cb0ff")

var duration_ms := 1.0
var from_ms := 0.0
var to_ms := 1.0
var cursor_ms := 0.0
var handles_visible := true

var _drag := ""

func _ready() -> void:
	custom_minimum_size.y = TRACK_Y + TRACK_H
	mouse_filter = Control.MOUSE_FILTER_STOP

func set_state(p_duration: float, p_from: float, p_to: float, p_cursor: float) -> void:
	duration_ms = maxf(p_duration, 1.0)
	from_ms = clampf(p_from, 0.0, duration_ms)
	to_ms = clampf(p_to, 0.0, duration_ms)
	if from_ms > to_ms:
		var tmp := from_ms
		from_ms = to_ms
		to_ms = tmp
	cursor_ms = clampf(p_cursor, 0.0, duration_ms)
	queue_redraw()

func set_cursor(t_ms: float) -> void:
	cursor_ms = clampf(t_ms, 0.0, duration_ms)
	queue_redraw()

func set_range(p_from: float, p_to: float) -> void:
	from_ms = clampf(p_from, 0.0, duration_ms)
	to_ms = clampf(p_to, from_ms, duration_ms)
	queue_redraw()

func set_handles(on: bool) -> void:
	handles_visible = on
	if not on:
		_drag = ""
	queue_redraw()


func _time_to_x(t: float) -> float:
	var w := maxf(size.x - EDGE * 2.0, 1.0)
	return EDGE + clampf(t / duration_ms, 0.0, 1.0) * w

func _x_to_time(x: float) -> float:
	var w := maxf(size.x - EDGE * 2.0, 1.0)
	return clampf((x - EDGE) / w, 0.0, 1.0) * duration_ms


func _draw() -> void:
	var w := maxf(size.x - EDGE * 2.0, 1.0)
	draw_rect(Rect2(EDGE, TRACK_Y, w, TRACK_H), TRACK_COL)

	if handles_visible:
		var xa := _time_to_x(from_ms)
		var xb := _time_to_x(to_ms)
		if xb > xa:
			draw_rect(Rect2(xa, TRACK_Y, xb - xa, TRACK_H), SPAN_COL)
		_draw_handle(xa)
		_draw_handle(xb)

	var xc := _time_to_x(cursor_ms)
	draw_rect(Rect2(xc - 3.0, TRACK_Y - 6.0, 6.0, TRACK_H + 12.0), CURSOR_COL)

func _draw_handle(cx: float) -> void:
	var half := TRI * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - half, TRACK_Y - TRI),
		Vector2(cx + half, TRACK_Y - TRI),
		Vector2(cx, TRACK_Y),
	]), Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_drag = _pick(mb.position)
			if _drag == "":
				return
			_apply(mb.position)
		else:
			_drag = ""
		accept_event()
	elif event is InputEventMouseMotion and _drag != "":
		_apply((event as InputEventMouseMotion).position)
		accept_event()

func _pick(p: Vector2) -> String:
	if not handles_visible:
		return "cursor"
	if p.y >= TRACK_Y:
		return "cursor"
	var da := absf(p.x - _time_to_x(from_ms))
	var db := absf(p.x - _time_to_x(to_ms))
	var half := TRI * 0.5
	if da <= half and da <= db:
		return "from"
	if db <= half:
		return "to"
	return ""

func _apply(p: Vector2) -> void:
	var t := _x_to_time(p.x)
	match _drag:
		"from":
			from_ms = t
			if from_ms > to_ms:
				var tmp := from_ms
				from_ms = to_ms
				to_ms = tmp
				_drag = "to"
			range_changed.emit(from_ms, to_ms)
		"to":
			to_ms = t
			if to_ms < from_ms:
				var tmp := to_ms
				to_ms = from_ms
				from_ms = tmp
				_drag = "from"
			range_changed.emit(from_ms, to_ms)
		"cursor":
			cursor_ms = clampf(t, 0.0, duration_ms)
			scrub.emit(cursor_ms)
	queue_redraw()
