// MDW — cenário estático com iluminação PRÉ-CALCULADA (lightmap assado no Cycles) + DESGASTE.
// Cor = albedo pintado (UV) × lightmap (UV2), com:
//  - luz "pintada": sombras puxadas para o frio, luz para o quente, contraste suave;
//  - desgaste procedural por tipo de superfície (máscara sem emenda em coordenadas do mundo):
//    asfalto rachado com buracos e mato, calçada com pedras faltando e musgo, parede com escorrido,
//    sujeira na base e reboco caído mostrando tijolo, telhado com musgo, metal/madeira envelhecidos.
// Sem luz em tempo real e sem mapa de sombras: barato em GPU móvel; ~4 leituras de textura a mais.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/see_through.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lightmap_tex : source_color, filter_linear, repeat_disable;
uniform sampler2D decay_mask : filter_linear_mipmap, repeat_enable;  // R rachadura, G buraco, B sujeira, A musgo
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D lightmap_lit : source_color, filter_linear, repeat_disable;   // segunda luz (lâmpadas acesas)
uniform bool dual_light = false;
uniform float power = 0.0;            // 0 apagado … 1 aceso
uniform float lightmap_gain = 2.0;
global uniform vec4 mdw_lantern;      // lanterna do Caio: posição e força (w)
global uniform vec3 mdw_lantern_dir;
uniform float saturation = 1.08;
uniform bool occluder = true;   // participa da janela de visão (telhados, troncos)
// 0 genérico, 1 asfalto, 2 calçada, 3 parede, 4 telhado, 5 metal/ferrugem, 6 madeira, 7 pintura de rua, 8 concreto, 9 terra/mato
uniform int surface_kind = 0;
uniform float decay = 1.0;           // intensidade geral do abandono
uniform float albedo_contrast = 1.0; // <1 acalma texturas muito "xadrez"
// Setores gerados (WorldStreamer): sem lightmap — a luz pré-calculada vem do vértice (COLOR.a) e a cor da
// parede/madeira do COLOR.rgb (paleta do bairro sobre a luminância da textura pintada).
uniform bool vertex_lit = false;
uniform bool tint_luma = false;
uniform float cam_fade = 0.0;        // > 0: o que estiver a menos disso da câmera some em pontilhado (troncos, quinas)

// paleta da luz pintada
uniform vec3 shadow_tint : source_color = vec3(0.72, 0.77, 0.9);
uniform vec3 light_tint : source_color = vec3(1.06, 0.99, 0.9);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec4 mask_ground(float scale) {
	return texture(decay_mask, wpos.xz / scale);
}

vec4 mask_wall(float scale) {
	// projeção pelo eixo dominante da parede (as paredes da cena são alinhadas aos eixos)
	vec2 p = abs(wnrm.x) > abs(wnrm.z) ? wpos.zy : wpos.xy;
	return texture(decay_mask, p / scale);
}

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

