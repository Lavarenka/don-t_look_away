shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Vertex colours carry the individual inlay, lacquer and patina colours.
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform int finish = 0; // 0 lacquer, 1 brass, 2 wood, 3 key, 4 luminous ivory
uniform float lamp = 1.0;
void fragment() {
	vec3 base = COLOR.rgb;
	float fleck = texture(grain,UV*vec2(8.0,19.0)).r;
	float wear = texture(grain,UV.yx*2.3+UV*0.79).r;
	float bounce = 0.06;
	ROUGHNESS = 0.39;
	METALLIC = 0.08;
	if (finish == 1) {
		base *= clamp(0.72 + 0.8*wear + 0.38*fleck,0.68,1.12);
		METALLIC = 0.54;
		ROUGHNESS = clamp(0.44 - wear*0.41 + 0.14*fleck,0.23,0.49);
		bounce = 0.113;
	} else if (finish == 2) {
		base *= texture(grain,UV).rgb * vec3(1.6,1.43,1.4);
		ROUGHNESS = 0.36 + wear*0.13;
		bounce = 0.12;
	} else if (finish == 3) {
		ROUGHNESS = 0.23 + 0.04*wear;
		bounce = 0.24;
	} else if (finish == 4) {
		bounce = 0.49;
	} else {
		base *= 0.89 + 0.25*wear;
		bounce = 0.14;
	}
	ALBEDO = base;
	// A soft reflected light on the little relief. It dies with the night light.
	float up = (INV_VIEW_MATRIX * vec4(NORMAL,0.0)).y;
	EMISSION = base * bounce * (0.77+0.23*up) * lamp;
}
