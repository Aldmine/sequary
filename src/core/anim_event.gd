class_name AnimEvent
extends RefCounted

var property: String = ""
var start: float = 0.0
var end: float = 0.0
var easing: float = 1.0
var from = null
var to = null

var layer: int = 0

var start_ms: float = 0.0
var end_ms: float = 0.0

const EPS_MS := 0.001

func is_discrete() -> bool:
	return absf(end - start) <= 0.000001 and _same_value(from, to)

const EASE_EPS := 0.005

static func curve_at(u: float, c: float) -> float:
	if absf(c) < EASE_EPS:
		return 1.0
	return ease(u, c)

func value_at(t_ms: float) -> Variant:
	if t_ms >= end_ms:
		return to
	var span := end_ms - start_ms
	if span <= 0.0001:
		return to
	var u := clampf((t_ms - start_ms) / span, 0.0, 1.0)
	return AnimEvent.blend(from, to, AnimEvent.curve_at(u, easing))

static func blend(a, b, u: float) -> Variant:
	if a == null:
		return b
	if b == null:
		return a
	if a is Vector2 or b is Vector2:
		return (a as Vector2).lerp(b as Vector2, u)
	if a is Color or b is Color:
		return (a as Color).lerp(b as Color, u)
	if a is PackedVector2Array or b is PackedVector2Array:
		var pa: PackedVector2Array = a
		var pb: PackedVector2Array = b
		if pa.size() != pb.size():
			return b if u >= 1.0 else a
		var pts := PackedVector2Array()
		for i in range(pa.size()):
			pts.append(pa[i].lerp(pb[i], u))
		return pts
	if a is String or a is Array or a is bool:
		return b if u >= 1.0 else a
	if a is int and b is int:
		return int(round(lerpf(float(a), float(b), u)))
	return lerpf(float(a), float(b), u)

const MAX_LAYER := 5

static func eval(events: Array, prop: String, base, t_ms: float) -> Variant:
	var main: AnimEvent = null
	var extra := {}
	for e in events:
		if not (e is AnimEvent):
			continue
		if e.property != prop:
			continue
		if e.start_ms > t_ms + EPS_MS:
			break
		if e.layer <= 0:
			main = e
		else:
			extra[e.layer] = e
	var v = base if main == null else main.value_at(t_ms)
	for layer_index in range(1, MAX_LAYER + 1):
		if extra.has(layer_index):
			v = add_value(v, (extra[layer_index] as AnimEvent).value_at(t_ms))
	return v

static func add_value(a, b) -> Variant:
	if a == null:
		return b
	if b == null:
		return a
	if a is Vector2 and b is Vector2:
		return (a as Vector2) + (b as Vector2)
	if a is Color and b is Color:
		var ca := a as Color
		var cb := b as Color
		return Color(ca.r * cb.r, ca.g * cb.g, ca.b * cb.b, ca.a * cb.a)
	if a is PackedVector2Array and b is PackedVector2Array:
		var pa: PackedVector2Array = a
		var pb: PackedVector2Array = b
		var out := PackedVector2Array()
		for i in range(pa.size()):
			out.append(pa[i] + (pb[i] if i < pb.size() else Vector2.ZERO))
		return out
	if a is int and b is int:
		return int(a) + int(b)
	if (a is float or a is int) and (b is float or b is int):
		return float(a) + float(b)
	return a

static func has_at(events: Array, prop: String, t_ms: float) -> bool:
	for e in events:
		if e is AnimEvent and e.property == prop and e.layer <= 0 \
				and e.start_ms <= t_ms + EPS_MS:
			return true
	return false

static func sort_by_start(events: Array) -> void:
	events.sort_custom(func(a, b):
		if absf(float(a.start_ms) - float(b.start_ms)) > 0.0001:
			return float(a.start_ms) < float(b.start_ms)
		return a.property < b.property)

static func _same_value(a, b) -> bool:
	if a is Vector2 and b is Vector2:
		return (a as Vector2).is_equal_approx(b)
	if a is Color and b is Color:
		return (a as Color).is_equal_approx(b)
	if a is PackedVector2Array and b is PackedVector2Array:
		var pa: PackedVector2Array = a
		var pb: PackedVector2Array = b
		if pa.size() != pb.size():
			return false
		for i in range(pa.size()):
			if not pa[i].is_equal_approx(pb[i]):
				return false
		return true
	return a == b
