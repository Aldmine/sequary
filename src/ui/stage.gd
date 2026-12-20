extends Control

const MAIN_SCENE := "res://scenes/main_menu.tscn"
const GROUP := "stage"

var current_scene: Node = null
var _scene_path := ""

@onready var _host: SubViewportContainer = $Host
@onready var _viewport: SubViewport = $Host/Viewport

func _ready() -> void:
	add_to_group(GROUP)
	_viewport.size_2d_override_stretch = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_viewport().size_changed.connect(_sync_logical)
	_host.resized.connect(_sync_logical)
	Sequary.display_changed.connect(_apply_display)
	_apply_display()
	change_scene(MAIN_SCENE)

func _apply_display() -> void:
	_host.stretch_shrink = clampi(int(Sequary.settings["render_scale"]), 1, 4)
	var nearest := str(Sequary.settings["texture_filter"]) == "nearest"
	_host.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if nearest else CanvasItem.TEXTURE_FILTER_LINEAR
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST \
		if nearest else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_sync_logical()

func _sync_logical() -> void:
	if _viewport == null or _host == null:
		return
	var vis := get_viewport_rect().size
	var logical := Vector2i(roundi(vis.x), roundi(vis.y))
	if logical.x <= 0 or logical.y <= 0:
		return
	_viewport.size_2d_override = logical

func change_scene(path: String) -> void:
	if current_scene != null and is_instance_valid(current_scene):
		if current_scene.get_parent() == _viewport:
			_viewport.remove_child(current_scene)
		current_scene.free()
		current_scene = null
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("Stage 无法加载场景：%s" % path)
		return
	_scene_path = path
	_sync_logical()
	current_scene = packed.instantiate()
	_viewport.add_child(current_scene)

func reload_scene() -> void:
	if _scene_path != "":
		change_scene(_scene_path)

func current_scene_path() -> String:
	return _scene_path
