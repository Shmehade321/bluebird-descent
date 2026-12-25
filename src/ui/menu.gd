class_name Menu extends CanvasLayer
## Every screen outside a race, plus pause and results.

signal closed
var _root := Control.new()
var _page: Control
var _back: Callable
var _binding := ""
var _bind_btn: Button
var showroom: Showroom
var _dialog: Array = []
var _dialog_i := 0
var _dialog_done: Callable
var _typed := 0.0
var _line: Label
var _speaker: Label
var _role: Label
var _face: Portrait


func _ready() -> void:
	layer = 10; process_mode = Node.PROCESS_MODE_ALWAYS
	_root.set_anchors_preset(Control.PRESET_FULL_RECT); _root.theme = Ui.theme(); _root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_root)


func _open(back := Callable(), dim := 0.0) -> Control:
	if _page: _root.remove_child(_page); _page.queue_free()
	_back = back; _dialog = []; _binding = ""
	_page = Control.new(); _page.set_anchors_preset(Control.PRESET_FULL_RECT); _page.mouse_filter = Control.MOUSE_FILTER_IGNORE; _root.add_child(_page); Ui.inset(_page); var n := Ui.notch()
	if dim > 0.0:
		var r := ColorRect.new(); r.color = Color(0.02, 0.05, 0.10, dim); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.offset_left = -n.x; r.offset_right = n.y; _page.add_child(r)
	else:
		var g := TextureRect.new(); var gt := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, Color(0.02, 0.06, 0.13, 0.80)); gr.set_color(1, Color(0.02, 0.06, 0.13, 0.0)); gt.gradient = gr; gt.width = 64; gt.height = 4
		g.texture = gt; g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; g.stretch_mode = TextureRect.STRETCH_SCALE; g.mouse_filter = Control.MOUSE_FILTER_IGNORE; g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); g.set_anchor(SIDE_RIGHT, 0.62, true); g.offset_left = -n.x; _page.add_child(g)
	return _page


func _head(title: String, sub := "") -> void:
	var v := Ui.col(-6); v.position = Vector2(80, 44); _page.add_child(v)
	v.add_child(Ui.label(title.to_upper(), 84, Ui.SNOW, "head"))
	if sub: v.add_child(Ui.label(sub, 30, Ui.SUN, "semi"))


func _foot(text := "") -> void:
	var b := Ui.button("Back", func() -> void: _back.call(), 180); _page.add_child(b)
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); b.offset_left = 80; b.offset_top = -110; b.offset_bottom = -50; b.offset_right = 260
	if text:
		var l := Ui.label(text, 26, Ui.DIM, "med"); _page.add_child(l); l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); l.offset_left = 300; l.offset_top = -96


func _at(c: Control, l: float, t: float, r: float, b: float) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT); c.offset_left = l; c.offset_top = t; c.offset_right = -r; c.offset_bottom = -b; _page.add_child(c); return c


func _scroll(inner: Control) -> ScrollContainer:
	var s := ScrollContainer.new(); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.follow_focus = true
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(inner); return s


func _focus(c: Control) -> void: c.grab_focus.call_deferred()


