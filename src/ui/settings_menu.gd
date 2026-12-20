extends Control

const CENTER_GAME := "HBoxContainer/Left/Tabs/Game/MarginContainer/Center/"
const CENTER_AUDIO := "HBoxContainer/Left/Tabs/Audio/MarginContainer/Center/"
const CENTER_RENDER := "HBoxContainer/Left/Tabs/Rendering/MarginContainer/Center/"

@onready var tabs: TabContainer = $HBoxContainer/Left/Tabs
@onready var back_button: Button = $HBoxContainer/Left/BackButton
@onready var bg_value: SpinBox = get_node(CENTER_GAME + "BGAlphaRow/BgAlphaValue")
@onready var vol_value: SpinBox = get_node(CENTER_AUDIO + "VolumeRow/VolValue")
@onready var hall_vol_value: SpinBox = get_node(CENTER_AUDIO + "HallVolumeRow/HallVolValue")
@onready var ui_vol_value: SpinBox = get_node(CENTER_AUDIO + "UiVolumeRow/UiVolValue")
@onready var chart_vol_value: SpinBox = get_node(CENTER_AUDIO + "ChartVolumeRow/ChartVolValue")
@onready var hit_sfx_value: SpinBox = get_node(CENTER_AUDIO + "HitSfxRow/HitSfxValue")
@onready var offset_value: SpinBox = get_node(CENTER_GAME + "OffsetRow/OffsetValue")
@onready var fps_toggle: Button = get_node(CENTER_RENDER + "FrameRateRow/UnlimitedToggle")
@onready var fps_value: SpinBox = get_node(CENTER_RENDER + "FrameRateRow/FPSValue")
@onready var multi_toggle: Button = get_node(CENTER_GAME + "MultiRow/MultiToggle")
@onready var calibrate_button: Button = get_node(CENTER_GAME + "OffsetRow/CalibrateButton")
@onready var render_res_option: OptionButton = get_node(CENTER_RENDER + "RenderResolutionRow/RenderResolutionOption")
@onready var texture_filter_option: OptionButton = get_node(CENTER_RENDER + "TextureFilterRow/TextureFilterOption")
@onready var vsync_toggle: Button = get_node(CENTER_RENDER + "VsyncRow/VsyncToggle")
@onready var renderer_option: OptionButton = get_node(CENTER_RENDER + "RendererRow/RendererOption")
@onready var calibrate_panel: Control = $HBoxContainer/OffsetCalibratePanel

const BG_PCT_MIN := 40.0
const BG_PCT_MAX := 100.0
const VOL_PCT_MIN := 0.0
const VOL_PCT_MAX := 100.0
const OFFSET_MIN := -500.0
const OFFSET_MAX := 500.0
const FPS_MIN := 20.0
const FPS_MAX := 120.0

var _orig_renderer := "opengl"

func _ready() -> void:
	_orig_renderer = str(Sequary.settings["renderer"])
	tabs.drag_to_rearrange_enabled = false
	tabs.clip_tabs = false
	back_button.pressed.connect(_on_back)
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

	render_res_option.selected = clampi(int(Sequary.settings["render_scale"]) - 1, 0, 3)
	render_res_option.item_selected.connect(_on_render_res_selected)

	texture_filter_option.selected = 1 if str(Sequary.settings["texture_filter"]) == "nearest" else 0
	texture_filter_option.item_selected.connect(_on_texture_filter_selected)

	vsync_toggle.button_pressed = bool(Sequary.settings["vsync"])
	vsync_toggle.toggled.connect(_on_vsync_toggled)

	renderer_option.selected = 1 if str(Sequary.settings["renderer"]) == "vulkan" else 0
	renderer_option.set_item_disabled(1, not Sequary.vulkan_allowed())
	renderer_option.item_selected.connect(_on_renderer_selected)
	_sync_back_button()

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

func _on_render_res_selected(index: int) -> void:
	Sequary.set_render_scale(index + 1)

func _on_texture_filter_selected(index: int) -> void:
	Sequary.set_texture_filter("nearest" if index == 1 else "linear")

func _on_vsync_toggled(on: bool) -> void:
	Sequary.set_vsync(on)

func _on_renderer_selected(index: int) -> void:
	var mode := "vulkan" if index == 1 else "opengl"
	if mode == "vulkan" and not Sequary.vulkan_allowed():
		renderer_option.selected = 1 if str(Sequary.settings["renderer"]) == "vulkan" else 0
		return
	Sequary.set_renderer(mode)
	_sync_back_button()

func _sync_back_button() -> void:
	back_button.text = "重启" if str(Sequary.settings["renderer"]) != _orig_renderer else "返回"

func _needs_restart() -> bool:
	return str(Sequary.settings["renderer"]) != _orig_renderer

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

func _apply_spinboxes() -> void:
	for sb in [bg_value, vol_value, hall_vol_value, ui_vol_value, chart_vol_value, hit_sfx_value, offset_value, fps_value]:
		(sb as SpinBox).apply()

func _on_back() -> void:
	_apply_spinboxes()
	if _needs_restart():
		OS.set_restart_on_exit(true)
		Fade.quit_game()
		return
	Fade.change_scene("res://scenes/main_menu.tscn")
