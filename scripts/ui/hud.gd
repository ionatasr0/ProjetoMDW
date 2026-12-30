class_name GameHUD
extends Control
## HUD do MDW (estética própria, layout inspirado na referência do proprietário):
## retrato + nível + barras (saúde, energia, sede, contaminação), menu lateral,
## região/relógio + minimapa, lista da missão, hotbar, botões de ação, FPS sempre visível,
## avisos (toasts) e falas do Orion. Tudo desenhado em código (sem fontes de ícones).

signal interact_pressed
signal save_pressed
signal load_pressed

const GOLD := Color(0.98, 0.78, 0.3)
const PANEL_BG := Color(0.09, 0.075, 0.06, 0.78)
const CREAM := Color(1.0, 0.95, 0.84)

var player: PlayerController
var camera: CameraRig
var perf: PerfPanel
var map_features: Array = []       ## [{"type": "rect"/"dot", "rect": Rect2 (x,z), "color": Color}]
var objective_pos: Variant = null  ## Vector3 do próximo objetivo (ou null)
var region_name: String = "Vila do Trapiche"
var map_provider: Callable = Callable()    ## (pos: Vector3, raio: float) -> Array de feições (mundo em setores)
var _region_label: Label
var _map_cache: Array = []
var _map_cache_pos: Vector3 = Vector3(1e9, 0, 0)

var _bars: Dictionary = {}
var _level_label: Label
var _clock: Label
var _quest_box: VBoxContainer
var _quest_title: Label
var _fps_label: Label
var _toast_box: VBoxContainer
var _orion_bubble: PanelContainer
var _orion_text: Label
var _orion_timer: float = 0.0
var _use_btn: RoundButton
var _use_hint: Label
var _hotbar: Hotbar
var _heal_btn: RoundButton
var _heavy_btn: RoundButton
var _block_btn: RoundButton
const HEAL_ITEMS: Array[String] = ["kit_medico", "bandagem", "analgesico"]
var _minimap: Minimap
var _window: PanelContainer
var _window_title: Label
var _window_text: RichTextLabel
var _fps_acc: float = 0.0
var _fps_frames: int = 0
## LAB 03 — Orion
var orion_ctl: OrionController
var tablet: OrionTablet
var puzzle: PuzzlePanel
var crafting: CraftingPanel
var inventory_panel: InventoryPanel
var combat: PlayerCombat:
	set(v):
		combat = v
		if v and is_inside_tree():
			_hook_combat()
var _kick_btn: RoundButton
var _fury_btn: RoundButton
var _chain_label: Label
var _event_label: Label
var _event_tw: Tween
var _attack_btn: RoundButton
var _dodge_btn: RoundButton
var _damage_flash: ColorRect
var _scan_btn: RoundButton
var _ctrl_btn: RoundButton
var _up_btn: RoundButton
var _down_btn: RoundButton
var _orion_info: Label
var _orion_ui_t: float = 0.0
## Quanto da tela aparece: 0 andar/usar · 1 + atacar, esquivar, curar · 2 + pesado, defender, chute · 3 tudo.
var stage: int = 3
var _menu_box: VBoxContainer
var _countdown: Label
var _fight_t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_status()
	_build_menu()
	_build_map_and_quest()
	_build_bottom()
	_build_messages()
	_build_window()
	_build_orion()
	Events.notify.connect(toast)
	Events.orion_say.connect(func(t: String, _m: String) -> void: orion_say(t))
	Events.quest_updated.connect(func(_q: String) -> void: refresh_quest())
	Events.quest_started.connect(func(_q: String) -> void: refresh_quest())
	Events.quest_completed.connect(func(_q: String) -> void: refresh_quest())
	Events.inventory_changed.connect(func() -> void:
		_hotbar.queue_redraw()
		_refresh_action_icons())
	Events.equipment_changed.connect(_refresh_action_icons)
	refresh_quest()


# ------------------------------------------------------------ construção
func _panel(bg: Color = PANEL_BG, radius: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius + 2)
	sb.set_content_margin_all(10)
	sb.border_color = Color(GOLD, 0.35)
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.anti_aliasing = true
	return sb


func _label(text: String, size: int, color: Color = CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_status() -> void:
	var portrait := PortraitView.new()
	portrait.position = Vector2(14, 12)
	portrait.size = Vector2(112, 112)
	add_child(portrait)
	var vb := VBoxContainer.new()
	vb.position = Vector2(136, 8)
	vb.add_theme_constant_override("separation", 2)
	add_child(vb)
	_level_label = _label("Nível 1", 22)
	vb.add_child(_level_label)
	for k: String in ["saude", "energia", "sede", "contaminacao"]:
		var b := StatBar.new()
		b.kind = k
		b.custom_minimum_size = Vector2(230, 25)
		vb.add_child(b)
		_bars[k] = b


func _build_menu() -> void:
	var vb := VBoxContainer.new()
	vb.position = Vector2(14, 142)
	vb.add_theme_constant_override("separation", 6)
	vb.scale = Vector2.ONE * 0.8
	_menu_box = vb
	add_child(vb)
	for e: Array in [["inventario", "Inventário"], ["fabricar", "Fabricar"], ["assentamento", "Assentamento"],
			["conhecimento", "Conhecimento"], ["orion", "Orion"]]:
		var b := MenuIcon.new()
		b.icon_kind = e[0]
		b.text = e[1]
		b.custom_minimum_size = Vector2(112, 82)
		b.pressed.connect(open_window.bind(e[0]))
		vb.add_child(b)


func _build_map_and_quest() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top.offset_left = -400
	top.offset_right = -14
	top.offset_top = 10
	top.alignment = BoxContainer.ALIGNMENT_END
	add_child(top)
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", _panel())
	info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var ivb := VBoxContainer.new()
	info.add_child(ivb)
	_region_label = _label(region_name, 20)
	_region_label.custom_minimum_size.x = 170
	_region_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ivb.add_child(_region_label)
	_clock = _label("16:00", 20, GOLD)
	ivb.add_child(_clock)
	top.add_child(info)
	_minimap = Minimap.new()
	_minimap.hud = self
	_minimap.custom_minimum_size = Vector2(170, 170)
	top.add_child(_minimap)
	var qp := PanelContainer.new()
	qp.add_theme_stylebox_override("panel", _panel(Color(0.1, 0.08, 0.05, 0.8)))
	qp.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	qp.offset_left = -390
	qp.offset_right = -14
	qp.offset_top = 192
	qp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(qp)
	var qvb := VBoxContainer.new()
	qp.add_child(qvb)
	_quest_title = _label("", 21, GOLD)
	qvb.add_child(_quest_title)
	_quest_box = VBoxContainer.new()
	_quest_box.add_theme_constant_override("separation", 1)
	qvb.add_child(_quest_box)


func _build_bottom() -> void:
	_hotbar = Hotbar.new()
	_hotbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hotbar.offset_left = -270
	_hotbar.offset_right = 270
	_hotbar.offset_top = -86
	_hotbar.offset_bottom = -12
	add_child(_hotbar)
	_use_btn = RoundButton.new()
	_use_btn.text = "USAR"
	_use_btn.icon = "use"
	_use_btn.accent = GOLD
	_place_br(_use_btn, Vector2(-250, -260), 118)
	_use_btn.pressed.connect(func() -> void: interact_pressed.emit())
	_use_hint = _label("", 18, GOLD)
	_use_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_use_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_use_hint.offset_left = -560
	_use_hint.offset_right = -140
	_use_hint.offset_top = -295
	_use_hint.offset_bottom = -265
	add_child(_use_hint)
	var run := RoundButton.new()
	run.text = "CORRER"
	run.icon = "run"
	_place_br(run, Vector2(-270, -114), 96)
	run.button_down.connect(func() -> void:
		if player:
			player.run_held = true)
	run.button_up.connect(func() -> void:
		if player:
			player.run_held = false)
	_countdown = _label("", 24, Color(1.0, 0.62, 0.35))
	_countdown.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_countdown.offset_left = -200
	_countdown.offset_right = 200
	_countdown.offset_top = 42
	_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_countdown)
	_fps_label = _label("-- FPS", 14, Color(0.75, 1.0, 0.75))
	_fps_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_fps_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_fps_label.offset_left = -210
	_fps_label.offset_right = 30
	_fps_label.offset_top = 8
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps_label.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and perf:
			perf.visible = not perf.visible)
	add_child(_fps_label)
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hb.offset_left = 40
	hb.offset_right = 260
	hb.offset_top = 4
	add_child(hb)
	for e: Array in [["Salvar", save_pressed], ["Carregar", load_pressed]]:
		var b := Button.new()
		b.text = e[0]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_stylebox_override("normal", _panel(PANEL_BG, 8))
		b.modulate.a = 0.8
		b.custom_minimum_size = Vector2(84, 32)
		var sig: Signal = e[1]
		b.pressed.connect(func() -> void: sig.emit())
		hb.add_child(b)


