// MDW — "janela" de visão: o que estiver ENTRE a câmera e o jogador fica semitransparente
// (pontilhado) num círculo em volta dele. Funciona com malhas combinadas (telhado, coqueiro).
global uniform vec3 mdw_focus;
global uniform float mdw_see_boost;   // CameraRig: > 0 quando um prédio tapa o Caio (janela maior)
uniform float see_radius = 0.42;   // em meias-alturas de tela

float mdw_bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	const float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

// true = descartar este fragmento
bool mdw_see_through(vec3 vtx, mat4 view, mat4 proj, vec2 fragcoord) {
	vec3 f = (view * vec4(mdw_focus + vec3(0.0, 0.9, 0.0), 1.0)).xyz;
	if (-vtx.z > -f.z - 1.0) {
		return false;
	}
	vec2 a = vtx.xy / -vtx.z;
	vec2 b = f.xy / -f.z;
	float r = length((a - b) * proj[1][1]);
	float rad = see_radius * (1.0 + mdw_see_boost);
	float k = 1.0 - smoothstep(rad * 0.55, rad, r);
	return k * 0.8 > mdw_bayer(fragcoord);
}
