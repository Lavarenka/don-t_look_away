shader_type spatial;
uniform float flame = 1.;
uniform sampler2D stain;
void fragment() {
	vec2 p=UV;
	float patina=texture(stain,p*.66).r;
	float side=abs(p.x-.5);
	float curtain=smoothstep(.24,.31,side+.036*sin(10.*p.y+TIME*.57)+.02*sin(22.*p.y));
	float fabric=.26+.18*sin(64.*p.x+3.*p.y);
	float frame=1.-smoothstep(.011,.022,abs(p.x-.5));
	frame=max(frame,1.-smoothstep(.011,.02,abs(p.y-.5)));
	float light=(1.-.92*frame)*mix(1.,fabric,curtain)*(.48+.62*patina);
	float edge=smoothstep(.0,.09,min(min(p.x,1.-p.x),min(p.y,1.-p.y)));
	ALBEDO=vec3(.026,.033,.045);
	ROUGHNESS=.31;
	EMISSION=vec3(1.,.39,.108)*light*flame*(.46+.54*edge);
}
