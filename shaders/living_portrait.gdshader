shader_type spatial;

// Координаты в метрах внутри исходных рам. UV самого атласа мебели не меняются.
uniform sampler2D original : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D turn : source_color, filter_linear_mipmap, repeat_disable;
uniform bool oval = false;
uniform float amount = 0.0;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xy;
}

vec4 pose(vec2 uv, float index) {
	return texture(turn, vec2((index + clamp(uv.x, 0.008, 0.992)) / 8.0, uv.y));
}

void fragment() {
	vec3 src = texture(original, UV).rgb;
	vec2 xy = pos / (oval ? vec2(0.115, 0.16) : vec2(0.113, 0.158));
	// На второй фотографии проступает пустой, выцветший фон.
	float radius = oval ? length(xy) : length(pow(abs(xy), vec2(3.0)));
	float grain = fract(52.982 * fract(dot(floor(pos*2031.0), vec2(0.06711,0.00583))));
	vec3 paper = mix(vec3(0.014,0.019,0.015), vec3(0.105,0.093,0.066),
			smoothstep(-0.8,0.9, -xy.y + 0.08*sin(xy.x*9.0) + 0.11*grain));
	paper *= (1.1 - 0.41*min(radius,1.0)) * (0.87 + 0.26*grain);
	float mask = 1.0 - smoothstep(0.82,1.0,radius);
	if (oval) {
		ALBEDO = mix(src, paper, mask*smoothstep(0.0,1.0,amount));
	} else {
		float frame = 6.0*amount;
		vec2 uv = xy * vec2(-0.5,-0.5) + 0.5;
		vec4 figure = mix(pose(uv,floor(frame)), pose(uv,ceil(frame)),fract(frame));
		float ink = dot(figure.rgb, vec3(0.3,0.6,0.1));
		vec3 tint = vec3(1.0,0.79,0.58) * (0.006 + sqrt(ink)*0.47) * (0.82+0.32*grain);
		ALBEDO = mix(src,mix(paper,tint,figure.a),mask);
		float face = 1.0-smoothstep(0.17,0.34,length(uv-vec2(0.58,0.32)));
		EMISSION = vec3(0.15,0.19,0.23)*sqrt(ink)*face*figure.a*mask*(0.15+0.85*amount);
	}
	ROUGHNESS = mix(0.33,0.76,mask);
	SPECULAR = mix(0.46,0.17,mask);
}
