shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/see_through.gdshaderinc"
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
uniform sampler2D plaster : repeat_enable, filter_linear_mipmap;
uniform sampler2D pavement : repeat_enable, filter_linear_mipmap;
uniform sampler2D tiles : repeat_enable, filter_linear_mipmap;
varying vec3 place;
varying vec3 face;
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	if (place.y > 1.2 && mdw_see_through(VERTEX, VIEW_MATRIX, PROJECTION_MATRIX, FRAGCOORD.xy)) {
		discard;
	}
	vec2 uv = abs(face.y) > 0.7 ? place.xz : (abs(face.z) > 0.6 ? place.xy : place.zy);
	float stain = texture(wear, uv * 0.13).r;
	float detail;
	if (place.y < 0.3 && face.y > 0.7) {
		detail = texture(pavement, uv*0.27).r;
	} else if (place.y > 3.2 && face.y > 0.75 && COLOR.r > COLOR.b * 1.3) {
		detail = texture(tiles, uv*0.46).r;
	} else {
		detail = texture(plaster, uv*0.42).g;
	}
	float foot = smoothstep(0.15, 1.8, place.y);
	ALBEDO = COLOR.rgb * (0.56 + stain*0.22 + detail*0.57) * mix(0.84, 1.0, max(foot, abs(face.y)));
	ROUGHNESS = 0.94;
}
