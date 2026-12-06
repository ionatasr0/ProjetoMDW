// MDW — sombra-mancha para personagens dinâmicos (o cenário usa sombra assada).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float strength = 0.55;
uniform vec4 shadow_color : source_color = vec4(0.12, 0.1, 0.16, 1.0);

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = shadow_color.rgb;
	ALPHA = strength * pow(1.0 - smoothstep(0.0, 1.0, d), 1.6);  // borda bem suave
}
