extends CanvasLayer

const BUS := 0
const FULL := 0.005
const GAIN := 0.5
const TAU := 0.02

var _cap: AudioEffectCapture
var _cap_index := -1
var _energy := 0.0
var _level := 0.0
var freeze_boost := false

@onready var _rect: ColorRect = $Rect
@onready var _mat: ShaderMaterial = _rect.material

func _ready() -> void:
	_cap = AudioEffectCapture.new()
	_cap.buffer_length = 0.1
	_cap_index = AudioServer.get_bus_effect_count(BUS)
	AudioServer.add_bus_effect(BUS, _cap)

func _exit_tree() -> void:
	if _cap_index < 0 or _cap_index >= AudioServer.get_bus_effect_count(BUS):
		return
	if AudioServer.get_bus_effect(BUS, _cap_index) == _cap:
		AudioServer.remove_bus_effect(BUS, _cap_index)
	_cap_index = -1

func _process(delta: float) -> void:
	var raw := _pull()
	if raw >= 0.0:
		_energy = lerpf(_energy, raw * raw, clampf(delta / TAU, 0.0, 1.0))
	var vol := db_to_linear(AudioServer.get_bus_volume_db(BUS))
	_level = clampf(_energy * vol * vol / FULL * GAIN, 0.0, 1.0)
	if _level < 0.004:
		_level = 0.0
	if freeze_boost:
		_level = clampf(_level * 2.0, 0.0, 1.0)
	_mat.set_shader_parameter("strength", _level)

func level() -> float:
	return _level

func energy() -> float:
	return _energy

func _pull() -> float:
	if _cap == null:
		return -1.0
	var frames := _cap.get_buffer(_cap.get_frames_available())
	if frames.is_empty():
		return -1.0
	var acc := 0.0
	for f in frames:
		var m := (f.x + f.y) * 0.5
		acc += m * m
	return sqrt(acc / float(frames.size()))
