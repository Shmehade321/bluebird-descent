class_name Portrait extends Control
## Flat poster-style character busts, drawn in code.

const LOOK := {
	wren = {skin = "e2ab86", hair = "6b3f26", coat = "d8342f", trim = "f3f4f6", hat = "f3f4f6", kind = "beanie", long = true, bg = "2f6fb8"},
	walt = {skin = "e0a98c", hair = "e9edf2", coat = "7a4a2c", trim = "e0a04a", hat = "8b2f2a", kind = "flaps", beard = true, bg = "8a5a34"},
	june = {skin = "7a4a32", hair = "1d1614", coat = "1f8f83", trim = "f2f5f7", hat = "17655d", kind = "band", bg = "1c5f6b"},
	mari = {skin = "c98a62", hair = "2a1a2e", coat = "8a4fd0", trim = "ffcf5a", hat = "ffcf5a", kind = "beanie", long = true, bg = "5a3a8c"},
	dax = {skin = "edbd9b", hair = "c79a4f", coat = "1b2438", trim = "4c8dff", hat = "4c8dff", kind = "goggles", bg = "22418a"},
	vale = {skin = "e6b699", hair = "565d68", coat = "3b424e", trim = "c8ced8", hat = "", kind = "none", glasses = true, bg = "4d5866"},
}
var who := "wren":
	set(v):
		who = v
		queue_redraw()


