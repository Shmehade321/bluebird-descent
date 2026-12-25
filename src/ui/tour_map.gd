class_name TourMap extends Control
## The United States with the tour's stops and the route between them.

static var _data: Dictionary
var pick := "colorado":
	set(v):
		pick = v
		queue_redraw()
var _t := 0.0


func _ready() -> void:
	if _data.is_empty(): _data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/us_map.json"))


func _process(dt: float) -> void: _t += dt; if visible: queue_redraw()


func _draw() -> void:
	var k := minf(size.x / 0.80, size.y / 0.53); var o := size * 0.5 + Vector2(0.032, -0.006) * k
	for name: String in _data.states:
		var on := false
		for r in Catalog.RESORTS.values(): on = on or r.state == name
		var c := Color("2a5f9e") if on else Color("16304f")
		if name == Catalog.RESORTS[pick].state: c = Color("3f8fdc")
		for ring: Array in _data.states[name]:
			var p := PackedVector2Array()
			for i in range(0, ring.size(), 2): p.append(o + Vector2(ring[i], ring[i + 1]) * k)
			if p.size() < 3 or Geometry2D.triangulate_polygon(p).is_empty(): continue
			draw_colored_polygon(p, c)
			p.append(p[0]); draw_polyline(p, Color(0.55, 0.74, 0.95, 0.35), 1.4, true)
	var order := ["colorado", "vermont", "michigan", "utah", "california", "alaska"]
	var at := func(id: String) -> Vector2: return o + Vector2(_data.pins[id][0], _data.pins[id][1]) * k
	for i in order.size() - 1: draw_dashed_line(at.call(order[i]), at.call(order[i + 1]), Color(Ui.SUN, 0.55), 3.0, 11.0, true, true)
	draw_dashed_line(at.call("alaska"), at.call("colorado"), Color(Ui.SUN, 0.30), 3.0, 11.0, true, true)
	for id: String in order:
		var p: Vector2 = at.call(id); var sel := id == pick
		if sel: draw_circle(p, 18.0 + 5.0 * sin(_t * 3.0), Color(Ui.SUN, 0.25), true, -1.0, true)
		draw_circle(p, 11.0 if sel else 8.0, Ui.NAVY, true, -1.0, true); draw_circle(p, 8.0 if sel else 5.5, Ui.SUN if sel else Ui.SNOW, true, -1.0, true)
		var f := Ui.font("semi"); var t: String = Catalog.RESORTS[id].name; var w := f.get_string_size(t, 0, -1, 25).x
		var q: Vector2 = p + ({michigan = Vector2(-w * 0.5, -20), utah = Vector2(-w * 0.5, -20), colorado = Vector2(18, 8)} as Dictionary).get(id, Vector2(-w * 0.5, 38))
		q.x = clampf(q.x, 4, size.x - w - 4)
		draw_string_outline(f, q, t, 0, -1, 25, 7, Color(Ui.NAVY, 0.9)); draw_string(f, q, t, 0, -1, 25, Ui.SUN if sel else Ui.SNOW)
