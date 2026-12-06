class_name PuzzlePanel
extends Control
## Janela de enigmas orientada a dados (puzzles.json): circuito, material e teclado.
## O Orion dá dicas progressivas (OrionBrain.hint) e nunca entrega a resposta.
## Ao resolver: OrionBrain.reward_puzzle (flag, fragmentos, itens) e o sinal `finished`.

signal finished(puzzle_id: String, solved: bool)

const AMBER := Color(1.0, 0.72, 0.25)
const CREAM := Color(1.0, 0.95, 0.84)
const DIM := Color(0.36, 0.33, 0.3)

var brain: OrionBrain
var puzzle_id: String = ""
var data: Dictionary = {}
var solved: bool = false
var rots: Array = []
var _code: String = ""
var _body: VBoxContainer
var _title: Label
var _question: Label
var _feedback: Label
var _hint: Label
var _grid_box: GridContainer
var _code_label: Label
var _tiles: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -300
	panel.offset_bottom = 300
	panel.add_theme_stylebox_override("panel", _box(Color(0.07, 0.06, 0.05, 0.97), AMBER))
	add_child(panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	panel.add_child(_body)


static func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(14)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	return s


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
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("normal", _box(Color(0.14, 0.12, 0.09), Color(0.5, 0.4, 0.2)))
	b.add_theme_stylebox_override("hover", _box(Color(0.2, 0.16, 0.1), AMBER))
	b.add_theme_stylebox_override("pressed", _box(Color(0.3, 0.22, 0.1), AMBER))
	b.custom_minimum_size = Vector2(w, 48)
	b.pressed.connect(cb)
	return b


func is_open() -> bool:
	return visible


func open(pid: String) -> bool:
	data = DB.puzzles.get(pid, {})
	if data.is_empty():
		return false
	puzzle_id = pid
	solved = false
	_code = ""
	_tiles.clear()
	for c in _body.get_children():
		c.free()
	_title = _lbl(str(data.get("title", pid)), 26, AMBER)
	_body.add_child(_title)
	_question = _lbl(str(data.get("question", "")), 19)
	_body.add_child(_question)
	match str(data.get("type", "")):
		"circuit":
			_build_circuit()
		"material":
			_build_material()
		"keypad":
			_build_keypad()
	_feedback = _lbl("", 18, Color(0.8, 1.0, 0.75))
	_body.add_child(_feedback)
	_hint = _lbl("", 18, AMBER)
	_body.add_child(_hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_btn("Dica do Orion", ask_hint, 200))
	row.add_child(_btn("Sair", close.bind(false), 120))
	_body.add_child(row)
	visible = true
	if brain:
		brain.set_mood("curious")
	return true


func close(was_solved: bool = false) -> void:
	if not visible:
		return
	visible = false
	finished.emit(puzzle_id, was_solved)


func ask_hint() -> String:
	if brain == null:
		return ""
	var h := brain.hint(puzzle_id)
	_hint.text = "Orion: " + h
	return h


func _win(msg: String) -> void:
	if solved:
		return
	solved = true
	_feedback.text = msg
	AudioManager.play_sfx("puzzle_ok")
	if brain:
		brain.reward_puzzle(puzzle_id)
	else:
		Game.set_flag(str(data.get("flag", "puzzle_" + puzzle_id)))
		Events.puzzle_solved.emit(puzzle_id)
	var pid := puzzle_id
	var t := get_tree().create_timer(1.0)
	t.timeout.connect(func() -> void:
		if visible and puzzle_id == pid:
			close(true))


# ------------------------------------------------------------------ circuito

func _build_circuit() -> void:
	var grid: Array = data["grid"]
	rots = CircuitLogic.scramble(grid, int(data.get("seed", 1)))
	_grid_box = GridContainer.new()
	_grid_box.columns = (grid[0] as Array).size()
	_grid_box.add_theme_constant_override("h_separation", 4)
	_grid_box.add_theme_constant_override("v_separation", 4)
	_grid_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(_grid_box)
	for y in grid.size():
		for x in (grid[y] as Array).size():
			var t := CircuitTile.new()
			t.panel = self
			t.cell = Vector2i(x, y)
			t.custom_minimum_size = Vector2(72, 72)
			_grid_box.add_child(t)
			_tiles.append(t)


func rotate_tile(y: int, x: int) -> void:
	if solved:
		return
	var grid: Array = data["grid"]
	if str(grid[y][x]) == "E":
		return
	rots[y][x] = (int(rots[y][x]) + 1) % 4
	AudioManager.play_sfx("ui_click")
	for t: CircuitTile in _tiles:
		t.queue_redraw()
	if CircuitLogic.is_solved(grid, rots):
		_win("Energia chegou ao disjuntor! Circuito fechado.")


## Aplica a solução (usado pelos testes de ponta a ponta).
func solve_circuit_for_test() -> void:
	var grid: Array = data["grid"]
	var target: Array = CircuitLogic.solution_rotations(grid, data["path"])
	for c: Array in data["path"]:
		var y := int(c[0])
		var x := int(c[1])
		var guard := 0
		while int(rots[y][x]) != int(target[y][x]) and guard < 4 and not solved:
			rotate_tile(y, x)
			guard += 1


class CircuitTile:
	extends Control
	var panel: PuzzlePanel
	var cell: Vector2i

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			panel.rotate_tile(cell.y, cell.x)
		elif ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
			panel.rotate_tile(cell.y, cell.x)

	func _draw() -> void:
		var grid: Array = panel.data["grid"]
		var letter := str(grid[cell.y][cell.x])
		var on: bool = CircuitLogic.powered(grid, panel.rots).has(cell)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.1, 0.08))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.28, 0.16), false, 2.0)
		if letter == "E":
			return
		var m := CircuitLogic.mask_at(grid, panel.rots, cell.y, cell.x)
		var c := size * 0.5
		var col: Color = PuzzlePanel.AMBER if on else PuzzlePanel.DIM
		var ends := {CircuitLogic.N: Vector2(c.x, 0), CircuitLogic.E: Vector2(size.x, c.y),
			CircuitLogic.S: Vector2(c.x, size.y), CircuitLogic.W: Vector2(0, c.y)}
		for d: int in ends:
			if m & d:
				draw_line(c, ends[d], col, 9.0)
		draw_circle(c, 7.0, col)
		if letter == "S" or letter == "D":
			draw_circle(c, 18.0, Color(0.2, 0.16, 0.1))
			draw_arc(c, 18.0, 0, TAU, 24, col, 3.0)
			var f := ThemeDB.fallback_font
			var s := "F" if letter == "S" else "D"
			draw_string(f, c + Vector2(-7, 8), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)


