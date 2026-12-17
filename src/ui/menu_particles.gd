extends Control

const SIZE_MIN := 48.0
const SIZE_MAX := 180.0
const LIFE_MIN := 2.0
const LIFE_MAX := 4.0
const FADE_IN := 0.25
const FADE_OUT := 0.35
const DIST_FACTOR := 0.25

const BLUR_SHADER := preload("res://resources/shaders/menu_blur.gdshader")

const SOURCES := [
	{
		"tex": preload("res://assets/images/ui/main_menu/glowing_circle.png"),
		"region": Rect2(399, 138, 441, 441),
		"count": 6,
	},
	{
		"tex": preload("res://assets/images/ui/main_menu/glowing_ring.png"),
		"region": Rect2(400, 138, 440, 440),
		"count": 6,
	},
]

@onready var _group: Control = $Group

var particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	var blur := ShaderMaterial.new()
	blur.shader = BLUR_SHADER
	for spec in SOURCES:
		var atlas := AtlasTexture.new()
		atlas.atlas = spec["tex"]
		atlas.region = spec["region"]
		for i in int(spec["count"]):
			var node := TextureRect.new()
			node.texture = atlas
			node.material = blur
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			node.stretch_mode = TextureRect.STRETCH_SCALE
			_group.add_child(node)
			var p := {"node": node, "kind": str(spec["tex"].resource_path)}
			particles.append(p)
			_seed_particle(p, true)

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	for p in particles:
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["life"]):
			_seed_particle(p, false)
		_apply(p)

func _screen() -> Rect2:
	var vp := get_viewport_rect().size
	var s := size
	if s.x <= 1.0 or s.y <= 1.0:
		s = vp
	return Rect2(Vector2.ZERO, s)

func _seed_particle(p: Dictionary, initial: bool) -> void:
	var r := _screen()
	var a := Vector2(_rng.randf_range(0.0, r.size.x), _rng.randf_range(0.0, r.size.y))
	var dir := deg_to_rad(_rng.randf_range(0.0, 360.0))
	var reach := _reach(r, a, dir)
	var dist := reach * _rng.randf_range(0.35, 1.0) * DIST_FACTOR
	var b := a + Vector2(cos(dir), sin(dir)) * dist
	var s := _rng.randf_range(SIZE_MIN, SIZE_MAX)
	var perp := Vector2(-sin(dir), cos(dir))
	var bend := _rng.randf_range(-0.22, 0.22) * dist
	var life := _rng.randf_range(LIFE_MIN, LIFE_MAX)
	p["a"] = a
	p["b"] = b
	p["dir"] = dir
	p["size"] = s
	p["bend"] = bend
	p["perp"] = perp
	p["life"] = life
	p["age"] = 0.0
	(p["node"] as TextureRect).size = Vector2(s, s)

func _reach(r: Rect2, a: Vector2, dir: float) -> float:
	var d := Vector2(cos(dir), sin(dir))
	var t := INF
	if d.x > 0.0001:
		t = minf(t, (r.end.x - a.x) / d.x)
	elif d.x < -0.0001:
		t = minf(t, (r.position.x - a.x) / d.x)
	if d.y > 0.0001:
		t = minf(t, (r.end.y - a.y) / d.y)
	elif d.y < -0.0001:
		t = minf(t, (r.position.y - a.y) / d.y)
	if t == INF or t < 0.0:
		return 0.0
	return t

static func _smooth(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)

static func _ease_in_out(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _apply(p: Dictionary) -> void:
	var node := p["node"] as TextureRect
	var u := clampf(float(p["age"]) / maxf(float(p["life"]), 0.001), 0.0, 1.0)
	var a := float(u) / FADE_IN
	var b := (1.0 - float(u)) / FADE_OUT
	var alpha := _smooth(a) * _smooth(b)
	var move := _ease_in_out(u)
	var pos := (p["a"] as Vector2).lerp(p["b"] as Vector2, move) \
		+ (p["perp"] as Vector2) * sin(PI * move) * float(p["bend"])
	var s := float(p["size"])
	node.size = Vector2(s, s)
	node.position = pos - Vector2(s, s) * 0.5
	node.modulate = Color(1.0, 1.0, 1.0, alpha)
