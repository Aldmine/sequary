extends AudioStreamPlayer

func _ready() -> void:
	if not playing:
		play()

func set_paused(p: bool) -> void:
	stream_paused = p

func playback_position() -> float:
	return get_playback_position()
