shader_type spatial;
uniform sampler2D reflection : source_color,filter_linear,repeat_disable;
uniform sampler2D wear : filter_linear_mipmap;
void fragment(){
	vec2 uv=vec2(1.0-UV.x,UV.y);
	float stain=texture(wear,uv*vec2(0.72,1.37)).g;
	float scratch=texture(wear,uv*vec2(4.5,8.9)).g;
	vec2 d=min(uv,1.0-uv)*vec2(0.8,1.62);
	float silver=smoothstep(0.002,0.042,min(d.x,d.y)+0.085*(stain-0.58)+0.032*(scratch-0.54));
	vec3 im=texture(reflection, uv+vec2(stain-0.5,scratch-0.5)*0.0023).rgb;
	ALBEDO=mix(vec3(0.055,0.043,0.024),vec3(0.019,0.027,0.024),silver)*(0.28+stain);
	EMISSION=im*vec3(0.68,0.78,0.76)*silver*(0.69+0.34*stain);
	SPECULAR=0.047;
	ROUGHNESS=0.48+0.28*stain;
}