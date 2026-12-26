shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D glaze : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;
uniform bool mask = false;
uniform float series = 0.;
varying vec3 face;

void vertex(){
	face = VERTEX;
}

float oval(vec2 d,vec2 size){
	vec2 p=d/size;
	return exp(-dot(p,p));
}

void fragment() {
	vec2 atlas = (mask ? UV*vec2(1.42,.81) : UV*5.65)+vec2(.237,.411)*series;
	vec3 lacquer = texture(glaze,atlas).rgb;
	float fine = texture(patina,atlas*1.71).g;
	float soil = texture(patina,atlas*.48+vec2(.15,.37)).g;
	float chip = 1.-smoothstep(.21,.67,lacquer.g);
	float stains = smoothstep(.54,.88,soil*.72+fine*.28);
	vec3 ivory = min(lacquer*vec3(.67,.78,.98),vec3(.84));
	ivory *= mix(vec3(.86,.85,.81),vec3(.32,.21,.14),stains);
	ivory *= mix(vec3(1.),vec3(.11,.064,.032),chip);
	vec3 coal = vec3(.003,.0017,.0013);
	float rough = .27+.18*fine+.25*stains+.29*chip;
	float spec = .36;
	if(mask) {
		// Координаты слепка в миллиметрах от оси глаз.
		vec2 q = face.xy*1000.;
		float x = abs(q.x);
		float side = sign(q.x);
		float front = smoothstep(.025,.065,face.z);
		float grit = (fine-.56)*1.7;
		vec2 eye = vec2(x-32.,q.y-1.6*side-(x-32.)*.12);
		float socket = length(eye/vec2(17.1,8.8))+grit*.074;
		float shadow = oval(eye-vec2(0.,-2.),vec2(26.,21.));
		float tear = 0.;
		for(int i=0; i<3;i++){
			float k = float(i);
			float drift = sin(q.y*.126+series+k*4.)*.81 + sin(q.y*.48)*.36;
			float dist = abs(eye.x + 7.-k*6.6+drift+q.y*.068);
			float len = 17.+21.*(1.+sin(side*3.9+k*4.+series*1.1));
			tear += (1.-smoothstep(.0,2.9+grit,dist))*smoothstep(0.,9.,-eye.y)*(1.-smoothstep(9.,len,-eye.y));
		}
		float cavity = 1.-smoothstep(.83,.99,socket);
		float curve = q.y+53.-.0018*x*x-side*x*.032+grit*.61;
		float seam = abs(curve)+max(0.,x-32.)*.83;
		float mouth = 1.-smoothstep(.45,1.25+2.74*series*exp(-x*x/220.),seam);
		mouth = max(mouth,oval(vec2(x-6.,q.y+32.),vec2(2.7,1.8))*.96);
		float corner = oval(vec2(x-31.,curve),vec2(5.,4.));
		float edge = 1.-smoothstep(.05,1.04,abs(q.y+97.-x*.24+grit*.3));
		float soot = oval(eye+vec2(.0,11.),vec2(16.,23.))*clamp(.45+grit*.93,.1,.94);
		float mark = shadow*1.09+tear*1.04+soot+.63*corner+.68*exp(-seam*.21);
		mark += .56*oval(vec2(x-7.,q.y+32.),vec2(9.,3.));
		mark += .24*oval(vec2(x-48.,q.y+34.),vec2(13.,23.));
		ivory *= mix(vec3(1.),vec3(.105,.047,.022),clamp(front*mark,0.,1.));
		// Стежки на втором слепке. На третьем — выщербленный край глазницы.
		float damage = 0.;
		if (series > .5 && series < 1.5) {
			float stitch_x = mod(q.x+curve*.24+sin(q.x*.45)*.5+4.,8.)-4.;
			float ends = abs(curve)-5.-sin(q.x*.21)*1.15;
			damage = (1.-smoothstep(.35,1.2,abs(stitch_x)))*(1.-smoothstep(.0,.9,ends));
			damage = max(damage,oval(vec2(stitch_x,ends),vec2(1.7,1.35)));
			damage *= 1.-smoothstep(26.,28.,x);
		}
		if (series > 1.5 && side < 0.) {
			float split = abs(eye.x + eye.y*.32 + 1.8*sin(eye.y*.27) + grit*1.8);
			damage = (1.-smoothstep(.09,.87+grit*.44,split))*(1.-smoothstep(20.,64.,abs(eye.y)));
			damage = max(damage,1.-smoothstep(.7,1.06,socket + grit*.69));
		}
		float holes = max(max(mouth,cavity),damage)*front;
		ivory = mix(ivory,coal,clamp(holes+edge*.58,0.,1.));
		spec *= 1.-holes*.96;
		rough = mix(rough,.85,holes);
		// Осколок стекла глубоко в пустой глазнице.
		float shine = oval(eye-vec2(-1.,.8),vec2(1.21,1.31))*front*(series>1.5 && side<0. ? .0 : 1.);
		EMISSION = vec3(.62,.73,.72)*shine*.44;
	} else {
		float height = UV2.y;
		float wrist = abs(UV2.x-.671);
		float elbow = abs(UV2.x-.44);
		float cut = min(wrist,elbow);
		float band = (1.-smoothstep(.001,.0034,cut))*smoothstep(1.32,1.39,height);
		float grime = smoothstep(.68,.86,UV2.x) + 1.-smoothstep(.01,.23,height);
		ivory *= mix(vec3(.87),vec3(.22,.13,.08),clamp(grime*(.2+.82*soil),0.,1.));
		ivory = mix(ivory,coal,band*.89);
	}
	ALBEDO = ivory;
	ROUGHNESS = clamp(rough,.21,1.);
	SPECULAR = spec;
	NORMAL_MAP = texture(surface_n,atlas*1.21).rgb;
	NORMAL_MAP_DEPTH = .065 + .31*chip;
}