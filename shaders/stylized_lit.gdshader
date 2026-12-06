// MDW — sombreamento estilizado para personagens e objetos soltos (pintado à mão).
// Luz do sol em 2 faixas suaves (rampa), sombra fria / luz quente iguais às do cenário assado,
// contorno de luz (rim) e escurecimento perto do chão (contato). Sem mapa de sombras.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled, ambient_light_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform vec3 shadow_tint : source_color = vec3(0.42, 0.45, 0.66);
uniform vec3 light_tint : source_color = vec3(1.08, 0.97, 0.84);
uniform float band = 0.12;            // largura da transição luz/sombra
uniform float rim_strength = 0.35;
uniform vec3 rim_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float ground_ao = 0.35;       // escurece o que está colado no chão
uniform vec3 emission_color : source_color = vec3(0.0);

varying float wy;

void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb * albedo_color.rgb;
	if (use_vertex_color) {
		a *= COLOR.rgb;
	}
	float contact = mix(1.0 - ground_ao, 1.0, smoothstep(0.0, 0.45, wy));
	ALBEDO = a * contact;
	// sombra própria "pintada": aplicada no ambiente fixo, não depende de luz extra
	EMISSION = emission_color;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += rim_color * fres * rim_strength * a;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-band, band, ndl) * ATTENUATION;
	vec3 tone = mix(shadow_tint * 0.75, light_tint, lit);
	DIFFUSE_LIGHT += tone * LIGHT_COLOR / PI;
}
