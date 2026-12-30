class_name PaperPanel
extends Control
## Folha de papel para ler bilhetes e cartazes no meio do jogo (documentos de data/knowledge/documents.json).

signal closed

var _title: Label
var _text: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_to_group("papel")
	z_index = 5
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.84, 0.77, 0.62)
	sb.border_color = Color(0.55, 0.44, 0.28)
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 44
	sb.content_margin_right = 44
	sb.content_margin_top = 30
	sb.content_margin_bottom = 26
	pc.add_theme_stylebox_override("panel", sb)
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pc.custom_minimum_size = Vector2(640, 0)
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH
	pc.rotation = -0.012
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(vb)
	_title = _lbl(25, Color(0.3, 0.13, 0.07))
	_text = _lbl(20, Color(0.17, 0.12, 0.08))
	var tip := _lbl(15, Color(0.42, 0.32, 0.2))
	tip.text = "toque para guardar"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for l: Label in [_title, _text, tip]:
		vb.add_child(l)


func _lbl(size: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 540
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func open(doc: String) -> bool:
	var d: Dictionary = DB.documents.get(doc, {})
	if d.is_empty():
		return false
	_title.text = str(d.get("title", ""))
	_text.text = str(d.get("text", ""))
	visible = true
	AudioManager.play_ui("ui_open")
	Game.read_document(doc)
	return true


func close() -> void:
	if visible:
		visible = false
		AudioManager.play_ui("ui_close")
		closed.emit()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		accept_event()
		close()
