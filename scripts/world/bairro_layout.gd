class_name BairroLayout
extends RefCounted
## Planta do bairro (mundo semiaberto, bloco 1): ruas, calçadas, quarteirões, lotes/prédios, pontos de interesse
## e inimigos por setor — tudo calculado dos dados (`data/world/*.json`), determinístico (mesma semente = mesmo bairro).
## Sem cena: o SectorBuilder transforma isto em malhas e o WorldStreamer carrega/descarrega por setor.
##
## O plano é PARTICIONADO sem sobreposição: ruas (leste-oeste inteiras, norte-sul em trechos entre cruzamentos),
## calçadas (anel de cada quarteirão) e miolo do quarteirão. O núcleo feito à mão (Vila do Trapiche) é recortado.

const DATA_PATH := "res://data/world/bairro_trapiche.json"

var data: Dictionary = {}
var sector_size: float = 64.0
var sector_radius: int = 5
var bounds: Rect2                          ## bairro inteiro (x, z)
var core: Rect2                            ## cena feita à mão (não gera nada por cima)
var streets: Array = []                    ## [{rect: Rect2, name, ew: bool, w}]
var sidewalks: Array = []                  ## [{rect: Rect2}]
var lots: Array = []                       ## [{rect, interior: bool}] miolos dos quarteirões
var blocks: Array = []                     ## [{rect (miolo+calçada), inner: Rect2, poi: String}]
var buildings: Array = []                  ## [{id, rect, h, floors, style, front: Vector2, wall: Color, wood: Color, roof}]
var props: Array = []                      ## [{kind, pos: Vector3, rot}] (árvores, carros, coreto, bomba de gasolina…)
var pois: Array = []                       ## [{id, kind, name, rect}]
var _by_sector: Dictionary = {}            ## Vector2i -> {buildings: [], props: []}


static func load_default() -> BairroLayout:
	var l := BairroLayout.new()
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("BairroLayout: dados ausentes")
		return l
	var d: Variant = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		l.build(d as Dictionary)
	return l


func build(d: Dictionary) -> void:
	data = d
	sector_size = float(d.get("sector_size", 64))
	sector_radius = int(d.get("sector_radius", 5))
	var half: float = sector_size * (sector_radius + 0.5)
	bounds = Rect2(-half, -half, half * 2.0, half * 2.0)
	var c: Array = d.get("core", [-30, -21, 60, 42])
	core = Rect2(float(c[0]), float(c[1]), float(c[2]), float(c[3]))
	_build_streets()
	_build_blocks()
	_index()


# ------------------------------------------------------------------ ruas e quarteirões

func _ew() -> Array:
	var a: Array = data.get("streets_ew", [])
	a.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["z"]) < float(q["z"]))
	return a


func _ns() -> Array:
	var a: Array = data.get("streets_ns", [])
	a.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["x"]) < float(q["x"]))
	return a


## Bordas (inicial, final) dos intervalos ENTRE ruas, de um eixo, dentro de [lo, hi].
static func _gaps(lines: Array, key: String, lo: float, hi: float) -> Array:
	var out: Array = []
	var cur := lo
	for s: Dictionary in lines:
		var c := float(s[key])
		var w := float(s["w"]) * 0.5
		if c - w > cur:
			out.append(Vector2(cur, c - w))
		cur = c + w
	if hi > cur:
		out.append(Vector2(cur, hi))
	return out


func _sea_limit() -> float:
	return float(data.get("sea_z", bounds.end.y))


func _build_streets() -> void:
	streets.clear()
	var x0 := bounds.position.x
	var x1 := bounds.end.x
	for s: Dictionary in _ew():
		var w := float(s["w"])
		var r := Rect2(x0, float(s["z"]) - w * 0.5, x1 - x0, w)
		for piece: Rect2 in rect_subtract(r, core):
			streets.append({"rect": piece, "name": str(s.get("name", "")), "ew": true, "w": w})
	# norte-sul: trechos entre as ruas leste-oeste (sem sobrepor o asfalto dos cruzamentos)
	var zs: Array = _gaps(_ew(), "z", bounds.position.y, _sea_limit())
	for s: Dictionary in _ns():
		var w := float(s["w"])
		var cx := float(s["x"])
		for g: Vector2 in zs:
			if float(g.y) > float(data.get("orla_z", 1e9)):
				continue   # a orla não tem ruas transversais
			var r := Rect2(cx - w * 0.5, g.x, w, g.y - g.x)
			for piece: Rect2 in rect_subtract(r, core):
				streets.append({"rect": piece, "name": str(s.get("name", "")), "ew": false, "w": w})


