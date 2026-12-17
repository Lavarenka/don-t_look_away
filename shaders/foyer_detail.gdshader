shader_type spatial;
render_mode cull_disabled;

// Blender stores linear dye colour and baked contact shadows in COLOR.
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D oxidation : filter_linear_mipmap;
uniform sampler2D fibre : filter_linear_mipmap;
uniform int finish;
instance uniform vec3 pin_offset = vec3(0.);
varying vec3 local_pos;
varying vec3 face;

void vertex() {
	if(finish==6){
		float pull=1.0-smoothstep(.22,.51,VERTEX.x);
		VERTEX+=pull*pin_offset;
		VERTEX.y+=pull*(1.-pull)*pin_offset.z;
	}
	local_pos=VERTEX;
	face=NORMAL;
}

void fragment(){
	vec3 n=abs(face);
	vec2 surface=n.z>max(n.x,n.y)?local_pos.xy:(n.x>n.y?local_pos.zy:local_pos.xz);
	vec3 tint=COLOR.rgb;
	vec2 map=surface*2.7;
	vec3 patina=texture(oxidation,map).rgb;
	float grain_height=patina.g;
	float mottled=clamp((patina.g-0.55)*2.8+0.48,0.,1.);
	float depth=0.00038;
	ROUGHNESS=0.65;
	if(finish==0){
		// Cut along the rail, across the vertical stiles.
		vec2 board=(UV.x>0.5?surface:surface.yx)*vec2(.48,1.27);
		vec3 pattern=texture(grain,board+vec2(.01,.124)).rgb;
		float g=dot(pattern,vec3(0.3,0.58,0.12));
		tint*=clamp(g*4.6+0.32,0.34,1.8)*mix(.74,1.14,mottled);
		ROUGHNESS=clamp(.33+.22*mottled+.17*g,.31,.71);
		grain_height=g*1.4+patina.g*.12;
		depth=.00079;
	}else if(finish==1){
		float warp=texture(fibre, surface*3.8).r;
		float stripe=sin((surface.y+abs(fract(surface.x*180.)-.5)*.006)*1030.);
		float fade=1.-smoothstep(.0007,.005,length(fwidth(surface)));
		tint*=mix(.85,1.19,mottled)*(1.+.09*stripe*fade+.48*(warp-.5));
		// Woven checks, filtered down before the weave is smaller than a pixel.
		vec2 weave=abs(fract(surface*vec2(22.0,20.0)+.04*sin(local_pos.z*43.0))-.5);
		float check=1.0-smoothstep(.014,.047,min(weave.x,weave.y));
		float vis=1.0-smoothstep(.001,.006,length(fwidth(surface)));
		tint*=.83+.13*check*vis;
		ROUGHNESS=.93;
		SPECULAR=.19;
		RIM=.15;
		RIM_TINT=.8;
		grain_height=warp+.12*stripe*fade;
		depth=.00041;
	}else if(finish==2 || finish==6){
		float worn=clamp((mottled-.3)*2.,0.,1.);
		tint*=mix(vec3(.41,.34,.27),vec3(1.21,1.09,.93),worn)*patina.r;
		METALLIC=.46;
		ROUGHNESS=.37+.31*(1.-worn);
		depth=.00086;
	}else if(finish==3){
		float pores=texture(oxidation,map*4.).g;
		tint*=.56+.58*mottled+.26*pores;
		ROUGHNESS=.37+.26*pores;
		grain_height=pores;
	}else if(finish==4){
		float chipped=(1.-smoothstep(.34,.59,patina.g))*(1.-smoothstep(.47,.89,patina.r));
		tint=mix(tint*(.65+.52*mottled),vec3(.126,.054,.022),chipped);
		tint*=.67;
		METALLIC=.13;
		SPECULAR=.18;
		ROUGHNESS=.59+.21*mottled;
		depth=.00072;
	}else{
		ROUGHNESS=.48;
		SPECULAR=.16;
		tint*=.55+.23*mottled;
		depth=.00006;
	}
	ALBEDO=tint;
	vec3 ax=dFdx(VERTEX),ay=dFdy(VERTEX);
	vec3 a=cross(ay,NORMAL),b=cross(NORMAL,ax);
	float det=dot(ax,a);
	vec3 slope=dFdx(grain_height)*a+dFdy(grain_height)*b;
	NORMAL=normalize(NORMAL-depth*sign(det)*slope/max(abs(det),1e-10));
}
