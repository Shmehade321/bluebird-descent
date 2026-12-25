class_name BotRun
## Skis a whole event with the bot and reports what happened. No rendering.

static func run(spec: Dictionary, skill := 1.0, limit := 240.0) -> Dictionary:
	var course := Course.build(spec)
	var sim := SkiSim.new(course)
	var bot := Bot.new(skill)
	var t := 0.0; var gate := 0; var missed := 0; var rings := 0; var ring := 0; var tricks := {}; var air := 0.0; var worst := 0.0
	const DT := 1.0 / 60.0
	while sim.s() < course.length and t < limit:
		var before := sim.pos
		sim.step(DT, bot.think(sim, DT)); t += DT
		if not sim.pos.is_finite() or not sim.vel.is_finite(): return {ok = false, why = "not finite", t = t}
		worst = maxf(worst, course.height(sim.pos.x, sim.pos.z) - sim.pos.y)
		if sim.state == SkiSim.State.AIR: air += DT
		for e in sim.events: if e.type == "trick": tricks[e.name] = tricks.get(e.name, 0) + 1
		sim.events.clear()
		while gate < course.gates.size() and course.gates[gate].s <= sim.s():
			var g := course.gates[gate]
			var f := inverse_lerp(-before.z, sim.s(), g.s)
			if absf(lerpf(before.x, sim.pos.x, f) - g.x) > g.w * 0.5: missed += 1
			gate += 1
		while ring < course.rings.size() and -course.rings[ring].pos.z <= sim.s():
			if course.ring_hit(ring, before, sim.pos): rings += 1
			ring += 1
	return {ok = sim.s() >= course.length, t = t, crashes = sim.crashes, missed = missed, gates = course.gates.size(), rings = rings, ring_total = course.rings.size(),
		score = sim.score, top = sim.top_speed * 2.237, air = air, tricks = tricks, sunk = worst, drop = course.drop(), trees = course.o_pos.size(), kickers = course.kickers.size()}
