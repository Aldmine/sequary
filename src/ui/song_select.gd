extends Control

const MISSING_HINT := "谱面包文件已丢失或无法读取，请选择对列表中该谱面条目的操作。"
const PREVIEW_MS := 15000.0
const PREVIEW_FADE_IN := 1.0

var _charts: Array = []
var _preview: AudioStreamPlayer
var _preview_path := ""
var _preview_tween: Tween

@onready var list: ItemList = $Margin/VBox/Body/ChartList
@onready var detail_title: Label = $Margin/VBox/Body/Detail/DetailTitle
@onready var detail_info: Label = $Margin/VBox/Body/Detail/DetailInfo
@onready var start_button: Button = $Margin/VBox/Body/Detail/StartButton
@onready var practice_button: Button = $Margin/VBox/Body/Detail/PracticeButton
@onready var autoplay_button: Button = $Margin/VBox/Body/Detail/AutoplayButton
@onready var load_button: Button = $Margin/VBox/TopBar/LoadButton
@onready var delete_button: Button = $Margin/VBox/TopBar/DeleteButton

func _ready() -> void:
	_preview = AudioStreamPlayer.new()
	_preview.name = "Preview"
	add_child(_preview)
	start_button.disabled = true
	practice_button.disabled = true
	autoplay_button.disabled = true
	delete_button.disabled = true
	start_button.pressed.connect(_on_start)
	practice_button.pressed.connect(_on_practice)
	autoplay_button.pressed.connect(_on_autoplay)
	load_button.pressed.connect(_on_load)
	delete_button.pressed.connect(_on_delete)
	$Margin/VBox/Body/Detail/BackButton.pressed.connect(_on_back)
	list.item_selected.connect(_on_select)
	list.item_activated.connect(func(_index: int): _on_start())
	_reload()


func _reload(keep_path := "") -> void:
	var keep := keep_path
	if keep == "":
		var sel := list.get_selected_items()
		if not sel.is_empty() and int(sel[0]) < _charts.size():
			keep = str(_charts[int(sel[0])]["path"])

	list.clear()
	_charts = Sequary.list_charts()
	for c in _charts:
		var diff := str(c["difficulty"])
		if int(c["level"]) > 0:
			diff += " Lv.%d" % int(c["level"])
		list.add_item("%s  [%s]" % [str(c["name"]), diff] if diff != "" else str(c["name"]))

	if _charts.is_empty():
		detail_title.text = ""
		detail_info.text = ""
		start_button.disabled = true
		practice_button.disabled = true
		autoplay_button.disabled = true
		delete_button.disabled = true
		_stop_preview()
		return

	var index := 0
	if keep != "":
		for i in _charts.size():
			if str(_charts[i]["path"]) == keep:
				index = i
				break
	list.select(index)
	_on_select(index)

func _on_select(index: int) -> void:
	if index < 0 or index >= _charts.size():
		return
	var c: Dictionary = _charts[index]
	detail_title.text = str(c["name"])
	detail_info.text = "曲师：%s\n谱师：%s\n难度：%s\n等级：%d\n音符数：%d\n\n%s" % [
		str(c["composer"]),
		str(c["charter"]),
		str(c["difficulty"]),
		int(c["level"]),
		int(c["notes"]),
		str(c["path"]),
	]
	start_button.disabled = false
	practice_button.disabled = false
	autoplay_button.disabled = false
	delete_button.disabled = bool(c["builtin"])
	_play_preview(str(c["path"]))

func _stop_preview() -> void:
	_preview_path = ""
	if _preview_tween != null and _preview_tween.is_valid():
		_preview_tween.kill()
	if _preview == null:
		return
	_preview.stop()
	_preview.stream = null

func _play_preview(path: String) -> void:
	if path != "" and path == _preview_path and _preview.playing:
		return
	_preview_path = path
	if _preview_tween != null and _preview_tween.is_valid():
		_preview_tween.kill()
	_preview.stop()
	_preview.stream = null
	if path == "" or not FileAccess.file_exists(path):
		return
	var st := ChartPackage.preview_audio(path)
	if st == null:
		return
	_preview.stream = st
	_start_preview_fade()

func _start_preview_fade() -> void:
	if _preview_tween != null and _preview_tween.is_valid():
		_preview_tween.kill()
	_preview.volume_linear = 0.0
	_preview.play(0.0)
	var target := Sequary.hall_music_linear()
	if target <= 0.0001:
		return
	_preview_tween = create_tween()
	_preview_tween.tween_property(_preview, "volume_linear", target, PREVIEW_FADE_IN)

func _process(_delta: float) -> void:
	if _preview == null or not _preview.playing or _preview.stream == null:
		return
	var limit := minf(PREVIEW_MS / 1000.0, _preview.stream.get_length())
	if limit > 0.0 and _preview.get_playback_position() >= limit:
		_start_preview_fade()

func _selected() -> Dictionary:
	var sel := list.get_selected_items()
	if sel.is_empty():
		return {}
	var index := int(sel[0])
	if index < 0 or index >= _charts.size():
		return {}
	return _charts[index]


func _on_load() -> void:
	_pick_zip()

func _pick_zip() -> void:
	if OS.get_name() == "Android":
		_pick_zip_android()
		return
	var picker: Control = load("res://scenes/file_picker.tscn").instantiate()
	add_child(picker)
	picker.canceled.connect(func(): picker.queue_free())
	picker.open(_pick_dir(), func(path: String): _on_zip_picked(path))


func _pick_zip_android() -> void:
	var fd := FileDialog.new()
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.use_native_dialog = true
	fd.add_filter("*.zip", "谱面包 (*.zip)")
	fd.title = "选择谱面包"
	fd.current_dir = _pick_dir()
	add_child(fd)
	fd.file_selected.connect(func(path: String):
		_on_zip_picked(path))
	fd.canceled.connect(func(): fd.queue_free())
	fd.popup_centered()

func _pick_dir() -> String:
	for i in range(_charts.size() - 1, -1, -1):
		var p := str(_charts[i]["path"])
		if bool(_charts[i]["builtin"]) or p.begins_with("user://"):
			continue
		return p.get_base_dir()
	return OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)

func _on_zip_picked(path: String) -> void:
	var res := Sequary.import_chart(path)
	if not bool(res["ok"]):
		ModalBox.open(self, "无法导入", str(res["error"]), ["好的"])
		return
	_reload(str(res["path"]))


func _on_delete() -> void:
	var c := _selected()
	if c.is_empty() or bool(c["builtin"]):
		return
	Sequary.remove_external_chart(str(c["path"]))
	_reload()


func _on_start() -> void:
	_launch(false)

func _on_practice() -> void:
	_launch(true, false)

func _on_autoplay() -> void:
	_launch(false, true)

func _launch(practice: bool, autoplay := false) -> void:
	var c := _selected()
	if c.is_empty():
		return
	var path := str(c["path"])
	if bool(c["missing"]) or not FileAccess.file_exists(path):
		_show_missing(path)
		return
	Sequary.selected_chart_path = path
	Sequary.practice_mode = practice
	Sequary.autoplay_mode = autoplay
	Fade.change_scene("res://scenes/game.tscn")

func _show_missing(path: String) -> void:
	var m := ModalBox.open(self, "未找到谱面",
		"%s\n\n%s" % [MISSING_HINT, path], ["移除", "保留"])
	m.closed.connect(func(value: String, _checked: bool):
		if value != "移除":
			return
		Sequary.remove_external_chart(path)
		_reload())

func _on_back() -> void:
	Fade.change_scene("res://scenes/main_menu.tscn")
