extends Control

const FIT_PAD := 16.0
const TITLE_GAP := 10.0

var _btns: Array[MenuBtn] = []
var _span: Array[Vector4] = []

func _ready() -> void:
	get_viewport().msaa_2d = Viewport.MSAA_4X
	for c in $NewLayer.get_children():
		if c is MenuBtn:
			var b := c as MenuBtn
			if b.action == "start":
				b.ui_sfx_player = UiSfxPlayer
			else:
				b.ui_sfx_player = UiSfxPlayer.get_node("Others")
			_btns.append(b)
			_span.append(b.span())
			b.picked.connect(_on_pick)
	get_viewport().size_changed.connect(_fit)
	_fit()

func _exit_tree() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.msaa_2d = Viewport.MSAA_DISABLED

func _fit() -> void:
	if _btns.is_empty():
		return
	var vp := get_viewport_rect().size
	var sh := MenuBtn.SHIFT_PX
	var top := FIT_PAD
	var title := get_node_or_null("NewLayer/Title") as Control
	if title != null and title.visible:
		top = maxf(top, title.position.y + title.size.y + TITLE_GAP)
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
		_btns[i].fit_center = centers[i] + off

func _on_pick(action: String) -> void:
	match action:
		"start":
			Fade.change_scene("res://scenes/song_select.tscn")
		"settings":
			Fade.change_scene("res://scenes/settings.tscn")
		"quit":
			Fade.quit_game()