func _build_blocks() -> void:
	blocks.clear()
	sidewalks.clear()
	lots.clear()
	buildings.clear()
	props.clear()
	pois.clear()
	var rng := RandomNumberGenerator.new()
	var seed0 := int(data.get("seed", 1931))
	var xs: Array = _gaps(_ns(), "x", bounds.position.x, bounds.end.x)
	var zs: Array = _gaps(_ew(), "z", bounds.position.y, _sea_limit())
	var sw := float(data.get("sidewalk", 2.5))
	var sw_av := float(data.get("sidewalk_avenue", 3.0))
	var orla := float(data.get("orla_z", 1e9))
	for gx: Vector2 in xs:
		for gz: Vector2 in zs:
			var br := Rect2(gx.x, gz.x, gx.y - gx.x, gz.y - gz.x)
			if br.size.x < 6.0 or br.size.y < 6.0:
				continue
			var beach := gz.x >= orla
			# calçada mais larga encostada na avenida (igual à cena feita à mão)
			var top := sw_av if absf(gz.x - 3.5) < 0.01 else sw
			var bot := sw_av if absf(gz.y + 3.5) < 0.01 else sw
			if gz.x <= bounds.position.y + 0.01:
				top = 0.0
			if beach:
				top = sw
				bot = 0.0
			var left := sw if gx.x > bounds.position.x + 0.01 else 0.0
			var right := sw if gx.y < bounds.end.x - 0.01 else 0.0
			var inner := Rect2(br.position.x + left, br.position.y + top, br.size.x - left - right, br.size.y - top - bot)
			var poi := _poi_at(br)
			var b := {"rect": br, "inner": inner, "poi": poi, "beach": beach}
			blocks.append(b)
			# anel de calçada (4 tiras sem sobreposição)
			var ring: Array = [
				Rect2(br.position.x, br.position.y, br.size.x, top),
				Rect2(br.position.x, inner.end.y, br.size.x, bot),
				Rect2(br.position.x, inner.position.y, left, inner.size.y),
				Rect2(inner.end.x, inner.position.y, right, inner.size.y),
			]
			for r: Rect2 in ring:
				if r.size.x <= 0.01 or r.size.y <= 0.01:
					continue
				for piece: Rect2 in rect_subtract(r, core):
					sidewalks.append({"rect": piece})
			for piece: Rect2 in rect_subtract(inner, core):
				lots.append({"rect": piece, "sand": beach, "plaza": poi != "" and _poi_kind(poi) in ["praca", "campo"]})
			rng.seed = seed0 ^ (int(br.position.x * 7.0) * 73856093) ^ (int(br.position.y * 7.0) * 19349663)
			if beach:
				_beach(inner, rng)
			elif poi != "":
				_poi_block(poi, inner, rng)
			else:
				_houses(inner, rng, _danger(inner.get_center()))


func _poi_at(r: Rect2) -> String:
	for p: Dictionary in data.get("pois", []):
		var at: Array = p["at"]
		if r.has_point(Vector2(float(at[0]), float(at[1]))):
			return str(p["id"])
	return ""


func _poi_kind(id: String) -> String:
	for p: Dictionary in data.get("pois", []):
		if str(p["id"]) == id:
			return str(p["kind"])
	return ""


func _poi_name(id: String) -> String:
	for p: Dictionary in data.get("pois", []):
		if str(p["id"]) == id:
			return str(p.get("name", id))
	return id


## 0 no centro (Vila do Trapiche) → 1 na borda do bairro.
func _danger(p: Vector2) -> float:
	var half := bounds.size.x * 0.5
	return clampf(maxf(absf(p.x), absf(p.y)) / half, 0.0, 1.0)


func _pick_color(key: String, rng: RandomNumberGenerator) -> Color:
	var pal: Array = data.get(key, ["#e8c36a"])
	return Color(str(pal[rng.randi_range(0, pal.size() - 1)]))