func _place_br(c: Control, off: Vector2, s: float) -> void:
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.anchor_top = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = off.x
	c.offset_top = off.y
	c.offset_right = off.x + s
	c.offset_bottom = off.y + s
	add_child(c)


func _build_orion() -> void:
	_scan_btn = RoundButton.new()
	_scan_btn.text = "ANALISAR"
	_scan_btn.accent = Color(1.0, 0.72, 0.25)
	_place_br(_scan_btn, Vector2(-120, -262), 88)
	_scan_btn.pressed.connect(func() -> void:
		if orion_ctl:
			orion_ctl.scan())
	_ctrl_btn = RoundButton.new()
	_ctrl_btn.text = "PILOTAR"
	_ctrl_btn.accent = Color(1.0, 0.72, 0.25)
	_place_br(_ctrl_btn, Vector2(-378, -222), 84)
	_ctrl_btn.pressed.connect(func() -> void:
		if orion_ctl:
			orion_ctl.toggle_control())
	_up_btn = RoundButton.new()
	_up_btn.text = "SUBIR"
	_place_br(_up_btn, Vector2(-118, -470), 84)
	_down_btn = RoundButton.new()
	_down_btn.text = "DESCER"
	_place_br(_down_btn, Vector2(-118, -378), 84)
	for e: Array in [[_up_btn, 1.0], [_down_btn, -1.0]]:
		var b: RoundButton = e[0]
		var v: float = e[1]
		b.visible = false
		b.button_down.connect(func() -> void:
			if orion_ctl:
				orion_ctl.altitude_input = v)
		b.button_up.connect(func() -> void:
			if orion_ctl:
				orion_ctl.altitude_input = 0.0)
	_orion_info = _label("", 16, Color(1.0, 0.72, 0.25))
	_orion_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_orion_info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_orion_info.offset_left = -640
	_orion_info.offset_right = -24
	_orion_info.offset_top = -322
	_orion_info.offset_bottom = -298
	add_child(_orion_info)
	tablet = OrionTablet.new()
	tablet.name = "TabletOrion"
	tablet.hud = self
	add_child(tablet)
	puzzle = PuzzlePanel.new()
	puzzle.name = "Enigma"
	add_child(puzzle)
	_attack_btn = RoundButton.new()
	_attack_btn.text = "ATACAR"
	_attack_btn.icon = "aim"
	_attack_btn.accent = Color(0.95, 0.4, 0.3)
	_place_br(_attack_btn, Vector2(-160, -168), 150)   # botão principal maior (padrão dos ARPGs de celular)
	_attack_btn.pressed.connect(func() -> void:
		if combat:
			combat.attack())
	_heavy_btn = RoundButton.new()
	_heavy_btn.text = "PESADO"
	_heavy_btn.icon = "heavy"
	_heavy_btn.accent = Color(1.0, 0.6, 0.25)
	_place_br(_heavy_btn, Vector2(-120, -256), 84)
	_heavy_btn.pressed.connect(func() -> void:
		if combat:
			combat.attack(true))
	_block_btn = RoundButton.new()
	_block_btn.text = "DEFENDER"
	_block_btn.icon = "shield"
	_place_br(_block_btn, Vector2(-378, -222), 84)
	_block_btn.button_down.connect(func() -> void:
		if combat:
			combat.set_block(true))
	_block_btn.button_up.connect(func() -> void:
		if combat:
			combat.set_block(false))
	_dodge_btn = RoundButton.new()
	_dodge_btn.text = "ESQUIVA"
	_dodge_btn.icon = "dodge"
	_place_br(_dodge_btn, Vector2(-378, -122), 90)
	_dodge_btn.pressed.connect(func() -> void:
		if combat:
			combat.dodge())
	_heal_btn = RoundButton.new()
	_heal_btn.text = "CURAR"
	_heal_btn.icon = "item:kit_medico"
	_heal_btn.accent = Color(0.95, 0.5, 0.45)
	_place_br(_heal_btn, Vector2(-120, -352), 84)
	_heal_btn.pressed.connect(quick_heal)
	# habilidades (Genshin/Diablo): CHUTE com recarga e ADRENALINA carregada lutando
	_kick_btn = RoundButton.new()
	_kick_btn.text = "CHUTE"
	_kick_btn.icon = "kick"
	_kick_btn.accent = Color(0.55, 0.85, 1.0)
	_place_br(_kick_btn, Vector2(-470, -212), 78)
	_kick_btn.pressed.connect(func() -> void:
		if combat:
			combat.kick())
	_fury_btn = RoundButton.new()
	_fury_btn.text = "ADRENALINA"
	_fury_btn.icon = "fury"
	_fury_btn.accent = Color(1.0, 0.45, 0.15)
	_place_br(_fury_btn, Vector2(-470, -302), 78)
	_fury_btn.pressed.connect(func() -> void:
		if combat:
			combat.activate_fury())
	_chain_label = _label("", 30, Color(1.0, 0.85, 0.35))
	_chain_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_chain_label.offset_left = 150
	_chain_label.offset_right = 470
	_chain_label.offset_top = -120
	_chain_label.offset_bottom = -40
	_chain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_chain_label.add_theme_constant_override("outline_size", 8)
	_chain_label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	add_child(_chain_label)
	_event_label = _label("", 38, Color(1.0, 0.9, 0.6))
	_event_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_event_label.offset_left = -400
	_event_label.offset_right = 400
	_event_label.offset_top = 150
	_event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_label.add_theme_constant_override("outline_size", 10)
	_event_label.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.02))
	_event_label.modulate.a = 0.0
	add_child(_event_label)
	if combat:
		_hook_combat()
	_refresh_action_icons()
	_damage_flash = ColorRect.new()
	_damage_flash.color = Color(0.8, 0.05, 0.02, 0.0)
	_damage_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_damage_flash)
	inventory_panel = InventoryPanel.new()
	inventory_panel.name = "Inventario"
	add_child(inventory_panel)
	crafting = CraftingPanel.new()
	crafting.name = "Fabricacao"
	add_child(crafting)