# ------------------------------------------------------------------ material

func _build_material() -> void:
	var opts: Array = data.get("options", [])
	for i in opts.size():
		var o: Dictionary = opts[i]
		var b := _btn(str(o.get("text", "?")), choose.bind(i))
		_body.add_child(b)


func choose(i: int) -> bool:
	if solved:
		return true
	var o: Dictionary = (data.get("options", []) as Array)[i]
	if bool(o.get("correct", false)):
		_win(str(o.get("feedback", "Correto!")))
		return true
	_feedback.text = str(o.get("feedback", "Não é isso."))
	_feedback.add_theme_color_override("font_color", Color(1.0, 0.6, 0.5))
	if brain:
		brain.set_mood("worried")
	return false


# ------------------------------------------------------------------ teclado

func _build_keypad() -> void:
	_code_label = _lbl("____", 34, AMBER)
	_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(_code_label)
	var g := GridContainer.new()
	g.columns = 6
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_body.add_child(g)
	for k: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "←", "OK"]:
		g.add_child(_btn(k, _key.bind(k), 64))


func _key(k: String) -> void:
	match k:
		"←":
			_code = _code.left(maxi(0, _code.length() - 1))
		"OK":
			enter_code(_code)
			return
		_:
			if _code.length() < 4:
				_code += k
	_code_label.text = (_code + "____").left(4)


func enter_code(code: String) -> bool:
	if code == str(data.get("code", "")):
		_win("Destravado!")
		return true
	_code = ""
	if _code_label:
		_code_label.text = "____"
	_feedback.text = "Senha incorreta."
	if brain:
		brain.set_mood("confused")
	return false
