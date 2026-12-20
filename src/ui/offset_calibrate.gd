extends Control

const BPM := 70.0
const BEATS_PER_CYCLE := 4
const BEAT_ORIGIN_MS := 10.0

const LINE_TOP := 28.0
const LINE_BOTTOM := 29.0
const LINE_THICK := 4.0
const LABEL_W := 72.0
const LABEL_SIZE := 37

const PERFECT_MS := 60.0
const NBAD_MS := 180.0
const FLASH_MS := 800.0

const NOTE_SIZE := Vector2(200.0, 24.0)
const FADE_IN_S := 2.0
const AUDIO_DB := -6.0
const HIT_SFX: AudioStream = preload("res://assets/audio/click_0.ogg")

const COLOR_PERFECT := Color(0.7921569, 0.28627452, 1.0)
const COLOR_NBAD := Color(0.1882353, 0.90588236, 0.0)

var _note_tex: Texture2D = preload("res://assets/images/notes/t.png")
var _player: AudioStreamPlayer
var _hit_player: AudioStreamPlayer
var _cycle_ms := 2000.0
var BEAT_MS := 60000.0 / BPM
var NOTE_SPEED := 222.0
var _fade := 0.0
var _labels: Array[int] = [0, 0, 0, 0]
var _judged: Array[bool] = [false, false, false, false]
var _flashes: Array[Dictionary] = []
var _now_override := -1.0
var _touch_down := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_sync_speed)
	_setup_audio()
	_setup_hit_audio()
	_sync_speed()

func _line_gap() -> float:
	return (size.y - LINE_TOP - LINE_BOTTOM) / float(BEATS_PER_CYCLE - 1)

func _sync_speed() -> void:
	if size.y < LINE_TOP + LINE_BOTTOM + 1.0:
		return
	NOTE_SPEED = _line_gap() / (BEAT_MS / 1000.0)

func _setup_audio() -> void:
	var src := load("res://assets/audio/offset_beater.ogg") as AudioStreamOggVorbis
	if src == null:
		return
	var st := src.duplicate() as AudioStreamOggVorbis
	st.loop = true
	_cycle_ms = st.get_length() * 1000.0
	BEAT_MS = _cycle_ms / float(BEATS_PER_CYCLE)
	_sync_speed()
	_player = AudioStreamPlayer.new()
	_player.stream = st
	_player.volume_db = -80.0
	add_child(_player)
	_player.play()

func _setup_hit_audio() -> void:
	_hit_player = AudioStreamPlayer.new()
	_hit_player.stream = HIT_SFX
	_hit_player.volume_db = Sequary.hit_sfx_db()
	add_child(_hit_player)

func _process(delta: float) -> void:
	_fade = minf(_fade + delta / FADE_IN_S, 1.0)
	if _player != null:
		_player.volume_db = AUDIO_DB + linear_to_db(maxf(_fade, 0.0001))
	if _hit_player != null:
		_hit_player.volume_db = Sequary.hit_sfx_db()
	_prune_flashes()
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _touch_down:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			try_judge(_u_ms())
			accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_touch_down = st.pressed
		if st.pressed:
			try_judge(_u_ms())
			accept_event()

func _u_ms() -> float:
	if _player == null or not _player.playing:
		return 0.0
	var pos := _player.get_playback_position() \
		+ AudioServer.get_time_since_last_mix() \
		- AudioServer.get_output_latency()
	return pos * 1000.0

func _now_ms() -> float:
	if _now_override >= 0.0:
		return _now_override
	return float(Time.get_ticks_usec()) / 1000.0

func _line_y(i: int) -> float:
	return LINE_TOP + _line_gap() * float(i)

func _note_y(u: float) -> float:
	return _line_y(0) + NOTE_SPEED * (u - BEAT_ORIGIN_MS) / 1000.0

