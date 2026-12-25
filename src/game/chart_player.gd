extends Node2D

const HIT_SFX := {
	NoteSpec.TYPE_TAP: preload("res://assets/audio/click_0.ogg"),
	NoteSpec.TYPE_DRAG: preload("res://assets/audio/click_1.ogg"),
	NoteSpec.TYPE_FLICK: preload("res://assets/audio/click_2.ogg"),
}
const HIT_SFX_VOICES := 6
const DISPLAY_SLEW := 0.05
const DISPLAY_KP := 0.0025
const DISPLAY_KI := 0.00005
const DISPLAY_SNAP_MS := 40.0

enum State { READY, PLAYING, PAUSED, FINISHED, ERROR }

@onready var world: Node2D = $World
@onready var illustration = $IllustrationLayer/Illustration
@onready var bgboard = $World/BgBoard
@onready var blocks_root: Node2D = $World/Blocks
@onready var notes_root: Node2D = $World/Notes
@onready var annotations_root: Node2D = $World/Annotations
@onready var camera = $World/Camera
@onready var hud = $HUD
@onready var pause_layer = $PauseLayer

const FX_COLORS := {
	Judgment.Grade.PERFECT: Color("#b06cff"),
	Judgment.Grade.NBAD: Color("#4ade80"),
}

@export var note_visual_scene: PackedScene

var audio := AudioStreamPlayer.new()
var _hit_players: Array[AudioStreamPlayer] = []
var _hit_cursor := 0
var chart: Chart = null
var package: ChartPackage = null
var state: int = State.READY
var time_ms: float = 0.0
var display_ms: float = 0.0

var pending: Array = []
var active: Array = []
var block_views: Array = []
var pointers: Dictionary = {}
var _touches: Dictionary = {}
var _multi_used: Dictionary = {}
var annotation_views: Array = []

var total_notes := 0
var judged_count := 0
var grade_counts := [0, 0, 0]
var precision_sum := 0.0
var combo := 0
var max_combo := 0
var score := 0

var _use_internal_clock := false
var _clock_ms := 0.0
var _disp_i := 0.0
var _awaiting_song := false
var _autotest := false
var _autoinput := false
var autoplay := false

var practice := false
var practice_from_ms := 0.0
var practice_to_ms := 0.0
var practice_speed := 1.0
var auto_pause_miss := false
var auto_pause_nbad := false
var _auto_pause_at := -1.0
var _seeking := false
var _judge_times := PackedFloat64Array()
var _win: Window = null

func _lock_letterbox() -> void:
	_win = get_window()
	if _win != null:
		_win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP

func _exit_tree() -> void:
	if _win != null and is_instance_valid(_win):
		_win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	_win = null

func _ready() -> void:
	audio.name = "Music"
	audio.volume_db = Sequary.chart_music_db()
	add_child(audio)
	audio.finished.connect(_on_audio_finished)

	var music := get_tree().root.get_node_or_null("MenuMusic")
	if music != null:
		music.call("set_paused", true)

	for i in HIT_SFX_VOICES:
		var p := AudioStreamPlayer.new()
		p.name = "HitSfx%d" % i
		p.volume_db = Sequary.hit_sfx_db()
		add_child(p)
		_hit_players.append(p)

	_autotest = "--autotest" in OS.get_cmdline_args() or "--autotest" in OS.get_cmdline_user_args()
	_autoinput = "--autoinput" in OS.get_cmdline_args() or "--autoinput" in OS.get_cmdline_user_args()
	if hud.has_method("setup"):
		hud.call("setup", self)

	var path := ""
	if (_autotest or _autoinput) and Sequary.selected_chart_path == "":
		path = "res://charts/demo.zip"
	else:
		path = Sequary.selected_chart_path
	if path == "":
		_show_error("未选择谱面，请返回选曲界面。")
		return

	var res := ChartPackage.open(path)
	if not bool(res["ok"]):
		_show_error("谱面加载失败：\n%s" % str(res["error"]))
		return

	package = res["package"]
	chart = package.chart
	for w in package.warnings:
		push_warning(str(w))
	practice = Sequary.practice_mode
	Sequary.practice_mode = false
	autoplay = Sequary.autoplay_mode
	Sequary.autoplay_mode = false
	if practice:
		auto_pause_miss = bool(Sequary.settings["practice_pause_miss"])
		auto_pause_nbad = bool(Sequary.settings["practice_pause_nbad"])
	var extra := float(Sequary.settings["chart_offset_ms"])
	if extra != 0.0:
		chart.offset += extra
		chart.refresh_duration()
	_lock_letterbox()
	_build_world()
	if pause_layer.has_method("setup"):
		pause_layer.call("setup", self)
	if practice:
		_enter_practice()
	else:
		_start_playback()


