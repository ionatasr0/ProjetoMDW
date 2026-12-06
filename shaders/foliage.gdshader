// MDW — vegetação (folhas de coqueiro, mato, trepadeira): recorte alfa, dupla face,
// iluminação difusa "embrulhada" (sem especular) e balanço de vento no vértice.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cut = 0.5;
uniform float sway = 0.08;          // amplitude (m) na ponta
uniform float sway_speed = 1.3;
uniform vec4 tint : source_color = vec4(1.0);
uniform float translucency = 0.35;
uniform float near_fade = 12.0;  // folhas perto da câmera somem (pontilhado) p/ não tapar a visão

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(1.0 - UV.y, 0.0, 1.0);  // glTF: V invertido (base = 1)
	float t = TIME * sway_speed + wp.x * 0.35 + wp.z * 0.21;
	vec3 off = vec3(sin(t), sin(t * 0.7 + 1.3) * 0.4, cos(t * 0.83)) * sway * h * h;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	float dith = fract(dot(FRAGCOORD.xy, vec2(0.5, 0.25)) + fract(FRAGCOORD.y * 0.5) * 0.5);
	float fade = clamp((-VERTEX.z - near_fade * 0.6) / (near_fade * 0.4), 0.0, 1.0);
	if (c.a < alpha_cut || fade < dith) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(translucency) * c.rgb;
}
