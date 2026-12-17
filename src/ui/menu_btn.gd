class_name MenuBtn
extends Control

@export var ui_sfx_player: AudioStreamPlayer

signal picked(action: String)

const SIDE := 360.0
const BOX := 680.0
const BTN_ORIGIN := Vector2((BOX - SIDE) * 0.5, (BOX - SIDE) * 0.5)
const CELL_CORNERS := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]

const SPIN_DEG := 15.0
const SKEW_DEG := 25.0
const SCALE_LO := 0.8
const SCALE_HI := 1.2
const DRIFT_PX := 20.0
const SHIFT_PX := Vector2(26.0, 20.0)

const FIT_SPAN := 900.0
const FIT_STEP := 0.2

const PITCH_JITTER := 0.2

@export var texture: Texture2D
@export var texture_pressed: Texture2D
@export var quad := PackedVector2Array([
	Vector2(0, 0), Vector2(0, 360), Vector2(360, 360), Vector2(360, 0)])
@export var inner_points := PackedVector2Array()
@export var rigid_rect := Rect2(80, 80, 200, 200)
@export var base_scale := 1.0
@export var draw_scale := 1.0
@export var rest_center := Vector2.ZERO
@export var phase := 0.0
@export var action := ""
@export var tilt_deg := 10.0
@export var tilt_focal := 700.0
@export var tilt_shift_px := Vector2(10.0, 6.0)

var fit_scale := 1.0
var fit_center := Vector2.ZERO
var tilt := Vector2.ZERO

var _t := 0.0
var _raw := PackedVector2Array()
var _corners := PackedVector2Array()
var _xs := PackedFloat64Array()
var _ys := PackedFloat64Array()
var _busy := false
var _norm_texture: Texture2D
var _colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])

func _ready() -> void:
	size = Vector2(BOX, BOX)
	pivot_offset = Vector2(BOX, BOX) * 0.5
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_norm_texture = texture
	_raw = quad.duplicate()
	_corners = _project_all(_raw)
	fit_center = rest_center
	var r := rigid_rect
	for p in inner_points:
		r = r.expand(p)
	_sync_grid(r)
	set_process(true)

func _sync_grid(r: Rect2) -> void:
	r = r.intersection(Rect2(Vector2.ZERO, Vector2(SIDE, SIDE)))
	_xs = PackedFloat64Array([0.0, r.position.x, r.end.x, SIDE])
	_ys = PackedFloat64Array([0.0, r.position.y, r.end.y, SIDE])

func _process(delta: float) -> void:
	_t += delta
	var p := _pose(_t)
	_raw = p["corners"]
	_corners = _project_all(_raw)
	position = fit_center + p["off"] + tilt * tilt_shift_px - Vector2(BOX, BOX) * 0.5
	rotation = p["rot"]
	scale = Vector2(p["sc"], p["sc"])
	queue_redraw()