func _build_world() -> void:
	illustration.setup(package.illustration)
	illustration.bind_camera(camera)

	bgboard.color = _board_color(0.0)
	bgboard.polygon = PackedVector2Array([
		Vector2(-20000, -20000), Vector2(20000, -20000),
		Vector2(20000, 20000), Vector2(-20000, 20000),
	])

	for spec in chart.blocks:
		var view := BlockView.new()
		view.setup(spec)
		blocks_root.add_child(view)
		block_views.append(view)

	for aspec in chart.annotations:
		var av := AnnotationView.new()
		annotations_root.add_child(av)
		av.setup(aspec)
		av.apply_time(0.0)
		annotation_views.append(av)

	camera.setup(chart)

	if package.audio_stream != null:
		audio.stream = package.audio_stream
	if audio.stream == null:
		_use_internal_clock = true
	if _autotest or _autoinput:
		_use_internal_clock = true

	total_notes = 0
	for n in chart.notes:
		if not n.is_demo:
			total_notes += 1
	pending = chart.notes.duplicate()
	pending.sort_custom(func(a, b): return a.spawn_ms < b.spawn_ms)

	_judge_times.clear()
	for n in chart.notes:
		if not n.is_demo:
			_judge_times.append(float(n.time_ms))
	_judge_times.sort()

func _board_color(t_ms: float) -> Color:
	var c := chart.bgboard_color_at(t_ms)
	c.a = clampf(float(Sequary.settings["bgboard_alpha"]), 0.0, 1.0)
	return c


func _enter_practice() -> void:
	practice_to_ms = _total_duration_ms()
	practice_from_ms = clampf(practice_from_ms, 0.0, practice_to_ms)
	state = State.PAUSED
	seek_ms(practice_from_ms)
	if pause_layer.has_method("show_pause"):
		pause_layer.call("show_pause")

func _start_audio_at(t: float) -> void:
	if audio.stream == null:
		return
	var song_ms := chart.to_song_ms(t)
	_awaiting_song = song_ms < 0.0
	if _awaiting_song:
		audio.stop()
		return
	audio.play(maxf(song_ms, 0.0) / 1000.0)
	audio.stream_paused = state != State.PLAYING

func seek_ms(t: float, sync_audio: bool = true) -> void:
	if chart == null:
		return
	t = clampf(t, 0.0, _total_duration_ms())
	time_ms = t
	_clock_ms = t
	display_ms = t
	_disp_i = 0.0
	_multi_used.clear()

	_seeking = true
	for v in active:
		if is_instance_valid(v):
			v.queue_free()
	active.clear()

	pending.clear()
	for n in chart.notes:
		if n.spawn_ms > t:
			pending.append(n)
	pending.sort_custom(func(a, b): return a.spawn_ms < b.spawn_ms)
	for n in chart.notes:
		if n.spawn_ms <= t and t <= n.time_ms:
			_spawn_note(n)
	for view in active:
		_update_view(view, t)
	_seeking = false

	if autoplay or _autotest:
		_sync_perfect_state(t)

	bgboard.color = _board_color(t)
	for bv in block_views:
		bv.apply_time(t)
	for av in annotation_views:
		if is_instance_valid(av):
			av.apply_time(t)
	camera.apply_time(t)

	if sync_audio:
		_start_audio_at(t)
	if hud.has_method("update_state"):
		hud.call("update_state", score, combo, _accuracy(), _progress())

