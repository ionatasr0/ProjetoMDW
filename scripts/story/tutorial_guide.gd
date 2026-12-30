class_name TutorialGuide
extends Control
## Ensina jogando: uma dica por vez, na hora em que ela serve, e some quando o jogador faz.
## Também controla quantos botões a tela mostra (`GameHUD.stage`): começa com quase nada.

var player: PlayerController
var hud: GameHUD
var combat: PlayerCombat
var _box: PanelContainer
var _lbl: Label
var _step: String = ""
var _t: float = 0.0
var _moved: float = 0.0
var _last: Vector3 = Vector3.ZERO
var _done: Dictionary = {}
var _kills: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.045, 0.04, 0.86)
	sb.border_color = Color(0.97, 0.72, 0.32, 0.9)
	sb.border_width_left = 4
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_box.add_theme_stylebox_override("panel", sb)
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.custom_minimum_size = Vector2(440, 0)
	_box.offset_left = -300
	_box.offset_right = 140
	_box.offset_top = -250
	_box.offset_bottom = -200
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_lbl = Label.new()
	_lbl.add_theme_font_size_override("font_size", 20)
	_lbl.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.custom_minimum_size = Vector2(400, 0)
	_box.add_child(_lbl)
	_box.visible = false
	Events.enemy_killed.connect(func(_k: String) -> void: _kills += 1)


func start() -> void:
	_last = player.global_position
	hud.set_stage(0)
	_show("andar", "Arraste o círculo da esquerda para ANDAR.")


func current() -> String:
	return _step


func _show(id: String, text: String) -> void:
	if _done.has(id):
		return
	_step = id
	_t = 0.0
	_lbl.text = text
	_box.visible = true
	_box.modulate.a = 0.0
	create_tween().tween_property(_box, "modulate:a", 1.0, 0.3)
	AudioManager.play_ui("notify")


func _clear() -> void:
	_done[_step] = true
	_step = ""
	_box.visible = false


func _nearest_enemy() -> Enemy:
	return combat.nearest_enemy(11.0) if combat else null


func _process(delta: float) -> void:
	_box.visible = _step != "" and not (get_tree().get_first_node_in_group("papel") as Control).visible
	if player == null or not hud.visible:
		return
	_t += delta
	_moved += player.global_position.distance_to(_last) if player.global_position.distance_to(_last) < 2.0 else 0.0
	_last = player.global_position
	match _step:
		"andar":
			if _moved > 3.0:
				_clear()
				_show("correr", "Segure CORRER para ir mais rápido. Só que correr faz BARULHO, e tem quem escute.")
		"correr":
			if (player.is_running and _t > 1.5) or _t > 9.0:
				_clear()
				_show("seguir", "O ponto dourado no mapa mostra o próximo passo. Vá até o carro velho.")
		"seguir":
			if _t > 6.0:
				_clear()
		"furtivo":
			var e := _nearest_enemy()
			if e == null or e.state in ["perseguicao", "ataque", "alerta"] or _t > 14.0:
				_clear()
				_show("lutar", "ATACAR bate. Quando aparecer o “!”, toque em ESQUIVA na hora certa para abrir o contra-ataque.")
		"lutar":
			if _kills > 0 or _t > 18.0:
				_clear()
				hud.set_stage(2)
				_show("mais", "PESADO quebra a postura. DEFENDER segura o golpe. CURAR usa bandagem da mochila.")
		"mais", "lanterna", "defesa":
			if _t > 7.0:
				_clear()
		"":
			_idle()


func _idle() -> void:
	var e := _nearest_enemy()
	if e and not _done.has("furtivo") and not _done.has("lutar"):
		hud.set_stage(1)
		_show("furtivo", "Um Silente. Ele enxerga mal e ouve muito bem: chegue ANDANDO, pelas costas.")
	elif MissaoMercado.is_inside(player.global_position) and not Game.get_flag("luzes_mercado"):
		_show("lanterna", "Está escuro. A lanterna do peito ilumina para onde você olha.")


func hint(id: String, text: String) -> void:
	if _step != "":
		_clear()
	_show(id, text)
