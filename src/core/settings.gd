extends Node
## Player options, graphics presets, key bindings, and the dynamic resolution controller.

signal changed
var path := "user://settings.cfg"
const PRESETS := ["Low", "Medium", "High", "Ultra"]
const Q := [
	{shadow = 0, shadow_dist = 0.0, msaa = 0, ssao = false, glow = false, trees = 0.62, flakes = 350, spray = 110, blur = false, scale = 0.80, lod = 3.0},
	{shadow = 1024, shadow_dist = 55.0, msaa = 1, ssao = false, glow = true, trees = 0.85, flakes = 700, spray = 240, blur = false, scale = 1.0, lod = 2.0},
	{shadow = 2048, shadow_dist = 110.0, msaa = 2, ssao = false, glow = true, trees = 1.1, flakes = 1200, spray = 480, blur = true, scale = 1.0, lod = 1.2},
	{shadow = 4096, shadow_dist = 190.0, msaa = 3, ssao = true, glow = true, trees = 1.7, flakes = 1800, spray = 800, blur = true, scale = 1.0, lod = 0.8},
]
const ACTIONS := {
	left = ["Steer left", KEY_A, KEY_LEFT], right = ["Steer right", KEY_D, KEY_RIGHT], tuck = ["Tuck / front flip", KEY_W, KEY_UP], brake = ["Brake / back flip", KEY_S, KEY_DOWN],
	jump = ["Jump (hold, then release)", KEY_SPACE, 0], grab_1 = ["Mute grab", KEY_J, 0], grab_2 = ["Safety grab", KEY_K, 0], grab_3 = ["Japan grab", KEY_L, 0], grab_4 = ["Tail grab", KEY_I, 0],
	flow = ["Flow boost", KEY_E, KEY_CTRL], camera = ["Change camera", KEY_C, 0], look_back = ["Look back", KEY_B, 0], restart = ["Restart run", KEY_R, 0], pause = ["Pause", KEY_ESCAPE, 0],
}
const PAD := {left = [&"axis", JOY_AXIS_LEFT_X, -1.0], right = [&"axis", JOY_AXIS_LEFT_X, 1.0], tuck = [&"axis", JOY_AXIS_TRIGGER_RIGHT, 1.0], brake = [&"axis", JOY_AXIS_TRIGGER_LEFT, 1.0],
	jump = [&"btn", JOY_BUTTON_A], grab_1 = [&"btn", JOY_BUTTON_X], grab_2 = [&"btn", JOY_BUTTON_Y], grab_3 = [&"btn", JOY_BUTTON_B], grab_4 = [&"btn", JOY_BUTTON_LEFT_SHOULDER],
	flow = [&"btn", JOY_BUTTON_RIGHT_SHOULDER], camera = [&"btn", JOY_BUTTON_RIGHT_STICK], look_back = [&"btn", JOY_BUTTON_DPAD_DOWN], restart = [&"btn", JOY_BUTTON_BACK], pause = [&"btn", JOY_BUTTON_START]}

var preset := 1
var tuned := false                 # has the first-run check picked a preset yet
var dynamic := true
var fullscreen := true
var vsync := true
var fps_cap := 0
var shake := 1.0
var fov_scale := 1.0
var assist := true
var gate_palette := 0
var mph := true
var show_fps := false
var master := 0.9
var music := 0.6
var effects := 0.9
var keys := {}
var tree_range := 1.0
var res_scale := 1.0
var _slow := 0.0
var _good := 0.0

const SAVED := ["preset", "tuned", "dynamic", "fullscreen", "vsync", "fps_cap", "shake", "fov_scale", "assist", "gate_palette", "mph", "show_fps", "master", "music", "effects", "keys"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "Effects"]:
		AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	load_file()
	if "--windowed" in OS.get_cmdline_user_args(): fullscreen = false
	bind_all(); apply()


## Reads only switches, numbers and key codes. Godot's own parser would also load any resource that the file names,
## scripts included, so a settings file from a stranger could run code.
func load_file() -> void:
	if not FileAccess.file_exists(path): return
	var text := FileAccess.get_file_as_string(path)
	for m in RegEx.create_from_string("(?m)^(\\w+)=(true|false|-?\\d+(?:\\.\\d+)?(?:e[+-]?\\d+)?)\\s*$").search_all(text):
		var k := m.get_string(1); var v := m.get_string(2); var on := v in ["true", "false"]
		if k not in SAVED or k == "keys" or (get(k) is bool) != on: continue
		if on: set(k, v == "true")
		elif get(k) is int: set(k, v.to_int())
		else: set(k, clampf(v.to_float(), 0.0, 1.0))
	preset = clampi(preset, 0, 3); fps_cap = clampi(fps_cap, 0, 1000); gate_palette = clampi(gate_palette, 0, 1)
	var block := RegEx.create_from_string("(?m)^keys=\\{([^{}]*)\\}").search(text)
	if block == null: return
	keys = {}
	for m in RegEx.create_from_string("\"(\\w+)\": (\\d{1,9})(?=\\s*(?:,|$))").search_all(block.get_string(1)):
		if ACTIONS.has(m.get_string(1)): keys[m.get_string(1)] = m.get_string(2).to_int()


