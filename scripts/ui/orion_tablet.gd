class_name OrionTablet
extends Control
## Modo tablet do Orion: a tela dele vira a interface do jogador.
## Abas: Missões, Conhecimento (árvore navegável com Estudar), Descobertas, Documentos, Receitas, Mapa, Orion.
## Pausa o jogo enquanto aberto. Tudo lê os sistemas reais (Game/DB), nada de texto fixo.

signal closed

const AMBER := Color(1.0, 0.72, 0.25)
const AMBER_DIM := Color(0.55, 0.38, 0.14)
const SCREEN := Color(0.05, 0.045, 0.035, 0.98)
const CREAM := Color(1.0, 0.95, 0.84)
const TABS: Array[Array] = [
	["missoes", "Missões"], ["conhecimento", "Conhecimento"], ["descobertas", "Descobertas"],
	["documentos", "Documentos"], ["receitas", "Receitas"], ["mapa", "Mapa"], ["orion", "Orion"],
]

var brain: OrionBrain
var hud: GameHUD
var current_tab: String = ""
var selected_area: String = "eletronica"
var selected_node: String = ""
var _content: Control
var _tab_buttons: Dictionary = {}
var _face: OrionFace2D
var _status: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 40
	frame.offset_right = -40
	frame.offset_top = 24
	frame.offset_bottom = -24
	var sb := StyleBoxFlat.new()
	sb.bg_color = SCREEN
	sb.border_color = Color(0.42, 0.36, 0.28)
	sb.set_border_width_all(10)
	sb.set_corner_radius_all(26)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	frame.add_theme_stylebox_override("panel", sb)
	add_child(frame)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	frame.add_child(root)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)
	_face = OrionFace2D.new()
	_face.custom_minimum_size = Vector2(76, 46)
	top.add_child(_face)
	_status = _lbl("", 18, AMBER)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_status)
	top.add_child(_btn("Fechar", close, false))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)
	for t: Array in TABS:
		var b := _btn(str(t[1]), open_tab.bind(str(t[0])), true)
		tabs.add_child(b)
		_tab_buttons[t[0]] = b
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(_content as VBoxContainer).add_theme_constant_override("separation", 8)
	sc.add_child(_content)


# ------------------------------------------------------------------ util

static func _sb(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _lbl(t: String, size: int, c: Color = CREAM) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _btn(t: String, cb: Callable, toggle: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", AMBER)
	b.add_theme_color_override("font_pressed_color", Color(0.1, 0.07, 0.03))
	b.add_theme_stylebox_override("normal", _sb(Color(0.1, 0.08, 0.05), AMBER_DIM))
	b.add_theme_stylebox_override("hover", _sb(Color(0.16, 0.12, 0.07), AMBER))
	b.add_theme_stylebox_override("pressed", _sb(AMBER, AMBER))
	b.pressed.connect(cb)
	return b


func _card(title: String, body: String, title_color: Color = AMBER) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.09, 0.075, 0.05), AMBER_DIM))
	var vb := VBoxContainer.new()
	p.add_child(vb)
	vb.add_child(_lbl(title, 20, title_color))
	if body != "":
		vb.add_child(_lbl(body, 17))
	return p


func _clear() -> void:
	for c in _content.get_children():
		c.free()


# ------------------------------------------------------------------ abrir/fechar

func open(tab: String = "missoes") -> void:
	visible = true
	get_tree().paused = true
	AudioManager.play_sfx("ui_open")
	if brain:
		brain.set_mood("happy")
	open_tab(tab)


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	AudioManager.play_sfx("ui_close")
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("tablet") or event.is_action_pressed("pause")):
		close()
		get_viewport().set_input_as_handled()


func open_tab(tab: String) -> void:
	current_tab = tab
	for k: String in _tab_buttons:
		(_tab_buttons[k] as Button).set_pressed_no_signal(k == tab)
	_refresh_status()
	_clear()
	match tab:
		"missoes":
			_tab_missions()
		"conhecimento":
			_tab_knowledge()
		"descobertas":
			_tab_discoveries()
		"documentos":
			_tab_documents()
		"receitas":
			_tab_recipes()
		"mapa":
			_tab_map()
		"orion":
			_tab_orion()


func _refresh_status() -> void:
	var m := brain.mood() if brain else "rest"
	_face.mood = m
	_face.queue_redraw()
	_status.text = "ORION  ·  %s  ·  bateria %d%%  ·  %s" % [
		str(OrionBrain.MOOD_NAMES.get(m, m)), int(brain.battery()) if brain else 0, Game.time_string()]


# ------------------------------------------------------------------ abas