## Liga o controlador do Orion ao HUD (botões, tablet e enigmas usam o mesmo cérebro).
func attach_orion(ctl: OrionController) -> void:
	orion_ctl = ctl
	tablet.brain = ctl.brain
	puzzle.brain = ctl.brain
	ctl.control_changed.connect(func(on: bool) -> void:
		_ctrl_btn.text = "VOLTAR" if on else "PILOTAR"
		_up_btn.visible = on
		_down_btn.visible = on
		_quest_title.get_parent().get_parent().visible = not on   # lista da missão some enquanto pilota
		_ctrl_btn.queue_redraw())


func _unhandled_input(event: InputEvent) -> void:
	_unhandled_key_combat(event)
	if event.is_action_pressed("tablet") and tablet and not tablet.visible and Game.get_flag("orion_ativo"):
		tablet.open("missoes")
		get_viewport().set_input_as_handled()


## Janela de escolha (ex.: onde fundar o assentamento). options: [{label, desc, enabled}].
## Chama on_pick(índice) quando o jogador escolhe uma opção habilitada.
var choice_panel: Control = null


func show_choice(title: String, text: String, options: Array, on_pick: Callable) -> void:
	if choice_panel:
		choice_panel.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.5)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	choice_panel = bg
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _panel(Color(0.08, 0.065, 0.05, 0.96), 16))
	pc.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pc.offset_left = -330
	pc.offset_right = 330
	pc.offset_top = -210
	pc.offset_bottom = 210
	bg.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	vb.add_child(_label(title, 26, GOLD))
	var tl := _label(text, 18)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(tl)
	for i in options.size():
		var o: Dictionary = options[i]
		var b := Button.new()
		b.text = "%s\n%s" % [str(o.get("label", "")), str(o.get("desc", ""))]
		b.disabled = not bool(o.get("enabled", true))
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 64)
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_stylebox_override("normal", _panel(Color(0.14, 0.11, 0.08, 0.95), 12))
		b.add_theme_stylebox_override("hover", _panel(Color(0.22, 0.17, 0.1, 0.95), 12))
		b.add_theme_stylebox_override("disabled", _panel(Color(0.1, 0.09, 0.08, 0.7), 12))
		b.pressed.connect(func() -> void:
			bg.queue_free()
			choice_panel = null
			on_pick.call(i))
		vb.add_child(b)
	var cancel := Button.new()
	cancel.text = "Agora não"
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.pressed.connect(func() -> void:
		bg.queue_free()
		choice_panel = null)
	vb.add_child(cancel)


## Tela de fabricação numa estação ("none" = à mão).
func open_crafting(station: String, tab: String = "fabricar") -> CraftingPanel:
	crafting.open(station, tab)
	return crafting


func flash_damage() -> void:
	_damage_flash.color.a = 0.35
	var tw := create_tween()
	tw.tween_property(_damage_flash, "color:a", 0.0, 0.4)


func _unhandled_key_combat(event: InputEvent) -> void:
	if combat == null:
		return
	if event.is_action_pressed("attack"):
		combat.attack()
	elif event.is_action_pressed("dodge"):
		combat.dodge()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		match (event as InputEventKey).physical_keycode:
			KEY_Q:
				combat.kick()
			KEY_R:
				combat.activate_fury()


var _hooked: bool = false

func _hook_combat() -> void:
	if _hooked or combat == null or _chain_label == null:
		return
	_hooked = true
	combat.chain_changed.connect(func(n: int) -> void:
		_chain_label.text = ("×%d  SEQUÊNCIA\n+%d%% dano" % [n, roundi((combat.chain_bonus() - 1.0) * 100.0)]) if n >= 3 else ""
		if n >= 3:
			_chain_label.pivot_offset = _chain_label.size * Vector2(0, 0.5)
			var tw := create_tween()
			_chain_label.scale = Vector2.ONE * 1.25
			tw.tween_property(_chain_label, "scale", Vector2.ONE, 0.15))
	combat.special_event.connect(func(kind: String) -> void:
		var txt: String = {"esquiva_perfeita": "ESQUIVA PERFEITA!", "contra": "CONTRA-ATAQUE!", "investida": "",
			"misericordia": "GOLPE DE MISERICÓRDIA!", "adrenalina": "ADRENALINA!", "chute": ""}.get(kind, "")
		if txt != "":
			show_combat_event(txt, Color(1.0, 0.55, 0.2) if kind == "adrenalina" else Color(1.0, 0.9, 0.6)))


