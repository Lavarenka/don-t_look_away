shader_type spatial;
// Сохраняем исходный атлас Vintage. Микрорельеф исчезает, когда он мельче пикселя.
uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_tex : filter_linear_mipmap;
uniform sampler2D metal_tex : filter_linear_mipmap;
uniform bool fabric = false;
uniform bool bakelite = false;
uniform float matte = 0.0;
uniform float brightness = 1.0;
varying vec3 local_pos;
varying vec3 local_n;

void vertex() {
	local_pos = VERTEX;
	local_n = NORMAL;
}

void fragment() {
	vec3 base = texture(base_tex, UV).rgb * brightness;
	vec3 bump = texture(normal_tex, UV).rgb;
	float rough = texture(rough_tex, UV).r;
	float metal = texture(metal_tex, UV).r;
	if (fabric) {
		// Слабая поперечная нить, привязанная к поверхности даже при повороте кресла.
		vec2 weave = UV * 6200.0;
		float fade = 1.0 - smoothstep(1.6, 3.1, max(fwidth(weave.x), fwidth(weave.y)));
		vec2 thread = sin(weave) * fade;
		base *= 1.0 + 0.11 * thread.x * thread.y;
		bump.xy += 0.045 * thread;
		rough = max(0.81, rough);
		metal = 0.0;
	} else if (bakelite) {
		// Тон дерева и горизонтальные прорези боковых стенок корпуса.
		vec2 side = local_pos.zy;
		float grid = abs(fract(side.y * 83.0) - 0.5);
		float aa = min(0.45, fwidth(side.y * 83.0));
		float grille = (1.0 - smoothstep(0.13, 0.15 + aa, grid))
			* step(0.9, abs(local_n.x)) * step(0.43, side.y) * step(side.y, 0.59)
			* step(-0.20, side.x) * step(side.x, 0.09);
		base = mix(base, vec3(0.055, 0.031, 0.018), 0.42 * abs(local_n.x));
		base *= 1.0 - 0.88 * grille;
		rough = mix(rough, 0.58, 0.55);
		metal *= 0.18;
	}
	ALBEDO = base;
	NORMAL_MAP = bump;
	ROUGHNESS = mix(rough, 1.0, matte);
	METALLIC = metal;
	SPECULAR = fabric ? 0.21 : 0.34;
}
