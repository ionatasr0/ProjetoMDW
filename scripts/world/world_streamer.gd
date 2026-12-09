class_name WorldStreamer
extends Node3D
## Mundo semiaberto em setores (bloco 1): carrega/descarrega setores de 64 m em volta do Caio SEM tela de
## carregamento (estilo Genshin). Modelo Valheim adaptado ao M34: setores num raio `load_radius` ficam montados,
## só os do raio `active_radius` têm inimigos pensando. Monta no máximo UM setor por quadro (sem engasgo grande).
## O setor (0, 0) é a cena feita à mão (Vila do Trapiche): aqui só se completa o chão em volta dela.
##
## Também cria: chão de mata além do bairro, o mar ao sul, paredes invisíveis na borda e o registro de setores
## visitados (Game.world["setores_vistos"]) para o mapa.

signal sector_loaded(s: Vector2i)
signal sector_unloaded(s: Vector2i)
signal area_changed(street: String, poi: String)

static var enabled: bool = true         ## testes antigos podem desligar

var layout: BairroLayout
var target: Node3D
var load_radius: int = 2
var active_radius: int = 1
var max_builds_per_frame: int = 1
var loaded: Dictionary = {}             ## Vector2i -> Node3D
var spawners: Dictionary = {}           ## Vector2i -> EnemySpawner
var current: Vector2i = Vector2i(9999, 9999)
var _queue: Array = []
var _area_t: float = 0.0
var _street: String = ""
var _poi: String = ""


func _ready() -> void:
	if layout == null:
		layout = BairroLayout.load_default()
	_build_surroundings()
	if target:
		update_now(1)   # o anel de perto já nasce pronto; o resto vem um setor por quadro


## Monta já o que falta até o raio `radius` (início, teletransporte, testes); -1 = tudo.
func update_now(radius: int = -1) -> void:
	_refresh(true)
	var rest: Array = []
	while not _queue.is_empty():
		var k: Vector2i = _queue.pop_front()
		if radius < 0 or _cheb(k, current) <= radius:
			_load(k)
		else:
			rest.append(k)
	_queue = rest


func _process(delta: float) -> void:
	if target == null or not enabled:
		return
	_refresh(false)
	for i in max_builds_per_frame:
		if _queue.is_empty():
			break
		_load(_queue.pop_front())
	_area_t -= delta
	if _area_t <= 0.0:
		_area_t = 0.5
		_check_area()


func _refresh(force: bool) -> void:
	var s := layout.sector_of(target.global_position)
	if s == current and not force:
		return
	current = s
	_mark_seen(s)
	# descarrega com folga de 1 (não fica montando/desmontando na divisa)
	for k: Vector2i in loaded.keys():
		if _cheb(k, s) > load_radius + 1:
			_unload(k)
	for k: Vector2i in spawners.keys():
		if _cheb(k, s) > active_radius + 1:
			(spawners[k] as Node).queue_free()
			spawners.erase(k)
	var want: Array = []
	for dx in range(-load_radius, load_radius + 1):
		for dz in range(-load_radius, load_radius + 1):
			var k := Vector2i(s.x + dx, s.y + dz)
			if layout.in_bairro(k) and not loaded.has(k) and not _queue.has(k):
				want.append(k)
	want.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _cheb(a, s) < _cheb(b, s))
	_queue.append_array(want)
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _cheb(a, s) < _cheb(b, s))
	_activate(s)


static func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func _load(k: Vector2i) -> void:
	if loaded.has(k) or not layout.in_bairro(k):
		return
	var node := SectorBuilder.build(layout, k)
	add_child(node)
	loaded[k] = node
	sector_loaded.emit(k)
	if _cheb(k, current) <= active_radius:
		_activate(current)


func _unload(k: Vector2i) -> void:
	var n: Node = loaded[k]
	loaded.erase(k)
	n.queue_free()
	sector_unloaded.emit(k)


