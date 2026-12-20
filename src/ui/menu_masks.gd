extends CanvasLayer

const TICK := 3
const SPAWN_CHANCE := 0.5
const GRAY_CHANCE := 0.7
const COUNT_MIN := 1
const COUNT_MAX := 2
const WIDTH_MIN := 128.0
const WIDTH_MAX := 800.0
const HEIGHT_MIN := 40.0
const HEIGHT_MAX := 800.0
const LIFE_MIN := 0.01
const LIFE_MAX := 0.4
const FLICKER_STEP := 0.01
const FLICKER_CHANCE := 0.2
const FLICKER_TICKS_MIN := 1
const FLICKER_TICKS_MAX := 3
const SIZE_JUMP := 5.0
const MODE_GRAY := 0
const MODE_INVERT := 1
const LARGE_AREA := 64000.0
const LOUD_LOW_DB := -24.0
const LOUD_WINDOW_SEC := 0.15
const HOLD_MS_MIN := 20.0
const HOLD_MS_MAX := 50.0
const HOLD_HISTORY_SEC := 0.3
const OUT_BUFFER_SEC := 0.2
const BGM_BUS := "MenuFreeze"

@onready var _rect: ColorRect = $Rect
@onready var _mat: ShaderMaterial = _rect.material

var _rng := RandomNumberGenerator.new()
var _tick_acc := 0.0
var _masks: Array[Dictionary] = []

var _bus_idx := -1
var _bus_created := false
var _cap: AudioEffectCapture
var _cap_idx := -1
var _music: AudioStreamPlayer
var _music_prev_bus := "Master"
var _out: AudioStreamPlayer
var _gen: AudioStreamGenerator
var _pb: AudioStreamGeneratorPlayback
var _frozen := false
var _history := PackedVector2Array()
var _max_hist := 0
var _held := PackedVector2Array()
var _held_i := 0
var _frame_vol_db := 0.0
var _glitch

func _ready() -> void:
	_rng.randomize()
	_glitch = get_node_or_null("../Glitch")
	_setup_audio()
	_sync()

func _exit_tree() -> void:
	_teardown_audio()

func _setup_audio() -> void:
	_bus_idx = AudioServer.get_bus_index(BGM_BUS)
	if _bus_idx == -1:
		AudioServer.add_bus()
		_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus_idx, BGM_BUS)
		AudioServer.set_bus_send(_bus_idx, "Master")
		_bus_created = true
	AudioServer.set_bus_volume_db(_bus_idx, 0.0)
	AudioServer.set_bus_mute(_bus_idx, false)
	_cap = AudioEffectCapture.new()
	_cap.buffer_length = 0.5
	AudioServer.add_bus_effect(_bus_idx, _cap)
	_cap_idx = AudioServer.get_bus_effect_count(_bus_idx) - 1
	_music = get_node_or_null("/root/MenuMusic") as AudioStreamPlayer
	if _music != null:
		_music_prev_bus = _music.bus
		_music.bus = BGM_BUS
	_gen = AudioStreamGenerator.new()
	_gen.mix_rate = AudioServer.get_mix_rate()
	_gen.buffer_length = OUT_BUFFER_SEC
	_out = AudioStreamPlayer.new()
	_out.name = "FreezeOut"
	_out.stream = _gen
	_out.bus = "Master"
	add_child(_out)
	_max_hist = int(ceil(AudioServer.get_mix_rate() * HOLD_HISTORY_SEC))

func _teardown_audio() -> void:
	if _frozen:
		_stop_freeze()
	if _out != null:
		if is_instance_valid(_out):
			_out.stop()
			_out.queue_free()
		_out = null
	_pb = null
	_gen = null
	if _music != null:
		if is_instance_valid(_music):
			_music.bus = _music_prev_bus
		_music = null
	if _cap_idx >= 0 and _bus_idx >= 0 and _bus_idx < AudioServer.bus_count:
		if _cap_idx < AudioServer.get_bus_effect_count(_bus_idx) \
				and AudioServer.get_bus_effect(_bus_idx, _cap_idx) == _cap:
			AudioServer.remove_bus_effect(_bus_idx, _cap_idx)
	_cap = null
	_cap_idx = -1
	if _bus_created and _bus_idx >= 0 and _bus_idx < AudioServer.bus_count:
		if AudioServer.get_bus_name(_bus_idx) == BGM_BUS:
			AudioServer.remove_bus(_bus_idx)
	_bus_created = false
	_bus_idx = -1
	_history = PackedVector2Array()
	_held = PackedVector2Array()
	_held_i = 0

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	_tick_acc += delta
	while _tick_acc >= TICK:
		_tick_acc -= TICK
		_roll_spawn()
	_update_masks(delta)
	_sync()
	_pull_capture()
	_update_audio()

