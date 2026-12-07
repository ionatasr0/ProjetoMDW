extends SceneTree
## MDW — Caio v2 (original, por script): corpo humano suave sobre o MESMO esqueleto e animações do caio.glb.
## Formas por seções (tronco, membros afinando, mãos com polegar), rosto (olhos, sobrancelhas, nariz, boca,
## orelhas), cabelo cacheado curto, faixa preta fina, moletom escuro aberto sobre camiseta bege, mochila ocre,
## jeans e tênis. Pesos suaves nas juntas (cotovelo, joelho, ombro, quadril) para dobrar sem rasgar.
## Uso: timeout 120 godot --headless --path . --script res://tools/godot/build_caio.gd
## Lê tools/godot/base/caio_base.glb (v1 do Blender) e grava assets/models/personagens/caio.glb.

const SRC := "res://tools/godot/base/caio_base.glb"   ## Caio v1 do Blender: esqueleto + animações
const OUT := "res://assets/models/personagens/caio.glb"

var SKIN := Color(0.7, 0.48, 0.34)
var SKIN_D := Color(0.6, 0.4, 0.28)
var HAIR := Color(0.12, 0.085, 0.065)
var BAND := Color(0.06, 0.06, 0.07)
var HOODIE := Color(0.25, 0.21, 0.19)       ## moletom marrom-carvão (ficha)
var HOODIE_D := Color(0.19, 0.16, 0.14)
var SHIRT := Color(0.72, 0.58, 0.42)
var JEANS := Color(0.42, 0.37, 0.25)        ## calça cargo cáqui-oliva
var JEANS_D := Color(0.34, 0.3, 0.2)
var SHOE := Color(0.38, 0.22, 0.12)          ## bota de couro marrom
var SOLE := Color(0.17, 0.13, 0.1)
var PACK := Color(0.74, 0.52, 0.26)
var PACK_D := Color(0.55, 0.38, 0.18)
var EYE_W := Color(0.93, 0.91, 0.87)
var IRIS := Color(0.2, 0.12, 0.07)
var LIPS := Color(0.48, 0.28, 0.22)
var OUT_PATH := OUT
var backpack := true
var band := true
var hair_n := 150
var hood_open := true
var kind := "caio"     ## caio | silente | corredor | brutamontes | saqueador (detalhes extras + desgaste)