## Letreiro grande e curto no meio da tela (esquiva perfeita, contra-ataque, golpe de misericórdia…).
func show_combat_event(text: String, col: Color = Color(1.0, 0.9, 0.6)) -> void:
	if _event_label == null:
		return
	_event_label.text = text
	_event_label.add_theme_color_override("font_color", col)
	if _event_tw:
		_event_tw.kill()
	_event_label.modulate.a = 1.0
	_event_label.pivot_offset = Vector2(400, 20)
	_event_label.scale = Vector2.ONE * 1.3
	_event_tw = create_tween()
	_event_tw.set_ignore_time_scale(true)
	_event_tw.tween_property(_event_label, "scale", Vector2.ONE, 0.12)
	_event_tw.tween_interval(0.7)
	_event_tw.tween_property(_event_label, "modulate:a", 0.0, 0.3)


func open_puzzle(pid: String) -> PuzzlePanel:
	if puzzle.open(pid):
		return puzzle
	return null


func set_countdown(t: String) -> void:
	if _countdown.text != t:
		_countdown.text = t


func set_stage(n: int) -> void:
	stage = n
	_apply_mode()


## Dois conjuntos no mesmo canto: explorando aparecem os botões do Orion; em briga, os de combate.
func _apply_mode() -> void:
	if _attack_btn == null:
		return
	var fight := _fight_t > 0.0
	_attack_btn.visible = stage >= 1
	_dodge_btn.visible = stage >= 1
	_heal_btn.visible = stage >= 1
	_hotbar.visible = stage >= 1
	_menu_box.visible = stage >= 1
	for b: RoundButton in [_heavy_btn, _block_btn, _kick_btn, _fury_btn]:
		b.visible = stage >= 2 and fight
	var pilot := orion_ctl != null and orion_ctl.controlling
	_scan_btn.visible = Game.get_flag("orion_ativo") and (not fight or pilot)
	_ctrl_btn.visible = _scan_btn.visible
	_orion_info.visible = _scan_btn.visible


func _refresh_orion_ui() -> void:
	if orion_ctl == null:
		return
	var awake := orion_ctl.is_awake()
	_scan_btn.visible = awake
	_ctrl_btn.visible = awake
	if not awake:
		_orion_info.text = ""
		return
	var h := orion_ctl.scan_hint()
	_scan_btn.disabled_look = h == ""
	_orion_info.text = "%sOrion %d%%%s" % [(h + "  ·  ") if h != "" else "", int(orion_ctl.brain.battery()),
		"  ·  PILOTANDO" if orion_ctl.controlling else ""]


func _build_messages() -> void:
	_toast_box = VBoxContainer.new()
	_toast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_box.offset_left = -230
	_toast_box.offset_right = 230
	_toast_box.offset_top = 84
	_toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)
	_orion_bubble = PanelContainer.new()
	_orion_bubble.add_theme_stylebox_override("panel", _panel(Color(0.12, 0.07, 0.02, 0.85)))
	_orion_bubble.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_orion_bubble.offset_left = -360
	_orion_bubble.offset_right = 160
	_orion_bubble.offset_top = -190
	_orion_bubble.offset_bottom = -100
	_orion_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_orion_bubble.visible = false
	add_child(_orion_bubble)
	var hb := HBoxContainer.new()
	_orion_bubble.add_child(hb)
	var face := TextureRect.new()
	face.texture = load("res://assets/ui/orion_retrato.png")
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(64, 64)
	hb.add_child(face)
	_orion_text = _label("", 18)
	_orion_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_orion_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_orion_text)


func _build_window() -> void:
	_window = PanelContainer.new()
	_window.add_theme_stylebox_override("panel", _panel(Color(0.08, 0.07, 0.06, 0.95), 16))
	_window.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_window.offset_left = -330
	_window.offset_right = 330
	_window.offset_top = -230
	_window.offset_bottom = 230
	_window.visible = false
	add_child(_window)
	var vb := VBoxContainer.new()
	_window.add_child(vb)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	_window_title = _label("", 24, GOLD)
	_window_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(_window_title)
	var close := Button.new()
	close.text = "Fechar"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(100, 44)
	close.pressed.connect(func() -> void: _window.visible = false)
	hb.add_child(close)
	_window_text = RichTextLabel.new()
	_window_text.bbcode_enabled = true
	_window_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_window_text.add_theme_font_size_override("normal_font_size", 18)
	vb.add_child(_window_text)


# ------------------------------------------------------------ comportamento
func open_window(kind: String) -> void:
	if kind == "fabricar" and crafting:
		open_crafting("none")
		return
	if kind == "inventario" and inventory_panel:
		inventory_panel.open()
		return
	if (kind == "orion" or kind == "conhecimento") and tablet:
		if kind == "orion" and not Game.get_flag("orion_ativo"):
			Events.toast("O Orion está desligado. Procure-o perto do carro velho.", "info")
			return
		tablet.open("orion" if kind == "orion" else "conhecimento")
		return
	var title := ""
	var t := ""
	match kind:
		"inventario":
			title = "Inventário  (%.1f / %.0f kg)" % [Game.inventory.total_weight(), Game.inventory.max_weight]
			for s: Variant in Game.inventory.slots:
				if s is Dictionary and str((s as Dictionary).get("id", "")) != "":
					var id := str(s["id"])
					t += "• %s ×%d\n" % [str(DB.items.get(id, {}).get("name", id)), int(s.get("qty", 1))]
			if t == "":
				t = "[i]Vazio. Procure caixas pela rua.[/i]"
		"fabricar":
			title = "Fabricar"
			for rid: String in DB.recipes:
				if Game.recipe_known(rid):
					t += "• %s\n" % str(DB.recipes[rid].get("name", rid))
			t += "\n[i]Bancada de fabricação completa chega no próximo LAB.[/i]"
		"assentamento":
			title = "Assentamento"
			t = "Nenhum assentamento fundado ainda.\nReative o [b]Mercado Público[/b] para ter o primeiro ponto de encontro."
		"conhecimento":
			title = "Conhecimento"
			for a: Variant in DB.knowledge_areas:
				var aid: String = str(a.get("id", a)) if a is Dictionary else str(a)
				t += "• %s: %d fragmentos\n" % [aid.capitalize(), Game.knowledge.frag(aid)]
			t += "\nNós aprendidos: %d" % Game.knowledge.learned.size()
		"orion":
			title = "Orion"
			t = "Estado: %s\n\nUma IA de memória fragmentada numa carcaça de monitor antigo.\nEle analisa objetos e máquinas quando está perto deles." % [
				"ativo" if Game.get_flag("orion_ativo") else "[color=#f88]desligado — procure-o perto do carro[/color]"]
	_window_title.text = title
	_window_text.text = t
	_window.visible = true


