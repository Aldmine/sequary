class_name BlockView
extends Polygon2D

var spec: BlockSpec = null

static func flip_ys(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in range(pts.size()):
		out[i] = Vector2(pts[i].x, -pts[i].y)
	return out

func setup(s: BlockSpec) -> void:
	spec = s
	polygon = flip_ys(s.points_at(0.0))
	color = s.color_at(0.0)
	z_index = clampi(s.z_index_at(0.0), -4096, 4096)

func apply_time(t_ms: float) -> void:
	if spec == null or spec.events.is_empty():
		return
	polygon = flip_ys(spec.points_at(t_ms))
	color = spec.color_at(t_ms)
	z_index = clampi(spec.z_index_at(t_ms), -4096, 4096)
