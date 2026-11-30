shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

// Quả cầu lửa của vụ nổ: mặt cầu méo theo nhiễu, lõi trắng vàng -> cam -> đỏ sẫm -> khói đen,
// mép bị "ăn" dần theo nhiễu cho rách tơi. t: 0 -> 1 theo đời quả cầu (đặt riêng từng quả).

instance uniform float t = 0.0;
instance uniform float seed = 0.0;

varying vec3 opos;
varying float lump;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
				mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
				mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.07 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

void vertex() {
	vec3 sp = VERTEX * 1.6 + vec3(seed * 7.13, seed * 3.7 - t * 2.5, seed * 5.1);
	lump = fbm(sp);
	VERTEX += NORMAL * (lump - 0.45) * (1.1 + t * 0.5);
	opos = VERTEX;
}

void fragment() {
	float n = fbm(opos * 3.2 + vec3(seed * 11.0, -t * 3.0, seed));
	float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0);      // 1 ở giữa, 0 ở mép
	float heat = clamp(0.92 - t * 1.7 + (n - 0.5) * 1.5 + rim * 0.3, 0.0, 1.0);
	vec3 c = mix(vec3(0.32, 0.04, 0.01), vec3(1.0, 0.36, 0.05), smoothstep(0.12, 0.45, heat));
	c = mix(c, vec3(1.0, 0.68, 0.22), smoothstep(0.45, 0.75, heat));
	c = mix(c, vec3(1.0, 0.93, 0.75), smoothstep(0.8, 1.0, heat));
	float glow = 0.9 + heat * heat * 1.9;
	vec3 smoke = vec3(0.07, 0.062, 0.055) * (0.6 + n * 0.8);
	float burn = smoothstep(0.1, 0.36, heat);
	ALBEDO = mix(smoke, c * glow, burn);
	// Mép rách + tan dần về cuối đời.
	float edge = smoothstep(0.0, 0.35, rim + (n - 0.5) * 0.6);
	float fade = 1.0 - smoothstep(0.55, 1.0, t + (0.5 - n) * 0.35);
	ALPHA = clamp(edge * fade * 1.4, 0.0, 1.0);
}
