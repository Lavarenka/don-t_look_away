shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
void vertex() {
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
	MODELVIEW_MATRIX=MODELVIEW_MATRIX*mat4(vec4(length(MODEL_MATRIX[0].xyz),0.,0.,0.),
		vec4(0.,length(MODEL_MATRIX[1].xyz),0.,0.),vec4(0.,0.,1.,0.),vec4(0.,0.,0.,1.));
}
void fragment() {
	float a=1.-smoothstep(.03,.5,length(UV-.5));
	ALBEDO=COLOR.rgb*.064;
	ALPHA=a*a*COLOR.a*.58;
}
