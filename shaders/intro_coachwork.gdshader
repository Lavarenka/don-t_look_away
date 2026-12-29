shader_type spatial;
render_mode cull_disabled;
uniform mat4 to_body;
uniform vec3 lacquer : source_color;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
varying vec3 panel;
varying vec3 face;
void vertex() {
	panel = (to_body * vec4(VERTEX,1.)).xyz;
	face = normalize(mat3(to_body)*NORMAL);
}
void fragment() {
	vec3 weight = pow(abs(face),vec3(4.));
	weight /= max(.0001, dot(weight,vec3(1.)));
	vec3 q = panel*vec3(.88,.36,.88);
	vec3 grime = texture(wear,q.zy).rgb*weight.x
		+ texture(wear,q.xz).rgb*weight.y + texture(wear,q.xy).rgb*weight.z;
	float grit=grime.r*.72+grime.g*.28;
	float rim=min(abs(panel.z-1.425),abs(panel.z+2.073));
	float spatter = .18*exp(-rim*1.6) + grit*.44;
	float mud = (1.-smoothstep(.38,.79,panel.y-spatter+.15)) * smoothstep(.23,.67,grit);
	ALBEDO = mix(lacquer*(.73+.46*grit),vec3(.078,.054,.037)*grit,mud*.91);
	METALLIC=.14;
	ROUGHNESS=mix(.155+.13*grit,.63,mud);
	CLEARCOAT=.84-.7*mud;
	CLEARCOAT_ROUGHNESS=.15+.15*grit;
	SPECULAR=.41;
}
