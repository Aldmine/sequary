extends Node2D

const SRC := {
	"tap": preload("res://assets/images/notes/t.png"),
	"drag": preload("res://assets/images/notes/d.png"),
	"flick": preload("res://assets/images/notes/f.png"),
}
const SRC_MULTI := {
	"tap": preload("res://assets/images/notes/t_multi.png"),
	"drag": preload("res://assets/images/notes/d_multi.png"),
	"flick": preload("res://assets/images/notes/f_multi.png"),
}

static var _cache := {}

var _sprite: Sprite2D = null
var _warned := {}

func _ready() -> void:
	_collect()

func _collect() -> void:
	if _sprite != null and is_instance_valid(_sprite):
		return
	_sprite = get_node_or_null("Sprite") as Sprite2D
	if _sprite == null:
		for c in get_children():
			if c is Sprite2D:
				_sprite = c
				break


static func _fit(type: String, multi: bool) -> Dictionary:
	var key := "%s|%s" % [type, multi]
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = (SRC_MULTI if multi else SRC).get(type)
	var out := {}
	if tex != null:
		out = {"tex": tex, "scale": 1.0}
	_cache[key] = out
	return out

func setup(spec: NoteSpec) -> void:
	_collect()
	if _sprite == null:
		return
	var multi := spec.multi and bool(Sequary.settings.get("multi_highlight", true))
	var fit := _fit(spec.type, multi)
	if fit.is_empty():
		if not _warned.has(spec.type):
			_warned[spec.type] = true
			push_warning("NoteVisual 缺少 %s 的贴图" % spec.type)
		return
	_sprite.texture = fit["tex"]
	var s := float(fit["scale"])
	_sprite.scale = Vector2(s, s)

func update_visual(_progress: float, color: Color, _direction: Vector2) -> void:
	if _sprite != null:
		_sprite.modulate = color

func on_retire() -> void:
	pass
