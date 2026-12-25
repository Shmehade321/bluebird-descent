extends Node
## Drives the real game for checks. --probe=shots:<event|menu>:<out dir>:<t1,t2,...> or --probe=bench:<event>:<out file>

var _out := ""
var _cold: Array[Shader] = []
var _wear: PackedStringArray = []       # outfit and skis for the shots

func begin(arg: String) -> void:
	Save.path = "user://probe_%s.json" % arg.md5_text().left(8); Save.data = Save.fresh(); Settings.path = Save.path.replace(".json", ".cfg"); Run.ghosts = Save.path.replace(".json", "_ghosts")
	var p := arg.split("|")
	match p[0]:
		"shots":
			if p.size() > 4: _wear = p[4].split(",")
			_shots(p[1], p[2], p[3])
		"bench": _bench(p[1], p[2])
		"smooth": _smooth(p[1], p[2])
		"pages": _pages(p[1])
		"gallery": _gallery(p[1])
		"seq": _seq(p[1], p[2], float(p[3]), int(p[4]), float(p[5]) if p.size() > 5 else 0.05)
		"play", "unit":
			var t: Node = load("res://tests/%s.gd" % p[0]).new(); add_child(t); t.begin(p[1], p[2] if p.size() > 2 else "")


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [_out, name], 0.9)


func _go(id: String) -> void:
	var spec := Catalog.event(id)
	if spec.is_empty(): var q := id.split("-"); spec = Catalog.custom(q[0], q[1], int(q[2]))
	Save.data.ski = "blue" if spec.type == "freeride" else "speed"
	if _wear.size() == 2: Save.data.outfit = _wear[0]; Save.data.ski = _wear[1]
	await Game.start(spec, true)


## Times are seconds of racing; "i2" means 2 seconds into the intro, "end" the results page.
## "far:20", "helmet:20", "back:20" and "pause:20" change the view at that time. "air:20" waits for the first jump with a trick after it.
func _shots(id: String, out: String, times: String) -> void:
	_out = out; Settings.dynamic = false      # a sped-up clock looks like slow frames and would blur the picture
	await _go(id)
	for word in times.split(","):
		var t := word.get_slice(":", word.get_slice_count(":") - 1); var how := word.get_slice(":", 0) if ":" in word else ""
		if t.begins_with("i"): await get_tree().create_timer(maxf(float(t.substr(1)) - Game.run._t, 0.01)).timeout
		elif t == "end":
			if Game.run.phase == Run.Phase.INTRO: Game.run.start_countdown()
			Engine.time_scale = 4.0
			while Game.menu == null: await get_tree().process_frame
			Engine.time_scale = 1.0; await get_tree().create_timer(1.2).timeout
		else:
			if Game.run.phase == Run.Phase.INTRO: Game.run.start_countdown()
			while Game.run.time < float(t) and Game.menu == null:
				Engine.time_scale = 4.0 if Game.run.phase == Run.Phase.COUNT or Game.run.time < float(t) - 1.5 else 1.0
				await get_tree().process_frame
			Engine.time_scale = 1.0
		match how:
			"far", "helmet":
				Game.run.cam.view = ChaseCam.View.FAR if how == "far" else ChaseCam.View.HELMET; Game.run.cam.snap(Game.run.me.sim, Game.run.me.sim.pos)
				await get_tree().create_timer(0.8).timeout
			"back": Input.action_press("look_back"); await get_tree().create_timer(0.2).timeout
			"pause": Game.pause(); await get_tree().create_timer(0.4).timeout
			"air":
				var sim := Game.run.me.sim
				while Game.menu == null and not (sim.state == SkiSim.State.AIR and sim.airtime > 0.45 and absf(sim.spin) + absf(sim.flip) > 100.0): await get_tree().process_frame
		await _snap("%s_%s" % [id, word.replace(":", "")])
		if how == "back": Input.action_release("look_back")
		if how == "pause": Game.resume()
		if how in ["far", "helmet"]: Game.run.cam.view = ChaseCam.View.CHASE; Game.run.cam.snap(Game.run.me.sim, Game.run.me.sim.pos)
	get_tree().quit()


