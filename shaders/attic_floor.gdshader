shader_type spatial;
// Четыре части настила должны совпадать и у проёма люка.
uniform sampler2D oak : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm : filter_linear_mipmap, repeat_enable;
varying vec2 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment() {
	vec2 p = world + vec2(0.,36.);
	vec2 uv = p * vec2(0.39,0.44);
	vec3 color = texture(oak,uv).rgb;
	vec3 channels = texture(arm,uv).rgb;
	float mottling = texture(arm,p*0.145 + vec2(.41,.33)).g;
	float track = abs(p.x-0.36*sin(p.y*0.76)+0.72*(mottling-.5));
	float worn = 1.0-smoothstep(.35,1.65,track);
	float corner = clamp(min(5.-abs(p.x),7.-abs(p.y)),0.,1.);
	vec2 post = abs(p)-vec2(1.6,0.);
	post.y = min(abs(post.y-4.2),abs(p.y-.2));
	float foot = smoothstep(.0,.26,length(max(abs(post)-.08,vec2(0.))));
	float shade = (.42+.58*corner)*(.33+.67*foot);
	ALBEDO = color * vec3(.76,.69,.61) * shade * (.66+.48*mottling+.13*worn);
	NORMAL_MAP = texture(relief,uv).rgb;
	NORMAL_MAP_DEPTH = .85;
	ROUGHNESS = clamp(.31+.54*channels.g+.14*mottling-.2*worn,.36,.94);
	SPECULAR = .29;
	AO = channels.r;
}