## Rua ou lugar onde o Caio está (mundo em setores).
func set_region(text: String) -> void:
	region_name = text
	if _region_label:
		_region_label.text = text


## Feições do minimapa: as fixas da cena + as do bairro em volta (recalcula só depois de andar 8 m).
func minimap_features() -> Array:
	if not map_provider.is_valid() or player == null:
		return map_features
	var p: Vector3 = player.global_position
	if p.distance_to(_map_cache_pos) > 8.0:
		_map_cache_pos = p
		_map_cache = map_provider.call(p, 90.0)
	return _map_cache + map_features


func toast(text: String, kind: String = "info") -> void:
	var p := PanelContainer.new()
	var col := Color(0.15, 0.32, 0.12, 0.88) if kind.begins_with("quest") else PANEL_BG
	p.add_theme_stylebox_override("panel", _panel(col, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(text, 19)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	_toast_box.add_child(p)
	while _toast_box.get_child_count() > 2:
		_toast_box.get_child(0).free()
	var tw := p.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


func orion_say(text: String) -> void:
	_orion_text.text = text
	_orion_bubble.visible = true
	_orion_timer = 3.0 + text.length() * 0.045


func set_action(label: String) -> void:
	_use_btn.disabled_look = label == ""
	_use_hint.text = label


func refresh_quest() -> void:
	for c in _quest_box.get_children():
		c.queue_free()
	var qid: String = Game.quests.tracked if Game.quests else ""
	if qid == "" or not DB.quests.has(qid):
		_quest_title.text = "Sem missão"
		return
	var d: Dictionary = DB.quests[qid]
	_quest_title.text = str(d.get("title", qid))
	var objs: Array = d.get("objectives", [])
	var done_all := Game.quests.is_completed(qid)
	# objetivos de coleta consecutivos viram uma linha só ("Coletar componentes x/N")
	var rows: Array = []
	for i in objs.size():
		var o: Dictionary = objs[i]
		var need := int(o.get("count", 1))
		var cur := need if done_all else (int(Game.quests.active[qid]["progress"][i]) if Game.quests.active.has(qid) else 0)
		if str(o.get("type", "")) == "collect" and not rows.is_empty() and rows[-1][3]:
			rows[-1][1] += cur
			rows[-1][2] += need
			rows[-1][0] = "Coletar componentes"
		else:
			rows.append([str(o.get("text", "")), cur, need, str(o.get("type", "")) == "collect"])
	# no celular a lista não pode crescer sem fim: mostra o último feito + os próximos 4
	var first := rows.size()
	for k in rows.size():
		if int(rows[k][1]) < int(rows[k][2]):
			first = k
			break
	var start := clampi(first, 0, maxi(0, rows.size() - 3))
	rows = rows.slice(start, start + 3)
	for rw: Array in rows:
		var cur: int = rw[1]
		var need: int = rw[2]
		var row := HBoxContainer.new()
		var cb := CheckIcon.new()
		cb.checked = cur >= need
		cb.custom_minimum_size = Vector2(22, 22)
		row.add_child(cb)
		var l := _label("%s  (%d/%d)" % [rw[0], cur, need], 17, CREAM if cur < need else Color(0.7, 0.9, 0.6))
		row.add_child(l)
		_quest_box.add_child(row)


func _process(delta: float) -> void:
	var sv: Survival = Game.survival
	if sv:
		(_bars["saude"] as StatBar).set_value(sv.health, sv.max_health)
		(_bars["energia"] as StatBar).set_value(sv.energy, 100.0)
		(_bars["sede"] as StatBar).set_value(sv.thirst, 100.0)
		(_bars["contaminacao"] as StatBar).set_value(sv.contamination, 100.0)
	var lvl: int = int(Game.party.members.get(Game.party.active_id, {}).get("level", 1)) if Game.party else 1
	_level_label.text = "Caio · Nível %d" % lvl
	_clock.text = Game.time_string()
	_fps_acc += delta
	_fps_frames += 1
	if _fps_acc >= 0.5:
		_fps_label.text = "%d FPS · %.1f ms" % [roundi(_fps_frames / _fps_acc), _fps_acc / _fps_frames * 1000.0]
		_fps_acc = 0.0
		_fps_frames = 0
	if _orion_bubble.visible:
		_orion_timer -= delta
		if _orion_timer <= 0.0:
			_orion_bubble.visible = false
	_minimap.queue_redraw()
	if combat and _kick_btn:
		var kf := 1.0 - clampf(combat.kick_cd / CombatLogic.tune_in("kick", "cooldown", 6.0), 0.0, 1.0)
		if absf(kf - _kick_btn.fill) > 0.01:
			_kick_btn.fill = kf
		var ff := 1.0 if combat.fury_t > 0.0 else combat.fury / 100.0
		var glow := combat.fury_ready() or combat.fury_t > 0.0
		if absf(ff - _fury_btn.fill) > 0.01 or glow != _fury_btn.glow:
			_fury_btn.fill = ff
			_fury_btn.glow = glow
	_orion_ui_t -= delta
	if _orion_ui_t <= 0.0:
		_orion_ui_t = 0.25
		_refresh_orion_ui()
		if camera and camera.in_combat:
			_fight_t = 4.0
		_fight_t -= 0.25
		_apply_mode()


# ============================================================ widgets
class StatBar extends Control:
	var kind: String = "saude"
	var v: float = 1.0
	var mx: float = 1.0

	func set_value(val: float, m: float) -> void:
		if absf(val - v) > 0.05 or m != mx:
			v = val
			mx = m
			queue_redraw()

	func _draw() -> void:
		var cols := {"saude": Color(0.86, 0.16, 0.14), "energia": Color(0.98, 0.65, 0.1),
			"sede": Color(0.2, 0.62, 0.95), "contaminacao": Color(0.95, 0.85, 0.15)}
		var c: Color = cols[kind]
		var ic := Vector2(11, size.y / 2)
		match kind:
			"saude":
				draw_circle(ic + Vector2(-4, -3), 5, c)
				draw_circle(ic + Vector2(4, -3), 5, c)
				draw_colored_polygon(PackedVector2Array([ic + Vector2(-9, -1), ic + Vector2(9, -1), ic + Vector2(0, 9)]), c)
			"energia":
				draw_colored_polygon(PackedVector2Array([ic + Vector2(2, -10), ic + Vector2(-6, 2), ic + Vector2(0, 2), ic + Vector2(-2, 10), ic + Vector2(6, -2), ic + Vector2(0, -2)]), c)
			"sede":
				draw_circle(ic + Vector2(0, 3), 6, c)
				draw_colored_polygon(PackedVector2Array([ic + Vector2(-5.5, 1), ic + Vector2(0, -10), ic + Vector2(5.5, 1)]), c)
			_:
				draw_circle(ic, 9, Color(0.1, 0.1, 0.1))
				for k in 3:
					var a := k * TAU / 3.0 - PI / 2
					draw_arc(ic, 5.5, a - 0.45, a + 0.45, 6, c, 5.0)
				draw_circle(ic, 2, c)
		if kind == "contaminacao":
			draw_string(get_theme_default_font(), Vector2(28, size.y - 5), "%d%%" % roundi(v), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.8))
			return
		var r := Rect2(26, 3, 190, size.y - 6)
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.05, 0.045, 0.04, 0.82)
		track.set_corner_radius_all(int(r.size.y / 2))
		track.border_color = Color(1, 1, 1, 0.12)
		track.set_border_width_all(1)
		track.anti_aliasing = true
		draw_style_box(track, r.grow(2))
		var t := clampf(v / maxf(mx, 0.01), 0.0, 1.0)
		if t > 0.0:
			var fr := Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * t), r.size.y))
			var fill := StyleBoxFlat.new()
			fill.bg_color = c.darkened(0.12)
			fill.set_corner_radius_all(int(r.size.y / 2))
			fill.anti_aliasing = true
			draw_style_box(fill, fr)
			var shine := StyleBoxFlat.new()
			shine.bg_color = Color(c.lightened(0.35), 0.55)
			shine.set_corner_radius_all(int(r.size.y / 4))
			shine.anti_aliasing = true
			draw_style_box(shine, Rect2(fr.position + Vector2(4, 2), Vector2(maxf(0.0, fr.size.x - 8), fr.size.y * 0.32)))
		var f := get_theme_default_font()
		var txt := "%d/%d" % [roundi(v), roundi(mx)]
		draw_string(f, Vector2(r.position.x + 1, size.y - 6), txt, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10, 14, Color(0, 0, 0, 0.55))
		draw_string(f, Vector2(r.position.x, size.y - 7), txt, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 10, 14, Color(1, 0.97, 0.9))


