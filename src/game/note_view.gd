class_name NoteView
extends Node2D

@export var visual_scene: PackedScene
const DEFAULT_DESIGN_LEN := 200.0
@export var design_length: float = DEFAULT_DESIGN_LEN

var spec: NoteSpec = null
var recorded_grade := -1
var flick_armed := false
var fading := false

var progress := 0.0
var note_color := Color.WHITE
var direction := Vector2.RIGHT
var edge_len := 0.0

var visual: Node = null
var _update_fn: Callable
var _retire_fn: Callable

func setup(ns: NoteSpec) -> void:
	spec = ns
	if visual_scene != null:
		visual = visual_scene.instantiate()
		add_child(visual)
		if visual.has_method("setup"):
			visual.call("setup", ns)
		if visual.has_method("update_visual"):
			_update_fn = Callable(visual, "update_visual")
		if visual.has_method("on_retire"):
			_retire_fn = Callable(visual, "on_retire")

func update_visual(p: float, col: Color, dir: Vector2) -> void:
	progress = p
	note_color = col
	direction = dir
	if _update_fn.is_valid():
		_update_fn.call(p, col, dir)

func apply_edge_len(len_px: float) -> void:
	edge_len = maxf(len_px, 0.0)
	if visual == null or not is_instance_valid(visual) or design_length <= 0.0:
		return
	var s := edge_len / design_length if edge_len > 0.0 else 1.0
	visual.scale = Vector2(s, s)

func retire() -> void:
	if _retire_fn.is_valid():
		_retire_fn.call()
	queue_free()

func play_judgment(grade: int) -> void:
	if grade != Judgment.Grade.MISS:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)
