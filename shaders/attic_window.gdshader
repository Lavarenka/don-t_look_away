shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D grime : filter_linear_mipmap, repeat_enable;
varying vec2 pane;
void vertex(){
	pane = (MODEL_MATRIX*vec4(VERTEX,1.)).xy-vec2(0.,2.75);
}
void fragment(){
	vec2 p = pane;
	float dirt = texture(grime,p*1.9).r;
	float wash = texture(grime,p*vec2(5.8,.52)+vec2(.0,TIME*.048)).r;
	float cloud = texture(grime,p*.51+vec2(TIME*.007,.15)).r;
	float edge = 1.-smoothstep(.26,.425,length(p)+.045*(dirt-.5));
	float light = (.14+.86*edge)*(.28+cloud*.68)*(.52+.39*wash+.37*dirt);
	ALBEDO = mix(vec3(.15,.28,.34),vec3(.86,1.32,1.55),smoothstep(-.38,.31,p.y)) * light;
}