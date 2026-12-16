shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Аня v3: волосы — ленты с альфа-текстурой прядей. Цвет вершин: R — от корня (0) к кончику (1), G — случайное число пряди,
// B — нижний плотный слой. Форму и движение даёт физика костей (spirit.gd), здесь — только мелкая дрожь кончиков.
// Нормали у лент сглажены «по объёму» причёски (tools/anya3/s4_prep.py), поэтому для изнанки их не переворачиваем.
#include "res://shaders/anya3.gdshaderinc"
uniform sampler2D strand_tex : hint_default_white, filter_linear_mipmap_anisotropic;   // R — яркость пряди, G — её сухость, A — сами пряди
uniform vec3 base_color : source_color = vec3(0.022, 0.019, 0.020);
uniform float alpha_cut = 0.40;
uniform float sway = 1.0;
uniform bool layered = false;
uniform vec3 collar;
uniform vec3 chest;
uniform vec3 waist;
uniform vec3 shoulder_l;
uniform vec3 shoulder_r;
uniform vec3 elbow_l;
uniform vec3 elbow_r;
uniform vec3 wrist_l;
uniform vec3 wrist_r;
uniform vec3 hair_drag = vec3(0.0);
uniform float lift = 0.0;             // испуг: пряди чуть топорщатся (основной подъём — физикой)
uniform float spec_k = 1.0;           // сила бликов (вид 4: занавесь перед лицом под фонарём не должна седеть — меньше)
varying float v_t;
varying float v_seed;
varying float v_under;

// Находим край капсулы вдоль нормали к груди. Передние пряди остаются
// перед одеждой, задние — за спиной, даже когда голова резко опускается.
float fabric(vec3 p, vec3 n, vec3 a, vec3 b, float radius) {
	vec3 ab = b-a;
	vec3 axis = ab - n*dot(n,ab);
	float t = clamp(dot(p-a,axis)/max(0.0001,dot(axis,axis)),0.0,1.0);
	vec3 v = p-mix(a,b,t);
	float d = dot(v,n);
	float r = length(v-n*d);
	float edge = sqrt(max(0.0,radius*radius-r*r));
	return max(0.0,edge-d) * (1.0-smoothstep(radius-0.006,radius+0.026,r));
}

void vertex() {
	a3_h = VERTEX.y;
	v_t = COLOR.r;
	v_seed = COLOR.g;
	v_under = COLOR.b;
	float ph = COLOR.g * 40.0;
	vec3 w = vec3(sin(TIME * 0.9 + ph + VERTEX.y * 6.0), 0.0, cos(TIME * 0.7 + ph * 1.3 + VERTEX.y * 5.0));
	VERTEX += w * 0.004 * COLOR.r * COLOR.r * sway;
	VERTEX += NORMAL * 0.02 * lift * COLOR.r;
	if (look7) {
		float tail = smoothstep(0.22, 1.0, v_t);
		VERTEX += hair_drag * tail;
		VERTEX.x += 0.003 * sin(8.0*v_t + ph + TIME*1.6) * tail * sway;
		if (layered && collar.y > 0.0) {
			vec3 axis = collar-waist;
			vec3 front = normalize(cross(shoulder_l-shoulder_r,axis));
			vec3 dir = COLOR.a > 0.5 ? front : -front;
			vec3 center = waist + 0.036*front;
			vec3 top = chest + 0.038*front;
			// При сильном наклоне ткань натягивается между плечами и поясом.
			float slope = length(axis.xz)/max(length(axis),0.001);
			float bend = smoothstep(0.43,0.77,slope);
			float push = fabric(VERTEX,dir,center,top,0.164+0.023*bend);
			push = max(push,fabric(VERTEX,dir,top,collar,0.099));
			push = max(push,fabric(VERTEX,dir,shoulder_l,shoulder_r,0.121));
			push = max(push,fabric(VERTEX,dir,shoulder_l,elbow_l,0.11+0.012*bend));
			push = max(push,fabric(VERTEX,dir,shoulder_r,elbow_r,0.11+0.012*bend));
			if (slope > 0.25) {
				// В сгорбленной позе концы достают до юбки и манжет.
				float k = smoothstep(0.25,0.51,slope);
				push = max(push,fabric(VERTEX,dir,center,center-0.32*axis,0.242)*k);
				float sleeve = max(fabric(VERTEX,dir,elbow_l,mix(elbow_l,wrist_l,0.76),0.105),
					fabric(VERTEX,dir,elbow_r,mix(elbow_r,wrist_r,0.76),0.105));
				push = max(push,min(sleeve,0.11)*k);
			}
			float root = smoothstep(0.03,0.17,UV.y);
			VERTEX += dir * min(push,0.58) * root;
		}
	}
	VERTEX = a3_tv_exit(VERTEX, MODEL_MATRIX);
}