func _unhandled_input(e: InputEvent) -> void:
	if _binding and e is InputEventKey and e.pressed:
		if e.physical_keycode != KEY_ESCAPE: Settings.rebind(_binding, e.physical_keycode)
		_binding = ""; get_viewport().set_input_as_handled(); settings(_back, "Controls"); return
	if _dialog:
		if e.is_action_pressed("ui_accept") or e.is_action_pressed("jump") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): _dialog_next(); get_viewport().set_input_as_handled()
		elif e.is_action_pressed("ui_cancel"): _dialog_i = _dialog.size(); _dialog_next(); get_viewport().set_input_as_handled()
		return
	if (e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause")) and _back.is_valid():
		Sfx.play("ui_back", 0.6); get_viewport().set_input_as_handled(); _back.call()


func _process(dt: float) -> void:
	if _dialog and _line: _typed += dt * 62.0; _line.visible_characters = int(_typed)


# ---------------------------------------------------------------- front end

func main() -> void:
	_open()
	if showroom: showroom.frame("title")
	var v := Ui.col(-62); v.position = Vector2(84, 4); _page.add_child(v)
	for t in [["BLUEBIRD", Ui.SNOW], ["DESCENT", Ui.SUN]]:
		var l := Ui.label(t[0], 158, t[1], "head"); l.add_theme_color_override("font_shadow_color", Color(0.02, 0.08, 0.2, 0.55)); l.add_theme_constant_override("shadow_offset_y", 5); l.add_theme_constant_override("shadow_outline_size", 12); v.add_child(l)
	var b := Ui.col(10); _page.add_child(b); b.position = Vector2(92, 520)
	var i := Save.next_event(); var e := Catalog.EVENTS[i]; var champ := Save.medal("fin_2") >= 1
	var first := Ui.button("Start the season" if Save.data.medals.is_empty() else ("Season" if champ else "Continue: %s" % e.title), func() -> void: season(e.resort if not champ else "colorado") if Save.data.medals.size() else briefing(e), 460)
	b.add_child(first)
	for x in [["Tour map", func() -> void: season(e.resort)], ["Free ski", free_ski], ["Locker", locker], ["Records", records], ["Settings", func() -> void: settings(main)], ["Credits", credits], ["Quit", func() -> void: get_tree().quit()]].slice(0, 6 if Ui.touch else 7): b.add_child(Ui.button(x[0], x[1], 460))
	b.position.y = 1080 - 40 - 8 * 70
	var info := Ui.label("$%s     %s tour points" % [Ui.commas(Save.data.cash), Ui.commas(Save.points())], 34, Ui.SNOW, "semi"); var tag := Ui.panel(Ui.PANEL, 12); tag.add_child(info); _page.add_child(tag)
	tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN; tag.grow_vertical = Control.GROW_DIRECTION_BEGIN; tag.offset_right = -80; tag.offset_bottom = -44
	_focus(first)


func season(resort: String) -> void:
	_open(main, 0.72); _head("American Winter Tour", "%s points     $%s" % [Ui.commas(Save.points()), Ui.commas(Save.data.cash)])
	var map := TourMap.new(); _at(map, 60, 210, 800, 150); map.pick = resort; map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var list := Ui.col(8); var target: Button; var last := ""
	for i in Catalog.EVENTS.size():
		var e := Catalog.EVENTS[i]; var open := Save.unlocked(i); var m := Save.medal(e.id)
		if e.resort != last:
			last = e.resort; list.add_child(Ui.gap(6)); list.add_child(Ui.label("%s, %s" % [Catalog.RESORTS[last].name, Catalog.RESORTS[last].state], 30, Ui.SUN, "semi"))
		var b := Ui.button("%s" % e.title, func() -> void: briefing(e)); b.disabled = not open; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var r := Ui.row(8); r.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); r.grow_horizontal = Control.GROW_DIRECTION_BEGIN; r.offset_right = -30; r.offset_top = -18; r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tag := Ui.label(Catalog.TYPES[e.type].label if open else "Locked", 25, Ui.DIM, "med"); r.add_child(tag); r.add_child(_medal_dot(m)); b.add_child(r)
		b.focus_entered.connect(func() -> void: map.pick = e.resort; tag.add_theme_color_override("font_color", Ui.NAVY)); b.focus_exited.connect(func() -> void: tag.add_theme_color_override("font_color", Ui.DIM))
		list.add_child(b)
		if open and (target == null or (e.resort == resort and Save.medal(Catalog.EVENTS[i].id) < 1) or i == Save.next_event()): target = b
	var p := Ui.panel(); p.add_child(_scroll(list)); _page.add_child(p); p.set_anchors_preset(Control.PRESET_RIGHT_WIDE); p.offset_left = -740; p.offset_right = -70; p.offset_top = 60; p.offset_bottom = -60
	_foot("A bronze medal opens the next event. So do three attempts.")
	if target: _focus(target)


func _medal_dot(m: int, k := 1.0) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(32, 36) * k; c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)
		if m >= 1: c.draw_circle(Vector2(16, 18), 14, Ui.NAVY, true, -1, true); c.draw_circle(Vector2(16, 18), 12, Ui.MEDAL[m], true, -1, true); c.draw_circle(Vector2(16, 18), 7, Ui.MEDAL[m].darkened(0.2), true, -1, true)
		else: c.draw_arc(Vector2(16, 18), 11, 0, TAU, 24, Color(1, 1, 1, 0.25), 2.0, true))
	return c