## Casario em volta do quarteirão: fileiras norte e sul inteiras, laterais entre elas; miolo de quintais.
func _houses(inner: Rect2, rng: RandomNumberGenerator, danger: float) -> void:
	var dmin := 8.0
	var dmax := 12.0
	var d_top := rng.randf_range(dmin, dmax)
	var d_bot := rng.randf_range(dmin, dmax)
	if inner.size.y < d_top + d_bot + 4.0:
		d_top = maxf(5.0, inner.size.y * 0.5 - 1.0)
		d_bot = d_top
	_row(inner.position.x, inner.end.x, inner.position.y, d_top, Vector2(0, -1), rng, danger)
	_row(inner.position.x, inner.end.x, inner.end.y - d_bot, d_bot, Vector2(0, 1), rng, danger)
	var zy0 := inner.position.y + d_top + 1.0
	var zy1 := inner.end.y - d_bot - 1.0
	if zy1 - zy0 > 7.0:
		var dl := rng.randf_range(dmin, dmax)
		var dr := rng.randf_range(dmin, dmax)
		_col(zy0, zy1, inner.position.x, dl, Vector2(-1, 0), rng, danger)
		_col(zy0, zy1, inner.end.x - dr, dr, Vector2(1, 0), rng, danger)
		# quintais: árvores e mato no miolo
		var yard := Rect2(inner.position.x + dl + 1.5, zy0 + 0.5, inner.size.x - dl - dr - 3.0, zy1 - zy0 - 1.0)
		if yard.size.x > 3.0 and yard.size.y > 3.0:
			for i in rng.randi_range(2, 5):
				_prop("arvore", Vector2(rng.randf_range(yard.position.x, yard.end.x), rng.randf_range(yard.position.y, yard.end.y)), rng.randf() * TAU)
	# carros largados na rua em frente
	if rng.randf() < 0.6:
		var side := inner.position.y - 4.6
		_prop("carro", Vector2(rng.randf_range(inner.position.x + 4.0, inner.end.x - 4.0), side), rng.randf_range(-0.25, 0.25) + PI * 0.5 * float(rng.randi_range(0, 1)) * 0.2)
	if rng.randf() < 0.5:
		_prop("coqueiro", Vector2(inner.position.x - 1.2, inner.position.y - 1.2), 0.0)


## Fileira de lotes ao longo de x (frente para `front`).
func _row(x0: float, x1: float, z: float, depth: float, front: Vector2, rng: RandomNumberGenerator, danger: float) -> void:
	var x := x0
	while x1 - x > 5.0:
		var w := minf(rng.randf_range(6.5, 13.0), x1 - x)
		if x1 - (x + w) < 5.0:
			w = x1 - x
		_lot(Rect2(x, z, w, depth), front, rng, danger)
		x += w + (rng.randf_range(0.0, 1.4) if rng.randf() < 0.35 else 0.0)


## Fileira de lotes ao longo de z.
func _col(z0: float, z1: float, x: float, depth: float, front: Vector2, rng: RandomNumberGenerator, danger: float) -> void:
	var z := z0
	while z1 - z > 5.0:
		var w := minf(rng.randf_range(6.5, 12.0), z1 - z)
		if z1 - (z + w) < 5.0:
			w = z1 - z
		_lot(Rect2(x, z, depth, w), front, rng, danger)
		z += w + (rng.randf_range(0.0, 1.2) if rng.randf() < 0.35 else 0.0)


func _lot(r: Rect2, front: Vector2, rng: RandomNumberGenerator, danger: float, style: String = "") -> void:
	if r.grow(1.0).intersects(core) or not bounds.encloses(r):
		return
	if style == "":
		var roll := rng.randf()
		if roll < 0.08 + danger * 0.12:
			style = "ruina"
		elif roll < 0.42:
			style = "sobrado"
		else:
			style = "casario"
	var floors := 2 if style == "sobrado" else 1
	var h := 3.6 * floors + (0.0 if style != "ruina" else -rng.randf_range(0.8, 2.0))
	var b := {
		"id": "pr_%d_%d" % [int(r.position.x * 10.0), int(r.position.y * 10.0)],
		"rect": r, "h": h, "floors": floors, "style": style, "front": front,
		"wall": _pick_color("palette_walls", rng), "wood": _pick_color("palette_wood", rng),
		"roof": "platibanda" if rng.randf() < 0.45 else "telhado",
		"roofless": style == "ruina" or rng.randf() < 0.06 + danger * 0.08,
		"seed": rng.randi(),
	}
	buildings.append(b)


