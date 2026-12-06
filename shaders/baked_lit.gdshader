// MDW — cenário estático com iluminação PRÉ-CALCULADA (lightmap assado no Cycles).
// Cor = albedo pintado (UV, repetido) × lightmap (UV2) × 2. Sem luz em tempo real
// e sem mapa de sombras: barato em GPU móvel (Mali) e idêntico nos dois renderers.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/see_through.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lightmap_tex : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float lightmap_gain = 2.0;
uniform vec3 warm_grade = vec3(1.05, 1.0, 0.93);
uniform float saturation = 1.1;
uniform bool occluder = true;   // participa da janela de visão (telhados, troncos)

void fragment() {
	if (occluder && mdw_see_through(VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, FRAGCOORD.xy)) {
		discard;
	}
	vec3 a = texture(albedo_tex, UV).rgb * tint.rgb;
	vec3 l = texture(lightmap_tex, UV2).rgb * lightmap_gain;
	vec3 c = a * l * warm_grade;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = max(mix(vec3(g), c, saturation), vec3(0.0));
}