## Variantes (inimigos e NPCs) sobre o mesmo corpo/esqueleto: --variant=silente|saqueador
func _variant(v: String) -> void:
	match v:
		"silente":   # infectado pela Síndrome do Silêncio: pele acinzentada, roupa rasgada e suja
			SKIN = Color(0.5, 0.55, 0.5)
			SKIN_D = Color(0.4, 0.45, 0.41)
			HAIR = Color(0.16, 0.15, 0.13)
			HOODIE = Color(0.36, 0.35, 0.31)
			HOODIE_D = Color(0.27, 0.26, 0.23)
			SHIRT = Color(0.4, 0.38, 0.33)
			JEANS = Color(0.3, 0.27, 0.23)
			JEANS_D = Color(0.24, 0.21, 0.18)
			SHOE = Color(0.2, 0.19, 0.18)
			SOLE = Color(0.3, 0.29, 0.27)
			EYE_W = Color(0.62, 0.86, 0.82)
			IRIS = Color(0.75, 0.95, 0.92)
			LIPS = Color(0.33, 0.33, 0.31)
			backpack = false
			band = false
			hair_n = 35
			kind = "silente"
			OUT_PATH = "res://assets/models/inimigos/silente.glb"
		"corredor":   # estágio inicial: ainda parece gente, camisa vermelha rasgada, pele pálida
			SKIN = Color(0.62, 0.58, 0.52)
			SKIN_D = Color(0.52, 0.48, 0.43)
			HAIR = Color(0.25, 0.18, 0.12)
			HOODIE = Color(0.62, 0.2, 0.16)
			HOODIE_D = Color(0.48, 0.15, 0.12)
			SHIRT = Color(0.7, 0.66, 0.58)
			JEANS = Color(0.36, 0.38, 0.42)
			JEANS_D = Color(0.28, 0.3, 0.33)
			EYE_W = Color(0.75, 0.88, 0.84)
			IRIS = Color(0.6, 0.9, 0.85)
			backpack = false
			band = false
			hair_n = 55
			kind = "corredor"
			OUT_PATH = "res://assets/models/inimigos/corredor.glb"
		"brutamontes":   # estágio avançado: crostas minerais na frente do corpo, pele cinza-azulada
			SKIN = Color(0.42, 0.45, 0.44)
			SKIN_D = Color(0.33, 0.36, 0.35)
			HAIR = Color(0.1, 0.1, 0.1)
			HOODIE = Color(0.3, 0.27, 0.22)
			HOODIE_D = Color(0.22, 0.2, 0.17)
			SHIRT = Color(0.33, 0.3, 0.26)
			JEANS = Color(0.24, 0.22, 0.2)
			JEANS_D = Color(0.18, 0.17, 0.15)
			SHOE = Color(0.16, 0.15, 0.14)
			SOLE = Color(0.22, 0.21, 0.2)
			EYE_W = Color(0.8, 0.7, 0.45)
			IRIS = Color(0.95, 0.8, 0.4)
			backpack = false
			band = false
			hair_n = 10
			kind = "brutamontes"
			OUT_PATH = "res://assets/models/inimigos/brutamontes.glb"
		"saqueador":   # sobrevivente hostil: bandana vermelha, jaqueta verde-oliva
			SKIN = Color(0.62, 0.43, 0.3)
			SKIN_D = Color(0.52, 0.35, 0.25)
			BAND = Color(0.62, 0.12, 0.1)
			HOODIE = Color(0.3, 0.33, 0.2)
			HOODIE_D = Color(0.22, 0.24, 0.15)
			SHIRT = Color(0.2, 0.2, 0.2)
			JEANS = Color(0.17, 0.17, 0.19)
			JEANS_D = Color(0.12, 0.12, 0.14)
			PACK = Color(0.28, 0.24, 0.18)
			PACK_D = Color(0.2, 0.17, 0.13)
			SHOE = Color(0.18, 0.14, 0.1)
			SOLE = Color(0.12, 0.11, 0.1)
			hair_n = 60
			kind = "saqueador"
			OUT_PATH = "res://assets/models/inimigos/saqueador.glb"


var V := PackedVector3Array()
var N := PackedVector3Array()
var C := PackedColorArray()
var B := PackedInt32Array()
var W := PackedFloat32Array()
var I := PackedInt32Array()
var bone := {}
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.seed = 7
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--variant="):
			_variant(a.substr(10))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models/inimigos"))
	var sc: Node = (load(SRC) as PackedScene).instantiate()
	root.add_child(sc)
	var sk: Skeleton3D = sc.find_children("*", "Skeleton3D", true, false)[0]
	var mi: MeshInstance3D = sc.find_children("*", "MeshInstance3D", true, false)[0]
	for i in sk.get_bone_count():
		bone[sk.get_bone_name(i)] = i
	_build()
	_extras()
	_weathering()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_BONES] = B
	arr[Mesh.ARRAY_WEIGHTS] = W
	arr[Mesh.ARRAY_INDEX] = I
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.resource_name = "caio_v2"
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mesh.surface_set_material(0, mat)
	mesh.resource_name = "Caio"
	var skin := Skin.new()
	for i in sk.get_bone_count():
		skin.add_named_bind(sk.get_bone_name(i), sk.get_bone_global_rest(i).affine_inverse())
	mi.mesh = mesh
	mi.skin = skin
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(sc, state)
	if err == OK:
		err = doc.write_to_filesystem(state, ProjectSettings.globalize_path(OUT_PATH))
	print(OUT_PATH, ": ", error_string(err), " — ", V.size(), " vértices, ", I.size() / 3, " triângulos")
	sc.free()
	quit(0 if err == OK else 1)


# ------------------------------------------------------------------ primitivas

func _w1(b: String) -> Array:
	return [[bone[b]], [1.0]]


func _w2(b1: String, b2: String, t: float) -> Array:
	return [[bone[b1], bone[b2]], [1.0 - t, t]]


