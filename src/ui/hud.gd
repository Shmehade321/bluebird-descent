class_name Hud extends CanvasLayer
## Race graphics, laid out like a TV broadcast.

var run: Run
var frost := 0.0
var _root := Control.new()
var _lens := ColorRect.new()
var _gauge := Control.new()
var _bar := Control.new()
var _title: Control
var _plate: PanelContainer
var _clock: Label
var _sub: Label
var _fps: Label
var _big: Label
var _hint: Label
var _hint_box: PanelContainer
var _toasts := VBoxContainer.new()
var _trick: Label
var _trick_sub: Label
var _trick_t := 0.0
var _white := 0.0
var _white_goal := 0.0
var _shown_speed := 0.0
var _avg := 0.016


func setup(r: Run) -> void:
	run = r; layer = 5
	_lens.set_anchors_preset(Control.PRESET_FULL_RECT); _lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens.material = Models.shader_mat("lens_blur" if Settings.q().blur else "lens", {noise_tex = Models.noise()}); add_child(_lens)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.theme = Ui.theme(); add_child(_root); Ui.inset(_root)

	var res: Dictionary = Catalog.RESORTS[run.spec.resort]
	var card := PanelContainer.new(); card.add_theme_stylebox_override("panel", Ui.box(Ui.PANEL, 0.14, 22, 3))
	var v := Ui.col(0); card.add_child(v)
	v.add_child(Ui.label("%s, %s" % [res.name, res.state], 30, Ui.SUN, "semi"))
	v.add_child(Ui.label(run.spec.title.to_upper(), 84, Ui.SNOW, "head"))
	v.add_child(Ui.label("%s    %s ft drop    %s ft long" % [Catalog.TYPES[run.course.type].label, Ui.commas(roundi(run.course.drop() * 3.281)), Ui.commas(roundi(run.course.length * 3.281))], 28, Ui.DIM, "med"))
	v.add_child(Ui.gap(10)); v.add_child(Ui.label(Catalog.TYPES[run.course.type].tip, 26, Ui.SNOW, "text"))
	_root.add_child(card); card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 80); card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_title = card

	_plate = PanelContainer.new(); _plate.add_theme_stylebox_override("panel", Ui.box(Ui.PANEL, 0.14, 10, 3)); _plate.position = Vector2(48, 36); _plate.visible = false; _root.add_child(_plate)
	var pv := Ui.col(-10); _plate.add_child(pv)
	_clock = Ui.label("", 72, Ui.SNOW, "head"); _sub = Ui.label("", 28, Ui.DIM, "semi")
	for l in [_clock, _sub]: pv.add_child(l)
	_plate.custom_minimum_size.x = 330
	_big = Ui.label("", 260, Ui.SNOW, "head"); _shadow(_big); _big.set_anchors_preset(Control.PRESET_FULL_RECT); _big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; _big.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_big)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); _toasts.offset_top = 150; _toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH; _toasts.alignment = BoxContainer.ALIGNMENT_BEGIN; _root.add_child(_toasts)
	_trick = Ui.label("", 74, Ui.SUN, "head"); _trick_sub = Ui.label("", 38, Ui.SNOW, "bold")
	for l in [_trick, _trick_sub]: _shadow(l); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _root.add_child(l); l.anchor_left = 0.0; l.anchor_right = 1.0; l.anchor_top = 0.70; l.anchor_bottom = 0.70
	_trick_sub.offset_top = 78
	_hint_box = Ui.panel(Color(0.03, 0.08, 0.16, 0.88), 20); _hint = Ui.label("", 34, Ui.SNOW, "semi"); _hint_box.add_child(_hint); _root.add_child(_hint_box)
	_hint_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); _hint_box.grow_horizontal = Control.GROW_DIRECTION_BOTH; _hint_box.offset_top = 250; _hint_box.visible = false
	for c in [_gauge, _bar]: c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE; c.visible = false; _root.add_child(c)
	_gauge.draw.connect(_draw_gauge); _bar.draw.connect(_draw_bar)
	if Ui.touch: _root.add_child(Touch.new(r))
	_fps = Ui.label("", 22, Ui.GREEN, "med"); _root.add_child(_fps); _fps.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); _fps.offset_left = -330; _fps.offset_top = 8


func _shadow(l: Label) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0.01, 0.04, 0.10, 0.65)); l.add_theme_constant_override("shadow_offset_x", 2); l.add_theme_constant_override("shadow_offset_y", 3); l.add_theme_constant_override("shadow_outline_size", 6)


func race_on() -> void:
	var tw := create_tween(); tw.tween_property(_title, "modulate:a", 0.0, 0.3); tw.tween_callback(func() -> void: _title.visible = false)
	for c in [_plate, _gauge, _bar]: c.visible = true


