shader_type spatial;
render_mode cull_disabled;
uniform sampler2D paper : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wall : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wall_norm : hint_normal;
uniform sampler2D patina;
uniform sampler2D relief : hint_normal;
uniform int finish = 0; // 0 modular hall, 1 staircase, 2 preserve original wallpaper UV
varying vec3 wp;
varying vec3 wn;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment(){
	float h = wp.y+3.4;
	float x = abs(wn.x) > abs(wn.z) ? wp.z : wp.x;
	vec2 p = vec2(x, -h);
	float sheet = (x+.219)*1.89;
	float seam = min(fract(sheet),1.-fract(sheet));
	float line = 1.-smoothstep(.001,.004+fwidth(sheet),seam);
	vec2 uv = vec2(.023 + .269 * fract(sheet), .884 - .382*(h-.56));
	vec3 c = textureGrad(paper,uv,dFdx(vec2(sheet*.269,uv.y)),dFdy(vec2(sheet*.269,uv.y))).rgb;
	float ink = dot(c,vec3(.25,.64,.11));
	c = mix(vec3(.055,.091,.076), vec3(.43,.48,.39),smoothstep(.054,.222,ink));
	vec3 atlas = texture(wall,UV).rgb;
	vec3 old_n = texture(wall_norm,UV).xyz;
	vec3 nm = texture(relief,p*.52).xyz;
	float dirt = texture(patina,p*.19).g;
	float flow = texture(patina,p*vec2(.58,.086)).g;
	float grain = texture(patina,p*1.4).r;
	float water = dirt*.62+flow*.42+grain*.19+.23*smoothstep(1.64,2.82,h);
	float stain = smoothstep(.52,.67,water);
	float ring = 1.-smoothstep(.0,.028,abs(water-.568));
	float ends = abs(wn.x)>.5 ? 1.26-abs(wp.z+35.5) : 4.55-abs(wp.x);
	if(wp.z > -34.21){ends=.65;}
	float edge = smoothstep(0.,.52,ends)*smoothstep(0.,.43,2.81-h);
	if(finish == 1){
		c = vec3(.35,.34,.29) * (.67+.65*grain);
		edge = smoothstep(.0,.5,3.25-h);
		line = 0.;
	}
	if(finish == 2){
		c = atlas * vec3(.84,.91,.9);
		line = 0.;
		edge = smoothstep(.0,.42,2.69-h);
	}
	c *= mix(vec3(1.), vec3(.53,.425,.32), stain) * (1.-.18*ring);
	c *= (.65+.35*edge)*(.98-.25*line)*(.79+.37*grain);
	float wood = finish==0 && (UV.y<.725 || h < .68) ? 1. : 0.;
	vec3 panel = atlas * vec3(.9,.87,.83) * (.72+.55*grain);
	if(wood>.5 && UV.y>=.725){
		panel=vec3(.073,.04,.022)*(.56+.69*grain);
	}
	ALBEDO = mix(c,panel,wood)*(.48+.52*smoothstep(.01,.29,h));
	NORMAL_MAP = mix(nm,old_n,wood);
	NORMAL_MAP_DEPTH = mix(.86,.65,wood);
	ROUGHNESS = mix(.84-.11*stain,.38+.33*dirt,wood);
}
