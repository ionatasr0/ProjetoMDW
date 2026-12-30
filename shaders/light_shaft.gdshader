// MDW — feixe de sol com poeira (soma na tela): some nas bordas, na ponta e quando a câmera chega perto.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.52);
uniform float strength = 0.24;
void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float drift = 0.82 + 0.18 * sin(UV.x * 23.0 + TIME * 0.35) * sin(UV.y * 9.0 - TIME * 0.22);
	ALBEDO = color * side * side * smoothstep(0.0, 0.45, UV.y) * (1.0 - 0.6 * UV.y) * drift * strength;
}
