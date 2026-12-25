class_name Tricks
## Turns what happened in the air into a trick name and a score.

const GRABS := ["", "Mute", "Safety", "Japan", "Tail Grab"]

static func judge(spin_deg: float, flip_deg: float, grab: int, grab_time: float, airtime: float, switch_in: bool) -> Dictionary:
	var half_spins := roundi(absf(spin_deg) / 180.0)
	var flips := roundi(absf(flip_deg) / 360.0)
	var parts: PackedStringArray = []
	var pts := 0.0
	if switch_in and (half_spins or flips): parts.append("Switch"); pts += 120.0
	var many: String = ["", "", "Double ", "Triple "][mini(flips, 3)]
	if flips and half_spins > 1:
		parts.append("%sCork %d" % [many, half_spins * 180])
	elif flips:
		parts.append(many + ("Backflip" if flip_deg > 0.0 else "Frontflip"))
	elif half_spins:
		parts.append(str(half_spins * 180))
	pts += 130.0 * pow(half_spins, 1.35) + 420.0 * pow(flips, 1.4)
	if grab > 0 and grab_time > 0.18:
		parts.append(GRABS[grab]); pts += 110.0 + 210.0 * minf(grab_time, 1.6)
	if parts.is_empty():
		if airtime < 1.25: return {}
		parts.append("Big Air")
	pts += 70.0 * maxf(airtime - 0.8, 0.0)
	return {name = " ".join(parts), score = roundi(pts / 10.0) * 10}
