class_name IllustrationView
extends Sprite2D

const SHADER_CODE := """
shader_type canvas_item;
uniform float aspect = 1.7777778;
uniform float feather = 0.03;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 d = vec2(min(UV.x, 1.0 - UV.x) * aspect, min(UV.y, 1.0 - UV.y));
	float dist = min(d.x, d.y);
	float a = smoothstep(0.0, max(feather, 0.001), dist);
	COLOR = vec4(tex.rgb, tex.a * a);
}
"""

const CHART_SIZE := Vector2(1280, 720)

var _mat: ShaderMaterial = null
var _cam: Camera2D = null

@export_range(0.0, 0.5, 0.001) var feather: float = 0.03

func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	set_process(true)
	_layout()

func bind_camera(cam: Camera2D) -> void:
	_cam = cam

func setup(tex: Texture2D) -> void:
	_ensure_material()
	texture = tex
	visible = tex != null
	if tex != null:
		_mat.set_shader_parameter("aspect", float(tex.get_width()) / maxf(1.0, float(tex.get_height())))
	_layout()

func _process(_delta: float) -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	position = get_viewport_rect().size * 0.5 - _cam.offset

func _layout() -> void:
	if not is_inside_tree():
		return
	if texture != null:
		scale = CHART_SIZE / Vector2(texture.get_width(), texture.get_height())

func _ensure_material() -> void:
	if _mat != null:
		return
	var sh := Shader.new()
	sh.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("feather", feather)
	material = _mat
