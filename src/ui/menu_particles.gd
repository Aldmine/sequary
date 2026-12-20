extends Control

const SIZE_MIN := 48.0
const SIZE_MAX := 180.0
const LIFE_MIN := 2.0
const LIFE_MAX := 4.0
const FADE_IN := 0.25
const FADE_OUT := 0.35
const DIST_FACTOR := 0.25

const BLUR_SHADER := preload("res://resources/shaders/menu_blur.gdshader")
const BLUR_SEP_SHADER := preload("res://resources/shaders/menu_blur_sep.gdshader")

signal baked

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
var _baked := false
var bake_sigma := 0.0
var bake_max_radius := 0
var _bake_stage := 0
var _bake_jobs: Array[Dictionary] = []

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
	if DisplayServer.get_name() != "headless":
		_bake_begin()

func is_baked() -> bool:
	return _baked

func _bake_begin() -> void:
	var rids := BLUR_SHADER.get_rid()
	var sigma := float(RenderingServer.shader_get_parameter_default(rids, "sigma"))
	var max_radius := int(RenderingServer.shader_get_parameter_default(rids, "max_radius"))
	if sigma <= 0.0 or max_radius <= 0:
		return
	bake_sigma = sigma
	bake_max_radius = max_radius
	_bake_jobs.clear()
	for spec in SOURCES:
		var region: Rect2 = spec["region"]
		var sz := Vector2i(region.size)
		var atlas := AtlasTexture.new()
		atlas.atlas = spec["tex"]
		atlas.region = region
		var mid := SubViewport.new()
		mid.disable_3d = true
		mid.transparent_bg = true
		mid.size = sz
		mid.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		mid.render_target_update_mode = SubViewport.UPDATE_ONCE
		mid.add_child(_bake_rect(atlas, sz, Vector2(1.0, 0.0), sigma, max_radius))
		add_child(mid)
		_bake_jobs.append({"kind": str(spec["tex"].resource_path), "mid": mid, "size": sz})
	_bake_stage = 1

func _bake_step() -> void:
	if _bake_stage == 1:
		for job in _bake_jobs:
			var mid: SubViewport = job["mid"]
			var sz: Vector2i = job["size"]
			var out := SubViewport.new()
			out.disable_3d = true
			out.transparent_bg = true
			out.size = sz
			out.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
			out.render_target_update_mode = SubViewport.UPDATE_ONCE
			out.add_child(_bake_rect(mid.get_texture(), sz, Vector2(0.0, 1.0), bake_sigma, bake_max_radius))
			add_child(out)
			job["out"] = out
		_bake_stage = 2
		return
	for job in _bake_jobs:
		var out: SubViewport = job["out"]
		var mid: SubViewport = job["mid"]
		var img := out.get_texture().get_image()
		out.queue_free()
		mid.queue_free()
		if img == null:
			continue
		img.convert(Image.FORMAT_RGBA8)
		var bt := ImageTexture.create_from_image(img)
		var kind := str(job["kind"])
		for p in particles:
			if str(p["kind"]) == kind:
				var node := p["node"] as TextureRect
				node.texture = bt
				node.material = null
	_bake_jobs.clear()
	_bake_stage = 0
	_baked = true
	baked.emit()

func _bake_rect(tex: Texture2D, sz: Vector2i, dir: Vector2, sigma: float, max_radius: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size = Vector2(sz)
	var m := ShaderMaterial.new()
	m.shader = BLUR_SEP_SHADER
	m.set_shader_parameter("direction", dir)
	m.set_shader_parameter("sigma", sigma)
	m.set_shader_parameter("max_radius", max_radius)
	rect.material = m
	return rect

func _process(delta: float) -> void:
	advance(delta)
	if _bake_stage > 0:
		_bake_step()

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
