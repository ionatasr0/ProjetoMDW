extends Node
## Gerenciador de áudio por categorias (barramentos): Music, Ambient, SFX, UI, Voice, Vehicle.
## Usa pools de players (object pooling) e sons sintetizados (Synth).

const BUSES := ["Music", "Ambient", "SFX", "UI", "Voice", "Vehicle"]
const POOL_3D := 10
const POOL_UI := 4

var sfx: Dictionary = {}
var music_streams: Dictionary = {}
var ambience_streams: Dictionary = {}
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool2d: Array[AudioStreamPlayer] = []
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _current_music := ""
var _ambience: Dictionary = {}
var _engine_player: AudioStreamPlayer
var ready_done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_buses()
	Settings.apply()
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.max_distance = 40.0
		p.unit_size = 6.0
		add_child(p)
		_pool3d.append(p)
	for i in POOL_UI:
		var p2 := AudioStreamPlayer.new()
		p2.bus = "UI"
		add_child(p2)
		_pool2d.append(p2)
	_music_a = AudioStreamPlayer.new()
	_music_a.bus = "Music"
	add_child(_music_a)
	_music_b = AudioStreamPlayer.new()
	_music_b.bus = "Music"
	add_child(_music_b)
	_engine_player = AudioStreamPlayer.new()
	_engine_player.bus = "Vehicle"
	add_child(_engine_player)
	_build_sfx()


func _create_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, b)
			AudioServer.set_bus_send(idx, "Master")


func _build_sfx() -> void:
	sfx["step"] = Synth.noise_burst(0.09, 900.0, 0.002, 0.07, 0.5, 3)
	sfx["step_sand"] = Synth.noise_burst(0.12, 2200.0, 0.01, 0.09, 0.35, 5)
	sfx["swing"] = Synth.noise_burst(0.18, 3000.0, 0.05, 0.1, 0.35, 7)
	sfx["hit"] = Synth.impact(0.22, 140.0, 1800.0, 0.9)
	sfx["hit_metal"] = Synth.tone(0.25, 900.0, 600.0, "square", 0.25, 0.001, 0.2)
	sfx["shot"] = Synth.impact(0.35, 90.0, 6000.0, 1.0)
	sfx["reload"] = Synth.tone(0.12, 300.0, 500.0, "square", 0.2, 0.001, 0.05)
	sfx["empty"] = Synth.tone(0.06, 1200.0, 1100.0, "square", 0.15)
	sfx["pickup"] = Synth.tone(0.14, 600.0, 1100.0, "tri", 0.35)
	sfx["craft"] = Synth.impact(0.18, 400.0, 3500.0, 0.6)
	sfx["repair"] = Synth.tone(0.4, 220.0, 880.0, "saw", 0.25, 0.01, 0.15)
	sfx["ui_click"] = Synth.tone(0.05, 1400.0, 1200.0, "tri", 0.25, 0.001, 0.03)
	sfx["ui_open"] = Synth.tone(0.12, 500.0, 900.0, "tri", 0.25)
	sfx["ui_close"] = Synth.tone(0.12, 900.0, 500.0, "tri", 0.25)
	sfx["ui_error"] = Synth.tone(0.18, 220.0, 180.0, "square", 0.2)
	sfx["notify"] = Synth.tone(0.2, 880.0, 1320.0, "sine", 0.3)
	sfx["learn"] = Synth.tone(0.6, 440.0, 1760.0, "sine", 0.3, 0.02, 0.3)
	sfx["orion_beep"] = Synth.tone(0.09, 1800.0, 2400.0, "square", 0.12, 0.001, 0.04)
	sfx["orion_scan"] = Synth.tone(0.7, 300.0, 2400.0, "sine", 0.22, 0.05, 0.2)
	sfx["enemy_growl"] = Synth.noise_burst(0.5, 400.0, 0.05, 0.3, 0.6, 11)
	sfx["enemy_alert"] = Synth.tone(0.3, 200.0, 120.0, "saw", 0.35)
	sfx["drone_shot"] = Synth.tone(0.18, 1600.0, 400.0, "square", 0.25, 0.001, 0.1)
	sfx["hurt"] = Synth.impact(0.25, 200.0, 1200.0, 0.8)
	sfx["door"] = Synth.noise_burst(0.35, 500.0, 0.02, 0.2, 0.6, 13)
	sfx["eat"] = Synth.noise_burst(0.25, 1500.0, 0.01, 0.15, 0.4, 17)
	sfx["drink"] = Synth.tone(0.3, 300.0, 200.0, "sine", 0.3)
	sfx["build"] = Synth.impact(0.4, 120.0, 2500.0, 0.8)
	sfx["thunder"] = Synth.noise_burst(2.2, 180.0, 0.05, 1.6, 1.0, 19)
	sfx["death"] = Synth.tone(1.2, 220.0, 55.0, "saw", 0.35, 0.01, 0.8)
	sfx["puzzle_ok"] = Synth.tone(0.5, 660.0, 1320.0, "tri", 0.35)
	sfx["engine_start"] = Synth.tone(0.8, 40.0, 120.0, "saw", 0.4, 0.05, 0.2)
	sfx["bell"] = Synth.tone(1.4, 523.0, 520.0, "sine", 0.35, 0.002, 1.2)
	sfx["creak"] = Synth.creak(0.7)
	sfx["wood_crack"] = Synth.impact(0.3, 180.0, 5200.0, 1.0)
	sfx["spark"] = Synth.crackle(0.45)
	sfx["power_on"] = Synth.tone(1.1, 48.0, 60.0, "saw", 0.3, 0.02, 0.7)
	sfx["radio"] = Synth.radio(3.2)
	ambience_streams["rain"] = Synth.ambience("rain", 3.0)
	ambience_streams["wind"] = Synth.ambience("wind", 5.0)
	ambience_streams["sea"] = Synth.ambience("sea", 6.0)
	ambience_streams["night"] = Synth.ambience("night", 4.0)
	_engine_player.stream = Synth.ambience("machine", 2.0)
	ready_done = true


