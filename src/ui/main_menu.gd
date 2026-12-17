extends Control

const FIT_PAD := 16.0
const FIT_TOP := 120.0
const TITLE_LIFT := 24.0
const TITLE_PERIOD := 6.0
const BLOCK_SPEED_MIN := 4.0
const BLOCK_SPEED_MAX := 15.0
const BLOCK_SEG_MIN := 2.0
const BLOCK_SEG_MAX := 4.0
const GYRO_MAX_DEG := 18.0
const GYRO_RETURN := 2.2
const GYRO_SMOOTH := 14.0
const DROP_FRAC_START := 160.0 / 991.0
const DROP_FRAC_RIGHT := 200.0 / 991.0
const SIDE_FRAC := 100.0 / 991.0

var _btns: Array[MenuBtn] = []
var _span: Array[Vector4] = []
var _blocks: Array[TextureRect] = []
var _block_base_rot: Array[float] = []
var _block_angle: Array[float] = []
var _block_speed: Array[float] = []
var _block_from: Array[float] = []
var _block_to: Array[float] = []
var _block_dur: Array[float] = []
var _block_t: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _title: TextureRect
var _title_base_y := 0.0
var _anim_t := 0.0
var _gyro_angle := Vector2.ZERO
var _gyro_rate := Vector2.ZERO
var _tilt := Vector2.ZERO
@onready var _particles: Control = $BlurEffect

func _ready() -> void:
	get_viewport().msaa_2d = Viewport.MSAA_4X
	_rng.randomize()
	for c in $GlitchEffect.get_children():
		if c is MenuBtn:
			var b := c as MenuBtn
			if b.action == "start":
				b.ui_sfx_player = UiSfxPlayer
			else:
				b.ui_sfx_player = UiSfxPlayer.get_node("Others")
			_btns.append(b)
			_span.append(b.span())
			b.picked.connect(_on_pick)
		elif c is TextureRect and str(c.name).begins_with("Block"):
			var blk := c as TextureRect
			_blocks.append(blk)
			_block_base_rot.append(blk.rotation)
			_block_angle.append(0.0)
			_block_speed.append(0.0)
			_block_from.append(0.0)
			_block_to.append(_rand_block_speed())
			_block_dur.append(_rng.randf_range(BLOCK_SEG_MIN, BLOCK_SEG_MAX))
			_block_t.append(0.0)
	_title = $GlitchEffect/Title
	_title_base_y = _title.position.y
	get_viewport().size_changed.connect(_fit)
	_fit()

func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.msaa_2d = Viewport.MSAA_DISABLED

func _process(delta: float) -> void:
	_advance(delta)
	_update_gyro(delta)

func _advance(delta: float) -> void:
	_anim_t += delta
	_title.position.y = _title_base_y - TITLE_LIFT * 0.5 * (1.0 - cos(TAU * _anim_t / TITLE_PERIOD))
	for i in _blocks.size():
		_block_t[i] += delta
		var u := clampf(_block_t[i] / maxf(_block_dur[i], 0.001), 0.0, 1.0)
		var e := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
		var spd := lerpf(_block_from[i], _block_to[i], e)
		_block_speed[i] = spd
		_block_angle[i] += deg_to_rad(spd) * delta
		_blocks[i].rotation = _block_base_rot[i] + _block_angle[i]
		if _block_t[i] >= _block_dur[i]:
			_block_from[i] = _block_to[i]
			_block_to[i] = _rand_block_speed()
			_block_dur[i] = _rng.randf_range(BLOCK_SEG_MIN, BLOCK_SEG_MAX)
			_block_t[i] = 0.0

func _rand_block_speed() -> float:
	var mag := _rng.randf_range(BLOCK_SPEED_MIN, BLOCK_SPEED_MAX)
	return mag if _rng.randf() < 0.5 else -mag

func _update_gyro(delta: float) -> void:
	var g := Input.get_gyroscope()
	var v := Vector2(g.y, g.x)
	_gyro_rate = _gyro_rate.lerp(v, clampf(delta * GYRO_SMOOTH, 0.0, 1.0))
	_gyro_angle += _gyro_rate * delta
	var limit := deg_to_rad(GYRO_MAX_DEG)
	if _gyro_angle.length() > limit:
		_gyro_angle = _gyro_angle.normalized() * limit
	_gyro_angle = _gyro_angle.lerp(Vector2.ZERO, clampf(delta * GYRO_RETURN, 0.0, 1.0))
	_tilt = _gyro_angle / limit
	for b in _btns:
		b.tilt = _tilt

func tilt() -> Vector2:
	return _tilt

func block_speed(i: int) -> float:
	return _block_speed[i]

func _fit() -> void:
	if _btns.is_empty():
		return
	var vp := get_viewport_rect().size
	if _title != null:
		_title.position.x = (vp.x - _title.size.x) * 0.5
	var sh := MenuBtn.SHIFT_PX
	var top := FIT_TOP
	var room := Vector2(vp.x - (FIT_PAD + sh.x) * 2.0, vp.y - top - FIT_PAD - sh.y * 2.0)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var rlo := Vector2(INF, INF)
	var rhi := Vector2(-INF, -INF)
	for i in _btns.size():
		var c := _btns[i].rest_center
		var s := _span[i]
		lo = lo.min(c + Vector2(s.x, s.y))
		hi = hi.max(c + Vector2(s.z, s.w))
		rlo = rlo.min(c)
		rhi = rhi.max(c)
	var need := hi - lo
	var pspan := rhi - rlo
	var side := need - pspan
	var mid := (rlo + rhi) * 0.5
	var k := INF
	if side.x > 0.001:
		k = minf(k, (room.x - pspan.x) / side.x)
	if side.y > 0.001:
		k = minf(k, (room.y - pspan.y) / side.y)
	k = clampf(k, 0.05, 8.0)
	var f := Vector2.ONE
	if pspan.x > 0.001:
		f.x = maxf((room.x - side.x * k) / pspan.x, 1.0)
	var centers: Array[Vector2] = []
	for i in _btns.size():
		centers.append(mid + (_btns[i].rest_center - mid) * f)
	var nlo := Vector2(INF, INF)
	var nhi := Vector2(-INF, -INF)
	for i in _btns.size():
		var s := _span[i]
		nlo = nlo.min(centers[i] + Vector2(s.x, s.y) * k)
		nhi = nhi.max(centers[i] + Vector2(s.z, s.w) * k)
	var off := vp * 0.5 - (nlo + nhi) * 0.5
	for i in _btns.size():
		_btns[i].fit_scale = k
		var is_start := _btns[i].action == "start"
		var drop := DROP_FRAC_START if is_start else DROP_FRAC_RIGHT
		var side_off := SIDE_FRAC * (-vp.y if is_start else vp.y)
		_btns[i].fit_center = centers[i] + off + Vector2(side_off, vp.y * drop)

func _on_pick(action: String) -> void:
	match action:
		"start":
			Fade.change_scene("res://scenes/song_select.tscn")
		"settings":
			Fade.change_scene("res://scenes/settings.tscn")
		"quit":
			Fade.quit_game()
