class_name Catalog
## All authored content: resorts, events, story, gear.

const K := Course.Kind

const RESORTS := {
	colorado = {name = "Bluebird Basin", state = "Colorado", pin = "colorado", sky = "bluebird", props = "home",
		blurb = "Two lifts, one lodge, and the best snow nobody has heard of. Home."},
	vermont = {name = "Maple Notch", state = "Vermont", pin = "vermont", sky = "overcast", props = "village",
		blurb = "Narrow trails cut through old spruce, polished to blue ice by January."},
	michigan = {name = "Keweenaw Lights", state = "Michigan", pin = "michigan", sky = "night", props = "park",
		blurb = "A small hill, a loud crowd, and lake-effect snow falling through the floodlights."},
	utah = {name = "Red Mesa", state = "Utah", pin = "utah", sky = "golden", props = "mesa",
		blurb = "Dry desert powder stacked against red sandstone."},
	california = {name = "Sierra Crown", state = "California", pin = "california", sky = "sunset", props = "village",
		blurb = "The longest, fastest hill on the tour. It ends in the last light of the day."},
	alaska = {name = "Raven Spine", state = "Alaska", pin = "alaska", sky = "aurora", props = "wild",
		blurb = "No trails, no nets. A helicopter drops you off and leaves."},
}

const TREES := {
	colorado = [K.SPRUCE, K.SPRUCE, K.FIR, K.ASPEN, K.SAPLING], vermont = [K.SPRUCE, K.FIR, K.FIR, K.SAPLING],
	michigan = [K.SPRUCE, K.SAPLING, K.ASPEN], utah = [K.FIR, K.ASPEN, K.SAPLING, K.SPRUCE],
	california = [K.SPRUCE, K.SPRUCE, K.FIR], alaska = [K.SPRUCE, K.SAPLING, K.SAPLING],
}
const DENSITY := {colorado = 0.62, vermont = 0.85, michigan = 0.5, utah = 0.42, california = 0.6, alaska = 0.22}

const TYPES := {
	slalom = {label = "Slalom", kind = "time", tip = "Pass between each pair of poles. A missed gate costs 2 seconds."},
	gs = {label = "Giant Slalom", kind = "time", tip = "Start the turn above the gate, then let the skis run."},
	downhill = {label = "Downhill", kind = "time", tip = "Hold your tuck. Every time you stand up, the wind takes speed."},
	skicross = {label = "Ski Cross", kind = "place", tip = "Four skiers, one track. Soak up the rollers and save Flow for the straights."},
	slopestyle = {label = "Slopestyle", kind = "score", tip = "Variety scores. Repeating a trick is worth less each time."},
	freeride = {label = "Freeride", kind = "score", tip = "Ride through the rings, send the drops, stay off the trees."},
	avalanche = {label = "Escape", kind = "survive", tip = "Do not stop. Do not look back."},
}

