shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D visage : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 windows = vec3(1.0, 0.0, 0.0);
uniform float reveal : hint_range(0.0,1.0) = 0.0;
uniform float lamp = 1.0;

void fragment() {
	// Red is the arched window, green and blue the two downstairs windows.
	float power = dot(COLOR.rgb, windows);
	vec3 glass = vec3(0.021,0.033,0.052);
	vec3 fire = vec3(2.85,1.22,0.27);
	if (COLOR.r > 0.5) {
		vec2 uv = UV;
		vec2 d = abs(uv - vec2(0.5,0.54));
		float crossbar = 1.0 - smoothstep(0.022,0.049,min(d.x,d.y));
		float edge = 1.0 - 0.58*smoothstep(0.3,0.56,length(d));
		fire *= 0.59 * edge;
		glass = mix(glass, fire, power) * (1.0-0.96*crossbar);
		// The muntins go black with the candle. The smile comes forward from inside.
		vec2 face_uv = (uv - 0.5) * mix(1.44,0.96,reveal) + vec2(0.5,0.46);
		vec3 face = texture(visage,face_uv).rgb;
		glass = mix(glass, face*vec3(2.35,2.12,1.89)*edge, reveal);
	} else {
		glass = mix(glass, fire, power);
	}
	ALBEDO = glass * lamp;
}