func _vert(p: Vector3, n: Vector3, c: Color, w: Array) -> int:
	V.append(p)
	N.append(n.normalized())
	C.append(c)
	var bs: Array = w[0]
	var ws: Array = w[1]
	for k in 4:
		B.append(int(bs[k]) if k < bs.size() else 0)
		W.append(float(ws[k]) if k < ws.size() else 0.0)
	return V.size() - 1


## Elipsoide (opcionalmente com "queixo": metade de baixo afinada e puxada para frente).
func ellipsoid(c: Vector3, r: Vector3, col: Color, w: Array, seg: int = 12, rings: int = 8, colf: Callable = Callable()) -> void:
	var base := V.size()
	for j in rings + 1:
		var phi := PI * j / rings
		for i in seg + 1:
			var th := TAU * i / seg
			var d := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var p := c + d * r
			var n := Vector3(d.x / r.x, d.y / r.y, d.z / r.z)
			var cc := col
			if colf.is_valid():
				cc = colf.call(d, col)
			_vert(p, n, cc, w)
	for j in rings:
		for i in seg:
			var a := base + j * (seg + 1) + i
			var b := a + seg + 1
			I.append_array([a, b, a + 1, a + 1, b, b + 1])


## Tubo por seções: cada seção = [centro, rx, rz, cor, pesos]. Seções perpendiculares ao trecho.
func loft(secs: Array, seg: int = 14, cap_start: bool = true, cap_end: bool = true, colf: Callable = Callable()) -> void:
	var base := V.size()
	var n := secs.size()
	for s in n:
		var c: Vector3 = secs[s][0]
		var dir: Vector3
		if s == 0:
			dir = (secs[1][0] as Vector3) - c
		elif s == n - 1:
			dir = c - (secs[s - 1][0] as Vector3)
		else:
			dir = (secs[s + 1][0] as Vector3) - (secs[s - 1][0] as Vector3)
		dir = dir.normalized()
		var ref := Vector3(0, 0, 1) if absf(dir.z) < 0.9 else Vector3(1, 0, 0)
		var ax := ref.cross(dir).normalized()    # "x" da seção
		var az := dir.cross(ax).normalized()      # "z" da seção (frente)
		if absf(dir.y) > 0.7:                      # trechos verticais: x = lado, z = frente
			ax = Vector3(1, 0, 0)
			az = Vector3(0, 0, 1)
		for i in seg + 1:
			var th := TAU * i / seg
			var o := ax * cos(th) * float(secs[s][1]) + az * sin(th) * float(secs[s][2])
			var nn := ax * cos(th) / float(secs[s][1]) + az * sin(th) / float(secs[s][2])
			var col: Color = secs[s][3]
			if colf.is_valid():
				col = colf.call(c + o, col)
			_vert(c + o, nn, col, secs[s][4])
	for s in n - 1:
		for i in seg:
			var a := base + s * (seg + 1) + i
			var b := a + seg + 1
			I.append_array([a, a + 1, b, a + 1, b + 1, b])
	for e: Array in [[cap_start, 0, -1.0], [cap_end, n - 1, 1.0]]:
		if not e[0]:
			continue
		var s: int = e[1]
		var c: Vector3 = secs[s][0]
		var other: Vector3 = secs[1 if s == 0 else n - 2][0]
		var cn := (c - other).normalized()
		var ci := _vert(c, cn, secs[s][3], secs[s][4])
		for i in seg:
			var a := base + s * (seg + 1) + i
			if s == 0:
				I.append_array([ci, a, a + 1])
			else:
				I.append_array([ci, a + 1, a])


func sec(p: Vector3, rx: float, rz: float, col: Color, w: Array) -> Array:
	return [p, rx, rz, col, w]


# ------------------------------------------------------------------ Caio

