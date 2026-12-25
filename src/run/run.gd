class_name Run extends Node3D
## One event from the start gate to the result.

signal finished(result: Dictionary)
enum Phase { INTRO, COUNT, RACE, OUT, OVER }
const PENALTY := 2.0

class Racer:
	var sim: SkiSim
	var bot: Bot
	var view: SkierView
	var spray: Spray
	var trails: Array[Trail] = []
	var name := ""
	var color := Color.WHITE
	var prev := Vector3.ZERO
	var done := -1.0
	var place := 0
	var c := SkiSim.Controls.new()

var spec: Dictionary
var course: Course
var mountain: Mountain
var cam := ChaseCam.new()
var hud: Hud
var racers: Array[Racer] = []
var me: Racer
var phase := Phase.INTRO
var time := 0.0
var penalty := 0.0
var missed := 0
var rings_hit := 0
var place := 1
var par := 0.0
var marks: Array = []
var autoplay := false               # the bot takes the player's controls, for tests and benchmarks
var avalanche: Avalanche
var flakes: Flakes
var flood: Dictionary
var _gate := 0
var _ring := 0
var _t := 0.0
var _count := 3
var _stuck := 0.0
var _burst := 0.0
var _trails: Array[Trail] = []
var _done_count := 0
var _splits: Array[float] = []
var _ghost := {}
var _samples: Array[Node] = []
var _ghost_view: SkierView
var _rec := PackedFloat32Array()
var _rec_t := 0.0
var _par_thread: Thread
var _lamp_t := 0.0
var _air_view := 0.0
var tutorial: Tutorial
static var ghosts := "user://ghosts"


## Builds everything. `loaded` is the finished Course, made on a worker thread by Game.
func setup(p_spec: Dictionary, loaded: Course) -> void:
	spec = p_spec; course = loaded
	flood = Skies.apply(self, spec.sky)
	Settings.light(self)
	mountain = Mountain.new(); add_child(mountain); mountain.build(course, flood)
	cam.course = course; cam.far = 9000.0; cam.near = 0.12; add_child(cam); cam.make_current()
	Models.tree().set_shader_parameter("wind", 2.4 if spec.sky == "storm" else 1.0)
	var q := Settings.q()
	if flood.flakes > 0.0:
		flakes = Flakes.make(int(q.flakes * flood.flakes), Color(1, 1, 1) if not flood.has("lamps") else Color(1.0, 0.93, 0.82), spec.sky == "storm"); add_child(flakes)
	var ski := Catalog.find(Catalog.SKIS, Save.data.ski)
	var fit := Catalog.find(Catalog.OUTFITS, Save.data.outfit)
	me = _racer("Wren", Color("ffcf5a"), fit.c, ski, 0.0, null, q.spray)
	me.sim.stats = {grip = ski.grip, glide = ski.glide, air = ski.air, powder = ski.powder}
	me.sim.assist = Settings.assist
	if course.type == "skicross":
		for i in 3:
			var skill: float = spec.rivals[2 - i]
			var r := _racer(Catalog.RIVAL_NAMES[i], [Color("4c8dff"), Color("f2b035"), Color("3a9d5d")][i], Catalog.RIVAL_LOOKS[i], Catalog.SKIS[4 if i == 0 else 1], [-3.0, 3.0, 6.0][i], Bot.new(skill, [-2.6, 2.6, 4.6][i], i + 1), int(q.spray * 0.35))
			r.sim.stats = {grip = 1.12, glide = 1.08, air = 1.0, powder = 1.0}
	for i in 2:
		var t := Trail.new(); add_child(t); _trails.append(t)
		if mountain.lamps.size(): t.lamp = mountain._lamp_at
	if course.type == "avalanche":
		avalanche = Avalanche.make(course); add_child(avalanche); avalanche.front = -46.0
	_load_par()
	_load_ghost()
	hud = Hud.new(); add_child(hud); hud.setup(self)
	if spec.get("tutorial", false) and not autoplay: tutorial = Tutorial.new(); add_child(tutorial); tutorial.setup(self)
	for r in racers: r.view.follow(r.sim, r.sim.pos, r.c, 0.016)
	Sfx.music("music_night" if spec.sky in ["night", "storm", "aurora"] else "music_ride", 0.55)
	_intro_cam(0.0)


