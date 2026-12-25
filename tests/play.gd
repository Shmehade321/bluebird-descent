extends Node
## Plays the game as a person would: every action goes in as a key event, menus included.
## --probe=play|story  the opening of the season, with pause, restart and rebinding
## --probe=play|run|<event>  one event on the keyboard
## --probe=play|touch|<event>  one event with fingers on the phone controls

var fails := 0
var _down := {}
var _pilot := Bot.new(0.92)
var _seen_tutorial := {}


func check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok: fails += 1


func key(code: int, on: bool) -> void:
	if _down.get(code, false) == on: return
	_down[code] = on
	var e := InputEventKey.new(); e.physical_keycode = code; e.keycode = code; e.pressed = on
	Input.parse_input_event(e)


func tap(code: int) -> void:
	key(code, true); await frames(3); key(code, false); await frames(3)


func frames(n: int) -> void: for i in n: await get_tree().process_frame


func until(what: String, cond: Callable, limit := 40.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > limit * 1000.0: check(false, "timed out waiting for " + what); return false
		await get_tree().process_frame
	return true


func ready_now() -> bool: return not Game._busy


func focus_text() -> String:
	var f := get_viewport().gui_get_focus_owner()
	return f.text if f is Button else str(f)


## Holds real keys to match what the bot wants, on or off like a keyboard.
func steer() -> void:
	var c := _pilot.think(Game.run.me.sim, get_physics_process_delta_time())
	var air := Game.run.me.sim.state == SkiSim.State.AIR
	key(KEY_A, c.steer < -0.3); key(KEY_D, c.steer > 0.3)
	key(KEY_W, c.tuck or (air and c.pitch < -0.5)); key(KEY_S, c.brake or (air and c.pitch > 0.5))
	key(KEY_SPACE, c.jump); key(KEY_E, c.flow)
	for i in 4: key([KEY_J, KEY_K, KEY_L, KEY_I][i], c.grab == i + 1)


func ski_until(cond: Callable) -> void:
	while Game.run and Game.run.phase == Run.Phase.RACE and not cond.call():
		steer()
		if Game.run.tutorial: _seen_tutorial[Game.run.tutorial._i] = true
		await get_tree().physics_frame
	for k in _down.keys(): key(k, false)


func begin(what: String, id: String) -> void:
	Engine.time_scale = 6.0; Engine.max_physics_steps_per_frame = 64
	if what == "story": await _story()
	elif what == "touch": Ui.touch = true; await _touch(id)
	else: await _run(id)
	print("PLAY %s %s: %s" % [what, id, "all passed" if fails == 0 else "%d FAILED" % fails])
	get_tree().quit(0 if fails == 0 else 1)


func _drop_in() -> void:
	await until("run", func() -> bool: return Game.run != null and ready_now())
	await frames(3)
	await get_tree().create_timer(0.7).timeout
	await tap(KEY_SPACE)
	check(Game.run.phase == Run.Phase.COUNT, "space skips the fly-over")
	await until("start", func() -> bool: return Game.run.phase == Run.Phase.RACE)


func _story() -> void:
	Game.to_menu("")
	await until("menu", func() -> bool: return Game.menu != null and ready_now()); await frames(5)
	check(focus_text() == "Start the season", "title focuses Start the season (%s)" % focus_text())
	for i in 3: await tap(KEY_DOWN)
	check(focus_text() == "Locker", "arrow keys move the menu focus (%s)" % focus_text())
	for i in 3: await tap(KEY_UP)
	await tap(KEY_ENTER)
	check(Game.menu._dialog.size() > 0, "first event opens with its story scene")
	var n := 0
	while Game.menu._dialog and n < 60: await tap(KEY_ENTER); n += 1
	await frames(4); check(focus_text() == "Drop in", "story ends on Drop in (%s)" % focus_text())
	await tap(KEY_ENTER)
	await _drop_in()
	await ski_until(func() -> bool: return Game.run.time > 12.0)
	await tap(KEY_ESCAPE)
	check(get_tree().paused and Game.menu != null, "escape pauses")
	var t := Game.run.time; var at := Game.run.me.sim.pos; await frames(40)
	check(Game.run.time == t and Game.run.me.sim.pos == at, "nothing moves while paused")
	await tap(KEY_ESCAPE); check(not get_tree().paused and Game.menu == null, "escape resumes")
	await ski_until(func() -> bool: return Game.run.time > 14.0)
	var v := Game.run.cam.view; await tap(KEY_C); check(Game.run.cam.view != v, "C changes the camera"); await tap(KEY_C); await tap(KEY_C)
	key(KEY_B, true); await frames(3); check(Game.run.cam.back, "B looks back"); key(KEY_B, false)
	Game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT); await frames(3)
	check(get_tree().paused, "losing window focus pauses"); await tap(KEY_ENTER); check(not get_tree().paused, "Resume button resumes")
	await tap(KEY_R); await until("restart", func() -> bool: return ready_now() and Game.run != null and Game.run.phase >= Run.Phase.COUNT)
	check(Game.run.time < 1.0, "R restarts from the top")
	await until("start", func() -> bool: return Game.run.phase == Run.Phase.RACE)
	await ski_until(func() -> bool: return false)
	await until("results", func() -> bool: return Game.menu != null)
	check(_seen_tutorial.size() >= 5, "tutorial moved through its steps (%d of 6)" % _seen_tutorial.size())
	check(Save.medal("home_1") >= 1, "medal saved for the first event (%d)" % Save.medal("home_1"))
	check(Save.data.cash > 0, "prize money paid ($%d)" % Save.data.cash)
	n = 0
	while Game.menu._dialog and n < 60: await tap(KEY_ENTER); n += 1
	await frames(4); check(focus_text() == "Next event", "results lead to the next event (%s)" % focus_text())
	await tap(KEY_ENTER); await until("briefing", func() -> bool: return Game.run == null and Game.menu != null and ready_now()); await frames(4)
	n = 0
	while Game.menu._dialog and n < 60: await tap(KEY_ENTER); n += 1
	check(Save.data.seen.has("home_2") and Save.unlocked(1) and not Save.unlocked(2), "second event is open, third is locked")
	await _rebind()
	for page in ["free_ski", "locker", "records", "credits", "ending"]: Game.menu.call(page); await frames(4)
	for tab in ["Graphics", "Audio", "Gameplay", "Controls"]: Game.menu.settings(Game.menu.main, tab); await frames(4)
	await tap(KEY_ESCAPE); check(focus_text().begins_with("Continue"), "escape backs out to the title (%s)" % focus_text())
	var node0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT); var ob0 := Performance.get_monitor(Performance.OBJECT_COUNT)
	for i in 3: Game.start(Catalog.event("vt_1")); await frames(2); await until("run", ready_now); Game.to_menu(""); await frames(2); await until("menu", ready_now)
	await frames(10)
	var node1 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT); var ob1 := Performance.get_monitor(Performance.OBJECT_COUNT)
	check(node1 <= node0 + 5 and ob1 < ob0 + 150 and Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0, "nothing left behind after three runs (nodes %d to %d, objects %d to %d, orphans %d)" % [node0, node1, ob0, ob1, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])


