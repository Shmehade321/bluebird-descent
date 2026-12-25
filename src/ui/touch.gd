class_name Touch extends Control
## On-screen controls for phones and tablets. They press the same actions as keys and gamepads, so the skiing is the same.
## Left thumb: a stick that steers, tucks (up) and brakes (down). Right thumb: jump, flow and grabs.

const RADIUS := 150.0               # how far the stick moves
const DEAD := 0.12
var run: Run
var _stick := -1                    # finger on the stick
var _base := Vector2.ZERO
var _pull := Vector2.ZERO
var _held := {}                     # finger to action


func _init(r: Run) -> void: run = r


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE; process_mode = Node.PROCESS_MODE_ALWAYS    # so it hides and lets go when paused


func _exit_tree() -> void: _let_go()


## [action, label, centre, radius]
func buttons() -> Array:
	var c := size - Vector2(210, 180)
	var out := [["jump", "JUMP", c, 115.0], ["flow", "FLOW", c + Vector2(-255, 0), 80.0]]
	var names := ["MUTE", "SAFETY", "JAPAN", "TAIL"]
	for i in 4: out.append(["grab_%d" % (i + 1), names[i], c - Vector2.from_angle(deg_to_rad(37 + 25 * i)) * 290.0, 60.0])
	for i in 3: out.append([["pause", "camera", "look_back"][i], ["PAUSE", "VIEW", "BACK"][i], Vector2(112 + 140 * i, 218), 58.0])
	return out


func active() -> bool: return run.phase >= Run.Phase.COUNT and run.phase < Run.Phase.OUT and not Game.menu and not Game.pad


func _process(_dt: float) -> void:
	visible = active()
	if not visible: _let_go()
	queue_redraw()


func _input(e: InputEvent) -> void:
	if run.phase == Run.Phase.INTRO and e is InputEventScreenTouch and e.pressed and run._t > 0.5 and not Game.menu and not Game._busy:
		run.start_countdown(); return                 # a tap skips the fly-over
	if not visible: return
	if e is InputEventScreenTouch:
		var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		if not e.pressed: _lift(e.index); return
		for b in buttons():
			if at.distance_to(b[2]) < b[3] + 14.0: _held[e.index] = b[0]; _send(b[0], true); return
		if at.x < size.x * 0.45 and at.y > 290.0 and _stick < 0: _stick = e.index; _base = at; _steer(at)
	elif e is InputEventScreenDrag and e.index == _stick:
		_steer(get_global_transform_with_canvas().affine_inverse() * e.position)


func _send(action: String, on: bool) -> void:
	var e := InputEventAction.new(); e.action = action; e.pressed = on; e.strength = 1.0 if on else 0.0
	Input.parse_input_event(e)


func _steer(at: Vector2) -> void:
	_pull = ((at - _base) / RADIUS).limit_length(1.0)
	_push("right", _pull.x, DEAD); _push("left", -_pull.x, DEAD)
	_push("brake", _pull.y, 0.45); _push("tuck", -_pull.y, 0.45)


## Strength past the dead zone. Tuck and brake need a clear push, so steering alone does not set them off.
func _push(action: String, v: float, dead: float) -> void:
	if v > dead: Input.action_press(action, clampf((v - dead) / (0.9 - dead) if dead == DEAD else 1.0, 0.0, 1.0))
	elif Input.is_action_pressed(action): Input.action_release(action)


func _lift(finger: int) -> void:
	if finger == _stick:
		_stick = -1; _pull = Vector2.ZERO
		for a in ["left", "right", "tuck", "brake"]: Input.action_release(a)
	elif _held.has(finger): _send(_held[finger], false); _held.erase(finger)


func _let_go() -> void:
	if _stick >= 0: _lift(_stick)
	for f in _held.keys(): _lift(f)


func _draw() -> void:
	var home := Vector2(270, size.y - 240)
	var c := _base if _stick >= 0 else home
	draw_circle(c, RADIUS + 40.0, Color(0.03, 0.07, 0.13, 0.38), true, -1.0, true)
	draw_arc(c, RADIUS + 40.0, 0, TAU, 64, Color(1, 1, 1, 0.22), 3.0, true)
	draw_circle(c + _pull * RADIUS, 62.0, Color(Ui.SUN, 0.85) if _stick >= 0 else Color(1, 1, 1, 0.30), true, -1.0, true)
	for t in [["TUCK", Vector2(0, -128)], ["BRAKE", Vector2(0, 146)]]: _word(t[0], c + t[1], 26, Color(Ui.SNOW, 0.75))
	for b in buttons():
		var on: bool = b[0] in _held.values()
		draw_circle(b[2], b[3], Color(Ui.SUN, 0.9) if on else Color(0.03, 0.07, 0.13, 0.50), true, -1.0, true)
		draw_arc(b[2], b[3], 0, TAU, 48, Color(1, 1, 1, 0.28), 3.0, true)
		_word(b[1], b[2] + Vector2(0, 9 if b[3] < 100.0 else 16), 28 if b[3] < 100.0 else 50, Ui.NAVY if on else Ui.SNOW)


func _word(t: String, at: Vector2, px: int, color: Color) -> void:
	var f := Ui.font("bold")
	draw_string(f, at - Vector2(f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
