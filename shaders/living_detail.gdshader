shader_type spatial;
// Сохраняем исходный атлас Vintage. Микрорельеф исчезает, когда он мельче пикселя.
uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_tex : filter_linear_mipmap;
uniform sampler2D metal_tex : filter_linear_mipmap;
uniform bool fabric = false;
uniform bool cinema = false;
uniform bool lamp = false;
uniform bool bakelite = false;
uniform bool leather = false;
uniform bool seat = false;
uniform float pressure = 0.0;
uniform bool rug = false;
uniform vec3 cup_pos = vec3(-0.9,0.93,-4.3);
uniform bool table = false;
uniform bool porcelain = false;
uniform bool teacup = false;
uniform bool brass = false;
uniform float matte = 0.0;
uniform float brightness = 1.0;
varying vec3 local_pos;
varying vec3 local_n;
varying vec3 world_pos;

void vertex() {
	local_pos = VERTEX;
	local_n = NORMAL;
	if (seat) {
		// Небольшое углубление в набивке, без сдвига швов на боковинах.
		float sag = exp(-dot(VERTEX.xz, VERTEX.xz) * 37.0) * smoothstep(-0.01, 0.07, VERTEX.y);
		float depth = 0.029 + 0.085 * pressure;
		VERTEX.y -= depth * sag;
		NORMAL = normalize(NORMAL - vec3(VERTEX.x,0.0,VERTEX.z)*(74.0*depth)*sag);
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec3 base = texture(base_tex, UV).rgb * brightness;
	vec3 bump = texture(normal_tex, UV).rgb;
	float rough = texture(rough_tex, UV).r;
	float metal = texture(metal_tex, UV).r;
	if (fabric) {
		// Слабая поперечная нить, привязанная к поверхности даже при повороте кресла.
		vec2 weave = UV * 4900.0;
		float fade = 1.0 - smoothstep(1.6, 3.1, max(fwidth(weave.x), fwidth(weave.y)));
		vec2 thread = sin(weave) * fade;
		float pile = texture(rough_tex, UV * 7.8).r;
		base *= 0.89 + 0.15 * thread.x * thread.y + 0.19 * pile;
		bump.xy += 0.061 * thread;
		if (rug) {
			float hem = min(1.26 - abs(local_pos.x),0.82 - abs(local_pos.z));
			base *= 0.78 + 0.22 * smoothstep(0.0,0.045,hem);
			float shadow = 1.0 - smoothstep(0.24,0.57,distance(world_pos.xz,vec2(-0.3,-3.0)));
			// Примятый ворс по дуге поворота кресла и у края ковра.
			vec2 track = world_pos.xz - vec2(-0.3,-3.0);
			float arc = abs(length(track) - 0.49 + (pile - 0.5)*0.035);
			float pressed = (1.0 - smoothstep(0.019,0.084,arc)) * smoothstep(-0.38,0.16,track.y);
			base *= (1.0 - 0.73 * shadow) * (1.0 - 0.28 * pressed);
			bump.xy = mix(bump.xy,vec2(0.5),0.56 * pressed);
			base *= 1.0 - 0.39 * (1.0 - smoothstep(0.07,0.24,abs(world_pos.x+2.44))) * (1.0 - smoothstep(0.46,0.62,abs(track.y)));
		} else {
			// Высветленный ворс на перегибах покрывала.
			base *= 0.83 + 0.11 * abs(local_n.y);
			base /= 1.0 + 0.95 * max(base.r, max(base.g,base.b));
			bump.xy += 0.024 * sin(local_pos.xy * vec2(81.0,43.0) + local_pos.z * 32.0);
		}
		rough = max(0.81, rough);
		metal = 0.0;
	} else if (leather) {
		vec2 grain = texture(normal_tex,UV * 8.0).rg - 0.5;
		float worn = smoothstep(0.35,0.85,local_n.y) * texture(rough_tex,UV * 2.7).r;
		base *= vec3(0.82,0.84,0.78) + vec3(0.42,0.33,0.21)*worn;
		bump.xy += grain * 0.16;
		rough = clamp(rough * 0.56 + 0.32 - 0.15*worn,0.42,0.83);
		metal *= 0.1;
		if (seat) {
			float seam = 1.0 - smoothstep(0.0015,0.005,abs(local_pos.y - 0.031));
			float stitch = sin(405.0*(local_pos.x + local_pos.z));
			base *= 1.0 - 0.36 * seam;
			base += vec3(0.055,0.047,0.032) * seam * smoothstep(0.12,0.32,stitch);
			bump.y += 0.095 * seam;
		}
	} else if (table && local_pos.y > 0.89) {
		// Контактные тени под вещами на столике, следы чашки на лаке.
		vec2 pos = world_pos.xz;
		float pot = 1.0 - smoothstep(0.055,0.123,distance(pos,vec2(-1.50,-4.35)));
		float cup = 1.0 - smoothstep(0.027,0.072,distance(pos,cup_pos.xz)) * smoothstep(0.88,0.93,cup_pos.y);
		vec2 offset = pos - vec2(-1.15,-4.6);
		vec2 foot = abs(mat2(vec2(0.825,0.565),vec2(-0.565,0.825))*offset);
		float gram = 1.0 - smoothstep(0.2,0.29,max(foot.x,foot.y));
		float ring = 1.0 - smoothstep(0.0,0.003,abs(distance(pos,vec2(-1.06,-4.21))-0.041));
		base *= vec3(1.12,0.88,0.69) * (1.0 - 0.64*max(gram,max(cup,pot)));
		base += vec3(0.058,0.039,0.025)*ring;
		float stain = abs(distance(pos,vec2(-0.9,-4.3)) - 0.036 + (rough-0.5)*0.003);
		base *= 1.0 - 0.53*(1.0-smoothstep(0.0007,0.003,stain));
		rough = clamp(rough * 0.76 + 0.17*ring,0.34,0.85);
	} else if (porcelain) {
		float edge = smoothstep(0.068,0.071,local_pos.y) * step(0.04,length(local_pos.xz));
		// Позолота у края чашки. У чайника другая высота.
		edge *= teacup ? 1.0 - smoothstep(0.071,0.073,local_pos.y) : 0.0;
		base = mix(base * vec3(0.96,0.93,0.84),vec3(0.41,0.23,0.08),edge);
		metal = edge * 0.68;
		rough = mix(0.23,0.46,rough);
	} else if (brass) {
		float patina = texture(rough_tex, UV * 2.1).r * smoothstep(0.26,0.44,local_pos.y);
		base *= mix(vec3(1.0,0.92,0.81),vec3(0.52,0.73,0.61),patina);
		rough = max(0.34,rough + 0.19*patina);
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
	if (lamp && local_pos.y > 1.72) {
		// Обесточенный абажур. Плетение и каркас видны в отражённом свете.
		float h = local_pos.y;
		float angle = atan(local_pos.z,local_pos.x);
		float rib = smoothstep(0.93, 0.997, cos(10.0 * angle));
		float linen = smoothstep(1.74,1.785,h) * (1.0 - smoothstep(2.14,2.18,h));
		float fibers = texture(rough_tex, UV * 9.0).r;
		vec3 cloth = vec3(0.44,0.38,0.30) * (0.8 + fibers * 0.32) * (1.0 - 0.35 * rib);
		base *= mix(vec3(1.0), cloth, linen);
		rough = mix(rough, 0.92, linen);
	}
	if (cinema && (leather || fabric)) {
		vec2 micro = texture(normal_tex, UV * 19.4).xy - 0.5;
		float pores = texture(rough_tex, UV * 14.6).r;
		bump.xy += micro * (fabric ? 0.12 : 0.28);
		rough = clamp(rough + (pores - 0.55) * 0.26 - (leather ? 0.09 : 0.0), 0.32, 1.0);
		if (fabric) {
			float fuzz = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
			base *= 0.92 + 0.21 * pores + 0.43 * fuzz;
		}
	}
	ALBEDO = base;
	NORMAL_MAP = bump;
	ROUGHNESS = mix(rough, 1.0, matte);
	METALLIC = metal;
	SPECULAR = fabric ? 0.21 : 0.34;
}
