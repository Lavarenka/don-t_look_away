// Аня v3 — общее для её шейдеров: оттенок, кровь, ореол по краю, «призрачность».
uniform bool look7 = false;
uniform float threat = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float blood = 0.0;            // 0..1: кровь проступает (по карте порогов в текстуре)
uniform float rim = 0.06;             // холодный ореол по краю силуэта
uniform float near_cut = 0.0;         // ближе этого (м) к камере — не рисовать
uniform float ghost = 0.5;            // призрачность (только в «призрачной» версии шейдера)
varying float a3_h;                   // высота точки над ступнями (для таяния к полу у призрака)

float a3_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float a3_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(a3_hash(i), a3_hash(i + vec2(1, 0)), f.x), mix(a3_hash(i + vec2(0, 1)), a3_hash(i + vec2(1, 1)), f.x), f.y);
}
// Сколько крови в этой точке: thr — «очередь» из текстуры (1 — проступает первой, 0 — никогда).
float a3_blood(float thr) {
	return (blood > 0.001 && thr > 0.01) ? smoothstep(-0.03, 0.04, thr + blood - 1.0) : 0.0;
}
// Цвет и блеск крови: густая — тёмная и мокрая, по краям — бурая, подсохшая.
void a3_bleed(float k, float thr, inout vec3 col, inout float rough) {
	float thick = smoothstep(0.0, 0.25, thr + blood - 1.0);
	vec3 bc = mix(vec3(0.115, 0.016, 0.010), vec3(0.050, 0.003, 0.003), thick);
	col = mix(col, bc, k * 0.94);
	rough = mix(rough, mix(0.62, 0.30, thick), k);
}

// Только для броска из ТВ. За стеклом вся модель остаётся в корпусе.
// Перед стеклом даём ткани и рукам расправиться по мере удаления от рамки.
uniform mat4 tv_from_world;
uniform vec2 tv_half_size = vec2(0.0);

vec3 a3_tv_exit(vec3 vertex, mat4 model) {
	if (tv_half_size.x <= 0.0) return vertex;
	mat4 to_tv = tv_from_world * model;
	vec3 p = (to_tv * vec4(vertex, 1.0)).xyz;
	vec3 q = p;
	q.z = max(p.z, -0.045);
	vec2 room = tv_half_size + vec2(0.78, 0.32) * max(p.z - 0.07, 0.0);
	// Мягкое ограничение без плоского среза на краю платья.
	vec2 over = max(abs(p.xy) - room + 0.055, vec2(0.0));
	q.xy -= sign(p.xy) * over * over / (over + 0.055);
	q.xy = mix(q.xy, p.xy, smoothstep(0.16, 0.57, p.z));
	return vertex + inverse(mat3(to_tv)) * (q - p);
}