func _sync_perfect_state(t: float) -> void:
	var k := _judge_times.bsearch(t, true)
	judged_count = k
	grade_counts = [k, 0, 0]
	precision_sum = 0.0
	if k > 0:
		precision_sum = Judgment.weight(Judgment.Grade.PERFECT) * float(k)
		combo = k
		max_combo = maxi(max_combo, k)
	else:
		combo = 0
	_recompute_score()

func set_practice_range(from_ms: float, to_ms: float) -> void:
	practice_from_ms = clampf(from_ms, 0.0, _total_duration_ms())
	practice_to_ms = clampf(to_ms, practice_from_ms, _total_duration_ms())

func set_practice_speed(v: float) -> void:
	practice_speed = clampf(v, 0.05, 4.0)
	if audio != null:
		audio.pitch_scale = practice_speed

func set_auto_pause(kind: String, on: bool) -> void:
	if kind == "miss":
		auto_pause_miss = on
		Sequary.settings["practice_pause_miss"] = on
	else:
		auto_pause_nbad = on
		Sequary.settings["practice_pause_nbad"] = on
	Sequary.save_settings()

func _start_playback() -> void:
	state = State.PLAYING
	_clock_ms = chart.start_ms()
	display_ms = _clock_ms
	_disp_i = 0.0
	var silent := _autotest or _autoinput
	_awaiting_song = audio.stream != null and not silent and chart.to_song_ms(_clock_ms) < 0.0
	if audio.stream != null and not silent and not _awaiting_song:
		audio.play(maxf(chart.to_song_ms(_clock_ms), 0.0) / 1000.0)


func _process(delta: float) -> void:
	if _auto_pause_at >= 0.0 and Time.get_ticks_msec() >= _auto_pause_at:
		_auto_pause_at = -1.0
		if state == State.PLAYING:
			pause_game()
	if state != State.PLAYING:
		return

	if _use_internal_clock or _awaiting_song:
		var speed := 1.0
		if _autotest:
			speed = 8.0
		elif _autoinput:
			speed = 2.0
		_clock_ms += delta * 1000.0 * speed * practice_speed
		time_ms = _clock_ms
		display_ms = time_ms
		_disp_i = 0.0
		if _awaiting_song and chart.to_song_ms(time_ms) >= 0.0:
			_awaiting_song = false
			audio.play(0.0)
	else:
		time_ms = _music_time_ms()
		if audio.playing:
			_advance_display(delta, time_ms)
		else:
			display_ms = time_ms
	var render_ms := display_ms

	while not pending.is_empty() and float(pending[0].spawn_ms) <= render_ms:
		_spawn_note(pending.pop_front())

	var i := 0
	while i < active.size():
		var view = active[i]
		if not is_instance_valid(view):
			active.remove_at(i)
			continue
		_update_view(view, render_ms, time_ms)
		if i < active.size() and active[i] == view:
			i += 1

	bgboard.color = _board_color(render_ms)
	for bv in block_views:
		bv.apply_time(render_ms)
	for av in annotation_views:
		if is_instance_valid(av):
			av.apply_time(render_ms)
	camera.apply_time(render_ms)

	if hud.has_method("update_state"):
		hud.call("update_state", score, combo, _accuracy(), _progress())

	if practice:
		if time_ms >= practice_to_ms:
			pause_game()
			seek_ms(practice_to_ms)
			return
	if time_ms >= _total_duration_ms():
		_finish()

