class_name ItemIcons
extends RefCounted
## Ícones vetoriais dos itens (desenhados em código, originais): cada item cai numa "forma" pelo id/categoria e é
## pintado com a cor do item + contorno escuro. Usado pela hotbar e pelo inventário. TEMPORÁRIO até haver ícones pintados.

const SHAPES := {
	"faca": "blade", "facao": "blade", "pistola": "pistol", "rifle_pressao": "rifle", "estilingue": "bow", "arco": "bow",
	"flecha": "arrow", "dardo": "arrow", "municao_pistola": "ammo", "pedra": "stone",
	"cano_metal": "stick", "remo": "stick", "lanca": "stick", "bastao_choque": "stick", "pe_de_cabra": "crowbar", "tabua": "plank", "madeira": "plank",
	"martelo": "hammer", "chave_inglesa": "wrench", "alicate": "wrench", "kit_reparo": "toolbox",
	"agua_garrafa": "bottle", "agua_limpa": "bottle", "agua_suja": "bottle", "garrafa_vazia": "bottle", "alcool": "bottle", "oleo": "bottle",
	"combustivel": "jerry", "biodiesel": "jerry", "enlatado": "can", "barra_cereal": "bar", "sopa": "can", "cafe": "can",
	"coco": "fruit", "caju": "fruit", "vegetais": "fruit", "sementes": "fruit", "planta_medicinal": "leaf", "peixe_cru": "fish", "peixe_assado": "fish",
	"kit_medico": "medkit", "bandagem": "bandage", "antisseptico": "bottle", "analgesico": "pill", "antibiotico": "pill", "comprimido_iodo": "pill",
	"soro_experimental": "syringe", "vacina_contrassinal": "syringe", "amostra_silente": "syringe",
	"bateria": "battery", "bateria_orion": "battery", "circuito": "chip", "chip_memoria": "chip", "capacitor": "chip",
	"modulo_scanner": "chip", "modulo_lanterna": "chip", "modulo_propulsor": "chip", "painel_solar": "chip",
	"engrenagem": "gear", "motor_pequeno": "gear", "vela_ignicao": "gear", "fio_cobre": "coil", "corda": "coil", "cabo_eletrico": "coil",
	"lampada": "bulb", "lanterna": "torch", "luminaria": "bulb", "isqueiro": "flame", "carvao": "stone", "pneu": "tire",
	"radio_portatil": "radio", "celular_quebrado": "radio", "multimetro": "radio", "ventilador_velho": "gear",
	"chave_galpao": "key", "cartao_acesso": "card", "mascara_simples": "mask", "mascara_filtro": "mask",
}
const OUTLINE := Color(0.08, 0.06, 0.05, 0.9)


static func shape_of(id: String) -> String:
	if SHAPES.has(id):
		return SHAPES[id]
	var cat := str(DB.item(id).get("category", ""))
	match cat:
		"vestimenta":
			return "shirt"
		"arma":
			return "stick"
		"consumivel":
			return "can"
		"medico":
			return "medkit"
		"componente":
			return "chip"
	return "crate"


