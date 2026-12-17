shader_type spatial;
uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D patina : filter_linear_mipmap;
varying vec2 floor_pos;
void vertex() {
	floor_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}
float shadow_at(vec2 p,vec2 size) {
	return 1.0-smoothstep(-0.014,0.19,length(max(abs(p)-size,vec2(0.0))));
}
void fragment() {
	vec2 p=floor_pos;
	vec2 uv=p/2.35;
	vec3 n=texture(grain,uv).xyz;
	float marks=texture(patina,uv*1.31).g;
	vec3 base=texture(wood,uv).rgb;
	float occ=0.51*(1.0-smoothstep(0.0,0.28,min(1.85-abs(p.x),2.9-abs(p.y-3.0))));
	occ+=0.62*shadow_at(p-vec2(-1.6,4.46),vec2(0.21,0.75));
	occ+=0.73*shadow_at(p-vec2(-1.49,1.78),vec2(0.23,0.44));
	occ+=0.34*shadow_at(p-vec2(1.49,4.4),vec2(0.25,0.69));
	occ+=0.42*shadow_at(p-vec2(0,3.0),vec2(0.63,1.58));
	occ+=0.32*shadow_at(p-vec2(-1.48,0.64),vec2(0.18,0.18));
	float damp=smoothstep(4.98,6.0,p.y)*(1.0-smoothstep(0.28,1.01,abs(p.x)))*smoothstep(0.28,0.68,marks);
	ALBEDO=base*vec3(0.67,0.48,0.33)*(1.0-min(0.88,occ))*(1.0-0.29*damp);
	ROUGHNESS=clamp(0.22+0.32*marks-0.19*damp,0.13,0.65);
	SPECULAR=0.52;
	NORMAL_MAP=n;
	NORMAL_MAP_DEPTH=0.72;
}