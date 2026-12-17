extends Control

@onready var bg_value: SpinBox = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/BGAlphaRow/BgAlphaValue
@onready var vol_value: SpinBox = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/VolumeRow/VolValue
@onready var hall_vol_value: SpinBox = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/HallVolumeRow/HallVolValue
@onready var ui_vol_value: SpinBox = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/UiVolumeRow/UiVolValue
@onready var chart_vol_value: SpinBox = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/ChartVolumeRow/ChartVolValue
@onready var hit_sfx_value: SpinBox = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/HitSfxRow/HitSfxValue
@onready var offset_value: SpinBox = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/OffsetRow/OffsetValue
@onready var fps_toggle: Button = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/FrameRateRow/UnlimitedToggle
@onready var fps_value: SpinBox = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/FrameRateRow/FPSValue
@onready var multi_toggle: Button = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/MultiRow/MultiToggle
@onready var calibrate_button: Button = $MarginContainer/HBoxContainer/Left/ScrollContainer/Center/OffsetRow/CalibrateButton
@onready var calibrate_panel: Control = $MarginContainer/HBoxContainer/OffsetCalibratePanel

const BG_PCT_MIN := 40.0
const BG_PCT_MAX := 100.0
const VOL_PCT_MIN := 0.0
const VOL_PCT_MAX := 100.0
const OFFSET_MIN := -500.0
const OFFSET_MAX := 500.0
const FPS_MIN := 20.0
const FPS_MAX := 120.0

func _ready() -> void:
	$MarginContainer/HBoxContainer/Left/BackButton.pressed.connect(_on_back)
	calibrate_button.pressed.connect(_on_calibrate)

	_setup(bg_value, BG_PCT_MIN, BG_PCT_MAX, 1.0,
		roundf(float(Sequary.settings["bgboard_alpha"]) * 100.0))
	bg_value.value_changed.connect(_on_bg_changed)

	_setup(vol_value, VOL_PCT_MIN, VOL_PCT_MAX, 1.0,
		roundf(float(Sequary.settings["master_volume"]) * 100.0))
	vol_value.value_changed.connect(_on_vol_changed)

	_setup(hall_vol_value, VOL_PCT_MIN, VOL_PCT_MAX, 1.0,
		roundf(float(Sequary.settings["hall_music_volume"]) * 100.0))
	hall_vol_value.value_changed.connect(func(value: float):
		Sequary.set_hall_music_volume(clampf(value / 100.0, 0.0, 1.0)))

	_setup(ui_vol_value, VOL_PCT_MIN, VOL_PCT_MAX, 1.0,
		roundf(float(Sequary.settings["ui_volume"]) * 100.0))
	ui_vol_value.value_changed.connect(func(value: float):
		Sequary.set_ui_volume(clampf(value / 100.0, 0.0, 1.0)))

	_setup(chart_vol_value, VOL_PCT_MIN, VOL_PCT_MAX, 1.0,
		roundf(float(Sequary.settings["chart_music_volume"]) * 100.0))
	chart_vol_value.value_changed.connect(func(value: float):
		Sequary.set_chart_music_volume(clampf(value / 100.0, 0.0, 1.0)))

	_setup(hit_sfx_value, VOL_PCT_MIN, VOL_PCT_MAX, 1.0,
		roundf(float(Sequary.settings["hit_sfx_volume"]) * 100.0))
	hit_sfx_value.value_changed.connect(func(value: float):
		Sequary.set_hit_sfx_volume(clampf(value / 100.0, 0.0, 1.0)))

	_setup(offset_value, OFFSET_MIN, OFFSET_MAX, 1.0,
		float(Sequary.settings["chart_offset_ms"]))
	offset_value.value_changed.connect(_on_offset_changed)

	_setup(fps_value, FPS_MIN, FPS_MAX, 1.0, float(Sequary.settings["max_fps"]))
	fps_value.value_changed.connect(_on_fps_changed)
	fps_toggle.button_pressed = bool(Sequary.settings["fps_unlimited"])
	fps_toggle.toggled.connect(_on_unlimited_toggled)
	_sync_fps_row()

	multi_toggle.button_pressed = bool(Sequary.settings["multi_highlight"])
	multi_toggle.toggled.connect(_on_multi_toggled)

func _setup(sb: SpinBox, lo: float, hi: float, st: float, v: float) -> void:
	sb.min_value = lo
	sb.max_value = hi
	sb.step = st
	sb.rounded = true
	sb.value = clampf(v, lo, hi)

func _on_bg_changed(value: float) -> void:
	Sequary.set_bgboard_alpha(clampf(value / 100.0, BG_PCT_MIN / 100.0, BG_PCT_MAX / 100.0))

func _on_vol_changed(value: float) -> void:
	Sequary.set_master_volume(clampf(value / 100.0, 0.0, 1.0))

func _on_offset_changed(value: float) -> void:
	Sequary.set_chart_offset_ms(int(round(value)))

func _on_fps_changed(value: float) -> void:
	if fps_toggle.button_pressed:
		_sync_fps_row()
		return
	Sequary.set_max_fps(int(round(value)))

func _on_unlimited_toggled(on: bool) -> void:
	Sequary.set_fps_unlimited(on)
	_sync_fps_row()

func _on_multi_toggled(on: bool) -> void:
	Sequary.set_multi_highlight(on)

func _on_calibrate() -> void:
	if not calibrate_panel.has_method("median_offset"):
		return
	if not calibrate_panel.has_judgements():
		return
	offset_value.value = float(calibrate_panel.median_offset())

func _sync_fps_row() -> void:
	var unlimited := fps_toggle.button_pressed
	fps_value.editable = not unlimited
	fps_value.modulate = Color(1.0, 1.0, 1.0, 0.45) if unlimited else Color.WHITE
	if unlimited:
		fps_value.set_value_no_signal(float(Sequary.settings["max_fps"]))

func _on_back() -> void:
	for sb in [bg_value, vol_value, hall_vol_value, ui_vol_value, chart_vol_value, hit_sfx_value, offset_value, fps_value]:
		(sb as SpinBox).apply()
	Fade.change_scene("res://scenes/main_menu.tscn")
