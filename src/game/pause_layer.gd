extends CanvasLayer

const SONG_SPEEDS := [0.125, 0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0]

@onready var practice_toggles: Control = $Mask/PracticeToggles
@onready var miss_toggle: Button = $Mask/PracticeToggles/MissToggle
@onready var nbad_toggle: Button = $Mask/PracticeToggles/NbadToggle
@onready var speed_option: OptionButton = $Mask/SpeedOption
@onready var timeline = $Mask/Timeline

var player = null

func setup(p_player) -> void:
	player = p_player
	practice_toggles.visible = player.practice
	speed_option.visible = player.practice
	timeline.visible = player.practice or player.autoplay
	timeline.set_handles(player.practice)
	for i in range(SONG_SPEEDS.size()):
		speed_option.add_item(str(SONG_SPEEDS[i]), i)
	speed_option.select(_speed_index_of(player.practice_speed))
	if player.practice:
		miss_toggle.set_pressed_no_signal(player.auto_pause_miss)
		nbad_toggle.set_pressed_no_signal(player.auto_pause_nbad)
	miss_toggle.toggled.connect(_on_miss_toggled)
	nbad_toggle.toggled.connect(_on_nbad_toggled)
	speed_option.item_selected.connect(_on_speed_picked)
	timeline.scrub.connect(_on_scrub)
	timeline.range_changed.connect(_on_range_changed)

func show_pause() -> void:
	visible = true
	if player == null:
		return
	if player.practice:
		miss_toggle.set_pressed_no_signal(player.auto_pause_miss)
		nbad_toggle.set_pressed_no_signal(player.auto_pause_nbad)
		speed_option.select(_speed_index_of(player.practice_speed))
		timeline.set_state(player._total_duration_ms(),
			player.practice_from_ms, player.practice_to_ms, player.time_ms)
	elif player.autoplay:
		var total: float = player._total_duration_ms()
		timeline.set_state(total, 0.0, total, player.time_ms)

func hide_pause() -> void:
	visible = false

func _on_miss_toggled(on: bool) -> void:
	if player != null:
		player.set_auto_pause("miss", on)

func _on_nbad_toggled(on: bool) -> void:
	if player != null:
		player.set_auto_pause("nbad", on)

func _speed_index_of(v: float) -> int:
	var best := 0
	for i in range(SONG_SPEEDS.size()):
		if absf(float(SONG_SPEEDS[i]) - v) < absf(float(SONG_SPEEDS[best]) - v):
			best = i
	return best

func _on_speed_picked(i: int) -> void:
	if player == null or i < 0 or i >= SONG_SPEEDS.size():
		return
	player.set_practice_speed(float(SONG_SPEEDS[i]))

func _on_scrub(t_ms: float) -> void:
	if player != null:
		player.seek_ms(t_ms)

func _on_range_changed(from_ms: float, to_ms: float) -> void:
	if player != null:
		player.set_practice_range(from_ms, to_ms)
