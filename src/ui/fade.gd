extends CanvasLayer

const DURATION := 0.28
const WARM_FRAMES := 3
const QUIT_TAIL := 3.0

enum { IDLE, OUT, IN }

var _state := IDLE
var _pending := ""
var _quit_pending := false

@onready var _rect: ColorRect = $Rect

func change_scene(path: String) -> void:
	if _state == IDLE:
		_transit(path)
	elif _state == IN:
		_pending = path
		_quit_pending = false

func quit_game() -> void:
	if _state == IDLE:
		_quit()
	elif _state == IN:
		_pending = ""
		_quit_pending = true

func _transit(path: String) -> void:
	_state = OUT
	var out := create_tween()
	out.tween_property(_rect, "color:a", 1.0, DURATION)
	await out.finished
	get_tree().change_scene_to_file(path)
	var music := get_tree().root.get_node_or_null("MenuMusic")
	if music != null:
		music.call("set_paused", path != "res://scenes/main_menu.tscn")
	for i in range(WARM_FRAMES):
		await get_tree().process_frame
	_state = IN
	var back := create_tween()
	back.tween_property(_rect, "color:a", 0.0, DURATION)
	await back.finished
	_state = IDLE
	_drain()

func _drain() -> void:
	if _quit_pending:
		_quit_pending = false
		_quit()
	elif _pending != "":
		var next := _pending
		_pending = ""
		_transit(next)

func _quit() -> void:
	_state = OUT
	var music := get_tree().root.get_node_or_null("MenuMusic")
	var out := create_tween()
	out.set_parallel(true)
	out.tween_property(_rect, "color:a", 1.0, DURATION)
	if music != null:
		out.tween_property(music, "volume_linear", 0.0, DURATION)
	await out.finished
	var sfx := get_tree().root.get_node_or_null("UiSfxPlayer")
	var deadline := Time.get_ticks_msec() + int(QUIT_TAIL * 1000.0)
	while sfx != null and _sfx_playing(sfx) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	get_tree().quit()

func _sfx_playing(n: Node) -> bool:
	if n is AudioStreamPlayer and n.playing:
		return true
	for c in n.get_children():
		if _sfx_playing(c):
			return true
	return false