## Draws everything that first appears during the race, so its shaders compile behind the loading screen.
func warm(on: bool) -> void:
	_burst = 1.0 if on else 0.0
	for i in 2:
		if on:
			for k in 2: _trails[i].add(me.sim.pos + Vector3(i * 0.4, 0.1, -1.0 - k), Vector3.UP, 0.1)
		else: _trails[i].wipe()
	if not on:
		for n in _samples: n.queue_free()
		_samples.clear()
	elif _samples.is_empty(): _sample(mountain, {}); _samples.append(hud.warm())


## Puts a speck of every material and mesh kind on the mountain in front of the camera, so nothing compiles mid-run.
func _sample(node: Node, seen: Dictionary) -> void:
	for n in node.get_children():
		_sample(n, seen)
		var many := n as MultiMeshInstance3D; var one := n as MeshInstance3D
		var mesh: Mesh = many.multimesh.mesh if many else (one.mesh if one else null)
		if mesh == null or mesh.get_surface_count() == 0: continue
		var g := n as GeometryInstance3D
		var mat: Material = g.material_override if g.material_override else mesh.surface_get_material(0)
		var sh: Variant = (mat as ShaderMaterial).shader if mat is ShaderMaterial else mat
		var key := [sh, many != null, mesh.surface_get_format(0) if mesh is ArrayMesh else 0]
		if seen.has(key): continue
		seen[key] = true
		var at := Transform3D(Basis().scaled(Vector3.ONE * 0.0005), Vector3(0, 0, -3.0))
		var c: GeometryInstance3D
		if many:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = many.multimesh.use_custom_data; mm.use_colors = many.multimesh.use_colors
			mm.mesh = mesh; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D())
			c = MultiMeshInstance3D.new(); c.multimesh = mm
		else: c = MeshInstance3D.new(); c.mesh = mesh
		c.material_override = mat; c.cast_shadow = g.cast_shadow; c.ignore_occlusion_culling = true; c.extra_cull_margin = 100.0
		c.transform = at; cam.add_child(c); _samples.append(c)


func _racer(p_name: String, color: Color, outfit: Array, ski: Dictionary, x: float, bot: Bot, spray: int) -> Racer:
	var r := Racer.new()
	r.name = p_name; r.color = color; r.bot = bot
	r.sim = SkiSim.new(course, course.sample(course.center, 0.0) + x, 0.0)
	r.view = SkierView.make(outfit, ski, bot != null or Settings.preset == 0); add_child(r.view)
	r.spray = Spray.make(spray, Color(0.93, 0.965, 1.0) * float({"bluebird": 1.6, "morning": 1.45, "golden": 1.35, "sunset": 1.1, "overcast": 1.25, "storm": 1.0, "night": 0.75, "aurora": 0.42}[spec.sky])); add_child(r.spray)
	if bot:
		for i in 2:
			var t := Trail.new(); add_child(t); r.trails.append(t)
			if mountain.lamps.size(): t.lamp = mountain._lamp_at
	r.prev = r.sim.pos
	if flood.has("stars"): r.view.mat.set_shader_parameter("fill", 0.16)
	racers.append(r)
	return r


func _load_par() -> void:
	var kind: String = Catalog.TYPES[course.type].kind
	if kind == "place" or kind == "survive": return
	if spec.get("custom", false):
		_par_thread = Thread.new()
		_par_thread.start(ParRun.mark.bind(spec))
	else:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/par.json"))
		par = d.get(spec.id, 60.0); marks = Catalog.medals(course.type, par)


func _exit_tree() -> void:
	if _par_thread: _par_thread.wait_to_finish(); _par_thread = null
	Sfx.hush()


# ---------------------------------------------------------------- ghost

func _ghost_file() -> String: return "%s/%s.bin" % [ghosts, spec.id]

