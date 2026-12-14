extends Control

@onready var title_label: Label = $Box/Title
@onready var grade_label: Label = $Box/GradeLabel
@onready var score_label: Label = $Box/ScoreLabel
@onready var acc_label: Label = $Box/AccLabel
@onready var combo_label: Label = $Box/ComboLabel
@onready var counts_label: Label = $Box/CountsLabel

func _ready() -> void:
	$Box/Buttons/RetryButton.pressed.connect(_on_retry)
	$Box/Buttons/SelectButton.pressed.connect(_on_select)
	$Box/Buttons/MenuButton.pressed.connect(_on_menu)

	var r: Dictionary = Sequary.last_result
	if r.is_empty():
		title_label.text = "结算（无数据）"
		grade_label.text = "-"
		score_label.text = "0"
		acc_label.text = "准确率 --"
		combo_label.text = "最高连击 -"
		counts_label.text = ""
		return

	var tag := "（观赏模式）" if bool(r.get("autoplay", false)) else ""
	title_label.text = "%s  [%s]%s" % [str(r.get("name", "")), str(r.get("difficulty", "")), tag]
	grade_label.text = str(r.get("rating", "-"))
	score_label.text = Judgment.format_score(int(r.get("score", 0)))
	acc_label.text = "准确率 %.2f%%" % (float(r.get("accuracy", 0.0)) * 100.0)
	combo_label.text = "最高连击 %d / %d" % [int(r.get("max_combo", 0)), int(r.get("total_notes", 0))]
	counts_label.text = "Perfect %d    NBad %d    Miss %d" % [
		int(r.get("perfect", 0)),
		int(r.get("nbad", 0)),
		int(r.get("miss", 0)),
	]

func _on_retry() -> void:
	if Sequary.selected_chart_path == "":
		Fade.change_scene("res://scenes/song_select.tscn")
		return
	Sequary.autoplay_mode = bool(Sequary.last_result.get("autoplay", false))
	Fade.change_scene("res://scenes/game.tscn")

func _on_select() -> void:
	Fade.change_scene("res://scenes/song_select.tscn")

func _on_menu() -> void:
	Fade.change_scene("res://scenes/main_menu.tscn")
