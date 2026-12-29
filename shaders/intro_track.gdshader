shader_type spatial;
uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D duff : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D duff_n : hint_normal, filter_linear_mipmap_anisotropic;

float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}
float field(vec2 p) {
	vec2 a = floor(p);
	vec2 b = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(hash(a),hash(a+vec2(1,0)),b.x),
			mix(hash(a+vec2(0,1)),hash(a+vec2(1)),b.x),b.y);
}
void fragment() {
	// UV in metres along the bending centre line. Edge breakup and wheel tracks
	// share one surface so the ditch never intersects a second plane.
	vec2 p = UV;
	float broad = field(p * vec2(.88,.35));
	float grit = field(p*6.3);
	float edge = abs(p.x) + (broad-.5)*.8 + (grit-.5)*.28;
	float road = (1.0-smoothstep(1.64,2.68,edge))*smoothstep(-267.,-264.,p.y);
	float track = abs(abs(p.x-.18+.085*sin(p.y*.8))-.81);
	float rut = 1.0 - smoothstep(.085,.33,track+.065*grit);
	float wet = field(p*vec2(2.6,.83))*.34+broad*.62+grit*.08+rut*.165;
	float pool = smoothstep(.67,.735,wet)*road;
	vec2 st=p*vec2(.32,.27);
	vec2 moss=p*.36;
	vec3 g=texture(gravel,st).rgb;
	vec3 f=texture(duff,moss).rgb;
	vec3 soil=mix(f*vec3(.56,.63,.59),g*vec3(.41,.36,.32),road);
	ALBEDO=soil*(.55+.55*broad)*mix(1.,.58,rut*road)*mix(1.,.26,pool);
	vec2 n=mix(texture(duff_n,moss).rg,texture(gravel_n,st).rg,road)*2.-1.;
	vec2 rain=texture(gravel_n,p*1.35+vec2(.018,.056)*TIME).rg*2.-1.;
	NORMAL_MAP=vec3(.5+.5*mix(n*.76,rain*.115,pool),1.);
	ROUGHNESS=mix(.89,.53,road)-.10*road*rut;
	ROUGHNESS=mix(ROUGHNESS,.19,pool);
	SPECULAR=mix(.28,.65,pool);
	// Overcast skylight at grazing angles in the flooded ruts.
	float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	EMISSION=vec3(.014,.022,.031)*pool*fresnel*(.68+.45*rain.y)*(.16+.94*grit);
}
