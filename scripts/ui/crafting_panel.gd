class_name CraftingPanel
extends Control
## Tela de fabricação (LAB 05), aberta à mão (botão Fabricar) ou numa bancada do mundo.
## Abas: Fabricar (por categoria, ingredientes tenho/preciso, requisitos), Desmontar, Reparar,
## Pesquisa (projetos que andam com o tempo do jogo) e Projetos (plantas técnicas achadas).
## Tudo lê os sistemas reais (Crafting, ResearchSystem, MachineRepair). Não pausa o jogo:
## a pesquisa continua correndo com a tela aberta.

signal closed

const AMBER := Color(1.0, 0.72, 0.25)
const CREAM := Color(1.0, 0.95, 0.84)
const OK_C := Color(0.62, 0.95, 0.55)
const BAD := Color(1.0, 0.55, 0.45)
const DIM := Color(0.6, 0.55, 0.48)
const TABS: Array[Array] = [["fabricar", "Fabricar"], ["desmontar", "Desmontar"], ["reparar", "Reparar"],
	["pesquisa", "Pesquisa"], ["projetos", "Projetos"]]
const CATEGORIES: Array[Array] = [["", "Tudo"], ["ferramenta", "Ferramentas"], ["arma", "Armas"], ["municao", "Munição"],
	["medico", "Médico"], ["componente", "Componentes"], ["construcao", "Construção"], ["comida", "Comida"],
	["vestimenta", "Roupas"], ["melhoria", "Orion"]]

var station: String = "none"
var current_tab: String = "fabricar"
var category: String = ""
var busy: bool = false
var _content: VBoxContainer
var _title: Label
var _sub: Label
var _tab_buttons: Dictionary = {}
var _refresh_t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 60
	frame.offset_right = -60
	frame.offset_top = 28
	frame.offset_bottom = -28
	frame.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.065, 0.05, 0.97), Color(0.55, 0.42, 0.22), 18, 3))
	add_child(frame)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	frame.add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	_title = _lbl("", 26, AMBER)
	tv.add_child(_title)
	_sub = _lbl("", 16, DIM)
	tv.add_child(_sub)
	top.add_child(_btn("Fechar", close, false, 120))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)
	for t: Array in TABS:
		var b := _btn(str(t[1]), open_tab.bind(str(t[0])), true, 0)
		tabs.add_child(b)
		_tab_buttons[t[0]] = b
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	sc.add_child(_content)
	Events.research_done.connect(func(_id: String) -> void:
		if visible:
			open_tab(current_tab))


static func _sb(bg: Color, border: Color, radius: int = 10, bw: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.anti_aliasing = true
	return s


func _lbl(t: String, size: int, c: Color = CREAM) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _btn(t: String, cb: Callable, toggle: bool, w: float) -> Button:
	var b := Button.new()
	b.text = t
	b.toggle_mode = toggle
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 44)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", AMBER)
	b.add_theme_color_override("font_pressed_color", Color(0.1, 0.07, 0.03))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.4, 0.35))
	b.add_theme_stylebox_override("normal", _sb(Color(0.12, 0.09, 0.06), Color(0.45, 0.33, 0.16)))
	b.add_theme_stylebox_override("hover", _sb(Color(0.18, 0.13, 0.08), AMBER))
	b.add_theme_stylebox_override("pressed", _sb(AMBER, AMBER))
	b.add_theme_stylebox_override("disabled", _sb(Color(0.09, 0.08, 0.07), Color(0.25, 0.22, 0.18)))
	b.pressed.connect(cb)
	return b


func _card(title: String, lines: Array, action: Button = null, title_c: Color = AMBER) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.11, 0.09, 0.065), Color(0.32, 0.25, 0.15)))
	var hb := HBoxContainer.new()
	p.add_child(hb)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	vb.add_child(_lbl(title, 20, title_c))
	for ln: Array in lines:
		vb.add_child(_lbl(str(ln[0]), 16, ln[1]))
	if action:
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(action)
	return p


# ------------------------------------------------------------------ abrir

func open(at_station: String = "none", tab: String = "fabricar") -> void:
	station = at_station
	visible = true
	AudioManager.play_sfx("ui_open")
	open_tab(tab)


func close() -> void:
	if not visible:
		return
	visible = false
	AudioManager.play_sfx("ui_close")
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.5
		_header()
		if current_tab == "pesquisa" and Game.research.current != "":
			open_tab("pesquisa")


func _header() -> void:
	_title.text = Crafting.station_name(station) if station != "none" else "Fabricar à mão"
	var r := ""
	if Game.research.current != "":
		r = "  ·  Pesquisando: %s (%d%%)" % [str(ResearchSystem.def(Game.research.current).get("name", "")), int(Game.research.progress() * 100.0)]
	_sub.text = "Mochila %.1f / %.0f kg%s" % [Game.inventory.total_weight(), Game.inventory.max_weight, r]


