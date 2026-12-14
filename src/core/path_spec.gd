class_name PathSpec
extends RefCounted

var id: String = ""
var block_ids: Array = ["", ""]
var edge_indexes: Array = [0, 0]
var speed: float = 600.0
var z_index: int = 0
var events: Array = []

var _map: Dictionary = {}
var _static := true
var _sb: BlockSpec = null
var _se: int = 0
var _eb: BlockSpec = null
var _ee: int = 0

func has_events() -> bool:
	return not events.is_empty()

func resolve(block_map: Dictionary) -> String:
	_map = block_map
	for i in range(2):
		var bid := str(block_ids[i])
		if not block_map.has(bid):
			return "路径 %s 的块不存在: %s" % [id, bid]
		var e := int(edge_indexes[i])
		if e < 0 or e > 3:
			return "路径 %s 的边序号非法: %d（应为 0-3）" % [id, e]
	for ev in events:
		if ev.property == "blocks":
			for arr in [ev.from, ev.to]:
				if not (arr is Array):
					return "路径 %s 的 blocks 事件取值必须是两个块 id" % id
				for bid2 in arr:
					if not block_map.has(str(bid2)):
						return "路径 %s 的事件引用了不存在的块: %s" % [id, str(bid2)]
		elif ev.property == "edge_indexes":
			for arr2 in [ev.from, ev.to]:
				if not (arr2 is Array) or arr2.size() < 2:
					return "路径 %s 的 edge_indexes 事件取值必须是两个边序号" % id
				for e2 in arr2:
					if int(e2) < 0 or int(e2) > 3:
						return "路径 %s 的事件边序号非法: %d" % [id, int(e2)]
	_static = events.is_empty()
	_rebuild_static()
	return ""

func _rebuild_static() -> void:
	if not _static:
		return
	_sb = _map.get(str(block_ids[0]))
	_se = int(edge_indexes[0])
	_eb = _map.get(str(block_ids[1]))
	_ee = int(edge_indexes[1])

func _pair_at(t_ms: float) -> Array:
	var ids: Array = AnimEvent.eval(events, "blocks", block_ids, t_ms)
	var edges: Array = AnimEvent.eval(events, "edge_indexes", edge_indexes, t_ms)
	return [
		_map.get(str(ids[0])), int(edges[0]),
		_map.get(str(ids[1])), int(edges[1]),
	]

func pair_at(t_ms: float) -> Array:
	if _static:
		return [_sb, _se, _eb, _ee]
	return _pair_at(t_ms)

func start_block(t_ms: float) -> BlockSpec:
	if _static:
		return _sb
	return _pair_at(t_ms)[0]

func start_edge(t_ms: float) -> int:
	if _static:
		return _se
	return int(_pair_at(t_ms)[1])

func end_block(t_ms: float) -> BlockSpec:
	if _static:
		return _eb
	return _pair_at(t_ms)[2]

func end_edge(t_ms: float) -> int:
	if _static:
		return _ee
	return int(_pair_at(t_ms)[3])

func speed_at(t_ms: float) -> float:
	if events.is_empty():
		return maxf(speed, 0.001)
	return maxf(float(AnimEvent.eval(events, "speed", speed, t_ms)), 0.001)

func z_index_at(t_ms: float) -> int:
	if events.is_empty():
		return z_index
	return int(AnimEvent.eval(events, "z_index", z_index, t_ms))

func start_point(t_ms: float) -> Vector2:
	var b := start_block(t_ms)
	return b.edge_midpoint(start_edge(t_ms), t_ms) if b != null else Vector2.ZERO

func end_point(t_ms: float) -> Vector2:
	var b := end_block(t_ms)
	return b.edge_midpoint(end_edge(t_ms), t_ms) if b != null else Vector2.ZERO

func length_at(t_ms: float) -> float:
	return start_point(t_ms).distance_to(end_point(t_ms))


var _int_t0: float = 0.0
var _int_t1: float = 0.0
var _int_dt: float = 8.0
var _int_speed_lo: float = 0.0
var _int_speed_hi: float = 0.0
var _integral: PackedFloat64Array = PackedFloat64Array()

func build_integral() -> void:
	_integral = PackedFloat64Array()
	var lo := INF
	var hi := -INF
	for e in events:
		if e.property != "speed":
			continue
		lo = minf(lo, float(e.start_ms))
		hi = maxf(hi, float(e.end_ms))
	if is_inf(lo):
		return
	_int_t0 = lo
	_int_t1 = maxf(hi, lo + _int_dt)
	_int_speed_lo = speed_at(_int_t0 - 1.0)
	_int_speed_hi = speed_at(_int_t1 + 1.0)
	var count := int(ceil((_int_t1 - _int_t0) / _int_dt)) + 1
	_integral.resize(count)
	_integral[0] = 0.0
	var acc := 0.0
	var prev := speed_at(_int_t0)
	for i in range(1, count):
		var v := speed_at(_int_t0 + float(i) * _int_dt)
		acc += 0.5 * (prev + v) * _int_dt * 0.001
		_integral[i] = acc
		prev = v

func _prefix(t_ms: float) -> float:
	if t_ms <= _int_t0:
		return _int_speed_lo * (t_ms - _int_t0) * 0.001
	var last := _integral.size() - 1
	if t_ms >= _int_t1:
		return _integral[last] + _int_speed_hi * (t_ms - _int_t1) * 0.001
	var f := (t_ms - _int_t0) / _int_dt
	var i := int(f)
	if i >= last:
		return _integral[last]
	return lerpf(_integral[i], _integral[i + 1], f - float(i))

func distance_between(a_ms: float, b_ms: float) -> float:
	if b_ms < a_ms:
		return -distance_between(b_ms, a_ms)
	if b_ms <= a_ms:
		return 0.0
	if _integral.is_empty():
		return maxf(speed, 0.001) * (b_ms - a_ms) * 0.001
	return _prefix(b_ms) - _prefix(a_ms)

func travel_ms_for(len_px: float, speed_scale: float, t_judge_ms: float) -> float:
	var target := len_px / maxf(speed_scale, 0.01)
	if target <= 0.0:
		return 0.0
	if _integral.is_empty():
		return target / maxf(speed, 0.001) * 1000.0
	var lo := t_judge_ms - 3600000.0
	var hi := t_judge_ms
	if distance_between(lo, t_judge_ms) < target:
		return target / maxf(_int_speed_lo, 0.001) * 1000.0
	for _i in range(52):
		var mid := (lo + hi) * 0.5
		if distance_between(mid, t_judge_ms) >= target:
			lo = mid
		else:
			hi = mid
	return t_judge_ms - (lo + hi) * 0.5
