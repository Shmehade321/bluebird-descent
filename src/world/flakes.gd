class_name Flakes extends MultiMeshInstance3D
## Falling snow around the camera, moved entirely in the vertex shader.

static func make(count: int, tint: Color, storm: bool) -> Flakes:
	var n := Flakes.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2.ONE * 2.0
	mm.mesh = q; mm.instance_count = count
	var r := RandomNumberGenerator.new(); r.seed = 2
	for i in count:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	n.multimesh = mm
	n.material_override = Models.shader_mat("flakes", {color = tint, drift = Vector3(3.5, -2.6, 5.0) if storm else Vector3(0.7, -1.4, 0.3)})
	n.custom_aabb = AABB(Vector3.ONE * -9000.0, Vector3.ONE * 18000.0)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func set_motion(v: Vector3) -> void: (material_override as ShaderMaterial).set_shader_parameter("cam_vel", v)
