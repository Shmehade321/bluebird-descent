class_name Spray extends GPUParticles3D
## Snow thrown up by the edges.

var _p := ParticleProcessMaterial.new()


static func make(count: int, tint: Color) -> Spray:
	var s := Spray.new()
	s.amount = maxi(count, 4); s.lifetime = 0.95; s.local_coords = false; s.fixed_fps = 0; s.amount_ratio = 0.0
	s.visibility_aabb = AABB(Vector3(-14, -8, -14), Vector3(28, 18, 28))
	var p := s._p
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.24, 0.02, 0.80)
	p.gravity = Vector3(0, -6.5, 0); p.damping_min = 0.8; p.damping_max = 2.4; p.spread = 17.0; p.particle_flag_align_y = true
	var sc := CurveTexture.new(); var c := Curve.new(); c.max_value = 3.0
	c.add_point(Vector2(0, 0.5)); c.add_point(Vector2(1, 2.7)); sc.curve = c
	p.scale_min = 0.05; p.scale_max = 0.24; p.scale_curve = sc
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.75)); g.set_color(1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new(); gt.gradient = g; p.color_ramp = gt
	s.process_material = p
	var q := QuadMesh.new(); q.size = Vector2.ONE
	q.material = Models.shader_mat("soft", {color = tint, noise_tex = Models.noise(), density = 0.62, streak = 1.5})
	s.draw_pass_1 = q
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


func drive(sim: SkiSim, pos: Vector3, burst: float) -> void:
	var v := sim.speed()
	var power := 0.0
	if sim.on_snow() and v > 2.0:
		power = clampf(sim.skid * v * 0.055 + absf(sim.lean) * v * 0.020 + v * 0.0035, 0.0, 1.0)
		if sim.course.off_piste(pos.x, -pos.z) > 1.0 or sim.course.spec.get("snow") == "powder": power = clampf(power * 1.5 + v * 0.013, 0.0, 1.0)
	if sim.state == SkiSim.State.CRASH: power = clampf(v * 0.12, 0.0, 1.0)
	power = maxf(power, burst)
	amount_ratio = power
	emitting = power > 0.01
	global_position = pos + Vector3.UP * 0.08
	rotation.y = -sim.yaw
	var side := Vector3(-signf(sim.lean) * (1.5 + 4.6 * absf(sim.lean) + sim.skid * 3.4), 1.4 + 2.2 * power, 0.9)
	_p.direction = side.normalized()
	_p.initial_velocity_min = 1.0 + 3.0 * power; _p.initial_velocity_max = 2.5 + 6.5 * power
	_p.inherit_velocity_ratio = 0.35