// tijolo maciço aparecendo sob o reboco caído (24 x 6,5 cm em coordenadas da parede)
vec3 brick(vec2 p) {
	vec2 b = p / vec2(0.24, 0.065);
	b.x += step(1.0, mod(b.y, 2.0)) * 0.5;
	vec2 f = fract(b);
	float mortar = step(f.x, 0.06) + step(f.y, 0.12);
	float v = fract(sin(dot(floor(b), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 c = mix(vec3(0.55, 0.27, 0.17), vec3(0.68, 0.36, 0.22), v);
	return mix(c, vec3(0.62, 0.58, 0.5), clamp(mortar, 0.0, 1.0));
}

void fragment() {
	if (occluder && mdw_see_through(VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, FRAGCOORD.xy)) {
		discard;
	}
	if (cam_fade > 0.0 && -VERTEX.z < cam_fade && (-VERTEX.z / cam_fade) < mdw_bayer(FRAGCOORD.xy) * 0.9 + 0.1) {
		discard;
	}
	vec3 a = texture(albedo_tex, UV).rgb;
	if (albedo_contrast != 1.0) {
		vec3 avg = textureLod(albedo_tex, UV, 7.0).rgb;
		a = mix(avg, a, albedo_contrast);
	}
	if (vertex_lit) {
		a = tint_luma ? vec3(lum(a)) * 1.55 * COLOR.rgb : a * COLOR.rgb;
	}
	a *= tint.rgb;
	float k = decay;

	if (surface_kind == 1 || surface_kind == 7) {          // asfalto / faixa pintada
		vec4 m = mask_ground(9.0);
		vec4 m2 = mask_ground(3.1);
		if (surface_kind == 7) {                              // faixa apagada e falhada
			float worn = smoothstep(0.35, 0.65, m2.b) * k;
			a = mix(a, vec3(0.33, 0.32, 0.3), worn * 0.85);
			a = mix(a, vec3(lum(a)), 0.35 * k);
		}
		a *= mix(1.0, 0.82 + 0.3 * m.a, 0.6 * k);              // remendos e manchas largas
		a = mix(a, vec3(0.62, 0.55, 0.44), smoothstep(0.55, 0.9, m.b) * 0.35 * k);  // poeira/areia
		vec4 mh = mask_ground(4.3);
		float hole = smoothstep(0.86, 0.885, mh.g) * k;         // buracos com borda quebrada
		float inner = smoothstep(0.885, 0.93, mh.g);
		float rim = smoothstep(0.82, 0.86, mh.g) * (1.0 - hole) * k;
		a = mix(a, a * 1.3 + 0.04, rim * 0.55);                  // borda clara do asfalto quebrado
		vec3 gravel = mix(vec3(0.09, 0.09, 0.1), vec3(0.24, 0.22, 0.2), m2.b);
		gravel *= mix(0.55, 1.0, inner);                          // borda interna em sombra
		a = mix(a, gravel, hole);
		float crack = clamp(m.r * 1.6 + m2.r * 0.6, 0.0, 1.0) * k;
		a = mix(a, vec3(0.07, 0.065, 0.06), crack * 0.85);
		float weed = crack * smoothstep(0.55, 0.75, m.a);      // mato nascendo nas rachaduras
		a = mix(a, vec3(0.32, 0.42, 0.16), weed * 0.7);
	} else if (surface_kind == 2) {                           // calçada de pedras
		vec4 m = mask_ground(7.0);
		vec4 m2 = mask_ground(2.3);
		float moss = (1.0 - smoothstep(0.2, 0.5, lum(a))) * smoothstep(0.45, 0.75, m.a) * k;
		a = mix(a, vec3(0.22, 0.27, 0.12), moss * 0.6);        // musgo nas juntas
		a *= mix(1.0, 0.8 + 0.35 * m.b, 0.7 * k);
		float gap = smoothstep(0.84, 0.87, m2.g) * k;           // pedras arrancadas: terra e mato
		vec3 soil = mix(vec3(0.3, 0.22, 0.14), vec3(0.26, 0.31, 0.13), smoothstep(0.5, 0.8, m.a));
		a = mix(a, soil, gap);
		a = mix(a, vec3(0.08, 0.07, 0.06), clamp(m.r * 1.8, 0.0, 1.0) * 0.7 * k);
	} else if (surface_kind == 3 || surface_kind == 8) {      // parede / concreto
		vec4 m = mask_wall(6.0);
		vec2 wp = abs(wnrm.x) > abs(wnrm.z) ? wpos.zy : wpos.xy;
		float streak = texture(decay_mask, vec2(wp.x / 1.7, wp.y / 14.0)).b;   // escorrido de chuva
		a *= mix(1.0, 0.72 + 0.3 * smoothstep(0.3, 0.75, streak), 0.75 * k);
		float base = 1.0 - smoothstep(0.0, 1.1, wpos.y);        // sujeira e umidade no pé da parede
		a = mix(a, a * vec3(0.55, 0.6, 0.45), base * 0.8 * k);
		a = mix(a, vec3(0.3, 0.38, 0.17), base * smoothstep(0.45, 0.7, m.a) * 0.6 * k);
		if (surface_kind == 3 && wnrm.y < 0.5) {                // reboco caído mostrando tijolo
			float peel = smoothstep(0.735, 0.75, m.b) * k;
			float edge = smoothstep(0.70, 0.735, m.b) * (1.0 - peel) * k;
			a = mix(a, a * 0.6, edge);
			a = mix(a, brick(wp) * 0.78, peel);
		}
		a = mix(a, vec3(0.1, 0.09, 0.08), clamp(m.r * 1.4, 0.0, 1.0) * 0.6 * k);  // fissuras
	} else if (surface_kind == 4) {                           // telhado de barro
		vec4 m = mask_ground(5.0);
		a *= mix(1.0, 0.7 + 0.4 * m.b, 0.8 * k);
		a = mix(a, vec3(0.28, 0.34, 0.16), smoothstep(0.55, 0.8, m.a) * 0.55 * k);
		a = mix(a, vec3(0.1, 0.07, 0.06), smoothstep(0.82, 0.85, m.g) * k);   // telhas faltando
	} else if (surface_kind == 5 || surface_kind == 6) {      // metal enferrujado / madeira velha
		vec4 m = mask_wall(2.5);
		a = mix(a, vec3(lum(a)) * vec3(1.0, 0.97, 0.92), (surface_kind == 6 ? 0.45 : 0.15) * k);
		a *= mix(1.0, 0.7 + 0.4 * m.b, 0.7 * k);
	} else if (surface_kind == 9) {                           // terra e capim
		vec4 m = mask_ground(11.0);
		a *= mix(1.0, 0.78 + 0.35 * m.a, 0.7 * k);
		a = mix(a, vec3(0.45, 0.36, 0.24), smoothstep(0.6, 0.85, m.b) * 0.4 * k);
	}

	// luz pintada: lightmap com contraste suave, sombra fria e luz quente
	vec3 l = vertex_lit ? vec3(COLOR.a) * lightmap_gain : texture(lightmap_tex, UV2).rgb * lightmap_gain;
	if (dual_light) {
		l = mix(l, texture(lightmap_lit, UV2).rgb * lightmap_gain * 0.82, power);
	}
	if (mdw_lantern.w > 0.01) {        // facho com miolo claro + claridade em volta
		vec3 tl = mdw_lantern.xyz - wpos;
		float d2 = dot(tl, tl);
		vec3 ld = tl / sqrt(max(d2, 0.01));
		float cone = smoothstep(0.72, 0.93, dot(-ld, mdw_lantern_dir));
		float nl = max(dot(wnrm, ld), 0.0) * 0.8 + 0.2;
		l += vec3(1.0, 0.84, 0.6) * mdw_lantern.w * nl * (cone * 2.1 + 0.24) / (1.0 + 0.16 * d2);
	}
	float L = lum(l);
	float lit = smoothstep(0.35, 1.25, L);
	vec3 grade = mix(shadow_tint, light_tint, lit);
	vec3 c = a * l * grade;
	c = mix(c, c * c * 1.6, 0.18);   // um pouco mais de profundidade nos escuros
	float g = lum(c);
	ALBEDO = max(mix(vec3(g), c, saturation), vec3(0.0));
}