func _load_ghost() -> void:
	if Catalog.TYPES[course.type].kind != "time" or not FileAccess.file_exists(_ghost_file()): return
	var g: Variant = FileAccess.open(_ghost_file(), FileAccess.READ).get_var()
	if not (g is Dictionary and g.get("v") == 1 and g.get("len") == course.length): return
	_ghost = g
	_ghost_view = SkierView.make(["9fc4ff", "dbe9ff", "7fa8e8", "dbe9ff"], Catalog.SKIS[0], true); add_child(_ghost_view)
	_ghost_view.mat.set_shader_parameter("fade", 0.34)
	for n: MeshInstance3D in [_ghost_view.body] + _ghost_view.skis + _ghost_view.poles: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _save_ghost() -> void:
	DirAccess.make_dir_recursive_absolute(ghosts)
	var old := Array(DirAccess.get_files_at(ghosts)).filter(func(n: String) -> bool: return n.begins_with("free_"))
	if old.size() >= 40:                                          # keep only recent free ski ghosts
		old.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(ghosts + "/" + a) < FileAccess.get_modified_time(ghosts + "/" + b))
		DirAccess.remove_absolute(ghosts + "/" + old[0])
	var f := FileAccess.open(_ghost_file(), FileAccess.WRITE)
	if f: f.store_var({v = 1, len = course.length, data = _rec, splits = _splits})


func _show_ghost() -> void:
	var d: PackedFloat32Array = _ghost.data
	var f := time * 10.0; var i := int(f)
	if (i + 1) * 6 + 5 >= d.size(): _ghost_view.visible = false; return
	f -= i; i *= 6
	var a := Vector3(d[i], d[i + 1], d[i + 2]); var b := Vector3(d[i + 6], d[i + 7], d[i + 8])
	var at := a.lerp(b, f)
	_ghost_view.visible = at.distance_to(me.sim.pos) > 3.0
	_ghost_view.mat.set_shader_parameter("fade", 0.34 * smoothstep(3.0, 8.0, cam.global_position.distance_to(at)))
	_ghost_view.lean = lerpf(d[i + 4], d[i + 10], f); _ghost_view.tuck = d[i + 5]
	_ghost_view.position = at
	_ghost_view.basis = Basis.looking_at(SkiSim.dir(lerp_angle(d[i + 3], d[i + 9], f)), course.normal(at.x, at.z))
	_ghost_view.pose()


# ---------------------------------------------------------------- input and rules

func _read_input(c: SkiSim.Controls) -> void:
	c.steer = Input.get_axis("left", "right")
	var up := Input.get_action_strength("tuck"); var down := Input.get_action_strength("brake")
	var stick := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	c.tuck = up > 0.4; c.brake = down > 0.4
	c.pitch = clampf(down - up + (stick if absf(stick) > 0.35 else 0.0), -1.0, 1.0)
	c.jump = Input.is_action_pressed("jump"); c.flow = Input.is_action_pressed("flow")
	c.grab = 0
	for i in 4: if Input.is_action_pressed("grab_%d" % (i + 1)): c.grab = i + 1


func _physics_process(dt: float) -> void:
	for r in racers: r.prev = r.sim.pos
	if phase < Phase.RACE or phase == Phase.OVER: return
	if phase == Phase.RACE: time += dt
	for r in racers:
		if r.bot: _pace(r); r.c = r.bot.think(r.sim, dt)
		elif phase == Phase.RACE and autoplay: _auto(dt)
		elif phase == Phase.RACE: _read_input(r.c)
		else: r.c.steer = 0.0; r.c.tuck = false; r.c.brake = true; r.c.jump = false; r.c.flow = false; r.c.pitch = 0.0; r.c.grab = 0
		r.sim.step(dt, r.c)
		if r.done < 0.0 and r.sim.s() >= course.length: _cross(r)
		if r.done >= 0.0 and r.sim.state == SkiSim.State.GROUND: r.sim.state = SkiSim.State.DONE
	if racers.size() > 1: _contact()
	_drain(me)
	for i in range(1, racers.size()): racers[i].sim.events.clear()
	if phase != Phase.RACE: return
	_rules(dt)


var _pilot: Bot
func _auto(dt: float) -> void:
	if _pilot == null: _pilot = Bot.new(1.0)
	me.c = _pilot.think(me.sim, dt)


## Rivals ease off when far ahead and dig in when far behind, within limits.
func _pace(r: Racer) -> void:
	var lead := r.sim.s() - me.sim.s()
	var base: float = spec.rivals[2 - (racers.find(r) - 1)]
	r.bot.skill = clampf(base - clampf(lead / 45.0, -0.5, 1.0) * 0.12, 0.5, 1.0)


