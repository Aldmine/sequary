class_name CameraRig
extends Camera2D

var _chart: Chart = null

func _ready() -> void:
	ignore_rotation = false

func setup(chart: Chart) -> void:
	_chart = chart
	position = Vector2.ZERO
	apply_time(0.0)

func apply_time(t_ms: float) -> float:
	if _chart == null:
		return zoom.x
	var st := _chart.camera_state_at(t_ms)
	var z := float(st["zoom"])
	zoom = Vector2(z, z)
	var off: Vector2 = st["offset"]
	offset = Vector2(off.x, -off.y)
	rotation = float(st["rotation"])
	return z