func _draw() -> void:
	var l: Dictionary = LOOK[who]; var u := minf(size.x, size.y) / 200.0; var o := Vector2(size.x * 0.5, size.y - 200.0 * u)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * u
	var C := func(k: String) -> Color: return Color(l[k])
	var bg: Color = C.call("bg")
	draw_rect(Rect2(Vector2.ZERO, size), bg.darkened(0.25))
	draw_circle(P.call(0, 96), 92 * u, bg.lightened(0.12), true, -1.0, true)
	_poly([P.call(-100, 200), P.call(-46, 112), P.call(-14, 160), P.call(20, 104), P.call(100, 200)], Color(1, 1, 1, 0.10))
	var skin: Color = C.call("skin"); var hair: Color = C.call("hair"); var coat: Color = C.call("coat"); var trim: Color = C.call("trim")
	if l.has("long"): _blob(P.call(0, 104), Vector2(47, 60) * u, hair)
	_poly([P.call(-78, 201), P.call(-66, 164), P.call(-28, 146), P.call(28, 146), P.call(66, 164), P.call(78, 201)], coat)           # shoulders
	_poly([P.call(0, 146), P.call(28, 146), P.call(66, 164), P.call(78, 201), P.call(12, 201)], coat.darkened(0.16))
	_poly([P.call(-18, 118), P.call(18, 118), P.call(20, 152), P.call(-20, 152)], skin.darkened(0.18))
	_poly([P.call(-30, 142), P.call(30, 142), P.call(34, 162), P.call(0, 172), P.call(-34, 162)], trim)                        # collar
	_poly([P.call(0, 142), P.call(30, 142), P.call(34, 162), P.call(0, 172)], trim.darkened(0.14))
	_blob(P.call(0, 88), Vector2(35, 44) * u, skin)
	_half(P.call(0, 88), Vector2(35, 44) * u, skin.darkened(0.10))
	for sg in [-1, 1]:
		_blob(P.call(sg * 35, 92), Vector2(6, 9) * u, skin.darkened(0.08))
		_blob(P.call(sg * 14, 88), Vector2(4.2, 5.2) * u, Color("1b2230")); draw_circle(P.call(sg * 14 + 1.4, 86), 1.5 * u, Color.WHITE, true, -1.0, true)
		draw_line(P.call(sg * 8, 77), P.call(sg * 21, 76), hair.darkened(0.15) if who != "june" else Color("120d0b"), 3.6 * u, true)
	draw_polyline([P.call(1, 90), P.call(5, 101), P.call(-1, 103)], skin.darkened(0.30), 2.4 * u, true)
	if l.has("beard"):
		_poly([P.call(-35, 92), P.call(-24, 104), P.call(0, 101), P.call(24, 104), P.call(35, 92), P.call(30, 128), P.call(0, 148), P.call(-30, 128)], hair)
		_poly([P.call(0, 101), P.call(24, 104), P.call(35, 92), P.call(30, 128), P.call(0, 148)], hair.darkened(0.08))
	draw_arc(P.call(0, 106), 10 * u, 0.35, PI - 0.35, 14, Color("7a2f2a") if who != "vale" else Color("7d4a40"), 3.0 * u, true)
	match l.kind:
		"beanie":
			_dome(P.call(0, 68), Vector2(39, 42) * u, C.call("hat")); _band(P, -41, 41, 58, 73, (C.call("hat") as Color).darkened(0.18)); draw_circle(P.call(0, 25), 9 * u, trim if who == "mari" else coat, true, -1.0, true)
		"flaps":
			_dome(P.call(0, 68), Vector2(40, 38) * u, C.call("hat")); _band(P, -42, 42, 54, 72, Color("e9dcc4"))
			for sg in [-1, 1]: _poly([P.call(sg * 42, 60), P.call(sg * 31, 62), P.call(sg * 33, 112), P.call(sg * 44, 104)], Color("e9dcc4"))
		"band":
			_dome(P.call(0, 70), Vector2(42, 44) * u, hair); _blob(P.call(0, 26), Vector2(18, 15) * u, hair); _band(P, -40, 40, 58, 72, C.call("hat"))
		"goggles":
			_dome(P.call(0, 72), Vector2(39, 42) * u, hair)
			_poly([P.call(-37, 68), P.call(-20, 50), P.call(6, 58), P.call(37, 46), P.call(37, 68), P.call(10, 64)], hair.lightened(0.10))
			_band(P, -40, 40, 40, 50, Color("12161f")); _blob(P.call(0, 45), Vector2(29, 12) * u, Color("12161f")); _blob(P.call(0, 45), Vector2(24, 8.5) * u, Color("ff8a3c")); _blob(P.call(-9, 42), Vector2(8, 3) * u, Color(1, 1, 1, 0.55))
		"none":
			_dome(P.call(0, 70), Vector2(37, 34) * u, hair); _poly([P.call(-37, 72), P.call(-26, 50), P.call(30, 56), P.call(37, 74), P.call(37, 48), P.call(0, 32), P.call(-37, 46)], hair)
	if l.has("glasses"):
		for sg in [-1, 1]: draw_arc(P.call(sg * 14, 88), 10.5 * u, 0, TAU, 28, Color("1b2230"), 2.6 * u, true)
		draw_line(P.call(-4, 87), P.call(4, 87), Color("1b2230"), 2.6 * u, true)


func _poly(p: Array, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array(p), c)
	p.append(p[0]); draw_polyline(PackedVector2Array(p), c, 1.2, true)
func _ring(o: Vector2, r: Vector2, a: float, b: float) -> Array:
	var p := []
	for i in 33: var t := lerpf(a, b, i / 32.0); p.append(o + Vector2(cos(t), sin(t)) * r)
	return p
func _blob(o: Vector2, r: Vector2, c: Color) -> void: var p := _ring(o, r, 0, TAU); p.pop_back(); _poly(p, c)
func _dome(o: Vector2, r: Vector2, c: Color) -> void: _poly(_ring(o, r, PI, TAU), c)
func _half(o: Vector2, r: Vector2, c: Color) -> void: _poly(_ring(o, r, -PI * 0.5, PI * 0.5), c)
func _band(P: Callable, x0: float, x1: float, y0: float, y1: float, c: Color) -> void: _poly([P.call(x0, y0 + 3), P.call(0, y0), P.call(x1, y0 + 3), P.call(x1, y1), P.call(0, y1 - 3), P.call(x0, y1)], c)
