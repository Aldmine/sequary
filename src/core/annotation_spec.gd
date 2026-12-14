class_name AnnotationSpec
extends RefCounted

var id: String = ""
var text: String = "Sequary"
var position: Vector2 = Vector2.ZERO
var rotation: float = 0.0
var font_size: int = 32
var color: Color = Color.WHITE
var ratio: float = 1.0
var z_index: int = 0
var events: Array = []

func state_at(t_ms: float) -> Dictionary:
	if events.is_empty():
		return {
			"text": text, "position": position, "rotation": rotation,
			"font_size": font_size, "color": color, "ratio": ratio,
			"z_index": z_index,
		}
	return {
		"text": str(AnimEvent.eval(events, "text", text, t_ms)),
		"position": AnimEvent.eval(events, "position", position, t_ms),
		"rotation": float(AnimEvent.eval(events, "rotation", rotation, t_ms)),
		"font_size": int(AnimEvent.eval(events, "font_size", font_size, t_ms)),
		"color": AnimEvent.eval(events, "color", color, t_ms),
		"ratio": clampf(float(AnimEvent.eval(events, "ratio", ratio, t_ms)), 0.0, 1.0),
		"z_index": int(AnimEvent.eval(events, "z_index", z_index, t_ms)),
	}

func rotation_deg() -> float:
	return rad_to_deg(rotation)

func set_rotation_deg(deg: float) -> void:
	rotation = deg_to_rad(deg)
