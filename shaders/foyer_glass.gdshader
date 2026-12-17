shader_type spatial;
uniform sampler2D wear : filter_linear_mipmap;
void fragment() {
	float fold = sin(UV.x*314.159);
	float n = texture(wear,UV*vec2(0.68,0.29)).g;
	float edge = smoothstep(0.0,0.25,min(UV.y,1.0-UV.y));
	float glow = 0.25+0.65*edge+0.28*fold*fold;
	ALBEDO = vec3(0.07,0.12,0.16);
	ROUGHNESS = 0.63;
	EMISSION = vec3(0.31,0.54,0.8)*glow*(0.16+0.78*n)*smoothstep(0.03,0.82,UV.x+0.22);
	NORMAL_MAP = vec3(0.5+0.26*fold,0.5,0.99);
}
