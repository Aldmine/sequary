extends CanvasLayer

@onready var _score: Label = get_node_or_null("HUD/Score") as Label
@onready var _combo: Label = get_node_or_null("HUD/ComboCount") as Label
@onready var _accuracy: Label = get_node_or_null("HUD/Accuracy") as Label
@onready var _chart_name: Label = get_node_or_null("HUD/ChartName") as Label
@onready var _difficulty: Label = get_node_or_null("HUD/DifficultyLevel") as Label
@onready var _pause_ring: Control = get_node_or_null("HUD/PauseRing") as Control

var _player: Node = null
var _meta_shown := false
var _last_score := -1
var _last_combo := -1
var _last_acc := -1.0

func setup(player: Node) -> void:
	_player = player

func update_state(score: int, combo: int, accuracy: float, progress: float) -> void:
	if _score != null and score != _last_score:
		_last_score = score
		_score.text = "%07d" % score
	if _combo != null and combo != _last_combo:
		_last_combo = combo
		_combo.text = "%d combo" % combo
	if _accuracy != null and accuracy != _last_acc:
		_last_acc = accuracy
		_accuracy.text = "%.2f%%" % (accuracy * 100.0)
	if _pause_ring != null and _pause_ring.has_method("set_progress"):
		_pause_ring.call("set_progress", progress)
	if not _meta_shown:
		_fill_meta()

func _fill_meta() -> void:
	if _player == null:
		return
	var chart: Chart = _player.get("chart") as Chart
	if chart == null:
		return
	if _chart_name != null:
		_chart_name.text = chart.name
	if _difficulty != null:
		_difficulty.text = chart.difficulty
	_meta_shown = true