func _bench(id: String, out: String) -> void:
	Settings.vsync = false; Settings.dynamic = "--dynamic" in OS.get_cmdline_user_args(); Settings.fps_cap = 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--preset="): Settings.preset = int(a.trim_prefix("--preset="))
		if a.begins_with("--size="): var w := a.trim_prefix("--size=").split("x"); get_window().size = Vector2i(int(w[0]), int(w[1]))
	Settings.apply()
	if "--cold" in OS.get_cmdline_user_args():               # changed source defeats every shader cache, like a first launch
		for f in DirAccess.get_files_at("res://src/shaders"):
			if f.ends_with(".gdshader"): var sh: Shader = load("res://src/shaders/" + f); _cold.append(sh); sh.code += "\nuniform float cold_%d;\n" % Time.get_ticks_usec()
	var t0 := Time.get_ticks_msec()
	await _go(id)
	var load_ms := Time.get_ticks_msec() - t0
	Game.run.start_countdown()
	while Game.run.phase != Run.Phase.RACE: await get_tree().process_frame
	var ft := PackedFloat32Array(); var last := Time.get_ticks_usec(); var draws := 0; var prims := 0; var mem := 0; var vmem := 0
	while Game.run and Game.run.time < 20.0 and Game.run.phase == Run.Phase.RACE:
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); ft.append((now - last) / 1000.0); last = now
		if ft[-1] > 60.0: print("HITCH %.0f ms at %.2f s, state %d" % [ft[-1], Game.run.time, Game.run.me.sim.state])
		draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); prims = maxi(prims, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		vmem = maxi(vmem, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)); mem = maxi(mem, OS.get_static_memory_usage())
	ft.sort(); var n := ft.size(); var sum := 0.0
	for f in ft: sum += f
	var line := "%s preset=%s %s %s api=%s | avg %.1f fps, median %.2f ms, p99 %.2f ms, worst %.1f ms | draws %d tris %dk vram %d MB heap %d MB load %d ms scale %.2f" % [id, Settings.PRESETS[Settings.preset], RenderingServer.get_video_adapter_name(), get_window().size, RenderingServer.get_video_adapter_api_version().left(24), n * 1000.0 / sum, ft[n / 2], ft[int(n * 0.99)], ft[n - 1], draws, prims / 1000, vmem / 1048576, mem / 1048576, load_ms, Settings.res_scale]
	print(line)
	var f := FileAccess.open(out, FileAccess.READ_WRITE if FileAccess.file_exists(out) else FileAccess.WRITE); f.seek_end(); f.store_line(line); f.close()
	get_tree().quit()


## Switches single costs off to find what a frame spends: --off=msaa,glow,shadow,trees,spray,flakes,hud,post --scale=0.7
func _strip() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scale="): Settings.dynamic = false; get_window().scaling_3d_scale = float(a.trim_prefix("--scale="))
		if not a.begins_with("--off="): continue
		var off := a.trim_prefix("--off=").split(","); var run := Game.run
		if "msaa" in off: get_window().msaa_3d = Viewport.MSAA_DISABLED
		if "glow" in off: run.get_node("Env").environment.glow_enabled = false
		if "shadow" in off: run.get_node("Sun").shadow_enabled = false
		if "hud" in off: run.hud.visible = false
		if "lens" in off: run.hud._lens.visible = false
		if "gauge" in off: run.hud._gauge.modulate.a = 0.0
		if "bar" in off: run.hud._bar.modulate.a = 0.0
		if "flakes" in off and run.flakes: run.flakes.visible = false
		if "views" in off: for r in run.racers: r.view.visible = false; r.spray.visible = false
		if "trees" in off: for m in run.mountain.find_children("*", "MultiMeshInstance3D", true, false): m.visible = false


