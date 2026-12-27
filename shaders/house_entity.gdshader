shader_type spatial;
render_mode cull_disabled;

// Материалы Дома. UV2.x — уцелевший узор, COLOR.g — затенение, UV2.y — подвижность лоскутов.
// На лице UV2 хранит величину сдвига уголков рта и маску сухой кожи.
uniform float smile : hint_range(0.0, 1.0) = 0.0;
// Нормаль и расстояние до плоскости тайника. Вне этой сцены затенение выключено.
uniform vec4 threshold = vec4(0.,0.,0.,1.);
varying float depth_from_door;
uniform int region = 0;
uniform sampler2D face_map : source_color, filter_linear_mipmap;
uniform sampler2D face_bump : hint_normal, filter_linear_mipmap;
uniform sampler2D paper : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D chalk : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D flakes : hint_normal, filter_linear_mipmap, repeat_enable;

void vertex() {
	depth_from_door = dot(threshold, MODEL_MATRIX * vec4(VERTEX, 1.0));
	if (region == 0) {
		VERTEX.y += 0.017 * UV2.x * smile;
	}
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
		// Прожилки и трещины следуют развёртке, включая поворот головы.
		vec2 warp = texture(flakes, st * 1.17).xy - vec2(.5);
		float age = texture(chalk, st * 2.18 + .026 * warp).r;
		float fissure = (1.0 - smoothstep(.003, .019 + fwidth(age), abs(age - .126)))
			* smoothstep(.09,.26,dust.r) * UV2.y;
		tone *= mix(vec3(1.),vec3(.47,.35,.31),fissure);
		tone *= mix(vec3(.98,.94,.94),vec3(.68,.59,.64),smoothstep(.38,.73,speck)*UV2.y);
		vec3 bump = texture(face_bump, UV).rgb;
		bump.xy += (detail.xy-.5) * .34 + vec2(.15,-.12)*fissure;
		NORMAL_MAP = bump;
		NORMAL_MAP_DEPTH = .88;
		r = mix(.64,.33,max(enamel,1.-smoothstep(.005,.042,lum)));
	} else if (region == 1) {
		vec3 skin = mix(vec3(.14,.109,.09),vec3(.29,.249,.233),smoothstep(.28,1.1,stain));
		float vein = 1. - smoothstep(.0,.026,abs(speck-.165));
		tone = skin * mottling * mix(vec3(.83,.85,.87),vec3(.42,.46,.51),vein*.67);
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
		tone *= .94 + .06 * sin(st.y * 1290.) * cos(st.x * 1310.);
		NORMAL_MAP = detail;
		NORMAL_MAP_DEPTH = .34;
		r = .89;
		spec = .23;
	} else if (region == 3) {
		tone = mix(vec3(.036,.022,.018),vec3(.15,.111,.076),stain*.72) * mottling;
		r = .34;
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
	float occlusion = smoothstep(.015, .22, depth_from_door);
	if (region == 0 || region == 4) {
		occlusion = smoothstep(-.09, .032, depth_from_door);
	}
	ALBEDO = tone * COLOR.g * occlusion;
	ROUGHNESS = r;
	SPECULAR = spec * occlusion;
}