func _get_music(mood: String) -> AudioStreamWAV:
	if not music_streams.has(mood):
		music_streams[mood] = Synth.music_loop(mood)
	return music_streams[mood]


func play_sfx(name: String, pos: Variant = null, volume_db: float = 0.0, pitch_var: float = 0.08) -> void:
	if not sfx.has(name):
		return
	if pos == null:
		for p in _pool2d:
			if not p.playing:
				p.bus = "SFX"
				p.stream = sfx[name]
				p.volume_db = volume_db
				p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
				p.play()
				return
		return
	var best: AudioStreamPlayer3D = null
	for p in _pool3d:
		if not p.playing:
			best = p
			break
	if best == null:
		best = _pool3d[0]
	best.stream = sfx[name]
	best.global_position = pos
	best.volume_db = volume_db
	best.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	best.play()


func play_ui(name: String = "ui_click") -> void:
	if not sfx.has(name):
		return
	for p in _pool2d:
		if not p.playing:
			p.bus = "UI"
			p.stream = sfx[name]
			p.volume_db = -4.0
			p.pitch_scale = 1.0
			p.play()
			return


func set_music(mood: String, fade: float = 2.0) -> void:
	if mood == _current_music:
		return
	_current_music = mood
	var old := _music_a if _music_a.playing else _music_b
	var new_p := _music_b if old == _music_a else _music_a
	if mood == "":
		var t0 := create_tween()
		t0.tween_property(old, "volume_db", -60.0, fade)
		t0.tween_callback(old.stop)
		return
	new_p.stream = _get_music(mood)
	new_p.volume_db = -60.0
	new_p.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(new_p, "volume_db", -6.0, fade)
	if old.playing:
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.chain().tween_callback(old.stop)


func set_ambience(kind: String, volume: float) -> void:
	if not ambience_streams.has(kind):
		return
	var p: AudioStreamPlayer = _ambience.get(kind)
	if p == null:
		p = AudioStreamPlayer.new()
		p.bus = "Ambient"
		p.stream = ambience_streams[kind]
		add_child(p)
		_ambience[kind] = p
	if volume <= 0.01:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(volume)
	if not p.playing:
		p.play()


func stop_all_ambience() -> void:
	for k in _ambience:
		(_ambience[k] as AudioStreamPlayer).stop()


func set_engine(active: bool, rpm: float = 0.0) -> void:
	if active:
		if not _engine_player.playing:
			_engine_player.play()
		_engine_player.pitch_scale = 0.6 + clampf(rpm, 0.0, 1.5)
		_engine_player.volume_db = -8.0 + rpm * 4.0
	elif _engine_player.playing:
		_engine_player.stop()