class CheckIcon extends Control:
	var checked: bool = false

	func _draw() -> void:
		var r := Rect2(3, 3, size.x - 6, size.y - 6)
		draw_rect(r, Color(1, 0.95, 0.84), false, 2.0)
		if checked:
			draw_polyline(PackedVector2Array([r.position + Vector2(3, r.size.y * 0.5), r.position + Vector2(r.size.x * 0.42, r.size.y - 3), r.end - Vector2(1, r.size.y)]), Color(0.55, 1, 0.45), 3.0)


class MenuIcon extends Control:
	signal pressed
	var icon_kind: String = ""
	var text: String = ""
	var _orion_tex: Texture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		if icon_kind == "orion":
			_orion_tex = load("res://assets/ui/orion_retrato.png")

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			pressed.emit()
			accept_event()

	func _draw() -> void:
		var box := Rect2(Vector2((size.x - 64) / 2, 0), Vector2(64, 58))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1, 0.09, 0.08, 0.8)
		sb.set_corner_radius_all(12)
		sb.border_color = Color(0.98, 0.78, 0.3, 0.6)
		sb.set_border_width_all(2)
		draw_style_box(sb, box)
		var c := box.get_center()
		var ink := Color(0.93, 0.9, 0.82)
		match icon_kind:
			"inventario":
				draw_rect(Rect2(c + Vector2(-15, -10), Vector2(30, 26)), ink)
				draw_arc(c + Vector2(0, -10), 8, PI, TAU, 10, ink, 3.0)
				draw_rect(Rect2(c + Vector2(-9, 0), Vector2(18, 8)), Color(0.3, 0.25, 0.2))
			"fabricar":
				draw_set_transform(c, -0.7)
				draw_rect(Rect2(Vector2(-3, -4), Vector2(6, 26)), Color(0.75, 0.55, 0.3))
				draw_rect(Rect2(Vector2(-13, -14), Vector2(26, 10)), ink)
				draw_set_transform(Vector2.ZERO)
			"assentamento":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-18, -2), c + Vector2(0, -18), c + Vector2(18, -2)]), Color(0.85, 0.4, 0.25))
				draw_rect(Rect2(c + Vector2(-13, -2), Vector2(26, 18)), ink)
				draw_rect(Rect2(c + Vector2(-4, 5), Vector2(8, 11)), Color(0.2, 0.35, 0.6))
			"conhecimento":
				draw_rect(Rect2(c + Vector2(-17, -12), Vector2(16, 24)), ink)
				draw_rect(Rect2(c + Vector2(1, -12), Vector2(16, 24)), ink)
				for k in 3:
					draw_line(c + Vector2(-14, -6 + k * 6), c + Vector2(-4, -6 + k * 6), Color(0.3, 0.3, 0.35), 2.0)
					draw_line(c + Vector2(4, -6 + k * 6), c + Vector2(14, -6 + k * 6), Color(0.3, 0.3, 0.35), 2.0)
			"orion":
				if _orion_tex:
					draw_texture_rect(_orion_tex, Rect2(c - Vector2(24, 24), Vector2(48, 48)), false)
		var f := get_theme_default_font()
		draw_string_outline(f, Vector2(0, 78), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 4, Color(0, 0, 0, 0.85))
		draw_string(f, Vector2(0, 78), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(1, 0.95, 0.84))



## Kit rápido: usa o melhor item de cura da mochila (kit médico > bandagem > analgésico).
func quick_heal() -> bool:
	for id in HEAL_ITEMS:
		if Game.inventory.count(id) > 0:
			return Game.use_item(id)
	toast("Sem itens de cura na mochila")
	return false


## Ícone do botão de ataque = arma equipada (ou mira); contador do kit rápido.
func _refresh_action_icons() -> void:
	if _attack_btn:
		var w := Game.equipped_id("melee")
		_attack_btn.icon = ("item:" + w) if w != "" else "aim"
		_attack_btn.queue_redraw()
	if _heal_btn:
		var n := 0
		var best := ""
		for id in HEAL_ITEMS:
			n += Game.inventory.count(id)
			if best == "" and Game.inventory.count(id) > 0:
				best = id
		_heal_btn.badge = str(n)
		_heal_btn.icon = "item:" + (best if best != "" else "kit_medico")
		_heal_btn.disabled_look = n == 0
		_heal_btn.queue_redraw()


