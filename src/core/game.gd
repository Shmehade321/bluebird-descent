extends Node
## Moves between the menu and runs, and handles the command-line switches used for testing.

var menu: Menu
var run: Run
var showroom: Showroom
var _veil: CanvasLayer
var _tip: Label
var pad := false                    # a gamepad was used last, not the screen
var _busy := false
var _spec: Dictionary
var _first := false
const TIPS := ["Release your jump right at the blue line for the most height.", "Look at the gate after the gate.", "Flow fills when you land tricks and clear gates. Spend it on straights.", "A 180 lands you backwards. Another one brings you back.", "Tuck on the straights, stand up for the turns.",
	"Ice needs early edges. The Notch SL skis help.", "Repeating a trick is worth less every time.", "Brushing a gate is fast. Missing one costs two seconds.", "Wide skis float. Save them for powder days."]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_veil()


func boot(root: Node) -> void:
	get_window().min_size = Vector2i(960, 540)
	if DisplayServer.get_name() != "headless" and not Settings.tuned: _first_run_preset()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--probe="): var p: Node = load("res://tests/probe.gd").new(); root.add_child(p); p.begin(a.trim_prefix("--probe=")); return
	to_menu("")


## A starting preset from the graphics chip. The dynamic resolution controller handles the rest.
func _first_run_preset() -> void:
	_first = true
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	var p := 1
	for k in ["rtx", "radeon rx", "gtx 10", "gtx 16", "arc a", "arc b"]: if k in gpu: p = 2
	for k in ["hd graphics", "uhd graphics", "vega 3", "geforce mx1", "gt 7", "llvmpipe", "basic render", "software renderer"]: if k in gpu: p = 0
	if "apple m" in gpu and not OS.has_feature("mobile"): p = 2
	if OS.get_processor_count() <= 4: p = mini(p, 1)
	Settings.preset = p; Settings.tuned = true; Settings.apply()
	if not Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a == "--windowed" or a.begins_with("--probe=")): Settings.store()   # a test run must not leave its window size to the player


func _make_veil() -> void:
	_veil = CanvasLayer.new(); _veil.layer = 50; add_child(_veil)
	var c := ColorRect.new(); c.color = Ui.NAVY; c.set_anchors_preset(Control.PRESET_FULL_RECT); c.theme = Ui.theme(); _veil.add_child(c)
	var v := Ui.col(8); c.add_child(v); v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); v.offset_left = 80; v.offset_top = -190
	v.add_child(Ui.label("BLUEBIRD DESCENT", 72, Ui.SNOW, "head")); _tip = Ui.label("", 30, Ui.DIM, "med"); v.add_child(_tip)


func _cover() -> void:
	_tip.text = "Getting your graphics chip ready. This is only slow the first time." if _first else TIPS[randi() % TIPS.size()]; _first = false; _veil.visible = true
	await get_tree().process_frame
	await get_tree().process_frame


func _build(spec: Dictionary) -> Course:
	var box: Array = [null]
	var id := WorkerThreadPool.add_task(func() -> void: box[0] = Course.build(spec), true)
	while not WorkerThreadPool.is_task_completed(id): await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	return box[0]


func _clear() -> void:
	get_tree().paused = false
	for n in [menu, run, showroom]: if is_instance_valid(n): n.queue_free()
	menu = null; run = null; showroom = null
	await get_tree().process_frame


## `where` opens a page: "" for the title, "free", a resort id, or an event id.
func to_menu(where: String) -> void:
	if _busy: return
	_busy = true
	await _cover(); await _clear()
	var spec := Catalog.event("home_1"); spec.sky = "golden" if Save.medal("home_2") >= 1 else "morning"; spec.type = "gs"; spec.width = 20; spec.pitch = 0.30
	var c := await _build(spec)
	showroom = Showroom.new(); get_tree().current_scene.add_child(showroom); showroom.setup(c)
	menu = Menu.new(); menu.showroom = showroom; get_tree().current_scene.add_child(menu)
	Sfx.music("music_menu", 0.8)
	var e := Catalog.event(where)
	if e: menu.briefing(e)
	elif where == "free": menu.free_ski()
	elif Catalog.RESORTS.has(where): menu.season(where)
	else: menu.main()
	await get_tree().process_frame
	await get_tree().process_frame
	_veil.visible = false; _busy = false


func start(spec: Dictionary, autoplay := false) -> void:
	if _busy: return
	_busy = true; _spec = spec
	await _cover(); await _clear()
	var c := await _build(spec)
	run = Run.new(); run.autoplay = autoplay; get_tree().current_scene.add_child(run); run.setup(spec, c)
	run.finished.connect(_finished)
	for i in 8: run.warm(true); await get_tree().process_frame
	run.warm(false)
	await get_tree().process_frame
	run._t = 0.0
	_veil.visible = false; _busy = false


func restart() -> void:
	if _busy: return
	var auto := run.autoplay
	await start(_spec, auto)
	if run: run.start_countdown()


func _finished(r: Dictionary) -> void:
	run.hud.off()
	menu = Menu.new(); get_tree().current_scene.add_child(menu); menu.results(run, r)


func pause() -> void:
	if _busy or menu: return
	get_tree().paused = true; Sfx.hush()
	menu = Menu.new(); get_tree().current_scene.add_child(menu); menu.pause(run)


func resume() -> void:
	if menu: menu.queue_free(); menu = null
	get_tree().paused = false


## Whether the player last used a gamepad or the screen. A connected gamepad alone does not count: iOS can report one nobody is holding.
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch: pad = false
	elif e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5): pad = true


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and run and not menu and not _busy and not run.autoplay and run.phase in [Run.Phase.COUNT, Run.Phase.RACE]: pause()
