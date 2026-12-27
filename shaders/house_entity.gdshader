shader_type spatial;
render_mode cull_disabled;

// Материалы Дома. UV2.x — уцелевший узор, COLOR.g — затенение, UV2.y — подвижность лоскутов.
uniform int region = 0;
uniform sampler2D face_map : source_color, filter_linear_mipmap;
uniform sampler2D face_bump : hint_normal, filter_linear_mipmap;
uniform sampler2D paper : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D chalk : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D flakes : hint_normal, filter_linear_mipmap, repeat_enable;

void vertex() {
	if (region == 2) {
		float wave = sin(UV.x * 24.0 + TIME * 1.43) + sin(UV.y * 8.2 + TIME * .77);
		VERTEX.xz += UV2.y * vec2(.008 * wave, .012 * sin(TIME + UV.x * 17.));
	}
}
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec2 st = UV;
	vec3 tone = vec3(.1);
	float r = .75;
	float spec = .32;
	vec3 detail = texture(flakes, st * 2.77).rgb;
	vec3 dust = texture(chalk, st * 1.42).rgb;
	float stain = clamp(dust.r * 3.4, .12, 1.28);
	float speck = texture(chalk, st * 6.54).r;
	float mottling = clamp(.33 + stain * .65 + speck * .82, .34, 1.36);
	if (region == 0) {
		vec3 c = texture(face_map, UV).rgb;
		float lum = dot(c, vec3(.25,.66,.09));
		float enamel = smoothstep(.04,.18,c.r-c.b) * smoothstep(.1,.31,c.r);
		vec3 pallor = (c * .37 + lum * vec3(.82,.75,.71)) * (1.0 + smoothstep(.018,.26,lum) * .65);
		tone = mix(pallor,c*vec3(.94,.83,.67),enamel) * mottling;
		vec3 bump = texture(face_bump, UV).rgb;
		bump.xy += (detail.xy-.5) * .29;
		NORMAL_MAP = bump;
		NORMAL_MAP_DEPTH = .88;
		r = mix(.64,.33,max(enamel,1.-smoothstep(.005,.042,lum)));
	} else if (region == 1) {
		vec3 skin = mix(vec3(.14,.109,.09),vec3(.29,.249,.233),smoothstep(.28,1.1,stain));
		tone = skin * mottling * .8;
		NORMAL_MAP = detail;
		NORMAL_MAP_DEPTH = .28;
		r = .6;
	} else if (region == 2) {
		// Дамаст старых обоев просвечивает сквозь изношенную ткань.
		vec3 print_c = texture(paper,st * vec2(2.35,1.175)).rgb;
		float rag = smoothstep(.56, .99, UV2.x + (dust.r-.21)*1.85 + (speck-.24)*.75);
		vec3 weave = vec3(.026,.024,.024)*(.49+stain*.69);
		vec3 pulp = mix(print_c,vec3(dot(print_c,vec3(.3,.56,.14))),.64)*vec3(.46,.38,.33)+vec3(.018,.013,.011);
		tone = mix(weave, pulp, min(.92,rag+.14*UV2.x)) * mottling;
		NORMAL_MAP = detail;
		NORMAL_MAP_DEPTH = .34;
		r = .89;
		spec = .23;
	} else if (region == 3) {
		tone = vec3(.071,.047,.029) * mottling;
		r = .44;
	} else {
		tone = vec3(.002,.0018,.0024);
		r = .125;
		spec = .78;
		// Блик узкого окна на чёрном стекле.
		vec3 n = normalize(NORMAL);
		vec2 q = (n.xy - vec2(.23,.31)) * vec2(9.,6.);
		float pane = (1.-smoothstep(.67,1.,max(abs(q.x),abs(q.y)))) * smoothstep(.015,.13,min(abs(q.x),abs(q.y)));
		EMISSION = vec3(.17,.20,.23)*pane;
	}
	ALBEDO = tone * COLOR.g;
	ROUGHNESS = r;
	SPECULAR = spec;
}