func _prop(kind: String, p: Vector2, rot: float) -> void:
	if core.grow(0.5).has_point(p) or not bounds.has_point(p):
		return
	props.append({"kind": kind, "pos": Vector3(p.x, 0.0, p.y), "rot": rot})


func _poi_block(id: String, inner: Rect2, rng: RandomNumberGenerator) -> void:
	var kind := _poi_kind(id)
	pois.append({"id": id, "kind": kind, "name": _poi_name(id), "rect": inner})
	var c := inner.get_center()
	match kind:
		"praca", "campo":
			if kind == "praca":
				_prop("coreto", c, 0.0)
			else:
				_prop("traves", Vector2(c.x - inner.size.x * 0.32, c.y), 0.0)
				_prop("traves", Vector2(c.x + inner.size.x * 0.32, c.y), PI)
			for i in 14:
				var a := TAU * i / 14.0
				var p := c + Vector2(cos(a) * inner.size.x * 0.42, sin(a) * inner.size.y * 0.42)
				_prop("arvore" if i % 2 == 0 else "coqueiro", p, rng.randf() * TAU)
			for i in 6:
				_prop("banco", c + Vector2(cos(TAU * i / 6.0), sin(TAU * i / 6.0)) * 9.0, TAU * i / 6.0)
		"igreja":
			var w := 18.0
			var d := 30.0
			var r := Rect2(c.x - w * 0.5, inner.position.y + 4.0, w, d)
			buildings.append({"id": id, "rect": r, "h": 11.0, "floors": 2, "style": "igreja", "front": Vector2(0, -1),
				"wall": Color("#f1ead6"), "wood": Color("#6b3a24"), "roof": "telhado", "roofless": false, "seed": 7, "name": _poi_name(id)})
			_houses_partial(inner, rng, r)
		"posto":
			_prop("cobertura_posto", Vector2(c.x, c.y - 4.0), 0.0)
			_prop("bomba", Vector2(c.x - 3.0, c.y - 4.0), 0.0)
			_prop("bomba", Vector2(c.x + 3.0, c.y - 4.0), 0.0)
			_lot(Rect2(c.x - 6.0, inner.end.y - 10.0, 12.0, 9.0), Vector2(0, -1), rng, 0.0, "casario")
			_prop("carro", Vector2(c.x + 7.0, c.y), 0.3)
		"escola":
			_lot(Rect2(inner.position.x + 2.0, inner.position.y + 1.0, inner.size.x - 4.0, 12.0), Vector2(0, -1), rng, 0.0, "sobrado")
			_prop("traves", Vector2(c.x, c.y + 10.0), 0.0)
		"acampamento":
			for i in 5:
				var a := TAU * i / 5.0
				_prop("barraca", c + Vector2(cos(a), sin(a)) * 8.0, a)
			_prop("fogueira", c, 0.0)
			_prop("barricada", Vector2(c.x, inner.position.y + 1.5), 0.0)
			_prop("barricada", Vector2(c.x, inner.end.y - 1.5), 0.0)
			_prop("carro", Vector2(c.x + 12.0, c.y + 6.0), 1.2)
		"galpao":
			_lot(Rect2(inner.position.x + 2.0, inner.position.y + 2.0, inner.size.x * 0.45, inner.size.y - 4.0), Vector2(0, -1), rng, 0.6, "galpao")
			_lot(Rect2(c.x + 2.0, inner.position.y + 2.0, inner.size.x * 0.45, inner.size.y - 4.0), Vector2(0, -1), rng, 0.6, "galpao")
		_:
			_houses(inner, rng, 0.5)


## Igreja ocupa o centro: casario só nas laterais livres.
func _houses_partial(inner: Rect2, rng: RandomNumberGenerator, keep: Rect2) -> void:
	_col(inner.position.y, inner.end.y, inner.position.x, 9.0, Vector2(-1, 0), rng, 0.3)
	_col(inner.position.y, inner.end.y, inner.end.x - 9.0, 9.0, Vector2(1, 0), rng, 0.3)
	for i in 6:
		_prop("arvore", Vector2(keep.position.x - 4.0, keep.position.y + i * 5.0), 0.0)


func _beach(inner: Rect2, rng: RandomNumberGenerator) -> void:
	for i in int(inner.size.x / 14.0):
		_prop("coqueiro", Vector2(inner.position.x + 5.0 + i * 14.0 + rng.randf_range(-3, 3), inner.position.y + rng.randf_range(2.0, 9.0)), rng.randf() * TAU)
	for i in int(inner.size.x / 60.0):
		_prop("barco", Vector2(inner.position.x + 20.0 + i * 60.0 + rng.randf_range(-8, 8), inner.position.y + rng.randf_range(14.0, 24.0)), rng.randf_range(-0.6, 0.6))