func _rebind() -> void:
	Game.menu.settings(Game.menu.main, "Controls"); await frames(4)
	Game.menu._binding = "jump"; get_viewport().gui_release_focus(); await tap(KEY_UP)
	check(Settings.keys.get("jump") == KEY_UP, "jump can move to another key")
	key(KEY_UP, true); await frames(3)
	check(Input.is_action_pressed("jump") and not Input.is_action_pressed("tuck"), "a chosen key does only its new job"); key(KEY_UP, false); await frames(3)
	Settings.rebind("flow", KEY_A); check(Settings.keys.left == KEY_E, "taking a used key swaps the two")
	Settings.keys = {}; Settings.bind_all(); Settings.store()


func _run(id: String) -> void:
	var spec := Catalog.event(id)
	if spec.is_empty(): var q := id.split("-"); spec = Catalog.custom(q[0], q[1], int(q[2]))
	Game.start(spec)
	await _drop_in()
	await ski_until(func() -> bool: return false)
	await until("results", func() -> bool: return Game.menu != null, 30.0)
	var r := Game.run
	print("RESULT %-28s time %.1f  medal %d  place %d  crashes %d  missed %d/%d  rings %d/%d  score %d  cash %d" % [id, r.me.done, Save.medal(id), r.place, r.me.sim.crashes, r.missed, r.course.gates.size(), r.rings_hit, r.course.rings.size(), r.me.sim.score, Save.data.cash])
	check(r.me.done > 0.0, "reached the finish")


