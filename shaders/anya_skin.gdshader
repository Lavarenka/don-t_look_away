shader_type spatial;
render_mode cull_back;
// Аня v3: кожа (голова, руки, ноги). Текстуры — tools/anya3 (процедурные): цвет, рельеф, маска.
#include "res://shaders/anya3.gdshaderinc"
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_tex : hint_default_white, filter_linear_mipmap;     // R — шероховатость, G — кровь (очередь), B — затенение в складках
uniform sampler2D pore_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float pore_scale = 70.0;
uniform float pore_k = 0.35;
uniform bool head_skin = false;
varying vec3 rest_pos;
uniform vec3 base_color : source_color = vec3(1.0);
uniform float translucency = 0.25;   // свет чуть проходит насквозь (уши, пальцы)

void vertex() {
	a3_h = VERTEX.y;
	rest_pos = (COLOR.rgb - 0.5) * vec3(0.21,0.38,0.24);
	VERTEX = a3_tv_exit(VERTEX, MODEL_MATRIX);
}

void fragment() {
	if (near_cut > 0.0 && length(VERTEX) < near_cut) discard;
	vec3 col = texture(albedo_tex, UV).rgb * base_color * tint.rgb;
	vec3 m = texture(mask_tex, UV).rgb;
	float rough = clamp(m.r, 0.2, 1.0);
	float k = a3_blood(m.g);
	if (look7 && head_skin) {
		k *= 0.48 + 0.34*a3_noise(UV*95.0);
	}
	a3_bleed(k, m.g, col, rough);
	// карты рельефа хранят только наклон (два канала) — третий движок восстановит сам
	vec2 n1 = texture(normal_tex, UV).rg * 2.0 - 1.0;
	vec2 n2 = texture(pore_tex, UV * pore_scale).rg * 2.0 - 1.0;
	NORMAL_MAP = vec3(clamp(n1 + n2 * pore_k * (1.0 - k), vec2(-0.98), vec2(0.98)) * 0.5 + 0.5, 1.0);
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	AO = m.b;
	AO_LIGHT_AFFECT = 0.6;
	BACKLIGHT = vec3(0.30, 0.08, 0.06) * translucency;
	RIM = rim;
	RIM_TINT = 0.3;
	if (look7) {
		// Кожа остаётся матовой, влага удерживается в складках и на губах.
		float mottling = a3_noise(UV*121.0)*0.6 + a3_noise(UV*38.0)*0.4;
		float chroma = smoothstep(0.012,0.12,col.r-col.g);
		ALBEDO = mix(col,vec3(dot(col,vec3(0.3,0.58,0.12))),0.18);
		ALBEDO *= vec3(0.93,0.98,0.97) * (0.87+0.24*mottling);
		ROUGHNESS = mix(0.76,0.53,max(k,chroma)) + 0.08*(mottling-0.5);
		SPECULAR = 0.245;
		if (head_skin) {
			vec2 p = rest_pos.xy;
			float front = smoothstep(0.012,0.055,rest_pos.z);
			vec2 eye = (vec2(abs(p.x),p.y) - vec2(0.032,0.034)) / vec2(0.033,0.019);
			float socket = front * exp(-dot(eye,eye)*0.86);
			float lip = front * (1.0-smoothstep(0.72,1.1,length((p+vec2(0,0.028))/vec2(0.031,0.013))));
			vec2 vein = p*143.0;
			vein.x += a3_noise(vein*0.7)*2.8 + a3_noise(vein*2.1)*0.39;
			float capillary = 1.0-smoothstep(0.008,0.059,abs(a3_noise(vein)-0.52));
			float temple = smoothstep(0.024,0.060,abs(p.x)) * front;
			capillary *= temple * smoothstep(0.25,0.84,mottling) * (0.36+0.64*threat);
			ALBEDO *= mix(vec3(1.0),vec3(0.44,0.40,0.57),capillary);
			ALBEDO *= mix(vec3(1.0),vec3(0.42,0.30,0.44),socket*(0.68+0.32*threat));
			ALBEDO *= mix(vec3(1.0),vec3(0.67,0.48,0.49),lip);
			ALBEDO *= mix(vec3(1.0),vec3(0.61,0.79,0.84),threat);
			// Тень от корней смягчает границу пробора при наклоне головы.
			float roots = p.y + 0.38*abs(p.x) + (mottling-0.5)*0.009;
			float hairline = smoothstep(0.085,0.113,roots) * front;
			ALBEDO = mix(ALBEDO,vec3(0.003,0.0028,0.0034),hairline);
			SPECULAR *= 1.0 - 0.77*hairline;
			ROUGHNESS = mix(ROUGHNESS,0.48,lip);
			AO_LIGHT_AFFECT = 0.34;
			// Холодный рассеянный свет между прядями вблизи камеры.
			float close_up = 1.0-smoothstep(0.65,2.85,length(VERTEX));
			EMISSION = ALBEDO * vec3(0.24,0.29,0.34) * close_up * (0.82 + threat) * front;
		}
	}
#ifdef GHOSTLY
	float gfr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float breath = a3_noise(UV * 9.0 + vec2(TIME * 0.21, -TIME * 0.17)) * 0.6 + a3_noise(UV * 31.0 - TIME * 0.4) * 0.4;
	float a = mix(0.72, 0.28, ghost) + breath * 0.3 + gfr * 0.35;
	a *= smoothstep(0.0, 0.5, a3_h);
	ALPHA = clamp(a, 0.0, 1.0);
	ALPHA_HASH_SCALE = 1.0;
	EMISSION += vec3(0.4, 0.5, 0.65) * gfr * ghost * 0.35;
#endif
}