func _music_time_ms() -> float:
	if audio.stream == null or not audio.playing:
		return time_ms
	var pos := audio.get_playback_position() \
		+ (AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()) * audio.pitch_scale
	return maxf(chart.to_chart_ms(pos * 1000.0), chart.start_ms())

func _advance_display(delta: float, audio_ms: float) -> void:
	var err := audio_ms - display_ms
	if absf(err) > DISPLAY_SNAP_MS:
		display_ms = audio_ms
		_disp_i = 0.0
		return
	_disp_i = clampf(_disp_i + err * delta * DISPLAY_KI, -DISPLAY_SLEW, DISPLAY_SLEW)
	display_ms += delta * 1000.0 * practice_speed * (1.0 + clampf(err * DISPLAY_KP + _disp_i, -DISPLAY_SLEW, DISPLAY_SLEW))

func _on_audio_finished() -> void:
	if state == State.PLAYING:
		_clock_ms = time_ms
		_use_internal_clock = true

func _total_duration_ms() -> float:
	if audio.stream != null:
		return audio.stream.get_length() * 1000.0 - chart.offset
	return chart.duration_ms

func _progress() -> float:
	return clampf(time_ms / maxf(_total_duration_ms(), 1.0), 0.0, 1.0)


func _spawn_note(spec: NoteSpec) -> void:
	var view := NoteView.new()
	view.visual_scene = note_visual_scene
	notes_root.add_child(view)
	view.setup(spec)
	var sb := spec.path.start_block(spec.spawn_ms)
	var eb := spec.path.end_block(spec.time_ms)
	spec.start_color = sb.color_at(spec.spawn_ms) if sb != null else Color.WHITE
	spec.end_color = eb.color_at(spec.time_ms) if eb != null else Color.WHITE
	active.append(view)

func _note_sample(spec: NoteSpec, t: float, fading: bool = false) -> Dictionary:
	var p_raw := spec.progress_raw(t)
	var p := clampf(p_raw, 0.0, 1.0)
	var sb: BlockSpec = null
	var eb: BlockSpec = null
	var se := 0
	var ee := 0
	if spec.path.events.is_empty():
		sb = spec.path.start_block(t)
		se = spec.path.start_edge(t)
		eb = spec.path.end_block(t)
		ee = spec.path.end_edge(t)
	else:
		var pair := spec.path.pair_at(t)
		sb = pair[0]
		se = int(pair[1])
		eb = pair[2]
		ee = int(pair[3])
	var sp := sb.points_at(t) if sb != null else PackedVector2Array()
	var ep := eb.points_at(t) if eb != null else PackedVector2Array()
	var start := BlockSpec.midpoint_of(sp, se)
	var end := BlockSpec.midpoint_of(ep, ee)
	var dir := end - start
	if dir.length() > 0.001:
		dir = dir.normalized()
	else:
		dir = Vector2.RIGHT
	var wp := start.lerp(end, p_raw if fading else p)
	return {
		"p": p,
		"pos": Vector2(wp.x, -wp.y),
		"rot": -_note_angle(BlockSpec.direction_of(sp, se), BlockSpec.direction_of(ep, ee), p),
		"edge_len": _note_edge_len(BlockSpec.length_of(sp, se), BlockSpec.length_of(ep, ee), p),
		"color": spec.color_at(p),
		"dir": dir,
		"landing": end,
	}

