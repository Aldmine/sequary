class_name Chart
extends RefCounted

var name: String = ""
var composer: String = ""
var charter: String = ""
var difficulty: String = ""
var illustrator: String = ""
var intro: String = ""

var bgboard_color: Color = Color(0, 0, 0)
var bgboard_events: Array = []

var offset: float = 0.0
var timing: Array = []

var blocks: Array = []
var paths: Array = []
var notes: Array = []
var annotations: Array = []

var camera_zoom: float = 1.0
var camera_offset: Vector2 = Vector2.ZERO
var camera_rotation: float = 0.0
var camera_events: Array = []

var duration_ms: float = 0.0
var audio_duration_ms: float = 0.0
var source_path: String = ""


func to_song_ms(t_ms: float) -> float:
	return t_ms + offset

func to_chart_ms(song_ms: float) -> float:
	return song_ms - offset

func start_ms() -> float:
	return minf(-offset, 0.0)

func beat_to_time(beat: float) -> float:
	if timing.is_empty():
		return beat * 60000.0 / 120.0
	var t := 0.0
	var prev_beat := 0.0
	var bpm := float(timing[0]["bpm"])
	for seg in timing:
		var seg_beat := float(seg["start_beat"])
		if beat <= seg_beat:
			break
		t += (seg_beat - prev_beat) * 60000.0 / bpm
		prev_beat = seg_beat
		bpm = float(seg["bpm"])
	t += (beat - prev_beat) * 60000.0 / bpm
	return t

func time_to_beat(ms: float) -> float:
	var t := ms
	if timing.is_empty():
		return t / (60000.0 / 120.0)
	var elapsed := 0.0
	var prev_beat := 0.0
	var bpm := float(timing[0]["bpm"])
	for seg in timing:
		var seg_beat := float(seg["start_beat"])
		var seg_ms := (seg_beat - prev_beat) * 60000.0 / bpm
		if t < elapsed + seg_ms:
			return prev_beat + (t - elapsed) * bpm / 60000.0
		elapsed += seg_ms
		prev_beat = seg_beat
		bpm = float(seg["bpm"])
	return prev_beat + (t - elapsed) * bpm / 60000.0


func bgboard_color_at(t_ms: float) -> Color:
	if bgboard_events.is_empty():
		return bgboard_color
	return AnimEvent.eval(bgboard_events, "color", bgboard_color, t_ms)

func camera_state_at(t_ms: float) -> Dictionary:
	var z := camera_zoom
	var off := camera_offset
	var rot := camera_rotation
	if not camera_events.is_empty():
		z = float(AnimEvent.eval(camera_events, "zoom", camera_zoom, t_ms))
		off = AnimEvent.eval(camera_events, "offset", camera_offset, t_ms)
		rot = float(AnimEvent.eval(camera_events, "rotation", camera_rotation, t_ms))
	return {
		"zoom": maxf(z, 0.1),
		"offset": off,
		"rotation": rot,
	}


func finalize() -> Array:
	var errors: Array = []
	if timing.is_empty():
		errors.append("timing.bpm 表为空：至少需要一项 {start_beat, bpm}")
	else:
		var prev_beat := -INF
		for seg in timing:
			var sb := float(seg["start_beat"])
			if float(seg["bpm"]) <= 0.0:
				errors.append("timing 的 bpm 必须大于 0（start_beat %s）" % str(sb))
			if sb <= prev_beat:
				errors.append("timing 必须按 start_beat 严格递增（%s）" % str(sb))
			prev_beat = sb
		if absf(float(timing[0]["start_beat"])) > 0.0001:
			errors.append("timing 的首项必须从第 0 拍起")

	var block_map := {}
	for b in blocks:
		if b.id == "":
			errors.append("存在缺少 id 的块")
			continue
		if block_map.has(b.id):
			errors.append("块 id 重复: %s" % b.id)
		block_map[b.id] = b
		if b.points.size() != 4:
			errors.append("块 %s 需要 4 个顶点，当前为 %d 个" % [b.id, b.points.size()])
		_validate_events(errors, "块 %s" % b.id, b.events)

	var path_map := {}
	for p in paths:
		var err: String = p.resolve(block_map)
		if err != "":
			errors.append(err)
			continue
		if p.speed <= 0.0:
			errors.append("路径 %s 的速度必须大于 0" % p.id)
		_validate_events(errors, "路径 %s" % p.id, p.events)
		p.build_integral()
		path_map[p.id] = p

	for n in notes:
		if not path_map.has(n.path_id):
			errors.append("音符 %s 引用了不存在的路径: %s" % [n.id, n.path_id])
			continue
		n.path = path_map[n.path_id]
		n.time_ms = beat_to_time(n.beat)
		n.dist_len = n.path.length_at(n.time_ms)
		if n.speed_scale <= 0.0:
			n.travel_ms = 0.0
			n.spawn_ms = 0.0
		else:
			for i in range(4):
				n.travel_ms = n.path.travel_ms_for(n.dist_len, n.speed_scale, n.time_ms)
				n.spawn_ms = n.time_ms - n.travel_ms
				var born_len: float = n.path.length_at(n.spawn_ms)
				if absf(born_len - n.dist_len) < 0.05:
					break
				n.dist_len = born_len
			n.travel_ms = n.path.travel_ms_for(n.dist_len, n.speed_scale, n.time_ms)
			n.spawn_ms = n.time_ms - n.travel_ms

	notes.sort_custom(func(a, b): return a.time_ms < b.time_ms)

	_validate_events(errors, "背景板", bgboard_events)
	_validate_events(errors, "摄像机", camera_events)
	for a in annotations:
		a.ratio = clampf(a.ratio, 0.0, 1.0)
		_validate_events(errors, "注解 %s" % a.id, a.events)

	_mark_multi()
	refresh_duration()
	return errors

func _mark_multi() -> void:
	var count := {}
	for n in notes:
		var k := int(round(n.beat * 100000.0))
		count[k] = int(count.get(k, 0)) + 1
	for n in notes:
		n.multi = int(count.get(int(round(n.beat * 100000.0)), 0)) >= 2

func refresh_duration() -> void:
	var end := 0.0
	for n in notes:
		end = maxf(end, n.time_ms)
	for a in annotations:
		for e in a.events:
			end = maxf(end, e.end_ms)
	duration_ms = maxf(end + 2000.0, audio_duration_ms - offset)

func _validate_events(errors: Array, label: String, events: Array) -> void:
	var last_end := {}
	for e in events:
		if e.end_ms < e.start_ms - 0.0001:
			errors.append("%s 的事件 end 早于 start（属性 %s）" % [label, e.property])
			continue
		if last_end.has("%s#%d" % [e.property, e.layer]):
			if e.start_ms < float(last_end["%s#%d" % [e.property, e.layer]]) - 0.0001:
				errors.append("%s 的属性 %s 有重叠事件" % [label, e.property])
		last_end["%s#%d" % [e.property, e.layer]] = e.end_ms