func _tab_missions() -> void:
	var any := false
	for qid: String in DB.quests:
		var active: bool = Game.quests.is_active(qid)
		var done: bool = Game.quests.is_completed(qid)
		if not active and not done:
			continue
		any = true
		var q: Dictionary = DB.quests[qid]
		var body := str(q.get("desc", ""))
		var obs: Array = q.get("objectives", [])
		for i in obs.size():
			var ok: bool = done or Game.quests.objective_done(qid, i)
			body += "\n%s %s" % ["[x]" if ok else "[ ]", str((obs[i] as Dictionary).get("text", ""))]
		_content.add_child(_card(("✓ " if done else "") + str(q.get("title", qid)), body, Color(0.6, 1.0, 0.6) if done else AMBER))
	if not any:
		_content.add_child(_lbl("Nenhuma missão registrada ainda.", 18))
	if brain:
		_content.add_child(_lbl("Orion: " + brain.ask("missao"), 18, AMBER))


func _tab_knowledge() -> void:
	var areas := HFlowContainer.new()
	areas.add_theme_constant_override("h_separation", 6)
	areas.add_theme_constant_override("v_separation", 6)
	_content.add_child(areas)
	for a: Variant in DB.knowledge_areas:
		var aid := str((a as Dictionary).get("id", ""))
		var pr: Vector2i = Game.knowledge.area_progress(aid)
		var b := _btn("%s  %d/%d  ·  %d frag." % [DB.area_name(aid), pr.x, pr.y, Game.knowledge.frag(aid)], select_area.bind(aid), true)
		b.set_pressed_no_signal(aid == selected_area)
		areas.add_child(b)
	var tree := KnowledgeTree.new()
	tree.tablet = self
	tree.area = selected_area
	tree.custom_minimum_size = Vector2(0, 260)
	_content.add_child(tree)
	if selected_node != "" and DB.knowledge.has(selected_node):
		var n: Dictionary = DB.knowledge[selected_node]
		var state := "Aprendido" if Game.knowledge.is_learned(selected_node) else ("Disponível" if Game.knowledge.can_learn(selected_node) else "Bloqueado")
		var body := "%s\n\nCusto: %d fragmentos de %s · %s" % [str(n.get("desc", "")), int(n.get("cost", 1)), DB.area_name(str(n.get("area", ""))), state]
		var miss: Array[String] = Game.knowledge.missing_requirements(selected_node)
		if not miss.is_empty():
			var names: PackedStringArray = []
			for r in miss:
				names.append(str(DB.knowledge.get(r, {}).get("name", r)))
			body += "\nRequer: " + ", ".join(names)
		var un: Dictionary = n.get("unlocks", {})
		var parts: PackedStringArray = []
		for r in un.get("recipes", []):
			parts.append(str(DB.recipes.get(r, {}).get("name", r)))
		for s in un.get("structures", []):
			parts.append(str(DB.structures.get(s, {}).get("name", s)))
		for ab in un.get("abilities", []):
			parts.append("habilidade: " + str(ab))
		if not parts.is_empty():
			body += "\nDesbloqueia: " + ", ".join(parts)
		if Game.knowledge.is_learned(selected_node) and str(n.get("fact", "")) != "":
			body += "\n\n“%s”" % str(n["fact"])
		_content.add_child(_card(str(n.get("name", selected_node)), body))
		if Game.knowledge.can_learn(selected_node):
			_content.add_child(_btn("Estudar", func() -> void: study_selected(), false))


func select_area(aid: String) -> void:
	selected_area = aid
	selected_node = ""
	open_tab("conhecimento")


func select_node(nid: String) -> void:
	selected_node = nid
	selected_area = str(DB.knowledge.get(nid, {}).get("area", selected_area))
	open_tab("conhecimento")


func study_selected() -> bool:
	var ok: bool = Game.study(selected_node)
	open_tab("conhecimento")
	return ok


func _tab_discoveries() -> void:
	var list: Array = OrionBrain.discoveries()
	if list.is_empty():
		_content.add_child(_lbl("Nada analisado ainda. Chegue perto de objetos e toque em ANALISAR.", 18))
		return
	_content.add_child(_lbl("Descobertas registradas: %d" % list.size(), 18, AMBER))
	for d: Dictionary in list:
		var body := "%s · %s · dia %d\n%s" % [str(d.get("kind", "")).capitalize(), DB.area_name(str(d.get("area", ""))), int(d.get("day", 0)), str(d.get("analysis", ""))]
		if str(d.get("risk", "")) != "":
			body += "\nRisco: " + str(d["risk"])
		_content.add_child(_card(str(d.get("name", "")), body))


func _tab_documents() -> void:
	var ids: Array[String] = Game.knowledge.discoveries_of("document")
	if ids.is_empty():
		_content.add_child(_lbl("Nenhum documento lido ainda.", 18))
		return
	for id in ids:
		var d: Dictionary = DB.documents.get(id, {})
		_content.add_child(_card(str(d.get("title", id)), str(d.get("text", ""))))


