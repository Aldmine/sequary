class_name MenuTitle
extends TextureRect

const TILT_DEG := 5.0
const TILT_FOCAL := 700.0
const COLS := 12
const ROWS := 3

var tilt := Vector2.ZERO:
	set(value):
		if value != tilt:
			tilt = value
			queue_redraw()

var _tex: Texture2D

func _ready() -> void:
	_tex = texture
	texture = null

func _project(q: Vector2) -> Vector2:
	if tilt == Vector2.ZERO:
		return q
	var yaw := deg_to_rad(tilt.x * TILT_DEG)
	var pitch := deg_to_rad(tilt.y * TILT_DEG)
	var cy := cos(yaw)
	var sy := sin(yaw)
	var cp := cos(pitch)
	var sp := sin(pitch)
	var x1 := q.x * cy
	var z1 := -q.x * sy
	var y2 := q.y * cp - z1 * sp
	var z2 := q.y * sp + z1 * cp
	var persp := TILT_FOCAL / maxf(TILT_FOCAL - z2, TILT_FOCAL * 0.25)
	return Vector2(x1, y2) * persp

func _content_rect() -> Rect2:
	var ts := _tex.get_size()
	var sc := minf(size.x / ts.x, size.y / ts.y)
	var ds := ts * sc
	return Rect2((size - ds) * 0.5, ds)

func grid_points() -> PackedVector2Array:
	var out := PackedVector2Array()
	if _tex == null:
		return out
	var r := _content_rect()
	var c := size * 0.5
	for j in ROWS + 1:
		for i in COLS + 1:
			var p := r.position + Vector2(r.size.x * float(i) / COLS, r.size.y * float(j) / ROWS)
			out.append(c + _project(p - c))
	return out

func _draw() -> void:
	if _tex == null:
		return
	var r := _content_rect()
	var c := size * 0.5
	var stride := COLS + 1
	var grid := PackedVector2Array()
	grid.resize(stride * (ROWS + 1))
	var uv := PackedVector2Array()
	uv.resize(stride * (ROWS + 1))
	for j in ROWS + 1:
		for i in stride:
			var u := float(i) / float(COLS)
			var v := float(j) / float(ROWS)
			var p := r.position + Vector2(r.size.x * u, r.size.y * v)
			grid[j * stride + i] = c + _project(p - c)
			uv[j * stride + i] = Vector2(u, v)
	var w := Color.WHITE
	var wc := PackedColorArray([w, w, w, w])
	for j in ROWS:
		for i in COLS:
			var a := j * stride + i
			var b := (j + 1) * stride + i
			var d := (j + 1) * stride + i + 1
			var e := j * stride + i + 1
			draw_polygon(
				PackedVector2Array([grid[a], grid[b], grid[d], grid[e]]),
				wc,
				PackedVector2Array([uv[a], uv[b], uv[d], uv[e]]),
				_tex)
