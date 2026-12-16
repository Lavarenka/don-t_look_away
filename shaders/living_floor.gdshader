shader_type spatial;
// Сохраняем исходный рисунок ёлочки и швы. Износ проходит через все четыре модуля.
uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_tex : filter_linear_mipmap;
uniform mat4 rug_inverse;
uniform float crt_gain = 0.0;
uniform bool cinema = false;
varying vec2 floor_pos;

void vertex() {
	floor_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float box_shade(vec2 p, vec2 half_size, float softness) {
	return 1.0 - smoothstep(0.0, softness, length(max(abs(p) - half_size, vec2(0.0))));
}

void fragment() {
	vec2 p = floor_pos;
	vec3 base = texture(base_tex, UV).rgb;
	vec3 n = texture(normal_tex, UV).rgb;
	float r = texture(rough_tex, UV).r;
	// Повторное использование карты шероховатости на другом масштабе.
	float wear = texture(rough_tex, p * 0.38 + vec2(0.27,0.56)).r;
	float trail = 1.0 - smoothstep(0.12, 0.95, abs(p.x - 0.62 - 0.22 * sin(p.y * 1.7)));
	float lacquer = smoothstep(0.18, 0.81, wear * 0.58 + trail * 0.52);
	// Мелкие засечки поперёк волокон в проходе к двери.
	vec2 scuff = vec2(dot(p, vec2(0.83, 0.56)), dot(p, vec2(-0.56, 0.83)));
	float cut = texture(rough_tex, scuff * vec2(0.16, 3.2)).r;
	float scratch = smoothstep(0.61, 0.79, cut) * trail * smoothstep(0.26, 0.56, wear);
	float seam = smoothstep(0.06, 0.29, length(n.xy - 0.5));
	base *= mix(vec3(0.87,0.78,0.70), vec3(1.21,1.09,0.98), lacquer);
	base *= 1.0 - 0.34 * seam;
	base += vec3(0.036, 0.027, 0.018) * scratch;

	// Мягкая контактная тень под неподвижной мебелью без дополнительных источников света.
	float d = min(2.86 - abs(p.x), 2.86 - abs(p.y + 3.0));
	float occ = 0.31 * (1.0 - smoothstep(0.0, 0.22, d));
	occ += 0.65 * box_shade(p - vec2(1.75,-0.62), vec2(0.89,0.39), 0.18);
	occ += 0.61 * box_shade(p - vec2(2.63,-3.0), vec2(0.29,0.81), 0.18);
	occ += 0.49 * box_shade(p - vec2(-2.53,-3.0), vec2(0.20,0.46), 0.20);
	occ += 0.53 * box_shade(p - vec2(1.55,-5.53), vec2(0.58,0.23), 0.21);
	occ += 0.48 * (1.0 - smoothstep(0.08, 0.46, distance(p,vec2(-1.2,-4.6))));
	occ += 0.70 * (1.0 - smoothstep(0.13, 0.26, distance(p,vec2(-2.45,-5.4))));
	vec2 rug = (rug_inverse * vec4(p.x,0.0,p.y,1.0)).xz;
	occ += 0.36 * box_shade(rug, vec2(1.246,0.80), 0.06);
	// Полоса от дверей к дивану, вытертые края лака вокруг ковра.
	float path = smoothstep(0.19, 0.71, wear) * (1.0 - smoothstep(0.06,0.57,abs(p.x - 0.38 + 0.12*sin(p.y*2.8))));
	float fringe = 1.0 - smoothstep(0.01,0.23,abs(max(abs(rug.x)-1.27,abs(rug.y)-0.82)));
	base *= mix(vec3(1.0), vec3(1.29,1.26,1.24), (path + fringe*0.63) * (0.42+cut));
	occ += 0.51 * (1.0 - smoothstep(0.21, 0.56, distance(p, vec2(-0.3,-3.0))));
	ALBEDO = base * (1.0 - min(occ,0.86));
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 1.17;
	ROUGHNESS = clamp(0.19 + 0.34*r + 0.28*lacquer + 0.13*scratch, 0.27,0.9);
	SPECULAR = 0.36;
	if (cinema) {
		vec2 grain = vec2(scuff.x, scuff.y * 6.0);
		float scuffs = texture(rough_tex, grain * 0.91).r;
		vec2 pores = texture(normal_tex, p * 2.8).rg - 0.5;
		NORMAL_MAP.xy += 0.14 * pores;
		ROUGHNESS = clamp(0.145 + 0.29*r + 0.20*lacquer + 0.18*scratch + 0.13*scuffs, 0.22, 0.82);
		SPECULAR = 0.46;
	}
	// Размытый отсвет кинескопа вне кадра и на профилях без SSR.
	if (crt_gain > 0.0) {
		vec3 eye = CAMERA_POSITION_WORLD;
		vec2 hit = mix(eye.xz, vec2(-2.322,-3.002), eye.y / max(0.1, eye.y+1.33));
		vec2 diff = (p - hit + (n.rg - 0.5) * 0.5) / vec2(0.55,0.32);
		float glint = exp(-dot(diff,diff)) * (1.0 - min(1.0,occ)) * (1.0-ROUGHNESS);
		EMISSION = vec3(0.024,0.038,0.060) * glint * crt_gain * (0.45 + wear);
	}
	ROUGHNESS = clamp(ROUGHNESS - 0.085*path + 0.06*fringe, 0.24,0.92);
}