func _view_size() -> Vector2:
	var s := get_viewport().get_visible_rect().size
	return Vector2(maxf(s.x, 1.0), maxf(s.y, 1.0))

func _roll_spawn() -> void:
	if not bgm_loud_enough():
		return
	if _rng.randf() >= SPAWN_CHANCE:
		return
	var vp := _view_size()
	var n := _rng.randi_range(COUNT_MIN, COUNT_MAX)
	for i in n:
		_masks.append(_make_mask(vp))

func _make_mask(vp: Vector2) -> Dictionary:
	var w := minf(_rng.randf_range(WIDTH_MIN, WIDTH_MAX), vp.x)
	var h := minf(_rng.randf_range(HEIGHT_MIN, HEIGHT_MAX), vp.y)
	var pos := Vector2(
		_rng.randf_range(0.0, maxf(vp.x - w, 0.0)),
		_rng.randf_range(0.0, maxf(vp.y - h, 0.0)))
	var mode := MODE_GRAY if _rng.randf() < GRAY_CHANCE else MODE_INVERT
	return {
		"rect": Rect2(pos, Vector2(w, h)),
		"mode": mode,
		"life": _rng.randf_range(LIFE_MIN, LIFE_MAX),
		"age": 0.0,
		"visible": true,
		"flick_acc": 0.0,
		"hide_left": 0.0,
	}

func _clamp_rect(r: Rect2, vp: Vector2) -> Rect2:
	var sz := Vector2(minf(r.size.x, vp.x), minf(r.size.y, vp.y))
	var p := r.position
	p.x = clampf(p.x, 0.0, vp.x - sz.x)
	p.y = clampf(p.y, 0.0, vp.y - sz.y)
	return Rect2(p, sz)

func _jump(m: Dictionary) -> void:
	var r: Rect2 = m["rect"]
	var c := r.get_center()
	var w := clampf(r.size.x + _rng.randf_range(-SIZE_JUMP, SIZE_JUMP), WIDTH_MIN, WIDTH_MAX)
	var h := clampf(r.size.y + _rng.randf_range(-SIZE_JUMP, SIZE_JUMP), HEIGHT_MIN, HEIGHT_MAX)
	m["rect"] = _clamp_rect(Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h)), _view_size())