func _contact() -> void:
	for i in racers.size():
		for j in range(i + 1, racers.size()):
			var a := racers[i].sim; var b := racers[j].sim
			if a.state == SkiSim.State.CRASH or b.state == SkiSim.State.CRASH: continue
			var d := a.pos - b.pos
			if absf(d.y) > 1.6: continue
			d.y = 0.0
			var l := d.length()
			if l < 1.05 and l > 0.001:
				var n := d / l; var push := (1.05 - l) * 0.5
				a.pos += n * push; b.pos -= n * push
				var rel := (a.vel - b.vel).dot(n)
				if rel < 0.0:
					a.vel -= n * rel * 0.55; b.vel += n * rel * 0.55
					if i == 0 and rel < -1.0: Sfx.play("land", 0.5, 1.3); cam.shake = maxf(cam.shake, 0.4)


func _rules(dt: float) -> void:
	var s := me.sim.s()
	while _gate < course.gates.size() and course.gates[_gate].s <= s:
		var g := course.gates[_gate]
		var x := lerpf(me.prev.x, me.sim.pos.x, clampf(inverse_lerp(-me.prev.z, s, g.s), 0.0, 1.0)) - float(g.x)
		if absf(x) > g.w * 0.5 + 0.25:
			missed += 1; penalty += PENALTY if course.type != "skicross" else 0.0
			hud.toast("GATE MISSED  +%.1f" % PENALTY if course.type != "skicross" else "OFF COURSE", Ui.RED); Sfx.play("split_bad", 0.7)
			if course.type == "skicross": me.sim.vel *= 0.8
		else:
			me.sim.add_flow(0.045)
			if absf(absf(x) - g.w * 0.5) < 0.62:
				mountain.hit_gate(_gate, 0 if x < 0.0 else 1, me.sim.speed() * 0.06); Sfx.play("gate", 0.9, randf_range(0.9, 1.15)); cam.shake = maxf(cam.shake, 0.22)
		_gate += 1
	while _ring < course.rings.size() and -course.rings[_ring].pos.z <= s:
		var got := course.ring_hit(_ring, me.prev, me.sim.pos)
		if got: rings_hit += 1; me.sim.add_flow(0.12); Sfx.play("ring", 0.55, 1.0 + 0.03 * minf(rings_hit, 12)); hud.toast("RING %d/%d" % [rings_hit, course.rings.size()], Ui.SUN)
		mountain.ring_done(_ring, got)
		_ring += 1
	for k in range(_splits.size(), 3):
		if s >= course.length * (k + 1) * 0.25:
			_splits.append(time + penalty)
			if _ghost.has("splits") and _ghost.splits.size() > k:
				var d: float = _splits[k] - _ghost.splits[k]
				hud.toast("SPLIT %d   %+.2f" % [k + 1, d], Ui.GREEN if d <= 0.0 else Ui.RED); Sfx.play("split_good" if d <= 0.0 else "split_bad", 0.5)
	_rec_t -= dt
	if _rec_t <= 0.0:
		_rec_t += 0.1; var p := me.sim.pos
		_rec.append_array([p.x, p.y, p.z, me.sim.yaw, me.sim.lean, 1.0 if me.c.tuck else 0.0])
	place = 1
	for r in racers: if r != me and (r.done >= 0.0 or r.sim.s() > s): place += 1
	var off := course.off_piste(me.sim.pos.x, s)
	_stuck = _stuck + dt if (me.sim.speed() < 1.2 or off > 75.0) and me.sim.state == SkiSim.State.GROUND else 0.0
	if _stuck > (2.5 if off > 75.0 else 4.0):
		_stuck = 0.0; me.sim.place(course.sample(course.line, s), s); me.prev = me.sim.pos; cam.snap(me.sim, me.sim.pos); hud.toast("BACK ON COURSE", Ui.SKY)
	if avalanche:
		avalanche.advance(dt, s, time)
		if avalanche.front > s + 1.0: _caught()


