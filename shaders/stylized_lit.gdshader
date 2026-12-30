// MDW — luz de personagens e objetos soltos (semi-realista).
// Sol suave com sombra fria / luz quente iguais às do cenário assado, luz do céu por cima e rebatida do chão por baixo,
// mapa de normais, brilho discreto, contorno de luz e escurecimento perto do chão (contato). Sem mapa de sombras.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, ambient_light_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal = false;
uniform float normal_depth = 1.0;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform vec3 shadow_tint : source_color = vec3(0.4, 0.43, 0.56);
uniform vec3 light_tint : source_color = vec3(1.04, 0.99, 0.93);
uniform float band = 0.62;            // largura da transição luz/sombra (0.12 = desenho animado)
uniform float rim_strength = 0.35;
uniform vec3 rim_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float ground_ao = 0.35;       // escurece o que está colado no chão
uniform float gloss = 0.16;           // brilho (pele, couro, metal)
uniform vec3 emission_color : source_color = vec3(0.0);
global uniform float mdw_ambient;       // 1 na rua; menor dentro de casa (some o sol, baixa o céu)

varying float wy;

void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * albedo_color.rgb;
	if (use_vertex_color) {
		a *= COLOR.rgb;
	}
	if (use_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
	// interior do Mercado fica em y = -50: o chão de lá também conta como contato
	float hy = wy < -20.0 ? wy + 50.0 : wy;
	float contact = mix(1.0 - ground_ao, 1.0, smoothstep(0.0, 0.45, hy));
	ALBEDO = a * contact;
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 amb = mix(vec3(0.26, 0.21, 0.16), vec3(0.3, 0.37, 0.5), nw.y * 0.5 + 0.5);   // chão quente / céu frio
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	EMISSION = emission_color + (a * contact * amb * 0.5 + rim_color * fres * rim_strength * 0.55 * a) * mdw_ambient;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-band * 0.35, 1.0, ndl) * ATTENUATION;
	float amt = LIGHT_IS_DIRECTIONAL ? mdw_ambient * mdw_ambient : 1.0;
	vec3 tone = LIGHT_IS_DIRECTIONAL ? mix(shadow_tint * 0.5, light_tint * 1.15, lit) : vec3(lit * 1.2);
	DIFFUSE_LIGHT += tone * LIGHT_COLOR * amt / PI;
	float sp = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 26.0);
	DIFFUSE_LIGHT += vec3(sp * gloss * lit * 3.0) * LIGHT_COLOR * amt / PI;
}