const EVENTS: Array[Dictionary] = [
	{id = "home_1", resort = "colorado", type = "freeride", title = "First Tracks", seed = 411, length = 760, pitch = 0.26, width = 34, snow = "groomed", time = "morning", density = 0.4, cash = 200, tutorial = true,
		before = [["walt", "Forty-one winters I've opened this hill. Never once got tired of the first run."], ["wren", "Any fresh snow, Grandpa?"], ["walt", "Eleven inches, and not a track in it. Go on. Remind your legs what they're for."]],
		after = [["mari", "Wren! Did you see the letter on the lodge door?"], ["walt", "It's nothing."], ["mari", "It says the bank wants the whole note by April first, Walt. That's not nothing."]]},
	{id = "home_2", resort = "colorado", type = "gs", title = "Town Race", seed = 22, length = 900, pitch = 0.27, cash = 400,
		before = [["mari", "The American Winter Tour takes a wildcard from every town race. Win the season and it's a quarter of a million dollars."], ["wren", "I haven't raced since I was seventeen."], ["mari", "So you're well rested."]],
		after = [["june", "You drop your inside hand and you're scared of the fall line. Everything else, I can work with."], ["wren", "You're June Okafor. You had a World Cup podium."], ["june", "I had one good winter. You're about to have one too. Pack a bag."]]},
	{id = "vt_1", resort = "vermont", type = "slalom", title = "Blue Ice", seed = 35, length = 640, pitch = 0.25, width = 14, snow = "ice", cash = 500,
		before = [["june", "Eastern snow. You can read a newspaper through it."], ["wren", "How do I hold an edge on that?"], ["june", "Early. Be patient, be early, and don't touch the brakes in the turn."]],
		after = [["dax", "Cute run. Bluebird Basin, right? I heard they're bulldozing that place."], ["wren", "Who told you that?"], ["dax", "My sponsor. They're the ones buying the bulldozers."]]},
	{id = "vt_2", resort = "vermont", type = "gs", title = "Covered Bridge", seed = 57, length = 1100, pitch = 0.28, width = 15, snow = "ice", cash = 600,
		before = [["mari", "I looked it up. Summit Holdings owns Dax's contract and the option on our bank note."], ["wren", "So if I lose, they get the hill."], ["june", "Then stop reading and go tune your edges."]],
		after = [["june", "Better. You looked at the gate after the gate."], ["wren", "Was that a compliment?"], ["june", "It was an observation."]]},
	{id = "vt_3", resort = "vermont", type = "skicross", title = "Notch Cup", seed = 63, length = 1050, pitch = 0.25, width = 16, bend = 44, cash = 800, rivals = [0.80, 0.86, 0.90],
		before = [["dax", "Ski cross. No clock to hide behind."], ["wren", "I wasn't hiding."], ["dax", "Then try to stay in the picture."]],
		after = [["mari", "The lodge has your race on the big screen. Walt pretended he had something in his eye."], ["wren", "Tell him it's a long season."]]},
	{id = "mi_1", resort = "michigan", type = "slopestyle", title = "Friday Night Lights", seed = 71, length = 880, pitch = 0.27, width = 17, cash = 700,
		before = [["mari", "Overall points count every discipline. That means the park."], ["june", "I raced downhill. I know nothing about the park."], ["mari", "That's fine. I grew up in one."]],
		after = [["mari", "They were ringing cowbells for you, Wren. Actual cowbells."], ["june", "I may have been ringing one."]]},
	{id = "mi_2", resort = "michigan", type = "slalom", title = "Under the Lamps", seed = 82, length = 700, pitch = 0.26, width = 14, snow = "groomed", cash = 700,
		before = [["june", "Night slalom. Flat light, long shadows. Trust your feet, not your eyes."], ["wren", "Is that how you crashed?"], ["june", "I crashed because I stopped trusting either one."]],
		after = [["june", "Your father was in the start house that day. He's the one who skied down to me."], ["wren", "He never said."], ["june", "He wouldn't. I owe your family a winter. That's why I'm here."]]},
	{id = "mi_3", resort = "michigan", type = "skicross", title = "Lake Effect", seed = 98, length = 1150, pitch = 0.25, width = 16, bend = 40, cash = 900, rivals = [0.84, 0.88, 0.92],
		before = [["dax", "You're third overall. That's adorable."], ["wren", "You're four points ahead of me."], ["dax", "...Three. They corrected it."]],
		after = [["mari", "Second overall! The Marquette radio station called you 'the kid from the hill with two lifts'."], ["wren", "Three, if the rope tow's running."]]},
	{id = "ut_1", resort = "utah", type = "slopestyle", title = "Red Rock Park", seed = 104, length = 1000, pitch = 0.28, width = 18, cash = 900,
		before = [["mari", "Big jumps, slow sunset. Spin it, flip it, grab it, and don't do the same thing twice."], ["wren", "What if I miss a landing?"], ["mari", "Then miss it with style."]],
		after = [["dax", "That cork was clean."], ["wren", "Was that a compliment?"], ["dax", "Don't make it weird."]]},
	{id = "ut_2", resort = "utah", type = "freeride", title = "Powder Day", seed = 118, length = 1150, pitch = 0.36, width = 46, snow = "powder", density = 0.5, rocks = 0.2, cash = 1000,
		before = [["june", "Two feet overnight. Tour's cancelled the morning, so today you just ski."], ["wren", "Is this a training exercise?"], ["june", "It's a reminder."]],
		after = [["wren", "I'd forgotten it could feel like that."], ["june", "So had I. Same time tomorrow?"]]},
	{id = "ut_3", resort = "utah", type = "downhill", title = "Mesa Super-G", seed = 121, length = 1500, pitch = 0.33, width = 20, cash = 1100,
		before = [["june", "First speed event. The hill will feel too fast for about four seconds."], ["wren", "And then?"], ["june", "Then you'll want more of it. That's the dangerous part."]],
		after = [["mari", "Seventy-something miles an hour, Wren. My car doesn't do that."], ["june", "Your car has snow tires from 2009."]]},
	{id = "ca_1", resort = "california", type = "downhill", title = "The Crown", seed = 133, length = 1800, pitch = 0.35, width = 21, cash = 1300,
		before = [["june", "This is the one. This is where I went down."], ["wren", "Where?"], ["june", "Third roller. Stay low, stay left, and wave to it for me."]],
		after = [["june", "I watched the whole thing. I didn't close my eyes once."], ["wren", "Third roller says hello."]]},
	{id = "ca_2", resort = "california", type = "slopestyle", title = "Golden State", seed = 142, length = 1120, pitch = 0.29, width = 18, cash = 1200,
		before = [["mari", "Summit's CEO flew in. Preston Vale. He shook my hand like he was checking it for rust."], ["wren", "What did he want?"], ["mari", "To know if you'd sign with them. I told him to ask you at the finish."]],
		after = [["vale", "Sign with Summit and the note goes away. We'd keep the name. Bluebird Residences."], ["wren", "Residences."], ["vale", "Slopeside."], ["wren", "No."]]},
	{id = "ca_3", resort = "california", type = "skicross", title = "Alpenglow Cross", seed = 156, length = 1300, pitch = 0.27, width = 17, bend = 46, cash = 1400, rivals = [0.88, 0.92, 0.96],
		before = [["dax", "Did he do the 'slopeside' thing?"], ["wren", "You knew about it?"], ["dax", "I learned to ski at Bluebird. Your grandpa taught me on the rope tow. I didn't know they'd... just race, okay?"]],
		after = [["wren", "He taught you to keep your hands up, too. I can tell."], ["dax", "He used to throw snowballs at us if we dropped them."], ["wren", "He still does."]]},
	{id = "ak_1", resort = "alaska", type = "freeride", title = "Spine Lines", seed = 163, length = 1400, pitch = 0.42, width = 52, snow = "powder", density = 0.18, rocks = 0.45, cash = 1500,
		before = [["june", "Last stop before the final. No gates. The judges want a line nobody else would ski."], ["wren", "And if the line's a bad idea?"], ["june", "Then you'll know by the second turn. Pick another."]],
		after = [["mari", "Wren, come in. Dax went up for a second lap and the wind just loaded that whole face."], ["wren", "Where is he?"], ["mari", "Two ridges over. His radio's dead."]]},
	{id = "ak_2", resort = "alaska", type = "avalanche", title = "Whiteout", seed = 171, length = 1500, pitch = 0.40, width = 48, snow = "powder", density = 0.2, rocks = 0.35, time = "storm", cash = 1500,
		before = [["wren", "DAX! The bowl's cracking! Ski! Ski now!"], ["dax", "Which way?"], ["wren", "Follow my flares and do not stop!"]],
		after = [["dax", "You came back up for me."], ["wren", "Hands up, or he'll throw snowballs."], ["dax", "My contract has a morals clause. Funny thing is, so does theirs. I kept every email."]]},
	{id = "fin_1", resort = "colorado", type = "skicross", title = "Homecoming", seed = 182, length = 1350, pitch = 0.27, width = 17, bend = 46, cash = 2000, rivals = [0.90, 0.94, 0.98],
		before = [["walt", "They moved the tour final here. Here! I've had to buy a second coffee pot."], ["dax", "Mr. Halloran. I came to say..."], ["walt", "Hands up, Mercer. I can see them drooping from here."]],
		after = [["june", "One race left. Whoever wins tomorrow wins the winter."], ["wren", "Any advice?"], ["june", "No. You know this hill better than I ever will."]]},
	{id = "fin_2", resort = "colorado", type = "downhill", title = "Bluebird Descent", seed = 197, length = 2100, pitch = 0.35, width = 21, cash = 5000,
		before = [["walt", "It snowed all night. Look at that sky."], ["wren", "Bluebird day."], ["walt", "I named this place for a morning like this. Go on, kid. First tracks."]],
		after = [["mari", "WREN HALLORAN WINS THE AMERICAN WINTER TOUR! I'm on the radio! I don't have a radio show! They just gave me the microphone!"], ["vale", "This isn't finished."], ["dax", "It is, actually. My lawyer sent you something."], ["walt", "Paid in full. Forty-two winters, then."], ["june", "You'll need a ski school. I happen to be free."], ["wren", "Lifts open at nine. Last one down buys the cocoa."]]},
]

