class_name BlockSpec
extends RefCounted

var id: String = ""
var color: Color = Color.WHITE
var points: PackedVector2Array = PackedVector2Array()
var z_index: int = 0
var events: Array = []

func points_at(t_ms: float) -> PackedVector2Array:
	if events.is_empty():
		return points
	return AnimEvent.eval(events, "points", points, t_ms)

func color_at(t_ms: float) -> Color:
	if events.is_empty():
		return color
	return AnimEvent.eval(events, "color", color, t_ms)

func z_index_at(t_ms: float) -> int:
	if events.is_empty():
		return z_index
	return int(AnimEvent.eval(events, "z_index", z_index, t_ms))

func edge_midpoint(edge: int, t_ms: float) -> Vector2:
	return midpoint_of(points_at(t_ms), edge)

static func midpoint_of(v: PackedVector2Array, edge: int) -> Vector2:
	if v.is_empty():
		return Vector2.ZERO
	var i := posmod(edge, v.size())
	var j := (i + 1) % v.size()
	return (v[i] + v[j]) * 0.5

func edge_direction(edge: int, t_ms: float) -> Vector2:
	return direction_of(points_at(t_ms), edge)

static func direction_of(v: PackedVector2Array, edge: int) -> Vector2:
	if v.size() < 2:
		return Vector2.ZERO
	var i := posmod(edge, v.size())
	var j := (i + 1) % v.size()
	var d := v[j] - v[i]
	if d.length_squared() < 0.000001:
		return Vector2.ZERO
	return d.normalized()

func edge_length(edge: int, t_ms: float) -> float:
	return length_of(points_at(t_ms), edge)

static func length_of(v: PackedVector2Array, edge: int) -> float:
	if v.size() < 2:
		return 0.0
	var i := posmod(edge, v.size())
	var j := (i + 1) % v.size()
	return v[i].distance_to(v[j])

func is_animated() -> bool:
	return not events.is_empty()