class RoundButton extends Control:
	signal pressed
	signal button_down
	signal button_up
	var text: String = ""
	var accent: Color = Color(0.9, 0.9, 0.9)
	var icon: String = ""              ## "use", "run", "dodge", "aim", "item:<id>"; vazio = só texto
	var badge: String = ""             ## contador no canto (ex.: kits)
	var fill: float = 1.0:             ## 0–1: recarga/energia (a parte vazia fica escura, como nos ARPGs de celular)
		set(v):
			fill = v
			queue_redraw()
	var glow: bool = false:            ## pronto para usar (supremo cheio)
		set(v):
			glow = v
			queue_redraw()
	var disabled_look: bool = false:
		set(v):
			disabled_look = v
			queue_redraw()
	var _down: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_down = (ev as InputEventMouseButton).pressed
			if _down:
				button_down.emit()
				pressed.emit()
			else:
				button_up.emit()
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) / 2 - 2
		var a := 0.45 if disabled_look else 0.9
		draw_circle(c, r, Color(0.08, 0.07, 0.06, 0.75 if not _down else 0.9))
		draw_arc(c, r, 0, TAU, 48, Color(accent, a), 3.0, true)
		var f := get_theme_default_font()
		if icon == "":
			draw_string(f, Vector2(0, c.y + 7), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20 if text.length() < 6 else 14, Color(accent, a))
		else:
			_draw_icon(c, r * 0.55, Color(accent, a))
			draw_string(f, Vector2(0, c.y + r * 0.8), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color(accent, a))
		if fill < 0.999:
			var pts := PackedVector2Array([c])
			var a0 := -PI * 0.5 + TAU * fill
			for i in 33:
				pts.append(c + Vector2.from_angle(a0 + (TAU * (1.0 - fill)) * i / 32.0) * (r - 1))
			if pts.size() >= 3 and fill > 0.001:
				draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, 0.55))
			elif fill <= 0.001:
				draw_circle(c, r - 1, Color(0.0, 0.0, 0.0, 0.55))
			draw_arc(c, r + 1, -PI * 0.5, -PI * 0.5 + TAU * fill, 48, Color(accent, 1.0), 5.0, true)
		if glow:
			draw_arc(c, r + 5, 0, TAU, 48, Color(accent, 0.55 + 0.35 * sin(Time.get_ticks_msec() * 0.008)), 5.0, true)
			queue_redraw()
		if badge != "":
			draw_circle(c + Vector2(r * 0.72, r * 0.62), 13, Color(0.08, 0.07, 0.06, 0.95))
			draw_string(f, c + Vector2(r * 0.72 - 13, r * 0.62 + 6), badge, HORIZONTAL_ALIGNMENT_CENTER, 26, 16, Color.WHITE)

	func _draw_icon(c: Vector2, s: float, col: Color) -> void:
		var w := maxf(3.0, s * 0.16)
		if icon.begins_with("item:"):
			ItemIcons.draw(self, icon.substr(5), Rect2(c - Vector2(s, s * 1.15), Vector2(s * 2, s * 2)))
			return
		match icon:
			"use":   # mão aberta
				draw_circle(c + Vector2(0, s * 0.25), s * 0.45, col)
				for i in 4:
					var x := (i - 1.5) * s * 0.26
					draw_line(c + Vector2(x, 0), c + Vector2(x * 1.15, -s * 0.85), col, w, true)
				draw_line(c + Vector2(-s * 0.35, s * 0.2), c + Vector2(-s * 0.8, -s * 0.15), col, w, true)
			"run":   # bonequinho correndo
				draw_circle(c + Vector2(s * 0.25, -s * 0.75), s * 0.17, col)
				draw_line(c + Vector2(s * 0.15, -s * 0.5), c + Vector2(-s * 0.1, s * 0.15), col, w, true)
				draw_polyline(PackedVector2Array([c + Vector2(-s * 0.1, s * 0.15), c + Vector2(s * 0.3, s * 0.45), c + Vector2(s * 0.2, s * 0.9)]), col, w, true)
				draw_polyline(PackedVector2Array([c + Vector2(-s * 0.1, s * 0.15), c + Vector2(-s * 0.35, s * 0.5), c + Vector2(-s * 0.75, s * 0.55)]), col, w, true)
				draw_polyline(PackedVector2Array([c + Vector2(-s * 0.6, -s * 0.2), c + Vector2(-s * 0.15, -s * 0.4), c + Vector2(s * 0.4, -s * 0.05)]), col, w, true)
			"dodge": # seta curva
				draw_arc(c, s * 0.7, PI * 0.15, PI * 1.25, 18, col, w, true)
				var tip := c + Vector2(cos(PI * 1.25), sin(PI * 1.25)) * s * 0.7
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-s * 0.35, 0), tip + Vector2(s * 0.15, -s * 0.3), tip + Vector2(s * 0.1, s * 0.25)]), col)
			"shield":  # escudo
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.7, -s * 0.75), c + Vector2(s * 0.7, -s * 0.75), c + Vector2(s * 0.62, s * 0.1), c + Vector2(0, s * 0.85), c + Vector2(-s * 0.62, s * 0.1)]), col)
			"heavy":   # duas setas de impacto
				for k in 2:
					var y := (k - 0.5) * s * 0.55
					draw_polyline(PackedVector2Array([c + Vector2(-s * 0.6, y - s * 0.3), c + Vector2(0, y + s * 0.15), c + Vector2(s * 0.6, y - s * 0.3)]), col, w * 1.2, true)
			"kick":  # bota chutando
				draw_polyline(PackedVector2Array([c + Vector2(-s * 0.5, -s * 0.9), c + Vector2(-s * 0.2, -s * 0.1), c + Vector2(s * 0.55, -s * 0.05)]), col, w * 1.4, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.35, -s * 0.35), c + Vector2(s * 0.9, -s * 0.2), c + Vector2(s * 0.9, s * 0.15), c + Vector2(s * 0.3, s * 0.15)]), col)
				for k in 3:
					draw_line(c + Vector2(s * 1.0, -s * 0.5 + k * s * 0.35), c + Vector2(s * 1.25, -s * 0.6 + k * s * 0.45), col, w * 0.6, true)
			"fury":  # chama/raio
				draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.15, -s * 0.95), c + Vector2(-s * 0.5, s * 0.1), c + Vector2(-s * 0.05, s * 0.1),
					c + Vector2(-s * 0.2, s * 0.95), c + Vector2(s * 0.55, -s * 0.15), c + Vector2(s * 0.08, -s * 0.15)]), col)
			"aim":   # mira
				draw_arc(c, s * 0.7, 0, TAU, 32, col, w * 0.7, true)
				for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					draw_line(c + d * s * 0.35, c + d * s * 1.0, col, w * 0.7, true)
				draw_circle(c, w * 0.6, col)


