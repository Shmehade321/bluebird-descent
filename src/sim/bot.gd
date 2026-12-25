class_name Bot extends RefCounted
## Skis the racing line with the same controls a player has. Used for rivals, medal times and tests.

var skill := 1.0            # 1 is a strong run; lower is slower and looser
var offset := 0.0           # keeps rivals out of each other's tracks
var c := SkiSim.Controls.new()
var _wobble := 0.0
var _trick := -1
var _n := 0
var _t := 0.0


func _init(p_skill := 1.0, p_offset := 0.0, p_seed := 0) -> void:
	skill = p_skill; offset = p_offset; _wobble = p_seed * 1.7


func think(sim: SkiSim, dt: float) -> SkiSim.Controls:
	_t += dt
	var v := sim.speed()
	var course := sim.course
	c.pitch = 0.0; c.grab = 0; c.flow = false; c.brake = false
	if sim.state == SkiSim.State.AIR:
		_air(sim); return c
	_trick = -1
	c.jump = false
	var s := sim.s()
	var reach := clampf(4.0 + v * 0.42, 6.0, 26.0)
	var wide := offset
	var want := course.sample(course.line, s + reach) + wide + sin(_t * 0.9 + _wobble) * 1.6 * (1.0 - skill)
	var aim := atan2(want - sim.pos.x, reach)
	c.steer = clampf(wrapf(aim - sim.yaw, -PI, PI) * 4.2, -1.0, 1.0)
	var limit := course.sample(course.line_v, s + v * 0.25) * lerpf(0.62, 1.0, skill)
	if course.type == "slopestyle": limit = minf(limit, 19.0)
	c.brake = v > limit + 1.0
	c.tuck = not c.brake and v < limit * 0.96 and absf(c.steer) < 0.4 and _t * skill > 0.5
	c.flow = skill > 0.9 and course.type != "slopestyle" and sim.flow > 0.5 and absf(c.steer) < 0.3
	for r in course.rails:                                         # hop on to a rail
		var d: float = r.s - s
		if d < 9.0 and d > 1.6: c.jump = true
	return c


func _air(sim: SkiSim) -> void:
	c.steer = 0.0; c.tuck = false; c.jump = false
	if _trick < 0:
		_trick = 0
		if sim.course.type in ["slopestyle", "freeride"]:
			for k in sim.course.kickers:
				if absf(sim.s() - k.s) < 9.0 and absf(sim.pos.x - k.wx) < k.w * 0.6: _n += 1; _trick = _n % 3 + 1
	var turn := absf(sim.spin) + absf(sim.flip)
	match _trick:
		1: c.steer = 1.0 if turn < 300.0 else 0.0
		2: c.pitch = 1.0 if turn < 300.0 else 0.0
		3: c.steer = -1.0 if turn < 120.0 else 0.0; c.grab = 1 + _n % 4 if sim.airtime < 0.9 else 0