# ------------------------------------------------------------------ setores

func sector_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / sector_size + 0.5), floori(p.z / sector_size + 0.5))


func sector_rect(s: Vector2i) -> Rect2:
	return Rect2((s.x - 0.5) * sector_size, (s.y - 0.5) * sector_size, sector_size, sector_size)


func in_bairro(s: Vector2i) -> bool:
	return absi(s.x) <= sector_radius and absi(s.y) <= sector_radius


func _index() -> void:
	_by_sector.clear()
	for b: Dictionary in buildings:
		var s := sector_of(_v3((b["rect"] as Rect2).get_center()))
		_bucket(s)["buildings"].append(b)
	for p: Dictionary in props:
		var s := sector_of(p["pos"] as Vector3)
		_bucket(s)["props"].append(p)


func _bucket(s: Vector2i) -> Dictionary:
	if not _by_sector.has(s):
		_by_sector[s] = {"buildings": [], "props": []}
	return _by_sector[s]


static func _v3(v: Vector2) -> Vector3:
	return Vector3(v.x, 0.0, v.y)


func buildings_in(s: Vector2i) -> Array:
	return _by_sector.get(s, {}).get("buildings", [])


func props_in(s: Vector2i) -> Array:
	return _by_sector.get(s, {}).get("props", [])


## Peças de chão (já recortadas pelo setor): [{rect, kind: asfalto|calcada|chao|areia|praca}]
func ground_in(s: Vector2i) -> Array:
	var sr := sector_rect(s)
	var out: Array = []
	for st: Dictionary in streets:
		var r := (st["rect"] as Rect2).intersection(sr)
		if r.size.x > 0.01 and r.size.y > 0.01:
			out.append({"rect": r, "kind": "asfalto", "ew": bool(st["ew"])})
	for sw: Dictionary in sidewalks:
		var r := (sw["rect"] as Rect2).intersection(sr)
		if r.size.x > 0.01 and r.size.y > 0.01:
			out.append({"rect": r, "kind": "calcada"})
	for l: Dictionary in lots:
		var r := (l["rect"] as Rect2).intersection(sr)
		if r.size.x > 0.01 and r.size.y > 0.01:
			out.append({"rect": r, "kind": "areia" if bool(l["sand"]) else ("praca" if bool(l["plaza"]) else "chao")})
	return out


## Inimigos do setor (determinístico): grupos (hordas) em ruas/calçadas; mais e piores longe do centro.
func enemies_in(s: Vector2i) -> Array:
	if s == Vector2i.ZERO or not in_bairro(s):
		return []
	var cfg: Dictionary = data.get("enemies", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = int(data.get("seed", 1931)) * 31 + s.x * 7919 + s.y * 104729
	var sr := sector_rect(s)
	var danger := _danger(sr.get_center())
	var far := danger > 0.5
	var gr: Array = cfg.get("groups_far" if far else "groups_near", [1, 2])
	var gs: Array = cfg.get("group_size", [2, 4])
	var types: Dictionary = cfg.get("types_far" if far else "types_near", {"silente": 1})
	var spots: Array = []
	for g: Dictionary in ground_in(s):
		if str(g["kind"]) in ["asfalto", "calcada", "praca"]:
			var r: Rect2 = g["rect"]
			if r.size.x >= 2.0 and r.size.y >= 2.0:
				spots.append(r)
	if spots.is_empty():
		return []
	var out: Array = []
	# acampamento: saqueadores guardando o lugar
	for p: Dictionary in pois:
		if str(p["kind"]) == "acampamento" and sr.has_point((p["rect"] as Rect2).get_center()):
			var c: Vector2 = (p["rect"] as Rect2).get_center()
			for i in 4:
				var a := TAU * i / 4.0
				out.append({"id": "%s_%d" % [p["id"], i], "type": "saqueador", "pos": Vector3(c.x + cos(a) * 5.0, 0.3, c.y + sin(a) * 5.0),
					"patrol": [Vector3(c.x + cos(a) * 5.0, 0, c.y + sin(a) * 5.0), Vector3(c.x + cos(a + 1.2) * 9.0, 0, c.y + sin(a + 1.2) * 9.0)]})
	for gi in rng.randi_range(int(gr[0]), int(gr[1])):
		var r: Rect2 = spots[rng.randi_range(0, spots.size() - 1)]
		var c := Vector2(rng.randf_range(r.position.x + 0.8, r.end.x - 0.8), rng.randf_range(r.position.y + 0.8, r.end.y - 0.8))
		var tp := _weighted(types, rng)
		var n := rng.randi_range(int(gs[0]), int(gs[1]))
		if tp in ["brutamontes", "drone"]:
			n = 1
		for k in n:
			var off := Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5))
			var t2 := tp if k == 0 else (tp if tp in ["silente", "corredor", "saqueador"] else "silente")
			var y := 2.6 if t2 == "drone" else 0.3
			var pos := Vector3(c.x + off.x, y, c.y + off.y)
			var patrol: Array = []
			if k == 0:
				var r2: Rect2 = spots[rng.randi_range(0, spots.size() - 1)]
				patrol = [Vector3(pos.x, 0, pos.z), Vector3(r2.get_center().x, 0, r2.get_center().y)]
			out.append({"id": "s%d_%d_g%d_%d" % [s.x, s.y, gi, k], "type": t2, "pos": pos, "patrol": patrol})
	return out