func briefing(e: Dictionary) -> void:
	_open(func() -> void: season(e.resort), 0.60)
	var res: Dictionary = Catalog.RESORTS[e.resort]; var ty: Dictionary = Catalog.TYPES[e.type]
	_head(e.title, "%s     %s, %s" % [ty.label, res.name, res.state])
	var side := Ui.panel(); var v := Ui.col(12); side.add_child(v); _page.add_child(side); side.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); side.offset_left = -620; side.offset_right = -80; side.offset_top = 60
	v.add_child(Ui.wrap(res.blurb, 26, Ui.SNOW, 470)); v.add_child(Ui.gap(4))
	v.add_child(Ui.label("%s ft long     %s snow" % [Ui.commas(roundi(e.length * 3.281)), {ice = "Icy", powder = "Powder"}.get(e.get("snow", ""), "Groomed")], 28, Ui.DIM, "med"))
	var kind: String = ty.kind
	if kind in ["time", "score"]:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/par.json")); var ms := Catalog.medals(e.type, d.get(e.id, 60.0))
		for i in 3: var r := Ui.row(12); r.add_child(_medal_dot(3 - i)); r.add_child(Ui.label("%s     %s" % [Ui.MEDAL_NAME[3 - i], Ui.value(kind, ms[i])], 30, Ui.SNOW, "semi")); v.add_child(r)
	else: v.add_child(Ui.wrap("Win for gold, top three for a medal." if kind == "place" else "Outrun it. Flares you pass on the way decide the medal.", 26, Ui.SNOW, 470))
	if Save.data.best.has(e.id): v.add_child(Ui.label("Your best     %s" % Ui.value("time" if kind == "survive" else kind, Save.data.best[e.id]), 30, Ui.SUN, "semi"))
	v.add_child(Ui.label("Skis     %s" % Catalog.find(Catalog.SKIS, Save.data.ski).name, 28, Ui.DIM, "med"))
	var b := Ui.row(14); _page.add_child(b); b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); b.grow_horizontal = Control.GROW_DIRECTION_BEGIN; b.offset_right = -80; b.offset_top = -110; b.offset_bottom = -50
	var go := Ui.button("Drop in", func() -> void: Game.start(Catalog.event(e.id)), 230)
	b.add_child(Ui.button("Locker", func() -> void: locker(func() -> void: briefing(e)), 190)); b.add_child(go)
	_foot(); _focus(go)
	if not Save.data.seen.has(e.id): Save.data.seen[e.id] = true; talk(e.before, func() -> void: _focus(go))


## Plays story lines over the current page, then calls `done`.
func talk(lines: Array, done: Callable) -> void:
	_dialog_done = done; _dialog_i = 0
	var p := Ui.panel(Color(0.03, 0.07, 0.13, 0.96), 0); p.name = "Talk"; _page.add_child(p); p.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); p.offset_left = 80; p.offset_right = -80; p.offset_top = -330; p.offset_bottom = -50
	var h := Ui.row(34); p.add_child(h)
	_face = Portrait.new(); _face.custom_minimum_size = Vector2(280, 280); h.add_child(_face)
	var v := Ui.col(4); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_child(v)
	_speaker = Ui.label("", 40, Ui.SUN, "bold"); _role = Ui.label("", 24, Ui.DIM, "med"); _line = Ui.wrap("", 38, Ui.SNOW, 0, "text_m"); _line.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _line.custom_minimum_size.y = 120
	v.add_child(_speaker); v.add_child(_role); v.add_child(Ui.gap(6)); v.add_child(_line); v.add_child(Ui.label("Tap: next" if Ui.touch else "Enter: next     Esc: skip", 22, Ui.DIM, "med"))
	if Ui.touch:
		var skip := Ui.button("Skip", func() -> void: _dialog_i = _dialog.size(); _dialog_next(), 150); skip.focus_mode = Control.FOCUS_NONE; skip.size_flags_vertical = Control.SIZE_SHRINK_END; h.add_child(skip)
		_face.mouse_filter = Control.MOUSE_FILTER_PASS; p.gui_input.connect(func(e: InputEvent) -> void: if e is InputEventMouseButton and e.pressed and _dialog: _dialog_next())
	get_viewport().gui_release_focus.call_deferred()
	_dialog = lines; _dialog_show()


func _dialog_show() -> void:
	var l: Array = _dialog[_dialog_i]; var c: Dictionary = Catalog.CAST[l[0]]
	_face.who = l[0]; _speaker.text = c.name; _speaker.add_theme_color_override("font_color", Color(c.color).lightened(0.25)); _role.text = c.role; _line.text = l[1]; _typed = 0.0; _line.visible_characters = 0
	Sfx.play("ui_move", 0.7)


