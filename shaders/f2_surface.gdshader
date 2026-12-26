shader_type spatial;
render_mode cull_disabled;

// World space keeps the courses continuous across the modular floor and plaster.
uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D arm : filter_linear_mipmap_anisotropic;
uniform sampler2D patina : filter_linear_mipmap;
uniform int finish = 0; // 0 boards, 1 limewash, 2 stair oak
varying vec3 wp;
varying vec3 wn;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment(){
	vec3 n = normalize(wn);
	vec3 u = abs(n.x) > .8 ? vec3(0,0,1) : vec3(1,0,0);
	vec3 v = normalize(cross(n,u));
	vec2 p = vec2(dot(wp,u), dot(wp,v));
	vec2 uv = p / 2.68;
	if(finish == 2){
		uv = vec2(p.x*.43,p.y*.31+floor((wp.y+.13)/.2125)*.133);
	}
	if(finish == 1){uv = p*.335;}
	vec3 base = texture(base_tex,uv).rgb;
	vec3 orm = texture(arm,uv).rgb;
	vec2 bump = texture(relief,uv).xy * 2.-1.;
	float stain = texture(patina,p*.205).g;
	float wear = texture(patina,p*.51+.26).r;
	float edge = min(4.57-abs(wp.x),1.27-abs(wp.z+35.5));
	if(wp.z > -34.21){edge = min(.99-abs(wp.x-3.),.84-abs(wp.z+33.37));}
	float shade = mix(.51,1.,smoothstep(0.,.36,edge));
	float dirt = smoothstep(.19,.53,stain*.65+wear*.35);
	if(finish == 1){
		// Spreading damp, a dark tide line and flecks of exposed render.
		float field = stain + .2*wear + .15*(1.-shade);
		float leak = smoothstep(.49,.58,field);
		float ring = 1.-smoothstep(.0,.023,abs(field-.523));
		base *= mix(vec3(.89,.91,.85),vec3(.57,.47,.32),leak);
		base *= (1.-.26*ring)*(.95-.17*dirt);
		ROUGHNESS = clamp(orm.g+.1,.67,.96);
		bump *= 1.4;
	}else{
		float polish = 1.-smoothstep(.08,1.13,abs(wp.z+35.47)+.5*(wear-.42));
		base = mix(base,vec3(dot(base,vec3(.28,.59,.13))),.42);
		base *= vec3(.61,.64,.68)*(1.-.47*dirt);
		if(finish == 2){shade = 1.;base *= 1.28;polish = .35;}
		ROUGHNESS = clamp(orm.g*.75+.15 + .08*dirt-.18*polish,.29,.79);
		bump *= .86;
	}
	ALBEDO = base * shade * orm.r;
	AO = orm.r;
	NORMAL = normalize(mat3(VIEW_MATRIX)*(n+u*bump.x-v*bump.y)) * (FRONT_FACING ? 1. : -1.);
}