const CAST := {
	wren = {name = "Wren Halloran", role = "Wildcard", color = "f0473e"}, walt = {name = "Walt Halloran", role = "Owner, Bluebird Basin", color = "e0a04a"},
	june = {name = "June Okafor", role = "Coach", color = "2bb3a3"}, mari = {name = "Mari Vega", role = "Ski tech, best friend", color = "b07be8"},
	dax = {name = "Dax Mercer", role = "Tour leader", color = "4c8dff"}, vale = {name = "Preston Vale", role = "CEO, Summit Holdings", color = "9aa4b2"},
}

const SKIS: Array[Dictionary] = [
	{id = "rental", name = "Lodge Rentals", cost = 0, grip = 1.0, glide = 1.0, air = 1.0, powder = 1.0, a = "c9ced6", b = "3a4150", text = "Older than you. They know the way down."},
	{id = "edge", name = "Notch SL", cost = 1200, grip = 1.22, glide = 1.02, air = 0.95, powder = 0.85, a = "e8413a", b = "ffffff", text = "Bites into ice. Best for slalom and giant slalom."},
	{id = "twin", name = "Lakeside Twin", cost = 1800, grip = 1.03, glide = 1.02, air = 1.28, powder = 1.05, a = "ffcb3d", b = "20242e", text = "Quick to spin. Best for slopestyle."},
	{id = "fat", name = "Mesa 118", cost = 2600, grip = 1.03, glide = 1.05, air = 1.10, powder = 1.6, a = "ff7a3c", b = "3c1f4d", text = "Floats over deep snow. Best for freeride."},
	{id = "speed", name = "Crown DH", cost = 3800, grip = 1.10, glide = 1.32, air = 0.90, powder = 0.95, a = "1f55d6", b = "f4f7ff", text = "Long, stiff and quiet at eighty. Best for downhill and ski cross."},
	{id = "blue", name = "Bluebird Signature", cost = 9000, grip = 1.22, glide = 1.30, air = 1.22, powder = 1.4, a = "2f8fe8", b = "ffd27a", text = "Walt pressed them by hand. Good at everything."},
]
# jacket, accent, pants, helmet
const OUTFITS: Array[Dictionary] = [
	{id = "home", name = "Hometown Red", cost = 0, c = ["d8342f", "f3f4f6", "1d2a44", "f3f4f6"]},
	{id = "pine", name = "Patrol Pine", cost = 500, c = ["1f6b4f", "f2c14e", "22262e", "1f6b4f"]},
	{id = "neon", name = "Night Session", cost = 700, c = ["7a3cf0", "2ff3c4", "15151f", "2ff3c4"]},
	{id = "mesa", name = "Mesa Dust", cost = 700, c = ["d9824a", "4a2c3f", "e8d8c3", "4a2c3f"]},
	{id = "retro", name = "Retro '84", cost = 900, c = ["ffffff", "ff4fa0", "19b5d8", "ffe14d"]},
	{id = "stars", name = "Tour Champion", cost = 0, c = ["16357a", "e23a3a", "f5f7fb", "ffffff"], locked = "fin_2"},
]
const RIVAL_LOOKS := [["1b1f2a", "4c8dff", "11141c", "4c8dff"], ["f2b035", "2a2a2a", "3b3f4a", "f2b035"], ["3a9d5d", "ffffff", "2b2f3a", "ffffff"]]
const RIVAL_NAMES := ["Dax Mercer", "Cole Bratt", "Ty Lindqvist"]