## What a player sees, with the settings a player has: vertical sync, automatic resolution and all. Writes one JSON line per run and a frame log.
## "judder" is how far the motion shown strays from the time the frame was on screen. Zero is perfectly even.
func _smooth(id: String, out: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--preset="): Settings.preset = int(a.trim_prefix("--preset=")); Settings.apply()
	await get_tree().create_timer(1.5).timeout
	await _go(id)
	_strip(); var secs := 25.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="): secs = float(a.trim_prefix("--secs="))
		if a.begins_with("--cap="): Engine.max_fps = int(a.trim_prefix("--cap="))   # 0 is the old, unpaced behaviour
		if a.begins_with("--jitterfix="): Engine.physics_jitter_fix = float(a.trim_prefix("--jitterfix="))
	var hz := DisplayServer.screen_get_refresh_rate(); hz = hz if hz > 1.0 else 60.0
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, "--timers" in OS.get_cmdline_user_args())      # the timers make the Mac wait for its graphics chip
	var ticks := float(Engine.physics_ticks_per_second); var log := PackedStringArray(["phase,ms,shown_ms,scale,cpu_ms,gpu_ms,game_ms,draw_ms"])
	var mark := [0, 0, 0]          # when the frame began, when the game had finished with it, when it was drawn
	RenderingServer.frame_pre_draw.connect(func() -> void: mark[1] = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: mark[2] = Time.get_ticks_usec())
	var n := 0; var late := 0; var hitch := 0; var err := 0.0; var worst := 0.0; var early := 0.0; var lo := 1.0; var sum := 0.0; var moves := 0; var total := 0.0; var cpu := 0.0; var gpu := 0.0
	var last := Time.get_ticks_usec(); var shown := Engine.get_physics_frames() + Engine.get_physics_interpolation_fraction(); var scale := Settings.res_scale
	while Game.run and Game.run.time < secs and Game.run.phase <= Run.Phase.RACE:
		if Game.run.phase == Run.Phase.INTRO and Game.run._t > 3.0: Game.run.start_countdown()
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); var ms := (now - last) / 1000.0; last = now
		var s := Engine.get_physics_frames() + Engine.get_physics_interpolation_fraction(); var step := (s - shown) * 1000.0 / ticks; shown = s
		var c := RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(); var g := RenderingServer.viewport_get_measured_render_time_gpu(vp)
		log.append("%d,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f" % [Game.run.phase, ms, step, Settings.res_scale, c, g, (mark[1] - mark[0]) / 1000.0, (mark[2] - mark[1]) / 1000.0]); mark[0] = now
		if Game.run.phase != Run.Phase.RACE: early = maxf(early, ms); continue
		var want := maxf(roundf(ms * hz / 1000.0), 1.0) * 1000.0 / hz
		n += 1; total += ms; worst = maxf(worst, ms); err += (step - want) * (step - want); late += int(ms > 1500.0 / hz); hitch += int(ms > 50.0); cpu += c; gpu += g
		sum += Settings.res_scale; lo = minf(lo, Settings.res_scale); moves += int(scale != Settings.res_scale); scale = Settings.res_scale
	var r := {event = id, preset = Settings.PRESETS[Settings.preset], gpu = RenderingServer.get_video_adapter_name(), size = "%dx%d" % [get_window().size.x, get_window().size.y], hz = hz, fps = snappedf(n * 1000.0 / total, 0.1), late_pct = snappedf(late * 100.0 / n, 0.01), hitches = hitch, worst_ms = snappedf(worst, 0.1), worst_before_start_ms = snappedf(early, 0.1), judder_ms = snappedf(sqrt(err / n), 0.01), scale_avg = snappedf(sum / n, 0.01), scale_min = snappedf(lo, 0.01), scale_changes = moves, cpu_ms = snappedf(cpu / n, 0.01), gpu_ms = snappedf(gpu / n, 0.01)}
	print("SMOOTH ", JSON.stringify(r))
	var f := FileAccess.open(out + ".json", FileAccess.READ_WRITE if FileAccess.file_exists(out + ".json") else FileAccess.WRITE); f.seek_end(); f.store_line(JSON.stringify(r)); f.close()
	FileAccess.open("%s_%s.csv" % [out, id], FileAccess.WRITE).store_string("\n".join(log))
	get_tree().quit()