## Desenha o ícone do item dentro de `r` no CanvasItem `ci` (chamar dentro de _draw()).
static func draw(ci: CanvasItem, id: String, r: Rect2) -> void:
	var col := Color.from_string(str(DB.item(id).get("color", "#b0a090")), Color(0.7, 0.65, 0.55))
	var s := minf(r.size.x, r.size.y)
	var o := r.position + (r.size - Vector2(s, s)) * 0.5
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	var poly := func(pts: Array, c: Color) -> void:
		var pv := PackedVector2Array()
		for p: Vector2 in pts:
			pv.append(o + p * s)
		ci.draw_colored_polygon(pv, c)
		pv.append(pv[0])
		ci.draw_polyline(pv, OUTLINE, maxf(1.5, s * 0.035), true)
	var box := func(x: float, y: float, w: float, h: float, c: Color) -> void:
		poly.call([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)], c)
	var circ := func(x: float, y: float, rad: float, c: Color) -> void:
		ci.draw_circle(P.call(x, y), rad * s + maxf(1.5, s * 0.035), OUTLINE)
		ci.draw_circle(P.call(x, y), rad * s, c)
	var metal := Color(0.75, 0.77, 0.8)
	var wood := Color(0.55, 0.38, 0.22)
	match shape_of(id):
		"blade":
			poly.call([Vector2(0.18, 0.82), Vector2(0.28, 0.72), Vector2(0.84, 0.14), Vector2(0.4, 0.68), Vector2(0.32, 0.78)], metal)
			poly.call([Vector2(0.1, 0.9), Vector2(0.16, 0.74), Vector2(0.34, 0.86), Vector2(0.2, 0.96)], wood)
		"pistol":
			box.call(0.14, 0.3, 0.72, 0.18, Color(0.25, 0.26, 0.28))
			poly.call([Vector2(0.5, 0.46), Vector2(0.74, 0.46), Vector2(0.66, 0.86), Vector2(0.46, 0.86)], Color(0.2, 0.2, 0.22))
		"rifle":
			poly.call([Vector2(0.06, 0.42), Vector2(0.94, 0.38), Vector2(0.94, 0.48), Vector2(0.3, 0.5)], Color(0.24, 0.25, 0.27))
			poly.call([Vector2(0.06, 0.42), Vector2(0.3, 0.5), Vector2(0.24, 0.72), Vector2(0.04, 0.66)], wood)
			box.call(0.48, 0.48, 0.08, 0.22, Color(0.2, 0.2, 0.22))
		"bow":
			ci.draw_arc(P.call(0.3, 0.5), s * 0.38, -1.2, 1.2, 16, OUTLINE, s * 0.11)
			ci.draw_arc(P.call(0.3, 0.5), s * 0.38, -1.2, 1.2, 16, wood, s * 0.07)
			ci.draw_line(P.call(0.44, 0.15), P.call(0.44, 0.85), Color(0.9, 0.88, 0.8), 1.5)
		"arrow":
			ci.draw_line(P.call(0.15, 0.85), P.call(0.8, 0.2), OUTLINE, s * 0.08)
			ci.draw_line(P.call(0.15, 0.85), P.call(0.8, 0.2), wood, s * 0.045)
			poly.call([Vector2(0.86, 0.14), Vector2(0.7, 0.2), Vector2(0.8, 0.3)], metal)
		"ammo":
			for i in 3:
				box.call(0.2 + i * 0.22, 0.35, 0.16, 0.45, Color(0.85, 0.65, 0.25))
				poly.call([Vector2(0.2 + i * 0.22, 0.35), Vector2(0.36 + i * 0.22, 0.35), Vector2(0.28 + i * 0.22, 0.18)], Color(0.7, 0.45, 0.25))
		"stick", "crowbar":
			ci.draw_line(P.call(0.18, 0.86), P.call(0.8, 0.16), OUTLINE, s * 0.15)
			ci.draw_line(P.call(0.18, 0.86), P.call(0.8, 0.16), col, s * 0.1)
			if shape_of(id) == "crowbar":
				ci.draw_line(P.call(0.8, 0.16), P.call(0.68, 0.08), col.darkened(0.2), s * 0.1)
		"plank":
			poly.call([Vector2(0.1, 0.62), Vector2(0.78, 0.2), Vector2(0.9, 0.38), Vector2(0.22, 0.8)], wood.lightened(0.15))
		"hammer":
			ci.draw_line(P.call(0.25, 0.88), P.call(0.6, 0.38), OUTLINE, s * 0.13)
			ci.draw_line(P.call(0.25, 0.88), P.call(0.6, 0.38), wood, s * 0.08)
			poly.call([Vector2(0.42, 0.2), Vector2(0.72, 0.42), Vector2(0.82, 0.3), Vector2(0.52, 0.08)], metal)
		"wrench":
			ci.draw_line(P.call(0.22, 0.82), P.call(0.68, 0.32), OUTLINE, s * 0.15)
			ci.draw_line(P.call(0.22, 0.82), P.call(0.68, 0.32), metal, s * 0.1)
			circ.call(0.74, 0.26, 0.14, metal)
			circ.call(0.8, 0.2, 0.06, Color(0.13, 0.1, 0.08))
		"toolbox", "medkit":
			var c2 := Color(0.82, 0.2, 0.16) if shape_of(id) == "medkit" else Color(0.75, 0.2, 0.15)
			box.call(0.12, 0.34, 0.76, 0.5, c2)
			box.call(0.36, 0.22, 0.28, 0.12, c2.darkened(0.3))
			if shape_of(id) == "medkit":
				box.call(0.45, 0.44, 0.1, 0.3, Color.WHITE)
				box.call(0.35, 0.54, 0.3, 0.1, Color.WHITE)
		"bottle":
			poly.call([Vector2(0.4, 0.1), Vector2(0.6, 0.1), Vector2(0.6, 0.26), Vector2(0.72, 0.38), Vector2(0.72, 0.9), Vector2(0.28, 0.9), Vector2(0.28, 0.38), Vector2(0.4, 0.26)], col)
			box.call(0.3, 0.5, 0.4, 0.2, col.lightened(0.35))
		"jerry":
			poly.call([Vector2(0.2, 0.25), Vector2(0.62, 0.25), Vector2(0.8, 0.4), Vector2(0.8, 0.9), Vector2(0.2, 0.9)], Color(0.8, 0.25, 0.15))
			box.call(0.64, 0.12, 0.1, 0.16, Color(0.3, 0.3, 0.3))
		"can":
			box.call(0.24, 0.24, 0.52, 0.62, metal)
			box.call(0.24, 0.4, 0.52, 0.3, col)
		"bar":
			poly.call([Vector2(0.1, 0.55), Vector2(0.75, 0.25), Vector2(0.9, 0.42), Vector2(0.25, 0.75)], col)
		"fruit":
			circ.call(0.5, 0.56, 0.3, col)
			ci.draw_line(P.call(0.5, 0.28), P.call(0.58, 0.12), wood, s * 0.06)
		"leaf":
			poly.call([Vector2(0.2, 0.85), Vector2(0.3, 0.4), Vector2(0.8, 0.15), Vector2(0.65, 0.62)], Color(0.35, 0.65, 0.3))
		"fish":
			poly.call([Vector2(0.1, 0.5), Vector2(0.3, 0.32), Vector2(0.66, 0.34), Vector2(0.8, 0.5), Vector2(0.66, 0.66), Vector2(0.3, 0.68)], col)
			poly.call([Vector2(0.78, 0.5), Vector2(0.95, 0.32), Vector2(0.95, 0.68)], col.darkened(0.2))
		"bandage":
			circ.call(0.5, 0.5, 0.34, Color(0.95, 0.92, 0.86))
			circ.call(0.5, 0.5, 0.12, Color(0.75, 0.7, 0.62))
		"pill":
			poly.call([Vector2(0.18, 0.6), Vector2(0.5, 0.28), Vector2(0.72, 0.5), Vector2(0.4, 0.82)], col)
			poly.call([Vector2(0.5, 0.28), Vector2(0.62, 0.18), Vector2(0.84, 0.4), Vector2(0.72, 0.5)], Color.WHITE)
		"syringe":
			poly.call([Vector2(0.18, 0.7), Vector2(0.6, 0.28), Vector2(0.74, 0.42), Vector2(0.32, 0.84)], Color(0.85, 0.9, 0.95))
			poly.call([Vector2(0.24, 0.7), Vector2(0.5, 0.44), Vector2(0.6, 0.54), Vector2(0.34, 0.8)], col)
			ci.draw_line(P.call(0.66, 0.34), P.call(0.86, 0.14), metal, s * 0.04)
		"battery":
			box.call(0.22, 0.24, 0.56, 0.64, Color(0.2, 0.42, 0.75))
			box.call(0.4, 0.14, 0.2, 0.1, metal)
			poly.call([Vector2(0.52, 0.34), Vector2(0.38, 0.58), Vector2(0.5, 0.58), Vector2(0.46, 0.78), Vector2(0.62, 0.5), Vector2(0.5, 0.5)], Color(1, 0.85, 0.25))
		"chip":
			box.call(0.22, 0.22, 0.56, 0.56, Color(0.18, 0.45, 0.3))
			box.call(0.38, 0.38, 0.24, 0.24, Color(0.15, 0.15, 0.16))
			for i in 4:
				ci.draw_line(P.call(0.3 + i * 0.13, 0.12), P.call(0.3 + i * 0.13, 0.22), Color(0.85, 0.75, 0.4), s * 0.04)
				ci.draw_line(P.call(0.3 + i * 0.13, 0.78), P.call(0.3 + i * 0.13, 0.88), Color(0.85, 0.75, 0.4), s * 0.04)
		"gear":
			for i in 8:
				var a := i * TAU / 8.0
				ci.draw_line(P.call(0.5, 0.5), P.call(0.5 + cos(a) * 0.4, 0.5 + sin(a) * 0.4), OUTLINE, s * 0.16)
				ci.draw_line(P.call(0.5, 0.5), P.call(0.5 + cos(a) * 0.38, 0.5 + sin(a) * 0.38), col, s * 0.11)
			circ.call(0.5, 0.5, 0.28, col)
			circ.call(0.5, 0.5, 0.1, Color(0.13, 0.1, 0.08))
		"coil":
			for i in 3:
				ci.draw_arc(P.call(0.5, 0.5), s * (0.16 + i * 0.1), 0, TAU, 20, col.darkened(i * 0.12), s * 0.06)
		"bulb", "torch":
			circ.call(0.5, 0.4, 0.26, Color(1.0, 0.88, 0.45))
			box.call(0.4, 0.62, 0.2, 0.2, metal)
		"flame":
			box.call(0.34, 0.5, 0.32, 0.38, col)
			poly.call([Vector2(0.5, 0.12), Vector2(0.64, 0.36), Vector2(0.5, 0.48), Vector2(0.36, 0.36)], Color(1, 0.6, 0.15))
		"stone":
			poly.call([Vector2(0.18, 0.7), Vector2(0.28, 0.36), Vector2(0.6, 0.26), Vector2(0.84, 0.5), Vector2(0.7, 0.8), Vector2(0.36, 0.84)], col)
		"tire":
			circ.call(0.5, 0.5, 0.38, Color(0.15, 0.15, 0.15))
			circ.call(0.5, 0.5, 0.18, metal)
		"radio":
			box.call(0.24, 0.2, 0.52, 0.68, col.darkened(0.2))
			box.call(0.32, 0.28, 0.36, 0.22, Color(0.5, 0.75, 0.6))
			ci.draw_line(P.call(0.66, 0.2), P.call(0.74, 0.06), OUTLINE, s * 0.05)
		"key":
			circ.call(0.3, 0.4, 0.16, Color(0.85, 0.7, 0.3))
			ci.draw_line(P.call(0.42, 0.5), P.call(0.84, 0.82), Color(0.85, 0.7, 0.3), s * 0.08)
		"card":
			box.call(0.14, 0.28, 0.72, 0.46, Color(0.9, 0.9, 0.92))
			box.call(0.2, 0.36, 0.2, 0.14, Color(0.85, 0.7, 0.3))
		"mask":
			poly.call([Vector2(0.15, 0.35), Vector2(0.85, 0.35), Vector2(0.78, 0.68), Vector2(0.5, 0.82), Vector2(0.22, 0.68)], col)
			circ.call(0.5, 0.66, 0.1, Color(0.3, 0.3, 0.32))
		"shirt":
			poly.call([Vector2(0.3, 0.14), Vector2(0.7, 0.14), Vector2(0.92, 0.36), Vector2(0.78, 0.48), Vector2(0.72, 0.42), Vector2(0.72, 0.88), Vector2(0.28, 0.88), Vector2(0.28, 0.42), Vector2(0.22, 0.48), Vector2(0.08, 0.36)], col)
		_:
			box.call(0.16, 0.3, 0.68, 0.56, col)
			ci.draw_line(P.call(0.16, 0.5), P.call(0.84, 0.5), OUTLINE, maxf(1.5, s * 0.035))