func _tab_recipes() -> void:
	var known := 0
	for rid: String in DB.recipes:
		var r: Dictionary = DB.recipes[rid]
		if not Game.recipe_known(rid):
			continue
		known += 1
		var ing: PackedStringArray = []
		var g: Dictionary = r.get("ingredients", {})
		for it: String in g:
			ing.append("%s ×%d (%d)" % [DB.item_name(it), int(g[it]), Game.inventory.count(it)])
		_content.add_child(_card(str(r.get("name", rid)), "Materiais: " + ", ".join(ing)))
	if known == 0:
		_content.add_child(_lbl("Nenhuma receita conhecida. Estude conhecimentos para aprender a fabricar.", 18))


func _tab_map() -> void:
	var m := TabletMap.new()
	m.tablet = self
	m.custom_minimum_size = Vector2(0, 420)
	_content.add_child(m)
	if not hud.field_site.is_empty():
		_content.add_child(_lbl("□  %s · %s" % [hud.field_site.name,"recolhido" if hud.field_site.empty else "reserva localizada"],18,AMBER))
	_content.add_child(_lbl(hud.region_name + "  ·  losango amarelo: objetivo  ·  azul: você  ·  quadrado: Orion  ·  círculo vazio: a analisar  ·  verde: já analisado", 16, AMBER))


func _tab_orion() -> void:
	if brain == null:
		return
	_content.add_child(_card("Estado", "Humor: %s\nBateria: %d%%\nDescobertas: %d" % [
		str(OrionBrain.MOOD_NAMES.get(brain.mood(), brain.mood())), int(brain.battery()), OrionBrain.discoveries().size()]))
	_content.add_child(_card("Monitoramento ambiental", brain.environment_report()))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_content.add_child(row)
	var answer := _lbl("", 18, AMBER)
	for e: Array in [["ambiente", "Como está o ambiente?"], ["missao", "O que fazemos agora?"], ["bateria", "Sua bateria?"]]:
		var topic: String = e[0]
		row.add_child(_btn(str(e[1]), func() -> void:
			answer.text = "Orion: " + brain.ask(topic)
			_refresh_status(), false))
	_content.add_child(answer)


# ------------------------------------------------------------------ peças desenhadas

## Árvore de uma área: colunas por nível (tier), linhas para os requisitos.
class KnowledgeTree:
	extends Control
	var tablet: OrionTablet
	var area: String = ""
	var _rects: Dictionary = {}

	func _layout() -> void:
		_rects.clear()
		var by_tier: Dictionary = {}
		for k: String in DB.knowledge:
			var n: Dictionary = DB.knowledge[k]
			if str(n.get("area", "")) != area:
				continue
			var t := int(n.get("tier", 1))
			if not by_tier.has(t):
				by_tier[t] = []
			(by_tier[t] as Array).append(k)
		var tiers: Array = by_tier.keys()
		tiers.sort()
		var cw: float = size.x / maxf(1.0, float(tiers.size()))
		for ti in tiers.size():
			var col: Array = by_tier[tiers[ti]]
			var ch: float = size.y / maxf(1.0, float(col.size()))
			for i in col.size():
				var c := Vector2(cw * (ti + 0.5), ch * (i + 0.5))
				_rects[col[i]] = Rect2(c - Vector2(minf(cw - 24.0, 230.0) * 0.5, 30), Vector2(minf(cw - 24.0, 230.0), 60))

	func _draw() -> void:
		_layout()
		var f := ThemeDB.fallback_font
		for k: String in _rects:
			for r in DB.knowledge[k].get("requires", []):
				if _rects.has(r):
					var a: Rect2 = _rects[r]
					var b: Rect2 = _rects[k]
					draw_line(a.get_center() + Vector2(a.size.x * 0.5, 0), b.get_center() - Vector2(b.size.x * 0.5, 0), OrionTablet.AMBER_DIM, 3.0)
		for k: String in _rects:
			var rc: Rect2 = _rects[k]
			var learned: bool = Game.knowledge.is_learned(k)
			var can: bool = Game.knowledge.can_learn(k)
			var bg := OrionTablet.AMBER if learned else Color(0.12, 0.09, 0.05)
			var border := OrionTablet.AMBER if (learned or can) else Color(0.3, 0.26, 0.2)
			draw_rect(rc, bg)
			draw_rect(rc, border, false, 4.0 if k == tablet.selected_node else 2.0)
			var tc := Color(0.1, 0.07, 0.03) if learned else (OrionTablet.CREAM if can else Color(0.55, 0.5, 0.45))
			draw_string(f, rc.position + Vector2(8, 26), str(DB.knowledge[k].get("name", k)), HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 16, 15, tc)
			var st := "aprendido" if learned else ("pode estudar" if can else "%d frag." % int(DB.knowledge[k].get("cost", 1)))
			draw_string(f, rc.position + Vector2(8, 48), st, HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 16, 13, tc)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			for k: String in _rects:
				if (_rects[k] as Rect2).has_point((ev as InputEventMouseButton).position):
					tablet.select_node(k)
					return