func try_judge(u: float) -> bool:
	if _player == null or not _player.playing:
		return false
	var k := int(round((u - BEAT_ORIGIN_MS) / BEAT_MS))
	var line := 0
	var beat_u := BEAT_ORIGIN_MS
	if k >= BEATS_PER_CYCLE:
		line = 0
		beat_u = _cycle_ms + BEAT_ORIGIN_MS
	elif k > 0:
		line = k
		beat_u = BEAT_ORIGIN_MS + BEAT_MS * float(k)
	var dt := u - beat_u
	if absf(dt) > NBAD_MS:
		return false
	_apply(line, dt)
	return true

func _apply(line: int, dt: float) -> void:
	_sync_speed()
	_labels[line] = int(round(dt))
	_judged[line] = true
	var col := COLOR_PERFECT if absf(dt) <= PERFECT_MS else COLOR_NBAD
	_flashes.append({
		"y": _line_y(line) + dt * NOTE_SPEED / 1000.0,
		"color": col,
		"t0": _now_ms(),
	})
	if _hit_player != null:
		_hit_player.volume_db = Sequary.hit_sfx_db()
		_hit_player.play()

func _prune_flashes() -> void:
	var now := _now_ms()
	var i := _flashes.size() - 1
	while i >= 0:
		if now - float(_flashes[i]["t0"]) >= FLASH_MS:
			_flashes.remove_at(i)
		i -= 1

func has_judgements() -> bool:
	for i in BEATS_PER_CYCLE:
		if _judged[i]:
			return true
	return false

func judged_count() -> int:
	var n := 0
	for i in BEATS_PER_CYCLE:
		if _judged[i]:
			n += 1
	return n

func median_offset() -> int:
	var a: Array[int] = []
	for i in BEATS_PER_CYCLE:
		if _judged[i]:
			a.append(_labels[i])
	if a.is_empty():
		return 0
	a.sort()
	var n := a.size()
	var m: float = float(a[n / 2]) if n % 2 == 1 else float(a[n / 2 - 1] + a[n / 2]) * 0.5
	return clampi(int(round(m)), -500, 500)

func _fmt(v: int) -> String:
	if v > 0:
		return "+%d" % v
	return "%d" % v

func _draw() -> void:
	_sync_speed()
	var w := size.x
	var line_end := w - LABEL_W
	var font := get_theme_font("font", "Label")
	var font_col := get_theme_color("font_color", "Label")
	for i in BEATS_PER_CYCLE:
		var y := _line_y(i)
		draw_rect(Rect2(0.0, y - LINE_THICK * 0.5, line_end, LINE_THICK),
			Color(1.0, 1.0, 1.0, 1.0))
		if not _judged[i]:
			continue
		var txt := _fmt(_labels[i])
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
		var asc := font.get_ascent(LABEL_SIZE)
		var desc := font.get_descent(LABEL_SIZE)
		draw_string(font, Vector2(w - tw, y + (asc - desc) * 0.5), txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, font_col)

	_draw_flashes()
	var u := _u_ms()
	_draw_note(_note_y(u))
	_draw_note(_note_y(u - _cycle_ms))

func _note_x() -> float:
	return (size.x - LABEL_W) * 0.5

func _draw_note(cy: float) -> void:
	if cy < -NOTE_SIZE.y or cy > size.y + NOTE_SIZE.y:
		return
	var r := Rect2(Vector2(_note_x() - NOTE_SIZE.x * 0.5, cy - NOTE_SIZE.y * 0.5), NOTE_SIZE)
	draw_texture_rect(_note_tex, r, false)

func _draw_flashes() -> void:
	var now := _now_ms()
	for f in _flashes:
		var p := clampf((now - float(f["t0"])) / FLASH_MS, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - p, 3.0)
		var cx := _note_x()
		var half := cx * e
		if half <= 0.5:
			continue
		var c: Color = f["color"]
		var y := float(f["y"])
		draw_rect(Rect2(cx - half, y - LINE_THICK * 0.5, half * 2.0, LINE_THICK),
			Color(c.r, c.g, c.b, 1.0 - e))
