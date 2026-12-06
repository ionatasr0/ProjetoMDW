// MDW — vegetação (folhas de coqueiro, mato, trepadeira): recorte alfa com correção por mip
// (evita serrilhado/listras à distância), dupla face, difusa "embrulhada", vento no vértice.
// Copas perto da câmera e entre a câmera e o jogador somem em pontilhado.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

#include "res://shaders/see_through.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut = 0.5;
uniform float sway = 0.08;          // amplitude (m) na ponta
uniform float sway_speed = 1.3;
uniform vec4 tint : source_color = vec4(1.0);
uniform float translucency = 0.35;
uniform float near_fade = 12.0;     // folhas perto da câmera somem

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(1.0 - UV.y, 0.0, 1.0);  // glTF: V invertido (base = 1)
	float t = TIME * sway_speed + wp.x * 0.35 + wp.z * 0.21;
	vec3 off = vec3(sin(t), sin(t * 0.7 + 1.3) * 0.4, cos(t * 0.83)) * sway * h * h;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	// preserva cobertura nos mips menores (técnica de "alpha com escala por mip")
	vec2 ts = vec2(textureSize(albedo_tex, 0));
	vec2 dx = dFdx(UV * ts);
	vec2 dy = dFdy(UV * ts);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	float a = c.a * (1.0 + lod * 0.28);
	float dith = mdw_bayer(FRAGCOORD.xy);
	float fade = clamp((-VERTEX.z - near_fade * 0.6) / (near_fade * 0.4), 0.0, 1.0);
	if (a < alpha_cut || fade < dith || mdw_see_through(VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(translucency) * c.rgb;
}
