class_name PerfPanel
extends PanelContainer
## Painel de desempenho da cena de teste: FPS, tempo de frame (média e pior no último
## segundo), chamadas de desenho, renderer/GPU e ajuste da escala de renderização 3D.

signal render_scale_changed(value: float)

var label: Label
var scale_label: Label
var _acc: float = 0.0
var _frames: int = 0
var _worst: float = 0.0
var _samples: PackedFloat32Array = PackedFloat32Array()
var _text_fps: String = ""
var render_scale: float = 0.75
var fps_cap: int = 30


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.04, 0.05, 0.72)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	add_child(vb)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.75))
	vb.add_child(label)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	hb.add_child(_btn("−", func() -> void: set_render_scale(render_scale - 0.05)))
	scale_label = Label.new()
	scale_label.add_theme_font_size_override("font_size", 17)
	hb.add_child(scale_label)
	hb.add_child(_btn("+", func() -> void: set_render_scale(render_scale + 0.05)))
	var cap_btn := _btn("FPS máx: 30", Callable())
	cap_btn.pressed.connect(func() -> void:
		fps_cap = 60 if fps_cap == 30 else (0 if fps_cap == 60 else 30)
		Engine.max_fps = fps_cap
		cap_btn.text = "FPS máx: %s" % (str(fps_cap) if fps_cap > 0 else "livre"))
	hb.add_child(cap_btn)
	fps_cap = Engine.max_fps if Engine.max_fps > 0 else 30
	Engine.max_fps = fps_cap
	cap_btn.text = "FPS máx: %d" % fps_cap
	_update_scale_label()


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(56, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func set_render_scale(v: float) -> void:
	render_scale = clampf(snappedf(v, 0.05), 0.5, 1.0)
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = render_scale
	_update_scale_label()
	render_scale_changed.emit(render_scale)


func _update_scale_label() -> void:
	if scale_label:
		scale_label.text = " Escala 3D: %.2f " % render_scale


static func renderer_name() -> String:
	var m: String = RenderingServer.get_current_rendering_method()
	match m:
		"gl_compatibility":
			return "Compatibility (GLES3)"
		"mobile":
			return "Mobile (Vulkan)"
		"forward_plus":
			return "Forward+"
	return m


func _process(delta: float) -> void:
	_acc += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	_samples.append(delta)
	if _acc >= 1.0:
		var avg_ms: float = _acc / _frames * 1000.0
		var sorted := _samples.duplicate()
		sorted.sort()
		var p99: float = sorted[int(clampf(sorted.size() * 0.99, 0, sorted.size() - 1))] * 1000.0
		_text_fps = "FPS %d   frame %.1f ms (pior %.1f, p99 %.1f)" % [_frames, avg_ms, _worst * 1000.0, p99]
		_acc = 0.0
		_frames = 0
		_worst = 0.0
		_samples.clear()
	var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var cpu_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	label.text = "%s\nCPU proc %.1f ms   draw calls %d   tris %dk\n%s · %s" % [
		_text_fps, cpu_ms, dc, prims / 1000, renderer_name(), RenderingServer.get_video_adapter_name()]
