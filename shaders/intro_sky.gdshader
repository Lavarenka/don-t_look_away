shader_type sky;
render_mode use_half_res_pass;
uniform sampler2D cloud : repeat_enable, filter_linear;
void sky() {
	vec3 d = EYEDIR;
	vec3 moon = normalize(vec3(-.055,.46,-1.));
	float dist = length(d-moon);
	if (AT_HALF_RES_PASS) {
		vec2 p = d.xz / max(.09,d.y+.14);
		float density = textureLod(cloud,p*.21,0.).r*.76 + textureLod(cloud,p*.71,0.).r*.24;
		float gap = smoothstep(.555,.775,density);
		vec3 air = mix(vec3(.025,.043,.071),vec3(.004,.008,.015),smoothstep(.06,.76,d.y));
		COLOR=air*(.27+gap*1.12)+vec3(.123,.186,.25)*exp(-dist*7.6)*(.18+gap);
	} else {
		COLOR=HALF_RES_COLOR.rgb+vec3(.67,.78,.89)*(1.-smoothstep(.035,.037,dist));
	}
}