func _dialog_next() -> void:
	if _dialog_i < _dialog.size() and _typed < _line.text.length(): _typed = 9999.0; return
	_dialog_i += 1
	if _dialog_i < _dialog.size(): _dialog_show(); return
	_dialog = []; _page.get_node("Talk").queue_free(); _dialog_done.call()


func free_ski() -> void:
	_open(main, 0.55); _head("Free ski", "Any mountain, any discipline, endless runs")
	var st := {resort = "colorado", type = "gs", seed = randi() % 9000 + 1000}
	var v := Ui.col(16); var p := Ui.panel(); p.add_child(v); _page.add_child(p); p.position = Vector2(80, 230)
	var rs := Catalog.RESORTS.keys(); var ts: Array = ["slalom", "gs", "downhill", "skicross", "slopestyle", "freeride"]
	var blurb := Ui.wrap("", 26, Ui.DIM, 760)
	var seed_l := Ui.label("", 32, Ui.SNOW, "semi")
	var upd := func() -> void: blurb.text = Catalog.RESORTS[st.resort].blurb; seed_l.text = "Mountain #%d" % st.seed
	v.add_child(_choice("Mountain", rs.map(func(r: String) -> String: return "%s, %s" % [Catalog.RESORTS[r].name, Catalog.RESORTS[r].state]), 0, func(i: int) -> void: st.resort = rs[i]; upd.call()))
	v.add_child(_choice("Discipline", ts.map(func(t: String) -> String: return Catalog.TYPES[t].label), 1, func(i: int) -> void: st.type = ts[i]))
	v.add_child(blurb)
	var r := Ui.row(18); r.add_child(Ui.button("New mountain", func() -> void: st.seed = randi() % 9000 + 1000; upd.call(), 260)); r.add_child(seed_l); v.add_child(r); v.add_child(Ui.gap(10))
	var go := Ui.button("Drop in", func() -> void: Game.start(Catalog.custom(st.resort, st.type, st.seed)), 300); v.add_child(go)
	var d := Time.get_date_dict_from_system(); var ds := int(d.year) * 10000 + int(d.month) * 100 + int(d.day)
	v.add_child(Ui.button("Today's run: %s at %s" % [Catalog.TYPES[ts[ds % 6]].label, Catalog.RESORTS[rs[(ds / 7) % 6]].name], func() -> void: Game.start(Catalog.custom(rs[(ds / 7) % 6], ts[ds % 6], ds)), 760))
	upd.call(); _foot(); _focus(go)


func _choice(text: String, items: Array, at: int, act: Callable) -> Control:
	var r := Ui.row(18); var l := Ui.label(text, 30, Ui.SNOW, "med"); l.custom_minimum_size.x = 300; r.add_child(l)
	var st := [at]
	var b := Ui.button("", func() -> void: pass, 440); b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var show := func(d: int) -> void: st[0] = posmod(st[0] + d, items.size()); b.text = "‹   %s   ›" % items[st[0]]; if d: act.call(st[0])
	b.pressed.connect(func() -> void: show.call(1))
	b.gui_input.connect(func(e: InputEvent) -> void:
		var d := -1 if e.is_action_pressed("ui_left") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT) else (1 if e.is_action_pressed("ui_right") else 0)
		if d: Sfx.play("ui_move", 0.7); show.call(d); b.accept_event())
	show.call(0); r.add_child(b); return r


