// MDW — Tela do Orion: rosto em matriz de pixels âmbar (referência: arte conceitual aprovada).
// Expressões: 0 repouso, 1 feliz, 2 curioso, 3 preocupado, 4 alerta, 5 confuso, 6 processando, 7 triste.
shader_type spatial;
render_mode unshaded, cull_back;

uniform int expression = 1;
uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform vec4 screen_color : source_color = vec4(0.04, 0.035, 0.03, 1.0);
uniform float brightness = 1.0;
uniform float blink = 0.0;   // 0..1
uniform float look_x = 0.0;  // -1..1 olhar lateral
uniform vec2 grid = vec2(40.0, 24.0);

float seg(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return step(length(pa - ba * h), r);
}

float circle(vec2 p, vec2 c, float r) { return step(length(p - c), r); }
float ring(vec2 p, vec2 c, float r, float w) { float d = length(p - c); return step(abs(d - r), w); }

// olho centrado em c (coordenadas em pixels da grade)
float eye(vec2 p, vec2 c, int e, float side) {
	float v = 0.0;
	float bl = blink;
	if (e == 0) { // repouso: linhas fechadas
		v = seg(p, c + vec2(-3, 0), c + vec2(3, 0), 0.6);
	} else if (e == 1) { // feliz ^ ^
		v = max(seg(p, c + vec2(-3.5, 1.5), c + vec2(0, -2.0), 0.6), seg(p, c + vec2(0, -2.0), c + vec2(3.5, 1.5), 0.6));
	} else if (e == 2) { // curioso: um olho grande, um normal
		float r = side > 0.0 ? 3.2 : 2.2;
		v = ring(p, c + vec2(look_x * 1.0, 0), r, 0.55) + circle(p, c + vec2(look_x * 1.0, 0), 0.9);
	} else if (e == 3) { // preocupado: sobrancelhas inclinadas + olhos pequenos
		v = circle(p, c + vec2(0, 1.0), 1.4);
		v += seg(p, c + vec2(-3.0, -2.5 + side * 1.2), c + vec2(3.0, -2.5 - side * 1.2), 0.5);
	} else if (e == 4) { // alerta: olhos grandes arregalados
		v = ring(p, c, 3.4, 0.6) + circle(p, c, 1.3);
	} else if (e == 5) { // confuso: um olho em espiral/X
		if (side > 0.0) {
			v = max(seg(p, c + vec2(-2.5, -2.5), c + vec2(2.5, 2.5), 0.55), seg(p, c + vec2(-2.5, 2.5), c + vec2(2.5, -2.5), 0.55));
		} else {
			v = ring(p, c, 2.4, 0.55);
		}
	} else if (e == 6) { // processando: olhos quadrados
		v = step(abs(p.x - c.x), 2.0) * step(abs(p.y - c.y), 2.0);
	} else { // triste
		v = max(seg(p, c + vec2(-3.5, -1.0), c + vec2(0, 1.5), 0.6), seg(p, c + vec2(0, 1.5), c + vec2(3.5, -1.0), 0.6));
	}
	// piscar: comprime verticalmente
	if (bl > 0.5 && e != 0) {
		v = seg(p, c + vec2(-3, 0), c + vec2(3, 0), 0.55);
	}
	return clamp(v, 0.0, 1.0);
}

void fragment() {
	vec2 uv = UV;
	vec2 cell = floor(uv * grid);
	vec2 p = cell + 0.5;
	vec2 local = fract(uv * grid);
	float pixel_mask = step(0.12, local.x) * step(0.12, local.y) * step(local.x, 0.88) * step(local.y, 0.88);
	float lx = look_x * 1.5;
	vec2 le = vec2(grid.x * 0.3 + lx, grid.y * 0.4);
	vec2 re = vec2(grid.x * 0.7 + lx, grid.y * 0.4);
	float v = max(eye(p, le, expression, -1.0), eye(p, re, expression, 1.0));
	// boca
	vec2 m = vec2(grid.x * 0.5 + lx, grid.y * 0.72);
	if (expression == 1) {
		v = max(v, seg(p, m + vec2(-3, 0), m + vec2(3, 0), 0.6));
	} else if (expression == 3 || expression == 7) {
		v = max(v, seg(p, m + vec2(-3, 1), m + vec2(0, 0), 0.55));
		v = max(v, seg(p, m + vec2(0, 0), m + vec2(3, 1), 0.55));
	} else if (expression == 4) {
		v = max(v, ring(p, m, 1.6, 0.5));
	} else if (expression == 5) {
		v = max(v, seg(p, m + vec2(-3, 0.5), m + vec2(3, -0.5), 0.55));
	} else if (expression == 6) {
		// barra de carregamento
		float prog = fract(TIME * 0.6) * 10.0;
		v = max(v, step(abs(p.y - m.y), 0.6) * step(abs(p.x - m.x), 5.0) * step(p.x - (m.x - 5.0), prog));
	} else if (expression == 2) {
		v = max(v, circle(p, m + vec2(1.5, 0), 0.9));
	} else if (expression == 0) {
		v = max(v, seg(p, m + vec2(-2, 0), m + vec2(2, 0), 0.5));
	}
	vec3 col = screen_color.rgb;
	float scan = 0.85 + 0.15 * sin(uv.y * 200.0 + TIME * 3.0);
	col = mix(col, glow_color.rgb * 1.6 * brightness, v * pixel_mask);
	col *= scan;
	// vinheta da tela
	vec2 d = abs(uv - 0.5) * 2.0;
	col *= 1.0 - 0.35 * pow(max(d.x, d.y), 4.0);
	ALBEDO = col;
	EMISSION = glow_color.rgb * v * pixel_mask * 0.8 * brightness;
}