## Mapa da região atual: traçado do HUD, jogador, Orion, objetivo e alvos de análise.
class TabletMap:
	extends Control
	var tablet: OrionTablet

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.07, 0.05))
		var hud := tablet.hud
		if hud == null:
			return
		var extent := Vector2(98,57) if hud.field_layout else Vector2(64,34)
		var sc: float = minf(size.x / extent.x, size.y / extent.y)
		var o := size * 0.5
		var w2s := func(p: Vector3) -> Vector2: return o + Vector2(p.x, p.z) * sc
		for f: Dictionary in hud.map_features:
			var r: Rect2 = f["rect"]
			draw_rect(Rect2(o + r.position * sc, r.size * sc), f["color"])
		for n: Node in tablet.get_tree().get_nodes_in_group(Scannable.GROUP):
			var s := n as Scannable
			if s and s.is_visible_in_tree():
				var pt: Vector2 = w2s.call(s.global_position)
				if s.is_analyzed():
					draw_circle(pt, 5.0, Color(0.6, 1.0, 0.6))
				else:
					draw_arc(pt, 6.0, 0, TAU, 16, OrionTablet.AMBER, 2.0)
		if not hud.field_site.is_empty():
			var site: Vector2 = w2s.call(hud.field_site.position)
			draw_rect(Rect2(site-Vector2(5,5),Vector2(10,10)),Color.AQUAMARINE,not hud.field_site.empty)
		if hud.objective_pos is Vector3:
			var op: Vector2 = w2s.call(hud.objective_pos)
			draw_colored_polygon(PackedVector2Array([op + Vector2(0, -9), op + Vector2(9, 0), op + Vector2(0, 9), op + Vector2(-9, 0)]), Color(1.0, 0.85, 0.2))
		if hud.player:
			draw_circle(w2s.call(hud.player.global_position), 8.0, Color(0.3, 0.75, 1.0))
		var orion := tablet.get_tree().current_scene.get_node_or_null("Orion") as Node3D if tablet.get_tree().current_scene else null
		if orion == null and hud.player:
			orion = hud.player.get_parent().get_node_or_null("Orion") as Node3D
		if orion:
			var p: Vector2 = w2s.call(orion.global_position)
			draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), OrionTablet.AMBER)


## Rosto do Orion em 2D (mesmos estados da tela 3D), para o cabeçalho do tablet.
class OrionFace2D:
	extends Control
	var mood: String = "happy"

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.035, 0.03))
		var c := OrionTablet.AMBER
		var px := size.x / 20.0
		var e := OrionBrain.expression_for(mood)
		var le := Vector2(size.x * 0.3, size.y * 0.42)
		var re := Vector2(size.x * 0.7, size.y * 0.42)
		var m := Vector2(size.x * 0.5, size.y * 0.75)
		for eye: Vector2 in [le, re]:
			match e:
				0:
					draw_line(eye - Vector2(px * 2, 0), eye + Vector2(px * 2, 0), c, px * 0.8)
				1:
					draw_polyline(PackedVector2Array([eye + Vector2(-px * 2, px), eye + Vector2(0, -px), eye + Vector2(px * 2, px)]), c, px * 0.8)
				4:
					draw_circle(eye, px * 1.8, c)
				6:
					draw_arc(eye, px * 1.4, Time.get_ticks_msec() * 0.005, Time.get_ticks_msec() * 0.005 + 4.0, 10, c, px * 0.6)
				_:
					draw_circle(eye, px * 1.2, c)
		match e:
			1:
				draw_line(m - Vector2(px * 2, 0), m + Vector2(px * 2, 0), c, px * 0.7)
			3, 7:
				draw_polyline(PackedVector2Array([m + Vector2(-px * 2, px * 0.6), m, m + Vector2(px * 2, px * 0.6)]), c, px * 0.7)
			4:
				draw_arc(m, px, 0, TAU, 12, c, px * 0.5)
			5:
				draw_line(m + Vector2(-px * 2, px * 0.4), m + Vector2(px * 2, -px * 0.4), c, px * 0.7)
			2:
				draw_circle(m + Vector2(px, 0), px * 0.6, c)
			_:
				draw_line(m - Vector2(px, 0), m + Vector2(px, 0), c, px * 0.6)