# ---------------------------------------------------------------- fingers

## From the controls' own space, which starts after a phone's notch, to the window.
func on_screen(at: Vector2) -> Vector2: return get_tree().root.get_final_transform() * (pad().get_global_transform_with_canvas() * at)


func finger(i: int, at: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = on_screen(at); e.pressed = on
	Input.parse_input_event(e)


func slide(i: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = on_screen(at)
	Input.parse_input_event(e)


func pad() -> Touch: return Game.run.hud.find_children("*", "Touch", true, false)[0]


func press(action: String, on: bool) -> void:
	if _down.get(action, false) == on: return
	_down[action] = on
	for b in pad().buttons(): if b[0] == action: finger(pad().buttons().find(b) + 1, b[2], on)


func _touch(id: String) -> void:
	Game.start(Catalog.event(id)); await until("run", func() -> bool: return Game.run != null and ready_now())
	await get_tree().create_timer(0.7).timeout
	finger(0, Vector2(900, 500), true); await frames(2); finger(0, Vector2(900, 500), false); await frames(2)
	check(Game.run.phase == Run.Phase.COUNT, "a tap skips the fly-over")
	await until("start", func() -> bool: return Game.run.phase == Run.Phase.RACE); await frames(2)
	press("jump", true); await frames(3); press("pause", true); await frames(3); check(get_tree().paused and not pad().visible, "PAUSE pauses and hides the buttons")
	press("pause", false); press("jump", false); Game.resume(); await frames(3); check(not Input.is_action_pressed("jump"), "a button held while pausing does not stick")
	var v := Game.run.cam.view; press("camera", true); await frames(3); press("camera", false); check(Game.run.cam.view != v, "VIEW changes the camera")
	press("look_back", true); await frames(3); check(Game.run.cam.back, "BACK looks back"); press("look_back", false); await frames(3); check(not Game.run.cam.back, "letting go looks ahead")
	var joy := InputEventJoypadButton.new(); joy.button_index = JOY_BUTTON_MISC1; joy.pressed = true; Input.parse_input_event(joy); await frames(3); check(not pad().visible, "a gamepad hides the buttons")
	finger(9, Vector2(960, 100), true); await frames(3); finger(9, Vector2(960, 100), false); check(pad().visible, "a touch brings them back")
	for a in ["jump", "flow", "grab_1", "grab_2", "grab_3", "grab_4"]:
		press(a, true); await frames(3); var on := Input.is_action_pressed(a); press(a, false); await frames(3)
		check(on and not Input.is_action_pressed(a), "%s holds and lets go" % a)
	for x in [["left", Vector2.LEFT], ["right", Vector2.RIGHT], ["tuck", Vector2.UP], ["brake", Vector2.DOWN]]:
		finger(0, Vector2(300, 800), true); slide(0, Vector2(300, 800) + x[1] * Touch.RADIUS); await frames(3); var on := Input.is_action_pressed(x[0]); finger(0, Vector2(300, 800), false); await frames(3)
		check(on and not Input.is_action_pressed(x[0]), "the stick does %s and lets go" % x[0])
	var at := Vector2(300, 800); finger(0, at, true)
	while Game.run.phase == Run.Phase.RACE:
		var c := _pilot.think(Game.run.me.sim, get_physics_process_delta_time())
		slide(0, at + Vector2(c.steer, c.pitch if Game.run.me.sim.state == SkiSim.State.AIR else (-0.9 if c.tuck else (0.9 if c.brake else 0.0))) * Touch.RADIUS)
		press("jump", c.jump); press("flow", c.flow)
		for i in 4: press("grab_%d" % (i + 1), c.grab == i + 1)
		await get_tree().physics_frame
	await frames(3)
	check(Game.run.me.done > 0.0, "reached the finish")
	check(not Input.is_action_pressed("left") and not Input.is_action_pressed("right") and not Input.is_action_pressed("jump"), "nothing stays pressed after the finish")
	await until("results", func() -> bool: return Game.menu != null, 30.0)
	check(Save.medal(id) >= 1, "a medal is possible by touch (%d)" % Save.medal(id))