static func _weighted(w: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k: String in w:
		total += float(w[k])
	var r := rng.randf() * total
	for k: String in w:
		r -= float(w[k])
		if r <= 0.0:
			return k
	return str(w.keys()[0])


## Feições do minimapa perto de `p` (ruas, calçadas, prédios), no formato de GameHUD.map_features.
func map_features_near(p: Vector3, radius: float) -> Array:
	var area := Rect2(p.x - radius, p.z - radius, radius * 2.0, radius * 2.0)
	var out: Array = []
	for l: Dictionary in lots:
		if (l["rect"] as Rect2).intersects(area):
			out.append({"rect": l["rect"], "color": Color(0.86, 0.8, 0.6) if bool(l["sand"]) else Color(0.36, 0.42, 0.26)})
	for sw: Dictionary in sidewalks:
		if (sw["rect"] as Rect2).intersects(area):
			out.append({"rect": sw["rect"], "color": Color(0.62, 0.58, 0.5)})
	for st: Dictionary in streets:
		if (st["rect"] as Rect2).intersects(area):
			out.append({"rect": st["rect"], "color": Color(0.25, 0.25, 0.26)})
	for b: Dictionary in buildings:
		if (b["rect"] as Rect2).intersects(area):
			out.append({"rect": b["rect"], "color": Color(0.78, 0.47, 0.32) if str(b["style"]) != "ruina" else Color(0.5, 0.42, 0.36)})
	return out


## Nome da rua mais próxima (para a placa do HUD/minimapa).
func street_name_at(p: Vector3) -> String:
	var best := ""
	var bd := INF
	for st: Dictionary in streets:
		var r: Rect2 = st["rect"]
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.z, r.position.y, r.end.y))
		var d := q.distance_to(Vector2(p.x, p.z))
		if d < bd:
			bd = d
			best = str(st["name"])
	return best if bd < 14.0 else ""


func poi_at(p: Vector3) -> Dictionary:
	for q: Dictionary in pois:
		if (q["rect"] as Rect2).grow(3.0).has_point(Vector2(p.x, p.z)):
			return q
	return {}


# ------------------------------------------------------------------ geometria

## r − hole: até 4 retângulos sem sobreposição.
static func rect_subtract(r: Rect2, hole: Rect2) -> Array:
	if not r.intersects(hole):
		return [r]
	var i := r.intersection(hole)
	var out: Array = []
	if i.position.y > r.position.y:
		out.append(Rect2(r.position.x, r.position.y, r.size.x, i.position.y - r.position.y))
	if i.end.y < r.end.y:
		out.append(Rect2(r.position.x, i.end.y, r.size.x, r.end.y - i.end.y))
	if i.position.x > r.position.x:
		out.append(Rect2(r.position.x, i.position.y, i.position.x - r.position.x, i.size.y))
	if i.end.x < r.end.x:
		out.append(Rect2(i.end.x, i.position.y, r.end.x - i.end.x, i.size.y))
	return out.filter(func(q: Rect2) -> bool: return q.size.x > 0.01 and q.size.y > 0.01)