func _build() -> void:
	# --- tronco: moletom escuro aberto na frente mostrando a camiseta bege
	var open_front := func(p: Vector3, col: Color) -> Color:
		if p.z > 0.06 and absf(p.x) < 0.045 + (p.y - 1.1) * 0.07 and p.y > 1.1 and p.y < 1.5:
			return SHIRT
		if p.y < 1.0:
			return JEANS  # cós da calça
		return col
	loft([
		sec(Vector3(0, 0.84, 0.0), 0.15, 0.1, JEANS, _w1("hips")),
		sec(Vector3(0, 0.93, 0.0), 0.165, 0.11, JEANS, _w1("hips")),
		sec(Vector3(0, 0.99, 0.0), 0.157, 0.106, HOODIE_D, _w2("hips", "spine", 0.2)),
		sec(Vector3(0, 1.02, 0.0), 0.155, 0.105, HOODIE, _w2("hips", "spine", 0.3)),
		sec(Vector3(0, 1.09, 0.003), 0.151, 0.105, HOODIE, _w2("hips", "spine", 0.7)),
		sec(Vector3(0, 1.12, 0.005), 0.15, 0.105, HOODIE, _w2("hips", "spine", 0.8)),
		sec(Vector3(0, 1.18, 0.008), 0.156, 0.11, HOODIE, _w2("spine", "chest", 0.15)),
		sec(Vector3(0, 1.24, 0.01), 0.165, 0.115, HOODIE, _w2("spine", "chest", 0.4)),
		sec(Vector3(0, 1.3, 0.01), 0.176, 0.118, HOODIE, _w2("spine", "chest", 0.8)),
		sec(Vector3(0, 1.35, 0.01), 0.185, 0.12, HOODIE, _w1("chest")),
		sec(Vector3(0, 1.4, 0.005), 0.194, 0.117, HOODIE, _w1("chest")),
		sec(Vector3(0, 1.44, 0.0), 0.2, 0.11, HOODIE, _w1("chest")),
		sec(Vector3(0, 1.49, -0.005), 0.14, 0.09, HOODIE_D, _w2("chest", "neck", 0.2)),
		sec(Vector3(0, 1.535, -0.01), 0.078, 0.072, HOODIE_D, _w2("chest", "neck", 0.6)),
	], 28, true, false, open_front)
	# capuz caído nas costas
	ellipsoid(Vector3(0, 1.47, -0.1), Vector3(0.13, 0.065, 0.075), HOODIE_D, _w1("chest"), 12, 6)
	# --- pescoço e cabeça
	loft([sec(Vector3(0, 1.46, 0.0), 0.058, 0.055, SKIN_D, _w1("neck")),
		sec(Vector3(0, 1.64, 0.005), 0.052, 0.05, SKIN, _w2("neck", "head", 0.6))], 10, false, false)
	var face := func(d: Vector3, col: Color) -> Color:
		return col.darkened(0.08) if d.y < -0.55 else col
	_head(face)
	# --- braços (mangas do moletom) e mãos
	for side: float in [1.0, -1.0]:
		var L := "L" if side > 0 else "R"
		var sh := Vector3(0.205 * side, 1.45, 0.0)
		var el := Vector3(0.25 * side, 1.17, 0.0)
		var wr := Vector3(0.27 * side, 0.93, 0.02)
		loft([
			sec(sh + Vector3(-0.02 * side, 0.02, 0), 0.06, 0.06, HOODIE, _w2("chest", "upper_arm." + L, 0.5)),
			sec(sh.lerp(el, 0.35), 0.056, 0.055, HOODIE, _w1("upper_arm." + L)),
			sec(el + Vector3(0, 0.03, 0), 0.05, 0.05, HOODIE, _w2("upper_arm." + L, "forearm." + L, 0.35)),
			sec(el - Vector3(0, 0.04, 0), 0.049, 0.048, HOODIE, _w2("upper_arm." + L, "forearm." + L, 0.8)),
			sec(el.lerp(wr, 0.8), 0.045, 0.043, HOODIE, _w1("forearm." + L)),
			sec(wr + Vector3(0, 0.01, 0), 0.047, 0.045, HOODIE_D, _w1("forearm." + L)),
		], 12, false, true)
		var hw := _w1("forearm." + L)
		loft([sec(wr + Vector3(0, 0.0, 0), 0.03, 0.026, SKIN, hw), sec(wr + Vector3(0.0, -0.04, 0.0), 0.034, 0.024, SKIN, hw)], 10, false, false)
		ellipsoid(wr + Vector3(0.005 * side, -0.085, 0.005), Vector3(0.033, 0.055, 0.024), SKIN, hw, 10, 7)   # palma + dedos
		ellipsoid(wr + Vector3(-0.012 * side, -0.06, 0.028), Vector3(0.012, 0.03, 0.012), SKIN_D, hw, 8, 5)  # polegar
	# --- pernas (jeans) e tênis
	for side: float in [1.0, -1.0]:
		var L := "L" if side > 0 else "R"
		var hp := Vector3(0.095 * side, 0.94, 0.0)
		var kn := Vector3(0.11 * side, 0.52, 0.0)
		var an := Vector3(0.11 * side, 0.1, -0.02)
		loft([
			sec(hp + Vector3(0, 0.02, 0), 0.085, 0.09, JEANS, _w2("hips", "thigh." + L, 0.5)),
			sec(hp.lerp(kn, 0.3), 0.082, 0.085, JEANS, _w1("thigh." + L)),
			sec(hp.lerp(kn, 0.75), 0.066, 0.07, JEANS, _w1("thigh." + L)),
			sec(kn + Vector3(0, 0.03, 0), 0.062, 0.064, JEANS_D, _w2("thigh." + L, "shin." + L, 0.4)),
			sec(kn - Vector3(0, 0.05, -0.005), 0.058, 0.064, JEANS, _w2("thigh." + L, "shin." + L, 0.85)),
			sec(kn.lerp(an, 0.4) + Vector3(0, 0, -0.01), 0.057, 0.065, JEANS, _w1("shin." + L)),
			sec(an + Vector3(0, 0.12, 0), 0.05, 0.052, JEANS, _w1("shin." + L)),
			sec(an + Vector3(0, 0.03, 0), 0.054, 0.056, JEANS_D, _w2("shin." + L, "foot." + L, 0.3)),
		], 12, false, true)
		var fw := _w1("foot." + L)
		var shoe := func(p: Vector3, col: Color) -> Color:
			return SOLE if p.y < 0.035 else col
		loft([
			sec(Vector3(0.11 * side, 0.08, -0.075), 0.046, 0.04, SHOE, _w2("shin." + L, "foot." + L, 0.6)),
			sec(Vector3(0.11 * side, 0.1, -0.02), 0.052, 0.058, SHOE, fw),
			sec(Vector3(0.112 * side, 0.075, 0.06), 0.05, 0.048, SHOE, fw),
			sec(Vector3(0.114 * side, 0.045, 0.14), 0.042, 0.03, SHOE, fw),
			sec(Vector3(0.115 * side, 0.035, 0.175), 0.028, 0.018, SHOE, fw),
		], 12, true, true, shoe)
		ellipsoid(Vector3(0.112 * side, 0.02, 0.05), Vector3(0.052, 0.02, 0.13), SOLE, fw, 12, 5)
	# --- mochila ocre com alças
	if not backpack:
		return
	var pw := _w1("chest")
	loft([
		sec(Vector3(0, 1.08, -0.17), 0.125, 0.06, PACK_D, pw),
		sec(Vector3(0, 1.12, -0.18), 0.135, 0.07, PACK, pw),
		sec(Vector3(0, 1.32, -0.18), 0.135, 0.07, PACK, pw),
		sec(Vector3(0, 1.4, -0.165), 0.12, 0.06, PACK_D, pw),
	], 12, true, true)
	ellipsoid(Vector3(0, 1.36, -0.21), Vector3(0.12, 0.05, 0.045), PACK_D, pw, 10, 6)     # tampa
	ellipsoid(Vector3(0, 1.18, -0.245), Vector3(0.08, 0.06, 0.03), PACK_D, pw, 10, 6)     # bolso
	for side: float in [1.0, -1.0]:
		loft([
			sec(Vector3(0.1 * side, 1.38, -0.15), 0.022, 0.01, PACK_D, pw),
			sec(Vector3(0.11 * side, 1.47, -0.06), 0.022, 0.01, PACK_D, pw),
			sec(Vector3(0.11 * side, 1.46, 0.06), 0.022, 0.01, PACK_D, pw),
			sec(Vector3(0.12 * side, 1.3, 0.125), 0.02, 0.01, PACK_D, pw),
			sec(Vector3(0.13 * side, 1.16, 0.11), 0.02, 0.01, PACK_D, pw),
		], 6, true, true)