func store() -> void:
	var cf := ConfigFile.new()
	for k in SAVED: cf.set_value("options", k, get(k))
	cf.save(path)


func bind_all() -> void:
	var taken := {}
	for a: String in ACTIONS: taken[int(keys.get(a, ACTIONS[a][1]))] = a
	for a: String in ACTIONS:
		if InputMap.has_action(a): Input.action_release(a); InputMap.erase_action(a)      # a held key must not stay stuck on its old job
		InputMap.add_action(a, 0.2)
		for code: int in [int(keys.get(a, ACTIONS[a][1])), ACTIONS[a][2]]:
			if code == 0 or taken.get(code, a) != a: continue      # a key the player chose beats a spare key
			var e := InputEventKey.new(); e.physical_keycode = code
			InputMap.action_add_event(a, e)
		var p: Array = PAD[a]
		if p[0] == &"axis":
			var m := InputEventJoypadMotion.new(); m.axis = p[1]; m.axis_value = p[2]; InputMap.action_add_event(a, m)
		else:
			var b := InputEventJoypadButton.new(); b.button_index = p[1]; InputMap.action_add_event(a, b)


## Moves an action to a new key. If another action had it, the two swap.
func rebind(action: String, code: int) -> void:
	var old: int = keys.get(action, ACTIONS[action][1])
	for a: String in ACTIONS: if a != action and int(keys.get(a, ACTIONS[a][1])) == code: keys[a] = old
	keys[action] = code
	bind_all(); store()


func key_name(action: String) -> String: return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(int(keys.get(action, ACTIONS[action][1]))) if DisplayServer.get_name() != "headless" else int(keys.get(action, ACTIONS[action][1])))


func q() -> Dictionary: return Q[preset]


func apply() -> void:
	var d := q()
	var win := get_window()
	if DisplayServer.get_name() != "headless":
		var mode := Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
		if win.mode != mode and not (win.mode == Window.MODE_MAXIMIZED and not fullscreen): win.mode = mode
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = fps_cap
	win.msaa_3d = d.msaa
	win.mesh_lod_threshold = d.lod
	tree_range = d.trees
	res_scale = d.scale; win.scaling_3d_scale = res_scale
	RenderingServer.directional_shadow_atlas_set_size(maxi(d.shadow, 256), true)
	for b in [["Master", master], ["Music", music], ["Effects", effects]]:
		var i := AudioServer.get_bus_index(b[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(b[1], 0.0001))); AudioServer.set_bus_mute(i, b[1] < 0.01)
	changed.emit()


## Applies the preset to a scene's sun and environment.
func light(root: Node) -> void:
	var d := q()
	var sun: DirectionalLight3D = root.get_node("Sun"); var env: Environment = root.get_node("Env").environment
	sun.shadow_enabled = d.shadow > 0
	sun.directional_shadow_max_distance = maxf(d.shadow_dist, 1.0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if preset <= 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	env.glow_enabled = d.glow; env.ssao_enabled = d.ssao


## Trades 3D resolution for frame rate while a run is on. The HUD always stays at full resolution.
func tick(dt: float) -> void:
	if not dynamic: return
	var hz := DisplayServer.screen_get_refresh_rate()
	var goal := 1.0 / clampf(hz if hz > 1.0 else 60.0, 30.0, 60.0)
	if fps_cap > 0: goal = maxf(goal, 1.0 / fps_cap)
	if dt > goal * 1.18: _slow += minf(dt, 0.05) if OS.get_name() in ["macOS", "iOS"] else dt; _good = 0.0      # one freeze is no reason to blur the picture
	else: _good += dt; _slow = maxf(0.0, _slow - dt * 0.6)
	var s := res_scale
	if _slow > 0.35: s -= 0.07; _slow = 0.0
	elif _good > 5.0: s += 0.05; _good = 3.0
	s = clampf(s, 0.5, q().scale)
	if not is_equal_approx(s, res_scale): res_scale = s; get_window().scaling_3d_scale = s