func locker(back := Callable()) -> void:
	if not back.is_valid(): back = main
	_open(func() -> void:
		if showroom: showroom.dress(Save.data.outfit, Save.data.ski)
		back.call(), 0.0)
	if showroom: showroom.frame("locker")
	_head("Locker", "$%s" % Ui.commas(Save.data.cash))
	var h := Ui.col(8); var p := Ui.panel(); p.add_child(_scroll(h)); _page.add_child(p); p.set_anchors_preset(Control.PRESET_LEFT_WIDE); p.offset_left = 80; p.offset_right = 880; p.offset_top = 230; p.offset_bottom = -140
	var first: Button
	for kind in ["skis", "outfits"]:
		h.add_child(Ui.label({skis = "Skis", outfits = "Outfits"}[kind], 34, Ui.SUN, "bold"))
		for it: Dictionary in (Catalog.SKIS if kind == "skis" else Catalog.OUTFITS):
			var slot: String = "ski" if kind == "skis" else "outfit"; var own: bool = it.id in Save.data[kind]; var on: bool = Save.data[slot] == it.id
			var b := Ui.button(it.name, func() -> void:
				if not own and not Save.buy(kind, it): Sfx.play("ui_back"); return
				Save.data[slot] = it.id; Save.store(); locker(back))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tag := "Equipped" if on else ("Owned" if own else ("Win the tour" if it.has("locked") else "$%s" % Ui.commas(it.cost)))
			var l := Ui.label(tag, 26, Ui.GREEN if on else (Ui.SNOW if own else (Ui.SUN if Save.data.cash >= it.cost and not it.has("locked") else Ui.DIM)), "semi"); b.add_child(l); l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); l.grow_horizontal = Control.GROW_DIRECTION_BEGIN; l.offset_right = -30; l.offset_top = -17
			var c := l.get_theme_color("font_color")
			b.focus_entered.connect(func() -> void:
				l.add_theme_color_override("font_color", Ui.NAVY)
				if showroom: showroom.dress(it.id if slot == "outfit" else Save.data.outfit, it.id if slot == "ski" else Save.data.ski))
			b.focus_exited.connect(func() -> void: l.add_theme_color_override("font_color", c))
			h.add_child(b)
			if kind == "skis":
				var s := Ui.row(26)
				for q in [["Grip", it.grip], ["Glide", it.glide], ["Air", it.air], ["Powder", it.powder]]: s.add_child(_stat(q[0], q[1]))
				h.add_child(Ui.label("   " + it.text, 23, Ui.DIM)); h.add_child(s); h.add_child(Ui.gap(6))
			if on and first == null: first = b
	_foot("Select to buy or equip"); if first: _focus(first)


func _stat(n: String, v: float) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(160, 34)
	c.draw.connect(func() -> void:
		c.draw_string(Ui.font("med"), Vector2(14, 16), n, 0, -1, 20, Ui.DIM); c.draw_rect(Rect2(14, 23, 140, 6), Color(1, 1, 1, 0.14)); c.draw_rect(Rect2(14, 23, 140 * clampf((v - 0.7) / 0.9, 0.05, 1.0), 6), Ui.SKY))
	return c


func records() -> void:
	_open(main, 0.72); _head("Records", "Career bests and season totals")
	var g := GridContainer.new(); g.columns = 4; g.add_theme_constant_override("h_separation", 44); g.add_theme_constant_override("v_separation", 8)
	for t in ["Event", "Discipline", "Best", "Medal"]: g.add_child(Ui.label(t, 26, Ui.DIM, "semi"))
	for e in Catalog.EVENTS:
		var kind: String = Catalog.TYPES[e.type].kind
		g.add_child(Ui.label(e.title, 28, Ui.SNOW, "semi")); g.add_child(Ui.label(Catalog.TYPES[e.type].label, 26, Ui.DIM, "med"))
		g.add_child(Ui.label(Ui.value("time" if kind == "survive" else kind, Save.data.best[e.id]) if Save.data.best.has(e.id) else "-", 28, Ui.SNOW, "med")); g.add_child(_medal_dot(Save.medal(e.id)))
	var p := Ui.panel(); var sc := _scroll(g); sc.focus_mode = Control.FOCUS_ALL; p.add_child(sc); _at(p, 80, 210, 760, 140)
	var s: Dictionary = Save.data.stats; var v := Ui.col(14); var q := Ui.panel(); q.add_child(v); _page.add_child(q); q.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); q.offset_left = -700; q.offset_right = -80; q.offset_top = 210
	for x in [["Runs", Ui.commas(int(s.runs))], ["Distance", "%.1f miles" % (s.distance / 1609.3)], ["Top speed", "%s %s" % [Ui.speed(s.top), Ui.speed_unit().to_lower()]], ["Longest air", "%.1f seconds" % s.air], ["Wipeouts", Ui.commas(int(s.crashes))]]:
		var r := Ui.row(); var a := Ui.label(x[0], 30, Ui.DIM, "med"); a.custom_minimum_size.x = 260; r.add_child(a); r.add_child(Ui.label(x[1], 34, Ui.SNOW, "bold")); v.add_child(r)
	_foot(); _focus(sc)