class Hotbar extends Control:
	const SLOTS := 7

	func _draw() -> void:
		var w := size.x / SLOTS
		var f := get_theme_default_font()
		var items: Array = []
		for s: Variant in Game.inventory.slots if Game.inventory else []:
			if s is Dictionary and str((s as Dictionary).get("id", "")) != "":
				items.append(s)
		for i in SLOTS:
			var r := Rect2(i * w + 4, 0, w - 8, size.y)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.1, 0.09, 0.08, 0.82)
			sb.set_corner_radius_all(8)
			sb.border_color = Color(0.98, 0.78, 0.3, 0.9) if i == 0 else Color(0.5, 0.45, 0.38, 0.8)
			sb.set_border_width_all(3 if i == 0 else 2)
			draw_style_box(sb, r)
			if i < items.size():
				var it: Dictionary = items[i]
				var d: Dictionary = DB.items.get(str(it["id"]), {})
				ItemIcons.draw(self, str(it["id"]), Rect2(r.position + Vector2(10, 5), Vector2(r.size.x - 20, r.size.y - 26)))
				var nm := str(d.get("name", it["id"]))
				if nm.length() > 9:
					nm = nm.split(" ")[0].left(9)
				draw_string(f, Vector2(r.position.x, r.end.y - 8), nm, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 13, Color(1, 0.95, 0.84))
				if int(it.get("qty", 1)) > 1:
					draw_string(f, r.position + Vector2(r.size.x - 22, 22), str(it["qty"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
			draw_rect(Rect2(r.position.x + 8, r.end.y - 4, r.size.x - 16, 3), Color(0.4, 0.8, 0.3) if i < items.size() else Color(0.3, 0.3, 0.3))


class Minimap extends Control:
	var hud: GameHUD
	const SCALE := 2.6   ## px por metro
	var _circ: PackedVector2Array = PackedVector2Array()
	var _circ_key: Vector3 = Vector3.ZERO

	func _circle(c: Vector2, r: float) -> PackedVector2Array:
		if _circ.is_empty() or _circ_key != Vector3(c.x, c.y, r):
			_circ_key = Vector3(c.x, c.y, r)
			_circ = PackedVector2Array()
			for i in 32:
				_circ.append(c + Vector2.from_angle(TAU * i / 32.0) * r)
		return _circ

	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) / 2
		draw_circle(c, r, Color(0.33, 0.36, 0.24, 0.92))
		if hud == null or hud.player == null:
			return
		var p: Vector3 = hud.player.global_position
		var yaw: float = hud.camera.global_rotation.y if hud.camera else 0.0
		var to_map := func(w: Vector3) -> Vector2:
			return c + Vector2(w.x - p.x, w.z - p.z).rotated(-yaw) * SCALE
		var view := Rect2(p.x - r / SCALE - 2.0, p.z - r / SCALE - 2.0, r / SCALE * 2.0 + 4.0, r / SCALE * 2.0 + 4.0)
		for f: Dictionary in hud.minimap_features():
			var rc: Rect2 = f["rect"]
			if not rc.intersects(view):
				continue
			var pts := PackedVector2Array()
			var inside := true
			for v: Vector2 in [rc.position, Vector2(rc.end.x, rc.position.y), rc.end, Vector2(rc.position.x, rc.end.y)]:
				var m: Vector2 = to_map.call(Vector3(v.x, 0, v.y))
				inside = inside and (m - c).length() <= r - 2
				pts.append(m)
			if inside:
				draw_colored_polygon(pts, f["color"])
			else:   # recorta no círculo do minimapa
				for poly: PackedVector2Array in Geometry2D.intersect_polygons(pts, _circle(c, r - 2)):
					if poly.size() >= 3:
						draw_colored_polygon(poly, f["color"])
		# inimigos perto: vermelho se já viram o Caio, cinza se ainda não
		for n: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
			var e := n as Enemy
			if e == null or e.is_dead():
				continue
			var em: Vector2 = to_map.call(e.global_position)
			if (em - c).length() > r - 6:
				continue
			var hot := e.state in ["alerta", "perseguicao", "ataque", "cobertura", "cercar"]
			draw_circle(em, 4.5 if hot else 3.5, Color(0.95, 0.25, 0.18) if hot else Color(0.75, 0.72, 0.66, 0.8))
		if hud.objective_pos is Vector3:
			var m: Vector2 = to_map.call(hud.objective_pos)
			var dv := m - c
			if dv.length() > r - 10:
				m = c + dv.normalized() * (r - 10)
			draw_circle(m, 7, Color(0.98, 0.78, 0.3))
			draw_circle(m, 3, Color(0.4, 0.2, 0))
		var fwd: Vector3 = hud.player.facing()
		var a: float = Vector2(fwd.x, fwd.z).rotated(-yaw).angle()
		var tri := PackedVector2Array([c + Vector2(11, 0).rotated(a), c + Vector2(-7, 7).rotated(a), c + Vector2(-7, -7).rotated(a)])
		draw_colored_polygon(tri, Color(1.0, 0.85, 0.2))
		draw_arc(c, r - 1, 0, TAU, 64, Color(0.98, 0.78, 0.3, 0.9), 3.0, true)


class PortraitView extends Control:
	## Retrato 3D do Caio renderizado UMA vez num SubViewport (custo zero por quadro).
	func _ready() -> void:
		var svc := SubViewportContainer.new()
		svc.stretch = true
		svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(svc)
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.size = Vector2i(160, 160)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		svc.add_child(vp)
		var model: Node3D = (load(PlayerController.MODEL_SCENE) as PackedScene).instantiate()
		vp.add_child(model)
		vp.msaa_3d = Viewport.MSAA_4X
		var cam := Camera3D.new()
		cam.fov = 22
		vp.add_child(cam)
		cam.look_at_from_position(Vector3(0.3, 1.7, 1.0), Vector3(0, 1.655, 0.04), Vector3.UP)
		var l := DirectionalLight3D.new()
		l.light_color = Color(1, 0.85, 0.7)
		vp.add_child(l)
		l.look_at_from_position(Vector3(1, 2, 2), Vector3.ZERO, Vector3.UP)
		var we := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.55, 0.6, 0.75)
		we.environment = e
		vp.add_child(we)

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.35, 0.3, 0.22, 0.9)
		sb.set_corner_radius_all(14)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAW:
			pass
