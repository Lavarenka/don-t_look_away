shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform sampler2D specter : source_color, filter_linear_mipmap, repeat_disable;
uniform float weight = 0.0;
uniform bool shadow = false;
uniform float offset = 0.0;

void fragment() {
	vec2 uv = UV;
	uv.x += offset;
	if (shadow) {
		vec4 shade = textureLod(specter, uv, 3.7);
		ALBEDO = vec3(0.0003,0.0006,0.001);
		float rim = smoothstep(0.0,0.16,min(UV.y,1.0-UV.y)) * smoothstep(0.0,0.16,min(UV.x,1.0-UV.x));
		ALPHA = weight * rim * (0.066 + 0.86*shade.a);
		ALBEDO += vec3(0.36,0.49,0.74) * (0.066*(1.0-shade.a)/(0.066+0.86*shade.a));
	} else {
		vec4 face = texture(specter, uv);
		float pale = dot(face.rgb, vec3(0.3,0.6,0.1));
		ALBEDO = vec3(0.76,0.92,1.12)*pale;
		ALPHA = weight * face.a * (1.0-smoothstep(0.175,0.29,uv.y));
	}
}