func settings(back: Callable, tab := "Graphics") -> void:
	_open(func() -> void: Settings.store(); back.call(), 0.72); _head("Settings")
	var tabs := Ui.row(8); tabs.position = Vector2(84, 170); _page.add_child(tabs)
	for t in ["Graphics", "Audio", "Gameplay", "Controls"]:
		var b := Ui.button(t, func() -> void: Settings.store(); settings(back, t), 190); b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		if t == tab: b.add_theme_stylebox_override("normal", Ui.box(Color("2a5f9e"), 0.14, 11))
		tabs.add_child(b)
	var v := Ui.col(12); var p := Ui.panel(); p.add_child(_scroll(v)); _page.add_child(p); p.set_anchors_preset(Control.PRESET_LEFT_WIDE); p.offset_left = 80; p.offset_right = 1000; p.offset_top = 260; p.offset_bottom = -140
	var S := Settings
	var put := func(k: String) -> Callable: return func(x: Variant) -> void: S.set(k, x); S.apply(); S.store()
	match tab:
		"Graphics":
			v.add_child(_choice("Quality", S.PRESETS, S.preset, func(i: int) -> void: S.preset = i; S.tuned = true; S.apply(); S.store()))
			if not Ui.touch: v.add_child(_toggle("Full screen", S.fullscreen, put.call("fullscreen"))); v.add_child(_toggle("Vertical sync", S.vsync, put.call("vsync")))
			var caps := [0, 30, 60, 120, 144]; v.add_child(_choice("Frame rate limit", ["None", "30", "60", "120", "144"], maxi(caps.find(S.fps_cap), 0), func(i: int) -> void: S.fps_cap = caps[i]; S.apply(); S.store()))
			v.add_child(_toggle("Automatic resolution", S.dynamic, func(x: bool) -> void: S.dynamic = x; S.apply(); S.store())); v.add_child(_toggle("Show frame rate", S.show_fps, put.call("show_fps")))
			v.add_child(Ui.wrap("Automatic resolution lowers 3D detail for a moment when the frame rate drops. Tree, snow and shadow changes apply from the next run.", 22, Ui.DIM, 800))
		"Audio":
			for x in [["Master volume", "master"], ["Music", "music"], ["Effects", "effects"]]: v.add_child(_slider(x[0], S.get(x[1]), put.call(x[1])))
		"Gameplay":
			v.add_child(_choice("Speed units", ["Miles per hour", "Kilometers per hour"], 0 if S.mph else 1, func(i: int) -> void: S.mph = i == 0; S.store()))
			v.add_child(_toggle("Landing assist", S.assist, put.call("assist"))); v.add_child(_choice("Gate colors", ["Red and blue", "Orange and purple"], S.gate_palette, func(i: int) -> void: S.gate_palette = i; S.store()))
			v.add_child(_slider("Camera shake", S.shake, put.call("shake"))); v.add_child(_slider("Speed zoom", S.fov_scale, put.call("fov_scale")))
			v.add_child(Ui.gap(12)); var rb := Ui.button("Erase career", func() -> void: pass, 300); rb.pressed.connect(func() -> void:
				if rb.text == "Erase career": rb.text = "Press again to erase"
				else: Save.reset(); rb.text = "Career erased"; rb.disabled = true)
			v.add_child(rb)
		"Controls" when Ui.touch:
			for x in [["Left thumb, sideways", "Steer, spin in the air"], ["Left thumb, up", "Tuck, front flip"], ["Left thumb, down", "Brake, back flip"], ["JUMP", "Hold, then release"], ["FLOW", "Spend Flow on speed"], ["MUTE, SAFETY, JAPAN, TAIL", "Grabs in the air"], ["VIEW, BACK", "Change camera, look back"]]:
				var r := Ui.row(18); var l := Ui.label(x[0], 30, Ui.SNOW, "med"); l.custom_minimum_size.x = 420; r.add_child(l); r.add_child(Ui.label(x[1], 30, Ui.DIM, "med")); v.add_child(r)
			v.add_child(Ui.wrap("The on-screen controls hide while you use a gamepad. Left stick steers, right trigger tucks, left trigger brakes, A jumps, X Y B and LB grab, RB uses Flow.", 22, Ui.DIM, 800))
		"Controls":
			for a: String in S.ACTIONS:
				var r := Ui.row(18); var l := Ui.label(S.ACTIONS[a][0], 30, Ui.SNOW, "med"); l.custom_minimum_size.x = 420; r.add_child(l)
				var b := Ui.button(S.key_name(a), func() -> void: pass, 300); b.pressed.connect(func() -> void: _binding = a; b.text = "Press a key"; b.release_focus()); r.add_child(b); v.add_child(r)
			v.add_child(Ui.wrap("Arrow keys also steer. Gamepad: left stick steers, right trigger tucks, left trigger brakes, A jumps, X Y B and LB grab, RB uses Flow.", 22, Ui.DIM, 800))
			v.add_child(Ui.button("Reset controls", func() -> void: S.keys = {}; S.bind_all(); S.store(); settings(back, "Controls"), 300))
	_foot(); _focus(tabs.get_child(["Graphics", "Audio", "Gameplay", "Controls"].find(tab)))


