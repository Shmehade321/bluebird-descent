class_name Avalanche extends MultiMeshInstance3D
## The wall of snow in the escape event. `front` is how far down the run it has reached.

const N := 150
var course: Course
var front := -120.0
var speed := 0.0
var _r := PackedFloat32Array()
var _t := 0.0


static func make(c: Course) -> Avalanche:
	var a := Avalanche.new()
	a.course = c
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	var q := QuadMesh.new(); q.size = Vector2.ONE
	mm.mesh = q; mm.instance_count = N
	a.multimesh = mm
	a.material_override = Models.shader_mat("soft", {color = Color(0.86, 0.90, 0.96), noise_tex = Models.noise(), density = 1.0})
	a.custom_aabb = AABB(Vector3.ONE * -9000.0, Vector3.ONE * 18000.0)
	a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in N * 3: a._r.append(randf())
	return a


## Chases the skier: faster when far behind, so it stays a threat, but always beatable.
## Runs on the physics tick with the skier, so a slow frame rate can never help the slide.
func advance(dt: float, skier_s: float, time: float) -> void:
	var gap := skier_s - front
	var want := lerpf(9.0, 14.2, clampf(time / 45.0, 0.0, 1.0)) + clampf((gap - 55.0) * 0.12, 0.0, 14.0)
	speed = lerpf(speed, want, 1.0 - exp(-0.9 * dt))
	front += speed * dt


func draw(dt: float) -> void:
	_t += dt
	var mid := course.sample(course.center, front)
	for i in N:
		var life := fposmod(_t * (0.35 + _r[i] * 0.35) + _r[i + N], 1.0)
		var x := mid + (_r[i + N * 2] * 2.0 - 1.0) * 92.0
		var s := front + 5.0 - life * 34.0 - absf(x - mid) * 0.22 + sin(x * 0.12 + _t) * 4.0
		var size := lerpf(5.0, 21.0, sqrt(life)) * (0.7 + _r[i] * 0.6)
		var y := course.height(clampf(x, -150, 150), -s) + size * 0.22 + life * 9.0
		multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), Vector3(x, y, -s)))
		multimesh.set_instance_color(i, Color(0.80 + 0.2 * _r[i], 0.84 + 0.16 * _r[i], 0.92 + 0.08 * _r[i], sin(life * PI) * 0.95))
