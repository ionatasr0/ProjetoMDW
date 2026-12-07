shader_type spatial;
render_mode specular_disabled;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
varying vec3 point;
void vertex() {
	point = VERTEX;
}
void fragment() {
	vec2 uv = vec2(point.z + point.x*.57, point.y + point.x*.4);
	float mask = texture(wear,uv*.54).r * .7 + texture(wear,uv*1.73).g * .3;
	float oxidation = smoothstep(.33,.68,mask) * smoothstep(.18,.5,COLOR.r);
	vec3 paint = COLOR.rgb * .61;
	ALBEDO = mix(paint, vec3(.28,.13,.063) * (.64+mask), oxidation*.85);
	ROUGHNESS = .98;
}