func open_tab(tab: String) -> void:
	current_tab = tab
	for k: String in _tab_buttons:
		(_tab_buttons[k] as Button).set_pressed_no_signal(k == tab)
	_header()
	for c in _content.get_children():
		c.free()
	match tab:
		"fabricar":
			_tab_craft()
		"desmontar":
			_tab_dismantle()
		"reparar":
			_tab_repair()
		"pesquisa":
			_tab_research()
		"projetos":
			_tab_blueprints()


# ------------------------------------------------------------------ fabricar

## Receitas mostradas: as que esta estação (ou a mão) faz, conhecidas primeiro; desconhecidas aparecem
## com o que falta (conhecimento ou projeto), para o jogador saber o que buscar.
func visible_recipes() -> Array[String]:
	var known: Array[String] = []
	var locked: Array[String] = []
	for rid: String in DB.recipes:
		var r: Dictionary = DB.recipes[rid]
		var st := str(r.get("station", "none"))
		var here := st == "none" or st == station or (station == "laboratorio" and st in ["quimica", "eletronica", "bancada"])
		if not here:
			continue
		if category != "" and str(r.get("category", "")) != category:
			continue
		if Game.recipe_known(rid):
			known.append(rid)
		else:
			locked.append(rid)
	return known + locked


func _tab_craft() -> void:
	var cats := HFlowContainer.new()
	cats.add_theme_constant_override("h_separation", 6)
	cats.add_theme_constant_override("v_separation", 6)
	_content.add_child(cats)
	for c: Array in CATEGORIES:
		var b := _btn(str(c[1]), func() -> void:
			category = str(c[0])
			open_tab("fabricar"), true, 0)
		b.custom_minimum_size.y = 38
		b.set_pressed_no_signal(category == str(c[0]))
		cats.add_child(b)
	var list := visible_recipes()
	if list.is_empty():
		_content.add_child(_lbl("Nenhuma receita aqui. Outras estações (oficina, eletrônica…) fazem mais coisas.", 18, DIM))
	for rid in list:
		var r: Dictionary = DB.recipes[rid]
		var res := str(r.get("result", ""))
		var known := Game.recipe_known(rid)
		var lines: Array = []
		var ing: Dictionary = r.get("ingredients", {})
		var parts: PackedStringArray = []
		for it: String in ing:
			parts.append("%s %d/%d" % [DB.item_name(it), Game.inventory.count(it), int(ing[it])])
		var have_all := true
		for it: String in ing:
			if Game.inventory.count(it) < int(ing[it]):
				have_all = false
		lines.append(["  ·  ".join(parts), OK_C if have_all else CREAM])
		var reason := Crafting.block_reason(rid, station)
		lines.append([reason if reason != "" else "Pronto para fabricar  ·  %.1f s" % Crafting.craft_time(rid), DIM if reason != "" else OK_C])
		var b := _btn("Fabricar", craft_with_time.bind(rid), false, 140)
		b.disabled = reason != "" or busy
		var title := "%s%s" % [DB.item_name(res), (" ×%d" % int(r.get("qty", 1))) if int(r.get("qty", 1)) > 1 else ""]
		if not known:
			title = "🔒 " + title
		_content.add_child(_card(title, lines, b, AMBER if known else DIM))


## Fabrica depois do tempo da receita (som e barra no cabeçalho). Retorna false se bloqueada.
func craft_with_time(rid: String) -> bool:
	if busy or Crafting.block_reason(rid, station) != "":
		return false
	busy = true
	_sub.text = "Fabricando %s…" % DB.item_name(str(DB.recipes[rid].get("result", "")))
	await get_tree().create_timer(Crafting.craft_time(rid)).timeout
	var ok := Crafting.craft(rid, station)
	busy = false
	if ok:
		Events.toast("Fabricado: " + DB.item_name(str(DB.recipes[rid].get("result", ""))), "info")
	if visible:
		open_tab(current_tab)
	return ok


# ------------------------------------------------------------------ desmontar / reparar

func _tab_dismantle() -> void:
	var any := false
	for i in Game.inventory.slots.size():
		var sl: Variant = Game.inventory.slots[i]
		if not (sl is Dictionary) or str((sl as Dictionary).get("id", "")) == "":
			continue
		var id := str(sl["id"])
		if not Crafting.can_dismantle(id):
			continue
		any = true
		var parts: PackedStringArray = []
		var d: Dictionary = DB.item(id).get("dismantle", {})
		for p: String in d:
			parts.append("%s ×%d" % [DB.item_name(p), int(d[p])])
		var idx := i
		_content.add_child(_card("%s ×%d" % [DB.item_name(id), int(sl.get("qty", 1))], [["Vira: " + ", ".join(parts), DIM]],
			_btn("Desmontar", func() -> void:
				Crafting.dismantle(idx)
				open_tab("desmontar"), false, 150)))
	if not any:
		_content.add_child(_lbl("Nada na mochila pode ser desmontado. Caixotes, móveis e carros velhos no mundo também rendem material: use o pé de cabra.", 18, DIM))