func _pages(out: String) -> void:
	_out = out
	Save.data.cash = 5000; Save.data.medals = {home_1 = 3, home_2 = 2, vt_1 = 1}; Save.data.best = {home_1 = 2100.0, home_2 = 66.2, vt_1 = 55.3}
	Game.to_menu("")
	await get_tree().create_timer(4.0).timeout
	var m := Game.menu
	for x in [["main", func() -> void: m.main()], ["season", func() -> void: m.season("vermont")], ["talk", func() -> void: m.briefing(Catalog.EVENTS[3])], ["free", func() -> void: m.free_ski()], ["locker", func() -> void: m.locker()], ["records", func() -> void: m.records()], ["settings", func() -> void: m.settings(m.main)], ["controls", func() -> void: m.settings(m.main, "Controls")], ["credits", func() -> void: m.credits()], ["ending", func() -> void: m.ending()]]:
		x[1].call(); await get_tree().create_timer(1.6).timeout; await _snap("page_" + x[0])
	get_tree().quit()


## Every menu page for the README, with a career part way through the season.
func _gallery(out: String) -> void:
	_out = out
	var best := {home_1 = 4150.0, home_2 = 64.8, vt_1 = 54.1, vt_2 = 77.9, vt_3 = 1.0, mi_1 = 5320.0, mi_2 = 51.6, mi_3 = 2.0, ut_1 = 6480.0}
	Save.data.medals = {home_1 = 3, home_2 = 3, vt_1 = 2, vt_2 = 3, vt_3 = 3, mi_1 = 2, mi_2 = 1, mi_3 = 2, ut_1 = 3}; Save.data.best = best
	Save.data.merge({cash = 6250, skis = ["rental", "edge", "twin", "fat"], outfits = ["home", "pine", "retro"], ski = "twin", stats = {runs = 41, crashes = 17, top = 34.4, air = 2.7, distance = 39800.0}}, true)
	Game.to_menu("")
	await get_tree().create_timer(4.0).timeout
	var m := Game.menu
	var pages := {main = m.main, season = m.season.bind("utah"), briefing = m.briefing.bind(Catalog.EVENTS[9]), free_ski = m.free_ski, records = m.records, credits = m.credits}
	for t in ["Graphics", "Audio", "Gameplay", "Controls"]: pages["settings_" + t.to_lower()] = m.settings.bind(m.main, t)
	for k: String in pages:
		if k == "briefing": m.briefing(Catalog.EVENTS[9]); await get_tree().create_timer(2.6).timeout; await _snap("menu_story"); Save.data.seen[Catalog.EVENTS[9].id] = true
		pages[k].call(); await get_tree().create_timer(1.6).timeout; await _snap("menu_" + k)
	m.locker(); await get_tree().create_timer(3.0).timeout
	for it: Dictionary in Catalog.SKIS + Catalog.OUTFITS:
		for b: Button in m._page.find_children("*", "Button", true, false): if b.text == it.name: b.grab_focus()
		await get_tree().create_timer(1.3).timeout; await _snap("locker_" + it.id)
	get_tree().quit()


## A strip of frames 1/20 s apart, for spotting popping, flicker and seams in motion.
func _seq(id: String, out: String, from: float, n: int, step: float) -> void:
	_out = out; Settings.dynamic = false
	await _go(id)
	Game.run.start_countdown()
	while Game.run.time < from:
		Engine.time_scale = 4.0 if Game.run.time < from - 1.0 else 1.0
		await get_tree().process_frame
	for i in n:
		var t := from + i * step
		Engine.time_scale = 0.12
		while Game.run.time < t: await get_tree().process_frame
		await _snap("%s_seq%02d" % [id, i])
	get_tree().quit()
