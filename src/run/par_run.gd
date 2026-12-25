class_name ParRun
## Sets medal marks for runs outside the story by having the bot ski them first.

static func mark(spec: Dictionary) -> float:
	var course := Course.build(spec)
	var sim := SkiSim.new(course); var bot := Bot.new()
	var t := 0.0; var ring := 0; var rings := 0; var gate := 0; var missed := 0
	const DT := 1.0 / 60.0
	while sim.s() < course.length and t < 240.0:
		var before := sim.pos
		sim.step(DT, bot.think(sim, DT)); t += DT
		sim.events.clear()
		while ring < course.rings.size() and -course.rings[ring].pos.z <= sim.s():
			if course.ring_hit(ring, before, sim.pos): rings += 1
			ring += 1
		while gate < course.gates.size() and course.gates[gate].s <= sim.s():
			if absf(sim.pos.x - course.gates[gate].x) > course.gates[gate].w * 0.5: missed += 1
			gate += 1
	return t + missed * 2.0 if Catalog.TYPES[course.type].kind == "time" else float(maxi(sim.score + rings * 250, 500))
