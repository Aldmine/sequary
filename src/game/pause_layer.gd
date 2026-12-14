extends CanvasLayer

@onready var practice_toggles: Control = $Mask/PracticeToggles
@onready var miss_chk: CheckButton = $Mask/PracticeToggles/MissChk
@onready var nbad_chk: CheckButton = $Mask/PracticeToggles/NbadChk
@onready var timeline = $Mask/Timeline

var player = null

func setup(p_player) -> void:
	player = p_player
	practice_toggles.visible = player.practice
	timeline.visible = player.practice or player.autoplay
	timeline.set_handles(player.practice)
	if player.practice:
		miss_chk.set_pressed_no_signal(player.auto_pause_miss)
		nbad_chk.set_pressed_no_signal(player.auto_pause_nbad)
	miss_chk.toggled.connect(_on_miss_toggled)
	nbad_chk.toggled.connect(_on_nbad_toggled)
	timeline.scrub.connect(_on_scrub)
	timeline.range_changed.connect(_on_range_changed)

func show_pause() -> void:
	visible = true
	if player == null:
		return
	if player.practice:
		miss_chk.set_pressed_no_signal(player.auto_pause_miss)
		nbad_chk.set_pressed_no_signal(player.auto_pause_nbad)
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

func _on_scrub(t_ms: float) -> void:
	if player != null:
		player.seek_ms(t_ms)

func _on_range_changed(from_ms: float, to_ms: float) -> void:
	if player != null:
		player.set_practice_range(from_ms, to_ms)
