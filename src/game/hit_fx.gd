class_name HitFx
extends Sprite2D

const FRAME_RATE := 120.0
const SCALE := 0.5

const FRAMES: Array[Texture2D] = [
	preload("res://assets/images/hit_fx/hit_fx.00000.png"),
	preload("res://assets/images/hit_fx/hit_fx.00001.png"),
	preload("res://assets/images/hit_fx/hit_fx.00002.png"),
	preload("res://assets/images/hit_fx/hit_fx.00003.png"),
	preload("res://assets/images/hit_fx/hit_fx.00004.png"),
	preload("res://assets/images/hit_fx/hit_fx.00005.png"),
	preload("res://assets/images/hit_fx/hit_fx.00006.png"),
	preload("res://assets/images/hit_fx/hit_fx.00007.png"),
	preload("res://assets/images/hit_fx/hit_fx.00008.png"),
	preload("res://assets/images/hit_fx/hit_fx.00009.png"),
	preload("res://assets/images/hit_fx/hit_fx.00010.png"),
	preload("res://assets/images/hit_fx/hit_fx.00011.png"),
	preload("res://assets/images/hit_fx/hit_fx.00012.png"),
	preload("res://assets/images/hit_fx/hit_fx.00013.png"),
	preload("res://assets/images/hit_fx/hit_fx.00014.png"),
	preload("res://assets/images/hit_fx/hit_fx.00015.png"),
	preload("res://assets/images/hit_fx/hit_fx.00016.png"),
	preload("res://assets/images/hit_fx/hit_fx.00017.png"),
	preload("res://assets/images/hit_fx/hit_fx.00018.png"),
	preload("res://assets/images/hit_fx/hit_fx.00019.png"),
]

var _t := 0.0
var _frame := 0
var _started := false

func _ready() -> void:
	centered = true
	scale = Vector2(SCALE, SCALE)
	texture = FRAMES[0]

func _process(delta: float) -> void:
	if not _started:
		_started = true
		return
	_t += delta
	var n := FRAMES.size()
	var idx := clampi(int(ceilf(_t * FRAME_RATE)) - 1, 0, n - 1)
	if idx != _frame:
		_frame = idx
		texture = FRAMES[_frame]
	if _t >= float(n) / FRAME_RATE:
		queue_free()