func _toggle(t: String, on: bool, act: Callable) -> Control: return _choice(t, ["Off", "On"], 1 if on else 0, func(i: int) -> void: act.call(i == 1))


func _slider(t: String, val: float, act: Callable) -> Control:
	var r := Ui.row(18); var l := Ui.label(t, 30, Ui.SNOW, "med"); l.custom_minimum_size.x = 300; r.add_child(l)
	var s := HSlider.new(); s.max_value = 1.0; s.step = 0.05; s.value = val; s.custom_minimum_size = Vector2(420, 40); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; r.add_child(s)
	var n := Ui.label("%d" % roundi(val * 100), 30, Ui.DIM, "med"); r.add_child(n)
	s.value_changed.connect(func(x: float) -> void: n.text = "%d" % roundi(x * 100); act.call(x)); return r


func credits() -> void:
	_open(main, 0.72); _head("Credits")
	var p := Ui.panel(); var v := Ui.col(14); p.add_child(v); _page.add_child(p); p.position = Vector2(80, 200)
	v.add_child(Ui.wrap("Bluebird Descent is a work of fiction. Its resorts, people and companies are invented.", 28, Ui.SNOW, 1000))
	for x in [["Produced by", "Shmehade321"], ["Built with", "Godot Engine 4.8 (MIT license)"], ["Trees, skies, textures", "Poly Haven (CC0)"], ["Skier's body", "Based on MakeHuman (CC0)"], ["Mountain ranges", "USGS elevation data, via Terrain Tiles on AWS"], ["Typefaces", "Barlow and Barlow Condensed by Jeremy Tribby (SIL Open Font License)"], ["Map data", "Natural Earth (public domain)"], ["Everything else", "Original work, generated by scripts for this game"]]:
		var r := Ui.row(); var a := Ui.label(x[0], 26, Ui.DIM, "med"); a.custom_minimum_size.x = 320; r.add_child(a); r.add_child(Ui.label(x[1], 28, Ui.SNOW, "semi")); v.add_child(r)
	_foot(); _focus(_page.get_child(-1))
	for c in _page.get_children(): if c is Button: _focus(c)


# ---------------------------------------------------------------- during and after a run

func pause(run: Run) -> void:
	_open(Game.resume, 0.62); _head("Paused", run.spec.title)
	var v := Ui.col(10); v.position = Vector2(84, 300); _page.add_child(v)
	var first := Ui.button("Resume", Game.resume, 380); v.add_child(first)
	v.add_child(Ui.button("Restart run", Game.restart, 380)); v.add_child(Ui.button("Settings", func() -> void: settings(func() -> void: pause(run)), 380)); v.add_child(Ui.button("Leave the mountain", func() -> void: Game.to_menu(run.spec.resort if not run.spec.get("custom", false) else ""), 380))
	_focus(first)