func _tab_repair() -> void:
	var any := false
	for slot: String in Game.equipment:
		var e: Dictionary = Game.equipment[slot]
		if e.is_empty():
			continue
		any = true
		var id := str(e.get("id", ""))
		var maxd := Inventory.max_durability(id)
		var reason := Crafting.can_repair_equipped(slot)
		var b := _btn("Reparar", func() -> void:
			Crafting.repair_equipped(slot)
			open_tab("reparar"), false, 140)
		b.disabled = reason != ""
		_content.add_child(_card(DB.item_name(id), [["Durabilidade: %d / %d" % [int(e.get("dur", maxd)), int(maxd)], CREAM],
			[reason if reason != "" else "Pode reparar", DIM if reason != "" else OK_C]], b))
	for mid: String in DB.machines:
		var m: Dictionary = DB.machines[mid]
		var state := "funcionando" if Game.is_machine_repaired(mid) else ("diagnosticada" if MachineRepair.is_diagnosed(mid) else "não examinada")
		if not MachineRepair.is_diagnosed(mid) and not Game.is_machine_repaired(mid):
			continue
		any = true
		_content.add_child(_card(str(m.get("name", mid)), [["Máquina · " + state, OK_C if Game.is_machine_repaired(mid) else BAD]]))
	if not any:
		_content.add_child(_lbl("Nenhum equipamento ou máquina para reparar.", 18, DIM))


# ------------------------------------------------------------------ pesquisa / projetos

func _tab_research() -> void:
	var rs: ResearchSystem = Game.research
	if rs.current != "":
		var d := ResearchSystem.def(rs.current)
		var pb := ProgressBar.new()
		pb.value = rs.progress() * 100.0
		pb.custom_minimum_size = Vector2(0, 22)
		_content.add_child(_card("Em andamento: " + str(d.get("name", "")), [[str(d.get("desc", "")), CREAM],
			["Faltam %d min de jogo (≈ %d s reais)" % [int(rs.minutes_left()), int(rs.minutes_left() / Game.MINUTES_PER_SECOND)], AMBER]]))
		_content.add_child(pb)
	var list := rs.available(station) if station != "none" else []
	if station == "none":
		_content.add_child(_lbl("Pesquisas precisam de uma estação (oficina, bancada de eletrônica, estação química…).", 18, DIM))
	for id: String in list:
		var d := ResearchSystem.def(id)
		var reason := rs.block_reason(id, station, Game.inventory, Game.knowledge)
		var cost: PackedStringArray = []
		var c: Dictionary = d.get("cost", {})
		for it: String in c:
			cost.append("%s %d/%d" % [DB.item_name(it), Game.inventory.count(it), int(c[it])])
		var gains: PackedStringArray = ["+%d frag. de %s" % [int(d.get("fragments", 0)), DB.area_name(str(d.get("area", "")))]]
		for k in d.get("learn", []):
			gains.append("aprende " + str(DB.knowledge.get(str(k), {}).get("name", k)))
		if str(d.get("blueprint", "")) != "":
			gains.append(str(DB.blueprints.get(str(d["blueprint"]), {}).get("name", "")))
		var b := _btn("Pesquisar", func() -> void:
			rs.start(id, station)
			open_tab("pesquisa"), false, 150)
		b.disabled = reason != ""
		_content.add_child(_card(str(d.get("name", id)), [[str(d.get("desc", "")), CREAM],
			["Custo: %s  ·  %d min" % [", ".join(cost), int(d.get("minutes", 0))], DIM], ["Ganha: " + ", ".join(gains), OK_C],
			[reason, BAD] if reason != "" else ["Pode começar", OK_C]], b))
	var done: PackedStringArray = []
	for id: String in rs.done:
		done.append(str(ResearchSystem.def(id).get("name", id)))
	if not done.is_empty():
		_content.add_child(_lbl("Concluídas: " + ", ".join(done), 16, DIM))


func _tab_blueprints() -> void:
	for bid: String in DB.blueprints:
		var b: Dictionary = DB.blueprints[bid]
		var names: PackedStringArray = []
		for r in b.get("recipes", []):
			names.append(DB.item_name(str(DB.recipes.get(str(r), {}).get("result", r))))
		if Game.has_blueprint(bid):
			_content.add_child(_card(str(b.get("name", bid)), [[str(b.get("desc", "")), CREAM], ["Libera: " + ", ".join(names), OK_C]]))
		else:
			_content.add_child(_card("Projeto desconhecido", [["Procure plantas técnicas em escritórios e oficinas, ou pesquise.", DIM]], null, DIM))
