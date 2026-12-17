shader_type spatial;
uniform sampler2D base : source_color,filter_linear_mipmap;
uniform float power = 1.0;
varying vec3 p;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz-vec3(1.49,0.95,3.76);
}
void fragment(){
	vec3 col=texture(base,UV).rgb;
	float fabric=smoothstep(0.376,0.407,p.y);
	float rib=pow(abs(cos(atan(p.z,p.x)*13.0)),24.0);
	ALBEDO=col*(1.0-0.26*fabric*rib);
	ROUGHNESS=mix(0.34,0.87,fabric);
	METALLIC=0.54*(1.0-fabric);
	float bloom=1.0-smoothstep(0.014,0.21,abs(p.y-0.56));
	EMISSION=vec3(1.0,0.45,0.14)*(0.25+0.77*bloom)*power*fabric*(1.0-0.19*rib)*smoothstep(0.04,0.5,col.r);
}