func count(t: String) -> void:
	_big.text = t; _big.modulate = Color(Ui.SUN if t == "GO!" else Ui.SNOW, 1.0); _big.pivot_offset = _big.size * 0.5; _big.scale = Vector2.ONE * 1.3
	var tw := create_tween(); tw.tween_property(_big, "scale", Vector2.ONE, 0.18).set_ease(Tween.EASE_OUT); tw.tween_interval(0.3); tw.tween_property(_big, "modulate:a", 0.0, 0.25)


func toast(t: String, color: Color) -> void:
	while _toasts.get_child_count() > 3: var old := _toasts.get_child(0); _toasts.remove_child(old); old.queue_free()
	var l := Ui.label(t, 42, color, "bold"); _shadow(l); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _toasts.add_child(l)
	var tw := l.create_tween(); tw.tween_interval(1.3); tw.tween_property(l, "modulate:a", 0.0, 0.35); tw.tween_callback(l.queue_free)


func trick(e: Dictionary) -> void:
	_trick.text = String(e.name).to_upper(); _trick_sub.text = "+%s%s" % [Ui.commas(e.score), "   COMBO x%d" % e.combo if e.combo > 1 else ""]
	_trick.modulate = Color.WHITE if e.clean else Color(1, 0.75, 0.6); _trick_t = 2.0


## Draws every letter a race can show while the loading screen is still up. The first use of a large letter costs a visible stutter.
func warm() -> Control:
	var box := Control.new(); var caps := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 +-,.:/%!'"
	for a: Array in [[260, "head", "0123456789GO!FINISH", true], [74, "head", caps, true], [38, "bold", caps + "x", true], [42, "bold", caps, true], [72, "head", caps, false], [28, "semi", caps, false], [34, "semi", caps + caps.to_lower(), false], [104, "head", "0123456789", false], [26, "bold", caps, false], [28, "bold", caps, false], [44, "bold", caps + "ft", false], [50, "bold", "JUMP", false]]:
		var l := Ui.label(a[2], a[0], Ui.SNOW, a[1]); box.add_child(l)
		if a[3]: _shadow(l)
	add_child(box); return box


func hint(t: String) -> void:
	_hint.text = t; _hint_box.visible = t != ""


func off() -> void: _root.visible = false
func finish_line() -> void: count("FINISH")
func whiteout() -> void: _white_goal = 1.0


func _process(dt: float) -> void:
	var sim := run.me.sim; var kind: String = Catalog.TYPES[run.course.type].kind
	frost = maxf(0.0, frost - dt * 0.45); _white = move_toward(_white, _white_goal, dt * 1.6)
	var m := _lens.material as ShaderMaterial
	var racing := run.phase == Run.Phase.RACE or run.phase == Run.Phase.OUT
	m.set_shader_parameter("speed", clampf((sim.speed() - 14.0) / 22.0, 0.0, 1.0) if racing else 0.0)
	m.set_shader_parameter("frost", frost); m.set_shader_parameter("flow", lerpf(float(m.get_shader_parameter("flow") if m.get_shader_parameter("flow") != null else 0.0), 1.0 if sim.flowing else 0.0, 1.0 - exp(-8.0 * dt))); m.set_shader_parameter("whiteout", _white)
	var t := run.me.done if run.me.done >= 0.0 else run.time
	match kind:
		"score": _clock.text = Ui.commas(sim.score + run.rings_hit * 250); _sub.text = "SCORE" + (("    GOLD " + Ui.commas(roundi(run.marks[0]))) if run.marks else "")
		"place": _clock.text = Ui.value("place", run.place).to_upper(); _sub.text = "OF %d    %s" % [run.racers.size(), Ui.clock(t)]
		"survive": _clock.text = Ui.clock(t); _sub.text = "FLARES %d/%d" % [run.rings_hit, run.course.rings.size()]
		_: _clock.text = Ui.clock(t + run.penalty); _sub.text = (("GOLD " + Ui.clock(run.marks[0])) if run.marks else "TIME") + ("    PENALTY +%.0f" % run.penalty if run.penalty > 0.0 else "")
	_trick_t = maxf(0.0, _trick_t - dt); var a := clampf(_trick_t * 3.0, 0.0, 1.0); _trick.self_modulate.a = a; _trick_sub.self_modulate.a = a
	_shown_speed = lerpf(_shown_speed, sim.speed(), 1.0 - exp(-12.0 * dt))
	if _gauge.visible: _gauge.queue_redraw(); _bar.queue_redraw()
	_fps.visible = Settings.show_fps
	_avg = lerpf(_avg, dt, 0.05)
	if _fps.visible: _fps.text = "%d FPS   3D %d%%" % [roundi(1.0 / maxf(_avg, 0.0001)), roundi(Settings.res_scale * 100)]