static func event(id: String) -> Dictionary:
	for e in EVENTS: if e.id == id: return full(e)
	return {}


## Fills in everything a course needs that the event did not state.
static func full(e: Dictionary) -> Dictionary:
	var d := e.duplicate()
	d.trees = TREES[d.resort]
	d.merge({density = DENSITY[d.resort], snow = "groomed", width = 17, bend = 34, rocks = 0.05, sky = RESORTS[d.resort].sky})
	if d.resort == "utah": d.rock_kinds = [K.HOODOO, K.ROCK_A, K.ROCK_C]; d.rocks = maxf(d.rocks, 0.14)
	if d.get("time", "") == "storm": d.sky = "storm"
	if d.get("time", "") == "morning": d.sky = "morning"
	return d


## A run outside the story: any resort, any discipline, any seed.
static func custom(resort: String, type: String, p_seed: int) -> Dictionary:
	var r := RandomNumberGenerator.new(); r.seed = p_seed
	var free := type == "freeride"
	var pitch: float = {slalom = 0.26, gs = 0.28, downhill = 0.34, skicross = 0.26, slopestyle = 0.28, freeride = 0.37}[type]
	return full({id = "free_%s_%s_%d" % [resort, type, p_seed], resort = resort, type = type, title = TYPES[type].label, seed = p_seed, custom = true, cash = 150,
		length = {slalom = 700, gs = 1100, downhill = 1700, skicross = 1200, slopestyle = 1050, freeride = 1250}[type] * r.randf_range(0.9, 1.1), pitch = pitch * r.randf_range(0.94, 1.06),
		width = 48 if free else {slalom = 14, gs = 16, downhill = 21}.get(type, 17), snow = "powder" if free else ("ice" if resort == "vermont" else "groomed"), rivals = [0.86, 0.91, 0.95]})


static func find(list: Array[Dictionary], id: String) -> Dictionary:
	for x in list: if x.id == id: return x
	return list[0]


## Gold, silver and bronze marks. `par` comes from the bot's run of the same course.
static func medals(type: String, par: float) -> Array:
	match TYPES[type].kind:
		"time": return [snappedf(par * 1.03, 0.1), snappedf(par * 1.10, 0.1), snappedf(par * 1.25, 0.1)]
		"score": return [snappedf(par * 0.95, 50), snappedf(par * 0.65, 50), snappedf(par * 0.35, 50)]
	return []
