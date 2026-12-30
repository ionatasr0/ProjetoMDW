class_name Cinema
extends CanvasLayer
## Camada de cinema: barras pretas, legenda, título de capítulo, escurecer/clarear e botão "pular".
## Usada pela abertura e pelos momentos da missão do Mercado.

signal skipped

const CREAM := Color(0.96, 0.9, 0.78)
const AMBER := Color(0.97, 0.72, 0.32)

var _black: ColorRect
var _top: ColorRect
var _bot: ColorRect
var _sub: Label
var _title: Label
var _title2: Label
var _skip: Button
var _sub_tw: Tween


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_black = _rect(Color(0.01, 0.01, 0.012, 0.0))
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top = _rect(Color.BLACK)
	_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bot = _rect(Color.BLACK)
	_bot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bars(0.0)
	_sub = _label(25, CREAM)
	_sub.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_sub.offset_left = 170
	_sub.offset_right = -170
	_sub.offset_top = -84
	_sub.offset_bottom = -10
	_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title = _label(54, AMBER)
	_title.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_title.offset_top = -70
	_title.offset_bottom = 10
	_title2 = _label(25, CREAM)
	_title2.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_title2.offset_top = 6
	_title2.offset_bottom = 50
	_title.modulate.a = 0.0
	_title2.modulate.a = 0.0
	_skip = Button.new()
	_skip.text = "Pular  »"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.flat = true
	_skip.add_theme_font_size_override("font_size", 20)
	_skip.add_theme_color_override("font_color", CREAM)
	_skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_skip.offset_left = -150
	_skip.offset_top = 14
	_skip.offset_right = -20
	_skip.offset_bottom = 58
	_skip.visible = false
	_skip.pressed.connect(func() -> void: skipped.emit())
	add_child(_skip)


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _label(size: int, c: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _bars(h: float) -> void:
	_top.offset_bottom = h
	_bot.offset_top = -h


func bars(on: bool, t: float = 0.7) -> void:
	var tw := create_tween()
	tw.tween_method(_bars, _top.offset_bottom, 84.0 if on else 0.0, t).set_trans(Tween.TRANS_SINE)
	if not on:
		subtitle("")


func allow_skip(on: bool) -> void:
	_skip.visible = on


## Escurece (1) ou clareia (0). `from` ≥ 0 começa já nesse valor.
func fade(to: float, t: float = 0.6, from: float = -1.0) -> void:
	if from >= 0.0:
		_black.color.a = from
	create_tween().tween_property(_black, "color:a", to, t)


## Legenda letra a letra; some sozinha depois de `hold` segundos (0 = fica).
func subtitle(text: String, hold: float = 0.0) -> void:
	if _sub_tw:
		_sub_tw.kill()
	_sub.text = text
	_sub.modulate.a = 1.0
	_sub.visible_ratio = 0.0
	if text == "":
		return
	_sub_tw = create_tween()
	_sub_tw.tween_property(_sub, "visible_ratio", 1.0, text.length() * 0.028)
	if hold > 0.0:
		_sub_tw.tween_interval(hold)
		_sub_tw.tween_property(_sub, "modulate:a", 0.0, 0.5)


func title(big: String, small: String, hold: float = 3.0) -> void:
	_title.text = big
	_title2.text = small
	var tw := create_tween()
	tw.tween_property(_title, "modulate:a", 1.0, 0.8)
	tw.parallel().tween_property(_title2, "modulate:a", 1.0, 1.4)
	tw.tween_interval(hold)
	tw.tween_property(_title, "modulate:a", 0.0, 0.9)
	tw.parallel().tween_property(_title2, "modulate:a", 0.0, 0.7)