func _drain(r: Racer) -> void:
	for e in r.sim.events:
		match e.type:
			"jump": Sfx.play("jump", 0.45); _cut_trails()
			"land":
				r.view.bump(e.impact); cam.shake = maxf(cam.shake, clampf(e.impact * 0.05, 0.0, 0.8)); _burst = clampf(e.impact * 0.10, 0.0, 1.0)
				Sfx.play("land", clampf(0.25 + e.impact * 0.06, 0.0, 1.0), randf_range(0.9, 1.1)); Save.data.stats.air = maxf(Save.data.stats.air, e.air)
				if not e.clean: hud.toast("SKETCHY", Ui.SUN)
			"trick": hud.trick(e); Sfx.play("trick", 0.6, 1.0 + 0.06 * (e.combo - 1))
			"rail": Sfx.play("gate", 0.6, 0.8)
			"near": hud.toast("CLOSE CALL  +50", Ui.SKY)
			"crash": cam.shake = 1.4; _burst = 1.0; hud.frost = 1.0; Sfx.play("crash"); _cut_trails(); hud.toast("WIPEOUT", Ui.RED)
	r.sim.events.clear()


func _cross(r: Racer) -> void:
	_done_count += 1
	r.done = time; r.place = _done_count
	if r != me: return
	place = _done_count
	phase = Phase.OUT; _t = 0.0
	Sfx.play("go", 0.7); hud.finish_line()


func _caught() -> void:
	phase = Phase.OVER
	Save.tried(spec)
	hud.whiteout()
	Sfx.play("crash")
	get_tree().create_timer(1.8).timeout.connect(func() -> void: finished.emit({caught = true, medal = -1}))


func result() -> Dictionary:
	if _par_thread:
		par = _par_thread.wait_to_finish(); _par_thread = null; marks = Catalog.medals(course.type, par)
	var kind: String = Catalog.TYPES[course.type].kind
	var r := {caught = false, kind = kind, medal = 0, place = place, crashes = me.sim.crashes, top = me.sim.top_speed, missed = missed, gates = course.gates.size(), rings = rings_hit, ring_total = course.rings.size(),
		time = me.done, penalty = penalty, score = me.sim.score + rings_hit * 250, marks = marks, order = []}
	match kind:
		"time":
			r.value = me.done + penalty
			for i in 3: if r.value <= marks[i]: r.medal = 3 - i; break
		"score":
			r.value = float(r.score)
			for i in 3: if r.value >= marks[i]: r.medal = 3 - i; break
		"place": r.value = float(place); r.medal = maxi(0, 4 - place)
		"survive":
			var f := float(rings_hit) / maxi(course.rings.size(), 1)
			r.value = me.done; r.medal = 3 if f >= 0.75 else (2 if f >= 0.45 else 1)
	r.merge(Save.record(spec, r.medal, r.value, kind == "score", me.sim))
	if r.best and kind == "time": _save_ghost()
	return r


# ---------------------------------------------------------------- frame

func _process(dt: float) -> void:
	_t += dt
	var f := Engine.get_physics_interpolation_fraction()
	cam.back = phase >= Phase.COUNT and Input.is_action_pressed("look_back")
	for r in racers:
		var p := r.prev.lerp(r.sim.pos, f)
		r.view.follow(r.sim, p, r.c, dt)
		if r != me: r.view.mat.set_shader_parameter("fade", smoothstep(1.6, 4.2, cam.global_position.distance_to(p + Vector3.UP)))
		r.view.visible = r != me or cam.view != ChaseCam.View.HELMET or phase < Phase.RACE
		r.spray.drive(r.sim, p, _burst if r == me else 0.0)
	_burst = maxf(0.0, _burst - dt * 3.5)
	if mountain.lamps.size():
		_lamp_t -= dt
		if _lamp_t <= 0.0: _lamp_t = 0.05; for r in racers: r.view.set_lamp(mountain.lamp_color(r.sim.pos))
	var at := me.prev.lerp(me.sim.pos, f)
	match phase:
		Phase.INTRO:
			_intro_cam(_t)
			if _t > 6.0 or (_t > 0.5 and Input.is_action_just_pressed("jump")): start_countdown()
		Phase.COUNT:
			cam.follow(me.sim, at, dt)
			if _t > 0.8:
				_t = 0.0; _count -= 1
				if _count > 0: hud.count(str(_count)); Sfx.play("beep", 0.7)
				else: phase = Phase.RACE; hud.count("GO!"); Sfx.play("go"); if avalanche: avalanche.front = -70.0; avalanche.speed = 6.0
		Phase.RACE: cam.follow(me.sim, at, dt); Settings.tick(dt)
		Phase.OUT:
			cam.follow(me.sim, at, dt)
			if _t > 3.0: phase = Phase.OVER; finished.emit(result())
		Phase.OVER: cam.follow(me.sim, at, dt)
	if avalanche and avalanche.visible:
		avalanche.draw(dt)
		var gap := me.sim.s() - avalanche.front
		cam.shake = maxf(cam.shake, clampf(0.75 - gap / 95.0, 0.0, 0.75))
	if _ghost_view and phase == Phase.RACE: _show_ghost()
	if phase == Phase.RACE and me.sim.on_snow() and me.sim.state != SkiSim.State.CRASH:
		for i in 2:
			var q := me.view.track_point(i); q.y = course.height(q.x, q.z)
			_trails[i].add(q, me.sim.normal, 0.040 + 0.09 * me.sim.skid)
	for r in racers:                                              # rivals close enough to follow leave tracks too
		if r == me or r.trails.is_empty() or phase < Phase.RACE or not r.sim.on_snow() or r.sim.state == SkiSim.State.CRASH or absf(r.sim.s() - me.sim.s()) > 90.0: continue
		for i in 2:
			var q := r.view.track_point(i); q.y = course.height(q.x, q.z)
			r.trails[i].add(q, r.sim.normal, 0.040 + 0.09 * r.sim.skid)
	if flakes: flakes.set_motion(me.sim.vel if phase >= Phase.RACE else Vector3.ZERO)
	_sound()


