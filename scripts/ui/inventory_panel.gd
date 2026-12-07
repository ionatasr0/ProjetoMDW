class_name InventoryPanel
extends Control
## Inventário clicável: grade dos espaços da mochila, equipamentos no topo e um painel de detalhes do item
## tocado com as ações reais (Usar, Equipar, Desequipar, Desmontar, Descartar). Usa os sistemas do Game.

signal closed

const AMBER := Color(1.0, 0.72, 0.25)
const CREAM := Color(1.0, 0.95, 0.84)
const DIM := Color(0.62, 0.56, 0.48)
const SLOT_NAMES := {"melee": "Corpo a corpo", "ranged": "Distância", "outfit": "Roupa", "mask": "Máscara", "light": "Luz"}

var selected: int = -1                ## índice do espaço selecionado (-1 = nenhum)
var _grid: GridContainer
var _equip_row: HBoxContainer
var _detail: VBoxContainer
var _title: Label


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
	frame.add_theme_stylebox_override("panel", CraftingPanel._sb(Color(0.08, 0.065, 0.05, 0.97), Color(0.55, 0.42, 0.22), 18, 3))
	add_child(frame)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	frame.add_child(root)
	var top := HBoxContainer.new()
	root.add_child(top)
	_title = _lbl("", 26, AMBER)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	top.add_child(_btn("Fechar", close, 120))
	_equip_row = HBoxContainer.new()
	_equip_row.add_theme_constant_override("separation", 6)
	root.add_child(_equip_row)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root.add_child(body)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_stretch_ratio = 1.6
	body.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 7
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	sc.add_child(_grid)
	var dp := PanelContainer.new()
	dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dp.add_theme_stylebox_override("panel", CraftingPanel._sb(Color(0.11, 0.09, 0.065), Color(0.32, 0.25, 0.15)))
	body.add_child(dp)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 6)
	dp.add_child(_detail)
	Game.inventory.changed.connect(func() -> void:
		if visible:
			refresh())


func _lbl(t: String, size: int, c: Color = CREAM) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _btn(t: String, cb: Callable, w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 46)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", AMBER)
	b.add_theme_stylebox_override("normal", CraftingPanel._sb(Color(0.12, 0.09, 0.06), Color(0.45, 0.33, 0.16)))
	b.add_theme_stylebox_override("hover", CraftingPanel._sb(Color(0.18, 0.13, 0.08), AMBER))
	b.add_theme_stylebox_override("pressed", CraftingPanel._sb(Color(0.3, 0.2, 0.08), AMBER))
	b.pressed.connect(cb)
	return b


func open() -> void:
	visible = true
	selected = -1
	AudioManager.play_sfx("ui_open")
	refresh()


func close() -> void:
	if not visible:
		return
	visible = false
	AudioManager.play_sfx("ui_close")
	closed.emit()


func _slot(i: int) -> Dictionary:
	if i < 0 or i >= Game.inventory.slots.size():
		return {}
	var s: Variant = Game.inventory.slots[i]
	if s is Dictionary and str((s as Dictionary).get("id", "")) != "":
		return s
	return {}