func _project_all(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(points.size())
	for i in points.size():
		out[i] = _project_local(points[i])
	return out

func _project_local(p: Vector2) -> Vector2:
	if tilt == Vector2.ZERO:
		return p
	var c := Vector2(SIDE, SIDE) * 0.5
	var q := p - c
	var yaw := deg_to_rad(tilt.x * tilt_deg)
	var pitch := deg_to_rad(tilt.y * tilt_deg)
	var cy := cos(yaw)
	var sy := sin(yaw)
	var x1 := q.x * cy
	var z1 := -q.x * sy
	var cp := cos(pitch)
	var sp := sin(pitch)
	var y2 := q.y * cp - z1 * sp
	var z2 := q.y * sp + z1 * cp
	var persp := tilt_focal / maxf(tilt_focal - z2, tilt_focal * 0.25)
	return c + Vector2(x1, y2) * persp

func _pose(t: float) -> Dictionary:
	return {
		"rot": deg_to_rad(SPIN_DEG) * sin(0.26 * t + phase),
		"sc": fit_scale * base_scale * draw_scale * lerpf(SCALE_LO, SCALE_HI,
			0.5 + 0.5 * sin(0.21 * t + phase * 1.7)),
		"corners": _corners_at(t),
		"off": Vector2(SHIFT_PX.x * sin(0.19 * t + phase),
			SHIFT_PX.y * sin(0.23 * t + phase)),
	}

func _span_at(t: float) -> Vector4:
	var rot := deg_to_rad(SPIN_DEG) * sin(0.26 * t + phase)
	var cs := cos(rot)
	var sn := sin(rot)
	var sc := base_scale * lerpf(SCALE_LO, SCALE_HI,
		0.5 + 0.5 * sin(0.21 * t + phase * 1.7))
	var c := Vector2(SIDE, SIDE) * 0.5
	var r := Vector4(INF, INF, -INF, -INF)
	for p in _corners_at(t):
		var v := (p - c) * sc
		var qx := v.x * cs - v.y * sn
		var qy := v.x * sn + v.y * cs
		r.x = minf(r.x, qx)
		r.y = minf(r.y, qy)
		r.z = maxf(r.z, qx)
		r.w = maxf(r.w, qy)
	return r

func span() -> Vector4:
	var r := Vector4(INF, INF, -INF, -INF)
	var t := 0.0
	while t < FIT_SPAN:
		var s := _span_at(t)
		r.x = minf(r.x, s.x)
		r.y = minf(r.y, s.y)
		r.z = maxf(r.z, s.z)
		r.w = maxf(r.w, s.w)
		t += FIT_STEP
	return r

func _corners_at(t: float) -> PackedVector2Array:
	var k := tan(deg_to_rad(SKEW_DEG) * sin(0.17 * t + phase * 2.3))
	var c := Vector2(SIDE, SIDE) * 0.5
	var out := PackedVector2Array()
	out.resize(4)
	for i in range(4):
		var a := float(i) * 1.7 + phase
		var w := 0.34 + 0.11 * float(i)
		var rel := quad[i] + Vector2(cos(w * t + a), sin(w * t + a * 1.3)) * DRIFT_PX - c
		out[i] = c + Vector2(rel.x + k * rel.y, rel.y)
	return out

func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point - BTN_ORIGIN, _corners)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_press()
		else:
			_release()
	elif event is InputEventScreenTouch:
		if (event as InputEventScreenTouch).pressed:
			_press()
		else:
			_release()

func _press() -> void:
	if _busy:
		return
	_busy = true
	accept_event()
	if texture_pressed != null:
		texture = texture_pressed
		queue_redraw()
	if ui_sfx_player != null:
		ui_sfx_player.pitch_scale = 1.0 + randf_range(-PITCH_JITTER, PITCH_JITTER)
		ui_sfx_player.play()
	picked.emit(action)

func _release() -> void:
	if not _busy:
		return
	_busy = false
	if _norm_texture != null and texture != _norm_texture:
		texture = _norm_texture
		queue_redraw()

func _draw() -> void:
	if texture == null:
		return
	for j in range(3):
		for i in range(3):
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for d in CELL_CORNERS:
				var gi: int = i + d.x
				var gj: int = j + d.y
				pts.append(BTN_ORIGIN + _project_local(_grid_point(gi, gj)))
				uvs.append(Vector2(_xs[gi], _ys[gj]) / SIDE)
			draw_polygon(pts, _colors, uvs, texture)

func _grid_point(i: int, j: int) -> Vector2:
	var u := _xs[i]
	var v := _ys[j]
	var eu := i == 0 or i == 3
	var ev := j == 0 or j == 3
	if eu and ev:
		if j == 0:
			return _raw[0] if i == 0 else _raw[3]
		return _raw[1] if i == 0 else _raw[2]
	if ev:
		if j == 0:
			return _raw[0].lerp(_raw[3], u / SIDE)
		return _raw[1].lerp(_raw[2], u / SIDE)
	if eu:
		if i == 0:
			return _raw[0].lerp(_raw[1], v / SIDE)
		return _raw[3].lerp(_raw[2], v / SIDE)
	return Vector2(u, v)
