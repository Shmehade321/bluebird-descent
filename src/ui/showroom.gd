class_name Showroom extends Node3D
## The live scene behind the menus: Wren above the valley at Bluebird Basin.

var mountain := Mountain.new()
var cam := Camera3D.new()
var view: SkierView
var sim: SkiSim
var course: Course
var _shot := "title"
var _t := 0.0
var _k := 0.0
var _c := SkiSim.Controls.new()


func setup(c: Course) -> void:
	course = c
	var mood := Skies.apply(self, c.spec.sky)
	Settings.light(self)
	add_child(mountain); mountain.build(c, mood)
	cam.far = 9000.0; cam.near = 0.1; cam.fov = 46.0; add_child(cam); cam.make_current()
	sim = SkiSim.new(c, c.sample(c.center, 26.0) + 3.0, 26.0)
	sim.yaw = 0.5
	dress(Save.data.outfit, Save.data.ski)


func dress(outfit: String, ski: String) -> void:
	var o: Array = Catalog.find(Catalog.OUTFITS, outfit).c; var s := Catalog.find(Catalog.SKIS, ski)
	if view: view.dress(o, s)
	else: view = SkierView.make(o, s); add_child(view)


func frame(shot: String) -> void: _shot = shot


func _process(dt: float) -> void:
	_t += dt
	view.follow(sim, sim.pos, _c, dt)
	_k = lerpf(_k, 1.0 if _shot == "locker" else 0.0, 1.0 - exp(-3.0 * dt))
	var p := sim.pos
	var a := lerpf(0.42 + sin(_t * 0.10) * 0.10, _t * 0.35, 0.0)
	var title := p + Vector3(sin(a) * 4.4 - 1.2, 1.55, cos(a) * 4.8)
	var spin := _t * 0.4
	var lock := p + Vector3(sin(spin) * 3.6, 1.35, cos(spin) * 3.6)
	var q := title.lerp(lock, _k); q.y = maxf(q.y, course.height(q.x, q.z) + 0.5)
	cam.global_position = q
	cam.look_at(p + Vector3(0, lerpf(1.35, 0.92, _k), 0) + cam.global_basis.x * lerpf(-1.05, -0.95, _k))
