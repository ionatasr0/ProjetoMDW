shader_type spatial;
render_mode specular_disabled;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
varying vec3 place;
varying vec3 face;
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 uv = abs(face.y) > 0.7 ? place.xz : (abs(face.z) > 0.6 ? place.xy : place.zy);
	float stain = texture(wear, uv * 0.13).r;
	float grain = texture(wear, uv * 1.8).r;
	float foot = smoothstep(0.15, 1.8, place.y);
	ALBEDO = COLOR.rgb * (0.73 + stain * 0.36 + grain * 0.15) * mix(0.84, 1.0, max(foot, abs(face.y)));
	ROUGHNESS = 0.94;
}