## Inimigos só nos setores ativos (3×3) e já montados (o chão precisa existir), com teto de vivos para o M34.
func _activate(s: Vector2i) -> void:
	if not EnemySpawner.enabled:
		return
	var cfg: Dictionary = layout.data.get("enemies", {})
	var cap := int(cfg.get("max_active", 16))
	var order: Array = []
	for dx in range(-active_radius, active_radius + 1):
		for dz in range(-active_radius, active_radius + 1):
			order.append(Vector2i(s.x + dx, s.y + dz))
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _cheb(a, s) < _cheb(b, s))
	for k: Vector2i in order:
		if spawners.has(k) or not loaded.has(k):
			continue
		var list: Array = layout.enemies_in(k)
		if list.is_empty():
			continue
		var room := cap - alive_enemies()
		if room <= 0:
			break
		var sp := EnemySpawner.new()
		sp.name = "Inimigos_%d_%d" % [k.x, k.y]
		sp.area_key = "setor_%d_%d" % [k.x, k.y]
		sp.respawn_days = int(cfg.get("respawn_days", 1))
		sp.target = target
		sp.spawns = list.slice(0, room)
		spawners[k] = sp
		add_child(sp)


func alive_enemies() -> int:
	var n := 0
	for sp: EnemySpawner in spawners.values():
		n += sp.alive().size()
	return n


func _mark_seen(s: Vector2i) -> void:
	if not Game.world.has("setores_vistos"):
		Game.world["setores_vistos"] = []
	var seen: Array = Game.world["setores_vistos"]
	var key := "%d,%d" % [s.x, s.y]
	if not seen.has(key):
		seen.append(key)


## Nome da rua / ponto de interesse em que o Caio está (o HUD mostra ao mudar).
func _check_area() -> void:
	var p := target.global_position
	var st := layout.street_name_at(p)
	var poi: Dictionary = layout.poi_at(p)
	var pn := str(poi.get("name", ""))
	if layout.core.has_point(Vector2(p.x, p.z)):
		pn = "Vila do Trapiche"
	if st != _street or pn != _poi:
		_street = st
		_poi = pn
		area_changed.emit(st, pn)


func area_label() -> String:
	if _poi != "":
		return _poi
	return _street if _street != "" else layout.data.get("name", "")


# ------------------------------------------------------------------ em volta do bairro

func _build_surroundings() -> void:
	var b := layout.bounds
	var sea_z := float(layout.data.get("sea_z", b.end.y))
	# chão de mata fora do bairro (só visual, fica atrás da névoa)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ext := 900.0
	var rects: Array = BairroLayout.rect_subtract(Rect2(-ext, -ext, ext * 2.0, sea_z + ext), Rect2(b.position.x, b.position.y, b.size.x, sea_z - b.position.y))
	for r: Rect2 in rects:
		var y := -0.02
		var pts := [Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y), Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y)]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			var v: Vector3 = pts[idx]
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z) / 5.0)
			st.set_color(Color(0.85, 0.95, 0.75, 0.48))
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Mata"
	mi.mesh = st.commit()
	mi.material_override = SectorBuilder.material("chao")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# mar ao sul
	var sea := MeshInstance3D.new()
	sea.name = "Mar"
	var pm := PlaneMesh.new()
	pm.size = Vector2(ext * 2.0, 900.0)
	sea.mesh = pm
	sea.position = Vector3(0, -0.35, sea_z + 450.0 - 2.0)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.16, 0.48, 0.62)
	wm.roughness = 0.25
	wm.metallic_specular = 0.6
	sea.material_override = Stylize.material_from(wm, 0.25, 0.0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	# chão físico único (o visual de cada setor fica por cima) + paredes invisíveis na borda
	var body := StaticBody3D.new()
	body.name = "LimitesBairro"
	add_child(body)
	var add := func(c: Vector3, size: Vector3) -> void:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		cs.position = c
		body.add_child(cs)
	var depth := sea_z - b.position.y
	var cz := b.position.y + depth * 0.5
	add.call(Vector3(0, -0.5, cz), Vector3(b.size.x, 1.0, depth))
	add.call(Vector3(b.position.x - 0.5, 5, cz), Vector3(1, 10, depth))
	add.call(Vector3(b.end.x + 0.5, 5, cz), Vector3(1, 10, depth))
	add.call(Vector3(0, 5, b.position.y - 0.5), Vector3(b.size.x, 10, 1))
	add.call(Vector3(0, 5, sea_z - 1.5), Vector3(b.size.x, 10, 1))


# ------------------------------------------------------------------ minimapa

func map_features(p: Vector3, radius: float) -> Array:
	return layout.map_features_near(p, radius)
