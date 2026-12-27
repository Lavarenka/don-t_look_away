shader_type spatial;
// У модели Веры RGB вершин хранит координаты в области лица в исходной позе.
// A задаёт свободу движения концов прядей и шлейфа. Маски следуют за скелетом.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D orm_tex : hint_roughness_g, filter_linear_mipmap;      // G — шероховатость
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.8, 0.78, 0.78, 1.0);
uniform float pallor = 0.5;        // мертвенная бледность кожи
uniform float sway = 1.0;          // колыхание волос и подола
uniform float rim = 0.05;          // холодный ореол
uniform float dread = 0.0;         // 0..1 — «нагнетание»: темнеет, ореол ярче (крик, бросок)
varying vec3 rest_face;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float hair_of(vec3 c) {
	float mx = max(c.r, max(c.g, c.b)); float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.001);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	return (1.0 - smoothstep(0.1, 0.27, sat)) * smoothstep(0.14, 0.42, lum);
}

void vertex() {
	rest_face = COLOR.rgb * vec3(.232, .37, .28) + vec3(-.13, 1.47, .33);
	float phase = VERTEX.x * 14.0 + VERTEX.z * 9.0;
	VERTEX.xz += vec2(sin(TIME * 1.13 + phase), cos(TIME * .87 + phase)) * .008 * COLOR.a * sway;
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	float mx = max(c.r, max(c.g, c.b)); float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.001);
	vec3 p = rest_face;
	float face = smoothstep(.385, .47, p.z) * smoothstep(1.47, 1.55, p.y);
	float hair = hair_of(c) * (1.0 - face);
	float skin = max(face, smoothstep(.13, .31, lum) * smoothstep(.1, .24, sat)) * (1.0 - hair);
	float blood = smoothstep(.43, .71, sat) * smoothstep(1.5, 2.1, c.r / max(.003, c.g)) * skin;
	float cloth = clamp(1.0 - hair - skin, 0.0, 1.0);
	// кожа — серо-синюшная, с трупными пятнами
	float liv = vnoise(UV * 41.0) * 0.6 + vnoise(UV * 113.0) * 0.4;
	vec3 dead = mix(vec3(lum), vec3(0.66, 0.7, 0.76) * lum * 1.15, 0.6);
	dead = mix(dead, dead * vec3(0.6, 0.52, 0.66), smoothstep(0.55, 0.8, liv) * 0.6);
	c = mix(c, dead, skin * pallor);
	// лохмотья — сырые пятна темнее
	float damp = smoothstep(0.45, 0.75, vnoise(UV * 17.0 + 5.3));
	c = mix(c, c * vec3(0.7, 0.68, 0.64), cloth * damp * 0.55);
	// седые космы — чуть желтоватые, грязные
	c = mix(c, c * vec3(0.92, 0.9, 0.82), hair * 0.6);
	c = mix(c, c * vec3(0.6, 0.35, 0.33), blood * 0.4);
	// Углубить тени внутри рта, не затеняя кончик носа.
	float throat = (1.0 - smoothstep(.489, .524, p.z)) * face *
		(1.0 - smoothstep(.030, .049, length((p.xy - vec2(-.014, 1.6)) * vec2(.91, 1.45))));
	c *= 1.0 - .86 * throat;
	vec2 eye_center = p.x < -.016 ? vec2(-.057, 1.691) : vec2(.025, 1.695);
	vec2 delta = (p.xy - eye_center) / .0091;
	float d = length(delta);
	float eye = (1.0 - smoothstep(.78, 1.14, d)) * face;
	float pupil = smoothstep(.23, .37, d) * (.74 + .26 * smoothstep(.42, .69, d));
	float catchlight = (1.0 - smoothstep(.04, .165, length(delta - vec2(.25,.33)))) * eye;
	c = mix(c, vec3(.56,.62,.61) * (.36 + lum * .54) * pupil, eye * .61);
	ALBEDO = c * tint.rgb * (1.0 - dread * .24);
	float r = texture(orm_tex, UV).g;
	r = mix(.62 + .24 * r, .52 + .18 * r, skin);
	r = mix(r, .49, hair);
	r = mix(r, .38, blood);
	r = mix(r, .22, eye);
	ROUGHNESS = r;
	SPECULAR = mix(.32, .58, eye);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = mix(.86, .35, eye);
	BACKLIGHT = vec3(.16, .13, .115) * (cloth * .24 + hair * .48);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(.42,.54,.69) * fr * (rim * .55 + dread * .04)
		+ vec3(.65,.8,.9) * ((.019 + .055 * dread) * eye * pupil + .48 * catchlight);
}