func _cut_trails() -> void: for t in _trails: t.cut()


func start_countdown() -> void:
	phase = Phase.COUNT; _t = 0.0; _count = 3
	cam.snap(me.sim, me.sim.pos); hud.race_on(); hud.count("3"); Sfx.play("beep", 0.7)


func _intro_cam(t: float) -> void:
	var k := smoothstep(0.0, 1.0, clampf(t / 5.8, 0.0, 1.0))
	var s := lerpf(minf(course.length * 0.42, 330.0), 7.0, k)
	var x := lerpf(course.sample(course.center, s) + 16.0 * (1.0 - k), me.sim.pos.x + 3.2, smoothstep(0.75, 1.0, k))
	var p := course.point(x, s, lerpf(24.0, 1.7, smoothstep(0.1, 1.0, k)))
	cam.fov = lerpf(68.0, 48.0, k)
	cam.global_position = p
	cam.look_at(me.sim.pos + Vector3.UP * lerpf(4.0, 1.05, k))


func _sound() -> void:
	var v := me.sim.speed(); var snow := me.sim.on_snow() and v > 0.8
	var powder: bool = spec.get("snow") == "powder" or course.off_piste(me.sim.pos.x, me.sim.s()) > 1.0
	Sfx.loop("wind", clampf(v / 34.0, 0.05, 1.0) * 0.8 + (0.35 if spec.sky == "storm" else 0.0), 0.75 + v * 0.017)
	Sfx.loop("glide", clampf(v / 22.0, 0.0, 1.0) * 0.30 if snow and not powder else 0.0, 0.7 + v * 0.02)
	Sfx.loop("powder", clampf(v / 20.0, 0.0, 1.0) * 0.55 if snow and powder else 0.0, 0.8 + v * 0.012)
	Sfx.loop("carve", clampf(absf(me.sim.lean) * v * 0.022 + me.sim.skid * v * 0.05, 0.0, 0.9) * (0.4 if powder else 1.0) if snow else 0.0, 0.85 + v * 0.008)
	Sfx.loop("grind", 0.5 if me.sim.state == SkiSim.State.RAIL else 0.0)
	Sfx.loop("crowd", 0.0 if spec.resort == "alaska" else clampf(1.0 - absf(course.length + 20.0 - me.sim.s()) / 190.0, 0.0, 1.0) * 0.75)
	Sfx.loop("avalanche", clampf(1.25 - (me.sim.s() - avalanche.front) / 130.0, 0.15, 1.0) if avalanche and avalanche.visible else 0.0)


func _unhandled_input(e: InputEvent) -> void:
	if phase == Phase.OVER: return
	if e.is_action_pressed("camera") and phase >= Phase.COUNT: cam.view = ((cam.view + 1) % 3) as ChaseCam.View; cam.snap(me.sim, me.sim.pos)
	elif e.is_action_pressed("restart") and phase == Phase.RACE: Game.restart()
	elif e.is_action_pressed("pause") and phase != Phase.OUT: Game.pause()