func refresh() -> void:
	_title.text = "Mochila  ·  %.1f / %.0f kg" % [Game.inventory.total_weight(), Game.inventory.max_weight]
	for c in _equip_row.get_children():
		c.free()
	for slot: String in SLOT_NAMES:
		var id := Game.equipped_id(slot)
		var t := "%s:\n%s" % [SLOT_NAMES[slot], DB.item_name(id) if id != "" else "—"]
		var b := _btn(t, func() -> void:
			if Game.equipped_id(slot) != "":
				Game.unequip(slot)
				refresh(), 0)
		b.custom_minimum_size = Vector2(0, 58)
		b.add_theme_font_size_override("font_size", 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = "Tocar para desequipar"
		_equip_row.add_child(b)
	for c in _grid.get_children():
		c.free()
	for i in Game.inventory.slots.size():
		var cell := InvSlot.new()
		cell.panel = self
		cell.index = i
		cell.custom_minimum_size = Vector2(76, 76)
		_grid.add_child(cell)
	_show_detail()


func select(i: int) -> void:
	selected = i if not _slot(i).is_empty() else -1
	for c in _grid.get_children():
		(c as Control).queue_redraw()
	_show_detail()


func _show_detail() -> void:
	for c in _detail.get_children():
		c.free()
	var s := _slot(selected)
	if s.is_empty():
		_detail.add_child(_lbl("Toque num item para ver detalhes e ações.", 18, DIM))
		return
	var id := str(s["id"])
	var d := DB.item(id)
	_detail.add_child(_lbl("%s ×%d" % [DB.item_name(id), int(s.get("qty", 1))], 22, AMBER))
	_detail.add_child(_lbl(str(d.get("desc", "")), 17))
	var info := "Peso %.1f kg" % (float(d.get("weight", 0.0)) * int(s.get("qty", 1)))
	if s.has("dur") and float(s.get("dur", -1.0)) >= 0.0 and Inventory.max_durability(id) > 0.0:
		info += "  ·  Durabilidade %d/%d" % [int(s["dur"]), int(Inventory.max_durability(id))]
	var w: Dictionary = d.get("weapon", {})
	if not w.is_empty():
		info += "  ·  Dano %d" % int(w.get("damage", 0))
	_detail.add_child(_lbl(info, 16, DIM))
	if Game.knowledge.is_discovered("item", id) and str(d.get("analysis", "")) != "":
		_detail.add_child(_lbl("Orion: " + str(d["analysis"]), 16, AMBER))
	if d.has("use"):
		_detail.add_child(_btn("Usar", use_selected))
	if Game.equip_slot_for(id) != "":
		_detail.add_child(_btn("Equipar (%s)" % SLOT_NAMES.get(Game.equip_slot_for(id), ""), equip_selected))
	if Crafting.can_dismantle(id):
		_detail.add_child(_btn("Desmontar", func() -> void:
			Crafting.dismantle(selected)
			select(selected)))
	_detail.add_child(_btn("Descartar 1", discard_selected))


func use_selected() -> bool:
	var s := _slot(selected)
	if s.is_empty():
		return false
	var ok: bool = Game.use_item(str(s["id"]))
	refresh()
	select(selected)
	return ok


func equip_selected() -> bool:
	var s := _slot(selected)
	if s.is_empty():
		return false
	var ok: bool = Game.equip_from_inventory(str(s["id"]), selected)
	refresh()
	return ok


func discard_selected() -> bool:
	var s := _slot(selected)
	if s.is_empty():
		return false
	var ok: bool = Game.inventory.remove(str(s["id"]), 1)
	refresh()
	select(selected)
	return ok


## Um espaço da grade: cor do item, quantidade e barra de durabilidade; toque seleciona.
class InvSlot:
	extends Control
	var panel: InventoryPanel
	var index: int

	func _gui_input(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			panel.select(index)
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sel := panel.selected == index
		draw_style_box(CraftingPanel._sb(Color(0.13, 0.1, 0.07), InventoryPanel.AMBER if sel else Color(0.3, 0.24, 0.15), 10, 3 if sel else 2), r)
		var s := panel._slot(index)
		if s.is_empty():
			return
		var id := str(s["id"])
		var col := Color(str(DB.item(id).get("color", "#888888")))
		var ib := StyleBoxFlat.new()
		ib.bg_color = col.darkened(0.1)
		ib.set_corner_radius_all(8)
		ib.border_color = col.lightened(0.3)
		ib.border_width_top = 2
		draw_style_box(ib, Rect2(Vector2(12, 8), size - Vector2(24, 30)))
		var f := ThemeDB.fallback_font
		var nm := DB.item_name(id)
		if nm.length() > 9:
			nm = nm.split(" ")[0].left(9)
		draw_string(f, Vector2(0, size.y - 6), nm, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, InventoryPanel.CREAM)
		if int(s.get("qty", 1)) > 1:
			draw_string(f, Vector2(0, 22), str(int(s["qty"])), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 8, 15, Color.WHITE)
		var maxd := Inventory.max_durability(id)
		if maxd > 0.0 and s.has("dur"):
			var t := clampf(float(s["dur"]) / maxd, 0.0, 1.0)
			draw_rect(Rect2(Vector2(12, size.y - 24), Vector2((size.x - 24) * t, 3)), Color(0.4, 0.9, 0.4) if t > 0.3 else Color(1, 0.4, 0.3))
