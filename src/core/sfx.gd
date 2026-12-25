extends Node
## Sound. One-shots use a small pool of players; loops fade by name.

const LOOPS := ["wind", "glide", "carve", "powder", "avalanche", "grind", "crowd"]
const SHOTS := ["beep", "crash", "gate", "go", "jump", "land", "ring", "split_bad", "split_good", "trick", "win"]
var _held: Array[AudioStream] = []      # kept loaded, so no race waits for the disk
var _pool: Array[AudioStreamPlayer] = []
var _loops := {}
var _want := {}
var _music := AudioStreamPlayer.new()
var _track := ""
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in SHOTS: _held.append(load("res://assets/audio/%s.ogg" % n))
	for i in 10:
		var p := AudioStreamPlayer.new(); p.bus = "Effects"; add_child(p); _pool.append(p)
	for n: String in LOOPS:
		var p := AudioStreamPlayer.new()
		var st: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n); st.loop = true
		p.stream = st; p.bus = "Effects"; p.volume_db = -80.0
		add_child(p); _loops[n] = p; _want[n] = Vector2(0, 1)
	_music.bus = "Music"; add_child(_music)


func play(n: String, vol := 1.0, pitch := 1.0) -> void:
	for p in _pool:
		if not p.playing:
			p.stream = load("res://assets/audio/%s.ogg" % n); p.volume_db = linear_to_db(maxf(vol, 0.001)); p.pitch_scale = pitch; p.play()
			return


func loop(n: String, vol: float, pitch := 1.0) -> void: _want[n] = Vector2(clampf(vol, 0.0, 1.0), pitch)


func hush() -> void: for n in _want: _want[n] = Vector2(0, 1)


func _process(dt: float) -> void:
	var k := 1.0 - exp(-10.0 * dt)
	for n: String in LOOPS:
		var p: AudioStreamPlayer = _loops[n]
		var v := lerpf(db_to_linear(p.volume_db), _want[n].x, k)
		if v < 0.004 and _want[n].x < 0.004:
			if p.playing: p.stop()
			p.volume_db = -80.0; continue
		if not p.playing: p.play(randf() * 0.8)
		p.volume_db = linear_to_db(maxf(v, 0.0002)); p.pitch_scale = clampf(lerpf(p.pitch_scale, _want[n].y, k), 0.4, 2.5)


func music(track: String, vol := 1.0) -> void:
	if _tween: _tween.kill()
	_tween = create_tween()
	if track == _track and _music.playing:
		_tween.tween_property(_music, "volume_db", linear_to_db(maxf(vol, 0.001)), 0.6); return
	_track = track
	if _music.playing: _tween.tween_property(_music, "volume_db", -40.0, 0.5)
	_tween.tween_callback(func() -> void:
		if track == "": _music.stop(); return
		var st: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % track); st.loop = track != "win"
		_music.stream = st; _music.volume_db = linear_to_db(maxf(vol, 0.001)); _music.play())