func _draw_gauge() -> void:
	var sim := run.me.sim; var c := Vector2(_gauge.size.x - 290, 200) if Ui.touch else _gauge.size - Vector2(210, 170); var v := _shown_speed
	var from := PI * 0.80; var to := PI * 2.20; var k := clampf(v / 42.0, 0.0, 1.0)
	_gauge.draw_circle(c, 142, Color(0.03, 0.07, 0.13, 0.55), true, -1.0, true)
	_ring(_gauge, c, 122, from, to, 48, Color(1, 1, 1, 0.16), 9.0)
	if k > 0.005: _ring(_gauge, c, 122, from, lerpf(from, to, k), 48, Ui.SNOW.lerp(Ui.RED, smoothstep(0.6, 1.0, k)), 9.0)
	_ring(_gauge, c, 106, from, to, 40, Color(1, 1, 1, 0.10), 7.0)
	if sim.flow > 0.01: _ring(_gauge, c, 106, from, lerpf(from, to, sim.flow), 40, Ui.SUN if sim.flowing or sim.flow > 0.3 else Ui.SUN.darkened(0.3), 7.0)
	_mid(_gauge, Ui.font("head"), Ui.speed(v), c + Vector2(0, 30), 104, Ui.SNOW)
	_mid(_gauge, Ui.font("semi"), Ui.speed_unit(), c + Vector2(0, 66), 28, Ui.DIM)
	_mid(_gauge, Ui.font("bold"), "FLOW", c + Vector2(0, 112), 26, Ui.SUN if sim.flow > 0.05 else Ui.DIM)
	if sim.load > 0.02:
		_gauge.draw_rect(Rect2(c + Vector2(-90, -174), Vector2(180, 10)), Color(1, 1, 1, 0.2)); _gauge.draw_rect(Rect2(c + Vector2(-90, -174), Vector2(180 * sim.load, 10)), Ui.SKY)


## The same smooth-edged arc as draw_arc, sent as plain triangles. The strips draw_arc sends make the Mac wait for its graphics chip every frame.
func _ring(on: Control, c: Vector2, r: float, from: float, to: float, n: int, color: Color, width: float) -> void:
	var pts := PackedVector2Array(); var cols := PackedColorArray(); var idx := PackedInt32Array()
	var clear := Color(color, 0.0); var h := (width - 1.25 * 0.5) * 0.5; var along := 1.25 * signf(to - from)
	for i in range(-1, n + 1):                                       # one extra step at each end fades the end
		var a := lerpf(from, to, clampi(i, 0, n - 1) / (n - 1.0)); var d := Vector2.from_angle(a)
		var at := c + d.orthogonal() * -(along if i == n else (-along if i < 0 else 0.0)); var tip := i < 0 or i == n
		for e: float in [-h - 1.25, -h, h, h + 1.25]: pts.append(at + d * (r + e)); cols.append(clear if tip or absf(e) > h else color)
		if i < 0: continue
		var k := pts.size() - 8
		for e in 3: idx.append_array([k + e, k + e + 1, k + e + 4, k + e + 1, k + e + 5, k + e + 4])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), idx, pts, cols)


func _mid(on: Control, f: Font, t: String, at: Vector2, size: int, color: Color) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	on.draw_string(f, at - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_bar() -> void:
	var x := _bar.size.x - 66.0; var y0 := 90.0; var y1 := _bar.size.y - (580.0 if Ui.touch else 400.0); var L := run.course.length
	var at := func(s: float) -> Vector2: return Vector2(x, lerpf(y0, y1, clampf(s / L, 0.0, 1.0)))
	_bar.draw_line(at.call(0.0), at.call(L), Color(0.02, 0.05, 0.1, 0.5), 10.0); _bar.draw_line(at.call(0.0), at.call(L), Color(1, 1, 1, 0.35), 4.0)
	for g in run.course.gates: _bar.draw_line(at.call(g.s) - Vector2(7, 0), at.call(g.s) + Vector2(7, 0), Color(1, 1, 1, 0.45), 2.0)
	for i in run.course.rings.size(): _bar.draw_circle(at.call(-run.course.rings[i].pos.z), 4.0, Color(Ui.SUN, 0.8 if i >= run._ring else 0.2))
	_bar.draw_line(at.call(L) - Vector2(14, 0), at.call(L) + Vector2(14, 0), Ui.SNOW, 4.0)
	if run.avalanche and run.avalanche.visible:
		var p: Vector2 = at.call(run.avalanche.front); _bar.draw_line(at.call(0.0), p, Color(0.95, 0.98, 1.0, 0.9), 14.0)
		var gap := maxf(run.me.sim.s() - run.avalanche.front, 0.0)
		_bar.draw_rect(Rect2(_bar.size.x * 0.5 - 210, 46, 420, 62), Ui.PANEL)
		_mid(_bar, Ui.font("bold"), "SLIDE %d ft BEHIND" % roundi(gap * 3.281), Vector2(_bar.size.x * 0.5, 92), 44, Ui.RED.lerp(Ui.SNOW, clampf(gap / 90.0, 0.0, 1.0)))
	for i in range(run.racers.size() - 1, -1, -1):
		var r := run.racers[i]; var p: Vector2 = at.call(r.sim.s())
		_bar.draw_circle(p, 11.0 if i == 0 else 8.0, Ui.NAVY, true, -1.0, true); _bar.draw_circle(p, 8.0 if i == 0 else 6.0, r.color, true, -1.0, true)