func _update_view(view: NoteView, t: float, jt: float = -1.0) -> void:
	var j := t if jt < 0.0 else jt
	if view.recorded_grade >= 0 and not view.fading:
		return
	var spec: NoteSpec = view.spec
	var s := _note_sample(spec, t, view.fading)
	view.position = s["pos"]
	view.rotation = s["rot"]
	view.apply_edge_len(s["edge_len"])
	view.update_visual(s["p"], s["color"], s["dir"])

	if view.fading:
		return

	if spec.is_demo:
		if j >= spec.time_ms:
			_judge(view, Judgment.Grade.PERFECT)
		return

	if (_autotest or autoplay) and j >= spec.time_ms:
		_judge(view, Judgment.Grade.PERFECT)
		return

	if _autoinput and j >= spec.time_ms and view.recorded_grade < 0:
		_auto_play_note(view, s["landing"])

	if _seeking:
		return

	match spec.type:
		"drag":
			if j < spec.time_ms:
				if spec.time_ms - j <= Judgment.PERFECT_MS:
					var zone := _hit_zone(spec, t)
					for id in pointers:
						if _in_zone(zone, pointers[id]):
							view.drag_armed = true
							return
			elif view.drag_armed:
				_judge(view, Judgment.Grade.PERFECT, spec.time_ms)
			else:
				var ad := j - spec.time_ms
				if ad <= Judgment.PERFECT_MS:
					var zone := _hit_zone(spec, t)
					for id in pointers:
						if _in_zone(zone, pointers[id]):
							_judge(view, Judgment.Grade.PERFECT, time_ms)
							return
				elif ad > Judgment.PERFECT_MS:
					_judge(view, Judgment.Grade.MISS)
		"flick":
			if view.flick_armed:
				if j >= spec.time_ms:
					_judge(view, Judgment.Grade.PERFECT, spec.time_ms)
			elif j > spec.time_ms + Judgment.NBAD_MS:
				_judge(view, Judgment.Grade.MISS)
		_:
			if j > spec.time_ms + Judgment.NBAD_MS:
				_judge(view, Judgment.Grade.MISS)

func _auto_play_note(view: NoteView, landing: Vector2) -> void:
	var pid := int(view.get_instance_id())
	match view.spec.type:
		"tap":
			_pointer_down(pid, landing)
			_pointer_up(pid)
		"drag":
			pointers[pid] = landing
		"flick":
			_pointer_move(pid, landing)
			_pointer_up(pid)

func _note_angle(d0: Vector2, d1: Vector2, p: float) -> float:
	var a0 := d0.angle() if d0 != Vector2.ZERO else NAN
	var a1 := d1.angle() if d1 != Vector2.ZERO else NAN
	if is_nan(a0) and is_nan(a1):
		return 0.0
	if is_nan(a0):
		a0 = a1
	if is_nan(a1):
		a1 = a0
	var d := fposmod(a1 - a0 + PI * 0.5, PI) - PI * 0.5
	return a0 + d * clampf(p, 0.0, 1.0)

func _note_edge_len(l0: float, l1: float, p: float) -> float:
	return lerpf(l0, l1, clampf(p, 0.0, 1.0))


func _hit_zone(spec: NoteSpec, t: float) -> Array:
	var min_len := Judgment.min_hit_len_world(camera.zoom.x)
	var sb := spec.path.start_block(t)
	var eb := spec.path.end_block(t)
	var zones: Array = []
	if eb != null:
		zones.append(Judgment.hit_shape(eb.points_at(t), min_len))
	if sb == null:
		if eb == null:
			zones.append(Judgment.hit_shape(PackedVector2Array([spec.path.end_point(t)]), min_len))
		return zones
	if eb == null:
		zones.append(Judgment.hit_shape(sb.points_at(t), min_len))
		return zones
	var a := _edge_points(sb, spec.path.start_edge(t), t)
	var b := _edge_points(eb, spec.path.end_edge(t), t)
	if a.size() < 2 or b.size() < 2:
		return zones
	zones.append(Judgment.hit_shape(PackedVector2Array([a[0], a[1], b[1], b[0]]), min_len))
	return zones

func _edge_points(block: BlockSpec, edge: int, t: float) -> PackedVector2Array:
	var v := block.points_at(t)
	if v.size() < 2:
		return PackedVector2Array()
	var i := posmod(edge, v.size())
	return PackedVector2Array([v[i], v[(i + 1) % v.size()]])

