shader_type spatial;
render_mode depth_draw_never;
uniform sampler2D specter : source_color, filter_linear_mipmap, repeat_disable;
uniform float presence = 0.0;
uniform vec3 behind;
uniform float crt_gain = 0.0;

void fragment() {
	// Пересечение отражённого луча с плоскостью экрана, в том числе при открывании створок.
	vec3 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float travel = (p.x + 2.322) / max(-ray.x, 0.001);
	vec2 image = p.zy + ray.zy * travel - vec2(-3.002, 1.33);
	float haze = 1.0 - smoothstep(0.55, 1.38, length(image / vec2(0.36, 0.25)));
	vec2 extents = abs(image / vec2(0.25, 0.19));
	float tube = 1.0 - smoothstep(0.72, 1.19, length(max(extents - 0.31, vec2(0.0))) + 0.31);
	float edge = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.18, 0.235, 0.221);
	ROUGHNESS = 0.13;
	SPECULAR = 0.46;
	EMISSION = vec3(0.36, 0.53, 0.75) * (0.08 * haze + 0.28 * tube) * crt_gain;
	ALPHA = 0.14 + 0.28 * edge + 0.09 * haze * min(crt_gain, 1.0);
	if (presence > 0.0 && ray.x < -0.05) {
		// Отражение остаётся в одной точке за спиной при движении камеры.
		vec3 hit = p + ray * ((behind.x - p.x) / ray.x) - behind;
		vec2 uv = vec2(0.5 - hit.z / 0.9, (1.75 - hit.y) / 1.8);
		vec4 girl = texture(specter, uv);
		float mask = presence * girl.a * smoothstep(0.0,0.045,min(uv.y,1.0-uv.y));
		ALBEDO *= 1.0 - mask;
		SPECULAR *= 1.0 - 0.9*mask;
		EMISSION = mix(EMISSION, vec3(0.66,0.84,1.0)*dot(girl.rgb,vec3(0.3,0.6,0.1)),mask);
		ALPHA = mix(ALPHA,0.94,mask);
	}
}
