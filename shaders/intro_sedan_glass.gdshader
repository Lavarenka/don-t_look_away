shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
uniform mat4 to_body;
uniform float blade;
varying vec3 panel;
varying vec3 face;
void vertex(){
	panel=(to_body*vec4(VERTEX,1.)).xyz;
	face=normalize(mat3(to_body)*NORMAL);
}
float seed(vec2 p) {
	vec3 n=fract(p.xyx*vec3(.1031,.103,.0973));
	n+=dot(n,n.yzx+33.33);
	return fract((n.x+n.y)*n.z);
}
void fragment(){
	vec2 p=vec2(abs(face.x)>.65 ? panel.z : panel.x, panel.y);
	vec2 cell=p*vec2(70.,61.);
	vec2 index=floor(cell);
	float r=seed(index);
	vec2 uv=fract(cell)-.2-.6*vec2(r,seed(index+17.));
	float size=.06+r*.135;
	float bead=(1.-smoothstep(size,size+.10,length(uv)))*smoothstep(.21,.7,r);
	// Water on the side windows runs at a different rate in each channel.
	float x=p.x*32.+sin(p.y*26.+p.x*4.)*.045;
	float phase=seed(vec2(floor(x),1.));
	float drip=fract(p.y*1.7+TIME*(.09+.21*phase)+phase*7.);
	float trail=(1.-smoothstep(.01,.05,abs(fract(x)-.5)))*(1.-smoothstep(0.,.4,drip))*step(.65,phase);
	float swept=0.;
	if(panel.z<-.56 && abs(face.z)>.66){
		vec2 v=vec2(panel.x-(panel.x<.06?-.19:.311),(1.698-panel.y)*1.2);
		float a=atan(v.x,v.y);

		swept=(1.-smoothstep(.347,.365,length(v)))*smoothstep(.115,.13,length(v))
			*(1.-smoothstep(.75,.78,abs(a+.14)))*(.76+.24*exp(-abs(blade-a)*6.));
	}
	bead*=1.-swept;
	trail*=1.-swept;
	float edge=1.-abs(dot(VIEW,NORMAL));
	ALBEDO=vec3(.021,.048,.065);
	SPECULAR=.65;
	ROUGHNESS=.105+trail*.18;
	EMISSION=vec3(.028,.05,.062)*(.08+edge*.32+bead*.81+trail*.32);
	ALPHA=clamp(.25+edge*.31+bead*.26+trail*.26,.0,.90);
}