## Peças que diferenciam cada inimigo (mesmo esqueleto, formas a mais por cima).
func _extras() -> void:
	var cw := _w1("chest")
	var hw := _w1("head")
	var crust := Color(0.38, 0.42, 0.46)   ## carbonato cinza-azulado
	match kind:
		"caio":
			var thigh_l := _w1("thigh.L")
			var thigh_r := _w1("thigh.R")
			# bolsos cargo nas laterais das coxas (com aba)
			for side: float in [1.0, -1.0]:
				var tw := thigh_l if side > 0 else thigh_r
				ellipsoid(Vector3(0.158 * side, 0.7, 0.012), Vector3(0.022, 0.07, 0.055), JEANS_D, tw, 8, 6)
				ellipsoid(Vector3(0.162 * side, 0.765, 0.012), Vector3(0.024, 0.014, 0.058), JEANS_D.darkened(0.1), tw, 8, 4)
				# cano da bota e cadarço
				var L := "L" if side > 0 else "R"
				loft([sec(Vector3(0.11 * side, 0.06, -0.02), 0.058, 0.062, SHOE, _w1("foot." + L)), sec(Vector3(0.11 * side, 0.17, -0.015), 0.056, 0.06, SHOE.darkened(0.1), _w1("shin." + L))], 12, false, true)
				ellipsoid(Vector3(0.112 * side, 0.1, 0.05), Vector3(0.022, 0.012, 0.04), Color(0.55, 0.4, 0.25), _w1("foot." + L), 6, 4)
				# punho do moletom e cordão do capuz
				ellipsoid(Vector3(0.272 * side, 0.94, 0.02), Vector3(0.05, 0.028, 0.048), HOODIE_D, _w1("forearm." + L), 10, 5)
				loft([sec(Vector3(0.045 * side, 1.47, 0.105), 0.005, 0.005, Color(0.8, 0.74, 0.62), cw), sec(Vector3(0.05 * side, 1.33, 0.125), 0.005, 0.005, Color(0.8, 0.74, 0.62), cw)], 4, true, true)
				# bolsos do moletom (canguru dividido pelo zíper aberto)
				ellipsoid(Vector3(0.1 * side, 1.09, 0.1), Vector3(0.06, 0.04, 0.01), HOODIE.darkened(0.06), _w2("hips", "spine", 0.6), 8, 4)
				# zíper (fita metálica nas bordas da abertura)
				loft([sec(Vector3(0.05 * side, 1.0, 0.112), 0.006, 0.004, Color(0.6, 0.58, 0.52), _w2("hips", "spine", 0.5)), sec(Vector3(0.075 * side, 1.46, 0.1), 0.006, 0.004, Color(0.6, 0.58, 0.52), cw)], 4, true, true)
			# mochila: bolso lateral e fivelas
			if backpack:
				for side2: float in [1.0, -1.0]:
					ellipsoid(Vector3(0.14 * side2, 1.17, -0.18), Vector3(0.025, 0.06, 0.045), PACK_D, cw, 8, 5)
				ellipsoid(Vector3(0, 1.3, -0.255), Vector3(0.02, 0.03, 0.01), Color(0.25, 0.2, 0.14), cw, 6, 4)
		"silente":
			# agregados minerais pequenos no pescoço/ombro e cabelo ralo bagunçado
			for i in 7:
				var p := Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(1.38, 1.5), rng.randf_range(-0.06, 0.09))
				ellipsoid(p, Vector3(0.03, 0.022, 0.03) * rng.randf_range(0.7, 1.3), crust.darkened(rng.randf_range(0.0, 0.2)), cw, 7, 5)
			# rasgos do moletom: tiras penduradas na barra
			for i in 9:
				var a := rng.randf() * TAU
				var p2 := Vector3(cos(a) * 0.15, 0.9, sin(a) * 0.1)
				ellipsoid(p2, Vector3(0.025, 0.06, 0.012), HOODIE_D.darkened(0.1), _w1("hips"), 6, 4)
		"corredor":
			for i in 8:
				var a2 := rng.randf() * TAU
				ellipsoid(Vector3(cos(a2) * 0.155, 0.92, sin(a2) * 0.1), Vector3(0.03, 0.07, 0.012), HOODIE_D, _w1("hips"), 6, 4)
		"brutamontes":
			# crostas grandes na frente do tronco, nos ombros e nos antebraços
			for i in 16:
				var p3 := Vector3(rng.randf_range(-0.17, 0.17), rng.randf_range(1.05, 1.48), 0.1 + rng.randf_range(0.0, 0.03))
				var sz := Vector3(0.05, 0.045, 0.05) * rng.randf_range(0.7, 1.4)
				ellipsoid(p3, sz, crust.darkened(rng.randf_range(0.0, 0.25)), cw, 5, 3)          # facetado
				ellipsoid(p3 + Vector3(0, 0, sz.z * 0.6), sz * 0.45, crust.lightened(0.35), cw, 4, 2)  # ponta clara
			for side: float in [1.0, -1.0]:
				var L := "L" if side > 0 else "R"
				ellipsoid(Vector3(0.21 * side, 1.47, 0.0), Vector3(0.09, 0.07, 0.09), crust, _w2("chest", "upper_arm." + L, 0.5), 9, 6)
				ellipsoid(Vector3(0.26 * side, 1.05, 0.04), Vector3(0.06, 0.09, 0.06), crust.darkened(0.15), _w1("forearm." + L), 8, 6)
			ellipsoid(Vector3(0.0, 1.84, -0.02), Vector3(0.08, 0.05, 0.09), crust.darkened(0.1), hw, 8, 5)
		"saqueador":
			# colete tático com bolsos, cinto e coldre
			var vest := Color(0.2, 0.22, 0.16)
			loft([
				sec(Vector3(0, 1.02, 0.005), 0.168, 0.12, vest.darkened(0.15), _w2("hips", "spine", 0.3)),
				sec(Vector3(0, 1.2, 0.012), 0.172, 0.127, vest, _w2("spine", "chest", 0.2)),
				sec(Vector3(0, 1.38, 0.012), 0.198, 0.132, vest, _w1("chest")),
				sec(Vector3(0, 1.45, 0.0), 0.15, 0.115, vest.darkened(0.1), _w1("chest")),
			], 20, false, false)
			for i in 3:
				ellipsoid(Vector3(-0.1 + i * 0.1, 1.17, 0.13), Vector3(0.042, 0.05, 0.03), vest.lightened(0.12), _w2("spine", "chest", 0.3), 8, 5)
			ellipsoid(Vector3(0.1, 1.34, 0.13), Vector3(0.04, 0.035, 0.025), vest.lightened(0.12), cw, 8, 5)
			loft([sec(Vector3(0, 0.93, 0.0), 0.172, 0.118, Color(0.14, 0.12, 0.1), _w1("hips")), sec(Vector3(0, 0.97, 0.0), 0.172, 0.118, Color(0.14, 0.12, 0.1), _w1("hips"))], 20, false, false)
			ellipsoid(Vector3(0.19, 0.86, 0.02), Vector3(0.035, 0.08, 0.05), Color(0.12, 0.11, 0.1), _w1("thigh.L"), 8, 5)
			# pano cobrindo nariz e boca (mesma cor da bandana)
			ellipsoid(Vector3(0, 1.67, 0.075), Vector3(0.1, 0.06, 0.06), BAND.darkened(0.1), hw, 12, 6)
			# joelheiras
			for side: float in [1.0, -1.0]:
				var L := "L" if side > 0 else "R"
				ellipsoid(Vector3(0.11 * side, 0.53, 0.055), Vector3(0.055, 0.06, 0.03), Color(0.15, 0.15, 0.16), _w2("thigh." + L, "shin." + L, 0.5), 8, 5)
				# cano do coturno
				loft([sec(Vector3(0.11 * side, 0.07, -0.02), 0.058, 0.06, SHOE, _w1("foot." + L)), sec(Vector3(0.11 * side, 0.2, -0.015), 0.056, 0.058, SHOE, _w1("shin." + L))], 12, false, true)


