shader_type spatial;
// Общая система координат для стыков четырёх секций паркета.
uniform sampler2D boards : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grooves : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D varnish : filter_linear_mipmap, repeat_enable;
varying vec2 at;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
float foot(vec2 p, vec2 radius, float spread) {
	return 1.0 - smoothstep(0.0, spread, length(max(abs(p)-radius,vec2(0.0))));
}
void fragment() {
	vec2 p = at + vec2(0.,21.);
	vec3 timber = texture(boards, UV).rgb;
	vec3 nm = texture(grooves, UV).rgb;
	float patina = texture(varnish, p*0.43).r;
	float grain = texture(varnish, UV).r;
	float worn = (1.0 - smoothstep(0.28,1.28,abs(p.x-0.17*sin(p.y*1.7)))) * smoothstep(0.18,0.82,patina);
	float wall = smoothstep(0.0,0.32,min(2.30-abs(p.x),2.90-abs(p.y)));
	float ao = 1.0 - 0.34*foot(p-vec2(-1.37,-1.88),vec2(0.69,0.94),0.25);
	ao *= 1.0 - 0.48*foot(p-vec2(-0.25,-2.65),vec2(0.24,0.17),0.16);
	ao *= 1.0 - 0.35*foot(p-vec2(1.95,2.05),vec2(0.3,0.56),0.23);
	ao *= 1.0 - 0.35*foot(p-vec2(0.2,0.0),vec2(0.56,0.94),0.13);
	ao *= 0.55 + 0.45*wall;
	ALBEDO = timber * vec3(0.97,0.91,0.85) * ao * (0.84+0.23*patina+0.11*worn);
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 0.78;
	ROUGHNESS = clamp(0.26+0.43*grain+0.12*patina-0.11*worn,0.32,0.83);
	SPECULAR = 0.31;
	CLEARCOAT = 0.21 * ao;
	CLEARCOAT_ROUGHNESS = 0.39;
}