void fragment() {
	if (near_cut > 0.0 && length(VERTEX) < near_cut) discard;
	vec4 s = texture(strand_tex, UV);
	// Восьмой вариант: тонкие волоски вдоль пряди. На расстоянии усредняем, чтобы не рябили.
	float filament = 0.5;
	if (layered) {
		float line = UV.x*370.0 + 0.19*sin(14.0*UV.y+v_seed*27.0);
		float detail = 1.0-smoothstep(0.23,1.2,fwidth(line));
		filament = mix(0.5,a3_noise(vec2(line,UV.y*1.6)),detail);
		s.a *= mix(1.0,0.54+0.72*filament,smoothstep(0.18,0.72,UV.y));
	}
	// вдали (на мелких уровнях текстуры) пряди не должны редеть
	vec2 px = UV * vec2(textureSize(strand_tex, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	float a = s.a * (1.0 + 0.25 * lod);
	a = mix(a, max(a, 0.8), v_under * (1.0 - v_t * v_t));          // нижний слой плотнее
	if (layered) a *= 1.0 - smoothstep(0.84,1.0,UV.y)*0.85;
	if (a < alpha_cut) discard;
	float shade = mix(0.5, 1.0, smoothstep(0.0, 0.22, v_t)) * mix(1.0, 0.6, v_under);   // у корней и в глубине темнее
	ALBEDO = base_color * (0.5 + 1.0 * s.r) * mix(0.8, 1.25, v_seed) * shade * tint.rgb;
	// каждая прядь блестит по-своему: нормаль чуть наклонена поперёк пряди — блик дробится на волоски
	NORMAL = normalize(NORMAL + TANGENT * (s.r - 0.5) * 0.8);
	ROUGHNESS = mix(0.40, 0.66, s.g);
	SPECULAR = 0.32 * (0.5 + s.r) * spec_k;
	ANISOTROPY = 0.6;
	ANISOTROPY_FLOW = vec2(0.0, 1.0);
	if (look7) {
		float wet = 1.0 - smoothstep(0.12,0.86,s.g);
		float strand = smoothstep(0.16,0.93,s.r);
		ALBEDO = vec3(0.006,0.0055,0.0065) * (0.36+1.84*strand) * (0.5+v_seed) * shade;
		ROUGHNESS = 0.53 - wet*0.15 + 0.08*v_seed;
		SPECULAR = (0.13+0.22*strand)*spec_k;
		ANISOTROPY = 0.82;
		RIM = 0.037 * (0.25 + strand) * (1.0 - 0.65*v_under);
		RIM_TINT = 0.12;
		if (layered) {
			float lock = (0.32 + 0.95*v_seed) * (0.42+strand+0.52*filament) * shade;
			ALBEDO = vec3(0.019,0.016,0.0165) * lock * tint.rgb;
			ROUGHNESS = 0.46 + 0.14*v_seed - 0.12*wet;
			SPECULAR = (0.15+0.25*strand) * spec_k;
			ANISOTROPY = 0.68;
			RIM = 0.072 * lock;
			NORMAL = normalize(NORMAL + TANGENT * (filament-0.5)*0.45);
		}
	}
#ifdef GHOSTLY
	float gfr = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	float al = mix(0.75, 0.3, ghost) + gfr * 0.3;
	al *= smoothstep(0.0, 0.5, a3_h);
	ALPHA = clamp(al, 0.0, 1.0);
	ALPHA_HASH_SCALE = 1.0;
#endif
}