func _in_zone(zones: Array, p: Vector2) -> bool:
	for hull in zones:
		if Judgment.in_hit_shape(p, hull):
			return true
	return false

func _retire(view: NoteView) -> void:
	active.erase(view)
	if is_instance_valid(view):
		view.retire()


func _unhandled_input(event: InputEvent) -> void:
	if state != State.PLAYING:
		return
	_sync_input_time()

	if event is InputEventScreenTouch:
		var wp := _screen_to_world(event.position)
		if event.pressed:
			_touches[event.index] = true
			_pointer_down(event.index + 1, wp)
		else:
			_touches.erase(event.index)
			_pointer_up(event.index + 1)
	elif event is InputEventScreenDrag:
		_pointer_move(event.index + 1, _screen_to_world(event.position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if not _touches.is_empty():
			return
		if event.pressed:
			_pointer_down(0, _screen_to_world(event.position))
		else:
			_pointer_up(0)
	elif event is InputEventMouseMotion:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _touches.is_empty() and pointers.has(0):
			_pointer_move(0, _screen_to_world(event.position))

func _sync_input_time() -> void:
	if _use_internal_clock or _awaiting_song:
		return
	if audio.stream == null or not audio.playing or audio.stream_paused:
		return
	time_ms = _music_time_ms()

func _screen_to_world(screen_pos: Vector2) -> Vector2:
	var p := get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	return Vector2(p.x, -p.y)

func _pointer_down(id: int, pos: Vector2) -> void:
	if autoplay:
		return
	pointers[id] = pos
	var best_tap: NoteView = null
	var tap_dt := INF
	var tap_dist := INF
	var best_drag: NoteView = null
	var drag_dt := INF
	var drag_dist := INF
	for view in active:
		if not is_instance_valid(view) or view.recorded_grade >= 0:
			continue
		var spec: NoteSpec = view.spec
		if spec.is_demo:
			continue
		if spec.type != NoteSpec.TYPE_TAP and spec.type != NoteSpec.TYPE_DRAG:
			continue
		if not _multi_allow(spec, id):
			continue
		var dt := absf(time_ms - spec.time_ms)
		if dt > Judgment.max_window_ms(spec.type):
			continue
		if not _in_zone(_hit_zone(spec, time_ms), pos):
			continue
		var dist := _touch_dist(spec, pos)
		if spec.type == NoteSpec.TYPE_TAP:
			if dt < tap_dt - 0.001 or (absf(dt - tap_dt) <= 0.001 and dist < tap_dist):
				tap_dt = dt
				tap_dist = dist
				best_tap = view
		elif dt < drag_dt - 0.001 or (absf(dt - drag_dt) <= 0.001 and dist < drag_dist):
			drag_dt = dt
			drag_dist = dist
			best_drag = view
	if best_tap != null:
		var tg := Judgment.grade_for(best_tap.spec.type, time_ms - best_tap.spec.time_ms)
		if tg >= 0:
			_multi_use(best_tap.spec, id)
			_judge(best_tap, tg, time_ms)
	if best_drag != null:
		var dg := Judgment.grade_for(best_drag.spec.type, time_ms - best_drag.spec.time_ms)
		if dg >= 0:
			if time_ms < best_drag.spec.time_ms:
				best_drag.drag_armed = true
			else:
				_judge(best_drag, dg, time_ms)

func _pointer_move(id: int, pos: Vector2) -> void:
	if autoplay:
		return
	pointers[id] = pos
	var best: NoteView = null
	var best_dt := INF
	var best_dist := INF
	for view in active:
		if not is_instance_valid(view) or view.recorded_grade >= 0:
			continue
		var spec: NoteSpec = view.spec
		if spec.is_demo or spec.type != NoteSpec.TYPE_FLICK:
			continue
		if view.flick_armed:
			continue
		if not _multi_allow(spec, id):
			continue
		var dt := absf(time_ms - spec.time_ms)
		if dt > Judgment.max_window_ms(spec.type):
			continue
		if not _in_zone(_hit_zone(spec, time_ms), pos):
			continue
		var dist := _touch_dist(spec, pos)
		if dt < best_dt - 0.001 or (absf(dt - best_dt) <= 0.001 and dist < best_dist):
			best_dt = dt
			best_dist = dist
			best = view
	if best == null:
		return
	var grade := Judgment.grade_for(best.spec.type, time_ms - best.spec.time_ms)
	if grade < 0:
		return
	_multi_use(best.spec, id)
	if time_ms < best.spec.time_ms:
		best.flick_armed = true
	else:
		_judge(best, grade, time_ms)

func _touch_dist(spec: NoteSpec, pos: Vector2) -> float:
	var np: Vector2 = _note_sample(spec, time_ms)["pos"]
	return pos.distance_squared_to(Vector2(np.x, -np.y))

func _pointer_up(id: int) -> void:
	pointers.erase(id)

func _multi_allow(spec: NoteSpec, id: int) -> bool:
	if not spec.multi or spec.type == NoteSpec.TYPE_DRAG:
		return true
	var used: Dictionary = _multi_used.get(int(round(spec.beat * 100000.0)), {})
	return not used.has(id)

func _multi_use(spec: NoteSpec, id: int) -> void:
	if not spec.multi or spec.type == NoteSpec.TYPE_DRAG:
		return
	var k := int(round(spec.beat * 100000.0))
	var used: Dictionary = _multi_used.get(k, {})
	used[id] = true
	_multi_used[k] = used


func _judge(view: NoteView, grade: int, at_ms: float = NAN) -> void:
	if _seeking:
		return
	if view.recorded_grade >= 0:
		return
	var fx_ms := display_ms if is_nan(at_ms) else at_ms
	var fx_pos := Vector2.ZERO
	if grade != Judgment.Grade.MISS:
		fx_pos = _note_sample(view.spec, fx_ms)["pos"]
	view.recorded_grade = grade
	if view.spec.is_demo:
		_play_hit_sfx(view.spec.type)
		_spawn_hit_fx(fx_pos, grade)
		_retire(view)
		return
	judged_count += 1
	grade_counts[grade] += 1
	precision_sum += Judgment.weight(grade)
	if grade == Judgment.Grade.PERFECT or grade == Judgment.Grade.NBAD:
		combo += 1
		max_combo = maxi(max_combo, combo)
	else:
		combo = 0
	if grade != Judgment.Grade.MISS:
		_play_hit_sfx(view.spec.type)
	_recompute_score()
	match grade:
		Judgment.Grade.PERFECT, Judgment.Grade.NBAD:
			_spawn_hit_fx(fx_pos, grade)
			_retire(view)
		_:
			active.erase(view)
			view.play_judgment(grade)

	if practice and _auto_pause_at < 0.0:
		if (grade == Judgment.Grade.MISS and auto_pause_miss) \
				or (grade == Judgment.Grade.NBAD and auto_pause_nbad):
			_auto_pause_at = Time.get_ticks_msec() + 400.0

func _spawn_hit_fx(pos: Vector2, grade: int) -> void:
	var fx := HitFx.new()
	fx.position = pos
	var col: Color = FX_COLORS.get(grade, Color.WHITE)
	fx.modulate = col
	notes_root.add_child(fx)

func _play_hit_sfx(type: String) -> void:
	if _hit_players.is_empty() or not HIT_SFX.has(type):
		return
	if _autotest or _autoinput:
		return
	var p := _hit_players[_hit_cursor]
	_hit_cursor = (_hit_cursor + 1) % _hit_players.size()
	p.stream = HIT_SFX[type]
	p.play()

func _recompute_score() -> void:
	if total_notes <= 0:
		score = 0
		return
	var precision := precision_sum / float(total_notes)
	score = int(round(Judgment.SCORE_PRECISION_SCALE * precision
		+ Judgment.SCORE_ACCURACY_SCALE * precision))

func _accuracy() -> float:
	if judged_count <= 0:
		return 1.0
	return precision_sum / float(judged_count)

func _flush_unjudged() -> void:
	for view in active.duplicate():
		if not is_instance_valid(view) or view.recorded_grade >= 0:
			continue
		if view.spec.is_demo:
			view.recorded_grade = Judgment.Grade.PERFECT
			_retire(view)
			continue
		view.recorded_grade = Judgment.Grade.MISS
		judged_count += 1
		grade_counts[Judgment.Grade.MISS] += 1
		_retire(view)
	active.clear()
	for _spec in pending:
		if _spec.is_demo:
			continue
		judged_count += 1
		grade_counts[Judgment.Grade.MISS] += 1
	pending.clear()
	combo = 0
	_recompute_score()


func pause_game() -> void:
	if state != State.PLAYING:
		return
	state = State.PAUSED
	_auto_pause_at = -1.0
	audio.stream_paused = true
	pointers.clear()
	_touches.clear()
	if pause_layer.has_method("show_pause"):
		pause_layer.call("show_pause")

func resume_game() -> void:
	if state != State.PAUSED:
		return
	var start := time_ms
	if practice and start >= practice_to_ms - 1.0:
		start = practice_from_ms
	_start_playing_from(start)

func _start_playing_from(t_ms: float) -> void:
	if practice:
		seek_ms(t_ms, false)
	state = State.PLAYING
	if practice:
		_start_audio_at(t_ms)
	else:
		audio.stream_paused = false
	if pause_layer.has_method("hide_pause"):
		pause_layer.call("hide_pause")

func _reset_score() -> void:
	judged_count = 0
	grade_counts = [0, 0, 0]
	precision_sum = 0.0
	combo = 0
	max_combo = 0
	score = 0

func restart_chart() -> void:
	if practice:
		_reset_score()
		_auto_pause_at = -1.0
		_start_playing_from(practice_from_ms)
		return
	if autoplay:
		Sequary.autoplay_mode = true
	Fade.reload_scene()

func quit_to_select() -> void:
	Sequary.practice_mode = false
	Sequary.autoplay_mode = false
	_goto_scene("res://scenes/song_select.tscn")

func _finish() -> void:
	if state == State.FINISHED:
		return
	state = State.FINISHED
	audio.stop()
	audio.stream = null
	_flush_unjudged()
	_record_result()

	if _autotest or _autoinput:
		print("AUTOTEST OK mode=%s score=%d acc=%.4f max_combo=%d/%d counts=%s" % [
			"autoinput" if _autoinput else "perfect",
			score, _accuracy(), max_combo, total_notes, str(grade_counts),
		])
		get_tree().quit()
	else:
		_goto_scene("res://scenes/results.tscn")

func _record_result() -> void:
	var counts := grade_counts.duplicate()
	Sequary.last_result = {
		"chart_path": chart.source_path,
		"name": chart.name,
		"difficulty": chart.difficulty,
		"score": score,
		"accuracy": precision_sum / float(maxi(total_notes, 1)),
		"max_combo": max_combo,
		"total_notes": total_notes,
		"perfect": counts[Judgment.Grade.PERFECT],
		"nbad": counts[Judgment.Grade.NBAD],
		"miss": counts[Judgment.Grade.MISS],
		"rating": Judgment.rating_for(_accuracy()),
		"autoplay": autoplay,
	}

func _show_error(message: String) -> void:
	state = State.ERROR
	push_error(message)
	if _autotest or _autoinput:
		get_tree().quit(1)
	else:
		_goto_scene("res://scenes/song_select.tscn")

func _goto_scene(path: String) -> void:
	call_deferred("_change_scene", path)

func _change_scene(path: String) -> void:
	Fade.change_scene(path)
