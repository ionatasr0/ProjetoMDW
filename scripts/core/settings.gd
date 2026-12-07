extends Node
## Configurações persistentes (user://settings.cfg): gráficos, áudio, controles, acessibilidade.

const PATH := "user://settings.cfg"

const QUALITY_PRESETS := {
	"baixa": {"render_scale": 0.7, "shadows": false, "vegetation": 0.4, "view_distance": 55.0, "particles": 0.4},
	"media": {"render_scale": 0.75, "shadows": true, "vegetation": 0.7, "view_distance": 75.0, "particles": 0.7},
	"alta": {"render_scale": 1.0, "shadows": true, "vegetation": 1.0, "view_distance": 100.0, "particles": 1.0},
}

var data: Dictionary = {}

const DEFAULTS := {
	"quality": "media",
	"render_scale": 0.75,
	"shadows": true,
	"vegetation": 0.7,
	"view_distance": 75.0,
	"particles": 0.7,
	"fps_cap": 30,
	"aim_assist": true,         ## mira assistida nas armas de longe
	"damage_numbers": true,     ## números de dano sobre o inimigo
	"vol_master": 0.9,
	"vol_music": 0.6,
	"vol_ambient": 0.8,
	"vol_sfx": 0.9,
	"vol_ui": 0.8,
	"vol_voice": 1.0,
	"vol_vehicle": 0.8,
	"touch_scale": 1.0,
	"field_dead_zone": 0.12,
	"touch_opacity": 0.75,
	"touch_layout": {},
	"camera_sensitivity": 1.0,
	"show_diagnostics": false,
	"vibration": true,
	"subtitles": true,
	"text_scale": 1.0,
	"high_contrast": false,
	"auto_aim": true,
	"default_difficulty": "sobrevivente",
}


func _ready() -> void:
	load_settings()
	apply()


func load_settings() -> void:
	data = DEFAULTS.duplicate(true)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for key in DEFAULTS.keys():
			if cfg.has_section_key("mdw", key):
				data[key] = cfg.get_value("mdw", key)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in data.keys():
		cfg.set_value("mdw", key, data[key])
	cfg.save(PATH)


func get_value(key: String) -> Variant:
	return data.get(key, DEFAULTS.get(key))


func set_value(key: String, value: Variant, persist: bool = true) -> void:
	data[key] = value
	if persist:
		save_settings()
	apply()


func apply_quality_preset(preset: String) -> void:
	var p: Dictionary = QUALITY_PRESETS.get(preset, QUALITY_PRESETS["media"])
	data["quality"] = preset
	for k in p:
		data[k] = p[k]
	save_settings()
	apply()


func apply() -> void:
	Engine.max_fps = int(get_value("fps_cap"))
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = clampf(float(get_value("render_scale")), 0.5, 1.0)
	_apply_audio()
	Events.settings_changed.emit()


func _apply_audio() -> void:
	var map := {
		"Master": "vol_master", "Music": "vol_music", "Ambient": "vol_ambient", "SFX": "vol_sfx",
		"UI": "vol_ui", "Voice": "vol_voice", "Vehicle": "vol_vehicle",
	}
	for bus_name in map:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			var v := clampf(float(get_value(map[bus_name])), 0.0, 1.0)
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
			AudioServer.set_bus_mute(idx, v <= 0.001)


func vibrate(ms: int = 40) -> void:
	if bool(get_value("vibration")) and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)
