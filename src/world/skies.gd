class_name Skies
## Light, sky and weather for each mood.

const P := {
	bluebird = {exp = 1.02, elev = 38.0, az = 38.0, sun = "fff0d6", energy = 1.18, ambient = "7fb0f2", amb = 0.50, top = "1a59b8", mid = "4f9fe6", low = "cfe6f7", fog = "b9d8f2", density = 0.00010, cover = 0.20, lit = "ffffff", dark = "d3e0ee", flakes = 0.0, pano = "bluebird", real = 47.9, gain = [0.9, 1.05, 1.15], bounce = "c9d6e6"},
	morning = {exp = 1.0, elev = 18.0, az = 62.0, sun = "ffd9a8", energy = 1.20, ambient = "7fa6e6", amb = 0.52, top = "2560b4", mid = "86b8e8", low = "ffe3c4", fog = "dcd9e2", density = 0.00024, cover = 0.30, lit = "fff1df", dark = "d5cbd8", flakes = 0.0, pano = "morning", real = 20.2, gain = [0.60, 0.62, 0.68], bounce = "cfc8c8"},
	overcast = {exp = 0.97, elev = 40.0, az = -30.0, sun = "e8eef6", energy = 0.62, ambient = "a9bcd4", amb = 0.74, top = "8fa1b6", mid = "b3c1cf", low = "d5dde5", fog = "ccd6e0", density = 0.0011, cover = 0.86, lit = "dfe6ed", dark = "a6b4c3", flakes = 0.7, glow = 0.15, pano = "overcast", real = 22.5, gain = [2.3, 2.3, 2.35], bounce = "b4bcc6"},
	golden = {exp = 0.98, elev = 17.0, az = -48.0, sun = "ffc27c", energy = 1.36, ambient = "8297da", amb = 0.52, top = "2c5fae", mid = "8fb2dc", low = "ffd09a", fog = "f0c9a4", density = 0.00020, cover = 0.32, lit = "ffe6c6", dark = "d9a08c", flakes = 0.0, pano = "golden", real = 19.1, gain = [0.55, 0.52, 0.52], bounce = "d8c4b0"},
	sunset = {elev = 8.0, az = -34.0, sun = "ff9a5c", energy = 1.55, ambient = "8088cc", amb = 0.60, top = "27407f", mid = "a870a0", low = "ffa468", fog = "e39c86", density = 0.00022, cover = 0.42, lit = "ffb98a", dark = "8d5c86", flakes = 0.0, pano = "sunset", real = 6.1, gain = [0.62, 0.56, 0.60], bounce = "c09a98"},
	night = {elev = 42.0, az = 25.0, sun = "8fb0ff", energy = 0.26, ambient = "3a4d80", amb = 0.44, top = "040a1c", mid = "0b1836", low = "1b2c52", fog = "131f40", density = 0.0010, cover = 0.34, lit = "26355c", dark = "101a36", flakes = 1.0, stars = 0.7, lamps = 1.0, glow = 0.35, bounce = "141c30"},
	aurora = {elev = 28.0, az = -20.0, sun = "a9c8ff", energy = 0.62, ambient = "50687f", amb = 0.72, top = "050d26", mid = "0f2a50", low = "2c5a78", fog = "1d3e5c", density = 0.00022, cover = 0.18, lit = "2f4a6c", dark = "16263f", flakes = 0.0, stars = 1.0, aurora = 1.0, glow = 0.4, bounce = "24405a"},
	storm = {exp = 0.95, elev = 32.0, az = 30.0, sun = "cfdcec", energy = 0.55, ambient = "8ea3bc", amb = 0.85, top = "5f7186", mid = "8798a9", low = "b3bfca", fog = "b3bfca", haze_top = 0.42, density = 0.0030, cover = 0.95, lit = "a3b0bd", dark = "6a7887", flakes = 1.6, glow = 0.05, pano = "overcast", real = 22.5, gain = [1.5, 1.55, 1.6], bounce = "98a2ac"},
}


static func c(d: Dictionary, k: String) -> Color: return Color(d[k])


static func apply(root: Node3D, mood: String) -> Dictionary:
	var d: Dictionary = P[mood]
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = c(d, "sun"); sun.light_energy = d.energy * 0.66
	sun.rotation_degrees = Vector3(-d.elev, 180.0 + d.az, 0.0)   # the sun sits ahead of the skier, off to one side
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06; sun.shadow_normal_bias = 1.6
	sun.shadow_opacity = 0.92
	root.add_child(sun)

	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = Models.shader_mat("sky", {top = c(d, "top"), mid = c(d, "mid"), low = c(d, "low"), sun_color = c(d, "sun"), cloud_lit = c(d, "lit"), cloud_dark = c(d, "dark"),
		cover = d.cover, stars = d.get("stars", 0.0), aurora = d.get("aurora", 0.0), sun_glow = d.get("glow", 1.0), noise_tex = Models.noise(), bounce = c(d, "bounce") if d.has("bounce") else c(d, "low") * 0.8})
	if d.has("pano"):                                        # a real sky, turned so that its sun meets ours
		var m: ShaderMaterial = sky.sky_material
		m.set_shader_parameter("pano", load("res://assets/skies/%s.webp" % d.pano)); m.set_shader_parameter("photo", 1.0)
		m.set_shader_parameter("haze_top", d.get("haze_top", 0.085))
		m.set_shader_parameter("gain", Vector3(d.gain[0], d.gain[1], d.gain[2])); m.set_shader_parameter("sun_az", deg_to_rad(d.az))
		m.set_shader_parameter("warp", log(d.real / 90.0) / log(d.elev / 90.0))
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY      # blue from above, snow light from below
	env.ambient_light_color = c(d, "ambient"); env.ambient_light_sky_contribution = 0.75; env.ambient_light_energy = d.amb
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 5.0; env.tonemap_exposure = d.get("exp", 1.12)
	env.fog_enabled = true
	env.fog_light_color = c(d, "fog"); env.fog_density = d.density
	env.fog_sun_scatter = 0.12 * d.get("glow", 1.0)
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.55; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.25
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.10; env.adjustment_saturation = 0.86 if d.has("stars") else 1.14
	var we := WorldEnvironment.new()
	we.name = "Env"; we.environment = env
	root.add_child(we)
	return d
