class_name Judgment
extends RefCounted

enum Grade { PERFECT, NBAD, MISS }

const PERFECT_MS := 60.0
const NBAD_MS := 180.0

const DESIGN_SHORT_PX := 720.0
const DESIGN_SHORT_CM := 10.0
const MIN_HIT_CM := 4.5
const MIN_HIT_LEN := MIN_HIT_CM / DESIGN_SHORT_CM * DESIGN_SHORT_PX

static func min_hit_len_world(zoom: float) -> float:
	return MIN_HIT_LEN / maxf(zoom, 0.0001)

static func hit_shape(pts: PackedVector2Array, min_len: float) -> PackedVector2Array:
	var n := pts.size()
	if n == 0:
		return PackedVector2Array()
	if n == 1:
		var half := min_len * 0.5
		return PackedVector2Array([
			pts[0] + Vector2(-half, -half), pts[0] + Vector2(half, -half),
			pts[0] + Vector2(half, half), pts[0] + Vector2(-half, half)])
	var raw := PackedVector2Array(pts)
	if n >= 3:
		for i in range(n):
			var _a := pts[i]
			var _b := pts[(i + 1) % n]
			var _d := _b - _a
			var _l := _d.length()
			if _l >= min_len or _l <= 0.0001:
				continue
			var dir := _d / _l
			var mid := (_a + _b) * 0.5
			raw.append(mid - dir * (min_len * 0.5))
			raw.append(mid + dir * (min_len * 0.5))
	var hull := convex_hull(raw)
	if hull.size() >= 3:
		return hull
	var a := raw[0]
	var b := raw[0]
	var far := 0.0
	for i in range(raw.size()):
		for j in range(i + 1, raw.size()):
			var d := raw[i].distance_squared_to(raw[j])
			if d > far:
				far = d
				a = raw[i]
				b = raw[j]
	if far <= 0.0001:
		return PackedVector2Array()
	var nrm := (b - a).normalized().orthogonal() * (min_len * 0.5)
	return PackedVector2Array([a + nrm, b + nrm, b - nrm, a - nrm])

static func convex_hull(src: PackedVector2Array) -> PackedVector2Array:
	var n := src.size()
	if n < 3:
		return src
	var sorted := src.duplicate()
	sorted.sort()
	var pts := PackedVector2Array()
	for p in sorted:
		if pts.is_empty() or pts[pts.size() - 1].distance_to(p) > 0.0001:
			pts.append(p)
	n = pts.size()
	if n < 3:
		return pts
	var hull := PackedVector2Array()
	for i in range(n):
		while hull.size() >= 2 and _cross(hull[hull.size() - 2], hull[hull.size() - 1], pts[i]) <= 0.0:
			hull.remove_at(hull.size() - 1)
		hull.append(pts[i])
	var lower := hull.size() + 1
	for i in range(n - 2, -1, -1):
		while hull.size() >= lower and _cross(hull[hull.size() - 2], hull[hull.size() - 1], pts[i]) <= 0.0:
			hull.remove_at(hull.size() - 1)
		hull.append(pts[i])
	hull.remove_at(hull.size() - 1)
	return hull

static func _cross(o: Vector2, a: Vector2, b: Vector2) -> float:
	return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)

static func in_hit_shape(p: Vector2, hull: PackedVector2Array) -> bool:
	if hull.size() < 3:
		return false
	if Geometry2D.is_point_in_polygon(p, hull):
		return true
	for i in range(hull.size()):
		var a := hull[i]
		var b := hull[(i + 1) % hull.size()]
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= 0.5:
			return true
	return false

const WEIGHTS := [1.0, 0.7, 0.0]
const GRADE_NAMES := ["Perfect", "NBad", "Miss"]

const SCORE_PRECISION_SCALE := 1000000.0
const SCORE_ACCURACY_SCALE := 100000.0

const RATING_THRESHOLDS := [
	["S+", 0.98],
	["S", 0.95],
	["A", 0.90],
	["B", 0.80],
	["C", 0.70],
	["D", 0.0],
]

static func grade_name(g: int) -> String:
	if g >= 0 and g < GRADE_NAMES.size():
		return GRADE_NAMES[g]
	return "Miss"

static func is_timing_graded(type: String) -> bool:
	return type == NoteSpec.TYPE_TAP

static func max_window_ms(type: String) -> float:
	if type == NoteSpec.TYPE_FLICK:
		return NBAD_MS
	return NBAD_MS if is_timing_graded(type) else PERFECT_MS

static func grade_for(type: String, dt_ms: float) -> int:
	var ad := absf(dt_ms)
	if type == NoteSpec.TYPE_FLICK:
		return Grade.PERFECT if ad <= NBAD_MS else -1
	if is_timing_graded(type):
		if ad <= PERFECT_MS:
			return Grade.PERFECT
		if ad <= NBAD_MS:
			return Grade.NBAD
		return -1
	if ad <= PERFECT_MS:
		return Grade.PERFECT
	return -1

static func weight(g: int) -> float:
	if g >= 0 and g < WEIGHTS.size():
		return float(WEIGHTS[g])
	return 0.0

static func rating_for(acc: float) -> String:
	for entry in RATING_THRESHOLDS:
		if acc >= float(entry[1]):
			return str(entry[0])
	return "D"

static func format_score(value: int) -> String:
	var s := str(value)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
