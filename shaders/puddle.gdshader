// MDW — poças d'água só dentro dos buracos do asfalto (mesma máscara do baked_lit).
// Plano único sobre a rua; descarta fora das poças (sem transparência = barato no celular).
shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D decay_mask : filter_linear_mipmap, repeat_enable;
uniform vec3 sky_low : source_color = vec3(0.9, 0.78, 0.62);
uniform vec3 sky_high : source_color = vec3(0.5, 0.66, 0.88);
uniform vec3 deep : source_color = vec3(0.05, 0.055, 0.06);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float hole = texture(decay_mask, wpos.xz / 4.3).g;
	float wet = texture(decay_mask, wpos.xz / 9.0).a;
	float w = smoothstep(0.892, 0.905, hole) * step(0.48, wet);
	if (w < 0.5) {
		discard;
	}
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float fres = pow(1.0 - clamp(v.y, 0.0, 1.0), 2.0);
	float rip = texture(decay_mask, wpos.xz * 0.9 + vec2(TIME * 0.02, TIME * 0.013)).b;
	vec3 sky = mix(sky_low, sky_high, clamp(v.y * 1.4 + rip * 0.25, 0.0, 1.0));
	vec3 c = mix(deep, sky * 0.55, 0.35 + fres * 0.5);
	float edge = smoothstep(0.905, 0.895, hole);   // borda molhada mais escura
	ALBEDO = mix(c, deep * 1.6, edge * 0.6);
}
