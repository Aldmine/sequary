extends Control

@export var ring_radius := 35.0
@export var ring_width := 5.0
@export var track_color := Color(1, 1, 1, 0.28)
@export var progress_color := Color(1, 1, 1, 1)
@export_range(-180.0, 180.0, 1.0) var start_angle_deg := -90.0
@export var draw_track := true

var progress := 0.0

func set_progress(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if is_equal_approx(value, progress):
		return
	progress = value
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	if draw_track:
		draw_arc(center, ring_radius, 0.0, TAU, 96, track_color, ring_width, true)
	if progress <= 0.0:
		return
	var start := deg_to_rad(start_angle_deg)
	draw_arc(center, ring_radius, start, start + TAU * progress, 96,
		progress_color, ring_width, true)