func _update_masks(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for m in _masks:
		m["age"] = float(m["age"]) + delta
		if float(m["age"]) >= float(m["life"]):
			continue
		if float(m["hide_left"]) > 0.0:
			m["hide_left"] = float(m["hide_left"]) - delta
			if float(m["hide_left"]) <= 0.0:
				m["hide_left"] = 0.0
				m["visible"] = true
				_jump(m)
		else:
			m["flick_acc"] = float(m["flick_acc"]) + delta
			while float(m["flick_acc"]) >= FLICKER_STEP:
				m["flick_acc"] = float(m["flick_acc"]) - FLICKER_STEP
				if _rng.randf() < FLICKER_CHANCE:
					m["visible"] = false
					m["hide_left"] = FLICKER_STEP * _rng.randi_range(FLICKER_TICKS_MIN, FLICKER_TICKS_MAX)
					m["flick_acc"] = 0.0
					break
		alive.append(m)
	_masks = alive

func _slot(m: Dictionary, vp: Vector2) -> Vector4:
	var r: Rect2 = m["rect"]
	return Vector4(r.position.x / vp.x, r.position.y / vp.y, r.end.x / vp.x, r.end.y / vp.y)

func _sync() -> void:
	if _mat == null:
		return
	var vp := _view_size()
	var a := Vector4.ZERO
	var b := Vector4.ZERO
	var ma := MODE_GRAY
	var mb := MODE_GRAY
	var active := 0
	for m in _masks:
		if not bool(m["visible"]):
			continue
		if active == 0:
			a = _slot(m, vp)
			ma = int(m["mode"])
		elif active == 1:
			b = _slot(m, vp)
			mb = int(m["mode"])
		else:
			break
		active += 1
	_mat.set_shader_parameter("mask_a", a)
	_mat.set_shader_parameter("mode_a", ma)
	_mat.set_shader_parameter("mask_b", b)
	_mat.set_shader_parameter("mode_b", mb)
	_rect.visible = active > 0

func masks() -> Array[Dictionary]:
	return _masks

func _pull_capture() -> void:
	if _cap == null:
		return
	var n := _cap.get_frames_available()
	if n <= 0:
		return
	var fr := _cap.get_buffer(n)
	if fr.is_empty():
		return
	_history.append_array(fr)
	var extra := _history.size() - _max_hist
	if extra > 0:
		_history = _history.slice(extra)

func _bgm_rms() -> float:
	var n := int(round(AudioServer.get_mix_rate() * LOUD_WINDOW_SEC))
	n = mini(n, _history.size())
	if n <= 0:
		return 0.0
	var acc := 0.0
	var start := _history.size() - n
	for i in range(start, _history.size()):
		var v := _history[i]
		acc += (v.x * v.x + v.y * v.y) * 0.5
	return sqrt(acc / float(n))

func bgm_loud_enough() -> bool:
	return _bgm_rms() >= db_to_linear(LOUD_LOW_DB)

func _large_visible() -> bool:
	for m in _masks:
		if not bool(m["visible"]):
			continue
		var r: Rect2 = m["rect"]
		if r.size.x * r.size.y >= LARGE_AREA:
			return true
	return false

func _update_audio() -> void:
	var want := _large_visible()
	if want and not _frozen:
		_start_freeze()
	elif not want and _frozen:
		_stop_freeze()
	if _frozen:
		_fill_out()

func _start_freeze() -> void:
	if _frozen or _cap == null or _out == null or _bus_idx < 0:
		return
	if _out.stream == null:
		return
	var rate := AudioServer.get_mix_rate()
	var ms := _rng.randf_range(HOLD_MS_MIN, HOLD_MS_MAX)
	var n := int(round(ms * 0.001 * rate))
	if _history.is_empty() or n <= 0:
		return
	n = mini(n, _history.size())
	_held = _history.slice(_history.size() - n)
	_held_i = 0
	_frame_vol_db = _music.volume_db if _music != null else 0.0
	AudioServer.set_bus_mute(_bus_idx, true)
	_out.volume_db = 0.0
	_out.play()
	_pb = _out.get_stream_playback() as AudioStreamGeneratorPlayback
	if _pb == null:
		_out.stop()
		AudioServer.set_bus_mute(_bus_idx, false)
		return
	_frozen = true
	_set_boost(true)

func _stop_freeze() -> void:
	_frozen = false
	_pb = null
	if _out != null:
		_out.stop()
	if _bus_idx >= 0 and _bus_idx < AudioServer.bus_count:
		AudioServer.set_bus_mute(_bus_idx, false)
	_set_boost(false)

func _set_boost(on: bool) -> void:
	if _glitch != null and is_instance_valid(_glitch):
		_glitch.freeze_boost = on

func _fill_loop(avail: int) -> PackedVector2Array:
	var buf := PackedVector2Array()
	buf.resize(avail)
	var hs := _held.size()
	if hs <= 0:
		return buf
	for i in avail:
		buf[i] = _held[_held_i]
		_held_i += 1
		if _held_i >= hs:
			_held_i = 0
	return buf

func _fill_out() -> void:
	if _pb == null:
		return
	if _music != null:
		_out.volume_db = _music.volume_db - _frame_vol_db
	var avail := _pb.get_frames_available()
	if avail <= 0:
		return
	_pb.push_buffer(_fill_loop(avail))