## Desgaste: manchas de sujeira/sangue seco na roupa e veias escuras na pele dos infectados (vertex color).
func _weathering() -> void:
	if kind == "caio":
		return
	var infected := kind in ["silente", "corredor", "brutamontes"]
	for i in C.size():
		var p := V[i]
		var c := C[i]
		var is_skin := absf(c.r - SKIN.r) + absf(c.g - SKIN.g) + absf(c.b - SKIN.b) < 0.12
		var n := sin(p.x * 41.0 + p.y * 13.0) * sin(p.z * 37.0 - p.y * 29.0) + sin(p.y * 61.0 + p.x * 7.0) * 0.4
		if is_skin and infected:
			if n > 0.75:
				c = c.darkened(0.35).lerp(Color(0.25, 0.32, 0.36), 0.35)   # veias
		elif not is_skin:
			if n > 0.55:
				c = c.darkened(0.3)                                           # sujeira
			elif infected and n < -0.85 and p.y > 0.9:
				c = c.lerp(Color(0.35, 0.12, 0.1), 0.55)                       # sangue seco
		C[i] = c


func _head(face: Callable) -> void:
	var hw := _w1("head")
	var hc := Vector3(0, 1.74, 0.012)
	# crânio + rosto com maxilar mais estreito
	var base := V.size()
	ellipsoid(hc, Vector3(0.107, 0.132, 0.12), SKIN, hw, 16, 12, face)
	for k in range(base, V.size()):
		var p: Vector3 = V[k] - hc
		if p.y < 0.0:
			var t := clampf(-p.y / 0.125, 0.0, 1.0)
			p.x *= 1.0 - 0.28 * t
			p.y *= 1.12
			p.z = p.z * (1.0 - 0.15 * t) + (0.025 * t if p.z > 0.0 else 0.0)
		V[k] = hc + p
	# orelhas
	for s: float in [1.0, -1.0]:
		ellipsoid(hc + Vector3(0.098 * s, -0.005, -0.005), Vector3(0.016, 0.03, 0.022), SKIN_D, hw, 8, 6)
	# olhos
	for s: float in [1.0, -1.0]:
		var e := hc + Vector3(0.037 * s, 0.008, 0.096)
		ellipsoid(e, Vector3(0.02, 0.0135, 0.01), EYE_W, hw, 10, 6)
		ellipsoid(e + Vector3(0, -0.001, 0.007), Vector3(0.009, 0.01, 0.006), IRIS, hw, 8, 6)
		ellipsoid(hc + Vector3(0.039 * s, 0.031, 0.1), Vector3(0.026, 0.0065, 0.01), HAIR, hw, 8, 4)   # sobrancelha
	# nariz, boca, queixo
	ellipsoid(hc + Vector3(0, -0.018, 0.112), Vector3(0.016, 0.028, 0.02), SKIN_D, hw, 8, 6)
	ellipsoid(hc + Vector3(0, -0.06, 0.1), Vector3(0.024, 0.006, 0.01), LIPS, hw, 10, 4)
	# faixa preta fina na testa
	if band:
		loft([sec(hc + Vector3(0, 0.045, 0.002), 0.104, 0.116, BAND, hw), sec(hc + Vector3(0, 0.065, 0.0), 0.101, 0.113, BAND, hw)], 18, false, false)
	# cabelo cacheado curto: cachos sobre o topo, nuca e laterais (acima da faixa)
	for i in hair_n:
		var u := rng.randf()
		var v := rng.randf() * TAU
		var phi := acos(1.0 - u * 1.1)        # concentra no topo
		var d := Vector3(sin(phi) * cos(v), cos(phi), sin(phi) * sin(v))
		if d.y < 0.35 and d.z > -0.2:         # nada na testa/rosto
			continue
		if d.y < -0.1:
			continue
		var p := hc + Vector3(d.x * 0.105, d.y * 0.13 + 0.004, d.z * 0.117)
		var r := rng.randf_range(0.024, 0.036)
		var cc := HAIR.lightened(rng.randf_range(0.0, 0.08))
		ellipsoid(p, Vector3(r, r * 0.85, r), cc, hw, 7, 5)