func results(run: Run, r: Dictionary) -> void:
	var spec := run.spec; var story: bool = not spec.get("custom", false)
	var leave := func() -> void: Game.to_menu(spec.resort if story else "free")
	_open(leave, 0.50)
	if r.caught:
		_head("Buried", "The slide caught you."); _result_buttons(run, leave, false); return
	_head({3: "Gold", 2: "Silver", 1: "Bronze", 0: "Finished"}[r.medal], spec.title)
	var p := Ui.panel(); var v := Ui.col(12); p.add_child(v); _page.add_child(p); p.position = Vector2(80, 230); p.custom_minimum_size.x = 760
	var top := Ui.row(20); var dot := _medal_dot(r.medal, 2.9); top.add_child(dot)
	var tv := Ui.col(-8); tv.add_child(Ui.label(Ui.value("time" if r.kind == "survive" else r.kind, r.value), 96, Ui.SNOW, "head")); top.add_child(tv)
	if r.best: tv.add_child(Ui.label("New personal best" if r.previous != null else "First time on the board", 28, Ui.GREEN, "semi"))
	elif r.previous != null: tv.add_child(Ui.label("Best  %s" % Ui.value("time" if r.kind == "survive" else r.kind, r.previous), 28, Ui.DIM, "semi"))
	v.add_child(top)
	var rows := []
	if r.kind == "time" and r.gates: rows.append(["Gates", "%d of %d%s" % [r.gates - r.missed, r.gates, "   +%.0f s penalty" % r.penalty if r.penalty > 0.0 else ""]])
	if r.kind == "place": rows.append(["Time", Ui.clock(r.time)])
	if r.ring_total: rows.append(["Rings" if r.kind == "score" else "Flares", "%d of %d" % [r.rings, r.ring_total]])
	rows.append(["Top speed", "%s %s" % [Ui.speed(r.top), Ui.speed_unit().to_lower()]]); rows.append(["Wipeouts", str(r.crashes)]); rows.append(["Prize money", "$%s" % Ui.commas(r.cash)])
	for x in rows: var h := Ui.row(); var a := Ui.label(x[0], 30, Ui.DIM, "med"); a.custom_minimum_size.x = 260; h.add_child(a); h.add_child(Ui.label(x[1], 32, Ui.SNOW, "semi")); v.add_child(h)
	if r.marks:
		var m := Ui.row(26); for i in 3: m.add_child(_medal_dot(3 - i)); m.add_child(Ui.label(Ui.value(r.kind, r.marks[i]), 28, Ui.DIM, "med"))
		v.add_child(m)
	Sfx.music("win" if r.medal >= 1 else "music_menu", 0.8)
	var go := _result_buttons(run, leave, story and r.medal >= 1)
	var key: String = spec.id + "_after"
	if story and r.medal >= 1 and not Save.data.seen.has(key):
		Save.data.seen[key] = true; Save.store()
		talk(spec.after, func() -> void: if spec.id == "fin_2": ending() else: _focus(go))


func _result_buttons(run: Run, leave: Callable, next: bool) -> Button:
	var b := Ui.row(14); _page.add_child(b); b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT); b.grow_horizontal = Control.GROW_DIRECTION_BEGIN; b.offset_right = -80; b.offset_top = -110; b.offset_bottom = -50
	b.add_child(Ui.button("Leave", leave, 170)); var again := Ui.button("Ski it again", Game.restart, 240); b.add_child(again)
	var i := -1
	for k in Catalog.EVENTS.size(): if Catalog.EVENTS[k].id == run.spec.id: i = k
	var f := again
	if next and i >= 0 and i < Catalog.EVENTS.size() - 1: f = Ui.button("Next event", func() -> void: Game.to_menu(Catalog.EVENTS[i + 1].id), 240); b.add_child(f)
	elif run.spec.get("custom", false): f = Ui.button("Another mountain", func() -> void: Game.start(Catalog.custom(run.spec.resort, run.spec.type, randi() % 9000 + 1000)), 300); b.add_child(f)
	_focus(f); return f


func ending() -> void:
	_open(func() -> void: Game.to_menu(""), 0.80)
	var v := Ui.col(16); _page.add_child(v); v.set_anchors_and_offsets_preset(Control.PRESET_CENTER); v.grow_horizontal = Control.GROW_DIRECTION_BOTH; v.grow_vertical = Control.GROW_DIRECTION_BOTH
	for x in [["FIRST CHAIR, FORTY-SECOND WINTER", 96, Ui.SUN, "head"], ["Bluebird Basin stayed two lifts, one lodge, and nobody's residences.", 34, Ui.SNOW, "text"], ["June Okafor runs the ski school. Dax Mercer teaches the rope tow. He makes them keep their hands up.", 34, Ui.SNOW, "text"], ["Wren still gets first tracks.", 34, Ui.SNOW, "text_m"], ["The Tour Champion outfit is in your locker. Thank you for playing.", 28, Ui.DIM, "med"]]:
		var l := Ui.label(x[0], x[1], x[2], x[3]); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(l)
	var b := Ui.button("Back to the lodge", func() -> void: Game.to_menu(""), 320); b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; v.add_child(b); _focus(b)
