// MDW — água estilizada barata (mar e lagoa). Sem reflexos em tempo real.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_back;

uniform vec4 deep_color : source_color = vec4(0.05, 0.22, 0.27, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.12, 0.38, 0.40, 1.0);
uniform vec4 foam_color : source_color = vec4(0.85, 0.9, 0.88, 1.0);
uniform float wave_speed = 0.6;
uniform float lagoon = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;
	VERTEX.y += (sin(wpos.x * 0.35 + t) + sin(wpos.z * 0.28 + t * 1.3)) * 0.06 * (1.0 - lagoon * 0.7);
}

void fragment() {
	float t = TIME * wave_speed;
	float w = sin(wpos.x * 0.9 + t * 1.7) * sin(wpos.z * 0.7 - t * 1.1);
	float w2 = sin((wpos.x + wpos.z) * 2.1 + t * 2.3);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, 0.5 + 0.5 * w);
	float sparkle = smoothstep(0.92, 1.0, w2 * w);
	col = mix(col, foam_color.rgb, sparkle * 0.35);
	NORMAL = normalize(NORMAL + vec3(w * 0.08, 0.0, w2 * 0.08));
	ALBEDO = col;
	ROUGHNESS = 0.18;
	SPECULAR = 0.55;
}
